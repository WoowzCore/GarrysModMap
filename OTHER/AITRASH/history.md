# HISTORY

## 2026-12-16

- Fixed six unmarked bugs from `OTHER/IDEAS.md` across 7 files (+87/-12):
  1. Props in walls were left unfrozen: `Core.MovePropSafely` now trace-hulls the destination and freezes `StartSolid` props; `spawnentity.lua` `PlaceEntity` freezes stuck props instead of deleting them ("still life wall prop" behavior).
  2. Two flashlights at once on the Unity map: `PlayerSwitchFlashlight` blocks only system-on, `PlayerInitialSpawn` resets the NW2 custom flag, and a 1 Hz client Think kills a leftover system flashlight via `SetFlashlightEnabled(false)` (pcall) with `impulse 100` fallback.
  3. Teleport anomaly broke lighting and stuffed props into walls: `ClearLightingAnchor` moved after `SetPos` (inside `timer.Simple(0)`); `TeleportPlayerVariant` fires `SetLightingOrigin ""` next tick.
  4. Java HUD missing on first frame / random maps: `hud.lua` `ResolveActiveHUD()` now runs once at file load instead of waiting for the first 0.1 s Think.
  5. Crybird `invalid UTF-8 code` crash: `TruncateText` wraps `utf8.codes` in `pcall`, falls back to `string.sub`.
  6. Sphere `SetVelocity (Vector expected, got nil)`: `OnRemove` uses `self.ZeroVelocity or Vector(0,0,0)`.
- Verification: `luajit loadfile` OK on all 7 files; `git diff --check` exit `0`.
- `OTHER/AITRASH/state/CURRENT.md` updated with a BUGFIX PASS section and new open risks (SetFlashlightEnabled availability, player lighting-origin reset).

## 2026-12-17

- Follow-up on bug 2 (two flashlights). User confirmed: happens on ANY map,
  both an engine light AND the Goofy `ProjectedTexture` are visible at once,
  and it is NOT caused by the Unity map (user reverted all Unity changes) and
  NOT by Java (its whole runtime is gated on `GMM.Maps.WoowzCoreJava` at
  `map_woowzcore_java.lua:907`, so it cannot affect other maps).
- Real root cause: the engine flashlight in GMod is client-authoritative.
  When the player presses F the client predicts the engine flashlight ON,
  then the Goofy server hook sends its net message and the client ALSO draws
  its `ProjectedTexture`. `Ply:Flashlight(false)` on the server does not roll
  back the client prediction, so both lights stay on.
- Fix (main addon only): client `Think` hook `gmm_Core_GoofyFlashSettle`
  (`lua/gmm/client/utilities_core.lua`) sends net message `gmm_flashkill`
  to the server whenever `GMM.Extra.HelpMe` + convar `goofy_flashlight` = 1
  and `Ply:FlashlightIsOn()`; the server handler
  (`lua/gmm/bootstrap_server.lua`) calls `Ply:AllowFlashlight(true)` +
  `Ply:Flashlight(false)` (with the Goofy `__GMM_SuppressFlashHook` flag so
  the Goofy light is not toggled), killing only the engine flashlight.
- IMPORTANT: the earlier approach used `Ply:SetFlashlightEnabled(false)`,
  but that method DOES NOT EXIST in Garry's Mod (only `Player:Flashlight`,
  `Player:AllowFlashlight`, `Player:FlashlightIsOn`, `Player:SetFlashlightColor`).
  The `pcall` silently did nothing. The net-based kill is the real fix.
- `luajit loadfile` OK; `git diff --check` exit 0; `utilities_core.lua` pure
  CRLF, `bootstrap_server.lua` pure CRLF.

## 2026-12-12

