create or replace function public.set_violetta_security_settings(p_merchant_id uuid,p_product_code text,p_void_code text,p_report_email text,p_notify_product_requests boolean,p_notify_product_archives boolean,p_notify_sale_voids boolean,p_notify_close_email boolean)
returns boolean language plpgsql security definer set search_path='' as $$
declare u uuid:=(select auth.uid());old_product text;old_void text;new_product text;new_void text;
begin
 if u is null or not private.has_merchant_role(p_merchant_id,array['owner'])then raise exception 'owner required';end if;
 if p_product_code is not null and length(p_product_code) not between 6 and 128 then raise exception 'invalid product code';end if;
 if p_void_code is not null and length(p_void_code) not between 6 and 128 then raise exception 'invalid void code';end if;
 select product_code_hash,void_code_hash into old_product,old_void from public.merchant_security_settings where merchant_id=p_merchant_id;
 if p_product_code is not null and p_void_code is not null and p_product_code=p_void_code then raise exception 'codes must differ';end if;
 if p_product_code is not null and old_void is not null and extensions.crypt(p_product_code,old_void)=old_void then raise exception 'product and void codes must differ';end if;
 if p_void_code is not null and old_product is not null and extensions.crypt(p_void_code,old_product)=old_product then raise exception 'product and void codes must differ';end if;
 new_product:=case when p_product_code is not null then extensions.crypt(p_product_code,extensions.gen_salt('bf',12)) else old_product end;
 new_void:=case when p_void_code is not null then extensions.crypt(p_void_code,extensions.gen_salt('bf',12)) else old_void end;
 if p_report_email is not null and length(trim(p_report_email))>0 and p_report_email !~* '^[A-Z0-9._%+-]+@[A-Z0-9.-]+[.][A-Z]{2,}$' then raise exception 'invalid report email';end if;
 insert into public.merchant_security_settings(merchant_id,product_code_hash,void_code_hash,report_email,notify_product_requests,notify_product_archives,notify_sale_voids,notify_close_email,updated_by,updated_at)
 values(p_merchant_id,new_product,new_void,nullif(trim(coalesce(p_report_email,'')),''),coalesce(p_notify_product_requests,true),coalesce(p_notify_product_archives,true),coalesce(p_notify_sale_voids,true),coalesce(p_notify_close_email,false),u,now())
 on conflict(merchant_id)do update set product_code_hash=excluded.product_code_hash,void_code_hash=excluded.void_code_hash,report_email=excluded.report_email,notify_product_requests=excluded.notify_product_requests,notify_product_archives=excluded.notify_product_archives,notify_sale_voids=excluded.notify_sale_voids,notify_close_email=excluded.notify_close_email,updated_by=u,updated_at=now();return true;
end;$$;
revoke all on function public.set_violetta_security_settings(uuid,text,text,text,boolean,boolean,boolean,boolean)from public,anon;grant execute on function public.set_violetta_security_settings(uuid,text,text,text,boolean,boolean,boolean,boolean)to authenticated;
