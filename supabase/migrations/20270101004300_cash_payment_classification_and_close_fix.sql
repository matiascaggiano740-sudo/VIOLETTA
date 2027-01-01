alter table public.merchant_sales add column if not exists payment_kind text not null default 'non_cash';
alter table public.merchant_expenses add column if not exists payment_kind text not null default 'non_cash';
update public.merchant_sales set payment_kind='cash' where lower(payment_method) in ('efectivo','cash');
update public.merchant_expenses set payment_kind='cash' where lower(payment_method) in ('efectivo','cash');
alter table public.merchant_sales drop constraint if exists merchant_sales_payment_kind_check;
alter table public.merchant_sales add constraint merchant_sales_payment_kind_check check(payment_kind in ('cash','non_cash'));
alter table public.merchant_expenses drop constraint if exists merchant_expenses_payment_kind_check;
alter table public.merchant_expenses add constraint merchant_expenses_payment_kind_check check(payment_kind in ('cash','non_cash'));

drop policy if exists merchant_cash_shifts_owner_manager_read on public.merchant_cash_shifts;
drop policy if exists merchant_cash_shifts_staff_read on public.merchant_cash_shifts;
create policy merchant_cash_shifts_staff_read on public.merchant_cash_shifts for select to authenticated using(private.has_merchant_role(merchant_id,array['owner','manager','employee']));

drop function if exists public.get_open_violetta_cash_shift(uuid);
create or replace function public.get_open_violetta_cash_shift(p_merchant_id uuid)
returns table(shift_id uuid,shift_ref text,opening_cash numeric,opened_at timestamptz,created_by uuid)
language plpgsql stable security definer set search_path = '' as $$
begin
 if not private.has_merchant_role(p_merchant_id,array['owner','manager','employee']) then raise exception 'active merchant member required'; end if;
 return query select s.id,s.client_ref,s.opening_cash,s.opened_at,s.created_by from public.merchant_cash_shifts s where s.merchant_id=p_merchant_id and s.status='open' order by s.opened_at desc limit 1;
end; $$;
revoke all on function public.get_open_violetta_cash_shift(uuid) from public,anon;
grant execute on function public.get_open_violetta_cash_shift(uuid) to authenticated;

drop function if exists public.record_violetta_sale_for_shift(uuid,text,text,numeric,jsonb);
create or replace function public.record_violetta_sale_for_shift(p_merchant_id uuid,p_shift_ref text,p_payment_method text,p_payment_kind text,p_discount_percent numeric,p_items jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare sid uuid; result jsonb; sale_id uuid;
begin
 if not private.has_merchant_role(p_merchant_id,array['owner','manager','employee']) then raise exception 'active merchant member required'; end if;
 if p_payment_kind not in ('cash','non_cash') then raise exception 'invalid payment kind'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_merchant_id::text,0));
 select id into sid from public.merchant_cash_shifts where merchant_id=p_merchant_id and client_ref=trim(p_shift_ref) and status='open' for update;
 if sid is null then raise exception 'open shift required'; end if;
 result:=private.record_violetta_sale(p_merchant_id,p_payment_method,p_discount_percent,p_items);
 sale_id:=(result->>'id')::uuid;
 update public.merchant_sales set shift_ref=trim(p_shift_ref),payment_kind=p_payment_kind where id=sale_id and merchant_id=p_merchant_id;
 return result;
end; $$;
revoke all on function public.record_violetta_sale_for_shift(uuid,text,text,text,numeric,jsonb) from public,anon;
grant execute on function public.record_violetta_sale_for_shift(uuid,text,text,text,numeric,jsonb) to authenticated;

