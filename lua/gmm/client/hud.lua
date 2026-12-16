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