create table if not exists public.merchant_cash_shifts(
 id uuid primary key default gen_random_uuid(),merchant_id uuid not null references public.merchants(id) on delete cascade,
 created_by uuid not null references auth.users(id) on delete restrict,client_ref text not null unique,
 opening_cash numeric(14,2) not null check(opening_cash>=0),opened_at timestamptz not null default now(),
 status text not null default 'open' check(status in ('open','closed')),
 closed_at timestamptz,unique(merchant_id,client_ref),check((status='open' and closed_at is null) or(status='closed' and closed_at is not null))
);
create unique index if not exists merchant_one_open_shift_idx on public.merchant_cash_shifts(merchant_id) where status='open';
create index if not exists merchant_cash_shifts_merchant_idx on public.merchant_cash_shifts(merchant_id,opened_at desc);
alter table public.merchant_sales add column if not exists shift_ref text;
alter table public.merchant_expenses add column if not exists shift_ref text;
alter table public.merchant_cash_closures add column if not exists shift_ref text;
create unique index if not exists merchant_cash_closures_shift_unique on public.merchant_cash_closures(merchant_id,shift_ref) where shift_ref is not null;
alter table public.merchant_cash_shifts enable row level security;
grant select on public.merchant_cash_shifts to authenticated;
drop policy if exists merchant_cash_shifts_owner_manager_read on public.merchant_cash_shifts;
create policy merchant_cash_shifts_owner_manager_read on public.merchant_cash_shifts for select to authenticated using(private.has_merchant_role(merchant_id,array['owner','manager']));

create or replace function public.open_violetta_cash_shift(p_merchant_id uuid,p_client_ref text,p_opening_cash numeric)
returns uuid language plpgsql security definer set search_path = '' as $$
declare u uuid:=(select auth.uid()); sid uuid;
begin
 if u is null or not private.has_merchant_role(p_merchant_id,array['owner','manager']) then raise exception 'owner or manager required'; end if;
 if length(trim(coalesce(p_client_ref,''))) not between 1 and 120 or p_opening_cash is null or p_opening_cash<0 then raise exception 'invalid opening'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_merchant_id::text,0));
 if exists(select 1 from public.merchant_cash_shifts where merchant_id=p_merchant_id and status='open') then raise exception 'an open shift already exists'; end if;
 insert into public.merchant_cash_shifts(merchant_id,created_by,client_ref,opening_cash) values(p_merchant_id,u,trim(p_client_ref),p_opening_cash) returning id into sid;
 return sid;
end; $$;
revoke all on function public.open_violetta_cash_shift(uuid,text,numeric) from public,anon;
grant execute on function public.open_violetta_cash_shift(uuid,text,numeric) to authenticated;

create or replace function public.record_violetta_sale_for_shift(p_merchant_id uuid,p_shift_ref text,p_payment_method text,p_discount_percent numeric,p_items jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare sid uuid; result jsonb; sale_id uuid;
begin
 if not private.has_merchant_role(p_merchant_id,array['owner','manager','employee']) then raise exception 'active merchant member required'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_merchant_id::text,0));
 select id into sid from public.merchant_cash_shifts where merchant_id=p_merchant_id and client_ref=trim(p_shift_ref) and status='open' for update;
 if sid is null then raise exception 'open shift required'; end if;
 result:=private.record_violetta_sale(p_merchant_id,p_payment_method,p_discount_percent,p_items);
 sale_id:=(result->>'id')::uuid;
 update public.merchant_sales set shift_ref=trim(p_shift_ref) where id=sale_id and merchant_id=p_merchant_id;
 return result;
end; $$;
revoke all on function public.record_violetta_sale_for_shift(uuid,text,text,numeric,jsonb) from public,anon;
grant execute on function public.record_violetta_sale_for_shift(uuid,text,text,numeric,jsonb) to authenticated;

create or replace function public.record_violetta_expense(p_merchant_id uuid,p_shift_ref text,p_client_ref text,p_amount numeric,p_payment_method text,p_category text,p_description text,p_occurred_at timestamptz default now())
returns uuid language plpgsql security definer set search_path = '' as $$
declare u uuid:=(select auth.uid()); expense_id uuid; s public.merchant_cash_shifts;
begin
 if u is null or not private.has_merchant_role(p_merchant_id,array['owner','manager']) then raise exception 'owner or manager required'; end if;
 if length(trim(coalesce(p_shift_ref,''))) not between 1 and 120 then raise exception 'valid open shift required'; end if;
 select * into s from public.merchant_cash_shifts where merchant_id=p_merchant_id and client_ref=trim(p_shift_ref) and status='open' for update;
 if not found then raise exception 'open shift required'; end if;
 if s.created_by<>u then raise exception 'shift owner only'; end if;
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

create or replace function public.list_violetta_branch_expenses(p_merchant_id uuid,p_limit integer default 300)
returns table(id uuid,client_ref text,occurred_at timestamptz,amount numeric,payment_method text,category text,description text,shift_ref text)
language plpgsql stable security definer set search_path = '' as $$
begin
 if not private.has_merchant_role(p_merchant_id,array['owner','manager']) then raise exception 'owner or manager required'; end if;
 return query select e.id,e.client_ref,e.occurred_at,e.amount,e.payment_method,e.category,e.description,e.shift_ref from public.merchant_expenses e where e.merchant_id=p_merchant_id order by e.occurred_at desc limit greatest(1,least(coalesce(p_limit,300),1000));
