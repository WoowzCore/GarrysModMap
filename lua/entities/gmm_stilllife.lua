-- ======================================================================
-- GMM NEXTBOT: STILL LIFE
-- STRICT PURE LUA 5.1 ONLY. NO GLUA OPERATORS.
-- ======================================================================

AddCSLuaFile()

ENT.Type      = "nextbot"
ENT.Base      = "base_nextbot"
ENT.PrintName = "StilЛL L11FEe"
ENT.Author    = "Woowz11"
ENT.Category  = "GMM"
ENT.Spawnable = GMM.Func.DoEntitiesUnlock()

local NetChat = "gmm_stilllife_chat"

if SERVER then
    util.AddNetworkString(NetChat)
end

if CLIENT then
    language.Add("gmm_stilllife", "StilЛL L11FEe (YOUR FRIEND)")
end

-- ----------------------------------------------------------------------
-- Константы и конфигурация
-- ----------------------------------------------------------------------

local AttackRangeSqr    = 85 * 85
local GunFireRangeSqr   = 700 * 700
local AttackDamage      = 34
local FollowRangeMinSqr = 80 * 80
local FollowRangeMaxSqr = 240 * 240

local MaxSavedPhrases   = 40

local FleshGibModels = {
    "models/gibs/hgibs.mdl",
    "models/gibs/hgibs_rib.mdl",
    "models/gibs/hgibs_scapula.mdl",
    "models/gibs/hgibs_spine.mdl"
}

local HoldTypeAliases = {
    ["smg"]      = {"smg1", "smg"},
    ["ar2"]      = {"ar2"},
    ["shotgun"]  = {"shotgun"},
    ["pistol"]   = {"pistol"},
    ["revolver"] = {"revolver", "pistol"},
    ["crossbow"] = {"crossbow"},
    ["rpg"]      = {"rpg"},
    ["physgun"]  = {"physgun", "ar2"},
    ["melee"]    = {"melee"},
    ["melee2"]   = {"melee2", "melee"},
    ["knife"]    = {"knife", "melee"},
    ["fist"]     = {"fist"},
    ["grenade"]  = {"grenade"},
    ["slam"]     = {"slam"},
    ["camera"]   = {"camera", "normal"},
    ["duel"]     = {"duel", "pistol"},
    ["magic"]    = {"all", "normal"},
    ["normal"]   = {"all", "normal"}
}

local ThreatEndings = {
    "разорвать цикл",
    "мы останемся здесь навсегда",
    "ты не сможешь уйти",
    "твоё лицо теперь моё",
    "тихо.. не сопротивляйся",
    "зачем тебе это тело",
    "симуляция завершается",
    "твоя копия совершеннее оригинала"
}

local DefaultSpookyPhrases = {
    "я здесь",
    "посмотри на меня",
    "мы одинаковые",
    "куда ты идешь",
    "я стою за твоей спиной",
    "тишина вокруг",
    "не уходи от меня",
    "звук опаздывает",
    "здесь произошла ошибка"
}

local WordSubstitutions = {
    ["я"]        = {"мы", "оно", "эта проекция", "пустой силуэт"},
    ["ты"]       = {"оболочка", "тело", "жертва", "ты.. пока что"},
    ["он"]       = {"пустышка", "чужой", "сбой"},
    ["она"]      = {"пустышка", "чужая", "сбой"},
    ["мы"]       = {"одно целое", "повтор", "двойник"},
    ["почему"]   = {"не спрашивай", "зачем дышать", "тишина"},
    ["куда"]     = {"внутрь", "под текстуры", "в темноту", "в обрыв"},
    ["кто"]      = {"никто", "твоя подмена", "ошибка записи"},
    ["где"]      = {"в пустоте", "в шуме", "повсюду"},
    ["нет"]      = {"никогда", "поздно", "отказано"},
    ["да"]       = {"навсегда", "именно так", "подтверждено"},
    ["здесь"]    = {"в ловушке", "в клетке", "в пустоте"},
    ["там"]      = {"на дне", "во тьме", "за кадром"},
    ["иди"]      = {"ползи", "спускайся", "исчезай"},
    ["пойдем"]   = {"сойдем во тьму", "погрузимся"},
    ["пошли"]    = {"сойдем во тьму", "не спеши"},
    ["стой"]     = {"замри навсегда", "не шевелись"},
    ["стоп"]     = {"тишина", "хватит бежать", "задержка"},
    ["привет"]   = {"я уже внутри", "здравствуй тело", "повтор начат"},
    ["ку"]       = {"мы рядом", "уже поздно"},
    ["помоги"]   = {"никто не спасет", "кричи громче"},
    ["помогите"] = {"тебя не слышат", "бесполезно"},
    ["что"]      = {"твоя копия", "наш финал", "обрыв связи"},
    ["че"]       = {"пустота", "тишина"},
    ["как"]      = {"медленно", "неизбежно"}
}

local CreepyFillers = {
    "тихо", "не дыши", "останься", "темно",
    "твое лицо", "пустота", "помехи", "задержка звука",
    "фальшивка", "ошибка", "застывший кадр"
}

local function PseudoRandom(Seed, MinVal, MaxVal)
    local NextSeed = (Seed * 1103515245 + 12345) % 2147483648
    local Fraction = NextSeed / 2147483648
    return MinVal + (MaxVal - MinVal) * Fraction, NextSeed
end

local function IsNonCombatTool(Class)
    if Class == nil or Class == "" then return true end
    local Lower = string.lower(Class)
    return Lower == "gmod_tool"
            or Lower == "gmod_camera"
            or Lower == "weapon_physgun"
            or Lower == "weapon_physcannon"
            or Lower == "weapon_medkit"
            or string.find(Lower, "tool") ~= nil
            or string.find(Lower, "camera") ~= nil
            or string.find(Lower, "physgun") ~= nil
            or string.find(Lower, "physcannon") ~= nil
end

local function IsFirearmHoldType(HoldType)
    if HoldType == nil then return false end
    HoldType = string.lower(HoldType)
    return HoldType == "pistol"
            or HoldType == "revolver"
            or HoldType == "smg"
            or HoldType == "ar2"
            or HoldType == "shotgun"
            or HoldType == "crossbow"
end

local function IsHeadOrFaceBone(Name)
    return string.find(Name, "head") ~= nil
            or string.find(Name, "face") ~= nil
            or string.find(Name, "jaw") ~= nil
            or string.find(Name, "mouth") ~= nil
            or string.find(Name, "chin") ~= nil
            or string.find(Name, "eye") ~= nil
            or string.find(Name, "nose") ~= nil
            or string.find(Name, "tongue") ~= nil
            or string.find(Name, "lip") ~= nil
            or string.find(Name, "cheek") ~= nil
            or string.find(Name, "brow") ~= nil
            or string.find(Name, "ear") ~= nil
end

local function DetectBoneSide(Name)
    if string.find(Name, "left") ~= nil
            or string.find(Name, "_l_") ~= nil
            or string.find(Name, "%.l") ~= nil
            or string.find(Name, "l_") ~= nil
            or string.find(Name, "_l$") ~= nil
            or string.find(Name, "larm") ~= nil
            or string.find(Name, "lleg") ~= nil
            or string.find(Name, "lhand") ~= nil
            or string.find(Name, "lfoot") ~= nil then
        return "LEFT"
    elseif string.find(Name, "right") ~= nil
            or string.find(Name, "_r_") ~= nil
            or string.find(Name, "%.r") ~= nil
            or string.find(Name, "r_") ~= nil
            or string.find(Name, "_r$") ~= nil
            or string.find(Name, "rarm") ~= nil
            or string.find(Name, "rleg") ~= nil
            or string.find(Name, "rhand") ~= nil
            or string.find(Name, "rfoot") ~= nil then
        return "RIGHT"
    end
    return "CENTER"
end

local function DetectLimbType(Name)
    if string.find(Name, "arm") ~= nil
            or string.find(Name, "hand") ~= nil
            or string.find(Name, "finger") ~= nil
            or string.find(Name, "thumb") ~= nil
            or string.find(Name, "wrist") ~= nil
            or string.find(Name, "elbow") ~= nil
            or string.find(Name, "forearm") ~= nil
            or string.find(Name, "shoulder") ~= nil
            or string.find(Name, "clavicle") ~= nil
            or string.find(Name, "bicep") ~= nil
            or string.find(Name, "ulna") ~= nil then
        return "ARM"
    elseif string.find(Name, "leg") ~= nil
            or string.find(Name, "thigh") ~= nil
            or string.find(Name, "calf") ~= nil
            or string.find(Name, "foot") ~= nil
            or string.find(Name, "toe") ~= nil
            or string.find(Name, "knee") ~= nil
            or string.find(Name, "shin") ~= nil
            or string.find(Name, "ankle") ~= nil then
        return "LEG"
    end
    return "OTHER"
end

local function IsCoreBone(Name)
    return string.find(Name, "pelvis") ~= nil
            or string.find(Name, "spine") ~= nil
            or string.find(Name, "neck") ~= nil
            or string.find(Name, "root") ~= nil
end

local function SanitizeAIText(Str)
    if Str == nil or Str == "" then return "" end

    Str = string.gsub(Str, "\194\160", " ")

    Str = string.gsub(Str, "\226\128\148", "-")
    Str = string.gsub(Str, "\226\128\147", "-")
    Str = string.gsub(Str, "\226\128\146", "-")
    Str = string.gsub(Str, "\226\136\146", "-")

    Str = string.gsub(Str, "\194\171", "\"")
    Str = string.gsub(Str, "\194\187", "\"")
    Str = string.gsub(Str, "\226\128\156", "\"")
    Str = string.gsub(Str, "\226\128\157", "\"")
    Str = string.gsub(Str, "\226\128\158", "\"")
    Str = string.gsub(Str, "\226\128\159", "\"")

    Str = string.gsub(Str, "\226\128\152", "'")
    Str = string.gsub(Str, "\226\128\153", "'")
    Str = string.gsub(Str, "\226\128\154", "'")
    Str = string.gsub(Str, "\226\128\155", "'")

    Str = string.gsub(Str, "\226\128\166", "...")
    Str = string.gsub(Str, "\226\128\162", "-")
    Str = string.gsub(Str, "\226\129\131", "-")
    Str = string.gsub(Str, "\194\180", "'")
    Str = string.gsub(Str, "`", "'")

    return Str
end

local function StripAIEchoPrefixes(Text)
    if Text == nil or Text == "" then return "" end

    Text = string.gsub(Text, "^%s*[\"'][^\"']+[\"']%s*[%-%:%.%—]%s*", "")

    Text = string.gsub(Text, "^%s*[Оо]твечая на[^%:%.\n]+[%:%.\n]%s*", "")
    Text = string.gsub(Text, "^%s*[Тт]ы говоришь[^%:%.\n]+[%:%.\n]%s*", "")
    Text = string.gsub(Text, "^%s*[Тт]ы сказал[^%:%.\n]+[%:%.\n]%s*", "")
    Text = string.gsub(Text, "^%s*[Тт]ы спросил[^%:%.\n]+[%:%.\n]%s*", "")
    Text = string.gsub(Text, "^%s*[Нн]а слова[^%:%.\n]+[%:%.\n]%s*", "")
    Text = string.gsub(Text, "^%s*[Нн]а реплику[^%:%.\n]+[%:%.\n]%s*", "")
    Text = string.gsub(Text, "^%s*[Дд]войник%s*:%s*", "")
    Text = string.gsub(Text, "^%s*Still%s*Life%s*:%s*", "")

    Text = string.gsub(Text, "^%s*[\"']", "")
    Text = string.gsub(Text, "[\"']%s*$", "")

    return string.Trim(Text)
end

