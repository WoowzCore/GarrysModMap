-- Headless smoke test for lua/gmm/shared/map_horror.lua
-- Run: luajit OTHER/AITRASH/debug/horror_smoke.lua

-- ---------------------------------------------------------------- vector/angle
local VMT = {}
VMT.__index = {
    Dot = function(a, b) return a.x * b.x + a.y * b.y + a.z * b.z end,
    Cross = function(a, b)
        return setmetatable({
            x = a.y * b.z - a.z * b.y,
            y = a.z * b.x - a.x * b.z,
            z = a.x * b.y - a.y * b.x
        }, VMT)
    end,
    Length = function(a) return math.sqrt(a.x * a.x + a.y * a.y + a.z * a.z) end,
    LengthSqr = function(a) return a.x * a.x + a.y * a.y + a.z * a.z end,
    DistToSqr = function(a, b)
        local dx, dy, dz = a.x - b.x, a.y - b.y, a.z - b.z
        return dx * dx + dy * dy + dz * dz
    end,
    Normalize = function(a)
        local l = math.sqrt(a.x * a.x + a.y * a.y + a.z * a.z)
        if l > 0 then a.x, a.y, a.z = a.x / l, a.y / l, a.z / l end
        return a
    end,
    GetNormalized = function(a)
        local l = math.sqrt(a.x * a.x + a.y * a.y + a.z * a.z)
        if l <= 0 then return setmetatable({ x = 0, y = 0, z = 0 }, VMT) end
        return setmetatable({ x = a.x / l, y = a.y / l, z = a.z / l }, VMT)
    end,
    ToScreen = function(a) return 100, 100, true end
}
VMT.__add = function(a, b) return setmetatable({ x = a.x + b.x, y = a.y + b.y, z = a.z + b.z }, VMT) end
VMT.__sub = function(a, b) return setmetatable({ x = a.x - b.x, y = a.y - b.y, z = a.z - b.z }, VMT) end
VMT.__mul = function(a, b)
    if type(b) == "number" then return setmetatable({ x = a.x * b, y = a.y * b, z = a.z * b }, VMT) end
    if type(a) == "number" then return setmetatable({ x = b.x * a, y = b.y * a, z = b.z * a }, VMT) end
    return setmetatable({ x = a.x * b.x, y = a.y * b.y, z = a.z * b.z }, VMT)
end
VMT.__div = function(a, b)
    if type(b) == "number" then return setmetatable({ x = a.x / b, y = a.y / b, z = a.z / b }, VMT) end
    return setmetatable({ x = a.x / b.x, y = a.y / b.y, z = a.z / b.z }, VMT)
end
VMT.__unm = function(a) return setmetatable({ x = -a.x, y = -a.y, z = -a.z }, VMT) end
VMT.__eq = function(a, b) return a.x == b.x and a.y == b.y and a.z == b.z end
VMT.__tostring = function(a) return string.format("Vector(%f %f %f)", a.x, a.y, a.z) end

function Vector(x, y, z) return setmetatable({ x = x or 0, y = y or 0, z = z or 0 }, VMT) end

local AMT = {}
AMT.__index = {
    Forward = function(a)
        local p, y = math.rad(a.p), math.rad(a.y)
        return Vector(math.cos(p) * math.cos(y), math.cos(p) * math.sin(y), -math.sin(p))
    end,
    Right = function(a)
        local y = math.rad(a.y)
        return Vector(math.sin(y), -math.cos(y), 0)
    end
}
function Angle(p, y, r) return setmetatable({ p = p or 0, y = y or 0, r = r or 0 }, AMT) end

function Color(r, g, b, a) return { r = r, g = g, b = b, a = a or 255 } end
function IsValid(v) return v ~= nil and v.Valid ~= false end

math.Clamp = function(v, lo, hi) if v < lo then return lo end if v > hi then return hi end return v end
math.Rand = function(a, b) return a + math.random() * (b - a) end
math.atan2 = math.atan2 or math.atan

-- ---------------------------------------------------------------- world stub
local T = {
    Time      = 100,
    Block     = false,
    Normal    = nil,
    Light     = 0,
    Draws     = 0,
    Sounds    = 0,
    Hooks     = {},
    Commands  = {},
    Convars   = {},
    Models    = {}
}

local Player = {
    Valid = true,
    pos   = Vector(0, 0, 0),
    eye   = Vector(0, 0, 64),
    ang   = Angle(0, 0, 0),
    fov   = 90,
    flash = false
}
function Player:EyePos() return self.eye end
function Player:EyeAngles() return self.ang end
function Player:GetPos() return self.pos end
function Player:GetFOV() return self.fov end
function Player:FlashlightIsOn() return self.flash end

