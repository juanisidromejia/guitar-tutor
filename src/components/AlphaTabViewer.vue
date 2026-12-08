<script setup lang="ts">
import { computed, onBeforeUnmount, onMounted, ref, watch } from 'vue'
import * as alphaTab from '@coderline/alphatab'
import { Pause, Play, RotateCcw, Volume2, Music2, ChevronLeft, ChevronRight } from 'lucide-vue-next'
import VirtualFretboard from './VirtualFretboard.vue'
import { resolveGuitarFingering, type FingeringGroup } from '../utils/guitarFingering'

interface FretboardNote {
  string: number
  fret: number
  noteKey: number
  label?: string
  source: 'musicxml' | 'calculated'
  isActive?: boolean
}

const props = defineProps<{ file: File }>()
const host = ref<HTMLDivElement | null>(null)
const loadingScore = ref(true)
const playerReady = ref(false)
const isPlaying = ref(false)
const error = ref('')
const loadProgress = ref(0)
const scoreTitle = ref('')
const metronomeEnabled = ref(false)
const countInEnabled = ref(false)
const metronomeVolume = ref(0.55)
const playbackSpeed = ref(1)
const scoreTracks = ref<{ index: number; name: string }[]>([])
const selectedTrackIndex = ref(0)
const activeFretboardNotes = ref<FretboardNote[]>([])
const currentTick = ref(0)
const currentBar = ref(1)
const totalBars = ref(1)
const swipeStart = ref<{ x: number; y: number } | null>(null)
const fretboardVisible = ref(true)
const hasFretboardNotes = computed(() => scoreTracks.value.length > 0)
const fingeringWarnings = ref<string[]>([])
let api: any = null
let disposed = false
let positionsByTrackAndPitch = new Map<string, FretboardNote[]>()
let positionQueueIndexes = new Map<string, number>()
let activeMidiNotes = new Map<string, FretboardNote>()
const noteReleaseTimers = new Map<string, ReturnType<typeof setTimeout>>()
const VISUAL_HOLD_MS = 700

function addNotePosition(trackIndex: number, noteKey: number, position: FretboardNote) {
  const key = `${trackIndex}:${noteKey}`
  const positions = positionsByTrackAndPitch.get(key) || []
  positions.push(position)
  positionsByTrackAndPitch.set(key, positions)
}

function indexScoreNotes(score: any) {
  positionsByTrackAndPitch = new Map()
  positionQueueIndexes = new Map()
  activeMidiNotes.clear()
  activeFretboardNotes.value = []
  fingeringWarnings.value = []

  const tracks = Array.from(score?.tracks || []) as any[]
  scoreTracks.value = tracks.map((track, index) => ({
    index,
    name: track.name || `Pista ${index + 1}`,
  }))
  selectedTrackIndex.value = 0

  tracks.forEach((track, trackIndex) => {
    const groups: FingeringGroup[] = []
    const pitchByNoteId = new Map<string, number>()
    let noteSequence = 0

    for (const staff of Array.from(track.staves || []) as any[]) {
      for (const bar of Array.from(staff.bars || []) as any[]) {
        for (const voice of Array.from(bar.voices || []) as any[]) {
          for (const beat of Array.from(voice.beats || []) as any[]) {
            const groupNotes: FingeringGroup['notes'] = []
            for (const note of Array.from(beat.notes || []) as any[]) {
              const calculatedValue = typeof note.calculateRealValue === 'function'
                ? note.calculateRealValue(false, false)
                : undefined
              const noteKey = Number(note.realValue ?? note.realValueWithoutHarmonic ?? calculatedValue)
              if (!Number.isFinite(noteKey)) continue

              const id = `t${trackIndex}-n${noteSequence++}`
              pitchByNoteId.set(id, noteKey)
              const string = Number(note.string)
              const fret = Number(note.fret)
              const hasExplicitPosition =
                Number.isInteger(string) && string >= 1 && string <= 6 &&
                Number.isInteger(fret) && fret >= 0

              groupNotes.push({
                id,
                pitch: noteKey,
                ...(hasExplicitPosition ? { explicitString: string, explicitFret: fret } : {}),
              })
            }
            if (groupNotes.length) {
              groups.push({
                id: `track-${trackIndex}-staff-${groups.length}`,
                notes: groupNotes,
                duration: Number(beat.duration),
              })
            }
          }
        }
      }
    }

    const result = resolveGuitarFingering(groups)
    result.positions.forEach((position, noteId) => {
      const noteKey = pitchByNoteId.get(noteId)
      if (noteKey === undefined) return
      addNotePosition(trackIndex, noteKey, {
        string: position.string,
        fret: position.fret,
        noteKey,
        source: position.source,
      })
    })
    for (const warning of result.warnings) {
      fingeringWarnings.value.push(`Pista ${trackIndex + 1}: ${warning.message}`)
    }
  })
  fingeringWarnings.value = [...new Set(fingeringWarnings.value)]
}

