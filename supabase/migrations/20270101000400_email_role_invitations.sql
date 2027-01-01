create table public.merchant_invitations (
  id uuid primary key default gen_random_uuid(),
  merchant_id uuid not null references public.merchants(id) on delete cascade,
  email text not null check (email = lower(trim(email)) and position('@' in email) > 1),
  role text not null check (role in ('manager','employee')),
  created_by uuid not null references auth.users(id) on delete restrict,
  expires_at timestamptz not null default (now() + interval '14 days'),
  accepted_at timestamptz,
  created_at timestamptz not null default now(),
  unique (merchant_id, email)
);
create index merchant_invitations_email_idx on public.merchant_invitations(email, expires_at) where accepted_at is null;
grant select, insert, update, delete on public.merchant_invitations to authenticated;
alter table public.merchant_invitations enable row level security;
create policy invitations_read_owner_manager on public.merchant_invitations
for select to authenticated
using (private.has_merchant_role(merchant_id, array['owner','manager']));
create policy invitations_insert_owner on public.merchant_invitations
for insert to authenticated
with check (created_by = (select auth.uid()) and private.has_merchant_role(merchant_id, array['owner']));
create policy invitations_update_owner on public.merchant_invitations
for update to authenticated
using (private.has_merchant_role(merchant_id, array['owner']))
with check (private.has_merchant_role(merchant_id, array['owner']));
create policy invitations_delete_owner on public.merchant_invitations
for delete to authenticated
using (private.has_merchant_role(merchant_id, array['owner']));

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
  if v_user_id is null or v_email = '' then
    return 0;
  end if;
  select u.email_confirmed_at is not null into v_verified from auth.users u where u.id = v_user_id and lower(u.email) = v_email;
  if not coalesce(v_verified,false) then
    raise exception 'email must be confirmed before accepting an invitation';
  end if;
  with accepted as (
    insert into public.merchant_memberships(merchant_id,user_id,display_name,role,created_by)
    select i.merchant_id, v_user_id, split_part(v_email,'@',1), i.role, i.created_by
    from public.merchant_invitations i
    where i.email = v_email and i.accepted_at is null and i.expires_at > now()
    on conflict (merchant_id,user_id) do nothing
    returning merchant_id
  ), marked as (
    update public.merchant_invitations i set accepted_at = now()
    where i.email = v_email and i.accepted_at is null and i.expires_at > now()
    returning i.id
  ) select count(*) into v_count from marked;
  return v_count;
end;
$$;
revoke all on function private.accept_current_user_invitations() from public, anon;
grant execute on function private.accept_current_user_invitations() to authenticated;

create or replace function private.attach_invitation_after_signup()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.merchant_memberships(merchant_id,user_id,display_name,role,created_by)
  select i.merchant_id, new.id, split_part(lower(new.email),'@',1), i.role, i.created_by
  from public.merchant_invitations i
  where i.email = lower(new.email) and i.accepted_at is null and i.expires_at > now()
  on conflict (merchant_id,user_id) do nothing;
  update public.merchant_invitations set accepted_at = now()
  where email = lower(new.email) and accepted_at is null and expires_at > now();
  return new;
end;
$$;
revoke all on function private.attach_invitation_after_signup() from public, anon, authenticated;
create trigger violetta_accept_invite_after_signup
  after insert on auth.users
  for each row execute function private.attach_invitation_after_signup();

create or replace function public.accept_violetta_invitations()
returns integer
language sql
security invoker
set search_path = ''
as $$ select private.accept_current_user_invitations(); $$;
revoke all on function public.accept_violetta_invitations() from public, anon;
grant execute on function public.accept_violetta_invitations() to authenticated;
