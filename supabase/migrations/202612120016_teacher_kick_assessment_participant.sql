-- Allow the teacher to remove a participant from a regular assessment session.
alter table public.participants
  add column if not exists kicked_at timestamptz;

create or replace function public.kick_class_participant(
  p_session_id uuid,
  p_participant_id uuid
) returns jsonb
language plpgsql
security definer
set search_path=public
as $$
declare
  v_participant public.participants;
begin
  if not public.is_authorized_teacher()
     or not exists (
       select 1 from public.sessions
       where id=p_session_id and owner_id=auth.uid()
     ) then
    raise exception 'No tienes permisos para expulsar participantes de esta sesión.';
  end if;

  select * into v_participant
  from public.participants
  where id=p_participant_id and session_id=p_session_id
  for update;

  if not found then
    raise exception 'No se encontró al participante seleccionado.';
  end if;

  if v_participant.kicked_at is not null then
    return jsonb_build_object('success',true,'already_kicked',true);
  end if;

  update public.participants
  set kicked_at=now(),
      finished_at=coalesce(finished_at,now())
  where id=v_participant.id
  returning * into v_participant;

  return jsonb_build_object('success',true,'participant_id',v_participant.id);
end;
$$;

-- Prevent an expelled student from rejoining the same assessment with the same account.
create or replace function public.join_class_session(p_code text,p_nickname text)
returns jsonb
language plpgsql
security definer
set search_path=public
as $$
declare
  v_uid uuid:=auth.uid();
  v_session public.sessions;
  v_p public.participants;
begin
  if v_uid is null then raise exception 'No se pudo identificar al participante.'; end if;
  if char_length(trim(p_nickname))<1 or char_length(trim(p_nickname))>24 then
    raise exception 'El nickname debe tener entre 1 y 24 caracteres.';
  end if;

  select * into v_session
  from public.sessions
  where code=upper(trim(p_code));
  if not found then raise exception 'No existe una sesión con ese código.'; end if;
  if v_session.status='finished' then raise exception 'Esta sesión ya finalizó.'; end if;

  select * into v_p
  from public.participants
  where session_id=v_session.id and user_id=v_uid;
  if found and v_p.kicked_at is not null then
    raise exception 'Has sido expulsado de esta actividad. No puedes volver a ingresar.';
  end if;

  insert into public.participants(session_id,user_id,nickname)
  values(v_session.id,v_uid,trim(p_nickname))
  on conflict(session_id,user_id) do update set nickname=excluded.nickname
  returning * into v_p;

  return jsonb_build_object(
    'session',jsonb_build_object(
      'id',v_session.id,'code',v_session.code,'title',v_session.title,
      'mode',v_session.mode,'status',v_session.status,
      'current_question_index',v_session.current_question_index,
      'question_count',v_session.question_count,'difficulty',v_session.difficulty,
      'activity_type',v_session.activity_type,'adventure_game_id',v_session.adventure_game_id
    ),
    'participant_id',v_p.id,'score',v_p.score
  );
end
$$;

-- Enforce removal at the server boundary, not only in the student interface.
create or replace function public.submit_class_answer(p_session_id uuid,p_question_id uuid,p_answer text)
returns jsonb
language plpgsql
security definer
set search_path=public
as $$
declare
  v_p public.participants;
  v_s public.sessions;
  v_q public.session_questions;
  v_ok boolean;
  v_pts integer;
begin
  select * into v_p
  from public.participants
  where session_id=p_session_id and user_id=auth.uid()
  for update;
  if not found then raise exception 'No perteneces a esta sesión.'; end if;
  if v_p.kicked_at is not null then
    raise exception 'Has sido expulsado de esta actividad. Ya no puedes responder.';
  end if;

  select * into v_s from public.sessions where id=p_session_id;
  if v_s.status<>'active' then raise exception 'La sesión no está aceptando respuestas.'; end if;
  select * into v_q from public.session_questions where id=p_question_id and session_id=p_session_id;
  if not found then raise exception 'Pregunta no válida.'; end if;
  if v_s.mode='live' and v_q.position<>v_s.current_question_index then
    raise exception 'Esta pregunta no está abierta actualmente.';
  end if;
  if exists(select 1 from public.session_answers where participant_id=v_p.id and question_id=p_question_id) then
    raise exception 'Ya respondiste esta pregunta.';
  end if;
  if not exists(select 1 from jsonb_array_elements_text(v_q.options) as opts(value) where value=p_answer) then
    raise exception 'La opción seleccionada no es válida.';
  end if;

  v_ok:=p_answer=v_q.correct_answer;
  v_pts:=case when v_ok then 1000 else 0 end;
  insert into public.session_answers(session_id,participant_id,question_id,selected_answer,is_correct,points)
  values(p_session_id,v_p.id,p_question_id,p_answer,v_ok,v_pts);
  update public.participants set score=score+v_pts where id=v_p.id;
  return jsonb_build_object('correct',v_ok,'points',v_pts,'explanation',v_q.explanation);
end
$$;

revoke all on function public.kick_class_participant(uuid,uuid) from public,anon;
grant execute on function public.kick_class_participant(uuid,uuid) to authenticated;
revoke all on function public.join_class_session(text,text) from public,anon;
grant execute on function public.join_class_session(text,text) to authenticated;
revoke all on function public.submit_class_answer(uuid,uuid,text) from public,anon;
grant execute on function public.submit_class_answer(uuid,uuid,text) to authenticated;
