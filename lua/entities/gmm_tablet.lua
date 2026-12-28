AddCSLuaFile()

ENT.Type      = "anim"
ENT.Base      = "base_anim"
ENT.PrintName = "I-N-F-O-T-A-S-K"
ENT.Author    = "Woowz11"
ENT.Category  = "GMM"
ENT.Spawnable = GMM.Func.DoEntitiesUnlock()

ENT.Information = "Каменная пластина, которая помнит чужие мысли и не всегда показывает их одинаково.\n" ..
        "Пока её тайна не открыта, на ней видна лишь обычная невнятная надпись; но тот, кто уже допущен,\n" ..
        "читает строки, что бегут по камню, будто их кто-то торопливо писал в ночи.\n\n" ..
        "Обычно буквы у неё спокойные и зелёные. Иногда табличка синеет и начинает выбирать слова сама,\n" ..
        "иногда краснеет от чужого гнева, а в редких случаях смешивает несколько посланий в одно.\n" ..
        "Говорят, красные таблички хранят не случайные строки, а то, что кто-то очень старался спрятать;\n" ..
        "а если взять табличку нечестным путём, она покажет лишь насмешку вместо текста.\n\n" ..
        "Встречаются среди них и те, что помнят автора карты лучше самих игроков. Их лучше искать там,\n" ..
        "куда не ставят декорации, - и не рассказывать потом, что именно они сказали."

local TabletClass = string.match(ENT.Folder or "", "[^/]+$") or "gmm_tablet"
local TabletBaseMaterial = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/model/tablet_base"

function ENT:SetupDataTables()
    self:NetworkVar("Int" , 0, "TextID")
    self:NetworkVar("Bool", 0, "TextRare")
    self:NetworkVar("Bool", 1, "TextRandom")
    self:NetworkVar("Bool", 2, "TextMix")
    self:NetworkVar("Int" , 1, "MixSeed")
end

