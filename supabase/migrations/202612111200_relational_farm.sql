-- Majujayafarm-Egg: relational per-purpose schema + RPC sync
-- Run once in Supabase SQL Editor. Existing rows in public.farm_state are migrated.
-- The app no longer writes the JSONB farm_state snapshot as its source of truth.

-- 1) Settings (one row per authenticated user)
create table if not exists public.farm_settings (
    owner_id uuid primary key references auth.users(id) on delete cascade,
    capacity integer not null default 10000 check (capacity >= 0),
    initial_population integer not null default 10000 check (initial_population >= 0),
    current_sick integer not null default 0 check (current_sick >= 0),
    base_dead integer not null default 0 check (base_dead >= 0),
    base_stock_kg numeric(14,3) not null default 0 check (base_stock_kg >= 0),
    base_sizes jsonb not null default '{}'::jsonb check (jsonb_typeof(base_sizes) = 'object'),
    updated_at timestamptz not null default now()
);

-- 2) Daily production entries. One row per production input; multiple per date allowed.
create table if not exists public.production_logs (
    id uuid primary key default gen_random_uuid(),
    owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
    log_date date not null,
    kg numeric(14,3) not null check (kg > 0),
    size_mix jsonb not null default '{}'::jsonb check (jsonb_typeof(size_mix) = 'object'),
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

-- 3) Sales (one record per sale date in the current app model)
create table if not exists public.sales_logs (
    id uuid primary key default gen_random_uuid(),
    owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
    sale_date date not null,
    mode text not null check (mode in ('crate', 'kg')),
    quantity numeric(14,3) not null check (quantity > 0),
    price_unit text not null check (price_unit in ('peti', 'kg')),
    price numeric(16,2) not null check (price >= 0),
    kg numeric(14,3) not null check (kg > 0),
    revenue numeric(16,2) not null check (revenue >= 0),
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    unique (owner_id, sale_date)
);

-- 4) Health / mortality (one record per date in the current app model)
create table if not exists public.health_logs (
    id uuid primary key default gen_random_uuid(),
    owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
    log_date date not null,
    sick integer not null check (sick >= 0),
    dead integer not null check (dead >= 0),
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now(),
    unique (owner_id, log_date)
);

-- 5) Operational expenses (many rows per date)
create table if not exists public.expense_logs (
    id uuid primary key default gen_random_uuid(),
    owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
    expense_date date not null,
    category text not null,
    amount numeric(16,2) not null check (amount > 0),
    note text,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

-- 6) Feed stock movements (many rows per date)
create table if not exists public.feed_logs (
    id uuid primary key default gen_random_uuid(),
    owner_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
    feed_date date not null,
    type text not null check (type in ('masuk', 'keluar')),
    category text not null,
    kg numeric(14,3) not null check (kg > 0),
    note text,
    created_at timestamptz not null default now(),
    updated_at timestamptz not null default now()
);

-- 7) Indexes
create index if not exists production_logs_owner_date_idx on public.production_logs (owner_id, log_date desc);
create index if not exists sales_logs_owner_date_idx on public.sales_logs (owner_id, sale_date desc);
create index if not exists health_logs_owner_date_idx on public.health_logs (owner_id, log_date desc);
create index if not exists expense_logs_owner_date_idx on public.expense_logs (owner_id, expense_date desc);
create index if not exists feed_logs_owner_date_idx on public.feed_logs (owner_id, feed_date desc);

-- 8) updated_at helper
create or replace function public.touch_updated_at()
returns trigger
language plpgsql
as $$
begin
    new.updated_at = now();
    return new;
end;
$$;

drop trigger if exists trg_farm_settings_touch on public.farm_settings;
create trigger trg_farm_settings_touch before insert or update on public.farm_settings
for each row execute function public.touch_updated_at();

drop trigger if exists trg_production_logs_touch on public.production_logs;
create trigger trg_production_logs_touch before insert or update on public.production_logs
for each row execute function public.touch_updated_at();

drop trigger if exists trg_sales_logs_touch on public.sales_logs;
create trigger trg_sales_logs_touch before insert or update on public.sales_logs
for each row execute function public.touch_updated_at();

drop trigger if exists trg_health_logs_touch on public.health_logs;
create trigger trg_health_logs_touch before insert or update on public.health_logs
for each row execute function public.touch_updated_at();

drop trigger if exists trg_expense_logs_touch on public.expense_logs;
create trigger trg_expense_logs_touch before insert or update on public.expense_logs
for each row execute function public.touch_updated_at();

