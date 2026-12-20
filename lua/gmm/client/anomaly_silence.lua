--[[
	GOLU // L-KERNEL
	PATCH: ANOMALY_SILENCE_RENDER
	INTENT: CREEPY BLACK FOG, TEXTURE CORRUPTION AND HORROR FEEDBACK FOR THE SILENCE EVENT
	STATUS: OPTIMIZED
	SIGNATURE: L-KERNEL
]]
--[[ ======================================================================
    GMM ANOMALY CLIENT: SILENCE
    STRICT PURE LUA 5.1 ONLY.

    CLIENT
        GMM_C.Silence: Active, Level, FogAmount, FogDistance and seed.
        gmm_Anomaly_Silence NET RECEIVER: updates the silence state and horror layer.
        Think: smooth fog progression, texture distortion and ambient audio.
        PreRender: advances the fog state before the world/skybox fog pass.
        RenderScreenspaceEffects: desaturation, dimming and black tint.
        HUDPaint: dark overlay and distressed BloodRaw title.
        SetupWorldFog / SetupSkyboxFog: smooth black fog closing with each level
        (same scheme as map_f5099cd: linear fog, FogMaxDensity 1, state in PreRender).
        SILENCE PERSISTS UNTIL ANOTHER ANOMALY FIRES OR THE MAP IS CLEANED.
        PostCleanupMap / ShutDown: full visual, horror and material cleanup.
====================================================================== ]]

local NetSilence = "gmm_Anomaly_Silence"

GMM_C = GMM_C or {}
GMM_C.Silence = GMM_C.Silence or {}

local S = GMM_C.Silence

local SilenceMaxLevel = 10
local FogDistances = { 2300, 1800, 1380, 1020, 740, 520, 350, 220, 130, 70 }
local BaseFogDistance = 6500
local FarFogStart = 900
local FogBreath = 0.09
local FadeInSpeed = 0.42
local FadeOutSpeed = 0.22
local TitleText = "SILENCE"
local TitleChars = { "S", "I", "L", "E", "N", "C", "E" }
local DarkTexList = { "dev/graygrid", "dev/dev_measuregeneric01", "dev/dev_measurewall01a", "models/wireframe" }

local AmbientDronePool = {
    "ambient/atmosphere/noise2.wav",
    "ambient/atmosphere/drone1lp.wav",
    "ambient/atmosphere/drone2lp.wav",
    "ambient/atmosphere/drone4lp.wav",
    "ambient/atmosphere/corridor.wav",
    "ambient/atmosphere/corridor2.wav",
    "ambient/atmosphere/underground.wav",
    "ambient/atmosphere/tunnel1.wav",
    "ambient/atmosphere/terrain_rumble1.wav",
    "ambient/atmosphere/hole_amb3.wav",
    "ambient/levels/citadel/citadel_drone_loop1.wav",
    "ambient/levels/citadel/citadel_drone_loop3.wav",
    "ambient/levels/citadel/citadel_sickdrone_loop1.wav",
    "ambient/levels/citadel/citadel_sickdrone_loop2.wav",
    "ambient/levels/citadel/citadel_sickdrone_loop3.wav",
    "ambient/levels/citadel/citadel_sickdrone_loop4.wav",
    "ambient/energy/electric_loop.wav"
}

local AmbientCreepPool = {
    "ambient/materials/creaking.wav",
    "ambient/materials/metal_groan.wav",
    "ambient/materials/shipgroan1.wav",
    "ambient/materials/shipgroan2.wav",
    "ambient/materials/shipgroan3.wav",
    "ambient/materials/rustypipes1.wav",
    "ambient/materials/metal_stress1.wav",
    "ambient/levels/caves/dist_growl1.wav",
    "ambient/levels/caves/dist_growl2.wav",
    "ambient/levels/caves/dist_growl3.wav",
    "ambient/levels/caves/dist_growl4.wav",
    "ambient/levels/caves/cave_heen_loop1.wav",
    "ambient/levels/caves/cave_howl_loop1.wav",
    "ambient/levels/caves/rumble1.wav",
    "ambient/levels/caves/rumble2.wav",
    "ambient/creatures/town_moan1.wav",
    "ambient/creatures/town_muffled_cry1.wav",
    "ambient/creatures/town_scared_sob1.wav",
    "ambient/creatures/town_scared_sob2.wav",
    "ambient/creatures/town_zombie_call1.wav",
    "ambient/wind/wind_moan1.wav",
    "ambient/wind/wind_moan2.wav",
    "ambient/wind/wind_moan4.wav",
    "ambient/levels/citadel/citadel_ambient_voices1.wav",
    "ambient/levels/citadel/strange_talk3.wav",
    "ambient/levels/citadel/strange_talk7.wav",
    "gcorder/breathing/heavy_01.wav",
    "gcorder/breathing/heavy_02.wav"
}

