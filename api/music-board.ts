import { createClient } from '@supabase/supabase-js'
import { createHmac, randomBytes, randomUUID, timingSafeEqual } from 'node:crypto'

type Req = { method?: string; headers: Record<string, string | string[] | undefined>; body?: any; query?: Record<string,string|string[]|undefined> }
type Res = { status: (code:number)=>Res; json: (value:unknown)=>void; setHeader:(name:string,value:string)=>void; end:()=>void }
type Role = 'teacher'|'student'
type Claims = { boardId:string; participantId:string; role:Role; exp:number }
// Hosted Supabase URLs must be the project origin. Strip accidental API paths
// (for example /rest/v1) so auth.getUser() always targets /auth/v1/user.
const SUPABASE_URL=(()=>{const value=process.env.SUPABASE_URL||process.env.VITE_SUPABASE_URL||'';try{return new URL(value).origin}catch{return ''}})()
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
  if(error)throw new Error(`No se pudo validar la sesión docente con Supabase (HTTP ${error.status??'?' }): ${error.message}`)
  if(!data.user)throw new Error('Supabase no devolvió un usuario para la sesión docente. Cierra sesión y vuelve a ingresar.')
  if(data.user.is_anonymous)throw new Error('La sesión actual es anónima; inicia sesión con tu cuenta docente.')
  if(data.user.email?.toLowerCase()!==TEACHER_EMAIL)throw new Error(`El correo autenticado no coincide con el autorizado para administrar pizarras (${data.user.email??'sin correo'}).`)
  return data.user
}
async function participant(req:Req){
  const claims=verify(bearer(req));if(!claims)throw new Error('La sesión de pizarra caducó. Vuelve a entrar con el código.')
  const client=db()
  const {data,error}=await client.from('collab_music_board_participants').select('id,board_id,role,token_hash,nickname').eq('id',claims.participantId).eq('board_id',claims.boardId).maybeSingle()
  if(error||!data)throw new Error('La participación ya no está activa.')
  const hash=createHmac('sha256',TOKEN_SECRET).update(bearer(req)).digest('hex')
  if(hash!==data.token_hash||data.role!==claims.role)throw new Error('Credencial de pizarra no válida.')
  const {data:board,error:boardError}=await client.from('collab_music_boards').select('*').eq('id',claims.boardId).gt('expires_at',new Date().toISOString()).maybeSingle()
  if(boardError||!board)throw new Error('La pizarra ha finalizado o caducado.')
  return {claims,client,board,person:data}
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
      if(!title||!['treble','bass','grand'].includes(staffType)||!Number.isInteger(systemCount)||systemCount<1||systemCount>4||!Array.isArray(layers)||layers.length<1||layers.length>2||layers.some((layer:any,index:number)=>layer?.id!==index+1||typeof layer.name!=='string'||typeof layer.color!=='string')){fail(res,400,'La configuración de la pizarra no es válida.');return}
      const staleBefore=new Date(Date.now()-2*60*60*1000).toISOString()
      await client.from('collab_music_boards').delete().or('expires_at.lt.'+new Date().toISOString()+',last_activity_at.lt.'+staleBefore)
      const code=randomBytes(5).toString('hex').slice(0,8).toUpperCase()
      const {data:board,error}=await client.from('collab_music_boards').insert({code,owner_id:user.id,title,staff_type:staffType,system_count:systemCount,layers}).select('*').single()
      if(error)throw error
      const participantId=randomUUID()
      const credential=sign({boardId:board.id,participantId,role:'teacher',exp:Date.now()+8*60*60*1000})
      const storedHash=createHmac('sha256',TOKEN_SECRET).update(credential).digest('hex')
      const {error:personError}=await client.from('collab_music_board_participants').insert({id:participantId,board_id:board.id,nickname:'Docente',role:'teacher',token_hash:storedHash})
      if(personError)throw personError
      res.status(200).json({board,token:credential,participantId,role:'teacher'});return
    }
    if(action==='join'){
      const code=typeof req.body.code==='string'?req.body.code.trim().toUpperCase():'',nickname=cleanNickname(req.body.nickname)
      if(!/^[A-Z0-9]{8}$/.test(code)||nickname.length<1){fail(res,400,'Comprueba el código y escribe un nickname de 1 a 24 caracteres.');return}
      const {data:board,error}=await client.from('collab_music_boards').select('*').eq('code',code).eq('status','active').gt('expires_at',new Date().toISOString()).maybeSingle()
      if(error)throw error;if(!board){fail(res,404,'No existe una pizarra activa con ese código.');return}
      const {count:guestCount,error:countError}=await client.from('collab_music_board_participants').select('id',{count:'exact',head:true}).eq('board_id',board.id).eq('role','student').gte('last_seen_at',new Date(Date.now()-45000).toISOString())
      if(countError)throw countError
      if((guestCount??0)>=40){fail(res,409,'La pizarra alcanzó el límite de 40 estudiantes.');return}
      const participantId=randomUUID()
      const studentCredential=sign({boardId:board.id,participantId,role:'student',exp:Date.now()+8*60*60*1000})
      const studentHash=createHmac('sha256',TOKEN_SECRET).update(studentCredential).digest('hex')
      const {error:personError}=await client.from('collab_music_board_participants').insert({id:participantId,board_id:board.id,nickname,role:'student',token_hash:studentHash})
      if(personError)throw personError
      await client.from('collab_music_boards').update({last_activity_at:new Date().toISOString()}).eq('id',board.id)
      res.status(200).json({board,token:studentCredential,participantId,role:'student'});return
    }
    if(action==='snapshot'){
      const claims=verify(bearer(req));if(!claims){fail(res,401,'La sesión de pizarra caducó. Vuelve a entrar con el código.');return}
      const tokenHash=createHmac('sha256',TOKEN_SECRET).update(bearer(req)).digest('hex')
      const {data,error}=await client.rpc('collab_music_board_snapshot',{p_board_id:claims.boardId,p_participant_id:claims.participantId,p_role:claims.role,p_token_hash:tokenHash})
      if(error||!data){fail(res,401,error?.message||'La participación ya no está activa.');return}
      res.status(200).json(data);return
    }
    const {claims,board,person}=await participant(req)
    if(action==='addNote'||action==='updateNote'){
      const b=req.body,n=b.note||{},layers=board.layers as Array<{id:number}>
      const valid=Number.isInteger(n.system_index)&&n.system_index>=0&&n.system_index<board.system_count&&Number.isInteger(n.staff_index)&&n.staff_index>=0&&n.staff_index<(board.staff_type==='grand'?2:1)&&Number.isInteger(n.layer_id)&&layers.some(l=>l.id===n.layer_id)&&Number.isInteger(n.start_tick)&&n.start_tick>=0&&n.start_tick<=60&&n.start_tick%4===0&&Number.isInteger(n.step)&&n.step>=-4&&n.step<=16&&['whole','half','quarter'].includes(n.duration)
      if(!valid){fail(res,400,'La posición o figura musical no es válida.');return}
      const durationTicks=({whole:16,half:8,quarter:4} as Record<string,number>)[n.duration]
      const beat=n.start_tick/4
      if(beat%4+durationTicks/4>4){fail(res,409,'La figura no cabe antes de la siguiente barra de compás. Colócala en el compás siguiente o elige una figura más corta.');return}
      let editing:any=null
      if(action==='updateNote'){
        const noteId=String(b.noteId||'')
        const {data,error}=await client.from('collab_music_board_notes').select('*').eq('id',noteId).eq('board_id',board.id).maybeSingle()
        if(error)throw error
        if(!data){fail(res,404,'La nota que intentas editar ya no existe.');return}
        if(claims.role!=='teacher'&&data.author_id!==claims.participantId){fail(res,403,'Solo puedes editar las notas que has colocado.');return}
        editing=data
      }
      const {data:existing,error:existingError}=await client.from('collab_music_board_notes').select('id,system_index,staff_index,layer_id,start_tick,duration').eq('board_id',board.id)
      if(existingError)throw existingError
      if(action==='addNote'&&(existing?.length??0)>=500){fail(res,409,'La pizarra alcanzó el límite de 500 notas.');return}
      const overlaps=(existing??[]).some((other:any)=>{
        if(other.id===editing?.id||other.system_index!==n.system_index||other.staff_index!==n.staff_index||other.layer_id!==n.layer_id)return false
        const otherDuration=({whole:16,half:8,quarter:4} as Record<string,number>)[other.duration]??4
        return n.start_tick<other.start_tick+otherDuration&&other.start_tick<n.start_tick+durationTicks
      })
      if(overlaps){fail(res,409,'Esa voz ya tiene una nota sonando en ese momento. Selecciona otra posición rítmica o cambia de voz.');return}
      if(action==='addNote'){
        const {data,error}=await client.from('collab_music_board_notes').insert({board_id:board.id,system_index:n.system_index,staff_index:n.staff_index,layer_id:n.layer_id,slot:n.start_tick/4,start_tick:n.start_tick,step:n.step,duration:n.duration,author_id:claims.participantId,author_nickname:person.nickname}).select('*').single()
        if(error)throw error
        res.status(200).json({note:data});return
      }
      const {data,error}=await client.from('collab_music_board_notes').update({start_tick:n.start_tick,slot:n.start_tick/4,step:n.step,duration:n.duration}).eq('id',editing.id).eq('board_id',board.id).select('*').single()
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
    const status=/sesión|credencial|autorizada|inicia sesión|participación|pizarra|caduc/i.test(message)?401:500
    fail(res,status,message)
  }
}