- Re-read `OTHER/AGENTS.md` (new AITRASH protocol).
- Removed `PreDrawViewModel` playback freeze hook from `map_woowzcore_java.lua`.
- Camera mode no longer gives empty hands; active weapon is captured before `ApplyPlayerNormal` and reselected after.
- Cloned `weapon_base` with `table.Copy` before registering `gmm_empty_hands` to avoid mutating the shared base table.
- Added infinite camera ammo: clip 1/2 refill and 9999 reserve ammo each server tick; client blocks `+reload`.
- Added `GMM.Java.ForgetNpcEnemy` and periodic enemy-memory clearing in camera mode.
- Added `PlayerSpawnedProp` repositioning: missed trace -> spawn 96 units in front of the camera.
- Bound `t` to `gmm_woowzcore_changeplayerstate` on client init when safe.
- Simplified `SyncViewModelFOV` to the inverse compensation only; removed `ViewModelFOVMode` and the `world` branch.
- Updated API docs in the target file.
- `luajit loadfile`: `SYNTAX_OK`; CRLF/BOM preserved; 2086 lines.
- Fingerprint: `16A78A2EC0AF20619EDF02176346BEE01B0CD73DB2740C9866B1CCF027176F5F`.

### Follow-up batch

- `bind` through `RunConsoleCommand` is blocked by GMod; removed the `InitPostEntity` rebind.
- Added physical `t` polling in a `Think` hook with edge detection and GUI/console/chat guards, matching the existing HOME reset and `debug.lua` F3 pattern.
- Blocked the default `impulse 201` spray in `PlayerBindPress` so `t` only toggles the mode.
- Fixed the runtime error `attempt to call method 'GetClip1'`: the API is `Weapon:Clip1()` / `Weapon:Clip2()`, not `GetClip1`.
- Re-added the view model animation freeze, but the hook now forces the `idle` sequence and sets playback rate `0`, so fire and reload animations never play without leaving the physgun stuck on its deploy pose.
- Playback rate is restored to `1` in normal mode.
- Reworked the camera prop spawn: it now compares the final prop position to the camera eye with `DistToSqr` and moves anything beyond `512` units to `Eye + Forward * clamp(radius + 48, 64, 192)`, so a skybox hit also counts as "nothing in front".
- `luajit loadfile`: `SYNTAX_OK`; CRLF/BOM preserved; 2150 lines.
- Fingerprint: `E1D5EE02209ACA47E1D18F82C8B634DE9BA90F28137C65946D58B2808C264FC5`.

### Fire delay + full animation freeze + port research

- Added `GMM.Java.CameraFireDelay = 0.05` and a shared `ClampCameraFire`: camera mode clamps `Weapon:GetNextPrimaryFire()` and `GetNextSecondaryFire()` on the server tick and in the client `Think`, cutting weapon cooldowns to 50 ms.
- Root cause of "some weapons still animate": GMod runs `hook.Call("PreDrawViewModel")` first and then `GAMEMODE.PreDrawViewModel`, and the gamemode delegates to `SWEP:PreDrawViewModel`. A SWEP method could re-set the fire sequence after the addon hook.
- Added `GMM.Java.EnsureViewModelWrapper`: wraps `GAMEMODE.PreDrawViewModel`, calls the original first and then `FreezeCameraViewModel__`, so the idle freeze runs last. Preserves the original return value (viewmodel hiding).
- `FreezeCameraViewModel__` now resolves the idle sequence through `ACT_VM_IDLE` / `ACT_VM_IDLE_EMPTY` / `ACT_VM_IDLE_LOWERED` / `ACT_VM_FIDGET`, then `idle` / `Idle` / `IDLE` / `idle1` / `ref`; resets cycle, playback rate and gestures.
- `EnsureViewModelWrapper` is installed in `InitPostEntity` next to `EnsureHandsWrapper`.
- Downloaded and studied the old Java repo: `UIManager`, `TextScript`, `FontManager`, `PropManager`, `Camera`, `FirstScene`, `PhysicTestScene`, font and texture atlases.
- Wrote `OTHER/WOOWZCORE_JAVA_PORT_IDEAS.md` (Russian) with the P0/P1/P2 port plan, exact asset parameters, GMod implementation notes and open questions.
- `luajit loadfile`: `SYNTAX_OK`; CRLF/BOM preserved; 2266 lines.
- Fingerprint: `1AE8B8DABD2A09D0EF8BB389D125F08FFD56CDDCAF0F57E2653BB6C03564F391`.

### Java HUD + camera recoil removal

