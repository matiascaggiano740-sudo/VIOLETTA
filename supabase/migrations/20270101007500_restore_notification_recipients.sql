create table if not exists public.merchant_notification_recipients(
 merchant_id uuid not null references public.merchants(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 receive_product_requests boolean not null default true,
 receive_product_archives boolean not null default true,
 receive_sale_voids boolean not null default true,
 receive_shift_closures boolean not null default true,
 updated_by uuid references auth.users(id) on delete restrict,
 updated_at timestamptz not null default now(),
 primary key(merchant_id,user_id)
);
alter table public.merchant_notification_recipients enable row level security;
revoke all on table public.merchant_notification_recipients from anon,authenticated;
grant select on table public.merchant_notification_recipients to authenticated;
grant all on table public.merchant_notification_recipients to service_role;
drop policy if exists merchant_notification_recipients_owner_read on public.merchant_notification_recipients;
create policy merchant_notification_recipients_owner_read on public.merchant_notification_recipients for select to authenticated using(private.has_merchant_role(merchant_id,array['owner']));
create or replace function public.get_violetta_notification_recipients(p_merchant_id uuid)
returns table(user_id uuid,receive_product_requests boolean,receive_product_archives boolean,receive_sale_voids boolean,receive_shift_closures boolean)
language plpgsql stable security definer set search_path='' as $$
begin
 if not private.has_merchant_role(p_merchant_id,array['owner'])then raise exception 'owner required';end if;
 return query select m.user_id,coalesce(n.receive_product_requests,true),coalesce(n.receive_product_archives,true),coalesce(n.receive_sale_voids,true),coalesce(n.receive_shift_closures,true) from public.merchant_memberships m left join public.merchant_notification_recipients n on n.merchant_id=m.merchant_id and n.user_id=m.user_id where m.merchant_id=p_merchant_id and m.active and m.role in('owner','manager');
end;$$;
revoke all on function public.get_violetta_notification_recipients(uuid) from public,anon;
grant execute on function public.get_violetta_notification_recipients(uuid) to authenticated;
create or replace function public.set_violetta_notification_recipient(p_merchant_id uuid,p_user_id uuid,p_product_requests boolean,p_product_archives boolean,p_sale_voids boolean,p_shift_closures boolean)
returns boolean language plpgsql security definer set search_path='' as $$
declare u uuid:=(select auth.uid());
begin
 if u is null or not private.has_merchant_role(p_merchant_id,array['owner'])then raise exception 'owner required';end if;
 if not exists(select 1 from public.merchant_memberships where merchant_id=p_merchant_id and user_id=p_user_id and active and role in('owner','manager'))then raise exception 'active manager required';end if;
 insert into public.merchant_notification_recipients(merchant_id,user_id,receive_product_requests,receive_product_archives,receive_sale_voids,receive_shift_closures,updated_by,updated_at) values(p_merchant_id,p_user_id,coalesce(p_product_requests,true),coalesce(p_product_archives,true),coalesce(p_sale_voids,true),coalesce(p_shift_closures,true),u,now()) on conflict(merchant_id,user_id) do update set receive_product_requests=excluded.receive_product_requests,receive_product_archives=excluded.receive_product_archives,receive_sale_voids=excluded.receive_sale_voids,receive_shift_closures=excluded.receive_shift_closures,updated_by=u,updated_at=now();
 return true;
end;$$;
revoke all on function public.set_violetta_notification_recipient(uuid,uuid,boolean,boolean,boolean,boolean) from public,anon;
grant execute on function public.set_violetta_notification_recipient(uuid,uuid,boolean,boolean,boolean,boolean) to authenticated;
