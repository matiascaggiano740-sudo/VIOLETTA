-- Employees can join the shared open drawer with their own user accounts;
-- open and close permissions remain owner/manager only.
create or replace function public.get_open_violetta_cash_shift(p_merchant_id uuid)
returns table(shift_id uuid,shift_ref text,opening_cash numeric,opened_at timestamptz,created_by uuid)
language plpgsql stable security definer set search_path='' as $$
begin if not private.has_merchant_role(p_merchant_id,array['owner','manager','employee'])then raise exception 'active member required';end if;return query select s.id,s.client_ref,s.opening_cash,s.opened_at,s.created_by from public.merchant_cash_shifts s where s.merchant_id=p_merchant_id and s.status='open'order by s.opened_at desc limit 1;end;$$;
revoke all on function public.get_open_violetta_cash_shift(uuid)from public,anon;grant execute on function public.get_open_violetta_cash_shift(uuid)to authenticated;

create or replace function public.record_violetta_expense(p_merchant_id uuid,p_shift_ref text,p_client_ref text,p_amount numeric,p_payment_method text,p_payment_kind text,p_category text,p_description text,p_occurred_at timestamptz default now())
returns uuid language plpgsql security definer set search_path='' as $$
declare u uuid:=(select auth.uid());eid uuid;
begin
 if u is null or not public.violetta_has_permission(p_merchant_id,u,'can_record_expense')then raise exception 'expense permission required';end if;
 if p_payment_kind not in('cash','non_cash')or length(trim(coalesce(p_shift_ref,'')))not between 1 and 120 or length(trim(coalesce(p_client_ref,'')))not between 1 and 120 or p_amount is null or p_amount<=0 or length(trim(coalesce(p_payment_method,'')))not between 1 and 60 or length(trim(coalesce(p_category,'')))not between 1 and 60 or length(trim(coalesce(p_description,'')))not between 1 and 240 then raise exception 'invalid expense';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_merchant_id::text,0));if not exists(select 1 from public.merchant_cash_shifts where merchant_id=p_merchant_id and client_ref=trim(p_shift_ref)and status='open')then raise exception 'open shift required';end if;
 insert into public.merchant_expenses(merchant_id,created_by,shift_ref,client_ref,amount,payment_method,payment_kind,category,description,occurred_at)values(p_merchant_id,u,trim(p_shift_ref),trim(p_client_ref),round(p_amount,2),trim(p_payment_method),p_payment_kind,trim(p_category),trim(p_description),coalesce(p_occurred_at,now()))on conflict(merchant_id,client_ref)do nothing returning id into eid;
 if eid is null then select id into eid from public.merchant_expenses where merchant_id=p_merchant_id and client_ref=trim(p_client_ref);end if;return eid;
end;$$;
revoke all on function public.record_violetta_expense(uuid,text,text,numeric,text,text,text,text,timestamptz)from public,anon;grant execute on function public.record_violetta_expense(uuid,text,text,numeric,text,text,text,text,timestamptz)to authenticated;