- Added `GMM.Java.ClearCameraRecoil(Ply)`: zeroes `ViewPunchAngles` whenever the player is in camera mode; called from `CreateMove`, the client camera `Think` and the server tick. Weapons no longer kick the camera view.
- Implemented the first WoowzCore Java HUD pass directly in `map_woowzcore_java.lua`:
  - 173-glyph bitmap font from `font.png` (32×8 grid, 64×64 cells), UTF-8 decoder, measure/draw helpers, per-glyph outline preserved by texture alpha;
  - 9-slice `windowgui.png` frame (left 80, top 128, bottom 88, fixed 80 px bar end, fixed 210 px button block, exact-height side borders);
  - title `Woowzcore 0.14.928 | Строка 6` and `FPS: N` (red below 20);
  - decorative `buttons.png` at `W-178S`, `W-109S`, `W-40S`;
  - real-time analog clock + `HH:MM` at the original 800×600 coordinates;
  - polygon compass placeholder at `(0.9W, 0.2H)`, rotated by view yaw.
- Corrected the font advance: original `TextScript` uses `Width * 2`, but the sprite mesh spans 2 units and is scaled by 0.5, so the effective advance is `Width * Size`. Verified against the original 800×600 screenshot: the title ends near the right end of the black bar.
- Materials now import the PNG with `Material(path, "smooth")`, read `$basetexture`, and build an `UnlitGeneric` material with alpha/vertex color flags; missing assets retry once per second.
- Copied `font.png`, `windowgui.png`, `buttons.png`, `test5.png` to the active `materials/woowz_map/.../woowzcore/java/` tree.
- Appended agreed decisions and HUD status to `OTHER/WOOWZCORE_JAVA_PORT_IDEAS.md`.
- Headless HUD smoke test (1920×1080, fake surface/material/player): `HUD_SMOKE_OK draw_calls=270`.
- `luajit loadfile`: `SYNTAX_OK`; `git diff --check` clean; CRLF/BOM preserved; 2967 lines.
- Fingerprint: `40FF1BF3205B7B11E072B7AFDFF6EB6CF90CF7CE7B7B736828AF7CF03A77B4FD`.

### HUD polish: point sampling, clock, compass model, border wrap

- HUD materials now use point sampling: `Material(Path, "noclamp point")` plus a unique `UnlitGeneric` from `CreateMaterial` with `$pointsamplemagfilter 1`, `$nomip 1`, `$nolod 1`. Pixels stay sharp at any resolution; the previous `smooth` import blurred them.
- Window title set to exactly `Woowzcore GMM EDITION`.
- Clock rewritten: `HH:MM` is drawn first and centered on the face at `(38*S, 562*S)` with size `12.5*S`; hands are `surface.DrawPoly` quads that start exactly at the center and are drawn on top. Original Java angles kept: hour `(h%12+m/60+s/3600)*30`, minute `(m+s/60)*6`, second `s*6`, direction `(sin, -cos)`.
- Compass replaced the polygon placeholder with the real model `models/woowz11/other/woowzcore_compass.mdl` (VVD geometry: length along local X, tip at `-22.36`). Rendered via `ClientsideModel` + `cam.Start3D` in its own viewport at `(0.9W, 0.2H)`, size `54*S`, FOV `20`, distance `44.72 * Focal / Size`. Camera yaw/pitch are applied as world-axis rotations (`-Yaw` about Z, `-Pitch` about Y) from base `Angle(0,0,0)`, matching `Compass.Transform.SetRotation(Camera.Rotation)` in `UIManager.Cycle`. Translucent pass forced with `render.SetBlend(0.999)` because `compass.vmt` has no `$translucent`; `render.SetLightingMode(2)` and full model lighting; viewport reset after `cam.End3D`; model removed on `ShutDown`.
- HUD pitch source added (`GMM.Java.CamState.RenderPitch` or `EyeAngles().p`).
- Seamless world wrap: `GMM.Java.WorldLimit = 15328`, `WorldWrapSpan = 30656`, `WrapWorldPosition` shifts origin by `±Span` in X/Y on `>= Limit` / `<= -Limit`, applied in `FinishMove` (server + client prediction) through `gmm_java_world_wrap`; non-normal and non-local clients are skipped. Props (`prop_*`) and NPCs (`npc_*`) outside `(±15328, ±15328)` are removed every 0.5 s by `gmm_java_world_cleanup`, so nothing duplicates on the opposite side.
- Compass MDL precached server-side so `ClientsideModel` resolves it.
- `OTHER/WOOWZCORE_JAVA_PORT_IDEAS.md` updated: real compass model, border wrap, title, point sampling.
- Verification: `luajit loadfile` → `SYNTAX_OK`; headless HUD smoke test → `HUD_SMOKE_OK draw_calls=230`; `git diff --check` exit `0`; 3084 lines, 97568 bytes, CRLF 3084/3084, UTF-8 BOM preserved.
- Fingerprint: `524CD1F6AF08F7F641A58708AB3ABF82282CE273F0F8E3A5646C4CBD35EFD411`.
- Open: compass orientation/signs and exact size are approximations from `preview.png`; border crossing still needs an in-engine check.

