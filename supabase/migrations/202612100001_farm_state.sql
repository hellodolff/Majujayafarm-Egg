-- One farm-state document per signed-in Supabase user.
create table if not exists public.farm_state (
  owner_id uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  payload jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

alter table public.farm_state enable row level security;
revoke all on table public.farm_state from anon, public;
grant select, insert, update on table public.farm_state to authenticated;

drop policy if exists "farm_state_select_own" on public.farm_state;
create policy "farm_state_select_own"
  on public.farm_state for select to authenticated
  using (owner_id = (select auth.uid()));

drop policy if exists "farm_state_insert_own" on public.farm_state;
create policy "farm_state_insert_own"
  on public.farm_state for insert to authenticated
  with check (owner_id = (select auth.uid()));

drop policy if exists "farm_state_update_own" on public.farm_state;
create policy "farm_state_update_own"
  on public.farm_state for update to authenticated
  using (owner_id = (select auth.uid()))
  with check (owner_id = (select auth.uid()));

create or replace function public.set_farm_state_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

drop trigger if exists farm_state_updated_at on public.farm_state;
create trigger farm_state_updated_at
before update on public.farm_state
for each row execute function public.set_farm_state_updated_at();
