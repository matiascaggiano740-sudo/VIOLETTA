create index if not exists merchant_invitations_created_by_idx on public.merchant_invitations(created_by);

-- Managers may view team metadata but may never manage profiles or invitations.
drop policy memberships_insert_by_owner on public.merchant_memberships;
create policy memberships_insert_by_owner on public.merchant_memberships
for insert to authenticated
with check (
  role in ('manager','employee') and created_by=(select auth.uid())
  and private.has_merchant_role(merchant_id,array['owner'])
);
drop policy memberships_update_by_owner on public.merchant_memberships;
create policy memberships_update_by_owner on public.merchant_memberships
for update to authenticated
using (role in ('manager','employee') and private.has_merchant_role(merchant_id,array['owner']))
with check (role in ('manager','employee') and private.has_merchant_role(merchant_id,array['owner']));
drop policy memberships_delete_by_owner on public.merchant_memberships;
create policy memberships_delete_by_owner on public.merchant_memberships
for delete to authenticated
using (role in ('manager','employee') and private.has_merchant_role(merchant_id,array['owner']));

drop policy invitations_read_owner_manager on public.merchant_invitations;
create policy invitations_read_owner_only on public.merchant_invitations
for select to authenticated
using (private.has_merchant_role(merchant_id,array['owner']));
drop policy invitations_insert_owner on public.merchant_invitations;
create policy invitations_insert_owner on public.merchant_invitations
for insert to authenticated
with check (created_by=(select auth.uid()) and private.has_merchant_role(merchant_id,array['owner']));
drop policy invitations_update_owner on public.merchant_invitations;
create policy invitations_update_owner on public.merchant_invitations
for update to authenticated
using (private.has_merchant_role(merchant_id,array['owner']))
with check (private.has_merchant_role(merchant_id,array['owner']));
drop policy invitations_delete_owner on public.merchant_invitations;
create policy invitations_delete_owner on public.merchant_invitations
for delete to authenticated
using (private.has_merchant_role(merchant_id,array['owner']));

-- Do not allow direct membership inserts: initial owner and invitation acceptance use private SECURITY DEFINER functions.
revoke insert, update, delete on public.merchant_memberships from authenticated;
grant update (display_name,role,active) on public.merchant_memberships to authenticated;

create or replace function public.list_violetta_members(p_merchant_id uuid)
returns table(id uuid,user_id uuid,display_name text,role text,active boolean,created_at timestamptz)
language sql security invoker set search_path = ''
as $$
  select m.id,m.user_id,m.display_name,m.role,m.active,m.created_at
  from public.merchant_memberships m
  where m.merchant_id=p_merchant_id and private.has_merchant_role(p_merchant_id,array['owner','manager'])
  order by m.created_at asc;
$$;
revoke all on function public.list_violetta_members(uuid) from public, anon;
grant execute on function public.list_violetta_members(uuid) to authenticated;

create or replace function public.set_violetta_member(p_merchant_id uuid,p_user_id uuid,p_display_name text,p_role text,p_active boolean)
returns boolean language plpgsql security invoker set search_path = ''
as $$
begin
  if not private.has_merchant_role(p_merchant_id,array['owner']) then raise exception 'only the owner can manage profiles'; end if;
  if p_role not in ('manager','employee') then raise exception 'invalid role'; end if;
  if length(trim(coalesce(p_display_name,''))) not between 1 and 120 then raise exception 'invalid display name'; end if;
  update public.merchant_memberships set display_name=trim(p_display_name),role=p_role,active=p_active
  where merchant_id=p_merchant_id and user_id=p_user_id and role in ('manager','employee');
  return found;
end;
$$;
revoke all on function public.set_violetta_member(uuid,uuid,text,text,boolean) from public, anon;
grant execute on function public.set_violetta_member(uuid,uuid,text,text,boolean) to authenticated;
