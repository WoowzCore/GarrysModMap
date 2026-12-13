# GMM PROJECT MAP — orientation file for AI agents

Last updated: 2026-12-12. Everything below is measured from the working copy,
not guessed. If a number disagrees with the code, trust the code.

This file answers: what the addon is, how it boots, what every file/folder is
for, where the conventions live, and where the traps are. Read it before
touching anything. Task-specific state lives in `state/CURRENT.md` and
`history.md`; the asset checklist is in `context/java_mesh_inventory.md`.

---

## 1. Identity and repo state

- Project: **GarrysModMap (GMM)** — a Garry's Mod addon, NOT a website.
- Repo root: `W:\Programs\Steam\steamapps\common\GarrysMod\garrysmod\addons\GarrysModMap`
- Git: branch `main`, HEAD `4852db4` ("ебанный вувзкор джава чё так сложно с ним").
- Tracked files: 1154. Untracked: 35. Dirty (modified/deleted): 141.
- Warning: the working tree already contains **unrelated user edits and many
  `D GOOFY/...` deletions**. Never `git checkout .`, `git restore .` or commit
  wholesale. Only touch the files the task names.
- The `GOOFY/` folder is tracked in git but **deleted in the working tree**.
  There is a separate mounted addon at `..\GOOFY` — do not confuse them.
- Project rules for code style and lore: `OTHER/AGENTS.md` (Russian). Read it
  before generating Lua. It is the source of truth for style and the AITRASH
  protocol.

## 2. What GMM is (30 seconds)

A lore-driven sandbox/GMod map collection. `GMM` is a shared namespace,
`GMM_S` server, `GMM_C` client. Maps are concrete/liminal spaces with an
"anomaly" system, custom NPCs/entities, custom HUDs per map, and several
map-specific Lua subsystems (`map_*.lua`). The Java and Unity maps are
separate retro-engine ports driven from Lua because the geometry alone is not
enough.

## 3. Top-level layout

| Path | Purpose |
|---|---|
| `lua/` | all gameplay code (see §5) |
| `maps/` | 12 `.bsp` + 12 `.vmf` map sources |
| `models/` | 31 `.mdl` (+vvd/vtx/phy). 136 files under `woowz11/` |
| `materials/` | live materials: ~197 files (7 subfolders) |
| `materials_DISABLED/` | 380 quarantined materials, including the Java/woowzcore set |
| `sound/` | 28 `.wav`, all under `woowz11/` |
| `particles/` | `insect_fx.pcf` |
| `resource/fonts/` | `bloodraw.ttf`, `VT323.ttf` |
| `gamemodes/gmm_maps/gmm_maps.txt` | gamemode registration |
| `GOOFY/` | tracked but deleted locally; separate broken fork |
| `OTHER/` | docs, AITRASH memory, BLEND sources, promo, compile settings |
| `README.md`, `IGNORE.txt`, `logo.png`? | repo root extras |

`OTHER/` contents:
- `AGENTS.md` — hard project rules (style, lore, console, AITRASH).
- `IDEAS.md` — feature ideas.
- `INFO.md` — short project info.
- `WOOWZCORE_JAVA_PORT_IDEAS.md` — Java port research/plan.
- `WOOWZCORE_JAVA_MODELS.md` — user-facing Russian model conversion list.
- `AITRASH/` — agent memory (this folder). Not part of runtime.
- `BLEND/` — 102 files: `.blend`, QC/SMD precedents for existing MDLs.
- `COMPILE_SETTINGS/` — 2 files.
- `PROMO/` — 39 promo images.

## 4. Boot flow (load order)

1. `lua/autorun/gmm_autorun.lua` — `AddCSLuaFile("gmm/bootstrap.lua")` on
   server, then `include("gmm/bootstrap.lua")` on both realms.
