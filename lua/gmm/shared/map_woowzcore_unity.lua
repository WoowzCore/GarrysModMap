if SERVER then
    local StripPlayerWeapons = function(Ply)
        if not IsValid(Ply) then return end

        Ply:StripWeapons()
        Ply:StripAmmo()
    end

    hook.Add("PlayerLoadout", "gmm_WoowzCoreUnityLevel0_Loadout", function(Ply)
        StripPlayerWeapons(Ply)
        return true
    end)

    hook.Add("PlayerSpawn", "gmm_WoowzCoreUnityLevel0_Spawn", function(Ply)
        StripPlayerWeapons(Ply)

        timer.Simple(0, function()
            StripPlayerWeapons(Ply)
        end)
    end)

    -- ----------------------------------------------------------------------

    local MinX = math.min(-5134, 14838)
    local MaxX = math.max(-5134, 14838)
    local MinY = math.min(13839, -7126)
    local MaxY = math.max(13839, -7126)
    local MinZ = math.min(-725 , 14429)
    local MaxZ = math.max(-725 , 14429)

    local ZeroVel = Vector(0, 0, 0)

    local IsOutsideBounds = function(Pos)
        return Pos.x < MinX or Pos.x > MaxX
                or Pos.y < MinY or Pos.y > MaxY
                or Pos.z < MinZ or Pos.z > MaxZ
    end

    local ShouldRemoveOutside = function(Ent)
        if Ent:IsNPC() or Ent:IsNextBot() or Ent:IsRagdoll() or Ent:IsVehicle() then
            return true
        end

        local Class = Ent:GetClass()
        if string.sub(Class, 1, 5) == "prop_" or string.sub(Class, 1, 4) == "npc_" then
            return true
        end

        return false
    end

    local TeleportPlayerToSpawn = function(Ply)
        local SpawnEnt = hook.Run("PlayerSelectSpawn", Ply)
        if not IsValid(SpawnEnt) then
            SpawnEnt = ents.FindByClass("info_player_start")[1]
        end

        Ply:SetLocalVelocity(ZeroVel)

        if IsValid(SpawnEnt) then
            Ply:SetPos(SpawnEnt:GetPos())
            Ply:SetEyeAngles(SpawnEnt:GetAngles())
        else
            Ply:Spawn()
        end
    end

    timer.Create("gmm_WoowzCoreUnityLevel0_BoundsCheck", 0.15, 0, function()
        local Players = player.GetAll()
        for i = 1, #Players do
            local Ply = Players[i]
            if IsValid(Ply) and Ply:Alive() and Ply:GetMoveType() ~= MOVETYPE_NOCLIP then
                if IsOutsideBounds(Ply:GetPos()) then
                    TeleportPlayerToSpawn(Ply)
                end
            end
        end

        local AllEnts = ents.GetAll()
        for i = 1, #AllEnts do
            local Ent = AllEnts[i]
            if IsValid(Ent) and not Ent:IsPlayer() and not IsValid(Ent:GetOwner()) and not IsValid(Ent:GetParent()) then
                if ShouldRemoveOutside(Ent) and IsOutsideBounds(Ent:GetPos()) then
                    Ent:Remove()
                end
            end
        end
    end)
end

-- ----------------------------------------------------------------------

