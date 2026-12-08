-- =============================================================================
-- GMM HUD: GOLU CYBER INTERFACE (Config_GOLU Direct Port)
-- Architecture: Pure Lua 5.1 | Shared (Server Sync + Client Render)
-- Module: GMM_C.GoluHUD
-- =============================================================================

AddCSLuaFile()

-- =============================================================================
-- СЕРВЕРНАЯ ЧАСТЬ: Авторитетная синхронизация здоровья func_breakable
-- =============================================================================
if SERVER then
    util.AddNetworkString("gmm_hud_sync_hp")
    util.AddNetworkString("gmm_hud_req_hp")

    local function SendEntityHP(Victim, Recipient, CalculatedHP)
        if not IsValid(Victim) then return end
        local EntIdx = Victim:EntIndex()
        local CurHP = CalculatedHP or Victim:Health()
        local MaxHP = Victim:GetMaxHealth()
        if MaxHP <= 0 then
            MaxHP = math.max(CurHP, 100)
        end

        net.Start("gmm_hud_sync_hp")
        net.WriteUInt(EntIdx, 16)
        net.WriteInt(math.floor(CurHP), 32)
        net.WriteInt(math.floor(MaxHP), 32)
        if Recipient and IsValid(Recipient) and Recipient:IsPlayer() then
            net.Send(Recipient)
        else
            net.Broadcast()
        end
    end

    hook.Add("EntityTakeDamage", "gmm_hud_server_damage_sync", function(Victim, DmgInfo)
        if not IsValid(Victim) then return end
        local Attacker = DmgInfo:GetAttacker()
        local IncomingDmg = DmgInfo:GetDamage()
        local EstHP = math.max(0, Victim:Health() - IncomingDmg)

        SendEntityHP(Victim, Attacker, EstHP)
    end)

    hook.Add("PostEntityTakeDamage", "gmm_hud_server_post_damage_sync", function(Victim, DmgInfo, TookDamage)
        if not IsValid(Victim) or not TookDamage then return end
        SendEntityHP(Victim, DmgInfo:GetAttacker(), math.max(0, Victim:Health()))
    end)

    net.Receive("gmm_hud_req_hp", function(Len, Ply)
        if not IsValid(Ply) then return end
        local EntIdx = net.ReadUInt(16)
        local Target = Entity(EntIdx)
        if IsValid(Target) then
            SendEntityHP(Target, Ply, Target:Health())
        end
    end)
end

if not CLIENT then return end

-- =============================================================================
-- КЛИЕНТСКАЯ ЧАСТЬ
-- =============================================================================
GMM_C = GMM_C or {}
GMM_C.GoluHUD = GMM_C.GoluHUD or {}

local WireframeMat = Material("models/wireframe")

local HUDState = {
    LClickTimer        = 0,
    RClickTimer        = 0,
    ShakeX             = 0,
    ShakeY             = 0,
    CrosshairDriftX    = 0,
    CrosshairDriftY    = 0,
    CamRotSlow         = Angle(0, 0, 0),
    CamRotSmooth       = Angle(0, 0, 0),
    CamRotFast         = Angle(0, 0, 0),
    LoopTimer          = 0,
    RareRand           = math.random(),
    HaloTarget         = nil,
    HaloColor          = Color(255, 0, 0, 255),
    SmoothHealth       = 100,
    GoluCurX           = 100,
    GoluCurY           = 50,
    WireframeAlpha     = 0,
    LastTargetModel    = "",
    LastTargetEnt      = nil,
    LastTargetHP       = 0,
    KillStreak         = 0,
    LastKillTime       = 0,
    LastHitTime        = 0,
    BannerPhase        = 0,
    SpeechParticles    = {},
    EntityHP           = {},
    EntityMaxHP        = {},
    LastReqTime        = 0,
    LastRenderFrame    = 0,
    LastRenderTime     = 0
}

local GlitchChars = {
    "█", "▓", "▒", "░", "⛧", "☣", "☠", "✦", "✧",
    "⚡", "⨳", "⨂", "⨀", "⊗", "⊕", "◇", "◆", "▌", "▐"
}

local HitPhrases = {
    "HIT", "TAGGED", "CONTACT", "CRITICAL", "PUNCTURED", "FLESH HIT", "DIRECT HIT"
}

local KillPhrases = {
    "NICE SHOT!", "TARGET DOWN", "NEUTRALIZED", "CLEAN KILL", "TERMINATED", "FLATLINED"
}

local MultiKillPhrases = {
    [2] = "DOUBLE KILL!",
    [3] = "TRIPLE KILL!",
    [4] = "OVERKILL!!",
    [5] = "MASSACRE!!",
    [6] = "EXTERMINATION!!"
}

local CachedMaterials = {}
local CachedFonts = {}
local SkullModelInstance = nil
local WireframeModelInstance = nil

-- ВОЗВРАТ ОРИГИНАЛЬНОГО ШРИФТА VT323
local FontSizes = {25, 30, 40, 50, 60, 75, 80, 100, 120, 200}
local FontBlurs = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10}

for _, Size in ipairs(FontSizes) do
    for _, Blur in ipairs(FontBlurs) do
        local FontID = "gmm_Golu_" .. Size .. "_" .. Blur
        surface.CreateFont(FontID, {
            font      = "VT323",
            size      = Size,
            weight    = 500,
            blursize  = Blur,
            antialias = true,
            extended  = true
        })
        CachedFonts[Size .. "_" .. Blur] = FontID
    end
end

local function GetMaterialSafe(Path, FallbackPath)
    if CachedMaterials[Path] then
        return CachedMaterials[Path]
    end

    local Mat = Material(Path, "smooth mips")
    if Mat:IsError() and FallbackPath then
        Mat = Material(FallbackPath, "smooth mips")
    end

    CachedMaterials[Path] = Mat
    return Mat
end

local function CalculateGlitchChance(Health)
    return 0.0001 + 0.9999 * math.exp(-Health / 20)
end

