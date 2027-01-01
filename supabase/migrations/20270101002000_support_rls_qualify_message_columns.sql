drop policy support_messages_thread_select on public.merchant_support_messages;
drop policy support_messages_thread_insert on public.merchant_support_messages;
drop policy support_messages_staff_reply on public.merchant_support_messages;
create policy support_messages_thread_select on public.merchant_support_messages for select to authenticated
using(exists(select 1 from public.merchant_support_threads t where t.id=merchant_support_messages.thread_id and t.merchant_id=merchant_support_messages.merchant_id and (t.created_by=(select auth.uid()) or private.has_merchant_role(t.merchant_id,array['owner','manager']))));
create policy support_messages_thread_insert on public.merchant_support_messages for insert to authenticated
with check(author_id=(select auth.uid()) and exists(select 1 from public.merchant_support_threads t where t.id=merchant_support_messages.thread_id and t.merchant_id=merchant_support_messages.merchant_id and t.status='open' and t.created_by=(select auth.uid()) and private.has_merchant_role(t.merchant_id,array['owner','manager','employee'])));
create policy support_messages_staff_reply on public.merchant_support_messages for insert to authenticated
with check(author_id=(select auth.uid()) and exists(select 1 from public.merchant_support_threads t where t.id=merchant_support_messages.thread_id and t.merchant_id=merchant_support_messages.merchant_id and t.status='open' and private.has_merchant_role(t.merchant_id,array['owner','manager'])));
