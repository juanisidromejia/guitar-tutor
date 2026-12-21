<script setup lang="ts">
import { computed, ref } from 'vue'
import { BookOpen, CheckCircle2, ChevronRight, Music2 } from 'lucide-vue-next'

type Lesson = { id: string; title: string; explanation: string; example: string; question: string; options: string[]; answer: string; feedback: string }
type Level = 'beginner' | 'intermediate' | 'advanced'
const level = ref<Level>('beginner')
const lessonIndex = ref(0)
const choice = ref('')
const checked = ref(false)

const lessons: Record<Level, Lesson[]> = {
  beginner: [
    { id:'theory', title:'¿Qué es la teoría musical?', explanation:'La teoría musical es el conjunto de conceptos que nos ayuda a comprender cómo se organiza la música: sonidos, ritmos, melodías, escalas y acordes. No reemplaza la práctica: nos da herramientas para escuchar, leer, escribir y tocar con mayor comprensión.', example:'Cuando escribimos una melodía en el pentagrama, usamos símbolos para representar la altura y la duración de los sonidos.', question:'¿Para qué sirve principalmente la teoría musical?', options:['Para comprender y organizar la música','Para sustituir la práctica del instrumento','Para tocar siempre más rápido'], answer:'Para comprender y organizar la música', feedback:'La teoría ayuda a comprender lo que escuchamos, leemos, escribimos y tocamos.' },
    { id:'staff', title:'¿Cómo se escribe la música?', explanation:'La notación musical representa sonidos mediante signos. El pentagrama tiene cinco líneas y cuatro espacios; la posición de una nota indica su altura. La clave permite saber qué nombre corresponde a cada línea y espacio. Las figuras y silencios indican duración.', example:'En clave de sol, las líneas desde abajo son Mi–Sol–Si–Re–Fa y los espacios son Fa–La–Do–Mi.', question:'¿Cuántas líneas tiene el pentagrama?', options:['Cuatro','Cinco','Seis'], answer:'Cinco', feedback:'¡Correcto! El pentagrama tiene cinco líneas y cuatro espacios.' },
    { id:'pulse', title:'Pulso, compás y duración', explanation:'El pulso es la unidad regular que sentimos al escuchar música. El compás organiza los pulsos en grupos. Las figuras indican cuánto dura cada sonido y los silencios representan pausas de igual duración.', example:'En 4/4 hay cuatro pulsos de negra por compás. Una blanca dura dos pulsos y una redonda dura cuatro.', question:'En 4/4, ¿cuántos pulsos de negra caben en un compás?', options:['Dos','Tres','Cuatro'], answer:'Cuatro', feedback:'El numerador 4 indica cuatro unidades de pulso en el compás.' },
    { id:'semitone', title:'Tono y semitono', explanation:'El semitono es la distancia más pequeña utilizada habitualmente en la música tonal occidental. En la guitarra equivale a avanzar o retroceder un traste en la misma cuerda. Dos semitonos forman un tono.', example:'En la primera cuerda: Mi al aire → Fa (traste 1) es un semitono; Fa → Sol (traste 1 al 3) es un tono.', question:'¿Cuántos semitonos forman un tono?', options:['Uno','Dos','Tres'], answer:'Dos', feedback:'¡Exacto! Un tono equivale a dos semitonos.' },
  ],
  intermediate: [
    { id:'interval', title:'¿Qué es un intervalo?', explanation:'Un intervalo es la distancia entre dos notas. Su nombre depende de cuántos nombres de nota abarca (segunda, tercera, cuarta...) y su cualidad depende de la distancia exacta y de la escritura (mayor, menor, justa, aumentada o disminuida).', example:'Do–Mi es una tercera mayor: abarca tres nombres de nota y cuatro semitonos. Do–Mi♭ es una tercera menor: tres semitonos.', question:'¿Cuántos semitonos tiene una tercera menor?', options:['Dos','Tres','Cuatro'], answer:'Tres', feedback:'La tercera menor tiene tres semitonos; la tercera mayor tiene cuatro.' },
    { id:'scale', title:'Escalas y grados', explanation:'Una escala es una sucesión ordenada de notas. Cada nota ocupa un grado, que suele representarse con números romanos. La escala mayor sigue el patrón tono–tono–semitono–tono–tono–tono–semitono.', example:'Do mayor: Do–Re–Mi–Fa–Sol–La–Si–Do. Sus grados son I–II–III–IV–V–VI–VII–I.', question:'¿Entre qué grados de la escala mayor aparece un semitono?', options:['III–IV y VII–I','I–II y II–III','IV–V y V–VI'], answer:'III–IV y VII–I', feedback:'La escala mayor tiene semitonos entre III–IV y VII–I.' },
    { id:'triads', title:'Construcción de tríadas', explanation:'Una tríada reúne tres notas separadas por intervalos de tercera. La tríada mayor contiene tercera mayor y quinta justa; la menor, tercera menor y quinta justa.', example:'Do mayor: Do–Mi–Sol. Do menor: Do–Mi♭–Sol.', question:'¿Qué notas forman la tríada de Do menor?', options:['Do–Mi–Sol','Do–Mi♭–Sol','Do–Mi–Sol♯'], answer:'Do–Mi♭–Sol', feedback:'La tercera se baja un semitono: Mi pasa a Mi bemol.' },
  ],
  advanced: [
    { id:'functions', title:'Funciones armónicas', explanation:'En una tonalidad, los acordes cumplen funciones. La tónica (I) ofrece reposo; la predominante (por ejemplo IV o ii) prepara el movimiento; la dominante (V o vii°) crea tensión que suele resolver en la tónica.', example:'En Do mayor: C (I) es tónica, F (IV) es predominante y G o G7 (V/V7) es dominante.', question:'¿Qué grado cumple normalmente la función dominante en una tonalidad mayor?', options:['I','IV','V'], answer:'V', feedback:'El quinto grado es la dominante y suele resolver hacia la tónica.' },
    { id:'axis', title:'Axis progression', explanation:'La progresión conocida como Axis utiliza los grados I–V–vi–IV. Es muy frecuente en canciones pop. En Do mayor, los acordes son Do mayor, Sol mayor, La menor y Fa mayor.', example:'I – V – vi – IV: C – G – Am – F.', question:'¿Cuál es el orden correcto de Axis progression?', options:['I–V–vi–IV','vi–IV–I–V','I–IV–V–I'], answer:'I–V–vi–IV', feedback:'¡Correcto! Axis comienza en la tónica y continúa V–vi–IV.' },
    { id:'sensitive', title:'Sensitive Female progression', explanation:'Este nombre popular se utiliza para la secuencia vi–IV–I–V. Comparte los mismos cuatro acordes de Axis, pero comienza en el sexto grado menor. En Do mayor: La menor, Fa mayor, Do mayor y Sol mayor. El nombre no significa “sensible” en el sentido de la teoría de la escala.', example:'vi – IV – I – V: Am – F – C – G. Compárala con Axis: C – G – Am – F.', question:'¿Qué grado inicia Sensitive Female progression?', options:['I','IV','vi'], answer:'vi', feedback:'La progresión comienza en vi, el acorde menor construido sobre el sexto grado.' },
    { id:'leading', title:'La sensible y su resolución', explanation:'La sensible es el séptimo grado de una escala mayor o menor armónica cuando está a un semitono por debajo de la tónica. Tiene una tendencia melódica a resolver ascendiendo a la tónica. En Do mayor, Si tiende a resolver en Do.', example:'En Do mayor: Si → Do. En La menor armónica: Sol♯ → La.', question:'En Do mayor, ¿qué nota funciona como sensible?', options:['La','Si','Re'], answer:'Si', feedback:'Si es el séptimo grado y está a un semitono de Do.' },
  ],
}
const currentLessons = computed(() => lessons[level.value])
const current = computed(() => currentLessons.value[lessonIndex.value])
function changeLevel(next: Level) {
  level.value = next
  lessonIndex.value = 0
  choice.value = ''
  checked.value = false
}
function choose(value: string) {
  choice.value = value
  checked.value = false
}
function check() { checked.value = true }
function next() {
  if (lessonIndex.value < currentLessons.value.length - 1) lessonIndex.value++
  choice.value = ''
  checked.value = false
}
function previous() {
  if (lessonIndex.value > 0) lessonIndex.value--
  choice.value = ''
  checked.value = false
}
</script>

