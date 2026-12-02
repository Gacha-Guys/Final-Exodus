# Authentication

The connected demo uses **FastAPI + MySQL + Argon2 + JWT**, with optional **Google sign-in (OAuth 2.0 / OpenID Connect)**. The game uses `src.main:app`. Storage may use the isolated local profile or explicitly migrated shared Users/Currency profile.

| Component | Responsibility |
| --- | --- |
| Argon2 through pwdlib | Stores password hashes. Passwords are never stored in plaintext or included in tokens. |
| JWT through PyJWT | Signs a 15-minute API access token after password or Google login. |
| DemoSessions | Stores the token's SHA-256 fingerprint so logout revokes access immediately. |
| Google OpenID Connect | Verifies a Google identity before the API issues its own JWT. Google tokens are not game access tokens. |
| DemoGoogleIdentities | Maps Google's stable subject identifier to a Users row. |

Argon2 and JWT serve different purposes. Argon2 remains when JWT replaces the previous opaque session token. This is also the combination shown in [FastAPI's JWT tutorial](https://fastapi.tiangolo.com/tutorial/security/oauth2-jwt/).

## Username/password login

Register with the existing form, then log in with the username stored in `Users.name` and your password. Email is collected at signup and is not a password-login alias. Both `/sessions` and `/login` accept `{name, password}`. Leading/trailing username spaces are trimmed; an ambiguous duplicate name is rejected rather than choosing an account. Signup requires DOB and rejects duplicate usernames or emails. Username writes through signup, Settings and Google registration share an advisory lock; direct SQL writers must follow the same policy because no unique-name database index is added. In the main hub, open **Settings**, edit the username, and choose **Save username**. Use the new username the next time you sign in with a password. The response contract remains `access_token`, `token_type: bearer`, `expires_in`; the lifetime is now **900 seconds**. The client sends `Authorization: Bearer <JWT>` and keeps the token only in memory. Tokens require a valid HS256 signature, issuer, audience, subject, timestamps and token identifier, plus an unexpired database session. The API docs at `http://127.0.0.1:8000/docs` include a JWT Bearer authorization control.

Expired or revoked sessions return 401, clear client account/battle data, and return to login. There is no refresh token yet; log in again after 15 minutes. Account, birthday and inventory remain in MySQL. Old opaque sessions are rejected after this update. Existing Argon2 accounts continue to work; unsupported historical shared-password formats are preserved but require an owner-verified reset, as described in [SHARED_STORAGE.md](SHARED_STORAGE.md).

`setup_demo.py` generates a private signing key in ignored `backend/.env.demo`. Re-running setup adds the local Google identity table and a missing signing key without replacing existing account/battle records. Preserve this key across API restarts. Rotating it invalidates existing JWTs. Never put it in Godot or commit it.

## Verify a password session

Password signup returns **201** and creates a MySQL account. Login returns **200** and issues a 15-minute JWT. Godot immediately uses that JWT to fetch the signed-in profile from `GET /me`. In the game, sign up, log in, press **Start**, check your birthday in **Settings**, then **Sign out** and log in again.

To demonstrate revocation, the integration test logs in, reads the profile, signs out with `DELETE /sessions/current` (**204**) and repeats `GET /me` with the **same token** (**401**). Run it from the repository root after setting up the local MySQL demo. It creates its own test account and leaves your game session available.

```powershell
$env:FINAL_EXODUS_RUN_DB_TESTS = '1'
$env:FINAL_EXODUS_TEST_ENV_FILE = (Resolve-Path 'backend/.env.demo').Path
.\backend\.venv\Scripts\python.exe -m pytest -v backend/demo/test_demo_integration.py::test_login_name_logout_and_session_hash
```

## Enable Google on the local demo

**Local Google credentials are configured on Tyler’s Mac.** The `final-exodus` Cloud project has a Web application client and a test user. The downloaded credentials are stored privately outside Git, and the local server passes Google flow readiness checks. Tyler completed real Google sign-in and reached the hub. A read-only local database check confirms one saved Google identity/account, the supplied profile details and initial balances. A Google-specific battle/logout/relogin check is still pending; no battle was started during that first Google login. Fresh installations must complete the setup below.

This version uses a **Web application OAuth client owned by the Python backend**. The prior live Google result belongs to Tyler’s earlier local build; fresh installations need their own private configuration and an actual provider acceptance check. Godot opens the system browser and polls the backend with a separate private flow secret. The callback uses 127.0.0.1 and the local API listener’s port. A client-supplied host name never selects the redirect. This is deliberately a local integration; a hosted API, exported desktop client or mobile release needs its own redirect/client design and testing.

1. Open the [Google Auth Platform](https://console.cloud.google.com/auth/overview) in a Google Cloud project the team controls.
2. Configure the app name and support/developer contact. Choose the audience appropriate for the team's Google accounts. For an external app kept in Testing, add the intended review accounts as test users where required by that configuration.
3. Create an OAuth client with application type **Web application**. A service account or API key is not the correct credential.
4. Register `http://127.0.0.1:8000/auth/google/callback` for the default team setup. If using the earlier setup on port 8007, also register `http://127.0.0.1:8007/auth/google/callback`. Preserve the scheme, host, port and path. No JavaScript origin is used by Godot.
5. Save the client ID and secret privately, outside the repository. Add `FINAL_EXODUS_GOOGLE_CLIENT_ID` and `FINAL_EXODUS_GOOGLE_CLIENT_SECRET` to the ignored `backend/.env.demo`. Do not paste the secret in chat, source files or PRs. Keep that file readable only by its owner.
6. Install `backend/requirements-lock.txt` and run local setup if upgrading an earlier checkout. Start `Server.py --env-file .env.demo` on the default port 8000. If only port 8007 is registered, add `--port 8007` and start Godot with `FINAL_EXODUS_API_ORIGIN=http://127.0.0.1:8007`. The launcher disables access logging so authorization codes in callback queries are not logged.
7. Press F5. On a local API, the normal login shows the button when `GET /auth/google/status` returns `{"enabled": true}`. Password login remains usable when the provider is missing or the check fails. Choose **Continue with Google**, select an allowed Google account in the browser, then return to the game. A new Google user enters a display name, then chooses a month and day and enters a four-digit birth year. The Google password never enters the game.
8. Press Start, check rank and balances, then use Settings → Sign out and sign back in. Confirm the same account returns. Open Battle from the normal hub to verify battle recovery. Record this actual provider check separately from the simulated tests.

Google's [server flow setup](https://developers.google.com/identity/protocols/oauth2/web-server) and [OpenID Connect documentation](https://developers.google.com/identity/openid-connect/openid-connect) describe client registration and identity validation.

## Identity and flow rules

- Only `openid email profile` is requested. No Google Drive, calendar, offline access or Google refresh token is needed.
- The flow has a five-minute lifetime, random state, nonce and PKCE S256 challenge. The browser receives state; the separate polling secret stays with the game. Neither value replaces the JWT used for game requests.
- The backend exchanges the code with Google and uses `google-auth` to verify the ID token signature, audience, issuer and expiry. It also checks nonce, authorized party and verified email. Google access/ID tokens are discarded after verification.
- Existing Google identities resolve by Google's subject, even if the provider email changes. Matching an email to a password account does **not** link it automatically. Use that account's password; deliberate account linking is future work.
- Google-only accounts store an unusable password marker. They cannot log in with an invented default password. Password reset and adding a password are not implemented.
- Callback state and finished results are single-use; cancellation or expiry requires a fresh flow. Restarting the API clears in-progress Google flows, while issued sessions and saved account data persist in MySQL.
- Flow state and throttling are single-process and bounded. This is not a multi-worker/public-hosting implementation. Remote rollout also needs approved shared schema, credentials and HTTPS.

## Checks

Run the password, JWT, simulated Google, DOB and logout checks in [Testing](TESTING.md). For live consent, use a Google identity new to the selected game database. Register, sign out and choose that Google account again. Only the first registration asks for a game username and birthday.
