if SERVER then
    concommand.Add("gmm_nav_load", function(Player, CMD, Args)
        if IsValid(Player) and not Player:IsSuperAdmin() then return end

        local Distance = tonumber(Args[1]) or -1

        net.Start("gmm_RequestSyncNav")
        net.WriteFloat(Distance)
        net.Send(Player)
    end)

    util.AddNetworkString("gmm_CoreReset")
    concommand.Add("gmm_reset_core", function(Player, CMD, Args)
        if not IsValid(Player) then return end
        if not Player:IsSuperAdmin() then return end

        net.Start("gmm_CoreReset")
        net.Send(Player)
    end)

    concommand.Add("gmm_reset_verification", function(Ply)
        local SaveFileName = "gmm/golu_terminal_verdict.dat"

        if file.Exists(SaveFileName, "DATA") then
            file.Delete(SaveFileName, "DATA")
            PrintMessage(HUD_PRINTTALK, "[ТЕРМИНАЛ] Статус прохождения успешно аннулирован.")
            print("[GMM Terminal] Прогресс верификации сброшен.")
        else
            PrintMessage(HUD_PRINTTALK, "[ТЕРМИНАЛ] Терминал ещё не был пройден ранее.")
        end
    end)

    concommand.Add("gmm_reset_maze", function(Ply, Cmd, Args)
        local ExitPassFile = "gmm/golu_labyrinth_seal.dat"

        if IsValid(Ply) and not Ply:IsSuperAdmin() then return end
        if not file.Exists(ExitPassFile, "DATA") then
            print("[GMM] MAZE EXIT PASS NOT FOUND!")
            return
        end
        file.Delete(ExitPassFile)
        print("[GMM] MAZE EXIT PASS RESET!")
    end)

    concommand.Add("gmm_achievement_unlock", function(Player, Command, Arguments)
        if not IsValid(Player) or not Player:IsPlayer() then
            print("[GMM] THIS COMMAND MUST BE EXECUTED BY A PLAYER!")
            return
        end

        GMM.Achievements.Unlock(Player, "console_master")
    end)

    local function AutoCompleteReset(Cmd, ArgStr)
        ArgStr = string.Trim(ArgStr)
        if ArgStr == "" or string.sub("confirm", 1, #ArgStr) == string.lower(ArgStr) then
            return { Cmd .. " confirm" }
        end
        return {}
    end

    concommand.Add("gmm_reset_all", function(Player, Command, Arguments)
        if not IsValid(Player) or not Player:IsPlayer() then return end

        local Confirmation = string.lower(tostring(Arguments[1] or ""))
        if Confirmation ~= "confirm" then
            Player:ChatPrint("[GMM] Для подтверждения введите: gmm_reset_all confirm")
            return
        end
        
        Player:ConCommand("gmm_reset_verification")
        Player:ConCommand("gmm_reset_core")
        Player:ConCommand("gmm_reset_maze")
        Player:ConCommand("gmm_reset_anomalies")
        Player:ConCommand("gmm_reset_warning")
        Player:ConCommand("gmm_reset_achievements")

        Player:ChatPrint("[GMM] ВЕСЬ ВАШ ПРОГРЕСС И ДОСТИЖЕНИЯ ПОЛНОСТЬЮ СБРОШЕНЫ.")
    end)
end