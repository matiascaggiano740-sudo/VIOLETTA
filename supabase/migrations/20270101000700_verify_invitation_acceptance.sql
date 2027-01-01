create or replace function private.accept_current_user_invitations()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := (select auth.uid());
  v_email text := lower(trim(coalesce((select auth.jwt())->>'email','')));
  v_verified boolean := false;
  v_count integer := 0;
begin
  if v_user_id is null or v_email = '' then return 0; end if;
  select u.email_confirmed_at is not null into v_verified
  from auth.users u where u.id = v_user_id and lower(u.email) = v_email;
  if not coalesce(v_verified,false) then raise exception 'email must be confirmed before accepting an invitation'; end if;
  with marked as (
    update public.merchant_invitations i set accepted_at = now()
    where i.email = v_email and i.accepted_at is null and i.expires_at > now()
    returning i.merchant_id, i.email, i.role, i.created_by
  )
  insert into public.merchant_memberships(merchant_id,user_id,display_name,role,created_by)
  select m.merchant_id, v_user_id, split_part(v_email,'@',1), m.role, m.created_by
  from marked m
  on conflict (merchant_id,user_id) do nothing;
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;
revoke all on function private.accept_current_user_invitations() from public, anon;
grant execute on function private.accept_current_user_invitations() to authenticated;
