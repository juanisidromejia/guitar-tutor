<script setup lang="ts">
import { Lightbulb, ArrowRight, BookOpen } from 'lucide-vue-next'
import { RouterLink } from 'vue-router'
import ExerciseCard from '../components/ExerciseCard.vue'
import FretboardIntro from '../components/FretboardIntro.vue'
</script>

<template>
  <div class="page">
    <div class="mb-4">
      <p class="eyebrow">Módulo 02 · Orientación en el instrumento</p>
      <h1 class="mt-1 text-2xl font-black">Notas en el diapasón</h1>
      <p class="mt-1 max-w-2xl text-sm leading-5 text-[#788780]">Encuentra en el mástil la nota que escuchas o que aparece indicada. Explora distintas cuerdas y posiciones.</p>
    </div>
    <FretboardIntro />
    <ExerciseCard/>
    <div class="mt-3 flex gap-3 rounded-xl bg-[#edf4ee] p-3 text-xs leading-5 text-[#567267]"><Lightbulb class="shrink-0"/><p><b>Recuerda:</b> cada traste aumenta la nota un semitono. Una misma nota puede aparecer en más de una cuerda y posición.</p></div>
    <section class="panel mt-5 flex flex-col gap-3 p-4 sm:flex-row sm:items-center sm:justify-between sm:p-5">
      <div class="flex items-start gap-3">
        <span class="grid h-10 w-10 shrink-0 place-items-center rounded-xl bg-[#edf4ee] text-[#34795d]"><BookOpen :size="20"/></span>
        <div>
          <p class="text-xs font-extrabold uppercase tracking-wide text-[#5b8b73]">Siguiente módulo · 03</p>
          <h2 class="mt-1 text-base font-black">Notas en el pentagrama</h2>
          <p class="mt-1 text-sm leading-5 text-[#788780]">Continúa aprendiendo a leer las notas en clave de sol y a localizarlas en la guitarra.</p>
        </div>
      </div>
      <RouterLink to="/notas-pentagrama" class="primary inline-flex shrink-0 items-center justify-center gap-2">
        Continuar aprendiendo <ArrowRight :size="17"/>
      </RouterLink>
    </section>
  </div>
</template>
