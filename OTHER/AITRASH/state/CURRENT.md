# CURRENT STATE

## TARGET

`lua/gmm/shared/map_woowzcore_java.lua`

- SHA256: `3F0000E329E46C396D4542BDA724BB82203AB2A7958FB76FEE6D11BD8281629F`
- 3159 lines, 100379 bytes, CRLF, UTF-8 BOM.
- `luajit loadfile`: `SYNTAX_OK`.
- Headless HUD smoke test: `HUD_SMOKE_OK draw_calls=235`.

## ACTIVE WORK

- Camera merged from `OTHER/AITRASH/CAMERA.txt`.
- View model merged from `OTHER/AITRASH/VIEWMODEL.txt`.
- Leading `return` removed; subsystem active.
- Debug concommands, heartbeats, HUD overlay and `CamDump` removed.
- Only `gmm_woowzcore_changeplayerstate` remains.
- `!null` (`gmm_empty_hands`) uses `Slot = 0`, `SlotPos = 0`.
- Active weapon preserved across mode switches; camera branch no longer gives empty hands.
- `weapon_base` is cloned with `table.Copy` before registering `gmm_empty_hands`.
- Camera mode: clips refilled with `Weapon:Clip1()` / `Clip2()` (the old `GetClip1` method does not exist and threw every tick), reserve ammo forced to `9999`.
- Client blocks `+reload` in camera mode.
- Camera mode: `PreDrawViewModel` forces the view model onto its `idle` sequence, resets the cycle and sets playback rate to `0`, so fire/reload animations never play. Playback rate is restored to `1` in normal mode.
- The freeze is applied twice: through the normal `PreDrawViewModel` hook and through a wrapper around `GAMEMODE.PreDrawViewModel`. The gamemode wrapper runs after any `SWEP:PreDrawViewModel`, so SWEP code can no longer re-enable fire animations.
- Idle resolution tries `ACT_VM_IDLE`, `ACT_VM_IDLE_EMPTY`, `ACT_VM_IDLE_LOWERED`, `ACT_VM_FIDGET`, then sequences named `idle` / `Idle` / `IDLE` / `idle1` / `ref`.
- `RemoveAllGestures` is still called when available, so recoil gestures are cleared.
- Camera mode: `CameraFireDelay` (`0.05`) clamps `Weapon:GetNextPrimaryFire()` and `GetNextSecondaryFire()` on the server tick and in the client `Think`, so weapon cooldowns and shot delays are reduced to 50 ms.
- Camera mode: `GMM.Java.ClearCameraRecoil(Ply)` zeroes `ViewPunchAngles` every tick on both realms while the player is not in normal mode. Called from `CreateMove`, client `Think` and the server tick.
- Researched `Woowz11/Woowzcore-very-very-very-old`: UI manager, bitmap font (`font.png` 2048×512, grid 32×8), window frame (`windowgui.png` 800×600), buttons (`buttons.png` 171×44, grid 3×2), compass (`test5.png` 224×224), clock, scenes, cube/sprite/skybox prop managers.
- Wrote `OTHER/WOOWZCORE_JAVA_PORT_IDEAS.md` with the port plan and open questions; appended the agreed decisions and HUD status.
- Camera mode: NPC enemies pointed at the camera player are cleared immediately and every 0.5 s (`ClearEnemyMemory`, `SetEnemy(NULL)`, `ClearSchedule`).
- Camera mode: any prop that lands more than `512` units from the camera eye is moved to `Eye + Forward * clamp(radius + 48, 64, 192)`, which handles the sandbox miss-endpoint and the far skybox hit.
- The mode switch is polled from the physical `t` key with edge detection in `Think` (same pattern as the existing HOME reset and `debug.lua` F3), so no `bind` console command is used and the player config is untouched.
- Default `impulse 201` (spray) is blocked in `PlayerBindPress` so `t` only toggles the mode.

## HUD (WOOWZCORE JAVA)

