# Supported connected API

`src.main:app` mounts the account, Google login, compatibility and v2 battle routes. Local development can use a disposable loopback MySQL instance. The shared profile requires the reviewed migration. [Shared storage](SHARED_STORAGE.md)

`Users` and `Currency` follow Mihai’s model. Signup requires a DOB stored privately in `Users.Dob`. Existing accounts can still have NULL there. Authentication currently uses `DemoSessions` for revocable JWTs and `DemoGoogleIdentities` for Google account links. `DemoBattles` and `DemoActions` are legacy tables that the shared migration still creates and checks. The mounted v2 battle router keeps active turns in memory and reads the team’s stage and party data.

Account registration bodies reject extra fields. Errors use `detail`; validation errors return field names/messages without submitted values. Signed JWT bearer access tokens expire after 15 minutes and remain revocable through the session table. See [AUTHENTICATION.md](AUTHENTICATION.md) for the exact stack, Google setup and current verification limits. Local HTTP is allowed only on loopback; remote use needs HTTPS.

| Method/path | Request | Result |
| --- | --- | --- |
| GET /health | None | Configured database readiness; shared profile also requires migration marker |
| POST /accounts | email, display_name (1–255 trimmed chars), password (1–128 chars), required dob (YYYY-MM-DD) | 201 account; 409 duplicate username/email |
| POST /sessions | name (username), password | access_token, token_type, expires_in |
| POST /login | name (username), password | Same JWT session plus id; ambiguous names rejected |
| POST /signup | name, email, password, required dob | Same validation/result as /accounts |
| GET /auth/google/status | None | Whether Google credentials are configured; does not start a sign-in or validate with Google |
| POST /auth/google/start | None | Browser authorization URL, flow_id, poll_secret, expires_in |
| GET /auth/google/callback | Google code/state (browser only) | Fixed return-to-game page; never returns JWT in URL/HTML |
| POST /auth/google/poll | flow_id, poll_secret | pending, registration_required with suggested display_name, or authenticated with JWT |
| POST /auth/google/register | flow_id, poll_secret, display_name, required dob | authenticated with JWT for a new verified Google identity |
| POST /auth/google/cancel | flow_id, poll_secret | 204; pending flow invalidated |
| DELETE /sessions/current | Bearer | 204; session revoked |
| GET /me | Bearer | Own account, balances, items, units, game pass, `needs_dob`, `can_access_shop`, `can_summon`, and `earned_gems`. DOB stays private. |
| GET /me/dob | Bearer | Settings reads the signed-in player's saved date or null. The response uses Cache-Control no-store. |
| PATCH /me/dob | Bearer and required dob (YYYY-MM-DD) | Save a missing DOB once. Returns updated profile, 409 if already saved, 422 for invalid input and 401 for an expired or missing session. |
| PATCH /me/currency | Bearer and transaction | Under-18 and unknown-age accounts get 403 on shop operations. Owned coin purses redeem for their catalog value in free coins. |
| POST /me/summon | Bearer and pull count (1 or 12) | A saved DOB enables summons. Spend earned_gems first. Only adults may cover the remainder with paid gems. Insufficient eligible gems return 409. |
| PATCH /me | Bearer; display_name | Updated account |
| GET /currency | Bearer; optional u_id must equal session account | free and paid balances |
| POST /battles/init | Bearer and stage_id | Starts a v2 encounter with the player’s team and returns its seed and state. |

The default launcher and client use loopback port **8000**. Signup, Settings rename and Google registration serialize username writes with a database advisory lock and reject duplicate names under the database collation. No unique-name DDL is added; direct SQL writers must honor the same policy. Existing ambiguous names cannot log in. `/account/inventory`, `/account/units` and `/unit` remain explicit 501 placeholders.

The retired currency write route returns 404. Clients can read their saved balance through authenticated profile and currency routes.

## Game Pass and inventory

An eligible first acquisition through `PATCH /me/currency` persists ownership and five Health Fruits in one MySQL transaction. The response includes `gamepass_reward` with the item ID, name and count. A repeat returns a null reward. Payment is simulated.

## Battles

Godot obtains the stage, three party members and seed from `POST /battles/init`, calculates a turn through the [local calculator](../frontend/python/README.md), then submits it to `POST /battles/submit_turn`. The mounted v2 router keeps active turns in API memory. The older saved-encounter router and its replay tables belong to an earlier implementation.
