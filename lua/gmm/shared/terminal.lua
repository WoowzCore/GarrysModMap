--[[
	GOLU // L-KERNEL
	PATCH: MAP_CONSOLE
	INTENT: IN-WORLD 2.5D BLOODEYE CMD STYLE CONSOLE FOR DEFAULT MAP
	STATUS: OPTIMIZED
	SIGNATURE: L-KERNEL

	API:
	GMM.Console.Position / Angle / Scale / Width / Height / UseDistance / RenderDistance
	GMM.Console.Title / Prompt / MaxInput / MaxLines / MaxCommandHistory / DepthLayers / DepthStep
	GMM.Console.NoAccessMessage / NoAccessHint / AlwaysShowNoAccess / DebugForceLocked
GMM.Console.HasLevel0Access()
	GMM.Console.Button.TargetName / MatchClass
	GMM.Console.IsConsoleButton(Entity)
	GMM.Console.RegisterCommand(Name, Callback, Description, IsSecret)
	GMM.Console.SendOutput(Ply, Text, IsError)
	GMM.Console.Disk / Disk.Drive / Disk.Root / Disk.Label / Disk.Serial
	GMM.Console.NormalizeDiskPath(Path, BaseDir)
	GMM.Console.RegisterFolder(Path, BaseDir)
	GMM.Console.RegisterFile(Path, Content, BaseDir)
	GMM.Console.GetDiskFolder(Path, BaseDir)
	GMM.Console.GetDiskFile(Path, BaseDir)
]]

GMM = GMM or {}
GMM.Console = GMM.Console or {}

local Console = GMM.Console

-- ----------------------------------------------------------------------
-- КООРДИНАТЫ, ПОВОРОТ И РАЗМЕРЫ ОКОШКА
-- ----------------------------------------------------------------------

Console.Position       = Vector(2232.1, -280, -900)
Console.Angle          = Angle(0, 90, 90)
Console.Scale          = 0.15
Console.Width          = 855
Console.Height         = 590
Console.UseDistance    = 420
Console.RenderDistance = 3000
Console.DepthLayers    = 4
Console.DepthStep      = 1.5
Console.NoAccessMessage = "У ВАС НЕТ ПРАВ"
Console.NoAccessHint = "Запросите доступ у Woowzcore_Unity_Level_0"

Console.AlwaysShowNoAccess = false
Console.DebugForceLocked = false
Console.HostHasAccess = false
Console.Busy = false

Console.HasLevel0Access = function()
    if Console.DebugForceLocked then return false end
    if GMM_C ~= nil and GMM_C.Func ~= nil and GMM_C.Func.Level0Completed ~= nil then
        return GMM_C.Func.Level0Completed() == true
    end
    if GMM ~= nil and GMM.Func ~= nil and GMM.Func.Level0Completed ~= nil then
        return GMM.Func.Level0Completed() == true
    end
    return false
end

-- ----------------------------------------------------------------------
-- КНОПКА (СУЩЕСТВУЮЩИЙ FUNC_BUTTON В МИРЕ) ОТКРЫТИЯ ПОЛНОЭКРАННОЙ КОНСОЛИ
-- ----------------------------------------------------------------------

Console.Button = {
    TargetName = "BUTTON_TERMINAL",
    MatchClass = "func_button"
}

-- ----------------------------------------------------------------------
-- ТЕКСТ И ЛИМИТЫ
-- ----------------------------------------------------------------------

Console.Title              = "Командная строка"
Console.Prompt             = "W:\\Users\\GMM>"
Console.MaxInput           = 120
Console.MaxLines           = 300
Console.MaxCommandHistory  = 100

Console.Version = "BloodEye Systems [Version 10.0.19045.4291]"

-- ----------------------------------------------------------------------
-- ВИРТУАЛЬНЫЙ ДИСК W: (ТОЛЬКО ПРОСМОТР)
-- ----------------------------------------------------------------------

Console.Disk = {
    Drive = "W:",
    Root = "W:\\",
    Label = "BLOODEYSYSTEM",
    Serial = "1968-0A0D",
    DefaultCwd = "W:\\Users\\GMM",
    Folders = {},
    Files = {},
    Associations = {
        [".CMD"] = "cmdfile",
        [".TXT"] = "txtfile",
        [".LOG"] = "logfile",
        [".EXE"] = "exefile"
    },
    FileTypes = {
        ["CMDFILE"] = "cmdfile=\"%1\" %*",
        ["TXTFILE"] = "txtfile=notepad \"%1\"",
        ["LOGFILE"] = "logfile=notepad \"%1\"",
        ["EXEFILE"] = "exefile=\"%1\" %*"
    }
}

Console.Disk.Folders["W:\\"] = {
    Key = "W:\\",
    Path = "W:\\",
    Name = "W:"
}

