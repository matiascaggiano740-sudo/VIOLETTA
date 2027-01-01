create or replace function public.void_violetta_sale(p_merchant_id uuid,p_sale_id uuid,p_reason text,p_authorization_code text)
returns boolean language plpgsql security definer set search_path = '' as $$
declare u uuid:=(select auth.uid());h text;s public.merchant_sales;i jsonb;
begin
 if u is null or not private.has_merchant_role(p_merchant_id,array['owner','manager','employee']) then raise exception 'active member required';end if;
 if not public.violetta_has_permission(p_merchant_id,u,'can_request_sale_void') then raise exception 'void permission required';end if;
 if length(trim(coalesce(p_reason,''))) not between 1 and 240 then raise exception 'reason required';end if;
 select void_code_hash into h from public.merchant_security_settings where merchant_id=p_merchant_id;
 if h is null or p_authorization_code is null or extensions.crypt(p_authorization_code,h)<>h then raise exception 'invalid void code';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_merchant_id::text,0));
 select * into s from public.merchant_sales where id=p_sale_id and merchant_id=p_merchant_id for update;
 if not found or s.status='voided' then raise exception 'completed sale not found';end if;
 if s.shift_ref is not null and not exists(select 1 from public.merchant_cash_shifts where merchant_id=p_merchant_id and client_ref=s.shift_ref and status='open') then raise exception 'sale shift closed';end if;
 for i in select value from jsonb_array_elements(s.items) loop if i?'product_id' and i->>'product_id' is not null then update public.merchant_products set stock=stock+(i->>'quantity')::integer,updated_at=now() where id=(i->>'product_id')::uuid and merchant_id=p_merchant_id;end if;end loop;
 update public.merchant_sales set status='voided',voided_at=now(),voided_by=u,void_reason=trim(p_reason) where id=s.id;
 insert into public.merchant_sale_void_events(merchant_id,sale_id,actor_id,reason) values(p_merchant_id,s.id,u,trim(p_reason));
 if coalesce((select notify_sale_voids from public.merchant_security_settings where merchant_id=p_merchant_id),true) then
  insert into public.merchant_user_notifications(merchant_id,user_id,event_type,title,body,reference_id)
  select p_merchant_id,m.user_id,'sale_voided','Venta anulada',to_char(s.total,'FM999999999990D00')||' · '||trim(p_reason),s.id from public.merchant_memberships m where m.merchant_id=p_merchant_id and m.active and m.role in ('owner','manager') and m.user_id<>u;
 end if;return true;
end; $$;
revoke all on function public.void_violetta_sale(uuid,uuid,text,text) from public,anon;
grant execute on function public.void_violetta_sale(uuid,uuid,text,text) to authenticated;

