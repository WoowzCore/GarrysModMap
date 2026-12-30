local Core = GMM_S.AnomalyCore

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

local SpawnRandomModelChance  = 0.02
local SpawnRandomEntityChance = 0.015

local AllGameModels         = nil
local AllSpawnableEntities  = nil

local SpawnMinDistSqr     = SpawnMinDist * SpawnMinDist
local SpawnWallMinDistSqr = SpawnWallMinDist * SpawnWallMinDist

local function CollectAllGameModels()
    if AllGameModels ~= nil then return AllGameModels end

    local Found = {}
    local Queue = {"models"}
    local Index = 1

    while Index <= #Queue do
        local Dir = Queue[Index]
        Index = Index + 1

        local Files, Dirs = file.Find(Dir .. "/*", "GAME")
        if Files ~= nil then
            for i = 1, #Files do
                local Name = Files[i]
                if string.sub(Name, -4) == ".mdl" then
                    Found[#Found + 1] = Dir .. "/" .. Name
                end
            end
        end

        if Dirs ~= nil then
            for i = 1, #Dirs do
                Queue[#Queue + 1] = Dir .. "/" .. Dirs[i]
            end
        end
    end

    AllGameModels = Found
    return Found
end

local function CollectSpawnableEntities()
    if AllSpawnableEntities ~= nil then return AllSpawnableEntities end

    local Found = {}
    local Seen  = {}

    local function Add(Class, Model)
        if type(Class) ~= "string" or Class == "" then return end
        if Class == "prop_physics" or Class == "prop_physics_multiplayer" or Class == "prop_physics_respawnable" or Class == "prop_ragdoll" then return end
        if Seen[Class] ~= nil then return end

        Seen[Class] = true
        Found[#Found + 1] = {Class = Class, Model = Model}
    end

    local WeaponList = weapons.GetList()
    if WeaponList ~= nil then
        for i = 1, #WeaponList do
            local Wep = WeaponList[i]
            if Wep ~= nil and Wep.ClassName ~= nil and Wep.Spawnable ~= false then
                Add(Wep.ClassName, Wep.WorldModel)
            end
        end
    end

    local ScriptedList = scripted_ents.GetList()
    if ScriptedList ~= nil then
        for Class, Sent in pairs(ScriptedList) do
            local Tab = Sent and Sent.t
            if Tab ~= nil and Tab.Spawnable ~= false then
                Add(Class, Tab.Model)
            end
        end
    end

    local SpawnList = list.Get("SpawnableEntities")
    if SpawnList ~= nil then
        for Class, Info in pairs(SpawnList) do
            local Model = nil
            if istable(Info) then
                Model = Info.Model or Info.ModelName
            end
            Add(Class, Model)
        end
    end

    AllSpawnableEntities = Found
    return Found
end

local function IsFarFromPlayers(Pos, Players, MinSqr)
    for i = 1, #Players do
        if Players[i]:GetPos():DistToSqr(Pos) < MinSqr then
            return false
        end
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
        Mins = Core.DefaultHullMins
        Maxs = Core.DefaultHullMaxs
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

    if Core.IsInSolid(Start) then return nil, 0 end

    return Start, SpawnDrop
end

local function FindSpawnPos(Target, Players, HullMins, HullMaxs)
    local Center = Target:GetPos()
    local Areas  = FindNavAreas(Center)

    for i = 1, SpawnTries do
        local Start, Drop = GetCandidate(Center, Areas, HullMins)

        if Start ~= nil then
            local Pos = TryFloor(Start, Drop, HullMins, HullMaxs)
            if Pos ~= nil and IsFarFromPlayers(Pos, Players, SpawnMinDistSqr) then
                return Pos
            end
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
        if not IsValid(List[i]) then
            table.remove(List, i)
        end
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
        print("[GMM] [ERROR] ANOMALY SPAWN CLASS INVALID! CLASS: " .. tostring(Class))
        return nil
    end

    Ent.IsSpawnedFromAnomaly = true

    if Model ~= nil then
        Ent:SetModel(Model)

        local SkinCount = Ent:SkinCount()
        if SkinCount > 1 then
            Ent:SetSkin(math.random(0, SkinCount - 1))
        end
    end

    return Ent
end

local function PlaceEntity(Ent, Pos)
    Ent.PhysgunDisabled = true

    local Ok = pcall(function()
        Ent:SetPos(Pos)
        Ent:SetAngles(Angle(0, math.random(0, 359), 0))
        Ent:Spawn()
        Ent:Activate()
    end)

    if not Ok then
        if IsValid(Ent) then Ent:Remove() end
        return false
    end

    if IsStuck(Ent) then
        local Phys = Ent:GetPhysicsObject()
        if IsValid(Phys) then
            Phys:EnableMotion(false)
            Phys:Sleep()
        end

        TrackSpawned(Ent)

        if GMM_S.Anomaly.CatchNear then
            GMM_S.Anomaly.CatchNear("SpawnEntity", Ent:GetPos(), 900)
        end

        return true
    end

    if Ent:IsNPC() then
        Ent:SetSchedule(SCHED_FORCED_GO_RUN)
    end

    TrackSpawned(Ent)

    if GMM_S.Anomaly.CatchNear then
        GMM_S.Anomaly.CatchNear("SpawnEntity", Pos, 900)
    end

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
            if Core.EmbedEntityInSurface(Ent, Trace.HitPos, Trace.HitNormal) then
                TrackSpawned(Ent)
                if GMM_S.Anomaly.CatchNear then
                    GMM_S.Anomaly.CatchNear("SpawnEntity", Ent:GetPos(), 900)
                end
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

    if Super ~= nil and #Super > 0 and Roll < SpawnSuperRareChance then
        return Super, true
    end
    if Roll < SpawnSuperRareChance + SpawnRareChance then
        return Data.Rare, false
    end

    return Data.Common, false
end

GMM_S.Anomaly.SpawnEntity = function()
    local Alive = Core.GetAlivePlayers()
    if #Alive == 0 then return end

    local Target  = Alive[math.random(#Alive)]
    local Players = player.GetAll()

    local Pool, Single = PickSpawnPool()
    local Class        = Pool[math.random(#Pool)]
    local Model        = nil

    if Class ~= "prop_physics" and math.random() < SpawnRandomEntityChance then
        local Spawnable = CollectSpawnableEntities()
        if #Spawnable > 0 then
            local Pick = Spawnable[math.random(#Spawnable)]
            Class = Pick.Class
            Model = Pick.Model
        end
    end

    if Class == "prop_physics" then
        if math.random() < SpawnRandomModelChance then
            local AllModels = CollectAllGameModels()
            if #AllModels > 0 then
                Model = AllModels[math.random(#AllModels)]
            end
        end

        if Model == nil then
            local Models = GMM.Data.AnomalySpawn.Models
            Model = Models[math.random(#Models)]
        end
    end

    local First = CreateSpawnEntity(Class, Model)
    if First == nil then return end

    if Class == "prop_physics" and math.random() < SpawnWallChance and PlaceInWall(First, Target, Players) then
        return
    end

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