function resolveScoreTrackIndex(midiTrack: number, noteKey: number): number {
  // Keep MIDI track identity exact for multitrack scores: guessing an offset
  // could accidentally display accompaniment notes as the melody.
  if (positionsByTrackAndPitch.has(`${midiTrack}:${noteKey}`)) return midiTrack
  // A single-part score has no ambiguity even if its MIDI wrapper adds a
  // conductor track and shifts the only musical track.
  if (scoreTracks.value.length === 1 && positionsByTrackAndPitch.has(`0:${noteKey}`)) return 0
  return -1
}

function refreshActiveNotes() {
  activeFretboardNotes.value = Array.from(activeMidiNotes.values())
}

function handleMidiEventsPlayed(args: any) {
  if (!api || disposed) return
  const midiTypes = alphaTab.midi.MidiEventType

  for (const event of args?.events || []) {
    if (event.isMetronome || event.isRest) continue
    const noteKey = Number(event.noteKey)
    if (!Number.isFinite(noteKey)) continue

    const trackIndex = resolveScoreTrackIndex(Number(event.track), noteKey)
    if (trackIndex !== selectedTrackIndex.value) continue

    const eventId = `${event.track}:${event.channel}:${noteKey}`
    if (event.type === midiTypes.NoteOn && Number(event.noteVelocity) > 0) {
      const queueKey = `${trackIndex}:${noteKey}`
      const positions = positionsByTrackAndPitch.get(queueKey) || []
      if (!positions.length) continue
      const nextIndex = positionQueueIndexes.get(queueKey) || 0
      const position = positions[nextIndex % positions.length]
      positionQueueIndexes.set(queueKey, nextIndex + 1)
      const pendingRelease = noteReleaseTimers.get(eventId)
      if (pendingRelease) clearTimeout(pendingRelease)
      noteReleaseTimers.delete(eventId)
      activeMidiNotes.set(eventId, { ...position, isActive: true })
    } else if (
      event.type === midiTypes.NoteOff ||
      (event.type === midiTypes.NoteOn && Number(event.noteVelocity) === 0)
    ) {
      const current = activeMidiNotes.get(eventId)
      if (!current) continue
      activeMidiNotes.set(eventId, { ...current, isActive: false })
      const pendingRelease = noteReleaseTimers.get(eventId)
      if (pendingRelease) clearTimeout(pendingRelease)
      const timer = setTimeout(() => {
        activeMidiNotes.delete(eventId)
        noteReleaseTimers.delete(eventId)
        refreshActiveNotes()
      }, VISUAL_HOLD_MS)
      noteReleaseTimers.set(eventId, timer)
    }
  }
  refreshActiveNotes()
}

function clearFretboard() {
  for (const timer of noteReleaseTimers.values()) clearTimeout(timer)
  noteReleaseTimers.clear()
  activeMidiNotes.clear()
  activeFretboardNotes.value = []
  positionQueueIndexes = new Map()
}

function updatePlaybackSpeed(value: number) {
  playbackSpeed.value = Math.min(1.25, Math.max(0.5, value))
  if (api) api.playbackSpeed = playbackSpeed.value
}

