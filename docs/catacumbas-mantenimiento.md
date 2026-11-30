# Guía de mantenimiento y ampliación — Catacumbas de la Guitarra Sagrada

Esta guía describe **cómo está construido el juego en la versión actual** y qué se puede retocar manualmente. No es una lista de funciones futuras ya implementadas. Las rutas corresponden al repositorio `juanisidromejia/guitar-tutor`.

> Regla de seguridad: no editar ni volver a ejecutar migraciones SQL que ya se aplicaron en Supabase. Las migraciones son el historial de cambios de la base de datos. Para ampliar contenido de forma mantenible, conviene preparar un archivo de contenido editable y un mecanismo de carga en una fase posterior.

## 1. Dónde están las imágenes y hojas de sprites

### Archivos principales

- Hoja de sprites: `public/assets/adventure/adventure-sprites.png`
- Referencia visual y orden de la cuadrícula: `public/assets/adventure/README.md`
- Mapeo de nombres y coordenadas: `src/modules/adventure/assets.ts`
- Uso de las imágenes en la pantalla del juego: `src/views/AdventureGameView.vue`

La hoja actual es PNG con transparencia (RGBA), de **256 × 256 píxeles**, organizada en una cuadrícula de **4 columnas × 4 filas**. Cada celda mide **64 × 64 píxeles**. El juego la muestra con pixel art ampliado y sin suavizado.

### Orden actual de las 16 celdas

| Fila | Columna 1 | Columna 2 | Columna 3 | Columna 4 |
|---|---|---|---|---|
| 1 | Esqueleto | Fantasma con flauta | Dragón rojo | Espíritu musical |
| 2 | Poción de vida | Escudo musical | Llave dorada | Pergamino de pista |
| 3 | Cofre dorado | Gema esmeralda | Monedas de oro | Corazón |
| 4 | Poción azul | Cofre de bronce | Cofre de plata | Estrella dorada |

### Cómo retocar una imagen sin cambiar el código

1. Abrir `adventure-sprites.png` en un editor que conserve transparencia (por ejemplo, GIMP, Krita o Aseprite).
2. Mantener el lienzo en 256 × 256 y las divisiones exactas de 64 × 64.
3. Modificar únicamente el dibujo dentro de su celda. No cambiar el orden de las celdas ni el tamaño del lienzo.
4. Exportar como PNG con transparencia y conservar exactamente el nombre `adventure-sprites.png`.
5. Sustituir el archivo en `public/assets/adventure/`, probar el Preview y comprobar enemigos, inventario, tesoros y podio.

Si se cambia el tamaño, el orden o se agregan celdas, también habrá que adaptar `src/modules/adventure/assets.ts` (posiciones, escala de fondo y claves de recursos). No basta con cambiar la imagen.

### Cómo se conectan los nombres con las imágenes

En `src/modules/adventure/assets.ts`:

- `AdventureAssetKey` enumera las claves visuales.
- `positions` indica la columna y fila de cada clave.
- `adventureEnemyAsset()` asocia el tipo de enemigo con su sprite.
- `adventureAssetForItem()` asocia el `item_key` de un objeto con su sprite.
- `adventurePodiumAsset()` elige el cofre de cada puesto.

Al agregar un objeto visual nuevo, hay que añadir su clave y coordenadas y actualizar el mapeo correspondiente. El valor `item_key` debe coincidir exactamente con el que se usa al crear el premio.

## 2. Dónde están las preguntas de Catacumbas

### Ubicación actual

Las preguntas de la aventura **no están en la tabla general de preguntas de las evaluaciones** (`class_question_bank`). Son desafíos propios del juego y se almacenan en la tabla Supabase:

- `public.adventure_challenges`

Su estructura se creó en:

- `supabase/migrations/202611270003_adventure_game_foundation.sql`

Las preguntas iniciales están dentro de la función SQL `create_adventure_game()` de esa migración. Las preguntas adicionales para enemigos se añadieron mediante:

- `supabase/migrations/202611280010_adventure_inventory_enemy_archetypes.sql`

Esa migración también crea el trigger `seed_adventure_enemy_challenges()`, que incorpora el conjunto adicional cuando se crea una aventura nueva.

**Importante:** las preguntas se insertan al crear cada partida. Por eso, cambiar una migración antigua no es una forma segura de actualizar las partidas existentes y no se debe editar el historial SQL aplicado en Supabase. Para añadir preguntas a futuras aventuras hay que crear una nueva migración o, mejor a futuro, separar el banco de preguntas del código SQL.

### Formato de cada pregunta

