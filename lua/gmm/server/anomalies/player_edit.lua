--[[
	GOLU // L-KERNEL
	PATCH: ANOMALY_PLAYER_EDIT
	INTENT: DIRECT PLAYER STAT EDITING WITH SLIGHT STRONG AND RANDOM TIERS
	STATUS: OPTIMIZED
	SIGNATURE: L-KERNEL
]]
--[[ ======================================================================
    GMM ANOMALY SERVER: PLAYER EDIT
    STRICT PURE LUA 5.1 ONLY.

    SERVER
        GMM_S.Anomaly.PlayerEdit: MODIFIES HEALTH, ARMOR, AMMO AND TEMPORARY
        STATS: SCALE, SPEED, GRAVITY, JUMP, MAX HEALTH, COLOR, MATERIAL,
        BONES. RARE CHANCE BREAKS ALL BONES. TIERS: SLIGHT (+/-5), STRONG,
        VERY RARE FULL RANDOM.
====================================================================== ]]

local Core = GMM_S.AnomalyCore

local TierModes = {
    { 72, 1 },
    { 25, 2 },
    { 3, 3 }
}

local StatKeys = {
    "Health", "Armor", "Ammo", "Scale", "Speed",
    "Gravity", "Jump", "MaxHealth", "Color",
    "Material", "Bones"
}

local MaterialPresets = {
    "models/player/kleiner",
    "models/player/alyx",
    "models/player/barney",
    "models/player/gman_high",
    "models/player/police",
    "models/player/swat",
    "models/player/urban",
    "models/player/combine_soldier",
    "models/player/combine_soldier_prisonguard",
    "models/player/combine_super_soldier"
}

local MaterialCandidates = nil

local DefaultAmmoTypes = {
    "Pistol", "SMG1", "AR2", "Buckshot", "357",
    "CrossbowBolt", "Grenade", "Slam", "RPG_Round"
}

local ActiveEdits = {}
local EditToken = 0

local StartSound = "ambient/energy/zap9.wav"
local EndSound   = "buttons/button10.wav"
local BoneBreakChance = 0.06

local function PickSign()
    if math.random() < 0.5 then return -1 end
    return 1
end

local function PickDelta(MinValue, MaxValue)
    return math.random(MinValue, MaxValue) * PickSign()
end

local function RestoreEdit(Id, Silent)
    local State = ActiveEdits[Id]
    if State == nil then return end

    ActiveEdits[Id] = nil
    timer.Remove(State.TimerName)

    local Ply = State.Ply
    if not IsValid(Ply) then return end

    local Saved = State.Saved

    if Saved.Scale ~= nil then
        pcall(function() Ply:SetModelScale(Saved.Scale, 0) end)
    end
    if Saved.ViewOffset ~= nil then
        pcall(function() Ply:SetViewOffset(Saved.ViewOffset) end)
    end
    if Saved.ViewOffsetDucked ~= nil then
        pcall(function() Ply:SetViewOffsetDucked(Saved.ViewOffsetDucked) end)
    end
    if Saved.Speed ~= nil then
        pcall(function() Ply:SetLaggedMovementValue(Saved.Speed) end)
    end
    if Saved.Gravity ~= nil then
        pcall(function() Ply:SetGravity(Saved.Gravity) end)
    end
    if Saved.Jump ~= nil then
        pcall(function() Ply:SetJumpPower(Saved.Jump) end)
    end
    if Saved.MaxHealth ~= nil then
        pcall(function()
            Ply:SetMaxHealth(Saved.MaxHealth)
            if Ply:Health() > Saved.MaxHealth then
                Ply:SetHealth(Saved.MaxHealth)
            end
        end)
    end
    if Saved.Color ~= nil then
        pcall(function() Ply:SetColor(Saved.Color) end)
    end
    if Saved.PlayerColor ~= nil then
        pcall(function() Ply:SetPlayerColor(Saved.PlayerColor) end)
    end
    if Saved.RenderMode ~= nil then
        pcall(function() Ply:SetRenderMode(Saved.RenderMode) end)
    end
    if Saved.Material ~= nil then
        pcall(function() Ply:SetMaterial(Saved.Material) end)
    end
    if Saved.Bones ~= nil then
        for i = 1, #Saved.Bones do
            local Bone = Saved.Bones[i]
            pcall(function() Ply:ManipulateBoneScale(Bone, Vector(1, 1, 1)) end)
            pcall(function() Ply:ManipulateBonePosition(Bone, Vector(0, 0, 0)) end)
            pcall(function() Ply:ManipulateBoneAngles(Bone, Angle(0, 0, 0)) end)
        end
    end

    if not Silent then
        pcall(function() Ply:EmitSound(EndSound, 75, 70, 0.85, CHAN_AUTO) end)
    end
