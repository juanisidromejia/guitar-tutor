export interface FingeringInputNote {
  id: string
  pitch: number
  explicitString?: number
  explicitFret?: number
}

export interface FingeringGroup {
  id: string
  notes: FingeringInputNote[]
}

export interface GuitarPosition {
  string: number
  fret: number
  source: 'musicxml' | 'calculated'
  warning?: string
}

export interface FingeringWarning {
  groupId: string
  noteIds: string[]
  code: 'explicit-conflict' | 'string-collision' | 'stretch-exceeded' | 'no-position'
  message: string
}

export interface FingeringResult {
  positions: Map<string, GuitarPosition>
  warnings: FingeringWarning[]
}

const STANDARD_TUNING = [
  { string: 6, openPitch: 40 },
  { string: 5, openPitch: 45 },
  { string: 4, openPitch: 50 },
  { string: 3, openPitch: 55 },
  { string: 2, openPitch: 59 },
  { string: 1, openPitch: 64 },
] as const

const MAX_FRET = 20
const MAX_HAND_SPAN = 4
const SEARCH_LIMIT = 20_000

interface Candidate {
  string: number
  fret: number
}

function candidatesFor(pitch: number): Candidate[] {
  return STANDARD_TUNING
    .map(tuning => ({ string: tuning.string, fret: pitch - tuning.openPitch }))
    .filter(candidate => candidate.fret >= 0 && candidate.fret <= MAX_FRET)
}

/**
 * Resolves a sequence of simultaneous note groups.
 * Explicit MusicXML positions are immutable; automatic notes are optimized
 * against the previous hand position and against other notes in the group.
 */