function LocalPlayer() return Player end
function RealTime() return T.Time end

hook = {}
concommand = {}
file = {}

function hook.Add(name, id, fn) T.Hooks[name .. "|" .. id] = fn end
function hook.Remove(name, id) T.Hooks[name .. "|" .. id] = nil end
function hook.GetTable()
    local out = {}
    for k, v in pairs(T.Hooks) do
        local a, b = k:match("^(.-)|(.*)$")
        out[a] = out[a] or {}
        out[a][b] = v
    end
    return out
end
function concommand.Add(name, fn) T.Commands[name] = fn end

function CreateClientConVar(name, default) T.Convars[name] = default end
function GetConVar(name)
    local value = T.Convars[name]
    if value == nil then return nil end
    return {
        GetBool = function() return value ~= "0" end,
        GetString = function() return value end
    }
end

util = {}
render = {}

function util.IsValidModel() return true end
function util.PrecacheModel() end
function util.TraceLine(t)
    local s, e = t.start, t.endpos
    if not T.Block then return { Hit = false, HitPos = e, HitNormal = Vector(0, 0, 1) } end
    local d = e - s
    local mid = s + d * 0.5
    local n = T.Normal or d:GetNormalized() * -1
    return { Hit = true, HitPos = mid, HitNormal = n }
end

function Material(path)
    return { path = path, IsError = function() return false end }
end
function CreateMaterial(name, kind, keys)
    return { path = keys["$basetexture"], IsError = function() return false end }
end
function file.Exists(path) return type(path) == "string" and (path:find("pisechnik/face%d+%.vtf$") ~= nil or path:find("horror/%d+%.png$") ~= nil) end

function render.GetLightColor(pos)
    local v = T.Light
    return Color(v, v, v, 255)
end
function render.SetMaterial() end
function render.DrawSprite(pos, w, h, col) T.Draws = T.Draws + 1 end
function render.SetBlend() end
function render.SetColorModulation() end

function EmitSound(path, pos, level, pitch, volume) T.Sounds = T.Sounds + 1 end

RENDERGROUP_TRANSLUCENT = 1
RENDERMODE_TRANSALPHA = 1
MASK_SOLID_BRUSHONLY = 1

function ClientsideModel(path, group)
    local ent = {
        Valid = true,
        pos = Vector(0, 0, 0),
        ang = Angle(0, 0, 0),
        Draws = 0
    }
    function ent:SetNoDraw() end
    function ent:SetPlaybackRate() end
    function ent:LookupSequence() return 0 end
    function ent:SetSequence() end
    function ent:SetCycle() end
    function ent:SetPos(p) self.pos = p end
    function ent:SetAngles(a) self.ang = a end
    function ent:SetupBones() end
    function ent:SetColor(c) self.col = c end
    function ent:SetRenderMode() end
    function ent:DrawModel() self.Draws = self.Draws + 1; T.Draws = T.Draws + 1 end
    function ent:Remove() self.Valid = false end
    T.Models[#T.Models + 1] = ent
    return ent
end

-- ---------------------------------------------------------------- load target
CLIENT = true
SERVER = false
GMM = { Maps = { Dark = true } }

local path = arg and arg[1] or "lua/gmm/shared/map_horror.lua"
local chunk, err = loadfile(path)
if not chunk then error("LOAD FAILED: " .. tostring(err)) end
chunk()

local H = GMM.Horror
assert(H ~= nil, "GMM.Horror missing")
assert(H.Type.PEEKER == 1 and H.Type.SHADOW == 3 and H.Type.CRAWLER == 4, "type table")
assert(H.IsActive() == true, "should be active on Dark")

local Think = assert(T.Hooks["Think|gmm_horror_think"], "Think hook missing")
local Draw = assert(T.Hooks["PostDrawTranslucentRenderables|gmm_horror_draw"], "draw hook missing")

local function Tick(dt)
    T.Time = T.Time + (dt or 0.11)
    Think()
end

-- 1) spawn in darkness with wall hit
T.Block = true
T.Normal = Vector(0, 0, 0)
local g = H.ForceSpawn(H.Type.PEEKER)
assert(g ~= nil, "peeker spawn failed")
assert(H.GetGhostCount() == 1, "ghost count after spawn")
assert(H.GetDarkness(Player.eye) > 0.9, "darkness at player")

-- 2) render pass draws the face
for i = 1, 8 do Tick(0.11) end
T.Draws = 0
Draw(false, false)
assert(T.Draws > 0, "no sprite drawn")
print("SPAWN_OK draws=" .. T.Draws)

