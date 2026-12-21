<script setup lang="ts">
import { computed, onUnmounted, ref } from 'vue'
import { Activity, Play, RotateCcw, Volume2 } from 'lucide-vue-next'
import { playRhythm, type RhythmEvent } from '../engines/audio/rhythmSound'

type Stroke = { label: string; symbol: string; units: number; rest?: boolean }
type Pattern = { title: string; level: string; description: string; count: string; strokes: Stroke[] }
const patterns: Pattern[] = [
  { title:'Pulso hacia abajo', level:'Inicial', description:'Un rasgueo hacia abajo por cada pulso. Mantén la mano en movimiento regular y cuenta 1, 2, 3, 4.', count:'1 · 2 · 3 · 4', strokes:[{label:'Abajo',symbol:'↓',units:2},{label:'Abajo',symbol:'↓',units:2},{label:'Abajo',symbol:'↓',units:2},{label:'Abajo',symbol:'↓',units:2}] },
  { title:'Abajo y arriba', level:'Inicial', description:'Divide cada pulso en dos corcheas. Alterna abajo en el pulso y arriba en la subdivisión: 1 y 2 y 3 y 4 y.', count:'1 y 2 y 3 y 4 y', strokes:[{label:'Abajo',symbol:'↓',units:1},{label:'Arriba',symbol:'↑',units:1},{label:'Abajo',symbol:'↓',units:1},{label:'Arriba',symbol:'↑',units:1},{label:'Abajo',symbol:'↓',units:1},{label:'Arriba',symbol:'↑',units:1},{label:'Abajo',symbol:'↓',units:1},{label:'Arriba',symbol:'↑',units:1}] },
  { title:'Pop básico', level:'Intermedio', description:'Combina negras y corcheas. El movimiento de la mano debe seguir siendo continuo, incluso cuando no todas las subdivisiones producen un rasgueo.', count:'1 · 2 y · 3 · 4 y', strokes:[{label:'Abajo',symbol:'↓',units:2},{label:'Abajo',symbol:'↓',units:1},{label:'Arriba',symbol:'↑',units:1},{label:'Abajo',symbol:'↓',units:2},{label:'Abajo',symbol:'↓',units:1},{label:'Arriba',symbol:'↑',units:1}] },
  { title:'Silencio y anticipación', level:'Intermedio', description:'Aprende a conservar el pulso durante una subdivisión sin rasguear. No detengas el movimiento interno de la mano.', count:'1 · (y) · 2 y · 3 · (y) · 4 y', strokes:[{label:'Abajo',symbol:'↓',units:1},{label:'Silencio',symbol:'—',units:1,rest:true},{label:'Abajo',symbol:'↓',units:1},{label:'Arriba',symbol:'↑',units:1},{label:'Abajo',symbol:'↓',units:2},{label:'Silencio',symbol:'—',units:1,rest:true},{label:'Arriba',symbol:'↑',units:1}] },
]
const selected = ref(0)
const bpm = ref(72)
const playing = ref(false)
const activeUnit = ref(-1)
let stopPlayback: (() => void) | null = null
const pattern = computed(() => patterns[selected.value])
const positions = computed(() => {
  let start = 0
  return pattern.value.strokes.map(stroke => {
    const item = { ...stroke, start }
    start += stroke.units
    return item
  })
})
function stop() {
  stopPlayback?.()
  stopPlayback = null
  playing.value = false
  activeUnit.value = -1
}
function play() {
  stop()
  playing.value = true
  const events: RhythmEvent[] = pattern.value.strokes.map(stroke => ({ label: stroke.label, units: stroke.units, rest: stroke.rest }))
  stopPlayback = playRhythm(events, bpm.value, 4, unit => { activeUnit.value = unit }, () => {
    playing.value = false
    activeUnit.value = -1
    stopPlayback = null
  })
}
function selectPattern(index: number) {
  stop()
  selected.value = index
}
onUnmounted(stop)
</script>

