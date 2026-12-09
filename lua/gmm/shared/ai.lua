-- ======================================================================
-- GMM AI SUBSYSTEM (SHARED / SERVER / CLIENT)
-- CLIENT-DELEGATED HTTP FETCH ARCHITECTURE WITH DIVERSITY ENGINE
-- STRICT PURE LUA 5.1 ONLY. NO GLUA OPERATORS.
-- ======================================================================

GMM = GMM or {}
GMM.AI = GMM.AI or {}

local NetRequest     = "gmm_ai_request"
local NetResponse    = "gmm_ai_response"
local NetDebugStatus = "gmm_ai_debug_status"

local StatusIdle    = 1
local StatusBusy    = 2
local StatusSuccess = 3
local StatusError   = 4

local DefaultSafeEncodedBytes = 2800

-- ----------------------------------------------------------------------
-- ВСПОМОГАТЕЛЬНЫЕ ФУНКЦИИ И ОЧИСТКА UTF-8 (SHARED)
-- ----------------------------------------------------------------------

function GMM.AI.StripNonBMP(Str)
    if Str == nil or Str == "" then return "" end

    local Out = {}
    local Len = string.len(Str)
    local I = 1

    while I <= Len do
        local B = string.byte(Str, I)
        if B >= 240 and B <= 247 then
            I = I + 4
        elseif B >= 224 and B <= 239 then
            if I + 2 <= Len then
                Out[#Out + 1] = string.sub(Str, I, I + 2)
                I = I + 3
            else
                I = I + 1
            end
        elseif B >= 192 and B <= 223 then
            if I + 1 <= Len then
                Out[#Out + 1] = string.sub(Str, I, I + 1)
                I = I + 2
            else
                I = I + 1
            end
        elseif B < 128 then
            Out[#Out + 1] = string.sub(Str, I, I)
            I = I + 1
        else
            I = I + 1
        end
    end

    return table.concat(Out, "")
end

function GMM.AI.SafeTruncateUtf8(Str, MaxBytes)
    if Str == nil then return "" end
    local Len = string.len(Str)
    if Len <= MaxBytes then return Str end

    local I = 1
    local LastSafe = 0

    while I <= Len do
        local B = string.byte(Str, I)
        local CharLen = 1

        if B >= 192 and B <= 223 then
            CharLen = 2
        elseif B >= 224 and B <= 239 then
            CharLen = 3
        elseif B >= 240 and B <= 247 then
            CharLen = 4
        end

        if (I + CharLen - 1) <= MaxBytes then
            LastSafe = I + CharLen - 1
            I = I + CharLen
        else
            break
        end
    end

    return string.sub(Str, 1, LastSafe)
end

function GMM.AI.URLEncode(Text)
    if Text == nil then return "" end
    Text = tostring(Text)
    Text = string.gsub(Text, "\r\n", "\n")
    Text = string.gsub(Text, "\r", "\n")

    Text = string.gsub(Text, "([^%w%-%_%.%~])", function(Char)
        return string.format("%%%02X", string.byte(Char))
    end)

    return Text
end

function GMM.AI.SanitizeText(Str)
    if Str == nil or Str == "" then return "" end
    Str = GMM.AI.StripNonBMP(Str)
    Str = string.gsub(Str, "[\r\t]", " ")
    Str = string.gsub(Str, " +", " ")
    return string.Trim(Str)
end

local function GenerateSalt()
    local PartA = string.format("%x", math.random(1048576, 16777215))
    local PartB = string.format("%x", math.random(4096, 65535))
    return PartA .. PartB
end

function GMM.AI.StripAntiCacheTokens(Str)
    if Str == nil or Str == "" then return "" end
    Str = string.gsub(Str, "%s*%[v%:[%w]+%]%s*", " ")
    Str = string.gsub(Str, "%s*%(v%:[%w]+%)%s*", " ")
    Str = string.gsub(Str, "%s*%[rnd%:[%w]+%]%s*", " ")
    return string.Trim(Str)
end

-- ----------------------------------------------------------------------
-- ДЕТЕКЦИЯ ОТКАЗОВ И ЦЕНЗУРЫ НЕЙРОСЕТИ (REFUSAL DETECTOR)
-- ----------------------------------------------------------------------

local RefusalPatterns = {
    "cannot assist with that",
    "i cannot assist",
    "i'm sorry, but i cannot",
    "i am sorry, but i cannot",
    "i'm sorry, but",
    "i apologize, but",
    "as an ai",
    "as a language model",
    "i am unable to",
    "i cannot fulfill",
    "cannot fulfill that request",
    "against my safety guidelines",
    "safety policy",
    "content policy",
    "я не могу выполнить этот запрос",
    "я не могу ответить на этот запрос",
    "к сожалению, я не могу",
    "я не могу оказать помощь с этим",
    "я всего лишь языковая модель",
    "как искусственный интеллект",
    "нарушает правила",
    "политик[ае] безопасности"
}

function GMM.AI.IsRefusal(Str)
    if Str == nil or Str == "" then return false end
    local Lower = string.lower(Str)
    for I = 1, #RefusalPatterns do
        if string.find(Lower, RefusalPatterns[I]) ~= nil then
            return true
        end
    end
    return false
end

-- ----------------------------------------------------------------------
-- ФИЛЬТРЫ И ВСПОМОГАТЕЛЬНЫЕ ФУНКЦИИ ОЧИСТКИ ОТВЕТОВ ИИ
-- ----------------------------------------------------------------------

function GMM.AI.StripThinkTags(Str)
    if Str == nil or Str == "" then return "" end
    Str = string.gsub(Str, "<[Tt][Hh][Ii][Nn][Kk]>.-</[Tt][Hh][Ii][Nn][Kk]>", "")
    Str = string.gsub(Str, "<[Tt][Hh][Oo][Uu][Gg][Hh][Tt]>.-</[Tt][Hh][Oo][Uu][Gg][Hh][Tt]>", "")
    Str = string.gsub(Str, "%[THINK%].-%[/THINK%]", "")
    return string.Trim(Str)
end

function GMM.AI.StripMarkdown(Str)
    if Str == nil or Str == "" then return "" end

    Str = string.gsub(Str, "```.-```", "")
    Str = string.gsub(Str, "`([^`]+)`", "%1")
    Str = string.gsub(Str, "`", "")

    Str = string.gsub(Str, "^%s*#+%s*", "")
    Str = string.gsub(Str, "\n%s*#+%s*", "\n")

    Str = string.gsub(Str, "%*%*%*([^*]+)%*%*%*", "%1")
    Str = string.gsub(Str, "%*%*([^*]+)%*%*", "%1")
    Str = string.gsub(Str, "%*([^*]+)%*", "%1")
    Str = string.gsub(Str, "___([^_]+)___", "%1")
    Str = string.gsub(Str, "__([^_]+)__", "%1")
    Str = string.gsub(Str, "~~([^~]+)~~", "%1")

    Str = string.gsub(Str, "%[([^%]]+)%]%([^%)]+%)", "%1")

    Str = string.gsub(Str, "^%s*[%*%-—•]%s+", "")
    Str = string.gsub(Str, "\n%s*[%*%-—•]%s+", "\n")

    Str = string.gsub(Str, "^%s*>+%s*", "")
    Str = string.gsub(Str, "\n%s*>+%s*", "\n")

    return string.Trim(Str)
end

function GMM.AI.StripQuotes(Str)
    if Str == nil or Str == "" then return "" end
    Str = string.Trim(Str)

    Str = string.gsub(Str, "^[\"']+", "")
    Str = string.gsub(Str, "[\"']+$", "")

    Str = string.gsub(Str, "^\194\171+", "")
    Str = string.gsub(Str, "\194\187+$", "")
    Str = string.gsub(Str, "^\226\128\156+", "")
    Str = string.gsub(Str, "\226\128\157+$", "")
    Str = string.gsub(Str, "^\226\128\158+", "")

    return string.Trim(Str)
end

function GMM.AI.StripRoleplayActions(Str)
    if Str == nil or Str == "" then return "" end
    Str = string.gsub(Str, "%*[^*]+%*", "")
    Str = string.gsub(Str, "%b()", function(Match)
        local Lower = string.lower(Match)
        if string.find(Lower, "вздох") or string.find(Lower, "смех") or string.find(Lower, "пауз")
                or string.find(Lower, "тихо") or string.find(Lower, "крик")
                or string.find(Lower, "sigh") or string.find(Lower, "laugh") or string.find(Lower, "whisper") then
            return ""
        end
        return Match
    end)
    return string.Trim(Str)
end

function GMM.AI.StripAIPrefixes(Str)
    if Str == nil or Str == "" then return "" end

    local Prefixes = {
        "^%s*[Кк]онечно%s*[,!%.]%s*",
        "^%s*[Рр]азумеется%s*[,!%.]%s*",
        "^%s*[Бб]ез проблем%s*[,!%.]%s*",
        "^%s*[Вв]от [^%:%.\n]+[%:%.\n]%s*",
        "^%s*[Оо]твечая на[^%:%.\n]+[%:%.\n]%s*",
        "^%s*[Кк]ак искусственный интеллект[^%:%.\n]+[%:%.\n]%s*",
        "^%s*[Кк]ак языковая модель[^%:%.\n]+[%:%.\n]%s*",
        "^%s*[Тт]ы сказал[^%:%.\n]+[%:%.\n]%s*",
        "^%s*[Тт]ы спросил[^%:%.\n]+[%:%.\n]%s*",
        "^%s*[Тт]ы говоришь[^%:%.\n]+[%:%.\n]%s*",
        "^%s*[Нн]а твои слова[^%:%.\n]+[%:%.\n]%s*",
        "^%s*[Нн]а твою фразу[^%:%.\n]+[%:%.\n]%s*",
        "^%s*[Дд]войник%s*:%s*",
        "^%s*[Пп]ерсонаж%s*:%s*",
        "^%s*[Оо]твет%s*:%s*",
        "^%s*[Рр]еплика%s*:%s*",
        "^%s*Still%s*Life%s*:%s*",
        "^%s*Sure%s*[,!%.]%s*",
        "^%s*Certainly%s*[,!%.]%s*",
        "^%s*Here is[^%:%.\n]+[%:%.\n]%s*",
        "^%s*Here's[^%:%.\n]+[%:%.\n]%s*",
        "^%s*As an AI[^%:%.\n]+[%:%.\n]%s*",
        "^%s*AI%s*:%s*",
        "^%s*Assistant%s*:%s*",
        "^%s*Bot%s*:%s*"
    }

    local Cleaned = Str
    local Changed = true
    local Pass = 0

    while Changed and Pass < 3 do
        Changed = false
        Pass = Pass + 1
        for I = 1, #Prefixes do
            local Res, Count = string.gsub(Cleaned, Prefixes[I], "")
            if Count > 0 then
                Cleaned = Res
                Changed = true
            end
        end
    end

    return string.Trim(Cleaned)
end

function GMM.AI.StripAISuffixes(Str)
    if Str == nil or Str == "" then return "" end

    local Suffixes = {
        "[Нн]адеюсь%s*,?%s*это помогло[^%.\n]*[%.!]?$",
        "[Нн]адеюсь%s*,?%s*я ответил на твой вопрос[^%.\n]*[%.!]?$",
        "[Ее]сли у тебя есть еще вопросы[^%.\n]*[%.!]?$",
        "[Оо]бращайся%s*,?%s*если что[^%.\n]*[%.!]?$",
        "[Ее]сли нужно что%-то еще[^%.\n]*[%.!]?$",
        "Hope this helps!?$",
        "Let me know if you need anything else!?$",
        "Is there anything else I can help with!?$"
    }

    local Cleaned = Str
    for I = 1, #Suffixes do
        Cleaned = string.gsub(Cleaned, Suffixes[I], "")
    end

    return string.Trim(Cleaned)
end

function GMM.AI.LimitSentences(Str, MaxSentences)
    if Str == nil or Str == "" then return "" end
    local Limit = tonumber(MaxSentences) or 1
    if Limit <= 0 then return Str end

    local Sentences = {}
    local Current = ""

    local Chars = {}
    local Len = string.len(Str)
    local I = 1
    while I <= Len do
        local B = string.byte(Str, I)
        local CharLen = 1
        if B >= 192 and B <= 223 then CharLen = 2
        elseif B >= 224 and B <= 239 then CharLen = 3
        elseif B >= 240 and B <= 247 then CharLen = 4 end

        local C = string.sub(Str, I, I + CharLen - 1)
        Current = Current .. C

        if C == "." or C == "!" or C == "?" or C == "\n" then
            if string.Trim(Current) ~= "" then
                Sentences[#Sentences + 1] = string.Trim(Current)
                Current = ""
                if #Sentences >= Limit then
                    break
                end
            end
        end
        I = I + CharLen
    end

    if #Sentences < Limit and string.Trim(Current) ~= "" then
        Sentences[#Sentences + 1] = string.Trim(Current)
    end

    if #Sentences > 0 then
        return table.concat(Sentences, " ")
    end

    return Str
end

function GMM.AI.CleanResponse(Str, Config)
    if Str == nil or Str == "" then return "" end

    if GMM.AI.IsRefusal(Str) then
        return ""
    end

    local Cfg = Config
    if Cfg == nil or Cfg == true then
        Cfg = {
            NoThink      = true,
            NoMarkdown   = true,
            NoPrefix     = true,
            NoSuffix     = true,
            NoQuotes     = true,
            NoActions    = true,
            MaxSentences = nil
        }
    end

    local Result = Str

    if Cfg.NoThink ~= false then
        Result = GMM.AI.StripThinkTags(Result)
    end

    Result = GMM.AI.StripAntiCacheTokens(Result)

    if Cfg.NoMarkdown ~= false then
        Result = GMM.AI.StripMarkdown(Result)
    end

    if Cfg.NoActions ~= false then
        Result = GMM.AI.StripRoleplayActions(Result)
    end

    if Cfg.NoPrefix ~= false then
        Result = GMM.AI.StripAIPrefixes(Result)
    end

    if Cfg.NoSuffix ~= false then
        Result = GMM.AI.StripAISuffixes(Result)
    end

    if Cfg.NoQuotes ~= false then
        Result = GMM.AI.StripQuotes(Result)
    end

    if Cfg.MaxSentences and Cfg.MaxSentences > 0 then
        Result = GMM.AI.LimitSentences(Result, Cfg.MaxSentences)
    end

    Result = string.gsub(Result, " +", " ")
    Result = string.Trim(Result)

    if GMM.AI.IsRefusal(Result) then
        return ""
    end

    return Result
end

-- ----------------------------------------------------------------------
-- КОНСТРУКТОР ПРОМПТОВ (PROMPT BUILDER)
-- ----------------------------------------------------------------------

local PromptMeta = {}
PromptMeta.__index = PromptMeta

function PromptMeta:SetSystem(Str)
    self.SystemText = tostring(Str or "")
    return self
end

function PromptMeta:SetTask(Str)
    self.TaskText = tostring(Str or "")
    return self
end

function PromptMeta:SetFormat(Str)
    self.FormatText = tostring(Str or "")
    return self
end

function PromptMeta:SetTemperature(Temp)
    self.Temperature = tonumber(Temp) or 1.05
    return self
end

function PromptMeta:AddContext(KeyOrText, Value)
    if Value ~= nil then
        self.ContextList[#self.ContextList + 1] = tostring(KeyOrText) .. ": " .. tostring(Value)
    else
        self.ContextList[#self.ContextList + 1] = tostring(KeyOrText)
    end
    return self
end

function PromptMeta:AddHistory(SpeakerOrText, OptionalText)
    if OptionalText ~= nil then
        self.HistoryList[#self.HistoryList + 1] = tostring(SpeakerOrText) .. ": " .. tostring(OptionalText)
    else
        self.HistoryList[#self.HistoryList + 1] = tostring(SpeakerOrText)
    end
    return self
end

function PromptMeta:SetSeed(SeedNum)
    self.Seed = tonumber(SeedNum)
    return self
end

function PromptMeta:SetMaxBytes(Num)
    self.MaxBytes = tonumber(Num) or 0
    return self
end

function PromptMeta:SetUnlimited(BoolVal)
    self.Unlimited = (BoolVal == true)
    return self
end

function PromptMeta:Build()
    local SystemPart = GMM.AI.SanitizeText(self.SystemText)
    local FormatPart = GMM.AI.SanitizeText(self.FormatText)
    local TaskPart   = GMM.AI.SanitizeText(self.TaskText)

    local CoreSegments = {}
    if SystemPart ~= "" then
        CoreSegments[#CoreSegments + 1] = SystemPart
    end
    if FormatPart ~= "" then
        CoreSegments[#CoreSegments + 1] = "Формат ответа: " .. FormatPart
    end
    if TaskPart ~= "" then
        CoreSegments[#CoreSegments + 1] = "Ввод: " .. TaskPart
    end

    local CorePrompt = table.concat(CoreSegments, " ")

    if self.Unlimited or (self.MaxBytes and self.MaxBytes <= 0) then
        local FullPrompt = CorePrompt

        if #self.ContextList > 0 then
            FullPrompt = FullPrompt .. " [Обстановка: " .. table.concat(self.ContextList, "; ") .. "]"
        end

        if #self.HistoryList > 0 then
            FullPrompt = FullPrompt .. " [История: " .. table.concat(self.HistoryList, " | ") .. "]"
        end

        return FullPrompt
    end

    local LimitBytes = self.MaxBytes or DefaultSafeEncodedBytes
    local BaseEncoded = string.len(GMM.AI.URLEncode(CorePrompt))
    local BudgetLeft  = LimitBytes - BaseEncoded

    local ContextString = ""
    if #self.ContextList > 0 and BudgetLeft > 180 then
        local CtxRaw = " [Обстановка: " .. table.concat(self.ContextList, "; ") .. "]"
        local CtxEncLen = string.len(GMM.AI.URLEncode(CtxRaw))
        if CtxEncLen <= (BudgetLeft - 120) then
            ContextString = CtxRaw
            BudgetLeft = BudgetLeft - CtxEncLen
        end
    end

    local HistoryString = ""
    if #self.HistoryList > 0 and BudgetLeft > 180 then
        local IncludedHistory = {}
        local HIdx = #self.HistoryList

        while HIdx >= 1 do
            local Item = GMM.AI.SanitizeText(self.HistoryList[HIdx])
            if Item ~= "" then
                local Candidate = Item .. " | "
                local CandLen = string.len(GMM.AI.URLEncode(Candidate))
                if CandLen < (BudgetLeft - 60) then
                    table.insert(IncludedHistory, 1, Item)
                    BudgetLeft = BudgetLeft - CandLen
                else
                    break
                end
            end
            HIdx = HIdx - 1
        end

        if #IncludedHistory > 0 then
            HistoryString = " [История: " .. table.concat(IncludedHistory, " | ") .. "]"
        end
    end

    return CorePrompt .. ContextString .. HistoryString
end

function GMM.AI.NewPrompt()
    local PromptObj = {
        SystemText  = "",
        TaskText    = "",
        FormatText  = "",
        ContextList = {},
        HistoryList = {},
        Seed        = nil,
        Temperature = 1.05,
        MaxBytes    = DefaultSafeEncodedBytes,
        Unlimited   = false
    }
    return setmetatable(PromptObj, PromptMeta)
end

function GMM.AI.QuickPrompt(SystemText, TaskText, FormatText)
    local P = GMM.AI.NewPrompt()
    P:SetSystem(SystemText)
    P:SetTask(TaskText)
    P:SetFormat(FormatText)
    return P
end

function GMM.AI.FormatChatHistory(HistoryArray, MaxCount)
    if not istable(HistoryArray) then return {} end
    local Out = {}
    local StartIdx = 1
    if MaxCount and #HistoryArray > MaxCount then
        StartIdx = #HistoryArray - MaxCount + 1
    end

    local I = StartIdx
    while I <= #HistoryArray do
        local Item = HistoryArray[I]
        if type(Item) == "table" then
            local Who  = Item.Nick or Item.Speaker or "Некто"
            local What = Item.Text or Item.Message or ""
            Out[#Out + 1] = Who .. ": " .. What
        elseif Item ~= nil then
            Out[#Out + 1] = tostring(Item)
        end
        I = I + 1
    end
    return Out
end

function GMM.AI.FormatPrompt(Data)
    if type(Data) == "table" and getmetatable(Data) == PromptMeta then
        return Data:Build()
    end

    if type(Data) == "string" then
        return GMM.AI.SanitizeText(Data)
    end

    if type(Data) ~= "table" then
        return GMM.AI.SanitizeText(tostring(Data or ""))
    end

    local P = GMM.AI.NewPrompt()
    if Data.System      then P:SetSystem(Data.System) end
    if Data.Task        then P:SetTask(Data.Task) end
    if Data.Format      then P:SetFormat(Data.Format) end
    if Data.Seed        then P:SetSeed(Data.Seed) end
    if Data.Temperature then P:SetTemperature(Data.Temperature) end
    if Data.MaxBytes    then P:SetMaxBytes(Data.MaxBytes) end
    if Data.Unlimited ~= nil then P:SetUnlimited(Data.Unlimited) end

    if istable(Data.Context) then
        for K, V in pairs(Data.Context) do
            P:AddContext(K, V)
        end
    elseif Data.Context then
        P:AddContext(tostring(Data.Context))
    end

    if istable(Data.History) then
        for I = 1, #Data.History do
            P:AddHistory(Data.History[I])
        end
    end

    return P:Build()
end

local function IsDebug()
    return GMM ~= nil and GMM.ConVars ~= nil and isfunction(GMM.ConVars.GetBool) and GMM.ConVars.GetBool("ai_debug")
end

-- ======================================================================
-- СЕРВЕР (SERVER)
-- ======================================================================
if SERVER then
    util.AddNetworkString(NetRequest)
    util.AddNetworkString(NetResponse)
    util.AddNetworkString(NetDebugStatus)

    local RequestCounter     = 0
    local PendingRequests    = {}
    local ActivePlayerBusy   = {}
    local CooldownDuration   = 45.0
    local CooldownUntil      = 0
    local ActiveRunningReq   = nil

    local DefaultTimeout     = 12.0
    local HardMaxAttempts    = 50
    local SoftMaxAttempts    = 5

    local function GetCooldownRemaining()
        local Rem = CooldownUntil - CurTime()
        if Rem < 0 then return 0 end
        return Rem
    end

    function GMM.AI.GetCooldownRemaining()
        return GetCooldownRemaining()
    end

    function GMM.AI.CanRequest()
        return GetCooldownRemaining() <= 0 and (ActiveRunningReq == nil or ActiveRunningReq.Finished)
    end

    function GMM.AI.GetStatus()
        if ActiveRunningReq ~= nil and not ActiveRunningReq.Finished then
            return "REQUESTING"
        end
        if GetCooldownRemaining() > 0 then
            return "COOLDOWN"
        end
        return "IDLE"
    end

    local function BroadcastDebugStatus(StatusCode, CooldownSec, DetailText)
        net.Start(NetDebugStatus)
        net.WriteUInt(StatusCode, 4)
        net.WriteFloat(math.max(CooldownSec or 0, 0))
        net.WriteString(string.sub(tostring(DetailText or ""), 1, 128))
        net.Broadcast()
    end

    local function GetHumanPlayers()
        local Humans = {}
        local All = player.GetAll()
        for i = 1, #All do
            local Ply = All[i]
            if IsValid(Ply) and not Ply:IsBot() then
                Humans[#Humans + 1] = Ply
            end
        end
        return Humans
    end

    local function PickCandidatePlayer(TriedMap)
        local Humans = GetHumanPlayers()
        if #Humans == 0 then return nil end

        for i = 1, #Humans do
            local Ply = Humans[i]
            if not ActivePlayerBusy[Ply] and not TriedMap[Ply] then
                return Ply
            end
        end

        for i = 1, #Humans do
            local Ply = Humans[i]
            if not ActivePlayerBusy[Ply] then
                return Ply
            end
        end

        return nil
    end

    local function DispatchNextAttempt(Req)
        if Req.Finished then return end

        Req.CurrentAttempt = Req.CurrentAttempt + 1

        if Req.CurrentAttempt > Req.MaxAttempts then
            Req.Finished = true
            ActiveRunningReq = nil
            PendingRequests[Req.Id] = nil

            if Req.AssignedPly and IsValid(Req.AssignedPly) then
                ActivePlayerBusy[Req.AssignedPly] = nil
            end

            print("[GMM] [ERROR] AI REQUEST #" .. Req.Id .. " EXHAUSTED ALL ATTEMPTS (" .. Req.MaxAttempts .. ")")
            BroadcastDebugStatus(StatusError, GetCooldownRemaining(), "EXHAUSTED ALL ATTEMPTS")

            if isfunction(Req.Callback) then
                Req.Callback(false, "EXHAUSTED_ALL_ATTEMPTS")
            end
            return
        end

        local Candidate = PickCandidatePlayer(Req.TriedPlayers)
        if not IsValid(Candidate) then
            timer.Simple(1.0, function()
                if not Req.Finished then
                    DispatchNextAttempt(Req)
                end
            end)
            return
        end

        Req.AssignedPly = Candidate
        Req.TriedPlayers[Candidate] = true
        ActivePlayerBusy[Candidate] = Req.Id
        Req.ExpiresAt = CurTime() + DefaultTimeout

        local PromptWithSalt = Req.Prompt .. " [v:" .. tostring(Req.Salt) .. "]"
        local EncodedPrompt  = GMM.AI.URLEncode(PromptWithSalt)

        local QueryParams = {
            "seed=" .. tostring(Req.Seed),
            "cache=false",
            "temperature=" .. string.format("%.2f", Req.Temperature),
            "_cb=" .. tostring(math.floor(CurTime() * 100)) .. tostring(math.random(100, 999))
        }

        if Req.Model and Req.Model ~= "" then
            QueryParams[#QueryParams + 1] = "model=" .. GMM.AI.URLEncode(Req.Model)
        end

        local FullUrl = "https://text.pollinations.ai/" .. EncodedPrompt .. "?" .. table.concat(QueryParams, "&")

        if IsDebug() then
            local TargetNick = IsValid(Candidate) and Candidate:Nick() or "UNKNOWN"
            print("[GMM] [AI] [" .. Req.Id .. "] [Prompt] " .. tostring(Req.Prompt))
            print("отправлено: " .. TargetNick)
        end

        net.Start(NetRequest)
        net.WriteUInt(Req.Id, 16)
        net.WriteString(FullUrl)
        net.Send(Candidate)
    end

    function GMM.AI.Ask(PromptData, Callback, RetryUntilSuccess, Model, CustomSeed)
        local CooldownLeft = GetCooldownRemaining()
        if CooldownLeft > 0 then
            local WarnMsg = string.format("COOLDOWN_ACTIVE (%.1fs LEFT)", CooldownLeft)
            if isfunction(Callback) then
                Callback(false, WarnMsg)
            end
            return false
        end

        if ActiveRunningReq ~= nil and not ActiveRunningReq.Finished then
            if isfunction(Callback) then
                Callback(false, "REQUEST_ALREADY_RUNNING")
            end
            return false
        end

        local FinalPrompt = GMM.AI.FormatPrompt(PromptData)

        if FinalPrompt == nil or string.Trim(FinalPrompt) == "" then
            if isfunction(Callback) then
                Callback(false, "EMPTY_PROMPT")
            end
            return false
        end

        local ResolvedSeed = CustomSeed
        local ResolvedTemp = 1.05

        if istable(PromptData) then
            if ResolvedSeed == nil and PromptData.Seed ~= nil then
                ResolvedSeed = PromptData.Seed
            end
            if PromptData.Temperature ~= nil then
                ResolvedTemp = PromptData.Temperature
            end
        end

        if ResolvedSeed == nil then
            ResolvedSeed = math.random(1, 99999999)
        end

        local Humans = GetHumanPlayers()
        if #Humans == 0 then
            print("[GMM] [WARN] AI REQUEST ABORTED: NO HUMAN PLAYERS ONLINE")
            BroadcastDebugStatus(StatusError, GetCooldownRemaining(), "NO HUMAN PLAYERS ONLINE")
            if isfunction(Callback) then
                Callback(false, "NO_PLAYERS")
            end
            return false
        end

        RequestCounter = (RequestCounter % 65000) + 1
        local ReqId = RequestCounter

        local MaxTries = RetryUntilSuccess and HardMaxAttempts or SoftMaxAttempts

        local Req = {
            Id             = ReqId,
            Prompt         = FinalPrompt,
            Callback       = Callback,
            Model          = Model,
            Seed           = ResolvedSeed,
            Temperature    = ResolvedTemp,
            Salt           = GenerateSalt(),
            MaxAttempts    = MaxTries,
            CurrentAttempt = 0,
            TriedPlayers   = {},
            AssignedPly    = nil,
            ExpiresAt      = 0,
            Finished       = false
        }

        PendingRequests[ReqId] = Req
        ActiveRunningReq       = Req

        local CleanPrompt = string.gsub(FinalPrompt, "\n", " ")
        if string.len(CleanPrompt) > 32 then
            CleanPrompt = string.sub(CleanPrompt, 1, 32) .. "..."
        end

        BroadcastDebugStatus(StatusBusy, 0, CleanPrompt)

        DispatchNextAttempt(Req)
        return true
    end

    net.Receive(NetResponse, function(Len, Ply)
        local ReqId   = net.ReadUInt(16)
        local Success = net.ReadBool()
        local Content = net.ReadString()

        local Req = PendingRequests[ReqId]
        if not Req or Req.Finished then return end
        if Req.AssignedPly ~= Ply then return end

        ActivePlayerBusy[Ply] = nil

        -- Проверка на отказ цензуры нейросети
        if Success and GMM.AI.IsRefusal(Content) then
            Success = false
            Content = "AI_REFUSAL_FILTERED"
        end

        if Success then
            Content = GMM.AI.CleanResponse(Content)
            if Content == "" or GMM.AI.IsRefusal(Content) then
                Success = false
            end
        end

        if IsDebug() then
            local SenderNick = IsValid(Ply) and Ply:Nick() or "UNKNOWN"
            if Success and Content and Content ~= "" then
                print("[GMM] [AI] [" .. ReqId .. "] [Result] " .. tostring(Content))
                print("получено от: " .. SenderNick)
            else
                print("[GMM] [AI] [" .. ReqId .. "] [Rejected/Refusal: " .. tostring(Content) .. "]")
                print("получено от: " .. SenderNick)
            end
        end

        if Success and Content and Content ~= "" then
            Req.Finished     = true
            ActiveRunningReq = nil
            PendingRequests[ReqId] = nil

            CooldownUntil = CurTime() + CooldownDuration
            BroadcastDebugStatus(StatusSuccess, CooldownDuration, "SUCCESS (" .. string.len(Content) .. " BYTES)")

            if isfunction(Req.Callback) then
                Req.Callback(true, Content)
            end
        else
            DispatchNextAttempt(Req)
        end
    end)

    timer.Create("gmm_ai_watchdog", 1.0, 0, function()
        local Now = CurTime()
        for Id, Req in pairs(PendingRequests) do
            if not Req.Finished and Req.ExpiresAt > 0 and Now > Req.ExpiresAt then
                print("[GMM] [WARN] AI REQUEST #" .. Id .. " TIMED OUT ON PLAYER: " .. (IsValid(Req.AssignedPly) and Req.AssignedPly:Nick() or "UNKNOWN"))
                if IsValid(Req.AssignedPly) then
                    ActivePlayerBusy[Req.AssignedPly] = nil
                end
                Req.AssignedPly = nil
                DispatchNextAttempt(Req)
            end
        end
    end)

    hook.Add("PlayerDisconnected", "gmm_ai_player_disconnect", function(Ply)
        local BusyReqId = ActivePlayerBusy[Ply]
        ActivePlayerBusy[Ply] = nil

        if BusyReqId ~= nil then
            local Req = PendingRequests[BusyReqId]
            if Req ~= nil and not Req.Finished and Req.AssignedPly == Ply then
                Req.AssignedPly = nil
                DispatchNextAttempt(Req)
            end
        end
    end)

    concommand.Add("gmm_ai_ask", function(Ply, Cmd, Args, ArgStr)
        local CooldownLeft = GetCooldownRemaining()
        if CooldownLeft > 0 then
            local CooldownMsg = string.format("[GMM] [WARN] AI IS ON COOLDOWN. PLEASE WAIT %.1f SECONDS.", CooldownLeft)
            if IsValid(Ply) then
                Ply:PrintMessage(HUD_PRINTCONSOLE, CooldownMsg .. "\n")
            else
                print(CooldownMsg)
            end
            return
        end

        if ActiveRunningReq ~= nil and not ActiveRunningReq.Finished then
            local BusyMsg = "[GMM] [WARN] AI REQUEST IS ALREADY IN PROGRESS. PLEASE WAIT."
            if IsValid(Ply) then
                Ply:PrintMessage(HUD_PRINTCONSOLE, BusyMsg .. "\n")
            else
                print(BusyMsg)
            end
            return
        end

        local Prompt = string.Trim(ArgStr or "")
        if Prompt == "" then
            local UsageMsg = "[GMM] [WARN] USAGE: gmm_ai_ask <PROMPT>"
            if IsValid(Ply) then
                Ply:PrintMessage(HUD_PRINTCONSOLE, UsageMsg .. "\n")
            else
                print(UsageMsg)
            end
            return
        end

        local StartMsg = "[GMM] [STATUS] AI QUERY DISPATCHED. WAITING FOR RESPONSE..."
        if IsValid(Ply) then
            Ply:PrintMessage(HUD_PRINTCONSOLE, StartMsg .. "\n")
        else
            print(StartMsg)
        end

        GMM.AI.Ask(Prompt, function(Success, Result)
            local ReplyMsg = ""
            if Success then
                ReplyMsg = "[GMM] [STATUS] AI RESPONSE RECEIVED:\n" .. tostring(Result)
            else
                ReplyMsg = "[GMM] [ERROR] AI QUERY FAILED: " .. tostring(Result)
            end

            if IsValid(Ply) then
                Ply:PrintMessage(HUD_PRINTCONSOLE, ReplyMsg .. "\n")
            else
                print(ReplyMsg)
            end
        end, false)
    end)
end

-- ======================================================================
-- КЛИЕНТ (CLIENT)
-- ======================================================================
if CLIENT then
    GMM.AI.DebugState = GMM.AI.DebugState or {
        Code          = StatusIdle,
        Detail        = "",
        BusyStartTime = 0,
        ExpiresAt     = 0
    }

    function GMM.AI.GetCooldownRemaining()
        local Rem = GMM.AI.DebugState.ExpiresAt - CurTime()
        if Rem < 0 then return 0 end
        return Rem
    end

    function GMM.AI.CanRequest()
        return GMM.AI.GetCooldownRemaining() <= 0 and GMM.AI.DebugState.Code ~= StatusBusy
    end

    function GMM.AI.GetStatus()
        local Code = GMM.AI.DebugState.Code
        if Code == StatusBusy then return "REQUESTING" end
        if Code == StatusSuccess then
            if CurTime() < GMM.AI.DebugState.ExpiresAt then
                return "COOLDOWN"
            else
                return "IDLE"
            end
        end
        if Code == StatusError then return "ERROR" end
        return "IDLE"
    end

    net.Receive(NetDebugStatus, function()
        local Code     = net.ReadUInt(4)
        local Cooldown = net.ReadFloat()
        local Detail   = net.ReadString()
        local Now      = CurTime()

        GMM.AI.DebugState.Code   = Code
        GMM.AI.DebugState.Detail = Detail

        if Code == StatusBusy then
            GMM.AI.DebugState.BusyStartTime = Now
            if Cooldown > 0 then
                GMM.AI.DebugState.ExpiresAt = Now + Cooldown
            end
        elseif Code == StatusSuccess then
            GMM.AI.DebugState.BusyStartTime = 0
            if Cooldown > 0 then
                GMM.AI.DebugState.ExpiresAt = Now + Cooldown
            else
                GMM.AI.DebugState.ExpiresAt = Now + 45.0
            end
        elseif Code == StatusError then
            GMM.AI.DebugState.BusyStartTime = 0
            if Cooldown > 0 then
                GMM.AI.DebugState.ExpiresAt = Now + Cooldown
            else
                GMM.AI.DebugState.ExpiresAt = 0
            end
        elseif Code == StatusIdle then
            GMM.AI.DebugState.BusyStartTime = 0
            GMM.AI.DebugState.ExpiresAt     = 0
        end
    end)

    net.Receive(NetRequest, function()
        local ReqId = net.ReadUInt(16)
        local Url   = net.ReadString()

        http.Fetch(Url,
                function(Body, Length, Headers, StatusCode)
                    local IsOk = (StatusCode == 200) and (Body ~= nil) and (#Body > 0)
                    local SafeBody = Body or ""

                    if #SafeBody > 60000 then
                        SafeBody = string.sub(SafeBody, 1, 60000)
                    end

                    if GMM.AI.IsRefusal(SafeBody) then
                        IsOk = false
                        SafeBody = ""
                    else
                        SafeBody = GMM.AI.CleanResponse(SafeBody)
                        if SafeBody == "" then
                            IsOk = false
                        end
                    end

                    net.Start(NetResponse)
                    net.WriteUInt(ReqId, 16)
                    net.WriteBool(IsOk)
                    net.WriteString(SafeBody)
                    net.SendToServer()
                end,
                function(Error)
                    net.Start(NetResponse)
                    net.WriteUInt(ReqId, 16)
                    net.WriteBool(false)
                    net.WriteString(tostring(Error))
                    net.SendToServer()
                end
        )
    end)
end