GMM_C.HUD = {}

local ActiveHUD  = 0
local NextUpdate = 0

-- ----------------------------------------------------------------------
-- Логика переключения интерфейса

GMM_C.HUD.Update = function()
    local ConVarHUD = GMM.ConVars.GetInt("hud")

    if ConVarHUD == GMM.Constant.HUD.Default then
        if GMM.Maps.Goofy and math.random() > 0.9 then
            ActiveHUD = table.Random(GMM.Constant.HUD)
            return
        end
        
        if GMM.Maps.f5099cd then
            ActiveHUD = GMM.Constant.HUD.f5099cd
        elseif GMM.Maps.WoowzCoreUnityLevel0 then
            ActiveHUD = GMM.Constant.HUD.WoowzCoreUnity
        else
            ActiveHUD = GMM.Constant.HUD.Default
        end

        return
    end
    
    if ConVarHUD == GMM.Constant.HUD.ForceDefault then
        ActiveHUD = GMM.Constant.HUD.Default
        return
    end
    
    ActiveHUD = ConVarHUD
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
    if ActiveHUD == GMM.Constant.HUD.Default then return end

    if ActiveHUD == GMM.Constant.HUD.f5099cd then

    elseif ActiveHUD == GMM.Constant.HUD.WoowzCoreUnity then
        if GMM.Hud.WoowzCoreUnity_ShouldDraw(Name) == false then
            return false
        end
    elseif ActiveHUD == GMM.Constant.HUD.SIGTERM then

    end
end)

hook.Add("DrawDeathNotice", "gmm_HUD_DrawDeathNotice", function()
    if ActiveHUD == GMM.Constant.HUD.Default then return end

    if ActiveHUD == GMM.Constant.HUD.f5099cd then

    elseif ActiveHUD == GMM.Constant.HUD.WoowzCoreUnity then
        return GMM.Hud.WoowzCoreUnity_DrawDeathNotice()
    elseif ActiveHUD == GMM.Constant.HUD.SIGTERM then

    end
end)

hook.Add("HUDPaint", "gmm_HUD_Paint", function()
    if ActiveHUD == GMM.Constant.HUD.f5099cd then

    elseif ActiveHUD == GMM.Constant.HUD.WoowzCoreUnity then
        GMM.Hud.WoowzCoreUnity()
    elseif ActiveHUD == GMM.Constant.HUD.SIGTERM then

    end
end)