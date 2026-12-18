-- HEADLESS SMOKE TEST FOR ANOMALY DISABLE TOGGLE (SERVER + CLIENT NET FORMAT).

local Root = arg[1] or "."

if math.Rand == nil then
    math.Rand = function(MinVal, MaxVal) return MinVal + (MaxVal - MinVal) * math.random() end
end
if math.Clamp == nil then
    math.Clamp = function(Value, MinVal, MaxVal)
        if Value < MinVal then return MinVal end
        if Value > MaxVal then return MaxVal end
        return Value
    end
end

local function NewBaseEnv(IsServer)
    local Env = setmetatable({}, {__index = _G})
    Env.SERVER = IsServer
    Env.CLIENT = not IsServer
    Env.isfunction = function(v) return type(v) == "function" end
    Env.isstring = function(v) return type(v) == "string" end
    Env.isbool = function(v) return type(v) == "boolean" end
    Env.istable = function(v) return type(v) == "table" end
    Env.isnumber = function(v) return type(v) == "number" end
    Env.IsValid = function(v) return v ~= nil and v ~= false end
    return Env
end

local function RunServer()
    local Env = NewBaseEnv(true)
    local CvarValue = 0
    local CvarCallbacks = {}
    local Receivers = {}
    local NetQueue = {}
    local Broadcasts = 0
    local BroadcastLog = {}
    Env.BroadcastLog = BroadcastLog

    Env.GMM = {}
    Env.GMM.Func = {
        FullDisableAnomalies = function() return false end,
        DoAnomalies = function() return true end
    }
    Env.FCVAR_ARCHIVE = 128
    Env.FCVAR_REPLICATED = 8192

    local FakeCvar = {}
    FakeCvar.GetInt = function(self) return CvarValue end
    FakeCvar.SetInt = function(self, v)
        local Old = CvarValue
        CvarValue = v
        for _, Cb in ipairs(CvarCallbacks) do Cb("gmm_anomaly_disabled", tostring(Old), tostring(CvarValue)) end
    end

    Env.CreateConVar = function(Name, Default, Flags, Help) return FakeCvar end
    Env.util = {AddNetworkString = function() end}
    local Clock = 1.0
    Env.CurTime = function() return Clock end
    Env.SetClock = function(Value) Clock = Value end
    Env.hook = {Add = function(Name, Id, Cb) Env.ServerHooks = Env.ServerHooks or {}; Env.ServerHooks[Name] = Cb end, Remove = function() end}
    Env.timer = {
        Create = function(Name, Interval, Reps, Cb)
            if Name == "gmm_AnomalyTimer" then Env.AnomalyTimerCb = Cb end
            if Name == "gmm_Anomaly_SilenceExpire" then Env.SilenceExpireCb = Cb end
        end,
        Remove = function() end
    }
    Env.cvars = {AddChangeCallback = function(Name, Cb, Id) CvarCallbacks[#CvarCallbacks + 1] = Cb end}
    Env.concommand = {Add = function() end}
    Env.player = {GetAll = function() return {} end}
    Env.game = {SinglePlayer = function() return true end}

    Env.net = {
        Receive = function(Name, Cb) Receivers[Name] = Cb end,
        Start = function(Name) NetQueue = {Name = Name, Values = {}} end,
        WriteString = function(v) NetQueue.Values[#NetQueue.Values + 1] = {"string", v} end,
        WriteUInt = function(v, bits)
            if type(v) ~= "number" or v < 0 or v >= 4294967296 then error("BAD UINT: " .. tostring(v)) end
            NetQueue.Values[#NetQueue.Values + 1] = {"uint", v, bits}
        end,
        WriteFloat = function(v) NetQueue.Values[#NetQueue.Values + 1] = {"float", v} end,
        WriteBool = function(v) NetQueue.Values[#NetQueue.Values + 1] = {"bool", v} end,
        Send = function() end,
        Broadcast = function()
            Broadcasts = Broadcasts + 1
            Env.LastBroadcast = NetQueue
            BroadcastLog[#BroadcastLog + 1] = NetQueue
        end
    }

    local Chunk = assert(loadfile(Root .. "/lua/gmm/shared/anomalies.lua"))
    setfenv(Chunk, Env)
    Chunk()

    local SilenceTitle = Env.GMM.Anomaly.SilenceTitle
    assert(type(SilenceTitle) == "string" and SilenceTitle ~= "" and SilenceTitle ~= "ТИШИНА", "SILENCE TITLE MUST BE DISTORTED")

    local SilenceChunk = assert(loadfile(Root .. "/lua/gmm/server/anomalies/silence.lua"))
    setfenv(SilenceChunk, Env)
    SilenceChunk()

    for i = 1, #Env.GMM.Anomaly.List do
        local Key = Env.GMM.Anomaly.List[i][2]
        if Env.GMM_S.Anomaly[Key] == nil then
            Env.GMM_S.Anomaly[Key] = function() end
        end
    end

    local FakePlayer = {
        IsListenServerHost = function() return true end,
        IsSuperAdmin = function() return false end,
        IsAdmin = function() return false end,
        Nick = function() return "TEST" end
    }

    local Handler = assert(Receivers["gmm_AnomalyToggleDisabled"], "NO TOGGLE RECEIVER")
    assert(Env.GMM.Anomaly.GetDisabledMask() == 0, "INITIAL MASK NOT 0")

    local function Toggle(Key)
        local ReadQueue = {Key}
        Env.net.ReadString = function() local v = table.remove(ReadQueue, 1); return v or "" end
        Handler(0, FakePlayer)
    end

    Toggle("PlaySound")
    assert(Env.GMM.Anomaly.GetDisabledMask() == 1, "MASK NOT 1 AFTER TOGGLE: " .. tostring(Env.GMM.Anomaly.GetDisabledMask()))
    assert(Env.GMM.Anomaly.IsDisabled("PlaySound") == true, "PLAYSOUND SHOULD BE DISABLED")
    assert(Env.GMM.Anomaly.IsDisabled("Shake") == false, "SHAKE SHOULD BE ENABLED")
    assert(#Env.GMM.Anomaly.GetActiveList() == 9, "ACTIVE LIST SHOULD BE 9")

    local Random = Env.GMM_S.Anomaly.GetRandom()
    for i = 1, 500 do
        assert(Random ~= Env.GMM_S.Anomaly.PlaySound, "DISABLED ANOMALY PICKED")
        Random = Env.GMM_S.Anomaly.GetRandom()
    end

    Toggle("RenderGlitch")
    local Expected = 513
    assert(Env.GMM.Anomaly.GetDisabledMask() == Expected, "MASK NOT 513: " .. tostring(Env.GMM.Anomaly.GetDisabledMask()))

    Toggle("PlaySound")
    assert(Env.GMM.Anomaly.GetDisabledMask() == 512, "MASK NOT 512: " .. tostring(Env.GMM.Anomaly.GetDisabledMask()))

    Toggle("RenderGlitch")
    assert(Env.GMM.Anomaly.GetDisabledMask() == 0, "MASK NOT 0 AFTER UNTOGGLE")

    Env.GMM_S.Func.SetAnomalyDisabledMask(1023)
    assert(Env.GMM.Anomaly.GetDisabledMask() == 1023, "SET MASK FAILED")
    assert(Env.GMM_S.Func.GetAnomalyStatus() == "AllDisabled", "STATUS NOT ALLDISABLED")
    local NilRandom = Env.GMM_S.Anomaly.GetRandom()
    assert(NilRandom == nil, "RANDOM SHOULD BE NIL WHEN ALL DISABLED")

    local NoticePacket = nil
    for i = 1, #BroadcastLog do
        if BroadcastLog[i].Name == "gmm_AnomalyNotice" then
            NoticePacket = BroadcastLog[i]
        end
    end
    assert(NoticePacket ~= nil, "NO ALL-DISABLED NOTICE BROADCAST")
    assert(type(NoticePacket.Values[1][2]) == "string" and string.find(NoticePacket.Values[1][2], SilenceTitle, 1, true) ~= nil, "NOTICE TEXT MISSING SILENCE TITLE")
    Env.NoticePacket = NoticePacket

    Env.GMM_S.Anomaly.PlaySound = function() end
    local Ok, Text = Env.GMM_S.Func.FireAnomalyByKey("PlaySound", "TEST")
    assert(Ok == true, "MANUAL FIRE BY KEY MUST WORK WHILE DISABLED: " .. tostring(Text))

    local SilenceOk = Env.GMM_S.Func.FireSilence()
    assert(SilenceOk == true, "FIRE SILENCE FAILED")
    assert(Env.GMM_S.AnomalyState.LastKey == "Silence", "SILENCE LAST KEY WRONG")
    assert(Env.GMM_S.AnomalyState.LastTitle == SilenceTitle, "SILENCE LAST TITLE WRONG")
    assert(Env.GMM_S.AnomalyState.LastSource == "Silence", "SILENCE LAST SOURCE WRONG")
    assert(Env.GMM_S.Anomaly.SilenceState.Active == true and Env.GMM_S.Anomaly.SilenceState.Level == 1, "SILENCE SERVER STATE WRONG")

    local TimerCb = assert(Env.AnomalyTimerCb, "NO ANOMALY TIMER CALLBACK")
    Env.SetClock((Env.GMM_S.AnomalyState.NextTick or 0) + 0.05)
    Env.GMM_S.AnomalyState.LastKey = ""
    TimerCb()
    assert(Env.GMM_S.AnomalyState.LastKey == "Silence", "ALL-DISABLED TIMER DID NOT FIRE SILENCE")
    assert(Env.GMM_S.AnomalyState.LastTitle == SilenceTitle, "TIMER SILENCE LAST TITLE WRONG")
    assert(Env.GMM_S.AnomalyState.LastSource == "Silence", "TIMER SILENCE LAST SOURCE WRONG")
    assert(Env.GMM_S.Anomaly.SilenceState.Level == 2, "SILENCE LEVEL DID NOT ADVANCE")

    local SilencePacket = nil
    for i = 1, #BroadcastLog do
        if BroadcastLog[i].Name == "gmm_Anomaly_Silence" then
            SilencePacket = BroadcastLog[i]
        end
    end
    assert(SilencePacket ~= nil, "NO SILENCE BROADCAST")
    assert(SilencePacket.Values[1][1] == "bool" and SilencePacket.Values[1][2] == true, "SILENCE PACKET NOT ACTIVE")
    assert(SilencePacket.Values[2][1] == "uint" and SilencePacket.Values[2][2] == 2, "SILENCE PACKET LEVEL WRONG")
    assert(SilencePacket.Values[3][1] == "float" and tonumber(SilencePacket.Values[3][2]) > 0, "SILENCE PACKET DURATION WRONG")
    Env.SilencePacket = SilencePacket

    local ExpireCb = assert(Env.SilenceExpireCb, "NO SILENCE EXPIRE CALLBACK")
    local ExpireAt = Env.GMM_S.Anomaly.SilenceState.ExpireAt
    Env.SetClock(ExpireAt + 0.6)
    ExpireCb()
    assert(Env.GMM_S.Anomaly.SilenceState.Active == false, "SILENCE SERVER STATE DID NOT EXPIRE")
    local OffPacket = BroadcastLog[#BroadcastLog]
    assert(OffPacket.Name == "gmm_Anomaly_Silence" and OffPacket.Values[1][2] == false, "SILENCE OFF BROADCAST MISSING")
    Env.SilenceOffPacket = OffPacket

    Env.GMM_S.Func.SendAnomalyState(nil, true)
    return Env
end

local function RunClient(ServerEnv)
    local Env = NewBaseEnv(false)
    local Receivers = {}
    local Hooks = {}
    local ReadQueue = {}
    local ChatLog = {}
    local EmitLog = {}
    local DrawLog = {}
    local HorrorCalls = {}
    local Stopped = false

    Env.GMM = {
        Anomaly = { SilenceTitle = ServerEnv.GMM.Anomaly.SilenceTitle },
        Horror = {
            SetSilence = function(Active, Level)
                HorrorCalls[#HorrorCalls + 1] = { Active = Active, Level = Level }
            end
        }
    }
    Env.GMM_C = {}
    Env.Clock = 5.0
    Env.RealTime = function() return Env.Clock end
    Env.file = {Exists = function() return false end, IsDir = function() return true end, Read = function() end, Write = function() end}
    Env.net = {
        Receive = function(Name, Cb) Receivers[Name] = Cb end,
        Start = function() end,
        WriteBool = function() end,
        SendToServer = function() end,
        ReadString = function() local v = table.remove(ReadQueue, 1); return v or "" end,
        ReadFloat = function() local v = table.remove(ReadQueue, 1); return v or 0 end,
        ReadUInt = function() local v = table.remove(ReadQueue, 1); return v or 0 end,
        ReadBool = function() local v = table.remove(ReadQueue, 1); return v or false end
    }
    Env.timer = {Create = function() end, Simple = function() end}
    Env.hook = {Add = function(Name, Id, Cb) Hooks[Name] = Cb end}
    Env.concommand = {Add = function() end}
    Env.chat = {AddText = function(...)
        local Parts = {}
        local Args = {...}
        for i = 1, #Args do
            if type(Args[i]) == "string" then Parts[#Parts + 1] = Args[i] end
        end
        ChatLog[#ChatLog + 1] = table.concat(Parts)
    end}
    Env.Color = function(r, g, b, a) return {r = r or 255, g = g or 255, b = b or 255, a = a or 255} end
    Env.surface = {
        CreateFont = function() end,
        SetDrawColor = function() end,
        DrawRect = function() end,
        PlaySound = function() end,
        SetFont = function() end,
        GetTextSize = function() return 30 end
    }
    Env.RunConsoleCommand = function(Cmd)
        if Cmd == "stopsound" then Stopped = true end
    end
    Env.LocalPlayer = function()
        return {
            GetPos = function() return Env.Vector(0, 0, 0) end,
            EmitSound = function(self, ...) EmitLog[#EmitLog + 1] = {...} end
        }
    end
    Env.DrawColorModify = function() end
    Env.ScrW = function() return 1920 end
    Env.ScrH = function() return 1080 end
    Env.draw = {SimpleText = function(Text, Font, X, Y, Col, AX, AY)
        DrawLog[#DrawLog + 1] = {Text = Text, Font = Font, X = X, Y = Y}
    end}
    Env.Vector = function(x, y, z)
        return {x = x or 0, y = y or 0, z = z or 0}
    end
    Env.Angle = function(p, y, r)
        return {p = p or 0, y = y or 0, r = r or 0}
    end
    Env.Matrix = function()
        local M = {}
        local Tx, Ty, Tz = 0, 0, 0
        local Sx, Sy, Sz = 1, 1, 1
        local Ap, Ay, Ar = 0, 0, 0
        M.SetTranslation = function(self, V) Tx, Ty, Tz = V.x, V.y, V.z end
        M.GetTranslation = function(self) return Env.Vector(Tx, Ty, Tz) end
        M.SetScale = function(self, V) Sx, Sy, Sz = V.x, V.y, V.z end
        M.GetScale = function(self) return Env.Vector(Sx, Sy, Sz) end
        M.SetAngles = function(self, A) Ap, Ay, Ar = A.p, A.y, A.r end
        M.GetAngles = function(self) return Env.Angle(Ap, Ay, Ar) end
        M.Identity = function(self) Tx, Ty, Tz, Sx, Sy, Sz, Ap, Ay, Ar = 0, 0, 0, 1, 1, 1, 0, 0, 0 end
        return M
    end
    local MatRegistry = {}
    Env.Material = function(Path)
        local Mat = MatRegistry[Path]
        if Mat ~= nil then return Mat end
        Mat = {
            Path = Path,
            Color = Env.Vector(1, 1, 1),
            Tf = Env.Matrix(),
            Tex = "tex:" .. tostring(Path),
            Writes = 0
        }
        Mat.GetName = function(self) return self.Path end
        Mat.IsError = function(self) return false end
        Mat.GetShader = function(self) return "LightmappedGeneric" end
        Mat.GetVector = function(self, Key) return self.Color end
        Mat.SetVector = function(self, Key, V) self.Color = V; self.Writes = self.Writes + 1 end
        Mat.GetMatrix = function(self, Key) return self.Tf end
        Mat.SetMatrix = function(self, Key, V) self.Tf = V; self.Writes = self.Writes + 1 end
        Mat.GetTexture = function(self, Key) return self.Tex end
        Mat.SetTexture = function(self, Key, V) self.Tex = V; self.Writes = self.Writes + 1 end
        MatRegistry[Path] = Mat
        return Mat
    end
    Env.MaterialRegistry = MatRegistry
    local World = {Materials = {"gmm_test/wall"}}
    World.GetMaterials = function(self) return self.Materials end
    Env.game = {
        GetMap = function() return "gmm_test_silence" end,
        GetWorld = function() return World end
    }
    Env.Entity = function(Index) return World end
    Env.ents = {FindInSphere = function() return {} end}
    Env.MATERIAL_FOG_LINEAR = 1
    Env.FogEnd = nil
    Env.FogDensity = nil
    Env.FogColor = nil
    Env.render = {
        FogMode = function() end,
        FogStart = function() end,
        FogEnd = function(Value) Env.FogEnd = Value end,
        FogMaxDensity = function(Value) Env.FogDensity = Value end,
        FogColor = function(R, G, B) Env.FogColor = {R = R, G = G, B = B} end
    }

    local Chunk = assert(loadfile(Root .. "/lua/gmm/shared/anomalies.lua"))
    setfenv(Chunk, Env)
    Chunk()

    local SilenceClientChunk = assert(loadfile(Root .. "/lua/gmm/client/anomaly_silence.lua"))
    setfenv(SilenceClientChunk, Env)
    SilenceClientChunk()

    local function FeedPacket(Packet)
        for _, Item in ipairs(Packet.Values) do
            if Item[1] == "string" then ReadQueue[#ReadQueue + 1] = Item[2]
            elseif Item[1] == "uint" or Item[1] == "float" then ReadQueue[#ReadQueue + 1] = Item[2]
            elseif Item[1] == "bool" then ReadQueue[#ReadQueue + 1] = Item[2] end
        end
    end

    local NoticeReceiver = assert(Receivers["gmm_AnomalyNotice"], "NO CLIENT NOTICE RECEIVER")
    FeedPacket(ServerEnv.NoticePacket)
    NoticeReceiver()
    assert(#ChatLog == 1 and string.find(ChatLog[1], Env.GMM.Anomaly.SilenceTitle, 1, true) ~= nil, "CLIENT NOTICE CHAT MISSING SILENCE TITLE")
    assert(string.find(ChatLog[1], "ТИШИНА", 1, true) == nil, "CLIENT NOTICE STILL CONTAINS PLAIN TITLE")

    local Packet = ServerEnv.LastBroadcast
    assert(Packet ~= nil and Packet.Name == "gmm_AnomalyState", "NO STATE BROADCAST CAPTURED")
    FeedPacket(Packet)

    local StateReceiver = assert(Receivers["gmm_AnomalyState"], "NO CLIENT STATE RECEIVER")
    StateReceiver()
    assert(Env.GMM_C.AnomalyState.DisabledMask == 1023, "CLIENT MASK DESYNC")
    assert(Env.GMM.Anomaly.GetDisabledMask() == 1023, "SHARED CLIENT MASK DESYNC")
    assert(Env.GMM_C.AnomalyState.Status == "AllDisabled", "CLIENT STATUS NOT ALLDISABLED")
    assert(#Env.GMM_C.AnomalyState.List == 10, "CLIENT LIST COUNT WRONG")

    ChatLog = {}
    local SilenceReceiver = assert(Receivers["gmm_Anomaly_Silence"], "NO CLIENT SILENCE RECEIVER")
    FeedPacket(ServerEnv.SilencePacket)
    SilenceReceiver()
    assert(Env.GMM_C.Silence.Active == true, "SILENCE CLIENT NOT ACTIVE")
    assert(Env.GMM_C.Silence.Level == 2, "SILENCE CLIENT LEVEL WRONG")
    assert(Stopped == true, "SILENCE DID NOT STOP SOUNDS")
    assert(#EmitLog == 1, "SILENCE WHISPER NOT EMITTED")
    assert(#ChatLog == 1 and string.find(ChatLog[1], Env.GMM.Anomaly.SilenceTitle, 1, true) ~= nil, "SILENCE CHAT TEXT MISSING")
    assert(string.find(ChatLog[1], "ТИШИНА", 1, true) == nil, "SILENCE CHAT STILL CONTAINS PLAIN TITLE")
    assert(#HorrorCalls == 1 and HorrorCalls[1].Active == true and HorrorCalls[1].Level == 2, "SILENCE DID NOT UPDATE HORROR LAYER")

    for i = 1, 4 do
        Env.Clock = Env.Clock + 0.25
        Hooks["Think"]()
    end
    assert(Env.GMM_C.Silence.FogAmount > 0.3 and Env.GMM_C.Silence.FogAmount <= 1, "SILENCE FOG DID NOT FADE IN")
    assert(Env.GMM_C.Silence.FogDistance < 6500 and Env.GMM_C.Silence.FogDistance > 1450, "SILENCE FOG DID NOT CLOSE")
    assert(Hooks["SetupWorldFog"] ~= nil, "NO SILENCE WORLD FOG HOOK")
    assert(Hooks["SetupWorldFog"]() == true, "SILENCE WORLD FOG NOT APPLIED")
    assert(Env.FogEnd ~= nil and Env.FogEnd > 0 and Env.FogEnd < 6500, "SILENCE FOG DISTANCE MISSING")
    assert(Env.FogColor ~= nil and Env.FogColor.R == 0 and Env.FogColor.G == 0 and Env.FogColor.B == 0, "SILENCE FOG NOT BLACK")
    assert(Hooks["SetupSkyboxFog"] ~= nil and Hooks["SetupSkyboxFog"](1) == true, "SILENCE SKY FOG NOT APPLIED")

    local GlitchMat = Env.MaterialRegistry["gmm_test/wall"]
    assert(GlitchMat ~= nil and GlitchMat.Writes > 0, "SILENCE TEXTURE GLITCH DID NOT TOUCH MATERIALS")
    assert(GlitchMat.Color.x < 0.95 and GlitchMat.Color.y < 0.95 and GlitchMat.Color.z < 0.97, "SILENCE MATERIAL NOT BLACK TINTED")

    Env.Clock = Env.Clock + 0.5
    Hooks["RenderScreenspaceEffects"]()
    Hooks["HUDPaint"]()
    local TitleDrawn = false
    for i = 1, #DrawLog do
        if DrawLog[i].Font == "gmm_Anomaly_Silence_Title" then TitleDrawn = true end
    end
    assert(TitleDrawn == true, "SILENCE DISTORTED TITLE NOT DRAWN")

    FeedPacket(ServerEnv.SilenceOffPacket)
    SilenceReceiver()
    assert(Env.GMM_C.Silence.Active == false, "SILENCE CLIENT DID NOT DEACTIVATE")
    assert(HorrorCalls[#HorrorCalls].Active == false, "SILENCE DID NOT DISABLE HORROR LAYER")
    for i = 1, 30 do
        Env.Clock = Env.Clock + 0.25
        Hooks["Think"]()
    end
    assert(Env.GMM_C.Silence.FogAmount <= 0.001, "SILENCE FOG DID NOT FADE OUT")
    assert(Env.GMM_C.Silence.Level == 0, "SILENCE LEVEL NOT RESET AFTER FADE")
    assert(Hooks["SetupWorldFog"]() == nil, "SILENCE FOG HOOK STILL ACTIVE AFTER FADE")
    assert(math.abs(GlitchMat.Color.x - 1) < 0.0001 and math.abs(GlitchMat.Color.y - 1) < 0.0001 and math.abs(GlitchMat.Color.z - 1) < 0.0001, "SILENCE MATERIAL TINT NOT RESTORED")
    assert(GlitchMat.Tex == "tex:gmm_test/wall", "SILENCE MATERIAL TEXTURE NOT RESTORED")
    local RestoredTf = GlitchMat.Tf
    local RestoredPos = RestoredTf:GetTranslation()
    local RestoredScale = RestoredTf:GetScale()
    assert(RestoredPos.x == 0 and RestoredPos.y == 0 and RestoredScale.x == 1 and RestoredScale.y == 1, "SILENCE MATERIAL TRANSFORM NOT RESTORED")

    FeedPacket(ServerEnv.SilencePacket)
    SilenceReceiver()
    assert(Env.GMM_C.Silence.Active == true, "SILENCE DID NOT REACTIVATE")
    assert(Hooks["PostCleanupMap"] ~= nil, "NO SILENCE CLEANUP HOOK")
    Hooks["PostCleanupMap"]()
    assert(Env.GMM_C.Silence.Active == false and Env.GMM_C.Silence.FogAmount == 0 and Env.GMM_C.Silence.Level == 0, "SILENCE CLEANUP FAILED")
    assert(HorrorCalls[#HorrorCalls].Active == false, "SILENCE CLEANUP DID NOT CLEAR HORROR")
    assert(Hooks["ShutDown"] ~= nil, "NO SILENCE SHUTDOWN HOOK")
    Hooks["ShutDown"]()

    local AchievementsChunk = assert(loadfile(Root .. "/lua/gmm/shared/achievements.lua"))
    setfenv(AchievementsChunk, Env)
    AchievementsChunk()
    local Achievement = Env.GMM.Achievements.Get("silence")
    assert(Achievement ~= nil, "SILENCE ACHIEVEMENT NOT REGISTERED")
    assert(Achievement.ClientCondition == true, "SILENCE ACHIEVEMENT MUST BE CLIENT CONDITION")
    assert(Achievement.Title ~= "ТИШИНА" and string.find(Achievement.Title, "ТИШИНА", 1, true) == nil, "SILENCE ACHIEVEMENT TITLE NOT DISTORTED")
    assert(Env.isfunction(Achievement.Condition), "SILENCE ACHIEVEMENT HAS NO CONDITION")
    Env.GMM_C.Silence.Active = true
    Env.GMM_C.Silence.FogAmount = 1
    assert(Achievement.Condition() == true, "SILENCE ACHIEVEMENT CONDITION NOT TRUE WHILE ACTIVE")
    Env.GMM_C.Silence.Active = false
    Env.GMM_C.Silence.FogAmount = 0
    assert(Achievement.Condition() == false, "SILENCE ACHIEVEMENT CONDITION NOT FALSE AFTER FADE")
    Env.GMM_C.Silence.FogAmount = 0.25
    assert(Achievement.Condition() == true, "SILENCE ACHIEVEMENT CONDITION IGNORES FOG TAIL")
end

local ServerEnv = RunServer()
RunClient(ServerEnv)
print("ANOMALY_TOGGLE_SMOKE_OK")