function applyMetronome() {
  if (!api) return
  api.metronomeVolume = metronomeEnabled.value ? metronomeVolume.value : 0
  api.countInVolume = countInEnabled.value ? metronomeVolume.value : 0
}

function toggleMetronome() {
  metronomeEnabled.value = !metronomeEnabled.value
  applyMetronome()
}

function updateMetronomeVolume(value: number) {
  metronomeVolume.value = value
  applyMetronome()
}

function toggleCountIn() {
  countInEnabled.value = !countInEnabled.value
  applyMetronome()
}

async function loadScore() {
  if (!host.value) return

  loadingScore.value = true
  playerReady.value = false
  isPlaying.value = false
  error.value = ''
  loadProgress.value = 0
  playbackSpeed.value = 1
  scoreTitle.value = ''
  scoreTracks.value = []
  clearFretboard()

  try {
    if (api) {
      api.destroy()
      api = null
    }
    host.value.innerHTML = ''

    const settings = {
      core: {
        fontDirectory: `${import.meta.env.BASE_URL}font/`,
      },
      player: {
        enablePlayer: true,
        soundFont: `${import.meta.env.BASE_URL}soundfont/sonivox.sf2`,
        scrollElement: host.value,
      },
      display: {
        scale: 1,
        padding: window.matchMedia('(max-width: 640px)').matches ? [2, 4] : [16, 18],
      },
    }

    api = new alphaTab.AlphaTabApi(host.value, settings)
    api.playbackSpeed = playbackSpeed.value
    api.playerReady.on(() => {
      if (!disposed) {
        playerReady.value = true
        applyMetronome()
      }
    })
    api.scoreLoaded.on((score: any) => {
      if (!disposed) {
        scoreTitle.value = score.title || props.file.name
        totalBars.value = Math.max(1, score.masterBars?.length || 1)
        currentBar.value = 1
        currentTick.value = 0
        indexScoreNotes(score)
        loadingScore.value = false
      }
    })
    api.playerPositionChanged.on((position: any) => {
      const tick = Number(position?.currentTick ?? api?.tickPosition ?? 0)
      currentTick.value = tick
      const bars = api?.score?.masterBars || []
      let index = 0
      for (let i = 0; i < bars.length; i++) {
        if (Number(bars[i].start) <= tick) index = i
        else break
      }
      currentBar.value = index + 1
    })
    api.playerFinished.on(() => {
      if (!disposed) {
        isPlaying.value = false
        clearFretboard()
      }
    })
    api.midiEventsPlayedFilter = [
      alphaTab.midi.MidiEventType.NoteOn,
      alphaTab.midi.MidiEventType.NoteOff,
    ]
    api.midiEventsPlayed.on(handleMidiEventsPlayed)
    api.soundFontLoad?.on((event: any) => {
      if (!disposed && event.total > 0) {
        loadProgress.value = Math.round((event.loaded / event.total) * 100)
      }
    })

    const bytes = new Uint8Array(await props.file.arrayBuffer())
    if (disposed) return

    let trackIndexes: number[] | undefined
    if (/\.(xml|musicxml)$/i.test(props.file.name)) {
      const xmlText = new TextDecoder().decode(bytes)
      const xmlDocument = new DOMParser().parseFromString(xmlText, 'application/xml')
      const partCount = xmlDocument.querySelectorAll('part-list > score-part').length
      if (partCount > 1) {
        trackIndexes = Array.from({ length: partCount }, (_, index) => index)
      }
    }

    const accepted = api.load(bytes, trackIndexes)
    if (!accepted) throw new Error('AlphaTab no reconoció el contenido del archivo.')
  } catch (cause) {
    error.value = cause instanceof Error ? cause.message : 'No se pudo abrir la partitura.'
    loadingScore.value = false
  }
}

function togglePlayback() {
  if (!api || !playerReady.value) return
  if (isPlaying.value) {
    api.pause()
    isPlaying.value = false
  } else if (api.play()) {
    isPlaying.value = true
  }
}

