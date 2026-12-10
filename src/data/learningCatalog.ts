import type { LearningLevel } from '../types/learning'

export type PedagogicalQuestion = {
  id: string
  topic: string
  level: LearningLevel
  prompt: string
  options: string[]
  correct: string
  explanation: string
  formats: ('lesson' | 'assessment' | 'adventure')[]
}

export type LearningUnit = {
  id: string
  title: string
  area: 'harmony' | 'fretboard' | 'staff' | 'rhythm'
  level: LearningLevel
  description: string
  prerequisites: string[]
  objectives: string[]
}

/**
 * Catálogo compartido de contenidos. Las actividades de aprendizaje y las
 * evaluaciones de práctica consumen estas definiciones; las pruebas
 * supervisadas y Catacumbas mantendrán sus respuestas en Supabase.
 */
export const LEARNING_UNITS: LearningUnit[] = [
  {
    id: 'intervals-semitone-tone',
    title: 'Tono y semitono en el mástil',
    area: 'harmony',
    level: 'beginner',
    description: 'Descubre cómo se mide la distancia entre dos notas y localízala en la guitarra.',
    prerequisites: ['open-strings', 'fretboard-natural-notes'],
    objectives: [
      'Reconocer un semitono como la distancia de un traste al siguiente.',
      'Reconocer un tono como la suma de dos semitonos.',
      'Localizar esas distancias en una misma cuerda.',
      'Escuchar y comparar las notas de referencia y de llegada.',
    ],
  },
]

export const INTERVAL_QUESTION_BANK: PedagogicalQuestion[] = [
  {
    id: 'interval-semitone-definition',
    topic: 'semitone',
    level: 'beginner',
    prompt: 'En una misma cuerda, ¿qué distancia hay entre dos trastes consecutivos?',
    options: ['Un semitono', 'Un tono', 'Una tercera', 'Una octava'],
    correct: 'Un semitono',
    explanation: 'Cada traste consecutivo aumenta la altura un semitono.',
    formats: ['lesson', 'assessment', 'adventure'],
  },
  {
    id: 'interval-tone-definition',
    topic: 'tone',
    level: 'beginner',
    prompt: '¿Cuántos semitonos forman un tono?',
    options: ['Uno', 'Dos', 'Tres', 'Cuatro'],
    correct: 'Dos',
    explanation: 'Un tono equivale a dos semitonos; en una misma cuerda, son dos trastes de diferencia.',
    formats: ['lesson', 'assessment', 'adventure'],
  },
  {
    id: 'interval-e-f',
    topic: 'semitone',
    level: 'beginner',
    prompt: 'En la primera cuerda, ¿qué nota encontramos un semitono por encima de Mi al aire?',
    options: ['Fa', 'Fa♯', 'Sol', 'La'],
    correct: 'Fa',
    explanation: 'Mi al aire es la referencia; el primer traste produce Fa, un semitono más arriba.',
    formats: ['lesson', 'assessment', 'adventure'],
  },
  {
    id: 'interval-f-g',
    topic: 'tone',
    level: 'beginner',
    prompt: '¿Qué distancia hay entre Fa y Sol naturales?',
    options: ['Un semitono', 'Un tono', 'Una tercera menor', 'Una cuarta justa'],
    correct: 'Un tono',
    explanation: 'Fa–Fa♯ y Fa♯–Sol son dos semitonos consecutivos; juntos forman un tono.',
    formats: ['lesson', 'assessment', 'adventure'],
  },
  {
    id: 'interval-two-frets',
    topic: 'fretboard',
    level: 'beginner',
    prompt: 'En una misma cuerda, si avanzas dos trastes hacia el puente, ¿cuánto sube la nota?',
    options: ['Un semitono', 'Un tono', 'Una quinta', 'Una octava'],
    correct: 'Un tono',
    explanation: 'Cada traste sube un semitono. Dos trastes equivalen a dos semitonos, es decir, un tono.',
    formats: ['lesson', 'assessment', 'adventure'],
  },
]
