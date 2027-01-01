-- Disposable PostgreSQL regression tests. No production data or credentials.
\set ON_ERROR_STOP on
CREATE ROLE anon;
CREATE ROLE authenticated;
CREATE ROLE service_role;
CREATE SCHEMA auth;
CREATE TABLE auth.users(id uuid PRIMARY KEY);
CREATE SCHEMA private;
CREATE SCHEMA extensions;
CREATE TABLE public.merchants(id uuid PRIMARY KEY DEFAULT gen_random_uuid(),name text NOT NULL,created_by uuid);
CREATE TABLE public.merchant_memberships(merchant_id uuid NOT NULL,user_id uuid NOT NULL,display_name text NOT NULL,role text NOT NULL,active boolean NOT NULL DEFAULT true,created_by uuid,PRIMARY KEY(merchant_id,user_id));
CREATE TABLE public.merchant_member_permissions(merchant_id uuid NOT NULL,user_id uuid NOT NULL,can_add_product boolean NOT NULL DEFAULT false,can_edit_product boolean NOT NULL DEFAULT false,can_edit_price boolean NOT NULL DEFAULT false,can_archive_product boolean NOT NULL DEFAULT false,can_record_expense boolean NOT NULL DEFAULT false,can_request_sale_void boolean NOT NULL DEFAULT true,updated_by uuid,updated_at timestamptz,PRIMARY KEY(merchant_id,user_id));
CREATE TABLE public.merchant_products(id uuid PRIMARY KEY DEFAULT gen_random_uuid(),merchant_id uuid NOT NULL,name text NOT NULL,price numeric NOT NULL,code text,stock integer NOT NULL,minimum_stock integer NOT NULL DEFAULT 0,created_by uuid,is_active boolean NOT NULL DEFAULT true,archived_at timestamptz,archived_by uuid,updated_at timestamptz NOT NULL DEFAULT now());
CREATE TABLE public.merchant_product_events(id bigserial PRIMARY KEY,merchant_id uuid,product_id uuid,actor_id uuid,event_type text,reason text);
CREATE TABLE public.merchant_security_settings(merchant_id uuid PRIMARY KEY,product_code_hash text,void_code_hash text,notify_product_requests boolean DEFAULT true,notify_product_archives boolean DEFAULT true,notify_sale_voids boolean DEFAULT true,notify_close_email boolean DEFAULT false);
CREATE TABLE public.merchant_notification_recipients(merchant_id uuid,user_id uuid,receive_product_requests boolean DEFAULT true,receive_product_archives boolean DEFAULT true,receive_sale_voids boolean DEFAULT true,receive_shift_closures boolean DEFAULT true,PRIMARY KEY(merchant_id,user_id));
CREATE TABLE public.merchant_user_notifications(id bigserial PRIMARY KEY,merchant_id uuid,user_id uuid,event_type text,title text,body text,reference_id uuid);
CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$ SELECT nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;
CREATE FUNCTION private.has_merchant_role(p_merchant_id uuid,p_roles text[]) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path='' AS $$ SELECT EXISTS(SELECT 1 FROM public.merchant_memberships m WHERE m.merchant_id=p_merchant_id AND m.user_id=(SELECT auth.uid()) AND m.active AND m.role=ANY(p_roles)) $$;
CREATE FUNCTION extensions.crypt(text,text) RETURNS text LANGUAGE sql IMMUTABLE AS $$ SELECT $1 $$;
CREATE FUNCTION extensions.gen_salt(text,integer) RETURNS text LANGUAGE sql IMMUTABLE AS $$ SELECT 'salt' $$;
GRANT USAGE ON SCHEMA auth,private,extensions TO authenticated,service_role;
GRANT EXECUTE ON FUNCTION auth.uid(),private.has_merchant_role(uuid,text[]),extensions.crypt(text,text),extensions.gen_salt(text,integer) TO authenticated,service_role;
GRANT SELECT ON public.merchant_member_permissions,public.merchant_memberships TO authenticated,service_role;
GRANT SELECT,UPDATE ON public.merchant_products TO authenticated,service_role;
GRANT INSERT ON public.merchant_product_events,public.merchant_user_notifications TO authenticated,service_role;
GRANT SELECT ON public.merchant_security_settings,public.merchant_notification_recipients TO authenticated,service_role;
GRANT USAGE,SELECT ON ALL SEQUENCES IN SCHEMA public TO authenticated,service_role;
\ir ../../supabase/migrations/20270101005400_product_permission_enforcement.sql
\ir ../../supabase/migrations/20270101008300_require_active_member_for_permission_helper.sql
INSERT INTO auth.users(id) VALUES
 ('20000000-0000-0000-0000-000000000001'),('20000000-0000-0000-0000-000000000002'),
 ('20000000-0000-0000-0000-000000000003'),('20000000-0000-0000-0000-000000000004');
\ir ../../supabase/migrations/20270101008400_optional_manager_only_product_cost.sql
\ir ../../supabase/migrations/20270101008500_scope_product_costs_to_same_merchant.sql
GRANT ALL ON public.merchant_product_costs TO service_role;
INSERT INTO public.merchants(id,name,created_by) VALUES('10000000-0000-0000-0000-000000000001','Test merchant','20000000-0000-0000-0000-000000000001');
INSERT INTO public.merchant_memberships(merchant_id,user_id,display_name,role,active,created_by) VALUES
 ('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','Owner','owner',true,'20000000-0000-0000-0000-000000000001'),
 ('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000002','Manager','manager',true,'20000000-0000-0000-0000-000000000001'),
 ('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000003','Employee','employee',true,'20000000-0000-0000-0000-000000000001'),
 ('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000004','Inactive','employee',false,'20000000-0000-0000-0000-000000000001');
