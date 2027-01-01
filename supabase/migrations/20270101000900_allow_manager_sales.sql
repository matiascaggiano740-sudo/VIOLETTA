drop policy sales_insert_employees_only on public.merchant_sales;
create policy sales_insert_employee_or_manager on public.merchant_sales
for insert to authenticated
with check (
  created_by = (select auth.uid())
  and private.has_merchant_role(merchant_id, array['employee','manager'])
);
