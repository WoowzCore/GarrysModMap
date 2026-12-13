-- Headless smoke test for the WoowzCore Java HUD.
local RealTimeValue = 100.0

math.Clamp = function(v, minv, maxv)
    if v < minv then return minv end
    if v > maxv then return maxv end
    return v
end
math.Round = function(v) return math.floor(v + 0.5) end

function isnumber(v) return type(v) == "number" end
function isstring(v) return type(v) == "string" end
function isangle(v) return istable(v) and v.p ~= nil and v.y ~= nil and v.r ~= nil end
function istable(v) return type(v) == "table" end
function isvector(v) return istable(v) and v.x ~= nil and v.y ~= nil and v.z ~= nil end
function IsValid(v) return v ~= nil and v.Valid ~= false end
function Color(r, g, b, a) return { r = r, g = g, b = b, a = a } end
local AngleMeta = { __index = { RotateAroundAxis = function(self) return self end } }
function Angle(p, y, r) return setmetatable({ p = p, y = y, r = r }, AngleMeta) end
local VectorMeta = { __index = { } }
VectorMeta.__add = function(a, b) return setmetatable({ x = a.x + b.x, y = a.y + b.y, z = a.z + b.z }, VectorMeta) end
function Vector(x, y, z) return setmetatable({ x = x, y = y, z = z }, VectorMeta) end
function CurTime() return RealTimeValue end
function RealTime() return RealTimeValue end
function FrameTime() return 1 / 60 end
function ScrW() return 1920 end
function ScrH() return 1080 end
engine = { TickInterval = function() return 1 / 66 end }
function LocalPlayer()
    return {
        Valid = true,
        EyeAngles = function() return Angle(0, 90, 0) end,
        GetActiveWeapon = function() return nil end,
        GetViewPunchAngles = function() return Angle(0, 0, 0) end,
        SetViewPunchAngles = function() end
    }
end

local DrawCalls = 0

draw = { NoTexture = function() end }
cam = { Start3D = function() end, End3D = function() end }
render = {
    SuppressEngineLighting = function() end,
    ResetModelLighting = function() end,
    SetViewPort = function() end,
    SetLightingMode = function() end,
    SetBlend = function() end,
    SetModelLighting = function() end
}
BOX_FRONT = 0
BOX_BACK = 1
BOX_RIGHT = 2
BOX_LEFT = 3
BOX_TOP = 4
BOX_BOTTOM = 5

local CompassFake = nil
function ClientsideModel()
    if CompassFake == nil then
        CompassFake = {
            Valid = true,
            SetNoDraw = function() end,
            SetPos = function() end,
            SetAngles = function() end,
            DrawModel = function() DrawCalls = DrawCalls + 1 end
        }
    end
    return CompassFake
end

surface = {
    SetMaterial = function() end,
    SetDrawColor = function() end,
    DrawTexturedRectUV = function(x, y, w, h, u0, v0, u1, v1)
        DrawCalls = DrawCalls + 1
        assert(type(x) == "number" and type(y) == "number", "bad rect")
        assert(type(u0) == "number" and type(v0) == "number" and type(u1) == "number" and type(v1) == "number", "bad uv")
    end,
    DrawTexturedRectRotated = function(x, y, w, h, r)
        DrawCalls = DrawCalls + 1
        assert(type(x) == "number" and type(y) == "number" and type(w) == "number" and type(h) == "number", "bad rotated rect")
        assert(type(r) == "number", "bad rotation")
    end,
    DrawPoly = function(poly)
        DrawCalls = DrawCalls + 1
        assert(type(poly) == "table" and #poly >= 3, "bad poly")
        for i = 1, #poly do
            assert(type(poly[i].x) == "number" and type(poly[i].y) == "number", "bad poly point " .. i)
        end

        local area = 0

        for i = 1, #poly do
            local a = poly[i]
            local b = poly[i % #poly + 1]
            area = area + (a.x * b.y - b.x * a.y)
        end

        assert(area >= 0, "poly must be clockwise, area=" .. tostring(area))
    end,
    DrawCircle = function(x, y, radius, r, g, b, a)
        DrawCalls = DrawCalls + 1
        assert(type(x) == "number" and type(y) == "number" and type(radius) == "number", "bad circle")
        assert(radius > 0, "bad circle radius")
        assert(type(r) == "number" and type(g) == "number" and type(b) == "number" and type(a) == "number", "bad circle color")
    end
}

local function FakeMaterial()
    return {
        IsError = function() return false end,
        GetTexture = function()
            return { GetName = function() return "gmm_fake_texture" end }
        end
    }
end

function Material() return FakeMaterial() end
function CreateMaterial() return FakeMaterial() end

GMM = {
    Maps = { WoowzCoreJava = true },
    Constant = { HUD = { WoowzCoreJava = 5 } },
    ConVars = {
        GetInt = function() return 5 end,
        GetBool = function() return false end
    }
}

hook = { Add = function() end, Remove = function() end, Run = function() return nil end, GetTable = function() return {} end }
net = { Receive = function() end, Start = function() end, Send = function() end, SendToServer = function() end }
concommand = { Add = function() end }
weapons = { Register = function() end, GetStored = function() return nil end, Get = function() return nil end }
player = { GetAll = function() return {} end }
timer = { Simple = function() end, Create = function() end }
GAMEMODE = {}
GMM.DevBuild = { UI = { Render = function() end } }

TEXT_ALIGN_LEFT = 0
TEXT_ALIGN_CENTER = 1
TEXT_ALIGN_RIGHT = 2
TEXT_ALIGN_TOP = 3
TEXT_ALIGN_BOTTOM = 4

CLIENT = true
SERVER = false

local file, err = loadfile("W:/Programs/Steam/steamapps/common/GarrysMod/garrysmod/addons/GarrysModMap/lua/gmm/shared/map_woowzcore_java.lua")
assert(file, err)
file()

assert(GMM.Hud.WoowzCoreJava, "HUD missing")

for i = 1, 5 do
    RealTimeValue = RealTimeValue + 0.25
    GMM.Hud.WoowzCoreJava()
end

local WrapX = GMM.Java.WrapWorldPosition(Vector(15329, 0, 5), 0, 0, false)
assert(WrapX ~= nil and WrapX.x == -15327 and WrapX.y == 0, "world wrap +X failed")
local WrapY = GMM.Java.WrapWorldPosition(Vector(0, -15329, 5), 0, 0, false)
assert(WrapY ~= nil and WrapY.y == 15327 and WrapY.x == 0, "world wrap -Y failed")
assert(GMM.Java.WrapWorldPosition(Vector(0, 0, 0), 0, 0, false) == nil, "world wrap should ignore inside points")

local WalkX = GMM.Java.WrapWorldPosition(Vector(15312, 0, 5), 100, 0, true)
assert(WalkX ~= nil and WalkX.x == -15312, "walk wrap +X failed")
local WalkY = GMM.Java.WrapWorldPosition(Vector(0, -15312, 5), 0, -100, true)
assert(WalkY ~= nil and WalkY.y == 15312, "walk wrap -Y failed")
assert(GMM.Java.WrapWorldPosition(Vector(15312, 0, 5), 0, 0, true) == nil, "walk wrap must not fire without outward wish")
assert(GMM.Java.WrapWorldPosition(Vector(15312, 0, 5), -100, 0, true) == nil, "walk wrap must not fire while walking back")
assert(GMM.Java.WrapWorldPosition(Vector(100, 100, 5), 100, 100, true) == nil, "walk wrap must not fire at the center")

print("HUD_SMOKE_OK draw_calls=" .. DrawCalls)
