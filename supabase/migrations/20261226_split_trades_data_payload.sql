-- Keep the derived trade cache out of the large shared JSONB payload.
create table if not exists public.trades_data_trades (
  user_id uuid primary key references auth.users(id) on delete cascade,
  trades jsonb not null default '[]'::jsonb,
  updated_at timestamptz not null default now(),
  constraint trades_data_trades_is_array check (jsonb_typeof(trades) = 'array')
);

alter table public.trades_data_trades enable row level security;
grant select, insert, update, delete on public.trades_data_trades to authenticated, service_role;

drop policy if exists "users can read own trade cache" on public.trades_data_trades;
create policy "users can read own trade cache"
  on public.trades_data_trades for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "users can insert own trade cache" on public.trades_data_trades;
create policy "users can insert own trade cache"
  on public.trades_data_trades for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "users can update own trade cache" on public.trades_data_trades;
create policy "users can update own trade cache"
  on public.trades_data_trades for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "users can delete own trade cache" on public.trades_data_trades;
create policy "users can delete own trade cache"
  on public.trades_data_trades for delete to authenticated
  using ((select auth.uid()) = user_id);

-- Idempotent backfill: preserve any row already written to the split table.
insert into public.trades_data_trades (user_id, trades, updated_at)
select user_id,
       case when jsonb_typeof(payload->'trades') = 'array' then payload->'trades' else '[]'::jsonb end,
       coalesce(updated_at, now())
from public.trades_data
on conflict (user_id) do nothing;
