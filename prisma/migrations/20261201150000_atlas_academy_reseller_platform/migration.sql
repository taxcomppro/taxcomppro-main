-- Atlas Academy Reseller Platform — Versioned Migration
-- Safe, idempotent migration preserving all existing IDs, independent ERO offices,
-- licenses, assignments, progress, acknowledgements, and completion certificates.

-- 1. Ensure base Academy tables exist when migrating a clean/shadow database
CREATE TABLE IF NOT EXISTS "academy_profiles" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "clerk_user_id" TEXT NOT NULL,
    "tcp_user_id" TEXT,
    "email" TEXT NOT NULL,
    "full_name" TEXT NOT NULL,
    "role" TEXT NOT NULL DEFAULT 'LEARNER',
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "academy_profiles_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX IF NOT EXISTS "academy_profiles_clerk_user_id_key" ON "academy_profiles"("clerk_user_id");
CREATE UNIQUE INDEX IF NOT EXISTS "academy_profiles_tcp_user_id_key" ON "academy_profiles"("tcp_user_id");

CREATE TABLE IF NOT EXISTS "academy_organizations" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "name" TEXT NOT NULL,
    "owner_profile_id" UUID NOT NULL,
    "logo_url" TEXT,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "academy_organizations_pkey" PRIMARY KEY ("id")
);

CREATE TABLE IF NOT EXISTS "academy_locations" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "organization_id" UUID NOT NULL,
    "name" TEXT NOT NULL,
    "city" TEXT,
    "state" TEXT,
    "active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "academy_locations_pkey" PRIMARY KEY ("id")
);

CREATE TABLE IF NOT EXISTS "academy_memberships" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "organization_id" UUID NOT NULL,
    "profile_id" UUID NOT NULL,
    "role" TEXT NOT NULL,
    "location_id" UUID,
    "joined_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "academy_memberships_pkey" PRIMARY KEY ("id")
);

CREATE TABLE IF NOT EXISTS "academy_products" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "product_key" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "product_type" TEXT NOT NULL,
    "active" BOOLEAN NOT NULL DEFAULT true,
    CONSTRAINT "academy_products_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX IF NOT EXISTS "academy_products_product_key_key" ON "academy_products"("product_key");

CREATE TABLE IF NOT EXISTS "academy_licenses" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "organization_id" UUID NOT NULL,
    "product_id" UUID NOT NULL,
    "purchaser_profile_id" UUID NOT NULL,
    "stripe_session_id" TEXT,
    "seats_purchased" INTEGER NOT NULL,
    "status" TEXT NOT NULL DEFAULT 'ACTIVE',
    "starts_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "expires_at" TIMESTAMP(3),
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "academy_licenses_pkey" PRIMARY KEY ("id")
);

CREATE TABLE IF NOT EXISTS "academy_training_versions" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "product_id" UUID NOT NULL,
    "version_key" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "pass_mark" INTEGER NOT NULL DEFAULT 80,
    "max_attempts" INTEGER NOT NULL DEFAULT 2,
    "required_watch_percent" INTEGER NOT NULL DEFAULT 90,
    "acknowledgement_text" TEXT NOT NULL,
    "active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "academy_training_versions_pkey" PRIMARY KEY ("id")
);

CREATE TABLE IF NOT EXISTS "academy_invitations" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "organization_id" UUID NOT NULL,
    "license_id" UUID,
    "invited_by_profile_id" UUID NOT NULL,
    "full_name" TEXT NOT NULL,
    "email" TEXT NOT NULL,
    "token" TEXT NOT NULL,
    "role" TEXT NOT NULL DEFAULT 'PREPARER',
    "location_id" UUID,
    "status" TEXT NOT NULL DEFAULT 'SENT',
    "expires_at" TIMESTAMP(3) NOT NULL,
    "accepted_at" TIMESTAMP(3),
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "academy_invitations_pkey" PRIMARY KEY ("id")
);

CREATE TABLE IF NOT EXISTS "academy_assignments" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "license_id" UUID NOT NULL,
    "training_version_id" UUID NOT NULL,
    "profile_id" UUID,
    "invitation_id" UUID,
    "location_id" UUID,
    "status" TEXT NOT NULL DEFAULT 'INVITATION_SENT',
    "assigned_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "completed_at" TIMESTAMP(3),
    CONSTRAINT "academy_assignments_pkey" PRIMARY KEY ("id")
);

