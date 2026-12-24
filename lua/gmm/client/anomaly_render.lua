local NetRenderGlitch = "gmm_Anomaly_RenderGlitch"

GMM_C = GMM_C or {}
GMM_C.RenderGlitch = GMM_C.RenderGlitch or {}

local G = GMM_C.RenderGlitch

local MaterialKeepMin = 5
local MaterialKeepMax = 120

G.Active         = false
G.StartTime      = 0
G.EndTime        = 0
G.Strength       = 1
G.BaseSeed       = 1
G.RngState       = 1
G.Origin         = Vector(0, 0, 0)
G.SavedMats      = G.SavedMats or {}
G.MatModLists    = G.MatModLists or {
    tex    = {},
    color  = {},
    tf     = {},
    flags  = {},
    detail = {}
}
G.MatModMap      = G.MatModMap or {
    tex    = {},
    color  = {},
    tf     = {},
    flags  = {},
    detail = {}
}
G.MatModLists.detail = G.MatModLists.detail or {}
G.MatModMap.detail   = G.MatModMap.detail or {}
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
G.BlurPhaseX     = 0
G.BlurPhaseY     = 0
G.VMPhase        = 0
G.SlicePhase     = 0

-- ----------------------------------------------------------------------
-- Изолированный детерминированный ГСЧ
-- ----------------------------------------------------------------------

local function HashString(Str)
    local H = 5381
    for i = 1, #Str do
        H = (H * 33 + string.byte(Str, i)) % 2147483647
    end
    return H
end

local function Mix32(Value)
    Value = Value % 2147483647
    Value = (Value * 48271) % 2147483647
    return Value
end

local function MakeSeed(Base, Salt, Extra)
    local Num = math.floor(tonumber(Base) or 1) % 2147483647
    Num = (Num + math.floor(tonumber(Salt) or 0) * 7919) % 2147483647
    if Extra ~= nil then
        Num = (Num + math.floor(tonumber(Extra) or 0) * 104729) % 2147483647
    end
    Num = Mix32(Num + 12345)
    Num = Mix32(Num + 54321)
    if Num <= 0 then Num = 123456789 end
    return Num
end

local function NewRng(Seed)
    local State = math.floor(tonumber(Seed) or 1) % 2147483647
    if State <= 0 then State = 123456789 end
    return { State = State }
end

local function RngNext(Rng)
    Rng.State = (Rng.State * 16807) % 2147483647
    return (Rng.State - 1) / 2147483646
end

local function RngRange(Rng, MinVal, MaxVal)
    return MinVal + (MaxVal - MinVal) * RngNext(Rng)
end

local function RngInt(Rng, MinVal, MaxVal)
    if MaxVal <= MinVal then
        RngNext(Rng)
        return MinVal
    end
    return math.floor(MinVal + RngNext(Rng) * (MaxVal - MinVal + 1))
end

local function RngVector(Rng)
    return Vector(RngRange(Rng, -1, 1), RngRange(Rng, -1, 1), RngRange(Rng, -1, 1))
end

local function PickMaterialKeepDuration(Rng)
    return RngRange(Rng, MaterialKeepMin, MaterialKeepMax)
end

-- ----------------------------------------------------------------------
-- RT текстуры процедурного глитча
-- ----------------------------------------------------------------------

local RtSize     = 128
local RtCount    = 6
local RtRefresh  = 0.08
local RTs        = {}
local CModels    = {}
local RtEpoch    = {}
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

local function SetRandomDrawColor(Rng)
    surface.SetDrawColor(RngInt(Rng, 0, 255), RngInt(Rng, 0, 255), RngInt(Rng, 0, 255), 255)
end