end; $$;
revoke all on function public.list_violetta_branch_expenses(uuid,integer) from public,anon;
grant execute on function public.list_violetta_branch_expenses(uuid,integer) to authenticated;

create or replace function public.close_violetta_cash_shift(p_merchant_id uuid,p_shift_ref text,p_counted_cash numeric,p_note text default '',p_counted_methods jsonb default '{}'::jsonb)
returns uuid language plpgsql security definer set search_path = '' as $$
declare u uuid:=(select auth.uid()); s public.merchant_cash_shifts; v_sales_count integer; v_sales_total numeric; v_cash_sales numeric; v_cash_expenses numeric; v_expected numeric; v_methods jsonb; v_expenses jsonb; v_differences jsonb; v_id uuid; v_closed timestamptz:=now();
begin
 if u is null or not private.has_merchant_role(p_merchant_id,array['owner','manager']) then raise exception 'owner or manager required'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_merchant_id::text,0));
 if p_counted_cash is null or p_counted_cash<0 then raise exception 'invalid cash count'; end if;
 select * into s from public.merchant_cash_shifts where merchant_id=p_merchant_id and client_ref=trim(p_shift_ref) and status='open' for update;
 if not found then raise exception 'open shift required'; end if;
 if coalesce(s.created_by,auth.uid())<>auth.uid() then raise exception 'shift owner only'; end if;
 select count(*)::integer,coalesce(sum(total),0),coalesce(sum(total) filter(where lower(payment_method) in ('efectivo','cash')),0)
 into v_sales_count,v_sales_total,v_cash_sales from public.merchant_sales where merchant_id=p_merchant_id and shift_ref=s.client_ref;
 select coalesce(sum(amount) filter(where lower(payment_method) in ('efectivo','cash')),0) into v_cash_expenses from public.merchant_expenses where merchant_id=p_merchant_id and shift_ref=s.client_ref;
 v_expected:=s.opening_cash+v_cash_sales-v_cash_expenses;
 select coalesce(jsonb_object_agg(payment_method,total), '{}'::jsonb) into v_methods from (select payment_method,sum(total) total from public.merchant_sales where merchant_id=p_merchant_id and shift_ref=s.client_ref group by payment_method) q;
 select coalesce(jsonb_agg(jsonb_build_object('amount',amount,'payment_method',payment_method,'category',category,'description',description,'occurred_at',occurred_at) order by occurred_at), '[]'::jsonb) into v_expenses from public.merchant_expenses where merchant_id=p_merchant_id and shift_ref=s.client_ref;
 if jsonb_typeof(coalesce(p_counted_methods,'{}'::jsonb))<>'object' then raise exception 'invalid counted methods'; end if;
 select coalesce(jsonb_object_agg(k,jsonb_build_object('sales',coalesce((v_methods->>k)::numeric,0),'expenses',coalesce((select sum(e.amount) from public.merchant_expenses e where e.merchant_id=p_merchant_id and e.shift_ref=s.client_ref and lower(e.payment_method)=lower(k)),0),'counted',case when p_counted_methods ? k then (p_counted_methods->>k)::numeric else null end,'difference',case when p_counted_methods ? k then (p_counted_methods->>k)::numeric-coalesce((v_methods->>k)::numeric,0)+coalesce((select sum(e.amount) from public.merchant_expenses e where e.merchant_id=p_merchant_id and e.shift_ref=s.client_ref and lower(e.payment_method)=lower(k)),0) else null end)),'{}'::jsonb) into v_differences from (select k from jsonb_object_keys(v_methods) k union select k from jsonb_object_keys(coalesce(p_counted_methods,'{}'::jsonb)) k union select distinct payment_method from public.merchant_expenses where merchant_id=p_merchant_id and shift_ref=s.client_ref) q(k);
 update public.merchant_cash_shifts set status='closed',closed_at=v_closed where id=s.id;
 insert into public.merchant_cash_closures(merchant_id,created_by,client_ref,closed_at,opening_cash,expected_cash,counted_cash,difference,sales_count,sales_total,summary,shift_ref)
 values(p_merchant_id,u,regexp_replace(s.client_ref,'[^0-9A-Za-z_-]','','g'),v_closed,s.opening_cash,v_expected,p_counted_cash,p_counted_cash-v_expected,v_sales_count,v_sales_total,jsonb_build_object('note',coalesce(p_note,''),'sales_by_method',v_methods,'method_reconciliation',v_differences,'cash_expenses',v_cash_expenses,'all_expenses',v_expenses,'calculated_by_server',true),s.client_ref)
 on conflict(merchant_id,shift_ref) where shift_ref is not null do nothing returning id into v_id;
 if v_id is null then select id into v_id from public.merchant_cash_closures where merchant_id=p_merchant_id and shift_ref=s.client_ref; end if;
 return v_id;
end; $$;
revoke all on function public.close_violetta_cash_shift(uuid,text,numeric,text,jsonb) from public,anon;
grant execute on function public.close_violetta_cash_shift(uuid,text,numeric,text,jsonb) to authenticated;