CREATE TABLE IF NOT EXISTS "academy_audit_logs" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "organization_id" UUID,
    "actor_profile_id" UUID,
    "action" TEXT NOT NULL,
    "entity_type" TEXT NOT NULL,
    "entity_id" TEXT NOT NULL,
    "metadata" JSONB,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "academy_audit_logs_pkey" PRIMARY KEY ("id")
);

-- 2. Extend academy_profiles
ALTER TABLE "academy_profiles"
    ADD COLUMN IF NOT EXISTS "platform_admin" BOOLEAN NOT NULL DEFAULT false;

-- 3. Extend academy_organizations for hierarchy, status, slugs, primary admin, and policies
ALTER TABLE "academy_organizations"
    ADD COLUMN IF NOT EXISTS "organization_type" TEXT NOT NULL DEFAULT 'ERO_OFFICE',
    ADD COLUMN IF NOT EXISTS "parent_organization_id" UUID,
    ADD COLUMN IF NOT EXISTS "status" TEXT NOT NULL DEFAULT 'ACTIVE',
    ADD COLUMN IF NOT EXISTS "academy_slug" TEXT,
    ADD COLUMN IF NOT EXISTS "primary_admin_profile_id" UUID,
    ADD COLUMN IF NOT EXISTS "contact_name" TEXT,
    ADD COLUMN IF NOT EXISTS "contact_email" TEXT,
    ADD COLUMN IF NOT EXISTS "contact_phone" TEXT,
    ADD COLUMN IF NOT EXISTS "branding_entitlement" BOOLEAN NOT NULL DEFAULT false,
    ADD COLUMN IF NOT EXISTS "reseller_enabled" BOOLEAN NOT NULL DEFAULT false,
    ADD COLUMN IF NOT EXISTS "suspension_policy" JSONB,
    ADD COLUMN IF NOT EXISTS "suspended_at" TIMESTAMP(3),
    ADD COLUMN IF NOT EXISTS "archived_at" TIMESTAMP(3),
    ADD COLUMN IF NOT EXISTS "updated_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP;

CREATE UNIQUE INDEX IF NOT EXISTS "academy_organizations_academy_slug_key"
    ON "academy_organizations"("academy_slug");
CREATE INDEX IF NOT EXISTS "academy_organizations_parent_organization_id_idx"
    ON "academy_organizations"("parent_organization_id");
CREATE INDEX IF NOT EXISTS "academy_organizations_organization_type_status_idx"
    ON "academy_organizations"("organization_type", "status");

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_organizations_parent_organization_id_fkey') THEN
        ALTER TABLE "academy_organizations"
            ADD CONSTRAINT "academy_organizations_parent_organization_id_fkey"
            FOREIGN KEY ("parent_organization_id") REFERENCES "academy_organizations"("id")
            ON DELETE RESTRICT ON UPDATE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_organizations_primary_admin_profile_id_fkey') THEN
        ALTER TABLE "academy_organizations"
            ADD CONSTRAINT "academy_organizations_primary_admin_profile_id_fkey"
            FOREIGN KEY ("primary_admin_profile_id") REFERENCES "academy_profiles"("id")
            ON DELETE SET NULL ON UPDATE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_organizations_no_self_parent_chk') THEN
        ALTER TABLE "academy_organizations"
            ADD CONSTRAINT "academy_organizations_no_self_parent_chk"
            CHECK ("parent_organization_id" IS NULL OR "parent_organization_id" <> "id");
    END IF;
END $$;

-- 4. White-label organization branding table
CREATE TABLE IF NOT EXISTS "academy_organization_brandings" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "organization_id" UUID NOT NULL,
    "mode" TEXT NOT NULL DEFAULT 'INHERIT',
    "academy_name" TEXT,
    "business_name" TEXT,
    "logo_url" TEXT,
    "office_display_name" TEXT,
    "office_logo_url" TEXT,
    "primary_color" TEXT,
    "accent_color" TEXT,
    "welcome_message" TEXT,
    "support_email" TEXT,
    "support_phone" TEXT,
    "invitation_footer" TEXT,
    "approved" BOOLEAN NOT NULL DEFAULT true,
    "updated_by_profile_id" UUID,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "academy_organization_brandings_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX IF NOT EXISTS "academy_organization_brandings_organization_id_key"
    ON "academy_organization_brandings"("organization_id");

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_organization_brandings_organization_id_fkey') THEN
        ALTER TABLE "academy_organization_brandings"
            ADD CONSTRAINT "academy_organization_brandings_organization_id_fkey"
            FOREIGN KEY ("organization_id") REFERENCES "academy_organizations"("id")
            ON DELETE CASCADE ON UPDATE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_organization_brandings_updated_by_profile_id_fkey') THEN
        ALTER TABLE "academy_organization_brandings"
            ADD CONSTRAINT "academy_organization_brandings_updated_by_profile_id_fkey"
            FOREIGN KEY ("updated_by_profile_id") REFERENCES "academy_profiles"("id")
            ON DELETE SET NULL ON UPDATE CASCADE;
    END IF;