local AmbientStingerPool = {
    "ambient/creatures/town_child_scream1.wav",
    "ambient/creatures/town_scared_breathing1.wav",
    "ambient/voices/f_scream1.wav",
    "ambient/voices/m_scream1.wav",
    "ambient/levels/citadel/citadel_ambient_scream_loop1.wav",
    "ambient/levels/caves/cave_scree_loop1.wav"
}

S.Active = false
S.Level = 0
S.StartTime = 0
S.Seed = 0
S.FogAmount = 0
S.TargetAmount = 0
S.FogDistance = FogDistances[1]
S.TargetDistance = FogDistances[1]
S.LastUpdate = 0
S.NextAmbient = 0
S.NextStinger = 0
S.ActiveSounds = S.ActiveSounds or {}

surface.CreateFont("gmm_Anomaly_Silence_Title", {
    font      = "BloodRaw",
    size      = 128,
    weight    = 900,
    antialias = true,
    extended  = true
})

surface.CreateFont("gmm_Anomaly_Silence_Sub", {
    font      = "Consolas",
    size      = 18,
    weight      = 700,
    antialias = true,
    extended  = true
})

local function Clamp(Value, MinVal, MaxVal)
    if Value < MinVal then return MinVal end
    if Value > MaxVal then return MaxVal end
    return Value
end

-- ----------------------------------------------------------------------
-- MATERIAL REGISTRY
-- ----------------------------------------------------------------------

local SavedMats = {}
local ActiveMods = {}
local ModMap = {}
local CorruptList = {}
local CorruptMap = {}
local ColorCursor = 0
local TfCursor = 0
local TexCursor = 0
local NextCorruptRefresh = 0

-- «Аварийная» текстура: nil, движковая error-клетка или имя *error*.
-- Её нельзя сохранять как оригинал и нельзя восстанавливать на материале.
local function IsBadSilenceTexture(Tex)
    if Tex == nil then return true end
    local OkErr, IsErr = pcall(function() return Tex:IsError() end)
    if not OkErr or IsErr then return true end
    local OkName, Name = pcall(function() return Tex:GetName() end)
    if not OkName or Name == nil or Name == "" then return true end
    if string.find(string.lower(tostring(Name)), "error", 1, true) ~= nil then return true end
    return false
end

local function RestoreField(Name, Field)
    local Saved = SavedMats[Name]
    if Saved == nil or not Saved.Dirty[Field] then return true end
    local Value = Saved.Orig[Field]
    local Ok = pcall(function()
        if Field == "color" then
            Saved.Mat:SetVector("$color2", Value)
        elseif Field == "tf" then
            Saved.Mat:SetMatrix("$basetexturetransform", Value)
        elseif Field == "tex" then
            if IsBadSilenceTexture(Value) then error("bad original texture") end
            Saved.Mat:SetTexture("$basetexture", Value)
        end
    end)
    -- Если восстановить не удалось, оставляем флаг — повторная попытка
    -- произойдёт на следующем тике, а не «забудет» оригинал навсегда.
    if not Ok then return false end
    Saved.Dirty[Field] = nil
    return true
end