-- 3) direct look fades and despawns
T.Block = false
local to = g.Pos - Player.eye
Player.ang = Angle(0, math.deg(math.atan2(to.y, to.x)), 0)
local guard = 0
while H.GetGhostCount() > 0 and guard < 100 do
    Tick(0.11)
    guard = guard + 1
end
assert(H.GetGhostCount() == 0, "stared ghost did not despawn")
print("STARE_OK ticks=" .. guard)

-- 4) light is safe: no spawn, fear decays
T.Block = true
T.Light = 255
H.Reset()
assert(H.IsSafe() == true, "light should be safe")
assert(H.GetDarkness(Player.eye) == 0, "light darkness must be 0")
local before = H.GetGhostCount()
for i = 1, 40 do Tick(0.11) end
assert(H.GetGhostCount() == 0, "ghost spawned in light")
assert(H.GetFear() == 0, "fear in light")
print("LIGHT_OK ghosts=" .. before .. "->" .. H.GetGhostCount())

-- 5) darkness raises fear and spawns over time
T.Light = 0
H.Reset()
Player.ang = Angle(0, 0, 0)
local spawned = 0
for i = 1, 300 do
    Tick(0.11)
    if H.GetGhostCount() > spawned then spawned = H.GetGhostCount() end
end
assert(H.GetFear() > 0.2, "fear did not rise in darkness: " .. tostring(H.GetFear()))
assert(spawned >= 1, "no ghost spawned in 33s of darkness")
print(string.format("DARK_OK fear=%.2f max_ghosts=%d sounds=%d", H.GetFear(), spawned, T.Sounds))

-- 6) shadow uses a clientside model silhouette
H.Clear()
T.Normal = Vector(0, 0, 1)
local sh = H.ForceSpawn(H.Type.SHADOW)
assert(sh ~= nil, "shadow spawn failed")
for i = 1, 8 do Tick(0.11) end
T.Draws = 0
Draw(false, false)
assert(T.Draws > 0, "shadow drew nothing")
assert(T.Models[1] ~= nil and T.Models[1].DrawModel ~= nil, "model missing")
print("SHADOW_OK model_draws=" .. T.Models[1].Draws)

-- 7) crawler spawns with sprite size
H.Clear()
T.Normal = Vector(0, 0, 1)
local cr = H.ForceSpawn(H.Type.CRAWLER)
assert(cr ~= nil, "crawler spawn failed")
assert(cr.H > 0 and cr.W > 0 and cr.MoveSpeed == 55, "crawler should use full-body sprite with crawl speed")

-- 8) silence override forces observers even in light and cleans up
T.Light = 255
T.Block = true
T.Normal = Vector(0, 0, 1)
H.Reset()
assert(H.SetSilence(true, 3) == true, "silence override did not enable")
local SilenceSeen = 0
for i = 1, 80 do
    Tick(0.11)
    if H.GetGhostCount() > SilenceSeen then SilenceSeen = H.GetGhostCount() end
end
assert(SilenceSeen > 0, "silence override did not spawn in light")
assert(H.GetFear() > 0.1, "silence override did not raise fear in light")
assert(H.SetSilence(true, 5) == true, "silence override level update failed")
local Cleanup = assert(T.Hooks["PostCleanupMap|gmm_horror_cleanup"], "cleanup hook missing")
Cleanup()
assert(H.GetGhostCount() == 0 and H.GetFear() == 0, "cleanup did not clear silence observers")
assert(H.SetSilence(false) == false, "silence override did not disable")
print("SILENCE_OK ghosts=" .. SilenceSeen)

-- 9) config enable and shutdown cleanup
H.Config.Enabled = false
assert(H.IsActive() == false, "config disable ignored")
H.Config.Enabled = true
assert(H.IsActive() == true, "config enable ignored")
local Shutdown = assert(T.Hooks["ShutDown|gmm_horror_shutdown"], "ShutDown hook missing")
Shutdown()
assert(T.Hooks["Think|gmm_horror_think"] == nil, "think not removed")
assert(T.Hooks["PostDrawTranslucentRenderables|gmm_horror_draw"] == nil, "draw not removed")
assert(not IsValid(T.Models[1]), "shadow model not removed")
print("SHUTDOWN_OK")

-- 10) removed commands
assert(T.Commands["gmm_horror_force"] == nil and T.Commands["gmm_horror_clear"] == nil and T.Commands["gmm_horror_reset"] == nil, "removed commands still registered")
assert(T.Convars["gmm_horror_enable"] == nil and T.Convars["gmm_horror_debug"] == nil, "removed convars still registered")
print("HORROR_SMOKE_OK")
