# HORROR SUBSYSTEM — design and implementation record

Status: IMPLEMENTED in `lua/gmm/shared/map_horror.lua` (651 lines). User
curation applied; see §9a.
Date: 2026-12-12 (proposal) / 2026-12-13 (implementation).

Target file: `lua/gmm/shared/map_horror.lua` (new).
Map: `gmm_garrymod_map_by_woowz_dark_horror_night` → `GMM.Maps.Dark`.
**NOT** `i_will_never_see_it_again` / `GMM.Maps.NeverSee`, and **not** the
`darkmaze` subsystem. This is a separate, self-contained horror layer for the
dark horror night map only.
Include: `IncludeBoth("gmm/shared/map_horror.lua")` after the map files in
`lua/gmm/bootstrap.lua` (so `GMM.Maps` already exists).
Gate: `if not GMM.Maps.Dark then return end` (confirmed by user).

## 0. What already exists that we can reuse

- `map_never_see.lua` has a full sprite pipeline: `SpritePaths` +
  `Material(path, "noclamp smooth")` + `.png` fallback, `DrawSprite` with
  point filter, world-size billboards, missing-texture fallback. We copy the
  pattern, not the raycast code.
- `map_f5099cd.lua` uses `render.DrawSprite` / `render.DrawBeam` inside 3D
  passes; proven to work in this codebase.
- Live face textures already in the addon: `materials/woowz11/pisechnik/`
  `face1..face18` (VMT+VTF). Perfect temporary faces until the user draws new
  ones.
- Humanoid billboard: an `UnlitGeneric` texture with `$translucent/$vertexalpha/
  $vertexcolor/$nocull` (the disabled `other/darkmaze/player` is only a format
  example — we will NOT touch or depend on the maze map/subsystem).
- `graphic_zones.lua` already darkens the Dark map with a vignette
  (`gmm_Pisech_Dark`); horror effects must layer on top, not replace it.
- `map_assets.lua` already has Dark-map ambience (`town_moan1`, siren,
  greetings) and is the right place for extra sound entries if we want them
  centralized.

## 1. Core mechanic: "observation"

Every ghost is a world-space billboard (or a few special models). Once per
tick (or 10 Hz) we compute, for the local player:

```
Eye   = LocalPlayer():EyePos()
Fwd   = LocalPlayer():EyeAngles():Forward()
To    = Ghost.Pos - Eye
Dist  = To:Length()
Dir   = To / Dist
Dot   = Fwd:Dot(Dir)              -- 1 = dead center, 0 = 90 deg, -1 = behind
Trace = util.TraceLine({ start = Eye, endpos = Ghost.Pos,
                         filter = LocalPlayer(), mask = MASK_SOLID_BRUSHONLY })
Visible = (not Trace.Hit) and Dot > 0.15
```

Three zones:
- `Dot > 0.93` and `Visible` → **STARED**. Freeze position, fade alpha to 0,
  start `StareTimer`. If stared long enough, ghost despawns and respawns.
- `0.15 < Dot < 0.93` and `Visible` → **PERIPHERAL**. Render, slowly breathe,
  do not move. This is the "I saw something at the edge" moment.
- `Dot < 0.15` or `not Visible` → **UNOBSERVED**. Do not render (or render
  only when the map lets it), move/relocate.

This single rule produces the requested behavior: they watch you while you
cannot see them, and are gone the moment you look straight at them.

## 2. Ghost archetypes (pick what is норм)

