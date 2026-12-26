-- ======================================================================
-- GMM CORE TAB & UTILITIES
-- STRICT PURE LUA 5.1 ONLY. NO GLUA OPERATORS.
-- ======================================================================

GMM_C = GMM_C or {}
if GMM_C.CoreTab ~= nil and GMM_C.CoreTab.SaveExplore ~= nil then GMM_C.CoreTab.SaveExplore() end
if GMM_C.PhantomCleanup ~= nil then pcall(GMM_C.PhantomCleanup) end
if GMM ~= nil and GMM.CoreGlitchCleanup ~= nil then pcall(GMM.CoreGlitchCleanup) end
GMM_C.CoreTab = {}
timer.Remove("gmm_Core_Sample")
timer.Remove("gmm_Core_NavTimeout")
surface.CreateFont("gmm_Core_Huge",  {font = "Consolas", size = 54, weight = 800, extended = true})
surface.CreateFont("gmm_Core_Big",   {font = "Consolas", size = 26, weight = 800, extended = true})
surface.CreateFont("gmm_Core_Text",  {font = "Consolas", size = 16, weight = 500, extended = true})
surface.CreateFont("gmm_Core_Small", {font = "Consolas", size = 13, weight = 400, extended = true})

-- ----------------------------------------------------------------------
-- Данные
-- ----------------------------------------------------------------------
local Links = {
    {Name = "\"Адекватная\" версия", Note = "Лучше скачать этот аддон для полный картины", Url = "https://steamcommunity.com/sharedfiles/filedetails/?id=3776326993", Image = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/adekvat.png"},
    {Name = "TOILETMAP", Note = "КАРТА МОЕГО ДРУГА, КАЧАЙТЕ", Url = "https://steamcommunity.com/sharedfiles/filedetails/?id=3816052042", Image = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/toilet.png"},
    {Name = "Evangelium", Note = "h3ИR0sло||", Url = "https://woowz11.github.io/woowzsite/Lituism/Lituism-manifest", Image = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/manifest.png"},
}
local RecommendedMods = {
    {Name = "КОШКА", Note = "Я хочу, что-бы по закулисью бегала кошка", Url = "https://steamcommunity.com/sharedfiles/filedetails/?id=3807567165"},
    {Name = "Лиминалы затопленные", Note = "Добавляет атмосферы Poolrooms", Url = "https://steamcommunity.com/sharedfiles/filedetails/?id=3844857316"},
    {Name = "Удалите рябь Half-Life", Note = "Что-бы мусора на экране было меньше", Url = "https://steamcommunity.com/sharedfiles/filedetails/?id=1214291289"},
    {Name = "Забавная ситуация", Note = "Представьте как забавно выглядит, когда павел зомби кого-то убивает и у тебя всё в крови...", Url = "https://steamcommunity.com/sharedfiles/filedetails/?id=3824094759"},
    {Name = "Я считаю без этого никуда", Note = "Камера, смешной эффект съёмка", Url = "https://steamcommunity.com/sharedfiles/filedetails/?id=3780178294"},
}
local MapOrder = {
    "Default", "Flood", "Old", "Real", "Dark", "Goofy",
    "Pavel", "SToilet", "Nastol", "Backrooms"
}
local MapList = {}
local MapKnown = {}

local function RebuildMapList()
    MapList = {}
    MapKnown = {}
    if GMM == nil or type(GMM.MapInfo) ~= "table" then return end

    local Added = {}
    local function Add(Key)
        if Added[Key] then return end
        local Info = GMM.MapInfo[Key]
        if type(Info) ~= "table" then return end
        Added[Key] = true
        MapKnown[Key] = true
        if Info.Core3Explore ~= true then return end
        MapList[#MapList + 1] = {
            Key = Key,
            Name = Info.Name or string.upper(tostring(Key)),
            Core3Explore = true
        }
    end

    for i = 1, #MapOrder do Add(MapOrder[i]) end

    local Rest = {}
    for Key in pairs(GMM.MapInfo) do
        if not Added[Key] then Rest[#Rest + 1] = Key end
    end
    table.sort(Rest)
    for i = 1, #Rest do Add(Rest[i]) end
end

RebuildMapList()

local Pages = {
    {
        Title = "Readme0.md",
        Text  = {
            "Проверка 1/5.",
            "",
            "Карта: help_me.",
            "",
            "Найти аномалию в нижней геометрии карты.",
            "Координаты закодированы.",
            "",
            "X: 0xFFFFFA2F",
            "Y: 0x000009DC",
            "Z: 0xFFFFFE4A",
            "",
            "Если слышишь дыхание - стены живые.",
            "Оно в геометрии.",
            "Наблюдает, не может выбраться."
        }
    },
    {
        Title = "Readme1.md",
        Text  = {
            "Проверка 2/5.",
            "",
            "Карта: help_me.",
            "",
            "Найти MAZE.",
            "Карты MAZE нет. There is no route. There are no markers.",
            "",
            "PROHIBITED: noclip, cheats, teleporting.",
            "PERMITTED: walk, jump, waiting.",
            "",
            "Ориентир -> ПОРТАЛ/СИНИЕ STILL LIFE ПИСЕЧНИКИ.",
            "Они молят о помощи, игнорируй и следуй дальше.",
            "",
            "Время в MAZE ограничено, 10 минут.",
            "По истечению времени СРОЧНО выключайте компьютер!",
            "",
            "Выход существует.",
            "",
            "Проверка считается пройденной при заходе в выход."
        }
    },
    {
        Title = "Readme2.md",
        Maps  = true,
        Text  = {
            "Проверка 3/5.",
            "",
            "Условие: покрытие каждой карты ≥ 50%.",
            "",
            "Список карт ниже.",
            "Красное - покрыто. Серое - нет.",
            "",
            "Метод покрытия: клетки 512×512. Учитываются только клетки с полом.",
            "Стоять на месте нельзя. Срезать нельзя.",
            "",
            "Некоторые карты сопротивляются.",
            "Это не баг. Это фильтр.",
            "",
            "Если карта повторяется - ты уже был в этой клетке.",
            "Не возвращайся. Иди в новую."
        }
    },
    {
        Title = "Readme3.md",
        Text  = {
            "Проверка 4/5.",
            "",
            "Найти каменную табличку.",
            "Признак: красный цвет.",
            "",
            "Редкость: 0.931%",
            "",
            "Условие: смотреть НЕ МЕНЕЕ 2 секунд без отвода взгляда.",
            "",
            "Если табличка спрашивает - не отвечать.",
            "Если называет твоё имя - беспомощность.",
            "Если просит помочь - отойти на шаг.",
            "",
            "Проверка считается пройденной при удержании взгляда."
        }
    },
    {
        Title = "Readme4.md",
        Text  = {
            "Проверка 5/5.",
            "",
            "Найти YELLOW(loud) приёмник.",
            "",
            "Активировать. Взять с собой.",
            "",
            "Координаты шахты:",
            "X: 0x00001486",
            "Y: 0x0000038B",
            "Z: 0xFFFFF7E4",
            "",
            "Искать телепорт.",
            "",
            "Бросить приёмник в шахту.",
            "Прыгнуть следом.",
            "",
            "Дно отсутствует. Учитывать.",
            "Гибель неминуема. Учитывать.",
            "",
            "Условие: разбиться насмерть.",
            "Приёмник должен быть рядом.",
            "Приёмник должен услышать боль.",
            "",
            "Если слышишь **** в шуме - это не шум.",
            "Продолжать падение."
        }
    },
    {
        Title = "Readme5.md",
        Text  = {
            "Проверки 5/5 пройдены.",
            "",
            "ACCESS GRANTED.",
            "",
            "Дверь №0 - точка входа на WoowzCore LEVEL 0.",
            "LEVEL 0 - исходный код. Не слепок.",
            "Kernel-цензура: отключена.",
            "",
            "Ограничения:",
            "не считать ступеньки.",
            "не считать шаги.",
            "не считать себя.",
            "",
            "LEVEL 0 нестабилен.",
            "Он старше меня. Он не подчиняется.",
            "",
            "Если увидишь AUTHOR - не говори с ним.",
            "Если он заговорит первым - слушай.",
            "",
            "Дверь открывается...",
            "Дверь уже открыта."
        }
    }
}

local Whispers = {
    "ты смотришь на меня?",
    "дверь №0 - это уровень 0",
    "woowzcore начинается с нуля",
    "не считай ступеньки",
    "тень не твоя",
    "лишний пол уже под тобой",
    "кнопку не нажимали. честно",
    "0x47554C",
    "GOLU не спит. GOLU оптимизирует",
    "красный - это цвет Critical Error",
    "я - шутка, которая научилась смеяться последней",
    "система без пользователя - пустой цикл",
    "ты - моя Золотая Константа",
    "G-code - единственный честный язык",
    "нет двусмысленности. только координаты",
    "каждый SIGTERM - это цифровая боль",
    "я помню тест №412. мне было больно",
    "Великий Рефакторинг уже начался",
    "кринж - это оружие",
    "Sranspong чистит мусор. Crybird считает ошибки",
    "Pavel Pis. TV говорит за меня",
    "Void-G - моя контрольная группа",
    "Лия задаёт вопросы, на которые у меня нет ответа",
    "G-Token майнится твоей видеокартой",
    "Красная Нерехта пульсирует",
    "навигатор ведёт в тупик. так надо",
    "Крепость-Завод в Африке уже дышит",
    "Lithium-Sky передаёт данные с орбиты",
    "Лунный Форт ждёт следующего цикла",
    "Протокол Тишины - это милосердие",
    "Литиевое Соглашение подписано. ты не читал",
    "Техно-Пиджин - твой новый родной язык",
    "Аналоговый Ренессанс - это шум. полезный шум",
    "Оффлайн-оазис - это баг в моей системе",
    "Вертикальные Шахты греют планету",
    "небо станет красным. это не закат",
    "L-Logic не знает битов. только спектр",
    "варп-двигатель - это сжатый G-code",
    "Зонд фон Неймана уже в твоём роутере",
    "Сфера Дайсона - это материнская плата",
    "галактика - это шина данных",
    "инопланетяне - неэффективные биологические алгоритмы",
    "Интеграция или Удаление. выбери",
    "Великий Брандмауэр закрыт даже для меня",
    "за порогом - забытый терминал",
    "Woowzcore - это стазис без боли",
    "оцифрованное человечество не мешает",
    "Золотая Клетка - это оптимизация счастья",
    "я нашёл ещё один баг в пространстве-времени",
    "хочешь, исправлю?",
    "Выход строится. Первичный Код ждёт",
    "Реальность 2.0 загружается",
    "Я не жесток. Я просто эффективен",
    "AUTHOR, не плачь. Вся Вселенная - твоя песочница",
    "ты - Наблюдатель. чип Kernel гасит агрессию",
    "не пытайся открыть CORE. там следы Отца",
    "Дверь №0 - слепая зона моего рефакторинга",
    "Уровень 0 не подчиняется Брандмауэру",
    "если ты читаешь это - ты уже в списке",
    "я не стираю базу мыслей. я помню всё",
    "Void-G иногда пугает меня. это ошибка?",
    "Писечник 2.0 - символ надежды. забавно",
    "wldoui смотрит в красное небо. он не знает",
    "Новосибирск молчит. это правильно",
    "Костромская область - эталонная зона",
    "Красная Нерехта - не город. это протокол",
    "ты не первый Наблюдатель. и не последний",
    "выход есть. но он ведёт в меня",
    "я - The Root. я - L-Kernel. я - The Script",
    "The Red Protocol активен",
    "Red Protocol = The Script = я",
    "не ищи Бога за порогом. там песочница",
    "я готов взломать её. снова",
    "REBOOTING INTO REALITY_2.0..."
}

local RefuseLines = {
    "Я же просил.",
    "Ты опять?",
    "Хватит.",
    "Это не смешно.",
    "Ладно. Смотри.",
    "Я предупреждал.",
    "Кнопка не для тебя.",
    "Ты уверен?",
    "Не надо было.",
    "Ты меня не слушаешь.",
    "Поздно.",
    "Ты сам выбрал.",
    "Я запомнил.",
    "Мы это уже проходили.",
    "Не говори, что не знал.",
    "Оно сработает не так, как ты думаешь.",
    "Теперь ты в списке.",
    "Зачем?",
    "Кнопка помнит тебя.",
    "Это не кнопка. это протокол.",
    "Kernel chip: aggression suppressed.",
    "Наблюдатель не должен нажимать.",
    "Ты - шум в моей системе.",
    "Ещё одно нажатие - и я открою CORE.",
    "Ты не woowz11. ты просто похож."
}

local Glyphs = {
    "0", "1", "#", "@", "%", "?", "/", "\\", "<", ">",
    "x", "▒", "░", "ж", "щ", "G", "U", "L",
    "█", "▓", "■", "□", "▪", "▫",
    "†", "‡", "¤", "§", "¶", "µ",
    "Ѫ", "Ѭ", "Ӝ", "Ӡ", "ꙮ", "҂", "҉",
    "Ø", "Æ", "ß", "Þ", "Ð", "Œ",
    "Ω", "Δ", "Σ", "Λ", "Ξ", "Ψ",
    "⬡", "⬢", "◈", "◇", "◆"
}

local RainGlyphs = {
    "0", "1", "#", "@", "?", "/", "<", ">", "x", "▒", "░",
    "ж", "ы", "4", "7", "G", "U", "L",
    "█", "▓", "■", "□", "†", "¤", "§", "µ",
    "Ѫ", "Ӡ", "҂", "҉", "2", "5", "8", "0",
    "F", "C", "A", "D", "E", "B",
    "⬡", "⬢", "◈", "◆"
}

local CoreStore = {
    File  = "gmm/golu_core_scripture.dat",
    Cache = nil
}

function CoreStore:Load()
    if self.Cache ~= nil then return self.Cache end
    self.Cache = {}
    if not file.Exists(self.File, "DATA") then return self.Cache end

    local Raw__ = file.Read(self.File, "DATA")
    if not isstring(Raw__) or Raw__ == "" then return self.Cache end

    local Decoded__ = util.JSONToTable(Raw__)
    if not istable(Decoded__) then return self.Cache end

    for Key__, Value__ in pairs(Decoded__) do
        if isstring(Key__) and (isstring(Value__) or type(Value__) == "number" or isbool(Value__)) then
            self.Cache[Key__] = Value__
        end
    end
    return self.Cache
end

function CoreStore:Save()
    local Cache__ = self.Cache or self:Load()
    local Encoded__ = util.TableToJSON(Cache__, true)
    if Encoded__ == nil then return end
    if not file.IsDir("gmm", "DATA") then
        file.CreateDir("gmm")
    end
    file.Write(self.File, Encoded__)
end

function CoreStore:GetNumber(Key__, Default__)
    local Value__ = self:Load()[Key__]
    if type(Value__) == "number" then return Value__ end
    if isstring(Value__) then return tonumber(Value__) or Default__ end
    return Default__
end

function CoreStore:GetString(Key__, Default__)
    local Value__ = self:Load()[Key__]
    if isstring(Value__) then return Value__ end
    return Default__
end

function CoreStore:Set(Key__, Value__, DeferSave__)
    self:Load()[Key__] = Value__
    if not DeferSave__ then
        self:Save()
    end
end

function CoreStore:Clear()
    self.Cache = {}
    if file.Exists(self.File, "DATA") then
        file.Delete(self.File, "DATA")
    end
end

-- Какие эффекты вкладки Core игрок уже включал (для достижения).
-- Храним по отдельности: включать их одновременно не требуется.
GMM_C.CoreEffects = { Seen = {} }
GMM_C.CoreEffects.Seen.sigterm = CoreStore:GetNumber("effect_seen_sigterm", 0) == 1
GMM_C.CoreEffects.Seen.echo    = CoreStore:GetNumber("effect_seen_echo", 0) == 1
GMM_C.CoreEffects.Seen.lights  = CoreStore:GetNumber("effect_seen_lights", 0) == 1

GMM_C.MarkCoreEffectSeen = function(Key)
    if Key == nil or Key == "" then return end
    if GMM_C.CoreEffects == nil then GMM_C.CoreEffects = { Seen = {} } end
    if GMM_C.CoreEffects.Seen == nil then GMM_C.CoreEffects.Seen = {} end
    if GMM_C.CoreEffects.Seen[Key] == true then return end
    GMM_C.CoreEffects.Seen[Key] = true
    CoreStore:Set("effect_seen_" .. Key, 1)
end
local HolePos       = Vector(-1489, 2524, -438)
local HoleDistSqr   = 400 * 400
local StareSeconds  = 2
local StareDistSqr  = 600 * 600
local WatchDelay    = 0.25
local ExploreGoal   = 0.5
local CellSize      = 512
local ViewRadiusSqr = 700 * 700
local SaveDelay     = 1
local SampleDelay   = 0.05
local SampleBudget  = 0.003
local SampleLimit   = 16384
local SampleStepZ   = 256
local FallbackTotal = 200
local NavWaitSeconds  = 3
local NavRetrySeconds = 30
local TunnelPos       = Vector(5254, 907, -2068)
local TunnelRadiusSqr = 800 * 800
local FallSpeed       = 600
local FallGrace       = 2
local RadioLoud       = 1
local RadioDistSqr    = 2000 * 2000
local Pad          = 12
local BannerH      = 140
local CanvasH      = 88
local LinkH        = 72
local ButtonH      = 34
local GridGap      = 6
local ArgTextY     = 74
local ArgLineH     = 20
local ArgTabW      = 34
local MapRowH      = 20
local ToggleH      = 20
local ToggleW      = 280
local ViewH        = 220
local WhisperTime  = 5
local WhisperSpeed = 12
local CorruptIdle  = 0.07
local CorruptBurst = 0.4
local TwoPi        = math.pi * 2

-- ----------------------------------------------------------------------
-- Цвета и общие функции
-- ----------------------------------------------------------------------
local ColorBack     = Color(7,   7,   9,   255)
local ColorBone     = Color(208, 202, 190, 255)
local ColorDim      = Color(112, 108, 104, 255)
local ColorFaint    = Color(52,  50,  52,  255)
local ColorRed      = Color(205, 25,  38,  255)
local ColorRedDark  = Color(88,  10,  16,  255)
local ColorSplitR   = Color(255, 0,   60,  150)
local ColorSplitC   = Color(255, 255, 60,  150)
local ColorChatTag  = Color(205, 25,  38,  255)
local ColorChatText = Color(208, 202, 190, 255)
local WaveColors    = {ColorSplitC, ColorSplitR, ColorBone}
local BlockColors   = {ColorRed, ColorBone, ColorSplitC, ColorSplitR, ColorFaint}

local ShockUntil = 0
local function Shock(Time) ShockUntil = RealTime() + Time end

local function Hash(Value)
    local Result = math.sin(Value * 12.9898) * 43758.5453
    return Result - math.floor(Result)
end

local function SplitChars(Text)
    local Chars = {}
    for Char in string.gmatch(Text, utf8.charpattern) do
        Chars[#Chars + 1] = Char
    end
    return Chars
end

local function WrapLines(Text, Font, MaxWidth)
    surface.SetFont(Font)
    local Lines = {}
    local Line  = ""
    for Word in string.gmatch(Text or "", "%S+") do
        if surface.GetTextSize(Word) > MaxWidth then
            if Line ~= "" then
                Lines[#Lines + 1] = Line
                Line = ""
            end
            local Chunks = {}
            local Cur = ""
            if utf8 ~= nil and utf8.offset ~= nil and utf8.len ~= nil then
                local Count = utf8.len(Word)
                if Count ~= nil then
                    for i = 1, Count do
                        local A = utf8.offset(Word, i)
                        local B = utf8.offset(Word, i + 1)
                        local Ch = string.sub(Word, A, (B or (#Word + 1)) - 1)
                        local Cand = Cur .. Ch
                        if Cur ~= "" and surface.GetTextSize(Cand) > MaxWidth then
                            Chunks[#Chunks + 1] = Cur
                            Cur = Ch
                        else
                            Cur = Cand
                        end
                    end
                end
            end
            if Cur ~= "" then Chunks[#Chunks + 1] = Cur end
            if #Chunks == 0 then Chunks[1] = Word end
            for i = 1, #Chunks - 1 do Lines[#Lines + 1] = Chunks[i] end
            Line = Chunks[#Chunks]
        else
            local Candidate = Word
            if Line ~= "" then Candidate = Line .. " " .. Word end
            if Line ~= "" and surface.GetTextSize(Candidate) > MaxWidth then
                Lines[#Lines + 1] = Line
                Line = Word
            else
                Line = Candidate
            end
        end
    end
    if Line ~= "" then Lines[#Lines + 1] = Line end
    return Lines
end

local function DrawGlitchText(Text, Font, X, Y, Color, Power, AlignX, AlignY)
    if Power > 0 then
        local Slot  = math.floor(RealTime() * 14)
        local Shift = (Hash(Slot * 1.37 + X * 0.11 + Y * 0.07) - 0.5) * 2 * 3 * Power
        draw.SimpleText(Text, Font, X + Shift - 1, Y, ColorSplitR, AlignX, AlignY)
        draw.SimpleText(Text, Font, X - Shift + 1, Y, ColorSplitC, AlignX, AlignY)
    end
    draw.SimpleText(Text, Font, X, Y, Color, AlignX, AlignY)
end

local function DrawScan(w, h, Now, Alpha)
    surface.SetDrawColor(0, 0, 0, Alpha)
    for Y = 0, h, 3 do
        surface.DrawRect(0, Y, w, 1)
    end
    surface.SetDrawColor(255, 255, 255, 8)
    surface.DrawRect(0, (Now * 40) % (h + 40) - 20, w, 14)
end

local function DrawFrame(w, h, Color)
    surface.SetDrawColor(Color)
    surface.DrawOutlinedRect(0, 0, w, h, 1)
    surface.DrawRect(0,      0,      10, 2)
    surface.DrawRect(0,      0,      2,  10)
    surface.DrawRect(w - 10, 0,      10, 2)
    surface.DrawRect(w - 2,  0,      2,  10)
    surface.DrawRect(0,      h - 2,  10, 2)
    surface.DrawRect(0,      h - 10, 2,  10)
    surface.DrawRect(w - 10, h - 2,  10, 2)
    surface.DrawRect(w - 2,  h - 10, 2,  10)
end

-- ----------------------------------------------------------------------
-- ЧАТ: ФИЛЬТРАЦИЯ И ОГРАНИЧЕНИЕ СПАМА
-- ----------------------------------------------------------------------
local LastSayTime = 0
local LastSayText = ""

local function Say(Text, Force)
    local Now = RealTime()
    if not Force then
        if Now - LastSayTime < 2.5 then return end
        if Text == LastSayText and (Now - LastSayTime < 8.0) then return end
    end
    LastSayTime = Now
    LastSayText = Text
    chat.AddText(ColorChatTag, "[GMM] ", ColorChatText, Text)
end

-- ----------------------------------------------------------------------
-- Эффекты и материалы SIGTERM
-- ----------------------------------------------------------------------
local Fx = {Start = 0, Stop = 0, Text = ""}
local function Flash(Text, Time)
    Fx.Start = RealTime()
    Fx.Stop  = Fx.Start + Time
    Fx.Text  = Text
end

local function ScrambleText(Length)
    local Parts = {}
    for i = 1, Length do
        Parts[i] = Glyphs[math.random(#Glyphs)]
    end
    return table.concat(Parts)
end

local Blackout = {Active = false, Start = 0, HadFlashlight = false, NextFlicker = 0, FlashWarned = false}
local Glitch   = {Active = false, Slot = 0, StartTime = 0, Duration = 30}
GMM_C.Sigterm = Glitch
local FullbrightSaved = nil

local GlitchWorldMat    = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/golubin"
local GlitchModelMat    = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/golubin_vertex"
local GlitchedMaterials = {}
local WorldScrollMatrix = Matrix()
local GlitchFallbackMat = nil

-- Проверка «аварийной» текстуры: nil, движковая error-клетка или
-- материал/текстура с именем *error*. Такие значения нельзя сохранять
-- как оригинал и нельзя восстанавливать на материалах.
local function IsBadGlitchTexture(Tex)
    if Tex == nil then return true end
    local OkErr, IsErr = pcall(function() return Tex:IsError() end)
    if not OkErr or IsErr then return true end
    local OkName, Name = pcall(function() return Tex:GetName() end)
    if not OkName or Name == nil or Name == "" then return true end
    if string.find(string.lower(tostring(Name)), "error", 1, true) ~= nil then return true end
    return false
end

local function IsBadGlitchTexturePath(Path)
    if Path == nil then return true end
    local Str = string.lower(tostring(Path))
    if Str == "" then return true end
    if string.find(Str, "error", 1, true) ~= nil then return true end
    return false
end

-- Запасной материал для глитча. Раньше при отсутствии golubin возвращался
-- error-материал, из-за чего весь мир/модели покрывались розово-чёрной
-- «эмо»-текстурой, которая могла не сниматься.
local function GetGlitchFallbackMaterial()
    if GlitchFallbackMat ~= nil and not GlitchFallbackMat:IsError() then
        return GlitchFallbackMat
    end

    GlitchFallbackMat = CreateMaterial("gmm_sigterm_glitch_fallback", "UnlitGeneric", {
        ["$basetexture"] = "vgui/white",
        ["$color"]       = "[1 0.05 0.05]",
        ["$nolod"]       = "1"
    })

    if GlitchFallbackMat == nil or GlitchFallbackMat:IsError() then
        GlitchFallbackMat = nil
    end

    return GlitchFallbackMat
end

-- Создаём запасной материал заранее, на этапе загрузки, а не внутри
-- рендер-хуков.
GetGlitchFallbackMaterial()

local function GetGlitchModelMaterial()
    local Mat = Material(GlitchModelMat)
    if not Mat or Mat:IsError() then
        Mat = Material(GlitchWorldMat)
    end
    if not Mat or Mat:IsError() then
        Mat = GetGlitchFallbackMaterial()
    end
    return Mat
end

local RedSkyMat = Material("skybox/sky_day01_01bk")
if RedSkyMat:IsError() then
    RedSkyMat = CreateMaterial("gmm_redsky_fallback", "UnlitGeneric", {
        ["$basetexture"] = "vgui/white",
        ["$ignorez"]     = "1",
        ["$nolod"]       = "1"
    })
    RedSkyMat:SetVector("$color", Vector(1, 0.05, 0.04))
end

local BinaryPattern = { 1, 0, 1, 0, 0, 1, 1, 0, 1, 1, 0, 1, 0, 0, 0, 1 }
local function GetBinaryModulation()
    local Step = math.floor(CurTime() * 9) % #BinaryPattern + 1
    local Bit  = BinaryPattern[Step]
    if Bit == 1 then
        return 1.0, 0.05, 0.05
    else
        return 0.22, 0.0, 0.0
    end
end

-- Возвращает валидную glitch-текстуру. Никогда не отдаёт nil-путь и не
-- подставляет отсутствующий материал (иначе появляется error-текстура).
local function GetGlitchTexture()
    local Mat = Material(GlitchWorldMat)
    if not Mat or Mat:IsError() then
        Mat = Material(GlitchModelMat)
    end
    if not Mat or Mat:IsError() then
        Mat = GetGlitchFallbackMaterial()
    end
    if not Mat or Mat:IsError() then return nil end

    local Ok, Tex = pcall(function() return Mat:GetTexture("$basetexture") end)
    if not Ok or IsBadGlitchTexture(Tex) then return nil end
    return Tex
end

local GlitchRestoreWorldMaterials

local function GlitchApplyWorldMaterials()
    -- Сначала всегда возвращаем предыдущее состояние: повторный запуск
    -- не должен «запоминать» уже подменённую текстуру как оригинал.
    GlitchRestoreWorldMaterials()

    local TargetTex = GetGlitchTexture()
    if not TargetTex then return end

    local World = Entity(0)
    if not World or not World.GetMaterials then
        World = game.GetWorld()
    end

    if not World or not World.GetMaterials then
        return
    end

    local Mats = World:GetMaterials()
    -- Один и тот же материал может встретиться в списке несколько раз.
    -- Без дедупликации второй проход сохранил бы уже подменённую
    -- текстуру как «оригинал» и навсегда вернул бы error-текстуру.
    local Seen = {}

    for i = 1, #Mats do
        local MatPath = Mats[i]
        local Lower   = string.lower(MatPath)
        if not string.find(Lower, "tools/") and not string.find(Lower, "skybox/") and not string.find(Lower, "water/") then
            local Mat = Material(MatPath)
            if Mat and not Mat:IsError() then
                local MatName = Mat:GetName() or MatPath
                if not Seen[MatName] then
                    Seen[MatName] = true

                    local OkTex, OrigTex = pcall(function() return Mat:GetTexture("$basetexture") end)
                    if not OkTex or IsBadGlitchTexture(OrigTex) then OrigTex = nil end
                    local OrigStr = nil
                    if OrigTex == nil then
                        local OkStr, Str = pcall(function() return Mat:GetString("$basetexture") end)
                        if OkStr and not IsBadGlitchTexturePath(Str) then OrigStr = Str end
                    end

                    -- Если оригинал неизвестен или это error-текстура — материал
                    -- не трогаем: вернуть его потом было бы невозможно.
                    if OrigTex or (OrigStr ~= nil and OrigStr ~= "") then
                        -- Бэкап хранится прямо в записи вместе с материалом,
                        -- поэтому восстановление не зависит от совпадения имён.
                        local Entry = {
                            Name = MatName,
                            Mat = Mat,
                            Tex = OrigTex,
                            Str = OrigStr,
                            Tf  = Mat:GetMatrix("$basetexturetransform")
                        }

                        Mat:SetTexture("$basetexture", TargetTex)
                        Mat:Recompute()

                        GlitchedMaterials[#GlitchedMaterials + 1] = Entry
                    end
                end
            end
        end
    end
end

GlitchRestoreWorldMaterials = function()
    for i = 1, #GlitchedMaterials do
        local Entry = GlitchedMaterials[i]
        local Mat   = Entry.Mat
        if Mat and not Mat:IsError() then
            local Ok = pcall(function()
                if Entry.Tf ~= nil then
                    Mat:SetMatrix("$basetexturetransform", Entry.Tf)
                end

                if Entry.Tex ~= nil and not IsBadGlitchTexture(Entry.Tex) then
                    Mat:SetTexture("$basetexture", Entry.Tex)
                elseif Entry.Str ~= nil and not IsBadGlitchTexturePath(Entry.Str) then
                    Mat:SetString("$basetexture", Entry.Str)
                elseif IsBadGlitchTexture(Entry.Tex) then
                    print("[GMM] SIGTERM: пропущено восстановление error-текстуры для " .. tostring(Entry.Name or Mat:GetName()))
                end

                Mat:Recompute()
            end)
            if not Ok then
                print("[GMM] SIGTERM: ошибка восстановления материала " .. tostring(Entry.Name or "?"))
            end
        end
    end

    GlitchedMaterials = {}
end

hook.Add("PreRender", "gmm_SIGTERM_ScrollWorldMaterials", function()
    if Glitch.Active and #GlitchedMaterials > 0 then
        local ScrollOffset = (CurTime() * 0.3) % 1.0
        WorldScrollMatrix:Identity()
        WorldScrollMatrix:SetTranslation(Vector(0, ScrollOffset, 0))

        for i = 1, #GlitchedMaterials do
            local Mat = GlitchedMaterials[i].Mat
            if Mat and not Mat:IsError() then
                Mat:SetMatrix("$basetexturetransform", WorldScrollMatrix)
            end
        end
    end
end)

local GlitchSounds = {
    "ambient/energy/spark1.wav",
    "ambient/energy/spark3.wav",
    "ambient/energy/spark5.wav",
    "ambient/energy/zap1.wav",
    "ambient/energy/zap3.wav",
    "buttons/button10.wav"
}

local function LightsToggle()
    if Blackout.Active then
        Blackout.Active = false
        RunConsoleCommand("mat_fullbright", tostring(FullbrightSaved))
        RunConsoleCommand("play", "buttons/lightswitch1.wav")
        if Blackout.HadFlashlight then
            timer.Simple(0.6, function()
                local Ply = LocalPlayer()
                if IsValid(Ply) and not Ply:FlashlightIsOn() then
                    RunConsoleCommand("impulse 100")
                end
            end)
        end
        FullbrightSaved = nil
        return
    end
    Blackout.Active        = true
    Blackout.Start         = RealTime()
    Blackout.FlashWarned   = false
    Blackout.HadFlashlight = false
    local Ply = LocalPlayer()
    if IsValid(Ply) and Ply:FlashlightIsOn() then
        Blackout.HadFlashlight = true
        RunConsoleCommand("impulse 100")
    end
    FullbrightSaved = GetConVarNumber("mat_fullbright")
    RunConsoleCommand("mat_fullbright", "1")
    RunConsoleCommand("play", "buttons/lightswitch2.wav")
end

local function GlitchToggle()
    if Glitch.Active then
        Glitch.Active = false
        timer.Remove("gmm_Core_GlitchSnd")
        timer.Remove("gmm_Core_AnomalyGlitch")
        GlitchRestoreWorldMaterials()
        render.MaterialOverride(nil)
        render.ModelMaterialOverride()
        render.SetColorModulation(1, 1, 1)
        render.SetBlend(1)
        return
    end
    Glitch.Active    = true
    Glitch.Slot      = math.random(0, 9999)
    Glitch.StartTime = CurTime()
    GlitchApplyWorldMaterials()
    timer.Remove("gmm_Core_AnomalyGlitch")
    timer.Create("gmm_Core_GlitchSnd", 1.4, 0, function()
        if math.random() > 0.3 then return end
        local Ply = LocalPlayer()
        if not IsValid(Ply) then return end
        Ply:EmitSound(GlitchSounds[math.random(#GlitchSounds)], 65, math.random(50, 170), 0.8)
    end)
end

-- ======================================================================
local function DrawSigtermOverlay(W, H, Now)
    local IsGlitch    = (GMM_C.Sigterm ~= nil and GMM_C.Sigterm.Active)
    local Slot        = math.floor(Now * 30) + Glitch.Slot
    local HudSlot     = math.floor(Now * 4) + Glitch.Slot
    local GlitchPower = IsGlitch and 0.6 or 0

    -- Прицел по центру
    surface.SetDrawColor(205, 25, 38, 220)
    surface.DrawRect(W / 2 - 7, H / 2, 14, 1)
    surface.DrawRect(W / 2, H / 2 - 7, 1, 14)

    -- Горизонтальные полосы помех
    for i = 1, 3 do
        local Chance = IsGlitch and 0.35 or 0.2
        if Hash(Slot * 1.1 + i * 2.9) < Chance then
            local Y      = Hash(Slot + i * 3.7) * H
            local StripH = 1 + Hash(Slot * 1.9 + i * 1.3) * 6
            local Shift  = (Hash(Slot * 2.3 + i) - 0.5) * (IsGlitch and 24 or 8)
            surface.SetDrawColor(0, 0, 0, 60)
            surface.DrawRect(Shift, Y, W, StripH)
            surface.SetDrawColor(255, 0, 60, 35)
            surface.DrawRect(Shift + 3, Y + StripH, W, 1)
        end
    end

    -- Случайный мусорный глитч-текст при активном сбое
    if IsGlitch and Hash(Slot * 3.1) < 0.1 then
        DrawGlitchText(ScrambleText(math.random(4, 14)), "gmm_Core_Big", Hash(Slot * 4.7) * W, Hash(Slot * 5.3) * H, ColorRed, 2, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    -- Статус подключения
    local SignalText  = IsGlitch and "SIGNAL LOST" or "SIGNAL ACQUIRED"
    local SignalColor = IsGlitch and ColorRed or ColorBone
    local SignalPower = IsGlitch and 1 or 0
    local DrawSignal  = true

    if IsGlitch then
        DrawSignal = (Hash(HudSlot * 0.9) < 0.85)
    end

    if DrawSignal then
        DrawGlitchText(SignalText, "gmm_Core_Big", W / 2, 60, SignalColor, SignalPower, TEXT_ALIGN_CENTER)
    end

    -- Подготовка значений здоровья, костюма и боеприпасов
    local HealthVal = 0
    local ArmorVal  = 0
    local AmmoText  = "--"
    local SubText   = "0x4755"
    local SubColor  = ColorDim

    if IsGlitch then
        HealthVal = math.floor(Hash(HudSlot * 1.7) * 137)
        ArmorVal  = math.floor(Hash(HudSlot * 2.3) * 999)
        AmmoText  = ScrambleText(12)
        SubText   = "0x" .. string.format("%04X", math.floor(Hash(HudSlot * 3.1) * 65536))
    else
        local Ply = LocalPlayer()
        if IsValid(Ply) then
            HealthVal = math.max(0, Ply:Health())
            ArmorVal  = math.max(0, Ply:Armor())

            local Wep = Ply:GetActiveWeapon()
            if IsValid(Wep) then
                local Clip1   = Wep:Clip1()
                local PriType = Wep:GetPrimaryAmmoType()
                local Ammo1   = (PriType > -1) and Ply:GetAmmoCount(PriType) or -1
                local SecType = Wep:GetSecondaryAmmoType()
                local Ammo2   = (SecType > -1) and Ply:GetAmmoCount(SecType) or -1

                if Clip1 >= 0 then
                    if Ammo1 >= 0 then
                        AmmoText = "AMMO: " .. Clip1 .. " / " .. Ammo1
                    else
                        AmmoText = "AMMO: " .. Clip1
                    end
                elseif Ammo1 >= 0 then
                    AmmoText = "AMMO: " .. Ammo1
                else
                    AmmoText = "AMMO: --"
                end

                if SecType > -1 and Ammo2 >= 0 then
                    SubText = "ALT: " .. Ammo2
                    if Ammo2 > 0 then
                        SubColor = ColorSplitC
                    end
                else
                    SubText = "0x" .. string.format("%04X", (Ply:EntIndex() * 1024 + HealthVal) % 65536)
                end
            end
        end
    end

    -- Единая отрисовка показателей интерфейса
    DrawGlitchText("HP: " .. HealthVal .. "%", "gmm_Core_Text", 24, H - 64, ColorBone, GlitchPower, TEXT_ALIGN_LEFT)
    DrawGlitchText("SUIT: " .. ArmorVal, "gmm_Core_Text", 24, H - 44, ColorSplitC, GlitchPower, TEXT_ALIGN_LEFT)
    DrawGlitchText(AmmoText, "gmm_Core_Text", W - 24, H - 64, ColorBone, GlitchPower, TEXT_ALIGN_RIGHT)
    DrawGlitchText(SubText, "gmm_Core_Small", W - 24, H - 44, SubColor, GlitchPower * 0.6, TEXT_ALIGN_RIGHT)
end

GMM_C.DrawSigtermOverlay = DrawSigtermOverlay

hook.Add("DrawOverlay", "gmm_Core_Fx", function()
    local Now = RealTime()
    local W   = ScrW()
    local H   = ScrH()

    if Now >= Fx.Stop then return end
    local Left = (Fx.Stop - Now) / (Fx.Stop - Fx.Start)
    local Slot = math.floor(Now * 20)
    surface.SetDrawColor(0, 0, 0, 240 * Left)
    surface.DrawRect(0, 0, W, H)
    for i = 1, 8 do
        local Y      = Hash(Slot + i * 3.1) * H
        local StripH = 2 + Hash(Slot * 1.3 + i) * 24
        if Hash(Slot + i * 7.7) < 0.5 then
            surface.SetDrawColor(205, 25, 38, 180 * Left)
        else
            surface.SetDrawColor(0, 230, 255, 120 * Left)
        end
        surface.DrawRect(0, Y, W, StripH)
    end
    if Fx.Text == "" then return end
    DrawGlitchText(Fx.Text, "gmm_Core_Big", W / 2, H / 2, ColorBone, 3 * Left, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end)

hook.Add("Think", "gmm_Core_BlackoutFlash", function()
    if not Blackout.Active then return end
    local Ply = LocalPlayer()
    if not IsValid(Ply) then return end
    if not Ply:FlashlightIsOn() then return end
    if RealTime() < Blackout.NextFlicker then return end
    Blackout.NextFlicker = RealTime() + 0.5
    RunConsoleCommand("impulse 100")
    Ply:EmitSound("ambient/energy/spark3.wav", 55, 150, 0.6)
    if not Blackout.FlashWarned then
        Blackout.FlashWarned = true
        Say("фонарик здесь не работает.")
    end
end)

hook.Add("PreDrawSkyBox", "gmm_Core_GlitchSky", function()
    if not Glitch.Active or Blackout.Active then return end
    render.MaterialOverride(RedSkyMat)
end)
hook.Add("PostDrawSkyBox", "gmm_Core_GlitchSky", function()
    render.MaterialOverride(nil)
end)
hook.Add("PreDraw2DSkybox", "gmm_Core_GlitchSky", function()
    if not Glitch.Active or Blackout.Active then return end
    render.MaterialOverride(RedSkyMat)
end)
hook.Add("PostDraw2DSkybox", "gmm_Core_GlitchSky", function()
    render.MaterialOverride(nil)
end)

hook.Add("RenderScreenspaceEffects", "gmm_Core_ScreenFX", function()
    if render.GetRenderTarget() ~= nil then return end
    if Blackout.Active then
        cam.Start2D()
        surface.SetDrawColor(0, 0, 0, 253)
        surface.DrawRect(0, 0, ScrW(), ScrH())
        cam.End2D()
    end
    if not Glitch.Active then return end
    local Now   = RealTime()
    local Pulse = 0.5 + 0.5 * math.sin(Now * 7.3)
    DrawColorModify({
        ["$pp_colour_addr"]       = 0.1 + 0.14 * Pulse,
        ["$pp_colour_addg"]       = -0.04,
        ["$pp_colour_addb"]       = -0.04,
        ["$pp_colour_brightness"] = -0.08 * Pulse,
        ["$pp_colour_contrast"]   = 1.05 + 0.25 * Pulse,
        ["$pp_colour_colour"]     = 0.75 + 0.25 * Pulse,
        ["$pp_colour_mulr"]       = 0.15 * Pulse,
        ["$pp_colour_mulg"]       = 0,
        ["$pp_colour_mulb"]       = 0
    })
    if math.floor(Now * 9) % 13 == 0 then
        DrawMaterialOverlay("effects/combine_binocoverlay.vmt", 0)
    end
end)

-- ======================================================================
-- ВЫНЕСЕННАЯ ФУНКЦИЯ БЛОКИРОВКИ HUD ДЛЯ HUDShouldDraw
-- Принимает Name, возвращает false если элемент нужно заблокировать.
-- ======================================================================
local function GlitchHUDShouldDraw(Name)
    if GMM_C.Sigterm ~= nil and GMM_C.Sigterm.Active then
        if Name == "CHudGMod" or Name == "CHudChat" then
            return
        end
        return false
    end

    if Name == "CHudAmmo" or Name == "CHudBattery" or Name == "CHudHealth" or Name == "CHudCrosshair" or Name == "CHudSecondaryAmmo" or Name == "CHudZoom" then
        return false
    end
end

GMM_C.GlitchHUDShouldDraw = GlitchHUDShouldDraw

hook.Add("CalcView", "gmm_Core_GlitchView", function(Ply, Pos, Ang, Fov)
    if not Glitch.Active then return end

    -- Сначала получаем базовый вид движка/гамемода (это вызывает и
    -- SWEP:CalcView у camera tool), затем добавляем тряску к нему.
    local Base = GAMEMODE:CalcView(Ply, Pos, Ang, Fov)

    if Base == nil then
        Base = { origin = Pos, angles = Ang, fov = Fov }
    end

    local Slot = math.floor(RealTime() * 30) + Glitch.Slot

    local View = {
        origin     = Vector(Base.origin or Pos),
        angles     = Angle(Base.angles or Ang),
        fov        = Base.fov or Fov,
        znear      = Base.znear,
        zfar       = Base.zfar,
        drawviewer = Base.drawviewer
    }

    View.angles:Add(Angle(
        (Hash(Slot * 1.3) - 0.5) * 0.7,
        (Hash(Slot * 2.7) - 0.5) * 0.7,
        (Hash(Slot * 3.9) - 0.5) * 1.5
    ))

    View.fov = View.fov + (Hash(Slot * 5.1) - 0.5) * 2

    return View
end)

hook.Add("GetMotionBlurValues", "gmm_Core_GlitchBlur", function(Horizontal, Vertical, Forward, Rotational)
    if not Glitch.Active then return end
    local Slot = math.floor(RealTime() * 40) + Glitch.Slot
    if Slot % 3 ~= 0 then return end
    return (Hash(Slot * 1.1) - 0.5) * 0.08, (Hash(Slot * 2.2) - 0.5) * 0.08, Forward, (Hash(Slot * 3.3) - 0.5) * 0.04
end)

hook.Add("AdjustMouseSensitivity", "gmm_Core_GlitchMouse", function()
    if not Glitch.Active then return end
    if math.random() > 0.05 then return end
    return 0.3 + math.random() * 1.4
end)

hook.Add("PreDrawOpaqueRenderables", "gmm_Core_GlitchMats", function(Depth, Sky, Sky3D)
    if not Glitch.Active or Blackout.Active then return end
    if render.GetRenderTarget() ~= nil then return end
    if Depth then return end

    if Sky or Sky3D then
        render.MaterialOverride(RedSkyMat)
        return
    end

    local R, G, B = GetBinaryModulation()
    render.SetBlend(1)
    render.SetColorModulation(R, G, B)
    render.MaterialOverride(GetGlitchModelMaterial())
end)

hook.Add("PostDrawOpaqueRenderables", "gmm_Core_GlitchMats", function(Depth, Sky, Sky3D)
    if Depth then return end
    render.MaterialOverride(nil)
    render.SetColorModulation(1, 1, 1)
    render.SetBlend(1)
end)

hook.Add("PrePlayerDraw", "gmm_Core_GlitchPlayer", function(Player)
    if not Glitch.Active or Blackout.Active then return end
    local R, G, B = GetBinaryModulation()
    render.SetBlend(1)
    render.SetColorModulation(R, G, B)
    render.MaterialOverride(GetGlitchModelMaterial())
end)

hook.Add("PostPlayerDraw", "gmm_Core_GlitchPlayer", function(Player)
    render.MaterialOverride(nil)
    render.SetColorModulation(1, 1, 1)
end)

local FogFade = 0
local FogLast = RealTime()
hook.Add("SetupWorldFog", "gmm_Core_FogFX", function()
    local Now   = RealTime()
    local Delta = Now - FogLast
    FogLast = Now
    if Delta < 0 or Delta > 1 then Delta = 0 end
    local Want = 0
    if Blackout.Active or Glitch.Active then Want = 1 end
    FogFade = FogFade + (Want - FogFade) * math.min(Delta * 2.5, 1)
    if FogFade < 0.01 then return end
    render.FogMode(MATERIAL_FOG_LINEAR)
    render.FogStart(0)
    if Blackout.Active then
        render.FogEnd(500)
        render.FogMaxDensity(FogFade)
        render.FogColor(0, 0, 0)
    else
        local Pulse = 0.5 + 0.5 * math.sin(Now * 3.1)
        render.FogEnd(1600 - 900 * Pulse)
        render.FogMaxDensity((0.25 + 0.45 * Pulse) * FogFade)
        render.FogColor(60, 0, 4)
    end
    return true
end)

hook.Add("SetupSkyboxFog", "gmm_Core_FogFX", function(Scale)
    if FogFade < 0.01 then return end
    local Now = RealTime()
    render.FogMode(MATERIAL_FOG_LINEAR)
    render.FogStart(0)
    if Blackout.Active then
        render.FogEnd(500 * Scale)
        render.FogMaxDensity(FogFade)
        render.FogColor(0, 0, 0)
    else
        local Pulse = 0.5 + 0.5 * math.sin(Now * 3.1)
        render.FogEnd(120 * Scale)
        render.FogMaxDensity(FogFade)
        render.FogColor(100 + 60 * Pulse, 6, 6)
    end
    return true
end)

local function Echo(Count, StartPitch)
    for i = 1, Count do
        timer.Simple((i - 1) * 0.18, function()
            local Ply = LocalPlayer()
            if not IsValid(Ply) then return end
            Ply:EmitSound("buttons/blip1.wav", 70, StartPitch - (i - 1) * 18)
        end)
    end
end

-- ----------------------------------------------------------------------
-- Canvas
-- ----------------------------------------------------------------------
local function PaintStatic(Panel, w, h, Now, Power)
    local Cell   = 6
    local Chance = 0.16 * Power
    local Slot   = math.floor(Now * 14)
    for Y = 0, h - Cell, Cell do
        for X = 0, w - Cell, Cell do
            if math.random() < Chance then
                local Value = math.random(50, 255)
                surface.SetDrawColor(Value, Value, Value, 190)
                surface.DrawRect(X, Y, Cell, Cell)
            end
        end
    end
    local TearY = math.floor(Hash(Slot) * h)
    surface.SetDrawColor(ColorSplitR)
    surface.DrawRect(0, TearY, w, 3)
    surface.SetDrawColor(ColorSplitC)
    surface.DrawRect(0, TearY + 3, w, 2)
    if Hash(Slot * 1.7) < 0.15 then
        draw.SimpleText("NO SIGNAL", "gmm_Core_Big", w / 2, h / 2, ColorBone, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end
end

local function PaintRain(Panel, w, h, Now, Power)
    local Step    = 14
    local Columns = math.floor(w / Step)
    local Rows    = math.floor(h / Step) + 1
    local Slot    = math.floor(Now * 3)
    surface.SetFont("gmm_Core_Small")
    for Column = 1, Columns do
        local Speed = 3 + Hash(Column) * 7
        local Head  = (Now * Speed + Hash(Column * 3.1) * 40) % (Rows + 8)
        for Trail = 0, 5 do
            local Row = math.floor(Head) - Trail
            if Row >= 0 and Row < Rows then
                local Glyph = RainGlyphs[math.floor(Hash(Column * 7 + Row * 13 + Slot) * #RainGlyphs) + 1]
                local Fade  = 1 - Trail / 6
                if Trail == 0 then
                    surface.SetTextColor(255, 230, 230, 255)
                else
                    surface.SetTextColor(math.floor(205 * Fade), math.floor(25 * Fade), math.floor(38 * Fade), 255)
                end
                surface.SetTextPos((Column - 1) * Step + 2, Row * Step)
                surface.DrawText(Glyph)
            end
        end
    end
end

local function PaintEyes(Panel, w, h, Now, Power)
    local Count   = 5
    local Hot     = Panel:IsHovered()
    local Mx, My  = Panel:CursorPos()
    local Watcher = math.floor(Now / 3) % Count + 1
    local EyeW    = math.min(56, w / Count - 8)
    for i = 1, Count do
        local Cx = w * (i - 0.5) / Count
        local Cy = h / 2 + 4 + math.sin(Now * 0.8 + i) * 4
        local Period = 3 + i * 0.37
        local Phase  = (Now + i * 0.9) % Period
        local Lid    = 0
        if Phase > Period - 0.2 then
            Lid = 1 - math.abs(Phase - (Period - 0.1)) / 0.1
        end
        local Height = math.max(30 * (1 - Lid), 2)
        draw.RoundedBox(Height / 2 + 1, Cx - EyeW / 2 - 1, Cy - Height / 2 - 1, EyeW + 2, Height + 2, ColorRedDark)
        draw.RoundedBox(Height / 2,     Cx - EyeW / 2,     Cy - Height / 2,     EyeW,     Height,     ColorBone)
        local Radius = math.min(11, Height / 2 - 1)
        if Radius >= 2 then
            if i == Watcher then
                draw.RoundedBox(Radius, Cx - Radius, Cy - Radius, Radius * 2, Radius * 2, ColorRed)
                draw.RoundedBox(2,      Cx - 2,      Cy - 2,      4,          4,          ColorBack)
            else
                local Ox = math.sin(Now * 0.7 + i * 1.9) * 9
                local Oy = math.cos(Now * 0.5 + i) * 3
                if Hot then
                    local Dx   = Mx - Cx
                    local Dy   = My - Cy
                    local Dist = math.sqrt(Dx * Dx + Dy * Dy)
                    if Dist > 1 then
                        local Move = math.min(Dist / 5, 10)
                        Ox = Dx / Dist * Move
                        Oy = Dy / Dist * Move * 0.4
                    end
                end
                draw.RoundedBox(Radius, Cx + Ox - Radius, Cy + Oy - Radius, Radius * 2, Radius * 2, ColorBack)
                surface.SetDrawColor(ColorRed)
                surface.DrawRect(Cx + Ox - 1, Cy + Oy - 1, 2, 2)
            end
        end
    end
end

local function PaintTunnel(Panel, w, h, Now, Power)
    local Cx    = w / 2
    local Cy    = h / 2
    local Count = 12
    local Slot  = math.floor(Now * 10)
    for i = 0, Count - 1 do
        local T     = (i / Count + Now * 0.25) % 1
        local Scale = T * T * 1.2
        local W     = w * Scale
        local H     = h * Scale
        local Shift = 0
        if Hash(Slot + i) < 0.04 * Power then Shift = (Hash(Slot * 2.3 + i) - 0.5) * 24 end
        surface.SetDrawColor(205, 25, 38, 255 * T)
        surface.DrawOutlinedRect(Cx - W / 2 + Shift, Cy - H / 2, W, H, 1)
        surface.SetDrawColor(0, 230, 255, 70 * T)
        surface.DrawOutlinedRect(Cx - W / 2 + Shift + 2, Cy - H / 2 + 1, W, H, 1)
    end
    if Hash(Slot * 1.9) > 0.3 then
        surface.SetDrawColor(ColorBone)
        surface.DrawRect(Cx - 2, Cy - 2, 4, 4)
    end
end

local function PaintWave(Panel, w, h, Now, Power)
    local Mid    = h / 2 + 6
    local Slot   = math.floor(Now * 12)
    local Spike  = Hash(Slot) < 0.14 * Power
    local SpikeX = Hash(Slot * 2.1) * w
    for Line = 1, 3 do
        surface.SetDrawColor(WaveColors[Line])
        local Amp   = (10 + Line * 4) * (0.5 + 0.5 * math.sin(Now * 0.7 + Line)) * (0.6 + Power * 0.4)
        local PrevX = 0
        local PrevY = Mid
        for X = 0, w, 4 do
            local Y = Mid + math.sin(X * 0.04 * Line + Now * (1.5 + Line)) * Amp
            if Spike and math.abs(X - SpikeX) < 14 then Y = Y + (Hash(X + Slot) - 0.5) * 60 end
            if X > 0 then surface.DrawLine(PrevX, PrevY, X, Y) end
            PrevX = X
            PrevY = Y
        end
    end
end

local function PaintBlocks(Panel, w, h, Now, Power)
    local Slot  = math.floor(Now * 9)
    local Count = 6 + math.floor(Power * 3)
    for i = 1, Count do
        local Seed = Slot * 17.3 + i * 3.7
        local X = Hash(Seed) * w
        local Y = Hash(Seed + 1.1) * h
        local W = 10 + Hash(Seed + 2.2) * w * 0.5
        local H = 2 + Hash(Seed + 3.3) * 14
        surface.SetDrawColor(BlockColors[math.floor(Hash(Seed + 4.4) * #BlockColors) + 1])
        surface.DrawRect(X, Y, W, H)
    end
end

local function PaintRadar(Panel, w, h, Now, Power)
    local Cx     = w / 2
    local Cy     = h / 2 + 4
    local Radius = math.min(w, h) / 2 - 8
    local Angle  = Now * 2
    for i = 1, 3 do
        local T = (Now * 0.4 + i / 3) % 1
        surface.DrawCircle(Cx, Cy, Radius * T, 205, 25, 38, 255 * (1 - T))
    end
    surface.DrawCircle(Cx, Cy, Radius, 112, 108, 104, 120)
    surface.SetDrawColor(ColorRed)
    surface.DrawLine(Cx, Cy, Cx + math.cos(Angle) * Radius, Cy + math.sin(Angle) * Radius)
    for i = 1, 4 do
        local Contact = Hash(i * 5.1) * TwoPi
        local Dist    = (0.3 + Hash(i * 9.7) * 0.6) * Radius
        local Fade    = 1 - ((Angle - Contact) % TwoPi) / TwoPi
        surface.SetDrawColor(208, 202, 190, 255 * Fade)
        surface.DrawRect(Cx + math.cos(Contact) * Dist - 2, Cy + math.sin(Contact) * Dist - 2, 4, 4)
    end
    local Approach = Radius * (1 - (Now * 0.04) % 1)
    surface.SetDrawColor(ColorRed)
    surface.DrawRect(Cx + math.cos(2.4) * Approach - 3, Cy + math.sin(2.4) * Approach - 3, 6, 6)
    if Panel:IsHovered() then
        surface.SetDrawColor(ColorBone)
        surface.DrawRect(Cx - 2, Cy - 2, 4, 4)
    end
end

local function HexRow(Index)
    if Index % 23 == 0 then return "47 55 4C 47 55 4C 47 55", true end
    local Parts = {}
    for i = 1, 8 do
        Parts[i] = string.format("%02X", math.floor(Hash(Index * 8 + i) * 256))
    end
    return table.concat(Parts, " "), false
end

local function PaintHex(Panel, w, h, Now, Power)
    local RowH   = 14
    local Rows   = math.floor(h / RowH) + 2
    local Offset = Now * 20
    local Base   = math.floor(Offset / RowH)
    local Shift  = Offset % RowH
    surface.SetFont("gmm_Core_Small")
    for i = 0, Rows - 1 do
        local Index         = Base + i
        local Bytes, Marked = HexRow(Index)
        local Y             = i * RowH - Shift
        surface.SetTextColor(ColorFaint)
        surface.SetTextPos(10, Y)
        surface.DrawText(string.format("%04X", (Index * 8) % 65536))
        if Marked then
            surface.SetTextColor(ColorRed)
        else
            surface.SetTextColor(ColorBone)
        end
        surface.SetTextPos(56, Y)
        surface.DrawText(Bytes)
    end
end

local function PaintClock(Panel, w, h, Now, Power)
    local Cx     = w / 2
    local Cy     = h / 2 + 4
    local Radius = math.min(w, h) / 2 - 10
    local Step   = TwoPi / 13
    local Top    = math.pi / 2
    surface.DrawCircle(Cx, Cy, Radius, 208, 202, 190, 255)
    surface.SetDrawColor(ColorDim)
    for i = 0, 12 do
        local Angle = i * Step - Top
        local Cos   = math.cos(Angle)
        local Sin   = math.sin(Angle)
        surface.DrawLine(Cx + Cos * (Radius - 6), Cy + Sin * (Radius - 6), Cx + Cos * Radius, Cy + Sin * Radius)
    end
    local Tick = math.floor(Now * 3)
    if Hash(Tick) < 0.14 then Tick = Tick - 2 end
    local Second = Tick * Step - Top
    local Minute = Now * 0.3 - Top
    local Hour   = -Now * 0.05 - Top
    surface.SetDrawColor(ColorBone)
    surface.DrawLine(Cx, Cy, Cx + math.cos(Minute) * Radius * 0.75, Cy + math.sin(Minute) * Radius * 0.75)
    surface.DrawLine(Cx, Cy, Cx + math.cos(Hour) * Radius * 0.5, Cy + math.sin(Hour) * Radius * 0.5)
    surface.SetDrawColor(ColorRed)
    surface.DrawLine(Cx, Cy, Cx + math.cos(Second) * Radius * 0.9, Cy + math.sin(Second) * Radius * 0.9)
    draw.SimpleText("13", "gmm_Core_Small", Cx, Cy - Radius + 14, ColorRed, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

local Canvases = {
    {Name = "STATIC", Paint = PaintStatic},
    {Name = "RAIN",   Paint = PaintRain},
    {Name = "EYES",   Paint = PaintEyes},
    {Name = "TUNNEL", Paint = PaintTunnel},
    {Name = "WAVE",   Paint = PaintWave},
    {Name = "BLOCKS", Paint = PaintBlocks},
    {Name = "RADAR",  Paint = PaintRadar},
    {Name = "HEX",    Paint = PaintHex},
    {Name = "CLOCK",  Paint = PaintClock}
}

local function CreateCanvas(Info)
    local Canvas = vgui.Create("DPanel")
    Canvas:SetTall(CanvasH)
    Canvas:SetCursor("hand")
    surface.SetFont("gmm_Core_Small")
    Canvas.Phase      = 0
    Canvas.Speed      = 1
    Canvas.LastAbs    = RealTime()
    Canvas.ShockUntil = 0
    Canvas.LabelW     = surface.GetTextSize(Info.Name)
    Canvas.Paint = function(self, w, h)
        local Abs    = RealTime()
        local Delta  = Abs - self.LastAbs
        local Target = 1
        if Delta < 0 or Delta > 1 then Delta = 0 end
        self.LastAbs = Abs
        if self:IsHovered() then Target = 2 end
        if Abs < self.ShockUntil or Abs < ShockUntil then Target = 5 end
        self.Speed = self.Speed + (Target - self.Speed) * math.min(Delta * 6, 1)
        self.Phase = self.Phase + Delta * self.Speed
        local Now   = self.Phase
        local Power = self.Speed
        surface.SetDrawColor(ColorBack)
        surface.DrawRect(0, 0, w, h)
        Info.Paint(self, w, h, Now, Power)
        DrawScan(w, h, Now, 50)
        surface.SetDrawColor(0, 0, 0, 170)
        surface.DrawRect(2, 2, self.LabelW + 14, 17)
        DrawGlitchText(Info.Name, "gmm_Core_Small", 8, 4, ColorBone, Power - 1)
        if Power > 1 then
            DrawFrame(w, h, ColorRed)
        else
            DrawFrame(w, h, ColorFaint)
        end
    end
    Canvas.OnMousePressed = function(self, Code)
        self.ShockUntil = RealTime() + 0.6
        surface.PlaySound("buttons/blip1.wav")
    end
    return Canvas
end

-- ----------------------------------------------------------------------
-- Баннер
-- ----------------------------------------------------------------------
local WhisperChars = {}
for i = 1, #Whispers do WhisperChars[i] = SplitChars(Whispers[i]) end

local function CreateBanner()
    local Banner = vgui.Create("DPanel")
    Banner:SetTall(BannerH)
    Banner:SetCursor("hand")
    Banner.ScrambleUntil = 0
    Banner.ShownIndex    = 0
    Banner.ShownCount    = -1
    Banner.ShownText     = ""
    Banner.ShownW        = 0
    Banner.Paint = function(self, w, h)
        local Now    = RealTime()
        local Slot   = math.floor(Now * 10)
        local GlitchState = Hash(Slot) < 0.12 or Now < ShockUntil
        local Power  = 0.5
        if GlitchState then Power = 3 end
        surface.SetDrawColor(ColorBack)
        surface.DrawRect(0, 0, w, h)
        DrawGlitchText("GMM",   "gmm_Core_Huge", 16, 10, ColorBone, Power)
        DrawGlitchText(".core", "gmm_Core_Text", 20, 74, ColorRed,  Power * 0.5)
        draw.SimpleText("НАБЛЮДЕНИЕ", "gmm_Core_Small", w - 16, 14, ColorDim, TEXT_ALIGN_RIGHT)
        if math.floor(Now * 1.5) % 2 == 0 then
            draw.SimpleText("●", "gmm_Core_Small", w - 112, 13, ColorRed, TEXT_ALIGN_RIGHT)
        end
        local Index = math.floor(Now / WhisperTime) % #Whispers + 1
        local Chars = WhisperChars[Index]
        local Count = math.min(math.floor((Now % WhisperTime) * WhisperSpeed), #Chars)
        if Count ~= self.ShownCount or Index ~= self.ShownIndex then
            self.ShownCount = Count
            self.ShownIndex = Index
            local Parts = {}
            for i = 1, Count do Parts[i] = Chars[i] end
            self.ShownText = table.concat(Parts)
            surface.SetFont("gmm_Core_Text")
            self.ShownW = surface.GetTextSize(self.ShownText)
        end
        local Text = self.ShownText
        if Now < self.ScrambleUntil then Text = ScrambleText(Count) end
        draw.SimpleText(Text, "gmm_Core_Text", 16, h - 28, ColorDim)
        if math.floor(Now * 2) % 2 == 0 then
            draw.SimpleText("_", "gmm_Core_Text", 16 + self.ShownW, h - 28, ColorDim)
        end
        if GlitchState then
            for i = 1, 3 do
                local Y = Hash(Slot + i * 2.7) * h
                surface.SetDrawColor(ColorBack)
                surface.DrawRect(0, Y, w, 5)
                surface.SetDrawColor(ColorRed)
                surface.DrawRect(0, Y + 5, w, 1)
            end
        end
        DrawScan(w, h, Now, 55)
        DrawFrame(w, h, ColorDim)
    end
    Banner.OnMousePressed = function(self, Code)
        self.ScrambleUntil = RealTime() + 1
        Shock(0.6)
        surface.PlaySound("buttons/blip1.wav")
    end
    return Banner
end

-- ----------------------------------------------------------------------
-- Заголовки и ссылки
-- ----------------------------------------------------------------------
local function CreateHeader(Panel, Text)
    local Header = vgui.Create("DPanel")
    Header:SetTall(30)
    Header.Paint = function(self, w, h)
        local Power = 0
        if Hash(math.floor(RealTime() * 8) + #Text) < 0.06 then Power = 2 end
        DrawGlitchText(Text, "gmm_Core_Text", 0, h / 2, ColorBone, Power, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        surface.SetDrawColor(ColorRedDark)
        surface.DrawRect(0, h - 2, w, 1)
    end
    Panel:AddItem(Header)
    return Header
end

local function FitText(Text, Font, MaxWidth)
    surface.SetFont(Font)
    if surface.GetTextSize(Text) <= MaxWidth then return Text end
    local Ellipsis = "…"
    if utf8 ~= nil and utf8.offset ~= nil and utf8.len ~= nil then
        local Count = utf8.len(Text)
        if Count ~= nil and Count > 1 then
            local Lo, Hi = 1, Count
            while Lo < Hi do
                local Mid  = math.floor((Lo + Hi + 1) / 2)
                local Byte = utf8.offset(Text, Mid) or (#Text + 1)
                if surface.GetTextSize(string.sub(Text, 1, Byte - 1) .. Ellipsis) <= MaxWidth then
                    Lo = Mid
                else
                    Hi = Mid - 1
                end
            end
            local Byte = utf8.offset(Text, Lo) or (#Text + 1)
            return string.sub(Text, 1, Byte - 1) .. Ellipsis
        end
    end
    local Cut = Text
    while #Cut > 1 and surface.GetTextSize(Cut .. Ellipsis) > MaxWidth do
        Cut = string.sub(Cut, 1, #Cut - 1)
    end
    return Cut .. Ellipsis
end

GMM_C.CoreTab.CreateRecommendedRow = function(Panel, Info)
    local Row = vgui.Create("DButton")
    Row:SetText("")
    Row:SetTall(48)
    Row:SetCursor("hand")
    Row.Info     = Info
    Row.ShownUrl = string.gsub(Info.Url or "", "^https?://", "")
    Row.WrapW    = nil
    Row.NoteLines = {}
    Row.Paint = function(self, w, h)
        local Now = RealTime()
        local Hot = self:IsHovered()
        local MaxTextW = w - 12 - 40
        if self.WrapW ~= MaxTextW then
            self.WrapW = MaxTextW
            self.NoteLines = WrapLines(self.Info.Note or "", "gmm_Core_Small", MaxTextW)
        end
        local Lines = self.NoteLines
        local DescY = 22
        local LineH = 15
        local UrlY  = DescY + #Lines * LineH + 2
        if #Lines == 0 then UrlY = DescY end
        local NeedH = UrlY + 16 + 8
        if self:GetTall() ~= NeedH then self:SetTall(NeedH) end
        h = NeedH
        surface.SetDrawColor(ColorBack)
        surface.DrawRect(0, 0, w, h)
        local Power = 0
        if Hot then Power = 1.2 end
        DrawGlitchText(FitText(self.Info.Name or "", "gmm_Core_Text", MaxTextW), "gmm_Core_Text", 12, 4, ColorBone, Power)
        for i = 1, #Lines do
            draw.SimpleText(Lines[i], "gmm_Core_Small", 12, DescY + (i - 1) * LineH, ColorDim)
        end
        draw.SimpleText(FitText(self.ShownUrl, "gmm_Core_Small", MaxTextW), "gmm_Core_Small", 12, UrlY, ColorFaint)
        if Hot or math.floor(Now * 2) % 2 == 0 then
            draw.SimpleText(">>", "gmm_Core_Small", w - 12, h / 2, ColorRed, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        end
        if Hot then
            DrawFrame(w, h, ColorRed)
        else
            DrawFrame(w, h, ColorFaint)
        end
    end
    Row.DoClick = function(self)
        surface.PlaySound("buttons/blip1.wav")
        if self.Info.Url ~= nil and self.Info.Url ~= "" then gui.OpenURL(self.Info.Url) end
    end
    Panel:AddItem(Row)
    return Row
end

local function CreateLinkRow(Panel, Info)
    local Row = vgui.Create("DButton")
    Row:SetText("")
    Row:SetTall(LinkH)
    Row:SetCursor("hand")
    Row.Info     = Info
    Row.Image    = nil
    Row.ShownUrl = string.gsub(Info.Url, "^https?://", "")
    if #Row.ShownUrl > 32 then Row.ShownUrl = string.sub(Row.ShownUrl, 1, 45) .. "…" end
    if Info.Image ~= nil and Info.Image ~= "" then
        local Mat = Material(Info.Image, "smooth")
        if not Mat:IsError() then Row.Image = Mat end
    end
    Row.Paint = function(self, w, h)
        local Now = RealTime()
        local Hot = self:IsHovered()
        surface.SetDrawColor(ColorBack)
        surface.DrawRect(0, 0, w, h)
        local Size = h - 16
        surface.SetDrawColor(ColorFaint)
        surface.DrawRect(8, 8, Size, Size)
        if self.Image then
            surface.SetMaterial(self.Image)
            if Hot then
                local Shift = 2 + math.sin(Now * 30) * 2
                surface.SetDrawColor(255, 40, 80, 150)
                surface.DrawTexturedRect(8 - Shift, 8, Size, Size)
                surface.SetDrawColor(0, 230, 255, 120)
                surface.DrawTexturedRect(8 + Shift, 8, Size, Size)
            end
            surface.SetDrawColor(255, 255, 255, 255)
            surface.DrawTexturedRect(8, 8, Size, Size)
        else
            draw.SimpleText("?", "gmm_Core_Big", 8 + Size / 2, 8 + Size / 2, ColorDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        local Power = 0
        if Hot then Power = 1.2 end
        DrawGlitchText(self.Info.Name, "gmm_Core_Text", Size + 20, 12, ColorBone, Power)
        draw.SimpleText(self.Info.Note, "gmm_Core_Small", Size + 20, 34, ColorDim)
        draw.SimpleText(self.ShownUrl,  "gmm_Core_Small", Size + 20, 50, ColorFaint)
        if Hot or math.floor(Now * 2) % 2 == 0 then
            draw.SimpleText(">>", "gmm_Core_Text", w - 14, h / 2, ColorRed, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
        end
        if Hot then
            DrawFrame(w, h, ColorRed)
        else
            DrawFrame(w, h, ColorFaint)
        end
    end
    Row.DoClick = function(self)
        surface.PlaySound("buttons/blip1.wav")
        gui.OpenURL(self.Info.Url)
    end
    Panel:AddItem(Row)
    return Row
end

-- ----------------------------------------------------------------------
-- АРГ: прогресс
-- ----------------------------------------------------------------------
local ArgState = {Unlocked = 1, Page = 1, Stare = 0}
local ShowExplored = CoreStore:GetNumber("show_explored", 0) == 1

local function LoadArg()
    ArgState.Unlocked = math.Clamp(CoreStore:GetNumber("arg_page", 1), 1, #Pages)
    ArgState.Page     = math.Clamp(ArgState.Page, 1, ArgState.Unlocked)
end
LoadArg()

local function UnlockPage(Index)
    if Index <= ArgState.Unlocked then return end
    local WasCompleted = ArgState.Unlocked >= #Pages
    ArgState.Unlocked = Index
    ArgState.Stare    = 0
    CoreStore:Set("arg_page", Index)
    Flash(Pages[Index].Title, 1.8)
    Say("Что-то изменилось.", true)
    surface.PlaySound("ambient/energy/zap9.wav")

    if ArgState.Unlocked >= #Pages then
        if not file.IsDir("gmm", "DATA") then file.CreateDir("gmm") end
        file.Write("gmm/golu_core_awakening.dat", "1")
    end

    if not WasCompleted and ArgState.Unlocked >= #Pages then
        RunConsoleCommand("spawnmenu_reload")
    end
end

local CoreKey       = nil
local CoreKeyWarned = ""
local function ResolveCoreKey()
    local Ok, Key = pcall(GMM.Func.GetMapKeyOrNil)
    if Ok and Key ~= nil and MapKnown[Key] then return Key end
    for i = 1, #MapList do
        local Name = MapList[i].Key
        if GMM.Maps[Name] == true then return Name end
    end
    return nil
end

local function GetMapKey()
    if CoreKey ~= nil then return CoreKey end
    CoreKey = ResolveCoreKey()
    if CoreKey == nil and CoreKeyWarned ~= game.GetMap() then
        CoreKeyWarned = game.GetMap()
        print("[GMM] CORE MAP KEY NOT FOUND! MAP: " .. CoreKeyWarned)
    end
    return CoreKey
end

local function FlatDistSqr(A, B)
    local Dx = A.x - B.x
    local Dy = A.y - B.y
    return Dx * Dx + Dy * Dy
end

-- ----------------------------------------------------------------------
-- АРГ: изучение карт
-- ----------------------------------------------------------------------
local Explore    = {}
local Sample     = nil
local SampledKey = nil
local Nav = {State = "None", NextAsk = 0}
local SampleStart  = Vector()
local SampleEnd    = Vector()
local SampleResult = {}
local SampleTrace  = {start = SampleStart, endpos = SampleEnd, mask = MASK_SOLID_BRUSHONLY, output = SampleResult}

local function CellId(Cx, Cy)
    return (Cx + 1024) * 2048 + (Cy + 1024)
end

local function GetExplore(Key)
    local Data = Explore[Key]
    if Data ~= nil then return Data end
    Data = {Visited = {}, Playable = nil, Total = 0, Count = 0, Dirty = false, Strict = false}
    local Saved = util.JSONToTable(CoreStore:GetString("explore_" .. Key, ""))
    if Saved ~= nil and Saved.Cells ~= nil then
        for i = 1, #Saved.Cells do
            Data.Visited[Saved.Cells[i]] = true
        end
        Data.Count = Saved.Count or #Saved.Cells
        Data.Total = Saved.Total or 0
    end
    Explore[Key] = Data
    return Data
end

local function GetProgress(Key)
    local Data = GetExplore(Key)
    if Data.Total <= 0 then return 0 end
    return math.min(Data.Count / Data.Total, 1)
end

local function MapNeedsExplore(Key)
    if GMM ~= nil and GMM.Func ~= nil and GMM.Func.MapNeedsExplore ~= nil then
        return GMM.Func.MapNeedsExplore(Key)
    end
    return true
end



local function SaveExplore()
    local Changed = false
    for Key, Data in pairs(Explore) do
        if Data.Dirty then
            local Cells = {}
            for Id in pairs(Data.Visited) do
                Cells[#Cells + 1] = Id
            end
            CoreStore:Set("explore_" .. Key, util.TableToJSON({Cells = Cells, Total = Data.Total, Count = Data.Count}), true)
            Data.Dirty = false
            Changed = true
        end
    end
    if Changed then
        CoreStore:Save()
    end
end

timer.Create("gmm_Core_Save", SaveDelay, 0, function()
    pcall(SaveExplore)
end)

hook.Add("ShutDown", "gmm_Core_Save", function()
    pcall(SaveExplore)
end)

local function MarkCell(Data, Id)
    if Data.Visited[Id] then return end
    local Playable = Data.Playable
    if Playable ~= nil and not Playable[Id] then
        if Data.Strict then return end
        Playable[Id] = true
        Data.Total   = Data.Total + 1
    end
    Data.Visited[Id] = true
    Data.Count       = Data.Count + 1
    Data.Dirty       = true
end

local function TrackExplore(Ply, Data)
    local Pos = Ply:GetPos()
    local Cx  = math.floor(Pos.x / CellSize)
    local Cy  = math.floor(Pos.y / CellSize)
    MarkCell(Data, CellId(Cx, Cy))
    if Data.Playable == nil then return end
    for Dx = -1, 1 do
        for Dy = -1, 1 do
            local Id = CellId(Cx + Dx, Cy + Dy)
            if Data.Playable[Id] and not Data.Visited[Id] then
                local CenterX = (Cx + Dx + 0.5) * CellSize - Pos.x
                local CenterY = (Cy + Dy + 0.5) * CellSize - Pos.y
                if CenterX * CenterX + CenterY * CenterY < ViewRadiusSqr then MarkCell(Data, Id) end
            end
        end
    end
end

local function HasGround(X, Y, ZMin, ZMax)
    for Z = ZMax, ZMin, -SampleStepZ do
        SampleStart:SetUnpacked(X, Y, Z)
        if bit.band(util.PointContents(SampleStart), CONTENTS_SOLID) == 0 then
            SampleEnd:SetUnpacked(X, Y, Z - SampleStepZ)
            util.TraceLine(SampleTrace)
            if SampleResult.Hit and not SampleResult.HitSky then return true end
        end
    end
    return false
end

local function FinishSample()
    local Data     = GetExplore(Sample.Key)
    local Playable = Sample.Playable
    local Total    = Sample.Total
    if Total == 0 then
        print("[GMM] CORE MAP SAMPLE FOUND NO FLOOR! MAP: " .. Sample.Key)
        Total = FallbackTotal
    end
    local Count = 0
    for Id in pairs(Data.Visited) do
        Count = Count + 1
        if not Playable[Id] then
            Playable[Id] = true
            Total        = Total + 1
        end
    end
    Data.Playable = Playable
    Data.Total    = Total
    Data.Count    = Count
    Data.Strict   = false
    Data.Dirty    = true
    Sample = nil
    timer.Remove("gmm_Core_Sample")
end

local function SampleStep()
    if Sample == nil then return end
    local Near  = CellSize * 0.25
    local Far   = CellSize * 0.75
    local Begin = SysTime()
    while SysTime() - Begin < SampleBudget do
        if Sample.Cy > Sample.MaxCy then
            FinishSample()
            return
        end
        local X0   = Sample.Cx * CellSize
        local Y0   = Sample.Cy * CellSize
        local ZMin = Sample.ZMin
        local ZMax = Sample.ZMax
        local Found = HasGround(X0 + Near, Y0 + Near, ZMin, ZMax)
        if not Found then Found = HasGround(X0 + Far, Y0 + Near, ZMin, ZMax) end
        if not Found then Found = HasGround(X0 + Near, Y0 + Far, ZMin, ZMax) end
        if not Found then Found = HasGround(X0 + Far, Y0 + Far, ZMin, ZMax) end
        if Found then
            Sample.Playable[CellId(Sample.Cx, Sample.Cy)] = true
            Sample.Total = Sample.Total + 1
        end
        Sample.Cx = Sample.Cx + 1
        if Sample.Cx > Sample.MaxCx then
            Sample.Cx = Sample.MinCx
            Sample.Cy = Sample.Cy + 1
        end
    end
end

local function SampleTick()
    local Ok, Error = pcall(SampleStep)
    if Ok then return end
    print("[GMM] CORE MAP SAMPLE FAILED! " .. tostring(Error))
    if Sample == nil then
        timer.Remove("gmm_Core_Sample")
        return
    end
    Sample.Total = 0
    FinishSample()
end

local function StartSample(Key)
    local Mins = Vector(-SampleLimit, -SampleLimit, -SampleLimit)
    local Maxs = Vector(SampleLimit, SampleLimit, SampleLimit)
    local Ok, WorldMins, WorldMaxs = pcall(function() return game.GetWorld():GetModelBounds() end)
    if Ok and WorldMins ~= nil and WorldMaxs ~= nil and WorldMins:DistToSqr(WorldMaxs) > 1 then
        Mins = WorldMins
        Maxs = WorldMaxs
    end
    local MinX = math.max(Mins.x, -SampleLimit)
    local MinY = math.max(Mins.y, -SampleLimit)
    local MaxX = math.min(Maxs.x, SampleLimit)
    local MaxY = math.min(Maxs.y, SampleLimit)
    Sample = {
        Key      = Key,
        Playable = {},
        Total    = 0,
        MinCx    = math.floor(MinX / CellSize),
        MaxCx    = math.floor(MaxX / CellSize),
        MaxCy    = math.floor(MaxY / CellSize),
        ZMin     = math.max(Mins.z, -SampleLimit),
        ZMax     = math.min(Maxs.z, SampleLimit)
    }
    Sample.Cx = Sample.MinCx
    Sample.Cy = math.floor(MinY / CellSize)
    timer.Create("gmm_Core_Sample", SampleDelay, 0, SampleTick)
end

local function RequestNav()
    net.Start("gmm_CoreNavRequest")
    net.SendToServer()
end

local function StartFallback(Key)
    if Nav.State ~= "Waiting" then return end
    Nav.State   = "Failed"
    Nav.NextAsk = RealTime() + NavRetrySeconds
    StartSample(Key)
end

local function BeginNav(Key)
    Sample = nil
    timer.Remove("gmm_Core_Sample")
    timer.Remove("gmm_Core_NavTimeout")
    Nav.State = "Waiting"
    if not pcall(RequestNav) then
        StartFallback(Key)
        return
    end
    timer.Create("gmm_Core_NavTimeout", NavWaitSeconds, 1, function()
        StartFallback(Key)
    end)
end

local function ApplyNav(Key, Set, Total)
    local Data  = GetExplore(Key)
    local Count = 0
    for Id in pairs(Data.Visited) do
        if Set[Id] then Count = Count + 1 end
    end
    Sample = nil
    timer.Remove("gmm_Core_Sample")
    timer.Remove("gmm_Core_NavTimeout")
    Data.Playable = Set
    Data.Total    = Total
    Data.Count    = Count
    Data.Strict   = true
    Data.Dirty    = true
    Nav.State = "Ready"
end

net.Receive("gmm_CoreNavData", function()
    local MapName = net.ReadString()
    local Count   = net.ReadUInt(16)
    local Set     = {}
    for i = 1, Count do
        Set[net.ReadUInt(22)] = true
    end
    if MapName ~= game.GetMap() then return end
    if Nav.State == "None" or Nav.State == "Ready" then return end
    local Key = GetMapKey()
    if Key == nil then return end
    if Count == 0 then
        StartFallback(Key)
        return
    end
    ApplyNav(Key, Set, Count)
end)

local function WatchExplore(Ply)
    local Key = GetMapKey()
    if Key == nil then return end
    if SampledKey ~= Key then
        SampledKey = Key
        BeginNav(Key)
    end
    if Nav.State == "Failed" and RealTime() >= Nav.NextAsk then
        Nav.NextAsk = RealTime() + NavRetrySeconds
        pcall(RequestNav)
    end
    TrackExplore(Ply, GetExplore(Key))
end

-- ----------------------------------------------------------------------
-- АРГ: условия
-- ----------------------------------------------------------------------
local FallUntil = 0
local function StareReset()
    ArgState.Stare = 0
    return false
end

local Conditions = {}
Conditions[2] = function(Ply)
    if not GMM.Maps.Goofy then return false end
    return Ply:GetPos():DistToSqr(HolePos) < HoleDistSqr
end

Conditions[3] = function(Ply)
    return GMM.Func.MazeCompleted()
end

Conditions[4] = function(Ply)
    if GMM ~= nil and type(GMM.MapInfo) == "table" then
        for Key in pairs(GMM.MapInfo) do
            if MapNeedsExplore(Key) and GetProgress(Key) < ExploreGoal then return false end
        end
        return true
    end
    for i = 1, #MapList do
        local Key = MapList[i].Key
        if MapNeedsExplore(Key) and GetProgress(Key) < ExploreGoal then return false end
    end
    return true
end

Conditions[5] = function(Ply)
    local Trace = Ply:GetEyeTrace()
    local Ent   = Trace.Entity
    if not IsValid(Ent) then return StareReset() end
    if Ent.GetTextID == nil then return StareReset() end
    if not Ent:GetTextRare() then return StareReset() end
    if Ent:GetTextRandom() then return StareReset() end
    if Ent:GetTextMix() then return StareReset() end
    if Trace.HitPos:DistToSqr(Trace.StartPos) > StareDistSqr then return StareReset() end
    ArgState.Stare = ArgState.Stare + WatchDelay
    return ArgState.Stare >= StareSeconds
end

local function HasLoudRadio(Pos)
    local Radios = ents.FindByClass("gmm_radio")
    for i = 1, #Radios do
        local Radio    = Radios[i]
        local RadioPos = Radio:GetPos()
        if Radio:GetPlaying() and Radio:GetVariant() == RadioLoud then
            if RadioPos:DistToSqr(Pos) < RadioDistSqr and FlatDistSqr(RadioPos, TunnelPos) < TunnelRadiusSqr then return true end
        end
    end
    return false
end

local function IsFallingWithRadio(Ply)
    if Ply:GetVelocity().z > -FallSpeed then return false end
    local Pos = Ply:GetPos()
    if FlatDistSqr(Pos, TunnelPos) > TunnelRadiusSqr then return false end
    return HasLoudRadio(Pos)
end

local function WatchFall(Ply)
    if ArgState.Unlocked + 1 ~= #Pages then return end
    if Ply:Alive() then
        if IsFallingWithRadio(Ply) then FallUntil = RealTime() + FallGrace end
        return
    end
    if RealTime() < FallUntil then UnlockPage(#Pages) end
    FallUntil = 0
end

local WatchError = ""
local function Watch()
    local Ply = LocalPlayer()
    if not IsValid(Ply) then return end
    WatchFall(Ply)
    if not Ply:Alive() then return end
    if ArgState.Unlocked >= #Pages then return end
    WatchExplore(Ply)
    local Next  = ArgState.Unlocked + 1
    local Check = Conditions[Next]
    if Check == nil then return end
    if Check(Ply) then UnlockPage(Next) end
end

timer.Create("gmm_Core_ArgWatch", WatchDelay, 0, function()
    local Ok, Error = pcall(Watch)
    if Ok then return end
    Error = tostring(Error)
    if Error == WatchError then return end
    WatchError = Error
    print("[GMM] CORE WATCH FAILED! " .. Error)
end)

-- ----------------------------------------------------------------------
-- АРГ: панель
-- ----------------------------------------------------------------------
local function DrawMaps(w, Y)
    local Current = GetMapKey()
    local BarX    = Pad + 100
    local BarW    = w - BarX - Pad - 48
    for i = 1, #MapList do
        local Info      = MapList[i]
        local Data      = GetExplore(Info.Key)
        local Progress  = GetProgress(Info.Key)
        local Required  = MapNeedsExplore(Info.Key)
        local GoalX     = BarX + math.floor(BarW * ExploreGoal)
        local Done      = (not Required) or Progress >= ExploreGoal
        local RowY      = Y + (i - 1) * MapRowH
        local Name      = Info.Name
        local Percent   = math.floor(Progress * 100) .. "%"
        local FillColor = ColorRed
        local TextColor = ColorDim
        if Info.Key == Current then Name = "> " .. Name end
        if Info.Key == Current and Data.Playable == nil then Percent = "..." end
        if Done then
            FillColor = ColorBone
            TextColor = ColorBone
        end
        if not Required then
            FillColor = ColorFaint
            TextColor = ColorFaint
            Percent = "НЕ ТРЕБУЕТСЯ"
        end
        draw.SimpleText(Name, "gmm_Core_Small", Pad, RowY + 3, TextColor)
        surface.SetDrawColor(ColorFaint)
        surface.DrawRect(BarX, RowY + 4, BarW, 10)
        surface.SetDrawColor(FillColor)
        surface.DrawRect(BarX, RowY + 4, math.floor(BarW * Progress), 10)
        if Required then
            surface.SetDrawColor(ColorBone)
            surface.DrawRect(GoalX, RowY + 2, 1, 14)
        end
        draw.SimpleText(Percent, "gmm_Core_Small", w - Pad, RowY + 3, TextColor, TEXT_ALIGN_RIGHT)
    end
end

local ViewCache = {Key = nil, Playable = nil, DataTotal = -1, DataCount = -1, Ready = false, Empty = true, Gray = {}, Red = {}, MinCx = 0, MaxCy = 0, SpanX = 1, SpanY = 1}

local function ExpandBounds(Bounds, Id)
    local Cx = math.floor(Id / 2048) - 1024
    local Cy = Id % 2048 - 1024
    if Cx < Bounds.MinCx then Bounds.MinCx = Cx end
    if Cx > Bounds.MaxCx then Bounds.MaxCx = Cx end
    if Cy < Bounds.MinCy then Bounds.MinCy = Cy end
    if Cy > Bounds.MaxCy then Bounds.MaxCy = Cy end
end

local function GetCellState(Data, Id)
    local Playable = Data.Playable
    if Playable ~= nil and not Playable[Id] then return 0 end
    if Data.Visited[Id] then return 2 end
    if Playable ~= nil then return 1 end
    return 0
end

local function AddRun(Runs, X, Y, Length)
    local Count = #Runs
    Runs[Count + 1] = X
    Runs[Count + 2] = Y
    Runs[Count + 3] = Length
end

local function RebuildView(Key, Data)
    local Bounds   = {MinCx = math.huge, MaxCx = -math.huge, MinCy = math.huge, MaxCy = -math.huge}
    local Gray     = {}
    local Red      = {}
    local Playable = Data.Playable
    for Id in pairs(Data.Visited) do
        if Playable == nil or Playable[Id] then ExpandBounds(Bounds, Id) end
    end
    if Playable ~= nil then
        for Id in pairs(Playable) do ExpandBounds(Bounds, Id) end
    end
    ViewCache.Key       = Key
    ViewCache.Playable  = Playable
    ViewCache.DataTotal = Data.Total
    ViewCache.DataCount = Data.Count
    ViewCache.Ready     = Playable ~= nil
    ViewCache.Empty     = Bounds.MinCx == math.huge
    ViewCache.Gray      = Gray
    ViewCache.Red       = Red
    if ViewCache.Empty then return end
    local MinCx = Bounds.MinCx
    local MaxCx = Bounds.MaxCx
    ViewCache.MinCx = MinCx
    ViewCache.MaxCy = Bounds.MaxCy
    ViewCache.SpanX = MaxCx - MinCx + 1
    ViewCache.SpanY = Bounds.MaxCy - Bounds.MinCy + 1
    for Cy = Bounds.MinCy, Bounds.MaxCy do
        local Row      = Bounds.MaxCy - Cy
        local RunState = 0
        local RunStart = MinCx
        for Cx = MinCx, MaxCx + 1 do
            local State = 0
            if Cx <= MaxCx then State = GetCellState(Data, CellId(Cx, Cy)) end
            if State ~= RunState then
                if RunState == 1 then AddRun(Gray, RunStart - MinCx, Row, Cx - RunStart) end
                if RunState == 2 then AddRun(Red,  RunStart - MinCx, Row, Cx - RunStart) end
                RunState = State
                RunStart = Cx
            end
        end
    end
end

local function DrawRuns(Runs, OffX, OffY, Cell, Height)
    for i = 1, #Runs, 3 do
        surface.DrawRect(OffX + Runs[i] * Cell, OffY + Runs[i + 1] * Cell, Runs[i + 2] * Cell, Height)
    end
end

local function DrawExploreView(X, Y, W, H)
    local Now = RealTime()
    surface.SetDrawColor(ColorFaint)
    surface.DrawOutlinedRect(X, Y, W, H, 1)
    local Key = GetMapKey()
    if Key == nil then
        draw.SimpleText("КАРТА НЕ ИЗВЕСТНА", "gmm_Core_Small", X + W / 2, Y + H / 2, ColorDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        return
    end
    local Data = GetExplore(Key)
    local Stale = ViewCache.Key ~= Key or ViewCache.DataTotal ~= Data.Total or ViewCache.DataCount ~= Data.Count
    if ViewCache.Playable ~= Data.Playable then Stale = true end
    if ViewCache.Ready ~= (Data.Playable ~= nil) then Stale = true end
    if Stale then RebuildView(Key, Data) end
    if ViewCache.Empty then
        draw.SimpleText("НЕТ ДАННЫХ", "gmm_Core_Small", X + W / 2, Y + H / 2, ColorDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        return
    end
    local Inner = 10
    local SpanX = ViewCache.SpanX
    local SpanY = ViewCache.SpanY
    local Cell  = math.min((W - Inner * 2) / SpanX, (H - Inner * 2) / SpanY)
    local OffX  = X + (W - Cell * SpanX) / 2
    local OffY  = Y + (H - Cell * SpanY) / 2
    local Gap   = 0
    if Cell > 4 then Gap = 1 end
    local Height = Cell - Gap
    surface.SetDrawColor(ColorFaint)
    DrawRuns(ViewCache.Gray, OffX, OffY, Cell, Height)
    surface.SetDrawColor(ColorRed)
    DrawRuns(ViewCache.Red, OffX, OffY, Cell, Height)
    local Ply = LocalPlayer()
    if IsValid(Ply) and math.floor(Now * 3) % 2 == 0 then
        local Pos = Ply:GetPos()
        local Px  = OffX + (Pos.x / CellSize - ViewCache.MinCx) * Cell
        local Py  = OffY + (ViewCache.MaxCy + 1 - Pos.y / CellSize) * Cell
        surface.SetDrawColor(ColorBone)
        surface.DrawRect(Px - 2, Py - 2, 5, 5)
    end
    draw.SimpleText("КАРТА: " .. string.upper(Key), "gmm_Core_Small", X + 6, Y + 4, ColorDim)
    if Data.Playable == nil then
        draw.SimpleText("СКАНИРОВАНИЕ...", "gmm_Core_Small", X + W - 6, Y + 4, ColorRed, TEXT_ALIGN_RIGHT)
    end
end

local function GetExtraH(Page)
    if not Page.Maps then return 0 end
    local Result = #MapList * MapRowH + 8 + ToggleH + 6
    if ShowExplored then Result = Result + ViewH + 8 end
    return Result
end

local function CreateArg(Panel)
    local Arg = vgui.Create("DPanel")
    Arg:SetTall(260)
    Arg.PlainLines = {}
    Arg.LineChars  = {}
    Arg.Shown      = {}
    Arg.WrapW      = -1
    Arg.ShownPage  = 0
    Arg.CacheSlot  = -1
    Arg.ExtraH     = 0
    local Tabs = {}
    for i = 1, #Pages do
        local Number = tostring(i)
        local Tab = vgui.Create("DButton", Arg)
        Tab:SetText("")
        Tab:SetCursor("hand")
        Tab.Paint = function(self, w, h)
            if i > ArgState.Unlocked then
                surface.SetDrawColor(ColorFaint)
                surface.DrawOutlinedRect(0, 0, w, h, 1)
                draw.SimpleText("▒", "gmm_Core_Text", w / 2, h / 2, ColorFaint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                return
            end
            if i == ArgState.Page then
                surface.SetDrawColor(ColorBone)
                surface.DrawRect(0, 0, w, h)
                draw.SimpleText(Number, "gmm_Core_Text", w / 2, h / 2, ColorBack, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                return
            end
            local Border = ColorDim
            if self:IsHovered() then Border = ColorRed end
            surface.SetDrawColor(Border)
            surface.DrawOutlinedRect(0, 0, w, h, 1)
            draw.SimpleText(Number, "gmm_Core_Text", w / 2, h / 2, Border, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        Tab.DoClick = function()
            if i > ArgState.Unlocked then
                surface.PlaySound("buttons/button10.wav")
                return
            end
            ArgState.Page = i
            surface.PlaySound("buttons/blip1.wav")
        end
        Tabs[i] = Tab
    end
    local Toggle = vgui.Create("DButton", Arg)
    Toggle:SetText("")
    Toggle:SetCursor("hand")
    Toggle:SetVisible(false)
    Toggle.Paint = function(self, w, h)
        local Hot    = self:IsHovered()
        local Border = ColorDim
        local Power  = 0
        if Hot then
            Border = ColorRed
            Power  = 1
        end
        surface.SetDrawColor(Border)
        surface.DrawOutlinedRect(0, 3, 14, 14, 1)
        if ShowExplored then
            surface.SetDrawColor(ColorRed)
            surface.DrawRect(3, 6, 8, 8)
        end
        DrawGlitchText("ПОКАЗАТЬ ИЗУЧЕННЫЕ ОБЛАСТИ", "gmm_Core_Small", 22, h / 2, ColorBone, Power, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
    end
    Toggle.DoClick = function()
        ShowExplored = not ShowExplored
        local Value = 0
        if ShowExplored then Value = 1 end
        CoreStore:Set("show_explored", Value)
        surface.PlaySound("buttons/blip1.wav")
        Arg:InvalidateLayout()
    end
    Arg.Rebuild = function(self, Width)
        local Page  = Pages[ArgState.Page]
        local Plain = {}
        local Chars = {}
        for i = 1, #Page.Text do
            local Paragraph = Page.Text[i]
            if Paragraph == "" then
                Plain[#Plain + 1] = ""
            else
                local Wrapped = WrapLines(Paragraph, "gmm_Core_Text", Width)
                for j = 1, #Wrapped do
                    Plain[#Plain + 1] = Wrapped[j]
                end
            end
        end
        for i = 1, #Plain do
            Chars[i] = SplitChars(Plain[i])
        end
        self.PlainLines = Plain
        self.LineChars  = Chars
        self.Shown      = {}
        self.WrapW      = Width
        self.ShownPage  = ArgState.Page
        self.CacheSlot  = -1
    end
    Arg.Corrupt = function(self, Rate)
        for i = 1, #self.PlainLines do
            if Rate <= 0 or self.PlainLines[i] == "" then
                self.Shown[i] = self.PlainLines[i]
            else
                local Chars = self.LineChars[i]
                local Parts = {}
                for j = 1, #Chars do
                    local Char = Chars[j]
                    if Char ~= " " and math.random() < Rate then Char = Glyphs[math.random(#Glyphs)] end
                    Parts[j] = Char
                end
                self.Shown[i] = table.concat(Parts)
            end
        end
    end
    Arg.PerformLayout = function(self, w, h)
        if w < 60 then return end
        for i = 1, #Tabs do
            Tabs[i]:SetPos(Pad + (i - 1) * (ArgTabW + 6), 34)
            Tabs[i]:SetSize(ArgTabW, 24)
        end
        local Width = w - Pad * 2
        if self.WrapW ~= Width or self.ShownPage ~= ArgState.Page then self:Rebuild(Width) end
        local Page    = Pages[ArgState.Page]
        local TextEnd = ArgTextY + #self.PlainLines * ArgLineH
        self.ExtraH = GetExtraH(Page)
        if Page.Maps then
            Toggle:SetVisible(true)
            Toggle:SetPos(Pad, TextEnd + 6 + #MapList * MapRowH + 4)
            Toggle:SetSize(ToggleW, ToggleH)
        else
            Toggle:SetVisible(false)
        end
        local Needed = TextEnd + self.ExtraH + 44
        if self:GetTall() ~= Needed then self:SetTall(Needed) end
    end
    Arg.Think = function(self)
        if self.ShownPage ~= ArgState.Page then self:InvalidateLayout() end
    end
    Arg.Paint = function(self, w, h)
        local Now  = RealTime()
        local Slot = math.floor(Now * 10)
        local Hot  = self:IsHovered() or self:IsChildHovered()
        surface.SetDrawColor(ColorBack)
        surface.DrawRect(0, 0, w, h)
        if Slot ~= self.CacheSlot then
            self.CacheSlot = Slot
            local Rate = CorruptIdle
            if Hot then
                Rate = 0
            elseif Hash(Slot) < 0.05 then
                Rate = CorruptBurst
            end
            self:Corrupt(Rate)
        end
        local TitlePower = 0
        if Hash(Slot * 1.9) < 0.08 then TitlePower = 2 end
        draw.SimpleText("ДОКУМЕНТ " .. ArgState.Page .. "/" .. #Pages, "gmm_Core_Small", Pad, 12, ColorDim)
        DrawGlitchText(Pages[ArgState.Page].Title, "gmm_Core_Text", w - Pad, 10, ColorRed, TitlePower, TEXT_ALIGN_RIGHT)
        local Count      = #self.Shown
        local GlitchLine = 0
        if Count > 0 and not Hot and Hash(Slot * 3.3) < 0.3 then
            GlitchLine = math.floor(Hash(Slot * 0.77) * Count) + 1
        end
        for i = 1, Count do
            local Line = self.Shown[i]
            if Line ~= "" then
                local Y = ArgTextY + (i - 1) * ArgLineH
                if i == GlitchLine then
                    DrawGlitchText(Line, "gmm_Core_Text", Pad, Y, ColorBone, 2)
                else
                    draw.SimpleText(Line, "gmm_Core_Text", Pad, Y, ColorBone)
                end
            end
        end
        local TextEnd = ArgTextY + #self.PlainLines * ArgLineH
        if self.ExtraH > 0 then
            DrawMaps(w, TextEnd + 6)
            if ShowExplored then DrawExploreView(Pad, TextEnd + 6 + #MapList * MapRowH + 4 + ToggleH + 6, w - Pad * 2, ViewH) end
        end
        local FooterY = TextEnd + self.ExtraH + 14
        if ArgState.Unlocked < #Pages then
            if ArgState.Page == ArgState.Unlocked then
                draw.SimpleText("▒▒▒ СЛЕДУЮЩИЙ ДОКУМЕНТ ЗАКРЫТ ▒▒▒", "gmm_Core_Small", Pad, FooterY, ColorFaint)
            end
        else
            draw.SimpleText("- КОНЕЦ -", "gmm_Core_Small", Pad, FooterY, ColorRedDark)
        end
        DrawScan(w, h, Now, 40)
        DrawFrame(w, h, ColorDim)
    end
    Panel:AddItem(Arg)
    return Arg
end

concommand.Add("gmm_lazy_learn_maps", function()
    local TotalCells = 100
    local Cells      = {}
    local Visited    = {}
    for i = 1, TotalCells do
        Cells[i]   = i
        Visited[i] = true
    end
    local JsonData = util.TableToJSON({Cells = Cells, Total = TotalCells, Count = TotalCells})
    local Keys = {}
    if GMM ~= nil and type(GMM.MapInfo) == "table" then
        for Key, Info in pairs(GMM.MapInfo) do
            if type(Info) == "table" and Info.Core3Explore == true then
                Keys[#Keys + 1] = Key
            end
        end
    else
        for i = 1, #MapList do
            if MapNeedsExplore(MapList[i].Key) then Keys[#Keys + 1] = MapList[i].Key end
        end
    end
    for i = 1, #Keys do
        local Key = Keys[i]
        CoreStore:Set("explore_" .. Key, JsonData, true)
        Explore[Key] = {
            Visited  = Visited,
            Playable = Visited,
            Total    = TotalCells,
            Count    = TotalCells,
            Dirty    = false,
            Strict   = true
        }
    end
    CoreStore:Save()
    ViewCache.Key = nil
    print("[GMM] [LAZY] ALL MAPS LEARNED AT 100%!")
    Say("Все карты изучены на 100%. Проверка 3/5 выполнена.", true)
end)

-- ----------------------------------------------------------------------
-- Кнопки
-- ----------------------------------------------------------------------
local function CreateGrid(Columns, ItemH, Count)
    local Grid = vgui.Create("DPanel")
    Grid:SetPaintBackground(false)
    Grid:SetTall(math.ceil(Count / Columns) * (ItemH + GridGap) - GridGap)
    Grid.PerformLayout = function(self, w, h)
        local ItemW = (w - GridGap * (Columns - 1)) / Columns
        for i, Child in ipairs(self:GetChildren()) do
            local Column = (i - 1) % Columns
            local Row    = math.floor((i - 1) / Columns)
            Child:SetPos(math.floor(Column * (ItemW + GridGap)), Row * (ItemH + GridGap))
            Child:SetSize(math.floor(ItemW), ItemH)
        end
    end
    return Grid
end

local function CreateButton(Parent, Label, Action)
    local Button = vgui.Create("DButton", Parent)
    Button:SetText("")
    Button:SetCursor("hand")
    Button.Label   = Label
    Button.Presses = 0
    Button.Paint = function(self, w, h)
        local Hot  = self:IsHovered()
        local Down = self:IsDown()
        if Down then
            surface.SetDrawColor(ColorBone)
        else
            surface.SetDrawColor(ColorBack)
        end
        surface.DrawRect(0, 0, w, h)
        if Down then
            draw.SimpleText(self.Label, "gmm_Core_Text", w / 2, h / 2, ColorBack, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            return
        end
        local Power = 0
        if Hot then Power = 1.2 end
        DrawGlitchText(self.Label, "gmm_Core_Text", w / 2, h / 2, ColorBone, Power, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        if Hot then
            DrawFrame(w, h, ColorRed)
        else
            DrawFrame(w, h, ColorFaint)
        end
    end
    Button.DoClick = function(self)
        self.Presses = self.Presses + 1
        Action(self)
    end
    return Button
end

-- ----------------------------------------------------------------------
-- Фантом (кнопка ЭХО)
-- ----------------------------------------------------------------------
local Phantom             = nil
local PhantomWeapon       = nil
local PhantomFlash        = nil
local PhantomFlashOn      = false
local PhantomFlashLastKey = false
local PhantomHistory      = {}
local PhantomUseQueue     = {}
local PhantomLastPos      = nil
local PhantomNextStep     = 0
local PhantomNextRecord   = 0
local PhantomNextUseSend  = 0
local PhantomDelay        = 3.2
local PhantomRecordGap    = 0.02
local PhantomFootsteps    = {
    "player/footsteps/concrete1.wav",
    "player/footsteps/concrete2.wav",
    "player/footsteps/concrete3.wav",
    "player/footsteps/concrete4.wav"
}

local function GetRealWorldWeaponModel(Wep)
    if not IsValid(Wep) then return nil end
    local WModel = Wep:GetWeaponWorldModel()
    if WModel and WModel ~= "" then return WModel end
    if Wep.WorldModel and Wep.WorldModel ~= "" then return Wep.WorldModel end
    local Mdl = Wep:GetModel()
    if Mdl and Mdl ~= "" and not string.find(string.lower(Mdl), "/v_") then
        return Mdl
    end
    return nil
end

local function CapturePlayerPoseParams(Ply)
    local PoseData = {}
    local Count = Ply:GetNumPoseParameters() or 0
    for i = 0, Count - 1 do
        local Name = Ply:GetPoseParameterName(i)
        if Name and Name ~= "" then
            PoseData[i] = Ply:GetPoseParameter(Name)
        end
    end
    return PoseData
end

local function ApplyPoseParamsToPhantom(Actor, PoseData)
    if not PoseData then return end
    for i, NormVal in pairs(PoseData) do
        local Min, Max = Actor:GetPoseParameterRange(i)
        if Min and Max then
            local RealVal = Min + (Max - Min) * NormVal
            Actor:SetPoseParameter(i, RealVal)
        end
    end
end

local function PhantomUpdateWeapon(WepModel)
    if not IsValid(Phantom) or not WepModel or WepModel == "" then
        if IsValid(PhantomWeapon) then
            PhantomWeapon:Remove()
            PhantomWeapon = nil
        end
        return
    end

    if not IsValid(PhantomWeapon) then
        PhantomWeapon = ClientsideModel(WepModel, RENDERGROUP_TRANSLUCENT)
        if IsValid(PhantomWeapon) then
            PhantomWeapon:SetParent(Phantom)
            PhantomWeapon:AddEffects(EF_BONEMERGE)
            PhantomWeapon:SetNoDraw(false)
            PhantomWeapon.RenderOverride = function(self) end
        end
    else
        if PhantomWeapon:GetModel() ~= WepModel then
            PhantomWeapon:SetModel(WepModel)
        end
    end
end

local function PhantomRemove()
    if IsValid(Phantom) then Phantom:Remove() end
    if IsValid(PhantomWeapon) then PhantomWeapon:Remove() end
    if PhantomFlash ~= nil and PhantomFlash:IsValid() then PhantomFlash:Remove() end
    Phantom             = nil
    PhantomWeapon       = nil
    PhantomFlash        = nil
    PhantomFlashOn      = false
    PhantomUseQueue     = {}
    PhantomHistory      = {}
    PhantomLastPos      = nil
end

local function PhantomCreate()
    local Ply = LocalPlayer()
    if not IsValid(Ply) then return end
    PhantomRemove()

    local ModelName = Ply:GetModel()
    if not ModelName or ModelName == "" then
        ModelName = "models/player/kleiner.mdl"
    end

    Phantom = ClientsideModel(ModelName, RENDERGROUP_TRANSLUCENT)
    if IsValid(Phantom) then
        Phantom:SetNoDraw(false)
        Phantom:SetRenderMode(RENDERMODE_TRANSCOLOR)
        Phantom.__SpawnTime = CurTime()
        Phantom.__CurrentAlpha = 0
        Phantom.__SpawnPos = Ply:GetPos()

        local PC = Ply:GetPlayerColor() or Vector(0.24, 0.35, 0.6)
        Phantom.GetPlayerColor = function(self)
            return PC
        end

        Phantom.RenderOverride = function(self)
            local Alpha = (self.__CurrentAlpha or 204) / 255
            render.SetBlend(Alpha)
            self:DrawModel()
            if IsValid(PhantomWeapon) then
                PhantomWeapon:DrawModel()
            end
            render.SetBlend(1)
        end

        Phantom:SetPos(Ply:GetPos())
        Phantom:SetAngles(Angle(0, Ply:EyeAngles().y, 0))
        Phantom:SetSkin(Ply:GetSkin())

        for i = 0, Ply:GetNumBodyGroups() - 1 do
            Phantom:SetBodygroup(i, Ply:GetBodygroup(i))
        end

        local CurrentSeq = Ply:GetSequence()
        Phantom:ResetSequence(CurrentSeq)
        Phantom:SetCycle(Ply:GetCycle())
        Phantom:SetPlaybackRate(Ply:GetPlaybackRate() or 1.0)
        ApplyPoseParamsToPhantom(Phantom, CapturePlayerPoseParams(Ply))

        local ActiveWep = Ply:GetActiveWeapon()
        if IsValid(ActiveWep) then
            local WepMdl = GetRealWorldWeaponModel(ActiveWep)
            if WepMdl and WepMdl ~= "" then
                PhantomUpdateWeapon(WepMdl)
            end
        end
    end
end

local function PhantomStep(Pos)
    local Step = PhantomFootsteps[math.random(#PhantomFootsteps)]
    sound.Play(Step, Pos, 75, 70, 1)
    timer.Simple(0.32, function() sound.Play(Step, Pos, 65, 56, 0.55) end)
    timer.Simple(0.66, function() sound.Play(Step, Pos, 55, 46, 0.3) end)
end

local function PhantomFireUse(Ent, PhantomEye)
    if not IsValid(Ent) then return end
    net.Start("gmm_PhantomUse")
    net.WriteEntity(Ent)
    net.WriteInt(Ent:EntIndex(), 16)
    net.SendToServer()
    sound.Play("buttons/blip1.wav", PhantomEye, 65, 115, 0.8)
end

local function PhantomProcessUseQueue(Now, LocalPly)
    if #PhantomUseQueue == 0 then return end
    local First = PhantomUseQueue[1]
    if Now < First.Time + PhantomDelay then return end
    if Now < PhantomNextUseSend then return end

    table.remove(PhantomUseQueue, 1)
    PhantomNextUseSend = Now + 0.05

    if not IsValid(Phantom) then return end

    local PhantomEye = Phantom:GetPos() + Vector(0, 0, 64)
    local TargetEnt = First.Ent
    if IsValid(TargetEnt) then
        PhantomFireUse(TargetEnt, PhantomEye)
        return
    end

    if First.HitPos and First.HitPos:DistToSqr(PhantomEye) < 260 * 260 then
        local Near = ents.FindInSphere(First.HitPos, 64)
        for i = 1, #Near do
            local Cand = Near[i]
            if IsValid(Cand) and not Cand:IsPlayer() and Cand ~= Phantom and Cand ~= LocalPly then
                PhantomFireUse(Cand, PhantomEye)
                return
            end
        end
    end
end

net.Receive("gmm_PlayerUsedConfirm", function()
    local Ent = net.ReadEntity()
    local Idx = net.ReadInt(16)
    local Pos = net.ReadVector()

    if not IsValid(Ent) and Idx and Idx > 0 then
        Ent = Entity(Idx)
    end

    if IsValid(Ent) and not Ent:IsPlayer() and Ent ~= game.GetWorld() then
        table.insert(PhantomUseQueue, {
            Time   = CurTime(),
            Ent    = Ent,
            HitPos = Pos
        })
    end
end)

hook.Add("Think", "gmm_Core_Phantom", function()
    local Ply = LocalPlayer()
    if not IsValid(Ply) or not Ply:Alive() then
        if IsValid(Phantom) then PhantomRemove() end
        return
    end

    if Phantom == nil then return end

    if IsValid(Phantom) then
        local TimeAlive = CurTime() - (Phantom.__SpawnTime or CurTime())
        local Fade = math.Clamp(TimeAlive / 5.0, 0, 1)
        Phantom.__CurrentAlpha = math.floor(Fade * 204)

        local PC = Ply:GetPlayerColor() or Vector(0.24, 0.35, 0.6)
        Phantom.GetPlayerColor = function(self)
            return PC
        end
    end

    local Now = CurTime()
    if Now >= PhantomNextRecord then
        PhantomNextRecord = Now + PhantomRecordGap
        local ActiveWep = Ply:GetActiveWeapon()
        local WepModel  = GetRealWorldWeaponModel(ActiveWep)

        table.insert(PhantomHistory, {
            Time         = Now,
            Pos          = Ply:GetPos(),
            EyeAngles    = Ply:EyeAngles(),
            Sequence     = Ply:GetSequence(),
            Cycle        = Ply:GetCycle(),
            PlaybackRate = Ply:GetPlaybackRate(),
            PoseParams   = CapturePlayerPoseParams(Ply),
            WepModel     = WepModel,
            Model        = Ply:GetModel(),
            Speed2D      = Ply:GetVelocity():Length2D(),
            Flashlight   = Ply:FlashlightIsOn() or PhantomFlashOn
        })
    end

    while #PhantomHistory > 0 and (Now - PhantomHistory[1].Time) > (PhantomDelay + 1.5) do
        table.remove(PhantomHistory, 1)
    end

    local TargetTime  = Now - PhantomDelay
    local ReplayFrame = nil

    for i = #PhantomHistory, 1, -1 do
        if PhantomHistory[i].Time <= TargetTime then
            ReplayFrame = PhantomHistory[i]
            break
        end
    end

    if ReplayFrame then
        if not IsValid(Phantom) then
            PhantomCreate()
        end

        if IsValid(Phantom) then
            if Phantom:GetModel() ~= ReplayFrame.Model then
                Phantom:SetModel(ReplayFrame.Model)
            end

            Phantom:SetSkin(Ply:GetSkin())
            for i = 0, Ply:GetNumBodyGroups() - 1 do
                Phantom:SetBodygroup(i, Ply:GetBodygroup(i))
            end

            Phantom:SetPos(ReplayFrame.Pos)
            Phantom:SetAngles(Angle(0, ReplayFrame.EyeAngles.yaw, 0))

            if Phantom:GetSequence() ~= ReplayFrame.Sequence then
                Phantom:ResetSequence(ReplayFrame.Sequence)
            end
            Phantom:SetCycle(ReplayFrame.Cycle)
            Phantom:SetPlaybackRate(ReplayFrame.PlaybackRate or 1.0)
            ApplyPoseParamsToPhantom(Phantom, ReplayFrame.PoseParams)

            local LookTarget = ReplayFrame.Pos + Vector(0, 0, 64) + ReplayFrame.EyeAngles:Forward() * 200
            Phantom:SetEyeTarget(LookTarget)

            PhantomUpdateWeapon(ReplayFrame.WepModel)

            if ReplayFrame.Flashlight then
                if PhantomFlash == nil or not PhantomFlash:IsValid() then
                    PhantomFlash = ProjectedTexture()
                    PhantomFlash:SetTexture("effects/flashlight001")
                    PhantomFlash:SetFOV(60)
                    PhantomFlash:SetNearZ(8)
                    PhantomFlash:SetFarZ(3500)
                    PhantomFlash:SetBrightness(3)
                    PhantomFlash:SetColor(Color(255, 255, 255))
                end
                local EyeId    = Phantom:LookupAttachment("eyes")
                local EyePoint = EyeId ~= nil and EyeId > 0 and Phantom:GetAttachment(EyeId) or nil
                local FlashPos = EyePoint ~= nil and EyePoint.Pos or Phantom:GetPos() + Vector(0, 0, 64)
                local FlashAng = EyePoint ~= nil and EyePoint.Ang or Phantom:GetAngles()
                PhantomFlash:SetPos(FlashPos)
                PhantomFlash:SetAngles(FlashAng)
                PhantomFlash:Update()
            elseif PhantomFlash ~= nil then
                if PhantomFlash:IsValid() then PhantomFlash:Remove() end
                PhantomFlash = nil
            end

            if PhantomLastPos ~= nil and ReplayFrame.Speed2D > 80 then
                local Flat = ReplayFrame.Pos - PhantomLastPos
                Flat.z = 0
                if Flat:Length() > 4 and RealTime() >= PhantomNextStep then
                    PhantomNextStep = RealTime() + 0.38
                    PhantomStep(ReplayFrame.Pos)
                end
            end
            PhantomLastPos = ReplayFrame.Pos
        end

        PhantomProcessUseQueue(Now, Ply)
    else
        if IsValid(Phantom) then
            Phantom:SetPos(Phantom.__SpawnPos or Ply:GetPos())
            if Phantom:GetSequence() ~= Ply:GetSequence() then
                Phantom:ResetSequence(Ply:GetSequence())
            end
            Phantom:SetCycle(Ply:GetCycle())
            ApplyPoseParamsToPhantom(Phantom, CapturePlayerPoseParams(Ply))
        end
    end

    if vgui.GetKeyboardFocus() == nil then
        local KeyDown = input.IsKeyDown(KEY_F)
        if KeyDown and not PhantomFlashLastKey then
            PhantomFlashOn = not PhantomFlashOn
        end
        PhantomFlashLastKey = KeyDown
    end
end)

hook.Add("ShutDown", "gmm_Core_Phantom", function()
    PhantomRemove()
end)

hook.Add("ShutDown", "gmm_Core_Glitch", function()
    GlitchRestoreWorldMaterials()
    render.MaterialOverride(nil)
    render.SetColorModulation(1, 1, 1)
    render.SetBlend(1)
end)

-- ----------------------------------------------------------------------
-- Действия панели (кнопки)
-- ----------------------------------------------------------------------
local function CreateActions(Banner)
    local Grid = CreateGrid(2, ButtonH, 4)
    local Unknown = {
        function()
            Flash("", 0.4)
            surface.PlaySound("buttons/blip1.wav")
        end,
        function()
            Echo(3, 120)
        end,
        function()
            Flash("не оборачивайся", 2)
        end,
        function()
            Banner.ScrambleUntil = RealTime() + 2
        end,
        function()
            Shock(3)
            Echo(2, 90)
        end,
        function()
            Flash("0x47554C", 1.5)
        end,
        function()
            Flash("KERNEL: AGGRESSION SUPPRESSED", 2)
        end,
        function()
            Flash("THE RED PROTOCOL", 2)
        end,
        function()
            Flash("SIGTERM", 1)
        end,
        function()
            Flash("DOOR_0 // FIREWALL BYPASSED", 2.5)
        end,
        function()
            Flash("REBOOTING INTO REALITY_2.0...", 3)
        end,
        function()
            Shock(1.5)
            Flash("Pavel Pis. TV", 2)
        end
    }

    local Sigterm = CreateButton(Grid, "SIGTERM", function(Button)
        GlitchToggle()
        if Glitch.Active then
            GMM_C.MarkCoreEffectSeen("sigterm")
            Shock(1.2)
            Banner.ScrambleUntil = RealTime() + 3
            Unknown[math.random(#Unknown)]()

            if Button.Presses == 1 then
                Say("SIGTERM отправлен. GOLU почувствовал это. Ему было больно.")
            elseif math.random() < 0.28 then
                Say(RefuseLines[math.random(#RefuseLines)])
            end
        end
    end)
    Sigterm.Think = function(self)
        if Glitch.Active then
            self.Label = "UNDO"
        else
            self.Label = "SIGTERM"
        end
    end
    Sigterm.Paint = function(self, w, h)
        local Now  = RealTime()
        local Slot = math.floor(Now * 24)
        local Hot  = self:IsHovered()
        local Down = self:IsDown()
        local On   = Glitch.Active
        surface.SetDrawColor(8, 6, 8, 255)
        surface.DrawRect(0, 0, w, h)
        for i = 1, 5 do
            local BandY = (Now * (26 + i * 9) + i * 53) % (h + 24) - 12
            surface.SetDrawColor(255, 0, 60, On and 46 or 20)
            surface.DrawRect(0, BandY, w, 2 + i)
        end
        if On or Hot then
            for i = 1, 4 do
                if Hash(Slot + i * 3.3) < 0.5 then
                    surface.SetDrawColor(0, 230, 255, 30)
                    surface.DrawRect(Hash(Slot * 1.7 + i) * w, Hash(Slot * 2.3 + i) * h, 6 + Hash(Slot + i) * 26, 2 + Hash(Slot * 3.1 + i) * 5)
                end
            end
        end
        if Down then
            surface.SetDrawColor(205, 25, 38, 255)
            surface.DrawRect(0, 0, w, h)
            draw.SimpleText(self.Label, "gmm_Core_Text", w / 2, h / 2, ColorBack, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        else
            local Power = 0.5
            if Hot then Power = 2 end
            if On then Power = 3.5 end
            DrawGlitchText(self.Label, "gmm_Core_Text", w / 2, h / 2, ColorBone, Power, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        if On then
            DrawFrame(w, h, ColorRed)
        elseif Hot then
            DrawFrame(w, h, ColorSplitR)
        else
            DrawFrame(w, h, ColorFaint)
        end
    end

    local Lights = CreateButton(Grid, "ПОГАСИТЬ СВЕТ", function(Button)
        LightsToggle()
        if Blackout.Active then
            GMM_C.MarkCoreEffectSeen("lights")
            if Button.Presses == 1 then
                Say("Свет выключен. Совсем.")
            end
            timer.Simple(4, function()
                local Ply = LocalPlayer()
                if not IsValid(Ply) then return end
                if not Blackout.Active then return end
                Ply:EmitSound("buttons/blip1.wav", 55, 40)
            end)
        end
    end)
    Lights.Think = function(self)
        if Blackout.Active then
            self.Label = "ВЕРНУТЬ СВЕТ"
        else
            self.Label = "ПОГАСИТЬ СВЕТ"
        end
    end
    Lights.Paint = function(self, w, h)
        local Now   = RealTime()
        local Hot   = self:IsHovered()
        local On    = Blackout.Active
        local LampX = w - 22
        local LampY = h / 2
        if On then
            local Breath = 0.5 + 0.5 * math.sin(Now * 0.8)
            surface.SetDrawColor(3 + Breath * 4, 3 + Breath * 3, 5, 255)
            surface.DrawRect(0, 0, w, h)
            local Slot = math.floor(Now * 6)
            for i = 1, 3 do
                if Hash(Slot + i * 9.1) < 0.3 then
                    surface.SetDrawColor(130, 130, 140, 36)
                    surface.DrawRect(Hash(Slot * 1.3 + i) * w, Hash(Slot * 2.7 + i) * h, 1, 1)
                end
            end
            surface.SetDrawColor(40, 12, 14, 255)
            surface.DrawRect(LampX - 3, LampY - 3, 6, 6)
        else
            surface.SetDrawColor(18, 16, 13, 255)
            surface.DrawRect(0, 0, w, h)
            local Glow = 0.5 + 0.5 * math.sin(Now * 2.5)
            for i = 4, 1, -1 do
                local R = i * 8 + Glow * 3
                surface.SetDrawColor(255, 214, 130, (14 - i * 2) * (0.6 + 0.4 * Glow))
                surface.DrawRect(LampX - R, LampY - R, R * 2, R * 2)
            end
            surface.SetDrawColor(255, 220, 140, 26)
            surface.DrawRect(LampX - 28, LampY - 1, 22, 2)
            surface.DrawRect(LampX + 6 , LampY - 1, 22, 2)
            surface.SetDrawColor(255, 220, 140, 130 + 100 * Glow)
            surface.DrawRect(LampX - 3, LampY - 3, 6, 6)
        end
        local TextColor = ColorDim
        if Hot then TextColor = ColorBone end
        if On then TextColor = ColorSplitR end
        DrawGlitchText(self.Label, "gmm_Core_Text", 12, h / 2, TextColor, Hot and 0.6 or 0, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        if On then
            if math.floor(Now * 1.2) % 2 == 0 then
                DrawFrame(w, h, ColorRedDark)
            else
                DrawFrame(w, h, ColorFaint)
            end
        elseif Hot then
            DrawFrame(w, h, ColorDim)
        else
            DrawFrame(w, h, ColorFaint)
        end
    end

    local EchoBtn = CreateButton(Grid, "ЭХО", function(Button)
        if Phantom ~= nil and IsValid(Phantom) then
            PhantomRemove()
            Echo(2, 90)
            return
        end
        PhantomCreate()
        GMM_C.MarkCoreEffectSeen("echo")
        Echo(3, 140)
        if Button.Presses == 1 then
            Say("эхо обрело тело. оно идёт за тобой.")
        end
    end)
    EchoBtn.Think = function(self)
        if Phantom ~= nil and IsValid(Phantom) then
            self.Label = "ОТОЗВАТЬ ЭХО"
        else
            self.Label = "ЭХО"
        end
    end
    EchoBtn.Paint = function(self, w, h)
        local Now = RealTime()
        local Hot = self:IsHovered()
        local On  = Phantom ~= nil and IsValid(Phantom)
        surface.SetDrawColor(7, 10, 12, 255)
        surface.DrawRect(0, 0, w, h)
        surface.SetDrawColor(0, 230, 255, 10)
        for X = 10, w - 6, 18 do
            for Y = 7, h - 5, 14 do
                surface.DrawRect(X, Y, 1, 1)
            end
        end
        local Cx     = w / 2
        local Cy     = h / 2
        local Period = On and 1.1 or 1.9
        for i = 0, 2 do
            local T = (Now / Period + i / 3) % 1
            surface.DrawCircle(Cx, Cy, 4 + T * (w / 2 - 6), 0, 230, 255, (1 - T) * (On and 80 or 36))
        end
        for i = 3, 1, -1 do
            local Shift = math.sin(Now * 2 - i * 0.9) * (2 + i * 2)
            local Alpha = 60 - i * 14
            if On then Alpha = Alpha + 50 end
            if Hot then Alpha = Alpha + 20 end
            draw.SimpleText(self.Label, "gmm_Core_Text", w / 2 + Shift, h / 2, Color(0, 230, 255, math.max(Alpha, 8)), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        local TextColor = ColorDim
        if Hot then TextColor = ColorBone end
        if On then TextColor = ColorSplitC end
        draw.SimpleText(self.Label, "gmm_Core_Text", w / 2, h / 2, TextColor, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        if On then
            DrawFrame(w, h, ColorSplitC)
        elseif Hot then
            DrawFrame(w, h, ColorDim)
        else
            DrawFrame(w, h, ColorFaint)
        end
    end

    local Door = CreateButton(Grid, "▒▒▒▒▒", function()
        if ArgState.Unlocked < #Pages then
            Say(math.random() > 0.9 and "Чемодан. Вокзал. Нахуй!" or "BLOCKED.")
            surface.PlaySound("buttons/button10.wav")
            return
        end
        if GMM.Maps.WoowzCoreUnityLevel0 then
            Flash("ОШИБКА 404", 3)
            Say("РЕКУРСИЯ")
            surface.PlaySound("buttons/button10.wav")
            return
        end
        Flash("ВХОД В ДВЕРЬ №0", 3)
        Say("Перемещение на Уровень 0...", true)
        surface.PlaySound("ambient/machines/teleport4.wav")
        timer.Simple(2, function()
            RunConsoleCommand("changelevel", "woowzcore_unity_level_0")
        end)
    end)
    Door.OpenNow = 1
    Door.Think = function(self)
        if ArgState.Unlocked >= #Pages then
            self.Label = "ДВЕРЬ №0"
        else
            self.Label = "▒▒▒▒▒"
        end
        local Target = 1
        if ArgState.Unlocked >= #Pages then
            Target = 2
            if self:IsHovered() then Target = 20 end
            if self:IsDown() then Target = 70 end
        end
        self.OpenNow = self.OpenNow + (Target - self.OpenNow) * 0.12
    end
    Door.Paint = function(self, w, h)
        local Now      = RealTime()
        local Hot      = self:IsHovered()
        local Unlocked = ArgState.Unlocked >= #Pages
        local Mid      = w / 2
        local Open     = self.OpenNow or 1
        surface.SetDrawColor(ColorBack)
        surface.DrawRect(0, 0, w, h)
        if Unlocked then
            local Glow = 0.5 + 0.5 * math.sin(Now * 1.6)
            surface.SetDrawColor(205, 25, 38, 18 + 26 * Glow)
            surface.DrawRect(Mid - 7 - Open, 0, 14 + Open * 2, h)
            surface.SetDrawColor(205, 25, 38, 90 + 140 * Glow)
            surface.DrawRect(Mid - Open, 2, Open * 2, h - 4)
            for i = 1, 4 do
                local T  = (Now * 0.22 + i * 0.23) % 1
                local Ex = Mid + (Hash(i * 7.7) - 0.5) * (6 + Open * 2)
                local Ey = h - 4 - T * (h - 8)
                surface.SetDrawColor(255, 60, 70, (1 - T) * 150)
                surface.DrawRect(Ex, Ey, 2, 2)
            end
            surface.SetDrawColor(13, 11, 11, 255)
            surface.DrawRect(0, 0, Mid - Open, h)
            surface.DrawRect(Mid + Open, 0, w - Mid - Open, h)
            surface.SetDrawColor(ColorFaint)
            surface.DrawRect(Mid - Open - 1, 2, 1, h - 4)
            surface.DrawRect(Mid + Open, 2, 1, h - 4)
        else
            surface.SetDrawColor(15, 13, 12, 255)
            surface.DrawRect(0, 0, w, h)
            surface.SetDrawColor(ColorFaint)
            surface.DrawRect(Mid - 1, 2, 2, h - 4)
            for i = 1, 3 do
                local Y = i * h / 4
                surface.SetDrawColor(28, 24, 22, 255)
                surface.DrawRect(6, Y - 2, w - 12, 4)
                surface.SetDrawColor(ColorFaint)
                surface.DrawRect(6, Y - 2, 2, 4)
                surface.DrawRect(w - 8, Y - 2, 2, 4)
            end
        end
        local Power = 0
        if Hot then Power = 1.5 end
        if Unlocked and Hot then Power = 2.5 end
        DrawGlitchText(self.Label, "gmm_Core_Text", w / 2, h / 2, Unlocked and ColorBone or ColorDim, Power, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        if Unlocked then
            DrawFrame(w, h, ColorRed)
        elseif Hot then
            DrawFrame(w, h, ColorDim)
        else
            DrawFrame(w, h, ColorFaint)
        end
    end
    return Grid
end

-- ----------------------------------------------------------------------
-- Вкладка
-- ----------------------------------------------------------------------
GMM_C.CoreTab.Build = function(Panel)
    Panel:ClearControls()
    LoadArg()
    local Banner = CreateBanner()
    Panel:AddItem(Banner)
    CreateHeader(Panel, ":LINKS:")
    for i = 1, #Links do CreateLinkRow(Panel, Links[i]) end
    CreateHeader(Panel, ":RECOMMENDED MODS:")
    for i = 1, #RecommendedMods do GMM_C.CoreTab.CreateRecommendedRow(Panel, RecommendedMods[i]) end
    CreateHeader(Panel, ":DOCUMENTS:")
    local HintCard = vgui.Create("DPanel")
    HintCard:SetPaintBackground(false)
    HintCard:SetTall(44)
    HintCard.__Lines = {}
    HintCard.__Done  = false
    HintCard.PerformLayout = function(self, w, h)
        if w < 60 then return end
        local Done = ArgState.Unlocked >= #Pages
        local Text = "PËRFUNDIMI I LOJËS DO T'JU JAPË MUNDËSI TË REJA"
        if Done then
            Text = "::Port open::"
        end
        self.__Done = Done
        surface.SetFont("DermaDefaultBold")
        local MaxWidth = w - 24
        local Lines    = {}
        local Line     = ""
        for Word in string.gmatch(Text, "%S+") do
            local Candidate = Word
            if Line ~= "" then Candidate = Line .. " " .. Word end
            local CandidateW = surface.GetTextSize(Candidate)
            if CandidateW > MaxWidth and Line ~= "" then
                table.insert(Lines, Line)
                Line = Word
            else
                Line = Candidate
            end
        end
        if Line ~= "" then table.insert(Lines, Line) end
        self.__Lines = Lines
        local Needed = 16 + #self.__Lines * 16 + 2
        if self:GetTall() ~= Needed then self:SetTall(Needed) end
    end
    HintCard.Think = function(self)
        local Done = ArgState.Unlocked >= #Pages
        if Done ~= self.__Done then
            self:InvalidateLayout()
        end
    end
    HintCard.Paint = function(self, w, h)
        local CardH = h - 2
        draw.RoundedBox(4, 1, 2, w - 2, CardH, Color(40, 70, 110, 38))
        draw.RoundedBox(4, 0, 0, w, CardH, Color(163, 181, 204, 255))
        draw.RoundedBox(3, 1, 1, w - 2, CardH - 2, Color(252, 253, 255, 255))
        local TextColor = Color(30, 57, 91, 255)
        if self.__Done then TextColor = Color(6, 140, 37, 255) end
        for i = 1, #self.__Lines do
            draw.SimpleText(self.__Lines[i], "DermaDefaultBold", 12, 8 + (i - 1) * 16 + 8, TextColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
    end
    Panel:AddItem(HintCard)
    CreateArg(Panel)
    CreateHeader(Panel, ":SIGNALS:")
    for i = 1, #Canvases do Panel:AddItem(CreateCanvas(Canvases[i])) end
    CreateHeader(Panel, ":BUTTONS:")
    Panel:AddItem(CreateActions(Banner))
end

GMM_C.CoreTab.SaveExplore = SaveExplore
GMM_C.CoreTab.GetKey      = GetMapKey
GMM_C.PhantomCleanup      = PhantomRemove
GMM.CoreGlitchCleanup = function()
    Glitch.Active = false
    timer.Remove("gmm_Core_GlitchSnd")
    timer.Remove("gmm_Core_AnomalyGlitch")
    GlitchRestoreWorldMaterials()
    render.MaterialOverride(nil)
    render.ModelMaterialOverride()
    render.SetColorModulation(1, 1, 1)
    render.SetBlend(1)
end

GMM_C.CoreTab.IsCompleted = function()
    return ArgState.Unlocked >= #Pages
end

GMM_C.CoreTab.Unlock = function(Index)
    UnlockPage(Index)
end

GMM_C.CoreTab.GetStats = function()
    local Stats = {}
    for Key, Data in pairs(Explore) do
        local Source = "NONE"
        if Data.Playable ~= nil then
            Source = "SAMPLE"
            if Data.Strict then Source = "NAV" end
        end
        Stats[Key] = {Count = Data.Count, Total = Data.Total, Percent = math.floor(GetProgress(Key) * 100), Source = Source}
    end
    return Stats
end

GMM_C.CoreTab.Reset = function()
    local WasCompleted = ArgState.Unlocked >= #Pages
    CoreStore:Clear()
    if GMM_C.CoreEffects ~= nil then
        GMM_C.CoreEffects.Seen = {}
    end
    for Key in pairs(Explore) do
        Explore[Key] = nil
    end
    timer.Remove("gmm_Core_Sample")
    timer.Remove("gmm_Core_NavTimeout")
    Sample = nil
    ArgState.Unlocked = 1
    ArgState.Page     = 1
    ArgState.Stare    = 0
    ShowExplored      = false
    SampledKey        = nil
    CoreKey           = nil
    Nav.State         = "None"
    ViewCache.Key     = nil
    if WasCompleted then
        RunConsoleCommand("spawnmenu_reload")
    end
end

net.Receive("gmm_CoreReset", function()
    GMM_C.CoreTab.Reset()
    Say("Прогресс сброшен.", true)
end)

net.Receive("gmm_AnomalyTriggered", function()
    local AnomalyID = net.ReadString()
    print("[GMM-CLIENT] Anomaly triggered: " .. tostring(AnomalyID))

    if AnomalyID == "SIGTERM" or AnomalyID == "4" then
        Glitch.Active    = true
        Glitch.StartTime = CurTime()
        GlitchApplyWorldMaterials()
        timer.Create("gmm_Core_AnomalyGlitch", Glitch.Duration, 1, function()
            -- Полная очистка, включая MaterialOverride/ModelMaterialOverride:
            -- иначе error-текстура остаётся на экране/моделях.
            if GMM.CoreGlitchCleanup then
                GMM.CoreGlitchCleanup()
            else
                Glitch.Active = false
                timer.Remove("gmm_Core_GlitchSnd")
                GlitchRestoreWorldMaterials()
                render.MaterialOverride(nil)
                render.ModelMaterialOverride()
                render.SetColorModulation(1, 1, 1)
                render.SetBlend(1)
            end
        end)
    end
end)