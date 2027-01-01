create or replace function public.close_violetta_support_thread(p_thread_id uuid)
returns boolean language plpgsql security invoker set search_path = ''
as $$
declare v_merchant uuid;
begin
  select merchant_id into v_merchant from public.merchant_support_threads where id=p_thread_id;
  if v_merchant is null or not private.has_merchant_role(v_merchant,array['owner','manager']) then raise exception 'owner or manager required'; end if;
  update public.merchant_support_threads set status='closed',updated_at=now() where id=p_thread_id;
  return found;
end;
$$;
revoke all on function public.close_violetta_support_thread(uuid) from public,anon;
grant execute on function public.close_violetta_support_thread(uuid) to authenticated;