end

local function BeginEdit(Ply)
    local Id = Ply:EntIndex()
    if ActiveEdits[Id] ~= nil then
        RestoreEdit(Id, true)
    end

    EditToken = EditToken + 1
    local State = {
        Ply       = Ply,
        Token     = EditToken,
        Saved     = {},
        TimerName = "gmm_Anomaly_PlayerEdit_" .. Id .. "_" .. EditToken
    }
    ActiveEdits[Id] = State
    return State
end

local function SaveScale(State)
    if State.Saved.Scale ~= nil then return end
    local Ok, Value = pcall(function() return State.Ply:GetModelScale() end)
    if Ok and Value ~= nil then
        State.Saved.Scale = Value
    else
        State.Saved.Scale = 1
    end
end

local function SaveViewOffset(State)
    if State.Saved.ViewOffset ~= nil then return end
    local Ply = State.Ply
    local Ok, Stand = pcall(function() return Ply:GetViewOffset() end)
    if Ok and Stand ~= nil then
        State.Saved.ViewOffset = Vector(Stand.x, Stand.y, Stand.z)
    else
        State.Saved.ViewOffset = Vector(0, 0, 64)
    end

    local OkDuck, Ducked = pcall(function() return Ply:GetViewOffsetDucked() end)
    if OkDuck and Ducked ~= nil then
        State.Saved.ViewOffsetDucked = Vector(Ducked.x, Ducked.y, Ducked.z)
    else
        State.Saved.ViewOffsetDucked = Vector(0, 0, 28)
    end
end

local function SaveSpeed(State)
    if State.Saved.Speed ~= nil then return end
    local Ok, Value = pcall(function() return State.Ply:GetLaggedMovementValue() end)
    if Ok and Value ~= nil then
        State.Saved.Speed = Value
    else
        State.Saved.Speed = 1
    end
end

local function SaveGravity(State)
    if State.Saved.Gravity ~= nil then return end
    local Ok, Value = pcall(function() return State.Ply:GetGravity() end)
    if Ok and Value ~= nil then
        State.Saved.Gravity = Value
    else
        State.Saved.Gravity = 1
    end
end

local function SaveJump(State)
    if State.Saved.Jump ~= nil then return end
    local Ok, Value = pcall(function() return State.Ply:GetJumpPower() end)
    if Ok and Value ~= nil then
        State.Saved.Jump = Value
    else
        State.Saved.Jump = 200
    end
end

local function SaveMaxHealth(State)
    if State.Saved.MaxHealth ~= nil then return end
    local Ok, Value = pcall(function() return State.Ply:GetMaxHealth() end)
    if Ok and Value ~= nil then
        State.Saved.MaxHealth = Value
    else
        State.Saved.MaxHealth = 100
    end
end

local function SaveColor(State)
    if State.Saved.Color ~= nil then return end
    local Ply = State.Ply
    local OrigColor = Ply:GetColor()
    if OrigColor == nil then
        OrigColor = Color(255, 255, 255, 255)
    end
    State.Saved.Color = Color(OrigColor.r, OrigColor.g, OrigColor.b, OrigColor.a)

    local Ok, OrigPly = pcall(function() return Ply:GetPlayerColor() end)
    if Ok and OrigPly ~= nil then
        State.Saved.PlayerColor = Vector(OrigPly.x, OrigPly.y, OrigPly.z)
    else
        State.Saved.PlayerColor = Vector(1, 1, 1)
    end

    local OkMode, OrigMode = pcall(function() return Ply:GetRenderMode() end)
    if OkMode and OrigMode ~= nil then
        State.Saved.RenderMode = OrigMode
    end
