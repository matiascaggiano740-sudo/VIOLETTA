do $$
declare r text;
begin
 foreach r in array array['merchant_mail_outbox','merchant_security_settings','merchant_notification_recipients','merchant_member_permissions','merchant_user_notifications'] loop
  if to_regclass('public.'||r) is not null then
   execute format('revoke all on table public.%I from anon, authenticated',r);
   execute format('grant all on table public.%I to service_role',r);
  end if;
 end loop;
end $$;
grant select on table public.merchant_member_permissions, public.merchant_user_notifications to authenticated;
