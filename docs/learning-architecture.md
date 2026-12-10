# Guitar Tutor — arquitectura pedagógica y modelo común

## Objetivo

Construir una plataforma progresiva de aprendizaje musical, desde fundamentos absolutos hasta contenidos avanzados, priorizando el trabajo asincrónico y la reutilización de componentes existentes.

## Principios

1. Una única representación de alturas musicales basada en MIDI.
2. Separar altura sonora de escritura musical: Do♯ y Re♭ pueden compartir MIDI, pero no son la misma grafía ni necesariamente la misma función teórica.
3. Reutilizar los motores actuales de guitarra, pentagrama, audio, ritmo y AlphaTab.
4. Separar contenido, presentación y evaluación.
5. Los ejercicios se describen con metadatos (nivel, área, tema, formato y prerrequisitos) y parámetros configurables.
6. Las respuestas correctas y reglas de calificación de evaluaciones supervisadas permanecen en Supabase, protegidas por RLS/RPC; nunca se incluyen en el bundle del estudiante.

## Inventario actual

| Área | Implementación existente | Evolución prevista |
|---|---|---|
| Alturas | `src/engines/music/pitch.ts` | Mantener MIDI y ampliar grafías/enarmonía en el modelo común |
| Diapasón | `src/engines/guitar/fretboard.ts`, `GuitarFretboard.vue` | Hacer configurable el rango de trastes sin duplicar el componente |
| Pentagrama | `StaffNote.vue` | Acepta grafía explícita de sostenidos, bemoles y dobles alteraciones, conservando la altura MIDI y la transposición de octava de guitarra |
| Audio | `guitarSound.ts` | Reutilizar reproducción de notas |
| Ritmo | `rhythmSound.ts`, `RhythmReadingView.vue` | Ampliar catálogo de patrones y figuras sobre el motor actual |
| Partituras | AlphaTab y biblioteca MusicXML | Crear actividades que reutilicen el reproductor |
| Evaluaciones | `AssessmentView.vue`, sesiones Supabase | Banco etiquetado y selección configurable por nivel/área |

## Modelo musical compartido

Se incorpora `src/engines/music/musicTheory.ts` como capa de dominio ligera, no como un motor de audio o visualización nuevo.

- `SpelledNote`: letra, alteración y octava.
- `noteToMidi` / `midiToNote`: conversión entre grafía y altura sonora.
- `parseNoteName`: lectura de nombres en español o cifrado anglosajón.
- `respellNote`: representación preferida con sostenidos o bemoles.
- `pitchClassDistance`: distancia cromática.
- `buildTriad`: construcción básica de tríadas.

La API anterior `midiName` y `midiHz` de `pitch.ts` se conserva para no romper los módulos actuales. `StaffNote.vue` mantiene su propiedad `midi` y acepta además `spelling` cuando se necesita fijar una grafía concreta (por ejemplo, Re♭4 en lugar de Do♯4); la grafía explícita solo se utiliza si coincide con la altura MIDI indicada.

## Modelo de aprendizaje

`src/types/learning.ts` define metadatos comunes para niveles, áreas, formatos de ejercicio y regiones del diapasón.

### Niveles y secuencia

**Principiante**
- Cuerdas al aire y notas naturales.
- Pentagrama en clave de sol: líneas, espacios y notas sencillas.
- Figuras básicas y silencios.
- Escala mayor, tonos/semitonos y tríadas mayores/menores iniciales.

**Intermedio**
- Notas alteradas, sostenidos, bemoles y enarmonía.
- Regiones del diapasón 5–9.
- Intervalos, escalas y armaduras iniciales.
- Grados, acordes diatónicos, progresiones e inversiones.
- Semicorcheas, puntillos, ligaduras y síncopas.

**Avanzado**
- Ventanas móviles de cinco espacios (por ejemplo 7–11, 8–12, 9–13, 10–14).
- Armaduras, lectura de acordes y fragmentos más complejos.
- Acordes de séptima y cuatro voces, conducción de voces y armonía avanzada.
- Compases compuestos, tresillos, cambios de compás y dictado.

Los niveles no deben ser etiquetas arbitrarias: cada lección declarará prerrequisitos y el docente podrá asignar actividades de refuerzo aunque el estudiante ya tenga un nivel global superior.

## Regiones del diapasón

La región se configura mediante las propiedades `startFret` y `endFret` del componente reutilizable `GuitarFretboard.vue`, con validación de cinco trastes consecutivos. La vista de lectura pentagrama–diapasón utiliza 1–5. La presentación heredada de cuerdas al aire más trastes 1–5 se conserva como valor predeterminado para no alterar los módulos existentes.

La lista `DEFAULT_FRETBOARD_REGIONS` define las regiones disponibles:
- Principiante: 1–5.
- Intermedio: 5–9.
- Avanzado: 7–11, 8–12, 9–13 y 10–14.

El módulo «Notas en el diapasón» permite seleccionar el nivel y la región. Las notas de cada reto se generan a partir de las alturas realmente disponibles en las seis cuerdas dentro de la región elegida, de modo que no se propongan respuestas imposibles.