drop trigger if exists trg_feed_logs_touch on public.feed_logs;
create trigger trg_feed_logs_touch before insert or update on public.feed_logs
for each row execute function public.touch_updated_at();

-- 9) RLS: every row belongs to auth.uid()
alter table public.farm_settings enable row level security;
alter table public.production_logs enable row level security;
alter table public.sales_logs enable row level security;
alter table public.health_logs enable row level security;
alter table public.expense_logs enable row level security;
alter table public.feed_logs enable row level security;

revoke all on public.farm_settings from anon;
revoke all on public.production_logs from anon;
revoke all on public.sales_logs from anon;
revoke all on public.health_logs from anon;
revoke all on public.expense_logs from anon;
revoke all on public.feed_logs from anon;

grant select, insert, update, delete on public.farm_settings to authenticated;
grant select, insert, update, delete on public.production_logs to authenticated;
grant select, insert, update, delete on public.sales_logs to authenticated;
grant select, insert, update, delete on public.health_logs to authenticated;
grant select, insert, update, delete on public.expense_logs to authenticated;
grant select, insert, update, delete on public.feed_logs to authenticated;

drop policy if exists farm_settings_select on public.farm_settings;
create policy farm_settings_select on public.farm_settings for select to authenticated using (owner_id = auth.uid());
drop policy if exists farm_settings_insert on public.farm_settings;
create policy farm_settings_insert on public.farm_settings for insert to authenticated with check (owner_id = auth.uid());
drop policy if exists farm_settings_update on public.farm_settings;
create policy farm_settings_update on public.farm_settings for update to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());
drop policy if exists farm_settings_delete on public.farm_settings;
create policy farm_settings_delete on public.farm_settings for delete to authenticated using (owner_id = auth.uid());

drop policy if exists production_logs_select on public.production_logs;
create policy production_logs_select on public.production_logs for select to authenticated using (owner_id = auth.uid());
drop policy if exists production_logs_insert on public.production_logs;
create policy production_logs_insert on public.production_logs for insert to authenticated with check (owner_id = auth.uid());
drop policy if exists production_logs_update on public.production_logs;
create policy production_logs_update on public.production_logs for update to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());
drop policy if exists production_logs_delete on public.production_logs;
create policy production_logs_delete on public.production_logs for delete to authenticated using (owner_id = auth.uid());

drop policy if exists sales_logs_select on public.sales_logs;
create policy sales_logs_select on public.sales_logs for select to authenticated using (owner_id = auth.uid());
drop policy if exists sales_logs_insert on public.sales_logs;
create policy sales_logs_insert on public.sales_logs for insert to authenticated with check (owner_id = auth.uid());
drop policy if exists sales_logs_update on public.sales_logs;
create policy sales_logs_update on public.sales_logs for update to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());
drop policy if exists sales_logs_delete on public.sales_logs;
create policy sales_logs_delete on public.sales_logs for delete to authenticated using (owner_id = auth.uid());

drop policy if exists health_logs_select on public.health_logs;
create policy health_logs_select on public.health_logs for select to authenticated using (owner_id = auth.uid());
drop policy if exists health_logs_insert on public.health_logs;
create policy health_logs_insert on public.health_logs for insert to authenticated with check (owner_id = auth.uid());
drop policy if exists health_logs_update on public.health_logs;
create policy health_logs_update on public.health_logs for update to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());
drop policy if exists health_logs_delete on public.health_logs;
create policy health_logs_delete on public.health_logs for delete to authenticated using (owner_id = auth.uid());

drop policy if exists expense_logs_select on public.expense_logs;
create policy expense_logs_select on public.expense_logs for select to authenticated using (owner_id = auth.uid());
drop policy if exists expense_logs_insert on public.expense_logs;
create policy expense_logs_insert on public.expense_logs for insert to authenticated with check (owner_id = auth.uid());
drop policy if exists expense_logs_update on public.expense_logs;
create policy expense_logs_update on public.expense_logs for update to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());
drop policy if exists expense_logs_delete on public.expense_logs;
create policy expense_logs_delete on public.expense_logs for delete to authenticated using (owner_id = auth.uid());

drop policy if exists feed_logs_select on public.feed_logs;
create policy feed_logs_select on public.feed_logs for select to authenticated using (owner_id = auth.uid());
drop policy if exists feed_logs_insert on public.feed_logs;
create policy feed_logs_insert on public.feed_logs for insert to authenticated with check (owner_id = auth.uid());
drop policy if exists feed_logs_update on public.feed_logs;
create policy feed_logs_update on public.feed_logs for update to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());
drop policy if exists feed_logs_delete on public.feed_logs;
create policy feed_logs_delete on public.feed_logs for delete to authenticated using (owner_id = auth.uid());

