create or replace function public.create_merchant_for_current_user(p_name text, p_display_name text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_merchant_id uuid;
  v_user_id uuid := (select auth.uid());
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
revoke all on function public.create_merchant_for_current_user(text, text) from public, anon, authenticated;
grant execute on function public.create_merchant_for_current_user(text, text) to authenticated;