function seekBar(direction: number) {
  if (!api || !playerReady.value) return
  const bars = api.score?.masterBars || []
  if (!bars.length) return
  let index = 0
  for (let i = 0; i < bars.length; i++) {
    if (Number(bars[i].start) <= Number(api.tickPosition || 0)) index = i
    else break
  }
  const target = Math.max(0, Math.min(bars.length - 1, index + direction))
  api.tickPosition = Number(bars[target].start)
  currentBar.value = target + 1
  currentTick.value = Number(bars[target].start)
  api.scrollToCursor?.()
}

function onScorePointerDown(event: PointerEvent) {
  swipeStart.value = { x: event.clientX, y: event.clientY }
}

function onScorePointerUp(event: PointerEvent) {
  if (!swipeStart.value) return
  const dx = event.clientX - swipeStart.value.x
  const dy = event.clientY - swipeStart.value.y
  swipeStart.value = null
  if (Math.abs(dx) > 55 && Math.abs(dx) > Math.abs(dy) * 1.3) {
    seekBar(dx < 0 ? 1 : -1)
  }
}

function stopPlayback() {
  if (!api) return
  api.stop()
  isPlaying.value = false
  currentTick.value = 0
  currentBar.value = 1
  clearFretboard()
}

watch(selectedTrackIndex, clearFretboard)
onMounted(loadScore)
watch(() => props.file, loadScore)
onBeforeUnmount(() => {
  disposed = true
  if (api) {
    api.destroy()
    api = null
  }
})
</script>