local function JoinDiskPath(RawPath, BaseDir)
    local Path = string.gsub(tostring(RawPath or ""), "/", "\\")
    Path = string.Trim(Path)
    if Path == "" then
        Path = BaseDir or "W:\\"
    elseif string.lower(string.sub(Path, 1, 2)) ~= "w:" then
        local Base = BaseDir or "W:\\"
        if string.sub(Base, -1) ~= "\\" then Base = Base .. "\\" end
        if string.sub(Path, 1, 1) == "\\" then
            Path = "W:" .. Path
        else
            Path = Base .. Path
        end
    else
        Path = "W:" .. string.sub(Path, 3)
    end
    local Parts = {}
    for Part in string.gmatch(string.sub(Path, 3), "[^\\]+") do
        if Part == ".." then
            if #Parts > 0 then table.remove(Parts) end
        elseif Part ~= "." then
            Parts[#Parts + 1] = Part
        end
    end
    local Display = "W:\\"
    if #Parts > 0 then Display = "W:\\" .. table.concat(Parts, "\\") end
    return Display, string.upper(Display)
end

local function GetDiskParentKey(Key)
    if Key == "W:\\" then return nil end
    local Parent = string.match(Key, "^(.*)\\[^\\]+$")
    if Parent == nil or Parent == "" or Parent == "W:" then return "W:\\" end
    return Parent
end

local function GetDiskBaseDir(BaseDir)
    if BaseDir ~= nil and BaseDir ~= "" then
        local _, BaseKey = JoinDiskPath(BaseDir)
        return BaseKey
    end
    return "W:\\"
end

Console.NormalizeDiskPath = function(Path, BaseDir)
    local Display, Key = JoinDiskPath(Path, GetDiskBaseDir(BaseDir))
    return Key, Display
end

Console.RegisterFolder = function(Path, BaseDir)
    local Display, _ = JoinDiskPath(Path, GetDiskBaseDir(BaseDir))
    local Parts = {}
    for Part in string.gmatch(string.sub(Display, 3), "[^\\]+") do
        Parts[#Parts + 1] = Part
    end
    local ParentKey = "W:\\"
    local ParentPath = "W:\\"
    for i = 1, #Parts do
        local Part = Parts[i]
        local SegmentKey
        if ParentKey == "W:\\" then
            SegmentKey = "W:\\" .. string.upper(Part)
        else
            SegmentKey = ParentKey .. "\\" .. string.upper(Part)
        end
        local Existing = Console.Disk.Folders[SegmentKey]
        if Existing == nil then
            local NewPath
            if ParentKey == "W:\\" then
                NewPath = "W:\\" .. Part
            else
                NewPath = ParentPath .. "\\" .. Part
            end
            Existing = {
                Key = SegmentKey,
                Path = NewPath,
                Name = Part,
                ParentKey = ParentKey
            }
            Console.Disk.Folders[SegmentKey] = Existing
        end
        ParentKey = Existing.Key
        ParentPath = Existing.Path
    end
    return ParentKey
end

Console.RegisterFile = function(Path, Content, BaseDir)
    local Display, Key = JoinDiskPath(Path, GetDiskBaseDir(BaseDir))
    if Key == "W:\\" then return false end
    local Name = string.match(Display, "([^\\]+)$") or Display
    local ParentKey = GetDiskParentKey(Key)
    Console.RegisterFolder(ParentKey)
    local ParentEntry = Console.Disk.Folders[ParentKey]
    local ParentPath = ParentEntry and ParentEntry.Path or "W:\\"
    local FinalPath
    if ParentKey == "W:\\" then
        FinalPath = "W:\\" .. Name
    else
        FinalPath = ParentPath .. "\\" .. Name
    end
    Key = string.upper(FinalPath)
    local Text = ""
    if type(Content) == "table" then
        local Parts = {}
        for i = 1, #Content do
            Parts[i] = tostring(Content[i])
        end
        Text = table.concat(Parts, "\n")
    elseif Content ~= nil then
        Text = tostring(Content)
    end
    Console.Disk.Files[Key] = {
        Key = Key,
        Path = FinalPath,
        Name = Name,
        ParentKey = ParentKey,
        Content = Text,
        Size = #Text,
        Modified = "30.12.2026  00:00"
    }
    return Key
end

Console.GetDiskFolder = function(Path, BaseDir)
    local Key = Console.NormalizeDiskPath(Path, BaseDir)
    return Console.Disk.Folders[Key]
end

Console.GetDiskFile = function(Path, BaseDir)
    local Key = Console.NormalizeDiskPath(Path, BaseDir)
    return Console.Disk.Files[Key]
end

Console.RegisterFolder("W:\\SYSTEM")
Console.RegisterFolder("W:\\LOGS")
Console.RegisterFolder("W:\\USERS\\GMM")

Console.RegisterFile("W:\\SYSTEM\\README.TXT", {
    "BLOODEYE SYSTEMS // ТЕРМИНАЛ W:",
    "Виртуальный диск доступен только для чтения.",
    "Регистрация файлов: GMM.Console.RegisterFile(Path, Content).",
    "Регистрация папок: GMM.Console.RegisterFolder(Path).",
    "Любое изменение файлов и папок заблокировано."
})

Console.RegisterFile("W:\\SYSTEM\\VERSION.TXT", {
    Console.Version,
    "Ядро: GOLU // L-KERNEL",
    "Статус: OPTIMIZED"
})

Console.RegisterFile("W:\\SYSTEM\\COMMANDS.TXT", {
    "Введите HELP для списка команд.",
    "Команды только отображают данные виртуального диска W:.",
    "Изменение файлов и папок невозможно: недостаточно прав."
})

Console.RegisterFile("W:\\LOGS\\BOOT.LOG", {
    "[00:00:00] BLOODEYE SYSTEMS BOOT",
    "[00:00:01] VIRTUAL DISK W: MOUNTED READ-ONLY",
    "[00:00:02] CONSOLE TERMINAL READY",
    "[00:00:03] DOOR 0: WAITING"
})

Console.RegisterFile("W:\\USERS\\GMM\\NOTES.TXT", {
    "Заметки пользователя GMM:",
    "- Не пытайся изменить диск W: — прав всё равно нет.",
    "- Осмотрись командой DIR.",
    "- HELP покажет остальные команды."
})

Console.RegisterFile("W:\\USERS\\GMM\\DOOR0.TXT", {
    "Дверь №0 существует не в этом диске.",
    "Но она всё ещё смотрит."
})

-- ----------------------------------------------------------------------
-- РЕЕСТР КОМАНД
-- ----------------------------------------------------------------------

Console.Commands = {}

Console.RegisterCommand = function(Name, Callback, Description, IsSecret)
    Name = string.lower(string.Trim(tostring(Name or "")))
    if Name == "" or type(Callback) ~= "function" then return false end
    Console.Commands[Name] = {
        Callback = Callback,
        Description = tostring(Description or ""),
        Secret = IsSecret == true
    }
    return true
end

Console.IsConsoleButton = function(Ent)
    if not IsValid(Ent) then return false end
    local Btn = Console.Button
    if Ent:GetClass() ~= Btn.MatchClass then return false end
    return Ent:GetName() == Btn.TargetName
end

local ServerConsoleHistory = {}
local ServerAddConsoleLine
local ServerBroadcastConsoleLine
local ServerSession = {
    Occupant = nil
}

Console.SendOutput = function(Ply, Text, IsError, KindOverride)
    if not SERVER then return end
    local DefaultKind
    if type(IsError) == "string" then
        DefaultKind = IsError
        IsError = (IsError == "err")
    elseif KindOverride ~= nil then
        DefaultKind = tostring(KindOverride)
    else
        DefaultKind = IsError == true and "err" or "out"
    end

    local Segments = {}
    if type(Text) == "table" then
        for i = 1, #Text do
            local Item = Text[i]
            if type(Item) == "table" then
                local LineText = Item.Text
                if LineText == nil then LineText = Item[1] end
                local LineKind = Item.Kind or Item[2] or DefaultKind
                Segments[#Segments + 1] = {Text = tostring(LineText or ""), Kind = tostring(LineKind)}
            else
                Segments[#Segments + 1] = {Text = tostring(Item), Kind = DefaultKind}
            end
        end
        if #Segments == 0 then
            Segments[1] = {Text = "", Kind = DefaultKind}
        end
    else
        Segments[1] = {Text = (Text ~= nil) and tostring(Text) or "", Kind = DefaultKind}
    end
    if IsError and #Segments == 1 and Segments[1].Text == "" then
        Segments[1].Text = "ERROR: COMMAND FAILED."
    end

    for i = 1, #Segments do
        if ServerAddConsoleLine ~= nil then
            ServerAddConsoleLine(Segments[i].Text, Segments[i].Kind)
        end
    end

    net.Start("gmm_console_result")
    net.WriteUInt(#Segments, 16)
    for i = 1, #Segments do
        net.WriteString(Segments[i].Text)
        net.WriteString(Segments[i].Kind)
    end
    net.Broadcast()
end

if SERVER then
    ServerAddConsoleLine = function(Text, Kind)
        Text = tostring(Text or "")
        Kind = Kind or "out"
        ServerConsoleHistory[#ServerConsoleHistory + 1] = {Text = Text, Kind = Kind}
        local Excess = #ServerConsoleHistory - Console.MaxLines
        if Excess > 0 then
            for i = #ServerConsoleHistory, 1, -1 do
                if i <= Excess then
                    table.remove(ServerConsoleHistory, 1)
                end
            end
        end
    end

    ServerBroadcastConsoleLine = function(Text, Kind)
        ServerAddConsoleLine(Text, Kind)
        net.Start("gmm_console_line")
        net.WriteString(tostring(Kind or "out"))
        net.WriteString(tostring(Text or ""))
        net.Broadcast()
    end

    local function BroadcastLockState()
        if player == nil or player.GetAll == nil then return end
        local Occupant = ServerSession.Occupant
        local Players = player.GetAll()
        for i = 1, #Players do
            local Target = Players[i]
            if IsValid(Target) then
                net.Start("gmm_console_locked")
                net.WriteBool(Occupant ~= nil and Occupant ~= Target)
                net.Send(Target)
            end
        end
    end

    local function SetConsoleOccupant(NewOccupant)
        if not IsValid(NewOccupant) then NewOccupant = nil end
        local Old = ServerSession.Occupant
        if Old == NewOccupant then return end
        ServerSession.Occupant = NewOccupant
        if Old ~= nil and IsValid(Old) and Old ~= NewOccupant then
            net.Start("gmm_console_force_close")
            net.Send(Old)
        end
        BroadcastLockState()
    end

    local function IsOccupantAvailable(Occupant)
        if not IsValid(Occupant) then return false end
        if not Occupant:Alive() then return false end
        if Occupant:EyePos():DistToSqr(Console.Position) > Console.UseDistance * Console.UseDistance then
            return false
        end
        return true
    end

    local function IsConsoleHost(Ply)
        if not IsValid(Ply) then return false end
        if Ply.IsListenServerHost ~= nil then
            return Ply:IsListenServerHost() == true
        end
        return false
    end

    local function FindConsoleHostPlayer()
        if player == nil or player.GetAll == nil then return nil end
        local Players = player.GetAll()
        for i = 1, #Players do
            local Target = Players[i]
            if IsConsoleHost(Target) then return Target end
        end
        return nil
    end

    local function ResolveHostAccess()
        if FindConsoleHostPlayer() == nil then return false end
        return Console.HasLevel0Access() == true
    end

    local function SendConsoleSync(Ply)
        if not IsValid(Ply) then return end
        local Count = #ServerConsoleHistory
        net.Start("gmm_console_sync")
        net.WriteUInt(Count, 16)
        for i = 1, Count do
            local Line = ServerConsoleHistory[i]
            net.WriteString(Line.Kind)
            net.WriteString(Line.Text)
        end
        net.Send(Ply)
        net.Start("gmm_console_locked")
        net.WriteBool(ServerSession.Occupant ~= nil and ServerSession.Occupant ~= Ply)
        net.Send(Ply)
        net.Start("gmm_console_prompt")
        net.WriteString(Console.Prompt)
        net.Send(Ply)
        net.Start("gmm_console_host_access")
        net.WriteBool(ResolveHostAccess())
        net.Send(Ply)
        net.Start("gmm_console_busy")
        net.WriteBool(Console.Busy == true)
        net.Send(Ply)
        net.Start("gmm_console_title")
        net.WriteString(Console.Title)
        net.Send(Ply)
    end

    ServerAddConsoleLine(Console.Version, "sys")
    ServerAddConsoleLine("(c) Корпорация Блудай (BloodEye Corporation). Все права защищены.", "sys")
    ServerAddConsoleLine("", "sys")

    util.AddNetworkString("gmm_console_execute")
    util.AddNetworkString("gmm_console_result")
    util.AddNetworkString("gmm_console_line")
    util.AddNetworkString("gmm_console_open")
    util.AddNetworkString("gmm_console_close")
    util.AddNetworkString("gmm_console_locked")
    util.AddNetworkString("gmm_console_clear")
    util.AddNetworkString("gmm_console_sync")
    util.AddNetworkString("gmm_console_acquire")
    util.AddNetworkString("gmm_console_inline_open")
    util.AddNetworkString("gmm_console_force_close")
    util.AddNetworkString("gmm_console_prompt")
    util.AddNetworkString("gmm_console_host_access")
    util.AddNetworkString("gmm_console_busy")
    util.AddNetworkString("gmm_console_title")
    util.AddNetworkString("gmm_console_restart")

    local LastHostAccess = nil
    local function BroadcastHostAccess(Force)
        local Access = ResolveHostAccess()
        if Force ~= true and LastHostAccess == Access then return end
        LastHostAccess = Access
        Console.HostHasAccess = Access
        net.Start("gmm_console_host_access")
        net.WriteBool(Access)
        net.Broadcast()
    end

    local function SetConsoleBusy(Busy)
        Busy = Busy == true
        if Console.Busy == Busy then return end
        Console.Busy = Busy
        net.Start("gmm_console_busy")
        net.WriteBool(Busy)
        net.Broadcast()
    end

    BroadcastHostAccess(true)
    timer.Create("gmm_console_host_access_sync", 0.5, 0, function()
        BroadcastHostAccess(false)
    end)

    local function ShowNoAccessMessage(Ply)
        if not IsValid(Ply) then return end
        if ents ~= nil and ents.Create ~= nil then
            local TextEnt = ents.Create("game_text")
            if IsValid(TextEnt) then
                TextEnt:SetKeyValue("message", Console.NoAccessMessage)
                TextEnt:SetKeyValue("x", "-1")
                TextEnt:SetKeyValue("y", "-1")
                TextEnt:SetKeyValue("color", "255 255 255")
                TextEnt:SetKeyValue("effect", "2")
                TextEnt:SetKeyValue("fadein", "0.1")
                TextEnt:SetKeyValue("fadeout", "1")
                TextEnt:SetKeyValue("holdtime", "4")
                TextEnt:SetKeyValue("spawnflags", "1")
                TextEnt:Spawn()
                TextEnt:Fire("Display")
                timer.Simple(6, function()
                    if IsValid(TextEnt) then TextEnt:Remove() end
                end)
                return
            end
        end
        if Ply.PrintMessage ~= nil then
            Ply:PrintMessage(HUD_PRINTCENTER or 4, Console.NoAccessMessage)
        end
    end

    local function CanOpenConsole(Ply)
        if not IsValid(Ply) then return false end
        if Console.AlwaysShowNoAccess then
            ShowNoAccessMessage(Ply)
            return false
        end
        if not Console.HasLevel0Access() then
            ShowNoAccessMessage(Ply)
            return false
        end
        if not IsConsoleHost(Ply) then
            ShowNoAccessMessage(Ply)
            return false
        end
        return true
    end

    hook.Add("PlayerUse", "gmm_console_button", function(Ply, Ent)
        if not IsValid(Ply) then return end
        if not Console.IsConsoleButton(Ent) then return end
        if not CanOpenConsole(Ply) then return end
        local Occupant = ServerSession.Occupant
        if Occupant ~= nil and Occupant ~= Ply then
            if IsOccupantAvailable(Occupant) then return end
            SetConsoleOccupant(nil)
        end
        if not IsOccupantAvailable(Ply) then return end
        SetConsoleOccupant(Ply)
        net.Start("gmm_console_open")
        net.Send(Ply)
    end)

    net.Receive("gmm_console_acquire", function(_, Ply)
        if not IsValid(Ply) then return end
        if not CanOpenConsole(Ply) then return end
        local Occupant = ServerSession.Occupant
        if Occupant ~= nil and Occupant ~= Ply then
            if IsOccupantAvailable(Occupant) then return end
            SetConsoleOccupant(nil)
        end
        if not IsOccupantAvailable(Ply) then return end
        SetConsoleOccupant(Ply)
        net.Start("gmm_console_inline_open")
        net.Send(Ply)
    end)

    net.Receive("gmm_console_close", function(_, Ply)
        if not IsValid(Ply) then return end
        if ServerSession.Occupant == Ply then
            SetConsoleOccupant(nil)
        end
    end)

    net.Receive("gmm_console_clear", function(_, Ply)
        if not IsValid(Ply) then return end
        ServerConsoleHistory = {}
        net.Start("gmm_console_clear")
        net.Broadcast()
    end)

    hook.Add("PlayerDeath", "gmm_console_session_death", function(Ply)
        if ServerSession.Occupant == Ply then
            SetConsoleOccupant(nil)
        end
    end)

    hook.Add("PlayerDisconnect", "gmm_console_session_disconnect", function(Ply)
        if ServerSession.Occupant == Ply then
            SetConsoleOccupant(nil)
        end
    end)

    hook.Add("PlayerInitialSpawn", "gmm_console_session_spawn", function(Ply)
        timer.Simple(0, function()
            SendConsoleSync(Ply)
        end)
    end)

    hook.Add("Think", "gmm_console_session_check", function()
        local Occupant = ServerSession.Occupant
        if Occupant == nil then return end
        if not IsOccupantAvailable(Occupant) then
            SetConsoleOccupant(nil)
        end
    end)

    local function CreateCommandPrint(Ply, DefaultKind)
        return function(...)
            local Count = select("#", ...)
            local Parts = {}
            for i = 1, Count do
                Parts[i] = tostring(select(i, ...))
            end
            Console.SendOutput(Ply, table.concat(Parts, "\t"), false, DefaultKind)
        end
    end

    local LastConsoleCommand = nil
    local ServerCommandGeneration = 0

    local function ExecuteConsoleCommand(Ply, Raw, Wait)
        Raw = string.Trim(tostring(Raw or ""))
        if Raw == "" then return false end
        ServerBroadcastConsoleLine(Console.Prompt .. " " .. Raw, "cmd")

        local CommandName, Rest = string.match(Raw, "^(%S+)%s*(.*)$")
        CommandName = string.lower(CommandName or "")
        Rest = Rest or ""
        local Args = {}
        for Arg in string.gmatch(Rest, "%S+") do
            Args[#Args + 1] = Arg
        end

        local Registered = Console.Commands[CommandName]
        if Registered == nil then
            Console.SendOutput(Ply, "ERROR: '" .. CommandName .. "' is not recognized as an internal or external command.", true)
            return false
        end
        if CommandName ~= "repeatlast" then
            LastConsoleCommand = Raw
        end

        local Ok, Result = pcall(Registered.Callback, Ply, Args, Rest, Raw)
        if not Ok then
            Console.SendOutput(Ply, "ERROR: COMMAND FAILED.", true)
            return false
        end

        if type(Result) == "function" then
            local FunctionResult = Result(Args, Wait)
            if FunctionResult == false then
                Console.SendOutput(Ply, "ERROR: COMMAND FAILED.", true)
                return false
            elseif FunctionResult ~= nil and FunctionResult ~= true then
                Console.SendOutput(Ply, FunctionResult, false)
            end
            return true
        end
        if Result ~= nil then
            Console.SendOutput(Ply, Result, false)
        end
        return true
    end

    local function RunDeferredCommand(Ply, Func, Args, DefaultKind)
        DefaultKind = DefaultKind or "out"
        local CommandPrint = CreateCommandPrint(Ply, DefaultKind)
        local Generation = ServerCommandGeneration
        local Co = coroutine.create(Func)
        local function Wait(Seconds)
            local Delay = tonumber(Seconds) or 0
            if Delay < 0 then Delay = 0 end
            coroutine.yield(Delay)
        end

        local function Resume(...)
            if Generation ~= ServerCommandGeneration then return end
            local PreviousPrint = print
            print = CommandPrint
            local Ok, Result = coroutine.resume(Co, ...)
            print = PreviousPrint
            if not Ok then
                Console.SendOutput(Ply, "ERROR: COMMAND FAILED.", true)
                SetConsoleBusy(false)
                return
            end

            if coroutine.status(Co) == "dead" then
                if Result == false then
                    Console.SendOutput(Ply, "ERROR: COMMAND FAILED.", true)
                elseif Result ~= nil and Result ~= true then
                    Console.SendOutput(Ply, Result, false, DefaultKind)
                end
                SetConsoleBusy(false)
                return
            end

            local Delay = tonumber(Result) or 0
            if Delay < 0 then Delay = 0 end
            timer.Simple(Delay, function()
                Resume()
            end)
        end

        SetConsoleBusy(true)
        Resume(Args, Wait)
    end

    net.Receive("gmm_console_execute", function(_, Ply)
        if not IsValid(Ply) then return end
        if not IsConsoleHost(Ply) then return end
        if not Console.HasLevel0Access() then return end
        local Raw = net.ReadString()
        if type(Raw) ~= "string" then return end
        Raw = string.Trim(Raw)
        if Raw == "" or #Raw > 256 then return end
        if Console.Busy then return end

        RunDeferredCommand(Ply, function(Args, Wait)
            ExecuteConsoleCommand(Ply, Raw, Wait)
            return true
        end, {}, "out")
    end)

-- ----------------------------------------------------------------------
-- БАЗОВЫЕ КОМАНДЫ КОНСОЛИ
-- ----------------------------------------------------------------------

    local function CollectHelpEntries(IncludeSecret)
        local Entries = {}
        for CmdName, Info in pairs(Console.Commands) do
            if IncludeSecret == true or not Info.Secret then
                Entries[#Entries + 1] = {
                    Name = string.upper(CmdName),
                    Description = Info.Description,
                    Secret = Info.Secret == true
                }
            end
        end
        table.sort(Entries, function(A, B) return A.Name < B.Name end)
        return Entries
    end

    local function BuildHelpOutput(ArgName, IncludeSecret)
        local Entries = CollectHelpEntries(IncludeSecret == true)
        if ArgName ~= nil and ArgName ~= "" then
            local Key = string.upper(ArgName)
            for i = 1, #Entries do
                if Entries[i].Name == Key then
                    local Line = Entries[i].Name .. " - " .. Entries[i].Description
                    if Entries[i].Secret then
                        return { { Text = Line, Kind = "secret" } }
                    end
                    return Line
                end
            end
            return "Данная команда не поддерживается программой HELP."
        end

        local Column = 15
        for i = 1, #Entries do
            local NameLen = #Entries[i].Name
            if NameLen + 2 > Column then Column = NameLen + 2 end
        end

        local Result = {}
        Result[#Result + 1] = {
            Text = "Для получения сведений об определенной команде наберите HELP <имя команды>",
            Kind = "out"
        }
        if not IncludeSecret then
            Result[#Result + 1] = {
                Text = "Часть команд скрыта от глаз пользователя, узнайте полный список у автора системы.",
                Kind = "out"
            }
        end

        local NormalEntries = {}
        local SecretEntries = {}
        for i = 1, #Entries do
            local Entry = Entries[i]
            local Name = Entry.Name
            if #Name < Column then
                Name = Name .. string.rep(" ", Column - #Name)
            end
            local Line = {
                Text = Name .. Entry.Description,
                Kind = Entry.Secret and "secret" or "out"
            }
            if Entry.Secret then
                SecretEntries[#SecretEntries + 1] = Line
            else
                NormalEntries[#NormalEntries + 1] = Line
            end
        end

        for i = 1, #NormalEntries do
            Result[#Result + 1] = NormalEntries[i]
        end
        if IncludeSecret == true and #SecretEntries > 0 then
            Result[#Result + 1] = { Text = "", Kind = "out" }
            Result[#Result + 1] = { Text = "NOT_DOCUMENTED:", Kind = "secret" }
            for i = 1, #SecretEntries do
                Result[#Result + 1] = SecretEntries[i]
            end
        end
        return Result
    end

    local function SendHelpOutput(Ply, ArgName, IncludeSecret, Wait)
        local Output = BuildHelpOutput(ArgName, IncludeSecret)
        if type(Output) ~= "table" then
            Console.SendOutput(Ply, Output, false)
            return
        end
        for i = 1, #Output do
            Console.SendOutput(Ply, { Output[i] }, false)
            if Wait ~= nil and i < #Output then
                Wait(0.01)
            end
        end
    end

    local ServerCwd = Console.Disk.DefaultCwd
    local DefaultConsoleTitle = Console.Title

    local function GetServerCwd()
        local Key = Console.NormalizeDiskPath(ServerCwd)
        if Console.Disk.Folders[Key] == nil then
            ServerCwd = Console.Disk.DefaultCwd
        end
        return ServerCwd
    end

    local function UpdateConsolePrompt(Dir)
        Console.Prompt = tostring(Dir) .. ">"
        net.Start("gmm_console_prompt")
        net.WriteString(Console.Prompt)
        net.Broadcast()
    end

    local function UpdateConsoleTitle(Title)
        Console.Title = tostring(Title or "")
        net.Start("gmm_console_title")
        net.WriteString(Console.Title)
        net.Broadcast()
    end

    net.Receive("gmm_console_restart", function(_, Ply)
        if not IsValid(Ply) then return end
        if not IsConsoleHost(Ply) then return end
        if not Console.HasLevel0Access() then return end
        ServerCommandGeneration = ServerCommandGeneration + 1
        ServerCwd = Console.Disk.DefaultCwd
        LastConsoleCommand = nil
        ServerConsoleHistory = {}
        ServerAddConsoleLine(Console.Version, "sys")
        ServerAddConsoleLine("(c) Корпорация Блудай (BloodEye Corporation). Все права защищены.", "sys")
        ServerAddConsoleLine("", "sys")
        net.Start("gmm_console_sync")
        net.WriteUInt(#ServerConsoleHistory, 16)
        for i = 1, #ServerConsoleHistory do
            local Line = ServerConsoleHistory[i]
            net.WriteString(Line.Kind)
            net.WriteString(Line.Text)
        end
        net.Broadcast()
        UpdateConsolePrompt(ServerCwd)
        UpdateConsoleTitle(DefaultConsoleTitle)
        SetConsoleBusy(false)
    end)

    local function DenyChange()
        return "Отказано в доступе: недостаточно прав."
    end

    local function GetDiskChildren(FolderKey)
        local Folders = {}
        local Files = {}
        for Key, Folder in pairs(Console.Disk.Folders) do
            if Key ~= "W:\\" and GetDiskParentKey(Key) == FolderKey then
                Folders[#Folders + 1] = Folder
            end
        end
        for _, File in pairs(Console.Disk.Files) do
            if File.ParentKey == FolderKey then
                Files[#Files + 1] = File
            end
        end
        table.sort(Folders, function(A, B) return string.lower(A.Name) < string.lower(B.Name) end)
        table.sort(Files, function(A, B) return string.lower(A.Name) < string.lower(B.Name) end)
        return Folders, Files
    end

    local function ReadDiskFile(Rest, Cwd)
        if Rest == nil then return nil end
        local Clean = string.Trim(Rest)
        if Clean == "" then return nil end
        Clean = string.gsub(Clean, "^\"(.*)\"$", "%1")
        local Key = Console.NormalizeDiskPath(Clean, Cwd)
        return Console.Disk.Files[Key]
    end

    local function ChangeDirectory(Rest)
        local Cwd = GetServerCwd()
        local Clean = string.Trim(tostring(Rest or ""))
        if Clean == "" then return Cwd end
        local Key = Console.NormalizeDiskPath(Clean, Cwd)
        local Folder = Console.Disk.Folders[Key]
        if Folder == nil then
            return "Системе не удается найти указанный путь."
        end
        ServerCwd = Folder.Path
        UpdateConsolePrompt(ServerCwd)
        return ServerCwd
    end

    local function BuildTreeLines(FolderKey, Prefix, Target)
        local Folders, Files = GetDiskChildren(FolderKey)
        local Entries = {}
        for i = 1, #Folders do
            Entries[#Entries + 1] = {IsFolder = true, Name = Folders[i].Name, Key = Folders[i].Key}
        end
        for i = 1, #Files do
            Entries[#Entries + 1] = {IsFolder = false, Name = Files[i].Name}
        end
        for i = 1, #Entries do
            local Entry = Entries[i]
            local IsLast = i == #Entries
            local Branch = IsLast and "└───" or "├───"
            Target[#Target + 1] = Prefix .. Branch .. Entry.Name
            if Entry.IsFolder then
                BuildTreeLines(Entry.Key, Prefix .. (IsLast and "    " or "│   "), Target)
            end
        end
    end

    local function SearchDiskFiles(Pattern, TargetPath, Cwd)
        if Pattern == nil or Pattern == "" then return "Синтаксис команды неверен." end
        Pattern = string.gsub(Pattern, "^\"(.*)\"$", "%1")
        local LowerPattern = string.lower(Pattern)
        local TargetFile = nil
        if TargetPath ~= nil and string.Trim(TargetPath) ~= "" then
            TargetFile = ReadDiskFile(TargetPath, Cwd)
            if TargetFile == nil then return "Файл не найден." end
        end
        local Matches = {}
        local function ScanFile(File)
            local LineNum = 0
            for Line in string.gmatch(tostring(File.Content) .. "\n", "([^\n]*)\n") do
                LineNum = LineNum + 1
                if string.find(string.lower(Line), LowerPattern, 1, true) then
                    Matches[#Matches + 1] = File.Path .. "(" .. LineNum .. "): " .. Line
                end
            end
        end
        if TargetFile ~= nil then
            ScanFile(TargetFile)
        else
            local List = {}
            for _, File in pairs(Console.Disk.Files) do List[#List + 1] = File end
            table.sort(List, function(A, B) return A.Key < B.Key end)
            for i = 1, #List do ScanFile(List[i]) end
        end
        if #Matches == 0 then return "Совпадений не найдено." end
        return Matches
    end

    local function GetDiskStats()
        local FileCount, FolderCount, TotalBytes = 0, 0, 0
        for _, File in pairs(Console.Disk.Files) do
            FileCount = FileCount + 1
            TotalBytes = TotalBytes + (File.Size or 0)
        end
        for _ in pairs(Console.Disk.Folders) do
            FolderCount = FolderCount + 1
        end
        return FileCount, FolderCount, TotalBytes
    end

    Console.RegisterCommand("echo", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return Rest .. "\n"
        end
    end, "Отображение сообщений.", false)

    Console.RegisterCommand("repeat", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            local CountText, Message = string.match(string.Trim(tostring(Rest or "")), "^(%S+)%s+(.+)$")
            local Count = tonumber(CountText)
            if Count == nil or Count % 1 ~= 0 or Count < 1 or Count > 1000 or Message == nil or string.Trim(Message) == "" then
                return "Синтаксис: REPEAT <количество> <текст>."
            end
            for i = 1, Count do
                Console.SendOutput(Ply, Message, false)
                if i < Count then
                    Wait(0.01)
                end
            end
            return true
        end
    end, "Многократный вывод текста с задержкой.", false)

    Console.RegisterCommand("ver", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return "\n" .. Console.Version .. "\n"
        end
    end, "Вывод сведений о версии BloodEye.", false)

    Console.RegisterCommand("time", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            if Rest ~= nil and Rest ~= "" then return DenyChange() end
            return "Текущее время: " .. tostring(os.date("%H:%M:%S"))
        end
    end, "Вывод системного времени.", false)

    Console.RegisterCommand("cls", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            ServerConsoleHistory = {}
            net.Start("gmm_console_clear")
            net.Broadcast()
        end
    end, "Очистка экрана.", false)

    Console.RegisterCommand("clear", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            ServerConsoleHistory = {}
            net.Start("gmm_console_clear")
            net.Broadcast()
        end
    end, "Очистка экрана.", false)

    Console.RegisterCommand("exit", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
        end
    end, "Завершение работы программы cmd.exe.", false)

    Console.RegisterCommand("date", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            if Rest ~= nil and Rest ~= "" then return DenyChange() end
            return "Текущая дата: " .. tostring(os.date("%d.%m.%Y"))
        end
    end, "Вывод системной даты.", false)

    Console.RegisterCommand("whoami", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            local Name = "player"
            if IsValid(Ply) and Ply.Nick ~= nil then
                Name = string.lower(tostring(Ply:Nick() or "player"))
            end
            return "gmm\\" .. Name
        end
    end, "Вывод имени пользователя и домена.", false)

    Console.RegisterCommand("hostname", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            Wait(0.2)
            Console.SendOutput(Ply, "GMM-TERMINAL", false)
            return true
        end
    end, "Вывод имени компьютера.", false)

    Console.RegisterCommand("cd", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return ChangeDirectory(Rest)
        end
    end, "Вывод имени либо смена текущей папки.", false)

    Console.RegisterCommand("chdir", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return ChangeDirectory(Rest)
        end
    end, "Вывод имени либо смена текущей папки.", false)

    Console.RegisterCommand("dir", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            local Cwd = GetServerCwd()
            local Clean = string.Trim(tostring(Rest or ""))
            if Clean == "" then Clean = Cwd end
            local Key = Console.NormalizeDiskPath(Clean, Cwd)
            local Folder = Console.Disk.Folders[Key]
            if Folder == nil then
                return "Системе не удается найти указанный путь."
            end
            local Folders, Files = GetDiskChildren(Key)
            local Result = {
                " Том в устройстве W имеет метку " .. Console.Disk.Label .. ".",
                " Серийный номер тома: " .. Console.Disk.Serial,
                "",
                " Каталог: " .. Folder.Path,
                ""
            }
            Result[#Result + 1] = "30.12.2026  00:00    <DIR>          ."
            Result[#Result + 1] = "30.12.2026  00:00    <DIR>          .."
            for i = 1, #Folders do
                Result[#Result + 1] = "30.12.2026  00:00    <DIR>          " .. Folders[i].Name
            end
            local TotalBytes = 0
            for i = 1, #Files do
                local File = Files[i]
                TotalBytes = TotalBytes + (File.Size or 0)
                Result[#Result + 1] = "30.12.2026  00:00    " .. string.format("%12d", File.Size or 0) .. " " .. File.Name
            end
            Result[#Result + 1] = string.format("               %d файлов %d байт", #Files, TotalBytes)
            Result[#Result + 1] = string.format("               %d папок  0 байт свободно", #Folders)
            return Result
        end
    end, "Вывод списка файлов и подкаталогов в указанном каталоге.", false)

    Console.RegisterCommand("vol", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return {
                " Том в устройстве W — " .. Console.Disk.Label,
                " Серийный номер тома: " .. Console.Disk.Serial
            }
        end
    end, "Вывод метки и серийного номера тома.", false)

    Console.RegisterCommand("systeminfo", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            local FileCount, FolderCount, TotalBytes = GetDiskStats()
            return {
                "Имя узла:               GMM-TERMINAL",
                "Название ОС:            BloodEye Systems 10.0.19045",
                "Изготовитель ОС:        BloodEye Corporation",
                "Версия ОС:              10.0.19045 N/A сборка 19045",
                "Тип системы:            x64-based PC",
                "Процессор(ы):           1 процессор(а) GOLU // L-KERNEL",
                "Полный объем физ. памяти: 1968 МБ",
                "Диск W:                 " .. Console.Disk.Label .. " (" .. Console.Disk.Serial .. ")",
                "Файлов на W:            " .. tostring(FileCount) .. " (" .. tostring(TotalBytes) .. " байт)",
                "Папок на W:             " .. tostring(FolderCount)
            }
        end
    end, "Отображение сведений о системе и конфигурации компьютера.", false)

    Console.RegisterCommand("ipconfig", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            Console.SendOutput(Ply, "Настройка протокола IP для BloodEye System", false)
            Wait(0.4)
            Console.SendOutput(Ply, {
                "",
                "Адаптер Ethernet GMM:",
                "   Состояние среды. . . . . . . . : Подключен"
            }, false)
            Wait(0.4)
            Console.SendOutput(Ply, {
                "   IPv4-адрес. . . . . . . . . . . : 127.0.0.1",
                "   Маска подсети . . . . . . . . . : 255.0.0.0",
                "   Основной шлюз. . . . . . . . . : 0.0.0.0"
            }, false)
            return true
        end
    end, "Вывод конфигурации IP-адресов BloodEye System.", false)

    Console.RegisterCommand("ping", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            local Target = Args[1] or "127.0.0.1"
            local Lower = string.lower(Target)
            local Reachable = Lower == "127.0.0.1" or Lower == "localhost" or Lower == "gmm-terminal"
            local Resolved = Reachable and "127.0.0.1" or "0.0.0.0"
            Console.SendOutput(Ply, "Обмен пакетами с " .. Target .. " [" .. Resolved .. "] с 32 байтами данных:", false)
            Wait(0.5)
            if Reachable then
                Console.SendOutput(Ply, "Ответ от " .. Resolved .. ": число байт=32 время<1мс TTL=64", false)
                Wait(0.5)
                Console.SendOutput(Ply, "Ответ от " .. Resolved .. ": число байт=32 время<1мс TTL=64", false)
                Wait(0.3)
                Console.SendOutput(Ply, {
                    "Статистика Ping для " .. Resolved .. ":",
                    "    Пакетов: отправлено = 2, получено = 2, потеряно = 0 (0% потерь)"
                }, false)
            else
                Console.SendOutput(Ply, "Превышен интервал ожидания для запроса.", false)
                Wait(1)
                Console.SendOutput(Ply, "Превышен интервал ожидания для запроса.", false)
                Wait(0.3)
                Console.SendOutput(Ply, {
                    "Статистика Ping для " .. Resolved .. ":",
                    "    Пакетов: отправлено = 2, получено = 0, потеряно = 2 (100% потерь)"
                }, false)
            end
            return true
        end
    end, "Проверка подключения к указанному узлу.", false)

    Console.RegisterCommand("tasklist", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return {
                "Имя образа                     PID Имя сессии       Номер сеанса   Память",
                "========================= ======== ================ =========== ============",
                "System Idle Process              0 Services                   0          8 КБ",
                "cmd.exe                       1968 Console                    1      3 240 КБ",
                "gmod.exe                      4096 Console                    1    512 000 КБ"
            }
        end
    end, "Отображение всех выполняемых задач.", false)

    Console.RegisterCommand("taskkill", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return DenyChange()
        end
    end, "Завершение одного или нескольких процессов.", false)

    Console.RegisterCommand("set", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            if Rest ~= nil and Rest ~= "" then return DenyChange() end
            return {
                "ALLUSERSPROFILE=W:\\ProgramData",
                "COMPUTERNAME=GMM-TERMINAL",
                "OS=BloodEye System",
                "PROCESSOR_ARCHITECTURE=AMD64",
                "SystemDrive=W:",
                "SystemRoot=W:\\SYSTEM",
                "USERNAME=GMM",
                "USERPROFILE=W:\\Users\\GMM"
            }
        end
    end, "Отображение переменных среды BloodEye System.", false)

    Console.RegisterCommand("prompt", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            if Rest ~= nil and Rest ~= "" then return DenyChange() end
            return GetServerCwd() .. ">"
        end
    end, "Отображение приглашения командной строки BloodEye System.", false)

    Console.RegisterCommand("title", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            local NewTitle = string.Trim(tostring(Rest or ""))
            if NewTitle == "" then
                return "Заголовок окна: " .. Console.Title
            end
            NewTitle = string.gsub(NewTitle, "^\"(.*)\"$", "%1")
            if #NewTitle > 120 then NewTitle = string.sub(NewTitle, 1, 120) end
            if NewTitle ~= "" then
                UpdateConsoleTitle(NewTitle)
            end
            return true
        end
    end, "Изменение или отображение заголовка окна командной строки.", false)

    Console.RegisterCommand("color", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            if Rest ~= nil and Rest ~= "" then return DenyChange() end
            return "Текущие цвета: 0F"
        end
    end, "Отображение цветов консоли.", false)

    Console.RegisterCommand("pause", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return "Для продолжения нажмите любую клавишу . . ."
        end
    end, "Приостановка выполнения пакетного файла.", false)

    Console.RegisterCommand("rem", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return ""
        end
    end, "Запись комментариев в пакетном файле.", false)

    Console.RegisterCommand("type", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            local Clean = string.Trim(tostring(Rest or ""))
            if Clean == "" then return "Синтаксис команды неверен." end
            local File = ReadDiskFile(Clean, GetServerCwd())
            if File == nil then return "Не удается найти указанный файл." end
            return File.Content
        end
    end, "Вывод содержимого текстового файла.", false)

    Console.RegisterCommand("copy", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return DenyChange()
        end
    end, "Копирование одного или нескольких файлов.", false)

    Console.RegisterCommand("move", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return DenyChange()
        end
    end, "Перемещение одного или нескольких файлов.", false)

    Console.RegisterCommand("del", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return DenyChange()
        end
    end, "Удаление одного или нескольких файлов.", false)

    Console.RegisterCommand("erase", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return DenyChange()
        end
    end, "Удаление одного или нескольких файлов.", false)

    Console.RegisterCommand("md", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return DenyChange()
        end
    end, "Создание каталога.", false)

    Console.RegisterCommand("mkdir", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return DenyChange()
        end
    end, "Создание каталога.", false)

    Console.RegisterCommand("rd", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return DenyChange()
        end
    end, "Удаление каталога.", false)

    Console.RegisterCommand("rmdir", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return DenyChange()
        end
    end, "Удаление каталога.", false)

    Console.RegisterCommand("ren", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return DenyChange()
        end
    end, "Переименование файла или файлов.", false)

    Console.RegisterCommand("rename", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return DenyChange()
        end
    end, "Переименование файла или файлов.", false)

    Console.RegisterCommand("tree", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            local Cwd = GetServerCwd()
            local Clean = string.Trim(tostring(Rest or ""))
            if Clean == "" then Clean = Cwd end
            local Key = Console.NormalizeDiskPath(Clean, Cwd)
            local Folder = Console.Disk.Folders[Key]
            if Folder == nil then
                return "Системе не удается найти указанный путь."
            end
            local Result = {
                "Список папок для тома W:",
                Folder.Path
            }
            BuildTreeLines(Key, "", Result)
            return Result
        end
    end, "Графическое отображение структуры каталогов.", false)

    Console.RegisterCommand("find", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return SearchDiskFiles(Args[1], Args[2], GetServerCwd())
        end
    end, "Поиск текстовой строки в одном или нескольких файлах.", false)

    Console.RegisterCommand("findstr", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return SearchDiskFiles(Args[1], Args[2], GetServerCwd())
        end
    end, "Поиск строк в файлах.", false)

    Console.RegisterCommand("sort", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            local Cwd = GetServerCwd()
            if Rest == nil or string.Trim(Rest) == "" then
                return "Сортировка ввода выполнена."
            end
            local File = ReadDiskFile(Rest, Cwd)
            if File == nil then return "Не удается найти указанный файл." end
            local Lines = {}
            for Line in string.gmatch(tostring(File.Content) .. "\n", "([^\n]*)\n") do
                Lines[#Lines + 1] = Line
            end
            table.sort(Lines, function(A, B) return string.lower(A) < string.lower(B) end)
            return Lines
        end
    end, "Сортировка ввода.", false)

    Console.RegisterCommand("more", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            local Clean = string.Trim(tostring(Rest or ""))
            if Clean == "" then return "Нет данных для вывода." end
            local File = ReadDiskFile(Clean, GetServerCwd())
            if File == nil then return "Не удается найти указанный файл." end
            return File.Content
        end
    end, "Последовательный вывод данных по частям.", false)

    Console.RegisterCommand("cmd", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return "\n" .. Console.Version .. "\n"
        end
    end, "Запуск еще одного интерпретатора командных строк BloodEye System.", false)

    Console.RegisterCommand("break", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            if Rest ~= nil and Rest ~= "" then return DenyChange() end
            return "Режим обработки CTRL+C выключен."
        end
    end, "Отображение режима обработки CTRL+C.", false)

    Console.RegisterCommand("verify", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            if Rest ~= nil and Rest ~= "" then return DenyChange() end
            return "Проверка записи файлов: ВЫКЛ (диск W: только для чтения)."
        end
    end, "Отображение режима проверки записи файлов.", false)

    Console.RegisterCommand("path", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            if Rest ~= nil and Rest ~= "" then return DenyChange() end
            return "PATH=W:\\SYSTEM;W:\\Users\\GMM"
        end
    end, "Отображение пути поиска исполняемых файлов.", false)

    Console.RegisterCommand("subst", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            if Rest ~= nil and Rest ~= "" then return DenyChange() end
            return "Сопоставлений не найдено."
        end
    end, "Отображение сопоставлений имени диска с путем.", false)

    Console.RegisterCommand("assoc", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            if Rest ~= nil and Rest ~= "" then return DenyChange() end
            local Keys = {}
            for Ext in pairs(Console.Disk.Associations) do Keys[#Keys + 1] = Ext end
            table.sort(Keys)
            local Result = {}
            for i = 1, #Keys do
                Result[#Result + 1] = Keys[i] .. "=" .. tostring(Console.Disk.Associations[Keys[i]])
            end
            return Result
        end
    end, "Отображение сопоставлений по расширениям имен файлов.", false)

    Console.RegisterCommand("ftype", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            if Rest ~= nil and Rest ~= "" then return DenyChange() end
            local Keys = {}
            for TypeName in pairs(Console.Disk.FileTypes) do Keys[#Keys + 1] = TypeName end
            table.sort(Keys)
            local Result = {}
            for i = 1, #Keys do
                Result[#Result + 1] = tostring(Console.Disk.FileTypes[Keys[i]])
            end
            return Result
        end
    end, "Отображение сопоставлений типов файлов.", false)

    Console.RegisterCommand("attrib", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            if Rest ~= nil and Rest ~= "" then return DenyChange() end
            local List = {}
            for _, File in pairs(Console.Disk.Files) do List[#List + 1] = File end
            table.sort(List, function(A, B) return A.Key < B.Key end)
            local Result = {}
            for i = 1, #List do
                local File = List[i]
                Result[#Result + 1] = "A    R        " .. File.Path
            end
            return Result
        end
    end, "Отображение атрибутов файлов.", false)

    Console.RegisterCommand("chkdsk", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            local FileCount, FolderCount, TotalBytes = GetDiskStats()
            return {
                "Тип файловой системы: NTFS.",
                "Том: W: [" .. Console.Disk.Label .. "]",
                "Состояние тома: исправен, доступен только для чтения.",
                "Всего папок: " .. tostring(FolderCount),
                "Всего файлов: " .. tostring(FileCount),
                "Общий размер файлов: " .. tostring(TotalBytes) .. " байт."
            }
        end
    end, "Проверка диска и вывод статистики.", false)

    Console.RegisterCommand("format", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return DenyChange()
        end
    end, "Форматирование диска для работы с BloodEye System.", false)

    Console.RegisterCommand("shutdown", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            return DenyChange()
        end
    end, "Завершение работы компьютера.", false)

    Console.RegisterCommand("net", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            if Rest ~= nil and Rest ~= "" then return DenyChange() end
            Console.SendOutput(Ply, "Активные подключения:", false)
            Wait(0.5)
            Console.SendOutput(Ply, "  нет.", false)
            return true
        end
    end, "Отображение сетевых подключений.", false)

    Console.RegisterCommand("sc", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            local Clean = string.lower(string.Trim(tostring(Rest or "")))
            if Clean ~= "" and Clean ~= "query" then return DenyChange() end
            return "SERVICE_NAME: gmm_console\n        STATE: 4 RUNNING"
        end
    end, "Отображение состояния службы gmm_console.", false)

    Console.RegisterCommand("schtasks", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            if Rest ~= nil and Rest ~= "" then return DenyChange() end
            return "Запланированных задач нет."
        end
    end, "Отображение запланированных задач.", false)

    Console.RegisterCommand("getmac", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            Console.SendOutput(Ply, "Физический адрес    Транспортное имя", false)
            Wait(0.4)
            Console.SendOutput(Ply, "00-1A-2B-3C-4D-5E   \\Device\\Tcpip_{GMM}", false)
            return true
        end
    end, "Отображение MAC-адресов сетевых адаптеров.", false)

    Console.RegisterCommand("help", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            SendHelpOutput(Ply, Args[1], false, Wait)
            return true
        end
    end, "Вывод сведений о командах BloodEye.", false)

    Console.RegisterCommand("helpfulldatastorage", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            SendHelpOutput(Ply, Args[1], true, Wait)
            return true
        end
    end, "Вывод полного списка команд BloodEye, даже не документированных.", true)

    Console.RegisterCommand("repeatlast", function(Ply, Args, Rest, Raw)
        return function(Args, Wait)
            local CountText, DelayText = string.match(string.Trim(tostring(Rest or "")), "^(%S+)%s+(%S+)$")
            local Count = tonumber(CountText)
            local Delay = tonumber(DelayText)
            if Count == nil or Count % 1 ~= 0 or Count < 1 or Count > 1000 or Delay == nil or Delay < 0 then
                return "Синтаксис: REPEATLAST <количество> <задержка>."
            end
            local Target = LastConsoleCommand
            if Target == nil or Target == "" then
                return "Предыдущая команда не найдена."
            end
            for i = 1, Count do
                ExecuteConsoleCommand(Ply, Target, Wait)
                if i < Count and Delay > 0 then
                    Wait(Delay)
                end
            end
            return true
        end
    end, "Повтор последней команды с задержкой.", true)

    Console.RegisterCommand("unlock", function(Ply)
        return function(Args, Wait)
            if GMM.Achievements ~= nil and GMM.Achievements.Unlock ~= nil then
                GMM.Achievements.Unlock(Ply, "terminal")
                Console.SendOutput(Ply, "ACHIEVEMENT GRANTED", false)
                return true
            end
            Console.SendOutput(Ply, "ERROR: ДОСТИЖЕНИЕ НЕДОСТУПНО.", false)
            return true
        end
    end, "UNLOCK ACHIEVEMENT?", true)

    local function InstallServerGamemodeBlocks()
        if GAMEMODE == nil then return end
        local Wrapped = GAMEMODE.GMM_ConsoleServerWrapped
        if Wrapped == nil then
            Wrapped = {}
            GAMEMODE.GMM_ConsoleServerWrapped = Wrapped
        end
        local Blocked = {"ShowHelp", "ShowSpare1", "ShowSpare2", "ShowMenu", "ShowTeam"}
        for i = 1, #Blocked do
            local Name = Blocked[i]
            local Original = GAMEMODE[Name]
            if type(Original) == "function" and Wrapped[Name] ~= Original then
                local Wrapper = function(Self, Ply, ...)
                    local Occupant = ServerSession.Occupant
                    if Occupant ~= nil and (Ply == nil or Ply == Occupant) then return end
                    return Original(Self, Ply, ...)
                end
                Wrapped[Name] = Wrapper
                GAMEMODE[Name] = Wrapper
            end
        end
    end

    InstallServerGamemodeBlocks()
end

-- ----------------------------------------------------------------------

if CLIENT then
    local function Clamp(Value, MinValue, MaxValue)
        if Value < MinValue then return MinValue end
        if Value > MaxValue then return MaxValue end
        return Value
    end

    local function GetUtf8CharSize(Byte)
        if Byte >= 240 then return 4 end
        if Byte >= 224 then return 3 end
        if Byte >= 192 then return 2 end
        return 1
    end

    local function GetUtf8Length(Text)
        Text = tostring(Text or "")
        local Length = #Text
        local Count = 0
        local Index = 1
        while Index <= Length do
            local Byte = string.byte(Text, Index) or 0
            Index = Index + GetUtf8CharSize(Byte)
            Count = Count + 1
        end
        return Count
    end

    local function GetUtf8ByteOffset(Text, CharIndex)
        if CharIndex <= 0 then return 1 end
        local Length = #Text
        local BytePos = 1
        local Count = 0
        while BytePos <= Length and Count < CharIndex do
            local Byte = string.byte(Text, BytePos) or 0
            BytePos = BytePos + GetUtf8CharSize(Byte)
            Count = Count + 1
        end
        if BytePos > Length + 1 then BytePos = Length + 1 end
        return BytePos
    end

    local function GetTitleButton(X, Y, W, TitleH)
        if Y < 2 or Y > 2 + TitleH then return nil end
        local Right = W - 4
        if X >= Right - 42 then return "close" end
        if X >= Right - 84 then return "max" end
        if X >= Right - 126 then return "min" end
        return nil
    end

    local ConsoleState = {
        Lines = {},
        RawEntries = {},
        FullLines = {},
        CommandHistory = {},
        HistoryPos = 0,
        ScrollOffset = 0,
        FullScrollOffset = 0,
        InputText = "",
        CursorPos = 0,
        InputActive = false,
        Entry = nil,
        Host = nil,
        FullscreenOpen = false,
        FullPanel = nil,
        FullEntry = nil,
        FullEntryPosX = nil,
        FullEntryPosY = nil,
        FullEntryWidth = nil,
        FullEntryHeight = nil,
        DraggingScrollbar = false,
        LockedByOther = false
    }

    local ConsoleFonts = {
        Title = "gmm_ConsoleTitle",
        Body = "gmm_ConsoleBody",
        Small = "gmm_ConsoleSmall",
        Icon = "gmm_ConsoleIcon",
        FullTitle = "gmm_ConsoleFullTitle",
        FullBody = "gmm_ConsoleFullBody",
        Locked = "gmm_ConsoleLocked",
        LockedHint = "gmm_ConsoleLockedHint"
    }

    local ConsoleColors = {
        BackPlate = Color(8, 8, 8, 200),
        FrameOuter = Color(72, 72, 72, 255),
        FrameInner = Color(12, 12, 12, 255),
        TitleBar = Color(38, 38, 38, 255),
        TitleLine = Color(66, 66, 66, 255),
        TitleText = Color(225, 225, 225, 255),
        Out = Color(204, 204, 204, 255),
        Cmd = Color(240, 240, 240, 255),
        Err = Color(255, 85, 85, 255),
        Secret = Color(255, 55, 55, 255),
        Sys = Color(145, 145, 145, 255),
        Prompt = Color(235, 235, 235, 255),
        Input = Color(240, 240, 240, 255),
        Hint = Color(118, 118, 118, 255),
        Cursor = Color(225, 225, 225, 255),
        CursorText = Color(8, 8, 8, 255),
        ScrollTrack = Color(28, 28, 28, 255),
        ScrollTrackHover = Color(44, 44, 44, 255),
        ScrollThumb = Color(95, 95, 95, 255),
        ScrollThumbHover = Color(160, 160, 160, 255),
        InputLine = Color(55, 55, 55, 255),
        FullBackground = Color(8, 8, 8, 230),
        TitleButtonHover = Color(70, 70, 70, 255),
        TitleCloseHover = Color(160, 45, 45, 255),
        LockBackground = Color(16, 7, 10, 250),
        LockBorder = Color(210, 45, 55, 255),
        LockFill = Color(255, 60, 70, 255),
        LockKeyhole = Color(16, 7, 10, 255),
        LockText = Color(255, 85, 95, 255),
        LockHint = Color(175, 140, 145, 255)
    }

    local ConsoleIconMaterial = Material("woowz_map/gm_garrymod_map_by_woowz_map_garry_game/png/cmd.png")

    local ConsoleLayout = {
        TitleH = 32,
        LineH = 24,
        VisibleLines = 1,
        HistoryLines = 1,
        ScrollW = 12,
        RenderDistSqr = 0,
        IsFullscreen = false,
        FontTitle = ConsoleFonts.Title,
        FontBody = ConsoleFonts.Body
    }

    local FullscreenLayout = {
        Width = 0,
        Height = 0,
        TitleH = 36,
        LineH = 30,
        ContentTop = 0,
        ContentBottom = 0,
        ContentH = 1,
        VisibleLines = 1,
        HistoryLines = 1,
        ScrollX = 0,
        ScrollW = 12,
        WrapWidth = 100,
        OriginX = 0,
        OriginY = 0,
        IsFullscreen = true,
        FontTitle = ConsoleFonts.FullTitle,
        FontBody = ConsoleFonts.FullBody
    }

    surface.CreateFont(ConsoleFonts.Title, {
        font = "Consolas",
        size = 17,
        weight = 600,
        antialias = true,
        extended = true
    })

    surface.CreateFont(ConsoleFonts.Body, {
        font = "Consolas",
        size = 20,
        weight = 500,
        antialias = true,
        extended = true
    })

    surface.CreateFont(ConsoleFonts.Small, {
        font = "Consolas",
        size = 14,
        weight = 500,
        antialias = true,
        extended = true
    })

    surface.CreateFont(ConsoleFonts.Icon, {
        font = "Consolas",
        size = 14,
        weight = 800,
        antialias = true,
        extended = true
    })

    surface.CreateFont(ConsoleFonts.FullTitle, {
        font = "Consolas",
        size = 20,
        weight = 600,
        antialias = true,
        extended = true
    })

    surface.CreateFont(ConsoleFonts.FullBody, {
        font = "Consolas",
        size = 24,
        weight = 500,
        antialias = true,
        extended = true
    })

    surface.CreateFont(ConsoleFonts.Locked, {
        font = "Consolas",
        size = 64,
        weight = 800,
        antialias = true,
        extended = true
    })

    surface.CreateFont(ConsoleFonts.LockedHint, {
        font = "Consolas",
        size = 18,
        weight = 500,
        antialias = true,
        extended = true
    })

-- ----------------------------------------------------------------------

    local function RebuildConsoleLayout()
        local W, H = Console.Width, Console.Height
        ConsoleLayout.Width = W
        ConsoleLayout.Height = H
        ConsoleLayout.Left = -W * 0.5
        ConsoleLayout.Top = -H * 0.5
        ConsoleLayout.Right = W * 0.5
        ConsoleLayout.Bottom = H * 0.5
        ConsoleLayout.OriginX = ConsoleLayout.Left
        ConsoleLayout.OriginY = ConsoleLayout.Top
        ConsoleLayout.ContentTop = ConsoleLayout.TitleH + 14
        ConsoleLayout.ContentBottom = H - 14
        ConsoleLayout.ContentH = math.max(1, ConsoleLayout.ContentBottom - ConsoleLayout.ContentTop)
        ConsoleLayout.VisibleLines = math.max(2, math.floor(ConsoleLayout.ContentH / ConsoleLayout.LineH))
        ConsoleLayout.HistoryLines = math.max(1, ConsoleLayout.VisibleLines - 1)
        ConsoleLayout.TextLeft = 24
        ConsoleLayout.ScrollX = W - 28
        ConsoleLayout.ScrollW = 12
        ConsoleLayout.TextRight = ConsoleLayout.ScrollX - 10
        ConsoleLayout.WrapWidth = math.max(100, ConsoleLayout.TextRight - ConsoleLayout.TextLeft)
        ConsoleLayout.RenderDistSqr = Console.RenderDistance * Console.RenderDistance
    end

    local function BuildConsoleGeometry()
        local Pos = Console.Position
        local Ang = Console.Angle
        local FrontFwd = Ang:Forward()
        local FrontPlates = {}
        for i = 1, Console.DepthLayers do
            local Offset = i * Console.DepthStep
            FrontPlates[i] = Pos - FrontFwd * Offset
        end
        ConsoleLayout.FrontAngle = Ang
        ConsoleLayout.FrontPos = Pos
        ConsoleLayout.FrontPlates = FrontPlates
    end

    RebuildConsoleLayout()
    BuildConsoleGeometry()

-- ----------------------------------------------------------------------

    local function BreakConsoleToken(Token, MaxWidth)
        local Chunks = {}
        local Remaining = Token
        while Remaining ~= "" do
            if surface.GetTextSize(Remaining) <= MaxWidth then
                return Chunks, Remaining
            end
            local Chars = GetUtf8Length(Remaining)
            local Fit = Chars
            while Fit > 1 do
                local EndByte = GetUtf8ByteOffset(Remaining, Fit)
                if surface.GetTextSize(string.sub(Remaining, 1, EndByte - 1)) <= MaxWidth then break end
                Fit = Fit - 1
            end
            if Fit < 1 then Fit = 1 end
            local CutEnd = GetUtf8ByteOffset(Remaining, Fit)
            local Head = string.sub(Remaining, 1, CutEnd - 1)
            if Head == "" then
                Head = string.sub(Remaining, 1, GetUtf8CharSize(string.byte(Remaining, 1) or 0))
            end
            if #Head >= #Remaining then
                return Chunks, Remaining
            end
            Chunks[#Chunks + 1] = Head
            Remaining = string.sub(Remaining, #Head + 1)
        end
        return Chunks, ""
    end

    local function WrapConsoleText(Text, Font, MaxWidth)
        local Result = {}
        surface.SetFont(Font)
        local RawLines = string.Explode("\n", tostring(Text or ""))
        for LineIndex = 1, #RawLines do
            local RawLine = string.gsub(RawLines[LineIndex], "\r", "")
            if RawLine == "" then
                Result[#Result + 1] = ""
            else
                local Current = ""
                local Pos = 1
                local LineLen = #RawLine
                while Pos <= LineLen do
                    local Rest = string.sub(RawLine, Pos)
                    local Spaces = string.match(Rest, "^(%s+)")
                    local IsSpace = Spaces ~= nil
                    local Token
                    if IsSpace then
                        Token = Spaces
                    else
                        Token = string.match(Rest, "^(%S+)") or ""
                    end
                    Pos = Pos + #Token
                    if Token ~= "" then
                        if IsSpace then
                            if Current == "" then
                                Current = Token
                            elseif surface.GetTextSize(Current .. Token) <= MaxWidth then
                                Current = Current .. Token
                            end
                        else
                            local Candidate = Current .. Token
                            if surface.GetTextSize(Candidate) <= MaxWidth then
                                Current = Candidate
                            else
                                if Current ~= "" then
                                    Result[#Result + 1] = Current
                                    Current = ""
                                end
                                local Chunks, Tail = BreakConsoleToken(Token, MaxWidth)
                                for i = 1, #Chunks do
                                    Result[#Result + 1] = Chunks[i]
                                end
                                Current = Tail
                            end
                        end
                    end
                end
                Result[#Result + 1] = Current
            end
        end
        return Result
    end

    local function AppendConsoleLines(TargetLines, Wrapped, Kind)
        for i = 1, #Wrapped do
            TargetLines[#TargetLines + 1] = {Text = Wrapped[i], Kind = Kind}
        end
        local Excess = #TargetLines - Console.MaxLines
        if Excess > 0 then
            for i = #TargetLines, 1, -1 do
                if i <= Excess then
                    table.remove(TargetLines, 1)
                end
            end
        end
    end

    local function UpdateFullscreenLayout(W, H)
        if W == nil or W <= 0 then W = ScrW() end
        if H == nil or H <= 0 then H = ScrH() end
        FullscreenLayout.Width = W
        FullscreenLayout.Height = H
        FullscreenLayout.ContentTop = FullscreenLayout.TitleH + 14
        FullscreenLayout.ContentBottom = H - 14
        FullscreenLayout.ContentH = math.max(1, FullscreenLayout.ContentBottom - FullscreenLayout.ContentTop)
        FullscreenLayout.VisibleLines = math.max(2, math.floor(FullscreenLayout.ContentH / FullscreenLayout.LineH))
        FullscreenLayout.HistoryLines = math.max(1, FullscreenLayout.VisibleLines - 1)
        FullscreenLayout.TextLeft = 24
        FullscreenLayout.ScrollX = W - 28
        FullscreenLayout.ScrollW = 12
        FullscreenLayout.TextRight = FullscreenLayout.ScrollX - 10
        FullscreenLayout.WrapWidth = math.max(100, FullscreenLayout.TextRight - FullscreenLayout.TextLeft)
        FullscreenLayout.OriginX = 0
        FullscreenLayout.OriginY = 0
    end

    local function AddConsoleLine(Text, Kind)
        Text = tostring(Text or "")
        Kind = Kind or "out"
        local Raw = ConsoleState.RawEntries
        Raw[#Raw + 1] = {Text = Text, Kind = Kind}
        local RawExcess = #Raw - Console.MaxLines
        if RawExcess > 0 then
            for i = #Raw, 1, -1 do
                if i <= RawExcess then
                    table.remove(Raw, 1)
                end
            end
        end

        local Wrapped = WrapConsoleText(Text, ConsoleFonts.Body, ConsoleLayout.WrapWidth)
        if #Wrapped == 0 then Wrapped = {""} end
        AppendConsoleLines(ConsoleState.Lines, Wrapped, Kind)
        local MaxScroll = math.max(0, #ConsoleState.Lines - ConsoleLayout.HistoryLines)
        if ConsoleState.ScrollOffset > MaxScroll then
            ConsoleState.ScrollOffset = MaxScroll
        end

        if ConsoleState.FullscreenOpen then
            local FullWrapped = WrapConsoleText(Text, ConsoleFonts.FullBody, FullscreenLayout.WrapWidth)
            if #FullWrapped == 0 then FullWrapped = {""} end
            AppendConsoleLines(ConsoleState.FullLines, FullWrapped, Kind)
            local FullMaxScroll = math.max(0, #ConsoleState.FullLines - FullscreenLayout.HistoryLines)
            if ConsoleState.FullScrollOffset > FullMaxScroll then
                ConsoleState.FullScrollOffset = FullMaxScroll
            end
        end
    end

    local DeactivateConsoleInput
    local CloseFullscreenConsole
    local DrawFullscreenConsole
    local OpenFullscreenConsole
    local RestartFullscreenConsole

    DeactivateConsoleInput = function(NotifyServer)
        if not ConsoleState.InputActive then return end
        ConsoleState.InputActive = false
        local Entry = ConsoleState.Entry
        local Host = ConsoleState.Host
        ConsoleState.Entry = nil
        ConsoleState.Host = nil
        ConsoleState.InputText = ""
        ConsoleState.CursorPos = 0
        if IsValid(Entry) then Entry:Remove() end
        if IsValid(Host) then Host:Remove() end
        if gui.EnableScreenClicker then gui.EnableScreenClicker(false) end
        if NotifyServer ~= false then
            net.Start("gmm_console_close")
            net.SendToServer()
        end
    end

    CloseFullscreenConsole = function(NotifyServer)
        if not ConsoleState.FullscreenOpen then return end
        local FullMax = math.max(0, #ConsoleState.FullLines - FullscreenLayout.HistoryLines)
        local WorldMax = math.max(0, #ConsoleState.Lines - ConsoleLayout.HistoryLines)
        if FullMax > 0 and WorldMax > 0 then
            ConsoleState.ScrollOffset = math.floor(WorldMax * (Clamp(ConsoleState.FullScrollOffset, 0, FullMax) / FullMax) + 0.5)
        else
            ConsoleState.ScrollOffset = 0
        end
        ConsoleState.FullscreenOpen = false
        ConsoleState.DraggingScrollbar = false
        local Entry = ConsoleState.FullEntry
        local Panel = ConsoleState.FullPanel
        ConsoleState.FullEntry = nil
        ConsoleState.FullPanel = nil
        ConsoleState.InputText = ""
        ConsoleState.CursorPos = 0
        ConsoleState.FullScrollOffset = 0
        ConsoleState.HistoryPos = 0
        if IsValid(Entry) then Entry:Remove() end
        if IsValid(Panel) then Panel:Remove() end
        if gui.EnableScreenClicker then gui.EnableScreenClicker(false) end
        if NotifyServer ~= false then
            net.Start("gmm_console_close")
            net.SendToServer()
        end
    end

    local function ClearConsoleState()
        ConsoleState.Lines = {}
        ConsoleState.RawEntries = {}
        ConsoleState.FullLines = {}
        ConsoleState.ScrollOffset = 0
        ConsoleState.FullScrollOffset = 0
    end

    local function RebuildFullLines()
        ConsoleState.FullLines = {}
        local Raw = ConsoleState.RawEntries
        for i = 1, #Raw do
            local Source = Raw[i]
            local Wrapped = WrapConsoleText(Source.Text, ConsoleFonts.FullBody, FullscreenLayout.WrapWidth)
            if #Wrapped == 0 then Wrapped = {""} end
            AppendConsoleLines(ConsoleState.FullLines, Wrapped, Source.Kind)
        end
    end

    local function SetFullScroll(Value)
        local Total = #ConsoleState.FullLines
        local MaxScroll = math.max(0, Total - FullscreenLayout.HistoryLines)
        local NewScroll = Clamp(Value, 0, MaxScroll)
        ConsoleState.FullScrollOffset = NewScroll
        local WorldMax = math.max(0, #ConsoleState.Lines - ConsoleLayout.HistoryLines)
        if MaxScroll <= 0 then
            ConsoleState.ScrollOffset = WorldMax
        else
            ConsoleState.ScrollOffset = math.floor(WorldMax * (NewScroll / MaxScroll) + 0.5)
        end
    end

    local function ScrollConsoleBy(Delta)
        if ConsoleState.FullscreenOpen then
            SetFullScroll(ConsoleState.FullScrollOffset + Delta)
            return
        end
        local Total = #ConsoleState.Lines
        local MaxScroll = math.max(0, Total - ConsoleLayout.HistoryLines)
        ConsoleState.ScrollOffset = Clamp(ConsoleState.ScrollOffset + Delta, 0, MaxScroll)
    end

    local function UpdateScrollbarDrag(MouseY)
        if not ConsoleState.FullscreenOpen then return end
        local Layout = FullscreenLayout
        local Total = #ConsoleState.FullLines
        local Visible = Layout.HistoryLines
        local MaxScroll = math.max(0, Total - Visible)
        if MaxScroll <= 0 then return end
        local ThumbH = math.max(30, math.floor(Layout.ContentH * Visible / Total))
        local Travel = Layout.ContentH - ThumbH
        if Travel <= 0 then return end
        local Progress = Clamp((MouseY - Layout.ContentTop - ThumbH * 0.5) / Travel, 0, 1)
        SetFullScroll(math.floor((1 - Progress) * MaxScroll + 0.5))
    end

    local function SubmitConsoleCommand(RawText)
        if Console.Busy then return end
        local Text = string.Trim(tostring(RawText or ""))
        if Text == "" then return end
        local Lower = string.lower(Text)
        if Lower == "cls" or Lower == "clear" then
            ClearConsoleState()
            net.Start("gmm_console_clear")
            net.SendToServer()
            return
        end
        if Lower == "exit" then
            if ConsoleState.FullscreenOpen then
                CloseFullscreenConsole()
            else
                DeactivateConsoleInput()
            end
            return
        end
        local History = ConsoleState.CommandHistory
        History[#History + 1] = Text
        local Excess = #History - Console.MaxCommandHistory
        if Excess > 0 then
            for i = #History, 1, -1 do
                if i <= Excess then
                    table.remove(History, 1)
                end
            end
        end
        ConsoleState.HistoryPos = 0
        ConsoleState.ScrollOffset = 0
        if ConsoleState.FullscreenOpen then
            ConsoleState.FullScrollOffset = 0
        end
        net.Start("gmm_console_execute")
        net.WriteString(Text)
        net.SendToServer()
    end

    local function GetActiveEntry()
        if ConsoleState.FullscreenOpen then
            return ConsoleState.FullEntry
        end
        if ConsoleState.InputActive then
            return ConsoleState.Entry
        end
        return nil
    end

    local function NavigateConsoleHistory(Direction)
        local History = ConsoleState.CommandHistory
        if #History == 0 then return end
        local Entry = GetActiveEntry()
        if not IsValid(Entry) then return end
        local Pos = ConsoleState.HistoryPos
        if Direction > 0 then
            if Pos < #History then Pos = Pos + 1 end
        elseif Pos > 0 then
            Pos = Pos - 1
        end
        ConsoleState.HistoryPos = Pos
        local Text = ""
        if Pos > 0 then
            Text = History[#History - Pos + 1] or ""
        end
        Entry:SetText(Text)
        Entry:SetCaretPos(GetUtf8Length(Text))
        ConsoleState.InputText = Text
        ConsoleState.CursorPos = GetUtf8Length(Text)
    end

    OpenFullscreenConsole = function()
        if ConsoleState.FullscreenOpen then return end
        if ConsoleState.InputActive then DeactivateConsoleInput(false) end
        ConsoleState.FullscreenOpen = true
        ConsoleState.HistoryPos = 0
        ConsoleState.InputText = ""
        ConsoleState.CursorPos = 0
        UpdateFullscreenLayout(ScrW(), ScrH())
        RebuildFullLines()
        local WorldMax = math.max(0, #ConsoleState.Lines - ConsoleLayout.HistoryLines)
        local FullMax = math.max(0, #ConsoleState.FullLines - FullscreenLayout.HistoryLines)
        if WorldMax > 0 and FullMax > 0 then
            ConsoleState.FullScrollOffset = math.floor(FullMax * (Clamp(ConsoleState.ScrollOffset, 0, WorldMax) / WorldMax) + 0.5)
        else
            ConsoleState.FullScrollOffset = 0
        end

        local W, H = ScrW(), ScrH()

        local Panel = vgui.Create("DFrame", vgui.GetWorldPanel())
        Panel:SetPos(0, 0)
        Panel:SetSize(W, H)
        Panel:SetTitle("")
        Panel:ShowCloseButton(false)
        Panel:SetDraggable(false)
        Panel:SetSizable(false)
        Panel:SetPaintBackgroundEnabled(false)
        Panel:SetPaintBorderEnabled(false)
        Panel:SetKeyboardInputEnabled(true)
        Panel:SetMouseInputEnabled(true)
        Panel.Paint = function(self, PaintW, PaintH)
            UpdateFullscreenLayout(PaintW, PaintH)
            DrawFullscreenConsole(PaintW, PaintH)
        end
        Panel.OnMousePressed = function(self, Code)
            local CursorX, CursorY = self:CursorPos()
            if CursorX ~= nil and CursorY ~= nil then
                local TitleButton = GetTitleButton(CursorX, CursorY, ScrW(), FullscreenLayout.TitleH)
                if TitleButton == "close" then
                    RestartFullscreenConsole()
                    return
                elseif TitleButton ~= nil then
                    CloseFullscreenConsole()
                    return
                end
                local Layout = FullscreenLayout
                if CursorX >= Layout.ScrollX and CursorX <= Layout.ScrollX + Layout.ScrollW
                    and CursorY >= Layout.ContentTop and CursorY <= Layout.ContentTop + Layout.ContentH
                    and #ConsoleState.FullLines > Layout.HistoryLines then
                    ConsoleState.DraggingScrollbar = true
                    UpdateScrollbarDrag(CursorY)
                    if self.MouseCapture ~= nil then self:MouseCapture(true) end
                    return
                end
            end
            local Entry = ConsoleState.FullEntry
            if IsValid(Entry) then Entry:RequestFocus() end
        end
        Panel.OnMouseReleased = function(self, Code)
            if ConsoleState.DraggingScrollbar then
                ConsoleState.DraggingScrollbar = false
                if self.MouseCapture ~= nil then self:MouseCapture(false) end
            end
        end
        Panel.OnMouseWheeled = function(self, Delta)
            ScrollConsoleBy((Delta or 0) * 3)
            return true
        end
        Panel.Think = function(self)
            if not ConsoleState.DraggingScrollbar then return end
            local CursorX, CursorY = self:CursorPos()
            if CursorY ~= nil then
                UpdateScrollbarDrag(CursorY)
            end
        end
        Panel:MakePopup()

        local Entry = vgui.Create("DTextEntry", Panel)
        Entry:SetPos(0, 0)
        Entry:SetSize(400, FullscreenLayout.LineH)
        Entry:SetPaintBackground(false)
        Entry:SetDrawBackground(false)
        Entry:SetDrawBorder(false)
        Entry:SetPaintBorderEnabled(false)
        Entry:SetKeyboardInputEnabled(true)
        Entry:SetMouseInputEnabled(true)
        Entry:SetHistoryEnabled(false)
        Entry:SetEnterAllowed(true)
        Entry:SetUpdateOnType(true)
        Entry:SetFont(ConsoleFonts.FullBody)
        Entry:ApplySchemeSettings()
        if Entry.SetAllowNonAsciiCharacters ~= nil then Entry:SetAllowNonAsciiCharacters(true) end
        Entry:SetTextColor(Color(0, 0, 0, 0))
        Entry:SetCursorColor(Color(0, 0, 0, 0))
        Entry:SetHighlightColor(Color(0, 0, 0, 0))
        Entry.Paint = function() end
        Entry:SetText("")

        Entry.AllowInput = function(self, Str)
            if Console.Busy then return true end
            return GetUtf8Length(tostring(Str or "")) > Console.MaxInput
        end

        Entry.OnValueChange = function(self, Value)
            ConsoleState.InputText = Value or ""
            if self.GetCaretPos ~= nil then
                local Caret = self:GetCaretPos()
                if type(Caret) == "number" then ConsoleState.CursorPos = Caret end
            end
        end

        Entry.OnEnter = function(self, Value)
            SubmitConsoleCommand(Value)
            if not ConsoleState.FullscreenOpen or not IsValid(self) then return end
            self:SetText("")
            self:SetCaretPos(0)
            ConsoleState.InputText = ""
            ConsoleState.CursorPos = 0
            ConsoleState.HistoryPos = 0
            self:RequestFocus()
        end

        Entry.OnMousePressed = function(self, Code)
            self:RequestFocus()
            if self.OnGetFocus ~= nil then self:OnGetFocus() end
        end

        Entry.OnKeyCode = function(self, Key)
            if Key == KEY_UP then
                NavigateConsoleHistory(1)
                return
            end
            if Key == KEY_DOWN then
                NavigateConsoleHistory(-1)
                return
            end
            if Key == KEY_PAGEUP then
                ScrollConsoleBy(FullscreenLayout.HistoryLines)
                return
            end
            if Key == KEY_PAGEDOWN then
                ScrollConsoleBy(-FullscreenLayout.HistoryLines)
                return
            end
        end
        Entry.OnMouseWheeled = function(self, Delta)
            ScrollConsoleBy((Delta or 0) * 3)
            return true
        end

        ConsoleState.FullPanel = Panel
        ConsoleState.FullEntry = Entry
        ConsoleState.FullEntryPosX = nil
        ConsoleState.FullEntryPosY = nil
        ConsoleState.FullEntryWidth = nil
        ConsoleState.FullEntryHeight = nil
        ConsoleState.DraggingScrollbar = false
        if gui.EnableScreenClicker then gui.EnableScreenClicker(true) end
        Entry:RequestFocus()
        timer.Simple(0, function()
            if not ConsoleState.FullscreenOpen then return end
            local ActiveEntry = ConsoleState.FullEntry
            if IsValid(ActiveEntry) then ActiveEntry:RequestFocus() end
        end)
    end

    RestartFullscreenConsole = function()
        if not ConsoleState.FullscreenOpen then return end
        ConsoleState.CommandHistory = {}
        ConsoleState.HistoryPos = 0
        ConsoleState.ScrollOffset = 0
        ConsoleState.FullScrollOffset = 0
        ConsoleState.InputText = ""
        ConsoleState.CursorPos = 0
        ConsoleState.LockedByOther = false
        ConsoleState.DraggingScrollbar = false
        ClearConsoleState()
        Console.Busy = false
        local Entry = ConsoleState.FullEntry
        if IsValid(Entry) then
            Entry:SetText("")
            Entry:SetCaretPos(0)
            Entry:RequestFocus()
        end
        net.Start("gmm_console_restart")
        net.SendToServer()
		
		net.Start("gmm_console_close")
        net.SendToServer()
    end

    local function ActivateConsoleInput()
        if ConsoleState.InputActive then return end

        local Host = vgui.Create("DPanel", vgui.GetWorldPanel())
        Host:SetPos(0, 0)
        Host:SetSize(ScrW(), ScrH())
        Host:SetPaintBackgroundEnabled(false)
        Host.Paint = function() end
        Host.OnMousePressed = function()
            local Entry = ConsoleState.Entry
            if IsValid(Entry) then Entry:RequestFocus() end
        end
        Host:MakePopup()

        local Entry = vgui.Create("DTextEntry", Host)
        Entry:SetPos(-10000, -10000)
        Entry:SetSize(1, 1)
        Entry:SetAlpha(0)
        Entry:SetPaintBackground(false)
        Entry:SetDrawBackground(false)
        Entry:SetKeyboardInputEnabled(true)
        Entry:SetMouseInputEnabled(false)
        Entry:SetHistoryEnabled(false)
        if Entry.SetAllowNonAsciiCharacters ~= nil then Entry:SetAllowNonAsciiCharacters(true) end
        Entry:SetEnterAllowed(true)
        Entry:SetUpdateOnType(true)
        Entry:SetText("")

        Entry.AllowInput = function(self, Str)
            if Console.Busy then return true end
            return GetUtf8Length(tostring(Str or "")) > Console.MaxInput
        end

        Entry.OnValueChange = function(self, Value)
            ConsoleState.InputText = Value or ""
            if self.GetCaretPos ~= nil then
                local Caret = self:GetCaretPos()
                if type(Caret) == "number" then ConsoleState.CursorPos = Caret end
            end
        end

        Entry.OnEnter = function(self, Value)
            SubmitConsoleCommand(Value)
            if not ConsoleState.InputActive or not IsValid(self) then return end
            self:SetText("")
            self:SetCaretPos(0)
            ConsoleState.InputText = ""
            ConsoleState.CursorPos = 0
            ConsoleState.HistoryPos = 0
            self:RequestFocus()
        end

        Entry.OnKeyCode = function(self, Key)
            if Key == KEY_ESCAPE then
                timer.Simple(0, function() DeactivateConsoleInput(true) end)
                return
            end
            if Key == KEY_UP then
                NavigateConsoleHistory(1)
                return
            end
            if Key == KEY_DOWN then
                NavigateConsoleHistory(-1)
                return
            end
            if Key == KEY_PAGEUP then
                ScrollConsoleBy(ConsoleLayout.HistoryLines)
                return
            end
            if Key == KEY_PAGEDOWN then
                ScrollConsoleBy(-ConsoleLayout.HistoryLines)
                return
            end
        end

        ConsoleState.Host = Host
        ConsoleState.Entry = Entry
        ConsoleState.InputActive = true
        ConsoleState.InputText = ""
        ConsoleState.CursorPos = 0
        ConsoleState.HistoryPos = 0
        if gui.EnableScreenClicker then gui.EnableScreenClicker(true) end
        Entry:RequestFocus()
        timer.Simple(0, function()
            if not ConsoleState.InputActive then return end
            local ActiveEntry = ConsoleState.Entry
            if IsValid(ActiveEntry) then ActiveEntry:RequestFocus() end
        end)
    end

-- ----------------------------------------------------------------------

    local function IsPlayerLookingAtConsole()
        local Ply = LocalPlayer()
        if not IsValid(Ply) then return false end
        local Eye = Ply:EyePos()
        local Normal = Console.Angle:Up()
        local Dir = Ply:GetAimVector()
        local Denom = Dir:Dot(Normal)
        if math.abs(Denom) < 0.0001 then return false end
        local ToPos = Console.Position - Eye
        local DistAlong = ToPos:Dot(Normal) / Denom
        if DistAlong <= 0 or DistAlong > Console.UseDistance then return false end
        local HitPos = Eye + Dir * DistAlong
        local LocalVec = HitPos - Console.Position
        local HalfW = Console.Width * Console.Scale * 0.5
        local HalfH = Console.Height * Console.Scale * 0.5
        local X = math.abs(LocalVec:Dot(Console.Angle:Forward()))
        local Y = math.abs(LocalVec:Dot(Console.Angle:Right()))
        return X <= HalfW and Y <= HalfH
    end

    local function DrawConsoleInputLine(Font, PromptX, TextRight, CenterY, CursorH)
        surface.SetFont(Font)
        draw.SimpleText(Console.Prompt, Font, PromptX, CenterY, ConsoleColors.Prompt, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        local PromptW = surface.GetTextSize(Console.Prompt)
        local TextX = PromptX + PromptW + 8
        local MaxW = math.max(10, TextRight - TextX)
        local FitW = math.max(10, MaxW - 6)
        local HeldText = ConsoleState.InputText or ""
        local CursorPos = GetUtf8Length(HeldText)
        local Entry = GetActiveEntry()
        if IsValid(Entry) and Entry.GetCaretPos ~= nil then
            local LiveCaret = Entry:GetCaretPos()
            if type(LiveCaret) == "number" then CursorPos = LiveCaret end
        end
        CursorPos = Clamp(CursorPos, 0, GetUtf8Length(HeldText))
        surface.SetFont(Font)
        while CursorPos > 0 do
            local BeforeOffset = GetUtf8ByteOffset(HeldText, CursorPos)
            local BeforeText = string.sub(HeldText, 1, BeforeOffset - 1)
            if surface.GetTextSize(BeforeText) <= FitW then break end
            local NextOffset = GetUtf8ByteOffset(HeldText, 1)
            if NextOffset <= 1 then break end
            HeldText = string.sub(HeldText, NextOffset)
            CursorPos = CursorPos - 1
        end
        local StartOffset = GetUtf8ByteOffset(HeldText, CursorPos)
        local EndOffset = GetUtf8ByteOffset(HeldText, CursorPos + 1)
        local Before = string.sub(HeldText, 1, StartOffset - 1)
        local CursorChar = string.sub(HeldText, StartOffset, EndOffset - 1)
        local After = string.sub(HeldText, EndOffset)
        while After ~= "" and surface.GetTextSize(Before .. CursorChar .. After) > FitW do
            local AfterLen = GetUtf8Length(After)
            if AfterLen <= 1 then
                After = ""
            else
                local EndKeep = GetUtf8ByteOffset(After, AfterLen - 1)
                After = string.sub(After, 1, EndKeep - 1)
            end
        end
        if Before ~= "" then
            draw.SimpleText(Before, Font, TextX, CenterY, ConsoleColors.Input, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
        surface.SetFont(Font)
        local BeforeW = 0
        if Before ~= "" then BeforeW = surface.GetTextSize(Before) end
        local CursorX = TextX + BeforeW
        local CursorSample = CursorChar
        if CursorSample == "" then CursorSample = " " end
        local CursorW = surface.GetTextSize(CursorSample)
        if CursorW < 2 then CursorW = surface.GetTextSize("M") end
        CursorW = math.max(2, CursorW)
        local CursorY = math.floor(CenterY - CursorH * 0.5)
        local BlinkOn = math.floor(RealTime() * 2) % 2 == 0
        if BlinkOn then
            surface.SetDrawColor(ConsoleColors.Cursor)
            surface.DrawRect(CursorX, CursorY, CursorW, CursorH)
            if CursorChar ~= "" then
                draw.SimpleText(CursorChar, Font, CursorX, CenterY, ConsoleColors.CursorText, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
            end
        elseif CursorChar ~= "" then
            draw.SimpleText(CursorChar, Font, CursorX, CenterY, ConsoleColors.Input, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
        if After ~= "" then
            draw.SimpleText(After, Font, CursorX + CursorW, CenterY, ConsoleColors.Input, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
        end
        return TextX
    end

    local function DrawConsoleBackplates(Plates, Ang)
        local Left = ConsoleLayout.Left
        local Top = ConsoleLayout.Top
        local W = Console.Width
        local H = Console.Height
        for i = #Plates, 1, -1 do
            cam.Start3D2D(Plates[i], Ang, Console.Scale)
            surface.SetDrawColor(ConsoleColors.BackPlate)
            surface.DrawRect(Left, Top, W, H)
            cam.End3D2D()
        end
    end

    local function DrawConsoleInterface(Layout, Lines, ScrollOffset)
        local OriginX = Layout.OriginX or 0
        local OriginY = Layout.OriginY or 0
        local W = Layout.Width
        local H = Layout.Height
        local TitleH = Layout.TitleH
        local LineH = Layout.LineH
        local FontTitle = Layout.FontTitle
        local FontBody = Layout.FontBody
        local ContentTop = OriginY + Layout.ContentTop
        local ContentH = Layout.ContentH
        local Visible = Layout.HistoryLines
        local Right = OriginX + W - 4
        local CenterY = OriginY + 2 + TitleH * 0.5

        surface.SetDrawColor(ConsoleColors.FullBackground)
        surface.DrawRect(OriginX, OriginY, W, H)
        surface.SetDrawColor(ConsoleColors.FrameOuter)
        surface.DrawOutlinedRect(OriginX + 1, OriginY + 1, W - 2, H - 2, 2)
        surface.SetDrawColor(ConsoleColors.TitleBar)
        surface.DrawRect(OriginX + 2, OriginY + 2, W - 4, TitleH)
        surface.SetDrawColor(ConsoleColors.TitleLine)
        surface.DrawRect(OriginX + 2, OriginY + 2 + TitleH, W - 4, 1)

        local IconSize = TitleH - 12
        local IconX = OriginX + 16
        local IconY = CenterY - IconSize * 0.5
        if ConsoleIconMaterial ~= nil and (ConsoleIconMaterial.IsError == nil or not ConsoleIconMaterial:IsError())
            and surface.SetMaterial ~= nil and surface.DrawTexturedRect ~= nil then
            surface.SetDrawColor(255, 255, 255, 255)
            surface.SetMaterial(ConsoleIconMaterial)
            surface.DrawTexturedRect(IconX, IconY, IconSize, IconSize)
        else
            draw.SimpleText(">_", ConsoleFonts.Icon, IconX + IconSize * 0.5, CenterY, ConsoleColors.TitleText, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end
        draw.SimpleText(Console.Title, FontTitle, OriginX + 52, CenterY, ConsoleColors.TitleText, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

        local MouseX, MouseY = -1, -1
        if Layout.IsFullscreen and gui.MousePos ~= nil then
            MouseX, MouseY = gui.MousePos()
            local HoverButton = GetTitleButton(MouseX - OriginX, MouseY - OriginY, W, TitleH)
            if HoverButton ~= nil then
                local HoverX
                local HoverColor
                if HoverButton == "close" then
                    HoverX = OriginX + W - 46
                    HoverColor = ConsoleColors.TitleCloseHover
                elseif HoverButton == "max" then
                    HoverX = OriginX + W - 88
                    HoverColor = ConsoleColors.TitleButtonHover
                else
                    HoverX = OriginX + W - 130
                    HoverColor = ConsoleColors.TitleButtonHover
                end
                surface.SetDrawColor(HoverColor)
                surface.DrawRect(HoverX, OriginY + 2, 42, TitleH)
            end
        end

        local CloseX = Right - 21
        local MaxX = Right - 63
        local MinX = Right - 105
        surface.SetDrawColor(ConsoleColors.TitleText)
        surface.DrawLine(CloseX - 5, CenterY - 5, CloseX + 5, CenterY + 5)
        surface.DrawLine(CloseX + 5, CenterY - 5, CloseX - 5, CenterY + 5)
        surface.DrawOutlinedRect(MaxX - 5, CenterY - 6, 10, 11, 1)
        surface.DrawRect(MinX - 5, CenterY, 10, 1)

        local Total = #Lines
        local ShownCount = 0
        if Total > 0 then
            local MaxScroll = math.max(0, Total - Visible)
            local Scroll = Clamp(ScrollOffset or 0, 0, MaxScroll)
            local EndIndex = Total - Scroll
            local StartIndex = math.max(1, EndIndex - Visible + 1)
            local DrawY = ContentTop
            local DrawX = OriginX + Layout.TextLeft
            for i = StartIndex, EndIndex do
                local Line = Lines[i]
                local Col = ConsoleColors.Out
                if Line.Kind == "cmd" then
                    Col = ConsoleColors.Cmd
                elseif Line.Kind == "err" then
                    Col = ConsoleColors.Err
                elseif Line.Kind == "secret" then
                    Col = ConsoleColors.Secret
                elseif Line.Kind == "sys" then
                    Col = ConsoleColors.Sys
                end
                draw.SimpleText(Line.Text, FontBody, DrawX, DrawY, Col, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
                DrawY = DrawY + LineH
                ShownCount = ShownCount + 1
            end
            if Total > Visible then
                local ScrollX = OriginX + Layout.ScrollX
                local ScrollHovered = Layout.IsFullscreen
                    and MouseX >= ScrollX and MouseX <= ScrollX + Layout.ScrollW
                    and MouseY >= ContentTop and MouseY <= ContentTop + ContentH
                local TrackColor = ConsoleColors.ScrollTrack
                local ThumbColor = ConsoleColors.ScrollThumb
                if ScrollHovered or ConsoleState.DraggingScrollbar then
                    TrackColor = ConsoleColors.ScrollTrackHover
                    ThumbColor = ConsoleColors.ScrollThumbHover
                end
                surface.SetDrawColor(TrackColor)
                surface.DrawRect(ScrollX, ContentTop, Layout.ScrollW, ContentH)
                local ThumbH = math.max(30, math.floor(ContentH * Visible / Total))
                local Progress = 1 - (Scroll / MaxScroll)
                local ThumbY = ContentTop + math.floor((ContentH - ThumbH) * Progress)
                surface.SetDrawColor(ThumbColor)
                surface.DrawRect(ScrollX, ThumbY, Layout.ScrollW, ThumbH)
            end
        end

        if not Console.Busy then
            local PromptY = ContentTop + ShownCount * LineH
            local TextX = DrawConsoleInputLine(
                FontBody,
                OriginX + Layout.TextLeft,
                OriginX + Layout.TextRight,
                PromptY + LineH * 0.5,
                LineH - 4
            )
            if Layout.IsFullscreen then
                local Entry = ConsoleState.FullEntry
                if IsValid(Entry) then
                    local EntryW = math.max(60, OriginX + Layout.TextRight - TextX)
                    local EntryH = LineH - 2
                    local EntryY = PromptY + 1
                    if ConsoleState.FullEntryPosX ~= TextX or ConsoleState.FullEntryPosY ~= EntryY or ConsoleState.FullEntryWidth ~= EntryW or ConsoleState.FullEntryHeight ~= EntryH then
                        ConsoleState.FullEntryPosX = TextX
                        ConsoleState.FullEntryPosY = EntryY
                        ConsoleState.FullEntryWidth = EntryW
                        ConsoleState.FullEntryHeight = EntryH
                        Entry:SetPos(TextX, EntryY)
                        Entry:SetSize(EntryW, EntryH)
                    end
                end
            end
        end
    end

    local function DrawLockedConsole(Layout)
        local OriginX = Layout.OriginX or 0
        local OriginY = Layout.OriginY or 0
        local W = Layout.Width
        local H = Layout.Height

        surface.SetDrawColor(ConsoleColors.LockBackground)
        surface.DrawRect(OriginX, OriginY, W, H)
        surface.SetDrawColor(ConsoleColors.LockBorder)
        surface.DrawOutlinedRect(OriginX + 2, OriginY + 2, W - 4, H - 4, 4)

        local CX = OriginX + W * 0.5
        local IconTop = OriginY + math.floor(H * 0.18)

        draw.RoundedBox(40, CX - 42, IconTop, 84, 92, ConsoleColors.LockFill)
        draw.RoundedBox(26, CX - 24, IconTop + 18, 48, 86, ConsoleColors.LockBackground)
        draw.RoundedBox(10, CX - 66, IconTop + 58, 132, 94, ConsoleColors.LockFill)
        draw.RoundedBox(6, CX - 10, IconTop + 92, 20, 34, ConsoleColors.LockKeyhole)

        draw.SimpleText(Console.NoAccessMessage, ConsoleFonts.Locked, CX, OriginY + math.floor(H * 0.54), ConsoleColors.LockText, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        draw.SimpleText(Console.NoAccessHint, ConsoleFonts.LockedHint, CX, OriginY + math.floor(H * 0.64), ConsoleColors.LockHint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
    end

    local function DrawConsoleFace(Plates, Ang, SurfacePos)
        DrawConsoleBackplates(Plates, Ang)
        cam.Start3D2D(SurfacePos, Ang, Console.Scale)
        if Console.HostHasAccess then
            DrawConsoleInterface(ConsoleLayout, ConsoleState.Lines, ConsoleState.ScrollOffset)
        else
            DrawLockedConsole(ConsoleLayout)
        end
        cam.End3D2D()
    end

    DrawFullscreenConsole = function(W, H)
        if W == nil or W <= 0 then W = ScrW() end
        if H == nil or H <= 0 then H = ScrH() end
        UpdateFullscreenLayout(W, H)
        DrawConsoleInterface(FullscreenLayout, ConsoleState.FullLines, ConsoleState.FullScrollOffset)
    end

-- ----------------------------------------------------------------------

    net.Receive("gmm_console_result", function()
        local Count = net.ReadUInt(16)
        for i = 1, Count do
            local Result = net.ReadString()
            local Kind = net.ReadString()
            if Kind == "err" and Result == "" then
                Result = "ERROR: COMMAND FAILED."
            end
            AddConsoleLine(Result, Kind)
        end
        ConsoleState.ScrollOffset = 0
        ConsoleState.FullScrollOffset = 0
    end)

    net.Receive("gmm_console_line", function()
        local Kind = net.ReadString()
        local Text = net.ReadString()
        AddConsoleLine(Text, Kind)
        ConsoleState.ScrollOffset = 0
        ConsoleState.FullScrollOffset = 0
    end)

    net.Receive("gmm_console_clear", function()
        ClearConsoleState()
    end)

    net.Receive("gmm_console_sync", function()
        local Count = net.ReadUInt(16)
        ClearConsoleState()
        for i = 1, Count do
            local Kind = net.ReadString()
            local Text = net.ReadString()
            AddConsoleLine(Text, Kind)
        end
        if ConsoleState.FullscreenOpen then RebuildFullLines() end
    end)

    net.Receive("gmm_console_prompt", function()
        Console.Prompt = net.ReadString()
    end)

    net.Receive("gmm_console_host_access", function()
        Console.HostHasAccess = net.ReadBool() == true
    end)

    net.Receive("gmm_console_title", function()
        local Title = net.ReadString()
        Console.Title = Title
        if SetWindowTitle ~= nil then pcall(SetWindowTitle, Title) end
        if gui ~= nil and gui.SetWindowTitle ~= nil then pcall(gui.SetWindowTitle, Title) end
        if surface ~= nil and surface.SetTitle ~= nil then pcall(surface.SetTitle, Title) end
        if game ~= nil and game.SetWindowTitle ~= nil then pcall(game.SetWindowTitle, Title) end
    end)

    net.Receive("gmm_console_busy", function()
        Console.Busy = net.ReadBool() == true
        if Console.Busy then
            ConsoleState.InputText = ""
            ConsoleState.CursorPos = 0
        end
    end)

    net.Receive("gmm_console_locked", function()
        local Locked = net.ReadBool()
        ConsoleState.LockedByOther = Locked
        if Locked then
            if ConsoleState.FullscreenOpen then CloseFullscreenConsole(false) end
            if ConsoleState.InputActive then DeactivateConsoleInput(false) end
        end
    end)

    net.Receive("gmm_console_force_close", function()
        if ConsoleState.FullscreenOpen then CloseFullscreenConsole(false) end
        if ConsoleState.InputActive then DeactivateConsoleInput(false) end
    end)

    net.Receive("gmm_console_open", function()
        if not Console.HasLevel0Access() then return end
        OpenFullscreenConsole()
    end)

    net.Receive("gmm_console_inline_open", function()
        if not Console.HasLevel0Access() then return end
        if ConsoleState.FullscreenOpen then return end
        if Console.Busy then return end
        ActivateConsoleInput()
    end)

    local function InstallGamemodeBlocks()
        if GAMEMODE == nil or GAMEMODE.GMM_ConsoleShowBlocked then return end
        GAMEMODE.GMM_ConsoleShowBlocked = true
        local Blocked = {"ShowHelp", "ShowSpare1", "ShowSpare2", "ShowMenu", "ShowTeam"}
        for i = 1, #Blocked do
            local Name = Blocked[i]
            local Original = GAMEMODE[Name]
            if type(Original) == "function" then
                GAMEMODE[Name] = function(Self, ...)
                    if ConsoleState.FullscreenOpen or ConsoleState.InputActive then return end
                    return Original(Self, ...)
                end
            end
        end
    end

    InstallGamemodeBlocks()

    hook.Add("KeyPress", "gmm_console_keypress", function(Ply, Key)
        if Key ~= KEY_E then return end
        if ConsoleState.FullscreenOpen then return end
        if ConsoleState.InputActive then return end
        if not IsValid(Ply) or not Ply:Alive() then return end
        if gui.IsGameUIVisible and gui.IsGameUIVisible() then return end
        if gui.IsConsoleVisible and gui.IsConsoleVisible() then return end
        if not IsPlayerLookingAtConsole() then return end
        net.Start("gmm_console_acquire")
        net.SendToServer()
    end)

    hook.Add("PlayerBindPress", "gmm_console_blockbinds", function(Ply, Bind, Pressed)
        if not ConsoleState.FullscreenOpen and not ConsoleState.InputActive then return end
        return true
    end)

    hook.Add("SpawnMenuOpen", "gmm_console_block_spawnmenu", function()
        if ConsoleState.FullscreenOpen or ConsoleState.InputActive then return false end
    end)

    hook.Add("ContextMenuOpen", "gmm_console_block_contextmenu", function()
        if ConsoleState.FullscreenOpen or ConsoleState.InputActive then return false end
    end)

    hook.Add("ScoreboardShow", "gmm_console_block_scoreboard", function()
        if ConsoleState.FullscreenOpen or ConsoleState.InputActive then return false end
    end)

    hook.Add("CreateMove", "gmm_console_createmove", function(Cmd)
        if ConsoleState.FullscreenOpen then
            if not IsValid(ConsoleState.FullEntry) then
                CloseFullscreenConsole()
                return
            end
            Cmd:ClearMovement()
            Cmd:ClearButtons()
            return
        end
        if not ConsoleState.InputActive then return end
        if not IsValid(ConsoleState.Entry) then
            DeactivateConsoleInput()
            return
        end
        Cmd:ClearMovement()
        Cmd:ClearButtons()
    end)

    hook.Add("Think", "gmm_console_alive", function()
        InstallGamemodeBlocks()
        if not ConsoleState.FullscreenOpen and not ConsoleState.InputActive then return end
        if not Console.HasLevel0Access() then
            if ConsoleState.FullscreenOpen then CloseFullscreenConsole() end
            if ConsoleState.InputActive then DeactivateConsoleInput() end
            return
        end
        local Ply = LocalPlayer()
        local Valid = IsValid(Ply) and Ply:Alive()
        if Valid and Ply:EyePos():DistToSqr(Console.Position) > Console.UseDistance * Console.UseDistance then
            Valid = false
        end
        if not Valid then
            if ConsoleState.FullscreenOpen then CloseFullscreenConsole() end
            if ConsoleState.InputActive then DeactivateConsoleInput() end
            return
        end
        local Entry = GetActiveEntry()
        if not IsValid(Entry) then return end
        local Focus = vgui.GetKeyboardFocus and vgui.GetKeyboardFocus() or nil
        if Focus ~= Entry then
            Entry:RequestFocus()
        end
    end)

    hook.Add("PostDrawTranslucentRenderables", "gmm_console_render", function(Depth, Sky, Sky3D)
        if Depth or Sky or Sky3D then return end
        local Eye = EyePos()
        if Eye:DistToSqr(Console.Position) > ConsoleLayout.RenderDistSqr then return end
        local FrontNormal = ConsoleLayout.FrontAngle:Up()
        if (Eye - Console.Position):Dot(FrontNormal) <= 0 then return end
        DrawConsoleFace(ConsoleLayout.FrontPlates, ConsoleLayout.FrontAngle, ConsoleLayout.FrontPos)
    end)

    AddConsoleLine("BloodEye Systems [Version 10.0.19045.4291]", "sys")
    AddConsoleLine("(c) Корпорация Блудай (BloodEye Corporation). Все права защищены.", "sys")
    AddConsoleLine("", "sys")
    AddConsoleLine("Введите HELP для списка команд.", "sys")
end

-- [L-KERNEL] END OF PATCH. SIMULATION CONTINUES.