END $$;

-- 5. Extend academy_memberships
ALTER TABLE "academy_memberships"
    ADD COLUMN IF NOT EXISTS "status" TEXT NOT NULL DEFAULT 'ACTIVE',
    ADD COLUMN IF NOT EXISTS "has_learner_entitlement" BOOLEAN NOT NULL DEFAULT false,
    ADD COLUMN IF NOT EXISTS "updated_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP;

CREATE INDEX IF NOT EXISTS "academy_memberships_profile_id_status_idx"
    ON "academy_memberships"("profile_id", "status");

-- 6. Extend academy_products for data-driven assignment & canonical mapping
ALTER TABLE "academy_products"
    ADD COLUMN IF NOT EXISTS "canonical_product_key" TEXT,
    ADD COLUMN IF NOT EXISTS "domain_key" TEXT,
    ADD COLUMN IF NOT EXISTS "sales_status" TEXT NOT NULL DEFAULT 'ACTIVE',
    ADD COLUMN IF NOT EXISTS "supports_staff_seats" BOOLEAN NOT NULL DEFAULT true,
    ADD COLUMN IF NOT EXISTS "owner_admin_intended" BOOLEAN NOT NULL DEFAULT false,
    ADD COLUMN IF NOT EXISTS "allowed_assignment_types" TEXT[] NOT NULL DEFAULT ARRAY['LEARNER','PREPARER']::TEXT[],
    ADD COLUMN IF NOT EXISTS "bundled_product_keys" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    ADD COLUMN IF NOT EXISTS "is_legacy_alias" BOOLEAN NOT NULL DEFAULT false,
    ADD COLUMN IF NOT EXISTS "updated_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP;

-- 7. Organization-product catalog policies (visibility vs purchasing)
CREATE TABLE IF NOT EXISTS "academy_org_product_policies" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "organization_id" UUID NOT NULL,
    "product_id" UUID NOT NULL,
    "visible" BOOLEAN NOT NULL DEFAULT false,
    "purchasable" BOOLEAN NOT NULL DEFAULT false,
    "revision" INTEGER NOT NULL DEFAULT 1,
    "template_key" TEXT,
    "updated_by_profile_id" UUID,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "academy_org_product_policies_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX IF NOT EXISTS "academy_org_product_policies_organization_id_product_id_key"
    ON "academy_org_product_policies"("organization_id", "product_id");
CREATE INDEX IF NOT EXISTS "academy_org_product_policies_product_id_idx"
    ON "academy_org_product_policies"("product_id");

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_org_product_policies_organization_id_fkey') THEN
        ALTER TABLE "academy_org_product_policies"
            ADD CONSTRAINT "academy_org_product_policies_organization_id_fkey"
            FOREIGN KEY ("organization_id") REFERENCES "academy_organizations"("id")
            ON DELETE CASCADE ON UPDATE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_org_product_policies_product_id_fkey') THEN
        ALTER TABLE "academy_org_product_policies"
            ADD CONSTRAINT "academy_org_product_policies_product_id_fkey"
            FOREIGN KEY ("product_id") REFERENCES "academy_products"("id")
            ON DELETE CASCADE ON UPDATE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_org_product_policies_updated_by_profile_id_fkey') THEN
        ALTER TABLE "academy_org_product_policies"
            ADD CONSTRAINT "academy_org_product_policies_updated_by_profile_id_fkey"
            FOREIGN KEY ("updated_by_profile_id") REFERENCES "academy_profiles"("id")
            ON DELETE SET NULL ON UPDATE CASCADE;
    END IF;
END $$;

