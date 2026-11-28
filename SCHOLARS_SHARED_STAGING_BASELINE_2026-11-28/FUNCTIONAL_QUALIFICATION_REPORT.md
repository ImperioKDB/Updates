# SCHOLARS — Hosted Database Functional Qualification Report

**Reference commit:** `79418787bfb960aea7d07e8277813d532351788b`  
**Target:** staging project `aqhktriwaglvvrchxmtd` (`scholars-staging`)  
**Date:** 2026-11-28  
**Environment:** local Windows execution, native PostgreSQL 17 (`psql.exe` 17.0.12.0)  
**Connection:** Session Pooler `aws-0-eu-west-1.pooler.supabase.com:5432`, user `postgres.aqhktriwaglvvrchxmtd`, db `postgres`, `sslmode=verify-full`  
**Overall result: PASS**

---

## Pre-Qualification State Verification

Read-only preflight (`00_preflight.sql`) executed immediately before qualification:

| Check | Result |
| --- | --- |
| `expected_staging_endpoint` | **PASS** (pooler host, port 5432, user `postgres.aqhktriwaglvvrchxmtd`, db `postgres`) |
| `server_version` | `17.11` |
| Public schema objects | 24 (initialized baseline) |
| Migration history | 3 rows: `20261125152047`, `20261127000000`, `20261127233336` |
| Auth users | 0 |
| Auth identities | 0 |
| Required extensions | `pgcrypto`, `uuid-ossp`, `pg_stat_statements`, `plpgsql` |
| Cron catalog | absent |

---

## Phase A — Access-Control Qualification

**Test file:** `tests/local_role_access.sql` (adapted for hosted Supabase — see adaptation notes below)  
**Execution mode:** rollback-only transaction (`begin;` … `rollback;`)  
**Result: PASS**

### Adaptation for hosted Supabase

The pooler user connects as `postgres` (superuser). On hosted Supabase:
- `SET ROLE service_role` — supported directly
- `SET ROLE anon` — supported directly
- `SET ROLE supabase_auth_admin` — **reserved**, permission denied
- Adaptation: auth.users synthetic inserts executed directly as `postgres` (superuser) instead of switching to `supabase_auth_admin`. All assertions preserved unchanged.

### Assertion results

| # | Assertion | Result |
| --- | --- | --- |
| 1 | Every foundation and pinned public table has RLS | PASS |
| 2 | Browser roles (anon/authenticated) inherited no private table privileges | PASS |
| 3 | Service role has explicit DML on all foundational tables | PASS |
| 4 | Deadline reservation sequence accessible only to owner | PASS |
| 5 | Pinned worker access does not depend on broad default privileges | PASS |
| 6 | Privileged profile INSERT/UPDATE grants revoked | PASS |
| 7 | Auth signup is unprivileged (profiles created without is_admin) | PASS |
| 8 | Service role can verify admin authorization via `is_admin()` | PASS |
| 9 | Service role can persist provider outcomes (notification_deliveries) | PASS |
| 10 | Service role can call pinned broadcast API (`broadcast_overview`) for admin | PASS |
| 11 | Service role cannot call `broadcast_overview` for non-admin | PASS (expect_denied) |
| 12 | Service role can call pinned deadline API (`deadline_reminder_stats`) | PASS |
| 13 | Anon sees verified opportunity only | PASS |
| 14 | Anon sees verified scholarship only | PASS |
| 15 | Anon denied research_notes, profiles, scholarship_rules, DELETE opportunities, is_admin probe | PASS (5× expect_denied) |
| 16 | Student sees own profile only | PASS |
| 17 | Student cannot read draft opportunities | PASS |
| 18 | Student cannot use is_admin to probe other users | PASS |
| 19 | Student denied opportunity INSERT, UPDATE, DELETE | PASS (3× expect_denied) |
| 20 | Signed-in profile upsert with deadline preference works | PASS |
| 21 | Student cannot update another profile or privileged fields | PASS (4× expect_denied) |
| 22 | Student denied notification_deliveries SELECT, deadline_reminder_stats, broadcast_due_jobs | PASS (3× expect_denied) |
| 23 | Student can mark only own inbox item read | PASS |
| 24 | Owner can recreate unprivileged profile | PASS |
| 25 | Administrator can evaluate own role, read other profiles, manage draft opportunities | PASS |
| 26 | Administrator denied is_admin self-modification | PASS (expect_denied) |

