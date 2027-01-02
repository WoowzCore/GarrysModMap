return [==[-- ######################################################################
-- GMM / maze.lua
-- ######################################################################
--
-- ЕДИНЫЙ МОДУЛЬ: LEVEL0 LIMBO (допуск) + DARKMAZE (скриптовый лабиринт).
-- Файл собран автоматически из map_never_see.lua инструментом
-- tools/build_maze_lua.js. Логика перенесена ПОЛНОСТЬЮ, без сокращений
-- и без плейсхолдеров; секции размечены маркерами -- >>>> [SECTION:*] >>>>
--
-- Подключение (shared, из бутстрапа аддона):
--     if SERVER then AddCSLuaFile("gmm/maze.lua") end
--     include("gmm/maze.lua")
--
-- Синтаксис: ТОЛЬКО чистый Lua 5.1 / LuaJIT (~=, and, or, not, --).
-- Никаких C-style операторов в файле нет и быть не должно.
--
-- ВАЖНО (лимиты LuaJIT, описаны в секции MAZE_DOC):
--   * ~200 локалов на функцию/чанк, ~60 upvalues на замыкание;
--   * клиент ЦЕЛИКОМ живёт в IIFE и уже близок к лимиту локалов,
--     поэтому НИЖЕ и ВЫШЕ секций не объявлено ни одного нового local -
--     защита от повторного include и хвостовое API работают только
--     через поля GMM.Maze.*.
-- ######################################################################

-- ----------------------------------------------------------------------
-- GMM / maze.lua / API SUMMARY (MULTIPLAYER + ANOMALY HOTFIX)
-- GMM.Maze.MarkExplored(CX, CY) - помечает клетку и ставит её в очередь синхронизации.
-- GMM.Maze.FlushExplored() - отправляет накопленное изучение на сервер.
-- GMM.Maze.RequestExplored() - запрашивает общий снимок изучения у сервера.
-- GMM.Maze.VoidGIntensity(M, Intensity, Dt) - накопление безумия рядом с VOID-G.
-- GMM.Maze.InterpolateEnt(E, M, Dt) - интерполяция энтити без прыжков через тор.
-- GMM.Maze.NearestImageDist(M, X, Y) - ближайший образ объекта через тор/порталы.
-- GMM.Maze.AITick() - серверный ИИ, зрение через порталы и валидация подбора.
-- GMM.Maze.Regenerate(Seed) - перегенерация лабиринта и общего прогресса.
-- GMM.Maze.TriggerPortalInversion(LinkIndex) - toggle-инверсия рендера и музыки (только effect-портал).
-- GMM.Maze.UpdateInvertedMusic(Now, BaseVolume) - замедление музыки ×0.75 в инверсии без seek.
-- GMM.Maze.SuspendInvertedMusic() - снять замедление, когда музыка не должна играть.
-- GMM.Maze.PlayerSpriteHeight / PlayerSpriteWidth - ростовка биллборда игрока (= EyeHeight).
-- GMM.Maze.GoluCalmRadius / GoluCalmRate - малый радиус и сила успокоения GOLU.
-- GMM.Maze.VoidGRadius - малый радиус безумия VOID-G.
-- GMM.Maze.PlayerSpritePath - путь к текстуре игрока (materials/.../darkmaze/player).
-- GMM.Maze.PlayerSprite - материал биллборда игрока, nil если текстуры нет.
-- GMM.Maze.PlayerTint(Ply) - уникальный стабильный multiply-цвет игрока.
-- GMM.Maze.BuildCeilingMap() - карта комнат для завышенного потолка.
-- GMM.Maze.RoomCeilingHeight(M, WX, WY) - высота потолка в мировой точке (комната/коридор).
-- GMM.Maze.GetSectorColor(M, Index) - RGB стены 16x16 сектора (512x512).
-- GMM.Maze.GetSectorMusicSpeed(M, Index) / GetMusicSpeed(M) - скорость музыки
--   0.75..1.25 для 16x16 сектора (512x512), задаётся сидом при генерации.
-- GMM.Maze.DrawSpawnMarks() - красный крест спавна в мире.
-- GMM.Maze.DrawShowroom() - комната экспонатов, включая спрайт игрока.
-- GMM.Maze.DrawScene() - рейкаст-сцена, спрайты энтити и удалённых игроков.
-- GMM.Maze.DrawFullMap(Now) - полная карта и метки игроков.
-- ----------------------------------------------------------------------

GMM      = GMM or {}
GMM.Maze = GMM.Maze or {}

-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- LEVEL0 LIMBO - система допуска (экран "ДОСТУП ЗАПРЕЩЁН" + кик)
-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- >>>> [SECTION:LIMBO] >>>>
-- ######################################################################
-- LEVEL0 LIMBO (система допуска): объединено с лабиринтом в одном файле.
-- (AddCSLuaFile вызывается в бутстрапе аддона, здесь не нужен)
-- Неавторизованный игрок (нет gmm/golu_terminal_verdict.dat / Level0Completed)
-- получает экран "ДОСТУП ЗАПРЕЩЁН" и кик; лабиринт в это время не мешает.
-- ######################################################################

local CustomFontName    = "BloodRaw"
local MusicFilePath     = "sound/woowz11/music/ManiyaVelichiaGOLUFUNNY.wav"
local NetStatusString   = "GMM_Limbo_SecurityReport"
local CountdownDuration = 10
local FreezeDuration    = 2.5

if SERVER then
    util.AddNetworkString(NetStatusString)

    local UnauthorizedPlayers = {}

    local EnforceLimboState = function(Ply)
        if not IsValid(Ply) then return end

        Ply:StripWeapons()
        Ply:StripAmmo()

        Ply:Spectate(OBS_MODE_NONE)
        Ply:SetMoveType(MOVETYPE_NONE)
        Ply:SetNotSolid(true)
        Ply:SetNoDraw(true)
        Ply:GodEnable()
        Ply:Freeze(true)
    end

    net.Receive(NetStatusString, function(Len, Ply)
        if not IsValid(Ply) then return end

        local IsAuthorized = net.ReadBool()
        if not IsAuthorized then
            UnauthorizedPlayers[Ply] = true
            EnforceLimboState(Ply)

            local TimerID = "GMM_KickTimer_" .. Ply:SteamID64()
            local ServerTimeout = CountdownDuration + FreezeDuration + 0.5
            timer.Create(TimerID, ServerTimeout, 1, function()
                if IsValid(Ply) then
                    Ply:Kick("СВЯЗЬ РАЗОРВАНА: ВЫ НЕ ИМЕЕТЕ ПРАВА ЗДЕСЬ НАХОДИТЬСЯ.")
                end
            end)
        end
    end)

    hook.Add("PlayerDisconnected", "gmm_Limbo_Cleanup", function(Ply)
        UnauthorizedPlayers[Ply] = nil
        timer.Remove("GMM_KickTimer_" .. Ply:SteamID64())
    end)

    hook.Add("PlayerLoadout", "gmm_Level0_BlockLoadout", function(Ply)
        return true
    end)

    local DisallowSpawn = function(Ply) return false end
    hook.Add("PlayerSpawnProp", "gmm_BlockProps", DisallowSpawn)
    hook.Add("PlayerSpawnSENT", "gmm_BlockSENT", DisallowSpawn)
    hook.Add("PlayerSpawnSWEP", "gmm_BlockSWEP", DisallowSpawn)
    hook.Add("PlayerSpawnNPC", "gmm_BlockNPC", DisallowSpawn)
    hook.Add("PlayerSpawnVehicle", "gmm_BlockVehicles", DisallowSpawn)
    hook.Add("PlayerSpawnRagdoll", "gmm_BlockRagdolls", DisallowSpawn)
    hook.Add("PlayerSpawnEffect", "gmm_BlockEffects", DisallowSpawn)
    hook.Add("CanDrive", "gmm_BlockDrive", DisallowSpawn)
    hook.Add("CanProperty", "gmm_BlockProperty", DisallowSpawn)
    hook.Add("PlayerDeathThink", "gmm_Limbo_BlockRespawn", DisallowSpawn)
    hook.Add("PlayerCanPickupWeapon", "gmm_Limbo_BlockPickupWeapon", DisallowSpawn)
    hook.Add("PlayerCanPickupItem", "gmm_Limbo_BlockPickupItem", DisallowSpawn)
    hook.Add("PlayerUse", "gmm_Limbo_BlockUse", DisallowSpawn)
    hook.Add("CanPlayerSuicide", "gmm_Limbo_BlockSuicide", DisallowSpawn)
    hook.Add("PlayerNoClip", "gmm_Limbo_BlockNoclip", DisallowSpawn)

    hook.Add("StartCommand", "gmm_Limbo_ServerInputClear", function(Ply, Cmd)
        if not UnauthorizedPlayers[Ply] then return end
        Cmd:ClearMovement()
        Cmd:ClearButtons()
    end)

    hook.Add("PlayerSpawn", "gmm_Limbo_SpawnSuppress", function(Ply)
        if not UnauthorizedPlayers[Ply] then return end
        EnforceLimboState(Ply)
    end)
end

if CLIENT then
    GMM       = GMM or {}
    GMM.Limbo = GMM.Limbo or {}

    local IsRestricted = false
    local WarningStartTime = 0
    local NextSoundTime = 0
    local HorrorMusicChannel = nil
    local MusicInitialized = false
    local IsCrashFrozen = false
    local FreezeStartTime = 0
    local FreezeAudioPos = 0
    local NextAudioLoopTime = 0

    -- состояние допуска Level0: вердикт выносится СТРОГО функцией
    -- GMM_C.Func.Level0Completed(), до её готовности решение не принимается
    local IsAuthorized = false   -- итоговый вердикт (true = доступ есть)
    local AuthDecided  = false   -- вердикт уже вынесен (повторно не решаем)
    local AuthTries    = 0       -- сколько опросов сделано
    local AuthMaxTries = 200     -- 200 * 0.1 с = 20 с ожидания загрузки бутстрапа

    surface.CreateFont("GMM_Horror_Huge", {
        font = CustomFontName,
        size = 56,
        weight = 1000,
        scanlines = 3,
        antialias = true,
        extended = true
    })

    surface.CreateFont("GMM_Horror_Medium", {
        font = CustomFontName,
        size = 25,
        weight = 800,
        antialias = true,
        extended = true
    })

    surface.CreateFont("GMM_Horror_Small", {
        font = CustomFontName,
        size = 18,
        weight = 600,
        antialias = true,
        extended = true
    })

    surface.CreateFont("GMM_Horror_Glitch", {
        font = CustomFontName,
        size = 48,
        weight = 900,
        antialias = true,
        extended = true
    })

    local GlitchPhrases = {
        "НЕ СМОТРИ",
        "ТЫ ЗДЕСЬ НЕВАЛИДНЫЙ",
        "ОНО ЧУЕТ ТВОЙ ПОРЯДОК",
        "ТЕБЕ НЕ СТОЯЛО СЮДА ВХОДИТЬ ТАК РАНО",
        "ПУСТОТА ЗАБЕРЁТ НЕ ТОЛЬКО ТВОЁ ТЕЛО",
        "ОШИБКА 0x0F000000: СУБЪЕКТ ОБРЕЧЁН",
        "ВЫХОДИ",
        "ЗАКРЫВАЙ",
        "ОНО УЖЕ ТУТ",
        "ТВОЙ РАЗУМ УГАСАЕТ",
        "НЕ ДЫШИ"
    }

    local NoiseSymbols = { "#", "!", "§", "%", "Ø", "†", "Ж", "Щ", "?", "/", "0", "1", "X", "☠" }

    -- GOLUFUNNY играет ТОЛЬКО здесь - в ветке "регистрация не пройдена"
    -- (VerifyAuthorization). Больше нигде в файле он не запускается.
    local StartHorrorMusic = function()
        if MusicInitialized then return end
        MusicInitialized = true

        sound.PlayFile(MusicFilePath, "noblock", function(Channel, ErrorID, ErrorName)
            if IsValid(Channel) then
                HorrorMusicChannel = Channel
                Channel:EnableLooping(true)
                Channel:SetVolume(0.3)
                Channel:SetPlaybackRate(0.5)
                Channel:Play()
            end
        end)
    end

    -- Лабиринт принудительно глушит HorrorMusic при активации: GOLUFUNNY мог
    -- завестись таймером (0.2/0.5с) раньше, чем пришёл сид лабиринта
    local UpdateHorrorMusic = function(ProgressFraction)
        if IsValid(HorrorMusicChannel) then
            local CurrentRate = Lerp(ProgressFraction ^ 1.4, 0.5, 2.0)
            local CurrentVolume = Lerp(ProgressFraction, 0.3, 1.0)

            HorrorMusicChannel:SetPlaybackRate(CurrentRate)
            HorrorMusicChannel:SetVolume(CurrentVolume)
        end
    end

    hook.Add("Think", "gmm_Limbo_AudioCrashStutter", function()
        if not IsCrashFrozen or not IsValid(HorrorMusicChannel) then return end

        local RealCurrentTime = SysTime()
        if RealCurrentTime >= NextAudioLoopTime then
            HorrorMusicChannel:SetTime(FreezeAudioPos)
            NextAudioLoopTime = RealCurrentTime + 0.045
        end
    end)

    local GenerateCorruptedText = function(BaseText, Intensity)
        local Result = ""
        local TextLen = string.len(BaseText)
        for i = 1, TextLen do
            local Char = string.sub(BaseText, i, i)
            if math.random(1, 100) <= Intensity and Char ~= " " then
                Result = Result .. NoiseSymbols[math.random(1, #NoiseSymbols)]
            else
                Result = Result .. Char
            end
        end
        return Result
    end

    local DrawGlitchText = function(Text, FontName, CenterX, CenterY, AlignX, AlignY, ShakeStrength)
        local OffX = math.random(-ShakeStrength, ShakeStrength)
        local OffY = math.random(-ShakeStrength, ShakeStrength)

        draw.SimpleText(Text, FontName, CenterX + OffX + 3, CenterY + OffY, Color(255, 0, 30, 220), AlignX, AlignY)
        draw.SimpleText(Text, FontName, CenterX + OffX - 3, CenterY + OffY, Color(255, 200, 0, 140), AlignX, AlignY)
        draw.SimpleText(Text, FontName, CenterX + OffX, CenterY + OffY, Color(240, 240, 240, 255), AlignX, AlignY)
    end

    -- ==================================================================
    -- ДОПУСК LEVEL0: СТРОГО по GMM_C.Func.Level0Completed()
    -- ==================================================================
    -- Функция определена в lua/gmm/bootstrap_client.lua (КЛИЕНТСКИЙ namespace
    -- GMM_C, а НЕ shared-таблица GMM):
    --
    --   GMM_C.Func.Level0Completed = function()
    --       return GMM_C.Func.CoreCompleted()
    --          and file.Exists("gmm/golu_terminal_verdict.dat", "DATA")
    --   end
    --   GMM_C.Func.CoreCompleted = function()
    --       return GMM_C.Func.MazeCompleted() and GMM_C.CoreTab.IsCompleted()
    --   end
    --   GMM_C.Func.MazeCompleted = function()
    --       return file.Exists("gmm/golu_labyrinth_seal.dat", "DATA")
    --   end
    --   GMM_C.CoreTab.IsCompleted = function()          -- utilities_core.lua
    --       return ArgState.Unlocked >= #Pages
    --   end
    --
    -- ИТОГОВОЕ УСЛОВИЕ ДОПУСКА (все три файла/состояния обязательны):
    --   gmm/golu_labyrinth_seal.dat (лабиринт CORE пройден)
    --   AND ArgState.Unlocked >= #Pages (все страницы CORE-терминала открыты)
    --   AND gmm/golu_terminal_verdict.dat (терминал Level0 пройден)
    --
    -- ПОРЯДОК ЗАГРУЗКИ (lua/gmm/bootstrap.lua):
    --   GMM = {} -> shared/convars, playermodels, graphic_zones
    --   -> shared/map_never_see.lua (ЭТОТ ФАЙЛ)
    --   -> CLIENT: bootstrap_client.lua  <- GMM_C и Level0Completed появляются ЗДЕСЬ
    --   -> shared/other.lua
    -- То есть в момент include нашего файла GMM_C ещё НЕ существует.
    -- Старый код проверял GMM.Func.Level0Completed (такой функции в shared-таблице
    -- нет вообще), всегда проваливался в file.Exists("gmm/golu_terminal_verdict.dat")
    -- и решал судьбу игрока по ОДНОМУ файлу из трёх. Теперь вердикт выносится
    -- только самой функцией, а до её готовности идёт опрос (игрок не кикается).
    -- ==================================================================
    GMM.Limbo = GMM.Limbo or {}

    -- возвращает саму функцию допуска или nil, если она/её зависимости ещё не
    -- загружены (проверяем всю цепочку: иначе CoreCompleted упадёт на CoreTab)
    GMM.Limbo.ResolveLevel0Func = function()
        if GMM_C ~= nil and GMM_C.Func ~= nil and GMM_C.Func.Level0Completed ~= nil
                and GMM_C.Func.CoreCompleted ~= nil and GMM_C.Func.MazeCompleted ~= nil
                and GMM_C.CoreTab ~= nil and GMM_C.CoreTab.IsCompleted ~= nil then
            return GMM_C.Func.Level0Completed
        end

        -- страховка на случай, если бутстрап когда-нибудь зеркалит GMM_C в GMM
        if GMM ~= nil and GMM.Func ~= nil and GMM.Func.Level0Completed ~= nil then
            return GMM.Func.Level0Completed
        end

        return nil
    end

    -- true/false = вердикт, nil = «функция ещё не готова» (это НЕ «нет доступа»)
    GMM.Limbo.HasLevel0Access = function()
        local Fn = GMM.Limbo.ResolveLevel0Func()
        if Fn == nil then
            GMM.Limbo.LastAccessError = "Level0Completed/CoreTab ещё не загружены"
            return nil
        end

        local Ok, Res = pcall(Fn)
        if not Ok then
            GMM.Limbo.LastAccessError = tostring(Res)
            return nil
        end

        GMM.Limbo.LastAccessError = nil
        return Res and true or false
    end

    -- публичный предикат для остальных секций файла (музыка лабиринта и т.д.)
    GMM.Limbo.IsAuthorized = function()
        return IsAuthorized == true
    end

    local ApplyAuthorization = function(HasCompleted)
        IsAuthorized = HasCompleted and true or false
        AuthDecided  = true

        if not HasCompleted then
            GMM.Limbo.Restricted = true
            IsRestricted = true
            WarningStartTime = CurTime()
            StartHorrorMusic()

            net.Start(NetStatusString)
            net.WriteBool(false)
            net.SendToServer()
        else
            GMM.Limbo.Restricted = false
            IsRestricted = false
            net.Start(NetStatusString)
            net.WriteBool(true)
            net.SendToServer()
        end
    end

    -- один опрос; возвращает true, если вердикт вынесен
    local VerifyAuthorization = function()
        if AuthDecided then return true end

        AuthTries = AuthTries + 1

        local Res = GMM.Limbo.HasLevel0Access()
        if Res == nil then
            -- функция ещё не готова: НЕ ограничиваем и НЕ кикаем, ждём следующий тик
            if AuthTries == 1 or AuthTries % 25 == 0 then
                print("[GMM] [LIMBO] LEVEL0COMPLETED NOT READY (ATTEMPT " .. tostring(AuthTries)
                        .. "): " .. tostring(GMM.Limbo.LastAccessError))
            end
            return false
        end

        -- диагностика вердикта (pcall: печать НИКОГДА не должна сорвать допуск)
        local CorePages = "?"
        pcall(function()
            if GMM_C ~= nil and GMM_C.CoreTab ~= nil and GMM_C.CoreTab.IsCompleted ~= nil then
                CorePages = tostring(GMM_C.CoreTab.IsCompleted())
            end
        end)
        print("[GMM][LIMBO] GMM_C.Func.Level0Completed() = " .. tostring(Res)
                .. " (exit_pass=" .. tostring(file.Exists("gmm/golu_labyrinth_seal.dat", "DATA"))
                .. ", core_pages_completed=" .. CorePages
                .. ", terminal=" .. tostring(file.Exists("gmm/golu_terminal_verdict.dat", "DATA")) .. ")")

        ApplyAuthorization(Res)
        return true
    end

    hook.Add("InitPostEntity", "gmm_Limbo_CheckAuthOnInit", function()
        timer.Simple(0.5, function()
            VerifyAuthorization()
        end)
    end)

    -- опрос каждые 0.1 с до первого валидного вердикта (не более 200 попыток = 20 с).
    -- Раньше решение принималось одним timer.Simple(0.2) - если клиентский
    -- бутстрап ещё не отработал, вердикт выносился по file.Exists-фолбэку.
    timer.Create("GMM_Limbo_AuthPoll", 0.1, AuthMaxTries, function()
        if VerifyAuthorization() then
            timer.Remove("GMM_Limbo_AuthPoll")
            return
        end

        if AuthTries >= AuthMaxTries then
            timer.Remove("GMM_Limbo_AuthPoll")
            print("[GMM] [LIMBO] FATAL: GMM_C.FUNC.LEVEL0COMPLETED NEVER APPEARED AFTER "
                    .. tostring(AuthMaxTries * 0.1) .. " SECONDS. CHECK INCLUDE ORDER IN "
                    .. "LUA/GMM/BOOTSTRAP.LUA (BOOTSTRAP_CLIENT.LUA MUST LOAD). "
                    .. "LAST ERROR: " .. tostring(GMM.Limbo.LastAccessError))
            -- допуск СТРОГО по функции: нет функции -> нет допуска
            ApplyAuthorization(false)
        end
    end)

    -- ==================================================================
    -- БЛОКИРОВКИ УПРАВЛЕНИЯ И КАМЕРЫ
    -- ==================================================================
    hook.Add("CreateMove", "gmm_Limbo_ClientBlockMove", function(Cmd)
        if not IsRestricted then return end

        Cmd:ClearMovement()
        Cmd:ClearButtons()
        Cmd:SetViewAngles(Angle(0, 0, 0))
    end)

    hook.Add("PlayerBindPress", "gmm_Limbo_BlockBinds", function(Ply, Bind, Pressed)
        if not IsRestricted then return end

        return true
    end)

    -- Блокировка Q-меню (спавнменю) для всех
    hook.Add("SpawnMenuOpen", "gmm_Limbo_BlockSpawnMenu", function()
        return false
    end)

    -- Блокировка C-меню (контекстного меню) для всех
    hook.Add("ContextMenuOpen", "gmm_Limbo_BlockContextMenu", function()
        return false
    end)

    hook.Add("ScoreboardShow", "gmm_Limbo_BlockScoreboard", function()
        return false
    end)

    hook.Add("HUDShouldDraw", "gmm_Limbo_HideAllHUD", function(Name)
        if not IsRestricted then return end

        return false
    end)

    hook.Add("CalcView", "gmm_Limbo_VoidCamera", function(Ply, Origin, Angles, Fov)
        if not IsRestricted then return end

        -- Базовый вид движка/гамемода + смещение в пустоту.
        local Base = GAMEMODE:CalcView(Ply, Origin, Angles, Fov)

        if Base == nil then
            Base = { origin = Origin, angles = Angles, fov = Fov }
        end

        return {
            origin     = Vector(Base.origin or Origin) + Vector(0, 0, -16000),
            angles     = Angle(Base.angles or Angles),
            fov        = Base.fov or Fov,
            drawviewer = false
        }
    end)

    hook.Add("RenderScene", "gmm_Limbo_DisableWorldRendering", function(ViewOrigin, ViewAngles)
        if not IsRestricted then return end

        render.Clear(0, 0, 0, 255, true, true)
        return true
    end)

    -- ==================================================================
    -- ОТРИСОВКА ИНТЕРФЕЙСА И ДИНАМИЧЕСКИЙ ЗВУК
    -- ==================================================================
    hook.Add("DrawOverlay", "gmm_Limbo_HorrorWarningInterface", function()
        if not IsRestricted then return end

        local CurrentTime = CurTime()
        local Elapsed = CurrentTime - WarningStartTime
        local Progress = math.Clamp(Elapsed / CountdownDuration, 0, 1)
        local Remaining = math.max(0, CountdownDuration - Elapsed)

        -- Динамическая подстройка музыки
        UpdateHorrorMusic(Progress)

        local ScrW_Val = ScrW()
        local ScrH_Val = ScrH()
        local CenterX = ScrW_Val * 0.5
        local CenterY = ScrH_Val * 0.5

        -- голоса Павла убраны отовсюду: GOLUFUNNY играет без перебивок

        surface.SetDrawColor(0, 0, 0, 255)
        surface.DrawRect(0, 0, ScrW_Val, ScrH_Val)

        local PulseFrequency = Lerp(Progress, 3.5, 32)
        local PulseAlpha = math.abs(math.sin(CurrentTime * PulseFrequency)) * 110 + 35
        surface.SetDrawColor(200, 0, 0, PulseAlpha)
        surface.DrawOutlinedRect(0, 0, ScrW_Val, ScrH_Val, math.random(10, 24))

        surface.SetDrawColor(255, 0, 0, 14)
        for Y = 0, ScrH_Val, 4 do
            surface.DrawLine(0, Y, ScrW_Val, Y)
        end

        for i = 1, 200 do
            local NoiseX = math.random(0, ScrW_Val)
            local NoiseY = math.random(0, ScrH_Val)
            local NoiseSize = math.random(1, 4)
            local NoiseColor = math.random(1, 4) == 1 and Color(255, 30, 30, 180) or Color(200, 200, 200, 130)

            surface.SetDrawColor(NoiseColor)
            surface.DrawRect(NoiseX, NoiseY, NoiseSize, NoiseSize)
        end

        local ShakeIntensity = math.floor(Lerp(Progress, 2, 20))
        if math.random(1, 14) == 1 then
            ShakeIntensity = ShakeIntensity + 6
        end

        local EyeY = CenterY - 140
        local EyeBeatSpeed = Lerp(Progress, 5, 14)
        local EyeWidth = 140 + math.sin(CurrentTime * EyeBeatSpeed) * 16
        local EyeHeight = 48 + math.cos(CurrentTime * EyeBeatSpeed) * 10

        surface.SetDrawColor(200, 0, 0, 210)
        surface.DrawLine(CenterX - EyeWidth, EyeY, CenterX, EyeY - EyeHeight)
        surface.DrawLine(CenterX, EyeY - EyeHeight, CenterX + EyeWidth, EyeY)
        surface.DrawLine(CenterX - EyeWidth, EyeY, CenterX, EyeY + EyeHeight)
        surface.DrawLine(CenterX, EyeY + EyeHeight, CenterX + EyeWidth, EyeY)

        local PupilTremor = math.floor(Lerp(Progress, 3, 9))
        local PupilX = CenterX + math.random(-PupilTremor, PupilTremor)
        local PupilY = EyeY + math.random(-PupilTremor, PupilTremor)
        surface.SetDrawColor(255, 255, 255, 240)
        surface.DrawRect(PupilX - 8, PupilY - 8, 16, 16)
        surface.SetDrawColor(255, 0, 0, 255)
        surface.DrawRect(PupilX - 3, PupilY - 14, 6, 28)

        local HeaderCorruption = math.floor(Lerp(Progress, 10, 45))
        local HeaderText = GenerateCorruptedText("ДОСТУП ЗАПРЕЩЁН", HeaderCorruption)
        DrawGlitchText(HeaderText, "GMM_Horror_Huge", CenterX, CenterY - 30, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, ShakeIntensity)

        local SubTitle = "ОБЪЕКТ НЕ АВТОРИЗОВАН В РЕЕСТРЕ // КРИТИЧЕСКИЙ СБОЙ, НАЧАЛО НАБЛЮДЕНИЯ"
        if math.random(1, 16) == 1 then
            SubTitle = GenerateCorruptedText(SubTitle, 40)
        end
        draw.SimpleText(SubTitle, "GMM_Horror_Medium", CenterX, CenterY + 40, Color(220, 40, 40, 230), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

        local WhisperIndex = (math.floor(CurrentTime * 20) % #GlitchPhrases) + 1
        local WhisperText = GlitchPhrases[WhisperIndex]
        draw.SimpleText(WhisperText, "GMM_Horror_Small", CenterX, CenterY + 80, Color(170, 170, 170, 160), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

        local BoxW = 670
        local BoxH = 90
        local BoxX = CenterX - (BoxW * 0.5)
        local BoxY = CenterY + 120

        surface.SetDrawColor(35, 0, 0, 225)
        surface.DrawRect(BoxX, BoxY, BoxW, BoxH)
        surface.SetDrawColor(220, 0, 0, 255)
        surface.DrawOutlinedRect(BoxX, BoxY, BoxW, BoxH, 2)

        local Milliseconds = math.floor((Remaining % 1) * 100)
        local Seconds = math.floor(Remaining)
        local TimerDisplay = string.format("ИЗГНАНИЕ ЧЕРЕЗ: %02d.%02d", Seconds, Milliseconds)

        if Remaining <= 3.0 then
            DrawGlitchText(TimerDisplay, "GMM_Horror_Glitch", CenterX, BoxY + 45, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 7)
        else
            DrawGlitchText(TimerDisplay, "GMM_Horror_Glitch", CenterX, BoxY + 45, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER, 2)
        end

        if math.random(1, 40) == 1 then
            surface.SetDrawColor(255, 0, 0, 80)
            surface.DrawRect(0, 0, ScrW_Val, ScrH_Val)
        elseif math.random(1, 80) == 1 then
            surface.SetDrawColor(255, 255, 255, 140)
            surface.DrawRect(0, 0, ScrW_Val, ScrH_Val)
        end

        if Remaining <= 0 and not IsCrashFrozen then
            IsCrashFrozen = true
            FreezeStartTime = CurrentTime

            if IsValid(HorrorMusicChannel) then
                FreezeAudioPos = HorrorMusicChannel:GetTime()
                HorrorMusicChannel:SetPlaybackRate(1)
                HorrorMusicChannel:SetVolume(1)
            end

            local KickReason = "СВЯЗЬ РАЗОРВАНА: ВЫ НЕ ИМЕЕТЕ ПРАВА ЗДЕСЬ НАХОДИТЬСЯ."
            timer.Simple(FreezeDuration, function()
                if IsValid(HorrorMusicChannel) then
                    HorrorMusicChannel:Stop()
                end
                RunConsoleCommand("disconnect", KickReason)
            end)
        end

        if IsCrashFrozen then
            local FreezeElapsed = CurrentTime - FreezeStartTime

            local FogAlpha = math.Clamp(FreezeElapsed * 100, 0, 120)
            if FogAlpha == 120 then
                surface.SetDrawColor(255, 0, 0, 255)
                surface.DrawRect(0, 0, ScrW_Val, ScrH_Val)
            else
                surface.SetDrawColor(240, 240, 255, FogAlpha)
                surface.DrawRect(0, 0, ScrW_Val, ScrH_Val)

                surface.SetDrawColor(255, 255, 255, 200)
                surface.DrawRect(CenterX - 2, CenterY - 2, 4, 4)
            end
        end
    end)
end
-- <<<< [SECTION:LIMBO] <<<<

-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- DARKMAZE - описание архитектуры, namespace GMM.Maze, плейлист
-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- >>>> [SECTION:MAZE_DOC] >>>>
-- ######################################################################
-- DARKMAZE: скриптовый лабиринт
-- ######################################################################

--[[
    GMM Maze - полностью скриптовый лабиринт (без Hammer).

    Как работает:
      1. При загрузке карты сервер генерирует лабиринт со случайным сидом
         (детерминированный RNG Парка-Миллера: одинаковый сид = одинаковый лабиринт
         на сервере и на всех клиентах).
      2. Клиенты получают только сид (net "GMM_Maze_Init") и генерируют тот же
         лабиринт локально. Сид пишется слева сверху (BloodRaw).
      3. Мир не рисуется вообще: рендер - софтверный DDA-рейкаст по данным решётки
         (стены, пол, потолок, перспектива). Игроки живут в пустоте на z = -16000,
         карта в Hammer не нужна - подходит любая (хоть gm_construct).
      4. Движение: общий код коллизий (GMM.Maze.MoveStep) работает на сервере
         и в клиентском предсказании - управление без задержки.
      5. Лабиринт - ТОР: границы нет, край заворачивается на противоположную сторону.
      6. Неевклидовы узлы - бесшовные: лучи проходят сквозь них (поворачиваются и
         продолжают трассировку), поэтому за светящимся проходом виден реальный
         коридор. Игрок пересекает узел с сохранением боковой позиции.
         Вложенность see-through ограничена 3 узлами: четвёртый и глубже
         рисуются жёлтой светящейся гранью (портал за порталом). Каждая
         пройденная лучом грань портала светится золотом, оставаясь прозрачной.
      7. Другие игроки - тёмные силуэты с перекрытием стенами; красные глаза, если
         смотрят на тебя.
      8. Миникарта снизу справа: только где игрок БЫЛ (не то, что видел).
      9. Монстры (серверный ИИ, биллборды-материалы): Писечник, Зомби Павла ТВ,
         Крайбёрд, Сраный Спанч (жирает следы), Тень (движется когда не смотришь),
         GOLU (ивент-гигант). Объекты: ТВ со статикой, стул, лампа, bombbox.
     10. ИСПЫТАНИЕ "DARKMAZE": найти все детали (5 обычно, 15 на 512x512;
          15 типов), принести к Воротам -> доступ к WOOWZCORE (сервер пишет файл
         gmm/golu_darkmaze_gate.dat в DATA). У игрока здоровье; урон оставляет
         кровавые следы; смерть = телепорт в случайную точку.
     11. Чем дольше в лабиринте, тем сильнее распад: после ~6 минут стены
         переливаются глитчами, искажаются, пространство и небо плывут.
     12. Миникарта "heading-up": вращается карта, стрелка игрока всегда вверх.
     13. Объекты и часть монстров - настоящие 3D-модели (cam.Start3D), глючные
         сущности (GOLU, шипы, таблетки) - спрайты-материалы (PNG/VMT, пути в SpritePaths).
     14. Level0-лимбо ("ДОСТУП ЗАПРЕЩЁН") объединён в начале этого файла:
         без gmm/golu_terminal_verdict.dat игрок получает экран и кик, лабиринт
         ему не показывается; с доступом - лабиринт глушит чужую музыку
         (WC2/амбиенты) и ставит плейлист WOOWZCORE (sound.PlayURL).
     15. Энтити ФАЗА (бирюзовый призрак): подбор даёт 5-10 секунд прохождения
         сквозь стены и порталы (телепорты узлов в фазе не срабатывают, тор
         работает). Спавнится редко; после поднятия исчезает у всех.

    Подключение: в bootstrap достаточно include("gmm/maze.lua").

    Управление:
      Конвары УДАЛЕНЫ - никаких gmm_maze_* больше нет. Настройки зашиты в коде:
      лабиринт всегда включён, сид случайный, монстры включены;
      клиент: интенсивность авто, timescale 1, рейкаст 192 колонки, 3D-модели вкл.
      gmm_darkmaze_generate <seed|default|big|super> - хост, админ или консоль.
      По типу подбирается случайный сид: default 32x32, big 128x128, super 512x512.
      Перегенерация сбрасывает прогресс у всех игроков.

    ЛИМИТЫ LUA (GMod = LuaJIT / Lua 5.1) - помнить при правке этого файла:
      * ~200 локальных переменных на функцию/чанк ОДНОВРЕМЕННО (параметры
        тоже считаются). Перебор = "too many local variables" при загрузке.
        Локалы блочные: do ... end / if ... end освобождают слоты на выходе.
      * ~60 upvalues на замыкание: столько внешних локалов функция может
        захватить. Перебор = "too many upvalues". Общее состояние выноси
        в GMM.Maze.* или передавай параметрами, а не захватывай десятками.
      * ~250 регистров на выражение: гигантские однострочники и длинные
        цепочки конкатенаций = "function or expression too complex". Дели.
      * Вложенность блоков/вызовов тоже ограничена (~200) - не строй
        матрёшку из if. Констант может быть много (~262k), это не проблема.
      Поэтому файл устроен так: серверные хелперы - локалы внутри if SERVER
      (блок освобождает слоты), клиент ЦЕЛИКОМ обёрнут в IIFE
      (function() ... end)() - у него свой чистый счётчик локалов, тяжёлые
      секции живут в отдельных функциях. Добавляешь код - соблюдай это:
      новые локалы внутри функций/блоков, глобальное состояние только в
      GMM.Maze.*, и не плоди замыкания поверх длинных списков локалов.
      ВНИМАНИЕ: клиентский IIFE уже ~198/200 локалов - свободно 2 слота.
      Новые верхнеуровневые local в него НЕ добавлять: только внутрь
      функций/блоков или в GMM.Maze.*.
]]

GMM      = GMM or {}
GMM.Maze = GMM.Maze or {}

GMM.Maze.Current = nil
GMM.Maze.Seed    = 0
GMM.Maze.Active  = false
GMM.Maze.PlayTime = 0
GMM.Maze.Dead    = {}
-- прошёл финальные Ворота: возможность двигаться забирается навсегда.
-- Таблица общая (shared), поэтому её читают ОБА реалма в Move-хуке -
-- сервер и клиентская предикция остаются согласованными.
GMM.Maze.Won     = {}
GMM.Maze.Event   = { Index = 0, X = 0, Y = 0, Dir = 0 }

-- ======================================================================
-- МУЗЫКА ЛАБИРИНТА: источник - глобальная таблица GMM.Data.Musics
-- ======================================================================
-- Старые GMM.Maze.MusicBase + MusicTracks (файлы на woowz11.github.io)
-- БОЛЬШЕ НЕ ИСПОЛЬЗУЮТСЯ: этой музыки на сайте больше нет, все ссылки были
-- бы битыми. Теперь всё берётся из GMM.Data.Musics.
--
-- ФОРМАТ (таблицу заполняешь САМ, в любом месте и в любой момент):
--   GMM.Data = GMM.Data or {}
--   GMM.Data.Musics = {
--       MyTrack_One = "https://example.com/track1.mp3",   -- ПОЛНЫЙ url С РАСШИРЕНИЕМ
--       MyTrack_Two = "https://example.com/track2.ogg",
--       WoowzSite_SFRS_ItsPineapplePiizzaTami = "https://example.com/pineapple.mp3",
--   }
-- Ключ = id трека (используется в логах и в net-синхронизации),
-- значение = готовый url, который уходит прямо в sound.PlayURL.
--
-- ======================================================================
-- ЧТО ИГРАЕТ - ЗАДАЁШЬ ТЫ САМ, в таблице GMM.Maze.MusicList ниже.
-- Из GMM.Data.Musics берётся ТОЛЬКО то, что перечислено в MusicList, и
-- РОВНО в том порядке, в котором ты записал. Ничего лишнего не подхватывается,
-- никаких исключений не нужно - порядок и состав полностью в твоих руках.
--
-- ПРО ПОРЯДОК: сервер передаёт клиенту ИНДЕКС трека. Индекс = позиция в
-- MusicList, а MusicList зашит в ЭТОТ файл, поэтому он одинаков на сервере и
-- на всех клиентах автоматически - рассинхрона быть не может.
-- Вдобавок в net-сообщение пишется и САМ ID: если у кого-то в GMM.Data.Musics
-- не хватит трека, клиент сыграет трек по id, а не по чужому индексу.
-- ======================================================================
GMM.Maze.MusicBase   = ""    -- больше не используется (оставлено для совместимости)
GMM.Maze.MusicTracks = {}    -- ПРОИЗВОДНЫЙ КЭШ: заполняется из MusicList, вручную НЕ писать
GMM.Maze.MusicIds    = {}    -- параллельный массив id (логи + синхронизация)

-- id трека спанчбоба (звучит отдельным потоком рядом со Спанчем,
-- в общий плейлист не входит - в MusicList его просто не указывай)
GMM.Maze.SpongeMusicId = "WoowzSite_SFRS_ItsPineapplePiizzaTami"

-- ######################################################################
-- ВОТ СЮДА ВПИСЫВАЙ id ТРЕКОВ, КОТОРЫЕ ДОЛЖНЫ ИГРАТЬ В ЛАБИРИНТЕ.
-- ######################################################################
-- Порядок записи = порядок плейлиста = индекс трека в сети.
-- Значения - это id (ключи) из GMM.Data.Musics, НЕ url.
-- Пример:
--   GMM.Maze.MusicList = {
--       "MyTrack_One",
--       "MyTrack_Two",
--       "WoowzSite_SFRS_ItsPineapplePiizzaTami",
--   }
-- Треки, которых не окажется в GMM.Data.Musics, просто пропускаются, и об
-- этом один раз пишется в консоль. Пустая таблица = музыки нет.
-- Максимум 255 записей (индекс трека передаётся 8 битами).
-- ######################################################################
GMM.Maze.MusicList = {
    "_77yolan_ousdei_mafios_4",
    "_77yolan_8_0lengsu_old_yolan",
    "_77yolan_aeros",
    "_77yolan_bluudud_2",
    "_77yolan_pr3ttyprincess_3",
    "Anor_dmitryrx_NASH4_T3MA_Super_Slowed",
    "CEJ_Korrekt_Schnitzel",
    "CEJ_uajesbeedle",
    "DD_94147547",
    "DD_INTERN3T_EXPLOR3R",
    "DD_myspace_com",
    "DSA_level2_2001_aac",
    "dmitryrx_FAKHAMOU",
    "dmitryrx_P4R3OGA_Slowed_Best_Part",
    "dmitryrx_Fl0zzy_NEWGEN_BOOTLEG",
    "foreveryaho_Animehk_svdst_STONER_PARK",
    "Hardx_dmitryrx_AGONY_Remix",
    "ilyhiryu_0_0_Slowed_Reverb",
    "ilyhiryu_2006_BOOTLEG",
    "ilyhiryu_4Q_Ultra_Slowed",
    "ilyhiryu_Jumpstyle_Bootleg_Slowed",
    "ilyhiryu_JUMPSTYLE_BOOTLEG",
    "ilyhiryu_love_illusion",
    "ilyhiryu_slowed",
    "ilyhiryu_smezir_2_Super_Slowed",
    "ilyhiryu_X_X_Slowed",
    "ilyhiryu_77yolan_QQAZ_BOOTLEGG",
    "ilyhiryu_NN_PSYCHO",
    "incasation_hyper_4sed",
    "lagoyo_TON_POOH",
    "lagoyo_Zitharus_nullajumpa_077",
    "LXXVEME_ccrymun_dr3mc0r3exp",
    "Morute_keep_calm_and_watch_the_dolphin",
    "Peckerhead_Just_Talk_About_It",
    "Polligopkalo_epellepsi_bloodyangelmp666",
    "rodr1se_Hardstyle_Drill_2009",
    "R4_Gehyrngebrochen68686",
    "saraunh0ly_easy4me",
    "saraunh0ly_indasound",
    "saraunh0ly_skelly_mp3",
    "saraunh0ly_thinkingabtu",
    "saraunh0ly_wutiwant",
    "SPURME_Ravecore03",
    "STAKILLAZ_ZAOs_REBORN_1_6",
    "SE_Second_Warning",
    "stvrshine_At_the_Speed_of_Light",
    "taconiel_Dominating",
    "TJ_dmitryrx_Hardx_Privet_Privet",
    "usedcvnt_aesthetics_of_self_destruction",
    "VOIDSEEKER999_byodonull_speed_up",
    "WE_MAGIC_AWAY_Shorter_and_Enchanced",
    "Xxtarlit_Gee_gee_gee_Zee_zee_zee",
    "Yabujin_CHALICE_OF_MIND",
    "WoowzSite_Musica1",
    "WoowzSite_Musica2",
    "WoowzSite_SFRS_Necro",
    "WoowzSite_SFRS_IdioticMusic",
    "WoowzSite_SFRS_GabberBootleg",
    "WoowzSite_SFRS_QahwahBootleg",
    "WoowzSite_AI_SpongeInDubaisk",
}

-- Значение в GMM.Data.Musics может быть как строкой, так и таблицей
-- ({ url = "..." } / { Url = "..." } / { "..." }) - ровно так же, как это умеет
-- рабочий WC2-скрипт. Приводим к строке в одном месте.
GMM.Maze.ResolveUrl = function(Entry)
    if type(Entry) == "table" then
        return Entry.url or Entry.Url or Entry[1]
    end
    return Entry
end

-- Percent-кодирование url ПЕРЕД sound.PlayURL.
-- ЭТО ОБЯЗАТЕЛЬНО: медиаплеер GMod (Awesomium) не заводит канал на url с
-- неэкранированными символами - колбэк приходит с невалидным Channel, и музыка
-- молча не играет. Оба рабочих плеера в проекте кодировали url (старый
-- maze-плейлист через URLEncode, WC2 через SafeUrlEncode); когда кодирование
-- убрали, треки перестали заводиться. Набор разрешённых символов - как в WC2.
GMM.Maze.SafeUrlEncode = function(Url)
    if type(Url) ~= "string" or Url == "" then return "" end
    local Encoded = string.gsub(Url, "[^%w%-%_%.%~%!%*%'%(%);%:%@%&%=%+%$,%/%?%%%#]", function(Char)
        return string.format("%%%02X", string.byte(Char))
    end)
    return Encoded
end

-- пересобирает плейлист: идёт ПО ПОРЯДКУ GMM.Maze.MusicList и берёт url из
-- GMM.Data.Musics. Возвращает число рабочих треков. Вызывается лениво (перед
-- выбором/воспроизведением), поэтому обе таблицы можно заполнить ПОСЛЕ
-- загрузки этого файла - список подхватится.
GMM.Maze.RefreshMusicList = function()
    -- СОВМЕСТИМОСТЬ: MusicList пуст, а MusicTracks заполнили ВРУЧНУЮ готовыми
    -- url. Раньше функция начиналась с MusicTracks = {} и молча стирала такой
    -- список. Теперь он считается источником истины и не трогается.
    -- (id треков при этом нет, поэтому в логе будет метка [index:N], а сервер
    -- синхронизирует клиентов только индексом - на воспроизведение не влияет.)
    local OwnList = GMM.Maze.MusicList
    if (type(OwnList) ~= "table" or #OwnList == 0)
            and type(GMM.Maze.MusicTracks) == "table" and #GMM.Maze.MusicTracks > 0 then
        return #GMM.Maze.MusicTracks
    end

    GMM.Maze.MusicIds    = {}
    GMM.Maze.MusicTracks = {}

    local Data = GMM.Data and GMM.Data.Musics
    if type(Data) ~= "table" then
        -- GMM.Data.Musics ещё не существует. Это НЕ ошибка кода, а порядок
        -- загрузки: maze.lua инклудится из bootstrap.lua РАНЬШЕ, чем
        -- bootstrap_client.lua / other.lua / achievements.lua. Поэтому список
        -- треков ищется ЛЕНИВО (при каждом RefreshMusicList), а не в момент
        -- загрузки файла - иначе все url оказались бы nil.
        if GMM.Maze.__MusicNoDataWarned ~= true then
            GMM.Maze.__MusicNoDataWarned = true
            print("[GMM] [MAZE] GMM.DATA.MUSICS NOT LOADED YET - PLAYLIST EMPTY. "
                    .. "RETRY IS AUTOMATIC; IF THIS MESSAGE DOES NOT REPEAT, "
                    .. "AND MUSIC IS ABSENT, THE TABLE NEVER LOADED.")
        end
        return 0
    end
    GMM.Maze.__MusicNoDataWarned = nil

    local List = GMM.Maze.MusicList
    if type(List) ~= "table" then return 0 end

    local Count   = 0
    local Missing = {}
    for i = 1, #List do
        local Entry = List[i]
        if type(Entry) == "string" and Entry ~= "" then
            -- В MusicList можно писать ЛИБО id (ключ GMM.Data.Musics), ЛИБО сразу
            -- полный url - оба варианта работают.
            local IsUrl = string.sub(Entry, 1, 7) == "http://" or string.sub(Entry, 1, 8) == "https://"
            local Url   = IsUrl and Entry or GMM.Maze.ResolveUrl(Data[Entry])
            if type(Url) == "string" and Url ~= "" then
                Count = Count + 1
                -- индекс трека передаётся net.WriteUInt(Index, 8) -> максимум 255
                if Count <= 255 then
                    GMM.Maze.MusicIds[Count]    = Entry
                    GMM.Maze.MusicTracks[Count] = Url
                end
            else
                Missing[#Missing + 1] = Entry
            end
        elseif type(Entry) == "table" then
            -- на случай, если в список положили саму запись { url = "..." }
            local Url2 = GMM.Maze.ResolveUrl(Entry)
            if type(Url2) == "string" and Url2 ~= "" then
                Count = Count + 1
                if Count <= 255 then
                    GMM.Maze.MusicIds[Count]    = ("entry#" .. i)
                    GMM.Maze.MusicTracks[Count] = Url2
                end
            end
        end
    end

    -- предупреждение о пропущенных id - ОДИН раз на уникальный набор,
    -- иначе оно печаталось бы на каждой смене трека
    if #Missing > 0 then
        local Msg = table.concat(Missing, ", ")
        if GMM.Maze.__MusicMissingSeen ~= Msg then
            GMM.Maze.__MusicMissingSeen = Msg
            print("[GMM] [MAZE] WARNING: THESE IDS ARE MISSING FROM GMM.DATA.MUSICS (OR URL EMPTY), SKIPPED: " .. Msg)
        end
    else
        GMM.Maze.__MusicMissingSeen = nil
    end

    if Count > 255 then
        print("[GMM] [MAZE] WARNING: GMM.MAZE.MUSICLIST CONTAINS " .. Count
                .. " TRACKS, BUT INDEX IS SENT IN 8 BITS - ONLY FIRST 255 PLAY.")
    end

    return math.min(Count, 255)
end

-- полный url трека спанчбоба (или nil, если он ещё не вписан в таблицу)
GMM.Maze.GetSpongeMusicUrl = function()
    local Data = GMM.Data and GMM.Data.Musics
    if type(Data) ~= "table" then return nil end
    local Url = GMM.Maze.ResolveUrl(Data[GMM.Maze.SpongeMusicId])
    if type(Url) == "string" and Url ~= "" then return Url end
    return nil
end

-- <<<< [SECTION:MAZE_DOC] <<<<

-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- ОБЩАЯ ЧАСТЬ - константы, RNG, генерация, рейкаст, порталы, коллизии
-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- >>>> [SECTION:CORE] >>>>
-- ======================================================================
-- ОБЩАЯ ЧАСТЬ: константы, генерация, рейкаст, порталы, коллизии
-- ======================================================================

local CellSize      = 128
local WallHeight    = 150
local EyeHeight     = 88
local MazeZ         = -16000
local LoopChance    = 0.07
local LinkCount     = 34   -- база для 32x32; масштабируется в Generate
local SpawnCount    = 8    -- база для 32x32; масштабируется в Generate
local PlayerRadius  = 16
local WalkSpeed     = 175
local SprintSpeed   = 300
GMM.Maze.WalkSpeed   = WalkSpeed
GMM.Maze.SprintSpeed = SprintSpeed
local LinkCooldown  = 0.15
local MaxRaySteps   = 128
local TraceDistance = CellSize * 50

local WALL_N = 1
local WALL_E = 2
local WALL_S = 4
local WALL_W = 8

local DirVec = {
    [WALL_N] = { x = 0 , y = -1 },
    [WALL_E] = { x = 1 , y = 0  },
    [WALL_S] = { x = 0 , y = 1  },
    [WALL_W] = { x = -1, y = 0  },
}
local DirOpp   = { [WALL_N] = WALL_S, [WALL_E] = WALL_W, [WALL_S] = WALL_N, [WALL_W] = WALL_E }
local DirAngle = { [WALL_N] = 270, [WALL_E] = 0, [WALL_S] = 90, [WALL_W] = 180 }
local DirList  = { WALL_N, WALL_E, WALL_S, WALL_W }

-- типы сущностей (общие для сервера и клиента)
local ENT_PISECHNIK = 1
local ENT_PAVEL     = 2
local ENT_CRYBIRD   = 3
local ENT_SPONGE    = 4
local ENT_SHADOW    = 5
local ENT_GOLU      = 6
local ENT_TV        = 7
local ENT_CHAIR     = 8
local ENT_LAMP      = 9
local ENT_BOX       = 10
local ENT_SPIKES    = 11
local ENT_TOILET    = 12
local ENT_CARDBOARD = 13
local ENT_SKULL     = 14
local ENT_TABLET    = 15
local ENT_RESET     = 16
local ENT_PHASE     = 17
local ENT_GLITCHPILL = 18
-- VOID-G: ОБРАТНОСТЬ GOLU. Тот же цифровой гигант, но его присутствие не
-- успокаивает глючность, а СВОДИТ С УМА: пока он рядом, Intensity растёт.
local ENT_VOIDG      = 19
-- WITHER ("увядание"): преследователь для лабиринта 512x512. Всегда знает
-- ближайшего игрока, быстро идёт по лабиринту, но НЕ умеет входить в порталы.
local ENT_WITHER      = 20

-- ----------------------------------------------------------------------
-- Детерминированный RNG (Парк-Миллер)
-- ----------------------------------------------------------------------
GMM.Maze.NewRNG = function(Seed)
    local State = Seed % 2147483646 + 1
    return function()
        State = (State * 48271) % 2147483647
        return State / 2147483647
    end
end

local LinkKey = function(X, Y, D)
    return X .. "," .. Y .. "," .. D
end

local Wrap180 = function(Angle__)
    while Angle__ > 180 do Angle__ = Angle__ - 360 end
    while Angle__ < -180 do Angle__ = Angle__ + 360 end
    return Angle__
end

-- ----------------------------------------------------------------------
-- Биты стен ячейки БЕЗ внешних границ (граница - открытый тор)
-- ----------------------------------------------------------------------
local InternalBits = function(M, CX, CY)
    -- координата всегда заворачивается в тор: иначе на краю/за границей
    -- сетки M.Cells[...] возвращает nil и bit.band падает в MoveStep
    CX = ((CX % M.W) + M.W) % M.W
    CY = ((CY % M.H) + M.H) % M.H
    local Row = M.Cells[CY + 1]
    local B = Row and Row[CX + 1]
    if B == nil then return 0 end
    if CX == 0 then B = B - bit.band(B, WALL_W) end
    if CX == M.W - 1 then B = B - bit.band(B, WALL_E) end
    if CY == 0 then B = B - bit.band(B, WALL_N) end
    if CY == M.H - 1 then B = B - bit.band(B, WALL_S) end
    return B
end

-- ----------------------------------------------------------------------
-- Генерация: обход -> петли -> узлы -> тупики -> объекты -> спавны
-- ----------------------------------------------------------------------
-- Скорость музыки по 16x16 секторам (только 512x512). 256 значений
-- 0.75..1.25 детерминированы сидом и НЕ расходуют основной RNG лабиринта.
GMM.Maze.BuildSectorMusicSpeeds = function(Seed)
    local Speeds = {}
    local S = math.floor(Seed or 0) % 2147483647
    for i = 1, 256 do
        local H = (S + i * 20261) % 2147483647
        H = (H * 48271) % 2147483647
        H = bit.bxor(H, math.floor(H / 32768))
        H = (H * 69621) % 2147483647
        H = bit.bxor(H, math.floor(H / 1024))
        H = (H * 48271) % 2147483647
        Speeds[i] = 0.75 + (H / 2147483647) * 0.5
    end
    return Speeds
end

-- Размер не расходует RNG планировки: 1/32 super, 4/32 big, остальные default.
local MazeSizes = { default = 32, big = 128, super = 512 }

local function MazeSizeForSeed(Seed)
    local SzH = (Seed * 20261) % 2147483647
    SzH = (SzH * 48271) % 2147483647
    SzH = bit.bxor(SzH, math.floor(SzH / 32768))
    SzH = (SzH * 69621) % 2147483647
    SzH = bit.bxor(SzH, math.floor(SzH / 1024))
    local SzMod = SzH % 32
    if SzMod == 0 then return MazeSizes.super end
    if SzMod <= 4 then return MazeSizes.big end
    return MazeSizes.default
end

GMM.Maze.Generate = function(Seed)
    local Rand = GMM.Maze.NewRNG(Seed)
    local GW = MazeSizeForSeed(Seed)
    local GH = GW
    local BigMaze = GW >= MazeSizes.big
    local SuperMaze = GW == MazeSizes.super
    local Cells = {}
    local Vis   = {}

    for y = 1, GH do
        local Row  = {}
        local VRow = {}
        for x = 1, GW do
            Row[x]  = WALL_N + WALL_E + WALL_S + WALL_W
            VRow[x] = false
        end
        Cells[y] = Row
        Vis[y]   = VRow
    end

    -- масштаб лабиринта: всё, что было рассчитано на 32x32, растёт
    -- пропорционально линейному размеру, иначе на 128x128/512x512 порталов
    -- и точек спавна было бы в 16/256 раз меньше относительно площади.
    local LinkN  = math.floor(LinkCount * GW / 32)
    if SuperMaze then LinkN = LinkN * 8 end
    local SpawnN = math.floor(SpawnCount * GW / 32)
    -- пробои границ (петли): чем больше карта, тем их плотнее - иначе
    -- гигантский лабиринт читается как бесконечный коридор без проходов
    local LoopP  = SuperMaze and 0.12 or (BigMaze and 0.11 or 0.09)
    -- прямоугольники всех комнат {x1, y1, x2, y2} в КЛЕТКАХ. Нужны клиенту:
    -- когда игрок заходит в комнату, изученной помечается ВСЯ комната, а не
    -- только те клетки, по которым он прошёл. Хранится в M, поэтому одинаково
    -- на сервере и клиентах (детерминированно от сида).
    local Rooms = {}

    -- ВАЖНО: в Rooms кладём СПИСОК РЕАЛЬНО ОТКРЫТЫХ КЛЕТОК комнаты, а не её
    -- габаритный прямоугольник. Комнаты-формы (кольцо, колонны, крест, Г,
    -- диагональ) занимают лишь часть своего bbox: у кольца 17x13 открыта
    -- только обойма. Если хранить bbox, то вход в обычный коридор, который
    -- случайно попал внутрь чужого bbox, помечал изученными до 357 клеток -
    -- ровно баг «захожу не в комнату, а изучается пол-лабиринта».
    -- Клетки пакуем в одно число (y * GW + x), чтобы не плодить таблицы.
    local AddRoom = function(Packed)
        if Packed == nil or #Packed == 0 then return end
        local X1, Y1, X2, Y2 = nil, nil, nil, nil
        for i = 1, #Packed do
            local CX = Packed[i] % GW
            local CY = math.floor(Packed[i] / GW)
            if X1 == nil or CX < X1 then X1 = CX end
            if X2 == nil or CX > X2 then X2 = CX end
            if Y1 == nil or CY < Y1 then Y1 = CY end
            if Y2 == nil or CY > Y2 then Y2 = CY end
        end
        Rooms[#Rooms + 1] = { Cells = Packed, X1 = X1, Y1 = Y1, X2 = X2, Y2 = Y2 }
    end

    local Stack = { { x = 0, y = 0 } }
    Vis[1][1] = true
    local VisitedCount = 1
    local Total = GW * GH

    while VisitedCount < Total and #Stack > 0 do
        local Top  = Stack[#Stack]
        local Open = {}
        for _, D in ipairs(DirList) do
            local V  = DirVec[D]
            local NX = Top.x + V.x
            local NY = Top.y + V.y
            if NX >= 0 and NY >= 0 and NX < GW and NY < GH and not Vis[NY + 1][NX + 1] then
                Open[#Open + 1] = D
            end
        end
        if #Open > 0 then
            local D  = Open[1 + math.floor(Rand() * #Open)]
            local V  = DirVec[D]
            local NX = Top.x + V.x
            local NY = Top.y + V.y
            Cells[Top.y + 1][Top.x + 1] = Cells[Top.y + 1][Top.x + 1] - D
            Cells[NY + 1][NX + 1]       = Cells[NY + 1][NX + 1] - DirOpp[D]
            Vis[NY + 1][NX + 1] = true
            VisitedCount = VisitedCount + 1
            Stack[#Stack + 1] = { x = NX, y = NY }
        else
            table.remove(Stack)
        end
    end

    for y = 0, GH - 1 do
        for x = 0, GW - 1 do
            if x < GW - 1 and Rand() < LoopP then
                if bit.band(Cells[y + 1][x + 1], WALL_E) ~= 0 then
                    Cells[y + 1][x + 1] = Cells[y + 1][x + 1] - WALL_E
                    Cells[y + 1][x + 2] = Cells[y + 1][x + 2] - WALL_W
                end
            end
            if y < GH - 1 and Rand() < LoopP then
                if bit.band(Cells[y + 1][x + 1], WALL_S) ~= 0 then
                    Cells[y + 1][x + 1] = Cells[y + 1][x + 1] - WALL_S
                    Cells[y + 2][x + 1] = Cells[y + 2][x + 1] - WALL_N
                end
            end
        end
    end

    -- комнаты: вырезаем прямоугольные открытые области (не только коридоры).
    -- В гигантском лабиринте их МНОГО больше и они РЕАЛЬНО большие:
    -- иначе 128x128 читается как бесконечный коридор без проходов.
    local RoomCount = SuperMaze and 100 or (BigMaze and 44 or 5)
    for _ = 1, RoomCount do
        local RW, RH
        if SuperMaze then
            RW = 18 + math.floor(Rand() * 27)
            RH = 14 + math.floor(Rand() * 21)
        elseif BigMaze then
            RW = 8 + math.floor(Rand() * 14)
            RH = 6 + math.floor(Rand() * 12)
        else
            RW = 3 + math.floor(Rand() * 3)
            RH = 3 + math.floor(Rand() * 3)
        end
        if RW > GW - 4 then RW = GW - 4 end
        if RH > GH - 4 then RH = GH - 4 end
        local RX = 1 + math.floor(Rand() * math.max(1, GW - RW - 2))
        local RY = 1 + math.floor(Rand() * math.max(1, GH - RH - 2))
        local RC = {}
        for y = RY, RY + RH - 1 do
            for x = RX, RX + RW - 1 do
                RC[#RC + 1] = y * GW + x
                if x < RX + RW - 1 and bit.band(Cells[y + 1][x + 1], WALL_E) ~= 0 then
                    Cells[y + 1][x + 1] = Cells[y + 1][x + 1] - WALL_E
                    Cells[y + 1][x + 2] = Cells[y + 1][x + 2] - WALL_W
                end
                if y < RY + RH - 1 and bit.band(Cells[y + 1][x + 1], WALL_S) ~= 0 then
                    Cells[y + 1][x + 1] = Cells[y + 1][x + 1] - WALL_S
                    Cells[y + 2][x + 1] = Cells[y + 2][x + 1] - WALL_N
                end
            end
        end
        AddRoom(RC)
    end

    -- редкие комнаты-узоры Литуизма: гексагон, надписи GOLU / NASM
    local StampPattern = function(Rows, OX, OY)
        local Open = {}
        local Packed = {}
        for ry = 1, #Rows do
            local Row = Rows[ry]
            for rx = 1, string.len(Row) do
                if string.sub(Row, rx, rx) == "#" then
                    local X = OX + rx - 1
                    local Y = OY + ry - 1
                    if X >= 0 and Y >= 0 and X < GW and Y < GH then
                        Open[X .. "," .. Y] = { X, Y }
                        Packed[#Packed + 1] = Y * GW + X
                    end
                end
            end
        end
        for _, C in pairs(Open) do
            local X, Y = C[1], C[2]
            if Open[(X + 1) .. "," .. Y] and bit.band(Cells[Y + 1][X + 1], WALL_E) ~= 0 then
                Cells[Y + 1][X + 1] = Cells[Y + 1][X + 1] - WALL_E
                Cells[Y + 1][X + 2] = Cells[Y + 1][X + 2] - WALL_W
            end
            if Open[X .. "," .. (Y + 1)] and bit.band(Cells[Y + 1][X + 1], WALL_S) ~= 0 then
                Cells[Y + 1][X + 1] = Cells[Y + 1][X + 1] - WALL_S
                Cells[Y + 2][X + 1] = Cells[Y + 2][X + 1] - WALL_N
            end
        end
        return Packed
    end
    local Font3x5 = {
        G = { "###", "#..", "#.#", "#.#", "###" },
        O = { "###", "#.#", "#.#", "#.#", "###" },
        L = { "#..", "#..", "#..", "#..", "###" },
        U = { "#.#", "#.#", "#.#", "#.#", "###" },
        N = { "#.#", "##.", "#.#", ".##", "#.#" },
        A = { "###", "#.#", "###", "#.#", "#.#" },
        S = { "###", "#..", "###", "..#", "###" },
        M = { "#.#", "###", "###", "#.#", "#.#" },
    }
    local WordRows = function(Word)
        local Rows = { "", "", "", "", "" }
        for i = 1, string.len(Word) do
            local Glyph = Font3x5[string.sub(Word, i, i)]
            if Glyph then
                for r = 1, 5 do Rows[r] = Rows[r] .. Glyph[r] .. "." end
            end
        end
        return Rows
    end
    -- ==================================================================
    -- БИБЛИОТЕКА ФОРМ КОМНАТ. Штамп только ОТКРЫВАЕТ стены, поэтому
    -- связность лабиринта не нарушается и тупики не запечатываются.
    -- Формы строятся процедурно (без гигантских ASCII-литералов) и зависят
    -- от случайного размера, поэтому вариаций много: одна и та же форма
    -- даёт разные комнаты на каждом сиде.
    --   solid  - сплошной зал
    --   pillar - зал с колоннами (каждая 3-я клетка закрыта)
    --   cross  - крестовый зал
    --   ring   - двор-кольцо (открыта только обойма)
    --   lshape - Г-образная комната
    --   diag   - диагональная камера
    -- ==================================================================
    local MakeRoom = function(Kind, W, H)
        local Rows = {}
        for y = 1, H do
            local Row = ""
            for x = 1, W do
                local OpenCell = true
                if Kind == "pillar" then
                    OpenCell = not (x % 3 == 1 and y % 3 == 1)
                elseif Kind == "cross" then
                    OpenCell = (x > W * 0.35 and x <= W * 0.65) or (y > H * 0.35 and y <= H * 0.65)
                elseif Kind == "ring" then
                    OpenCell = (x <= 2 or x > W - 2 or y <= 2 or y > H - 2)
                elseif Kind == "lshape" then
                    OpenCell = (x <= W * 0.5) or (y <= H * 0.5)
                elseif Kind == "diag" then
                    local FX = (x - 1) / math.max(1, W - 1)
                    local FY = (y - 1) / math.max(1, H - 1)
                    OpenCell = math.abs(FX - FY) < 0.35
                end
                Row = Row .. (OpenCell and "#" or ".")
            end
            Rows[y] = Row
        end
        return Rows
    end

    -- ВТОРАЯ система комнат: не просто прямоугольники, а РАЗНЫЕ ФОРМЫ.
    -- Счётчик назван RoomStamps, а не RoomCount: в этой же функции выше уже
    -- есть local RoomCount (прямоугольные залы) - одно имя затенило бы другое.
    -- Весь блок в do ... end, чтобы его локалы освобождались сразу и не
    -- расходовали бюджет локалов функции Generate (лимит LuaJIT 200).
    do
        local RoomKinds = { "solid", "pillar", "cross", "ring", "lshape", "diag" }
        local RoomStamps = SuperMaze and 75 or (BigMaze and 34 or 3)
        for r = 1, RoomStamps do
            local Kind = RoomKinds[1 + math.floor(Rand() * #RoomKinds)]
            local RW2, RH2
            if SuperMaze then
                RW2 = 16 + math.floor(Rand() * 23)
                RH2 = 12 + math.floor(Rand() * 19)
            elseif BigMaze then
                RW2 = 9 + math.floor(Rand() * 13)   -- 9..21
                RH2 = 7 + math.floor(Rand() * 11)   -- 7..17
            else
                RW2 = 4 + math.floor(Rand() * 4)    -- 4..7
                RH2 = 4 + math.floor(Rand() * 3)    -- 4..6
            end
            if RW2 > GW - 2 then RW2 = GW - 2 end
            if RH2 > GH - 2 then RH2 = GH - 2 end
            if RW2 > 1 and RH2 > 1 then
                local ROX = 1 + math.floor(Rand() * math.max(1, GW - RW2))
                local ROY = 1 + math.floor(Rand() * math.max(1, GH - RH2))
                AddRoom(StampPattern(MakeRoom(Kind, RW2, RH2), ROX, ROY))
            end
        end
    end

    local HexRows = { "..###..", ".#...#.", "#.....#", "#.....#", "#.....#", ".#...#.", "..###.." }
    -- гексагон (порядок вызовов Rand() сохранён, поэтому планировка не меняется)
    local HexX = 2 + math.floor(Rand() * (GW - 9))
    local HexY = 2 + math.floor(Rand() * (GH - 9))
    AddRoom(StampPattern(HexRows, HexX, HexY))
    -- надпись GOLU
    local WordGolu = WordRows("GOLU")
    local GoluX = 1 + math.floor(Rand() * (GW - 17))
    local GoluY = 2 + math.floor(Rand() * (GH - 7))
    AddRoom(StampPattern(WordGolu, GoluX, GoluY))
    -- надпись NASM
    local NW = WordRows("NASM")
    local NasmX = 1 + math.floor(Rand() * (GW - 17))
    local NasmY = 2 + math.floor(Rand() * (GH - 7))
    AddRoom(StampPattern(NW, NasmX, NasmY))

    local Links  = {}
    local LinkAt = {}
    for i = 1, LinkN do
        local Tries = 0
        local Done  = false
        while not Done and Tries < 150 do
            Tries = Tries + 1
            local X1  = math.floor(Rand() * GW)
            local Y1  = math.floor(Rand() * GH)
            local D1  = DirList[1 + math.floor(Rand() * 4)]
            local V1  = DirVec[D1]
            local NX1 = X1 + V1.x
            local NY1 = Y1 + V1.y
            local X2  = math.floor(Rand() * GW)
            local Y2  = math.floor(Rand() * GH)
            local D2  = DirList[1 + math.floor(Rand() * 4)]
            local V2  = DirVec[D2]
            local NX2 = X2 + V2.x
            local NY2 = Y2 + V2.y
            local FarEnough = math.abs(X2 - X1) + math.abs(Y2 - Y1) >= (SuperMaze and 32 or 8)
            if NX1 >= 0 and NY1 >= 0 and NX1 < GW and NY1 < GH and
                    NX2 >= 0 and NY2 >= 0 and NX2 < GW and NY2 < GH and FarEnough then
                local K1 = LinkKey(X1, Y1, D1)
                local K2 = LinkKey(X2, Y2, D2)
                if not LinkAt[K1] and not LinkAt[K2] then
                    LinkAt[K1] = i
                    LinkAt[K2] = i
                    Links[i] = { x1 = X1, y1 = Y1, dir1 = D1, x2 = X2, y2 = Y2, dir2 = D2 }
                    if bit.band(Cells[Y1 + 1][X1 + 1], D1) ~= 0 then
                        Cells[Y1 + 1][X1 + 1]   = Cells[Y1 + 1][X1 + 1] - D1
                        Cells[NY1 + 1][NX1 + 1] = Cells[NY1 + 1][NX1 + 1] - DirOpp[D1]
                    end
                    if bit.band(Cells[Y2 + 1][X2 + 1], D2) ~= 0 then
                        Cells[Y2 + 1][X2 + 1]   = Cells[Y2 + 1][X2 + 1] - D2
                        Cells[NY2 + 1][NX2 + 1] = Cells[NY2 + 1][NX2 + 1] - DirOpp[D2]
                    end
                    Done = true
                end
            end
        end
    end

    -- порталы границ карты: такие же обычные узлы, просто телепортируют на
    -- противоположную сторону. Единый механизм - никакого отдельного "тора".
    local BIdx = LinkN
    for cy = 0, GH - 1 do
        local K1 = LinkKey(0, cy, WALL_W)
        local K2 = LinkKey(GW - 1, cy, WALL_E)
        if not LinkAt[K1] and not LinkAt[K2] then
            BIdx = BIdx + 1
            LinkAt[K1] = BIdx
            LinkAt[K2] = BIdx
            Links[BIdx] = { x1 = 0, y1 = cy, dir1 = WALL_W, x2 = GW - 1, y2 = cy, dir2 = WALL_E, Boundary = true }
            if bit.band(Cells[cy + 1][1], WALL_W) ~= 0 then Cells[cy + 1][1] = Cells[cy + 1][1] - WALL_W end
            if bit.band(Cells[cy + 1][GW], WALL_E) ~= 0 then Cells[cy + 1][GW] = Cells[cy + 1][GW] - WALL_E end
        end
    end
    for cx = 0, GW - 1 do
        local K1 = LinkKey(cx, 0, WALL_N)
        local K2 = LinkKey(cx, GH - 1, WALL_S)
        if not LinkAt[K1] and not LinkAt[K2] then
            BIdx = BIdx + 1
            LinkAt[K1] = BIdx
            LinkAt[K2] = BIdx
            Links[BIdx] = { x1 = cx, y1 = 0, dir1 = WALL_N, x2 = cx, y2 = GH - 1, dir2 = WALL_S, Boundary = true }
            if bit.band(Cells[1][cx + 1], WALL_N) ~= 0 then Cells[1][cx + 1] = Cells[1][cx + 1] - WALL_N end
            if bit.band(Cells[GH][cx + 1], WALL_S) ~= 0 then Cells[GH][cx + 1] = Cells[GH][cx + 1] - WALL_S end
        end
    end

    -- редкие порталы-эффекты: вход меняет рендер, повторный вход убирает
    local EffectCount = 0
    local EffectCap = SuperMaze and 16 or 2
    for i = 1, LinkN do
        if Links[i] and not Links[i].Boundary and EffectCount < EffectCap and Rand() < 0.15 then
            Links[i].Effect = true
            EffectCount = EffectCount + 1
        end
    end

    -- радужный портал: вход телепортирует в случайный другой портал
    for i = 1, LinkN do
        if Links[i] and not Links[i].Boundary and not Links[i].Effect and Rand() < 0.12 then
            Links[i].Rainbow = true
            break
        end
    end

    -- список обычных порталов (возможные адресаты радужного)
    local NormalLinks = {}
    for i = 1, LinkN do
        if Links[i] and not Links[i].Boundary and not Links[i].Rainbow then
            NormalLinks[#NormalLinks + 1] = i
        end
    end

    -- стартовый адресат радужного (детерминирован от сида - одинаков у всех)
    for i = 1, LinkN do
        local L = Links[i]
        if L and L.Rainbow and #NormalLinks > 0 then
            local S = Seed + i * 131
            L.DestIdx = NormalLinks[(S % #NormalLinks) + 1]
            L.DestSide = math.floor(S / #NormalLinks) % 2
            L.DestStep = 0
        end
    end

    -- тупики (3+ стены) - места для Крайбёрда
    local DeadEnds = {}
    for y = 0, GH - 1 do
        for x = 0, GW - 1 do
            local B = Cells[y + 1][x + 1]
            local Cnt = 0
            if bit.band(B, WALL_N) ~= 0 then Cnt = Cnt + 1 end
            if bit.band(B, WALL_E) ~= 0 then Cnt = Cnt + 1 end
            if bit.band(B, WALL_S) ~= 0 then Cnt = Cnt + 1 end
            if bit.band(B, WALL_W) ~= 0 then Cnt = Cnt + 1 end
            if Cnt >= 3 then DeadEnds[#DeadEnds + 1] = { x, y } end
        end
    end

    -- объекты (детерминированы сидом); каждый на СВОЕЙ клетке, без наложений
    local Objects  = {}
    local ObjCells = {}
    -- объектов тоже больше на большой карте: иначе на 16384 клетках
    -- встречается один стул на весь лабиринт
    local ObjBase  = { ENT_TV, ENT_CHAIR, ENT_CHAIR, ENT_LAMP, ENT_BOX, ENT_BOX }
    local ObjPlan  = {}
    local ObjMul   = BigMaze and (SuperMaze and 144 or 12) or 1
    for m = 1, ObjMul do
        for _, T in ipairs(ObjBase) do ObjPlan[#ObjPlan + 1] = T end
    end
    for _, T in ipairs(ObjPlan) do
        local CX, CY = 0, 0
        for _ = 1, 50 do
            CX = math.floor(Rand() * GW)
            CY = math.floor(Rand() * GH)
            if not ObjCells[CX .. "," .. CY] then break end
        end
        ObjCells[CX .. "," .. CY] = true
        local Yaw = math.floor(Rand() * 4) * 90
        Objects[#Objects + 1] = { Type = T, X = (CX + 0.5) * CellSize, Y = (CY + 0.5) * CellSize, Yaw = Yaw }
    end

    local Spawns = {}
    for i = 1, SpawnN do
        local CX    = 0
        local CY    = 0
        local Tries = 0
        local Ok    = false
        while not Ok and Tries < 40 do
            Tries = Tries + 1
            CX = math.floor(Rand() * GW)
            CY = math.floor(Rand() * GH)
            Ok = true
            for _, S in ipairs(Spawns) do
                if math.abs(S[4] - CX) + math.abs(S[5] - CY) < 6 then Ok = false end
            end
        end
        Spawns[i] = { (CX + 0.5) * CellSize, (CY + 0.5) * CellSize, math.floor(Rand() * 4) * 90, CX, CY }
    end

    -- ==================================================================
    -- ВОРОТА: СЛУЧАЙНАЯ ТОЧКА ПО ВСЕЙ РЕШЁТКЕ.
    -- Замер исполнением настоящего Generate (tools/test_gate.js) показал, что
    -- позиция и раньше была не всегда в центре (сиды 12345/7/999/31337/424242
    -- дали (22,7) (30,20) (16,20) (11,23) (27,7)), но было две проблемы:
    --   * дистанция до спавна ЖЁСТКО 20 клеток: на 32x32 это почти полкарты,
    --     а на 128x128 удовлетворяется почти везде - ворота могли лечь рядом
    --     со спавном, то есть «не случайно» относительно размеров карты;
    --   * начальные GateCX/GateCY = центр карты, а фолбэк брал САМУЮ ДАЛЬНЮЮ
    --     клетку - это детерминированный угол, а не случайная точка.
    -- Теперь дистанция масштабируется, попыток больше, а запасной путь тоже
    -- случайный. Детерминизм сохранён: всё через seeded Rand().
    -- ==================================================================
    local GateCX, GateCY = nil, nil
    local GateMargin = SuperMaze and 15 or 2
    local GateGap = math.max(20, math.floor(GW * 0.6))   -- 32x32 -> 20, 128x128 -> 76
    local GateFound = false
    for _ = 1, 600 do
        -- отступ 2 клетки от краёв: на самой границе решётки грань заменена
        -- порталом тора, и ворота впритык к нему читались бы двусмысленно
        local CX = GateMargin + math.floor(Rand() * math.max(1, GW - GateMargin * 2))
        local CY = GateMargin + math.floor(Rand() * math.max(1, GH - GateMargin * 2))
        if math.abs(CX - Spawns[1][4]) + math.abs(CY - Spawns[1][5]) >= GateGap then
            local B = Cells[CY + 1][CX + 1]
            local OpenCnt = 0
            if bit.band(B, WALL_N) == 0 then OpenCnt = OpenCnt + 1 end
            if bit.band(B, WALL_E) == 0 then OpenCnt = OpenCnt + 1 end
            if bit.band(B, WALL_S) == 0 then OpenCnt = OpenCnt + 1 end
            if bit.band(B, WALL_W) == 0 then OpenCnt = OpenCnt + 1 end
            if OpenCnt >= 2 then
                GateCX, GateCY = CX, CY
                GateFound = true
                break
            end
        end
    end
    -- запасной путь 1: та же случайность, но без требования к дистанции
    -- (иначе на плотной карте ворота легли бы в детерминированный угол)
    if not GateFound then
        for _ = 1, 600 do
            local CX = GateMargin + math.floor(Rand() * math.max(1, GW - GateMargin * 2))
            local CY = GateMargin + math.floor(Rand() * math.max(1, GH - GateMargin * 2))
            if not (CX == Spawns[1][4] and CY == Spawns[1][5]) then
                local B = Cells[CY + 1][CX + 1]
                local OpenCnt = 0
                if bit.band(B, WALL_N) == 0 then OpenCnt = OpenCnt + 1 end
                if bit.band(B, WALL_E) == 0 then OpenCnt = OpenCnt + 1 end
                if bit.band(B, WALL_S) == 0 then OpenCnt = OpenCnt + 1 end
                if bit.band(B, WALL_W) == 0 then OpenCnt = OpenCnt + 1 end
                if OpenCnt >= 2 then
                    GateCX, GateCY = CX, CY
                    GateFound = true
                    break
                end
            end
        end
    end

    if not GateFound then
        -- запасной путь 2 (гарантированный): самая дальняя ячейка от спавна
        GateCX = math.floor(GW / 2)
        GateCY = math.floor(GH / 2)
        local BestD = -1
        for cy = GateMargin, GH - 1 - GateMargin do
            for cx = GateMargin, GW - 1 - GateMargin do
                local d = math.abs(cx - Spawns[1][4]) + math.abs(cy - Spawns[1][5])
                if d > BestD then
                    BestD = d
                    GateCX, GateCY = cx, cy
                end
            end
        end
    end
    local Gate = { X = (GateCX + 0.5) * CellSize, Y = (GateCY + 0.5) * CellSize, CX = GateCX, CY = GateCY }

    do
        if SuperMaze then
            local RingRadii = { 5, 9, 13 }
            local OpenEdge = function(X, Y, D)
                local V = DirVec[D]
                local NX, NY = X + V.x, Y + V.y
                if X < 0 or Y < 0 or X >= GW or Y >= GH or NX < 0 or NY < 0 or NX >= GW or NY >= GH then return end
                if LinkAt[LinkKey(X, Y, D)] then return end
                if bit.band(Cells[Y + 1][X + 1], D) ~= 0 then
                    Cells[Y + 1][X + 1] = Cells[Y + 1][X + 1] - D
                end
                if bit.band(Cells[NY + 1][NX + 1], DirOpp[D]) ~= 0 then
                    Cells[NY + 1][NX + 1] = Cells[NY + 1][NX + 1] - DirOpp[D]
                end
            end
            for ri = 1, #RingRadii do
                local R = RingRadii[ri]
                local RMin = (R - 0.5) * (R - 0.5)
                local RMax = (R + 0.5) * (R + 0.5)
                local RingSet = {}
                local Packed = {}
                local X1 = math.max(0, GateCX - R - 1)
                local X2 = math.min(GW - 1, GateCX + R + 1)
                local Y1 = math.max(0, GateCY - R - 1)
                local Y2 = math.min(GH - 1, GateCY + R + 1)
                for y = Y1, Y2 do
                    for x = X1, X2 do
                        local DX = x - GateCX
                        local DY = y - GateCY
                        local D2 = DX * DX + DY * DY
                        if D2 >= RMin and D2 <= RMax then
                            RingSet[x .. "," .. y] = true
                            Packed[#Packed + 1] = y * GW + x
                        end
                    end
                end
                for y = Y1, Y2 do
                    for x = X1, X2 do
                        if RingSet[x .. "," .. y] then
                            if RingSet[(x + 1) .. "," .. y] then OpenEdge(x, y, WALL_E) end
                            if RingSet[x .. "," .. (y + 1)] then OpenEdge(x, y, WALL_S) end
                        end
                    end
                end
                AddRoom(Packed)
            end
            local MaxR = RingRadii[#RingRadii]
            for si = 1, #DirList do
                local DSpoke = DirList[si]
                local V = DirVec[DSpoke]
                for step = 1, MaxR do
                    local X1 = GateCX + V.x * (step - 1)
                    local Y1 = GateCY + V.y * (step - 1)
                    local X2 = GateCX + V.x * step
                    local Y2 = GateCY + V.y * step
                    if X2 >= 0 and Y2 >= 0 and X2 < GW and Y2 < GH then
                        OpenEdge(X1, Y1, DSpoke)
                    end
                end
            end
        end
    end

    -- ==================================================================
    -- 5 ДЕТАЛЕЙ (15 НА 512x512): ПОЛНОСТЬЮ СЛУЧАЙНЫЕ ПОЗИЦИИ ПО ВСЕМУ ЛАБИРИНТУ
    -- ==================================================================
    -- БЫЛО: PartRegions = { {0,0,15,15}, {16,0,31,15}, {0,16,15,31},
    --                       {16,16,31,31}, {8,8,23,23} }
    -- границы ЖЁСТКО зашиты под решётку 32x32. В гигантском лабиринте
    -- 128x128 все пять «регионов» попадали в левый верхний угол 32x32,
    -- поэтому все артефакты оказывались в одной области карты - ровно тот
    -- баг, что видно на полной карте.
    -- Вторая причина кучности: 70% кандидатов брались из DeadEnds всей карты,
    -- но затем отсеивались проверкой InReg, поэтому за 50 попыток часто не
    -- находилось ничего и срабатывал fallback - тоже ограниченный регионом.
    --
    -- СТАЛО: региона нет вообще, кандидат - любая клетка решётки GW x GH.
    -- Ограничения оставлены только содержательные и они МАСШТАБИРУЮТСЯ вместе
    -- с картой (иначе на 128x128 «10 клеток» - это ничто):
    --   * не на клетке Ворот и не на клетках порталов;
    --   * не ближе GateGap клеток к Воротам и к первой точке спавна;
    --   * не ближе PartGap клеток к другим деталям.
    -- ДЕТАЛЕЙ: 5 на обычной/128-карте, 15 на 512x512 (SuperMaze).
    -- Сервер берёт количество из #GMM.Maze.Current.Parts, поэтому оно всегда
    -- совпадает с тем, что сгенерировано здесь. После основной попытки идут
    -- два запасных пути с ослаблением требований и в конце - честный перебор
    -- всех клеток решётки.
    -- Всё через seeded Rand(): сервер и клиенты получают одинаковые позиции.
    -- ==================================================================
    local Parts = {}
    local UsedCells = {}
    UsedCells[GateCX .. "," .. GateCY] = true
    -- артефакты не ставим в клетки порталов (углы-порталы = зона на виду)
    for _, L in ipairs(Links) do
        UsedCells[L.x1 .. "," .. L.y1] = true
        UsedCells[L.x2 .. "," .. L.y2] = true
    end

    local GateGap = math.max(10, math.floor(GW / 3))   -- 32 -> 10, 128 -> 42, 512 -> 170
    local PartGap = math.max(8, math.floor(GW / 4))    -- 32 -> 8,  128 -> 32, 512 -> 128

    for i = 1, (SuperMaze and 15 or 5) do
        local PCX, PCY = nil, nil

        -- основная попытка: случайная клетка ВЕЗДЕ, 70% шансов взять тупик
        -- (там деталь интереснее искать), все проверки - по всей решётке
        for _ = 1, 400 do
            local Cand
            if #DeadEnds > 0 and Rand() < 0.7 then
                Cand = DeadEnds[1 + math.floor(Rand() * #DeadEnds)]
            else
                Cand = { math.floor(Rand() * GW), math.floor(Rand() * GH) }
            end
            local K = Cand[1] .. "," .. Cand[2]
            if not UsedCells[K]
                    and math.abs(Cand[1] - GateCX) + math.abs(Cand[2] - GateCY) >= GateGap
                    and math.abs(Cand[1] - Spawns[1][4]) + math.abs(Cand[2] - Spawns[1][5]) >= GateGap then
                local FarFromParts = true
                for _, PP in ipairs(Parts) do
                    if math.abs(PP.CX - Cand[1]) + math.abs(PP.CY - Cand[2]) < PartGap then FarFromParts = false end
                end
                if FarFromParts then
                    PCX, PCY = Cand[1], Cand[2]
                    UsedCells[K] = true
                    break
                end
            end
        end

        -- запасной путь 1: без требования «дальше от Ворот/спавна/других деталей»
        if PCX == nil then
            for _ = 1, 400 do
                local CX = math.floor(Rand() * GW)
                local CY = math.floor(Rand() * GH)
                local K = CX .. "," .. CY
                if not UsedCells[K] and not (CX == GateCX and CY == GateCY) then
                    PCX, PCY = CX, CY
                    UsedCells[K] = true
                    break
                end
            end
        end

        -- запасной путь 2: честный перебор решётки (деталей должно быть всего Parts)
        if PCX == nil then
            for cy = 0, GH - 1 do
                for cx = 0, GW - 1 do
                    if PCX == nil and UsedCells[cx .. "," .. cy] == nil then
                        PCX, PCY = cx, cy
                        UsedCells[cx .. "," .. cy] = true
                    end
                end
            end
        end

        Parts[i] = { X = (PCX + 0.5) * CellSize, Y = (PCY + 0.5) * CellSize, CX = PCX, CY = PCY }
    end

    -- мерцающие ворота: ТОЛЬКО в коридорах (клетка с ровно 2 открытыми гранями),
    -- почаще (до 22 шт, шанс 5%). Когда «закрыты» - стена с рендером ворот.
    local Flicker = {}
    local FlickerAt = {}
    local FlickerCount = 0
    local FlickerMax = SuperMaze and 80 or 22
    for y = 0, GH - 1 do
        for x = 0, GW - 1 do
            local B = Cells[y + 1][x + 1]
            local OpenCnt = 0
            if bit.band(B, WALL_N) == 0 then OpenCnt = OpenCnt + 1 end
            if bit.band(B, WALL_E) == 0 then OpenCnt = OpenCnt + 1 end
            if bit.band(B, WALL_S) == 0 then OpenCnt = OpenCnt + 1 end
            if bit.band(B, WALL_W) == 0 then OpenCnt = OpenCnt + 1 end
            if OpenCnt == 2 then
                for _, D in ipairs(DirList) do
                    if FlickerCount < FlickerMax and bit.band(B, D) == 0 and not LinkAt[LinkKey(x, y, D)] and Rand() < 0.05 then
                        local V = DirVec[D]
                        local NX, NY = x + V.x, y + V.y
                        if NX >= 0 and NY >= 0 and NX < GW and NY < GH and bit.band(Cells[NY + 1][NX + 1], DirOpp[D]) == 0 then
                            FlickerCount = FlickerCount + 1
                            local F = { X = x, Y = y, D = D, Period = 2.5 + Rand() * 3, Phase = Rand() * 8, Duty = 0.5 }
                            Flicker[#Flicker + 1] = F
                            FlickerAt[LinkKey(x, y, D)] = F
                            FlickerAt[LinkKey(NX, NY, DirOpp[D])] = F
                        end
                    end
                end
            end
        end
    end

    local SpriteOrder = {}
    for i = 1, 15 do SpriteOrder[i] = i end
    for i = 15, 2, -1 do
        local j = 1 + math.floor(Rand() * i)
        SpriteOrder[i], SpriteOrder[j] = SpriteOrder[j], SpriteOrder[i]
    end
    for i = 1, #Parts do
        Parts[i].Sprite = SpriteOrder[i]
    end

    return {
        Seed     = Seed,
        Big      = BigMaze,   -- 128x128 / 512x512: клиент по нему включает свою палитру
        Super    = SuperMaze,
        W        = GW,
        H        = GH,
        Cells    = Cells,
        Links    = Links,
        LinkAt   = LinkAt,
        DeadEnds = DeadEnds,
        Objects  = Objects,
        ObjCells = ObjCells,
        NormalLinks = NormalLinks,
        Flicker  = Flicker,
        FlickerAt = FlickerAt,
        Spawns   = Spawns,
        Gate     = Gate,
        Parts    = Parts,
        Rooms    = Rooms,   -- прямоугольники комнат: вход в комнату изучает её всю
        SectorMusicSpeeds = SuperMaze and GMM.Maze.BuildSectorMusicSpeeds(Seed) or nil,
    }
end

-- материализация мерцающих ворот в биты стен (детерминированно по CurTime,
-- одинаково на клиенте и сервере). Вызывается из Move/Update/AITick.
-- Детерминированный «случайный» число 0..1 по паре целых. ТОЛЬКО целочисленная
-- арифметика (никаких math.sin и math.random): результат бит-в-бит одинаков на
-- сервере и на всех клиентах. Это обязательно, потому что мерцающие ворота
-- материализуются в биты стен (M.Cells) и влияют на коллизии и на рейкаст -
-- при расхождении стены разъехались бы между сервером и клиентом.
-- Все промежуточные значения < 2^53, поэтому double хранит их точно.
local DetRand = function(A, B)
    -- ВАЖНО: это ДОЛЖЕН БЫТЬ HASH, а не линейная функция от B.
    -- Прошлая версия  (A*73856093 + B*19349663) % p  ->  *48271 % p  при
    -- последовательных B давала АРИФМЕТИЧЕСКУЮ ПРОГРЕССИЮ: разница между
    -- соседними циклами была постоянной, а умножение по модулю прогрессию
    -- сохраняет. Поэтому длительности ворот не были случайными - они ползли
    -- монотонно вверх или вниз, пока не завились (ровно то, что ты видел:
    -- «постепенно уменьшающееся»).
    -- Теперь два раунда «умножить по модулю + xor-сдвиг»: xor-сдвиг нелинеен,
    -- он и разрывает прогрессию, поэтому соседние циклы не коррелируют.
    -- Все промежуточные значения < 2^53 -> арифметика точная и бит-в-бит
    -- одинаковая на сервере и клиентах (ворота материализуются в биты стен).
    local H = (A * 20261 + B) % 2147483647
    H = (H * 48271) % 2147483647
    H = bit.bxor(H, math.floor(H / 32768))
    H = (H * 69621) % 2147483647
    H = bit.bxor(H, math.floor(H / 1024))
    return H / 2147483647
end

GMM.Maze.UpdateFlicker = function(M)
    if not M or not M.Flicker then return end
    local T = CurTime()
    for i = 1, #M.Flicker do
        local F = M.Flicker[i]

        -- ==============================================================
        -- РАСПИСАНИЕ СО СЛУЧАЙНЫМИ ДЛИТЕЛЬНОСТЯМИ (0.5 .. 5 с)
        -- ==============================================================
        -- БЫЛО:  cyc = (T + Phase) % Period;  solid = cyc < Period * Duty
        --        -> закрыто и открыто ВСЕГДА по Period * 0.5, то есть
        --           одинаково каждый цикл (Period был 2.5..5.5, Duty 0.5).
        -- СТАЛО: длительность закрытого и открытого состояния выбирается
        --        ЗАНОВО КАЖДЫЙ ЦИКЛ, независимо друг от друга, в диапазоне
        --        0.5..5 с:  dur = 0.5 + DetRand(i, Cycle) * 4.5
        -- Расписание событийное и абсолютно детерминированное: отсчёт всегда
        -- от абсолютного F.Phase, шаг - фиксированная функция номера цикла.
        -- Поэтому состояние ворот в момент T - ЧИСТАЯ ФУНКЦИЯ T: не зависит
        -- ни от частоты кадров, ни от того, когда игрок зашёл на сервер.
        -- Догоняющий цикл ограничен снизу 0.5 с на интервал: даже за сутки
        -- аптайма это ~1700 итераций на ворота, и они выполняются ОДИН раз
        -- при инициализации, дальше 0-1 итерация на кадр.
        -- ==============================================================
        if F.NextT == nil then
            F.Cycle = 0
            F.Solid = true
            F.NextT = F.Phase + 0.5 + DetRand(i, 0) * 4.5
        end
        local Guard = 0
        while T >= F.NextT and Guard < 200000 do
            F.Cycle = F.Cycle + 1
            F.Solid = not F.Solid
            F.NextT = F.NextT + 0.5 + DetRand(i, F.Cycle) * 4.5
            Guard = Guard + 1
        end

        local solid = (F.Solid == true)
        local V = DirVec[F.D]
        local NX, NY = F.X + V.x, F.Y + V.y
        if solid then
            M.Cells[F.Y + 1][F.X + 1] = bit.bor(M.Cells[F.Y + 1][F.X + 1], F.D)
            M.Cells[NY + 1][NX + 1] = bit.bor(M.Cells[NY + 1][NX + 1], DirOpp[F.D])
        else
            M.Cells[F.Y + 1][F.X + 1] = bit.band(M.Cells[F.Y + 1][F.X + 1], bit.bnot(F.D))
            M.Cells[NY + 1][NX + 1] = bit.band(M.Cells[NY + 1][NX + 1], bit.bnot(DirOpp[F.D]))
        end
    end
end

-- попала ли колонка в мерцающую (закрытую) грань - для рендера ворот
GMM.Maze.IsFlickerHit = function(M, HX, HY, Side, DX, DY, IsLink)
    if IsLink or HX < 0 or not M.FlickerAt then return false end
    local FD
    if Side == 0 then FD = (DX > 0) and WALL_E or WALL_W else FD = (DY > 0) and WALL_S or WALL_N end
    return M.FlickerAt[LinkKey(HX, HY, FD)] ~= nil
end

-- ----------------------------------------------------------------------
-- Портальный переход: сохраняет боковую позицию и поворачивает направление.
-- Возвращает: NewOX, NewOY, NewDX, NewDY, TurnDelta
-- ----------------------------------------------------------------------
-- случайный выход обычного портала; детерминирован по Seed, чтобы предикция
-- клиента и сервер выбрали ОДИН и тот же адресат (без рассинхрона)
GMM.Maze.RandomExit = function(M, Seed)
    local List = M.NormalLinks
    if List == nil or #List == 0 then return nil end
    local Idx = (Seed % #List) + 1
    local L = M.Links[List[Idx]]
    if not L then return nil end
    if math.floor(Seed / #List) % 2 == 0 then
        return L.x1, L.y1, L.dir1
    end
    return L.x2, L.y2, L.dir2
end

-- сменить адресата радужного портала (детерминированно по сиду и шагу).
-- Сервер вызывает после перехода и шлёт клиенту; клиент применяет из net.
GMM.Maze.AdvanceRainbow = function(M, LinkIndex, Step)
    local L = M.Links[LinkIndex]
    if not L or not L.Rainbow then return end
    local List = M.NormalLinks
    if not List or #List == 0 then return end
    local S = M.Seed + LinkIndex * 131 + Step * 7919
    L.DestIdx = List[(S % #List) + 1]
    L.DestSide = math.floor(S / #List) % 2
    L.DestStep = Step
end

GMM.Maze.PortalTransform = function(M, LinkIndex, EX, EY, EDir, CrossX, CrossY, DirX, DirY, Inset)
    local L = M.Links[LinkIndex]
    if not L then return CrossX, CrossY, DirX, DirY, 0 end
    local TX, TY, TDir
    if L.Rainbow then
        -- радужный портал: текущий постоянный адресат (знает, куда телепортирует)
        local DL = M.Links[L.DestIdx or 0]
        if not DL then return CrossX, CrossY, DirX, DirY, 0 end
        if (L.DestSide or 0) == 0 then
            TX, TY, TDir = DL.x1, DL.y1, DL.dir1
        else
            TX, TY, TDir = DL.x2, DL.y2, DL.dir2
        end
    elseif L.x1 == EX and L.y1 == EY and L.dir1 == EDir then
        TX, TY, TDir = L.x2, L.y2, L.dir2
    else
        TX, TY, TDir = L.x1, L.y1, L.dir1
    end

    -- центры входной и выходной граней
    local FcX = (EX + 0.5) * CellSize + DirVec[EDir].x * CellSize * 0.5
    local FcY = (EY + 0.5) * CellSize + DirVec[EDir].y * CellSize * 0.5
    local EcX = (TX + 0.5) * CellSize + DirVec[TDir].x * CellSize * 0.5
    local EcY = (TY + 0.5) * CellSize + DirVec[TDir].y * CellSize * 0.5

    local Delta = Wrap180(DirAngle[DirOpp[TDir]] - DirAngle[EDir])
    local Rad   = math.rad(Delta)
    local CosD  = math.cos(Rad)
    local SinD  = math.sin(Rad)

    -- ПОЛНЫЙ 2D-поворот смещения от центра грани (а не сырая доля t):
    -- так боковая сторона не зеркалится, и луч совпадает с призраками
    local OffX = CrossX - FcX
    local OffY = CrossY - FcY
    local RotX = OffX * CosD - OffY * SinD
    local RotY = OffX * SinD + OffY * CosD
    local NewOX = EcX + RotX - DirVec[TDir].x * Inset
    local NewOY = EcY + RotY - DirVec[TDir].y * Inset

    local NewDX = DirX * CosD - DirY * SinD
    local NewDY = DirX * SinD + DirY * CosD

    return NewOX, NewOY, NewDX, NewDY, Delta
end

-- ----------------------------------------------------------------------
-- DDA-рейкаст по решётке. Лучи проходят сквозь узлы (поворачиваются) и
-- заворачиваются через тор. SeenGrid (опц.) помечает просмотренные ячейки.
-- Возвращает: Dist, Side (0=X,1=Y), IsLink, HitX, HitY
-- ----------------------------------------------------------------------
GMM.Maze.CastRay = function(M, OX, OY, DX, DY, SeenGrid, Solid, PassBuf, FlickBuf)
    -- PassBuf (опц.): плоский список проходов сквозь узлы [dist, link, ...]
    if PassBuf then PassBuf.n = 0 end
    -- FlickBuf (опц.): ближайшая ОТКРЫтая мерцающая грань (для верхней планки)
    if FlickBuf then FlickBuf.n = 0 end
    local Accum = 0
    local FirstLink = 0
    local WrappedAny = false
    local LinkDepth = 0
    local CX, CY, StepX, StepY, DeltaX, DeltaY, SideX, SideY
    local NeedInit = true
    local SpanX = M.W * CellSize
    local SpanY = M.H * CellSize

    for _ = 1, MaxRaySteps do
        if NeedInit then
            CX = math.floor(OX / CellSize)
            CY = math.floor(OY / CellSize)
            CX = ((CX % M.W) + M.W) % M.W
            CY = ((CY % M.H) + M.H) % M.H
            StepX, StepY = 0, 0
            DeltaX, DeltaY = 1e9, 1e9
            SideX, SideY = 1e9, 1e9
            if DX > 0 then
                StepX  = 1
                DeltaX = CellSize / DX
                SideX  = ((CX + 1) * CellSize - OX) / DX
            elseif DX < 0 then
                StepX  = -1
                DeltaX = -CellSize / DX
                SideX  = (CX * CellSize - OX) / DX
            end
            if DY > 0 then
                StepY  = 1
                DeltaY = CellSize / DY
                SideY  = ((CY + 1) * CellSize - OY) / DY
            elseif DY < 0 then
                StepY  = -1
                DeltaY = -CellSize / DY
                SideY  = (CY * CellSize - OY) / DY
            end
            NeedInit = false
        end

        local Side, PX, PY, DBit, Dist
        if SideX < SideY then
            PX   = CX
            PY   = CY
            CX   = CX + StepX
            Side = 0
            DBit = (StepX > 0) and WALL_E or WALL_W
            Dist = SideX
            SideX = SideX + DeltaX
        else
            PX   = CX
            PY   = CY
            CY   = CY + StepY
            Side = 1
            DBit = (StepY > 0) and WALL_S or WALL_N
            Dist = SideY
            SideY = SideY + DeltaY
        end

        -- стена/узел на пересекаемой грани (PX,PY,DBit). Границы карты - такие
        -- же порталы (на противоположную сторону), поэтому грань проверяется
        -- ДО заворота: единый механизм для всех порталов, без двух типов.
        local Bits = M.Cells[PY + 1][PX + 1]
        if bit.band(Bits, DBit) ~= 0 then
            return Accum + Dist, Side, false, PX, PY, FirstLink
        end
        local LI = M.LinkAt[LinkKey(PX, PY, DBit)]
        if LI then
            if Solid then
                -- прямой взгляд: портал = стена (за ним видны только фантомы)
                return Accum + Dist, Side, true, PX, PY, 0
            end
            if LinkDepth >= 3 then
                -- максимальная вложенность 3: четвёртый и дальше - глухая грань
                return Accum + Dist, Side, true, PX, PY, 0
            end
            LinkDepth = LinkDepth + 1
            if FirstLink == 0 then FirstLink = LI end
            if PassBuf then
                PassBuf.n = PassBuf.n + 1
                PassBuf[PassBuf.n * 2 - 1] = Accum + Dist
                PassBuf[PassBuf.n * 2] = LI
            end
            local CrossX = OX + DX * Dist
            local CrossY = OY + DY * Dist
            Accum = Accum + Dist
            OX, OY, DX, DY = GMM.Maze.PortalTransform(M, LI, PX, PY, DBit, CrossX, CrossY, DX, DY, 0.01)
            NeedInit = true
        else
            -- открытая внутренняя грань: продолжаем; запасной заворот тора
            if FlickBuf and FlickBuf.n == 0 and M.FlickerAt and M.FlickerAt[LinkKey(PX, PY, DBit)] then
                FlickBuf.n = 1
                FlickBuf[1] = Accum + Dist
            end
            if CX < 0 then CX = M.W - 1
            elseif CX >= M.W then CX = 0 end
            if CY < 0 then CY = M.H - 1
            elseif CY >= M.H then CY = 0 end
        end

        if SeenGrid and SeenGrid[CY + 1][CX + 1] == 0 then
            SeenGrid[CY + 1][CX + 1] = 1
        end
    end

    return TraceDistance, 0, false, -1, -1, FirstLink
end

-- ----------------------------------------------------------------------
-- Коллизии: движение по осям, скольжение, бесшовные узлы, тор
-- ----------------------------------------------------------------------
GMM.Maze.MoveAxis = function(M, PX, PY, Axis, Delta, Now, LastLink, Phase)
    local SpanX = M.W * CellSize
    local SpanY = M.H * CellSize
    PX = ((PX % SpanX) + SpanX) % SpanX
    PY = ((PY % SpanY) + SpanY) % SpanY
    local Tent = (Axis == 0) and PX + Delta or PY + Delta
    local Span = (Axis == 0) and SpanX or SpanY

    local NX, NY = PX, PY
    if Axis == 0 then NX = Tent else NY = Tent end

    local OCX = math.floor(PX / CellSize)
    local OCY = math.floor(PY / CellSize)
    local CX  = math.floor(NX / CellSize)
    local CY  = math.floor(NY / CellSize)

    -- фаза: сквозь всё, заворот тора (коллизии и узлы выключены)
    if Phase then
        if Axis == 0 then NX = ((NX % Span) + Span) % Span else NY = ((NY % Span) + Span) % Span end
        return NX, NY, false, LastLink
    end

    if CX == OCX and CY == OCY then
        return NX, NY, false, LastLink
    end

    local DBit
    if Axis == 0 then
        DBit = (CX > OCX) and WALL_E or WALL_W
    else
        DBit = (CY > OCY) and WALL_S or WALL_N
    end

    -- портал (включая границы карты): телепорт БЕЗ столкновения
    local LinkIndex = M.LinkAt[LinkKey(OCX, OCY, DBit)]
    if LinkIndex then
        if Now - LastLink >= LinkCooldown then
            local CrossX, CrossY, Overshoot
            if Axis == 0 then
                local EdgeX = (DBit == WALL_E) and (OCX + 1) * CellSize or OCX * CellSize
                CrossX = EdgeX
                CrossY = PY
                Overshoot = math.abs(NX - EdgeX)
            else
                local EdgeY = (DBit == WALL_S) and (OCY + 1) * CellSize or OCY * CellSize
                CrossX = PX
                CrossY = EdgeY
                Overshoot = math.abs(NY - EdgeY)
            end
            -- выходим ДОСТАТОЧНО глубоко в новую клетку (не впритык к грани),
            -- чтобы продолжение движения не возвращало сразу обратно в портал
            -- ВАЖНО: угол поворота - ПЯТЫЙ возврат PortalTransform
            -- (NewOX, NewOY, NewDX, NewDY, Delta). Раньше брали 3-й (NewDX) -
            -- из-за этого повороты были «сломаны» (крошечный угол вместо 90/180).
            local NewX, NewY, _, _, NewDelta = GMM.Maze.PortalTransform(M, LinkIndex, OCX, OCY, DBit, CrossX, CrossY, 0, 0, math.max(Overshoot + 0.5, PlayerRadius + 6))
            -- тор: выход портала на краю карты может вынести координату за сетку.
            -- Без заворота следующий тик падает на M.Cells[nil], хук Move ломается
            -- каждый кадр и игрока клинит в стене.
            local SpanX = M.W * CellSize
            local SpanY = M.H * CellSize
            NewX = ((NewX % SpanX) + SpanX) % SpanX
            NewY = ((NewY % SpanY) + SpanY) % SpanY
            GMM.Maze.Event.Index = LinkIndex
            GMM.Maze.Event.X     = OCX
            GMM.Maze.Event.Y     = OCY
            GMM.Maze.Event.Dir   = DBit
            GMM.Maze.Event.Delta = NewDelta
            return NewX, NewY, true, Now
        end
        -- кулдаун: проходим насквозь БЕЗ стены (никакого удара о портал)
        if Axis == 0 then NX = ((NX % Span) + Span) % Span else NY = ((NY % Span) + Span) % Span end
        return NX, NY, false, LastLink
    end

    local Row  = M.Cells[OCY + 1]
    local Bits = Row and Row[OCX + 1]
    if Bits == nil then
        -- страховка: координата вне сетки - заворот в тор вместо краша хука
        local SpanX = M.W * CellSize
        local SpanY = M.H * CellSize
        NX = ((NX % SpanX) + SpanX) % SpanX
        NY = ((NY % SpanY) + SpanY) % SpanY
        return NX, NY, false, LastLink
    end
    if bit.band(Bits, DBit) ~= 0 then
        if Axis == 0 then
            if CX > OCX then NX = (OCX + 1) * CellSize - PlayerRadius
            else NX = OCX * CellSize + PlayerRadius end
        else
            if CY > OCY then NY = (OCY + 1) * CellSize - PlayerRadius
            else NY = OCY * CellSize + PlayerRadius end
        end
        return NX, NY, false, LastLink
    end

    -- запасной заворот тора (открытая грань без портала)
    if Axis == 0 then NX = ((NX % Span) + Span) % Span else NY = ((NY % Span) + Span) % Span end
    return NX, NY, false, LastLink
end

GMM.Maze.MoveStep = function(M, PX, PY, VX, VY, Dt, Now, LastLink, Phase, Airborne)
    local SpanX = M.W * CellSize
    local SpanY = M.H * CellSize
    PX = ((PX % SpanX) + SpanX) % SpanX
    PY = ((PY % SpanY) + SpanY) % SpanY
    local NX, NY, HasLink, NewLast = GMM.Maze.MoveAxis(M, PX, PY, 0, VX * Dt, Now, LastLink, Phase)
    if HasLink then return NX, NY, true, NewLast end

    NX, NY, HasLink, NewLast = GMM.Maze.MoveAxis(M, NX, NY, 1, VY * Dt, Now, NewLast, Phase)
    if HasLink then return NX, NY, true, NewLast end

    if not Phase then
        if NX < 0 or NX >= SpanX then NX = ((NX % SpanX) + SpanX) % SpanX end
        if NY < 0 or NY >= SpanY then NY = ((NY % SpanY) + SpanY) % SpanY end
        -- дожим радиуса к внутренним стенам текущей ячейки (граница открыта);
        -- в фазе не зажимаем, а по окончании фазы он выталкивает из стены
        local CX   = math.floor(NX / CellSize)
        local CY   = math.floor(NY / CellSize)
        local Bits = InternalBits(M, CX, CY)
        local X0   = CX * CellSize
        local Y0   = CY * CellSize
        if bit.band(Bits, WALL_W) ~= 0 and NX < X0 + PlayerRadius then NX = X0 + PlayerRadius end
        if bit.band(Bits, WALL_E) ~= 0 and NX > X0 + CellSize - PlayerRadius then NX = X0 + CellSize - PlayerRadius end
        if bit.band(Bits, WALL_N) ~= 0 and NY < Y0 + PlayerRadius then NY = Y0 + PlayerRadius end
        if bit.band(Bits, WALL_S) ~= 0 and NY > Y0 + CellSize - PlayerRadius then NY = Y0 + CellSize - PlayerRadius end
    end

    -- небольшие коллайдеры по центру объектов: об них можно удариться,
    -- но в прыжке (Airborne) и в фазе коллизии нет - можно перепрыгнуть
    if not Phase and not Airborne then
        local Solids = SERVER and GMM.Maze.Entities or GMM.Maze.ClientEnts
        -- кубический (AABB) коллайдер покрупнее: выталкиваем по оси наименьшего
        -- проникновения; в прыжке/фазе коллизии нет - можно перепрыгнуть
        local Half = 32
        for oi = 1, #M.Objects do
            local O = M.Objects[oi]
            local DX = NX - O.X
            local DY = NY - O.Y
            local AX = math.abs(DX)
            local AY = math.abs(DY)
            if AX < Half and AY < Half then
                if AX > AY then
                    NX = O.X + (DX >= 0 and Half or -Half)
                else
                    NY = O.Y + (DY >= 0 and Half or -Half)
                end
            end
        end
        if Solids then
            for _, E in pairs(Solids) do
                if E.Type == ENT_TOILET or E.Type == ENT_CARDBOARD then
                    local DX = NX - E.X
                    local DY = NY - E.Y
                    local AX = math.abs(DX)
                    local AY = math.abs(DY)
                    if AX < Half and AY < Half then
                        if AX > AY then
                            NX = E.X + (DX >= 0 and Half or -Half)
                        else
                            NY = E.Y + (DY >= 0 and Half or -Half)
                        end
                    end
                end
            end
        end
    end

    return NX, NY, false, NewLast
end

GMM.Maze.LinkDelta = function(M, LinkIndex, EX, EY, EDir)
    local L = M.Links[LinkIndex]
    if not L then return 0 end
    local ExitDir = L.dir1
    if L.x1 == EX and L.y1 == EY and L.dir1 == EDir then
        ExitDir = L.dir2
    end
    return Wrap180(DirAngle[DirOpp[ExitDir]] - DirAngle[EDir])
end

-- укрытия у стены НЕТ: монстр достаёт игрока везде. Если монстр и игрок
-- на одной клетке, монстр движется ПРЯМО к игроку (см. блок движения в AITick).
-- <<<< [SECTION:CORE] <<<<

-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- ДВИЖЕНИЕ - общий код сервера и клиентской предикции (Move/FinishMove)
-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- >>>> [SECTION:MOVE] >>>>
-- ======================================================================
-- ДВИЖЕНИЕ: общий код для сервера и клиента (нативная предикция GMod)
-- ======================================================================

local Spawned       = {}
local LinkCooldowns = {}
local PendingTurns  = {}

-- реализации подставляют сервер (if SERVER) и клиент (IIFE); по умолчанию выключены
GMM.Maze.Phasing = GMM.Maze.Phasing or function() return false end
GMM.Maze.OnPredictedTurn = GMM.Maze.OnPredictedTurn or function() end
GMM.Maze.Hop = GMM.Maze.Hop or {}
GMM.Maze.HopWas = GMM.Maze.HopWas or {}
GMM.Maze.HopStacks = GMM.Maze.HopStacks or {}
GMM.Maze.HopLast = GMM.Maze.HopLast or {}
GMM.Maze.AirUntil = GMM.Maze.AirUntil or {}
GMM.Maze.Crouching = GMM.Maze.Crouching or {}
GMM.Maze.GlitchLevel = GMM.Maze.GlitchLevel or {}
GMM.Maze.ClientHop = GMM.Maze.ClientHop or { Until = 0, Stacks = 0, Last = 0 }
GMM.Maze.Invert = GMM.Maze.Invert or false

hook.Add("Move", "gmm_Maze_Move", function(Ply, Mv)
    if not GMM.Maze.Current then return end
    GMM.Maze.UpdateFlicker(GMM.Maze.Current)
    if SERVER then
        if not Spawned[Ply] or not Ply:Alive() then return end
    else
        if Ply ~= LocalPlayer() or not Ply:Alive() then return end
    end

    -- мёртв ИЛИ вошёл в финальные Ворота: управление заблокировано
    -- (оба реалма, предикция совпадает - иначе была бы резина)
    if GMM.Maze.Dead[Ply] or GMM.Maze.Won[Ply] then
        Mv:SetForwardSpeed(0)
        Mv:SetSideSpeed(0)
        Mv:SetUpSpeed(0)
        Mv:SetButtons(0)
        return
    end

    -- bunny hop + присед-скрытность (состояние на игрока, детерминировано
    -- по кнопкам и времени - предикция клиента и сервер совпадают)
    local Now = CurTime()
    local JumpNow = bit.band(Mv:GetButtons(), IN_JUMP) ~= 0
    local DuckNow = bit.band(Mv:GetButtons(), IN_DUCK) ~= 0
    GMM.Maze.Crouching[Ply] = DuckNow
    local HopUntil = GMM.Maze.Hop[Ply] or 0
    local HopStacks = GMM.Maze.HopStacks[Ply] or 0
    local HopLast = GMM.Maze.HopLast[Ply] or 0
    -- ==================================================================
    -- НАСТРОЙКИ BUNNY HOP. Общие для сервера и клиентской предикции:
    -- зеркало в UpdateCamera ОБЯЗАНО держать те же числа, иначе надпись
    -- «BUNNY HOP ×N / СИЛА N/8» разойдётся с реальной скоростью.
    --   окно цепочки   1.6 с (было 0.7) - в 2 раза больше времени на след. прыжок
    --   интервал       0.22 с (было 0.5) - не надо ловить ритм, можно просто жать
    --   буфер нажатия  0.45 с - прыжок ДО приземления не теряется
    -- ==================================================================
    GMM.Maze.HopBuffer = GMM.Maze.HopBuffer or {}

    if JumpNow and not GMM.Maze.HopWas[Ply] then
        -- любой свежий прыжок = окно полёта: коллайдеры объектов выключены
        GMM.Maze.AirUntil[Ply] = Now + 0.55
        if Now - HopLast >= 0.22 then
            if Now < HopUntil then HopStacks = math.min(HopStacks + 1, 8) else HopStacks = 1 end
            HopUntil = Now + 1.6
            GMM.Maze.HopLast[Ply] = Now
            GMM.Maze.HopBuffer[Ply] = nil
        else
            -- ПРЫЖОК ДО ПРИЗЕМЛЕНИЯ: нажал пробел раньше, чем прошёл интервал
            -- (ещё в воздухе / сразу после отрыва). Нажатие НЕ выбрасывается, а
            -- кладётся в буфер и засчитается само, как только интервал пройдёт.
            GMM.Maze.HopBuffer[Ply] = Now
        end
    end

    -- разбор буфера: «ранний» пробел превращается в прыжок автоматически,
    -- поэтому в такт попадать не надо - можно просто жать пробел
    local BufAt = GMM.Maze.HopBuffer[Ply]
    if BufAt ~= nil then
        if Now - BufAt > 0.45 then
            -- нажатие протухло: не даём старым нажатиям выстреливать позже
            GMM.Maze.HopBuffer[Ply] = nil
        elseif Now - HopLast >= 0.22 then
            if Now < HopUntil then HopStacks = math.min(HopStacks + 1, 8) else HopStacks = 1 end
            HopUntil = Now + 1.6
            GMM.Maze.HopLast[Ply] = Now
            GMM.Maze.AirUntil[Ply] = Now + 0.55
            GMM.Maze.HopBuffer[Ply] = nil
        end
    end

    if Now > HopUntil then HopStacks = 0 end
    GMM.Maze.HopWas[Ply] = JumpNow
    GMM.Maze.Hop[Ply] = HopUntil
    GMM.Maze.HopStacks[Ply] = HopStacks
    local HopMul = 1 + HopStacks * 0.12

    local F = Mv:GetForwardSpeed()
    local S = Mv:GetSideSpeed()
    if F == 0 and S == 0 then return end

    -- нормализуем направление и применяем свою скорость (Shift = бег)
    local Len = math.sqrt(F * F + S * S)
    if Len > 0 then
        F = F / Len
        S = S / Len
    end

    local Speed = WalkSpeed
    if bit.band(Mv:GetButtons(), IN_SPEED) ~= 0 then
        Speed = SprintSpeed
    end
    -- bunny hop ускоряет (цепочка прыжков держит окно), присед замедляет
    Speed = Speed * HopMul
    if DuckNow then Speed = Speed * 0.5 end

    local Yaw  = math.rad(Ply:EyeAngles().y)
    local CosY = math.cos(Yaw)
    local SinY = math.sin(Yaw)
    local VX   = (CosY * F + SinY * S) * Speed
    local VY   = (SinY * F - CosY * S) * Speed

    local Phase = GMM.Maze.Phasing(Ply)
    local Airborne = CurTime() < (GMM.Maze.AirUntil[Ply] or 0)
    local Pos = Mv:GetOrigin()
    local NX, NY, HasLink, NewLast = GMM.Maze.MoveStep(
            GMM.Maze.Current, Pos.x, Pos.y, VX, VY,
            engine.TickInterval(), CurTime(), LinkCooldowns[Ply] or 0, Phase, Airborne
    )
    LinkCooldowns[Ply] = NewLast

    Mv:SetOrigin(Vector(NX, NY, MazeZ + EyeHeight))
    Mv:SetVelocity(Vector(0, 0, 0))

    if HasLink then
        PendingTurns[Ply] = true
    end
end)

hook.Add("FinishMove", "gmm_Maze_FinishMove", function(Ply, Mv)
    if not GMM.Maze.Current then return end

    local Pos  = Mv:GetOrigin()
    local EyeZ = MazeZ + EyeHeight
    if Pos.z ~= EyeZ then
        Mv:SetOrigin(Vector(Pos.x, Pos.y, EyeZ))
    end

    -- ограничить питч: не давать задрать камеру отвесно в пустоту
    local PA = Ply:EyeAngles()
    local CP = math.Clamp(PA.p, -65, 65)
    if CP ~= PA.p then
        Ply:SetEyeAngles(Angle(CP, PA.y, PA.r))
    end

    if PendingTurns[Ply] then
        PendingTurns[Ply] = nil
        local Ev    = GMM.Maze.Event
        local Delta = Ev.Delta or GMM.Maze.LinkDelta(GMM.Maze.Current, Ev.Index, Ev.X, Ev.Y, Ev.Dir)
        -- доворот в тот же тик; питч (взгляд вверх/вниз) СОХРАНЯЕТСЯ
        local TurnAng = Ply:EyeAngles()
        Ply:SetEyeAngles(Angle(TurnAng.p, TurnAng.y + Delta, 0))

        if SERVER then
            local LDef = GMM.Maze.Current.Links[Ev.Index]
            -- радужный: после перехода меняем адресата на новый случайный
            if LDef and LDef.Rainbow then
                GMM.Maze.AdvanceRainbow(GMM.Maze.Current, Ev.Index, (LDef.DestStep or 0) + 1)
            end
            net.Start("GMM_Maze_Link")
            net.WriteInt(math.Round(Delta), 10)
            net.WriteUInt(Ev.Index, 16)
            net.WriteBool(LDef ~= nil and LDef.Effect == true)
            net.WriteBool(LDef ~= nil and LDef.Rainbow == true)
            if LDef and LDef.Rainbow then
                net.WriteUInt(LDef.DestIdx or 0, 16)
                net.WriteUInt(LDef.DestSide or 0, 1)
            end
            net.Send(Ply)
        else
            GMM.Maze.OnPredictedTurn(Ev.Index, Delta)
        end
    end
end)
-- <<<< [SECTION:MOVE] <<<<

-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- СЕРВЕР - генерация, спавны, ИИ монстров, испытание, синхронизация
-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- >>>> [SECTION:SERVER] >>>>
-- ======================================================================
-- СЕРВЕР: генерация, спавны, монстры (ИИ + синхронизация)
-- ======================================================================
if SERVER then

    util.AddNetworkString("GMM_Maze_Init")
    util.AddNetworkString("GMM_Maze_Link")
    util.AddNetworkString("GMM_Maze_Ents")
    util.AddNetworkString("GMM_Maze_EntEvent")
    util.AddNetworkString("GMM_Maze_State")
    util.AddNetworkString("GMM_Maze_Hurt")
    util.AddNetworkString("GMM_Maze_Heal")
    util.AddNetworkString("GMM_Maze_Respawn")
    util.AddNetworkString("GMM_Maze_Part")
    util.AddNetworkString("GMM_Maze_Gate")
    util.AddNetworkString("GMM_Maze_Win")
    util.AddNetworkString("GMM_Maze_SyncMusic")
    util.AddNetworkString("GMM_Maze_Tablet")
    util.AddNetworkString("GMM_Maze_MaxGlitch")
    util.AddNetworkString("GMM_Maze_Reset")
    util.AddNetworkString("GMM_Maze_EntGone")
    util.AddNetworkString("GMM_Maze_Phase")
    util.AddNetworkString("GMM_Maze_GlitchPill")
    util.AddNetworkString("GMM_Maze_GlitchLevel")
    util.AddNetworkString("GMM_Maze_Showroom")
    -- синхронизация изученных клеток между всеми игроками лабиринта
    util.AddNetworkString("GMM_Maze_Explore")
    util.AddNetworkString("GMM_Maze_Explored")
    -- артефакт забрал другой игрок: убрать его у всех, без личного эффекта
    util.AddNetworkString("GMM_Maze_PartSync")
    -- выход в главное меню после прохождения (нужен именно клиентский
    -- disconnect: Ply:Kick на хосте одиночной игры не срабатывает)
    util.AddNetworkString("GMM_Maze_ToMenu")
    -- частая синхронизация игроков (позиция/взгляд/прыжок/присед) и цветные следы
    util.AddNetworkString("GMM_Maze_PlayerSync")
    util.AddNetworkString("GMM_Maze_Footprint")
    util.AddNetworkString("GMM_Maze_FootprintSync")

    -- ------------------------------------------------------------------
    -- ОТЛАДОЧНАЯ КОМНАТА: gmm_darkmaze_showroom
    -- Доступ ТОЛЬКО если DARKMAZE пройден хоть один раз: при первом
    -- прохождении сервер пишет gmm/golu_darkmaze_gate.dat в свою DATA
    -- (см. блок испытания, file.Write при входе в открытые Ворота).
    -- Команда серверная - клиент её просто вызывает, проверку делает сервер,
    -- поэтому обойти её подделкой файла на клиенте нельзя.
    -- ------------------------------------------------------------------
    concommand.Add("gmm_darkmaze_showroom", function(Ply, Cmd, Args)
        if not IsValid(Ply) then
            print("[GMM] [SHOWROOM] GMM_DARKMAZE_SHOWROOM REQUIRES A PLAYER RECIPIENT.")
            return
        end
        if not file.Exists("gmm/golu_darkmaze_gate.dat", "DATA") then
            Ply:ChatPrint("[GMM] Отладочная комната откроется после первого прохождения DARKMAZE.")
            return
        end
        if not GMM.Maze.Current then
            Ply:ChatPrint("[GMM] Отладочная комната доступна только внутри лабиринта.")
            return
        end
        net.Start("GMM_Maze_Showroom")
        net.Send(Ply)
    end)



    GMM.Maze.ServerOn = false
    GMM.Maze.Entities = {}

    -- ----------------------------------------------------------------------
    -- ОБЩЕЕ ИЗУЧЕНИЕ: сервер хранит объединённый набор клеток и рассылает
    -- только новые. Клиент присылает индекс клетки (Y * Width + X), сервер
    -- проверяет диапазон и ретранслирует остальным. Снимок отдаётся по
    -- запросу с Count = 0, поэтому late-join получает всю общую карту.
    -- ----------------------------------------------------------------------
    GMM.Maze.ExploredCells = GMM.Maze.ExploredCells or {}

    local WriteExploredBatch = function(Cells, From, Count)
        net.Start("GMM_Maze_Explored")
        net.WriteUInt(Count, 16)
        for i = From, From + Count - 1 do
            net.WriteUInt(Cells[i], 18)
        end
    end

    local SendExploredSnapshot = function(Ply)
        local Cells = {}
        for Index in pairs(GMM.Maze.ExploredCells) do
            Cells[#Cells + 1] = Index
        end
        for i = 1, #Cells, 800 do
            WriteExploredBatch(Cells, i, math.min(800, #Cells - i + 1))
            net.Send(Ply)
        end
    end

    net.Receive("GMM_Maze_Explore", function(Len, Ply)
        if not IsValid(Ply) or not GMM.Maze.ServerOn then return end
        local M = GMM.Maze.Current
        if not M then return end

        local Count = net.ReadUInt(9)
        if Count == 0 then
            SendExploredSnapshot(Ply)
            return
        end

        local Changed = {}
        local Limit = M.W * M.H
        for _ = 1, Count do
            local Index = net.ReadUInt(18)
            if Index < Limit and not GMM.Maze.ExploredCells[Index] then
                GMM.Maze.ExploredCells[Index] = true
                Changed[#Changed + 1] = Index
            end
        end

        if #Changed == 0 then return end
        for i = 1, #Changed, 800 do
            WriteExploredBatch(Changed, i, math.min(800, #Changed - i + 1))
            net.SendOmit(Ply)
        end
    end)

    local NextEntID = 1

    -- состояние испытания
    local Health      = {}
    local LastHurt    = {}
    local Dying       = {}
    local Completed   = {}
    local PartsTakenS = {}
    local PartsLeft   = 5
    local GateActiveS = false
    local WinPendingS = false
    local LastFootprintS = {}

    -- игроки на 100% глючности (клиент сообщает сам): только пока кто-то
    -- на максимуме, спавнится существо сброса
    local MaxGlitchPlayers = {}

    net.Receive("GMM_Maze_MaxGlitch", function(Len, Ply)
        if not IsValid(Ply) or not GMM.Maze.ServerOn then return end
        local Flag = net.ReadBool()
        if Flag and Ply:Alive() and not GMM.Maze.Won[Ply] then
            MaxGlitchPlayers[Ply] = true
        else
            MaxGlitchPlayers[Ply] = nil
        end
    end)

    -- уровень глючности игрока (клиент шлёт раз в 0.5с) - для силы губки.
    -- Мёртвый/вышедший игрок не должен держать аномалию в списке целей.
    net.Receive("GMM_Maze_GlitchLevel", function(Len, Ply)
        if not IsValid(Ply) or not GMM.Maze.ServerOn then return end
        local Level = net.ReadUInt(7) / 100
        if Ply:Alive() then
            GMM.Maze.GlitchLevel[Ply] = math.Clamp(Level, 0, 1)
        else
            GMM.Maze.GlitchLevel[Ply] = nil
        end
    end)

    -- ЦВЕТНЫЕ СЛЕДЫ: клиент присылает новый след, сервер ретранслирует его
    -- остальным игрокам (владелец определяется по отправителю, цвет - PlayerTint).
    net.Receive("GMM_Maze_Footprint", function(Len, Ply)
        if not IsValid(Ply) or not GMM.Maze.ServerOn or not GMM.Maze.Current then return end
        if not Spawned[Ply] or not Ply:Alive() or GMM.Maze.Dead[Ply] or GMM.Maze.Won[Ply] then return end
        local X    = net.ReadFloat()
        local Y    = net.ReadFloat()
        local Yaw  = net.ReadFloat()
        local Bleed = net.ReadBool()
        local Now = CurTime()
        if Now - (LastFootprintS[Ply] or 0) < 0.04 then return end
        LastFootprintS[Ply] = Now
        net.Start("GMM_Maze_FootprintSync")
        net.WriteUInt(Ply:EntIndex(), 16)
        net.WriteFloat(X)
        net.WriteFloat(Y)
        net.WriteFloat(Yaw)
        net.WriteBool(Bleed)
        net.SendOmit(Ply)
    end)

    -- ЧАСТАЯ СИНХРОНИЗАЦИЯ ИГРОКОВ (20 Гц): позиция, взгляд, остаток прыжка,
    -- присед и состояние. Клиент интерполирует удалённых игроков и их спрайты.
    GMM.Maze.PlayerSyncTick = function()
        if not GMM.Maze.ServerOn or not GMM.Maze.Current then return end
        local Now = CurTime()
        local List = {}
        for _, Ply in ipairs(player.GetAll()) do
            if IsValid(Ply) and Spawned[Ply] then
                List[#List + 1] = Ply
            end
        end
        net.Start("GMM_Maze_PlayerSync")
        net.WriteUInt(#List, 8)
        for i = 1, #List do
            local Ply = List[i]
            local Pos = Ply:GetPos()
            local Ang = Ply:EyeAngles()
            local AirLeft = (GMM.Maze.AirUntil[Ply] or 0) - Now
            if AirLeft < 0 then AirLeft = 0 elseif AirLeft > 0.55 then AirLeft = 0.55 end
            net.WriteUInt(Ply:EntIndex(), 16)
            net.WriteFloat(Pos.x)
            net.WriteFloat(Pos.y)
            net.WriteFloat(Ang.y)
            net.WriteFloat(AirLeft)
            net.WriteBool(GMM.Maze.Crouching[Ply] == true)
            net.WriteBool(Ply:Alive() and not GMM.Maze.Dead[Ply])
            net.WriteBool(GMM.Maze.Won[Ply] == true)
        end
        net.Broadcast()
    end

    -- ФАЗА: кто сейчас проходит сквозь стены (клиент предсказывает сам)
    local PhaseUntilS = {}

    GMM.Maze.Phasing = function(Ply)
        return (PhaseUntilS[Ply] or 0) > CurTime()
    end

    -- ----------------------------------------------------------------------
    -- Музыка (WC2-паттерн): сервер выбирает индекс трека и синхронизирует
    -- ----------------------------------------------------------------------
    local BroadcastMusicIndex = function(Index)
        SetGlobalInt("GMM_Maze_MusicIndex", Index)
        net.Start("GMM_Maze_SyncMusic")
        net.WriteUInt(Index, 8)
        -- дополнительно шлём ID трека: если списки сервера и клиента почему-то
        -- разойдутся (разные GMM.Data.Musics), клиент сыграет ИМЕННО ЭТОТ трек,
        -- а не тот, что у него стоит под этим индексом
        local Id = GMM.Maze.MusicIds[Index] or ""
        net.WriteBool(Id ~= "")
        if Id ~= "" then net.WriteString(Id) end
        net.Broadcast()
    end

    local SelectMapMusic = function()
        -- список собирается из GMM.Data.Musics; пересобираем перед выбором,
        -- иначе таблица, заполненная после загрузки файла, не подхватилась бы
        GMM.Maze.RefreshMusicList()
        local N = #GMM.Maze.MusicTracks
        if N > 0 and GetGlobalInt("GMM_Maze_MusicIndex", 0) == 0 then
            BroadcastMusicIndex(math.random(1, N))
        elseif N == 0 and GMM.Maze.__MusicWarnedS ~= true then
            GMM.Maze.__MusicWarnedS = true
            print("[GMM] [MAZE] PLAYLIST EMPTY - MAZE MUSIC DISABLED. "
                    .. "ADD TRACK IDS TO GMM.MAZE.MUSICLIST IN MAZE.LUA AND VERIFY THAT "
                    .. "THEY EXIST IN GMM.DATA.MUSICS.")
        end
    end

    -- перегенерация лабиринта: новый сид, сброс прогресса, респаун всех,
    -- синхронизация сида и состояния ВСЕМ клиентам (артефакты/сущности общие)
    GMM.Maze.Regenerate = function(Seed)
        timer.Remove("GMM_Maze_WinRegen")
        GMM.Maze.Seed = Seed
        GMM.Maze.Current = GMM.Maze.Generate(Seed)
        GMM.Maze.ExploredCells = {}
        PartsTakenS = {}
        PartsLeft   = #GMM.Maze.Current.Parts
        GateActiveS = false
        Completed   = {}
        WinPendingS = false
        LastFootprintS = {}
        MaxGlitchPlayers = {}
        for k in pairs(GMM.Maze.Won) do GMM.Maze.Won[k] = nil end
        for k in pairs(GMM.Maze.Dead) do GMM.Maze.Dead[k] = nil end
        for _, Ply in ipairs(player.GetAll()) do
            if IsValid(Ply) then
                Health[Ply] = 100
                LastHurt[Ply] = 0
                Dying[Ply] = nil
                GMM.Maze.Dead[Ply] = nil
                GMM.Maze.Won[Ply] = nil
                PhaseUntilS[Ply] = nil
                MaxGlitchPlayers[Ply] = nil
                LastFootprintS[Ply] = nil
                local Sp = GMM.Maze.Current.Spawns[1]
                Ply:GodDisable()
                Ply:SetMoveType(MOVETYPE_WALK)
                Ply:SetPos(Vector(Sp[1], Sp[2], MazeZ + EyeHeight))
                Ply:SetEyeAngles(Angle(0, Sp[3], 0))
                Ply:SetVelocity(Vector(0, 0, 0))
                Spawned[Ply] = true
                LinkCooldowns[Ply] = 0
                GMM.Maze.GlitchLevel[Ply] = nil
                PendingTurns[Ply] = nil
                GMM.Maze.Hop[Ply] = nil
                GMM.Maze.HopStacks[Ply] = nil
                GMM.Maze.HopLast[Ply] = nil
                GMM.Maze.HopWas[Ply] = nil
                GMM.Maze.AirUntil[Ply] = nil
                GMM.Maze.Crouching[Ply] = nil
            end
        end
        GMM.Maze.Entities = {}
        GMM.Maze.SpawnMonsters()
        net.Start("GMM_Maze_Init")
        net.WriteUInt(Seed, 32)
        net.Broadcast()
        net.Start("GMM_Maze_State")
        net.WriteUInt(0, 16)
        net.WriteBool(false)
        net.WriteUInt(100, 8)
        net.Broadcast()
        print("[GMM] Maze regenerated: seed [" .. Seed .. "]! Progress reset for all.")
    end

    -- ----------------------------------------------------------------------
    -- Генерация при загрузке карты
    -- ----------------------------------------------------------------------
    hook.Add("InitPostEntity", "gmm_Maze_Generate", function()
        GMM.Maze.ServerOn = true
        GMM.Maze.Seed = math.random(1, 99999999)
        GMM.Maze.Current = GMM.Maze.Generate(GMM.Maze.Seed)
        GMM.Maze.ExploredCells = {}
        PartsTakenS = {}
        PartsLeft   = #GMM.Maze.Current.Parts
        GateActiveS = false
        Completed   = {}
        print("[GMM] Maze generated: seed [" .. GMM.Maze.Seed .. "], links [" .. #GMM.Maze.Current.Links .. "], deadends [" .. #GMM.Maze.Current.DeadEnds .. "]!")

        SelectMapMusic()

        GMM.Maze.SpawnMonsters()
        timer.Create("GMM_Maze_AI", 0.15, 0, GMM.Maze.AITick)
        timer.Create("GMM_Maze_Golu", 240, 0, GMM.Maze.GoluEvent) -- GOLU - редкий
        timer.Create("GMM_Maze_PlayerSync", 0.05, 0, GMM.Maze.PlayerSyncTick)
    end)

    -- ----------------------------------------------------------------------
    -- Хелперы ИИ
    -- ----------------------------------------------------------------------
    local OpenForMonster = function(M, CX, CY, D)
        local V  = DirVec[D]
        local NX = CX + V.x
        local NY = CY + V.y
        if NX < 0 or NY < 0 or NX >= M.W or NY >= M.H then return false end
        if M.LinkAt[LinkKey(CX, CY, D)] then return false end
        return bit.band(M.Cells[CY + 1][CX + 1], D) == 0
    end

    local NearestPlayer = function(X, Y, MaxDist)
        local Best, BestD = nil, MaxDist * MaxDist
        -- расстояние по ТОРУ, а не по прямой: иначе игрок и предмет на разных
        -- концах открытой границы считаются далёкими и подбор не срабатывает.
        local M = GMM.Maze.Current
        local SpanX = M and (M.W * CellSize) or 0
        local SpanY = M and (M.H * CellSize) or 0
        for _, Ply in ipairs(player.GetAll()) do
            if Spawned[Ply] and Ply:Alive() and not GMM.Maze.Dead[Ply] then
                local P  = Ply:GetPos()
                local DX = P.x - X
                local DY = P.y - Y
                if SpanX > 0 and SpanY > 0 then
                    DX = DX - SpanX * math.Round(DX / SpanX)
                    DY = DY - SpanY * math.Round(DY / SpanY)
                end
                local D2 = DX * DX + DY * DY
                if D2 < BestD then
                    Best, BestD = Ply, D2
                end
            end
        end
        return Best, math.sqrt(BestD)
    end

    -- LOS: луч от сущности к игроку (учитывает стены; узлы прозрачны)
    local HasLOS = function(M, X1, Y1, X2, Y2)
        local DX = X2 - X1
        local DY = Y2 - Y1
        local D  = math.sqrt(DX * DX + DY * DY)
        if D < 1 then return true end
        local Hit = GMM.Maze.CastRay(M, X1, Y1, DX / D, DY / D)
        return Hit >= D - 8
    end

    -- ==================================================================
    -- ЗРЕНИЕ СУЩНОСТЕЙ СКВОЗЬ ПОРТАЛЫ
    -- ==================================================================
    -- БАГ: преследовать через порталы сущности умели (BFS-путь по узлам), а
    -- ВИДЕТЬ игрока сквозь портал - нет. HasLOS стреляет прямой линией к
    -- НАСТОЯЩИМ координатам игрока, а он физически по ту сторону узла: прямая
    -- уходит в стены. Поэтому пока игрок не вошёл в портал, сущность его не
    -- замечала, хотя сам игрок её сквозь портал видел.
    -- Лечим тем же преобразованием, которым клиент строит портальные образы
    -- (GetPortalImages): считаем ВИРТУАЛЬНЫЕ образы игрока у ближних граней
    -- узлов и проверяем прямую видимость до них. CastRay сам ходит сквозь
    -- узлы, поэтому луч к образу - честная проверка.
    -- ==================================================================
    local PortalImgBuf = {}
    local PortalImages = function(M, X, Y, Range)
        local N = 0
        local SpanX = M.W * CellSize
        local SpanY = M.H * CellSize
        local R2 = Range * Range
        for i = 1, #M.Links do
            local L = M.Links[i]
            if L and not L.Boundary then
                for side = 1, 2 do
                    local ex, ey, ed, nx, ny, nd
                    if side == 1 then
                        ex, ey, ed = L.x2, L.y2, L.dir2
                        nx, ny, nd = L.x1, L.y1, L.dir1
                    else
                        ex, ey, ed = L.x1, L.y1, L.dir1
                        nx, ny, nd = L.x2, L.y2, L.dir2
                    end
                    -- радужный узел ведёт не в свою вторую грань, а в текущего
                    -- адресата: без этого ИИ не видел игрока через радужные порталы
                    if L.Rainbow then
                        local DL = M.Links[L.DestIdx or 0]
                        if DL then
                            if (L.DestSide or 0) == 0 then
                                ex, ey, ed = DL.x1, DL.y1, DL.dir1
                            else
                                ex, ey, ed = DL.x2, DL.y2, DL.dir2
                            end
                            if side == 1 then
                                nx, ny, nd = L.x1, L.y1, L.dir1
                            else
                                nx, ny, nd = L.x2, L.y2, L.dir2
                            end
                        end
                    end
                    -- дальняя грань (откуда считаем смещение) и ближняя (куда ставим образ)
                    local FxX = (ex + 0.5) * CellSize + DirVec[ed].x * CellSize * 0.5
                    local FxY = (ey + 0.5) * CellSize + DirVec[ed].y * CellSize * 0.5
                    local FeX = (nx + 0.5) * CellSize + DirVec[nd].x * CellSize * 0.5
                    local FeY = (ny + 0.5) * CellSize + DirVec[nd].y * CellSize * 0.5
                    local RX = X - FxX
                    local RY = Y - FxY
                    RX = RX - SpanX * math.Round(RX / SpanX)
                    RY = RY - SpanY * math.Round(RY / SpanY)
                    -- объект должен быть в пределах дальности от дальней грани
                    if RX * RX + RY * RY < R2 then
                        local Delta = Wrap180(DirAngle[DirOpp[ed]] - DirAngle[nd])
                        local Rad   = math.rad(-Delta)
                        local CosD  = math.cos(Rad)
                        local SinD  = math.sin(Rad)
                        N = N + 1
                        PortalImgBuf[N] = PortalImgBuf[N] or {}
                        PortalImgBuf[N][1] = FeX + RX * CosD - RY * SinD
                        PortalImgBuf[N][2] = FeY + RX * SinD + RY * CosD
                    end
                end
            end
        end
        PortalImgBuf.n = N
        return N
    end

    -- видимость с учётом порталов: прямая ИЛИ через любой образ цели.
    -- Прямая проверка тоже заворачивается по тору и ограничена Range: раньше
    -- она не имела лимита, а общий префильтр по сырому D2 отбрасывал цель,
    -- которая физически далеко, но видна вплотную через узел.
    local HasPortalLOS = function(M, X1, Y1, X2, Y2, Range)
        local SpanX = M.W * CellSize
        local SpanY = M.H * CellSize
        local DX = X2 - X1
        local DY = Y2 - Y1
        DX = DX - SpanX * math.Round(DX / SpanX)
        DY = DY - SpanY * math.Round(DY / SpanY)
        local R2 = Range * Range
        -- нормализуем образ цели внутрь сетки: X1+DX на отрицательной стороне
        -- тора иначе даёт floor(-1/CELL) и CastRay падает на nil-строке
        local TX = ((X1 + DX) % SpanX + SpanX) % SpanX
        local TY = ((Y1 + DY) % SpanY + SpanY) % SpanY
        if DX * DX + DY * DY <= R2 and HasLOS(M, X1, Y1, TX, TY) then
            return true
        end
        local N = PortalImages(M, X2, Y2, Range)
        for i = 1, N do
            local Im = PortalImgBuf[i]
            local IDX = Im[1] - X1
            local IDY = Im[2] - Y1
            if IDX * IDX + IDY * IDY <= R2 and HasLOS(M, X1, Y1, Im[1], Im[2]) then
                return true
            end
        end
        return false
    end

    -- Цель только по прямой видимости: увидев игрока, монстр держит след
    -- (не отстаёт), а после смерти/исчезновения цели - забывает где он.
    local SeenTarget = function(E, M, SenseRange)
        -- цель умерла/исчезла -> забыть
        if E.Target ~= nil then
            if not IsValid(E.Target) or not E.Target:Alive() or GMM.Maze.Dead[E.Target] then
                E.Target = nil
                E.LastSeen = 0
            end
        end
        local SpanX = M.W * CellSize
        local SpanY = M.H * CellSize
        if E.Target ~= nil then
            local P  = E.Target:GetPos()
            local DX = P.x - E.X
            local DY = P.y - E.Y
            DX = DX - SpanX * math.Round(DX / SpanX)
            DY = DY - SpanY * math.Round(DY / SpanY)
            local D2 = DX * DX + DY * DY
            -- видимость через портал больше НЕ требует, чтобы сырое расстояние
            -- укладывалось в SenseRange: HasPortalLOS сам ограничивает образы.
            if HasPortalLOS(M, E.X, E.Y, P.x, P.y, SenseRange) then
                E.LastSeen = CurTime()
            end
            -- убежал (давно не видели И далеко) -> отстань
            if CurTime() - (E.LastSeen or 0) > 4 and D2 > 700 * 700 then
                E.Target = nil
                E.LastSeen = 0
                return nil, 0
            end
            return E.Target, math.sqrt(D2)
        end
        -- новая цель ТОЛЬКО если в поле зрения (LOS). BestD не префильтрует
        -- сырое расстояние: цель может быть видна вплотную через узел.
        local Best, BestD = nil, math.huge
        for _, Ply in ipairs(player.GetAll()) do
            if Spawned[Ply] and Ply:Alive() and not GMM.Maze.Dead[Ply] then
                local P  = Ply:GetPos()
                local DX = P.x - E.X
                local DY = P.y - E.Y
                DX = DX - SpanX * math.Round(DX / SpanX)
                DY = DY - SpanY * math.Round(DY / SpanY)
                local D2 = DX * DX + DY * DY
                -- крадущийся (Ctrl) игрок заметен только вплотную
                local Range = SenseRange
                if GMM.Maze.Crouching[Ply] then Range = 320 end
                if D2 < BestD and HasPortalLOS(M, E.X, E.Y, P.x, P.y, Range) then
                    Best, BestD = Ply, D2
                end
            end
        end
        if Best ~= nil then
            E.Target = Best
            E.LastSeen = CurTime()
            local P  = Best:GetPos()
            local DX = P.x - E.X
            local DY = P.y - E.Y
            DX = DX - SpanX * math.Round(DX / SpanX)
            DY = DY - SpanY * math.Round(DY / SpanY)
            return Best, math.sqrt(DX * DX + DY * DY)
        end
        return nil, 0
    end

    -- соседняя клетка через грань D: портал ведёт на другой конец узла,
    -- иначе физический сосед (с заворотом тора). nil = стена.
    local NeighborThrough = function(M, CX, CY, D)
        if bit.band(M.Cells[CY + 1][CX + 1], D) ~= 0 then return nil end
        local LI = M.LinkAt[LinkKey(CX, CY, D)]
        if LI then
            local L = M.Links[LI]
            if not L then return nil end
            if L.x1 == CX and L.y1 == CY and L.dir1 == D then
                return L.x2, L.y2
            end
            return L.x1, L.y1
        end
        local V = DirVec[D]
        return (CX + V.x) % M.W, (CY + V.y) % M.H
    end

    -- направление из (CX,CY) в клетку (NX,NY): через портал или напрямую
    local StepDir = function(M, CX, CY, NX, NY)
        for _, D in ipairs(DirList) do
            local TX, TY = NeighborThrough(M, CX, CY, D)
            if TX == NX and TY == NY then return D end
        end
        return nil
    end

    -- следующий шаг BFS от (sx,sy) к (tx,ty); работает ЧЕРЕЗ порталы
    local NextStep = function(M, SX, SY, TX, TY)
        if SX == TX and SY == TY then return nil end
        local Visited = {}
        local Parent  = {}
        local Queue   = { { SX, SY } }
        Visited[SX .. "," .. SY] = true
        local Head = 1
        while Head <= #Queue do
            local Cur = Queue[Head]
            Head = Head + 1
            for _, D in ipairs(DirList) do
                local NX, NY = NeighborThrough(M, Cur[1], Cur[2], D)
                if NX ~= nil then
                    local K  = NX .. "," .. NY
                    if not Visited[K] then
                        Visited[K] = true
                        Parent[K]  = { Cur[1], Cur[2] }
                        if NX == TX and NY == TY then
                            -- восстановить первый шаг
                            local BK = K
                            while true do
                                local P = Parent[BK]
                                if P and P[1] == SX and P[2] == SY then
                                    local A, B = BK:match("^(%-?%d+),(%-?%d+)$")
                                    return tonumber(A), tonumber(B)
                                end
                                BK = P[1] .. "," .. P[2]
                            end
                        end
                        Queue[#Queue + 1] = { NX, NY }
                    end
                end
            end
        end
        return nil
    end

    -- Взвешенный A* без порталов для WITHER: возвращает полный маршрут
    -- списком клеток (key = y * W + x) от следующей клетки до цели.
    -- Ограничение раскрытых узлов не даёт одному поиску подвесить сервер.
    GMM.Maze.FindPathNoPortal = function(M, SX, SY, TX, TY)
        local W, H = M.W, M.H
        SX = ((SX % W) + W) % W
        SY = ((SY % H) + H) % H
        TX = ((TX % W) + W) % W
        TY = ((TY % H) + H) % H
        local StartKey = SY * W + SX
        local GoalKey  = TY * W + TX
        local Result = {}
        if StartKey == GoalKey then return Result end
        local GScore = { [StartKey] = 0 }
        local Parent = {}
        local Closed = {}
        local HeapK = { StartKey }
        local HeapG = { 0 }
        local HeapF = { math.abs(TX - SX) + math.abs(TY - SY) }
        local Tail = 1
        local Expanded = 0
        local MaxExpanded = 8000
        local Weight = 2
        local BestKey = nil
        local BestH = math.huge
        while Tail > 0 and Expanded < MaxExpanded do
            local CurKey = HeapK[1]
            local CurG   = HeapG[1]
            local Last   = Tail
            Tail = Tail - 1
            if Tail > 0 then
                local LK, LG, LF = HeapK[Last], HeapG[Last], HeapF[Last]
                local Pos = 1
                while true do
                    local L = Pos * 2
                    if L > Tail then break end
                    local R = L + 1
                    local C = L
                    if R <= Tail and HeapF[R] < HeapF[L] then C = R end
                    if HeapF[C] >= LF then break end
                    HeapK[Pos], HeapG[Pos], HeapF[Pos] = HeapK[C], HeapG[C], HeapF[C]
                    Pos = C
                end
                HeapK[Pos], HeapG[Pos], HeapF[Pos] = LK, LG, LF
            end
            if not Closed[CurKey] then
                Closed[CurKey] = true
                Expanded = Expanded + 1
                if CurKey == GoalKey then
                    local Chain = {}
                    local K = GoalKey
                    while K ~= StartKey do
                        Chain[#Chain + 1] = K
                        K = Parent[K]
                        if K == nil then break end
                    end
                    for i = #Chain, 1, -1 do
                        Result[#Result + 1] = Chain[i]
                    end
                    return Result
                end
                local CY = math.floor(CurKey / W)
                local CX = CurKey - CY * W
                local CurH = math.abs(CX - TX) + math.abs(CY - TY)
                if CurKey ~= StartKey and CurH < BestH then
                    BestH = CurH
                    BestKey = CurKey
                end
                for _, D in ipairs(DirList) do
                    if OpenForMonster(M, CX, CY, D) then
                        local V  = DirVec[D]
                        local NX = CX + V.x
                        local NY = CY + V.y
                        local NK = NY * W + NX
                        if not Closed[NK] then
                            local NG = CurG + 1
                            local OldG = GScore[NK]
                            if OldG == nil or NG < OldG then
                                GScore[NK] = NG
                                Parent[NK] = CurKey
                                local F = NG + (math.abs(NX - TX) + math.abs(NY - TY)) * Weight
                                local Pos = Tail + 1
                                Tail = Pos
                                while Pos > 1 do
                                    local Par = math.floor(Pos / 2)
                                    if HeapF[Par] <= F then break end
                                    HeapK[Pos], HeapG[Pos], HeapF[Pos] = HeapK[Par], HeapG[Par], HeapF[Par]
                                    Pos = Par
                                end
                                HeapK[Pos], HeapG[Pos], HeapF[Pos] = NK, NG, F
                            end
                        end
                    end
                end
            end
        end
        if BestKey ~= nil and BestKey ~= StartKey then
            local Chain = {}
            local K = BestKey
            while K ~= StartKey and K ~= nil do
                Chain[#Chain + 1] = K
                K = Parent[K]
            end
            for i = #Chain, 1, -1 do
                Result[#Result + 1] = Chain[i]
            end
        end
        return Result
    end

    local CellCenter = function(CX, CY)
        return (CX + 0.5) * CellSize, (CY + 0.5) * CellSize
    end

    local SpawnEntity = function(Type, X, Y, Yaw, Speed, TTL)
        -- ID только 1..255 (net 8 бит). Ищем СВОБОДНЫЙ слот, а не сбрасываем
        -- счётчик на 1: прежний сброс перезаписывал живых монстров и ломал
        -- их синхронизацию на клиентах. При полной таблице освобождаем
        -- самого старого и явно сообщаем клиентам GMM_Maze_EntGone.
        local NewID = NextEntID
        local Found = false
        for _ = 1, 250 do
            if not GMM.Maze.Entities[NewID] then
                Found = true
                break
            end
            NewID = (NewID % 250) + 1
        end
        if not Found then
            local OldID, OldBorn = nil, math.huge
            local FallbackID, FallbackBorn = nil, math.huge
            for Id, OldE in pairs(GMM.Maze.Entities) do
                local Born = OldE.Born or 0
                if OldE.Type ~= ENT_WITHER and Born < OldBorn then
                    OldID, OldBorn = Id, Born
                end
                if Born < FallbackBorn then
                    FallbackID, FallbackBorn = Id, Born
                end
            end
            NewID = OldID or FallbackID or 1
            GMM.Maze.Entities[NewID] = nil
            net.Start("GMM_Maze_EntGone")
            net.WriteUInt(NewID, 8)
            net.Broadcast()
        end
        local E = {
            ID = NewID, Type = Type,
            X = X, Y = Y, Yaw = Yaw or 0,
            State = 0, Speed = Speed or 0,
            CX = math.floor(X / CellSize), CY = math.floor(Y / CellSize),
            TX = nil, TY = nil,
            NextRepath = 0, LookTime = 0, NextGlitch = 0,
            TTL = TTL or 0, Born = CurTime(),
        }
        NextEntID = (NewID % 250) + 1
        GMM.Maze.Entities[E.ID] = E
        return E
    end

    local RandomFarCell = function(M, FromX, FromY, MinDist)
        for _ = 1, 40 do
            local CX = math.random(0, M.W - 1)
            local CY = math.random(0, M.H - 1)
            local X, Y = CellCenter(CX, CY)
            local DX = X - FromX
            local DY = Y - FromY
            if DX * DX + DY * DY > MinDist * MinDist then
                return CX, CY, X, Y
            end
        end
        return math.random(0, M.W - 1), math.random(0, M.H - 1)
    end

    -- ----------------------------------------------------------------------
    -- Спавн постоянных монстров
    -- ----------------------------------------------------------------------
    -- ----------------------------------------------------------------------
    -- ПОСТЕПЕННЫЙ спавн: сущности появляются по одной через время, в точке
    -- максимально далёкой от игрока и других сущностей (реже, без куч/дублей)
    -- ----------------------------------------------------------------------
    -- веса спавна: череп раньше и чаще, GOLU один раз и поздно
    -- очередь: тень/губка раньше, таблеток много; череп быстрый
    local SpawnRoster = { ENT_PISECHNIK, ENT_TABLET, ENT_SKULL, ENT_SPIKES, ENT_PAVEL, ENT_TABLET, ENT_SHADOW, ENT_GLITCHPILL, ENT_TOILET, ENT_TABLET, ENT_CARDBOARD, ENT_SPONGE, ENT_CRYBIRD, ENT_TABLET, ENT_PHASE, ENT_GLITCHPILL, ENT_SPIKES, ENT_GOLU, ENT_PHASE, ENT_VOIDG }
    local SpawnSpeeds = { [ENT_PISECHNIK] = 150, [ENT_PAVEL] = 200, [ENT_CRYBIRD] = 0, [ENT_SHADOW] = 260, [ENT_SPONGE] = 420, [ENT_SPIKES] = 0, [ENT_TOILET] = 0, [ENT_CARDBOARD] = 0, [ENT_SKULL] = 300, [ENT_GOLU] = 0, [ENT_TABLET] = 0, [ENT_PHASE] = 0, [ENT_GLITCHPILL] = 0, [ENT_VOIDG] = 0, [ENT_WITHER] = 600 }
    local SpawnCursor = 0

    local EnsureWither = function()
        local M = GMM.Maze.Current
        if not M then return nil end
        if not (M.Super == true or M.W >= 512) then return nil end
        for _, E in pairs(GMM.Maze.Entities) do
            if E.Type == ENT_WITHER then return E end
        end
        local Sp = M.Spawns and M.Spawns[1]
        local SpX = Sp and Sp[1] or (M.W * CellSize * 0.5)
        local SpY = Sp and Sp[2] or (M.H * CellSize * 0.5)
        local SpanX, SpanY = M.W * CellSize, M.H * CellSize
        local Best, BestD = nil, -1
        for _ = 1, 80 do
            local CX = math.random(0, M.W - 1)
            local CY = math.random(0, M.H - 1)
            local Occupied = M.ObjCells ~= nil and M.ObjCells[CX .. "," .. CY] == true
            if not Occupied then
                local X, Y = CellCenter(CX, CY)
                local DX = X - SpX
                local DY = Y - SpY
                DX = DX - SpanX * math.Round(DX / SpanX)
                DY = DY - SpanY * math.Round(DY / SpanY)
                local D = DX * DX + DY * DY
                if D > BestD then
                    BestD = D
                    Best = { CX, CY, X, Y }
                end
            end
        end
        local WCX, WCY, WX, WY
        if Best then
            WCX, WCY, WX, WY = Best[1], Best[2], Best[3], Best[4]
        else
            WCX, WCY, WX, WY = RandomFarCell(M, SpX, SpY, CellSize * 128)
        end
        local Wither = SpawnEntity(ENT_WITHER, WX, WY, math.random(0, 3) * 90, SpawnSpeeds[ENT_WITHER] or 600, 0)
        print("[GMM] WITHER SPAWNED AT CELL [" .. tostring(WCX) .. "," .. tostring(WCY) .. "] FAR FROM SPAWN (512X512)")
        return Wither
    end

    local MinDistToEnts = function(X, Y)
        local Best = 1e12
        for _, E in pairs(GMM.Maze.Entities) do
            local DX = E.X - X
            local DY = E.Y - Y
            local D = DX * DX + DY * DY
            if D < Best then Best = D end
        end
        return Best
    end

    local FarSpawnCell = function(M)
        local Players = player.GetAll()
        local Best, BestScore = nil, -1
        for _ = 1, 60 do
            local CX = math.random(0, M.W - 1)
            local CY = math.random(0, M.H - 1)
            local X, Y = CellCenter(CX, CY)
            -- запрет: клетка занята статическим объектом или другой сущностью
            local Occupied = M.ObjCells ~= nil and M.ObjCells[CX .. "," .. CY] == true
            if not Occupied then
                for _, E in pairs(GMM.Maze.Entities) do
                    if math.abs(E.X - X) < CellSize * 0.6 and math.abs(E.Y - Y) < CellSize * 0.6 then
                        Occupied = true
                        break
                    end
                end
            end
            if not Occupied then
                local Score = MinDistToEnts(X, Y)
                for _, Ply in ipairs(Players) do
                    if Ply:Alive() then
                        local P = Ply:GetPos()
                        local DX = P.x - X
                        local DY = P.y - Y
                        local D = DX * DX + DY * DY
                        if D < Score then Score = D end
                    end
                end
                if Score > BestScore then BestScore = Score Best = { CX, CY, X, Y } end
            end
        end
        -- fallback: если все клетки заняты - случайная (таймер не должен умереть)
        if not Best then
            local CX, CY = 0, 0
            for _ = 1, 30 do
                CX = math.random(0, M.W - 1)
                CY = math.random(0, M.H - 1)
                if not (M.ObjCells and M.ObjCells[CX .. "," .. CY]) then break end
            end
            local X, Y = CellCenter(CX, CY)
            Best = { CX, CY, X, Y }
        end
        return Best
    end

    local SpawnNext = function()
        local M = GMM.Maze.Current
        if not M then return end
        SpawnCursor = SpawnCursor + 1
        local T
        if SpawnCursor <= #SpawnRoster then
            T = SpawnRoster[SpawnCursor]
        else
            -- после очереди: таблетка каждые 3 тика (~36с), фаза каждые 9 (~108с)
            local AfterRoster = SpawnCursor - #SpawnRoster
            -- после очереди таблетка спавнится КАЖДЫЙ ВТОРОЙ тик на большой
            -- карте (было каждый третий) - иначе на 16384 клетках их не найти
            local TabletEvery = (M ~= nil and M.W >= 128) and 2 or 3
            if AfterRoster % 9 == 5 then
                T = ENT_PHASE
            elseif AfterRoster % 7 == 3 then
                T = ENT_GLITCHPILL
            elseif AfterRoster % TabletEvery == 1 then
                T = ENT_TABLET
            else
                return
            end
        end
        local CX, CY, X, Y
        if T == ENT_CRYBIRD and #M.DeadEnds > 0 then
            -- тупик подальше от других сущностей (никаких одинаковых координат)
            local Best, BestScore = nil, -1
            for _ = 1, 40 do
                local DE = M.DeadEnds[math.random(1, #M.DeadEnds)]
                local DX, DY = CellCenter(DE[1], DE[2])
                local Score = MinDistToEnts(DX, DY)
                if Score > BestScore then BestScore = Score Best = { DE[1], DE[2], DX, DY } end
            end
            CX, CY, X, Y = Best[1], Best[2], Best[3], Best[4]
        else
            local Cell = FarSpawnCell(M)
            CX, CY, X, Y = Cell[1], Cell[2], Cell[3], Cell[4]
        end
        SpawnEntity(T, X, Y, math.random(0, 3) * 90, SpawnSpeeds[T] or 100)
        print("[GMM] Entity spawned over time: type " .. T .. " (" .. SpawnCursor .. "/" .. #SpawnRoster .. ")")
    end

    GMM.Maze.SpawnMonsters = function()
        local M = GMM.Maze.Current
        if not M then return end
        GMM.Maze.Entities = {}
        NextEntID = 1
        SpawnCursor = 0
        math.randomseed(math.floor(SysTime() * 1000) % 2147483647)

        -- ==============================================================
        -- ОЧЕРЕДЬ СПАВНА ПЕРЕСОБИРАЕТСЯ под размер карты (раньше была
        -- жёстким списком из 20 позиций на любую карту, поэтому в 128x128
        -- сущностей было катастрофически мало, а таблеток не найти).
        -- Пересобираем именно здесь, а не в литерале: на момент загрузки
        -- файла GMM.Maze.Current ещё nil, и размер карты неизвестен.
        -- ТАБЛЕТОК больше всего - их ищут чаще остальных.
        -- ==============================================================
        SpawnRoster = {
            ENT_PISECHNIK, ENT_TABLET, ENT_SKULL, ENT_SPIKES, ENT_PAVEL,
            ENT_TABLET, ENT_SHADOW, ENT_GLITCHPILL, ENT_TOILET, ENT_TABLET,
            ENT_CARDBOARD, ENT_SPONGE, ENT_CRYBIRD, ENT_TABLET, ENT_PHASE,
            ENT_GLITCHPILL, ENT_SPIKES, ENT_GOLU, ENT_PHASE, ENT_VOIDG,
        }
        if M.W >= 128 then
            local Extra = {
                ENT_TABLET, ENT_TABLET, ENT_PISECHNIK, ENT_TABLET, ENT_SPONGE,
                ENT_TABLET, ENT_SKULL, ENT_SHADOW, ENT_TABLET, ENT_CRYBIRD,
                ENT_TABLET, ENT_PAVEL, ENT_GLITCHPILL, ENT_TABLET, ENT_PHASE,
                ENT_TABLET, ENT_TOILET, ENT_CARDBOARD, ENT_TABLET, ENT_SPIKES,
                ENT_TABLET, ENT_PISECHNIK, ENT_TABLET, ENT_SHADOW, ENT_VOIDG,
                ENT_TABLET, ENT_SPONGE, ENT_GOLU, ENT_TABLET, ENT_SKULL,
            }
            local ExtraTimes = (M.W >= 256) and 2 or 1
            for _ = 1, ExtraTimes do
                for _, T in ipairs(Extra) do SpawnRoster[#SpawnRoster + 1] = T end
            end
        end

        EnsureWither()

        -- интервал спавна короче на большой карте: площадь в 16 раз больше,
        -- при прежних 12 с лабиринт оставался бы пустым очень долго
        local Every = (M.W >= 256) and 3 or ((M.W >= 128) and 6 or 12)
        timer.Create("GMM_Maze_Spawner", Every, 0, SpawnNext)
        print("[GMM] Spawner: roster=" .. #SpawnRoster .. " every=" .. Every .. "s maze=" .. M.W .. "x" .. M.H)
    end

    -- ----------------------------------------------------------------------
    -- Ивент: GOLU появляется впереди случайного игрока
    -- ----------------------------------------------------------------------
    GMM.Maze.GoluEvent = function()
        if not GMM.Maze.ServerOn or not GMM.Maze.Current then return end
        local Players = player.GetAll()
        if #Players == 0 then return end
        local Ply = Players[math.random(1, #Players)]
        if not Ply:Alive() then return end
        local M   = GMM.Maze.Current
        local P   = Ply:GetPos()
        local Ang = math.rad(Ply:EyeAngles().y)
        local GX  = P.x + math.cos(Ang) * 450
        local GY  = P.y + math.sin(Ang) * 450
        GX = ((GX % (M.W * CellSize)) + M.W * CellSize) % (M.W * CellSize)
        GY = ((GY % (M.H * CellSize)) + M.H * CellSize) % (M.H * CellSize)
        SpawnEntity(ENT_GOLU, GX, GY, Ply:EyeAngles().y + 180, 0, 4)

        net.Start("GMM_Maze_EntEvent")
        net.WriteUInt(1, 4) -- 1 = golu_appear
        net.Send(Ply)
    end

    -- ----------------------------------------------------------------------
    -- ДОСТИЖЕНИЯ ЗА ПРОХОЖДЕНИЕ DARKMAZE
    -- ----------------------------------------------------------------------
    -- Выдаём:  darkmaze_completed        - за обычный лабиринт 32x32
    --          darkmaze_big_completed    - за гигантский 128x128 (1/8) и 512x512 (1/32)
    --          darkmaze_super_completed  - дополнительно за 512x512 (1/32)
    --
    -- ВСЕ id зарегистрированы САМИМ модулем gmm/shared/achievements.lua
    -- («DARKMAZE - WoowzCore Java Unlocked?», «Это ничего не даёт,
    -- просто для галочки)» и «DARKMAZE 512x512 - БЕЗ КОММЕНТАРИЕВ»).
    -- Поэтому мы их НЕ регистрируем: GMM.Achievements.Register перезаписывает
    -- List[ID] целиком, и повторная регистрация затёрла бы их тексты и иконки.
    --
    -- Учитываем порядок загрузки: bootstrap.lua инклудит achievements.lua ПОСЛЕ
    -- этого файла (строка 237 против 219), поэтому на момент загрузки maze.lua
    -- таблицы GMM.Achievements ещё нет. Отсюда:
    --   1. ничего не делаем на этапе include - только при фактическом прохождении
    --      (к этому моменту модуль давно загружен);
    --   2. Unlock вызываем, только если модуль и функция реально существуют,
    --      иначе на сервере без achievements.lua была бы ошибка;
    --   3. дополнительно проверяем Ach.Get(Id): Unlock незарегистрированного id
    --      молча выходит, и без этой проверки причина была бы не видна;
    --   4. функция объявлена полем GMM.Maze.*, а не local: поле резолвится в
    --      момент вызова, поэтому порядок определений в серверном блоке не важен
    --      (иначе замыкание AITick захватило бы nil).
    --
    -- Unlock существует ТОЛЬКО на сервере, поэтому и хелпер, и его вызов живут
    -- в серверном блоке. Побочный эффект модуля: после выдачи обычного id он сам
    -- проверяет мета-достижение all_achievements.
    -- ----------------------------------------------------------------------
    GMM.Maze.UnlockDarkmazeAchievement = function(Ply, M)
        if not IsValid(Ply) then return nil end

        -- большой лабиринт определяется тем же флагом, что и его палитра:
        -- M.Big ставит Generate для 128x128 и 512x512, M.W >= 128 - страховка
        -- на случай, если флаг когда-нибудь потеряется.
        -- 512x512 определяется по M.Super (плюс страховка по M.W >= 512).
        local IsTable = (type(M) == "table")
        local Width   = IsTable and (M.W or 0) or 0
        local Big     = IsTable and (M.Big == true or Width >= 128)
        local Super   = IsTable and (M.Super == true or Width >= 512)
        local Ids     = {}
        if Super then Ids[#Ids + 1] = "darkmaze_super_completed" end
        if Big then Ids[#Ids + 1] = "darkmaze_big_completed" end
        if not Big then Ids[#Ids + 1] = "darkmaze_completed" end

        local Ach = GMM.Achievements
        if type(Ach) ~= "table" or type(Ach.Unlock) ~= "function" then
            -- модуль достижений не загружен: не ошибка, просто выдавать нечем
            if GMM.Maze.__AchWarned ~= true then
                GMM.Maze.__AchWarned = true
                print("[GMM] [WARN] GMM.Achievements IS NOT AVAILABLE - DARKMAZE ACHIEVEMENT SKIPPED.")
            end
            return nil
        end
        GMM.Maze.__AchWarned = nil

        -- СВОЮ РЕГИСТРАЦИЮ НЕ ДЕЛАЕМ. Все id уже зарегистрированы в
        -- lua/gmm/shared/achievements.lua со своими заголовками, описаниями,
        -- подсказками и иконками. GMM.Achievements.Register перезаписывает
        -- List[ID], поэтому повторная регистрация затёрла бы их тексты.
        -- Проверяем только факт наличия: Unlock незарегистрированного id молча
        -- выходит, и без этой проверки причина была бы не видна.
        local PrimaryId = nil
        local MissingId = nil
        for i = 1, #Ids do
            local Id = Ids[i]
            if type(Ach.Get) == "function" and Ach.Get(Id) == nil then
                MissingId = Id
            else
                Ach.Unlock(Ply, Id)
                if PrimaryId == nil then PrimaryId = Id end
            end
        end
        if MissingId ~= nil and GMM.Maze.__AchMissingWarned ~= MissingId then
            GMM.Maze.__AchMissingWarned = MissingId
            print("[GMM] [WARN] ACHIEVEMENT [" .. string.upper(MissingId) .. "] IS NOT REGISTERED "
                    .. "IN gmm/shared/achievements.lua - UNLOCK WILL BE IGNORED.")
        end

        return PrimaryId
    end

    -- ----------------------------------------------------------------------
    -- Урон, лечение, смерть (смерть = телепорт в случайную точку)
    -- ----------------------------------------------------------------------
    local HealPlayer = function(Ply, Amount)
        local Old = Health[Ply] or 100
        if Old >= 100 then return end
        local New = math.min(100, Old + Amount)
        Health[Ply] = New
        if math.floor(New) ~= math.floor(Old) then
            net.Start("GMM_Maze_Heal")
            net.WriteUInt(math.floor(New) - math.floor(Old), 8)
            net.Send(Ply)
        end
    end

    local DamagePlayer = function(Ply, Amount)
        -- ВОШЕДШИЙ В ФИНАЛЬНЫЕ ВОРОТА БЕССМЕРТЕН: раньше его добивали в тот же
        -- момент, пока он стоит в Воротах (заморозка есть, а защиты от урона не
        -- было). GMM.Maze.Won ставится сервером при завершении испытания.
        if GMM.Maze.Won[Ply] then return end
        if not Spawned[Ply] or not Ply:Alive() or Dying[Ply] then return end
        local Old = Health[Ply] or 100
        local New = Old - Amount
        if New < 0 then New = 0 end
        Health[Ply] = New
        LastHurt[Ply] = CurTime()

        if math.floor(New) ~= math.floor(Old) then
            net.Start("GMM_Maze_Hurt")
            net.WriteUInt(math.min(255, math.ceil(Old - New)), 8)
            net.Send(Ply)
        end

        if New <= 0 then
            Dying[Ply] = true
            GMM.Maze.Dead[Ply] = true
            local DeathPos = Ply:GetPos()
            timer.Simple(1.6, function()
                if not IsValid(Ply) then return end
                local M = GMM.Maze.Current
                if not M then return end
                -- телепорт в МАКСИМАЛЬНО дальнюю точку спавна от места смерти
                -- (расстояние с учётом тора)
                local Spawns = M.Spawns
                local SpanX = M.W * CellSize
                local SpanY = M.H * CellSize
                local Best, BestD = Spawns[1], -1
                for _, Sp in ipairs(Spawns) do
                    local DX = math.abs(Sp[1] - DeathPos.x)
                    local DY = math.abs(Sp[2] - DeathPos.y)
                    DX = math.min(DX, SpanX - DX)
                    DY = math.min(DY, SpanY - DY)
                    local D = DX * DX + DY * DY
                    if D > BestD then BestD = D Best = Sp end
                end
                Ply:SetPos(Vector(Best[1], Best[2], MazeZ + EyeHeight))
                Ply:SetEyeAngles(Angle(0, math.random(0, 359), 0))
                Health[Ply] = 100
                Dying[Ply]  = nil
                GMM.Maze.Dead[Ply] = nil
                net.Start("GMM_Maze_Respawn")
                net.Send(Ply)
            end)
        end
    end

    hook.Add("PlayerDisconnected", "gmm_Maze_Cleanup", function(Ply)
        Spawned[Ply]       = nil
        LinkCooldowns[Ply] = nil
        PendingTurns[Ply]  = nil
        Health[Ply]        = nil
        LastHurt[Ply]      = nil
        Dying[Ply]         = nil
        Completed[Ply]     = nil
        MaxGlitchPlayers[Ply] = nil
        PhaseUntilS[Ply]   = nil
        GMM.Maze.GlitchLevel[Ply] = nil
        GMM.Maze.Hop[Ply] = nil
        GMM.Maze.HopWas[Ply] = nil
        GMM.Maze.HopStacks[Ply] = nil
        GMM.Maze.HopLast[Ply] = nil
        GMM.Maze.Crouching[Ply] = nil
        GMM.Maze.AirUntil[Ply] = nil
        GMM.Maze.Won[Ply] = nil
        LastFootprintS[Ply] = nil
        if IsValid(Ply) then Ply:GodDisable() end
    end)

    -- ----------------------------------------------------------------------
    -- ИИ-тик: движение монстров + синхронизация
    -- ----------------------------------------------------------------------
    GMM.Maze.AITick = function()
        if not GMM.Maze.ServerOn or not GMM.Maze.Current then return end
        local M   = GMM.Maze.Current
        GMM.Maze.UpdateFlicker(M)
        local Now = CurTime()
        local Dt  = 0.15
        EnsureWither()

        for ID, E in pairs(GMM.Maze.Entities) do
            -- удаление GOLU по TTL
            if E.TTL > 0 and Now - E.Born > E.TTL then
                GMM.Maze.Entities[ID] = nil
            else
                local T = E.Type

                if T == ENT_PISECHNIK then
                    -- сталкер: нападает только увидев игрока; замирает под
                    -- взглядом, подкрадывается когда не смотришь; след не теряет
                    local Ply, D = SeenTarget(E, M, 1000)
                    if Ply then
                        local PP = Ply:GetPos()
                        E.Yaw = math.deg(math.atan2(PP.y - E.Y, PP.x - E.X))
                        local Look = Ply:EyeAngles().y
                        local ToE  = math.deg(math.atan2(E.Y - PP.y, E.X - PP.x))
                        local PlayerLooks = math.abs(Wrap180(Look - ToE)) < 40 and D < 450
                        if PlayerLooks then
                            E.State = 1
                            E.Frozen = true
                            E.LookTime = E.LookTime + Dt
                            if E.LookTime > 3 then
                                local CX, CY, X, Y = RandomFarCell(M, E.X, E.Y, 600)
                                E.X, E.Y, E.CX, E.CY, E.LookTime = X, Y, CX, CY, 0
                            end
                        else
                            E.State = 0
                            E.Frozen = false
                            E.LookTime = 0
                            if Now >= E.NextRepath then
                                E.NextRepath = Now + 0.5
                                local PCX = math.floor(PP.x / CellSize)
                                local PCY = math.floor(PP.y / CellSize)
                                E.TX, E.TY = NextStep(M, E.CX, E.CY, PCX, PCY)
                            end
                            if D < 50 and Now >= (E.NextSwipe or 0) then
                                E.NextSwipe = Now + 1.2
                                DamagePlayer(Ply, 10)
                                local CX, CY, X, Y = RandomFarCell(M, E.X, E.Y, 300)
                                E.X, E.Y, E.CX, E.CY = X, Y, CX, CY
                            end
                        end
                    else
                        -- никого не видит: бродит сам по себе (не кучкуется)
                        E.State = 0
                        E.Frozen = false
                        if not E.TX then
                            local Choices = {}
                            for _, D2 in ipairs(DirList) do
                                if OpenForMonster(M, E.CX, E.CY, D2) then Choices[#Choices + 1] = D2 end
                            end
                            if #Choices > 0 then
                                local D2 = Choices[math.random(1, #Choices)]
                                local V  = DirVec[D2]
                                E.TX, E.TY = E.CX + V.x, E.CY + V.y
                            end
                        end
                    end
                elseif T == ENT_PAVEL or T == ENT_SHADOW then
                    -- агрессоры: нападают только увидев игрока; увидев - не
                    -- отстают от следа, после смерти цели забывают её
                    local Ply, D = SeenTarget(E, M, 1000)
                    local Frozen = false
                    if T == ENT_SHADOW and Ply then
                        local PP = Ply:GetPos()
                        if HasLOS(M, E.X, E.Y, PP.x, PP.y) then
                            local Look = Ply:EyeAngles().y
                            local ToE  = math.deg(math.atan2(E.Y - PP.y, E.X - PP.x))
                            if math.abs(Wrap180(Look - ToE)) < 45 then Frozen = true end
                        end
                    end
                    E.Frozen = Frozen
                    if Ply and not Frozen then
                        E.State = 1
                        -- агрессор всегда смотрит на игрока
                        local PP0 = Ply:GetPos()
                        E.Yaw = math.deg(math.atan2(PP0.y - E.Y, PP0.x - E.X))
                        if Now >= E.NextRepath then
                            E.NextRepath = Now + 0.45
                            local PP  = Ply:GetPos()
                            local PCX = math.floor(PP.x / CellSize)
                            local PCY = math.floor(PP.y / CellSize)
                            E.TX, E.TY = NextStep(M, E.CX, E.CY, PCX, PCY)
                        end
                        -- удар: Павел бьёт часто, Тень - редко и больно
                        local SwipeRange = (T == ENT_PAVEL) and 60 or 55
                        local SwipeDmg   = (T == ENT_PAVEL) and 15 or 35
                        local SwipeCd    = (T == ENT_PAVEL) and 0.8 or 1.4
                        if D < SwipeRange and Now >= (E.NextSwipe or 0) then
                            E.NextSwipe = Now + SwipeCd
                            DamagePlayer(Ply, SwipeDmg)
                        end
                    else
                        E.State = 0
                        if Frozen and Ply then
                            -- Тень замерла, но смотрит на тебя
                            local PP2 = Ply:GetPos()
                            E.Yaw = math.deg(math.atan2(PP2.y - E.Y, PP2.x - E.X))
                        end
                    end
                elseif T == ENT_CRYBIRD then
                    -- сидит в тупике и ПРОВОЖАЕТ игрока взглядом; если тот
                    -- подошёл вплотную - улетает в другой тупик
                    local Ply, D = NearestPlayer(E.X, E.Y, 800)
                    if Ply then
                        local PP = Ply:GetPos()
                        E.Yaw = math.deg(math.atan2(PP.y - E.Y, PP.x - E.X))
                    end
                    if Ply and D < 160 and Now >= (E.NextFly or 0) then
                        E.NextFly = Now + 5
                        local DE = M.DeadEnds
                        if #DE > 0 then
                            local Pick = DE[math.random(1, #DE)]
                            local X, Y = CellCenter(Pick[1], Pick[2])
                            E.X, E.Y, E.CX, E.CY = X, Y, Pick[1], Pick[2]
                            net.Start("GMM_Maze_EntEvent")
                            net.WriteUInt(3, 4) -- 3 = crybird_fly
                            net.Broadcast()
                        end
                    end
                elseif T == ENT_GOLU then
                    -- цифровой бог: присутствие успокаивает глючность (клиент),
                    -- сам урона не наносит
                elseif T == ENT_VOIDG then
                    -- VOID-G: обратное GOLU. Сервер здесь ничего не делает -
                    -- урона нет, а рост глючности считается на клиенте в Update
                    -- (по расстоянию до сущности), чтобы не гонять лишний net.
                elseif T == ENT_WITHER then
                    -- WITHER ("увядание"): всегда знает ближайшего живого игрока
                    -- (без LOS), быстро идёт к нему по BFS БЕЗ порталов.
                    local Ply = NearestPlayer(E.X, E.Y, 1e9)
                    local WitherMul = (#player.GetAll() > 1) and 2 or 1
                    E.Speed = (SpawnSpeeds[ENT_WITHER] or 600) * WitherMul
                    if Ply then
                        E.Target = Ply
                        E.State = 1
                        local PP = Ply:GetPos()
                        local SpanX = M.W * CellSize
                        local SpanY = M.H * CellSize
                        local DX = PP.x - E.X
                        local DY = PP.y - E.Y
                        DX = DX - SpanX * math.Round(DX / SpanX)
                        DY = DY - SpanY * math.Round(DY / SpanY)
                        E.Yaw = math.deg(math.atan2(DY, DX))
                        local PCX = ((math.floor(PP.x / CellSize) % M.W) + M.W) % M.W
                        local PCY = ((math.floor(PP.y / CellSize) % M.H) + M.H) % M.H
                        if E.CX == PCX and E.CY == PCY then
                            E.Path, E.PathIdx, E.TX, E.TY = nil, 0, nil, nil
                            E.PathCX, E.PathCY, E.NextRepath = PCX, PCY, 0
                        else
                            local Path = E.Path
                            local PathLen = Path and #Path or 0
                            local Exhausted = Path == nil or (E.PathIdx or 0) >= PathLen
                            local TargetMoved = E.PathCX ~= PCX or E.PathCY ~= PCY
                            if (Exhausted or TargetMoved) and Now >= (E.NextRepath or 0) then
                                Path = GMM.Maze.FindPathNoPortal(M, E.CX, E.CY, PCX, PCY)
                                E.Path = Path
                                E.PathIdx = 0
                                E.TX, E.TY = nil, nil
                                E.PathCX, E.PathCY = PCX, PCY
                                E.NextRepath = Now + 0.35
                            end
                            Path = E.Path
                            if Path ~= nil and Path[1] ~= nil then
                                if E.TX == nil or (E.CX == E.TX and E.CY == E.TY) then
                                    local NextIdx = (E.PathIdx or 0) + 1
                                    local Key = Path[NextIdx]
                                    if Key ~= nil then
                                        E.PathIdx = NextIdx
                                        local TY2 = math.floor(Key / M.W)
                                        E.TX, E.TY = Key - TY2 * M.W, TY2
                                    else
                                        E.TX, E.TY = nil, nil
                                    end
                                end
                            end
                        end
                        local D = math.sqrt(DX * DX + DY * DY)
                        if D < 58 and Now >= (E.NextSwipe or 0) then
                            E.NextSwipe = Now + 1.2
                            DamagePlayer(Ply, 25)
                        end
                    else
                        E.Target = nil
                        E.State = 0
                        E.TX, E.TY = nil, nil
                        E.Path, E.PathIdx = nil, 0
                        E.NextRepath = 0
                    end
                elseif T == ENT_SPONGE then
                    -- САМОЕ ОПАСНОЕ существо: бежит за игроком только увидев его,
                    -- светится красным, газует; бьёт больно, но не с одного удара
                    local Ply, D = SeenTarget(E, M, 1000)
                    if Ply then
                        local PP = Ply:GetPos()
                        E.Yaw = math.deg(math.atan2(PP.y - E.Y, PP.x - E.X))
                        E.State = 1
                        -- сила и скорость губки растут с глючностью цели:
                        -- мало глючности -> слабая и медленная, много -> быстрая и злая
                        local Glitch = GMM.Maze.GlitchLevel[Ply] or 0.5
                        E.Speed = 180 + Glitch * 320
                        if Now >= E.NextRepath then
                            E.NextRepath = Now + 0.25
                            local PCX = math.floor(PP.x / CellSize)
                            local PCY = math.floor(PP.y / CellSize)
                            E.TX, E.TY = NextStep(M, E.CX, E.CY, PCX, PCY)
                        end
                        if D < 64 and Now >= (E.NextSwipe or 0) then
                            E.NextSwipe = Now + 0.5
                            DamagePlayer(Ply, 15 + Glitch * 40)
                        end
                    end
                elseif T == ENT_SPIKES then
                    -- шипы на полу: ранят наступившего; в прыжке (AirUntil) - нет
                    local Ply, D = NearestPlayer(E.X, E.Y, 75)
                    if Ply and D < 64 and Now >= (E.NextSwipe or 0) and Now >= (GMM.Maze.AirUntil[Ply] or 0) then
                        E.NextSwipe = Now + 0.5
                        DamagePlayer(Ply, 20)
                    end
                elseif T == ENT_CARDBOARD then
                    -- картонная статуэтка: статична, но провожает игрока взглядом
                    local Ply = NearestPlayer(E.X, E.Y, 4000)
                    if Ply then
                        local PP = Ply:GetPos()
                        E.Yaw = math.deg(math.atan2(PP.y - E.Y, PP.x - E.X))
                    end
                elseif T == ENT_SKULL then
                    -- летающий череп: преследует ПО КЛЕТКАМ (BFS), нападает
                    -- только увидев игрока, бьёт вплотную и телепортируется
                    local Ply, D = SeenTarget(E, M, 1000)
                    if Ply then
                        local PP = Ply:GetPos()
                        E.Yaw = math.deg(math.atan2(PP.y - E.Y, PP.x - E.X))
                        E.State = 1
                        if Now >= E.NextRepath then
                            E.NextRepath = Now + 0.35
                            local PCX = math.floor(PP.x / CellSize)
                            local PCY = math.floor(PP.y / CellSize)
                            E.TX, E.TY = NextStep(M, E.CX, E.CY, PCX, PCY)
                        end
                        if D < 40 and Now >= (E.NextSwipe or 0) then
                            E.NextSwipe = Now + 1.0
                            DamagePlayer(Ply, 25)
                            local CX, CY, X, Y = RandomFarCell(M, E.X, E.Y, 400)
                            E.X, E.Y, E.CX, E.CY = X, Y, CX, CY
                            E.TX, E.TY = nil, nil
                            E.NextRepath = 0
                            -- после телепорта забывает цель: не преследует издалека
                            E.Target = nil
                            E.LastSeen = 0
                        end
                    end
                elseif T == ENT_TABLET then
                    -- таблетка: подбор снимает случайные 3-20 ПРОЦЕНТОВ глючности.
                    -- ПЕРЕПРЫГИВАЕТСЯ как шипы: в окне прыжка (AirUntil) не подбирается
                    local Ply, D = NearestPlayer(E.X, E.Y, 70)
                    if Ply and D < 60 and Now >= (GMM.Maze.AirUntil[Ply] or 0) then
                        GMM.Maze.Entities[ID] = nil
                        net.Start("GMM_Maze_Tablet")
                        net.WriteUInt(math.random(10, 50), 8)
                        net.Send(Ply)
                        -- остальные клиенты обязаны убрать таблетку сразу,
                        -- иначе она до 2 секунд остаётся фантомом на карте
                        net.Start("GMM_Maze_EntGone")
                        net.WriteUInt(ID, 8)
                        net.Broadcast()
                    end
                elseif T == ENT_RESET then
                    GMM.Maze.Entities[ID] = nil
                    net.Start("GMM_Maze_EntGone")
                    net.WriteUInt(ID, 8)
                    net.Broadcast()
                elseif T == ENT_PHASE then
                    -- фаза: подбор даёт 5-10 секунд сквозь стены и порталы.
                    -- ПЕРЕПРЫГИВАЕТСЯ как шипы
                    local Ply, D = NearestPlayer(E.X, E.Y, 70)
                    if Ply and D < 60 and Now >= (GMM.Maze.AirUntil[Ply] or 0) then
                        GMM.Maze.Entities[ID] = nil
                        local Dur = math.Rand(5, 10)
                        PhaseUntilS[Ply] = CurTime() + Dur
                        net.Start("GMM_Maze_Phase")
                        net.WriteFloat(Dur)
                        net.Send(Ply)
                        net.Start("GMM_Maze_EntGone")
                        net.WriteUInt(ID, 8)
                        net.Broadcast()
                        print("[GMM] Phase picked by [" .. Ply:Nick() .. "]: " .. string.format("%.1f", Dur) .. "s!")
                    end
                elseif T == ENT_GLITCHPILL then
                    -- глючная таблетка: наоборот ДОБАВЛЯЕТ глючность.
                    -- ПЕРЕПРЫГИВАЕТСЯ как шипы - иначе её нельзя миновать
                    local Ply, D = NearestPlayer(E.X, E.Y, 70)
                    if Ply and D < 60 and Now >= (GMM.Maze.AirUntil[Ply] or 0) then
                        GMM.Maze.Entities[ID] = nil
                        net.Start("GMM_Maze_GlitchPill")
                        net.WriteUInt(math.random(10, 50), 8)
                        net.Send(Ply)
                        net.Start("GMM_Maze_EntGone")
                        net.WriteUInt(ID, 8)
                        net.Broadcast()
                    end
                end

                -- движение к целевой ячейке (замершие не двигаются);
                -- если путь идёт через портал - подходим к грани и пересекаем её
                -- на одной клетке с целью: идём ПРЯМО к игроку, а не к центру
                -- клетки - достаём его даже вплотную к стене (укрытия нет)
                local SameCell = false
                if E.Target and IsValid(E.Target) and E.Target:Alive() then
                    local TP = E.Target:GetPos()
                    SameCell = math.floor(TP.x / CellSize) == E.CX and math.floor(TP.y / CellSize) == E.CY
                end
                local ShouldMove = E.Speed > 0 and not E.Frozen and (E.TX or SameCell)
                if T == ENT_PISECHNIK and E.State == 1 then ShouldMove = false end
                if ShouldMove then
                    local AimX, AimY
                    local ViaPortal = false
                    if SameCell then
                        local TP = E.Target:GetPos()
                        AimX, AimY = TP.x, TP.y
                    else
                        local SD = StepDir(M, E.CX, E.CY, E.TX, E.TY)
                        ViaPortal = SD and M.LinkAt[LinkKey(E.CX, E.CY, SD)]
                        if ViaPortal then
                            local V = DirVec[SD]
                            -- целимся чуть ЗА грань портала, чтобы гарантированно
                            -- пересечь её и телепортироваться, а не зависнуть на ней
                            AimX = (E.CX + 0.5) * CellSize + V.x * (CellSize * 0.5 + 14)
                            AimY = (E.CY + 0.5) * CellSize + V.y * (CellSize * 0.5 + 14)
                        else
                            AimX, AimY = CellCenter(E.TX, E.TY)
                        end
                    end
                    local DX = AimX - E.X
                    local DY = AimY - E.Y
                    local Dist = math.sqrt(DX * DX + DY * DY)
                    if Dist < 4 and not ViaPortal and not SameCell then
                        E.TX, E.TY = nil, nil
                    elseif Dist > 0.001 then
                        local Step = math.min(E.Speed * Dt, Dist)
                        local NX = E.X + DX / Dist * Step
                        local NY = E.Y + DY / Dist * Step
                        local NCX = math.floor(NX / CellSize)
                        local NCY = math.floor(NY / CellSize)
                        if NCX ~= E.CX or NCY ~= E.CY then
                            local DBit
                            if NCX ~= E.CX then DBit = (NCX > E.CX) and WALL_E or WALL_W
                            else DBit = (NCY > E.CY) and WALL_S or WALL_N end
                            local LI = M.LinkAt[LinkKey(E.CX, E.CY, DBit)]
                            if LI then
                                if T == ENT_WITHER then
                                    -- WITHER не умеет входить в порталы: не даём
                                    -- пересечь портальную грань даже случайно.
                                    NX, NY = E.X, E.Y
                                else
                                    local CrossX, CrossY, Overshoot
                                    if DBit == WALL_E or DBit == WALL_W then
                                        local EdgeX = (DBit == WALL_E) and (E.CX + 1) * CellSize or E.CX * CellSize
                                        CrossX, CrossY = EdgeX, E.Y
                                        Overshoot = math.abs(NX - EdgeX)
                                    else
                                        local EdgeY = (DBit == WALL_S) and (E.CY + 1) * CellSize or E.CY * CellSize
                                        CrossX, CrossY = E.X, EdgeY
                                        Overshoot = math.abs(NY - EdgeY)
                                    end
                                    NX, NY = GMM.Maze.PortalTransform(M, LI, E.CX, E.CY, DBit, CrossX, CrossY, 0, 0, Overshoot + 0.5)
                                end
                            end
                        end
                        E.X, E.Y = NX, NY
                    end
                end
                -- синхронизировать клетку с реальной позицией: иначе BFS
                -- всегда стартует из клетки спавна и монстры не идут
                E.CX = math.floor(E.X / CellSize)
                E.CY = math.floor(E.Y / CellSize)
            end
        end

        -- ----------------------------------------------------------------------
        -- Испытание: подбор деталей
        -- ----------------------------------------------------------------------
        local SpanXP = M.W * CellSize
        local SpanYP = M.H * CellSize
        for i = 1, #M.Parts do
            if not PartsTakenS[i] then
                local P = M.Parts[i]
                -- подбор с учётом тора и щедрым радиусом (артефакт парит высоко)
                for _, Ply in ipairs(player.GetAll()) do
                    if Spawned[Ply] and Ply:Alive() and not GMM.Maze.Dead[Ply] then
                        local PP = Ply:GetPos()
                        -- кратчайший тора-вектор до артефакта (знаковый)
                        local SDX = P.X - PP.x
                        local SDY = P.Y - PP.y
                        SDX = SDX - SpanXP * math.Round(SDX / SpanXP)
                        SDY = SDY - SpanYP * math.Round(SDY / SpanYP)
                        local DistP = math.sqrt(SDX * SDX + SDY * SDY)
                        -- прямая видимость: НЕЛЬЗЯ подобрать сквозь стену
                        local Clear = DistP < 80
                        if Clear and DistP > 1 then
                            local Hit = GMM.Maze.CastRay(M, PP.x, PP.y, SDX / DistP, SDY / DistP, nil, true)
                            if Hit < DistP - 12 then Clear = false end
                        end
                        -- деталь тоже ПЕРЕПРЫГИВАЕТСЯ: в окне прыжка не подбирается,
                        -- поэтому можно перескочить артефакт и не забирать его
                        if Clear and CurTime() >= (GMM.Maze.AirUntil[Ply] or 0) then
                            PartsTakenS[i] = true
                            PartsLeft = PartsLeft - 1
                            net.Start("GMM_Maze_Part")
                            net.WriteUInt(i, 4)
                            net.Send(Ply)
                            -- артефакт общий: остальные клиенты снимают его
                            -- с карты и из рендера, не получая личный лечебный эффект
                            net.Start("GMM_Maze_PartSync")
                            net.WriteUInt(i, 4)
                            net.Broadcast()
                            HealPlayer(Ply, 25)
                            print("[GMM] Part [" .. (#M.Parts - PartsLeft) .. "/" .. #M.Parts .. "] found by [" .. Ply:Nick() .. "]!")
                            if PartsLeft == 0 then
                                GateActiveS = true
                                net.Start("GMM_Maze_Gate")
                                net.WriteBool(true)
                                net.Broadcast()
                                print("[GMM] The Gate has awakened!")
                            end
                            break
                        end
                    end
                end
            end
        end

        -- ----------------------------------------------------------------------
        -- Испытание: вход в открытые Ворота -> доступ к WOOWZCORE
        -- ----------------------------------------------------------------------
        if GateActiveS and not WinPendingS then
            local G = M.Gate
            local Ply = NearestPlayer(G.X, G.Y, 55)
            if Ply and not Completed[Ply] then
                WinPendingS = true
                Completed[Ply] = true
                -- ЗАМОРОЗКА: вошёл в финальные Ворота -> двигаться больше нельзя.
                -- Ставим на сервере; клиенту придёт своим net-сообщением ниже.
                GMM.Maze.Won[Ply] = true
                -- бессмертие и от урона движка (не только от maze-системы)
                Ply:GodEnable()

                -- ДОСТИЖЕНИЕ: за обычный лабиринт -> darkmaze_completed,
                -- за гигантский 128x128 -> darkmaze_big_completed,
                -- за 512x512 -> darkmaze_big_completed + darkmaze_super_completed.
                -- В мультиплеере достижения получают ВСЕ игроки.
                local AchId = nil
                for _, P in ipairs(player.GetAll()) do
                    if IsValid(P) then
                        local Id = GMM.Maze.UnlockDarkmazeAchievement(P, M)
                        if AchId == nil then AchId = Id end
                    end
                end

                if not file.IsDir("gmm", "DATA") then
                    file.CreateDir("gmm")
                end
                file.Write("gmm/golu_darkmaze_gate.dat", os.date("%Y-%m-%d %H:%M:%S") .. " | " .. Ply:Nick() .. " | " .. (Ply:SteamID64() or "?"))
                print("[GMM] Player [" .. Ply:Nick() .. "] completed DARKMAZE ("
                        .. tostring(M.W) .. "x" .. tostring(M.H) .. ")! Access granted to ALL, achievement ["
                        .. tostring(AchId) .. "] granted to ALL players.")
                -- Тому, кто прошёл: bool true -> клиент ставит себе заморозку
                -- (иначе предикция продолжала бы его двигать, а сервер - нет).
                net.Start("GMM_Maze_Win")
                net.WriteBool(true)
                net.Send(Ply)

                -- Остальным: bool false -> только оверлей и достижение, без заморозки
                for _, P in ipairs(player.GetAll()) do
                    if P ~= Ply then
                        net.Start("GMM_Maze_Win")
                        net.WriteBool(false)
                        net.Send(P)
                    end
                    P:ChatPrint("[GMM] " .. Ply:Nick() .. " прошёл DARKMAZE - достижение получено всеми!")
                end

                -- ==========================================================
                -- ОДИНОЧНАЯ ИГРА -> выход в главное меню через клиентский
                -- disconnect (Ply:Kick на локальном хосте не срабатывает).
                -- МУЛЬТИПЛЕЕР -> через 10 с лабиринт перегенерируется под
                -- новый случайный сид, управление и детали сбрасываются всем.
                -- ==========================================================
                if game.SinglePlayer() then
                    net.Start("GMM_Maze_ToMenu")
                    net.WriteFloat(9.6)
                    net.Send(Ply)
                    print("[GMM] [DARKMAZE] SINGLEPLAYER: RETURN TO MENU IN 9.6S VIA CLIENT DISCONNECT.")
                else
                    timer.Create("GMM_Maze_WinRegen", 10, 1, function()
                        if not GMM.Maze.ServerOn or not GMM.Maze.Current then
                            WinPendingS = false
                            return
                        end
                        local NewSeed = math.random(1, 99999999)
                        print("[GMM] [DARKMAZE] MULTIPLAYER: REGENERATING MAZE WITH NEW SEED [" .. NewSeed .. "].")
                        GMM.Maze.Regenerate(NewSeed)
                    end)
                end
            end
        end

        -- ----------------------------------------------------------------------
        -- Регенерация (через 10 сек без урона)
        -- ----------------------------------------------------------------------
        for _, Ply in ipairs(player.GetAll()) do
            if Spawned[Ply] and Ply:Alive() and not Dying[Ply] then
                if Now - (LastHurt[Ply] or 0) > 10 then
                    HealPlayer(Ply, 0.35)
                end
            end
        end

        -- синхронизация сущностей клиентам
        net.Start("GMM_Maze_Ents")
        local Count = 0
        for _ in pairs(GMM.Maze.Entities) do Count = Count + 1 end
        -- 6 бит (максимум 63) обрезали пакет при долгой игре: после 63 энтити
        -- сервер падал на WriteUInt, и клиенты переставали получать ВСЕ
        -- сущности. 10 бит хватает на весь лимит ID 1..255 с запасом.
        net.WriteUInt(Count, 10)
        for _, E in pairs(GMM.Maze.Entities) do
            net.WriteUInt(E.ID, 8)
            net.WriteUInt(E.Type, 5)
            net.WriteFloat(E.X)
            net.WriteFloat(E.Y)
            net.WriteFloat(E.Yaw)
            net.WriteUInt(E.State, 2)
        end
        net.Broadcast()
    end

    -- ----------------------------------------------------------------------
    -- Выдать сид зашедшему игроку
    -- ----------------------------------------------------------------------
    hook.Add("PlayerInitialSpawn", "gmm_Maze_SendInit", function(Ply)
        if not GMM.Maze.ServerOn or not GMM.Maze.Current then return end
        net.Start("GMM_Maze_Init")
        net.WriteUInt(GMM.Maze.Seed, 32)
        net.Send(Ply)

        -- текущее состояние испытания (для зашедших mid-game)
        local Mask = 0
        local PartTotal = #GMM.Maze.Current.Parts
        for i = 1, PartTotal do
            if PartsTakenS[i] then Mask = Mask + 2 ^ (i - 1) end
        end
        net.Start("GMM_Maze_State")
        net.WriteUInt(Mask, 16)
        net.WriteBool(GateActiveS)
        net.WriteUInt(math.floor(Health[Ply] or 100), 8)
        net.Send(Ply)
    end)

    -- ----------------------------------------------------------------------
    -- Отключение: убираем игрока из всех персональных таблиц аномалий,
    -- иначе ResetSpawnTick продолжает считать его целью и плодит фантомы.
    -- ----------------------------------------------------------------------
    hook.Add("PlayerDisconnected", "gmm_Maze_ServerCleanup", function(Ply)
        GMM.Maze.GlitchLevel[Ply] = nil
        GMM.Maze.Crouching[Ply] = nil
        GMM.Maze.AirUntil[Ply] = nil
        GMM.Maze.Dead[Ply] = nil
        GMM.Maze.Won[Ply] = nil
        MaxGlitchPlayers[Ply] = nil
        PhaseUntilS[Ply] = nil
        LastFootprintS[Ply] = nil
        Completed[Ply] = nil
        Health[Ply] = nil
        LastHurt[Ply] = nil
        Dying[Ply] = nil
        if IsValid(Ply) then Ply:GodDisable() end
    end)

    -- ----------------------------------------------------------------------
    -- Спавн игрока
    -- ----------------------------------------------------------------------
    -- игроки не сталкиваются друг с другом (артефакты/сущности при этом общие)
    hook.Add("ShouldCollide", "gmm_Maze_NoPlayerCollide", function(A, B)
        if GMM.Maze.ServerOn and IsValid(A) and IsValid(B) and A:IsPlayer() and B:IsPlayer() then
            return false
        end
    end)

    hook.Add("PlayerSpawn", "gmm_Maze_PlayerSpawn", function(Ply)
        if not GMM.Maze.ServerOn or not GMM.Maze.Current then return end
        Ply:SetMoveType(MOVETYPE_WALK)
        Ply:SetGravity(0)
        Ply:StripWeapons()
        Ply:StripAmmo()
        local Spawns = GMM.Maze.Current.Spawns
        local Sp = Spawns[1] -- все игроки появляются в одной точке (на кресте)
        Ply:SetPos(Vector(Sp[1], Sp[2], MazeZ + EyeHeight))
        Ply:SetEyeAngles(Angle(0, Sp[3], 0))
        Spawned[Ply]       = true
        LinkCooldowns[Ply] = 0
        Health[Ply]        = 100
        LastHurt[Ply]      = 0
        Dying[Ply]         = nil
    end)

    -- ----------------------------------------------------------------------
    -- Система владеет пространством
    -- ----------------------------------------------------------------------
    hook.Add("PlayerLoadout", "gmm_Maze_BlockLoadout", function(Ply)
        if GMM.Maze.ServerOn then return true end
    end)
    local Disallow = function()
        if GMM.Maze.ServerOn then return false end
    end
    hook.Add("PlayerSpawnProp", "gmm_Maze_BlockProps", Disallow)
    hook.Add("PlayerSpawnSENT", "gmm_Maze_BlockSENT", Disallow)
    hook.Add("PlayerSpawnSWEP", "gmm_Maze_BlockSWEP", Disallow)
    hook.Add("PlayerSpawnNPC", "gmm_Maze_BlockNPC", Disallow)
    hook.Add("PlayerSpawnVehicle", "gmm_Maze_BlockVehicles", Disallow)
    hook.Add("PlayerSpawnRagdoll", "gmm_Maze_BlockRagdolls", Disallow)
    hook.Add("PlayerSpawnEffect", "gmm_Maze_BlockEffects", Disallow)
    hook.Add("CanDrive", "gmm_Maze_BlockDrive", Disallow)
    hook.Add("CanProperty", "gmm_Maze_BlockProperty", Disallow)
    hook.Add("PlayerNoClip", "gmm_Maze_BlockNoclip", Disallow)
end
-- <<<< [SECTION:SERVER] <<<<

-- Автодополнение работает на клиенте, проверка прав и подбор сида - на сервере.
do
    local Command = "gmm_darkmaze_generate"
    local Request = "GMM_Maze_Generate"
    local Types = {}
    for Name in pairs(MazeSizes) do Types[#Types + 1] = Name end
    table.sort(Types, function(A, B) return MazeSizes[A] < MazeSizes[B] end)
    local Usage = Command .. " <seed|" .. table.concat(Types, "|") .. ">"

    local function GenerateMaze(Ply, Arg)
        if IsValid(Ply) and not (Ply:IsListenServerHost() or Ply:IsAdmin()) then
            Ply:ChatPrint("[GMM] Только хост или администратор может генерировать лабиринт.")
            return
        end

        local Size = MazeSizes[string.Trim(Arg):lower()]
        local Seed = tonumber(Arg)
        if Size then
            repeat
                Seed = math.random(1, 99999999)
            until MazeSizeForSeed(Seed) == Size
        end

        if Seed and Seed >= 1 and Seed < 4294967296 then
            GMM.Maze.Regenerate(math.floor(Seed))
        elseif IsValid(Ply) then
            Ply:ChatPrint("[GMM] Укажи сид или тип: " .. Usage)
        else
            print("[GMM] [DARKMAZE] USAGE: " .. string.upper(Usage))
        end
    end

    if SERVER then
        util.AddNetworkString(Request)
        net.Receive(Request, function(_, Ply)
            if IsValid(Ply) then GenerateMaze(Ply, net.ReadString()) end
        end)
    end

    concommand.Add(Command, function(Ply, Cmd, Args)
        local Arg = Args[1] or ""
        if SERVER then
            GenerateMaze(Ply, Arg)
            return
        end
        net.Start(Request)
        net.WriteString(Arg)
        net.SendToServer()
    end, function(Cmd, ArgStr)
        local Prefix = string.Trim(ArgStr or ""):lower()
        local Matches = {}
        for _, Name in ipairs(Types) do
            if Name:sub(1, #Prefix) == Prefix then
                Matches[#Matches + 1] = Cmd .. " " .. Name
            end
        end
        return Matches
    end, Usage)
end

-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- КЛИЕНТ - IIFE: рейкаст-рендер, спрайты, миникарта, HUD, музыка]==]