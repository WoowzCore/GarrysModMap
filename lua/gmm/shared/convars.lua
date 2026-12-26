GMM.ConVars = {
    Server = {},
    Client = {},

    ByName = {}
}

-- ----------------------------------------------------------------------

GMM.ConVars.Prefix = "gmm_convar_"

local GlitchChars = {
    "#", "%", "&", "?", "@", "!", "$", "*", "+", "=",
    "~", "^", "/", "\\", "|", "<", ">", ":", ";", "_",
    "0", "1", "3", "7", "9", "X", "Z", "E", "R", "R"
}

GMM.ConVars.Conditions         = {}
GMM.ConVars.DefaultCondition   = "Core"
GMM.ConVars.DefaultGlitchColor = Color(176, 90, 0, 255)

GMM.ConVars.AddCondition = function(Key, Check, GlitchColor)
    if type(Key) ~= "string" or Key == "" then
        error("[GMM] AddCondition: KEY MUST BE string!")
    end
    if type(Check) ~= "function" then
        error("[GMM] AddCondition: CHECK MUST BE function! Key: " .. tostring(Key))
    end
    if GMM.ConVars.Conditions[Key] ~= nil then
        error("[GMM] AddCondition: ALREADY ADDED! Key: " .. Key)
    end

    GMM.ConVars.Conditions[Key] = {Check = Check, Color = GlitchColor}
end

GMM.ConVars.GetCondition = function(Key)
    if Key == nil then return nil end

    return GMM.ConVars.Conditions[Key]
end

GMM.ConVars.GetGlitchColor = function(Def)
    if type(Def) == "string" then
        Def = GMM.ConVars.GetDefOrError(Def)
    end

    local Condition = GMM.ConVars.GetCondition(Def.Condition)
    if Condition ~= nil and Condition.Color ~= nil then
        return Condition.Color
    end

    return GMM.ConVars.DefaultGlitchColor
end

GMM.ConVars.GetOptionGlitchColor = function(Def, Option)
    if type(Option) == "table" then
        local Condition = GMM.ConVars.GetCondition(Option.Condition)
        if Condition ~= nil and Condition.Color ~= nil then
            return Condition.Color
        end
    end

    return GMM.ConVars.GetGlitchColor(Def)
end

-- ----------------------------------------------------------------------

GMM.ConVars.AddCondition("Core", function()
    return GMM.Func.CoreCompleted() == true
end, Color(205, 25, 38, 255))

GMM.ConVars.AddCondition("NoGoofy", function()
    return GMM ~= nil and GMM.Maps ~= nil and not GMM.Maps.Goofy
end, Color(0, 0, 0, 255))

GMM.ConVars.AddCondition("HasGoofy", function()
    return GMM ~= nil and GMM.Extra ~= nil and GMM.Extra.HelpMe
end, Color(0, 255, 0, 255))

GMM.ConVars.AddCondition("Maze", function()
    return GMM.Func.MazeCompleted() == true
end, Color(255, 0, 203, 255))

GMM.ConVars.AddCondition("Darkmaze", function()
    return GMM.Func.DarkmazeCompleted() == true
end, Color(50, 50, 50, 255))

GMM.ConVars.AddCondition("AllAnomalies", function()
    if GMM == nil or GMM.Func == nil or not isfunction(GMM.Func.CoreCompleted) then return false end
    if GMM.Func.CoreCompleted() ~= true then return false end
    if GMM.Anomaly == nil or type(GMM.Anomaly.List) ~= "table" then return false end
    if GMM_C == nil or GMM_C.Anomaly == nil or not isfunction(GMM_C.Anomaly.IsDiscovered) then return false end

    local List = GMM.Anomaly.List
    if #List < 1 then return false end

    for i = 1, #List do
        local Key = List[i][2]
        if not GMM_C.Anomaly.IsDiscovered(Key) then return false end
    end

    return true
end, Color(255, 190, 0, 255))

-- ----------------------------------------------------------------------

GMM.ConVars.CanUse = function(Def)
    if type(Def) == "string" then
        Def = GMM.ConVars.GetDefOrError(Def)
    end
    if Def == nil then return false end

    if type(Def.CanUse) == "function" then
        return Def.CanUse(Def) == true
    end
    if Def.CanUse == false then
        return false
    end

    local Condition = GMM.ConVars.GetCondition(Def.Condition)
    if Condition ~= nil then
        return Condition.Check(Def) == true
    end

    return true