<template>
  <div class="page">
    <div class="mb-6 flex items-center gap-3">
      <span class="grid h-12 w-12 place-items-center rounded-2xl bg-[#e8f2eb] text-[#26745a]"><BookOpen :size="25"/></span>
      <div><p class="eyebrow">Teoría musical · Aprende paso a paso</p><h1 class="text-2xl font-black sm:text-3xl">Fundamentos de música</h1></div>
    </div>
    <section class="panel p-5 sm:p-7">
      <p class="text-sm leading-6 text-[#687970]">Primero comprende la idea, observa el ejemplo y después comprueba lo aprendido. Puedes recorrer cada nivel a tu ritmo.</p>
      <div class="mt-5 grid grid-cols-3 gap-2">
        <button v-for="item in [{id:'beginner',label:'Nivel 1',sub:'Fundamentos'},{id:'intermediate',label:'Nivel 2',sub:'Construcción'},{id:'advanced',label:'Nivel 3',sub:'Armonía'}]" :key="item.id" class="rounded-xl border p-3 text-left transition" :class="level === item.id ? 'border-[#28785e] bg-[#eaf4ed] text-[#23664d] ring-2 ring-[#28785e]/15' : 'border-[#e1e9e2] bg-white'" @click="changeLevel(item.id as Level)">
          <span class="block text-sm font-black">{{item.label}}</span><span class="mt-1 block text-xs opacity-75">{{item.sub}}</span>
        </button>
      </div>
      <div class="mt-6 flex items-center justify-between gap-3">
        <span class="rounded-full bg-[#edf4ee] px-3 py-1.5 text-xs font-bold text-[#34745b]">Lección {{lessonIndex + 1}} de {{currentLessons.length}}</span>
        <span class="text-xs text-[#819087]">{{level === 'beginner' ? 'Fundamentos' : level === 'intermediate' ? 'Construcción musical' : 'Armonía inicial'}}</span>
      </div>
      <div class="mt-3 h-2 overflow-hidden rounded-full bg-[#edf1ec]"><div class="h-full rounded-full bg-[#398568] transition-all" :style="{width:(lessonIndex + 1) / currentLessons.length * 100 + '%'}"/></div>
      <article class="mt-6 rounded-2xl bg-[#f6f8f5] p-5 sm:p-6">
        <h2 class="text-xl font-black">{{current.title}}</h2>
        <p class="mt-3 text-sm leading-7 text-[#53665c]">{{current.explanation}}</p>
        <div class="mt-4 rounded-xl border border-[#dce9df] bg-white p-4">
          <p class="text-xs font-black uppercase tracking-wide text-[#54806a]">Ejemplo musical</p>
          <p class="mt-2 text-sm font-semibold leading-6 text-[#294b3d]">{{current.example}}</p>
        </div>
      </article>
      <section class="mt-6">
        <div class="flex items-center gap-2"><Music2 :size="18" class="text-[#398568]"/><h3 class="font-extrabold">Comprueba lo aprendido</h3></div>
        <p class="mt-3 text-sm font-semibold text-[#53665c]">{{current.question}}</p>
        <div class="mt-3 grid gap-2 sm:grid-cols-3">
          <button v-for="option in current.options" :key="option" class="rounded-xl border px-4 py-3 text-left text-sm font-bold transition" :class="choice === option ? 'border-[#28785e] bg-[#eaf4ed] text-[#23664d] ring-2 ring-[#28785e]/15' : 'border-[#e1e9e2] bg-white'" @click="choose(option)">{{option}}</button>
        </div>
        <div class="mt-4 flex flex-wrap items-center gap-3">
          <button class="primary" :disabled="!choice" @click="check">Comprobar respuesta</button>
          <span v-if="checked" class="inline-flex items-center gap-2 text-sm font-semibold" :class="choice === current.answer ? 'text-[#28785e]' : 'text-[#9b5b3e]'">
            <CheckCircle2 :size="17"/>{{choice === current.answer ? current.feedback : 'No es correcto todavía. Relee el ejemplo e inténtalo de nuevo.'}}
          </span>
        </div>
      </section>
      <div class="mt-7 flex items-center justify-between border-t border-[#edf1ed] pt-5">
        <button class="secondary" :disabled="lessonIndex === 0" @click="previous">Anterior</button>
        <button class="primary" :disabled="lessonIndex === currentLessons.length - 1" @click="next">Siguiente lección <ChevronRight :size="17"/></button>
      </div>
    </section>
  </div>
</template>
