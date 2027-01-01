create or replace function private.create_merchant_for_current_user(p_name text, p_display_name text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_merchant_id uuid;
  v_user_id uuid := (select auth.uid());
  v_email_verified boolean := false;
begin
  if v_user_id is null then raise exception 'authentication required'; end if;
  select u.email_confirmed_at is not null into v_email_verified from auth.users u where u.id = v_user_id;
  if not coalesce(v_email_verified,false) then raise exception 'confirm your email before creating a merchant'; end if;
  if length(trim(coalesce(p_name, ''))) not between 1 and 120 then raise exception 'invalid merchant name'; end if;
  if length(trim(coalesce(p_display_name, ''))) not between 1 and 120 then raise exception 'invalid owner display name'; end if;
  insert into public.merchants(name, created_by) values (trim(p_name), v_user_id) returning id into v_merchant_id;
  insert into public.merchant_memberships(merchant_id,user_id,display_name,role,created_by)
  values (v_merchant_id,v_user_id,trim(p_display_name),'owner',v_user_id);
  return v_merchant_id;
end;
$$;
revoke all on function private.create_merchant_for_current_user(text,text) from public, anon;
grant execute on function private.create_merchant_for_current_user(text,text) to authenticated;
