# Shared Users/Currency integration

The supported API is `src.main:app` on default port 8000. Its connected account and combat contract is in `DEMO_API.md`. The old `src.accounts` implementation remains testable but is not mounted into this API.

## Before applying the additive migration

1. Record the existing schema, trigger definition, row counts and a private backup. Verify the restore procedure on a disposable MySQL 8.4 instance.
2. Rehearse against that disposable clone, including existing rows and the actual Users/Currency trigger. Never run the local schema initializer against Aiven.
3. Run the migration preflight without `--apply`, using a private administrator environment:

```sh
python migrate_shared.py --env-file /private/path/migration.env
```

The preflight checks the required Users/Currency columns, missing/blank email values, normalized duplicate email groups, and the existing AFTER INSERT trigger. Resolve ambiguous existing identity data deliberately. The tool prints DDL, not player records or credentials.

4. After reviewing the dry run, apply to the explicitly confirmed database:

```sh
python migrate_shared.py --env-file /private/path/migration.env --apply --confirm-database EXACT_DATABASE_NAME
```

The tool adds nullable `Users.Dob` if absent, a unique normalized-email index, `DemoSessions`, `DemoBattles`, `DemoActions`, `DemoGoogleIdentities`, and `FinalExodusSchemaMigrations`. Existing IDs, balances, catalog, ownership rows, passwords and the Users/Currency trigger are preserved. Existing persistence tables must have compatible columns; a readiness check runs before recording `shared-users-v1`.

MySQL DDL auto-commits. A failed migration may leave already-created additive objects; inspect the failure and rerun after correction. The tool is idempotent for compatible schemas; it never drops/recreates Users, Currency, their trigger, or existing data. Do not treat transaction rollback as a complete DDL rollback.

## Existing accounts and authentication

New registration uses the team’s email/username/password form and an Argon2 verifier. New signups require a birthday. An existing account can retain NULL until its owner saves one. Existing raw or unsupported password formats remain untouched by migration and are rejected by secure login. An account owner must complete a verified password reset before using such an account. This integration does not implement a public recovery feature or automatic account linking. Never log password values during compatibility checks.

Case-normalized duplicate emails must be resolved before applying the unique index. Both password-login routes identify an unambiguous `Users.name`; email is not a login alias. API signup, profile rename and Google registration check name availability under the database collation while holding a database-wide advisory lock. Existing duplicate names are rejected at login rather than selecting an arbitrary account. No new unique-name DDL is applied: direct SQL writers must follow this policy, and existing duplicates require deliberate resolution. A Settings name change also changes the username for the next login. A matching Google email does not automatically link an existing password account.

## Application configuration and privileges

Use a separate private application environment with `FINAL_EXODUS_STORAGE_PROFILE=shared-users-v1`, the reviewed database name, a random JWT key of at least 43 characters, and verified TLS settings. Save the project CA as `backend/certs/ca.pem` or use the optional `FINAL_EXODUS_DB_SSL_CA` override. The database client verifies the certificate and hostname for remote connections. No application or Godot configuration should contain administrator credentials.

The API reads account, currency, item, ownership and character tables. It updates the signed-in user's DOB and pass flag, reads catalog item 11 and inserts or increments `I_owned` on the first Game Pass purchase. Summons update `Currency` and inventory. Redeeming the last owned purse deletes its inventory row. Sessions require insert and delete on `DemoSessions`. Google registration requires insert on `DemoGoogleIdentities`.

The original shared grants cover the older account and saved-battle implementation. Before a shared playtest, verify the current runtime grants, the Health Fruit catalog row, a unique inventory key on `(u_id,i_id)` and support for the `earned_gems` currency type. The fixture seeder and database tests target local MySQL.

The trigger creates the two zero-balance rows on signup. The shop uses authenticated `PATCH /me/currency`. The retired `POST /currency/update` remains unavailable.

## Acceptance after migration

Verify the migrated accounts and trigger, then run the [feature walkthrough](DOB_SHOP_ACCESS.md) with a designated shared test identity. Record shared results separately from the local suite.

Aiven MySQL access and API hosting are separate. Each teammate may run the API locally against the shared database; a remotely hosted API instead requires HTTPS, callback configuration and reviewed worker/rate-limit behavior. Google uses a registered loopback callback on the local API listener port (8000 by default). See AUTHENTICATION.md.