end

GMM.ConVars.CanUseOption = function(Def, Option)
    if not GMM.ConVars.CanUse(Def) then return false end
    if Option == nil then return false end

    if type(Option.CanUse) == "function" then
        return Option.CanUse(Def, Option) == true
    end
    if Option.CanUse == false then
        return false
    end

    local Condition = GMM.ConVars.GetCondition(Option.Condition)
    if Condition ~= nil then
        return Condition.Check(Def, Option) == true
    end

    return true
end

GMM.ConVars.GetGlitchText = function(SeedText, Length)
    SeedText = tostring(SeedText or "")

    if Length == nil then
        local UtfLength = utf8 and utf8.len(SeedText) or #SeedText
        Length = math.Clamp(UtfLength or #SeedText, 5, 32)
    end

    local Now  = CLIENT and RealTime() or CurTime()
    local Tick = math.floor(Now * 10)
    local Hash = 0

    for i = 1, #SeedText do
        Hash = (Hash * 31 + string.byte(SeedText, i)) % 2147483647
    end

    local Out = {}
    for i = 1, Length do
        local Index = ((Hash + i * 73 + Tick * 19 + math.floor((Tick + i) / 3) * 131) % #GlitchChars) + 1
        Out[i] = GlitchChars[Index]
    end

    return table.concat(Out)
end

GMM.ConVars.__ApplyExtra = function(Target, Extra)
    if type(Extra) ~= "table" then return end

    Target.Extra     = Extra
    Target.Condition = Extra.Condition
    Target.CanUse    = Extra.CanUse

    if Target.Condition ~= nil and GMM.ConVars.GetCondition(Target.Condition) == nil then
        error("[GMM] AddConVar: UNKNOWN Condition! Name: " .. tostring(Target.Name) .. ", Condition: " .. tostring(Target.Condition))
    end
end

GMM.ConVars.__BuildEnum = function(Def, Options)
    if type(Options) ~= "table" or #Options == 0 then
        error("[GMM] AddConVar: FOR Enum NEED Options! Name: " .. tostring(Def.Name))
    end

    Def.Options      = {}
    Def.ValueByName  = {}
    Def.NameByValue  = {}
    Def.OptionByValue = {}

    for i = 1, #Options do
        local Option      = Options[i]
        local OptionName  = Option
        local OptionValue = i - 1
        local OptionExtra = nil

        if type(Option) == "table" then
            OptionName  = Option[1]
            OptionValue = Option[2]
            OptionExtra = Option[3]
        end

        if type(OptionName) ~= "string" then
            error("[GMM] AddConVar: Enum OPTION NAME MUST BE string! Name: " .. Def.Name .. ", Index: " .. i)
        end
        if type(OptionValue) ~= "number" or OptionValue ~= math.floor(OptionValue) then
            error("[GMM] AddConVar: Enum OPTION VALUE MUST BE int! Name: " .. Def.Name .. ", Option: " .. OptionName)
        end
        if Def.ValueByName[OptionName] ~= nil then
            error("[GMM] AddConVar: Enum DUPLICATE OPTION NAME! Name: " .. Def.Name .. ", Option: " .. OptionName)
        end
        if Def.NameByValue[OptionValue] ~= nil then
            error("[GMM] AddConVar: Enum DUPLICATE OPTION VALUE! Name: " .. Def.Name .. ", Value: " .. OptionValue)
        end

        local OptionDef = {
            Name  = OptionName,
            Value = OptionValue
        }
        if OptionExtra == true then
            OptionDef.Condition = GMM.ConVars.DefaultCondition
        elseif type(OptionExtra) == "table" then
            GMM.ConVars.__ApplyExtra(OptionDef, OptionExtra)
        end

        table.insert(Def.Options, OptionDef)
        Def.ValueByName[OptionName]    = OptionValue
        Def.NameByValue[OptionValue]   = OptionName
        Def.OptionByValue[OptionValue] = OptionDef

        if Def.Min == nil or OptionValue < Def.Min then Def.Min = OptionValue end
        if Def.Max == nil or OptionValue > Def.Max then Def.Max = OptionValue end
    end

    if type(Def.Default) == "string" then
        Def.Default = Def.ValueByName[Def.Default]
    end
    if Def.Default == nil or Def.NameByValue[Def.Default] == nil then
        error("[GMM] AddConVar: Enum DEFAULT NOT IN Options! Name: " .. Def.Name)
    end
end

GMM.ConVars.Add = function(Server, Type, Name, Default, Description, Min, Max, Extra, Options)
    Name        = GMM.ConVars.Prefix .. Name
    Description = Description or ""

    if type(Min) == "table" and Extra == nil then
        Extra = Min
        Min   = nil
    end

    if Type ~= "Bool" and Type ~= "Int" and Type ~= "Float" and Type ~= "String" and Type ~= "Enum" then
        error("[GMM] AddConVar: UNKNOWN Type! Name: " .. tostring(Name) .. ", Type: " .. tostring(Type))
    end
    if GMM.ConVars.ByName[Name] ~= nil then
        error("[GMM] AddConVar: ALREADY ADDED! Name: " .. tostring(Name))
    end

    if Type == "Bool" then
        Min = 0
        Max = 1
    end
    if (Type == "Int" or Type == "Float") and (Min == nil or Max == nil) then
        error("[GMM] AddConVar: FOR Int & Float NEED Min & Max! Name: " .. tostring(Name))
    end

    local Def = {
        Server      = Server,
        Type        = Type,
        Name        = Name,
        Default     = Default,
        Description = Description,
        Min         = Min,
        Max         = Max,
        ConVar      = nil,
        Extra       = nil,
        Condition   = nil,
        CanUse      = nil
    }

    GMM.ConVars.__ApplyExtra(Def, Extra)

    if Type == "Enum" then
        Def.Min = nil
        Def.Max = nil
        GMM.ConVars.__BuildEnum(Def, Options)
    end

    local DefaultText = tostring(Def.Default)
    if Type == "Bool" then
        if Def.Default == true or Def.Default == 1 then
            DefaultText = "1"
        else
            DefaultText = "0"
        end
    end

    if Server then
        local Flags = FCVAR_REPLICATED
        if SERVER then Flags = bit.bor(Flags, FCVAR_ARCHIVE) end
        Def.ConVar = CreateConVar(Name, DefaultText, Flags, Description, Def.Min, Def.Max)
    elseif CLIENT then
        Def.ConVar = CreateClientConVar(Name, DefaultText, true, true, Description, Def.Min, Def.Max)
    end

    table.insert(GMM.ConVars[Server and "Server" or "Client"], Def)
    GMM.ConVars.ByName[Name] = Def

    return Def
end

GMM.ConVars.AddEnum = function(Server, Name, Default, Description, Options, Extra)
    return GMM.ConVars.Add(Server, "Enum", Name, Default, Description, nil, nil, Extra, Options)
end

GMM.ConVars.AddFlags = function(Server, Name, Description, Options, Extra)
    local Flags   = {}
    local Full    = 0
    local Default = 0

    for i, Option in ipairs(Options) do
        local Value = bit.lshift(1, i - 1)

        Full = bit.bor(Full, Value)
        if Option[3] then Default = bit.bor(Default, Value) end

        table.insert(Flags, {Key = Option[1], Name = Option[2], Value = Value})
    end

    GMM.ConVars.Add(Server, "Int", Name, Default, Description, 0, Full, Extra)

    local Def = GMM.ConVars.GetDefOrError(Name)
    Def.Flags = Flags

    return Def
end

GMM.ConVars.GetFlagValue = function(Name, Key)
    local Def = GMM.ConVars.GetDefOrError(Name)

    if Def.Flags == nil then error("[GMM] CONVAR HAS NO FLAGS! SHORTNAME: " .. Name) end

    for i = 1, #Def.Flags do
        if Def.Flags[i].Key == Key then return Def.Flags[i].Value end
    end

    error("[GMM] CONVAR HAS NO SUCH FLAG! SHORTNAME: " .. Name .. ", KEY: " .. Key)
end

GMM.ConVars.HasFlag = function(Mask, Flag)
    return bit.band(Mask, Flag) ~= 0
end

GMM.ConVars.NormalizeValue = function(Def, Text)
    if Def.Type == "Bool" then
        if Text == "1" or Text == "true" then return "1" end
        return "0"
    end

    if Def.Type == "String" then return string.sub(Text, 1, 256) end

    if Def.Type == "Enum" then
        local ValueByName = Def.ValueByName[Text]
        if ValueByName ~= nil then return tostring(ValueByName) end

        local EnumNumber = tonumber(Text)
        if EnumNumber == nil then return nil end
        if Def.NameByValue[EnumNumber] == nil then return nil end

        return tostring(EnumNumber)
    end

    local Number = tonumber(Text)
    if Number == nil then return nil end

    Number = math.Clamp(Number, Def.Min, Def.Max)
    if Def.Type == "Int" then Number = math.floor(Number + 0.5) end

    return tostring(Number)
end

GMM.ConVars.GetDisplayText = function(Def, Text)
    if not GMM.ConVars.CanUse(Def) then
        return GMM.ConVars.GetGlitchText(Def.Name .. "_value", 8)
    end

    if Def.Type ~= "Enum" then return Text end

    local EnumValue = tonumber(Text)
    local Option    = Def.OptionByValue and Def.OptionByValue[EnumValue]
    if Option ~= nil and not GMM.ConVars.CanUseOption(Def, Option) then
        return GMM.ConVars.GetGlitchText(Def.Name .. "_" .. tostring(Text), 8)
    end

    local Name = Def.NameByValue[EnumValue]
    if Name == nil then return "? " .. Text end

    return Name
end

GMM.ConVars.GetDisplayName = function(Def)
    if not GMM.ConVars.CanUse(Def) then
        return GMM.ConVars.GetGlitchText(Def.Name)
    end

    return Def.Name
end

GMM.ConVars.GetDisplayDescription = function(Def)
    if not GMM.ConVars.CanUse(Def) then
        return GMM.ConVars.GetGlitchText(Def.Description ~= "" and Def.Description or Def.Name)
    end

    return Def.Description
end

GMM.ConVars.GetDefOrError = function(ShortName)
    local Def = GMM.ConVars.ByName[GMM.ConVars.Prefix .. ShortName]
    if Def == nil then
        error("[GMM] CONVAR NOT FOUND! SHORTNAME: " .. tostring(ShortName), 3)
    end

    return Def
end

GMM.ConVars.GetInt = function(ShortName)
    local Def = GMM.ConVars.GetDefOrError(ShortName)
    if Def.ConVar ~= nil then return Def.ConVar:GetInt() end
    local Cv = GetConVar(Def.Name)
    if Cv ~= nil then return Cv:GetInt() end
    return tonumber(Def.Default) or 0
end

GMM.ConVars.GetFloat = function(ShortName)
    local Def = GMM.ConVars.GetDefOrError(ShortName)
    if Def.ConVar ~= nil then return Def.ConVar:GetFloat() end
    local Cv = GetConVar(Def.Name)
    if Cv ~= nil then return Cv:GetFloat() end
    return tonumber(Def.Default) or 0
end

GMM.ConVars.GetBool = function(ShortName)
    local Def = GMM.ConVars.GetDefOrError(ShortName)
    if Def.ConVar ~= nil then return Def.ConVar:GetBool() end
    local Cv = GetConVar(Def.Name)
    if Cv ~= nil then return Cv:GetBool() end
    return Def.Default == true or Def.Default == 1 or Def.Default == "1"
end

GMM.ConVars.GetString = function(ShortName)
    local Def = GMM.ConVars.GetDefOrError(ShortName)
    if Def.ConVar ~= nil then return Def.ConVar:GetString() end
    local Cv = GetConVar(Def.Name)
    if Cv ~= nil then return Cv:GetString() end
    return tostring(Def.Default or "")
end

GMM.ConVars.GetEnumName = function(ShortName)
    local Def = GMM.ConVars.GetDefOrError(ShortName)
    return GMM.ConVars.GetDisplayText(Def, GMM.ConVars.GetString(ShortName))
end

GMM.ConVars.IsEnum = function(ShortName, OptionName)
    local Def   = GMM.ConVars.GetDefOrError(ShortName)
    local Value = Def.ValueByName and Def.ValueByName[OptionName]
    if Value == nil then
        error("[GMM] CONVAR HAS NO SUCH OPTION! SHORTNAME: " .. ShortName .. ", OPTIONNAME: " .. tostring(OptionName), 2)
    end

    return GMM.ConVars.GetInt(ShortName) == Value
end

if SERVER then
    util.AddNetworkString("gmm_SetServerConVar")

    net.Receive("gmm_SetServerConVar", function(L, Player)
        if not IsValid(Player) then return end

        local Name = net.ReadString()
        local Text = net.ReadString()

        local Allowed = Player:IsSuperAdmin()
        if not Allowed and (Name == "gmm_convar_anomalies_timer" or Name == "gmm_convar_anomalies_timer_max") then
            if GMM.Func ~= nil and isfunction(GMM.Func.IsAnomalyAdmin) then
                Allowed = (GMM.Func.IsAnomalyAdmin(Player) == true)
            end
        end
        if not Allowed then return end

        local Def = GMM.ConVars.ByName[Name]
        if Def == nil or Def.Server ~= true then
            print("[GMM] THAT SERVER CONVAR NOT EXIST! Name: " .. Name .. ", Player: " .. Player:Nick())
            return
        end

        local Value = GMM.ConVars.NormalizeValue(Def, Text)
        if Value == nil then
            print("[GMM] INCORRECT VALUE! Name: " .. Name .. ", Text: " .. Text .. ", Player: " .. Player:Nick())
            return
        end

        if Value == Def.ConVar:GetString() then return end

        Def.ConVar:SetString(Value)
        print("[GMM] " .. Player:Nick() .. " CHANGE " .. Name .. " = " .. Value)
    end)
end

-- ----------------------------------------------------------------------
-- SERVER

GMM.ConVars.AddEnum(true, "anomalies", 1, "Отвечает за работу аномалий", {
    {"Никогда"      , 0},
    {"Только на GMM", 1},
    {"Всегда"       , 2}
}, {Condition = "Core"})
GMM.ConVars.Add(true, "Float", "anomalies_timer", 20, "Минимальное время ожидания вызова аномалии (сек)", 0.1, 3600, {Condition = "AllAnomalies"})
GMM.ConVars.Add(true, "Float", "anomalies_timer_max", 120, "Максимальное время ожидания вызова аномалии (сек)", 0.1, 3600, {Condition = "AllAnomalies"})
GMM.ConVars.Add(true, "Bool" , "anomalies_rare" , 1, "Редкие аномалии, даже если отключены аномалии", {Condition = "Core"})
GMM.ConVars.Add(true, "Bool" , "entities_unlock", 0, "GMM энтити можно спавнить на любой карте (нужен перезапуск что-бы появилась вкладка GMM)", {Condition = "Core"})
GMM.ConVars.Add(true, "Bool" , "settings_unlock", 0, "GMM настройки на любой карте (нужен перезапуск что-бы появились настройки)", {Condition = "Core"})
GMM.ConVars.Add(true, "Bool" , "bunnyhop", 0, "Bunnyhop: авто-прыжок при удержании пробела")
GMM.ConVars.Add(true, "Bool" , "map_chat", 1, "GMM может тебе иногда ответить если ты один...")
GMM.ConVars.AddEnum(true, "music_list", 0, "Какой список музыки проигрывать в ambient GMM; Обычный это только музыка PTSR, расширенный это обычный + не его музыка", {
    {"Обычная"     , 0},
    {"Расширенный" , 1}
})
GMM.ConVars.AddEnum(true, "npc_walk", 1, "Ходьба стандартных NPC, без причины (НУЖЕН NAVMESH)", {
    {"Никогда"      , 0},
    {"Только на GMM", 1},
    {"Всегда"       , 2}
})
GMM.ConVars.Add(true, "Bool" , "ai_debug", 0, "Пишет в консоли отладочную информацию об ИИ запросах")

-- ----------------------------------------------------------------------
-- CLIENT

GMM.ConVars.Add(false, "Int", "music_volume", 30, "Громкость фоновой музыки карты", 0, 200)
GMM.ConVars.Add(false, "Bool", "goofy_flashlight", 1, "Использовать крутой фонарик от Goofy™", {Condition = "HasGoofy"})
GMM.ConVars.Add(false, "Int", "goofy_flashlight_fov", 60, "FOV луча фонарика Goofy", 1, 179, {Condition = "HasGoofy"})
GMM.ConVars.AddEnum(false, "void", 1, "Отображать эффект Void", {
    {"Никогда"      , 0, {Condition = "NoGoofy"}},
    {"Только на GMM", 1},
    {"Всегда"       , 2},
    {"ABSOLUTE"     , 3, {Condition = "Core"}}
})
GMM.ConVars.Add(false, "Float", "void_power", 1, "Сила эффекта Void", 0.01, 30, {Condition = "NoGoofy"})
GMM.ConVars.AddEnum(false, "hud", GMM.Constant.HUD.Default, "Какой интерфейс отображать?", {
    {"Обычный"           , GMM.Constant.HUD.Default},
    {"f5099cd"           , GMM.Constant.HUD.f5099cd, {Condition = "Maze"}},
    {"WoowzCore Unity"   , GMM.Constant.HUD.WoowzCoreUnity, {Condition = "Core"}},
    {"SIGTERM"           , GMM.Constant.HUD.SIGTERM, {Condition = "Core"}},
    {"GOLU"              , GMM.Constant.HUD.GOLU, {Condition = "Core"}},
    {"WoowzCore Java"    , GMM.Constant.HUD.WoowzCoreJava, {Condition = "Darkmaze"}}
})
GMM.ConVars.Add(false, "Bool", "hud_force", false, "Насильно установить этот интерфейс, что-бы он не менялся")
GMM.ConVars.AddEnum(false, "kaspersky_help_me", 1, "Касперский помогает тебе? Звуки свиньи при ошибках", {
    {"Никогда"     , 0},
    {"Только с GMM", 1},
    {"Всегда"      , 2}
})
GMM.ConVars.Add(false, "Bool", "debug_f3", 0, "Отображать экран отладки")
GMM.ConVars.AddFlags(false, "debug_f3_flags", "Модули отображения экрана отладки F3", {
    {"Performance"   , "FPS (мгновенный и секундный) и пинг"  , true },
    {"Server"        , "Информация о сервере и тикрейте"      , true },
    {"PlayerPos"     , "Координаты игрока (XYZ, сетка)"       , true },
    {"PlayerAngles"  , "Углы и сторона света (Facing)"        , true },
    {"PlayerStats"   , "Здоровье, броня, состояние, сиквенс"  , true },
    {"Weapon"        , "Оружие в руках, патроны и обойма"     , true },
    {"Light"         , "Цвет света в позиции игрока"          , true },
    {"Environment"   , "Карта, время и DSP"                   , true },
    {"CrosshairAxis" , "3D оси в центре прицела (Minecraft)"  , true },
    {"HitPos"        , "Точка попадания луча и дистанция"     , true },
    {"HitEntity"     , "Инфо об объекте под прицелом"         , true },
    {"EntityPreview" , "3D вращающаяся модель объекта"        , true },
    {"Anomalies"     , "Состояние аномалий, таймеры и сигналы", true },
    {"AI"            , "Информация об запросах ИИ"            , true },
    {"Ambient"       , "Текущий ambient-трек, время до конца и ambient-звуки", true }
})
GMM.ConVars.Add(false, "Bool", "debug_showhit", 0, "Отображать Trace.Hit из камеры игрока")
GMM.ConVars.AddFlags(false, "debug_hit_surfaces", "На какие поверхности и объекты реагирует отладочный луч", {
    {"Solid"      , "Твёрдые"                   , true },
    {"Transparent", "Прозрачные"                , true },
    {"Water"      , "Вода"                      , false},
    {"Clip"       , "Невидимые стены (clip)"    , false},
    {"Sky"        , "Небо"                      , true },
    {"NoDraw"     , "Скрытая геометрия (nodraw)", true },
    {"Entities"   , "Энтити"                    , true },
    {"Props"      , "Пропы"                     , true }
})
GMM.ConVars.Add(false, "Bool", "debug_showsounds", 0, "Отображать информацию об Ambient Sounds")