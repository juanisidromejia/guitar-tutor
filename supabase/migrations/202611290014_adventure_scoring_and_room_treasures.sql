-- Competitive scoring, room treasures and podium rewards for Catacumbas.
alter table public.adventure_players
  add column if not exists score integer not null default 0 check(score >= 0),
  add column if not exists finish_rank integer;

create table if not exists public.adventure_score_events (
  id uuid primary key default gen_random_uuid(),
  game_id uuid not null references public.adventure_games(id) on delete cascade,
  player_id uuid not null references public.adventure_players(id) on delete cascade,
  source_key text not null,
  points integer not null,
  reason text not null,
  created_at timestamptz not null default now(),
  unique(game_id, source_key)
);
revoke all on public.adventure_score_events from public, anon, authenticated;

-- The original game had one global treasure. Keep it, but allow multiple room-specific
-- treasures and a configurable number of claims per treasure.
alter table public.adventure_treasures
  drop constraint if exists adventure_treasures_game_id_key;
alter table public.adventure_treasures
  add column if not exists room_index integer not null default 5,
  add column if not exists claim_limit integer not null default 1,
  add column if not exists claims_count integer not null default 0;
alter table public.adventure_treasures
  drop constraint if exists adventure_treasures_room_index_check;
alter table public.adventure_treasures
  add constraint adventure_treasures_room_index_check check(room_index between 0 and 5);
alter table public.adventure_treasures
  drop constraint if exists adventure_treasures_claim_limit_check;
alter table public.adventure_treasures
  add constraint adventure_treasures_claim_limit_check check(claim_limit between 1 and 50);

create table if not exists public.adventure_treasure_claims (
  id uuid primary key default gen_random_uuid(),
  game_id uuid not null references public.adventure_games(id) on delete cascade,
  treasure_id uuid not null references public.adventure_treasures(id) on delete cascade,
  player_id uuid not null references public.adventure_players(id) on delete cascade,
  claimed_at timestamptz not null default now(),
  unique(treasure_id, player_id)
);
revoke all on public.adventure_treasure_claims from public, anon, authenticated;

create unique index if not exists adventure_players_game_finish_rank_idx\n  on public.adventure_players(game_id,finish_rank) where finish_rank is not null;\n\ncreate index if not exists adventure_treasures_game_room_idx
  on public.adventure_treasures(game_id, room_index, available);

-- Idempotent score ledger. All score changes go through this function so a repeated
-- client request or trigger cannot award the same event twice.
create or replace function public.adventure_record_score(
  p_game_id uuid, p_player_id uuid, p_source_key text, p_points integer, p_reason text
) returns void
language plpgsql security definer set search_path=public
as $$
declare v_inserted integer;
begin
  if p_points <= 0 then return; end if;
  insert into public.adventure_score_events(game_id,player_id,source_key,points,reason)
  values(p_game_id,p_player_id,p_source_key,p_points,p_reason)
  on conflict(game_id,source_key) do nothing;
  get diagnostics v_inserted = row_count;
  if v_inserted = 1 then
    update public.adventure_players set score=score+p_points where id=p_player_id and game_id=p_game_id;
    insert into public.adventure_events(game_id,actor_player_id,event_type,message,payload)
    select p_game_id,p_player_id,'points_awarded',
      p.nickname||' ha ganado +'||p_points||' puntos: '||p_reason||'.',
      jsonb_build_object('points',p_points,'reason',p_reason)
    from public.adventure_players p where p.id=p_player_id;
  end if;
end;
$$;
revoke all on function public.adventure_record_score(uuid,uuid,text,integer,text) from public,anon,authenticated;

-- Every successful enemy hit is worth 2 points; only a correct hit earns points.
create or replace function public.adventure_score_combat_hit()
returns trigger language plpgsql security definer set search_path=public
as $$
begin
  if new.answered_correctly then
    perform public.adventure_record_score(new.game_id,new.player_id,
      'combat-hit:'||new.id::text,2,'impacto correcto');
  end if;
  return new;
end;
$$;
drop trigger if exists adventure_score_combat_hit_after_insert on public.adventure_combat;
create trigger adventure_score_combat_hit_after_insert
after insert on public.adventure_combat
for each row execute function public.adventure_score_combat_hit();

-- A correct door/trap challenge is worth 5 points. Enemy questions are excluded
-- because their points are awarded by the combat trigger above.
create or replace function public.adventure_score_door_answer()
returns trigger language plpgsql security definer set search_path=public
as $$
begin
  if new.is_correct
     and not exists(
       select 1 from public.adventure_enemies e
       where e.game_id=new.game_id and e.challenge_id=new.challenge_id
     ) then
    perform public.adventure_record_score(new.game_id,new.player_id,
      'door-answer:'||new.id::text,5,'desafío de puerta superado');
  end if;
  return new;
