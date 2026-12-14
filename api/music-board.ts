import { createClient } from '@supabase/supabase-js'
import { createHmac, randomBytes, timingSafeEqual } from 'node:crypto'

type Req = { method?: string; headers: Record<string, string | string[] | undefined>; body?: any; query?: Record<string,string|string[]|undefined> }
type Res = { status: (code:number)=>Res; json: (value:unknown)=>void; setHeader:(name:string,value:string)=>void; end:()=>void }
type Role = 'teacher'|'student'
type Claims = { boardId:string; participantId:string; role:Role; exp:number }
const SUPABASE_URL=process.env.SUPABASE_URL||process.env.VITE_SUPABASE_URL||''
const ANON_KEY=process.env.SUPABASE_ANON_KEY||process.env.VITE_SUPABASE_ANON_KEY||''
const SERVICE_KEY=process.env.SUPABASE_SERVICE_ROLE_KEY||''
const TOKEN_SECRET=process.env.MUSIC_BOARD_TOKEN_SECRET||''
const TEACHER_EMAIL='juanisidromejia@gmail.com'
const db=()=>createClient(SUPABASE_URL,SERVICE_KEY,{auth:{persistSession:false,autoRefreshToken:false}})
const fail=(res:Res,status:number,message:string)=>res.status(status).json({error:message})
const bearer=(req:Req)=>{const value=req.headers.authorization;return typeof value==='string'&&value.startsWith('Bearer ')?value.slice(7):''}
const sign=(claims:Claims)=>{const payload=Buffer.from(JSON.stringify(claims)).toString('base64url');const signature=createHmac('sha256',TOKEN_SECRET).update(payload).digest('base64url');return payload+'.'+signature}
function verify(token:string):Claims|null{
  try{const [payload,signature]=token.split('.');if(!payload||!signature)return null;const expected=createHmac('sha256',TOKEN_SECRET).update(payload).digest();const actual=Buffer.from(signature,'base64url');if(actual.length!==expected.length||!timingSafeEqual(actual,expected))return null;const claims=JSON.parse(Buffer.from(payload,'base64url').toString()) as Claims;if(!claims.boardId||!claims.participantId||!['teacher','student'].includes(claims.role)||claims.exp<Date.now())return null;return claims}catch{return null}
}
async function teacher(req:Req){
  const token=bearer(req);if(!token)throw new Error('Inicia sesión como docente para crear o cerrar una pizarra.')
  const client=createClient(SUPABASE_URL,ANON_KEY,{auth:{persistSession:false,autoRefreshToken:false}})
  const {data,error}=await client.auth.getUser(token)
  if(error||!data.user||data.user.is_anonymous||data.user.email?.toLowerCase()!==TEACHER_EMAIL)throw new Error('Esta cuenta no está autorizada para administrar pizarras.')
  return data.user
}
async function participant(req:Req){
  const claims=verify(bearer(req));if(!claims)throw new Error('La sesión de pizarra caducó. Vuelve a entrar con el código.')
  const client=db()
  const {data,error}=await client.from('collab_music_board_participants').select('id,board_id,role,token_hash').eq('id',claims.participantId).eq('board_id',claims.boardId).maybeSingle()
  if(error||!data)throw new Error('La participación ya no está activa.')
  const hash=createHmac('sha256',TOKEN_SECRET).update(bearer(req)).digest('hex')
  if(hash!==data.token_hash||data.role!==claims.role)throw new Error('Credencial de pizarra no válida.')
  const {data:board,error:boardError}=await client.from('collab_music_boards').select('*').eq('id',claims.boardId).gt('expires_at',new Date().toISOString()).maybeSingle()
  if(boardError||!board)throw new Error('La pizarra ha finalizado o caducado.')
  return {claims,client,board}
}
const cleanNickname=(value:unknown)=>typeof value==='string'?value.trim().slice(0,24):''
export default async function handler(req:Req,res:Res){
  res.setHeader('Cache-Control','no-store')
  if(req.method==='OPTIONS'){res.status(204).end();return}
  if(!SUPABASE_URL||!ANON_KEY||!SERVICE_KEY||!TOKEN_SECRET){fail(res,500,'Falta configurar SUPABASE_URL, SUPABASE_ANON_KEY, SUPABASE_SERVICE_ROLE_KEY y MUSIC_BOARD_TOKEN_SECRET en Vercel.');return}
  const action=String(req.body?.action||req.query?.action||'')
  const client=db()
  try{
    if(action==='cleanup'){
      const secret=bearer(req),cronSecret=process.env.CRON_SECRET||''
      if(!cronSecret||secret!==cronSecret){fail(res,401,'No autorizado.');return}
      const cutoff=new Date(Date.now()-2*60*60*1000).toISOString()
      const {data,error}=await client.from('collab_music_boards').delete().or('expires_at.lt.'+new Date().toISOString()+',last_activity_at.lt.'+cutoff).select('id')
      if(error)throw error
      res.status(200).json({deleted:data?.length??0});return
    }
    if(req.method!=='POST'){fail(res,405,'Método no permitido.');return}
    if(action==='create'){
      const user=await teacher(req),body=req.body
      const title=typeof body.title==='string'?body.title.trim().slice(0,80):''
      const staffType=body.staffType,systemCount=Number(body.systemCount),layers=body.layers
      if(!title||!['treble','bass','grand'].includes(staffType)||!Number.isInteger(systemCount)||systemCount<1||systemCount>4||!Array.isArray(layers)||layers.length<1||layers.length>2){fail(res,400,'La configuración de la pizarra no es válida.');return}
      const code=randomBytes(5).toString('hex').slice(0,6).toUpperCase()
      const {data:board,error}=await client.from('collab_music_boards').insert({code,owner_id:user.id,title,staff_type:staffType,system_count:systemCount,layers}).select('*').single()
      if(error)throw error
      const rawToken=randomBytes(32).toString('base64url')
      const tokenHash=createHmac('sha256',TOKEN_SECRET).update(rawToken).digest('hex')
      const {data:person,error:personError}=await client.from('collab_music_board_participants').insert({board_id:board.id,nickname:'Docente',role:'teacher',token_hash:tokenHash}).select('id').single()
      if(personError)throw personError
      const credential=sign({boardId:board.id,participantId:person.id,role:'teacher',exp:Date.now()+8*60*60*1000})
      const storedHash=createHmac('sha256',TOKEN_SECRET).update(credential).digest('hex')
      const {error:updateError}=await client.from('collab_music_board_participants').update({token_hash:storedHash}).eq('id',person.id)
      if(updateError)throw updateError
      res.status(200).json({board,token:credential,participantId:person.id,role:'teacher'});return
    }
    if(action==='join'){
      const code=typeof req.body.code==='string'?req.body.code.trim().toUpperCase():'',nickname=cleanNickname(req.body.nickname)
      if(!/^[A-Z0-9]{6}$/.test(code)||nickname.length<1){fail(res,400,'Comprueba el código y escribe un nickname de 1 a 24 caracteres.');return}
      const {data:board,error}=await client.from('collab_music_boards').select('*').eq('code',code).gt('expires_at',new Date().toISOString()).maybeSingle()
      if(error)throw error;if(!board){fail(res,404,'No existe una pizarra activa con ese código.');return}
      const rawToken=randomBytes(32).toString('base64url')
      const credential=sign({boardId:board.id,participantId:'pending',role:'student',exp:Date.now()+8*60*60*1000})
      const tokenHash=createHmac('sha256',TOKEN_SECRET).update(credential).digest('hex')
      const {data:person,error:personError}=await client.from('collab_music_board_participants').insert({board_id:board.id,nickname,role:'student',token_hash:tokenHash}).select('id').single()
      if(personError)throw personError
      const studentCredential=sign({boardId:board.id,participantId:person.id,role:'student',exp:Date.now()+8*60*60*1000})
      const studentHash=createHmac('sha256',TOKEN_SECRET).update(studentCredential).digest('hex')
      const {error:updateError}=await client.from('collab_music_board_participants').update({token_hash:studentHash}).eq('id',person.id)
      if(updateError)throw updateError
      await client.from('collab_music_boards').update({last_activity_at:new Date().toISOString()}).eq('id',board.id)
      res.status(200).json({board,token:studentCredential,participantId:person.id,role:'student'});return
    }
    const {claims,board}=await participant(req)
    if(action==='snapshot'){
      const now=new Date().toISOString()
      const [{data:notes,error:notesError},{data:people,error:peopleError}]=await Promise.all([
        client.from('collab_music_board_notes').select('*').eq('board_id',board.id).order('created_at'),
        client.from('collab_music_board_participants').select('id,nickname,role,last_seen_at').eq('board_id',board.id).gte('last_seen_at',new Date(Date.now()-45000).toISOString())
      ])
      if(notesError)throw notesError;if(peopleError)throw peopleError
      await Promise.all([
        client.from('collab_music_board_participants').update({last_seen_at:now}).eq('id',claims.participantId),
        client.from('collab_music_boards').update({last_activity_at:now}).eq('id',board.id)
      ])
      res.status(200).json({board,notes:notes??[],participants:(people??[]).map(p=>({id:p.id,nickname:p.nickname,role:p.role}))});return
    }
    if(action==='addNote'){
      const b=req.body,n=b.note||{},layers=board.layers as Array<{id:number}>
      const valid=Number.isInteger(n.system_index)&&n.system_index>=0&&n.system_index<board.system_count&&Number.isInteger(n.staff_index)&&n.staff_index>=0&&n.staff_index<(board.staff_type==='grand'?2:1)&&Number.isInteger(n.layer_id)&&layers.some(l=>l.id===n.layer_id)&&Number.isInteger(n.slot)&&n.slot>=0&&n.slot<=16&&Number.isInteger(n.step)&&n.step>=-4&&n.step<=16&&['whole','half','quarter'].includes(n.duration)
      if(!valid){fail(res,400,'La posición o figura musical no es válida.');return}
      const {data,error}=await client.from('collab_music_board_notes').insert({board_id:board.id,system_index:n.system_index,staff_index:n.staff_index,layer_id:n.layer_id,slot:n.slot,step:n.step,duration:n.duration,author_id:claims.participantId,author_nickname:cleanNickname(nicknameFrom(board,claims.participantId))||'Participante'}).select('*').single()
      if(error)throw error
      res.status(200).json({note:data});return
    }
    if(action==='deleteNote'){
      const noteId=String(req.body.noteId||'')
      const {data:note,error}=await client.from('collab_music_board_notes').select('id,author_id').eq('id',noteId).eq('board_id',board.id).maybeSingle()
      if(error)throw error;if(!note){fail(res,404,'La nota ya no existe.');return}
      if(claims.role!=='teacher'&&note.author_id!==claims.participantId){fail(res,403,'Solo puedes borrar las notas que has colocado.');return}
      const {error:deleteError}=await client.from('collab_music_board_notes').delete().eq('id',noteId).eq('board_id',board.id)
      if(deleteError)throw deleteError
      res.status(200).json({success:true});return
    }
    if(action==='close'){
      if(claims.role!=='teacher'){fail(res,403,'Solo el docente puede finalizar la pizarra.');return}
      const {error}=await client.from('collab_music_boards').delete().eq('id',board.id)
      if(error)throw error
      res.status(200).json({success:true});return
    }
    fail(res,400,'Acción no reconocida.')
  }catch(error){
    const message=error instanceof Error?error.message:'No se pudo completar la operación.'
    const status=/sesión|credencial|autorizada|inicia sesión|participación/i.test(message)?401:500
    fail(res,status,message)
  }
}
async function nicknameFrom(board:{id:string},participantId:string){
  const {data}=await db().from('collab_music_board_participants').select('nickname').eq('id',participantId).eq('board_id',board.id).maybeSingle()
  return data?.nickname||''
}
