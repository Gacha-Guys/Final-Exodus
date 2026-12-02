# DOB and Game Pass walkthrough

For a course review, see [reviewer setup and game accounts](GRADER_ACCESS.md) for both database options. The table below describes freshly seeded **local** accounts. The shared Aiven `YoungPlayer` was created with zero earned gems. Shared birthdays and Game Pass purchases persist across reviewers.

Use Godot 4.7.2 and the local FastAPI server with a disposable MySQL database. Start with the [local setup guide](LOCAL_DEMO.md). From `backend/`, run `python demo/seed_walkthrough.py` with the backend virtual environment active. Choose a test password at the prompt. The command creates missing fixtures and preserves existing matches, including their passwords, DOB, balances and inventory.

| Seeded account | Starting state | What to demonstrate |
| --- | --- | --- |
| ReturningPlayer | Missing DOB, 500 coins, 500 paid gems | Sign in and choose Later. Open Settings, add a synthetic birthday, then select **Save and continue**. Reopen Settings after another login. The date is readable and locked. |
| YoungPlayer | DOB 2016-01-01, 500 coins, 500 paid gems, 100 earned gems | Shop is hidden. One single summon spends the 100 earned gems. A second single summon is blocked with all 500 paid gems intact. |
| AdultShop | DOB 2000-01-01, 500 coins, 500 paid gems, no pass | Open Shop, buy the pass and check Items for five Health Fruits. Sign out and back in. The card shows **Owned** and the five fruits remain. |

For a first-time account, use the ordinary signup form. Try a blank or future birthday before selecting a valid date. New accounts start with zero balances. For Google, use an identity new to this database, pick a game username and birthday, sign out and select the same Google identity again. The second login should return to that username without repeating registration. See [Google setup](AUTHENTICATION.md).

## What to show in the code

1. **Registration and login.** Password signup hashes the password. Google verifies an identity and links its subject to the game's user ID. Both login paths issue a JWT and store its fingerprint in `DemoSessions`. Signing out revokes it.
2. **DOB and permissions.** `account_routes.py` reads `Users.Dob` and sends `needs_dob`, `can_access_shop` and `can_summon` through `GET /me`. The same profile includes Mihai's owned units. Only the signed-in player's Settings request, `GET /me/dob`, returns the date. `PATCH /me/dob` writes only when the stored date is NULL.
3. **Age checks.** FastAPI uses the UTC date. Shop opens on the 18th birthday, including March 1 for a February 29 birthday in a non-leap year. The server checks eligibility again when processing a shop request. A player with a saved DOB can use earned gems for summons.
4. **Game Pass.** A successful first purchase sets `Users.gamepass` and adds five units of catalog item 11 in `I_owned` in one transaction. A repeat request skips the grant. If the catalog item is missing, both changes roll back. Purchases in this build are simulated.

For the individual contribution walkthrough, connect the earlier [registration foundation](https://github.com/Gacha-Guys/Final-Exodus/pull/4), [account integration](https://github.com/Gacha-Guys/Final-Exodus/pull/19) and [Google sign-in](https://github.com/Gacha-Guys/Final-Exodus/pull/25) to this DOB and Game Pass change. Credit Mihai for the units in the profile and Riley for the original shop controls.

## Where the data lives

[The fixture seeder](../backend/demo/seed_walkthrough.py) creates ordinary MySQL user rows with hashed passwords. The insert trigger creates the free and paid balance rows. The seeder funds those rows and adds an earned-gem row for YoungPlayer. Godot holds its session token in memory. Restarting Godot or FastAPI and signing in again reads the same accounts as long as the same database is used. Replacing a disposable database replaces its rows. Use a fresh local database for a clean rerun of all three cases.

[Verification commands and results](TESTING.md)
