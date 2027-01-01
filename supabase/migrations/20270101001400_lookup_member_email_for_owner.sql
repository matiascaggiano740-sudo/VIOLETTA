create or replace function public.violetta_email_exists_in_merchant(p_merchant_id uuid,p_email text)
returns boolean language sql security invoker set search_path = ''
as $$
  select exists(
    select 1 from public.merchant_memberships m join auth.users u on u.id=m.user_id
    where m.merchant_id=p_merchant_id and lower(u.email)=lower(trim(p_email))
  ) or exists(
    select 1 from public.merchant_invitations i where i.merchant_id=p_merchant_id and i.email=lower(trim(p_email)) and i.accepted_at is null
  );
$$;
revoke all on function public.violetta_email_exists_in_merchant(uuid,text) from public,anon;
grant execute on function public.violetta_email_exists_in_merchant(uuid,text) to authenticated;
