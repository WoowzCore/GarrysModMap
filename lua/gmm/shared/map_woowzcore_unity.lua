-- ======================================================================
-- GMM: WOOWZCORE UNITY LEVEL 0 & HUD SUBSYSTEM
-- STRICT PURE LUA 5.1 ONLY. NO GLUA OPERATORS.
-- ======================================================================

GMM.Hud = GMM.Hud or {}

if CLIENT then
    GMM.Hud = GMM.Hud or {}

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

    -- ----------------------------------------------------------------------

    local LevelData = {
        WoowzCoreUnityLevel0 = {
            SeedText   = "0.-784770.516.466",
            LevelTitle = "Уровень: 0 (Отладочная карта)",
            LevelLines = {
                "На эту карту нельзя попасть легально! Она",
                "используется для тестирования различных функций,",
                "а так же является самой первой картой в игре..."
            }
        },

        Default = {
            SeedText   = "96.63182.601.772",
            LevelTitle = "Уровень: 96 (GarrysModMap)",
            LevelLines = {
                "Карта убита, в прямом смысле!",
                "Эта карта отсылка на проект GMM"
            }
        },

        NOT_FOUND = {
            SeedText   = "?.~.~.~",
            LevelTitle = "Уровень: ? (UNKNOWN)",
            LevelLines = {
                "Эта карта не была добавлена в списки!",
                "О ней ничего не известно, где ты, и кто ты."
            }
        }
    }

    local GetCurrentLevelData = function()
        for MapName, Value in pairs(LevelData) do
            if GMM.Maps[MapName] then return Value end
        end

        return LevelData.NOT_FOUND
    end

    -- ----------------------------------------------------------------------

    local RoseMat  = Material("woowz_map/gm_garrymod_map_by_woowz_map_garry_game/icons/woowzcore_icon_cube.vtf", "smooth")
    local SkullMat = Material("woowz_map/gm_garrymod_map_by_woowz_map_garry_game/icons/woowzcore_icon_skull.vtf", "smooth")
    local IconSize = 25

    local BuildTitle   = "Woowzcore 2"
    local BuildVersion = "Build: [GMM] - 27.11.2026 - DEV"
    local BuildStatus  = "ALPHA TEST"

    local Controls = {
        {"а"      , "— Фонарик" },
        {"и"      , "— Зум"     },
        {"ё"      , "— Консоль" },
        {"шифт"   , "— Бежать"  },
        {"контрл.", "— Присесть"},
        {"эскейп" , "— Выйти"   },
        {"м"      , "— Полёт"   }
    }

    local HiddenHud = {
        CHudHealth        = true,
        CHudBattery       = true,
        CHudAmmo          = true,
        CHudSecondaryAmmo = true,
        CHudCrosshair     = true,
        CHudDeathNotice   = true,
        CHudZoom          = true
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
        draw.SimpleText(Text, Font, X + 1, Y + 1, ColorShadow, AlignX, AlignY)
        draw.SimpleText(Text, Font, X - 1, Y - 1, ColorShadow, AlignX, AlignY)

        return draw.SimpleText(Text, Font, X, Y, Col, AlignX, AlignY)
    end

    GMM.Hud.WoowzCoreUnity_ShouldDraw = function(Name)
        if HiddenHud[Name] then return false end
    end

    GMM.Hud.WoowzCoreUnity_DrawDeathNotice = function() return false end
    GMM.Hud.WoowzCoreUnity_HUDDrawTargetID = function() return false end

    GMM.Hud.WoowzCoreUnity = function()
        local Ply = LocalPlayer()
        if not IsValid(Ply) then return end

        local Now = RealTime()
        if Now >= NextFpsAt then
            NextFpsAt = Now + 0.2
            FpsValue  = math.Clamp(math.Round(1 / math.max(FrameTime(), 0.0001)), 1, 9999)
        end

        local W = ScrW()
        local H = ScrH()

        local Info       = GetCurrentLevelData()
        local SeedText   = Info.SeedText   or "0.000000.000.000"
        local LevelTitle = Info.LevelTitle or ""
        local LevelLines = Info.LevelLines or {}

        local SeedW = DrawShadowText(SeedText, "gmm_WC2_Main", 6, 4, ColorInfo, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

        if not RoseMat:IsError() then
            surface.SetMaterial(RoseMat)
            surface.SetDrawColor(255, 255, 255, 255)
            surface.DrawTexturedRect(6 + SeedW + 5, 6, IconSize, IconSize)
        end

        DrawShadowText(LevelTitle, "gmm_WC2_Main", 6, 28, ColorInfo, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

        for i = 1, #LevelLines do
            DrawShadowText(LevelLines[i], "gmm_WC2_Main", 6, 52 + (i - 1) * 22, ColorInfo, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        end

        DrawShadowText(tostring(FpsValue), "gmm_WC2_Main", W * 0.5, 4, ColorInfo, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

        DrawShadowText(BuildTitle  , "gmm_WC2_Main", W - 6, 4 , ColorWhite , TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
        DrawShadowText(BuildVersion, "gmm_WC2_Main", W - 6, 26, ColorYellow, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

        surface.SetFont("gmm_WC2_Main")
        local StatusW  = surface.GetTextSize(BuildStatus)
        local RightX   = W - 6
        local StatusY  = 48
        local HasSkull = not SkullMat:IsError()
        local SkullPad = HasSkull and (IconSize + 4) or 0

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
    end
end

-- ----------------------------------------------------------------------

if not GMM.Maps.WoowzCoreUnityLevel0 then return end

-- ----------------------------------------------------------------------

if SERVER then
    local StripPlayerWeapons = function(Ply)
        if not IsValid(Ply) then return end

        Ply:StripWeapons()
        Ply:StripAmmo()
    end

    hook.Add("PlayerLoadout", "gmm_woowzcoreunitylevel0_loadout", function(Ply)
        StripPlayerWeapons(Ply)
        return true
    end)

    hook.Add("PlayerSpawn", "gmm_woowzcoreunitylevel0_spawn", function(Ply)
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

    timer.Create("gmm_woowzcoreunitylevel0_boundscheck", 0.15, 0, function()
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

local MusicUrls = {
    GMM.Data.Musics._0SS_Dreamscape,
    GMM.Data.Musics.AO_AY_Betrayal,
    GMM.Data.Musics.AO_Dopamine_for_Her_Professing_Edit,
    GMM.Data.Musics.AO_Leisure_Time,
    GMM.Data.Musics.Betatrip_useless,
    GMM.Data.Musics.CB_VAF_Deep_Under_the_Surface_of_Level_7,
    GMM.Data.Musics.CB_VAF_Lighters,
    GMM.Data.Musics.CB_VAF_WaterWorld43,
    GMM.Data.Musics.CM_MM_U_Werent_Here_I_Really_Miss_You,
    GMM.Data.Musics.CM_The_Ravedeath_Still_Hurts,
    GMM.Data.Musics.CXRGI_weeping_Slowed,
    GMM.Data.Musics.DS_Dreams,
    GMM.Data.Musics.dxnrm_restless_dreams,
    GMM.Data.Musics.dxnrm_why_im_here,
    GMM.Data.Musics.DXXDLY_Eerie,
    GMM.Data.Musics.EDARUMA_HM_Fractal_Reflections,
    GMM.Data.Musics.Evilfeast_Solitude_Apotheosis,
    GMM.Data.Musics.Exodia_825hp_Prismatic_Mix,
    GMM.Data.Musics.fadinglight_company,
    GMM.Data.Musics.FS_bodytexture_render,
    GMM.Data.Musics.FS_Harlequin,
    GMM.Data.Musics.Glwzbll_GLW2000,
    GMM.Data.Musics.HE_Awakening_Stars,
    GMM.Data.Musics.IVD_Tropical_Somnium,
    GMM.Data.Musics.Instupendo_Icarus,
    GMM.Data.Musics.KISYZ_Six_Forty_Seven,
    GMM.Data.Musics.LF_Loveme2,
    GMM.Data.Musics.Lemane_Mind_Crush,
    GMM.Data.Musics.lexycat_spiral,
    GMM.Data.Musics.Lifeformed_Undiscovery,
    GMM.Data.Musics.Lustre_Let_Go_Like_Leaves_of_Fall,
    GMM.Data.Musics.Lustre_Petrichor,
    GMM.Data.Musics.Lxury_Whatever_You_Need,
    GMM.Data.Musics.MG_Xleepy,
    GMM.Data.Musics.MAETHESA_A_World_Of_Madness_junglized,
    GMM.Data.Musics.NR_Forevertime_Journeys_II,
    GMM.Data.Musics.Nmesh_explore_zen_garden,
    GMM.Data.Musics.Nmesh_heart_is_a_fern,
    GMM.Data.Musics.OB_backroom_labyrinth,
    GMM.Data.Musics.OB_Dead_God_Graveyard,
    GMM.Data.Musics.OB_espial,
    GMM.Data.Musics.OB_vacillate,
    GMM.Data.Musics.Oneheart_reidenshi_snowfall,
    GMM.Data.Musics.Pilotredsun_Greetings,
    GMM.Data.Musics.RS_Portofino_2,
    GMM.Data.Musics.RG_Imperial,
    GMM.Data.Musics.Sacre_An_Ending_Arena_Tv_Series,
    GMM.Data.Musics.SS_Intra_Fantasy,
    GMM.Data.Musics.SS_Spirit_Control,
    GMM.Data.Musics.SS_The_Telecine_Ensemble,
    GMM.Data.Musics.Seamoon_Six_Synergies,
    GMM.Data.Musics.TGTB_Derelict,
    GMM.Data.Musics.TGTB_Bliss,
    GMM.Data.Musics.TELEPATH_Glowing_eyes,
    GMM.Data.Musics.TELEPATH_Light_in_the_sky,
    GMM.Data.Musics.TELEPATH_Lonely_night,
    GMM.Data.Musics.TELEPATH_Televape_My_beloved_firearm,
    GMM.Data.Musics.Trym_Millenium_Kiyubi_The_fox_has_nine_tails_Mix_A1,
    GMM.Data.Musics.Trym_Timelapse_Original_Mix,
    GMM.Data.Musics.VAPERROR_Start_Up,
    GMM.Data.Musics.Viselnik_VR_Dying_Nature,
    GMM.Data.Musics.Visonia_Journey_to_Humility,
    GMM.Data.Musics.Visonia_La_Derniere_Valse,
    GMM.Data.Musics.Visonia_The_Amethyst_City,
    GMM.Data.Musics.Visonia_The_Moon_Doesnt_Want_to_Look_at_You,
    GMM.Data.Musics.WH_Left_Bank_Two_Vision_On_Gallery_Theme,
    GMM.Data.Musics.Whitewoods_Beat_Street,
    GMM.Data.Musics.ZanZiglatore_its_just_burning_memory,
    GMM.Data.Musics.WoowzSite_OldEBRMusic0,
    GMM.Data.Musics.WoowzSite_OldEBRMusic1,
    GMM.Data.Musics.WoowzSite_OldEBRMusic2,
    GMM.Data.Musics.WoowzSite_OldEBRMusic3,
    GMM.Data.Musics.WoowzSite_OldEBRMusic4,
    GMM.Data.Musics.WoowzSite_OldEBRMusic5
}

local function ResolveUrl(Entry)
    if type(Entry) == "table" then
        return Entry.url or Entry.Url or Entry[1]
    end
    return Entry
end

local function SafeUrlEncode(Url)
    if not Url or Url == "" then return "" end
    return string.gsub(Url, "[^%w%-%_%.%~%!%*%'%(%);%:%@%&%=%+%$,%/%?%%%#]", function(Char)
        return string.format("%%%02X", string.byte(Char))
    end)
end

if SERVER then
    util.AddNetworkString("gmm_wc2_sync_music")

    local BroadcastMusicIndex = function(Index)
        SetGlobalInt("gmm_WC2_MusicIndex", Index)

        net.Start("gmm_wc2_sync_music")
        net.WriteUInt(Index, 8)
        net.Broadcast()
    end

    local SelectMapMusic = function()
        if GetGlobalInt("gmm_WC2_MusicIndex", 0) == 0 and #MusicUrls > 0 then
            BroadcastMusicIndex(math.random(1, #MusicUrls))
        end
    end

    SelectMapMusic()
    hook.Add("InitPostEntity", "gmm_woowzcore_unity_level0_select_music", SelectMapMusic)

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
        print("[GMM] [WC2] MUSIC SWITCHED TO [" .. tostring(NextIndex) .. "/" .. tostring(#MusicUrls) .. "]")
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

        local RawUrl = ResolveUrl(MusicUrls[ServerIndex])
        if not RawUrl or RawUrl == "" then return end

        sound.PlayURL(SafeUrlEncode(RawUrl), "noblock", function(Channel)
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

    net.Receive("gmm_wc2_sync_music", function()
        local NewIndex = net.ReadUInt(8)
        StartAmbientMusic(NewIndex)
    end)

    hook.Add("InitPostEntity", "gmm_woowzcore_unity_level0_ambient_init", function()
        StartAmbientMusic()
    end)

    timer.Create("gmm_woowzcore_unity_level0_ambient_loop", 2, 0, function()
        if not IsValid(LocalPlayer()) then return end
        StartAmbientMusic()
    end)
end

-- ----------------------------------------------------------------------

hook.Add("OnPlayerHitGround", "gmm_woowzcoreunitylevel0_nofalleffects", function(Ply)
    if IsValid(Ply) then
        Ply:ViewPunchReset()
    end

    return true
end)

if SERVER then
    hook.Add("GetFallDamage", "gmm_woowzcoreunitylevel0_nofalldamage", function()
        return 0
    end)
end

-- ----------------------------------------------------------------------

hook.Add("PlayerFootstep", "gmm_woowzcoreunitylevel0_mutefootsteps", function()
    return true
end)

hook.Add("EntityEmitSound", "gmm_woowzcoreunitylevel0_mutephysicsandsteps", function(Data)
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
    hook.Add("InitPostEntity", "gmm_woowzcoreunitylevel0_hidewatersplash", HideWaterParticles)

    hook.Add("OnEntityWaterLevelChanged", "gmm_woowzcoreunitylevel0_stopwaterparticles", function(Ent)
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
    hook.Add("StartCommand", "gmm_woowzcoreunitylevel0_flashlightcmd", function(Ply, Cmd)
        if Cmd:GetImpulse() == 100 then
            Cmd:SetImpulse(0)

            if IsValid(Ply) and Ply:Alive() then
                local NewState = not Ply:GetNW2Bool("gmm_WC2_Flashlight", false)
                Ply:SetNW2Bool("gmm_WC2_Flashlight", NewState)
            end
        end
    end)

    hook.Add("PlayerSwitchFlashlight", "gmm_woowzcoreunitylevel0_flashlighttoggle", function()
        return false
    end)

    hook.Add("PlayerDeath", "gmm_woowzcoreunitylevel0_flashlightdeath", function(Ply)
        if IsValid(Ply) then
            Ply:SetNW2Bool("gmm_WC2_Flashlight", false)
        end
    end)
end

if CLIENT then
    local FlashlightMat    = "effects/flashlight/soft"
    local FlashlightFOV    = 120
    local FlashlightFarZ   = 4000
    local FlashlightNearZ  = 18
    local FlashlightBright = 4.5
    local FlashlightSmooth = 10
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

    hook.Add("RenderScene", "gmm_woowzcoreunitylevel0_flashlightrender", function(ViewOrigin, ViewAngles)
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
    hook.Add("InitPostEntity", "gmm_woowzcoreunitylevel0_hideimpactdecals", HideImpactDecals)
end

-- ----------------------------------------------------------------------

if CLIENT then
    local SeedTestPos     = Vector(7771.7, 6507.4, 5895.5)
    local SeedTestAng     = Angle(0, 0, 90)
    local SeedTestScale   = 0.6
    local SeedTestW       = 600
    local SeedTestH       = 512
    local SeedTestIgnoreZ = false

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

    hook.Add("PostDrawTranslucentRenderables", "gmm_woowzcoreunitylevel0_renderseedtest", function(DrawingDepth, DrawingSkybox)
        if DrawingSkybox then return end

        DrawSeedWindow(SeedTestAng)
        DrawSeedWindow(Angle(SeedTestAng.p, SeedTestAng.y + 180, SeedTestAng.r))
    end)
end

-- ----------------------------------------------------------------------

hook.Add("SetupMove", "gmm_woowzcoreunitylevel0_autojump", function(Ply, Mv)
    if not IsValid(Ply) or not Ply:Alive() then return end
    if Ply:GetMoveType() ~= MOVETYPE_WALK or Ply:WaterLevel() >= 2 then return end

    if not Ply:IsOnGround() and bit.band(Mv:GetButtons(), IN_JUMP) ~= 0 then
        Mv:SetButtons(bit.band(Mv:GetButtons(), bit.bnot(IN_JUMP)))
    end
end)

-- ----------------------------------------------------------------------
-- ПРОВЕРКА ПРОХОЖДЕНИЯ CORE & AI ВЕРДИКТ БЛОКИРОВКИ
-- ----------------------------------------------------------------------

if GMM and GMM.Maps and GMM.Maps.WoowzCoreUnityLevel0 then
    local KickDelay      = 9
    local ReadyWait      = 15
    local WarningBgImage = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/woowzcore.png"
    local WarningSound   = "ambient/alarms/klaxon1.wav"
    local KickReason     = "[GMM || KERNEL] ДОСТУП ЗАПРЕЩЁН: ||ПРОЙДИТЕ ВСЕ ЗАДАНИЯ|| в вкладке CORE!"

    if SERVER then
        util.AddNetworkString("gmm_CoreLock_Ready")
        util.AddNetworkString("gmm_CoreLock_Denied")
        util.AddNetworkString("gmm_corelock_ai_verdict")

        hook.Add("PlayerInitialSpawn", "gmm_corelock_initspawn", function(Ply)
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

            -- Запрос AI-вердикта протокола безопасности при изгнании нарушителя
            if GMM ~= nil and GMM.AI ~= nil and GMM.AI.Ask ~= nil then
                local Prompt
                if GMM.AI.NewPrompt ~= nil then
                    local Builder = GMM.AI.NewPrompt()
                    Builder:SetSystem(
                            "Ты охранная подсистема протокола G0LU ядра Woowzcore. " ..
                                    "Сгенерируй 1 краткий, зловещий машинный приговор об изгнании субъекта без допуска. " ..
                                    "СТРОГОЕ ПРАВИЛО: Без знаков '?' и без мета-вставок, не больше 12 слов."
                    )
                    Builder:SetTask("Приговор об изгнании нарушителя " .. Ply:Nick())
                    Builder:SetTemperature(1.05)
                    Builder:SetMaxBytes(150)
                    Prompt = Builder
                else
                    Prompt = "Издай 1 краткий машинный приговор нарушителю ядра: " .. Ply:Nick()
                end

                pcall(function()
                    GMM.AI.Ask(Prompt, function(Success, Result)
                        if Success and Result and Result ~= "" and IsValid(Ply) then
                            local Verdict = Result
                            if GMM.AI.CleanResponse ~= nil then
                                Verdict = GMM.AI.CleanResponse(Verdict, {
                                    NoThink      = true,
                                    NoMarkdown   = true,
                                    NoPrefix     = true,
                                    NoSuffix     = true,
                                    NoQuotes     = true,
                                    MaxSentences = 1
                                })
                            end
                            if GMM.AI.StripAntiCacheTokens ~= nil then
                                Verdict = GMM.AI.StripAntiCacheTokens(Verdict)
                            end
                            Verdict = string.gsub(Verdict, "%?", ".")

                            net.Start("gmm_corelock_ai_verdict")
                            net.WriteString(Verdict)
                            net.Send(Ply)
                        end
                    end, false)
                end)
            end

            if game.SinglePlayer() or Ply:IsListenServerHost() then return end

            timer.Simple(KickDelay + 1, function()
                if IsValid(Ply) then
                    Ply:Kick(KickReason)
                end
            end)
        end)
    end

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
            if GMM and GMM.Func and GMM.Func.CoreCompleted then
                return GMM.Func.CoreCompleted()
            end
            return true
        end

        hook.Add("InitPostEntity", "gmm_corelock_ready_init", function()
            net.Start("gmm_CoreLock_Ready")
            net.WriteBool(IsCoreCompleted())
            net.SendToServer()
        end)

        net.Receive("gmm_corelock_ai_verdict", function()
            local DynamicLine = net.ReadString()
            if DynamicLine and DynamicLine ~= "" then
                WarningLines[#WarningLines + 1] = "[ПРИГОВОР ЯДРА]: " .. DynamicLine
            end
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

        hook.Add("DrawOverlay", "gmm_corelock_overlay", function()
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

                surface.SetDrawColor(5, 5, 8, 185)
                surface.DrawRect(0, 0, W, H)
            end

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

            surface.SetDrawColor(0, 0, 0, 90)
            for Y = 0, H, 3 do
                surface.DrawRect(0, Y, W, 1)
            end

            local BoxW = math.min(760, W - 60)
            local BoxH = 430
            local BoxX = math.floor((W - BoxW) * 0.5)
            local BoxY = math.floor((H - BoxH) * 0.5)

            if Burst then
                BoxX = BoxX + math.floor((Hash(Slot * 5.3) - 0.5) * 10)
            end

            surface.SetDrawColor(8, 8, 11, 235)
            surface.DrawRect(BoxX, BoxY, BoxW, BoxH)

            DrawFrame(BoxX, BoxY, BoxW, BoxH, ColorRed)

            surface.SetDrawColor(45, 8, 14, 220)
            surface.DrawRect(BoxX + 2, BoxY + 2, BoxW - 4, 32)

            draw.SimpleText("(KERNEL // SECURITY_PROTOCOL_0) JoinInfo:\"NoAccess\"", "gmm_Lock_Small", BoxX + 14, BoxY + 18, ColorBone, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            draw.SimpleText(ScrambleString(10), "gmm_Lock_Small", BoxX + BoxW - 14, BoxY + 18, ColorRed, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

            DrawGlitchText("ACCESS DENIED", "gmm_Lock_Huge", BoxX + BoxW * 0.5, BoxY + 76, ColorRed, Power, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            DrawGlitchText("TASKS NOT COMPLETED", "gmm_Lock_Big", BoxX + BoxW * 0.5, BoxY + 122, ColorBone, Power * 0.6, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

            surface.SetDrawColor(ColorRed)
            surface.DrawRect(BoxX + 40, BoxY + 148, BoxW - 80, 1)

            local StartY = BoxY + 168
            for i = 1, #WarningLines do
                local Line = WarningLines[i]
                if Line ~= "" then
                    local LineY = StartY + (i - 1) * 22
                    if Burst and Hash(Slot + i * 3.1) < 0.25 then
                        DrawGlitchText(Line, "gmm_Lock_Text", BoxX + BoxW * 0.5, LineY, ColorBone, 2.0, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                    else
                        draw.SimpleText(Line, "gmm_Lock_Text", BoxX + BoxW * 0.5, LineY, ColorBone, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                    end
                end
            end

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

            if Now >= NextBeepAt then
                NextBeepAt = Now + 1.0
                surface.PlaySound("buttons/blip1.wav")
            end
        end)
    end
end

-- ----------------------------------------------------------------------
-- МАТРИЦА МАТЕРИАЛОВ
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
        hook.Add("InitPostEntity", "gmm_woowzcoreunitylevel0_spawnmaterialgrid"  , SpawnMaterialGrid)
        hook.Add("PostCleanupMap", "gmm_woowzcoreunitylevel0_cleanupmaterialgrid", SpawnMaterialGrid)
    end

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

        hook.Add("PostDrawTranslucentRenderables", "gmm_woowzcoreunitylevel0_rendermaterialgrid", function(DrawingDepth, DrawingSkybox)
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

-- ----------------------------------------------------------------------
-- БЕСКОНЕЧНЫЕ ТАНЦУЮЩИЕ РЭГДОЛЛЫ
-- ----------------------------------------------------------------------

if SERVER then
    local DancerConfigs = {
        { Pos = Vector(6117, 6009, 3560), Ang = Angle(0, 90, 0) },
        { Pos = Vector(6065, 6005, 3545), Ang = Angle(0, 90, 0) }
    }

    local AnimModel      = "models/woowz11/other/anims.mdl"
    local AnimSequence   = "dance_hiphop"
    local PlaybackRate   = 1.0
    local RagdollModel   = "models/woowz11/player/woowzcore_player.mdl"
    local ControlMethod  = "shadow"
    local ActiveDancers  = {}

    local function ClearExistingDancers()
        for i = #ActiveDancers, 1, -1 do
            local Dancer = ActiveDancers[i]

            if IsValid(Dancer.Ragdoll) then
                Dancer.Ragdoll:Remove()
            end

            if IsValid(Dancer.Helper) then
                Dancer.Helper:Remove()
            end

            ActiveDancers[i] = nil
        end
    end

    local function SpawnSingleDancer(Config)
        local SpawnPos   = Config.Pos
        local SpawnAngle = Config.Ang

        local Helper = ents.Create("prop_dynamic")
        if not IsValid(Helper) then return nil end

        Helper:SetModel(AnimModel)
        Helper:SetPos(SpawnPos)
        Helper:SetAngles(SpawnAngle)
        Helper:Spawn()
        Helper:Activate()
        Helper:SetNotSolid(true)
        Helper:SetNoDraw(true)
        Helper:DrawShadow(false)

        local SeqIndex = Helper:LookupSequence(AnimSequence)
        if not SeqIndex or SeqIndex < 0 then
            Helper:Remove()
            return nil
        end

        Helper:ResetSequence(SeqIndex)
        Helper:SetCycle(0)
        Helper:SetPlaybackRate(0)

        local Duration = Helper:SequenceDuration(SeqIndex)
        if Duration <= 0 then
            Duration = 1.0
        end

        local Ragdoll = ents.Create("prop_ragdoll")
        if not IsValid(Ragdoll) then
            Helper:Remove()
            return nil
        end

        Ragdoll:SetModel(RagdollModel)
        Ragdoll:SetSkin(2)
        Ragdoll:SetPos(SpawnPos)
        Ragdoll:SetAngles(SpawnAngle)
        Ragdoll:Spawn()
        Ragdoll:Activate()

        Ragdoll.IsDancingRagdoll = true
        Ragdoll.PhysgunDisabled  = true
        Ragdoll.m_bAllowPhysgun  = false
        Ragdoll:SetCollisionGroup(COLLISION_GROUP_DEBRIS)

        local Map = {}
        local PhysBoneCount = Ragdoll:GetPhysicsObjectCount()

        for PhysIdx = 0, PhysBoneCount - 1 do
            local BoneIdx = Ragdoll:TranslatePhysBoneToBone(PhysIdx)

            if BoneIdx and BoneIdx >= 0 then
                local BoneName = Ragdoll:GetBoneName(BoneIdx)
                local HelperBone = Helper:LookupBone(BoneName)

                if HelperBone and HelperBone >= 0 then
                    Map[PhysIdx] = HelperBone
                end
            end

            local Phys = Ragdoll:GetPhysicsObjectNum(PhysIdx)
            if IsValid(Phys) then
                Phys:EnableGravity(false)
                Phys:Wake()
            end
        end

        return {
            Helper       = Helper,
            Ragdoll      = Ragdoll,
            BoneMap      = Map,
            AnimDuration = Duration,
            CurrentCycle = 0
        }
    end

    local function SpawnAllDancers()
        ClearExistingDancers()

        if not util.IsValidModel(AnimModel) or not util.IsValidModel(RagdollModel) then
            return
        end

        util.PrecacheModel(AnimModel)
        util.PrecacheModel(RagdollModel)

        for i = 1, #DancerConfigs do
            local DancerData = SpawnSingleDancer(DancerConfigs[i])
            if DancerData ~= nil then
                ActiveDancers[#ActiveDancers + 1] = DancerData
            end
        end
    end

    hook.Add("Think", "gmm_dancingragdoll_think", function()
        local DeltaTime = FrameTime()
        if DeltaTime <= 0 then return end

        for i = 1, #ActiveDancers do
            local Dancer  = ActiveDancers[i]
            local Helper  = Dancer.Helper
            local Ragdoll = Dancer.Ragdoll

            if IsValid(Helper) and IsValid(Ragdoll) then
                Dancer.CurrentCycle = (Dancer.CurrentCycle + DeltaTime * PlaybackRate / Dancer.AnimDuration) % 1.0
                Helper:SetCycle(Dancer.CurrentCycle)

                for PhysIdx, HelperBone in pairs(Dancer.BoneMap) do
                    local Phys = Ragdoll:GetPhysicsObjectNum(PhysIdx)

                    if IsValid(Phys) then
                        local TargetPos, TargetAng = Helper:GetBonePosition(HelperBone)

                        if TargetPos and TargetAng then
                            Phys:Wake()

                            if ControlMethod == "shadow" then
                                Phys:ComputeShadowControl({
                                    secondstoarrive  = 0.02,
                                    pos              = TargetPos,
                                    angle            = TargetAng,
                                    maxangular       = 8000,
                                    maxangulardamp   = 5000,
                                    maxspeed         = 100000,
                                    maxspeeddamp     = 10000,
                                    dampfactor       = 0.85,
                                    teleportdistance = 0,
                                    deltatime        = DeltaTime
                                })
                            else
                                Phys:EnableMotion(true)
                                Phys:SetPos(TargetPos)
                                Phys:SetAngles(TargetAng)
                                Phys:SetVelocity(Vector(0, 0, 0))
                                Phys:AddAngleVelocity(-Phys:GetAngleVelocity())
                            end
                        end
                    end
                end
            end
        end
    end)

    hook.Add("PhysgunPickup", "gmm_dancingragdoll_blockphysgun", function(Ply, Ent)
        if IsValid(Ent) and Ent.IsDancingRagdoll then
            return false
        end
    end)

    hook.Add("CanTool", "gmm_dancingragdoll_blocktool", function(Ply, Trace, Tool)
        if IsValid(Trace.Entity) and Trace.Entity.IsDancingRagdoll then
            return false
        end
    end)

    hook.Add("EntityTakeDamage", "gmm_dancingragdoll_blockdamage", function(Target, DamageInfo)
        if IsValid(Target) and Target.IsDancingRagdoll then
            DamageInfo:ScaleDamage(0)
            DamageInfo:SetDamage(0)
            return true
        end
    end)

    hook.Add("PostCleanupMap", "gmm_dancingragdoll_oncleanup", function()
        timer.Simple(0.1, function()
            SpawnAllDancers()
        end)
    end)

    hook.Add("InitPostEntity", "gmm_dancingragdoll_oninit", function()
        timer.Simple(1.0, function()
            SpawnAllDancers()
        end)
    end)

    timer.Simple(0.5, function()
        SpawnAllDancers()
    end)
end

-- ----------------------------------------------------------------------
-- ПРИНУДИТЕЛЬНАЯ МОДЕЛЬ ИГРОКА
-- ----------------------------------------------------------------------

if SERVER then
    local ForcedPlayerModel = "models/woowz11/player/woowzcore_player.mdl"

    util.PrecacheModel(ForcedPlayerModel)

    local EnforcePlayerModel = function(Ply)
        if not IsValid(Ply) then return end

        if Ply:GetModel() ~= ForcedPlayerModel then
            Ply:SetModel(ForcedPlayerModel)
            Ply:SetupHands()
        end
    end

    hook.Add("PlayerSetModel", "gmm_woowzcoreunitylevel0_playersetmodel", function(Ply)
        EnforcePlayerModel(Ply)
        return true
    end)

    hook.Add("PlayerSpawn", "gmm_woowzcoreunitylevel0_playerspawnmodel", function(Ply)
        EnforcePlayerModel(Ply)

        timer.Simple(0, function()
            EnforcePlayerModel(Ply)
        end)
    end)

    hook.Add("PostPlayerThink", "gmm_woowzcoreunitylevel0_lockmodelthink", function(Ply)
        if not IsValid(Ply) or not Ply:Alive() then return end

        if Ply:GetModel() ~= ForcedPlayerModel then
            EnforcePlayerModel(Ply)
        end
    end)

    local Players = player.GetAll()
    for i = 1, #Players do
        EnforcePlayerModel(Players[i])
    end
end

-- ----------------------------------------------------------------------
-- АВТОНОМНЫЙ ШЛЮЗОВОЙ ТЕРМИНАЛ ДОПУСКА (GMM & G0LU AI)
-- ----------------------------------------------------------------------

do
    local TriggerPos       = Vector(-3074, 3259, 3589)
    local TriggerRadius    = 500
    local MasterKey        = "_tH/t_FUCk1NG_W00wzC0Re_Pr0JECt_1_DoNT_TH1nK_ITLL_EVeR_C0Me_0UT._ITs_L1KE_1TS_cURSeD._P1EASE,_HeLP_ME_WITH_1T!_1_waNT_T0_RELEASE_1T,_BUT_SOMETH1NG_KEePS_GETTInG_IN_THe_WaY-1_D0Nt_EVEN_KN0W_WHaT_iT_iS._"
    local VerificationHint = "see GitHub repository///"
    local SaveFileName     = "gmm/terminal_access.txt"

    -- ----------------------------------------------------------------------
    -- СЕРВЕРНАЯ ЧАСТЬ: ЛИКВИДАЦИЯ И ОБРАБОТКА AI ЗАПРОСОВ ТЕРМИНАЛА
    -- ----------------------------------------------------------------------

    if SERVER then
        util.AddNetworkString("gmm_Term_SecurityOverload")
        util.AddNetworkString("gmm_term_ai_query")
        util.AddNetworkString("gmm_term_ai_response")

        net.Receive("gmm_Term_SecurityOverload", function(Len, Ply)
            if not IsValid(Ply) or not Ply:Alive() then return end

            if Ply:WorldSpaceCenter():DistToSqr(TriggerPos) > (800 * 800) then return end

            local ExplPos = Ply:WorldSpaceCenter()

            local Expl = ents.Create("env_explosion")
            if IsValid(Expl) then
                Expl:SetPos(ExplPos)
                Expl:SetOwner(Ply)
                Expl:SetKeyValue("iMagnitude", "350")
                Expl:SetKeyValue("iRadiusOverride", "250")
                Expl:Spawn()
                Expl:Activate()
                Expl:Fire("Explode", "", 0)
            end

            util.BlastDamage(Ply, Ply, ExplPos, 260, 600)

            if Ply:Alive() then
                Ply:Kill()
            end
        end)

        net.Receive("gmm_term_ai_query", function(Len, Ply)
            if not IsValid(Ply) or not Ply:Alive() then return end

            local QueryText = net.ReadString()
            local Attempts  = net.ReadUInt(8)

            if GMM ~= nil and GMM.AI ~= nil and GMM.AI.StripNonBMP ~= nil then
                QueryText = GMM.AI.StripNonBMP(QueryText)
            end

            local FallbackAnswers = {
                "[ G0LU: СБОЙ ДЕСКРИПТОРА // НЕВЕРНЫЙ КОД ДОСТУПА ]",
                "[ СИСТЕМА: ИДЕНТИФИКАТОР ОТВЕРГНУТ ЯДРОМ ]",
                "[ G0LU: ЗАФИКСИРОВАНА АНОМАЛИЯ ВВОДА // ДОСТУП ЗАПРЕЩЁН ]",
                "[ KERNEL: ДВЕРЬ №0 ТРЕБУЕТ ОРИГИНАЛЬНЫЙ КЛЮЧ УРОВНЯ 0 ]"
            }

            if GMM ~= nil and GMM.AI ~= nil and GMM.AI.Ask ~= nil then
                local PromptData
                if GMM.AI.NewPrompt ~= nil then
                    local Builder = GMM.AI.NewPrompt()
                    Builder:SetSystem(
                            "Ты — бортовой искусственный интеллект охранного терминала Ядра Уровня 0 (Протокол G0LU, Woowzcore Kernel). " ..
                                    "Стиль: холодный, древний, сбоящий русско-болгарский кибернетический терминал. " ..
                                    "Темы: Уровень 0, Дверь №0, изоляция био-субъекта, отказ дескриптора, повреждённые сектора памяти. " ..
                                    "СТРОГОЕ ПРАВИЛО: НИКАКИХ знаков вопроса '?'! Без кавычек, без 'Ты сказал'. " ..
                                    "Отвечай КРАТКО: 1 короткое машинное предложение до 14 слов."
                    )
                    Builder:SetTask("Субъект " .. Ply:Nick() .. " ввёл недопустимый код: \"" .. QueryText .. "\". Выдай краткий машинный вердикт отказа.")
                    Builder:SetFormat("1 короткая строка системного статуса без знаков '?'")
                    Builder:AddContext("Попытка", tostring(Attempts))
                    Builder:AddContext("Субъект", Ply:Nick())
                    Builder:AddContext("Локация", "Терминал Допуска Двери №0")
                    Builder:SetTemperature(1.10)
                    Builder:SetMaxBytes(180)
                    PromptData = Builder
                else
                    PromptData = "Терминал G0LU Уровня 0. Кратко отвергни ввод игрока '" .. QueryText .. "' в 1 предложение без знаков вопроса."
                end

                local CallOk = pcall(function()
                    GMM.AI.Ask(PromptData, function(Success, Result)
                        local FinalReply = ""
                        if Success and Result and Result ~= "" then
                            if GMM.AI.CleanResponse ~= nil then
                                FinalReply = GMM.AI.CleanResponse(Result, {
                                    NoThink      = true,
                                    NoMarkdown   = true,
                                    NoPrefix     = true,
                                    NoSuffix     = true,
                                    NoQuotes     = true,
                                    NoActions    = true,
                                    MaxSentences = 1
                                })
                            else
                                FinalReply = Result
                            end

                            if GMM.AI.StripAntiCacheTokens ~= nil then
                                FinalReply = GMM.AI.StripAntiCacheTokens(FinalReply)
                            end

                            FinalReply = string.gsub(FinalReply, "%?", ".")
                            FinalReply = string.Trim(FinalReply)
                        end

                        if FinalReply == "" then
                            FinalReply = FallbackAnswers[math.random(1, #FallbackAnswers)]
                        end

                        if IsValid(Ply) then
                            net.Start("gmm_term_ai_response")
                            net.WriteString(FinalReply)
                            net.Send(Ply)
                        end
                    end, false)
                end)

                if not CallOk and IsValid(Ply) then
                    net.Start("gmm_term_ai_response")
                    net.WriteString(FallbackAnswers[math.random(1, #FallbackAnswers)])
                    net.Send(Ply)
                end
            else
                net.Start("gmm_term_ai_response")
                net.WriteString(FallbackAnswers[math.random(1, #FallbackAnswers)])
                net.Send(Ply)
            end
        end)
    end

    -- ----------------------------------------------------------------------
    -- КЛИЕНТСКАЯ ЧАСТЬ: ИНТЕРФЕЙС, ПРОВЕРКА ПРОХОЖДЕНИЯ И ЧАТ
    -- ----------------------------------------------------------------------

    if CLIENT then
        local OpenDelay        = 0.5
        local TriggerRadiusSqr = TriggerRadius * TriggerRadius

        local SpamThreshold    = 0.5
        local MaxSpamStreak    = 3

        local LastFailedTime   = 0
        local RapidSpamStreak  = 0

        local IsPlayerInZone      = false
        local FailedAttempts      = 0
        local TerminalState       = "Normal" -- "Normal", "Wrong", "Processing", "Success", "Overload"
        local ShakeEndTime        = 0
        local StatusText          = ""

        local TerminalFrame       = nil
        local BackgroundCapture   = nil
        local PendingCallTimer    = "gmm_terminal_pendingactivationtimer"

        surface.CreateFont("gmm_Term_Title", {font = "Consolas", size = 18, weight = 700, antialias = true, extended = true})
        surface.CreateFont("gmm_Term_Text" , {font = "Consolas", size = 15, weight = 500, antialias = true, extended = true})
        surface.CreateFont("gmm_Term_Small", {font = "Consolas", size = 13, weight = 400, antialias = true, extended = true})
        surface.CreateFont("gmm_Term_Input", {font = "Consolas", size = 18, weight = 600, antialias = true, extended = true})
        surface.CreateFont("gmm_Term_Close", {font = "Arial"   , size = 16, weight = 700, antialias = true, extended = true})

        local ColorCyanNeon       = Color(0  , 230, 255, 255)
        local ColorCyanDim        = Color(0  , 160, 210, 180)
        local ColorNormalFill     = Color(8  , 18 , 30 , 245)
        local ColorWrongBorder    = Color(255, 55 , 65 , 255)
        local ColorWrongFill      = Color(32 , 10 , 16 , 245)
        local ColorSuccessBorder  = Color(40 , 255, 130, 255)
        local ColorSuccessFill    = Color(10 , 34 , 20 , 245)

        local ColorWhite          = Color(240, 250, 255, 255)
        local ColorDim            = Color(130, 165, 195, 255)
        local ColorRed            = Color(255, 75 , 85 , 255)
        local ColorGreen          = Color(80 , 255, 140, 255)
        local ColorYellow         = Color(255, 225, 50 , 255)

        local OnAccessGranted = function()
            file.Write(SaveFileName, "1")

            chat.AddText(ColorCyanNeon, "[ТЕРМИНАЛ] ", ColorWhite, "Dосtvпvt е оtклу'с'ен: i_will_never_see_it_again.bsp")

            print("[GMM] [TERMINAL] ACCESS GRANTED: STATUS SAVED")
        end

        local CloseTerminal = function()
            if IsValid(TerminalFrame) then
                TerminalFrame:Remove()
                TerminalFrame = nil
            end

            if IsValid(BackgroundCapture) then
                BackgroundCapture:Remove()
                BackgroundCapture = nil
            end

            gui.EnableScreenClicker(false)

            FailedAttempts   = 0
            RapidSpamStreak  = 0
            LastFailedTime   = 0
            TerminalState    = "Normal"
            StatusText       = ""
        end

        local TriggerDetonation = function()
            TerminalState = "Overload"
            surface.PlaySound("ambient/alarms/warningbell1.wav")

            CloseTerminal()

            net.Start("gmm_Term_SecurityOverload")
            net.SendToServer()
        end

        net.Receive("gmm_term_ai_response", function()
            local ResponseText = net.ReadString()
            if ResponseText and ResponseText ~= "" then
                StatusText = ResponseText
                TerminalState = "Wrong"
                surface.PlaySound("ambient/levels/labs/computer_tick.wav")
                chat.AddText(ColorCyanNeon, "[G0LU KERNEL] ", ColorRed, ResponseText)
            end
        end)

        local RegisterFailedAttempt = function(TargetEntry, CleanCode)
            local Now       = CurTime()
            local TimeDelta = Now - LastFailedTime
            LastFailedTime  = Now

            if TimeDelta < SpamThreshold then
                RapidSpamStreak = RapidSpamStreak + 1
            else
                RapidSpamStreak = 1
            end

            if RapidSpamStreak >= MaxSpamStreak then
                TriggerDetonation()
                return
            end

            TerminalState  = "Processing"
            FailedAttempts = FailedAttempts + 1
            ShakeEndTime   = Now + 0.4
            StatusText     = "[ G0LU_AI: АНАЛИЗ И ВЕРИФИКАЦИЯ ДЕСКРИПТОРА... ]"

            surface.PlaySound("buttons/button10.wav")

            net.Start("gmm_term_ai_query")
            net.WriteString(CleanCode)
            net.WriteUInt(FailedAttempts, 8)
            net.SendToServer()

            if IsValid(TargetEntry) then
                TargetEntry:SetText("")
                TargetEntry:RequestFocus()
            end
        end

        local VerifyCode = function(RawInput, TargetEntry)
            if TerminalState == "Success" or TerminalState == "Overload" or TerminalState == "Processing" then return end

            local CleanCode = string.Trim(RawInput or "")
            if CleanCode == "" then return end

            if CleanCode == MasterKey then
                TerminalState = "Success"
                StatusText    = "[ СИСTЕМА: DОСTVПVT Е ПРЕDОСTАВЕН ]"
                surface.PlaySound("buttons/bell1.wav")

                OnAccessGranted()

                timer.Simple(1.3, function()
                    CloseTerminal()
                end)
            else
                RegisterFailedAttempt(TargetEntry, CleanCode)
            end
        end

        local OpenTerminal = function()
            if IsValid(TerminalFrame) or IsValid(BackgroundCapture) then return end

            FailedAttempts   = 0
            RapidSpamStreak  = 0
            LastFailedTime   = 0
            TerminalState    = "Normal"
            StatusText       = ""

            local ScreenW = ScrW()
            local ScreenH = ScrH()

            BackgroundCapture = vgui.Create("DPanel")
            BackgroundCapture:SetSize(ScreenW, ScreenH)
            BackgroundCapture:SetPos(0, 0)
            BackgroundCapture:SetPaintBackground(false)
            BackgroundCapture.Paint = function() end

            BackgroundCapture.OnMousePressed = function(self, MouseCode)
                if MouseCode == MOUSE_LEFT then
                    CloseTerminal()
                end
            end

            local FrameW = 590
            local FrameH = 180
            local BaseX  = math.floor((ScreenW - FrameW) * 0.5)
            local BaseY  = ScreenH - FrameH - 130

            TerminalFrame = vgui.Create("DFrame")
            TerminalFrame:SetSize(FrameW, FrameH)
            TerminalFrame:SetPos(BaseX, BaseY)
            TerminalFrame:SetTitle("")
            TerminalFrame:ShowCloseButton(false)
            TerminalFrame:SetDraggable(false)
            TerminalFrame:MakePopup()

            TerminalFrame.Think = function(self)
                local OffsetX = 0
                local OffsetY = 0

                if CurTime() < ShakeEndTime then
                    local Progress = (ShakeEndTime - CurTime()) / 0.4
                    OffsetX = math.sin(CurTime() * 50) * 10 * Progress
                    OffsetY = math.cos(CurTime() * 45) * 3 * Progress
                end

                self:SetPos(BaseX + OffsetX, BaseY + OffsetY)
            end

            TerminalFrame.Paint = function(self, W, H)
                local BorderColor = ColorCyanNeon
                local FillColor   = ColorNormalFill

                if TerminalState == "Wrong" then
                    BorderColor = ColorWrongBorder
                    FillColor   = ColorWrongFill
                elseif TerminalState == "Success" then
                    BorderColor = ColorSuccessBorder
                    FillColor   = ColorSuccessFill
                elseif TerminalState == "Processing" then
                    local Pulse = math.abs(math.sin(RealTime() * 6))
                    BorderColor = Color(0, 200 + 55 * Pulse, 255)
                    FillColor   = Color(12, 24, 40, 245)
                end

                local GlowPulse = math.sin(RealTime() * 4) * 15
                surface.SetDrawColor(BorderColor.r, BorderColor.g, BorderColor.b, math.Clamp(25 + GlowPulse, 10, 50))
                surface.DrawOutlinedRect(-3, -3, W + 6, H + 6, 2)
                surface.SetDrawColor(BorderColor.r, BorderColor.g, BorderColor.b, math.Clamp(60 + GlowPulse, 25, 90))
                surface.DrawOutlinedRect(-1, -1, W + 2, H + 2, 1)

                draw.RoundedBox(4, 0, 0, W, H, BorderColor)
                draw.RoundedBox(3, 1, 1, W - 2, H - 2, FillColor)

                surface.SetDrawColor(BorderColor)
                surface.DrawRect(0        , 0        , 14, 3)
                surface.DrawRect(0        , 0        , 3 , 14)
                surface.DrawRect(W - 14   , 0        , 14, 3)
                surface.DrawRect(W - 3    , 0        , 3 , 14)
                surface.DrawRect(0        , H - 3    , 14, 3)
                surface.DrawRect(0        , H - 14   , 3 , 14)
                surface.DrawRect(W - 14   , H - 3    , 14, 3)
                surface.DrawRect(W - 3    , H - 14   , 3 , 14)

                surface.SetDrawColor(BorderColor.r, BorderColor.g, BorderColor.b, 100)
                surface.DrawLine(26, 40, W - 26, 40)

                draw.SimpleText("TЕРМИНАЛ ЗА DОСTVП | level ZЭR0", "gmm_Term_Title", 26, 16, ColorWhite, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
                draw.SimpleText("\"Вvвеdеtе лис'ния си иdенtив'икак'ионен номер, за dа dеакtивираtе проtокола.\"", "gmm_Term_Text", 26, 49, ColorDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

                if StatusText ~= "" then
                    local StatusColor = ColorGreen
                    if TerminalState == "Wrong" then
                        StatusColor = ColorRed
                    elseif TerminalState == "Processing" then
                        StatusColor = ColorYellow
                    end
                    draw.SimpleText(StatusText, "gmm_Term_Text", 26, 134, StatusColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
                else
                    draw.SimpleText("WAITING F0R VALUE INPUT...", "gmm_Term_Small", 26, 135, ColorCyanDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
                end

                if FailedAttempts >= 5 and TerminalState ~= "Success" then
                    draw.SimpleText(VerificationHint, "gmm_Term_Small", 26, 164, ColorYellow, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
                end
            end

            local CloseBtn = vgui.Create("DButton", TerminalFrame)
            CloseBtn:SetSize(28, 24)
            CloseBtn:SetPos(FrameW - 38, 10)
            CloseBtn:SetText("")

            CloseBtn.Paint = function(self, W, H)
                local IsHov   = self:IsHovered()
                local ColText = IsHov and ColorRed or ColorDim

                if IsHov then
                    draw.RoundedBox(3, 0, 0, W, H, Color(60, 15, 20, 220))
                    surface.SetDrawColor(ColorRed)
                    surface.DrawOutlinedRect(0, 0, W, H, 1)
                end

                draw.SimpleText("✕", "gmm_Term_Close", W * 0.5, H * 0.5 - 1, ColText, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end

            CloseBtn.DoClick = function()
                CloseTerminal()
            end

            local CodeEntry = vgui.Create("DTextEntry", TerminalFrame)
            CodeEntry:SetSize(380, 40)
            CodeEntry:SetPos(26, 78)
            CodeEntry:SetFont("gmm_Term_Input")
            CodeEntry:SetMouseInputEnabled(true)
            CodeEntry:SetKeyboardInputEnabled(true)
            CodeEntry:RequestFocus()

            CodeEntry.Paint = function(self, W, H)
                local BorderCol = self:HasFocus() and ColorCyanNeon or Color(30, 80, 120, 200)

                draw.RoundedBox(3, 0, 0, W, H, BorderCol)
                draw.RoundedBox(2, 1, 1, W - 2, H - 2, Color(12, 22, 36, 255))

                self:DrawTextEntryText(ColorWhite, ColorCyanNeon, ColorWhite)
            end

            CodeEntry.OnEnter = function(self)
                local Str = string.Trim(self:GetValue() or "")
                if Str ~= "" then
                    VerifyCode(Str, self)
                end
            end

            local SubmitBtn = vgui.Create("DButton", TerminalFrame)
            SubmitBtn:SetSize(145, 40)
            SubmitBtn:SetPos(FrameW - 145 - 26, 78)
            SubmitBtn:SetText("")

            SubmitBtn.Paint = function(self, W, H)
                local HasText = string.Trim(CodeEntry:GetValue() or "") ~= ""
                local IsHov   = self:IsHovered() and HasText

                local BtnFill = HasText and (IsHov and Color(0, 160, 220, 240) or Color(0, 100, 150, 200)) or Color(20, 40, 60, 140)
                local BtnGlow = HasText and (IsHov and ColorCyanNeon or Color(0, 190, 240, 200)) or Color(40, 70, 95, 120)
                local ColText = HasText and ColorWhite or Color(110, 130, 150, 160)

                draw.RoundedBox(3, 0, 0, W, H, BtnGlow)
                draw.RoundedBox(2, 1, 1, W - 2, H - 2, BtnFill)

                draw.SimpleText("↵", "gmm_Term_Title", W * 0.5, H * 0.5, ColText, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end

            SubmitBtn.DoClick = function()
                local Str = string.Trim(CodeEntry:GetValue() or "")
                if Str == "" then
                    CodeEntry:RequestFocus()
                    return
                end

                VerifyCode(Str, CodeEntry)
            end
        end

        hook.Add("CreateMove", "gmm_terminal_freezemovement", function(Cmd)
            if IsValid(TerminalFrame) then
                Cmd:ClearMovement()
                Cmd:ClearButtons()
            end
        end)

        timer.Create("gmm_terminal_proximitycheck", 0.15, 0, function()
            local Ply = LocalPlayer()
            if not IsValid(Ply) or not Ply:Alive() then return end

            if GMM.Func and GMM.Func.Level0Completed and GMM.Func.Level0Completed() then return end

            local PlyCenter = Ply:WorldSpaceCenter()
            local InZone    = PlyCenter:DistToSqr(TriggerPos) <= TriggerRadiusSqr

            if InZone then
                if not IsPlayerInZone then
                    IsPlayerInZone = true

                    timer.Create(PendingCallTimer, OpenDelay, 1, function()
                        local CurrentPly = LocalPlayer()
                        if not IsValid(CurrentPly) or not CurrentPly:Alive() then return end

                        if CurrentPly:WorldSpaceCenter():DistToSqr(TriggerPos) <= TriggerRadiusSqr then
                            OpenTerminal()
                        end
                    end)
                end
            else
                if IsPlayerInZone then
                    IsPlayerInZone = false
                    timer.Remove(PendingCallTimer)
                end
            end
        end)
    end
end