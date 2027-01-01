create or replace function public.get_open_violetta_cash_shift(p_merchant_id uuid)
returns table(shift_id uuid,shift_ref text,opening_cash numeric,opened_at timestamptz)
language plpgsql stable security definer set search_path = '' as $$
begin
 if not private.has_merchant_role(p_merchant_id,array['owner','manager','employee']) then raise exception 'active merchant member required'; end if;
 return query select s.id,s.client_ref,s.opening_cash,s.opened_at from public.merchant_cash_shifts s where s.merchant_id=p_merchant_id and s.status='open' order by s.opened_at desc limit 1;
end; $$;
revoke all on function public.get_open_violetta_cash_shift(uuid) from public,anon;
grant execute on function public.get_open_violetta_cash_shift(uuid) to authenticated;