## Arquitectura de ejercicios

Un ejercicio común tiene:
- Identificador y metadatos pedagógicos.
- Formato de interacción.
- Enunciado y explicación.
- Parámetros de visualización/generación.
- Clave de respuesta separada y protegida cuando se trata de una evaluación supervisada.

Los formatos reutilizan visualizadores existentes: pentagrama, diapasón, audio, patrón rítmico y AlphaTab. Añadir una dificultad o una nueva región debe ser principalmente una modificación de datos/configuración.

## Alcance implementado hasta ahora

- El diapasón existente acepta `startFret` y `endFret` para mostrar cualquier ventana válida de cinco trastes.
- `StaffNote.vue` acepta una grafía explícita mediante `spelling`, sin romper los usos existentes que solo proporcionan `midi`.
- La lección de relación pentagrama–diapasón utiliza la región principiante 1–5.
- El módulo «Notas en el diapasón» incorpora un selector de nivel/región y genera objetivos desde las notas disponibles en esa ventana.
- Se conserva la vista anterior de cuerdas al aire y trastes 1–5 como valor predeterminado del componente para mantener compatibilidad.
- Se mantiene la compatibilidad de los usos existentes de `StaffNote.vue`; la nueva propiedad `spelling` es opcional.
- No se reemplazan las 12 preguntas actuales.
- No se modifica el esquema Supabase ni las migraciones de sesiones.
- No se cambia la navegación ni el diseño general de los módulos existentes.

## Próximas etapas

1. Incorporar ejercicios de notas alteradas en el pentagrama y diapasón, usando la nueva propiedad `spelling` y el modelo común.
2. Ampliar el banco de preguntas con etiquetas de nivel, área, tema y prerrequisitos.
3. Incorporar armonía y reconocimiento de acordes reutilizando el modelo de notas.
4. Ampliar ritmo y lectura con los motores existentes.


## Secuencia inicial «Las seis cuerdas»

La primera lección conserva la exploración auditiva de las seis cuerdas al aire y añade una experiencia interactiva sobre la altura de las notas:

- El estudiante escucha y reconoce las seis cuerdas al aire.
- En la primera cuerda recorre Mi, Fa, Fa♯ y Sol en los trastes 0–3.
- Se explica que cada traste consecutivo equivale a un semitono y que dos semitonos forman un tono.
- Se destaca la distancia natural Mi–Fa (semitono) frente a Fa–Sol (tono), introduciendo Fa♯ como altura intermedia sin exigir todavía el dominio de la notación cromática.
- Se añade una exploración auditiva de las notas naturales disponibles en cada cuerda entre el sonido al aire y el tercer traste; las posiciones cromáticas se reservan para una lección posterior.
- La lección se marca completada después de explorar las seis cuerdas y las cuatro posiciones de la primera cuerda.

La siguiente ampliación pedagógica será una secuencia guiada de notas naturales en primera posición, antes de introducir sostenidos, bemoles y enarmonía. El módulo de identificación de notas en el diapasón permanece separado como práctica configurable por nivel y región.


## Catálogo pedagógico inicial y unidad de intervalos

La primera implementación del catálogo común está en `src/data/learningCatalog.ts`:

- `LEARNING_UNITS` declara identificador, título, área, nivel, descripción, prerrequisitos y objetivos.
- `INTERVAL_QUESTION_BANK` agrupa preguntas por tema y nivel, con explicación y formatos de práctica permitidos.
- Las preguntas de práctica local pueden incluir su clave de respuesta en el cliente. No se deben reutilizar directamente en evaluaciones supervisadas ni en Catacumbas: sus respuestas deben permanecer en Supabase y exponerse mediante RPC que valide la respuesta en el servidor.

La unidad `intervals-semitone-tone` inicia el área de armonía en nivel principiante:

1. Comprensión de semitono y tono.
2. Comparación auditiva de nota de partida y llegada.
3. Localización de la nota de llegada en el diapasón.
4. Cuatro retos iniciales sobre la primera cuerda, incluyendo Mi–Fa y Fa–Sol.
5. Ampliación teórica con la tabla y el cuestionario de intervalos simples ya implementados en `StaffIntervals.vue`.

La vista se publica bajo `/aprendizaje/intervalos` y se incorpora a la ruta principal de aprendizaje. La finalización usa el almacenamiento local existente (`useProgress`), sin crear perfiles de estudiantes ni guardar progreso pedagógico en Supabase.

### Siguiente integración del catálogo

- Tras validar esta unidad, ampliar el banco por tema y nivel.
- Preparar una migración/semilla de preguntas para Supabase a partir de contenidos revisados, sin enviar claves de respuesta al cliente.
- Adaptar la creación de partidas de Catacumbas para seleccionar preguntas por tema y nivel desde el banco servidor.
- Adaptar las pruebas para consumir el mismo catálogo conceptual, manteniendo separadas las claves privadas y los mecanismos de calificación.
