create table public.merchants (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(trim(name)) between 1 and 120),
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now()
);

create table public.merchant_memberships (
  id uuid primary key default gen_random_uuid(),
  merchant_id uuid not null references public.merchants(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  display_name text not null check (length(trim(display_name)) between 1 and 120),
  role text not null check (role in ('owner','manager','employee')),
  active boolean not null default true,
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now(),
  unique (merchant_id, user_id)
);

create table public.merchant_sales (
  id uuid primary key default gen_random_uuid(),
  merchant_id uuid not null references public.merchants(id) on delete cascade,
  created_by uuid not null references auth.users(id) on delete restrict,
  sold_at timestamptz not null default now(),
  total numeric(14,2) not null check (total > 0),
  payment_method text not null check (length(trim(payment_method)) between 1 and 60),
  receipt_type text not null default 'commercial' check (receipt_type = 'commercial'),
  items jsonb not null check (jsonb_typeof(items) = 'array'),
  created_at timestamptz not null default now()
);

create table public.merchant_cash_closures (
  id uuid primary key default gen_random_uuid(),
  merchant_id uuid not null references public.merchants(id) on delete cascade,
  created_by uuid not null references auth.users(id) on delete restrict,
  closed_at timestamptz not null,
  opening_cash numeric(14,2) not null default 0 check (opening_cash >= 0),
  expected_cash numeric(14,2) not null default 0 check (expected_cash >= 0),
  counted_cash numeric(14,2) not null default 0 check (counted_cash >= 0),
  difference numeric(14,2) not null,
  sales_count integer not null default 0 check (sales_count >= 0),
  sales_total numeric(14,2) not null default 0 check (sales_total >= 0),
  summary jsonb not null default '{}'::jsonb check (jsonb_typeof(summary) = 'object'),
  created_at timestamptz not null default now()
);

create index merchant_memberships_user_idx on public.merchant_memberships(user_id, active);
create index merchant_sales_tenant_date_idx on public.merchant_sales(merchant_id, sold_at desc);
create index merchant_cash_closures_tenant_date_idx on public.merchant_cash_closures(merchant_id, closed_at desc);

create function public.has_merchant_role(p_merchant_id uuid, p_roles text[])
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.merchant_memberships m
    where m.merchant_id = p_merchant_id
      and m.user_id = auth.uid()
      and m.active
      and m.role = any(p_roles)
  );
$$;

revoke all on function public.has_merchant_role(uuid, text[]) from public;
grant execute on function public.has_merchant_role(uuid, text[]) to authenticated;

create function public.create_merchant_for_current_user(p_name text, p_display_name text)
returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  v_merchant_id uuid;
  v_user_id uuid := auth.uid();
begin
  if v_user_id is null then
    raise exception 'authentication required';
  end if;
  if length(trim(coalesce(p_name, ''))) not between 1 and 120 then
    raise exception 'merchant name must contain 1 to 120 characters';
  end if;
  if length(trim(coalesce(p_display_name, ''))) not between 1 and 120 then
    raise exception 'display name must contain 1 to 120 characters';
  end if;
  insert into public.merchants(name, created_by)
  values (trim(p_name), v_user_id)
  returning id into v_merchant_id;
  insert into public.merchant_memberships(merchant_id, user_id, display_name, role, created_by)
  values (v_merchant_id, v_user_id, trim(p_display_name), 'owner', v_user_id);
  return v_merchant_id;
end;
$$;

revoke all on function public.create_merchant_for_current_user(text, text) from public;
grant execute on function public.create_merchant_for_current_user(text, text) to authenticated;

grant select on public.merchants, public.merchant_memberships, public.merchant_sales, public.merchant_cash_closures to authenticated;
grant insert, update, delete on public.merchant_memberships to authenticated;
grant insert on public.merchant_sales, public.merchant_cash_closures to authenticated;

alter table public.merchants enable row level security;
alter table public.merchant_memberships enable row level security;
alter table public.merchant_sales enable row level security;
alter table public.merchant_cash_closures enable row level security;

create policy merchants_select_members on public.merchants
for select to authenticated
using (public.has_merchant_role(id, array['owner','manager','employee']));

create policy memberships_select_self_or_managers on public.merchant_memberships
for select to authenticated
using (user_id = auth.uid() or public.has_merchant_role(merchant_id, array['owner','manager']));

create policy memberships_insert_by_owner on public.merchant_memberships
for insert to authenticated
with check (
  role in ('manager','employee')
  and created_by = auth.uid()
  and public.has_merchant_role(merchant_id, array['owner'])
);

create policy memberships_update_by_owner on public.merchant_memberships
for update to authenticated
using (role in ('manager','employee') and public.has_merchant_role(merchant_id, array['owner']))
with check (role in ('manager','employee') and public.has_merchant_role(merchant_id, array['owner']));

create policy memberships_delete_by_owner on public.merchant_memberships
for delete to authenticated
using (role in ('manager','employee') and public.has_merchant_role(merchant_id, array['owner']));

create policy sales_insert_active_staff on public.merchant_sales
for insert to authenticated
with check (
  created_by = auth.uid()
  and public.has_merchant_role(merchant_id, array['owner','manager','employee'])
);

create policy sales_select_owner_manager_or_creator on public.merchant_sales
for select to authenticated
using (
  public.has_merchant_role(merchant_id, array['owner','manager'])
  or created_by = auth.uid()
);

create policy closures_insert_active_staff on public.merchant_cash_closures
for insert to authenticated
with check (
  created_by = auth.uid()
  and public.has_merchant_role(merchant_id, array['owner','manager','employee'])
);

create policy closures_select_owner_manager_or_creator on public.merchant_cash_closures
for select to authenticated
using (
  public.has_merchant_role(merchant_id, array['owner','manager'])
  or created_by = auth.uid()
);