-- 8. Organization administrator invitations independent of learner seats
CREATE TABLE IF NOT EXISTS "academy_org_invitations" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "organization_id" UUID NOT NULL,
    "invited_by_profile_id" UUID NOT NULL,
    "accepted_profile_id" UUID,
    "role" TEXT NOT NULL DEFAULT 'ERO',
    "location_id" UUID,
    "full_name" TEXT NOT NULL,
    "email" TEXT NOT NULL,
    "token" TEXT NOT NULL,
    "status" TEXT NOT NULL DEFAULT 'SENT',
    "expires_at" TIMESTAMP(3) NOT NULL,
    "accepted_at" TIMESTAMP(3),
    "revoked_at" TIMESTAMP(3),
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "academy_org_invitations_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX IF NOT EXISTS "academy_org_invitations_token_key"
    ON "academy_org_invitations"("token");
CREATE INDEX IF NOT EXISTS "academy_org_invitations_organization_id_status_idx"
    ON "academy_org_invitations"("organization_id", "status");
CREATE INDEX IF NOT EXISTS "academy_org_invitations_email_status_idx"
    ON "academy_org_invitations"("email", "status");

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_org_invitations_organization_id_fkey') THEN
        ALTER TABLE "academy_org_invitations"
            ADD CONSTRAINT "academy_org_invitations_organization_id_fkey"
            FOREIGN KEY ("organization_id") REFERENCES "academy_organizations"("id")
            ON DELETE CASCADE ON UPDATE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_org_invitations_invited_by_profile_id_fkey') THEN
        ALTER TABLE "academy_org_invitations"
            ADD CONSTRAINT "academy_org_invitations_invited_by_profile_id_fkey"
            FOREIGN KEY ("invited_by_profile_id") REFERENCES "academy_profiles"("id")
            ON DELETE RESTRICT ON UPDATE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_org_invitations_accepted_profile_id_fkey') THEN
        ALTER TABLE "academy_org_invitations"
            ADD CONSTRAINT "academy_org_invitations_accepted_profile_id_fkey"
            FOREIGN KEY ("accepted_profile_id") REFERENCES "academy_profiles"("id")
            ON DELETE SET NULL ON UPDATE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_org_invitations_location_id_fkey') THEN
        ALTER TABLE "academy_org_invitations"
            ADD CONSTRAINT "academy_org_invitations_location_id_fkey"
            FOREIGN KEY ("location_id") REFERENCES "academy_locations"("id")
            ON DELETE SET NULL ON UPDATE CASCADE;
    END IF;
END $$;

-- 9. Orders, Order Items, and Processed Payment Events (idempotent fulfillment + ancestry snapshot)
CREATE TABLE IF NOT EXISTS "academy_orders" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "order_number" TEXT NOT NULL,
    "purchasing_organization_id" UUID NOT NULL,
    "beneficiary_organization_id" UUID NOT NULL,
    "buyer_profile_id" UUID NOT NULL,
    "seller_type" TEXT NOT NULL DEFAULT 'PLATFORM',
    "seller_organization_id" UUID,
    "reseller_ancestry_snapshot" JSONB NOT NULL DEFAULT '[]'::jsonb,
    "currency" TEXT NOT NULL DEFAULT 'usd',
    "subtotal_cents" INTEGER NOT NULL DEFAULT 0,
    "discount_cents" INTEGER NOT NULL DEFAULT 0,
    "total_cents" INTEGER NOT NULL DEFAULT 0,
    "coupon_code" TEXT,
    "terms_snapshot" JSONB,
    "status" TEXT NOT NULL DEFAULT 'PENDING',
    "stripe_session_id" TEXT,
    "stripe_payment_intent_id" TEXT,
    "fulfilled_at" TIMESTAMP(3),
    "refunded_at" TIMESTAMP(3),
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "academy_orders_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX IF NOT EXISTS "academy_orders_order_number_key" ON "academy_orders"("order_number");
CREATE UNIQUE INDEX IF NOT EXISTS "academy_orders_stripe_session_id_key" ON "academy_orders"("stripe_session_id");
CREATE INDEX IF NOT EXISTS "academy_orders_purchasing_org_idx" ON "academy_orders"("purchasing_organization_id", "created_at");
CREATE INDEX IF NOT EXISTS "academy_orders_beneficiary_org_idx" ON "academy_orders"("beneficiary_organization_id", "created_at");

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_orders_purchasing_organization_id_fkey') THEN
        ALTER TABLE "academy_orders"
            ADD CONSTRAINT "academy_orders_purchasing_organization_id_fkey"
            FOREIGN KEY ("purchasing_organization_id") REFERENCES "academy_organizations"("id")
            ON DELETE RESTRICT ON UPDATE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_orders_beneficiary_organization_id_fkey') THEN
        ALTER TABLE "academy_orders"
            ADD CONSTRAINT "academy_orders_beneficiary_organization_id_fkey"
            FOREIGN KEY ("beneficiary_organization_id") REFERENCES "academy_organizations"("id")
            ON DELETE RESTRICT ON UPDATE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_orders_buyer_profile_id_fkey') THEN
        ALTER TABLE "academy_orders"
            ADD CONSTRAINT "academy_orders_buyer_profile_id_fkey"
            FOREIGN KEY ("buyer_profile_id") REFERENCES "academy_profiles"("id")
            ON DELETE RESTRICT ON UPDATE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_orders_seller_organization_id_fkey') THEN
        ALTER TABLE "academy_orders"
            ADD CONSTRAINT "academy_orders_seller_organization_id_fkey"
            FOREIGN KEY ("seller_organization_id") REFERENCES "academy_organizations"("id")
            ON DELETE SET NULL ON UPDATE CASCADE;
    END IF;
