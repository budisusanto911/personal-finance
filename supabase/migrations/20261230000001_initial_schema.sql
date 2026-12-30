-- =============================================================================
-- SakuChat (Personal Finance AI) — Initial PostgreSQL Schema, RLS & SQL RPCs
-- =============================================================================

create extension if not exists "pgcrypto";

-- -----------------------------------------------------------------------------
-- 1. TABLES
-- -----------------------------------------------------------------------------

create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null default 'Teman Saku',
  ai_persona text not null default 'bestie'
    check (ai_persona in ('bestie', 'coach', 'roasting')),
  subscription_tier text not null default 'free'
    check (subscription_tier in ('free', 'premium')),
  monthly_insight_quota_used integer not null default 0,
  quota_reset_at timestamptz not null default date_trunc('month', now()) + interval '1 month',
  payday_date integer not null default 1 check (payday_date between 1 and 28),
  monthly_budget_target numeric(14, 2) not null default 3000000,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.wallets (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null,
  type text not null default 'bank'
    check (type in ('cash', 'bank', 'ewallet', 'credit')),
  icon text not null default 'wallet',
  initial_balance numeric(14, 2) not null default 0,
  is_default boolean not null default false,
  created_at timestamptz not null default now(),
  unique (user_id, name)
);

create table if not exists public.categories (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null,
  icon text not null default 'tag',
  type text not null default 'expense'
    check (type in ('expense', 'income')),
  color_hex text not null default '#6366F1',
  is_default boolean not null default false,
  created_at timestamptz not null default now(),
  unique (user_id, name, type)
);

create table if not exists public.chat_messages (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  role text not null check (role in ('user', 'assistant')),
  content text not null,
  media_url text,
  intent text check (intent in ('LOG_TRANSACTION', 'ASK_INSIGHT', 'CLARIFY', 'SMALL_TALK')),
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create table if not exists public.transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  wallet_id uuid references public.wallets (id) on delete set null,
  category_id uuid references public.categories (id) on delete set null,
  source_message_id uuid references public.chat_messages (id) on delete set null,
  type text not null check (type in ('expense', 'income')),
  amount numeric(14, 2) not null check (amount > 0),
  merchant text not null default '',
  note text not null default '',
  occurred_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.budgets (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users (id) on delete cascade,
  category_id uuid not null references public.categories (id) on delete cascade,
  monthly_limit numeric(14, 2) not null check (monthly_limit > 0),
  period_month integer not null check (period_month between 1 and 12),
  period_year integer not null check (period_year >= 2024),
  created_at timestamptz not null default now(),
  unique (user_id, category_id, period_month, period_year)
);

-- Indexes for fast mobile & AI RPC queries
create index if not exists idx_transactions_user_occurred
  on public.transactions (user_id, occurred_at desc);
create index if not exists idx_transactions_user_category
  on public.transactions (user_id, category_id);
create index if not exists idx_chat_messages_user_created
  on public.chat_messages (user_id, created_at desc);

-- -----------------------------------------------------------------------------
-- 2. ROW LEVEL SECURITY (RLS)
-- -----------------------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.wallets enable row level security;
alter table public.categories enable row level security;
alter table public.chat_messages enable row level security;
alter table public.transactions enable row level security;
alter table public.budgets enable row level security;

-- Profiles
create policy "Users can view own profile"
  on public.profiles for select using (auth.uid() = id);
create policy "Users can update own profile"
  on public.profiles for update using (auth.uid() = id);

-- Wallets
create policy "Users manage own wallets"
  on public.wallets for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Categories
create policy "Users manage own categories"
  on public.categories for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Chat messages
create policy "Users manage own chat messages"
  on public.chat_messages for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Transactions
create policy "Users manage own transactions"
  on public.transactions for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- Budgets
create policy "Users manage own budgets"
  on public.budgets for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

-- -----------------------------------------------------------------------------
-- 3. AUTO-SEED NEW USER (Profile + Default Wallets + Indonesian Categories)
-- -----------------------------------------------------------------------------

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, display_name)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'display_name', split_part(new.email, '@', 1), 'Teman Saku')
  );

  -- Default wallets tailored for Indonesian users
  insert into public.wallets (user_id, name, type, icon, initial_balance, is_default)
  values
    (new.id, 'BCA', 'bank', 'bank', 0, true),
    (new.id, 'QRIS / E-Wallet', 'ewallet', 'smartphone', 0, false),
    (new.id, 'Cash', 'cash', 'banknote', 0, false);

  -- Default expense & income categories
  insert into public.categories (user_id, name, icon, type, color_hex, is_default)
  values
    (new.id, 'Makan & Minum', '🍜', 'expense', '#F97316', true),
    (new.id, 'Ngopi & Jajan', '☕', 'expense', '#A855F7', true),
    (new.id, 'Transportasi', '🛵', 'expense', '#3B82F6', true),
    (new.id, 'Belanja', '🛍️', 'expense', '#EC4899', true),
    (new.id, 'Tagihan & Langganan', '⚡', 'expense', '#EAB308', true),
    (new.id, 'Hiburan & Nongkrong', '🎬', 'expense', '#14B8A6', true),
    (new.id, 'Kesehatan', '💊', 'expense', '#EF4444', true),
    (new.id, 'Lainnya', '📦', 'expense', '#64748B', true),
    (new.id, 'Gaji', '💼', 'income', '#10B981', true),
    (new.id, 'Freelance / Bonus', '✨', 'income', '#06B6D4', true);

  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();