2. `lua/gmm/bootstrap.lua`:
   - Removes every hook whose name starts with `gmm_` (hot-reload safety).
   - Creates `GMM`, `GMM.Func`, resolves `GMM.CurrentMap` and `GMM.Maps`.
   - Defines `GMM.Constant`, `GMM.Valid`, anomaly/void/entity gates,
     workshop-extra detection, completion flags.
   - Creates `GMM_S`/`GMM_C`, then `IncludeBoth(...)` in this exact order:
     `virus_detect`, data tables (`anomaly_sounds`, `anomaly_spawn`,
     `crybird_talk`, `map_assets`, `musics`, `tablet_content`,
     `toiletman_talk`), `convars`, `playermodels`, `graphic_zones`,
     `commands`, `anomalies`, `hud_golu`, `ai`, then
     `map_woowzcore_unity`, `map_woowzcore_java`, `map_f5099cd`, `map_horror`.
   - Server: `AddCSLuaFile` for all `gmm/client/*.lua`, then includes
     `bootstrap_server.lua`. Client: includes `bootstrap_client.lua`.
   - Finally `other`, `achievements`, and `map_never_see` only on that map.
3. `bootstrap_client.lua` includes: warning, hud, network, environment,
   particle, debug, graphic, void, anomaly_render, the four `utilities_*`
   files and `utilities.lua`.
4. `bootstrap_server.lua`: adds fonts to the download list, includes doors,
   props, entity_schedule, utilities_core; on `Start` (after `GMM.Valid`)
   includes `server/network.lua` and `server/anomalies_core.lua`, hooks
   `PostCleanupMap` → `GMM_S.DetectMapEntities()`.

Key consequence: **shared map files are included on both realms and on every
map**. Every `map_*.lua` must self-gate on `GMM.Maps.<Key>` and on
`SERVER`/`CLIENT`. Nothing is lazily loaded.

## 5. Lua module map

69 `.lua` files, ~59 713 lines (excluding the deleted `GOOFY/` fork).
Line counts are `ReadAllLines` (accurate, unlike `Measure-Object -Line`).

### Boot
| File | Lines | Purpose |
|---|---:|---|
| `lua/autorun/gmm_autorun.lua` | 3 | entry point |
| `lua/gmm/bootstrap.lua` | 288 | namespaces, map keys, constants, include order |
| `lua/gmm/bootstrap_client.lua` | 72 | client include list |
| `lua/gmm/bootstrap_server.lua` | 54 | server include list, font downloads, Start |

### `lua/entities/` (10 entities, all shared inside one file each)
| File | Lines | Purpose |
|---|---:|---|
| `gmm_bombbox.lua` | 857 | "Wнat тbe бox?" bomb entity |
| `gmm_crybird.lua` | 2200 | Crybird NPC/entity (monitoring bird) |
| `gmm_magnet.lua` | 761 | P0LAR1TY C0RE magnet |
| `gmm_pavelzombie.lua` | 3849 | Pavel zombie nextbot AI |
| `gmm_radio.lua` | 2297 | radio with menu, music, net |
| `gmm_sentient_glass.lua` | 794 | sentient glass plates |
| `gmm_sphere.lua` | 532 | sphere entity |
| `gmm_stilllife.lua` | 3968 | still-life entity (largest entity) |
| `gmm_tablet.lua` | 711 | tablet UI entity |
| `gmm_toiletman.lua` | 1734 | toiletman entity |

### `lua/gmm/client/`
| File | Lines | Purpose |
|---|---:|---|
| `anomaly_render.lua` | 1265 | render-glitch post effect driven by net |
| `debug.lua` | 811 | F3 debug overlay (fonts, panels) |
| `environment.lua` | 243 | ambient sounds + particles per map |
| `graphic.lua` | 103 | water/void screen effects |
| `hud.lua` | 98 | chooses/draws the active HUD |
| `network.lua` | 49 | periodic `gmm_Get_ServerData` request |
| `particle.lua` | 92 | insect/rain particle emitters |
| `think.lua` | 18 | global client Think, camera position |
| `utilities.lua` | 432 | shared UI helpers, fonts |
| `utilities_achievements.lua` | 253 | achievements settings tab |
| `utilities_anomalies.lua` | 651 | anomalies settings tab |
| `utilities_convars.lua` | 596 | convar settings tab |
| `utilities_core.lua` | 3101 | core settings / terminal UI (largest client file) |
| `void.lua` | 236 | Void visual effect |
| `warning.lua` | 537 | unknown-map integration warning + music |