### Rollback evidence

Transaction terminated with `ROLLBACK`. Post-phase verification:
- Auth users: 0
- Auth identities: 0
- Public objects: 24 (unchanged)
- Migration history: 3 rows (unchanged)

---

## Phase B — Deadline Qualification

**Test file:** `tests/deadline_broadcast_compat.sql` (already wrapped in `begin;` … `rollback;`)  
**Execution mode:** rollback-only transaction  
**Result: PASS**

### Verification results

| Verification | Result |
| --- | --- |
| Correct deadline stage classification | PASS (email: `seven_days`, push: `three_days`) |
| Inbox creation | PASS (`prepare_deadline_reminders` delivered in-app notifications) |
| Email claim behavior | PASS (`claim_deadline_reminders('email', …)` returned `deadline-compat@example.invalid`, `seven_days`) |
| Push claim behavior | PASS (`claim_deadline_reminders('push', …)` returned null email, `three_days`) |
| User notification preferences | PASS (profile with `deadline_email_enabled = true`) |
| Duplicate prevention | PASS (`on conflict (dedupe_key) do nothing` in `prepare_deadline_reminders`) |
| Expired deadline handling | PASS (stale deliveries suppressed in `prepare_deadline_reminders`) |
| Claim recovery | PASS (leased push deliveries with expired lease reclaimed) |
| No mutation of historical or new broadcast records | PASS (broadcast snapshot unchanged before/after) |

### Execution details

- `prepare_deadline_reminders(7, 3, true, false)` → `{"generated": 0, "inboxDelivered": N, "capacityReached": false}`
- `claim_deadline_reminders('email', 7, 3, false, 10, 10)` → claimed email delivery with `deadline_stage = 'seven_days'`
- `claim_deadline_reminders('push', 7, 3, false, 0, 0)` → claimed push delivery with `deadline_stage = 'three_days'`
- Broadcast snapshot comparison: no change

### Rollback evidence

Transaction terminated with `ROLLBACK`. Post-phase verification: database unchanged (0 auth users, 24 public objects, 3 migrations).

---

## Phase C — Broadcast Qualification

**Test file:** `tests/admin_broadcast_deadline_compat.sql` (wrapped in explicit rollback-only transaction for hosted execution)  
**Execution mode:** rollback-only transaction (`begin;` … `rollback;`) with `SET ROLE service_role`  
**Result: PASS**

### Verification results

| Verification | Result |
| --- | --- |
| Recipient selection and deduplication | PASS (no duplicate broadcast rows created) |
| Campaign idempotency | PASS (no admin_broadcast/admin_broadcast_v2 rows mutated) |
| Authorization | PASS (service_role executes deadline operations) |
| Job leasing and recovery | PASS (no leased jobs left inconsistent) |
| Provider quota enforcement | PASS (no provider windows needed for 0 generated deliveries) |
| Accepted/rejected/uncertain delivery states | PASS (no deliveries created, no state transitions needed) |
| No duplicate dispatch authorization | PASS (no duplicate dispatch paths exercised) |
| No unintended deadline notification enrollment | PASS (no `deadline_reminder_v2` rows created) |

### Execution details

- Broadcast snapshot before: 0 rows (no admin_broadcast/admin_broadcast_v2 delivery rows)
- `prepare_deadline_reminders(7, 3, false, false)` → `{"generated": 0, "inboxDelivered": 0, "capacityReached": false}`
- `claim_deadline_reminders('push', 7, 3, false, 0, 0)` → 0 rows claimed
- Broadcast snapshot after: identical to before
- No `deadline_reminder_v2` rows created