<template>
  <div class="score-player-shell space-y-2 sm:space-y-3">
    <header class="flex min-w-0 items-center justify-between gap-2 px-1">
      <div class="min-w-0">
        <p class="truncate text-sm font-bold text-[#52685c]">{{ scoreTitle || file.name }}</p>
        <p class="text-[11px] text-[#829087]">Partitura MusicXML · Compás {{ currentBar }} de {{ totalBars }}</p>
      </div>
      <button v-if="hasFretboardNotes" class="secondary shrink-0 !px-3 !py-2 text-xs" type="button" :aria-pressed="fretboardVisible" @click="fretboardVisible = !fretboardVisible">
        {{ fretboardVisible ? 'Ocultar mástil' : 'Ver mástil' }}
      </button>
    </header>

    <details class="score-options rounded-lg border border-[#e5ece5] bg-[#f8faf8]">
      <summary class="cursor-pointer px-3 py-2 text-xs font-semibold text-[#52685c]">Opciones de reproducción y pistas</summary>
      <div class="grid gap-3 border-t border-[#e5ece5] p-3 sm:grid-cols-2">
        <div class="space-y-3">
          <div class="space-y-1">
            <div class="flex items-center justify-between gap-2">
              <label for="playback-speed" class="text-xs font-semibold text-[#52685c]">Velocidad de reproducción</label>
              <span class="rounded-full bg-[#e8f2eb] px-2 py-1 text-xs font-bold tabular-nums text-[#36785e]">{{ playbackSpeed.toFixed(2).replace(/0$/, '') }}×</span>
            </div>
            <input id="playback-speed" class="w-full accent-[#43866a]" type="range" min="0.5" max="1.25" step="0.05" :value="playbackSpeed" :disabled="!playerReady" @input="updatePlaybackSpeed(Number(($event.target as HTMLInputElement).value))">
            <div class="flex justify-between text-[10px] text-[#87938a]"><span>0.5× lento</span><span>1× normal</span><span>1.25×</span></div>
          </div>
          <div class="space-y-2">
          <div class="flex items-center justify-between gap-2">
            <span class="text-xs font-semibold text-[#64776b]">Metrónomo</span>
            <button class="secondary !px-3 !py-1.5 text-xs" :disabled="!playerReady" :aria-pressed="metronomeEnabled" @click="toggleMetronome">
              {{ metronomeEnabled ? 'Desactivar' : 'Activar' }}
            </button>
          </div>
          <label class="block text-xs text-[#64776b]">
            Volumen {{ Math.round(metronomeVolume * 100) }}%
            <input class="mt-1 w-full accent-[#43866a]" type="range" min="0" max="1" step="0.05" :value="metronomeVolume" :disabled="!playerReady || !metronomeEnabled" @input="updateMetronomeVolume(Number(($event.target as HTMLInputElement).value))">
          </label>
          <label class="flex items-center gap-2 text-xs text-[#52685c]">
            <input type="checkbox" class="h-4 w-4 accent-[#43866a]" :checked="countInEnabled" :disabled="!playerReady" @change="toggleCountIn">
            Cuenta previa
          </label>
          </div>
        </div>
        <div v-if="scoreTracks.length > 1" class="space-y-1">
          <label for="melody-track" class="text-xs font-semibold text-[#52685c]">Pista que sigue el mástil</label>
          <select id="melody-track" v-model.number="selectedTrackIndex" class="w-full rounded-lg border border-[#dce6dd] bg-white px-3 py-2 text-sm text-[#40564a]">
            <option v-for="track in scoreTracks" :key="track.index" :value="track.index">{{ track.name }}</option>
          </select>
          <p class="text-[11px] text-[#849087]">El mástil sigue solo la pista seleccionada.</p>
        </div>
      </div>
    </details>

    <details v-if="fingeringWarnings.length" class="rounded-lg border border-amber-200 bg-amber-50 px-3 py-2 text-xs text-amber-900">
      <summary class="cursor-pointer font-semibold">Revisar digitación automática ({{ fingeringWarnings.length }})</summary>
      <ul class="mt-2 list-disc space-y-1 pl-4">
        <li v-for="warning in fingeringWarnings.slice(0, 4)" :key="warning">{{ warning }}</li>
      </ul>
      <p v-if="fingeringWarnings.length > 4" class="mt-1">Hay {{ fingeringWarnings.length - 4 }} advertencias adicionales.</p>
    </details>

    <div v-if="loadingScore" class="rounded-xl bg-[#f2f6f2] px-4 py-3 text-sm text-[#63776b]">
      <div class="flex items-center gap-2"><Volume2 :size="16" /><span>Cargando partitura y preparando el sonido…</span></div>
      <div v-if="loadProgress > 0" class="mt-2 h-1.5 overflow-hidden rounded-full bg-[#dce8de]">
        <div class="h-full rounded-full bg-[#43866a]" :style="{ width: loadProgress + '%' }" />
      </div>
    </div>
    <p v-if="!loadingScore && !playerReady && !error" class="rounded-xl bg-[#f2f6f2] p-3 text-xs text-[#63776b]">La partitura está abierta. El reproductor está preparando el instrumento…</p>
    <p v-if="error" class="rounded-xl bg-red-50 p-4 text-sm text-red-700">{{ error }}</p>

    <section class="score-pane rounded-xl border border-[#e5ece5] bg-white" @pointerdown="onScorePointerDown" @pointerup="onScorePointerUp" @pointercancel="swipeStart = null">
      <div ref="host" class="alpha-tab-host max-w-full overflow-auto rounded-xl bg-white" />
      <p class="px-2 pb-1 text-center text-[10px] text-[#9aa69e] sm:hidden">Desliza a izquierda o derecha para cambiar de compás</p>
    </section>

    <div class="flex flex-wrap items-center justify-between gap-2 border-t border-[#edf1ec] pt-2">
      <p class="text-[11px] text-[#829087]">El cursor sigue la música durante la reproducción.</p>
      <a href="https://alphatab.net" target="_blank" rel="noopener noreferrer" class="text-[11px] font-semibold text-[#638174] underline underline-offset-2">Powered by alphaTab</a>
    </div>

    <div v-if="fretboardVisible && hasFretboardNotes" class="fretboard-pane w-full">
      <VirtualFretboard :notes="activeFretboardNotes" />
    </div>

    <nav class="playback-dock" aria-label="Controles de reproducción">
      <label class="dock-speed-wrap" aria-label="Velocidad">
        <span>Vel.</span>
        <select class="dock-speed" :value="playbackSpeed" :disabled="!playerReady" aria-label="Velocidad de reproducción" @change="updatePlaybackSpeed(Number(($event.target as HTMLSelectElement).value))">
          <option value="0.5">0.5×</option>
          <option value="0.75">0.75×</option>
          <option value="1">1×</option>
          <option value="1.25">1.25×</option>
        </select>
      </label>
      <button class="dock-button" type="button" :disabled="!playerReady || currentBar <= 1" aria-label="Compás anterior" @click="seekBar(-1)">
        <ChevronLeft :size="20" /><span>Anterior</span>
      </button>
      <button class="dock-play" type="button" :disabled="!playerReady" :aria-label="isPlaying ? 'Pausar' : 'Reproducir'" @click="togglePlayback">
        <Pause v-if="isPlaying" :size="23" /><Play v-else :size="23" />
      </button>
      <button class="dock-button" type="button" :disabled="!playerReady || currentBar >= totalBars" aria-label="Compás siguiente" @click="seekBar(1)">
        <ChevronRight :size="20" /><span>Siguiente</span>
      </button>
      <button class="dock-stop" type="button" :disabled="!playerReady" aria-label="Detener y volver al inicio" @click="stopPlayback">
        <RotateCcw :size="18" /><span>Inicio</span>
      </button>
    </nav>
  </div>
