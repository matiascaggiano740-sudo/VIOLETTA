drop function if exists public.list_violetta_owner_branches();
create function public.list_violetta_owner_branches()
returns table(merchant_id uuid,merchant_name text,sales_count bigint,sales_total numeric,sales_total_30d numeric,last_sale_at timestamptz,last_closure_at timestamptz,last_closure_total numeric)
language plpgsql security definer set search_path = ''
as $$
begin
 if not exists(select 1 from public.merchant_memberships where user_id=(select auth.uid()) and role='owner' and active) then raise exception 'owner required'; end if;
 return query
 select m.id,m.name,coalesce(s.n,0),coalesce(s.t,0),coalesce(s.month_total,0),s.latest,c.closed_at,c.sales_total
 from public.merchants m
 join public.merchant_memberships mm on mm.merchant_id=m.id and mm.user_id=(select auth.uid()) and mm.role='owner' and mm.active
 left join lateral(
   select count(*)::bigint n,coalesce(sum(ms.total),0)::numeric t,
          coalesce(sum(ms.total) filter(where ms.sold_at>=now()-interval '30 days'),0)::numeric month_total,
          max(ms.sold_at) latest
   from public.merchant_sales ms where ms.merchant_id=m.id
 ) s on true
 left join lateral(
   select cc.closed_at,cc.sales_total from public.merchant_cash_closures cc
   where cc.merchant_id=m.id order by cc.closed_at desc limit 1
 ) c on true
 order by m.created_at,m.name;
end; $$;
revoke all on function public.list_violetta_owner_branches() from public,anon;
grant execute on function public.list_violetta_owner_branches() to authenticated;
