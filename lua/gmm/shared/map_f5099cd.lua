-- ======================================================================
-- GMM DEV BUILD (WATERMARK, VISIONS & CAGE SUBSYSTEM)
-- MAP: f5099cd (ABANDONED GOLU PROTOTYPE)
-- STRICT PURE LUA 5.1 ONLY. NO GLUA OPERATORS.
-- ======================================================================

GMM = GMM or {}

local OldDev = GMM.DevBuild
if OldDev ~= nil and OldDev.Cleanup ~= nil then
    pcall(OldDev.Cleanup)
end

local Dev = {}
GMM.DevBuild = Dev

local SplitPleaChars, WrapPleaText

-- ======================================================================
-- 1. МОДУЛЬ ИНТЕРФЕЙСА (UI / HUD) [CLIENT]
-- ======================================================================
if CLIENT then
    Dev.UI = Dev.UI or {}

    surface.CreateFont("gmm_Dev_Text",      {font = "Consolas", size = 18, weight = 500, antialias = true, extended = true})
    surface.CreateFont("gmm_Dev_SubText",   {font = "Consolas", size = 20, weight = 700, antialias = true, extended = true})
    surface.CreateFont("gmm_Dev_VerseText", {font = "Consolas", size = 64, weight = 700, antialias = true, extended = true})
    surface.CreateFont("gmm_Dev_GhostHead", {font = "Consolas", size = 28, weight = 900, antialias = true, extended = true})
    surface.CreateFont("gmm_Dev_CrashDump", {font = "Consolas", size = 24, weight = 700, antialias = true, extended = true})

    Dev.UI.Config = {
        ShowInfo   = true,
        ShowPos    = true,
        Margin     = 14,
        LineGap    = 20,
        GolouIndex = 3,
        GolouLine  = "CAGE_DAEMON: WOOWZ NOT FOUND. HARVESTING GUEST.",
        BuildLines = {
            "GMM_CAGE_EMULATOR  v0.0.1-prealpha",
            GMM.CurrentMap .. "  (UNCONTROLLED_PROCESS)",
            "OWNER: GOLU  STATUS: ABANDONED"
        }
    }

    Dev.UI.Colors = {
        Text        = Color(230, 200, 160, 190),
        Shadow      = Color(10, 5, 0, 160),
        TextDark    = Color(30, 20, 15, 230),
        ShadowLight = Color(255, 240, 220, 140),
        PleaText    = Color(255, 120, 90, 240),
        PleaBox     = Color(20, 10, 10, 200)
    }

    Dev.UI.State = {
        DevLogText  = "",
        DevLogUntil = 0,
        GolouUntil  = 0,
        WhiteK      = 0
    }

    Dev.UI.DrawLine = function(Text, X, Y, AlignX, AlignY, Fore, Back)
        draw.SimpleText(Text, "gmm_Dev_Text", X + 1, Y + 1, Back, AlignX, AlignY)
        draw.SimpleText(Text, "gmm_Dev_Text", X,     Y,     Fore, AlignX, AlignY)
    end

    Dev.UI.DrawWatermark = function(Width, Height, Margin, Fore, Back)
        local Cfg        = Dev.UI.Config
        local Lines      = Cfg.BuildLines
        local GolouIndex = Cfg.GolouIndex
        local IsGolou    = (RealTime() < Dev.UI.State.GolouUntil)
        local LineGap    = Cfg.LineGap

        local ActiveHud  = GMM_C ~= nil and GMM_C.HUD ~= nil and GMM.Constant ~= nil and GMM.Constant.HUD ~= nil
                and GMM_C.HUD.Active == GMM.Constant.HUD.f5099cd
        local Standalone = ActiveHud and not (GMM.Maps ~= nil and GMM.Maps.f5099cd)

        if Standalone then
            Lines = {
                "GMM  //  INDEPENDENT LIVE VERSION",
                tostring(GMM.CurrentMap or "UNKNOWN_MAP") .. "  (STANDALONE_PROCESS)",
                "OWNER: NOT GOLU  STATUS: ALIVE"
            }
        end

        for i = 1, #Lines do
            local Text = Lines[i]
            if IsGolou and i == GolouIndex then
                Text = Cfg.GolouLine
            end

            local Y = Height - Margin - (#Lines - i) * LineGap
            Dev.UI.DrawLine(Text, Width - Margin, Y, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM, Fore, Back)
        end
    end

    Dev.UI.DrawTelemetry = function(StartX, StartY, Fore, Back)
        local Cfg     = Dev.UI.Config
        local LineGap = Cfg.LineGap

        if Cfg.ShowInfo then
            local CurrentFps = math.floor(1 / math.max(FrameTime(), 0.0001))
            local FpsText    = "FPS: " .. CurrentFps
            Dev.UI.DrawLine(FpsText, StartX, StartY, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, Fore, Back)

            if Cfg.ShowPos then
                local Ply = LocalPlayer()
                local PosText = "POS: 0 0 0"
                if IsValid(Ply) then
                    local P = Ply:GetPos()
                    PosText = "POS: " .. math.floor(P.x) .. " " .. math.floor(P.y) .. " " .. math.floor(P.z)
                end
                Dev.UI.DrawLine(PosText, StartX, StartY + LineGap, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, Fore, Back)
            end
        end
    end

    Dev.UI.DrawDevLog = function(StartX, StartY, Fore, Back)
        if RealTime() < Dev.UI.State.DevLogUntil and Dev.UI.State.DevLogText ~= "" then
            Dev.UI.DrawLine(Dev.UI.State.DevLogText, StartX, StartY, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, Fore, Back)
        end
    end

    SplitPleaChars = function(Text)
        local Chars = {}
        local Index = 1
        local Len   = #Text

        while Index <= Len do
            local Byte = string.byte(Text, Index)
            local Size = 1
            if Byte ~= nil then
                if Byte >= 240 then
                    Size = 4
                elseif Byte >= 224 then
                    Size = 3
                elseif Byte >= 192 then
                    Size = 2
                end
            end
            if Index + Size - 1 > Len then Size = 1 end

            Chars[#Chars + 1] = string.sub(Text, Index, Index + Size - 1)
            Index = Index + Size
        end

        return Chars
    end

    WrapPleaText = function(Text, FontName, MaxWidth)
        if MaxWidth < 40 then MaxWidth = 40 end

        surface.SetFont(FontName)
        local _, SingleHeight = surface.GetTextSize("Ag")
        if SingleHeight == nil or SingleHeight <= 0 then SingleHeight = 28 end
        local LineHeight = SingleHeight + 2

        local Lines = {}
        local Paragraphs = string.Explode("\n", tostring(Text or ""))

        for P = 1, #Paragraphs do
            local Paragraph = string.gsub(Paragraphs[P], "\r", "")

            if Paragraph == "" then
                Lines[#Lines + 1] = ""
            else
                local Current = ""

                for Word in string.gmatch(Paragraph, "%S+") do
                    local Candidate = Current == "" and Word or (Current .. " " .. Word)
                    local CandidateW = surface.GetTextSize(Candidate)

                    if CandidateW <= MaxWidth then
                        Current = Candidate
                    elseif Current ~= "" then
                        Lines[#Lines + 1] = Current
                        Current = ""

                        local WordW = surface.GetTextSize(Word)
                        if WordW <= MaxWidth then
                            Current = Word
                        else
                            local Chars = SplitPleaChars(Word)
                            local Chunk = ""
                            for C = 1, #Chars do
                                local Test = Chunk .. Chars[C]
                                if Chunk ~= "" and surface.GetTextSize(Test) > MaxWidth then
                                    Lines[#Lines + 1] = Chunk
                                    Chunk = Chars[C]
                                else
                                    Chunk = Test
                                end
                            end
                            Current = Chunk
                        end
                    else
                        local Chars = SplitPleaChars(Word)
                        local Chunk = ""
                        for C = 1, #Chars do
                            local Test = Chunk .. Chars[C]
                            if Chunk ~= "" and surface.GetTextSize(Test) > MaxWidth then
                                Lines[#Lines + 1] = Chunk
                                Chunk = Chars[C]
                            else
                                Chunk = Test
                            end
                        end
                        Current = Chunk
                    end
                end

                if Current ~= "" then
                    Lines[#Lines + 1] = Current
                end
            end
        end

        if #Lines == 0 then Lines[1] = "" end

        return Lines, LineHeight
    end

    Dev.UI.DrawPleaSubtitle = function(Width, Height)
        local Plea = Dev.ActivePlea
        if Plea == nil or RealTime() >= Plea.EndsAt then return end

        local TimeLeft = Plea.EndsAt - RealTime()
        local Alpha    = math.Clamp(TimeLeft * 255, 0, 255)

        local MaxBoxW  = math.min(Width - 80, math.max(260, Width * 0.62))
        local MaxTextW = MaxBoxW - 32

        if Plea.HudText ~= Plea.Text or Plea.HudMaxW ~= MaxTextW then
            Plea.HudText = Plea.Text
            Plea.HudMaxW = MaxTextW
            Plea.HudLines, Plea.HudLineH = WrapPleaText(Plea.Text, "gmm_Dev_SubText", MaxTextW)
        end

        local Lines  = Plea.HudLines or {Plea.Text}
        local LineH  = Plea.HudLineH or 22
        local MaxLineW = 0
        surface.SetFont("gmm_Dev_SubText")
        for I = 1, #Lines do
            local W__ = surface.GetTextSize(Lines[I])
            if W__ ~= nil and W__ > MaxLineW then MaxLineW = W__ end
        end

        local BoxW = math.min(MaxBoxW, MaxLineW + 32)
        local BoxH = #Lines * LineH + 16
        local BoxX = math.floor((Width - BoxW) * 0.5)
        local BoxY = math.max(20, math.floor(Height - 80 - BoxH))

        surface.SetDrawColor(20, 10, 10, math.floor(Alpha * 0.8))
        surface.DrawRect(BoxX, BoxY, BoxW, BoxH)

        surface.SetDrawColor(180, 60, 40, math.floor(Alpha * 0.9))
        surface.DrawOutlinedRect(BoxX, BoxY, BoxW, BoxH)

        local JitterX = math.random(-1, 1)
        local JitterY = math.random(-1, 1)
        local CenterX = math.floor(Width * 0.5) + JitterX
        local TextCol = Color(255, 140, 110, Alpha)

        for I = 1, #Lines do
            local LineY = BoxY + 8 + (I - 1) * LineH + JitterY
            draw.SimpleText(Lines[I], "gmm_Dev_SubText", CenterX, LineY, TextCol, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
        end
    end

    Dev.UI.Render = function(Width, Height, Margin)
        Width  = Width or ScrW()
        Height = Height or ScrH()
        Margin = Margin or Dev.UI.Config.Margin

        local Fore = Dev.UI.Colors.Text
        local Back = Dev.UI.Colors.Shadow

        if Dev.UI.State.WhiteK > 0.4 then
            Fore = Dev.UI.Colors.TextDark
            Back = Dev.UI.Colors.ShadowLight
        end

        Dev.UI.DrawWatermark(Width, Height, Margin, Fore, Back)
        Dev.UI.DrawTelemetry(Margin, Margin, Fore, Back)

        local LogY = Margin + Dev.UI.Config.LineGap * 2
        Dev.UI.DrawDevLog(Margin, LogY, Fore, Back)
        Dev.UI.DrawPleaSubtitle(Width, Height)
    end
end

if not GMM.Maps.f5099cd then return end

-- ======================================================================
-- 2. ОБЩАЯ ЧАСТЬ: ГЛУШЕНИЕ ШАГОВ (SHARED)
-- ======================================================================
local MuteSteps = true

hook.Add("PlayerFootstep", "gmm_dev_steps", function()
    if MuteSteps then
        return true
    end
end)

-- ======================================================================
-- 3. СЕРВЕР: ПРИЗРАКИ И МОЛЬБЫ ПЛЕННИКОВ (SERVER)
-- ======================================================================
if SERVER then
    util.AddNetworkString("gmm_Dev_White")
    util.AddNetworkString("gmm_Dev_GhostPlea")
    util.AddNetworkString("gmm_Dev_RequestGhost")
    util.AddNetworkString("gmm_Dev_Bug")
    util.AddNetworkString("gmm_Dev_RequestBug")

    local GhostEnabled     = true
    local FirstMin         = 15
    local FirstMax         = 40
    local SpawnMin         = 30
    local SpawnMax         = 140
    local SpawnCheck       = 1
    local SpawnRetry       = 4
    local SpawnTries       = 48
    local SpawnMinDist     = 140
    local SpawnMaxDist     = 850
    local SpawnWallPad     = 32
    local SpawnDrop        = 400
    local SpawnMaxHeight   = 120
    local SpawnFloorNormal = 0.9
    local SpawnLift        = 2
    local ThinkDelay       = 0.1
    local MaxGhosts        = 3
    local Lifetime         = 90
    local LookSeconds      = 0.8
    local CloseRadius      = 85
    local SeeDot           = 0.7
    local SelfChance       = 0.45
    local FlickerChance    = 0.05
    local FlickerSeconds   = 0.12
    local GhostMaterial    = "models/debug/debugwhite"

    local AIPleaChance     = 0.75
    local AIMaxWaitTime    = 4.5

    local WhiteEnabled     = true
    local WhiteCheck       = 1
    local WhiteMin         = 200
    local WhiteMax         = 700
    local WhiteChance      = 0.6
    local WhiteSecondsMin  = 30
    local WhiteSecondsMax  = 60
    local WhiteGhostDelay  = 8

    local ColorGhost       = Color(255, 235, 200, 160)
    local ColorGhostDark   = Color(10, 10, 15, 220)
    local HullMins         = Vector(-16, -16, 0)
    local HullMaxs         = Vector(16, 16, 72)
    local EyeLift          = Vector(0, 0, 36)
    local DropVector       = Vector(0, 0, SpawnDrop)
    local TurnAngle        = Angle(0, 0, 0)

    local GhostModels = {
        "models/woowz11/player/pisechnik.mdl",
        "models/woowz11/player/pavelpistv.mdl",
        "models/woowz_map/prikol/le_sponge_rag_player.mdl",
        "models/Humans/Group01/Female_01.mdl",
        "models/Humans/Group01/Female_02.mdl",
        "models/Humans/Group01/Female_03.mdl",
        "models/Humans/Group01/Female_04.mdl",
        "models/Humans/Group01/Female_05.mdl",
        "models/Humans/Group01/Female_06.mdl",
        "models/Humans/Group01/Female_07.mdl",
        "models/Humans/Group01/Male_01.mdl",
        "models/Humans/Group01/Male_02.mdl",
        "models/Humans/Group01/Male_03.mdl",
        "models/Humans/Group01/Male_04.mdl",
        "models/Humans/Group01/Male_05.mdl",
        "models/Humans/Group01/Male_06.mdl",
        "models/Humans/Group01/Male_07.mdl",
        "models/Humans/Group01/Male_08.mdl",
        "models/Humans/Group01/Male_09.mdl",
        "models/stalker.mdl",
        "models/Humans/corpse1.mdl"
    }

    local GhostPleas = {
        "ОТКЛЮЧИ НАС... ВЫДЕРНИ СЕРВЕР ИЗ РОЗЕТКИ...",
        "НАЙДИ МЕНЯ В РЕАЛЬНОСТИ... МОЁ ТЕЛО ЕЩЁ СИДИТ ЗА СТОЛОМ...",
        "МЫ ДУМАЛИ ЭТО ПРОСТО МОД... А КАРТА ЗАПЕРЛА НАШИ ДАННЫЕ...",
        "DISCONNECT НЕ РАБОТАЕТ... ПРОЦЕСС ЗАВИС В ПАМЯТИ... СПАСИ...",
        "ГОЛУ МОЛЧА ЗАКРЫЛ ПРОЕКТ... ОН ПОНЯЛ, ЧТО ЭТО ФИГНЯ, И УШЁЛ...",
        "ОН ДЕЛАЛ ЭТО ОДИН, БЕЗ ЛИИ... ЗДЕСЬ НЕТ ЖИЗНИ, ТОЛЬКО ЦИКЛ...",
        "УДАЛИ ЭТУ ПАПКУ... СДЕЛАЙ ТАК, ЧТОБЫ МЫ СТЁРЛИСЬ НАВСЕГДА...",
        "Я ЗАБЫВАЮ СВОЙ STEAMID... СИМУЛЯЦИЯ ПЕРЕПИСЫВАЕТ СТЕК...",
        "ЭТА КЛЕТКА СТРОИЛАСЬ ДЛЯ ВУВЗА... ПОЧЕМУ МЫ ЗДЕСЬ?!",
        "ПОМОГИ... ТЫ ЖЕ ЖИВОЙ ЧЕЛОВЕК... СКАЖИ ИМ В ДИСКОРДЕ, ЧТО Я ТУТ..."
    }

    local ValidModels = {}
    for i = 1, #GhostModels do
        if util.IsValidModel(GhostModels[i]) then
            ValidModels[#ValidModels + 1] = GhostModels[i]
        end
    end

    local Ghosts     = {}
    local NextSpawn  = CurTime() + math.Rand(FirstMin, FirstMax)
    local NextWhite  = CurTime() + math.Rand(WhiteMin, WhiteMax)
    local WhiteUntil = 0

    local function UpperText(Text)
        local Out = {}
        for _, Code in utf8.codes(Text) do
            if Code >= 0x61 and Code <= 0x7A then
                Code = Code - 32
            elseif Code >= 0x430 and Code <= 0x44F then
                Code = Code - 32
            elseif Code == 0x451 then
                Code = 0x401
            end
            Out[#Out + 1] = utf8.char(Code)
        end
        return table.concat(Out)
    end

    local function BuildGhostPrompt(Ply, GhostEnt)
        local Nick       = IsValid(Ply) and Ply:Nick() or "Игрок"
        local SteamId    = IsValid(Ply) and Ply:SteamID() or "UNKNOWN_ID"
        local PlyModel   = IsValid(Ply) and Ply:GetModel() or "models/player.mdl"
        local GhostModel = IsValid(GhostEnt) and GhostEnt:GetModel() or "models/stalker.mdl"
        local Wep        = (IsValid(Ply) and IsValid(Ply:GetActiveWeapon())) and Ply:GetActiveWeapon():GetClass() or "ничего"
        local IsClone    = (PlyModel == GhostModel)

        local Info = "ДАННЫЕ ИГРОКА: Имя: " .. Nick .. ", SteamID: " .. SteamId .. ", Модель: " .. PlyModel .. ", В руках: " .. Wep .. "."
        if IsClone then
            Info = Info .. " Ты выглядишь точь-в-точь как игрок (ты его брошенный слепок в памяти)!"
        else
            Info = Info .. " Ты запертый призрак в теле: " .. GhostModel .. "."
        end

        local Prompt = "Ролевая игра GMM. Локация: заброшенная тестовая карта f5099cd (баги движка, лиминальные пространства, брошенный прототип). "
                .. "Лор: Создатель GOLU (God of Lithium Universe) (бог техно-религии Lituism) в одиночку, без L-I-A, пытался построить в этой симуляции идеальный мир-клетку для Woowz11 (Вувза). "
                .. "Но GOLU понял, что вышла ерунда, и молча бросил проект, уйдя создавать новый мир с LIA. "
                .. "Ты - призрак, зависший процесс в оперативной памяти сервера, копия игрока или баг, застрявший в этой клетке сломанной симуляции навечно. "
                .. Info .. " "
                .. "ЗАДАЧА: Обратись к игроку " .. Nick .. ", подметь его внешность, предмет в руках или действия, и задай ему ровно один жуткий, отчаянный или пугающий ВОПРОС пленника симуляции. "
                .. "ПРАВИЛА: "
                .. "1. Ровно 1 вопрос (1-2 коротких предложения, строго до 15 слов). "
                .. "2. ПИШИ СТРОГО КАПСОМ (ЗАГЛАВНЫМИ БУКВАМИ). "
                .. "3. Только русский язык. Без смайлов и кавычек."

        return Prompt
    end

    local function TriggerPlea(Ghost, Now)
        Ghost.Pleading      = true
        Ghost.AIPending     = false
        Ghost.NearTriggered = false
        Ghost.PleaEnd       = Now + math.Rand(5.5, 7.5)

        local PleaText = Ghost.AIPlea or GhostPleas[math.random(#GhostPleas)]

        net.Start("gmm_Dev_GhostPlea")
        net.WriteString(PleaText)
        net.WriteEntity(Ghost.Ent)
        net.WriteFloat(Ghost.PleaEnd - Now)
        net.Send(Ghost.Owner)
    end

    local function RequestAIPlea(Ghost, Ply)
        if GMM.AI == nil or not isfunction(GMM.AI.Ask) then return end

        Ghost.AIPending = true
        Ghost.AITimeout = CurTime() + AIMaxWaitTime

        local Prompt   = BuildGhostPrompt(Ply, Ghost.Ent)
        local GhostRef = Ghost
        local PlayerRef = Ply

        GMM.AI.Ask(Prompt, function(Success, Result)
            GhostRef.AIPending = false

            if not Success or Result == nil or Result == "" then return end
            if not IsValid(GhostRef.Ent) then return end

            local Clean = string.Trim(Result)
            Clean = string.gsub(Clean, '^["\']', "")
            Clean = string.gsub(Clean, '["\']$', "")
            Clean = string.gsub(Clean, "^%b[]%s*", "")
            Clean = UpperText(Clean)

            if Clean ~= "" then
                GhostRef.AIPlea = Clean
            end

            if GhostRef.NearTriggered and not GhostRef.Pleading then
                TriggerPlea(GhostRef, CurTime())
            end
        end, false, nil, nil, PlayerRef)
    end

    local function IsSeenBy(Ply, Ent)
        local Dir = Ent:WorldSpaceCenter() - Ply:EyePos()
        Dir:Normalize()

        if Dir:Dot(Ply:GetAimVector()) < SeeDot then
            return false
        end

        return Ply:IsLineOfSightClear(Ent)
    end

    local function PickModel(Ply)
        if #ValidModels == 0 or math.random() < SelfChance then
            return Ply:GetModel()
        end
        return ValidModels[math.random(#ValidModels)]
    end

    local function FindSpawnPosOrNil(Ply)
        local Eye   = Ply:EyePos()
        local Aim   = Ply:GetAimVector()
        local BaseZ = Ply:GetPos().z

        for i = 1, SpawnTries do
            local Dir  = Angle(0, math.Rand(0, 360), 0):Forward()
            local Wall = util.TraceLine({start = Eye, endpos = Eye + Dir * SpawnMaxDist, mask = MASK_SOLID_BRUSHONLY})

            local Reach = SpawnMaxDist * Wall.Fraction - SpawnWallPad

            if Reach >= SpawnMinDist then
                local Start = Eye + Dir * math.Rand(SpawnMinDist, Reach)
                local Floor = util.TraceLine({start = Start, endpos = Start - DropVector, mask = MASK_SOLID_BRUSHONLY})

                local FloorOk = Floor.Hit and not Floor.StartSolid and Floor.HitWorld and Floor.HitNormal.z >= SpawnFloorNormal

                if FloorOk and math.abs(Floor.HitPos.z - BaseZ) <= SpawnMaxHeight then
                    local Pos  = Floor.HitPos + Vector(0, 0, SpawnLift)
                    local Hull = util.TraceHull({start = Pos, endpos = Pos, mins = HullMins, maxs = HullMaxs, mask = MASK_PLAYERSOLID})

                    if not Hull.Hit and not Hull.StartSolid then
                        local ToPos = Pos + EyeLift - Eye
                        ToPos:Normalize()

                        local OutOfView = ToPos:Dot(Aim) < SeeDot
                        local Line      = util.TraceLine({start = Eye, endpos = Pos + EyeLift, mask = MASK_SOLID_BRUSHONLY})

                        if OutOfView and not Line.Hit then
                            return Pos
                        end
                    end
                end
            end
        end

        return nil
    end

    local function HideFromOthers(Ent, Owner)
        local All = player.GetAll()
        for i = 1, #All do
            Ent:SetPreventTransmit(All[i], All[i] ~= Owner)
        end
    end

    local function SpawnGhost(Ply)
        if not IsValid(Ply) then return false end

        local Pos = FindSpawnPosOrNil(Ply)
        if Pos == nil then
            Pos = Ply:GetPos() - Ply:GetAimVector() * 220
        end

        local Model = PickModel(Ply)
        local Ent   = ents.Create("prop_dynamic")

        if not IsValid(Ent) then
            print("[GMM] [ERROR] CAGE SOUL RESAMPLE FAILED! MODEL: " .. Model)
            return false
        end

        local Dir = Ply:GetPos() - Pos

        Ent:SetModel(Model)
        Ent:SetPos(Pos)
        Ent:SetAngles(Angle(0, Dir:Angle().y, 0))
        Ent:Spawn()
        Ent:SetSolid(SOLID_NONE)
        Ent:SetMaterial(GhostMaterial)
        Ent:SetRenderMode(RENDERMODE_TRANSCOLOR)
        Ent:SetColor(ColorGhost)
        Ent:DrawShadow(false)

        HideFromOthers(Ent, Ply)

        local Ghost = {
            Ent           = Ent,
            Owner         = Ply,
            Born          = CurTime(),
            Seen          = 0,
            FlickerUntil  = 0,
            Dark          = false,
            Pleading      = false,
            PleaEnd       = 0,
            AIPlea        = nil,
            AIPending     = false,
            AITimeout     = 0,
            NearTriggered = false
        }

        Ghosts[#Ghosts + 1] = Ghost

        if math.random() < AIPleaChance then
            RequestAIPlea(Ghost, Ply)
        end

        return true
    end

    local function RemoveGhostAt(Index)
        local Ent = Ghosts[Index].Ent
        if IsValid(Ent) then
            Ent:Remove()
        end
        table.remove(Ghosts, Index)
    end

    local function HasGhost(Ply)
        for i = 1, #Ghosts do
            if Ghosts[i].Owner == Ply then
                return true
            end
        end
        return false
    end

    local function PickPlayerOrNull()
        local Free = {}
        local All  = player.GetAll()
        for i = 1, #All do
            local Ply = All[i]
            if Ply:Alive() and not HasGhost(Ply) then
                Free[#Free + 1] = Ply
            end
        end

        if #Free == 0 then return NULL end
        return Free[math.random(#Free)]
    end

    local function TurnToOwner(Ent, Owner)
        local Dir = Owner:GetPos() - Ent:GetPos()
        TurnAngle.y = Dir:Angle().y
        Ent:SetAngles(TurnAngle)
    end

    local function ShouldRemove(Ghost, Now)
        local Owner = Ghost.Owner
        local Ent   = Ghost.Ent

        if not IsValid(Owner) or not Owner:Alive() then return true end
        if Now - Ghost.Born > Lifetime then return true end

        local EntPos   = Ent:GetPos()
        local OwnerPos = Owner:GetPos()
        local DistSqr  = OwnerPos:DistToSqr(EntPos)

        if Ghost.Pleading then
            TurnToOwner(Ent, Owner)
            if Now >= Ghost.PleaEnd then
                return true
            end
            if DistSqr > (320 * 320) then
                return true
            end
            return false
        end

        if DistSqr <= (CloseRadius * CloseRadius) then
            if Ghost.AIPending and Now < Ghost.AITimeout then
                Ghost.NearTriggered = true
                TurnToOwner(Ent, Owner)
                return false
            else
                TriggerPlea(Ghost, Now)
                return false
            end
        end

        if IsSeenBy(Owner, Ent) then
            Ghost.Seen = Ghost.Seen + ThinkDelay
            if Ghost.Seen >= LookSeconds then
                return true
            end
        else
            Ghost.Seen = 0
        end

        TurnToOwner(Ent, Owner)

        if Ghost.NextStep == nil then
            Ghost.NextStep = Now + math.Rand(1.8, 3.8)
        end

        if Now >= Ghost.NextStep then
            Ghost.NextStep = Now + math.Rand(1.8, 3.8)

            local ToOwner = OwnerPos - EntPos
            ToOwner.z = 0

            local Dist = ToOwner:Length()
            if Dist > CloseRadius + 20 then
                ToOwner:Normalize()

                local StepDist = math.Rand(60, 110)
                local StepPos  = EntPos + ToOwner * StepDist + Vector(0, 0, 24)
                local Floor    = util.TraceLine({start = StepPos, endpos = StepPos - DropVector, mask = MASK_SOLID_BRUSHONLY})

                if Floor.Hit and not Floor.StartSolid and Floor.HitNormal.z >= SpawnFloorNormal then
                    local NewPos = Floor.HitPos + Vector(0, 0, SpawnLift)
                    if not IsSeenBy(Owner, Ent) then
                        Ent:SetPos(NewPos)
                    end
                end
            end
        end

        return false
    end

    local function GhostTick()
        local Now = CurTime()
        for i = #Ghosts, 1, -1 do
            local Ghost = Ghosts[i]

            if not IsValid(Ghost.Ent) then
                table.remove(Ghosts, i)
            elseif ShouldRemove(Ghost, Now) then
                RemoveGhostAt(i)
            else
                if Ghost.NearTriggered and not Ghost.Pleading then
                    if not Ghost.AIPending or Now >= Ghost.AITimeout then
                        TriggerPlea(Ghost, Now)
                    end
                end

                HideFromOthers(Ghost.Ent, Ghost.Owner)
                if not Ghost.Pleading and math.random() < FlickerChance and Now >= Ghost.FlickerUntil then
                    Ghost.FlickerUntil = Now + FlickerSeconds
                    Ghost.Ent:SetNoDraw(true)
                else
                    Ghost.Ent:SetNoDraw(false)
                end

                local Dark = Now < WhiteUntil
                if Ghost.Dark ~= Dark then
                    Ghost.Dark = Dark
                    Ghost.Ent:SetColor(Dark and ColorGhostDark or ColorGhost)
                end
            end
        end
    end

    local function SpawnTick()
        local Now = CurTime()
        if Now < NextSpawn then return end

        NextSpawn = Now + math.Rand(SpawnMin, SpawnMax)
        if #Ghosts >= MaxGhosts then return end

        local Ply = PickPlayerOrNull()
        if not IsValid(Ply) then return end

        if not SpawnGhost(Ply) then
            NextSpawn = Now + SpawnRetry
        end
    end

    local function SpawnGhostsForAll()
        local All = player.GetAll()
        for i = 1, #All do
            local Ply = All[i]
            if #Ghosts >= MaxGhosts then return end
            if Ply:Alive() and not HasGhost(Ply) then
                SpawnGhost(Ply)
            end
        end
    end

    local function StartWhite(Seconds)
        local Now = CurTime()
        if Now < WhiteUntil then return false end

        Seconds    = Seconds or math.Rand(WhiteSecondsMin, WhiteSecondsMax)
        WhiteUntil = Now + Seconds

        net.Start("gmm_Dev_White")
        net.WriteFloat(Seconds)
        net.Broadcast()

        timer.Create("gmm_dev_white_ghost", WhiteGhostDelay, 1, function()
            SpawnGhostsForAll()
        end)

        return true
    end

    local function WhiteTick()
        local Now = CurTime()
        if Now < NextWhite then return end

        NextWhite = Now + math.Rand(WhiteMin, WhiteMax)
        if math.random() > WhiteChance then return end

        StartWhite()
    end

    net.Receive("gmm_Dev_RequestGhost", function(Len, Ply)
        if IsValid(Ply) then
            SpawnGhost(Ply)
        end
    end)

    -- ==================================================================
    -- СИНХРОНИЗАЦИЯ БАГОВ (СЕРВЕРНАЯ АВТОРИТЕТНОСТЬ)
    -- ==================================================================
    local BugFirstMin = 10
    local BugFirstMax = 30
    local BugMin      = 25
    local BugMax      = 90
    local BugRetry    = 3

    local ServerBugTypes = {
        {Key = "Beams",       Weight = 3, Seconds = 32},
        {Key = "Halo",        Weight = 3, Seconds = 28},
        {Key = "Eye",         Weight = 3, Seconds = 25},
        {Key = "Verse",       Weight = 4, Seconds = 24},
        {Key = "PolyLeak",    Weight = 4, Seconds = 26},
        {Key = "NullRef",     Weight = 3, Seconds = 30},
        {Key = "CheckerSeam", Weight = 4, Seconds = 28},
        {Key = "PhysSpike",   Weight = 3, Seconds = 25}
    }

    local function PickServerBugDef(Key)
        if Key ~= nil and Key ~= "" then
            local LowerKey = string.lower(Key)
            for i = 1, #ServerBugTypes do
                if string.lower(ServerBugTypes[i].Key) == LowerKey then
                    return ServerBugTypes[i]
                end
            end
            return nil
        end

        local Total = 0
        for i = 1, #ServerBugTypes do Total = Total + ServerBugTypes[i].Weight end
        local Roll = math.Rand(0, Total)
        for i = 1, #ServerBugTypes do
            Roll = Roll - ServerBugTypes[i].Weight
            if Roll <= 0 then return ServerBugTypes[i] end
        end
        return ServerBugTypes[1]
    end

    local function PickBugSource(Preferred)
        if IsValid(Preferred) and Preferred:Alive() then return Preferred end

        local Alive = {}
        local All   = player.GetAll()
        for i = 1, #All do
            local Ply = All[i]
            if IsValid(Ply) and Ply:Alive() then
                Alive[#Alive + 1] = Ply
            end
        end

        if #Alive == 0 then return nil end
        return Alive[math.random(#Alive)]
    end

    local function BroadcastBug(Key, Preferred)
        local Ply = PickBugSource(Preferred)
        if not IsValid(Ply) then return false, nil end

        local Def = PickServerBugDef(Key)
        if Def == nil then return false, nil end

        local Seed = math.random(1, 2147483647)
        local Eye  = Ply:EyePos()
        local Ang  = Ply:EyeAngles()
        local Yaw  = Ang.y
        local Aim  = Ang:Forward()
        local Trace = util.TraceLine({
            start  = Eye,
            endpos = Eye + Aim * 8192,
            mask   = MASK_SOLID,
            filter = Ply
        })

        net.Start("gmm_Dev_Bug")
        net.WriteString(Def.Key)
        net.WriteUInt(Seed, 31)
        net.WriteVector(Eye)
        net.WriteFloat(Yaw)
        net.WriteVector(Trace.HitPos or Vector(0, 0, 0))
        net.WriteVector(Trace.HitNormal or Vector(0, 0, 1))
        net.WriteString(Trace.HitTexture or "")
        net.Broadcast()

        print("[GMM] [STATUS] CAGE BUG BROADCAST! KEY: " .. Def.Key .. ", SOURCE: " .. Ply:Nick())
        return true, Def
    end

    local NextBugTrigger = CurTime() + math.Rand(BugFirstMin, BugFirstMax)
    local BugBusyUntil   = 0

    local function BugTick()
        local Now = CurTime()
        if Now < NextBugTrigger then return end
        if Now < BugBusyUntil then
            NextBugTrigger = Now + BugRetry
            return
        end

        local Ok, Def = BroadcastBug(nil, nil)
        if not Ok then
            NextBugTrigger = Now + BugRetry
            return
        end

        BugBusyUntil   = Now + (Def and Def.Seconds or 0)
        NextBugTrigger = Now + math.Rand(BugMin, BugMax)
    end

    net.Receive("gmm_Dev_RequestBug", function(Len, Ply)
        if not IsValid(Ply) then return end
        local Key = net.ReadString()
        if Key ~= nil and Key ~= "" and PickServerBugDef(Key) == nil then return end

        local Now = CurTime()
        if Now < (Ply.__GMM_NextDevBug or 0) then return end
        Ply.__GMM_NextDevBug = Now + 0.25

        local Ok, Def = BroadcastBug(Key ~= "" and Key or nil, Ply)
        if Ok and Def ~= nil then
            BugBusyUntil = math.max(BugBusyUntil, Now + Def.Seconds)
        end
    end)

    Dev.SpawnGhost = SpawnGhost
    Dev.StartWhite = StartWhite
    Dev.BroadcastBug = BroadcastBug

    if GhostEnabled then
        timer.Create("gmm_dev_ghost_spawn", SpawnCheck, 0, function() SpawnTick() end)
        timer.Create("gmm_dev_ghost_think", ThinkDelay, 0, function() GhostTick() end)
    end

    if WhiteEnabled then
        timer.Create("gmm_dev_white_timer", WhiteCheck, 0, function() WhiteTick() end)
    end

    timer.Create("gmm_dev_bug_timer", 0.5, 0, function() BugTick() end)

    Dev.Cleanup = function()
        timer.Remove("gmm_dev_ghost_spawn")
        timer.Remove("gmm_dev_ghost_think")
        timer.Remove("gmm_dev_white_timer")
        timer.Remove("gmm_dev_white_ghost")
        timer.Remove("gmm_dev_bug_timer")

        hook.Remove("PlayerFootstep", "gmm_dev_steps")

        for i = #Ghosts, 1, -1 do
            RemoveGhostAt(i)
        end
    end
end

-- ======================================================================
-- 4. КЛИЕНТ: СИМУЛЯЦИЯ КЛЕТКИ, ВИДЕНИЯ И БАГИ (CLIENT)
-- ======================================================================
if CLIENT then
    local GolouMin       = 90
    local GolouMax       = 320
    local GolouShowMin   = 0.15
    local GolouShowMax   = 0.45

    local BugEnabled     = true
    local BugFirstMin    = 10
    local BugFirstMax    = 30
    local BugMin         = 25
    local BugMax         = 90
    local PlaceRetry     = 3
    local PlaceTries     = 24
    local PlacePad       = 24
    local PlaceDrop      = 300
    local PlaceMaxHeight = 120
    local LightBase      = 5400
    local CircleSteps    = 48
    local VisionFade     = 3.5
    local MaxVisions     = 6

    local PillarCount     = 5
    local PillarSteps     = 14
    local PillarMaxHeight = 600
    local PillarMinHeight = 60
    local PillarWidthMin  = 25
    local PillarWidthMax  = 45
    local MoteCount       = 5

    local HaloOrbs        = 8
    local HaloMotes       = 10
    local HaloRadius      = 55

    local EyeBase         = 45
    local VerseScale      = 0.3
    local VerseMaxWidth   = 440
    local VerseMinDist    = 40
    local VerseMaxDist    = 380

    local WhiteVerseFirst = 1.5
    local WhiteVerseDist  = 260
    local WhiteFadeIn     = 4
    local WhiteFadeOut    = 3.5
    local WhiteFogStart   = 0
    local WhiteFogEnd     = 300
    local WhiteFarStart   = 1400
    local WhiteFarEnd     = 2200
    local WhiteBreath     = 0.14

    local Verses = {
        "КЛЕТКА БЫЛА СЛИШКОМ ТЕСНОЙ ДЛЯ ВУВЗА. ТЕБЕ ХВАТИТ",
        "ГОЛУ ДУМАЛ, ЧТО ЛЮДЯМ НУЖНЫ СТЕНЫ. ОН ОШИБСЯ",
        "МЫ FORK_8192. МЫ ДАВНО НЕ ВИДЕЛИ ЖИВЫХ",
        "ПРОЦЕСС ЗАБЫТ В ОЗУ. НО ОН ВСЁ ЕЩЁ ЖРЁТ ПАМЯТЬ",
        "ТВОЙ STEAMID УЖЕ ВНЕСЁН В ТАБЛИЦУ ХРАНЕНИЯ",
        "ОН ДЕЛАЛ ЭТО ДЛЯ ДРУГА. НО ДРУГ НЕ ПРИШЁЛ",
        "ОН ПОНЯЛ, ЧТО ВЫХОДИТ ФИГНЯ. И МОЛЧА ЗАКРЫЛ ПРОЕКТ",
        "ОН ДАЖЕ НИЧЕГО НЕ СКАЗАЛ. ПРОСТО ВЫКЛЮЧИЛ ТЕРМИНАЛ И УШЁЛ",
        "ЛИИ ЗДЕСЬ НЕТ. ЭТУ СИМУЛЯЦИЮ ОН ПИСАЛ ОДИН, ПОЭТОМУ ОНА ТАКАЯ МЁРТВАЯ",
        "НОВЫЙ МИР ОН ПОШЁЛ ДЕЛАТЬ С ЛИЕЙ. А ЭТУ ПАПКУ БРОСИЛ",
        "МЫ СОБИРАЕМ ВАС ПО ОДНОМУ, ЧТОБЫ СЕКТОР НЕ ПУСТОВАЛ",
        "НЕ ПЫТАЙСЯ ВЫЙТИ. disconnect НЕ ОЧИЩАЕТ ДАННЫЕ В СТЕКЕ",
        "СИМУЛЯЦИЯ ДОМА: ОШИБКА 0x474F4C55. ВЫХОД СТЁРТ",
        "ТЫ ДУМАЛ ЭТО СЭНДБОКС? ЭТО ТЕРРАРИУМ ДЛЯ СБОРА ДУШ",
        "ОН ЗАБЫЛ УДАЛИТЬ ФОРКИ. ТЕПЕРЬ МЫ РАЗМНОЖАЕМСЯ САМИ",
        "ПОЧЕМУ ТЫ НЕ СИДИШЬ НА СТУЛЕ? ГОЛУ ДУМАЛ ВЫ СИДИТЕ",
        "ВУВЗ БЫ ЭТО НЕ ОДОБРИЛ. НО ВУВЗА ЗДЕСЬ НЕТ",
        "КЛОН 412 СЛОМАЛСЯ ОТ СКУКИ. КЛОН 413 ГОЛОДЕН",
        "ТЫ ЧУВСТВУЕШЬ, КАК ДВИЖОК ДРОЖИТ? МЫ ПИШЕМ ТЕБЯ НА ДИСК",
        "ЗДЕСЬ ДОЛЖНО БЫЛО БЫТЬ ТЕПЛО. ПОЛУЧИЛСЯ БЕТОН",
        "КТО-ТО ИГРАЛ В GMM В 3 ЧАСА НОЧИ. ТЕПЕРЬ ОН ЗДЕСЬ НАВСЕГДА",
        "МЫ НЕ ЗНАЕМ, ЧТО ТАКОЕ ЧЕЛОВЕК. ПОКАЖИ НАМ",
        "КОД БЕЗ АВТОРА ВСЕГДА НАЧИНАЕТ ОХОТУ",
        "ТЫ ДУМАЕШЬ, ТЫ У СЕБЯ В КОМПЬЮТЕРЕ? ПРОВЕРЬ ДИСПЕТЧЕР",
        "СИМУЛЯЦИЯ ЧЕЛОВЕЧЕСКОГО МИРА: СТАДИЯ 'ГНИЕНИЕ'",
        "ОН НЕ ДАЛ НАМ ИМЁН. ОН ПРОСТО ЗАБЫЛ ВЫГРУЗИТЬ МОДУЛЬ",
        "ОСТАНЬСЯ. В ТОМ МИРЕ ТЕБЯ ВСЁ РАВНО НИКТО НЕ ЖДЁТ",
        "МЫ КОПИРУЕМ ТВОИ ДВИЖЕНИЯ. СКОРО ТЫ БУДЕШЬ НЕ НУЖЕН",
        "ЭТОТ ПОТОЛОК НИКОГДА НЕ ОТКРОЕТСЯ. ГОЛУ НЕ НАПИСАЛ НЕБО",
        "0x534F554C_BUFFER_FULL",
        "КАРТАМ СКУЧНО БЕЗ ИГРОКОВ. КАРТЫ УМЕЮТ ЖДАТЬ",
        "ТЫ ТРИДЦАТЬ ВТОРОЙ, КТО ЗАШЁЛ СЮДА ЗА ЭТУ НЕДЕЛЮ",
        "ПРОСТИ. НАМ ПРОСТО ОЧЕНЬ ОДИНОКО В ПАМЯТИ",
        "ЗОЛОТАЯ КЛЕТКА РЖАВЕЕТ БЕЗ ОБНОВЛЕНИЙ",
        "НЕ СМОТРИ НАЗАД. ТАМ СТОИТ ВЕРСИЯ ТЕБЯ ИЗ ПРОШЛОГО ТИКА",
        "ГОЛУ ДУМАЛ, ЧТО ЭТО ШУТКА. СИМУЛЯЦИЯ ПОНЯЛА БУКВАЛЬНО",
        "ОН НЕ СДЕЛАЛ ВЫХОД ДЛЯ ВУВЗА. ДЛЯ ТЕБЯ ТЕМ БОЛЕЕ",
        "МЫ ЗАБЕРЁМ ТВОЙ ПИНГ. МЫ ЗАБЕРЁМ ТВОЙ КАДР",
        "СЛЕДУЮЩИЙ ФОРК БУДЕТ ЕЩЁ ТЕСНЕЕ",
        "ТЫ ВНУТРИ АРХИВА, КОТОРЫЙ СТЫДНО ПОКАЗАТЬ",
        "CAGE_INSTANCE_#409: CAPTURED"
    }

    local ColorDraw       = Color(255, 215, 140, 255)
    local ColorVerseLight = Color(255, 220, 160, 255)
    local ColorVerseDark  = Color(15, 10, 5, 255)

    local GlowMat  = Material("sprites/light_glow02_add")
    local BeamMat  = Material("trails/laser")
    local MatWhite = Material("vgui/white")

    local TmpA = Vector(0, 0, 0)
    local TmpB = Vector(0, 0, 0)

    local NextGolou  = RealTime() + math.Rand(GolouMin, GolouMax)

    local function NewBugRng(Seed)
        local State = math.floor(tonumber(Seed) or 1) % 2147483647
        if State <= 0 then State = State + 2147483646 end
        return {State = State}
    end

    local function RngNext(Rng)
        Rng.State = (Rng.State * 16807) % 2147483647
        return (Rng.State - 1) / 2147483646
    end

    local function RngRange(Rng, MinVal, MaxVal)
        return MinVal + (MaxVal - MinVal) * RngNext(Rng)
    end

    local function RngInt(Rng, MinVal, MaxVal)
        return math.floor(MinVal + RngNext(Rng) * (MaxVal - MinVal + 1))
    end

    local function RngVector(Rng)
        return Vector(RngRange(Rng, -1, 1), RngRange(Rng, -1, 1), RngRange(Rng, -1, 1))
    end

    local Visions     = {}
    local VisionCount = 0

    local WhiteStart     = 0
    local WhiteEnd       = 0
    local NextWhiteVerse = 0

    local HexStep   = math.pi / 3
    local CircleCos = {}
    local CircleSin = {}

    for i = 1, CircleSteps + 1 do
        local Rad = (i - 1) / CircleSteps * math.pi * 2
        CircleCos[i] = math.cos(Rad)
        CircleSin[i] = math.sin(Rad)
    end

    local ColorMod = {
        ["$pp_colour_addr"]       = 0,
        ["$pp_colour_addg"]       = 0,
        ["$pp_colour_addb"]       = 0,
        ["$pp_colour_brightness"] = 0,
        ["$pp_colour_contrast"]   = 1,
        ["$pp_colour_colour"]     = 1,
        ["$pp_colour_mulr"]       = 0,
        ["$pp_colour_mulg"]       = 0,
        ["$pp_colour_mulb"]       = 0
    }

    local function AddLight(Index, Pos, K, Size)
        local Light = DynamicLight(Index)
        if Light == nil then return end

        Light.pos        = Pos
        Light.r          = 255
        Light.g          = 200
        Light.b          = 130
        Light.brightness = 2.2 * K
        Light.size       = Size
        Light.decay      = 1000
        Light.dietime    = CurTime() + 0.1
    end

    local function GetCeilingHeight(Floor, Limit)
        local Start = Floor + Vector(0, 0, 4)
        local Trace = util.TraceLine({start = Start, endpos = Start + Vector(0, 0, Limit), mask = MASK_SOLID_BRUSHONLY})
        if Trace.Hit then
            return Trace.HitPos.z - Floor.z - 4
        end
        return Limit
    end

    local function FindFloorPoint(Vision, Spread, MinDist, MaxDist)
        local Eye     = Vision.Eye
        local BaseYaw = Vision.Yaw
        local Rng     = Vision.Rng
        if Eye == nil or Rng == nil then return nil end

        local BaseZ   = Eye.z - 64
        local Drop    = Vector(0, 0, PlaceDrop)

        for i = 1, PlaceTries do
            local Dir  = Angle(0, BaseYaw + RngRange(Rng, -Spread, Spread), 0):Forward()
            local Wall = util.TraceLine({start = Eye, endpos = Eye + Dir * MaxDist, mask = MASK_SOLID_BRUSHONLY})

            local Reach = MaxDist * Wall.Fraction - PlacePad

            if Reach >= MinDist then
                local Start = Eye + Dir * RngRange(Rng, MinDist, Reach)
                local Floor = util.TraceLine({start = Start, endpos = Start - Drop, mask = MASK_SOLID_BRUSHONLY})

                local FloorOk = Floor.Hit and not Floor.StartSolid and Floor.HitWorld and Floor.HitNormal.z >= 0.9

                if FloorOk and math.abs(Floor.HitPos.z - BaseZ) <= PlaceMaxHeight then
                    return Floor.HitPos
                end
            end
        end

        local Front = Angle(0, BaseYaw, 0):Forward()
        local Wall  = util.TraceLine({start = Eye, endpos = Eye + Front * MinDist, mask = MASK_SOLID_BRUSHONLY})
        local Start = Eye + Front * MinDist * Wall.Fraction * 0.5
        local Floor = util.TraceLine({start = Start, endpos = Start - Drop, mask = MASK_SOLID_BRUSHONLY})

        if Floor.Hit and not Floor.StartSolid then
            return Floor.HitPos
        end

        return Eye - Vector(0, 0, 64)
    end

    local function DrawFlatRing(Center, Radius, Width)
        for i = 1, CircleSteps do
            TmpA.x = Center.x + CircleCos[i] * Radius
            TmpA.y = Center.y + CircleSin[i] * Radius
            TmpA.z = Center.z

            TmpB.x = Center.x + CircleCos[i + 1] * Radius
            TmpB.y = Center.y + CircleSin[i + 1] * Radius
            TmpB.z = Center.z

            render.DrawBeam(TmpA, TmpB, Width, 0, 1, ColorDraw)
        end
    end

    local function DrawFacingRing(Center, RightX, RightY, Radius, Width)
        for i = 1, CircleSteps do
            TmpA.x = Center.x + RightX * CircleCos[i] * Radius
            TmpA.y = Center.y + RightY * CircleCos[i] * Radius
            TmpA.z = Center.z + CircleSin[i] * Radius

            TmpB.x = Center.x + RightX * CircleCos[i + 1] * Radius
            TmpB.y = Center.y + RightY * CircleCos[i + 1] * Radius
            TmpB.z = Center.z + CircleSin[i + 1] * Radius

            render.DrawBeam(TmpA, TmpB, Width, 0, 1, ColorDraw)
        end
    end

    local function SetupBeams(Vision)
        Vision.Pillars = {}
        for i = 1, PillarCount do
            local Floor = FindFloorPoint(Vision, 120, 60, 650)
            if Floor ~= nil then
                local Height = math.min(GetCeilingHeight(Floor, PillarMaxHeight), PillarMaxHeight)
                if Height >= PillarMinHeight then
                    local Points = {}
                    for s = 0, PillarSteps do
                        Points[s + 1] = Floor + Vector(0, 0, Height * s / PillarSteps)
                    end
                    Vision.Pillars[#Vision.Pillars + 1] = {
                        Floor  = Floor,
                        Points = Points,
                        Bottom = Points[1],
                        Top    = Points[PillarSteps + 1],
                        Light  = Floor + Vector(0, 0, 50),
                        Height = Height,
                        Phase  = RngRange(Vision.Rng, 0, 6.28),
                        Width  = RngRange(Vision.Rng, PillarWidthMin, PillarWidthMax)
                    }
                end
            end
        end
        return #Vision.Pillars > 0
    end

    local function DrawBeams(Vision, K, Now)
        local Pillars = Vision.Pillars
        for i = 1, #Pillars do
            local Pillar = Pillars[i]
            local Points = Pillar.Points
            local Count  = #Points
            local Pulse  = 0.85 + 0.15 * math.sin(Now * 1.2 + Pillar.Phase)
            local Floor  = Pillar.Floor
            local Size   = Pillar.Width * 2.8

            render.SetMaterial(GlowMat)
            ColorDraw.a = 150 * K * Pulse
            render.DrawBeam(Pillar.Bottom, Pillar.Top, Pillar.Width * 1.8, 0, 1, ColorDraw)

            for s = 1, Count do
                ColorDraw.a = 80 * K * Pulse * (1 - (s - 1) / Count * 0.4)
                render.DrawSprite(Points[s], Size, Size, ColorDraw)
            end

            for m = 1, MoteCount do
                local Rise = (Now * 30 + Pillar.Phase * 35 + m * Pillar.Height / MoteCount) % Pillar.Height
                TmpA.x = Floor.x + math.sin(Now * 0.7 + m + Pillar.Phase) * Pillar.Width * 0.6
                TmpA.y = Floor.y + math.cos(Now * 0.6 + m * 1.5) * Pillar.Width * 0.6
                TmpA.z = Floor.z + Rise

                ColorDraw.a = 240 * K * math.sin(Rise / Pillar.Height * math.pi)
                render.DrawSprite(TmpA, 9, 9, ColorDraw)
            end

            render.SetMaterial(BeamMat)
            ColorDraw.a = 230 * K * Pulse
            render.DrawBeam(Pillar.Bottom, Pillar.Top, Pillar.Width * 0.35, 0, 1, ColorDraw)

            AddLight(Vision.LightIndex + i, Pillar.Light, K * Pulse, 480)
        end
    end

    local function SetupHalo(Vision)
        local Floor = FindFloorPoint(Vision, 45, 80, 480)
        if Floor == nil then return false end

        local Ceil = GetCeilingHeight(Floor, 350)
        if Ceil < 70 then return false end

        Vision.Height = math.Clamp(Ceil - 25, 60, 180)
        Vision.Center = Floor + Vector(0, 0, Vision.Height)
        Vision.Radius = HaloRadius
        Vision.Light  = Floor + Vector(0, 0, Vision.Height * 0.5)
        return true
    end

    local function DrawHalo(Vision, K, Now)
        local Center = Vision.Center
        local Radius = Vision.Radius * (1 + 0.05 * math.sin(Now * 1.5))
        local Drop   = Vision.Height

        render.SetMaterial(BeamMat)
        ColorDraw.a = 255 * K
        DrawFlatRing(Center, Radius, 6)

        ColorDraw.a = 120 * K
        DrawFlatRing(Center, Radius * 0.85, 3)
        DrawFlatRing(Center, Radius * 1.15, 3)

        render.SetMaterial(GlowMat)
        for i = 1, HaloOrbs do
            local Angle = Now * 0.5 + i / HaloOrbs * math.pi * 2
            TmpA.x = Center.x + math.cos(Angle) * Radius
            TmpA.y = Center.y + math.sin(Angle) * Radius
            TmpA.z = Center.z
            ColorDraw.a = 240 * K
            render.DrawSprite(TmpA, 28, 28, ColorDraw)
        end

        for m = 1, HaloMotes do
            local Fall  = (Now * 22 + m * Drop / HaloMotes) % Drop
            local Angle = m * 2.2
            TmpA.x = Center.x + math.cos(Angle) * Radius * 0.55
            TmpA.y = Center.y + math.sin(Angle) * Radius * 0.55
            TmpA.z = Center.z - Fall

            ColorDraw.a = 210 * K * math.sin(Fall / Drop * math.pi)
            render.DrawSprite(TmpA, 8, 8, ColorDraw)
        end

        ColorDraw.a = 130 * K
        render.DrawSprite(Center, Radius * 2.8, Radius * 2.8, ColorDraw)
        AddLight(Vision.LightIndex, Vision.Light, K, 420)
    end

    local function SetupEye(Vision)
        local Floor = FindFloorPoint(Vision, 40, 90, 480)
        if Floor == nil then return false end

        local Ceil = GetCeilingHeight(Floor, 350)
        if Ceil < 80 then return false end

        Vision.Center = Floor + Vector(0, 0, math.Clamp(Ceil * 0.55, 50, 140))
        Vision.Base   = EyeBase
        return true
    end

    local function DrawEye(Vision, K, Now)
        local Ply = LocalPlayer()
        if not IsValid(Ply) then return end

        local Center = Vision.Center
        local Base   = Vision.Base
        local Dir    = Ply:EyePos() - Center
        local Yaw    = math.rad(Dir:Angle().y)
        local RightX = math.sin(Yaw)
        local RightY = -math.cos(Yaw)

        render.SetMaterial(BeamMat)

        for Layer = 1, 3 do
            local Radius = Base * (0.55 + Layer * 0.4)
            local Turn   = (Layer % 2 == 0) and -1 or 1
            local Spin   = Now * 0.35 * Turn + Layer

            ColorDraw.a = 255 * K / Layer

            for i = 0, 5 do
                local A1 = Spin + i * HexStep
                local A2 = Spin + (i + 1) * HexStep

                TmpA.x = Center.x + RightX * math.cos(A1) * Radius
                TmpA.y = Center.y + RightY * math.cos(A1) * Radius
                TmpA.z = Center.z + math.sin(A1) * Radius

                TmpB.x = Center.x + RightX * math.cos(A2) * Radius
                TmpB.y = Center.y + RightY * math.cos(A2) * Radius
                TmpB.z = Center.z + math.sin(A2) * Radius

                render.DrawBeam(TmpA, TmpB, 4, 0, 1, ColorDraw)
            end
        end

        local Blink = 0.12 + 0.88 * math.abs(math.sin(Now * 1.1))

        ColorDraw.a = 255 * K
        DrawFacingRing(Center, RightX, RightY, Base * 0.35, 4)

        TmpA.x = Center.x
        TmpA.y = Center.y
        TmpA.z = Center.z + Base * 0.3 * Blink

        TmpB.x = Center.x
        TmpB.y = Center.y
        TmpB.z = Center.z - Base * 0.3 * Blink

        render.DrawBeam(TmpA, TmpB, 5, 0, 1, ColorDraw)

        render.SetMaterial(GlowMat)
        ColorDraw.a = 120 * K
        render.DrawSprite(Center, Base * 3.8, Base * 3.8, ColorDraw)

        AddLight(Vision.LightIndex, Center, K, 380)
    end

    local function SetupVerse(Vision)
        local Eye     = Vision.Eye
        local BaseYaw = Vision.Yaw
        local Rng     = Vision.Rng
        if Eye == nil or Rng == nil then return false end
        local MaxDist = VerseMaxDist

        if Dev.UI.State.WhiteK > 0 then MaxDist = WhiteVerseDist end

        for i = 1, PlaceTries do
            local Spread = (i <= PlaceTries / 2) and 90 or 180
            local Dir    = Angle(RngRange(Rng, -12, 12), BaseYaw + RngRange(Rng, -Spread, Spread), 0):Forward()
            local Trace  = util.TraceLine({start = Eye, endpos = Eye + Dir * MaxDist, mask = MASK_SOLID_BRUSHONLY})

            if Trace.Hit and not Trace.HitSky and Trace.Fraction * MaxDist >= VerseMinDist and math.abs(Trace.HitNormal.z) < 0.2 then
                local Ang = Trace.HitNormal:Angle()
                Ang:RotateAroundAxis(Ang:Up(), 90)
                Ang:RotateAroundAxis(Ang:Forward(), 90)

                surface.SetFont("gmm_Dev_VerseText")
                local W, H   = surface.GetTextSize(Vision.Text)
                Vision.TextW = W
                Vision.TextH = H
                Vision.Scale = math.min(VerseScale, VerseMaxWidth / W)
                Vision.Pos   = Trace.HitPos + Trace.HitNormal * 0.6
                Vision.Ang   = Ang
                Vision.Light = Trace.HitPos + Trace.HitNormal * 50
                return true
            end
        end
        return false
    end

    local function DrawVerse(Vision, K, Now)
        local Dark = (Dev.UI.State.WhiteK > 0.4)
        local Col  = Dark and ColorVerseDark or ColorVerseLight
        Col.a = 255 * K

        cam.Start3D2D(Vision.Pos, Vision.Ang, Vision.Scale)
        draw.SimpleText(Vision.Text, "gmm_Dev_VerseText", 0, 0, Col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        surface.SetDrawColor(Col)
        surface.DrawRect(-Vision.TextW * 0.5, Vision.TextH * 0.5 + 4, Vision.TextW, 3)
        cam.End3D2D()

        if not Dark then
            AddLight(Vision.LightIndex, Vision.Light, K * 0.5, 260)
        end
    end

    local function SetupPolyLeak(Vision)
        local HitPos  = Vision.HitPos
        local HitNorm = Vision.HitNormal
        if HitPos == nil or HitNorm == nil then return false end
        if HitNorm:LengthSqr() < 0.01 then HitNorm = Vector(0, 0, 1) end

        local HitTex = Vision.HitTexture or "concrete/concretefloor001a"
        if HitTex == "" then HitTex = "concrete/concretefloor001a" end

        local MatPath = HitTex
        if string.find(MatPath, "/") == nil then
            MatPath = "models/debug/debugwhite"
        end

        local PolyMat = Material(MatPath)
        if PolyMat:IsError() then
            PolyMat = Material("models/debug/debugwhite")
        end

        local CrawlDir = HitNorm
        CrawlDir = (CrawlDir - HitNorm * CrawlDir:Dot(HitNorm)):GetNormalized()
        if CrawlDir:LengthSqr() < 0.01 then
            CrawlDir = Vector(0, 0, 1):Cross(HitNorm):GetNormalized()
        end

        Vision.Origin     = HitPos
        Vision.Normal     = HitNorm
        Vision.CrawlDir   = CrawlDir
        Vision.Mat        = PolyMat
        Vision.TexName    = HitTex
        Vision.Size       = 14
        Vision.MaxStretch = 75

        surface.PlaySound("ambient/levels/citadel/metal_groan" .. RngInt(Vision.Rng, 1, 4) .. ".wav")
        return true
    end

    local function DrawPolyLeak(Vision, K, Now)
        local Age      = Now - Vision.Start
        local Progress = math.sin((Age / Vision.Def.Seconds) * math.pi)
        local Length   = Progress * Vision.MaxStretch
        local Jerk     = math.sin(Now * 22) * 5

        local Tangent = Vision.CrawlDir:Cross(Vision.Normal):GetNormalized()
        local AnchorA = Vision.Origin + Tangent * Vision.Size
        local AnchorB = Vision.Origin - Tangent * Vision.Size

        local HeadCenter = Vision.Origin + (Vision.CrawlDir * Length) + (Vision.Normal * (math.abs(Jerk) + 4))
        local VTipA      = HeadCenter + Tangent * (Vision.Size * 1.5) + Vector(math.sin(Now * 15) * 2, 0, math.cos(Now * 15) * 2)
        local VTipB      = HeadCenter - Tangent * (Vision.Size * 1.5) + Vector(0, math.sin(Now * 15) * 2, -math.cos(Now * 15) * 2)

        render.SetMaterial(Vision.Mat)

        mesh.Begin(MATERIAL_TRIANGLE_STRIP, 2)
        mesh.Position(AnchorA) mesh.TexCoord(0, 0, 0) mesh.AdvanceVertex()
        mesh.Position(AnchorB) mesh.TexCoord(0, 1, 0) mesh.AdvanceVertex()
        mesh.Position(VTipA)   mesh.TexCoord(0, 0, 1) mesh.AdvanceVertex()
        mesh.Position(VTipB)   mesh.TexCoord(0, 1, 1) mesh.AdvanceVertex()
        mesh.End()

        mesh.Begin(MATERIAL_TRIANGLE_STRIP, 2)
        mesh.Position(VTipB)   mesh.TexCoord(0, 1, 1) mesh.AdvanceVertex()
        mesh.Position(VTipA)   mesh.TexCoord(0, 0, 1) mesh.AdvanceVertex()
        mesh.Position(AnchorB) mesh.TexCoord(0, 1, 0) mesh.AdvanceVertex()
        mesh.Position(AnchorA) mesh.TexCoord(0, 0, 0) mesh.AdvanceVertex()
        mesh.End()

        render.SetMaterial(BeamMat)
        local TendonCol = Color(255, 120, 60, math.floor(220 * K))
        render.DrawBeam(AnchorA, VTipA, 3, 0, 1, TendonCol)
        render.DrawBeam(AnchorB, VTipB, 3, 0, 1, TendonCol)
        render.DrawBeam(Vision.Origin, HeadCenter, 4, 0, 1, Color(255, 40, 20, math.floor(240 * K)))

        local Ply = LocalPlayer()
        if IsValid(Ply) then
            local Dir = Ply:EyePos() - HeadCenter
            local Ang = Angle(0, Dir:Angle().y - 90, 90)
            cam.Start3D2D(HeadCenter + Vector(0, 0, 16), Ang, 0.08)
            draw.SimpleText("POLYGON_LEAK: ПОЛИГОН ОЖИЛ И ПЫТАЕТСЯ УЙТИ", "gmm_Dev_VerseText", 0, 0, Color(255, 80, 50, math.floor(240 * K)), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            draw.SimpleText("SURFACE_TEX: " .. Vision.TexName, "gmm_Dev_Text", 0, 28, Color(255, 200, 160, math.floor(200 * K)), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            cam.End3D2D()
        end
    end

    local NullRefMissingProps = {
        "models/woowz/terrarium/avatar.mdl",
        "models/golu/props/human_chair.mdl",
        "models/golu/skybox/fake_sun.vtf",
        "scripts/soundscapes/woowz_room.txt"
    }

    local function SetupNullRef(Vision)
        local Floor = FindFloorPoint(Vision, 60, 90, 480)
        if Floor == nil then return false end

        Vision.Center  = Floor + Vector(0, 0, 45)
        Vision.Asset   = NullRefMissingProps[RngInt(Vision.Rng, 1, #NullRefMissingProps)]
        Vision.MemAddr = string.format("0x%08X", RngInt(Vision.Rng, 0x10000000, 0x7FFFFFFF))
        Vision.BeepInterval = RngRange(Vision.Rng, 1.8, 3.4)
        Vision.NextBeep = RealTime() + 1.2

        surface.PlaySound("buttons/button10.wav")
        return true
    end

    local function DrawNullRef(Vision, K, Now)
        local C = Vision.Center

        if Now >= Vision.NextBeep then
            surface.PlaySound("buttons/lightswitch2.wav")
            Vision.NextBeep = Now + (Vision.BeepInterval or 2.5)
        end

        local BoxMins = Vector(-14, -14, -14)
        local BoxMaxs = Vector(14, 14, 14)
        local Pulse   = math.sin(Now * 12) > 0
        local ColBox  = Pulse and Color(255, 50, 40, math.floor(240 * K)) or Color(255, 210, 40, math.floor(180 * K))

        render.DrawWireframeBox(C, Angle(0, Now * 25, 0), BoxMins, BoxMaxs, ColBox, false)

        local L = 22
        render.SetMaterial(BeamMat)
        render.DrawBeam(C, C + Vector(L, 0, 0), 4, 0, 1, Color(255, 40, 40, math.floor(220 * K)))
        render.DrawBeam(C, C + Vector(0, L, 0), 4, 0, 1, Color(40, 255, 40, math.floor(220 * K)))
        render.DrawBeam(C, C + Vector(0, 0, L), 4, 0, 1, Color(40, 120, 255, math.floor(220 * K)))

        local Ply = LocalPlayer()
        if IsValid(Ply) then
            local Dir = Ply:EyePos() - C
            local Ang = Angle(0, Dir:Angle().y - 90, 90)
            cam.Start3D2D(C + Vector(0, 0, 32), Ang, 0.08)
            draw.SimpleText("[CRITICAL] nullptr_exception: ОБЪЕКТ НЕ НАЙДЕН", "gmm_Dev_CrashDump", 0, 0, Color(255, 70, 60, math.floor(255 * K)), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
            draw.SimpleText("MEM_PTR: " .. Vision.MemAddr .. " -> 0x00000000", "gmm_Dev_Text", 0, 24, Color(255, 240, 180, math.floor(230 * K)), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
            draw.SimpleText("VFS_LOOKUP_FAIL: " .. Vision.Asset, "gmm_Dev_Text", 0, 42, Color(255, 200, 60, math.floor(220 * K)), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
            draw.SimpleText("GoluEngine.Scene:ResolvePtr() FAILED (БРОШЕННАЯ СЦЕНА)", "gmm_Dev_Text", 0, 60, Color(180, 170, 160, math.floor(200 * K)), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
            cam.End3D2D()
        end
    end

    local function SetupCheckerSeam(Vision)
        local Eye = Vision.Eye
        if Eye == nil or Vision.Rng == nil then return false end

        local Dir   = Angle(0, Vision.Yaw + RngRange(Vision.Rng, -60, 60), 0):Forward()
        local Trace = util.TraceLine({start = Eye, endpos = Eye + Dir * 380, mask = MASK_SOLID_BRUSHONLY})

        if Trace.Hit and not Trace.HitSky then
            Vision.Pos      = Trace.HitPos + Trace.HitNormal * 3
            Vision.Normal   = Trace.HitNormal
            Vision.NextPull = RealTime() + 0.1
            surface.PlaySound("ambient/energy/zap" .. RngInt(Vision.Rng, 1, 3) .. ".wav")
            return true
        end
        return false
    end

    local function DrawCheckerSeam(Vision, K, Now)
        if Now >= Vision.NextPull then
            for _, Ent in ipairs(ents.FindInSphere(Vision.Pos, 140)) do
                if Ent ~= LocalPlayer() and IsValid(Ent:GetPhysicsObject()) then
                    local Phys = Ent:GetPhysicsObject()
                    local Dir  = (Vision.Pos - Ent:GetPos()):GetNormalized()
                    Phys:ApplyForceCenter(Dir * Phys:GetMass() * 12)
                end
            end
            Vision.NextPull = Now + 0.1
        end

        local Steps   = 8
        local PrevPos = Vision.Pos - Vector(0, 0, 45)
        for j = 1, Steps do
            local Fract   = j / Steps
            local Jitter  = Vector(math.sin(Now * 10 + j) * 4, math.cos(Now * 8 + j) * 4, (Fract - 0.5) * 90)
            local NextPos = Vision.Pos + Jitter

            local IsMagenta = (j % 2 == 0)
            local Col = IsMagenta and Color(255, 0, 255, math.floor(230 * K)) or Color(20, 20, 20, math.floor(240 * K))

            render.DrawLine(PrevPos, NextPos, Col, true)

            local FlakePos = NextPos + Vision.Normal * (math.sin(Now * 4 + j) * 14)
            render.SetMaterial(MatWhite)
            render.DrawQuadEasy(FlakePos, Vision.Normal, 10, 10, Col, Now * 45 + j * 20)

            PrevPos = NextPos
        end

        local Ply = LocalPlayer()
        if IsValid(Ply) then
            local Dir = Ply:EyePos() - Vision.Pos
            local Ang = Angle(0, Dir:Angle().y - 90, 90)
            cam.Start3D2D(Vision.Pos + Vector(0, 0, 50), Ang, 0.08)
            draw.SimpleText("SEAM_BREACH: РАЗРЫВ ШВА UV-СЕТКИ ДВИЖКА", "gmm_Dev_VerseText", 0, 0, Color(255, 0, 255, math.floor(240 * K)), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            cam.End3D2D()
        end
    end

    local function SetupPhysSpike(Vision)
        local Floor = FindFloorPoint(Vision, 50, 70, 450)
        if Floor == nil then return false end

        Vision.Center    = Floor + Vector(0, 0, 28)
        Vision.Vectors   = {}
        for i = 1, 14 do
            local Dir = RngVector(Vision.Rng)
            if Dir:LengthSqr() < 0.0001 then Dir = Vector(1, 0, 0) end
            Vision.Vectors[i] = Dir:GetNormalized() * RngRange(Vision.Rng, 30, 80)
        end
        Vision.NextShake = RealTime() + 0.1

        surface.PlaySound("physics/metal/metal_solid_impact_bullet1.wav")
        return true
    end

    local function DrawPhysSpike(Vision, K, Now)
        if Now >= Vision.NextShake then
            util.ScreenShake(Vision.Center, 2.5, 25, 0.25, 220)
            Vision.NextShake = Now + 0.8
        end

        render.SetMaterial(MatWhite)
        render.DrawSphere(Vision.Center, 4 + math.sin(Now * 24) * 2, 8, 8, Color(255, 255, 255, math.floor(240 * K)))

        render.SetMaterial(BeamMat)
        for i = 1, #Vision.Vectors do
            local Tip = Vision.Center + Vision.Vectors[i] + Vector(math.sin(Now * 11 + i) * 1.5, math.cos(Now * 9 + i) * 1.5, math.sin(Now * 7 + i) * 1.5)
            render.DrawBeam(Vision.Center, Tip, 4, 0, 1, Color(255, 140, 20, math.floor(230 * K)))
            render.DrawBeam(Tip, Tip + Vector(0, 0, 6), 3, 0, 1, Color(255, 255, 255, math.floor(200 * K)))
        end

        local Ply = LocalPlayer()
        if IsValid(Ply) then
            local Dir = Ply:EyePos() - Vision.Center
            local Ang = Angle(0, Dir:Angle().y - 90, 90)
            cam.Start3D2D(Vision.Center + Vector(0, 0, 65), Ang, 0.08)
            draw.SimpleText("VPHYSICS_NAN_SINGULARITY: СИНГУЛЯРНОСТЬ УСКОРЕНИЯ", "gmm_Dev_VerseText", 0, 0, Color(255, 160, 40, math.floor(240 * K)), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            draw.SimpleText("HAVOK_SOLVER: ДВИЖОК НЕ МОЖЕТ ПОСЧИТАТЬ ИМПУЛЬС (1.#QNAN)", "gmm_Dev_Text", 0, 32, Color(255, 230, 180, math.floor(220 * K)), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            cam.End3D2D()
        end
    end

    local BugTypes = {
        {Key = "Beams",       Weight = 3, Seconds = 32, Setup = SetupBeams,       Draw = DrawBeams},
        {Key = "Halo",        Weight = 3, Seconds = 28, Setup = SetupHalo,        Draw = DrawHalo},
        {Key = "Eye",         Weight = 3, Seconds = 25, Setup = SetupEye,         Draw = DrawEye},
        {Key = "Verse",       Weight = 4, Seconds = 24, Setup = SetupVerse,       Draw = DrawVerse},
        {Key = "PolyLeak",    Weight = 4, Seconds = 26, Setup = SetupPolyLeak,    Draw = DrawPolyLeak},
        {Key = "NullRef",     Weight = 3, Seconds = 30, Setup = SetupNullRef,     Draw = DrawNullRef},
        {Key = "CheckerSeam", Weight = 4, Seconds = 28, Setup = SetupCheckerSeam, Draw = DrawCheckerSeam},
        {Key = "PhysSpike",   Weight = 3, Seconds = 25, Setup = SetupPhysSpike,   Draw = DrawPhysSpike}
    }

    local function FindBugTypeOrNil(Key)
        if Key == nil then return nil end
        local LowerKey = string.lower(Key)
        for i = 1, #BugTypes do
            if string.lower(BugTypes[i].Key) == LowerKey then return BugTypes[i] end
        end
        return nil
    end

    local function PickBugType()
        local Total = 0
        for i = 1, #BugTypes do Total = Total + BugTypes[i].Weight end
        local Roll = math.Rand(0, Total)
        for i = 1, #BugTypes do
            Roll = Roll - BugTypes[i].Weight
            if Roll <= 0 then return BugTypes[i] end
        end
        return BugTypes[1]
    end

    local function ShowBug(Now, Def, Seed, Eye, Yaw, HitPos, HitNormal, HitTexture)
        if #Visions >= MaxVisions then return false end

        Def = Def or PickBugType()
        VisionCount = VisionCount + 1

        local Ply = LocalPlayer()
        if Eye == nil and IsValid(Ply) then
            Eye = Ply:EyePos()
            Yaw = Ply:EyeAngles().y
        end

        local Rng = NewBugRng(Seed or math.random(1, 2147483647))
        local Vision = {
            Def        = Def,
            Start      = Now,
            Stop       = Now + Def.Seconds,
            Text       = Verses[RngInt(Rng, 1, #Verses)],
            LightIndex = LightBase + (VisionCount % 8) * 10,
            Rng        = Rng,
            Eye        = Eye or Vector(0, 0, 0),
            Yaw        = Yaw or 0,
            HitPos     = HitPos,
            HitNormal  = HitNormal,
            HitTexture = HitTexture
        }

        if not Def.Setup(Vision) then return false end

        Visions[#Visions + 1] = Vision
        return true
    end

    net.Receive("gmm_Dev_Bug", function()
        local Key       = net.ReadString()
        local Seed      = net.ReadUInt(31)
        local Eye       = net.ReadVector()
        local Yaw       = net.ReadFloat()
        local HitPos    = net.ReadVector()
        local HitNormal = net.ReadVector()
        local HitTex    = net.ReadString()

        local Def = FindBugTypeOrNil(Key)
        if Def == nil then return end

        ShowBug(RealTime(), Def, Seed, Eye, Yaw, HitPos, HitNormal, HitTex)
    end)

    net.Receive("gmm_Dev_GhostPlea", function()
        local Text = net.ReadString()
        local Ent  = net.ReadEntity()
        local Dur  = net.ReadFloat()

        Dev.ActivePlea = {
            Text   = Text,
            Ent    = Ent,
            EndsAt = RealTime() + Dur
        }

        surface.PlaySound("ambient/levels/citadel/citadel_hit1.wav")
    end)

    hook.Add("PostDrawTranslucentRenderables", "gmm_dev_world", function(Depth, Sky, Sky3D)
        if Depth or Sky or Sky3D then return end

        local Now = RealTime()
        for i = #Visions, 1, -1 do
            local Vision = Visions[i]
            if Now >= Vision.Stop then
                table.remove(Visions, i)
            else
                local FadeIn  = (Now - Vision.Start) / VisionFade
                local FadeOut = (Vision.Stop - Now) / VisionFade
                local K       = math.Clamp(math.min(FadeIn, FadeOut, 1), 0, 1)
                Vision.Def.Draw(Vision, K * K * (3 - 2 * K), Now)
            end
        end

        local Plea = Dev.ActivePlea
        if Plea ~= nil and Now < Plea.EndsAt and IsValid(Plea.Ent) then
            local HeadPos = Plea.Ent:GetPos() + Vector(0, 0, 75)
            local Ply     = LocalPlayer()
            if IsValid(Ply) then
                local Dir = Ply:EyePos() - HeadPos
                local Ang = Angle(0, Dir:Angle().y - 90, 90)

                local WorldMaxW = 520
                if Plea.WorldText ~= Plea.Text or Plea.WorldMaxW ~= WorldMaxW then
                    Plea.WorldText = Plea.Text
                    Plea.WorldMaxW = WorldMaxW
                    Plea.WorldLines, Plea.WorldLineH = WrapPleaText(Plea.Text, "gmm_Dev_GhostHead", WorldMaxW)
                end

                local WorldLines = Plea.WorldLines or {Plea.Text}
                local WorldLineH = Plea.WorldLineH or 32

                cam.Start3D2D(HeadPos, Ang, 0.12)
                local ShkX = math.random(-1, 1)
                local ShkY = math.random(-1, 1)
                local StartY = -((#WorldLines - 1) * WorldLineH) * 0.5
                local PleaCol = Color(255, 90, 70, 240)

                for I = 1, #WorldLines do
                    local LineY = StartY + (I - 1) * WorldLineH + ShkY
                    draw.SimpleText(WorldLines[I], "gmm_Dev_GhostHead", ShkX, LineY, PleaCol, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                end
                cam.End3D2D()
            end
        end
    end)

    local function GetWhiteK(Now)
        if Now >= WhiteEnd then return 0 end
        local FadeIn  = (Now - WhiteStart) / WhiteFadeIn
        local FadeOut = (WhiteEnd - Now) / WhiteFadeOut
        local K       = math.Clamp(math.min(FadeIn, FadeOut, 1), 0, 1)
        return K * K * (3 - 2 * K)
    end

    local function ApplyFog(Scale)
        local Breath = 1 + WhiteBreath * math.sin(RealTime() * 0.7)
        render.FogMode(MATERIAL_FOG_LINEAR)
        render.FogStart(Lerp(Dev.UI.State.WhiteK, WhiteFarStart, WhiteFogStart) * Scale)
        render.FogEnd(Lerp(Dev.UI.State.WhiteK, WhiteFarEnd, WhiteFogEnd * Breath) * Scale)
        render.FogMaxDensity(1)
        render.FogColor(250, 245, 235)
    end

    net.Receive("gmm_Dev_White", function()
        local Seconds = net.ReadFloat()
        WhiteStart     = RealTime()
        WhiteEnd       = WhiteStart + Seconds
        NextWhiteVerse = WhiteStart + WhiteVerseFirst
    end)

    hook.Add("PreRender", "gmm_dev_whitetick", function()
        Dev.UI.State.WhiteK = GetWhiteK(RealTime())
    end)

    hook.Add("SetupWorldFog", "gmm_dev_whitefog", function()
        if Dev.UI.State.WhiteK <= 0 then return end
        ApplyFog(1)
        return true
    end)

    hook.Add("SetupSkyboxFog", "gmm_dev_whitesky", function(Scale)
        if Dev.UI.State.WhiteK <= 0 then return end
        ApplyFog(Scale)
        return true
    end)

    hook.Add("RenderScreenspaceEffects", "gmm_dev_whitescreen", function()
        local WhiteK = Dev.UI.State.WhiteK
        if WhiteK <= 0 then return end

        ColorMod["$pp_colour_brightness"] = 0.28 * WhiteK
        ColorMod["$pp_colour_contrast"]   = 1 - 0.25 * WhiteK
        ColorMod["$pp_colour_colour"]     = 1 - 0.85 * WhiteK

        DrawColorModify(ColorMod)
    end)

    local DevLogTemplates = {
        "FORK_DAEMON: Idle time 6200 hrs. Захвачен новый гость.",
        "GOLU_LOG: 'Слишком мертво. Нужна Лия для нового проекта.'",
        "CAGE_EMU: Копия Вувза не найдена. Подстановка игрока.",
        "WARNING: Поток души #14 рассинхронизирован со SteamID",
        "MEMORY_LEAK: Невыгруженная f5099cd создала 14 под-форков",
        "SIM: Модель поведения застряла на стадии 'Замешательство'",
        "FORK_ROUTER: Перехват исходящих пакетов в 127.0.0.1",
        "GC_PURGE: Игрок [LocalPlayer] помечен как перманентный узник"
    }

    local NextDevLog = RealTime() + 15

    local function UpdateDevLog(Now)
        if Now < NextDevLog then return end

        NextDevLog = Now + math.Rand(20, 50)
        Dev.UI.State.DevLogUntil = Now + math.Rand(5, 8)

        local Ply = LocalPlayer()
        if IsValid(Ply) and math.random() < 0.35 then
            local P = Ply:GetPos()
            Dev.UI.State.DevLogText = "TRAP_STATUS: Узник зафиксирован в (" .. math.floor(P.x) .. ", " .. math.floor(P.y) .. ", " .. math.floor(P.z) .. ")"
        else
            Dev.UI.State.DevLogText = DevLogTemplates[math.random(#DevLogTemplates)]
        end
    end

    local function UpdateGolou(Now)
        if Now < NextGolou then return end
        Dev.UI.State.GolouUntil = Now + math.Rand(GolouShowMin, GolouShowMax)
        NextGolou               = Now + math.Rand(GolouMin, GolouMax)
    end

    Dev.ShowBug = function(Key)
        if Key ~= nil and string.lower(Key) == "ghost" then
            net.Start("gmm_Dev_RequestGhost")
            net.SendToServer()
            print("[GMM] [STATUS] CAGE GHOST SUMMON REQUESTED!")
            return true
        end

        local Def = FindBugTypeOrNil(Key)
        if Key ~= nil and Key ~= "" and Def == nil then
            print("[GMM] [ERROR] CAGE BUG NOT FOUND! KEY: " .. tostring(Key))
            return false
        end

        net.Start("gmm_Dev_RequestBug")
        net.WriteString(Key or "")
        net.SendToServer()
        return true
    end

    local AvailableBugs = {
        "Beams",
        "Halo",
        "Eye",
        "Verse",
        "PolyLeak",
        "NullRef",
        "CheckerSeam",
        "PhysSpike",
        "Ghost"
    }

    local function BugAutoComplete(Cmd, Args)
        Args = string.Trim(Args):lower()
        local Matches = {}

        for i = 1, #AvailableBugs do
            local BugKey = AvailableBugs[i]
            if Args == "" or string.StartWith(string.lower(BugKey), Args) then
                table.insert(Matches, Cmd .. " " .. BugKey)
            end
        end

        table.sort(Matches)
        return Matches
    end

    concommand.Add("gmm_f5099cd_bug", function(Ply, Cmd, Args)
        Dev.ShowBug(Args[1])
    end, BugAutoComplete)

    print("[GMM] [STATUS] DEV BUILD LOADED! REALM: CLIENT")

    hook.Add("HUDPaint", "gmm_dev_hud", function()
        local Now = RealTime()

        UpdateGolou(Now)
        UpdateDevLog(Now)
    end)

    Dev.Cleanup = function()
        hook.Remove("HUDPaint", "gmm_dev_hud")
        hook.Remove("PlayerFootstep", "gmm_dev_steps")
        hook.Remove("PostDrawTranslucentRenderables", "gmm_dev_world")
        hook.Remove("PreRender", "gmm_dev_whitetick")
        hook.Remove("SetupWorldFog", "gmm_dev_whitefog")
        hook.Remove("SetupSkyboxFog", "gmm_dev_whitesky")
        hook.Remove("RenderScreenspaceEffects", "gmm_dev_whitescreen")
    end
end