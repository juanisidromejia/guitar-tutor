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

-- No student rows survive a class. Inactive/expired boards are removed by the
-- scheduled cleanup endpoint; cascading foreign keys remove their notes/guests.
