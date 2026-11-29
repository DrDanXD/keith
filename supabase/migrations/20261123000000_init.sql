-- Butterflies: the people who changed your path.
-- Every row belongs to one signed-in user. Row Level Security makes sure
-- each person only ever sees and edits their own data.

create table if not exists public.people (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name          text not null,
  slice         text not null default 'friends'
                check (slice in ('family','childhood','friends','love','mentors','colleagues','builders','industry')),
  ring          int  not null default 3 check (ring between 1 and 4),
  pinned        boolean not null default false,
  city          text not null default '',
  relation      text not null default '',
  story         text not null default '',
  to_tell       text not null default '',
  give          text not null default '',
  contact       text not null default '',
  birthday      text,                                   -- 'MM-DD' or 'YYYY-MM-DD'
  celebrates    text[] not null default array['new_year'],
  last_contact  date,
  snooze_until  date,
  lost          boolean not null default false,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

create table if not exists public.interactions (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null default auth.uid() references auth.users(id) on delete cascade,
  person_id  uuid not null references public.people(id) on delete cascade,
  date       date not null default current_date,
  kind       text not null default 'note',               -- met, ping, call, coffee, gift, note
  note       text not null default '',
  created_at timestamptz not null default now()
);

create table if not exists public.dumps (
  id         uuid primary key default gen_random_uuid(),
  user_id    uuid not null default auth.uid() references auth.users(id) on delete cascade,
  text       text not null,
  sorted     boolean not null default false,
  created_at timestamptz not null default now()
);

create index if not exists people_user_idx       on public.people (user_id);
create index if not exists interactions_user_idx on public.interactions (user_id, person_id);
create index if not exists dumps_user_idx        on public.dumps (user_id, created_at desc);

alter table public.people       enable row level security;
alter table public.interactions enable row level security;
alter table public.dumps        enable row level security;

create policy "own people"       on public.people       for all
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "own interactions" on public.interactions for all
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "own dumps"        on public.dumps        for all
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- keep updated_at fresh
create or replace function public.touch_updated_at() returns trigger
language plpgsql set search_path = '' as $$
begin new.updated_at = now(); return new; end $$;

drop trigger if exists people_touch on public.people;
create trigger people_touch before update on public.people
  for each row execute function public.touch_updated_at();