end

local function ApplyHealth(State, Tier)
    local Ply = State.Ply
    local Cur = Ply:Health()
    local New
    if Tier == 1 then
        New = Cur + math.random(-5, 5)
    elseif Tier == 2 then
        New = Cur + PickDelta(12, 55)
    else
        New = math.random(5, 300)
    end
    if New < 1 then New = 1 end
    Ply:SetHealth(New)
end

local function ApplyArmor(State, Tier)
    local Ply = State.Ply
    local Cur = Ply:Armor()
    local New
    if Tier == 1 then
        New = Cur + math.random(-5, 5)
    elseif Tier == 2 then
        New = Cur + PickDelta(12, 50)
    else
        New = math.random(0, 255)
    end
    New = math.Clamp(New, 0, 255)
    Ply:SetArmor(New)
end

local function GatherAmmoTypes(Ply)
    local Types = {}
    local Seen = {}
    local Weapons = Ply:GetWeapons()
    if Weapons ~= nil then
        for i = 1, #Weapons do
            local Wep = Weapons[i]
            if IsValid(Wep) then
                local Primary = Wep:GetPrimaryAmmoType()
                local Secondary = Wep:GetSecondaryAmmoType()
                if Primary ~= nil and Primary >= 0 and not Seen[Primary] then
                    Seen[Primary] = true
                    Types[#Types + 1] = Primary
                end
                if Secondary ~= nil and Secondary >= 0 and not Seen[Secondary] then
                    Seen[Secondary] = true
                    Types[#Types + 1] = Secondary
                end
            end
        end
    end

    if #Types == 0 then
        for i = 1, #DefaultAmmoTypes do
            local AmmoType = DefaultAmmoTypes[i]
            if not Seen[AmmoType] then
                Seen[AmmoType] = true
                Types[#Types + 1] = AmmoType
            end
        end
    end

    return Types
end

local function ApplyAmmo(State, Tier)
    local Ply = State.Ply
    local Types = GatherAmmoTypes(Ply)
    if #Types == 0 then return end

    local Count = 1
    if Tier >= 2 and #Types > 1 then
        Count = math.random(1, math.min(2, #Types))
    end

    for i = 1, Count do
        local Index = math.random(#Types)
        local AmmoType = Types[Index]
        local Cur = Ply:GetAmmoCount(AmmoType)
        local New
        if Tier == 1 then
            New = Cur + math.random(-5, 5)
        elseif Tier == 2 then
            New = Cur + PickDelta(12, 50)
        else
            New = math.random(0, 250)
        end
        New = math.Clamp(New, 0, 9999)
        Ply:SetAmmo(New, AmmoType)
    end
end

local function ApplyScale(State, Tier)
    SaveScale(State)
    SaveViewOffset(State)
    local Ply = State.Ply
    local Orig = State.Saved.Scale
    local New
    if Tier == 1 then
        New = Orig * math.Rand(0.95, 1.05)
    elseif Tier == 2 then
        New = Orig * math.Rand(0.55, 1.55)
    else
        New = math.Rand(0.25, 3.0)
    end
    New = math.Clamp(New, 0.1, 5)
    pcall(function() Ply:SetModelScale(New, 0) end)

    local Ratio = New / math.max(Orig, 0.01)
    local BaseStand = State.Saved.ViewOffset
    local BaseDuck = State.Saved.ViewOffsetDucked
    local Stand = Vector(BaseStand.x * Ratio, BaseStand.y * Ratio, BaseStand.z * Ratio)
    local Ducked = Vector(BaseDuck.x * Ratio, BaseDuck.y * Ratio, BaseDuck.z * Ratio)
    pcall(function() Ply:SetViewOffset(Stand) end)
    pcall(function() Ply:SetViewOffsetDucked(Ducked) end)
end

local function ApplySpeed(State, Tier)
    SaveSpeed(State)
    local Ply = State.Ply
    local Orig = State.Saved.Speed
    local New
    if Tier == 1 then
        New = Orig * math.Rand(0.95, 1.05)
    elseif Tier == 2 then
        New = Orig * math.Rand(0.45, 1.85)
    else
        New = math.Rand(0.1, 4.0)
    end
    New = math.Clamp(New, 0.05, 6)
    pcall(function() Ply:SetLaggedMovementValue(New) end)
end

local function ApplyGravity(State, Tier)
    SaveGravity(State)
    local Ply = State.Ply
    local Orig = State.Saved.Gravity
    local New
    if Tier == 1 then
        New = Orig * math.Rand(0.95, 1.05)
    elseif Tier == 2 then
        New = Orig * math.Rand(0.3, 1.75)
    else
        New = math.Rand(0.05, 3.0)
    end
    New = math.Clamp(New, 0, 6)
    pcall(function() Ply:SetGravity(New) end)
end

local function ApplyJump(State, Tier)
    SaveJump(State)
    local Ply = State.Ply
    local Orig = State.Saved.Jump
    local New
    if Tier == 1 then
        New = Orig + math.random(-5, 5)
    elseif Tier == 2 then
        New = Orig + PickDelta(25, 130)
    else
        New = math.Rand(0, 700)
    end
    New = math.Clamp(New, 0, 1000)
    pcall(function() Ply:SetJumpPower(New) end)
end

local function ApplyMaxHealth(State, Tier)
    SaveMaxHealth(State)
    local Ply = State.Ply
    local Orig = State.Saved.MaxHealth
    local New
    if Tier == 1 then
        New = Orig + math.random(-5, 5)
    elseif Tier == 2 then
        New = Orig + PickDelta(15, 70)
    else
        New = math.random(20, 500)
    end
    New = math.Clamp(New, 1, 1000)
    pcall(function()
        Ply:SetMaxHealth(New)
        if Ply:Health() > New then
            Ply:SetHealth(New)
        end
    end)
end

local function ApplyColor(State, Tier)
    SaveColor(State)
    local Ply = State.Ply
    local Orig = State.Saved.Color
    local R, G, B

    if Tier == 1 then
        R = Orig.r + math.random(-5, 5)
        G = Orig.g + math.random(-5, 5)
        B = Orig.b + math.random(-5, 5)
    elseif Tier == 2 then
        R = Orig.r + PickDelta(20, 90)
        G = Orig.g + PickDelta(20, 90)
        B = Orig.b + PickDelta(20, 90)
    else
        R = math.random(0, 255)
        G = math.random(0, 255)
        B = math.random(0, 255)
    end

    R = math.Clamp(R, 0, 255)
    G = math.Clamp(G, 0, 255)
    B = math.Clamp(B, 0, 255)

    pcall(function() Ply:SetColor(Color(R, G, B, 255)) end)
    pcall(function() Ply:SetRenderMode(RENDERMODE_TRANSCOLOR) end)
    local Vec = Vector(R / 255, G / 255, B / 255)
    pcall(function() Ply:SetPlayerColor(Vec) end)
end

local function AddMaterialCandidate(Out, Seen, Path)
    if not isstring(Path) or Path == "" then return end
    local Lower = string.lower(Path)
    if string.find(Lower, "nodraw", 1, true) then return end
    if string.find(Lower, "skybox", 1, true) then return end
    if string.find(Lower, "tools/tools", 1, true) then return end
    if Seen[Path] then return end
    Seen[Path] = true
    Out[#Out + 1] = Path
end

local function EnsureMaterialCandidates()
    if MaterialCandidates ~= nil then return MaterialCandidates end

    local Out = {}
    local Seen = {}

    local World = game.GetWorld()
    if IsValid(World) then
        local WorldMats = World:GetMaterials()
        if WorldMats ~= nil then
            for i = 1, #WorldMats do
                AddMaterialCandidate(Out, Seen, WorldMats[i])
            end
        end
    end

    local Entities = ents.GetAll()
    for i = 1, #Entities do
        local Ent = Entities[i]
        if IsValid(Ent) then
            local EntMats = Ent:GetMaterials()
            if EntMats ~= nil then
                for j = 1, #EntMats do
                    AddMaterialCandidate(Out, Seen, EntMats[j])
                end
            end
            AddMaterialCandidate(Out, Seen, Ent:GetMaterial())
        end
    end

    for i = 1, #MaterialPresets do
        AddMaterialCandidate(Out, Seen, MaterialPresets[i])
    end

    MaterialCandidates = Out
    return Out
end

local function SaveMaterial(State)
    if State.Saved.Material ~= nil then return end
    local Ok, Orig = pcall(function() return State.Ply:GetMaterial() end)
    if Ok and isstring(Orig) then
        State.Saved.Material = Orig
    else
        State.Saved.Material = ""
    end
end

local function ApplyMaterial(State, Tier)
    SaveMaterial(State)
    local Ply = State.Ply
    local Candidates = EnsureMaterialCandidates()
    if #Candidates == 0 then return end

    local Current = State.Saved.Material or ""
    local Pick = Candidates[math.random(#Candidates)]
    for i = 1, 8 do
        if Pick ~= Current then break end
        Pick = Candidates[math.random(#Candidates)]
    end

    pcall(function() Ply:SetMaterial(Pick) end)
end

local function ApplyBones(State, Tier)
    if State.Saved.Bones == nil then
        State.Saved.Bones = {}
    end

    local Ply = State.Ply
    local Count = 0
    pcall(function() Count = Ply:GetBoneCount() or 0 end)
    if Count <= 1 then return end

    local MaxBones = math.min(Count - 1, 8)
    local Num = math.random(1, math.min(4, MaxBones))
    if Tier == 2 then
        Num = math.random(2, math.min(6, MaxBones))
    elseif Tier == 3 then
        Num = math.random(3, math.min(8, MaxBones))
    end

    local Used = {}
    local Touched = 0
    local Tries = 0
    while Touched < Num and Tries < Num * 12 do
        Tries = Tries + 1
        local Bone = math.random(1, Count - 1)
        if not Used[Bone] then
            Used[Bone] = true
            Touched = Touched + 1
            State.Saved.Bones[#State.Saved.Bones + 1] = Bone

            local Scale
            local Ang
            local Pos
            if Tier == 1 then
                local S = math.Rand(0.88, 1.12)
                Scale = Vector(S, S, S)
                Ang = Angle(math.Rand(-7, 7), math.Rand(-7, 7), math.Rand(-7, 7))
                Pos = Vector(math.Rand(-1.2, 1.2), math.Rand(-1.2, 1.2), math.Rand(-1.2, 1.2))
            elseif Tier == 2 then
                local S = math.Rand(0.55, 1.55)
                Scale = Vector(S, S, S)
                Ang = Angle(math.Rand(-22, 22), math.Rand(-22, 22), math.Rand(-22, 22))
                Pos = Vector(math.Rand(-4, 4), math.Rand(-4, 4), math.Rand(-4, 4))
            else
                local S = math.Rand(0.3, 2.4)
                Scale = Vector(S, S, S)
                Ang = Angle(math.Rand(-65, 65), math.Rand(-65, 65), math.Rand(-65, 65))
                Pos = Vector(math.Rand(-9, 9), math.Rand(-9, 9), math.Rand(-9, 9))
            end

            local Mode = math.random(1, 3)
            if Mode == 1 then
                pcall(function() Ply:ManipulateBoneScale(Bone, Scale) end)
            elseif Mode == 2 then
                pcall(function()
                    Ply:ManipulateBoneAngles(Bone, Ang)
                    Ply:ManipulateBonePosition(Bone, Pos)
                end)
            else
                pcall(function()
                    Ply:ManipulateBoneScale(Bone, Scale)
                    Ply:ManipulateBoneAngles(Bone, Ang)
                    Ply:ManipulateBonePosition(Bone, Pos)
                end)
            end
        end
    end
end

local function BreakAllBones(State)
    local Ply = State.Ply
    local Count = 0
    pcall(function() Count = Ply:GetBoneCount() or 0 end)
    if Count <= 0 then return end

    State.Saved.Bones = {}
    for Bone = 0, Count - 1 do
        State.Saved.Bones[#State.Saved.Bones + 1] = Bone
        local Scale = Vector(math.Rand(0.02, 4.5), math.Rand(0.02, 4.5), math.Rand(0.02, 4.5))
        local Ang = Angle(math.Rand(-180, 180), math.Rand(-180, 180), math.Rand(-180, 180))
        local Pos = Vector(math.Rand(-14, 14), math.Rand(-14, 14), math.Rand(-14, 14))
        pcall(function() Ply:ManipulateBoneScale(Bone, Scale) end)
        pcall(function() Ply:ManipulateBoneAngles(Bone, Ang) end)
        pcall(function() Ply:ManipulateBonePosition(Bone, Pos) end)
    end
end

local function ApplyStat(State, Key, Tier)
    if Key == "Health" then
        ApplyHealth(State, Tier)
    elseif Key == "Armor" then
        ApplyArmor(State, Tier)
    elseif Key == "Ammo" then
        ApplyAmmo(State, Tier)
    elseif Key == "Scale" then
        ApplyScale(State, Tier)
    elseif Key == "Speed" then
        ApplySpeed(State, Tier)
    elseif Key == "Gravity" then
        ApplyGravity(State, Tier)
    elseif Key == "Jump" then
        ApplyJump(State, Tier)
    elseif Key == "MaxHealth" then
        ApplyMaxHealth(State, Tier)
    elseif Key == "Color" then
        ApplyColor(State, Tier)
    elseif Key == "Material" then
        ApplyMaterial(State, Tier)
    else
        ApplyBones(State, Tier)
    end
end

local function PickStats(Tier)
    local Copy = {}
    for i = 1, #StatKeys do
        Copy[i] = StatKeys[i]
    end

    if Tier == 3 then return Copy end

    for i = #Copy, 2, -1 do
        local j = math.random(i)
        Copy[i], Copy[j] = Copy[j], Copy[i]
    end

    local Count = math.random(2, 4)
    if Tier == 2 then
        Count = math.random(3, 5)
    end
    Count = math.min(Count, #Copy)

    local Chosen = {}
    for i = 1, Count do
        Chosen[i] = Copy[i]
    end
    return Chosen
end

GMM_S.Anomaly.PlayerEdit = function()
    local Target = Core.GetRandomPlayerOrNil()
    if Target == nil then return end

    local Tier = Core.PickWeighted(TierModes)
    local State = BeginEdit(Target)
    local Stats = PickStats(Tier)

    for i = 1, #Stats do
        ApplyStat(State, Stats[i], Tier)
    end

    if math.random() < BoneBreakChance then
        BreakAllBones(State)
    end

    pcall(function() Target:EmitSound(StartSound, 75, 110, 0.85, CHAN_AUTO) end)

    local Duration = math.Rand(18, 28)
    if Tier == 2 then
        Duration = math.Rand(26, 38)
    elseif Tier == 3 then
        Duration = math.Rand(36, 52)
    end

    local Id = Target:EntIndex()
    timer.Create(State.TimerName, Duration, 1, function()
        if ActiveEdits[Id] ~= State then return end
        RestoreEdit(Id)
    end)

    if GMM_S.Anomaly.CatchPlayer ~= nil then
        GMM_S.Anomaly.CatchPlayer("PlayerEdit", Target)
    end
end

hook.Add("PostCleanupMap", "gmm_anomaly_playeredit_cleanup", function()
    local Ids = {}
    for Id in pairs(ActiveEdits) do
        Ids[#Ids + 1] = Id
    end
    for i = 1, #Ids do
        RestoreEdit(Ids[i], true)
    end
end)

hook.Add("ShutDown", "gmm_anomaly_playeredit_shutdown", function()
    local Ids = {}
    for Id in pairs(ActiveEdits) do
        Ids[#Ids + 1] = Id
    end
    for i = 1, #Ids do
        RestoreEdit(Ids[i], true)
    end
end)
