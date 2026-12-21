<script setup lang="ts">
import { computed, ref } from 'vue'
import { ArrowRight, Play, CheckCircle2, Lightbulb } from 'lucide-vue-next'
import { RouterLink } from 'vue-router'
import { playGuitarNote } from '../engines/audio/guitarSound'

type Chord = {
  id: string; name: string; quality: string; fingers: number[]; frets: number[]; notes: string[]
  tip: string; shape: string; difficulty: string
}
const chords: Chord[] = [
  { id:'C', name:'Do mayor', quality:'Mayor', fingers:[-1,3,2,0,1,0], frets:[0,3,2,0,1,0], notes:['Do','Mi','Sol'], tip:'Mantén los dedos curvados y evita tocar la sexta cuerda. La primera y la tercera quedan al aire.', shape:'x 3 2 0 1 0', difficulty:'Inicial' },
  { id:'G', name:'Sol mayor', quality:'Mayor', fingers:[2,0,0,0,3,4], frets:[3,0,0,0,3,3], notes:['Sol','Si','Re'], tip:'Usa tres dedos: 2 en la sexta cuerda, 3 en la segunda y 4 en la primera, todos en el tercer traste. Las cuerdas quinta, cuarta y tercera quedan al aire.', shape:'3 0 0 0 3 3', difficulty:'Inicial' },
  { id:'D', name:'Re mayor', quality:'Mayor', fingers:[-1,-1,0,1,2,3], frets:[0,0,0,2,3,2], notes:['Re','Fa♯','La'], tip:'Usa el índice en la tercera cuerda, el medio en la primera y el anular en la segunda. Rasguea desde la cuarta cuerda.', shape:'x x 0 2 3 2', difficulty:'Inicial' },
  { id:'A', name:'La mayor', quality:'Mayor', fingers:[-1,0,1,2,3,0], frets:[0,0,2,2,2,0], notes:['La','Do♯','Mi'], tip:'Agrupa los tres dedos en el segundo traste. Rasguea desde la quinta cuerda.', shape:'x 0 2 2 2 0', difficulty:'Inicial' },
  { id:'E', name:'Mi mayor', quality:'Mayor', fingers:[0,2,3,1,0,0], frets:[0,2,2,1,0,0], notes:['Mi','Sol♯','Si'], tip:'Puedes rasguear las seis cuerdas. Es una buena forma para practicar el cambio hacia La menor.', shape:'0 2 2 1 0 0', difficulty:'Inicial' },
  { id:'Am', name:'La menor', quality:'Menor', fingers:[-1,0,2,3,1,0], frets:[0,0,2,2,1,0], notes:['La','Do','Mi'], tip:'La forma se parece a Mi mayor desplazada una cuerda hacia las agudas. Evita la sexta cuerda.', shape:'x 0 2 2 1 0', difficulty:'Inicial' },
  { id:'Em', name:'Mi menor', quality:'Menor', fingers:[0,2,3,0,0,0], frets:[0,2,2,0,0,0], notes:['Mi','Sol','Si'], tip:'Solo necesitas dos dedos. Puedes rasguear las seis cuerdas.', shape:'0 2 2 0 0 0', difficulty:'Inicial' },
  { id:'Dm', name:'Re menor', quality:'Menor', fingers:[-1,-1,0,2,3,1], frets:[0,0,0,2,3,1], notes:['Re','Fa','La'], tip:'Rasguea desde la cuarta cuerda. Cuida que el primer dedo no apague la primera cuerda.', shape:'x x 0 2 3 1', difficulty:'Inicial' },
  { id:'A7', name:'La séptima', quality:'Séptima dominante', fingers:[-1,0,2,0,3,0], frets:[0,0,2,0,2,0], notes:['La','Do♯','Mi','Sol'], tip:'Rasguea desde la quinta cuerda. Deja sonar las cuerdas abiertas y evita la sexta.', shape:'x 0 2 0 2 0', difficulty:'Inicial' },
  { id:'B7', name:'Si séptima', quality:'Séptima dominante', fingers:[-1,2,1,3,0,4], frets:[0,2,1,2,0,2], notes:['Si','Re♯','Fa♯','La'], tip:'Coloca los cuatro dedos con cuidado: quinta cuerda en el segundo traste, cuarta en el primero, tercera en el segundo y primera en el segundo. La segunda cuerda queda al aire.', shape:'x 2 1 2 0 2', difficulty:'Intermedio' },
  { id:'C7', name:'Do séptima', quality:'Séptima dominante', fingers:[-1,3,2,4,1,0], frets:[0,3,2,3,1,0], notes:['Do','Mi','Sol','Si♭'], tip:'Rasguea desde la quinta cuerda. Mantén la primera cuerda al aire.', shape:'x 3 2 3 1 0', difficulty:'Intermedio' },
  { id:'D7', name:'Re séptima', quality:'Séptima dominante', fingers:[-1,-1,0,2,1,3], frets:[0,0,0,2,1,2], notes:['Re','Fa♯','La','Do'], tip:'Rasguea desde la cuarta cuerda. Es una forma compacta de tres dedos.', shape:'x x 0 2 1 2', difficulty:'Inicial' },
  { id:'E7', name:'Mi séptima', quality:'Séptima dominante', fingers:[0,2,3,1,4,0], frets:[0,2,2,1,3,0], notes:['Mi','Sol♯','Si','Re'], tip:'Parte de la posición de Mi mayor: conserva los tres dedos y añade el cuarto dedo en la segunda cuerda, tercer traste. Rasguea las seis cuerdas.', shape:'0 2 2 1 3 0', difficulty:'Inicial' },
  { id:'G7', name:'Sol séptima', quality:'Séptima dominante', fingers:[3,2,0,0,0,1], frets:[3,2,0,0,0,1], notes:['Sol','Si','Re','Fa'], tip:'Rasguea las seis cuerdas. Observa cómo el Fa introduce tensión que suele resolver hacia Do.', shape:'3 2 0 0 0 1', difficulty:'Inicial' },
]
const selectedId = ref('C')
const selected = computed(() => chords.find(chord => chord.id === selectedId.value) ?? chords[0])
const progression = ['G','D','Em','C']
const progressionIndex = ref(0)
const selectedProgressionChord = computed(() => chords.find(chord => chord.id === progression[progressionIndex.value]) ?? chords[0])
const tuning = [40,45,50,55,59,64] // sexta a primera cuerda
function playChord(chord: Chord) {
  const notes = chord.fingers.map((finger, index) => finger < 0 ? null : tuning[index] + chord.frets[index]).filter((midi): midi is number => midi !== null)
  void Promise.all(notes.map((midi, index) => playGuitarNote(midi, 6 - index)))
}
function playSelected() { playChord(selected.value) }
function playProgressionChord() { playChord(selectedProgressionChord.value) }
const fingerLegend = ['Índice','Medio','Anular','Meñique']
</script>