local function PaintGlitchRT(Index, Epoch)
    local RT = RTs[Index]
    if RT == nil then return end

    local Rng = NewRng(MakeSeed(G.BaseSeed, 2, Index * 1009 + Epoch))

    render.PushRenderTarget(RT)
    cam.Start2D()
    render.Clear(0, 0, 0, 255, true)
    draw.NoTexture()

    local Pattern = RngInt(Rng, 1, 12)

    if Pattern == 1 then
        for i = 1, 70 do
            SetRandomDrawColor(Rng)
            local Size = RngInt(Rng, 1, 6) * 8
            surface.DrawRect(RngInt(Rng, -8, RtSize), RngInt(Rng, -8, RtSize), Size, Size)
        end
    elseif Pattern == 2 then
        local Y = 0
        while Y < RtSize do
            local H = RngInt(Rng, 1, 14)
            SetRandomDrawColor(Rng)
            surface.DrawRect(RngInt(Rng, -40, 0), Y, RtSize + 40, H)
            Y = Y + H
        end
    elseif Pattern == 3 then
        local Cells = RngInt(Rng, 4, 12)
        local Cell  = RtSize / Cells
        local R1, G1, B1 = RngInt(Rng, 0, 255), RngInt(Rng, 0, 255), RngInt(Rng, 0, 255)
        local R2, G2, B2 = RngInt(Rng, 0, 255), RngInt(Rng, 0, 255), RngInt(Rng, 0, 255)
        for X = 0, Cells - 1 do
            for Y = 0, Cells - 1 do
                if (X + Y) % 2 == 0 then
                    surface.SetDrawColor(R1, G1, B1, 255)
                else
                    surface.SetDrawColor(R2, G2, B2, 255)
                end
                surface.DrawRect(X * Cell, Y * Cell, Cell + 1, Cell + 1)
            end
        end
    elseif Pattern == 4 then
        local X = 0
        while X < RtSize do
            local W = RngInt(Rng, 1, 10)
            SetRandomDrawColor(Rng)
            surface.DrawRect(X, RngInt(Rng, -30, 0), W, RtSize + 30)
            X = X + W
        end
    elseif Pattern == 5 then
        surface.SetDrawColor(0, 0, 0, 255)
        surface.DrawRect(0, 0, RtSize, RtSize)
        for i = 1, 40 do
            surface.SetDrawColor(255, 255, 255, RngInt(Rng, 80, 255))
            surface.DrawRect(RngInt(Rng, 0, RtSize - 4), RngInt(Rng, 0, RtSize - 2), RngInt(Rng, 2, 8), 1)
        end
    elseif Pattern == 6 then
        local Step = 8
        local Add  = RngInt(Rng, 0, 255)
        for Y = 0, RtSize - 1, Step do
            for X = 0, RtSize - 1, Step do
                local V = bit.bxor(X * 2, Y * 2)
                surface.SetDrawColor(bit.band(V + Add, 255), bit.band(V * 3, 255), bit.band(V * 5 + Add, 255), 255)
                surface.DrawRect(X, Y, Step, Step)
            end
        end
    elseif Pattern == 7 then
        local Phase = RngInt(Rng, 0, 255)
        for X = 0, RtSize - 1, 4 do
            local C = bit.band(X * 2 + Phase, 255)
            surface.SetDrawColor(C, bit.band(255 - C, 255), C, 255)
            surface.DrawRect(X, 0, 4, RtSize)
        end
    elseif Pattern == 8 then
        local Y = 0
        while Y < RtSize do
            local H     = RngInt(Rng, 2, 10)
            local Shift = RngInt(Rng, 0, RtSize - 1)
            SetRandomDrawColor(Rng)
            surface.DrawRect(Shift, Y, RtSize - Shift, H)
            surface.DrawRect(0, Y, Shift, H)
            surface.SetDrawColor(0, 0, 0, 180)
            surface.DrawRect(RngInt(Rng, 0, RtSize - 20), Y, RngInt(Rng, 2, 20), H)
            Y = Y + H
        end
    elseif Pattern == 9 then
        for i = 1, 28 do
            local Y   = RngInt(Rng, 0, RtSize - 1)
            local H   = RngInt(Rng, 1, 5)
            local Off = RngInt(Rng, -12, 12)
            local A   = RngInt(Rng, 80, 255)
            surface.SetDrawColor(255, 0, 70, A)
            surface.DrawRect(Off, Y, RtSize, H)
            surface.SetDrawColor(0, 240, 255, A)
            surface.DrawRect(-Off, Y + 1, RtSize, H)
        end
    elseif Pattern == 10 then
        -- Умножение/затемнение: базовая сетка тонов, перекрытая цветными полосами
        local BaseR, BaseG, BaseB = RngInt(Rng, 60, 255), RngInt(Rng, 60, 255), RngInt(Rng, 60, 255)
        local Step = RngInt(Rng, 8, 24)
        for Y = 0, RtSize - 1, Step do
            for X = 0, RtSize - 1, Step do
                local K = 1 - ((X + Y) % (Step * 2)) / (Step * 2) * 0.7
                surface.SetDrawColor(math.floor(BaseR * K), math.floor(BaseG * K), math.floor(BaseB * K), 255)
                surface.DrawRect(X, Y, Step, Step)
            end
        end
        for i = 1, 18 do
            surface.SetDrawColor(RngInt(Rng, 0, 255), RngInt(Rng, 0, 255), RngInt(Rng, 0, 255), RngInt(Rng, 60, 150))
            surface.DrawRect(RngInt(Rng, -16, RtSize), RngInt(Rng, 0, RtSize), RngInt(Rng, 8, 64), RngInt(Rng, 2, 12))
        end
    elseif Pattern == 11 then
        -- Сломанные UV: рваные полосы со сдвигом и инверсией
        local Rows = RngInt(Rng, 10, 24)
        local RowH = RtSize / Rows
        for i = 0, Rows - 1 do
            local Y = i * RowH
            local Shift = RngInt(Rng, 0, RtSize - 8)
            local Invert = RngInt(Rng, 0, 1) == 1
            local R, G, B = RngInt(Rng, 0, 255), RngInt(Rng, 0, 255), RngInt(Rng, 0, 255)
            if Invert then
                R, G, B = 255 - R, 255 - G, 255 - B
            end
            surface.SetDrawColor(R, G, B, 255)
            surface.DrawRect(Shift, Y, RtSize - Shift, RowH + 1)
            surface.DrawRect(0, Y, Shift, RowH + 1)
            surface.SetDrawColor(0, 0, 0, RngInt(Rng, 100, 255))
            surface.DrawRect(RngInt(Rng, 0, RtSize - 12), Y, RngInt(Rng, 2, 12), RowH)
        end
    else
        -- Xor-шум + цветовой разделительный сдвиг
        local Phase = RngInt(Rng, 0, 255)
        local Shift = RngInt(Rng, 1, 15)
        local Step  = RngInt(Rng, 4, 16)
        for Y = 0, RtSize - 1, Step do
            for X = 0, RtSize - 1, Step do
                local V1 = bit.bxor((X + Phase) % 256, (Y * 3) % 256)
                local V2 = bit.bxor((Y + Shift) % 256, (X * 5) % 256)
                local R = bit.band(V1 + Phase, 255)
                local G = bit.band(V2 * 2, 255)
                local B = bit.band(V1 + V2 + Phase, 255)
                surface.SetDrawColor(R, G, B, 255)
                surface.DrawRect(X, Y, Step, Step)
                if ((X / Step) + (Y / Step)) % 3 == 0 then
                    surface.SetDrawColor(0, 0, 0, 140)
                    surface.DrawRect(X, Y, Step, math.max(1, Step / 2))
                end
            end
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

