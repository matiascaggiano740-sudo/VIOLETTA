create or replace function public.list_violetta_support_inbox()
returns table(conversation_id uuid,merchant_id uuid,merchant_name text,account_id uuid,account_email text,status text,last_activity_at timestamptz,created_at timestamptz)
language plpgsql stable security definer set search_path = ''
as $$
begin
 if not private.is_violetta_support_admin() then raise exception 'support admin required'; end if;
 return query
 select c.id,c.merchant_id,
        (case when c.merchant_id is null then coalesce(u.email::text,'Cuenta '||left(c.account_id::text,8)) else coalesce(m.name::text,'Comercio') end)::text,
        c.account_id,coalesce(u.email::text,'Cuenta '||left(c.account_id::text,8))::text,
        c.status,c.last_activity_at,c.created_at
 from public.violetta_support_conversations c
 left join public.merchants m on m.id=c.merchant_id
 left join auth.users u on u.id=c.account_id
 order by c.last_activity_at desc;
end;
$$;
revoke all on function public.list_violetta_support_inbox() from public,anon;
grant execute on function public.list_violetta_support_inbox() to authenticated;
