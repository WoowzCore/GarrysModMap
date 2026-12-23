--[[ ======================================================================
    GOLU // L-KERNEL
    PATCH: HORROR SUBSYSTEM
    INTENT: DARKNESS-BOUND OBSERVERS FOR gmm_garrymod_map_by_woowz_dark_horror_night
    STATUS: OPTIMIZED
    SIGNATURE: L-KERNEL
]]--

--[[ ======================================================================
    GMM: HORROR MAP SUBSYSTEM
    STRICT PURE LUA 5.1. SHARED FILE.
    MAP: gmm_garrymod_map_by_woowz_dark_horror_night (GMM.Maps.Dark)

    Light is safe. Darkness is the only place the observers can exist.
    They watch from the edge of vision and are gone when stared at.

    OPEN API
    GMM.Horror.IsActive()
        RETURNS TRUE WHEN THE CONFIG AND CLIENT CONVAR ALLOW THE LAYER.
    GMM.Horror.GetDarkness(Pos)
        0 = LIT, 1 = PITCH BLACK. USES THE MAP LIGHTMAP AND THE FLASHLIGHT.
    GMM.Horror.IsSafe()
        TRUE WHEN THE LOCAL PLAYER STANDS IN LIGHT.
    GMM.Horror.GetFear()
        0..1 PARANOIA LEVEL. RISES IN DARKNESS, FALLS IN LIGHT.
    GMM.Horror.GetGhostCount()
        NUMBER OF ACTIVE OBSERVERS.
    GMM.Horror.ForceSpawn(Type)
        DEBUG. SPAWNS ONE OBSERVER, TYPE OPTIONAL.
    GMM.Horror.Clear()
        REMOVES ALL OBSERVERS.
    GMM.Horror.Reset()
        CLEARS OBSERVERS, FEAR, SPAWN AND WHISPER TIMERS.
    GMM.Horror.SetSilence(Active, Level)
        FORCES OBSERVERS WHILE THE SILENCE ANOMALY IS ACTIVE.

    OBSERVERS
    PEEKER   FULL-BODY APPARITION AT A WALL CORNER, PERIPHERAL ONLY.
    DARKFACE LARGE FAINT APPARITION MATERIALISING IN DARKNESS.
    SHADOW   BLACK HUMANOID SILHOUETTE, MOVES ONLY UNOBSERVED.
    CRAWLER  LOW APPARITION NEAR THE FLOOR, MOVES ONLY UNOBSERVED.
    WHISPER  POSITIONAL MOAN BEHIND THE PLAYER, DARKNESS ONLY.

    SPRITE IMAGES (H.FacePaths) ARE FULL-BODY GHOSTS (PNG), NOT JUST FACES.
    THEIR ASPECT RATIO IS KEPT AND THEY STAND ON THE FLOOR.

    RULES
    DIRECT LOOK (DOT > DirectLookDot) FREEZES AND FADES THE OBSERVER.
    PERIPHERAL (DOT > PeripheralDot) KEEPS IT ALIVE.
    UNOBSERVED (DOT BELOW OR OCCLUDED) LETS SHADOW AND CRAWLER MOVE.
    FLASHLIGHT CONE AND LIT SURFACES BURN OBSERVERS OUT.
    STANDING IN LIGHT STOPS SPAWNS AND DRAINS FEAR.
]]--

if not GMM then return end

local DarkMap = (GMM.Maps ~= nil and GMM.Maps.Dark == true)

GMM.Horror = GMM.Horror or {}
local H = GMM.Horror

H.Type = {
    PEEKER   = 1,
    DARKFACE = 2,
    SHADOW   = 3,
    CRAWLER  = 4
}

H.Config = {
    MapKey             = "Dark",
    Enabled            = true,
    MaxGhosts          = 3,
    SpawnMin           = 7,
    SpawnMax           = 16,
    LifeMin            = 5,
    LifeMax            = 12,
    MinDistance        = 260,
    MaxDistance        = 950,
    MinPlayerDistance  = 150,
    DirectLookDot      = 0.92,
    PeripheralDot      = 0.10,
    StareSeconds       = 1.4,
    FadeSpeed          = 2.6,
    DarkThreshold      = 0.18,
    LitThreshold       = 0.40,
    SafeThreshold      = 0.30,
    FlashlightDot      = 0.86,
    FlashlightRange    = 1400,
    FearRise           = 0.045,
    FearFall           = 0.025,
    FaceAlpha          = 0.88,
    DarkFaceAlpha      = 0.32,
    WhisperMin         = 9,
    WhisperMax         = 22,
    ShadowModel        = "models/woowz11/player/pisechnik.mdl",
    Debug              = false
}