Cada registro de `adventure_challenges` utiliza estos campos:

| Campo | Significado | Ejemplo |
|---|---|---|
| `room_index` | Sala a la que pertenece; empieza en 0 | `2` = sala 3 |
| `difficulty` | Nivel: `beginner`, `intermediate`, `advanced` | `intermediate` |
| `variant_key` | Identificador único de la variante dentro de esa sala y partida | `c-scale-g` |
| `prompt` | Enunciado | `¿Qué grado ocupa Mi en Do mayor?` |
| `options` | Arreglo JSON de opciones | `["Segundo","Tercero","Cuarto","Quinto"]` |
| `correct_answer` | Texto exacto de la opción correcta | `Tercero` |
| `explanation` | Explicación pedagógica | `Mi es el tercer grado de Do mayor.` |

El identificador único en la base de datos es la combinación de partida, sala y `variant_key`. La respuesta correcta debe coincidir exactamente con una de las opciones.

### Plantilla para proponer preguntas en Markdown

Puedes preparar nuevas preguntas en un documento Markdown con esta ficha. Es una plantilla de preparación; **todavía no existe un importador automático de Markdown**.

```markdown
## Pregunta: c-scale-g

- Sala: 3
- Nivel: intermediate
- Tema: Escalas
- Enunciado: ¿Qué grado ocupa Mi en Do mayor?
- Opciones:
  - Segundo
  - Tercero
  - Cuarto
  - Quinto
- Respuesta correcta: Tercero
- Explicación: Mi es el tercer grado de Do mayor.
```

También se puede preparar una hoja de cálculo con estas columnas:

`room_index | difficulty | variant_key | category | prompt | option_a | option_b | option_c | option_d | correct_answer | explanation`

Recomendaciones pedagógicas:
- Mantener cuatro opciones claras y una sola respuesta correcta.
- Evitar que la respuesta correcta se distinga por ser más larga o estar mejor redactada.
- Escribir una explicación breve que ayude a aprender, no solo que indique que la respuesta es correcta.
- Usar preguntas diferentes para principiante, intermedio y avanzado.
- Revisar que el contenido corresponda a la sala y al tipo de enemigo previsto.

### Preguntas de enemigos

Los enemigos usan el mismo banco `adventure_challenges`, filtrado por sala y dificultad. Los tipos previstos son:

- Esqueleto (`skeleton`): principiante.
- Espectro (`specter`): intermedio.
- Dragón (`dragon`): avanzado.

Por tanto, para ampliar las preguntas de un enemigo no basta con inventar un tipo nuevo de enemigo: hay que añadir preguntas compatibles con su nivel y con la sala donde puede aparecer.

### Diferencia con las preguntas de las evaluaciones normales

Las evaluaciones normales sí usan `public.class_question_bank`, con sus propias migraciones, entre ellas `supabase/migrations/202611270001_expand_question_bank_and_levels.sql`. No mezclar esas preguntas con las de Catacumbas: son dos bancos distintos y tienen funciones distintas.

## 3. Premios, tesoros y objetos

### Lo que ya se puede hacer desde el panel del maestro del juego

