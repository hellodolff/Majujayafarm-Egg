-- Satu dokumen state JSONB per akun Supabase.
-- Aplikasi menyimpan produksi/penjualan dalam kg; peti = 10 kg.
-- sizeMix (ukuran telur) disimpan tersembunyi dan tidak dipakai di UI.
-- Constraint ini mencegah payload tidak berupa objek atau konten log berbentuk bukan objek.
do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conname = 'farm_state_payload_shape'
      and conrelid = 'public.farm_state'::regclass
  ) then
    alter table public.farm_state
      add constraint farm_state_payload_shape check (
        jsonb_typeof(payload) = 'object'
        and (payload -> 'dailyLogs' is null or jsonb_typeof(payload -> 'dailyLogs') in ('object', 'null'))
        and (payload -> 'salesLogs' is null or jsonb_typeof(payload -> 'salesLogs') in ('object', 'null'))
        and (payload -> 'healthLogs' is null or jsonb_typeof(payload -> 'healthLogs') in ('object', 'null'))
        and (payload -> 'expenseLogs' is null or jsonb_typeof(payload -> 'expenseLogs') in ('object', 'null'))
        and (payload -> 'feedLogs' is null or jsonb_typeof(payload -> 'feedLogs') in ('object', 'null'))
        and (payload -> 'baseStock' is null or jsonb_typeof(payload -> 'baseStock') in ('object', 'null'))
        and (payload -> 'baseStockKg' is null or jsonb_typeof(payload -> 'baseStockKg') in ('number', 'null'))
      );
  end if;
end;
$$;

create index if not exists farm_state_updated_at_idx
  on public.farm_state (updated_at desc);

comment on table public.farm_state is
  'Satu baris per akun: dokumen state harian. RLS membatasi baris hanya milik owner_id.';

comment on column public.farm_state.payload is
  'State aplikasi: dailyLogs/salesLogs dalam kg; peti = 10 kg; sizeMix adalah data ukuran telur tersembunyi.';