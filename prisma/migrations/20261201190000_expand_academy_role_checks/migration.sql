-- Expand legacy Academy role CHECK constraints to allow hierarchical reseller roles
-- alongside legacy ERO / MANAGER / PREPARER / LEARNER / ADMIN values.

ALTER TABLE "academy_memberships"
    DROP CONSTRAINT IF EXISTS "academy_memberships_role_check";

ALTER TABLE "academy_memberships"
    ADD CONSTRAINT "academy_memberships_role_check"
    CHECK (
        "role" IN (
            'PLATFORM_ADMIN',
            'MASTER_BUREAU_ADMIN',
            'SUB_BUREAU_ADMIN',
            'ERO',
            'ERO_ADMIN',
            'OFFICE_ADMIN',
            'OFFICE_MANAGER',
            'MANAGER',
            'PREPARER',
            'LEARNER'
        )
    );

ALTER TABLE "academy_profiles"
    DROP CONSTRAINT IF EXISTS "academy_profiles_role_check";

ALTER TABLE "academy_profiles"
    ADD CONSTRAINT "academy_profiles_role_check"
    CHECK (
        "role" IN (
            'PLATFORM_ADMIN',
            'MASTER_BUREAU_ADMIN',
            'SUB_BUREAU_ADMIN',
            'ERO',
            'ERO_ADMIN',
            'OFFICE_ADMIN',
            'OFFICE_MANAGER',
            'MANAGER',
            'PREPARER',
            'LEARNER',
            'ADMIN'
        )
    );