En la pantalla docente de Catacumbas (`src/views/AdventureGameView.vue)) existe el bloque **Colocar un tesoro**. Desde ahí se puede:

1. Elegir una de las seis salas.
2. Escribir el nombre y la descripción del premio.
3. Elegir un tipo de recompensa del selector.
4. Definir cuántos estudiantes pueden reclamarlo (1, 2, 3, 5 o 10 en la interfaz actual).
5. Colocarlo durante la partida.

La función que lo guarda es `create_adventure_treasure()`, definida en `supabase/migrations/202611290014_adventure_scoring_and_room_treasures.sql`. La tabla es `public.adventure_treasures`. Cada premio tiene sala, clave de objeto, nombre, descripción y límite de reclamaciones. La base de datos admite límites de 1 a 50, aunque la interfaz actual ofrece opciones más pequeñas.

### Tipos de premio disponibles actualmente

El selector de tesoros de `AdventureGameView.vue` ofrece estas claves:

| `item_key` | Nombre mostrado | Sprite |
|---|---|---|
| `health_potion` | Poción de vida | Poción de vida |
| `mana_potion` | Poción azul | Poción azul |
| `shield` | Escudo musical | Escudo musical |
| `golden_key` | Llave dorada | Llave dorada |
| `clue_scroll` | Pergamino de pista | Pergamino de pista |
| `treasure_chest` | Cofre del tesoro | Cofre dorado |
| `emerald` | Gema esmeralda | Gema esmeralda |
| `gold_coins` | Monedas de oro | Monedas de oro |
| `heart` | Corazón extra | Corazón |
| `gold_star` | Estrella dorada | Estrella dorada |

El mapeo visual está en `src/modules/adventure/assets.ts`.

**Límite actual de funcionamiento:** que un objeto aparezca en el inventario no significa que tenga un efecto programado. En esta versión, el uso del inventario en `use_adventure_item()` solo permite consumir `health_potion`, que recupera una vida. Los demás objetos pueden servir como premios visuales o coleccionables, pero al intentar usarlos el servidor indica que todavía no tienen un uso habilitado.

### Recompensas automáticas por llegar al tesoro

Los tres primeros estudiantes que llegan a la cámara final reciben automáticamente:

| Puesto | Premio | Puntos |
|---|---|---:|
| 1.º | Tesoro de oro | 100 |
| 2.º | Tesoro de plata | 60 |
| 3.º | Tesoro de bronce | 40 |

Esta lógica está en la función `adventure_award_podium()`, dentro de `supabase/migrations/202611290014_adventure_scoring_and_room_treasures.sql`. Los sprites del podio se seleccionan desde `adventurePodiumAsset()` en `assets.ts`.

Los puntos por combate y por resolver puertas también están definidos en esa migración. No deben confundirse con los objetos del inventario.

### Cómo ampliar el catálogo de premios en una futura modificación

Para que un nuevo premio aparezca correctamente en el juego, normalmente habrá que revisar estos lugares:

1. `src/views/AdventureGameView.vue`: agregar la opción al selector del panel docente y, si corresponde, al selector de regalos.
2. `src/modules/adventure/assets.ts`: agregar la clave visual y su sprite.
3. `src/modules/adventure/types.ts`: actualizar tipos TypeScript si el nuevo objeto requiere una categoría o comportamiento específico.
4. Migración SQL nueva: solo si necesita una regla de uso, efecto, puntuación o validación en el servidor.
5. Pruebas: comprobar que se puede colocar, reclamar, ver en el inventario y usar (si tiene efecto), y que no se duplica ni desaparece incorrectamente.

No se debe prometer que un objeto es una poción, escudo utilizable o llave funcional solo por añadirlo al selector. Cada efecto necesita su propia lógica validada en el servidor.

## 4. Archivos de referencia rápida

| Qué quieres modificar | Archivo o ubicación |
|---|---|
| Dibujo de todos los personajes y objetos | `public/assets/adventure/adventure-sprites.png` |
| Orden y dimensiones de la hoja | `public/assets/adventure/README.md` |
| Claves, coordenadas y asociación de sprites | `src/modules/adventure/assets.ts` |
| Tipos de datos del juego | `src/modules/adventure/types.ts` |
| Pantalla, controles docentes, selector de tesoros e interfaz de juego | `src/views/AdventureGameView.vue` |
| Operaciones del juego contra Supabase | `src/modules/adventure/adventureService.ts` |
| Creación de salas y preguntas iniciales | `supabase/migrations/202611270003_adventure_game_foundation.sql` |
| Preguntas adicionales para enemigos | `supabase/migrations/202611280010_adventure_inventory_enemy_archetypes.sql` |
| Inventario y uso de objetos | `supabase/migrations/202611280010_adventure_inventory_enemy_archetypes.sql` |
| Puntuación, podio y tesoros por sala | `supabase/migrations/202611290014_adventure_scoring_and_room_treasures.sql` |

## 5. Mejoras futuras recomendadas (no implementadas todavía)

Para que el mantenimiento de contenido sea realmente manual y seguro, la evolución recomendada es:

1. **Banco de preguntas editable:** mantener las preguntas en un archivo estructurado (por ejemplo JSON o CSV) o una hoja de cálculo con plantilla fija; validar automáticamente opciones, respuesta correcta, sala y dificultad; después cargar el contenido a Supabase sin editar migraciones históricas.
2. **Catálogo de objetos separado:** tener un catálogo central de premios con nombre, descripción, sprite, tipo y efecto. Así se puede añadir un premio coleccionable sin tocar varias partes de la interfaz; los objetos con poderes tendrían que implementar su efecto y validación.
3. **Catálogo de enemigos y animaciones:** documentar cada sprite, sus variantes y las celdas de animación si la hoja se amplía.
4. **Panel de contenido docente:** en una fase posterior, permitir importar preguntas y administrar premios desde el panel sin editar código.

Estas mejoras son propuestas para una fase posterior. La versión actual puede seguir usándose con estudiantes tal como está; no es necesario hacerlas ahora.
