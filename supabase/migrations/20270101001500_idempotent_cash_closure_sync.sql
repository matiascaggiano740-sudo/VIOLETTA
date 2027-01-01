alter table public.merchant_cash_closures add column if not exists client_ref text;
create unique index if not exists merchant_cash_closures_client_ref_unique
  on public.merchant_cash_closures(merchant_id, client_ref) where client_ref is not null;

create or replace function private.email_exists_in_merchant(p_merchant_id uuid,p_email text)
returns boolean language sql stable security definer set search_path = ''
as $$
  select private.has_merchant_role(p_merchant_id,array['owner']) and (
    exists(select 1 from public.merchant_memberships m join auth.users u on u.id=m.user_id
      where m.merchant_id=p_merchant_id and lower(u.email)=lower(trim(p_email)))
    or exists(select 1 from public.merchant_invitations i
      where i.merchant_id=p_merchant_id and i.email=lower(trim(p_email)) and i.accepted_at is null)
  );
$$;
revoke all on function private.email_exists_in_merchant(uuid,text) from public,anon;
grant execute on function private.email_exists_in_merchant(uuid,text) to authenticated;
create or replace function public.violetta_email_exists_in_merchant(p_merchant_id uuid,p_email text)
returns boolean language sql security invoker set search_path = ''
as $$ select private.email_exists_in_merchant(p_merchant_id,p_email); $$;
revoke all on function public.violetta_email_exists_in_merchant(uuid,text) from public,anon;
grant execute on function public.violetta_email_exists_in_merchant(uuid,text) to authenticated;

create or replace function public.save_violetta_cash_closure(
  p_merchant_id uuid,p_client_ref text,p_closed_at timestamptz,p_opening_cash numeric,
  p_expected_cash numeric,p_counted_cash numeric,p_sales_count integer,p_sales_total numeric,p_summary jsonb
)
returns uuid language plpgsql security invoker set search_path = ''
as $$
declare v_id uuid; v_user_id uuid := (select auth.uid());
begin
  if v_user_id is null or not private.has_merchant_role(p_merchant_id,array['owner','manager']) then
    raise exception 'owner or manager required';
  end if;
  if length(trim(coalesce(p_client_ref,''))) not between 1 and 80 then raise exception 'invalid closure reference'; end if;
  insert into public.merchant_cash_closures(merchant_id,created_by,client_ref,closed_at,opening_cash,expected_cash,counted_cash,difference,sales_count,sales_total,summary)
  values(p_merchant_id,v_user_id,p_client_ref,p_closed_at,p_opening_cash,p_expected_cash,p_counted_cash,p_counted_cash-p_expected_cash,p_sales_count,p_sales_total,coalesce(p_summary,'{}'::jsonb))
  on conflict(merchant_id,client_ref) where client_ref is not null do nothing;
  select id into v_id from public.merchant_cash_closures where merchant_id=p_merchant_id and client_ref=p_client_ref;
  return v_id;
end;
$$;
revoke all on function public.save_violetta_cash_closure(uuid,text,timestamptz,numeric,numeric,numeric,integer,numeric,jsonb) from public,anon;
grant execute on function public.save_violetta_cash_closure(uuid,text,timestamptz,numeric,numeric,numeric,integer,numeric,jsonb) to authenticated;