function ENT:Initialize()
    self:SetModel("models/hunter/plates/plate05x05.mdl")
    self:SetMaterial(TabletBaseMaterial)

    self:PhysicsInit(SOLID_VPHYSICS)
    self:SetMoveType(MOVETYPE_VPHYSICS)
    self:SetSolid(SOLID_VPHYSICS)

    local PhysicsObject = self:GetPhysicsObject()
    if IsValid(PhysicsObject) then
        PhysicsObject:Wake()
        PhysicsObject:SetMaterial("rock")
        PhysicsObject:SetMass(20)
    end

    self.PhysgunDisabled = false

    -- Thin plate model triggers IsStuck after anomaly spawn → frozen.
    -- PlaceEntity sets PhysgunDisabled=true AFTER Spawn, overriding us.
    -- Timer re-enables motion and resets physgun after PlaceEntity finishes.
    if SERVER then
        timer.Simple(0.05, function()
            if not IsValid(self) then return end
            self.PhysgunDisabled = false
            local Phys = self:GetPhysicsObject()
            if IsValid(Phys) then
                Phys:EnableMotion(true)
                Phys:Wake()
            end
        end)
    end

    if SERVER then
        self:SetUseType(SIMPLE_USE)

        if self.IsCheatTablet then
            self:SetTextRare(true)
            self:SetTextRandom(false)
            self:SetTextMix(false)
            self:SetTextID(-1)
            self:SetMixSeed(0)
            return
        end

        local IsRare = self.m_PlayerCreator == nil and math.random() > 0.975
        self:SetTextRare(IsRare)

        local IsRandom = math.random() > 0.95
        self:SetTextRandom(IsRandom)

        local Pool = IsRare and GMM.Data.Tablet.Rare or GMM.Data.Tablet.Common

        self:SetTextID(math.random(1, #Pool))
        self:SetTextMix(math.random() < 0.02)
        self:SetMixSeed(math.random(1, 2147483646))
    end
end

if SERVER then
    concommand.Add("gmm_help_me_with_document_4", function(Ply)
        if not IsValid(Ply) then return end

        local Trace = Ply:GetEyeTrace()
        local SpawnPos = Trace.HitPos + Trace.HitNormal * 8
        local SpawnAng = Angle(0, Ply:EyeAngles().y + 180, 0)

        local Ent = ents.Create(TabletClass)
        if not IsValid(Ent) then return end

        Ent.IsCheatTablet   = true
        Ent.m_PlayerCreator = Ply

        Ent:SetPos(SpawnPos)
        Ent:SetAngles(SpawnAng)
        Ent:Spawn()
        Ent:Activate()

        undo.Create("Rare Tablet")
        undo.AddEntity(Ent)
        undo.SetPlayer(Ply)
        undo.Finish()
    end)

    local function RestoreTabletMaterial(Ply, Ent)
        if IsValid(Ent) and Ent:GetClass() == TabletClass then
            Ent:SetMaterial(TabletBaseMaterial)
        end
    end

    hook.Add("PhysgunPickup", "gmm_tablet_material", RestoreTabletMaterial)
    hook.Add("GravGunOnPickedUp", "gmm_tablet_material", RestoreTabletMaterial)
    hook.Add("OnPlayerPhysicsPickup", "gmm_tablet_material", RestoreTabletMaterial)
end

local RandomDelay = 0.01
local IdleDelay   = 1

function ENT:Think()
    local Now = CurTime()

    if not self:GetTextRandom() or self:GetTextID() == -1 then
        self:NextThink(Now + IdleDelay)
        return true
    end

    local Pool = GMM.Data.Tablet.Common
    if self:GetTextRare() then Pool = GMM.Data.Tablet.Rare end

    local Count = Pool ~= nil and #Pool or 0

    if Count > 0 then
        self:SetTextID(math.random(1, Count))
    end

    self:NextThink(Now + RandomDelay)
    return true
end

function ENT:Use(Activator, Caller)
    if not IsValid(Activator) then return end
    if not Activator:IsPlayer() then return end

    Activator:PickupObject(self)
    self:SetMaterial(TabletBaseMaterial)
end

if CLIENT then
    local TabletMaterial = Material("woowz_map/gm_garrymod_map_by_woowz_map_garry_game/model/tablet")

    local LookDist         = 200
    local LookDistSqr      = LookDist * LookDist
    local TopSign          = -1
    local QuadHalf         = 23.8 / 2
    local QuadLift         = 1.6
    local HoloSlot         = 0.08
    local HoloOffChance    = 0.015
    local HoloGlitchChance = 0.04
    local HoloJitter       = 1.2
    local HoloStretch      = 0.3
    local HoloFlicker      = 0.06
    local HoloNoise        = 0.15

    local HoloTint = Vector()

    local function Hash(Value)
        local Result = math.sin(Value * 12.9898) * 43758.5453
        return Result - math.floor(Result)
    end

    local QuadA = Vector()
    local QuadB = Vector()
    local QuadC = Vector()
    local QuadD = Vector()

    local function SetVec(Vec, X, Y, Z)
        Vec.x = X
        Vec.y = Y
        Vec.z = Z
    end

    local Margin     = 25
    local Padding    = 20
    local LineHeight = 24
    local BoxW       = 400
    local TextW      = BoxW - Margin * 2

    local LineSpeed = 100
    local LinePause = 0.8

    local MixPartsMin   = 2
    local MixPartsMax   = 4
    local MixRareChance = 4

    local MixGain = 1.6

    local LockedText = "Обычная не примечательная каменная табличка. С не понятным текстом."
    local CheatText  = "Ах ты жулик!!! ты заспавнил эту табличку! ты не узнаешь ничего!"

    local ColorNormal     = Color(0,   255, 0  )
    local ColorRare       = Color(255, 0,   0  )
    local ColorRandom     = Color(0,   0,   255)
    local ColorRandomRare = Color(255, 0,   255)
    local ColorLocked     = Color(255, 255, 0  )

    local ColorMixNormal     = Color(255, 255, 255)
    local ColorMixRare       = Color(255, 150, 200)
    local ColorMixRandom     = Color(140, 210, 255)
    local ColorMixRandomRare = Color(220, 170, 255)

    local ColorTemp  = Color(255, 255, 255, 255)
    local ColorWhite = Color(255, 255, 255, 255)

    local TintNormal     = Vector(0, 1, 0)
    local TintRare       = Vector(1, 0, 0)
    local TintRandom     = Vector(0, 0, 1)
    local TintRandomRare = Vector(1, 0, 1)
    local TintLocked     = Vector(1, 1, 0)

    local TintMixNormal     = Vector(1.00 * MixGain, 1.00 * MixGain, 1.00 * MixGain)
    local TintMixRare       = Vector(1.00 * MixGain, 0.59 * MixGain, 0.78 * MixGain)
    local TintMixRandom     = Vector(0.55 * MixGain, 0.82 * MixGain, 1.00 * MixGain)
    local TintMixRandomRare = Vector(0.86 * MixGain, 0.67 * MixGain, 1.00 * MixGain)

    local EmptyPool = {}

    local LerpAlpha    = 0
    local DisplayColor = ColorNormal
    local HeaderText   = ""
    local Lines        = {}
    local Widths       = {}

    local CacheId       = nil
    local CacheRare     = nil
    local CacheRandom   = nil
    local CacheMix      = nil
    local CacheSeed     = nil
    local CacheUnlocked = nil

    surface.CreateFont("gmm_TabletFont", {
        font     = "Arial",
        size     = 22,
        weight   = 800,
        extended = true
    })

    local function SetColor(Col, R, G, B, A)
        Col.r = R
        Col.g = G
        Col.b = B
        Col.a = A
        return Col
    end

    -- ----------------------------------------------------------------------
    -- Цвета
    -- ----------------------------------------------------------------------

    local function GetTabletColor(IsRare, IsRandom, IsMix, Unlocked)
        if not Unlocked then return ColorLocked end

        if IsMix then
            if IsRandom then
                if IsRare then return ColorMixRandomRare end
                return ColorMixRandom
            end

            if IsRare then return ColorMixRare end

            return ColorMixNormal
        end

        if IsRandom then
            if IsRare then return ColorRandomRare end
            return ColorRandom
        end

        if IsRare then return ColorRare end

        return ColorNormal
    end

    local function GetTabletTint(IsRare, IsRandom, IsMix, Unlocked)
        if not Unlocked then return TintLocked end

        if IsMix then
            if IsRandom then
                if IsRare then return TintMixRandomRare end
                return TintMixRandom
            end

            if IsRare then return TintMixRare end

            return TintMixNormal
        end

        if IsRandom then
            if IsRare then return TintRandomRare end
            return TintRandom
        end

        if IsRare then return TintRare end

        return TintNormal
    end

    -- ----------------------------------------------------------------------
    -- Смешивание
    -- ----------------------------------------------------------------------

    local function MakeRng(Seed)
        local State = math.floor(math.abs(Seed)) % 2147483647
        if State == 0 then State = 1 end

        return function(Min, Max)
            State = (State * 48271) % 2147483647
            return Min + State % (Max - Min + 1)
        end
    end

    local function SplitChars(Text)
        local Chars = {}

        for Char in string.gmatch(Text, utf8.charpattern) do
            Chars[#Chars + 1] = Char
        end

        return Chars
    end

    local function SplitWords(Text)
        local Words = {}

        for Word in string.gmatch(Text, "%S+") do
            Words[#Words + 1] = Word
        end

        return Words
    end

    local function SplitLines(Text)
        return string.Explode("\n", Text)
    end

    local function MixInterleave(Lists, Separator)
        local Longest = 0
        for i = 1, #Lists do
            if #Lists[i] > Longest then Longest = #Lists[i] end
        end

        local Result = {}

        for Index = 1, Longest do
            for i = 1, #Lists do
                local Item = Lists[i][Index]
                if Item ~= nil then Result[#Result + 1] = Item end
            end
        end

        return table.concat(Result, Separator)
    end

    local function MixSlices(Texts)
        local Count  = #Texts
        local Result = {}

        for i = 1, Count do
            local Words = SplitWords(Texts[i])
            local From  = math.floor((i - 1) / Count * #Words) + 1
            local To    = math.floor(i / Count * #Words)

            for Index = From, To do
                Result[#Result + 1] = Words[Index]
            end
        end

        return table.concat(Result, " ")
    end

    local function MixOverlay(Texts, Rng)
        local Lists   = {}
        local Longest = 0

        for i = 1, #Texts do
            Lists[i] = SplitChars(Texts[i])
            if #Lists[i] > Longest then Longest = #Lists[i] end
        end

        local Count  = #Lists
        local Result = {}

        for Index = 1, Longest do
            local Pick = Rng(1, Count)

            for Step = 0, Count - 1 do
                local Char = Lists[(Pick - 1 + Step) % Count + 1][Index]

                if Char ~= nil then
                    Result[#Result + 1] = Char
                    break
                end
            end
        end

        return table.concat(Result)
    end

    local MixMethods = {
        function(Texts, Rng)
            return MixSlices(Texts)
        end,

        function(Texts, Rng)
            local Lists = {}
            for i = 1, #Texts do Lists[i] = SplitWords(Texts[i]) end
            return MixInterleave(Lists, " ")
        end,

        function(Texts, Rng)
            local Lists = {}
            for i = 1, #Texts do Lists[i] = SplitChars(Texts[i]) end
            return MixInterleave(Lists, "")
        end,

        function(Texts, Rng)
            local Lists = {}
            for i = 1, #Texts do Lists[i] = SplitLines(Texts[i]) end
            return MixInterleave(Lists, "\n")
        end,

        function(Texts, Rng)
            return MixOverlay(Texts, Rng)
        end
    }

    local function GetPool(IsRare)
        local Pool = GMM.Data.Tablet.Common
        if IsRare then Pool = GMM.Data.Tablet.Rare end
        if Pool == nil then return EmptyPool end
        return Pool
    end

    local function GetPartText(Id, IsRare, Nick)
        local Text = GetPool(IsRare)[Id] or ("[INVALID TEXT ID (" .. tostring(Id) .. " | " .. tostring(IsRare) .. ")]")

        Text = string.gsub(Text, "@user", function() return Nick end)
        Text = string.gsub(Text, "@id",   function() return tostring(Id) end)

        return Text
    end

    local function BuildMixed(Id, IsRare, Seed, Nick)
        local Rng   = MakeRng(Seed)
        local Count = Rng(MixPartsMin, MixPartsMax)

        local Ids   = {Id}
        local Texts = {GetPartText(Id, IsRare, Nick)}

        for i = 2, Count do
            local RareRoll = Rng(1, MixRareChance)
            local PickRoll = Rng(1, 1000000)

            local PartRare = RareRoll == 1 and #GetPool(true) > 0
            local Pool     = GetPool(PartRare)
            local PartId   = PickRoll % math.max(#Pool, 1) + 1

            Ids  [i] = PartId
            Texts[i] = GetPartText(PartId, PartRare, Nick)
        end

        local Method = Rng(1, #MixMethods)

        return table.concat(Ids, "+"), MixMethods[Method](Texts, Rng)
    end

    -- ----------------------------------------------------------------------
    -- Текст и отрисовка
    -- ----------------------------------------------------------------------

    local function BuildLines(Text)
        Lines  = {}
        Widths = {}

        surface.SetFont("gmm_TabletFont")

        local RawParagraphs = string.Explode("\n", Text)
        for _, Paragraph in ipairs(RawParagraphs) do
            local Trimmed = string.Trim(Paragraph)
            if Trimmed == "" then
                Lines [#Lines + 1] = ""
                Widths[#Widths + 1] = 0
            else
                local Current = ""
                for _, Word in ipairs(string.Explode(" ", Paragraph)) do
                    if Word ~= "" then
                        local Test = Current == "" and Word or (Current .. " " .. Word)
                        if Current ~= "" and surface.GetTextSize(Test) > TextW then
                            Lines [#Lines + 1] = Current
                            Widths[#Widths + 1] = surface.GetTextSize(Current)
                            Current = Word
                        else
                            Current = Test
                        end
                    end
                end

                if Current ~= "" then
                    Lines [#Lines + 1] = Current
                    Widths[#Widths + 1] = surface.GetTextSize(Current)
                end
            end
        end

        -- Защита от пустых табличек: если строк 0, добавляем одну пустую
        if #Lines == 0 then
            Lines[1]  = "..."
            Widths[1] = surface.GetTextSize("...")
        end
    end

    local function UpdateTarget(Ent, Ply)
        local Id       = Ent:GetTextID()
        local IsCheat  = Id == -1
        local Unlocked = IsCheat or GMM.Func.DoEntitiesUnlock()
        local IsRare   = Ent.GetTextRare   ~= nil and Ent:GetTextRare()   or false
        local IsRandom = Ent.GetTextRandom ~= nil and Ent:GetTextRandom() or false
        local IsMix    = Ent.GetTextMix    ~= nil and Ent:GetTextMix()    or false
        local Seed     = Ent.GetMixSeed    ~= nil and Ent:GetMixSeed()    or 0

        if IsCheat then
            DisplayColor = ColorRare
        else
            DisplayColor = GetTabletColor(IsRare, IsRandom, IsMix, Unlocked)
        end

        if Id == CacheId and IsRare == CacheRare and IsRandom == CacheRandom and IsMix == CacheMix and Seed == CacheSeed and Unlocked == CacheUnlocked then return end

        CacheId       = Id
        CacheRare     = IsRare
        CacheRandom   = IsRandom
        CacheMix      = IsMix
        CacheSeed     = Seed
        CacheUnlocked = Unlocked

        local Nick   = Ply:Nick()
        local Header = tostring(Id)
        local Text   = LockedText

        if IsCheat then
            Header = "???"
            Text   = CheatText
        elseif Unlocked then
            if IsMix then
                Header, Text = BuildMixed(Id, IsRare, Seed, Nick)
            else
                Text = GetPartText(Id, IsRare, Nick)
            end
        end

        HeaderText = Header .. ":"
        BuildLines(Text)
    end

    local function DrawLine(Text, X, Y, LineW, Index, Alpha)
        SetColor(ColorTemp, 255, 255, 255, 255 * Alpha)

        if LineW <= TextW then
            draw.SimpleText(Text, "gmm_TabletFont", X, Y, ColorTemp)
            return
        end

        local Overflow = LineW - TextW
        local Travel   = Overflow / LineSpeed
        local Cycle    = Travel * 2 + LinePause * 2
        local Time     = (CurTime() + Index * 0.7) % Cycle
        local Offset   = 0

        if Time < LinePause then
            Offset = 0
        elseif Time < LinePause + Travel then
            Offset = (Time - LinePause) * LineSpeed
        elseif Time < LinePause * 2 + Travel then
            Offset = Overflow
        else
            Offset = Overflow - (Time - LinePause * 2 - Travel) * LineSpeed
        end

        Offset = math.Clamp(Offset, 0, Overflow)

        render.SetScissorRect(X, Y - 2, X + TextW, Y + LineHeight, true)
        draw.SimpleText(Text, "gmm_TabletFont", X - Offset, Y, ColorTemp)
        render.SetScissorRect(0, 0, 0, 0, false)

        local Pulse = 0.5 + 0.5 * math.sin(CurTime() * 4 + Index)

        surface.SetDrawColor(DisplayColor.r, DisplayColor.g, DisplayColor.b, (60 + 40 * Pulse) * Alpha)
        surface.DrawRect(X + TextW - 2, Y + 2, 2, LineHeight - 4)
    end

    local function DrawPanel(Alpha)
        local Count = #Lines
        if Count == 0 then return end

        local BoxH = 60 + Count * LineHeight
        local X    = math.floor(ScrW() - (BoxW + Padding) * Alpha)
        local Y    = math.floor(ScrH() / 2 - BoxH / 2)

        surface.SetDrawColor(0, 0, 0, 230 * Alpha)
        surface.DrawRect(X, Y, BoxW, BoxH)

        surface.SetDrawColor(DisplayColor.r, DisplayColor.g, DisplayColor.b, 255 * Alpha)
        surface.DrawRect(X, Y, 5, BoxH)

        SetColor(ColorTemp, DisplayColor.r, DisplayColor.g, DisplayColor.b, 255 * Alpha)
        draw.SimpleText(HeaderText, "gmm_TabletFont", X + Margin, Y + 15, ColorTemp)

        for i = 1, Count do
            DrawLine(Lines[i], X + Margin, Y + 45 + (i - 1) * LineHeight, Widths[i], i, Alpha)
        end
    end

    hook.Add("HUDPaint", "gmm_Tablet_GUI", function()
        local Ply = LocalPlayer()
        if not IsValid(Ply) then return end

        local Trace  = Ply:GetEyeTrace()
        local Ent    = Trace.Entity
        local Target = IsValid(Ent) and Ent.GetTextID ~= nil and Trace.HitPos:DistToSqr(Trace.StartPos) < LookDistSqr

        local Delta = math.min(FrameTime() * 10, 1)

        if Target then
            UpdateTarget(Ent, Ply)
            LerpAlpha = Lerp(Delta, LerpAlpha, 1)
        else
            LerpAlpha = Lerp(Delta, LerpAlpha, 0)
        end

        if LerpAlpha <= 0.001 then return end

        DrawPanel(LerpAlpha)
    end)

    function ENT:Draw()
        if self:GetMaterial() ~= TabletBaseMaterial then
            self:SetMaterial(TabletBaseMaterial)
        end
        self:DrawModel()

        local IsCheat  = self.GetTextID     ~= nil and self:GetTextID() == -1
        local IsRare   = self.GetTextRare   ~= nil and self:GetTextRare()
        local IsRandom = self.GetTextRandom ~= nil and self:GetTextRandom()
        local IsMix    = self.GetTextMix    ~= nil and self:GetTextMix()

        local Now  = CurTime()
        local Seed = self:EntIndex() * 7.13
        local Slot = math.floor(Now / HoloSlot)
        local Roll = Hash(Slot + Seed)

        if Roll < HoloOffChance then return end

        local Glitch  = Roll < HoloOffChance + HoloGlitchChance
        local Bright  = 1 + math.sin(Now * 37 + Seed) * HoloFlicker - Hash(math.floor(Now * 30) + Seed) * HoloNoise
        local Shift   = 0
        local Lift    = 0
        local Stretch = 1

        if Glitch then
            Bright  = 0.4 + Hash(Slot * 3.7 + Seed) * 0.8
            Shift   = (Hash(Slot * 1.7 + Seed) - 0.5) * 2 * HoloJitter
            Lift    = (Hash(Slot * 5.3 + Seed) - 0.5) * HoloJitter * 0.5
            Stretch = 1 + (Hash(Slot * 2.3 + Seed) - 0.5) * HoloStretch
        end

        local Tint = IsCheat and TintRare or GetTabletTint(IsRare, IsRandom, IsMix, GMM.Func.DoEntitiesUnlock())

        HoloTint.x = Tint.x * Bright
        HoloTint.y = Tint.y * Bright
        HoloTint.z = Tint.z * Bright

        TabletMaterial:SetVector("$selfillumtint", HoloTint)

        local Normal = self:GetUp()
        local Nx     = Normal.x
        local Ny     = Normal.y
        local Nz     = Normal.z

        local Origin = self:GetPos()
        local Px     = Origin.x + Nx * QuadLift
        local Py     = Origin.y + Ny * QuadLift
        local Pz     = Origin.z + Nz * QuadLift

        local Eye = EyePos()
        local Dx  = Eye.x - Px
        local Dy  = Eye.y - Py
        local Dz  = Eye.z - Pz
        local Dot = Dx * Nx + Dy * Ny + Dz * Nz

        local Tx  = Dx - Nx * Dot
        local Ty  = Dy - Ny * Dot
        local Tz  = Dz - Nz * Dot
        local Len = math.sqrt(Tx * Tx + Ty * Ty + Tz * Tz)

        if Len < 0.001 then
            local Forward = self:GetForward()

            Tx = Forward.x
            Ty = Forward.y
            Tz = Forward.z
        else
            local Inv = TopSign / Len

            Tx = Tx * Inv
            Ty = Ty * Inv
            Tz = Tz * Inv
        end

        local Rx = Ty * Nz - Tz * Ny
        local Ry = Tz * Nx - Tx * Nz
        local Rz = Tx * Ny - Ty * Nx

        Px = Px + Rx * Shift + Tx * Lift
        Py = Py + Ry * Shift + Ty * Lift
        Pz = Pz + Rz * Shift + Tz * Lift

        local Ux = Tx * QuadHalf
        local Uy = Ty * QuadHalf
        local Uz = Tz * QuadHalf

        local Sx = Rx * QuadHalf * Stretch
        local Sy = Ry * QuadHalf * Stretch
        local Sz = Rz * QuadHalf * Stretch

        SetVec(QuadA, Px + Ux - Sx, Py + Uy - Sy, Pz + Uz - Sz)
        SetVec(QuadB, Px + Ux + Sx, Py + Uy + Sy, Pz + Uz + Sz)
        SetVec(QuadC, Px - Ux + Sx, Py - Uy + Sy, Pz - Uz + Sz)
        SetVec(QuadD, Px - Ux - Sx, Py - Uy - Sy, Pz - Uz - Sz)

        render.SetMaterial(TabletMaterial)
        render.DrawQuad(QuadA, QuadB, QuadC, QuadD, ColorWhite)
    end
end