# SCHOLARS — committed staging initialization evidence

**Packet:** `SCHOLARS_SHARED_STAGING_BASELINE_2026-11-28`  
**Approved commit:** `5924a23f0dc2f3b3563f36ff2487e9d3100e8abd`  
**Target:** staging project `aqhktriwaglvvrchxmtd` (`scholars-staging`)  
**Date:** 2026-11-28  
**Environment:** local Windows execution, native PostgreSQL 17 (`psql.exe` 17.0.12.0)

## Connection parameters (enforced on the psql command line)

| Parameter | Value |
| --- | --- |
| Host | `aws-0-eu-west-1.pooler.supabase.com` (Session Pooler) |
| Port | 5432 |
| User | `postgres.aqhktriwaglvvrchxmtd` |
| Database | `postgres` |
| TLS | `sslmode=verify-full` |
| CA certificate | `$HOME/.scholars-staging/root.crt` |
| Password file | `$HOME/.scholars-staging/pgpass.conf` (not read or displayed) |

No conflicting `PG*` environment overrides were present; all approved parameters match exactly. The operator had already authenticated through this connection using TLS 1.3.

## Execution copy

A temporary execution copy of the approved initializer (`00_initialization.sql`) was prepared with a narrow addition before the final `COMMIT`: migration-ledger recording and assertions. The execution copy differs from the approved initializer **only** by this addition.

Execution-copy SHA-256: `e6e687af02962b8f2c2078eb33adb29af0f1dbd939981eceb9d2bdb9a23c9a19`

The addition:
1. Requires both migration versions absent before recording (refuses replay of an applied migration).
2. Inserts both migration ledger rows within the same transaction as their DDL.
3. Asserts both versions recorded exactly once before committing.
4. Deliberately does **not** insert the already-existing managed migration version `20261125152047`.

| Migration version | Name |
| --- | --- |
| 20261127000000 | complete_deadline_reminders |
| 20261127233336 | durable_admin_broadcast |

## Execution

`00_initialization.execution.sql` executed against the live Session Pooler with `ON_ERROR_STOP=1` and TLS verify-full (exit code 0).

- Foundation DDL applied (`01_foundational_schema.sql`).
- Both pinned PR migrations applied (`20261127000000_complete_deadline_reminders.sql`, `20261127233336_durable_admin_broadcast.sql`).
- Migration ledger: `INSERT 0 2` (both versions recorded).
- All structural assertions passed (required objects, `broadcast_private` schema, deadline/broadcast RPCs).
- Transaction committed.

## Post-commit verification

Independent verification against the live Session Pooler:

| Check | Result |
| --- | --- |
| Migration history | exactly 3 rows: `20261125152047 create_better_auth_private_schema`, `20261127000000 complete_deadline_reminders`, `20261127233336 durable_admin_broadcast` |
| Auth users | 0 |
| Auth identities | 0 |
| Public objects | 24 (schema applied) |
| Tables without RLS | 0 |
| `broadcast_private` schema | exists |
| `prepare_deadline_reminders` RPC | 1 |
| `broadcast_enqueue` RPC | 1 |
| `cron.job` table | absent |

## Restrictions honored

- No production access or modifications (`cmdglabohpttgfofcmqc` not touched).
- No real emails or push notifications.
- No synthetic fixtures during initialization.
- No Worker deployments.
- No cron activation.
- No PR merges.
- No credential exposure (password file not read or displayed).

The committed staging initialization is complete. The database is initialized and ready for the separate synthetic fixture windows (deadline and broadcast) to be run under the approval gate, with all fixtures rolled back afterward.
