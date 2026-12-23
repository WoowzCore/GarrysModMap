# AITRASH INDEX

## MANUAL TEST CHECKLIST

`TESTING.md` is the user's manual in-game test list. After every new unverified fix/feature, append one short line describing what to test and the expected result. The user deletes tested lines.

## TARGET

`lua/gmm/shared/map_woowzcore_java.lua`

- SHA256: `3F0000E329E46C396D4542BDA724BB82203AB2A7958FB76FEE6D11BD8281629F`
- SIZE: `100379`
- LINES: `3159`
- STATUS: `FRESH`

## SECONDARY TARGET

`lua/gmm/shared/map_horror.lua`

- SHA256: `FD83DA8FB8138CED985768ED97B4279A9599281ED73315BBE609654F0F56E786`
- SIZE: `22508`
- LINES: `651`
- STATUS: `FRESH` (headless smoke only, no in-engine run)

## ARTIFACTS

- `patches/woowzcore_java_latest.diff` - full git diff of the target file against `HEAD`.
- `debug/woowzcore_java_syntax.txt` - `luajit loadfile` + HUD smoke result + fingerprint.
- `debug/hud_smoke.lua` - headless HUD smoke test with fake surface, material and convar stubs.
- `debug/render_obj.ps1` - OBJ rasterizer used to identify the Java meshes.
- `debug/fbx_probe.ps1` - binary FBX parser/rasterizer used to identify `test5.fbx`, `point.fbx`, `skysphere.fbx`.
- `context/PROJECT_MAP.md` - **whole-project orientation**: repo state, top-level layout, boot/include order, every Lua module with line counts, entities, maps, models, materials, sounds, convars, net strings, hooks, data tables, conventions, gotchas, verification commands and a "where to look" index.
- `context/java_mesh_inventory.md` - measured mesh inventory, existing MDL mapping and the exact conversion checklist.
- `context/horror_design.md` - design + curation record for `map_horror.lua` (observer mechanic, 12 proposed archetypes, the user's verdict table in §9a, pacing, rendering/audio plan, config, asset paths).
- `debug/horror_smoke.lua` - headless LuaJIT smoke test for `map_horror.lua` (fake player, traces, lightmap, sprites, clientside model).
- `debug/horror_smoke_result.txt` - last run output: `HORROR_SMOKE_OK`.
- `debug/anomaly_toggle_smoke.lua` - headless server+client smoke test for the anomaly disable bitmask/toggle net path and all-disabled Silence event.
- `debug/anomaly_toggle_smoke_result.txt` - last run output: `ANOMALY_TOGGLE_SMOKE_OK`.
- `debug/anomaly_silence_verify.txt` - `luajit loadfile` verification for the touched anomaly/Silence files.
- `patches/anomaly_disable_fix_2026-12-18.diff` - diff for the anomaly disable fix.
- `patches/anomaly_silence_2026-12-18.diff` - full diff (tracked + new files) for the all-disabled `SILENCE` event and UI/net changes.
- `../WOOWZCORE_JAVA_MODELS.md` - the same list formatted for the user (Russian, printable reference).
- `state/CURRENT.md` - current task state, decisions and open risks.
- `history.md` - chronological memory log.
- `cache/repo_files.txt` - generated inventory of every tracked + untracked file with byte size (1190 entries, 2026-12-12).
- `cache/git_state.txt` - generated git snapshot: HEAD, branch, tracked/untracked/dirty counts and the full `git status --porcelain`.

## PROJECT ORIENTATION

Start with `context/PROJECT_MAP.md` after reading `state/CURRENT.md`.
It documents the addon end to end so a fresh agent does not need to re-scan
the tree. Key facts:

- Garry's Mod addon, not a website. Repo is dirty by design: never revert
  unrelated changes.
- 69 `.lua` files, ~59 713 lines (excluding the deleted `GOOFY/` fork).
- `map_woowzcore_java.lua` is the active target (3159 lines, BOM+CRLF,
  SHA-256 `3F0000E329E46C396D4542BDA724BB82203AB2A7958FB76FEE6D11BD8281629F`).
- Use `[System.IO.File]::ReadAllLines().Length` for line counts;
  `Measure-Object -Line` undercounts UTF-8 here.
- `materials_DISABLED/` is not mounted. Java HUD textures are currently absent
  from the repo — verify on disk before claiming they exist.

## TASKS

- `woowzcore_java` - camera + view model merge, mode enforcement, NPC ignoring, camera ammo, prop spawn distance, physical `t` key polling, 50 ms fire-delay clamp, SWEP-proof idle freeze through the gamemode `PreDrawViewModel` wrapper, camera view-punch removal.
- `woowzcore_java_hud` - bitmap font renderer (`GMM.WoowzFont` internals), 9-slice `windowgui.png` frame, `Woowzcore GMM EDITION` title + FPS, decorative `buttons.png`, real-time analog clock with centered `HH:MM`, clockwise `surface.DrawPoly` hands anchored on the face pivot, real compass model in a `cam.Start3D` viewport, point-sampled HUD materials.
- `woowzcore_java_wrap` - seamless world wrap at `±15328` (taken from `maps/woowzcore_java.vmf`) in `FinishMove`: span wrap for the noclip camera, wish-velocity mirror for walk mode, plus border deletion of props/NPCs from their `WorldSpaceBounds`.
- `woowzcore_java_scene` - pending: new `woowzcore_cube` / `woowzcore_floor` / `woowzcore_square` MDL models (OBJ sources ready), plus the Java gallery props (teapot, pear, rock, mannequin) and the Alfa 147 car. Full measured list in `context/java_mesh_inventory.md`.
- `woowzcore_java_port` - research of `Woowz11/Woowzcore-very-very-very-old`; plan in `OTHER/WOOWZCORE_JAVA_PORT_IDEAS.md` (bitmap font, window HUD, clock, compass, cube spawner, scenes, console).
- `horror` - implemented `lua/gmm/shared/map_horror.lua` for `GMM.Maps.Dark` only: light/dark gate, darkness-bound observers (PEEKER, DARKFACE, SHADOW, CRAWLER) and WHISPER audio. Included from `bootstrap.lua`. Smoke-tested headlessly; waits for an in-engine check and the user's face sprites.
- `bugfix_ideas_2026-12-16` - fixed 6 unmarked bugs from `OTHER/IDEAS.md`: frozen wall props (`anomalies_core.lua`, `spawnentity.lua`), double flashlight (`map_woowzcore_unity.lua`), teleport lighting/geometry (`teleport.lua`), Java HUD first-frame (`hud.lua`), crybird UTF-8 (`gmm_crybird.lua`), sphere nil velocity (`gmm_sphere.lua`). Details in `state/CURRENT.md` BUGFIX PASS.
- `bugfix_goofy_flashlight_2026-12-17` - the Goofy (HelpMe) addon's custom flashlight conflicted with the engine flashlight (two light cones on ANY map). Root cause: engine flashlight is client-predicted ON while Goofy draws its `ProjectedTexture`; server `Ply:Flashlight(false)` alone cannot roll back the client prediction. Fix: client `gmm_Core_GoofyFlashSettle` (`utilities_core.lua`) sends net `gmm_flashkill`; server (`bootstrap_server.lua`) does `Ply:AllowFlashlight(true)` + `Ply:Flashlight(false)` with the Goofy `__GMM_SuppressFlashHook` flag. Note: `SetFlashlightEnabled` does NOT exist in GMod (the earlier attempt was a no-op). Unity map was NOT the cause (user reverted those changes); Java map is gated to its own map.
- `anomaly_disable_fix_2026-12-18` - fixed `gmm_AnomalyToggleDisabled` error and checkbox feature: server now owns the bitmask in `GMM.Anomaly.DisabledMask` (`GetDisabledMask` / `SetAnomalyDisabledMask`), convar `gmm_anomaly_disabled` is created server-side only and kept in sync via change callback; client layout key includes the mask so rows rebuild after toggling. Details and hashes in `state/CURRENT.md`.
- `anomaly_silence_2026-12-18` - all-disabled state: status card reports `AllDisabled`/`SILENCE` with timer, list stays visible for re-enabling, transition sends gold `gmm_AnomalyNotice`, and timer fires hidden `Silence` (`ТИШИНА`) with chat notice, stopsound, breathing audio, desaturation and HUD overlay. Details in `state/CURRENT.md`; patch `patches/anomaly_silence_2026-12-18.diff`.
