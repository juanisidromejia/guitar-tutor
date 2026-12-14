<script setup lang="ts">
import { computed, onMounted, onUnmounted, ref } from 'vue'
import { RouterLink, useRoute, useRouter } from 'vue-router'
import { ArrowLeft, Copy, Download, Music2, Users, Trash2 } from 'lucide-vue-next'
import { isSupabaseConfigured, requireSupabase } from '../services/supabase'

type Layer = { id: number; name: string; color: string }
type Board = {
  id: string; code: string; title: string; staff_type: 'treble'|'bass'|'grand'
  system_count: number; layers: Layer[]; owner_id: string; status: string
}
type BoardNote = {
  id: string; board_id: string; system_index: number; staff_index: number
  layer_id: number; slot: number; start_tick: number; step: number; duration: 'whole'|'half'|'quarter'
  author_id: string; author_nickname: string
}
const route=useRoute(),router=useRouter()
const code=ref(String(route.params.code||'').trim().toUpperCase())
const nickname=ref(''),title=ref('Pizarra musical')
const staffType=ref<'treble'|'bass'|'grand'>('treble')
const systemCount=ref(1),layerCount=ref(2),selectedLayer=ref(1)
const duration=ref<'whole'|'half'|'quarter'>('quarter')
const durationOptions: {id: BoardNote['duration']; label: string; glyph: string}[] = [
  {id:'whole',label:'Redonda',glyph:'𝅝'},
  {id:'half',label:'Blanca',glyph:'𝅗𝅥'},
  {id:'quarter',label:'Negra',glyph:'♩'}
]
const board=ref<Board|null>(null),notes=ref<BoardNote[]>([])
const participantId=ref(''),userId=ref(''),role=ref<'teacher'|'student'|''>('')
const participants=ref<string[]>([]),busy=ref(false),error=ref(''),message=ref('')
const selectedNoteId=ref('')
let localMutationVersion=0
const noteUpdateQueues=new Map<string,Promise<void>>()
const selectedNote=computed(()=>notes.value.find(n=>n.id===selectedNoteId.value)??null)
const isTeacher=computed(()=>role.value==='teacher')
const staffTotal=computed(()=>board.value?.staff_type==='grand'?2:1)
const svgHeight=computed(()=>staffTotal.value===2?290:150)
const layerOptions=computed(()=>board.value?.layers??[])
const credential=ref('')
let pollTimer:ReturnType<typeof setInterval>|undefined
const BOARD_TOKEN_KEY='guitar-tutor-music-board-token'
const staffIndexes=computed(()=>Array.from({length:staffTotal.value},(_,i)=>i))
const layerColor=(id:number)=>board.value?.layers.find(x=>x.id===id)?.color??'#2878c8'
const staffLabel=(i:number)=>board.value?.staff_type==='grand'?(i===0?'Clave de sol':'Clave de fa'):board.value?.staff_type==='bass'?'Clave de fa':'Clave de sol'
const staffGlyph=(i:number)=>staffLabel(i)==='Clave de fa'?'𝄢':'𝄞'
function notesFor(system:number,staff:number){return notes.value.filter(n=>n.system_index===system&&n.staff_index===staff)}
function noteX(note:BoardNote){
  const overlapsOtherVoice=notes.value.some(other=>other.id!==note.id&&other.system_index===note.system_index&&other.staff_index===note.staff_index&&other.start_tick===note.start_tick&&other.step===note.step&&other.layer_id!==note.layer_id)
  return 130+(note.start_tick/4)*42+(overlapsOtherVoice?(note.layer_id===1?7:-7):0)
}
function staffBottom(staff:number){return 82+staff*140}
function noteY(note:BoardNote){return staffBottom(note.staff_index)-note.step*5}
function canDelete(note:BoardNote){return isTeacher.value||note.author_id===userId.value}
function durationTicks(value:BoardNote['duration']){return ({whole:16,half:8,quarter:4})[value]}
function selectNote(note:BoardNote){selectedNoteId.value=note.id}
async function boardRequest(action:string,payload:Record<string,unknown>={},token=credential.value){
  const headers:Record<string,string>={'Content-Type':'application/json'}
  if(token)headers.Authorization='Bearer '+token
  const response=await fetch('/api/music-board',{method:'POST',headers,body:JSON.stringify({action,...payload})})
  const result=await response.json()
  if(!response.ok)throw new Error(result.error||'No se pudo completar la operación.')
  return result
}
function saveCredential(token:string){
  credential.value=token
  sessionStorage.setItem(BOARD_TOKEN_KEY,token)
}
async function refreshSnapshot(){
  if(!credential.value)return
  const versionAtStart=localMutationVersion
  const result=await boardRequest('snapshot')
  board.value=result.board as Board
  // Never let a snapshot that began before a local edit erase or rewind that edit.
  if(versionAtStart===localMutationVersion){
    notes.value=(result.notes??[]) as BoardNote[]
    if(selectedNoteId.value&&!notes.value.some(n=>n.id===selectedNoteId.value))selectedNoteId.value=''
  }
  participants.value=(result.participants??[]).map((p:{nickname:string})=>p.nickname)
}
function startPolling(){
  if(pollTimer)clearInterval(pollTimer)
  pollTimer=setInterval(()=>{refreshSnapshot().catch(e=>{error.value=e instanceof Error?e.message:'Se perdió la conexión con la pizarra.'})},5000)
}
async function createBoard(){
  busy.value=true;error.value='';message.value=''
  try{
    const {data,error:e}=await requireSupabase().auth.getSession()
    if(e)throw e
    const accessToken=data.session?.access_token
    if(!accessToken)throw new Error('Inicia sesión como docente antes de crear una pizarra.')
    const layers:Layer[]=[{id:1,name:'Voz 1 · plica arriba',color:'#2878c8'}]
    if(layerCount.value===2)layers.push({id:2,name:'Voz 2 · plica abajo',color:'#23966b'})
    const result=await boardRequest('create',{title:title.value.trim(),staffType:staffType.value,systemCount:systemCount.value,layers},accessToken)
    board.value=result.board as Board
    code.value=board.value!.code
    participantId.value=result.participantId
    userId.value=result.participantId
    role.value='teacher'
    nickname.value='Docente'
    saveCredential(result.token)
    await router.push('/pizarra/'+result.board.code)
    await refreshSnapshot()
    startPolling()
  }catch(e){error.value=e instanceof Error?e.message:'No se pudo crear la pizarra.'}
  finally{busy.value=false}
}
async function joinBoard(){
  busy.value=true;error.value=''
  try{
    const result=await boardRequest('join',{code:code.value,nickname:nickname.value.trim()||'Estudiante'},'')
    board.value=result.board as Board
    participantId.value=result.participantId
    userId.value=result.participantId
    role.value=result.role
    saveCredential(result.token)
    await refreshSnapshot()
    startPolling()
  }catch(e){error.value=e instanceof Error?e.message:'No se pudo ingresar a la pizarra.'}
  finally{busy.value=false}
}
async function placeNote(event:MouseEvent,system:number,staff:number){
  if(!board.value||!credential.value)return
  const svg=event.currentTarget as SVGSVGElement
  const matrix=svg.getScreenCTM()
  if(!matrix)return
  const point=svg.createSVGPoint()
  point.x=event.clientX;point.y=event.clientY
  const local=point.matrixTransform(matrix.inverse())
  const x=local.x
  const y=local.y
  const activeStaff=staffTotal.value===2?(y>150?1:0):0
  const bottom=staffBottom(activeStaff)
  const beat=Math.max(0,Math.min(15,Math.round((x-130)/42)))
  const start_tick=beat*4
  const step=Math.max(-4,Math.min(16,Math.round((bottom-y)/5)))
  const candidate={system_index:system,staff_index:activeStaff,layer_id:selectedLayer.value,start_tick,step,duration:duration.value}
  const collision=notes.value.some(n=>n.system_index===system&&n.staff_index===activeStaff&&n.layer_id===selectedLayer.value&&start_tick<n.start_tick+durationTicks(n.duration)&&n.start_tick<start_tick+durationTicks(duration.value))
  if(collision){error.value='Esa voz ya tiene una nota en ese intervalo. Prueba otra posición o cambia de voz.';return}
  const localId='pending-'+Date.now()+'-'+Math.random().toString(36).slice(2)
  const optimistic:BoardNote={id:localId,board_id:board.value.id,...candidate,slot:beat,author_id:userId.value,author_nickname:nickname.value||'Docente'}
  error.value='';localMutationVersion++;notes.value=[...notes.value,optimistic];selectedNoteId.value=localId
  try{
    const result=await boardRequest('addNote',{note:candidate})
    const saved=result.note as BoardNote
    notes.value=notes.value.map(n=>n.id===localId?saved:n)
    selectedNoteId.value=saved.id
    localMutationVersion++
  }catch(e){notes.value=notes.value.filter(n=>n.id!==localId);selectedNoteId.value='';localMutationVersion++;error.value=e instanceof Error?e.message:'No se pudo colocar la nota.'}
}
async function updateNote(note:BoardNote,changes:Partial<Pick<BoardNote,'step'|'duration'>> & {stepDelta?:number}){
  if(!canDelete(note)||!credential.value)return
  const id=note.id
  const previous=noteUpdateQueues.get(id)??Promise.resolve()
  const task=previous.catch(()=>{}).then(async()=>{
    const current=notes.value.find(n=>n.id===id)
    if(!current)return
    const updated={...current,...changes,step:changes.stepDelta!==undefined?Math.max(-4,Math.min(16,current.step+changes.stepDelta)):(changes.step??current.step)}
    const collision=notes.value.some(n=>n.id!==id&&n.system_index===current.system_index&&n.staff_index===current.staff_index&&n.layer_id===current.layer_id&&updated.start_tick<n.start_tick+durationTicks(n.duration)&&n.start_tick<updated.start_tick+durationTicks(updated.duration))
    if(collision){error.value='El cambio ocuparía el tiempo de otra nota de esta voz.';return}
    notes.value=notes.value.map(n=>n.id===id?updated:n);localMutationVersion++;error.value=''
    try{
      const result=await boardRequest('updateNote',{noteId:id,note:{system_index:current.system_index,staff_index:current.staff_index,layer_id:current.layer_id,start_tick:current.start_tick,step:updated.step,duration:updated.duration}})
      const saved=result.note as BoardNote
      notes.value=notes.value.map(n=>n.id===id?saved:n);localMutationVersion++
    }catch(e){
      // Restore only if this is still the latest optimistic value for the note.
      const latest=notes.value.find(n=>n.id===id)
      if(latest?.step===updated.step&&latest.duration===updated.duration)notes.value=notes.value.map(n=>n.id===id?current:n)
      localMutationVersion++;error.value=e instanceof Error?e.message:'No se pudo editar la nota.'
    }
  })
  noteUpdateQueues.set(id,task)
  await task
  if(noteUpdateQueues.get(id)===task)noteUpdateQueues.delete(id)
}
function setDuration(value:BoardNote['duration']){
  duration.value=value
  const selected=notes.value.find(n=>n.id===selectedNoteId.value)
  if(selected)void updateNote(selected,{duration:value})
}
function changeSelectedPitch(delta:number){
  const selected=notes.value.find(n=>n.id===selectedNoteId.value)
  if(selected)void updateNote(selected,{stepDelta:delta})
}
async function deleteNote(note:BoardNote){
  if(!canDelete(note)||!credential.value)return
  const previous=notes.value;notes.value=notes.value.filter(n=>n.id!==note.id);selectedNoteId.value='';localMutationVersion++
  try{await boardRequest('deleteNote',{noteId:note.id});localMutationVersion++}
  catch(e){notes.value=previous;localMutationVersion++;error.value=e instanceof Error?e.message:'No se pudo borrar la nota.'}
}
function handleKeydown(event:KeyboardEvent){
  if(event.target instanceof HTMLElement&&['INPUT','TEXTAREA','SELECT'].includes(event.target.tagName))return
  if(!selectedNoteId.value)return
  if(event.key==='ArrowUp'||event.key==='ArrowDown'){event.preventDefault();changeSelectedPitch(event.key==='ArrowUp'?1:-1)}
}
async function closeBoard(){
  if(!isTeacher.value||!credential.value)return
  if(!window.confirm('¿Finalizar la pizarra y borrar todas sus notas y participantes? Esta acción no se puede deshacer.'))return
  busy.value=true
  try{
    await boardRequest('close')
    if(pollTimer)clearInterval(pollTimer)
    pollTimer=undefined
    sessionStorage.removeItem(BOARD_TOKEN_KEY)
    credential.value='';board.value=null;notes.value=[];participants.value=[];role.value='';code.value=''
    await router.push('/pizarra')
    message.value='Pizarra finalizada y datos temporales eliminados.'
  }catch(e){error.value=e instanceof Error?e.message:'No se pudo finalizar la pizarra.'}
  finally{busy.value=false}
}
function xmlEscape(value:string){return value.replace(/[<>&"']/g,ch=>({'<':'&lt;','>':'&gt;','&':'&amp;','"':'&quot;',"'":'&apos;'}[ch]??ch))}
function restXml(gap:number,voice:number,staff:number){
  let remaining=gap,out=''
  for(const beats of [4,2,1])while(remaining>=beats){const type=beats===4?'whole':beats===2?'half':'quarter';out+=`<note><rest/><duration>${beats*4}</duration><voice>${voice}</voice><type>${type}</type><staff>${staff+1}</staff></note>`;remaining-=beats}
  return out
}

function downloadMusicXml(){
  if(!board.value||!notes.value.length){error.value='La pizarra todavía no tiene notas para exportar.';return}
  const current=board.value
  const staffCount=current.staff_type==='grand'?2:1
  const globalBeat=(n:BoardNote)=>n.system_index*16+n.start_tick/4
  const maxBeat=Math.max(...notes.value.map(n=>globalBeat(n)+({whole:4,half:2,quarter:1}[n.duration])))
  const measureCount=Math.max(1,Math.ceil(maxBeat/4))
  const tracks=Array.from({length:staffCount},(_,staff)=>current.layers.map(layer=>({staff,layer}))).flat()
  const divisions=4
  const pitch=(step:number,staff:number)=>{
    const base=current.staff_type==='bass'?{letter:4,octave:2}:{letter:2,octave:4}
    const letters=['C','D','E','F','G','A','B']
    const absolute=base.letter+step
    const octave=base.octave+Math.floor(absolute/7)
    return {letter:letters[((absolute%7)+7)%7],octave}
  }
  const noteXml=(note:BoardNote,staff:number,voice:number,measureStart:number)=>{
    const local=globalBeat(note)-measureStart
    const beats=Math.min(({whole:4,half:2,quarter:1}[note.duration]),4-local)
    const p=pitch(note.step,staff)
    const type=note.duration==='whole'?'whole':note.duration==='half'?'half':'quarter'
    return `<note><pitch><step>${p.letter}</step><octave>${p.octave}</octave></pitch><duration>${beats*divisions}</duration><voice>${voice}</voice><type>${type}</type><stem>${note.layer_id===1?'up':'down'}</stem><staff>${staff+1}</staff></note>`
  }
  const measures=Array.from({length:measureCount},(_,mi)=>{
    const start=mi*4
    let body=mi===0?`<attributes><divisions>${divisions}</divisions><key><fifths>0</fifths></key><time><beats>4</beats><beat-type>4</beat-type></time><staves>${staffCount}</staves>${Array.from({length:staffCount},(_,s)=>current.staff_type==='bass'&&staffCount===1?'<clef><sign>F</sign><line>4</line></clef>':current.staff_type==='grand'&&s===1?'<clef number="2"><sign>F</sign><line>4</line></clef>':'<clef'+(staffCount===2?' number="1"':'')+'><sign>G</sign><line>2</line></clef>').join('')}</attributes>`:''
    tracks.forEach((track,ti)=>{
      const voice=track.staff*2+track.layer.id
      const events=notes.value.filter(n=>n.staff_index===track.staff&&n.layer_id===track.layer.id&&globalBeat(n)>=start&&globalBeat(n)<start+4).sort((a,b)=>globalBeat(a)-globalBeat(b))
      let cursor=0
      for(const note of events){
        const onset=globalBeat(note)-start
        if(onset>cursor)body+=restXml(onset-cursor,voice,track.staff)
        else if(onset<cursor)body+=`<backup><duration>${(cursor-onset)*divisions}</duration></backup>`
        body+=noteXml(note,track.staff,voice,start)
        cursor=onset+Math.min(({whole:4,half:2,quarter:1}[note.duration]),4-onset)
      }
      if(cursor<4)body+=restXml(4-cursor,voice,track.staff)
      if(ti<tracks.length-1)body+=`<backup><duration>16</duration></backup>`
    })
    return `<measure number="${mi+1}">${body}</measure>`
  }).join('')
  const xml=`<?xml version="1.0" encoding="UTF-8" standalone="no"?>
<!DOCTYPE score-partwise PUBLIC "-//Recordare//DTD MusicXML 4.0 Partwise//EN" "http://www.musicxml.org/dtds/partwise.dtd">
<score-partwise version="4.0"><work><work-title>${xmlEscape(current.title)}</work-title></work><part-list><score-part id="P1"><part-name>${current.staff_type==='grand'?'Piano':current.staff_type==='bass'?'Instrumento (clave de fa)':'Instrumento (clave de sol)'}</part-name></score-part></part-list><part id="P1">${measures}</part></score-partwise>`
  const blob=new Blob([xml],{type:'application/vnd.recordare.musicxml+xml;charset=utf-8'})
  const url=URL.createObjectURL(blob)
  const link=document.createElement('a')
  link.href=url;link.download=(current.title.trim().replace(/[^a-z0-9-_]+/gi,'-').replace(/^-|-$/g,'')||'pizarra-musical')+'.musicxml'
  document.body.appendChild(link);link.click();link.remove();URL.revokeObjectURL(url)
  message.value='MusicXML descargado.'
}

async function copyCode(){
  try{await navigator.clipboard.writeText(code.value);message.value='Código copiado.'}
  catch{message.value='Código: '+code.value}
}
async function copyLink(){
  const link=window.location.origin+'/pizarra/'+code.value
  try{await navigator.clipboard.writeText(link);message.value='Enlace de acceso copiado.'}
  catch{message.value=link}
}
onMounted(async()=>{
  window.addEventListener('keydown',handleKeydown)
  if(!isSupabaseConfigured)return
  const {data}=await requireSupabase().auth.getSession()
  if(!credential.value)userId.value=data.session?.user.id??''
  const saved=String(sessionStorage.getItem(BOARD_TOKEN_KEY)||'')
  if(code.value&&saved){
    credential.value=saved
    try{
      const snapshot=await boardRequest('snapshot')
      board.value=snapshot.board as Board
      notes.value=(snapshot.notes??[]) as BoardNote[]
      participants.value=(snapshot.participants??[]).map((p:{nickname:string})=>p.nickname)
      const encoded=saved.split('.')[0].replace(/-/g,'+').replace(/_/g,'/')
      const claims=JSON.parse(atob(encoded.padEnd(Math.ceil(encoded.length/4)*4,'='))) as {participantId:string;role:'teacher'|'student'}
      participantId.value=claims.participantId
      userId.value=participantId.value
      role.value=claims.role
      startPolling()
    }catch(e){sessionStorage.removeItem(BOARD_TOKEN_KEY);credential.value='';error.value=e instanceof Error?e.message:'La sesión de pizarra ya no está disponible.'}
  }
})
onUnmounted(()=>{if(pollTimer)clearInterval(pollTimer);window.removeEventListener('keydown',handleKeydown)})
</script>

<template>
<div class="page">
  <header class="mb-5 flex items-center gap-3">
    <RouterLink to="/docente/sesiones" class="secondary"><ArrowLeft :size="17"/></RouterLink>
    <div><p class="eyebrow">Trabajo colaborativo</p><h1 class="text-2xl font-black sm:text-3xl">Pizarra musical</h1></div>
  </header>
  <section v-if="!isSupabaseConfigured" class="panel p-6"><h2 class="text-xl font-black">Pizarra no configurada</h2><p class="mt-2 text-sm text-[#718078]">Es necesario conectar Supabase para crear una pizarra compartida.</p></section>
  <section v-else-if="!code" class="panel mx-auto max-w-2xl p-5 sm:p-7">
    <h2 class="text-xl font-black">Crear una pizarra compartida</h2>
    <p class="mt-2 text-sm text-[#718078]">Configura el material musical y comparte el código con tus estudiantes.</p>
    <div v-if="!userId" class="mt-4 rounded-xl bg-[#fff6e8] p-4 text-sm text-[#805b2c]">Para crear una pizarra, primero inicia sesión en el <RouterLink class="font-bold underline" to="/docente/sesiones">panel docente</RouterLink>.</div>
    <form class="mt-5 space-y-4" @submit.prevent="createBoard">
      <label class="block text-sm font-bold">Nombre de la actividad<input v-model="title" maxlength="80" required class="mt-1 w-full rounded-xl border border-[#dce6dd] px-3 py-3"/></label>
      <div><p class="mb-2 text-sm font-bold">Tipo de pentagrama</p>
        <div class="grid gap-2 sm:grid-cols-3">
          <label v-for="option in [{value:'treble',name:'Clave de sol',symbol:'𝄞'},{value:'bass',name:'Clave de fa',symbol:'𝄢'},{value:'grand',name:'Gran pentagrama',symbol:'𝄞 𝄢'}]" :key="option.value" class="flex cursor-pointer flex-col items-center rounded-xl border p-3 text-center" :class="staffType===option.value?'border-[#398568] bg-[#f0f7f1]':'border-[#e2e9e3]'">
            <input v-model="staffType" type="radio" :value="option.value" class="sr-only"/>
            <span class="text-3xl">{{option.symbol}}</span><b class="mt-1 text-sm">{{option.name}}</b>
          </label>
        </div>
      </div>
      <div class="grid gap-3 sm:grid-cols-2">
        <label class="block text-sm font-bold">Número de sistemas<select v-model.number="systemCount" class="mt-1 w-full rounded-xl border border-[#dce6dd] bg-white px-3 py-3"><option :value="1">1 sistema</option><option :value="2">2 sistemas</option><option :value="3">3 sistemas</option><option :value="4">4 sistemas</option></select></label>
        <label class="block text-sm font-bold">Capas de escritura<select v-model.number="layerCount" class="mt-1 w-full rounded-xl border border-[#dce6dd] bg-white px-3 py-3"><option :value="1">1 capa</option><option :value="2">2 capas</option></select></label>
      </div>
      <button class="primary w-full justify-center" :disabled="busy||!userId"><Music2 :size="17"/>{{busy?'Creando…':'Crear pizarra y generar código'}}</button>
    </form>
    <p v-if="error" class="mt-3 rounded-xl bg-[#fff1ed] p-3 text-sm text-[#9b4f3c]">{{error}}</p>
  </section>
  <template v-else-if="board">
    <section class="panel mb-4 flex flex-wrap items-center justify-between gap-3 p-4">
      <div><p class="eyebrow">Código para compartir</p><div class="flex flex-wrap items-center gap-2"><h2 class="text-2xl font-black tracking-[.16em]">{{board.code}}</h2><button class="secondary" title="Copiar código" @click="copyCode"><Copy :size="16"/> Código</button><button class="secondary" title="Copiar enlace para estudiantes" @click="copyLink"><Copy :size="16"/> Copiar enlace</button><button class="secondary" title="Descargar toda la pizarra como MusicXML" @click="downloadMusicXml"><Download :size="16"/> Descargar MusicXML</button><button v-if="isTeacher" class="secondary border-[#e2b9b2] text-[#963f36]" :disabled="busy" @click="closeBoard"><Trash2 :size="16"/> Finalizar pizarra</button></div><p class="mt-1 text-sm text-[#718078]">{{board.title}} · {{board.staff_type==='grand'?'Gran pentagrama':board.staff_type==='bass'?'Clave de fa':'Clave de sol'}}</p></div>
      <div class="text-right"><p class="flex items-center justify-end gap-1 text-sm font-bold text-[#34795d]"><Users :size="16"/>{{participants.length}} conectados</p><p class="text-xs text-[#718078]">{{isTeacher?'Docente':'Participante'}}</p></div>
    </section>
    <section class="panel mb-4 p-4">
      <div class="flex flex-wrap items-center justify-between gap-3">
        <div><p class="text-sm font-black">Herramientas musicales</p><p class="text-xs text-[#718078]">Selecciona una figura y toca el compás. Haz clic en una nota para editarla; doble clic para borrarla.</p></div>
        <div class="flex flex-wrap gap-2">
          <button v-for="item in durationOptions" :key="item.id" class="rounded-xl border px-3 py-2 text-sm font-bold" :class="duration===item.id?'border-[#398568] bg-[#edf5ee] text-[#28684f]':'border-[#e2e9e3]'" @click="setDuration(item.id)"><span class="mr-1 text-xl">{{item.glyph}}</span>{{item.label}}</button>
        </div>
      </div>
      <div class="mt-4 flex flex-wrap items-center gap-2">
        <button v-for="layer in layerOptions" :key="layer.id" class="rounded-xl border px-3 py-2 text-sm font-bold" :class="selectedLayer===layer.id?'border-[#398568] bg-[#edf5ee]':''" :style="{borderColor:selectedLayer===layer.id?layer.color:undefined,color:layer.color}" @click="selectedLayer=layer.id"><span class="mr-2 inline-block h-2.5 w-2.5 rounded-full" :style="{background:layer.color}"/>{{layer.name}}</button>
      <button v-if="selectedNote&&canDelete(selectedNote)" class="secondary border-[#e2b9b2] text-[#963f36]" @click="deleteNote(selectedNote)"><Trash2 :size="15"/> Borrar seleccionada</button>
      <span v-if="selectedNoteId" class="text-xs text-[#718078]">Nota seleccionada: ↑ ↓ cambia altura · figuras cambia duración</span>
      </div>
    </section>
    <section v-for="system in board.system_count" :key="system" class="panel mb-4 overflow-hidden p-3 sm:p-5">
      <div class="mb-2 flex items-center justify-between"><b class="text-sm">Sistema {{system}}</b><span class="text-xs text-[#829087]">Toca el pentagrama para escribir</span></div>
      <svg :viewBox="'0 0 900 '+svgHeight" class="w-full touch-manipulation" role="img" :aria-label="'Sistema musical '+system" @click="placeNote($event,system-1,0)">
        <rect x="0" y="0" width="900" :height="svgHeight" fill="#fff"/>
        <g v-for="staff in staffIndexes" :key="staff">
          <g v-for="line in 5" :key="line" stroke="#52645b" stroke-width="1.4"><line x1="80" :y1="42+staff*140+(line-1)*10" x2="875" :y2="42+staff*140+(line-1)*10"/></g>
          <g stroke="#9aa79f" stroke-width="1.4"><line v-for="bar in 4" :key="bar"  :x1="130+bar*176" :x2="130+bar*176" :y1="42+staff*140" :y2="82+staff*140"/></g>
          <text x="13" :y="88+staff*140" font-size="66" fill="#273b32">{{staffGlyph(staff)}}</text>
          <text x="80" :y="32+staff*140" font-size="11" fill="#849188">{{staffLabel(staff)}}</text>
          <g v-for="note in notesFor(system-1,staff)" :key="note.id" @click.stop="selectNote(note)" @dblclick.stop="deleteNote(note)" :class="canDelete(note)?'cursor-pointer':''">
            <ellipse :cx="noteX(note)" :cy="staffBottom(staff)-note.step*5" rx="7.5" ry="5.2" :fill="note.duration==='quarter'?layerColor(note.layer_id):'#fff'" :stroke="layerColor(note.layer_id)"  :stroke-width="selectedNoteId===note.id?3:2" :transform="'rotate(-18 '+noteX(note)+' '+noteY(note)+')'"/>
            <line v-if="note.duration!=='whole'" :x1="noteX(note)+(note.layer_id===1?7:-7)" :x2="noteX(note)+(note.layer_id===1?7:-7)" :y1="noteY(note)" :y2="noteY(note)+(note.layer_id===1?-34:34)" :stroke="layerColor(note.layer_id)" stroke-width="2"/>
            <title>{{note.author_nickname}} · {{note.duration}} · {{layerOptions.find(l=>l.id===note.layer_id)?.name}}</title>
          </g>
        </g>
      </svg>
    </section>
    <p class="mb-6 text-center text-xs text-[#829087]">Las barras dividen cuatro compases de 4/4 por sistema. Selecciona una nota para editarla; doble clic o el botón de papelera para borrarla.</p>
    <p v-if="message||error" class="panel p-3 text-sm" :class="error?'text-[#9b4f3c]':'text-[#37644f]'">{{error||message}}</p>
  </template>
  <section v-else-if="code&&!board" class="panel mx-auto max-w-lg p-5 sm:p-7">
    <h2 class="text-xl font-black">Entrar a la pizarra</h2><p class="mt-2 text-sm text-[#718078]">Escribe tu nombre para participar con el grupo.</p>
    <form class="mt-5 space-y-3" @submit.prevent="joinBoard"><label class="block text-sm font-bold">Código<input v-model="code" required maxlength="8" class="mt-1 w-full rounded-xl border border-[#dce6dd] px-3 py-3 uppercase tracking-widest"/></label><label class="block text-sm font-bold">Tu nombre o nickname<input v-model="nickname" maxlength="24" required class="mt-1 w-full rounded-xl border border-[#dce6dd] px-3 py-3" placeholder="Ej. Guitarrista23"/></label><button class="primary w-full justify-center" :disabled="busy">{{busy?'Ingresando…':'Entrar a la pizarra'}}</button></form>
    <p v-if="error" class="mt-3 rounded-xl bg-[#fff1ed] p-3 text-sm text-[#9b4f3c]">{{error}}</p>
  </section>
</div>
</template>
