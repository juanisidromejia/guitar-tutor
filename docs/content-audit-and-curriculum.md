# Auditoría del contenido teórico y rítmico

Rama revisada: `fix/diagnostic-assessment-levels-guitar-notation`  
Fecha: 2026-12-21

## Estado comprobado

- Banco SQL: 60 preguntas protegidas, 20 por nivel.
- Categorías existentes: Pentagrama, Diapasón, Ritmo y Armonía.
- Diagnóstico: selección de nivel principiante/intermedio/avanzado/mixto y cantidad de preguntas; inicio, respuesta y cierre mediante RPC.
- Sesiones docentes: reutilizan el mismo banco y seleccionan por dificultad.
- Ritmo: módulo interactivo existente con pulso, figuras, silencios, corcheas, blancas y lectura combinada; reproducción con tempo configurable.
- Modelo de teoría: existe `musicTheory.ts` con conversión de notas, distancias cromáticas y construcción básica de tríadas.

## Vacíos identificados

1. No hay una lección estructurada que defina teoría musical y escritura musical.
2. Tono y semitono aparecen de forma incidental; falta una secuencia visual, auditiva y aplicada a guitarra.
3. Intervalos aparecen en preguntas aisladas; falta explicar número, cualidad y diferencia entre distancia cromática y escritura interválica.
4. No hay contenido ni preguntas para Axis (I–V–vi–IV) y Sensitive Female (vi–IV–I–V).
5. La sensible como séptimo grado con tendencia de resolución debe enseñarse separada del nombre de la progresión Sensitive Female.
6. El módulo rítmico no enseña patrones de rasgueo ni dirección de mano derecha.
7. El banco actual es casi enteramente de opción múltiple; deben añadirse actividades de escucha, construcción, pentagrama y ejecución, reutilizando los componentes existentes.

## Observaciones de calidad

- Las 60 preguntas se distribuyen en 20 por nivel. Las 12 preguntas originales se clasifican como principiante y las migraciones posteriores completan los niveles intermedio y avanzado.
- La pregunta de cuarta aumentada Do–Fa♯ es correcta; conviene enseñar explícitamente su relación enarmónica con la quinta disminuida.
- La equivalencia de una blanca con cuatro corcheas está correctamente explicada.
- La pregunta de compás 6/8 debe acompañarse de explicación de agrupación en dos pulsos compuestos, no reducirse a contar seis corcheas.

## Próxima implementación

- Commit 1: arquitectura y auditoría pedagógica (este documento y actualización de `learning-architecture.md`).
- Commit 2: lecciones teóricas breves con actividades interactivas, reutilizando pentagrama, diapasón y audio.
- Commit 3: patrones de rasgueo y ampliación segura del banco de preguntas/selección por nivel, sin exponer claves de respuesta ni borrar datos existentes.
