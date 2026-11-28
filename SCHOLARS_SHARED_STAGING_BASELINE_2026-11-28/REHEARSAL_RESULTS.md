# SCHOLARS hosted staging execution — rehearsal results

**Packet:** `SCHOLARS_SHARED_STAGING_BASELINE_2026-11-28`  
**Reviewed commit:** `e903ee8a491e57433a7181a6e914ebeaf37551ec`  
**Date:** 2026-11-28  
**Environment:** local Windows execution, native PostgreSQL 17 (`psql.exe`)  
**Target:** staging project `aqhktriwaglvvrchxmtd` (`scholars-staging`) via Session Pooler

## Connection parameters (enforced on the psql command line)

| Parameter | Value |
| --- | --- |
| Host | `aws-0-eu-west-1.pooler.supabase.com` |
| Port | 5432 |
| User | `postgres.aqhktriwaglvvrchxmtd` |
| Database | `postgres` |
| TLS | `sslmode=verify-full` |
| CA certificate | `$HOME/.scholars-staging/root.crt` |
| Password file | `$HOME/.scholars-staging/pgpass.conf` (not read or displayed) |

No conflicting `PG*` environment overrides were present; all approved parameters match the environment exactly. The operator had already authenticated through this connection using TLS 1.3.

## 1. Commit and manifest verification

Commit `e903ee8a491e57433a7181a6e914ebeaf37551ec` confirmed at HEAD; working tree clean. All 16 entries in `SHA256SUMS` verified against the staged (LF-normalized) blob content — 0 mismatches. The foundational schema (`01_foundational_schema.sql`) and both pinned migrations remain byte-for-byte preserved.

## 2. Read-only preflight (`00_preflight.sql`)

Executed against the live Session Pooler with `ON_ERROR_STOP=1` (exit code 0). Endpoint and every baseline condition explicitly returned `PASS` (not inferred from exit code):

| Check | Result |
| --- | --- |
| `expected_staging_endpoint` | **PASS** (pooler host, port 5432, user `postgres.aqhktriwaglvvrchxmtd`, db `postgres`) |
| `database_name` | `postgres` |
| `login_role` | `postgres` |
| `server_version` | `17.11` |
| Public/broadcast_private schema objects | 0 rows (empty) |
| `expected_managed_migration_history` | **PASS** |
| Migration history | exactly `20261125152047 create_better_auth_private_schema` |
| `auth.users` / `auth.identities` catalog | present |
| `auth_user_count` | 0 |
| `auth_identity_count` | 0 |
| Required extensions | `pgcrypto`, `uuid-ossp`, `pg_stat_statements`, `plpgsql` installed |
| `public_object_count` | 0 |
| `cron_job_catalog` | `absent`, `scheduled_job_count` 0 |
| Secret/webhook/api_key/provider columns | 0 rows |

## 3. Managed migration history

Verified: `supabase_migrations.schema_migrations` contains exactly one row — `20261125152047 create_better_auth_private_schema` — matching the expected managed migration history.

## 4. Rollback-only initializer rehearsal

A temporary copy of `00_initialization.sql` was created with only the final `COMMIT` replaced by `ROLLBACK` (relative `\ir pinned-pr-sql/...` include paths preserved; run from the packet directory). Executed with `ON_ERROR_STOP=1` against the live Session Pooler, passing `target_ref=aqhktriwaglvvrchxmtd` and the approved schema-only baseline path.

- Full initializer executed: foundation DDL + both pinned PR migrations + structural assertions.
- All structural assertion `DO` blocks passed (no exceptions raised under `ON_ERROR_STOP=1`).
- Session terminated with `ROLLBACK`; final message: `Baseline initialized (ROLLBACK rehearsal - no schema changes committed).`
- Exit code: 0.

## 5. Post-rollback state (database unchanged)

| Check | Result |
| --- | --- |
| Public objects after rollback | 0 |
| Auth users after rollback | 0 |
| Auth identities after rollback | 0 |
| Migration history after rollback | `20261125152047 create_better_auth_private_schema` only |
| `cron.job` table after rollback | absent |

The staging database remains empty and unchanged. No hosted schema changes were committed.

## Conclusion

The Session Pooler connection guards accept the verified staging endpoint, the preflight passes every baseline condition, and a full initializer rehearsal executes and rolls back cleanly with all structural assertions verified. The packet is ready for the eventual committed initialization, subject to the approval gate in the runbook. No production access, real notifications, deployment, scheduler activation, or credential exposure occurred.