### `lua/gmm/data/` (static tables, shared)
| File | Lines | Purpose |
|---|---:|---|
| `anomaly_sounds.lua` | 306 | sound pools per anomaly |
| `anomaly_spawn.lua` | 209 | spawn model pools |
| `crybird_talk.lua` | 560 | Crybird dialogue lines |
| `map_assets.lua` | 158 | per-map sounds, props, effects |
| `musics.lua` | 251 | music URLs / table |
| `tablet_content.lua` | 521 | tablet screen content |
| `toiletman_talk.lua` | 338 | toiletman dialogue |

### `lua/gmm/server/`
| File | Lines | Purpose |
|---|---:|---|
| `anomalies_core.lua` | 267 | anomaly scheduler + registry core |
| `doors.lua` | 34 | door lock checks |
| `entity_schedule.lua` | 674 | NPC/entity scheduling, fear behavior |
| `map_toiletmap.lua` | 95 | `toiletmap` spawner |
| `network.lua` | 80 | server data sync to clients |
| `prikols.lua` | 99 | gags, Default-map trigger |
| `props.lua` | 47 | prop helpers (shake) |
| `utilities_core.lua` | 83 | phantom-use net, misc helpers |
| `anomalies/awaken.lua` | 883 | living props/ragdolls |
| `anomalies/interact.lua` | 216 | button/interactable anomalies |
| `anomalies/magnet.lua` | 218 | magnet anomaly |
| `anomalies/modify.lua` | 503 | model/material modification |
| `anomalies/playsound.lua` | 98 | sound anomaly |
| `anomalies/renderglitch.lua` | 76 | render glitch trigger |
| `anomalies/shake.lua` | 162 | prop shake |
| `anomalies/spawnentity.lua` | 309 | spawn entity anomaly |
| `anomalies/teleport.lua` | 303 | player teleport |
| `anomalies/vanish.lua` | 159 | vanish / delete |

### `lua/gmm/shared/`
| File | Lines | Purpose |
|---|---:|---|
| `achievements.lua` | 623 | achievement registry, sync, notify |
| `ai.lua` | 1960 | AI subsystem (documented API at top) |
| `anomalies.lua` | 962 | anomaly registry + shared core |
| `commands.lua` | 80 | console commands (`gmm_nav_load`) |
| `convars.lua` | 555 | convar framework + all definitions |
| `graphic_zones.lua` | 819 | zone-based graphics/water |
| `hud_golu.lua` | 1053 | GOLU HUD |
| `map_f5099cd.lua` | 1698 | f5099cd alpha-map subsystem |
| `map_horror.lua` | 651 | Dark horror map: light/dark observers (PEEKER, DARKFACE, SHADOW, CRAWLER) + WHISPER |
| `map_never_see.lua` | 11003 | maze map subsystem (largest file in repo) |
| `map_woowzcore_java.lua` | 3159 | **current target**: Java port (HUD, camera, wrap, scene) |
| `map_woowzcore_unity.lua` | 2270 | Unity level 0 subsystem + HUD |
| `other.lua` | 1459 | freeze/ice net, shared helpers |
| `playermodels.lua` | 15 | registers custom player models |
| `virus_detect.lua` | 152 | error sound ("virus") |

## 6. Maps

`GMM.Maps` keys (from `bootstrap.lua`) and their map files:

| Key | Map name | BSP in repo |
|---|---|---|
| `Default` | `gmm_garrymod_map_by_woowz_map_garry_game` | yes |
| `Flood` | `..._flooded_water_blob` | yes |
| `Old` | `..._old_alpha_beta` | yes |
| `Real` | `..._real_rp_normal` | yes |
| `Dark` | `..._dark_horror_night` | yes |
| `Goofy` | `..._help_me` | no (mounted `GOOFY` addon) |
| `Pavel` | `..._pavel_pis_tv` | yes |
| `Nastol` | `..._pre_memories_nastolgic` | yes |
| `Backrooms` | `..._backrooms_liminal_yellow` | yes |
| `Multiplayer` | `gmm_multiplayer_test` | yes |
| `f5099cd` | `gmm_garrymod_0_f5099cd` | no (external) |
| `NeverSee` | `i_will_never_see_it_again` | yes |
| `WoowzCoreUnityLevel0` | `woowzcore_unity_level_0` | yes |
| `WoowzCoreJava` | `woowzcore_java` | yes |
| `SToilet` | `toiletmap` | no (external) |

12 BSPs are present. `map_garry_game` is the base. `.vmf` sources exist for all
12 local maps; the Java one is `maps/woowzcore_java.vmf` (18 832 bytes).
BSPs are huge (37–77 MB); never load them into context.

## 7. Models (`models/`, 31 MDLs)

- `golu/skull_hud.mdl` — HUD skull.
- `props_interiors/bed.mdl`.
- `woowz_map/prikol/le_bird.mdl`, `le_sponge.mdl`, `le_sponge_rag_player.mdl`.
- `woowz11/barrel_metal*.mdl` (5 variants incl. broken/open/lid).
- `woowz11/box_cardboard.mdl`, `box_cardboard_open.mdl`,
  `cardboard_lifesize_person.mdl`.
- `woowz11/product_metal_{bread_bin,fastener,handbrake,ring_long}.mdl`.
- `woowz11/player/`: `pavelpistv.mdl`, `pisechnik.mdl`, `pisechnik_arms.mdl`,
  `pisechnik_stilllife.mdl`, `woowzcore_player.mdl`.
- `woowz11/other/`: `anims.mdl`, `broken_statue.mdl`, `skysphere.mdl`,
  `sphere.mdl`, `woowzcore_compass.mdl`, `woowzcore_statue.mdl`.
- `woowz11/other/source/`: `briefcase001a_exploded.mdl`, `toilet.mdl`,
  `winerack_small.mdl`, `wood_table.mdl`.
- `woowz11/scene/source/` — **OBJ only, no MDL yet**: `woowzcore_cube.obj`,
  `woowzcore_floor.obj`, `woowzcore_square.obj` (waiting for user conversion).

Model source precedents/QC/SMD live in `OTHER/BLEND/`.
Every MDL normally has `.vvd`, `.dx80.vtx`, `.dx90.vtx`, and `.phy` when solid.

## 8. Materials

Live `materials/` (7 dirs, ~197 files):
- `golu/` 14 — HUD skull etc.
- `models/` 5.
- `particle/` 4.
- `skybox/` 6 — `black{bk,dn,ft,lf,rt,up}.vmt` (custom black skybox).
- `vgui/entities/` 20 — icon VMT/VTF for the 10 GMM entities.
- `woowz11/` 140 — `pavelpistv` 50, `pisechnik` 57, `props` 27, `other` 6.
- `woowz_map/prikol/` 8 — flesh/skin materials.

`materials_DISABLED/woowz_map/gm_garrymod_map_by_woowz_map_garry_game/`
(380 files) mirrors content that is currently switched off:
- `decal/` 98, `icons/` 14, `model/` 49, `other/` 41, `painting/` 20,
  `particle/` 2, `png/` 4, `wallpaper/` 16, `woowzcore/` 48.
- `woowzcore/` holds the WoowzCore palette: `concrete`, `crystal*`,
  `gray`, `black`, `wireframe`, `chromotest*`, `glow*`, `1x1`, `planks_vertex`,
  `concrete_vertex`, `local_position/*`, `textmeshpro`, `animation`.
- `woowzcore/java/` currently holds **only** `desktop.png`, `sky2.png`,
  `sky.vmt`, `sky.vtf`.

