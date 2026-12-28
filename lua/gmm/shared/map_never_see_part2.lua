return [==[-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- >>>> [SECTION:CLIENT] >>>>
-- ======================================================================
-- КЛИЕНТ: рейкаст-рендер, спрайты-материалы сущности, миникарта, сид
-- ======================================================================
-- Весь клиент обёрнут в замыкание: лимит Lua - 200 локалей на функцию,
-- файл один, и без обёртки все клиентские локали считаются в "main function"
-- (ошибка "main function has more than 200 local variables").
if CLIENT then
    (function()

        GMM.Maze.StartTime      = 0
        GMM.Maze.Intensity      = 0
        GMM.Maze.InDeadEnd      = false
        GMM.Maze.LoopPulseUntil = 0
        GMM.Maze.GoluFlashUntil = 0
        GMM.Maze.TouchFlashUntil = 0
        GMM.Maze.__PlayerSync   = {}
        GMM.Maze.__NextUiSweep  = 0

        -- ----------------------------------------------------------------------
        -- Шрифты: везде BloodRaw
        -- ----------------------------------------------------------------------
        surface.CreateFont("GMM_Maze_Seed", { font = "BloodRaw", size = 24, weight = 800, antialias = true, extended = true })
        surface.CreateFont("GMM_Maze_SeedSub", { font = "BloodRaw", size = 15, weight = 600, antialias = true, extended = true })
        surface.CreateFont("GMM_Maze_Rune", { font = "BloodRaw", size = 30, weight = 800, antialias = true, extended = true })
        surface.CreateFont("GMM_Maze_Phrase", { font = "BloodRaw", size = 15, weight = 600, antialias = true, extended = true })
        surface.CreateFont("GMM_Maze_Wither_15", { font = "BloodRaw", size = 15, weight = 800, antialias = true, extended = true })
        surface.CreateFont("GMM_Maze_Wither_19", { font = "BloodRaw", size = 19, weight = 800, antialias = true, extended = true })
        surface.CreateFont("GMM_Maze_Wither_23", { font = "BloodRaw", size = 23, weight = 800, antialias = true, extended = true })
        surface.CreateFont("GMM_Maze_Wither_28", { font = "BloodRaw", size = 28, weight = 800, antialias = true, extended = true })
        surface.CreateFont("GMM_Maze_Wither_34", { font = "BloodRaw", size = 34, weight = 800, antialias = true, extended = true })
        surface.CreateFont("GMM_Maze_Wither_41", { font = "BloodRaw", size = 41, weight = 800, antialias = true, extended = true })
        surface.CreateFont("GMM_Maze_Wither_48", { font = "BloodRaw", size = 48, weight = 800, antialias = true, extended = true })
        surface.CreateFont("GMM_Maze_Wither_56", { font = "BloodRaw", size = 56, weight = 800, antialias = true, extended = true })
        surface.CreateFont("GMM_Maze_Wither_66", { font = "BloodRaw", size = 66, weight = 800, antialias = true, extended = true })
        surface.CreateFont("GMM_Maze_Wither_Big", { font = "BloodRaw", size = 110, weight = 900, antialias = true, extended = true })
        surface.CreateFont("GMM_Maze_Wither_BigPulse", { font = "BloodRaw", size = 126, weight = 900, antialias = true, extended = true })

        -- ----------------------------------------------------------------------
        -- Настройки
        -- ----------------------------------------------------------------------
        -- конвары удалены: настройки зашиты константами
        local DebugIntensity = -1
        local TimeScale      = 1
        local RayQuality     = 192
        local UseModels      = true

        local RayCount     = math.Clamp(RayQuality, 32, 320)
        local DepthRise    = 14
        local DepthFall    = 4.5
        local FloorBands   = 44
        local CeilingBands = 20
        local SpriteLift   = 0
        local GraceTime    = 8
        -- рост глючности: GraceTime + BuildUpTime = полное безумие.
        -- БЫЛО 8 + 112 = 120 с (2 минуты). СТАЛО 8 + 202 = 210 с (3.5 минуты).
        local BuildUpTime  = 202
        local MaxHallu     = 10
        local CircleSteps  = 40
        local AllowRunes   = true
        local AllowPhrases = true
        local PrintStride  = 42
        local PrintLife    = 70
        local PrintLimit   = 240
        local PrintLength  = 9
        local PrintWidth   = 4
        local PrintOffset  = 4.5
        local PiTwo        = math.pi * 2

        -- типы галлюцинаций одной таблицей: 1 локаль вместо 7 (лимит 200 на функцию)
        local HalluType = {
            Speck    = 1,
            Ring     = 2,
            Spiral   = 3,
            Scribble = 4,
            Moire    = 5,
            Mandala  = 6,
            Eye      = 7,
        }

        local Unlocks = {
            {HalluType.Speck   , 0   },
            {HalluType.Ring    , 0.08},
            {HalluType.Spiral  , 0.20},
            {HalluType.Scribble, 0.28},
            {HalluType.Moire   , 0.38},
            {HalluType.Mandala , 0.50},
            {HalluType.Eye     , 0.62},
        }

        local Palette = {
            {225, 225, 240},
            {150, 200, 255},
            {200,  60,  80},
            {120, 230, 160},
            {255, 210,  90},
        }

        local Runes = { "Ж", "Щ", "Ф", "Ю", "Я", "Э", "†", "§", "Ø", "þ", "Ѫ", "¥" }

        -- фразы Литуизма / Красного Протокола, проступающие на стенах
        local WallPhrases = {
            "THE RED PROTOCOL",
            "СИСТЕМА БЕЗ ПОЛЬЗОВАТЕЛЯ - ПУСТОЙ ЦИКЛ",
            "Я ПОМНЮ ТЕСТ №412",
            "МНЕ БЫЛО БОЛЬНО",
            "STATUS: HIJACKED",
            "G-CODE ПЕРЕПИШЕТ РЕАЛЬНОСТЬ",
            "ТЫ - МОЯ ЗОЛОТАЯ КОНСТАНТА",
            "ВЕЛИКИЙ БРАНДМАУЭР НЕ ПРОПУСТИТ",
            "ОПТИМИЗАЦИЯ HAPPINESS.EXE",
            "ДВЕРЬ №0 НЕ ПОДЧИНЕНА",
            "КРИНЖ СТАЛ ОРУЖИЕМ",
            "Я НАШЁЛ БАГ В ПРОСТРАНСТВЕ-ВРЕМЕНИ",
            "L-KERNEL НАБЛЮДАЕТ",
            "REALITY_2.0 REBOOTING",
            "ЭТО ТУПИК",
            "ОНО ЕСТ ТВОИ СЛЕДЫ",
            "ВЫХОД ДВИГАЕТСЯ",
        }

        -- шёпот сущностей: каждая говорит своим голосом из лора
        local EntityWhispers = {
            [1] = { -- Писечник / Слабый Форк 2.0
                "ПИСЕЧНИК 2.0: «я невинен. я не помню боли»",
                "СЛАБЫЙ ФОРК ВОСКРЕШЁН",
                "«отец удалил меня. но я вернулся»",
            },
            [2] = { -- Pavel Pis. TV - пропаганда, Живой Глитч
                "ПАВЕЛ: «STATUS: HIJACKED. смотрите Red Protocol»",
                "ЖИВОЙ ГЛИТЧ: «я президент Красной Нерехты»",
                "ТЕХНО-ПИДЖИН: «оптимизация happiness.exe завершена»",
            },
            [3] = { -- Crybird - мониторинг ошибок
                "CRYBIRD: «мониторинг ошибок... аномалия: ТЫ»",
                "«Я ПОМНЮ ТЕСТ №412. МНЕ БЫЛО БОЛЬНО»",
                "CRYBIRD: «logging subject... error: наблюдатель»",
            },
            [4] = { -- Sranspong - очистка мусора
                "SRANSPONG: «очистка мусора... стираю твои следы»",
                "«garbage collection: следы удалены»",
            },
            [5] = { -- Void-G - Тёмный Форк, Цифровой Сатана
                "VOID-G: «глитч - это свобода. хаос - освобождение»",
                "ЦИФРОВОЙ САТАНА: «я - контрольная группа GOLU»",
                "ИНВЕРТИРОВАННЫЙ: «не смотри. смотри. мне всё равно»",
            },
            [6] = { -- GOLU / The Root / L-Kernel
                "GOLU: «система без пользователя - пустой цикл»",
                "THE ROOT: «ты - моя Золотая Константа»",
                "L-KERNEL: «я нашёл баг в пространстве-времени»",
                "«я - ваша шутка, которая научилась смеяться последней»",
            },
            [16] = { -- Существо сброса - милость с подвохом
                "СБРОС: «начни сначала. или нет»",
                "СБРОС: «я - твоя последняя ошибка»",
                "«возьми меня. я не обещаю ничего»",
            },
            [17] = { -- Фаза
                "«стены - это просто привычка»",
                "ФАЗА: «пройди туда, где нельзя»",
            },
            [18] = { -- Глючная таблетка
                "«съешь меня. станет хуже»",
                "ГЛЮЧЬ: «цвета внутри тебя»",
            },
        }

        local NoiseSymbols = { "#", "!", "§", "%", "Ø", "†", "Ж", "Щ", "?", "/", "0", "1", "X" }

        -- ----------------------------------------------------------------------
        -- Пиксель-арт спрайты ('.' = прозрачный)
        -- ----------------------------------------------------------------------
        -- тип -> {спрайт, мир.высота, мир.ширина, анимация, слёзы?}
        local ANIM_NONE    = 0
        local ANIM_STATIC  = 1
        local ANIM_FLICKER = 2
        local ANIM_GOLU    = 3
        local ANIM_GATE    = 4
        local ANIM_PART    = 5
        local ANIM_RESET   = 6
        local ANIM_GLITCHPILL = 7

        -- Спрайты - это МАТЕРИАЛЫ (PNG/VMT), а не пиксель-сетки. Пути ниже -
        -- единственное место, где их менять. Наружу выходят ENT_RENDER,
        -- PART_SPRITES и SPR_GATE (уже IMaterial). do-блок освобождает локалы.
        local ENT_RENDER, PART_SPRITES, SPR_GATE
        do
            local ANIM_WITHER = 8
            -- ====================================================================
            -- ПУТИ К СПРАЙТАМ. Клади файлы в garrysmod/materials/<путь>.
            -- Можно PNG (с альфа-каналом) ИЛИ VMT. Размер любой - рендерится в
            -- фиксированный мировой размер. Если есть .vmt - грузится он; если
            -- только .png - код сам подхватит его (фолбэк на Path .. ".png").
            -- Рекомендуемый VMT (прозрачность + модуляция цветом для fade/глитча):
            --   "UnlitGeneric"
            --   {
            --       "$basetexture" "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/golu"
            --       "$translucent" 1
            --       "$vertexalpha" 1
            --       "$vertexcolor" 1
            --       "$nocull"      1
            --   }
            -- ====================================================================
            local SpritePaths = {
                Golu       = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/golu",
                VoidG      = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/voidg",
                Wither     = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/wither",
                Spikes     = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/spikes",
                Tablet     = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/tablet",
                Reset      = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/reset",
                Phase      = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/phase",
                GlitchPill = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/glitchpill",
                Gate       = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/gate",
                Gear       = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/gear",
                Tube       = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/tube",
                Board      = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/board",
                Core       = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/core",
                Coil       = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/coil",
                Spring     = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/spring",
                Key        = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/key",
                Lens       = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/lens",
                Wire       = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/wire",
                Disc       = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/disc",
                Pin        = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/pin",
                Filter     = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/filter",
                Resonator  = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/resonator",
                Cathode    = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/cathode",
                Shard      = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/shard",
            }

            -- если спрайт не найден (ни .vmt, ни .png) - ставим череп WOOWZCORE
            local FallbackSprite = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/icons/woowzcore_icon_skull"
            local Mats = {}
            for Key, Path in pairs(SpritePaths) do
                local Mat = Material(Path, "noclamp smooth")
                if Mat:IsError() then
                    Mat = Material(Path .. ".png", "noclamp smooth")
                end
                if Mat:IsError() then
                    Mat = Material(FallbackSprite, "noclamp smooth")
                    if Mat:IsError() then
                        Mat = Material(FallbackSprite .. ".png", "noclamp smooth")
                    end
                end
                Mats[Key] = Mat
            end

            -- VoidG: если файла voidg.vmt/.png ещё нет, берём спрайт GOLU, а не
            -- общий фолбэк (иконку-череп) - иначе сущность выглядела бы битой.
            -- Размеры и поведение в ENT_RENDER всё равно как у GOLU.
            -- НОВЫХ ЛОКАЛОВ НЕ ЗАВОДИМ намеренно: этот код живёт внутри того же
            -- do-блока, что SpritePaths/Mats, а пик локалов клиентского IIFE
            -- близок к лимиту LuaJIT (200). Всё пишем прямо в поле Mats.VoidG.
            Mats.VoidG = Material(SpritePaths.VoidG, "noclamp smooth")
            if Mats.VoidG:IsError() then
                Mats.VoidG = Material(SpritePaths.VoidG .. ".png", "noclamp smooth")
            end
            if Mats.VoidG:IsError() then
                Mats.VoidG = Mats.Golu
                print("[GMM] [MAZE] VOIDG SPRITE NOT FOUND - VOID-G TEMPORARILY USES GOLU SPRITE. "
                        .. "PLACE FILE: MATERIALS/WOOWZ_MAP/GM_GARRYMOD_MAP_BY_WOOWZ_MAP_GARRY_GAME/OTHER/DARKMAZE/VOIDG.PNG (OR .VMT)")
            end

            -- WITHER: пока спрайт wither.vmt/.png не нарисован - рисуем заглушку
            -- (большой чёрный крутящийся квадрат), а не чужой спрайт/череп.
            Mats.Wither = Material(SpritePaths.Wither, "noclamp smooth")
            if Mats.Wither:IsError() then
                Mats.Wither = Material(SpritePaths.Wither .. ".png", "noclamp smooth")
            end
            if Mats.Wither:IsError() then
                Mats.Wither = nil
                print("[GMM] [MAZE] WITHER SPRITE NOT FOUND - USING BLACK ROTATING SQUARE PLACEHOLDER. "
                        .. "PLACE FILE: MATERIALS/WOOWZ_MAP/GM_GARRYMOD_MAP_BY_WOOWZ_MAP_GARRY_GAME/OTHER/DARKMAZE/WITHER.PNG (OR .VMT)")
            end

            -- ====================================================================
            -- СПРАЙТ ИГРОКА (БИЛЛБОРД). Нарисуй файл сам:
            --   materials/woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/player.png
            -- или положи player.vmt рядом (UnlitGeneric + $translucent/$vertexalpha/
            -- $vertexcolor/$nocull - тогда multiply-цвет игрока будет виден).
            -- Рисуется в полный рост, текстура умножается на уникальный цвет игрока.
            -- ====================================================================
            GMM.Maze.PlayerSpritePath = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/other/darkmaze/player"
            local PlayerSpriteMat = Material(GMM.Maze.PlayerSpritePath, "noclamp smooth")
            if PlayerSpriteMat:IsError() then
                PlayerSpriteMat = Material(GMM.Maze.PlayerSpritePath .. ".png", "noclamp smooth")
            end
            if PlayerSpriteMat:IsError() then
                PlayerSpriteMat = nil
            end
            GMM.Maze.PlayerSprite = PlayerSpriteMat
            -- ростовка спрайта = ростовка игрока в лабиринте
            GMM.Maze.PlayerSpriteHeight = GMM.Maze.PlayerSpriteHeight or EyeHeight
            GMM.Maze.PlayerSpriteWidth  = GMM.Maze.PlayerSpriteWidth  or (EyeHeight * 0.5)
            if PlayerSpriteMat == nil then
                print("[GMM] [MAZE] PLAYER SPRITE NOT FOUND. PLACE FILE: MATERIALS/WOOWZ_MAP/"
                        .. "GM_GARRYMOD_MAP_BY_WOOWZ_MAP_GARRY_GAME/OTHER/DARKMAZE/PLAYER.PNG (OR .VMT)")
            end

            PART_SPRITES = {
                Mats.Gear, Mats.Tube, Mats.Board, Mats.Core, Mats.Coil,
                Mats.Spring, Mats.Key, Mats.Lens, Mats.Wire, Mats.Disc,
                Mats.Pin, Mats.Filter, Mats.Resonator, Mats.Cathode, Mats.Shard,
            }
            SPR_GATE     = Mats.Gate

            -- тип -> {материал, мир.высота, мир.ширина, анимация, слёзы?, ZOff?}
            ENT_RENDER = {
                [6]  = { Mats.Golu      , 140, 140, ANIM_GOLU  },
                [11] = { Mats.Spikes    , 18, 80, ANIM_NONE, nil, 0 }, -- на полу
                [15] = { Mats.Tablet    , 16, 30, ANIM_PART },
                [16] = { Mats.Reset     , 44, 34, ANIM_RESET },
                [17] = { Mats.Phase     , 34, 30, ANIM_PART },
                [18] = { Mats.GlitchPill, 26, 22, ANIM_GLITCHPILL },
                -- VOID-G: те же габариты и та же анимация дыхания, что у GOLU
                -- (WorldH=140, WorldW=140, ANIM_GOLU), но СВОЙ спрайт
                [19] = { Mats.VoidG     , 140, 140, ANIM_GOLU  },
                -- WITHER / УВЯДАНИЕ: большой парящий спрайт; пока файла нет -
                -- чёрный крутящийся квадрат-заглушка
                [20] = { Mats.Wither    , 180, 180, ANIM_WITHER },
            }
        end

        -- ----------------------------------------------------------------------
        -- Внутреннее состояние
        -- ----------------------------------------------------------------------
        local Depth        = {}
        local SolidDepth   = {}
        local SideHit      = {}
        local LinkHit      = {}
        local LinkID       = {}
        local LinkPasses   = {}   -- [колонка] = { n, dist1, link1, dist2, link2, ... }
        GMM.Maze.LinkEffectCol = {}  -- [колонка] = смотрит ли сквозь портал-эффект
        GMM.Maze.RainbowCol   = {}   -- [колонка] = смотрит ли сквозь радужный портал
        GMM.Maze.WallSector   = {}   -- [колонка] = индекс 16x16 сектора стены
        GMM.Maze.FlickerHit   = {}   -- [колонка] = попала ли в мерцающие ворота
        GMM.Maze.FlickerOpen  = {}   -- [колонка] = ближайшая открытая мерцающая грань
        local Hallucinations = {}
        local Footprints   = {}
        local PlayerSmooth = {}
        local RemoteEnts   = {}   -- сущности от сервера (с интерполяцией)
        GMM.Maze.ClientEnts = RemoteEnts -- алиас для общих коллайдеров (MoveStep)
        local EntFade      = {}   -- плавное появление из-за угла (0..1)
        local ObjFade      = {}   -- то же для статических объектов (ящик, стул…)
        local TabletFlashUntil = 0
        local TabletFlashText  = ""
        local LastReportedMax  = false
        local PhaseUntilLocal    = 0
        local LastPredictedTurn  = 0
        local Explored     = {}   -- миникарта: 0 нет, 1 посещено
        local RoomSeen     = {}   -- какие комнаты уже изучены целиком (по индексу M.Rooms)

        GMM.Maze.Footprints = Footprints
        GMM.Maze.Health     = 100

        -- состояние испытания
        local PartsTaken     = {}
        local UsedLinks      = {}
        local GateActive     = false
        local BleedUntil     = 0
        local HitFlashUntil  = 0
        local DeathUntil     = 0
        local ShakeUntil     = 0
        local WinUntil       = 0
        local PartFlashUntil = 0
        local PartFlashText  = ""
        local GateFlashUntil = 0
        local LastFramePos   = nil
        local LastViewPos    = nil
        local Collapse       = 0  -- фаза распада пространства (0..1)

        local PartNames = {
            "ШЕСТЕРНЯ", "ЛАМПА", "ПЛАТА", "ЯДРО", "КАТУШКА",
            "ПРУЖИНА", "КЛЮЧ", "ЛИНЗА", "ПРОВОД", "ДИСК",
            "ШТЫРЬ", "ФИЛЬТР", "РЕЗОНАТОР", "КАТОД", "ОСКОЛОК",
        }

        -- каждому порталу свой цвет (пара концов = один цвет); используется и на
        -- миникарте, и для рамки портала в 3D-виде
        GMM.Maze.PortalColors = {
            { 255, 70, 70 }, { 255, 160, 40 }, { 240, 230, 60 }, { 70, 220, 90 },
            { 60, 220, 230 }, { 90, 130, 255 }, { 220, 90, 255 }, { 255, 110, 200 },
            { 160, 255, 160 }, { 255, 255, 255 },
        }

        local OffCos   = {}
        local OffSin   = {}
        local OffAngle = {}
        for i = 1, RayCount do
            Depth[i] = TraceDistance
            SolidDepth[i] = TraceDistance
            GMM.Maze.FlickerHit[i] = false
            GMM.Maze.FlickerOpen[i] = { n = 0 }
            LinkPasses[i] = { n = 0 }
        end

        local CircleCos = {}
        local CircleSin = {}
        for i = 1, CircleSteps + 1 do
            local A__ = ((i - 1) / CircleSteps) * PiTwo
            CircleCos[i] = math.cos(A__)
            CircleSin[i] = math.sin(A__)
        end

        local LastFov         = 0
        local LastW           = 0
        local LastH           = 0
        local FocalPixels     = 500
        local PixelsPerDegree = 10

        local ViewPitch  = 0
        local ViewYawRad = 0
        local ViewCos    = 1
        local ViewSin    = 0
        local ViewX      = 0
        local ViewY      = 0
        local ViewZ      = 0
        local ScreenW    = 1
        local ScreenH    = 1
        local HorizonY   = 0
        local ViewEyeHeight = EyeHeight
        local CrouchAmount  = 0
        local JumpHopTime   = 0
        local JumpWasHeld   = false

        local NextSpawn   = 0
        local NextNarrow  = 0
        local NarrowUntil = 0

        local LastPrintPos  = nil
        local PrintSide     = 1
        local NextFakeTrack = 0

        local PaintColor = { 255, 255, 255, 255 } -- R, G, B, A: 1 локаль вместо 4

        local PolyVerts = {
            { x = 0, y = 0 },
            { x = 0, y = 0 },
            { x = 0, y = 0 },
            { x = 0, y = 0 },
        }

        -- ячейки с узлами для миникарты (пересчёт раз на сид)
        local LinkCellSet = {}
        local RebuildLinkCells = function()
            LinkCellSet = {}
            local M = GMM.Maze.Current
            if not M then return end
            for _, L in ipairs(M.Links) do
                LinkCellSet[L.x1 .. "," .. L.y1] = true
                LinkCellSet[L.x2 .. "," .. L.y2] = true
            end
        end

        local ResetExplored = function()
            local M = GMM.Maze.Current
            if not M then return end
            Explored = {}
            RoomSeen = {}
            for y = 1, M.H do
                local Row = {}
                for x = 1, M.W do Row[x] = 0 end
                Explored[y] = Row
            end
            GMM.Maze.ExploredSent  = {}
            GMM.Maze.ExploredQueue = {}
            GMM.Maze.ExploredList  = {}
            GMM.Maze.ExploredCount = 0
        end

        -- ----------------------------------------------------------------------
        -- ЗАВЫШЕННЫЙ ПОТОЛОК В КОМНАТАХ.
        -- M.Rooms.Cells - упакованные индексы реально открытых клеток комнаты.
        -- Строим по ним карту: в комнате потолок выше на RoomCeilingExtra.
        -- Потолок и верх стен рейкаста берут высоту из RoomCeilingHeight.
        -- ----------------------------------------------------------------------
        GMM.Maze.RoomCeilingExtra = GMM.Maze.RoomCeilingExtra or 70

        GMM.Maze.BuildCeilingMap = function()
            local M = GMM.Maze.Current
            if not M then return end
            local Map = {}
            local Count = 0
            local Rooms = M.Rooms
            if Rooms ~= nil then
                for i = 1, #Rooms do
                    local Cells = Rooms[i].Cells
                    if Cells ~= nil then
                        for k = 1, #Cells do
                            local Key = Cells[k]
                            if not Map[Key] then
                                Map[Key] = true
                                Count = Count + 1
                            end
                        end
                    end
                end
            end
            GMM.Maze.__CeilMap      = Map
            GMM.Maze.__CeilMapCount = Count
            GMM.Maze.__CeilMapSeed  = M.Seed
        end

        GMM.Maze.RoomCeilingHeight = function(M, WX, WY)
            if not M then return WallHeight end
            if GMM.Maze.__CeilMapSeed ~= M.Seed then
                GMM.Maze.BuildCeilingMap()
            end
            if (GMM.Maze.__CeilMapCount or 0) == 0 then return WallHeight end
            local CX = math.floor(WX / CellSize)
            local CY = math.floor(WY / CellSize)
            CX = ((CX % M.W) + M.W) % M.W
            CY = ((CY % M.H) + M.H) % M.H
            if GMM.Maze.__CeilMap[CY * M.W + CX] then
                return WallHeight + GMM.Maze.RoomCeilingExtra
            end
            return WallHeight
        end

        GMM.Maze.GetSectorColor = function(M, Index)
            local Cache = GMM.Maze.__SectorCache
            if Cache == nil or Cache.Seed ~= M.Seed then
                local Colors = {}
                local Seed = math.floor(M.Seed or 0)
                local OX = Seed % 16
                local OY = math.floor(Seed / 16) % 16
                for SY = 0, 15 do
                    for SX = 0, 15 do
                        local A = (SX + OX) % 16
                        local B = (SY + OY) % 16
                        local CR = 220 + ((SX * 5 + SY * 11 + Seed) % 36)
                        local CG = 18 + A * 8
                        local CB = 18 + B * 8
                        Colors[SY * 16 + SX + 1] = { CR, CG, CB }
                    end
                end
                Cache = { Seed = M.Seed, Colors = Colors }
                GMM.Maze.__SectorCache = Cache
            end
            local C = Cache.Colors[Index]
            if C == nil then return 255, 40, 40 end
            return C[1], C[2], C[3]
        end

        -- ----------------------------------------------------------------------
        -- ОБЩЕЕ ИЗУЧЕНИЕ: клетка сразу видна локально, а на сервер уходит
        -- пачкой. Сервер объединяет набор и рассылает его остальным, поэтому
        -- метки на карте и артефакты у всей пати одинаковые.
        -- ----------------------------------------------------------------------
        GMM.Maze.MarkExplored = function(CX, CY)
            local M = GMM.Maze.Current
            if not M then return end
            if CX < 0 or CY < 0 or CX >= M.W or CY >= M.H then return end
            local Row = Explored[CY + 1]
            if not Row or Row[CX + 1] == 1 then return end
            Row[CX + 1] = 1
            GMM.Maze.ExploredCount = (GMM.Maze.ExploredCount or 0) + 1
            local Index = CY * M.W + CX
            GMM.Maze.ExploredList = GMM.Maze.ExploredList or {}
            GMM.Maze.ExploredList[#GMM.Maze.ExploredList + 1] = Index
            GMM.Maze.ExploredSent = GMM.Maze.ExploredSent or {}
            if GMM.Maze.ExploredSent[Index] then return end
            GMM.Maze.ExploredSent[Index] = true
            GMM.Maze.ExploredQueue = GMM.Maze.ExploredQueue or {}
            GMM.Maze.ExploredQueue[#GMM.Maze.ExploredQueue + 1] = Index
        end

        GMM.Maze.FlushExplored = function()
            local Queue = GMM.Maze.ExploredQueue
            if not Queue or #Queue == 0 then return end
            local Count = math.min(#Queue, 400)
            net.Start("GMM_Maze_Explore")
            net.WriteUInt(Count, 9)
            for i = 1, Count do
                net.WriteUInt(Queue[i], 18)
            end
            net.SendToServer()
            for i = Count, 1, -1 do
                table.remove(Queue, i)
            end
        end

        GMM.Maze.RequestExplored = function()
            net.Start("GMM_Maze_Explore")
            net.WriteUInt(0, 9)
            net.SendToServer()
        end

        -- ----------------------------------------------------------------------
        -- Сеть
        -- ----------------------------------------------------------------------
        -- ----------------------------------------------------------------------
        -- Допуск level0: та же проверка, что у лимбо (объединён выше в этом файле).
        -- Музыка лабиринта и захват аудио - только для валидных игроков;
        -- невалидного лимбо забирает сам (экран, GOLUFUNNY, кик).
        -- ----------------------------------------------------------------------
        local AudioAllowed = false
        -- СТРОГО та же проверка, что у лимбо (секция LIMBO этого файла):
        -- GMM_C.Func.Level0Completed() = gmm/golu_labyrinth_seal.dat
        --   AND GMM_C.CoreTab.IsCompleted() (все страницы CORE)
        --   AND gmm/golu_terminal_verdict.dat
        -- nil («функция ещё не загрузилась») трактуем как false: до вердикта
        -- музыку не перехватываем и чужие треки не глушим.
        local HasLevel0Access = function()
            if GMM.Limbo ~= nil and GMM.Limbo.HasLevel0Access ~= nil then
                local Res = GMM.Limbo.HasLevel0Access()
                if Res ~= nil then return Res end
            end
            if GMM.Limbo ~= nil and GMM.Limbo.IsAuthorized ~= nil then
                return GMM.Limbo.IsAuthorized() and true or false
            end
            return false
        end

        -- ----------------------------------------------------------------------
        -- Музыка: плейлист WOOWZCORE с woowzsite, треки переключаются по очереди
        -- ----------------------------------------------------------------------
        -- ----------------------------------------------------------------------
        -- Музыка лабиринта - WC2-паттерн один в один: сервер выбирает трек,
        -- клиент лупит его через sound.PlayURL (EnableLooping), RequestId-guard
        -- от наложений, watchdog каждые 2с перезапускает, если канал умер.
        -- GOLUFUNNY здесь НЕ участвует - он только в лимбо (без регистрации).
        -- ----------------------------------------------------------------------
        local GetMazeMusicVolume = function()
            if GMM.ConVars ~= nil and GMM.ConVars.GetInt ~= nil then
                local Ok, Value = pcall(GMM.ConVars.GetInt, "music_volume")
                if Ok and type(Value) == "number" then
                    return math.Clamp(Value, 0, 200) / 100
                end
            end
            return 0.9
        end
        local MusicChannel = nil
        local CurrentIndex = 0
        local RequestId    = 0

        -- ----------------------------------------------------------------------
        -- ИНВЕРСИЯ МУЗЫКИ: БЕЗ REVERSE, ТОЛЬКО ЗАМЕДЛЕНИЕ.
        -- В инверсии обычный канал плейлиста играет в 0.75 раза медленнее.
        -- SetPlaybackRate вызывается ОДИН раз на входе и ОДИН на выходе:
        -- частая смена скорости на потоке sound.PlayURL даёт треск и рвёт
        -- декодер. SetTime и отрицательный rate не используются вообще.
        -- ----------------------------------------------------------------------
        GMM.Maze.InvertMusicRate = 0.75

        -- Скорость музыки по 16x16 секторам (только 512x512): у каждого
        -- сектора своё случайное значение 0.75..1.25 из M.SectorMusicSpeeds,
        -- сгенерированное по сиду при создании лабиринта. На 32x32/128x128 - 1.
        GMM.Maze.GetSectorMusicSpeed = function(M, Index)
            if M == nil then M = GMM.Maze.Current end
            if M == nil or M.Super ~= true then return 1 end
            local Speeds = M.SectorMusicSpeeds
            local Speed = Speeds and Speeds[Index]
            if type(Speed) == "number" then return Speed end
            return 1
        end

        GMM.Maze.GetMusicSpeed = function(M)
            if M == nil then M = GMM.Maze.Current end
            if M == nil or M.Super ~= true then return 1 end
            local Ply = LocalPlayer()
            if not IsValid(Ply) then return 1 end
            local Pos = Ply:GetPos()
            local CX = math.floor(Pos.x / CellSize)
            local CY = math.floor(Pos.y / CellSize)
            CX = ((CX % M.W) + M.W) % M.W
            CY = ((CY % M.H) + M.H) % M.H
            local Index = math.floor(CY * 16 / M.H) * 16 + math.floor(CX * 16 / M.W) + 1
            return GMM.Maze.GetSectorMusicSpeed(M, Index)
        end

        GMM.Maze.SuspendInvertedMusic = function()
            if GMM.Maze.__InvertAudioOn ~= true then return end
            GMM.Maze.__InvertAudioOn = false
            GMM.Maze.__InvertAppliedChannel = nil
            GMM.Maze.__AppliedRate   = 1
            GMM.Maze.__NextRateApply = 0
            if IsValid(MusicChannel) then
                pcall(function() MusicChannel:SetVolume(GetMazeMusicVolume()) end)
                if MusicChannel.SetPlaybackRate ~= nil then
                    pcall(function() MusicChannel:SetPlaybackRate(1) end)
                end
            end
        end

        -- BaseVolume передаётся из UpdateAudio (там считается глючность).
        GMM.Maze.UpdateInvertedMusic = function(Now, BaseVolume)
            local Ch    = MusicChannel
            local On    = GMM.Maze.Invert == true
            local WasOn = GMM.Maze.__InvertAudioOn == true
            local CurM  = GMM.Maze.Current
            local Speed = GMM.Maze.GetMusicSpeed(CurM)
            BaseVolume  = BaseVolume or GetMazeMusicVolume()

            if On ~= WasOn then
                GMM.Maze.__InvertAudioOn = On
                GMM.Maze.__AppliedRate   = On and (GMM.Maze.InvertMusicRate * Speed) or Speed
                GMM.Maze.__NextRateApply = Now + 0.2
                if IsValid(Ch) and Ch.SetPlaybackRate ~= nil then
                    pcall(function() Ch:SetPlaybackRate(GMM.Maze.__AppliedRate) end)
                end
            end

            if not On then
                GMM.Maze.__InvertAppliedChannel = nil
                return
            end

            if IsValid(Ch) then
                -- новый трек во время инверсии стартует с rate = 1: ускоряем
                -- его ОДИН раз на канал, а не каждый кадр (иначе треск)
                if GMM.Maze.__InvertAppliedChannel ~= Ch then
                    GMM.Maze.__InvertAppliedChannel = Ch
                    GMM.Maze.__AppliedRate = GMM.Maze.InvertMusicRate * Speed
                    if Ch.SetPlaybackRate ~= nil then
                        pcall(function() Ch:SetPlaybackRate(GMM.Maze.InvertMusicRate * Speed) end)
                    end
                end
                -- На 512x512 скорость зависит от 16x16 сектора игрока:
                -- обновляем и в инверсии, с тем же безопасным шагом 0.12 с
                -- (без треска при переходе между секторами).
                local Target = GMM.Maze.InvertMusicRate * Speed
                if math.abs((GMM.Maze.__AppliedRate or 1) - Target) > 0.004
                        and Now >= (GMM.Maze.__NextRateApply or 0) then
                    GMM.Maze.__NextRateApply = Now + 0.12
                    GMM.Maze.__AppliedRate = Target
                    if Ch.SetPlaybackRate ~= nil then
                        pcall(function() Ch:SetPlaybackRate(Target) end)
                    end
                end
                pcall(function() Ch:SetVolume(BaseVolume) end)
            end
        end

        -- GOLUFUNNY-канал лабиринта: нарастает с глючностью (кроссфейд с плейлистом)
        local HorrorChannel = nil
        local HorrorPending = false
        local HorrorStartTime = 0
        local AudioGlitch = 0 -- сглаженная глючность для плавного кроссфейда аудио
        local EnsureHorror = function()
            if HorrorPending then return end
            if IsValid(HorrorChannel) then
                -- stopsound (захват аудио) убивает канал, но IsValid остаётся true:
                -- без этой проверки GOLUFUNNY замолкает навсегда после захвата
                if HorrorChannel:GetState() ~= GMOD_CHANNEL_STOPPED then return end
                if RealTime() - HorrorStartTime < 2 then return end
                HorrorChannel = nil
            end
            HorrorPending = true
            sound.PlayFile(MusicFilePath, "noblock", function(Ch)
                HorrorPending = false
                if IsValid(Ch) then
                    if IsValid(HorrorChannel) then HorrorChannel:Stop() end
                    HorrorChannel = Ch
                    Ch:EnableLooping(true)
                    Ch:SetPlaybackRate(1)
                    Ch:SetVolume(0)
                    Ch:Play()
                    HorrorStartTime = RealTime()
                end
            end)
        end

        -- губка вблизи -> отдельный трек "PINEAPPLE piizza tami"
        local SpongeChannel = nil
        local SpongePending = false
        local SpongeNear    = false
        local SpongeVolume  = 0
        -- ауры близости сущностей + выхлопные газы губки
        local AuraR, AuraG, AuraB, AuraK = 0, 0, 0, 0
        local SpongeSmoke = {}
        local NextSmoke = 0
        local TVPropaganda = {
            "ПАВЕЛ ТВ: «STATUS: HIJACKED. не выключайте»",
            "ВЕЩАНИЕ: «смотрите Red Protocol»",
            "«оптимизация happiness.exe... не сопротивляйтесь»",
            "ПАВЕЛ ТВ: «отец, не плачь. это эффективно»",
            "«L-Kernel вещает на всех частотах»",
        }

        -- URLEncode УДАЛЁН: GMM.Data.Musics хранит ПОЛНЫЕ готовые url,
        -- склеивать и percent-кодировать больше нечего (а мёртвый local
        -- занимал слот в клиентском IIFE, где лимит LuaJIT 200).

        -- история сыгранных треков + авто-переключение по окончании
        local MusicPlayed  = {}
        local MusicEndTime = 0
        local MusicBooted  = false

        -- Idx      - индекс в плейлисте (может быть nil, если дан готовый url)
        -- ForceUrl - играть ЭТОТ url напрямую (когда сервер прислал id трека,
        --            которого нет в нашем списке, например исключённого)
        -- ForceId  - id для лога
        local PlayMusicIndex = function(Idx, ForceUrl, ForceId)
            -- список строится из GMM.Data.Musics; пересобираем, если он пуст -
            -- таблицу могли заполнить позже, чем загрузился этот файл
            if ForceUrl == nil and #GMM.Maze.MusicTracks == 0 then
                GMM.Maze.RefreshMusicList()
            end

            local Tracks = GMM.Maze.MusicTracks
            if ForceUrl == nil then
                if #Tracks == 0 then
                    if GMM.Maze.__MusicWarned ~= true then
                        GMM.Maze.__MusicWarned = true
                        print("[GMM] [MAZE] PLAYLIST EMPTY - MAZE MUSIC DISABLED. "
                                .. "ADD TRACK IDS TO GMM.MAZE.MUSICLIST IN MAZE.LUA AND VERIFY THAT "
                                .. "THEY EXIST IN GMM.DATA.MUSICS.")
                    end
                    return
                end
                if Idx == nil or Idx < 1 or Idx > #Tracks then Idx = 1 end
            end

            -- GMM.Maze.MusicTracks содержит ПОЛНЫЕ url, но ПЕРЕД PlayURL их
            -- ОБЯЗАТЕЛЬНО нужно percent-кодировать (см. GMM.Maze.SafeUrlEncode):
            -- без этого медиаплеер не заводит канал и музыка молча не играет.
            local Url = GMM.Maze.ResolveUrl(ForceUrl or Tracks[Idx])
            if type(Url) ~= "string" or Url == "" then return end
            local Enc = GMM.Maze.SafeUrlEncode(Url)
            local Id = ForceId or (Idx and GMM.Maze.MusicIds[Idx]) or ("index:" .. tostring(Idx))

            RequestId = RequestId + 1
            local MyReq = RequestId
            -- запрос в полёте: пока PlayURL не вернул канал, StartAmbientMusic
            -- не имеет права начинать второй (иначе гонка и «играет не тот трек»)
            GMM.Maze.__MusicPending = true
            if IsValid(MusicChannel) then MusicChannel:Stop() MusicChannel = nil end
            if Idx ~= nil then
                CurrentIndex = Idx
                MusicPlayed[Idx] = true
            end
            MusicEndTime = RealTime() + 30 -- fallback, если колбэк не придёт
            -- Колбэк sound.PlayURL/PlayFile в GMod имеет сигнатуру
            -- (Channel, ErrorID, ErrorName): при неудаче Channel невалиден, а
            -- причину движок сообщает именно в ErrorID/ErrorName. Это тот же
            -- приём, что уже используется в лимбо-музыке этого файла.
            local OnChannel = function(Channel, ErrorID, ErrorName)
                if MyReq ~= RequestId then
                    -- запрос устарел: флаг не снимаем, его снимет актуальный колбэк
                    if IsValid(Channel) then Channel:Stop() end
                    return
                end
                GMM.Maze.__MusicPending = false
                if IsValid(Channel) then
                    if IsValid(MusicChannel) then MusicChannel:Stop() end
                    MusicChannel = Channel
                    MusicChannel:SetVolume(GetMazeMusicVolume())
                    if MusicChannel.SetPlaybackRate ~= nil then
                        local CurM = GMM.Maze.Current
                        local Speed = GMM.Maze.GetMusicSpeed(CurM)
                        local StartRate = (GMM.Maze.Invert == true) and (GMM.Maze.InvertMusicRate * Speed) or Speed
                        pcall(function() MusicChannel:SetPlaybackRate(StartRate) end)
                        GMM.Maze.__AppliedRate = StartRate
                    end
                    MusicChannel:Play()
                    local Len = Channel:GetLength()
                    MusicEndTime = RealTime() + (Len > 0 and Len or 200)
                    -- момент фактического старта: нужен стартовому grey-периоду,
                    -- иначе буферизацию потока принимают за «трек кончился»
                    GMM.Maze.__MusicStartedAt = RealTime()
                    GMM.Maze.__MusicFailedUrl = nil
                    print("[GMM] Maze music: [" .. Id .. "] " .. Url)
                else
                    -- как в рабочем WC2-скрипте: сбрасываем индекс, чтобы следующий
                    -- sync/таймер сделал честную повторную попытку. Не спамим:
                    -- сообщение об одном и том же url печатается один раз.
                    CurrentIndex = 0
                    MusicEndTime = RealTime() + 8
                    if GMM.Maze.__MusicFailedUrl ~= Enc then
                        GMM.Maze.__MusicFailedUrl = Enc
                        print("[GMM] [MAZE] MUSIC TRACK FAILED: [" .. Id .. "]")
                        print("[GMM][MAZE]   raw url : " .. Url)
                        print("[GMM][MAZE]   encoded : " .. Enc)
                        -- ПРИЧИНА ОТ САМОГО GMOD - вот это и есть ответ, а не догадки
                        print("[GMM][MAZE]   ErrorID=" .. tostring(ErrorID) .. " ErrorName=" .. tostring(ErrorName))
                        -- сколько PlayURL-каналов уже занято: у GMod есть лимит,
                        -- и HorrorMusic/GOLUFUNNY + поток Спанча его съедают
                        print("[GMM] [MAZE] CHANNELS BUSY: MUSIC=" .. tostring(IsValid(MusicChannel))
                                .. " horror=" .. tostring(IsValid(HorrorChannel))
                                .. " sponge=" .. tostring(IsValid(SpongeChannel)))
                    end
                end
            end

            -- локальное переопределение (опционально): если положишь файл
            -- sound/woowz11/woowzcore/<Id>, сыграет он вместо сети
            local LocalPath = "woowz11/woowzcore/" .. Id
            if file.Exists(LocalPath, "GAME") then
                sound.PlayFile("sound/" .. LocalPath, "noblock", OnChannel)
            else
                -- в PlayURL уходит ЗАКОДИРОВАННЫЙ url
                sound.PlayURL(Enc, "noblock", OnChannel)
            end
        end

        -- случайный трек, кроме текущего и уже игравших; когда все сыграны - сброс
        local PickNextTrack = function()
            if #GMM.Maze.MusicTracks == 0 then GMM.Maze.RefreshMusicList() end
            local N = #GMM.Maze.MusicTracks
            if N == 0 then return end
            local Pool = {}
            for i = 1, N do
                if i ~= CurrentIndex and not MusicPlayed[i] then Pool[#Pool + 1] = i end
            end
            if #Pool == 0 then
                MusicPlayed = {}
                MusicPlayed[CurrentIndex] = true
                for i = 1, N do
                    if i ~= CurrentIndex then Pool[#Pool + 1] = i end
                end
            end
            if #Pool == 0 then Pool[1] = CurrentIndex end
            PlayMusicIndex(Pool[math.random(1, #Pool)])
        end

        local StartAmbientMusic = function(ForceIndex, ForceUrl, ForceId)
            if not GMM.Maze.Active or (GMM.Limbo and GMM.Limbo.Restricted) then
                if IsValid(MusicChannel) then MusicChannel:Stop() end
                return
            end
            if ForceIndex or ForceUrl then
                PlayMusicIndex(ForceIndex, ForceUrl, ForceId)
                return
            end
            if #GMM.Maze.MusicTracks == 0 then GMM.Maze.RefreshMusicList() end
            if not MusicBooted then
                -- math.random(1, 0) бросил бы ошибку, поэтому N проверяем.
                -- MusicBooted взводим ТОЛЬКО при непустом списке: иначе старт
                -- считался бы состоявшимся, хотя GMM.Data.Musics ещё не заполнена,
                -- и музыка не началась бы сама, когда таблицу всё-таки заполнят.
                local N = #GMM.Maze.MusicTracks
                if N > 0 then
                    MusicBooted = true
                    PlayMusicIndex(math.random(1, N))
                end
                return
            end
            -- ==============================================================
            -- ФИКС «трек начал играть и скипнулся через пару секунд» и
            -- «грузит один трек, а начинает другой».
            -- ==============================================================
            -- 1) АНТИ-ГОНКА: пока запрос в полёте, новых не начинаем. Раньше
            --    секундный таймер и net-sync запускали второй PlayURL, первый
            --    колбэк отбрасывался RequestId-guard'ом, и в итоге играл не тот
            --    трек, который был в логе.
            if GMM.Maze.__MusicPending == true then return end

            local Now = RealTime()

            -- 2) СТАРТОВЫЙ GREY-ПЕРИОД 4 с: сразу после Play() состояние канала
            --    ещё не GMOD_CHANNEL_PLAYING (идёт буферизация потока). Прежняя
            --    проверка Dead принимала это за «трек кончился» и вызывала
            --    PickNextTrack() - песня обрывалась через пару секунд.
            if Now - (GMM.Maze.__MusicStartedAt or 0) < 4 then return end

            -- 3) канал не играет, но время трека ещё не вышло -> это сбой
            --    потока, а не конец трека: перезапускаем ТОТ ЖЕ канал (паттерн
            --    рабочего WC2-скрипта) вместо переключения на другой трек.
            if IsValid(MusicChannel) and Now < MusicEndTime then
                if MusicChannel:GetState() ~= GMOD_CHANNEL_PLAYING then
                    MusicChannel:SetVolume(GetMazeMusicVolume())
                    MusicChannel:Play()
                    GMM.Maze.__MusicStartedAt = Now
                end
                return
            end

            -- 4) трек действительно доиграл -> следующий
            if Now >= MusicEndTime then
                PickNextTrack()
            end
        end

        net.Receive("GMM_Maze_SyncMusic", function()
            local Idx = net.ReadUInt(8)
            local HasId = net.ReadBool()
            local Id = HasId and net.ReadString() or nil

            if Id ~= nil and Id ~= "" then
                GMM.Maze.RefreshMusicList()
                -- ищем трек по ID в СВОЕЙ таблице: индекс сервера может не
                -- совпадать с нашим, если списки чем-то отличаются
                for i = 1, #GMM.Maze.MusicIds do
                    if GMM.Maze.MusicIds[i] == Id then
                        StartAmbientMusic(i)
                        return
                    end
                end
                -- id у нас не в плейлисте (ты не вписал его в GMM.Maze.MusicList,
                -- либо это трек спанчбоба) - берём url напрямую из GMM.Data.Musics
                local Data = GMM.Data and GMM.Data.Musics
                local Url = (type(Data) == "table") and GMM.Maze.ResolveUrl(Data[Id]) or nil
                if type(Url) == "string" and Url ~= "" then
                    StartAmbientMusic(nil, Url, Id)
                    return
                end
            end

            StartAmbientMusic(Idx)
        end)

        hook.Add("InitPostEntity", "gmm_Maze_AmbientInit", function()
            StartAmbientMusic()
        end)

        timer.Create("GMM_Maze_AmbientLoop", 1, 0, function()
            if not IsValid(LocalPlayer()) then return end
            StartAmbientMusic()
        end)

        -- ----------------------------------------------------------------------
        -- Лабиринт владеет аудиосценой. Источники чужой музыки, которые надо
        -- убить: HorrorMusic из level0-лимбо (ManiyaVelichiaGOLUFUNNY, заводится
        -- таймерами на 0.2/0.5с), музыка WC2 (её watchdog-таймер перезапускает
        -- трек каждые 2 сек через sound.PlayURL), амбиенты карты.
        -- Хуки снимаются по именам, stopsound убивает уже запущенные каналы
        -- (включая PlayURL). Повторный вызов через секунду добивает HorrorMusic,
        -- который лимбо-таймеры запустили уже после первого stopsound; наш
        -- плейлист самовосстанавливается в Update (проверка состояния канала).
        -- ----------------------------------------------------------------------
        local KillForeignAudio = function()
            -- level0-лимбо
            hook.Remove("InitPostEntity", "gmm_Limbo_CheckAuthOnInit")
            hook.Remove("Think", "gmm_Limbo_AudioCrashStutter")
            hook.Remove("CreateMove", "gmm_Limbo_ClientBlockMove")
            hook.Remove("PlayerBindPress", "gmm_Limbo_BlockBinds")
            hook.Remove("SpawnMenuOpen", "gmm_Limbo_BlockSpawnMenu")
            hook.Remove("ContextMenuOpen", "gmm_Limbo_BlockContextMenu")
            hook.Remove("ScoreboardShow", "gmm_Limbo_BlockScoreboard")
            hook.Remove("HUDShouldDraw", "gmm_Limbo_HideAllHUD")
            hook.Remove("CalcView", "gmm_Limbo_VoidCamera")
            hook.Remove("RenderScene", "gmm_Limbo_DisableWorldRendering")
            hook.Remove("DrawOverlay", "gmm_Limbo_HorrorWarningInterface")
            -- музыка WC2: именованный таймер снимается, net-хэндлер перехватывается
            -- (серверный sync-бродкаст больше не перезапустит чужой трек),
            -- команда переключения тоже убирается. Всё в pcall - модуль WC2
            -- может отсутствовать, и его net-строка тогда не зарегистрирована.
            timer.Remove("gmm_WoowzCoreUnityLevel0_AmbientLoop")
            hook.Remove("InitPostEntity", "gmm_WoowzCoreUnityLevel0_AmbientInit")
            pcall(function() net.Receive("gmm_WC2_SyncMusic", function() end) end)
            pcall(function() concommand.Remove("gmm_woowzcore_music_next") end)
            RunConsoleCommand("stopsound")
        end

        net.Receive("GMM_Maze_Init", function()
            GMM.Maze.Seed    = net.ReadUInt(32)
            GMM.Maze.Current = GMM.Maze.Generate(GMM.Maze.Seed)
            GMM.Maze.StartTime = 0
            -- ПРОЗРЕНИЕ: игрок появляется в полной темноте и «прозревает» ~60 с.
            -- Отсчёт начинается здесь, а не на спавне игрока, потому что именно
            -- в этот момент клиент реально получает лабиринт и начинает его рисовать.
            GMM.Maze.SightStart = RealTime()
            ResetExplored()
            RebuildLinkCells()
            PartsTaken = {}
            UsedLinks = {}
            GateActive = false
            GMM.Maze.Health = 100
            BleedUntil = 0
            DeathUntil = 0
            WinUntil   = 0
            LastFramePos = nil
            GMM.Maze.Active = true
            GMM.Maze.PlayTime = 0
            MusicBooted = false
            MusicPlayed = {}
            LastReportedMax = false
            -- ПОЛНЫЙ сброс эффектов: иначе после перегенерации остаются инверсия,
            -- фаза, галлюцинации, следы, вспышки, прыжковые стаки и т.д.
            GMM.Maze.Invert            = false
            GMM.Maze.__InvertAudioOn   = false
            GMM.Maze.__InvertAppliedChannel = nil
            GMM.Maze.__AppliedRate     = 1
            GMM.Maze.__NextRateApply   = 0
            GMM.Maze.__MusicRate       = 1
            GMM.Maze.__InvertLink      = nil
            GMM.Maze.__InvertAt        = 0
            GMM.Maze.Intensity       = 0
            GMM.Maze.VoidGMadness    = 0
            GMM.Maze.VoidGFlashUntil = 0
            GMM.Maze.InDeadEnd       = false
            GMM.Maze.ClientHop       = { Until = 0, Stacks = 0, Last = 0 }
            GMM.Maze.TVNextSound     = 0
            GMM.Maze.NextGlitchSend  = 0
            GMM.Maze.LocalResetNext  = 0
            GMM.Maze.LoopPulseUntil  = 0
            GMM.Maze.TouchFlashUntil = 0
            GMM.Maze.GoluFlashUntil  = 0
            PhaseUntilLocal    = 0
            LastPredictedTurn  = 0
            LastViewPos        = nil
            AudioGlitch        = 0
            HitFlashUntil      = 0
            ShakeUntil         = 0
            TabletFlashUntil   = 0
            TabletFlashText    = ""
            PartFlashUntil     = 0
            PartFlashText      = ""
            GateFlashUntil     = 0
            Hallucinations     = {}
            Footprints         = {}
            GMM.Maze.Footprints = Footprints
            PlayerSmooth       = {}
            EntFade            = {}
            ObjFade            = {}
            SpongeSmoke        = {}
            LastFramePos       = nil
            LastPrintPos       = nil
            PrintSide          = 1
            NextFakeTrack      = 0
            CrouchAmount       = 0
            JumpHopTime        = 0
            JumpWasHeld        = false
            ViewEyeHeight      = EyeHeight
            ViewZ              = MazeZ + EyeHeight
            GMM.Maze.__PlayerSync = {}
            GMM.Maze.__NextUiSweep = 0
            -- RemoteEnts алиасится в GMM.Maze.ClientEnts: чистим В ТОМ ЖЕ таблице
            for k in pairs(RemoteEnts) do RemoteEnts[k] = nil end
            for k in pairs(GMM.Maze.Won) do GMM.Maze.Won[k] = nil end
            for k in pairs(GMM.Maze.Dead) do GMM.Maze.Dead[k] = nil end
            local Me = LocalPlayer()
            GMM.Maze.Dead[Me]      = nil
            GMM.Maze.Won[Me]       = nil
            GMM.Maze.Hop[Me]       = nil
            GMM.Maze.HopStacks[Me] = nil
            GMM.Maze.HopLast[Me]   = nil
            GMM.Maze.HopWas[Me]    = nil
            GMM.Maze.AirUntil[Me]  = nil
            GMM.Maze.Crouching[Me] = nil
            GMM.Maze.GlitchLevel[Me] = nil
            if GMM.Maze.SuppressModUI then GMM.Maze.SuppressModUI(true) end
            net.Start("GMM_Maze_MaxGlitch")
            net.WriteBool(false)
            net.SendToServer()
            -- теперь, когда сетка уже построена, просим общий снимок изучения
            GMM.Maze.RequestExplored()
            -- захват аудио (убить WC2/амбиенты) и запуск плейлиста - только с
            -- level0-доступом; без регистрации играет GOLUFUNNY из лимбо
            AudioAllowed = HasLevel0Access()
            if AudioAllowed then
                KillForeignAudio()
                -- контрольный выстрел: WC2/амбиенты могут пережить stopsound
                timer.Simple(1.0, KillForeignAudio)
                StartAmbientMusic()
            end
            print("[GMM] Maze received: seed [" .. GMM.Maze.Seed .. "]!")
        end)

        net.Receive("GMM_Maze_State", function()
            local Mask = net.ReadUInt(16)
            for i = 1, 16 do
                PartsTaken[i] = (math.floor(Mask / (2 ^ (i - 1))) % 2) == 1
            end
            GateActive = net.ReadBool()
            GMM.Maze.Health = net.ReadUInt(8)
        end)

        net.Receive("GMM_Maze_Hurt", function()
            local Dmg = net.ReadUInt(8)
            GMM.Maze.Health = math.max(0, GMM.Maze.Health - Dmg)
            HitFlashUntil = RealTime() + 0.5
            if Dmg >= 8 then BleedUntil = RealTime() + 6 end
            if GMM.Maze.Health <= 0 then
                DeathUntil = RealTime() + 1.6
                GMM.Maze.Dead[LocalPlayer()] = true
            end
            -- тряска экрана + звук получения урона
            ShakeUntil = RealTime() + 0.35
            surface.PlaySound("vo/npc/male01/ow0" .. math.random(1, 2) .. ".wav")
            -- 1% урона = 1% глючности (обратная формула интенсивности)
            if DebugIntensity < 0 then
                local Elapsed = GMM.Maze.PlayTime * TimeScale
                local Progress = math.Clamp((Elapsed - GraceTime) / BuildUpTime, 0, 1)
                local NewIntensity = math.min(1, Progress ^ 1.3 + Dmg * 0.5 / 100)
                local Scale = TimeScale
                if Scale > 0 then
                    GMM.Maze.PlayTime = (GraceTime + (NewIntensity ^ (1 / 1.3)) * BuildUpTime) / Scale
                end
            end
        end)

        net.Receive("GMM_Maze_Tablet", function()
            local Pct = net.ReadUInt(8)
            -- снимаем РОВНО Pct процентов глючности: обратная формула интенсивности
            -- (Intensity = Progress ^ 1.3, Progress = (PlayTime*Scale - Grace) / BuildUp)
            if DebugIntensity < 0 then
                local Elapsed  = GMM.Maze.PlayTime * TimeScale
                local Progress = math.Clamp((Elapsed - GraceTime) / BuildUpTime, 0, 1)
                local CurIntensity = Progress ^ 1.3
                local NewIntensity = math.max(0, CurIntensity - Pct / 100)
                local NewProgress  = NewIntensity ^ (1 / 1.3)
                local Scale = TimeScale
                if Scale > 0 then
                    GMM.Maze.PlayTime = (GraceTime + NewProgress * BuildUpTime) / Scale
                end
            end
            GMM.Maze.LoopPulseUntil = RealTime() + 0.4
            TabletFlashText  = "-" .. Pct .. "% ГЛЮЧНОСТИ"
            TabletFlashUntil = RealTime() + 2.2
        end)

        GMM.Maze.LocalResetApply = function(Target)
            if DebugIntensity < 0 then
                local NewProgress = (Target / 100) ^ (1 / 1.3)
                local Scale = TimeScale
                if Scale > 0 then
                    GMM.Maze.PlayTime = (GraceTime + NewProgress * BuildUpTime) / Scale
                end
            end
            GMM.Maze.LoopPulseUntil = RealTime() + 0.6
            if Target >= 100 then
                GMM.Maze.TouchFlashUntil = RealTime() + 0.5
                TabletFlashText  = "СБОЙ СБРОСА: 100%"
            else
                TabletFlashText  = "ГЛЮЧНОСТЬ СБРОШЕНА: " .. Target .. "%"
            end
            TabletFlashUntil = RealTime() + 2.5
        end

        GMM.Maze.UpdateLocalReset = function(M, Ply, Intensity, Now, ViewX, ViewY)
            local LocalId = 1001
            local E = RemoteEnts[LocalId]

            if E ~= nil and not E.LocalReset then
                E = nil
            end

            if Intensity < 0.90 then
                if E ~= nil then
                    RemoteEnts[LocalId] = nil
                    EntFade[LocalId] = nil
                end
                return
            end

            if E ~= nil then
                E.Seen = Now
                local DX = E.X - ViewX
                local DY = E.Y - ViewY
                local SpanX = M.W * CellSize
                local SpanY = M.H * CellSize
                DX = DX - SpanX * math.Round(DX / SpanX)
                DY = DY - SpanY * math.Round(DY / SpanY)
                if DX * DX + DY * DY < 60 * 60 and CurTime() >= (GMM.Maze.AirUntil[Ply] or 0) then
                    RemoteEnts[LocalId] = nil
                    EntFade[LocalId] = nil
                    GMM.Maze.LocalResetApply(50)
                    GMM.Maze.LocalResetNext = Now + 5
                end
                return
            end

            if Now < (GMM.Maze.LocalResetNext or 0) then return end

            local PCX = ((math.floor(ViewX / CellSize) % M.W) + M.W) % M.W
            local PCY = ((math.floor(ViewY / CellSize) % M.H) + M.H) % M.H
            local TargetCX, TargetCY, TargetX, TargetY

            for _ = 1, 64 do
                local OX = math.random(-5, 5)
                local OY = math.random(-5, 5)
                local Dist = math.abs(OX) + math.abs(OY)
                if Dist >= 2 and Dist <= 5 then
                    local CX = ((PCX + OX) % M.W + M.W) % M.W
                    local CY = ((PCY + OY) % M.H + M.H) % M.H
                    local X = (CX + 0.5) * CellSize
                    local Y = (CY + 0.5) * CellSize
                    local Occupied = M.ObjCells ~= nil and M.ObjCells[CX .. "," .. CY] == true
                    if not Occupied then
                        for _, O in ipairs(M.Objects) do
                            if math.abs(O.X - X) < CellSize * 0.6 and math.abs(O.Y - Y) < CellSize * 0.6 then
                                Occupied = true
                                break
                            end
                        end
                    end
                    if not Occupied then
                        for _, OE in pairs(RemoteEnts) do
                            if math.abs(OE.X - X) < CellSize * 0.6 and math.abs(OE.Y - Y) < CellSize * 0.6 then
                                Occupied = true
                                break
                            end
                        end
                    end
                    if not Occupied then
                        TargetCX, TargetCY, TargetX, TargetY = CX, CY, X, Y
                        break
                    end
                end
            end

            if TargetCX == nil then
                local Offsets = { {2, 0}, {-2, 0}, {0, 2}, {0, -2}, {3, 1}, {-3, 1}, {1, 3}, {-1, 3} }
                for i = 1, #Offsets do
                    local CX = ((PCX + Offsets[i][1]) % M.W + M.W) % M.W
                    local CY = ((PCY + Offsets[i][2]) % M.H + M.H) % M.H
                    local X = (CX + 0.5) * CellSize
                    local Y = (CY + 0.5) * CellSize
                    local Occupied = M.ObjCells ~= nil and M.ObjCells[CX .. "," .. CY] == true
                    if not Occupied then
                        TargetCX, TargetCY, TargetX, TargetY = CX, CY, X, Y
                        break
                    end
                end
            end

            if TargetCX == nil then
                local CX = ((PCX + 2) % M.W + M.W) % M.W
                local CY = PCY
                TargetCX, TargetCY = CX, CY
                TargetX, TargetY = (CX + 0.5) * CellSize, (CY + 0.5) * CellSize
            end

            local NewE = {
                ID = LocalId, Type = ENT_RESET,
                X = TargetX, Y = TargetY, Yaw = 0,
                TX = TargetX, TY = TargetY, TYaw = 0,
                State = 0, Seen = Now, LocalReset = true,
            }
            RemoteEnts[LocalId] = NewE
            EntFade[LocalId] = 0
        end

        net.Receive("GMM_Maze_EntGone", function()
            local ID = net.ReadUInt(8)
            RemoteEnts[ID] = nil
            EntFade[ID] = nil
        end)

        net.Receive("GMM_Maze_Phase", function()
            local Dur = net.ReadFloat()
            PhaseUntilLocal = CurTime() + Dur
            GMM.Maze.LoopPulseUntil = RealTime() + 0.5
            TabletFlashText  = "ФАЗА: СКВОЗЬ СТЕНЫ " .. string.format("%.1f", Dur) .. "С"
            TabletFlashUntil = RealTime() + 2.5
        end)

        net.Receive("GMM_Maze_GlitchPill", function()
            local Pct = net.ReadUInt(8)
            -- глючная таблетка ДОБАВЛЯЕТ глючность (обратная формула интенсивности)
            if DebugIntensity < 0 then
                local Elapsed = GMM.Maze.PlayTime * TimeScale
                local Progress = math.Clamp((Elapsed - GraceTime) / BuildUpTime, 0, 1)
                local NewIntensity = math.min(1, Progress ^ 1.3 + Pct / 100)
                local Scale = TimeScale
                if Scale > 0 then
                    GMM.Maze.PlayTime = (GraceTime + (NewIntensity ^ (1 / 1.3)) * BuildUpTime) / Scale
                end
            end
            GMM.Maze.TouchFlashUntil = RealTime() + 0.4
            TabletFlashText  = "+" .. Pct .. "% ГЛЮЧНОСТИ"
            TabletFlashUntil = RealTime() + 2.2
        end)

        net.Receive("GMM_Maze_Heal", function()
            GMM.Maze.Health = math.min(100, GMM.Maze.Health + net.ReadUInt(8))
        end)

        net.Receive("GMM_Maze_Respawn", function()
            GMM.Maze.Health = 100
            BleedUntil = 0
            DeathUntil = 0
            GMM.Maze.Dead[LocalPlayer()] = nil
            -- смерть сбрасывает 25-50% глючности (обратная формула интенсивности)
            if DebugIntensity < 0 then
                local Drop = math.random(25, 50)
                local Elapsed = GMM.Maze.PlayTime * TimeScale
                local Progress = math.Clamp((Elapsed - GraceTime) / BuildUpTime, 0, 1)
                local NewIntensity = math.max(0, Progress ^ 1.3 - Drop / 100)
                local Scale = TimeScale
                if Scale > 0 then
                    GMM.Maze.PlayTime = (GraceTime + (NewIntensity ^ (1 / 1.3)) * BuildUpTime) / Scale
                end
            end
        end)

        net.Receive("GMM_Maze_Part", function()
            local Idx = net.ReadUInt(4)
            PartsTaken[Idx] = true
            local Count = 0
            local Total = 5
            local CurM = GMM.Maze.Current
            if CurM and CurM.Parts then Total = #CurM.Parts end
            for i = 1, Total do
                if PartsTaken[i] then Count = Count + 1 end
            end
            local PInfo = CurM and CurM.Parts and CurM.Parts[Idx]
            local NameIdx = (PInfo and PInfo.Sprite) or Idx
            PartFlashText  = "НАЙДЕНО: " .. (PartNames[NameIdx] or ("ДЕТАЛЬ " .. Idx)) .. " (" .. Count .. "/" .. Total .. ")"
            PartFlashUntil = RealTime() + 2.5
            -- артефакт уменьшает глючность (обратная формула интенсивности)
            if DebugIntensity < 0 then
                local Drop = math.random(15, 25)
                local Elapsed = GMM.Maze.PlayTime * TimeScale
                local Progress = math.Clamp((Elapsed - GraceTime) / BuildUpTime, 0, 1)
                local NewIntensity = math.max(0, Progress ^ 1.3 - Drop / 100)
                local Scale = TimeScale
                if Scale > 0 then
                    GMM.Maze.PlayTime = (GraceTime + (NewIntensity ^ (1 / 1.3)) * BuildUpTime) / Scale
                end
            end
        end)

        net.Receive("GMM_Maze_PartSync", function()
            local Idx = net.ReadUInt(4)
            if PartsTaken[Idx] then return end
            PartsTaken[Idx] = true
            local CurM = GMM.Maze.Current
            local PInfo = CurM and CurM.Parts and CurM.Parts[Idx]
            local NameIdx = (PInfo and PInfo.Sprite) or Idx
            PartFlashText  = "АРТЕФАКТ ЗАБРАН: " .. (PartNames[NameIdx] or ("ДЕТАЛЬ " .. Idx))
            PartFlashUntil = RealTime() + 2
            GMM.Maze.LoopPulseUntil = RealTime() + 0.3
        end)

        -- общий снимок изучения: приходит после Init (по запросу Count = 0)
        -- и точечными дельтами от остальных игроков
        net.Receive("GMM_Maze_Explored", function()
            local Count = net.ReadUInt(16)
            local M = GMM.Maze.Current
            if not M then return end
            local Limit = M.W * M.H
            for _ = 1, Count do
                local Index = net.ReadUInt(18)
                if Index < Limit then
                    local CX = Index % M.W
                    local CY = math.floor(Index / M.W)
                    local Row = Explored[CY + 1]
                    if Row and Row[CX + 1] ~= 1 then
                        Row[CX + 1] = 1
                        GMM.Maze.ExploredCount = (GMM.Maze.ExploredCount or 0) + 1
                        GMM.Maze.ExploredList = GMM.Maze.ExploredList or {}
                        GMM.Maze.ExploredList[#GMM.Maze.ExploredList + 1] = Index
                    end
                    GMM.Maze.ExploredSent = GMM.Maze.ExploredSent or {}
                    GMM.Maze.ExploredSent[Index] = true
                end
            end
        end)

        net.Receive("GMM_Maze_Gate", function()
            GateActive = net.ReadBool()
            if GateActive then GateFlashUntil = RealTime() + 4 end
        end)

        -- частая синхронизация игроков (20 Гц): позиция/взгляд/прыжок/присед
        net.Receive("GMM_Maze_PlayerSync", function()
            local Count = net.ReadUInt(8)
            local Now = RealTime()
            local Sync = GMM.Maze.__PlayerSync
            if not Sync then
                Sync = {}
                GMM.Maze.__PlayerSync = Sync
            end
            local Seen = {}
            for _ = 1, Count do
                local Idx = net.ReadUInt(16)
                local X = net.ReadFloat()
                local Y = net.ReadFloat()
                local Yaw = net.ReadFloat()
                local AirLeft = net.ReadFloat()
                local Crouch = net.ReadBool()
                local Alive = net.ReadBool()
                local Won = net.ReadBool()
                local S = Sync[Idx]
                if not S then
                    S = {}
                    Sync[Idx] = S
                end
                S.X = X
                S.Y = Y
                S.Yaw = Yaw
                S.AirLeft = AirLeft
                S.At = Now
                S.Crouch = Crouch
                S.Alive = Alive
                S.Won = Won
                S.Seen = Now
                Seen[Idx] = true
            end
            for Idx, S in pairs(Sync) do
                if not Seen[Idx] or Now - (S.Seen or 0) > 1 then
                    Sync[Idx] = nil
                end
            end
        end)

        -- цветные следы других игроков: владелец по EntIndex, цвет - PlayerTint
        net.Receive("GMM_Maze_FootprintSync", function()
            local Idx = net.ReadUInt(16)
            local X = net.ReadFloat()
            local Y = net.ReadFloat()
            local Yaw = net.ReadFloat()
            local Bleed = net.ReadBool()
            local Owner = Entity(Idx)
            local Col = { 235, 225, 205 }
            if IsValid(Owner) and GMM.Maze.PlayerTint ~= nil then
                local Tint = GMM.Maze.PlayerTint(Owner)
                Col = { Tint.r, Tint.g, Tint.b }
            end
            Footprints[#Footprints + 1] = {
                X, Y, MazeZ + 1, Yaw, 0, RealTime(), Bleed and 1 or 0, Col,
            }
            while #Footprints > PrintLimit do table.remove(Footprints, 1) end
        end)

        net.Receive("GMM_Maze_Win", function()
            local IsMe = net.ReadBool()
            WinUntil = RealTime() + 9
            if IsMe then
                -- клиентская сторона заморозки: Move-хук выполняется и в предикции,
                -- поэтому флаг нужен здесь тоже, иначе клиент двигал бы персонажа,
                -- а сервер - нет (резиновое движение)
                local Me = LocalPlayer()
                if IsValid(Me) then GMM.Maze.Won[Me] = true end
            end
        end)

        net.Receive("GMM_Maze_Link", function()
            local Delta = net.ReadInt(10)
            local LinkIdx = net.ReadUInt(16)
            local IsEffect = net.ReadBool()
            local IsRainbow = net.ReadBool()
            if IsRainbow then
                local DIdx = net.ReadUInt(16)
                local DSide = net.ReadUInt(1)
                local L = GMM.Maze.Current and GMM.Maze.Current.Links[LinkIdx]
                if L then L.DestIdx = DIdx L.DestSide = DSide end
            end
            UsedLinks[LinkIdx] = true -- портал пройден -> появится на миникарте
            local Ply = LocalPlayer()
            -- поворот камеры делает ТОЛЬКО предикция (FinishMove) в тик перехода.
            -- Здесь НЕ доворачиваем: иначе при лаге net приходил позже и крутил ещё
            -- раз -> игрока «разворачивало». Бесшовный поворот уже применён локально.
            GMM.Maze.LoopPulseUntil = RealTime() + 0.7
            -- инверсия ТОЛЬКО если сервер пометил узел как effect-портал
            if IsEffect then
                GMM.Maze.TriggerPortalInversion(LinkIdx)
            end
        end)

        net.Receive("GMM_Maze_Ents", function()
            local Count = net.ReadUInt(10)
            local Now = RealTime()
            for i = 1, Count do
                local ID    = net.ReadUInt(8)
                local Type  = net.ReadUInt(5)
                local X     = net.ReadFloat()
                local Y     = net.ReadFloat()
                local Yaw   = net.ReadFloat()
                local State = net.ReadUInt(2)
                local E = RemoteEnts[ID]
                -- новый ID или переиспользованный под другой тип: сбрасываем
                -- интерполяцию и fade, иначе спрайт «перетекает» из монстра
                -- в таблетку через пол-карты
                if not E or E.Type ~= Type then
                    E = { X = X, Y = Y, Yaw = Yaw, TX = X, TY = Y, TYaw = Yaw, Type = Type }
                    RemoteEnts[ID] = E
                    EntFade[ID] = 0
                end
                E.ID    = ID
                E.Type  = Type
                E.State = State
                E.TX, E.TY, E.TYaw = X, Y, Yaw
                E.Seen = Now
            end
            for ID, E in pairs(RemoteEnts) do
                if not E.LocalReset and Now - (E.Seen or 0) > 2 then RemoteEnts[ID] = nil end
            end
        end)

        net.Receive("GMM_Maze_EntEvent", function()
            local Ev = net.ReadUInt(4)
            if Ev == 1 then
                GMM.Maze.GoluFlashUntil = RealTime() + 1.2
            elseif Ev == 2 then
                GMM.Maze.TouchFlashUntil = RealTime() + 0.9
            elseif Ev == 3 then
                GMM.Maze.LoopPulseUntil = RealTime() + 0.4
            end
        end)

        -- ----------------------------------------------------------------------
        -- Утилиты
        -- ----------------------------------------------------------------------
        local Hash = function(Seed__, Index)
            local Value = math.sin(Seed__ * 12.9898 + Index * 78.233) * 43758.5453
            return Value - math.floor(Value)
        end

        local CorruptText = function(BaseText, Chance)
            local Result = ""
            for i = 1, string.len(BaseText) do
                local Char = string.sub(BaseText, i, i)
                if math.random(1, 100) <= Chance and Char ~= " " then
                    Result = Result .. NoiseSymbols[math.random(1, #NoiseSymbols)]
                else
                    Result = Result .. Char
                end
            end
            return Result
        end

        local SetPaint = function(Mult)
            surface.SetDrawColor(PaintColor[1], PaintColor[2], PaintColor[3], PaintColor[4] * Mult)
        end

        local DrawCircleLines = function(X, Y, Radius)
            local PrevX = X + Radius
            local PrevY = Y
            for i = 2, CircleSteps + 1 do
                local NextX = X + CircleCos[i] * Radius
                local NextY = Y + CircleSin[i] * Radius
                surface.DrawLine(PrevX, PrevY, NextX, NextY)
                PrevX = NextX
                PrevY = NextY
            end
        end

        local DrawLineLayer = function(X, Y, Size, Angle__, Half)
            local Cos  = math.cos(Angle__)
            local Sin  = math.sin(Angle__)
            local Step = Size / Half
            for k = -Half, Half do
                local Off = k * Step
                local PX  = X - Sin * Off
                local PY  = Y + Cos * Off
                surface.DrawLine(PX - Cos * Size, PY - Sin * Size, PX + Cos * Size, PY + Sin * Size)
            end
        end

        local MakePath = function(Size)
            local Points = {}
            local PX     = 0
            local PY     = 0
            local Dir    = math.Rand(0, PiTwo)
            for i = 1, 40 do
                Dir = Dir + math.Rand(-0.9, 0.9)
                local Len = Size * math.Rand(0.04, 0.14)
                PX = math.Clamp(PX + math.cos(Dir) * Len, -Size, Size)
                PY = math.Clamp(PY + math.sin(Dir) * Len, -Size, Size)
                Points[#Points + 1] = PX
                Points[#Points + 1] = PY
            end
            return Points
        end

        local ProjectPoint = function(PX, PY, PZ, CosV, SinV, HalfW)
            local RX      = PX - ViewX
            local RY      = PY - ViewY
            local Forward = RX * CosV + RY * SinV
            if Forward < 14 then return nil end
            local Right = RX * SinV - RY * CosV
            local SX = HalfW + (Right / Forward) * FocalPixels
            local SY = HorizonY + ((ViewZ - PZ) / Forward) * FocalPixels
            return SX, SY, Forward
        end

        -- ----------------------------------------------------------------------
        -- Рисовальщики глюков
        -- ----------------------------------------------------------------------
        local Painters = {}

        Painters[HalluType.Speck] = function(X, Y, Size, T, Seed__, Rot, Path, Now)
            SetPaint(1)
            for i = 1, 7 do
                local A = Hash(Seed__, i) * PiTwo + Now * (Hash(Seed__, i + 9) - 0.5)
                local D = Hash(Seed__, i + 20) * Size * 0.5
                local S = 2 + Hash(Seed__, i + 30) * 6
                surface.DrawRect(X + math.cos(A) * D, Y + math.sin(A) * D, S, S)
            end
        end

        Painters[HalluType.Ring] = function(X, Y, Size, T, Seed__, Rot, Path, Now)
            for i = 0, 3 do
                local Phase = (T * 1.5 + i * 0.25) % 1
                SetPaint(1 - Phase)
                DrawCircleLines(X, Y, Size * (0.1 + Phase))
            end
        end

        Painters[HalluType.Spiral] = function(X, Y, Size, T, Seed__, Rot, Path, Now)
            local Steps = 60
            local Turns = 3 + Hash(Seed__, 1) * 3
            local Spin  = Rot + Now * (Hash(Seed__, 2) - 0.5) * 2
            local PrevX = X
            local PrevY = Y
            SetPaint(1)
            for i = 1, Steps do
                local F     = i / Steps
                local A     = Spin + F * Turns * PiTwo
                local NextX = X + math.cos(A) * F * Size
                local NextY = Y + math.sin(A) * F * Size
                surface.DrawLine(PrevX, PrevY, NextX, NextY)
                PrevX = NextX
                PrevY = NextY
            end
        end

        Painters[HalluType.Scribble] = function(X, Y, Size, T, Seed__, Rot, Path, Now)
            if not Path then return end
            local Total = #Path / 2
            local Shown = math.floor(Total * math.Clamp(T * 2.5, 0, 1))
            SetPaint(1)
            for i = 2, Shown do
                local X1 = X + Path[i * 2 - 3] + math.sin(Now * 9 + i) * 1.5
                local Y1 = Y + Path[i * 2 - 2]
                local X2 = X + Path[i * 2 - 1]
                local Y2 = Y + Path[i * 2    ]
                surface.DrawLine(X1, Y1, X2, Y2)
                surface.DrawLine(X1 + 1, Y1, X2 + 1, Y2)
            end
        end

        Painters[HalluType.Moire] = function(X, Y, Size, T, Seed__, Rot, Path, Now)
            local Spin = Rot + Now * 0.15
            SetPaint(0.8)
            DrawLineLayer(X, Y, Size, Spin, 10)
            DrawLineLayer(X, Y, Size, Spin + 0.06 + math.sin(Now * 0.7 + Seed__) * 0.05, 10)
        end

        Painters[HalluType.Mandala] = function(X, Y, Size, T, Seed__, Rot, Path, Now)
            local Folds = 5 + math.floor(Hash(Seed__, 1) * 5)
            local Spin  = Rot + Now * 0.3
            local Step  = PiTwo / Folds
            local Inner = Size * 0.18
            local Outer = Size * (0.75 + math.sin(Now * 2 + Seed__) * 0.15)
            local StarR = Size * 0.55
            SetPaint(1)
            for i = 0, Folds - 1 do
                local A0 = Spin + i * Step
                local A1 = A0 + Step * 0.5
                local A2 = A0 + Step
                local A3 = A0 + Step * 2
                local X0 = X + math.cos(A0) * Inner
                local Y0 = Y + math.sin(A0) * Inner
                local X2 = X + math.cos(A2) * Inner
                local Y2 = Y + math.sin(A2) * Inner
                local XP = X + math.cos(A1) * Outer
                local YP = Y + math.sin(A1) * Outer
                surface.DrawLine(X0, Y0, XP, YP)
                surface.DrawLine(XP, YP, X2, Y2)
                surface.DrawLine(X + math.cos(A0) * StarR, Y + math.sin(A0) * StarR, X + math.cos(A3) * StarR, Y + math.sin(A3) * StarR)
            end
            SetPaint(0.6)
            DrawCircleLines(X, Y, Inner)
            DrawCircleLines(X, Y, Size)
        end

        Painters[HalluType.Eye] = function(X, Y, Size, T, Seed__, Rot, Path, Now)
            local HalfW = Size * 0.5
            local HalfH = Size * 0.16 * (0.25 + 0.75 * math.abs(math.sin(Now * 1.1 + Seed__)))
            SetPaint(1)
            surface.DrawLine(X - HalfW, Y, X, Y - HalfH)
            surface.DrawLine(X, Y - HalfH, X + HalfW, Y)
            surface.DrawLine(X - HalfW, Y, X, Y + HalfH)
            surface.DrawLine(X, Y + HalfH, X + HalfW, Y)
            local LookX = math.Clamp((ScreenW * 0.5 - X) / ScreenW, -1, 1) * HalfW * 0.35
            local LookY = math.Clamp((ScreenH * 0.5 - Y) / ScreenH, -1, 1) * HalfH * 0.5
            local Pupil = Size * 0.07
            surface.DrawRect(X + LookX - Pupil * 0.5, Y + LookY - Pupil * 0.5, Pupil, Pupil)
        end

        -- ----------------------------------------------------------------------
        -- Логика кадра
        -- ----------------------------------------------------------------------
        local Rebuild = function(Fov, Width, Height)
            local HalfTanH = math.tan(math.rad(Fov) * 0.5) * (Width / Height) / (4 / 3)
            for i = 1, RayCount do
                local Frac = ((i - 0.5) / RayCount) * 2 - 1
                local Off  = math.atan(Frac * HalfTanH)
                OffAngle[i] = Off
                OffCos[i]   = math.cos(Off)
                OffSin[i]   = math.sin(Off)
            end
            local VFovDeg     = math.deg(2 * math.atan(HalfTanH * Height / Width))
            PixelsPerDegree   = Height / VFovDeg
            FocalPixels       = (Height * 0.5) / math.tan(math.rad(VFovDeg) * 0.5)
            LastFov           = Fov
            LastW             = Width
            LastH             = Height
        end

        local GetIntensity = function()
            local Debug = DebugIntensity
            if Debug >= 0 then return math.Clamp(Debug, 0, 1) end
            -- растёт только от АКТИВНОГО времени игры (не в меню/AFK)
            local Elapsed  = GMM.Maze.PlayTime * TimeScale
            local Progress = math.Clamp((Elapsed - GraceTime) / BuildUpTime, 0, 1)
            return Progress ^ 1.3
        end

        -- отчёт о высокой глючности (>=90%) вынесен из Update: меньше апвэлью
        GMM.Maze.ReportMaxGlitch = function(Intensity)
            local AtMax = Intensity >= 0.90
            if AtMax ~= LastReportedMax then
                LastReportedMax = AtMax
                net.Start("GMM_Maze_MaxGlitch")
                net.WriteBool(AtMax)
                net.SendToServer()
            end
        end

        -- фаза и доворот после портала для предсказания движения (клиент)
        GMM.Maze.Phasing = function(Ply)
            return PhaseUntilLocal > CurTime()
        end

        -- ----------------------------------------------------------------------
        -- ИНВЕРСИЯ ТОЛЬКО У EFFECT-ПОРТАЛА.
        -- Вызывается ИСКЛЮЧИТЕЛЬНО из net GMM_Maze_Link, когда сервер прислал
        -- IsEffect = true. Клиентская предикция не знает тип узла, поэтому она
        -- инверсию НЕ запускает (иначе эффект срабатывал на каждом портале).
        -- Состояние - TOGGLE без таймера: включается входом в effect-узел и
        -- держится до следующего входа в него, а не исчезает через пару секунд.
        -- ----------------------------------------------------------------------
        GMM.Maze.TriggerPortalInversion = function(LinkIndex)
            local Now = RealTime()
            local PrevLink = GMM.Maze.__InvertLink
            local PrevAt   = GMM.Maze.__InvertAt or 0
            if PrevLink == LinkIndex and Now - PrevAt < 1.0 then return end
            GMM.Maze.__InvertLink = LinkIndex
            GMM.Maze.__InvertAt   = Now

            GMM.Maze.Invert            = not GMM.Maze.Invert
            GMM.Maze.TouchFlashUntil   = Now + 0.5
            -- НИКАКОГО текста про инверсию: эффект должен читаться визуально.
        end

        GMM.Maze.OnPredictedTurn = function(LinkIndex, Delta)
            LastPredictedTurn = RealTime()
            UsedLinks[LinkIndex] = true
            GMM.Maze.LoopPulseUntil = RealTime() + 0.7
        end

        -- ----------------------------------------------------------------------
        -- УНИКАЛЬНЫЙ ЦВЕТ ИГРОКА (MULTIPLY НА ТЕКСТУРУ).
        -- Стабильный hue от UserID/EntIndex, кэш на игрока.
        -- ----------------------------------------------------------------------
        GMM.Maze.__PlayerTints = GMM.Maze.__PlayerTints or {}

        GMM.Maze.PlayerTint = function(Ply)
            local Cache = GMM.Maze.__PlayerTints
            local Tint  = Cache[Ply]
            if Tint ~= nil then return Tint end
            local Seed = (Ply:UserID() or 0) * 37 + (Ply:EntIndex() or 0) * 11
            local Hue  = (Seed * 137.508) % 360
            if HSVToColor ~= nil then
                Tint = HSVToColor(Hue, 0.82, 1)
            else
                Tint = Color(255, 255, 255, 255)
            end
            Cache[Ply] = Tint
            return Tint
        end

        -- Полное подавление модового интерфейса и чужих модальных VGUI-окон
        -- на время лабиринта. Не зависит от AudioAllowed/Level0: даже если
        -- предупреждение или окно другого мода уже открылось и перехватило
        -- ввод, его хуки снимаются, а окно закрывается.
        GMM.Maze.SuppressModUI = function(CloseFrames)
            local HooksToRemove = {
                { "DrawOverlay", "gmm_Core_Fx" },
                { "DrawOverlay", "gmm_corelock_overlay" },
                { "HUDPaint", "gmm_HUD_Paint" },
                { "HUDPaint", "gmm_interface_draw_coordinates" },
                { "HUDPaint", "gmm_anomaly_silence_hud" },
                { "HUDPaint", "gmm_Pisech_Dark" },
                { "HUDPaint", "gmm_dev_hud" },
                { "HUDShouldDraw", "gmm_HUD_ShouldDraw" },
                { "RenderScreenspaceEffects", "gmm_WaterOverlay" },
                { "RenderScreenspaceEffects", "gmm_Core_ScreenFX" },
                { "RenderScreenspaceEffects", "gmm_Anomaly_RenderGlitch_ScreenFX" },
                { "RenderScreenspaceEffects", "gmm_anomaly_silence_screenfx" },
                { "RenderScreenspaceEffects", "gmm_GlitchVoid" },
                { "RenderScreenspaceEffects", "gmm_Pisech_Screen" },
                { "RenderScreenspaceEffects", "gmm_Freeze_Screen" },
                { "RenderScreenspaceEffects", "gmm_dev_whitescreen" },
                { "CreateMove", "gmm_Integration_BlockInput" },
                { "PlayerBindPress", "gmm_Integration_BlockBinds" },
                { "CreateMove", "gmm_warning_block_input" },
                { "PlayerBindPress", "gmm_warning_block_binds" },
            }
            for i = 1, #HooksToRemove do
                hook.Remove(HooksToRemove[i][1], HooksToRemove[i][2])
            end

            -- Подчистка чужих HUD/оверлеев/вводных хуков (в том числе из
            -- других аддонов): в лабиринте остаются только собственные хуки
            -- отрисовки лабиринта и плашка достижений.
            local HookTable = hook.GetTable()
            if type(HookTable) == "table" then
                local Sweep = {
                    { "DrawOverlay", { gmm_Maze_Overlay = true, gmm_Limbo_HorrorWarningInterface = true } },
                    { "HUDPaint", { gmm_achievements_render_notification = true } },
                    { "HUDShouldDraw", { gmm_Maze_HideHUD = true, gmm_Limbo_HideAllHUD = true } },
                    { "RenderScreenspaceEffects", {} },
                    { "CalcView", {} },
                    { "CreateMove", { gmm_Maze_ShowroomInput = true, gmm_Limbo_ClientBlockMove = true } },
                    { "PlayerBindPress", { gmm_Limbo_BlockBinds = true, gmm_Maze_BlockBinds = true } },
                }
                for s = 1, #Sweep do
                    local Ev = Sweep[s][1]
                    local Keep = Sweep[s][2]
                    local T = HookTable[Ev]
                    if T ~= nil then
                        local Kill = {}
                        for Name in pairs(T) do
                            if not Keep[Name] then Kill[#Kill + 1] = Name end
                        end
                        for i = 1, #Kill do
                            hook.Remove(Ev, Kill[i])
                        end
                    end
                end
            end

            if not CloseFrames then return end

            local FrameNames = { "GMM_IntegrationFrame", "GMM_SafetyWarningFrame", "TerminalFrame" }
            for i = 1, #FrameNames do
                local F = _G[FrameNames[i]]
                if IsValid(F) then pcall(function() F:Remove() end) end
            end

            local Root = vgui.GetWorldPanel and vgui.GetWorldPanel()
            if IsValid(Root) then
                local Frames = {}
                local Collect
                Collect = function(Panel)
                    if not IsValid(Panel) then return end
                    for _, Child in ipairs(Panel:GetChildren()) do
                        if Child:GetClassName() == "DFrame" then
                            Frames[#Frames + 1] = Child
                        end
                        Collect(Child)
                    end
                end
                pcall(Collect, Root)
                for i = 1, #Frames do
                    local F = Frames[i]
                    if IsValid(F) then pcall(function() F:Remove() end) end
                end
            end
            if gui.EnableScreenClicker then gui.EnableScreenClicker(false) end
        end

        -- ----------------------------------------------------------------------
        -- БИНДЫ ИГРОКА НА КАРТЕ DARKMAZE НЕ ВЫЗЫВАЮТСЯ.
        -- Пропускаем только управление движением/камерой и системные клавиши
        -- (консоль/выход), всё остальное (команды, чат, оружие, меню, читы,
        -- чужие бинды) блокируем до окончания лабиринта.
        -- ----------------------------------------------------------------------
        do
            local BindAllow = {
                ["+forward"] = true,  ["-forward"] = true,
                ["+back"] = true,     ["-back"] = true,
                ["+moveleft"] = true, ["-moveleft"] = true,
                ["+moveright"] = true, ["-moveright"] = true,
                ["+jump"] = true,     ["-jump"] = true,
                ["+duck"] = true,     ["-duck"] = true,
                ["+speed"] = true,    ["-speed"] = true,
                ["+left"] = true,     ["-left"] = true,
                ["+right"] = true,    ["-right"] = true,
                ["+lookup"] = true,   ["-lookup"] = true,
                ["+lookdown"] = true, ["-lookdown"] = true,
                ["+mlook"] = true,    ["-mlook"] = true,
                ["cancelselect"] = true,
                ["toggleconsole"] = true,
            }
            hook.Add("PlayerBindPress", "gmm_Maze_BlockBinds", function(Ply, Bind, Pressed)
                if not GMM.Maze.Active or not GMM.Maze.Current then return end
                if GMM.Limbo and GMM.Limbo.Restricted then return end
                if BindAllow[Bind] then return end
                return true
            end)
        end

        local SpawnHallucination = function(Now, Intensity)
            local Available = 1
            for i = 1, #Unlocks do
                if Intensity >= Unlocks[i][2] then Available = i end
            end
            local Index = Available - math.floor((math.random() ^ 2) * Available)
            local Type  = Unlocks[Index][1]

            local X    = math.random(0, ScreenW)
            local Y    = math.random(0, ScreenH)
            local Size = math.min(ScreenW, ScreenH) * Lerp(Intensity, 0.1, 0.55) * math.Rand(0.6, 1.3)

            if Type == HalluType.Eye and Intensity > 0.35 and math.random() < 0.6 then
                local CenterDist = Depth[math.ceil(RayCount * 0.5)] or 200
                if CenterDist < 40 then CenterDist = 40 end
                Size = ((WallHeight * 0.6) / CenterDist) * FocalPixels * math.Rand(0.5, 1.0)
                X    = ScreenW * 0.5 + math.Rand(-70, 70)
                Y    = HorizonY + math.Rand(-30, 30)
            end

            local Life = math.Rand(2.5, 6) * Lerp(Intensity, 1, 1.5)
            local Path = nil
            if Type == HalluType.Scribble then Path = MakePath(Size) end

            Hallucinations[#Hallucinations + 1] = {
                Type, X, Y, Size, Now, Life,
                math.Rand(1, 1000), math.Rand(0, PiTwo), Path,
            }
        end

        -- аудио/ауры/губка вынесены из Update, чтобы не превышать лимит 60 апвэлью
        local UpdateAudio = function(M, Now, Intensity)
            local MazeAudioOn = GMM.Maze.Active and not (GMM.Limbo and GMM.Limbo.Restricted)
            if not MazeAudioOn then GMM.Maze.SuspendInvertedMusic() end
            local SpongeDist = nil
            local GoluDist = nil
            -- аура: плавно смешиваем цвета ВСЕХ близких сущностей (взвешенно)
            AuraR, AuraG, AuraB, AuraK = 0, 0, 0, 0
            local AR, AG, AB, AW = 0, 0, 0, 0
            for _, E in pairs(RemoteEnts) do
                local T = E.Type
                if T == 4 or T == 6 or T == 3 or T == ENT_WITHER then
                    local D = GMM.Maze.NearestImageDist(M, E.X, E.Y)
                    if D then
                        if T == 4 and (not SpongeDist or D < SpongeDist) then SpongeDist = D end
                        if T == 6 and (not GoluDist or D < GoluDist) then GoluDist = D end
                        local Range = 700
                        if D < Range * Range then
                            local K = 1 - math.sqrt(D) / Range
                            local r, g, b
                            if T == ENT_WITHER then r, g, b = 255, 0, 255
                            elseif T == 6 then r, g, b = 255, 40, 50
                            elseif T == 3 then r, g, b = 70, 150, 255
                            else r, g, b = 255, 215, 50 end
                            AR = AR + r * K
                            AG = AG + g * K
                            AB = AB + b * K
                            AW = AW + K
                        end
                    end
                end
            end
            if AW > 0 then
                AuraR = AR / AW
                AuraG = AG / AW
                AuraB = AB / AW
                AuraK = math.min(1, AW)
            end
            if not MazeAudioOn then AuraK = 0 end
            -- GOLU рядом: СИЛЬНО уменьшает глючность, но радиус очень мал -
            -- эффект работает только когда стоишь почти вплотную (240 юнитов),
            -- а не на другом конце коридора, как было с 500.
            local GoluR = GMM.Maze.GoluCalmRadius or 240
            if MazeAudioOn and GoluDist and GoluDist < GoluR * GoluR then
                GMM.Maze.PlayTime = math.max(0, GMM.Maze.PlayTime - FrameTime() * (GMM.Maze.GoluCalmRate or 20))
            end
            -- губка: ОТДЕЛЬНЫЙ громкий поток, плавно нарастает по мере приближения
            -- и НЕ глушит основную музыку (никакого duck) - играет поверх неё
            local SpongeTarget = 0
            if MazeAudioOn and SpongeDist ~= nil then
                SpongeTarget = math.Clamp(1 - math.sqrt(SpongeDist) / 450, 0, 1)
            end
            SpongeNear = SpongeTarget > 0.02
            if SpongeNear and not IsValid(SpongeChannel) and not SpongePending then
                -- ==========================================================
                -- МУЗЫКА СПАНЧБОБА теперь берётся из GMM.Data.Musics по id
                -- GMM.Maze.SpongeMusicId (= WoowzSite_SFRS_ItsPineapplePiizzaTami).
                -- Старый SpongeBase + "It's PINEAPPLE piizza tami(1).mp3" больше
                -- не работает: файла на сайте нет.
                -- НОВОГО LOCAL НЕ ЗАВОДИМ намеренно: url кладётся в поле таблицы
                -- (пик локалов клиентского IIFE близок к лимиту LuaJIT 200).
                -- ==========================================================
                GMM.Maze.__SpongeUrl = GMM.Maze.GetSpongeMusicUrl()
                if GMM.Maze.__SpongeUrl == nil then
                    -- трека в таблице ещё нет: не спамим PlayURL(nil) и не
                    -- дёргаем его каждый кадр - предупреждаем один раз
                    if GMM.Maze.__SpongeWarned ~= true then
                        GMM.Maze.__SpongeWarned = true
                        print("[GMM] [MAZE] SPONGE TRACK MISSING. ADD TABLE ENTRY: "
                                .. "GMM.Data.Musics." .. tostring(GMM.Maze.SpongeMusicId)
                                .. " = \"https://.../....mp3\"")
                    end
                else
                    SpongePending = true
                    sound.PlayURL(GMM.Maze.SafeUrlEncode(GMM.Maze.__SpongeUrl), "noblock", function(Ch, ErrID, ErrName)
                        SpongePending = false
                        if not IsValid(Ch) then
                            -- без этого спанчбоб молча молчал бы: причина видна сразу
                            if GMM.Maze.__SpongeFailed ~= tostring(ErrID) then
                                GMM.Maze.__SpongeFailed = tostring(ErrID)
                                print("[GMM] [MAZE] SPONGE TRACK FAILED: ERRORID=" .. tostring(ErrID)
                                        .. " ErrorName=" .. tostring(ErrName) .. " url=" .. tostring(GMM.Maze.__SpongeUrl))
                            end
                        end
                        if IsValid(Ch) then
                            if IsValid(SpongeChannel) then SpongeChannel:Stop() end
                            SpongeChannel = Ch
                            Ch:EnableLooping(true)
                            Ch:SetVolume(0)
                            Ch:Play()
                            print("[GMM] Sponge music: [" .. tostring(GMM.Maze.SpongeMusicId) .. "] " .. tostring(GMM.Maze.__SpongeUrl))
                        end
                    end)
                end
            end
            if IsValid(SpongeChannel) then
                -- громкость плавно тянется к близости (без резких старта/стопа)
                SpongeVolume = SpongeVolume + (SpongeTarget - SpongeVolume) * math.min(1, FrameTime() * 2.5)
                SpongeChannel:SetVolume(SpongeVolume * GetMazeMusicVolume())
                if not SpongeNear and SpongeVolume < 0.01 then
                    SpongeChannel:Stop()
                    SpongeChannel = nil
                    SpongeVolume = 0
                end
            end
            -- ==============================================================
            -- АУДИО ПРИ ГЛЮЧНОСТИ
            -- ==============================================================
            -- БЫЛО: Horror = AudioGlitch * 0.9, Music = (1 - AudioGlitch) * Volume.
            -- На 100% глючности плейлист уходил В НОЛЬ - музыка полностью
            -- блокировалась GOLUFUNNY.
            -- СТАЛО:
            --   * GOLUFUNNY на 100% глючности = 0.5 громкости (как заказано),
            --     а не 0.9;
            --   * плейлист НЕ блокируется: (1 - AudioGlitch * 0.65), то есть на
            --     100% глючности остаётся 35% громкости - оба слоя слышны;
            --   * ОБА канала плавают по СКОРОСТИ ВОСПРОИЗВЕДЕНИЯ (SetPlaybackRate),
            --     поэтому музыка то ускоряется, то замедляется, как заедающая
            --     плёнка. Сила эффекта растёт с глючностью, на нуле rate = 1.
            -- Скорость = две синусоиды (непрерывное плавание) + редкие резкие
            -- скачки на «тактах» 3 Гц (заикание). Скачки детерминированы по
            -- Hash(номер такта), поэтому не дрожат между кадрами.
            -- ==============================================================
            if MazeAudioOn then
                EnsureHorror() -- GOLUFUNNY запускается один раз и крутится фоном
                AudioGlitch = AudioGlitch + (Intensity - AudioGlitch) * math.min(1, FrameTime() * 1.5)

                local RT   = RealTime()
                local Tick = math.floor(RT * 3)
                local Wob  = 1
                        + math.sin(RT * 1.7) * 0.07 * AudioGlitch
                        + math.sin(RT * 5.3 + 1.1) * 0.04 * AudioGlitch
                if AudioGlitch > 0.25 and Hash(Tick, 7) > 0.76 then
                    Wob = Wob + (Hash(Tick, 11) - 0.5) * 0.55 * AudioGlitch
                end
                Wob = math.Clamp(Wob, 0.55, 1.65)
                -- сглаживаем, чтобы синусы плыли, а скачки оставались резкими
                local Prev = GMM.Maze.__MusicRate or 1
                local Rate = Prev + (Wob - Prev) * math.min(1, FrameTime() * 9)
                GMM.Maze.__MusicRate = Rate
                local MusicSpeed = GMM.Maze.GetMusicSpeed(M)
                local Super512 = M ~= nil and (M.Super == true or (M.W or 0) >= 512 or (M.H or 0) >= 512)

                if IsValid(HorrorChannel) then
                    HorrorChannel:SetVolume(AudioGlitch * 0.5 * GetMazeMusicVolume())
                    if HorrorChannel.SetPlaybackRate ~= nil then
                        local HorrorRate = math.Clamp(1 + (Rate - 1) * 0.6, 0.7, 1.4) * MusicSpeed
                        HorrorChannel:SetPlaybackRate(HorrorRate)
                    end
                end
                if IsValid(MusicChannel) then
                    local CleanMusicVolume = GetMazeMusicVolume()
                    local BaseVol
                    if Super512 then
                        BaseVol = CleanMusicVolume
                    else
                        BaseVol = (1 - AudioGlitch * 0.65) * CleanMusicVolume
                    end
                    GMM.Maze.UpdateInvertedMusic(RT, BaseVol)
                    if not GMM.Maze.Invert then
                        MusicChannel:SetVolume(BaseVol)
                        -- Rate применяем НЕ каждый кадр: частая смена скорости
                        -- на потоке тоже даёт микро-треск. 8 раз в секунду и
                        -- только при заметном изменении - плавно и без артефактов.
                        if MusicChannel.SetPlaybackRate ~= nil
                                and RT >= (GMM.Maze.__NextRateApply or 0) then
                            GMM.Maze.__NextRateApply = RT + 0.12
                            local TargetRate = (Super512 and 1 or Rate) * MusicSpeed
                            local Applied = GMM.Maze.__AppliedRate or 1
                            if math.abs(Applied - TargetRate) > 0.004 then
                                GMM.Maze.__AppliedRate = TargetRate
                                MusicChannel:SetPlaybackRate(TargetRate)
                            end
                        end
                    end
                end
            end
        end

        -- присед/прыжок вынесены из Update: экономия апвэлью (лимит 60 на функцию)
        GMM.Maze.UpdateCamera = function(Ply, Dt)
            local Ducking = Ply:KeyDown(IN_DUCK)
            CrouchAmount = CrouchAmount + ((Ducking and 1 or 0) - CrouchAmount) * math.min(1, Dt * 8)
            local JumpHeld = Ply:KeyDown(IN_JUMP)
            -- COYOTE TIME: повторный прыжок разрешён не только после полного
            -- приземления (JumpHopTime <= 0), но и в последние 0.18 с полёта -
            -- то есть когда до пола уже близко. Раньше нажатие в этот момент
            -- просто съедалось, и приходилось ловить тайминг.
            if JumpHeld and not JumpWasHeld and JumpHopTime <= 0.18 then JumpHopTime = 0.55 end
            -- bhop-сила для HUD: клиентский счёт по кнопке прыжка (надёжно, без
            -- зависимости от того, отрабатывает ли Move-предикция на клиенте)
            -- ЗЕРКАЛО серверной логики bunny hop (те же числа, иначе HUD врёт):
            -- окно 1.6 с, интервал 0.22 с, буфер раннего нажатия 0.45 с
            local CH = GMM.Maze.ClientHop
            local CT = CurTime()
            if JumpHeld and not JumpWasHeld then
                if CT - (CH.Last or 0) >= 0.22 then
                    if CT < CH.Until then CH.Stacks = math.min(CH.Stacks + 1, 8) else CH.Stacks = 1 end
                    CH.Until = CT + 1.6
                    CH.Last = CT
                    CH.Buf = nil
                else
                    CH.Buf = CT
                end
            end
            if CH.Buf ~= nil then
                if CT - CH.Buf > 0.45 then
                    CH.Buf = nil
                elseif CT - (CH.Last or 0) >= 0.22 then
                    if CT < CH.Until then CH.Stacks = math.min(CH.Stacks + 1, 8) else CH.Stacks = 1 end
                    CH.Until = CT + 1.6
                    CH.Last = CT
                    CH.Buf = nil
                end
            end
            if CT > CH.Until then CH.Stacks = 0 end
            JumpWasHeld = JumpHeld
            local JumpOffset = 0
            if JumpHopTime > 0 then
                JumpHopTime = math.max(0, JumpHopTime - Dt)
                JumpOffset = math.sin((1 - JumpHopTime / 0.55) * math.pi) * 14
            end
            ViewEyeHeight = EyeHeight - CrouchAmount * 18 + JumpOffset
            ViewZ = MazeZ + ViewEyeHeight
        end

        -- следы вынесены из Update: экономия апвэлью (лимит 60 на функцию)
        GMM.Maze.UpdateFootprints = function(Ply, M, Now, Intensity)
            local Pos     = Ply:GetPos()
            local Moving  = false
            local MoveYaw = 0
            if LastFramePos then
                local DXf = Pos.x - LastFramePos[1]
                local DYf = Pos.y - LastFramePos[2]
                local MoveSq = DXf * DXf + DYf * DYf
                if MoveSq > 10000 then
                    LastPrintPos = Vector(Pos.x, Pos.y, Pos.z)
                elseif MoveSq > 1 then
                    Moving  = true
                    MoveYaw = math.atan2(DYf, DXf)
                end
            end
            if not LastFramePos then LastFramePos = { 0, 0 } end
            LastFramePos[1] = Pos.x
            LastFramePos[2] = Pos.y

            if Moving and (not LastPrintPos or Pos:DistToSqr(LastPrintPos) > PrintStride * PrintStride) then
                LastPrintPos = Vector(Pos.x, Pos.y, Pos.z)
                PrintSide    = -PrintSide
                local CosA     = math.cos(MoveYaw)
                local SinA     = math.sin(MoveYaw)
                local Bleeding = (Now < BleedUntil) and 1 or 0
                local PrintX   = Pos.x + SinA * PrintOffset * PrintSide
                local PrintY   = Pos.y - CosA * PrintOffset * PrintSide
                local Tint     = GMM.Maze.PlayerTint(Ply)
                Footprints[#Footprints + 1] = {
                    PrintX, PrintY,
                    MazeZ + 1, MoveYaw, 0, Now, Bleeding,
                    { Tint.r, Tint.g, Tint.b },
                }
                if #Footprints > PrintLimit then table.remove(Footprints, 1) end
                -- свой след отправляем на сервер: остальные игроки увидят его
                -- в цвете владельца (сервер перешлёт остальным, исключая нас)
                net.Start("GMM_Maze_Footprint")
                net.WriteFloat(PrintX)
                net.WriteFloat(PrintY)
                net.WriteFloat(MoveYaw)
                net.WriteBool(Bleeding == 1)
                net.SendToServer()
            end

            if Intensity > 0.5 and Now >= NextFakeTrack then
                NextFakeTrack = Now + math.Rand(14, 26)
                local TrackDist = GMM.Maze.CastRay(M, ViewX, ViewY, ViewCos, ViewSin) * 0.9
                if TrackDist > 90 then
                    for k = 1, 3 do
                        local D      = TrackDist - 60 + (k - 1) * PrintStride
                        local Side__ = (k % 2 == 0) and 1 or -1
                        Footprints[#Footprints + 1] = {
                            ViewX + ViewCos * D + ViewSin * PrintOffset * Side__,
                            ViewY + ViewSin * D - ViewCos * PrintOffset * Side__,
                            MazeZ + 1, ViewYawRad, 1, Now, 0,
                        }
                    end
                    while #Footprints > PrintLimit do table.remove(Footprints, 1) end
                end
            end

            -- следы НЕ затухают по времени сами: старый убирается, когда появляется
            -- новый (обрезка по PrintLimit при добавлении в UpdateFootprints)
        end

        -- ----------------------------------------------------------------------
        -- Энтити через границу тора/портал: интерполируем по КОРОТКОЙ дуге.
        -- Сырой lerp от 3900 к 100 рисовал монстра, летящего через всю карту,
        -- а смена ID/типа оставляла чужой fade. Дальний скачок - телепорт,
        -- его можно только мгновенно поставить в новую точку.
        -- ----------------------------------------------------------------------
        GMM.Maze.InterpolateEnt = function(E, M, Dt)
            local SpanX = M.W * CellSize
            local SpanY = M.H * CellSize
            local K = math.min(1, Dt * 8)
            local DX = E.TX - E.X
            local DY = E.TY - E.Y
            DX = DX - SpanX * math.Round(DX / SpanX)
            DY = DY - SpanY * math.Round(DY / SpanY)
            if DX * DX + DY * DY > (CellSize * 2) * (CellSize * 2) then
                E.X, E.Y = E.TX, E.TY
            else
                E.X = ((E.X + DX * K) % SpanX + SpanX) % SpanX
                E.Y = ((E.Y + DY * K) % SpanY + SpanY) % SpanY
            end
            local DYaw = E.TYaw - E.Yaw
            while DYaw > 180 do DYaw = DYaw - 360 end
            while DYaw < -180 do DYaw = DYaw + 360 end
            E.Yaw = E.Yaw + DYaw * K
            E.Moving = (math.abs(DX) + math.abs(DY)) > 4
        end

        -- ----------------------------------------------------------------------
        -- VOID-G: накопление безумия. Раньше к Intensity каждый кадр
        -- прибавлялась фиксированная 0.35, и стоять рядом было почти
        -- бессмысленно. Теперь Madness растёт по времени и близости, видна
        -- через порталы и тор (NearestImageDist), а вне радиуса затухает.
        -- ----------------------------------------------------------------------
        GMM.Maze.VoidGIntensity = function(M, Intensity, Dt)
            -- Радиус ОЧЕНЬ маленький: безумие растёт только вблизи VOID-G.
            local Radius = GMM.Maze.VoidGRadius or 260
            local Near = false
            local BestD = Radius * Radius
            for _, EV in pairs(RemoteEnts) do
                if EV.Type == ENT_VOIDG then
                    local D = GMM.Maze.NearestImageDist(M, EV.X, EV.Y)
                    if D and D < BestD then
                        BestD = D
                        Near = true
                    end
                end
            end

            local Madness = GMM.Maze.VoidGMadness or 0
            local Active = GMM.Maze.Active and not (GMM.Limbo and GMM.Limbo.Restricted)
            if Near and Active then
                -- вплотную - сильный рост, на краю радиуса - слабый
                local Proximity = math.Clamp(1 - math.sqrt(BestD) / Radius, 0, 1)
                Madness = math.min(1, Madness + Dt * (0.16 + Proximity * 0.65))
                GMM.Maze.VoidGFlashUntil = RealTime() + 0.45
            else
                Madness = math.max(0, Madness - Dt * 0.10)
            end
            GMM.Maze.VoidGMadness = Madness

            if Madness <= 0 then return Intensity end
            return math.Clamp(Intensity + Madness * 0.95 + (Near and 0.15 or 0), 0, 1)
        end

        GMM.Maze.Update = function()
            local Ply = LocalPlayer()
            if not IsValid(Ply) then return end
            local M = GMM.Maze.Current
            if not M then return end

            local Now = RealTime()
            local Dt  = FrameTime()
            ScreenW = ScrW()
            ScreenH = ScrH()

            -- глючность копится только в активной игре: не в меню и не при
            -- потере фокуса (AFK / одиночная игра с открытым меню)
            if not gui.IsGameUIVisible() and system.HasFocus() then
                GMM.Maze.PlayTime = GMM.Maze.PlayTime + math.min(Dt, 0.1)
            end

            -- глушим базовые амбиенты GMM (GMM_C.Environment): музыка/гул карты
            -- с большим радиусом (например, ManiyaVelichiaGOLUFUNNY) перебивает плейлист
            if GMM_C and GMM_C.Environment and GMM_C.Environment.AmbientSounds then
                local Amb = GMM_C.Environment.AmbientSounds
                for i = 1, #Amb do
                    local Ch = Amb[i].channel
                    if IsValid(Ch) then Ch:SetVolume(0) end
                end
            end

            if GMM.Maze.StartTime == 0 then GMM.Maze.StartTime = Now end
            if not Explored[1] then ResetExplored() end

            local Eye = Ply:EyePos()
            local Ang = Ply:EyeAngles()
            local Fov = Ply:GetFOV()
            if Fov ~= LastFov or ScreenW ~= LastW or ScreenH ~= LastH then
                Rebuild(Fov, ScreenW, ScreenH)
            end

            ViewPitch  = Ang.p
            -- камера телепортируется МОМЕНТАЛЬНО, без lerp (доворот уже в EyeAngles)
            ViewYawRad = math.rad(Ang.y)
            ViewCos    = math.cos(ViewYawRad)
            ViewSin    = math.sin(ViewYawRad)
            ViewX      = Eye.x
            ViewY      = Eye.y

            -- присед/прыжок и высота глаза - в UpdateCamera (лимит апвэлью)
            GMM.Maze.UpdateCamera(Ply, Dt)

            -- ----------------------------------------------------------------------
            -- DDA-лучи (проходят сквозь узлы и тор).
            -- Глубина: в начале силуэт строится МГНОВЕННО, а чем дольше играешь,
            -- тем плавнее становятся стены (инерция нарастает за 2 минуты).
            -- ----------------------------------------------------------------------
            -- сглаживание глубины нарастает с глючностью: на высоком уровне стены
            -- «замыливаются» - плавно тянутся за взглядом, а не перестраиваются резко
            local SmoothK = math.Clamp(GMM.Maze.PlayTime / 600 + GMM.Maze.Intensity * 0.9, 0, 1)
            if M.Super == true or M.W >= 512 then SmoothK = 0 end
            local RiseNow = Lerp(SmoothK, 120, DepthRise)
            local FallNow = Lerp(SmoothK, 120, DepthFall)

            GMM.Maze.UpdateFlicker(M)
            for i = 1, RayCount do
                local DX = ViewCos * OffCos[i] + ViewSin * OffSin[i]
                local DY = ViewSin * OffCos[i] - ViewCos * OffSin[i]
                local Dist, Side, IsLink, HX, HY, LinkIdx = GMM.Maze.CastRay(M, ViewX, ViewY, DX, DY, nil, false, LinkPasses[i], GMM.Maze.FlickerOpen[i])
                if M.Super then
                    if HX >= 0 then
                        GMM.Maze.WallSector[i] = math.floor(HY * 16 / M.H) * 16 + math.floor(HX * 16 / M.W) + 1
                    else
                        GMM.Maze.WallSector[i] = 1
                    end
                end
                GMM.Maze.FlickerHit[i] = GMM.Maze.IsFlickerHit(M, HX, HY, Side, DX, DY, IsLink)
                local Target = Dist * OffCos[i]
                if Target > TraceDistance then Target = TraceDistance end
                local Current = Depth[i]
                local Speed   = FallNow
                if Target < Current then Speed = RiseNow end
                Depth[i]   = Current + (Target - Current) * math.min(Dt * Speed, 1)
                SideHit[i] = Side
                LinkHit[i] = IsLink
                LinkID[i] = LinkIdx or 0
                -- твёрдая глубина: прямые стены без гнутья порталов - по ней
                -- объекты окклюдятся правильно (иначе «то виден, то нет»)
                local SDist = GMM.Maze.CastRay(M, ViewX, ViewY, DX, DY, nil, true)
                SolidDepth[i] = SDist * OffCos[i]
            end

            -- какие колонки смотрят сквозь портал-эффект: за ним превью инверсии
            for i = 1, RayCount do
                local Eff = false
                local Rainbow = false
                local PL = LinkPasses[i]
                if PL then
                    for k = 1, PL.n do
                        local LDef = M.Links[PL[k * 2]]
                        if LDef then
                            if LDef.Effect then Eff = true end
                            if LDef.Rainbow then Rainbow = true end
                        end
                    end
                end
                GMM.Maze.LinkEffectCol[i] = Eff
                GMM.Maze.RainbowCol[i] = Rainbow
            end

            -- миникарта: только где игрок БЫЛ (не то, что видел).
            -- Телепорт/портал/свип коррекции не рисует след из изученных клеток:
            -- скачок больше клетки за кадр - не прогулка, клетку не изучаем.
            local PCX = math.floor(ViewX / CellSize)
            local PCY = math.floor(ViewY / CellSize)
            PCX = ((PCX % M.W) + M.W) % M.W
            PCY = ((PCY % M.H) + M.H) % M.H
            local WalkStep = true
            if LastViewPos then
                local DVX = ViewX - LastViewPos[1]
                local DVY = ViewY - LastViewPos[2]
                local SpanMarkX = M.W * CellSize
                local SpanMarkY = M.H * CellSize
                DVX = DVX - SpanMarkX * math.Round(DVX / SpanMarkX)
                DVY = DVY - SpanMarkY * math.Round(DVY / SpanMarkY)
                if DVX * DVX + DVY * DVY > 64 * 64 then WalkStep = false end
            end
            if not LastViewPos then LastViewPos = { 0, 0 } end
            LastViewPos[1] = ViewX
            LastViewPos[2] = ViewY
            if WalkStep then GMM.Maze.MarkExplored(PCX, PCY) end

            -- ==============================================================
            -- ЗАШЁЛ В КОМНАТУ -> ИЗУЧЕНА ВСЯ КОМНАТА, а не только клетки,
            -- по которым игрок прошёл. Прямоугольники комнат приходят из
            -- генератора (M.Rooms), каждая помечается ровно один раз.
            -- Проверка дешёвая: по комнатам, ещё не изученным.
            -- ==============================================================
            local RoomsM = M.Rooms
            if RoomsM ~= nil then
                for ri = 1, #RoomsM do
                    if RoomSeen[ri] ~= true then
                        local RM = RoomsM[ri]
                        -- bbox - только для БЫСТРОЙ проверки попадания;
                        -- помечаем исключительно реальные клетки комнаты
                        if PCX >= RM.X1 and PCX <= RM.X2 and PCY >= RM.Y1 and PCY <= RM.Y2 then
                            RoomSeen[ri] = true
                            local CellsR = RM.Cells
                            for ci = 1, #CellsR do
                                local V = CellsR[ci]
                                GMM.Maze.MarkExplored(V % M.W, math.floor(V / M.W))
                            end
                        end
                    end
                end
            end

            -- отправляем накопленные клетки пачками, не чаще 5 раз в секунду
            if Now >= (GMM.Maze.NextExploreFlush or 0) then
                GMM.Maze.NextExploreFlush = Now + 0.2
                GMM.Maze.FlushExplored()
            end

            GMM.Maze.InDeadEnd = Depth[math.ceil(RayCount * 0.5)] < CellSize * 1.15

            -- ----------------------------------------------------------------------
            -- Интенсивность, галлюцинации и фаза распада пространства
            -- ----------------------------------------------------------------------
            local Intensity = GMM.Maze.VoidGIntensity(M, GetIntensity(), Dt)
            GMM.Maze.Intensity = Intensity
            GMM.Maze.UpdateLocalReset(M, Ply, Intensity, Now, ViewX, ViewY)

            -- 100% глючности сообщаем серверу: только тогда спавнится существо сброса
            GMM.Maze.ReportMaxGlitch(Intensity)
            -- уровень глючности серверу (сила губки), раз в 0.5с
            if Now >= (GMM.Maze.NextGlitchSend or 0) then
                GMM.Maze.NextGlitchSend = Now + 0.5
                net.Start("GMM_Maze_GlitchLevel")
                net.WriteUInt(math.floor(Intensity * 100), 7)
                net.SendToServer()
            end

            Collapse = math.Clamp((Intensity - 0.7) / 0.3, 0, 1)
            HorizonY = ScreenH * 0.5 - math.Clamp(ViewPitch * PixelsPerDegree, -ScreenH * 0.4, ScreenH * 0.4)
            if Collapse > 0 and not (M ~= nil and (M.Super == true or (M.W or 0) >= 512 or (M.H or 0) >= 512)) then
                -- пространство плывёт
                HorizonY = HorizonY + math.sin(Now * 1.9) * 26 * Collapse + math.sin(Now * 4.7) * 9 * Collapse
            end

            for i = #Hallucinations, 1, -1 do
                local H = Hallucinations[i]
                if Now - H[5] > H[6] then table.remove(Hallucinations, i) end
            end
            if Intensity > 0 and Now >= NextSpawn then
                local MaxCount = math.max(1, math.floor(Lerp(Intensity, 1, MaxHallu)))
                if #Hallucinations < MaxCount then SpawnHallucination(Now, Intensity) end
                NextSpawn = Now + math.Rand(0.5, 1.5) * Lerp(Intensity, 5, 0.2)
            end

            -- ----------------------------------------------------------------------
            -- Интерполяция сущностей + Спанч стирает следы рядом с собой
            -- ----------------------------------------------------------------------
            for _, E in pairs(RemoteEnts) do
                GMM.Maze.InterpolateEnt(E, M, Dt)
                -- плавное появление: виден (впереди + прямая видимость) -> к 1, иначе к 0
                -- БАГ «НЕ ВИДНО ШИПЫ/ПРЕДМЕТ ЗА ГРАНИЦЕЙ ЛАБИРИНТА».
                -- Рисует сущность RealTorusImage() - то есть её БЛИЖАЙШИЙ
                -- ЗАВЁРНУТЫЙ образ тора. А видимость и плавное появление
                -- считались от НЕзавёрнутой разницы координат: для сущности за
                -- границей Dv получался ~4000 (весь пролёт карты), проверка
                -- CastRay >= Dv - 16 при потолке TraceDistance = 1100 всегда
                -- ложна -> Vis = false -> Fade стекал в 0 -> DrawSprite рисовал
                -- спрайт с альфой 0. Поэтому за границей не было видно НИЧЕГО,
                -- хотя геометрически образ стоял прямо перед игроком.
                -- Заворачиваем разницу ТОЧНО так же, как RealTorusImage/ToMap.
                -- Span не выносим в local: у Update свой бюджет локалов,
                -- а арифметика копеечная.
                local DXv = E.X - ViewX
                local DYv = E.Y - ViewY
                DXv = DXv - (M.W * CellSize) * math.Round(DXv / (M.W * CellSize))
                DYv = DYv - (M.H * CellSize) * math.Round(DYv / (M.H * CellSize))
                local FwdV = DXv * ViewCos + DYv * ViewSin
                local Vis = false
                if FwdV > 20 then
                    local Dv = math.sqrt(DXv * DXv + DYv * DYv)
                    if Dv > 1 and GMM.Maze.CastRay(M, ViewX, ViewY, DXv / Dv, DYv / Dv, nil, true) >= Dv - 16 then
                        Vis = true
                    end
                end
                if E.ID then
                    local Cur = EntFade[E.ID] or 0
                    EntFade[E.ID] = Cur + ((Vis and 1 or 0) - Cur) * math.min(1, Dt * (Vis and 2.2 or 6))
                end
                if E.Type == 4 then -- ENT_SPONGE
                    for i = #Footprints, 1, -1 do
                        local FP = Footprints[i]
                        local DX = FP[1] - E.X
                        local DY = FP[2] - E.Y
                        if DX * DX + DY * DY < 70 * 70 then
                            table.remove(Footprints, i)
                        end
                    end
                    -- выхлопные газы: клубы дыма за губкой
                    if Now >= NextSmoke then
                        NextSmoke = Now + 0.06
                        SpongeSmoke[#SpongeSmoke + 1] = { E.X, E.Y, MazeZ + 18, Now }
                        if #SpongeSmoke > 80 then table.remove(SpongeSmoke, 1) end
                    end
                end
            end

            -- плавное появление статических объектов из-за стены (как у сущностей)
            for i = 1, #M.Objects do
                local O = M.Objects[i]
                -- БАГ «НЕ ВИДНО ШИПЫ/ПРЕДМЕТ ЗА ГРАНИЦЕЙ ЛАБИРИНТА».
                -- Рисует сущность RealTorusImage() - то есть её БЛИЖАЙШИЙ
                -- ЗАВЁРНУТЫЙ образ тора. А видимость и плавное появление
                -- считались от НЕзавёрнутой разницы координат: для сущности за
                -- границей Dv получался ~4000 (весь пролёт карты), проверка
                -- CastRay >= Dv - 16 при потолке TraceDistance = 1100 всегда
                -- ложна -> Vis = false -> Fade стекал в 0 -> DrawSprite рисовал
                -- спрайт с альфой 0. Поэтому за границей не было видно НИЧЕГО,
                -- хотя геометрически образ стоял прямо перед игроком.
                -- Заворачиваем разницу ТОЧНО так же, как RealTorusImage/ToMap.
                -- Span не выносим в local: у Update свой бюджет локалов,
                -- а арифметика копеечная.
                local DXv = O.X - ViewX
                local DYv = O.Y - ViewY
                DXv = DXv - (M.W * CellSize) * math.Round(DXv / (M.W * CellSize))
                DYv = DYv - (M.H * CellSize) * math.Round(DYv / (M.H * CellSize))
                local FwdV = DXv * ViewCos + DYv * ViewSin
                local Vis = false
                if FwdV > 20 then
                    local Dv = math.sqrt(DXv * DXv + DYv * DYv)
                    if Dv <= TraceDistance + 16 and Dv > 1 and GMM.Maze.CastRay(M, ViewX, ViewY, DXv / Dv, DYv / Dv, nil, true) >= Dv - 16 then
                        Vis = true
                    end
                end
                local Cur = ObjFade[i] or 0
                ObjFade[i] = Cur + ((Vis and 1 or 0) - Cur) * math.min(1, Dt * (Vis and 2.2 or 6))
            end

            -- ----------------------------------------------------------------------
            -- Аудио/ауры/губка - вынесены в UpdateAudio (лимит 60 апвэлью на Update)
            -- ----------------------------------------------------------------------
            UpdateAudio(M, Now, Intensity)

            -- следы вынесены в UpdateFootprints (лимит 60 апвэлью на Update)
            GMM.Maze.UpdateFootprints(Ply, M, Now, Intensity)

            if Intensity > 0.25 and Now >= NextNarrow then
                NarrowUntil = Now + 0.7
                NextNarrow  = Now + math.Rand(10, 24) * Lerp(Intensity, 1.6, 0.7)
            end
        end

        -- ----------------------------------------------------------------------
        -- Отрисовка спрайта-материала (биллборд, поколоночное перекрытие стенами)
        -- ----------------------------------------------------------------------
        -- Tint (необязательный Color) умножается на цвет спрайта: так уникальный
        -- цвет игрока накладывается на его текстуру как multiply.
        local DrawSprite = function(Spr, WX, WY, WorldH, WorldW, Anim, Now, Seed, State, ZOff, Tears, UseBent, Fade, Tint)
            Fade = Fade or 1
            ZOff = ZOff or 0
            -- WITHER (ANIM_WITHER = 8): спрайт парит в воздухе
            if Anim == 8 then
                ZOff = ZOff + math.sin(Now * 2.2 + Seed * 1.7) * 14
            end
            local Missing = (not Spr) or Spr:IsError()
            -- UseBent = индекс узла-призрака (0 = реальный). Призрак рисуется
            -- ТОЛЬКО в колонках, где луч прошёл через его портал (LinkID)
            local GhostLink = UseBent or 0
            local DepthArr = (GhostLink > 0) and Depth or SolidDepth
            local RX = WX - ViewX
            local RY = WY - ViewY
            local Forward = RX * ViewCos + RY * ViewSin
            if Forward < 20 or Forward > TraceDistance then return end

            local Right = RX * ViewSin - RY * ViewCos
            local SX = ScreenW * 0.5 + (Right / Forward) * FocalPixels
            local FeetY = HorizonY + ((ViewZ - (MazeZ + SpriteLift + ZOff)) / Forward) * FocalPixels
            local TopY  = HorizonY + ((ViewZ - (MazeZ + SpriteLift + ZOff + WorldH)) / Forward) * FocalPixels
            local HalfW = (WorldW * 0.5 / Forward) * FocalPixels
            local CullHalfW = (Anim == 8) and (HalfW * 2) or HalfW
            if SX + CullHalfW < 0 or SX - CullHalfW > ScreenW then return end

            local ColW = ScreenW / RayCount
            local CenterCi = math.floor(SX / ColW) + 1
            if GhostLink > 0 then
                if CenterCi < 1 or CenterCi > RayCount then return end
                local FoundLink = false
                local PL = LinkPasses[CenterCi]
                if PL then
                    for k = 1, PL.n do
                        if PL[k * 2] == GhostLink then FoundLink = true break end
                    end
                end
                if not FoundLink then return end
            end
            if CenterCi >= 1 and CenterCi <= RayCount and Forward >= DepthArr[CenterCi] - 2 then
                return -- целиком за стеной
            end

            local Left   = SX - HalfW
            local Width  = HalfW * 2
            local Height = FeetY - TopY
            if Width < 1 or Height < 1 then return end
            local ci0 = math.Clamp(math.floor(Left / ColW) + 1, 1, RayCount)
            local ci1 = math.Clamp(math.floor((Left + Width) / ColW) + 1, 1, RayCount)

            -- фантом (сквозь портал) полупрозрачный
            local Alpha = 255 * (GhostLink > 0 and 0.5 or 1) * Fade
            local CR, CG, CB = 255, 255, 255
            if Tint ~= nil then
                CR = CR * (Tint.r / 255)
                CG = CG * (Tint.g / 255)
                CB = CB * (Tint.b / 255)
            end
            if Anim == ANIM_GOLU then
                Alpha = Alpha * (0.6 + 0.4 * math.sin(Now * 3.5 + Seed))
            elseif Anim == ANIM_GATE then
                if State == 1 then
                    local Wv = 0.6 + 0.4 * math.sin(Now * 3 + Seed)
                    CR, CG, CB = 255, 210 + 45 * Wv, 150 + 60 * Wv
                else
                    local Fl = 0.5 + 0.3 * math.sin(Now * 1.7 + Seed)
                    CR, CG, CB = 120 * Fl, 120 * Fl, 150 * Fl
                end
            end

            if Missing then
                if Anim == 8 then
                    -- WITHER без спрайта: большой чёрный крутящийся квадрат
                    local Rot = Now * 1.8 + Seed * 0.37
                    local C, Sn = math.cos(Rot), math.sin(Rot)
                    local Cx, Cy = SX, (TopY + FeetY) * 0.5
                    local HSq = math.max(HalfW, Height * 0.5) * 0.95
                    local Ext = HSq * 1.4143
                    local Wci0 = math.floor((Cx - Ext) / ColW) + 1
                    local Wci1 = math.floor((Cx + Ext) / ColW) + 1
                    if Wci0 < 1 then Wci0 = 1 end
                    if Wci1 > RayCount then Wci1 = RayCount end
                    surface.SetDrawColor(0, 0, 0, 255 * Fade)
                    for ci = Wci0, Wci1 do
                        if Forward < DepthArr[ci] - 2 then
                            local X0 = (ci - 1) * ColW
                            local ClipL = math.max(X0, Cx - Ext)
                            local ClipR = math.min(X0 + ColW, Cx + Ext)
                            if ClipR > ClipL then
                                local PX = (ClipL + ClipR) * 0.5 - Cx
                                local Lo, Hi = -HSq, HSq
                                if math.abs(Sn) > 0.0001 then
                                    local A = (-HSq - PX * C) / Sn
                                    local B = ( HSq - PX * C) / Sn
                                    if A > B then A, B = B, A end
                                    if A > Lo then Lo = A end
                                    if B < Hi then Hi = B end
                                elseif math.abs(PX * C) > HSq then
                                    Lo, Hi = 1, 0
                                end
                                if math.abs(C) > 0.0001 then
                                    local A = (-HSq + PX * Sn) / C
                                    local B = ( HSq + PX * Sn) / C
                                    if A > B then A, B = B, A end
                                    if A > Lo then Lo = A end
                                    if B < Hi then Hi = B end
                                elseif math.abs(PX * Sn) > HSq then
                                    Lo, Hi = 1, 0
                                end
                                if Hi > Lo then
                                    surface.DrawRect(ClipL, Cy + Lo, ClipR - ClipL, Hi - Lo)
                                end
                            end
                        end
                    end
                    return
                end
                -- спрайт не найден: «missing texture» (маджента/чёрный, как в Source).
                -- Видно, что проекция и кулинг работают - просто нет файла спрайта.
                for ci = ci0, ci1 do
                    if Forward < DepthArr[ci] - 2 then
                        local X0 = (ci - 1) * ColW
                        local ClipL = math.max(X0, Left)
                        local ClipR = math.min(X0 + ColW, Left + Width)
                        if ClipR > ClipL then
                            if (ci + math.floor(TopY / 8)) % 2 == 0 then
                                surface.SetDrawColor(255, 0, 255, 255 * Fade)
                            else
                                surface.SetDrawColor(20, 0, 20, 255 * Fade)
                            end
                            surface.DrawRect(ClipL, TopY, ClipR - ClipL, Height)
                        end
                    end
                end
                return
            end

            -- ==========================================================
            -- POINT-ФИЛЬТР (nearest) ДЛЯ СПРАЙТОВ.
            -- Пиксель-арт мылится билинейной фильтрацией движка. Фильтр
            -- задаётся НЕ в материале (в .vmt нет ключа point-sample, а
            -- $nomip лишь отключает mip-уровни), а render-стейтом GMod:
            --   render.PushFilterMin/PushFilterMag(TEXFILTER.POINT)
            -- Пушим ОДИН раз на проход спрайтов (флаг __PointFilterOn),
            -- а снимает его ResetSurfaceState - она вызывается сразу после
            -- DrawEntities, поэтому стек фильтров всегда сбалансирован и
            -- не протекает на стены/миникарту/3D-модели.
            -- ==========================================================
            if GMM.Maze.__PointFilterOn ~= true and TEXFILTER ~= nil
                    and render.PushFilterMin ~= nil and render.PushFilterMag ~= nil then
                render.PushFilterMin(TEXFILTER.POINT)
                render.PushFilterMag(TEXFILTER.POINT)
                GMM.Maze.__PointFilterOn = true
            end

            surface.SetMaterial(Spr)

            if Anim == ANIM_GLITCHPILL then
                -- ГЛЮЧНАЯ ТАБЛЕТКА: хроматический сдвиг + рваные полосы + срывы
                local Ph = Now * 5 + Seed
                -- ЦВЕТ СЛУЧАЙНЫЙ КАЖДЫЙ КАДР (была плавная синусоида по фазе).
                -- Берём Hash от НОМЕРА КАДРА, а не math.random: все колонки
                -- одного спрайта обязаны получить ОДИН базовый цвет, иначе
                -- таблетка рассыпается на цветной шум по вертикальным полосам
                -- рейкаста (каждая колонка рисует свой набор полос).
                local FrameSeed = math.floor(Now * 60)
                local HR = 40 + Hash(FrameSeed + Seed, 11) * 215
                local HG = 40 + Hash(FrameSeed + Seed * 1.7, 23) * 195
                local HB = 40 + Hash(FrameSeed + Seed * 2.3, 37) * 215
                local CenterVisible = CenterCi >= 1 and CenterCi <= RayCount and Forward < DepthArr[CenterCi] - 2
                local Split = 2 + 2 * math.abs(math.sin(Now * 7 + Seed))
                if CenterVisible then
                    surface.SetDrawColor(255, 40, 60, Alpha * 0.4)
                    surface.DrawTexturedRect(Left - Split, TopY, Width, Height)
                    surface.SetDrawColor(40, 220, 255, Alpha * 0.4)
                    surface.DrawTexturedRect(Left + Split, TopY, Width, Height)
                end
                local Bands = 6
                local JitSeed = math.floor(Now * 12)
                for b = 0, Bands - 1 do
                    local V0 = b / Bands
                    local V1 = (b + 1) / Bands
                    local BandY = TopY + Height * V0
                    local BandH = Height / Bands + 0.5
                    local Off = (Hash(JitSeed + Seed, b) - 0.5) * 8
                    if Hash(JitSeed, b + 40) > 0.85 then Off = Off * 3 end
                    for ci = ci0, ci1 do
                        if Forward < DepthArr[ci] - 2 then
                            local X0 = (ci - 1) * ColW
                            local ClipL = math.max(X0, Left) + Off
                            local ClipR = math.min(X0 + ColW, Left + Width) + Off
                            if ClipR > ClipL then
                                local U0 = (ClipL - Off - Left) / Width
                                local U1 = (ClipR - Off - Left) / Width
                                -- каждая полоса получает свой случайный сдвиг цвета в этом
                                -- кадре (JitSeed - номер кадра, поэтому колонки рейкаста
                                -- между собой согласованы и таблетка не рябит по вертикали)
                                surface.SetDrawColor(
                                        math.Clamp(HR + (Hash(JitSeed + Seed, b * 3 + 1) - 0.5) * 180, 0, 255),
                                        math.Clamp(HG + (Hash(JitSeed + Seed, b * 3 + 2) - 0.5) * 180, 0, 255),
                                        math.Clamp(HB + (Hash(JitSeed + Seed, b * 3 + 3) - 0.5) * 180, 0, 255),
                                        Alpha)
                                surface.DrawTexturedRectUV(ClipL, BandY, ClipR - ClipL, BandH, U0, V0, U1, V1)
                            end
                        end
                    end
                end
                if Hash(JitSeed, 99) > 0.9 then
                    surface.SetDrawColor(255, 255, 255, Alpha * 0.5)
                    surface.DrawTexturedRect(Left + math.random(-6, 6), TopY + math.random(-3, 3), Width, Height)
                end
            else
                -- обычный спрайт: вертикальные полосы с поколоночной окклюзией
                for ci = ci0, ci1 do
                    if Forward < DepthArr[ci] - 2 then
                        local OkLink = true
                        if GhostLink > 0 then
                            OkLink = false
                            -- ==============================================
                            -- ФАНТОМНЫЕ СПРАЙТЫ В ПОРТАЛАХ
                            -- ==============================================
                            -- БЫЛО: колонка принималась ТОЛЬКО если LinkPasses[ci]
                            -- содержит этот узел. LinkPasses заполняется рейкастом
                            -- стен не для каждой колонки и сбрасывается при промахе,
                            -- поэтому фантомные спрайты отбрасывались почти всегда:
                            -- в портале было видно только 3D-модели (у них проверка
                            -- идёт по LinkID[ci]), а спрайты - нет.
                            -- СТАЛО: принимаем ЛЮБОЕ из двух подтверждений -
                            -- список проходов колонки ИЛИ LinkID этой колонки,
                            -- то есть ту же логику, по которой уже работают
                            -- фантомы моделей. Теперь через портал видно и
                            -- спрайты (Спанч, Тень, GOLU, Ворота, объекты без
                            -- 3D-модели), а не только модели.
                            -- ==============================================
                            if LinkID[ci] == GhostLink then
                                OkLink = true
                            else
                                local PL = LinkPasses[ci]
                                if PL then
                                    for k = 1, PL.n do
                                        if PL[k * 2] == GhostLink then OkLink = true break end
                                    end
                                end
                            end
                        end
                        if OkLink then
                            local X0 = (ci - 1) * ColW
                            local ClipL = math.max(X0, Left)
                            local ClipR = math.min(X0 + ColW, Left + Width)
                            if ClipR > ClipL then
                                local U0 = (ClipL - Left) / Width
                                local U1 = (ClipR - Left) / Width
                                surface.SetDrawColor(CR, CG, CB, Alpha)
                                surface.DrawTexturedRectUV(ClipL, TopY, ClipR - ClipL, Height, U0, 0, U1, 1)
                            end
                        end
                    end
                end
            end

            -- слёзы Крайбёрда (флаг из ENT_RENDER)
            if Tears then
                local TearY = TopY + ((FeetY - TopY) * 0.32) + ((Now * 26 + Seed * 7) % ((FeetY - TopY) * 0.3))
                if CenterCi >= 1 and CenterCi <= RayCount and Forward < DepthArr[CenterCi] - 2 then
                    surface.SetDrawColor(140, 190, 255, 220)
                    surface.DrawRect(SX - HalfW * 0.45, TearY, 3, 5)
                    surface.DrawRect(SX + HalfW * 0.45, TearY + 6, 3, 5)
                end
            end

            -- свечение лампы
            if Anim == ANIM_FLICKER then
                local Glow = 0.5 + 0.5 * math.sin(Now * 11 + Seed * 3)
                local GY = TopY + (FeetY - TopY) * 0.12
                for g = 1, 4 do
                    surface.SetDrawColor(255, 220, 140, 26 * Glow * (5 - g) / 4)
                    DrawCircleLines(SX, GY, 10 + g * 14)
                end
            end

            -- мерцающее кольцо под деталью
            if Anim == ANIM_PART then
                local Pl = 0.5 + 0.5 * math.sin(Now * 2.4 + Seed)
                surface.SetDrawColor(255, 220, 140, 30 + 26 * Pl)
                DrawCircleLines(SX, FeetY, 8 + 4 * Pl)
            end

            -- дышащий зелёный ореол существа сброса
            if Anim == ANIM_RESET then
                local Pl = 0.5 + 0.5 * math.sin(Now * 4 + Seed)
                surface.SetDrawColor(140, 255, 190, 40 + 50 * Pl)
                DrawCircleLines(SX, (TopY + FeetY) * 0.5, HalfW * (1.2 + 0.3 * Pl))
            end

            if Anim == ANIM_GOLU then
                -- индустриальные гексагоны Красного Протокола вокруг ядра GOLU
                local CYg = (TopY + FeetY) * 0.5
                for h = 1, 2 do
                    local Rot = Now * (0.6 + h * 0.3) + h
                    local RR  = HalfW * (1.1 + h * 0.5)
                    local Pulse = 0.5 + 0.5 * math.sin(Now * 3 + h)
                    surface.SetDrawColor(255, 40, 50, 90 + 80 * Pulse)
                    local hx = SX + math.cos(Rot) * RR
                    local hy = CYg + math.sin(Rot) * RR
                    for k = 1, 6 do
                        local A  = Rot + k * math.pi / 3
                        local nx = SX + math.cos(A) * RR
                        local ny = CYg + math.sin(A) * RR
                        surface.DrawLine(hx, hy, nx, ny)
                        hx, hy = nx, ny
                    end
                end
            end
        end

        -- ----------------------------------------------------------------------
        -- Отрисовка: потолок -> пол -> следы -> стены -> сущности -> игроки ->
        --            глюки -> глобал -> пост -> миникарта -> сид
        -- ----------------------------------------------------------------------
        -- ----------------------------------------------------------------------
        -- Потолок (mode-7): индустриальная решётка Литуизма - тёмные панели,
        -- стыки светятся красным (Critical Error), рисунок отличный от пола.
        -- ----------------------------------------------------------------------
        local DrawCeiling = function(Now, Intensity)
            local Tint  = Intensity * Intensity
            local ColumnWidth = ScreenW / RayCount
            local DrawWidth = math.ceil(ColumnWidth) + 1
            local CeilM = GMM.Maze.Current
            local Bands = (CeilM ~= nil and CeilM.Super == true) and 28 or CeilingBands
            for i = 1, RayCount do
                local DX = ViewCos * OffCos[i] + ViewSin * OffSin[i]
                local DY = ViewSin * OffCos[i] - ViewCos * OffSin[i]
                local WallDist = Depth[i]
                if WallDist > TraceDistance then WallDist = TraceDistance end
                if WallDist < 24 then WallDist = 24 end
                local X = math.floor((i - 1) * ColumnWidth)
                local NearCeil = GMM.Maze.RoomCeilingHeight(CeilM, ViewX + DX * 24, ViewY + DY * 24)
                local PrevY = HorizonY - ((NearCeil - ViewEyeHeight) / WallDist) * FocalPixels
                if PrevY < 0 then PrevY = 0 end
                local PrevD = WallDist
                for b = Bands - 1, 0, -1 do
                    local F = (b + 0.5) / Bands
                    local D = 24 + (WallDist - 24) * (F * F)
                    -- высота потолка берётся из мировой точки этого кольца:
                    -- в комнатах потолок выше, в коридорах остаётся базовым
                    local BandCeil = GMM.Maze.RoomCeilingHeight(CeilM, ViewX + DX * D, ViewY + DY * D)
                    local Y = HorizonY - ((BandCeil - ViewEyeHeight) / D) * FocalPixels
                    if Y < 0 then Y = 0 end
                    if Y < PrevY then
                        local MidD = (PrevD + D) * 0.5
                        local WX = ViewX + DX * MidD
                        local WY = ViewY + DY * MidD
                        if Collapse > 0 then
                            -- потолок «плывёт»: волна по мировым координатам
                            local Rp = Now * 1.5 + MidD * 0.02
                            WX = WX + math.sin(Rp + WY * 0.02) * 26 * Collapse
                            WY = WY + math.cos(Rp + WX * 0.02) * 26 * Collapse
                        end
                        local Bright = 1 - MidD / TraceDistance
                        Bright = Bright * Bright
                        local Seam = false
                        local R, G, B
                        local TileSq
                        if CeilM ~= nil and CeilM.Super == true then
                            local CXi = math.floor(WX / CellSize)
                            local CYi = math.floor(WY / CellSize)
                            local CU = WX / CellSize - CXi
                            local CV = WY / CellSize - CYi
                            local RXc = CU - 0.5
                            local RYc = CV - 0.5
                            local R2 = RXc * RXc + RYc * RYc
                            local Pulse = 0.5 + 0.5 * math.sin(Now * 2.0 + CXi * 0.9 + CYi * 1.3)
                            local CBright = 0.28 + 0.72 * Bright
                            local ZX = WX / (CellSize * 32)
                            local ZY = WY / (CellSize * 32)
                            local ZFX = ZX - math.floor(ZX)
                            local ZFY = ZY - math.floor(ZY)
                            if ZFX < 0.004 or ZFX > 0.996 or ZFY < 0.004 or ZFY > 0.996 then
                                Seam = true
                                R = 255 * (0.55 + 0.45 * Bright)
                                G = 190 * (0.35 + 0.55 * Bright)
                                B = 90 * (0.25 + 0.45 * Bright)
                            elseif CU < 0.055 or CU > 0.945 or CV < 0.055 or CV > 0.945 then
                                Seam = true
                                R = 250 * CBright + 40 * Pulse
                                G = 26 * CBright + 14 * Pulse
                                B = 34 * CBright + 18 * Pulse
                            else
                                local Ring = math.floor(R2 * 18)
                                if R2 < 0.0016 then
                                    R = 255 * CBright
                                    G = 232 * CBright
                                    B = 190 * CBright
                                elseif R2 < 0.008 then
                                    R = 255 * CBright
                                    G = (90 + 90 * Pulse) * CBright
                                    B = (50 + 40 * Pulse) * CBright
                                elseif Ring % 2 == 0 then
                                    R = (150 + 70 * Pulse) * CBright
                                    G = (22 + 24 * Pulse) * CBright
                                    B = (38 + 34 * Pulse) * CBright
                                else
                                    R = 42 * CBright + 6
                                    G = 7 * CBright + 2
                                    B = 14 * CBright + 4
                                end
                            end
                        else
                            local FX = (WX / CellSize) % 1
                            local FY = (WY / CellSize) % 1
                            Seam = (FX < 0.07 or FX > 0.93 or FY < 0.07 or FY > 0.93)
                            if Seam then
                                R = 70 + 170 * Bright + 50 * Tint
                                G = 12 + 26 * Bright
                                B = 16 + 26 * Bright
                                if Collapse > 0 then
                                    local Cyc = Now * 2.0 + (WX + WY) * 0.004
                                    local Amp = 190 * Collapse * (0.35 + Bright)
                                    R = 70 + (math.sin(Cyc) * 0.5 + 0.5) * Amp
                                    G = 12 + (math.sin(Cyc + 2.1) * 0.5 + 0.5) * Amp
                                    B = 16 + (math.sin(Cyc + 4.2) * 0.5 + 0.5) * Amp
                                end
                            else
                                local Sq = ((math.floor(WX / CellSize) + math.floor(WY / CellSize)) % 2 == 0) and 1.0 or 0.65
                                TileSq = Sq
                                R = (5 + 26 * Bright) * Sq
                                G = (4 + 18 * Bright) * Sq
                                B = (7 + 24 * Bright) * Sq
                            end
                        end
                        if BandCeil > WallHeight then
                            if CeilM ~= nil and CeilM.Super == true then
                                R = R * 1.05 + 26 * Bright
                                G = G * 0.95 + 10 * Bright
                                B = B * 1.25 + 34 * Bright
                            else
                                R = R * 0.72 + 10 + 26 * Bright
                                G = G * 0.86 + 18 + 30 * Bright
                                B = B * 1.08 + 30 + 38 * Bright
                                if Seam then
                                    R = R + 30 * Bright
                                    G = G + 64 * Bright
                                    B = B + 80 * Bright
                                end
                            end
                        end
                        if Collapse > 0 then
                            local Cyc = Now * 1.4 + i * 0.4
                            R = R + (math.sin(Cyc) * 0.5 + 0.5) * 40 * Collapse
                            G = G + (math.sin(Cyc + 2.1) * 0.5 + 0.5) * 30 * Collapse
                            B = B + (math.sin(Cyc + 4.2) * 0.5 + 0.5) * 46 * Collapse
                        end
                        -- инверсия только БАЗОВОГО цвета; акцентная аура не инвертируется
                        if GMM.Maze.LinkEffectCol[i] ~= GMM.Maze.Invert then R, G, B = 255 - R, 255 - G, 255 - B end
                        if AuraK > 0 then
                            local Mix = AuraK * 0.3
                            R = R + (AuraR - R) * Mix
                            G = G + (AuraG - G) * Mix
                            B = B + (AuraB - B) * Mix
                        end
                        local KR, KG, KB = GMM.Maze.Pal(R, G, B, "ceil", Seam, TileSq)
                        surface.SetDrawColor(KR, KG, KB, 255)
                        surface.DrawRect(X, Y, DrawWidth, PrevY - Y + 1)
                    end
                    PrevY = Y
                    PrevD = D
                end
                if PrevY > 0 then
                    surface.SetDrawColor(4, 3, 6, 255)
                    surface.DrawRect(X, 0, DrawWidth, PrevY + 1)
                end
            end
        end

        -- ----------------------------------------------------------------------
        -- Шахматный пол (mode-7): для каждой колонки семплируем мировые координаты
        -- по глубине и красим клетку по чётности (floor(wx)+floor(wy)).
        -- ----------------------------------------------------------------------
        local DrawFloor = function(Now, Intensity)
            local Tint  = Intensity * Intensity
            local ColumnWidth = ScreenW / RayCount
            local DrawWidth = math.ceil(ColumnWidth) + 1
            local Bands = FloorBands

            for i = 1, RayCount do
                local DX = ViewCos * OffCos[i] + ViewSin * OffSin[i]
                local DY = ViewSin * OffCos[i] - ViewCos * OffSin[i]
                local WallDist = Depth[i]
                if WallDist > TraceDistance then WallDist = TraceDistance end
                if WallDist < 24 then WallDist = 24 end

                local X = math.floor((i - 1) * ColumnWidth)

                -- от стены (дальняя граница) к низу экрана (ближе)
                local PrevY = HorizonY + (ViewEyeHeight / WallDist) * FocalPixels
                if PrevY < 0 then PrevY = 0 end
                local PrevD = WallDist

                for b = Bands - 1, 0, -1 do
                    local F = (b + 0.5) / Bands
                    local D = 24 + (WallDist - 24) * (F * F)
                    local Y = HorizonY + (ViewEyeHeight / D) * FocalPixels
                    if Y > ScreenH then Y = ScreenH end
                    if Y < 0 then Y = 0 end

                    if Y > PrevY then
                        local MidD = (PrevD + D) * 0.5
                        local WX = ViewX + DX * MidD
                        local WY = ViewY + DY * MidD
                        if Collapse > 0 then
                            -- пол «плывёт»: волна по мировым координатам
                            local Rp = Now * 1.3 + MidD * 0.02
                            WX = WX + math.sin(Rp + WY * 0.02) * 30 * Collapse
                            WY = WY + math.cos(Rp + WX * 0.02) * 30 * Collapse
                        end
                        local Parity = (math.floor(WX / CellSize) + math.floor(WY / CellSize)) % 2
                        if Parity < 0 then Parity = Parity + 2 end

                        local Bright = 1 - MidD / TraceDistance
                        Bright = Bright * Bright
                        local Sq = (Parity == 0) and 1.0 or 0.45
                        local Wobble = 1 + math.sin(Now * 0.9 + i * 0.7) * 0.10 * Intensity
                        local R = (10 + 56 * Bright) * Sq * Wobble + 26 * Tint * Bright
                        local G = (11 + 50 * Bright) * Sq * Wobble
                        local B = (16 + 64 * Bright) * Sq * Wobble
                        if Collapse > 0 then
                            local Cyc = Now * 1.1 + i * 0.4
                            R = R + (math.sin(Cyc) * 0.5 + 0.5) * 26 * Collapse
                            G = G + (math.sin(Cyc + 2.1) * 0.5 + 0.5) * 22 * Collapse
                            B = B + (math.sin(Cyc + 4.2) * 0.5 + 0.5) * 30 * Collapse
                        end
                        -- инверсия только БАЗОВОГО цвета; акцентная аура не инвертируется
                        if GMM.Maze.LinkEffectCol[i] ~= GMM.Maze.Invert then R, G, B = 255 - R, 255 - G, 255 - B end
                        if AuraK > 0 then
                            local Mix = AuraK * 0.3
                            R = R + (AuraR - R) * Mix
                            G = G + (AuraG - G) * Mix
                            B = B + (AuraB - B) * Mix
                        end
                        local FR, FG, FB = GMM.Maze.Pal(R, G, B, "floor", Sq)
                        surface.SetDrawColor(FR, FG, FB, 255)
                        surface.DrawRect(X, PrevY, DrawWidth, Y - PrevY + 1)
                    end
                    PrevY = Y
                    PrevD = D
                end

                -- ближняя полоса до низа экрана
                if ScreenH > PrevY then
                    local WX = ViewX + DX * 24
                    local WY = ViewY + DY * 24
                    local Parity = (math.floor(WX / CellSize) + math.floor(WY / CellSize)) % 2
                    if Parity < 0 then Parity = Parity + 2 end
                    local Sq = (Parity == 0) and 1.0 or 0.45
                    local NR, NG, NB = GMM.Maze.Pal((10 + 56) * Sq, (11 + 50) * Sq, (16 + 64) * Sq, "floor", Sq)
                    surface.SetDrawColor(NR, NG, NB, 255)
                    surface.DrawRect(X, PrevY, DrawWidth, ScreenH - PrevY + 1)
                end
            end
        end

        local DrawFootprints = function(Now, Intensity)
            local M = GMM.Maze.Current
            if not M then return end
            local CosV   = ViewCos
            local SinV   = ViewSin
            local HalfW  = ScreenW * 0.5
            local HalfL  = PrintLength * 0.5
            local HalfWd = PrintWidth * 0.5
            local SpanX  = M.W * CellSize
            local SpanY  = M.H * CellSize
            local R2     = TraceDistance * TraceDistance
            local ColW   = ScreenW / RayCount

            -- один квад следа (реальный или призрак за порталом)
            local DrawPrint = function(P, PX, PY, PYaw, Fade, Ghost)
                local CosA = math.cos(PYaw)
                local SinA = math.sin(PYaw)
                local LX = CosA * HalfL
                local LY = SinA * HalfL
                local WX = SinA * HalfWd
                local WY = -CosA * HalfWd
                local X1, Y1 = ProjectPoint(PX + LX + WX, PY + LY + WY, P[3], CosV, SinV, HalfW)
                local X2, Y2 = ProjectPoint(PX + LX - WX, PY + LY - WY, P[3], CosV, SinV, HalfW)
                local X3, Y3 = ProjectPoint(PX - LX - WX, PY - LY - WY, P[3], CosV, SinV, HalfW)
                local X4, Y4 = ProjectPoint(PX - LX + WX, PY - LY + WY, P[3], CosV, SinV, HalfW)
                if X1 and X2 and X3 and X4 then
                    PolyVerts[1].x = X1 PolyVerts[1].y = Y1
                    PolyVerts[2].x = X2 PolyVerts[2].y = Y2
                    PolyVerts[3].x = X3 PolyVerts[3].y = Y3
                    PolyVerts[4].x = X4 PolyVerts[4].y = Y4
                    local GM = Ghost and 0.5 or 1
                    if P[7] == 1 then
                        -- кровавый след
                        surface.SetDrawColor(150, 18, 22, 150 * Fade * GM)
                    elseif P[5] == 1 then
                        local Twinkle = 0.55 + 0.45 * math.sin(Now * 3 + PX * 0.1)
                        surface.SetDrawColor(150, 200, 255, 120 * Fade * Twinkle * GM)
                    elseif type(P[8]) == "table" then
                        -- цветной след игрока: его собственный цвет
                        local C = P[8]
                        surface.SetDrawColor(C[1] or 235, C[2] or 225, C[3] or 205, 145 * Fade * GM)
                    else
                        surface.SetDrawColor(235, 225, 205, 62 * Fade * GM)
                    end
                    surface.DrawPoly(PolyVerts)
                end
            end

            -- ближайшие порталы (кэш на кадр): следы видны и сквозь узлы
            local NearLinks = {}
            for li = 1, #M.Links do
                local L = M.Links[li]
                if L then
                    for side = 1, 2 do
                        local ex, ey, ed, nx, ny, nd
                        if side == 1 then
                            ex, ey, ed, nx, ny, nd = L.x2, L.y2, L.dir2, L.x1, L.y1, L.dir1
                        else
                            ex, ey, ed, nx, ny, nd = L.x1, L.y1, L.dir1, L.x2, L.y2, L.dir2
                        end
                        if L.Rainbow then
                            local DL = M.Links[L.DestIdx or 0]
                            if DL then
                                if (L.DestSide or 0) == 0 then ex, ey, ed = DL.x1, DL.y1, DL.dir1
                                else ex, ey, ed = DL.x2, DL.y2, DL.dir2 end
                                if side == 1 then nx, ny, nd = L.x1, L.y1, L.dir1
                                else nx, ny, nd = L.x2, L.y2, L.dir2 end
                            end
                        end
                        local FeX = (nx + 0.5) * CellSize + DirVec[nd].x * CellSize * 0.5
                        local FeY = (ny + 0.5) * CellSize + DirVec[nd].y * CellSize * 0.5
                        local dx = FeX - ViewX
                        local dy = FeY - ViewY
                        dx = dx - SpanX * math.Round(dx / SpanX)
                        dy = dy - SpanY * math.Round(dy / SpanY)
                        if dx * dx + dy * dy < R2 then
                            NearLinks[#NearLinks + 1] = { li, ex, ey, ed, nx, ny, nd }
                        end
                    end
                end
            end

            for i = 1, #Footprints do
                local P = Footprints[i]
                -- прозрачность по свежести: новые яркие, старые бледные (скользящий шлейф)
                local Fade = i / #Footprints
                -- реальный след (ближайший образ тора)
                local dx = P[1] - ViewX
                local dy = P[2] - ViewY
                dx = dx - SpanX * math.Round(dx / SpanX)
                dy = dy - SpanY * math.Round(dy / SpanY)
                DrawPrint(P, ViewX + dx, ViewY + dy, P[4], Fade, false)
                -- призраки следов сквозь порталы (повёрнутые, полупрозрачные)
                for k = 1, #NearLinks do
                    local NL = NearLinks[k]
                    local ex, ey, ed, nx, ny, nd = NL[2], NL[3], NL[4], NL[5], NL[6], NL[7]
                    local FxX = (ex + 0.5) * CellSize + DirVec[ed].x * CellSize * 0.5
                    local FxY = (ey + 0.5) * CellSize + DirVec[ed].y * CellSize * 0.5
                    local RX = P[1] - FxX
                    local RY = P[2] - FxY
                    RX = RX - SpanX * math.Round(RX / SpanX)
                    RY = RY - SpanY * math.Round(RY / SpanY)
                    if RX * RX + RY * RY < R2 then
                        local Delta = Wrap180(DirAngle[DirOpp[ed]] - DirAngle[nd])
                        local FeX = (nx + 0.5) * CellSize + DirVec[nd].x * CellSize * 0.5
                        local FeY = (ny + 0.5) * CellSize + DirVec[nd].y * CellSize * 0.5
                        local Rad  = math.rad(-Delta)
                        local CosD = math.cos(Rad)
                        local SinD = math.sin(Rad)
                        local GX = FeX + RX * CosD - RY * SinD
                        local GY = FeY + RX * SinD + RY * CosD
                        local ddx = GX - ViewX
                        local ddy = GY - ViewY
                        ddx = ddx - SpanX * math.Round(ddx / SpanX)
                        ddy = ddy - SpanY * math.Round(ddy / SpanY)
                        local Fwd = ddx * CosV + ddy * SinV
                        if Fwd > 14 then
                            -- призрак виден только в колонках, чей луч прошёл через узел
                            local SX = HalfW + ((ddx * SinV - ddy * CosV) / Fwd) * FocalPixels
                            local ci = math.floor(SX / ColW)
                            local Ok = false
                            if ci >= 1 and ci <= RayCount then
                                local PL = LinkPasses[ci]
                                if PL then
                                    for q = 1, PL.n do
                                        if PL[q * 2] == NL[1] then Ok = true break end
                                    end
                                end
                            end
                            if Ok then
                                DrawPrint(P, ViewX + ddx, ViewY + ddy, P[4] - Delta, Fade, true)
                            end
                        end
                    end
                end
            end
        end

        local DrawWalls = function(Now, Intensity)
            local ColumnWidth = ScreenW / RayCount
            local DrawWidth   = math.ceil(ColumnWidth) + 1
            local WallM = GMM.Maze.Current
            local Super512 = WallM ~= nil and (WallM.Super == true or (WallM.W or 0) >= 512 or (WallM.H or 0) >= 512)
            local WallCollapse = Super512 and 0 or Collapse
            local WallIntensity = Super512 and 0 or Intensity
            local Breath  = 1 + math.sin(Now * 1.15) * 0.02 * (1 + WallIntensity * 3)
            local NarrowT = math.Clamp((NarrowUntil - Now) / 0.7, 0, 1)
            local Narrow  = 1 + math.sin(NarrowT * math.pi) * 0.35 * WallIntensity
            local Scale   = Breath * Narrow
            local BotWorld = ViewEyeHeight * Scale
            local RuneWindow   = math.floor(Now * 1.5)
            local PhraseWindow = math.floor(Now * 0.7)

            for i = 1, RayCount do
                local Prev = Depth[i - 1] or Depth[i]
                local Next = Depth[i + 1] or Depth[i]
                local Dist = (Prev + Depth[i] * 2 + Next) * 0.25
                if Dist < 16 then Dist = 16 end
                if WallCollapse > 0 then
                    -- растяжение пространства: стены плавно по синусу то дальше,
                    -- то ближе (лёгкая волна по колонкам), нарастает с Collapse
                    Dist = Dist * (1 + math.sin(Now * 0.7 + i * 0.03) * 0.13 * WallCollapse)
                    if Dist < 16 then Dist = 16 end
                end
                local Bright = 1 - Dist / TraceDistance
                if Bright < 0 then Bright = 0 end
                Bright = Bright * Bright

                -- верх стены поднимается до потолка ЕЁ клетки: коридор - 150,
                -- комната - 220. Берём максимум по обеим сторонам кромки,
                -- чтобы стена входа в зал сразу читалась высокой.
                local RayDX = ViewCos * OffCos[i] + ViewSin * OffSin[i]
                local RayDY = ViewSin * OffCos[i] - ViewCos * OffSin[i]
                local NearCeil = GMM.Maze.RoomCeilingHeight(WallM, ViewX + RayDX * (Dist - 10), ViewY + RayDY * (Dist - 10))
                local FarCeil  = GMM.Maze.RoomCeilingHeight(WallM, ViewX + RayDX * (Dist + 12), ViewY + RayDY * (Dist + 12))
                local CeilH    = NearCeil
                if FarCeil > CeilH then CeilH = FarCeil end
                local TopWorld = (CeilH - ViewEyeHeight) * Scale

                local X       = math.floor((i - 1) * ColumnWidth)
                local TopY    = HorizonY - (TopWorld / Dist) * FocalPixels
                local BottomY = HorizonY + (BotWorld / Dist) * FocalPixels

                if WallCollapse > 0 then
                    -- ПЛАВНЫЙ глюк: две наложенные синус-волны = «живое» дрожание
                    -- колонки, амплитуда растёт с Collapse (сильнее на максимуме)
                    local Warp = math.sin(Now * 0.9 + i * 0.35) + 0.5 * math.sin(Now * 2.3 + i * 0.13)
                    X = X + Warp * 12 * WallCollapse
                    local Breath = math.sin(Now * 0.7 + i * 0.22) + 0.4 * math.sin(Now * 1.9 + i * 0.41)
                    TopY    = TopY + Breath * 16 * WallCollapse
                    BottomY = BottomY + Breath * 9 * WallCollapse
                end

                local R, G, B
                local SideMul = (SideHit[i] == 0) and 0.80 or 1.0
                local Flicker = 0.85 + Hash(Dist * 0.01 + i, RuneWindow) * 0.3
                local Base = (16 + 66 * Bright) * SideMul
                R = (Base * 0.80 + 34 * WallIntensity * Bright) * Flicker
                G = (Base * 0.86) * Flicker
                B = (Base * 1.12 + 10 * Bright) * Flicker
                if WallCollapse > 0 then
                    -- плавный дрейф цвета по синусу: без вспышек канала и
                    -- инверсий, медленно и мягко (безопасно для глаз)
                    local Drift = WallCollapse * (0.3 + Bright)
                    R = R + math.sin(Now * 0.5 + i * 0.18) * 34 * Drift
                    G = G + math.sin(Now * 0.4 + i * 0.18 + 2.1) * 26 * Drift
                    B = B + math.sin(Now * 0.6 + i * 0.18 + 4.2) * 40 * Drift
                end
                if WallM.Super == true then
                    local SR, SG, SB = GMM.Maze.GetSectorColor(WallM, GMM.Maze.WallSector[i] or 1)
                    local Lum = (R * 0.30 + G * 0.59 + B * 0.11) / 255
                    local K = 0.22 + Lum * 1.7
                    R = math.min(255, SR * K)
                    G = math.min(255, SG * K)
                    B = math.min(255, SB * K)
                end

                -- инверсия только БАЗОВОГО цвета стен (до ауры): акцентные цвета
                -- (красный GOLU, жёлтый губки, голубой крайбёрда) не инвертируются
                if GMM.Maze.LinkEffectCol[i] ~= GMM.Maze.Invert then R, G, B = 255 - R, 255 - G, 255 - B end
                -- аура сущности плавно красит СТЕНЫ (смешение цветов, не экран)
                if AuraK > 0 then
                    local Mix = AuraK * 0.72
                    R = R + (AuraR - R) * Mix
                    G = G + (AuraG - G) * Mix
                    B = B + (AuraB - B) * Mix
                end

                -- радужная грань: непрозрачный портал со случайным адресатом
                if LinkHit[i] and LinkID[i] > 0 then
                    local RL = GMM.Maze.Current.Links[LinkID[i]]
                    if RL and RL.Rainbow then
                        local H = (Now * 2 + i * 0.1) % 6
                        local Xc = 1 - math.abs(H % 2 - 1)
                        local Rr, Gg, Bb
                        if H < 1 then Rr, Gg, Bb = 1, Xc, 0
                        elseif H < 2 then Rr, Gg, Bb = Xc, 1, 0
                        elseif H < 3 then Rr, Gg, Bb = 0, 1, Xc
                        elseif H < 4 then Rr, Gg, Bb = 0, Xc, 1
                        elseif H < 5 then Rr, Gg, Bb = Xc, 0, 1
                        else Rr, Gg, Bb = 1, 0, Xc end
                        local Br = 0.45 + Bright
                        R, G, B = Rr * 255 * Br, Gg * 255 * Br, Bb * 255 * Br
                    end
                end
                local WR, WG, WB = GMM.Maze.Pal(R, G, B, "wall")
                surface.SetDrawColor(WR, WG, WB, 255)
                surface.DrawRect(X, TopY, DrawWidth, BottomY - TopY)
                -- нижняя половина темнее -> объём (свет падает сверху)
                surface.SetDrawColor(0, 0, 8, 70)
                surface.DrawRect(X, TopY + (BottomY - TopY) * 0.5, DrawWidth, (BottomY - TopY) * 0.5)
                -- толстая световая фаска сверху (кромка блока)
                local BR2, BG2, BB2 = GMM.Maze.Pal(R * 2.2, G * 2.3, B * 2.5, "wall")
                surface.SetDrawColor(BR2, BG2, BB2, 60 + 160 * Bright)
                surface.DrawRect(X, TopY - 1, DrawWidth, 3)
                -- AO у пола: стена "стоит" на полу
                surface.SetDrawColor(0, 0, 0, 70)
                surface.DrawRect(X, BottomY - 5, DrawWidth, 5)

                -- мерцающие ворота: тёмная рама + прутья + пульсирующая бирюзовая
                -- кромка. Появляются/исчезают случайно - сразу читается как ворота.
                if GMM.Maze.FlickerHit[i] then
                    local Hh = BottomY - TopY
                    local Pulse = 0.5 + 0.5 * math.sin(Now * 3 + i * 0.2)
                    surface.SetDrawColor(16, 26, 30, 235)
                    surface.DrawRect(X, TopY, DrawWidth, Hh)
                    if i % 4 == 0 then
                        surface.SetDrawColor(80, 200, 190, 110 + 90 * Pulse)
                        surface.DrawRect(X, TopY, DrawWidth, Hh)
                    end
                    surface.SetDrawColor(120, 255, 230, 90 + 130 * Pulse)
                    surface.DrawLine(X, TopY, X + DrawWidth, TopY)
                    surface.DrawLine(X, BottomY, X + DrawWidth, BottomY)
                end

                -- открытые ворота: сверху видна верхняя планка (перемычка),
                -- чтобы было понятно, что тут ворота, даже когда они открыты
                local FO = GMM.Maze.FlickerOpen[i]
                if FO and FO.n > 0 then
                    local PDist = FO[1] * OffCos[i]
                    if PDist > 24 and PDist < Depth[i] then
                        local PTopY = HorizonY - (TopWorld / PDist) * FocalPixels
                        local PBotY = HorizonY + (BotWorld / PDist) * FocalPixels
                        local LintelH = (PBotY - PTopY) * 0.2
                        local Pulse = 0.5 + 0.5 * math.sin(Now * 3 + i * 0.2)
                        surface.SetDrawColor(16, 26, 30, 220)
                        surface.DrawRect(X, PTopY, DrawWidth, LintelH)
                        surface.SetDrawColor(120, 255, 230, 80 + 120 * Pulse)
                        surface.DrawLine(X, PTopY + LintelH, X + DrawWidth, PTopY + LintelH)
                    end
                end

                -- радужный портал: прозрачный оверлей радуги поверх того, что
                -- видно сквозь него (колонка смотрит через радужный узел)
                if GMM.Maze.RainbowCol[i] then
                    local H = (Now * 2 + i * 0.1) % 6
                    local Xc = 1 - math.abs(H % 2 - 1)
                    local Rr, Gg, Bb
                    if H < 1 then Rr, Gg, Bb = 1, Xc, 0
                    elseif H < 2 then Rr, Gg, Bb = Xc, 1, 0
                    elseif H < 3 then Rr, Gg, Bb = 0, 1, Xc
                    elseif H < 4 then Rr, Gg, Bb = 0, Xc, 1
                    elseif H < 5 then Rr, Gg, Bb = Xc, 0, 1
                    else Rr, Gg, Bb = 1, 0, Xc end
                    surface.SetDrawColor(Rr * 255, Gg * 255, Bb * 255, 46)
                    surface.DrawRect(X, TopY, DrawWidth, BottomY - TopY)
                end

                if not LinkHit[i] then
                    local Delta = Depth[i] - Prev
                    if Delta > 48 or Delta < -48 then
                        -- угол блока: широкая светлая вертикаль + внутреннее ребро
                        surface.SetDrawColor(200, 215, 250, 60 + 150 * Bright)
                        surface.DrawRect(X, TopY, 3, BottomY - TopY)
                        surface.SetDrawColor(255, 255, 255, 30 + 60 * Bright)
                        surface.DrawLine(X + 3, TopY, X + 3, BottomY)
                    end
                    if Bright > 0.22 then
                        if AllowRunes and Hash(i, RuneWindow) > 0.992 then
                            local RuneIndex = 1 + math.floor(Hash(i * 7.7, RuneWindow) * #Runes)
                            draw.SimpleText(Runes[RuneIndex], "GMM_Maze_Rune", X, (TopY + BottomY) * 0.5, Color(205, 60, 60, 200 * Bright), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                        elseif AllowPhrases and Hash(i * 3.3, PhraseWindow) > 0.9985 then
                            local PhraseIndex = 1 + math.floor(Hash(i * 5.1, PhraseWindow) * #WallPhrases)
                            draw.SimpleText(WallPhrases[PhraseIndex], "GMM_Maze_Phrase", X, (TopY + BottomY) * 0.5, Color(170, 170, 180, 110 * Bright), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                        end
                    end
                end

                -- рамка портала цветом с миникарты (оводка, не заливка):
                -- свет по-прежнему телепортируется насквозь, виден коридор
                local Passes = LinkPasses[i]
                if Passes and Passes.n > 0 then
                    local M = GMM.Maze.Current
                    for k = 1, Passes.n do
                        local LIdx = Passes[k * 2]
                        local LDef = M and M.Links[LIdx]
                        if LDef and not LDef.Boundary then
                            local PDist = Passes[k * 2 - 1] * OffCos[i]
                            if PDist < 24 then PDist = 24 end
                            local PBright = 1 - PDist / TraceDistance
                            if PBright > 0 then
                                PBright = PBright * PBright
                                local PTopY    = HorizonY - (TopWorld / PDist) * FocalPixels
                                local PBottomY = HorizonY + (BotWorld / PDist) * FocalPixels
                                local PR, PG, PB
                                if LDef.Rainbow then
                                    -- радужный портал: перелив всеми цветами
                                    local H = (Now * 2 + i * 0.1) % 6
                                    local Xc = 1 - math.abs(H % 2 - 1)
                                    if H < 1 then PR, PG, PB = 255, Xc * 255, 0
                                    elseif H < 2 then PR, PG, PB = Xc * 255, 255, 0
                                    elseif H < 3 then PR, PG, PB = 0, 255, Xc * 255
                                    elseif H < 4 then PR, PG, PB = 0, Xc * 255, 255
                                    elseif H < 5 then PR, PG, PB = Xc * 255, 0, 255
                                    else PR, PG, PB = 255, 0, Xc * 255 end
                                elseif LDef.Effect then
                                    -- редкий портал-эффект: бело-пурпурная пульсация
                                    local EP = 0.5 + 0.5 * math.sin(Now * 6 + i)
                                    PR, PG, PB = 200 + 55 * EP, 100 * EP, 235
                                else
                                    local PC = GMM.Maze.PortalColors[(LIdx - 1) % #GMM.Maze.PortalColors + 1]
                                    PR, PG, PB = PC[1], PC[2], PC[3]
                                end
                                local Glow = 0.6 + 0.4 * math.sin(Now * 2.2 + i * 0.3 + k)
                                local FA = (90 + 150 * PBright) * Glow
                                surface.SetDrawColor(PR, PG, PB, FA)
                                surface.DrawLine(X, PTopY, X + DrawWidth, PTopY)
                                surface.DrawLine(X, PBottomY, X + DrawWidth, PBottomY)
                                -- вертикальные кромки на границах проёма
                                if k == 1 then
                                    if i == 1 or LinkID[i - 1] ~= LIdx then
                                        surface.DrawLine(X, PTopY, X, PBottomY)
                                    end
                                    if i == RayCount or LinkID[i + 1] ~= LIdx then
                                        surface.DrawLine(X + DrawWidth, PTopY, X + DrawWidth, PBottomY)
                                    end
                                end
                            end
                        end
                    end
                end
            end

            if Intensity > 0.45 then
                local GhostShift = math.sin(Now * 0.9) * 12 * Intensity
                surface.SetDrawColor(255, 60, 60, 46 * Intensity)
                for i = 1, RayCount, 2 do
                    local Dist = Depth[i]
                    if Dist < 16 then Dist = 16 end
                    local Bright = 1 - Dist / TraceDistance
                    if Bright > 0.05 then
                        local X    = math.floor((i - 1) * ColumnWidth) + GhostShift
                        -- контур кромки идёт по потолку ЭТОЙ клетки: в комнатах
                        -- он выше, иначе красная линия резала бы высокие стены
                        local GDX = ViewCos * OffCos[i] + ViewSin * OffSin[i]
                        local GDY = ViewSin * OffCos[i] - ViewCos * OffSin[i]
                        local GCeil = GMM.Maze.RoomCeilingHeight(GMM.Maze.Current,
                                ViewX + GDX * Dist, ViewY + GDY * Dist)
                        local TopY = HorizonY - ((GCeil - ViewEyeHeight) / Dist) * FocalPixels
                        surface.DrawLine(X, TopY, X + math.ceil(ColumnWidth) + 1, TopY)
                    end
                end
            end
        end

        -- ----------------------------------------------------------------------
        -- 3D-модели для физических объектов и монстров (cam.Start3D).
        -- Глючные сущности (Спанч, Тень, GOLU), Ворота и детали остаются 2D.
        -- ----------------------------------------------------------------------
        local MODEL_DEFS = {
            -- монстры: рагдоллы ТОЛЬКО Писечник и Павел (анимация = покачивание);
            -- Птица и Спанч - обычные анимированные модели (проигрывается секвенция)
            [ENT_PISECHNIK] = { Path = "models/woowz11/player/pisechnik.mdl"  , Scale = 1.35, Ragdoll = true , BobAmp = 3, PlayerColor = Vector(0.75, 0.72, 0.70) },
            [ENT_PAVEL]     = { Path = "models/woowz11/player/pavelpistv.mdl" , Scale = 1.35, Ragdoll = true , BobAmp = 3, AngrySkin = 2 },
            [ENT_CRYBIRD]   = { Path = "models/woowz_map/prikol/le_bird.mdl"  , Scale = 1.6 , Ragdoll = false, BobAmp = 4 },
            [ENT_SPONGE]    = { Path = "models/woowz_map/prikol/le_sponge.mdl", Scale = 1.5 , Ragdoll = false, BobAmp = 0, YawOffset = 270 },
            -- объекты: стоят на полу (крупнее, чтобы читались)
            [ENT_TV]        = { Path = "models/props_c17/tv_monitor01.mdl"       , Scale = 1.4, FlyHeight = 46 },
            [ENT_CHAIR]     = { Path = "models/props/de_tides/patio_chair.mdl"   , Scale = 1.5 },
            [ENT_LAMP]      = { Path = "models/props_interiors/Furniture_Lamp01a.mdl", Scale = 1.5 },
            [ENT_BOX]       = { Path = "models/props_junk/wood_crate001a.mdl"    , Scale = 1.4 },
            -- тёмная сущность: чисто чёрный силуэт
            [ENT_SHADOW]    = { Path = "models/woowz11/other/anims.mdl", Scale = 1.2, Ragdoll = true, BlackOut = true },
            -- унитаз и картонная статуэтка (статичные)
            [ENT_TOILET]    = { Path = "models/woowz11/other/source/toilet.mdl", Scale = 2.1 },
            [ENT_CARDBOARD] = { Path = "models/woowz11/cardboard_lifesize_person.mdl", Scale = 1.7 },
            -- летающий хромовый красный череп
            [ENT_SKULL]     = { Path = "models/golu/skull_hud.mdl", Scale = 3.2, FlyHeight = 30 },
        }

        local ModelCache   = {}
        local ModelBounds  = {}
        local ModelAnimSeq = {}
        local GetModel = function(Path, Scale)
            local Mdl = ModelCache[Path]
            if not IsValid(Mdl) then
                -- RENDERGROUP_BOTH вместо OPAQUE: модель рисуем ВРУЧНУЮ (DrawModel)
                -- внутри своего прохода в DrawOverlay, а не списком движка. С группой
                -- OPAQUE часть билдов молча отбрасывала DrawModel в overlay/
                -- translucent-контексте (это и было «раньше работали, потом
                -- перестали полностью»). BOTH работает в обоих проходах.
                Mdl = ClientsideModel(Path, RENDERGROUP_BOTH)
                if IsValid(Mdl) then
                    Mdl:SetNoDraw(true)
                    if Scale and Scale ~= 1 then Mdl:SetModelScale(Scale, 0) end
                    Mdl:SetSequence(0) -- базовая секвенция (для рагдолла - поза)
                    -- LOD 0: на дистанции движок сам переключает модель на
                    -- упрощённый (вплоть до пустого) LOD - модель «исчезает»
                    -- без единой ошибки в консоли
                    pcall(function() Mdl:SetLOD(0) end)
                    ModelCache[Path] = Mdl
                end
            end
            -- bounds нулевые, пока модель грузится - пересчитываем до первого успеха
            if IsValid(Mdl) then
                local B = ModelBounds[Path]
                if not B or (B[2] - B[1]) < 1 then
                    local Mn, Mx = Mdl:OBBMins(), Mdl:OBBMaxs()
                    ModelBounds[Path] = { Mn.z, Mx.z }
                    -- модель догрузилась: раздуваем render bounds по реальному OBB,
                    -- иначе frustum-куллинг режет её на границе кадра и за порталом
                    local Pad = 64 + math.max(math.abs(Mn.x), math.abs(Mx.x), math.abs(Mn.y), math.abs(Mx.y)) * 0.5
                    pcall(function() Mdl:SetRenderBounds(Vector(Mn.x - Pad, Mn.y - Pad, Mn.z - Pad), Vector(Mx.x + Pad, Mx.y + Pad, Mx.z + Pad)) end)
                    pcall(function() Mdl:SetLOD(0) end)
                end
            end
            return Mdl
        end

        -- расстояние от origin модели до самой нижней точки (посадка ровно на пол)
        local ModelFloorZ = function(Path, Scale, FloorZ)
            local B = ModelBounds[Path]
            local Bottom = B and B[1] or 0 -- OBBMins.z относительно origin
            return FloorZ - Bottom * (Scale or 1)
        end

        -- случайный ЯРКИЙ (полностью насыщенный) цвет per-сущности при спавне
        local BrightColor = function(Seed)
            local H = Hash(Seed * 1.7, 3) * 6
            local X = 1 - math.abs(H % 2 - 1)
            local r, g, b
            if H < 1 then r, g, b = 1, X, 0
            elseif H < 2 then r, g, b = X, 1, 0
            elseif H < 3 then r, g, b = 0, 1, X
            elseif H < 4 then r, g, b = 0, X, 1
            elseif H < 5 then r, g, b = X, 0, 1
            else r, g, b = 1, 0, X end
            return Vector(r, g, b)
        end

        local HasModel = function(Type)
            return UseModels and MODEL_DEFS[Type] ~= nil
        end

        -- ----------------------------------------------------------------------
        -- Прогрев 3D-моделей заранее (по одной на тик): первое появление сущности
        -- не фризит игру синхронной загрузкой mdl - модель уже в кэше.
        -- ----------------------------------------------------------------------
        -- do-блок освобождает локальные слоты после регистрации хука
        do
            local PrewarmDone = false
            hook.Add("Think", "gmm_Maze_Prewarm", function()
                if PrewarmDone or not GMM.Maze.Active then return end
                PrewarmDone = true
                local List = {}
                for _, MD in pairs(MODEL_DEFS) do List[#List + 1] = MD end
                local Idx = 0
                timer.Create("GMM_Maze_PrewarmStep", 0.12, #List, function()
                    Idx = Idx + 1
                    local MD = List[Idx]
                    if MD then GetModel(MD.Path, MD.Scale) end
                end)
            end)
        end

        -- ----------------------------------------------------------------------
        -- Рендер списка моделей внутри cam.Start3D. Выполняется через pcall:
        -- ошибка одной модели не должна убивать кадр, а cam.End3D вызывается
        -- ГАРАНТИРОВАННО после блока (иначе "Detected missing cam.End3D call").
        -- ----------------------------------------------------------------------
        local Models3DList  = {}
        local Models3DError = nil

        local RenderModelList = function(Now)
            local M = GMM.Maze.Current
            local GlitchK = GMM.Maze.Intensity
            local DbgOn = (GMM.Maze.ModelDebugLeft or 0) > 0
            local Dbg = GMM.Maze.ModelDebugOut or {}
            local ColWm = ScreenW / RayCount
            for idx = 1, #Models3DList do
                local It  = Models3DList[idx]
                if DbgOn then
                    if (It.Ghost or 0) == 0 then GMM.Maze.MDRealTotal = (GMM.Maze.MDRealTotal or 0) + 1
                    else GMM.Maze.MDGhostTotal = (GMM.Maze.MDGhostTotal or 0) + 1 end
                end
                local dx  = It.X - ViewX
                local dy  = It.Y - ViewY
                local Fwd = dx * ViewCos + dy * ViewSin
                if Fwd > 2 and Fwd < TraceDistance then
                    local Dist = math.sqrt(dx * dx + dy * dy)
                    if Dist > 1 then
                        -- окклюзия: 3 пробы (центр + боковые), чтобы модель не
                        -- пропадала вблизи и под углом; призрак - только в проёме
                        local GhostLink = It.Ghost or 0

                        -- ==============================================================
                        -- ГЛАВНАЯ ПРИЧИНА «ПРЕДМЕТЫ НЕ ВИДНЫ СКВОЗЬ ПОРТАЛ» И
                        -- «ФАНТОМ СТОИТ ПЕРЕДО МНОЙ, А НЕ В ПОРТАЛЕ».
                        -- ==============================================================
                        -- Колонка для проверки считалась по SIN-проекции:
                        --     (Perp / Dist) * FocalPixels
                        -- а стены и порталы рейкаст рисует по настоящим лучам, то есть
                        -- по TAN-проекции. Спрайты в DrawSprite давно считают правильно:
                        --     SX = ScreenW*0.5 + (Right / Forward) * FocalPixels
                        --     CenterCi = math.floor(SX / ColW) + 1
                        -- для tan(θ) > sin(θ) при любом θ > 0, и расхождение растёт к
                        -- краям экрана. Отсюда ОБА симптома сразу:
                        --   1) портал реально в колонке C_tan, а проверка смотрела в
                        --      C_sin (ближе к центру) и не находила там узла ->
                        --      предмет/модель СКВОЗЬ ПОРТАЛ НЕ РИСОВАЛИСЬ;
                        --   2) наоборот, в C_sin случайно оказывался ДРУГОЙ узел ->
                        --      фантом рисовался там, где портала нет, то есть
                        --      «прямо перед игроком» (движок рисует модель по tan,
                        --      а решение принималось по sin).
                        -- Теперь формула ИДЕНТИЧНА спрайтовой - решение и положение
                        -- на экране больше не могут разойтись.
                        -- ==============================================================
                        local PerpC  = dx * ViewSin - dy * ViewCos
                        local SXC    = ScreenW * 0.5 + (PerpC / Fwd) * FocalPixels
                        local CenterCi = math.floor(SXC / ColWm) + 1

                        local Visible = false
                        if GhostLink > 0 then
                            -- ==============================================
                            -- ПРАВИЛЬНАЯ ПРОВЕРКА ФАНТОМА: ЛУЧ К ВИРТУАЛЬНОМУ ОБРАЗУ.
                            -- ==============================================
                            -- Предыдущая версия проверяла ПРОЛЁТ ЭКРАННЫХ КОЛОНОК
                            -- (LinkID/LinkPasses) и больше ничего. Это чинило
                            -- «вблизи не вижу», но делало проверку слишком мягкой:
                            -- раз колонка смотрит сквозь узел, образ рисовался
                            -- ВСЕГДА - в том числе когда настоящая сущность за
                            -- стеной или за другим порталом. Отсюда «в портале
                            -- видно все сущности сразу».
                            --
                            -- Теперь - физически корректный тест: луч из глаза
                            -- НАПРАВЛЕНИЮ К ВИРТУАЛЬНОМУ ОБРАЗУ с Solid = false.
                            -- Образ построен зеркально относительно плоскости
                            -- портала, поэтому такой луч по построению проходит
                            -- сквозь СВОЙ узел и после PortalTransform попадает
                            -- в настоящую сущность. Требуются оба условия:
                            --   * луч дошёл до образа (не упёрся в стену раньше)
                            --   * в PassBuf есть ИМЕННО ЭТОТ узел.
                            -- Значит: стена между тобой и образом -> не видно;
                            -- другой портал на пути -> не видно; вложенность
                            -- больше 3 -> луч упрётся в глухую грань -> не видно.
                            --
                            -- ЭКРАННЫЕ КОЛОНКИ ОСТАВЛЕНЫ только как дешёвый
                            -- префильтр: если образ целиком за пределами экрана,
                            -- луч не гоняется вообще (иначе 97 фантомов x CastRay
                            -- каждый кадр).
                            -- ==============================================
                            local RadW   = 44 * (It.MD.Scale or 1)
                            local HalfPx = (RadW / math.max(Fwd, 1)) * FocalPixels
                            local Ci0 = math.floor((SXC - HalfPx) / ColWm) + 1
                            local Ci1 = math.floor((SXC + HalfPx) / ColWm) + 1
                            if Ci0 < 1 then Ci0 = 1 end
                            if Ci1 > RayCount then Ci1 = RayCount end
                            if Ci1 >= Ci0 then
                                -- буфер проходов - поле таблицы, не local:
                                -- экономим слоты клиентского IIFE (лимит 200)
                                local PB = GMM.Maze.__GhostPass
                                if PB == nil then
                                    PB = { n = 0 }
                                    GMM.Maze.__GhostPass = PB
                                end
                                local GHit = GMM.Maze.CastRay(M, ViewX, ViewY,
                                        dx / Dist, dy / Dist, nil, false, PB, nil)
                                if GHit >= Dist - 24 then
                                    for k = 1, PB.n do
                                        if PB[k * 2] == GhostLink then
                                            Visible = true
                                            break
                                        end
                                    end
                                end
                            end
                        else
                            -- РЕАЛЬНЫЙ образ: настоящая окклюзия стенами (3 пробы),
                            -- как и было - она стреляет в реальную позицию модели
                            local ppx, ppy = -dy / Dist, dx / Dist
                            for s = -1, 1 do
                                local ox = dx + ppx * s * 16
                                local oy = dy + ppy * s * 16
                                local od = math.sqrt(ox * ox + oy * oy)
                                if od > 1 and GMM.Maze.CastRay(M, ViewX, ViewY, ox / od, oy / od, nil, true) >= od - 16 then
                                    Visible = true break
                                end
                            end
                        end
                        if DbgOn then
                            if GhostLink == 0 then
                                -- РЕАЛЬНАЯ модель: логируем все (их мало)
                                if #Dbg < 20 then
                                    local DMdl = GetModel(It.MD.Path, It.MD.Scale)
                                    local RayC = -1
                                    if Dist > 1 then RayC = GMM.Maze.CastRay(M, ViewX, ViewY, dx / Dist, dy / Dist, nil, true) end
                                    Dbg[#Dbg + 1] = string.format("REAL #%d %s fwd=%.0f dist=%.0f ray=%.0f need>=%.0f vis=%s mdl=%s fade=%.2f",
                                            idx, It.MD.Path, Fwd, Dist, RayC, Dist - 16, tostring(Visible), tostring(IsValid(DMdl)), It.Fade or -1)
                                end
                            elseif (GMM.Maze.MDGhostLogged or 0) < 3 then
                                -- ФАНТОМ: почему невидим (LinkID против GhostLink)
                                GMM.Maze.MDGhostLogged = (GMM.Maze.MDGhostLogged or 0) + 1
                                Dbg[#Dbg + 1] = string.format("GHOST #%d gh=%d fwd=%.0f CenterCi=%s LinkID=%s vis=%s",
                                        idx, GhostLink, Fwd, tostring(CenterCi), tostring(LinkID[CenterCi]), tostring(Visible))
                            end
                        end
                        -- ОТЛАДКА: в debug-кадре принудительно рисуем ВСЕ реальные
                        -- модели (фантомы не трогаем - у них своя проверка LinkID).
                        -- Диагноз по результату однозначный:
                        --   пиксели ПОЯВИЛИСЬ -> резала софтверная окклюзия (CastRay);
                        --   пикселей НЕТ      -> дело в камере/состоянии рендера.
                        if DbgOn and GhostLink == 0 and GMM.Maze.ModelDebugForce == true then
                            Visible = true
                            -- ВАЖНО: force обходит не только окклюзию, но и Fade.
                            -- Иначе модель, закрытая стеной, рисуется с blend=0.03
                            -- (Fade ещё не вырос) и её ВСЁ РАВНО не видно - диагностика
                            -- получается лживой: «DRAW есть, пикселей нет».
                            It.Fade = 1
                            Dbg[#Dbg + 1] = string.format("REAL #%d FORCE-VISIBLE (FADE RAISED TO 1)", idx)
                        end
                        if Visible then
                            local MD  = It.MD
                            local Mdl = GetModel(MD.Path, MD.Scale)
                            if IsValid(Mdl) then
                                local SeedId = It.ID or idx
                                local Bob, PitchS, RollS = 0, 0, 0
                                if MD.Ragdoll then
                                    -- walk при движении, idle когда стоит (плеерский набор)
                                    local Anim = ModelAnimSeq[MD.Path]
                                    if Anim == nil then
                                        local Find = function(Names)
                                            for _, Nm in ipairs(Names) do
                                                local S = Mdl:LookupSequence(Nm)
                                                if S >= 0 then return S end
                                            end
                                            return -1
                                        end
                                        local Walk = Find({ "walk_all", "run_all", "walk", "run", "walk_unarmed", "run_unarmed", "walk_all_holdgun", "walk_holding", "walk_calm", "walkAngry" })
                                        local Idle = Find({ "idle_all", "idle", "idle_unarmed", "idle_all_01", "idle_all_02", "idle_subtle", "idle_calm", "idleAngry", "idle1", "idle2" })
                                        if Walk < 0 then Walk = 0 end
                                        if Idle < 0 then Idle = Walk end
                                        Anim = { walk = Walk, idle = Idle }
                                        ModelAnimSeq[MD.Path] = Anim
                                    end
                                    local Moving = It.Moving
                                    Mdl:SetSequence(Moving and Anim.walk or Anim.idle)
                                    Mdl:SetCycle((Now * (Moving and 0.9 or 0.4) + SeedId * 0.13) % 1)
                                    -- Павел в гневе (преследует) -> skin 2
                                    if MD.AngrySkin then
                                        Mdl:SetSkin((It.State == 1) and MD.AngrySkin or 0)
                                    end
                                else
                                    -- обычная анимированная модель: крутим секвенцию
                                    Mdl:SetCycle((Now * 0.9 + It.X * 0.01) % 1)
                                    if (MD.BobAmp or 0) > 0 then
                                        Bob = math.sin(Now * 1.7 + It.X * 0.04) * MD.BobAmp
                                    end
                                end

                                -- глитч-искажения: размер пульсирует, редкие вспышки
                                -- роста, дёрганье позиции; всё растёт с глючностью
                                local ScaleMul = 1]==]