drop function if exists public.record_violetta_expense(uuid,text,text,numeric,text,text,text,timestamptz);
create or replace function public.record_violetta_expense(p_merchant_id uuid,p_shift_ref text,p_client_ref text,p_amount numeric,p_payment_method text,p_payment_kind text,p_category text,p_description text,p_occurred_at timestamptz default now())
returns uuid language plpgsql security definer set search_path = '' as $$
declare u uuid:=(select auth.uid()); expense_id uuid; s public.merchant_cash_shifts;
begin
 if u is null or not private.has_merchant_role(p_merchant_id,array['owner','manager']) then raise exception 'owner or manager required'; end if;
 if p_payment_kind not in ('cash','non_cash') then raise exception 'invalid payment kind'; end if;
 if length(trim(coalesce(p_shift_ref,''))) not between 1 and 120 then raise exception 'valid open shift required'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_merchant_id::text,0));
 select * into s from public.merchant_cash_shifts where merchant_id=p_merchant_id and client_ref=trim(p_shift_ref) and status='open' for update;
 if not found then raise exception 'open shift required'; end if;
 if s.created_by<>u then raise exception 'shift owner only'; end if;
 if length(trim(coalesce(p_client_ref,''))) not between 1 and 120 then raise exception 'invalid expense reference'; end if;
 if exists(select 1 from public.merchant_expenses where merchant_id=p_merchant_id and client_ref=trim(p_client_ref)) then select id into expense_id from public.merchant_expenses where merchant_id=p_merchant_id and client_ref=trim(p_client_ref); return expense_id; end if;
 if p_amount is null or p_amount<=0 or p_amount>999999999999.99 then raise exception 'invalid amount'; end if;
 if length(trim(coalesce(p_payment_method,''))) not between 1 and 60 then raise exception 'invalid payment method'; end if;
 if length(trim(coalesce(p_category,''))) not between 1 and 60 then raise exception 'invalid expense category'; end if;
 if length(trim(coalesce(p_description,''))) not between 1 and 240 then raise exception 'expense description required'; end if;
 insert into public.merchant_expenses(merchant_id,created_by,shift_ref,client_ref,amount,payment_method,payment_kind,category,description,occurred_at)
 values(p_merchant_id,u,trim(p_shift_ref),trim(p_client_ref),round(p_amount,2),trim(p_payment_method),p_payment_kind,trim(p_category),trim(p_description),coalesce(p_occurred_at,now()))
 on conflict(merchant_id,client_ref) do nothing returning id into expense_id;
 if expense_id is null then select id into expense_id from public.merchant_expenses where merchant_id=p_merchant_id and client_ref=trim(p_client_ref); end if;
 return expense_id;
end; $$;
revoke all on function public.record_violetta_expense(uuid,text,text,numeric,text,text,text,text,timestamptz) from public,anon;
grant execute on function public.record_violetta_expense(uuid,text,text,numeric,text,text,text,text,timestamptz) to authenticated;

drop function if exists public.list_violetta_branch_expenses(uuid,integer);
create function public.list_violetta_branch_expenses(p_merchant_id uuid,p_limit integer default 300)
returns table(id uuid,client_ref text,occurred_at timestamptz,amount numeric,payment_method text,payment_kind text,category text,description text,shift_ref text)
language plpgsql stable security definer set search_path = '' as $$
begin
 if not private.has_merchant_role(p_merchant_id,array['owner','manager']) then raise exception 'owner or manager required'; end if;
 return query select e.id,e.client_ref,e.occurred_at,e.amount,e.payment_method,e.payment_kind,e.category,e.description,e.shift_ref from public.merchant_expenses e where e.merchant_id=p_merchant_id order by e.occurred_at desc limit greatest(1,least(coalesce(p_limit,300),1000));
end; $$;
revoke all on function public.list_violetta_branch_expenses(uuid,integer) from public,anon;
grant execute on function public.list_violetta_branch_expenses(uuid,integer) to authenticated;