create or replace function public.close_violetta_cash_shift(p_merchant_id uuid,p_shift_ref text,p_counted_cash numeric,p_note text,p_counted_methods jsonb)
returns uuid language plpgsql security definer set search_path = '' as $$
declare u uuid:=(select auth.uid());s public.merchant_cash_shifts;n integer;gross numeric;net numeric;cashnet numeric;cash_exp numeric;expected numeric;methods jsonb;expenses jsonb;voids jsonb;diffs jsonb;cid uuid;ts timestamptz:=now();report_email text;send_email boolean;
begin
 if u is null or not private.has_merchant_role(p_merchant_id,array['owner','manager']) then raise exception 'owner or manager required';end if;
 perform pg_advisory_xact_lock(hashtextextended(p_merchant_id::text,0));
 if p_counted_cash is null or p_counted_cash<0 or jsonb_typeof(coalesce(p_counted_methods,'{}'::jsonb))<>'object' then raise exception 'invalid cash count';end if;
 select * into s from public.merchant_cash_shifts where merchant_id=p_merchant_id and client_ref=trim(p_shift_ref) and status='open' for update;
 if not found then raise exception 'open shift required';end if;
 select count(*)::int,coalesce(sum(total) filter(where status='completed'),0),coalesce(sum(total) filter(where status='completed'),0)-coalesce(sum(total) filter(where status='voided'),0),coalesce(sum(total) filter(where payment_kind='cash' and status='completed'),0)-coalesce(sum(total) filter(where payment_kind='cash' and status='voided'),0)
 into n,gross,net,cashnet from public.merchant_sales where merchant_id=p_merchant_id and shift_ref=s.client_ref;
 select coalesce(sum(amount) filter(where payment_kind='cash'),0) into cash_exp from public.merchant_expenses where merchant_id=p_merchant_id and shift_ref=s.client_ref;expected:=s.opening_cash+cashnet-cash_exp;
 select coalesce(jsonb_object_agg(payment_method,jsonb_build_object('gross',g,'voided',v,'net',g-v)), '{}'::jsonb) into methods from (select payment_method,coalesce(sum(total) filter(where status='completed'),0)g,coalesce(sum(total) filter(where status='voided'),0)v from public.merchant_sales where merchant_id=p_merchant_id and shift_ref=s.client_ref group by payment_method)q;
 select coalesce(jsonb_agg(jsonb_build_object('amount',amount,'payment_method',payment_method,'payment_kind',payment_kind,'category',category,'description',description,'occurred_at',occurred_at) order by occurred_at),'[]'::jsonb) into expenses from public.merchant_expenses where merchant_id=p_merchant_id and shift_ref=s.client_ref;
 select coalesce(jsonb_agg(jsonb_build_object('sale_id',v.sale_id,'amount',ms.total,'payment_method',ms.payment_method,'reason',v.reason,'voided_at',v.created_at,'actor_id',v.actor_id) order by v.created_at),'[]'::jsonb) into voids from public.merchant_sale_void_events v join public.merchant_sales ms on ms.id=v.sale_id where v.merchant_id=p_merchant_id and ms.shift_ref=s.client_ref;
 select coalesce(jsonb_object_agg(k,jsonb_build_object('sales',coalesce(methods->k->>'net','0'),'expenses',coalesce((select sum(e.amount) from public.merchant_expenses e where e.merchant_id=p_merchant_id and e.shift_ref=s.client_ref and lower(e.payment_method)=lower(k)),0),'counted',case when p_counted_methods?k then p_counted_methods->>k else null end)),'{}'::jsonb) into diffs from (select k from jsonb_object_keys(methods)k union select k from jsonb_object_keys(coalesce(p_counted_methods,'{}'::jsonb))k)q(k);
 update public.merchant_cash_shifts set status='closed',closed_at=ts where id=s.id;
 insert into public.merchant_cash_closures(merchant_id,created_by,client_ref,closed_at,opening_cash,expected_cash,counted_cash,difference,sales_count,sales_total,summary,shift_ref)
 values(p_merchant_id,u,regexp_replace(s.client_ref,'[^0-9A-Za-z_-]','','g'),ts,s.opening_cash,expected,p_counted_cash,p_counted_cash-expected,n,net,jsonb_build_object('note',coalesce(p_note,''),'sales_gross',gross,'sales_net',net,'sales_by_method',methods,'method_reconciliation',diffs,'cash_expenses',cash_exp,'all_expenses',expenses,'voided_sales',voids,'calculated_by_server',true),s.client_ref)
 on conflict(merchant_id,shift_ref) where shift_ref is not null do nothing returning id into cid;
 if cid is null then select id into cid from public.merchant_cash_closures where merchant_id=p_merchant_id and shift_ref=s.client_ref;end if;
 select report_email,notify_close_email into report_email,send_email from public.merchant_security_settings where merchant_id=p_merchant_id;
 if send_email and report_email is not null then insert into public.merchant_mail_outbox(merchant_id,event_key,event_type,recipient,subject,body_text)
 values(p_merchant_id,'shift:'||s.client_ref,'shift_closed',report_email,'Cierre de turno '||s.shift_type,jsonb_pretty(jsonb_build_object('cierre',cid,'turno',s.shift_type,'ventas_brutas',gross,'ventas_netas',net,'por_medio',methods,'gastos',expenses,'anulaciones',voids,'efectivo_inicial',s.opening_cash,'efectivo_esperado',expected,'efectivo_contado',p_counted_cash,'diferencia',p_counted_cash-expected))) on conflict(merchant_id,event_key,recipient)do nothing;end if;
 return cid;
end; $$;
revoke all on function public.close_violetta_cash_shift(uuid,text,numeric,text,jsonb) from public,anon;
grant execute on function public.close_violetta_cash_shift(uuid,text,numeric,text,jsonb) to authenticated;
