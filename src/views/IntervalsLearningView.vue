<script setup lang="ts">
import { BookOpen, CheckCircle2, Music2 } from 'lucide-vue-next'
import FretboardIntervalPractice from '../components/FretboardIntervalPractice.vue'
import StaffIntervals from '../components/StaffIntervals.vue'
import { LEARNING_UNITS } from '../data/learningCatalog'

const unit = LEARNING_UNITS.find(item => item.id === 'intervals-semitone-tone')!
</script>

<template>
  <div class="page">
    <header class="mb-5">
      <p class="eyebrow">Aprendizaje musical · {{ unit.level === 'beginner' ? 'Principiante' : 'Intermedio' }}</p>
      <h1 class="mt-1 text-2xl font-black sm:text-3xl">{{ unit.title }}</h1>
      <p class="mt-2 max-w-3xl text-sm leading-6 text-[#788780]">{{ unit.description }}</p>
    </header>

    <section class="panel mb-4 p-4 sm:p-5">
      <div class="flex items-center gap-2"><BookOpen class="text-[#34795d]"/><h2 class="text-lg font-black">Primero, comprende la distancia</h2></div>
      <div class="mt-3 grid gap-3 sm:grid-cols-2">
        <article class="rounded-xl bg-[#edf4ee] p-4">
          <p class="text-sm font-black text-[#426c5b]">Semitono</p>
          <p class="mt-1 text-sm leading-6 text-[#567267]">Es la distancia entre dos notas consecutivas en el sistema de trastes. En una misma cuerda, avanzar un traste aumenta la nota un semitono.</p>
          <p class="mt-2 text-lg font-black text-[#176b5b]">Mi → Fa = 1 semitono</p>
        </article>
        <article class="rounded-xl bg-[#f7f4ed] p-4">
          <p class="text-sm font-black text-[#426c5b]">Tono</p>
          <p class="mt-1 text-sm leading-6 text-[#567267]">Un tono equivale a dos semitonos. En una misma cuerda, avanzar dos trastes aumenta la nota un tono.</p>
          <p class="mt-2 text-lg font-black text-[#176b5b]">Fa → Sol = 1 tono</p>
        </article>
      </div>
      <div class="mt-3 rounded-xl border border-[#e6ebe5] p-3">
        <p class="text-sm font-bold">Objetivos de esta unidad</p>
        <ul class="mt-2 grid gap-1.5 text-sm text-[#718078] sm:grid-cols-2">
          <li v-for="objective in unit.objectives" :key="objective" class="flex gap-2"><CheckCircle2 class="shrink-0 text-[#4c9c7c]" :size="16"/>{{ objective }}</li>
        </ul>
      </div>
    </section>

    <FretboardIntervalPractice/>

    <section class="mt-5">
      <div class="mb-3 flex items-center gap-2"><Music2 class="text-[#34795d]"/><div><p class="eyebrow">Ampliación teórica</p><h2 class="text-lg font-black">Conoce otros intervalos</h2></div></div>
      <StaffIntervals/>
    </section>
  </div>
</template>
