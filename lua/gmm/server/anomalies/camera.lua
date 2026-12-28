--[[
	GOLU // L-KERNEL
	PATCH: ANOMALY_CAMERA
	INTENT: SYNCED CAMERA MANIPULATION ANOMALY WITH TARGET AND STRENGTH VARIANTS
	STATUS: OPTIMIZED
	SIGNATURE: L-KERNEL
]]
--[[ ======================================================================
    GMM ANOMALY SERVER: CAMERA
    STRICT PURE LUA 5.1 ONLY.

    SERVER
        GMM_S.Anomaly.Camera: SENDS CAMERA MANIPULATION TO ONE RANDOM PLAYER
        OR ALL PLAYERS. MODES: SLIGHT TURN, SMOOTH TURN, FOCUS OBJECT,
        SPIN, ROTATION SNAP, CONTINUOUS FOCUS TRACKING. STRENGTH: MILD
        OR STRONG.
        NET "gmm_Anomaly_Camera".
====================================================================== ]]

local Core = GMM_S.AnomalyCore
local NetCamera = "gmm_Anomaly_Camera"

util.AddNetworkString(NetCamera)

local TargetModes = {
    { 45, 1 },
    { 55, 2 }
}

local StrengthModes = {
    { 55, 1 },
    { 45, 2 }
}

local CameraModes = {
    { 28, 1 },
    { 24, 2 },
    { 18, 3 },
    { 16, 4 },
    { 14, 5 },
    { 18, 6 }
}

local function IsFocusable(Ent, Target)
    if not IsValid(Ent) or Ent == Target then return false end
    if Ent == game.GetWorld() then return false end
    if not Ent.WorldSpaceCenter then return false end
    if Ent:GetParent() == Target then return false end
    if Ent:IsPlayer() and not Ent:Alive() then return false end
    if Ent:IsWeapon() then return false end
    if Ent:GetClass() == "gmod_hands" then return false end
    if Ent:GetClass() == "viewmodel" then return false end
    return true
end

local function PickFocusTarget(Target)
    local Eye = Target:EyePos()
    local Entities = ents.FindInSphere(Eye, 2200)
    local Candidates = {}

    for i = 1, #Entities do
        local Ent = Entities[i]
        if IsFocusable(Ent, Target) then
            local Center = Ent:WorldSpaceCenter()
            local DistSqr = Center:DistToSqr(Eye)
            if DistSqr > 90 * 90 and DistSqr < 2200 * 2200 then
                Candidates[#Candidates + 1] = { Ent = Ent, Point = Center }
            end
        end
    end

    if #Candidates > 0 then
        local Pick = Candidates[math.random(#Candidates)]
        return Pick.Ent, Pick.Point
    end

    return nil, Eye + Target:GetAimVector() * 650
end

local function PickSign()
    if math.random() < 0.5 then return -1 end
    return 1
end

local function BuildCameraParams(Target, Mode, Strength)
    local IsStrong = Strength == 2
    local Duration = 6
    local Value1 = 0
    local Value2 = 0
    local FocusEnt = nil
    local FocusPoint = Vector(0, 0, 0)

    if Mode == 1 then
        if IsStrong then
            Value1 = math.Rand(38, 70) * PickSign()
            Value2 = math.Rand(14, 26) * PickSign()
            Duration = math.Rand(6, 11)
        else
            Value1 = math.Rand(12, 28) * PickSign()
            Value2 = math.Rand(5, 12) * PickSign()
            Duration = math.Rand(5, 9)
        end
    elseif Mode == 2 then
        if IsStrong then
            Value1 = math.Rand(110, 220) * PickSign()
            Value2 = math.Rand(18, 35) * PickSign()
            Duration = math.Rand(7, 12)
        else
            Value1 = math.Rand(45, 90) * PickSign()
            Value2 = math.Rand(8, 16) * PickSign()
            Duration = math.Rand(6, 10)
        end
    elseif Mode == 3 then
        FocusEnt, FocusPoint = PickFocusTarget(Target)
        if IsStrong then
            Duration = math.Rand(6, 11)
        else
            Duration = math.Rand(5, 9)
        end
    elseif Mode == 6 then
        FocusEnt, FocusPoint = PickFocusTarget(Target)
        if IsStrong then
            Duration = math.Rand(9, 15)
        else
            Duration = math.Rand(7, 12)
        end
    elseif Mode == 4 then
        if IsStrong then
            Value1 = math.Rand(140, 320) * PickSign()
            Value2 = math.Rand(8, 18)
            Duration = math.Rand(5, 10)
        else
            Value1 = math.Rand(35, 75) * PickSign()
            Value2 = math.Rand(3, 8)
            Duration = math.Rand(4, 8)
        end
    else
        if IsStrong then
            Value1 = math.Rand(0.18, 0.38)
            Value2 = math.Rand(25, 65)
            Duration = math.Rand(3.5, 6)
        else
            Value1 = math.Rand(0.45, 0.8)
            Value2 = math.Rand(8, 22)
            Duration = math.Rand(2.5, 4.5)
        end
    end

    return Duration, Value1, Value2, FocusEnt, FocusPoint
end

GMM_S.Anomaly.Camera = function()
    local Target = Core.GetRandomPlayerOrNil()
    if Target == nil then return end

    local TargetMode = Core.PickWeighted(TargetModes)
    local Strength = Core.PickWeighted(StrengthModes)
    local Mode = Core.PickWeighted(CameraModes)
    local Duration, Value1, Value2, FocusEnt, FocusPoint = BuildCameraParams(Target, Mode, Strength)
    local Seed = math.Rand(0, 1000)

    net.Start(NetCamera)
    net.WriteUInt(Mode, 8)
    net.WriteUInt(Strength, 8)
    net.WriteFloat(Duration)
    net.WriteVector(FocusPoint)
    net.WriteEntity(FocusEnt or game.GetWorld())
    net.WriteFloat(Value1)
    net.WriteFloat(Value2)
    net.WriteFloat(Seed)

    if TargetMode == 2 then
        net.Broadcast()
    else
        net.Send(Target)
    end

    if TargetMode == 2 then
        if GMM_S.Anomaly.CatchAll ~= nil then
            GMM_S.Anomaly.CatchAll("Camera")
        end
    elseif GMM_S.Anomaly.CatchPlayer ~= nil then
        GMM_S.Anomaly.CatchPlayer("Camera", Target)
    end
end