- Implemented inside the leading `if CLIENT then` block of `map_woowzcore_java.lua`, before the Java map guard, so the draw entry point always exists on the client.
- `GMM.Hud.WoowzCoreJava` draws only when `GMM.Maps.WoowzCoreJava` is true or the `hud` convar is `GMM.Constant.HUD.WoowzCoreJava`.
- Bitmap font: 173 glyphs + unknown, 32×8 atlas, 64×64 cells, UTF-8 decoder, `MeasureText__`, `DrawBitmapText__`.
- Advance is `GlyphWidth * Size` (the `*2` in `TextScript` is canceled by the 2-unit sprite mesh and its 0.5 scale). Title/FPS size is `25 * S`, clock digital text is `12.5 * S`.
- Text alignment uses the real glyph-box height (`Lines * 2 * Size - Size`), so bottom/center anchors land on the original coordinates.
- 9-slice `windowgui.png`: left 80 px, top 128 px, bottom 88 px, fixed top bar end 80 px, fixed top-right 210 px (baked button slots), vertical borders keep their exact scaled height. The top middle stretches horizontally.
- Buttons overlay at `W - 178*S`, `W - 109*S`, `W - 40*S`, size `57*S × 22*S`, centers at `23*S`; decorative only.
- Window title is exactly `Woowzcore GMM EDITION`.
- Analog clock at `(floor(38*S), floor(562*S))`; `HH:MM` is drawn first, centered on the face with size `12.5*S`, then the hands are drawn on top. Hands are clockwise `surface.DrawPoly` quads with `draw.NoTexture()` + `surface.SetDrawColor`, anchored exactly on the hub (`Center ± Side*Half` at the base), lengths `12*S / 20*S / 20*S`, widths `3*S / 2*S / 1.2*S`; a hub circle of radius `max(2*S, 2)` is drawn last with `surface.DrawCircle`. Hour/minute black, second red.
- Compass renders the real model `models/woowz11/other/woowzcore_compass.mdl` through `ClientsideModel` + `cam.Start3D` in its own viewport at `(0.9W, 0.2H)`, size `54*S`. Camera yaw/pitch are applied as world-axis rotations (`-Yaw` around Z, `-Pitch` around Y) from base `Angle(0,0,0)`.
- Compass model at `Vector(0,0,-20000)`, camera at `Base + Vector(Distance,0,0)`, `Angle(0,180,0)`, FOV `20`, distance `44.72 * Focal / Size`. Rendered with `render.SuppressEngineLighting(true)`, full model lighting, `render.SetLightingMode(2)`, `render.SetBlend(0.999)` to force the translucent pass; viewport reset to `ScrW()/ScrH()` after `cam.End3D`.
- All HUD textures are imported with point sampling: `Material(Path, "noclamp point")` plus a unique `UnlitGeneric` from `CreateMaterial` with `$vertexcolor`, `$vertexalpha`, `$translucent`, `$pointsamplemagfilter 1`, `$nomip 1`, `$nolod 1`; retries once per second while an asset is missing.
- Assets were originally intended for `materials/woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/java/`. **Verified on disk 2026-12-12:** that tree is now under `materials_DISABLED/.../woowzcore/java/` and holds only `desktop.png`, `sky2.png`, `sky.vmt`, `sky.vtf`. `windowgui.png`, `font.png`, `buttons.png`, `compass.vmt` and `compass.vtf` are missing from the repo and from `addons/`; the HUD skips missing elements until they are supplied. See `context/PROJECT_MAP.md` §8.

## WORLD WRAP (JAVA MAP)

- `GMM.Java.WorldLimit = 15328`, `GMM.Java.WorldShell = 32`, `GMM.Java.WorldWrapSpan = 30656`.
- Border values come from `maps/woowzcore_java.vmf`: the playable box is `-15328..15328` on X, Y and Z, and the nodraw shell is 32 units thick (`15328..15360`).
- `GMM.Java.WrapWorldPosition(Pos, WishX, WishY, Walking)`:
  - noclip camera: wraps with `±WorldWrapSpan` when the origin passes `±WorldLimit`, guarded to 4 iterations so a huge jump cannot leave the box;
  - walk mode: mirrors the coordinate (`X = -X`) when the player is within `WorldWalkMargin = 24` of the shell and the wish velocity points outward. The player hull stops 16 units short of the wall, so this is the only reliable crossing test; mirroring never re-triggers because the wish still points away from the destination wall.
- Applied in `FinishMove` (server + client prediction) through `gmm_java_world_wrap`. Wish velocity is rebuilt from `Mv:GetAngles()`, `GetForwardSpeed()` and `GetSideSpeed()` with plain sin/cos (no `Vector` garbage per tick).
- Server cleanup `gmm_java_world_cleanup` removes `prop_*` / `npc_*` whose `WorldSpaceBounds()` touch `±(WorldLimit - WorldCleanMargin)` every 0.5 s. Entities flagged `GMMJavaKeep` (scene floor) are skipped. Props and NPCs vanish at the border instead of stopping against the invisible shell.
- Compass MDL is precached server-side so `ClientsideModel` resolves it reliably.

## HORROR MAP (gmm_garrymod_map_by_woowz_dark_horror_night)

- New file: `lua/gmm/shared/map_horror.lua` (651 lines, 22508 bytes, LF, UTF-8 no BOM), SHA-256 `FD83DA8FB8138CED985768ED97B4279A9599281ED73315BBE609654F0F56E786`.
- Included from `lua/gmm/bootstrap.lua` line 269: `IncludeBoth("gmm/shared/map_horror.lua")`.
- Self-gates on `GMM.Maps.Dark`; server branch only precaches `models/woowz11/player/pisechnik.mdl`.
- Light/dark rule: `render.GetLightColor` at the player and at the candidate spot. Standing in light (`>= 0.30`) drains Fear and blocks spawns; darkness (`<= 0.18`) raises Fear and allows spawns. Flashlight cone burns observers out.
- Observers are client-side hallucinations. Observation test: `Dot = EyeForward:Dot(ToGhost)`, `util.TraceLine` visibility.
  - `Dot > 0.92` and visible: freeze and fade to 0 (despawn).
  - `Dot > 0.10` and visible: peripheral, stays, breathes.
  - otherwise: unobserved, Shadow/Crawler walk toward the player.
