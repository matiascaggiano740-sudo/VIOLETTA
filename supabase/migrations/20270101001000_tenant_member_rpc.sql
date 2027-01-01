create or replace function public.list_violetta_members(p_merchant_id uuid)
returns table(id uuid,user_id uuid,display_name text,role text,active boolean,created_at timestamptz)
language sql
security invoker
set search_path = ''
as $$
  select m.id,m.user_id,m.display_name,m.role,m.active,m.created_at
  from public.merchant_memberships m
  where m.merchant_id=p_merchant_id
    and private.has_merchant_role(p_merchant_id,array['owner','manager'])
  order by m.created_at asc;
$$;
revoke all on function public.list_violetta_members(uuid) from public, anon;
grant execute on function public.list_violetta_members(uuid) to authenticated;

create or replace function public.set_violetta_member(p_merchant_id uuid,p_user_id uuid,p_display_name text,p_role text,p_active boolean)
returns boolean
language plpgsql
security invoker
set search_path = ''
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