-- -----------------------------------------------------------------------------
-- 4. DETERMINISTIC SQL RPCs (AI Never Calculates Math Itself!)
-- -----------------------------------------------------------------------------

-- 4a. Monthly summary (income, expense, net, budget remaining)
create or replace function public.get_monthly_summary(
  p_start timestamptz default date_trunc('month', now()),
  p_end timestamptz default (date_trunc('month', now()) + interval '1 month')
)
returns jsonb
language plpgsql
security invoker
set search_path = public
as $$
declare
  v_user_id uuid := auth.uid();
  v_total_expense numeric(14, 2) := 0;
  v_total_income numeric(14, 2) := 0;
  v_tx_count integer := 0;
  v_budget_target numeric(14, 2) := 3000000;
begin
  select
    coalesce(sum(case when type = 'expense' then amount else 0 end), 0),
    coalesce(sum(case when type = 'income' then amount else 0 end), 0),
    count(*)
  into v_total_expense, v_total_income, v_tx_count
  from public.transactions
  where user_id = v_user_id
    and occurred_at >= p_start
    and occurred_at < p_end;

  select coalesce(monthly_budget_target, 3000000)
  into v_budget_target
  from public.profiles
  where id = v_user_id;

  return jsonb_build_object(
    'period_start', p_start,
    'period_end', p_end,
    'total_expense', v_total_expense,
    'total_income', v_total_income,
    'net_cashflow', v_total_income - v_total_expense,
    'transaction_count', v_tx_count,
    'monthly_budget_target', v_budget_target,
    'remaining_budget', v_budget_target - v_total_expense,
    'budget_used_percent',
      case when v_budget_target > 0
        then round((v_total_expense / v_budget_target) * 100, 1)
        else 0
      end
  );
end;
$$;

-- 4b. Category breakdown for charts & AI insight answers
create or replace function public.get_category_breakdown(
  p_start timestamptz default date_trunc('month', now()),
  p_end timestamptz default (date_trunc('month', now()) + interval '1 month')
)
returns table (
  category_id uuid,
  category_name text,
  category_icon text,
  color_hex text,
  total_amount numeric,
  tx_count bigint,
  share_percent numeric
)
language sql
security invoker
set search_path = public
as $$
  with totals as (
    select
      c.id as category_id,
      coalesce(c.name, 'Lainnya') as category_name,
      coalesce(c.icon, '📦') as category_icon,
      coalesce(c.color_hex, '#64748B') as color_hex,
      sum(t.amount) as total_amount,
      count(t.id) as tx_count
    from public.transactions t
    left join public.categories c on c.id = t.category_id
    where t.user_id = auth.uid()
      and t.type = 'expense'
      and t.occurred_at >= p_start
      and t.occurred_at < p_end
    group by c.id, c.name, c.icon, c.color_hex
  ),
  grand as (
    select coalesce(sum(total_amount), 0) as sum_all from totals
  )
  select
    totals.category_id,
    totals.category_name,
    totals.category_icon,
    totals.color_hex,
    totals.total_amount,
    totals.tx_count,
    case when grand.sum_all > 0
      then round((totals.total_amount / grand.sum_all) * 100, 1)
      else 0
    end as share_percent
  from totals, grand
  order by totals.total_amount desc;
$$;

-- 4c. Live wallet balances
create or replace function public.get_wallet_balances()
returns table (
  wallet_id uuid,
  name text,
  type text,
  icon text,
  initial_balance numeric,
  current_balance numeric
)
language sql
security invoker
set search_path = public
as $$
  select
    w.id as wallet_id,
    w.name,
    w.type,
    w.icon,
    w.initial_balance,
    w.initial_balance + coalesce(
      sum(case when t.type = 'income' then t.amount else -t.amount end),
      0
    ) as current_balance
  from public.wallets w
  left join public.transactions t on t.wallet_id = w.id and t.user_id = auth.uid()
  where w.user_id = auth.uid()
  group by w.id, w.name, w.type, w.icon, w.initial_balance
  order by w.is_default desc, w.name asc;
$$;