<template>
  <div class="page">
    <header class="mb-5">
      <p class="eyebrow">Módulo · Acompañamiento</p>
      <h1 class="mt-1 text-2xl font-black sm:text-3xl">Aprende tus primeros acordes</h1>
      <p class="mt-2 max-w-2xl text-sm leading-6 text-[#788780]">Aprende a colocar los dedos, reconoce las cuerdas que debes tocar y escucha acordes mayores, menores y de séptima dominante.</p>
    </header>

    <section class="panel p-4 sm:p-6">
      <h2 class="text-lg font-black">Cómo leer un diagrama de acordes</h2>
      <div class="mt-3 grid gap-3 sm:grid-cols-3">
        <div class="rounded-xl bg-[#edf4ee] p-3"><p class="text-2xl font-black text-[#286b54]">●</p><p class="text-sm font-extrabold">Punto y número</p><p class="mt-1 text-xs leading-5 text-[#65796e]">Indica dónde colocar el dedo y qué dedo usar.</p></div>
        <div class="rounded-xl bg-[#edf4ee] p-3"><p class="text-2xl font-black text-[#286b54]">○</p><p class="text-sm font-extrabold">Cuerda al aire</p><p class="mt-1 text-xs leading-5 text-[#65796e]">Toca esa cuerda sin pisar ningún traste.</p></div>
        <div class="rounded-xl bg-[#edf4ee] p-3"><p class="text-2xl font-black text-[#286b54]">×</p><p class="text-sm font-extrabold">Cuerda apagada</p><p class="mt-1 text-xs leading-5 text-[#65796e]">No debes hacer sonar esa cuerda.</p></div>
      </div>
      <p class="mt-3 text-xs leading-5 text-[#788780]">En los diagramas, la sexta cuerda (Mi grave) está a la izquierda y la primera cuerda (Mi agudo) a la derecha. La línea superior representa la cejilla.</p>
    </section>

    <section class="panel mt-4 p-4 sm:p-6">
      <div class="flex flex-wrap items-center justify-between gap-2">
        <div><p class="eyebrow">Explora y escucha</p><h2 class="text-lg font-black">Catorce acordes abiertos esenciales</h2></div>
        <span class="rounded-full bg-[#edf4ee] px-3 py-1 text-xs font-bold text-[#47735e]">4 mayores · 4 menores · 6 séptimas</span>
      </div>
      <div class="mt-4 grid grid-cols-4 gap-2 sm:grid-cols-8">
        <button v-for="chord in chords" :key="chord.id" class="rounded-xl border-2 px-2 py-3 text-center transition" :class="selectedId === chord.id ? 'border-[#4c9c7c] bg-[#edf4ee]' : 'border-[#e5ebe5] bg-white'" @click="selectedId = chord.id">
          <span class="block text-lg font-black text-[#315d4a]">{{chord.id}}</span><span class="mt-1 block text-[10px] text-[#7b8981]">{{chord.quality}}</span>
        </button>
      </div>
      <div class="mt-4 grid gap-4 rounded-2xl bg-[#f5f8f4] p-3 sm:grid-cols-[minmax(0,1fr)_minmax(220px,0.8fr)] sm:p-5">
        <div>
          <div class="flex items-start justify-between gap-2"><div><p class="text-xs font-bold uppercase tracking-wide text-[#54806a]">{{selected.quality}} · {{selected.difficulty}}</p><h3 class="mt-1 text-2xl font-black text-[#315d4a]">{{selected.name}}</h3></div><span class="rounded-full bg-white px-3 py-1 text-xs font-bold text-[#527264]">{{selected.id}}</span></div>
          <div class="mt-3 rounded-xl bg-white p-3">
            <svg viewBox="0 0 300 270" class="mx-auto block w-full max-w-[320px]" role="img" :aria-label="'Diagrama del acorde ' + selected.name">
              <g fill="#718078" font-size="12" text-anchor="middle">
                <text v-for="(finger,index) in selected.fingers" :key="'mark'+index" :x="42+index*43" y="22" font-weight="bold">{{finger < 0 ? '×' : selected.frets[index] === 0 ? '○' : ''}}</text>
                <text v-for="n in 4" :key="'fret'+n" x="18" :y="70+(n-1)*48" text-anchor="middle">{{n}}</text>
              </g>
              <rect x="34" y="38" width="225" height="7" rx="2" fill="#8a6748"/>
              <g stroke="#b99b76" stroke-width="2"><path v-for="n in 6" :key="'f'+n" :d="'M '+(34+(n-1)*45)+' 45 V 238' "/><path v-for="n in 4" :key="'l'+n" :d="'M 34 '+(45+n*48)+' H 259'"/></g>
              <g v-for="(finger,index) in selected.fingers" :key="'dot'+index">
                <circle v-if="finger > 0" :cx="34+index*45" :cy="45+(selected.frets[index]-0.5)*48" r="13" fill="#176b5b" stroke="white" stroke-width="2"/>
                <text v-if="finger > 0" :x="34+index*45" :y="49+(selected.frets[index]-0.5)*48" fill="white" font-size="11" font-weight="bold" text-anchor="middle">{{finger}}</text>
              </g>
              <g fill="#718078" font-size="10" text-anchor="middle"><text x="34" y="258">6ª</text><text x="79" y="258">5ª</text><text x="124" y="258">4ª</text><text x="169" y="258">3ª</text><text x="214" y="258">2ª</text><text x="259" y="258">1ª</text></g>
            </svg>
            <p class="text-center text-[10px] text-[#829087]">Gráfico orientativo · sexta cuerda a la izquierda, primera a la derecha.</p>
          </div>
          <button class="primary mt-3 w-full justify-center" @click="playSelected"><Play :size="17"/> Escuchar {{selected.id}}</button>
        </div>
        <div class="flex flex-col gap-3">
          <div class="rounded-xl bg-white p-3"><p class="text-xs font-black text-[#426c5b]">Notas del acorde</p><p class="mt-2 text-xl font-black text-[#315d4a]">{{selected.notes.join(' · ')}}</p><p class="mt-1 text-xs text-[#788780]">Estas notas forman el sonido del acorde.</p></div>
          <div class="rounded-xl bg-white p-3"><p class="text-xs font-black text-[#426c5b]">Colocación de los dedos</p><ul class="mt-2 space-y-1 text-xs leading-5 text-[#65796e]"><li v-for="(finger,index) in fingerLegend" :key="finger"><b>{{index+1}} · {{finger}}</b></li></ul><p class="mt-2 text-xs leading-5 text-[#65796e]">Los números dentro de los círculos muestran qué dedo usar. Mantén las puntas cerca del traste y presiona justo detrás de él.</p></div>
          <div class="rounded-xl bg-[#edf4ee] p-3"><p class="flex items-center gap-2 text-xs font-black text-[#426c5b]"><Lightbulb :size="15"/> Consejo para practicar</p><p class="mt-1 text-xs leading-5 text-[#567267]">{{selected.tip}}</p></div>
        </div>
      </div>
    </section>

    <section class="panel mt-4 p-4 sm:p-6">
      <p class="eyebrow">Primera progresión</p><h2 class="text-lg font-black">Cuatro acordes para acompañar canciones</h2>
      <p class="mt-1 text-sm leading-5 text-[#788780]">Practica la progresión Sol – Re – Mi menor – Do (G–D–Em–C). Es una secuencia frecuente en canciones populares.</p>
      <div class="mt-4 grid grid-cols-4 gap-2">
        <button v-for="(id,index) in progression" :key="id" class="rounded-xl border-2 p-3 text-center" :class="progressionIndex === index ? 'border-[#4c9c7c] bg-[#edf4ee]' : 'border-[#e5ebe5] bg-white'" @click="progressionIndex = index">
          <span class="block text-xl font-black text-[#315d4a]">{{id}}</span><span class="mt-1 block text-[10px] text-[#718078]">{{index+1}} / 4</span>
        </button>
      </div>
      <div class="mt-3 flex flex-wrap items-center justify-between gap-3 rounded-xl bg-[#f5f8f4] p-3"><div><p class="text-sm font-black text-[#315d4a]">{{selectedProgressionChord.name}}</p><p class="text-xs text-[#718078]">Acorde {{progressionIndex+1}} de la progresión</p></div><button class="secondary" @click="playProgressionChord"><Play :size="15"/> Escuchar acorde</button></div>
      <div class="mt-3 flex flex-wrap gap-2"><button v-for="(_,index) in progression" :key="index" class="secondary" @click="progressionIndex = index">Paso {{index+1}}</button></div>
    </section>

    <section class="panel mt-4 p-4 sm:p-6">
      <h2 class="text-lg font-black">Tu primera rutina de práctica</h2>
      <ol class="mt-3 list-decimal space-y-2 pl-5 text-sm leading-6 text-[#65796e]">
        <li>Forma el acorde y coloca cada dedo con calma.</li>
        <li>Toca las cuerdas una por una para comprobar que todas suenan limpias.</li>
        <li>Rasguea lentamente hacia abajo, manteniendo un pulso constante.</li>
        <li>Cambia al siguiente acorde sin detener el pulso. Empieza con dos acordes y luego practica G–D–Em–C.</li>
      </ol>
      <div class="mt-4 rounded-xl bg-[#edf4ee] p-3 text-xs leading-5 text-[#567267]"><b>Consejo:</b> no intentes tocar rápido desde el principio. Busca que cada nota suene clara, sin zumbidos ni cuerdas apagadas accidentalmente.</div>
    </section>

    <section class="panel mt-4 flex flex-col gap-3 p-4 sm:flex-row sm:items-center sm:justify-between">
      <div><p class="text-xs font-extrabold uppercase tracking-wide text-[#5b8b73]">Siguiente paso</p><p class="mt-1 font-extrabold text-[#244d3e]">Combina acordes con patrones de rasgueo</p><p class="mt-1 text-xs text-[#788780]">Practica cambios de acorde manteniendo el pulso.</p></div>
      <RouterLink to="/rasgueos" class="primary inline-flex shrink-0 items-center justify-center gap-2">Aprender rasgueos <ArrowRight :size="17"/></RouterLink>
    </section>
  </div>
</template>