| # | Name | What the player sees | How it works | Recommended |
|---|---|---|---|---|
| 1 | **Peeker** | A face half-hidden by a door frame / corner, watching. | Billboard placed just behind a wall edge; depth test naturally clips half the face. Fades when centered. | ★ core |
| 2 | **Wallface** | A face flat on a dark wall, like a stain. | `cam.Start3D2D` on the wall plane, oriented to the wall normal; only in low light (`render.GetLightColor`). Vanishes when looked at. | ★ core |
| 3 | **Eyes** | Two glowing points in darkness, blink, drift. | Two additive sprites (`sprites/light_glow02_add` or custom eye); blink by toggling alpha; vanish on direct look. | ★ core |
| 4 | **Shadow** | Tall dark humanoid at the end of a corridor. | Billboard silhouette (or `ClientsideModel` of `pisechnik.mdl` with dark color); Weeping Angel: moves toward you only when unobserved. | ★ core |
| 5 | **Doppelganger** | A copy of your playermodel standing still, facing you. | `ClientsideModel(ply:GetModel())`, dark material, no animation; fades on direct look. | ☆ strong |
| 6 | **Ceiling** | A face/body above a door or on the ceiling, peeking down. | Billboard high on the wall/ceiling, oriented/rolled; visible only when you are not looking up. | ☆ |
| 7 | **Crowd** | A row of faces far away in the dark, all turned to you. | 3–6 small billboards; fade out one by one as you sweep the view. | ☆ |
| 8 | **Whisperer** | Nothing visible; whispers/footsteps behind you that stop when you turn. | Client `EmitSound` at a position behind the player; `Dot < -0.2` triggers, `Dot > 0.2` stops. | ★ core (audio) |
| 9 | **Mimic** | An ordinary prop that, when you look away, is a face/creature for a moment. | Track a real prop near the player; swap in a face billboard when unobserved; restore on look. Server optional. | ☆ |
| 10 | **Crawler** | Low thing scuttling on the floor at the edge of view. | Low billboard near floor; moves only when unobserved; fast. | ☆ |
| 11 | **Breath** | Proximity breathing + heartbeat + camera sway; a face flashes if you spin around. | Distance to nearest ghost drives audio volume and a subtle `CalcView` roll; spin detection triggers a 0.15 s face flash. | ★ core (audio) |
| 12 | **Jumpscare** | Rare fullscreen face + sound + view punch. | `HUDPaint` fullscreen face for 0.2–0.4 s + `surface.PlaySound` + `ViewPunch`. | ☆ optional, low rate |

★ = core set (4 visual + 2 audio), ☆ = optional.

## 3. Pacing / escalation

A single `Fear` value 0..1 per player:
- rises while an unobserved ghost is within `StalkDistance` and while ghosts
  are active;
- falls when the player stares a ghost away or when no ghost is active;
- gates event density and intensity:
  - `Fear < 0.3` — rare peripheral Peeker, faint whispers.
  - `0.3..0.6` — Eyes, Shadow, more whispers, slight vignette pulse.
  - `0.6..0.85` — Wallface, Crowd, footsteps behind, camera sway.
  - `> 0.85` — Jumpscare chance, multiple ghosts, heavy audio.

Hard cooldowns: at most `MaxGhosts` (default 2) active, `SpawnMin..SpawnMax`
seconds between spawns, 15–30 s "safe" window after a jumpscare.

## 4. Spawning rules

- Candidate direction: player yaw + random angle outside the current FOV
  (`FOV/2 + 10 .. FOV/2 + 80` degrees), distance `250..900`.
- Trace eye → candidate with `MASK_SOLID_BRUSHONLY`:
  - if it hits a wall/floor, place the ghost `hitpos + normal * 8` (wall face)
    or on the floor (`hit.z + height/2`, billboard);
  - if no hit, skip.
- Reject positions closer than `MinPlayerDistance` (e.g. 120) to avoid
  spawning in the player's face.
- Ghost lifetime `LifeMin..LifeMax`, then fade and despawn.
- `UNOBSERVED` ghosts may relocate instead of walking: teleport to a new
  peripheral spot every `RelocateDelay` seconds. Shadow is the exception: it
  actually walks toward the player.

## 5. Rendering plan

- 3D billboards: `hook.Add("PostDrawTranslucentRenderables", ...)`, skip
  depth/skybox passes, `render.SetMaterial(mat)`,
  `render.DrawSprite(pos, w, h, color)`. Depth test gives natural occlusion
  and the "peeking from behind a corner" look.
- Wall faces: `cam.Start3D2D(pos, Angle(0, normalYaw, 0), scale)` +
  `surface.SetMaterial` + `surface.DrawTexturedRect`, inside the same 3D
  pass.
- Screen overlays: `HUDPaint` for jumpscare / static / corner face flash.
- Materials: load once at init with `Material(path, "noclamp smooth")`,
  fallback to `path .. ".png"`, then to a live pisechnik face. No
  `CreateMaterial` inside render hooks (known GMod trap, documented in
  `map_never_see`).
- Particles/beams not needed; keep draw calls low.
- Point filtering is optional: faces are painted, so `smooth` is fine;
  `render.PushFilterMag/TEXFILTER.POINT` only if the user draws pixel art.

## 6. Audio plan (no new assets required)

Stock HL2 sounds that should exist on any client:
- `ambient/creatures/town_moan1.wav` — distant moan (already used on Dark).
- `ambient/voices/...` — whispers (pick a few).
- `npc/footsteps/hardboot_generic1.wav` — steps behind.
- `player/heartbeat1.wav` — heartbeat at high fear.
- `ambient/atmosphere/...` — low drones.
All played client-side with `EmitSound` at a world position or `surface.PlaySound`
for UI scares. Custom sounds can be added later under
`sound/woowz11/horror/`.

