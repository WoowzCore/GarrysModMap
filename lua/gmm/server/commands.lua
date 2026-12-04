concommand.Add("gmm_nav_load", function(Player, CMD, Args)
    if IsValid(Player) and not Player:IsSuperAdmin() then return end

    local Distance = tonumber(Args[1]) or -1

    net.Start("gmm_RequestSyncNav")
        net.WriteFloat(Distance)
    net.Send(Player)
end)

util.AddNetworkString("gmm_CoreReset")
concommand.Add("gmm_core_reset", function(Player, CMD, Args)
    if not IsValid(Player) then return end
    if not Player:IsSuperAdmin() then return end

    net.Start("gmm_CoreReset")
    net.Send(Player)
end)

concommand.Add("gmm_verification_reset", function(Ply)
    local SaveFileName = "gmm_terminal_access.txt"

    if file.Exists(SaveFileName, "DATA") then
        file.Delete(SaveFileName)
        PrintMessage(HUD_PRINTTALK, "[ТЕРМИНАЛ] Статус прохождения успешно аннулирован.")
        print("[GMM Terminal] Прогресс верификации сброшен.")
    else
        PrintMessage(HUD_PRINTTALK, "[ТЕРМИНАЛ] Терминал ещё не был пройден ранее.")
    end
end)