export function resolveGuitarFingering(groups: FingeringGroup[]): FingeringResult {
  const positions = new Map<string, GuitarPosition>()
  const warnings: FingeringWarning[] = []
  let previousHandPosition: number | null = null
  let previousStringByPitch = new Map<number, number>()

  for (const group of groups) {
    const fixed = new Map<string, Candidate>()
    const automatic: FingeringInputNote[] = []
    const occupiedStrings = new Map<number, string[]>()

    for (const note of group.notes) {
      const hasExplicit = Number.isInteger(note.explicitString) &&
        Number(note.explicitString) >= 1 && Number(note.explicitString) <= 6 &&
        Number.isInteger(note.explicitFret) &&
        Number(note.explicitFret) >= 0 && Number(note.explicitFret) <= MAX_FRET

      if (!hasExplicit) {
        automatic.push(note)
        continue
      }

      const candidate = {
        string: Number(note.explicitString),
        fret: Number(note.explicitFret),
      }
      fixed.set(note.id, candidate)
      positions.set(note.id, { ...candidate, source: 'musicxml' })

      const tuning = STANDARD_TUNING.find(item => item.string === candidate.string)
      if (!tuning || tuning.openPitch + candidate.fret !== note.pitch) {
        warnings.push({
          groupId: group.id,
          noteIds: [note.id],
          code: 'explicit-conflict',
          message: 'La cuerda y el traste escritos en MusicXML no corresponden a la altura de la nota. Se conserva la digitación original.',
        })
      }
      occupiedStrings.set(candidate.string, [...(occupiedStrings.get(candidate.string) || []), note.id])
    }

    for (const [string, noteIds] of occupiedStrings) {
      if (noteIds.length > 1) {
        warnings.push({
          groupId: group.id,
          noteIds,
          code: 'string-collision',
          message: `Hay varias notas simultáneas asignadas explícitamente a la cuerda ${string}. Se conservan las indicaciones del docente.`,
        })
      }
    }

    if (!automatic.length) {
      const frets = [...fixed.values()].map(position => position.fret).filter(fret => fret > 0)
      if (frets.length) previousHandPosition = frets.reduce((sum, fret) => sum + fret, 0) / frets.length
      continue
    }

    const candidateLists = automatic.map(note => {
      const blockedStrings = new Set(occupiedStrings.keys())
      const options = candidatesFor(note.pitch).filter(candidate => !blockedStrings.has(candidate.string))
      return { note, options }
    })

    const missing = candidateLists.filter(item => item.options.length === 0)
    for (const item of missing) {
      warnings.push({
        groupId: group.id,
        noteIds: [item.note.id],
        code: 'no-position',
        message: 'No se encontró una posición disponible en la afinación estándar y el rango de trastes configurado.',
      })
    }

    const solvable = candidateLists.filter(item => item.options.length > 0)
    if (!solvable.length) continue

    // Keep the search bounded while retaining the most promising candidates.
    const ranked = solvable.map(({ note, options }) => ({
      note,
      options: options
        .map(candidate => ({ candidate, cost: candidateCost(candidate, note, previousHandPosition, previousStringByPitch) }))
        .sort((a, b) => a.cost - b.cost)
        .slice(0, 10),
    }))

    let bestScore = Number.POSITIVE_INFINITY
    let best: Candidate[] | null = null
    let visited = 0
    const chosen: Candidate[] = []

    const search = (index: number, score: number, usedStrings: Set<number>) => {
      if (visited++ > SEARCH_LIMIT || score >= bestScore) return
      if (index === ranked.length) {
        const allFretted = [...fixed.values(), ...chosen].map(item => item.fret).filter(fret => fret > 0)
        const span = allFretted.length ? Math.max(...allFretted) - Math.min(...allFretted) : 0
        const total = score + Math.max(0, span - MAX_HAND_SPAN) * 80
        if (total < bestScore) {
          bestScore = total
          best = [...chosen]
        }
        return
      }

      const item = ranked[index]
      for (const option of item.options) {
        const candidate = option.candidate
        if (usedStrings.has(candidate.string)) continue
        chosen.push(candidate)
        const nextUsed = new Set(usedStrings)
        nextUsed.add(candidate.string)
        search(index + 1, score + option.cost, nextUsed)
        chosen.pop()
      }
    }

    search(0, 0, new Set(occupiedStrings.keys()))

    if (!best) {
      // A chord can exceed the physical constraints. Preserve playable
      // individual positions rather than silently omitting its notes.
      const fallback = ranked.map(item => item.options.find(option => !occupiedStrings.has(option.candidate.string))?.candidate)
      for (let index = 0; index < solvable.length; index++) {
        const candidate = fallback[index]
        if (candidate) positions.set(solvable[index].note.id, { ...candidate, source: 'calculated' })
      }
      warnings.push({
        groupId: group.id,
        noteIds: solvable.map(item => item.note.id),
        code: 'stretch-exceeded',
        message: 'No se encontró una combinación simultánea válida. Revisa el acorde y sus digitaciones.',
      })
      continue
    }

    for (let index = 0; index < solvable.length; index++) {
      const note = solvable[index].note
      const candidate = best[index]
      positions.set(note.id, { ...candidate, source: 'calculated' })
    }

    const allChosen = [...fixed.values(), ...best]
    const fretted = allChosen.map(item => item.fret).filter(fret => fret > 0)
    if (fretted.length) {
      const span = Math.max(...fretted) - Math.min(...fretted)
      if (span > MAX_HAND_SPAN) {
        warnings.push({
          groupId: group.id,
          noteIds: group.notes.map(note => note.id),
          code: 'stretch-exceeded',
          message: `La extensión del acorde supera los ${MAX_HAND_SPAN} trastes recomendados.`,
        })
      }
      previousHandPosition = fretted.reduce((sum, fret) => sum + fret, 0) / fretted.length
    }

    for (let index = 0; index < solvable.length; index++) {
      previousStringByPitch.set(solvable[index].note.pitch, best[index].string)
    }
    for (const note of group.notes) {
      const position = positions.get(note.id)
      if (position) previousStringByPitch.set(note.pitch, position.string)
    }
  }

  return { positions, warnings }
}

function candidateCost(
  candidate: Candidate,
  note: FingeringInputNote,
  previousHandPosition: number | null,
  previousStringByPitch: Map<number, number>,
): number {
  let cost = candidate.fret * 0.18
  if (previousHandPosition !== null && candidate.fret > 0) {
    cost += Math.abs(candidate.fret - previousHandPosition) * 3
  }
  const previousString = previousStringByPitch.get(note.pitch)
  if (previousString !== undefined) cost += Math.abs(candidate.string - previousString) * 1.4
  // Position continuity outranks the convenience of an open string.
  if (candidate.fret === 0 && previousHandPosition !== null && previousHandPosition > 2) cost += 2.5
  return cost
}
