-- ======================================================================
-- GMM Engine - Debug HUD (F3), Raycasting & Visualizers
-- Pure Standard Lua Syntax (No GLua C-Operators)
-- ======================================================================

surface.CreateFont("gmm_UI_F3", {
    font     = "BloodRaw",
    size     = 18,
    weight   = 600,
    extended = true
})

surface.CreateFont("gmm_UI_F3_Small", {
    font     = "BloodRaw",
    size     = 14,
    weight   = 300,
    extended = true
})

-- ----------------------------------------------------------------------
-- Константы луча трассировки
-- ----------------------------------------------------------------------

local SurfaceSolid       = GMM.ConVars.GetFlagValue("debug_hit_surfaces", "Solid")
local SurfaceTransparent = GMM.ConVars.GetFlagValue("debug_hit_surfaces", "Transparent")
local SurfaceWater       = GMM.ConVars.GetFlagValue("debug_hit_surfaces", "Water")
local SurfaceClip        = GMM.ConVars.GetFlagValue("debug_hit_surfaces", "Clip")
local SurfaceSky         = GMM.ConVars.GetFlagValue("debug_hit_surfaces", "Sky")
local SurfaceNoDraw      = GMM.ConVars.GetFlagValue("debug_hit_surfaces", "NoDraw")
local SurfaceEntities    = GMM.ConVars.GetFlagValue("debug_hit_surfaces", "Entities")
local SurfaceProps       = GMM.ConVars.GetFlagValue("debug_hit_surfaces", "Props")

local MaskSolid          = bit.bor(CONTENTS_SOLID, CONTENTS_MOVEABLE, CONTENTS_MONSTER, CONTENTS_DEBRIS, CONTENTS_HITBOX)
local MaskTransparent    = bit.bor(CONTENTS_WINDOW, CONTENTS_GRATE)
local MaskWater          = bit.bor(CONTENTS_WATER, CONTENTS_SLIME)
local MaskClip           = bit.bor(CONTENTS_PLAYERCLIP, CONTENTS_MONSTERCLIP)

-- ----------------------------------------------------------------------
-- Флаги модулей F3
-- ----------------------------------------------------------------------

local FlagPerformance    = GMM.ConVars.GetFlagValue("debug_f3_flags", "Performance")
local FlagServer         = GMM.ConVars.GetFlagValue("debug_f3_flags", "Server")
local FlagPlayerPos      = GMM.ConVars.GetFlagValue("debug_f3_flags", "PlayerPos")
local FlagPlayerAngles   = GMM.ConVars.GetFlagValue("debug_f3_flags", "PlayerAngles")
local FlagPlayerStats    = GMM.ConVars.GetFlagValue("debug_f3_flags", "PlayerStats")
local FlagWeapon         = GMM.ConVars.GetFlagValue("debug_f3_flags", "Weapon")
local FlagLight          = GMM.ConVars.GetFlagValue("debug_f3_flags", "Light")
local FlagEnvironment    = GMM.ConVars.GetFlagValue("debug_f3_flags", "Environment")
local FlagAmbient        = GMM.ConVars.GetFlagValue("debug_f3_flags", "Ambient")
local FlagCrosshairAxis  = GMM.ConVars.GetFlagValue("debug_f3_flags", "CrosshairAxis")
local FlagHitPos         = GMM.ConVars.GetFlagValue("debug_f3_flags", "HitPos")
local FlagHitEntity      = GMM.ConVars.GetFlagValue("debug_f3_flags", "HitEntity")
local FlagEntityPreview  = GMM.ConVars.GetFlagValue("debug_f3_flags", "EntityPreview")
local FlagAnomalies      = GMM.ConVars.GetFlagValue("debug_f3_flags", "Anomalies")
local FlagAiSubsystem    = GMM.ConVars.GetFlagValue and GMM.ConVars.GetFlagValue("debug_f3_flags", "AI")

local SurfacesConVar     = nil
local CurrentSurfaces    = 0
local LocalPly           = nil
local ClassIsProp        = {}

local LastHitPos         = nil
local LastHitNormal      = nil
local LastHitEntity      = nil

local HaloEntities       = {}
local HaloColor          = Color(255, 255, 0, 255)
local ColorLineBack      = Color(0, 0, 0, 250)
local ColorLineText      = Color(235, 235, 235, 255)
local ColorLightBorder   = Color(20, 20, 20, 255)

-- Переменные секундного FPS
local FpsAccumulator     = 0
local FpsCurrentSec      = 0
local FpsLastSecTime     = 0

-- Переменные для вращающейся 3D-модели
local PreviewModelEntity = nil
local PreviewModelName   = ""

-- Таймер авто-опроса аномалий при открытом F3
local NextF3AnomalySync  = 0
local AiCooldownMax      = (GMM.AI and GMM.AI.CooldownDuration) or 45

-- ----------------------------------------------------------------------
-- Переключение F3 по физической клавише
-- ----------------------------------------------------------------------

local LastF3Pressed = false