<template>
  <div class="page">
    <div class="mb-6 flex items-center gap-3">
      <span class="grid h-12 w-12 place-items-center rounded-2xl bg-[#e8f2eb] text-[#26745a]"><Activity :size="25"/></span>
      <div><p class="eyebrow">Guitarra · Mano derecha</p><h1 class="text-2xl font-black sm:text-3xl">Patrones de rasgueo</h1></div>
    </div>
    <section class="panel p-5 sm:p-7">
      <p class="text-sm leading-6 text-[#687970]">Aprende a coordinar el movimiento de la mano derecha con el pulso. Primero practica sobre cuerdas apagadas; después aplica el patrón a un acorde y finalmente cambia entre dos acordes.</p>
      <div class="mt-5 grid gap-2 sm:grid-cols-2">
        <button v-for="(item,index) in patterns" :key="item.title" class="rounded-xl border p-3 text-left transition" :class="selected === index ? 'border-[#28785e] bg-[#eaf4ed] text-[#23664d] ring-2 ring-[#28785e]/15' : 'border-[#e1e9e2] bg-white'" @click="selectPattern(index)">
          <span class="block text-sm font-extrabold">{{item.title}}</span><span class="mt-1 block text-xs opacity-70">{{item.level}}</span>
        </button>
      </div>
      <div class="mt-6 rounded-2xl bg-[#f3f7f3] p-4 sm:p-6">
        <div class="flex flex-wrap items-start justify-between gap-3">
          <div><span class="text-xs font-black uppercase tracking-wide text-[#54806a]">{{pattern.level}}</span><h2 class="mt-1 text-xl font-black">{{pattern.title}}</h2></div>
          <span class="rounded-full bg-white px-3 py-1.5 text-xs font-bold text-[#527264]">4/4 · 8 subdivisiones</span>
        </div>
        <p class="mt-3 text-sm leading-6 text-[#687970]">{{pattern.description}}</p>
        <div class="mt-5 flex justify-center gap-1">
          <div v-for="(stroke,index) in positions" :key="index" class="flex min-w-0 flex-1 flex-col items-center justify-center rounded-xl border py-3 transition" :class="activeUnit >= stroke.start && activeUnit < stroke.start + stroke.units ? 'border-[#28785e] bg-[#d8eee0]' : 'border-[#e3ebe4] bg-white'" :style="{flex:stroke.units}">
            <span class="text-3xl font-black" :class="stroke.rest ? 'text-[#a4ada6]' : 'text-[#244d3e]'">{{stroke.symbol}}</span>
            <span class="mt-1 text-[10px] font-bold text-[#7c8982]">{{stroke.label}}</span>
          </div>
        </div>
        <p class="mt-3 text-center text-sm font-bold tracking-wide text-[#527264]">{{pattern.count}}</p>
        <div class="mt-5 flex flex-wrap items-end justify-between gap-3">
          <label class="block text-sm font-bold">Tempo: {{bpm}} BPM<input v-model.number="bpm" type="range" min="40" max="120" step="2" class="mt-2 block w-48 accent-[#28785e]"></label>
          <button class="primary min-w-36 justify-center" @click="playing ? stop() : play()"><component :is="playing ? RotateCcw : Play" :size="17"/>{{playing ? 'Detener' : 'Escuchar pulso'}}</button>
        </div>
        <p class="mt-3 flex items-center gap-2 text-xs text-[#7b8981]"><Volume2 :size="15"/> Escucha el pulso y sigue las flechas. La reproducción es una guía rítmica; practica el rasgueo con tu guitarra.</p>
      </div>
      <div class="mt-5 rounded-xl border border-[#e5ece6] p-4">
        <h3 class="font-extrabold">Cómo practicar</h3>
        <ol class="mt-2 list-decimal space-y-1 pl-5 text-sm leading-6 text-[#687970]">
          <li>Apoya suavemente la mano izquierda sobre las cuerdas para apagar su sonido.</li>
          <li>Haz el patrón lentamente, sin perder el pulso entre movimientos.</li>
          <li>Repite con un acorde sencillo y cambia al siguiente acorde sin detener el ritmo.</li>
        </ol>
      </div>
    </section>
  </div>
</template>
