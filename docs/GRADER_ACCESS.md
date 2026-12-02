# Reviewer setup and game accounts

Choose the local demo for a repeatable account walkthrough. It creates the database credentials and JWT signing key on your machine. Choose the team’s Aiven database to use the existing shared players and progress.

## Start a local walkthrough

Install Godot 4.7.2 Standard, Python 3.12 or 3.14, and Docker with Compose. Start Docker. Extract the ZIP completely and open PowerShell in the folder containing `backend` and `frontend`. From a fresh checkout, run:

```powershell
cd backend
py -3.12 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements-lock.txt
.\.venv\Scripts\python.exe local_setup.py
.\.venv\Scripts\python.exe demo\seed_walkthrough.py
.\.venv\Scripts\python.exe Server.py --env-file .env.demo
```

If you installed Python 3.14, substitute `py -3.14`. At the seed prompt, choose a game password. All three newly created **local** players use it. Rerunning the seeder preserves existing accounts, passwords and progress. On macOS or Linux, use `python3 -m venv .venv` and `.venv/bin/python` for the subsequent commands, with forward slashes in paths.

Leave the server running. For battles, open a second terminal at the extracted project root and run `.\backend\.venv\Scripts\python.exe frontend\python\local.py` (macOS/Linux: `backend/.venv/bin/python frontend/python/local.py`). It listens on port 22567. A playable battle also needs a populated stage and a three-unit party. The local account fixtures supply an item catalog for the shop demo.

Import `frontend/project.godot` in Godot. Press **F5**, log in by username, then press **Start**. If the project cannot connect, open <http://127.0.0.1:8000/health> and check for `"status":"running"`. **F8**, then **F5**, restarts the client while the two Python processes keep running.

## Which player to use

| Username | First-use walkthrough | What persists |
| --- | --- | --- |
| AdultShop | Open Shop, simulate a Game Pass purchase, and check Items for five additional Health Fruits. | A second purchase cannot grant the reward again. |
| YoungPlayer | Enter the hub with Shop hidden. Summon is available with earned gems. The local fixture starts with 100 earned gems, enough for one single pull. The shared account was created with zero earned gems. | Paid gems cannot fund an under-18 summon. |
| ReturningPlayer | Start with a missing DOB. In the hub, choose a synthetic birthday and select **Save and continue**, or choose **Later** and open Settings. | Saving fills the DOB once. Later logins show the saved date in Settings. |

These usernames exist on the team’s Aiven database. For a private course submission, the team supplies the three shared game passwords in `GRADER-LOGINS.txt` with the submission. For the local demo, use the password entered in the seed step. Everyone connected to Aiven sees the same saved progress. Use local accounts to repeat first-time actions.

## Connect to the shared database

Ask the project owner for the application’s scoped MySQL credentials and the Aiven CA certificate. Follow the [backend setup](../backend/README.md) to install requirements, copy `backend/.env.example` to `backend/.env` and fill in these values.

| Setting | Value or purpose |
| --- | --- |
| `FINAL_EXODUS_DB_HOST`, `FINAL_EXODUS_DB_PORT` | MySQL hostname and port supplied by Aiven for the service. |
| `FINAL_EXODUS_DB_USER`, `FINAL_EXODUS_DB_PASSWORD` | Private MySQL username and password supplied to the API operator by the team. |
| `FINAL_EXODUS_DB`, `FINAL_EXODUS_STORAGE_PROFILE` | Use `Final-Exodus-Database` and `shared-users-v1`. |
| `backend/certs/ca.pem` | Project CA file used to verify the remote server certificate and hostname. |
| `FINAL_EXODUS_JWT_SECRET` | Private signing key of at least 43 characters. Generate one with `python -c "import secrets; print(secrets.token_urlsafe(48))"` and keep it across API restarts. |
| `FINAL_EXODUS_GOOGLE_CLIENT_ID`, `FINAL_EXODUS_GOOGLE_CLIENT_SECRET` | Optional Web application OAuth credentials from Google Cloud. Set them in the environment file loaded by this API. Register its exact callback, normally `http://127.0.0.1:8000/auth/google/callback`. |

From `backend/`, run `.\.venv\Scripts\python.exe check_connection.py --env-file .env` and then `.\.venv\Scripts\python.exe Server.py --env-file .env`. Launch the same Godot project on port 8000. Password signup and login work without Google configuration. See [Google sign-in](AUTHENTICATION.md#enable-google-on-the-local-demo) for a callback on another port.

Godot sends HTTP requests to the locally running FastAPI server. FastAPI connects directly to Aiven MySQL over verified TLS and uses SQL to read and update game data. Players enter a game username and password. The API issues a 15-minute JWT that Godot presents on protected requests. Signing out revokes the session.