END $$;

CREATE TABLE IF NOT EXISTS "academy_order_items" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "order_id" UUID NOT NULL,
    "product_id" UUID NOT NULL,
    "product_key" TEXT NOT NULL,
    "title" TEXT NOT NULL,
    "coverage_keys" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    "quantity" INTEGER NOT NULL DEFAULT 1,
    "seats_per_unit" INTEGER NOT NULL DEFAULT 1,
    "unit_amount_cents" INTEGER NOT NULL DEFAULT 0,
    "total_amount_cents" INTEGER NOT NULL DEFAULT 0,
    "allow_downstream_allocation" BOOLEAN NOT NULL DEFAULT false,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "academy_order_items_pkey" PRIMARY KEY ("id")
);
CREATE INDEX IF NOT EXISTS "academy_order_items_order_id_idx" ON "academy_order_items"("order_id");

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_order_items_order_id_fkey') THEN
        ALTER TABLE "academy_order_items"
            ADD CONSTRAINT "academy_order_items_order_id_fkey"
            FOREIGN KEY ("order_id") REFERENCES "academy_orders"("id")
            ON DELETE CASCADE ON UPDATE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_order_items_product_id_fkey') THEN
        ALTER TABLE "academy_order_items"
            ADD CONSTRAINT "academy_order_items_product_id_fkey"
            FOREIGN KEY ("product_id") REFERENCES "academy_products"("id")
            ON DELETE RESTRICT ON UPDATE CASCADE;
    END IF;
END $$;

CREATE TABLE IF NOT EXISTS "academy_processed_payment_events" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "provider" TEXT NOT NULL DEFAULT 'STRIPE',
    "event_id" TEXT NOT NULL,
    "event_type" TEXT NOT NULL,
    "order_id" UUID,
    "stripe_session_id" TEXT,
    "status" TEXT NOT NULL DEFAULT 'PROCESSED',
    "payload_hash" TEXT,
    "processed_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "academy_processed_payment_events_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX IF NOT EXISTS "academy_processed_payment_events_event_id_key"
    ON "academy_processed_payment_events"("event_id");
CREATE INDEX IF NOT EXISTS "academy_processed_payment_events_order_id_idx"
    ON "academy_processed_payment_events"("order_id");

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_processed_payment_events_order_id_fkey') THEN
        ALTER TABLE "academy_processed_payment_events"
            ADD CONSTRAINT "academy_processed_payment_events_order_id_fkey"
            FOREIGN KEY ("order_id") REFERENCES "academy_orders"("id")
            ON DELETE SET NULL ON UPDATE CASCADE;
    END IF;
END $$;

