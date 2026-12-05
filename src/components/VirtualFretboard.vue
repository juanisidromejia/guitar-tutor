<script setup lang="ts">
export interface FretboardNote {
  string: number
  fret: number
  noteKey: number
  label?: string
  source: 'musicxml' | 'calculated'
}

defineProps<{
  notes: FretboardNote[]
  maxFret?: number
}>()

const strings = [
  { number: 6, name: 'Mi', octave: 'grave' },
  { number: 5, name: 'La', octave: '' },
  { number: 4, name: 'Re', octave: '' },
  { number: 3, name: 'Sol', octave: '' },
  { number: 2, name: 'Si', octave: '' },
  { number: 1, name: 'Mi', octave: 'agudo' },
]
const left = 76
const right = 704
const top = 34
const bottom = 234
const fretCount = 12
const fretX = (fret: number) => left + (right - left) * (1 - Math.pow(2, -fret / 12)) / (1 - Math.pow(2, -fretCount / 12))
const noteX = (fret: number) => fret === 0 ? left - 15 : (fretX(fret - 1) + fretX(fret)) / 2
const stringY = (string: number) => top + ((6 - string) / 5) * (bottom - top)
const activeOpen = (string: number, notes: FretboardNote[]) => notes.some(note => note.string === string && note.fret === 0)
const activeFretted = (string: number, fret: number, notes: FretboardNote[]) => notes.filter(note => note.string === string && note.fret === fret)
</script>

<template>
  <section class="rounded-2xl border border-[#e5ece5] bg-[#fbfcfa] p-3 sm:p-4">
    <div class="mb-3 flex flex-wrap items-center justify-between gap-2">
      <div>
        <p class="text-sm font-bold text-[#40564a]">Mástil virtual</p>
        <p class="text-xs text-[#849087]">Posición de las notas que están sonando</p>
      </div>
      <span class="rounded-full bg-[#e8f2eb] px-2.5 py-1 text-[11px] font-semibold text-[#36785e]">Mano izquierda</span>
    </div>
    <div class="overflow-x-auto">
      <svg viewBox="0 0 740 268" role="img" aria-label="Mástil de guitarra con sexta cuerda arriba y primera cuerda abajo" class="block min-w-[560px] w-full">
        <rect x="62" y="18" width="650" height="232" rx="12" fill="#e9d8b8" />
        <rect x="62" y="18" width="14" height="232" rx="3" fill="#d7c29c" />
        <g v-for="fret in fretCount" :key="'fret-' + fret">
          <line :x1="fretX(fret)" y1="22" :x2="fretX(fret)" y2="246" stroke="#8e8068" stroke-width="2" />
          <text :x="noteX(fret)" y="13" text-anchor="middle" font-size="10" fill="#78816f">{{ fret }}</text>
        </g>
        <g v-for="string in strings" :key="string.number">
          <rect v-if="activeOpen(string.number, notes)" x="78" :y="stringY(string.number) - 8" width="625" height="16" rx="8" fill="#4aa77b" opacity=".16" />
          <line :x1="78" :y1="stringY(string.number)" x2="704" :y2="stringY(string.number)" :stroke="activeOpen(string.number, notes) ? '#16875b' : '#827d70'" :stroke-width="string.number === 6 || string.number === 1 ? 2.8 : 1.8" />
          <text x="48" :y="stringY(string.number) + 4" text-anchor="middle" font-size="12" font-weight="700" fill="#40564a">{{ string.number }}</text>
          <circle v-if="activeOpen(string.number, notes)" cx="78" :cy="stringY(string.number)" r="7" fill="#16875b" stroke="#fff" stroke-width="2" />
          <text v-if="activeOpen(string.number, notes)" x="86" :y="stringY(string.number) - 10" font-size="9" font-weight="700" fill="#16875b">al aire</text>
          <g v-for="fret in fretCount" :key="string.number + '-' + fret">
            <g v-for="(note, index) in activeFretted(string.number, fret, notes)" :key="string.number + '-' + fret + '-' + index">
              <circle :cx="noteX(fret)" :cy="stringY(string.number)" r="11" fill="#176b5b" stroke="#fff" stroke-width="2" />
              <text :x="noteX(fret)" :y="stringY(string.number) + 3.5" text-anchor="middle" font-size="10" font-weight="800" fill="#fff">{{ note.fret }}</text>
            </g>
          </g>
        </g>
        <text x="78" y="262" font-size="10" fill="#78816f">Cejuela</text>
      </svg>
    </div>
    <p class="mt-2 text-[11px] text-[#87938a]">Arriba: 6.ª cuerda (Mi grave) · Abajo: 1.ª cuerda (Mi agudo)</p>
  </section>
</template>
