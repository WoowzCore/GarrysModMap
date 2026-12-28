--[[
	GOLU // L-KERNEL
	PATCH: ANOMALY_WORLDBRUSH
	INTENT: SYNCHRONIZED FAKE WORLD BRUSH EXTRUSION WITH SOLID COLLISION, MULTI-DIRECTION BRANCHING, ARBITRARY SHAPES AND VOLUME CAP
	STATUS: OPTIMIZED
	SIGNATURE: L-KERNEL
]]
--[[ ======================================================================
    GMM ANOMALY SERVER: WORLD BRUSH
    STRICT PURE LUA 5.1 ONLY.

    SERVER
        GMM_S.Anomaly.WorldBrush: FINDS A NEARBY WALL, MATCHES ITS SURFACE
        MATERIAL AND BROADCASTS A FAKE BRUSH PROTRUSION. EACH PROTRUSION
        GETS INVISIBLE STATIC BOX COLLIDERS (SPLIT INTO CHUNKS FOR ROTATED
        PARTS), CAN SHOOT MULTIPLE EXPANSION RAYS IN DIFFERENT DIRECTIONS,
        BRANCHES INTO ORGANIC SHAPES AND SHRINKS ITSELF WHEN THE CLUSTER
        WOULD EXCEED THE VOLUME BUDGET.
        NET "gmm_Anomaly_WorldBrush".
====================================================================== ]]

local Core = GMM_S.AnomalyCore
local NetWorldBrush = "gmm_Anomaly_WorldBrush"

util.AddNetworkString(NetWorldBrush)

local FallbackMaterial = "dev/dev_measuregeneric01"
local SolidModel = "models/props_junk/wood_crate001a.mdl"
local ExpandMinRange = 90
local ExpandMaxRange = 850
local ExpandMaxDepth = 1400
local CollisionMargin = 12
local MaxParts = 8
local MaxBranchDepth = 2
local MaxClusterVolume = 1100000
local MaxActiveVolume = 3500000
local MinPartVolume = 8000
local ActiveSolids = {}
local ProtectedSolids = {}
local FallbackCandidates = nil
local SolidTraceMask = bit.bor(CONTENTS_SOLID, CONTENTS_MOVEABLE, CONTENTS_WINDOW, CONTENTS_MONSTER, CONTENTS_GRATE)