-- 10. Extend academy_licenses and add academy_seat_allocations
ALTER TABLE "academy_licenses"
    ADD COLUMN IF NOT EXISTS "purchasing_organization_id" UUID,
    ADD COLUMN IF NOT EXISTS "beneficiary_organization_id" UUID,
    ADD COLUMN IF NOT EXISTS "source_order_id" UUID,
    ADD COLUMN IF NOT EXISTS "allow_downstream_allocation" BOOLEAN NOT NULL DEFAULT false,
    ADD COLUMN IF NOT EXISTS "coverage_keys" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
    ADD COLUMN IF NOT EXISTS "updated_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP;

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_licenses_purchasing_organization_id_fkey') THEN
        ALTER TABLE "academy_licenses"
            ADD CONSTRAINT "academy_licenses_purchasing_organization_id_fkey"
            FOREIGN KEY ("purchasing_organization_id") REFERENCES "academy_organizations"("id")
            ON DELETE SET NULL ON UPDATE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_licenses_beneficiary_organization_id_fkey') THEN
        ALTER TABLE "academy_licenses"
            ADD CONSTRAINT "academy_licenses_beneficiary_organization_id_fkey"
            FOREIGN KEY ("beneficiary_organization_id") REFERENCES "academy_organizations"("id")
            ON DELETE SET NULL ON UPDATE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_licenses_source_order_id_fkey') THEN
        ALTER TABLE "academy_licenses"
            ADD CONSTRAINT "academy_licenses_source_order_id_fkey"
            FOREIGN KEY ("source_order_id") REFERENCES "academy_orders"("id")
            ON DELETE SET NULL ON UPDATE CASCADE;
    END IF;
END $$;

CREATE TABLE IF NOT EXISTS "academy_seat_allocations" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "source_license_id" UUID NOT NULL,
    "parent_allocation_id" UUID,
    "allocating_organization_id" UUID NOT NULL,
    "receiving_organization_id" UUID NOT NULL,
    "allocated_by_profile_id" UUID NOT NULL,
    "quantity" INTEGER NOT NULL,
    "status" TEXT NOT NULL DEFAULT 'ACTIVE',
    "starts_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "expires_at" TIMESTAMP(3),
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "academy_seat_allocations_pkey" PRIMARY KEY ("id")
);
CREATE INDEX IF NOT EXISTS "academy_seat_allocations_source_license_id_idx" ON "academy_seat_allocations"("source_license_id");
CREATE INDEX IF NOT EXISTS "academy_seat_allocations_receiving_org_idx" ON "academy_seat_allocations"("receiving_organization_id", "status");
CREATE INDEX IF NOT EXISTS "academy_seat_allocations_allocating_org_idx" ON "academy_seat_allocations"("allocating_organization_id", "status");

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_seat_allocations_source_license_id_fkey') THEN
        ALTER TABLE "academy_seat_allocations"
            ADD CONSTRAINT "academy_seat_allocations_source_license_id_fkey"
            FOREIGN KEY ("source_license_id") REFERENCES "academy_licenses"("id")
            ON DELETE CASCADE ON UPDATE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_seat_allocations_parent_allocation_id_fkey') THEN
        ALTER TABLE "academy_seat_allocations"
            ADD CONSTRAINT "academy_seat_allocations_parent_allocation_id_fkey"
            FOREIGN KEY ("parent_allocation_id") REFERENCES "academy_seat_allocations"("id")
            ON DELETE SET NULL ON UPDATE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_seat_allocations_allocating_organization_id_fkey') THEN
        ALTER TABLE "academy_seat_allocations"
            ADD CONSTRAINT "academy_seat_allocations_allocating_organization_id_fkey"
            FOREIGN KEY ("allocating_organization_id") REFERENCES "academy_organizations"("id")
            ON DELETE RESTRICT ON UPDATE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_seat_allocations_receiving_organization_id_fkey') THEN
        ALTER TABLE "academy_seat_allocations"
            ADD CONSTRAINT "academy_seat_allocations_receiving_organization_id_fkey"
            FOREIGN KEY ("receiving_organization_id") REFERENCES "academy_organizations"("id")
            ON DELETE RESTRICT ON UPDATE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_seat_allocations_allocated_by_profile_id_fkey') THEN
        ALTER TABLE "academy_seat_allocations"
            ADD CONSTRAINT "academy_seat_allocations_allocated_by_profile_id_fkey"
            FOREIGN KEY ("allocated_by_profile_id") REFERENCES "academy_profiles"("id")
            ON DELETE RESTRICT ON UPDATE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_seat_allocations_quantity_chk') THEN
        ALTER TABLE "academy_seat_allocations"
            ADD CONSTRAINT "academy_seat_allocations_quantity_chk"
            CHECK ("quantity" > 0);
    END IF;
END $$;

-- 11. Extend academy_invitations and academy_assignments with allocation tracking & nullable license_id
ALTER TABLE "academy_invitations"
    ALTER COLUMN "license_id" DROP NOT NULL,
    ADD COLUMN IF NOT EXISTS "allocation_id" UUID,
    ADD COLUMN IF NOT EXISTS "revoked_at" TIMESTAMP(3);

