-- ######################################################################
-- LEVEL0 LIMBO (система допуска): объединено с лабиринтом в одном файле.
-- (AddCSLuaFile вызывается в бутстрапе аддона, здесь не нужен)
-- Неавторизованный игрок (нет gmm_terminal_access.txt / Level0Completed)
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

    hook.Add("PlayerDisconnected", "GMM_Limbo_Cleanup", function(Ply)
        UnauthorizedPlayers[Ply] = nil
        timer.Remove("GMM_KickTimer_" .. Ply:SteamID64())
    end)

    hook.Add("PlayerLoadout", "GMM_Level0_BlockLoadout", function(Ply)
        return true
    end)

    local DisallowSpawn = function(Ply) return false end
    hook.Add("PlayerSpawnProp", "GMM_BlockProps", DisallowSpawn)
    hook.Add("PlayerSpawnSENT", "GMM_BlockSENT", DisallowSpawn)
    hook.Add("PlayerSpawnSWEP", "GMM_BlockSWEP", DisallowSpawn)
    hook.Add("PlayerSpawnNPC", "GMM_BlockNPC", DisallowSpawn)
    hook.Add("PlayerSpawnVehicle", "GMM_BlockVehicles", DisallowSpawn)
    hook.Add("PlayerSpawnRagdoll", "GMM_BlockRagdolls", DisallowSpawn)
    hook.Add("PlayerSpawnEffect", "GMM_BlockEffects", DisallowSpawn)
    hook.Add("CanDrive", "GMM_BlockDrive", DisallowSpawn)
    hook.Add("CanProperty", "GMM_BlockProperty", DisallowSpawn)
    hook.Add("PlayerDeathThink", "GMM_Limbo_BlockRespawn", DisallowSpawn)
    hook.Add("PlayerCanPickupWeapon", "GMM_Limbo_BlockPickupWeapon", DisallowSpawn)
    hook.Add("PlayerCanPickupItem", "GMM_Limbo_BlockPickupItem", DisallowSpawn)
    hook.Add("PlayerUse", "GMM_Limbo_BlockUse", DisallowSpawn)
    hook.Add("CanPlayerSuicide", "GMM_Limbo_BlockSuicide", DisallowSpawn)
    hook.Add("PlayerNoClip", "GMM_Limbo_BlockNoclip", DisallowSpawn)

    hook.Add("StartCommand", "GMM_Limbo_ServerInputClear", function(Ply, Cmd)
        if not UnauthorizedPlayers[Ply] then return end
        Cmd:ClearMovement()
        Cmd:ClearButtons()
    end)

    hook.Add("PlayerSpawn", "GMM_Limbo_SpawnSuppress", function(Ply)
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

    local StartHorrorMusic = function()
        if MusicInitialized then return end
        -- лабиринт владеет аудио: GOLUFUNNY не запускаем, пока он активен
        if GMM.Maze and GMM.Maze.Active then return end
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
    GMM.Limbo.StopMusic = function()
        MusicInitialized = true
        if IsValid(HorrorMusicChannel) then
            HorrorMusicChannel:Stop()
        end
    end

    local UpdateHorrorMusic = function(ProgressFraction)
        if IsValid(HorrorMusicChannel) then
            local CurrentRate = Lerp(ProgressFraction ^ 1.4, 0.5, 2.0)
            local CurrentVolume = Lerp(ProgressFraction, 0.3, 1.0)

            HorrorMusicChannel:SetPlaybackRate(CurrentRate)
            HorrorMusicChannel:SetVolume(CurrentVolume)
        end
    end

    hook.Add("Think", "GMM_Limbo_AudioCrashStutter", function()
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

    local VerifyAuthorization = function()
        local HasCompleted = false

        if GMM and GMM.Func and GMM.Func.Level0Completed then
            HasCompleted = GMM.Func.Level0Completed()
        else
            HasCompleted = file.Exists("gmm_terminal_access.txt", "DATA")
        end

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
            net.Start(NetStatusString)
            net.WriteBool(true)
            net.SendToServer()
        end
    end

    hook.Add("InitPostEntity", "GMM_Limbo_CheckAuthOnInit", function()
        timer.Simple(0.5, function()
            VerifyAuthorization()
        end)
    end)

    timer.Simple(0.2, function()
        if not IsRestricted then
            VerifyAuthorization()
        end
    end)

    -- ==================================================================
    -- БЛОКИРОВКИ УПРАВЛЕНИЯ И КАМЕРЫ
    -- ==================================================================
    hook.Add("CreateMove", "GMM_Limbo_ClientBlockMove", function(Cmd)
        if not IsRestricted then return end

        Cmd:ClearMovement()
        Cmd:ClearButtons()
        Cmd:SetViewAngles(Angle(0, 0, 0))
    end)

    hook.Add("PlayerBindPress", "GMM_Limbo_BlockBinds", function(Ply, Bind, Pressed)
        if not IsRestricted then return end

        return true
    end)

    -- Блокировка Q-меню (спавнменю) для всех
    hook.Add("SpawnMenuOpen", "GMM_Limbo_BlockSpawnMenu", function()
        return false
    end)

    -- Блокировка C-меню (контекстного меню) для всех
    hook.Add("ContextMenuOpen", "GMM_Limbo_BlockContextMenu", function()
        return false
    end)

    hook.Add("ScoreboardShow", "GMM_Limbo_BlockScoreboard", function()
        return false
    end)

    hook.Add("HUDShouldDraw", "GMM_Limbo_HideAllHUD", function(Name)
        if not IsRestricted then return end

        return false
    end)

    hook.Add("CalcView", "GMM_Limbo_VoidCamera", function(Ply, Origin, Angles, Fov)
        if not IsRestricted then return end

        return {
            origin     = Vector(0, 0, -16000),
            angles     = Angle(0, 0, 0),
            fov        = 90,
            drawviewer = false
        }
    end)

    hook.Add("RenderScene", "GMM_Limbo_DisableWorldRendering", function(ViewOrigin, ViewAngles)
        if not IsRestricted then return end

        render.Clear(0, 0, 0, 255, true, true)
        return true
    end)

    -- ==================================================================
    -- ОТРИСОВКА ИНТЕРФЕЙСА И ДИНАМИЧЕСКИЙ ЗВУК
    -- ==================================================================
    hook.Add("DrawOverlay", "GMM_Limbo_HorrorWarningInterface", function()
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

        -- Фоновые металлические скрежеты
        if CurrentTime >= NextSoundTime then
            local HorrorSounds = {
                "woowz11/pavelzombie/voice1.wav",
                "woowz11/pavelzombie/voice2.wav",
                "woowz11/pavelzombie/voice3.wav",
                "woowz11/pavelzombie/voice4.wav",
                "woowz11/pavelzombie/voice5.wav",
                "woowz11/pavelzombie/voice6.wav",
                "woowz11/pavelzombie/voice7.wav",
                "woowz11/pavelzombie/voice8.wav",
                "woowz11/pavelzombie/voice9.wav",
                "woowz11/pavelzombie/voice10.wav",
                "woowz11/pavelzombie/voice11.wav",
                "woowz11/pavelzombie/voice12.wav",
                "woowz11/pavelzombie/voice13.wav",
                "woowz11/pavelzombie/voice14.wav",
                "woowz11/pavelzombie/voice15.wav",
                "woowz11/pavelzombie/voice16.wav",
                "woowz11/pavelzombie/voice17.wav",
                "woowz11/pavelzombie/voice18.wav",
                "woowz11/pavelzombie/voice19.wav",
                "woowz11/pavelzombie/voice20.wav",
            }
            surface.PlaySound(HorrorSounds[math.random(1, #HorrorSounds)])
            NextSoundTime = CurrentTime + math.Rand(0.1, 2)
        end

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

-- ######################################################################
-- DARKMAZE: скриптовый лабиринт
-- ######################################################################

--[[
    GMM Maze — полностью скриптовый лабиринт (без Hammer).

    Как работает:
      1. При загрузке карты сервер генерирует лабиринт со случайным сидом
         (детерминированный RNG Парка-Миллера: одинаковый сид = одинаковый лабиринт
         на сервере и на всех клиентах).
      2. Клиенты получают только сид (net "GMM_Maze_Init") и генерируют тот же
         лабиринт локально. Сид пишется слева сверху (BloodRaw).
      3. Мир не рисуется вообще: рендер — софтверный DDA-рейкаст по данным решётки
         (стены, пол, потолок, перспектива). Игроки живут в пустоте на z = -16000,
         карта в Hammer не нужна — подходит любая (хоть gm_construct).
      4. Движение: общий код коллизий (GMM.Maze.MoveStep) работает на сервере
         и в клиентском предсказании — управление без задержки.
      5. Лабиринт — ТОР: границы нет, край заворачивается на противоположную сторону.
      6. Неевклидовы узлы — бесшовные: лучи проходят сквозь них (поворачиваются и
         продолжают трассировку), поэтому за светящимся проходом виден реальный
         коридор. Игрок пересекает узел с сохранением боковой позиции.
      7. Другие игроки — тёмные силуэты с перекрытием стенами; красные глаза, если
         смотрят на тебя.
      8. Миникарта снизу справа: только где игрок БЫЛ (не то, что видел).
      9. Монстры (серверный ИИ, пиксель-арт биллборды): Писечник, Зомби Павла ТВ,
         Крайбёрд, Сраный Спанч (жирает следы), Тень (движется когда не смотришь),
         GOLU (ивент-гигант). Объекты: ТВ со статикой, стул, лампа, bombbox.
     10. ИСПЫТАНИЕ "DARKMAZE": найти 5 деталей (шестерня, лампа, плата, ядро,
         катушка), принести к Воротам -> доступ к WOOWZCORE (сервер пишет файл
         gmm_darkmaze_access.txt в DATA). У игрока здоровье; урон оставляет
         кровавые следы; смерть = телепорт в случайную точку.
     11. Чем дольше в лабиринте, тем сильнее распад: после ~6 минут стены
         переливаются глитчами, искажаются, пространство и небо плывут.
     12. Миникарта "heading-up": вращается карта, стрелка игрока всегда вверх.
     13. Объекты и часть монстров — настоящие 3D-модели (cam.Start3D), глючные
         сущности (Тень, GOLU, Спанч) — пиксель-арт. gmm_maze_models 1/0.
     14. Level0-лимбо ("ДОСТУП ЗАПРЕЩЁН") объединён в начале этого файла:
         без gmm_terminal_access.txt игрок получает экран и кик, лабиринт
         ему не показывается; с доступом — лабиринт глушит чужую музыку
         (WC2/амбиенты) и ставит плейлист WOOWZCORE (sound.PlayURL).

    Подключение: в bootstrap достаточно include("gmm/maze.lua").

    Конвары:
      gmm_maze_enabled   1/0  (сервер) — включить систему
      gmm_maze_seed      N    (сервер) — принудительный сид, 0 = случайный
      gmm_maze_monsters  1/0  (сервер) — монстры вкл/выкл
      gmm_maze_debug     -1   (клиент) — -1 авто, 0..1 фиксировать интенсивность
      gmm_maze_timescale 1    (клиент) — ускорение нарастания глюков для теста
      gmm_maze_models    1/0  (клиент) — 3D-модели вместо спрайтов (объекты/монстры)
      gmm_maze_rays      96   (клиент) — число колонок рейкаста, 32..160
]]

GMM      = GMM or {}
GMM.Maze = GMM.Maze or {}

GMM.Maze.Current = nil
GMM.Maze.Seed    = 0
GMM.Maze.Active  = false
GMM.Maze.Event   = { Index = 0, X = 0, Y = 0, Dir = 0 }

-- ======================================================================
-- ОБЩАЯ ЧАСТЬ: константы, генерация, рейкаст, порталы, коллизии
-- ======================================================================

local CellSize      = 128
local WallHeight    = 192
local EyeHeight     = 64
local MazeZ         = -16000
local GridW         = 32
local GridH         = 32
local LoopChance    = 0.07
local LinkCount     = 7
local SpawnCount    = 8
local PlayerRadius  = 16
local WalkSpeed     = 175
local SprintSpeed   = 300
local LinkCooldown  = 0.6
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
-- Биты стен ячейки БЕЗ внешних границ (граница — открытый тор)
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
    local Cells = {}
    local Vis   = {}

    for y = 1, GridH do
        local Row  = {}
        local VRow = {}
        for x = 1, GridW do
            Row[x]  = WALL_N + WALL_E + WALL_S + WALL_W
            VRow[x] = false
        end
        Cells[y] = Row
        Vis[y]   = VRow
    end

    local Stack = { { x = 0, y = 0 } }
    Vis[1][1] = true
    local VisitedCount = 1
    local Total = GridW * GridH

    while VisitedCount < Total and #Stack > 0 do
        local Top  = Stack[#Stack]
        local Open = {}
        for _, D in ipairs(DirList) do
            local V  = DirVec[D]
            local NX = Top.x + V.x
            local NY = Top.y + V.y
            if NX >= 0 and NY >= 0 and NX < GridW and NY < GridH and not Vis[NY + 1][NX + 1] then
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

    for y = 0, GridH - 1 do
        for x = 0, GridW - 1 do
            if x < GridW - 1 and Rand() < LoopChance then
                if bit.band(Cells[y + 1][x + 1], WALL_E) ~= 0 then
                    Cells[y + 1][x + 1] = Cells[y + 1][x + 1] - WALL_E
                    Cells[y + 1][x + 2] = Cells[y + 1][x + 2] - WALL_W
                end
            end
            if y < GridH - 1 and Rand() < LoopChance then
                if bit.band(Cells[y + 1][x + 1], WALL_S) ~= 0 then
                    Cells[y + 1][x + 1] = Cells[y + 1][x + 1] - WALL_S
                    Cells[y + 2][x + 1] = Cells[y + 2][x + 1] - WALL_N
                end
            end
        end
    end

    -- комнаты: вырезаем прямоугольные открытые области (не только коридоры)
    local RoomCount = 5
    for _ = 1, RoomCount do
        local RW = 3 + math.floor(Rand() * 3)  -- ширина 3..5
        local RH = 3 + math.floor(Rand() * 3)  -- высота 3..5
        local RX = 1 + math.floor(Rand() * (GridW - RW - 2))
        local RY = 1 + math.floor(Rand() * (GridH - RH - 2))
        for y = RY, RY + RH - 1 do
            for x = RX, RX + RW - 1 do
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
    end

    local Links  = {}
    local LinkAt = {}
    for i = 1, LinkCount do
        local Tries = 0
        local Done  = false
        while not Done and Tries < 60 do
            Tries = Tries + 1
            local X1  = math.floor(Rand() * GridW)
            local Y1  = math.floor(Rand() * GridH)
            local D1  = DirList[1 + math.floor(Rand() * 4)]
            local V1  = DirVec[D1]
            local NX1 = X1 + V1.x
            local NY1 = Y1 + V1.y
            local X2  = math.floor(Rand() * GridW)
            local Y2  = math.floor(Rand() * GridH)
            local D2  = DirList[1 + math.floor(Rand() * 4)]
            local V2  = DirVec[D2]
            local NX2 = X2 + V2.x
            local NY2 = Y2 + V2.y
            local FarEnough = math.abs(X2 - X1) + math.abs(Y2 - Y1) >= 12
            if NX1 >= 0 and NY1 >= 0 and NX1 < GridW and NY1 < GridH and
                    NX2 >= 0 and NY2 >= 0 and NX2 < GridW and NY2 < GridH and FarEnough then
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

    -- тупики (3+ стены) — места для Крайбёрда
    local DeadEnds = {}
    for y = 0, GridH - 1 do
        for x = 0, GridW - 1 do
            local B = Cells[y + 1][x + 1]
            local Cnt = 0
            if bit.band(B, WALL_N) ~= 0 then Cnt = Cnt + 1 end
            if bit.band(B, WALL_E) ~= 0 then Cnt = Cnt + 1 end
            if bit.band(B, WALL_S) ~= 0 then Cnt = Cnt + 1 end
            if bit.band(B, WALL_W) ~= 0 then Cnt = Cnt + 1 end
            if Cnt >= 3 then DeadEnds[#DeadEnds + 1] = { x, y } end
        end
    end

    -- объекты (детерминированы сидом -> клиент их перегенерирует)
    local Objects  = {}
    local ObjPlan  = { ENT_TV, ENT_TV, ENT_TV, ENT_CHAIR, ENT_CHAIR, ENT_CHAIR, ENT_LAMP, ENT_LAMP, ENT_BOX, ENT_BOX }
    for _, T in ipairs(ObjPlan) do
        local CX = math.floor(Rand() * GridW)
        local CY = math.floor(Rand() * GridH)
        local Yaw = math.floor(Rand() * 4) * 90
        Objects[#Objects + 1] = { Type = T, X = (CX + 0.5) * CellSize, Y = (CY + 0.5) * CellSize, Yaw = Yaw }
    end

    local Spawns = {}
    for i = 1, SpawnCount do
        local CX    = 0
        local CY    = 0
        local Tries = 0
        local Ok    = false
        while not Ok and Tries < 40 do
            Tries = Tries + 1
            CX = math.floor(Rand() * GridW)
            CY = math.floor(Rand() * GridH)
            Ok = true
            for _, S in ipairs(Spawns) do
                if math.abs(S[4] - CX) + math.abs(S[5] - CY) < 6 then Ok = false end
            end
        end
        Spawns[i] = { (CX + 0.5) * CellSize, (CY + 0.5) * CellSize, math.floor(Rand() * 4) * 90, CX, CY }
    end

    -- ворота: далеко от первого спавна, в ячейке с 2+ открытыми гранями
    local GateCX, GateCY = math.floor(GridW / 2), math.floor(GridH / 2)
    local GateFound = false
    for _ = 1, 200 do
        local CX = math.floor(Rand() * GridW)
        local CY = math.floor(Rand() * GridH)
        if math.abs(CX - Spawns[1][4]) + math.abs(CY - Spawns[1][5]) >= 20 then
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
    if not GateFound then
        -- гарантированный фолбэк: самая дальняя ячейка от первого спавна
        local BestD = -1
        for cy = 0, GridH - 1 do
            for cx = 0, GridW - 1 do
                local d = math.abs(cx - Spawns[1][4]) + math.abs(cy - Spawns[1][5])
                if d > BestD then
                    BestD = d
                    GateCX, GateCY = cx, cy
                end
            end
        end
    end
    local Gate = { X = (GateCX + 0.5) * CellSize, Y = (GateCY + 0.5) * CellSize, CX = GateCX, CY = GateCY }

    -- 5 деталей: подальше от спавна, друг от друга и от ворот (тупики в приоритете)
    local Parts = {}
    local UsedCells = {}
    UsedCells[GateCX .. "," .. GateCY] = true
    for i = 1, 5 do
        local PCX, PCY = nil, nil
        for _ = 1, 30 do
            local Cand
            if #DeadEnds > 0 and Rand() < 0.7 then
                Cand = DeadEnds[1 + math.floor(Rand() * #DeadEnds)]
            else
                Cand = { math.floor(Rand() * GridW), math.floor(Rand() * GridH) }
            end
            local K = Cand[1] .. "," .. Cand[2]
            if not UsedCells[K] and math.abs(Cand[1] - Spawns[1][4]) + math.abs(Cand[2] - Spawns[1][5]) >= 8 then
                local FarFromParts = true
                for _, PP in ipairs(Parts) do
                    if math.abs(PP.CX - Cand[1]) + math.abs(PP.CY - Cand[2]) < 7 then FarFromParts = false end
                end
                if FarFromParts then
                    PCX, PCY = Cand[1], Cand[2]
                    UsedCells[K] = true
                    break
                end
            end
        end
        if not PCX then
            PCX = math.floor(Rand() * GridW)
            PCY = math.floor(Rand() * GridH)
        end
        Parts[i] = { X = (PCX + 0.5) * CellSize, Y = (PCY + 0.5) * CellSize, CX = PCX, CY = PCY }
    end

    return {
        Seed     = Seed,
        W        = GridW,
        H        = GridH,
        Cells    = Cells,
        Links    = Links,
        LinkAt   = LinkAt,
        DeadEnds = DeadEnds,
        Objects  = Objects,
        Spawns   = Spawns,
        Gate     = Gate,
        Parts    = Parts,
    }
end

-- ----------------------------------------------------------------------
-- Портальный переход: сохраняет боковую позицию и поворачивает направление.
-- Возвращает: NewOX, NewOY, NewDX, NewDY, TurnDelta
-- ----------------------------------------------------------------------
GMM.Maze.PortalTransform = function(M, LinkIndex, EX, EY, EDir, CrossX, CrossY, DirX, DirY, Inset)
    local L = M.Links[LinkIndex]
    if not L then return CrossX, CrossY, DirX, DirY, 0 end
    local TX, TY, TDir
    if L.x1 == EX and L.y1 == EY and L.dir1 == EDir then
        TX, TY, TDir = L.x2, L.y2, L.dir2
    else
        TX, TY, TDir = L.x1, L.y1, L.dir1
    end

    -- боковая координата t вдоль входной грани (0..1)
    local T
    if EDir == WALL_E or EDir == WALL_W then
        T = (CrossY - EY * CellSize) / CellSize
    else
        T = (CrossX - EX * CellSize) / CellSize
    end
    if T < 0 then T = 0 elseif T > 1 then T = 1 end

    -- точка на выходной грани с тем же t
    local ExitX, ExitY
    if TDir == WALL_E then
        ExitX = (TX + 1) * CellSize
        ExitY = (TY + T) * CellSize
    elseif TDir == WALL_W then
        ExitX = TX * CellSize
        ExitY = (TY + T) * CellSize
    elseif TDir == WALL_N then
        ExitY = TY * CellSize
        ExitX = (TX + T) * CellSize
    else
        ExitY = (TY + 1) * CellSize
        ExitX = (TX + T) * CellSize
    end

    -- внутрь выходной ячейки = -DirVec[TDir]
    local IV    = DirVec[TDir]
    local NewOX = ExitX - IV.x * Inset
    local NewOY = ExitY - IV.y * Inset

    local Delta = Wrap180(DirAngle[DirOpp[TDir]] - DirAngle[EDir])
    local Rad   = math.rad(Delta)
    local CosD  = math.cos(Rad)
    local SinD  = math.sin(Rad)
    local NewDX = DirX * CosD - DirY * SinD
    local NewDY = DirX * SinD + DirY * CosD

    return NewOX, NewOY, NewDX, NewDY, Delta
end

-- ----------------------------------------------------------------------
-- DDA-рейкаст по решётке. Лучи проходят сквозь узлы (поворачиваются) и
-- заворачиваются через тор. SeenGrid (опц.) помечает просмотренные ячейки.
-- Возвращает: Dist, Side (0=X,1=Y), IsLink, HitX, HitY
-- ----------------------------------------------------------------------
GMM.Maze.CastRay = function(M, OX, OY, DX, DY, SeenGrid)
    local Accum = 0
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

        -- тор: заворот через границу (граница открыта)
        local Wrapped = false
        if CX < 0 then CX = M.W - 1 Wrapped = true
        elseif CX >= M.W then CX = 0 Wrapped = true end
        if CY < 0 then CY = M.H - 1 Wrapped = true
        elseif CY >= M.H then CY = 0 Wrapped = true end

        if SeenGrid and SeenGrid[CY + 1][CX + 1] == 0 then
            SeenGrid[CY + 1][CX + 1] = 1
        end

        if not Wrapped then
            local Bits = M.Cells[PY + 1][PX + 1]
            if bit.band(Bits, DBit) ~= 0 then
                return Accum + Dist, Side, false, PX, PY
            end
            local LI = M.LinkAt[LinkKey(PX, PY, DBit)]
            if LI then
                local CrossX = OX + DX * Dist
                local CrossY = OY + DY * Dist
                Accum = Accum + Dist
                OX, OY, DX, DY = GMM.Maze.PortalTransform(M, LI, PX, PY, DBit, CrossX, CrossY, DX, DY, 0.01)
                NeedInit = true
            end
        end
    end

    return TraceDistance, 0, false, -1, -1
end

-- ----------------------------------------------------------------------
-- Коллизии: движение по осям, скольжение, бесшовные узлы, тор
-- ----------------------------------------------------------------------
GMM.Maze.MoveAxis = function(M, PX, PY, Axis, Delta, Now, LastLink)
    local Tent = (Axis == 0) and PX + Delta or PY + Delta
    local Span = (Axis == 0) and M.W * CellSize or M.H * CellSize
    local Wrapped = Tent < 0 or Tent >= Span

    local NX, NY = PX, PY
    if Axis == 0 then NX = Tent else NY = Tent end

    if Wrapped then
        local W__ = (Tent % Span + Span) % Span
        if Axis == 0 then NX = W__ else NY = W__ end
        return NX, NY, false, LastLink
    end

    local OCX = math.floor(PX / CellSize)
    local OCY = math.floor(PY / CellSize)
    local CX  = math.floor(NX / CellSize)
    local CY  = math.floor(NY / CellSize)

    if CX == OCX and CY == OCY then
        return NX, NY, false, LastLink
    end

    local DBit
    if Axis == 0 then
        DBit = (CX > OCX) and WALL_E or WALL_W
    else
        DBit = (CY > OCY) and WALL_S or WALL_N
    end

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
            local NewX, NewY = GMM.Maze.PortalTransform(M, LinkIndex, OCX, OCY, DBit, CrossX, CrossY, 0, 0, Overshoot + 0.5)
            GMM.Maze.Event.Index = LinkIndex
            GMM.Maze.Event.X     = OCX
            GMM.Maze.Event.Y     = OCY
            GMM.Maze.Event.Dir   = DBit
            return NewX, NewY, true, Now
        end
        -- кулдаун: проход как стена
        if Axis == 0 then
            if CX > OCX then NX = (OCX + 1) * CellSize - PlayerRadius
            else NX = OCX * CellSize + PlayerRadius end
        else
            if CY > OCY then NY = (OCY + 1) * CellSize - PlayerRadius
            else NY = OCY * CellSize + PlayerRadius end
        end
        return NX, NY, false, LastLink
    end

    local Bits = M.Cells[OCY + 1][OCX + 1]
    if bit.band(Bits, DBit) ~= 0 then
        if Axis == 0 then
            if CX > OCX then NX = (OCX + 1) * CellSize - PlayerRadius
            else NX = OCX * CellSize + PlayerRadius end
        else
            if CY > OCY then NY = (OCY + 1) * CellSize - PlayerRadius
            else NY = OCY * CellSize + PlayerRadius end
        end
    end

    return NX, NY, false, LastLink
end

GMM.Maze.MoveStep = function(M, PX, PY, VX, VY, Dt, Now, LastLink)
    local NX, NY, HasLink, NewLast = GMM.Maze.MoveAxis(M, PX, PY, 0, VX * Dt, Now, LastLink)
    if HasLink then return NX, NY, true, NewLast end

    NX, NY, HasLink, NewLast = GMM.Maze.MoveAxis(M, NX, NY, 1, VY * Dt, Now, NewLast)
    if HasLink then return NX, NY, true, NewLast end

    -- дожим радиуса к внутренним стенам текущей ячейки (граница открыта)
    local CX   = math.floor(NX / CellSize)
    local CY   = math.floor(NY / CellSize)
    local Bits = InternalBits(M, CX, CY)
    local X0   = CX * CellSize
    local Y0   = CY * CellSize
    if bit.band(Bits, WALL_W) ~= 0 and NX < X0 + PlayerRadius then NX = X0 + PlayerRadius end
    if bit.band(Bits, WALL_E) ~= 0 and NX > X0 + CellSize - PlayerRadius then NX = X0 + CellSize - PlayerRadius end
    if bit.band(Bits, WALL_N) ~= 0 and NY < Y0 + PlayerRadius then NY = Y0 + PlayerRadius end
    if bit.band(Bits, WALL_S) ~= 0 and NY > Y0 + CellSize - PlayerRadius then NY = Y0 + CellSize - PlayerRadius end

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

-- ======================================================================
-- ДВИЖЕНИЕ: общий код для сервера и клиента (нативная предикция GMod)
-- ======================================================================

local Spawned       = {}
local LinkCooldowns = {}
local PendingTurns  = {}

hook.Add("Move", "GMM_Maze_Move", function(Ply, Mv)
    if not GMM.Maze.Current then return end
    if SERVER then
        if not Spawned[Ply] or not Ply:Alive() then return end
    else
        if Ply ~= LocalPlayer() or not Ply:Alive() then return end
    end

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

    local Yaw  = math.rad(Ply:EyeAngles().y)
    local CosY = math.cos(Yaw)
    local SinY = math.sin(Yaw)
    local VX   = (CosY * F + SinY * S) * Speed
    local VY   = (SinY * F - CosY * S) * Speed

    local Pos = Mv:GetOrigin()
    local NX, NY, HasLink, NewLast = GMM.Maze.MoveStep(
            GMM.Maze.Current, Pos.x, Pos.y, VX, VY,
            engine.TickInterval(), CurTime(), LinkCooldowns[Ply] or 0
    )
    LinkCooldowns[Ply] = NewLast

    Mv:SetOrigin(Vector(NX, NY, MazeZ + EyeHeight))
    Mv:SetVelocity(Vector(0, 0, 0))

    if HasLink and SERVER then
        PendingTurns[Ply] = true
    end
end)

hook.Add("FinishMove", "GMM_Maze_FinishMove", function(Ply, Mv)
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

    if SERVER and PendingTurns[Ply] then
        PendingTurns[Ply] = nil
        local Ev    = GMM.Maze.Event
        local Delta = GMM.Maze.LinkDelta(GMM.Maze.Current, Ev.Index, Ev.X, Ev.Y, Ev.Dir)
        Ply:SetEyeAngles(Angle(0, Ply:EyeAngles().y + Delta, 0))

        net.Start("GMM_Maze_Link")
        net.WriteInt(math.Round(Delta), 10)
        net.Send(Ply)
    end
end)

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

    local EnabledCVar  = CreateConVar("gmm_maze_enabled" , "1", FCVAR_ARCHIVE, "GMM: скриптовый лабиринт вкл/выкл")
    local SeedCVar     = CreateConVar("gmm_maze_seed"    , "0", FCVAR_ARCHIVE, "GMM: принудительный сид, 0 = случайный")
    local MonstersCVar = CreateConVar("gmm_maze_monsters", "1", FCVAR_ARCHIVE, "GMM: монстры вкл/выкл")

    GMM.Maze.ServerOn = false
    GMM.Maze.Entities = {}

    local NextEntID = 1

    -- состояние испытания
    local Health      = {}
    local LastHurt    = {}
    local Dying       = {}
    local Completed   = {}
    local PartsTakenS = {}
    local PartsLeft   = 5
    local GateActiveS = false

    -- ----------------------------------------------------------------------
    -- Генерация при загрузке карты
    -- ----------------------------------------------------------------------
    hook.Add("InitPostEntity", "GMM_Maze_Generate", function()
        if EnabledCVar:GetInt() == 0 then
            GMM.Maze.ServerOn = false
            return
        end
        GMM.Maze.ServerOn = true
        local Forced = SeedCVar:GetInt()
        if Forced > 0 then
            GMM.Maze.Seed = Forced
        else
            GMM.Maze.Seed = math.random(1, 99999999)
        end
        GMM.Maze.Current = GMM.Maze.Generate(GMM.Maze.Seed)
        PartsTakenS = {}
        PartsLeft   = 5
        GateActiveS = false
        Completed   = {}
        print("[GMM] Maze generated: seed [" .. GMM.Maze.Seed .. "], links [" .. #GMM.Maze.Current.Links .. "], deadends [" .. #GMM.Maze.Current.DeadEnds .. "]!")

        if MonstersCVar:GetInt() ~= 0 then
            GMM.Maze.SpawnMonsters()
            timer.Create("GMM_Maze_AI", 0.15, 0, GMM.Maze.AITick)
            timer.Create("GMM_Maze_Golu", 70, 0, GMM.Maze.GoluEvent)
        end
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
        for _, Ply in ipairs(player.GetAll()) do
            if Ply:Alive() then
                local P  = Ply:GetPos()
                local DX = P.x - X
                local DY = P.y - Y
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

    -- следующий шаг BFS от (sx,sy) к (tx,ty); возвращает ячейку или nil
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
                if OpenForMonster(M, Cur[1], Cur[2], D) then
                    local V  = DirVec[D]
                    local NX = Cur[1] + V.x
                    local NY = Cur[2] + V.y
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
        if NextEntID > 250 then NextEntID = 1 end -- ID в net 8 бит; старые уже мертвы
        local E = {
            ID = NextEntID, Type = Type,
            X = X, Y = Y, Yaw = Yaw or 0,
            State = 0, Speed = Speed or 0,
            CX = math.floor(X / CellSize), CY = math.floor(Y / CellSize),
            TX = nil, TY = nil,
            NextRepath = 0, LookTime = 0, NextGlitch = 0,
            TTL = TTL or 0, Born = CurTime(),
        }
        NextEntID = NextEntID + 1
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
    GMM.Maze.SpawnMonsters = function()
        local M = GMM.Maze.Current
        if not M then return end
        GMM.Maze.Entities = {}
        NextEntID = 1

        local Place = function(Type, Speed)
            local CX, CY, X, Y = RandomFarCell(M, 0, 0, -1)
            return SpawnEntity(Type, X, Y, math.random(0, 3) * 90, Speed)
        end

        Place(ENT_PISECHNIK, 150)
        Place(ENT_PISECHNIK, 150)
        Place(ENT_PAVEL, 200)
        Place(ENT_PAVEL, 200)
        Place(ENT_PAVEL, 200)
        Place(ENT_SPONGE, 30)
        Place(ENT_SHADOW, 260)
        Place(ENT_SHADOW, 260)

        -- Крайбёрды — в тупиках
        local DE = M.DeadEnds
        for i = 1, 2 do
            if #DE > 0 then
                local Pick = DE[math.random(1, #DE)]
                local X, Y = CellCenter(Pick[1], Pick[2])
                SpawnEntity(ENT_CRYBIRD, X, Y, math.random(0, 3) * 90, 0)
            end
        end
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
            timer.Simple(1.6, function()
                if not IsValid(Ply) then return end
                local M = GMM.Maze.Current
                if not M then return end
                local Spawns = M.Spawns
                local Sp = Spawns[math.random(1, #Spawns)]
                Ply:SetPos(Vector(Sp[1], Sp[2], MazeZ + EyeHeight))
                Ply:SetEyeAngles(Angle(0, math.random(0, 359), 0))
                Health[Ply] = 100
                Dying[Ply]  = nil
                net.Start("GMM_Maze_Respawn")
                net.Send(Ply)
            end)
        end
    end

    hook.Add("PlayerDisconnected", "GMM_Maze_Cleanup", function(Ply)
        Spawned[Ply]       = nil
        LinkCooldowns[Ply] = nil
        PendingTurns[Ply]  = nil
        Health[Ply]        = nil
        LastHurt[Ply]      = nil
        Dying[Ply]         = nil
        Completed[Ply]     = nil
    end)

    -- ----------------------------------------------------------------------
    -- ИИ-тик: движение монстров + синхронизация
    -- ----------------------------------------------------------------------
    GMM.Maze.AITick = function()
        if not GMM.Maze.ServerOn or not GMM.Maze.Current then return end
        local M   = GMM.Maze.Current
        local Now = CurTime()
        local Dt  = 0.15

        for ID, E in pairs(GMM.Maze.Entities) do
            -- удаление GOLU по TTL
            if E.TTL > 0 and Now - E.Born > E.TTL then
                GMM.Maze.Entities[ID] = nil
            else
                local T = E.Type

                if T == ENT_PISECHNIK then
                    -- сталкер: чует игрока через весь лабиринт, замирает под
                    -- взглядом, подкрадывается когда не смотришь
                    local Ply, D = NearestPlayer(E.X, E.Y, 99999)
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
                            if D < 900 then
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
                            else
                                E.TX = nil
                            end
                        end
                    else
                        E.State = 0
                        E.Frozen = false
                        E.TX = nil
                    end
                elseif T == ENT_PAVEL or T == ENT_SHADOW then
                    -- агрессоры: Павел чует игрока через весь лабиринт,
                    -- Тень охотится в радиусе 1600 (она и так быстрая)
                    local SenseRange = (T == ENT_PAVEL) and 99999 or 1600
                    local Ply, D = NearestPlayer(E.X, E.Y, SenseRange)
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
                        if Now >= E.NextRepath then
                            E.NextRepath = Now + 0.45
                            local PP  = Ply:GetPos()
                            local PCX = math.floor(PP.x / CellSize)
                            local PCY = math.floor(PP.y / CellSize)
                            E.TX, E.TY = NextStep(M, E.CX, E.CY, PCX, PCY)
                        end
                        -- удар: Павел бьёт часто, Тень — редко и больно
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
                    -- подошёл вплотную — улетает в другой тупик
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
                    -- цифровой бог давит рассудок аурой, пока виден
                    local Ply = NearestPlayer(E.X, E.Y, 300)
                    if Ply then DamagePlayer(Ply, 0.3) end
                elseif T == ENT_SPONGE then
                    -- медленно ползает, "убирает" (следы стирает клиент рядом с ним)
                    if not E.TX or (math.abs(E.X - CellCenter(E.TX, E.TY)) < 6) then
                        local Choices = {}
                        for _, D2 in ipairs(DirList) do
                            if OpenForMonster(M, E.CX, E.CY, D2) then Choices[#Choices + 1] = D2 end
                        end
                        if #Choices > 0 then
                            local D2 = Choices[math.random(1, #Choices)]
                            local V  = DirVec[D2]
                            E.CX, E.CY = E.CX + V.x, E.CY + V.y
                            E.TX, E.TY = E.CX, E.CY
                        end
                    end
                end

                -- движение к целевой ячейке (замершие не двигаются)
                local ShouldMove = E.TX and E.Speed > 0 and not E.Frozen
                if T == ENT_PISECHNIK and E.State == 1 then ShouldMove = false end
                if ShouldMove then
                    local GX, GY = CellCenter(E.TX, E.TY)
                    local DX = GX - E.X
                    local DY = GY - E.Y
                    local D  = math.sqrt(DX * DX + DY * DY)
                    if D < 4 then
                        E.TX, E.TY = nil, nil
                    else
                        local Step = E.Speed * Dt
                        if Step > D then Step = D end
                        E.X = E.X + DX / D * Step
                        E.Y = E.Y + DY / D * Step
                        E.Yaw = math.deg(math.atan2(DY, DX))
                    end
                end
            end
        end

        -- ----------------------------------------------------------------------
        -- Испытание: подбор деталей
        -- ----------------------------------------------------------------------
        for i = 1, #M.Parts do
            if not PartsTakenS[i] then
                local P = M.Parts[i]
                local Ply = NearestPlayer(P.X, P.Y, 45)
                if Ply then
                    PartsTakenS[i] = true
                    PartsLeft = PartsLeft - 1
                    net.Start("GMM_Maze_Part")
                    net.WriteUInt(i, 4)
                    net.Send(Ply)
                    HealPlayer(Ply, 25)
                    print("[GMM] Part [" .. (5 - PartsLeft) .. "/5] found by [" .. Ply:Nick() .. "]!")
                    if PartsLeft == 0 then
                        GateActiveS = true
                        net.Start("GMM_Maze_Gate")
                        net.WriteBool(true)
                        net.Broadcast()
                        print("[GMM] The Gate has awakened!")
                    end
                end
            end
        end

        -- ----------------------------------------------------------------------
        -- Испытание: вход в открытые Ворота -> доступ к WOOWZCORE
        -- ----------------------------------------------------------------------
        if GateActiveS then
            local G = M.Gate
            local Ply = NearestPlayer(G.X, G.Y, 55)
            if Ply and not Completed[Ply] then
                Completed[Ply] = true
                file.Write("gmm_darkmaze_access.txt", os.date("%Y-%m-%d %H:%M:%S") .. " | " .. Ply:Nick() .. " | " .. (Ply:SteamID64() or "?"))
                print("[GMM] Player [" .. Ply:Nick() .. "] completed DARKMAZE! Access file [gmm_darkmaze_access.txt] written!")
                net.Start("GMM_Maze_Win")
                net.Send(Ply)
                timer.Simple(10, function()
                    if not IsValid(Ply) or not GMM.Maze.Current then return end
                    local Sp = GMM.Maze.Current.Spawns[1]
                    Ply:SetPos(Vector(Sp[1], Sp[2], MazeZ + EyeHeight))
                    Ply:SetEyeAngles(Angle(0, Sp[3], 0))
                    Health[Ply] = 100
                    net.Start("GMM_Maze_Respawn")
                    net.Send(Ply)
                end)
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
        net.WriteUInt(Count, 6)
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
    hook.Add("PlayerInitialSpawn", "GMM_Maze_SendInit", function(Ply)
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
    -- Спавн игрока
    -- ----------------------------------------------------------------------
    hook.Add("PlayerSpawn", "GMM_Maze_PlayerSpawn", function(Ply)
        if not GMM.Maze.ServerOn or not GMM.Maze.Current then return end
        Ply:SetMoveType(MOVETYPE_WALK)
        Ply:SetGravity(0)
        Ply:StripWeapons()
        Ply:StripAmmo()
        local Spawns = GMM.Maze.Current.Spawns
        local Sp = Spawns[math.random(1, #Spawns)]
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
    hook.Add("PlayerLoadout", "GMM_Maze_BlockLoadout", function(Ply)
        if GMM.Maze.ServerOn then return true end
    end)
    local Disallow = function()
        if GMM.Maze.ServerOn then return false end
    end
    hook.Add("PlayerSpawnProp", "GMM_Maze_BlockProps", Disallow)
    hook.Add("PlayerSpawnSENT", "GMM_Maze_BlockSENT", Disallow)
    hook.Add("PlayerSpawnSWEP", "GMM_Maze_BlockSWEP", Disallow)
    hook.Add("PlayerSpawnNPC", "GMM_Maze_BlockNPC", Disallow)
    hook.Add("PlayerSpawnVehicle", "GMM_Maze_BlockVehicles", Disallow)
    hook.Add("PlayerSpawnRagdoll", "GMM_Maze_BlockRagdolls", Disallow)
    hook.Add("PlayerSpawnEffect", "GMM_Maze_BlockEffects", Disallow)
    hook.Add("CanDrive", "GMM_Maze_BlockDrive", Disallow)
    hook.Add("CanProperty", "GMM_Maze_BlockProperty", Disallow)
    hook.Add("PlayerNoClip", "GMM_Maze_BlockNoclip", Disallow)
end

-- ======================================================================
-- КЛИЕНТ: рейкаст-рендер, пиксель-арт сущности, миникарта, сид
-- ======================================================================
-- Весь клиент обёрнут в замыкание: лимит Lua — 200 локалей на функцию,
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
        local DebugIntensity = CreateClientConVar("gmm_maze_debug"    , "-1", false, false)
        local TimeScale      = CreateClientConVar("gmm_maze_timescale", "1" , false, false)
        local RayQuality     = CreateClientConVar("gmm_maze_rays"     , "96", false, false)
        local UseModels      = CreateClientConVar("gmm_maze_models"   , "1" , false, false)

        local RayCount     = math.Clamp(RayQuality:GetInt(), 32, 160)
        local DepthRise    = 14
        local DepthFall    = 4.5
        local FloorBands   = 22
        local CeilingBands = 10
        local GraceTime    = 20
        local BuildUpTime  = 480
        local MaxHallu     = 10
        local CircleSteps  = 40
        local AllowFlash   = true
        local AllowRunes   = true
        local AllowPhrases = true
        local PrintStride  = 26
        local PrintLife    = 60
        local PrintLimit   = 64
        local PrintLength  = 9
        local PrintWidth   = 4
        local PrintOffset  = 4.5
        local PiTwo        = math.pi * 2

        local TypeSpeck    = 1
        local TypeRing     = 2
        local TypeSpiral   = 3
        local TypeScribble = 4
        local TypeMoire    = 5
        local TypeMandala  = 6
        local TypeEye      = 7

        local Unlocks = {
            {TypeSpeck   , 0   },
            {TypeRing    , 0.08},
            {TypeSpiral  , 0.20},
            {TypeScribble, 0.28},
            {TypeMoire   , 0.38},
            {TypeMandala , 0.50},
            {TypeEye     , 0.62},
        }

        local Palette = {
            {225, 225, 240},
            {150, 200, 255},
            {200,  60,  80},
            {120, 230, 160},
            {255, 210,  90},
        }

        local Runes = { "Ж", "Щ", "Ф", "Ю", "Я", "Э", "†", "§", "Ø", "þ", "Ѫ", "¥" }

        local WallPhrases = {
            "ТЫ УЖЕ ЗДЕСЬ БЫЛ",
            "ЭТО ТУПИК",
            "НЕ СЮДА",
            "ОНО СЗАДИ",
            "ВЫХОД ДВИГАЕТСЯ",
            "НЕ СЧИТАЙ ШАГИ",
            "ОНО ЕСТ ТВОИ СЛЕДЫ",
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

        -- Спрайты живут в do-блоке и нужны только таблицам ниже: блок освобождает
        -- их локальные слоты (лимит Lua — 200 локалей на функцию, файл один).
        -- Наружу выходят только ENT_RENDER, PART_SPRITES и SPR_GATE.
        local ENT_RENDER, PART_SPRITES, SPR_GATE
        do
            local MakeSprite = function(Rows, Pal)
                return { Rows = Rows, Pal = Pal, H = #Rows, W = string.len(Rows[1]) }
            end

            local SPR_PISECHNIK = MakeSprite({
                "....KKKK....",
                "...KPPPPK...",
                "..KPPPPPPK..",
                "..KPdPPdPK..",
                "..KPPPPPPK..",
                "..KPPmmPPK..",
                "...KPPPPK...",
                "....KKKK....",
                "....KPPK....",
                "...KPPPPK...",
                "..KPPPPPPK..",
                "..KPPPPPPK..",
                "...KPPPPK...",
                "...KP..PK...",
                "...KP..PK...",
                "...KK..KK...",
            }, {
                K = { 20, 20, 25 },
                P = { 200, 195, 185 },
                d = { 10, 10, 12 },
                m = { 60, 40, 45 },
            })

            local SPR_PAVEL = MakeSprite({
                ".....AA.....",
                ".....AA.....",
                "...KKKKKK...",
                "..KGGGGGGK..",
                "..KGdGGdGK..",
                "..KGGGGGGK..",
                "..KSGGGGSK..",
                "..KGGmmGGK..",
                "...KGGGGK...",
                "..KGGSSGGK..",
                "..KGGGGGGK..",
                "..KSGGGGSK..",
                "...KGGGGK...",
                "...KG..GK...",
                "...KG..GK...",
                "...KK..KK...",
            }, {
                K = { 25, 25, 30 },
                G = { 110, 140, 90 },
                S = { 180, 180, 190 },
                A = { 150, 150, 160 },
                d = { 200, 30, 30 },
                m = { 40, 20, 20 },
            })

            local SPR_CRYBIRD = MakeSprite({
                "....KKKK....",
                "..KKBBBBKK..",
                ".KBBBBBBBBK.",
                ".KBWWBBWWBK.",
                ".KBWdBBWdBK.",
                ".KBBBBBBBBK.",
                "..KBBYYBBK..",
                "..KBBBBBBK..",
                "...KBBBBK...",
                "....KKKK....",
                "....K..K....",
            }, {
                K = { 25, 25, 35 },
                B = { 120, 130, 160 },
                W = { 230, 230, 235 },
                d = { 15, 15, 20 },
                Y = { 220, 180, 60 },
            })

            local SPR_SPONGE = MakeSprite({
                ".KKKKKKKKKK.",
                "KYYYYYYYYYYK",
                "KYhYYYYYYhYK",
                "KYYYYYYYYYYK",
                "KYddYYYYddYK",
                "KYYYYYYYYYYK",
                "KYhYYYYhYYYK",
                "KYYYYYYYYYYK",
                ".KKKKKKKKKK.",
            }, {
                K = { 60, 50, 20 },
                Y = { 210, 190, 60 },
                h = { 140, 120, 30 },
                d = { 30, 30, 30 },
            })

            local SPR_SHADOW = MakeSprite({
                "...KKKK...",
                "..KKKKKK..",
                "..KWKKWK..",
                "..KKKKKK..",
                "...KKKK...",
                "..KKKKKK..",
                ".KKKKKKKK.",
                ".KKKKKKKK.",
                ".KKKKKKKK.",
                "..KKKKKK..",
                "..KKKKKK..",
                "...KKKK...",
                "...KKKK...",
                "...K..K...",
                "...K..K...",
                "...K..K...",
                "...K..K...",
                "...K..K...",
                "...K..K...",
                "...KK.KK..",
            }, {
                K = { 8, 8, 12 },
                W = { 240, 240, 245 },
            })

            local SPR_GOLU = MakeSprite({
                "....RRRRRRRR....",
                "..RR........RR..",
                ".R..WWWWWWWW..R.",
                ".R.W........W.R.",
                "R.W..RRRRRR..W.R",
                "R.W.R......R.W.R",
                "R.W.R..dd..R.W.R",
                "R.W.R..dd..R.W.R",
                "R.W.R......R.W.R",
                "R.W..RRRRRR..W.R",
                ".R.W........W.R.",
                ".R..WWWWWWWW..R.",
                "..RR........RR..",
                "....RRRRRRRR....",
            }, {
                R = { 200, 30, 40 },
                W = { 230, 230, 235 },
                d = { 10, 10, 15 },
            })

            local SPR_TV = MakeSprite({
                ".KKKKKKKKKK.",
                "KSSSSSSSSSSK",
                "KSSSSSSSSSSK",
                "KSSSSSSSSSSK",
                "KSSSSSSSSSSK",
                "KSSSSSSSSSSK",
                ".KKKKKKKKKK.",
                "..K......K..",
                "..K......K..",
                "..KK....KK..",
            }, {
                K = { 40, 40, 45 },
                S = { 140, 140, 150 },
            })

            local SPR_CHAIR = MakeSprite({
                "..KK....",
                "..KWK...",
                "..KWK...",
                "..KWK...",
                "..KKKKK.",
                "..KWWWK.",
                "..KWWWK.",
                "..K...K.",
                "..K...K.",
                "..KK.KK.",
            }, {
                K = { 40, 28, 18 },
                W = { 120, 85, 50 },
            })

            local SPR_LAMP = MakeSprite({
                "..KK..",
                ".KYYK.",
                ".KYYK.",
                "..KK..",
                "..KK..",
                "..KK..",
                "..KK..",
                "..KK..",
                "..KK..",
                "..KK..",
                "..KK..",
                ".KKKK.",
                "KKKKKK",
            }, {
                K = { 60, 60, 65 },
                Y = { 255, 240, 180 },
            })

            local SPR_BOX = MakeSprite({
                "...KKKK...",
                "..KBBBBK..",
                ".KBBBBBBK.",
                ".KBrrBBBK.",
                ".KBBBBBBK.",
                ".KBBBBBBK.",
                "..KBBBBK..",
                "...KKKK...",
            }, {
                K = { 50, 35, 20 },
                B = { 140, 100, 55 },
                r = { 200, 40, 40 },
            })

            SPR_GATE = MakeSprite({
                "KKKKKKKKKKKKKKKK",
                "KWWWWWWWWWWWWWWK",
                "KWKIIIIIIIIIIKWK",
                "KWKIIIIIIIIIIKWK",
                "KWKIIIRRIIIIIKWK",
                "KWKIIIRRIIIIIKWK",
                "KWKIIIIIIIIIIKWK",
                "KWKIIIIIIIIIIKWK",
                "KWKIIIIIIIIIIKWK",
                "KWKIIIIIIIIIIKWK",
                "KWKIIIIIIIIIIKWK",
                "KWKIIIIIIIIIIKWK",
                "KWKIIIIIIIIIIKWK",
                "KWKIIIIIIIIIIKWK",
                "KWKIIIIIIIIIIKWK",
                "KWKIIIIIIIIIIKWK",
                "KWKIIIIIIIIIIKWK",
                "KWKIIIIIIIIIIKWK",
                "KWWWWWWWWWWWWWWK",
                "KKKKKKKKKKKKKKKK",
            }, {
                K = { 35, 35, 42 },
                W = { 130, 120, 100 },
                I = { 20, 22, 30 },
                R = { 160, 30, 35 },
            })

            local SPR_GEAR = MakeSprite({
                "...KKKK...",
                ".KKGGGGKK.",
                ".KGGGGGGK.",
                "KKGGKKGGKK",
                "KGGK..KGGK",
                "KGGK..KGGK",
                "KKGGKKGGKK",
                ".KGGGGGGK.",
                ".KKGGGGKK.",
                "...KKKK...",
            }, {
                K = { 40, 40, 45 },
                G = { 160, 165, 175 },
            })

            local SPR_TUBE = MakeSprite({
                "...KKKK...",
                "..KTTTTK..",
                "..KTTTTK..",
                "..KTffTK..",
                "..KTTTTK..",
                "..KTTTTK..",
                "...KKKK...",
                "...KBBK...",
                "..KBBBBK..",
                "..KKKKKK..",
            }, {
                K = { 40, 40, 45 },
                T = { 170, 200, 220 },
                f = { 255, 200, 120 },
                B = { 90, 80, 60 },
            })

            local SPR_BOARD = MakeSprite({
                "KKKKKKKKKK",
                "KPPPPPPPPK",
                "KPccPPccPK",
                "KPPPPPPPPK",
                "KPcPPPPcPK",
                "KPPPPPPPPK",
                "KPyyPPyyPK",
                "KPPPPPPPPK",
                "KKKKKKKKKK",
                "..........",
            }, {
                K = { 30, 30, 35 },
                P = { 60, 120, 70 },
                c = { 30, 30, 35 },
                y = { 220, 180, 80 },
            })

            local SPR_CORE = MakeSprite({
                "...KKKK...",
                "..KCCCCK..",
                ".KCCWWCCK.",
                ".KCWSSWCK.",
                ".KCWSSWCK.",
                ".KCCWWCCK.",
                "..KCCCCK..",
                "...KKKK...",
                "..........",
                "..........",
            }, {
                K = { 35, 35, 40 },
                C = { 90, 90, 100 },
                W = { 200, 200, 210 },
                S = { 255, 90, 60 },
            })

            local SPR_COIL = MakeSprite({
                "..........",
                ".KKKKKKKK.",
                ".KYYYYYYK.",
                ".KKKKKKKK.",
                ".KYYYYYYK.",
                ".KKKKKKKK.",
                ".KYYYYYYK.",
                ".KKKKKKKK.",
                ".KBBBBBBK.",
                ".KKKKKKKK.",
            }, {
                K = { 40, 35, 30 },
                Y = { 200, 120, 60 },
                B = { 80, 70, 55 },
            })

            PART_SPRITES = { SPR_GEAR, SPR_TUBE, SPR_BOARD, SPR_CORE, SPR_COIL }

            ENT_RENDER = {
                [1]  = { SPR_PISECHNIK, 72, 45, ANIM_NONE    },
                [2]  = { SPR_PAVEL    , 72, 45, ANIM_STATIC  },
                [3]  = { SPR_CRYBIRD  , 40, 48, ANIM_NONE, true }, -- true = слёзы
                [4]  = { SPR_SPONGE   , 38, 52, ANIM_NONE    },
                [5]  = { SPR_SHADOW   , 95, 40, ANIM_NONE    },
                [6]  = { SPR_GOLU     , 140, 140, ANIM_GOLU  },
                [7]  = { SPR_TV       , 42, 50, ANIM_STATIC  },
                [8]  = { SPR_CHAIR    , 40, 34, ANIM_NONE    },
                [9]  = { SPR_LAMP     , 60, 24, ANIM_FLICKER },
                [10] = { SPR_BOX      , 30, 42, ANIM_NONE    },
            }
        end

        -- ----------------------------------------------------------------------
        -- Внутреннее состояние
        -- ----------------------------------------------------------------------
        local Depth        = {}
        local SideHit      = {}
        local LinkHit      = {}
        local Hallucinations = {}
        local Footprints   = {}
        local PlayerSmooth = {}
        local RemoteEnts   = {}   -- сущности от сервера (с интерполяцией)
        local Explored     = {}   -- миникарта: 0 нет, 1 посещено

        GMM.Maze.Footprints = Footprints
        GMM.Maze.Health     = 100

        -- состояние испытания
        local PartsTaken     = {}
        local GateActive     = false
        local BleedUntil     = 0
        local HitFlashUntil  = 0
        local DeathUntil     = 0
        local WinUntil       = 0
        local PartFlashUntil = 0
        local PartFlashText  = ""
        local GateFlashUntil = 0
        local LastFramePos   = nil
        local Collapse       = 0  -- фаза распада пространства (0..1)

        local PartNames = { "ШЕСТЕРНЯ", "ЛАМПА", "ПЛАТА", "ЯДРО", "КАТУШКА" }

        local OffCos   = {}
        local OffSin   = {}
        local OffAngle = {}
        for i = 1, RayCount do
            Depth[i] = TraceDistance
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

        local NextSpawn   = 0
        local FlashUntil  = 0
        local NextNarrow  = 0
        local NarrowUntil = 0

        local LastPrintPos  = nil
        local PrintSide     = 1
        local NextFakeTrack = 0

        local PaintR = 255
        local PaintG = 255
        local PaintB = 255
        local PaintA = 255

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
            for y = 1, M.H do
                local Row = {}
                for x = 1, M.W do Row[x] = 0 end
                Explored[y] = Row
            end
        end

        -- ----------------------------------------------------------------------
        -- Сеть
        -- ----------------------------------------------------------------------
        -- ----------------------------------------------------------------------
        -- Допуск level0: та же проверка, что у лимбо (объединён выше в этом файле).
        -- Музыка лабиринта и захват аудио — только для валидных игроков;
        -- невалидного лимбо забирает сам (экран, GOLUFUNNY, кик).
        -- ----------------------------------------------------------------------
        local AudioAllowed = false
        local HasLevel0Access = function()
            if GMM and GMM.Func and GMM.Func.Level0Completed then
                return GMM.Func.Level0Completed() and true or false
            end
            return file.Exists("gmm_terminal_access.txt", "DATA")
        end

        -- ----------------------------------------------------------------------
        -- Музыка: плейлист WOOWZCORE с woowzsite, треки переключаются по очереди
        -- ----------------------------------------------------------------------
        local MusicBase = "https://woowz11.github.io/woowzsite/source/woowzcore/musics/"
        local MusicTracks = {
            "Art Fact - Whom Are You Dancing For_.mp3",
            "Avith Ortega - Betrayal.mp3",
            "Avith Ortega - Dopamine for Her Professing - Edit.mp3",
            "Avith Ortega - Leisure Time.mp3",
            "Betatrip - useless.mp3",
            "Blod Besvimelse - Misanthrop.mp3",
            "CXRGI - weeping (Slowed).mp3",
            "Constant Smiles - Restlessness (I Dont Sleep Well).mp3",
        }
        local MusicChannel     = nil
        local MusicIndex       = 0
        local MusicNextTime    = 0
        local MusicRequestedAt = 0
        local MusicFailCount   = 0
        local MusicRequestId   = 0
        local MusicPending     = false

        local URLEncode = function(Str)
            Str = string.gsub(Str, " ", "%%20")
            Str = string.gsub(Str, "%(", "%%28")
            Str = string.gsub(Str, "%)", "%%29")
            Str = string.gsub(Str, "'", "%%27")
            return Str
        end

        local StopMusic = function()
            MusicRequestId = MusicRequestId + 1 -- инвалидировать незавершённые запросы
            MusicPending = false
            if IsValid(MusicChannel) then MusicChannel:Stop() end
            MusicChannel = nil
        end

        local MusicCallback = function(Name, MyId)
            return function(Ch, ErrID, ErrName)
                -- устаревший запрос (трек уже сменили) — этот канал не нужен
                if MyId ~= MusicRequestId then
                    if IsValid(Ch) then Ch:Stop() end
                    return
                end
                MusicPending = false
                if not IsValid(Ch) then
                    print("[GMM] [ERROR] FAILED music track [" .. Name .. "]: " .. tostring(ErrID) .. " " .. tostring(ErrName) .. "!")
                    MusicNextTime = RealTime() + 6 -- не загрузился — дальше через паузу
                    MusicFailCount = MusicFailCount + 1
                    return
                end
                if IsValid(MusicChannel) then MusicChannel:Stop() end
                MusicChannel = Ch
                MusicFailCount = 0
                Ch:SetVolume(0.5)
                Ch:Play()
                local Len = Ch:GetLength()
                MusicNextTime = RealTime() + (Len > 0 and Len or 240) + 1
                print("[GMM] Music: now playing [" .. Name .. "]")
            end
        end

        local PlayTrack = function(Idx)
            StopMusic()
            if #MusicTracks == 0 then return end
            if not Idx then Idx = math.random(1, #MusicTracks) end
            MusicIndex = ((Idx - 1) % #MusicTracks) + 1
            local Name = MusicTracks[MusicIndex]

            -- локальный файл sound/woowz11/woowzcore/<трек>.mp3 имеет приоритет
            -- над URL (на случай, если сеть недоступна)
            local LocalPath = "woowz11/woowzcore/" .. Name
            MusicRequestedAt = RealTime()
            MusicRequestId = MusicRequestId + 1
            local MyId = MusicRequestId
            MusicPending = true
            -- пока трек грузится, новые НЕ запускаем (иначе наложится 5 штук)
            MusicNextTime = RealTime() + 15

            if file.Exists(LocalPath, "GAME") then
                sound.PlayFile("sound/" .. LocalPath, "noblock", MusicCallback(Name, MyId))
            else
                -- URL стримится через sound.PlayURL: sound.PlayFile не умеет https
                -- (падает с BASS_ERROR_FILEOPEN)
                sound.PlayURL(MusicBase .. URLEncode(Name), "noblock", MusicCallback(Name, MyId))
            end
        end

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
            hook.Remove("InitPostEntity" , "GMM_Limbo_CheckAuthOnInit")
            hook.Remove("Think"          , "GMM_Limbo_AudioCrashStutter")
            hook.Remove("CreateMove"      , "GMM_Limbo_ClientBlockMove")
            hook.Remove("PlayerBindPress" , "GMM_Limbo_BlockBinds")
            hook.Remove("SpawnMenuOpen"   , "GMM_Limbo_BlockSpawnMenu")
            hook.Remove("ContextMenuOpen" , "GMM_Limbo_BlockContextMenu")
            hook.Remove("ScoreboardShow"  , "GMM_Limbo_BlockScoreboard")
            hook.Remove("HUDShouldDraw"   , "GMM_Limbo_HideAllHUD")
            hook.Remove("CalcView"        , "GMM_Limbo_VoidCamera")
            hook.Remove("RenderScene"     , "GMM_Limbo_DisableWorldRendering")
            hook.Remove("DrawOverlay"     , "GMM_Limbo_HorrorWarningInterface")
            -- музыка WC2: именованный таймер снимается, net-хэндлер перехватывается
            -- (серверный sync-бродкаст больше не перезапустит чужой трек),
            -- команда переключения тоже убирается. Всё в pcall — модуль WC2
            -- может отсутствовать, и его net-строка тогда не зарегистрирована.
            timer.Remove("gmm_WoowzCoreUnityLevel0_AmbientLoop")
            hook.Remove("InitPostEntity", "gmm_WoowzCoreUnityLevel0_AmbientInit")
            pcall(function() net.Receive("gmm_WC2_SyncMusic", function() end) end)
            pcall(function() concommand.Remove("gmm_woowzcore_music_next") end)
            if GMM.Limbo and GMM.Limbo.StopMusic then GMM.Limbo.StopMusic() end
            RunConsoleCommand("stopsound")
        end

        net.Receive("GMM_Maze_Init", function()
            GMM.Maze.Seed    = net.ReadUInt(32)
            GMM.Maze.Current = GMM.Maze.Generate(GMM.Maze.Seed)
            GMM.Maze.StartTime = 0
            ResetExplored()
            RebuildLinkCells()
            PartsTaken = {}
            GateActive = false
            GMM.Maze.Health = 100
            BleedUntil = 0
            DeathUntil = 0
            WinUntil   = 0
            LastFramePos = nil
            GMM.Maze.Active = true
            -- глушим HorrorMusic прямо в лимбо (GOLUFUNNY мог завестись раньше)
            if GMM.Limbo and GMM.Limbo.StopMusic then GMM.Limbo.StopMusic() end
            -- захват аудио и плейлист — только с level0-доступом
            AudioAllowed = HasLevel0Access()
            if AudioAllowed then
                KillForeignAudio()
                PlayTrack()
                -- контрольный выстрел: WC2/амбиенты могут пережить stopsound
                timer.Simple(1.0, KillForeignAudio)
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
            if GMM.Maze.Health <= 0 then DeathUntil = RealTime() + 1.6 end
        end)

        net.Receive("GMM_Maze_Heal", function()
            GMM.Maze.Health = math.min(100, GMM.Maze.Health + net.ReadUInt(8))
        end)

        net.Receive("GMM_Maze_Respawn", function()
            GMM.Maze.Health = 100
            BleedUntil = 0
            DeathUntil = 0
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
        end)

        net.Receive("GMM_Maze_Gate", function()
            GateActive = net.ReadBool()
            if GateActive then GateFlashUntil = RealTime() + 4 end
        end)

        net.Receive("GMM_Maze_Win", function()
            WinUntil = RealTime() + 9
        end)

        net.Receive("GMM_Maze_Link", function()
            local Delta = net.ReadInt(10)
            local Ply = LocalPlayer()
            if IsValid(Ply) then
                Ply:SetEyeAngles(Angle(0, Ply:EyeAngles().y + Delta, 0))
            end
            GMM.Maze.LoopPulseUntil = RealTime() + 0.7
        end)

        net.Receive("GMM_Maze_Ents", function()
            local Count = net.ReadUInt(6)
            local Now = RealTime()
            for i = 1, Count do
                local ID    = net.ReadUInt(8)
                local Type  = net.ReadUInt(5)
                local X     = net.ReadFloat()
                local Y     = net.ReadFloat()
                local Yaw   = net.ReadFloat()
                local State = net.ReadUInt(2)
                local E = RemoteEnts[ID]
                if not E then
                    E = { X = X, Y = Y, Yaw = Yaw, TX = X, TY = Y, TYaw = Yaw }
                    RemoteEnts[ID] = E
                end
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
            surface.SetDrawColor(PaintR, PaintG, PaintB, PaintA * Mult)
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

        Painters[TypeSpeck] = function(X, Y, Size, T, Seed__, Rot, Path, Now)
            SetPaint(1)
            for i = 1, 7 do
                local A = Hash(Seed__, i) * PiTwo + Now * (Hash(Seed__, i + 9) - 0.5)
                local D = Hash(Seed__, i + 20) * Size * 0.5
                local S = 2 + Hash(Seed__, i + 30) * 6
                surface.DrawRect(X + math.cos(A) * D, Y + math.sin(A) * D, S, S)
            end
        end

        Painters[TypeRing] = function(X, Y, Size, T, Seed__, Rot, Path, Now)
            for i = 0, 3 do
                local Phase = (T * 1.5 + i * 0.25) % 1
                SetPaint(1 - Phase)
                DrawCircleLines(X, Y, Size * (0.1 + Phase))
            end
        end

        Painters[TypeSpiral] = function(X, Y, Size, T, Seed__, Rot, Path, Now)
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

        Painters[TypeScribble] = function(X, Y, Size, T, Seed__, Rot, Path, Now)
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

        Painters[TypeMoire] = function(X, Y, Size, T, Seed__, Rot, Path, Now)
            local Spin = Rot + Now * 0.15
            SetPaint(0.8)
            DrawLineLayer(X, Y, Size, Spin, 10)
            DrawLineLayer(X, Y, Size, Spin + 0.06 + math.sin(Now * 0.7 + Seed__) * 0.05, 10)
        end

        Painters[TypeMandala] = function(X, Y, Size, T, Seed__, Rot, Path, Now)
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

        Painters[TypeEye] = function(X, Y, Size, T, Seed__, Rot, Path, Now)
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

        local GetIntensity = function(Now)
            local Debug = DebugIntensity:GetFloat()
            if Debug >= 0 then return math.Clamp(Debug, 0, 1) end
            local Elapsed  = (Now - GMM.Maze.StartTime) * TimeScale:GetFloat()
            local Progress = math.Clamp((Elapsed - GraceTime) / BuildUpTime, 0, 1)
            return Progress ^ 1.3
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

            if Type == TypeEye and Intensity > 0.35 and math.random() < 0.6 then
                local CenterDist = Depth[math.ceil(RayCount * 0.5)] or 200
                if CenterDist < 40 then CenterDist = 40 end
                Size = ((WallHeight * 0.6) / CenterDist) * FocalPixels * math.Rand(0.5, 1.0)
                X    = ScreenW * 0.5 + math.Rand(-70, 70)
                Y    = HorizonY + math.Rand(-30, 30)
            end

            local Life = math.Rand(2.5, 6) * Lerp(Intensity, 1, 1.5)
            local Path = nil
            if Type == TypeScribble then Path = MakePath(Size) end

            Hallucinations[#Hallucinations + 1] = {
                Type, X, Y, Size, Now, Life,
                math.Rand(1, 1000), math.Rand(0, PiTwo), Path,
            }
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

            -- глушим базовые амбиенты GMM (GMM_C.Environment): музыка/гул карты
            -- с большим радиусом (например, ManiyaVelichiaGOLUFUNNY) перебивает плейлист
            if GMM_C and GMM_C.Environment and GMM_C.Environment.AmbientSounds then
                local Amb = GMM_C.Environment.AmbientSounds
                for i = 1, #Amb do
                    local Ch = Amb[i][1]
                    if IsValid(Ch) then Ch:SetVolume(0) end
                end
            end

            -- музыка: следующий трек по окончании текущего; самовосстановление,
            -- если канал убит извне (например, нашим же stopsound)
            if AudioAllowed and #MusicTracks > 0 then
                -- зависший запрос (сеть не ответила) — сбросить и попробовать дальше
                if MusicPending and RealTime() - MusicRequestedAt > 20 then
                    MusicPending = false
                    MusicFailCount = MusicFailCount + 1
                    MusicNextTime = RealTime()
                end
                if not MusicPending then
                    if RealTime() >= MusicNextTime then
                        PlayTrack(MusicIndex + 1)
                    elseif IsValid(MusicChannel) and MusicChannel:GetState() == GMOD_CHANNEL_STOPPED and RealTime() < MusicNextTime - 2 and RealTime() - MusicRequestedAt > 4 then
                        -- канал именно ОСТАНОВЛЕН (буферизацию STALLED не трогаем,
                        -- иначе цикл рестартов) и с момента запроса прошло > 4 сек
                        if MusicFailCount >= 2 then
                            MusicFailCount = 0
                            PlayTrack(MusicIndex + 1) -- трек упорно падает — следующий
                        else
                            PlayTrack(MusicIndex)
                        end
                    end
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
            ViewYawRad = math.rad(Ang.y)
            ViewCos    = math.cos(ViewYawRad)
            ViewSin    = math.sin(ViewYawRad)
            ViewX      = Eye.x
            ViewY      = Eye.y
            ViewZ      = Eye.z

            -- ----------------------------------------------------------------------
            -- DDA-лучи (проходят сквозь узлы и тор).
            -- Глубина: в начале силуэт строится МГНОВЕННО, а чем дольше играешь,
            -- тем плавнее становятся стены (инерция нарастает за 2 минуты).
            -- ----------------------------------------------------------------------
            local SmoothK = math.Clamp((Now - GMM.Maze.StartTime) / 480, 0, 1) -- плавность нарастает за 8 минут
            local RiseNow = Lerp(SmoothK, 120, DepthRise)
            local FallNow = Lerp(SmoothK, 120, DepthFall)

            for i = 1, RayCount do
                local DX = ViewCos * OffCos[i] + ViewSin * OffSin[i]
                local DY = ViewSin * OffCos[i] - ViewCos * OffSin[i]
                local Dist, Side, IsLink = GMM.Maze.CastRay(M, ViewX, ViewY, DX, DY)
                local Target = Dist * OffCos[i]
                if Target > TraceDistance then Target = TraceDistance end
                local Current = Depth[i]
                local Speed   = FallNow
                if Target < Current then Speed = RiseNow end
                Depth[i]   = Current + (Target - Current) * math.min(Dt * Speed, 1)
                SideHit[i] = Side
                LinkHit[i] = IsLink
            end

            -- миникарта: только где игрок БЫЛ (не то, что видел)
            local PCX = math.floor(ViewX / CellSize)
            local PCY = math.floor(ViewY / CellSize)
            PCX = ((PCX % M.W) + M.W) % M.W
            PCY = ((PCY % M.H) + M.H) % M.H
            if Explored[PCY + 1] then Explored[PCY + 1][PCX + 1] = 1 end

            GMM.Maze.InDeadEnd = Depth[math.ceil(RayCount * 0.5)] < CellSize * 1.15

            -- ----------------------------------------------------------------------
            -- Интенсивность, галлюцинации и фаза распада пространства
            -- ----------------------------------------------------------------------
            local Intensity = GetIntensity(Now)
            GMM.Maze.Intensity = Intensity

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
                local K = math.min(1, Dt * 8)
                E.X   = E.X + (E.TX - E.X) * K
                E.Y   = E.Y + (E.TY - E.Y) * K
                E.Yaw = E.Yaw + (E.TYaw - E.Yaw) * K
                if E.Type == 4 then -- ENT_SPONGE
                    for i = #Footprints, 1, -1 do
                        local FP = Footprints[i]
                        local DX = FP[1] - E.X
                        local DY = FP[2] - E.Y
                        if DX * DX + DY * DY < 70 * 70 then
                            table.remove(Footprints, i)
                        end
                    end
                end
            end

            -- ----------------------------------------------------------------------
            -- Следы: движение определяем по дельте позиции. GetVelocity() обнулён
            -- нашим же Move-хуком, а OnGround() в пустоте всегда false — поэтому
            -- старые условия никогда не срабатывали.
            -- ----------------------------------------------------------------------
            local Pos     = Ply:GetPos()
            local Moving  = false
            local MoveYaw = 0
            if LastFramePos then
                local DXf = Pos.x - LastFramePos[1]
                local DYf = Pos.y - LastFramePos[2]
                local MoveSq = DXf * DXf + DYf * DYf
                if MoveSq > 10000 then
                    -- телепорт / узел / смерть: след через всю карту не оставляем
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
                Footprints[#Footprints + 1] = {
                    Pos.x + SinA * PrintOffset * PrintSide,
                    Pos.y - CosA * PrintOffset * PrintSide,
                    Pos.z + 1, MoveYaw, 0, Now, Bleeding,
                }
                if #Footprints > PrintLimit then table.remove(Footprints, 1) end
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
                            ViewZ - EyeHeight + 1, ViewYawRad, 1, Now, 0,
                        }
                    end
                    while #Footprints > PrintLimit do table.remove(Footprints, 1) end
                end
            end

            for i = #Footprints, 1, -1 do
                if Now - Footprints[i][6] > PrintLife then table.remove(Footprints, i) end
            end

            if Intensity > 0.25 and Now >= NextNarrow then
                NarrowUntil = Now + 0.7
                NextNarrow  = Now + math.Rand(10, 24) * Lerp(Intensity, 1.6, 0.7)
            end
        end

        -- ----------------------------------------------------------------------
        -- Отрисовка пиксель-арт спрайта (биллборд, перекрытие стенами, LOD)
        -- ----------------------------------------------------------------------
        local DrawSprite = function(Spr, WX, WY, WorldH, WorldW, Anim, Now, Seed, State, ZOff, Tears)
            ZOff = ZOff or 0
            local RX = WX - ViewX
            local RY = WY - ViewY
            local Forward = RX * ViewCos + RY * ViewSin
            if Forward < 20 or Forward > TraceDistance then return end

            local Right = RX * ViewSin - RY * ViewCos
            local SX = ScreenW * 0.5 + (Right / Forward) * FocalPixels
            local FeetY = HorizonY + ((ViewZ - (MazeZ + ZOff)) / Forward) * FocalPixels
            local TopY  = HorizonY + ((ViewZ - (MazeZ + ZOff + WorldH)) / Forward) * FocalPixels
            local HalfW = (WorldW * 0.5 / Forward) * FocalPixels

            if SX + HalfW < 0 or SX - HalfW > ScreenW then return end

            local ColW = ScreenW / RayCount
            local CenterCi = math.floor(SX / ColW)
            if CenterCi >= 1 and CenterCi <= RayCount and Forward >= Depth[CenterCi] - 2 then
                return -- целиком за стеной
            end

            local Step = 1
            if Forward > 620 then Step = 2 end

            local Rows = Spr.Rows
            local Pal  = Spr.Pal
            local Hn   = Spr.H
            local Wn   = Spr.W
            local px = (HalfW * 2) / Wn
            local py = (FeetY - TopY) / Hn

            for r = 1, Hn, Step do
                local Row = Rows[r]
                local RowOff = 0
                if Anim == ANIM_STATIC and State == 1 then
                    if Hash(r, math.floor(Now * 9) + Seed) > 0.82 then
                        RowOff = math.random(-4, 4)
                    end
                end
                for c = 1, Wn, Step do
                    local Ch = string.sub(Row, c, c)
                    if Ch ~= "." then
                        local Col = Pal[Ch]
                        if Col then
                            local CR, CG, CB = Col[1], Col[2], Col[3]
                            local CA = Col[4] or 255
                            if Anim == ANIM_STATIC and Ch == "S" then
                                local V = math.random(50, 230)
                                CR, CG, CB = V, V, V
                            elseif Anim == ANIM_FLICKER and Ch == "Y" then
                                local F = 0.55 + 0.45 * math.sin(Now * 11 + Seed * 3)
                                if math.random() < 0.05 then F = 0.15 end
                                CR, CG, CB = CR * F, CG * F, CB * F
                            elseif Anim == ANIM_GOLU then
                                CA = CA * (0.6 + 0.4 * math.sin(Now * 3.5 + Seed))
                            elseif Anim == ANIM_GATE then
                                if Ch == "I" then
                                    if State == 1 then
                                        local Wv = 0.5 + 0.5 * math.sin(Now * 3 + (c + r) * 0.7 + Seed)
                                        CR, CG, CB = 130 + 125 * Wv, 95 + 105 * Wv, 40 + 70 * Wv
                                    else
                                        local Fl = 0.6 + 0.4 * math.sin(Now * 1.7 + Seed)
                                        CR, CG, CB = 26 * Fl, 28 * Fl, 40 * Fl
                                    end
                                elseif Ch == "R" then
                                    if State == 1 then
                                        CR, CG, CB = 255, 232, 160
                                    else
                                        local Pl = 0.5 + 0.5 * math.sin(Now * 2.4)
                                        CR, CG, CB = 110 + 130 * Pl, 22, 28
                                    end
                                end
                            end
                            local WXp = SX - HalfW + ((c - 0.5) / Wn) * HalfW * 2 + RowOff
                            local WYp = TopY + ((r - 0.5) / Hn) * (FeetY - TopY)
                            local ci = math.floor(WXp / ColW)
                            if ci >= 1 and ci <= RayCount and Forward < Depth[ci] - 2 then
                                surface.SetDrawColor(CR, CG, CB, CA)
                                surface.DrawRect(WXp - px * 0.5, WYp - py * 0.5, px * Step + 0.5, py * Step + 0.5)
                            end
                        end
                    end
                end
            end

            -- слёзы Крайбёрда (флаг из ENT_RENDER)
            if Tears then
                local TearY = TopY + ((FeetY - TopY) * 0.32) + ((Now * 26 + Seed * 7) % ((FeetY - TopY) * 0.3))
                local ci = math.floor(SX / ColW)
                if ci >= 1 and ci <= RayCount and Forward < Depth[ci] - 2 then
                    surface.SetDrawColor(140, 190, 255, 220)
                    surface.DrawRect(SX - HalfW * 0.45, TearY, 3, 5)
                    surface.DrawRect(SX + HalfW * 0.45, TearY + 6, 3, 5)
                end
            end

            -- свечение лампы
            if Anim == ANIM_FLICKER then
                local Glow = 0.5 + 0.5 * math.sin(Now * 11 + Seed * 3)
                local GX = SX
                local GY = TopY + (FeetY - TopY) * 0.12
                for g = 1, 4 do
                    surface.SetDrawColor(255, 220, 140, 26 * Glow * (5 - g) / 4)
                    DrawCircleLines(GX, GY, 10 + g * 14)
                end
            end

            -- мерцающее кольцо под деталью
            if Anim == ANIM_PART then
                local Pl = 0.5 + 0.5 * math.sin(Now * 2.4 + Seed)
                surface.SetDrawColor(255, 220, 140, 30 + 26 * Pl)
                DrawCircleLines(SX, FeetY, 8 + 4 * Pl)
            end
        end

        -- ----------------------------------------------------------------------
        -- Отрисовка: потолок -> пол -> следы -> стены -> сущности -> игроки ->
        --            глюки -> глобал -> пост -> миникарта -> сид
        -- ----------------------------------------------------------------------
        local DrawCeiling = function(Now, Intensity)
            local TopH  = WallHeight - EyeHeight
            local PrevY = 0
            for b = 1, CeilingBands do
                local F    = (b - 1) / (CeilingBands - 1)
                local Dist = 24 + (TraceDistance - 24) * F * F
                local Y    = HorizonY - (TopH / Dist) * FocalPixels
                if Y < 0 then Y = 0 end
                if Y > PrevY then
                    local Bright = 1 - Dist / TraceDistance
                    Bright = Bright * Bright * 0.30
                    local R = 5 + 18 * Bright
                    local G = 6 + 20 * Bright
                    local B = 9 + 28 * Bright
                    if Collapse > 0 then
                        -- небо переливается разными цветами
                        local Cyc = Now * 1.4 + b * 0.35
                        R = R + (math.sin(Cyc) * 0.5 + 0.5) * 50 * Collapse
                        G = G + (math.sin(Cyc + 2.1) * 0.5 + 0.5) * 44 * Collapse
                        B = B + (math.sin(Cyc + 4.2) * 0.5 + 0.5) * 56 * Collapse
                    end
                    surface.SetDrawColor(R, G, B, 255)
                    surface.DrawRect(0, PrevY, ScreenW, Y - PrevY + 1)
                end
                PrevY = Y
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
                local PrevY = HorizonY + (EyeHeight / WallDist) * FocalPixels
                if PrevY < 0 then PrevY = 0 end
                local PrevD = WallDist

                for b = Bands - 1, 0, -1 do
                    local F = (b + 0.5) / Bands
                    local D = 24 + (WallDist - 24) * (F * F)
                    local Y = HorizonY + (EyeHeight / D) * FocalPixels
                    if Y > ScreenH then Y = ScreenH end
                    if Y < 0 then Y = 0 end

                    if Y > PrevY then
                        local MidD = (PrevD + D) * 0.5
                        local WX = ViewX + DX * MidD
                        local WY = ViewY + DY * MidD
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
                        surface.SetDrawColor(R, G, B, 255)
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
                    surface.SetDrawColor((10 + 56) * Sq, (11 + 50) * Sq, (16 + 64) * Sq, 255)
                    surface.DrawRect(X, PrevY, DrawWidth, ScreenH - PrevY + 1)
                end
            end
        end

        local DrawFootprints = function(Now, Intensity)
            local CosV   = ViewCos
            local SinV   = ViewSin
            local HalfW  = ScreenW * 0.5
            local HalfL  = PrintLength * 0.5
            local HalfWd = PrintWidth * 0.5
            for i = 1, #Footprints do
                local P    = Footprints[i]
                local Fade = math.Clamp(1 - (Now - P[6]) / PrintLife, 0, 1)
                if Fade > 0 then
                    local CosA = math.cos(P[4])
                    local SinA = math.sin(P[4])
                    local LX = CosA * HalfL
                    local LY = SinA * HalfL
                    local WX = SinA * HalfWd
                    local WY = -CosA * HalfWd
                    local X1, Y1 = ProjectPoint(P[1] + LX + WX, P[2] + LY + WY, P[3], CosV, SinV, HalfW)
                    local X2, Y2 = ProjectPoint(P[1] + LX - WX, P[2] + LY - WY, P[3], CosV, SinV, HalfW)
                    local X3, Y3 = ProjectPoint(P[1] - LX - WX, P[2] - LY - WY, P[3], CosV, SinV, HalfW)
                    local X4, Y4 = ProjectPoint(P[1] - LX + WX, P[2] - LY + WY, P[3], CosV, SinV, HalfW)
                    if X1 and X2 and X3 and X4 then
                        PolyVerts[1].x = X1 PolyVerts[1].y = Y1
                        PolyVerts[2].x = X2 PolyVerts[2].y = Y2
                        PolyVerts[3].x = X3 PolyVerts[3].y = Y3
                        PolyVerts[4].x = X4 PolyVerts[4].y = Y4
                        if P[7] == 1 then
                            -- кровавый след
                            surface.SetDrawColor(150, 18, 22, 150 * Fade)
                        elseif P[5] == 1 then
                            local Twinkle = 0.55 + 0.45 * math.sin(Now * 3 + i * 1.7)
                            surface.SetDrawColor(150, 200, 255, 120 * Fade * Twinkle)
                        else
                            surface.SetDrawColor(235, 225, 205, 62 * Fade)
                        end
                        surface.DrawPoly(PolyVerts)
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
            local TopWorld = (WallHeight - EyeHeight) * Scale
            local BotWorld = EyeHeight * Scale
            local RuneWindow   = math.floor(Now * 1.5)
            local PhraseWindow = math.floor(Now * 0.7)

            for i = 1, RayCount do
                local Prev = Depth[i - 1] or Depth[i]
                local Next = Depth[i + 1] or Depth[i]
                local Dist = (Prev + Depth[i] * 2 + Next) * 0.25
                if Dist < 16 then Dist = 16 end
                local Bright = 1 - Dist / TraceDistance
                if Bright < 0 then Bright = 0 end
                Bright = Bright * Bright

                local X       = math.floor((i - 1) * ColumnWidth)
                local TopY    = HorizonY - (TopWorld / Dist) * FocalPixels
                local BottomY = HorizonY + (BotWorld / Dist) * FocalPixels

                if Collapse > 0 then
                    -- стены искажаются и плывут
                    X = X + math.floor(math.sin(Now * 5.3 + i * 1.7) * 6 * Collapse)
                    local WobbleY = math.sin(Now * 2.8 + i * 0.45) * 16 * Collapse
                    TopY    = TopY + WobbleY
                    BottomY = BottomY - WobbleY * 0.6
                end

                local R, G, B
                if LinkHit[i] then
                    local Glow = 0.55 + 0.45 * math.sin(Now * 2.4 + i * 0.4)
                    local Base = 0.35 + Bright
                    R = (60 + 175 * Glow) * Base
                    G = (45 + 130 * Glow) * Base
                    B = (25 + 70 * Glow) * Base
                else
                    local SideMul = (SideHit[i] == 0) and 0.80 or 1.0
                    local Flicker = 0.85 + Hash(Dist * 0.01 + i, RuneWindow) * 0.3
                    local Base = (16 + 66 * Bright) * SideMul
                    R = (Base * 0.80 + 34 * Intensity * Bright) * Flicker
                    G = (Base * 0.86) * Flicker
                    B = (Base * 1.12 + 10 * Bright) * Flicker
                    if Collapse > 0 then
                        -- глитч-переливы масла по стенам
                        local Shimmer = Bright * Collapse
                        R = R + math.sin(Now * 2.2 + i * 0.35) * 85 * Shimmer
                        G = G + math.sin(Now * 2.2 + i * 0.35 + 2.1) * 85 * Shimmer
                        B = B + math.sin(Now * 2.2 + i * 0.35 + 4.2) * 85 * Shimmer
                    end
                end

                -- грань стены
                surface.SetDrawColor(R, G, B, 255)
                surface.DrawRect(X, TopY, DrawWidth, BottomY - TopY)
                -- нижняя половина темнее -> объём (свет падает сверху)
                surface.SetDrawColor(0, 0, 8, 70)
                surface.DrawRect(X, TopY + (BottomY - TopY) * 0.5, DrawWidth, (BottomY - TopY) * 0.5)
                -- толстая световая фаска сверху (кромка блока)
                surface.SetDrawColor(R * 2.2, G * 2.3, B * 2.5, 60 + 160 * Bright)
                surface.DrawRect(X, TopY - 1, DrawWidth, 3)
                -- AO у пола: стена "стоит" на полу
                surface.SetDrawColor(0, 0, 0, 70)
                surface.DrawRect(X, BottomY - 5, DrawWidth, 5)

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
                        local TopY = HorizonY - ((WallHeight - EyeHeight) / Dist) * FocalPixels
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
            -- Птица и Спанч — обычные анимированные модели (проигрывается секвенция)
            [ENT_PISECHNIK] = { Path = "models/woowz11/player/pisechnik.mdl"  , Scale = 1.0, Ragdoll = true , BobAmp = 3, PlayerColor = Vector(0.75, 0.72, 0.70) },
            [ENT_PAVEL]     = { Path = "models/woowz11/player/pavelpistv.mdl" , Scale = 1.0, Ragdoll = true , BobAmp = 3 },
            [ENT_CRYBIRD]   = { Path = "models/woowz_map/prikol/le_bird.mdl"  , Scale = 1.0, Ragdoll = false, BobAmp = 4 },
            [ENT_SPONGE]    = { Path = "models/woowz_map/prikol/le_sponge.mdl", Scale = 1.0, Ragdoll = false, BobAmp = 0 },
            -- объекты: стоят на полу
            [ENT_TV]        = { Path = "models/props_c17/tv_monitor01.mdl"       , Scale = 0.8 },
            [ENT_CHAIR]     = { Path = "models/props_c17/FurnitureChair001a.mdl" , Scale = 1.0 },
            [ENT_LAMP]      = { Path = "models/props_c17/lamp001a.mdl"           , Scale = 1.0 },
            [ENT_BOX]       = { Path = "models/props_junk/wood_crate001a.mdl"    , Scale = 0.7 },
        }

        local ModelCache  = {}
        local ModelBounds = {}
        local GetModel = function(Path, Scale)
            local Mdl = ModelCache[Path]
            if not IsValid(Mdl) then
                Mdl = ClientsideModel(Path, RENDERGROUP_OPAQUE)
                if IsValid(Mdl) then
                    Mdl:SetNoDraw(true)
                    if Scale and Scale ~= 1 then Mdl:SetModelScale(Scale, 0) end
                    Mdl:SetSequence(0) -- базовая секвенция (для рагдолла — поза)
                    ModelCache[Path] = Mdl
                end
            end
            -- bounds нулевые, пока модель грузится — пересчитываем до первого успеха
            if IsValid(Mdl) then
                local B = ModelBounds[Path]
                if not B or (B[2] - B[1]) < 1 then
                    local Mn, Mx = Mdl:OBBMins(), Mdl:OBBMaxs()
                    ModelBounds[Path] = { Mn.z, Mx.z }
                end
            end
            return Mdl
        end

        local HasModel = function(Type)
            return UseModels:GetInt() ~= 0 and MODEL_DEFS[Type] ~= nil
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
            for idx = 1, #Models3DList do
                local It  = Models3DList[idx]
                local dx  = It.X - ViewX
                local dy  = It.Y - ViewY
                local Fwd = dx * ViewCos + dy * ViewSin
                if Fwd > 20 and Fwd < TraceDistance then
                    local Dist = math.sqrt(dx * dx + dy * dy)
                    if Dist > 1 then
                        -- окклюзия рейкастом: за стеной — не рисуем
                        local Hit = GMM.Maze.CastRay(M, ViewX, ViewY, dx / Dist, dy / Dist)
                        if Hit >= Dist - 14 then
                            local MD  = It.MD
                            local Mdl = GetModel(MD.Path, MD.Scale)
                            if IsValid(Mdl) then
                                local SeedId = It.ID or idx
                                local Bob, PitchS, RollS = 0, 0, 0
                                if MD.Ragdoll then
                                    -- рагдолл парит и покачивается
                                    Bob    = math.sin(Now * 1.3 + It.X * 0.05 + It.Y * 0.03) * (MD.BobAmp or 3)
                                    RollS  = math.sin(Now * 0.9 + It.Y * 0.05) * 7
                                    PitchS = math.sin(Now * 0.7 + It.X * 0.03) * 4
                                    Mdl:SetCycle((Now * 0.5 + (It.X + It.Y) * 0.013) % 1)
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

                                -- модель ставится bounding box'ом НА ПОЛ: у кастомных
                                -- mdl origin может быть в центре, а не в ногах —
                                -- без этого модель тонет и "смотришь сверху"
                                local BaseZ = MazeZ
                                local Bnd = ModelBounds[MD.Path]
                                if Bnd then
                                    BaseZ = MazeZ - Bnd[1] * (MD.Scale or 1) * ScaleMul
                                end
                                Mdl:SetPos(Vector(It.X + JitX, It.Y + JitY, BaseZ + Bob))
                                Mdl:SetAngles(Angle(PitchS, It.Yaw or 0, RollS))

                                -- дистанционное затемнение (псевдо-туман) + playercolor
                                local Bright = 0.3 + (1 - Fwd / TraceDistance) * 0.55
                                local CR, CG, CB = Bright * 0.9, Bright * 0.9, Bright
                                if MD.PlayerColor then
                                    CR = Bright * MD.PlayerColor.x
                                    CG = Bright * MD.PlayerColor.y
                                    CB = Bright * MD.PlayerColor.z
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
                                -- SetPlayerColor есть не во всех билдах у ClientsideModel —
                                -- вызываем, только если метод существует
                                if MD.PlayerColor and Mdl.SetPlayerColor ~= nil then
                                    Mdl:SetPlayerColor(MD.PlayerColor)
                                end
                                Mdl:DrawModel()
                            end
                        end
                    end
                end
            end
        end

        local DrawModels3D = function(Now)
            if UseModels:GetInt() == 0 then return end
            local M = GMM.Maze.Current
            if not M then return end
            local Ply = LocalPlayer()
            if not IsValid(Ply) then return end

            Models3DList = {}
            for i = 1, #M.Objects do
                local O = M.Objects[i]
                if MODEL_DEFS[O.Type] then
                    Models3DList[#Models3DList + 1] = { MD = MODEL_DEFS[O.Type], X = O.X, Y = O.Y, Yaw = O.Yaw, ID = i }
                end
            end
            for _, E in pairs(RemoteEnts) do
                if MODEL_DEFS[E.Type] then
                    Models3DList[#Models3DList + 1] = { MD = MODEL_DEFS[E.Type], X = E.X, Y = E.Y, Yaw = E.Yaw, ID = E.ID }
                end
            end
            if #Models3DList == 0 then return end

            cam.Start3D(Ply:EyePos(), Ply:EyeAngles(), Ply:GetFOV(), 0, 0, ScreenW, ScreenH)
            render.SuppressEngineLighting(true)
            render.SetBlend(1)

            local Ok, Err = pcall(RenderModelList, Now)

            -- очистка состояния даже при ошибке внутри блока
            render.SetColorModulation(1, 1, 1)
            render.SetBlend(1)
            render.SuppressEngineLighting(false)
            cam.End3D()

            if not Ok and Models3DError ~= Err then
                Models3DError = Err
                print("[GMM] [ERROR] FAILED DrawModels3D: " .. tostring(Err) .. "!")
            end
        end

        -- ----------------------------------------------------------------------
        -- Сущности: 2D-спрайты для того, что без 3D-модели
        -- ----------------------------------------------------------------------
        local DrawEntities = function(Now, Intensity)
            local M = GMM.Maze.Current
            if not M then return end

            -- статичные объекты (детерминированы сидом)
            for i = 1, #M.Objects do
                local O  = M.Objects[i]
                local RD = ENT_RENDER[O.Type]
                if RD and not HasModel(O.Type) then
                    DrawSprite(RD[1], O.X, O.Y, RD[2], RD[3], RD[4], Now, i, 0, nil, RD[5])
                end
            end

            -- Ворота (спят, пока не собраны все детали)
            local G = M.Gate
            DrawSprite(SPR_GATE, G.X, G.Y, 150, 120, ANIM_GATE, Now, 7, GateActive and 1 or 0)

            -- детали (парят и покачиваются)
            for i = 1, #M.Parts do
                if not PartsTaken[i] then
                    local P = M.Parts[i]
                    local Bob = math.sin(Now * 2 + i * 1.3) * 4
                    DrawSprite(PART_SPRITES[i], P.X, P.Y, 30, 30, ANIM_PART, Now, i, 0, 14 + Bob)
                end
            end

            -- монстры от сервера
            for ID, E in pairs(RemoteEnts) do
                local RD = ENT_RENDER[E.Type]
                if RD and not HasModel(E.Type) then
                    DrawSprite(RD[1], E.X, E.Y, RD[2], RD[3], RD[4], Now, ID, E.State, nil, RD[5])
                end
            end
        end

        local DrawShadows = function(Now, Intensity)
            local Me   = LocalPlayer()
            local CosV = ViewCos
            local SinV = ViewSin
            local HalfW = ScreenW * 0.5
            local ColumnWidth = ScreenW / RayCount
            for _, Ply in ipairs(player.GetAll()) do
                if IsValid(Ply) and Ply ~= Me and Ply:Alive() then
                    local Pos = Ply:GetPos()
                    local Sm = PlayerSmooth[Ply]
                    if not Sm then
                        Sm = { Pos.x, Pos.y, Pos.z }
                        PlayerSmooth[Ply] = Sm
                    end
                    local K = math.min(1, FrameTime() * 12)
                    Sm[1] = Sm[1] + (Pos.x - Sm[1]) * K
                    Sm[2] = Sm[2] + (Pos.y - Sm[2]) * K
                    Sm[3] = Sm[3] + (Pos.z - Sm[3]) * K

                    local RX      = Sm[1] - ViewX
                    local RY      = Sm[2] - ViewY
                    local Forward = RX * CosV + RY * SinV
                    if Forward > 24 and Forward < TraceDistance then
                        local Right = RX * SinV - RY * CosV
                        local SX = HalfW + (Right / Forward) * FocalPixels
                        local FeetY = HorizonY + ((ViewZ - Sm[3]) / Forward) * FocalPixels
                        local HeightMul = 0.9 + Hash(Ply:EntIndex(), 5) * 0.3
                        local HeadY = HorizonY + ((ViewZ - (Sm[3] + 72 * HeightMul)) / Forward) * FocalPixels
                        local HalfWidthPx = (15 / Forward) * FocalPixels
                        local Fade = math.Clamp(1 - Forward / TraceDistance, 0, 1)
                        local JX = 0
                        if Hash(Ply:EntIndex(), math.floor(Now * 7)) > 0.88 then
                            JX = math.random(-4, 4)
                        end
                        local ci0 = math.floor((SX - HalfWidthPx) / ColumnWidth)
                        local ci1 = math.floor((SX + HalfWidthPx) / ColumnWidth)
                        for ci = ci0 - 1, ci1 + 1 do
                            if ci >= 1 and ci <= RayCount and Forward < Depth[ci] - 6 then
                                local X = math.floor((ci - 1) * ColumnWidth) + JX
                                surface.SetDrawColor(110, 130, 165, 55 * Fade)
                                surface.DrawRect(X, HeadY - 3, math.ceil(ColumnWidth) + 1, FeetY - HeadY + 6)
                            end
                        end
                        for ci = ci0, ci1 do
                            if ci >= 1 and ci <= RayCount and Forward < Depth[ci] - 6 then
                                local X = math.floor((ci - 1) * ColumnWidth) + JX
                                surface.SetDrawColor(7, 7, 11, 235 * Fade)
                                surface.DrawRect(X, HeadY, math.ceil(ColumnWidth) + 1, FeetY - HeadY)
                            end
                        end
                        local PA  = math.rad(Ply:EyeAngles().y)
                        local ToX = ViewX - Sm[1]
                        local ToY = ViewY - Sm[2]
                        local Dot = math.cos(PA) * ToX + math.sin(PA) * ToY
                        local LenSq = ToX * ToX + ToY * ToY
                        if Dot > 0 and LenSq > 0 and Dot * Dot > LenSq * 0.55 then
                            local CenterCi = math.floor(SX / ColumnWidth)
                            if CenterCi >= 1 and CenterCi <= RayCount and Forward < Depth[CenterCi] - 6 then
                                local EyeY   = HeadY + (FeetY - HeadY) * 0.09
                                local Spacing = HalfWidthPx * 0.42
                                local Blink  = 0.7 + 0.3 * math.sin(Now * 5 + Ply:EntIndex())
                                surface.SetDrawColor(255, 40, 40, 235 * Fade * Blink)
                                surface.DrawRect(SX - Spacing - 1 + JX, EyeY, 3, 3)
                                surface.DrawRect(SX + Spacing - 1 + JX, EyeY, 3, 3)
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
                    PaintR = Color__[1]
                    PaintG = Color__[2]
                    PaintB = Color__[3]
                    PaintA = math.sin(T * math.pi) * AlphaMax
                    Painters[Type](H[2], H[3], H[4], T, H[7], H[8], H[9], Now)
                end
            end
        end

        local DrawGlobal = function(Now, Intensity)
            local BeatRate = Lerp(Intensity, 0.9, 2.6)
            local Beat     = math.pow(math.abs(math.sin(Now * BeatRate * math.pi)), 8)
            surface.SetDrawColor(120, 0, 12, 46 * Beat * (0.25 + Intensity))
            surface.DrawRect(0, 0, ScreenW, ScreenH)

            local PulseLeft = GMM.Maze.LoopPulseUntil - Now
            if PulseLeft > 0 then
                local PulseT = PulseLeft / 0.7
                for i = 1, 7 do
                    surface.SetDrawColor(220, 220, 255, 80 * PulseT)
                    surface.DrawRect(math.random(-40, 40), math.random(0, ScreenH), ScreenW, math.random(2, 12))
                end
                surface.SetDrawColor(150, 200, 255, 34 * PulseT)
                surface.DrawRect(0, 0, ScreenW, ScreenH)
            end

            local TouchLeft = GMM.Maze.TouchFlashUntil - Now
            if TouchLeft > 0 then
                local T = TouchLeft / 0.9
                surface.SetDrawColor(255, 255, 255, 160 * T)
                surface.DrawRect(0, 0, ScreenW, ScreenH)
                for i = 1, 12 do
                    surface.SetDrawColor(255, 60, 60, 120 * T)
                    surface.DrawRect(math.random(-60, 60), math.random(0, ScreenH), ScreenW, math.random(3, 20))
                end
            end

            local GoluLeft = GMM.Maze.GoluFlashUntil - Now
            if GoluLeft > 0 then
                local T = GoluLeft / 1.2
                surface.SetDrawColor(200, 30, 40, 40 * T)
                surface.DrawRect(0, 0, ScreenW, ScreenH)
            end

            -- вертикальные разрывы пространства при распаде
            if Collapse > 0.4 and math.random() < FrameTime() * Collapse * 2 then
                surface.SetDrawColor(255, 255, 255, 70 * Collapse)
                surface.DrawRect(math.random(0, ScreenW), 0, math.random(2, 30), ScreenH)
            end

            if Intensity < 0.35 then return end
            local Strength = (Intensity - 0.35) / 0.65
            for i = 1, math.floor(Strength * 8) do
                surface.SetDrawColor(220, 220, 255, math.random(6, 30 + math.floor(Strength * 50)))
                surface.DrawRect(0, math.random(0, ScreenH), ScreenW, math.random(1, 6 + math.floor(Strength * 40)))
            end
            if AllowFlash and Intensity >= 0.75 then
                if Now >= FlashUntil and math.random() < FrameTime() * (0.2 + Strength * 0.8) then
                    FlashUntil = Now + 0.05
                end
                if Now < FlashUntil then
                    surface.SetDrawColor(255, 255, 255, 90 * Strength)
                    surface.DrawRect(0, 0, ScreenW, ScreenH)
                end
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
        local MapPoly = { { x = 0, y = 0 }, { x = 0, y = 0 }, { x = 0, y = 0 } }

        -- ----------------------------------------------------------------------
        -- Миникарта "heading-up": вращается КАРТА (стрелка игрока всегда вверх),
        -- круглая, с учётом ближайшего образа тора.
        -- ----------------------------------------------------------------------
        local MapQuad = { { x = 0, y = 0 }, { x = 0, y = 0 }, { x = 0, y = 0 }, { x = 0, y = 0 } }

        local DrawMinimap = function(Now)
            local M = GMM.Maze.Current
            if not M or not Explored[1] then return end

            local R      = 88                       -- радиус круга
            local Scale  = 6 / CellSize             -- мировые юниты -> пиксели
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

            surface.SetDrawColor(5, 5, 8, 205)
            surface.DrawRect(X0, Y0, PanelW, PanelH)
            surface.SetDrawColor(120, 130, 160, 120)
            surface.DrawOutlinedRect(X0, Y0, PanelW, PanelH, 1)
            draw.SimpleText("ИЗУЧЕНО " .. Pct .. "%", "GMM_Maze_SeedSub", X0 + 10, Y0 + 3, Color(190, 195, 210, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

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
            DrawCircleLines(CXc, CYc, R)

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

            -- ячейки: повёрнутые квадраты + стены (N и W каждой ячейки)
            for y = 1, M.H do
                for x = 1, M.W do
                    if Explored[y][x] > 0 then
                        local Xw = (x - 1) * CellSize
                        local Yw = (y - 1) * CellSize
                        local MXc, MYc, Ox, Oy = ToMap(Xw + CellSize * 0.5, Yw + CellSize * 0.5)
                        if Ox * Ox + Oy * Oy < (R - 3) * (R - 3) then
                            local Ax, Ay = ToMap(Xw, Yw)
                            local Bx, By = ToMap(Xw + CellSize, Yw)
                            local Cx, Cy = ToMap(Xw + CellSize, Yw + CellSize)
                            local Dx, Dy = ToMap(Xw, Yw + CellSize)
                            MapQuad[1].x = Ax MapQuad[1].y = Ay
                            MapQuad[2].x = Bx MapQuad[2].y = By
                            MapQuad[3].x = Cx MapQuad[3].y = Cy
                            MapQuad[4].x = Dx MapQuad[4].y = Dy
                            surface.SetDrawColor(62, 68, 92, 220)
                            surface.DrawPoly(MapQuad)

                            local B = M.Cells[y][x]
                            surface.SetDrawColor(150, 160, 195, 210)
                            if bit.band(B, WALL_N) ~= 0 then surface.DrawLine(Ax, Ay, Bx, By) end
                            if bit.band(B, WALL_W) ~= 0 then surface.DrawLine(Ax, Ay, Dx, Dy) end

                            if LinkCellSet[(x - 1) .. "," .. (y - 1)] then
                                surface.SetDrawColor(255, 200, 120, 210)
                                surface.DrawRect(MXc - 1, MYc - 1, 3, 3)
                            end
                        end
                    end
                end
            end

            -- другие игроки (если их ячейка изучена)
            local Me = LocalPlayer()
            for _, Ply in ipairs(player.GetAll()) do
                if IsValid(Ply) and Ply ~= Me and Ply:Alive() then
                    local PP = Ply:GetPos()
                    local CXi = math.floor(PP.x / CellSize)
                    local CYi = math.floor(PP.y / CellSize)
                    CXi = ((CXi % M.W) + M.W) % M.W
                    CYi = ((CYi % M.H) + M.H) % M.H
                    if Explored[CYi + 1] and Explored[CYi + 1][CXi + 1] > 0 then
                        local PXp, PYp, Ox, Oy = ToMap(PP.x, PP.y)
                        if Ox * Ox + Oy * Oy < R * R then
                            surface.SetDrawColor(255, 60, 60, 210)
                            surface.DrawRect(PXp - 2, PYp - 2, 4, 4)
                        end
                    end
                end
            end

            -- Ворота (после пробуждения)
            if GateActive then
                local GX, GY, Ox, Oy = ToMap(M.Gate.X, M.Gate.Y)
                if Ox * Ox + Oy * Oy < R * R then
                    local Pl = 0.5 + 0.5 * math.sin(Now * 3)
                    surface.SetDrawColor(255, 210, 120, 160 + 90 * Pl)
                    surface.DrawRect(GX - 3, GY - 3, 6, 6)
                end
            end

            -- стрелка игрока: всегда в центре и смотрит вверх
            MapPoly[1].x = CXc
            MapPoly[1].y = CYc - 7
            MapPoly[2].x = CXc - 5
            MapPoly[2].y = CYc + 5
            MapPoly[3].x = CXc + 5
            MapPoly[3].y = CYc + 5
            surface.SetDrawColor(240, 240, 245, 235)
            surface.DrawPoly(MapPoly)
        end

        -- ----------------------------------------------------------------------
        -- HUD испытания: здоровье, детали, подсказки, кровь, смерть, победа
        -- ----------------------------------------------------------------------
        local DrawHealthHUD = function(Now)
            local BW, BH = 190, 13
            local BX, BY = 24, ScreenH - 60
            draw.SimpleText("ЦЕЛОСТНОСТЬ", "GMM_Maze_SeedSub", BX, BY - 18, Color(190, 120, 120, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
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
            surface.SetDrawColor(8, 5, 20, 210)
            surface.DrawRect(GX, BY, BW, BH)
            local Jit = 0
            if GF > 0.5 then Jit = math.random(-3, 3) * GF end
            local GR = Lerp(GF, 110, 255)
            local GG = Lerp(GF, 160, 50)
            local GB = Lerp(GF, 190, 230)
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

            if PartFlashUntil > Now then
                local T = math.min(1, (PartFlashUntil - Now) / 1.2)
                draw.SimpleText(PartFlashText, "GMM_Maze_Seed", ScreenW * 0.5 + 2, ScreenH * 0.3 + 2, Color(120, 20, 20, 180 * T), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                draw.SimpleText(PartFlashText, "GMM_Maze_Seed", ScreenW * 0.5, ScreenH * 0.3, Color(255, 235, 170, 235 * T), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end

            if GateFlashUntil > Now then
                local T = math.min(1, (GateFlashUntil - Now) / 2)
                draw.SimpleText("ВОРОТА ПРОБУДИЛИСЬ — НАЙДИ ИХ", "GMM_Maze_Seed", ScreenW * 0.5, ScreenH * 0.24, Color(255, 220, 140, 230 * T), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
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
                surface.SetDrawColor(255, 30, 30, 130 * (HL / 0.5))
                surface.DrawOutlinedRect(0, 0, ScreenW, ScreenH, 12)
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
                draw.SimpleText("ДОСТУП К WOOWZCORE РАЗРЕШЁН", "GMM_Maze_Seed", ScreenW * 0.5, ScreenH * 0.46, Color(15, 15, 20, 240 * Fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end

            if T > 0.55 then
                local Lines = {
                    "> WOOWZCORE v0.2.7 // BOOTLEG INIT",
                    "> ПАМЯТЬ: 640К ДОСТАТОЧНО",
                    "> СОН: ЗАВЕРШЁН",
                    "> ДОБРО ПОЖАЛОВАТЬ ОБРАТНО",
                }
                local Shown = math.min(#Lines, math.floor((T - 0.55) / 0.09) + 1)
                for i = 1, Shown do
                    draw.SimpleText(Lines[i], "GMM_Maze_SeedSub", ScreenW * 0.5, ScreenH * 0.56 + (i - 1) * 20, Color(40, 40, 45, 220 * Fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
                end
            end
        end

        -- ----------------------------------------------------------------------
        -- Радар/компас: стрелка на ближайший несобранный артефакт (с учётом тора).
        -- Когда все детали собраны — указывает на Ворота. Развёртка + пульс-блип.
        -- ----------------------------------------------------------------------
        local RadarPoly = { { x = 0, y = 0 }, { x = 0, y = 0 }, { x = 0, y = 0 } }

        local DrawRadar = function(Now)
            local M = GMM.Maze.Current
            if not M then return end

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
            local GF = GMM.Maze.Intensity

            -- фон-круг + кольцо
            surface.SetDrawColor(8, 6, 12, 205)
            for i = 1, CircleSteps do
                RadarPoly[1].x = CX
                RadarPoly[1].y = CY
                RadarPoly[2].x = CX + CircleCos[i] * R
                RadarPoly[2].y = CY + CircleSin[i] * R
                RadarPoly[3].x = CX + CircleCos[i + 1] * R
                RadarPoly[3].y = CY + CircleSin[i + 1] * R
                surface.DrawPoly(RadarPoly)
            end
            surface.SetDrawColor(150, 120, 90, 150)
            DrawCircleLines(CX, CY, R)

            -- деления по сторонам
            surface.SetDrawColor(120, 100, 80, 120)
            for k = 0, 3 do
                local A = k * math.pi * 0.5
                surface.DrawLine(CX + math.cos(A) * (R - 5), CY + math.sin(A) * (R - 5), CX + math.cos(A) * R, CY + math.sin(A) * R)
            end

            -- развёртка
            local Sweep = (Now * 1.4) % PiTwo
            surface.SetDrawColor(200, 160, 90, 55)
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
            surface.SetDrawColor(CR, CG, CB, 220)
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
            surface.SetDrawColor(CR, CG, CB, 255 * Blip * Pulse)
            surface.DrawRect(NX - 3, NY - 3, 6, 6)

            -- подпись + дистанция в клетках
            local Label = IsGate and "ВОРОТА" or "АРТЕФАКТ"
            if GF > 0.6 and math.random() < 0.1 then Label = CorruptText(Label, 40) end
            draw.SimpleText(Label, "GMM_Maze_SeedSub", CX, CY - R - 8, Color(CR, CG, CB, 210), TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
            local CellsAway = math.max(1, math.floor(BestD / CellSize + 0.5))
            draw.SimpleText(CellsAway .. " КЛ", "GMM_Maze_SeedSub", CX, CY + R + 6, Color(190, 170, 140, 190), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

            -- центральная точка (игрок)
            surface.SetDrawColor(230, 230, 235, 200)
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

        GMM.Maze.Draw = function()
            if LastFov == 0 then return end
            local Now       = RealTime()
            local Intensity = GMM.Maze.Intensity
            DrawCeiling(Now, Intensity)
            DrawFloor(Now, Intensity)
            DrawFootprints(Now, Intensity)
            DrawWalls(Now, Intensity)
            DrawEntities(Now, Intensity)
            DrawShadows(Now, Intensity)
            DrawModels3D(Now)
            DrawHallucinations(Now, Intensity)
            DrawGlobal(Now, Intensity)
            DrawPostFX(Now, Intensity)
            DrawMinimap(Now)
            DrawRadar(Now)
            DrawSeedHUD(Now)
            DrawPartsHUD(Now)
            DrawHealthHUD(Now)
            DrawBleedOverlay(Now)
            DrawHints(Now)
            DrawDeathOverlay(Now)
            DrawWinOverlay(Now)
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

        local CleanupSmooth = function()
            for Ply in pairs(PlayerSmooth) do
                if not IsValid(Ply) then PlayerSmooth[Ply] = nil end
            end
        end

        hook.Add("Think", "GMM_Maze_SmoothCleanup", function()
            SafeRun("Think", CleanupSmooth)
        end)

        hook.Add("RenderScene", "GMM_Maze_Render", function()
            if not GMM.Maze.Current then return end
            -- экран лимбо ("ДОСТУП ЗАПРЕЩЁН") важнее лабиринта
            if GMM.Limbo and GMM.Limbo.Restricted then return end
            SafeRun("RenderScene", GMM.Maze.Update)
            render.Clear(0, 0, 0, 255, true, true)
            return true
        end)

        hook.Add("DrawOverlay", "GMM_Maze_Overlay", function()
            if not GMM.Maze.Current then return end
            if GMM.Limbo and GMM.Limbo.Restricted then return end
            SafeRun("DrawOverlay", GMM.Maze.Draw)
        end)

        hook.Add("HUDShouldDraw", "GMM_Maze_HideHUD", function()
            if GMM.Maze.Current then return false end
        end)

        hook.Add("SpawnMenuOpen", "GMM_Maze_BlockSpawnMenu", function()
            if GMM.Maze.Current then return false end
        end)

        hook.Add("ContextMenuOpen", "GMM_Maze_BlockContextMenu", function()
            if GMM.Maze.Current then return false end
        end)

        hook.Add("ScoreboardShow", "GMM_Maze_BlockScoreboard", function()
            if GMM.Maze.Current then return false end
        end)
    end)()
end
