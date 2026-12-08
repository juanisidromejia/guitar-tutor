<script setup lang="ts">
import { computed, ref, watch } from 'vue'

interface FretboardNote {
  string: number
  fret: number
  noteKey: number
  label?: string
  source: 'musicxml' | 'calculated'
  isActive?: boolean
}

const props = defineProps<{ notes: FretboardNote[] }>()
const strings = [
  { number: 1, name: 'Mi agudo' },
  { number: 2, name: 'Si' },
  { number: 3, name: 'Sol' },
  { number: 4, name: 'Re' },
  { number: 5, name: 'La' },
  { number: 6, name: 'Mi grave' },
]
const fretCount = 12
const startFret = ref(1)
const endFret = computed(() => startFret.value + fretCount - 1)

// Scroll the fretboard window only when an active note leaves the visible range.
// A little hysteresis keeps the neck from jumping back and forth between notes.
watch(() => props.notes.map(note => note.fret), frets => {
  const fretted = frets.filter(fret => fret > 0)
  if (!fretted.length) return
  const lowest = Math.min(...fretted)
  const highest = Math.max(...fretted)
  if (highest > endFret.value) {
    startFret.value = Math.max(1, highest - fretCount + 1)
  } else if (lowest < startFret.value) {
    startFret.value = Math.max(1, lowest)
  }
})

const fretX = (fret: number) => {
  // The left edge represents the fret immediately before startFret.
  const localFret = fret - startFret.value + 1
  return 76 + (628 * localFret / fretCount)
}
const noteX = (fret: number) => fret === 0 ? 66 : (fretX(fret - 1) + fretX(fret)) / 2
const stringY = (string: number) => 34 + ((string - 1) / 5) * 200
const activeOpen = (string: number) => props.notes.some(note => note.string === string && note.fret === 0)
const activeFretted = (string: number, fret: number) => props.notes.filter(note => note.string === string && note.fret === fret)
const visibleFrets = computed(() => Array.from({ length: fretCount }, (_, index) => startFret.value + index))
</script>

<template>
  <section class="w-full rounded-xl border border-[#dce8df] bg-[#fbfcfa] p-2 sm:rounded-2xl sm:p-3 shadow-[0_3px_14px_rgba(28,58,40,0.12)]">
    <div class="mb-2 flex flex-wrap items-center justify-between gap-2 px-1">
      <div>
        <p class="text-sm font-bold text-[#40564a]">Mástil virtual</p>
        <p class="text-[11px] text-[#849087]">Trastes {{ startFret }}–{{ endFret }} · Mano izquierda</p>
      </div>
      <span class="rounded-full bg-[#e8f2eb] px-2 py-1 text-[10px] font-semibold text-[#36785e]">Sigue la melodía</span>
    </div>
    <div class="w-full overflow-hidden">
      <svg viewBox="0 0 740 268" role="img" aria-label="Mástil de guitarra, primera cuerda arriba y sexta abajo" class="block w-full min-w-0 h-auto">
        <rect x="62" y="18" width="650" height="232" rx="12" fill="#e9d8b8" />
        <rect x="62" y="18" width="14" height="232" rx="3" fill="#d7c29c" />
        <g v-for="fret in visibleFrets" :key="'fret-' + fret">
          <line :x1="fretX(fret)" y1="22" :x2="fretX(fret)" y2="246" stroke="#8e8068" stroke-width="2" />
          <text :x="(fretX(fret - 1) + fretX(fret)) / 2" y="13" text-anchor="middle" font-size="10" fill="#78816f">{{ fret }}</text>
        </g>
        <g v-for="string in strings" :key="string.number">
          <rect v-if="activeOpen(string.number)" x="78" :y="stringY(string.number) - 8" width="625" height="16" rx="8" fill="#4aa77b" :opacity="props.notes.some(note => note.string === string.number && note.fret === 0 && note.isActive) ? .28 : .10" />
          <line x1="78" :y1="stringY(string.number)" x2="704" :y2="stringY(string.number)" :stroke="activeOpen(string.number) ? (props.notes.some(note => note.string === string.number && note.fret === 0 && note.isActive) ? '#16875b' : '#70a58a') : '#827d70'" :stroke-width="string.number === 6 || string.number === 1 ? 2.8 : 1.8" />
          <text x="48" :y="stringY(string.number) + 4" text-anchor="middle" font-size="12" font-weight="700" fill="#40564a">{{ string.number }}</text>
          <text v-if="activeOpen(string.number)" x="84" :y="stringY(string.number) - 9" font-size="9" font-weight="700" fill="#16875b">al aire</text>
          <g v-for="fret in visibleFrets" :key="string.number + '-' + fret">
            <g v-for="(note, index) in activeFretted(string.number, fret)" :key="string.number + '-' + fret + '-' + index">
              <circle :cx="noteX(fret)" :cy="stringY(string.number)" r="11" :fill="note.isActive ? '#176b5b' : '#78a58f'" stroke="#fff" stroke-width="2" :opacity="note.isActive ? 1 : .72" />
              <text :x="noteX(fret)" :y="stringY(string.number) + 3.5" text-anchor="middle" font-size="10" font-weight="800" fill="#fff">{{ note.fret }}</text>
            </g>
          </g>
        </g>
        <text x="78" y="262" font-size="10" fill="#78816f">{{ startFret === 1 ? 'Cejuela' : 'Vista desplazada' }}</text>
      </svg>
    </div>
    <p class="mt-1 px-1 text-[10px] text-[#87938a]">1.ª cuerda (Mi agudo) arriba · 6.ª cuerda (Mi grave) abajo</p>
  </section>
</template>
