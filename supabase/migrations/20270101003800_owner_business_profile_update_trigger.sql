create or replace function public.update_violetta_business_profile(p_name text,p_display_name text,p_logo_url text default null)
returns boolean language plpgsql security definer set search_path = ''
as $$ declare u uuid:=(select auth.uid()); g uuid;
begin
 if u is null or not exists(select 1 from public.merchant_memberships where user_id=u and role='owner' and active) then raise exception 'owner required'; end if;
 if length(trim(coalesce(p_name,''))) not between 1 and 120 or length(trim(coalesce(p_display_name,''))) not between 1 and 120 then raise exception 'business name and owner display required'; end if;
 select id into g from public.merchant_groups where owner_id=u;
 if g is null then
   insert into public.merchant_groups(owner_id,name,owner_display_name,logo_url) values(u,trim(p_name),trim(p_display_name),p_logo_url) returning id into g;
   update public.merchants set merchant_group_id=g where created_by=u;
 else update public.merchant_groups set name=trim(p_name),owner_display_name=trim(p_display_name),logo_url=p_logo_url where id=g; end if;
 update public.merchants m set name=trim(p_name) where m.merchant_group_id=g and m.created_by=u and (m.name='VIOLETTA' or m.name='Mi negocio');
 return true;
end; $$;
revoke all on function public.update_violetta_business_profile(text,text,text) from public,anon;
grant execute on function public.update_violetta_business_profile(text,text,text) to authenticated;
