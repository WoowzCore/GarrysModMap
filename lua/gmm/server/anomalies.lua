GMM_S.Anomaly = {}

GMM_S.Anomaly.List = {
    {20, "Shake"       , "Shak1Gravitos10n"},
    {20, "PlaySound"   , "WE1ЯDamBIEnts10n"},
    {20, "Interact"    , "INT=эrac-Tion?"},
    {10, "SpawnEntity" , "Spawn1on"},
    {12, "Modify"      , "Mod1F1cation"},
    {1 , "Magnet"      , "GraV1-TOPhoresis"},
    {4 , "Vanish"      , "DEL;TE-tions"},
    {1 , "RenderGlitch", "GlLiCHtceesi1on"},
    {12, "Teleport"    , "D1SL0cat1on_Sh1ft"},
}

GMM_S.Anomaly.Spawned = {}

GMM_S.Anomaly.FindEntryOrNil = function(Key)
    local List = GMM_S.Anomaly.List
    for i = 1, #List do
        if List[i][2] == Key then return List[i] end
    end

    return nil
end

GMM_S.Anomaly.GetRandom = function()
    local List = GMM_S.Anomaly.List
    if #List == 0 then return nil end

    local TotalWeight = 0
    for i = 1, #List do
        TotalWeight = TotalWeight + List[i][1]
    end

    local RandomChoice  = math.random(1, TotalWeight)
    local CurrentWeight = 0

    for i = 1, #List do
        CurrentWeight = CurrentWeight + List[i][1]
        if RandomChoice <= CurrentWeight then return GMM_S.Anomaly[List[i][2]] end
    end

    return nil
end

-- ----------------------------------------------------------------------
-- Общие функции
-- ----------------------------------------------------------------------

local DefaultHullMins = Vector(-16, -16, 0)
local DefaultHullMaxs = Vector(16, 16, 72)

local function IsInSolid(Pos)
    return bit.band(util.PointContents(Pos), CONTENTS_SOLID) ~= 0
end

