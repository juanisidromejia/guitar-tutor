-- Add foundational theory, interval, harmony-progression and strumming questions.
-- Existing questions (1-60) are preserved; new IDs are append-only.
insert into public.class_question_bank
  (id,difficulty,category,prompt,options,correct_answer,explanation,midi)
values
(61,'beginner','Teoría musical','¿Qué estudia principalmente la teoría musical?','["Cómo se organizan los sonidos, ritmos y acordes","Cómo construir físicamente una guitarra","Cómo aumentar la velocidad sin estudiar"]'::jsonb,'Cómo se organizan los sonidos, ritmos y acordes','La teoría musical ofrece herramientas para comprender, leer, escribir y organizar la música.',null),
(62,'beginner','Pentagrama','¿Cuántas líneas tiene el pentagrama?','["Cuatro","Cinco","Seis","Siete"]'::jsonb,'Cinco','El pentagrama tiene cinco líneas y cuatro espacios. La clave determina los nombres de las notas.',null),
(63,'beginner','Diapasón','En una misma cuerda, ¿qué distancia musical hay entre dos trastes consecutivos?','["Un tono","Un semitono","Una tercera","Una octava"]'::jsonb,'Un semitono','Cada traste consecutivo de la guitarra aumenta o disminuye la altura un semitono.',null),
(64,'beginner','Ritmo','En un patrón de rasgueo, ¿qué indica la flecha ↓?','["Rasgueo hacia abajo","Rasgueo hacia arriba","Silencio","Acento obligatorio"]'::jsonb,'Rasgueo hacia abajo','La flecha hacia abajo indica el movimiento de la mano desde las cuerdas graves hacia las agudas.',null),
(65,'intermediate','Armonía','¿Qué es un intervalo musical?','["La distancia entre dos notas","La velocidad de una canción","La duración de un compás","La combinación de tres acordes"]'::jsonb,'La distancia entre dos notas','El intervalo describe la relación de altura entre dos notas; su nombre depende de la distancia y de la escritura.',null),
(66,'intermediate','Armonía','¿Cuántos semitonos forman un tono?','["Uno","Dos","Tres","Cuatro"]'::jsonb,'Dos','Un tono equivale a dos semitonos consecutivos.',null),
(67,'intermediate','Armonía','¿Cuántos semitonos tiene una tercera menor?','["Dos","Tres","Cuatro","Cinco"]'::jsonb,'Tres','La tercera menor tiene tres semitonos; la tercera mayor tiene cuatro.',null),
(68,'intermediate','Armonía','En una escala mayor, ¿entre qué grados se encuentran los semitonos?','["III–IV y VII–I","I–II y II–III","II–III y V–VI","IV–V y VI–VII"]'::jsonb,'III–IV y VII–I','El patrón de la escala mayor sitúa sus semitonos entre los grados tercero y cuarto, y séptimo y primero.',null),
(69,'advanced','Armonía','¿Cuál es la secuencia de grados de la progresión Axis?','["I–V–vi–IV","vi–IV–I–V","I–IV–V–I","ii–V–I–vi"]'::jsonb,'I–V–vi–IV','Axis utiliza I–V–vi–IV. En Do mayor: Do–Sol–La menor–Fa.',null),
(70,'advanced','Armonía','¿Cuál es la secuencia de grados conocida como Sensitive Female progression?','["I–V–vi–IV","vi–IV–I–V","IV–I–V–vi","I–vi–IV–V"]'::jsonb,'vi–IV–I–V','Sensitive Female es el nombre popular de vi–IV–I–V. En Do mayor: La menor–Fa–Do–Sol.',null),
(71,'advanced','Armonía','En Do mayor, ¿qué nota es la sensible y tiende a resolver hacia la tónica?','["La","Si","Re","Fa"]'::jsonb,'Si','Si es el séptimo grado de Do mayor y se encuentra a un semitono por debajo de Do.',null),
(72,'advanced','Armonía','¿Qué función cumple normalmente el acorde construido sobre el quinto grado (V) en una tonalidad mayor?','["Tónica","Predominante","Dominante","Submediante"]'::jsonb,'Dominante','El acorde V cumple función dominante y suele crear tensión que resuelve hacia la tónica.',null)
on conflict (id) do nothing;