drop function if exists public.close_violetta_cash_shift(uuid,text,numeric,text);
drop function if exists public.close_violetta_cash_shift(uuid,text,numeric,text,jsonb);
create or replace function public.close_violetta_cash_shift(p_merchant_id uuid,p_shift_ref text,p_counted_cash numeric,p_note text,p_counted_methods jsonb)
returns uuid language plpgsql security definer set search_path = '' as $$
declare u uuid:=(select auth.uid()); s public.merchant_cash_shifts; v_sales_count integer; v_sales_total numeric; v_cash_sales numeric; v_cash_expenses numeric; v_expected numeric; v_methods jsonb; v_expenses jsonb; v_differences jsonb; v_id uuid; v_closed timestamptz:=now();
begin
 if u is null or not private.has_merchant_role(p_merchant_id,array['owner','manager']) then raise exception 'owner or manager required'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_merchant_id::text,0));
 if p_counted_cash is null or p_counted_cash<0 or jsonb_typeof(coalesce(p_counted_methods,'{}'::jsonb))<>'object' then raise exception 'invalid cash count'; end if;
 select * into s from public.merchant_cash_shifts where merchant_id=p_merchant_id and client_ref=trim(p_shift_ref) and status='open' for update;
 if not found then raise exception 'open shift required'; end if;
 if s.created_by<>u then raise exception 'shift owner only'; end if;
 select count(*)::integer,coalesce(sum(total),0),coalesce(sum(total) filter(where payment_kind='cash'),0) into v_sales_count,v_sales_total,v_cash_sales from public.merchant_sales where merchant_id=p_merchant_id and shift_ref=s.client_ref;
 select coalesce(sum(amount) filter(where payment_kind='cash'),0) into v_cash_expenses from public.merchant_expenses where merchant_id=p_merchant_id and shift_ref=s.client_ref;
 v_expected:=s.opening_cash+v_cash_sales-v_cash_expenses;
 select coalesce(jsonb_object_agg(payment_method,total),'{}'::jsonb) into v_methods from (select payment_method,sum(total) total from public.merchant_sales where merchant_id=p_merchant_id and shift_ref=s.client_ref group by payment_method) q;
 select coalesce(jsonb_agg(jsonb_build_object('amount',amount,'payment_method',payment_method,'payment_kind',payment_kind,'category',category,'description',description,'occurred_at',occurred_at) order by occurred_at),'[]'::jsonb) into v_expenses from public.merchant_expenses where merchant_id=p_merchant_id and shift_ref=s.client_ref;
 select coalesce(jsonb_object_agg(k,jsonb_build_object('sales',coalesce((v_methods->>k)::numeric,0),'expenses',coalesce((select sum(e.amount) from public.merchant_expenses e where e.merchant_id=p_merchant_id and e.shift_ref=s.client_ref and lower(e.payment_method)=lower(k)),0),'counted',case when p_counted_methods ? k then (p_counted_methods->>k)::numeric else null end,'difference',case when p_counted_methods ? k then (p_counted_methods->>k)::numeric-(coalesce((v_methods->>k)::numeric,0)-coalesce((select sum(e.amount) from public.merchant_expenses e where e.merchant_id=p_merchant_id and e.shift_ref=s.client_ref and lower(e.payment_method)=lower(k)),0)+case when exists(select 1 from public.merchant_sales ms where ms.merchant_id=p_merchant_id and ms.shift_ref=s.client_ref and ms.payment_method=k and ms.payment_kind='cash') then s.opening_cash else 0 end) else null end)),'{}'::jsonb) into v_differences from (select k from jsonb_object_keys(v_methods) k union select k from jsonb_object_keys(coalesce(p_counted_methods,'{}'::jsonb)) k union select distinct payment_method from public.merchant_expenses where merchant_id=p_merchant_id and shift_ref=s.client_ref) q(k);
 update public.merchant_cash_shifts set status='closed',closed_at=v_closed where id=s.id;
 insert into public.merchant_cash_closures(merchant_id,created_by,client_ref,closed_at,opening_cash,expected_cash,counted_cash,difference,sales_count,sales_total,summary,shift_ref)
 values(p_merchant_id,u,regexp_replace(s.client_ref,'[^0-9A-Za-z_-]','','g'),v_closed,s.opening_cash,v_expected,p_counted_cash,p_counted_cash-v_expected,v_sales_count,v_sales_total,jsonb_build_object('note',coalesce(p_note,''),'sales_by_method',v_methods,'method_reconciliation',v_differences,'cash_expenses',v_cash_expenses,'all_expenses',v_expenses,'calculated_by_server',true),s.client_ref)
 on conflict(merchant_id,shift_ref) where shift_ref is not null do nothing returning id into v_id;
 if v_id is null then select id into v_id from public.merchant_cash_closures where merchant_id=p_merchant_id and shift_ref=s.client_ref; end if;
 return v_id;
end; $$;
revoke all on function public.close_violetta_cash_shift(uuid,text,numeric,text,jsonb) from public,anon;
grant execute on function public.close_violetta_cash_shift(uuid,text,numeric,text,jsonb) to authenticated;
