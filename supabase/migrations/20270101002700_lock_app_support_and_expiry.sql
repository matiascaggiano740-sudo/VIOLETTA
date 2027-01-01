-- Support conversations must only be created and messaged through the guarded RPCs.
revoke insert,update on public.violetta_support_conversations from authenticated;
revoke insert on public.violetta_support_messages from authenticated;

-- An expired send closes the conversation and commits that closure (no exception rollback).
create or replace function public.send_violetta_support_message(p_conversation_id uuid,p_body text)
returns uuid language plpgsql security definer set search_path = ''
as $$
declare u uuid:=(select auth.uid()); c public.violetta_support_conversations; msg uuid;
begin
 if u is null or length(trim(coalesce(p_body,''))) not between 1 and 4000 then raise exception 'invalid message'; end if;
 select * into c from public.violetta_support_conversations where id=p_conversation_id for update;
 if not found or (c.account_id<>u and not private.is_violetta_support_admin()) then raise exception 'not conversation participant'; end if;
 if c.status<>'open' then raise exception 'conversation closed'; end if;
 if c.last_activity_at<=now()-interval '24 hours' then
   update public.violetta_support_conversations set status='closed',closed_at=now(),close_reason='expired' where id=c.id;
   return null;
 end if;
 insert into public.violetta_support_messages(conversation_id,author_id,body) values(c.id,u,trim(p_body)) returning id into msg;
 update public.violetta_support_conversations set last_activity_at=now() where id=c.id;
 return msg;
end;
$$;
revoke all on function public.send_violetta_support_message(uuid,text) from public,anon;
grant execute on function public.send_violetta_support_message(uuid,text) to authenticated;

-- Periodic expiry; each closure remains in the account/admin inbox for history.
create or replace function private.expire_violetta_support_conversations_job()
returns integer language plpgsql security definer set search_path = ''
as $$ declare n integer;
begin
 update public.violetta_support_conversations set status='closed',closed_at=now(),close_reason='expired'
 where status='open' and last_activity_at<now()-interval '24 hours';
 get diagnostics n=row_count; return n;
end; $$;
revoke all on function private.expire_violetta_support_conversations_job() from public,anon,authenticated;
create extension if not exists pg_cron with schema pg_catalog;
select cron.unschedule('violetta-support-conversation-expiry') where exists(select 1 from cron.job where jobname='violetta-support-conversation-expiry');
select cron.schedule('violetta-support-conversation-expiry','*/5 * * * *','select private.expire_violetta_support_conversations_job()');
