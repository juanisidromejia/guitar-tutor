-- Temporary collaborative music boards: students join with a nickname and short-lived
-- signed token. No student Auth accounts or permanent student profiles are created.
create extension if not exists pgcrypto;

create table if not exists public.collab_music_boards (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  owner_id uuid not null references auth.users(id) on delete cascade,
  title text not null check (char_length(title) between 1 and 80),
  staff_type text not null check (staff_type in ('treble','bass','grand')),
  system_count smallint not null check (system_count between 1 and 4),
  status text not null default 'active' check (status='active'),
  layers jsonb not null check (jsonb_typeof(layers)='array' and jsonb_array_length(layers) between 1 and 2),
  created_at timestamptz not null default now(),
  last_activity_at timestamptz not null default now(),
  expires_at timestamptz not null default now()+interval '12 hours'
);
create table if not exists public.collab_music_board_participants (
  id uuid primary key default gen_random_uuid(),
  board_id uuid not null references public.collab_music_boards(id) on delete cascade,
  nickname text not null check (char_length(nickname) between 1 and 24),
  role text not null check (role in ('teacher','student')),
  token_hash text not null unique,
  joined_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now()
);
create index if not exists collab_music_board_participants_board_idx
  on public.collab_music_board_participants(board_id);
create table if not exists public.collab_music_board_notes (
  id uuid primary key default gen_random_uuid(),
  board_id uuid not null references public.collab_music_boards(id) on delete cascade,
  system_index smallint not null check (system_index between 0 and 3),
  staff_index smallint not null check (staff_index between 0 and 1),
  layer_id smallint not null check (layer_id in (1,2)),
  slot smallint not null check (slot between 0 and 16),
  step smallint not null check (step between -4 and 16),
  duration text not null check (duration in ('whole','half','quarter')),
  author_id uuid not null references public.collab_music_board_participants(id) on delete cascade,
  author_nickname text not null check (char_length(author_nickname) between 1 and 24),
  created_at timestamptz not null default now()
);
create index if not exists collab_music_board_notes_board_order_idx
  on public.collab_music_board_notes(board_id,system_index,staff_index,slot);

-- The browser cannot query these tables directly. All operations pass through
-- the Vercel API using the service-role key, after token/role validation.
alter table public.collab_music_boards enable row level security;
alter table public.collab_music_board_participants enable row level security;
alter table public.collab_music_board_notes enable row level security;
revoke all on public.collab_music_boards from public, anon, authenticated;
revoke all on public.collab_music_board_participants from public, anon, authenticated;
revoke all on public.collab_music_board_notes from public, anon, authenticated;
grant all on public.collab_music_boards to service_role;
grant all on public.collab_music_board_participants to service_role;
grant all on public.collab_music_board_notes to service_role;


-- One database round-trip per polling heartbeat: validate the guest token hash,
-- refresh presence, and return the board snapshot in a single transaction.
create or replace function public.collab_music_board_snapshot(
  p_board_id uuid,
  p_participant_id uuid,
  p_role text,
  p_token_hash text
) returns jsonb
language plpgsql
security definer
set search_path=public
as $$
declare
  v_board public.collab_music_boards;
  v_notes jsonb;
  v_people jsonb;
begin
  if not exists (
    select 1 from public.collab_music_board_participants p
    where p.id=p_participant_id and p.board_id=p_board_id
      and p.role=p_role and p.token_hash=p_token_hash
  ) then
    raise exception 'La participación ya no está activa.';
  end if;

  select * into v_board from public.collab_music_boards
  where id=p_board_id and status='active' and expires_at>now();
  if not found then raise exception 'La pizarra ha finalizado o caducado.'; end if;

  update public.collab_music_board_participants set last_seen_at=now()
    where id=p_participant_id;
  update public.collab_music_boards set last_activity_at=now()
    where id=p_board_id;

  select coalesce(jsonb_agg(to_jsonb(n) order by n.created_at),'[]'::jsonb)
    into v_notes from public.collab_music_board_notes n where n.board_id=p_board_id;
  select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'nickname',p.nickname,'role',p.role)),'[]'::jsonb)
    into v_people from public.collab_music_board_participants p
    where p.board_id=p_board_id and p.last_seen_at>=now()-interval '45 seconds';

  return jsonb_build_object('board',to_jsonb(v_board),'notes',v_notes,'participants',v_people);
end;
$$;
revoke all on function public.collab_music_board_snapshot(uuid,uuid,text,text) from public, anon, authenticated;
grant execute on function public.collab_music_board_snapshot(uuid,uuid,text,text) to service_role;

-- No student rows survive a class. Inactive/expired boards are removed by the
-- scheduled cleanup endpoint; cascading foreign keys remove their notes/guests.