-- 10) Atomic full sync used by the app (settings + all log tables, one transaction)
create or replace function public.sync_farm_data(p_data jsonb)
returns jsonb
language plpgsql
security invoker
set search_path = public, pg_temp
as $$
declare
    v_owner uuid := auth.uid();
begin
    if v_owner is null then
        raise exception 'Authenticate required' using errcode = '28000';
    end if;

    insert into public.farm_settings (
        owner_id, capacity, initial_population, current_sick, base_dead, base_stock_kg, base_sizes, updated_at
    )
    values (
        v_owner,
        coalesce((p_data->'settings'->>'capacity')::int, 10000),
        coalesce((p_data->'settings'->>'initial_population')::int, 10000),
        coalesce((p_data->'settings'->>'current_sick')::int, 0),
        coalesce((p_data->'settings'->>'base_dead')::int, 0),
        coalesce((p_data->'settings'->>'base_stock_kg')::numeric, 0),
        coalesce((p_data->'settings'->'base_sizes')::jsonb, '{}'::jsonb),
        now()
    )
    on conflict (owner_id) do update set
        capacity = excluded.capacity,
        initial_population = excluded.initial_population,
        current_sick = excluded.current_sick,
        base_dead = excluded.base_dead,
        base_stock_kg = excluded.base_stock_kg,
        base_sizes = excluded.base_sizes,
        updated_at = now();

    delete from public.production_logs where owner_id = v_owner;
    insert into public.production_logs (id, owner_id, log_date, kg, size_mix)
    select
        coalesce((item->>'id')::uuid, gen_random_uuid()),
        v_owner,
        (item->>'log_date')::date,
        (item->>'kg')::numeric,
        coalesce((item->'size_mix')::jsonb, '{}'::jsonb)
    from jsonb_array_elements(coalesce(p_data->'production', '[]'::jsonb)) as item;

    delete from public.sales_logs where owner_id = v_owner;
    insert into public.sales_logs (id, owner_id, sale_date, mode, quantity, price_unit, price, kg, revenue)
    select
        coalesce((item->>'id')::uuid, gen_random_uuid()),
        v_owner,
        (item->>'sale_date')::date,
        (item->>'mode')::text,
        (item->>'quantity')::numeric,
        (item->>'price_unit')::text,
        (item->>'price')::numeric,
        (item->>'kg')::numeric,
        (item->>'revenue')::numeric
    from jsonb_array_elements(coalesce(p_data->'sales', '[]'::jsonb)) as item;

    delete from public.health_logs where owner_id = v_owner;
    insert into public.health_logs (id, owner_id, log_date, sick, dead)
    select
        coalesce((item->>'id')::uuid, gen_random_uuid()),
        v_owner,
        (item->>'log_date')::date,
        (item->>'sick')::int,
        (item->>'dead')::int
    from jsonb_array_elements(coalesce(p_data->'health', '[]'::jsonb)) as item;

    delete from public.expense_logs where owner_id = v_owner;
    insert into public.expense_logs (id, owner_id, expense_date, category, amount, note)
    select
        coalesce((item->>'id')::uuid, gen_random_uuid()),
        v_owner,
        (item->>'expense_date')::date,
        (item->>'category')::text,
        (item->>'amount')::numeric,
        (item->>'note')::text
    from jsonb_array_elements(coalesce(p_data->'expenses', '[]'::jsonb)) as item;

    delete from public.feed_logs where owner_id = v_owner;
    insert into public.feed_logs (id, owner_id, feed_date, type, category, kg, note)
    select
        coalesce((item->>'id')::uuid, gen_random_uuid()),
        v_owner,
        (item->>'feed_date')::date,
        (item->>'type')::text,
        (item->>'category')::text,
        (item->>'kg')::numeric,
        (item->>'note')::text
    from jsonb_array_elements(coalesce(p_data->'feed', '[]'::jsonb)) as item;

    return jsonb_build_object('ok', true, 'owner_id', v_owner);
end;
$$;

revoke execute on function public.sync_farm_data(jsonb) from anon;
grant execute on function public.sync_farm_data(jsonb) to authenticated;

-- 11) One-time migration from the old JSONB farm_state table.
-- The mark table makes the migration idempotent per owner.
create table if not exists public.farm_migration_marks (
    owner_id uuid primary key,
    migrated_at timestamptz not null default now()
);