**Important gap:** the Java HUD Lua references
`woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/java/`
`windowgui.png`, `font.png`, `buttons.png` (and the compass material). Those
files are **not present anywhere in the repo or in `addons/`** right now. They
must be supplied/moved into a mounted materials path before the Java HUD can
render correctly. Do not assume the summary that says they already exist —
verify on disk first.
- Existing useful VMTs for scene props: `woowzcore/concrete`, `crystal`,
  `crystal2..4`, `gray`, `black`, `wireframe`, `chromotest`, `glow`, `glow2`.

## 9. Sounds, particles, fonts

- `sound/woowz11/`: `ambient/fluorescent_lamp.wav`; `music/`
  (`concrete_halls`, `greetings`, `ManiyaVelichiaGOLUFUNNY`);
  `other/` (`popy`, `siren`, `tada`, `virus`);
  `pavelzombie/voice1..voice20.wav`.
- `particles/insect_fx.pcf` (insects + rain emitter).
- `resource/fonts/bloodraw.ttf`, `VT323.ttf` (server adds both to downloads).

## 10. Convars (`shared/convars.lua`)

Framework: `GMM.ConVars.Add(Server, Type, Name, Default, Desc, Min, Max, Extra, Options)`
plus helpers `AddEnum`, `AddFlags`, `GetInt/GetFloat/GetBool/GetString`,
`GetFlagValue`, `HasFlag`, `CanUse`, glitch-text rendering. Client/server
stores live in `GMM.ConVars.Server` / `GMM.ConVars.Client`, short names in
`GMM.ConVars.ByName`. Prefix `gmm_convar_`.

Server (`true`):
- `anomalies` (enum 0/1/2), `anomalies_timer` (float 0.1–240, default 20),
  `anomalies_rare` (bool), `entities_unlock` (bool), `settings_unlock` (bool),
  `ai_debug` (bool).

Client (`false`):
- `void` (enum 0..3), `void_power` (0.01–30), `goofy_flashlight` (bool),
  `hud` (enum), `hud_force` (bool), `kaspersky_help_me` (enum 0..2),
  `debug_f3` (bool), `debug_f3_flags` (13 flags), `debug_showhit` (bool),
  `debug_hit_surfaces` (8 flags), `debug_showsounds` (bool).

`hud` enum maps to `GMM.Constant.HUD`:
`Default=0`, `f5099cd=1`, `WoowzCoreUnity=2`, `SIGTERM=3`, `GOLU=4`,
`WoowzCoreJava=5`. The Java HUD only draws when this convar equals
`GMM.Constant.HUD.WoowzCoreJava` (label "WoowzCore Java"), or the map default
when `hud_force` is off.

Conditions: `Core`, `NoGoofy`, `HasGoofy`, `Maze`, `Darkmaze` (see
`GetCondition`). `CanUse` gates options by condition.

## 11. Network strings

~66 `util.AddNetworkString` registrations. Grouped:
- Achievements: `gmm_achievement_claim`, `_sync_data`, `_unlock_notify`.
- Anomalies: `gmm_Anomaly*` (ChatNotice, Discovered, Fire, FireResult, Reset,
  State, StateRequest, StudyAnnounce), `gmm_Anomaly_RenderGlitch`,
  `gmm_Anomaly_Magnet`.
- Maze (`map_never_see`): `GMM_Maze_*` — EntEvent, EntGone, Ents, Explore,
  Explored, Gate, GlitchLevel, GlitchPill, Heal, Hurt, Init, Link, MaxGlitch,
  Part, PartSync, Phase, Reset, Respawn, Showroom, State, SyncMusic, Tablet,
  ToMenu, Win.
- Core/terminal: `gmm_ClientInfo`, `gmm_Get_ServerData`, `gmm_Send_ServerData`,
  `gmm_SetServerConVar`, `gmm_SyncNav`, `gmm_RequestSyncNav`,
  `gmm_corelock_ai_verdict`, `gmm_CoreLock_Denied`, `gmm_CoreLock_Ready`,
  `gmm_CoreReset`, `gmm_term_ai_query`, `gmm_term_ai_response`,
  `gmm_Term_SecurityOverload`, `gmm_Dev_GhostPlea`, `gmm_Dev_RequestGhost`,
  `gmm_Dev_White`.
