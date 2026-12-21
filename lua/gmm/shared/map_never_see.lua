-- ######################################################################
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
     10. ИСПЫТАНИЕ "DARKMAZE": найти 5 деталей (шестерня, лампа, плата, ядро,
         катушка), принести к Воротам -> доступ к WOOWZCORE (сервер пишет файл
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
      ЕДИНСТВЕННАЯ команда: gmm_darkmaze_generate <seed> - только хост/консоль,
      сид обязателен; перегенерация у всех игроков, прогресс сбрасывается.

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
local GW         = 32
local GH         = 32
local LoopChance    = 0.07
local LinkCount     = 34   -- база для 32x32; масштабируется в Generate
local SpawnCount    = 8    -- база для 32x32; масштабируется в Generate
local PlayerRadius  = 16
local WalkSpeed     = 175
local SprintSpeed   = 300
local LinkCooldown  = 0.15
local MaxRaySteps   = 64
local TraceDistance = 1100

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
    local B = M.Cells[CY + 1][CX + 1]
    if CX == 0 then B = B - bit.band(B, WALL_W) end
    if CX == M.W - 1 then B = B - bit.band(B, WALL_E) end
    if CY == 0 then B = B - bit.band(B, WALL_N) end
    if CY == M.H - 1 then B = B - bit.band(B, WALL_S) end
    return B
end

-- ----------------------------------------------------------------------
-- Генерация: обход -> петли -> узлы -> тупики -> объекты -> спавны
-- ----------------------------------------------------------------------
GMM.Maze.Generate = function(Seed)
    local Rand  = GMM.Maze.NewRNG(Seed)

    -- ==================================================================
    -- РАЗМЕР ЛАБИРИНТА ЗАВИСИТ ОТ СИДА: 3% шанс на гигантский 128x128.
    -- ==================================================================
    -- Хэш считается ОТДЕЛЬНО от основного RNG (Park-Miller) и НЕ расходует
    -- его розыгрыши - поэтому все существующие сиды дают ту же планировку,
    -- что и раньше, а размер меняется только у «особых» сидов.
    -- Детерминизм обязателен: сервер и каждый клиент вызывают Generate(Seed)
    -- самостоятельно, и при разном размере M.Cells разъехались бы полностью.
    -- GW/GH используются ТОЛЬКО внутри этой функции, весь остальной код берёт
    -- размер из M.W / M.H - поэтому больше менять ничего не нужно.
    -- Только целочисленная арифметика, все значения < 2^53 (точны в double).
    GW, GH = 32, 32
    local BigMaze = false
    do
        local SzH = (Seed * 20261) % 2147483647
        SzH = (SzH * 48271) % 2147483647
        SzH = bit.bxor(SzH, math.floor(SzH / 32768))
        SzH = (SzH * 69621) % 2147483647
        SzH = bit.bxor(SzH, math.floor(SzH / 1024))
        if SzH % 100 < 3 then
            GW, GH = 128, 128
            BigMaze = true
        end
    end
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
    -- пропорционально линейному размеру, иначе на 128x128 порталов и точек
    -- спавна было бы в 16 раз меньше относительно площади.
    local LinkN  = math.floor(LinkCount * GW / 32)
    local SpawnN = math.floor(SpawnCount * GW / 32)
    -- пробои границ (петли): чем больше карта, тем их плотнее - иначе
    -- гигантский лабиринт читается как бесконечный коридор без проходов
    local LoopP  = BigMaze and 0.11 or 0.09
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
    local RoomCount = BigMaze and 44 or 5
    for _ = 1, RoomCount do
        local RW = BigMaze and (8 + math.floor(Rand() * 14)) or (3 + math.floor(Rand() * 3))  -- 8..21 / 3..5
        local RH = BigMaze and (6 + math.floor(Rand() * 12)) or (3 + math.floor(Rand() * 3))  -- 6..17 / 3..5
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
        local RoomStamps = BigMaze and 34 or 3
        for r = 1, RoomStamps do
            local Kind = RoomKinds[1 + math.floor(Rand() * #RoomKinds)]
            local RW2, RH2
            if BigMaze then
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
            local FarEnough = math.abs(X2 - X1) + math.abs(Y2 - Y1) >= 8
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
    for i = 1, LinkN do
        if Links[i] and not Links[i].Boundary and EffectCount < 2 and Rand() < 0.15 then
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
    local ObjMul   = BigMaze and 12 or 1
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
    local GateGap = math.max(20, math.floor(GW * 0.6))   -- 32x32 -> 20, 128x128 -> 76
    local GateFound = false
    for _ = 1, 600 do
        -- отступ 2 клетки от краёв: на самой границе решётки грань заменена
        -- порталом тора, и ворота впритык к нему читались бы двусмысленно
        local CX = 2 + math.floor(Rand() * math.max(1, GW - 4))
        local CY = 2 + math.floor(Rand() * math.max(1, GH - 4))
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
            local CX = 2 + math.floor(Rand() * math.max(1, GW - 4))
            local CY = 2 + math.floor(Rand() * math.max(1, GH - 4))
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
        for cy = 0, GH - 1 do
            for cx = 0, GW - 1 do
                local d = math.abs(cx - Spawns[1][4]) + math.abs(cy - Spawns[1][5])
                if d > BestD then
                    BestD = d
                    GateCX, GateCY = cx, cy
                end
            end
        end
    end
    local Gate = { X = (GateCX + 0.5) * CellSize, Y = (GateCY + 0.5) * CellSize, CX = GateCX, CY = GateCY }

    -- ==================================================================
    -- 5 ДЕТАЛЕЙ: ПОЛНОСТЬЮ СЛУЧАЙНЫЕ ПОЗИЦИИ ПО ВСЕМУ ЛАБИРИНТУ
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
    -- Деталей ОБЯЗАТЕЛЬНО должно быть 5 (сервер держит PartsLeft = 5), поэтому
    -- после основной попытки идут два запасных пути с ослаблением требований
    -- и в конце - честный перебор всех клеток решётки.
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

    local GateGap = math.max(10, math.floor(GW / 3))   -- 32x32 -> 10, 128x128 -> 42
    local PartGap = math.max(8, math.floor(GW / 4))    -- 32x32 -> 8,  128x128 -> 32

    for i = 1, 5 do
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

        -- запасной путь 2: честный перебор решётки (деталей должно быть 5)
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
                    if FlickerCount < 22 and bit.band(B, D) == 0 and not LinkAt[LinkKey(x, y, D)] and Rand() < 0.05 then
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

    return {
        Seed     = Seed,
        Big      = BigMaze,   -- 128x128: клиент по нему включает свою палитру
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
    local Tent = (Axis == 0) and PX + Delta or PY + Delta
    local Span = (Axis == 0) and M.W * CellSize or M.H * CellSize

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
    local NX, NY, HasLink, NewLast = GMM.Maze.MoveAxis(M, PX, PY, 0, VX * Dt, Now, LastLink, Phase)
    if HasLink then return NX, NY, true, NewLast end

    NX, NY, HasLink, NewLast = GMM.Maze.MoveAxis(M, NX, NY, 1, VY * Dt, Now, NewLast, Phase)
    if HasLink then return NX, NY, true, NewLast end

    if not Phase then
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
            net.WriteUInt(Ev.Index, 8)
            net.WriteBool(LDef ~= nil and LDef.Effect == true)
            net.WriteBool(LDef ~= nil and LDef.Rainbow == true)
            if LDef and LDef.Rainbow then
                net.WriteUInt(LDef.DestIdx or 0, 8)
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
            net.WriteUInt(Cells[i], 16)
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
            local Index = net.ReadUInt(16)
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
        PartsLeft   = 5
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
        net.WriteUInt(0, 5)
        net.WriteBool(false)
        net.WriteUInt(100, 8)
        net.Broadcast()
        print("[GMM] Maze regenerated: seed [" .. Seed .. "]! Progress reset for all.")
    end

    -- ЕДИНСТВЕННАЯ команда лабиринта: gmm_darkmaze_generate <seed> (только хост
    -- или консоль сервера). Сид ОБЯЗАТЕЛЕН. Обновляется у всех игроков,
    -- прогресс сбрасывается. Конваров нет - это единственный пульт управления.
    concommand.Add("gmm_darkmaze_generate", function(Ply, Cmd, Args)
        if IsValid(Ply) and not (Ply:IsListenServerHost() or Ply:IsAdmin()) then
            Ply:ChatPrint("[GMM] Только хост может генерировать лабиринт.")
            return
        end
        local Seed = tonumber(Args[1] or "")
        if not Seed or Seed <= 0 then
            if IsValid(Ply) then
                Ply:ChatPrint("[GMM] Укажи сид: gmm_darkmaze_generate <seed>")
            else
                print("[GMM] [DARKMAZE] SEED REQUIRED: gmm_darkmaze_generate <seed>")
            end
            return
        end
        GMM.Maze.Regenerate(math.floor(Seed))
    end)



    -- ----------------------------------------------------------------------
    -- Генерация при загрузке карты
    -- ----------------------------------------------------------------------
    hook.Add("InitPostEntity", "gmm_Maze_Generate", function()
        GMM.Maze.ServerOn = true
        GMM.Maze.Seed = math.random(1, 99999999)
        GMM.Maze.Current = GMM.Maze.Generate(GMM.Maze.Seed)
        GMM.Maze.ExploredCells = {}
        PartsTakenS = {}
        PartsLeft   = 5
        GateActiveS = false
        Completed   = {}
        print("[GMM] Maze generated: seed [" .. GMM.Maze.Seed .. "], links [" .. #GMM.Maze.Current.Links .. "], deadends [" .. #GMM.Maze.Current.DeadEnds .. "]!")

        SelectMapMusic()

        GMM.Maze.SpawnMonsters()
        timer.Create("GMM_Maze_AI", 0.15, 0, GMM.Maze.AITick)
        timer.Create("GMM_Maze_Golu", 240, 0, GMM.Maze.GoluEvent) -- GOLU - редкий
        timer.Create("GMM_Maze_ResetSpawner", 2.5, 0, GMM.Maze.ResetSpawnTick)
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
            for Id, OldE in pairs(GMM.Maze.Entities) do
                if (OldE.Born or 0) < OldBorn then
                    OldID, OldBorn = Id, OldE.Born or 0
                end
            end
            NewID = OldID or 1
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
    local SpawnSpeeds = { [ENT_PISECHNIK] = 150, [ENT_PAVEL] = 200, [ENT_CRYBIRD] = 0, [ENT_SHADOW] = 260, [ENT_SPONGE] = 420, [ENT_SPIKES] = 0, [ENT_TOILET] = 0, [ENT_CARDBOARD] = 0, [ENT_SKULL] = 300, [ENT_GOLU] = 0, [ENT_TABLET] = 0, [ENT_PHASE] = 0, [ENT_GLITCHPILL] = 0, [ENT_VOIDG] = 0 }
    local SpawnCursor = 0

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
            for _, T in ipairs(Extra) do SpawnRoster[#SpawnRoster + 1] = T end
        end

        -- интервал спавна короче на большой карте: площадь в 16 раз больше,
        -- при прежних 12 с лабиринт оставался бы пустым очень долго
        local Every = (M.W >= 128) and 6 or 12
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
    -- Существо сброса: часто спавнится ТОЛЬКО пока кто-то на 100% глючности,
    -- рядом с этим игроком (2..7 клеток). Исчезает везде, когда максимум ушёл.
    -- ----------------------------------------------------------------------
    GMM.Maze.ResetSpawnTick = function()
        if not GMM.Maze.ServerOn or not GMM.Maze.Current then return end
        local M = GMM.Maze.Current

        local Candidates = {}
        for Ply, Flag in pairs(MaxGlitchPlayers) do
            if Flag and IsValid(Ply) and Ply:Alive() then
                Candidates[#Candidates + 1] = Ply
            end
        end

        if #Candidates == 0 then
            -- 100% больше ни у кого - существа сброса исчезают везде
            for ID, E in pairs(GMM.Maze.Entities) do
                if E.Type == ENT_RESET then
                    GMM.Maze.Entities[ID] = nil
                    net.Start("GMM_Maze_EntGone")
                    net.WriteUInt(ID, 8)
                    net.Broadcast()
                end
            end
            return
        end

        local Count = 0
        for _, E in pairs(GMM.Maze.Entities) do
            if E.Type == ENT_RESET then Count = Count + 1 end
        end
        if Count >= 4 then return end

        local Ply = Candidates[math.random(1, #Candidates)]
        local PP  = Ply:GetPos()
        local PCX = math.floor(PP.x / CellSize)
        local PCY = math.floor(PP.y / CellSize)
        for _ = 1, 40 do
            local CX = math.random(0, M.W - 1)
            local CY = math.random(0, M.H - 1)
            local DXc = math.abs(CX - PCX)
            local DYc = math.abs(CY - PCY)
            DXc = math.min(DXc, M.W - DXc)
            DYc = math.min(DYc, M.H - DYc)
            local DistCells = DXc + DYc
            if DistCells >= 2 and DistCells <= 7 then
                local X, Y = CellCenter(CX, CY)
                local Occupied = false
                for _, E in pairs(GMM.Maze.Entities) do
                    if math.abs(E.X - X) < CellSize * 0.6 and math.abs(E.Y - Y) < CellSize * 0.6 then
                        Occupied = true
                        break
                    end
                end
                if not Occupied then
                    SpawnEntity(ENT_RESET, X, Y, 0, 0)
                    break
                end
            end
        end
    end

    -- ----------------------------------------------------------------------
    -- ДОСТИЖЕНИЯ ЗА ПРОХОЖДЕНИЕ DARKMAZE
    -- ----------------------------------------------------------------------
    -- Выдаём:  darkmaze_completed      - за обычный лабиринт 32x32
    --          darkmaze_big_completed  - за гигантский 128x128 (3% сидов)
    --
    -- ОБА id зарегистрированы САМИМ модулем gmm/shared/achievements.lua
    -- (заголовки «DARKMAZE - WoowzCore Java Unlocked?» и «Это ничего не даёт,
    -- просто для галочки)», иконки other/achievements/darkmaze[_big].png).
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
        -- M.Big ставит Generate (3% сидов), M.W >= 128 - страховка на случай,
        -- если флаг когда-нибудь потеряется
        local Big = (type(M) == "table") and (M.Big == true or (M.W or 0) >= 128)
        local Id  = Big and "darkmaze_big_completed" or "darkmaze_completed"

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

        -- СВОЮ РЕГИСТРАЦИЮ НЕ ДЕЛАЕМ. Оба id - darkmaze_completed и
        -- darkmaze_big_completed - УЖЕ зарегистрированы в
        -- lua/gmm/shared/achievements.lua со своими заголовками, описаниями,
        -- подсказками и иконками (other/achievements/darkmaze.png и
        -- darkmaze_big.png). GMM.Achievements.Register перезаписывает List[ID],
        -- поэтому повторная регистрация затёрла бы их тексты и иконки своими.
        -- Проверяем только факт наличия: Unlock незарегистрированного id молча
        -- выходит, и без этой проверки причина была бы не видна.
        if type(Ach.Get) == "function" and Ach.Get(Id) == nil then
            if GMM.Maze.__AchMissingWarned ~= Id then
                GMM.Maze.__AchMissingWarned = Id
                print("[GMM] [WARN] ACHIEVEMENT [" .. string.upper(Id) .. "] IS NOT REGISTERED "
                        .. "IN gmm/shared/achievements.lua - UNLOCK WILL BE IGNORED.")
            end
            return nil
        end

        Ach.Unlock(Ply, Id)
        return Id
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
                    -- существо сброса: существует только при 100% глючности.
                    -- Подбор ВСЕГДА сбрасывает глючность на 50% (без «сбоя»).
                    -- После поднятия исчезает везде.
                    local Ply, D = NearestPlayer(E.X, E.Y, 70)
                    if Ply and D < 60 and MaxGlitchPlayers[Ply] and Now >= (GMM.Maze.AirUntil[Ply] or 0) then
                        GMM.Maze.Entities[ID] = nil
                        local Target = 50
                        net.Start("GMM_Maze_Reset")
                        net.WriteUInt(Target, 8)
                        net.Send(Ply)
                        net.Start("GMM_Maze_EntGone")
                        net.WriteUInt(ID, 8)
                        net.Broadcast()
                    end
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
                            print("[GMM] Part [" .. (5 - PartsLeft) .. "/5] found by [" .. Ply:Nick() .. "]!")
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
                -- за гигантский 128x128 -> darkmaze_big_completed.
                -- В мультиплеере достижение получают ВСЕ игроки.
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
        for i = 1, 5 do
            if PartsTakenS[i] then Mask = Mask + 2 ^ (i - 1) end
        end
        net.Start("GMM_Maze_State")
        net.WriteUInt(Mask, 5)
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

-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
-- КЛИЕНТ - IIFE: рейкаст-рендер, спрайты, миникарта, HUD, музыка
-- >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>>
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

            PART_SPRITES = { Mats.Gear, Mats.Tube, Mats.Board, Mats.Core, Mats.Coil }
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

        local PartNames = { "ШЕСТЕРНЯ", "ЛАМПА", "ПЛАТА", "ЯДРО", "КАТУШКА" }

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
            local Index = CY * M.W + CX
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
                net.WriteUInt(Queue[i], 16)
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
        local MusicVolume  = 0.9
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

        GMM.Maze.SuspendInvertedMusic = function()
            if GMM.Maze.__InvertAudioOn ~= true then return end
            GMM.Maze.__InvertAudioOn = false
            GMM.Maze.__InvertAppliedChannel = nil
            GMM.Maze.__AppliedRate   = 1
            GMM.Maze.__NextRateApply = 0
            if IsValid(MusicChannel) then
                pcall(function() MusicChannel:SetVolume(MusicVolume) end)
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
            BaseVolume  = BaseVolume or MusicVolume

            if On ~= WasOn then
                GMM.Maze.__InvertAudioOn = On
                GMM.Maze.__AppliedRate   = On and GMM.Maze.InvertMusicRate or 1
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
                    GMM.Maze.__AppliedRate = GMM.Maze.InvertMusicRate
                    if Ch.SetPlaybackRate ~= nil then
                        pcall(function() Ch:SetPlaybackRate(GMM.Maze.InvertMusicRate) end)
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
                    MusicChannel:SetVolume(MusicVolume)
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
                    MusicChannel:SetVolume(MusicVolume)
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
            GMM.Maze.__InvertLink      = nil
            GMM.Maze.__InvertAt        = 0
            GMM.Maze.Intensity       = 0
            GMM.Maze.VoidGMadness    = 0
            GMM.Maze.VoidGFlashUntil = 0
            GMM.Maze.InDeadEnd       = false
            GMM.Maze.ClientHop       = { Until = 0, Stacks = 0, Last = 0 }
            GMM.Maze.TVNextSound     = 0
            GMM.Maze.NextGlitchSend  = 0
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
            local Mask = net.ReadUInt(5)
            for i = 1, 5 do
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

        net.Receive("GMM_Maze_Reset", function()
            local Target = net.ReadUInt(8)
            -- существо сброса выставляет глючность РОВНО в Target процентов
            if DebugIntensity < 0 then
                local NewProgress = (Target / 100) ^ (1 / 1.3)
                local Scale = TimeScale
                if Scale > 0 then
                    GMM.Maze.PlayTime = (GraceTime + NewProgress * BuildUpTime) / Scale
                end
            end
            GMM.Maze.LoopPulseUntil = RealTime() + 0.6
            if Target >= 100 then
                -- «сбой»: сброс не сработал, глючность осталась на 100%
                GMM.Maze.TouchFlashUntil = RealTime() + 0.5
                TabletFlashText  = "СБОЙ СБРОСА: 100%"
            else
                TabletFlashText  = "ГЛЮЧНОСТЬ СБРОШЕНА: " .. Target .. "%"
            end
            TabletFlashUntil = RealTime() + 2.5
        end)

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
            for i = 1, 5 do
                if PartsTaken[i] then Count = Count + 1 end
            end
            PartFlashText  = "НАЙДЕНО: " .. PartNames[Idx] .. " (" .. Count .. "/5)"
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
            PartFlashText  = "АРТЕФАКТ ЗАБРАН: " .. (PartNames[Idx] or "?")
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
                local Index = net.ReadUInt(16)
                if Index < Limit then
                    local CX = Index % M.W
                    local CY = math.floor(Index / M.W)
                    local Row = Explored[CY + 1]
                    if Row then Row[CX + 1] = 1 end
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
            local LinkIdx = net.ReadUInt(8)
            local IsEffect = net.ReadBool()
            local IsRainbow = net.ReadBool()
            if IsRainbow then
                local DIdx = net.ReadUInt(8)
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
                if Now - (E.Seen or 0) > 2 then RemoteEnts[ID] = nil end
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
                { "HUDPaint", "gmm_horror_debug" },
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
                    { "PlayerBindPress", { gmm_Limbo_BlockBinds = true } },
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
                if T == 4 or T == 6 or T == 3 then
                    local D = GMM.Maze.NearestImageDist(M, E.X, E.Y)
                    if D then
                        if T == 4 and (not SpongeDist or D < SpongeDist) then SpongeDist = D end
                        if T == 6 and (not GoluDist or D < GoluDist) then GoluDist = D end
                        local Range = 700
                        if D < Range * Range then
                            local K = 1 - math.sqrt(D) / Range
                            local r, g, b
                            if T == 6 then r, g, b = 255, 40, 50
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
                SpongeChannel:SetVolume(SpongeVolume)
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

                if IsValid(HorrorChannel) then
                    HorrorChannel:SetVolume(AudioGlitch * 0.5)
                    if HorrorChannel.SetPlaybackRate ~= nil then
                        HorrorChannel:SetPlaybackRate(math.Clamp(1 + (Rate - 1) * 0.6, 0.7, 1.4))
                    end
                end
                if IsValid(MusicChannel) then
                    local BaseVol = (1 - AudioGlitch * 0.65) * MusicVolume
                    GMM.Maze.UpdateInvertedMusic(RT, BaseVol)
                    if not GMM.Maze.Invert then
                        MusicChannel:SetVolume(BaseVol)
                        -- Rate применяем НЕ каждый кадр: частая смена скорости
                        -- на потоке тоже даёт микро-треск. 8 раз в секунду и
                        -- только при заметном изменении - плавно и без артефактов.
                        if MusicChannel.SetPlaybackRate ~= nil
                                and RT >= (GMM.Maze.__NextRateApply or 0) then
                            GMM.Maze.__NextRateApply = RT + 0.12
                            local Applied = GMM.Maze.__AppliedRate or 1
                            if math.abs(Applied - Rate) > 0.004 then
                                GMM.Maze.__AppliedRate = Rate
                                MusicChannel:SetPlaybackRate(Rate)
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
            local RiseNow = Lerp(SmoothK, 120, DepthRise)
            local FallNow = Lerp(SmoothK, 120, DepthFall)

            GMM.Maze.UpdateFlicker(M)
            for i = 1, RayCount do
                local DX = ViewCos * OffCos[i] + ViewSin * OffSin[i]
                local DY = ViewSin * OffCos[i] - ViewCos * OffSin[i]
                local Dist, Side, IsLink, HX, HY, LinkIdx = GMM.Maze.CastRay(M, ViewX, ViewY, DX, DY, nil, false, LinkPasses[i], GMM.Maze.FlickerOpen[i])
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
            if Collapse > 0 then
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
                    if Dv > 1 and GMM.Maze.CastRay(M, ViewX, ViewY, DXv / Dv, DYv / Dv, nil, true) >= Dv - 16 then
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
            if SX + HalfW < 0 or SX - HalfW > ScreenW then return end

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
            local Bands = CeilingBands
            local CeilM = GMM.Maze.Current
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
                        local FX = (WX / CellSize) % 1
                        local FY = (WY / CellSize) % 1
                        local Seam = (FX < 0.07 or FX > 0.93 or FY < 0.07 or FY > 0.93)
                        local Bright = 1 - MidD / TraceDistance
                        Bright = Bright * Bright
                        local R, G, B
                        local TileSq
                        if Seam then
                            -- красный стык панелей; при распаде переливается разными цветами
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
                        -- ВЫСОКИЕ КОМНАТЫ: холодная подсветка панелей и рёбра,
                        -- чтобы завышенный потолок читался как отдельный зал
                        if BandCeil > WallHeight then
                            R = R * 0.72 + 10 + 26 * Bright
                            G = G * 0.86 + 18 + 30 * Bright
                            B = B * 1.08 + 30 + 38 * Bright
                            if Seam then
                                R = R + 30 * Bright
                                G = G + 64 * Bright
                                B = B + 80 * Bright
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
            local Breath  = 1 + math.sin(Now * 1.15) * 0.02 * (1 + Intensity * 3)
            local NarrowT = math.Clamp((NarrowUntil - Now) / 0.7, 0, 1)
            local Narrow  = 1 + math.sin(NarrowT * math.pi) * 0.35 * Intensity
            local Scale   = Breath * Narrow
            local BotWorld = ViewEyeHeight * Scale
            local RuneWindow   = math.floor(Now * 1.5)
            local PhraseWindow = math.floor(Now * 0.7)
            local WallM = GMM.Maze.Current

            for i = 1, RayCount do
                local Prev = Depth[i - 1] or Depth[i]
                local Next = Depth[i + 1] or Depth[i]
                local Dist = (Prev + Depth[i] * 2 + Next) * 0.25
                if Dist < 16 then Dist = 16 end
                if Collapse > 0 then
                    -- растяжение пространства: стены плавно по синусу то дальше,
                    -- то ближе (лёгкая волна по колонкам), нарастает с Collapse
                    Dist = Dist * (1 + math.sin(Now * 0.7 + i * 0.03) * 0.13 * Collapse)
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

                if Collapse > 0 then
                    -- ПЛАВНЫЙ глюк: две наложенные синус-волны = «живое» дрожание
                    -- колонки, амплитуда растёт с Collapse (сильнее на максимуме)
                    local Warp = math.sin(Now * 0.9 + i * 0.35) + 0.5 * math.sin(Now * 2.3 + i * 0.13)
                    X = X + Warp * 12 * Collapse
                    local Breath = math.sin(Now * 0.7 + i * 0.22) + 0.4 * math.sin(Now * 1.9 + i * 0.41)
                    TopY    = TopY + Breath * 16 * Collapse
                    BottomY = BottomY + Breath * 9 * Collapse
                end

                local R, G, B
                local SideMul = (SideHit[i] == 0) and 0.80 or 1.0
                local Flicker = 0.85 + Hash(Dist * 0.01 + i, RuneWindow) * 0.3
                local Base = (16 + 66 * Bright) * SideMul
                R = (Base * 0.80 + 34 * Intensity * Bright) * Flicker
                G = (Base * 0.86) * Flicker
                B = (Base * 1.12 + 10 * Bright) * Flicker
                if Collapse > 0 then
                    -- плавный дрейф цвета по синусу: без вспышек канала и
                    -- инверсий, медленно и мягко (безопасно для глаз)
                    local Drift = Collapse * (0.3 + Bright)
                    R = R + math.sin(Now * 0.5 + i * 0.18) * 34 * Drift
                    G = G + math.sin(Now * 0.4 + i * 0.18 + 2.1) * 26 * Drift
                    B = B + math.sin(Now * 0.6 + i * 0.18 + 4.2) * 40 * Drift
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
                                local ScaleMul = 1
                                local JitX, JitY = 0, 0
                                if GlitchK > 0.25 then
                                    ScaleMul = 1 + math.sin(Now * 11 + It.X * 0.1) * 0.10 * GlitchK
                                    if Hash(SeedId, math.floor(Now * 6)) > 0.92 then
                                        ScaleMul = ScaleMul + 0.5 * GlitchK
                                    end
                                end
                                if GlitchK > 0.35 and Hash(SeedId, math.floor(Now * 17)) > 0.7 then
                                    JitX = math.random(-10, 10) * GlitchK
                                    JitY = math.random(-10, 10) * GlitchK
                                end
                                Mdl:SetModelScale((MD.Scale or 1) * ScaleMul, 0)

                                -- ровно на пол: нижняя точка модели = уровень пола
                                -- (функция учитывает смещение origin от низа)
                                local Fly = MD.FlyHeight or 0
                                if Fly > 0 then Fly = Fly + math.sin(Now * 2 + SeedId) * 8 end
                                -- +26 дефолтный подъём: заметно над полом, не «под» ним
                                local BaseZ = ModelFloorZ(MD.Path, (MD.Scale or 1) * ScaleMul, MazeZ) + Fly

                                -- ==============================================
                                -- ГЛАВНЫЙ ФИКС 3D-МОДЕЛЕЙ: компенсация sin -> tan
                                -- ==============================================
                                -- Софтверный рейкаст проецирует ВСЁ (стены, пол,
                                -- спрайты) формулой  (Perp / Dist) * FocalPixels,
                                -- где Dist - ЕВКЛИДОВО расстояние. То есть через
                                -- SIN угла отклонения от оси взгляда.
                                -- cam.Start3D - настоящая перспектива движка:
                                --   (Perp / Fwd) * Focal, то есть TANGENS угла.
                                -- Фокалы при этом совпадают: FocalPixels =
                                -- Width*0.5/HalfTanH, а HalfTanH считается по той
                                -- же 4:3-формуле Source, что и fov в cam.Start3D
                                -- (HalfTanH = tan(Fov/2)*(W/H)/(4/3)). Значит
                                -- единственное расхождение - именно sin против tan.
                                --
                                -- ЧИСЛЕННО ПО ТВОЕМУ ЛОГУ (DRAW #22, ящик):
                                --   eye=909,708  model=576,704  -> Dist=333, Fwd=63.5, Perp=326.9
                                --   угол от оси взгляда = 79°
                                --   софт-проекция:   x = 960 + sin(79°)*732.7 = 1679  -> В ЭКРАНЕ (CenterCi=167)
                                --   проекция движка: x = 960 + tan(79°)*732.7 = 4733  -> ЗА ЭКРАНОМ (ширина 1920)
                                -- DrawModel() честно вызывался (nodraw=true - это
                                -- норма для ручной отрисовки), а пиксели улетали за
                                -- границу кадра. Чем дальше от центра экрана - тем
                                -- сильнее расхождение, поэтому моделей не было видно
                                -- ВООБЩЕ, и никаких ошибок движок не сообщал.
                                --
                                -- КОМПЕНСАЦИЯ ТОЧНАЯ, а не приблизительная:
                                -- сдвигаем модель вдоль оси взгляда с Fwd на Dist.
                                --   tan(θ') = Perp / Dist = sin(θ)  -> ТОТ ЖЕ пиксель, что у стен;
                                --   размер  = h / Fwd' = h / Dist   -> ТОТ ЖЕ размер, что у спрайта;
                                --   вертикаль = Δz / Dist           -> ТОТ ЖЕ горизонт.
                                -- PushOut = Dist - Fwd >= 0 всегда (Dist = корень из Fwd²+Perp²).
                                -- ==============================================
                                local PushOut = Dist - Fwd
                                if PushOut < 0 then PushOut = 0 end

                                -- ВТОРАЯ ПОЛОВИНА ФИКСА: вертикаль.
                                -- Рейкаст: y = HorizonY - (dz / Dist) * FocalPixels
                                -- Движок (камера pitch=0, вьюпорт на весь экран,
                                -- горизонт в центре): y = ScreenH/2 - (dz' / Dist) * FocalPixels
                                -- Приравниваем и решаем относительно dz':
                                --   dz' = dz + (ScreenH/2 - HorizonY) * Dist / FocalPixels
                                -- То есть модель нужно ПОДНЯТЬ/ОПУСТИТЬ ровно на ту
                                -- разницу, на которую рейкаст сдвинул горизонт,
                                -- пересчитанную из пикселей в мировые юниты.
                                -- Проверка по твоему логу (ТВ, pitch вниз 29.11°):
                                --   HorizonY=108, ScreenH/2=540, Dist=165, Focal=732.7
                                --   ShearZ = (540-108)*165/732.7 = +97.2
                                --   dz = -15980 - (-15912) = -68  ->  dz' = -68 + 97 = +29
                                --   движок: y = 540 - (29/165)*732.7 = 411
                                --   рейкаст: y = 108 + (68/165)*732.7 = 410   <-- совпало
                                -- Без сдвига движок рисовал ТВ на y = 842 вместо 410,
                                -- поэтому вне центра экрана моделей и не было видно.
                                -- Диапазон покрыт полностью: clamp горизонта в рейкасте
                                -- (+-0.4*ScreenH = +-0.59 в единицах Focal) плюс
                                -- полуугол камеры tan(VFov/2) = 0.727 дают ровно тот же
                                -- интервал dz/Dist, который показывает рейкаст.
                                local ShearZ = 0
                                if FocalPixels > 0 then
                                    ShearZ = (ScreenH * 0.5 - HorizonY) * Dist / FocalPixels
                                end

                                -- ============================================
                                -- ОКОНЧАТЕЛЬНОЕ РЕШЕНИЕ: НАСТОЯЩАЯ МИРОВАЯ ПОЗИЦИЯ
                                -- ============================================
                                -- Предыдущие две версии (PushOut по горизонтали и
                                -- ShearZ по вертикали) подгоняли модель под формулу
                                --   x = W/2 + (Perp/Dist)*Focal,  y = HorizonY - (dz/Dist)*Focal
                                -- Это SIN-проекция. Но стены рейкаст строит по-другому:
                                -- луч каждой колонки берётся из
                                --   OffAngle[i] = math.atan(Frac * HalfTanH)
                                -- то есть стены - ЧЕСТНАЯ перспектива (tan), а sin-формула
                                -- в проекте используется только для 2D-спрайтов.
                                -- Подгонка под sin давала именно те два бага, что ты видел:
                                --   * ЛЕВИТАЦИЯ: U = dz + ShearZ, а ShearZ растёт линейно с
                                --     Dist (0.59*Dist при максимальном наклоне) -> на 1000
                                --     юнитах модель поднималась на ~40 единиц над полом;
                                --   * СКВОЗЬ СТЕНЫ: Dep = Dist и R = Perp физически уносят
                                --     модель в сторону на sqrt(Dist^2+Perp^2), то есть тем
                                --     дальше, чем шире угол -> «боковым зрением сквозь стены».
                                --     Проверка окклюзии при этом честно стреляла в НАСТОЯЩУЮ
                                --     позицию, поэтому и расходилась с тем, что нарисовано.
                                -- Раз стены - настоящая перспектива, камере нужен настоящий
                                -- питч, а модели - настоящие координаты. Тогда модель стоит
                                -- НА ПОЛУ, закрывается СВОЕЙ ЖЕ проверкой CastRay и попадает
                                -- в тот же пиксель, что и стена за ней.
                                -- PushOut/ShearZ оставлены ТОЛЬКО как диагностика в строке PROJ.
                                local PosX = It.X + JitX
                                local PosY = It.Y + JitY
                                local PosZ = BaseZ + Bob
                                Mdl:SetPos(Vector(PosX, PosY, PosZ))

                                -- Расчёт базиса камеры (Dep/Dz/PerpV/PR/CosP/SinP/Upv
                                -- и OldX/OldY/OldZ) УДАЛЁН: он был продублирован
                                -- дважды и выполнялся для КАЖДОЙ видимой модели КАЖДЫЙ
                                -- кадр, хотя нужен был только отладочной строке PROJ.
                                -- Отладочная команда gmm_maze_modeldebug удалена, поэтому
                                -- блок был чистым расходом: ~14 локалов и ~20 операций
                                -- с плавающей точкой на модель на кадр. Значения для PROJ
                                -- (PerpV, SoftX, EngX, SoftY, EngY) считаются внутри
                                -- собственного guard-а if DbgOn - см. ниже.
                                Mdl:SetAngles(Angle(PitchS, (It.Yaw or 0) + (MD.YawOffset or 0), RollS))
                                -- clientside-модель с SetNoDraw не получает авто-костей:
                                -- без SetupBones анимированные модели не рисуются
                                Mdl:SetupBones()

                                -- дистанционное затемнение (псевдо-туман) + playercolor
                                local Bright = 0.3 + (1 - Fwd / TraceDistance) * 0.55
                                local CR, CG, CB = Bright * 0.9, Bright * 0.9, Bright
                                if It.PC then
                                    CR = Bright * It.PC.x
                                    CG = Bright * It.PC.y
                                    CB = Bright * It.PC.z
                                end
                                if MD.BlackOut then
                                    -- тёмная сущность: чисто чёрный силуэт
                                    CR, CG, CB = 0.02, 0.02, 0.02
                                end
                                if GlitchK > 0.25 then
                                    -- цвет плывёт по каналам + редкая инверсия
                                    local Sh = GlitchK * 0.7 * Bright
                                    CR = CR + math.sin(Now * 9 + It.Y * 0.05) * Sh
                                    CG = CG + math.sin(Now * 7 + It.X * 0.04) * Sh
                                    CB = CB + math.sin(Now * 13 + SeedId) * Sh
                                    if Hash(SeedId * 3.7, math.floor(Now * 5)) > 0.96 then
                                        CR, CG, CB = 1.1 - CR, 1.1 - CG, 1.1 - CB
                                    end
                                end
                                render.SetColorModulation(math.Clamp(CR, 0, 2), math.Clamp(CG, 0, 2), math.Clamp(CB, 0, 2))
                                -- SetPlayerColor есть не во всех билдах у ClientsideModel -
                                -- вызываем, только если метод существует
                                if It.PC and Mdl.SetPlayerColor ~= nil then
                                    Mdl:SetPlayerColor(It.PC)
                                end
                                -- фантом полупрозрачный; реальный образ плавно проявляется.
                                -- 100% непрозрачный рисуем БЕЗ SetBlend (opaque-проход),
                                -- иначе translucency ломает буфер глубины
                                -- РЕАЛЬНЫЕ модели рисуем через ПОЛУПРОЗРАЧНЫЙ проход
                                -- (blend 0.999). В DrawOverlay непрозрачный проход движка
                                -- уже закрыт - opaque DrawModel молча не рисуется, поэтому
                                -- раньше были видны ТОЛЬКО фантомы (blend 0.5). Единый
                                -- translucent-проход чинит и реальные, и фантомные.
                                local Blend = ((It.Ghost or 0) > 0 and 0.5 or 0.999) * (It.Fade or 1)
                                -- защита от «невидимки»: Fade может доехать до 0.00
                                -- (плавное проявление из-за угла), и тогда
                                -- render.SetBlend(0) рисует модель полностью
                                -- прозрачной - пикселей нет, ошибок тоже нет.
                                -- Видимость уже проверена софтверно (Visible),
                                -- поэтому держим минимальный непрозрачный вклад.
                                if Blend < 0.03 then Blend = 0.03 end
                                Blend = math.Clamp(Blend, 0, 1)
                                render.SetBlend(Blend)

                                -- решающая диагностика DrawModel: что именно ушло в движок
                                if DbgOn and #Dbg < 40 then
                                    local P = Mdl:GetPos()
                                    local Mn, Mx = Mdl:OBBMins(), Mdl:OBBMaxs()
                                    local PerpV  = dx * ViewSin - dy * ViewCos
                                    local SoftX  = ScreenW * 0.5 + (PerpV / Dist) * FocalPixels
                                    local EngX   = ScreenW * 0.5 + (PerpV / math.max(Fwd, 0.001)) * FocalPixels
                                    local AngDeg = math.deg(math.atan2(PerpV, Fwd))
                                    Dbg[#Dbg + 1] = string.format(
                                            "DRAW #%d %s pos=%.0f,%.0f,%.0f scale=%.2f nodraw=%s dormant=%s obbz=%.0f..%.0f blend=%.3f ghost=%d",
                                            idx, MD.Path, P.x, P.y, P.z, Mdl:GetModelScale(),
                                            tostring(Mdl:GetNoDraw()), tostring(Mdl:IsDormant()),
                                            Mn.z, Mx.z, Blend, GhostLink)
                                    -- softX - куда модель ставит рейкаст (sin),
                                    -- engX - куда бы её поставил движок БЕЗ фиксации
                                    -- (tan). После фикса модель физически сдвинута на
                                    -- push вдоль оси взгляда, поэтому движок рисует её
                                    -- ровно в softX. Если engX вне 0..ScreenW - вот
                                    -- почему пикселей не было.
                                    -- вертикаль: softY - куда ставит рейкаст,
                                    -- engY_bez - куда поставил бы движок БЕЗ ShearZ.
                                    -- Если они расходятся - модель уезжает по высоте.
                                    local DzOrig = (BaseZ + Bob) - ViewZ
                                    local SoftY  = HorizonY - (DzOrig / Dist) * FocalPixels
                                    local EngY   = ScreenH * 0.5 - (DzOrig / math.max(Dist, 0.001)) * FocalPixels
                                    Dbg[#Dbg + 1] = string.format(
                                            "PROJ #%d ANGLE=%.1f DEG FWD=%.0f DIST=%.0f PUSH=%.0f SHEARZ=%.0f SOFTX=%.0f ENGX_BEZ=%.0f SOFTY=%.0f ENGY_BEZ=%.0f SCREEN=%dx%d",
                                            idx, AngDeg, Fwd, Dist, PushOut, ShearZ, SoftX, EngX, SoftY, EngY, ScreenW, ScreenH)
                                end

                                Mdl:DrawModel()
                                render.SetBlend(1)
                            end
                        end
                    end
                end
            end
        end

        -- ----------------------------------------------------------------------
        -- Портальные образы: объект виден не только напрямую, но и сквозь узлы
        -- (как лучи). Для точки возвращаем реальную позицию + по одному образу
        -- на каждую сторону каждого узла, рядом с которым она стоит.
        -- ----------------------------------------------------------------------
        local GhostBuf = {}
        local GetPortalImages = function(M, X, Y, Yaw)
            local N = 0
            local SpanX = M.W * CellSize
            local SpanY = M.H * CellSize
            local R2 = TraceDistance * TraceDistance
            -- каждый образ заворачиваем в ближайший образ тора относительно камеры,
            -- чтобы сущности были видны и через границу лабиринта
            local AddImg = function(AX, AY, AYaw, Ghost)
                local dx = AX - ViewX
                local dy = AY - ViewY
                dx = dx - SpanX * math.Round(dx / SpanX)
                dy = dy - SpanY * math.Round(dy / SpanY)
                if dx * dx + dy * dy > R2 then return end
                N = N + 1
                GhostBuf[N] = GhostBuf[N] or {}
                GhostBuf[N][1] = ViewX + dx
                GhostBuf[N][2] = ViewY + dy
                GhostBuf[N][3] = AYaw
                GhostBuf[N][4] = Ghost -- 0 = реальный, i = призрак узла i
            end
            -- реальный объект (ближайший тора-образ)
            AddImg(X, Y, Yaw, 0)
            -- портальные образы: объект в пределах дальности от дальней грани узла
            -- переносится обратным поворотом на ближнюю сторону -> виден сквозь портал
            for i = 1, #M.Links do
                local L = M.Links[i]
                if L then
                    for side = 1, 2 do
                        local ex, ey, ed, nx, ny, nd
                        if side == 1 then
                            ex, ey, ed = L.x2, L.y2, L.dir2
                            nx, ny, nd = L.x1, L.y1, L.dir1
                        else
                            ex, ey, ed = L.x1, L.y1, L.dir1
                            nx, ny, nd = L.x2, L.y2, L.dir2
                        end
                        if L.Rainbow then
                            -- дальняя грань радужного = его текущий адресат
                            local DL = M.Links[L.DestIdx or 0]
                            if DL then
                                if (L.DestSide or 0) == 0 then ex, ey, ed = DL.x1, DL.y1, DL.dir1
                                else ex, ey, ed = DL.x2, DL.y2, DL.dir2 end
                                if side == 1 then nx, ny, nd = L.x1, L.y1, L.dir1
                                else nx, ny, nd = L.x2, L.y2, L.dir2 end
                            end
                        end
                        local FxX = (ex + 0.5) * CellSize + DirVec[ed].x * CellSize * 0.5
                        local FxY = (ey + 0.5) * CellSize + DirVec[ed].y * CellSize * 0.5
                        -- тора-расстояние: объект за границей лабиринта тоже получает
                        -- призрака в портале (иначе он всплывает только после перехода)
                        local RX = X - FxX
                        local RY = Y - FxY
                        RX = RX - SpanX * math.Round(RX / SpanX)
                        RY = RY - SpanY * math.Round(RY / SpanY)
                        if RX * RX + RY * RY < R2 then
                            local Delta = Wrap180(DirAngle[DirOpp[ed]] - DirAngle[nd])
                            local FeX = (nx + 0.5) * CellSize + DirVec[nd].x * CellSize * 0.5
                            local FeY = (ny + 0.5) * CellSize + DirVec[nd].y * CellSize * 0.5
                            local Rad  = math.rad(-Delta)
                            local CosD = math.cos(Rad)
                            local SinD = math.sin(Rad)
                            AddImg(FeX + RX * CosD - RY * SinD, FeY + RX * SinD + RY * CosD, Yaw - Delta, i)
                        end
                    end
                end
            end
            return GhostBuf, N
        end

        -- ближайшее расстояние до объекта с учётом порталов и тора (для эффектов)
        GMM.Maze.NearestImageDist = function(M, X, Y)
            local Imgs, N = GetPortalImages(M, X, Y, 0)
            local Best = nil
            for k = 1, N do
                local dx = Imgs[k][1] - ViewX
                local dy = Imgs[k][2] - ViewY
                local D = dx * dx + dy * dy
                if not Best or D < Best then Best = D end
            end
            return Best
        end

        -- реальная тора-точка объекта БЕЗ портальных призраков: объект за порталом
        -- не рисуется (иначе «вижу, иду, телепортируюсь - объект исчезает»)
        local RealTorusImage = function(M, X, Y)
            local SpanX = M.W * CellSize
            local SpanY = M.H * CellSize
            local dx = X - ViewX
            local dy = Y - ViewY
            dx = dx - SpanX * math.Round(dx / SpanX)
            dy = dy - SpanY * math.Round(dy / SpanY)
            return ViewX + dx, ViewY + dy
        end

        local DrawModels3D = function(Now)
            local DbgOn = (GMM.Maze.ModelDebugLeft or 0) > 0
            if DbgOn then
                GMM.Maze.ModelDebugOut = {}
                GMM.Maze.MDRealTotal = 0
                GMM.Maze.MDGhostTotal = 0
                GMM.Maze.MDGhostLogged = 0
            end
            if not UseModels then
                if DbgOn then print("[GMM] [MODELS] USEMODELS=FALSE - MODELS DISABLED") GMM.Maze.ModelDebugLeft = 0 end
                return
            end
            local M = GMM.Maze.Current
            if not M then
                if DbgOn then print("[GMM] [MODELS] GMM.MAZE.CURRENT=NIL - MAZE NOT GENERATED") GMM.Maze.ModelDebugLeft = 0 end
                return
            end
            local Ply = LocalPlayer()
            if not IsValid(Ply) then
                if DbgOn then print("[GMM] [MODELS] LOCALPLAYER INVALID") GMM.Maze.ModelDebugLeft = 0 end
                return
            end

            Models3DList = {}
            for i = 1, #M.Objects do
                local O = M.Objects[i]
                if MODEL_DEFS[O.Type] then
                    local Imgs, N = GetPortalImages(M, O.X, O.Y, O.Yaw)
                    for k = 1, N do
                        local Im = Imgs[k]
                        Models3DList[#Models3DList + 1] = { MD = MODEL_DEFS[O.Type], X = Im[1], Y = Im[2], Yaw = Im[3], ID = i, Ghost = Im[4], Fade = (Im[4] > 0) and 1 or (ObjFade[i] or 1), PC = MODEL_DEFS[O.Type].PlayerColor }
                    end
                end
            end
            for _, E in pairs(RemoteEnts) do
                if MODEL_DEFS[E.Type] then
                    local Imgs, N = GetPortalImages(M, E.X, E.Y, E.Yaw)
                    for k = 1, N do
                        local Im = Imgs[k]
                        local PC = MODEL_DEFS[E.Type].PlayerColor
                        if E.Type == ENT_PISECHNIK and E.ID then PC = BrightColor(E.ID) end
                        Models3DList[#Models3DList + 1] = { MD = MODEL_DEFS[E.Type], X = Im[1], Y = Im[2], Yaw = Im[3], ID = E.ID, Moving = E.Moving, Ghost = Im[4], State = E.State, Fade = (Im[4] > 0) and 1 or (EntFade[E.ID] or 1), PC = PC }
                    end
                end
            end
            if #Models3DList == 0 then
                if DbgOn then
                    print("[GMM] [MODELS] LIST=0 - NO MODEL IN RANGE (GETPORTALIMAGES) OR MODEL_DEFS MISSING. #OBJECTS=" .. #M.Objects)
                    GMM.Maze.ModelDebugLeft = 0
                end
                return
            end

            -- ------------------------------------------------------------------
            -- 3D-КАМЕРА. ФИКС «МОДЕЛИ НЕ РЕНДЕРЯТСЯ ВООБЩЕ, ОШИБОК НЕТ»
            -- ------------------------------------------------------------------
            -- БЫЛО:
            --   cam.Start3D(pos, Angle(0, yaw, 0), fov, 0, HorizonY - ScreenH*0.5, ScreenW, ScreenH)
            -- Сигнатура GMod:
            --   cam.Start3D(origin, angles, fov, x, y, w, h, znear, zfar)
            -- то есть 4 аргумента после fov - это ПРЯМОУГОЛЬНИК ВЬЮПОРТА, а не
            -- znear/zfar (near/far вообще не передавались).
            --   y = HorizonY - ScreenH*0.5
            --     = -math.Clamp(ViewPitch * PixelsPerDegree, -0.4*ScreenH, 0.4*ScreenH)
            --       (+ глитч-дрейф до ~35 px при Collapse > 0)
            -- При взгляде ВНИЗ (ViewPitch > 0) y становится ОТРИЦАТЕЛЬНЫМ, при
            -- взгляде ВВЕРХ - больше нуля: вьюпорт уезжает за границу кадра на
            -- величину до 40% высоты. Source такой rect режет/отбрасывает, и
            -- 3D-проход не выдаёт НИ ОДНОГО пикселя, не сообщая об ошибке.
            -- Это ровно картина из лога: vis=true, mdl=true, fade=0.93,
            -- camerr=nil - DrawModel() честно вызывается, а на экране пусто.
            -- Работало только при идеально ровном взгляде (y == 0), поэтому
            -- «раньше работали, потом перестали полностью».
            --
            -- СТАЛО: вьюпорт ВСЕГДА полный экран (0, 0, ScreenW, ScreenH) +
            -- явные znear/zfar, а смещение горизонта перенесено в PITCH камеры
            -- ТОЙ ЖЕ формулой, которой рейкаст считает HorizonY:
            --   PitchDeg = -(HorizonY - ScreenH*0.5) / PixelsPerDegree
            -- Проекция остаётся идентичной (горизонт в том же пикселе, включая
            -- глитч-дрейф), но frustum всегда валиден и never выходит за экран.
            -- ------------------------------------------------------------------
            local PixPerDeg = PixelsPerDegree
            if PixPerDeg == nil or PixPerDeg <= 0 then PixPerDeg = ScreenH / 90 end

            -- ПИТЧ КАМЕРЫ ОБЯЗАН БЫТЬ НУЛЕВЫМ. Версия с реальным питчем
            -- (CamPitch = -(HorizonY - ScreenH*0.5)/PixelsPerDegree) геометрически
            -- НЕ СОВПАДАЕТ с рейкастом: рейкаст рисует вертикаль как
            --   y = HorizonY - (dz / Dist) * FocalPixels,
            -- то есть это «shear»-проекция с питчем 0 и СДВИНУТЫМ горизонтом,
            -- а повёрнутая камера даёт настоящую перспективу
            --   y = H/2 - F * (dz*cos(p) - fwd*sin(p)) / (fwd*cos(p) + dz*sin(p)).
            -- При pitch=29° расхождение такое, что модель улетает по высоте за
            -- кадр: видно только то, что стоит ровно по центру ( angle ~ 0 ).
            -- ПРОМЕЖУТОЧНАЯ ВЕРСИЯ (питч 0 + сдвиг модели по Z) давала ТОЧНУЮ
            -- позицию на экране, но модель всегда получалась видна СБОКУ: камера
            -- горизонтальна, поэтому верх ящика/стола не виден никогда, даже
            -- когда игрок смотрит straight down. Это и была жалоба «смотрю на
            -- ящик будто сбоку».
            --
            -- ПРАВИЛЬНОЕ РЕШЕНИЕ: камере возвращаем РЕАЛЬНЫЙ питч (модель
            -- рассматривается под настоящим углом - сверху видно верх), а
            -- положение модели решаем ОБРАТНОЙ задачей в базисе камеры так,
            -- чтобы её экранные координаты ТОЧНО совпали с рейкастом:
            --   глубина вдоль оси камеры  Dep = Dist        (размер как у спрайта)
            --   смещение вправо           R   = Perp        (тот же столбец)
            --   смещение вверх            U   = dz + ShearZ (тот же горизонт)
            -- откуда мировая позиция = Eye + f*Dep + r*R + u*U.
            -- При pitch = 0 эта формула вырождается ровно в прошлый фикс
            -- (PushOut по горизонтали + ShearZ по вертикали), так что horizontаль
            -- и вертикаль продолжают совпадать с рейкастом, а вид модели
            -- становится честным трёхмерным.
            -- ==========================================================
            -- ПИТЧ КАМЕРЫ СОГЛАСОВАН С ГОРИЗОНТОМ РЕЙКАСТА (фикс «модель
            -- уезжает вверх, когда взгляд опущен до упора»).
            -- Рейкаст кладёт горизонт так:
            --   HorizonY = ScreenH*0.5
            --              - math.Clamp(ViewPitch * PixelsPerDegree,
            --                           -ScreenH*0.4, ScreenH*0.4)
            -- СДВИГ ГОРИЗОНТА ЗАЖАТ: на 1080p это +-432 px (~29°). Камера
            -- раньше брала ViewPitch напрямую и продолжала наклоняться ПОСЛЕ
            -- того, как горизонт упёрся в лимит. Её собственный горизонт
            -- (ScreenH*0.5 - tan(pitch)*FocalPixels) уезжал выше рейкастного,
            -- и модели «всплывали» вверх относительно стен - тем сильнее,
            -- чем ниже опущена камера.
            -- Теперь питч ВЫВОДИТСЯ из фактического HorizonY через арктангенс:
            --   tan(pitch) = (ScreenH*0.5 - HorizonY) / FocalPixels
            -- значит горизонт камеры попадает РОВНО в HorizonY при любом
            -- сдвиге: и до упора, и на самом упоре, и при глитч-дрейфе
            -- (HorizonY уже содержит синусоиду Collapse).
            -- ==========================================================
            local ShiftPx  = ScreenH * 0.5 - HorizonY
            local CamPitch = 0
            if FocalPixels > 0 then
                CamPitch = math.deg(math.atan(ShiftPx / FocalPixels))
            end
            CamPitch = math.Clamp(CamPitch, -89, 89)

            local CamZNear = 1
            local CamZFar  = math.max(8192, TraceDistance * 8)
            local CamVPY   = 0
            local CamFOV   = Ply:GetFOV()

            -- cam.Start3D ТОЖЕ под pcall и строго в паре с cam.End3D: висящий
            -- 3D-контекст (Start3D без End3D) оставляет движок в 3D, и вся
            -- последующая 2D-отрисовка - миникарта, радар, HUD - молча уходит
            -- в никуда. Это ещё один путь к «миникарта пропала без ошибок».
            local Ok, Err = pcall(cam.Start3D, Vector(ViewX, ViewY, ViewZ),
                    Angle(CamPitch, math.deg(ViewYawRad), 0),
                    CamFOV, 0, CamVPY, ScreenW, ScreenH, CamZNear, CamZFar)

            if Ok then
                -- 2D-стены/пол уже заполнили z-буфер, а модели живут на z = -16000:
                -- без IgnoreZ они не проходят depth-тест. Окклюзия стенами у нас
                -- софтверная (Visible), поэтому сквозь стены модели не просвечивают.
                pcall(cam.IgnoreZ, true)

                -- Весь 3D-блок exception-safe: ЛЮБАЯ ошибка внутри гасится, а cam.End3D /
                -- cam.IgnoreZ(false) / сброс состояния выполняются ВСЕГДА (миникарта в безопасности).
                local ListOk, ListErr = pcall(function()
                    pcall(render.ClearDepth)
                    -- ТУМАН КАРТЫ. Вторая причина «пикселей нет»: на z = -16000 модель
                    -- целиком попадает в fog карты (fog_start/fog_end у карт обычно
                    -- сотни-тысячи юнитов), и движок рисует её цветом тумана/чернотой.
                    -- 2D-спрайты и стены туман НЕ затрагивает - отсюда асимметрия
                    -- «стены видны, модели нет». Глушим fog на время 3D-прохода.
                    if MATERIAL_FOG_NONE ~= nil then
                        pcall(render.FogMode, MATERIAL_FOG_NONE)
                        pcall(render.FogStart, 0)
                        pcall(render.FogEnd, 0)
                        pcall(render.FogMaxDensity, 0)
                    end
                    pcall(render.SuppressEngineLighting, true)
                    pcall(render.ResetModelLighting, 0.62, 0.62, 0.68)
                    render.SetBlend(1)
                    RenderModelList(Now)
                end)

                -- очистка состояния ВЫПОЛНЯЕТСЯ ВСЕГДА (даже при ошибке выше):
                -- порядок обратный открытию, End3D - последней строкой
                pcall(render.SetColorModulation, 1, 1, 1)
                pcall(render.SetBlend, 1)
                pcall(render.SuppressEngineLighting, false)
                if MATERIAL_FOG_NONE ~= nil then pcall(render.FogMode, MATERIAL_FOG_NONE) end
                pcall(cam.IgnoreZ, false)
                pcall(cam.End3D)

                -- ошибка списка моделей пробрасывается наружу под тем же именем Err,
                -- чтобы существующая диагностика (camerr=...) её показала
                if not ListOk then
                    Ok  = false
                    Err = ListErr
                end
            end -- if Ok then (камера открылась)

            -- публикуем параметры камеры для отладки (gmm_maze_modeldebug)
            GMM.Maze.MDCam = {
                Pitch = CamPitch, Yaw = math.deg(ViewYawRad), Fov = CamFOV,
                VPX = 0, VPY = CamVPY, VPW = ScreenW, VPH = ScreenH,
                ZNear = CamZNear, ZFar = CamZFar, HorizonY = HorizonY, PPD = PixPerDeg,
            }

            if not Ok and Models3DError ~= Err then
                Models3DError = Err
                print("[GMM] [ERROR] FAILED DrawModels3D: " .. tostring(Err) .. "!")
            end

            if DbgOn then
                local Lines = {}
                Lines[#Lines + 1] = "[GMM] [MODELS] USEMODELS=" .. tostring(UseModels) .. " LIST=" .. #Models3DList
                        .. " REAL=" .. tostring(GMM.Maze.MDRealTotal or 0) .. " GHOST=" .. tostring(GMM.Maze.MDGhostTotal or 0)
                        .. " FOV=" .. tostring(Ply:GetFOV()) .. " CAMERR=" .. tostring(Err)
                Lines[#Lines + 1] = string.format("[GMM] [MODELS] CAM EYE=%.0f,%.0f,%.0f PITCH=%.2f YAW=%.1f FOV=%.0f VP=%d,%d,%d,%d ZNEAR=%d ZFAR=%d",
                        ViewX, ViewY, ViewZ, CamPitch, math.deg(ViewYawRad), CamFOV, 0, CamVPY, ScreenW, ScreenH, CamZNear, CamZFar)
                Lines[#Lines + 1] = string.format("[GMM] [MODELS] PROJ HORIZONY=%.1f SCREENH=%d PIXELSPERDEGREE=%.2f FOCAL=%.1f (LEGACY VIEWPORT Y WOULD BE %.1f)",
                        HorizonY, ScreenH, PixPerDeg, FocalPixels, HorizonY - ScreenH * 0.5)
                Lines[#Lines + 1] = "[GMM] [MODELS] FORCE=" .. tostring(GMM.Maze.ModelDebugForce == true)
                        .. " (IN DEBUG FRAME REAL MODELS ARE FORCED, BYPASSING OCCLUSION)"
                local Out = GMM.Maze.ModelDebugOut or {}
                for i = 1, #Out do
                    Lines[#Lines + 1] = "[GMM] [MODELS] " .. Out[i]
                end
                if #Out == 0 then
                    Lines[#Lines + 1] = "[GMM] [MODELS] LOOP CONTAINS NO ENTRIES: ALL FWD<=2 OR >=TRACEDISTANCE OR DIST<=1"
                end

                -- АНТИ-СПАМ: 10 запрошенных кадров больше не заливают консоль
                -- десятью одинаковыми простынями. Если снимок кадра не отличается
                -- от предыдущего - печатается одна короткая строка, а полный дамп
                -- выводится только при реальном изменении.
                local Dump = table.concat(Lines, "\n")
                if Dump == GMM.Maze.MDLastDump then
                    GMM.Maze.MDSameFrames = (GMM.Maze.MDSameFrames or 0) + 1
                    print("[GMM] [MODELS] FRAME UNCHANGED (REPEAT #" .. tostring(GMM.Maze.MDSameFrames) .. ")")
                else
                    if (GMM.Maze.MDSameFrames or 0) > 0 then
                        print("[GMM] [MODELS] CONSECUTIVE IDENTICAL FRAMES: " .. tostring(GMM.Maze.MDSameFrames))
                    end
                    GMM.Maze.MDSameFrames = 0
                    GMM.Maze.MDLastDump = Dump
                    print(Dump)
                end

                -- счётчик КАДРОВ (gmm_maze_modeldebug N), а не сброс в ноль:
                -- иначе многокадровый снимок всегда ограничивался одним кадром
                GMM.Maze.ModelDebugLeft = math.max(0, (GMM.Maze.ModelDebugLeft or 1) - 1)
                GMM.Maze.ModelDebugOut = {}
                if (GMM.Maze.ModelDebugLeft or 0) == 0 then
                    GMM.Maze.MDLastDump = nil
                    GMM.Maze.MDSameFrames = 0
                end
            end
        end

        -- ----------------------------------------------------------------------

        -- ----------------------------------------------------------------------
        -- Сущности: 2D-спрайты для того, что без 3D-модели
        -- ----------------------------------------------------------------------
        local DrawEntities = function(Now, Intensity)
            local M = GMM.Maze.Current
            if not M then return end


            -- статичные объекты: реальный образ + портальные призраки (гнутая окклюзия)
            for i = 1, #M.Objects do
                local O  = M.Objects[i]
                local RD = ENT_RENDER[O.Type]
                if RD and not HasModel(O.Type) then
                    local Imgs, N = GetPortalImages(M, O.X, O.Y, O.Yaw)
                    for k = 1, N do
                        local Im = Imgs[k]
                        DrawSprite(RD[1], Im[1], Im[2], RD[2], RD[3], RD[4], Now, i, 0, nil, RD[5], Im[4], (Im[4] > 0) and 1 or (ObjFade[i] or 1))
                    end
                end
            end

            -- Ворота: реальный образ + призраки
            local G = M.Gate
            local GImgs, GN = GetPortalImages(M, G.X, G.Y, 0)
            for k = 1, GN do
                local Im = GImgs[k]
                DrawSprite(SPR_GATE, Im[1], Im[2], 150, 120, ANIM_GATE, Now, 7, GateActive and 1 or 0, nil, nil, Im[4])
            end

            -- детали: ТОЛЬКО реальная тора-точка (где собираются), без портальных
            -- призраков - иначе игрок идёт к призраку и артефакт не подбирается
            local SpanX = M.W * CellSize
            local SpanY = M.H * CellSize
            for i = 1, #M.Parts do
                if not PartsTaken[i] then
                    local P = M.Parts[i]
                    local Bob = math.sin(Now * 2 + i * 1.3) * 4
                    local dx = P.X - ViewX
                    local dy = P.Y - ViewY
                    dx = dx - SpanX * math.Round(dx / SpanX)
                    dy = dy - SpanY * math.Round(dy / SpanY)
                    DrawSprite(PART_SPRITES[i], ViewX + dx, ViewY + dy, 30, 30, ANIM_PART, Now, i, 0, 14 + Bob)
                end
            end

            -- монстры от сервера: реальный образ + портальные призраки
            for ID, E in pairs(RemoteEnts) do
                local RD = ENT_RENDER[E.Type]
                if RD and not HasModel(E.Type) then
                    if E.Type == ENT_SPIKES or E.Type == ENT_TABLET or E.Type == ENT_RESET or E.Type == ENT_PHASE or E.Type == ENT_GLITCHPILL then
                        -- шипы/таблетки/сброс/фаза: ТОЛЬКО реальная точка (без фантомов)
                        local AX, AY = RealTorusImage(M, E.X, E.Y)
                        DrawSprite(RD[1], AX, AY, RD[2], RD[3], RD[4], Now, ID, E.State, RD[6], RD[5], nil, EntFade[ID] or 1)
                    else
                        local Imgs, N = GetPortalImages(M, E.X, E.Y, E.Yaw)
                        for k = 1, N do
                            local Im = Imgs[k]
                            DrawSprite(RD[1], Im[1], Im[2], RD[2], RD[3], RD[4], Now, ID, E.State, RD[6], RD[5], Im[4], (Im[4] > 0) and 1 or (EntFade[ID] or 1))
                        end
                    end
                end
            end
        end

        -- ----------------------------------------------------------------------
        -- УДАЛЁННЫЕ ИГРОКИ: ТОЛЬКО БИЛЛБОРД-СПРАЙТ.
        -- Никаких нарисованных прямоугольников/глаз: рисуется материал
        -- GMM.Maze.PlayerSprite (materials/.../darkmaze/player.png|vmt),
        -- умноженный на уникальный цвет игрока (GMM.Maze.PlayerTint).
        -- Если файла ещё нет, DrawSprite показывает МАДЖЕНТА-заглушку -
        -- это и есть место, куда кладётся нарисованная текстура.
        -- ----------------------------------------------------------------------
        local DrawShadows = function(Now, Intensity)
            local Me  = LocalPlayer()
            local M   = GMM.Maze.Current
            if not M then return end
            local SpanX  = M.W * CellSize
            local SpanY  = M.H * CellSize
            local Sprite = GMM.Maze.PlayerSprite
            local AllSync = GMM.Maze.__PlayerSync or {}
            local Dt = FrameTime()
            for _, Ply in ipairs(player.GetAll()) do
                if IsValid(Ply) and Ply ~= Me then
                    local Sync = AllSync[Ply:EntIndex()]
                    local Alive = Ply:Alive()
                    if Sync ~= nil and Sync.Alive ~= nil then Alive = Sync.Alive end
                    if Alive then
                        local TX, TY, TZ
                        if Sync ~= nil then
                            local EP = Ply:GetPos()
                            TX = Sync.X or EP.x
                            TY = Sync.Y or EP.y
                            TZ = MazeZ + EyeHeight
                        else
                            local Pos = Ply:GetPos()
                            TX, TY, TZ = Pos.x, Pos.y, Pos.z
                        end
                        local Sm  = PlayerSmooth[Ply]
                        if not Sm then
                            Sm = { TX, TY, TZ, 0 }
                            PlayerSmooth[Ply] = Sm
                        end
                        local K   = math.min(1, Dt * 14)
                        local SDX = TX - Sm[1]
                        local SDY = TY - Sm[2]
                        SDX = SDX - SpanX * math.Round(SDX / SpanX)
                        SDY = SDY - SpanY * math.Round(SDY / SpanY)
                        if SDX * SDX + SDY * SDY > (CellSize * 2) * (CellSize * 2) then
                            Sm[1], Sm[2] = TX, TY
                        else
                            Sm[1] = ((Sm[1] + SDX * K) % SpanX + SpanX) % SpanX
                            Sm[2] = ((Sm[2] + SDY * K) % SpanY + SpanY) % SpanY
                        end
                        Sm[3] = Sm[3] + (TZ - Sm[3]) * K
                        local CrouchTarget = (Sync ~= nil and Sync.Crouch) and 1 or 0
                        local CrouchAmt = Sm[4] or 0
                        CrouchAmt = CrouchAmt + (CrouchTarget - CrouchAmt) * math.min(1, Dt * 8)
                        Sm[4] = CrouchAmt

                        local JumpOff = 0
                        if Sync ~= nil and (Sync.AirLeft or 0) > 0 then
                            local AirRemain = Sync.AirLeft - (Now - (Sync.At or Now))
                            if AirRemain > 0.55 then AirRemain = 0.55 end
                            if AirRemain > 0 then
                                JumpOff = math.sin((1 - AirRemain / 0.55) * math.pi) * 14
                            end
                        end

                        local RX = Sm[1] - ViewX
                        local RY = Sm[2] - ViewY
                        RX = RX - SpanX * math.Round(RX / SpanX)
                        RY = RY - SpanY * math.Round(RY / SpanY)
                        local Forward = RX * ViewCos + RY * ViewSin
                        if Forward > 24 and Forward < TraceDistance then
                            local Fade = math.Clamp(1 - Forward / TraceDistance, 0, 1)
                            local Tint = GMM.Maze.PlayerTint(Ply)
                            -- высота спрайта = высота игрока в лабиринте (EyeHeight),
                            -- а не 72: силуэт совпадает с телом по росту
                            local SprH = GMM.Maze.PlayerSpriteHeight or EyeHeight
                            local SprW = GMM.Maze.PlayerSpriteWidth or (EyeHeight * 0.5)
                            local SprHCur = SprH - CrouchAmt * 18
                            if SprHCur < 20 then SprHCur = 20 end
                            DrawSprite(Sprite, ViewX + RX, ViewY + RY, SprHCur, SprW, ANIM_STATIC, Now,
                                    Ply:EntIndex(), 0, JumpOff, nil, nil, Fade, Tint)
                            local SX    = ScreenW * 0.5 + ((RX * ViewSin - RY * ViewCos) / Forward) * FocalPixels
                            local HeadY = HorizonY + ((ViewZ - (MazeZ + SprHCur + 4 + JumpOff)) / Forward) * FocalPixels
                            local ci    = math.floor(SX / (ScreenW / RayCount)) + 1
                            if ci >= 1 and ci <= RayCount and Forward < SolidDepth[ci] - 6 then
                                draw.SimpleText(Ply:Nick(), "GMM_Maze_SeedSub", SX, HeadY,
                                        Color(Tint.r, Tint.g, Tint.b, 240 * Fade),
                                        TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
                                GMM.Maze.ResetSurfaceState()
                            end
                        end
                    end
                end
            end
        end

        local DrawHallucinations = function(Now, Intensity)
            local PaletteCount = math.max(1, math.floor(Lerp(Intensity, 1, #Palette)))
            local AlphaMax     = Lerp(Intensity, 50, 210)
            for i = 1, #Hallucinations do
                local H    = Hallucinations[i]
                local Type = H[1]
                local T = (Now - H[5]) / H[6]
                if T >= 0 and T <= 1 then
                    local Color__ = Palette[1 + math.floor(Hash(H[7], 99) * PaletteCount)]
                    PaintColor[1] = Color__[1]
                    PaintColor[2] = Color__[2]
                    PaintColor[3] = Color__[3]
                    PaintColor[4] = math.sin(T * math.pi) * AlphaMax
                    Painters[Type](H[2], H[3], H[4], T, H[7], H[8], H[9], Now)
                end
            end
        end

        -- выхлопные газы губки: клубы красно-серого дыма, поднимаются и тают
        local DrawSmoke = function(Now)
            local ColW = ScreenW / RayCount
            for i = #SpongeSmoke, 1, -1 do
                local S = SpongeSmoke[i]
                local Age = Now - S[4]
                if Age > 1.4 then
                    table.remove(SpongeSmoke, i)
                else
                    local RX = S[1] - ViewX
                    local RY = S[2] - ViewY
                    local Forward = RX * ViewCos + RY * ViewSin
                    if Forward > 20 and Forward < TraceDistance then
                        local Right = RX * ViewSin - RY * ViewCos
                        local SX = ScreenW * 0.5 + (Right / Forward) * FocalPixels
                        local SY = HorizonY + ((ViewZ - (S[3] + Age * 34)) / Forward) * FocalPixels
                        local Rad = (10 + Age * 46) / Forward * FocalPixels
                        local Fade = 1 - Age / 1.4
                        local ci = math.floor(SX / ColW)
                        if ci >= 1 and ci <= RayCount and Forward < SolidDepth[ci] + 40 then
                            surface.SetDrawColor(190, 45, 30, 80 * Fade)
                            DrawCircleLines(SX, SY, Rad)
                            surface.SetDrawColor(110, 30, 25, 55 * Fade)
                            DrawCircleLines(SX, SY, Rad * 0.6)
                        end
                    end
                end
            end
        end

        local DrawGlobal = function(Now, Intensity)
            -- БЕЗ белых вспышек и белых полос: только мягкие цветные свечения,
            -- плавно нарастающие с интенсивностью (безопасно для глаз)

            -- аура: лёгкая цветная кромка
            if AuraK > 0 then
                surface.SetDrawColor(AuraR, AuraG, AuraB, AuraK * 38)
                surface.DrawOutlinedRect(0, 0, ScreenW, ScreenH, 12)
            end

            -- медленное красное «дыхание» (плавно, не мигает)
            local Beat = math.pow(math.abs(math.sin(Now * Lerp(Intensity, 0.5, 1.1) * math.pi)), 4)
            surface.SetDrawColor(120, 0, 12, 34 * Beat * (0.25 + Intensity))
            surface.DrawRect(0, 0, ScreenW, ScreenH)

            -- пульс портала: мягкая цветная кромка, без белых полос
            local PulseLeft = GMM.Maze.LoopPulseUntil - Now
            if PulseLeft > 0 then
                local PulseT = PulseLeft / 0.7
                surface.SetDrawColor(150, 200, 255, 30 * PulseT)
                surface.DrawOutlinedRect(0, 0, ScreenW, ScreenH, 10)
            end

            -- касание: мягкая красная кромка, без белой заливки
            local TouchLeft = GMM.Maze.TouchFlashUntil - Now
            if TouchLeft > 0 then
                local T = TouchLeft / 0.9
                surface.SetDrawColor(255, 60, 60, 70 * T)
                surface.DrawOutlinedRect(0, 0, ScreenW, ScreenH, 16)
            end

            -- GOLU: тёплая красная дымка
            -- VOID-G: фиолетово-чёрная пульсация поверх экрана, пока он рядом.
            -- У GOLU вспышка красная (200,30,40) и короткая; здесь наоборот -
            -- холодный цвет и она держится, пока сущность в радиусе действия.
            local VoidGLeft = (GMM.Maze.VoidGFlashUntil or 0) - Now
            if VoidGLeft > 0 then
                local VT = VoidGLeft / 0.45
                surface.SetDrawColor(70 + math.floor(40 * math.sin(Now * 9)), 20, 120, 70 * VT)
                surface.DrawRect(0, 0, ScreenW, ScreenH)
            end

            local GoluLeft = GMM.Maze.GoluFlashUntil - Now
            if GoluLeft > 0 then
                local T = GoluLeft / 1.2
                surface.SetDrawColor(200, 30, 40, 34 * T)
                surface.DrawRect(0, 0, ScreenW, ScreenH)
            end

            -- распад: лёгкая цветная виньетка по краям, без белых разрывов
            if Collapse > 0 then
                surface.SetDrawColor(90, 20, 40, 26 * Collapse)
                surface.DrawOutlinedRect(0, 0, ScreenW, ScreenH, 20)
            end
        end

        local DrawPostFX = function(Now, Intensity)
            surface.SetDrawColor(0, 0, 0, 24)
            for Y = 0, ScreenH, 4 do
                surface.DrawLine(0, Y, ScreenW, Y)
            end
            for v = 1, 10 do
                local Off = v * 7
                surface.SetDrawColor(0, 0, 0, (11 - v) * 9)
                surface.DrawOutlinedRect(Off, Off, ScreenW - Off * 2, ScreenH - Off * 2, 7)
            end
        end

        -- ----------------------------------------------------------------------
        -- Миникарта: только изученные территории (снизу справа)
        -- ----------------------------------------------------------------------
        local MapPoly = { { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 } }


        -- ----------------------------------------------------------------------
        -- Миникарта "heading-up": вращается КАРТА (стрелка игрока всегда вверх),
        -- круглая, с учётом ближайшего образа тора.
        -- ----------------------------------------------------------------------
        local MapQuad = { { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 } }

        -- PortalColors объявлен выше (в состоянии): нужен и миникарте, и рамке

        -- ======================================================================
        -- ЕДИНЫЙ РЕНДЕР КАРТЫ: миникарта и полная карта (M) рисуют лабиринт
        -- ОДНОЙ функцией, поэтому выглядят одинаково - та же шахматка пола,
        -- та же толщина линий, те же цвета мерцающих ворот и границы тора.
        -- Различаются только преобразованием координат и обрезкой:
        --   миникарта  - heading-up (карта вращается, стрелка игрока вверх),
        --                обрезка по радиусу круга, только изученные клетки;
        --   полная карта - north-up, на весь экран, по умолчанию все стены.
        -- Всё различие передаётся через Opts, логика не дублируется.
        -- ======================================================================
        -- буферы вершин и опций - ПОЛЯ GMM.Maze, а не local: клиентский IIFE
        -- близок к лимиту LuaJIT в 200 локалов, а эти таблицы нужны обоим
        -- проходам и не должны плодить новые слоты.
        GMM.Maze.__MQ = {
            { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 },
            { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 },
        }
        GMM.Maze.__MapOpts = {}

        -- общие буферы вершин: треугольник и квад. Поля, а не local -
        -- клиентский IIFE близок к лимиту LuaJIT в 200 локалов.
        GMM.Maze.__MP = {
            { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 },
            { x = 0, y = 0, u = 0, v = 0 },
        }

        -- линия-квад заданной полутолщины: общая для миникарты и полной карты
        GMM.Maze.MapLineW = function(x1, y1, x2, y2, LW)
            local Q = GMM.Maze.__MQ
            local dx, dy = x2 - x1, y2 - y1
            local Len = math.sqrt(dx * dx + dy * dy)
            if Len < 0.001 then return end
            local W = LW or 1
            local nx, ny = -dy / Len * W, dx / Len * W
            Q[1].x = x1 + nx Q[1].y = y1 + ny
            Q[2].x = x2 + nx Q[2].y = y2 + ny
            Q[3].x = x2 - nx Q[3].y = y2 - ny
            Q[4].x = x1 - nx Q[4].y = y1 - ny
            surface.DrawPoly(Q)
        end

        -- окружность из отрезков (40 шагов): общая для обоих карт
        GMM.Maze.MapCircleW = function(cx, cy, r, LW)
            local Steps = 40
            local px, py = cx + r, cy
            for i = 1, Steps do
                local A = i * (math.pi * 2 / Steps)
                local nx2, ny2 = cx + math.cos(A) * r, cy + math.sin(A) * r
                GMM.Maze.MapLineW(px, py, nx2, ny2, LW)
                px, py = nx2, ny2
            end
        end

        -- ======================================================================
        -- СИМВОЛЫ СУЩНОСТЕЙ НА КАРТЕ: ОДНА функция на миникарту и полную карту,
        -- поэтому значки выглядят одинаково (раньше на полной карте были просто
        -- квадраты). Тело перенесено ДОСЛОВНО из DrawMinimap: общие алиасы
        -- MapPoly/MapQuad/MapLine/MapCircle/S создаются здесь, так что ни одна
        -- ветка не правилась и поведение каждого типа сохранено 1:1.
        --   LW      - полутолщина линий (миникарта 1, полная карта по масштабу)
        --   SymSize - размер символа в пикселях (миникарта 5, карта по масштабу)
        -- ======================================================================
        GMM.Maze.DrawEntSymbol = function(T, X, Y, LW, SymSize)
            local MapPoly = GMM.Maze.__MP
            local MapQuad = GMM.Maze.__MQ
            local S = SymSize or 5
            local W2 = LW or 1
            local function MapLine(x1, y1, x2, y2) GMM.Maze.MapLineW(x1, y1, x2, y2, W2) end
            local function MapCircle(cx, cy, r) GMM.Maze.MapCircleW(cx, cy, r, W2) end
            if T == 1 then
                surface.SetDrawColor(225, 220, 210, 235)
                MapCircle(X, Y, S)
            elseif T == 2 then
                surface.SetDrawColor(120, 205, 90, 240)
                MapPoly[1].x = X; MapPoly[1].y = Y - S
                MapPoly[2].x = X - S; MapPoly[2].y = Y + S
                MapPoly[3].x = X + S; MapPoly[3].y = Y + S
                surface.DrawPoly(MapPoly)
            elseif T == 3 then
                surface.SetDrawColor(90, 165, 255, 240)
                MapQuad[1].x = X; MapQuad[1].y = Y - S
                MapQuad[2].x = X + S; MapQuad[2].y = Y
                MapQuad[3].x = X; MapQuad[3].y = Y + S
                MapQuad[4].x = X - S; MapQuad[4].y = Y
                surface.DrawPoly(MapQuad)
            elseif T == 4 then
                surface.SetDrawColor(255, 60, 50, 245)
                surface.DrawRect(X - S, Y - S, S * 2, S * 2)
            elseif T == 5 then
                surface.SetDrawColor(20, 20, 25, 245)
                MapLine(X - S, Y - S, X + S, Y + S)
                MapLine(X - S, Y + S, X + S, Y - S)
            elseif T == 6 then
                surface.SetDrawColor(255, 45, 55, 245)
                local px, py = X + S, Y
                for k = 1, 6 do
                    local A = k * math.pi / 3
                    local nx, ny = X + math.cos(A) * S, Y + math.sin(A) * S
                    MapLine(px, py, nx, ny)
                    px, py = nx, ny
                end
            elseif T == 11 then
                -- ШИПЫ (ENT_SPIKES). БЫЛО: плоский серый треугольник
                -- (160,165,175,235) поверх тёмно-серого фона круга миникарты
                -- (14,15,22,235) - визуально неотличим от артефакта или от
                -- битой текстуры, поэтому и читался как «серый треугольник».
                -- СТАЛО: тёмная подложка + три явных шипа предупреждающего
                -- стального цвета, символ однозначно читается как шипы.
                surface.SetDrawColor(10, 12, 16, 235)
                MapPoly[1].x = X; MapPoly[1].y = Y - S - 1
                MapPoly[2].x = X - S - 1; MapPoly[2].y = Y + S + 1
                MapPoly[3].x = X + S + 1; MapPoly[3].y = Y + S + 1
                surface.DrawPoly(MapPoly)
                surface.SetDrawColor(205, 228, 255, 245)
                for k = -1, 1 do
                    local KX = X + k * (S * 0.72)
                    MapPoly[1].x = KX; MapPoly[1].y = Y - S
                    MapPoly[2].x = KX - 2; MapPoly[2].y = Y + S
                    MapPoly[3].x = KX + 2; MapPoly[3].y = Y + S
                    surface.DrawPoly(MapPoly)
                end
            elseif T == 12 then
                surface.SetDrawColor(235, 235, 240, 235)
                surface.DrawRect(X - S, Y - S, S * 2, S * 2)
            elseif T == 13 then
                surface.SetDrawColor(205, 170, 120, 240)
                MapPoly[1].x = X; MapPoly[1].y = Y - S
                MapPoly[2].x = X - S; MapPoly[2].y = Y + S
                MapPoly[3].x = X + S; MapPoly[3].y = Y + S
                surface.DrawPoly(MapPoly)
            elseif T == 14 then
                surface.SetDrawColor(255, 70, 70, 245)
                MapPoly[1].x = X - S; MapPoly[1].y = Y - S
                MapPoly[2].x = X + S; MapPoly[2].y = Y - S
                MapPoly[3].x = X; MapPoly[3].y = Y + S
                surface.DrawPoly(MapPoly)
            elseif T == 15 then
                -- таблетка: бело-красная капсула
                surface.SetDrawColor(235, 235, 240, 240)
                MapCircle(X, Y, S)
                surface.SetDrawColor(220, 60, 70, 240)
                surface.DrawRect(X, Y - 2, S, 4)
            elseif T == 16 then
                -- существо сброса: зелёное кольцо с точкой
                surface.SetDrawColor(120, 255, 170, 245)
                MapCircle(X, Y, S)
                surface.DrawRect(X - 1, Y - 1, 3, 3)
            elseif T == 17 then
                -- фаза: бирюзовый треугольник
                surface.SetDrawColor(140, 255, 220, 245)
                MapPoly[1].x = X; MapPoly[1].y = Y - S
                MapPoly[2].x = X - S; MapPoly[2].y = Y + S
                MapPoly[3].x = X + S; MapPoly[3].y = Y + S
                surface.DrawPoly(MapPoly)
            elseif T == 18 then
                -- глючная таблетка: пурпурный ромб
                surface.SetDrawColor(255, 80, 220, 245)
                MapQuad[1].x = X; MapQuad[1].y = Y - S
                MapQuad[2].x = X + S; MapQuad[2].y = Y
                MapQuad[3].x = X; MapQuad[3].y = Y + S
                MapQuad[4].x = X - S; MapQuad[4].y = Y
                surface.DrawPoly(MapQuad)
            elseif T == 7 then
                -- ТВ (ENT_TV): корпус + светящийся экран (раньше падал в
                -- общий серый фолбэк и выглядел как артефакт)
                surface.SetDrawColor(120, 125, 135, 235)
                surface.DrawRect(X - S, Y - S * 0.7, S * 2, S * 1.4)
                surface.SetDrawColor(120, 190, 255, 235)
                surface.DrawRect(X - S + 2, Y - S * 0.7 + 2, S * 2 - 4, S * 1.4 - 4)
            elseif T == 8 then
                -- стул (ENT_CHAIR): коричневый ромб
                surface.SetDrawColor(176, 132, 88, 240)
                MapQuad[1].x = X; MapQuad[1].y = Y - S
                MapQuad[2].x = X + S; MapQuad[2].y = Y
                MapQuad[3].x = X; MapQuad[3].y = Y + S
                MapQuad[4].x = X - S; MapQuad[4].y = Y
                surface.DrawPoly(MapQuad)
            elseif T == 9 then
                -- лампа (ENT_LAMP): жёлтый круг + лучи
                surface.SetDrawColor(255, 214, 110, 245)
                MapCircle(X, Y, S * 0.7)
                surface.SetDrawColor(255, 236, 170, 165)
                MapLine(X - S - 2, Y, X + S + 2, Y)
                MapLine(X, Y - S - 2, X, Y + S + 2)
            elseif T == 10 then
                -- ящик / bombbox (ENT_BOX): песочный квадрат с крестом
                surface.SetDrawColor(196, 164, 110, 240)
                surface.DrawRect(X - S, Y - S, S * 2, S * 2)
                surface.SetDrawColor(90, 70, 45, 220)
                MapLine(X - S, Y - S, X + S, Y + S)
                MapLine(X - S, Y + S, X + S, Y - S)
            else
                -- НЕИЗВЕСТНЫЙ тип: намеренно кричащий маркер (пурпур +
                -- жёлтая обводка). Пропуск в таблице символов теперь видно
                -- сразу, он больше не маскируется под «серый квадрат».
                surface.SetDrawColor(255, 60, 255, 245)
                surface.DrawRect(X - 3, Y - 3, 6, 6)
                surface.SetDrawColor(255, 235, 80, 245)
                surface.DrawOutlinedRect(X - 4, Y - 4, 8, 8, 1)
            end
        end

        -- ======================================================================
        -- ПОРТАЛЫ НА КАРТЕ: ОДНА функция на миникарту и полную карту.
        -- Тело перенесено ДОСЛОВНО из DrawMinimap: обёртка создаёт локальные
        -- алиасы M / ToMap / MapLine / R / CXc / CYc / Now, поэтому ни одна
        -- ветка не правилась и поведение сохранено 1:1 (радужные порталы,
        -- линия связи к текущему адресату, выносные маркеры за край круга).
        --   ClipR/ClipCX/ClipCY - обрезка по кругу миникарты; для полной карты
        --   передаётся огромный радиус, и ветка «за краем» просто не срабатывает.
        -- ======================================================================
        GMM.Maze.__MapPOpts = {}
        GMM.Maze.DrawMapPortals = function(Opts)
            local M      = Opts.M
            local ToMap  = Opts.ToMap
            local R      = Opts.ClipR or 1e+09
            local CXc    = Opts.ClipCX or 0
            local CYc    = Opts.ClipCY or 0
            local Now    = Opts.Now or RealTime()
            local LW     = Opts.LineW or 1
            local function MapLine(x1, y1, x2, y2) GMM.Maze.MapLineW(x1, y1, x2, y2, LW) end
            -- порталы: пройденные, ВСЕГДА видны (за краем - выносной маркер)
            local ClampEdge = function(Ox, Oy)
                local D = math.sqrt(Ox * Ox + Oy * Oy)
                if D < 1 then return CXc, CYc end
                local K = (R - 5) / D
                return CXc + Ox * K, CYc + Oy * K
            end
            local DrawFace = function(cx, cy, dir, Col)
                local Xw = cx * CellSize
                local Yw = cy * CellSize
                local Mcx, Mcy, Ox, Oy = ToMap(Xw + CellSize * 0.5, Yw + CellSize * 0.5)
                surface.SetDrawColor(Col[1], Col[2], Col[3], 235)
                if Ox * Ox + Oy * Oy <= R * R then
                    local Ax1, Ay1 = ToMap(Xw, Yw)
                    local Bx1, By1 = ToMap(Xw + CellSize, Yw)
                    local Cx1, Cy1 = ToMap(Xw + CellSize, Yw + CellSize)
                    local Dx1, Dy1 = ToMap(Xw, Yw + CellSize)
                    if dir == WALL_N then MapLine(Ax1, Ay1, Bx1, By1)
                    elseif dir == WALL_E then MapLine(Bx1, By1, Cx1, Cy1)
                    elseif dir == WALL_S then MapLine(Dx1, Dy1, Cx1, Cy1)
                    else MapLine(Ax1, Ay1, Dx1, Dy1) end
                else
                    local Ex, Ey = ClampEdge(Ox, Oy)
                    surface.DrawRect(Ex - 2, Ey - 2, 5, 5)
                end
            end
            for i = 1, #M.Links do
                local L = M.Links[i]
                if L and not L.Boundary and UsedLinks[i] then
                    local Col
                    if L.Rainbow then
                        -- радужный: всегда виден, переливается всеми цветами
                        local H = (Now * 2 + i) % 6
                        local Xc = 1 - math.abs(H % 2 - 1)
                        local rr, gg, bb
                        if H < 1 then rr, gg, bb = 1, Xc, 0
                        elseif H < 2 then rr, gg, bb = Xc, 1, 0
                        elseif H < 3 then rr, gg, bb = 0, 1, Xc
                        elseif H < 4 then rr, gg, bb = 0, Xc, 1
                        elseif H < 5 then rr, gg, bb = Xc, 0, 1
                        else rr, gg, bb = 1, 0, Xc end
                        Col = { rr * 255, gg * 255, bb * 255 }
                    else
                        Col = GMM.Maze.PortalColors[((i - 1) % #GMM.Maze.PortalColors) + 1]
                    end
                    DrawFace(L.x1, L.y1, L.dir1, Col)
                    DrawFace(L.x2, L.y2, L.dir2, Col)
                    -- линия связи: у радужного ведёт к ТЕКУЩЕМУ адресату
                    local Tx, Ty = L.x2, L.y2
                    if L.Rainbow then
                        local DL = M.Links[L.DestIdx or 0]
                        if DL then
                            if (L.DestSide or 0) == 0 then Tx, Ty = DL.x1, DL.y1
                            else Tx, Ty = DL.x2, DL.y2 end
                        end
                    end
                    local AX, AY, AOx, AOy = ToMap((L.x1 + 0.5) * CellSize, (L.y1 + 0.5) * CellSize)
                    local BX, BY, BOx, BOy = ToMap((Tx + 0.5) * CellSize, (Ty + 0.5) * CellSize)
                    local ax, ay, bx, by
                    if AOx * AOx + AOy * AOy <= R * R then ax, ay = AX, AY else ax, ay = ClampEdge(AOx, AOy) end
                    if BOx * BOx + BOy * BOy <= R * R then bx, by = BX, BY else bx, by = ClampEdge(BOx, BOy) end
                    surface.SetDrawColor(Col[1], Col[2], Col[3], 75)
                    MapLine(ax, ay, bx, by)
                end
            end
        end

        GMM.Maze.DrawMapCells = function(Opts)
            local M        = Opts.M
            local ToMap    = Opts.ToMap
            local Explored = Opts.Explored
            local Reveal   = Opts.RevealAll == true
            local ClipR    = Opts.ClipR
            local LW       = Opts.LineW or 1
            local Q        = GMM.Maze.__MQ

            -- линия как квад заданной полутолщины (тот же приём, что у миникарты:
            -- 1px линии на карте не читаются, поэтому линия = квад шириной 2*LW)
            local function Line(x1, y1, x2, y2)
                local dx, dy = x2 - x1, y2 - y1
                local Len = math.sqrt(dx * dx + dy * dy)
                if Len < 0.001 then return end
                local nx, ny = -dy / Len * LW, dx / Len * LW
                Q[1].x = x1 + nx Q[1].y = y1 + ny
                Q[2].x = x2 + nx Q[2].y = y2 + ny
                Q[3].x = x2 - nx Q[3].y = y2 - ny
                Q[4].x = x1 - nx Q[4].y = y1 - ny
                surface.DrawPoly(Q)
            end

            local ClipR2 = (ClipR ~= nil) and (ClipR * ClipR) or nil
            local FA     = M.FlickerAt
            local CellsDrawn = 0

            for y = 1, M.H do
                local ERow = Explored and Explored[y] or nil
                for x = 1, M.W do
                    if Reveal or (ERow ~= nil and (ERow[x] or 0) > 0) then
                        local Xw = (x - 1) * CellSize
                        local Yw = (y - 1) * CellSize
                        local MXc, MYc, Ox, Oy = ToMap(Xw + CellSize * 0.5, Yw + CellSize * 0.5)
                        if ClipR2 == nil or (Ox * Ox + Oy * Oy < ClipR2) then
                            CellsDrawn = CellsDrawn + 1
                            local Ax, Ay = ToMap(Xw, Yw)
                            local Bx, By = ToMap(Xw + CellSize, Yw)
                            local Cx, Cy = ToMap(Xw + CellSize, Yw + CellSize)
                            local Dx, Dy = ToMap(Xw, Yw + CellSize)
                            Q[1].x = Ax Q[1].y = Ay
                            Q[2].x = Bx Q[2].y = By
                            Q[3].x = Cx Q[3].y = Cy
                            Q[4].x = Dx Q[4].y = Dy
                            -- шахматный фон как на полу: паритет тот же, что у
                            -- рейкаста (Sq = 1.0 -> «светлая» плитка). У гигантского
                            -- лабиринта палитра своя: ярко-красная + тёмно-серая.
                            if M.Big == true then
                                if ((x - 1) + (y - 1)) % 2 == 0 then
                                    surface.SetDrawColor(206, 44, 48, 235)
                                else
                                    surface.SetDrawColor(88, 90, 100, 235)
                                end
                            elseif ((x - 1) + (y - 1)) % 2 == 0 then
                                surface.SetDrawColor(66, 72, 98, 225)
                            else
                                surface.SetDrawColor(34, 38, 54, 225)
                            end
                            surface.DrawPoly(Q)

                            -- все 4 стены клетки рисуем в НЕЙ (иначе кажется, что проход).
                            -- Мерцающие ворота - уникальным цветом по ТЕКУЩЕМУ состоянию
                            -- (F.Solid ставит UpdateFlicker тем же расписанием, что и стены):
                            --   закрыты -> янтарный, открыты -> зелёный
                            local B = M.Cells[y][x]
                            local KX, KY = x - 1, y - 1
                            local FN = FA and FA[LinkKey(KX, KY, WALL_N)] or nil
                            local FE = FA and FA[LinkKey(KX, KY, WALL_E)] or nil
                            local FS = FA and FA[LinkKey(KX, KY, WALL_S)] or nil
                            local FW = FA and FA[LinkKey(KX, KY, WALL_W)] or nil

                            if bit.band(B, WALL_N) ~= 0 then
                                if FN == nil then surface.SetDrawColor(150, 160, 195, 210)
                                elseif FN.Solid == false then surface.SetDrawColor(110, 255, 150, 245)
                                else surface.SetDrawColor(255, 176, 60, 245) end
                                Line(Ax, Ay, Bx, By)
                            end
                            if bit.band(B, WALL_E) ~= 0 then
                                if FE == nil then surface.SetDrawColor(150, 160, 195, 210)
                                elseif FE.Solid == false then surface.SetDrawColor(110, 255, 150, 245)
                                else surface.SetDrawColor(255, 176, 60, 245) end
                                Line(Bx, By, Cx, Cy)
                            end
                            if bit.band(B, WALL_S) ~= 0 then
                                if FS == nil then surface.SetDrawColor(150, 160, 195, 210)
                                elseif FS.Solid == false then surface.SetDrawColor(110, 255, 150, 245)
                                else surface.SetDrawColor(255, 176, 60, 245) end
                                Line(Dx, Dy, Cx, Cy)
                            end
                            if bit.band(B, WALL_W) ~= 0 then
                                if FW == nil then surface.SetDrawColor(150, 160, 195, 210)
                                elseif FW.Solid == false then surface.SetDrawColor(110, 255, 150, 245)
                                else surface.SetDrawColor(255, 176, 60, 245) end
                                Line(Ax, Ay, Dx, Dy)
                            end

                            -- граница тора: бирюзовый (отличается от стен и от ворот)
                            surface.SetDrawColor(70, 225, 210, 240)
                            if x == 1 then Line(Ax, Ay, Dx, Dy) end
                            if x == M.W then Line(Bx, By, Cx, Cy) end
                            if y == 1 then Line(Ax, Ay, Bx, By) end
                            if y == M.H then Line(Dx, Dy, Cx, Cy) end
                        end
                    end
                end
            end

            return CellsDrawn
        end

        local DrawMinimap = function(Now)
            local M = GMM.Maze.Current
            if not M or not Explored[1] then return end

            -- страховка на уровне самой миникарты: MapPoly/MapQuad рисуются
            -- БЕЗ текстуры, поэтому белый материал ставим прямо здесь (фикс
            -- «серого треугольника» - это веер MapPoly текстурой чужого спрайта)
            GMM.Maze.ResetSurfaceState()

            -- все линии миникарты на 1px толще: линия = квад шириной 2px
            local MapLine = function(x1, y1, x2, y2)
                local dx, dy = x2 - x1, y2 - y1
                local Len = math.sqrt(dx * dx + dy * dy)
                if Len < 0.001 then return end
                local nx, ny = -dy / Len, dx / Len
                MapQuad[1].x = x1 + nx MapQuad[1].y = y1 + ny
                MapQuad[2].x = x2 + nx MapQuad[2].y = y2 + ny
                MapQuad[3].x = x2 - nx MapQuad[3].y = y2 - ny
                MapQuad[4].x = x1 - nx MapQuad[4].y = y1 - ny
                surface.DrawPoly(MapQuad)
            end
            local MapCircle = function(cx, cy, r)
                for i = 1, CircleSteps do
                    MapLine(cx + CircleCos[i] * r, cy + CircleSin[i] * r, cx + CircleCos[i + 1] * r, cy + CircleSin[i + 1] * r)
                end
            end

            local R      = 132                      -- радиус круга (интерфейс x1.5)
            local Scale  = 9 / CellSize             -- мировые юниты -> пиксели (x1.5)
            local HeaderH = 20
            local PanelW = R * 2 + 20
            local PanelH = R * 2 + 20 + HeaderH
            local X0 = ScreenW - PanelW - 18
            local Y0 = ScreenH - PanelH - 18
            local CXc = X0 + PanelW * 0.5
            local CYc = Y0 + HeaderH + 10 + R

            -- процент изучения
            local ExploredCount = 0
            local TotalCells = M.W * M.H
            for y = 1, M.H do
                for x = 1, M.W do
                    if Explored[y][x] > 0 then ExploredCount = ExploredCount + 1 end
                end
            end
            local Pct = math.floor(ExploredCount / TotalCells * 100)

            -- САМОДИАГНОСТИКА МИНИКАРТЫ (включается командой gmm_maze_huddebug):
            -- печатаем факт вызова и реальную геометрию панели. Если X0/Y0 вне
            -- экрана или ExploredCount = 0 - миникарта не «сломалась», ей просто
            -- нечего/негде рисовать. Печатаем каждый 20-й кадр, чтобы не залить
            -- консоль, но и не замолчать навсегда.
            -- ==================================================================
            -- ПОЛНАЯ ОТЛАДКА МИНИКАРТЫ (включается: gmm_maze_huddebug)
            -- ==================================================================
            -- Отвечает на вопрос «данные не пришли» или «данные есть, но не
            -- рисуются» БЕЗ догадок: считает всё то же самое, что и боевой код,
            -- но read-only, и печатает промежуточные значения.
            -- ==================================================================
            if (GMM.Maze.HudDebugFrames or 0) > 0 then
                GMM.Maze.HudDebugFrames = GMM.Maze.HudDebugFrames - 1
                if GMM.Maze.HudDebugFrames % 30 == 0 then
                    -- CosY/SinY/SpanX/SpanY объявлены в DrawMinimap НИЖЕ этого блока,
                    -- поэтому здесь свои копии: иначе они резолвятся как nil-глобалы
                    -- и арифметика на них роняет весь DrawMinimap.
                    local DCosY  = math.cos(ViewYawRad)
                    local DSinY  = math.sin(ViewYawRad)
                    local DSpanX = M.W * CellSize
                    local DSpanY = M.H * CellSize
                    local St2 = GMM.Maze.__SurfReset

                    -- 1. сколько строк в Explored и сколько ячеек открыто
                    local DRows = 0
                    for _ in pairs(Explored) do DRows = DRows + 1 end

                    -- 2. моя клетка и её значение (именно её Explored>0 gating'ует всё)
                    local DMyX = math.floor(ViewX / CellSize)
                    local DMyY = math.floor(ViewY / CellSize)
                    DMyX = ((DMyX % M.W) + M.W) % M.W
                    DMyY = ((DMyY % M.H) + M.H) % M.H
                    local DMyVal = -1
                    if Explored[DMyY + 1] then DMyVal = Explored[DMyY + 1][DMyX + 1] or -2 end

                    -- 3. симуляция цикла ячеек: сколько пройдёт Explored и радиус
                    local DPassExpl, DPassRad, DCells = 0, 0, 0
                    for Dy = 1, M.H do
                        local DRow = Explored[Dy]
                        for Dx = 1, M.W do
                            if DRow and DRow[Dx] and DRow[Dx] > 0 then
                                DPassExpl = DPassExpl + 1
                                local DWx = (Dx - 1) * CellSize + CellSize * 0.5
                                local DWy = (Dy - 1) * CellSize + CellSize * 0.5
                                local Ddx = DWx - ViewX
                                local Ddy = DWy - ViewY
                                Ddx = Ddx - DSpanX * math.Round(Ddx / DSpanX)
                                Ddy = Ddy - DSpanY * math.Round(Ddy / DSpanY)
                                local Dsx = (Ddx * DSinY - Ddy * DCosY) * Scale
                                local Dsy = -(Ddx * DCosY + Ddy * DSinY) * Scale
                                if Dsx * Dsx + Dsy * Dsy < (R - 3) * (R - 3) then
                                    DPassRad = DPassRad + 1
                                end
                            end
                        end
                    end
                    DCells = M.W * M.H

                    -- 4. порталы / сущности / детали / ворота
                    local DUsed = 0
                    for i = 1, #M.Links do
                        if M.Links[i] and not M.Links[i].Boundary and UsedLinks[i] then DUsed = DUsed + 1 end
                    end
                    local DEnts = 0
                    for _ in pairs(RemoteEnts) do DEnts = DEnts + 1 end

                    print("[GMM] [MAP] ======== MINIMAP SNAPSHOT ========")
                    print(string.format("[GMM] [MAP] 1 GEOMETRY: SCREEN=%dx%d PANEL X0=%.0f Y0=%.0f W=%.0f H=%.0f CENTER=%.1f,%.1f R=%.0f SCALE=%.4f CELLSIZE=%d",
                            ScreenW, ScreenH, X0, Y0, PanelW, PanelH, CXc, CYc, R, Scale, CellSize))
                    print(string.format("[GMM] [MAP] 2 VIEW: VIEWX=%.0f VIEWY=%.0f YAWRAD=%.3f M.W=%d M.H=%d DSPANX=%.0f DSPANY=%.0f",
                            ViewX, ViewY, ViewYawRad, M.W, M.H, DSpanX, DSpanY))
                    print(string.format("[GMM] [MAP] 3 EXPLORED: ROWS=%d (NEEDED %d), CELLS>0=%d OF %d (%.1f%%), MY CELL=(%d,%d) VALUE=%s",
                            DRows, M.H, DPassExpl, DCells, Pct, DMyX, DMyY, tostring(DMyVal)))
                    print(string.format("[GMM] [MAP] 4 CELL LOOP: EXPLORED>0=%d, RADIUS PASS=%d (DRAWPOLY MUST RUN %d TIMES + WALLS)",
                            DPassExpl, DPassRad, DPassRad))
                    print(string.format("[GMM] [MAP] 5 OBJECTS: LINKS USED=%d OF %d, ENTITIES=%d, PARTS LEFT=%d, GATE EXPLORED=%s",
                            DUsed, #M.Links, DEnts,
                            (function() local N = 0 for i = 1, #M.Parts do if not PartsTaken[i] then N = N + 1 end end return N end)(),
                            tostring(Explored[math.floor(M.Gate.Y / CellSize) + 1] ~= nil
                                    and Explored[math.floor(M.Gate.Y / CellSize) + 1][math.floor(M.Gate.X / CellSize) + 1] > 0)))
                    print(string.format("[GMM] [MAP] 6 RENDER STATE: RESET=%s RESETDISABLED=%s CURRENT=%s ACTIVE=%s",
                            tostring(St2 ~= nil and St2.Mode or "NOT CALLED"),
                            tostring(GMM.Maze.ResetDisabled == true),
                            tostring(GMM.Maze.Current ~= nil), tostring(GMM.Maze.Active)))

                    -- 7. ВЕРДИКТ: где именно рвётся цепочка
                    if X0 < 0 or Y0 < 0 or X0 + PanelW > ScreenW or Y0 + PanelH > ScreenH then
                        print("[GMM] [MAP] VERDICT: PANEL OUTSIDE SCREEN - CHECK SCREENW/SCREENH")
                    elseif DRows < M.H then
                        print("[GMM] [MAP] VERDICT: EXPLORED ROWS < M.H - TABLE NOT FULLY INITIALIZED")
                    elseif DPassExpl == 0 then
                        print("[GMM] [MAP] VERDICT: ZERO EXPLORED CELLS - MINIMAP HAS NOTHING TO DRAW. "
                                .. "ISSUE IS NOT RENDERING BUT EXPLORED FILLING (GMM.MAZE.UPDATE / NET GMM_MAZE_PART / SERVER BROADCAST). "
                                .. "ENTITY MARKERS REMAIN VISIBLE BECAUSE THEY DO NOT CHECK EXPLORED.")
                    elseif DPassRad == 0 then
                        print("[GMM] [MAP] VERDICT: CELLS EXPLORED BUT NONE PASS RADIUS TEST - SCALE/R/TOMAP PROJECTION")
                    else
                        print("[GMM] [MAP] VERDICT: DATA EXISTS AND CELLS PASS RADIUS TEST (" .. DPassRad .. " CELLS) - DRAWPOLY IS CALLED, "
                                .. "SO THE ISSUE IS RENDER STATE. CHECK gmm_maze_resetmat 0 (DISABLE MATERIAL RESET) "
                                .. "AND LINE 6 ABOVE (RESET=DRAW.NOTEXTURE).")
                    end
                end
            end

            -- ==================================================================
            -- ВИЗУАЛЬНЫЙ ТЕСТ МИНИКАРТЫ (только в режиме gmm_maze_huddebug)
            -- ==================================================================
            -- Отладка выше доказала: данные есть, 40 клеток проходят радиус-тест,
            -- ошибок проходов нет, DrawPoly вызывается. Значит гадать дальше
            -- бессмысленно - нужно посмотреть, КАКОЙ ПРИМИТИВ вообще достигает
            -- экрана в этой области. Рисуем три заведомо ярких фигуры разными
            -- примитивами в фиксированных точках панели:
            --   A маджента-квадрат  (surface.DrawRect)   - левый верх панели
            --   B зелёный треугольник (surface.DrawPoly) - центр панели
            --   C циан-диагональ     (surface.DrawLine)  - через всю панель
            -- ЧИТАЕТСЯ ОДНОЗНАЧНО:
            --   видны ВСЕ  -> конвейер 2D жив, значит ячейки/стены либо рисуются
            --                 своим (тёмным) цветом впустую, либо их ПЕРЕКРЫВАЕТ
            --                 что-то после DrawMinimap (радар/оверлеи);
            --   A есть, B нет -> сломан именно DrawPoly (материал/вершины);
            --   ничего нет   -> вся область миникарты перекрыта или 2D-состояние
            --                   убито до DrawMinimap (тогда gmm_maze_resetmat 0/1).
            -- ==================================================================
            if (GMM.Maze.HudDebugFrames or 0) > 0 then
                GMM.Maze.ResetSurfaceState()

                surface.SetDrawColor(255, 0, 255, 255)
                surface.DrawRect(X0 + 6, Y0 + 26, 40, 40)

                MapPoly[1].x = CXc; MapPoly[1].y = CYc - 34
                MapPoly[2].x = CXc - 34; MapPoly[2].y = CYc + 24
                MapPoly[3].x = CXc + 34; MapPoly[3].y = CYc + 24
                surface.SetDrawColor(0, 255, 0, 255)
                surface.DrawPoly(MapPoly)

                surface.SetDrawColor(0, 255, 255, 255)
                surface.DrawLine(X0, Y0, X0 + PanelW, Y0 + PanelH)
                surface.DrawLine(X0 + PanelW, Y0, X0, Y0 + PanelH)

                if (GMM.Maze.HudDebugFrames or 0) > 115 then print(string.format("[GMM] [MAP] 7 TEST (LEGACY INVALID: COVERED BY PANEL AND FAN) A=%.0f,%.0f B=%.0f,%.0f",
                        X0 + 6, Y0 + 26, CXc, CYc)) end

                GMM.Maze.ResetSurfaceState()
            end

            surface.SetDrawColor(5, 5, 8, 205)
            surface.DrawRect(X0, Y0, PanelW, PanelH)
            surface.SetDrawColor(120, 130, 160, 120)
            surface.DrawOutlinedRect(X0, Y0, PanelW, PanelH, 2)
            -- подсказка НАД панелью миникарты: полная карта по клавише M
            draw.SimpleText("[M] КАРТА", "GMM_Maze_SeedSub", X0 + PanelW * 0.5, Y0 - 6,
                    Color(200, 205, 220, 175), TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
            -- draw.SimpleText привязал атлас шрифта: возвращаем белую текстуру,
            -- иначе следующий за ним DrawPoly (веер круга) рисуется глифами
            GMM.Maze.ResetSurfaceState()
            draw.SimpleText("ИЗУЧЕНО " .. Pct .. "%", "GMM_Maze_SeedSub", X0 + 10, Y0 + 3, Color(190, 195, 210, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

            -- ================================================================
            -- ГЛАВНЫЙ ФИКС МИНИКАРТЫ.
            -- draw.SimpleText ВНУТРИ привязывает к поверхности МАТЕРИАЛ ШРИФТА
            -- (атлас глифов). После этого любой surface.DrawPoly / DrawRect /
            -- DrawLine рисует НЕ цветом, а куском атласа шрифта. Именно поэтому:
            --   * панель и её рамка видны (они нарисованы ДО текста);
            --   * маркеры сущностей видны (они нарисованы ПОСЛЕ сброса материала);
            --   * а веер круга, ячейки, стены, граница тора, пройденные порталы,
            --     Ворота, детали и СТРЕЛКА ИГРОКА - всё, что идёт между ними, -
            --     не видны: они рисовались атласом шрифта тёмным цветом поверх
            --     тёмного фона, то есть фактически пустотой и без ошибок.
            -- Возвращаем белую текстуру сразу после текста.
            -- ================================================================
            GMM.Maze.ResetSurfaceState()

            -- фон круга (треугольный веер)
            surface.SetDrawColor(14, 15, 22, 235)
            for i = 1, CircleSteps do
                MapPoly[1].x = CXc
                MapPoly[1].y = CYc
                MapPoly[2].x = CXc + CircleCos[i] * R
                MapPoly[2].y = CYc + CircleSin[i] * R
                MapPoly[3].x = CXc + CircleCos[i + 1] * R
                MapPoly[3].y = CYc + CircleSin[i + 1] * R
                surface.DrawPoly(MapPoly)
            end
            surface.SetDrawColor(120, 130, 160, 140)
            MapCircle(CXc, CYc, R)

            -- поворот мира: направление взгляда игрока -> вверх экрана
            local CosY = math.cos(ViewYawRad)
            local SinY = math.sin(ViewYawRad)
            local SpanX = M.W * CellSize
            local SpanY = M.H * CellSize

            -- мировая точка -> пиксели карты (с ближайшим образом тора)
            local ToMap = function(WX, WY)
                local dx = WX - ViewX
                local dy = WY - ViewY
                dx = dx - SpanX * math.Round(dx / SpanX)
                dy = dy - SpanY * math.Round(dy / SpanY)
                local sx = dx * SinY - dy * CosY
                local sy = -(dx * CosY + dy * SinY)
                return CXc + sx * Scale, CYc + sy * Scale, sx * Scale, sy * Scale
            end

            -- ячейки, стены, мерцающие ворота и граница тора рисуются ОБЩЕЙ
            -- функцией GMM.Maze.DrawMapCells - той же самой, что и полная карта
            -- по клавише M. Опции кладём в переиспользуемую таблицу-поле, чтобы
            -- не alloc'ировать новую каждый кадр и не заводить local.
            GMM.Maze.__MapOpts.M        = M
            GMM.Maze.__MapOpts.ToMap    = ToMap
            GMM.Maze.__MapOpts.Explored = Explored
            GMM.Maze.__MapOpts.RevealAll = false
            GMM.Maze.__MapOpts.ClipR    = R - 3
            GMM.Maze.__MapOpts.LineW    = 1
            GMM.Maze.DrawMapCells(GMM.Maze.__MapOpts)

            -- порталы рисуются ОБЩЕЙ функцией - той же, что и полная карта,
            -- поэтому вид одинаковый: цветные грани на стенах + линия связи
            GMM.Maze.__MapPOpts.M       = M
            GMM.Maze.__MapPOpts.ToMap   = ToMap
            GMM.Maze.__MapPOpts.ClipR   = R
            GMM.Maze.__MapPOpts.ClipCX  = CXc
            GMM.Maze.__MapPOpts.ClipCY  = CYc
            GMM.Maze.__MapPOpts.LineW   = 1
            GMM.Maze.__MapPOpts.Now     = Now
            GMM.Maze.DrawMapPortals(GMM.Maze.__MapPOpts)

            -- сущности на миникарте: свой цвет + форма символа, видно движение
            -- маркеры рисуются полигонами БЕЗ текстуры: перед циклом гарантируем
            -- белый материал (иначе любой спрайт из DrawScene даёт серый/текстурный
            -- треугольник вместо символа)
            GMM.Maze.ResetSurfaceState()
            for _, E in pairs(RemoteEnts) do
                local EX, EY, EOx, EOy = ToMap(E.X, E.Y)
                if EOx * EOx + EOy * EOy <= R * R then
                    GMM.Maze.DrawEntSymbol(E.Type, EX, EY, 1, 5)
                end
            end

            -- другие игроки (если их ячейка изучена)
            local Me = LocalPlayer()
            local AllSync = GMM.Maze.__PlayerSync or {}
            for _, Ply in ipairs(player.GetAll()) do
                if IsValid(Ply) and Ply ~= Me then
                    local Sync = AllSync[Ply:EntIndex()]
                    local Show = Ply:Alive()
                    if Sync ~= nil and Sync.Alive ~= nil then Show = Sync.Alive end
                    if Show then
                        local PP = Ply:GetPos()
                        local PXw = (Sync ~= nil and Sync.X) or PP.x
                        local PYw = (Sync ~= nil and Sync.Y) or PP.y
                        local CXi = math.floor(PXw / CellSize)
                        local CYi = math.floor(PYw / CellSize)
                        CXi = ((CXi % M.W) + M.W) % M.W
                        CYi = ((CYi % M.H) + M.H) % M.H
                        if Explored[CYi + 1] and Explored[CYi + 1][CXi + 1] > 0 then
                            local PXp, PYp, Ox, Oy = ToMap(PXw, PYw)
                            if Ox * Ox + Oy * Oy < R * R then
                                -- направление взгляда игрока в повёрнутой системе карты:
                                -- тот же SinY/CosY, что и в ToMap, поэтому метка
                                -- смотрит туда же, куда игрок в мире
                                local OA = math.rad((Sync ~= nil and Sync.Yaw) or Ply:EyeAngles().y)
                                local ODX = math.cos(OA)
                                local ODY = math.sin(OA)
                                local SVX = ODX * SinY - ODY * CosY
                                local SVY = -(ODX * CosY + ODY * SinY)
                                local L2 = math.sqrt(SVX * SVX + SVY * SVY)
                                if L2 < 0.001 then SVX, SVY, L2 = 1, 0, 1 end
                                SVX, SVY = SVX / L2, SVY / L2
                                local NXp, NYp = -SVY, SVX
                                MapPoly[1].x = PXp + SVX * 9;          MapPoly[1].y = PYp + SVY * 9
                                MapPoly[2].x = PXp - SVX * 5 + NXp * 5; MapPoly[2].y = PYp - SVY * 5 + NYp * 5
                                MapPoly[3].x = PXp - SVX * 5 - NXp * 5; MapPoly[3].y = PYp - SVY * 5 - NYp * 5
                                surface.SetDrawColor(25, 8, 10, 230)
                                surface.DrawPoly(MapPoly)
                                MapPoly[1].x = PXp + SVX * 7;          MapPoly[1].y = PYp + SVY * 7
                                MapPoly[2].x = PXp - SVX * 4 + NXp * 4; MapPoly[2].y = PYp - SVY * 4 + NYp * 4
                                MapPoly[3].x = PXp - SVX * 4 - NXp * 4; MapPoly[3].y = PYp - SVY * 4 - NYp * 4
                                local Tint = GMM.Maze.PlayerTint(Ply)
                                surface.SetDrawColor(Tint.r, Tint.g, Tint.b, 245)
                                surface.DrawPoly(MapPoly)
                            end
                        end
                    end
                end
            end

            -- Ворота: иконка ТОЛЬКО на изученной клетке (не видна заранее)
            local GCX = math.floor(M.Gate.X / CellSize)
            local GCY = math.floor(M.Gate.Y / CellSize)
            if Explored[GCY + 1] and Explored[GCY + 1][GCX + 1] > 0 then
                local GX, GY, GOx, GOy = ToMap(M.Gate.X, M.Gate.Y)
                if GOx * GOx + GOy * GOy <= R * R then
                    local Pl = GateActive and (0.5 + 0.5 * math.sin(Now * 3)) or 0.3
                    surface.SetDrawColor(255, 210, 120, 150 + 100 * Pl)
                    local GS = 6
                    MapQuad[1].x = GX; MapQuad[1].y = GY - GS
                    MapQuad[2].x = GX + GS; MapQuad[2].y = GY
                    MapQuad[3].x = GX; MapQuad[3].y = GY + GS
                    MapQuad[4].x = GX - GS; MapQuad[4].y = GY
                    surface.DrawPoly(MapQuad)
                end
            end
            -- артефакты: иконки ТОЛЬКО на изученной территории
            for i = 1, #M.Parts do
                if not PartsTaken[i] then
                    local P = M.Parts[i]
                    local PCX = math.floor(P.X / CellSize)
                    local PCY = math.floor(P.Y / CellSize)
                    if Explored[PCY + 1] and Explored[PCY + 1][PCX + 1] > 0 then
                        local PXp, PYp, POx, POy = ToMap(P.X, P.Y)
                        if POx * POx + POy * POy <= R * R then
                            local Pl = 0.5 + 0.5 * math.sin(Now * 2.5 + i)
                            surface.SetDrawColor(255, 230, 150, 160 + 80 * Pl)
                            surface.DrawRect(PXp - 2, PYp - 2, 5, 5)
                        end
                    end
                end
            end

            -- СПАВН: красный крест на карте - та же точка, что и в мире.
            -- Рисуется всегда, независимо от изучения: точка старта известна.
            local SpawnPt = M.Spawns and M.Spawns[1]
            if SpawnPt then
                local SpX, SpY, SpOx, SpOy = ToMap(SpawnPt[1], SpawnPt[2])
                if SpOx * SpOx + SpOy * SpOy <= R * R then
                    surface.SetDrawColor(12, 3, 4, 235)
                    MapLine(SpX - 8, SpY - 8, SpX + 8, SpY + 8)
                    MapLine(SpX - 8, SpY + 8, SpX + 8, SpY - 8)
                    surface.SetDrawColor(238, 32, 36, 250)
                    MapLine(SpX - 7, SpY - 7, SpX + 7, SpY + 7)
                    MapLine(SpX - 7, SpY + 7, SpX + 7, SpY - 7)
                    surface.SetDrawColor(255, 214, 214, 245)
                    surface.DrawRect(SpX - 1, SpY - 1, 3, 3)
                end
            end

            -- стрелка игрока: всегда в центре и смотрит вверх, цвет - цвет игрока
            MapPoly[1].x = CXc
            MapPoly[1].y = CYc - 7
            MapPoly[1].u = 0
            MapPoly[1].v = 0
            MapPoly[2].x = CXc - 5
            MapPoly[2].y = CYc + 5
            MapPoly[3].x = CXc + 5
            MapPoly[3].y = CYc + 5
            local MyTint = GMM.Maze.PlayerTint(Me)
            surface.SetDrawColor(MyTint.r, MyTint.g, MyTint.b, 245)
            surface.DrawPoly(MapPoly)

            -- ==================================================================
            -- РЕШАЮЩИЙ ТЕСТ (включается: gmm_maze_huddebug)
            -- ==================================================================
            -- Прошлый тест был НЕВАЛИДЕН: он рисовался ДО панели и веера круга,
            -- и они его закрашивали (панель alpha=205 -> 80% непрозрачности,
            -- веер alpha=235 -> 92%). Поэтому маджента выглядела пурпурной,
            -- циан - голубым, а зелёный треугольник не выжил вовсе.
            -- Этот тест рисуется В САМОМ КОНЦЕ DrawMinimap и ВНЕ панели
            -- (левая половина экрана), перекрыть его нечему.
            --   E - жёлтый квадрат 60x60  (surface.DrawRect)
            --   D - жёлтый треугольник 200x200 (surface.DrawPoly)
            -- ЧИТАЕТСЯ ОДНОЗНАЧНО:
            --   E виден, D НЕТ  -> surface.DrawPoly не работает вообще, миникарта
            --                      не при чём: ломается сам примитив;
            --   видны ОБА       -> DrawPoly работает, значит ячейки/стены/стрелка
            --                      рисуются, но их перекрывает то, что идёт после
            --                      DrawMinimap в DrawHUD (первый подозреваемый -
            --                      DrawRadar, он вызывается следующим);
            --   НЕ виден ни один -> убито всё 2D-состояние до DrawMinimap.
            -- ==================================================================
            if (GMM.Maze.HudDebugFrames or 0) > 0 then
                GMM.Maze.ResetSurfaceState()

                surface.SetDrawColor(255, 255, 0, 255)
                surface.DrawRect(300, 200, 60, 60)

                MapPoly[1].x = 400; MapPoly[1].y = 200
                MapPoly[2].x = 600; MapPoly[2].y = 200
                MapPoly[3].x = 500; MapPoly[3].y = 400
                surface.SetDrawColor(255, 255, 0, 255)
                surface.DrawPoly(MapPoly)

                surface.SetDrawColor(255, 255, 0, 255)
                surface.DrawRect(620, 200, 60, 60)
            end
        end

        -- ----------------------------------------------------------------------
        -- HUD испытания: здоровье, детали, подсказки, кровь, смерть, победа
        -- ----------------------------------------------------------------------
        local DrawHealthHUD = function(Now)
            local BW, BH = 190, 13
            local BX, BY = 24, ScreenH - 60
            draw.SimpleText("ЦЕЛОСТНОСТЬ", "GMM_Maze_SeedSub", BX, BY - 18, Color(190, 120, 120, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            GMM.Maze.ResetSurfaceState() -- draw.SimpleText выше привязал атлас шрифта: возвращаем белую текстуру, иначе полосы рисуются глифами
            surface.SetDrawColor(20, 5, 8, 210)
            surface.DrawRect(BX, BY, BW, BH)
            local Frac  = GMM.Maze.Health / 100
            local Flick = 1
            if Now < BleedUntil then Flick = 0.75 + 0.25 * math.sin(Now * 12) end
            surface.SetDrawColor(200 * Flick + 40, 30, 35, 230)
            surface.DrawRect(BX + 1, BY + 1, (BW - 2) * Frac, BH - 2)
            surface.SetDrawColor(170, 60, 70, 160)
            surface.DrawOutlinedRect(BX, BY, BW, BH, 1)

            -- ГЛЮЧНОСТЬ: ползунок рядом с целостностью, цвет плывёт с ростом,
            -- на высоких значениях дёргается
            local GX = BX + BW + 24
            local GF = GMM.Maze.Intensity
            draw.SimpleText("ГЛЮЧНОСТЬ", "GMM_Maze_SeedSub", GX, BY - 18, Color(150, 130, 190, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            GMM.Maze.ResetSurfaceState() -- draw.SimpleText выше привязал атлас шрифта: возвращаем белую текстуру, иначе полосы рисуются глифами
            surface.SetDrawColor(8, 5, 20, 210)
            surface.DrawRect(GX, BY, BW, BH)
            local Jit = 0
            if GF > 0.5 then Jit = math.random(-3, 3) * GF end
            -- полоса переливается случайными цветами
            local T = Now * 3
            local GR = 128 + 127 * math.sin(T)
            local GG = 128 + 127 * math.sin(T + 2.1)
            local GB = 128 + 127 * math.sin(T + 4.2)
            if math.random() < 0.12 then GR, GG, GB = math.random(255), math.random(255), math.random(255) end
            surface.SetDrawColor(GR, GG, GB, 230)
            surface.DrawRect(GX + 1, BY + 1, math.max(0, (BW - 2) * GF + Jit), BH - 2)
            surface.SetDrawColor(140, 100, 180, 160)
            surface.DrawOutlinedRect(GX, BY, BW, BH, 1)
            draw.SimpleText(math.floor(GF * 100) .. "%", "GMM_Maze_SeedSub", GX + BW + 8, BY - 1, Color(GR, GG, GB, 220), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        end

        local DrawPartsHUD = function(Now)
            local Taken = 0
            for i = 1, 5 do
                if PartsTaken[i] then Taken = Taken + 1 end
            end
            draw.SimpleText("ДЕТАЛИ: " .. Taken .. "/5", "GMM_Maze_SeedSub", 24, 84, Color(215, 205, 150, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            GMM.Maze.ResetSurfaceState() -- draw.SimpleText выше привязал атлас шрифта: возвращаем белую текстуру, иначе полосы рисуются глифами
            for i = 1, 5 do
                local SX = 24 + (i - 1) * 16
                if PartsTaken[i] then
                    surface.SetDrawColor(240, 200, 110, 220)
                    surface.DrawRect(SX, 104, 10, 10)
                else
                    surface.SetDrawColor(60, 55, 45, 180)
                    surface.DrawRect(SX, 104, 10, 10)
                    surface.SetDrawColor(140, 130, 100, 120)
                    surface.DrawOutlinedRect(SX, 104, 10, 10, 1)
                end
            end
        end

        local DrawHints = function(Now)
            local M = GMM.Maze.Current
            if not M then return end

            -- гул рядом с деталью
            local NearPart = false
            for i = 1, #M.Parts do
                if not PartsTaken[i] then
                    local P  = M.Parts[i]
                    local DX = P.X - ViewX
                    local DY = P.Y - ViewY
                    if DX * DX + DY * DY < 256 * 256 then NearPart = true end
                end
            end
            if NearPart and math.sin(Now * 2.6) > -0.4 then
                draw.SimpleText("ЧТО-ТО ГУДИТ РЯДОМ", "GMM_Maze_SeedSub", ScreenW * 0.5, ScreenH - 46, Color(235, 215, 150, 160), TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
            end

            -- телевизор = модуль пропаганды Павла: рядом вещает и разгоняет безумие
            local SpanXT = M.W * CellSize
            local SpanYT = M.H * CellSize
            local NearTV = false
            for i = 1, #M.Objects do
                local O = M.Objects[i]
                if O.Type == ENT_TV then
                    local DX = math.abs(O.X - ViewX)
                    local DY = math.abs(O.Y - ViewY)
                    DX = math.min(DX, SpanXT - DX)
                    DY = math.min(DY, SpanYT - DY)
                    if DX * DX + DY * DY < 340 * 340 then NearTV = true break end
                end
            end
            if NearTV then
                GMM.Maze.PlayTime = GMM.Maze.PlayTime + FrameTime() * 3
                local Line = TVPropaganda[1 + math.floor(Now * 0.5) % #TVPropaganda]
                local Fl = 0.6 + 0.4 * math.sin(Now * 9)
                draw.SimpleText(Line, "GMM_Maze_SeedSub", ScreenW * 0.5, ScreenH - 96, Color(120, 220, 120, 180 * Fl), TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
                -- ТВ снова говорит фразами Павла
                if Now >= (GMM.Maze.TVNextSound or 0) then
                    GMM.Maze.TVNextSound = Now + 1.4
                    surface.PlaySound("woowz11/pavelzombie/voice" .. math.random(1, 20) .. ".wav")
                end
            end

            if PartFlashUntil > Now then
                local T = math.min(1, (PartFlashUntil - Now) / 1.2)
                draw.SimpleText(PartFlashText, "GMM_Maze_Seed", ScreenW * 0.5 + 2, ScreenH * 0.3 + 2, Color(120, 20, 20, 180 * T), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                draw.SimpleText(PartFlashText, "GMM_Maze_Seed", ScreenW * 0.5, ScreenH * 0.3, Color(255, 235, 170, 235 * T), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end

            if GateFlashUntil > Now then
                local T = math.min(1, (GateFlashUntil - Now) / 2)
                draw.SimpleText("ВОРОТА ПРОБУДИЛИСЬ - НАЙДИ ИХ", "GMM_Maze_Seed", ScreenW * 0.5, ScreenH * 0.24, Color(255, 220, 140, 230 * T), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end

            -- таблетка: надпись посреди экрана о снятой глючности
            if TabletFlashUntil > Now then
                local T = math.min(1, (TabletFlashUntil - Now) / 1.2)
                local IsPlus = string.sub(TabletFlashText, 1, 1) == "+"
                local MainCol = IsPlus and Color(255, 70, 100, 235 * T) or Color(150, 255, 170, 235 * T)
                local ShadCol = IsPlus and Color(60, 10, 20, 180 * T) or Color(20, 60, 30, 180 * T)
                draw.SimpleText(TabletFlashText, "GMM_Maze_Seed", ScreenW * 0.5 + 2, ScreenH * 0.42 + 2, ShadCol, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                draw.SimpleText(TabletFlashText, "GMM_Maze_Seed", ScreenW * 0.5, ScreenH * 0.42, MainCol, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end

            -- шёпот ближайшей сущности (лор Литуизма)
            local NearType, NearD = nil, 600 * 600
            local SpanX = M.W * CellSize
            local SpanY = M.H * CellSize
            for _, E in pairs(RemoteEnts) do
                local DX = math.abs(E.X - ViewX)
                local DY = math.abs(E.Y - ViewY)
                DX = math.min(DX, SpanX - DX)
                DY = math.min(DY, SpanY - DY)
                local D = DX * DX + DY * DY
                if D < NearD then NearD = D NearType = E.Type end
            end
            if NearType and EntityWhispers[NearType] then
                local Pool = EntityWhispers[NearType]
                local Line = Pool[1 + math.floor(Now * 0.4) % #Pool]
                local Fade = 0.6 + 0.4 * math.sin(Now * 2)
                local Col
                if NearType == 6 or NearType == 5 then
                    Col = Color(255, 60, 70, 210 * Fade)
                else
                    Col = Color(205, 185, 175, 175 * Fade)
                end
                draw.SimpleText(Line, "GMM_Maze_SeedSub", ScreenW * 0.5, ScreenH - 72, Col, TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
            end
        end

        local DrawBleedOverlay = function(Now)
            if Now < BleedUntil then
                local Pl = 0.5 + 0.5 * math.sin(Now * 6)
                surface.SetDrawColor(160, 10, 15, 26 + 20 * Pl)
                surface.DrawOutlinedRect(0, 0, ScreenW, ScreenH, 18)
            end
            if GMM.Maze.Health < 30 then
                local Pl = 0.5 + 0.5 * math.sin(Now * 2.2)
                surface.SetDrawColor(140, 0, 8, (30 - GMM.Maze.Health) * 1.6 * Pl)
                surface.DrawOutlinedRect(0, 0, ScreenW, ScreenH, 26)
            end
            local HL = HitFlashUntil - Now
            if HL > 0 then
                -- при уроне ВЕСЬ экран краснеет и плавно отпускает
                surface.SetDrawColor(210, 0, 0, 165 * (HL / 0.5))
                surface.DrawRect(0, 0, ScreenW, ScreenH)
            end
        end

        local DrawDeathOverlay = function(Now)
            local Left = DeathUntil - Now
            if Left <= 0 then return end
            local T = Left / 1.6
            surface.SetDrawColor(110, 0, 6, 200 * T)
            surface.DrawRect(0, 0, ScreenW, ScreenH)
            for i = 1, 8 do
                surface.SetDrawColor(255, 40, 40, 90 * T)
                surface.DrawRect(math.random(-50, 50), math.random(0, ScreenH), ScreenW, math.random(2, 14))
            end
            local Txt = "СУБЪЕКТ РАЗОРВАН"
            if math.random() < 0.3 then Txt = CorruptText(Txt, 40) end
            draw.SimpleText(Txt, "GMM_Maze_Seed", ScreenW * 0.5 + 3, ScreenH * 0.45, Color(255, 220, 220, 220 * T), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end

        local DrawWinOverlay = function(Now)
            local Left = WinUntil - Now
            if Left <= 0 then return end
            local T    = 1 - Left / 9
            local Fade = math.min(1, T * 3)

            surface.SetDrawColor(235, 235, 230, 230 * Fade)
            surface.DrawRect(0, 0, ScreenW, ScreenH)

            if T > 0.12 then
                for i = 1, 4 do
                    surface.SetDrawColor(20, 20, 25, 70)
                    surface.DrawRect(0, math.random(0, ScreenH), ScreenW, math.random(1, 4))
                end
                local Txt = "DARKMAZE ПРОЙДЕН"
                if math.random() < 0.2 then Txt = CorruptText(Txt, 25) end
                draw.SimpleText(Txt, "GMM_Maze_Seed", ScreenW * 0.5 + 3, ScreenH * 0.34 + 2, Color(200, 40, 40, 200 * Fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                draw.SimpleText(Txt, "GMM_Maze_Seed", ScreenW * 0.5, ScreenH * 0.34, Color(15, 15, 20, 240 * Fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end

            if T > 0.38 then
                draw.SimpleText("ДОСТУП К WOOWZCORE JAVA РАЗРЕШЁН", "GMM_Maze_Seed", ScreenW * 0.5, ScreenH * 0.46, Color(15, 15, 20, 240 * Fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end

            if T > 0.55 then
                -- ФИНАЛЬНЫЙ ТЕКСТ: WoowzCore Java. Терминальный стиль сохранён
                -- (строки выводятся по очереди, как в консоли), цвета тёмные -
                -- они рисуются поверх белой заливки оверлея.
                local Lines = {
                    "> WOOWZCORE JAVA v0.2.7 // BOOTLEG INIT",
                    "> JVM: HotSpot 64-Bit Server VM",
                    "> HEAP: 640К ДОСТАТОЧНО   |   GC: СОН ЗАВЕРШЁН",
                    "> CLASSPATH: i_will_never_see_it_again",
                    "> EXCEPTION IN THREAD main: ВЫХОД НАЙДЕН",
                    "> System.out.println(ДОБРО ПОЖАЛОВАТЬ ОБРАТНО);",
                }
                -- 6 строк при шаге 0.09 успевают появиться ровно к T = 1
                local Shown = math.min(#Lines, math.floor((T - 0.55) / 0.09) + 1)
                for i = 1, Shown do
                    draw.SimpleText(Lines[i], "GMM_Maze_SeedSub", ScreenW * 0.5, ScreenH * 0.56 + (i - 1) * 20, Color(40, 40, 45, 220 * Fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
                end

                -- в одиночной игре после оверлея следует кик в меню: предупреждаем
                -- заранее, чтобы разрыв соединения не выглядел ошибкой
                if game.SinglePlayer() then
                    draw.SimpleText("СОЕДИНЕНИЕ БУДЕТ РАЗОРВАНО - WoowzCore Java запущен",
                            "GMM_Maze_SeedSub", ScreenW * 0.5, ScreenH * 0.56 + #Lines * 20 + 16,
                            Color(150, 30, 30, 235 * Fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
                else
                    draw.SimpleText("ЛАБИРИНТ ПЕРЕРОДИТСЯ С НОВЫМ СИДОМ - УПРАВЛЕНИЕ ВЕРНЁТСЯ",
                            "GMM_Maze_SeedSub", ScreenW * 0.5, ScreenH * 0.56 + #Lines * 20 + 16,
                            Color(40, 40, 45, 225 * Fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
                end
            end
        end

        -- ----------------------------------------------------------------------
        -- Радар/компас: стрелка на ближайший несобранный артефакт (с учётом тора).
        -- Когда все детали собраны - указывает на Ворота. Развёртка + пульс-блип.
        -- ----------------------------------------------------------------------
        local RadarPoly = { { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 } }

        local DrawRadar = function(Now)
            local M = GMM.Maze.Current
            if not M then return end

            -- радар проявляется плавно: невидим до 30% глючности, полный к 50%
            local GF = GMM.Maze.Intensity
            local RA = math.Clamp((GF - 0.30) / 0.20, 0, 1)
            if RA <= 0 then return end
            local SetC = function(r, g, b, a) surface.SetDrawColor(r, g, b, a * RA) end

            local SpanX, SpanY = M.W * CellSize, M.H * CellSize
            local TDX, TDY, BestD = nil, nil, nil
            local Taken = 0
            for i = 1, #M.Parts do
                if PartsTaken[i] then
                    Taken = Taken + 1
                else
                    local P  = M.Parts[i]
                    local DX = P.X - ViewX
                    local DY = P.Y - ViewY
                    DX = DX - SpanX * math.Round(DX / SpanX)
                    DY = DY - SpanY * math.Round(DY / SpanY)
                    local D = math.sqrt(DX * DX + DY * DY)
                    if not BestD or D < BestD then BestD, TDX, TDY = D, DX, DY end
                end
            end

            local IsGate = false
            if Taken == #M.Parts then
                IsGate = true
                local DX = M.Gate.X - ViewX
                local DY = M.Gate.Y - ViewY
                DX = DX - SpanX * math.Round(DX / SpanX)
                DY = DY - SpanY * math.Round(DY / SpanY)
                BestD, TDX, TDY = math.sqrt(DX * DX + DY * DY), DX, DY
            end
            if not TDX then return end

            local R  = 46
            local CX = ScreenW - R - 34
            local CY = R + 44

            -- фон-круг + кольцо
            SetC(8, 6, 12, 205)
            for i = 1, CircleSteps do
                RadarPoly[1].x = CX
                RadarPoly[1].y = CY
                RadarPoly[2].x = CX + CircleCos[i] * R
                RadarPoly[2].y = CY + CircleSin[i] * R
                RadarPoly[3].x = CX + CircleCos[i + 1] * R
                RadarPoly[3].y = CY + CircleSin[i + 1] * R
                surface.DrawPoly(RadarPoly)
            end
            SetC(150, 120, 90, 150)
            DrawCircleLines(CX, CY, R)

            -- деления по сторонам
            SetC(120, 100, 80, 120)
            for k = 0, 3 do
                local A = k * math.pi * 0.5
                surface.DrawLine(CX + math.cos(A) * (R - 5), CY + math.sin(A) * (R - 5), CX + math.cos(A) * R, CY + math.sin(A) * R)
            end

            -- развёртка
            local Sweep = (Now * 1.4) % PiTwo
            SetC(200, 160, 90, 55)
            surface.DrawLine(CX, CY, CX + math.cos(Sweep) * R, CY + math.sin(Sweep) * R)

            -- направление на цель относительно взгляда (вперёд = вверх)
            local Fwd = TDX * ViewCos + TDY * ViewSin
            local Rgt = TDX * ViewSin - TDY * ViewCos
            local Bearing = math.atan2(Rgt, Fwd)
            local Jit = 0
            if GF > 0.5 then Jit = math.random(-3, 3) * GF end
            local NX = CX + math.sin(Bearing) * (R - 10) + Jit
            local NY = CY - math.cos(Bearing) * (R - 10) + Jit

            local CR, CG, CB
            if IsGate then CR, CG, CB = 255, 215, 120 else CR, CG, CB = 235, 170, 80 end

            -- стрелка + наконечник
            SetC(CR, CG, CB, 220)
            surface.DrawLine(CX, CY, NX, NY)
            local HA = math.atan2(NY - CY, NX - CX)
            RadarPoly[1].x = NX
            RadarPoly[1].y = NY
            RadarPoly[2].x = NX - math.cos(HA - 0.4) * 8
            RadarPoly[2].y = NY - math.sin(HA - 0.4) * 8
            RadarPoly[3].x = NX - math.cos(HA + 0.4) * 8
            RadarPoly[3].y = NY - math.sin(HA + 0.4) * 8
            surface.DrawPoly(RadarPoly)

            -- блип цели: ярче, когда развёртка проходит рядом
            local NeedleAng = math.atan2(NY - CY, NX - CX)
            local Diff = (Sweep - NeedleAng) % PiTwo
            if Diff > math.pi then Diff = PiTwo - Diff end
            local Blip  = (Diff < 0.35) and 1 or 0.45
            local Pulse = 0.6 + 0.4 * math.sin(Now * 3)
            SetC(CR, CG, CB, 255 * Blip * Pulse)
            surface.DrawRect(NX - 3, NY - 3, 6, 6)

            -- подпись + дистанция в клетках
            local Label = IsGate and "ВОРОТА" or "АРТЕФАКТ"
            if GF > 0.6 and math.random() < 0.1 then Label = CorruptText(Label, 40) end
            draw.SimpleText(Label, "GMM_Maze_SeedSub", CX, CY - R - 8, Color(CR, CG, CB, 210 * RA), TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
            local CellsAway = math.max(1, math.floor(BestD / CellSize + 0.5))
            draw.SimpleText(CellsAway .. " КЛ", "GMM_Maze_SeedSub", CX, CY + R + 6, Color(190, 170, 140, 190 * RA), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

            -- центральная точка (игрок)
            SetC(230, 230, 235, 200)
            surface.DrawRect(CX - 2, CY - 2, 4, 4)
        end

        local DrawSeedHUD = function(Now)
            local SeedText = "СИД: " .. string.format("%08d", GMM.Maze.Seed)
            if Hash(math.floor(Now * 1.2), 7) > 0.86 then
                SeedText = CorruptText(SeedText, 30)
            end
            draw.SimpleText(SeedText, "GMM_Maze_Seed", 27, 21, Color(255, 40, 40, 130), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            draw.SimpleText(SeedText, "GMM_Maze_Seed", 24, 20, Color(228, 228, 235, 220), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            local M = GMM.Maze.Current
            local SubText = "УЗЛОВ: " .. #M.Links .. " // РАЗМЕР: " .. M.W .. "X" .. M.H
            draw.SimpleText(SubText, "GMM_Maze_SeedSub", 24, 52, Color(170, 170, 180, 140), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        end

        -- 3D-сцена (её крутим/зумим при смерти через framebuffer)
        -- большие красные кресты на полу в точках спавна игрока
        GMM.Maze.DrawSpawnMarks = function()
            local M = GMM.Maze.Current
            if not M then return end
            local CosV, SinV, HalfW = ViewCos, ViewSin, ScreenW * 0.5
            local Z = MazeZ + 1
            local L, Wd = 36, 10
            -- ОДИН крест - стартовый спавн (Spawns[1]), где появляются все игроки
            for i = 1, 1 do
                local Sp = M.Spawns[i]
                local SX, SY = Sp[1], Sp[2]
                local ax, ay = ProjectPoint(SX - L, SY - Wd, Z, CosV, SinV, HalfW)
                local bx, by = ProjectPoint(SX + L, SY - Wd, Z, CosV, SinV, HalfW)
                local cx, cy = ProjectPoint(SX + L, SY + Wd, Z, CosV, SinV, HalfW)
                local dx, dy = ProjectPoint(SX - L, SY + Wd, Z, CosV, SinV, HalfW)
                if ax and bx and cx and dx then
                    PolyVerts[1].x = ax PolyVerts[1].y = ay
                    PolyVerts[2].x = bx PolyVerts[2].y = by
                    PolyVerts[3].x = cx PolyVerts[3].y = cy
                    PolyVerts[4].x = dx PolyVerts[4].y = dy
                    surface.SetDrawColor(215, 22, 22, 215)
                    surface.DrawPoly(PolyVerts)
                end
                ax, ay = ProjectPoint(SX - Wd, SY - L, Z, CosV, SinV, HalfW)
                bx, by = ProjectPoint(SX + Wd, SY - L, Z, CosV, SinV, HalfW)
                cx, cy = ProjectPoint(SX + Wd, SY + L, Z, CosV, SinV, HalfW)
                dx, dy = ProjectPoint(SX - Wd, SY + L, Z, CosV, SinV, HalfW)
                if ax and bx and cx and dx then
                    PolyVerts[1].x = ax PolyVerts[1].y = ay
                    PolyVerts[2].x = bx PolyVerts[2].y = by
                    PolyVerts[3].x = cx PolyVerts[3].y = cy
                    PolyVerts[4].x = dx PolyVerts[4].y = dy
                    surface.SetDrawColor(215, 22, 22, 215)
                    surface.DrawPoly(PolyVerts)
                end
            end
        end

        -- ----------------------------------------------------------------------
        -- СБРОС 2D-СОСТОЯНИЯ ПОВЕРХНОСТИ - фикс пропадающей миникарты
        -- ----------------------------------------------------------------------
        -- ПРИЧИНА БАГА (найдена по коду, ошибок в консоли не даёт):
        --   DrawSprite() делает surface.SetMaterial(Spr) и НЕ возвращает белый
        --   материал обратно. Дальше по кадру ВСЕ surface.DrawPoly / DrawRect /
        --   DrawLine (дым, галлюцинации, DrawGlobal, DrawPostFX и главное -
        --   DrawMinimap/DrawRadar) рисуются ТЕКСТУРОЙ ПОСЛЕДНЕГО СПРАЙТА.
        --   Отсюда ровно два заявленных симптома:
        --     * «серый треугольник» на миникарте - это фоновый веер MapPoly
        --       (3 вершины) и маркеры сущностей, растянутые чужой текстурой;
        --     * миникарта ПРОПАДАЕТ ЦЕЛИКОМ - если последний спрайт в кадре
        --       оказался почти прозрачным (Fade/Alpha ~0, мигание глитч-таблетки)
        --       или если это DeathMat (render target смерти), полигоны просто
        --       невидимы. Симптом плавающий, потому что зависит от того,
        --       КАКОЙ спрайт отрисовался последним в этом кадре.
        -- ЛЕЧЕНИЕ: единая точка сброса на границах проходов (см. DrawScene).
        -- Helper объявлен в do-блоке и хранится в GMM.Maze.* - новых
        -- верхнеуровневых local в клиентском IIFE не появляется (лимит 200).
        -- ----------------------------------------------------------------------
        do
            -- БЕЗОПАСНАЯ ВЕРСИЯ. Правила, по которым она не может ничего сломать:
            --   1. НЕ создаём материал через CreateMaterial: рантайм-материал с
            --      непрогрузившимся $basetexture рисует ПУСТОТУ (а не мадженту),
            --      и тогда исчезает всё, что рисуется полигонами - миникарта
            --      целиком. Именно это и произошло в прошлой версии.
            --   2. Биндим только то, что ПРОВЕРЕНО: Material("vgui/white") после
            --      IsError(), и/или surface.GetTextureID("vgui/white") >= 0.
            --   3. Если ничего не доступно - НЕ биндим вообще ничего, то есть
            --      оставляем состояние движка по умолчанию (ровно как было в
            --      оригинале, миникарта при этом рисуется).
            --   4. Все потенциально опасные вызовы под pcall: функция не может
            --      бросить исключение и утянуть за собой весь HUD.
            --   5. Порядок: сначала SetMaterial, ПОТОМ SetTexture - завершаем на
            --      канонической белой текстуре (тот самый дефолт surface.Draw*).
            GMM.Maze.ResetSurfaceState = function()
                -- аварийный выключатель: gmm_maze_resetmat 0 полностью отключает
                -- сброс материала (поведение ровно как в оригинале). Нужен, чтобы
                -- за одну команду проверить, не сброс ли виноват в пропадании
                -- миникарты, вместо гадания по логам.
                if GMM.Maze.ResetDisabled == true then return end

                local St = GMM.Maze.__SurfReset
                if St == nil then
                    St = { Mode = "none", Tex = -1, Mat = nil }

                    -- ПЕРВИЧНЫЙ И ЕДИНСТВЕННО ПРАВИЛЬНЫЙ ПУТЬ: draw.NoTexture().
                    -- Это ШТАТНАЯ функция GMod, которая привязывает дефолтную белую
                    -- текстуру движка - ту же, что используют draw.RoundedBox и весь
                    -- VGUI. Она ничего не создаёт в рантайме и не может «не
                    -- прогрузиться», в отличие от CreateMaterial / Material, которыми
                    -- я в прошлой версии убил миникарту (рантайм-материал с
                    -- непрогрузившимся $basetexture рисует пустоту без ошибок).
                    if draw ~= nil and draw.NoTexture ~= nil then
                        St.Mode = "draw.NoTexture"
                    else
                        -- запасные пути - только если draw.NoTexture вдруг нет
                        local OkT, Tex = pcall(surface.GetTextureID, "vgui/white")
                        if OkT and type(Tex) == "number" and Tex >= 0 then
                            St.Tex = Tex
                            St.Mode = "surface.SetTexture"
                        else
                            local OkM, Mat = pcall(Material, "vgui/white")
                            if OkM and Mat ~= nil then
                                local OkE, IsErr = pcall(function() return Mat:IsError() end)
                                if OkE and IsErr == false then
                                    St.Mat = Mat
                                    St.Mode = "surface.SetMaterial"
                                end
                            end
                        end
                    end

                    GMM.Maze.__SurfReset = St
                    if St.Mode == "none" then
                        print("[GMM] [MAZE] WARNING: NO WAY TO RESTORE WHITE TEXTURE - "
                                .. "MATERIAL RESET DISABLED; ORIGINAL BEHAVIOUR RESTORED.")
                    end
                end

                -- снимаем POINT-фильтр спрайтов, если он был запушен:
                -- по флагу, поэтому повторных pop-ов не бывает и стек не течёт
                if GMM.Maze.__PointFilterOn == true then
                    GMM.Maze.__PointFilterOn = false
                    pcall(render.PopFilterMin)
                    pcall(render.PopFilterMag)
                end

                render.SetColorModulation(1, 1, 1)
                render.SetBlend(1)
                surface.SetDrawColor(255, 255, 255, 255)

                -- ==============================================================
                -- ФИНАЛЬНЫЙ ДИАГНОЗ МИНИКАРТЫ (подтверждён визуальным тестом):
                --   A surface.DrawRect  -> ВИДЕН
                --   C surface.DrawLine  -> ВИДЕН
                --   B surface.DrawPoly  -> НЕ ВИДЕН
                -- А DrawPoly в миникарте - это ВСЁ: веер круга, ячейки, стены,
                -- граница тора, порталы, Ворота, детали, стрелка игрока и радар.
                -- Причина: surface.DrawPoly рисует только если привязан МАТЕРИАЛ
                -- (surface.SetMaterial); привязанная ТЕКСТУРА (surface.SetTexture,
                -- а именно её ставит draw.NoTexture) для DrawPoly не годится.
                -- В оригинале материал случайно оставался от DrawSprite - поэтому
                -- миникарта то рисовалась текстурой спрайта («серый треугольник»),
                -- то пропадала вовсе (прозрачный спрайт). Мой сброс через
                -- draw.NoTexture убрал и этот случайный материал -> DrawPoly
                -- перестал рисовать всегда.
                -- ЛЕЧЕНИЕ: привязываем НАСТОЯЩИЙ белый материал, приготовленный
                -- ЗАРАНЕЕ, на этапе загрузки (см. блок ниже).
                -- ==============================================================
                -- страховка поверх материала: culling отключён и на уровне
                -- render-state, чтобы DrawPoly рисовал полигоны с ЛЮБЫМ обходом
                if MATERIAL_CULLMODE_NONE ~= nil then pcall(render.CullMode, MATERIAL_CULLMODE_NONE) end

                local WM = GMM.Maze.__WhiteMat
                if WM ~= nil then
                    surface.SetMaterial(WM)
                    St.Mode = "surface.SetMaterial(white)"
                elseif St.Mode == "draw.NoTexture" then
                    pcall(draw.NoTexture)
                elseif St.Mode == "surface.SetTexture" then
                    pcall(surface.SetTexture, St.Tex)
                elseif St.Mode == "surface.SetMaterial" then
                    pcall(surface.SetMaterial, St.Mat)
                end
            end

            -- ------------------------------------------------------------------
            -- БЕЛЫЙ МАТЕРИАЛ ГОТОВИТСЯ ОДИН РАЗ И НА ЭТАПЕ ЗАГРУЗКИ ФАЙЛА.
            -- Это принципиально: CreateMaterial/Material, вызванные ВНУТРИ
            -- render-хука, могут вернуть нерабочий материал (именно так
            -- миникарта пропала в первый раз). Здесь мы ещё не в кадре.
            -- Кандидаты перебираются по порядку, каждый проверяется на IsError,
            -- поэтому берётся только реально работающий.
            -- ------------------------------------------------------------------
            (function()  -- собственное замыкание: у него СВОЙ счётчик локалов (лимит 200 на функцию)
                -- ==========================================================
                -- ГЛАВНЫЙ ФИКС МИНИКАРТЫ: $nocull 1.
                -- surface.DrawPoly строит triangle-fan, а материал без $nocull
                -- ОТСЕКАЕТ задние грани. Половина полигонов миникарты имеет
                -- обратный обход (ToMap делает sy = -(...), то есть зеркалит
                -- мир по Y; MapLine даёт cross = -L), поэтому они молча не
                -- рисовались: ячейки, стены, стрелка игрока, часть маркеров.
                -- Веер круга при этом виден - у него обход положительный.
                -- Создаём материал ЗДЕСЬ, на этапе загрузки файла (не внутри
                -- render-хука, где CreateMaterial может вернуть нерабочий).
                -- ==========================================================
                local OkN, MatN = pcall(CreateMaterial, "GMM_Maze_WhiteNoCull", "UnlitGeneric", {
                    ["$basetexture"] = "vgui/white",
                    ["$vertexcolor"] = "1",
                    ["$vertexalpha"] = "1",
                    ["$nocull"]      = "1",
                })
                if OkN and MatN ~= nil then
                    local OkE0, IsErr0 = pcall(function() return MatN:IsError() end)
                    if OkE0 and IsErr0 == false then
                        -- проверяем, что материал ДЕЙСТВИТЕЛЬНО уважает vertex color:
                        -- если $vertexcolor не проставился, surface.SetDrawColor
                        -- игнорируется и весь кадр становится белым
                        local VC0 = nil
                        pcall(function() VC0 = MatN:GetKeyValue("$vertexcolor") end)
                        GMM.Maze.__WhiteMat = MatN
                        GMM.Maze.__WhiteHow = "CreateMaterial(GMM_Maze_WhiteNoCull, $nocull 1, $vertexcolor=" .. tostring(VC0) .. ")"
                        if VC0 == nil then
                            print("[GMM] [MAZE] WARNING: WHITE MATERIAL HAS NO $VERTEXCOLOR - SETDRAWCOLOR IGNORED, EVERYTHING DRAWS WHITE. THIS IS THE COLOR LOSS SYMPTOM.")
                        end
                    end
                end

                local Cands = { "vgui/white", "models/debug/debugwhite", "color/white", "engine/writez" }
                for i = 1, (GMM.Maze.__WhiteMat == nil and #Cands or 0) do
                    local OkM, Mat = pcall(Material, Cands[i])
                    if OkM and Mat ~= nil then
                        local OkE, IsErr = pcall(function() return Mat:IsError() end)
                        if OkE and IsErr == false then
                            local VC = nil
                            pcall(function() VC = Mat:GetKeyValue("$vertexcolor") end)
                            if VC ~= nil then
                                GMM.Maze.__WhiteMat = Mat
                                GMM.Maze.__WhiteHow = "Material(\"" .. Cands[i] .. "\", $vertexcolor=" .. tostring(VC) .. ")"
                                break
                            end
                        end
                    end
                end

                if GMM.Maze.__WhiteMat == nil then
                    -- запасной путь: свой UnlitGeneric на существующей белой текстуре
                    local OkC, Mat = pcall(CreateMaterial, "GMM_Maze_WhitePoly", "UnlitGeneric", {
                        ["$basetexture"] = "vgui/white",
                        ["$vertexcolor"] = "1",
                        ["$vertexalpha"] = "1",
                    })
                    if OkC and Mat ~= nil then
                        local OkE2, IsErr2 = pcall(function() return Mat:IsError() end)
                        if OkE2 and IsErr2 == false then
                            GMM.Maze.__WhiteMat = Mat
                            GMM.Maze.__WhiteHow = "CreateMaterial(GMM_Maze_WhitePoly)"
                        end
                    end
                end

                if GMM.Maze.__WhiteMat == nil then
                    GMM.Maze.__WhiteHow = "НЕТ (остался draw.NoTexture - surface.DrawPoly рисовать не будет)"
                end

                -- сразу видно в консоли при загрузке, какой путь выбран
                print("[GMM] [MAZE] WHITE MATERIAL FOR SURFACE.DRAWPOLY: " .. tostring(GMM.Maze.__WhiteHow))
                GMM.Maze.__SurfReset = GMM.Maze.__SurfReset or { Mode = "pending", Tex = -1, Mat = GMM.Maze.__WhiteMat }
                GMM.Maze.__SurfReset.Mat = GMM.Maze.__WhiteMat
            end)()

            -- ------------------------------------------------------------------
            -- ПОЭТАПНАЯ ИЗОЛЯЦИЯ ПРОХОДОВ ОТРИСОВКИ
            -- ------------------------------------------------------------------
            -- ГЛАВНАЯ ПРИЧИНА «МИНИКАРТА ПРОПАДАЕТ БЕЗ ОШИБОК»:
            --   GMM.Maze.Draw = DrawScene() + DrawHUD() вызывался ОДНИМ pcall
            --   из хука (SafeRun). Любое исключение внутри DrawScene (чаще всего
            --   в спрайте: материал, UV, DepthArr) обрывало всю функцию ->
            --   DrawHUD не выполнялся ВООБЩЕ, то есть миникарта, радар, сид,
            --   детали, здоровье и подсказки исчезали разом. При этом SafeRun
            --   печатал ошибку только ПЕРВЫЙ раз для каждого уникального текста
            --   (HookErrors[Err]), поэтому дальше пропадание шло ПОЛНОСТЬЮ
            --   МОЛЧА - ровно симптом «иногда, при рендере спрайтов, без ошибок».
            -- ЛЕЧЕНИЕ: каждый проход рисуется в собственном pcall. Падение
            -- спрайтов больше не отменяет ни модели, ни миникарту, ни HUD.
            -- Лог ограничен по частоте (не чаще раза в 2 с на проход), но НЕ
            -- замолкает навсегда: последнее состояние всегда доступно в
            -- GMM.Maze.StageError[имя прохода].
            -- ------------------------------------------------------------------
            GMM.Maze.StageError = GMM.Maze.StageError or {}
            GMM.Maze.StageErrorAt = GMM.Maze.StageErrorAt or {}

            -- ==============================================================
            -- ПАЛИТРА ГИГАНТСКОГО ЛАБИРИНТА 128x128 (M.Big == true)
            -- ==============================================================
            -- Обычный лабиринт НЕ трогается: функция возвращает цвет как есть.
            --   пол     -> тёмно-серая шахматка, причём «светлая» плитка КРАСНАЯ
            --   стены   -> темнее обычных
            --   потолок -> чисто тёмно-красный
            -- Яркость оригинала сохраняется как множитель L, поэтому градиент
            -- глубины, мерцание и глитч-эффекты продолжают работать как раньше.
            -- Плитка пола определяется по Sq (1.0 / 0.45), а НЕ по яркости:
            -- яркость меняется с расстоянием, и красные плитки мигали бы серым.
            -- ==============================================================
            GMM.Maze.Pal = function(R, G, B, Kind, Param, Param2)
                local M = GMM.Maze.Current
                if M == nil or M.Big ~= true then return R, G, B end
                local L = (R * 0.30 + G * 0.59 + B * 0.11) / 255
                -- ПОТОЛОК: белые линии-швы и красные плитки (два оттенка по
                -- шахматке), а не сплошная красно-красная заливка.
                if Kind == "ceil" then
                    if Param == true then
                        local V = 238 + 17 * L
                        if V > 255 then V = 255 end
                        local V2 = V + 4
                        if V2 > 255 then V2 = 255 end
                        return V, V, V2
                    end
                    if Param2 ~= nil and Param2 > 0.7 then
                        return math.min(255, 196 + 46 * L), math.min(255, 32 + 12 * L), math.min(255, 38 + 14 * L)
                    end
                    return math.min(255, 118 + 30 * L), math.min(255, 20 + 8 * L), math.min(255, 24 + 10 * L)
                    -- СТЕНЫ: темнее обычных, но НЕ чёрные - силуэт коридора обязан
                    -- читаться. Оставляем долю исходного цвета (0.62), чтобы градиент
                    -- глубины и глитч-переливы продолжали работать.
                elseif Kind == "wall" then
                    return R * 0.62 + 40, G * 0.62 + 40, B * 0.66 + 48
                end
                -- ПОЛ: шахматка, «светлая» плитка ЯРКО-КРАСНАЯ, «тёмная» - тёмно-серая.
                -- Обе заметно светлее прошлой версии (раньше в лабиринте было
                -- невозможно ничего разглядеть).
                if Param ~= nil and Param > 0.7 then
                    return 206 + 44 * L, 40 + 12 * L, 44 + 12 * L
                end
                return 92 + 22 * L, 94 + 22 * L, 104 + 24 * L
            end

            GMM.Maze.SafeStage = function(Name, Fn, A, B)
                local Ok, Err = pcall(Fn, A, B)
                if Ok then
                    -- Проход отработал штатно, но мог оставить после себя ЧУЖОЙ
                    -- материал: draw.SimpleText привязывает атлас шрифта, DrawSprite
                    -- - материал спрайта, death-проход - render target. Убираем за
                    -- собой, чтобы СЛЕДУЮЩИЙ проход не рисовал чужой текстурой
                    -- (именно так health/глючность/детали «съедали» радар и подсказки).
                    GMM.Maze.ResetSurfaceState()
                    return true
                end

                local Msg = tostring(Err)
                GMM.Maze.StageError[Name] = Msg

                local NowT = RealTime()
                local Last = GMM.Maze.StageErrorAt[Name] or 0
                if NowT - Last >= 2 then
                    GMM.Maze.StageErrorAt[Name] = NowT
                    print("[GMM] [ERROR] FAILED stage [" .. Name .. "]: " .. Msg .. "!")
                end

                -- проход упал на середине -> состояние поверхности могло остаться
                -- грязным (привязанный материал спрайта, blend, colormod)
                GMM.Maze.ResetSurfaceState()
                return false
            end
        end

        -- ======================================================================
        -- ТАЙМЕР НА МЕРЦАЮЩИХ ВОРОТАХ (тех, что случайно открываются/закрываются)
        -- ======================================================================
        -- Формула состояния - ТОЧНО та же, что в GMM.Maze.UpdateFlicker:
        --     cyc   = (CurTime() + F.Phase) % F.Period
        --     solid = cyc < F.Period * F.Duty        (solid = ворота ЗАКРЫТЫ)
        -- Поэтому надпись всегда согласована с реальным состоянием грани и на
        -- сервере, и на клиенте: всё детерминированно по CurTime, сеть не нужна.
        -- Проекция - та же sin-формула, что у стен и спрайтов, иначе подпись
        -- уезжала бы относительно самой грани.
        -- ======================================================================
        GMM.Maze.DrawFlickerTimers = function(Now)
            local M = GMM.Maze.Current
            if not M or not M.Flicker or #M.Flicker == 0 then return end
            if LastFov == 0 then return end

            local T     = CurTime()
            local SpanX = M.W * CellSize
            local SpanY = M.H * CellSize
            local Shown = 0

            for i = 1, #M.Flicker do
                local F = M.Flicker[i]
                local V = DirVec[F.D]
                -- центр грани: середина клетки + полклетки в сторону грани
                local WX = F.X * CellSize + CellSize * 0.5 + V.x * CellSize * 0.5
                local WY = F.Y * CellSize + CellSize * 0.5 + V.y * CellSize * 0.5

                -- ближайший образ тора, как у миникарты и спрайтов
                local dx = WX - ViewX
                local dy = WY - ViewY
                dx = dx - SpanX * math.Round(dx / SpanX)
                dy = dy - SpanY * math.Round(dy / SpanY)

                local Dist = math.sqrt(dx * dx + dy * dy)
                if Dist > 8 and Dist < TraceDistance then
                    local Fwd = dx * ViewCos + dy * ViewSin
                    if Fwd > 24 then
                        local Perp = dx * ViewSin - dy * ViewCos
                        local SX = ScreenW * 0.5 + (Perp / Dist) * FocalPixels
                        -- подпись висит на 60% потолка своей клетки: в залах выше
                        local LabelCeil = GMM.Maze.RoomCeilingHeight(M, WX, WY)
                        local SY = HorizonY - ((LabelCeil * 0.60 - ViewEyeHeight) / Dist) * FocalPixels
                        if SX > -120 and SX < ScreenW + 120 and SY > 0 and SY < ScreenH then
                            -- не подписываем сквозь стены
                            if GMM.Maze.CastRay(M, ViewX, ViewY, dx / Dist, dy / Dist, nil, true) >= Dist - 16 then
                                -- состояние и остаток берём ПРЯМО из расписания
                                -- UpdateFlicker (F.Solid / F.NextT), поэтому надпись
                                -- не может разойтись с реальной стенкой: источник
                                -- истины один и тот же
                                local Solid = (F.Solid == true)
                                local LeftT = math.max(0, (F.NextT or T) - T)
                                local Txt, Col
                                if Solid then
                                    Txt = "ЗАКРЫТО " .. string.format("%.1f", LeftT)
                                    Col = Color(255, 120, 110, 235)
                                else
                                    Txt = "ОТКРЫТО " .. string.format("%.1f", LeftT)
                                    Col = Color(140, 255, 170, 235)
                                end
                                -- подложка, чтобы текст читался на любой стене
                                surface.SetDrawColor(8, 8, 12, 170)
                                surface.DrawRect(SX - 66, SY - 11, 132, 22)
                                draw.SimpleText(Txt, "GMM_Maze_SeedSub", SX, SY, Col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                                Shown = Shown + 1
                                -- не больше 6 подписей за кадр: каждая требует CastRay
                                if Shown >= 6 then break end
                            end
                        end
                    end
                end
            end

            -- после draw.SimpleText привязан атлас шрифта: возвращаем белую
            -- текстуру, иначе следующие DrawPoly рисовались бы глифами
            GMM.Maze.ResetSurfaceState()
        end

        -- ======================================================================
        -- ПОЛНАЯ КАРТА ПО КЛАВИШЕ M
        -- ======================================================================
        -- Почему через RENDER TARGET, а не рисуя клетки каждый кадр:
        -- в гигантском лабиринте 128x128 это 16384 клетки и до 65 тысяч линий
        -- стен. Рисовать их каждый кадр невозможно. Поэтому статичная геометрия
        -- (стены + подсветка комнат) строится В ОДИН ПРОХОД в render target при
        -- открытии карты, а дальше каждый кадр выводится один квад + живые
        -- метки (игрок, сущности, порталы, Ворота, детали).
        -- Перестройка нужна только при смене сида или разрешения экрана.
        -- ======================================================================
        -- вершины стрелки игрока для ПОЛНОЙ карты: отдельная таблица в GMM.Maze
        -- (MapPoly занят миникартой, а общий буфер дал бы гонку двух проходов).
        -- Полем, а не local: не тратим слот в клиентском IIFE (лимит 200).
        GMM.Maze.__FullMapTri = {
            { x = 0, y = 0, u = 0, v = 0 },
            { x = 0, y = 0, u = 0, v = 0 },
            { x = 0, y = 0, u = 0, v = 0 },
        }

        GMM.Maze.FullMapOpen = false
        -- false = только ИЗУЧЕННЫЕ области (как миникарта) - значение по
        --         умолчанию; RT перестраивается не чаще раза в секунду по мере
        --         изучения, поэтому рост карты не дёргает кадр
        -- true  = показать ВЕСЬ лабиринт, включая неизученные стены
        GMM.Maze.FullMapRevealAll = false
        -- прозрачность слоя карты: 255 = непрозрачная, 0 = невидимая.
        -- Фон render target при этом ещё и сам cleared с альфой 150, поэтому
        -- пустые области просвечивают сильнее, чем стены и пол.
        GMM.Maze.FullMapAlpha = 205

        do
            hook.Add("Think", "gmm_Maze_FullMapKey", function()
                if not GMM.Maze.Current then return end
                if GMM.Limbo and GMM.Limbo.Restricted then return end
                if input == nil or input.IsKeyDown == nil or KEY_M == nil then return end
                -- переключение по НАЖАТИЮ (не по удержанию), с защитой от дребезга
                if input.IsKeyDown(KEY_M) then
                    if GMM.Maze.__MapKeyWas ~= true then
                        GMM.Maze.__MapKeyWas = true
                        GMM.Maze.FullMapOpen = not GMM.Maze.FullMapOpen
                    end
                else
                    GMM.Maze.__MapKeyWas = false
                end
            end)
        end

        -- ======================================================================
        -- УПРАВЛЕНИЕ ОТНОСИТЕЛЬНО КАРТЫ, ПОКА ОНА ОТКРЫТА
        -- ======================================================================
        -- Карта north-up: мировой +X вправо на экране, мировой +Y вниз. Значит
        -- «вперёд» (W) должно двигать игрока ВВЕРХ по карте = -Y мира,
        -- «назад» (S) = +Y, «вправо» (D) = +X, «влево» (A) = -X - и это НЕ
        -- зависит от того, куда повёрнут взгляд.
        --
        -- Серверный Move-хук лабиринта переводит команду в мировую скорость так:
        --     VX = CosY * F + SinY * S
        --     VY = SinY * F - CosY * S
        -- Нам нужно VX = S_cmd и VY = -F_cmd. Решая систему относительно новых
        -- F' и S', получаем чистый поворот:
        --     F' =  CosY * S_cmd - SinY * F_cmd
        --     S' =  SinY * S_cmd + CosY * F_cmd
        -- Поворот сохраняет длину вектора (F'^2 + S'^2 == F^2 + S^2), поэтому
        -- скорость и спринт работают как обычно.
        --
        -- Делаем это в CreateMove: он выполняется на клиенте ДО отправки
        -- CUserCmd серверу, поэтому и клиентская предикция, и серверный Move
        -- видят одни и те же значения - рассинхрона и «резины» не будет.
        -- ======================================================================
        -- УПРАВЛЕНИЕ ПОД ОТКРЫТОЙ КАРТОЙ: ОБЫЧНОЕ, БЕЗ ПЕРЕМАПА.
        -- ======================================================================
        -- Раньше здесь был хук gmm_Maze_FullMapInput, который пересчитывал
        -- Forward/Side так, чтобы «вперёд» означало «вверх по карте». По
        -- требованию убран: управление игроком всегда штатное (куда смотришь,
        -- туда и идёшь), открытая карта на него больше не влияет.
        -- Хук обязательно СНЯМАТ явно - иначе он пережил бы перезагрузку
        -- аддона (bootstrap.lua чистит только хуки с префиксом gmm_, но
        -- оставшийся в таблице хук продолжал бы переписывать ввод).
        -- ======================================================================
        hook.Remove("CreateMove", "gmm_Maze_FullMapInput")

        GMM.Maze.BuildFullMapRT = function(M)
            local W, H = ScrW(), ScrH()
            local RTName  = "GMM_MazeFullMapRT_" .. W .. "x" .. H
            local MatName = "GMM_MazeFullMapMat_" .. W .. "x" .. H

            local RT = GetRenderTarget(RTName, W, H)
            if RT == nil then
                if GMM.Maze.__MapRTWarned ~= true then
                    GMM.Maze.__MapRTWarned = true
                    print("[GMM] [MAZE] GETRENDERTARGET RETURNED NIL - FULL MAP UNAVAILABLE")
                end
                return nil
            end

            -- материал создаётся по образцу рабочего DeathMat из этого же файла:
            -- UnlitGeneric + $basetexture на RT, плюс $vertexcolor/$vertexalpha
            -- (без них SetDrawColor игнорируется и кадр выходит белым) и $nocull
            -- $translucent ОБЯЗАТЕЛЕН, иначе альфа из SetDrawColor при блите
            -- игнорируется и карта остаётся полностью непрозрачной
            local Mat = CreateMaterial(MatName, "UnlitGeneric", {
                ["$basetexture"] = RTName,
                ["$vertexcolor"] = "1",
                ["$vertexalpha"] = "1",
                ["$translucent"] = "1",
                ["$nocull"]      = "1",
            })
            if Mat == nil or Mat:IsError() then
                if GMM.Maze.__MapMatWarned ~= true then
                    GMM.Maze.__MapMatWarned = true
                    print("[GMM] [MAZE] FULL MAP MATERIAL NOT CREATED - MAP UNAVAILABLE")
                end
                return nil
            end
            GMM.Maze.__MapMat = Mat

            -- вся карта вписывается в экран с полями
            local Margin = 70
            local Sc = math.min((W - Margin * 2) / (M.W * CellSize), (H - Margin * 2) / (M.H * CellSize))
            local OX = (W - M.W * CellSize * Sc) * 0.5
            local OY = (H - M.H * CellSize * Sc) * 0.5
            GMM.Maze.__MapXform = { Sc = Sc, OX = OX, OY = OY }

            local CS = CellSize * Sc
            render.PushRenderTarget(RT)
            -- фон карты полупрозрачный (альфа 150 вместо 255): стены и пол
            -- рисуются своей альфой 225-245, поэтому остаются читаемыми, а
            -- пустое место просвечивает лабиринтом. Если у render target нет
            -- альфа-канала, движок это просто проигнорирует - ничего не сломается.
            render.Clear(6, 7, 10, 150, true, true)
            GMM.Maze.ResetSurfaceState()

            -- ТА ЖЕ функция рендера, что и у миникарты, поэтому полная карта
            -- выглядит идентично: шахматка пола, стены той же толщины, подсветка
            -- мерцающих ворот по их состоянию и бирюзовая граница тора.
            -- Отличается только преобразование координат (north-up, без вращения
            -- и без заворачивания тора) и отсутствием обрезки по радиусу.
            --
            -- Подсветку комнат габаритными прямоугольниками убрали НАМЕРЕННО:
            -- у комнат-форм (кольцо, колонны, крест, диагональ) bbox сильно
            -- больше реально открытой площади, и на карте рисовались «фейковые
            -- залы», которых в лабиринте нет. Теперь пол каждой клетки рисуется
            -- честно, и залы видны как открытые области.
            GMM.Maze.__MapOpts.M         = M
            GMM.Maze.__MapOpts.ToMap     = function(wx, wy) return OX + wx * Sc, OY + wy * Sc, 0, 0 end
            GMM.Maze.__MapOpts.Explored  = Explored
            GMM.Maze.__MapOpts.RevealAll = (GMM.Maze.FullMapRevealAll == true)
            GMM.Maze.__MapOpts.ClipR     = nil
            -- толщина линий пропорциональна размеру клетки на экране, иначе на
            -- 128x128 (клетка ~7 px) двухпиксельная линия залила бы всё
            GMM.Maze.__MapOpts.LineW     = math.max(0.6, CS * 0.09)

            local T0 = SysTime()
            local Drawn = GMM.Maze.DrawMapCells(GMM.Maze.__MapOpts)
            local Ms = (SysTime() - T0) * 1000
            print(string.format("[GMM] [MAZE] MAP BUILT: CELLS %d, TIME %.0f MS (%dx%d, REVEALALL=%s)",
                    Drawn or 0, Ms, M.W, M.H, tostring(GMM.Maze.FullMapRevealAll == true)))

            render.PopRenderTarget()
            GMM.Maze.ResetSurfaceState()
            return RT
        end

        -- изучена ли клетка, в которой стоит мировая точка. Объявляется ОДИН раз
        -- при загрузке как поле GMM.Maze.* (захватывает Explored и CellSize как
        -- upvalue): объявлять её внутри DrawFullMap означало бы новое замыкание
        -- каждый кадр, а вызывать до определения - nil-глобал.
        GMM.Maze.ExploredAt = function(wx, wy)
            local MM = GMM.Maze.Current
            if MM == nil then return false end
            local cx = math.floor(wx / CellSize)
            local cy = math.floor(wy / CellSize)
            if cx < 0 or cy < 0 or cx >= MM.W or cy >= MM.H then return false end
            local Row = Explored[cy + 1]
            return Row ~= nil and (Row[cx + 1] or 0) > 0
        end
        GMM.Maze.DrawFullMap = function(Now)
            if GMM.Maze.FullMapOpen ~= true then return end
            local M = GMM.Maze.Current
            if not M then return end

            local W, H = ScrW(), ScrH()

            -- перестройка нужна при смене сида/разрешения, а в режиме
            -- «только изученные» - ещё и по мере изучения (не чаще раза в секунду)
            local NeedBuild = (GMM.Maze.__MapRT == nil)
                    or (GMM.Maze.__MapRTSeed ~= M.Seed)
                    or (GMM.Maze.__MapRTW ~= W) or (GMM.Maze.__MapRTH ~= H)
            if not NeedBuild and GMM.Maze.FullMapRevealAll ~= true then
                local ExplNow = 0
                for y = 1, M.H do
                    local Row = Explored[y]
                    if Row then
                        for x = 1, M.W do
                            if Row[x] > 0 then ExplNow = ExplNow + 1 end
                        end
                    end
                end
                if ExplNow ~= (GMM.Maze.__MapRTExpl or -1) and Now >= (GMM.Maze.__MapRTNext or 0) then
                    GMM.Maze.__MapRTExpl = ExplNow
                    GMM.Maze.__MapRTNext = Now + 1
                    NeedBuild = true
                end
            end

            if NeedBuild then
                GMM.Maze.__MapRT = GMM.Maze.BuildFullMapRT(M)
                GMM.Maze.__MapRTSeed = M.Seed
                GMM.Maze.__MapRTW, GMM.Maze.__MapRTH = W, H
            end

            local RT  = GMM.Maze.__MapRT
            local Mat = GMM.Maze.__MapMat
            local Xf  = GMM.Maze.__MapXform
            if RT == nil or Mat == nil or Xf == nil then return end

            local Sc, OX, OY = Xf.Sc, Xf.OX, Xf.OY

            GMM.Maze.ResetSurfaceState()
            -- затемнение под картой ослаблено (165 -> 70): лабиринт за картой
            -- должен просматриваться, а не тонуть в чёрном
            surface.SetDrawColor(0, 0, 0, 70)
            surface.DrawRect(0, 0, W, H)

            -- сам слой карты тоже полупрозрачный: FullMapAlpha можно менять
            -- на месте (255 = полностью непрозрачная, как было)
            local MapA = GMM.Maze.FullMapAlpha
            if type(MapA) ~= "number" then MapA = 205 end
            surface.SetDrawColor(255, 255, 255, MapA)
            surface.SetMaterial(Mat)
            surface.DrawTexturedRect(0, 0, W, H)
            GMM.Maze.ResetSurfaceState()

            -- ЖИВЫЕ МЕТКИ (дешёвые, рисуются каждый кадр поверх карты)
            -- порталы: ТА ЖЕ общая функция, что и на миникарте - цветные грани
            -- на стенах и линия связи. Прежние самодельные квадратики 5x5 px на
            -- карте 1920 px было невозможно разглядеть, поэтому и казалось,
            -- что порталов на карте нет вообще.
            GMM.Maze.__MapPOpts.M      = M
            GMM.Maze.__MapPOpts.ToMap  = function(wx, wy) return OX + wx * Sc, OY + wy * Sc, 0, 0 end
            GMM.Maze.__MapPOpts.ClipR  = nil
            GMM.Maze.__MapPOpts.LineW  = math.max(0.8, CellSize * Sc * 0.12)
            GMM.Maze.__MapPOpts.Now    = Now
            GMM.Maze.DrawMapPortals(GMM.Maze.__MapPOpts)
            GMM.Maze.ResetSurfaceState()

            -- ==============================================================
            -- МЕТКИ ТОЛЬКО НА ИЗУЧЕННОЙ ТЕРРИТОРИИ.
            -- БАГ: полная карта рисовала сущности, Ворота и детали БЕЗ проверки
            -- Explored, поэтому позиции всего содержимого лабиринта выдавались
            -- заранее - даже там, где игрок ни разу не был и где стены ещё не
            -- показаны (RevealAll = false). Миникарта Ворота и детали gating'ует
            -- по изученной клетке, здесь теперь то же правило.
            -- Пройденные порталы не трогаем: UsedLinks[i] ставится только когда
            -- игрок реально прошёл сквозь узел, то есть обе его клетки уже
            -- изучены по определению (и на миникарте они тоже «всегда видны»).
            -- ==============================================================
            -- сущности: ТЕ ЖЕ символы, что и на миникарте (общая функция),
            -- только размер и толщина линий масштабируются под клетку карты.
            -- CellPx считаем ЗДЕСЬ: CS из BuildFullMapRT - локал другой функции,
            -- и обращение к нему дало бы nil-глобал и ошибку каждый кадр.
            local CellPx = CellSize * Sc
            local SymS = math.max(3, CellPx * 0.30)
            local SymW = math.max(0.6, CellPx * 0.09)
            local EntShown = 0
            for _, E in pairs(RemoteEnts) do
                if GMM.Maze.ExploredAt(E.X, E.Y) then
                    local EX = OX + E.X * Sc
                    local EY = OY + E.Y * Sc
                    GMM.Maze.DrawEntSymbol(E.Type, EX, EY, SymW, SymS)
                    EntShown = EntShown + 1
                end
            end

            -- Ворота и детали - только если их клетка изучена
            if GMM.Maze.ExploredAt(M.Gate.X, M.Gate.Y) then
                surface.SetDrawColor(255, 210, 120, 245)
                surface.DrawRect(OX + M.Gate.X * Sc - 4, OY + M.Gate.Y * Sc - 4, 9, 9)
            end
            local PartsShown = 0
            for i = 1, #M.Parts do
                local P = M.Parts[i]
                if not PartsTaken[i] and GMM.Maze.ExploredAt(P.X, P.Y) then
                    surface.SetDrawColor(255, 230, 150, 235)
                    surface.DrawRect(OX + P.X * Sc - 2, OY + P.Y * Sc - 2, 5, 5)
                    PartsShown = PartsShown + 1
                end
            end
            GMM.Maze.__MapMarks = GMM.Maze.__MapMarks or {}
            GMM.Maze.__MapMarks.Ent = EntShown
            GMM.Maze.__MapMarks.Parts = PartsShown

            -- СПАВН: красный крестик на большой карте (как в мире и на миникарте).
            -- Точка старта известна всегда, поэтому Explored её не скрывает.
            local SpawnPtF = M.Spawns and M.Spawns[1]
            if SpawnPtF then
                local SpX, SpY = OX + SpawnPtF[1] * Sc, OY + SpawnPtF[2] * Sc
                local SpS = math.max(9, CellSize * Sc * 0.45)
                local SpO = math.max(2, math.floor(SpS * 0.28))
                surface.SetDrawColor(12, 3, 4, 240)
                for k = -SpO, SpO do
                    surface.DrawLine(SpX - SpS + k, SpY - SpS, SpX + SpS + k, SpY + SpS)
                    surface.DrawLine(SpX - SpS + k, SpY + SpS, SpX + SpS + k, SpY - SpS)
                end
                surface.SetDrawColor(238, 32, 36, 250)
                for k = -1, 1 do
                    surface.DrawLine(SpX - SpS + k, SpY - SpS, SpX + SpS + k, SpY + SpS)
                    surface.DrawLine(SpX - SpS + k, SpY + SpS, SpX + SpS + k, SpY - SpS)
                end
                surface.SetDrawColor(255, 220, 220, 245)
                surface.DrawRect(SpX - 2, SpY - 2, 5, 5)
                GMM.Maze.__MapMarks.Spawn = true
            end

            -- игрок: белый треугольник, повёрнут по направлению взгляда.
            -- По просьбе: метка дополнительно развёрнута на 180° относительно
            -- предыдущей версии (+pi к прежнему YA) и увеличена.
            local PX = OX + ViewX * Sc
            local PY = OY + ViewY * Sc
            local YA = -ViewYawRad
            local Tri = GMM.Maze.__FullMapTri
            -- тёмная окантовка: на светлых стенах белая метка больше не теряется
            Tri[1].x = PX + math.cos(YA) * 19;      Tri[1].y = PY - math.sin(YA) * 19
            Tri[2].x = PX + math.cos(YA + 2.5) * 15; Tri[2].y = PY - math.sin(YA + 2.5) * 15
            Tri[3].x = PX + math.cos(YA - 2.5) * 15; Tri[3].y = PY - math.sin(YA - 2.5) * 15
            surface.SetDrawColor(4, 5, 8, 220)
            surface.DrawPoly(Tri)
            Tri[1].x = PX + math.cos(YA) * 15;      Tri[1].y = PY - math.sin(YA) * 15
            Tri[2].x = PX + math.cos(YA + 2.5) * 12; Tri[2].y = PY - math.sin(YA + 2.5) * 12
            Tri[3].x = PX + math.cos(YA - 2.5) * 12; Tri[3].y = PY - math.sin(YA - 2.5) * 12
            local MePly = LocalPlayer()
            local MyTint = IsValid(MePly) and GMM.Maze.PlayerTint(MePly) or Color(255, 255, 255)
            surface.SetDrawColor(MyTint.r, MyTint.g, MyTint.b, 250)
            surface.DrawPoly(Tri)

            -- другие игроки: метки цветом игрока со своим направлением взгляда.
            -- Видны только на изученной территории, как и остальные метки.
            local AllSync = GMM.Maze.__PlayerSync or {}
            for _, OtherPly in ipairs(player.GetAll()) do
                if OtherPly ~= LocalPlayer() and IsValid(OtherPly) then
                    local Sync = AllSync[OtherPly:EntIndex()]
                    local Show = OtherPly:Alive()
                    if Sync ~= nil and Sync.Alive ~= nil then Show = Sync.Alive end
                    if Show then
                        local OP = OtherPly:GetPos()
                        local OXw = (Sync ~= nil and Sync.X) or OP.x
                        local OYw = (Sync ~= nil and Sync.Y) or OP.y
                        if GMM.Maze.ExploredAt(OXw, OYw) then
                            local OYA = -math.rad((Sync ~= nil and Sync.Yaw) or OtherPly:EyeAngles().y)
                            local OXP  = OX + OXw * Sc
                            local OYP  = OY + OYw * Sc
                            Tri[1].x = OXP + math.cos(OYA) * 11;      Tri[1].y = OYP - math.sin(OYA) * 11
                            Tri[2].x = OXP + math.cos(OYA + 2.5) * 8; Tri[2].y = OYP - math.sin(OYA + 2.5) * 8
                            Tri[3].x = OXP + math.cos(OYA - 2.5) * 8; Tri[3].y = OYP - math.sin(OYA - 2.5) * 8
                            local OTint = GMM.Maze.PlayerTint(OtherPly)
                            surface.SetDrawColor(OTint.r, OTint.g, OTint.b, 245)
                            surface.DrawPoly(Tri)
                        end
                    end
                end
            end

            local Marks = GMM.Maze.__MapMarks or {}
            draw.SimpleText("КАРТА ЛАБИРИНТА  -  " .. M.W .. "x" .. M.H
                    .. (GMM.Maze.FullMapRevealAll and "  (показаны все стены)" or "  (только изученное)")
                    .. "   |   меток: сущности " .. tostring(Marks.Ent or 0)
                    .. ", детали " .. tostring(Marks.Parts or 0) .. " из " .. tostring(#M.Parts)
                    .. "   |   [M] закрыть",
                    "GMM_Maze_SeedSub", W * 0.5, 20, Color(235, 235, 245, 235), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
            GMM.Maze.ResetSurfaceState()
        end

        -- ======================================================================
        -- ДОПОЛНИТЕЛЬНЫЕ ГЛИТЧ-УЗОРЫ ПРИ ВЫСОКОЙ ГЛУЧНОСТИ
        -- ======================================================================
        -- Раньше на высокой интенсивности были только мягкие свечения и полосы
        -- сканлайнов. Здесь - набор «цифрового распада»: рваные RGB-полосы,
        -- битые блоки, вертикальный ролл, шум, хроматическая кайма, бегущие
        -- глифы и инверсные плиты. Количество примитивов растёт вместе с
        -- интенсивностью, поэтому на низкой глючности проход почти бесплатный.
        -- Случайность через Hash (детерминированно по номеру кадра), чтобы
        -- узоры не дрожали между колонками рейкаста.
        -- ======================================================================
        GMM.Maze.DrawGlitchFX = function(Now, Intensity)
            if Intensity == nil or Intensity <= 0.35 then return end
            local K = math.Clamp((Intensity - 0.35) / 0.65, 0, 1)
            local Frame = math.floor(Now * 12)
            GMM.Maze.ResetSurfaceState()

            -- 1) рваные горизонтальные полосы с хроматическим сдвигом.
            -- БЫЛО 2 + K*13 (до 15 полос за кадр) - мельтешили и бесили.
            -- СТАЛО: только на очень высокой глючности и не больше двух.
            local Bars = 0
            if K > 0.82 then Bars = 1 end
            if K > 0.95 then Bars = 2 end
            for i = 1, Bars do
                local Sd = Frame + i * 31
                if Hash(Sd, 3) > 0.42 then
                    local BY    = Hash(Sd, 7) * ScreenH
                    local BH    = 2 + Hash(Sd, 11) * (5 + 30 * K)
                    local Shift = (Hash(Sd, 13) - 0.5) * (50 + 320 * K)
                    surface.SetDrawColor(255, 40, 60, 22 + 62 * K)
                    surface.DrawRect(Shift, BY, ScreenW, BH)
                    surface.SetDrawColor(40, 220, 255, 22 + 62 * K)
                    surface.DrawRect(-Shift, BY + 2, ScreenW, BH)
                end
            end

            -- 2) битые блоки: маджента/чёрные «выбитые» пиксели
            local Blocks = math.floor(K * 22)
            for i = 1, Blocks do
                local Sd = Frame * 3 + i * 17
                if Hash(Sd, 5) > 0.55 then
                    local BX = Hash(Sd, 9) * ScreenW
                    local BY = Hash(Sd, 19) * ScreenH
                    local BW = 6 + Hash(Sd, 23) * (40 + 130 * K)
                    local BHh = 4 + Hash(Sd, 29) * (10 + 40 * K)
                    if Hash(Sd, 31) > 0.5 then
                        surface.SetDrawColor(255, 0, 255, 40 + 90 * K)
                    else
                        surface.SetDrawColor(0, 0, 0, 60 + 120 * K)
                    end
                    surface.DrawRect(BX, BY, BW, BHh)
                end
            end

            -- 3) вертикальный ролл: полоса, бегущая сверху вниз (как на ЭЛТ).
            -- Поднят порог - это вторая по назойливости «полоса».
            if K > 0.68 then
                local RollY = ((Now * (60 + 260 * K)) % (ScreenH + 220)) - 110
                surface.SetDrawColor(190, 220, 255, 14 + 40 * K)
                surface.DrawRect(0, RollY, ScreenW, 26 + 60 * K)
                surface.SetDrawColor(0, 0, 0, 30 + 60 * K)
                surface.DrawRect(0, RollY + 26 + 60 * K, ScreenW, 6)
            end

            -- 4) статический шум
            local Noise = math.floor(K * 90)
            for i = 1, Noise do
                local Sd = Frame * 7 + i * 13
                local NX = Hash(Sd, 41) * ScreenW
                local NY = Hash(Sd, 43) * ScreenH
                local NS = 1 + Hash(Sd, 47) * 3
                local NV = Hash(Sd, 53)
                if NV > 0.5 then
                    surface.SetDrawColor(255, 255, 255, 30 + 90 * K)
                else
                    surface.SetDrawColor(0, 0, 0, 40 + 110 * K)
                end
                surface.DrawRect(NX, NY, NS, NS)
            end

            -- 5) хроматическая кайма по краям экрана
            if K > 0.35 then
                local EW = 6 + 46 * K
                local EA = 20 + 70 * K
                surface.SetDrawColor(255, 30, 60, EA)
                surface.DrawRect(0, 0, EW, ScreenH)
                surface.SetDrawColor(30, 200, 255, EA)
                surface.DrawRect(ScreenW - EW, 0, EW, ScreenH)
                surface.SetDrawColor(120, 40, 255, EA * 0.7)
                surface.DrawRect(0, 0, ScreenW, EW * 0.6)
                surface.DrawRect(0, ScreenH - EW * 0.6, ScreenW, EW * 0.6)
            end

            -- 6) инверсные плиты: крупные куски экрана «вывернуты»
            if K > 0.6 then
                local Plates = math.floor((K - 0.6) * 8)
                for i = 1, Plates do
                    local Sd = Frame * 5 + i * 71
                    if Hash(Sd, 59) > 0.72 then
                        local PX = Hash(Sd, 61) * ScreenW * 0.8
                        local PY = Hash(Sd, 67) * ScreenH * 0.8
                        surface.SetDrawColor(235, 235, 240, 26 + 60 * K)
                        surface.DrawRect(PX, PY, 60 + Hash(Sd, 71) * 220, 20 + Hash(Sd, 73) * 90)
                    end
                end
            end

            -- 7) бегущие глифы: «дождь» из символов распадается с ростом глючности
            if K > 0.45 then
                local Glyphs = { "0", "1", "#", "?", "!", "X", "%", "@", "7", "Z" }
                local GN = math.floor((K - 0.45) * 34)
                for i = 1, GN do
                    local Sd = Frame * 2 + i * 97
                    local GX = Hash(Sd, 79) * ScreenW
                    local GY = (Hash(Sd, 83) * ScreenH + Now * (90 + 320 * Hash(Sd, 89))) % ScreenH
                    local Gi = 1 + math.floor(Hash(Sd, 101) * #Glyphs)
                    draw.SimpleText(Glyphs[Gi], "GMM_Maze_SeedSub", GX, GY,
                            Color(150 + math.floor(105 * Hash(Sd, 103)), 220, 170, math.floor(60 + 150 * K)),
                            TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                end
                -- draw.SimpleText привязал атлас шрифта - возвращаем белую текстуру
                GMM.Maze.ResetSurfaceState()
            end

            -- 8) дрожащие сканлайны: яркость строк плывёт
            if K > 0.25 then
                local Step = 3
                for Y = 0, ScreenH, Step * 2 do
                    local Fl = Hash(math.floor(Y / Step) + Frame, 107)
                    if Fl > 0.9 then
                        surface.SetDrawColor(255, 255, 255, 8 + 34 * K)
                        surface.DrawRect(0, Y, ScreenW, Step)
                    end
                end
            end

            -- ==============================================================
            -- 9) ПЛЫВУЩИЙ КОД - главная замена мельтешащим полосам.
            -- ==============================================================
            -- Строки NASM-подобного скрипта изредка проплывают перед глазами:
            -- медленно едут поперёк экрана, меняются примерно раз в секунду и
            -- дышат по прозрачности. На низкой глючности их нет вообще, на
            -- высокой - до четырёх строк одновременно.
            -- Список строк создаётся ОДИН раз и хранится в GMM.Maze (не local:
            -- экономим слоты IIFE и не alloc-ируем таблицу каждый кадр).
            -- Позиции детерминированы по Hash, поэтому строки не дрожат между
            -- кадрами и не прыгают случайно.
            -- ==============================================================
            if K > 0.4 then
                local Code = GMM.Maze.__GlitchCode
                if Code == nil then
                    Code = {
                        "section .text",
                        "global _start",
                        "_start:",
                        "    mov   eax, 1",
                        "    xor   ebx, ebx",
                        "    push  dword [esp+8]",
                        "    call  render_frame",
                        "    jmp   $",
                        "    lea   esi, [darkmaze]",
                        "    cmp   ecx, 0",
                        "    jne   .loop",
                        "    int   0x80",
                        "    db    'i_will_never_see_it_again', 0",
                        "    dw    0xDEAD",
                        "    times 512 db 0",
                        "    ret",
                    }
                    GMM.Maze.__GlitchCode = Code
                end

                local CodeTick = math.floor(Now * 0.9)
                local Lines    = math.floor(1 + (K - 0.4) * 5)   -- 1..4 строки
                for i = 1, Lines do
                    local Idx = 1 + math.floor(Hash(CodeTick, i * 17) * #Code)
                    if Idx > #Code then Idx = #Code end
                    local Speed = 34 + Hash(i, 211) * 96
                    local YBase = Hash(i, 223) * ScreenH
                    local XPos  = ((Now * Speed + Hash(i, 227) * ScreenW * 2) % (ScreenW + 560)) - 280
                    local Pulse = 0.55 + 0.45 * math.sin(Now * 1.3 + i)
                    local Alpha = math.Clamp(math.floor((26 + 84 * K) * Pulse), 0, 255)
                    draw.SimpleText(Code[Idx], "GMM_Maze_SeedSub", XPos, YBase,
                            Color(120, 255, 180, Alpha), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                end
                -- draw.SimpleText привязал атлас шрифта: возвращаем белую текстуру,
                -- иначе следующий проход рисовал бы глифами
                GMM.Maze.ResetSurfaceState()
            end
        end

        GMM.Maze.DrawScene = function()
            if LastFov == 0 then return end
            local Now       = RealTime()
            local Intensity = GMM.Maze.Intensity
            local Stage     = GMM.Maze.SafeStage
            -- кадр начинаем с чистого белого материала: потолок/пол/стены не
            -- должны наследовать текстуру спрайта из ПРЕДЫДУЩЕГО кадра
            GMM.Maze.ResetSurfaceState()
            Stage("Ceiling", DrawCeiling, Now, Intensity)
            Stage("Floor", DrawFloor, Now, Intensity)
            Stage("SpawnMarks", GMM.Maze.DrawSpawnMarks)
            Stage("Footprints", DrawFootprints, Now, Intensity)
            Stage("Walls", DrawWalls, Now, Intensity)
            Stage("Entities", DrawEntities, Now, Intensity)
            -- DrawSprite оставил на себе материал спрайта - сбрасываем СРАЗУ,
            -- иначе дым/глобальные/пост-эффекты и весь HUD рисуются им же
            GMM.Maze.ResetSurfaceState()
            -- таймер мерцающих ворот: поверх стен и спрайтов, чтобы читался
            Stage("FlickerTimers", GMM.Maze.DrawFlickerTimers, Now)
            GMM.Maze.ResetSurfaceState()
            Stage("Shadows", DrawShadows, Now, Intensity)
            Stage("Models3D", DrawModels3D, Now)
            -- 3D-проход тоже может оставить blend/colormod/материал: гасим
            GMM.Maze.ResetSurfaceState()
            Stage("Smoke", DrawSmoke, Now)
            Stage("Hallucinations", DrawHallucinations, Now, Intensity)
            Stage("Global", DrawGlobal, Now, Intensity)
            -- цифровые узоры распада: поверх мира, но до виньетки/сканлайнов
            Stage("GlitchFX", GMM.Maze.DrawGlitchFX, Now, Intensity)
            GMM.Maze.ResetSurfaceState()
            Stage("PostFX", DrawPostFX, Now, Intensity)
        end

        -- фаза: бирюзовая кромка, таймер и лёгкая дымка поверх мира
        local DrawPhaseOverlay = function(Now)
            local Left = PhaseUntilLocal - CurTime()
            if Left <= 0 then return end
            local Pl = 0.5 + 0.5 * math.sin(Now * 8)
            surface.SetDrawColor(90, 255, 220, 10)
            surface.DrawRect(0, 0, ScreenW, ScreenH)
            surface.SetDrawColor(90, 255, 220, 34 + 30 * Pl)
            surface.DrawOutlinedRect(0, 0, ScreenW, ScreenH, 14)
            draw.SimpleText("ФАЗА: " .. string.format("%.1f", Left) .. "С - СКВОЗЬ СТЕНЫ", "GMM_Maze_SeedSub", ScreenW * 0.5, 64, Color(150, 255, 225, 215), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
        end

        -- интерфейс (НЕ трогаем при смерти - рисуется поверх ровно)
        -- сила банни-хопа: надпись, пока цепочка прыжков копит скорость
        GMM.Maze.DrawHopHUD = function(Now)
            local Stacks = GMM.Maze.ClientHop.Stacks
            if Stacks < 2 then return end
            local Mul = 1 + Stacks * 0.12
            local Pulse = 0.7 + 0.3 * math.sin(Now * 10)
            draw.SimpleText("BUNNY HOP ×" .. string.format("%.2f", Mul), "GMM_Maze_Seed", ScreenW * 0.5, ScreenH * 0.66, Color(120, 255, 200, 225 * Pulse), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            draw.SimpleText("СИЛА: " .. Stacks .. " / 8", "GMM_Maze_SeedSub", ScreenW * 0.5, ScreenH * 0.66 + 26, Color(180, 255, 220, 180), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end

        GMM.Maze.DrawHUD = function()
            if LastFov == 0 then return end
            -- весь HUD рисуется полигонами/квадами без текстуры: белый материал
            -- обязателен, иначе миникарта наследует спрайт из DrawScene
            GMM.Maze.ResetSurfaceState()
            local Now   = RealTime()
            local Stage = GMM.Maze.SafeStage
            -- каждый элемент HUD в собственном pcall: падение одного (например
            -- миникарты на повреждённой ячейке Explored) больше не убирает
            -- радар, сид, детали, здоровье и подсказки
            Stage("Minimap", DrawMinimap, Now)
            Stage("Radar", DrawRadar, Now)
            Stage("SeedHUD", DrawSeedHUD, Now)
            Stage("PartsHUD", DrawPartsHUD, Now)
            Stage("HealthHUD", DrawHealthHUD, Now)
            Stage("BleedOverlay", DrawBleedOverlay, Now)
            Stage("PhaseOverlay", DrawPhaseOverlay, Now)
            Stage("HopHUD", GMM.Maze.DrawHopHUD, Now)
            Stage("Hints", DrawHints, Now)
            Stage("DeathOverlay", DrawDeathOverlay, Now)
            Stage("WinOverlay", DrawWinOverlay, Now)
            -- полная карта поверх ВСЕГО интерфейса (открывается клавишей M)
            Stage("FullMap", GMM.Maze.DrawFullMap, Now)

            -- ==============================================================
            -- ПЛАШКА ДОСТИЖЕНИЯ РИСУЕТСЯ ПОВЕРХ DARKMAZE.
            -- gmm/shared/achievements.lua рисует её в HUDPaint, а HUDPaint
            -- вызывается РАНЬШЕ DrawOverlay. Наш оверлей закрашивает весь экран
            -- рейкаст-сценой и интерфейсом, поэтому в лабиринте уведомление о
            -- достижении было не видно вовсе («отбрасывалось»).
            -- Перерисовываем его последним слоем через ПУБЛИЧНУЮ функцию модуля
            -- GMM_C.Achievements.RenderNotification.
            -- Повторный вызов за кадр безопасен: очередь плашка снимает только
            -- когда Current == nil, то есть двойная отрисовка не «съедает»
            -- уведомление и не сбрасывает его таймер (StartTime ставится один раз).
            -- ==============================================================
            if GMM_C ~= nil and GMM_C.Achievements ~= nil
                    and type(GMM_C.Achievements.RenderNotification) == "function" then
                -- ВАЖНО: именно GMM.Maze.SafeStage, а не SafeRun. SafeRun -
                -- это local, объявленный НИЖЕ по файлу (после DrawHUD), поэтому
                -- внутри DrawHUD он резолвился бы как nil-глобал и вызов падал
                -- с "attempt to call a nil value" каждый кадр. Поле GMM.Maze.*
                -- резолвится в момент вызова и от порядка определений не зависит.
                -- SafeStage к тому же сам сбрасывает состояние поверхности.
                GMM.Maze.SafeStage("AchievementPopup", GMM_C.Achievements.RenderNotification)
                -- модуль оставляет за собой scissor: гасим, иначе следующий кадр
                -- (или «прозрение» ниже) обрезался бы прямоугольником плашки
                pcall(render.SetScissorRect, 0, 0, 0, 0, false)
            end

            -- ==============================================================
            -- ПРОЗРЕНИЕ: сплошной чёрный квад поверх ВСЕГО - и сцены, и HUD,
            -- поэтому рисуется последним, после всех оверлеев. За 60 секунд
            -- альфа уходит с 255 до 0, и кажется, что игрок постепенно
            -- обретает зрение. Кривая не линейная: первые секунды темнота
            -- держится плотнее, к концу светлеет быстрее - так естественнее.
            -- ==============================================================
            local SightStart = GMM.Maze.SightStart
            if SightStart ~= nil and SightStart > 0 then
                local K = (Now - SightStart) / 60
                if K < 1 then
                    GMM.Maze.ResetSurfaceState()
                    local A = math.Clamp(1 - K, 0, 1)
                    A = A * A * (3 - 2 * A)          -- smoothstep: плавный вход и выход
                    surface.SetDrawColor(0, 0, 0, math.floor(A * 255))
                    surface.DrawRect(0, 0, ScreenW, ScreenH)
                end
            end
        end

        GMM.Maze.Draw = function()
            -- Сцена и HUD НЕЗАВИСИМЫ. Раньше оба вызова шли одним pcall из хука:
            -- исключение в DrawScene (обычно в спрайте) обрывало функцию до
            -- DrawHUD, и миникарта исчезала ЦЕЛИКОМ и МОЛЧА (SafeRun печатал
            -- ошибку только один раз на уникальный текст).
            GMM.Maze.SafeStage("Scene", GMM.Maze.DrawScene)
            GMM.Maze.SafeStage("HUD", GMM.Maze.DrawHUD)
        end

        -- ======================================================================
        -- ОТЛАДОЧНАЯ КОМНАТА: gmm_darkmaze_showroom
        -- ======================================================================
        -- Команда СЕРВЕРНАЯ: сервер проверяет gmm/golu_darkmaze_gate.dat (пишется
        -- при ПЕРВОМ прохождении DARKMAZE) и шлёт net запрашивающему игроку.
        --
        -- Комната чисто клиентская: экспонаты - ClientsideModel и биллборды
        -- материалов, а НЕ энтити. Поэтому у них по построению НЕТ ИИ и их
        -- НЕЛЬЗЯ подобрать. Позиция в лабиринте не меняется.
        --   WASD - ходить, мышь - смотреть, gmm_darkmaze_showroom - выйти
        --
        -- Экспонаты показываются ТАК ЖЕ, как в лабиринте: те же секвенции
        -- (walk/idle), тот же цикл, покачивание BobAmp, подъём FlyHeight с
        -- синусоидой, skin Павла в гневе, YawOffset Спанча, BlackOut Тени,
        -- PlayerColor, дистанционное затемнение - а не застывшая моделька.
        -- ======================================================================
        GMM.Maze.Showroom = false
        GMM.Maze.ShowroomPos = Vector(0, -760, 0)

        -- выход в меню: сервер просит клиента отключиться через N секунд.
        -- RunConsoleCommand("disconnect") выполняется НА КЛИЕНТЕ, поэтому
        -- работает и в одиночной игре (Ply:Kick на локальном хосте - нет).
        net.Receive("GMM_Maze_ToMenu", function()
            local Delay = net.ReadFloat()
            if type(Delay) ~= "number" or Delay < 0.5 then Delay = 0.5 end
            timer.Create("GMM_Maze_ToMenuTimer", Delay, 1, function()
                print("[GMM] [DARKMAZE] DARKMAZE COMPLETED - RETURNING TO MAIN MENU.")
                RunConsoleCommand("disconnect")
            end)
        end)

        net.Receive("GMM_Maze_Showroom", function()
            GMM.Maze.Showroom = not GMM.Maze.Showroom
            GMM.Maze.ShowroomPos = Vector(0, -760, 0)
            print("[GMM] [SHOWROOM] DEBUG ROOM " .. (GMM.Maze.Showroom
                    and "ENABLED: WASD MOVE, MOUSE LOOK, gmm_darkmaze_showroom EXIT"
                    or "DISABLED"))
        end)

        -- ==================================================================
        -- В КОМНАТЕ ПЕРСОНАЖ НЕ ИДЁТ В ЛАБИРИНТЕ.
        -- CreateMove выполняется на клиенте ДО отправки CUserCmd серверу,
        -- поэтому обнулённое движение видит и клиентская предикция, и серверный
        -- Move-хук: рассинхрона и резинового движения не будет.
        -- КНОПКИ НЕ ТРОГАЕМ намеренно: комната читает их через Ply:KeyDown
        -- (WASD для камеры, присед для высоты глаз), а серверный Move при
        -- нулевых Forward/Side выходит рано (if F == 0 and S == 0 then return end),
        -- то есть персонаж гарантированно стоит на месте. Прыжок тоже безопасен:
        -- он лишь ставит AirUntil/стек, а перемещения не даёт.
        -- ==================================================================
        hook.Add("CreateMove", "gmm_Maze_ShowroomInput", function(Cmd)
            if GMM.Maze.Showroom ~= true then return end
            if Cmd.ClearMovement ~= nil then Cmd:ClearMovement() end
        end)

        if GMM.Maze.__ShowNames == nil then
            GMM.Maze.__ShowNames = {
                [ENT_PISECHNIK]  = "Писечник",
                [ENT_PAVEL]      = "Павел (зомби ТВ)",
                [ENT_CRYBIRD]    = "Крайбёрд",
                [ENT_SPONGE]     = "Сраный Спанч (жрёт следы)",
                [ENT_SHADOW]     = "Тень (движется, когда не смотришь)",
                [ENT_GOLU]       = "GOLU (ивент-гигант)",
                [ENT_TV]         = "ТВ со статикой",
                [ENT_CHAIR]      = "Стул",
                [ENT_LAMP]       = "Лампа",
                [ENT_BOX]        = "Ящик / bombbox",
                [ENT_SPIKES]     = "Шипы на полу",
                [ENT_TOILET]     = "Унитаз (Toiletman)",
                [ENT_CARDBOARD]  = "Картонная статуэтка",
                [ENT_SKULL]      = "Хромовый красный череп",
                [ENT_TABLET]     = "Таблетка",
                [ENT_RESET]      = "Существо сброса",
                [ENT_PHASE]      = "ФАЗА (5-10 с сквозь стены)",
                [ENT_GLITCHPILL] = "Глитч-таблетка",
                [ENT_VOIDG]      = "VOID-G (обратное GOLU: сводит с ума)",
            }
            GMM.Maze.__ShowPartNames = { "Шестерня", "Лампа", "Плата", "Ядро", "Катушка" }
        end

        GMM.Maze.DrawShowroom = function()
            local Ply = LocalPlayer()
            if not IsValid(Ply) then return end

            if GMM.Maze.__ShowModels == nil then
                local Lst = {}
                for Type, MD in pairs(MODEL_DEFS) do Lst[#Lst + 1] = { T = Type, MD = MD } end
                table.sort(Lst, function(a, b) return a.T < b.T end)
                GMM.Maze.__ShowModels = Lst
            end
            if GMM.Maze.__ShowSprites == nil then
                local Lst2 = {}
                pcall(function()
                    for Type, RD in pairs(ENT_RENDER) do
                        if RD ~= nil and RD[1] ~= nil then
                            -- ENT_RENDER: [1]=материал, [2]=WorldH, [3]=WorldW, [4]=Anim
                            -- (порядок из сигнатуры DrawSprite(Spr, WX, WY, WorldH, WorldW, ...)).
                            -- Раньше H и W были перепутаны -> шипы выходили высокими
                            -- вместо широких.
                            Lst2[#Lst2 + 1] = { T = Type, Mat = RD[1], H = RD[2] or 90, W = RD[3] or 60 }
                        end
                    end
                end)
                pcall(function()
                    if SPR_GATE ~= nil then
                        Lst2[#Lst2 + 1] = { T = -1, Mat = SPR_GATE, W = 150, H = 120, Name = "Ворота DARKMAZE (открываются после 5 деталей)" }
                    end
                    for i = 1, 5 do
                        if PART_SPRITES[i] ~= nil then
                            Lst2[#Lst2 + 1] = { T = -100 - i, Mat = PART_SPRITES[i], W = 30, H = 30,
                                                Name = "Деталь " .. i .. ": " .. (GMM.Maze.__ShowPartNames[i] or "?") }
                        end
                    end
                end)
                table.sort(Lst2, function(a, b) return a.T < b.T end)
                GMM.Maze.__ShowSprites = Lst2
            end

            -- ходьба по комнате (клиентская камера, сервер не трогаем)
            local Pos = GMM.Maze.ShowroomPos
            local Ang = Ply:EyeAngles()
            local FwdK, SideK = 0, 0
            if Ply:KeyDown(IN_FORWARD) then FwdK = FwdK + 6 end
            if Ply:KeyDown(IN_BACK) then FwdK = FwdK - 6 end
            if Ply:KeyDown(IN_MOVERIGHT) then SideK = SideK + 6 end
            if Ply:KeyDown(IN_MOVELEFT) then SideK = SideK - 6 end
            if FwdK ~= 0 or SideK ~= 0 then
                local FV = Ang:Forward()
                local RV = Ang:Right()
                FV.z = 0
                RV.z = 0
                if FV:Length() > 0.01 then Pos = Pos + FV:GetNormalized() * FwdK end
                if RV:Length() > 0.01 then Pos = Pos + RV:GetNormalized() * SideK end
                Pos.z = 0
                GMM.Maze.ShowroomPos = Pos
            end

            local Now    = RealTime()
            local Names  = GMM.Maze.__ShowNames
            local Labels = {}
            -- высота глаз ТОЧНО как в лабиринте: EyeHeight (88) минус присед.
            -- Было +64, из-за чего модель в комнате выглядела не так, как в игре,
            -- и сравнивать было невозможно. CrouchAmount живой: его обновляет
            -- GMM.Maze.UpdateCamera, который продолжает работать и в комнате.
            local Eye    = Vector(Pos.x, Pos.y, Pos.z + EyeHeight - CrouchAmount * 18)
            local White  = GMM.Maze.__WhiteMat

            cam.Start3D(Eye, Angle(Ang.p, Ang.y, 0), Ply:GetFOV(), 0, 0, ScrW(), ScrH(), 1, 30000)
            local Ok, Err = pcall(function()
                pcall(render.SuppressEngineLighting, true)
                pcall(render.ResetModelLighting, 0.95, 0.95, 1.0)
                render.SetBlend(1)
                if White ~= nil then render.SetMaterial(White) end
                render.SetColorModulation(1, 1, 1)

                -- ==============================================================
                -- ПОЛ: СЕРЫЙ (не белый), а сетка рисуется ПО ВЕРХ него и выше по Z,
                -- чтобы читалось расстояние от пола до модели.
                -- Цвет задаётся аргументом Color у DrawQuadEasy (vertex color),
                -- а не SetColorModulation - так результат не зависит от того,
                -- какое состояние модуляции осталось от предыдущего экспоната.
                -- ==============================================================
                render.DrawQuadEasy(Vector(600, 1200, -2), Vector(0, 0, 1), 9000, 9000, Color(58, 62, 70, 255), 0)

                -- ПОТОЛОК: ВЫШЕ, чем в коридорах лабиринта, - как в комнатах.
                -- Пол MazeZ, потолок коридора MazeZ + WallHeight (150), здесь -
                -- WallHeight + RoomCeilingExtra. Витрина не давит сверху,
                -- а модели по-прежнему можно сравнивать по габаритам.
                -- Нормаль смотрит ВНИЗ, чтобы плоскость была видна изнутри.
                render.DrawQuadEasy(Vector(600, 1200, WallHeight + GMM.Maze.RoomCeilingExtra),
                        Vector(0, 0, -1), 9000, 9000, Color(24, 27, 33, 255), 0)
                -- балки под потолком: читаются высота и масштаб комнаты
                for gb = -2400, 4200, 800 do
                    render.DrawQuadEasy(Vector(600, gb, WallHeight + GMM.Maze.RoomCeilingExtra - 6),
                            Vector(0, 0, -1), 9000, 14, Color(48, 54, 64, 255), 0)
                end

                -- сетка поверх пола: z = 0.6, шаг 200 юнитов, линия 3 юнита
                for gx = -3000, 4200, 200 do
                    render.DrawQuadEasy(Vector(gx, 1200, 0.6), Vector(0, 0, 1), 3, 9000, Color(116, 126, 146, 255), 0)
                end
                for gy = -3000, 4200, 200 do
                    render.DrawQuadEasy(Vector(600, gy, 0.6), Vector(0, 0, 1), 9000, 3, Color(116, 126, 146, 255), 0)
                end

                -- общая функция: крест на полу под экспонатом + вертикаль до него.
                -- Крест показывает ТОЧКУ standing, вертикаль - ВЫСОТУ над полом
                -- (для черепа и летающих сущностей сразу видно, насколько они подняты).
                local function MarkFloor(X, Y, TopZ)
                    render.DrawQuadEasy(Vector(X, Y, 1.2), Vector(0, 0, 1), 74, 7, Color(255, 214, 120, 255), 0)
                    render.DrawQuadEasy(Vector(X, Y, 1.2), Vector(0, 0, 1), 7, 74, Color(255, 214, 120, 255), 0)
                    render.DrawQuadEasy(Vector(X, Y, 1.4), Vector(0, 0, 1), 16, 16, Color(255, 240, 190, 255), 0)
                    if TopZ > 4 then
                        local Dir = Eye - Vector(X, Y, TopZ * 0.5)
                        Dir.z = 0
                        if Dir:Length() < 1 then Dir = Vector(0, -1, 0) else Dir = Dir:GetNormalized() end
                        render.DrawQuadEasy(Vector(X, Y, TopZ * 0.5), Dir, 2, TopZ, Color(255, 214, 120, 190), 0)
                    end
                end

                -- ==============================================================
                -- РЯД 1: 3D-модели - ЖИВЫЕ, как в лабиринте
                -- ==============================================================
                local List = GMM.Maze.__ShowModels
                local LastRow = 0
                for i = 1, #List do
                    local It = List[i]
                    local MD = It.MD
                    local Col = (i - 1) % 3
                    local Row = math.floor((i - 1) / 3)
                    LastRow = Row
                    local X = (Col - 1) * 380
                    local Y = 320 + Row * 470
                    local Mdl = GetModel(MD.Path, MD.Scale)
                    if IsValid(Mdl) then
                        -- та же выборка walk/idle-секвенций, что и в лабиринте
                        local Anim = ModelAnimSeq[MD.Path]
                        if Anim == nil then
                            local Find = function(NmList)
                                for _, Nm in ipairs(NmList) do
                                    local Sq = Mdl:LookupSequence(Nm)
                                    if Sq >= 0 then return Sq end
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

                        -- в комнате сущность «идёт на месте» - как при преследовании
                        Mdl:SetSequence(Anim.walk)
                        Mdl:SetCycle((Now * 0.9 + It.T * 0.13) % 1)
                        if MD.AngrySkin then Mdl:SetSkin(MD.AngrySkin) end

                        local ScaleMul = 1
                        local Bob = 0
                        if (MD.BobAmp or 0) > 0 then
                            Bob = math.sin(Now * 1.7 + X * 0.04) * MD.BobAmp
                        end
                        -- лёгкое «дыхание» масштаба - как глитч-пульс в лабиринте
                        ScaleMul = 1 + math.sin(Now * 1.3 + It.T) * 0.012
                        Mdl:SetModelScale((MD.Scale or 1) * ScaleMul, 0)

                        -- подъём над полом с той же синусоидой, что в лабиринте
                        local Fly = MD.FlyHeight or 0
                        if Fly > 0 then Fly = Fly + math.sin(Now * 2 + It.T) * 8 end
                        local BaseZ = ModelFloorZ(MD.Path, (MD.Scale or 1) * ScaleMul, 0) + Fly

                        Mdl:SetPos(Vector(X, Y, BaseZ + Bob))
                        -- медленный поворот + YawOffset, чтобы модель можно было осмотреть
                        Mdl:SetAngles(Angle(0, (Now * 22 + It.T * 37 + (MD.YawOffset or 0)) % 360, 0))
                        Mdl:SetupBones()

                        -- дистанционное затемнение как в лабиринте + BlackOut/PlayerColor
                        local D = math.sqrt((X - Eye.x) ^ 2 + (Y - Eye.y) ^ 2)
                        local Bright = math.Clamp(0.45 + (1 - D / 3000) * 0.55, 0.35, 1.05)
                        local CR, CG, CB = Bright * 0.92, Bright * 0.92, Bright
                        if MD.PlayerColor ~= nil then
                            CR = Bright * MD.PlayerColor.x
                            CG = Bright * MD.PlayerColor.y
                            CB = Bright * MD.PlayerColor.z
                        end
                        if MD.BlackOut then CR, CG, CB = 0.02, 0.02, 0.02 end
                        render.SetColorModulation(math.Clamp(CR, 0, 2), math.Clamp(CG, 0, 2), math.Clamp(CB, 0, 2))
                        if MD.PlayerColor ~= nil and Mdl.SetPlayerColor ~= nil then
                            Mdl:SetPlayerColor(MD.PlayerColor)
                        end
                        render.SetBlend(1)
                        Mdl:DrawModel()

                        render.SetColorModulation(1, 1, 1)
                        if White ~= nil then render.SetMaterial(White) end
                        MarkFloor(X, Y, BaseZ + Bob)

                        Labels[#Labels + 1] = { Vector(X, Y, BaseZ + Bob + 165),
                                                (Names[It.T] or ("тип " .. tostring(It.T))) .. "  -  3D-модель" }
                    end
                end

                -- ==============================================================
                -- РЯД 2: спрайты - БИЛЛБОРДЫ, всегда повёрнуты к игроку
                -- ==============================================================
                local Spr = GMM.Maze.__ShowSprites
                local SprBase = 320 + (LastRow + 1) * 470 + 480
                for i = 1, #Spr do
                    local It = Spr[i]
                    local X = (((i - 1) % 4) - 1.5) * 360
                    local Y = SprBase + math.floor((i - 1) / 4) * 420
                    local H = It.H or 90
                    local W = It.W or 60
                    local BobY = math.sin(Now * 1.6 + i * 0.7) * 4

                    -- нормаль ОТ спрайта К камере (в плоскости пола) - биллборд.
                    -- Высота отрицательная: с горизонтальной нормалью DrawQuadEasy
                    -- кладёт v=0 вниз, и без этого спрайт вверх ногами.
                    local Dir = Eye - Vector(X, Y, 0)
                    Dir.z = 0
                    if Dir:Length() < 1 then Dir = Vector(0, -1, 0) else Dir = Dir:GetNormalized() end

                    -- цвета как в лабиринте: Ворота пульсируют закрытые/открытые,
                    -- GOLU дышит по альфе
                    local Cl = Color(255, 255, 255, 255)
                    if It.T == -1 then
                        local Fl = 0.5 + 0.5 * math.sin(Now * 1.7)
                        Cl = Color(math.floor(120 * Fl), math.floor(120 * Fl), math.floor(150 * Fl), 255)
                    elseif It.T == ENT_GOLU then
                        Cl = Color(255, 255, 255, math.floor(255 * (0.6 + 0.4 * math.sin(Now * 3.5))))
                    elseif It.T == ENT_GLITCHPILL then
                        -- глитч-таблетка: случайный цвет КАЖДЫЙ КАДР, как в лабиринте.
                        -- Здесь math.random уместен: биллборд один, согласовывать
                        -- колонки между собой не нужно.
                        Cl = Color(math.random(40, 255), math.random(40, 255), math.random(40, 255), 255)
                    end

                    render.SetMaterial(It.Mat)
                    render.SetColorModulation(1, 1, 1)
                    render.SetBlend(1)
                    render.DrawQuadEasy(Vector(X, Y, H * 0.5 + BobY), Dir, W, -H, Cl, 0)

                    if White ~= nil then render.SetMaterial(White) end
                    MarkFloor(X, Y, H + BobY)

                    Labels[#Labels + 1] = { Vector(X, Y, H + BobY + 60),
                                            (It.Name or Names[It.T] or ("тип " .. tostring(It.T))) .. "  -  спрайт (биллборд)" }
                end

                -- ==============================================================
                -- ЭКСПОНАТ «ИГРОК»: БИЛЛБОРД-СПРАЙТ С ТОЙ ЖЕ ТЕКСТУРОЙ.
                -- Текстура: materials/woowz_map/gm_garrymod_map_by_woowz_map_garry_game/
                --           other/darkmaze/player.png (или player.vmt).
                -- Цвет умножается (multiply), как и у игроков в лабиринте.
                -- Стоит слева от первого ряда, виден сразу при входе.
                -- ==============================================================
                local PlayerX = -760
                local PlayerY = 200
                local PlayerDir = Eye - Vector(PlayerX, PlayerY, 0)
                PlayerDir.z = 0
                if PlayerDir:Length() < 1 then
                    PlayerDir = Vector(0, -1, 0)
                else
                    PlayerDir = PlayerDir:GetNormalized()
                end

                local PlBob  = math.sin(Now * 1.4) * 3
                -- в шоуруме ровно тот же рост, что у игрока в лабиринте
                local BodyH = GMM.Maze.PlayerSpriteHeight or 88
                local BodyW = GMM.Maze.PlayerSpriteWidth or (BodyH * 0.5)
                local PlayerTint = GMM.Maze.PlayerTint(Ply)
                local PlayerMat  = GMM.Maze.PlayerSprite

                if PlayerMat ~= nil and not PlayerMat:IsError() then
                    render.SetMaterial(PlayerMat)
                    render.SetColorModulation(PlayerTint.r / 255, PlayerTint.g / 255, PlayerTint.b / 255)
                    render.SetBlend(1)
                    render.DrawQuadEasy(Vector(PlayerX, PlayerY, PlBob + BodyH * 0.5), PlayerDir,
                            BodyW, -BodyH, Color(255, 255, 255, 255), 0)
                    render.SetColorModulation(1, 1, 1)
                else
                    -- файла ещё нет: маджента-заглушка на месте будущей текстуры
                    if White ~= nil then render.SetMaterial(White) end
                    render.SetColorModulation(1, 1, 1)
                    render.DrawQuadEasy(Vector(PlayerX, PlayerY, PlBob + BodyH * 0.5), PlayerDir,
                            BodyW, -BodyH, Color(255, 0, 255, 255), 0)
                    render.DrawQuadEasy(Vector(PlayerX, PlayerY, PlBob + BodyH * 0.5), PlayerDir,
                            BodyW * 0.5, -BodyH * 0.5, Color(20, 0, 20, 255), 0)
                end

                if White ~= nil then render.SetMaterial(White) end
                MarkFloor(PlayerX, PlayerY, PlBob + BodyH)
                Labels[#Labels + 1] = { Vector(PlayerX, PlayerY, PlBob + BodyH + 60),
                                        Ply:Nick() .. "  |  PLAYER SPRITE: " .. GMM.Maze.PlayerSpritePath }
            end)

            render.SetColorModulation(1, 1, 1)
            render.SetBlend(1)
            pcall(render.SuppressEngineLighting, false)
            cam.End3D()

            if not Ok and GMM.Maze.ShowroomErr ~= Err then
                GMM.Maze.ShowroomErr = Err
                print("[GMM] [ERROR] FAILED Showroom: " .. tostring(Err) .. "!")
            end

            GMM.Maze.ResetSurfaceState()
            for k = 1, #Labels do
                local SP = Labels[k][1]:ToScreen()
                if SP.visible then
                    draw.SimpleText(Labels[k][2], "GMM_Maze_SeedSub", SP.x, SP.y,
                            Color(235, 235, 245, 235), TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
                end
            end
            GMM.Maze.ResetSurfaceState()

            draw.SimpleText("ОТЛАДОЧНАЯ КОМНАТА: модели без ИИ, подобрать нельзя  |  WASD ходить, мышь смотреть, gmm_darkmaze_showroom выйти",
                    "GMM_Maze_SeedSub", ScrW() * 0.5, 24, Color(255, 225, 150, 235), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
        end




        -- ----------------------------------------------------------------------
        -- Страховочная сетка: в GMod ошибка внутри хука УДАЛЯЕТ хук навсегда
        -- (поэтому раньше интерфейс пропадал целиком). Все критичные хуки
        -- выполняются через pcall, ошибка логируется один раз (без спама).
        -- ----------------------------------------------------------------------
        local HookErrors = {}
        local SafeRun = function(HookName, Fn)
            local Ok, Err = pcall(Fn)
            if not Ok and HookErrors[Err] == nil then
                HookErrors[Err] = true
                print("[GMM] [ERROR] FAILED hook [" .. HookName .. "]: " .. tostring(Err) .. "!")
            end
        end

        do
            local CleanupSmooth = function()
                for Ply in pairs(PlayerSmooth) do
                    if not IsValid(Ply) then PlayerSmooth[Ply] = nil end
                end
                local Tints = GMM.Maze.__PlayerTints
                if Tints ~= nil then
                    for Ply in pairs(Tints) do
                        if not IsValid(Ply) then Tints[Ply] = nil end
                    end
                end
            end

            hook.Add("Think", "gmm_Maze_SmoothCleanup", function()
                SafeRun("Think", CleanupSmooth)
                if GMM.Maze.Active and GMM.Maze.Current
                        and not (GMM.Limbo and GMM.Limbo.Restricted) then
                    local NowT = RealTime()
                    if NowT >= (GMM.Maze.__NextUiSweep or 0) then
                        GMM.Maze.__NextUiSweep = NowT + 0.5
                        if GMM.Maze.SuppressModUI then
                            SafeRun("SuppressModUI", function() GMM.Maze.SuppressModUI(true) end)
                        end
                    end
                end
            end)
        end

        hook.Add("RenderScene", "gmm_Maze_Render", function()
            if not GMM.Maze.Current then return end
            -- экран лимбо ("ДОСТУП ЗАПРЕЩЁН") важнее лабиринта
            if GMM.Limbo and GMM.Limbo.Restricted then return end
            SafeRun("RenderScene", GMM.Maze.Update)
            render.Clear(0, 0, 0, 255, true, true)
            return true
        end)

        -- падение на бок при смерти: сцена рендерится в RT и поворачивается на 90°.
        -- do-блок: 5 локалей живут только здесь (замыкания хуков держат их как апвэлью)
        do
            local DeathRT, DeathMat, DeathRTW, DeathRTH
            local EnsureDeathRT = function()
                local W, H = ScrW(), ScrH()
                if not DeathRT or DeathRTW ~= W or DeathRTH ~= H then
                    DeathRT = GetRenderTarget("GMM_MazeDeathRT", W, H)
                    -- $vertexcolor/$vertexalpha ОБЯЗАТЕЛЬНЫ: без них surface.SetDrawColor
                    -- игнорируется и весь кадр рисуется БЕЛЫМ с сохранённой альфой
                    -- (симптом «цвета пропали, фон чёрный»). $nocull - для DrawPoly.
                    DeathMat = CreateMaterial("GMM_MazeDeathMat", "UnlitGeneric", { ["$basetexture"] = "GMM_MazeDeathRT", ["$vertexcolor"] = "1", ["$vertexalpha"] = "1", ["$nocull"] = "1" })
                    DeathRTW, DeathRTH = W, H
                end
            end

            hook.Add("DrawOverlay", "gmm_Maze_Overlay", function()
                if not GMM.Maze.Current then return end
                if GMM.Limbo and GMM.Limbo.Restricted then return end
                -- отладочная комната полностью заменяет кадр лабиринта
                if GMM.Maze.Showroom == true then
                    SafeRun("Showroom", GMM.Maze.DrawShowroom)
                    return
                end
                local Now = RealTime()
                local Dying = DeathUntil > Now
                local Shaking = ShakeUntil > Now
                if Dying or Shaking then
                    -- ДЕТЕКТОР БЕЛОГО ЭКРАНА №2. В этом проходе сцена рисуется в
                    -- render target DeathRT, а на экран выводится квадом с
                    -- материалом DeathMat ($basetexture = GMM_MazeDeathRT). Если
                    -- RT не создался/не прогрузился, на экран выходит БЕЛЫЙ квад
                    -- (дефолтное содержимое текстуры), а не сцена - и выглядит это
                    -- ровно как «всё стало белым на пару секунд»: Dying живёт 1.6 с,
                    -- Shaking 0.35 с. Срабатывает от урона/смерти, поэтому условие
                    -- и выглядит случайным.
                    if Now > (GMM.Maze.WhiteoutAt or 0) + 2 then
                        GMM.Maze.WhiteoutAt = Now
                        print("[GMM] [RENDER] WHITEOUT CANDIDATE: DEATH/SHAKE RENDER TARGET PASS (DYING="
                                .. tostring(Dying) .. ", Shaking=" .. tostring(Shaking) .. "). "
                                .. "IF SCREEN IS WHITE, DEATHRT/DEATHMAT DID NOT LOAD.")
                    end
                    EnsureDeathRT()
                    -- в framebuffer только 3D-сцена
                    render.PushRenderTarget(DeathRT)
                    render.Clear(0, 0, 0, 255, true, true)
                    SafeRun("DrawScene", GMM.Maze.DrawScene)
                    render.PopRenderTarget()
                    local cx, cy = ScreenW * 0.5, ScreenH * 0.5
                    local zoom, roll = 1, 0
                    if Dying then
                        local T = 1 - (DeathUntil - Now) / 1.6
                        roll = T * T * 90            -- заваливаемся на бок
                        zoom = 1 + T * 1.0           -- зум: края не видны при повороте
                        cy = cy + T * ScreenH * 0.12
                    end
                    if Shaking then
                        local Amp = (ShakeUntil - Now) / 0.35 * 16
                        cx = cx + math.Rand(-Amp, Amp)
                        cy = cy + math.Rand(-Amp, Amp)
                    end
                    surface.SetDrawColor(255, 255, 255, 255)
                    surface.SetMaterial(DeathMat)
                    surface.DrawTexturedRectRotated(cx, cy, ScreenW * zoom, ScreenH * zoom, roll)
                    -- КРИТИЧНО: DeathMat (render target) остался привязанным к
                    -- поверхности. Без сброса миникарта во время смерти/тряски
                    -- рисуется содержимым DeathMat -> «серый треугольник» или
                    -- полное исчезновение. Возвращаем белый материал.
                    GMM.Maze.ResetSurfaceState()
                    -- интерфейс поверх, БЕЗ поворота/тряски
                    SafeRun("DrawHUD", GMM.Maze.DrawHUD)
                else
                    SafeRun("DrawOverlay", GMM.Maze.Draw)
                end
            end)
        end

        hook.Add("HUDShouldDraw", "gmm_Maze_HideHUD", function()
            if GMM.Maze.Current then return false end
        end)

        hook.Add("SpawnMenuOpen", "gmm_Maze_BlockSpawnMenu", function()
            if GMM.Maze.Current then return false end
        end)

        hook.Add("ContextMenuOpen", "gmm_Maze_BlockContextMenu", function()
            if GMM.Maze.Current then return false end
        end)

        hook.Add("ScoreboardShow", "gmm_Maze_BlockScoreboard", function()
            if GMM.Maze.Current then return false end
        end)
    end)()
end
-- <<<< [SECTION:CLIENT] <<<<