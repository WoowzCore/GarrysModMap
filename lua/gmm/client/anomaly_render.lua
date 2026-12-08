local NetRenderGlitch = "gmm_Anomaly_RenderGlitch"

GMM_C = GMM_C or {}
GMM_C.RenderGlitch = GMM_C.RenderGlitch or {}

local G = GMM_C.RenderGlitch

local MaterialKeepDuration = 45

G.Active         = false
G.StartTime      = 0
G.EndTime        = 0
G.Strength       = 1
G.BaseSeed       = 1
G.RngState       = 1
G.Origin         = Vector(0, 0, 0)
G.SavedMats      = G.SavedMats or {}
G.MatModLists    = G.MatModLists or {
    tex   = {},
    color = {},
    tf    = {},
    flags = {}
}
G.MatModMap      = G.MatModMap or {
    tex   = {},
    color = {},
    tf    = {},
    flags = {}
}
G.GlitchModels   = G.GlitchModels or {}
G.DropKind       = nil
G.LightMode      = 0
G.LitActive      = false
G.ViewOffset     = Vector(0, 0, 0)
G.ViewAngle      = Angle(0, 0, 0)
G.FovMod         = 0
G.ScreenTint     = nil
G.ScreenEffect   = nil
G.FogGlitch      = false
G.FogColor       = Vector(0, 0, 0)
G.FogDistance    = 2500
G.BlurStrength   = 0
G.ViewModelBreak = 0

-- ----------------------------------------------------------------------
-- Детерминированный ГСЧ
-- ----------------------------------------------------------------------

local function ResetRng(Seed)
    local Base = math.floor(tonumber(Seed) or 1)
    if Base <= 0 then Base = 1 end
    G.RngState = Base % 2147483647
    if G.RngState == 0 then G.RngState = 123456789 end
end

local function SetStepRng(StepIndex, Salt)
    local Combined = (G.BaseSeed + (StepIndex * 104729) + (Salt * 7919)) % 2147483647
    if Combined <= 0 then Combined = 123456789 end
    G.RngState = Combined
end

local function NextRand()
    G.RngState = (G.RngState * 16807) % 2147483647
    return (G.RngState - 1) / 2147483646
end

local function RandRange(MinVal, MaxVal)
    return MinVal + (MaxVal - MinVal) * NextRand()
end

local function RandInt(MinVal, MaxVal)
    if MaxVal <= MinVal then return MinVal end
    return math.floor(MinVal + NextRand() * (MaxVal - MinVal + 1))
end

local function RandVector()
    return Vector(RandRange(-1, 1), RandRange(-1, 1), RandRange(-1, 1))
end

-- ----------------------------------------------------------------------
-- RT текстуры процедурного глитча
-- ----------------------------------------------------------------------

local RtSize     = 128
local RtCount    = 6
local RTs        = {}
local CModels    = {}
local RtPainted  = false
local RtForceAll = false
local LastRtTick = -1

for i = 1, RtCount do
    RTs[i] = GetRenderTarget("gmm_glitch_rt_" .. i, RtSize, RtSize)
    CModels[i] = CreateMaterial("gmm_glitch_mat_" .. i, "VertexLitGeneric", {
        ["$basetexture"] = RTs[i]:GetName(),
        ["$model"]       = 1
    })
end

local function SetRandomDrawColor()
    surface.SetDrawColor(RandInt(0, 255), RandInt(0, 255), RandInt(0, 255), 255)
end

local function PaintGlitchRT(Index)
    local RT = RTs[Index]
    if RT == nil then return end

    render.PushRenderTarget(RT)
    cam.Start2D()
    render.Clear(0, 0, 0, 255, true)
    draw.NoTexture()

    local Pattern = RandInt(1, 5)

    if Pattern == 1 then
        for i = 1, 70 do
            SetRandomDrawColor()
            local Size = RandInt(1, 6) * 8
            surface.DrawRect(RandInt(-8, RtSize), RandInt(-8, RtSize), Size, Size)
        end
    elseif Pattern == 2 then
        local Y = 0
        while Y < RtSize do
            local H = RandInt(1, 14)
            SetRandomDrawColor()
            surface.DrawRect(RandInt(-40, 0), Y, RtSize + 40, H)
            Y = Y + H
        end
    elseif Pattern == 3 then
        local Cell = RtSize / 8
        for X = 0, 7 do
            for Y = 0, 7 do
                if (X + Y) % 2 == 0 then
                    surface.SetDrawColor(255, 0, 60, 255)
                else
                    surface.SetDrawColor(0, 230, 255, 255)
                end
                surface.DrawRect(X * Cell, Y * Cell, Cell, Cell)
            end
        end
    elseif Pattern == 4 then
        local X = 0
        while X < RtSize do
            local W = RandInt(1, 10)
            SetRandomDrawColor()
            surface.DrawRect(X, RandInt(-30, 0), W, RtSize + 30)
            X = X + W
        end
    else
        -- Цифровой код / шумная сетка
        surface.SetDrawColor(0, 0, 0, 255)
        surface.DrawRect(0, 0, RtSize, RtSize)
        for i = 1, 40 do
            surface.SetDrawColor(255, 255, 255, RandInt(80, 255))
            surface.DrawRect(RandInt(0, RtSize - 4), RandInt(0, RtSize - 2), RandInt(2, 8), 1)
        end
    end

    cam.End2D()
    render.PopRenderTarget()
end

-- ----------------------------------------------------------------------
-- Поверхности мира (Браши BSP) и Пропы
-- ----------------------------------------------------------------------

local CachedSurfs   = {}
local CachedSurfMap = nil
local SurfRetryTime = 0