local function PickSurface(Rng, MaxDist, Tries)
    local List  = GetWorldSurfaces()
    local Count = #List
    if Count == 0 then return nil end

    local Origin   = G.Origin
    local MaxDist2 = MaxDist and (MaxDist * MaxDist) or nil
    local MaxTries = Tries or 25

    for i = 1, MaxTries do
        local Surf = List[RngInt(Rng, 1, Count)]
        if Surf ~= nil and not (Surf:IsSky() or Surf:IsWater() or Surf:IsNoDraw()) then
            if not MaxDist2 then return Surf end
            local Verts = Surf:GetVertices()
            if Verts and Verts[1] and Verts[1]:DistToSqr(Origin) < MaxDist2 then
                return Surf, Verts
            end
        end
    end

    for i = 1, 15 do
        local Surf = List[RngInt(Rng, 1, Count)]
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

local function GetNearbyEntity(Index)
    local Pool = GetNearbyEntities(false)
    if #Pool == 0 then return nil end
    local Ent = Pool[((Index - 1) % #Pool) + 1]
    if IsValid(Ent) then return Ent end
    return nil
end

-- ----------------------------------------------------------------------
-- Реестр материалов и сохранение оригинальных состояний
-- ----------------------------------------------------------------------

-- Имя «аварийной» текстуры: карта содержит собственный error.vmt
-- (woowzcore/java/error), который IsError() не ловит. Такие текстуры
-- нельзя выбирать как glitch-текстуру, иначе они расползаются по карте.
local function IsBadTextureName(Name)
    if Name == nil then return true end
    Name = string.lower(tostring(Name))
    if Name == "" then return true end
    if string.find(Name, "error", 1, true) ~= nil then return true end
    return false
end

-- Только движковая error-текстура (розово-чёрная клетка). Именованный
-- *error* материал карты не считается движковой ошибкой и должен
-- корректно восстанавливаться, если был оригиналом материала.
local function IsEngineErrorTexture(Tex)
    if Tex == nil then return true end
    local OkErr, IsErr = pcall(function() return Tex:IsError() end)
    if OkErr and IsErr then return true end
    local OkName, Name = pcall(function() return Tex:GetName() end)
    if not OkName or Name == nil or Name == "" then return true end
    if string.lower(tostring(Name)) == "error" then return true end
    return false
end

local function IsBadTexture(Tex)
    if IsEngineErrorTexture(Tex) then return true end
    local OkName, Name = pcall(function() return Tex:GetName() end)
    if not OkName or Name == nil then return true end
    return IsBadTextureName(Name)
end

local function ResolveTexture(Value)
    if Value == nil then return nil end

    if type(Value) == "string" then
        if Value == "" then return nil end
        local TexMat = Material(Value)
        if not TexMat or TexMat:IsError() then return nil end
        local TexObj = TexMat:GetTexture("$basetexture")
        if IsBadTexture(TexObj) then return nil end
        return TexObj
    end

    if IsEngineErrorTexture(Value) then return nil end
    return Value
end

local function MatApply(Mat, Field, Value)
    if Field == "tex" then
        local Tex = ResolveTexture(Value)
        if not Tex then return false end
        Mat:SetTexture("$basetexture", Tex)
    elseif Field == "color" then
        Mat:SetVector("$color2", Value)
    elseif Field == "tf" then
        Mat:SetMatrix("$basetexturetransform", Value)
    elseif Field == "detail" then
        if type(Value) ~= "table" or Value.Tex == nil then return false end
        local Tex = ResolveTexture(Value.Tex)
        if not Tex then return false end
        Mat:SetTexture("$detail", Tex)
        Mat:SetInt("$detailblendmode", Value.Mode)
        Mat:SetFloat("$detailblendfactor", Value.Factor)
        Mat:SetFloat("$detailscale", Value.Scale)
        Mat:Recompute()
    elseif Field == "flags" then
        Mat:SetInt("$flags", Value)
        Mat:Recompute()
    end
    return true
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

    local NeedSave = (not Saved.Dirty[Field]) or Saved.Orig[Field] == nil
    local OrigVal  = nil

    if NeedSave then
        if Field == "tex" then
            OrigVal = Mat:GetTexture("$basetexture")
            if OrigVal == nil or IsBadTexture(OrigVal) then return false end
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
        elseif Field == "detail" then
            local OrigTex = Mat:GetTexture("$detail")
            if OrigTex == nil or IsBadTexture(OrigTex) then return false end
            OrigVal = {
                Tex    = OrigTex,
                Mode   = Mat:GetInt("$detailblendmode") or 0,
                Factor = Mat:GetFloat("$detailblendfactor") or 1,
                Scale  = Mat:GetFloat("$detailscale") or 1
            }
        end
    end

    local Ok, Applied = pcall(MatApply, Mat, Field, Value)
    if not Ok or Applied == false then
        local AnyDirty = false
        for _, IsDirty in pairs(Saved.Dirty) do
            if IsDirty then
                AnyDirty = true
                break
            end
        end
        if not AnyDirty then
            G.SavedMats[Name] = nil
        end
        return false
    end

    if NeedSave then
        Saved.Orig[Field]  = OrigVal
        Saved.Dirty[Field] = true
    end

    return true
end

local function MatSet(Mat, Field, Value)
    local Ok, Res = pcall(MatSetRaw, Mat, Field, Value)
    return Ok and Res or false
end

local function MatRestore(Name, Field)
    local Saved = G.SavedMats[Name]
    if not Saved or not Saved.Dirty[Field] then return true end

    local Ok, Applied = pcall(MatApply, Saved.Mat, Field, Saved.Orig[Field])

    -- Если восстановление не удалось — не сбрасываем флаг и оставляем
    -- материал в списке, чтобы повторить попытку на следующем тике.
    if not Ok or Applied == false then
        return false
    end

    pcall(function()
        if Field ~= "detail" and Field ~= "flags" then
            Saved.Mat:Recompute()
        end
    end)

    Saved.Dirty[Field] = nil

    local AnyDirty = false
    for _, IsDirty in pairs(Saved.Dirty) do
        if IsDirty then
            AnyDirty = true
            break
        end
    end
    if not AnyDirty then
        G.SavedMats[Name] = nil
    end
    return true
end

local function RegisterMatMod(Field, Name, Data)
    local List  = G.MatModLists[Field]
    local Map   = G.MatModMap[Field]
    local Found = false

    for i = 1, #List do
        if List[i].Name == Name then
            List[i] = Data
            Found = true
            break
        end
    end

    if not Found then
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
    local Fields = { "tex", "color", "tf", "flags", "detail" }
    for f = 1, #Fields do
        local Field = Fields[f]
        local List  = G.MatModLists[Field]
        for i = #List, 1, -1 do
            if MatRestore(List[i].Name, Field) then
                RemoveMatModAt(Field, i)
            end
        end
    end

    local Pending = {}
    for Name in pairs(G.SavedMats) do
        Pending[#Pending + 1] = Name
    end
    for i = 1, #Pending do
        local Name  = Pending[i]
        local Saved = G.SavedMats[Name]
        if Saved ~= nil then
            local DirtyFields = {}
            for Field, IsDirty in pairs(Saved.Dirty) do
                if IsDirty then DirtyFields[#DirtyFields + 1] = Field end
            end
            for j = 1, #DirtyFields do
                MatRestore(Name, DirtyFields[j])
            end
        end
    end
end

-- ----------------------------------------------------------------------
-- Создание сбоев материалов мира и пропов
-- ----------------------------------------------------------------------

local DevTexList = { "dev/graygrid", "dev/dev_measuregeneric01", "dev/dev_measurewall01a" }
local UvKinds    = { "swim", "scroll", "stretch", "rotate", "broken" }
local WorldFlags = { 268435456, 32768, 128, 8192 }

local function PickWorldMat(Rng)
    local Surf = PickSurface(Rng, 3500, 40)
    if Surf then
        local Mat = Surf:GetMaterial()
        if Mat and not Mat:IsError() and WorldMatOK(Mat) then
            return Mat
        end
    end

    local World = Entity(0)
    if not World or not World.GetMaterials then World = game.GetWorld() end
    if World and World.GetMaterials then
        local Mats = World:GetMaterials()
        if #Mats > 0 then
            local MatPath = Mats[RngInt(Rng, 1, #Mats)]
            local Mat = Material(MatPath)
            if Mat and not Mat:IsError() and WorldMatOK(Mat) then
                return Mat
            end
        end
    end

    return nil
end

local function PickModelMat(Rng)
    local Pool = GetNearbyEntities(false)
    if #Pool == 0 then return nil end
    local Ent = Pool[RngInt(Rng, 1, #Pool)]
    if not IsValid(Ent) then return nil end
    local List = Ent:GetMaterials()
    if not List or #List == 0 then return nil end
    local Mat = Material(List[RngInt(Rng, 1, #List)])
    if not Mat or Mat:IsError() then return nil end
    local Shader = Mat:GetShader()
    if Shader == "VertexLitGeneric" or Shader == "UnlitGeneric" then
        return Mat
    end
    return nil
end

local function PickCorruptTex(Rng)
    local Roll = RngNext(Rng)
    if Roll < 0.40 then
        local Mat = PickWorldMat(Rng)
        if Mat then
            local Tex = Mat:GetTexture("$basetexture")
            if Tex ~= nil and not IsBadTexture(Tex) then return Tex end
        end
    elseif Roll < 0.70 then
        return RTs[RngInt(Rng, 1, RtCount)]
    elseif Roll < 0.85 then
        return DevTexList[RngInt(Rng, 1, #DevTexList)]
    end
    -- Никогда не используем "error": именно эта текстура оставалась на
    -- материалах после окончания аномалии. Берём валидную RT-текстуру.
    return RTs[RngInt(Rng, 1, RtCount)]
end

local function PickDetailTex(Rng)
    local Roll = RngNext(Rng)
    if Roll < 0.45 then
        return RTs[RngInt(Rng, 1, RtCount)]
    elseif Roll < 0.80 then
        return DevTexList[RngInt(Rng, 1, #DevTexList)]
    end
    return RTs[RngInt(Rng, 1, RtCount)]
end

local function MakeRandomTint(Rng)
    local Roll = RngNext(Rng)
    if Roll < 0.25 then return Vector(0.05, 0.05, 0.05) end
    if Roll < 0.45 then return Vector(3.5, 0.2, 0.2) end
    local Col = HSVToColor(RngRange(Rng, 0, 360), 1, 1)
    return Vector(Col.r / 255 * 2.5, Col.g / 255 * 2.5, Col.b / 255 * 2.5)
end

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
    elseif Data.Kind == "rotate" then
        local Rot = math.sin(Now * 2.2 + Data.StartTime * 3.1) * 0.6 * Strength
        MatTf:SetTranslation(Vector(math.sin(Now * 5 + Data.StartTime) * 0.15 * Strength, math.cos(Now * 5 + Data.StartTime) * 0.15 * Strength, 0))
        MatTf:SetAngles(Angle(0, 0, Rot * 45))
    elseif Data.Kind == "broken" then
        local JitterX = math.sin(Now * 13 + Data.StartTime * 7) * 0.4 * Strength
        local JitterY = math.cos(Now * 11 + Data.StartTime * 5) * 0.4 * Strength
        MatTf:SetTranslation(Vector(Data.Vx * 0.5 + JitterX, Data.Vy * 0.5 + JitterY, 0))
        MatTf:SetScale(Vector(Data.Sx * (2 + math.sin(Now * 7) * Strength), Data.Sy * (2 + math.cos(Now * 9) * Strength), 1))
    else
        local Jitter = 1 + math.sin(Now * 6 + Data.StartTime * 3) * 0.2 * Strength
        MatTf:SetScale(Vector(Data.Sx * Jitter, Data.Sy * Jitter, 1))
    end
    return MatSet(Mat, "tf", MatTf)
end

local function SpawnWorldTexGlitch(Now, Rng)
    local Mat = PickWorldMat(Rng)
    if not Mat then return end
    local Name = Mat:GetName()
    if MatSet(Mat, "tex", PickCorruptTex(Rng)) then
        RegisterMatMod("tex", Name, {
            Name      = Name,
            Mat       = Mat,
            UntilTime = Now + PickMaterialKeepDuration(Rng)
        })
    end
end

local function SpawnModelTexGlitch(Now, Rng)
    local Mat = PickModelMat(Rng)
    if not Mat then return end
    local Name = Mat:GetName()
    if MatSet(Mat, "tex", PickCorruptTex(Rng)) then
        RegisterMatMod("tex", Name, {
            Name      = Name,
            Mat       = Mat,
            UntilTime = Now + PickMaterialKeepDuration(Rng)
        })
    end
end

local function SpawnWorldDetailGlitch(Now, Rng)
    local Mat = PickWorldMat(Rng)
    if not Mat then return end
    local Name = Mat:GetName()
    local Data = {
        Tex    = PickDetailTex(Rng),
        Mode   = RngInt(Rng, 0, 11),
        Factor = RngRange(Rng, 0.5, 2.5) * math.max(1, G.Strength),
        Scale  = 2 ^ RngRange(Rng, -2, 2)
    }
    if MatSet(Mat, "detail", Data) then
        RegisterMatMod("detail", Name, {
            Name      = Name,
            Mat       = Mat,
            UntilTime = Now + PickMaterialKeepDuration(Rng)
        })
    end
end

local function SpawnWorldUvGlitch(Now, Rng)
    local Mat = PickWorldMat(Rng)
    if not Mat then return end
    local Name = Mat:GetName()
    local Data = {
        Name      = Name,
        Mat       = Mat,
        Kind      = UvKinds[RngInt(Rng, 1, #UvKinds)],
        StartTime = Now,
        Vx        = RngRange(Rng, -1.5, 1.5),
        Vy        = RngRange(Rng, -1.5, 1.5),
        Sx        = 2 ^ RngRange(Rng, -2, 2),
        Sy        = 2 ^ RngRange(Rng, -2, 2),
        UntilTime = Now + PickMaterialKeepDuration(Rng)
    }
    if ApplyUvTransform(Mat, Data, G.Strength, Now) then
        RegisterMatMod("tf", Name, Data)
    end
end

local function SpawnWorldColorGlitch(Now, Rng)
    local Mat = PickWorldMat(Rng)
    if not Mat then return end
    local Name = Mat:GetName()
    if MatSet(Mat, "color", MakeRandomTint(Rng)) then
        RegisterMatMod("color", Name, {
            Name      = Name,
            Mat       = Mat,
            UntilTime = Now + PickMaterialKeepDuration(Rng)
        })
    end
end

local function SpawnWorldFlagsGlitch(Now, Rng)
    local Mat = PickWorldMat(Rng)
    if not Mat then return end
    local Name = Mat:GetName()
    local Flag = WorldFlags[RngInt(Rng, 1, #WorldFlags)]
    local Cur  = Mat:GetInt("$flags") or 0
    if MatSet(Mat, "flags", bit.bor(Cur, Flag)) then
        RegisterMatMod("flags", Name, {
            Name      = Name,
            Mat       = Mat,
            UntilTime = Now + PickMaterialKeepDuration(Rng)
        })
    end
end

local function ApplyLongMaterials(Now)
    local Rng = NewRng(MakeSeed(G.BaseSeed, 303))

    local TexCount    = RngInt(Rng, 4, 7)
    local ModelCount  = RngInt(Rng, 2, 5)
    local UvCount     = RngInt(Rng, 3, 6)
    local ColorCount  = RngInt(Rng, 3, 6)
    local FlagCount   = RngInt(Rng, 1, 3)
    local DetailCount = RngInt(Rng, 2, 4)

    for i = 1, TexCount do SpawnWorldTexGlitch(Now, Rng) end
    for i = 1, ModelCount do SpawnModelTexGlitch(Now, Rng) end
    for i = 1, UvCount do SpawnWorldUvGlitch(Now, Rng) end
    for i = 1, ColorCount do SpawnWorldColorGlitch(Now, Rng) end
    for i = 1, FlagCount do SpawnWorldFlagsGlitch(Now, Rng) end
    for i = 1, DetailCount do SpawnWorldDetailGlitch(Now, Rng) end
end

local LastMatTick = -1

local function UpdateLongMaterials(Now)
    local Elapsed = math.max(0, Now - G.StartTime)
    local MatTick = math.floor(Elapsed / 0.05)
    local DoStep  = MatTick ~= LastMatTick

    local StepRng = nil
    if DoStep then
        LastMatTick = MatTick
        StepRng = NewRng(MakeSeed(G.BaseSeed, 1, MatTick))
    end

    local TexList = G.MatModLists.tex
    for i = #TexList, 1, -1 do
        local Data = TexList[i]
        if Now >= Data.UntilTime then
            if MatRestore(Data.Name, "tex") then
                RemoveMatModAt("tex", i)
            end
        elseif G.Active and DoStep and RngNext(StepRng) < 0.20 then
            MatSet(Data.Mat, "tex", PickCorruptTex(StepRng))
        end
    end

    local ColorList = G.MatModLists.color
    for i = #ColorList, 1, -1 do
        local Data = ColorList[i]
        if Now >= Data.UntilTime then
            if MatRestore(Data.Name, "color") then
                RemoveMatModAt("color", i)
            end
        elseif G.Active and DoStep and RngNext(StepRng) < 0.25 then
            MatSet(Data.Mat, "color", MakeRandomTint(StepRng))
        end
    end

    local TfList = G.MatModLists.tf
    for i = #TfList, 1, -1 do
        local Data = TfList[i]
        if Now >= Data.UntilTime then
            if MatRestore(Data.Name, "tf") then
                RemoveMatModAt("tf", i)
            end
        else
            ApplyUvTransform(Data.Mat, Data, G.Strength, Now)
        end
    end

    local FlagList = G.MatModLists.flags
    for i = #FlagList, 1, -1 do
        local Data = FlagList[i]
        if Now >= Data.UntilTime then
            if MatRestore(Data.Name, "flags") then
                RemoveMatModAt("flags", i)
            end
        end
    end

    local DetailList = G.MatModLists.detail
    for i = #DetailList, 1, -1 do
        local Data = DetailList[i]
        if Now >= Data.UntilTime then
            if MatRestore(Data.Name, "detail") then
                RemoveMatModAt("detail", i)
            end
        elseif G.Active and DoStep and RngNext(StepRng) < 0.15 then
            local Mat = Data.Mat
            if Mat and not Mat:IsError() then
                local Name = Data.Name
                local Old  = G.SavedMats[Name]
                local Orig = Old and Old.Orig and Old.Orig.detail
                local Change = {
                    Tex    = PickDetailTex(StepRng),
                    Mode   = RngInt(StepRng, 0, 11),
                    Factor = RngRange(StepRng, 0.5, 2.5) * math.max(1, G.Strength),
                    Scale  = 2 ^ RngRange(StepRng, -2, 2)
                }
                if Orig and Orig.Tex then
                    MatSet(Mat, "detail", Change)
                end
            end
        end
    end

    if G.Active and DoStep then
        if RngNext(StepRng) < 0.25 then SpawnWorldTexGlitch(Now, StepRng) end
        if RngNext(StepRng) < 0.15 then SpawnModelTexGlitch(Now, StepRng) end
        if RngNext(StepRng) < 0.20 then SpawnWorldUvGlitch(Now, StepRng) end
        if RngNext(StepRng) < 0.20 then SpawnWorldColorGlitch(Now, StepRng) end
        if RngNext(StepRng) < 0.10 then SpawnWorldFlagsGlitch(Now, StepRng) end
        if RngNext(StepRng) < 0.15 then SpawnWorldDetailGlitch(Now, StepRng) end
    end
end

-- ----------------------------------------------------------------------
-- Глюки моделей и хуков
-- ----------------------------------------------------------------------

local ModelOverrideMats = {
    "models/debug/debugwhite",
    "models/wireframe",
    "debug/env_cubemap_model",
    "models/shiny"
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

    -- Всегда возвращаем материал, даже если GetMaterial() вернул nil —
    -- иначе на сущности навсегда останется glitch-материал.
    Ent:SetMaterial(Item.OldMat or "")
end

local function RestoreGlitchModels()
    for i = #G.GlitchModels, 1, -1 do
        RestoreSingleModel(G.GlitchModels[i])
        G.GlitchModels[i] = nil
    end
end

local function ApplyModelGlitches()
    local Rng = NewRng(MakeSeed(G.BaseSeed, 505))

    local Candidates = GetNearbyEntities(true)
    if #Candidates == 0 then return end

    local PickCount = math.min(#Candidates, RngInt(Rng, 2, 5))
    local Picked = {}

    for i = 1, PickCount do
        local Ent = nil
        for Try = 1, 8 do
            local Candidate = Candidates[RngInt(Rng, 1, #Candidates)]
            if Candidate ~= nil and not Picked[Candidate] then
                Ent = Candidate
                break
            end
        end
        if Ent == nil then break end
        Picked[Ent] = true

        local Kind = RngInt(Rng, 1, 4)

        local Item = {
            Ent         = Ent,
            OldOverride = Ent.RenderOverride,
            OldMat      = Ent:GetMaterial() or "",
            Hooked      = false
        }

        if Kind == 1 then
            local OverrideMat = CModels[RngInt(Rng, 1, RtCount)]
            Item.Hooked = true
            Ent.RenderOverride = function(Self, Flags)
                if OverrideMat ~= nil and not OverrideMat:IsError() then
                    render.ModelMaterialOverride(OverrideMat)
                end
                -- pcall гарантирует, что глобальный override будет снят,
                -- даже если DrawModel выбросит ошибку.
                pcall(Self.DrawModel, Self, Flags)
                render.ModelMaterialOverride()
            end
        elseif Kind == 2 then
            local Mat = Matrix()
            Mat:Scale(Vector(
                    math.max(0.1, 1 + RngRange(Rng, -0.6, 1.4) * G.Strength),
                    math.max(0.1, 1 + RngRange(Rng, -0.6, 1.4) * G.Strength),
                    math.max(0.1, 1 + RngRange(Rng, -0.6, 1.4) * G.Strength)
            ))
            Ent:EnableMatrix("RenderMultiply", Mat)
        elseif Kind == 3 then
            Ent:SetRenderOrigin(Ent:GetPos() + RngVector(Rng) * RngRange(Rng, 4, 22) * G.Strength)
            Ent:SetRenderAngles(Ent:GetAngles() + Angle(RngRange(Rng, -30, 30), RngRange(Rng, -50, 50), RngRange(Rng, -30, 30)) * G.Strength)
        else
            Ent:SetMaterial(ModelOverrideMats[RngInt(Rng, 1, #ModelOverrideMats)])
        end

        G.GlitchModels[#G.GlitchModels + 1] = Item
    end
end

-- ----------------------------------------------------------------------
-- Отладочный аудит и точечный запуск сбоев RenderGlitch
-- ----------------------------------------------------------------------

local DropKinds     = { "sky", "opaque", "players", "translucent", "viewmodel", "effects" }
local ScreenEffects = { "invert", "chroma", "slices", "solarize" }

-- Полностью изолированный расчет глобальных экранных эффектов
local function ApplyHookGlitches()
    local Rng = NewRng(MakeSeed(G.BaseSeed, 101))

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
    if RngNext(Rng) < 0.65 then
        G.DropKind = DropKinds[RngInt(Rng, 1, #DropKinds)]
    end

    -- 2. Освещение
    if RngNext(Rng) < 0.60 then
        G.LightMode = RngNext(Rng) < 0.50 and 1 or 2
    end

    -- 3. Экраны и пост-эффекты
    if RngNext(Rng) < 0.85 then
        G.ScreenEffect = ScreenEffects[RngInt(Rng, 1, #ScreenEffects)]
        local Col = HSVToColor(RngRange(Rng, 0, 360), 0.95, 1)
        G.ScreenTint = Color(Col.r, Col.g, Col.b, math.Clamp(math.floor(50 * G.Strength), 20, 140))
    end

    -- 4. Камера, тряска и FOV
    if RngNext(Rng) < 0.80 then
        G.ViewAngle = Angle(
                RngRange(Rng, -8, 8) * G.Strength,
                RngRange(Rng, -12, 12) * G.Strength,
                RngRange(Rng, -18, 18) * G.Strength
        )
        G.ViewOffset = RngVector(Rng) * RngRange(Rng, 6, 26) * G.Strength
        if RngNext(Rng) < 0.40 then
            G.FovMod = RngRange(Rng, -20, 25) * G.Strength
        end
    end

    -- 5. Туман
    if RngNext(Rng) < 0.45 then
        G.FogGlitch   = true
        G.FogDistance = RngRange(Rng, 150, 700)
        G.FogColor    = Vector(RngRange(Rng, 0, 1), RngRange(Rng, 0, 0.2), RngRange(Rng, 0, 0.2))
    end

    -- 6. Размытие движения
    if RngNext(Rng) < 0.50 then
        G.BlurStrength = RngRange(Rng, 0.05, 0.18) * G.Strength
    end

    -- 7. Поломка оружия/рук в руках
    if RngNext(Rng) < 0.60 then
        G.ViewModelBreak = RngInt(Rng, 1, 3)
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

    -- Снимаем глобальные override/матрицы, если аномалия закончилась
    -- посреди кадра — иначе битая текстура или искажение остаются навсегда.
    render.MaterialOverride(nil)
    render.ModelMaterialOverride()
    render.SetColorModulation(1, 1, 1)
    render.SetBlend(1)

    local Ply = LocalPlayer()
    if IsValid(Ply) then
        local VM = Ply:GetViewModel()
        if IsValid(VM) then
            VM:DisableMatrix("RenderMultiply")
        end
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
    local LocalNow   = CurTime()

    G.Active    = true
    -- Локальное время клиента, а не серверное: иначе при рассинхроне часов
    -- таймеры материалов/эффектов могут «зависнуть» навсегда.
    G.StartTime = LocalNow
    G.EndTime   = LocalNow + ClampedDur
    G.Strength  = math.Clamp(Strength, 0.2, 2.5)
    G.BaseSeed  = math.floor(tonumber(Seed) or 1)
    G.Origin    = Origin or Vector(0, 0, 0)

    LastMatTick = -1
    LastRtTick  = -1
    RtPainted   = false
    RtForceAll  = true

    -- Сначала строго синхронизируем экраны и камеру от Seed (100% одинаково для всех клиентов)
    ApplyHookGlitches()

    -- Затем применяем локальные модели и материалы в изолированных пространствах RNG
    ApplyModelGlitches()
    ApplyLongMaterials(LocalNow)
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
-- ХУКИ РЕНДЕРА
-- ----------------------------------------------------------------------

hook.Add("Think", "gmm_Anomaly_RenderGlitch_Think", function()
    local Now = CurTime()
    UpdateLongMaterials(Now)

    if G.Active and Now >= G.EndTime then
        G.StopPulse()
    end
end)

hook.Add("CalcView", "gmm_Anomaly_RenderGlitch_CalcView", function(Ply, Pos, Angles, FOV)
    if not G.Active then return end

    -- Берём базовый вид движка/гамемода (включая camera tool) и добавляем
    -- смещение/тряску к нему, ничего не заменяя.
    local Base = GAMEMODE:CalcView(Ply, Pos, Angles, FOV)

    if Base == nil then
        Base = { origin = Pos, angles = Angles, fov = FOV }
    end

    local View = {
        origin     = Vector(Base.origin or Pos),
        angles     = Angle(Base.angles or Angles),
        fov        = Base.fov or FOV,
        znear      = Base.znear,
        zfar       = Base.zfar,
        drawviewer = false
    }

    View.origin:Add(G.ViewOffset)
    View.angles:Add(G.ViewAngle)
    View.fov = View.fov + G.FovMod

    return View
end)

hook.Add("RenderScreenspaceEffects", "gmm_Anomaly_RenderGlitch_ScreenFX", function()
    if not G.Active then return end

    local W = ScrW()
    local H = ScrH()

    if G.ScreenTint ~= nil then
        surface.SetDrawColor(G.ScreenTint.r, G.ScreenTint.g, G.ScreenTint.b, G.ScreenTint.a)
        surface.DrawRect(0, 0, W, H)
    end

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
        surface.SetDrawColor(0, 0, 0, 90)
        local Slices = math.floor(G.Strength * 6)
        for i = 1, Slices do
            local Y = (CurTime() * 1400 * i) % H
            local SliceH = 4 + (i * 5)
            surface.DrawRect(0, Y, W, SliceH)
            surface.SetDrawColor(255, 0, 60, 60)
            surface.DrawRect(((i * 37) % 31) - 15, Y + SliceH, W, 2)
        end
    end
end)

hook.Add("PreRender", "gmm_Anomaly_RenderGlitch_PreRender", function()
    local Now = CurTime()

    if G.Active then
        local Elapsed = math.max(0, Now - G.StartTime)
        local RtTick  = math.floor(Elapsed / RtRefresh)

        if not RtPainted or RtForceAll then
            -- Стартовый набор RT-текстур детерминирован (Epoch = 0) и одинаков у всех клиентов.
            for i = 1, RtCount do
                PaintGlitchRT(i, 0)
            end
            RtPainted  = true
            RtForceAll = false
            LastRtTick = math.max(0, RtTick)
        elseif RtTick > LastRtTick then
            LastRtTick = RtTick
            local Rng = NewRng(MakeSeed(G.BaseSeed, 4, RtTick))
            local Idx = RngInt(Rng, 1, RtCount)
            PaintGlitchRT(Idx, RtTick)
        end
    elseif not RtPainted then
        for i = 1, RtCount do
            PaintGlitchRT(i, 0)
        end
        RtPainted = true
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

hook.Add("PreDrawViewModel", "gmm_Anomaly_RenderGlitch_PreVM", function(VM, Ply, Weapon)
    if not G.Active or G.ViewModelBreak == 0 then return end

    if G.ViewModelBreak == 1 then
        local Mat = Matrix()
        Mat:Scale(Vector(1.4, 0.2, 1.8))
        local Phase = CurTime() * 3.7
        Mat:SetAngles(Angle(math.sin(Phase) * 20, math.cos(Phase * 1.3) * 20, math.sin(Phase * 0.7) * 20))
        VM:EnableMatrix("RenderMultiply", Mat)
    elseif G.ViewModelBreak == 2 then
        local PickRng = NewRng(MakeSeed(G.BaseSeed, 606, math.floor(CurTime() * 10)))
        local OverrideMat = CModels[RngInt(PickRng, 1, RtCount)]
        if OverrideMat and not OverrideMat:IsError() then
            render.MaterialOverride(OverrideMat)
        end
    elseif G.ViewModelBreak == 3 then
        return true
    end
end)

hook.Add("PostDrawViewModel", "gmm_Anomaly_RenderGlitch_PostVM", function(VM)
    -- Снимаем состояние всегда: если аномалия выключилась между
    -- PreDrawViewModel и PostDrawViewModel, override иначе останется навсегда.
    if IsValid(VM) then
        VM:DisableMatrix("RenderMultiply")
    end
    render.MaterialOverride(nil)
end)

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

hook.Add("GetMotionBlurValues", "gmm_Anomaly_RenderGlitch_MotionBlur", function(H, V, F, R)
    if not G.Active or G.BlurStrength <= 0 then return end
    local T = CurTime() * 8
    return G.BlurStrength * math.sin(T), G.BlurStrength * math.cos(T * 1.3), F, R + G.BlurStrength * 0.5
end)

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

hook.Add("ShutDown", "gmm_Anomaly_RenderGlitch_ShutDown", function()
    G.StopAll()
end)

-- При очистке карты (cleanup) аномалия RenderGlitch должна полностью
-- исчезнуть: сбрасываем тряску, экранные эффекты, туман и материалы.
hook.Add("PostCleanupMap", "gmm_Anomaly_RenderGlitch_Cleanup", function()
    G.StopAll()
end)

-- ----------------------------------------------------------------------
-- Рендер аномалии магнит
-- ----------------------------------------------------------------------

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

                local Life     = (CurrentTime - Magnet.Born) / Magnet.Duration
                local FadeIn   = math.Clamp(Life / 0.1, 0, 1)
                local FadeOut  = math.Clamp((1 - Life) / 0.15, 0, 1)
                local Envelope = FadeIn * FadeOut

                local PulseSpeed = 4 + Power * 5
                local Pulse      = math.sin(CurrentTime * PulseSpeed) * (0.1 + Power * 0.12) + 1.0
                local Scale      = (0.55 + Power * 0.9) * Envelope
                local Bright     = (0.45 + Power * 0.55) * Envelope

                local CoreColor = IsAttract and Color(60, 160, 255, 240 * Bright) or Color(255, 90, 40, 240 * Bright)
                local RingColor = IsAttract and Color(120, 200, 255, 140 * Bright) or Color(255, 140, 60, 140 * Bright)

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

                render.SetMaterial(GlowMaterial)
                local CoreSize = (55 + Power * 70) * Pulse * Envelope
                render.DrawSprite(Pos, CoreSize, CoreSize, CoreColor)
                render.DrawSprite(Pos, CoreSize * 2, CoreSize * 2, Color(CoreColor.r, CoreColor.g, CoreColor.b, 50 * Bright))
                if Power > 0.55 then
                    render.DrawSprite(Pos, CoreSize * 3.2, CoreSize * 3.2, Color(CoreColor.r, CoreColor.g, CoreColor.b, 28 * Bright))
                end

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

            Group = ColorGroups[Key]
            Group.List[#Group.List + 1] = Ent
        end
    end

    for _, Group in pairs(ColorGroups) do
        if #Group.List > 0 then
            halo.Add(Group.List, Group.Color, 2, 2, 1, true, false)
        end
    end
end)