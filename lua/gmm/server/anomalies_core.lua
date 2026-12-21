-- ----------------------------------------------------------------------
-- GMM ANOMALIES CORE & SHARED UTILITIES
-- ----------------------------------------------------------------------

GMM_S             = GMM_S or {}
GMM_S.Anomaly     = GMM_S.Anomaly or {}
GMM_S.AnomalyCore = GMM_S.AnomalyCore or {}
GMM_S.Anomaly.Spawned = GMM_S.Anomaly.Spawned or {}

local Core = GMM_S.AnomalyCore

Core.DefaultHullMins = Vector(-16, -16, 0)
Core.DefaultHullMaxs = Vector(16, 16, 72)

function Core.IsInSolid(Pos)
    return bit.band(util.PointContents(Pos), CONTENTS_SOLID) ~= 0
end

function Core.GetAlivePlayers()
    local Result  = {}
    local Players = player.GetAll()

    for i = 1, #Players do
        local Ply = Players[i]
        if IsValid(Ply) and Ply:Alive() then
            Result[#Result + 1] = Ply
        end
    end

    return Result
end

function Core.GetRandomPlayerOrNil()
    local Alive = Core.GetAlivePlayers()
    if #Alive == 0 then return nil end

    return Alive[math.random(#Alive)]
end

function Core.PickWeighted(List)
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

function Core.ClearLightingAnchor(Ent)
    if not IsValid(Ent) then return end

    if IsValid(Ent.GMM_LightAnchor) then
        Ent.GMM_LightAnchor:Remove()
        Ent.GMM_LightAnchor = nil
    end

    Ent:Fire("SetLightingOrigin", "", 0)
end

function Core.ApplyLightingAnchor(Ent, LightPos)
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

    Ent:DrawShadow(false)
    timer.Simple(0, function()
        if IsValid(Ent) then
            Ent:DrawShadow(true)
        end
    end)
end

function Core.MovePropSafely(Prop, NewPos, NewAngles)
    if not IsValid(Prop) then return end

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

    -- Only freeze if stuck in world geometry (walls/floor), not in other props.
    local Stuck = util.TraceHull({
        start  = SafePos,
        endpos = SafePos,
        mins   = Prop:OBBMins(),
        maxs   = Prop:OBBMaxs(),
        mask   = MASK_SOLID_BRUSHONLY,
        filter = Prop
    })

    if Stuck.StartSolid then
        if IsValid(Phys) then
            Phys:EnableMotion(false)
            Phys:Sleep()
        end

        Prop:DrawShadow(false)
        timer.Simple(0, function()
            if IsValid(Prop) then
                Prop:DrawShadow(true)
            end
        end)
        return
    end

    Prop:DrawShadow(false)
    timer.Simple(0, function()
        if IsValid(Prop) then
            Prop:DrawShadow(true)
            Core.ClearLightingAnchor(Prop)
        end
    end)
end

function Core.EmbedEntityInSurface(Ent, SurfacePos, SurfaceNormal)
    if not IsValid(Ent) then return false end

    local Mins, Maxs = Ent:GetModelBounds()
    if Mins == nil or Maxs == nil or Maxs:LengthSqr() < 1 then
        Mins = Core.DefaultHullMins
        Maxs = Core.DefaultHullMaxs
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

    if not Core.IsInSolid(CenterPos) and not Core.IsInSolid(Pos) and (Offset - HalfDepth) < -2 then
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

        local SafeLightPos = SurfacePos + SurfaceNormal * 20
        if Core.IsInSolid(SafeLightPos) then
            SafeLightPos = SurfacePos + SurfaceNormal * 4
        end

        Core.ApplyLightingAnchor(Ent, SafeLightPos)

        return true
    end

    return false
end

function Core.GetMovablePhysOrNil(Prop)
    if not IsValid(Prop) then return nil end

    local Phys = Prop:GetPhysicsObject()
    if not IsValid(Phys) then return nil end
    if not Phys:IsMotionEnabled() then return nil end

    return Phys
end

function Core.HasAnyConstraint(Ent)
    if not IsValid(Ent) then return false end

    local Constraints = Ent.Constraints
    if Constraints ~= nil then
        for _, Con in pairs(Constraints) do
            if IsValid(Con) then return true end
        end
    end

    if constraint ~= nil and isfunction(constraint.GetAllConstrainedEntities) then
        local Constrained = constraint.GetAllConstrainedEntities(Ent)
        if Constrained ~= nil then
            for Key, Value in pairs(Constrained) do
                local Other = Key
                if type(Key) == "number" then Other = Value end
                if Other ~= nil and Other ~= Ent and IsValid(Other) then return true end
            end
        end
    end

    return false
end

function Core.GetPropsNear(Center, Radius, Max)
    local Props
    if GMM_S.Func and isfunction(GMM_S.Func.GetPhysicsProps) then
        Props = GMM_S.Func.GetPhysicsProps()
    else
        Props = ents.FindByClass("prop_physics*")
    end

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

-- ----------------------------------------------------------------------
-- Автозагрузчик модулей аномалий из папки anomalies/
-- ----------------------------------------------------------------------

local Files = file.Find("gmm/server/anomalies/*.lua", "LUA")

for i = 1, #Files do
    include("gmm/server/anomalies/" .. Files[i])
end