alter table public.merchant_support_messages add column if not exists author_role text;
update public.merchant_support_messages m set author_role=coalesce((select role from public.merchant_memberships s where s.merchant_id=m.merchant_id and s.user_id=m.author_id and s.active),'employee') where author_role is null;
alter table public.merchant_support_messages alter column author_role set default 'employee';
alter table public.merchant_support_messages alter column author_role set not null;
alter table public.merchant_support_messages add constraint merchant_support_messages_author_role_check check(author_role in ('owner','manager','employee'));
create or replace function public.enforce_violetta_support_author_role()
returns trigger language plpgsql security invoker set search_path = ''
as $$
declare v_role text;
begin
  if new.author_id is distinct from (select auth.uid()) or new.author_role is distinct from (
    select m.role from public.merchant_memberships m where m.merchant_id=new.merchant_id and m.user_id=(select auth.uid()) and m.active
  ) then raise exception 'support message author fields do not match active user'; end if;
  if new.author_role is null then raise exception 'active merchant membership required'; end if;
  return new;
end;
$$;
revoke all on function public.enforce_violetta_support_author_role() from public,anon,authenticated;
create trigger violetta_support_author_role before insert on public.merchant_support_messages for each row execute function public.enforce_violetta_support_author_role();
