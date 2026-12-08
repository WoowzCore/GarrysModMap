local Core = GMM_S.AnomalyCore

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

local function ShakeScatter()
    local Props = GMM_S.Func and GMM_S.Func.GetPhysicsProps() or ents.FindByClass("prop_physics*")
    if #Props == 0 then return end

    for i = 1, #Props do
        local Prop = Props[i]
        if math.random() > 0.99 and GMM_S.Func and GMM_S.Func.ShakeProp then
            GMM_S.Func.ShakeProp(Prop, (math.random() > 0.9 and 10000000 or 10000) * math.random())
        end
    end
end

local function ShakeQuake()
    local Target = Core.GetRandomPlayerOrNil()
    if Target == nil then return end

    local Center = Target:GetPos()
    local Props  = Core.GetPropsNear(Center, ShakeRadius, ShakeMaxProps)
    local Pulse  = 0

    sound.Play("ambient/levels/streetwar/building_rubble" .. math.random(1, 5) .. ".wav", Center, 90, math.random(60, 90), 1)

    timer.Create("gmm_anomaly_quake", ShakePulseDelay, ShakePulses, function()
        Pulse = Pulse + 1

        local Power = math.sin(math.pi * Pulse / ShakePulses)
        local Force = ShakeQuakeForce * Power

        util.ScreenShake(Center, ShakeAmplitude * Power, ShakeFrequency, ShakePulseDelay * 1.5, ShakeRadius)

        for i = 1, #Props do
            local Phys = Core.GetMovablePhysOrNil(Props[i])

            if Phys ~= nil then
                ShakeTemp:SetUnpacked(math.Rand(-1, 1) * Force, math.Rand(-1, 1) * Force, math.Rand(0.3, 1) * Force)

                Phys:Wake()
                Phys:AddVelocity(ShakeTemp)
            end
        end
    end)

    if GMM_S.Anomaly.CatchNear then
        GMM_S.Anomaly.CatchNear("Shake", Center, ShakeRadius)
    end
end

local function ShakeRattle()
    local Target = Core.GetRandomPlayerOrNil()
    if Target == nil then return end

    local Props = Core.GetPropsNear(Target:GetPos(), RattleRadius, RattleMaxProps)
    if #Props == 0 then
        ShakeQuake()
        return
    end

    timer.Create("gmm_anomaly_rattle", RattleDelay, RattleSteps, function()
        for i = 1, #Props do
            local Phys = Core.GetMovablePhysOrNil(Props[i])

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

    if GMM_S.Anomaly.CatchNear then
        GMM_S.Anomaly.CatchNear("Shake", Target:GetPos(), RattleRadius)
    end
end

local function ShakeFloat()
    local Target = Core.GetRandomPlayerOrNil()
    if Target == nil then return end

    local Props = Core.GetPropsNear(Target:GetPos(), FloatRadius, FloatMaxProps)
    if #Props == 0 then
        ShakeQuake()
        return
    end

    for i = 1, #Props do
        local Phys = Core.GetMovablePhysOrNil(Props[i])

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

    if GMM_S.Anomaly.CatchNear then
        GMM_S.Anomaly.CatchNear("Shake", Target:GetPos(), FloatRadius)
    end
end

local ShakeModes = {
    {10, ShakeScatter},
    {1, ShakeQuake},
    {5, ShakeRattle},
    {1, ShakeFloat}
}

GMM_S.Anomaly.Shake = function()
    Core.PickWeighted(ShakeModes)()
end