<script setup lang="ts">
import { computed, ref } from 'vue'
import { CheckCircle2, Volume2, XCircle, ArrowRight } from 'lucide-vue-next'
import GuitarFretboard from './GuitarFretboard.vue'
import { playGuitarNote } from '../engines/audio/guitarSound'
import { midiName } from '../engines/music/pitch'
import { useProgress } from '../composables/useProgress'
import { INTERVAL_QUESTION_BANK } from '../data/learningCatalog'

type Challenge = { label: string; from: number; to: number; fromFret: number; toFret: number; string: number; interval: string; semitones: number }
const challenges: Challenge[] = [
  { label: 'Un semitono por encima de Mi', from: 64, to: 65, fromFret: 0, toFret: 1, string: 1, interval: 'semitono', semitones: 1 },
  { label: 'Un tono por encima de Fa', from: 65, to: 67, fromFret: 1, toFret: 3, string: 1, interval: 'tono', semitones: 2 },
  { label: 'Un semitono por encima de Fa', from: 65, to: 66, fromFret: 1, toFret: 2, string: 1, interval: 'semitono', semitones: 1 },
  { label: 'Un tono por encima de Mi', from: 64, to: 66, fromFret: 0, toFret: 2, string: 1, interval: 'tono', semitones: 2 },
]
const { record, complete } = useProgress()
const index = ref(0)
const selected = ref<{ string: number; fret: number; midi: number } | null>(null)
const feedback = ref<'correct' | 'wrong' | null>(null)
const completed = ref(false)
const score = ref(0)
const current = computed(() => challenges[index.value])
const targetName = computed(() => midiName(current.value.to))
const referenceName = computed(() => midiName(current.value.from))
const question = computed(() => INTERVAL_QUESTION_BANK.find(item => item.id === (current.value.interval === 'tono' ? 'interval-tone-definition' : 'interval-semitone-definition'))!)

function listenReference() { void playGuitarNote(current.value.from, current.value.string) }
function choose(position: { string: number; fret: number; midi: number }) {
  if (feedback.value === 'correct' || completed.value) return
  selected.value = position
  void playGuitarNote(position.midi, position.string)
  const ok = position.midi === current.value.to
  feedback.value = ok ? 'correct' : 'wrong'
  record(ok)
  if (ok) {
    score.value++
    if (index.value === challenges.length - 1) {
      completed.value = true
      complete(5)
    }
  }
}
function next() {
  if (index.value >= challenges.length - 1) return
  index.value++
  selected.value = null
  feedback.value = null
}
function restart() {
  index.value = 0
  selected.value = null
  feedback.value = null
  completed.value = false
  score.value = 0
}
</script>

<template>
  <section class="panel p-3 sm:p-5">
    <div class="flex flex-wrap items-center justify-between gap-2">
      <div>
        <p class="eyebrow">Actividad práctica · Primera cuerda</p>
        <h2 class="text-lg font-black">Encuentra la distancia en el mástil</h2>
      </div>
      <span class="rounded-full bg-[#edf4ee] px-3 py-1 text-xs font-bold text-[#426c5b]">Reto {{ index + 1 }} / {{ challenges.length }}</span>
    </div>
    <div class="mt-3 h-2 overflow-hidden rounded-full bg-[#edf1ec]">
      <div class="h-full rounded-full bg-[#4c9c7c] transition-all" :style="{ width: ((index + (feedback === 'correct' ? 1 : 0)) / challenges.length * 100) + '%' }"/>
    </div>

    <div v-if="!completed" class="mt-4 rounded-xl bg-[#f5f8f4] p-3 sm:p-4">
      <p class="text-xs font-bold uppercase tracking-wide text-[#718078]">Busca esta nota</p>
      <p class="mt-1 text-xl font-black text-[#176b5b]">{{ current.label }}</p>
      <div class="mt-3 flex flex-wrap items-center gap-3">
        <div class="rounded-lg bg-white px-3 py-2">
          <p class="text-[10px] font-bold uppercase text-[#829087]">Nota de partida</p>
          <p class="text-lg font-black">{{ referenceName.name }}{{ referenceName.octave }}</p>
        </div>
        <button class="secondary flex items-center gap-2" @click="listenReference"><Volume2 :size="17"/> Escuchar referencia</button>
        <div class="rounded-lg bg-white px-3 py-2">
          <p class="text-[10px] font-bold uppercase text-[#829087]">Distancia</p>
          <p class="text-lg font-black">{{ current.semitones }} {{ current.semitones === 1 ? 'semitono' : 'semitonos' }}</p>
        </div>
      </div>
    </div>

    <div v-if="!completed" class="mt-4">
      <div class="mb-2 flex items-center justify-between">
        <h3 class="text-sm font-extrabold">Pulsa la nota de llegada en el diapasón</h3>
        <span class="text-[10px] text-[#829087]">Cuerda 1 · Trastes 0–5</span>
      </div>
      <GuitarFretboard :start-fret="0" :end-fret="5" :selected="selected" :completed-positions="[{ string: current.string, fret: current.fromFret }]" @select="choose"/>
    </div>

    <div v-if="feedback === 'wrong'" class="mt-3 flex items-start gap-2 rounded-xl bg-[#fff1e9] p-3 text-[#a14f2d]">
      <XCircle class="mt-0.5 shrink-0"/>
      <div><p class="text-sm font-bold">Todavía no. Escucha de nuevo la nota de partida.</p><p class="mt-1 text-xs">Cada traste consecutivo equivale a un semitono. Comprueba la distancia solicitada y vuelve a intentarlo.</p></div>
      <button class="ml-auto text-xs font-bold underline" @click="feedback = null; selected = null">Reintentar</button>
    </div>
    <div v-if="feedback === 'correct' && !completed" class="mt-3 flex items-start gap-2 rounded-xl bg-[#e9f5ed] p-3 text-[#226447]">
      <CheckCircle2 class="mt-0.5 shrink-0"/>
      <div class="flex-1"><p class="text-sm font-bold">¡Correcto! Has encontrado {{ targetName.name }}{{ targetName.octave }}.</p><p class="mt-1 text-xs">La distancia es de {{ current.semitones }} {{ current.semitones === 1 ? 'semitono' : 'semitonos' }}: {{ current.interval }}.</p></div>
      <button class="primary flex items-center gap-1.5" @click="next">Siguiente <ArrowRight :size="15"/></button>
    </div>
    <div v-if="completed" class="mt-4 rounded-xl bg-[#edf4ee] p-5 text-center">
      <CheckCircle2 class="mx-auto text-[#28785e]" :size="30"/>
      <p class="eyebrow mt-2">Unidad completada</p>
      <h3 class="mt-1 text-2xl font-black">{{ score }} / {{ challenges.length }}</h3>
      <p class="mt-2 text-sm text-[#718078]">Ya puedes reconocer un semitono y un tono en la primera cuerda.</p>
      <button class="primary mt-4" @click="restart">Practicar otra vez</button>
    </div>
    <p class="mt-3 text-xs leading-5 text-[#829087]">{{ question.explanation }}</p>
  </section>
</template>