end;
$$;
drop trigger if exists adventure_score_door_answer_after_write on public.adventure_answers;
create trigger adventure_score_door_answer_after_write
after insert or update on public.adventure_answers
for each row execute function public.adventure_score_door_answer();

-- The player who delivers the final blow gets the kill bonus. Fast defeats earn an
-- additional time bonus measured from the first combat attempt, not game creation.
create or replace function public.adventure_score_enemy_kill()
returns trigger language plpgsql security definer set search_path=public
as $$
declare
  v_player uuid;
  v_base integer;
  v_elapsed numeric;
  v_bonus integer := 0;
begin
  if old.status='active' and new.status='defeated' then
    select c.player_id into v_player
    from public.adventure_combat c
    where c.enemy_id=new.id and c.answered_correctly
    order by c.created_at desc limit 1;
    if v_player is not null then
      v_base:=case new.enemy_type when 'dragon' then 50 when 'specter' then 25 else 15 end;
      select extract(epoch from (now()-min(c.created_at))) into v_elapsed
      from public.adventure_combat c where c.enemy_id=new.id;
      if v_elapsed <= 60 then v_bonus:=15;
      elsif v_elapsed <= 180 then v_bonus:=5;
      end if;
      perform public.adventure_record_score(new.game_id,v_player,
        'enemy-kill:'||new.id::text,v_base+v_bonus,
        'derrotar '||new.name||case when v_bonus>0 then ' (bono por rapidez)' else '' end);
    end if;
  end if;
  return new;
end;
$$;
drop trigger if exists adventure_score_enemy_kill_after_update on public.adventure_enemies;
create trigger adventure_score_enemy_kill_after_update
after update of status on public.adventure_enemies
for each row execute function public.adventure_score_enemy_kill();

-- Lock the game row to establish an unambiguous arrival order at the treasure chamber.
-- The first three arrivals receive a podium treasure and bonus points automatically.
create or replace function public.adventure_award_podium()
returns trigger language plpgsql security definer set search_path=public
as $$
declare
  v_rank integer;
  v_label text;
  v_key text;
  v_points integer;
begin
  if old.room_index < 5 and new.room_index = 5 then
    perform 1 from public.adventure_games where id=new.game_id for update;
    select coalesce(max(p.finish_rank),0)+1 into v_rank
    from public.adventure_players p
    where p.game_id=new.game_id and p.id<>new.id and p.finish_rank is not null;

    if v_rank <= 3 then
      v_label:=case v_rank when 1 then 'Tesoro de oro · Primer lugar'
        when 2 then 'Tesoro de plata · Segundo lugar'
        else 'Tesoro de bronce · Tercer lugar' end;
      v_key:=case v_rank when 1 then 'podium_gold' when 2 then 'podium_silver' else 'podium_bronze' end;
      v_points:=case v_rank when 1 then 100 when 2 then 60 else 40 end;

      update public.adventure_players
      set finish_rank=v_rank,finished_at=coalesce(finished_at,now())
      where id=new.id;

      insert into public.adventure_inventory(game_id,player_id,item_key,label,description)
      values(new.game_id,new.id,v_key,v_label,'Recompensa por alcanzar la cámara del tesoro en el puesto '||v_rank||'.')
      on conflict(player_id,item_key) do nothing;

      perform public.adventure_record_score(new.game_id,new.id,
        'podium:'||new.id::text,v_points,'recompensa por puesto '||v_rank);
      insert into public.adventure_events(game_id,actor_player_id,event_type,message,payload)
      values(new.game_id,new.id,'podium_awarded',new.nickname||' ha llegado en el puesto '||v_rank||' y obtiene '||v_label||'.',
        jsonb_build_object('rank',v_rank,'item_key',v_key,'points',v_points));
    else
      update public.adventure_players set finished_at=coalesce(finished_at,now()) where id=new.id;
    end if;
  end if;
  return new;
end;
$$;
drop trigger if exists adventure_award_podium_after_room_update on public.adventure_players;
create trigger adventure_award_podium_after_room_update
after update of room_index on public.adventure_players
for each row execute function public.adventure_award_podium();