if CLIENT then
    surface.CreateFont("gmm_WC2_Main", {
        font      = "Arial",
        size      = 25,
        weight    = 500,
        antialias = true,
        extended  = true
    })

    surface.CreateFont("gmm_WC2_Small", {
        font      = "Arial",
        size      = 21,
        weight    = 500,
        antialias = true,
        extended  = true
    })

    local LevelTitle = "Уровень: 0 (Отладочная карта)"
    local LevelLines = {
        "На эту карту нельзя попасть легально! Она",
        "используется для тестирования различных функций,",
        "а так же является самой первой картой в игре..."
    }

    local RoseMat  = Material("woowz_map/gm_garrymod_map_by_woowz_map_garry_game/icons/woowzcore_icon_cube.vtf", "smooth")
    local SkullMat = Material("woowz_map/gm_garrymod_map_by_woowz_map_garry_game/icons/woowzcore_icon_skull.vtf", "smooth")
    local IconSize = 25

    local BuildTitle   = "Woowzcore 2"
    local BuildVersion = "Build: [GMM] - 27.11.2026 - DEV"
    local BuildStatus  = "ALPHA TEST"

    local Controls = {
        {"а"      , "— Фонарик"     },
        {"и"      , "— Зум"         },
        {"ё"      , "— Консоль"     },
        {"шифт"   , "— Бежать"      },
        {"контрл.", "— Присесть"    },
        {"эскейп" , "— Выйти"       },
        {"м"      , "— Полёт"       },
    }

    local HiddenHud = {
        CHudHealth          = true,
        CHudBattery         = true,
        CHudAmmo            = true,
        CHudSecondaryAmmo   = true,
        CHudCrosshair       = true,
        CHudDeathNotice     = true
    }

    local ColorInfo     = Color(120, 120, 120, 235)
    local ColorWhite    = Color(245, 245, 245, 255)
    local ColorYellow   = Color(250, 230, 35 , 255)
    local ColorRed      = Color(240, 65 , 65 , 255)
    local ColorControls = Color(85 , 85 , 95 , 195)
    local ColorShadow   = Color(0  , 0  , 0  , 150)
    local ColorDot      = Color(255, 255, 255, 245)
    local ColorDotEdge  = Color(0  , 0  , 0  , 90 )

    local FpsValue   = 60
    local NextFpsAt  = 0

    local DrawShadowText = function(Text, Font, X, Y, Col, AlignX, AlignY)
        draw.SimpleText(Text, Font, X + 0.1, Y + 0.1, ColorShadow, AlignX, AlignY)
        draw.SimpleText(Text, Font, X - 0.1, Y - 0.1, ColorShadow, AlignX, AlignY)
        
        return draw.SimpleText(Text, Font, X, Y, Col, AlignX, AlignY)
    end

    hook.Add("HUDShouldDraw", "gmm_WoowzCoreUnityLevel0_HideHUD", function(Name)
        if HiddenHud[Name] then return false end
    end)

    hook.Add("DrawDeathNotice", "gmm_WoowzCoreUnityLevel0_HideDeaths", function()
        return false
    end)

    hook.Add("HUDPaint", "gmm_WoowzCoreUnityLevel0_HUD", function()
        local Ply = LocalPlayer()
        if not IsValid(Ply) then return end

        local Now = RealTime()
        if Now >= NextFpsAt then
            NextFpsAt = Now + 0.2
            FpsValue  = math.Clamp(math.Round(1 / math.max(FrameTime(), 0.0001)), 1, 9999)
        end

        local W   = ScrW()
        local H   = ScrH()

        local CoordText = "0.-784770.516.466"
        local CoordW    = DrawShadowText(CoordText, "gmm_WC2_Main", 6, 4, ColorInfo, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

        if not RoseMat:IsError() then
            surface.SetMaterial(RoseMat)
            surface.SetDrawColor(255, 255, 255, 255)
            surface.DrawTexturedRect(6 + CoordW + 5, 6, IconSize, IconSize)
        end
        DrawShadowText(LevelTitle, "gmm_WC2_Main", 6, 28, ColorInfo, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

        for i = 1, #LevelLines do
            DrawShadowText(LevelLines[i], "gmm_WC2_Main", 6, 52 + (i - 1) * 22, ColorInfo, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        end

        DrawShadowText(tostring(FpsValue), "gmm_WC2_Main", W * 0.5, 4, ColorInfo, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

        DrawShadowText(BuildTitle  , "gmm_WC2_Main", W - 6, 4 , ColorWhite , TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
        DrawShadowText(BuildVersion, "gmm_WC2_Main", W - 6, 26, ColorYellow, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

        surface.SetFont("gmm_WC2_Main")
        local StatusW   = surface.GetTextSize(BuildStatus)
        local RightX    = W - 6
        local StatusY   = 48
        local HasSkull  = not SkullMat:IsError()
        local SkullPad  = HasSkull and (IconSize + 4) or 0

        if HasSkull then
            surface.SetMaterial(SkullMat)
            surface.SetDrawColor(255, 255, 255, 255)
            surface.DrawTexturedRect(RightX - IconSize, StatusY + 2, IconSize, IconSize)
            surface.DrawTexturedRect(RightX - SkullPad - StatusW - SkullPad, StatusY + 2, IconSize, IconSize)
        end

        DrawShadowText(BuildStatus, "gmm_WC2_Main", RightX - SkullPad, StatusY, ColorRed, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

        local KeyX    = W - 186
        local ActionX = W - 118
        local BaseY   = 74

        for i = 1, #Controls do
            local Row  = Controls[i]
            local RowY = BaseY + (i - 1) * 19

            DrawShadowText(Row[1], "gmm_WC2_Small", KeyX   , RowY, ColorControls, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            DrawShadowText(Row[2], "gmm_WC2_Small", ActionX, RowY, ColorControls, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        end

        if Ply:Alive() then
            local Health = math.max(Ply:Health(), 0)
            local Armor  = math.max(Ply:Armor() , 0)
            local HpText = tostring(Health)

            if Armor > 0 then
                HpText = HpText .. " / " .. Armor
            end

            DrawShadowText(HpText, "gmm_WC2_Main", 6, H - 4, ColorInfo, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)

            local Wep = Ply:GetActiveWeapon()
            if IsValid(Wep) then
                local Clip1         = Wep:Clip1()
                local PrimaryType   = Wep:GetPrimaryAmmoType()
                local SecondaryType = Wep:GetSecondaryAmmoType()
                local AmmoText      = ""

                if Clip1 >= 0 then
                    AmmoText = tostring(Clip1)
                    if PrimaryType >= 0 then
                        AmmoText = AmmoText .. " / " .. Ply:GetAmmoCount(PrimaryType)
                    end
                elseif PrimaryType >= 0 then
                    AmmoText = tostring(Ply:GetAmmoCount(PrimaryType))
                end

                if SecondaryType >= 0 then
                    local SecondaryCount = Ply:GetAmmoCount(SecondaryType)
                    if SecondaryCount > 0 then
                        if AmmoText ~= "" then
                            AmmoText = AmmoText .. " (" .. SecondaryCount .. ")"
                        else
                            AmmoText = tostring(SecondaryCount)
                        end
                    end
                end

                if AmmoText ~= "" then
                    DrawShadowText(AmmoText, "gmm_WC2_Main", W - 6, H - 4, ColorInfo, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
                end
            end
        end

        local Cx = math.floor(W * 0.5)
        local Cy = math.floor(H * 0.5)

        draw.RoundedBox(4, Cx - 3, Cy - 3, 6, 6, ColorDotEdge)
        draw.RoundedBox(3, Cx - 2, Cy - 2, 4, 4, ColorDot)
    end)
end

-- ----------------------------------------------------------------------

local MusicUrls = {
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/special/woowzcore_music.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/Avith Ortega - Leisure Time.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/crossing bridges - Deep Under the Surface of Level 7.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/crossing bridges - WaterWorld43.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/Cult Member - The Ravedeath Still Hurts.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/Cult Member - U Weren't Here I Really Miss You.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/dxnrm - restless dreams.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/fadinglight - company.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/FM Skyline - body_texture render.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/FM Skyline - Harlequin.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/Glwzbll - GLW2000.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/latex fruit - Loveme2.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/Lustre - Let Go Like Leaves of Fall.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/Mega Degrod - Xleepy.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/Oliver Buckland - espial.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/Raymond Scott - Portofino 2.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/Robin Guthrie - Imperial.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/Saul Stokes - Intra-Fantasy.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/Saul Stokes - Spirit Control.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/Saul Stokes - The Telecine Ensemble.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/t e l e p a t h - track 2.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/t e l e p a t h - track.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/T.G.T.B. - Derelict.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/Visonia - The Amethyst City.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/Visonia - The Moon Doesn't Want to Look at You.mp3",
    "https://woowz11.github.io/woowzsite/source/woowzcore/musics/ZanZiglatore.mp3",
}

if SERVER then
    util.AddNetworkString("gmm_WC2_SyncMusic")

    local BroadcastMusicIndex = function(Index)
        SetGlobalInt("gmm_WC2_MusicIndex", Index)

        net.Start("gmm_WC2_SyncMusic")
        net.WriteUInt(Index, 8)
        net.Broadcast()
    end

    local SelectMapMusic = function()
        if GetGlobalInt("gmm_WC2_MusicIndex", 0) == 0 and #MusicUrls > 0 then
            BroadcastMusicIndex(math.random(1, #MusicUrls))
        end
    end

    SelectMapMusic()
    hook.Add("InitPostEntity", "gmm_WoowzCoreUnityLevel0_SelectMusic", SelectMapMusic)

    concommand.Add("gmm_woowzcore_music_next", function(Ply, Cmd, Args)
        if IsValid(Ply) and not Ply:IsAdmin() then return end
        if #MusicUrls == 0 then return end

        local CurIndex  = GetGlobalInt("gmm_WC2_MusicIndex", 0)
        local NextIndex = (CurIndex % #MusicUrls) + 1
        local Arg       = string.lower(tostring(Args[1] or ""))

        if Arg == "random" or Arg == "rand" then
            if #MusicUrls > 1 then
                repeat
                    NextIndex = math.random(1, #MusicUrls)
                until NextIndex ~= CurIndex
            end
        else
            local Num = tonumber(Arg)
            if Num then
                NextIndex = math.Clamp(math.floor(Num), 1, #MusicUrls)
            end
        end

        BroadcastMusicIndex(NextIndex)
        print("[GMM] [WC2] Music switched to [" .. tostring(NextIndex) .. "/" .. tostring(#MusicUrls) .. "]: " .. tostring(MusicUrls[NextIndex]))
    end)
end

if CLIENT then
    local MusicVolume  = 0.5
    local MusicChannel = nil
    local CurrentIndex = 0
    local RequestId    = 0

    local StartAmbientMusic = function(ForceIndex)
        if #MusicUrls == 0 then return end

        local ServerIndex = ForceIndex or GetGlobalInt("gmm_WC2_MusicIndex", 0)
        if ServerIndex < 1 or ServerIndex > #MusicUrls then return end

        if CurrentIndex == ServerIndex then
            if IsValid(MusicChannel) and MusicChannel:GetState() ~= GMOD_CHANNEL_PLAYING then
                MusicChannel:SetVolume(MusicVolume)
                MusicChannel:Play()
            end
            return
        end

        CurrentIndex = ServerIndex
        RequestId    = RequestId + 1
        local MyReq  = RequestId

        if IsValid(MusicChannel) then
            MusicChannel:Stop()
            MusicChannel = nil
        end

        local TargetUrl = MusicUrls[ServerIndex]

        sound.PlayURL(TargetUrl, "noblock", function(Channel)
            if MyReq ~= RequestId then
                if IsValid(Channel) then
                    Channel:Stop()
                end
                return
            end

            if IsValid(Channel) then
                if IsValid(MusicChannel) then
                    MusicChannel:Stop()
                end

                MusicChannel = Channel
                MusicChannel:EnableLooping(true)
                MusicChannel:SetVolume(MusicVolume)
                MusicChannel:Play()
            else
                CurrentIndex = 0
            end
        end)
    end

    net.Receive("gmm_WC2_SyncMusic", function()
        local NewIndex = net.ReadUInt(8)
        StartAmbientMusic(NewIndex)
    end)

    hook.Add("InitPostEntity", "gmm_WoowzCoreUnityLevel0_AmbientInit", function()
        StartAmbientMusic()
    end)

    timer.Create("gmm_WoowzCoreUnityLevel0_AmbientLoop", 2, 0, function()
        if not IsValid(LocalPlayer()) then return end
        StartAmbientMusic()
    end)
end

-- ----------------------------------------------------------------------

hook.Add("OnPlayerHitGround", "gmm_WoowzCoreUnityLevel0_NoFallEffects", function(Ply)
    if IsValid(Ply) then
        Ply:ViewPunchReset()
    end

    return true
end)

if SERVER then
    hook.Add("GetFallDamage", "gmm_WoowzCoreUnityLevel0_NoFallDamage", function()
        return 0
    end)
end

-- ----------------------------------------------------------------------

hook.Add("PlayerFootstep", "gmm_WoowzCoreUnityLevel0_MuteFootsteps", function()
    return true
end)

hook.Add("EntityEmitSound", "gmm_WoowzCoreUnityLevel0_MutePhysicsAndSteps", function(Data)
    local SoundName = string.lower(Data.SoundName or "")
    local OrigName  = string.lower(Data.OriginalSoundName or "")

    if string.find(SoundName, "footstep", 1, true)
            or string.find(SoundName, "physics/", 1, true)
            or string.find(SoundName, "water", 1, true)
            or string.find(SoundName, "splash", 1, true)
            or string.find(SoundName, "slosh", 1, true)
            or string.find(SoundName, "wade", 1, true)
            or string.find(SoundName, "impact", 1, true)
            or string.find(SoundName, "scrape", 1, true)
            or string.find(OrigName, "water", 1, true)
            or string.find(OrigName, "splash", 1, true)
            or string.find(OrigName, "slosh", 1, true)
            or string.find(OrigName, "wade", 1, true)
            or string.find(OrigName, "impact", 1, true)
            or string.find(OrigName, "scrape", 1, true)
            or string.find(OrigName, "roll", 1, true)
            or string.find(OrigName, "step", 1, true)
    then
        return false
    end
end)

if CLIENT then
    local EmptyEffect = {
        Init   = function() end,
        Think  = function() return false end,
        Render = function() end
    }

    effects.Register(EmptyEffect, "watersplash")
    effects.Register(EmptyEffect, "waterripple")
    effects.Register(EmptyEffect, "gunshotsplash")

    local WaterParticleMaterials = {
        "effects/fleck_cement1",
        "effects/fleck_cement2",
        "effects/bubble",
        "effects/splash1",
        "effects/splash2",
        "effects/splash3",
        "effects/splash4",
        "effects/splashwake1",
        "effects/splashwake3",
        "effects/splashwake4",
        "effects/slime1",
        "particle/water/watersplash_001a",
        "particle/water/watersplash_001a_refract",
        "particle/water/watersplash_002a",
        "particle/water/waterdrop_001a",
        "particle/water/waterdrop_001a_refract"
    }

    local HideWaterParticles = function()
        for i = 1, #WaterParticleMaterials do
            local Mat = Material(WaterParticleMaterials[i])
            if Mat and not Mat:IsError() then
                Mat:SetFloat("$alpha", 0)
                Mat:SetInt("$flags", bit.bor(Mat:GetInt("$flags") or 0, 4))
            end
        end
    end

    HideWaterParticles()
    hook.Add("InitPostEntity", "gmm_WoowzCoreUnityLevel0_HideWaterSplash", HideWaterParticles)

    hook.Add("OnEntityWaterLevelChanged", "gmm_WoowzCoreUnityLevel0_StopWaterParticles", function(Ent)
        if IsValid(Ent) then
            Ent:StopParticles()
        end

        timer.Simple(0, function()
            if IsValid(Ent) then
                Ent:StopParticles()
            end
        end)
    end)
end

-- ----------------------------------------------------------------------

if SERVER then
    hook.Add("StartCommand", "gmm_WoowzCoreUnityLevel0_FlashlightCmd", function(Ply, Cmd)
        if Cmd:GetImpulse() == 100 then
            Cmd:SetImpulse(0)

            if IsValid(Ply) and Ply:Alive() then
                local NewState = not Ply:GetNW2Bool("gmm_WC2_Flashlight", false)
                Ply:SetNW2Bool("gmm_WC2_Flashlight", NewState)
            end
        end
    end)

    hook.Add("PlayerSwitchFlashlight", "gmm_WoowzCoreUnityLevel0_FlashlightToggle", function()
        return false
    end)

    hook.Add("PlayerDeath", "gmm_WoowzCoreUnityLevel0_FlashlightDeath", function(Ply)
        if IsValid(Ply) then
            Ply:SetNW2Bool("gmm_WC2_Flashlight", false)
        end
    end)
end

if CLIENT then
    local FlashlightMat    = "effects/flashlight/soft"
    local FlashlightFOV    = 120     -- Ширина луча
    local FlashlightFarZ   = 4000   -- Дальность света
    local FlashlightNearZ  = 18     -- Отступ начала луча
    local FlashlightBright = 4.5    -- Яркость
    local FlashlightSmooth = 20     -- Плавность поворота за камерой (меньше = плавнее)
    local FlashlightColor  = Color(255, 255, 255)

    local PlayerFlashlights = {}
    local PlayerSmoothAngs  = {}

    local RemovePlayerFlashlight = function(Ply)
        local Lamp = PlayerFlashlights[Ply]
        if IsValid(Lamp) then
            Lamp:Remove()
        end

        PlayerFlashlights[Ply] = nil
        PlayerSmoothAngs[Ply]  = nil
    end

    hook.Add("RenderScene", "gmm_WoowzCoreUnityLevel0_FlashlightRender", function(ViewOrigin, ViewAngles)
        local LocalPly = LocalPlayer()
        local Players  = player.GetAll()
        local Dt       = RealFrameTime()
        local LerpFrac = math.Clamp(Dt * FlashlightSmooth, 0, 1)

        for i = 1, #Players do
            local Ply = Players[i]
            if IsValid(Ply) and Ply:Alive() and Ply:GetNW2Bool("gmm_WC2_Flashlight", false) then
                local TargetPos = Ply:EyePos()
                local TargetAng = Ply:EyeAngles()

                if Ply == LocalPly and not Ply:ShouldDrawLocalPlayer() then
                    TargetPos = ViewOrigin
                    TargetAng = ViewAngles
                end

                local CurAng = PlayerSmoothAngs[Ply]
                if not CurAng then
                    CurAng = Angle(TargetAng.p, TargetAng.y, TargetAng.r)
                else
                    CurAng = LerpAngle(LerpFrac, CurAng, TargetAng)
                end
                PlayerSmoothAngs[Ply] = CurAng

                local CurPos = TargetPos + CurAng:Forward() * 8

                local Lamp = PlayerFlashlights[Ply]
                if not IsValid(Lamp) then
                    Lamp = ProjectedTexture()
                    Lamp:SetTexture(FlashlightMat)
                    Lamp:SetFOV(FlashlightFOV)
                    Lamp:SetFarZ(FlashlightFarZ)
                    Lamp:SetNearZ(FlashlightNearZ)
                    Lamp:SetBrightness(FlashlightBright)
                    Lamp:SetColor(FlashlightColor)
                    Lamp:SetEnableShadows(true)

                    PlayerFlashlights[Ply] = Lamp
                end

                Lamp:SetPos(CurPos)
                Lamp:SetAngles(CurAng)
                Lamp:Update()
            else
                if PlayerFlashlights[Ply] then
                    RemovePlayerFlashlight(Ply)
                end
            end
        end

        for Ply, Lamp in pairs(PlayerFlashlights) do
            if not IsValid(Ply) then
                if IsValid(Lamp) then
                    Lamp:Remove()
                end

                PlayerFlashlights[Ply] = nil
                PlayerSmoothAngs[Ply]  = nil
            end
        end
    end)
end

-- ----------------------------------------------------------------------

local OrigUtilDecal = util.Decal

util.Decal = function(Name, Start, End, Filter)
    local LowerName = string.lower(tostring(Name or ""))
    if not string.find(LowerName, "blood", 1, true) and not string.find(LowerName, "flesh", 1, true) then
        return
    end

    return OrigUtilDecal(Name, Start, End, Filter)
end

if CLIENT then
    local OrigUtilDecalEx = util.DecalEx

    util.DecalEx = function(Mat, Ent, Pos, Normal, Col, W, H)
        local MatName = ""
        if Mat and type(Mat) == "IMaterial" then
            MatName = string.lower(Mat:GetName() or "")
        else
            MatName = string.lower(tostring(Mat or ""))
        end

        if not string.find(MatName, "blood", 1, true) and not string.find(MatName, "flesh", 1, true) then
            return
        end

        return OrigUtilDecalEx(Mat, Ent, Pos, Normal, Col, W, H)
    end

    local HideDecalMaterial = function(MatPath)
        local LowerPath = string.lower(MatPath)
        if string.find(LowerPath, "blood", 1, true) or string.find(LowerPath, "flesh", 1, true) then
            return
        end

        local Mat = Material(MatPath)
        if Mat and not Mat:IsError() then
            Mat:SetFloat("$alpha", 0)
            Mat:SetInt("$flags", bit.bor(Mat:GetInt("$flags") or 0, 4))
        end
    end

    local ScanDecalFolder
    ScanDecalFolder = function(Folder)
        local Files, Dirs = file.Find("materials/" .. Folder .. "/*", "GAME")

        if Files then
            for i = 1, #Files do
                local FileName = Files[i]
                if string.sub(string.lower(FileName), -4) == ".vmt" then
                    local MatPath = Folder .. "/" .. string.sub(FileName, 1, -5)
                    HideDecalMaterial(MatPath)
                end
            end
        end

        if Dirs then
            for i = 1, #Dirs do
                local DirName  = Dirs[i]
                local LowerDir = string.lower(DirName)
                if not string.find(LowerDir, "blood", 1, true) and not string.find(LowerDir, "flesh", 1, true) then
                    ScanDecalFolder(Folder .. "/" .. DirName)
                end
            end
        end
    end

    local HideImpactDecals = function()
        ScanDecalFolder("decals")
    end

    HideImpactDecals()
    hook.Add("InitPostEntity", "gmm_WoowzCoreUnityLevel0_HideImpactDecals", HideImpactDecals)
end

-- ----------------------------------------------------------------------

if CLIENT then
    -- ================= НАСТРОЙКИ ОКНА SEEDTEST =================
    local SeedTestPos     = Vector(7771.7, 6507.4, 5895.5) -- Мировая позиция центра окна
    local SeedTestAng     = Angle(0, 0, 90)
    local SeedTestScale   = 0.6                            -- Общий масштаб 3D2D
    local SeedTestW       = 600                            -- Ширина окна (в пикселях холста)
    local SeedTestH       = 512                            -- Высота окна (в пикселях холста)
    local SeedTestIgnoreZ = false                          -- true = видно сквозь браш при настройке (потом поставь false)
    -- ===========================================================

    surface.CreateFont("gmm_WC2_SeedTitle", {
        font      = "Arial",
        size      = 50,
        weight    = 600,
        antialias = true,
        extended  = true
    })

    surface.CreateFont("gmm_WC2_SeedSub", {
        font      = "Arial",
        size      = 30,
        weight    = 600,
        antialias = true,
        extended  = true
    })

    surface.CreateFont("gmm_WC2_SeedBody", {
        font      = "Arial",
        size      = 31,
        weight    = 500,
        antialias = true,
        extended  = true
    })

    surface.CreateFont("gmm_WC2_SeedLink", {
        font      = "Arial",
        size      = 20,
        weight    = 500,
        antialias = true,
        extended  = true
    })

    local SeedTitleText  = "SeedTest"
    local SeedSubText    = "-784770"
    local SeedFooterText = "https://github.com/Woowz11/Woowzcore-2/raw/refs/heads/main/Game.zip"

    local SeedBodyLines = {
        "CLIENT",
        "[0-1]: 0,1305696",
        "[0-1]: 0,7175234",
        "[0-1]: 0,8035016",
        "SEED",
        "[1,0-1]: 0,9297888",
        "[1,0-1]: 0,9297888",
        "[2,0-1]: 0,456682",
        "",
        "OTHER",
        "Scary: 0,516",
        "Crazy: 0,466"
    }

    local SeedTextColor   = Color(125, 125, 130, 255)
    local SeedShadowColor = Color(0  , 0  , 0  , 215)

    local DrawSeedShadowText = function(Text, Font, X, Y, AlignX, AlignY, ShadowOffset)
        local Off = ShadowOffset or 3
        draw.SimpleText(Text, Font, X + Off, Y + Off, SeedShadowColor, AlignX, AlignY)
        draw.SimpleText(Text, Font, X      , Y      , SeedTextColor  , AlignX, AlignY)
    end

    local DrawSeedWindow = function(Ang)
        local LeftX   = -SeedTestW * 0.5
        local TopY    = -SeedTestH * 0.5
        local BottomY = SeedTestH * 0.5

        cam.Start3D2D(SeedTestPos, Ang, SeedTestScale)
        if SeedTestIgnoreZ then
            cam.IgnoreZ(true)
        end

        DrawSeedShadowText(SeedTitleText, "gmm_WC2_SeedTitle", 0, TopY + 14, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP, 3)
        DrawSeedShadowText(SeedSubText  , "gmm_WC2_SeedSub"  , 0, TopY + 64, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP, 3)

        local CurY = TopY + 98
        for i = 1, #SeedBodyLines do
            local Line = SeedBodyLines[i]
            if Line ~= "" then
                DrawSeedShadowText(Line, "gmm_WC2_SeedBody", LeftX + 18, CurY, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, 3)
                CurY = CurY + 34
            else
                CurY = CurY + 16
            end
        end

        DrawSeedShadowText(SeedFooterText, "gmm_WC2_SeedLink", LeftX + 18, BottomY, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM, 2)

        if SeedTestIgnoreZ then
            cam.IgnoreZ(false)
        end
        cam.End3D2D()
    end

    hook.Add("PostDrawTranslucentRenderables", "gmm_WoowzCoreUnityLevel0_RenderSeedTest", function(DrawingDepth, DrawingSkybox)
        if DrawingSkybox then return end

        DrawSeedWindow(SeedTestAng)
        DrawSeedWindow(Angle(SeedTestAng.p, SeedTestAng.y + 180, SeedTestAng.r))
    end)
end

-- ----------------------------------------------------------------------

hook.Add("SetupMove", "gmm_WoowzCoreUnityLevel0_AutoJump", function(Ply, Mv)
    if not IsValid(Ply) or not Ply:Alive() then return end
    if Ply:GetMoveType() ~= MOVETYPE_WALK or Ply:WaterLevel() >= 2 then return end

    if not Ply:IsOnGround() and bit.band(Mv:GetButtons(), IN_JUMP) ~= 0 then
        Mv:SetButtons(bit.band(Mv:GetButtons(), bit.bnot(IN_JUMP)))
    end
end)

-- ----------------------------------------------------------------------

do
    local KickDelay      = 9
    local ReadyWait      = 15
    local WarningBgImage = "vgui/gmm/woowzcore.png"
    local WarningSound   = "ambient/alarms/klaxon1.wav"
    local KickReason     = "[GMM // KERNEL] ДОСТУП ЗАПРЕЩЁН: ||ПРОЙДИТЕ ВСЕ ЗАДАНИЯ|| в вкладке CORE!"

    -- ----------------------------------------------------------------------

    if not GMM.Maps.WoowzCoreUnityLevel0 then return end

    local RequiredArgPage = 6
    local CookieArgName   = "gmm_core_arg"

    -- ----------------------------------------------------------------------
    -- СЕРВЕРНАЯ ЧАСТЬ
    -- ----------------------------------------------------------------------

    if SERVER then
        util.AddNetworkString("gmm_CoreLock_Ready")
        util.AddNetworkString("gmm_CoreLock_Denied")

        hook.Add("PlayerInitialSpawn", "gmm_CoreLock_InitSpawn", function(Ply)
            if not IsValid(Ply) or Ply:IsBot() then return end
            if game.SinglePlayer() or Ply:IsListenServerHost() then return end

            timer.Simple(ReadyWait, function()
                if not IsValid(Ply) or Ply.CoreLockAnswered then return end
                Ply:Kick(KickReason)
            end)
        end)

        net.Receive("gmm_CoreLock_Ready", function(Len, Ply)
            if not IsValid(Ply) then return end
            if Ply.CoreLockAnswered then return end
            Ply.CoreLockAnswered = true

            local IsPassed = net.ReadBool()
            if IsPassed then return end

            Ply:Freeze(true)
            Ply:StripWeapons()

            net.Start("gmm_CoreLock_Denied")
            net.WriteString(KickReason)
            net.WriteFloat(KickDelay)
            net.Send(Ply)

            if game.SinglePlayer() or Ply:IsListenServerHost() then return end

            timer.Simple(KickDelay + 1, function()
                if IsValid(Ply) then
                    Ply:Kick(KickReason)
                end
            end)
        end)
    end

    -- ----------------------------------------------------------------------
    -- КЛИЕНТСКАЯ ЧАСТЬ
    -- ----------------------------------------------------------------------

    if CLIENT then
        surface.CreateFont("gmm_Lock_Huge",  {font = "Consolas", size = 52, weight = 800, antialias = true, extended = true})
        surface.CreateFont("gmm_Lock_Big",   {font = "Consolas", size = 28, weight = 800, antialias = true, extended = true})
        surface.CreateFont("gmm_Lock_Text",  {font = "Consolas", size = 20, weight = 600, antialias = true, extended = true})
        surface.CreateFont("gmm_Lock_Small", {font = "Consolas", size = 15, weight = 500, antialias = true, extended = true})

        local ColorBack   = Color(7  , 7  , 9  , 255)
        local ColorBone   = Color(220, 215, 205, 255)
        local ColorDim    = Color(130, 125, 120, 255)
        local ColorRed    = Color(215, 25 , 38 , 255)
        local ColorSplitR = Color(255, 0  , 60 , 170)
        local ColorSplitC = Color(60 , 255, 0  , 170)

        local Glyphs = {
            "0", "1", "#", "@", "%", "?", "/", "\\", "<", ">",
            "▒", "░", "█", "▓", "■", "†", "§", "Ѫ", "Ѭ", "Ӝ",
            "ꙮ", "҂", "҉", "Ø", "Ω", "Δ", "Σ", "Ψ", "◈", "◆"
        }

        local WarningLines = {
            "ОБНАРУЖЕНА НЕСАНКЦИОНИРОВАННАЯ ПОПЫТКА ВХОДА.",
            "",
            "Эта локация находится за пределами стандартного допуска!",
            "Чтобы попасть сюда, вы !ОБЯЗАНЫ! пройти ВСЕ ЗАДАНИЯ",
            "в меню Q -> Утилиты -> CORE",
            "",
            "Доступ к Двери №0 заблокирован протоколом G0LU."
        }

        local LockActive  = false
        local ShownAt     = 0
        local DeniedDelay = KickDelay
        local NextBeepAt  = 0
        local BgMat       = nil

        if WarningBgImage ~= "" then
            local Mat = Material(WarningBgImage, "smooth")
            if Mat and not Mat:IsError() then
                BgMat = Mat
            end
        end

        local Hash = function(Value)
            local Result = math.sin(Value * 12.9898) * 43758.5453
            return Result - math.floor(Result)
        end

        local ScrambleString = function(Length)
            local Parts = {}
            for i = 1, Length do
                Parts[i] = Glyphs[math.random(#Glyphs)]
            end
            return table.concat(Parts)
        end

        local DrawGlitchText = function(Text, Font, X, Y, Col, Power, AlignX, AlignY)
            if Power > 0 then
                local Slot  = math.floor(RealTime() * 18)
                local Shift = (Hash(Slot * 1.37 + X * 0.11 + Y * 0.07) - 0.5) * 6 * Power

                draw.SimpleText(Text, Font, X + Shift - 2, Y, ColorSplitR, AlignX, AlignY)
                draw.SimpleText(Text, Font, X - Shift + 2, Y, ColorSplitC, AlignX, AlignY)
            end

            draw.SimpleText(Text, Font, X, Y, Col, AlignX, AlignY)
        end

        local DrawFrame = function(X, Y, W, H, Col)
            surface.SetDrawColor(Col)
            surface.DrawOutlinedRect(X, Y, W, H, 1)

            surface.DrawRect(X         , Y         , 14, 3)
            surface.DrawRect(X         , Y         , 3 , 14)
            surface.DrawRect(X + W - 14, Y         , 14, 3)
            surface.DrawRect(X + W - 3 , Y         , 3 , 14)
            surface.DrawRect(X         , Y + H - 3 , 14, 3)
            surface.DrawRect(X         , Y + H - 14, 3 , 14)
            surface.DrawRect(X + W - 14, Y + H - 3 , 14, 3)
            surface.DrawRect(X + W - 3 , Y + H - 14, 3 , 14)
        end

        local IsCoreCompleted = function()
            if GMM_C and GMM_C.CoreTab and GMM_C.CoreTab.IsCompleted then
                return GMM_C.CoreTab.IsCompleted()
            end

            return cookie.GetNumber(CookieArgName, 1) >= RequiredArgPage
        end

        hook.Add("InitPostEntity", "gmm_CoreLock_Ready", function()
            net.Start("gmm_CoreLock_Ready")
            net.WriteBool(IsCoreCompleted())
            net.SendToServer()
        end)

        net.Receive("gmm_CoreLock_Denied", function()
            local ReasonText = net.ReadString()
            local Delay      = net.ReadFloat()
            local ShortText  = string.gsub(ReasonText, "\n", " ")

            LockActive  = true
            ShownAt     = RealTime()
            DeniedDelay = Delay

            RunConsoleCommand("stopsound")

            timer.Simple(0.1, function()
                if WarningSound ~= "" then
                    surface.PlaySound(WarningSound)
                end
                surface.PlaySound("ambient/energy/zap9.wav")
            end)

            timer.Simple(Delay, function()
                RunConsoleCommand("disconnect", ShortText)
            end)
        end)

        hook.Add("DrawOverlay", "gmm_CoreLock_Overlay", function()
            if not LockActive then return end

            local W        = ScrW()
            local H        = ScrH()
            local Now      = RealTime()
            local Elapsed  = Now - ShownAt
            local LeftTime = math.max(0, DeniedDelay - Elapsed)
            local Progress = math.Clamp(LeftTime / math.max(0.01, DeniedDelay), 0, 1)
            local Slot     = math.floor(Now * 16)
            local Burst    = Hash(Slot) < 0.28
            local Power    = Burst and 3.2 or 1.2

            surface.SetDrawColor(ColorBack)
            surface.DrawRect(0, 0, W, H)

            -- Задний фон картинкой с глитч-смещением
            if BgMat then
                local JitterX = 0
                local JitterY = 0

                if Burst then
                    JitterX = (Hash(Slot * 2.1) - 0.5) * 28
                    JitterY = (Hash(Slot * 3.7) - 0.5) * 14
                end

                surface.SetMaterial(BgMat)

                if Burst then
                    surface.SetDrawColor(255, 30, 70, 140)
                    surface.DrawTexturedRect(JitterX - 8, JitterY, W, H)

                    surface.SetDrawColor(0, 220, 255, 140)
                    surface.DrawTexturedRect(-JitterX + 8, -JitterY, W, H)
                end

                surface.SetDrawColor(255, 255, 255, 180)
                surface.DrawTexturedRect(JitterX, JitterY, W, H)

                -- Затемнение поверх картинки для читаемости текста
                surface.SetDrawColor(5, 5, 8, 185)
                surface.DrawRect(0, 0, W, H)
            end

            -- Случайные глитч-полосы по экрану
            for i = 1, 7 do
                if Hash(Slot + i * 4.3) < 0.45 then
                    local StripY = Hash(Slot * 1.7 + i * 9.1) * H
                    local StripH = 2 + Hash(Slot * 2.9 + i) * 22

                    if Hash(Slot + i * 6.1) < 0.65 then
                        surface.SetDrawColor(205, 25, 38, 95)
                    else
                        surface.SetDrawColor(38, 205, 25, 65)
                    end

                    surface.DrawRect(0, StripY, W, StripH)
                end
            end

            -- Сканлайны
            surface.SetDrawColor(0, 0, 0, 90)
            for Y = 0, H, 3 do
                surface.DrawRect(0, Y, W, 1)
            end

            -- Центральное окно предупреждения
            local BoxW = math.min(760, W - 60)
            local BoxH = 420
            local BoxX = math.floor((W - BoxW) * 0.5)
            local BoxY = math.floor((H - BoxH) * 0.5)

            if Burst then
                BoxX = BoxX + math.floor((Hash(Slot * 5.3) - 0.5) * 10)
            end

            surface.SetDrawColor(8, 8, 11, 235)
            surface.DrawRect(BoxX, BoxY, BoxW, BoxH)

            DrawFrame(BoxX, BoxY, BoxW, BoxH, ColorRed)

            -- Верхняя плашка
            surface.SetDrawColor(45, 8, 14, 220)
            surface.DrawRect(BoxX + 2, BoxY + 2, BoxW - 4, 32)

            draw.SimpleText("(KERNEL // SECURITY_PROTOCOL_0) JoinInfo:\"NoAccess\"", "gmm_Lock_Small", BoxX + 14, BoxY + 18, ColorBone, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText(ScrambleString(10), "gmm_Lock_Small", BoxX + BoxW - 14, BoxY + 18, ColorRed, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

            -- Заголовки
            DrawGlitchText("ACCESS DENIED", "gmm_Lock_Huge", BoxX + BoxW * 0.5, BoxY + 76, ColorRed, Power, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            DrawGlitchText("TASKS NOT COMPLETED", "gmm_Lock_Big", BoxX + BoxW * 0.5, BoxY + 122, ColorBone, Power * 0.6, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

            surface.SetDrawColor(ColorRed)
            surface.DrawRect(BoxX + 40, BoxY + 148, BoxW - 80, 1)

            -- Основной текст предупреждения
            local StartY = BoxY + 172
            for i = 1, #WarningLines do
                local Line = WarningLines[i]
                if Line ~= "" then
                    local LineY = StartY + (i - 1) * 24
                    if Burst and Hash(Slot + i * 3.1) < 0.25 then
                        DrawGlitchText(Line, "gmm_Lock_Text", BoxX + BoxW * 0.5, LineY, ColorBone, 2.0, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                    else
                        draw.SimpleText(Line, "gmm_Lock_Text", BoxX + BoxW * 0.5, LineY, ColorBone, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                    end
                end
            end

            -- Полоса обратного отсчёта до кика
            local BarW = BoxW - 80
            local BarH = 18
            local BarX = BoxX + 40
            local BarY = BoxY + BoxH - 68

            surface.SetDrawColor(35, 35, 40, 255)
            surface.DrawRect(BarX, BarY, BarW, BarH)

            surface.SetDrawColor(ColorRed)
            surface.DrawRect(BarX, BarY, math.floor(BarW * Progress), BarH)

            surface.SetDrawColor(ColorBone)
            surface.DrawOutlinedRect(BarX, BarY, BarW, BarH, 1)

            local TimerText = string.format("ПРИНУДИТЕЛЬНОЕ ОТКЛЮЧЕНИЕ ЧЕРЕЗ: %.1f СЕК.", LeftTime)
            DrawGlitchText(TimerText, "gmm_Lock_Small", BoxX + BoxW * 0.5, BarY + BarH + 18, ColorDim, Power * 0.5, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

            -- Периодические звуковые щелчки/глитчи во время отсчёта
            if Now >= NextBeepAt then
                NextBeepAt = Now + 1.0
                surface.PlaySound("buttons/blip1.wav")
            end
        end)
    end
end

-- ----------------------------------------------------------------------

do
    local GridPos        = Vector(9007, 2415, 4136)
    local GridAng        = Angle(0, 180, 0)
    local GridColumns    = 21
    local GridSpacingW   = 250
    local GridSpacingD   = 250
    local GridDirW       = Vector(0, 1, 0)
    local GridDirD       = Vector(-1, 0, 0)

    local StatueModel    = "models/woowz11/other/woowzcore_statue.mdl"
    local StatueOffset   = Vector(0, 0, 108)
    local StatueScale    = 3

    local SphereModel    = "models/woowz11/other/sphere.mdl"
    local SphereOffset   = Vector(0, 0, 290)
    local SphereScale    = 0.3

    local LabelOffset    = Vector(40, 0, 40)
    local LabelAngOffset = Angle(0, 90, 90)
    local LabelScale     = 0.3
    local MaxRenderDist  = 4500 * 4500
    local ZeroAng        = Angle(0, 0, 0)

    local MaterialList = {
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/chromotest2"       , "ChromoMaterial"          , "Shader Graphs/ChromoMaterial" },
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/chromotest3"       , "ChromoMaterialBlue"      , "Shader Graphs/ChromoMaterial" },
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/chromotest4"       , "ChromoMaterialBlueScreen", "Shader Graphs/ChromoMaterial" },
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/chromotest5"       , "ChromoMaterialGreen"     , "Shader Graphs/ChromoMaterial" },
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/chromotest6"       , "ChromoMaterialRed"       , "Shader Graphs/ChromoMaterial" },
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/concrete_vertex"   , "Concrete"                , "Shader Graphs/DefaultMaterial"},
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/chromotest"        , "CubeMedium"              , "Shader Graphs/DefaultMaterial"},
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/gray"              , "DefaultMaterial"         , "Shader Graphs/DefaultMaterial"},
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/textmeshpro_vertex", "DefaultMaterial"         , "Shader Graphs/DefaultMaterial"},
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/glow2"             , "GlowBlue"                , "Shader Graphs/DefaultMaterial"},
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/glow"              , "GlowYellow"              , "Shader Graphs/DefaultMaterial"},
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/planks_vertex"     , "Planks"                  , "Shader Graphs/DefaultMaterial"},
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/crystal2"          , "PlayerBodyMaterial"      , "Shader Graphs/DefaultMaterial"},
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/crystal4"          , "ReflectBlackMaterial"    , "Shader Graphs/DefaultMaterial"},
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/crystal"           , "ReflectMaterial"         , "Shader Graphs/DefaultMaterial"},
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/crystal3"          , "ReflectMaterial2"        , "Shader Graphs/DefaultMaterial"},
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/1x1_vertex"        , "TestMaterial"            , "Shader Graphs/DefaultMaterial"},
        {"brick/brick_model"                                                             , "ExampleBrick"            , "Source/VertexLitGeneric"      },
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/ice_refract"                 , "Ice"                     , "Source/Refract"               },
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/projecttexture"              , "ExampleProject"          , "Source/UnlitGeneric"          },
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/model/tablet_base"           , "TabletBase"              , "Source/VertexLitGeneric"      },
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/wireframe"         , "Wireframe"               , "Source/Wireframe"             },
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/animation"         , "Multik"                  , "Source/UnlitGeneric"          },
        {"woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/black"             , "SolidBlack"              , "Source/UnlitGeneric"          },
        {"woowz11/props/cardboard_lifesize_person"                                       , "CardboardPavel"          , "Source/VertexLitGeneric"      },
        {"woowz11/props/cardboard_lifesize_person_2"                                     , "CardboardPavelFather"    , "Source/VertexLitGeneric"      },
        {"woowz11/props/box_cardboard_2"                                                 , "CardboardBomb"           , "Source/VertexLitGeneric"      },
        {"woowz11/pisechnik/body"                                                        , "PisechnikBody"           , "Source/VertexLitGeneric"      },
        {"woowz11/pisechnik/face1"                                                       , "PisechnikFace"           , "Source/VertexLitGeneric"      },
        {"woowz11/pavelpistv/suit"                                                       , "PavelBody"               , "Source/VertexLitGeneric"      },
        {"woowz11/pavelpistv/skin"                                                       , "PavelFace"               , "Source/VertexLitGeneric"      },
        {"straw/strawtile_diffuse"                                                       , "Ponos"                   , "Source/VertexLitGeneric"      },
        {"debug/debugempty"                                                              , "__error"                 , "Source/Error"                 },
        {"debug/debugfbtexture0"                                                         , "FramebufferWorld"        , "Source/FramebufferWorld"      },
        {"effects/binary_noise_g_01"                                                     , "AnimationBin"            , "Source/UnlitGeneric"          },
        {"effects/filmscan256"                                                           , "NoisePerlin"             , "Source/UnlitGeneric"          },
        {"effects/gman_silouette_01"                                                     , "ToiletMapParticle"       , "Source/UnlitGeneric"          },
        {"effects/tp_refract"                                                            , "Lava"                    , "Source/Refract"               },
        {"models/spawn_effect"                                                           , "River"                   , "Source/Refract"               },
        {"models/spawn_effect2"                                                          , "Energy"                  , "Source/UnlitGeneric"          },
        {"models/gman/gman_facehirez"                                                    , "ToiletManFace"           , "Source/VertexLitGeneric"      },
    }

    local GetCellPos = function(Index)
        local Col    = (Index - 1) % GridColumns
        local Row    = math.floor((Index - 1) / GridColumns)
        local Offset = (GridDirW * (Col * GridSpacingW)) + (GridDirD * (Row * GridSpacingD))
        local Pos    = LocalToWorld(Offset, ZeroAng, GridPos, GridAng)

        return Pos
    end

    -- ----------------------------------------------------------------------

    if SERVER then
        local SpawnGridProp = function(ModelPath, Pos, Scale, Mat)
            local Ent = ents.Create("prop_dynamic_override")
            if not IsValid(Ent) then return end

            Ent:SetModel(ModelPath)
            Ent:SetPos(Pos)
            Ent:SetAngles(GridAng)
            Ent:SetMaterial(Mat)
            Ent:Spawn()
            Ent:Activate()
            Ent:SetCollisionGroup(COLLISION_GROUP_WORLD)
            Ent:SetMoveType(MOVETYPE_NONE)
            Ent:DrawShadow(true)
            Ent:SetModelScale(Scale, 0)

            Ent.gmm_WC2_GridProp = true
        end

        local SpawnMaterialGrid = function()
            local AllEnts = ents.GetAll()
            for i = #AllEnts, 1, -1 do
                local Ent = AllEnts[i]
                if IsValid(Ent) and Ent.gmm_WC2_GridProp then
                    Ent:Remove()
                end
            end

            local ShadowCtrl = ents.FindByClass("shadow_control")[1]
            if not IsValid(ShadowCtrl) then
                ShadowCtrl = ents.Create("shadow_control")
                if IsValid(ShadowCtrl) then
                    ShadowCtrl:SetKeyValue("direction"         , "0.4 0.4 -1" )
                    ShadowCtrl:SetKeyValue("distance"          , "600"        )
                    ShadowCtrl:SetKeyValue("color"             , "110 110 110")
                    ShadowCtrl:SetKeyValue("disableallshadows" , "0"          )
                    ShadowCtrl:Spawn()
                end
            end

            if IsValid(ShadowCtrl) then
                ShadowCtrl:Fire("direction"         , "0.4 0.4 -1" , 0)
                ShadowCtrl:Fire("SetDistance"       , "600"        , 0)
                ShadowCtrl:Fire("color"             , "110 110 110", 0)
                ShadowCtrl:Fire("SetShadowsDisabled", "0"          , 0)
            end

            for i = 1, #MaterialList do
                local MatPath   = MaterialList[i][1]
                local CellPos   = GetCellPos(i)
                local StatuePos = LocalToWorld(StatueOffset, ZeroAng, CellPos, GridAng)
                local SpherePos = LocalToWorld(SphereOffset, ZeroAng, CellPos, GridAng)

                SpawnGridProp(StatueModel, StatuePos, StatueScale, MatPath)
                SpawnGridProp(SphereModel, SpherePos, SphereScale, MatPath)
            end
        end

        SpawnMaterialGrid()
        hook.Add("InitPostEntity", "gmm_WoowzCoreUnityLevel0_SpawnMaterialGrid"  , SpawnMaterialGrid)
        hook.Add("PostCleanupMap", "gmm_WoowzCoreUnityLevel0_CleanupMaterialGrid", SpawnMaterialGrid)
    end

    -- ----------------------------------------------------------------------

    if CLIENT then
        surface.CreateFont("gmm_WC2_MatTitle", {font = "Arial", size = 42, weight = 500, antialias = true, extended = true})
        surface.CreateFont("gmm_WC2_MatSub"  , {font = "Arial", size = 33, weight = 500, antialias = true, extended = true})

        local ColorBox     = Color(10 , 10 , 10 , 185)
        local ColorTitle   = Color(235, 235, 235, 255)
        local ColorSub     = Color(235, 220, 25 , 255)
        local ColorShadow  = Color(0  , 0  , 0  , 200)

        local BoxW         = 340
        local BoxH         = 100
        local BoxX         = -170
        local BoxY         = -50
        local TitleY       = BoxY + 6
        local SubY         = BoxY + 52
        local RenderLabels = {}

        for i = 1, #MaterialList do
            local Item               = MaterialList[i]
            local CellPos            = GetCellPos(i)
            local LabelPos, LabelAng = LocalToWorld(LabelOffset, LabelAngOffset, CellPos, GridAng)

            RenderLabels[i] = {LabelPos, LabelAng, Item[2], Item[3]}
        end

        hook.Add("PostDrawTranslucentRenderables", "gmm_WoowzCoreUnityLevel0_RenderMaterialGrid", function(DrawingDepth, DrawingSkybox)
            if DrawingSkybox then return end

            local CamPos = EyePos()

            for i = 1, #RenderLabels do
                local Data = RenderLabels[i]
                local Pos  = Data[1]

                if CamPos:DistToSqr(Pos) <= MaxRenderDist then
                    local Ang       = Data[2]
                    local TitleText = Data[3]
                    local SubText   = Data[4]

                    cam.Start3D2D(Pos, Ang, LabelScale)

                    surface.SetDrawColor(ColorBox)
                    surface.DrawRect(BoxX, BoxY, BoxW, BoxH)

                    draw.SimpleText(TitleText, "gmm_WC2_MatTitle", 2, TitleY + 2, ColorShadow, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
                    draw.SimpleText(TitleText, "gmm_WC2_MatTitle", 0, TitleY    , ColorTitle , TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

                    draw.SimpleText(SubText  , "gmm_WC2_MatSub"  , 2, SubY + 2  , ColorShadow, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
                    draw.SimpleText(SubText  , "gmm_WC2_MatSub"  , 0, SubY      , ColorSub   , TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

                    cam.End3D2D()
                end
            end
        end)
    end
end