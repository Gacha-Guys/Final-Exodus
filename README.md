# Final Exodus — Cydia Studios

Shared Godot game project for Intro to Software Engineering.

**Reviewing the project?** Start with [reviewer setup and game accounts](docs/GRADER_ACCESS.md) for a runnable local demo or the three shared test players.

## Run the team build

For a playtest with accounts and battles, keep **two Python processes** running from the same checkout as Godot: `backend/Server.py` for the game API and `frontend/python/local.py` for battle turns. The [launch guide](docs/LOCAL_DEMO.md#start-the-game-on-windows) includes the commands, ports and restart steps. On the prepared walkthrough PC, use the [one-command launcher](docs/LOCAL_DEMO.md#reopen-the-prepared-windows-walkthrough).

Use **Godot 4.7.2 standard** and **Python 3.12 or 3.14**. Follow the [backend guide](backend/README.md) to get the team’s Aiven access and configure private `backend/.env` settings. Aiven hosts the shared database, so this path does not require Docker. From `backend/`:

```sh
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements-lock.txt
.venv/bin/python Server.py
```

On Windows use `.venv\Scripts\python.exe`. Open `frontend/project.godot` in Godot and press Play. `Server.py` defaults to `.env` and API port **8000**, matching the client. Register with email, username, password and a valid date of birth, then sign in with your username and password. Login closes the popup; press **Start** to enter the team hub. Guest Start still opens the hub preview.

The [shared-storage guide](docs/SHARED_STORAGE.md) covers the reviewed migration and application privileges. Each developer still runs the API locally unless a shared HTTPS API is deployed. Credentials stay server-side.

For an **optional isolated local development database**, install Docker and follow [LOCAL_DEMO.md](docs/LOCAL_DEMO.md). After installing the Python requirements, run these from `backend/`:

```sh
.venv/bin/python local_setup.py
.venv/bin/python Server.py --env-file .env.demo
```

This creates a separate MySQL 8.4 instance on loopback port 3308 with private ignored credentials; it does not replace the team’s shared Aiven configuration.

For Google login on F5, follow the [local callback setup](docs/AUTHENTICATION.md). Press Start after login; choose Settings in the hub to sign out.

## What to try

- **Accounts.** Register, sign in and press **Start**. Settings shows the signed-in player's saved birthday and lets them change their username or sign out. Password and Google sign-in both issue revocable 15-minute game sessions.
- **Shop and summons.** Adults can simulate a Game Pass purchase. The first purchase grants five Health Fruits. Players under 18 can summon with earned gems. Follow the [three-account walkthrough](docs/DOB_SHOP_ACCESS.md) for the returning-player prompt and age checks.
- **Battles.** Start the [local turn calculator](frontend/python/README.md) and enter a stage through Story. The main API needs that stage and a party of three in MySQL. The local account fixtures cover the shop and inventory.

## Project layout and verification

- `frontend/`: Godot scenes, assets, scripts and UI regression drivers. See the [maintainer guide](docs/MAINTAINER_GUIDE.md) for the account and gameplay entry points.
- `backend/`: supported `src.main:app`, setup/migration tools, preserved tests and new gacha/leveling/auth regressions.
- `docs/`: [setup](docs/SETUP.md), [walkthrough](docs/LOCAL_DEMO.md), [API contract](docs/DEMO_API.md), [authentication](docs/AUTHENTICATION.md), [testing](docs/TESTING.md), and [shared storage](docs/SHARED_STORAGE.md).

The historical registration module remains testable; it is not an alternate public account database. Original sync-test scene and all four individual team check-ins remain available. Use branches and reviewed PRs; preserve authorship and never put private environment files or generated Godot caches in Git.

See the [backend guide](backend/README.md) for launch and compatibility details. The [historical registration contract](docs/ACCOUNTS.md) and [earlier review proposal and evidence](docs/review/PR_DRAFTS.md) remain available for provenance.