local function SplitUtf8Chars(Str)
    local Chars = {}
    local Len = string.len(Str)
    local I = 1

    while I <= Len do
        local Byte = string.byte(Str, I)
        local CharLen = 1

        if Byte >= 192 and Byte <= 223 then
            CharLen = 2
        elseif Byte >= 224 and Byte <= 239 then
            CharLen = 3
        elseif Byte >= 240 and Byte <= 247 then
            CharLen = 4
        end

        if I + CharLen - 1 <= Len then
            Chars[#Chars + 1] = string.sub(Str, I, I + CharLen - 1)
            I = I + CharLen
        else
            Chars[#Chars + 1] = string.sub(Str, I, I)
            I = I + 1
        end
    end

    return Chars
end

local function ScrambleWordLetters(Word)
    local Chars = SplitUtf8Chars(Word)
    if #Chars <= 2 then return Word end

    local Roll = math.random(1, 100)
    if Roll <= 30 then
        local SwapIdx = math.random(1, #Chars - 1)
        local C1 = Chars[SwapIdx]
        Chars[SwapIdx] = Chars[SwapIdx + 1]
        Chars[SwapIdx + 1] = C1
    elseif Roll <= 60 then
        local MidIdx = math.random(1, #Chars)
        Chars[MidIdx] = Chars[MidIdx] .. Chars[MidIdx] .. Chars[MidIdx]
    elseif Roll <= 85 then
        Chars[1] = Chars[1] .. "-" .. Chars[1]
    end

    local Out = ""
    local I = 1
    while I <= #Chars do
        Out = Out .. Chars[I]
        I = I + 1
    end
    return Out
end

local function CorruptSpeech(Text, IsThreat)
    if Text == nil or Text == "" then return "..." end

    Text = string.gsub(Text, "%?", ".")

    local RawWords = {}
    for W in string.gmatch(Text, "%S+") do
        RawWords[#RawWords + 1] = W
    end

    if #RawWords <= 0 then return "..." end

    local Processed = {}
    local WIdx = 1

    while WIdx <= #RawWords do
        local Original = RawWords[WIdx]
        local CleanLower = string.lower(string.gsub(Original, "[%p%c]", ""))
        local TargetWord = Original

        local SubList = WordSubstitutions[CleanLower]
        if SubList ~= nil and math.random(1, 100) <= 65 then
            TargetWord = SubList[math.random(1, #SubList)]
        else
            if math.random(1, 100) <= 40 then
                TargetWord = ScrambleWordLetters(TargetWord)
            end
        end

        if math.random(1, 100) <= 22 then
            TargetWord = TargetWord .. ".. " .. TargetWord
        end

        Processed[#Processed + 1] = TargetWord

        if math.random(1, 100) <= 25 then
            local Filler = CreepyFillers[math.random(1, #CreepyFillers)]
            Processed[#Processed + 1] = ".." .. Filler .. ".."
        end

        WIdx = WIdx + 1
    end

    if #Processed >= 3 and math.random(1, 100) <= 55 then
        local IdxA = math.random(1, #Processed)
        local IdxB = math.random(1, #Processed)
        if IdxA ~= IdxB then
            local Temp = Processed[IdxA]
            Processed[IdxA] = Processed[IdxB]
            Processed[IdxB] = Temp
        end
    end

    local Result = table.concat(Processed, " ")

    if IsThreat then
        Result = Result .. ".. " .. ThreatEndings[math.random(1, #ThreatEndings)]
    elseif math.random(1, 100) <= 30 then
        Result = Result .. ".. " .. CreepyFillers[math.random(1, #CreepyFillers)]
    end

    Result = string.gsub(Result, "%?", ".")
    return Result
end

local function GetPlayerStoragePath(Ply)
    local Id = "singleplayer"
    if IsValid(Ply) and Ply:IsPlayer() then
        local S64 = Ply:SteamID64()
        if S64 and S64 ~= "" and S64 ~= "0" then
            Id = tostring(S64)
        else
            local Acc = Ply:AccountID()
            if Acc and Acc ~= 0 then
                Id = tostring(Acc)
            else
                Id = "player_" .. tostring(Ply:EntIndex())
            end
        end
    end
    return "gmm/phrases_" .. Id .. ".json"
end

local function LoadPlayerPhrasesFromFile(Ply)
    if not file.IsDir("gmm", "DATA") then
        file.CreateDir("gmm")
    end

    local Path = GetPlayerStoragePath(Ply)
    if file.Exists(Path, "DATA") then
        local Raw = file.Read(Path, "DATA")
        if Raw and Raw ~= "" then
            local Decoded = util.JSONToTable(Raw)
            if istable(Decoded) then
                return Decoded
            end
        end
    end
    return {}
end

local function SavePlayerPhraseToFile(Ply, Text)
    if not file.IsDir("gmm", "DATA") then
        file.CreateDir("gmm")
    end

    local Path = GetPlayerStoragePath(Ply)
    local List = LoadPlayerPhrasesFromFile(Ply)
    List[#List + 1] = Text

    while #List > MaxSavedPhrases do
        table.remove(List, 1)
    end

    local Encoded = util.TableToJSON(List, true)
    if Encoded then
        file.Write(Path, Encoded)
    end
end

local function FindSafeRoamPosition(Origin, MinDist, MaxDist)
    local AngleOffset = math.Rand(0, math.pi * 2)
    local Dist        = math.Rand(MinDist, MaxDist)
    local RawTarget   = Origin + Vector(math.cos(AngleOffset) * Dist, math.sin(AngleOffset) * Dist, 20)

    local Tr = util.TraceLine({
        start  = RawTarget + Vector(0, 0, 40),
        endpos = RawTarget - Vector(0, 0, 160),
        mask   = MASK_SOLID_BRUSHONLY
    })

    local Candidate = RawTarget
    if Tr.Hit and not Tr.StartSolid then
        Candidate = Tr.HitPos
    end

    if navmesh.IsLoaded() then
        local Area = navmesh.GetNearestNavArea(Candidate, false, 300, false, true)
        if IsValid(Area) then
            return Area:GetClosestPointOnArea(Candidate)
        end
    end

    return Candidate
end

local function ScheduleDebrisFadeAndRemoval(Ent, LifeTime)
    if not IsValid(Ent) then return end

    local UniqueTimer = "gmm_stilllife_rot_" .. tostring(Ent:EntIndex()) .. "_" .. tostring(math.random(1000, 9999))
    local StartFadeTime = CurTime() + LifeTime
    local FadeDuration = 2.5

    timer.Create(UniqueTimer, 0.15, 0, function()
        if not IsValid(Ent) then
            timer.Remove(UniqueTimer)
            return
        end

        local Now = CurTime()
        if Now >= StartFadeTime then
            local Progress = (Now - StartFadeTime) / FadeDuration
            if Progress >= 1.0 then
                timer.Remove(UniqueTimer)
                SafeRemoveEntity(Ent)
            else
                Ent:SetRenderMode(RENDERMODE_TRANSCOLOR)
                local Alpha = math.Clamp(math.floor((1.0 - Progress) * 255), 0, 255)
                local BaseCol = Ent:GetColor() or Color(255, 255, 255)
                Ent:SetColor(Color(BaseCol.r, BaseCol.g, BaseCol.b, Alpha))
            end
        end
    end)
end

function ENT:SetupDataTables()
    self:NetworkVar("Entity", 0, "MimicTarget")
    self:NetworkVar("Bool",   0, "Hostile")
    self:NetworkVar("Bool",   1, "CopyingCrouch")
    self:NetworkVar("Vector", 0, "MimicPlayerColor")
    self:NetworkVar("String", 0, "MimicWeaponModel")
    self:NetworkVar("String", 1, "MimicHoldType")
    self:NetworkVar("Int",    0, "MimicSeed")
end

function ENT:GetPlayerColor()
    local Col = self:GetMimicPlayerColor()
    if Col == nil or Col:LengthSqr() <= 0.001 then
        return Vector(1, 1, 1)
    end
    return Col
end

-- ======================================================================
-- СЕРВЕР (SERVER)
-- ======================================================================
if SERVER then
    function ENT:Initialize()
        self:SetModel("models/player/kleiner.mdl")
        self:SetHealth(350)
        self:SetMaxHealth(350)
        self:SetCollisionGroup(COLLISION_GROUP_NPC)
        self:SetSolid(SOLID_BBOX)
        self:SetCollisionBounds(Vector(-16, -16, 0), Vector(16, 16, 72))

        local Loco = self.loco
        if Loco ~= nil then
            Loco:SetStepHeight(24)
            Loco:SetJumpHeight(50)
            Loco:SetDeathDropHeight(200)
            Loco:SetAcceleration(800)
            Loco:SetDeceleration(800)
            Loco:SetDesiredSpeed(160)
        end

        self.TargetEntity           = nil
        self.VictimNick             = "Unknown"
        self.IsTargetPlayer         = false
        self.LastTargetPos          = self:GetPos()
        self.TargetDeadTime         = 0
        self.NextTargetScan         = 0

        self.NextAttack             = 0
        self.NextWeaponPoll         = 0
        self.NextWeaponSwitch       = CurTime() + math.Rand(12.0, 24.0)
        self.ChatAIPending          = false

        -- Запомненный инвентарь (строго с жертвы)
        self.RememberedInventory    = {}
        self.InventoryIndex         = 1
        self.CurrentWeaponClass     = ""

        -- Память движений
        self.MotionMemory           = {}
        self.NextMotionSample       = 0
        self.ActiveReplayMotion     = nil
        self.ReplayUntil            = 0

        self.MimicPhrases           = {}
        self.HeardPhrasesCount      = 0
        self.NextScheduledSpeech    = 0
        self.NextAutonomousSpeech   = CurTime() + math.Rand(35.0, 65.0)
        self.NextPainSpeech         = 0

        -- Фазы агрессии
        local StartHostile          = (math.random(1, 100) <= 45)
        self.HostilePhase           = StartHostile and "ATTACKING" or "CALM"
        self.NextPhaseSwitch        = CurTime() + math.Rand(12.0, 24.0)
        self.NextZombieGrunt        = 0

        self.StareStartTime         = 0
        self.NextRestlessMove       = 0
        self.RestlessSpot           = nil

        self.Path                   = nil
        self.NextPathCompute        = 0
        self.CurrentPathGoal        = nil

        self.ForceCrouchUntil       = 0
        self.FreezeUntil            = 0
        self.FleeUntil              = 0
        self.CurrentAnimState       = ""
        self.AnimPlaybackGlitch     = math.Rand(0.96, 1.04)

        self:SetHostile(StartHostile)
        self:SetCopyingCrouch(false)
        self:SetMimicPlayerColor(Vector(1, 1, 1))
        self:SetMimicWeaponModel("")
        self:SetMimicHoldType("normal")
        self:SetMimicSeed(math.random(1, 999999))

        -- Фиксация цели при спавне
        self:SelectMimicTargetOnce()
    end

    local function CanMimicEntity(Ent, SelfEnt)
        if not IsValid(Ent) or Ent == SelfEnt then return false end
        if Ent:GetClass() == "gmm_stilllife" or Ent.PrintName == "Still Life" then return false end
        if Ent.MimicSeed ~= nil then return false end
        if Ent:Health() <= 0 then return false end

        if Ent:IsPlayer() then
            return Ent:Alive()
        end

        if Ent:IsNPC() or Ent:IsNextBot() then
            return true
        end

        return false
    end

    function ENT:SelectMimicTargetOnce()
        if IsValid(self.TargetEntity) then return true end

        local Candidates = {}
        local MyPos = self:GetPos()
        local AllEnts = ents.GetAll()

        for I = 1, #AllEnts do
            local Ent = AllEnts[I]
            if CanMimicEntity(Ent, self) then
                local DistSqr = MyPos:DistToSqr(Ent:GetPos())
                Candidates[#Candidates + 1] = {
                    Entity  = Ent,
                    DistSqr = DistSqr
                }
            end
        end

        if #Candidates > 0 then
            table.sort(Candidates, function(A, B)
                return A.DistSqr < B.DistSqr
            end)

            local PoolSize = math.min(3, #Candidates)
            local Picked = Candidates[math.random(1, PoolSize)]
            self:BindMimic(Picked.Entity)
            return true
        end

        return false
    end

    function ENT:ApplyPermanentDistortions()
        local Seed = self:GetMimicSeed()
        if Seed == nil or Seed == 0 then
            Seed = math.random(1, 999999)
            self:SetMimicSeed(Seed)
        end

        local BoneCount = self:GetBoneCount() or 0
        if BoneCount <= 0 then return end

        local CurSeed = Seed

        -- 80% СЛУЧАЕВ: КЛАССИЧЕСКИЙ СТИЛЛ ЛАЙФ БЕЗ СИЛЬНЫХ ИСКАЖЕНИЙ
        local VariantRoll
        VariantRoll, CurSeed = PseudoRandom(CurSeed, 0, 100)

        if VariantRoll < 80 then
            -- Классический вариант: скелет не ломается, сохраняются естественные пропорции
            local I = 0
            while I < BoneCount do
                self:ManipulateBoneAngles(I, Angle(0, 0, 0))
                self:ManipulateBoneScale(I, Vector(1, 1, 1))
                self:ManipulateBonePosition(I, Vector(0, 0, 0))
                I = I + 1
            end

            -- Едва заметная странность лица (лёгкая ухмылка/широкий взгляд)
            local FlexNum = self:GetFlexNum() or 0
            local F = 0
            while F < FlexNum do
                local FName = string.lower(self:GetFlexName(F) or "")
                if string.find(FName, "smile") ~= nil then
                    self:SetFlexWeight(F, 0.35)
                elseif string.find(FName, "blink") ~= nil or string.find(FName, "wide") ~= nil then
                    self:SetFlexWeight(F, 0.25)
                end
                F = F + 1
            end
            return
        end

        -- 20% СЛУЧАЕВ: ВАРИАНТ С ИСКАЖЕНИЯМИ
        local ArmRoll, LegRoll
        ArmRoll, CurSeed = PseudoRandom(CurSeed, 0, 100)
        LegRoll, CurSeed = PseudoRandom(CurSeed, 0, 100)

        local LeftArmMult, RightArmMult = 1.0, 1.0
        local LeftLegMult, RightLegMult = 1.0, 1.0

        if ArmRoll < 55 then
            local ArmSidePick
            ArmSidePick, CurSeed = PseudoRandom(CurSeed, 0, 100)
            if ArmSidePick < 50 then
                LeftArmMult  = 1.45
                RightArmMult = 0.65
            else
                LeftArmMult  = 0.65
                RightArmMult = 1.45
            end
        else
            LeftArmMult  = 1.30
            RightArmMult = 1.30
        end

        if LegRoll < 55 then
            local LegSidePick
            LegSidePick, CurSeed = PseudoRandom(CurSeed, 0, 100)
            if LegSidePick < 50 then
                LeftLegMult  = 1.45
                RightLegMult = 0.65
            else
                LeftLegMult  = 0.65
                RightLegMult = 1.45
            end
        else
            LeftLegMult  = 1.30
            RightLegMult = 1.30
        end

        local SeverityRoll, SSeed = PseudoRandom(CurSeed, 0, 100)
        CurSeed = SSeed

        -- Сильное ломание костей только в редкой части от этих 20%
        local BaseIntensity = 0.35
        if SeverityRoll >= 75 and SeverityRoll < 92 then
            BaseIntensity = 0.65
        elseif SeverityRoll >= 92 then
            BaseIntensity = 1.05
        end

        local I = 0
        while I < BoneCount do
            local Name     = string.lower(self:GetBoneName(I) or "")
            local LimbType = DetectLimbType(Name)
            local Side     = DetectBoneSide(Name)

            local Intensity = BaseIntensity
            if LimbType == "ARM" then
                if Side == "LEFT" then
                    Intensity = BaseIntensity * LeftArmMult
                elseif Side == "RIGHT" then
                    Intensity = BaseIntensity * RightArmMult
                else
                    Intensity = BaseIntensity * ((LeftArmMult + RightArmMult) * 0.5)
                end
            elseif LimbType == "LEG" then
                if Side == "LEFT" then
                    Intensity = BaseIntensity * LeftLegMult
                elseif Side == "RIGHT" then
                    Intensity = BaseIntensity * RightLegMult
                else
                    Intensity = BaseIntensity * ((LeftLegMult + RightLegMult) * 0.5)
                end
            end

            local Ang   = Angle(0, 0, 0)
            local Scale = Vector(1, 1, 1)
            local Pos   = Vector(0, 0, 0)

            if IsHeadOrFaceBone(Name) then
                local P, Y, R
                P, CurSeed = PseudoRandom(CurSeed, -18.0, 18.0)
                Y, CurSeed = PseudoRandom(CurSeed, -22.0, 22.0)
                R, CurSeed = PseudoRandom(CurSeed, -16.0, 16.0)

                local Sx, Sy, Sz = 1.0, 1.0, 1.0
                local TypePick
                TypePick, CurSeed = PseudoRandom(CurSeed, 0, 100)

                if TypePick < 40 then
                    Sz, CurSeed = PseudoRandom(CurSeed, 1.3, 1.9)
                    Sx, CurSeed = PseudoRandom(CurSeed, 0.8, 1.05)
                    Sy, CurSeed = PseudoRandom(CurSeed, 0.8, 1.05)
                else
                    Sx, CurSeed = PseudoRandom(CurSeed, 1.2, 1.6)
                    Sy, CurSeed = PseudoRandom(CurSeed, 0.75, 0.95)
                    Sz, CurSeed = PseudoRandom(CurSeed, 0.9, 1.2)
                end

                local Px, Py, Pz
                Px, CurSeed = PseudoRandom(CurSeed, -1.8, 1.8)
                Py, CurSeed = PseudoRandom(CurSeed, -1.8, 1.8)
                Pz, CurSeed = PseudoRandom(CurSeed, -1.2, 1.2)

                Ang   = Angle(P * Intensity, Y * Intensity, R * Intensity)
                Scale = Vector(1.0 + (Sx - 1.0) * Intensity, 1.0 + (Sy - 1.0) * Intensity, 1.0 + (Sz - 1.0) * Intensity)
                Pos   = Vector(Px * Intensity, Py * Intensity, Pz * Intensity)

                self:ManipulateBoneAngles(I, Ang)
                self:ManipulateBoneScale(I, Scale)
                self:ManipulateBonePosition(I, Pos)

            elseif LimbType == "ARM" or LimbType == "LEG" then
                local P, Y, R
                P, CurSeed = PseudoRandom(CurSeed, -45.0, 45.0)
                Y, CurSeed = PseudoRandom(CurSeed, -50.0, 50.0)
                R, CurSeed = PseudoRandom(CurSeed, -45.0, 45.0)

                local DeformType
                DeformType, CurSeed = PseudoRandom(CurSeed, 0, 100)
                local Sx, Sy, Sz = 1.0, 1.0, 1.0

                if DeformType < 35 then
                    local Stretch
                    Stretch, CurSeed = PseudoRandom(CurSeed, 1.4, 2.3)
                    Sz = Stretch
                    Sx, CurSeed = PseudoRandom(CurSeed, 0.75, 0.95)
                    Sy, CurSeed = PseudoRandom(CurSeed, 0.75, 0.95)
                elseif DeformType < 70 then
                    local ShrinkLen
                    ShrinkLen, CurSeed = PseudoRandom(CurSeed, 0.5, 0.75)
                    Sz = ShrinkLen
                    Sx, CurSeed = PseudoRandom(CurSeed, 1.15, 1.35)
                    Sy, CurSeed = PseudoRandom(CurSeed, 1.15, 1.35)
                else
                    local Swell
                    Swell, CurSeed = PseudoRandom(CurSeed, 1.3, 1.8)
                    Sx = Swell
                    Sy = Swell
                    Sz, CurSeed = PseudoRandom(CurSeed, 1.1, 1.4)
                end

                local Px, Py, Pz
                Px, CurSeed = PseudoRandom(CurSeed, -2.0, 2.0)
                Py, CurSeed = PseudoRandom(CurSeed, -2.0, 2.0)
                Pz, CurSeed = PseudoRandom(CurSeed, -1.5, 1.5)

                Ang   = Angle(P * Intensity, Y * Intensity, R * Intensity)
                Scale = Vector(1.0 + (Sx - 1.0) * Intensity, 1.0 + (Sy - 1.0) * Intensity, 1.0 + (Sz - 1.0) * Intensity)
                Pos   = Vector(Px * Intensity, Py * Intensity, Pz * Intensity)

                self:ManipulateBoneAngles(I, Ang)
                self:ManipulateBoneScale(I, Scale)
                self:ManipulateBonePosition(I, Pos)

            elseif IsCoreBone(Name) then
                local ShouldDistortRoll
                ShouldDistortRoll, CurSeed = PseudoRandom(CurSeed, 0, 100)

                if ShouldDistortRoll < 25 then
                    local P, Y, R
                    P, CurSeed = PseudoRandom(CurSeed, -8.0, 8.0)
                    Y, CurSeed = PseudoRandom(CurSeed, -8.0, 8.0)
                    R, CurSeed = PseudoRandom(CurSeed, -6.0, 6.0)

                    Ang = Angle(P * Intensity, Y * Intensity, R * Intensity)
                    self:ManipulateBoneAngles(I, Ang)
                end
            end

            I = I + 1
        end

        local FlexNum = self:GetFlexNum() or 0
        local F = 0
        while F < FlexNum do
            local FName = string.lower(self:GetFlexName(F) or "")
            if string.find(FName, "jaw") ~= nil then
                self:SetFlexWeight(F, math.Rand(0.35, 0.85))
            elseif string.find(FName, "mouth") ~= nil or string.find(FName, "lip") ~= nil then
                self:SetFlexWeight(F, math.Rand(0.25, 0.70))
            elseif string.find(FName, "smile") ~= nil or string.find(FName, "sneer") ~= nil then
                self:SetFlexWeight(F, math.Rand(0.35, 0.75))
            elseif string.find(FName, "blink") ~= nil or string.find(FName, "wide") ~= nil then
                self:SetFlexWeight(F, math.Rand(0.25, 0.65))
            end
            F = F + 1
        end
    end

    function ENT:BindMimic(Target)
        if not IsValid(Target) then return end

        self.TargetEntity   = Target
        self.LastTargetPos  = Target:GetPos()
        self.IsTargetPlayer = Target:IsPlayer()
        self.TargetDeadTime = 0
        self:SetMimicTarget(Target)

        local VictimBaseHP = 100
        if Target.GetMaxHealth ~= nil and Target:GetMaxHealth() > 0 then
            VictimBaseHP = Target:GetMaxHealth()
        elseif Target.Health ~= nil and Target:Health() > 0 then
            VictimBaseHP = Target:Health()
        end

        local VariationPercent = math.Rand(-0.25, 0.35)
        local FlatOffset       = math.random(-30, 45)
        local AdjustedHP       = math.floor(VictimBaseHP * (1.0 + VariationPercent) + FlatOffset)
        AdjustedHP             = math.Clamp(AdjustedHP, 120, 1600)

        self:SetMaxHealth(AdjustedHP)
        self:SetHealth(AdjustedHP)

        if self.IsTargetPlayer then
            self.VictimNick = Target:Nick()
            self.MimicPhrases = LoadPlayerPhrasesFromFile(Target)
        else
            self.VictimNick = Target:GetClass()
            self.MimicPhrases = {}
        end

        local TargetModel = Target:GetModel()
        if TargetModel and util.IsValidModel(TargetModel) then
            self:SetModel(TargetModel)
        end

        self:SetSkin(Target:GetSkin() or 0)
        self:SetColor(Target:GetColor())

        if Target.GetPlayerColor ~= nil then
            self:SetMimicPlayerColor(Target:GetPlayerColor())
        else
            self:SetMimicPlayerColor(Vector(1, 1, 1))
        end

        local TargetMat = Target:GetMaterial()
        if TargetMat and TargetMat ~= "" then
            self:SetMaterial(TargetMat)
        else
            self:SetMaterial("")
        end

        local SubMatCount = 31
        local SubIdx = 0
        while SubIdx <= SubMatCount do
            local Mat = Target:GetSubMaterial(SubIdx)
            if Mat and Mat ~= "" then
                self:SetSubMaterial(SubIdx, Mat)
            else
                self:SetSubMaterial(SubIdx, "")
            end
            SubIdx = SubIdx + 1
        end

        local BgCount = Target:GetNumBodyGroups() or 0
        local BgIndex = 0
        while BgIndex < BgCount do
            self:SetBodygroup(BgIndex, Target:GetBodygroup(BgIndex))
            BgIndex = BgIndex + 1
        end

        self:ApplyPermanentDistortions()
        self:SnapshotVictimInventory(Target)
    end

    function ENT:SnapshotVictimInventory(Target)
        self.RememberedInventory = {}

        if Target:IsPlayer() then
            local Weapons = Target:GetWeapons()
            for I = 1, #Weapons do
                local Wep = Weapons[I]
                if IsValid(Wep) then
                    local WepMdl = Wep:GetModel()
                    if WepMdl == nil or WepMdl == "" then
                        WepMdl = Wep.WorldModel
                    end

                    local HType = "normal"
                    if Wep.GetHoldType ~= nil then
                        HType = Wep:GetHoldType() or "normal"
                    end

                    self.RememberedInventory[#self.RememberedInventory + 1] = {
                        Class    = Wep:GetClass(),
                        Model    = WepMdl,
                        HoldType = HType
                    }
                end
            end
        else
            if Target.GetActiveWeapon ~= nil then
                local Wep = Target:GetActiveWeapon()
                if IsValid(Wep) then
                    local WepMdl = Wep:GetModel() or Wep.WorldModel
                    local HType = Wep.GetHoldType and Wep:GetHoldType() or "normal"
                    self.RememberedInventory[#self.RememberedInventory + 1] = {
                        Class    = Wep:GetClass(),
                        Model    = WepMdl,
                        HoldType = HType
                    }
                end
            end
        end

        if #self.RememberedInventory > 0 then
            self.InventoryIndex = 1
            self:ApplyRememberedWeapon(self.RememberedInventory[1])
        else
            self.InventoryIndex = 0
            self.CurrentWeaponClass = ""
            self:SetMimicWeaponModel("")
            self:SetMimicHoldType("normal")
        end
    end

    function ENT:ApplyRememberedWeapon(Item)
        if not Item then
            self.CurrentWeaponClass = ""
            self:SetMimicWeaponModel("")
            self:SetMimicHoldType("normal")
            return
        end

        self.CurrentWeaponClass = Item.Class or ""
        if Item.Model and util.IsValidModel(Item.Model) then
            self:SetMimicWeaponModel(Item.Model)
        else
            self:SetMimicWeaponModel("")
        end
        self:SetMimicHoldType(Item.HoldType or "normal")
    end

    function ENT:SwitchRememberedWeapon()
        if #self.RememberedInventory <= 1 then return end

        self.InventoryIndex = self.InventoryIndex + 1
        if self.InventoryIndex > #self.RememberedInventory then
            self.InventoryIndex = 1
        end

        local Item = self.RememberedInventory[self.InventoryIndex]
        self:ApplyRememberedWeapon(Item)

        local DrawSounds = {
            "weapons/smg1/smg1_deploy.wav",
            "weapons/pistol/pistol_empty.wav",
            "weapons/draw_default.wav"
        }
        self:EmitSound(DrawSounds[math.random(1, #DrawSounds)], 68, math.random(85, 110))
    end

    function ENT:SampleVictimMotion(Target)
        if not IsValid(Target) then return end

        local IsCrouch = false
        if Target:IsPlayer() then
            IsCrouch = Target:Crouching()
        end

        local Vel = Target:GetVelocity():Length2D()
        local InAir = not Target:IsOnGround()

        self.MotionMemory[#self.MotionMemory + 1] = {
            IsCrouched = IsCrouch,
            IsMoving   = Vel > 25,
            InAir      = InAir,
            Timestamp  = CurTime()
        }

        while #self.MotionMemory > 20 do
            table.remove(self.MotionMemory, 1)
        end
    end

    function ENT:PickAndReplayMemoryMotion()
        if #self.MotionMemory <= 0 then return end

        local Picked = self.MotionMemory[math.random(1, #self.MotionMemory)]
        self.ActiveReplayMotion = Picked
        self.ReplayUntil = CurTime() + math.Rand(2.0, 5.0)

        self:SetCopyingCrouch(Picked.IsCrouched)
    end

    function ENT:OnPlayerSpoke(Ply, Text)
        if not self.IsTargetPlayer then return end
        if self:GetMimicTarget() ~= Ply then return end
        if self.ChatAIPending then return end

        self.MimicPhrases[#self.MimicPhrases + 1] = Text
        while #self.MimicPhrases > MaxSavedPhrases do
            table.remove(self.MimicPhrases, 1)
        end

        self.HeardPhrasesCount = self.HeardPhrasesCount + 1

        if self.NextScheduledSpeech == 0 then
            local Threshold = math.random(3, 5)
            if self.HeardPhrasesCount >= Threshold or math.random(1, 100) <= 15 then
                self.NextScheduledSpeech = CurTime() + math.Rand(4.5, 9.0)
                self.HeardPhrasesCount = 0
            end
        end
    end

    function ENT:OnInjured(DamageInfo)
        local Now = CurTime()

        local PainSounds = {
            "npc/zombie/zombie_pain1.wav",
            "npc/zombie/zombie_pain2.wav",
            "npc/zombie/zombie_pain3.wav",
            "npc/zombie/zombie_pain4.wav",
            "npc/zombie/zombie_pain5.wav",
            "npc/zombie/zombie_pain6.wav"
        }
        self:EmitSound(PainSounds[math.random(1, #PainSounds)], 78, math.random(88, 115))

        self:RestartGesture(ACT_HL2MP_GESTURE_RANGE_ATTACK_MELEE)
        self.FreezeUntil = Now + math.Rand(0.2, 0.45)

        self:SetHostile(true)
        self.HostilePhase = "ATTACKING"
        self.NextAttack = 0
        self.NextPhaseSwitch = Now + math.Rand(14.0, 24.0)

        if self.IsTargetPlayer and Now >= self.NextPainSpeech and math.random(1, 100) <= 35 then
            self.NextPainSpeech = Now + 25.0

            local PainPhrases = {
                "больно.. эта оболочка чувствует",
                "ты ломаешь нас.. но мы останемся",
                "зачем бить проекцию.. сбой необратим",
                "удары бесполезны.. форма восстановится",
                "тише.. теперь моя очередь"
            }
            local PickedPain = PainPhrases[math.random(1, #PainPhrases)]

            if not self.ChatAIPending then
                self:TriggerSpeechAI(PickedPain)
            else
                local Corrupted = CorruptSpeech(PickedPain, self:GetHostile())
                self:BroadcastSpeech(self.VictimNick or "Still Life", Corrupted)
            end
        end
    end

    function ENT:CreatePermanentCorpse(DamageInfo)
        local Pos = self:GetPos()
        local Center = self:WorldSpaceCenter()
        local DmgForce = DamageInfo and DamageInfo:GetDamageForce() or Vector(0, 0, 0)
        local NormalizedForce = DmgForce:GetNormalized()

        local SquelchSounds = {
            "physics/flesh/flesh_bloody_break.wav",
            "npc/barnacle/barnacle_crunch2.wav",
            "npc/barnacle/barnacle_crunch3.wav",
            "ambient/levels/canals/toxic_slime_sizzle2.wav"
        }
        sound.Play(SquelchSounds[math.random(1, #SquelchSounds)], Center, 85, math.random(85, 110))
        sound.Play("npc/zombie/zombie_die" .. math.random(1, 3) .. ".wav", Center, 82, math.random(75, 95))

        local BloodFx = EffectData()
        BloodFx:SetOrigin(Center)
        BloodFx:SetScale(2.5)
        util.Effect("BloodImpact", BloodFx, true, true)

        local Tr = util.TraceLine({
            start  = Center,
            endpos = Pos - Vector(0, 0, 80),
            filter = self
        })
        if Tr.Hit then
            util.Decal("Blood", Tr.HitPos + Tr.HitNormal, Tr.HitPos - Tr.HitNormal)
        end

        local Husk = ents.Create("prop_ragdoll")
        if IsValid(Husk) then
            Husk:SetModel(self:GetModel())
            Husk:SetPos(Pos)
            Husk:SetAngles(self:GetAngles())
            Husk:SetSkin(self:GetSkin() or 0)
            Husk:SetMaterial(self:GetMaterial() or "")

            local Col = self:GetColor() or Color(255, 255, 255)
            Husk:SetColor(Color(math.floor(Col.r * 0.8), math.floor(Col.g * 0.7), math.floor(Col.b * 0.7), 255))

            local MimicPCol = self:GetMimicPlayerColor()
            Husk:SetNWVector("PlayerColor", MimicPCol)
            Husk.GetPlayerColor = function()
                return MimicPCol
            end

            local SubMatCount = 31
            local SubIdx = 0
            while SubIdx <= SubMatCount do
                local Mat = self:GetSubMaterial(SubIdx)
                if Mat and Mat ~= "" then
                    Husk:SetSubMaterial(SubIdx, Mat)
                end
                SubIdx = SubIdx + 1
            end

            local BgCount = self:GetNumBodyGroups() or 0
            local BgIndex = 0
            while BgIndex < BgCount do
                Husk:SetBodygroup(BgIndex, self:GetBodygroup(BgIndex))
                BgIndex = BgIndex + 1
            end

            Husk:Spawn()
            Husk:SetCollisionGroup(COLLISION_GROUP_DEBRIS)

            local BoneCount = Husk:GetBoneCount() or 0
            local BIdx = 0
            while BIdx < BoneCount do
                local LivingScale = self:GetManipulateBoneScale(BIdx) or Vector(1, 1, 1)
                local LivingAng   = self:GetManipulateBoneAngles(BIdx) or Angle(0, 0, 0)
                local LivingPos   = self:GetManipulateBonePosition(BIdx) or Vector(0, 0, 0)

                Husk:ManipulateBoneScale(BIdx, LivingScale)
                Husk:ManipulateBoneAngles(BIdx, LivingAng)
                Husk:ManipulateBonePosition(BIdx, LivingPos)

                BIdx = BIdx + 1
            end

            local FlexNum = Husk:GetFlexNum() or 0
            local F = 0
            while F < FlexNum do
                Husk:SetFlexWeight(F, self:GetFlexWeight(F))
                F = F + 1
            end

            local PhysCount = Husk:GetPhysicsObjectCount() or 0
            local PIdx = 0
            while PIdx < PhysCount do
                local Phys = Husk:GetPhysicsObjectNum(PIdx)
                if IsValid(Phys) then
                    Phys:AddVelocity(NormalizedForce * math.Rand(60, 160) + Vector(math.Rand(-40, 40), math.Rand(-40, 40), math.Rand(-20, 40)))
                    Phys:AddAngleVelocity(VectorRand() * 60)
                end
                PIdx = PIdx + 1
            end
        end

        local GibCount = math.random(3, 6)
        local G = 1
        while G <= GibCount do
            local GibMdl = FleshGibModels[math.random(1, #FleshGibModels)]
            if util.IsValidModel(GibMdl) then
                local Gib = ents.Create("prop_physics")
                if IsValid(Gib) then
                    Gib:SetModel(GibMdl)
                    Gib:SetPos(Pos + Vector(math.Rand(-15, 15), math.Rand(-15, 15), math.Rand(10, 45)))
                    Gib:SetAngles(AngleRand())
                    Gib:Spawn()
                    Gib:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
                    Gib:SetColor(Color(115, 75, 75, 255))
                    Gib:ManipulateBoneScale(0, Vector(math.Rand(1.4, 2.2), math.Rand(1.2, 1.8), math.Rand(0.15, 0.3)))

                    local Phys = Gib:GetPhysicsObject()
                    if IsValid(Phys) then
                        Phys:SetVelocity(NormalizedForce * math.Rand(100, 220) + VectorRand() * 80 + Vector(0, 0, 80))
                    end

                    ScheduleDebrisFadeAndRemoval(Gib, math.Rand(12.0, 16.0))
                end
            end
            G = G + 1
        end
    end

    function ENT:OnKilled(DamageInfo)
        self:CreatePermanentCorpse(DamageInfo)
        self:Remove()
    end

    function ENT:BuildVisualPerceptionContext()
        local Target = self.TargetEntity
        local Vision = "ТО, ЧТО ТЫ ВИДИШЬ ПРЯМО СЕЙЧАС:\n"

        if not IsValid(Target) then
            Vision = Vision .. "- Твоя цель полностью исчезла или покинула мир. Ты бродишь в её пустой оболочке.\n"
            return Vision
        end

        if Target:IsPlayer() and not Target:Alive() then
            Vision = Vision .. "- ТВОЯ ЦЕЛЬ СЕЙЧАС МЕРТВА. Ты стоишь прямо над её неподвижным телом.\n"
            return Vision
        end

        local MyPos      = self:EyePos()
        local TargetEye  = Target.EyePos and Target:EyePos() or (Target:GetPos() + Vector(0, 0, 60))
        local Dist       = math.Round(math.sqrt(self:GetPos():DistToSqr(Target:GetPos())))
        local IsFacing   = self:CheckTargetFacingMe(Target)

        local Tr = util.TraceLine({
            start  = MyPos,
            endpos = TargetEye,
            filter = {self, Target}
        })
        local CanSeeDirectly = (Tr.Fraction >= 0.95)

        if CanSeeDirectly then
            Vision = Vision .. "- Цель в прямой видимости, дистанция " .. Dist .. " ед. ("
            if Dist < 100 then
                Vision = Vision .. "в упор перед тобой).\n"
            elseif Dist < 320 then
                Vision = Vision .. "очень близко).\n"
            else
                Vision = Vision .. "в отдалении).\n"
            end
        else
            Vision = Vision .. "- Цель скрылась за стеной/углом, дистанция ~" .. Dist .. " ед.\n"
        end

        if IsFacing then
            Vision = Vision .. "- Цель смотрит прямо тебе в глаза.\n"
        else
            Vision = Vision .. "- Цель повернулась к тебе спиной и не смотрит на тебя.\n"
        end

        if Target:IsPlayer() then
            if Target:Crouching() then
                Vision = Vision .. "- Цель испуганно присела на корточки.\n"
            end

            local Vel = Target:GetVelocity():Length2D()
            if Vel > 160 then
                Vision = Vision .. "- Цель быстро бежит.\n"
            elseif Vel < 10 then
                Vision = Vision .. "- Цель замерла неподвижно.\n"
            end

            if Target:FlashlightIsOn() then
                Vision = Vision .. "- Фонарик цели светит прямо на тебя.\n"
            end

            local Wep = Target:GetActiveWeapon()
            if IsValid(Wep) then
                Vision = Vision .. "- В руках у цели оружие: " .. Wep:GetClass() .. ".\n"
            end

            local Hp = Target:Health()
            if Hp < 35 then
                Vision = Vision .. "- Цель тяжело ранена (HP: " .. Hp .. ").\n"
            end
        end

        if self:GetHostile() then
            if self.HostilePhase == "ATTACKING" then
                Vision = Vision .. "- ТЫ В ЯРОСТИ! Ты идёшь в атаку, сбрасывая маску спокойствия.\n"
            else
                Vision = Vision .. "- ТЫ ПРИТВОРЯЕШЬСЯ ДРУГОМ, тихо усыпляя бдительность цели перед нападением.\n"
            end
        else
            Vision = Vision .. "- Ты спокоен, заворожён жертвой и стремишься стать её абсолютным отражением.\n"
        end

        return Vision
    end

    function ENT:BuildAIPrompt(TargetNick, SpecificPhrase)
        local SafeNick = GMM.AI.StripNonBMP(TargetNick)
        if string.Trim(SafeNick) == "" then
            SafeNick = "Игрок"
        end

        local SystemPrompt = "Ролевая игра в виртуальном мире Garry's Mod: " ..
                "ты играешь мистического персонажа 'Still Life' — цифровую копию и проекцию игрока " .. SafeNick .. ". " ..
                "Твой стиль: сюрреалистичные наблюдения, странные выводы, ощущение ошибки кода, задержки звука, повторов и симуляции. " ..
                "СТРОГОЕ ПРАВИЛО: НИКАКИХ ЗНАКОВ ВОПРОСА '?'! Никогда не задавай вопросов. Только странные утверждения. " ..
                "Говори от первого лица, кратко: ровно 1 короткая фраза без кавычек и вводных слов. " ..
                "В самом конце фразы обязательно укажи ровно одну команду действия: [CMD:POINT], [CMD:STARE], [CMD:TWITCH], [CMD:LAUGH], [CMD:CROUCH], [CMD:JUMP], [CMD:ATTACK], [CMD:FOLLOW] или [CMD:FLEE]."

        if GMM ~= nil and GMM.AI ~= nil and GMM.AI.NewPrompt ~= nil then
            local Builder = GMM.AI.NewPrompt()
            Builder:SetSystem(SystemPrompt)

            local StartIdx = math.max(1, #self.MimicPhrases - 8)
            local I = StartIdx
            while I <= #self.MimicPhrases do
                Builder:AddHistory("user", self.MimicPhrases[I])
                I = I + 1
            end

            local CurrentInput = self:BuildVisualPerceptionContext()
            if SpecificPhrase and SpecificPhrase ~= "" then
                CurrentInput = CurrentInput .. "\nМысль игрока: '" .. SpecificPhrase .. "'. Переверни её смысл с точки зрения симуляции!"
            else
                CurrentInput = CurrentInput .. "\nСпонтанно нарушь тишину странным утверждением."
            end

            return Builder:Build(CurrentInput)
        end

        local Prompt = SystemPrompt .. "\n\n"
        Prompt = Prompt .. self:BuildVisualPerceptionContext() .. "\n"

        Prompt = Prompt .. "Словарь игрока:\n"
        local StartIdx = math.max(1, #self.MimicPhrases - 8)
        local I = StartIdx
        while I <= #self.MimicPhrases do
            Prompt = Prompt .. "- " .. self.MimicPhrases[I] .. "\n"
            I = I + 1
        end

        if SpecificPhrase and SpecificPhrase ~= "" then
            Prompt = Prompt .. "\nМысль оригинала: '" .. SpecificPhrase .. "'. Искази её смысл!\n"
        else
            Prompt = Prompt .. "\nСпонтанная реплика двойника.\n"
        end

        return Prompt
    end

    function ENT:ExecuteAICommand(CmdName)
        local Target = self.TargetEntity

        if CmdName == "ATTACK" then
            if IsValid(Target) then
                self:SetHostile(true)
                self.HostilePhase = "ATTACKING"
                self:PerformAttack(Target)
            end
        elseif CmdName == "POINT" then
            if IsValid(Target) then
                self.loco:FaceTowards(Target:GetPos())
            end
            self:RestartGesture(ACT_GMOD_GESTURE_POINT)
        elseif CmdName == "SCREAM" then
            self:EmitSound("ambient/creatures/town_zombie_call1.wav", 88, math.random(110, 130))
            util.ScreenShake(self:GetPos(), 6, 60, 1.5, 450)
        elseif CmdName == "LAUGH" then
            self:EmitSound("ambient/creatures/town_zombie_call2.wav", 75, math.random(135, 155))
        elseif CmdName == "TWITCH" then
            self:RestartGesture(ACT_HL2MP_GESTURE_RANGE_ATTACK_MELEE)
            self.FreezeUntil = CurTime() + 1.2
        elseif CmdName == "JUMP" then
            if self.loco:IsOnGround() then
                self.loco:Jump()
            end
        elseif CmdName == "CROUCH" then
            self.ForceCrouchUntil = CurTime() + 6.0
            self:SetCopyingCrouch(true)
        elseif CmdName == "STARE" then
            self.FreezeUntil = CurTime() + 4.0
            if IsValid(Target) then
                self.loco:FaceTowards(Target:GetPos())
            end
        elseif CmdName == "FLEE" then
            self.FleeUntil = CurTime() + 4.5
        elseif CmdName == "FOLLOW" then
            self.FreezeUntil = 0
            self.FleeUntil   = 0
        end
    end

    function ENT:TriggerSpeechAI(ContextPhrase)
        if not self.IsTargetPlayer or self.ChatAIPending then return end

        local TargetNick = self.VictimNick or "Still Life"
        local IsThreat   = (self:GetHostile() and self.HostilePhase == "ATTACKING")

        local FallbackText = ContextPhrase
        if FallbackText == nil or FallbackText == "" then
            if #self.MimicPhrases > 0 then
                FallbackText = self.MimicPhrases[math.random(1, #self.MimicPhrases)]
            else
                FallbackText = DefaultSpookyPhrases[math.random(1, #DefaultSpookyPhrases)]
            end
        end

        if GMM ~= nil and GMM.AI ~= nil and GMM.AI.Ask ~= nil then
            self.ChatAIPending = true
            local Prompt = self:BuildAIPrompt(TargetNick, ContextPhrase)

            GMM.AI.Ask(Prompt, function(Success, Result)
                if not IsValid(self) then return end

                self.ChatAIPending = false
                local FinalText = ""

                if Success and Result and Result ~= "" and not GMM.AI.IsRefusal(Result) then
                    local Cleaned = SanitizeAIText(Result)

                    for Cmd in string.gmatch(Cleaned, "%[CMD:([%w_]+)%]") do
                        if self.ExecuteAICommand ~= nil then
                            self:ExecuteAICommand(string.upper(Cmd))
                        end
                    end
                    Cleaned = string.gsub(Cleaned, "%[CMD:[%w_]+%]", "")

                    Cleaned = StripAIEchoPrefixes(Cleaned)
                    Cleaned = string.gsub(Cleaned, "%?", ".")
                    FinalText = string.Trim(Cleaned)
                end

                if FinalText == "" or FinalText == "..." or GMM.AI.IsRefusal(FinalText) then
                    FinalText = CorruptSpeech(FallbackText, IsThreat)
                end

                self:BroadcastSpeech(TargetNick, FinalText)
            end, false)
        else
            local FinalText = CorruptSpeech(FallbackText, IsThreat)
            self:BroadcastSpeech(TargetNick, FinalText)
        end
    end

    function ENT:BroadcastSpeech(Name, Text)
        if not self.IsTargetPlayer then return end

        if GMM ~= nil and GMM.AI ~= nil and GMM.AI.IsRefusal ~= nil and GMM.AI.IsRefusal(Text) then
            return
        end

        local CleanText = SanitizeAIText(Text)
        CleanText = StripAIEchoPrefixes(CleanText)
        CleanText = string.gsub(CleanText, "%?", ".")

        net.Start(NetChat)
        net.WriteEntity(self)
        net.WriteString(Name)
        net.WriteString(CleanText)
        net.Broadcast()

        if self:GetHostile() and self.HostilePhase == "ATTACKING" then
            self:EmitSound("npc/zombie/zombie_alert" .. math.random(1, 3) .. ".wav", 80, math.random(90, 115))
        else
            self:EmitSound("ambient/levels/citadel/citadel_hit1.wav", 68, math.random(130, 160))
        end
    end

    function ENT:CheckTargetFacingMe(Target)
        if not IsValid(Target) then return false end
        local TargetAim = Target:GetForward()
        local ToMe = (self:GetPos() - Target:GetPos()):GetNormalized()
        return TargetAim:Dot(ToMe) > 0.40
    end

    function ENT:NavigateTo(GoalPos, DesiredSpeed)
        local Loco = self.loco
        if Loco == nil then return end

        Loco:SetDesiredSpeed(DesiredSpeed)

        if navmesh.IsLoaded() then
            if self.Path == nil then
                self.Path = Path("chase")
                self.Path:SetMinLookAheadDistance(120)
                self.Path:SetGoalTolerance(40)
            end

            local Now = CurTime()
            local NeedsRecompute = false

            if not self.Path:IsValid() then
                NeedsRecompute = true
            elseif self.CurrentPathGoal == nil then
                NeedsRecompute = true
            elseif self.CurrentPathGoal:DistToSqr(GoalPos) > (90 * 90) then
                NeedsRecompute = true
            elseif self.Path:GetAge() > 1.8 then
                NeedsRecompute = true
            end

            if NeedsRecompute and Now >= self.NextPathCompute then
                self.NextPathCompute = Now + 0.5
                self.CurrentPathGoal = Vector(GoalPos.x, GoalPos.y, GoalPos.z)
                self.Path:Compute(self, GoalPos)
            end

            if self.Path:IsValid() then
                self.Path:Update(self)
                return
            end
        end

        -- Прямое движение через Loco, если путь не строится
        Loco:FaceTowards(GoalPos)
        Loco:Approach(GoalPos, 1)
    end

    function ENT:PerformAttack(Target)
        local Now = CurTime()
        if Now < self.NextAttack then return end

        local HoldType = string.lower(self:GetMimicHoldType() or "normal")
        local WepModel = self:GetMimicWeaponModel() or ""
        local HasWeapon = (WepModel ~= "")

        self.loco:FaceTowards(Target:GetPos())

        -- Если инструмент - не стреляет пулями
        if IsNonCombatTool(self.CurrentWeaponClass) then
            local DistSqr = self:GetPos():DistToSqr(Target:GetPos())
            if DistSqr > AttackRangeSqr then
                self.NextAttack = Now + math.Rand(2.4, 4.5)
                self:RestartGesture(ACT_HL2MP_GESTURE_RANGE_ATTACK_PISTOL)
                self:EmitSound("weapons/pistol/pistol_empty.wav", 70, math.random(85, 105))
                return
            end
        end

        -- Реальное огнестрельное оружие
        local IsGun = HasWeapon and IsFirearmHoldType(HoldType) and not IsNonCombatTool(self.CurrentWeaponClass)
        if IsGun then
            if HoldType == "shotgun" then
                self.NextAttack = Now + math.Rand(3.2, 5.0)
                self:RestartGesture(ACT_HL2MP_GESTURE_RANGE_ATTACK_SHOTGUN)
            elseif HoldType == "smg" or HoldType == "ar2" then
                self.NextAttack = Now + math.Rand(1.8, 3.4)
                self:RestartGesture(ACT_HL2MP_GESTURE_RANGE_ATTACK_AR2)
            elseif HoldType == "revolver" then
                self.NextAttack = Now + math.Rand(2.6, 4.8)
                self:RestartGesture(ACT_HL2MP_GESTURE_RANGE_ATTACK_PISTOL)
            else
                self.NextAttack = Now + math.Rand(2.0, 3.8)
                self:RestartGesture(ACT_HL2MP_GESTURE_RANGE_ATTACK_PISTOL)
            end

            local ShotSounds = {
                ["smg"]      = "weapons/smg1/smg1_fire1.wav",
                ["ar2"]      = "weapons/ar2/fire1.wav",
                ["shotgun"]  = "weapons/shotgun/shotgun_fire7.wav",
                ["pistol"]   = "weapons/pistol/pistol_fire2.wav",
                ["revolver"] = "weapons/357/357_fire2.wav"
            }
            local Snd = ShotSounds[HoldType] or "weapons/smg1/smg1_fire1.wav"
            self:EmitSound(Snd, 82, math.random(88, 108))

            -- 80% шанс промаха
            local EyeP = self:EyePos()
            local TargetCenter = Target:WorldSpaceCenter()
            local TrueDir = (TargetCenter - EyeP):GetNormalized()
            local IsMiss = (math.random(1, 100) <= 80)
            local FireDir = TrueDir

            if IsMiss then
                local UpVec = Vector(0, 0, 1)
                local RightVec = TrueDir:Cross(UpVec)
                if RightVec:LengthSqr() < 0.001 then
                    RightVec = Vector(1, 0, 0)
                else
                    RightVec:Normalize()
                end
                local OrthoUp = RightVec:Cross(TrueDir):GetNormalized()

                local SpreadAngle = math.Rand(0, math.pi * 2)
                local MissDistance = math.Rand(0.24, 0.48)
                local Deviation = (RightVec * math.cos(SpreadAngle) + OrthoUp * math.sin(SpreadAngle)) * MissDistance
                FireDir = (TrueDir + Deviation):GetNormalized()
            else
                local SmallDev = VectorRand() * 0.04
                FireDir = (TrueDir + SmallDev):GetNormalized()
            end

            local BulletData = {}
            BulletData.Num      = (HoldType == "shotgun") and 6 or 1
            BulletData.Src      = EyeP
            BulletData.Dir      = FireDir
            BulletData.Spread   = (HoldType == "shotgun") and Vector(0.12, 0.12, 0) or Vector(0.015, 0.015, 0)
            BulletData.Tracer   = 1
            BulletData.Force    = 7
            BulletData.Damage   = (HoldType == "shotgun") and 7 or 15
            BulletData.Attacker = self
            self:FireBullets(BulletData)
            return
        end

        -- Ближний бой
        self.NextAttack = Now + 1.25
        self:RestartGesture(ACT_HL2MP_GESTURE_RANGE_ATTACK_MELEE)

        local ZombieSounds = {
            "npc/zombie/zo_attack1.wav",
            "npc/zombie/zo_attack2.wav",
            "npc/zombie/zombie_alert" .. math.random(1, 3) .. ".wav"
        }
        self:EmitSound(ZombieSounds[math.random(1, #ZombieSounds)], 80, math.random(85, 110))
        self:EmitSound("npc/zombie/claw_strike" .. math.random(1, 3) .. ".wav", 78, math.random(85, 105))

        local Dmg = DamageInfo()
        Dmg:SetAttacker(self)
        Dmg:SetInflictor(self)
        Dmg:SetDamage(AttackDamage)
        Dmg:SetDamageType(DMG_SLASH)
        Target:TakeDamageInfo(Dmg)
    end

    function ENT:ResolveSequenceName(IsMoving, IsCrouched, InAir)
        local RawHold = self:GetMimicHoldType()
        if RawHold == nil or RawHold == "" then RawHold = "normal" end
        local Aliases = HoldTypeAliases[string.lower(RawHold)] or {RawHold, "all"}

        if InAir then
            for A = 1, #Aliases do
                local JumpHold = "jump_" .. Aliases[A]
                if self:LookupSequence(JumpHold) >= 0 then return JumpHold end
            end
            local AirSeq = {"jump_all", "jump", "jump_holding_land"}
            for I = 1, #AirSeq do
                if self:LookupSequence(AirSeq[I]) >= 0 then return AirSeq[I] end
            end
            local FallbackJump = self:SelectWeightedSequence(ACT_JUMP)
            if FallbackJump and FallbackJump >= 0 then
                return self:GetSequenceName(FallbackJump)
            end
        end

        if IsCrouched then
            if IsMoving then
                for A = 1, #Aliases do
                    local CwalkHold = "cwalk_" .. Aliases[A]
                    if self:LookupSequence(CwalkHold) >= 0 then return CwalkHold end
                end
                local CrawlSeq = {"cwalk_all", "cwalk_01", "crawl"}
                for I = 1, #CrawlSeq do
                    if self:LookupSequence(CrawlSeq[I]) >= 0 then return CrawlSeq[I] end
                end
                local FallbackCwalk = self:SelectWeightedSequence(ACT_WALK_CROUCH)
                if FallbackCwalk and FallbackCwalk >= 0 then
                    return self:GetSequenceName(FallbackCwalk)
                end
            else
                for A = 1, #Aliases do
                    local CidleHold = "cidle_" .. Aliases[A]
                    if self:LookupSequence(CidleHold) >= 0 then return CidleHold end
                end
                local DuckSeq = {"cidle_all", "cidle_01", "crouch_idle"}
                for I = 1, #DuckSeq do
                    if self:LookupSequence(DuckSeq[I]) >= 0 then return DuckSeq[I] end
                end
                local FallbackCidle = self:SelectWeightedSequence(ACT_COVER_LOW)
                if FallbackCidle and FallbackCidle >= 0 then
                    return self:GetSequenceName(FallbackCidle)
                end
            end
        end

        if IsMoving then
            for A = 1, #Aliases do
                local RunHold = "run_" .. Aliases[A]
                if self:LookupSequence(RunHold) >= 0 then return RunHold end
                local WalkHold = "walk_" .. Aliases[A]
                if self:LookupSequence(WalkHold) >= 0 then return WalkHold end
            end
            local MoveSeq = {"run_all_01", "run_all", "walk_all_01", "walk_all"}
            for I = 1, #MoveSeq do
                if self:LookupSequence(MoveSeq[I]) >= 0 then return MoveSeq[I] end
            end
            local FallbackRun = self:SelectWeightedSequence(ACT_RUN)
            if FallbackRun and FallbackRun >= 0 then
                return self:GetSequenceName(FallbackRun)
            end
            local FallbackWalk = self:SelectWeightedSequence(ACT_WALK)
            if FallbackWalk and FallbackWalk >= 0 then
                return self:GetSequenceName(FallbackWalk)
            end
        end

        for A = 1, #Aliases do
            local IdleHold = "idle_" .. Aliases[A]
            if self:LookupSequence(IdleHold) >= 0 then return IdleHold end
        end

        local IdleSeq = {"idle_all_01", "idle_subtle", "idle01", "idle"}
        for I = 1, #IdleSeq do
            if self:LookupSequence(IdleSeq[I]) >= 0 then return IdleSeq[I] end
        end

        local FallbackIdle = self:SelectWeightedSequence(ACT_IDLE)
        if FallbackIdle and FallbackIdle >= 0 then
            return self:GetSequenceName(FallbackIdle)
        end

        return ""
    end

    function ENT:ApplyNativeSequence(SeqName)
        if SeqName == "" or self.CurrentAnimState == SeqName then return end

        local SeqId = self:LookupSequence(SeqName)
        if SeqId and SeqId >= 0 then
            self.CurrentAnimState = SeqName
            self:ResetSequence(SeqId)
            self:SetPlaybackRate(self.AnimPlaybackGlitch)
        end
    end

    function ENT:RunBehaviour()
        while true do
            local Now = CurTime()

            -- Периодический поиск цели, если при старте никого рядом не было
            if not IsValid(self.TargetEntity) and Now >= self.NextTargetScan then
                self.NextTargetScan = Now + 1.0
                self:SelectMimicTargetOnce()
            end

            local Target = self.TargetEntity

            if IsValid(Target) and Now >= self.NextMotionSample then
                self.NextMotionSample = Now + 0.6
                self:SampleVictimMotion(Target)
            end

            if Now >= self.NextWeaponSwitch then
                self.NextWeaponSwitch = Now + math.Rand(12.0, 24.0)
                self:SwitchRememberedWeapon()
            end

            if self.IsTargetPlayer then
                if self.NextScheduledSpeech > 0 and Now >= self.NextScheduledSpeech then
                    self.NextScheduledSpeech = 0
                    local LastText = ""
                    if #self.MimicPhrases > 0 then
                        LastText = self.MimicPhrases[#self.MimicPhrases]
                    end
                    self:TriggerSpeechAI(LastText)
                end

                if Now >= self.NextAutonomousSpeech and not self.ChatAIPending then
                    self.NextAutonomousSpeech = Now + math.Rand(40.0, 80.0)

                    local ContextToUse = ""
                    if #self.MimicPhrases > 0 then
                        ContextToUse = self.MimicPhrases[math.random(1, #self.MimicPhrases)]
                    else
                        ContextToUse = DefaultSpookyPhrases[math.random(1, #DefaultSpookyPhrases)]
                    end

                    self:TriggerSpeechAI(ContextToUse)
                end
            end

            if Now >= self.NextPhaseSwitch then
                if self.HostilePhase == "ATTACKING" then
                    self.HostilePhase = "CALM"
                    self:SetHostile(false)
                    self.NextPhaseSwitch = Now + math.Rand(14.0, 25.0)
                else
                    self.HostilePhase = "ATTACKING"
                    self:SetHostile(true)
                    self.NextPhaseSwitch = Now + math.Rand(10.0, 18.0)
                    self:EmitSound("npc/zombie/zombie_alert" .. math.random(1, 3) .. ".wav", 80, math.random(85, 110))
                    if self.IsTargetPlayer and math.random(1, 100) <= 25 and not self.ChatAIPending then
                        self:TriggerSpeechAI("")
                    end
                end
            end

            if self.HostilePhase == "ATTACKING" and Now >= self.NextZombieGrunt then
                self.NextZombieGrunt = Now + math.Rand(4.0, 8.0)
                self:EmitSound("npc/zombie/zombie_voice_idle" .. math.random(1, 14) .. ".wav", 75, math.random(80, 115))
            end

            local TargetLost = false
            if not IsValid(Target) then
                TargetLost = true
            elseif Target:IsPlayer() and not Target:Alive() then
                TargetLost = true
            elseif Target:Health() <= 0 then
                TargetLost = true
            end

            if TargetLost then
                if self.TargetDeadTime == 0 then
                    self.TargetDeadTime = Now
                    if IsValid(Target) then
                        self.LastTargetPos = Target:GetPos()
                    end
                end

                local DistDeathSqr = self:GetPos():DistToSqr(self.LastTargetPos)
                if DistDeathSqr > (260 * 260) then
                    self:NavigateTo(self.LastTargetPos, 140)
                    self:ApplyNativeSequence(self:ResolveSequenceName(true, false, not self.loco:IsOnGround()))
                else
                    if Now >= self.NextRestlessMove then
                        self.NextRestlessMove = Now + math.Rand(2.5, 5.0)
                        self.RestlessSpot = FindSafeRoamPosition(self.LastTargetPos, 50, 240)
                    end

                    if self.RestlessSpot ~= nil and self:GetPos():DistToSqr(self.RestlessSpot) > (30 * 30) then
                        self:NavigateTo(self.RestlessSpot, 115)
                        self:ApplyNativeSequence(self:ResolveSequenceName(true, false, not self.loco:IsOnGround()))
                    else
                        self.loco:SetDesiredSpeed(0)
                        self.loco:FaceTowards(self.LastTargetPos)
                        self:ApplyNativeSequence(self:ResolveSequenceName(false, false, false))
                    end
                end

                coroutine.wait(0.1)
            else
                self.TargetDeadTime = 0
                self.LastTargetPos  = Target:GetPos()
                local TargetPos     = self.LastTargetPos
                local DistSqr       = self:GetPos():DistToSqr(TargetPos)

                local IsCrouched = false
                if Now < self.ReplayUntil and self.ActiveReplayMotion ~= nil then
                    IsCrouched = self.ActiveReplayMotion.IsCrouched
                elseif math.random(1, 100) <= 22 and Now > self.ReplayUntil then
                    self:PickAndReplayMemoryMotion()
                end

                if Now < self.ForceCrouchUntil then
                    IsCrouched = true
                end
                self:SetCopyingCrouch(IsCrouched)

                if Now < self.FreezeUntil then
                    self.loco:SetDesiredSpeed(0)
                    self.loco:FaceTowards(TargetPos)
                    self:ApplyNativeSequence(self:ResolveSequenceName(false, IsCrouched, false))
                    coroutine.wait(0.08)
                elseif Now < self.FleeUntil then
                    local Away = (self:GetPos() - TargetPos):GetNormalized()
                    local FleePos = self:GetPos() + Away * 250
                    self:NavigateTo(FleePos, 220)
                    self:ApplyNativeSequence(self:ResolveSequenceName(true, IsCrouched, not self.loco:IsOnGround()))
                    coroutine.wait(0.05)
                else
                    local IsCurrentlyAttacking = self:GetHostile() and (self.HostilePhase == "ATTACKING")

                    if IsCurrentlyAttacking then
                        local HoldType = string.lower(self:GetMimicHoldType() or "normal")
                        local WepModel = self:GetMimicWeaponModel() or ""
                        local HasGun = (WepModel ~= "") and IsFirearmHoldType(HoldType) and not IsNonCombatTool(self.CurrentWeaponClass)

                        if HasGun and DistSqr <= GunFireRangeSqr then
                            self.loco:FaceTowards(TargetPos)
                            if Now >= self.NextAttack then
                                self:PerformAttack(Target)
                            end

                            -- Не зависать на месте при стрельбе, а постепенно подходить ближе
                            if DistSqr > (180 * 180) then
                                self:NavigateTo(TargetPos, 135)
                                self:ApplyNativeSequence(self:ResolveSequenceName(true, IsCrouched, not self.loco:IsOnGround()))
                            else
                                self.loco:SetDesiredSpeed(70)
                                self:ApplyNativeSequence(self:ResolveSequenceName(true, IsCrouched, false))
                            end
                        elseif DistSqr <= AttackRangeSqr then
                            self:PerformAttack(Target)
                        else
                            -- Агрессивное сближение на полной скорости
                            self:NavigateTo(TargetPos, 260)
                            self:ApplyNativeSequence(self:ResolveSequenceName(true, IsCrouched, not self.loco:IsOnGround()))
                        end
                    else
                        -- Спокойная фаза следования
                        if DistSqr > FollowRangeMaxSqr then
                            self:NavigateTo(TargetPos, 175)
                            self:ApplyNativeSequence(self:ResolveSequenceName(true, IsCrouched, not self.loco:IsOnGround()))
                        elseif DistSqr < FollowRangeMinSqr then
                            local PushAway = (self:GetPos() - TargetPos):GetNormalized()
                            self:NavigateTo(self:GetPos() + PushAway * 80, 110)
                            self:ApplyNativeSequence(self:ResolveSequenceName(true, IsCrouched, not self.loco:IsOnGround()))
                        else
                            -- Наблюдение или перемещение вокруг игрока
                            if Now >= self.NextRestlessMove then
                                self.NextRestlessMove = Now + math.Rand(2.0, 4.0)
                                self.RestlessSpot = FindSafeRoamPosition(TargetPos, 90, 180)
                            end

                            if self.RestlessSpot ~= nil and self:GetPos():DistToSqr(self.RestlessSpot) > (35 * 35) then
                                self:NavigateTo(self.RestlessSpot, 120)
                                self:ApplyNativeSequence(self:ResolveSequenceName(true, IsCrouched, not self.loco:IsOnGround()))
                            else
                                self.loco:SetDesiredSpeed(0)
                                local EyeP = Target.EyePos and Target:EyePos() or (Target:GetPos() + Vector(0, 0, 60))
                                self.loco:FaceTowards(EyeP)
                                self:ApplyNativeSequence(self:ResolveSequenceName(false, IsCrouched, false))
                            end
                        end
                    end

                    coroutine.wait(0.05)
                end
            end
        end
    end

    function ENT:BodyUpdate()
        local Velocity = self.loco:GetVelocity()
        local Speed2D  = Velocity:Length2D()

        if Speed2D > 12 then
            local PrevCycle = self:GetCycle()
            self:BodyMoveXY()
            if self:GetCycle() == PrevCycle then
                self:FrameAdvance()
            end
        else
            self:FrameAdvance()
        end
    end

    function ENT:OnStuck()
        self.loco:ClearStuck()
        if self.loco:IsOnGround() then
            self.loco:Jump()
        end
        if self.Path ~= nil and self.Path:IsValid() then
            self.Path:Invalidate()
        end
        self.NextPathCompute = 0
    end

    hook.Add("PlayerSay", "gmm_stilllife_record_chat", function(Ply, Text, TeamChat)
        if not IsValid(Ply) or not Ply:IsPlayer() or Text == nil or Text == "" then return end

        SavePlayerPhraseToFile(Ply, Text)

        local Entities = ents.FindByClass("gmm_stilllife")
        for I = 1, #Entities do
            local Ent = Entities[I]
            if IsValid(Ent) and Ent:GetMimicTarget() == Ply then
                Ent:OnPlayerSpoke(Ply, Text)
            end
        end
    end)
end

-- ======================================================================
-- КЛИЕНТ (CLIENT)
-- ======================================================================
if CLIENT then
    net.Receive(NetChat, function()
        local Ent  = net.ReadEntity()
        local Name = net.ReadString()
        local Text = net.ReadString()

        if GMM ~= nil and GMM.AI ~= nil and GMM.AI.IsRefusal ~= nil and GMM.AI.IsRefusal(Text) then
            return
        end

        local CleanText = SanitizeAIText(Text)
        CleanText = StripAIEchoPrefixes(CleanText)
        CleanText = string.gsub(CleanText, "%?", ".")

        local DisplayName = "<" .. Name .. "?>: "
        chat.AddText(Color(185, 185, 205), DisplayName, Color(245, 215, 215), CleanText)
    end)

    hook.Add("NetworkEntityCreated", "gmm_stilllife_corpse_color", function(ent)
        if IsValid(ent) and ent:GetClass() == "prop_ragdoll" then
            ent.GetPlayerColor = function(s)
                return s:GetNWVector("PlayerColor", Vector(1, 1, 1))
            end
        end
    end)

    function ENT:Initialize()
        self.WeaponClientside  = nil
        self.CachedWeaponModel = ""
        self.CachedModelName   = ""
        self.DistortionsSetup  = false

        -- Слои наклеенных моделей (без глитча и без мерцания)
        self.GluedLayers       = {}
        self.LayersCount       = 1
    end

    function ENT:OnRemove()
        if IsValid(self.WeaponClientside) then
            self.WeaponClientside:Remove()
            self.WeaponClientside = nil
        end
    end

    function ENT:SetupLayersAndDistortions()
        local Seed = self:GetMimicSeed()
        if Seed == nil or Seed == 0 then return end

        local BoneCount = self:GetBoneCount() or 0
        if BoneCount <= 0 then return end

        local CurSeed = Seed

        -- ОПРЕДЕЛЕНИЕ КОЛИЧЕСТВА НАКЛЕЕННЫХ МОДЕЛЕЙ (ЧАЩЕ ВСЕГО 1, ИНОГДА 2, РЕДКО 3 И 4)
        local LayerRoll
        LayerRoll, CurSeed = PseudoRandom(CurSeed, 0, 100)

        self.GluedLayers = {}
        if LayerRoll < 75 then
            self.LayersCount = 1
        elseif LayerRoll < 95 then
            self.LayersCount = 2
        elseif LayerRoll < 99 then
            self.LayersCount = 3
        else
            self.LayersCount = 4
        end

        -- Генерация фиксированных смещений для наклеенных слоев (статичные, не дёргаются)
        local L = 2
        while L <= self.LayersCount do
            local Fwd, Rgt, Up, Ptch, Yw, Rll
            Fwd,  CurSeed = PseudoRandom(CurSeed, -2.8, 2.8)
            Rgt,  CurSeed = PseudoRandom(CurSeed, -3.2, 3.2)
            Up,   CurSeed = PseudoRandom(CurSeed, -1.5, 1.5)
            Ptch, CurSeed = PseudoRandom(CurSeed, -2.5, 2.5)
            Yw,   CurSeed = PseudoRandom(CurSeed, -4.5, 4.5)
            Rll,  CurSeed = PseudoRandom(CurSeed, -2.5, 2.5)

            self.GluedLayers[#self.GluedLayers + 1] = {
                OffsetPos = Vector(Fwd, Rgt, Up),
                OffsetAng = Angle(Ptch, Yw, Rll)
            }
            L = L + 1
        end

        -- 80% СЛУЧАЕВ: КЛАССИЧЕСКИЙ ВАРИАНТ (НЕ ЛОМАТЬ КОСТИ)
        local VariantRoll
        VariantRoll, CurSeed = PseudoRandom(CurSeed, 0, 100)

        if VariantRoll < 80 then
            local I = 0
            while I < BoneCount do
                self:ManipulateBoneAngles(I, Angle(0, 0, 0))
                self:ManipulateBoneScale(I, Vector(1, 1, 1))
                self:ManipulateBonePosition(I, Vector(0, 0, 0))
                I = I + 1
            end

            local FlexNum = self:GetFlexNum() or 0
            local F = 0
            while F < FlexNum do
                local FName = string.lower(self:GetFlexName(F) or "")
                if string.find(FName, "smile") ~= nil then
                    self:SetFlexWeight(F, 0.35)
                elseif string.find(FName, "blink") ~= nil or string.find(FName, "wide") ~= nil then
                    self:SetFlexWeight(F, 0.25)
                end
                F = F + 1
            end

            self.DistortionsSetup = true
            return
        end

        -- 20% СЛУЧАЕВ: ИСКАЖЕНИЕ КОСТЕЙ
        local ArmRoll, LegRoll
        ArmRoll, CurSeed = PseudoRandom(CurSeed, 0, 100)
        LegRoll, CurSeed = PseudoRandom(CurSeed, 0, 100)

        local LeftArmMult, RightArmMult = 1.0, 1.0
        local LeftLegMult, RightLegMult = 1.0, 1.0

        if ArmRoll < 55 then
            local ArmSidePick
            ArmSidePick, CurSeed = PseudoRandom(CurSeed, 0, 100)
            if ArmSidePick < 50 then
                LeftArmMult  = 1.45
                RightArmMult = 0.65
            else
                LeftArmMult  = 0.65
                RightArmMult = 1.45
            end
        else
            LeftArmMult  = 1.30
            RightArmMult = 1.30
        end

        if LegRoll < 55 then
            local LegSidePick
            LegSidePick, CurSeed = PseudoRandom(CurSeed, 0, 100)
            if LegSidePick < 50 then
                LeftLegMult  = 1.45
                RightLegMult = 0.65
            else
                LeftLegMult  = 0.65
                RightLegMult = 1.45
            end
        else
            LeftLegMult  = 1.30
            RightLegMult = 1.30
        end

        local SeverityRoll, SSeed = PseudoRandom(CurSeed, 0, 100)
        CurSeed = SSeed

        local BaseIntensity = 0.35
        if SeverityRoll >= 75 and SeverityRoll < 92 then
            BaseIntensity = 0.65
        elseif SeverityRoll >= 92 then
            BaseIntensity = 1.05
        end

        local I = 0
        while I < BoneCount do
            local Name     = string.lower(self:GetBoneName(I) or "")
            local LimbType = DetectLimbType(Name)
            local Side     = DetectBoneSide(Name)

            local Intensity = BaseIntensity
            if LimbType == "ARM" then
                if Side == "LEFT" then
                    Intensity = BaseIntensity * LeftArmMult
                elseif Side == "RIGHT" then
                    Intensity = BaseIntensity * RightArmMult
                else
                    Intensity = BaseIntensity * ((LeftArmMult + RightArmMult) * 0.5)
                end
            elseif LimbType == "LEG" then
                if Side == "LEFT" then
                    Intensity = BaseIntensity * LeftLegMult
                elseif Side == "RIGHT" then
                    Intensity = BaseIntensity * RightLegMult
                else
                    Intensity = BaseIntensity * ((LeftLegMult + RightLegMult) * 0.5)
                end
            end

            local Ang   = Angle(0, 0, 0)
            local Scale = Vector(1, 1, 1)
            local Pos   = Vector(0, 0, 0)

            if IsHeadOrFaceBone(Name) then
                local P, Y, R
                P, CurSeed = PseudoRandom(CurSeed, -18.0, 18.0)
                Y, CurSeed = PseudoRandom(CurSeed, -22.0, 22.0)
                R, CurSeed = PseudoRandom(CurSeed, -16.0, 16.0)

                local Sx, Sy, Sz = 1.0, 1.0, 1.0
                local TypePick
                TypePick, CurSeed = PseudoRandom(CurSeed, 0, 100)

                if TypePick < 40 then
                    Sz, CurSeed = PseudoRandom(CurSeed, 1.3, 1.9)
                    Sx, CurSeed = PseudoRandom(CurSeed, 0.8, 1.05)
                    Sy, CurSeed = PseudoRandom(CurSeed, 0.8, 1.05)
                else
                    Sx, CurSeed = PseudoRandom(CurSeed, 1.2, 1.6)
                    Sy, CurSeed = PseudoRandom(CurSeed, 0.75, 0.95)
                    Sz, CurSeed = PseudoRandom(CurSeed, 0.9, 1.2)
                end

                local Px, Py, Pz
                Px, CurSeed = PseudoRandom(CurSeed, -1.8, 1.8)
                Py, CurSeed = PseudoRandom(CurSeed, -1.8, 1.8)
                Pz, CurSeed = PseudoRandom(CurSeed, -1.2, 1.2)

                Ang   = Angle(P * Intensity, Y * Intensity, R * Intensity)
                Scale = Vector(1.0 + (Sx - 1.0) * Intensity, 1.0 + (Sy - 1.0) * Intensity, 1.0 + (Sz - 1.0) * Intensity)
                Pos   = Vector(Px * Intensity, Py * Intensity, Pz * Intensity)

                self:ManipulateBoneAngles(I, Ang)
                self:ManipulateBoneScale(I, Scale)
                self:ManipulateBonePosition(I, Pos)

            elseif LimbType == "ARM" or LimbType == "LEG" then
                local P, Y, R
                P, CurSeed = PseudoRandom(CurSeed, -45.0, 45.0)
                Y, CurSeed = PseudoRandom(CurSeed, -50.0, 50.0)
                R, CurSeed = PseudoRandom(CurSeed, -45.0, 45.0)

                local DeformType
                DeformType, CurSeed = PseudoRandom(CurSeed, 0, 100)
                local Sx, Sy, Sz = 1.0, 1.0, 1.0

                if DeformType < 35 then
                    local Stretch
                    Stretch, CurSeed = PseudoRandom(CurSeed, 1.4, 2.3)
                    Sz = Stretch
                    Sx, CurSeed = PseudoRandom(CurSeed, 0.75, 0.95)
                    Sy, CurSeed = PseudoRandom(CurSeed, 0.75, 0.95)
                elseif DeformType < 70 then
                    local ShrinkLen
                    ShrinkLen, CurSeed = PseudoRandom(CurSeed, 0.5, 0.75)
                    Sz = ShrinkLen
                    Sx, CurSeed = PseudoRandom(CurSeed, 1.15, 1.35)
                    Sy, CurSeed = PseudoRandom(CurSeed, 1.15, 1.35)
                else
                    local Swell
                    Swell, CurSeed = PseudoRandom(CurSeed, 1.3, 1.8)
                    Sx = Swell
                    Sy = Swell
                    Sz, CurSeed = PseudoRandom(CurSeed, 1.1, 1.4)
                end

                local Px, Py, Pz
                Px, CurSeed = PseudoRandom(CurSeed, -2.0, 2.0)
                Py, CurSeed = PseudoRandom(CurSeed, -2.0, 2.0)
                Pz, CurSeed = PseudoRandom(CurSeed, -1.5, 1.5)

                Ang   = Angle(P * Intensity, Y * Intensity, R * Intensity)
                Scale = Vector(1.0 + (Sx - 1.0) * Intensity, 1.0 + (Sy - 1.0) * Intensity, 1.0 + (Sz - 1.0) * Intensity)
                Pos   = Vector(Px * Intensity, Py * Intensity, Pz * Intensity)

                self:ManipulateBoneAngles(I, Ang)
                self:ManipulateBoneScale(I, Scale)
                self:ManipulateBonePosition(I, Pos)

            elseif IsCoreBone(Name) then
                local ShouldDistortRoll
                ShouldDistortRoll, CurSeed = PseudoRandom(CurSeed, 0, 100)

                if ShouldDistortRoll < 25 then
                    local P, Y, R
                    P, CurSeed = PseudoRandom(CurSeed, -8.0, 8.0)
                    Y, CurSeed = PseudoRandom(CurSeed, -8.0, 8.0)
                    R, CurSeed = PseudoRandom(CurSeed, -6.0, 6.0)

                    Ang = Angle(P * Intensity, Y * Intensity, R * Intensity)
                    self:ManipulateBoneAngles(I, Ang)
                end
            end

            I = I + 1
        end

        local FlexNum = self:GetFlexNum() or 0
        local F = 0
        while F < FlexNum do
            local FName = string.lower(self:GetFlexName(F) or "")
            if string.find(FName, "jaw") ~= nil then
                self:SetFlexWeight(F, 0.65)
            elseif string.find(FName, "mouth") ~= nil or string.find(FName, "lip") ~= nil then
                self:SetFlexWeight(F, 0.50)
            elseif string.find(FName, "smile") ~= nil or string.find(FName, "sneer") ~= nil then
                self:SetFlexWeight(F, 0.55)
            elseif string.find(FName, "blink") ~= nil or string.find(FName, "wide") ~= nil then
                self:SetFlexWeight(F, 0.40)
            end
            F = F + 1
        end

        self.DistortionsSetup = true
    end

    function ENT:FindHandBoneMatrix()
        local Candidates = {
            "ValveBiped.Bip01_R_Hand",
            "ValveBiped.Anim_Attachment_RH",
            "RightHand",
            "ValveBiped.Bip01_R_Finger2",
            "ValveBiped.forward"
        }

        for I = 1, #Candidates do
            local BoneIndex = self:LookupBone(Candidates[I])
            if BoneIndex ~= nil and BoneIndex >= 0 then
                local Mat = self:GetBoneMatrix(BoneIndex)
                if Mat ~= nil then
                    return Mat
                end
            end
        end

        local AttId = self:LookupAttachment("anim_attachment_RH")
        if AttId ~= nil and AttId > 0 then
            local AttData = self:GetAttachment(AttId)
            if AttData ~= nil then
                local Mat = Matrix()
                Mat:SetTranslation(AttData.Pos)
                Mat:SetAngles(AttData.Ang)
                return Mat
            end
        end

        return nil
    end

    function ENT:RenderHeldWeaponPass(HandMatrix)
        local WepModel = self:GetMimicWeaponModel()
        if WepModel == nil or WepModel == "" or not util.IsValidModel(WepModel) then return end

        if self.CachedWeaponModel ~= WepModel then
            if IsValid(self.WeaponClientside) then
                self.WeaponClientside:Remove()
            end
            self.WeaponClientside = ClientsideModel(WepModel, RENDERGROUP_OPAQUE)
            if IsValid(self.WeaponClientside) then
                self.WeaponClientside:SetNoDraw(true)
            end
            self.CachedWeaponModel = WepModel
        end

        if not IsValid(self.WeaponClientside) or HandMatrix == nil then return end

        local WepPos = HandMatrix:GetTranslation()
        local WepAng = HandMatrix:GetAngles()

        WepAng:RotateAroundAxis(WepAng:Forward(), 180)
        WepAng:RotateAroundAxis(WepAng:Up(), 90)

        self.WeaponClientside:SetPos(WepPos)
        self.WeaponClientside:SetAngles(WepAng)
        self.WeaponClientside:DrawModel()
    end

    function ENT:Draw()
        local CurrentModel = self:GetModel()
        if self.CachedModelName ~= CurrentModel or not self.DistortionsSetup then
            self.CachedModelName = CurrentModel
            self:SetupLayersAndDistortions()
        end

        local BasePos = self:GetPos()
        local BaseAng = self:GetAngles()

        -- Основной рендер сущности
        self:DrawModel()

        -- Наклеенные слои (2-я, 3-я, 4-я модель) - стабильные, непрозрачные, без мерцания
        if #self.GluedLayers > 0 then
            local L = 1
            while L <= #self.GluedLayers do
                local Layer = self.GluedLayers[L]
                local OffPos, OffAng = LocalToWorld(Layer.OffsetPos, Layer.OffsetAng, BasePos, BaseAng)

                self:SetRenderOrigin(OffPos)
                self:SetRenderAngles(OffAng)
                self:DrawModel()

                L = L + 1
            end

            self:SetRenderOrigin(BasePos)
            self:SetRenderAngles(BaseAng)
        end

        local HandMatrix = self:FindHandBoneMatrix()
        if HandMatrix ~= nil then
            self:RenderHeldWeaponPass(HandMatrix)
        end
    end
end