local function ScrambleGlitchText(Text, Chance)
    Text = tostring(Text or "")
    if Text == "" or Chance <= 0 then
        return Text
    end

    local Chars = {}
    local TextLength = #Text
    for i = 1, TextLength do
        local Char = string.sub(Text, i, i)
        if math.random() < Chance then
            Char = GlitchChars[math.random(1, #GlitchChars)]
        end
        Chars[i] = Char
    end

    return table.concat(Chars)
end

local function CreateBlockBar(Val, MaxVal, BarSegments)
    Val = math.max(0, Val or 0)
    MaxVal = math.max(1, MaxVal or 100)
    BarSegments = BarSegments or 10

    local Block = "█"
    local Empty = "░"
    local Fraction = math.Clamp(Val / MaxVal, 0, 1)
    local FullBlocks = math.floor(Fraction * BarSegments)
    local Remaining = BarSegments - FullBlocks

    local Bar = string.rep(Block, FullBlocks) .. string.rep(Empty, Remaining)
    if Val > MaxVal then
        Bar = Bar .. "++"
    end

    return Bar
end

local function GetRemainingDayTime()
    local Hour = tonumber(os.date("%H")) or 0
    local Min  = tonumber(os.date("%M")) or 0
    local Sec  = tonumber(os.date("%S")) or 0
    local TotalSec = Hour * 3600 + Min * 60 + Sec
    local RemSec = math.max(0, 86400 - TotalSec)
    local RHour = math.floor(RemSec / 3600)
    local RMin  = math.floor((RemSec % 3600) / 60)
    local RSec  = RemSec % 60
    return string.format("%02d:%02d:%02d", RHour, RMin, RSec)
end

local function DrawGoluGlowText(Text, Size, GlowBlur, X, Y, BaseColor, GlowColor, AlignX, AlignY)
    local GlowFontID = CachedFonts[Size .. "_" .. GlowBlur] or CachedFonts[Size .. "_0"]
    local BaseFontID = CachedFonts[Size .. "_0"]

    AlignX = AlignX or TEXT_ALIGN_LEFT
    AlignY = AlignY or TEXT_ALIGN_TOP

    for Ox = -2, 2, 2 do
        for Oy = -2, 2, 2 do
            draw.SimpleText(Text, GlowFontID, X + Ox, Y + Oy, GlowColor, AlignX, AlignY)
        end
    end

    draw.SimpleText(Text, BaseFontID, X, Y, BaseColor, AlignX, AlignY)
end

local function SpawnGoluCallout(Text, Col)
    if not Text or Text == "" then return end
    local W = ScrW()
    local CurGChance = CalculateGlitchChance(HUDState.SmoothHealth or 100)
    local SpawnX = W - HUDState.GoluCurX - 80
    local SpawnY = HUDState.GoluCurY + 160

    local Particle = {
        Text     = ScrambleGlitchText("[ " .. Text .. " ]", CurGChance * 0.25),
        X        = SpawnX,
        Y        = SpawnY,
        VelX     = -math.Rand(260, 420),
        VelY     = -math.Rand(80, 160),
        Gravity  = math.Rand(320, 440),
        Life     = 0,
        MaxLife  = math.Rand(2.2, 2.8),
        Color    = Col or Color(255, 230, 90, 255),
        Angle    = math.Rand(-8, 8),
        AngleVel = math.Rand(-14, 14)
    }

    HUDState.SpeechParticles[#HUDState.SpeechParticles + 1] = Particle
end

local function DrawProceduralCrosshair(CX, CY, Size, ReticleColor, Now)
    draw.NoTexture()

    local MatInner = Matrix()
    MatInner:Translate(Vector(CX, CY, 0))
    MatInner:Rotate(Angle(0, -Now * 200, 0))
    MatInner:Translate(Vector(-CX, -CY, 0))

    cam.PushModelMatrix(MatInner)
    surface.SetDrawColor(ReticleColor.r, ReticleColor.g, ReticleColor.b, 240)
    local ArmLen = Size * 0.4
    local Thick  = 2

    surface.DrawRect(CX - Thick * 0.5, CY - ArmLen - 4, Thick, ArmLen)
    surface.DrawRect(CX - Thick * 0.5, CY - ArmLen - 4, ArmLen * 0.5, Thick)

    surface.DrawRect(CX - Thick * 0.5, CY + 4, Thick, ArmLen)
    surface.DrawRect(CX - ArmLen * 0.5 + Thick * 0.5, CY + ArmLen + 4 - Thick, ArmLen * 0.5, Thick)

    surface.DrawRect(CX + 4, CY - Thick * 0.5, ArmLen, Thick)
    surface.DrawRect(CX + ArmLen + 4 - Thick, CY - ArmLen * 0.5 + Thick * 0.5, Thick, ArmLen * 0.5)

    surface.DrawRect(CX - ArmLen - 4, CY - Thick * 0.5, ArmLen, Thick)
    surface.DrawRect(CX - ArmLen - 4, CY - Thick * 0.5, Thick, ArmLen * 0.5)
    cam.PopModelMatrix()

    local MatOuter = Matrix()
    MatOuter:Translate(Vector(CX, CY, 0))
    MatOuter:Rotate(Angle(0, Now * 80, 0))
    MatOuter:Translate(Vector(-CX, -CY, 0))

    cam.PushModelMatrix(MatOuter)
    surface.SetDrawColor(ReticleColor.r, ReticleColor.g, ReticleColor.b, 170)
    local OuterDist = Size * 0.65
    surface.DrawRect(CX - 1, CY - OuterDist - 4, 2, 4)
    surface.DrawRect(CX - 1, CY + OuterDist, 2, 4)
    surface.DrawRect(CX - OuterDist - 4, CY - 1, 4, 2)
    surface.DrawRect(CX + OuterDist, CY - 1, 4, 2)
    cam.PopModelMatrix()

    local MatCenter = Matrix()
    MatCenter:Translate(Vector(CX, CY, 0))
    MatCenter:Rotate(Angle(0, Now * 45, 0))
    MatCenter:Translate(Vector(-CX, -CY, 0))

    cam.PushModelMatrix(MatCenter)
    surface.SetDrawColor(ReticleColor.r, ReticleColor.g, ReticleColor.b, 255)
    surface.DrawRect(CX - 2, CY - 2, 4, 4)
    cam.PopModelMatrix()

    local LineOffset = 45 + Size * 0.8
    surface.SetDrawColor(ReticleColor.r, ReticleColor.g, ReticleColor.b, 220)
    surface.DrawRect((CX - 25) - LineOffset, CY - 1, 25, 2)
    surface.DrawRect((CX + 25) + LineOffset - 25, CY - 1, 25, 2)

    surface.DrawRect((CX - 25) - LineOffset, CY - 4, 2, 8)
    surface.DrawRect((CX + 25) + LineOffset - 2, CY - 4, 2, 8)
end

function GMM_C.GoluHUD.ClearTarget()
    HUDState.HaloTarget = nil
end

function GMM_C.GoluHUD.ShouldDraw(Name)
    if Name == "CHudGMod" or Name == "CHudChat" then
        return nil
    end

    if Name == "CHudHealth" or Name == "CHudBattery" or Name == "CHudAmmo"
            or Name == "CHudSecondaryAmmo" or Name == "CHudCrosshair" or Name == "CHudZoom" then
        return false
    end

    return nil
end

function GMM_C.GoluHUD.Render(W, H, Now)
    W = W or ScrW()
    H = H or ScrH()
    Now = Now or RealTime()

    -- Регистрируем кадр и время рендера для сторожевого таймера
    HUDState.LastRenderFrame = FrameNumber()
    HUDState.LastRenderTime  = Now

    local Ply = LocalPlayer()
    if not IsValid(Ply) then return end

    local DeltaTime = FrameTime()

    local Health = math.max(Ply:Health(), 0)
    local Armor  = Ply:Armor()

    HUDState.SmoothHealth = Lerp(DeltaTime * 4, HUDState.SmoothHealth, Health)

    local IsLDown = input.IsMouseDown(MOUSE_LEFT)
    local IsRDown = input.IsMouseDown(MOUSE_RIGHT)

    HUDState.LClickTimer = IsLDown and 0 or (HUDState.LClickTimer + 1)
    HUDState.RClickTimer = IsRDown and 0 or (HUDState.RClickTimer + 1)

    HUDState.LoopTimer = HUDState.LoopTimer + 1
    if HUDState.LoopTimer > 100 then
        HUDState.LoopTimer = 0
        HUDState.RareRand = math.random()
    end

    local Vel = Ply:GetVelocity()
    local LocalVel = Ply:WorldToLocal(Ply:GetPos() + Vel)
    HUDState.ShakeX = HUDState.ShakeX + ((LocalVel.y / 400) - HUDState.ShakeX) * 0.1
    HUDState.ShakeY = HUDState.ShakeY + ((LocalVel.x / 400) - HUDState.ShakeY) * 0.1
    local ShakeLen = math.sqrt(HUDState.ShakeX^2 + HUDState.ShakeY^2)
    if ShakeLen > 1 then
        HUDState.ShakeX = HUDState.ShakeX / ShakeLen
        HUDState.ShakeY = HUDState.ShakeY / ShakeLen
    end

    local ShakeMultiplier = math.random(8, 12)
    local SX = HUDState.ShakeX * ShakeMultiplier
    local SY = HUDState.ShakeY * ShakeMultiplier

    local TargetDriftX = math.Clamp((LocalVel.y / 350) * 14, -18, 18)
    local TargetDriftY = math.Clamp((LocalVel.x / 350) * 14, -18, 18)
    HUDState.CrosshairDriftX = Lerp(DeltaTime * 8, HUDState.CrosshairDriftX, TargetDriftX)
    HUDState.CrosshairDriftY = Lerp(DeltaTime * 8, HUDState.CrosshairDriftY, TargetDriftY)

    local CamPos = EyePos()
    local CamAng = EyeAngles()
    HUDState.CamRotSlow   = LerpAngle(0.01,  HUDState.CamRotSlow,   CamAng)
    HUDState.CamRotSmooth = LerpAngle(0.085, HUDState.CamRotSmooth, CamAng)
    HUDState.CamRotFast   = LerpAngle(0.25,  HUDState.CamRotFast,   CamAng)

    local Ammo = -1
    local MaxAmmo = 0
    local TotalAmmo = 0
    local AltAmmo = -1
    local MaxAltAmmo = 0
    local TotalAltAmmo = 0
    local SingleAmmo = false
    local SingleAltAmmo = false
    local WepClass = ""
    local PriType = -1
    local SecType = -1

    local Wep = Ply:GetActiveWeapon()
    if IsValid(Wep) then
        WepClass = Wep:GetClass()
        Ammo = Wep:Clip1()
        MaxAmmo = Wep:GetMaxClip1()
        PriType = Wep:GetPrimaryAmmoType()
        TotalAmmo = (PriType > -1) and Ply:GetAmmoCount(PriType) or 0

        AltAmmo = Wep:Clip2()
        MaxAltAmmo = Wep:GetMaxClip2()
        SecType = Wep:GetSecondaryAmmoType()
        TotalAltAmmo = (SecType > -1) and Ply:GetAmmoCount(SecType) or 0

        SingleAmmo = (WepClass == "weapon_rpg" or WepClass == "weapon_frag" or WepClass == "weapon_slam")
        if (not SingleAmmo) and (MaxAmmo <= 0) and (TotalAmmo > 0) then
            SingleAmmo = true
        end
        SingleAltAmmo = (WepClass == "weapon_ar2" or WepClass == "weapon_smg1")
    end

    local EyeTrace = Ply:GetEyeTrace(MASK_SHOT)
    local TargetEnt = EyeTrace.Entity
    if not IsValid(TargetEnt) or TargetEnt:IsWorld() then
        TargetEnt = nil
    end

    local TargetClass = TargetEnt and TargetEnt:GetClass() or ""
    local TargetModel = TargetEnt and TargetEnt:GetModel() or ""
    local IsBrush = TargetEnt and (string.sub(TargetModel, 1, 1) == "*" or string.sub(TargetClass, 1, 5) == "func_") or false
    local IsDestructible = (TargetClass == "func_breakable" or TargetClass == "func_breakable_surf" or TargetClass == "func_physbox")

    local TargetEntHP = 0
    local TargetEntMaxHP = 100

    if TargetEnt then
        local EntIdx = TargetEnt:EntIndex()
        local EngineHP = tonumber(TargetEnt:Health()) or 0

        if not HUDState.EntityHP[EntIdx] then
            if EngineHP > 0 then
                HUDState.EntityHP[EntIdx] = EngineHP
            elseif IsDestructible then
                HUDState.EntityHP[EntIdx] = 100
            else
                HUDState.EntityHP[EntIdx] = 0
            end

            local EngineMaxHP = tonumber(TargetEnt:GetMaxHealth()) or 0
            HUDState.EntityMaxHP[EntIdx] = (EngineMaxHP > 0) and EngineMaxHP or math.max(HUDState.EntityHP[EntIdx], 100)

            if Now - HUDState.LastReqTime > 0.25 then
                HUDState.LastReqTime = Now
                net.Start("gmm_hud_req_hp")
                net.WriteUInt(EntIdx, 16)
                net.SendToServer()
            end
        else
            if EngineHP > 0 and EngineHP < HUDState.EntityHP[EntIdx] then
                HUDState.EntityHP[EntIdx] = EngineHP
            end
        end

        TargetEntHP = HUDState.EntityHP[EntIdx] or EngineHP
        TargetEntMaxHP = HUDState.EntityMaxHP[EntIdx] or 100

        if HUDState.LastTargetEnt == TargetEnt then
            if TargetEntHP < HUDState.LastTargetHP and TargetEntHP > 0 then
                if Now - HUDState.LastHitTime > 0.12 then
                    HUDState.LastHitTime = Now
                    SpawnGoluCallout(HitPhrases[math.random(1, #HitPhrases)], Color(255, 220, 80))
                end
            elseif TargetEntHP <= 0 and HUDState.LastTargetHP > 0 then
                HUDState.KillStreak = HUDState.KillStreak + 1
                HUDState.LastKillTime = Now
                local KillMsg = MultiKillPhrases[HUDState.KillStreak] or KillPhrases[math.random(1, #KillPhrases)]
                SpawnGoluCallout(KillMsg, Color(255, 50, 50))
            end
        end

        HUDState.LastTargetEnt = TargetEnt
        HUDState.LastTargetHP  = TargetEntHP
    else
        HUDState.LastTargetEnt = nil
        HUDState.LastTargetHP  = 0
    end

    local GChance = CalculateGlitchChance(Health)
    local SmoothGChance = CalculateGlitchChance(HUDState.SmoothHealth)

    local GlowBlur = math.random(0, 10)
    local RandGlowVal = math.floor(math.Rand(0.8, 1.0) * 255)
    local ColorGlow = Color(RandGlowVal, RandGlowVal, RandGlowVal, 255)

    local HudR = math.floor(255 - (Armor / 100) * 255)
    local HudG = math.floor((math.max(0, Health - 100) / 100) * 255)
    local HudB = math.floor((Armor / 100) * 255)
    local HudColor = Color(HudR, HudG, HudB, 255)

    HUDState.HaloTarget = TargetEnt
    HUDState.HaloColor  = HudColor

    local CrosshairSize = (1 + math.exp(-HUDState.LClickTimer / 5)) * 25

    local TargetGoluX = math.sin(Now * 8 * CalculateGlitchChance(HUDState.SmoothHealth / 4)) * 90 + 90
    local TargetGoluY = math.cos(Now * 8) * (SmoothGChance * 800) + 40
    HUDState.GoluCurX = Lerp(DeltaTime * 5, HUDState.GoluCurX, TargetGoluX)
    HUDState.GoluCurY = Lerp(DeltaTime * 5, HUDState.GoluCurY, TargetGoluY)

    local GoluPulse = math.sin(Now * 3.5) * 0.08
    local GoluSize  = (1 + (0.5 + math.sin(Now * SmoothGChance * 8) / 2) / 2) + GoluPulse

    local AssemblerAlpha = math.Clamp(10 + GChance * 400, 0, 255)
    local AssemblerColor = Color(255, 255, 255, AssemblerAlpha)
    local AssemblerUV = 1 + HUDState.RareRand

    local DC = DisableClipping(true)

    -- ФОНОВЫЕ СЛОИ
    local NoiseMat = GetMaterialSafe("golu/hud/Noise", "effects/fleck_cement1")
    surface.SetMaterial(NoiseMat)
    surface.SetDrawColor(255, 255, 255, math.floor(GChance * 255))
    surface.DrawTexturedRect(math.random(-500, 0), math.random(-500, 0), W + 500, H * 2 + 500)

    local GridMat = GetMaterialSafe("golu/hud/GridOverlay", "gui/gradient")
    surface.SetMaterial(GridMat)
    surface.SetDrawColor(HudR, HudG, HudB, math.floor(math.min(255, 50 + GChance * 500)))
    surface.DrawTexturedRect(math.random(-10, 0), math.random(-10, 0), W + 10, H + 10)

    local AssemblerMat = GetMaterialSafe("golu/hud/Assembler", "gui/gradient")
    surface.SetMaterial(AssemblerMat)
    surface.SetDrawColor(AssemblerColor)

    local ColW = W / 6
    local ColH = H * 2
    local YShift1 = ((Now * -1000) % (H + ColH)) - ColH
    local YShift2 = ((Now * -1000 + H) % (H + ColH)) - ColH
    local YShift3 = ((Now * -1000 + H / 2) % (H + ColH)) - ColH
    local YShift4 = ((Now * -1000 + H + H / 2) % (H + ColH)) - ColH

    surface.DrawTexturedRectUV(W - ColW + math.random(-1, 1), math.random(-1, 1) + YShift1, ColW, ColH, 0, 0, 1, AssemblerUV)
    surface.DrawTexturedRectUV(W - ColW + math.random(-1, 1), math.random(-1, 1) + YShift2, ColW, ColH, 0, 0, 1, AssemblerUV)
    surface.DrawTexturedRectUV(math.random(-1, 1), math.random(-1, 1) + YShift3, ColW, ColH, AssemblerUV, 0, 0, 1)
    surface.DrawTexturedRectUV(math.random(-1, 1), math.random(-1, 1) + YShift4, ColW, ColH, AssemblerUV, 0, 0, 1)

    local GradCircleMat = GetMaterialSafe("golu/hud/GradientCircle", "gui/gradient_down")
    surface.SetMaterial(GradCircleMat)
    surface.SetDrawColor(HudColor)
    surface.DrawTexturedRectUV(W / 2 - 100 + SX, -5 + SY, 200, 200, 1, 0, 0, 1)

    -- ЧЕРЕП
    if not IsValid(SkullModelInstance) then
        local SkullPath = "models/golu/skull_hud.mdl"
        if not util.IsValidModel(SkullPath) then
            SkullPath = "models/Gibs/HGIBS.mdl"
        end
        SkullModelInstance = ClientsideModel(SkullPath, RENDERGROUP_OPAQUE)
        if IsValid(SkullModelInstance) then
            SkullModelInstance:SetNoDraw(false)
            SkullModelInstance:SetPos(Vector(0, 0, -20000))
        end
    end

    if IsValid(SkullModelInstance) then
        cam.Start3D(CamPos, CamAng, 175, 0, 0, W + SX, H / 4 + SY, 1, 1000)
        local ForwardOffset = CamAng:Forward() * 7
        SkullModelInstance:SetPos(CamPos + ForwardOffset)

        local SkullRot = Angle(0, 0, 0)
        SkullRot:RotateAroundAxis(Vector(0, 0, 1), HUDState.CamRotSmooth.y + 180)
        SkullRot:RotateAroundAxis(CamAng:Right(), -(HUDState.CamRotFast.p - 20))
        SkullRot:RotateAroundAxis(CamAng:Forward(), HUDState.CamRotSmooth.r)
        SkullModelInstance:SetAngles(SkullRot)

        render.SuppressEngineLighting(true)
        render.ResetModelLighting(0.04, 0.04, 0.04)

        render.SetLocalModelLights({
            {
                type  = MATERIAL_LIGHT_DIRECTIONAL,
                color = Vector(HudR / 255 * 6.0, HudG / 255 * 6.0, HudB / 255 * 6.0),
                dir   = CamAng:Forward() + CamAng:Up() * 0.15
            },
            {
                type  = MATERIAL_LIGHT_DIRECTIONAL,
                color = Vector(HudR / 255 * 1.5, HudG / 255 * 1.5, HudB / 255 * 1.5),
                dir   = -CamAng:Right()
            }
        })

        if Health <= 0 then
            SkullModelInstance:SetMaterial("models/wireframe")
        else
            SkullModelInstance:SetMaterial("")
        end

        render.SetColorModulation(HudR / 255, HudG / 255, HudB / 255)
        SkullModelInstance:DrawModel()
        render.SuppressEngineLighting(false)
        cam.End3D()

        SkullModelInstance:SetPos(Vector(0, 0, -20000))

        render.SetViewPort(0, 0, W, H)
        render.SetScissorRect(0, 0, 0, 0, false)
        DisableClipping(true)
    end

    -- ЗДОРОВЬЕ И БРОНЯ
    local HPStr = ScrambleGlitchText("HP:" .. Health .. ".0%", GChance)
    DrawGoluGlowText(HPStr, 80, GlowBlur, 50 - SX, H - 45 - SY, HudColor, ColorGlow, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)

    local BarStr = ScrambleGlitchText(CreateBlockBar(Health, 100, 10), GChance)
    DrawGoluGlowText(BarStr, 30, GlowBlur, 50 - SX, H - 20 - SY, HudColor, ColorGlow, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)

    local ARStr = ScrambleGlitchText("AR:" .. Armor .. ".0%", GChance)
    DrawGoluGlowText(ARStr, 80, GlowBlur, 50 - SX, H - 105 - SY, HudColor, ColorGlow, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)

    if Health <= 0 then
        local TermText = ScrambleGlitchText("PROCESS TERMINATED", CalculateGlitchChance(100))
        DrawGoluGlowText(TermText, 200, GlowBlur, W / 2 - SX, H / 2 - 50 - SY, HudColor, ColorGlow, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    -- БОЕПРИПАСЫ
    local AmmoBaseY = H - 25 - SY
    local HasPrimaryDisplay = IsValid(Wep) and ((Ammo ~= -1) or SingleAmmo or (PriType > -1 and TotalAmmo > 0))

    if HasPrimaryDisplay then
        local MainAmmoStr = ""
        if SingleAmmo then
            local Count = TotalAmmo
            if Ammo > 0 then
                Count = TotalAmmo + Ammo
            end
            MainAmmoStr = tostring(Count)
        else
            MainAmmoStr = Ammo .. "|" .. MaxAmmo
        end

        MainAmmoStr = ScrambleGlitchText(MainAmmoStr, GChance)
        DrawGoluGlowText(MainAmmoStr, 80, GlowBlur, W - 40 - SX, AmmoBaseY, HudColor, ColorGlow, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)

        if not SingleAmmo then
            local TotalStr = ScrambleGlitchText("~" .. TotalAmmo, GChance)
            DrawGoluGlowText(TotalStr, 50, GlowBlur, W - 40 - SX, AmmoBaseY - 65, HudColor, ColorGlow, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
        end

        local WepStr = ScrambleGlitchText(WepClass, GChance)
        DrawGoluGlowText(WepStr, 40, GlowBlur, W - 40 - SX, AmmoBaseY - 105, HudColor, ColorGlow, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
    end

    if AltAmmo ~= -1 or SingleAltAmmo then
        local AltStr = SingleAltAmmo and tostring(TotalAltAmmo) or (AltAmmo .. "|" .. MaxAltAmmo)
        AltStr = ScrambleGlitchText(AltStr, GChance)
        local AltColor = Color(0, 255, 0, 255)
        DrawGoluGlowText(AltStr, 60, GlowBlur, W - 40 - SX, AmmoBaseY - 150, AltColor, ColorGlow, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)

        if not SingleAltAmmo and TotalAltAmmo > 0 then
            local TotalAltStr = ScrambleGlitchText("~" .. TotalAltAmmo, GChance)
            DrawGoluGlowText(TotalAltStr, 40, GlowBlur, W - 40 - SX, AmmoBaseY - 200, AltColor, ColorGlow, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
        end
    end

    -- ГЛИТЧ-ТЕКСТ И ВРЕМЯ
    local RandStr1 = ScrambleGlitchText(string.format("%.6f", math.random()), GChance)
    DrawGoluGlowText(RandStr1, 30, GlowBlur, SX + 10, SY + 10, HudColor, ColorGlow, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

    local RandStr2 = ScrambleGlitchText(string.format("%.8f", HUDState.RareRand), GChance)
    DrawGoluGlowText(RandStr2, 30, GlowBlur, SX + 10, SY + 30, HudColor, ColorGlow, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

    local B64Str = ScrambleGlitchText(util.Base64Encode(tostring(HUDState.RareRand)), GChance)
    DrawGoluGlowText(B64Str, 30, GlowBlur, SX + 10, SY + 50, HudColor, ColorGlow, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

    local TimeStr = ScrambleGlitchText(GetRemainingDayTime(), GChance)
    DrawGoluGlowText(TimeStr, 60, GlowBlur, W / 2 - SX, SY + 10, HudColor, ColorGlow, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

    local FPSStr = ScrambleGlitchText(tostring(math.Round(1 / RealFrameTime())), GChance)
    DrawGoluGlowText(FPSStr, 60, GlowBlur, W / 2 - SX, SY + 170, HudColor, ColorGlow, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

    -- АВАТАР GOLU
    local GoluBodyMat = GetMaterialSafe("golu/GoluBody", "gui/gradient")
    local GoluFaceMat = GetMaterialSafe("golu/Golu", "vgui/avatar_default")

    surface.SetMaterial(GradCircleMat)
    surface.SetDrawColor(HudColor)
    surface.DrawTexturedRectUV(W - 500 * GoluSize - HUDState.GoluCurX + 200 * GoluSize, (HUDState.GoluCurY / 2) - 150 * GoluSize, 500 * GoluSize, 500 * GoluSize, 1, 0, 0, 1)

    local DrawRotatingBody = function(SizeW, SizeH, Speed, Alpha, CenterOffset)
        local Rot = Now * Speed
        local CX = W - SizeW - HUDState.GoluCurX + CenterOffset
        local CY = HUDState.GoluCurY / 2
        local Matx = Matrix()
        Matx:Translate(Vector(CX + SizeW * 0.5, CY + SizeH * 0.5, 0))
        Matx:Rotate(Angle(0, Rot, 0))
        Matx:Translate(Vector(-(CX + SizeW * 0.5), -(CY + SizeH * 0.5), 0))

        cam.PushModelMatrix(Matx)
        surface.SetMaterial(GoluBodyMat)
        surface.SetDrawColor(255, 255, 255, Alpha)
        surface.DrawTexturedRect(CX, CY, SizeW, SizeH)
        cam.PopModelMatrix()
    end

    DrawRotatingBody(200 * GoluSize, 200 * GoluSize, 100, 255, 25 * GoluSize)
    DrawRotatingBody(200 * GoluSize, 200 * GoluSize, -75, 128, 25 * GoluSize)
    DrawRotatingBody(150 * GoluSize, 200 * GoluSize, 300, 255, 0)
    DrawRotatingBody(150 * GoluSize, 200 * GoluSize, -1000, 128, 0)

    surface.SetMaterial(GoluFaceMat)
    surface.SetDrawColor(255, 255, 255, 255)
    surface.DrawTexturedRectUV(W - 150 * GoluSize - HUDState.GoluCurX, HUDState.GoluCurY, 150 * GoluSize, 150 * GoluSize, 1, 0, 0, 1)

    -- БЕГУЩАЯ НАДПИСЬ GOLU
    local HPFrac = math.Clamp(Health / 100, 0, 1)
    local BannerSpeed = Lerp(1.0 - HPFrac, 2.5, 9.5)
    HUDState.BannerPhase = (HUDState.BannerPhase or 0) + DeltaTime * BannerSpeed

    local TotalSlashes = 22
    local SinScan = (math.sin(HUDState.BannerPhase) + 1.0) * 0.5
    local LeftCount = math.Clamp(1 + math.floor(SinScan * (TotalSlashes - 2) + 0.5), 1, TotalSlashes - 1)
    local RightCount = TotalSlashes - LeftCount

    local BannerRaw = string.rep("\\", LeftCount) .. " GOLU " .. string.rep("/", RightCount)
    local GoluName = ScrambleGlitchText(BannerRaw, GChance)
    DrawGoluGlowText(GoluName, 40, GlowBlur, W - HUDState.GoluCurX - 75 * GoluSize, HUDState.GoluCurY + 180 * GoluSize, HudColor, ColorGlow, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

    -- ВЫКРИКИ GOLU
    render.SetViewPort(0, 0, W, H)
    render.SetScissorRect(0, 0, 0, 0, false)
    DisableClipping(true)

    local MidX = W * 0.5
    for i = #HUDState.SpeechParticles, 1, -1 do
        local P = HUDState.SpeechParticles[i]
        P.Life = P.Life + DeltaTime

        if P.Life >= P.MaxLife or P.Y > (H + 120) or P.X < -250 then
            table.remove(HUDState.SpeechParticles, i)
        else
            P.VelY  = P.VelY + P.Gravity * DeltaTime
            P.X     = P.X + P.VelX * DeltaTime
            P.Y     = P.Y + P.VelY * DeltaTime
            P.Angle = P.Angle + P.AngleVel * DeltaTime

            local DistFromMidX = math.abs(P.X - MidX)
            local ProximityFactor = 1.0 - math.Clamp(DistFromMidX / (W * 0.45), 0, 1)
            local DynScale = 1.0 + ProximityFactor * 0.35

            local AlphaFraction = math.Clamp(1.0 - (P.Life / P.MaxLife), 0, 1)
            local ParticleAlpha = math.floor(255 * (AlphaFraction ^ 0.7))

            local PCol  = Color(P.Color.r, P.Color.g, P.Color.b, ParticleAlpha)
            local PGlow = Color(ColorGlow.r, ColorGlow.g, ColorGlow.b, ParticleAlpha)

            local MatP = Matrix()
            MatP:Translate(Vector(math.floor(P.X + 0.5), math.floor(P.Y + 0.5), 0))
            MatP:Rotate(Angle(0, P.Angle, 0))
            MatP:Scale(Vector(DynScale, DynScale, 1))

            cam.PushModelMatrix(MatP)
            DrawGoluGlowText(P.Text, 40, GlowBlur, 0, 0, PCol, PGlow, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            cam.PopModelMatrix()
        end
    end

    -- КИБЕР-ПРИЦЕЛ
    local CrosshairX = math.floor(W * 0.5 + HUDState.CrosshairDriftX + 0.5)
    local CrosshairY = math.floor(H * 0.5 + HUDState.CrosshairDriftY + 0.5)

    if HUDState.RClickTimer < 20 then
        local DistMeters = EyePos():Distance(EyeTrace.HitPos) / 32
        local DistStr = string.format("%.1f", DistMeters)
        DrawGoluGlowText(DistStr, 30, GlowBlur, CrosshairX, CrosshairY - 50, HudColor, ColorGlow, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    else
        DrawProceduralCrosshair(CrosshairX, CrosshairY, CrosshairSize, HudColor, Now)
    end

    -- WIREFRAME И ПАНЕЛЬ ДИАГНОСТИКИ
    local TargetAlphaGoal = (TargetEnt ~= nil) and 1.0 or 0.0
    HUDState.WireframeAlpha = Lerp(DeltaTime * 6, HUDState.WireframeAlpha, TargetAlphaGoal)

    if TargetEnt and not IsBrush then
        local TargetModelName = TargetEnt:GetModel()
        if TargetModelName and TargetModelName ~= "" and TargetModelName ~= HUDState.LastTargetModel then
            HUDState.LastTargetModel = TargetModelName
            if IsValid(WireframeModelInstance) then
                WireframeModelInstance:Remove()
                WireframeModelInstance = nil
            end
            WireframeModelInstance = ClientsideModel(TargetModelName, RENDERGROUP_OPAQUE)
            if IsValid(WireframeModelInstance) then
                WireframeModelInstance:SetNoDraw(false)
                WireframeModelInstance:SetPos(Vector(0, 0, -20000))
                WireframeModelInstance:Spawn()
            end
        end
    end

    if HUDState.WireframeAlpha > 0.01 and (IsValid(TargetEnt) or (not IsBrush and IsValid(WireframeModelInstance))) then
        local TargetAlpha = HUDState.WireframeAlpha

        local DisplayClass = HUDState.LastTargetModel
        if TargetEnt then
            DisplayClass = TargetEnt:GetClass()
        end

        local GlitchClassText = ScrambleGlitchText(DisplayClass, GChance)
        local TextCol = Color(HudColor.r, HudColor.g, HudColor.b, math.floor(HudColor.a * TargetAlpha))
        local GlowCol = Color(ColorGlow.r, ColorGlow.g, ColorGlow.b, math.floor(ColorGlow.a * TargetAlpha))
        local InfoBaseY = H / 2 - 110 - SY

        DrawGoluGlowText(GlitchClassText, 40, GlowBlur, 50 - SX, InfoBaseY, TextCol, GlowCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)

        if TargetEnt then
            local IsLiving = TargetEnt:IsNPC() or TargetEnt:IsPlayer() or TargetEnt:IsNextBot() or (TargetEntHP > 0) or IsDestructible

            if IsLiving then
                local HPBarText = ScrambleGlitchText(CreateBlockBar(TargetEntHP, TargetEntMaxHP, 12), GChance)
                DrawGoluGlowText("VIT: " .. HPBarText, 25, GlowBlur, 50 - SX, InfoBaseY + 22, TextCol, GlowCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)

                local HPNumText = ScrambleGlitchText("HP: " .. TargetEntHP .. " / " .. TargetEntMaxHP, GChance)
                DrawGoluGlowText(HPNumText, 25, GlowBlur, 50 - SX, InfoBaseY + 42, TextCol, GlowCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)

                local LineOffset = 62
                if TargetEnt:IsPlayer() then
                    local EntArmor = TargetEnt:Armor() or 0
                    if EntArmor > 0 then
                        local ArmorText = ScrambleGlitchText("SUIT: " .. EntArmor .. "%", GChance)
                        DrawGoluGlowText(ArmorText, 25, GlowBlur, 50 - SX, InfoBaseY + LineOffset, TextCol, GlowCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)
                        LineOffset = LineOffset + 20
                    end
                end

                local DistMeters = math.floor(CamPos:Distance(TargetEnt:GetPos()) / 32)
                local DistText = ScrambleGlitchText("DIST: " .. DistMeters .. "m", GChance)
                DrawGoluGlowText(DistText, 25, GlowBlur, 50 - SX, InfoBaseY + LineOffset, TextCol, GlowCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)
                LineOffset = LineOffset + 20

                local Speed = math.floor(TargetEnt:GetVelocity():Length())
                local VelText = ScrambleGlitchText("VEL: " .. Speed .. " u/s", GChance)
                DrawGoluGlowText(VelText, 25, GlowBlur, 50 - SX, InfoBaseY + LineOffset, TextCol, GlowCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)
                LineOffset = LineOffset + 20

                local ThreatStatus = "TARGET: IDENTIFIED"
                if TargetEnt:IsPlayer() then
                    ThreatStatus = "STATUS: PLAYER [PVP]"
                elseif TargetEnt:IsNPC() then
                    ThreatStatus = "STATUS: HOSTILE ENTITY"
                elseif IsDestructible then
                    ThreatStatus = "STATUS: DESTRUCTIBLE STRUCTURE"
                end
                DrawGoluGlowText(ScrambleGlitchText(ThreatStatus, GChance), 25, GlowBlur, 50 - SX, InfoBaseY + LineOffset, TextCol, GlowCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)
            end
        end

        if IsBrush and IsValid(TargetEnt) then
            local RBMin, RBMax = TargetEnt:OBBMins(), TargetEnt:OBBMaxs()
            local BoundSize = RBMax - RBMin
            local MaxDim = math.max(BoundSize.x, BoundSize.y, BoundSize.z)
            local HalfFOVRad = math.rad(Ply:GetFOV() * 0.5)
            local AutoDist = math.max(45, MaxDim / (2 * math.tan(HalfFOVRad)))
            local MeshCenter = (RBMin + RBMax) * 0.5

            cam.Start3D(CamPos, CamAng, Ply:GetFOV(), 0, 0, W, H, 1, 4096)
            render.ClearDepth()
            cam.IgnoreZ(true)
            render.SuppressEngineLighting(true)
            render.SetBlend(TargetAlpha * 0.42)
            render.SetColorModulation(HudR / 255, HudG / 255, HudB / 255)

            render.MaterialOverride(WireframeMat)
            TargetEnt:DrawModel()
            render.MaterialOverride(nil)

            local CenterPos = CamPos + CamAng:Forward() * (AutoDist * 1.35)
            local RotAng = Angle(0, CamAng.y + Now * -80, 0)
            local BoxCol = Color(HudR, HudG, HudB, math.floor(TargetAlpha * 140))
            render.DrawWireframeBox(CenterPos, RotAng, RBMin - MeshCenter, RBMax - MeshCenter, BoxCol, false)

            render.SetBlend(1)
            render.SuppressEngineLighting(false)
            cam.IgnoreZ(false)
            cam.End3D()
            render.SetViewPort(0, 0, W, H)
            render.SetScissorRect(0, 0, 0, 0, false)
        elseif IsValid(WireframeModelInstance) then
            local RBMin, RBMax
            if IsValid(TargetEnt) then
                RBMin, RBMax = TargetEnt:OBBMins(), TargetEnt:OBBMaxs()
            else
                RBMin, RBMax = WireframeModelInstance:GetRenderBounds()
            end

            if not RBMin or not RBMax or (RBMax - RBMin):LengthSqr() <= 1 then
                RBMin = Vector(-20, -20, -10)
                RBMax = Vector(20, 20, 60)
            end

            local BoundSize = RBMax - RBMin
            local MaxDim = math.max(BoundSize.x, BoundSize.y, BoundSize.z)
            local HalfFOVRad = math.rad(Ply:GetFOV() * 0.5)
            local AutoDist = math.max(45, MaxDim / (2 * math.tan(HalfFOVRad)))
            local MeshCenter = (RBMin + RBMax) * 0.5

            cam.Start3D(CamPos, CamAng, Ply:GetFOV(), 0, 0, W, H, 1, 4096)
            render.ClearDepth()
            cam.IgnoreZ(true)

            local CenterPos = CamPos + CamAng:Forward() * (AutoDist * 1.35)
            local RotAng = Angle(0, CamAng.y + Now * -80, 0)

            local Offset = Vector(MeshCenter.x, MeshCenter.y, MeshCenter.z)
            Offset:Rotate(RotAng)
            local FinalPos = CenterPos - Offset

            WireframeModelInstance:SetPos(FinalPos)
            WireframeModelInstance:SetAngles(RotAng)

            local SeqCount = WireframeModelInstance:GetSequenceCount()
            if isnumber(SeqCount) and SeqCount > 0 then
                WireframeModelInstance:ResetSequence(0)
                WireframeModelInstance:SetCycle(0)
            end

            WireframeModelInstance:InvalidateBoneCache()
            WireframeModelInstance:SetupBones()
            WireframeModelInstance:RemoveAllDecals()

            render.SuppressEngineLighting(true)
            render.SetBlend(TargetAlpha * 0.55)
            render.SetColorModulation(HudR / 255, HudG / 255, HudB / 255)

            render.MaterialOverride(WireframeMat)
            WireframeModelInstance:DrawModel()
            render.MaterialOverride(nil)

            render.SetBlend(1)
            render.SuppressEngineLighting(false)
            cam.IgnoreZ(false)
            cam.End3D()

            WireframeModelInstance:SetPos(Vector(0, 0, -20000))
            render.SetViewPort(0, 0, W, H)
            render.SetScissorRect(0, 0, 0, 0, false)
        elseif IsValid(TargetEnt) then
            cam.Start3D(CamPos, CamAng, Ply:GetFOV(), 0, 0, W, H, 1, 4096)
            render.ClearDepth()
            cam.IgnoreZ(true)
            render.SuppressEngineLighting(true)
            render.SetBlend(TargetAlpha * 0.55)
            render.SetColorModulation(HudR / 255, HudG / 255, HudB / 255)

            render.MaterialOverride(WireframeMat)
            TargetEnt:DrawModel()
            render.MaterialOverride(nil)

            render.SetBlend(1)
            render.SuppressEngineLighting(false)
            cam.IgnoreZ(false)
            cam.End3D()
            render.SetViewPort(0, 0, W, H)
            render.SetScissorRect(0, 0, 0, 0, false)
        end
    end

    DisableClipping(DC)
end

-- =============================================================================
-- СЕТЕВЫЕ ОБРАБОТЧИКИ И СОБЫТИЯ
-- =============================================================================
net.Receive("gmm_hud_sync_hp", function()
    local EntIdx = net.ReadUInt(16)
    local HP     = net.ReadInt(32)
    local MaxHP  = net.ReadInt(32)

    local OldHP = HUDState.EntityHP[EntIdx] or HP
    HUDState.EntityHP[EntIdx] = HP
    HUDState.EntityMaxHP[EntIdx] = MaxHP

    if HUDState.LastTargetEnt and HUDState.LastTargetEnt:EntIndex() == EntIdx then
        if HP < OldHP and HP > 0 then
            if RealTime() - HUDState.LastHitTime > 0.12 then
                HUDState.LastHitTime = RealTime()
                SpawnGoluCallout(HitPhrases[math.random(1, #HitPhrases)], Color(255, 220, 80))
            end
        elseif HP <= 0 and OldHP > 0 then
            HUDState.KillStreak = HUDState.KillStreak + 1
            HUDState.LastKillTime = RealTime()
            local Phrase = MultiKillPhrases[HUDState.KillStreak] or KillPhrases[math.random(1, #KillPhrases)]
            SpawnGoluCallout(Phrase, Color(255, 40, 40))
        end
        HUDState.LastTargetHP = HP
    end
end)

gameevent.Listen("player_hurt")
gameevent.Listen("player_death")
gameevent.Listen("entity_killed")

hook.Add("player_hurt", "gmm_hud_golu_player_hurt", function(Data)
    local AttackerID = Data.attacker
    local LocalID    = LocalPlayer():UserID()
    if AttackerID and AttackerID == LocalID and Data.userid ~= LocalID then
        if RealTime() - HUDState.LastHitTime > 0.12 then
            HUDState.LastHitTime = RealTime()
            SpawnGoluCallout(HitPhrases[math.random(1, #HitPhrases)], Color(255, 230, 90))
        end
    end
end)

hook.Add("player_death", "gmm_hud_golu_player_death", function(Data)
    local AttackerID = Data.attacker
    local LocalID    = LocalPlayer():UserID()
    if AttackerID and AttackerID == LocalID and Data.userid ~= LocalID then
        HUDState.KillStreak = HUDState.KillStreak + 1
        HUDState.LastKillTime = RealTime()
        local Phrase = MultiKillPhrases[HUDState.KillStreak] or KillPhrases[math.random(1, #KillPhrases)]
        SpawnGoluCallout(Phrase, Color(255, 40, 40))
    end
end)

hook.Add("entity_killed", "gmm_hud_golu_entity_killed", function(Data)
    local VictimIndex = Data.entindex_killed
    if VictimIndex and HUDState.EntityHP[VictimIndex] then
        HUDState.EntityHP[VictimIndex] = 0
    end

    local AttackerIndex = Data.entindex_attacker
    if AttackerIndex and AttackerIndex == LocalPlayer():EntIndex() then
        HUDState.KillStreak = HUDState.KillStreak + 1
        HUDState.LastKillTime = RealTime()
        local Phrase = MultiKillPhrases[HUDState.KillStreak] or KillPhrases[math.random(1, #KillPhrases)]
        SpawnGoluCallout(Phrase, Color(255, 40, 40))
    end
end)

-- Сторожевая проверка активности: если интерфейс Golu не рендерился в текущем кадре, halo мгновенно удаляется
hook.Add("PreDrawHalos", "gmm_hud_golu_halos", function()
    local CurrentFrame = FrameNumber()
    local LastFrame = HUDState.LastRenderFrame or 0
    local LastTime  = HUDState.LastRenderTime or 0

    if (CurrentFrame - LastFrame) > 1 or (RealTime() - LastTime) > 0.1 then
        HUDState.HaloTarget = nil
        return
    end

    if IsValid(HUDState.HaloTarget) then
        halo.Add({HUDState.HaloTarget}, HUDState.HaloColor, 1, 1, 10)
    end
end)

hook.Add("ShutDown", "gmm_hud_golu_cleanup", function()
    if IsValid(SkullModelInstance) then
        SkullModelInstance:Remove()
    end
    if IsValid(WireframeModelInstance) then
        WireframeModelInstance:Remove()
    end
end)