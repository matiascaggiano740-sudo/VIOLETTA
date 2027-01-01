alter table public.merchant_mail_outbox drop constraint if exists merchant_mail_outbox_status_check;
alter table public.merchant_mail_outbox add constraint merchant_mail_outbox_status_check check(status in ('queued','sending','sent','failed'));
create or replace function public.claim_violetta_mail_outbox(p_limit integer default 25)
returns setof public.merchant_mail_outbox language plpgsql security definer set search_path='' as $$
declare r public.merchant_mail_outbox;
begin
 if coalesce(current_setting('request.jwt.claim.role',true),'')<>'service_role' then raise exception 'service role required';end if;
 for r in select o.* from public.merchant_mail_outbox o where o.status='queued' or (o.status='sending' and o.created_at<now()-interval '10 minutes') order by o.created_at for update skip locked limit greatest(1,least(coalesce(p_limit,25),100)) loop
  update public.merchant_mail_outbox set status='sending',error_text=null where id=r.id returning * into r;return next r;
 end loop;return;
end;$$;
revoke all on function public.claim_violetta_mail_outbox(integer)from public,anon,authenticated;grant execute on function public.claim_violetta_mail_outbox(integer)to service_role;
