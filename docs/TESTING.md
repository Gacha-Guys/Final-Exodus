# Verification

## Account and Game Pass PR

Use the backend virtual environment, Godot 4.7.2 and a fresh [local MySQL database](LOCAL_DEMO.md). Run these commands from the repository root with the virtual environment active.

```sh
python -m pytest backend -q
export FINAL_EXODUS_RUN_DB_TESTS=1
export FINAL_EXODUS_TEST_ENV_FILE="$PWD/backend/.env.demo"
python -m pytest backend/demo/test_demo_auth.py backend/demo/test_compatibility_db.py backend/demo/test_shop_access_db.py backend/tests/test_shop_access.py -q
python -m pytest backend -q
```

In PowerShell set `$env:FINAL_EXODUS_RUN_DB_TESTS = '1'` and `$env:FINAL_EXODUS_TEST_ENV_FILE = (Resolve-Path 'backend/.env.demo').Path`.

The JWT and Google tests cover signed tokens, expiry, revocation, verified identities, registration, returning login, cancellation and email collisions. DOB and purchase tests cover age boundaries, competing writes, private Settings reads, earned-only summons, duplicate purchases and rollback.

## December 1 account verification

Tested on Windows with Python 3.12.14, MySQL 8.4.6 and Godot 4.7.2. The branch was compared with `5079706` on `Mihai-dev-the-second`.

| Check | Result |
| --- | --- |
| Focused account, registration, JWT, Google, DOB, currency and Game Pass suites | 120 passed plus 12 subtests. The scope excludes six tests for the retired battle router. |
| Full backend suite with local MySQL | 159 passed, 25 failed, 12 subtests passed. All 25 also failed on the base commit: 15 old gacha tests, four leveling tests and six old battle-route tests. The base had 34 failures. Updating the JWT regression to exercise current protected routes resolved nine. |
| Godot password / simulated Google | 19 password walkthrough checks and 20 Google checks passed, including returning login and sign-out. |
| Godot DOB and purchases | Eight signup checks, 17 returning-adult mouse checks at 480 × 854, 17 returning-minor simulated touch checks at 360 × 640, seven first-purchase checks and five earned-summon checks passed. |
| Persistence | Fresh local setup and repeat initialization preserved the fixtures. A second API process on the same MySQL database returned the same three user IDs, saved birthday, pass, five fruits and post-summon balances. |
| Manual evidence | The tester reported creating a live Google account and seeing the Game Pass reward in Items. Repeat Google consent, physical-phone input and shared Aiven writes were outside this formal run. |

## Godot walkthroughs

Start the main API for the password check. Set `FINAL_EXODUS_API_ORIGIN` to its loopback URL if you use a port other than 8000.

```sh
godot --headless --editor --path frontend --import
godot --headless --path frontend --script res://tests/team_restoration.gd -- --accounts-only
```

For simulated Google sign-in, start a fresh test API with `python backend/demo/google_ui_check.py --port 8013`. From another terminal:

```sh
FINAL_EXODUS_API_ORIGIN=http://127.0.0.1:8013 godot --headless --path frontend --script res://tests/google_sign_in.gd
```

That driver covers new registration, required DOB, returning login and online/offline sign-out. Live Google consent requires a registered callback. The [manual checklist](DOB_SHOP_ACCESS.md) covers mouse/touch DOB entry, the Game Pass and restricted summons.

## Shared migration and smoke checks

Follow SHARED_STORAGE.md: private backup, restore/rehearsal against actual schema, dry-run, explicitly confirmed additive migration, idempotence and preservation checks, then scoped-runtime account/battle checks with authorized disposable identities. Record shared checks separately from the guarded local suites. Aiven smoke checks do not prove a second teammate's machine or public API hosting.

## Historical registration script

`tests/integration_registration.py` still tests the historical `src.accounts` accounts/wallets module with explicitly supplied development credentials. It is excluded from ordinary discovery and is not the supported Users/Currency API acceptance test. Preserve its module/tests without running this old cleanup against the new shared schema.

## Historical results

Earlier saved-combat, gacha and shared-storage results apply to their original revisions. The [October validation record](review/VALIDATION.md) and [earlier PR notes](review/PR_DRAFTS.md) preserve that context.