## 7. Suggested config surface

```lua
GMM.Horror = {
    MapKeys      = {"Dark"},   -- confirm
    Enabled      = true,
    MaxGhosts    = 2,
    SpawnMin     = 6,
    SpawnMax     = 14,
    LifeMin      = 4,
    LifeMax      = 9,
    MinDistance  = 250,
    MaxDistance  = 900,
    MinPlayerDistance = 120,
    DirectLookDot = 0.93,
    PeripheralDot = 0.15,
    StareSeconds  = 1.2,
    FadeSpeed     = 3,
    FearEnabled   = true,
    AudioEnabled  = true,
    Jumpscare     = false,
    Debug         = false,
}
```
Client convars (debug only): `gmm_horror_debug`, `gmm_horror_force`,
`gmm_horror_disable`.

## 8. Asset plan

Live face path (user draws here):
```
materials/woowz_map/gm_garrymod_map_by_woowz_map_garry_game/horror/faces/face_01.png
...
```
VMT template (`UnlitGeneric`):
```
"UnlitGeneric" {
    "$basetexture" ".../horror/faces/face_01"
    "$translucent" 1
    "$vertexalpha" 1
    "$vertexcolor" 1
    "$nocull"      1
}
```
Until the files exist, fallback to `woowz11/pisechnik/face1..18` (already
live). Eyes: `sprites/light_glow02_add` or a custom `horror/eyes`. Shadow:
`horror/shadow` or `darkmaze/player` (move out of `materials_DISABLED`).

## 9. Technical notes / risks

- Pure client-side = per-player hallucinations, no network cost, no cleanup,
  no sync issues. Recommended for horror. Server part only if physical
  interactions (doors, props, light toggles) are wanted.
- On a multiplayer server each player sees their own ghosts; if the user wants
  everyone to see the same ghost, we need a net message + server ghost table.
- `render.DrawSprite` is camera-facing; wall-aligned faces need `cam.Start3D2D`.
- The map is already darkened by `graphic_zones.lua`; do not stack another
  fullscreen vignette, only short pulses.
- Avoid `math.random` inside render hooks; use a per-ghost seeded value or
  `RealTime()`-based hash so a face does not flicker per frame.
- No allocations (`Vector`, `Angle`, `Color`) per tick; precompute.
- Hook names `gmm_horror_*`; console logs English ALL CAPS.
- Remove hooks on `ShutDown` for cleanliness (bootstrap also clears `gmm_`).

## 9a. CURATION RESULT (user verdicts, 2026-12-12)

User reviewed the 12 archetypes. Final accepted set:

| Verdict | Archetype | Result |
|---|---|---|
| OK | 1 Peeker | implemented |
| CHANGED | 2 Wallface | rejected as "dark spot on a wall"; replaced by DARKFACE: a faint face that materialises only in darkness, never glued to geometry |
| REJECTED | 3 Eyes | "not scary, replaced by a face" |
| OK | 4 Shadow | implemented (weeping-angel: moves only unobserved) |
| REJECTED | 5 Doppelganger | "still life already exists, do not duplicate" |
| REJECTED | 6 Ceiling | "sounds like nonsense" |
| REJECTED | 7 Crowd | "1 is enough" |
| OK | 8 Whisperer | implemented (positional moan behind the player) |
| REJECTED | 9 Mimic | "living-prop anomaly already exists" |
| OK | 10 Crawler | implemented |
| REJECTED | 11 Breath | "junk" |
| REJECTED | 12 Jumpscare | "definitely no" |

Global rule from the user: **light is safe, darkness is the horror zone.**
The observers must exist only in darkness, so the player is permanently
paranoid in dark areas and calms down in lit ones.

Implemented set = PEEKER, DARKFACE, SHADOW, CRAWLER, WHISPER (no jumpscares,
no damage, no doppelgangers, no eyes, no living props).

## 10. Answers and remaining questions

Answered / decided:
- Map: `gmm_garrymod_map_by_woowz_dark_horror_night` (`GMM.Maps.Dark`) only.
- Archetypes: see §9a curation table.
- Tone: atmosphere only; no jumpscares, no damage, no death.
- Global rule: darkness = observers, light = safety.
- Faces: `pisechnik/face1..18` are the temporary fallback; new drawings go to
  `materials/woowz_map/.../horror/faces/face_01..08.png` and are picked up
  automatically.
- Local hallucinations only (client-side).

Still open:
- Should it also run on other maps later, or stay Dark-only?
- Sync ghosts between players (server table + net message) or keep per-player?
- Density: current config is `MaxGhosts = 3`, 7-16 s between spawns. Calm or
  more aggressive?
