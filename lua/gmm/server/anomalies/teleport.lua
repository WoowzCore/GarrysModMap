local Core = GMM_S.AnomalyCore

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

-- ----------------------------------------------------------------------
local function TriggerTeleportFX(Pos)
    sound.Play("ambient/machines/teleport" .. math.random(1, 2) == 1 and "1.wav" or "3.wav", Pos, 85, math.random(90, 115), 1)

    local Effect = EffectData()
    Effect:SetOrigin(Pos + Vector(0, 0, 24))
    Effect:SetMagnitude(2)
    Effect:SetScale(1.2)
    Effect:SetRadius(4)
    util.Effect("Sparks", Effect, true, true)
end

-- ----------------------------------------------------------------------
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
                        mins   = Core.DefaultHullMins,
                        maxs   = Core.DefaultHullMaxs,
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
            mins   = Core.DefaultHullMins,
            maxs   = Core.DefaultHullMaxs,
            mask   = MASK_SOLID_BRUSHONLY
        })

        if DownTrace.Hit and not DownTrace.HitSky and not DownTrace.StartSolid and DownTrace.HitNormal.z > 0.85 then
            local Candidate = DownTrace.HitPos + Vector(0, 0, 4)

            if Candidate:DistToSqr(Origin) >= MinDistSqr and util.IsInWorld(Candidate) then
                local FreeTrace = util.TraceHull({
                    start  = Candidate,
                    endpos = Candidate,
                    mins   = Core.DefaultHullMins,
                    maxs   = Core.DefaultHullMaxs,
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

-- ----------------------------------------------------------------------
local function TeleportPlayerVariant()
    local Target = Core.GetRandomPlayerOrNil()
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

    timer.Simple(0, function()
        if IsValid(Target) then
            Target:Fire("SetLightingOrigin", "", 0)
        end
    end)

    if HasEffects then
        TriggerTeleportFX(Dest)
        Target:ScreenFade(SCREENFADE.IN, Color(255, 255, 255, 90), 0.25, 0)
    end

    if GMM_S.Anomaly.CatchAll then
        GMM_S.Anomaly.CatchAll("Teleport")
    end
end

-- ----------------------------------------------------------------------
local function TeleportAreaShuffleVariant()
    local Target = Core.GetRandomPlayerOrNil()
    local CenterA = nil

    if Target ~= nil and math.random() < 0.7 then
        CenterA = Target:GetPos()
    else
        local Props = GMM_S.Func and GMM_S.Func.GetPhysicsProps() or ents.FindByClass("prop_physics*")
        if #Props == 0 then return end
        CenterA = Props[math.random(#Props)]:GetPos()
    end

    local CenterB = FindSafeFloorPosition(CenterA, TeleportAreaMinDist, TeleportAreaMaxDist)
    if CenterB == nil then return end

    local PropsA = Core.GetPropsNear(CenterA, TeleportAreaRadius, 10)
    local PropsB = Core.GetPropsNear(CenterB, TeleportAreaRadius, 10)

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

        if IsValid(PropA) and IsValid(PropB) and not PropA:IsPlayerHolding() and not PropB:IsPlayerHolding()
                and not Core.HasAnyConstraint(PropA) and not Core.HasAnyConstraint(PropB) then
            local PosA = PropA:GetPos()
            local AngA = PropA:GetAngles()
            local PosB = PropB:GetPos()
            local AngB = PropB:GetAngles()

            Core.MovePropSafely(PropA, PosB, AngB)
            Core.MovePropSafely(PropB, PosA, AngA)
        end
    end

    if #PropsA > SwapLimit then
        for i = SwapLimit + 1, #PropsA do
            local Prop = PropsA[i]
            if IsValid(Prop) and not Prop:IsPlayerHolding() and not Core.HasAnyConstraint(Prop) then
                local Offset = Prop:GetPos() - CenterA
                Core.MovePropSafely(Prop, CenterB + Offset + Vector(0, 0, 8), nil)
            end
        end
    end

    if Target ~= nil and Target:GetPos():DistToSqr(CenterA) < (450 * 450) and math.random() < 0.03 then
        Target:SetPos(CenterB + Vector(0, 0, 16))
        Target:SetVelocity(-Target:GetVelocity())

        if HasEffects then
            Target:ScreenFade(SCREENFADE.IN, Color(200, 200, 255, 110), 0.3, 0)
        end
    end

    if GMM_S.Anomaly.CatchAll then
        GMM_S.Anomaly.CatchAll("Teleport")
    end
end

-- ----------------------------------------------------------------------
local function TeleportPropSwapVariant()
    local Props = GMM_S.Func and GMM_S.Func.GetPhysicsProps() or ents.FindByClass("prop_physics*")
    if #Props < 2 then return end

    local Movable = {}
    for i = 1, #Props do
        local Prop = Props[i]
        if IsValid(Prop) and not Prop:IsPlayerHolding() and Core.GetMovablePhysOrNil(Prop) ~= nil
                and not Core.HasAnyConstraint(Prop) then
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

    Core.MovePropSafely(PropA, PosB, AngB)
    Core.MovePropSafely(PropB, PosA, AngA)

    PhysA = PropA:GetPhysicsObject()
    PhysB = PropB:GetPhysicsObject()

    if IsValid(PhysA) then
        PhysA:SetVelocity(VelB)
    end

    if IsValid(PhysB) then
        PhysB:SetVelocity(VelA)
    end

    if GMM_S.Anomaly.CatchAll then
        GMM_S.Anomaly.CatchAll("Teleport")
    end
end

-- ----------------------------------------------------------------------
local function TeleportFloorSinkVariant()
    local Target = Core.GetRandomPlayerOrNil()
    if Target == nil then return end

    local Center = Target:GetPos()
    local Props  = Core.GetPropsNear(Center, TeleportFloorSinkMaxDist, 5)
    if #Props == 0 then return end

    local Count      = math.random(1, math.min(#Props, 3))
    local HasEffects = (math.random() < 0.35)

    for i = 1, Count do
        local Prop = Props[i]
        if IsValid(Prop) and not Prop:IsPlayerHolding() and not Core.HasAnyConstraint(Prop) then
            local PropCenter = Prop:WorldSpaceCenter()
            local FloorTrace = util.TraceLine({
                start  = PropCenter,
                endpos = PropCenter - Vector(0, 0, TeleportFloorDropCheck),
                mask   = MASK_SOLID_BRUSHONLY,
                filter = Prop
            })

            if FloorTrace.Hit and not FloorTrace.HitSky and FloorTrace.HitNormal.z > 0.75 then
                if Core.EmbedEntityInSurface(Prop, FloorTrace.HitPos, FloorTrace.HitNormal) and HasEffects then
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

    if GMM_S.Anomaly.CatchAll then
        GMM_S.Anomaly.CatchAll("Teleport")
    end
end

-- ----------------------------------------------------------------------
local TeleportModes = {
    {1, TeleportPlayerVariant},
    {43, TeleportPropSwapVariant},
    {38, TeleportAreaShuffleVariant},
    {18, TeleportFloorSinkVariant}
}

-- ----------------------------------------------------------------------
GMM_S.Anomaly.Teleport = function()
    Core.PickWeighted(TeleportModes)()
end