- Types: `PEEKER` (corner face billboard), `DARKFACE` (large faint face materialising in darkness, 220x300, alpha 0.32), `SHADOW` (black humanoid, `ClientsideModel` + color modulation, weep-angel movement), `CRAWLER` (low wide face, 70x40), `WHISPER` (positional sound behind the player, darkness only).
- Face materials: resolved by `file.Exists` in this order `.vtf` -> `.png` -> `.vtf`+`.vmt`; VTF/PNG are rebuilt as `UnlitGeneric` with `$vertexcolor/$vertexalpha/$translucent/$nocull/$nomip` so draw-color alpha works. First 8 paths are the future `materials/woowz_map/.../horror/faces/face_01..08`; `woowz11/pisechnik/face1..18` are the live fallback (18 materials).
- Fear 0..1: `+0.045/s` in darkness, `-0.025/s` in light. Spawn interval `Rand(7,16) * (1.2 - Fear*0.6)`.
- Commands/convars removed: `gmm_horror_force`, `gmm_horror_clear`, `gmm_horror_reset`, `gmm_horror_enable`, `gmm_horror_debug` (`H.IsActive()` uses `H.Config.Enabled`).
- Shutdown hook removes Think / PostDrawTranslucentRenderables / HUDPaint and the clientside model.
- Rejected by the user and not implemented: glowing eyes, doppelganger/still life duplicate, ceiling face, crowd of faces, mimic/living props, breathing/camera sway, jumpscare.

## DECISIONS

- `RunConsoleCommand("bind", ...)` is blocked by GMod and is gone; physical key polling is used instead of rebinding.
- No `ViewModelFOVMode`; `viewmodel_fov` is always compensated inversely.
- Kept the camera roll / upside-down effect and view model anchoring.
- Idle forcing happens in `PreDrawViewModel` instead of only `SetPlaybackRate(0)`; freezing the deploy sequence was what made the physgun appear missing.
- The gamemode `PreDrawViewModel` wrapper is the last stop in the chain, after any `SWEP:PreDrawViewModel`; the addon hook is kept as a fallback.
- `CameraFireDelay` is `0.05`; only `NextPrimaryFire` / `NextSecondaryFire` are clamped. SWEPs with private cooldown timers are out of scope.
- Prop distance check uses the final prop position, so it works for both a missed trace and a trace that hits the distant skybox.
- HUD lives in `map_woowzcore_java.lua`, not a separate client file, matching `map_woowzcore_unity.lua`.
- Clock uses real local time; hands start exactly at the face center and the `HH:MM` text sits behind them.
- Clock hands are clockwise `surface.DrawPoly` quads: `DrawPoly` culls counter-clockwise polygons, so the first quad version with the old winding was invisible. `DrawTexturedRectRotated` was a dead end (the rect axis never matched the hand direction, producing crooked hands). The current quad starts on the exact hub and is drawn with `draw.NoTexture()` + `surface.SetDrawColor`.
- The clock pivot is `floor(38*S), floor(562*S)`; at 1920x1080 that is `(68, 1011)`, the measured pivot of the face painted on `windowgui.png`.
- Compass is the real model, not a polygon; yaw/pitch follow `Compass.Transform.SetRotation(Camera.Rotation)` from the original `UIManager.Cycle`.
- HUD textures use point sampling (`$pointsamplemagfilter`, `$nomip`, `$nolod`) so pixels stay sharp at any resolution.
- World wrap uses `FinishMove`, not a teleport command, so movement stays seamless and client prediction matches.
- The walk-mode threshold is inside the shell (`Limit - 24`) plus a wish-velocity guard, because the player hull physically cannot reach the 15328 plane.
- Props/NPCs are removed at the border instead of being wrapped, so duplicates do not appear on the opposite side.
- Window buttons are decorative because the cursor is locked to the camera.
- The Java skybox stays the older `desktop.png` + `sky2.png`; the repository `skybox.png` is not used.

## BUGFIX PASS (IDEAS.md, 2026-12-16)

Six unmarked bugs from `OTHER/IDEAS.md` fixed. All 7 changed files pass
`luajit loadfile` and `git diff --check` (exit 0).

1. **Props in walls not frozen** (`lua/gmm/server/anomalies_core.lua`,
   `lua/gmm/server/anomalies/spawnentity.lua`):
   - `Core.MovePropSafely` now trace-hulls the destination after `SetPos` and
     freezes (`EnableMotion(false)` + `Sleep`) any prop that ends up
     `StartSolid` in a wall, instead of leaving it jittering.
   - `spawnentity.lua` `PlaceEntity` no longer deletes a stuck prop — it
     freezes it in place (tracked + CatchNear reported), matching the
     "still life as a wall prop" behavior.