INSERT INTO public.merchant_member_permissions(merchant_id,user_id,can_edit_product,can_edit_price) VALUES
 ('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000003',true,false),
 ('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000004',true,true);
INSERT INTO public.merchant_products(id,merchant_id,name,price,code,stock,created_by) VALUES('30000000-0000-0000-0000-000000000001','10000000-0000-0000-0000-000000000001','Test product',100,'TST',5,'20000000-0000-0000-0000-000000000001');
SET ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','20000000-0000-0000-0000-000000000003',false);
DO $$ BEGIN
 IF public.violetta_has_permission('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000003','can_edit_product') IS DISTINCT FROM true THEN RAISE EXCEPTION 'employee edit permission failed'; END IF;
 IF public.violetta_has_permission('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000003','can_edit_price') IS DISTINCT FROM false THEN RAISE EXCEPTION 'unexpected price permission'; END IF;
 IF public.violetta_has_permission('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','can_edit_price') IS DISTINCT FROM false THEN RAISE EXCEPTION 'permission helper leaked another user'; END IF;
 IF public.violetta_has_permission('10000000-0000-0000-0000-000000000099','20000000-0000-0000-0000-000000000003','can_edit_product') IS DISTINCT FROM false THEN RAISE EXCEPTION 'non-member permission leaked'; END IF;
END $$;
SELECT public.update_violetta_product_with_cost('10000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001','Test product',NULL,'TST',1,NULL);
DO $$ BEGIN
 IF (SELECT price FROM public.merchant_products WHERE id='30000000-0000-0000-0000-000000000001')<>100 THEN RAISE EXCEPTION 'price changed without permission'; END IF;
 IF (SELECT stock FROM public.merchant_products WHERE id='30000000-0000-0000-0000-000000000001')<>6 THEN RAISE EXCEPTION 'stock edit failed'; END IF;
 BEGIN PERFORM public.update_violetta_product_with_cost('10000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001','Test product',999,'TST',0,NULL); RAISE EXCEPTION 'employee changed price without permission';
 EXCEPTION WHEN OTHERS THEN IF SQLERRM='employee changed price without permission' THEN RAISE; END IF; END;
 BEGIN PERFORM public.update_violetta_product_with_cost('10000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001','Test product',NULL,'TST',0,22); RAISE EXCEPTION 'employee changed restricted cost';
 EXCEPTION WHEN OTHERS THEN IF SQLERRM='employee changed restricted cost' THEN RAISE; END IF; END;
END $$;
SELECT set_config('request.jwt.claim.sub','20000000-0000-0000-0000-000000000004',false);
DO $$ BEGIN IF public.violetta_has_permission('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000004','can_edit_product') IS DISTINCT FROM false THEN RAISE EXCEPTION 'inactive permission retained'; END IF; END $$;
SELECT set_config('request.jwt.claim.sub','20000000-0000-0000-0000-000000000002',false);
SELECT public.update_violetta_product_with_cost('10000000-0000-0000-0000-000000000001','30000000-0000-0000-0000-000000000001','Test product',110,'TST',0,45);
DO $$ BEGIN
 IF (SELECT cost FROM public.merchant_product_costs WHERE product_id='30000000-0000-0000-0000-000000000001')<>45 THEN RAISE EXCEPTION 'manager cost update failed'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.merchant_product_costs WHERE product_id='30000000-0000-0000-0000-000000000001' AND updated_by='20000000-0000-0000-0000-000000000002') THEN RAISE EXCEPTION 'cost actor audit missing'; END IF;
END $$;
SELECT public.request_violetta_product_with_cost('10000000-0000-0000-0000-000000000001','Cost optional',50,2,NULL,NULL,20);
SELECT public.request_violetta_product_with_cost('10000000-0000-0000-0000-000000000001','No cost',30,1,NULL,NULL,NULL);
DO $$ BEGIN
 IF (SELECT count(*) FROM public.merchant_product_costs)<>2 THEN RAISE EXCEPTION 'product creation optional cost behavior failed'; END IF;
 IF NOT EXISTS(SELECT 1 FROM public.merchant_product_costs c JOIN public.merchant_products p ON p.id=c.product_id WHERE p.name='Cost optional' AND c.cost=20 AND c.updated_by='20000000-0000-0000-0000-000000000002') THEN RAISE EXCEPTION 'new product cost missing or unaudited'; END IF;
 IF EXISTS(SELECT 1 FROM public.merchant_product_costs c JOIN public.merchant_products p ON p.id=c.product_id WHERE p.name='No cost') THEN RAISE EXCEPTION 'optional blank cost was persisted'; END IF;
 BEGIN PERFORM public.request_violetta_product_with_cost('10000000-0000-0000-0000-000000000001','Negative',40,1,NULL,NULL,-1); RAISE EXCEPTION 'negative cost accepted';
 EXCEPTION WHEN OTHERS THEN IF SQLERRM='negative cost accepted' THEN RAISE; END IF; END;
END $$;
SELECT set_config('request.jwt.claim.sub','20000000-0000-0000-0000-000000000003',false);
DO $$ BEGIN
 IF (SELECT count(*) FROM public.merchant_product_costs)<>0 THEN RAISE EXCEPTION 'employee can read manager-only costs'; END IF;
 BEGIN PERFORM public.request_violetta_product_with_cost('10000000-0000-0000-0000-000000000001','Forbidden cost',40,1,NULL,NULL,10); RAISE EXCEPTION 'employee created restricted cost';
 EXCEPTION WHEN OTHERS THEN IF SQLERRM='employee created restricted cost' THEN RAISE; END IF; END;
END $$;
RESET ROLE;
SELECT 'permission and optional product cost RPC tests passed' AS result;
