create or replace function public.enforce_violetta_support_author_role()
returns trigger language plpgsql security invoker set search_path = ''
as $$
declare v_role text;
begin
  select m.role into v_role from public.merchant_memberships m
    where m.merchant_id=new.merchant_id and m.user_id=(select auth.uid()) and m.active;
  if v_role is null then raise exception 'active merchant membership required'; end if;
  if new.author_id is distinct from (select auth.uid()) or new.author_role is distinct from v_role then
    raise exception 'support message author fields do not match active user';
  end if;
  return new;
end;
$$;
revoke all on function public.enforce_violetta_support_author_role() from public,anon,authenticated;
