local Core = GMM_S.AnomalyCore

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

local AjarMin         = 2
local AjarMax         = 6
local SlamStepsMin    = 4
local SlamStepsMax    = 9
local SlamDelayMin    = 0.15
local SlamDelayMax    = 0.4
local KnockCount      = 3
local KnockLong       = 7
local KnockLongChance = 0.15
local KnockDelayMin   = 0.35
local KnockDelayMax   = 0.6

local function IsDoorUsable(Door)
    if GMM_S.Func and GMM_S.Func.CanOpenDoor then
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
        if GMM_S.Anomaly.CatchNear then
            GMM_S.Anomaly.CatchNear("Interact", Picked:GetPos(), InteractNearRadius)
        end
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

    if IsValid(Door) and GMM_S.Anomaly.CatchNear then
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

    if IsValid(Door) and GMM_S.Anomaly.CatchNear then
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

    if IsValid(Door) and GMM_S.Anomaly.CatchNear then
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

    local Target = Core.GetRandomPlayerOrNil()
    local Center = nil
    if Target ~= nil then Center = Target:GetPos() end

    Core.PickWeighted(InteractModes)(Doors, Others, Center)
end