-- PNG-спрайты призраков в полный рост (путь без расширения .png).
-- Клади файлы в materials/woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/horror/.
H.FacePaths = {
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/horror/1",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/horror/2",
    "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/horror/3",
}

local function Clamp(Value, Min, Max)
    if Value < Min then return Min end
    if Value > Max then return Max end
    return Value
end

if SERVER then
    util.PrecacheModel(H.Config.ShadowModel)

    local function SyncedFloorZ(Pos, IgnorePly)
        local Tr = util.TraceLine({
            start  = Pos + Vector(0, 0, 40),
            endpos = Pos - Vector(0, 0, 360),
            filter = IgnorePly,
            mask   = MASK_SOLID_BRUSHONLY
        })
        if Tr ~= nil and Tr.Hit and Tr.HitNormal.z > 0.7 then return Tr.HitPos.z end
        return nil
    end

    local function SyncedWallSpot(P, Ang, Dist)
        local Eye = P:EyePos()
        local Dir = Angle(0, Ang, 0):Forward()
        local Tr = util.TraceLine({ start = Eye, endpos = Eye + Dir * Dist, filter = P, mask = MASK_SOLID_BRUSHONLY })
        if Tr == nil or not Tr.Hit then return nil end
        local Normal = Tr.HitNormal
        if Normal.z > 0.7 then return nil end
        local Probe = Tr.HitPos + Normal * 6
        local Tangent = Normal:Cross(Vector(0, 0, 1))
        if Tangent:LengthSqr() < 0.01 then
            Tangent = Normal:Cross(Vector(0, 1, 0))
        end
        Tangent:Normalize()
        local TrA = util.TraceLine({ start = Probe, endpos = Probe + Tangent * 70, filter = P, mask = MASK_SOLID_BRUSHONLY })
        local TrB = util.TraceLine({ start = Probe, endpos = Probe - Tangent * 70, filter = P, mask = MASK_SOLID_BRUSHONLY })
        local HitA = TrA ~= nil and TrA.Hit
        local HitB = TrB ~= nil and TrB.Hit
        local Shift = 0
        if HitA and not HitB then
            Shift = -22
        elseif HitB and not HitA then
            Shift = 22
        end
        return Probe + Tangent * Shift, Normal
    end

    local function SyncedFloorSpot(P, Ang, Dist)
        local Eye = P:EyePos()
        local Dir = Angle(0, Ang, 0):Forward()
        local Tr = util.TraceLine({ start = Eye, endpos = Eye + Dir * Dist, filter = P, mask = MASK_SOLID_BRUSHONLY })
        if Tr == nil or not Tr.Hit then return nil end
        if Tr.HitNormal.z < 0.5 then return nil end
        return Tr.HitPos + Vector(0, 0, 6), Tr.HitNormal
    end

    local function SyncedOpenSpot(P, Ang, Dist)
        local Eye = P:EyePos()
        local Dir = Angle(0, Ang, 0):Forward()
        local EndPos = Eye + Dir * Dist
        local Tr = util.TraceLine({ start = Eye, endpos = EndPos, filter = P, mask = MASK_SOLID_BRUSHONLY })
        if Tr ~= nil and Tr.Hit then
            return Tr.HitPos - Tr.HitNormal * 28, Tr.HitNormal
        end
        return EndPos, Vector(0, 0, 1)
    end

    H.GenerateSyncedGhostSpecs = function(Count)
        Count = math.floor(tonumber(Count) or 0)
        if Count < 1 then return {} end

        local Players = {}
        for _, Ply in ipairs(player.GetAll()) do
            if IsValid(Ply) and Ply:Alive() then
                Players[#Players + 1] = Ply
            end
        end
        if #Players == 0 then return {} end

        local Specs = {}
        local Types = { H.Type.PEEKER, H.Type.DARKFACE, H.Type.SHADOW, H.Type.CRAWLER }
        local Attempts = 0
        local MaxAttempts = Count * 24

        while #Specs < Count and Attempts < MaxAttempts do
            Attempts = Attempts + 1

            local P = Players[math.random(#Players)]
            local Type = Types[math.random(#Types)]
            local FOV = P:GetFOV()
            local BaseAng = P:EyeAngles().y
            local Side = 1
            if math.random() < 0.5 then Side = -1 end
            local Offset = FOV * 0.5 + math.Rand(15, 85)
            local Ang = BaseAng + Side * Offset
            local Dist = math.Rand(H.Config.MinDistance, H.Config.MaxDistance)

            local Pos, Normal
            if Type == H.Type.SHADOW or Type == H.Type.CRAWLER then
                Pos, Normal = SyncedFloorSpot(P, Ang, Dist)
            elseif Type == H.Type.DARKFACE then
                Pos, Normal = SyncedOpenSpot(P, Ang, Dist)
            else
                Pos, Normal = SyncedWallSpot(P, Ang, Dist)
                if Pos == nil then
                    Pos, Normal = SyncedOpenSpot(P, Ang, Dist)
                end
            end

            if Pos ~= nil and Pos:DistToSqr(P:GetPos()) >= H.Config.MinPlayerDistance * H.Config.MinPlayerDistance then
                local DrawOffsetZ = 0
                local BottomAnchored = (Type == H.Type.PEEKER or Type == H.Type.DARKFACE or Type == H.Type.CRAWLER)

                if BottomAnchored then
                    local FloorZ = SyncedFloorZ(Pos, P)
                    if FloorZ ~= nil then
                        Pos = Vector(Pos.x, Pos.y, FloorZ)
                        DrawOffsetZ = 40
                    end
                end

                local MatCount = #H.FacePaths
                if MatCount < 1 then MatCount = 1 end

                Specs[#Specs + 1] = {
                    Type        = Type,
                    Pos         = Pos,
                    Normal      = Normal or Vector(0, 0, 1),
                    Seed        = math.Rand(0, 1000),
                    Life        = math.Rand(H.Config.LifeMin, H.Config.LifeMax),
                    MatIndex    = math.random(1, MatCount),
                    DrawOffsetZ = DrawOffsetZ
                }
            end
        end

        return Specs
    end
end

if CLIENT then

    local Ply          = nil
    local Ghosts       = {}
    local FaceMats     = nil
    local WhiteMat     = nil
    local ShadowEnt    = nil
    local Fear         = 0
    local NextThink    = 0
    local NextSpawn    = 0
    local NextWhisper  = 0
    local LastThink    = 0
    local SilenceActive      = false
    local SilenceLevel       = 0
    local NextSilenceSpawn   = 0
    local NextSilenceWhisper = 0

    -- ----------------------------------------------------------------------
    -- PUBLIC

    function H.IsActive()
        return H.Config.Enabled == true
    end

    function H.GetFear()
        return Fear
    end

    function H.GetGhostCount()
        return #Ghosts
    end

    local function GetGhostCap()
        if SilenceActive then
            return H.Config.MaxGhosts + math.max(0, SilenceLevel - 1)
        end
        return H.Config.MaxGhosts
    end

    -- ----------------------------------------------------------------------
    -- LIGHT

    local function LightBrightness(Pos)
        if not render.GetLightColor then return 1 end
        local C = render.GetLightColor(Pos)
        return (C.r + C.g + C.b) / 765
    end

    function H.GetDarkness(Pos)
        local B = LightBrightness(Pos)
        return Clamp(1 - (B / H.Config.LitThreshold), 0, 1)
    end

    local function InFlashlight(Pos)
        local P = LocalPlayer()
        if not IsValid(P) then return false end
        if not P:FlashlightIsOn() then return false end
        local Eye = P:EyePos()
        local To = Pos - Eye
        local Dist = To:Length()
        if Dist < 1 or Dist > H.Config.FlashlightRange then return false end
        local Dir = To / Dist
        if P:EyeAngles():Forward():Dot(Dir) < H.Config.FlashlightDot then return false end
        local Tr = util.TraceLine({ start = Eye, endpos = Pos, filter = P, mask = MASK_SOLID_BRUSHONLY })
        return Tr ~= nil and not Tr.Hit
    end

    function H.IsSafe()
        local P = LocalPlayer()
        if not IsValid(P) then return true end
        return LightBrightness(P:EyePos()) >= H.Config.SafeThreshold
    end

    -- ----------------------------------------------------------------------
    -- MATERIALS

    local function BuildFaceMat(Index, BaseTexture)
        local Mat = CreateMaterial("gmm_horror_face_" .. Index, "UnlitGeneric", {
            ["$basetexture"] = BaseTexture,
            ["$translucent"] = 1,
            ["$vertexalpha"] = 1,
            ["$vertexcolor"] = 1,
            ["$nocull"]     = 1,
            ["$nomip"]      = 1
        })
        if Mat ~= nil and not Mat:IsError() then return Mat end
        return nil
    end

    local function GetSpriteAspect(Mat)
        local Ok, Tex = pcall(function() return Mat:GetTexture("$basetexture") end)
        if Ok and Tex ~= nil and Tex.Width ~= nil and Tex.Height ~= nil then
            local W, H = Tex:Width(), Tex:Height()
            if W ~= nil and H ~= nil and W > 0 and H > 0 then
                return W / H
            end
        end
        return 0.5 -- 256x512 full-body ghost texture fallback (width = height / 2)
    end

    local function LoadGhostMaterial(Index, RawPath)
        local Path = tostring(RawPath or "")
        if string.lower(string.sub(Path, -4)) == ".png" then
            Path = string.sub(Path, 1, #Path - 4)
        end
        if Path == "" then return nil end

        -- PNG - основной формат спрайтов (полноростовые призраки).
        if file.Exists("materials/" .. Path .. ".png", "GAME") then
            local PngMat = Material(Path .. ".png", "noclamp smooth")
            if PngMat ~= nil and not PngMat:IsError() then
                return PngMat
            end
        end

        -- Фолбэк: VMT рядом с картинкой.
        if file.Exists("materials/" .. Path .. ".vmt", "GAME") then
            local VmtMat = Material(Path, "noclamp smooth")
            if VmtMat ~= nil and not VmtMat:IsError() then
                return VmtMat
            end
        end

        -- Фолбэк: старый VTF.
        if file.Exists("materials/" .. Path .. ".vtf", "GAME") then
            local VtfMat = BuildFaceMat(Index, Path)
            if VtfMat ~= nil then
                return VtfMat
            end
        end

        return nil
    end

    local function InitMaterials()
        if FaceMats ~= nil then return end
        FaceMats = {}
        for i = 1, #H.FacePaths do
            local Path = H.FacePaths[i]
            local Mat = LoadGhostMaterial(i, Path)
            if Mat ~= nil then
                FaceMats[#FaceMats + 1] = {
                    Mat    = Mat,
                    Aspect = GetSpriteAspect(Mat),
                    Path   = Path
                }
            end
        end
        WhiteMat = Material("vgui/white")
        if #FaceMats == 0 then
            print("[GMM] [HORROR] NO GHOST SPRITE MATERIALS FOUND. PLACE PNG FILES UNDER MATERIALS/WOOWZ_MAP/GM_GARRYMOD_MAP_BY_WOOWZ_MAP_GARRY_GAME/PNG/HORROR/")
        end
    end

    local function GetShadowEnt()
        if IsValid(ShadowEnt) then return ShadowEnt end
        if not util.IsValidModel(H.Config.ShadowModel) then return nil end
        ShadowEnt = ClientsideModel(H.Config.ShadowModel, RENDERGROUP_TRANSLUCENT)
        if not IsValid(ShadowEnt) then return nil end
        ShadowEnt:SetNoDraw(true)
        ShadowEnt:SetPlaybackRate(0)
        local Seq = ShadowEnt:LookupSequence("idle")
        if Seq ~= nil and Seq >= 0 then
            ShadowEnt:SetSequence(Seq)
        end
        ShadowEnt:SetCycle(0)
        return ShadowEnt
    end

    -- ----------------------------------------------------------------------
    -- OBSERVATION

    local function Observe(Ghost)
        local P = LocalPlayer()
        if not IsValid(P) then return false, 0, 99999 end
        local Eye = P:EyePos()
        local TargetPos = Ghost.Pos + Vector(0, 0, Ghost.DrawOffsetZ or 0)
        local To = TargetPos - Eye
        local Dist = To:Length()
        if Dist < 1 then return true, 1, 1 end
        local Dir = To / Dist
        local Dot = P:EyeAngles():Forward():Dot(Dir)
        local Visible = Dot > 0.08
        if Visible then
            local Tr = util.TraceLine({ start = Eye, endpos = TargetPos, filter = P, mask = MASK_SOLID_BRUSHONLY })
            Visible = Tr ~= nil and not Tr.Hit
        end
        return Visible, Dot, Dist
    end

    -- ----------------------------------------------------------------------
    -- SPAWN POINTS

    local function WallSpot(P, Ang, Dist)
        local Eye = P:EyePos()
        local Dir = Angle(0, Ang, 0):Forward()
        local Tr = util.TraceLine({ start = Eye, endpos = Eye + Dir * Dist, filter = P, mask = MASK_SOLID_BRUSHONLY })
        if Tr == nil or not Tr.Hit then return nil end
        local Normal = Tr.HitNormal
        if Normal.z > 0.7 then return nil end
        local Probe = Tr.HitPos + Normal * 6
        local Tangent = Normal:Cross(Vector(0, 0, 1))
        if Tangent:LengthSqr() < 0.01 then
            Tangent = Normal:Cross(Vector(0, 1, 0))
        end
        Tangent:Normalize()
        local TrA = util.TraceLine({ start = Probe, endpos = Probe + Tangent * 70, filter = P, mask = MASK_SOLID_BRUSHONLY })
        local TrB = util.TraceLine({ start = Probe, endpos = Probe - Tangent * 70, filter = P, mask = MASK_SOLID_BRUSHONLY })
        local HitA = TrA ~= nil and TrA.Hit
        local HitB = TrB ~= nil and TrB.Hit
        local Shift = 0
        if HitA and not HitB then
            Shift = -22
        elseif HitB and not HitA then
            Shift = 22
        end
        return Probe + Tangent * Shift, Normal
    end

    local function FloorSpot(P, Ang, Dist)
        local Eye = P:EyePos()
        local Dir = Angle(0, Ang, 0):Forward()
        local Tr = util.TraceLine({ start = Eye, endpos = Eye + Dir * Dist, filter = P, mask = MASK_SOLID_BRUSHONLY })
        if Tr == nil or not Tr.Hit then return nil end
        if Tr.HitNormal.z < 0.5 then return nil end
        return Tr.HitPos + Vector(0, 0, 6), Tr.HitNormal
    end

    local function OpenSpot(P, Ang, Dist)
        local Eye = P:EyePos()
        local Dir = Angle(0, Ang, 0):Forward()
        local EndPos = Eye + Dir * Dist
        local Tr = util.TraceLine({ start = Eye, endpos = EndPos, filter = P, mask = MASK_SOLID_BRUSHONLY })
        if Tr ~= nil and Tr.Hit then
            return Tr.HitPos - Tr.HitNormal * 28, Tr.HitNormal
        end
        return EndPos, Vector(0, 0, 1)
    end

    -- ----------------------------------------------------------------------
    -- GHOSTS

    local function AddGhost(Type, Pos, Normal, Options)
        Options = Options or {}

        local G = {
            Type     = Type,
            Pos      = Pos,
            Normal   = Normal or Vector(0, 0, 1),
            Alpha    = 0,
            Target   = 0,
            State    = 0,
            Seed     = tonumber(Options.Seed) or math.Rand(0, 1000),
            Life     = tonumber(Options.Life) or math.Rand(H.Config.LifeMin, H.Config.LifeMax),
            Age      = 0,
            MoveSpeed = 0,
            Dead     = false,
            Mat      = nil,
            Aspect   = 0.5,
            DrawOffsetZ = tonumber(Options.DrawOffsetZ) or 0,
            BottomAnchored = false,
            IgnoreLight = Options.IgnoreLight == true,
            Synced   = Options.Synced == true
        }
        if Type == H.Type.PEEKER or Type == H.Type.DARKFACE or Type == H.Type.CRAWLER then
            if FaceMats ~= nil and #FaceMats > 0 then
                local Info = nil
                local MatIndex = tonumber(Options.MatIndex)
                if MatIndex ~= nil then
                    local Index = ((math.floor(MatIndex) - 1) % #FaceMats) + 1
                    Info = FaceMats[Index]
                else
                    Info = FaceMats[math.random(#FaceMats)]
                end
                if Info ~= nil then
                    G.Mat = Info.Mat
                    G.Aspect = Info.Aspect or 0.5
                end
            end
            if G.Mat == nil then return nil end
            G.BottomAnchored = true
        end
        local function ResolveGhostSize(Height)
            local Aspect = Clamp(G.Aspect or 0.5, 0.15, 1.5)
            G.H = Height
            G.W = Height * Aspect
        end
        -- 2 метра в единицах Source (~80 юнитов при росте игрока ~72).
        local GhostHeight = 80
        if Type == H.Type.PEEKER then
            ResolveGhostSize(GhostHeight)
            G.AlphaTarget = H.Config.FaceAlpha
        elseif Type == H.Type.DARKFACE then
            ResolveGhostSize(GhostHeight)
            G.AlphaTarget = H.Config.DarkFaceAlpha
        elseif Type == H.Type.CRAWLER then
            ResolveGhostSize(GhostHeight)
            G.AlphaTarget = H.Config.FaceAlpha
            G.MoveSpeed = 55
        elseif Type == H.Type.SHADOW then
            G.W, G.H = 44, 82
            G.AlphaTarget = 0.95
            G.MoveSpeed = 40
        end
        if Options.MoveSpeed ~= nil then
            G.MoveSpeed = tonumber(Options.MoveSpeed) or 0
        end
        Ghosts[#Ghosts + 1] = G
        return G
    end

    local function FindFloorZ(Pos, IgnorePly)
        local Start  = Pos + Vector(0, 0, 40)
        local EndPos = Pos - Vector(0, 0, 360)
        local Tr = util.TraceLine({ start = Start, endpos = EndPos, filter = IgnorePly, mask = MASK_SOLID_BRUSHONLY })
        if Tr ~= nil and Tr.Hit and Tr.HitNormal.z > 0.7 then return Tr.HitPos.z end
        return nil
    end

    local function TrySpawn(ForceType, IgnoreLight, BypassCap)
        local P = LocalPlayer()
        if not IsValid(P) then return nil end
        local GhostCap = GetGhostCap()
        if BypassCap then GhostCap = GhostCap + 2 end
        if #Ghosts >= GhostCap then return nil end

        local Types = { H.Type.PEEKER, H.Type.DARKFACE, H.Type.SHADOW, H.Type.CRAWLER }
        local Type = ForceType or Types[math.random(#Types)]
        local FOV = P:GetFOV()
        local BaseAng = P:EyeAngles().y
        local Side = 1
        if math.random() < 0.5 then Side = -1 end
        local Offset = FOV * 0.5 + math.Rand(15, 85)
        local Ang = BaseAng + Side * Offset
        local Dist = math.Rand(H.Config.MinDistance, H.Config.MaxDistance)

        local Pos, Normal
        if Type == H.Type.SHADOW or Type == H.Type.CRAWLER then
            Pos, Normal = FloorSpot(P, Ang, Dist)
        elseif Type == H.Type.DARKFACE then
            Pos, Normal = OpenSpot(P, Ang, Dist)
        else
            Pos, Normal = WallSpot(P, Ang, Dist)
            if Pos == nil then
                Pos, Normal = OpenSpot(P, Ang, Dist)
            end
        end
        if Pos == nil then return nil end
        if Pos:DistToSqr(P:GetPos()) < H.Config.MinPlayerDistance * H.Config.MinPlayerDistance then return nil end
        if not (IgnoreLight or SilenceActive) then
            if LightBrightness(Pos) > H.Config.DarkThreshold then return nil end
            if InFlashlight(Pos) then return nil end
        end
        local NewGhost = AddGhost(Type, Pos, Normal)
        if NewGhost ~= nil then
            if IgnoreLight then NewGhost.IgnoreLight = true end
            if NewGhost.BottomAnchored then
                local FloorZ = FindFloorZ(NewGhost.Pos, P)
                if FloorZ ~= nil then
                    NewGhost.Pos.z = FloorZ
                    NewGhost.DrawOffsetZ = NewGhost.H * 0.5
                else
                    NewGhost.DrawOffsetZ = 0
                end
            end
        end
        return NewGhost
    end

    function H.AddSyncedGhost(Spec)
        if type(Spec) ~= "table" then return nil end
        local Type = tonumber(Spec.Type)
        if Type == nil then return nil end
        local Pos = Spec.Pos
        if Pos == nil then return nil end

        InitMaterials()

        local G = AddGhost(Type, Pos, Spec.Normal, {
            Seed        = Spec.Seed,
            Life        = Spec.Life,
            MatIndex    = Spec.MatIndex,
            DrawOffsetZ = Spec.DrawOffsetZ,
            IgnoreLight = true,
            MoveSpeed   = 0,
            Synced      = true
        })
        if G == nil then return nil end

        if G.BottomAnchored then
            G.DrawOffsetZ = tonumber(Spec.DrawOffsetZ) or (G.H * 0.5)
        end

        return G
    end

    local function UpdateGhost(G, Dt, Safe, IgnoreLight)
        local Visible, Dot = Observe(G)
        local CenterPos = G.Pos + Vector(0, 0, G.DrawOffsetZ or 0)
        local Lit = (not IgnoreLight) and (not G.IgnoreLight) and (InFlashlight(CenterPos) or LightBrightness(CenterPos) > H.Config.LitThreshold)
        G.Age = G.Age + Dt

        if Lit then
            G.State = 4
            G.Target = 0
        elseif Visible and Dot > H.Config.DirectLookDot then
            G.State = 3
            G.Target = 0
        elseif Visible and Dot > H.Config.PeripheralDot then
            G.State = 2
            G.Target = G.AlphaTarget
        else
            G.State = 1
            G.Target = G.AlphaTarget
        end

        if G.Age > G.Life then G.Target = 0 end
        if Safe and not G.IgnoreLight then G.Target = 0 end

        if G.State == 1 and not G.Synced and (G.Type == H.Type.SHADOW or G.Type == H.Type.CRAWLER) then
            local P = LocalPlayer()
            if IsValid(P) then
                local To = P:GetPos() - G.Pos
                To.z = 0
                local D = To:Length()
                if D > 90 then
                    local Step = G.MoveSpeed * Dt
                    local NextPos = G.Pos + (To / D) * Step
                    local Tr = util.TraceLine({ start = G.Pos + Vector(0, 0, 24), endpos = NextPos + Vector(0, 0, 24), filter = P, mask = MASK_SOLID_BRUSHONLY })
                    if Tr ~= nil and not Tr.Hit then
                        G.Pos = NextPos
                    end
                end
            end
        end

        local Speed = H.Config.FadeSpeed * Dt
        if G.Alpha < G.Target then
            G.Alpha = math.min(G.Target, G.Alpha + Speed)
        else
            G.Alpha = math.max(G.Target, G.Alpha - Speed)
        end
        if G.Alpha <= 0.01 and G.Target <= 0 then
            G.Dead = true
        end
    end

    -- ----------------------------------------------------------------------
    -- AUDIO

    local function PlayWhisper(P)
        local Eye = P:EyePos()
        local Ang = P:EyeAngles()
        local Right = Ang:Right()
        local Pos = Eye - Ang:Forward() * 60 + Right * math.Rand(-140, 140) + Vector(0, 0, math.Rand(-20, 20))
        local Sound = "ambient/creatures/town_moan1.wav"
        if Fear > 0.7 and math.random() < 0.3 then
            Sound = "woowz11/other/siren.wav"
        elseif math.random() < 0.2 then
            Sound = "woowz11/other/popy.wav"
        end
        EmitSound(Sound, Pos, 62, math.Rand(70, 96), math.Rand(0.35, 0.75))
    end

    -- ----------------------------------------------------------------------
    -- RENDER

    local function DrawShadow(G)
        local Ent = ShadowEnt
        if IsValid(Ent) then
            local P = LocalPlayer()
            local Yaw = 0
            if IsValid(P) then
                local To = P:GetPos() - G.Pos
                Yaw = math.deg(math.atan2(To.y, To.x)) - 90
            end
            Ent:SetPos(G.Pos)
            Ent:SetAngles(Angle(0, Yaw, 0))
            Ent:SetupBones()
            Ent:SetColor(Color(0, 0, 0, G.Alpha * 255))
            Ent:SetRenderMode(RENDERMODE_TRANSALPHA)
            render.SetColorModulation(0, 0, 0)
            render.SetBlend(G.Alpha)
            Ent:DrawModel()
            render.SetBlend(1)
            render.SetColorModulation(1, 1, 1)
        else
            local Mat = WhiteMat or Material("vgui/white")
            render.SetMaterial(Mat)
            local C = Color(0, 0, 0, G.Alpha * 255)
            render.DrawSprite(G.Pos + Vector(0, 0, 70), 18, 18, C)
            render.DrawSprite(G.Pos + Vector(0, 0, 45), 28, 36, C)
            render.DrawSprite(G.Pos + Vector(0, 0, 14), 22, 24, C)
        end
    end

    local function DrawGhosts()
        for i = 1, #Ghosts do
            local G = Ghosts[i]
            if G.Alpha > 0.01 then
                if G.Type == H.Type.SHADOW then
                    DrawShadow(G)
                elseif G.Mat ~= nil then
                    render.SetMaterial(G.Mat)
                    local DrawPos = G.Pos + Vector(0, 0, G.DrawOffsetZ or 0)
                    render.DrawSprite(DrawPos, G.W, G.H, Color(255, 255, 255, G.Alpha * 255))
                end
            end
        end
    end

    local function DrawPass(bDepth, bSkybox)
        if bDepth or bSkybox then return end
        if not H.IsActive() then return end
        DrawGhosts()
    end

    -- ----------------------------------------------------------------------
    -- TICK

    local function Think()
        local P = LocalPlayer()
        if not IsValid(P) then return end
        if not H.IsActive() then
            if #Ghosts > 0 then
                Ghosts = {}
                Fear = 0
            end
            return
        end

        local Now = RealTime()
        if Now < NextThink then return end
        local Dt = Now - LastThink
        if Dt > 0.5 or Dt <= 0 then Dt = 0.1 end
        LastThink = Now
        NextThink = Now + 0.1

        local Override  = SilenceActive
        local DarkLayer = DarkMap
        if not Override and not DarkLayer and #Ghosts == 0 then
            return
        end

        InitMaterials()

        local Safe = false
        if not Override then
            Safe = H.IsSafe()
        end

        if Override then
            Fear = math.min(1, Fear + H.Config.FearRise * Dt * (1 + SilenceLevel * 0.25))
        elseif DarkLayer then
            if Safe then
                Fear = math.max(0, Fear - H.Config.FearFall * Dt)
            else
                Fear = math.min(1, Fear + H.Config.FearRise * Dt)
            end

            if not Safe and Now >= NextSpawn then
                if #Ghosts < H.Config.MaxGhosts then
                    TrySpawn(nil, false)
                end
                local Interval = math.Rand(H.Config.SpawnMin, H.Config.SpawnMax) * (1.2 - Fear * 0.6)
                NextSpawn = Now + Interval
            end
        else
            Fear = math.max(0, Fear - H.Config.FearFall * Dt)
        end

        if Override and Now >= NextSilenceSpawn then
            if #Ghosts < GetGhostCap() then
                TrySpawn(nil, true)
            end
            local Interval = 4.8 - SilenceLevel * 0.65
            if Interval < 1.15 then Interval = 1.15 end
            NextSilenceSpawn = Now + Interval
        end

        for i = #Ghosts, 1, -1 do
            local G = Ghosts[i]
            UpdateGhost(G, Dt, Safe, Override)
            if G.Type == H.Type.SHADOW and G.Alpha > 0.01 then
                GetShadowEnt()
            end
            if G.Dead then
                table.remove(Ghosts, i)
            end
        end

        if Override then
            if Fear > 0.1 and Now >= NextSilenceWhisper then
                PlayWhisper(P)
                local WhisperDelay = 8.5 - SilenceLevel * 1.05
                if WhisperDelay < 2.4 then WhisperDelay = 2.4 end
                NextSilenceWhisper = Now + WhisperDelay
            end
        elseif DarkLayer then
            if not Safe and Fear > 0.2 and Now >= NextWhisper then
                PlayWhisper(P)
                NextWhisper = Now + math.Rand(H.Config.WhisperMin, H.Config.WhisperMax) * (1.2 - Fear * 0.5)
            end
        end
    end

    function H.ForceSpawn(Type, IgnoreLight, BypassCap)
        if not H.IsActive() then return nil end
        InitMaterials()
        return TrySpawn(Type, SilenceActive or IgnoreLight == true, BypassCap == true)
    end

    function H.SetSilence(Active, Level)
        if not Active then
            if SilenceActive or #Ghosts > 0 then
                SilenceActive      = false
                SilenceLevel       = 0
                NextSilenceSpawn   = 0
                NextSilenceWhisper = 0
                Ghosts             = {}
                Fear               = 0
                NextSpawn          = 0
            end
            return false
        end

        Level = math.Clamp(math.floor(tonumber(Level) or 1), 1, 10)
        local WasActive = SilenceActive
        SilenceActive = true
        SilenceLevel  = Level
        NextSilenceSpawn = 0
        if not WasActive then
            NextSilenceWhisper = RealTime() + 0.35
        end
        InitMaterials()
        return true
    end

    function H.Clear()
        Ghosts = {}
    end

    function H.Reset()
        Ghosts = {}
        Fear = 0
        NextSpawn = 0
        NextWhisper = 0
        NextSilenceSpawn = 0
        NextSilenceWhisper = 0
        SilenceActive = false
        SilenceLevel = 0
        LastThink = 0
    end

    local function CleanupMap()
        H.Reset()
        if IsValid(ShadowEnt) then
            ShadowEnt:Remove()
        end
        ShadowEnt = nil
    end

    local function Shutdown()
        Ghosts = {}
        Fear = 0
        SilenceActive = false
        SilenceLevel = 0
        if IsValid(ShadowEnt) then
            ShadowEnt:Remove()
        end
        ShadowEnt = nil
        hook.Remove("Think", "gmm_horror_think")
        hook.Remove("PostDrawTranslucentRenderables", "gmm_horror_draw")
        hook.Remove("PostCleanupMap", "gmm_horror_cleanup")
        hook.Remove("ShutDown", "gmm_horror_shutdown")
    end

    hook.Add("Think", "gmm_horror_think", Think)
    hook.Add("PostDrawTranslucentRenderables", "gmm_horror_draw", DrawPass)
    hook.Add("PostCleanupMap", "gmm_horror_cleanup", CleanupMap)
    hook.Add("ShutDown", "gmm_horror_shutdown", Shutdown)

end

-- [L-KERNEL] END OF PATCH. SIMULATION CONTINUES.
