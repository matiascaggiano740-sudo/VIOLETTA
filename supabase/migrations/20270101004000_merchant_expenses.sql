create table if not exists public.merchant_expenses (
 id uuid primary key default gen_random_uuid(),
 merchant_id uuid not null references public.merchants(id) on delete cascade,
 created_by uuid not null references auth.users(id) on delete restrict,
 shift_ref text not null check(length(trim(shift_ref)) between 1 and 120),
 client_ref text not null check(length(trim(client_ref)) between 1 and 120),
 occurred_at timestamptz not null default now(),
 amount numeric(14,2) not null check(amount > 0),
 payment_method text not null check(length(trim(payment_method)) between 1 and 60),
 category text not null check(length(trim(category)) between 1 and 60),
 description text not null check(length(trim(description)) between 1 and 240),
 created_at timestamptz not null default now(),
 unique(merchant_id,client_ref)
);
create index if not exists merchant_expenses_shift_idx on public.merchant_expenses(merchant_id,shift_ref,occurred_at desc);
create index if not exists merchant_expenses_date_idx on public.merchant_expenses(merchant_id,occurred_at desc);
alter table public.merchant_expenses enable row level security;
grant select on public.merchant_expenses to authenticated;
drop policy if exists merchant_expenses_owner_manager_read on public.merchant_expenses;
create policy merchant_expenses_owner_manager_read on public.merchant_expenses
 for select to authenticated using(private.has_merchant_role(merchant_id,array['owner','manager']));

create or replace function public.record_violetta_expense(
 p_merchant_id uuid,p_shift_ref text,p_client_ref text,p_amount numeric,
 p_payment_method text,p_category text,p_description text,p_occurred_at timestamptz default now()
) returns uuid language plpgsql security definer set search_path = '' as $$
declare u uuid := (select auth.uid()); expense_id uuid;
begin
 if u is null or not private.has_merchant_role(p_merchant_id,array['owner','manager']) then raise exception 'owner or manager required'; end if;
 if length(trim(coalesce(p_shift_ref,''))) not between 1 and 120 then raise exception 'valid open shift required'; end if;
 if length(trim(coalesce(p_client_ref,''))) not between 1 and 120 then raise exception 'invalid expense reference'; end if;
 if p_amount is null or p_amount<=0 or p_amount>999999999999.99 then raise exception 'invalid amount'; end if;
 if length(trim(coalesce(p_payment_method,''))) not between 1 and 60 then raise exception 'invalid payment method'; end if;
 if length(trim(coalesce(p_category,''))) not between 1 and 60 then raise exception 'invalid expense category'; end if;
 if length(trim(coalesce(p_description,''))) not between 1 and 240 then raise exception 'expense description required'; end if;
 insert into public.merchant_expenses(merchant_id,created_by,shift_ref,client_ref,amount,payment_method,category,description,occurred_at)
 values(p_merchant_id,u,trim(p_shift_ref),trim(p_client_ref),round(p_amount,2),trim(p_payment_method),trim(p_category),trim(p_description),coalesce(p_occurred_at,now()))
 on conflict(merchant_id,client_ref) do nothing returning id into expense_id;
 if expense_id is null then select id into expense_id from public.merchant_expenses where merchant_id=p_merchant_id and client_ref=trim(p_client_ref); end if;
 return expense_id;
end; $$;
revoke all on function public.record_violetta_expense(uuid,text,text,numeric,text,text,text,timestamptz) from public,anon;
grant execute on function public.record_violetta_expense(uuid,text,text,numeric,text,text,text,timestamptz) to authenticated;