hook.Add("Think", "gmm_f3_key_toggle_think", function()
    local IsDown = input.IsKeyDown(KEY_F3)
    if IsDown and not LastF3Pressed then
        if not gui.IsGameUIVisible() and not gui.IsConsoleVisible() then
            local ConVar = GetConVar("gmm_convar_debug_f3")
            if ConVar ~= nil then
                local NewState = not ConVar:GetBool()
                ConVar:SetBool(NewState)
                surface.PlaySound("buttons/lightswitch2.wav")
            end
        end
    end
    LastF3Pressed = IsDown
end)

-- ----------------------------------------------------------------------
-- Вспомогательные функции луча и трассировки
-- ----------------------------------------------------------------------

local function IsPropClass(Class)
    local Cached = ClassIsProp[Class]
    if Cached ~= nil then return Cached end

    local Result = string.StartWith(Class, "prop_")
    ClassIsProp[Class] = Result
    return Result
end

local function TraceFilter(Ent)
    if Ent == LocalPly then return false end
    if Ent:IsWorld() then return true end

    if IsPropClass(Ent:GetClass()) then
        return bit.band(CurrentSurfaces, SurfaceProps) ~= 0
    end

    return bit.band(CurrentSurfaces, SurfaceEntities) ~= 0
end

local function GetHitMask()
    if not SurfacesConVar then
        SurfacesConVar = GetConVar("gmm_convar_debug_hit_surfaces")
    end
    if not SurfacesConVar then return 0 end

    CurrentSurfaces = SurfacesConVar:GetInt()
    LocalPly        = LocalPlayer()

    local Mask = 0
    if bit.band(CurrentSurfaces, SurfaceSolid + SurfaceEntities + SurfaceProps) ~= 0 then Mask = bit.bor(Mask, MaskSolid) end
    if bit.band(CurrentSurfaces, SurfaceTransparent) ~= 0 then Mask = bit.bor(Mask, MaskTransparent) end
    if bit.band(CurrentSurfaces, SurfaceWater)       ~= 0 then Mask = bit.bor(Mask, MaskWater) end
    if bit.band(CurrentSurfaces, SurfaceClip)        ~= 0 then Mask = bit.bor(Mask, MaskClip) end

    return Mask
end

local function IsHitAllowed(Trace)
    if Trace.HitSky    and bit.band(CurrentSurfaces, SurfaceSky)    == 0 then return false end
    if Trace.HitNoDraw and bit.band(CurrentSurfaces, SurfaceNoDraw) == 0 then return false end

    if Trace.HitWorld and bit.band(CurrentSurfaces, SurfaceSolid) == 0 then
        if bit.band(Trace.Contents or 0, MaskSolid) ~= 0 then return false end
    end

    return true
end

local function FormatAgo(Seconds)
    local Total = math.floor(Seconds)
    if Total < 60 then return Total .. "s ago" end
    if Total < 3600 then return math.floor(Total / 60) .. "m ago" end
    return math.floor(Total / 3600) .. "h ago"
end

local function FormatTime(Seconds)
    local Total = math.max(0, math.floor(Seconds or 0))
    return string.format("%02d:%02d", math.floor(Total / 60), Total % 60)
end

local function GetFacingString(Angle)
    local Pitch = Angle.p
    local Yaw   = math.NormalizeAngle(Angle.y)

    local Direction = "east (+X)"
    if Yaw >= 45 and Yaw < 135 then
        Direction = "north (+Y)"
    elseif Yaw >= 135 or Yaw < -135 then
        Direction = "west (-X)"
    elseif Yaw >= -135 and Yaw < -45 then
        Direction = "south (-Y)"
    end

    if Pitch > 55 then
        Direction = "down (-Z)"
    elseif Pitch < -55 then
        Direction = "up (+Z)"
    end

    return string.format("Facing: %s (Yaw: %.1f / Pitch: %.1f)", Direction, Yaw, Pitch)
end

