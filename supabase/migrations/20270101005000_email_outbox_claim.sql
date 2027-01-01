create or replace function public.claim_violetta_mail_outbox(p_limit integer default 25)
returns setof public.merchant_mail_outbox language plpgsql security definer set search_path = '' as $$
begin
 if current_user<>'service_role' then raise exception 'service role required';end if;
 return query with batch as(select o.id from public.merchant_mail_outbox o where o.status='queued' order by o.created_at for update skip locked limit greatest(1,least(coalesce(p_limit,25),100))) update public.merchant_mail_outbox o set status='sent',sent_at=now() from batch b where o.id=b.id returning o.*;
end;$$;
revoke all on function public.claim_violetta_mail_outbox(integer) from public,anon;
grant execute on function public.claim_violetta_mail_outbox(integer) to service_role;