local function GetAlivePlayers()
    local Result  = {}
    local Players = player.GetAll()

    for i = 1, #Players do
        if Players[i]:Alive() then Result[#Result + 1] = Players[i] end
    end

    return Result
end

local function GetRandomPlayerOrNil()
    local Alive = GetAlivePlayers()
    if #Alive == 0 then return nil end

    return Alive[math.random(#Alive)]
end

local function PickWeighted(List)
    local Total = 0
    for i = 1, #List do
        Total = Total + List[i][1]
    end

    local Roll = math.random() * Total

    for i = 1, #List do
        Roll = Roll - List[i][1]
        if Roll <= 0 then return List[i][2] end
    end

    return List[#List][2]
end

local function ClearLightingAnchor(Ent)
    if not IsValid(Ent) then return end

    if IsValid(Ent.GMM_LightAnchor) then
        Ent.GMM_LightAnchor:Remove()
        Ent.GMM_LightAnchor = nil
    end

    Ent:Fire("SetLightingOrigin", "", 0)
end

local function ApplyLightingAnchor(Ent, LightPos)
    if not IsValid(Ent) then return end

    local Anchor     = Ent.GMM_LightAnchor
    local AnchorName = "gmm_light_" .. tostring(Ent:EntIndex())

    if not IsValid(Anchor) then
        Anchor = ents.Create("info_target")
        if not IsValid(Anchor) then return end

        Anchor:SetName(AnchorName)
        Anchor:SetPos(LightPos)
        Anchor:Spawn()
        Anchor:Activate()

        Ent.GMM_LightAnchor = Anchor

        Ent:CallOnRemove("gmm_clean_light_anchor", function()
            if IsValid(Anchor) then
                Anchor:Remove()
            end
        end)
    else
        Anchor:SetPos(LightPos)
    end

    Ent:SetKeyValue("lightingorigin", AnchorName)
    Ent:Fire("SetLightingOrigin", AnchorName, 0)

    -- Форсируем пересчет теней и светового кэша на клиенте
    Ent:DrawShadow(false)
    timer.Simple(0, function()
        if IsValid(Ent) then
            Ent:DrawShadow(true)
        end
    end)
end

local function MovePropSafely(Prop, NewPos, NewAngles)
    if not IsValid(Prop) then return end

    ClearLightingAnchor(Prop)

    -- Небольшой подъем на 2 юнита, чтобы база пропа не утопала в микрошероховатостях пола
    local SafePos = NewPos + Vector(0, 0, 2)

    Prop:SetPos(SafePos)
    if NewAngles ~= nil then
        Prop:SetAngles(NewAngles)
    end

    local Phys = Prop:GetPhysicsObject()
    if IsValid(Phys) then
        Phys:SetPos(SafePos)
        if NewAngles ~= nil then
            Phys:SetAngles(NewAngles)
        end
        Phys:Wake()
    end

    Prop:DrawShadow(false)
    timer.Simple(0, function()
        if IsValid(Prop) then
            Prop:DrawShadow(true)
        end
    end)
end

local function EmbedEntityInSurface(Ent, SurfacePos, SurfaceNormal)
    if not IsValid(Ent) then return false end

    local Mins, Maxs = Ent:GetModelBounds()
    if Mins == nil or Maxs == nil or Maxs:LengthSqr() < 1 then
        Mins = DefaultHullMins
        Maxs = DefaultHullMaxs
    end

    local CenterLocal = (Mins + Maxs) * 0.5
    local Corners     = {
        Vector(Mins.x, Mins.y, Mins.z),
        Vector(Mins.x, Mins.y, Maxs.z),
        Vector(Mins.x, Maxs.y, Mins.z),
        Vector(Mins.x, Maxs.y, Maxs.z),
        Vector(Maxs.x, Mins.y, Mins.z),
        Vector(Maxs.x, Mins.y, Maxs.z),
        Vector(Maxs.x, Maxs.y, Mins.z),
        Vector(Maxs.x, Maxs.y, Maxs.z)
    }

    local Angles    = AngleRand()
    local RotCenter = Vector(CenterLocal.x, CenterLocal.y, CenterLocal.z)
    RotCenter:Rotate(Angles)

    local MinDot = math.huge
    local MaxDot = -math.huge

    for j = 1, 8 do
        local Corner = Vector(Corners[j].x, Corners[j].y, Corners[j].z)
        Corner:Rotate(Angles)
        local Dot = Corner:Dot(SurfaceNormal)
        if Dot < MinDot then MinDot = Dot end
        if Dot > MaxDot then MaxDot = Dot end
    end

    local CenterDot = RotCenter:Dot(SurfaceNormal)
    local HalfDepth = CenterDot - MinDot

    if HalfDepth <= 4 then return false end

    local Offset  = math.Clamp(HalfDepth * math.Rand(0.35, 0.65), 4, math.max(4, HalfDepth - 4))
    local PosDist = Offset - CenterDot

    if PosDist < 4 then
        Offset = Offset + (4 - PosDist)
    end

    local CenterPos = SurfacePos + SurfaceNormal * Offset
    local Pos       = CenterPos - RotCenter

    if not IsInSolid(CenterPos) and not IsInSolid(Pos) and (Offset - HalfDepth) < -2 then
        Ent:SetPos(Pos)
        Ent:SetAngles(Angles)
        Ent.PhysgunDisabled = true

        local Phys = Ent:GetPhysicsObject()
        if not IsValid(Phys) then
            Ent:Spawn()
            Ent:Activate()
            Phys = Ent:GetPhysicsObject()
        end

        if IsValid(Phys) then
            Phys:SetPos(Pos)
            Phys:SetAngles(Angles)
            Phys:EnableMotion(false)
            Phys:Sleep()
        end

        -- Точка замера освещения: строго в воздушном пространстве комнаты перед поверхностью
        local SafeLightPos = SurfacePos + SurfaceNormal * 20
        if IsInSolid(SafeLightPos) then
            SafeLightPos = SurfacePos + SurfaceNormal * 4
        end

        ApplyLightingAnchor(Ent, SafeLightPos)

        return true
    end

    return false
end

-- ----------------------------------------------------------------------
-- Тряска
-- ----------------------------------------------------------------------

local ShakeRadius     = 1800
local ShakeMaxProps   = 60
local ShakePulses     = 8
local ShakePulseDelay = 0.4
local ShakeQuakeForce = 140
local ShakeAmplitude  = 6
local ShakeFrequency  = 40

local RattleRadius    = 700
local RattleMaxProps  = 25
local RattleSteps     = 40
local RattleDelay     = 0.075
local RattleHopChance = 0.3
local RattleHop       = 40
local RattleSpin      = 60

local FloatRadius     = 600
local FloatMaxProps   = 20
local FloatMin        = 4
local FloatMax        = 8
local FloatRise       = 60
local FloatSpin       = 40

local ShakeTemp = Vector()

local function GetMovablePhysOrNil(Prop)
    if not IsValid(Prop) then return nil end

    local Phys = Prop:GetPhysicsObject()
    if not IsValid(Phys) then return nil end
    if not Phys:IsMotionEnabled() then return nil end

    return Phys
end

local function GetPropsNear(Center, Radius, Max)
    local Props     = GMM_S.Func.GetPhysicsProps()
    local RadiusSqr = Radius * Radius
    local Result    = {}

    for i = 1, #Props do
        local Prop = Props[i]

        if IsValid(Prop) and Prop:GetPos():DistToSqr(Center) < RadiusSqr then
            Result[#Result + 1] = Prop
        end
    end

    local Count = #Result
    local Limit = math.min(Count, Max)

    for i = 1, Limit do
        local j = math.random(i, Count)
        Result[i], Result[j] = Result[j], Result[i]
    end

    for i = Count, Limit + 1, -1 do
        Result[i] = nil
    end

    return Result
end

local function ShakeScatter()
    local Props = GMM_S.Func.GetPhysicsProps()
    if #Props == 0 then return end

    for _, Prop in ipairs(Props) do
        if math.random() > 0.99 then
            GMM_S.Func.ShakeProp(Prop, (math.random() > 0.9 and 10000000 or 10000) * math.random())
        end
    end
end

local function ShakeQuake()
    local Target = GetRandomPlayerOrNil()
    if Target == nil then return end

    local Center = Target:GetPos()
    local Props  = GetPropsNear(Center, ShakeRadius, ShakeMaxProps)
    local Pulse  = 0

    sound.Play("ambient/levels/streetwar/building_rubble" .. math.random(1, 5) .. ".wav", Center, 90, math.random(60, 90), 1)

    timer.Create("gmm_Anomaly_Quake", ShakePulseDelay, ShakePulses, function()
        Pulse = Pulse + 1

        local Power = math.sin(math.pi * Pulse / ShakePulses)
        local Force = ShakeQuakeForce * Power

        util.ScreenShake(Center, ShakeAmplitude * Power, ShakeFrequency, ShakePulseDelay * 1.5, ShakeRadius)

        for i = 1, #Props do
            local Phys = GetMovablePhysOrNil(Props[i])

            if Phys ~= nil then
                ShakeTemp:SetUnpacked(math.Rand(-1, 1) * Force, math.Rand(-1, 1) * Force, math.Rand(0.3, 1) * Force)

                Phys:Wake()
                Phys:AddVelocity(ShakeTemp)
            end
        end
    end)

    GMM_S.Anomaly.CatchNear("Shake", Center, ShakeRadius)
end

local function ShakeRattle()
    local Target = GetRandomPlayerOrNil()
    if Target == nil then return end

    local Props = GetPropsNear(Target:GetPos(), RattleRadius, RattleMaxProps)
    if #Props == 0 then
        ShakeQuake()
        return
    end

    timer.Create("gmm_Anomaly_Rattle", RattleDelay, RattleSteps, function()
        for i = 1, #Props do
            local Phys = GetMovablePhysOrNil(Props[i])

            if Phys ~= nil then
                Phys:Wake()

                ShakeTemp:SetUnpacked(math.Rand(-RattleSpin, RattleSpin), math.Rand(-RattleSpin, RattleSpin), math.Rand(-RattleSpin, RattleSpin))
                Phys:AddAngleVelocity(ShakeTemp)

                if math.random() < RattleHopChance then
                    ShakeTemp:SetUnpacked(0, 0, math.Rand(RattleHop * 0.3, RattleHop))
                    Phys:AddVelocity(ShakeTemp)
                end
            end
        end
    end)

    GMM_S.Anomaly.CatchNear("Shake", Target:GetPos(), RattleRadius)
end

local function ShakeFloat()
    local Target = GetRandomPlayerOrNil()
    if Target == nil then return end

    local Props = GetPropsNear(Target:GetPos(), FloatRadius, FloatMaxProps)
    if #Props == 0 then
        ShakeQuake()
        return
    end

    for i = 1, #Props do
        local Phys = GetMovablePhysOrNil(Props[i])

        if Phys ~= nil then
            Phys:EnableGravity(false)
            Phys:Wake()

            ShakeTemp:SetUnpacked(0, 0, math.Rand(FloatRise * 0.5, FloatRise))
            Phys:AddVelocity(ShakeTemp)

            ShakeTemp:SetUnpacked(math.Rand(-FloatSpin, FloatSpin), math.Rand(-FloatSpin, FloatSpin), math.Rand(-FloatSpin, FloatSpin))
            Phys:AddAngleVelocity(ShakeTemp)
        end
    end

    timer.Simple(math.Rand(FloatMin, FloatMax), function()
        for i = 1, #Props do
            local Prop = Props[i]

            if IsValid(Prop) then
                local Phys = Prop:GetPhysicsObject()

                if IsValid(Phys) then
                    Phys:EnableGravity(true)
                    Phys:Wake()
                end
            end
        end
    end)

    GMM_S.Anomaly.CatchNear("Shake", Target:GetPos(), FloatRadius)
end

local ShakeModes = {
    {10, ShakeScatter},
    {1, ShakeQuake},
    {5, ShakeRattle},
    {1, ShakeFloat}
}

GMM_S.Anomaly.Shake = function()
    PickWeighted(ShakeModes)()
end

-- ----------------------------------------------------------------------
-- Звуки
-- ----------------------------------------------------------------------

local SoundLevel        = 95
local SoundMinDist      = 250
local SoundMaxDist      = 900
local SoundSpread       = 35
local SoundWallPad      = 16
local SoundBehindChance = 0.5
local SoundStopAfter    = 60
local SoundEmitterModel = "models/props_junk/PopCan01a.mdl"

local function GetSoundPos(Target)
    local Aim = Target:GetAimVector()
    Aim.z = 0

    if Aim:LengthSqr() < 0.01 then
        Aim = Vector(1, 0, 0)
    else
        Aim:Normalize()
    end

    if math.random() < SoundBehindChance then Aim:Mul(-1) end

    local Dir = Aim:Angle()
    Dir.y = Dir.y + math.Rand(-SoundSpread, SoundSpread)

    local Eye   = Target:EyePos()
    local Start = Eye + Dir:Forward() * math.Rand(SoundMinDist, SoundMaxDist)

    local Trace = util.TraceLine({
        start  = Eye,
        endpos = Start,
        mask   = MASK_SOLID_BRUSHONLY
    })

    if Trace.Hit then return Trace.HitPos + Trace.HitNormal * SoundWallPad end

    return Start
end

local function CreateSoundEmitterOrNil(Pos)
    local Emitter = ents.Create("prop_dynamic")
    if not IsValid(Emitter) then return nil end

    Emitter:SetModel(SoundEmitterModel)
    Emitter:SetPos(Pos)
    Emitter:Spawn()
    Emitter:SetNoDraw(true)
    Emitter:SetNotSolid(true)
    Emitter:DrawShadow(false)

    return Emitter
end

GMM_S.Anomaly.PlaySound = function()
    local Target = GetRandomPlayerOrNil()
    if Target == nil then return end

    local Pool
    if math.random() < 0.1 then
        Pool = GMM.Data.AnomalySounds.Rare
    else
        Pool = GMM.Data.AnomalySounds.Common
    end

    if Pool == nil or #Pool == 0 then
        print("[GMM] ANOMALY SOUND POOL EMPTY!")
        return
    end

    local SoundPath = Pool[math.random(1, #Pool)]

    local Emitter = CreateSoundEmitterOrNil(GetSoundPos(Target))
    if Emitter == nil then
        print("[GMM] ANOMALY SOUND EMITTER FAILED! SOUND: " .. tostring(SoundPath))
        return
    end

    Emitter:EmitSound(SoundPath, SoundLevel, math.random(50, 150), math.Rand(0.3, 1), CHAN_AUTO)
    GMM_S.Anomaly.CatchNear("PlaySound", Emitter:GetPos(), SoundMaxDist + 200)

    local Life = SoundDuration(SoundPath)
    if Life <= 0 or Life > SoundStopAfter then
        Life = SoundStopAfter
    else
        Life = Life + 1
    end

    timer.Simple(Life, function()
        if not IsValid(Emitter) then return end

        Emitter:StopSound(SoundPath)
        Emitter:Remove()
    end)
end

-- ----------------------------------------------------------------------
-- Взаимодействие
-- ----------------------------------------------------------------------

local InteractClasses = {
    "func_button",
    "func_rot_button",
    "prop_door_rotating",
    "func_door",
    "func_door_rotating",
    "button_target",
    "prop_button",
    "func_movelinear",
    "func_typewriter"
}

local DoorClasses = {
    ["func_door"]          = true,
    ["func_door_rotating"] = true,
    ["prop_door_rotating"] = true
}

local InteractNearChance = 0.7
local InteractNearRadius = 1500
local DoorNearRadius     = 900

local AjarMin      = 2
local AjarMax      = 6
local SlamStepsMin = 4
local SlamStepsMax = 9
local SlamDelayMin = 0.15
local SlamDelayMax = 0.4
local KnockCount   = 3
local KnockLong    = 7
local KnockLongChance = 0.15
local KnockDelayMin   = 0.35
local KnockDelayMax   = 0.6

local function IsDoorUsable(Door)
    if GMM_S.Func.CanOpenDoor then
        if not GMM_S.Func.CanOpenDoor(Door) then return false end
        return true
    end

    local Flags = Door:GetInternalVariable("m_spawnflags")
    if Flags and (bit.band(Flags, 2048) ~= 0 or bit.band(Flags, 32) ~= 0 or bit.band(Flags, 512) ~= 0) then return false end

    return true
end

local function GatherInteractables()
    local Doors  = {}
    local Others = {}

    for i = 1, #InteractClasses do
        local Class = InteractClasses[i]
        local List  = ents.FindByClass(Class)

        for j = 1, #List do
            local Ent = List[j]

            if not DoorClasses[Class] then
                Others[#Others + 1] = Ent
            elseif IsDoorUsable(Ent) then
                Doors[#Doors + 1] = Ent
            end
        end
    end

    return Doors, Others
end

local function FilterNear(List, Center, Radius)
    if Center == nil then return List end

    local RadiusSqr = Radius * Radius
    local Result    = {}

    for i = 1, #List do
        local Ent = List[i]

        if IsValid(Ent) and Ent:WorldSpaceCenter():DistToSqr(Center) < RadiusSqr then
            Result[#Result + 1] = Ent
        end
    end

    return Result
end

local function PickNearDoorOrNil(Doors, Center)
    local Near = FilterNear(Doors, Center, DoorNearRadius)
    if #Near == 0 then return nil end

    return Near[math.random(#Near)]
end

local function InteractUse(Doors, Others, Center)
    local All = {}

    for i = 1, #Doors do
        All[#All + 1] = Doors[i]
    end

    for i = 1, #Others do
        All[#All + 1] = Others[i]
    end

    if #All == 0 then return end

    local Pool = All

    if math.random() < InteractNearChance then
        local Near = FilterNear(All, Center, InteractNearRadius)
        if #Near > 0 then Pool = Near end
    end

    local Picked = Pool[math.random(#Pool)]
    if IsValid(Picked) then
        Picked:Fire("Use")
        GMM_S.Anomaly.CatchNear("Interact", Picked:GetPos(), InteractNearRadius)
    end
end

local function InteractAjar(Doors, Others, Center)
    local Door = PickNearDoorOrNil(Doors, Center)

    if Door == nil then
        InteractUse(Doors, Others, Center)
        return
    end

    Door:Fire("Open")
    Door:Fire("Close", "", math.Rand(AjarMin, AjarMax))

    if IsValid(Door) then
        GMM_S.Anomaly.CatchNear("Interact", Door:GetPos(), DoorNearRadius)
    end
end

local function SlamStep(Door, Left)
    if not IsValid(Door) then return end

    Door:Fire("Toggle")

    if Left <= 1 then
        Door:Fire("Close", "", 0.4)
        return
    end

    timer.Simple(math.Rand(SlamDelayMin, SlamDelayMax), function()
        SlamStep(Door, Left - 1)
    end)

    if IsValid(Door) then
        GMM_S.Anomaly.CatchNear("Interact", Door:GetPos(), DoorNearRadius)
    end
end

local function InteractSlam(Doors, Others, Center)
    local Door = PickNearDoorOrNil(Doors, Center)

    if Door == nil then
        InteractUse(Doors, Others, Center)
        return
    end

    SlamStep(Door, math.random(SlamStepsMin, SlamStepsMax))

    if IsValid(Door) then
        GMM_S.Anomaly.CatchNear("Interact", Door:GetPos(), DoorNearRadius)
    end
end

local function KnockStep(Door, Left)
    if not IsValid(Door) then return end

    sound.Play("physics/wood/wood_crate_impact_hard" .. math.random(1, 5) .. ".wav", Door:WorldSpaceCenter(), 80, math.random(80, 100), 1)

    if Left <= 1 then return end

    timer.Simple(math.Rand(KnockDelayMin, KnockDelayMax), function()
        KnockStep(Door, Left - 1)
    end)
end

local function InteractKnock(Doors, Others, Center)
    local Door = PickNearDoorOrNil(Doors, Center)

    if Door == nil then
        InteractUse(Doors, Others, Center)
        return
    end

    local Count = KnockCount
    if math.random() < KnockLongChance then Count = KnockLong end

    KnockStep(Door, Count)
end

local InteractModes = {
    {5, InteractUse},
    {3, InteractAjar},
    {1, InteractSlam},
    {3, InteractKnock}
}

GMM_S.Anomaly.Interact = function()
    local Doors, Others = GatherInteractables()
    if #Doors + #Others == 0 then return end

    local Target = GetRandomPlayerOrNil()
    local Center = nil
    if Target ~= nil then Center = Target:GetPos() end

    PickWeighted(InteractModes)(Doors, Others, Center)
end

-- ----------------------------------------------------------------------
-- Спавн
-- ----------------------------------------------------------------------

local SpawnTries           = 24
local SpawnMinDist         = 600
local SpawnMaxDist         = 1800
local SpawnDrop            = 1500
local SpawnNavDrop         = 64
local SpawnFloorNormal     = 0.9
local SpawnLift            = 1
local SpawnHullPad         = 1.15
local SpawnRareChance      = 0.05
local SpawnSuperRareChance = 0.01

local SpawnGroupChance = 0.03
local SpawnGroupMin    = 2
local SpawnGroupMax    = 20
local SpawnGroupTries  = 8
local SpawnGroupSpread = 200
local SpawnGroupDrop   = 48

local SpawnWallChance  = 0.04
local SpawnWallMinDist = 250
local SpawnWallReach   = 1500
local SpawnWallTries   = 12

local SpawnMinDistSqr     = SpawnMinDist * SpawnMinDist
local SpawnWallMinDistSqr = SpawnWallMinDist * SpawnWallMinDist

local DefaultHullMins = Vector(-16, -16, 0)
local DefaultHullMaxs = Vector(16, 16, 72)

local function IsFarFromPlayers(Pos, Players, MinSqr)
    for i = 1, #Players do
        if Players[i]:GetPos():DistToSqr(Pos) < MinSqr then return false end
    end

    return true
end

local function GetGroupCap(Radius)
    if Radius > 80 then return 3 end
    if Radius > 40 then return 8 end

    return SpawnGroupMax
end

local function MeasureHull(Ent)
    local Mins, Maxs = Ent:GetModelBounds()

    if Mins == nil or Maxs == nil or Maxs:LengthSqr() < 1 then
        Mins = DefaultHullMins
        Maxs = DefaultHullMaxs
    end

    local Radius = math.max(Maxs.x, -Mins.x, Maxs.y, -Mins.y) * SpawnHullPad

    return Vector(-Radius, -Radius, Mins.z), Vector(Radius, Radius, Maxs.z), Radius
end

local function TryFloor(Start, Drop, HullMins, HullMaxs)
    local Trace = util.TraceHull({
        start  = Start,
        endpos = Start - Vector(0, 0, Drop),
        mins   = HullMins,
        maxs   = HullMaxs,
        mask   = MASK_SOLID_BRUSHONLY
    })

    if Trace.StartSolid then return nil end
    if not Trace.Hit then return nil end
    if Trace.HitSky or Trace.HitNoDraw then return nil end
    if Trace.HitNormal.z < SpawnFloorNormal then return nil end

    local Pos = Trace.HitPos + Vector(0, 0, SpawnLift)

    if not util.IsInWorld(Pos) then return nil end
    if bit.band(util.PointContents(Pos), MASK_WATER) ~= 0 then return nil end

    local Free = util.TraceHull({
        start  = Pos,
        endpos = Pos,
        mins   = HullMins,
        maxs   = HullMaxs,
        mask   = MASK_SOLID
    })

    if Free.StartSolid or Free.Hit then return nil end

    return Pos
end

local function FindNavAreas(Center)
    if not navmesh.IsLoaded() then return nil end

    local Areas = navmesh.Find(Center, SpawnMaxDist, 200, 200)
    if #Areas == 0 then return nil end

    return Areas
end

local function GetCandidate(Center, Areas, HullMins)
    if Areas ~= nil then
        local Point = Areas[math.random(#Areas)]:GetRandomPoint()
        return Point + Vector(0, 0, 8 - HullMins.z), SpawnNavDrop
    end

    local Rad   = math.rad(math.random(0, 359))
    local Dist  = math.Rand(SpawnMinDist, SpawnMaxDist)
    local Start = Center + Vector(math.cos(Rad) * Dist, math.sin(Rad) * Dist, math.Rand(32, 300))

    if IsInSolid(Start) then return nil, 0 end

    return Start, SpawnDrop
end

local function FindSpawnPos(Target, Players, HullMins, HullMaxs)
    local Center = Target:GetPos()
    local Areas  = FindNavAreas(Center)

    for i = 1, SpawnTries do
        local Start, Drop = GetCandidate(Center, Areas, HullMins)

        if Start ~= nil then
            local Pos = TryFloor(Start, Drop, HullMins, HullMaxs)

            if Pos ~= nil and IsFarFromPlayers(Pos, Players, SpawnMinDistSqr) then return Pos end
        end
    end

    return nil
end

local function FindGroupPos(Anchor, HullMins, HullMaxs, Radius)
    for i = 1, SpawnGroupTries do
        local Rad   = math.rad(math.random(0, 359))
        local Dist  = math.Rand(Radius * 2, Radius * 2 + SpawnGroupSpread)
        local Start = Anchor + Vector(math.cos(Rad) * Dist, math.sin(Rad) * Dist, 8)
        local Pos   = TryFloor(Start, SpawnGroupDrop, HullMins, HullMaxs)

        if Pos ~= nil then return Pos end
    end

    return nil
end

local function TrackSpawned(Ent)
    local List = GMM_S.Anomaly.Spawned

    for i = #List, 1, -1 do
        if not IsValid(List[i]) then table.remove(List, i) end
    end

    List[#List + 1] = Ent
end

local function IsStuck(Ent)
    local Pos = Ent:GetPos()

    local Trace = util.TraceHull({
        start  = Pos,
        endpos = Pos,
        mins   = Ent:OBBMins(),
        maxs   = Ent:OBBMaxs(),
        mask   = MASK_SOLID,
        filter = Ent
    })

    return Trace.StartSolid
end

local function CreateSpawnEntity(Class, Model)
    local Ent = ents.Create(Class)

    if not IsValid(Ent) then
        print("[GMM] ANOMALY SPAWN CLASS INVALID! CLASS: " .. tostring(Class))
        return nil
    end

    if Model ~= nil then
        Ent:SetModel(Model)

        local SkinCount = Ent:SkinCount()
        if SkinCount > 1 then Ent:SetSkin(math.random(0, SkinCount - 1)) end
    end

    return Ent
end

local function PlaceEntity(Ent, Pos)
    Ent:SetPos(Pos)
    Ent:SetAngles(Angle(0, math.random(0, 359), 0))

    Ent.PhysgunDisabled = true

    Ent:Spawn()
    Ent:Activate()

    if IsStuck(Ent) then
        Ent:Remove()
        return false
    end

    if Ent:IsNPC() then Ent:SetSchedule(SCHED_FORCED_GO_RUN) end

    TrackSpawned(Ent)

    GMM_S.Anomaly.CatchNear("SpawnEntity", Pos, 900)

    return true
end

local function PlaceInWall(Ent, Target, Players)
    local Origin = Target:GetPos() + Vector(0, 0, math.Rand(24, 64))

    for i = 1, SpawnWallTries do
        local Dir   = Angle(math.Rand(-20, 20), math.random(0, 359), 0):Forward()
        local Trace = util.TraceLine({
            start  = Origin,
            endpos = Origin + Dir * SpawnWallReach,
            mask   = MASK_SOLID_BRUSHONLY
        })

        if Trace.Hit and not Trace.HitSky and not Trace.HitNoDraw and IsFarFromPlayers(Trace.HitPos, Players, SpawnWallMinDistSqr) then
            if EmbedEntityInSurface(Ent, Trace.HitPos, Trace.HitNormal) then
                TrackSpawned(Ent)
                GMM_S.Anomaly.CatchNear("SpawnEntity", Ent:GetPos(), 900)
                return true
            end
        end
    end

    return false
end

local function PickSpawnPool()
    local Data  = GMM.Data.AnomalySpawn
    local Super = Data.SuperRare
    local Roll  = math.random()

    if Super ~= nil and #Super > 0 and Roll < SpawnSuperRareChance then return Super, true end
    if Roll < SpawnSuperRareChance + SpawnRareChance then return Data.Rare, false end

    return Data.Common, false
end

GMM_S.Anomaly.SpawnEntity = function()
    local Alive = GetAlivePlayers()
    if #Alive == 0 then return end

    local Target  = Alive[math.random(#Alive)]
    local Players = player.GetAll()

    local Pool, Single = PickSpawnPool()
    local Class        = Pool[math.random(#Pool)]
    local Model        = nil

    if Class == "prop_physics" then
        local Models = GMM.Data.AnomalySpawn.Models
        Model = Models[math.random(#Models)]
    end

    local First = CreateSpawnEntity(Class, Model)
    if First == nil then return end

    if Class == "prop_physics" and math.random() < SpawnWallChance and PlaceInWall(First, Target, Players) then return end

    local HullMins, HullMaxs, Radius = MeasureHull(First)

    local Pos = FindSpawnPos(Target, Players, HullMins, HullMaxs)
    if Pos == nil then
        First:Remove()
        return
    end

    if not PlaceEntity(First, Pos) then return end

    local Count = 1
    if not Single and math.random() < SpawnGroupChance then
        Count = math.min(math.random(SpawnGroupMin, SpawnGroupMax), GetGroupCap(Radius))
    end

    for i = 2, Count do
        local Ent = CreateSpawnEntity(Class, Model)
        if Ent == nil then return end

        local GroupPos = FindGroupPos(Pos, HullMins, HullMaxs, Radius)

        if GroupPos == nil then
            Ent:Remove()
        else
            PlaceEntity(Ent, GroupPos)
        end
    end
end

-- ----------------------------------------------------------------------
-- Исчезновение
-- ----------------------------------------------------------------------

local VanishMinDist  = 2000
local VanishMax      = 25
local VanishDelayMax = 6

local VanishMinDistSqr = VanishMinDist * VanishMinDist

local function IsVanishable(Prop, Players)
    if not IsValid(Prop) then return false end
    if Prop:IsPlayerHolding() then return false end
    if not IsFarFromPlayers(Prop:GetPos(), Players, VanishMinDistSqr) then return false end

    return true
end

local function GatherVanishable(Players)
    local Result = {}
    local Seen   = {}
    local Props  = GMM_S.Func.GetPhysicsProps()

    for i = 1, #Props do
        local Prop = Props[i]

        if GetMovablePhysOrNil(Prop) ~= nil and IsVanishable(Prop, Players) then
            Seen[Prop]           = true
            Result[#Result + 1]  = Prop
        end
    end

    local Spawned = GMM_S.Anomaly.Spawned

    for i = 1, #Spawned do
        local Ent = Spawned[i]

        if not Seen[Ent] and IsVanishable(Ent, Players) then
            Result[#Result + 1] = Ent
        end
    end

    return Result
end

GMM_S.Anomaly.Vanish = function()
    local Players = GetAlivePlayers()
    if #Players == 0 then return end

    local Found = GatherVanishable(Players)
    local Count = #Found
    if Count == 0 then return end

    local Limit = math.min(Count, math.random(1, VanishMax))

    for i = 1, Limit do
        local j = math.random(i, Count)
        Found[i], Found[j] = Found[j], Found[i]
    end

    for i = 1, Limit do
        local Prop = Found[i]

        timer.Simple(math.Rand(0, VanishDelayMax), function()
            if not IsVanishable(Prop, GetAlivePlayers()) then return end

            GMM_S.Anomaly.CatchNear("Vanish", Prop:GetPos(), VanishMinDist)
            Prop:Remove()
        end)
    end
end

-- ----------------------------------------------------------------------
-- Глитч
-- ----------------------------------------------------------------------

local NetRenderGlitch = "gmm_Anomaly_RenderGlitch"

util.AddNetworkString(NetRenderGlitch)

local GlitchMinStrength = 0.6
local GlitchMaxStrength = 1.6

local GlitchDurationWeights = {
    { Weight = 65, Min = 0.8,  Max = 1.4  },
    { Weight = 22, Min = 3.5,  Max = 6.0  },
    { Weight = 10, Min = 8.0,  Max = 12.0 },
    { Weight = 3,  Min = 20.0, Max = 30.0 }
}

local function PickGlitchDuration()
    local Total = 0
    for i = 1, #GlitchDurationWeights do
        Total = Total + GlitchDurationWeights[i].Weight
    end

    local Roll = math.Rand(0, Total)
    for i = 1, #GlitchDurationWeights do
        local Entry = GlitchDurationWeights[i]
        Roll = Roll - Entry.Weight
        if Roll <= 0 then
            return math.Rand(Entry.Min, Entry.Max)
        end
    end

    return 1.2
end

local function PickGlitchOrigin()
    local AllPlayers   = player.GetAll()
    local AlivePlayers = {}

    for i = 1, #AllPlayers do
        local Ply = AllPlayers[i]
        if IsValid(Ply) and Ply:Alive() then
            AlivePlayers[#AlivePlayers + 1] = Ply
        end
    end

    if #AlivePlayers > 0 then
        local Picked = AlivePlayers[math.random(1, #AlivePlayers)]
        return Picked:EyePos()
    elseif #AllPlayers > 0 and IsValid(AllPlayers[1]) then
        return AllPlayers[1]:EyePos()
    end

    return Vector(0, 0, 0)
end

GMM_S = GMM_S or {}
GMM_S.Anomaly = GMM_S.Anomaly or {}

GMM_S.Anomaly.RenderGlitch = function()
    local StartTime = CurTime()
    local Duration  = PickGlitchDuration()
    local Strength  = math.Rand(GlitchMinStrength, GlitchMaxStrength)
    local Seed      = math.random(1, 2147483647)
    local Origin    = PickGlitchOrigin()

    net.Start(NetRenderGlitch)
    net.WriteBool(true)
    net.WriteFloat(StartTime)
    net.WriteFloat(Duration)
    net.WriteFloat(Strength)
    net.WriteUInt(Seed, 31)
    net.WriteVector(Origin)
    net.Broadcast()

    if GMM_S.Anomaly.CatchAll then
        GMM_S.Anomaly.CatchAll("RenderGlitch")
    end
end

-- ----------------------------------------------------------------------
-- Модификатор сущностей (Modify)
-- ----------------------------------------------------------------------

local RegisteredModels          = {}
local RegisteredMaterials       = {}
local RegisteredModelsLookup    = {}
local RegisteredMaterialsLookup = {}
local HarvestCompleted          = false

local function RegisterModel(ModelPath)
    if ModelPath == nil or ModelPath == "" then return end
    if not isstring(ModelPath) then return end

    local CleanPath = string.lower(string.gsub(ModelPath, "\\", "/"))
    if not string.find(CleanPath, "%.mdl$") then return end

    if not RegisteredModelsLookup[CleanPath] then
        RegisteredModelsLookup[CleanPath] = true
        RegisteredModels[#RegisteredModels + 1] = CleanPath
    end
end

local function RegisterMaterial(MatPath)
    if MatPath == nil or MatPath == "" then return end
    if not isstring(MatPath) then return end

    local CleanPath = string.lower(string.gsub(MatPath, "\\", "/"))
    CleanPath = string.gsub(CleanPath, "^materials/", "")
    CleanPath = string.gsub(CleanPath, "%.vmt$", "")

    if not RegisteredMaterialsLookup[CleanPath] then
        RegisteredMaterialsLookup[CleanPath] = true
        RegisteredMaterials[#RegisteredMaterials + 1] = CleanPath
    end
end

local function HarvestRegisteredAssets()
    if HarvestCompleted then return end

    -- 1. Сбор с уже существующих сущностей карты
    local Entities = ents.GetAll()
    for i = 1, #Entities do
        local Ent = Entities[i]
        if IsValid(Ent) then
            RegisterModel(Ent:GetModel())

            local Materials = Ent:GetMaterials()
            if Materials ~= nil then
                for j = 1, #Materials do
                    RegisterMaterial(Materials[j])
                end
            end

            RegisterMaterial(Ent:GetMaterial())
        end
    end

    -- 2. Сбор материалов геометрии карты
    local World = game.GetWorld()
    if IsValid(World) then
        local WorldMaterials = World:GetMaterials()
        if WorldMaterials ~= nil then
            for i = 1, #WorldMaterials do
                RegisterMaterial(WorldMaterials[i])
            end
        end
    end

    -- 3. Сбор из оружия и энтити
    local WeaponList = weapons.GetList()
    for i = 1, #WeaponList do
        local Wep = WeaponList[i]
        RegisterModel(Wep.WorldModel)
        RegisterModel(Wep.ViewModel)
    end

    local ScriptedList = scripted_ents.GetList()
    for _, Sent in pairs(ScriptedList) do
        if Sent.t and Sent.t.Model then
            RegisterModel(Sent.t.Model)
        end
    end

    -- 4. Сбор моделей из всех спавн-листов игры
    local SpawnlistFiles = file.Find("settings/spawnlist/*.txt", "GAME")
    if SpawnlistFiles ~= nil then
        for i = 1, #SpawnlistFiles do
            local Content = file.Read("settings/spawnlist/" .. SpawnlistFiles[i], "GAME")
            if Content ~= nil then
                for FoundModel in string.gmatch(Content, 'models/[%w_/%-]+%.mdl') do
                    RegisterModel(FoundModel)
                end
            end
        end
    end

    -- 5. Динамический поисковик по корневым папкам
    local function DynamicCrawl(StartDir, Extension, Limit, AddFunction)
        local Queue = { StartDir }
        local FoundCount = 0

        while #Queue > 0 and FoundCount < Limit do
            local CurrentDir = table.remove(Queue, 1)
            local Files, Dirs = file.Find(CurrentDir .. "/*", "GAME")

            if Files ~= nil then
                local ExtLen = #Extension
                for i = 1, #Files do
                    local FileName = Files[i]
                    if string.sub(FileName, -ExtLen) == Extension then
                        AddFunction(CurrentDir .. "/" .. FileName)
                        FoundCount = FoundCount + 1
                        if FoundCount >= Limit then break end
                    end
                end
            end

            if Dirs ~= nil and FoundCount < Limit then
                for i = 1, #Dirs do
                    Queue[#Queue + 1] = CurrentDir .. "/" .. Dirs[i]
                end
            end
        end
    end

    DynamicCrawl("models", ".mdl", 1500, RegisterModel)
    DynamicCrawl("materials", ".vmt", 1500, RegisterMaterial)

    HarvestCompleted = true
end

hook.Add("OnEntityCreated", "gmm_Anomaly_HarvestLiveAssets", function(Ent)
    timer.Simple(0, function()
        if IsValid(Ent) then
            RegisterModel(Ent:GetModel())

            local Materials = Ent:GetMaterials()
            if Materials ~= nil then
                for i = 1, #Materials do
                    RegisterMaterial(Materials[i])
                end
            end

            RegisterMaterial(Ent:GetMaterial())
        end
    end)
end)

local ModifyPhysMaterials = {
    "super_slippery_slime",
    "rubber",
    "glass",
    "guts",
    "metal_bouncy",
    "ice",
    "slipperymetal",
    "jeeptire"
}

local ModifyAreaRadius      = 700
local ModifyGroupChance     = 0.08
local ModifyGroupMinProps   = 3
local ModifyGroupMaxProps   = 7
local SizeMinRatio          = 0.45
local SizeMaxRatio          = 1.75

local function LerpNumber(Fraction, From, To)
    return From + (To - From) * Fraction
end

-- Безопасная смена модели с фильтром размера и 5 попытками
local function TryApplyModel(Prop, MaxAttempts)
    if #RegisteredModels == 0 then return end

    local OriginalModel = Prop:GetModel()

    local OrigMins, OrigMaxs = Prop:GetModelBounds()
    if OrigMins == nil or OrigMaxs == nil then
        OrigMins = Prop:OBBMins()
        OrigMaxs = Prop:OBBMaxs()
    end

    local OrigSize = (OrigMaxs - OrigMins):Length()
    if OrigSize < 4 then OrigSize = 16 end

    local MinAllowedSize = OrigSize * SizeMinRatio
    local MaxAllowedSize = OrigSize * SizeMaxRatio
    local PropPos        = Prop:GetPos()
    local Success        = false

    for Attempt = 1, MaxAttempts do
        local CandidateModel = RegisteredModels[math.random(#RegisteredModels)]

        if CandidateModel ~= OriginalModel and util.IsValidModel(CandidateModel) then
            util.PrecacheModel(CandidateModel)
            Prop:SetModel(CandidateModel)

            local CandMins, CandMaxs = Prop:GetModelBounds()
            if CandMins ~= nil and CandMaxs ~= nil then
                local CandSize = (CandMaxs - CandMins):Length()

                if CandSize >= MinAllowedSize and CandSize <= MaxAllowedSize then
                    local HullTrace = util.TraceHull({
                        start  = PropPos,
                        endpos = PropPos,
                        mins   = CandMins,
                        maxs   = CandMaxs,
                        mask   = MASK_SOLID_BRUSHONLY,
                        filter = Prop
                    })

                    if not HullTrace.StartSolid then
                        Prop:PhysicsInit(SOLID_VPHYSICS)
                        Prop:SetMoveType(MOVETYPE_VPHYSICS)
                        Prop:SetSolid(SOLID_VPHYSICS)

                        local Phys = Prop:GetPhysicsObject()
                        if IsValid(Phys) then
                            Phys:Wake()
                            Success = true
                            break
                        end
                    end
                end
            end
        end
    end

    if not Success then
        if OriginalModel ~= nil and OriginalModel ~= "" then
            Prop:SetModel(OriginalModel)
            Prop:PhysicsInit(SOLID_VPHYSICS)
            Prop:SetMoveType(MOVETYPE_VPHYSICS)
            Prop:SetSolid(SOLID_VPHYSICS)

            local Phys = Prop:GetPhysicsObject()
            if IsValid(Phys) then Phys:Wake() end
        end
    end
end

-- Применение материала с 5 попытками
local function TryApplyMaterial(Prop, MaxAttempts)
    if #RegisteredMaterials == 0 then return end

    local OriginalMaterial = Prop:GetMaterial()

    for Attempt = 1, MaxAttempts do
        local CandidateMaterial = RegisteredMaterials[math.random(#RegisteredMaterials)]

        if CandidateMaterial ~= OriginalMaterial then
            local Mat = Material(CandidateMaterial)
            if not Mat:IsError() then
                Prop:SetMaterial(CandidateMaterial)
                return
            end
        end
    end
end

-- Расчет безопасного масштаба по осям в зависимости от размера модели
local function CalculateSafeScaleVector(Prop, ScaleMode)
    local Mins, Maxs = Prop:GetModelBounds()
    if Mins == nil or Maxs == nil then
        Mins = Prop:OBBMins()
        Maxs = Prop:OBBMaxs()
    end

    local Size = 45
    if Mins ~= nil and Maxs ~= nil then
        Size = (Maxs - Mins):Length()
    end

    local MaxScale = 1.10
    if Size <= 25 then
        MaxScale = math.Rand(1.8, 2.6)
    elseif Size <= 60 then
        local Fraction = (Size - 25) / 35
        MaxScale = LerpNumber(Fraction, 1.8, 1.35)
    elseif Size <= 140 then
        local Fraction = (Size - 60) / 80
        MaxScale = LerpNumber(Fraction, 1.35, 1.12)
    else
        MaxScale = math.Rand(1.02, 1.08)
    end

    if ScaleMode == 1 then
        return Vector(MaxScale, MaxScale, math.Rand(0.2, 0.4))
    elseif ScaleMode == 2 then
        return Vector(math.Rand(0.25, 0.5), math.Rand(0.25, 0.5), MaxScale)
    elseif ScaleMode == 3 then
        return Vector(math.Rand(0.4, MaxScale), math.Rand(0.4, MaxScale), math.Rand(0.4, MaxScale))
    elseif ScaleMode == 4 then
        return Vector(MaxScale, math.Rand(0.25, 0.45), math.Rand(0.5, MaxScale))
    else
        local UniformScale = math.Rand(0.45, MaxScale)
        return Vector(UniformScale, UniformScale, UniformScale)
    end
end

-- Таблица весов параметров для случайного выбора
local ModifyTraitWeights = {
    { Weight = 30, Trait = "Color"    },
    { Weight = 26, Trait = "Material" },
    { Weight = 15, Trait = "Scale"    },
    { Weight = 13, Trait = "PhysMat"  },
    { Weight = 8,  Trait = "Mass"     },
    { Weight = 5,  Trait = "Gravity"  },
    { Weight = 2,  Trait = "Model"    },
    { Weight = 1,  Trait = "Ignite"   }
}

-- Чаще всего 1 параметр (~75%), реже 2 (~18%), очень редко 3 (~6%), крайне редко 4 (~1%)
local function RollMutationCount()
    local Roll = math.random()

    if Roll < 0.75 then
        return 1
    elseif Roll < 0.93 then
        return 2
    elseif Roll < 0.99 then
        return 3
    else
        return 4
    end
end

local function PickDistinctTraits(Count)
    local Pool = {}
    for i = 1, #ModifyTraitWeights do
        Pool[i] = ModifyTraitWeights[i]
    end

    local Chosen = {}
    local Needed = math.min(Count, #Pool)

    for Step = 1, Needed do
        local TotalWeight = 0
        for i = 1, #Pool do
            TotalWeight = TotalWeight + Pool[i].Weight
        end

        local Roll = math.Rand(0, TotalWeight)
        local PickedIndex = #Pool

        for i = 1, #Pool do
            Roll = Roll - Pool[i].Weight
            if Roll <= 0 then
                PickedIndex = i
                break
            end
        end

        Chosen[Pool[PickedIndex].Trait] = true
        table.remove(Pool, PickedIndex)
    end

    return Chosen
end

local function GenerateModifyRecipe(ForcedCount)
    HarvestRegisteredAssets()

    local Recipe = {}
    local Count  = ForcedCount or RollMutationCount()
    local Traits = PickDistinctTraits(Count)

    if Traits["Model"] then
        Recipe.ChangeModel = true
    end

    if Traits["Material"] then
        Recipe.ChangeMaterial = true
    end

    if Traits["Scale"] then
        Recipe.ChangeScale = true
        Recipe.ScaleMode   = math.random(1, 5)
    end

    if Traits["Color"] then
        local Alpha = 255
        if math.random() < 0.2 then
            Alpha = math.random(80, 210)
        end
        Recipe.Color = Color(math.random(0, 255), math.random(0, 255), math.random(0, 255), Alpha)
    end

    if Traits["PhysMat"] then
        Recipe.PhysMat = ModifyPhysMaterials[math.random(#ModifyPhysMaterials)]
    end

    if Traits["Gravity"] then
        Recipe.ZeroGravity = true
    end

    if Traits["Mass"] then
        Recipe.Mass = math.Rand(4, 4000)
    end

    if Traits["Ignite"] then
        Recipe.Ignite = math.Rand(3, 8)
    end

    if Traits["PhysMat"] or Traits["Gravity"] or Traits["Mass"] or math.random() < 0.2 then
        Recipe.Impulse = true
    end

    return Recipe
end

local function ApplyRecipeToProp(Prop, Recipe)
    if not IsValid(Prop) then return end
    if Prop:IsPlayerHolding() then return end

    -- 1. Смена модели
    if Recipe.ChangeModel then
        TryApplyModel(Prop, 5)
    end

    -- 2. Смена материала
    if Recipe.ChangeMaterial then
        TryApplyMaterial(Prop, 5)
    end

    -- 3. Масштабирование по осям
    if Recipe.ChangeScale then
        local SafeScale = CalculateSafeScaleVector(Prop, Recipe.ScaleMode)

        local BoneCount = Prop:GetBoneCount()
        if BoneCount ~= nil and BoneCount > 0 then
            for BoneIndex = 0, BoneCount - 1 do
                Prop:ManipulateBoneScale(BoneIndex, SafeScale)
            end
        else
            Prop:ManipulateBoneScale(0, SafeScale)
        end
    end

    -- 4. Цвет и прозрачность
    if Recipe.Color ~= nil then
        Prop:SetColor(Recipe.Color)
        if Recipe.Color.a < 255 then
            Prop:SetRenderMode(RENDERMODE_TRANSCOLOR)
        end
    end

    -- 5. Физические свойства
    local Phys = Prop:GetPhysicsObject()
    if IsValid(Phys) then
        if Recipe.PhysMat ~= nil then
            Phys:SetMaterial(Recipe.PhysMat)
        end

        if Recipe.ZeroGravity ~= nil then
            Phys:EnableGravity(false)
        end

        if Recipe.Mass ~= nil then
            Phys:SetMass(Recipe.Mass)
        end

        if Recipe.Impulse then
            Phys:Wake()
            Phys:AddAngleVelocity(Vector(math.Rand(-70, 70), math.Rand(-70, 70), math.Rand(-70, 70)))
        end
    end

    -- 6. Поджог
    if Recipe.Ignite ~= nil then
        Prop:Ignite(Recipe.Ignite)
    end

    -- Эффекты
    local Center = Prop:WorldSpaceCenter()
    sound.Play("weapons/physcannon/energy_sing_explosion2.wav", Center, 70, math.random(120, 160), 0.6)

    local Effect = EffectData()
    Effect:SetOrigin(Center)
    Effect:SetMagnitude(1.5)
    Effect:SetScale(0.8)
    Effect:SetRadius(3)
    util.Effect("Sparks", Effect, true, true)

    GMM_S.Anomaly.CatchNear("Modify", Center, ModifyAreaRadius)
end

GMM_S.Anomaly.Modify = function()
    local Target = GetRandomPlayerOrNil()
    if Target == nil then return end

    local Center = Target:GetPos()

    -- Очень редко затрагивает группу сущностей (8% шанс)
    if math.random() < ModifyGroupChance then
        local Props = GetPropsNear(Center, ModifyAreaRadius, math.random(ModifyGroupMinProps, ModifyGroupMaxProps))
        if #Props == 0 then return end

        -- Либо одинаковый рецепт на всех (50%), либо у каждого свой случайный (50%)
        local SameRecipeForAll = (math.random() < 0.5)
        local GroupRecipe      = nil

        if SameRecipeForAll then
            GroupRecipe = GenerateModifyRecipe()
        end

        for i = 1, #Props do
            local StepProp   = Props[i]
            local StepRecipe = GroupRecipe or GenerateModifyRecipe()

            timer.Simple((i - 1) * 0.1, function()
                if IsValid(StepProp) then
                    ApplyRecipeToProp(StepProp, StepRecipe)
                end
            end)
        end
    else
        -- Чаще всего: берется 1 проп и меняется точечно (преимущественно 1 параметр)
        local Props = GetPropsNear(Center, ModifyAreaRadius * 1.5, 12)
        if #Props == 0 then return end

        local PickedProp = Props[math.random(#Props)]
        local Recipe     = GenerateModifyRecipe()

        ApplyRecipeToProp(PickedProp, Recipe)
    end
end

-- ----------------------------------------------------------------------
-- Магнит (Сингулярность)
-- ----------------------------------------------------------------------

local NetMagnet = "gmm_Anomaly_Magnet"

if SERVER then
    util.AddNetworkString(NetMagnet)
end

local MagnetNextId = 1

local MagnetSpawnMinDist  = 850
local MagnetSpawnMaxDist  = 1600
local MagnetStrengthMin   = 120
local MagnetStrengthMax   = 620
local MagnetRadiusMin     = 450
local MagnetRadiusMax     = 1000
local MagnetDurationMin   = 6.0
local MagnetDurationMax   = 12.0
local MagnetTickRate      = 0.05
local MagnetPushPropMul   = 1.2
local MagnetPushPlyMul    = 0.6
local MagnetCooldownMin   = 45
local MagnetCooldownMax   = 75
local MagnetNextAllowed   = 0

local function GetMagnetSpawnPosOrNil(Center)
    -- спавн ТОЛЬКО на расстоянии 850-1600: магнит больше не появляется под боком
    for i = 1, 20 do
        local Rad     = math.rad(math.random(0, 359))
        local Dist    = math.Rand(MagnetSpawnMinDist, MagnetSpawnMaxDist)
        local TestPos = Center + Vector(math.cos(Rad) * Dist, math.sin(Rad) * Dist, math.Rand(48, 200))

        local Trace = util.TraceLine({
            start  = Center + Vector(0, 0, 40),
            endpos = TestPos,
            mask   = MASK_SOLID_BRUSHONLY
        })

        if not Trace.Hit and not IsInSolid(TestPos) and util.IsInWorld(TestPos) then
            return TestPos
        end
    end

    return nil
end

GMM_S.Anomaly.Magnet = function()
    -- кулдаун: магнит не спамится (не чаще раза в 45-75 секунд)
    if CurTime() < MagnetNextAllowed then return end

    local Target = GetRandomPlayerOrNil()
    if Target == nil then return end

    local Pos = GetMagnetSpawnPosOrNil(Target:GetPos())
    if Pos == nil then return end

    MagnetNextAllowed = CurTime() + math.Rand(MagnetCooldownMin, MagnetCooldownMax)

    local MagnetId   = MagnetNextId
    MagnetNextId     = MagnetNextId + 1

    -- сила 0..1 со сдвигом к слабым: сильные магниты редки, слабые частые
    local Power      = math.random() ^ 2.4
    local IsAttract  = (math.random() < 0.65)
    local Strength   = MagnetStrengthMin + (MagnetStrengthMax - MagnetStrengthMin) * Power
    local Radius     = MagnetRadiusMin + (MagnetRadiusMax - MagnetRadiusMin) * Power
    local Duration   = MagnetDurationMin + (MagnetDurationMax - MagnetDurationMin) * Power
    local RadiusSqr  = Radius * Radius
    local TimerName  = "gmm_Anomaly_Magnet_" .. MagnetId

    -- Внутри GMM_S.Anomaly.Magnet после отправки NetMagnet:
    net.Start(NetMagnet)
        net.WriteUInt(MagnetId, 32)
        net.WriteBool(true)
        net.WriteVector(Pos)
        net.WriteFloat(Radius)
        net.WriteFloat(Duration)
        net.WriteBool(IsAttract)
        net.WriteFloat(Power)
    net.Broadcast()

    sound.Play("ambient/machines/teleport1.wav", Pos, 95, IsAttract and 80 or 120, 1)

    -- Моментально изучается всеми в момент появления магнита на карте
    GMM_S.Anomaly.CatchAll("Magnet")
    
    timer.Create(TimerName, MagnetTickRate, math.floor(Duration / MagnetTickRate), function()
        -- Физическое воздействие на пропы
        local Props = GMM_S.Func.GetPhysicsProps()
        for i = 1, #Props do
            local Prop = Props[i]
            if IsValid(Prop) then
                local PropPos = Prop:GetPos()
                local DistSqr = PropPos:DistToSqr(Pos)

                if DistSqr < RadiusSqr and DistSqr > 64 then
                    local Phys = GetMovablePhysOrNil(Prop)
                    if Phys ~= nil then
                        local Dist = math.sqrt(DistSqr)
                        local Factor = 1.0 - (Dist / Radius)
                        local Dir = (Pos - PropPos):GetNormalized()

                        if not IsAttract then
                            Dir = Dir * -1
                        end

                        Phys:Wake()
                        Phys:AddVelocity(Dir * (Strength * Factor * MagnetPushPropMul * MagnetTickRate))
                    end
                end
            end
        end

        -- Воздействие на игроков
        local Players = player.GetAll()
        for i = 1, #Players do
            local Ply = Players[i]
            if IsValid(Ply) and Ply:Alive() and Ply:GetMoveType() == MOVETYPE_WALK then
                local PlyPos = Ply:GetPos() + Vector(0, 0, 32)
                local DistSqr = PlyPos:DistToSqr(Pos)

                if DistSqr < RadiusSqr and DistSqr > 64 then
                    local Dist = math.sqrt(DistSqr)
                    local Factor = 1.0 - (Dist / Radius)
                    local Dir = (Pos - PlyPos):GetNormalized()

                    if not IsAttract then
                        Dir = Dir * -1
                    end

                    Ply:SetVelocity(Dir * (Strength * Factor * MagnetPushPlyMul * MagnetTickRate))
                end
            end
        end
    end)

    -- Удаление магнита по окончанию действия
    timer.Simple(Duration, function()
        timer.Remove(TimerName)

        sound.Play("ambient/levels/labs/electric_explosion1.wav", Pos, 90, math.random(85, 115), 1)

        net.Start(NetMagnet)
            net.WriteUInt(MagnetId, 32)
            net.WriteBool(false)
        net.Broadcast()
    end)
end

-- ----------------------------------------------------------------------
-- Телепортация (Дислокация / Смещение)
-- ----------------------------------------------------------------------

local TeleportPlayerMinDist    = 1000
local TeleportPlayerMaxDist    = 3500
local TeleportAreaRadius       = 700
local TeleportAreaMinDist      = 1200
local TeleportAreaMaxDist      = 3000
local TeleportPropSwapMinDist  = 600
local TeleportFloorSinkMaxDist = 800
local TeleportFloorDropCheck   = 400

local TeleportPlayerMinDistSqr   = TeleportPlayerMinDist * TeleportPlayerMinDist
local TeleportPropSwapMinDistSqr = TeleportPropSwapMinDist * TeleportPropSwapMinDist

local function TriggerTeleportFX(Pos)
    sound.Play("ambient/machines/teleport" .. math.random(1, 3) .. ".wav", Pos, 85, math.random(90, 115), 1)

    local Effect = EffectData()
    Effect:SetOrigin(Pos + Vector(0, 0, 24))
    Effect:SetMagnitude(2)
    Effect:SetScale(1.2)
    Effect:SetRadius(4)
    util.Effect("Sparks", Effect, true, true)
end

local function FindSafeFloorPosition(Origin, MinDist, MaxDist)
    local MinDistSqr = MinDist * MinDist

    if navmesh.IsLoaded() then
        local Areas = navmesh.Find(Origin, MaxDist, 250, 250)
        if #Areas > 0 then
            for Attempt = 1, 20 do
                local Area  = Areas[math.random(#Areas)]
                local Point = Area:GetRandomPoint()

                if Point:DistToSqr(Origin) >= MinDistSqr then
                    local Candidate = Point + Vector(0, 0, 8)
                    local FreeTrace = util.TraceHull({
                        start  = Candidate,
                        endpos = Candidate,
                        mins   = DefaultHullMins,
                        maxs   = DefaultHullMaxs,
                        mask   = MASK_PLAYERSOLID
                    })

                    if not FreeTrace.StartSolid and not FreeTrace.Hit then
                        return Candidate
                    end
                end
            end
        end
    end

    for Attempt = 1, 28 do
        local Rad   = math.rad(math.random(0, 359))
        local Dist  = math.Rand(MinDist, MaxDist)
        local Start = Origin + Vector(math.cos(Rad) * Dist, math.sin(Rad) * Dist, math.Rand(64, 256))

        local DownTrace = util.TraceHull({
            start  = Start,
            endpos = Start - Vector(0, 0, 1200),
            mins   = DefaultHullMins,
            maxs   = DefaultHullMaxs,
            mask   = MASK_SOLID_BRUSHONLY
        })

        if DownTrace.Hit and not DownTrace.HitSky and not DownTrace.StartSolid and DownTrace.HitNormal.z > 0.85 then
            local Candidate = DownTrace.HitPos + Vector(0, 0, 4)

            if Candidate:DistToSqr(Origin) >= MinDistSqr and util.IsInWorld(Candidate) then
                local FreeTrace = util.TraceHull({
                    start  = Candidate,
                    endpos = Candidate,
                    mins   = DefaultHullMins,
                    maxs   = DefaultHullMaxs,
                    mask   = MASK_PLAYERSOLID
                })

                if not FreeTrace.StartSolid and not FreeTrace.Hit then
                    return Candidate
                end
            end
        end
    end

    return nil
end

-- Вариант 1 (Редкий): Телепортация игрока
local function TeleportPlayerVariant()
    local Target = GetRandomPlayerOrNil()
    if Target == nil then return end

    local Origin = Target:GetPos()
    local Dest   = FindSafeFloorPosition(Origin, TeleportPlayerMinDist, TeleportPlayerMaxDist)
    if Dest == nil then return end

    local HasEffects = (math.random() < 0.5)

    if HasEffects then
        TriggerTeleportFX(Origin)
    end

    Target:SetPos(Dest)
    Target:SetVelocity(-Target:GetVelocity())

    if HasEffects then
        TriggerTeleportFX(Dest)
        Target:ScreenFade(SCREENFADE.IN, Color(255, 255, 255, 90), 0.25, 0)
    end

    GMM_S.Anomaly.CatchAll("Teleport")
end

-- Вариант 2: Перемешивание пропов в двух зонах
local function TeleportAreaShuffleVariant()
    local Target = GetRandomPlayerOrNil()
    local CenterA = nil

    if Target ~= nil and math.random() < 0.7 then
        CenterA = Target:GetPos()
    else
        local Props = GMM_S.Func.GetPhysicsProps()
        if #Props == 0 then return end
        CenterA = Props[math.random(#Props)]:GetPos()
    end

    local CenterB = FindSafeFloorPosition(CenterA, TeleportAreaMinDist, TeleportAreaMaxDist)
    if CenterB == nil then return end

    local PropsA = GetPropsNear(CenterA, TeleportAreaRadius, 10)
    local PropsB = GetPropsNear(CenterB, TeleportAreaRadius, 10)

    if #PropsA == 0 and #PropsB == 0 then return end

    local HasEffects = (math.random() < 0.45)

    if HasEffects then
        TriggerTeleportFX(CenterA)
        TriggerTeleportFX(CenterB)
    end

    local SwapLimit = math.min(#PropsA, #PropsB)
    for i = 1, SwapLimit do
        local PropA = PropsA[i]
        local PropB = PropsB[i]

        if IsValid(PropA) and IsValid(PropB) and not PropA:IsPlayerHolding() and not PropB:IsPlayerHolding() then
            local PosA = PropA:GetPos()
            local AngA = PropA:GetAngles()
            local PosB = PropB:GetPos()
            local AngB = PropB:GetAngles()

            MovePropSafely(PropA, PosB, AngB)
            MovePropSafely(PropB, PosA, AngA)
        end
    end

    if #PropsA > SwapLimit then
        for i = SwapLimit + 1, #PropsA do
            local Prop = PropsA[i]
            if IsValid(Prop) and not Prop:IsPlayerHolding() then
                local Offset = Prop:GetPos() - CenterA
                MovePropSafely(Prop, CenterB + Offset + Vector(0, 0, 8), nil)
            end
        end
    end

    if Target ~= nil and Target:GetPos():DistToSqr(CenterA) < (450 * 450) and math.random() < 0.25 then
        Target:SetPos(CenterB + Vector(0, 0, 16))
        Target:SetVelocity(-Target:GetVelocity())

        if HasEffects then
            Target:ScreenFade(SCREENFADE.IN, Color(200, 200, 255, 110), 0.3, 0)
        end
    end

    GMM_S.Anomaly.CatchAll("Teleport")
end

-- Вариант 3: Одиночный обмен местами двух пропов
local function TeleportPropSwapVariant()
    local Props = GMM_S.Func.GetPhysicsProps()
    if #Props < 2 then return end

    local Movable = {}
    for i = 1, #Props do
        local Prop = Props[i]
        if IsValid(Prop) and not Prop:IsPlayerHolding() and GetMovablePhysOrNil(Prop) ~= nil then
            Movable[#Movable + 1] = Prop
        end
    end

    if #Movable < 2 then return end

    local PropA = Movable[math.random(#Movable)]
    local PosA  = PropA:GetPos()
    local PropB = nil

    for i = 1, #Movable do
        local Candidate = Movable[i]
        if Candidate ~= PropA and Candidate:GetPos():DistToSqr(PosA) >= TeleportPropSwapMinDistSqr then
            PropB = Candidate
            break
        end
    end

    if PropB == nil then return end

    local HasEffects = (math.random() < 0.35)
    local PosB       = PropB:GetPos()
    local AngA       = PropA:GetAngles()
    local AngB       = PropB:GetAngles()

    local PhysA = PropA:GetPhysicsObject()
    local PhysB = PropB:GetPhysicsObject()
    local VelA  = IsValid(PhysA) and PhysA:GetVelocity() or Vector()
    local VelB  = IsValid(PhysB) and PhysB:GetVelocity() or Vector()

    if HasEffects then
        TriggerTeleportFX(PosA)
        TriggerTeleportFX(PosB)
    end

    MovePropSafely(PropA, PosB, AngB)
    MovePropSafely(PropB, PosA, AngA)

    PhysA = PropA:GetPhysicsObject()
    PhysB = PropB:GetPhysicsObject()

    if IsValid(PhysA) then
        PhysA:SetVelocity(VelB)
    end

    if IsValid(PhysB) then
        PhysB:SetVelocity(VelA)
    end

    GMM_S.Anomaly.CatchAll("Teleport")
end

-- Вариант 4: Втапливание пропов в пол (Floor Sink)
local function TeleportFloorSinkVariant()
    local Target = GetRandomPlayerOrNil()
    if Target == nil then return end

    local Center = Target:GetPos()
    local Props  = GetPropsNear(Center, TeleportFloorSinkMaxDist, 5)
    if #Props == 0 then return end

    local Count      = math.random(1, math.min(#Props, 3))
    local HasEffects = (math.random() < 0.35)

    for i = 1, Count do
        local Prop = Props[i]
        if IsValid(Prop) and not Prop:IsPlayerHolding() then
            local PropCenter = Prop:WorldSpaceCenter()
            local FloorTrace = util.TraceLine({
                start  = PropCenter,
                endpos = PropCenter - Vector(0, 0, TeleportFloorDropCheck),
                mask   = MASK_SOLID_BRUSHONLY,
                filter = Prop
            })

            if FloorTrace.Hit and not FloorTrace.HitSky and FloorTrace.HitNormal.z > 0.75 then
                if EmbedEntityInSurface(Prop, FloorTrace.HitPos, FloorTrace.HitNormal) then
                    if HasEffects then
                        sound.Play("physics/concrete/concrete_break" .. math.random(2, 3) .. ".wav", FloorTrace.HitPos, 80, math.random(75, 95), 1)

                        local Effect = EffectData()
                        Effect:SetOrigin(FloorTrace.HitPos)
                        Effect:SetMagnitude(1.5)
                        Effect:SetScale(0.8)
                        util.Effect("Sparks", Effect, true, true)
                    end
                end
            end
        end
    end

    GMM_S.Anomaly.CatchAll("Teleport")
end

local TeleportModes = {
    {12, TeleportPlayerVariant},
    {38, TeleportPropSwapVariant},
    {35, TeleportAreaShuffleVariant},
    {15, TeleportFloorSinkVariant}
}

GMM_S.Anomaly.Teleport = function()
    PickWeighted(TeleportModes)()
end

-- ----------------------------------------------------------------------
-- Система обнаружения аномалий (Изучение при любом срабатывании)
-- ----------------------------------------------------------------------

util.AddNetworkString("gmm_AnomalyDiscovered")

GMM_S.Anomaly.PlayerUnlocked = GMM_S.Anomaly.PlayerUnlocked or {}

local function GetPlayerKeyTable(Ply)
    if not IsValid(Ply) then return {} end
    local Id = Ply:SteamID64() or Ply:SteamID() or "SINGLEPLAYER"
    if GMM_S.Anomaly.PlayerUnlocked[Id] == nil then
        GMM_S.Anomaly.PlayerUnlocked[Id] = {}
    end
    return GMM_S.Anomaly.PlayerUnlocked[Id]
end

GMM_S.Anomaly.IsUnlockedFor = function(Ply, Key)
    if not IsValid(Ply) then return true end
    local Table = GetPlayerKeyTable(Ply)
    return Table[Key] == true
end

GMM_S.Anomaly.UnlockAnomaly = function(Ply, Key)
    if not IsValid(Ply) or Ply:IsBot() then return end

    local Table = GetPlayerKeyTable(Ply)
    if Table[Key] then return end
    Table[Key] = true

    local Entry = GMM_S.Anomaly.FindEntryOrNil(Key)
    local Title = Key
    if Entry ~= nil and Entry[3] ~= nil then
        Title = Entry[3]
    end

    net.Start("gmm_AnomalyDiscovered")
    net.WriteString(Key)
    net.WriteString(Title)
    net.Send(Ply)
end

-- Моментально открывает аномалию всем игрокам на сервере
GMM_S.Anomaly.CatchAll = function(Key)
    local Players = player.GetAll()
    for i = 1, #Players do
        local Ply = Players[i]
        if IsValid(Ply) and not Ply:IsBot() then
            GMM_S.Anomaly.UnlockAnomaly(Ply, Key)
        end
    end
end

-- Перенаправляем старые триггеры на поголовное изучение без проверок расстояния
GMM_S.Anomaly.CatchNear = function(Key, Pos, Radius)
    GMM_S.Anomaly.CatchAll(Key)
end

GMM_S.Anomaly.CatchPlayer = function(Key, Ply)
    GMM_S.Anomaly.CatchAll(Key)
end

-- ----------------------------------------------------------------------
-- Консольная команда принудительного вызова (Host / SuperAdmin Only)
-- ----------------------------------------------------------------------

local function IsHostAllowed(Ply)
    if not IsValid(Ply) then return true end
    if game.SinglePlayer() then return true end
    if Ply:IsListenServerHost() then return true end
    if Ply:IsSuperAdmin() then return true end

    return false
end

local function FindAnomalyKeyCaseInsensitive(InputKey)
    if InputKey == nil or InputKey == "" then return nil end

    local LowerInput = string.lower(string.Trim(InputKey))
    local List       = GMM_S.Anomaly.List

    for i = 1, #List do
        local Key = List[i][2]
        if string.lower(Key) == LowerInput then
            return Key
        end
    end

    return nil
end

local function PrintFeedback(Ply, Message)
    if not IsValid(Ply) then
        print("[GMM Anomaly] " .. Message)
    else
        Ply:PrintMessage(HUD_PRINTCONSOLE, "[GMM Anomaly] " .. Message .. "\n")
    end
end

local function AnomalyAutoComplete(Cmd, ArgStr)
    ArgStr = string.Trim(ArgStr)
    local LowerArg = string.lower(ArgStr)
    local Results  = {}
    local List     = GMM_S.Anomaly.List

    for i = 1, #List do
        local Key = List[i][2]
        if ArgStr == "" or string.sub(string.lower(Key), 1, #LowerArg) == LowerArg then
            Results[#Results + 1] = Cmd .. " " .. Key
        end
    end

    return Results
end

concommand.Add("gmm_anomaly", function(Ply, Cmd, Args, ArgStr)
    if not IsHostAllowed(Ply) then
        PrintFeedback(Ply, "ACCESS DENIED: Command is restricted to the server host.")
        return
    end

    local Requested = Args[1]
    if Requested == nil or Requested == "" then
        PrintFeedback(Ply, "Usage: gmm_anomaly <AnomalyID>")
        PrintFeedback(Ply, "Available IDs:")

        local List = GMM_S.Anomaly.List
        for i = 1, #List do
            PrintFeedback(Ply, "  * " .. List[i][2] .. "  [" .. List[i][3] .. "]")
        end
        return
    end

    local RealKey = FindAnomalyKeyCaseInsensitive(Requested)
    if RealKey == nil or not isfunction(GMM_S.Anomaly[RealKey]) then
        PrintFeedback(Ply, "ERROR: Unknown anomaly ID '" .. tostring(Requested) .. "'. Type 'gmm_anomaly' for list.")
        return
    end

    PrintFeedback(Ply, "Triggering anomaly: " .. RealKey)
    GMM_S.Anomaly[RealKey]()
end, AnomalyAutoComplete, "Forces execution of an anomaly by ID (Host only).")