alter table public.violetta_support_conversations replica identity full;
alter table public.violetta_support_messages replica identity full;
do $$ begin
 if not exists(select 1 from pg_roles where rolname='supabase_realtime') then create role supabase_realtime nologin; end if;
 grant select on public.violetta_support_conversations,public.violetta_support_messages to supabase_realtime;
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='violetta_support_conversations') then alter publication supabase_realtime add table public.violetta_support_conversations; end if;
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='violetta_support_messages') then alter publication supabase_realtime add table public.violetta_support_messages; end if;
end $$;