local function DrawF3Line(X, Y, Text, AlignRight)
    surface.SetFont("gmm_UI_F3")
    local TextW, TextH = surface.GetTextSize(Text)

    local DrawX = X
    if AlignRight then
        DrawX = X - TextW - 4
    end

    draw.RoundedBox(0, DrawX - 2, Y, TextW + 4, TextH + 3, ColorLineBack)
    draw.SimpleText(Text, "gmm_UI_F3", DrawX, Y + 2, ColorLineText, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

    return TextH + 3, TextW + 4
end

-- ----------------------------------------------------------------------
-- 3D Оси координат в центре экрана (Minecraft Crosshair)
-- ----------------------------------------------------------------------

local function DrawMinecraftCrosshairAxes()
    local CamPos    = EyePos()
    local CamAng    = EyeAngles()
    local Dist      = 24
    local AxisLen   = 1.5
    local Origin    = CamPos + CamAng:Forward() * Dist

    local Center2D  = Origin:ToScreen()
    local PosX2D    = (Origin + Vector(AxisLen, 0, 0)):ToScreen()
    local PosY2D    = (Origin + Vector(0, AxisLen, 0)):ToScreen()
    local PosZ2D    = (Origin + Vector(0, 0, AxisLen)):ToScreen()

    if not Center2D.visible then return end

    local CX = math.floor(Center2D.x)
    local CY = math.floor(Center2D.y)

    local function DrawThickAxisLine(X1, Y1, X2, Y2, Col)
        surface.SetDrawColor(Col.r, Col.g, Col.b, Col.a)
        surface.DrawLine(X1, Y1, X2, Y2)
        surface.DrawLine(X1 + 1, Y1, X2 + 1, Y2)
        surface.DrawLine(X1, Y1 + 1, X2, Y2 + 1)
    end

    if PosX2D.visible then
        DrawThickAxisLine(CX, CY, math.floor(PosX2D.x), math.floor(PosX2D.y), Color(255, 60, 60, 240))
        draw.SimpleText("X", "gmm_UI_F3_Small", PosX2D.x + 3, PosX2D.y - 7, Color(255, 100, 100, 255))
    end

    if PosY2D.visible then
        DrawThickAxisLine(CX, CY, math.floor(PosY2D.x), math.floor(PosY2D.y), Color(60, 240, 60, 240))
        draw.SimpleText("Y", "gmm_UI_F3_Small", PosY2D.x + 3, PosY2D.y - 7, Color(100, 255, 100, 255))
    end

    if PosZ2D.visible then
        DrawThickAxisLine(CX, CY, math.floor(PosZ2D.x), math.floor(PosZ2D.y), Color(60, 130, 255, 240))
        draw.SimpleText("Z", "gmm_UI_F3_Small", PosZ2D.x + 3, PosZ2D.y - 7, Color(120, 170, 255, 255))
    end
end

-- ----------------------------------------------------------------------
-- Отрисовка вращающейся 3D-модели целевого объекта
-- ----------------------------------------------------------------------

local function DrawRotatingEntityPreview(TargetEnt)
    if not IsValid(TargetEnt) or TargetEnt:IsWorld() then return end
    local ModelName = TargetEnt:GetModel()
    if ModelName == nil or ModelName == "" or not util.IsValidModel(ModelName) then return end

    if PreviewModelName ~= ModelName then
        if IsValid(PreviewModelEntity) then
            PreviewModelEntity:Remove()
        end
        PreviewModelEntity = ClientsideModel(ModelName, RENDERGROUP_OPAQUE)
        if IsValid(PreviewModelEntity) then
            PreviewModelEntity:SetNoDraw(true)
        end
        PreviewModelName = ModelName
    end

    if not IsValid(PreviewModelEntity) then return end

    local BoxSize = 170
    local BoxX    = ScrW() - BoxSize - 12
    local BoxY    = ScrH() - BoxSize - 12

    draw.RoundedBox(4, BoxX - 2, BoxY - 2, BoxSize + 4, BoxSize + 4, Color(0, 0, 0, 210))
    draw.RoundedBox(2, BoxX, BoxY, BoxSize, BoxSize, Color(20, 25, 32, 230))

    local Min, Max = PreviewModelEntity:GetModelBounds()
    if Min == nil or Max == nil then return end

    local Center   = (Min + Max) * 0.5
    local Radius   = math.max(Min:Distance(Max) * 0.5, 4)
    local CamDist  = Radius / math.sin(math.rad(22.5))
    local SpinAng  = Angle(16, (RealTime() * 45) % 360, 0)
    local CamPos   = Center + SpinAng:Forward() * -CamDist

    cam.Start3D(CamPos, (Center - CamPos):Angle(), 45, BoxX, BoxY, BoxSize, BoxSize, 1, 4096)
    render.SuppressEngineLighting(true)
    render.SetLightingOrigin(Center)
    render.ResetModelLighting(0.35, 0.35, 0.35)
    render.SetModelLighting(BOX_TOP   , 0.9, 0.9, 0.9)
    render.SetModelLighting(BOX_FRONT , 0.7, 0.7, 0.7)
    render.SetModelLighting(BOX_RIGHT , 0.5, 0.5, 0.5)

    PreviewModelEntity:SetAngles(Angle(0, 0, 0))
    PreviewModelEntity:SetPos(Vector(0, 0, 0))
    PreviewModelEntity:DrawModel()

    render.SuppressEngineLighting(false)
    cam.End3D()

    surface.SetDrawColor(80, 120, 180, 180)
    surface.DrawOutlinedRect(BoxX - 1, BoxY - 1, BoxSize + 2, BoxSize + 2)

    local ShortClass = TargetEnt:GetClass()
    draw.SimpleText(ShortClass, "gmm_UI_F3_Small", BoxX + BoxSize / 2, BoxY + BoxSize - 14, ColorLineText, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

-- ----------------------------------------------------------------------
-- DrawOverlay: Экран F3
-- ----------------------------------------------------------------------

local function IsMenuOverlayOpen__()
    if IsValid(g_SpawnMenu) and g_SpawnMenu:IsVisible() then return true end
    if IsValid(g_ContextMenu) and g_ContextMenu:IsVisible() then return true end
    return false
end

local LastF3DrawFrame__          = -1
local LastF3OverlayDrawFrame__  = -1

local function DrawF3Overlay__()
    local Frame = FrameNumber()
    if LastF3DrawFrame__ == Frame then return end
    LastF3DrawFrame__ = Frame

    if gui.IsGameUIVisible() or gui.IsConsoleVisible() then return end
    if not IsValid(LocalPlayer()) then return end

    local ConVar_F3      = GMM.ConVars.GetBool("debug_f3") or (GMM.Maps.Goofy and math.random() > 0.99)
    local ConVar_ShowHit = GMM.ConVars.GetBool("debug_showhit")

    if not ConVar_F3 and not ConVar_ShowHit then return end

    local Position = EyePos()
    local Angle    = EyeAngles()
    local HitMask  = GetHitMask()

    if HitMask == 0 then
        LastHitPos    = nil
        LastHitNormal = nil
        LastHitEntity = nil
        return
    end

    local Filter = LocalPly
    if bit.band(CurrentSurfaces, SurfaceEntities + SurfaceProps) ~= SurfaceEntities + SurfaceProps then
        Filter = TraceFilter
    end

    local Trace = util.TraceLine({
        start  = Position,
        endpos = Position + Angle:Forward() * 32768,
        filter = Filter,
        mask   = HitMask
    })

    local HitPos    = Trace.HitPos
    local HitEntity = Trace.Entity
    local Hit       = Trace.Hit and IsHitAllowed(Trace)

    if Hit then
        LastHitPos    = HitPos
        LastHitNormal = Trace.HitNormal
    else
        LastHitPos    = nil
        LastHitNormal = nil
        HitEntity     = nil
    end

    LastHitEntity = nil
    if Hit and IsValid(HitEntity) and not HitEntity:IsWorld() then
        LastHitEntity = HitEntity
    end

    if not ConVar_F3 then return end
    if IsMenuOverlayOpen__() then return end

    local NowReal = RealTime()
    if NowReal >= NextF3AnomalySync then
        NextF3AnomalySync = NowReal + 1.5
        local NeedList = (GMM_C.AnomalyState == nil) or (not GMM_C.AnomalyState.ListReceived)
        net.Start("gmm_AnomalyStateRequest")
        net.WriteBool(NeedList)
        net.SendToServer()
    end

    local F3Flags   = GMM.ConVars.GetInt("debug_f3_flags")
    local ScrWidth  = ScrW()
    local LeftX     = 10
    local LeftY     = 10
    local RightX    = ScrWidth - 10
    local RightY    = 10

    -- ==================================================================
    -- ЛЕВАЯ КОЛОНКА
    -- ==================================================================

    -- 1. Шапка
    local LineH = DrawF3Line(LeftX, LeftY, "GMM Engine [Debug F3 Screen]")
    LeftY = LeftY + LineH

    -- 2. Производительность
    if bit.band(F3Flags, FlagPerformance) ~= 0 then
        FpsAccumulator = FpsAccumulator + 1
        if NowReal - FpsLastSecTime >= 1 then
            FpsCurrentSec  = FpsAccumulator
            FpsAccumulator = 0
            FpsLastSecTime = NowReal
        end

        local InstantFps = math.floor(1 / RealFrameTime())
        local FrameMs    = RealFrameTime() * 1000
        local PingText   = ""
        if IsValid(LocalPly) then
            PingText = " | Ping: " .. tostring(LocalPly:Ping()) .. " ms"
        end

        LineH = DrawF3Line(LeftX, LeftY, string.format("FPS: %d [avg: %d] (%.1f ms)%s", InstantFps, FpsCurrentSec, FrameMs, PingText))
        LeftY = LeftY + LineH
    end

    -- 3. Сервер
    if bit.band(F3Flags, FlagServer) ~= 0 then
        local Host = GetHostName()
        if game.SinglePlayer() then Host = "Singleplayer Server" end
        local PlayersText = string.format("%d / %d players", #player.GetAll(), game.MaxPlayers())
        local TickRate    = math.floor(1 / engine.TickInterval())
        local UptimeSec   = math.floor(CurTime())
        local UpH         = math.floor(UptimeSec / 3600)
        local UpM         = math.floor((UptimeSec % 3600) / 60)
        local UpS         = UptimeSec % 60
        local UptimeText  = string.format("%02d:%02d:%02d", UpH, UpM, UpS)

        LineH = DrawF3Line(LeftX, LeftY, string.format("Server: %s (%s)", Host, PlayersText))
        LeftY = LeftY + LineH
        LineH = DrawF3Line(LeftX, LeftY, string.format("Tickrate: %d t/s | Uptime: %s", TickRate, UptimeText))
        LeftY = LeftY + LineH
    end

    -- 4. Окружение
    if bit.band(F3Flags, FlagEnvironment) ~= 0 then
        local MapName = game.GetMap()
        local DspId   = "Default"
        if IsValid(LocalPly) and LocalPly.GetDSP ~= nil then
            DspId = tostring(LocalPly:GetDSP())
        end
        LineH = DrawF3Line(LeftX, LeftY, string.format("Map: %s | DSP: %s", MapName, DspId))
        LeftY = LeftY + LineH
    end

    if FlagAmbient ~= nil and bit.band(F3Flags, FlagAmbient) ~= 0 then
        local Info = nil
        if GMM_C.Environment ~= nil and GMM_C.Environment.GetDebugInfo ~= nil then
            Info = GMM_C.Environment.GetDebugInfo()
        end
        if Info ~= nil then
            local TrackName = "NONE"
            if Info.MusicUrl ~= "" then
                TrackName = string.match(Info.MusicUrl, "([^/]+)$") or Info.MusicUrl
                if #TrackName > 64 then TrackName = string.sub(TrackName, 1, 64) .. "..." end
            end
            LineH = DrawF3Line(LeftX, LeftY, string.format("Ambient Music: [%s] %s", Info.MusicState, TrackName))
            LeftY = LeftY + LineH
            LineH = DrawF3Line(LeftX, LeftY, string.format("Track Time: %s / %s | Left: %s | Vol: %.2f / %.2f",
                FormatTime(Info.MusicTime), FormatTime(Info.MusicLength), FormatTime(Info.MusicRemaining),
                Info.MusicVolume, Info.MusicTargetVolume))
            LeftY = LeftY + LineH
            LineH = DrawF3Line(LeftX, LeftY, string.format("Duck: %.2f | Void: %.2f | Old Channel: %s | Crossfade Left: %.1fs",
                Info.MusicDuck, Info.MusicVoidMute, Info.MusicOld and "YES" or "NO", Info.OldFadeRemaining))
            LeftY = LeftY + LineH
            LineH = DrawF3Line(LeftX, LeftY, string.format("Ambient Sounds: %d total | %d active | %d music | Mute: %.2f | Radio: %.2f | Silence: %.2f",
                Info.SoundsTotal, Info.SoundsPlaying, Info.SoundsMusic, Info.AmbientMute, Info.RadioMute, Info.SilenceMute))
            LeftY = LeftY + LineH
        end
    end

    -- 5. Координаты игрока
    if bit.band(F3Flags, FlagPlayerPos) ~= 0 then
        local PlyPos = Position
        if IsValid(LocalPly) then PlyPos = LocalPly:GetPos() end
        LineH = DrawF3Line(LeftX, LeftY, string.format("XYZ: %.3f / %.3f / %.3f", PlyPos.x, PlyPos.y, PlyPos.z))
        LeftY = LeftY + LineH
        LineH = DrawF3Line(LeftX, LeftY, string.format("Block Grid: %d / %d / %d", math.floor(PlyPos.x), math.floor(PlyPos.y), math.floor(PlyPos.z)))
        LeftY = LeftY + LineH
    end

    -- 6. Углы и направление
    if bit.band(F3Flags, FlagPlayerAngles) ~= 0 then
        LineH = DrawF3Line(LeftX, LeftY, GetFacingString(Angle))
        LeftY = LeftY + LineH
        LineH = DrawF3Line(LeftX, LeftY, string.format("Angles: Pitch: %.1f° | Yaw: %.1f° | Roll: %.1f°", Angle.p, Angle.y, Angle.r))
        LeftY = LeftY + LineH
    end

    -- 7. Состояние игрока и анимация
    if bit.band(F3Flags, FlagPlayerStats) ~= 0 and IsValid(LocalPly) then
        local Vel      = LocalPly:GetVelocity()
        local SpeedTot = Vel:Length()
        local State    = "Air"
        if LocalPly:OnGround() then
            State = "Ground"
        elseif LocalPly:WaterLevel() > 0 then
            State = "Water"
        end
        if LocalPly:Crouching() then State = State .. " + Duck" end
        if LocalPly:IsSprinting() then State = State .. " + Sprint" end

        LineH = DrawF3Line(LeftX, LeftY, string.format("HP: %d/%d | Armor: %d | Move: [%s] (%.1f u/s)", LocalPly:Health(), LocalPly:GetMaxHealth(), LocalPly:Armor(), State, SpeedTot))
        LeftY = LeftY + LineH

        local SeqId   = LocalPly:GetSequence()
        local SeqName = LocalPly:GetSequenceName(SeqId) or "None"
        local Cycle   = LocalPly:GetCycle()
        local Rate    = LocalPly:GetPlaybackRate()
        LineH = DrawF3Line(LeftX, LeftY, string.format("Anim Sequence: %s [#%d] (Cycle: %.2f | Rate: %.1f)", SeqName, SeqId, Cycle, Rate))
        LeftY = LeftY + LineH
    end

    -- 8. Оружие в руках
    if bit.band(F3Flags, FlagWeapon) ~= 0 and IsValid(LocalPly) then
        local Wep = LocalPly:GetActiveWeapon()
        if IsValid(Wep) then
            local WepClass = Wep:GetClass()
            local WepName  = Wep:GetPrintName() or WepClass
            local Clip1    = Wep:Clip1()
            local MaxClip1 = Wep:GetMaxClip1()
            local Ammo1    = LocalPly:GetAmmoCount(Wep:GetPrimaryAmmoType())
            local AmmoName = game.GetAmmoName(Wep:GetPrimaryAmmoType()) or "None"

            local AmmoInfo = string.format("Clip: %d/%d | Reserve: %d [%s]", Clip1, MaxClip1, Ammo1, AmmoName)
            if Clip1 < 0 then
                AmmoInfo = string.format("Reserve: %d [%s]", Ammo1, AmmoName)
            end

            LineH = DrawF3Line(LeftX, LeftY, string.format("Weapon: %s (%s)", WepName, WepClass))
            LeftY = LeftY + LineH
            LineH = DrawF3Line(LeftX, LeftY, AmmoInfo)
            LeftY = LeftY + LineH
        else
            LineH = DrawF3Line(LeftX, LeftY, "Weapon: Hands / None")
            LeftY = LeftY + LineH
        end
    end

    -- 9. Освещение
    if bit.band(F3Flags, FlagLight) ~= 0 then
        local LightVec = render.GetLightColor(Position)
        local LightR   = math.Clamp(math.floor(LightVec.x * 255), 0, 255)
        local LightG   = math.Clamp(math.floor(LightVec.y * 255), 0, 255)
        local LightB   = math.Clamp(math.floor(LightVec.z * 255), 0, 255)

        local LightText = string.format("Light Color: R: %d G: %d B: %d", LightR, LightG, LightB)
        local LHeight, LWidth = DrawF3Line(LeftX, LeftY, LightText)

        local SwatchSize = LHeight - 2
        local SwatchX    = LeftX + LWidth + 4
        local SwatchY    = LeftY + 1

        surface.SetDrawColor(0, 0, 0, 220)
        surface.DrawRect(SwatchX - 1, SwatchY - 1, SwatchSize + 2, SwatchSize + 2)
        surface.SetDrawColor(LightR, LightG, LightB, 255)
        surface.DrawRect(SwatchX, SwatchY, SwatchSize, SwatchSize)
        surface.SetDrawColor(ColorLightBorder)
        surface.DrawOutlinedRect(SwatchX - 1, SwatchY - 1, SwatchSize + 2, SwatchSize + 2)

        LeftY = LeftY + LHeight
    end

    -- 10. Модуль подсистемы аномалий
    if FlagAnomalies ~= nil and bit.band(F3Flags, FlagAnomalies) ~= 0 then
        local State = GMM_C.AnomalyState
        local CoreUnlocked = GMM_C.Func and GMM.Func.CoreCompleted and GMM.Func.CoreCompleted()

        LineH = DrawF3Line(LeftX, LeftY, ":: ANOMALY SUBSYSTEM ::")
        LeftY = LeftY + LineH

        if not CoreUnlocked then
            LineH = DrawF3Line(LeftX, LeftY, "Status: OFFLINE (Core Incomplete)")
            LeftY = LeftY + LineH
        elseif State ~= nil then
            local ModeText = State.Status or "Unknown"
            local Silence  = NowReal - math.max(State.LastReply or 0, 0)
            if Silence > 4.0 then ModeText = "NoReply" end

            LineH = DrawF3Line(LeftX, LeftY, string.format("Mode: %s", ModeText))
            LeftY = LeftY + LineH

            local WaveDuration = (GMM.Anomaly and tonumber(GMM.Anomaly.WaveDuration)) or 3600
            local WaveElapsed  = tonumber(State.WaveElapsed) or 0
            if State.LastReply ~= nil and State.LastReply > 0 then
                WaveElapsed = WaveElapsed + math.max(NowReal - State.LastReply, 0)
            end
            if WaveElapsed < 0 then WaveElapsed = 0 end
            if WaveElapsed > WaveDuration then WaveElapsed = WaveDuration end
            local ActivityPct = math.floor((WaveElapsed / WaveDuration) * 100 + 0.5)
            local WaveMin     = math.floor(WaveElapsed / 60)
            local WaveSec     = math.floor(WaveElapsed) % 60
            local TotalMin    = math.floor(WaveDuration / 60)
            LineH = DrawF3Line(LeftX, LeftY, string.format("Аномальность: %d%% | Волна: %02d:%02d / %02d:00", ActivityPct, WaveMin, WaveSec, TotalMin))
            LeftY = LeftY + LineH

            if ModeText == "Fast" and State.FastKey ~= "" then
                local Title = State.FastTitle
                if Title == nil or Title == "" then Title = State.FastKey end
                LineH = DrawF3Line(LeftX, LeftY, string.format("Active Flare: %s", Title))
                LeftY = LeftY + LineH
            end

            if State.LastKey and State.LastKey ~= "" and State.LastClock and State.LastClock > 0 then
                local LastAgo   = math.max(NowReal - (State.LastAt or NowReal), 0)
                local LastTitle = State.LastTitle
                if LastTitle == nil or LastTitle == "" then LastTitle = State.LastKey end
                local Src = State.LastSource or "timer"
                LineH = DrawF3Line(LeftX, LeftY, string.format("Last: %s [%s] (%s)", LastTitle, Src, FormatAgo(LastAgo)))
                LeftY = LeftY + LineH
            end

            if State.List and #State.List > 0 then
                local UnlockedCount = 0
                for i = 1, #State.List do
                    if State.Unlocked and State.Unlocked[State.List[i].Key] then
                        UnlockedCount = UnlockedCount + 1
                    end
                end
                local TotalCount = #State.List
                local Pct = math.floor((UnlockedCount / TotalCount) * 100)
                LineH = DrawF3Line(LeftX, LeftY, string.format("Discovered Signals: %d/%d (%d%%)", UnlockedCount, TotalCount, Pct))
                LeftY = LeftY + LineH
            end
        end
    end

    -- ----------------------------------------------------------------------
    -- Функции: DrawF3Line
    -- Поля GMM.AI.DebugState: Code, ExpiresAt, BusyStartTime, ErrorUntil, Detail
    -- ----------------------------------------------------------------------

    local ShowAiModule = true
    if FlagAiSubsystem ~= nil and FlagAiSubsystem ~= 0 then
        ShowAiModule = (bit.band(F3Flags, FlagAiSubsystem) ~= 0)
    end

    if ShowAiModule then
        LineH = DrawF3Line(LeftX, LeftY, ":: AI SUBSYSTEM ::")
        LeftY = LeftY + LineH

        local AiData      = GMM.AI and GMM.AI.DebugState
        local AiCode      = 1
        local AiCooldown  = 0
        local AiElapsed   = 0
        local AiErrorLeft = 0
        local DetailText  = ""

        if AiData ~= nil then
            AiCode = AiData.Code or 1
            if AiData.ExpiresAt then
                AiCooldown = math.Clamp(AiData.ExpiresAt - NowReal, 0, AiCooldownMax)
            end
            if AiData.BusyStartTime and AiData.BusyStartTime > 0 then
                AiElapsed = math.max(NowReal - AiData.BusyStartTime, 0)
            end
            if AiCode == 4 and AiData.ExpiresAt then
                AiErrorLeft = math.Clamp(AiData.ExpiresAt - NowReal, 0, 2)
            end
            if AiData.Detail and AiData.Detail ~= "" then
                DetailText = AiData.Detail
            end
        end

        local StatusText = "Ничего не происходит"
        local TimerText  = string.format("-- / %.1fs", AiCooldownMax)

        if AiCode == 2 then
            StatusText = "Запрос идёт..."
            TimerText  = string.format("Ожидание ответа (%.1fs)", AiElapsed)
        elseif AiCode == 4 then
            StatusText = "Получена ошибка"
            if AiErrorLeft > 0 then
                TimerText = string.format("Сброс через %.1fs, кулдаун не ставится", AiErrorLeft)
            else
                TimerText = "Кулдаун не ставится"
            end
        elseif AiCooldown > 0 then
            if AiCode == 3 then
                StatusText = "Запрос успешно передан"
            else
                StatusText = "Кулдаун"
            end
            TimerText = string.format("%.1fs / %.1fs", AiCooldown, AiCooldownMax)
        end

        LineH = DrawF3Line(LeftX, LeftY, string.format("Status: %s", StatusText))
        LeftY = LeftY + LineH

        LineH = DrawF3Line(LeftX, LeftY, string.format("Timer: %s", TimerText))
        LeftY = LeftY + LineH

        if DetailText ~= "" then
            LineH = DrawF3Line(LeftX, LeftY, string.format("Detail: %s", DetailText))
            LeftY = LeftY + LineH
        end
    end

    -- ==================================================================
    -- ПРАВАЯ КОЛОНКА (Targeted Block / Targeted Entity)
    -- ==================================================================

    -- 12. Точка попадания луча
    if bit.band(F3Flags, FlagHitPos) ~= 0 then
        if Hit then
            local Distance = Position:Distance(HitPos)
            LineH = DrawF3Line(RightX, RightY, string.format("Targeted Pos: %.1f / %.1f / %.1f", HitPos.x, HitPos.y, HitPos.z), true)
            RightY = RightY + LineH
            LineH = DrawF3Line(RightX, RightY, string.format("Distance: %.1f units", Distance), true)
            RightY = RightY + LineH
            if LastHitNormal ~= nil then
                LineH = DrawF3Line(RightX, RightY, string.format("Surface Normal: %.2f / %.2f / %.2f", LastHitNormal.x, LastHitNormal.y, LastHitNormal.z), true)
                RightY = RightY + LineH
            end
        else
            LineH = DrawF3Line(RightX, RightY, "Targeted: None (Sky/Void)", true)
            RightY = RightY + LineH
        end
    end

    -- 13. Информация об энтити под прицелом
    if bit.band(F3Flags, FlagHitEntity) ~= 0 and IsValid(HitEntity) and not HitEntity:IsWorld() then
        RightY = RightY + 4
        LineH = DrawF3Line(RightX, RightY, string.format("Targeted Entity: %s [#%d]", HitEntity:GetClass(), HitEntity:EntIndex()), true)
        RightY = RightY + LineH

        local ModelName = HitEntity:GetModel()
        if ModelName ~= nil and ModelName ~= "" then
            LineH = DrawF3Line(RightX, RightY, string.format("Model: %s", ModelName), true)
            RightY = RightY + LineH
        end

        if HitEntity:IsPlayer() then
            LineH = DrawF3Line(RightX, RightY, string.format("Player: %s (HP: %d | Armor: %d)", HitEntity:Nick(), HitEntity:Health(), HitEntity:Armor()), true)
            RightY = RightY + LineH
        else
            local Hp = HitEntity:Health()
            if Hp > 0 then
                LineH = DrawF3Line(RightX, RightY, string.format("Health: %d", Hp), true)
                RightY = RightY + LineH
            end
        end

        local MaterialName = HitEntity:GetMaterial()
        if MaterialName ~= nil and MaterialName ~= "" then
            LineH = DrawF3Line(RightX, RightY, string.format("Override Mat: %s", MaterialName), true)
            RightY = RightY + LineH
        end
    end

    -- 14. Оси координат по центру экрана
    if bit.band(F3Flags, FlagCrosshairAxis) ~= 0 then
        DrawMinecraftCrosshairAxes()
    end

    -- 15. Вращающаяся 3D-модель объекта
    if bit.band(F3Flags, FlagEntityPreview) ~= 0 then
        DrawRotatingEntityPreview(HitEntity)
    end
end

local HasGamemodeDrawOverlay__ = false

if GAMEMODE ~= nil then
    HasGamemodeDrawOverlay__ = true
    local BaseDrawOverlay__ = GAMEMODE.DrawOverlay
    function GAMEMODE:DrawOverlay()
        if BaseDrawOverlay__ ~= nil then
            BaseDrawOverlay__(self)
        end
        LastF3OverlayDrawFrame__ = FrameNumber()
        DrawF3Overlay__()
    end
end

hook.Add("DrawOverlay", "gmm_F3_DrawOverlay", function()
    if not HasGamemodeDrawOverlay__ then
        LastF3OverlayDrawFrame__ = FrameNumber()
        DrawF3Overlay__()
    end
end)

-- Страховка: если DrawOverlay не вызвался на прошлом кадре,
-- рисуем F3 в HUDPaint, чтобы экран гарантированно был виден.
hook.Add("HUDPaint", "gmm_interface_draw_coordinates", function()
    if LastF3OverlayDrawFrame__ < (FrameNumber() - 1) then
        DrawF3Overlay__()
    end
end)

-- ----------------------------------------------------------------------
-- 3D-отрисовка точки попадания луча (при включенном debug_showhit)
-- ----------------------------------------------------------------------

hook.Add("PostDrawTranslucentRenderables", "gmm_draw_hit_point", function()
    if not GMM.ConVars.GetBool("debug_showhit") then return end
    if not LastHitPos then return end

    render.DrawWireframeSphere(LastHitPos, 1, 12, 12, Color(255, 255, 0, 255), true)

    if LastHitNormal then
        render.DrawLine(LastHitPos, LastHitPos + LastHitNormal * 15, Color(0, 255, 0, 255), true)
    end
end)

-- ----------------------------------------------------------------------
-- Подсветка энтити под прицелом (Halo)
-- ----------------------------------------------------------------------

hook.Add("PreDrawHalos", "gmm_draw_hit_halo", function()
    if not GMM.ConVars.GetBool("debug_showhit") then return end
    if not IsValid(LastHitEntity) then return end

    HaloEntities[1] = LastHitEntity
    halo.Add(HaloEntities, HaloColor, 2, 2, 2, true, true)
end)

-- ----------------------------------------------------------------------
-- Отрисовка зон эмбиент звуков
-- ----------------------------------------------------------------------

hook.Add("PostDrawTranslucentRenderables", "gmm_debug_draw_ambient_sounds", function()
    if not (GMM.ConVars.GetBool("debug_showsounds") or (GMM.Maps.Goofy and math.random() > 0.9)) then return end

    local CurrentTime = RealTime()

    for i = 1, #GMM_C.Environment.AmbientSounds do
        local SoundData = GMM_C.Environment.AmbientSounds[i]
        local Channel

        if SoundData ~= nil and IsValid(SoundData.channel) then
            Channel = SoundData.channel
        end

        if Channel ~= nil then
            local Position  = SoundData.target
            local Volume    = SoundData.volume
            local IDistance = SoundData.minDist
            local ADistance = SoundData.maxDist
            local Speed     = SoundData.speed
            local StartTime = SoundData.startTime
            local Length    = Channel:GetLength()

            if StartTime and Length ~= nil and Length > 0 then
                if type(Position) == "number" then
                    local Target = Position
                    if GMM_C.Data.Positions then
                        Position = GMM_C.Data.Positions[Target]
                        if Position ~= nil then
                            if TypeID(Position) ~= TYPE_VECTOR then
                                Position = Vector(0, 0, 0)
                            end
                        else
                            Position = Vector(0, 0, 0)
                        end
                    else
                        Position = Vector(0, 0, 0)
                    end
                end

                local Progress = math.Clamp((CurrentTime - StartTime) / Length, 0, 1)
                local Alpha    = math.Clamp(Volume / 50, 0, 1)

                local R, G, B = 0, 0, 0
                if Speed <= 1 then
                    R = 255 * Speed
                    G = 0
                    B = 255 * (1 - Speed)
                else
                    local T = math.Clamp((Speed - 1) / 5, 0, 1)
                    R = 255 * (1 - T)
                    G = 255 * T
                    B = 0
                end

                local Col = Color(R, G, B, 255 * Alpha)
                if CurrentTime - StartTime > (Length / Speed) then
                    Col = Color(255, 255, 255, 255 * Alpha)
                end

                render.DrawWireframeSphere(Position, IDistance, 6 + 24 * Progress, 6 + 24 * Progress, Color(0, 255, 0, 255 * Alpha))
                render.DrawWireframeSphere(Position, ADistance, 6 + 24 * Progress, 6 + 24 * Progress, Col)
            end
        end
    end
end)