- HUD: `gmm_hud_req_hp`, `gmm_hud_sync_hp`.
- Entities: `gmm_crybird_chat`, `gmm_crybird_farewell`, `gmm_radio_action`,
  `gmm_radio_ended`, `gmm_PhantomUse`, `gmm_PlayerUsedConfirm`.
- Freeze: `gmm_Freeze_Ice`, `gmm_Freeze_Kill`, `gmm_Freeze_Unfreeze`.
- Misc: `gmm_wc2_sync_music`.

Search with `rg 'AddNetworkString'` before adding new ones.

## 12. Hooks used (partial, ~50 names)

`AdjustMouseSensitivity`, `AllowPlayerPickup`, `CalcView`,
`CalcViewModelView`, `CanDrive`, `CanPlayerSuicide`, `CanPlayerUnfreeze`,
`CanProperty`, `CanTool`, `ContextMenuOpen`, `CreateEntityRagdoll`,
`CreateMove`, `DoPlayerDeath`, `DrawDeathNotice`, `DrawOverlay`,
`entity_killed`, `EntityEmitSound`, `EntityRemoved`, `EntityTakeDamage`,
`FinishMove`, `GetFallDamage`, `GetMotionBlurValues`, `GravGunOnPickedUp`,
`GravGunPickupAllowed`, `GravGunPunt`, `HUDDrawTargetID`, `HUDPaint`,
`HUDShouldDraw`, `InitPostEntity`, `InputMouseApply`, `Move`,
`NetworkEntityCreated`, `OnEntityCreated`, `OnEntityWaterLevelChanged`,
`OnLuaError`, `OnPlayerHitGround`, `OnSpawnMenuOpen`, `OnViewModelChanged`,
`PhysgunDrop`, `PhysgunPickup`, `player_death`, `player_hurt`,
`PlayerBindPress`, `PlayerCanPickupItem`, `PlayerCanPickupWeapon`,
`PlayerDeath`, ... plus timers and `PostCleanupMap`.

All GMM hooks use the `gmm_` prefix, snake_case after it.

## 13. Data tables (`gmm/data/`)

Loaded on both realms before anything else. Shapes:
- `GMM.Data.AnomalySounds` — `Common` + per-anomaly arrays.
- `GMM.Data.AnomalySpawn` — `Common` + lists of spawnable models.
- `GMM.Data.CryBirdTalk` — dialogue keyed by state.
- `GMM.Data.MapAssets.Sounds/Props/...` — entries are
  `{{MapKeys...}, {payload...}}`; see `map_assets.lua` line 3 comment.
- `GMM.Data.Musics` — named URLs.
- `GMM.Data.Tablet` — tablet pages.
- `GMM.Data.ToiletTalk` — dialogue.

`map_assets.lua` is also explicitly `AddCSLuaFile`d server-side.

## 14. Global namespaces and coding conventions

From `OTHER/AGENTS.md` (enforce these):
- Namespaces: `GMM` shared, `GMM_S` server, `GMM_C` client.
- Pure Lua 5.1: no `!=`, `&&`, `||`, `!`, no `//` or `/* */`, no `continue`,
  no `goto`. Use `~=`, `and`, `or`, `not`, `if`.
- VM limits: ≤200 locals per scope, ≤60 upvalues per closure. Split big
  functions; group locals into tables.
- Naming: `PascalCase` for variables/functions; system temps `__Index`,
  `Angles__`; hooks/IDs `gmm_snake_case`.
- Console/debug output: English, ALL CAPS,
  `[GMM] [<MODULE>] <SYSTEM_DEBUG_MESSAGE>`. No Russian in console (tolerated
  only if unavoidable). No "AI/agent/generated" wording in code or comments.
- Comments inside function bodies: only visual separators
  `-- ----------------------------------------------------------------------`.
  A top-of-file API block is allowed. Code files open with the GOLU patch log:
  `--[[ GOLU // L-KERNEL ... SIGNATURE: L-KERNEL ]]`.