ALTER TABLE "academy_assignments"
    ADD COLUMN IF NOT EXISTS "allocation_id" UUID,
    ADD COLUMN IF NOT EXISTS "assignment_type" TEXT NOT NULL DEFAULT 'PREPARER',
    ADD COLUMN IF NOT EXISTS "assigned_by_profile_id" UUID,
    ADD COLUMN IF NOT EXISTS "due_at" TIMESTAMP(3),
    ADD COLUMN IF NOT EXISTS "revoked_at" TIMESTAMP(3),
    ADD COLUMN IF NOT EXISTS "revoke_reason" TEXT;

DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_invitations_allocation_id_fkey') THEN
        ALTER TABLE "academy_invitations"
            ADD CONSTRAINT "academy_invitations_allocation_id_fkey"
            FOREIGN KEY ("allocation_id") REFERENCES "academy_seat_allocations"("id")
            ON DELETE SET NULL ON UPDATE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_assignments_allocation_id_fkey') THEN
        ALTER TABLE "academy_assignments"
            ADD CONSTRAINT "academy_assignments_allocation_id_fkey"
            FOREIGN KEY ("allocation_id") REFERENCES "academy_seat_allocations"("id")
            ON DELETE SET NULL ON UPDATE CASCADE;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'academy_assignments_assigned_by_profile_id_fkey') THEN
        ALTER TABLE "academy_assignments"
            ADD CONSTRAINT "academy_assignments_assigned_by_profile_id_fkey"
            FOREIGN KEY ("assigned_by_profile_id") REFERENCES "academy_profiles"("id")
            ON DELETE SET NULL ON UPDATE CASCADE;
    END IF;
END $$;

CREATE INDEX IF NOT EXISTS "academy_assignments_allocation_id_status_idx"
    ON "academy_assignments"("allocation_id", "status");
CREATE INDEX IF NOT EXISTS "academy_audit_logs_org_created_idx"
    ON "academy_audit_logs"("organization_id", "created_at");
CREATE INDEX IF NOT EXISTS "academy_audit_logs_entity_idx"
    ON "academy_audit_logs"("entity_type", "entity_id");

-- 12. Backfill existing records cleanly while preserving all IDs and direct-customer access
UPDATE "academy_organizations"
SET
    "organization_type" = COALESCE(NULLIF("organization_type", ''), 'ERO_OFFICE'),
    "status" = COALESCE(NULLIF("status", ''), 'ACTIVE'),
    "primary_admin_profile_id" = COALESCE("primary_admin_profile_id", "owner_profile_id"),
    "academy_slug" = COALESCE(
        NULLIF("academy_slug", ''),
        TRIM(BOTH '-' FROM LOWER(REGEXP_REPLACE(COALESCE("name", 'office'), '[^a-zA-Z0-9]+', '-', 'g')))
            || '-' || LEFT("id"::text, 8)
    ),
    "updated_at" = COALESCE("updated_at", "created_at", CURRENT_TIMESTAMP)
WHERE "academy_slug" IS NULL
   OR "primary_admin_profile_id" IS NULL
   OR "organization_type" IS NULL
   OR "status" IS NULL;

UPDATE "academy_licenses"
SET
    "purchasing_organization_id" = COALESCE("purchasing_organization_id", "organization_id"),
    "beneficiary_organization_id" = COALESCE("beneficiary_organization_id", "organization_id"),
    "updated_at" = COALESCE("updated_at", "created_at", CURRENT_TIMESTAMP)
WHERE "purchasing_organization_id" IS NULL
   OR "beneficiary_organization_id" IS NULL;

-- Set platform_admin strictly via authenticated users linkage (never email matching)
DO $$ BEGIN
    IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'users') THEN
        UPDATE "academy_profiles" p
        SET "platform_admin" = true
        FROM "users" u
        WHERE (u."id" = p."tcp_user_id" OR u."id" = p."clerk_user_id")
          AND u."role" = 'ADMIN';
    END IF;
END $$;

-- Mark existing learners with active assignments as holding learner entitlement
UPDATE "academy_memberships" m
SET "has_learner_entitlement" = true
WHERE EXISTS (
    SELECT 1
    FROM "academy_assignments" a
    JOIN "academy_licenses" l ON l."id" = a."license_id"
    WHERE a."profile_id" = m."profile_id"
      AND l."organization_id" = m."organization_id"
      AND a."status" <> 'ACCESS_REVOKED'
);

