-- Do not attach a membership at auth.users insert time: signup email may not yet be verified.
drop trigger if exists violetta_accept_invite_after_signup on auth.users;
drop function if exists private.attach_invitation_after_signup();

-- Keep the SECURITY DEFINER bootstrap implementation private; expose only an invoker RPC.
create or replace function private.create_merchant_for_current_user(p_name text, p_display_name text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_merchant_id uuid;
  v_user_id uuid := (select auth.uid());
begin
  if v_user_id is null then raise exception 'authentication required'; end if;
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

create or replace function public.create_merchant_for_current_user(p_name text, p_display_name text)
returns uuid
language sql
security invoker
set search_path = ''
as $$ select private.create_merchant_for_current_user(p_name,p_display_name); $$;
revoke all on function public.create_merchant_for_current_user(text,text) from public, anon;
grant execute on function public.create_merchant_for_current_user(text,text) to authenticated;

-- Invitations can only be edited by owners; constrain edits to role/profile lifecycle fields.
revoke insert, update, delete on public.merchant_invitations from authenticated;
grant insert (merchant_id,email,role,created_by) on public.merchant_invitations to authenticated;
grant update (role,expires_at,accepted_at) on public.merchant_invitations to authenticated;
grant delete on public.merchant_invitations to authenticated;
