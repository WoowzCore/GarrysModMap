--[[
    Garry's Mod Modification - Anomaly Module: Vanish
    Pure Lua 5.1 ONLY (No GLua C-syntax, No continue)
    Strict ALL CAPS English logging: [GMM] [<STATUS>] <TEXT>
]]

local Core = GMM_S.AnomalyCore

local VanishMinDistClose    = 350
local VanishMinDistCloseSqr = VanishMinDistClose * VanishMinDistClose
local VanishMinDistFar      = 1500
local VanishMinDistFarSqr   = VanishMinDistFar * VanishMinDistFar
local VanishStudyRadius     = 6000
local VanishMax             = 25
local VanishDelayMax        = 4

local function GetAlivePlayers()
    if Core ~= nil and isfunction(Core.GetAlivePlayers) then
        return Core.GetAlivePlayers()
    end

    local Result = {}
    local All = player.GetAll()
    for i = 1, #All do
        local Ply = All[i]
        if IsValid(Ply) and Ply:Alive() then
            Result[#Result + 1] = Ply
        end
    end
    return Result
end

local function GetMovablePhys(Prop)
    if Core ~= nil and isfunction(Core.GetMovablePhysOrNil) then
        return Core.GetMovablePhysOrNil(Prop)
    end

    local Phys = Prop:GetPhysicsObject()
    if IsValid(Phys) and Phys:IsMoveable() then
        return Phys
    end
    return nil
end

local function IsPlayerLookingAt(Ply, TargetPos, TargetEnt)
    local EyePos = Ply:EyePos()
    local AimVec = Ply:GetAimVector()
    local Dir    = (TargetPos - EyePos):GetNormalized()

    if AimVec:Dot(Dir) > 0.42 then
        local Trace = util.TraceLine({
            start  = EyePos,
            endpos = TargetPos,
            filter = Ply,
            mask   = MASK_VISIBLE
        })

        if not Trace.Hit or Trace.Entity == TargetEnt then
            return true
        end
    end

    return false
end

local function IsVanishable(Prop, Players)
    if not IsValid(Prop) then return false end
    if Prop:IsPlayerHolding() then return false end
    if Prop.GMM_IsAwakened == true then return false end
    if Core.HasAnyConstraint(Prop) then return false end

    local PropPos = Prop:WorldSpaceCenter()

    for i = 1, #Players do
        local Ply = Players[i]
        local DistSqr = Ply:GetPos():DistToSqr(PropPos)

        -- Слишком близко к игроку (не исчезать в упор перед лицом)
        if DistSqr < VanishMinDistCloseSqr then
            return false
        end

        -- На средней дистанции исчезает только если игрок НЕ смотрит на проп (за спиной или за стеной)
        if DistSqr < VanishMinDistFarSqr then
            if IsPlayerLookingAt(Ply, PropPos, Prop) then
                return false
            end
        end
    end

    return true
end

local function GetMinPlayerDistSqr(PropPos, Players)
    local MinDist = math.huge
    for i = 1, #Players do
        local DistSqr = Players[i]:GetPos():DistToSqr(PropPos)
        if DistSqr < MinDist then
            MinDist = DistSqr
        end
    end
    return MinDist
end

local function GatherVanishable(Players)
    local Result = {}
    local Seen   = {}
    local Props  = (GMM_S.Func ~= nil and isfunction(GMM_S.Func.GetPhysicsProps)) and GMM_S.Func.GetPhysicsProps() or ents.FindByClass("prop_physics*")

    for i = 1, #Props do
        local Prop = Props[i]
        if GetMovablePhys(Prop) ~= nil and IsVanishable(Prop, Players) then
            Seen[Prop]          = true
            Result[#Result + 1] = Prop
        end
    end

    local Spawned = GMM_S.Anomaly.Spawned or {}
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

    -- Приоритет пропам, находящимся ближе к игрокам (за спиной/за стенами), чтобы исчезновение было заметным
    table.sort(Found, function(A, B)
        return GetMinPlayerDistSqr(A:GetPos(), Players) < GetMinPlayerDistSqr(B:GetPos(), Players)
    end)

    local Limit = math.min(Count, math.random(1, VanishMax))

    for i = 1, Limit do
        local Prop = Found[i]

        timer.Simple(math.Rand(0.1, VanishDelayMax), function()
            local CurrentPlayers = GetAlivePlayers()
            if not IsVanishable(Prop, CurrentPlayers) then return end

            local PropPos = Prop:WorldSpaceCenter()

            if GMM_S.Anomaly.CatchNear ~= nil then
                GMM_S.Anomaly.CatchNear("Vanish", PropPos, VanishStudyRadius)
            end

            Prop:Remove()
        end)
    end
end