GMM_C.HUD = {}

local ActiveHUD  = 0
local NextUpdate = 0

-- ----------------------------------------------------------------------
-- Логика переключения интерфейса

GMM_C.HUD.Update = function()
    local ConVarHUD = GMM.ConVars.GetInt("hud")

    local Force = GMM.ConVars.GetBool("hud_force")
    
    if Force then
        ActiveHUD = ConVarHUD
    end

    if GMM.Maps.Goofy and math.random() > 0.9 then
        ActiveHUD = table.Random(GMM.Constant.HUD)
        return
    end
    
    if Force then return end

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
end

-- ----------------------------------------------------------------------
-- Хуки движка

hook.Add("Think", "gmm_HUD_Think", function()
    local CurrentTime = RealTime()

    if CurrentTime >= NextUpdate then
        NextUpdate = CurrentTime + 0.1
        GMM_C.HUD.Update()
    end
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