### Clock hands fix + VMF borders + scene asset request

- Root cause of the invisible clock hands: `surface.DrawPoly` drew nothing in-game. Replaced with `surface.DrawTexturedRectRotated`: the rect of `Width × Length` is centered at `Center + Dir * Length * 0.5`, with `Dir = (sin R, -cos R)`, so the hand still starts exactly at the clock center. Length/width are clamped to at least 2/1 px, and a hub circle is drawn last with `surface.DrawCircle`.
- Studied `maps/woowzcore_java.vmf`: 6 nodraw solids, the playable box is `-15328..15328` on X, Y and Z, shell thickness 32 (`15328..15360`). `WorldLimit = 15328` was already correct; documented the VMF source in the API block.
- World wrap rewritten as `WrapWorldPosition(Pos, WishX, WishY, Walking)`:
  - noclip camera: `±WorldWrapSpan` shift past `±WorldLimit` (guarded loop, max 4);
  - walk mode: the hull stops 16 units short of the wall, so the wrap triggers within `WorldWalkMargin = 24` of the shell only when the wish velocity points outward, and mirrors the coordinate (`X = -X`). This cannot re-trigger because the wish still points away from the destination wall.
  - `FinishMove` rebuilds the wish velocity from `Mv:GetAngles()`, `GetForwardSpeed()`, `GetSideSpeed()` with plain sin/cos, no per-tick `Vector` garbage.
- Border cleanup now uses `Ent:WorldSpaceBounds()` instead of the origin, so props are deleted exactly when they touch the shell (`WorldCleanMargin = 8`). Entities flagged `GMMJavaKeep` are exempt (reserved for the scene floor).
- HUD smoke test extended with walk-mode wrap assertions and a `surface.DrawCircle` stub: `HUD_SMOKE_OK draw_calls=235`.
- Verification: `SYNTAX_OK`; `git diff --check` exit `0`; 3162 lines, 100277 bytes, CRLF 3162/3162, BOM preserved.
- Fingerprint: `C9C138A2732A44DF71C373262837E31D74554DB9F15E6CBDD3632B4F59DFE73A`.
- Scene: sent the user the exact conversion list (cube + floor MDL specs, floor/cube/test materials, paths under `models/woowz11/scene/` and `materials/woowz_map/.../woowzcore/java/`). Scene spawner waits for the real paths.

### Clock hands: clockwise DrawPoly, OBJ sources, full mesh inventory

