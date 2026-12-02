# Local development and connected walkthrough

Use Godot 4.7.2 standard. Godot sends account requests to FastAPI on port 8000 by default. FastAPI stores accounts in MySQL. Battles also call `frontend/python/local.py` on port 22567 to calculate turns.

## Reopen the prepared Windows walkthrough

On the demo PC, run this in PowerShell from any folder:

```powershell
& "$env:LOCALAPPDATA\FinalExodus\Review\AccountWalkthrough\Play full game.ps1"
```

The launcher opens the **Final Exodus - Full Game (8007)** window from the combined checkout. It runs these steps:

1. `full_game.py prepare` starts or reuses persistent local MySQL on port **33317**, applies the local schema and seeds missing walkthrough accounts. `prepare_training.py` supplies Chapter 1's training opponent and party.
2. The launcher starts the game API (`backend/Server.py`) on **8007** and the calculator (`frontend/python/local.py`) on **22567** if needed. It checks that both APIs expose their expected routes.
3. It sets `FINAL_EXODUS_API_ORIGIN=http://127.0.0.1:8007` and opens Godot at the login screen. Closing the game and rerunning the launcher preserves saved DOB, inventory and Game Pass ownership.

The PowerShell launcher and its training fixtures are installed locally on that PC. For another machine, follow the manual workflow below.

## Fresh setup

Install Docker, Python and Godot. From `backend/`:

```sh
python3 -m venv .venv
.venv/bin/python -m pip install -r requirements-lock.txt
.venv/bin/python local_setup.py
```

On Windows, use `py -3.12 -m venv .venv` and replace `.venv/bin/python` with `.\.venv\Scripts\python.exe`.

`local_setup.py` generates private `.env.mysql-local`, starts project `final-exodus-local` with MySQL 8.4 on `127.0.0.1:3308`, and initializes only `final_exodus_tyler_demo` with a scoped application user. Both environment files are ignored; retain them for repeat runs. The database uses a persistent Docker volume. Re-running preserves accounts and battles. Do not delete its volume to troubleshoot a login.

For an existing local MySQL installation, use `setup_demo.py --admin-env /private/local-admin.env --port YOUR_PORT`; the input contains `FINAL_EXODUS_ROOT_PASSWORD`. It refuses mismatched existing configuration. This initializer must never be used against Aiven.

For Aiven, start `Server.py --env-file /private/aiven-game-api.env` after the additive migration and scoped credentials are verified. The app environment deliberately selects `shared-users-v1`. Database hosting and a remotely hosted HTTPS API are separate. See SHARED_STORAGE.md.

## Start the game on Windows

Open two PowerShell terminals at the **same repository checkout** as `frontend/project.godot`. Keep both running during play. In terminal 1 choose the command for your database.

```powershell
# Terminal 1 — start the local database and the account/game API
cd backend
.\.venv\Scripts\python.exe local_setup.py
.\.venv\Scripts\python.exe Server.py --env-file .env.demo
```

If you use the team's populated Aiven database, configure `backend/.env` using the [backend guide](../backend/README.md). In terminal 1 run `cd backend`, then `.\.venv\Scripts\python.exe Server.py --env-file .env`. Both database options use the calculator in terminal 2.

```powershell
# Terminal 2 — battle turn calculator
.\backend\.venv\Scripts\python.exe frontend\python\local.py
```

In Godot, import `frontend/project.godot` and press **F5**. For a client-only restart, press **F8**, then **F5**. After pulling Python changes, stop the affected Python process with **Ctrl+C** in its terminal and rerun its command.

For a walkthrough that includes Google, use the same API and database for password login, Google, DOB and Game Pass. If your registered Google callback uses port 8007, add `--port 8007` to the Server.py command above and start Godot from a third PowerShell at the repository root. Substitute the path to your Godot executable if it is outside PATH.

```powershell
$env:FINAL_EXODUS_API_ORIGIN = 'http://127.0.0.1:8007'
godot --editor --path .\frontend
```

Before recording, check that `/auth/google/status` on that API returns `{"enabled":true}`, its `/docs` lists both GET and PATCH for `/me/dob`, and **Continue with Google** opens Google's account chooser. Godot hides the button when the API reports Google is disabled. A redirect mismatch means the callback URL needs to match the one registered for that OAuth client. [Google setup](AUTHENTICATION.md#enable-google-on-the-local-demo)

## Verify the game and calculator

In PowerShell, use the port your Godot client is targeting (`8007` on the walkthrough PC, `8000` by default):

```powershell
$api = 'http://127.0.0.1:8007'
(Invoke-RestMethod "$api/health").status
(Invoke-RestMethod 'http://127.0.0.1:22567/openapi.json').paths.'/calculate'.post.operationId
```

The first command should print `running` after FastAPI reads MySQL. The second should print the calculator's operation ID. To test the whole path, sign in with a three-unit party, choose **Start → Story → Chapter 1**, advance to the first battle and select one move per unit. A completed turn changes HP and either enables the next moves or ends the battle. If initialization says **Stage not found** or **Party must have 3 units**, check the game database. If the stage opens but the calculator check fails, restart terminal 2.

## Account and shop walkthrough

For a new password account, choose **Sign up**, enter account details and DOB, then log in with the username. Press **Start**, open **Settings**, check the saved DOB, sign out and log in again. The [JWT check](AUTHENTICATION.md#verify-a-password-session) demonstrates how the server revokes access.

For the three preconfigured accounts, run `python demo/seed_walkthrough.py` from `backend/` with its virtual environment active. Follow the [three-account walkthrough](DOB_SHOP_ACCESS.md) for ReturningPlayer, YoungPlayer and AdultShop. The local schema includes a small item catalog for purchase tests.

For battles, run the [turn calculator](../frontend/python/README.md). A separate populated stage and a three-unit party are required. For a live Google walkthrough, register the callback matching your API port. [Authentication](AUTHENTICATION.md) · [Testing](TESTING.md)
