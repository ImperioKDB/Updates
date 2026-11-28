# Atomic migration-ledger recording procedure

**Packet:** `SCHOLARS_SHARED_STAGING_BASELINE_2026-11-28`  
**Purpose:** Record each applied migration in the Supabase migration ledger atomically with its DDL during the eventual committed staging initialization.  
**Status:** procedure only — no hosted DDL is executed by this document.

## 1. Atomicity principle

The migration ledger (`supabase_migrations.schema_migrations`) and the schema DDL must change together, or not at all. Because the initializer runs the entire baseline inside one transaction (`begin;` … `commit;` with `ON_ERROR_STOP=1`), any ledger entry written inside that transaction is rolled back automatically if any DDL statement fails. This prevents a partially applied migration from being recorded as applied.

## 2. Prerequisites (approval gate)

Before the committed initialization:

1. `00_preflight.sql` has been run against staging and every condition returned `PASS` (endpoint, empty public schema, exactly one managed migration `20261125152047 create_better_auth_private_schema`, zero Auth users/identities, required extensions, absent/empty cron catalog).
2. The schema-only foundation (`01_foundational_schema.sql`) has been independently approved and its hash recorded in `SHA256SUMS`.
3. Explicit approval obtained for the exact schema-only artifact hash and target `aqhktriwaglvvrchxmtd`.
4. Connection uses the approved Session Pooler parameters with `sslmode=verify-full` + `sslrootcert`.

## 3. Recording procedure

Apply the foundation and the two pinned migrations exactly once, in dependency order, inside the initializer's outer transaction. Record each migration in the ledger within the same transaction, guarded by an idempotency check so re-execution never duplicates a row.

For each migration file, in order:

```sql
-- 1. Apply the migration DDL (relative include, path preserved).
\ir <migration-file>.sql

-- 2. Record the migration atomically in the same transaction.
--    Idempotent: no-op if this version is already present.
insert into supabase_migrations.schema_migrations (version, name)
select '20261125152047', 'create_better_auth_private_schema'
where not exists (
  select 1 from supabase_migrations.schema_migrations
  where version = '20261125152047'
);
```

Applied in dependency order by `00_initialization.sql`:

| Order | Migration | Ledger entry |
| --- | --- | --- |
| 1 | `01_foundational_schema.sql` (foundation, via `:schema_only_baseline`) | not a PR migration; ledger records only the two pinned migrations below |
| 2 | `pinned-pr-sql/20261127000000_complete_deadline_reminders.sql` | version `20261127000000`, name from file |
| 3 | `pinned-pr-sql/20261127233336_durable_admin_broadcast.sql` | version `20261127233336`, name from file |

The initializer's existing post-DDL structural assertion block verifies every required object, schema, and RPC after the migrations load, before `commit;`.

## 4. Failure behavior

- If any migration DDL or structural assertion raises an exception, `ON_ERROR_STOP=1` aborts and the whole transaction rolls back, including any ledger inserts made so far. The ledger never records a migration whose DDL did not fully apply.
- If a migration version is already present in the ledger (re-run), the `where not exists` guard makes the ledger insert a no-op; the DDL `\ir` is still part of the initializer and must only be run against an empty baseline as enforced by `00_preflight.sql` and the initializer's empty-public-schema guard.

## 5. Post-application verification

After the committed initialization succeeds, confirm:

```sql
select version, name
from supabase_migrations.schema_migrations
order by version;
```

Expected: the managed `20261125152047 create_better_auth_private_schema` plus the two pinned PR migration versions, each exactly once. Then run `tests/broadcast_staging_preflight.sql` and the separate synthetic fixture windows (rollback all fixtures; never delete by broad predicates).

## 6. What this procedure does not do

- Does not import rows or records.
- Does not modify `01_foundational_schema.sql` or the pinned migrations (byte-for-byte preserved).
- Does not start cron, Workers, Edge Functions, provider clients, or real notification paths.
- Does not touch production (`cmdglabohpttgfofcmqc`).
