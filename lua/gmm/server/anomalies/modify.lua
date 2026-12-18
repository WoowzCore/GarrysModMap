local Core = GMM_S.AnomalyCore

local RegisteredModels          = {}
local RegisteredMaterials       = {}
local RegisteredModelsLookup    = {}
local RegisteredMaterialsLookup = {}
local HarvestCompleted          = false

local function RegisterModel(ModelPath)
    if ModelPath == nil or ModelPath == "" or not isstring(ModelPath) then return end

    local CleanPath = string.lower(string.gsub(ModelPath, "\\", "/"))
    if not string.find(CleanPath, "%.mdl$") then return end

    if not RegisteredModelsLookup[CleanPath] then
        RegisteredModelsLookup[CleanPath] = true
        RegisteredModels[#RegisteredModels + 1] = CleanPath
    end
end

local function RegisterMaterial(MatPath)
    if MatPath == nil or MatPath == "" or not isstring(MatPath) then return end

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

    local World = game.GetWorld()
    if IsValid(World) then
        local WorldMaterials = World:GetMaterials()
        if WorldMaterials ~= nil then
            for i = 1, #WorldMaterials do
                RegisterMaterial(WorldMaterials[i])
            end
        end
    end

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

hook.Add("OnEntityCreated", "gmm_anomaly_harvest_live_assets", function(Ent)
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

local ModifyAreaRadius    = 700
local ModifyGroupChance   = 0.08
local ModifyGroupMinProps = 3
local ModifyGroupMaxProps = 7
local SizeMinRatio        = 0.45
local SizeMaxRatio        = 1.75

local function LerpNumber(Fraction, From, To)
    return From + (To - From) * Fraction
end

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

    if not Success and OriginalModel ~= nil and OriginalModel ~= "" then
        Prop:SetModel(OriginalModel)
        Prop:PhysicsInit(SOLID_VPHYSICS)
        Prop:SetMoveType(MOVETYPE_VPHYSICS)
        Prop:SetSolid(SOLID_VPHYSICS)

        local Phys = Prop:GetPhysicsObject()
        if IsValid(Phys) then Phys:Wake() end
    end
end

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
    if not IsValid(Prop) or Prop:IsPlayerHolding() then return end

    -- Skip custom entities (tablet, radio, etc.) - their model/material is intentional
    local Class = Prop:GetClass()
    if Class ~= "prop_physics" and Class ~= "prop_physics_multiplayer" and Class ~= "prop_physics_respawnable" then return end

    if Recipe.ChangeModel then
        TryApplyModel(Prop, 5)
    end

    if Recipe.ChangeMaterial then
        TryApplyMaterial(Prop, 5)
    end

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

    if Recipe.Color ~= nil then
        Prop:SetColor(Recipe.Color)
        if Recipe.Color.a < 255 then
            Prop:SetRenderMode(RENDERMODE_TRANSCOLOR)
        end
    end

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

    if Recipe.Ignite ~= nil then
        Prop:Ignite(Recipe.Ignite)
    end

    local Center = Prop:WorldSpaceCenter()
    sound.Play("weapons/physcannon/energy_sing_explosion2.wav", Center, 70, math.random(120, 160), 0.6)

    local Effect = EffectData()
    Effect:SetOrigin(Center)
    Effect:SetMagnitude(1.5)
    Effect:SetScale(0.8)
    Effect:SetRadius(3)
    util.Effect("Sparks", Effect, true, true)

    if GMM_S.Anomaly.CatchNear then
        GMM_S.Anomaly.CatchNear("Modify", Center, ModifyAreaRadius)
    end
end

GMM_S.Anomaly.Modify = function()
    local Target = Core.GetRandomPlayerOrNil()
    if Target == nil then return end

    local Center = Target:GetPos()

    if math.random() < ModifyGroupChance then
        local Props = Core.GetPropsNear(Center, ModifyAreaRadius, math.random(ModifyGroupMinProps, ModifyGroupMaxProps))
        if #Props == 0 then return end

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
        local Props = Core.GetPropsNear(Center, ModifyAreaRadius * 1.5, 12)
        if #Props == 0 then return end

        local PickedProp = Props[math.random(#Props)]
        local Recipe     = GenerateModifyRecipe()

        ApplyRecipeToProp(PickedProp, Recipe)
    end
end