- Root cause confirmed by the GMod wiki: `surface.DrawPoly` requires clockwise vertices and culls counter-clockwise polygons. The original hand quad was counter-clockwise, which is why it was invisible; `DrawTexturedRectRotated` only made the hands crooked (rect axis mismatch).
- `DrawClockHand__` rewritten as a clockwise quad anchored on the hub: `Center ± Side*Half` at the base, `Tip ± Side*Half` at the tip, `draw.NoTexture()` + `surface.SetDrawColor`. Removed the now unused `GetWhiteMaterial__` / `vgbl/white` path.
- Clock pivot pinned to `floor(38*S), floor(562*S)`; at 1920x1080 that is `(68, 1011)`, the measured pivot of the clock face on `windowgui.png`. Hour hands `12*S x 3*S`, minute `20*S x 2*S`, second `20*S x 1.2*S`, hub radius `max(2*S, 2)`.
- HUD smoke test now asserts `surface.DrawPoly` receives a clockwise quad (signed area >= 0 in screen space, Y down): `HUD_SMOKE_OK draw_calls=235`.
- Generated Y-up OBJ sources with origin at the center and verified normals/winding:
  - `models/woowz11/scene/source/woowzcore_cube.obj` - 24v/6f, 64x64x64, per-face UV 0..1;
  - `models/woowz11/scene/source/woowzcore_square.obj` - 4v/1f, 64x64 in XY, +Z;
  - `models/woowz11/scene/source/woowzcore_floor.obj` - 4v/1f, 8192x8192 in XZ at Y=0, UV 0..16.
  All three: `minNormalDot = 1` between the face winding and the stored normal.
- Measured every Java mesh (vertex/face counts, bounds, roles) by fetching the repository sources and rasterizing them:
  - `test.obj` = Alfa Romeo 147, 53012v/97214f, 76.1x164.2x64.8, Z-up (wheels at z=0.11), 20 material groups, textures absent;
  - `131.obj` = Utah teapot, 530v/1024f, 182.7x89.5x113.7;
  - `test2.obj` = lumpy rock sphere, 930v/1024f, 578x568x552;
  - `test3.obj` = pear, 928v/1528f, 195.6x271.6x205.4 (so `woowzcore_statue.mdl` is not from it);
  - `test4.obj` = blocky unidentified prop, 64v/48f, 2.87x7.91x14.35;
  - `test5.fbx` = reflective spherical lattice, 178060v/178176 tris, 1.98x1.96x2.00 (not the car);
  - `neyznaha.obj` = humanoid mannequin, 273v/292f, 0.98x1.81x0.32;
  - `arrow.obj` = compass arrow, 15v/12f; `point.fbx` = icosphere marker, 42v/80 tris;
  - `skysphere.fbx` = 218v/216 tris, exactly the existing `skysphere.mdl` SMD (218 unique verts).
- Existing MDL mapping verified from the SMDs: `sphere.mdl` 602v/64-unit sphere (QC `$scale 4`), `skysphere.mdl` 218v/129.7 units, `woowzcore_statue.mdl` 271v/38.8x12.7x71.7, `broken_statue.mdl` 180v/64.2x8.8x29.1, `woowzcore_compass.mdl` 15v/11.18x11.18x1.64.
- Full inventory and the exact conversion checklist saved to `OTHER/AITRASH/context/java_mesh_inventory.md`; probe scripts saved to `OTHER/AITRASH/debug/`.
- Verification: `SYNTAX_OK`; `HUD_SMOKE_OK draw_calls=235`; `git diff --check` exit `0`; 3159 lines, 100379 bytes, CRLF 3159/3159, BOM preserved; diff reverse-apply OK.
- Fingerprint: `3F0000E329E46C396D4542BDA724BB82203AB2A7958FB76FEE6D11BD8281629F`.
- Open: hand winding still needs an in-engine look; the car has no textures unless supplied.
- Model checklist also written for the user in Russian: `OTHER/WOOWZCORE_JAVA_MODELS.md`.

### Whole-project documentation for AI handover