2. **Two flashlights / Goofy flashlight**
   (`GOOFY/lua/autorun/gmm_bootstrap_help_me.lua`):
   - Final design: the Goofy state is a per-player `NW2` bool
     `gmm_GoofyFlashlight`; no custom net string, no client kill-switch, no
     Think sync. Every client renders a `ProjectedTexture` in `RenderScene`
     for each player whose Goofy state is on (first person from the camera,
     third person from the player's eyes + 8 units forward), so other players
     see the chosen non-default flashlight too.
   - With Goofy on, `PlayerSwitchFlashlight` toggles the `NW2` state and
     returns `false`, so the engine flashlight never turns on (not even one
     frame) and is never added via `AddEffects`; the one sound comes from the
     engine when it had to turn off a leftover engine light, otherwise from a
     single `Ply:EmitSound`.
   - With Goofy off the default per-player engine flashlight works normally;
     the old Goofy light is cleared on death.
   - `Ply:SetFlashlightEnabled` does NOT exist in GMod (only `Flashlight`,
     `AllowFlashlight`, `FlashlightIsOn`, `SetFlashlightColor`); do not
     reintroduce it. `utilities_core.lua` no longer contains any Goofy
     flash kill-switch (`gmm_flashkill` / `gmm_Core_GoofyFlashSettle` gone).
3. **Teleport anomaly breaks lighting / props into walls**
   (`lua/gmm/server/anomalies_core.lua`, `lua/gmm/server/anomalies/teleport.lua`):
   - `ClearLightingAnchor` was moved from *before* `SetPos` to *after* it
     (inside `timer.Simple(0)`), so the lighting origin is reset at the new
     position, not the old one — exactly "teleport first, then reset light".
   - `TeleportPlayerVariant` also fires `SetLightingOrigin ""` on the player
     on the next tick so the lightmap re-evaluates at the destination.
4. **Java HUD missing on the first frame / on random maps**
   (`lua/gmm/client/hud.lua`):
   - `ActiveHUD` resolution was extracted into `ResolveActiveHUD()` which is
     now called once at file load, so the Java HUD paints on the very first
     frame instead of waiting up to 0.1 s for the first Think update.
5. **Crybird invalid UTF-8 crash** (`lua/entities/gmm_crybird.lua`):
   - `TruncateText` wraps `utf8.codes` in `pcall`; on invalid UTF-8 it falls
     back to `string.sub(Str, 1, MaxChars)` instead of crashing the chat
     history path.
6. **Sphere `SetVelocity` nil crash** (`lua/entities/gmm_sphere.lua`):
   - `OnRemove` uses `self.ZeroVelocity or Vector(0,0,0)` so removing an
     entity before `Initialize` ran can no longer pass nil.
7. **Goofy flashlight rework (final)**
   (`GOOFY/lua/autorun/gmm_bootstrap_help_me.lua`, `do` block starting
   `ДИНАМИЧЕСКИЙ ФОНАРИК`):
   - Server: `SetGoofy(Ply, State, PlaySound)` flips `NW2` `gmm_GoofyFlashlight`
     and `TurnOffEngineFlashlight` silences a leftover engine light via
     `Ply:Flashlight(false)` under `__GMM_SuppressFlashHook`.
   - `PlayerSwitchFlashlight` returns `false` while Goofy is on (toggling the
     `NW2` state) and `true` when Goofy is off; the edge case of a leftover
     engine light is allowed to turn off first.
   - Client: `RenderScene` keeps a `ProjectedTexture` per Goofy-on player in
     the `Lights` table; first person uses `(ViewOrigin, ViewAngles)`,
     third person uses `Ply:EyePos() + forward * 8` and `Ply:EyeAngles()`.
   - Removed: `gmm_flashlight` net string, `gmm_flashlight_toggle`, `Think`
     sync, `PlayerDisconnected` hook, `AddEffects(EF_DIMLIGHT)`, client
     `net.Receive`/single-light globals. `luajit loadfile` OK; CRLF 1300/0.

## OPEN RISKS

- `anomaly_render.lua` has its own random `PreDrawViewModel` that can hide the view model during anomaly glitches; unrelated to this file.
- Forcing the `idle` sequence removes custom weapon poses (for example the physgun hold pose), which matches the requested static "broken" look but may look odd with some SWEPs.
- If another addon replaces `GAMEMODE.PreDrawViewModel` after `InitPostEntity`, the wrapper is lost until the next map load; the plain hook still freezes the sequence but may be overridden by a later SWEP hook.
- `RemoveAllGestures` only works on BaseAnimatingOverlay entities; view models qualify, but exotic custom view models may not.
- The fire clamp lowers `NextPrimaryFire` / `NextSecondaryFire`, but a SWEP that computes its own cooldown from an internal timer will keep its own delay.
- PNG import through `Material()` depends on GMod's image material loader; if an asset is missing the material retries at most once per second and the HUD silently skips that element.
- 9-slice borders were derived from the 800×600 texture (80/128/88 px, 510 px bar end, 590 px button area); visual tuning may still be needed on ultrawide screens.
- Compass render orientation (sign of `-Yaw` / `-Pitch`) and exact `54*S` size are approximations from `preview.png`; no in-engine run was possible.
- `compass.vmt` has no `$translucent`, so the HUD draw forces the translucent pass with `render.SetBlend(0.999)`. If the model still renders opaque or disappears, the blend/lighting pass needs tuning in-engine.
- World wrap is only exercised by the headless smoke test; a real border crossing (walk mode against the shell, noclip at speed, other players' interpolation) still needs an in-engine check.
- A wrapped remote player interpolates 30624 units across the map for one position update; local prediction is unaffected.
- The `WorldSpaceBounds()` cleanup deletes props on contact with the invisible shell, so a prop thrown at the border pops out 8 units before the wall.
- The clockwise hand winding is verified by the smoke test's signed-area assertion (screen coordinates, Y down), but `surface.DrawPoly` winding was never confirmed in-engine on this exact build. If the hands are still invisible, the quad order must be reversed.
- `surface.DrawPoly` has no per-vertex rounding, so the hand edges may shimmer by one pixel at fractional scaling; the hub and base are anchored on floored integers.
- Horror: `render.GetLightColor` reads the baked lightmap, not the `graphic_zones.lua` postprocess brightness. If the Dark map is only visually darkened by postprocessing while its lightmaps are bright, observers will never spawn; thresholds `DarkThreshold` / `LitThreshold` / `SafeThreshold` may need tuning after an in-engine run.
- Horror: face fade relies on `$vertexcolor/$vertexalpha` in the rebuilt `UnlitGeneric`. If a supplied VMT overrides the material (VMT is only used when no VTF/PNG exists) alpha fade may stop working for that face.
- Horror: the Shadow silhouette uses `SetColor` + `RENDERMODE_TRANSALPHA` + `render.SetBlend`; on models with opaque materials the fade may pop instead of blending.
- Horror: `Observe` and spawn traces use `MASK_SOLID_BRUSHONLY`, so glass/func_brush entities are ignored for occlusion.
- Horror: ghost positions are chosen by eye-level traces; on steep stairs or multi-floor rooms a `DARKFACE` may float through a thin floor.
- Horror: no in-engine run yet, so `pisechnik.mdl` `idle` sequence lookup, whisper loudness and peripheral angle feel are unverified.
- Goofy flashlight: no in-engine run yet. The per-player `NW2` state and the
  `RenderScene` `ProjectedTexture` need a check for other players and third
  person. If a leftover engine light was on before Goofy was enabled, that
  toggle relies on the engine playing `items/flashlight1.wav` from
  `Player:Flashlight(false)`; otherwise that rare path is silent.
- Goofy flashlight: `SetGoofy` uses `NW2` `gmm_GoofyFlashlight`; turning the
  `goofy_flashlight` convar off while the light is on only takes effect on the
  next flashlight toggle. `Ply:SetFlashlightEnabled` does not exist in GMod.
- Bugfix 3: resetting the lighting origin on a teleported player relies on `Fire("SetLightingOrigin", "", 0)`; if the engine keeps a stale origin on `Player`, the prop-anchor reset in `MovePropSafely` still covers props but the player's own "broken light" may persist.

## SCENE (NEXT)

- The Java scene needs converted MDLs; the exact asset list with measured verts, faces, bounds, scales, origins, physics and materials is in `OTHER/AITRASH/context/java_mesh_inventory.md` and, in Russian for the user, `OTHER/WOOWZCORE_JAVA_MODELS.md`.
- Ready OBJ sources: `models/woowz11/scene/source/woowzcore_cube.obj` (64^3), `woowzcore_square.obj` (64^2), `woowzcore_floor.obj` (8192^2, UV 0..16).
- Scene spawner waits for the user's MDL and material paths.
- Glyph advance `Width * Size` was verified against the original 800x600 screenshot; individual punctuation may still need per-glyph padding.

## VERIFICATION

- `luajit` syntax check passed.
- HUD smoke test ran five frames at 1920×1080 with fake surface/material/player/cam/render stubs, a clockwise-winding assertion in `surface.DrawPoly`, `surface.DrawCircle` and world-wrap assertions (noclip and walk mirror): 235 draw calls, no errors.
- `git diff --check` exit `0` (clean).
- Horror smoke test `luajit OTHER/AITRASH/debug/horror_smoke.lua lua/gmm/shared/map_horror.lua` -> `HORROR_SMOKE_OK` (spawn, stare/despawn, light-safe, darkness fear, shadow model draw, shutdown). Output saved to `debug/horror_smoke_result.txt`.
- Bugfix pass: `luajit loadfile` OK for `gmm_crybird.lua`, `gmm_sphere.lua`, `hud.lua`, `map_woowzcore_unity.lua`, `anomalies_core.lua`, `spawnentity.lua`, `teleport.lua`; `git diff --check` exit `0` (7 files, +87/-12).
- Goofy flashlight pass: `luajit loadfile` OK for `utilities_core.lua` and `map_woowzcore_unity.lua`; `git diff --check` exit `0` (8 files total, +128/-13); `utilities_core.lua` stays pure CRLF (3137/0) with a trailing CRLF.
- RenderGlitch sync pass (`lua/gmm/client/anomaly_render.lua`): `luajit loadfile` OK, CRLF 1508/0. All shared RNG globals removed; per-system isolated `NewRng(MakeSeed(BaseSeed, salt))`. RT painting is deterministic per `(BaseSeed, Index, Epoch)`; on trigger all 6 RTs are painted with Epoch 0 so every client gets the identical set, then each 0.08 s tick advances one deterministic RT. Added 3 RT patterns (multiply, broken UV, xor-shift; 12 total), added `rotate`/`broken` UV kinds, `$detail` corruption and `detail` mod list with restore. ScreenFX/VM/motion blur no longer consume shared RNG.
- CR/LF balanced (3159/3159), UTF-8 BOM preserved, 100379 bytes.
- VMF border check: `maps/woowzcore_java.vmf` has 6 nodraw solids, interior `-15328..15328` on all axes.
- Diff saved to `OTHER/AITRASH/patches/woowzcore_java_latest.diff` (reverse-apply check OK).
- Java mesh inventory and conversion checklist saved to `OTHER/AITRASH/context/java_mesh_inventory.md`.
- Ready OBJ sources verified with a normal/winding check: cube 24v/6f `64x64x64`, square 4v/1f `64x64x0`, floor 4v/1f `8192x0x8192`, `minNormalDot = 1`.
- Port research and plan saved to `OTHER/WOOWZCORE_JAVA_PORT_IDEAS.md`.

## PROJECT DOCUMENTATION (2026-12-12)

- Whole-addon orientation written to `context/PROJECT_MAP.md`: repo state, boot order, all 68 Lua modules with line counts, entities, maps, models, materials, sounds, convars, net strings, hooks, data tables, conventions, gotchas, verification commands and a lookup index.
- Use `[System.IO.File]::ReadAllLines(path).Length` for line counts; `Measure-Object -Line` undercounts UTF-8.
- Repo is dirty by design (141 changes, `GOOFY/` deleted locally). Never revert unrelated work.
- Java HUD textures are currently missing from the mounted tree; see the corrected asset note in the HUD section and `context/PROJECT_MAP.md` §8.
- Target file unchanged by this pass: SHA-256 `3F0000E329E46C396D4542BDA724BB82203AB2A7958FB76FEE6D11BD8281629F`.

## LATEST PASS (2026-12-17): gmm_stilllife

- `lua/entities/gmm_stilllife.lua`:
  - Aggression chance/timers reduced (`CalmStartChance=5`, calm 60-120 s, attack 4-8 s); `ResolveAggroTarget` targets all alive players/NPCs/NextBots within 700 except `gmm_stilllife`, attacker becomes aggro target on damage, and hostile target-lost state still hunts nearby enemies.
  - Target permanently bound at spawn (`MimicBound`, `MimicTargetSteamID`); no reselection after target disconnects/dies; same player rebinds on `PlayerInitialSpawn`.
  - Own chat history saved client-side only in `garrysmod/data/chat_history.txt` (max 40 own lines). Legacy `gmm/phrases_*.dat` removed on startup. Stilllife fetches target history via request/response net messages (`gmm_sl_hist_add/req/res`), caches in `MimicPhrases` + in-memory `HistoryMemory`; last list survives target disconnect; empty responses do not wipe cache.
  - Speech blocked after own death and while copied target is dead; global speech cooldown 10-18 s, autonomous 60-110 s, other speech triggers lowered. Syntax OK, CRLF 4236/0, `git diff --check` clean. In-engine retest pending.
### gmm_stilllife follow-up (2026-12-17)
- Legacy `phrases_*.dat` are no longer deleted; local history file is `garrysmod/data/chat_history.dat`.
- Copied nickname is slightly, permanently distorted once on bind (`SlightlyDistortNickname`, UTF-8-safe swap/repeat/homoglyph) and reused in chat/AI.
- Chat nickname is pale warm yellow with one letter in soft orange; message text remains light.- Correction: local chat history path is `garrysmod/data/gmm/chat_history.dat` (all data in `gmm/`, `.dat` only).
### Fixes (2026-12-17)
- `gmm_stilllife` chat nickname: single `chat.AddText(unpack(...))` instead of per-character calls → no line breaks.
- AI rate-limit (HTTP 402): no more retry storm; waits the reported seconds + 1, decrements attempt counter, retries after cooldown. Max 7 rate-limit waits before giving up.
### AI model + labels (2026-12-17)
- No model parameter is ever sent to Pollinations: `Req.Model` and URL model handling removed; `Ask` 4th arg is ignored (`_ModelIgnored`).
- AI scene labels are English: Distance, Gaze, Condition, Object, Class, Position, Durability.
### AI URL cleanup (2026-12-17)
- `BuildRequestUrl` sends only `https://text.pollinations.ai/<encoded prompt + [v:salt]>` — no query params.
- Server-side Pollinations Classic outage confirmed via curl (bare URL and `?model=openai-fast` both return 400 invalid model `openai/gpt-6-luna:classic`); error is not caused by query params.

## ANOMALY DISABLE FIX (2026-12-18)

- Error: `shared/anomalies.lua:649: attempt to index a nil value` inside `net.Receive("gmm_AnomalyToggleDisabled")`.
- Fix: server-authoritative `GMM.Anomaly.DisabledMask` (`GetDisabledMask` / `GMM_S.Func.SetAnomalyDisabledMask`); handler never touches `GetConVar`, only toggles the bit and broadcasts `gmm_AnomalyState` with the list + mask.
- `gmm_anomaly_disabled` convar is created inside the `SERVER` block only; optional archive persistence synced through `SetInt` + change callback. Client reads the mask from the net packet (`GMM.Anomaly.DisabledMask` updated too).
- `utilities_anomalies.lua`: layout key now includes `DisabledMask`, rows rebuild and percentages/titles refresh after toggle; `DrawCheckBox` nil-guarded; dead `ActiveWeight` loop removed.
- `FireAnomaly` silences selection error when all anomalies are disabled; manual firing of disabled anomalies still allowed.
- Verified: `luajit loadfile` OK, `git diff --check` clean, `anomaly_toggle_smoke.lua` -> `ANOMALY_TOGGLE_SMOKE_OK`.

## ANOMALY ALL-DISABLED / SILENCE (2026-12-18)

- Problem: with every anomaly unchecked the timer kept firing empty selections; the UI hid the anomaly rows because `AllDisabled` was not a list status, and nothing signaled the state.
- Shared/server (`lua/gmm/shared/anomalies.lua`):
  - `GetAnomalyStatus` returns `"AllDisabled"` when every entry is masked off (after `Fast`/`Empty`); `SendAnomalyState` now uses stored `State.NextTotal` for the timer total (updated on reset, fast stop, normal/rare/silence scheduling) instead of recomputing the interval.
  - Regular and rare timer branches call `GMM_S.Func.FireSilence()` when the active list is empty; manual `FireAnomalyByKey`, fast events and `gmm_AnomalyFire` still work while all anomalies are disabled.
  - `SetAnomalyDisabledMask` broadcasts `gmm_AnomalyNotice` ("Все аномалии отключены. Вместо них наступает ТИШИНА.") on the transition to all-disabled; client `gmm_AnomalyNotice` prints a gold `[GMM]` chat line.
  - Hidden `Silence` event (`ТИШИНА`) is NOT in `GMM.Anomaly.List`; `FireSilence` calls `GMM_S.Anomaly.Silence` and records `LastKey = "Silence"`, `LastTitle = "ТИШИНА"`, `LastSource = "Silence"`. `UnlockAnomaly`, `gmm_AnomalyStudyAnnounce`, `gmm_anomaly Silence` and autocomplete handle it specially; `LastSource` displays as `тишина`.
- New server `lua/gmm/server/anomalies/silence.lua`: `GMM_S.Anomaly.Silence` broadcasts `gmm_Anomaly_Silence` with a 7-10 second duration, calls `CatchAll("Silence")` and logs `[GMM] [ANOMALY] SILENCE EVENT TRIGGERED: ALL ANOMALIES ARE DISABLED.` (auto-loaded by `anomalies_core.lua`).
- New client `lua/gmm/client/anomaly_silence.lua` (included from `lua/gmm/bootstrap_client.lua`): receiver sets `GMM_C.Silence`, runs `stopsound`, emits `ambient/creatures/town_scared_breathing1.wav`, adds the `Наступает ТИШИНА...` chat line; `RenderScreenspaceEffects` desaturates/dims the view and `HUDPaint` draws the dark overlay plus `ТИШИНА` / `ВСЕ АНОМАЛИИ ОТКЛЮЧЕНЫ`.
- UI `lua/gmm/client/utilities_anomalies.lua`: added `AnomalyStatusInfo.AllDisabled` (`SILENCE`, warning, timer, text), `AnomalySourceNames.Silence`, `AnomalyListStatuses.AllDisabled = true` (so rows and checkboxes remain visible/re-enableable), and `GetFastSubject`/`GetLastSubject` display `ТИШИНА (Silence)` without discovery gating.
- Verification: `luajit loadfile` SYNTAX_OK for all touched Lua files + smoke; `git diff --check` clean; headless `OTHER/AITRASH/debug/anomaly_toggle_smoke.lua` -> `ANOMALY_TOGGLE_SMOKE_OK` (now also invokes the captured `gmm_AnomalyTimer` callback while all disabled, checks `FireSilence` state/broadcast, client notice/state/silence receivers and effect expiry). Verification log: `OTHER/AITRASH/debug/anomaly_silence_verify.txt`.
- Fingerprints (SHA-256): `anomalies.lua` 1159 lines / 39842 bytes / CRLF+BOM / `5E7A240201DEE0739E7EF9D48177AA7BF93F9A9695329D261CDEABA803B04EF9`; `utilities_anomalies.lua` 702 lines / 29249 bytes / CRLF+BOM / `BAFF1DD7E13A9BC420C9912CAC1A1952D4688BEAA52BC3B7D7181500B459FC6A`; `server/anomalies/silence.lua` 40 lines / 1113 bytes / CRLF+BOM / `B5B2461FD3403E1F0E78FBF6EBA6879383EEE190DEA0947C5FBB8ED679DA516A`; `client/anomaly_silence.lua` 152 lines / 4640 bytes / CRLF+BOM / `F126E3915F28254DB4A54583F5B0B131C126C28D611E607D32F25E5C674DEE6D`; `bootstrap_client.lua` 73 lines / 2142 bytes / CRLF / `FC075BF712C00296CDAEC18A0E0885A654B9C0D9E0FF967CF58EC5A94E12E91D`.
- Open: needs in-engine check on a live client (status card/rows, gold chat notice, `ТИШИНА` overlay/desaturation and audio).

## BATCH 2026-12-23 (STILLLIFE / F5099CD / GHOST / RADIO / COMMANDS / TIMER)

- Still Life (`lua/entities/gmm_stilllife.lua`): stronger eye twitch and head-bone fallback, shared `GMM.Func.IsAiDisabled()`/`IsIgnorePlayers()` from `bootstrap.lua`, playback-rate freeze on `ai_disabled`, smoother movement/stare behavior, and flight follow when the target player is already flying (`MOVETYPE_NOCLIP`/`MOVETYPE_FLY`/`FL_FLY`) — no separate `gmm_stilllife_fly` convar.
- f5099cd (`lua/gmm/shared/map_f5099cd.lua`): UTF-8-safe plea wrapping, growing upward HUD box capped to ~62% width, wrapped 3D2D plea.
- Ghost anomaly (`lua/gmm/shared/map_horror.lua`, `lua/gmm/server/anomalies/ghost.lua`, `lua/gmm/shared/anomalies.lua`): server-generated synced ghost specs broadcast to all clients; clients spawn identical stationary ghosts. Horror concommands removed.
- Radio (`lua/gmm/client/environment.lua`, `lua/entities/gmm_radio.lua`): radio acts as a full music source — `Ambient.RadioMute` fades ALL map ambient channels (including `music = true`) to 0 while a radio is audible, returns after 3s, playlist ducks under radio; `NotifyAmbientRadioAudible` also accepts `SamplerChannel`.
- Still Life follow-up (`lua/entities/gmm_stilllife.lua`): player-target sound paths suppressed (`IsTargetPlayer`); watched state suppresses eye/head twitch and normalizes ghost playback rate; deterministic baseline flexes merged into seed plan without overriding sparse distortions, `ApplyPermanentDistortions` applies them, client `CachedSeed` rebuilds layers/ghosts on seed change; duplicator support (`Allow`, `OnEntityCopyTableFinish` strips runtime refs, `OnDuplicated` reapplies seed distortions); `FindHandBoneMatrix` prefers `anim_attachment_RH`, legacy 180/90 rotation only for fallback hand bones.
- Horror cleanup (`lua/gmm/shared/map_horror.lua`, `map_never_see.lua`): removed remaining `gmm_horror_enable`/`gmm_horror_debug`, `DrawDebug` and stale hook suppression; `H.IsActive` uses `H.Config.Enabled`. `OTHER/AITRASH/debug/horror_smoke.lua` updated and passes `HORROR_SMOKE_OK`.
- Verified: LuaJIT loadfile OK on all 13 touched Lua files, BOM/CRLF/LF preserved, `git diff --check` clean for batch files (only pre-existing `OTHER/IDEAS.md` trailing whitespace); log in `OTHER/AITRASH/debug/batch_2026-12-23_verify.txt`, patch in `OTHER/AITRASH/patches/batch_2026-12-23.diff`.
- Commands (`lua/gmm/shared/commands.lua`, `lua/gmm/shared/achievements.lua`, `lua/gmm/shared/convars.lua`): client-side wrappers + net requests for nav load, core reset, verification reset (client DATA), maze reset (client DATA, server realm fixed), achievement unlock/reset, reset all confirm; timer convars allowed for anomaly admins.
- Timer UI (`lua/gmm/client/utilities_anomalies.lua`, `lua/gmm/shared/convars.lua`): min/max interval card shown only when the shared ConVar Condition `AllAnomalies` passes (`GMM.ConVars.CanUse` on both timer convar defs: Core completed + every anomaly discovered), editing limited to anomaly admins; panel layout key tracks unlocked anomaly count.
- Verified: LuaJIT loadfile OK on all 12 touched Lua files, BOM/CRLF/LF preserved, `git diff --check` clean for batch files; log in `OTHER/AITRASH/debug/batch_2026-12-23_verify.txt`, patch in `OTHER/AITRASH/patches/batch_2026-12-23.diff`.
- Open: pending manual checks in `OTHER/AITRASH/TESTING.md`; changes uncommitted.
- 2026-12-23 (LATEST): Radio distance fade + Still Life flight/weapon/duplicator fixes.
  - `lua/gmm/client/environment.lua` + `lua/entities/gmm_radio.lua`: radio now fades ambients by distance from player to radio (`ActiveRadios` table with pos/range/expire per radio); `NotifyRadioAudible` passes position and `MaxRange`; `UpdateAmbientMix` computes per-radio mute factor from `CameraPosition:Distance(Radio.pos)/Radio.range` so walking away restores ambient smoothly, no longer global mute across the map.
  - `lua/entities/gmm_stilllife.lua`: `BodyUpdate` uses `self:GetVelocity()` during flight for proper animation speed instead of loco velocity (zero for `MOVETYPE_FLY`); `FindHandBoneMatrix` prefers `ValveBiped.Anim_Attachment_RH` bone matrix directly (local space, more stable than `GetAttachment` world space), `RenderHeldWeaponPass` applies 180/90 correction only for fallback bones and adds 4-unit forward offset for attachment alignment; `OnEntityCopyTableFinish` no longer strips `DT.MimicTarget`, `OnDuplicated` re-binds to restored `MimicTarget` if still valid/alive, otherwise selects new mimic target (preserves saved seed/distortions).
  - Verified: LuaJIT loadfile OK on all 13 batch files; horror smoke `HORROR_SMOKE_OK`; `git diff --check` clean; changes uncommitted; no in-engine smoke test. README phrase appended.