-- ВАЖНО: Никакого IsValid(World), так как движок Source вернет false!
local function GetWorldSurfaces()
    local CurrentMap = game.GetMap()
    local Now        = CurTime()

    if CachedSurfMap ~= CurrentMap or (#CachedSurfs == 0 and Now > SurfRetryTime) then
        SurfRetryTime = Now + 3
        local World = Entity(0)
        if not World or not World.GetBrushSurfaces then
            World = game.GetWorld()
        end

        if World and World.GetBrushSurfaces then
            local Ok, Res = pcall(function() return World:GetBrushSurfaces() end)
            CachedSurfs = (Ok and Res) or {}
            if #CachedSurfs > 0 then
                CachedSurfMap = CurrentMap
            end
        end
    end

    return CachedSurfs
end

local function PickSurface(MaxDist, Tries)
    local List  = GetWorldSurfaces()
    local Count = #List
    if Count == 0 then return nil end

    local Origin   = G.Origin
    local MaxDist2 = MaxDist and (MaxDist * MaxDist) or nil
    local MaxTries = Tries or 25

    for i = 1, MaxTries do
        local Surf = List[RandInt(1, Count)]
        if Surf ~= nil and not (Surf:IsSky() or Surf:IsWater() or Surf:IsNoDraw()) then
            if not MaxDist2 then return Surf end
            local Verts = Surf:GetVertices()
            if Verts and Verts[1] and Verts[1]:DistToSqr(Origin) < MaxDist2 then
                return Surf, Verts
            end
        end
    end

    for i = 1, 15 do
        local Surf = List[RandInt(1, Count)]
        if Surf ~= nil and not (Surf:IsSky() or Surf:IsWater() or Surf:IsNoDraw()) then
            return Surf
        end
    end

    return nil
end

local function WorldMatOK(Mat)
    local Name = string.lower(Mat:GetName())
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

local NearbyPool     = {}
local NearbyPoolTime = 0

local function IsEligibleEntity(Ent)
    if not IsValid(Ent) or Ent:IsPlayer() or Ent:IsWeapon() or Ent:GetNoDraw() then
        return false
    end
    if Ent:EntIndex() <= 0 then
        return false
    end
    local Mdl = Ent:GetModel()
    if not Mdl or Mdl == "" then
        return false
    end
    return Ent:IsNPC()
            or Ent:IsNextBot()
            or Ent:IsRagdoll()
            or string.find(Ent:GetClass(), "^prop_", 1, false) ~= nil
end

local function SortByEntIndex(A, B)
    return A:EntIndex() < B:EntIndex()
end

local function GetNearbyEntities(ForceRefresh)
    local Now = CurTime()
    if ForceRefresh or Now > NearbyPoolTime then
        NearbyPoolTime = Now + 0.5
        NearbyPool     = {}
        local Found = ents.FindInSphere(G.Origin, 2500)
        for i = 1, #Found do
            local Ent = Found[i]
            if IsEligibleEntity(Ent) then
                NearbyPool[#NearbyPool + 1] = Ent
            end
        end
        table.sort(NearbyPool, SortByEntIndex)
    end

    return NearbyPool
end

local function GetNearbyRandomEntity()
    local Pool = GetNearbyEntities(false)
    if #Pool == 0 then return nil end
    local Ent = Pool[RandInt(1, #Pool)]
    if IsValid(Ent) then return Ent end
    return nil
end

-- ----------------------------------------------------------------------
-- Реестр материалов и сохранение оригинальных состояний
-- ----------------------------------------------------------------------

local function MatApply(Mat, Field, Value)
    if Field == "tex" then
        if type(Value) == "string" then
            local TexMat = Material(Value)
            local TexObj = TexMat and TexMat:GetTexture("$basetexture")
            if TexObj then
                Mat:SetTexture("$basetexture", TexObj)
            else
                Mat:SetTexture("$basetexture", Value)
            end
        else
            Mat:SetTexture("$basetexture", Value)
        end
    elseif Field == "color" then
        Mat:SetVector("$color2", Value)
    elseif Field == "tf" then
        Mat:SetMatrix("$basetexturetransform", Value)
    elseif Field == "flags" then
        Mat:SetInt("$flags", Value)
        Mat:Recompute()
    end
end

local function MatSetRaw(Mat, Field, Value)
    if Mat == nil or Mat:IsError() then return false end
    local Name  = Mat:GetName()
    local Saved = G.SavedMats[Name]

    if not Saved then
        Saved = {
            Mat   = Mat,
            Orig  = {},
            Dirty = {}
        }
        G.SavedMats[Name] = Saved
    end

    if not Saved.Dirty[Field] then
        local OrigVal = nil
        if Field == "tex" then
            OrigVal = Mat:GetTexture("$basetexture")
            if not OrigVal then return false end
        elseif Field == "color" then
            OrigVal = Mat:GetVector("$color2") or Vector(1, 1, 1)
        elseif Field == "tf" then
            local MatTf = Mat:GetMatrix("$basetexturetransform")
            if MatTf then
                local CopyM = Matrix()
                CopyM:SetTranslation(MatTf:GetTranslation())
                CopyM:SetAngles(MatTf:GetAngles())
                CopyM:SetScale(MatTf:GetScale())
                OrigVal = CopyM
            else
                local Identity = Matrix()
                Identity:Identity()
                OrigVal = Identity
            end
        elseif Field == "flags" then
            OrigVal = Mat:GetInt("$flags")
            if not OrigVal then return false end
        end
        Saved.Orig[Field]  = OrigVal
        Saved.Dirty[Field] = true
    end

    MatApply(Mat, Field, Value)
    return true
end

local function MatSet(Mat, Field, Value)
    local Ok, Res = pcall(MatSetRaw, Mat, Field, Value)
    return Ok and Res or false
end

local function MatRestore(Name, Field)
    local Saved = G.SavedMats[Name]
    if not Saved or not Saved.Dirty[Field] then return end
    pcall(MatApply, Saved.Mat, Field, Saved.Orig[Field])
    Saved.Dirty[Field] = nil
end

local function RegisterMatMod(Field, Name, Data)
    local List = G.MatModLists[Field]
    local Map  = G.MatModMap[Field]
    local Old  = Map[Name]

    if Old then
        for i = 1, #List do
            if List[i].Name == Name then
                List[i] = Data
                break
            end
        end
    else
        List[#List + 1] = Data
    end

    Map[Name] = Data
end

local function RemoveMatModAt(Field, Index)
    local List = G.MatModLists[Field]
    local Data = List[Index]
    if Data then
        G.MatModMap[Field][Data.Name] = nil
    end
    table.remove(List, Index)
end

local function RestoreAllMaterials()
    local Fields = { "tex", "color", "tf", "flags" }
    for f = 1, #Fields do
        local Field = Fields[f]
        local List  = G.MatModLists[Field]
        for i = #List, 1, -1 do
            MatRestore(List[i].Name, Field)
            List[i] = nil
        end
        G.MatModMap[Field] = {}
    end

    local IdentityMatrix = Matrix()
    IdentityMatrix:Identity()

    for Name, Saved in pairs(G.SavedMats) do
        for Field in pairs(Saved.Dirty) do
            if Field == "tf" then
                pcall(MatApply, Saved.Mat, "tf", IdentityMatrix)
            else
                MatRestore(Name, Field)
            end
        end
        G.SavedMats[Name] = nil
    end
end

-- ----------------------------------------------------------------------
-- Создание сбоев материалов мира и пропов
-- ----------------------------------------------------------------------

local DevTexList = { "dev/graygrid", "dev/dev_measuregeneric01", "dev/dev_measurewall01a", "models/wireframe" }
local UvKinds    = { "swim", "scroll", "stretch" }
local WorldFlags = { 268435456, 32768, 128, 8192 } -- WIREFRAME, IGNOREZ, ADDITIVE, NOCULL

local function PickWorldMat()
    local Surf = PickSurface(3500, 40)
    if Surf then
        local Mat = Surf:GetMaterial()
        if Mat and not Mat:IsError() and WorldMatOK(Mat) then
            return Mat
        end
    end

    -- Фолбэк на прямое чтение материалов мира
    local World = Entity(0)
    if not World or not World.GetMaterials then World = game.GetWorld() end
    if World and World.GetMaterials then
        local Mats = World:GetMaterials()
        if #Mats > 0 then
            local MatPath = Mats[RandInt(1, #Mats)]
            local Mat = Material(MatPath)
            if Mat and not Mat:IsError() and WorldMatOK(Mat) then
                return Mat
            end
        end
    end

    return nil
end

local function PickModelMat()
    local Ent = GetNearbyRandomEntity()
    if not Ent then return nil end
    local List = Ent:GetMaterials()
    if not List or #List == 0 then return nil end
    local Mat = Material(List[RandInt(1, #List)])
    if not Mat or Mat:IsError() then return nil end
    local Shader = Mat:GetShader()
    if Shader == "VertexLitGeneric" or Shader == "UnlitGeneric" then
        return Mat
    end
    return nil
end

local function PickCorruptTex()
    local Roll = NextRand()
    if Roll < 0.40 then
        local Mat = PickWorldMat()
        if Mat then
            local Tex = Mat:GetTexture("$basetexture")
            if Tex then return Tex end
        end
    elseif Roll < 0.70 then
        return RTs[RandInt(1, RtCount)]
    elseif Roll < 0.85 then
        return DevTexList[RandInt(1, #DevTexList)]
    end
    return "error"
end

local function MakeRandomTint()
    local Roll = NextRand()
    if Roll < 0.25 then return Vector(0.05, 0.05, 0.05) end
    if Roll < 0.45 then return Vector(3.5, 0.2, 0.2) end
    local Col = HSVToColor(RandRange(0, 360), 1, 1)
    return Vector(Col.r / 255 * 2.5, Col.g / 255 * 2.5, Col.b / 255 * 2.5)
end

-- Анимация матрицы со скроллом (поддержка текстурного скролла на брашах мира)
local function ApplyUvTransform(Mat, Data, Strength, Now)
    local MatTf = Matrix()
    if Data.Kind == "swim" then
        local JitterX = math.sin(Now * 4 + Data.StartTime) * 0.1 * Strength
        local JitterY = math.cos(Now * 4 + Data.StartTime) * 0.1 * Strength
        MatTf:SetTranslation(Vector(JitterX, JitterY, 0))
    elseif Data.Kind == "scroll" then
        local Elapsed = Now - Data.StartTime
        local ScrollU = (Data.Vx * Elapsed) % 1.0
        local ScrollV = (Data.Vy * Elapsed) % 1.0
        MatTf:SetTranslation(Vector(ScrollU, ScrollV, 0))
    else
        local Jitter = 1 + RandRange(-0.2, 0.2) * Strength
        MatTf:SetScale(Vector(Data.Sx * Jitter, Data.Sy * Jitter, 1))
    end
    return MatSet(Mat, "tf", MatTf)
end

local function SpawnWorldTexGlitch(Now)
    local Mat = PickWorldMat()
    if not Mat then return end
    local Name = Mat:GetName()
    if MatSet(Mat, "tex", PickCorruptTex()) then
        RegisterMatMod("tex", Name, {
            Name      = Name,
            Mat       = Mat,
            UntilTime = Now + MaterialKeepDuration
        })
    end
end

local function SpawnModelTexGlitch(Now)
    local Mat = PickModelMat()
    if not Mat then return end
    local Name = Mat:GetName()
    if MatSet(Mat, "tex", PickCorruptTex()) then
        RegisterMatMod("tex", Name, {
            Name      = Name,
            Mat       = Mat,
            UntilTime = Now + MaterialKeepDuration
        })
    end
end

local function SpawnWorldUvGlitch(Now)
    local Mat = PickWorldMat()
    if not Mat then return end
    local Name = Mat:GetName()
    local Data = {
        Name      = Name,
        Mat       = Mat,
        Kind      = UvKinds[RandInt(1, #UvKinds)],
        StartTime = Now,
        Vx        = RandRange(-1.5, 1.5),
        Vy        = RandRange(-1.5, 1.5),
        Sx        = 2 ^ RandRange(-2, 2),
        Sy        = 2 ^ RandRange(-2, 2),
        UntilTime = Now + MaterialKeepDuration
    }
    if ApplyUvTransform(Mat, Data, G.Strength, Now) then
        RegisterMatMod("tf", Name, Data)
    end
end

local function SpawnWorldColorGlitch(Now)
    local Mat = PickWorldMat()
    if not Mat then return end
    local Name = Mat:GetName()
    if MatSet(Mat, "color", MakeRandomTint()) then
        RegisterMatMod("color", Name, {
            Name      = Name,
            Mat       = Mat,
            UntilTime = Now + MaterialKeepDuration
        })
    end
end

local function SpawnWorldFlagsGlitch(Now)
    local Mat = PickWorldMat()
    if not Mat then return end
    local Name = Mat:GetName()
    local Flag = WorldFlags[RandInt(1, #WorldFlags)]
    local Cur  = Mat:GetInt("$flags") or 0
    if MatSet(Mat, "flags", bit.bor(Cur, Flag)) then
        RegisterMatMod("flags", Name, {
            Name      = Name,
            Mat       = Mat,
            UntilTime = Now + RandRange(0.2, 0.9)
        })
    end
end

local function ApplyLongMaterials(Now)
    local TexCount   = RandInt(4, 7)
    local ModelCount = RandInt(2, 5)
    local UvCount    = RandInt(3, 6)
    local ColorCount = RandInt(3, 6)
    local FlagCount  = RandInt(1, 3)

    for i = 1, TexCount do SpawnWorldTexGlitch(Now) end
    for i = 1, ModelCount do SpawnModelTexGlitch(Now) end
    for i = 1, UvCount do SpawnWorldUvGlitch(Now) end
    for i = 1, ColorCount do SpawnWorldColorGlitch(Now) end
    for i = 1, FlagCount do SpawnWorldFlagsGlitch(Now) end
end

local LastMatTick = -1

local function UpdateLongMaterials(Now)
    local Elapsed = math.max(0, Now - G.StartTime)
    local MatTick = math.floor(Elapsed / 0.05)
    local DoStep  = MatTick ~= LastMatTick

    if DoStep then
        LastMatTick = MatTick
        SetStepRng(MatTick, 1)
    end

    -- 1. Текстуры ($basetexture)
    local TexList = G.MatModLists.tex
    for i = #TexList, 1, -1 do
        local Data = TexList[i]
        if Now >= Data.UntilTime then
            MatRestore(Data.Name, "tex")
            RemoveMatModAt("tex", i)
        elseif G.Active and DoStep and NextRand() < 0.20 then
            MatSet(Data.Mat, "tex", PickCorruptTex())
        end
    end

    -- 2. Цвета ($color2)
    local ColorList = G.MatModLists.color
    for i = #ColorList, 1, -1 do
        local Data = ColorList[i]
        if Now >= Data.UntilTime then
            MatRestore(Data.Name, "color")
            RemoveMatModAt("color", i)
        elseif G.Active and DoStep and NextRand() < 0.25 then
            MatSet(Data.Mat, "color", MakeRandomTint())
        end
    end

    -- 3. Анимация UV матриц (постоянное обновление при скролле)
    local TfList = G.MatModLists.tf
    for i = #TfList, 1, -1 do
        local Data = TfList[i]
        if Now >= Data.UntilTime then
            MatRestore(Data.Name, "tf")
            RemoveMatModAt("tf", i)
        else
            ApplyUvTransform(Data.Mat, Data, G.Strength, Now)
        end
    end

    -- 4. Флаги материалов ($flags)
    local FlagList = G.MatModLists.flags
    for i = #FlagList, 1, -1 do
        local Data = FlagList[i]
        if Now >= Data.UntilTime then
            MatRestore(Data.Name, "flags")
            RemoveMatModAt("flags", i)
        end
    end

    if G.Active and DoStep then
        if NextRand() < 0.25 then SpawnWorldTexGlitch(Now) end
        if NextRand() < 0.15 then SpawnModelTexGlitch(Now) end
        if NextRand() < 0.20 then SpawnWorldUvGlitch(Now) end
        if NextRand() < 0.20 then SpawnWorldColorGlitch(Now) end
        if NextRand() < 0.10 then SpawnWorldFlagsGlitch(Now) end
    end
end

-- ----------------------------------------------------------------------
-- Глюки моделей и хуков
-- ----------------------------------------------------------------------

local ModelOverrideMats = {
    "models/debug/debugwhite",
    "models/wireframe",
    "debug/env_cubemap_model",
    "models/shiny",
    "error"
}

local function RestoreSingleModel(Item)
    if Item == nil then return end
    local Ent = Item.Ent
    if not IsValid(Ent) then return end

    if Item.Hooked then
        Ent.RenderOverride = Item.OldOverride
    end

    Ent:DisableMatrix("RenderMultiply")
    Ent:SetRenderOrigin()
    Ent:SetRenderAngles()

    if Item.OldMat ~= nil then
        Ent:SetMaterial(Item.OldMat)
    end
end

local function RestoreGlitchModels()
    for i = #G.GlitchModels, 1, -1 do
        RestoreSingleModel(G.GlitchModels[i])
        G.GlitchModels[i] = nil
    end
end

local function ApplyModelGlitches()
    local Candidates = GetNearbyEntities(true)
    if #Candidates == 0 then return end

    local PickCount = math.min(#Candidates, RandInt(2, 5))

    for i = 1, PickCount do
        local Ent  = Candidates[RandInt(1, #Candidates)]
        local Kind = RandInt(1, 4)

        local Item = {
            Ent         = Ent,
            OldOverride = Ent.RenderOverride,
            OldMat      = Ent:GetMaterial(),
            Hooked      = false
        }

        if Kind == 1 then
            local OverrideMat = CModels[RandInt(1, RtCount)]
            Item.Hooked = true
            Ent.RenderOverride = function(Self, Flags)
                if OverrideMat ~= nil and not OverrideMat:IsError() then
                    render.ModelMaterialOverride(OverrideMat)
                end
                Self:DrawModel(Flags)
                render.ModelMaterialOverride()
            end
        elseif Kind == 2 then
            local Mat = Matrix()
            Mat:Scale(Vector(
                    math.max(0.1, 1 + RandRange(-0.6, 1.4) * G.Strength),
                    math.max(0.1, 1 + RandRange(-0.6, 1.4) * G.Strength),
                    math.max(0.1, 1 + RandRange(-0.6, 1.4) * G.Strength)
            ))
            Ent:EnableMatrix("RenderMultiply", Mat)
        elseif Kind == 3 then
            Ent:SetRenderOrigin(Ent:GetPos() + RandVector() * RandRange(4, 22) * G.Strength)
            Ent:SetRenderAngles(Ent:GetAngles() + Angle(RandRange(-30, 30), RandRange(-50, 50), RandRange(-30, 30)) * G.Strength)
        else
            Ent:SetMaterial(ModelOverrideMats[RandInt(1, #ModelOverrideMats)])
        end

        G.GlitchModels[#G.GlitchModels + 1] = Item
    end
end

local DropKinds     = { "sky", "opaque", "players", "translucent", "viewmodel", "effects" }
local ScreenEffects = { "invert", "chroma", "slices", "solarize" }

local function ApplyHookGlitches()
    G.DropKind       = nil
    G.LightMode      = 0
    G.ScreenTint     = nil
    G.ScreenEffect   = nil
    G.FogGlitch      = false
    G.BlurStrength   = 0
    G.FovMod         = 0
    G.ViewModelBreak = 0
    G.ViewOffset     = Vector(0, 0, 0)
    G.ViewAngle      = Angle(0, 0, 0)

    -- 1. Сброс слоев рендера
    if NextRand() < 0.65 then
        G.DropKind = DropKinds[RandInt(1, #DropKinds)]
    end

    -- 2. Освещение
    if NextRand() < 0.60 then
        G.LightMode = NextRand() < 0.50 and 1 or 2
    end

    -- 3. Экраны и пост-эффекты
    if NextRand() < 0.85 then
        G.ScreenEffect = ScreenEffects[RandInt(1, #ScreenEffects)]
        local Col = HSVToColor(RandRange(0, 360), 0.95, 1)
        G.ScreenTint = Color(Col.r, Col.g, Col.b, math.Clamp(math.floor(50 * G.Strength), 20, 140))
    end

    -- 4. Камера, тряска и FOV
    if NextRand() < 0.80 then
        G.ViewAngle = Angle(
                RandRange(-8, 8) * G.Strength,
                RandRange(-12, 12) * G.Strength,
                RandRange(-18, 18) * G.Strength
        )
        G.ViewOffset = RandVector() * RandRange(6, 26) * G.Strength
        if NextRand() < 0.40 then
            G.FovMod = RandRange(-20, 25) * G.Strength
        end
    end

    -- 5. Туман
    if NextRand() < 0.45 then
        G.FogGlitch   = true
        G.FogDistance = RandRange(150, 700)
        G.FogColor    = Vector(RandRange(0, 1), RandRange(0, 0.2), RandRange(0, 0.2))
    end

    -- 6. Размытие движения
    if NextRand() < 0.50 then
        G.BlurStrength = RandRange(0.05, 0.18) * G.Strength
    end

    -- 7. Поломка оружия/рук в руках
    if NextRand() < 0.60 then
        G.ViewModelBreak = RandInt(1, 3)
    end
end

function G.StopPulse()
    G.Active         = false
    G.EndTime        = 0
    G.DropKind       = nil
    G.LightMode      = 0
    G.ScreenTint     = nil
    G.ScreenEffect   = nil
    G.FogGlitch      = false
    G.BlurStrength   = 0
    G.FovMod         = 0
    G.ViewModelBreak = 0
    G.ViewOffset     = Vector(0, 0, 0)
    G.ViewAngle      = Angle(0, 0, 0)

    RestoreGlitchModels()

    local FlagList = G.MatModLists.flags
    for i = #FlagList, 1, -1 do
        MatRestore(FlagList[i].Name, "flags")
        RemoveMatModAt("flags", i)
    end

    if G.LitActive then
        render.SetLightingMode(0)
        G.LitActive = false
    end
end

function G.StopAll()
    G.StopPulse()
    RestoreAllMaterials()
end

-- ----------------------------------------------------------------------
-- Запуск и сетевой прием
-- ----------------------------------------------------------------------

local function TriggerOnce(StartTime, Duration, Strength, Seed, Origin)
    G.StopPulse()

    local ClampedDur = math.Clamp(Duration, 0.2, 60)

    G.Active    = true
    G.StartTime = StartTime
    G.EndTime   = StartTime + ClampedDur
    G.Strength  = math.Clamp(Strength, 0.2, 2.5)
    G.BaseSeed  = math.floor(tonumber(Seed) or 1)
    G.Origin    = Origin or Vector(0, 0, 0)

    LastMatTick = -1
    LastRtTick  = -1
    RtForceAll  = true

    ResetRng(G.BaseSeed)

    ApplyLongMaterials(StartTime)
    ApplyModelGlitches()
    ApplyHookGlitches()
end

net.Receive(NetRenderGlitch, function()
    local Enabled   = net.ReadBool()
    local StartTime = net.ReadFloat()
    local Duration  = net.ReadFloat()
    local Strength  = net.ReadFloat()
    local Seed      = net.ReadUInt(31)
    local Origin    = net.ReadVector()

    if not Enabled then
        G.StopAll()
        return
    end

    TriggerOnce(StartTime, Duration, Strength, Seed, Origin)
end)

-- ----------------------------------------------------------------------
-- ХУКИ РЕНДЕРА (РАСШИРЕННЫЙ НАБОР)
-- ----------------------------------------------------------------------

hook.Add("Think", "gmm_Anomaly_RenderGlitch_Think", function()
    local Now = CurTime()
    UpdateLongMaterials(Now)

    if G.Active and Now >= G.EndTime then
        G.StopPulse()
    end
end)

-- 1. Смещение камеры и FOV
hook.Add("CalcView", "gmm_Anomaly_RenderGlitch_CalcView", function(Ply, Pos, Angles, FOV)
    if not G.Active then return end

    return {
        origin     = Pos + G.ViewOffset,
        angles     = Angles + G.ViewAngle,
        fov        = FOV + G.FovMod,
        drawviewer = false
    }
end)

-- 2. Экраны, разрывы и фильтры
hook.Add("RenderScreenspaceEffects", "gmm_Anomaly_RenderGlitch_ScreenFX", function()
    if not G.Active then return end

    local W = ScrW()
    local H = ScrH()

    -- Цветовой оверлей
    if G.ScreenTint ~= nil then
        surface.SetDrawColor(G.ScreenTint.r, G.ScreenTint.g, G.ScreenTint.b, G.ScreenTint.a)
        surface.DrawRect(0, 0, W, H)
    end

    -- Инверсия / цветовое безумие
    if G.ScreenEffect == "invert" then
        DrawColorModify({
            ["$pp_colour_addr"]       = 0.2,
            ["$pp_colour_addg"]       = 0.0,
            ["$pp_colour_addb"]       = 0.1,
            ["$pp_colour_brightness"] = -0.1,
            ["$pp_colour_contrast"]   = -1.2,
            ["$pp_colour_colour"]     = 1.5,
            ["$pp_colour_mulr"]       = 1,
            ["$pp_colour_mulg"]       = 0,
            ["$pp_colour_mulb"]       = 0
        })
    elseif G.ScreenEffect == "solarize" then
        DrawColorModify({
            ["$pp_colour_addr"]       = 0.3,
            ["$pp_colour_addg"]       = -0.2,
            ["$pp_colour_addb"]       = -0.2,
            ["$pp_colour_brightness"] = 0.2,
            ["$pp_colour_contrast"]   = 3.5,
            ["$pp_colour_colour"]     = 0.2,
            ["$pp_colour_mulr"]       = 2,
            ["$pp_colour_mulg"]       = 0,
            ["$pp_colour_mulb"]       = 0
        })
    elseif G.ScreenEffect == "slices" then
        -- Разрывы экрана полосами (Screen Tearing)
        surface.SetDrawColor(0, 0, 0, 90)
        local Slices = math.floor(G.Strength * 6)
        for i = 1, Slices do
            local Y = (CurTime() * 1400 * i) % H
            local SliceH = 4 + (i * 5)
            surface.DrawRect(0, Y, W, SliceH)
            surface.SetDrawColor(255, 0, 60, 60)
            surface.DrawRect(RandInt(-15, 15), Y + SliceH, W, 2)
        end
    end
end)

-- 3. Генерация RT и режим освещения
hook.Add("PreRender", "gmm_Anomaly_RenderGlitch_PreRender", function()
    local Now = CurTime()

    if not RtPainted or RtForceAll then
        SetStepRng(0, 2)
        for i = 1, RtCount do
            PaintGlitchRT(i)
        end
        RtPainted  = true
        RtForceAll = false
    elseif G.Active then
        local Elapsed = math.max(0, Now - G.StartTime)
        local RtTick  = math.floor(Elapsed / 0.08)
        if RtTick ~= LastRtTick then
            LastRtTick = RtTick
            SetStepRng(RtTick, 2)
            PaintGlitchRT(RandInt(1, RtCount))
        end
    end

    if not G.Active or G.LightMode == 0 then return end

    render.SetLightingMode(G.LightMode)
    G.LitActive = true
end)

hook.Add("PostRender", "gmm_Anomaly_RenderGlitch_PostRender", function()
    if G.LitActive then
        render.SetLightingMode(0)
        G.LitActive = false
    end
end)

-- 4. Выключение слоев рендера
hook.Add("PreDrawSkyBox", "gmm_Anomaly_RenderGlitch_DropSky", function()
    if G.Active and G.DropKind == "sky" then return true end
end)

hook.Add("PreDrawOpaqueRenderables", "gmm_Anomaly_RenderGlitch_DropOpaque", function()
    if G.Active and G.DropKind == "opaque" then return true end
end)

hook.Add("PrePlayerDraw", "gmm_Anomaly_RenderGlitch_DropPlayers", function()
    if G.Active and G.DropKind == "players" then return true end
end)

hook.Add("PreDrawTranslucentRenderables", "gmm_Anomaly_RenderGlitch_DropTrans", function()
    if G.Active and G.DropKind == "translucent" then return true end
end)

hook.Add("PreDrawEffects", "gmm_Anomaly_RenderGlitch_DropEffects", function()
    if G.Active and G.DropKind == "effects" then return true end
end)

-- 5. Поломка рук и оружия (ViewModel)
hook.Add("PreDrawViewModel", "gmm_Anomaly_RenderGlitch_PreVM", function(VM, Ply, Weapon)
    if not G.Active or G.ViewModelBreak == 0 then return end

    if G.ViewModelBreak == 1 then
        -- Выворачивание оружия матрицей
        local Mat = Matrix()
        Mat:Scale(Vector(1.4, 0.2, 1.8))
        Mat:SetAngles(Angle(RandRange(-20, 20), RandRange(-20, 20), RandRange(-20, 20)))
        VM:EnableMatrix("RenderMultiply", Mat)
    elseif G.ViewModelBreak == 2 then
        -- Наложение шумового RT-материала на руки
        local OverrideMat = CModels[RandInt(1, RtCount)]
        if OverrideMat and not OverrideMat:IsError() then
            render.MaterialOverride(OverrideMat)
        end
    elseif G.ViewModelBreak == 3 then
        -- Полное исчезновение оружия
        return true
    end
end)

hook.Add("PostDrawViewModel", "gmm_Anomaly_RenderGlitch_PostVM", function(VM)
    if not G.Active or G.ViewModelBreak == 0 then return end
    VM:DisableMatrix("RenderMultiply")
    render.MaterialOverride(nil)
end)

-- 6. Глитч тумана карты
hook.Add("SetupWorldFog", "gmm_Anomaly_RenderGlitch_WorldFog", function()
    if not G.Active or not G.FogGlitch then return end

    render.FogMode(MATERIAL_FOG_LINEAR)
    render.FogStart(0)
    render.FogEnd(G.FogDistance)
    render.FogMaxDensity(0.95)
    render.FogColor(G.FogColor.x * 255, G.FogColor.y * 255, G.FogColor.z * 255)
    return true
end)

hook.Add("SetupSkyboxFog", "gmm_Anomaly_RenderGlitch_SkyFog", function(Scale)
    if not G.Active or not G.FogGlitch then return end

    render.FogMode(MATERIAL_FOG_LINEAR)
    render.FogStart(0)
    render.FogEnd(G.FogDistance * Scale)
    render.FogMaxDensity(0.95)
    render.FogColor(G.FogColor.x * 255, G.FogColor.y * 255, G.FogColor.z * 255)
    return true
end)

-- 7. Рывки Motion Blur
hook.Add("GetMotionBlurValues", "gmm_Anomaly_RenderGlitch_MotionBlur", function(H, V, F, R)
    if not G.Active or G.BlurStrength <= 0 then return end
    return G.BlurStrength * RandRange(-1, 1), G.BlurStrength * RandRange(-1, 1), F, R + G.BlurStrength * 0.5
end)

-- 8. Глитч-ореолы (Halos)
hook.Add("PreDrawHalos", "gmm_Anomaly_RenderGlitch_Halos", function()
    if not G.Active or G.Strength < 0.8 then return end

    local Pool = GetNearbyEntities(false)
    if #Pool == 0 then return end

    local HaloEnts = {}
    for i = 1, math.min(#Pool, 3) do
        HaloEnts[#HaloEnts + 1] = Pool[i]
    end

    halo.Add(HaloEnts, Color(255, 0, 60), 3 * G.Strength, 3 * G.Strength, 1, true, true)
end)

-- Очистка при перезагрузке карты или выходе
hook.Add("ShutDown", "gmm_Anomaly_RenderGlitch_ShutDown", function()
    G.StopAll()
end)

-- ----------------------------------------------------------------------
-- Рендер аномалии магнит

do
    local NetMagnet = "gmm_Anomaly_Magnet"
    local ActiveMagnets = {}

    local RingMaterial = Material("effects/laser1")
    local GlowMaterial = Material("sprites/light_glow02_add")

    net.Receive(NetMagnet, function()
        local MagnetId = net.ReadUInt(32)
        local IsActive = net.ReadBool()

        if not IsActive then
            ActiveMagnets[MagnetId] = nil
            return
        end

        local Pos       = net.ReadVector()
        local Radius    = net.ReadFloat()
        local Duration  = net.ReadFloat()
        local IsAttract = net.ReadBool()
        local Power     = net.ReadFloat()

        ActiveMagnets[MagnetId] = {
            Pos       = Pos,
            Radius    = Radius,
            IsAttract = IsAttract,
            Power     = Power,
            Duration  = Duration,
            Born      = CurTime(),
            EndTime   = CurTime() + Duration
        }
    end)

    hook.Add("PostDrawTranslucentRenderables", "gmm_Anomaly_Magnet_Draw", function()
        local CurrentTime = CurTime()

        for MagnetId, Magnet in pairs(ActiveMagnets) do
            if CurrentTime > Magnet.EndTime then
                ActiveMagnets[MagnetId] = nil
            else
                local Pos       = Magnet.Pos
                local IsAttract = Magnet.IsAttract
                local Power     = Magnet.Power

                -- огибающая: плавное проявление в первые 10% и угасание в последние 15%
                local Life     = (CurrentTime - Magnet.Born) / Magnet.Duration
                local FadeIn   = math.Clamp(Life / 0.1, 0, 1)
                local FadeOut  = math.Clamp((1 - Life) / 0.15, 0, 1)
                local Envelope = FadeIn * FadeOut

                -- пульсация быстрее и глубже у сильных магнитов
                local PulseSpeed = 4 + Power * 5
                local Pulse      = math.sin(CurrentTime * PulseSpeed) * (0.1 + Power * 0.12) + 1.0
                local Scale      = (0.55 + Power * 0.9) * Envelope
                local Bright     = (0.45 + Power * 0.55) * Envelope

                -- притяжение — холодный циан, отталкивание — горячий янтарь
                local CoreColor = IsAttract and Color(60, 160, 255, 240 * Bright) or Color(255, 90, 40, 240 * Bright)
                local RingColor = IsAttract and Color(120, 200, 255, 140 * Bright) or Color(255, 140, 60, 140 * Bright)

                -- 1. Динамический свет: яркость и радиус растут с силой
                local DynLight = DynamicLight(MagnetId + 90000)
                if DynLight then
                    DynLight.pos        = Pos
                    DynLight.r          = CoreColor.r
                    DynLight.g          = CoreColor.g
                    DynLight.b          = CoreColor.b
                    DynLight.brightness = (1.5 + Power * 3) * Pulse * Envelope
                    DynLight.decay      = 800
                    DynLight.size       = (200 + Power * 320) * Pulse * Envelope
                    DynLight.dietime    = CurrentTime + 0.1
                end

                -- 2. Ядро: размер и ореол зависят от силы
                render.SetMaterial(GlowMaterial)
                local CoreSize = (55 + Power * 70) * Pulse * Envelope
                render.DrawSprite(Pos, CoreSize, CoreSize, CoreColor)
                render.DrawSprite(Pos, CoreSize * 2, CoreSize * 2, Color(CoreColor.r, CoreColor.g, CoreColor.b, 50 * Bright))
                if Power > 0.55 then
                    -- у сильных — третий, внешний ореол
                    render.DrawSprite(Pos, CoreSize * 3.2, CoreSize * 3.2, Color(CoreColor.r, CoreColor.g, CoreColor.b, 28 * Bright))
                end

                -- 3. Вращающиеся кольца поля: 1 у слабых, до 3 у сильных
                render.SetMaterial(RingMaterial)
                local RingCount = 1 + math.floor(Power * 2.99)
                local RingSize  = (110 + Power * 90 + math.sin(CurrentTime * 4) * 18) * Pulse * Envelope

                render.DrawQuadEasy(Pos, Angle(CurrentTime * 45, CurrentTime * 30, 0):Forward(), RingSize, RingSize, RingColor, CurrentTime * 50)
                if RingCount >= 2 then
                    render.DrawQuadEasy(Pos, Angle(0, CurrentTime * -60, CurrentTime * 45):Up(), RingSize * 1.2, RingSize * 1.2, RingColor, CurrentTime * -40)
                end
                if RingCount >= 3 then
                    render.DrawQuadEasy(Pos, Angle(CurrentTime * -35, 0, CurrentTime * 70):Right(), RingSize * 0.8, RingSize * 0.8, RingColor, CurrentTime * 30)
                end

                -- 4. Лучи сингулярности: 3 у слабых, до 8 у сильных
                local RayCount = 3 + math.floor(Power * 5)
                for Step = 1, RayCount do
                    local AngleOffset    = (Step / RayCount) * math.pi * 2 + CurrentTime * (1.5 + Power * 1.5)
                    local DistanceFactor = math.sin(CurrentTime * 3 + Step) * 0.5 + 0.5
                    local CurrentDist    = Magnet.Radius * 0.4 * DistanceFactor

                    local OffsetVector = Vector(math.cos(AngleOffset) * CurrentDist, math.sin(AngleOffset) * CurrentDist, math.sin(AngleOffset * 2) * (CurrentDist * 0.3))
                    local ParticlePos  = IsAttract and (Pos + OffsetVector) or (Pos + OffsetVector * (1.0 - DistanceFactor))
                    local ParticleSize = (14 + Power * 16) * Envelope

                    render.DrawSprite(ParticlePos, ParticleSize, ParticleSize, CoreColor)
                end

                -- 5. Граница поля: только у сильных магнитов — плоский диск радиуса
                if Power > 0.7 then
                    local BoundarySize = Magnet.Radius * 2 * Envelope
                    render.DrawQuadEasy(Pos, Vector(0, 0, 1), BoundarySize, BoundarySize, Color(CoreColor.r, CoreColor.g, CoreColor.b, 30 * Envelope), CurrentTime * 10)
                end
            end
        end
    end)
end

-- ----------------------------------------------------------------------
-- Клиентская подсветка Halo для оживших пропов и рэгдоллов
-- ----------------------------------------------------------------------

local NetAwakenSync = "gmm_anomaly_awaken_sync"
local ActiveHalos   = {}

net.Receive(NetAwakenSync, function()
    local Ent      = net.ReadEntity()
    local IsActive = net.ReadBool()

    if not IsActive then
        ActiveHalos[Ent] = nil
        return
    end

    local HasHalo = net.ReadBool()
    if HasHalo then
        local R = net.ReadUInt(8)
        local G = net.ReadUInt(8)
        local B = net.ReadUInt(8)

        ActiveHalos[Ent] = Color(R, G, B, 255)
    else
        ActiveHalos[Ent] = nil
    end
end)

hook.Add("PreDrawHalos", "gmm_awaken_predrawhalos", function()
    -- Группируем по цветам для производительности отрисовки
    local ColorGroups = {}

    for Ent, Col in pairs(ActiveHalos) do
        if not IsValid(Ent) then
            ActiveHalos[Ent] = nil
        else
            local Key = Col.r .. "_" .. Col.g .. "_" .. Col.b
            if ColorGroups[Key] == nil then
                ColorGroups[Key] = {
                    Color = Col,
                    List  = {}
                }
            end

            local Group = ColorGroups[Key]
            Group.List[#Group.List + 1] = Ent
        end
    end

    for _, Group in pairs(ColorGroups) do
        if #Group.List > 0 then
            halo.Add(Group.List, Group.Color, 2, 2, 1, true, false)
        end
    end
end)