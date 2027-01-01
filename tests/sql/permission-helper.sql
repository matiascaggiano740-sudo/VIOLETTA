-- Runs only against a disposable PostgreSQL service in GitHub Actions.
-- It applies the real migration, then checks isolation and active membership.
\set ON_ERROR_STOP on

CREATE ROLE anon;
CREATE ROLE authenticated;
CREATE ROLE service_role;
CREATE SCHEMA auth;
CREATE SCHEMA private;
CREATE TABLE public.merchant_memberships (
 merchant_id uuid NOT NULL,
 user_id uuid NOT NULL,
 role text NOT NULL,
 active boolean NOT NULL DEFAULT true,
 PRIMARY KEY (merchant_id,user_id)
);
CREATE TABLE public.merchant_member_permissions (
 merchant_id uuid NOT NULL,
 user_id uuid NOT NULL,
 can_add_product boolean NOT NULL DEFAULT false,
 can_edit_product boolean NOT NULL DEFAULT false,
 can_edit_price boolean NOT NULL DEFAULT false,
 can_archive_product boolean NOT NULL DEFAULT false,
 can_record_expense boolean NOT NULL DEFAULT false,
 can_request_sale_void boolean NOT NULL DEFAULT true,
 PRIMARY KEY (merchant_id,user_id)
);
CREATE FUNCTION auth.uid() RETURNS uuid
LANGUAGE sql STABLE
AS $$ SELECT nullif(current_setting('request.jwt.claim.sub',true),'')::uuid $$;
CREATE FUNCTION private.has_merchant_role(p_merchant_id uuid,p_roles text[])
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path=''
AS $$ SELECT EXISTS (
 SELECT 1 FROM public.merchant_memberships m
 WHERE m.merchant_id=p_merchant_id AND m.user_id=(SELECT auth.uid())
 AND m.active AND m.role=ANY(p_roles)
) $$;
GRANT USAGE ON SCHEMA auth,private TO authenticated,service_role;
GRANT EXECUTE ON FUNCTION auth.uid() TO authenticated,service_role;
GRANT EXECUTE ON FUNCTION private.has_merchant_role(uuid,text[]) TO authenticated,service_role;

\ir ../../supabase/migrations/20270101008300_require_active_member_for_permission_helper.sql

INSERT INTO public.merchant_memberships(merchant_id,user_id,role,active) VALUES
 ('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','owner',true),
 ('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000002','manager',true),
 ('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000003','employee',true),
 ('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000004','employee',false);
INSERT INTO public.merchant_member_permissions(merchant_id,user_id,can_edit_product,can_edit_price)
VALUES
 ('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000003',true,true),
 ('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000004',true,true);

SET ROLE authenticated;
SELECT set_config('request.jwt.claim.sub','20000000-0000-0000-0000-000000000003',false);
DO $$ BEGIN
 IF public.violetta_has_permission('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000003','can_edit_price') IS DISTINCT FROM true THEN RAISE EXCEPTION 'active employee lost granted price permission'; END IF;
 IF public.violetta_has_permission('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000003','can_archive_product') IS DISTINCT FROM false THEN RAISE EXCEPTION 'unset employee permission was not denied'; END IF;
 IF public.violetta_has_permission('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','can_edit_price') IS DISTINCT FROM false THEN RAISE EXCEPTION 'permission helper leaked another member flags'; END IF;
 IF public.violetta_has_permission('10000000-0000-0000-0000-000000000099','20000000-0000-0000-0000-000000000003','can_edit_price') IS DISTINCT FROM false THEN RAISE EXCEPTION 'permission helper allowed a non-member merchant'; END IF;
END $$;
SELECT set_config('request.jwt.claim.sub','20000000-0000-0000-0000-000000000004',false);
DO $$ BEGIN
 IF public.violetta_has_permission('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000004','can_edit_price') IS DISTINCT FROM false THEN RAISE EXCEPTION 'inactive member retained a permission'; END IF;
END $$;
SELECT set_config('request.jwt.claim.sub','20000000-0000-0000-0000-000000000001',false);
DO $$ BEGIN
 IF public.violetta_has_permission('10000000-0000-0000-0000-000000000001','20000000-0000-0000-0000-000000000001','can_edit_price') IS DISTINCT FROM true THEN RAISE EXCEPTION 'active owner authorization failed'; END IF;
END $$;
RESET ROLE;

SELECT 'permission helper tests passed' AS result;
