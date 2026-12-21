GMM_C.HUD = {}

local ActiveHUD  = 0
GMM_C.HUD.Active = 0
local GoofyHUD   = 0
local GoofyNextAt = 0

-- ----------------------------------------------------------------------
-- Логика переключения интерфейса

local function ResolveActiveHUD()
    local ConVarHUD = GMM.ConVars.GetInt("hud")

    local Force = GMM.ConVars.GetBool("hud_force")
    
    if Force then
        ActiveHUD = ConVarHUD
    end

    if GMM.Maps.Goofy then
        local Now = RealTime()

        if Now >= GoofyNextAt then
            GoofyHUD = table.Random(GMM.Constant.HUD)
            GoofyNextAt = Now + math.Rand(0.035, 0.17)
        end

        ActiveHUD = GoofyHUD
        GMM_C.HUD.Active = GoofyHUD
        return
    end
    
    if Force then
        GMM_C.HUD.Active = ActiveHUD
        return
    end

    if GMM_C.Sigterm ~= nil and GMM_C.Sigterm.Active then
        ActiveHUD = GMM.Constant.HUD.SIGTERM
    elseif GMM.Maps.f5099cd then
        ActiveHUD = GMM.Constant.HUD.f5099cd
    elseif GMM.Maps.WoowzCoreUnityLevel0 then
        ActiveHUD = GMM.Constant.HUD.WoowzCoreUnity
    elseif GMM.Maps.WoowzCoreJava then
        ActiveHUD = GMM.Constant.HUD.WoowzCoreJava
    else
        ActiveHUD = ConVarHUD
    end

    GMM_C.HUD.Active = ActiveHUD
end

GMM_C.HUD.Update = ResolveActiveHUD

ResolveActiveHUD()

-- ----------------------------------------------------------------------
-- Хуки движка

hook.Add("Think", "gmm_HUD_Think", function()
    GMM_C.HUD.Update()
end)

hook.Add("HUDShouldDraw", "gmm_HUD_ShouldDraw", function(Name)
    if ActiveHUD == GMM.Constant.HUD.WoowzCoreUnity then
        if GMM.Hud.WoowzCoreUnity_ShouldDraw(Name) == false then
            return false
        end
    elseif ActiveHUD == GMM.Constant.HUD.SIGTERM then
        if GMM_C.GlitchHUDShouldDraw(Name) == false then
            return false
        end
    elseif ActiveHUD == GMM.Constant.HUD.GOLU then
        if GMM_C.GoluHUD.ShouldDraw(Name) == false then
            return false
        end
    elseif ActiveHUD == GMM.Constant.HUD.WoowzCoreJava then
        if GMM.Hud.WoowzCoreJava_ShouldDraw(Name) == false then
            return false
        end
    end
end)

hook.Add("DrawDeathNotice", "gmm_HUD_DrawDeathNotice", function()
    if ActiveHUD == GMM.Constant.HUD.WoowzCoreUnity then
        return GMM.Hud.WoowzCoreUnity_DrawDeathNotice()
    elseif ActiveHUD == GMM.Constant.HUD.WoowzCoreJava then
        return GMM.Hud.WoowzCoreJava_DrawDeathNotice()
    end
end)

hook.Add("HUDDrawTargetID", "gmm_HUD_HUDDrawTargetID", function()
    if ActiveHUD == GMM.Constant.HUD.WoowzCoreUnity then
        return GMM.Hud.WoowzCoreUnity_HUDDrawTargetID()
    elseif ActiveHUD == GMM.Constant.HUD.WoowzCoreJava then
        return GMM.Hud.WoowzCoreJava_HUDDrawTargetID()
    end

    local Player = LocalPlayer()
    if not IsValid(Player) then return end

    local Trace = Player:GetEyeTrace()
    if not Trace.Hit or not Trace.HitNonWorld then return end

    local Ent = Trace.Entity
    if not IsValid(Ent) or Ent:GetClass() ~= "gmm_stilllife" then return end
    if Ent.GetMimicIsPlayer == nil or not Ent:GetMimicIsPlayer() then return end

    -- Не показываем табличку «фейкового игрока» на всём прицеле:
    -- дальше MaxTargetDistance HUD исчезает, иначе видно её с другого конца карты.
    if Player:GetPos():DistToSqr(Ent:WorldSpaceCenter()) > (400 * 400) then return end

    local MimicNick = Ent.GetMimicVictimNick ~= nil and Ent:GetMimicVictimNick() or ""
    local Target = Ent.GetMimicTarget ~= nil and Ent:GetMimicTarget() or NULL

    if not isstring(MimicNick) or MimicNick == "" then
        if IsValid(Target) and Target:IsPlayer() then
            MimicNick = Target:Nick()
        elseif IsValid(Target) then
            MimicNick = Target:GetClass()
        else
            MimicNick = "Still Life"
        end
    end

    local TeamId = TEAM_UNASSIGNED
    if IsValid(Target) and Target:IsPlayer() then
        TeamId = Target:Team()
    end

    local EntMeta = FindMetaTable("Entity")
    if EntMeta == nil then return end

    local OldIsPlayer = EntMeta.IsPlayer
    local OldNick = EntMeta.Nick
    local OldTeam = EntMeta.Team

    EntMeta.IsPlayer = function(E)
        if E == Ent then return true end
        return OldIsPlayer(E)
    end
    EntMeta.Nick = function(E)
        if E == Ent then return MimicNick end
        if OldNick ~= nil then return OldNick(E) end
        return tostring(E)
    end
    EntMeta.Team = function(E)
        if E == Ent then return TeamId end
        if OldTeam ~= nil then return OldTeam(E) end
        return TEAM_UNASSIGNED
    end

    local Ok, Err = pcall(function()
        if GAMEMODE ~= nil and GAMEMODE.HUDDrawTargetID ~= nil then
            GAMEMODE:HUDDrawTargetID()
        end
    end)

    EntMeta.IsPlayer = OldIsPlayer
    EntMeta.Nick = OldNick
    EntMeta.Team = OldTeam

    if not Ok then
        print("[GMM] [STILLLIFE] TARGETID_DRAW_ERROR: " .. tostring(Err))
    end
end)

hook.Add("HUDPaint", "gmm_HUD_Paint", function()
    if ActiveHUD == GMM.Constant.HUD.f5099cd then
        GMM.DevBuild.UI.Render(ScrW(), ScrH())
    elseif ActiveHUD == GMM.Constant.HUD.WoowzCoreUnity then
        GMM.Hud.WoowzCoreUnity()
    elseif ActiveHUD == GMM.Constant.HUD.SIGTERM then
        GMM_C.DrawSigtermOverlay(ScrW(), ScrH(), RealTime())
    elseif ActiveHUD == GMM.Constant.HUD.GOLU then
        GMM_C.GoluHUD.Render(ScrW(), ScrH(), RealTime())
    elseif ActiveHUD == GMM.Constant.HUD.WoowzCoreJava then
        GMM.Hud.WoowzCoreJava()
    end
end)