- Studied the entire addon and wrote `OTHER/AITRASH/context/PROJECT_MAP.md`: repo state, top-level layout, exact boot/include order, all 68 Lua modules with accurate line counts, the 10 entities, map keys vs BSPs, 31 models, material trees, sounds/particles/fonts, all convars with values, ~66 net strings, ~50 hooks, data tables, namespaces and coding rules from `OTHER/AGENTS.md`, persistence paths, map-specific subsystems, Java-subsystem facts, gotchas, verification commands, external sources and a "where to look" index.
- Reliable measurement method recorded: `[System.IO.File]::ReadAllLines(path).Length` or LF-byte count. `Measure-Object -Line` undercounts UTF-8 files (reported 2516 instead of 3159 for the target) and must not be used.
- Repo state captured: branch `main`, HEAD `4852db4`, 1154 tracked / 35 untracked / 141 dirty. Working tree already contains unrelated user edits and `D GOOFY/...` deletions; do not revert them.
- Asset reality check: the Java HUD Lua still points at `woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/java/`, but on disk that tree is now under `materials_DISABLED/.../woowzcore/java/` and contains only `desktop.png`, `sky2.png`, `sky.vmt`, `sky.vtf`. `windowgui.png`, `font.png`, `buttons.png`, `compass.vmt` and `compass.vtf` are absent from the whole repo and from `addons/`. The earlier history entries claiming they were copied are stale; the HUD will silently skip those elements until the textures are supplied. This does not change the target file fingerprint.
- `INDEX.md` now lists `PROJECT_MAP.md` and a PROJECT ORIENTATION section; `state/CURRENT.md` points fresh agents at it.
- No runtime files were modified for this documentation pass; the target file stays at SHA-256 `3F0000E329E46C396D4542BDA724BB82203AB2A7958FB76FEE6D11BD8281629F`.

### Horror subsystem proposal

- New task proposed: `lua/gmm/shared/map_horror.lua` for the Dark/horror map, spawning observing ghosts as world-space sprites rather than translucent player models.
- Design saved to `OTHER/AITRASH/context/horror_design.md`. Core: per-player observation test (`EyePos`, `EyeAngles():Forward():Dot`, `util.TraceLine`), three zones STARED / PERIPHERAL / UNOBSERVED; ghosts vanish when centered and move when unobserved.
- 12 archetypes proposed (Peeker, Wallface, Eyes, Shadow, Doppelganger, Ceiling, Crowd, Whisperer, Mimic, Crawler, Breath, Jumpscare); recommended core = 4 visual + 2 audio.
- Reuses `map_never_see` sprite-loading pattern, `render.DrawSprite` / `cam.Start3D2D`, existing `woowz11/pisechnik/face1..18` as temporary faces.
- Pure client-side recommended; server only if physical interactions are wanted.
- Waiting on user curation (which archetypes are good, map key, jumpscare/damage, sync) before writing the file.

### Horror subsystem implemented (curation applied)

- User curated the archetypes: kept Peeker, Shadow, Whisperer, Crawler; replaced wall-face with "something materialising in darkness" (DARKFACE); rejected eyes, doppelganger, ceiling, crowd, mimic, breath, jumpscare.
- Global rule: light is safe, darkness is the only horror zone.
- Created `lua/gmm/shared/map_horror.lua` (651 lines) gated on `GMM.Maps.Dark` only; added `IncludeBoth("gmm/shared/map_horror.lua")` at `lua/gmm/bootstrap.lua:269`.
- Observers live client-side: `render.GetLightColor` decides light/dark, flashlight burns them out, Fear rises only in darkness.
- Types: PEEKER, DARKFACE, SHADOW (ClientsideModel silhouette, moves when unobserved), CRAWLER (moves when unobserved), WHISPER (positional sound behind the player).
- Face material resolution by `file.Exists`: `.vtf` -> rebuilt `UnlitGeneric` with vertex alpha; `.png` -> same; `.vmt` only -> used as-is. `woowz11/pisechnik/face1..18` are the live fallback; 8 future `horror/faces/face_01..08` paths are tried first.
- Fixed during verification: shadow model is created in Think (not inside the render pass), `Safe` is computed once per tick, and `FaceMats` is nil-guarded.
- Headless smoke test written to `OTHER/AITRASH/debug/horror_smoke.lua` and run with LuaJIT: `HORROR_SMOKE_OK` (spawn, stare/despawn, light-safe, darkness fear, shadow model draw, crawler shape, shutdown cleanup). Output in `debug/horror_smoke_result.txt`.
- Design doc updated with the curation table: `OTHER/AITRASH/context/horror_design.md` §9a.
- Fingerprint of the new file: `FD83DA8FB8138CED985768ED97B4279A9599281ED73315BBE609654F0F56E786`. Java target stays at `3F0000E329E46C396D4542BDA724BB82203AB2A7958FB76FEE6D11BD8281629F`.
- Open: no in-engine run; lightmap vs postprocess darkness and the silhouette fade need a live check.
