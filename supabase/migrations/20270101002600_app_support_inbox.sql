create or replace function private.is_violetta_support_admin()
returns boolean language sql stable security definer set search_path = ''
as $$ select exists(select 1 from auth.users u where u.id=(select auth.uid()) and lower(u.email)='matiascaggiano740@gmail.com' and u.email_confirmed_at is not null) $$;
revoke all on function private.is_violetta_support_admin() from public,anon;
grant execute on function private.is_violetta_support_admin() to authenticated;

create table public.violetta_support_conversations (
 id uuid primary key default gen_random_uuid(),
 merchant_id uuid references public.merchants(id) on delete set null,
 account_id uuid not null references auth.users(id) on delete cascade,
 created_by uuid not null references auth.users(id) on delete restrict,
 status text not null default 'open' check(status in ('open','closed')),
 created_at timestamptz not null default now(),
 last_activity_at timestamptz not null default now(),
 closed_at timestamptz,
 close_reason text check(close_reason in ('user','support','expired')),
 check((status='open' and closed_at is null and close_reason is null) or (status='closed' and closed_at is not null and close_reason is not null))
);
create index violetta_support_conversations_merchant_idx on public.violetta_support_conversations(merchant_id,last_activity_at desc);
create index violetta_support_conversations_account_idx on public.violetta_support_conversations(account_id,last_activity_at desc);
alter table public.violetta_support_conversations replica identity full;
create table public.violetta_support_messages (
 id uuid primary key default gen_random_uuid(),
 conversation_id uuid not null references public.violetta_support_conversations(id) on delete cascade,
 author_id uuid not null references auth.users(id) on delete restrict,
 body text not null check(length(trim(body)) between 1 and 4000),
 created_at timestamptz not null default now()
);
create index violetta_support_messages_conversation_idx on public.violetta_support_messages(conversation_id,created_at);
alter table public.violetta_support_messages replica identity full;
grant select,insert,update on public.violetta_support_conversations to authenticated;
grant select,insert on public.violetta_support_messages to authenticated;
alter table public.violetta_support_conversations enable row level security;
alter table public.violetta_support_messages enable row level security;
create policy app_support_conversation_read on public.violetta_support_conversations for select to authenticated using(account_id=(select auth.uid()) or private.is_violetta_support_admin());
create policy app_support_conversation_create on public.violetta_support_conversations for insert to authenticated with check(created_by=(select auth.uid()) and account_id=(select auth.uid()) and status='open');
revoke update on public.violetta_support_conversations from authenticated; -- closes only through the validated RPC
create policy app_support_conversation_admin_close on public.violetta_support_conversations for update to authenticated using(private.is_violetta_support_admin()) with check(private.is_violetta_support_admin());
create policy app_support_message_read on public.violetta_support_messages for select to authenticated using(exists(select 1 from public.violetta_support_conversations c where c.id=conversation_id and (c.account_id=(select auth.uid()) or private.is_violetta_support_admin())));
create policy app_support_message_insert on public.violetta_support_messages for insert to authenticated with check(author_id=(select auth.uid()) and exists(select 1 from public.violetta_support_conversations c where c.id=conversation_id and c.status='open' and c.last_activity_at>=now()-interval '24 hours' and (c.account_id=(select auth.uid()) or private.is_violetta_support_admin())));

create or replace function public.start_violetta_support_conversation()
returns uuid language plpgsql security definer set search_path = ''
as $$
declare u uuid:=(select auth.uid()); m uuid; c uuid;
begin
 if u is null then raise exception 'authentication required'; end if;
 select merchant_id into m from public.merchant_memberships where user_id=u and active limit 1;
 insert into public.violetta_support_conversations(merchant_id,account_id,created_by) values(m,u,u) returning id into c;
 return c;
end;
$$;
revoke all on function public.start_violetta_support_conversation() from public,anon;
grant execute on function public.start_violetta_support_conversation() to authenticated;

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

create or replace function public.close_violetta_support_conversation(p_conversation_id uuid)
returns boolean language plpgsql security definer set search_path = ''
as $$
declare u uuid:=(select auth.uid()); c public.violetta_support_conversations;
begin
 select * into c from public.violetta_support_conversations where id=p_conversation_id for update;
 if not found or (c.account_id<>u and not private.is_violetta_support_admin()) then raise exception 'not conversation participant'; end if;
 if c.status='closed' then return false; end if;
 update public.violetta_support_conversations set status='closed',closed_at=now(),close_reason=case when private.is_violetta_support_admin() then 'support' else 'user' end where id=c.id;
 return true;
end;
$$;
revoke all on function public.close_violetta_support_conversation(uuid) from public,anon;
grant execute on function public.close_violetta_support_conversation(uuid) to authenticated;

create or replace function public.expire_violetta_support_conversations()
returns integer language plpgsql security definer set search_path = ''
as $$ declare n integer;
begin
 if not private.is_violetta_support_admin() then raise exception 'support admin required'; end if;
 update public.violetta_support_conversations set status='closed',closed_at=now(),close_reason='expired' where status='open' and last_activity_at<=now()-interval '24 hours';
 get diagnostics n=row_count; return n;
end; $$;
revoke all on function public.expire_violetta_support_conversations() from public,anon;
grant execute on function public.expire_violetta_support_conversations() to authenticated;

create or replace function public.list_violetta_support_inbox()
returns table(conversation_id uuid,merchant_id uuid,merchant_name text,account_id uuid,account_email text,status text,last_activity_at timestamptz,created_at timestamptz)
language plpgsql stable security definer set search_path = ''
as $$
begin
 if not private.is_violetta_support_admin() then raise exception 'support admin required'; end if;
 return query select c.id,c.merchant_id,case when c.merchant_id is null then coalesce(u.email,'Cuenta '||left(c.account_id::text,8)) else coalesce(m.name,'Comercio') end,c.account_id,
  coalesce(u.email,'Cuenta '||left(c.account_id::text,8)),c.status,c.last_activity_at,c.created_at
 from public.violetta_support_conversations c left join public.merchants m on m.id=c.merchant_id
 left join auth.users u on u.id=c.account_id order by c.last_activity_at desc;
end;
$$;
revoke all on function public.list_violetta_support_inbox() from public,anon;
grant execute on function public.list_violetta_support_inbox() to authenticated;