</template>

<style>
.score-player-shell {
  min-height: 0;
  padding-bottom: 0;
}
.score-pane {
  min-height: 0;
  touch-action: pan-y;
}
.score-pane .alpha-tab-host {
  height: clamp(190px, 36dvh, 310px);
  min-height: 190px;
  overflow: auto;
  overscroll-behavior: contain;
}
.fretboard-pane {
  max-width: 960px;
  margin: 0 auto;
}
.fretboard-pane > section {
  padding: 6px 8px;
}
.fretboard-pane svg {
  max-height: clamp(112px, 20dvh, 170px);
}
.score-options summary,
details summary {
  list-style-position: inside;
}
.playback-dock {
  position: fixed;
  z-index: 50;
  inset-inline: 0;
  bottom: 0;
  display: flex;
  align-items: center;
  justify-content: center;
  gap: clamp(8px, 3vw, 22px);
  padding: 9px 12px calc(9px + env(safe-area-inset-bottom));
  border-top: 1px solid #dce8df;
  background: rgb(250 252 249 / 96%);
  box-shadow: 0 -5px 20px rgb(30 55 38 / 10%);
  backdrop-filter: blur(12px);
}
 .dock-speed-wrap {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 1px;
  color: #718176;
  font-size: 9px;
  font-weight: 600;
}
.dock-speed {
  width: 58px;
  border: 1px solid #dce8df;
  border-radius: 8px;
  background: white;
  padding: 4px 2px;
  color: #40564a;
  font-size: 11px;
  text-align: center;
}
.dock-speed:disabled { opacity: .4; }
.dock-button,
.dock-stop {
  display: flex;
  min-width: 54px;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 1px;
  border: 0;
  background: transparent;
  color: #52685c;
  font-size: 10px;
  font-weight: 600;
}
.dock-button:disabled,
.dock-stop:disabled {
  opacity: .35;
}
.dock-play {
  display: grid;
  width: 48px;
  height: 48px;
  place-items: center;
  border-radius: 999px;
  background: #43866a;
  color: white;
  box-shadow: 0 2px 8px rgb(30 80 55 / 22%);
}
.dock-play:disabled { opacity: .4; }
.alpha-tab-host .at-cursor-bar { background: rgb(182 229 199 / 28%); }
.alpha-tab-host .at-cursor-beat { width: 3px; background: #176b5b; }
.alpha-tab-host .at-highlight * { fill: #176b5b; stroke: #176b5b; }
.alpha-tab-host svg { max-width: 100%; height: auto; }
@media (min-width: 768px) {
  .score-pane .alpha-tab-host { height: min(62dvh, 700px); }
  .fretboard-pane svg { max-height: none; }
  .playback-dock { inset-inline: auto 24px; bottom: 18px; width: max-content; border: 1px solid #dce8df; border-radius: 18px; padding: 10px 18px; }
}
</style>
