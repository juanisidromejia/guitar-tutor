-- Allow the authorized teacher to remove a participant from a Catacombs game.
alter table public.adventure_players
  add column if not exists kicked_at timestamptz;

create or replace function public.kick_adventure_player(
  p_game_id uuid,
  p_player_id uuid
) returns jsonb
language plpgsql
security definer
set search_path=public
as $$
declare
  v_player public.adventure_players;
begin
  if not public.is_authorized_teacher()
     or not exists (
       select 1 from public.adventure_games
       where id=p_game_id and owner_id=auth.uid()
     ) then
    raise exception 'No tienes permisos para expulsar participantes de esta partida.';
  end if;

  select * into v_player
  from public.adventure_players
  where id=p_player_id and game_id=p_game_id
  for update;

  if not found then
    raise exception 'No se encontró al participante seleccionado.';
  end if;

  if v_player.kicked_at is not null then
    return jsonb_build_object('success',true,'already_kicked',true);
  end if;

  update public.adventure_players
  set eliminated=true,
      errors=3,
      challenge_id=null,
      kicked_at=now(),
      last_seen_at=now()
  where id=v_player.id
  returning * into v_player;

  insert into public.adventure_events(
    game_id,actor_player_id,event_type,message,payload
  ) values (
    p_game_id,v_player.id,'player_kicked',
    v_player.nickname||' fue retirado de la partida por el docente.',
    jsonb_build_object('player_id',v_player.id,'nickname',v_player.nickname)
  );

  return jsonb_build_object('success',true,'player_id',v_player.id);
end;
$$;

revoke all on function public.kick_adventure_player(uuid,uuid) from public,anon;
grant execute on function public.kick_adventure_player(uuid,uuid) to authenticated;

-- Include the removal state in the player's own refresh payload.
create or replace function public.adventure_get_player_state(p_game_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path=public
as $$
declare
 v_player public.adventure_players;
begin
 select * into v_player
 from public.adventure_players
 where game_id=p_game_id and user_id=auth.uid();

 if not found then
  raise exception 'No formas parte de esta expedición.';
 end if;

 return jsonb_build_object(
  'player_id',v_player.id,
  'room_index',v_player.room_index,
  'errors',v_player.errors,
  'eliminated',v_player.eliminated,
  'kicked_at',v_player.kicked_at,
  'finished_at',v_player.finished_at,
  'challenge',case
   when v_player.challenge_id is null then null
   else public.adventure_get_challenge(v_player.challenge_id)
  end
 );
end;
$$;

revoke all on function public.adventure_get_player_state(uuid) from public,anon;
grant execute on function public.adventure_get_player_state(uuid) to authenticated;
