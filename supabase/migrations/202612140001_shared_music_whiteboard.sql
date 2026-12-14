-- Collaborative music whiteboards for teacher-led group activities.
create table if not exists public.music_boards (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  owner_id uuid not null references auth.users(id) on delete cascade,
  title text not null default 'Pizarra musical',
  staff_type text not null check (staff_type in ('treble','bass','grand')),
  system_count smallint not null default 1 check (system_count between 1 and 4),
  layers jsonb not null default '[]'::jsonb,
  status text not null default 'active' check (status in ('active','closed')),
  created_at timestamptz not null default now()
);

create table if not exists public.music_board_participants (
  id uuid primary key default gen_random_uuid(),
  board_id uuid not null references public.music_boards(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  nickname text not null check (char_length(trim(nickname)) between 1 and 24),
  role text not null default 'student' check (role in ('teacher','student')),
  joined_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  unique(board_id,user_id)
);

create table if not exists public.music_board_notes (
  id uuid primary key default gen_random_uuid(),
  board_id uuid not null references public.music_boards(id) on delete cascade,
  system_index smallint not null check (system_index between 0 and 3),
  staff_index smallint not null check (staff_index between 0 and 1),
  layer_id smallint not null check (layer_id in (1,2)),
  slot smallint not null check (slot between 0 and 16),
  step smallint not null check (step between -4 and 16),
  duration text not null check (duration in ('whole','half','quarter')),
  author_id uuid not null references auth.users(id) on delete cascade,
  author_nickname text not null,
  created_at timestamptz not null default now()
);

create index if not exists music_board_notes_board_order_idx
  on public.music_board_notes(board_id,system_index,staff_index,slot);
create index if not exists music_board_participants_board_idx
  on public.music_board_participants(board_id);

create or replace function public.music_board_is_member(p_board_id uuid)
returns boolean
language sql stable security definer
set search_path=public
as $$
  select exists (
    select 1 from public.music_board_participants p
    where p.board_id=p_board_id and p.user_id=auth.uid()
  ) or exists (
    select 1 from public.music_boards b
    where b.id=p_board_id and b.owner_id=auth.uid()
  );
$$;

create or replace function public.music_board_is_owner(p_board_id uuid)
returns boolean
language sql stable security definer
set search_path=public
as $$
  select exists (
    select 1 from public.music_boards b
    where b.id=p_board_id and b.owner_id=auth.uid()
  );
$$;

alter table public.music_boards enable row level security;
alter table public.music_board_participants enable row level security;
alter table public.music_board_notes enable row level security;

drop policy if exists "music boards visible to members" on public.music_boards;
create policy "music boards visible to members"
  on public.music_boards for select to authenticated
  using (public.music_board_is_member(id));

drop policy if exists "music board participants visible to members" on public.music_board_participants;
create policy "music board participants visible to members"
  on public.music_board_participants for select to authenticated
  using (public.music_board_is_member(board_id));

drop policy if exists "music board notes visible to members" on public.music_board_notes;
create policy "music board notes visible to members"
  on public.music_board_notes for select to authenticated
  using (public.music_board_is_member(board_id));

drop policy if exists "members can add own music board notes" on public.music_board_notes;
create policy "members can add own music board notes"
  on public.music_board_notes for insert to authenticated
  with check (author_id=auth.uid() and public.music_board_is_member(board_id));

drop policy if exists "authors or teacher can delete music board notes" on public.music_board_notes;
create policy "authors or teacher can delete music board notes"
  on public.music_board_notes for delete to authenticated
  using (author_id=auth.uid() or public.music_board_is_owner(board_id));

create or replace function public.create_music_board(
  p_title text,
  p_staff_type text,
  p_system_count integer,
  p_layers jsonb
) returns jsonb
language plpgsql security definer
set search_path=public
as $$
declare
  v_board public.music_boards;
  v_code text;
begin
  if not public.is_authorized_teacher() then
    raise exception 'Solo el docente autorizado puede crear pizarras.';
  end if;
  if p_staff_type not in ('treble','bass','grand') then
    raise exception 'Tipo de pentagrama no válido.';
  end if;
  if p_system_count not between 1 and 4 then
    raise exception 'Selecciona entre uno y cuatro sistemas.';
  end if;
  if jsonb_typeof(p_layers)<>'array' or jsonb_array_length(p_layers) not between 1 and 2 then
    raise exception 'La pizarra debe tener una o dos capas.';
  end if;

  loop
    v_code:=substr(upper(encode(gen_random_bytes(5),'hex')),1,6);
    exit when not exists(select 1 from public.music_boards where code=v_code);
  end loop;

  insert into public.music_boards(code,owner_id,title,staff_type,system_count,layers)
  values(v_code,auth.uid(),coalesce(nullif(trim(p_title),''),'Pizarra musical'),
         p_staff_type,p_system_count,p_layers)
  returning * into v_board;

  insert into public.music_board_participants(board_id,user_id,nickname,role)
  values(v_board.id,auth.uid(),'Docente','teacher');

  return jsonb_build_object('board',to_jsonb(v_board));
end;
$$;

create or replace function public.join_music_board(p_code text,p_nickname text)
returns jsonb
language plpgsql security definer
set search_path=public
as $$
declare
  v_board public.music_boards;
  v_participant public.music_board_participants;
begin
  if auth.uid() is null then
    raise exception 'No se pudo identificar al participante.';
  end if;
  if char_length(trim(p_nickname)) not between 1 and 24 then
    raise exception 'El nickname debe tener entre 1 y 24 caracteres.';
  end if;

  select * into v_board
  from public.music_boards
  where code=upper(trim(p_code)) and status='active';
  if not found then
    raise exception 'No existe una pizarra activa con ese código.';
  end if;

  insert into public.music_board_participants(board_id,user_id,nickname,role)
  values(v_board.id,auth.uid(),trim(p_nickname),
         case when v_board.owner_id=auth.uid() then 'teacher' else 'student' end)
  on conflict(board_id,user_id) do update
    set nickname=excluded.nickname,last_seen_at=now()
  returning * into v_participant;

  return jsonb_build_object(
    'board',to_jsonb(v_board),
    'participant_id',v_participant.id,
    'role',v_participant.role
  );
end;
$$;

revoke all on function public.music_board_is_member(uuid) from public,anon;
revoke all on function public.music_board_is_owner(uuid) from public,anon;
grant execute on function public.music_board_is_member(uuid) to authenticated;
grant execute on function public.music_board_is_owner(uuid) to authenticated;
revoke all on function public.create_music_board(text,text,integer,jsonb) from public,anon;
grant execute on function public.create_music_board(text,text,integer,jsonb) to authenticated;
revoke all on function public.join_music_board(text,text) from public,anon;
grant execute on function public.join_music_board(text,text) to authenticated;

-- Publish note changes so every connected participant sees new and deleted notes.
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname='supabase_realtime'
      and schemaname='public'
      and tablename='music_board_notes'
  ) then
    alter publication supabase_realtime add table public.music_board_notes;
  end if;
end
$$;
