-- Butterflies v2: Never Eat Alone.
-- Rings now follow Ferrazzi's ratings (Never Eat Alone, ch. 20):
--   0 Inner circle  you talk naturally, no reminders (birthdays only)
--   1 Monthly
--   2 Quarterly
--   3 Yearly

alter table public.people
  add column if not exists lat       double precision,          -- where they are on the Earth
  add column if not exists lng       double precision,
  add column if not exists modes     text[] not null default '{}', -- 'text','call','met' (the three-modes rule)
  add column if not exists board     boolean not null default false, -- on your Personal Board of Advisors
  add column if not exists needs     text not null default '',  -- what they are looking for (social arbitrage)
  add column if not exists chance    text not null default '',  -- a health, wealth or children chance to help
  add column if not exists parent_id uuid references public.people(id) on delete set null, -- family tree
  add column if not exists tree_note text not null default '';  -- e.g. "Amma's side"

-- Move old rings (1 core, 2 close, 3 active, 4 wide) onto the new scale.
alter table public.people drop constraint if exists people_ring_check;
update public.people set ring = case ring when 1 then 1 when 2 then 1 when 3 then 2 when 4 then 3 else ring end
  where ring between 1 and 4;
alter table public.people alter column ring set default 2;
alter table public.people add constraint people_ring_check check (ring between 0 and 3);

-- Networking Action Plan (ch. 3): goals for 90 days, 1 year, 3 years.
create table if not exists public.goals (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users(id) on delete cascade,
  horizon     text not null check (horizon in ('90d','1y','3y')),
  text        text not null,
  done        boolean not null default false,
  person_ids  uuid[] not null default '{}',   -- who can help
  created_at  timestamptz not null default now()
);
create index if not exists goals_user_idx on public.goals (user_id);
alter table public.goals enable row level security;
create policy "own goals" on public.goals for all
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
