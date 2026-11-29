-- Butterflies v3: the power map.
-- Roles a person plays for you, from Never Eat Alone's chapter on connectors:
-- mentor, investor, doctor, pet, industry, founder, lawyer, politics, media, connector, peer.
alter table public.people
  add column if not exists roles text[] not null default '{}';