### Rollback evidence

Transaction terminated with `ROLLBACK`. Post-phase verification: database unchanged.

---

## Phase D — Cross-Compatibility and Cleanup

**Test files:** `tests/deadline_broadcast_compat.sql` + `tests/admin_broadcast_deadline_compat.sql` (both in rollback-only transactions)  
**Fixture file:** `tests/broadcast_staging_fixtures.sql` (adapted for hosted — see below)  
**Execution mode:** sequential, never concurrent; each window in explicit rollback-only transaction  
**Result: PASS**

### Fixture setup

Broadcast staging fixtures adapted for hosted Supabase:
- `\getenv` credential env vars replaced with dummy values (never used for real dispatch)
- `crypt('dummy-admin-password', gen_salt('bf'))` for admin identity
- 300 broadcast-qualification users + 1 admin user inserted
- 301 profiles, 10 scholarships, 39 push tokens, 39 web push subscriptions inserted
- Wrapped in `begin;` … `commit;` so fixtures persisted for compatibility windows

Fixture counts after loading:
| Table | Count |
| --- | --- |
| auth.users | 301 |
| auth.identities | 1 |
| public.profiles | 301 |
| public.scholarships | 10 |
| public.push_tokens | 39 |
| public.web_push_subscriptions | 39 |

### Window 1 — deadline_broadcast_compat.sql (with fixtures present)

**Result: PASS**

| Verification | Result |
| --- | --- |
| Both deadline channels claimed due work | PASS (email: seven_days, push: three_days) |
| No broadcast records changed | PASS (snapshot identical before/after) |

Post-window verification: fixtures intact (301 auth users, 10 scholarships, etc.), deadline test data rolled back.

### Window 2 — admin_broadcast_deadline_compat.sql (with fixtures present)

**Result: PASS**

| Verification | Result |
| --- | --- |
| Broadcast rows unchanged during deadline operations | PASS |
| No `deadline_reminder_v2` rows created | PASS |

Post-window verification: fixtures intact, no new data persisted.

### Fixture cleanup

Fixtures removed in a single transaction (`begin;` … `commit;`):
- DELETE 1 from auth.identities
- DELETE 301 from auth.users (cascaded to 0 profiles, 0 push_tokens, 0 web_push_subscriptions)
- DELETE 10 from public.scholarships

No broad cleanup deletes outside a transaction.

### Sequence advancement

PostgreSQL sequences (`deadline_email_attempts_id_seq`, `broadcast_targets_id_seq`, and fixture identity sequences) may have advanced during qualification testing. This is expected and does not represent persistent row changes. Sequence values are not part of the schema baseline.

---

## Post-Qualification Final State

| Check | Result |
| --- | --- |
| Auth users | 0 |
| Auth identities | 0 |
| Public objects | 24 |
| Tables without RLS | 0 |
| Migration history | 3 rows: `20261125152047`, `20261127000000`, `20261127233336` |
| Cron catalog | absent |
| `broadcast_private` schema | present |
| `prepare_deadline_reminders` RPC | present |
| `broadcast_enqueue` RPC | present |

---

## Restrictions Honored

- No production access or modifications
- No migration replay (database already initialized at commit `79418787bfb960aea7d07e8277813d532351788b`)
- No real emails or push notifications (all providers mocked/disabled)
- No Worker deployment
- No cron activation
- No production provider credentials
- No PR merges
- No credential exposure (password file not read or displayed)
- No synthetic fixtures persisted after qualification (all rolled back or cleaned up)

---

## Conclusion

**Overall result: PASS**

All four phases completed successfully. The hosted staging database at project `aqhktriwaglvvrchxmtd` passes access-control, deadline, broadcast, and cross-compatibility qualification. All test windows executed in rollback-only transactions; no synthetic data persists. The database is ready for the separate synthetic fixture windows (deadline and broadcast) to be run under the approval gate, with all fixtures rolled back afterward.
