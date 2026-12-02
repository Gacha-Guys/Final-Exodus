# Maintaining Final Exodus

Use Godot 4.7.2 Standard and open [frontend/project.godot](../frontend/project.godot). **Run Project** starts at the title screen. Open [the onboarding scene](../frontend/tests/fixtures/sync_test.tscn) with **Run Current Scene** to check your editor and team check-ins. Follow [setup](SETUP.md) to run both the game and API.

## Where to make a change

| Change | Start here |
| --- | --- |
| Title, login, or signup layout | [Account scenes](../frontend/scenes/account/). The title scene opens the login and signup popups. Edit the matching `.tscn` for layout or the adjacent `.gd` for behavior. |
| Username login or Google button visibility | [modular_login_screen.gd](../frontend/scenes/account/modular_login_screen.gd). Both sign-in methods ultimately call `accept_session()`. Google visibility comes from `GET /auth/google/status`. |
| Google browser flow | [google_sign_in.gd](../frontend/scenes/account/google_sign_in.gd) starts, polls, and cancels the flow. Edit the layout in [google_sign_in_dialog.tscn](../frontend/scenes/account/google_sign_in_dialog.tscn). [google_auth.py](../backend/src/google_auth.py) handles the callback and account linking. |
| Hub and account settings | [hub.gd](../frontend/scenes/hub/hub.gd) uses profile flags for Shop, Summon and the returning-player prompt. [hub_popup.gd](../frontend/scenes/hub/hub_popup.gd) handles Settings, the private birthday read, rename and logout. |
| Game Pass | [shopbutton.gd](../frontend/ui/scripts/shopbutton.gd) requests the purchase. [account_routes.py](../backend/src/account_routes.py) enforces age and first acquisition. [rewards.py](../backend/src/rewards.py) adds the fixed inventory grant. |
| Battles | [chapter.gd](../frontend/scenes/story/scripts/chapter.gd) selects the stage. [battle_controller.gd](../frontend/scenes/battlev2/battle_controller.gd) coordinates the local calculator and [battle_routes_v2.py](../backend/src/battle_routes_v2.py). |
| API routes or storage | [Server.py](../backend/Server.py) launches FastAPI. [account_routes.py](../backend/src/account_routes.py) handles profiles and sessions, and [game_store.py](../backend/src/game_store.py) provides database transactions. [API contract](DEMO_API.md). |

## Trace the normal game flow

1. The title opens login. Username login calls `POST /sessions`. After either sign-in method returns a token, `accept_session()` fetches `GET /me` and closes the popup. Press **Start** to open the hub.
2. The hub reads eligibility from the profile. Settings can save a missing birthday once and display a saved birthday read-only.
3. Buying a Game Pass refreshes ownership and inventory. Follow the [account walkthrough](DOB_SHOP_ACCESS.md).
4. For combat, run the [turn calculator](../frontend/python/README.md) and select a populated stage through Story.

## Debug and verify a change

- **Login cannot connect.** Open `http://127.0.0.1:8000/health` with the backend running. If your API uses a different port, set `FINAL_EXODUS_API_ORIGIN` before launching Godot. If health fails, check the backend terminal and DB settings first.
- **Google button is missing.** Open `/auth/google/status` on the local API. Check [callback and credential setup](AUTHENTICATION.md) if it returns `enabled: false`. The simulated callback test and a real browser consent walkthrough validate different parts of the flow.
- **A scene fails after a file move.** Check `project.godot`, scene resource paths, script `preload()` calls, and `change_scene_to_file()` paths. Move each `.gd.uid` with its script and run a clean Godot import.
- **Battle buttons stay disabled.** Check the stage, the three members of the account's party, the main API and the calculator on port 22567.
- **Verify an account change.** Run the focused FastAPI/MySQL and Godot checks in [Testing](TESTING.md).