- Distance checks: `Vector:DistToSqr`, precompute `MaxDistSqr`.
- Avoid allocating `Vector`/`Angle`/`Color` in `Think`/`Tick`/`Render`.
- Dynamic list cleanup: iterate backwards `for i = #List, 1, -1 do`.
- Don't write `AddCSLuaFile()` in normal files; the bootstrap/entity convention
  handles it (except entity files).
- Config/cache/dumps: `garrysmod/data/gmm/`, extension `.dat`.
- Response format for patches: short API summary, local diff/snippet, literal
  anchor line and exact deletions — not whole files.

## 15. Persistence

- `data/gmm/maze_completed.dat`, `data/gmm/core_completed.dat`,
  `data/gmm/terminal_access.txt`.
- `data/gmm_darkmaze_access.txt` (legacy path; comment says it should move
  into `gmm/` + `.dat`).
- `GMM.Constant.ErrorPosition = Vector(-100000, -100000, -100000)`.

## 16. Map-specific subsystems

- `map_woowzcore_unity.lua` — Unity level 0: HUD + world logic.
- `map_woowzcore_java.lua` — **the active task**. Retro Java port:
  free-fly camera with 360° pitch inversion, view-model FOV compensation,
  camera ammo, prop spawn distance, 50 ms fire clamp, real-time bitmap HUD
  (`windowgui.png` frame, `Woowzcore GMM EDITION` title, FPS, decorative
  buttons, analog clock), real compass MDL in `cam.Start3D`, seamless world
  wrap at `±15328` from the VMF, border prop/NPC deletion. API block at the
  top of the file is authoritative.
- `map_f5099cd.lua` — the first alpha prototype map.
- `map_horror.lua` — Dark horror map only (`GMM.Maps.Dark`). Light is safe,
  darkness spawns client-side observers (corner face, faint face, black
  silhouette, low crawler) plus positional whispers; they fade when stared at.
- `map_never_see.lua` — the maze (11k lines): state machine, networking,
  particles, tablet, music.

## 17. WoowzCore Java subsystem — current facts

- Target: `lua/gmm/shared/map_woowzcore_java.lua`, 3159 lines, 100 379 bytes,
  UTF-8 BOM + CRLF. SHA-256
  `3F0000E329E46C396D4542BDA724BB82203AB2A7958FB76FEE6D11BD8281629F`.
- HUD gating: convar `hud` == `WoowzCoreJava` (5) or map default.
- HUD textures must use point sampling (`TEXTUREFLAGS_POINTSAMPLE`); title is
  exactly `Woowzcore GMM EDITION`; clock shows real local time.
- Clock face pivot = `floor(38*S), floor(562*S)` with `S = H/600` → at 1080p
  `(68, 1011)`. Hands are clockwise-wound `surface.DrawPoly` quads on
  `draw.NoTexture()` because counter-clockwise quads are culled.
  `DrawTexturedRectRotated` is wrong (crooked hands).
- Compass: `models/woowz11/other/woowzcore_compass.mdl` via `ClientsideModel`
  + `cam.Start3D`; do not override its material; remove on `ShutDown`;
  precache server-side.
- World: `WorldLimit=15328`, `WorldWrapSpan=30656`. Noclip span wrap, walk
  mode mirror within `WorldWalkMargin=24`, both in `FinishMove`. Border
  deletion via `WorldSpaceBounds()` every 0.5 s; `GMMJavaKeep` exempts.
- Skybox: nostalgic `desktop.png` screen-space stretch + `sky2.png` sky sphere;
  do not replace with the preview sky.
- Scene spawn is **blocked** on user-converted MDLs. Inventory:
  `context/java_mesh_inventory.md`; Russian checklist:
  `../WOOWZCORE_JAVA_MODELS.md`.

## 18. Known gotchas / traps

1. **Never trust `Measure-Object -Line`** for line counts here; it undercounts
   UTF-8 files. Use `[System.IO.File]::ReadAllLines(...).Length` or count
   LF bytes directly.