-- Seed canonical product metadata and preserve launch-course staff assignment restriction
UPDATE "academy_products"
SET
    "domain_key" = CASE
        WHEN "product_key" LIKE '%30-day%' THEN '30-day-launch'
        WHEN "product_key" LIKE '%fine-defense%' THEN 'irs-fine-defense'
        WHEN "product_key" LIKE '%schedule-c%' THEN 'schedule-c-reconstruction'
        WHEN "product_key" LIKE '%audit%' AND "product_key" NOT LIKE '%staff-audit%' THEN 'irs-audit-playbook'
        WHEN "product_key" LIKE '%credits%' THEN 'credits-filing-status'
        WHEN "product_key" LIKE '%staff-audit%' OR "product_key" LIKE '%due-diligence%' THEN 'staff-audit-ready'
        WHEN "product_key" LIKE '%ultimate-bundle%' THEN 'ultimate-bundle'
        ELSE "domain_key"
    END,
    "canonical_product_key" = CASE
        WHEN "product_key" = 'course:audit-ready-playbook' THEN 'course:irs-audit-playbook'
        WHEN "product_key" = 'bundle:audit-ready-playbook' THEN 'bundle:irs-audit-playbook'
        WHEN "product_key" = 'toolkit:audit-ready-playbook' THEN 'toolkit:irs-audit-playbook'
        WHEN "product_key" = 'toolkit:audit-playbook' THEN 'toolkit:irs-audit-playbook'
        WHEN "product_key" = 'training:audit-ready-playbook' THEN 'course:staff-audit-ready'
        WHEN "product_key" = 'course:mastering-schedule-c-reconstruction' THEN 'course:schedule-c-reconstruction'
        WHEN "product_key" = 'training:schedule-c-reconstruction' THEN 'course:schedule-c-reconstruction'
        WHEN "product_key" = 'course:credits-filing-status-explained' THEN 'course:credits-filing-status'
        WHEN "product_key" = 'training:credits-filing-status' THEN 'course:credits-filing-status'
        WHEN "product_key" = 'training:irs-fine-defense' THEN 'course:staff-audit-ready'
        ELSE "product_key"
    END,
    "is_legacy_alias" = (
        "product_key" IN (
            'course:audit-ready-playbook',
            'bundle:audit-ready-playbook',
            'toolkit:audit-ready-playbook',
            'toolkit:audit-playbook',
            'training:audit-ready-playbook',
            'course:mastering-schedule-c-reconstruction',
            'training:schedule-c-reconstruction',
            'course:credits-filing-status-explained',
            'training:credits-filing-status',
            'training:irs-fine-defense'
        )
    ),
    "supports_staff_seats" = CASE
        WHEN "product_key" IN ('course:30-day-tax-office-launch', 'toolkit:30-day-tax-office-launch') THEN false
        WHEN "product_type" = 'TOOLKIT' THEN false
        ELSE true
    END,
    "owner_admin_intended" = CASE
        WHEN "product_key" IN ('course:30-day-tax-office-launch', 'toolkit:30-day-tax-office-launch') THEN true
        ELSE false
    END,
    "allowed_assignment_types" = CASE
        WHEN "product_key" IN ('course:30-day-tax-office-launch', 'toolkit:30-day-tax-office-launch')
            THEN ARRAY['OWNER_ADMIN']::TEXT[]
        WHEN "product_type" = 'TOOLKIT'
            THEN ARRAY['OWNER_ADMIN']::TEXT[]
        ELSE ARRAY['OWNER_ADMIN','MANAGER','PREPARER','LEARNER']::TEXT[]
    END;

-- Explicit migration policy: preserve existing direct independent ERO organizations'
-- full catalog visibility and purchase permissions (new downstream reseller orgs start empty).
INSERT INTO "academy_org_product_policies" (
    "organization_id",
    "product_id",
    "visible",
    "purchasable",
    "revision",
    "template_key"
)
SELECT
    o."id",
    p."id",
    true,
    true,
    1,
    'LEGACY_DIRECT_ERO_MIGRATION'
FROM "academy_organizations" o
CROSS JOIN "academy_products" p
WHERE o."parent_organization_id" IS NULL
  AND o."organization_type" = 'ERO_OFFICE'
  AND p."active" = true
  AND p."is_legacy_alias" = false
ON CONFLICT ("organization_id", "product_id") DO NOTHING;