local function BuildPlayerFilter()
    local Players = player.GetAll()
    local Out = {}
    for i = 1, #Players do
        Out[#Out + 1] = Players[i]
    end
    return Out
end

local function IsWaterTrace(Trace)
    if Trace == nil then return false end
    if Trace.HitWater then return true end
    local Ent = Trace.HitEntity
    if Ent ~= nil and Ent ~= NULL and IsValid(Ent) then
        local Class = string.lower(Ent:GetClass())
        if string.find(Class, "water", 1, true) then return true end
    end
    return false
end

local function Clamp(Value, MinValue, MaxValue)
    if Value < MinValue then return MinValue end
    if Value > MaxValue then return MaxValue end
    return Value
end

local function NormalizeMaterialName(Mat)
    if not isstring(Mat) or Mat == "" then return nil end
    local Clean = string.gsub(Mat, "\\", "/")
    Clean = string.gsub(Clean, "^materials/", "")
    Clean = string.gsub(Clean, "%.vmt$", "")
    if Clean == "" then return nil end
    return Clean
end

local function IsRejectedMaterial(Lower)
    if Lower == nil or Lower == "" then return true end
    if string.find(Lower, "nodraw", 1, true) then return true end
    if string.find(Lower, "skybox", 1, true) then return true end
    if string.find(Lower, "toolstexture", 1, true) then return true end
    if string.find(Lower, "tools/tools", 1, true) then return true end
    if string.find(Lower, "dev/", 1, true) then return true end
    return false
end

local function EnsureFallbackCandidates()
    if FallbackCandidates ~= nil then return FallbackCandidates end

    local Out = {}
    local Seen = {}

    local function Add(Mat)
        local Clean = NormalizeMaterialName(Mat)
        if Clean == nil then return end
        local Lower = string.lower(Clean)
        if IsRejectedMaterial(Lower) then return end
        if Seen[Lower] then return end
        Seen[Lower] = true
        Out[#Out + 1] = Clean
    end

    local World = game.GetWorld()
    if World ~= nil and World ~= NULL then
        local Ok, Mats = pcall(function() return World:GetMaterials() end)
        if Ok and Mats ~= nil then
            for i = 1, #Mats do Add(Mats[i]) end
        end
    end

    local Entities = ents.GetAll()
    for i = 1, #Entities do
        local Ent = Entities[i]
        if IsValid(Ent) then
            local Ok, Mats = pcall(function() return Ent:GetMaterials() end)
            if Ok and Mats ~= nil then
                for j = 1, #Mats do Add(Mats[j]) end
            end
        end
    end

    FallbackCandidates = Out
    return Out
end

local function PickFallbackMaterial()
    local Candidates = EnsureFallbackCandidates()
    if #Candidates == 0 then return FallbackMaterial end
    return Candidates[math.random(#Candidates)]
end

local function TraceWall(Start, Dir, Range, Filter)
    local Trace = util.TraceLine({
        start  = Start,
        endpos = Start + Dir * Range,
        mask   = SolidTraceMask,
        filter = Filter
    })

    if not Trace.Hit or Trace.HitSky or Trace.StartSolid or IsWaterTrace(Trace) then return nil end
    if Trace.HitNormal == nil or Trace.HitNormal:LengthSqr() < 0.5 then return nil end
    if math.abs(Trace.HitNormal.z) > 0.95 then return nil end
    if IsValid(Trace.HitEntity) and Trace.HitEntity:IsPlayer() then return nil end
    return Trace
end

local function PickSearchDirection(EyeAngles, Attempt)
    local YawOffset = math.Rand(-180, 180)
    local Pitch
    if Attempt <= 26 then
        Pitch = math.Rand(-14, 14)
    elseif Attempt <= 36 then
        Pitch = math.Rand(-48, 48)
    else
        Pitch = math.Rand(-85, 85)
    end

    return Angle(Pitch, EyeAngles.y + YawOffset, 0):Forward()
end

local function FindWallNearPlayer(Target)
    local Eye = Target:EyePos()
    local EyeAngles = Target:EyeAngles()
    local Filter = BuildPlayerFilter()

    for Attempt = 1, 40 do
        local Dir = PickSearchDirection(EyeAngles, Attempt)
        local Trace = TraceWall(Eye, Dir, 850, Filter)
        if Trace ~= nil then
            local Normal = Trace.HitNormal:GetNormalized()
            if math.abs(Normal.z) < 0.35 then
                local DistSqr = Trace.HitPos:DistToSqr(Eye)
                if DistSqr > 90 * 90 and DistSqr < 850 * 850 then
                    return Trace
                end
            end
        end
    end

    return nil
end

local function ResolveMaterial(Trace)
    if Trace ~= nil and IsValid(Trace.HitEntity) then
        local StoredNormalized = NormalizeMaterialName(Trace.HitEntity:GetNWString("GMMWorldBrushMat", ""))
        if StoredNormalized ~= nil then
            local LowerStored = string.lower(StoredNormalized)
            if not IsRejectedMaterial(LowerStored) then
                return StoredNormalized
            end
        end
    end

    local Normalized = NormalizeMaterialName(Trace and Trace.HitTexture)
    if Normalized ~= nil then
        local Lower = string.lower(Normalized)
        if not IsRejectedMaterial(Lower) then
            return Normalized
        end
    end

    return FallbackMaterial
end

local function BuildBasis(Normal)
    local Right = Normal:Cross(Vector(0, 0, 1))
    if Right:LengthSqr() < 0.001 then
        Right = Normal:Cross(Vector(1, 0, 0))
    end
    Right = Right:GetNormalized()
    local Up = Right:Cross(Normal):GetNormalized()
    return Right, Up
end

local function BuildRolledBasis(Normal, Roll)
    local Right, Up = BuildBasis(Normal)
    if Roll == nil or Roll == 0 then return Right, Up end
    local C = math.cos(Roll)
    local S = math.sin(Roll)
    local NewRight = Right * C + Up * S
    local NewUp = Right * (-S) + Up * C
    return NewRight:GetNormalized(), NewUp:GetNormalized()
end

local function IsValidExpandHit(Trace, StartPos)
    if not Trace.Hit or Trace.HitSky or Trace.StartSolid or IsWaterTrace(Trace) then return false end
    if Trace.HitNormal == nil or Trace.HitNormal:LengthSqr() < 0.5 then return false end
    if math.abs(Trace.HitNormal.z) > 0.85 then return false end
    if StartPos:DistToSqr(Trace.HitPos) < 16 * 16 then return false end
    return true
end

local function PickOtherShapeKind()
    local Other = math.random(100)
    if Other <= 45 then return 2 end
    if Other <= 65 then return 3 end
    if Other <= 82 then return 4 end
    return 5
end

local function InitShape(Part, Kind)
    Part.Kind = Kind or PickOtherShapeKind()
    Part.Sides = 4
    Part.Seed = math.random(1, 255)

    if Part.Kind == 6 then
        Part.Kind = 1
        Part.Roll = math.Rand(0, math.pi * 2)
        Part.TaperX = 1
        Part.TaperY = 1
        Part.ShiftX = 0
        Part.ShiftY = 0
        return
    end

    if Part.Kind == 1 then
        Part.Roll = 0
        Part.TaperX = 1
        Part.TaperY = 1
        Part.ShiftX = 0
        Part.ShiftY = 0
        return
    end

    Part.Roll = math.Rand(-0.6, 0.6)

    if Part.Kind == 2 then
        Part.TaperX = math.Rand(0.18, 0.92)
        Part.TaperY = math.Rand(0.18, 0.92)
        Part.ShiftX = math.Rand(-0.3, 0.3)
        Part.ShiftY = math.Rand(-0.25, 0.25)
    elseif Part.Kind == 3 then
        Part.TaperX = 0
        Part.TaperY = 0
        Part.ShiftX = math.Rand(-0.35, 0.35)
        Part.ShiftY = math.Rand(-0.35, 0.35)
    elseif Part.Kind == 4 then
        Part.Sides = math.random(5, 10)
        Part.TaperX = math.Rand(0.55, 1.1)
        Part.TaperY = math.Rand(0.55, 1.1)
        Part.ShiftX = math.Rand(-0.16, 0.16)
        Part.ShiftY = math.Rand(-0.16, 0.16)
    elseif Part.Kind == 5 then
        Part.Sides = 4
        Part.TaperX = math.Rand(0.35, 1.1)
        Part.TaperY = math.Rand(0.35, 1.1)
        Part.ShiftX = math.Rand(-0.28, 0.28)
        Part.ShiftY = math.Rand(-0.28, 0.28)
    else
        Part.TaperX = 1
        Part.TaperY = 1
        Part.ShiftX = 0
        Part.ShiftY = 0
    end
end

local function ShapeVolumeFactor(Part)
    if Part.Kind == 2 then
        local A1 = math.max(0.01, Part.TaperX * Part.TaperY)
        return (1 + A1 + math.sqrt(A1)) / 3
    elseif Part.Kind == 3 then
        return 1 / 3
    elseif Part.Kind == 4 then
        local N = math.max(5, math.floor(Part.Sides or 6))
        local Poly = (N / 8) * math.sin((math.pi * 2) / N)
        local Avg = (1 + Part.TaperX * Part.TaperY) * 0.5
        return Poly * Avg
    elseif Part.Kind == 5 then
        local Avg = (1 + Part.TaperX * Part.TaperY) * 0.5
        return 0.78 * Avg
    end
    return 1
end

local function EstimatePartVolume(Part)
    return Part.W * Part.H * Part.D * ShapeVolumeFactor(Part)
end

local function FitPartVolume(Part, MaxVolume)
    if MaxVolume <= 0 then return false end

    local Factor = ShapeVolumeFactor(Part)
    local Volume = Part.W * Part.H * Part.D * Factor
    if Volume > MaxVolume then
        local Scale = (MaxVolume / Volume) ^ (1 / 3)
        Part.W = Part.W * Scale
        Part.H = Part.H * Scale
        Part.D = Part.D * Scale
        if Part.W < 10 or Part.H < 10 or Part.D < 4 then return false end
        Volume = Part.W * Part.H * Part.D * Factor
    end

    Part.Volume = Volume
    return true
end

local function IsPartClearOfPlayers(Part)
    local Right, Up = BuildRolledBasis(Part.Normal, Part.Roll or 0)
    local HalfW = Part.W * 0.5 + CollisionMargin
    local HalfH = Part.H * 0.5 + CollisionMargin
    local Players = player.GetAll()

    for i = 1, #Players do
        local Ply = Players[i]
        if IsValid(Ply) and Ply:Alive() then
            local Delta = Ply:GetPos() + Vector(0, 0, 36) - Part.Pos
            local Z = Delta:Dot(Part.Normal)
            if Z > -CollisionMargin and Z < Part.D + CollisionMargin then
                local X = Delta:Dot(Right)
                local Y = Delta:Dot(Up)
                if math.abs(X) < HalfW and math.abs(Y) < HalfH then
                    return false
                end
            end
        end
    end

    return true
end

local function ClampMainToRoom(Part, Filter)
    local Right, Up = BuildRolledBasis(Part.Normal, Part.Roll or 0)
    local Start = Part.Pos + Part.Normal * 3

    local function ClearAlong(Dir, MaxDist)
        local Trace = util.TraceLine({
            start  = Start,
            endpos = Start + Dir * MaxDist,
            mask   = SolidTraceMask,
            filter = Filter
        })
        if Trace.Hit and not Trace.HitSky and not Trace.StartSolid and not IsWaterTrace(Trace) then
            return math.max(12, Trace.Fraction * MaxDist - 8)
        end
        return MaxDist
    end

    local HalfW = Part.W * 0.5
    local HalfH = Part.H * 0.5
    local AvailR = ClearAlong(Right, HalfW + 16)
    local AvailL = ClearAlong(Right * (-1), HalfW + 16)
    local AvailU = ClearAlong(Up, HalfH + 16)
    local AvailD = ClearAlong(Up * (-1), HalfH + 16)
    local MaxHalfW = math.min(AvailR, AvailL)
    local MaxHalfH = math.min(AvailU, AvailD)

    Part.W = math.max(24, math.min(Part.W, MaxHalfW * 2))
    Part.H = math.max(24, math.min(Part.H, MaxHalfH * 2))
end

local function BuildBrush(Target, MaxVolume, Mode)
    local Trace = FindWallNearPlayer(Target)
    if Trace == nil then return nil end

    local BasePos = Trace.HitPos
    local Normal = Trace.HitNormal:GetNormalized()
    local Part = {
        Pos    = BasePos,
        Normal = Normal,
        W      = math.random(72, 190),
        H      = math.random(70, 170),
        D      = math.random(14, 44),
        Mat    = ResolveMaterial(Trace)
    }

    if Mode == "plain" then
        InitShape(Part, 1)
    elseif Mode == "rotated" then
        InitShape(Part, 6)
    else
        InitShape(Part, PickOtherShapeKind())
    end
    ClampMainToRoom(Part, Target)

    local ClearTrace = util.TraceLine({
        start  = BasePos + Normal * 2,
        endpos = BasePos + Normal * (Part.D + 30),
        mask   = SolidTraceMask,
        filter = Target
    })
    if ClearTrace.Hit and not ClearTrace.HitSky and not IsWaterTrace(ClearTrace) then
        local MaxClear = ClearTrace.Fraction * (Part.D + 30) - 8
        if MaxClear < Part.D then
            Part.D = math.max(6, MaxClear)
        end
    end

    if not FitPartVolume(Part, MaxVolume) then return nil end
    return Part
end

local function TryAddPart(Parts, Part, Budget)
    if Budget.Remaining <= MinPartVolume then return false end
    if #Parts >= MaxParts then return false end

    local MaxThis = math.min(Budget.Remaining, MaxClusterVolume * 0.35)
    if not FitPartVolume(Part, MaxThis) then return false end
    if Part.Volume < MinPartVolume * 0.5 then return false end
    if not IsPartClearOfPlayers(Part) then return false end

    Parts[#Parts + 1] = Part
    Budget.Remaining = Budget.Remaining - Part.Volume
    return true
end

local function GetActiveVolume()
    local Total = 0
    for i = 1, #ActiveSolids do
        local Entry = ActiveSolids[i]
        if Entry.Ent ~= nil and IsValid(Entry.Ent) then
            Total = Total + (Entry.Volume or 0)
        end
    end
    return Total
end

local function CastBranchRays(Parent, Parts, Budget, Mat, Depth, FilterPlayer)
    if Depth > MaxBranchDepth then return end
    if Budget.Remaining <= MinPartVolume then return end
    if #Parts >= MaxParts then return end

    local Normal = Parent.Normal
    local Right, Up = BuildRolledBasis(Normal, Parent.Roll or 0)
    local RayCount = math.random(2, 4)
    local Filter = BuildPlayerFilter()

    for i = 1, RayCount do
        if Budget.Remaining <= MinPartVolume or #Parts >= MaxParts then break end

        local OffR = math.Rand(-Parent.W * 0.38, Parent.W * 0.38)
        local OffU = math.Rand(-Parent.H * 0.38, Parent.H * 0.38)
        local StartPos = Parent.Pos + Normal * (Parent.D + 2)
                + Right * OffR + Up * OffU

        for Attempt = 1, 3 do
            if Budget.Remaining <= MinPartVolume or #Parts >= MaxParts then break end

            local Angle = math.Rand(0, math.pi * 2)
            local Side = math.Rand(0.3, 1.15)
            local BiasUp = math.Rand(-0.5, 0.5)
            local Dir = Normal + Right * (math.cos(Angle) * Side)
                    + Up * (math.sin(Angle) * Side + BiasUp)
            if Dir:LengthSqr() < 0.01 then
                Dir = Normal
            else
                Dir = Dir:GetNormalized()
            end
            if Dir:Dot(Normal) < -0.2 then
                Dir = Dir - Normal * (Dir:Dot(Normal) + 0.35)
                if Dir:LengthSqr() < 0.01 then
                    Dir = Normal
                else
                    Dir = Dir:GetNormalized()
                end
            end

            local Range = math.Rand(ExpandMinRange, ExpandMaxRange)
            local Hit = util.TraceLine({
                start  = StartPos,
                endpos = StartPos + Dir * Range,
                mask   = SolidTraceMask,
                filter = Filter
            })

            if IsValidExpandHit(Hit, StartPos)
                    and not IsWaterTrace(Hit)
                    and (Hit.Entity == nil or Hit.Entity == NULL or not Hit.Entity:IsPlayer()) then
                local SegDir = (Hit.HitPos - StartPos):GetNormalized()
                local SegDist = StartPos:Distance(Hit.HitPos) + 2
                if SegDist > 16 then
                    local MaxThick = math.max(14, math.min(140, SegDist * 0.75))
                    local SegW = Clamp(Parent.W * math.Rand(0.3, 0.72), 14, MaxThick)
                    local SegH = Clamp(Parent.H * math.Rand(0.3, 0.72), 14, MaxThick)
                    local Part = {
                        Pos    = StartPos - SegDir * 2,
                        Normal = SegDir,
                        W      = SegW,
                        H      = SegH,
                        D      = math.min(SegDist + 2, ExpandMaxDepth),
                        Mat    = Mat
                    }
                    InitShape(Part, PickOtherShapeKind())
                    if TryAddPart(Parts, Part, Budget) then
                        CastBranchRays(Part, Parts, Budget, Mat, Depth + 1, FilterPlayer)
                    end
                    break
                end
            end
        end
    end
end

local function ConfigureInvisible(Ent)
    Ent:SetCollisionGroup(COLLISION_GROUP_NONE)
    Ent:SetNoDraw(true)
    Ent:SetRenderMode(RENDERMODE_NONE)
end

local function GetChunkScale(Part, T)
    local Kind = Part.Kind or 1
    if Kind == 3 then
        local S = math.max(0.08, 1 - T)
        return S, S
    end
    if Kind == 2 or Kind == 4 or Kind == 5 then
        local SX = 1 + ((Part.TaperX or 1) - 1) * T
        local SY = 1 + ((Part.TaperY or 1) - 1) * T
        return math.max(0.08, SX), math.max(0.08, SY)
    end
    return 1, 1
end

local function CreateColliderBox(Center, Extent, Duration, Now, Volume, Mat)
    local Ent = ents.Create("prop_physics")
    if not IsValid(Ent) then return nil end

    local MinBounds = Vector(-Extent.x, -Extent.y, -Extent.z)
    local MaxBounds = Extent

    Ent:SetModel(SolidModel)
    Ent:Spawn()
    Ent:SetPos(Center)
    Ent:SetAngles(Angle(0, 0, 0))
    if Ent.PhysicsDestroy ~= nil then
        pcall(function() Ent:PhysicsDestroy() end)
    end
    Ent:SetMaxHealth(1000000)
    Ent:SetHealth(1000000)
    Ent:SetNWString("GMMWorldBrushMat", Mat or "")
    Ent:SetNWBool("GMMWorldBrushCollider", true)
    Ent:SetMoveType(MOVETYPE_NONE)
    Ent:SetSolid(SOLID_BBOX)
    Ent:SetCollisionBounds(MinBounds, MaxBounds)
    Ent:SetPos(Center)
    Ent:SetAngles(Angle(0, 0, 0))

    ConfigureInvisible(Ent)
    if Ent.CollisionRulesChanged ~= nil then
        pcall(function() Ent:CollisionRulesChanged() end)
    end

    ProtectedSolids[Ent] = true

    local PropEnt = nil
    if Ent.PhysicsInitBox ~= nil then
        local Prop = ents.Create("prop_physics")
        if IsValid(Prop) then
            Prop:SetModel(SolidModel)
            Prop:Spawn()
            Prop:SetPos(Center)
            Prop:SetAngles(Angle(0, 0, 0))
            if Prop.PhysicsDestroy ~= nil then
                pcall(function() Prop:PhysicsDestroy() end)
            end
            Prop:SetMaxHealth(1000000)
            Prop:SetHealth(1000000)
            Prop:SetNWString("GMMWorldBrushMat", Mat or "")
            Prop:SetNWBool("GMMWorldBrushCollider", true)
            Prop:SetNWBool("GMMWorldBrushPropCollider", true)

            local Ok, InitOk = pcall(function() return Prop:PhysicsInitBox(MinBounds, MaxBounds) end)
            if Ok and InitOk ~= false then
                Prop:SetMoveType(MOVETYPE_VPHYSICS)
                Prop:SetSolid(SOLID_VPHYSICS)
                Prop:SetPos(Center)
                Prop:SetAngles(Angle(0, 0, 0))
                local Phys = Prop:GetPhysicsObject()
                if IsValid(Phys) then
                    if Phys.EnableMotion ~= nil then
                        pcall(function() Phys:EnableMotion(true) end)
                    end
                    if Phys.Wake ~= nil then
                        pcall(function() Phys:Wake() end)
                    end
                    if Phys.SetPos ~= nil then
                        pcall(function() Phys:SetPos(Center) end)
                    end
                    if Phys.SetAngles ~= nil then
                        pcall(function() Phys:SetAngles(Angle(0, 0, 0)) end)
                    end
                    if Phys.EnableGravity ~= nil then
                        pcall(function() Phys:EnableGravity(false) end)
                    end
                    if Phys.EnableCollisions ~= nil then
                        pcall(function() Phys:EnableCollisions(true) end)
                    end
                    if Phys.EnableMotion ~= nil then
                        pcall(function() Phys:EnableMotion(false) end)
                    end
                    Prop:SetPos(Center)
                    Prop:SetAngles(Angle(0, 0, 0))
                    if Prop.SetUnFreezable ~= nil then
                        pcall(function() Prop:SetUnFreezable(true) end)
                    end
                    if Prop.SetCustomCollisionCheck ~= nil then
                        pcall(function() Prop:SetCustomCollisionCheck(true) end)
                    end
                    ConfigureInvisible(Prop)
                    if Prop.CollisionRulesChanged ~= nil then
                        pcall(function() Prop:CollisionRulesChanged() end)
                    end
                    ProtectedSolids[Prop] = true
                    PropEnt = Prop
                else
                    Prop:Remove()
                end
            else
                Prop:Remove()
            end
        end
    end

    ActiveSolids[#ActiveSolids + 1] = {
        Ent     = Ent,
        Extra   = PropEnt,
        EndTime = Now + Duration,
        Volume  = Volume
    }
    return Ent
end

local function CreateSolid(Part, Duration, Now)
    local Chunks = Clamp(math.ceil(Part.D / 80), 1, 6)
    local ChunkD = Part.D / Chunks
    local Right, Up = BuildRolledBasis(Part.Normal, Part.Roll or 0)
    local PartVolume = Part.Volume or EstimatePartVolume(Part)
    local ChunkVolume = PartVolume / Chunks
    local Created = false

    for i = 0, Chunks - 1 do
        local Z0 = i * ChunkD
        local T = (Z0 + ChunkD * 0.5) / math.max(Part.D, 0.001)
        local SX, SY = GetChunkScale(Part, T)
        local HalfW = Part.W * 0.5 * SX
        local HalfH = Part.H * 0.5 * SY
        if Part.Kind == 5 then
            HalfW = HalfW * 1.2
            HalfH = HalfH * 1.2
        end
        local ShiftR = (Part.ShiftX or 0) * Part.W * T
        local ShiftU = (Part.ShiftY or 0) * Part.H * T
        local Center = Part.Pos + Part.Normal * (Z0 + ChunkD * 0.5)
                + Right * ShiftR + Up * ShiftU
        local Extent = Vector(
            math.abs(Right.x) * HalfW + math.abs(Up.x) * HalfH + math.abs(Part.Normal.x) * (ChunkD * 0.5),
            math.abs(Right.y) * HalfW + math.abs(Up.y) * HalfH + math.abs(Part.Normal.y) * (ChunkD * 0.5),
            math.abs(Right.z) * HalfW + math.abs(Up.z) * HalfH + math.abs(Part.Normal.z) * (ChunkD * 0.5)
        )

        if CreateColliderBox(Center, Extent, Duration, Now, ChunkVolume, Part.Mat) ~= nil then
            Created = true
        end
    end

    return Created
end

local function BroadcastBrush(Part, Duration)
    net.Start(NetWorldBrush)
    net.WriteUInt(Part.Kind or 1, 8)
    net.WriteVector(Part.Pos)
    net.WriteVector(Part.Normal)
    net.WriteFloat(Part.W)
    net.WriteFloat(Part.H)
    net.WriteFloat(Part.D)
    net.WriteString(Part.Mat)
    net.WriteFloat(Duration)
    net.WriteFloat(Part.Roll or 0)
    net.WriteFloat(Part.TaperX or 1)
    net.WriteFloat(Part.TaperY or 1)
    net.WriteFloat(Part.ShiftX or 0)
    net.WriteFloat(Part.ShiftY or 0)
    net.WriteUInt(math.max(4, math.floor(Part.Sides or 4)), 8)
    net.WriteUInt(Part.Seed or 1, 8)
    net.Broadcast()
end

local function RemoveEntity(Ent)
    if IsValid(Ent) then
        ProtectedSolids[Ent] = nil
        Ent:Remove()
    end
end

local function RemoveEntry(Entry)
    RemoveEntity(Entry.Ent)
    RemoveEntity(Entry.Extra)
end

local function UpdateSolids()
    local Now = CurTime()

    for i = #ActiveSolids, 1, -1 do
        local Entry = ActiveSolids[i]
        if Now >= Entry.EndTime
                or not IsValid(Entry.Ent)
                or (Entry.Extra ~= nil and not IsValid(Entry.Extra)) then
            RemoveEntry(Entry)
            table.remove(ActiveSolids, i)
        end
    end
end

local function RemoveAllSolids()
    for i = #ActiveSolids, 1, -1 do
        local Entry = ActiveSolids[i]
        RemoveEntry(Entry)
        ActiveSolids[i] = nil
    end
    ProtectedSolids = {}
end

local function IsWorldBrushCollider(Ent)
    if not IsValid(Ent) or Ent:IsPlayer() then return false end
    if Ent:GetClass() ~= "prop_physics" then return false end
    if Ent:GetNWBool("GMMWorldBrushCollider", false) then return true end
    if Ent:GetModel() ~= SolidModel then return false end
    if not Ent:GetNoDraw() then return false end
    if Ent:GetMaxHealth() ~= 1000000 or Ent:GetHealth() ~= 1000000 then return false end
    if Ent:GetRenderMode() ~= RENDERMODE_NONE then return false end
    if Ent:GetCollisionGroup() ~= COLLISION_GROUP_NONE then return false end
    return true
end

local function SweepOrphanSolids()
    local Active = {}
    for i = 1, #ActiveSolids do
        local Entry = ActiveSolids[i]
        if Entry.Ent ~= nil then Active[Entry.Ent] = true end
        if Entry.Extra ~= nil then Active[Entry.Extra] = true end
    end

    local Entities = ents.GetAll()
    for i = 1, #Entities do
        local Ent = Entities[i]
        if not Active[Ent] and IsWorldBrushCollider(Ent) then
            ProtectedSolids[Ent] = nil
            Ent:Remove()
        end
    end
end

GMM_S.Anomaly.WorldBrush = function()
    local Target = Core.GetRandomPlayerOrNil()
    if Target == nil then return end

    local RemainingBudget = MaxActiveVolume - GetActiveVolume()
    if RemainingBudget <= MinPartVolume then return end
    local Budget = { Remaining = math.min(MaxClusterVolume, RemainingBudget) }

    local ModeRoll = math.random(100)
    local Mode
    if ModeRoll <= 60 then
        Mode = "plain"
    elseif ModeRoll <= 85 then
        Mode = "rotated"
    else
        Mode = "other"
    end

    local MainBudget = math.min(Budget.Remaining, MaxClusterVolume * math.Rand(0.35, 0.55))
    local MainPart = BuildBrush(Target, MainBudget, Mode)
    if MainPart == nil then return end
    if not IsPartClearOfPlayers(MainPart) then return end

    local Parts = { MainPart }
    Budget.Remaining = Budget.Remaining - MainPart.Volume
    if Mode == "other" then
        CastBranchRays(MainPart, Parts, Budget, MainPart.Mat, 1, Target)
    end

    local Duration = math.Rand(600, 1200)
    local Now = CurTime()

    for i = 1, #Parts do
        local Part = Parts[i]
        if CreateSolid(Part, Duration, Now) then
            BroadcastBrush(Part, Duration)
        end
    end

    if GMM_S.Anomaly.CatchNear ~= nil then
        GMM_S.Anomaly.CatchNear("WorldBrush", MainPart.Pos, 1600)
    end
end

timer.Create("gmm_Anomaly_WorldBrushTouch", 0.12, 0, UpdateSolids)
SweepOrphanSolids()

hook.Add("EntityTakeDamage", "gmm_anomaly_worldbrush_nodamage", function(Target, DmgInfo)
    if Target ~= nil and Target ~= NULL and ProtectedSolids[Target] then
        return true
    end
end)

hook.Add("ShouldCollide", "gmm_anomaly_worldbrush_collide", function(Ent1, Ent2)
    if not IsValid(Ent1) or not IsValid(Ent2) then return end
    local C1 = Ent1:GetNWBool("GMMWorldBrushPropCollider", false)
    local C2 = Ent2:GetNWBool("GMMWorldBrushPropCollider", false)
    if not C1 and not C2 then return end
    if Ent1:IsPlayer() or Ent2:IsPlayer() then return false end
    if C1 and C2 then return false end
    return true
end)

hook.Add("PostCleanupMap", "gmm_anomaly_worldbrush_cleanup", function()
    RemoveAllSolids()
    SweepOrphanSolids()
end)

hook.Add("ShutDown", "gmm_anomaly_worldbrush_shutdown", function()
    RemoveAllSolids()
end)
