-- Enforce tenant/product pairing in the database, not only in the RPC.
create unique index if not exists merchant_products_merchant_id_id_cost_fk
 on public.merchant_products(merchant_id,id);
alter table public.merchant_product_costs
 add constraint merchant_product_costs_merchant_product_fkey
 foreign key(merchant_id,product_id)
 references public.merchant_products(merchant_id,id) on delete cascade;
alter table public.merchant_product_costs
 add constraint merchant_product_costs_updated_by_fkey
 foreign key(updated_by) references auth.users(id) on delete restrict;
notify pgrst,'reload schema';
