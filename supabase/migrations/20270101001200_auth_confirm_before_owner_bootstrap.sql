create or replace function public.create_merchant_for_current_user(p_name text, p_display_name text)
returns uuid language sql security invoker set search_path = ''
as $$ select private.create_merchant_for_current_user(p_name,p_display_name); $$;
revoke all on function public.create_merchant_for_current_user(text,text) from public, anon, authenticated;
grant execute on function public.create_merchant_for_current_user(text,text) to authenticated;

create or replace function private.create_merchant_for_current_user(p_name text, p_display_name text)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare v_merchant_id uuid; v_user_id uuid := (select auth.uid()); v_email_verified boolean := false;
begin
  if v_user_id is null then raise exception 'authentication required'; end if;
  select u.email_confirmed_at is not null into v_email_verified from auth.users u where u.id=v_user_id;
  if not coalesce(v_email_verified,false) then raise exception 'confirm your email before creating a merchant'; end if;
  if length(trim(coalesce(p_name,''))) not between 1 and 120 then raise exception 'invalid merchant name'; end if;
  if length(trim(coalesce(p_display_name,''))) not between 1 and 120 then raise exception 'invalid owner display name'; end if;
  if exists(select 1 from public.merchant_memberships where user_id=v_user_id and active) then raise exception 'user already belongs to a merchant'; end if;
  insert into public.merchants(name,created_by) values(trim(p_name),v_user_id) returning id into v_merchant_id;
  insert into public.merchant_memberships(merchant_id,user_id,display_name,role,created_by)
  values(v_merchant_id,v_user_id,trim(p_display_name),'owner',v_user_id);
  return v_merchant_id;
end;
$$;
revoke all on function private.create_merchant_for_current_user(text,text) from public, anon;
grant execute on function private.create_merchant_for_current_user(text,text) to authenticated;

create or replace function private.accept_current_user_invitations()
returns integer language plpgsql security definer set search_path = ''
as $$
declare v_user_id uuid := (select auth.uid()); v_email text := lower(trim(coalesce((select auth.jwt())->>'email',''))); v_verified boolean := false; v_count integer := 0;
begin
  if v_user_id is null or v_email='' then return 0; end if;
  select u.email_confirmed_at is not null into v_verified from auth.users u where u.id=v_user_id and lower(u.email)=v_email;
  if not coalesce(v_verified,false) then raise exception 'email must be confirmed before accepting an invitation'; end if;
  with marked as (
    update public.merchant_invitations i set accepted_at=now()
    where i.email=v_email and i.accepted_at is null and i.expires_at>now()
      and not exists(select 1 from public.merchant_memberships m where m.merchant_id=i.merchant_id and m.user_id=v_user_id)
    returning i.merchant_id,i.role,i.created_by
  )
  insert into public.merchant_memberships(merchant_id,user_id,display_name,role,created_by)
  select m.merchant_id,v_user_id,split_part(v_email,'@',1),m.role,m.created_by from marked m
  on conflict(merchant_id,user_id) do nothing;
  get diagnostics v_count=row_count;
  return v_count;
end;
$$;
revoke all on function private.accept_current_user_invitations() from public, anon;
grant execute on function private.accept_current_user_invitations() to authenticated;

create or replace function public.accept_violetta_invitations()
returns integer language sql security invoker set search_path = ''
as $$ select private.accept_current_user_invitations(); $$;
revoke all on function public.accept_violetta_invitations() from public, anon;
grant execute on function public.accept_violetta_invitations() to authenticated;

drop policy sales_insert_employee_or_manager on public.merchant_sales;
create policy sales_insert_active_staff on public.merchant_sales for insert to authenticated
with check(created_by=(select auth.uid()) and private.has_merchant_role(merchant_id,array['owner','manager','employee']));