do $$
declare
    f record;
begin
    for f in
        select s.owner_id, s.payload
        from public.farm_state s
        where not exists (
            select 1 from public.farm_migration_marks m where m.owner_id = s.owner_id
        )
    loop
        insert into public.farm_settings (
            owner_id, capacity, initial_population, current_sick, base_dead, base_stock_kg, base_sizes
        )
        values (
            f.owner_id,
            coalesce((f.payload->>'capacity')::int, 10000),
            coalesce((f.payload->>'initialPopulation')::int, 10000),
            coalesce((f.payload->>'currentSick')::int, 0),
            coalesce((f.payload->>'baseDead')::int, 0),
            coalesce((f.payload->>'baseStockKg')::numeric, 0),
            coalesce(f.payload->'baseStock', '{}'::jsonb)
        )
        on conflict (owner_id) do update set
            capacity = excluded.capacity,
            initial_population = excluded.initial_population,
            current_sick = excluded.current_sick,
            base_dead = excluded.base_dead,
            base_stock_kg = excluded.base_stock_kg,
            base_sizes = excluded.base_sizes;

        insert into public.production_logs (id, owner_id, log_date, kg, size_mix)
        select gen_random_uuid(), f.owner_id, d.key::date,
               round(coalesce((d.value->>'totalKg')::numeric, 0), 3),
               coalesce(d.value->'sizeMix', '{}'::jsonb)
        from jsonb_each(coalesce(f.payload->'dailyLogs', '{}'::jsonb)) d
        where coalesce((d.value->>'totalKg')::numeric, 0) > 0
        on conflict do nothing;

        insert into public.sales_logs (id, owner_id, sale_date, mode, quantity, price_unit, price, kg, revenue)
        select gen_random_uuid(), f.owner_id, s.key::date,
               case when s.value->>'mode' = 'kg' then 'kg' else 'crate' end,
               coalesce((s.value->>'quantity')::numeric,
                        case when s.value->>'mode' = 'kg'
                             then coalesce((s.value->>'kg')::numeric, 0)
                             else coalesce((s.value->>'kg')::numeric, 0) / 10 end),
               case when s.value->>'priceUnit' = 'kg' then 'kg' else 'peti' end,
               coalesce((s.value->>'price')::numeric, 0),
               coalesce((s.value->>'kg')::numeric, 0),
               coalesce((s.value->>'revenue')::numeric, 0)
        from jsonb_each(coalesce(f.payload->'salesLogs', '{}'::jsonb)) s
        on conflict (owner_id, sale_date) do update set
            mode = excluded.mode,
            quantity = excluded.quantity,
            price_unit = excluded.price_unit,
            price = excluded.price,
            kg = excluded.kg,
            revenue = excluded.revenue;

        insert into public.health_logs (id, owner_id, log_date, sick, dead)
        select gen_random_uuid(), f.owner_id, h.key::date,
               coalesce((h.value->>'sick')::int, 0),
               coalesce((h.value->>'dead')::int, 0)
        from jsonb_each(coalesce(f.payload->'healthLogs', '{}'::jsonb)) h
        on conflict (owner_id, log_date) do update set
            sick = excluded.sick,
            dead = excluded.dead;

        insert into public.expense_logs (id, owner_id, expense_date, category, amount, note)
        select gen_random_uuid(), f.owner_id, e.key::date,
               coalesce(rec->>'category', 'Lainnya'),
               (rec->>'amount')::numeric,
               rec->>'note'
        from jsonb_each(coalesce(f.payload->'expenseLogs', '{}'::jsonb)) e
        cross join lateral jsonb_array_elements(coalesce(e.value, '[]'::jsonb)) rec
        where rec ? 'amount';

        insert into public.feed_logs (id, owner_id, feed_date, type, category, kg, note)
        select gen_random_uuid(), f.owner_id, e.key::date,
               case when rec->>'type' = 'masuk' then 'masuk' else 'keluar' end,
               coalesce(rec->>'category', 'Pakan layer'),
               (rec->>'kg')::numeric,
               rec->>'note'
        from jsonb_each(coalesce(f.payload->'feedLogs', '{}'::jsonb)) e
        cross join lateral jsonb_array_elements(coalesce(e.value, '[]'::jsonb)) rec
        where rec ? 'kg';

        insert into public.farm_migration_marks (owner_id) values (f.owner_id);
    end loop;
end;
$$;

-- Optional: keep the old table untouched for audit/rollback. It is no longer read by the app.
-- drop table public.farm_state;