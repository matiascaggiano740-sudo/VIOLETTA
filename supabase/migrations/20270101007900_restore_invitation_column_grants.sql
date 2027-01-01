-- Restore least-privilege column grants: owners may create/update invitations,
-- but cannot mutate merchant IDs, creator IDs, or unrelated invitation fields.
revoke insert,update on table public.merchant_invitations from authenticated;
grant insert (merchant_id,email,role,created_by) on table public.merchant_invitations to authenticated;
grant update (role,expires_at,accepted_at) on table public.merchant_invitations to authenticated;