2. The target Lua is BOM + CRLF. Preserve both. `edit` preserves line endings;
   `write` may not — verify after overwriting.
3. `git status` is already dirty with 141 user changes. Do not revert others.
4. `materials_DISABLED/` is not mounted; a path that exists there is NOT
   available at runtime.
5. Java HUD textures (`windowgui.png`, `font.png`, `buttons.png`) and the
   compass VMT/VTF are currently absent — see §8.
6. `GMM.Maps.HelpMe`/`Goofy` and `f5099cd`/`toiletmap` maps are external, so
   their branches cannot be tested from this repo alone.
7. `map_never_see.lua` is 11k lines — never print it; grep.
8. BSPs are 37–77 MB — never read them.
9. PowerShell in this environment is Russian-locale Windows PowerShell; some
   regex/backtick quoting fails. Prefer `rg` with `\x22` for quotes and avoid
   backticks in double-quoted strings.
10. No Python. Use PowerShell/.NET for parsing (OBJ/FBX tooling already in
    `debug/`).

## 19. Verification commands (used in this repo)

- Lua syntax: `luajit -bl <file> NUL` or the saved result in
  `debug/woowzcore_java_syntax.txt` (`SYNTAX_OK`).
- HUD smoke: `luajit debug/hud_smoke.lua` → `HUD_SMOKE_OK draw_calls=<n>`
  (currently 235) and wrap assertions.
- Whitespace: `git diff --check` (must exit 0).
- Fingerprint: `Get-FileHash <file> -Algorithm SHA256`.
- Diff artifact: `git diff --output=OTHER/AITRASH/patches/woowzcore_java_latest.diff -- lua/gmm/shared/map_woowzcore_java.lua`;
  validate with `git apply --check --reverse <file>`.

## 20. External sources and temp workspace

- Upstream Java source: `https://github.com/Woowz11/Woowzcore-very-very-very-old`
  (`src/main/resources/assets/meshes/`). Scenes: `FirstScene`,
  `LightTestScene`, `ScriptTestScene` (no `PhysicTestScene` in this clone).
- Temp workspace (outside repo):
  `C:\Users\Woowz11\AppData\Local\Temp\opencode\woowz\` —
  `preview.png` reference, downloaded meshes under `meshes/`, render/probe
  scripts, `hud_smoke.lua` working copy.
- Workshop: addon id `3813588732`, extra `3776326993` (Goofy/HelpMe).

## 21. Git hygiene for agents

- Only stage/commit files the task names. The tree has unrelated deletions.
- AITRASH patches: always `git diff --output=<file> -- <path>`; never
  hand-edit a patch.
- Do not add `AITRASH/` to runtime packaging; it is meta-memory only.
- Keep `history.md` append-only (it is LF-only, no BOM).
- Update `state/CURRENT.md` and `INDEX.md` when task state changes.

## 22. Quick "where do I look" index

| I need... | Go to |
|---|---|
| boot/include order | `lua/gmm/bootstrap.lua` |
| map keys / gates | `lua/gmm/bootstrap.lua` lines 20–103 |
| convar names/values | `lua/gmm/shared/convars.lua` |
| anomaly list | `lua/gmm/shared/anomalies.lua` line 29 |
| achievement list | `rg 'GMM\\.Achievements\\.Register\\(' lua` |
| HUD dispatch | `lua/gmm/client/hud.lua` + `shared/hud_golu.lua` |
| Java port API | top 150 lines of `shared/map_woowzcore_java.lua` |
| Java mesh conversion | `AITRASH/context/java_mesh_inventory.md` |
| code style / lore | `OTHER/AGENTS.md` |
| model sources/QC | `OTHER/BLEND/` |
| entity behaviour | `lua/entities/gmm_*.lua` |
| server anomalies | `lua/gmm/server/anomalies/*.lua` |
| per-map assets | `lua/gmm/data/map_assets.lua` |

---

If something here contradicts the working copy, the working copy wins — fix
this file and add a `history.md` entry.
