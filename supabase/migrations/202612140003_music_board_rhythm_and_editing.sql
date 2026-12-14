-- Rhythmic timeline and editable-note support for temporary collaborative boards.
-- Each visual system spans four 4/4 measures (16 quarter-note beats).
-- One beat is divided into four sixteenth-note ticks; current UI places on beat boundaries.
alter table public.collab_music_board_notes
  add column if not exists start_tick smallint;

update public.collab_music_board_notes
set start_tick = least(64, greatest(0, slot * 4))
where start_tick is null;

alter table public.collab_music_board_notes
  alter column start_tick set default 0,
  alter column start_tick set not null;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'collab_music_board_notes_start_tick_check'
      and conrelid = 'public.collab_music_board_notes'::regclass
  ) then
    alter table public.collab_music_board_notes
      add constraint collab_music_board_notes_start_tick_check
      check (start_tick between 0 and 64);
  end if;
end $$;

create index if not exists collab_music_board_notes_rhythm_idx
  on public.collab_music_board_notes(board_id, system_index, staff_index, layer_id, start_tick);