local function RestoreAllMaterials()
    for i = #ActiveMods, 1, -1 do
        local Mod = ActiveMods[i]
        RestoreField(Mod.Name, Mod.Field)
        ActiveMods[i] = nil
    end
    ModMap = {}

    local Names = {}
    for Name in pairs(SavedMats) do
        Names[#Names + 1] = Name
    end
    for i = 1, #Names do
        local Name = Names[i]
        local Saved = SavedMats[Name]
        local Fields = {}
        for Field, Dirty in pairs(Saved.Dirty) do
            if Dirty then
                Fields[#Fields + 1] = Field
            end
        end
        for j = 1, #Fields do
            RestoreField(Name, Fields[j])
        end
        local AnyDirty = false
        for _, Dirty in pairs(Saved.Dirty) do
            if Dirty then
                AnyDirty = true
                break
            end
        end
        if not AnyDirty then
            SavedMats[Name] = nil
        end
    end

    for i = #CorruptList, 1, -1 do
        CorruptList[i] = nil
    end
    CorruptMap = {}
    ColorCursor = 0
    TfCursor = 0
    TexCursor = 0
end

local function EnsureSaved(Mat, Field)
    local Name = Mat:GetName()
    if Name == nil or Name == "" then return nil end

    local Saved = SavedMats[Name]
    if Saved == nil then
        Saved = { Mat = Mat, Orig = {}, Dirty = {} }
        SavedMats[Name] = Saved
    end

    if not Saved.Dirty[Field] then
        local Or = nil
        if Field == "color" then
            local Ok, Base = pcall(function() return Mat:GetVector("$color2") end)
            if Ok and Base ~= nil then
                Or = Vector(Base.x, Base.y, Base.z)
            else
                Or = Vector(1, 1, 1)
            end
        elseif Field == "tf" then
            local Ok, MatTf = pcall(function() return Mat:GetMatrix("$basetexturetransform") end)
            if Ok and MatTf ~= nil then
                local Copy = Matrix()
                Copy:SetTranslation(MatTf:GetTranslation())
                Copy:SetAngles(MatTf:GetAngles())
                Copy:SetScale(MatTf:GetScale())
                Or = Copy
            else
                local Identity = Matrix()
                Identity:Identity()
                Or = Identity
            end
        elseif Field == "tex" then
            local Ok, Tex = pcall(function() return Mat:GetTexture("$basetexture") end)
            if not Ok or IsBadSilenceTexture(Tex) then return nil end
            Or = Tex
        end
        Saved.Orig[Field] = Or
        Saved.Dirty[Field] = true
    end

    return Saved
end

local function RegisterMod(Name, Field, UntilTime)
    local Key = Name .. "|" .. Field
    local Existing = ModMap[Key]
    if Existing ~= nil then
        Existing.Until = UntilTime
        return
    end
    local Entry = { Name = Name, Field = Field, Until = UntilTime }
    ModMap[Key] = Entry
    ActiveMods[#ActiveMods + 1] = Entry
end

local function ExpireMods(Now)
    for i = #ActiveMods, 1, -1 do
        local Mod = ActiveMods[i]
        if Now >= Mod.Until then
            RestoreField(Mod.Name, Mod.Field)
            ModMap[Mod.Name .. "|" .. Mod.Field] = nil
            table.remove(ActiveMods, i)
        end
    end
end

-- ----------------------------------------------------------------------
-- MATERIAL POOLS AND DISTORTION
-- ----------------------------------------------------------------------

local WorldPool = {}
local ModelPool = {}
local WorldPoolMap = ""
local NextWorldRefresh = 0
local NextModelRefresh = 0

local function WorldMatOK(Mat)
    if Mat == nil or Mat:IsError() then return false end
    local Name = string.lower(Mat:GetName() or "")
    if string.find(Name, "^tools/", 1, false)
            or string.find(Name, "sky", 1, true)
            or string.find(Name, "water", 1, true)
            or string.find(Name, "^effects/", 1, false)
    then
        return false
    end
    local Shader = Mat:GetShader()
    return Shader == "LightmappedGeneric" or Shader == "WorldVertexTransition"
end

local function IsEligibleEntity(Ent)
    if not IsValid(Ent) or Ent:IsPlayer() or Ent:IsWeapon() or Ent:GetNoDraw() then
        return false
    end
    if Ent.EntIndex ~= nil and Ent:EntIndex() <= 0 then
        return false
    end
    local Mdl = Ent:GetModel()
    if not Mdl or Mdl == "" then
        return false
    end
    local Class = Ent:GetClass()
    return Ent:IsNPC()
            or Ent:IsNextBot()
            or Ent:IsRagdoll()
            or (Class ~= nil and string.find(Class, "^prop_", 1, false) ~= nil)
end

local function AddUniqueMat(Pool, Seen, Mat)
    if Mat == nil or Mat:IsError() then return end
    local Name = Mat:GetName()
    if Name == nil or Name == "" or Seen[Name] then return end
    Seen[Name] = true
    Pool[#Pool + 1] = Mat
end

local function RefreshWorldPool(Now)
    if game == nil or game.GetMap == nil then return end
    local Map = game.GetMap() or ""
    if Map == WorldPoolMap and Now < NextWorldRefresh then return end
    WorldPoolMap = Map
    NextWorldRefresh = Now + 3.0
    WorldPool = {}

    local Seen = {}
    local World = game.GetWorld and game.GetWorld() or nil
    if World == nil or World.GetMaterials == nil then
        World = Entity(0)
    end
    if World ~= nil and World.GetMaterials ~= nil then
        local Mats = World:GetMaterials()
        if istable(Mats) then
            for i = 1, #Mats do
                local Mat = Material(Mats[i])
                if Mat ~= nil and not Mat:IsError() and WorldMatOK(Mat) then
                    AddUniqueMat(WorldPool, Seen, Mat)
                end
            end
        end
    end
end

local function RefreshModelPool(Now)
    if Now < NextModelRefresh then return end
    NextModelRefresh = Now + 0.8
    ModelPool = {}

    local Ply = LocalPlayer()
    if not IsValid(Ply) or ents == nil or ents.FindInSphere == nil then return end
    local Found = ents.FindInSphere(Ply:GetPos(), 2400)
    if not istable(Found) then return end

    local Seen = {}
    for i = 1, #Found do
        local Ent = Found[i]
        if IsEligibleEntity(Ent) then
            local Mats = Ent:GetMaterials()
            if istable(Mats) then
                for j = 1, #Mats do
                    local Mat = Material(Mats[j])
                    if Mat ~= nil and not Mat:IsError() then
                        local Shader = Mat:GetShader()
                        if Shader == "VertexLitGeneric" or Shader == "UnlitGeneric" then
                            AddUniqueMat(ModelPool, Seen, Mat)
                        end
                    end
                end
            end
        end
        if #ModelPool >= 160 then break end
    end
end

local function BuildCandidatePool()
    local Pool = {}
    local Seen = {}
    for i = 1, #WorldPool do
        AddUniqueMat(Pool, Seen, WorldPool[i])
    end
    for i = 1, #ModelPool do
        AddUniqueMat(Pool, Seen, ModelPool[i])
    end
    return Pool
end

local function Jitter(Seed)
    local V = math.sin(Seed * 12.9898) * 43758.5453
    return (V - math.floor(V)) - 0.5
end

local function ApplyColor(Mat, Now, Phase)
    if EnsureSaved(Mat, "color") == nil then return false end
    local LevelFactor = Clamp((S.Level or 1) / SilenceMaxLevel, 0, 1)
    local Strength = Clamp(S.FogAmount, 0, 1)
    local Step = math.floor(Now * (11.0 + LevelFactor * 16.0) + Phase * 0.41)
    local Flicker = math.sin(Now * 19.0 + Phase * 3.7) * (0.04 + 0.05 * LevelFactor)
            + Jitter(Step) * (0.05 + 0.10 * LevelFactor)
    local Tint = 1.0 - (0.46 + 0.42 * LevelFactor) * Strength
    Tint = Clamp(Tint + Flicker * Strength, 0.02, 1)
    local Ok = pcall(function()
        Mat:SetVector("$color2", Vector(Tint * 0.93, Tint * 0.93, Tint))
    end)
    return Ok
end

local function ApplyTf(Mat, Now, Phase)
    if EnsureSaved(Mat, "tf") == nil then return false end
    local LevelFactor = Clamp((S.Level or 1) / SilenceMaxLevel, 0, 1)
    local Strength = Clamp(S.FogAmount, 0, 1)
    local Step = math.floor(Now * (8.0 + LevelFactor * 14.0) + Phase * 0.31)
    local JitX = Jitter(Step * 1.13 + Phase)
    local JitY = Jitter(Step * 1.71 + Phase)
    local TwitchAmp = (0.035 + 0.06 * LevelFactor) * Strength
    local MatTf = Matrix()
    MatTf:SetTranslation(Vector(
            math.sin(Now * 13.0 + Phase * 2.1) * 0.07 * Strength + JitX * TwitchAmp * 2,
            math.cos(Now * 11.0 + Phase * 1.7) * 0.07 * Strength + JitY * TwitchAmp * 2,
            0
    ))
    MatTf:SetScale(Vector(
            1.0 + math.sin(Now * 7.0 + Phase) * 0.06 * Strength + JitX * TwitchAmp * 1.4,
            1.0 + math.cos(Now * 9.0 + Phase) * 0.06 * Strength + JitY * TwitchAmp * 1.4,
            1
    ))
    local Ok = pcall(function()
        Mat:SetMatrix("$basetexturetransform", MatTf)
    end)
    return Ok
end

local function ApplyCorruptTex(Mat, Now, Phase)
    if EnsureSaved(Mat, "tex") == nil then return false end
    local Index = math.floor(math.abs(math.sin(Now * 5.0 + Phase * 1.3)) * #DarkTexList) + 1
    if Index > #DarkTexList then Index = #DarkTexList end
    local Path = DarkTexList[Index]
    local TexObj = nil
    local TexMat = Material(Path)
    if TexMat ~= nil and not TexMat:IsError() then
        local Ok, T = pcall(function() return TexMat:GetTexture("$basetexture") end)
        if Ok then TexObj = T end
    end
    -- Не подставляем отсутствующую/error-текстуру: она остаётся на
    -- материале как розово-чёрная клетка.
    if IsBadSilenceTexture(TexObj) then return false end
    local Ok = pcall(function()
        Mat:SetTexture("$basetexture", TexObj)
    end)
    return Ok
end

local function AddCorruptEntry(Mat, Now)
    if Mat == nil or Mat:IsError() then return nil end
    local Name = Mat:GetName()
    if Name == nil or Name == "" or CorruptMap[Name] ~= nil then return nil end
    if EnsureSaved(Mat, "color") == nil then return nil end

    local Entry = {
        Mat     = Mat,
        Name    = Name,
        Phase   = math.random() * 97.0 + (S.Seed % 89),
        ColorOk = false,
        TfOk    = false
    }
    CorruptMap[Name] = Entry
    CorruptList[#CorruptList + 1] = Entry
    Entry.ColorOk = ApplyColor(Mat, Now, Entry.Phase)
    Entry.TfOk = ApplyTf(Mat, Now, Entry.Phase)
    return Entry
end

local function RemoveCorruptEntryAt(Index)
    local Entry = CorruptList[Index]
    if Entry == nil then return end
    RestoreField(Entry.Name, "color")
    RestoreField(Entry.Name, "tf")
    CorruptMap[Entry.Name] = nil
    table.remove(CorruptList, Index)
end

local function UpdateTargetCorruption(Now)
    local Candidates = BuildCandidatePool()
    local Level = Clamp(math.floor(tonumber(S.Level) or 1), 1, SilenceMaxLevel)
    local Fraction = math.min(0.99, 0.09 * Level)
    if Level >= SilenceMaxLevel then Fraction = 0.99 end
    local Desired = math.floor(#Candidates * Fraction + 0.5)
    if #Candidates > 0 and Fraction > 0 and Desired < 1 then Desired = 1 end

    while #CorruptList > Desired do
        RemoveCorruptEntryAt(#CorruptList)
    end

    if #CorruptList < Desired then
        local Available = {}
        for i = 1, #Candidates do
            local Mat = Candidates[i]
            local Name = Mat:GetName()
            if Name ~= nil and Name ~= "" and CorruptMap[Name] == nil then
                Available[#Available + 1] = Mat
            end
        end
        local Need = Desired - #CorruptList
        if Need > #Available then Need = #Available end
        for i = 1, Need do
            local Pick = math.random(i, #Available)
            local Mat = Available[Pick]
            Available[Pick] = Available[i]
            Available[i] = Mat
            AddCorruptEntry(Mat, Now)
        end
    end
end

local function UpdateMaterialGlitch(Now)
    ExpireMods(Now)

    if S.TargetAmount <= 0.01 and S.FogAmount <= 0.02 then
        if #ActiveMods > 0 or #CorruptList > 0 or next(SavedMats) ~= nil then
            RestoreAllMaterials()
        end
        return
    end

    if Now >= (NextCorruptRefresh or 0) then
        NextCorruptRefresh = Now + 0.35
        RefreshWorldPool(Now)
        RefreshModelPool(Now)
        UpdateTargetCorruption(Now)
    end

    local Count = #CorruptList
    if Count == 0 then return end

    local Level = Clamp(math.floor(tonumber(S.Level) or 1), 1, SilenceMaxLevel)
    local LevelFactor = Clamp(Level / SilenceMaxLevel, 0, 1)

    local ColorBudget = math.max(42, math.ceil(Count * (0.14 + 0.10 * LevelFactor)))
    if ColorBudget > 220 then ColorBudget = 220 end
    if ColorBudget > Count then ColorBudget = Count end
    for i = 1, ColorBudget do
        ColorCursor = (ColorCursor % Count) + 1
        local Entry = CorruptList[ColorCursor]
        if Entry ~= nil then
            ApplyColor(Entry.Mat, Now, Entry.Phase)
        end
    end

    local TfBudget = math.max(26, math.ceil(Count * (0.10 + 0.12 * LevelFactor)))
    if TfBudget > 160 then TfBudget = 160 end
    if TfBudget > Count then TfBudget = Count end
    for i = 1, TfBudget do
        TfCursor = (TfCursor % Count) + 1
        local Entry = CorruptList[TfCursor]
        if Entry ~= nil then
            ApplyTf(Entry.Mat, Now, Entry.Phase)
        end
    end

    local TexBudget = 2 + math.floor(LevelFactor * 10)
    if TexBudget > Count then TexBudget = Count end
    local TexChance = 0.12 + 0.48 * LevelFactor
    for i = 1, TexBudget do
        TexCursor = (TexCursor % Count) + 1
        local Entry = CorruptList[TexCursor]
        if Entry ~= nil and math.random() < TexChance then
            if ApplyCorruptTex(Entry.Mat, Now, Entry.Phase) then
                RegisterMod(Entry.Name, "tex", Now + 0.08 + math.random() * 0.42)
            end
        end
    end
end

-- ----------------------------------------------------------------------
-- STATE
-- ----------------------------------------------------------------------

local function SetHorror(Active, Level)
    if GMM == nil or GMM.Horror == nil then return end
    if type(GMM.Horror.SetSilence) ~= "function" then return end
    GMM.Horror.SetSilence(Active, Level)
end

local function StopSilenceSounds()
    local Ply = LocalPlayer()
    if IsValid(Ply) then
        local Sounds = S.ActiveSounds or {}
        for Path, _ in pairs(Sounds) do
            pcall(function() Ply:StopSound(Path) end)
        end
    end
    S.ActiveSounds = {}
    S.NextAmbient = 0
    S.NextStinger = 0
end

local function UpdateSilenceAudio(Now)
    if not S.Active then
        if S.FogAmount <= 0.015 and next(S.ActiveSounds or {}) ~= nil then
            StopSilenceSounds()
        end
        return
    end

    local Level = Clamp(math.floor(tonumber(S.Level) or 1), 1, SilenceMaxLevel)
    local LevelFactor = Clamp(Level / SilenceMaxLevel, 0, 1)
    local FogScale = Clamp((S.FogAmount or 0) + 0.30, 0.30, 1)

    if Now >= (S.NextAmbient or 0) then
        local Pool = AmbientDronePool
        if Level >= 5 and math.random() < 0.45 then
            Pool = AmbientCreepPool
        end
        if #Pool > 0 then
            local Snd = Pool[math.random(#Pool)]
            local Pitch = math.max(45, math.floor(90 - LevelFactor * 34 + math.random(-5, 5)))
            local Volume = Clamp((0.24 + 0.34 * LevelFactor) * FogScale, 0.08, 0.82)
            local Ply = LocalPlayer()
            if IsValid(Ply) then
                Ply:EmitSound(Snd, 76, Pitch, Volume, CHAN_AUTO)
                S.ActiveSounds = S.ActiveSounds or {}
                S.ActiveSounds[Snd] = true
            end
        end
        local Delay = 5.4 - LevelFactor * 4.1
        if Delay < 1.15 then Delay = 1.15 end
        S.NextAmbient = Now + Delay * (0.72 + math.random() * 0.56)
    end

    if Level >= 7 and Now >= (S.NextStinger or 0) then
        if #AmbientStingerPool > 0 then
            local Snd = AmbientStingerPool[math.random(#AmbientStingerPool)]
            local Pitch = math.max(55, math.floor(98 - LevelFactor * 14 + math.random(-4, 4)))
            local Volume = Clamp((0.16 + 0.20 * LevelFactor) * FogScale, 0.06, 0.50)
            local Ply = LocalPlayer()
            if IsValid(Ply) then
                Ply:EmitSound(Snd, 72, Pitch, Volume, CHAN_AUTO)
                S.ActiveSounds = S.ActiveSounds or {}
                S.ActiveSounds[Snd] = true
            end
        end
        local Delay = 13.0 - LevelFactor * 7.5
        if Delay < 4.0 then Delay = 4.0 end
        S.NextStinger = Now + Delay * (0.75 + math.random() * 0.50)
    end
end

local function ResetSilenceVisual()
    StopSilenceSounds()
    RestoreAllMaterials()
    S.Active = false
    S.Level = 0
    S.TargetAmount = 0
    S.FogAmount = 0
    S.StartTime = 0
    S.TargetDistance = FogDistances[1]
    S.FogDistance = FogDistances[1]
    S.LastUpdate = 0
    S.NextAmbient = 0
    S.NextStinger = 0
    S.NextCorruptRefresh = 0
    SetHorror(false, 0)
end

local function BeginFadeOut()
    if not S.Active then
        S.TargetAmount = 0
        return
    end
    S.Active = false
    S.TargetAmount = 0
    SetHorror(false, 0)
end

local function UpdateState(Now)
    local Dt = Now - (S.LastUpdate or Now)
    if Dt < 0 then Dt = 0 end
    if Dt > 0.25 then Dt = 0.25 end
    S.LastUpdate = Now

    local Target = S.TargetAmount or 0
    if S.FogAmount < Target then
        S.FogAmount = math.min(Target, S.FogAmount + FadeInSpeed * Dt)
    elseif S.FogAmount > Target then
        S.FogAmount = math.max(Target, S.FogAmount - FadeOutSpeed * Dt)
    end

    local Level = Clamp(math.floor(tonumber(S.Level) or 1), 1, SilenceMaxLevel)
    S.TargetDistance = FogDistances[Level]
    local Alpha = 1 - math.exp(-Dt * 1.35)
    S.FogDistance = S.FogDistance + (S.TargetDistance - S.FogDistance) * Alpha

    if (not S.Active) and S.TargetAmount <= 0 and S.FogAmount <= 0.001 and S.Level > 0 then
        ResetSilenceVisual()
    end
end

local function ActivateSilence(Level)
    local Now = RealTime()
    local WasActive = S.Active == true
    Level = Clamp(math.floor(tonumber(Level) or 1), 1, SilenceMaxLevel)

    if (not WasActive) and S.FogAmount <= 0.001 then
        S.FogDistance = BaseFogDistance
    end

    S.Active = true
    S.Level = Level
    S.StartTime = Now
    S.TargetAmount = 1
    S.Seed = math.random(1, 2147483647)
    S.LastUpdate = Now
    S.NextCorruptRefresh = 0

    SetHorror(true, Level)

    if not WasActive then
        RunConsoleCommand("stopsound")
        S.NextAmbient = Now + 0.35
        S.NextStinger = Now + 7.0
    end
end

-- ----------------------------------------------------------------------
-- NETWORK
-- ----------------------------------------------------------------------

net.Receive(NetSilence, function()
    local Enabled  = net.ReadBool()
    local Level    = net.ReadUInt(8)
    net.ReadFloat() -- legacy duration field, kept in the protocol and ignored

    if Enabled then
        ActivateSilence(Level)
    else
        BeginFadeOut()
    end
end)

-- ----------------------------------------------------------------------
-- RENDER
-- ----------------------------------------------------------------------

local function SmoothFogK(Amount)
    Amount = Clamp(Amount, 0, 1)
    return Amount * Amount * (3 - 2 * Amount)
end

-- Same fog scheme as map_f5099cd: linear fog with FogMaxDensity 1,
-- start/end lerped from the clear state to the closed state.
local function ApplyFog(Scale)
    local Amount = Clamp(S.FogAmount, 0, 1)
    if Amount <= 0.001 then return end

    local K = SmoothFogK(Amount)
    local Multiplier = tonumber(Scale) or 1
    local Now = RealTime()
    local Breath = 1 + FogBreath * math.sin(Now * 0.85) * Amount
    local CloseEnd = S.FogDistance * Breath
    local EndDist = BaseFogDistance + (CloseEnd - BaseFogDistance) * K
    if EndDist < 64 then EndDist = 64 end
    local StartDist = FarFogStart * (1 - K)

    render.FogMode(MATERIAL_FOG_LINEAR)
    render.FogStart(StartDist * Multiplier)
    render.FogEnd(EndDist * Multiplier)
    render.FogMaxDensity(1)
    render.FogColor(0, 0, 0)
    return true
end

hook.Add("SetupWorldFog", "gmm_anomaly_silence_worldfog", function()
    return ApplyFog(1)
end)

hook.Add("SetupSkyboxFog", "gmm_anomaly_silence_skyfog", function(Scale)
    return ApplyFog(Scale)
end)

hook.Add("PreRender", "gmm_anomaly_silence_prerender", function()
    UpdateState(RealTime())
end)

hook.Add("Think", "gmm_anomaly_silence_think", function()
    local Now = RealTime()
    UpdateState(Now)
    UpdateSilenceAudio(Now)
    if S.Active or S.FogAmount > 0.001 or #ActiveMods > 0 or #CorruptList > 0 then
        UpdateMaterialGlitch(Now)
    elseif next(SavedMats) ~= nil then
        RestoreAllMaterials()
    end
end)

hook.Add("RenderScreenspaceEffects", "gmm_anomaly_silence_screenfx", function()
    local Now = RealTime()
    UpdateState(Now)

    local Amount = S.FogAmount
    if Amount <= 0.001 then return end

    local LevelFactor = Clamp((S.Level or 1) / SilenceMaxLevel, 0, 1)
    local Pulse = 0.5 + 0.5 * math.sin(Now * 2.1 + (S.Seed % 31))
    local Saturation = 1.0 - (0.82 + 0.12 * Pulse) * Amount
    if Saturation < 0.02 then Saturation = 0.02 end

    DrawColorModify({
        ["$pp_colour_addr"]       = 0.0,
        ["$pp_colour_addg"]       = 0.0,
        ["$pp_colour_addb"]       = 0.0,
        ["$pp_colour_brightness"] = -(0.04 + 0.10 * LevelFactor) * Amount,
        ["$pp_colour_contrast"]   = 1.0 + 0.15 * Amount,
        ["$pp_colour_colour"]     = Saturation,
        ["$pp_colour_mulr"]       = 1.0,
        ["$pp_colour_mulg"]       = 1.0,
        ["$pp_colour_mulb"]       = 1.0
    })
end)

-- ----------------------------------------------------------------------
-- HUD
-- ----------------------------------------------------------------------

local function MeasureGlyph(Char)
    if surface.GetTextSize ~= nil then
        return surface.GetTextSize(Char)
    end
    return 30
end

local function DrawGlitchTitle(CenterX, CenterY, Alpha, Now)
    local Scaled = Clamp(S.FogAmount * 1.4, 0, 1)
    local JitterAmp = (1.4 + (S.Level or 1) * 0.5) * Scaled
    local Seed = S.Seed or 1
    local Font = "gmm_Anomaly_Silence_Title"
    if surface.SetFont ~= nil then
        surface.SetFont(Font)
    end

    local CharWidths = {}
    local TotalWidth = 0
    for i = 1, #TitleChars do
        local W = MeasureGlyph(TitleChars[i])
        CharWidths[i] = W
        TotalWidth = TotalWidth + W
    end

    local TextH = 110
    if surface.GetTextSize ~= nil then
        local _, H = surface.GetTextSize(TitleText)
        if H ~= nil and H > 0 then TextH = H end
    end

    local StartX = CenterX - TotalWidth * 0.5
    local X = StartX
    local Flicker = 1
    if math.sin((Now + Seed) * 17.0) > 0.94 then Flicker = 0.5 end
    if math.sin((Now + Seed) * 5.3) > 0.97 then Flicker = 0.28 end
    local BaseAlpha = math.floor(255 * Alpha * Flicker)
    if BaseAlpha < 0 then BaseAlpha = 0 elseif BaseAlpha > 255 then BaseAlpha = 255 end

    -- Blood drips hanging from the letters.
    if surface.SetDrawColor ~= nil and surface.DrawRect ~= nil then
        local BottomY = CenterY + TextH * 0.38
        for i = 1, #TitleChars do
            local W = CharWidths[i]
            local DripSeed = i * 7.13 + Seed * 0.37
            local DripCount = 1 + (i % 2)
            for j = 1, DripCount do
                local DX = X + W * (0.25 + 0.5 * Jitter(DripSeed + j * 3.7) + 0.5)
                local DripLen = 12 + math.abs(math.sin(DripSeed * 1.9 + j)) * (20 + 26 * Scaled)
                DripLen = DripLen * (0.8 + 0.2 * math.sin(Now * 1.7 + DripSeed))
                local DW = 2 + math.floor(math.abs(math.sin(DripSeed + j * 5.1)) * 4)
                surface.SetDrawColor(92, 4, 12, math.floor(BaseAlpha * 0.72))
                surface.DrawRect(math.floor(DX), math.floor(BottomY), DW, math.floor(DripLen))
                surface.SetDrawColor(35, 0, 4, math.floor(BaseAlpha * 0.85))
                surface.DrawRect(math.floor(DX), math.floor(BottomY), math.floor(DW * 0.45), math.floor(DripLen * 0.7))
            end
        end
    end

    local RedFlash = math.sin((Now + Seed) * 2.9) > 0.9
    local MainColor = RedFlash and Color(184, 14, 26, BaseAlpha) or Color(232, 226, 222, BaseAlpha)
    local Ghost = 5 + math.floor(Scaled * 3)

    for i = 1, #TitleChars do
        local W = CharWidths[i]
        local Glyph = TitleChars[i]
        local OffsetX = math.sin(Now * 27.0 + i * 3.1 + Seed) * JitterAmp
        local OffsetY = math.cos(Now * 21.0 + i * 5.7 + Seed) * JitterAmp * 0.6
        local Twitch = Jitter(math.floor(Now * (10.0 + (S.Level or 1) * 1.6)) + i * 2.3 + Seed) * 3.2 * Scaled
        local CX = X + W * 0.5 + OffsetX + Twitch
        local CY = CenterY + OffsetY

        draw.SimpleText(Glyph, Font, CX + Ghost, CY + Ghost * 0.6, Color(0, 0, 0, math.floor(BaseAlpha * 0.72)), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText(Glyph, Font, CX - Ghost * 0.8, CY + 2, Color(128, 8, 18, math.floor(BaseAlpha * 0.52)), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText(Glyph, Font, CX, CY, MainColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        X = X + W
    end

    if surface.SetDrawColor ~= nil and surface.DrawRect ~= nil then
        local SliceCount = 3 + math.floor((S.Level or 1) * 0.8)
        local HalfH = TextH * 0.52
        for i = 1, SliceCount do
            local BarY = CenterY - HalfH + ((math.floor(Now * 9) * 17 + i * 23) % math.max(1, math.floor(HalfH * 2)))
            surface.SetDrawColor(0, 0, 0, math.floor(150 * Alpha))
            surface.DrawRect(CenterX - TotalWidth * 0.62, BarY, TotalWidth * 1.24, 2 + (i % 3))
            if i % 3 == 0 then
                surface.SetDrawColor(140, 8, 20, math.floor(110 * Alpha))
                surface.DrawRect(CenterX - TotalWidth * 0.55, BarY + 3, TotalWidth * 1.1, 1 + (i % 2))
            end
        end
    end

    if math.sin((Now + Seed) * 7.0) > 0.82 then
        local EchoShift = (10 + math.floor(Scaled * 10)) * (math.sin((Now + Seed) * 3.1) > 0 and 1 or -1)
        draw.SimpleText(TitleText, Font, CenterX + EchoShift, CenterY + 4, Color(155, 12, 24, math.floor(BaseAlpha * 0.34)), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText(TitleText, Font, CenterX - EchoShift * 0.6, CenterY - 3, Color(0, 0, 0, math.floor(BaseAlpha * 0.44)), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    local Subtitle = "ВСЕ АНОМАЛИИ ОТКЛЮЧЕНЫ  //  СЛОЙ " .. tostring(S.Level or 1) .. " / 10"
    local SubJitterX = math.sin(Now * 31.0 + Seed) * 2.5 * Scaled
    local SubY = CenterY + TextH * 0.5 + 34
    draw.SimpleText(Subtitle, "gmm_Anomaly_Silence_Sub", CenterX + SubJitterX, SubY, Color(170, 170, 182, math.floor(215 * Alpha)), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

hook.Add("HUDPaint", "gmm_anomaly_silence_hud", function()
    local Now = RealTime()
    UpdateState(Now)

    local Amount = S.FogAmount
    if Amount <= 0.01 then return end

    local W = ScrW()
    local H = ScrH()
    local LevelFactor = Clamp((S.Level or 1) / SilenceMaxLevel, 0, 1)

    surface.SetDrawColor(0, 0, 0, math.floor((18 + 42 * LevelFactor) * Amount))
    surface.DrawRect(0, 0, W, H)

    local TitleAlpha = Clamp(Amount * 1.2, 0, 1)
    DrawGlitchTitle(W * 0.5, H * 0.38, TitleAlpha, Now)
end)

-- ----------------------------------------------------------------------
-- АУДИТ И ОТЛАДКА SILENCE
-- ----------------------------------------------------------------------

-- ----------------------------------------------------------------------
-- CLEANUP
-- ----------------------------------------------------------------------

hook.Add("PostCleanupMap", "gmm_anomaly_silence_cleanup", function()
    ResetSilenceVisual()
end)

hook.Add("ShutDown", "gmm_anomaly_silence_shutdown", function()
    ResetSilenceVisual()
end)

-- [L-KERNEL] END OF PATCH. SIMULATION CONTINUES.