-- Teachers can place a treasure in any room. claim_limit allows one winner or a
-- small group of winners for the same reward.
create or replace function public.create_adventure_treasure(
  p_game_id uuid,p_room_index integer,p_item_key text,p_label text,
  p_description text default '',p_claim_limit integer default 1
) returns jsonb
language plpgsql security definer set search_path=public
as $$
declare v_t public.adventure_treasures;
begin
  if not exists(select 1 from public.adventure_games where id=p_game_id and owner_id=auth.uid())
     or not public.is_authorized_teacher() then
    raise exception 'No tienes permisos de maestro del juego.';
  end if;
  if p_room_index<0 or p_room_index>5 then raise exception 'Selecciona una sala válida.'; end if;
  if p_claim_limit<1 or p_claim_limit>50 then raise exception 'El límite debe estar entre 1 y 50.'; end if;
  if length(trim(coalesce(p_label,'')))<1 or length(trim(p_label))>80 then raise exception 'El tesoro necesita un nombre de 1 a 80 caracteres.'; end if;
  insert into public.adventure_treasures(game_id,room_index,item_key,label,description,claim_limit,claims_count,available)
  values(p_game_id,p_room_index,left(coalesce(nullif(trim(p_item_key),''),'room_treasure'),60),
    trim(p_label),left(coalesce(p_description,''),240),p_claim_limit,0,true)
  returning * into v_t;
  insert into public.adventure_events(game_id,event_type,message,payload)
  values(p_game_id,'treasure_spawned','¡Ha aparecido un tesoro en la sala '||(p_room_index+1)||': '||v_t.label||'!',
    jsonb_build_object('treasure_id',v_t.id,'room_index',p_room_index,'claim_limit',p_claim_limit));
  return jsonb_build_object('id',v_t.id,'room_index',v_t.room_index,'label',v_t.label,'claim_limit',v_t.claim_limit);
end;
$$;
revoke all on function public.create_adventure_treasure(uuid,integer,text,text,text,integer) from public,anon;
grant execute on function public.create_adventure_treasure(uuid,integer,text,text,text,integer) to authenticated;

-- Claim a specific room treasure. The row lock and claim ledger prevent simultaneous
-- claims from exceeding the configured winner limit.
drop function if exists public.claim_adventure_treasure(uuid);
create or replace function public.claim_adventure_treasure(p_game_id uuid,p_treasure_id uuid default null)
returns jsonb language plpgsql security definer set search_path=public
as $$
declare
  v_player public.adventure_players;
  v_game public.adventure_games;
  v_t public.adventure_treasures;
  v_claim_count integer;
begin
  select * into v_player from public.adventure_players
  where game_id=p_game_id and user_id=auth.uid() for update;
  if not found or v_player.eliminated then raise exception 'No puedes reclamar tesoros en este momento.'; end if;
  select * into v_game from public.adventure_games where id=p_game_id;
  if not found or v_game.status<>'active' then raise exception 'La aventura ya no está activa.'; end if;

  if p_treasure_id is null then
    select id into p_treasure_id from public.adventure_treasures
    where game_id=p_game_id and room_index=5 and available and claims_count<claim_limit
    order by created_at limit 1;
  end if;
  select * into v_t from public.adventure_treasures
  where id=p_treasure_id and game_id=p_game_id for update;
  if not found then raise exception 'Ese tesoro ya no está disponible.'; end if;
  if v_player.room_index < v_t.room_index then raise exception 'Debes llegar a esta sala antes de reclamar el tesoro.'; end if;
  if not v_t.available or v_t.claims_count>=v_t.claim_limit then
    return jsonb_build_object('claimed',false,'message','Otros aventureros ya reclamaron este tesoro.');
  end if;

  insert into public.adventure_treasure_claims(game_id,treasure_id,player_id)
  values(p_game_id,v_t.id,v_player.id)
  on conflict(treasure_id,player_id) do nothing;
  get diagnostics v_claim_count = row_count;
  if v_claim_count=0 then return jsonb_build_object('claimed',false,'message','Ya reclamaste este tesoro.'); end if;

  update public.adventure_treasures
  set claims_count=claims_count+1,
      available=(claims_count+1 < claim_limit),
      claimed_by=coalesce(claimed_by,v_player.id),
      claimed_at=coalesce(claimed_at,now())
  where id=v_t.id returning * into v_t;

  insert into public.adventure_inventory(game_id,player_id,item_key,label,description)
  values(p_game_id,v_player.id,v_t.item_key,v_t.label,v_t.description)
  on conflict(player_id,item_key) do update
  set quantity=public.adventure_inventory.quantity+1,label=excluded.label,description=excluded.description;

  perform public.adventure_record_score(p_game_id,v_player.id,
    'treasure:'||v_t.id::text||':'||v_player.id::text,10,'tesoro encontrado');

  insert into public.adventure_events(game_id,actor_player_id,event_type,message,payload)
  values(p_game_id,v_player.id,'treasure_claimed',v_player.nickname||' ha reclamado el tesoro: '||v_t.label||'.',
    jsonb_build_object('treasure_id',v_t.id,'room_index',v_t.room_index));
  return jsonb_build_object('claimed',true,'message','¡Has reclamado el tesoro! '||v_t.label,'item_label',v_t.label);
end;
$$;
revoke all on function public.claim_adventure_treasure(uuid,uuid) from public,anon;
grant execute on function public.claim_adventure_treasure(uuid,uuid) to authenticated;
