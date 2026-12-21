--[[ ======================================================================
    GMM NEXTBOT: PAVE1 ZOMBIE
    STRICT PURE LUA 5.1. GARRY'S MOD ENTITY FILE.

    OPEN API
    GMM_S.Func.GetPavelThreat( Ent, Range )
        RETURNS NEAREST VALID PAVELZOMBIE INSIDE RANGE.
    GMM_S.Func.FleeStep( Bot, Threat, SpeedVal )
        PERFORMS ONE FLEE LOCOMOTION STEP AWAY FROM THREAT.
    GMM NETWORK
        gmm_PavelZombie_Voice: STRING PATH, UINT PITCH, FLOAT VOLUME.
    NETWORK VARS
        Glow, Feeding.
    APPEARANCE
        ENT:GetPlayerColor RETURNS PURE BLACK ( 0, 0, 0 ).
        USED BY THE PlayerColor MATPROXY FOR $playerclr MATERIALS.
        NO RENDER COLOR MODULATION IS PERFORMED.
    SPAWNMENU METADATA
        ENT.Information: RU SPAWNMENU DESCRIPTION.

    ENGINE CONTRACT
        ENT:Initialize, ENT:Think, ENT:RunBehaviour, ENT:BodyUpdate, ENT:Draw,
        ENT:OnInjured, ENT:OnKilled, ENT:OnRemove.
====================================================================== ]]

AddCSLuaFile()

ENT.Type      = "nextbot"
ENT.Base      = "base_nextbot"
ENT.PrintName = "Pave1 ZombШe"
ENT.Author    = "Woowz11"
ENT.Category  = "GMM"
ENT.Spawnable = GMM.Func.DoEntitiesUnlock()

ENT.Information = "Серия Pisehnik. Контракт GOLU: утилизация биомассы.\n" ..
        "Он не издаёт человеческих звуков и не идёт на переговоры: только смотрит,\n" ..
        "слушает шум и решает, чем ты для него являешься — долгом или помехой.\n\n" ..
        "Трупы для него не еда, а скорее подношение; кости он оставляет как подпись.\n" ..
        "Он долго помнит того, кто причинил ему боль, и иногда возвращается не за телом,\n" ..
        "а за обидчиком. Говорят, под кожей некоторых его обликов прячется нечто,\n" ..
        "что знает твоё имя ещё до первого удара."

if CLIENT then
    killicon.Add("gmm_pavelzombie", "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/icons/killicon_gore")
    language.Add("gmm_pavelzombie", "Pave1 ZombШe")
end

local ModelPavel     = "models/woowz11/player/pavelpistv.mdl"
local ModelPiss      = "models/woowz11/player/pisechnik.mdl"
local ModelPissStill = "models/woowz11/player/pisechnik_stilllife.mdl"
local ModelSponge    = "models/woowz_map/prikol/le_sponge_rag_player.mdl"

local ModelPlayerColor = Vector(0, 0, 0)

local Models = {
    {Weight = 50, Path = ModelPavel},
    {Weight = 1 , Path = ModelPiss},
    {Weight = 1 , Path = ModelPissStill},
    {Weight = 1 , Path = ModelSponge}
}

local ModelsWeightTotal = 0

for i = 1, #Models do
    ModelsWeightTotal = ModelsWeightTotal + Models[i].Weight
end

local Speed            = 220
local AttackRange      = 75
local AttackDamage     = 15
local AttackRageDamage = 35
local AttackDelay      = 1.35
local AttackWindupTime = 0.42

local AttackRangeSqr = AttackRange * AttackRange

local SmellRange    = 1000
local SmellRangeSqr = SmellRange * SmellRange

local WalkSeqNames = {
    "walk_zombie_01", "walk_zombie", "zombie_walk_01", "zombie_walk",
    "walk_all_panicked", "walk_all", "walk", "walk_all_moderate"
}
local RunSeqNames = {
    "run_zombie", "zombie_run", "run_all_panicked",
    "walk_zombie_01", "run_all", "run", "walk_all"
}
local IdleSeqNames = {
    "idle_zombie", "zombie_idle_01", "idle_all_01", "idle_all", "idle", "idle01", "reference"
}
local FeedSeqNames = {
    "cidle_all", "cidle", "crouch_idle"
}

local HeadEyeOffset = Vector(0, 0, 64)

local RageArmBoneNames = {
    "ValveBiped.Bip01_L_UpperArm",
    "ValveBiped.Bip01_R_UpperArm",
    "ValveBiped.Bip01_L_Forearm",
    "ValveBiped.Bip01_R_Forearm"
}

local RageArmSwingInterval = 0.45

local RageDuration         = 10
local RageDistanceIncrease = 350
local RageProgressTimeout  = 8
local RageCheckDelay       = 1
local RageSpeed            = 650
local RageAcceleration     = 1800
local RageDeceleration     = 400

local SightRange               = 2400
local SightRangeSqr            = SightRange * SightRange
local LoseSightDelay           = 1.5
local SearchDuration           = 12
local SearchArriveRange        = 90
local SearchArriveRangeSqr     = SearchArriveRange * SearchArriveRange
local SearchPauseMin           = 0.7
local SearchPauseMax           = 2.0
local SoundHearMin             = 68
local SoundInvestigateTime     = 7
local SoundInvestigateRange    = 1800
local SoundInvestigateRangeSqr = SoundInvestigateRange * SoundInvestigateRange
local IdleThinkDelay           = 0.25
local IdleWanderChance         = 0.12
local IdleWanderDistance       = 180
local AmbushMinRange           = 300
local AmbushMaxRange           = 850
local AmbushChance             = 0.18
local AmbushPauseMin           = 0.8
local AmbushPauseMax           = 1.8
local AmbushRushDuration       = 2.5
local LowHealthRatio           = 0.35
local LowHealthPriority        = 0.72

local UnseenChaseSpeed    = 70
local SearchSpeed         = 50
local HeardSpeed          = 65
local CorpseApproachSpeed = 65
local NoTargetAccel       = 420

local NavJumpCheckDelay = 0.35
local NavJumpCooldown   = 0.9
local NavJumpRangeSqr   = 220 * 220
local NavJumpLedgeSqr   = 150 * 150
local NavJumpMinHeight  = 24
local NavJumpMaxHeight  = 140

local CornerProbeDist    = 52
local CornerBlockTime    = 0.3
local CornerCheckDelay   = 0.12
local EscapeProbeDist    = 120
local EscapeDuration     = 0.55
local EscapeSpeed        = 110
local EscapeDirections   = 12

local PropPushRange            = 58
local PropPushDelay            = 0.25

local SatietyPerBite           = 1.8
local SatietyDecay             = 0.025
local SatietyFull              = 100
local SatietySearchThreshold   = 92
local CorpseThreatRange        = 360
local CorpseThreatRangeSqr     = CorpseThreatRange * CorpseThreatRange

local MinHeightUnits   = 68
local MaxHeightUnits   = 82
local BasePlayerHeight = 72

local MinModelScale = MinHeightUnits / BasePlayerHeight
local MaxModelScale = MaxHeightUnits / BasePlayerHeight

local SoundPitchMin = 90
local SoundPitchMax = 110

local VoiceVolume   = 2.5
local ZombieVolume  = 1
local VoiceRange    = 900
local VoiceRangeSqr = VoiceRange * VoiceRange

local NetVoice     = "gmm_PavelZombie_Voice"
local NwCorpseFlag = "gmm_PlayerCorpse"

local Sounds = {
    Idle = {
        "woowz11/pavelzombie/voice1.wav",
        "woowz11/pavelzombie/voice2.wav",
        "woowz11/pavelzombie/voice3.wav",
        "woowz11/pavelzombie/voice4.wav",
        "woowz11/pavelzombie/voice5.wav",
        "woowz11/pavelzombie/voice6.wav",
        "woowz11/pavelzombie/voice7.wav",
        "woowz11/pavelzombie/voice8.wav",
        "woowz11/pavelzombie/voice9.wav",
        "woowz11/pavelzombie/voice10.wav",
        "woowz11/pavelzombie/voice11.wav",
        "woowz11/pavelzombie/voice12.wav",
        "woowz11/pavelzombie/voice13.wav",
        "woowz11/pavelzombie/voice14.wav",
        "woowz11/pavelzombie/voice15.wav",
        "woowz11/pavelzombie/voice16.wav",
        "woowz11/pavelzombie/voice17.wav",
        "woowz11/pavelzombie/voice18.wav",
        "woowz11/pavelzombie/voice19.wav",
        "woowz11/pavelzombie/voice20.wav"
    },

    Alert = {
        "npc/zombie/zombie_alert1.wav",
        "npc/zombie/zombie_alert2.wav",
        "npc/zombie/zombie_alert3.wav",
        "woowz11/pavelzombie/voice1.wav",
        "woowz11/pavelzombie/voice2.wav",
        "woowz11/pavelzombie/voice3.wav",
        "woowz11/pavelzombie/voice4.wav",
        "woowz11/pavelzombie/voice5.wav",
        "woowz11/pavelzombie/voice6.wav",
        "woowz11/pavelzombie/voice7.wav",
        "woowz11/pavelzombie/voice8.wav",
        "woowz11/pavelzombie/voice9.wav",
        "woowz11/pavelzombie/voice10.wav",
        "woowz11/pavelzombie/voice11.wav",
        "woowz11/pavelzombie/voice12.wav",
        "woowz11/pavelzombie/voice13.wav",
        "woowz11/pavelzombie/voice14.wav",
        "woowz11/pavelzombie/voice15.wav",
        "woowz11/pavelzombie/voice16.wav",
        "woowz11/pavelzombie/voice17.wav",
        "woowz11/pavelzombie/voice18.wav",
        "woowz11/pavelzombie/voice19.wav",
        "woowz11/pavelzombie/voice20.wav"
    },

    Attack = {
        "npc/zombie/zo_attack1.wav",
        "npc/zombie/zo_attack2.wav",
        "woowz11/pavelzombie/voice1.wav",
        "woowz11/pavelzombie/voice2.wav",
        "woowz11/pavelzombie/voice3.wav",
        "woowz11/pavelzombie/voice4.wav",
        "woowz11/pavelzombie/voice5.wav",
        "woowz11/pavelzombie/voice6.wav",
        "woowz11/pavelzombie/voice7.wav",
        "woowz11/pavelzombie/voice8.wav",
        "woowz11/pavelzombie/voice9.wav",
        "woowz11/pavelzombie/voice10.wav",
        "woowz11/pavelzombie/voice11.wav",
        "woowz11/pavelzombie/voice12.wav",
        "woowz11/pavelzombie/voice13.wav",
        "woowz11/pavelzombie/voice14.wav",
        "woowz11/pavelzombie/voice15.wav",
        "woowz11/pavelzombie/voice16.wav",
        "woowz11/pavelzombie/voice17.wav",
        "woowz11/pavelzombie/voice18.wav",
        "woowz11/pavelzombie/voice19.wav",
        "woowz11/pavelzombie/voice20.wav"
    },

    Hurt = {
        "npc/zombie/zombie_pain1.wav",
        "npc/zombie/zombie_pain2.wav",
        "npc/zombie/zombie_pain3.wav",
        "npc/zombie/zombie_pain4.wav",
        "npc/zombie/zombie_pain5.wav",
        "npc/zombie/zombie_pain6.wav"
    },

    Death = {
        "npc/zombie/zombie_die1.wav",
        "npc/zombie/zombie_die2.wav",
        "npc/zombie/zombie_die3.wav",
        "woowz11/other/popy.wav"
    },

    Feed = {
        "npc/zombie/zombie_voice_idle1.wav",
        "npc/zombie/zombie_voice_idle2.wav",
        "npc/zombie/zombie_voice_idle3.wav",
        "npc/zombie/zombie_voice_idle4.wav",
        "npc/zombie/zombie_voice_idle5.wav",
        "npc/zombie/zombie_voice_idle6.wav",
        "woowz11/pavelzombie/voice1.wav",
        "woowz11/pavelzombie/voice2.wav",
        "npc/zombie/zombie_pain1.wav",
        "npc/zombie/zombie_pain2.wav",
        "npc/zombie/zombie_pain3.wav",
        "npc/zombie/zombie_pain4.wav",
        "npc/zombie/zombie_pain5.wav",
        "npc/zombie/zombie_pain6.wav",
        "npc/zombie/zo_attack1.wav",
        "npc/zombie/zo_attack2.wav"
    }
}

local HurtSoundDelay = 0.6

function ENT:SetupDataTables()
    self:NetworkVar("Bool", 0, "Glow")
    self:NetworkVar("Bool", 1, "Feeding")
end

function ENT:GetPlayerColor()
    return ModelPlayerColor
end

if SERVER then
    GMM_S      = GMM_S or {}
    GMM_S.Func = GMM_S.Func or {}

    local AiDisabledVar    = GetConVar("ai_disabled")
    local DeveloperVar     = GetConVar("developer")
    local IgnorePlayersVar = GetConVar("ai_ignoreplayers")

    local function IsAiDisabled()
        return AiDisabledVar ~= nil and AiDisabledVar:GetBool()
    end

    local function IsDeveloper()
        return DeveloperVar ~= nil and DeveloperVar:GetInt() > 0
    end

    local function IgnorePlayers()
        return IgnorePlayersVar ~= nil and IgnorePlayersVar:GetBool()
    end

    local function IsPavelFriend(Ent)
        if not IsValid(Ent) or not Ent:IsPlayer() then return false end

        local Mdl = string.lower(Ent:GetModel() or "")
        if Mdl == "" then return false end

        return Mdl == string.lower(ModelPavel)
    end

    -- Павел-скин был укушен зомби: пока действует «обида», он валидная цель,
    -- даже если обычно павел-зомби его считает другом.
    local function IsGrudgeEnemy(Zombie, Ent)
        if not IsValid(Zombie) or not IsValid(Ent) then return false end
        return Ent == Zombie.GrudgeTarget and CurTime() < (Zombie.GrudgeUntil or 0)
    end

    local function GetNavmeshGoal(Pos)
        if not navmesh.IsLoaded() then return Pos end
        local Area = navmesh.GetNearestNavArea(Pos, false, 500, false, true)
        if IsValid(Area) then
            return Area:GetClosestPointOnArea(Pos)
        end
        return Pos
    end

    util.AddNetworkString(NetVoice)

    local ClassName = "gmm_pavelzombie"
    local NwIced    = "gmm_Iced"

    local NpcSearchRange = 3000
    local RetargetDelay  = 0.5
    local GrudgeTime      = 3
    local PavelGrudgeTime = 20

    local IgnoreClasses = {
        gmm_pavelzombie     = true,
        npc_bullseye        = true,
        npc_grenade_frag    = true,
        npc_satchel         = true,
        npc_tripmine        = true,
        npc_furniture       = true,
        npc_crow            = true,
        npc_seagull         = true,
        npc_pigeon          = true,
        npc_cscanner        = true,
        npc_clawscanner     = true,
        npc_combinegunship  = true,
        npc_helicopter      = true,
        npc_combinedropship = true
    }

    GMM_S.Func.GetPavelThreat = function(Ent, Range)
        if IsAiDisabled() then return nil end

        local Pos     = Ent:GetPos()
        local BestSqr = Range * Range
        local Best    = nil

        for _, Zombie in ipairs(ents.FindByClass(ClassName)) do
            local DistSqr = Pos:DistToSqr(Zombie:GetPos())

            if DistSqr < BestSqr then
                BestSqr = DistSqr
                Best    = Zombie
            end
        end

        return Best
    end

    GMM_S.Func.FleeStep = function(Bot, Threat, SpeedVal)
        local Pos  = Bot:GetPos()
        local Away = Pos - Threat:GetPos()

        Away.z = 0

        if Away:LengthSqr() < 1 then
            Away = VectorRand()
            Away.z = 0
        end

        Away:Normalize()

        local Goal = Pos + Away * 200
        local Loco = Bot.loco

        Loco:SetDesiredSpeed(SpeedVal)
        Loco:FaceTowards(Goal)
        Loco:Approach(Goal, 1)
    end

    local function IsEnemyValid(Ent, Zombie)
        if not IsValid(Ent) then return false end

        if Ent:IsPlayer() then
            if IsPavelFriend(Ent) then
                return Zombie ~= nil and IsGrudgeEnemy(Zombie, Ent)
                    and not IgnorePlayers() and Ent:Alive() and not Ent:IsFlagSet(FL_NOTARGET)
            end
            return not IgnorePlayers() and Ent:Alive() and not Ent:IsFlagSet(FL_NOTARGET)
        end

        if not Ent:IsNPC() and not Ent:IsNextBot() then return false end
        if IgnoreClasses[Ent:GetClass()] then return false end
        if Ent:Health() <= 0 then return false end
        if Ent:IsFlagSet(FL_NOTARGET) then return false end

        return true
    end

    local function GetEnemyDistSqr(Zombie, Enemy)
        local MyPos = Zombie:GetPos()

        if Enemy:IsPlayer() then return MyPos:DistToSqr(Enemy:GetPos()) end

        return MyPos:DistToSqr(Enemy:NearestPoint(MyPos))
    end

    local CorpseOfferDelay     = 0.05
    local CorpseOfferRetry     = 0.15
    local CorpseOfferTries     = 5
    local CorpseNoticeRange    = 700
    local CorpseNoticeRangeSqr = CorpseNoticeRange * CorpseNoticeRange
    local CorpseNavTolerance   = 140 * 140
    local CorpseMaxTime        = 600

    local PlayerCorpseLife = 600

    local FetchTimeout = 14
    local GrabRange    = 85
    local GrabRangeSqr = GrabRange * GrabRange

    local DragSpeed        = 100
    local DragTimeout      = 24
    local DragDistMin      = 700
    local DragDistMax      = 1800
    local DragTries        = 10
    local DragFallbackMin  = 220
    local DragFallbackMax  = 650
    local DragFloorDepth   = 80
    local DragFloorDiff    = 96
    local DragArriveRange  = 60
    local DragArriveSqr    = DragArriveRange * DragArriveRange
    local DragDecalDelay   = 0.3
    local DragGrabRetries  = 4
    local DragGrabDelay    = 0.5

    local GripForward   = 34
    local GripHeight    = 26
    local GripPull      = 26
    local GripBreakDist = 420
    local GripBreakSqr  = GripBreakDist * GripBreakDist
    local MaxGripBreaks = 3

    local FeedRange         = 75
    local FeedRangeSqr      = FeedRange * FeedRange
    local FeedArriveTimeout = 6
    local FeedRestTime      = 2.5

    local CorpseStuckTime    = 2.5
    local CorpseStuckNearSqr = 400 * 400

    local BiteDelay     = 0.95
    local BoneBites     = 5
    local MinScale      = 0.01
    local FallbackItems = 3
    local TugSpeed      = 40

    local BloodSpread    = 36
    local BiteBlood      = 2
    local FinishBlood    = 5
    local BiteDecals     = 2
    local BloodyFeetTime = 25
    local BloodStepDelay = 0.35

    local EatSounds = {
        "physics/flesh/flesh_squishy_impact_hard1.wav",
        "physics/flesh/flesh_squishy_impact_hard2.wav",
        "physics/flesh/flesh_squishy_impact_hard3.wav",
        "physics/flesh/flesh_squishy_impact_hard4.wav"
    }

    local FinishSound = "physics/flesh/flesh_bloody_break.wav"

    local GripBones = {
        "ValveBiped.Bip01_R_Hand",
        "ValveBiped.Bip01_L_Hand",
        "ValveBiped.Bip01_R_Foot",
        "ValveBiped.Bip01_L_Foot",
        "ValveBiped.Bip01_Head1"
    }

    local EatOrder = {
        "ValveBiped.Bip01_R_Hand",
        "ValveBiped.Bip01_R_Forearm",
        "ValveBiped.Bip01_L_Hand",
        "ValveBiped.Bip01_L_Forearm",

        "ValveBiped.Bip01_R_Foot",
        "ValveBiped.Bip01_R_Calf",
        "ValveBiped.Bip01_L_Foot",
        "ValveBiped.Bip01_L_Calf",

        "ValveBiped.Bip01_R_UpperArm",
        "ValveBiped.Bip01_L_UpperArm",
        "ValveBiped.Bip01_R_Thigh",
        "ValveBiped.Bip01_L_Thigh",

        "ValveBiped.Bip01_Head1",
        "ValveBiped.Bip01_Spine2",
        "ValveBiped.Bip01_Pelvis"
    }

    local GripTarget  = Vector()
    local GripVel     = Vector()
    local TugVec      = Vector()
    local ScaleVec    = Vector(1, 1, 1)
    local DecalStart  = Vector()
    local DecalEnd    = Vector()
    local DecalFilter = {}

    local EdibleSurfaceProps = {
        flesh       = true,
        bloodyflesh = true,
        alienflesh  = true,
        zombieflesh = true,
        antlion     = true,
        watermelon  = true,
        armorflesh  = true
    }

    local InedibleModelWords = {
        "skeleton",
        "strider",
        "dog.mdl",
        "hunter",
        "turret",
        "manhack",
        "scanner",
        "rollermine",
        "helicopter",
        "gunship",
        "dropship"
    }

    local EdibleMaterialWords = {
        "flesh",
        "meat",
        "alien",
        "watermelon",
        "melon",
        "antlion",
        "headcrab",
        "gib",
        "gore",
        "skin",
        "body"
    }

    local function GetCorpsePos(Corpse)
        if not IsValid(Corpse) then return nil end

        if IsValid(Corpse:GetParent()) then
            return Corpse:GetPos()
        end

        local Phys = Corpse:GetPhysicsObjectNum(0)
        if IsValid(Phys) then return Phys:GetPos() end

        return Corpse:WorldSpaceCenter()
    end

    local function GetCorpseDistSqr(BotPos, Corpse)
        local Pos = GetCorpsePos(Corpse)
        if Pos == nil then return math.huge end

        local d1 = BotPos:DistToSqr(Pos)
        local d2 = BotPos:DistToSqr(Corpse:NearestPoint(BotPos))

        return math.min(d1, d2)
    end

    local ForbiddenCorpseModels = {
        ["models/woowz11/player/pavelpistv.mdl"] = true,
        ["models/woowz_map/prikol/le_sponge_rag_player.mdl"] = true
    }

    local function IsEdibleCorpse(Corpse)
        if not IsValid(Corpse) then return false end
        if Corpse.GMMIsSkeleton then return false end

        local Model = string.lower(Corpse:GetModel() or "")
        if ForbiddenCorpseModels[Model] then
            return false
        end

        for i = 1, #InedibleModelWords do
            if string.find(Model, InedibleModelWords[i], 1, true) then
                return false
            end
        end

        if Corpse:GetNWBool(NwCorpseFlag) then return true end

        local PhysCount = Corpse:GetPhysicsObjectCount()
        for i = 0, PhysCount - 1 do
            local Phys = Corpse:GetPhysicsObjectNum(i)
            if IsValid(Phys) then
                local Mat = string.lower(Phys:GetMaterial() or "")
                if EdibleSurfaceProps[Mat] or string.find(Mat, "flesh", 1, true) then
                    return true
                end
            end
        end

        local Pelvis = Corpse:LookupBone("ValveBiped.Bip01_Pelvis")
        local Head   = Corpse:LookupBone("ValveBiped.Bip01_Head1")
        if (Pelvis ~= nil and Pelvis >= 0) or (Head ~= nil and Head >= 0) then
            return true
        end

        local Materials = Corpse:GetMaterials()
        if Materials ~= nil then
            for i = 1, #Materials do
                local Material = string.lower(Materials[i] or "")
                if string.find(Material, "skeleton", 1, true) then
                    return false
                end
                for j = 1, #EdibleMaterialWords do
                    if string.find(Material, EdibleMaterialWords[j], 1, true) then
                        return true
                    end
                end
            end
        end

        return false
    end

    local function IsCorpseUsable(Corpse)
        if not IsValid(Corpse) then return false end
        if not Corpse:IsRagdoll() then return false end
        if Corpse:GetPhysicsObjectCount() < 1 then return false end
        if Corpse.GMMStatue then return false end
        if Corpse:GetNWBool(NwIced) then return false end
        if not IsEdibleCorpse(Corpse) then return false end

        return true
    end

    local function CollectBones(Ent, Bone, Seen, Out)
        if Seen[Bone] then return end

        Seen[Bone]    = true
        Out[#Out + 1] = Bone

        local Children = Ent:GetChildBones(Bone)
        if Children == nil then return end

        for i = 1, #Children do
            CollectBones(Ent, Children[i], Seen, Out)
        end
    end

    local function BuildEatList(Corpse)
        local List = {}
        local Seen = {}

        for i = 1, #EatOrder do
            local Bone = Corpse:LookupBone(EatOrder[i])

            if Bone ~= nil and Bone >= 0 and not Seen[Bone] then
                local Bones = {}

                CollectBones(Corpse, Bone, Seen, Bones)

                List[#List + 1] = {Root = Bone, Bones = Bones}
            end
        end

        if #List == 0 then
            for i = 1, FallbackItems do
                List[i] = {Root = nil, Bones = {}}
            end
        end

        for i = #List, 2, -1 do
            local RandomIndex = math.random(i)
            List[i], List[RandomIndex] = List[RandomIndex], List[i]
        end

        return List
    end

    local function GetItemPos(Corpse, Item)
        if Item.Root ~= nil then
            local Pos = Corpse:GetBonePosition(Item.Root)
            if Pos ~= nil then return Pos end
        end

        return GetCorpsePos(Corpse) or Corpse:WorldSpaceCenter()
    end

    local function CreateSkeletonFromCorpse(Corpse)
        if not IsValid(Corpse) then return end

        local SkeletonModel = "models/player/skeleton.mdl"

        if not util.IsValidModel(SkeletonModel) then
            Corpse:Remove()
            return
        end

        local Pos = GetCorpsePos(Corpse) or Corpse:GetPos()
        local Ang = Corpse:GetAngles()

        local Skeleton = ents.Create("prop_ragdoll")

        if not IsValid(Skeleton) then
            Corpse:Remove()
            return
        end

        Skeleton:SetModel(SkeletonModel)
        Skeleton:SetPos(Pos)
        Skeleton:SetAngles(Ang)
        Skeleton:Spawn()
        Skeleton:Activate()
        Skeleton:SetSkin(2)
        Skeleton:SetCollisionGroup(COLLISION_GROUP_NONE)

        Skeleton.GMMIsSkeleton = true

        local PhysCount = Skeleton:GetPhysicsObjectCount()

        for i = 0, PhysCount - 1 do
            local SkeletonBone = Skeleton:TranslatePhysBoneToBone(i)

            if SkeletonBone ~= nil and SkeletonBone >= 0 then
                local BoneName   = Skeleton:GetBoneName(SkeletonBone)
                local CorpseBone = Corpse:LookupBone(BoneName)

                if CorpseBone ~= nil and CorpseBone >= 0 then
                    local CorpsePhysId = Corpse:TranslateBoneToPhysBone(CorpseBone)

                    if CorpsePhysId ~= nil and CorpsePhysId >= 0 then
                        local SourcePhys = Corpse:GetPhysicsObjectNum(CorpsePhysId)
                        local TargetPhys = Skeleton:GetPhysicsObjectNum(i)

                        if IsValid(SourcePhys) and IsValid(TargetPhys) then
                            TargetPhys:SetPos(SourcePhys:GetPos())
                            TargetPhys:SetAngles(SourcePhys:GetAngles())
                            TargetPhys:Wake()
                        end
                    end
                end
            end
        end

        Corpse:Remove()

        return Skeleton
    end

    local function PlaceBlood(Pos, Spread, IgnoreA, IgnoreB)
        DecalFilter[1] = IgnoreA
        DecalFilter[2] = IgnoreB

        DecalStart.x = Pos.x + math.Rand(-Spread, Spread)
        DecalStart.y = Pos.y + math.Rand(-Spread, Spread)
        DecalStart.z = Pos.z + 16

        DecalEnd.x = DecalStart.x
        DecalEnd.y = DecalStart.y
        DecalEnd.z = Pos.z - 48

        util.Decal("Blood", DecalStart, DecalEnd, DecalFilter)
    end

    local function BloodBurst(Pos, Count)
        for i = 1, Count do
            local Data = EffectData()
            Data:SetOrigin(Pos)
            Data:SetNormal(VectorRand())
            Data:SetScale(1)
            Data:SetColor(BLOOD_COLOR_RED)

            util.Effect("BloodImpact", Data)
        end
    end

    local function TugCorpse(Corpse)
        local Count = Corpse:GetPhysicsObjectCount()
        if Count < 1 then return end

        local Phys = Corpse:GetPhysicsObjectNum(math.random(0, Count - 1))
        if not IsValid(Phys) then return end

        TugVec.x = math.Rand(-1, 1) * TugSpeed
        TugVec.y = math.Rand(-1, 1) * TugSpeed
        TugVec.z = math.Rand(0.1, 0.5) * TugSpeed

        Phys:AddVelocity(TugVec)
    end

    function ENT:InitState()
        local Now = CurTime()

        self.ModelScale = 1
        self.IsRareSkin = false

        self.HeadYaw           = 0
        self.HeadPitch         = 0
        self.NextAttack        = 0
        self.AttackState       = nil
        self.AttackStrikeTime  = 0
        self.AttackTargetEnemy = nil
        self.NextHurtSound     = 0
        self.NextRetarget      = 0
        self.WalkSeq           = -1
        self.RunSeq            = -1
        self.IdleSeq           = -1
        self.FeedSeq           = -1

        self.Corpse         = nil
        self.CorpseState    = nil
        self.CorpseDeadline = 0
        self.StateUntil     = 0
        self.GripBreaks     = 0
        self.GripPhys       = 0
        self.GripBroken     = false
        self.OldGroup       = nil
        self.DragPos        = nil
        self.GrabTries      = 0
        self.NextGrabTry    = 0
        self.NextDragDecal  = 0
        self.EatList        = {}
        self.EatIndex       = 1
        self.EatBites       = 0
        self.NextBite       = 0
        self.NextFeedSound  = 0
        self.CorpseParented = false
        self.FeedOldGroup   = nil
        self.FeedOldSolid   = nil
        self.FeedEnd        = nil
        self.NextBloodDecal = 0
        self.BloodyUntil    = 0

        self.NextNavJump      = 0
        self.NextNavJumpCheck = 0
        self.CorpseStuckSince = nil
        self.NextCorpseFollow = 0
        self.FeedPhysLocal    = nil
        self.NavJumpActive    = false
        self.NavJumpUntil     = 0
        self.NavJumpTarget    = nil
        self.NavJumpAirSpeed  = 0

        self.EscapeDir          = nil
        self.EscapeUntil        = 0
        self.NextCornerCheck    = 0
        self.CornerBlockedSince = nil
        self.StuckStreak        = 0
        self.LastStuckTime      = 0

        self.RageUntil          = 0
        self.WasRaging          = false
        self.RageSoundPlayed    = false
        self.NextRageSound      = 0
        self.ExhaustedUntil     = 0
        self.IrritatedUntil     = 0
        self.NextRageCheck      = 0
        self.LastTargetDistance = nil
        self.TargetProgressTime = 0
        self.NextRageArmSwing   = 0
        self.RageArmsActive     = false
        self.RageArmBones       = {}

        self.NextCorpseSearch = 0

        self.LastSeenPos          = nil
        self.LastSeenTarget       = nil
        self.LastSeenTime         = 0
        self.SearchUntil          = 0
        self.SearchPos            = nil
        self.SearchNextMove       = 0
        self.SearchPauseUntil     = 0
        self.SearchLookUntil      = 0
        self.SearchLookPos        = nil
        self.HeardPos             = nil
        self.HeardUntil           = 0
        self.HeardSource          = nil
        self.NextIdleThink        = 0
        self.IdleUntil            = 0
        self.IdleLookPos          = nil
        self.IdleWanderPos        = nil
        self.AmbushUntil          = 0
        self.AmbushRushUntil      = 0
        self.AmbushTarget         = nil
        self.GrudgeTarget         = nil
        self.GrudgeUntil          = 0
        self.NextPropPush         = 0
        self.Satiety              = 0
        self.FeedBiteDelay        = BiteDelay
        self.LastVisibleTarget    = nil
        self.NextSoundInvestigate = 0

        self.FeedArms          = {}
        self.FeedArmsActive    = false
        self.NextFeedArmUpdate = 0
        self.FeedTearDir       = 1
        self.NextVoiceTime     = 0

        self.Path            = nil
        self.NextPathCompute = 0
        self.CurrentPathGoal = nil
        self.WaterWalking    = false
    end

    function ENT:ApplyHeightScale()
        local Scale = math.Rand(MinModelScale, MaxModelScale)
        self.ModelScale = Scale

        self:SetModelScale(Scale, 0)
        self:SetCollisionBounds(Vector(-16, -16, 0), Vector(16, 16, 72))

        self.HullMins = Vector(-16, -16, 0)
        self.HullMaxs = Vector(16, 16, 72)

        if self.loco ~= nil then
            self.loco:SetStepHeight(36)
            self.loco:SetJumpHeight(64)
            self.loco:SetAcceleration(900)
            self.loco:SetDeceleration(900)
            self.loco:SetDesiredSpeed(Speed * math.Clamp(0.85 + Scale * 0.2, 0.8, 1.35))
        end
    end

    function ENT:FindSeq(Names, Acts)
        for i = 1, #Names do
            local Seq = self:LookupSequence(Names[i])
            if Seq ~= nil and Seq >= 0 then return Seq end
        end

        for i = 1, #Acts do
            local Seq = self:SelectWeightedSequence(Acts[i])
            if Seq ~= nil and Seq >= 0 then return Seq end
        end

        return -1
    end

    function ENT:ApplyLook(ModelPath)
        for i = 0, self:GetNumBodyGroups() - 1 do
            local BgName = string.lower(self:GetBodygroupName(i) or "")
            if BgName == "headphones" or BgName == "headphone" then
                local HasHeadphones = (math.random(1, 2) == 1)
                self:SetBodygroup(i, HasHeadphones and 1 or 0)
            end
        end

        if ModelPath == ModelPavel then
            local IsRare = (math.random(1, 10) == 1)
            self.IsRareSkin = IsRare

            pcall(function()
                local Group = self:FindBodygroupByName("Head")
                if Group ~= nil and Group >= 0 then
                    local Count = self:GetBodygroupCount(Group)
                    if Count ~= nil and Count > 1 then
                        self:SetBodygroup(Group, math.random(1, Count - 1))
                    end
                end

                if IsRare then
                    self:SetSkin(3)
                else
                    self:SetSkin(1)
                end
            end)
            return
        end

        if ModelPath == ModelPiss or ModelPath == ModelPissStill then
            pcall(function()
                local Skins = self:SkinCount() or 0
                if Skins > 0 then self:SetSkin(math.random(0, Skins - 1)) end
            end)
        end
    end

    local function PickModel()
        local Roll = math.Rand(0, ModelsWeightTotal)

        for i = 1, #Models do
            Roll = Roll - Models[i].Weight
            if Roll <= 0 then return Models[i].Path end
        end

        return Models[1].Path
    end

    function ENT:Initialize()
        self:InitState()

        local ModelPath = PickModel()
        self:SetModel(ModelPath)
        self:SetHealth(250)
        self:SetMaxHealth(250)
        self:SetCollisionGroup(COLLISION_GROUP_NPC)
        self:SetSolid(SOLID_BBOX)
        self:SetMoveType(MOVETYPE_STEP)
        self:SetCollisionBounds(Vector(-16, -16, 0), Vector(16, 16, 72))
        self:SetCustomCollisionCheck(true)

        self:ApplyLook(ModelPath)
        self:SetGlow(ModelPath ~= ModelSponge)

        local Loco = self.loco
        Loco:SetDesiredSpeed(Speed)
        Loco:SetAcceleration(900)
        Loco:SetDeceleration(900)
        Loco:SetJumpHeight(64)
        Loco:SetStepHeight(36)
        if Loco.SetAvoidAllowed then Loco:SetAvoidAllowed(false) end

        self:ApplyHeightScale()

        self.WalkSeq = self:FindSeq(WalkSeqNames, {ACT_HL2MP_WALK_ZOMBIE, ACT_HL2MP_WALK, ACT_WALK})
        self.RunSeq  = self:FindSeq(RunSeqNames,  {ACT_HL2MP_RUN_ZOMBIE, ACT_HL2MP_RUN, ACT_RUN})
        self.IdleSeq = self:FindSeq(IdleSeqNames, {ACT_HL2MP_IDLE_ZOMBIE, ACT_HL2MP_IDLE, ACT_IDLE})
        self.FeedSeq = self:FindSeq(FeedSeqNames, {ACT_HL2MP_IDLE_CROUCH, ACT_CROUCHIDLE})

        if self.WalkSeq < 0 then self.WalkSeq = self.RunSeq end
        if self.RunSeq < 0 then self.RunSeq = self.WalkSeq end

        if self.WalkSeq < 0 then
            print("[GMM] [WARN] PAVELZOMBIE WALK SEQUENCE NOT FOUND! MODEL: " .. ModelPath)
        end

        self.Target = self:FindNearestEnemy()

        local InitialSeq = self.IdleSeq >= 0 and self.IdleSeq or self.WalkSeq
        if InitialSeq >= 0 then
            self:ResetSequence(InitialSeq)
            self:SetPlaybackRate(1)
        end
    end

    function ENT:IsRaging()
        return CurTime() < self.RageUntil
    end

    function ENT:EnterRage(Reason)
        local Now = CurTime()

        self.RageUntil        = math.max(self.RageUntil, Now + RageDuration)
        self.NextRageArmSwing = 0

        if not self.RageSoundPlayed or Now >= (self.NextRageSound or 0) then
            self.RageSoundPlayed = true
            self.NextRageSound   = Now + 3

            self:PlayVoice("Attack")
        end
    end

    function ENT:CalmDown()
        self.RageUntil          = 0
        self.RageSoundPlayed    = false
        self.LastTargetDistance = nil
        self.TargetProgressTime = 0
    end

    function ENT:UpdateRageState(Target, Now)
        if not IsValid(Target) then
            self.LastTargetDistance = nil
            self.TargetProgressTime = 0
            return
        end

        if Now < self.NextRageCheck then return end

        self.NextRageCheck = Now + RageCheckDelay

        local Distance = self:GetPos():Distance(Target:GetPos())

        if self.LastTargetDistance == nil then
            self.LastTargetDistance = Distance
            self.TargetProgressTime = Now
            return
        end

        local DistanceChange = Distance - self.LastTargetDistance

        if DistanceChange >= RageDistanceIncrease then
            self:EnterRage("TARGET_ESCAPING")
            self.TargetProgressTime = Now
        elseif Distance < self.LastTargetDistance - 10 then
            self.TargetProgressTime = Now
        elseif Distance > 200 and Now - self.TargetProgressTime >= RageProgressTimeout then
            self:EnterRage("NO_PROGRESS")
            self.TargetProgressTime = Now
        end

        self.LastTargetDistance = Distance
    end

    function ENT:FindNearestPlayer()
        local Best     = nil
        local BestDist = math.huge
        local MyPos    = self:GetPos()

        for _, Ply in ipairs(player.GetAll()) do
            if not IgnorePlayers() and IsValid(Ply) and Ply:Alive() and not Ply:IsFlagSet(FL_NOTARGET) and not IsPavelFriend(Ply) then
                local Dist = MyPos:DistToSqr(Ply:GetPos())
                if Dist < BestDist then
                    Best     = Ply
                    BestDist = Dist
                end
            end
        end

        return Best
    end

    local function CanSeeTarget(Bot, Target)
        if not IsValid(Target) then return false end

        local Start  = Bot:EyePos()
        local Finish = Target:IsPlayer() and Target:EyePos() or Target:WorldSpaceCenter()
        local Trace  = util.TraceLine({
            start  = Start,
            endpos = Finish,
            filter = {Bot, Target},
            mask   = MASK_VISIBLE
        })

        return not Trace.Hit
    end

    function ENT:RememberTarget(Target, Now)
        if not IsValid(Target) then return end

        self.LastSeenPos       = Target:GetPos()
        self.LastSeenTarget    = Target
        self.LastSeenTime      = Now
        self.LastVisibleTarget = Target
    end

    function ENT:GetEnemyPriority(Enemy)
        local Dist  = GetEnemyDistSqr(self, Enemy)
        local Score = Dist

        if Dist <= SmellRangeSqr then
            Score = Score * 0.4
        end

        if Enemy == self.GrudgeTarget and CurTime() < (self.GrudgeUntil or 0) then
            Score = Score * 0.55
        end

        if Enemy:IsPlayer() then
            local MaxHealth   = math.max(Enemy:GetMaxHealth(), 1)
            local HealthRatio = math.Clamp(Enemy:Health() / MaxHealth, 0, 1)
            if HealthRatio <= LowHealthRatio then Score = Score * LowHealthPriority end
        end

        return Score
    end

    function ENT:FindNearestEnemy()
        local Best      = nil
        local BestScore = math.huge
        local MyPos     = self:GetPos()

        for _, Ply in ipairs(player.GetAll()) do
            if IsEnemyValid(Ply, self) then
                local Score = self:GetEnemyPriority(Ply)
                if Score < BestScore then
                    Best      = Ply
                    BestScore = Score
                end
            end
        end

        local List = ents.FindInSphere(MyPos, math.max(NpcSearchRange, SightRange))
        for i = 1, #List do
            local Ent = List[i]
            if Ent ~= self and not Ent:IsPlayer() and IsEnemyValid(Ent, self) then
                local Score = self:GetEnemyPriority(Ent)
                if Score < BestScore then
                    Best      = Ent
                    BestScore = Score
                end
            end
        end

        return Best
    end

    function ENT:StartSearch(Position, Now)
        if Position == nil then return end
        local Destination = Vector(Position.x, Position.y, Position.z)
        local Direction   = Destination - self:GetPos()
        Direction.z = 0

        if Direction:LengthSqr() > 1 then
            Direction:Normalize()
            local Side       = Vector(-Direction.y, Direction.x, 0)
            local Candidates = {Destination + Side * 100, Destination - Side * 100}
            for i = 1, #Candidates do
                local Candidate = Candidates[i]
                local Trace = util.TraceHull({
                    start  = self:GetPos() + Vector(0, 0, 36),
                    endpos = Candidate + Vector(0, 0, 36),
                    mins   = Vector(-14, -14, -8),
                    maxs   = Vector(14, 14, 8),
                    filter = self,
                    mask   = MASK_NPCSOLID
                })
                if not Trace.Hit and not Trace.StartSolid then
                    Destination = Candidate
                    break
                end
            end
        end

        self.SearchPos        = Destination
        self.SearchUntil      = Now + SearchDuration
        self.SearchNextMove   = Now
        self.SearchPauseUntil = 0
        self.SearchLookUntil  = 0
        self.Target           = nil
    end

    function ENT:StepSearch(Now)
        if self.SearchPos == nil or Now >= self.SearchUntil then
            self.SearchPos = nil
            return false
        end

        local Loco = self.loco
        local Pos  = self:GetPos()

        if self.SearchLookPos ~= nil and Now < self.SearchLookUntil then
            Loco:SetDesiredSpeed(0)
            Loco:FaceTowards(self.SearchLookPos)
            return true
        end

        if Pos:DistToSqr(self.SearchPos) <= SearchArriveRangeSqr then
            if self.SearchPauseUntil <= 0 then
                self.SearchPauseUntil = Now + math.Rand(SearchPauseMin, SearchPauseMax)
                self.SearchLookPos    = self.SearchPos + VectorRand() * 180 + Vector(0, 0, 35)
                self.SearchLookUntil  = self.SearchPauseUntil
                self.SearchNextMove   = self.SearchPauseUntil
                self:PlayVoice("Idle")
            end

            if Now < self.SearchPauseUntil then
                Loco:SetDesiredSpeed(0)
                Loco:FaceTowards(self.SearchLookPos or self.SearchPos)
                return true
            end

            local Offset = VectorRand() * math.Rand(100, 240)
            Offset.z = 0
            self.SearchPos        = self.SearchPos + Offset
            self.SearchPauseUntil = 0
            self.SearchLookPos    = nil
        end

        self.loco:SetAcceleration(NoTargetAccel)
        self.loco:SetDeceleration(NoTargetAccel)

        self:NavigateTowards(self.SearchPos, SearchSpeed)
        return true
    end

    function ENT:HearPosition(Position, Source, Now)
        if self.CorpseState ~= nil then return end
        if IsValid(Source) and (Source == self or IsPavelFriend(Source)) then return end
        if self:GetPos():DistToSqr(Position) > SoundInvestigateRangeSqr then return end

        self.HeardPos    = Vector(Position.x, Position.y, Position.z)
        self.HeardUntil  = Now + SoundInvestigateTime
        self.HeardSource = IsValid(Source) and Source or nil
    end

    function ENT:StepInvestigateSound(Now)
        if self.HeardPos == nil or Now >= self.HeardUntil then
            self.HeardPos    = nil
            self.HeardSource = nil
            return false
        end

        local Loco = self.loco
        if self:GetPos():DistToSqr(self.HeardPos) <= SearchArriveRangeSqr then
            Loco:SetDesiredSpeed(0)
            Loco:FaceTowards(self.HeardPos)
            if Now >= self.NextSoundInvestigate then
                self.NextSoundInvestigate = Now + math.Rand(1.5, 3)
                self:PlayVoice("Idle")
            end
            return true
        end

        Loco:SetAcceleration(NoTargetAccel)
        Loco:SetDeceleration(NoTargetAccel)

        self:NavigateTowards(self.HeardPos, HeardSpeed)
        return true
    end

    function ENT:UpdateIdleBehaviour(Now)
        if Now < self.NextIdleThink then
            if self.IdleWanderPos ~= nil and Now < self.IdleUntil then
                if self:GetPos():DistToSqr(self.IdleWanderPos) > (45 * 45) then
                    self:NavigateTowards(self.IdleWanderPos, 42)
                else
                    self.IdleWanderPos = nil
                    self.loco:SetDesiredSpeed(0)
                end
            end
            return
        end
        self.NextIdleThink = Now + IdleThinkDelay

        if Now < self.IdleUntil then
            if self.IdleWanderPos ~= nil then
                if self:GetPos():DistToSqr(self.IdleWanderPos) > (45 * 45) then
                    self:NavigateTowards(self.IdleWanderPos, 42)
                else
                    self.IdleWanderPos = nil
                    self.loco:SetDesiredSpeed(0)
                end
            else
                self.loco:SetDesiredSpeed(0)
                if self.IdleLookPos ~= nil then self.loco:FaceTowards(self.IdleLookPos) end
            end
            return
        end

        self.IdleWanderPos = nil
        if math.Rand(0, 1) < IdleWanderChance then
            local Offset = VectorRand() * IdleWanderDistance
            Offset.z = 0
            self.IdleWanderPos = self:GetPos() + Offset
            self.IdleLookPos   = self.IdleWanderPos
            self.IdleUntil     = Now + math.Rand(1.5, 3.0)
            self:NavigateTowards(self.IdleWanderPos, 42)
        elseif math.Rand(0, 1) < 0.08 then
            self.IdleLookPos = self:GetPos() + VectorRand() * 100
            self.IdleUntil   = Now + math.Rand(0.4, 1.2)
            self.loco:SetDesiredSpeed(0)
            self.loco:FaceTowards(self.IdleLookPos)
        elseif math.Rand(0, 1) < 0.08 then
            self:PlayVoice("Idle")
        end
    end

    function ENT:TryAmbush(Target, Now)
        if self.AmbushUntil > Now or self.AmbushRushUntil > Now then return end
        if not IsValid(Target) or not Target:IsPlayer() then return end
        if self:IsRaging() or self:GetFeeding() then return end

        local Dist = self:GetPos():DistToSqr(Target:GetPos())
        if Dist < (AmbushMinRange * AmbushMinRange) or Dist > (AmbushMaxRange * AmbushMaxRange) then return end
        if math.Rand(0, 1) > AmbushChance then return end

        self.AmbushTarget    = Target
        self.AmbushUntil     = Now + math.Rand(AmbushPauseMin, AmbushPauseMax)
        self.AmbushRushUntil = self.AmbushUntil + AmbushRushDuration
    end

    function ENT:SmashPropsAround(Radius)
        local SelfCenter = self:WorldSpaceCenter()
        local Fwd        = self:GetForward()
        local SearchPos  = SelfCenter + Fwd * 22
        local List       = ents.FindInSphere(SearchPos, Radius or PropPushRange)

        for i = 1, #List do
            local Ent = List[i]
            if IsValid(Ent) and Ent ~= self and not Ent:IsPlayer() and not Ent:IsRagdoll() then
                local ClassNameEnt = Ent:GetClass()
                local Phys = Ent:GetPhysicsObject()

                if IsValid(Phys) then
                    if not Phys:IsMoveable() then
                        Phys:EnableMotion(true)
                    end
                    Phys:Wake()

                    local Dir = (Ent:WorldSpaceCenter() - SelfCenter)
                    Dir.z = math.max(Dir.z, 24)
                    Dir:Normalize()

                    local Mass = math.Clamp(Phys:GetMass(), 10, 600)
                    Phys:ApplyForceCenter(Dir * (Mass * 900 + 4500) + Vector(0, 0, 1600))
                    Phys:AddAngleVelocity(VectorRand() * 220)

                    local Dmg = DamageInfo()
                    Dmg:SetAttacker(self)
                    Dmg:SetInflictor(self)
                    Dmg:SetDamage(30)
                    Dmg:SetDamageType(DMG_CLUB)
                    Dmg:SetDamagePosition(Ent:WorldSpaceCenter())
                    Ent:TakeDamageInfo(Dmg)

                    if math.random(1, 3) == 1 then
                        local SmashSounds = {
                            "physics/wood/wood_crate_break1.wav",
                            "physics/wood/wood_crate_break2.wav",
                            "physics/metal/metal_box_break1.wav",
                            "npc/zombie/zombie_pound_door.wav"
                        }
                        self:EmitSound(SmashSounds[math.random(#SmashSounds)], 70, math.random(90, 110))
                    end
                elseif ClassNameEnt == "prop_door_rotating" or ClassNameEnt == "func_door_rotating" then
                    Ent:Fire("OpenAwayFrom", tostring(self))
                    Ent:EmitSound("ambient/materials/door_hit1.wav", 75, math.random(95, 105))
                end
            end
        end
    end

    function ENT:UpdateEnvironment(Now)
        if Now < self.NextPropPush or self:GetFeeding() then return end
        self.NextPropPush = Now + PropPushDelay

        self:SmashPropsAround(PropPushRange)
    end

    function ENT:StartAttack(Enemy)
        if IsAiDisabled() then return end
        if not IsEnemyValid(Enemy, self) then return end

        local Now = CurTime()
        if Now < self.NextAttack or self.AttackState ~= nil then return end

        self.NextAttack        = Now + AttackDelay
        self.AttackState       = "WINDUP"
        self.AttackStrikeTime  = Now + AttackWindupTime
        self.AttackTargetEnemy = Enemy

        self:RestartGesture(ACT_GMOD_GESTURE_RANGE_ZOMBIE)
        self:PlayVoice("Attack")
    end

    function ENT:UpdateAttackState(Now)
        if self.AttackState ~= "WINDUP" then return end

        if not IsValid(self.AttackTargetEnemy) then
            self.AttackState       = nil
            self.AttackTargetEnemy = nil
            return
        end

        local Enemy = self.AttackTargetEnemy

        if not IsEnemyValid(Enemy, self) then
            self.AttackState       = nil
            self.AttackTargetEnemy = nil
            return
        end

        self.loco:FaceTowards(Enemy:GetPos())

        if Now >= self.AttackStrikeTime then
            self.AttackState       = nil
            self.AttackTargetEnemy = nil

            local DistSqr = GetEnemyDistSqr(self, Enemy)

            if DistSqr <= (AttackRange * 1.3) * (AttackRange * 1.3) then
                if Enemy:IsNPC() and Enemy.SetShouldServerRagdoll then
                    Enemy:SetShouldServerRagdoll(true)
                end

                local Damage = DamageInfo()
                Damage:SetDamage(self.RageUntil > Now and AttackRageDamage or AttackDamage)
                Damage:SetAttacker(self)
                Damage:SetInflictor(self)
                Damage:SetDamageType(DMG_SLASH)
                Enemy:TakeDamageInfo(Damage)

                local HitSounds = {
                    "npc/zombie/claw_strike1.wav",
                    "npc/zombie/claw_strike2.wav",
                    "npc/zombie/claw_strike3.wav",
                    "npc/zombie/zombie_hit.wav"
                }
                self:EmitSound(HitSounds[math.random(#HitSounds)], 80, math.random(95, 105))

                local BloodPos = Enemy:NearestPoint(self:WorldSpaceCenter())
                BloodBurst(BloodPos, 3)
            else
                local MissSounds = {
                    "npc/zombie/claw_miss1.wav",
                    "npc/zombie/claw_miss2.wav"
                }
                self:EmitSound(MissSounds[math.random(#MissSounds)], 75, math.random(90, 105))
            end
        end
    end

    function ENT:BodyUpdate()
        local Velocity = self.loco:GetVelocity()
        local Speed2D  = Velocity:Length2D()

        if Speed2D > 10 then
            local PrevCycle = self:GetCycle()
            self:BodyMoveXY()
            if self:GetCycle() == PrevCycle then
                self:FrameAdvance()
            end
        else
            self:FrameAdvance()
        end
    end

    function ENT:UpdateAnimation()
        local Loco = self.loco
        if Loco == nil then return end

        local Vel     = Loco:GetVelocity()
        local Speed2D = Vel:Length2D()
        local Moving  = Speed2D > 12

        if self:GetFeeding() then
            if self.FeedSeq >= 0 and self:GetSequence() ~= self.FeedSeq then
                self:ResetSequence(self.FeedSeq)
            end
            self:SetPlaybackRate(1.0)
            self:SetPoseParameter("move_x", 0)
            self:SetPoseParameter("move_y", 0)
            return
        end

        if Moving then
            local Seq = self.WalkSeq
            if self:IsRaging() and self.RunSeq >= 0 then
                Seq = self.RunSeq
            end
            if Seq < 0 then Seq = self.WalkSeq end
            if Seq < 0 then Seq = self.IdleSeq end

            if Seq >= 0 and self:GetSequence() ~= Seq then
                self:ResetSequence(Seq)
            end

            local Rate = math.Clamp(Speed2D / 180, 0.75, 1.8)
            self:SetPlaybackRate(Rate)
            self:SetPoseParameter("move_x", 1)
            self:SetPoseParameter("move_y", 0)
        else
            if self.IdleSeq >= 0 and self:GetSequence() ~= self.IdleSeq then
                self:ResetSequence(self.IdleSeq)
            end
            self:SetPlaybackRate(1.0)
            self:SetPoseParameter("move_x", 0)
            self:SetPoseParameter("move_y", 0)
        end
    end

    function ENT:GetLookPos()
        local Corpse = self.Corpse

        if self.CorpseState ~= nil and IsValid(Corpse) then
            return GetCorpsePos(Corpse)
        end
        if IsValid(self.Target) then return self.Target:EyePos() end

        return nil
    end

    function ENT:UpdateHead()
        local TargetYaw   = 0
        local TargetPitch = 0
        local LookPos     = self:GetLookPos()

        if LookPos ~= nil then
            local Ang  = (LookPos - (self:GetPos() + HeadEyeOffset)):Angle()
            local Diff = self:WorldToLocalAngles(Ang)

            TargetYaw   = math.Clamp(math.NormalizeAngle(Diff.y), -70, 70)
            TargetPitch = math.Clamp(math.NormalizeAngle(Diff.p), -45, 45)
        end

        self.HeadYaw   = Lerp(0.2, self.HeadYaw,   TargetYaw)
        self.HeadPitch = Lerp(0.2, self.HeadPitch, TargetPitch)

        self:SetPoseParameter("head_yaw",   self.HeadYaw)
        self:SetPoseParameter("head_pitch", self.HeadPitch)
        self:SetPoseParameter("aim_yaw",    self.HeadYaw)
        self:SetPoseParameter("aim_pitch",  self.HeadPitch)
    end

    function ENT:PlayVoice(GroupName, Force)
        local Now = CurTime()
        if not Force and Now < (self.NextVoiceTime or 0) then return end

        local Group = Sounds[GroupName]
        if Group == nil or #Group == 0 then return end

        self.NextVoiceTime = Now + math.Rand(2.5, 4.2)

        local Path   = Group[math.random(#Group)]
        local Pitch  = math.random(SoundPitchMin, SoundPitchMax)
        local Volume = string.StartWith(Path, "woowz11/") and VoiceVolume or ZombieVolume
        local MyPos  = self:GetPos()

        for _, Ply in ipairs(player.GetAll()) do
            if IsValid(Ply) then
                local DistSqr = MyPos:DistToSqr(Ply:GetPos())

                if DistSqr <= VoiceRangeSqr then
                    local Fade = 1 - math.sqrt(DistSqr) / VoiceRange

                    net.Start(NetVoice)
                    net.WriteString(Path)
                    net.WriteUInt(Pitch, 8)
                    net.WriteFloat(Volume * Fade)
                    net.Send(Ply)
                end
            end
        end
    end

    function ENT:InitRageArms()
        self.RageArmBones = {}

        for i = 1, #RageArmBoneNames do
            local Bone = self:LookupBone(RageArmBoneNames[i])

            if Bone ~= nil and Bone >= 0 then
                self.RageArmBones[#self.RageArmBones + 1] = Bone
            end
        end
    end

    function ENT:ResetRageArms()
        if not self.RageArmsActive then return end

        self.RageArmsActive = false

        for i = 1, #self.RageArmBones do
            self:ManipulateBoneAngles(self.RageArmBones[i], Angle(0, 0, 0))
        end
    end

    function ENT:UpdateRageArms(Now)
        if not self:IsRaging() or self:GetFeeding() then
            self:ResetRageArms()
            return
        end

        if not self.RageArmsActive then
            if #self.RageArmBones == 0 then
                self:InitRageArms()
            end

            self.RageArmsActive   = true
            self.NextRageArmSwing = Now
        end

        local Swing = math.sin(Now * 9) * 34
        local Lift  = 30 + math.abs(Swing) * 0.4

        for i = 1, #self.RageArmBones do
            local Side = (i % 2 == 0) and 1 or -1

            self:ManipulateBoneAngles(self.RageArmBones[i], Angle(-Lift + Swing * Side * 0.4, Swing * Side, Side * 12))
        end

        if Now >= self.NextRageArmSwing then
            self.NextRageArmSwing = Now + RageArmSwingInterval

            if self.SelectWeightedSequence ~= nil and self.RestartGesture ~= nil then
                local Ok, GestureSeq = pcall(self.SelectWeightedSequence, self, ACT_GMOD_GESTURE_RANGE_ZOMBIE)

                if Ok and GestureSeq ~= nil and GestureSeq >= 0 then
                    pcall(self.RestartGesture, self, ACT_GMOD_GESTURE_RANGE_ZOMBIE)
                end
            end
        end
    end

    function ENT:UpdateNavJumpAir(Now)
        if not self.NavJumpActive then return end

        local Loco = self.loco
        if Loco == nil or self.NavJumpTarget == nil then return end

        if Loco:IsOnGround() and Now > (self.NavJumpStart or 0) + 0.2 then
            self.NavJumpActive = false
            self.NavJumpTarget = nil
            return
        end

        if Now > self.NavJumpUntil then
            self.NavJumpActive = false
            self.NavJumpTarget = nil
            return
        end

        local Target = self.NavJumpTarget
        if not isvector(Target) then
            self.NavJumpActive = false
            return
        end

        local Velocity = Loco:GetVelocity()
        local Delta    = Target - self:GetPos()
        Delta.z = 0

        if Delta:LengthSqr() < 16 then return end

        Delta:Normalize()

        local AirSpeed = self.NavJumpAirSpeed or 160

        Loco:SetVelocity(Vector(Delta.x * AirSpeed, Delta.y * AirSpeed, Velocity.z))
    end

    function ENT:UpdateAttachedCorpse(Force)
        if not self.CorpseParented then return end

        local Corpse = self.Corpse
        if not IsValid(Corpse) then return end

        local Now = CurTime()
        if not Force and Now < (self.NextCorpseFollow or 0) then return end

        self.NextCorpseFollow = Now + 0.04

        local LocalData = self.FeedPhysLocal or {}
        local Count     = Corpse:GetPhysicsObjectCount()

        for i = 0, Count - 1 do
            local Data = LocalData[i]
            local Phys = Corpse:GetPhysicsObjectNum(i)

            if Data ~= nil and IsValid(Phys) then
                Phys:SetPos(self:LocalToWorld(Data.Pos))
                Phys:SetAngles(self:LocalToWorldAngles(Data.Ang))
            end
        end
    end

    local function IsWaterAt(Pos)
        return bit.band(util.PointContents(Pos), CONTENTS_WATER) ~= 0
    end

    local function FindWaterSurface(Pos)
        local StartZ   = Pos.z - 8
        local StartPos = Vector(Pos.x, Pos.y, StartZ)

        if not IsWaterAt(StartPos) then return nil end

        local WaterZ = StartZ
        local AirZ   = nil

        for i = 1, 256 do
            local CheckZ   = StartZ + i * 8
            local CheckPos = Vector(Pos.x, Pos.y, CheckZ)

            if not IsWaterAt(CheckPos) then
                AirZ = CheckZ
                break
            end

            WaterZ = CheckZ
        end

        if AirZ == nil then return nil end

        for i = 1, 8 do
            local MidZ   = (WaterZ + AirZ) * 0.5
            local MidPos = Vector(Pos.x, Pos.y, MidZ)

            if IsWaterAt(MidPos) then
                WaterZ = MidZ
            else
                AirZ = MidZ
            end
        end

        return (WaterZ + AirZ) * 0.5
    end

    function ENT:UpdateWaterWalk()
        local Loco     = self.loco
        local Pos      = self:GetPos()
        local SurfaceZ = FindWaterSurface(Pos)

        if SurfaceZ == nil then
            self.WaterWalking = false
            return false
        end

        self.WaterWalking = true

        local TargetZ  = SurfaceZ + 2
        local Velocity = Loco:GetVelocity()

        if math.abs(Pos.z - TargetZ) > 1 then
            self:SetPos(Vector(Pos.x, Pos.y, TargetZ))
        end

        Loco:SetVelocity(Vector(Velocity.x, Velocity.y, 0))
        return true
    end

    function ENT:UpdateSlopeGrip()
        local Loco = self.loco

        if self.WaterWalking or not Loco:IsOnGround() then return end

        local GroundNormal = Loco:GetGroundNormal()
        if GroundNormal.z >= 0.999 or GroundNormal.z < 0.5 then return end

        if Loco:GetDesiredSpeed() > 8 then return end

        local Velocity = Loco:GetVelocity()
        local Speed2D  = math.sqrt(Velocity.x * Velocity.x + Velocity.y * Velocity.y)

        if Speed2D < 4 then return end

        local Gravity      = Vector(0, 0, -math.abs(Loco:GetGravity()))
        local SlopeGravity = Gravity - GroundNormal * Gravity:Dot(GroundNormal)
        SlopeGravity.z = 0

        if SlopeGravity:LengthSqr() <= 0.01 then return end

        SlopeGravity:Normalize()

        local Downhill = Velocity.x * SlopeGravity.x + Velocity.y * SlopeGravity.y
        if Downhill <= 0 then return end

        local Factor = math.Clamp(Downhill * FrameTime() * 6, 0, Downhill)

        Loco:SetVelocity(Vector(
                Velocity.x - SlopeGravity.x * Factor,
                Velocity.y - SlopeGravity.y * Factor,
                Velocity.z
        ))
    end

    function ENT:Think()
        if self.loco == nil then return end
        if self.IdleSeq == nil then self:InitState() end

        local Now = CurTime()

        self:UpdateWaterWalk()
        self:UpdateSlopeGrip()
        self:UpdateAttachedCorpse(false)

        if IsAiDisabled() then
            self:NextThink(Now)
            return true
        end

        self:UpdateAnimation()
        self:UpdateHead()
        self:UpdateAttackState(Now)
        self:UpdateRageArms(Now)
        self:UpdateNavJumpAir(Now)
        self:UpdateFeedArms()
        self:UpdateGrip()
        self:UpdateBloodTrail()

        self:NextThink(Now)
        return true
    end

    function ENT:OnStuck()
        local Loco = self.loco
        local Now  = CurTime()

        if Now - (self.LastStuckTime or 0) < 3 then
            self.StuckStreak = (self.StuckStreak or 0) + 1
        else
            self.StuckStreak = 1
        end

        self.LastStuckTime = Now

        if Loco ~= nil then
            Loco:ClearStuck()
        end

        local GoalPos = self.CurrentPathGoal

        if not isvector(GoalPos) then GoalPos = self.LastSeenPos end
        if not isvector(GoalPos) then GoalPos = self.DragPos end
        if not isvector(GoalPos) then GoalPos = self:GetPos() + self:GetForward() * 120 end

        self:StartEscape(GoalPos, EscapeDuration + math.min(self.StuckStreak, 3) * 0.12)

        if Loco ~= nil and self.StuckStreak >= 2 and math.Rand(0, 1) < 0.5 then
            pcall(Loco.Jump, Loco)
        end

        if self.Path ~= nil and self.Path:IsValid() then
            self.Path:Invalidate()
        end

        self.NextPathCompute = 0
        self.CornerBlockedSince = nil
        self:SmashPropsAround(64)
    end

    function ENT:MoveWithWallSlide(TargetPos)
        local Loco = self.loco
        local Pos  = self:GetPos()

        if self.WaterWalking then
            local WaterTarget = Vector(TargetPos.x, TargetPos.y, Pos.z)
            Loco:Approach(WaterTarget, 1)
            return
        end

        local Direction = TargetPos - Pos
        Direction.z = 0

        if Direction:LengthSqr() < 1 then return end

        Direction:Normalize()

        local Start = Pos + Vector(0, 0, 4)
        local Trace = util.TraceHull({
            start  = Start,
            endpos = Start + Direction * 52,
            mins   = self.HullMins or Vector(-16, -16, 0),
            maxs   = self.HullMaxs or Vector(16, 16, 72),
            filter = self,
            mask   = MASK_NPCSOLID
        })

        if Trace.StartSolid then
            Loco:Approach(Pos - Direction * 36, 1)
            return
        end

        if Trace.Hit and Trace.HitNormal.z < 0.2 then
            local Slide = Direction - Trace.HitNormal * Direction:Dot(Trace.HitNormal)
            Slide.z = 0

            if Slide:LengthSqr() <= 0.01 then
                Slide.x = -Trace.HitNormal.y
                Slide.y = Trace.HitNormal.x

                if Slide:Dot(self:GetRight()) < 0 then
                    Slide:Mul(-1)
                end
            end

            if Slide:LengthSqr() > 0.01 then
                Slide:Normalize()
                TargetPos = Pos + Slide * 90
            end
        end

        Loco:Approach(TargetPos, 1)
    end

    function ENT:GetNavJumpGoal(GoalPos)
        if self.Path == nil or not self.Path:IsValid() then return GoalPos end

        local Ok, GoalData = pcall(self.Path.GetCurrentGoal, self.Path)

        if Ok and type(GoalData) == "table" and isvector(GoalData.pos) then
            return GoalData.pos
        end

        return GoalPos
    end

    function ENT:DoNavJump(GoalPos, DesiredSpeed)
        local Loco = self.loco
        if Loco == nil then return end

        local Now = CurTime()
        if Now < self.NextNavJump then return end
        if not Loco:IsOnGround() then return end

        local MyPos   = self:GetPos()
        local JumpPos = self:GetNavJumpGoal(GoalPos)
        local Delta   = JumpPos - MyPos

        local HorizSqr = Delta.x * Delta.x + Delta.y * Delta.y
        if HorizSqr > NavJumpRangeSqr then return end

        local NeedLedge = Delta.z >= NavJumpMinHeight and HorizSqr <= NavJumpLedgeSqr
        local NeedGap   = false

        if not NeedLedge and HorizSqr > (32 * 32) and navmesh.GetNavArea ~= nil then
            local Dir = Vector(Delta.x, Delta.y, 0)
            Dir:Normalize()

            local NavAhead = navmesh.GetNavArea(MyPos + Dir * 56 + Vector(0, 0, 16), 32)
            local NavGoal  = navmesh.GetNavArea(JumpPos + Vector(0, 0, 16), 48)

            NeedGap = not IsValid(NavAhead) and IsValid(NavGoal)
        end

        if not NeedLedge and not NeedGap then return end

        self.NextNavJump = Now + NavJumpCooldown

        Loco:FaceTowards(JumpPos)

        local ClimbHeight = math.max(Delta.z, 0)
        local JumpHeight  = math.Clamp(ClimbHeight + 48, 48, NavJumpMaxHeight)
        local Gravity     = 600
        local OkGravity, GravityValue = pcall(Loco.GetGravity, Loco)

        if OkGravity and isnumber(GravityValue) and GravityValue ~= 0 then
            Gravity = math.abs(GravityValue)
        end

        local VerticalSpeed = math.sqrt(2 * Gravity * JumpHeight)
        local Discriminant  = VerticalSpeed * VerticalSpeed - 2 * Gravity * ClimbHeight
        local AirTime       = (VerticalSpeed + math.sqrt(math.max(Discriminant, 0))) / Gravity
        local HorizDist     = math.sqrt(HorizSqr)
        local AirSpeed      = math.Clamp(HorizDist / math.max(AirTime, 0.18), 100, 420)

        if NeedGap then
            AirSpeed = math.max(AirSpeed, 180)
        end

        local Direction = Vector(Delta.x, Delta.y, 0)

        if Direction:LengthSqr() > 1 then
            Direction:Normalize()
        else
            Direction = self:GetForward()
        end

        local OldJumpHeight = JumpHeight
        local OkOld, OldValue = pcall(Loco.GetJumpHeight, Loco)

        if OkOld and isnumber(OldValue) then
            OldJumpHeight = OldValue
        end

        Loco:SetJumpHeight(JumpHeight)

        if NeedGap and Loco.JumpAcrossGap ~= nil then
            pcall(Loco.JumpAcrossGap, Loco, JumpPos + Vector(0, 0, 4), Direction)
        else
            pcall(Loco.Jump, Loco)
        end

        Loco:SetJumpHeight(OldJumpHeight)

        self.NavJumpActive   = true
        self.NavJumpStart    = Now
        self.NavJumpUntil    = Now + math.max(AirTime + 0.5, 0.9)
        self.NavJumpTarget   = Vector(JumpPos.x, JumpPos.y, JumpPos.z)
        self.NavJumpAirSpeed = AirSpeed

        Loco:SetVelocity(Vector(Direction.x * AirSpeed, Direction.y * AirSpeed, VerticalSpeed))
    end

    function ENT:TryNavJump(GoalPos, DesiredSpeed)
        if not navmesh.IsLoaded() then return end

        local Now = CurTime()
        if Now < self.NextNavJumpCheck then return end

        self.NextNavJumpCheck = Now + NavJumpCheckDelay

        self:DoNavJump(GoalPos, DesiredSpeed)
    end

    function ENT:ProbeHull(Direction, Distance)
        local Pos   = self:GetPos()
        local Start = Pos + Vector(0, 0, 2)

        return util.TraceHull({
            start  = Start,
            endpos = Start + Direction * Distance,
            mins   = self.HullMins or Vector(-16, -16, 0),
            maxs   = self.HullMaxs or Vector(16, 16, 72),
            filter = self,
            mask   = MASK_NPCSOLID
        })
    end

    function ENT:FindEscapeDirection(GoalPos)
        local Pos     = self:GetPos()
        local GoalDir = nil

        if isvector(GoalPos) then
            GoalDir = Vector(GoalPos.x - Pos.x, GoalPos.y - Pos.y, 0)

            if GoalDir:LengthSqr() > 1 then
                GoalDir:Normalize()
            else
                GoalDir = nil
            end
        end

        if GoalDir == nil then GoalDir = self:GetForward() end

        local Best      = nil
        local BestScore = -math.huge

        for i = 1, EscapeDirections do
            local Dir = Angle(0, (i - 1) * (360 / EscapeDirections), 0):Forward()
            local Trace = self:ProbeHull(Dir, EscapeProbeDist)
            local Clear = EscapeProbeDist

            if Trace.StartSolid then
                Clear = 0
            elseif Trace.Hit then
                Clear = EscapeProbeDist * Trace.Fraction
            end

            local Score = Clear + Dir:Dot(GoalDir) * 45

            if Clear < 22 then
                Score = Score - 500
            end

            if Score > BestScore then
                BestScore = Score
                Best      = Dir
            end
        end

        return Best
    end

    function ENT:StartEscape(GoalPos, Duration)
        local Dir = self:FindEscapeDirection(GoalPos)

        if Dir == nil then return false end

        self.EscapeDir   = Dir
        self.EscapeUntil = CurTime() + (Duration or EscapeDuration)

        if self.Path ~= nil and self.Path:IsValid() then
            self.Path:Invalidate()
        end

        self.NextPathCompute = 0

        return true
    end

    function ENT:TryCornerSteer(SteerGoal, Now)
        if Now < self.NextCornerCheck then return false end

        self.NextCornerCheck = Now + CornerCheckDelay

        if self.NavJumpActive or self.CorpseParented or self:GetFeeding() then return false end
        if not isvector(SteerGoal) then return false end

        local Pos = self:GetPos()
        local Dir = Vector(SteerGoal.x - Pos.x, SteerGoal.y - Pos.y, 0)

        if Dir:LengthSqr() < 400 then return false end

        Dir:Normalize()

        local Trace = self:ProbeHull(Dir, CornerProbeDist)

        if not Trace.Hit and not Trace.StartSolid then
            self.CornerBlockedSince = nil
            return false
        end

        local Loco = self.loco

        if Loco ~= nil and not Loco:IsStuck() then
            if Loco:GetVelocity():LengthSqr() >= 1600 then
                self.CornerBlockedSince = nil
                return false
            end
        end

        if self.CornerBlockedSince == nil then
            self.CornerBlockedSince = Now
            return false
        end

        if Now - self.CornerBlockedSince < CornerBlockTime then return false end

        self.CornerBlockedSince = nil

        return self:StartEscape(SteerGoal, EscapeDuration)
    end

    function ENT:NavigateTowards(GoalPos, DesiredSpeed)
        local Loco = self.loco
        if Loco == nil then return end

        Loco:SetDesiredSpeed(DesiredSpeed)

        if self.NavJumpActive and not Loco:IsOnGround() then return end

        local Now    = CurTime()
        local UseNav = navmesh.IsLoaded()
        local Pos    = self:GetPos()

        if Now < self.EscapeUntil and isvector(self.EscapeDir) then
            local EscapePos = Pos + self.EscapeDir * 110

            Loco:SetDesiredSpeed(EscapeSpeed)
            Loco:FaceTowards(EscapePos)
            Loco:Approach(EscapePos, 1)
            return
        end

        local SteerGoal = self:GetNavJumpGoal(GoalPos)

        if self:TryCornerSteer(SteerGoal, Now) then
            local EscapePos = Pos + self.EscapeDir * 110

            Loco:SetDesiredSpeed(EscapeSpeed)
            Loco:FaceTowards(EscapePos)
            Loco:Approach(EscapePos, 1)
            return
        end

        if UseNav then
            if self.Path == nil then
                self.Path = Path("Follow")
                self.Path:SetMinLookAheadDistance(120)
                self.Path:SetGoalTolerance(35)
            end

            local NavGoal = GetNavmeshGoal(GoalPos)
            local NeedCompute = (Now >= self.NextPathCompute)
                    or (not self.Path:IsValid())
                    or (self.CurrentPathGoal == nil)
                    or (self.CurrentPathGoal:DistToSqr(NavGoal) > (90 * 90))

            if NeedCompute then
                self.NextPathCompute = Now + math.Rand(0.3, 0.5)
                self.CurrentPathGoal = Vector(NavGoal.x, NavGoal.y, NavGoal.z)
                self.Path:Compute(self, NavGoal)
            end

            if self.Path:IsValid() then
                self.Path:Update(self)
                Loco:SetDesiredSpeed(DesiredSpeed)
                self:TryNavJump(GoalPos, DesiredSpeed)
                return
            end
        end

        Loco:FaceTowards(GoalPos)
        self:MoveWithWallSlide(GoalPos)
    end

    function ENT:WantsCorpse(Corpse)
        if self.CorpseState ~= nil then return false, "ZOMBIE BUSY" end
        if IsAiDisabled() then return false, "AI DISABLED" end
        if not IsCorpseUsable(Corpse) then return false, "CORPSE NOT USABLE" end
        if IsValid(Corpse.GMMEatenBy) and Corpse.GMMEatenBy ~= self then return false, "CORPSE TAKEN" end

        return true
    end

    function ENT:IsCorpseLineClear(Corpse)
        if not IsValid(Corpse) then return false end

        local Center = Corpse:WorldSpaceCenter()
        if Center == nil then return false end

        local Embedded = util.TraceLine({
            start  = Center,
            endpos = Center + Vector(0, 0, 40),
            filter = Corpse,
            mask   = MASK_NPCSOLID
        })

        if Embedded.StartSolid then return false end

        local Target = Center + Vector(0, 0, 8)

        local Trace = util.TraceLine({
            start  = self:EyePos(),
            endpos = Target,
            filter = {self, Corpse},
            mask   = MASK_NPCSOLID
        })

        if Trace.StartSolid or Trace.Hit then return false end

        return true
    end

    function ENT:CanReachCorpse(Corpse)
        if not IsValid(Corpse) then return false end

        local Pos = GetCorpsePos(Corpse)
        if Pos == nil then return false end

        if GetCorpseDistSqr(self:GetPos(), Corpse) > CorpseNoticeRangeSqr then
            return false
        end

        if not self:IsCorpseLineClear(Corpse) then return false end

        if navmesh.IsLoaded() then
            local Ok, Area = pcall(navmesh.GetNearestNavArea, Pos, false, 300, false, true)

            if not Ok or not IsValid(Area) then return false end

            local Reach = Area:GetClosestPointOnArea(Pos)

            if Reach ~= nil and Reach:DistToSqr(Pos) > CorpseNavTolerance then
                return false
            end
        end

        return true
    end

    function ENT:StartCorpse(Corpse)
        local Now = CurTime()

        Corpse.GMMEatenBy = self

        self.Corpse         = Corpse
        self.CorpseDeadline = Now + CorpseMaxTime
        self.GripBreaks     = 0
        self.GripBroken     = false
        self.GrabTries      = 0
        self.NextGrabTry    = 0
        self.CorpseParented = false
        self.FeedOldGroup   = nil
        self.FeedOldSolid   = nil
        self.FeedPhysLocal  = nil
        self.CorpseStuckSince = nil
        self.NextCorpseFollow = 0
        self.SearchPos      = nil
        self.HeardPos       = nil

        self:StartFetch(Now)
    end

    function ENT:StartFetch(Now)
        self.CorpseState     = "Fetch"
        self.StateUntil      = Now + FetchTimeout
        self.CorpseStuckSince = nil
    end

    function ENT:ReleaseGrip(Corpse)
        if self.OldGroup == nil then return end

        if IsValid(Corpse) then Corpse:SetCollisionGroup(self.OldGroup) end

        self.OldGroup = nil
    end

    function ENT:AttachCorpse(Corpse)
        if not IsValid(Corpse) then return end
        if self.CorpseParented then return end

        self.FeedPhysLocal = {}
        self.FeedOldGroup  = Corpse:GetCollisionGroup()
        self.FeedOldSolid  = Corpse:GetSolid()

        local Count = Corpse:GetPhysicsObjectCount()
        local RootLocal = nil

        for i = 0, Count - 1 do
            local Phys = Corpse:GetPhysicsObjectNum(i)

            if IsValid(Phys) then
                local LocalPos = self:WorldToLocal(Phys:GetPos())
                local LocalAng = self:WorldToLocalAngles(Phys:GetAngles())

                self.FeedPhysLocal[i] = { Pos = LocalPos, Ang = LocalAng }

                if i == 0 then RootLocal = LocalPos end

                Phys:EnableMotion(false)
            end
        end

        local DesiredRoot = Vector(34, 0, 4)

        if RootLocal ~= nil then
            local Delta = DesiredRoot - RootLocal

            for i = 1, Count - 1 do
                local Data = self.FeedPhysLocal[i]

                if Data ~= nil then
                    self.FeedPhysLocal[i] = { Pos = Data.Pos + Delta, Ang = Data.Ang }
                end
            end

            self.FeedPhysLocal[0].Pos = DesiredRoot
        end

        Corpse:SetCollisionGroup(COLLISION_GROUP_WEAPON)
        Corpse:SetSolid(SOLID_NONE)

        self.CorpseParented   = true
        self.NextCorpseFollow = 0

        self:UpdateAttachedCorpse(true)
    end

    function ENT:DetachCorpse(Corpse)
        if not self.CorpseParented then return end

        self.CorpseParented   = false
        self.FeedPhysLocal    = nil
        self.NextCorpseFollow = 0

        if not IsValid(Corpse) then
            self.FeedOldGroup = nil
            self.FeedOldSolid = nil
            return
        end

        Corpse:SetCollisionGroup(self.FeedOldGroup or COLLISION_GROUP_NORMAL)
        Corpse:SetSolid(self.FeedOldSolid or SOLID_VPHYSICS)

        local RootPhys = Corpse:GetPhysicsObjectNum(0)

        if IsValid(RootPhys) then
            Corpse:SetPos(RootPhys:GetPos())
            Corpse:SetAngles(RootPhys:GetAngles())
        end

        local Count = Corpse:GetPhysicsObjectCount()

        for i = 0, Count - 1 do
            local Phys = Corpse:GetPhysicsObjectNum(i)

            if IsValid(Phys) then
                Phys:EnableMotion(true)
                Phys:Wake()
            end
        end

        self.FeedOldGroup = nil
        self.FeedOldSolid = nil
    end

    function ENT:EndCorpse()
        if IsValid(self.Corpse) and self.Corpse.GMMEatenBy == self then
            self.Corpse.GMMEatenBy = nil
        end

        self:DetachCorpse(self.Corpse)
        self:ReleaseGrip(self.Corpse)
        self:ResetFeedArms()
        self:SetFeeding(false)

        self.Corpse      = nil
        self.CorpseState = nil
        self.DragPos     = nil
        self.FeedEnd     = nil
    end

    function ENT:PickGripIndex(Corpse)
        local Count = #GripBones
        local Start = math.random(Count)

        for i = 0, Count - 1 do
            local Name = GripBones[(Start + i - 1) % Count + 1]
            local Bone = Corpse:LookupBone(Name)

            if Bone ~= nil and Bone >= 0 then
                local PhysId = Corpse:TranslateBoneToPhysBone(Bone)

                if PhysId ~= nil and PhysId >= 0 and IsValid(Corpse:GetPhysicsObjectNum(PhysId)) then return PhysId end
            end
        end

        if IsValid(Corpse:GetPhysicsObjectNum(0)) then return 0 end

        return nil
    end

    function ENT:FindDragPos(Corpse)
        local Origin    = self:GetPos()
        local Eye       = Origin + Vector(0, 0, 24)
        local Filter    = {self, Corpse}
        local Best      = nil
        local BestScore = -math.huge

        for i = 1, DragTries do
            local Dir  = Angle(0, math.Rand(0, 360), 0):Forward()
            local Dist = math.Rand(DragDistMin, DragDistMax)
            local Far  = Origin + Dir * Dist

            local Down = util.TraceLine({
                start  = Far + Vector(0, 0, 128),
                endpos = Far - Vector(0, 0, DragFloorDepth + 128),
                filter = Filter,
                mask   = MASK_NPCSOLID
            })

            if Down.Hit and not Down.StartSolid and math.abs(Down.HitPos.z - Origin.z) < DragFloorDiff then
                local Dest = Down.HitPos

                local Clear = util.TraceHull({
                    start  = Dest + Vector(0, 0, 72),
                    endpos = Dest + Vector(0, 0, 8),
                    mins   = Vector(-18, -18, 0),
                    maxs   = Vector(18, 18, 72),
                    filter = Filter,
                    mask   = MASK_NPCSOLID
                })

                if not Clear.StartSolid then
                    local Score  = Dist
                    local Nearby = ents.FindInSphere(Dest, CorpseThreatRange)

                    for j = 1, #Nearby do
                        local Other = Nearby[j]

                        if Other:IsPlayer() and Other:Alive() then
                            Score = Score - 1200
                        end
                    end

                    local Seen = util.TraceLine({
                        start  = Eye,
                        endpos = Dest + Vector(0, 0, 32),
                        filter = Filter,
                        mask   = MASK_VISIBLE
                    })

                    if Seen.Hit then
                        Score = Score + 600
                    end

                    if Score > BestScore then
                        BestScore = Score
                        Best      = Dest
                    end
                end
            end
        end

        if Best ~= nil then return Best end

        for i = 1, DragTries do
            local Dir = Angle(0, math.Rand(0, 360), 0):Forward()
            local Far = Origin + Dir * math.Rand(DragFallbackMin, DragFallbackMax)

            local Down = util.TraceLine({
                start  = Far + Vector(0, 0, 160),
                endpos = Far - Vector(0, 0, DragFloorDepth + 160),
                filter = Filter,
                mask   = MASK_NPCSOLID
            })

            if Down.Hit and not Down.StartSolid and math.abs(Down.HitPos.z - Origin.z) < DragFloorDiff then
                local Dest  = Down.HitPos
                local Clear = util.TraceHull({
                    start  = Dest + Vector(0, 0, 72),
                    endpos = Dest + Vector(0, 0, 8),
                    mins   = Vector(-18, -18, 0),
                    maxs   = Vector(18, 18, 72),
                    filter = Filter,
                    mask   = MASK_NPCSOLID
                })

                if not Clear.StartSolid then
                    return Dest
                end
            end
        end

        return nil
    end

    function ENT:StartDrag(Corpse, Now)
        if not self:IsCorpseLineClear(Corpse) then return false end

        local PhysId = self:PickGripIndex(Corpse)
        if PhysId == nil then return false end

        local Dest = self:FindDragPos(Corpse)
        if Dest == nil then return false end

        local Origin  = self:GetPos()
        local DragLen = math.sqrt(Origin:DistToSqr(Dest))

        self.GripPhys   = PhysId
        self.GripBroken = false
        self.DragPos    = Dest
        self.GrabTries  = 0
        self.StateUntil = Now + math.max(DragTimeout, DragLen / DragSpeed + 8)
        self.OldGroup   = Corpse:GetCollisionGroup()

        Corpse:SetCollisionGroup(COLLISION_GROUP_WEAPON)

        local Phys = Corpse:GetPhysicsObjectNum(PhysId)

        if IsValid(Phys) then
            Phys:EnableMotion(true)
            Phys:Wake()
        end

        self.CorpseState      = "Drag"
        self.CorpseStuckSince = nil

        return true
    end

    function ENT:StartFeed(Now)
        self.CorpseState     = "Feed"
        self.StateUntil      = Now + FeedArriveTimeout
        self.CorpseDeadline  = Now + CorpseMaxTime
        self.CorpseStuckSince = nil
        self.FeedEnd         = nil

        local Corpse = self.Corpse
        local Stored = IsValid(Corpse) and Corpse.GMMEatData or nil

        if type(Stored) == "table" and type(Stored.List) == "table" then
            self.EatList  = Stored.List
            self.EatIndex = Stored.Index or 1
            self.EatBites = Stored.Bites or 0
        else
            self.EatList  = BuildEatList(Corpse)
            self.EatIndex = 1
            self.EatBites = 0

            if IsValid(Corpse) then
                Corpse.GMMEatData = {
                    List  = self.EatList,
                    Index = 1,
                    Bites = 0
                }
            end
        end

        self.FeedBiteDelay = BiteDelay
        self.NextBite      = Now + 0.3
        self.NextFeedSound = Now + math.Rand(0.6, 1.4)

        self:AttachCorpse(Corpse)
    end

    function ENT:SaveCorpseProgress(Corpse, Finished)
        if not IsValid(Corpse) then return end

        Corpse.GMMEatData = {
            List     = self.EatList,
            Index    = self.EatIndex,
            Bites    = self.EatBites,
            Finished = Finished and true or false
        }
    end

    function ENT:UpdateGrip()
        if self.CorpseState ~= "Drag" or self.GripBroken then return end

        local Corpse = self.Corpse
        if not IsValid(Corpse) then return end

        local Phys = Corpse:GetPhysicsObjectNum(self.GripPhys)
        if not IsValid(Phys) then return end

        local Pos = self:GetPos()
        local Fwd = self:GetForward()

        GripTarget.x = Pos.x + Fwd.x * GripForward
        GripTarget.y = Pos.y + Fwd.y * GripForward
        GripTarget.z = Pos.z + GripHeight

        local PhysPos = Phys:GetPos()
        local Dx      = GripTarget.x - PhysPos.x
        local Dy      = GripTarget.y - PhysPos.y
        local Dz      = GripTarget.z - PhysPos.z

        if Dx * Dx + Dy * Dy + Dz * Dz > GripBreakSqr then
            self.GripBroken = true
            return
        end

        local Line = util.TraceLine({
            start  = PhysPos,
            endpos = GripTarget,
            filter = {self, Corpse},
            mask   = MASK_NPCSOLID
        })

        if Line.StartSolid or Line.Hit then
            self.GripBroken = true
            return
        end

        GripVel.x = Dx * GripPull
        GripVel.y = Dy * GripPull
        GripVel.z = Dz * GripPull

        Phys:Wake()
        Phys:SetVelocity(GripVel)

        local RootPhys = Corpse:GetPhysicsObjectNum(0)
        if IsValid(RootPhys) and RootPhys ~= Phys then
            RootPhys:Wake()
            RootPhys:SetVelocity(GripVel * 0.6)
        end
    end

    function ENT:UpdateBloodTrail()
        local Now = CurTime()

        if Now >= self.BloodyUntil or Now < self.NextBloodDecal then return end
        if self.loco:GetVelocity():LengthSqr() < 400 then return end

        self.NextBloodDecal = Now + BloodStepDelay

        PlaceBlood(self:GetPos(), 8, self, self)
    end

    function ENT:StepFetch(Corpse, Now)
        if Now > self.StateUntil then
            self:EndCorpse()
            return
        end

        local Pos = GetCorpsePos(Corpse)
        if Pos == nil then
            self:EndCorpse()
            return
        end

        if GetCorpseDistSqr(self:GetPos(), Corpse) <= GrabRangeSqr then
            if Now >= self.NextGrabTry and self.GrabTries < DragGrabRetries then
                if self:StartDrag(Corpse, Now) then return end

                self.GrabTries   = self.GrabTries + 1
                self.NextGrabTry = Now + DragGrabDelay

                if IsDeveloper() then
                    print("[GMM] [WARN] PAVELZOMBIE DRAG TARGET NOT FOUND, TRY: " .. self.GrabTries)
                end

                return
            end

            if self.GripBreaks >= MaxGripBreaks or self.GrabTries >= DragGrabRetries then
                self:StartFeed(Now)
            end

            return
        end

        self.loco:SetAcceleration(NoTargetAccel)
        self.loco:SetDeceleration(NoTargetAccel)

        self:NavigateTowards(Pos, CorpseApproachSpeed)
    end

    function ENT:StepDrag(Corpse, Now)
        if self.GripBroken then
            self.GripBreaks = self.GripBreaks + 1

            self:ReleaseGrip(Corpse)
            self:StartFetch(Now)
            return
        end

        local Loco = self.loco

        self:NavigateTowards(self.DragPos, DragSpeed)

        if Now >= self.NextDragDecal then
            self.NextDragDecal = Now + DragDecalDelay
            local cPos = GetCorpsePos(Corpse)
            if cPos ~= nil then PlaceBlood(cPos, 12, self, Corpse) end
        end

        if self:GetPos():DistToSqr(self.DragPos) <= DragArriveSqr or Now > self.StateUntil then
            self:ReleaseGrip(Corpse)
            self:StartFeed(Now)
        end
    end

    function ENT:CheckCorpseStuck(Now)
        if self.CorpseState ~= "Fetch" and self.CorpseState ~= "Drag" then return false end

        local Corpse = self.Corpse
        if not IsValid(Corpse) then return false end

        local Loco = self.loco
        if Loco == nil then return false end

        local Target = self.CorpseState == "Drag" and self.DragPos or GetCorpsePos(Corpse)
        local Stuck  = Loco:IsStuck()

        if not Stuck and Loco:GetVelocity():LengthSqr() < 100 and isvector(Target) then
            if self:GetPos():DistToSqr(Target) > (32 * 32) then
                Stuck = true
            end
        end

        if not Stuck then
            self.CorpseStuckSince = nil
            return false
        end

        if self.CorpseStuckSince == nil then
            self.CorpseStuckSince = Now
            return false
        end

        if Now - self.CorpseStuckSince < CorpseStuckTime then return false end

        local CorpsePos = GetCorpsePos(Corpse)
        if not isvector(CorpsePos) then return false end

        local DistSqr = self:GetPos():DistToSqr(CorpsePos)

        if self.CorpseState == "Fetch" and DistSqr > CorpseStuckNearSqr then
            self.CorpseStuckSince = nil
            return false
        end

        self.CorpseStuckSince = nil

        Loco:ClearStuck()
        self:ReleaseGrip(Corpse)
        self:StartFeed(Now)

        if IsDeveloper() then
            print("[GMM] [WARN] PAVELZOMBIE STUCK WITH CORPSE, FORCED FEED")
        end

        return true
    end

    function ENT:ApplyBloodySkin()
        if self.IsRareSkin then return end
        if self:GetModel() ~= ModelPavel then return end

        local Skins = self:SkinCount() or 0
        if Skins > 2 and self:GetSkin() < 2 then
            self:SetSkin(2)
        end
    end

    local TearVecA = Vector()
    local TearVecB = Vector()

    local function RipCorpseApart(Zombie, Corpse, OriginPos, Intensity)
        if not IsValid(Corpse) then return end

        local Count = Corpse:GetPhysicsObjectCount()
        if Count < 1 then return end

        local PhysA = Corpse:GetPhysicsObjectNum(math.random(0, Count - 1))
        local PhysB = Count > 1 and Corpse:GetPhysicsObjectNum(math.random(0, Count - 1)) or nil

        local Forward = Zombie:GetForward()
        local Right   = Zombie:GetRight()
        local Dir     = (Right * (math.random(0, 1) == 0 and -1 or 1) + Forward * 0.45 + Vector(0, 0, 0.35)):GetNormalized()

        if IsValid(PhysA) then
            TearVecA.x = Dir.x * Intensity
            TearVecA.y = Dir.y * Intensity
            TearVecA.z = math.abs(Dir.z) * Intensity * 0.65
            PhysA:Wake()
            PhysA:AddVelocity(TearVecA)
        end

        if IsValid(PhysB) and PhysB ~= PhysA then
            TearVecB.x = -Dir.x * Intensity * 0.85
            TearVecB.y = -Dir.y * Intensity * 0.85
            TearVecB.z = math.Rand(15, 45)
            PhysB:Wake()
            PhysB:AddVelocity(TearVecB)
        end
    end

    function ENT:Bite(Corpse, Now)
        local Item = self.EatList[self.EatIndex]

        if Item == nil then
            if self.FeedEnd == nil then
                self.FeedEnd = Now + FeedRestTime
                Corpse:EmitSound(FinishSound, 75, math.random(SoundPitchMin - 5, SoundPitchMax + 5))
            end

            if Now >= self.FeedEnd then
                self:SaveCorpseProgress(Corpse, true)
                self:DetachCorpse(Corpse)
                CreateSkeletonFromCorpse(Corpse)
                self:EndCorpse()
            end

            return
        end

        local Pos = GetItemPos(Corpse, Item)

        self.EatBites    = self.EatBites + 1
        self.BloodyUntil = Now + BloodyFeetTime
        self.Satiety     = math.min(SatietyFull, (self.Satiety or 0) + SatietyPerBite)
        self:ApplyBloodySkin()

        local Scale    = math.max(1 - self.EatBites / BoneBites, MinScale)
        local Finished = self.EatBites >= BoneBites

        ScaleVec.x = Scale
        ScaleVec.y = Scale
        ScaleVec.z = Scale

        for i = 1, #Item.Bones do
            Corpse:ManipulateBoneScale(Item.Bones[i], ScaleVec)
        end

        BloodBurst(Pos, Finished and FinishBlood or BiteBlood)

        for i = 1, BiteDecals do
            PlaceBlood(Pos, BloodSpread, self, Corpse)
        end

        if Finished then
            Corpse:EmitSound(FinishSound, 72, math.random(SoundPitchMin - 5, SoundPitchMax + 5))
            RipCorpseApart(self, Corpse, Pos, TugSpeed * 1.5)

            self.EatIndex = self.EatIndex + 1
            self.EatBites = 0

            self:SaveCorpseProgress(Corpse, self.EatIndex > #self.EatList)
        else
            self:EmitSound(EatSounds[math.random(#EatSounds)], 70, math.random(SoundPitchMin, SoundPitchMax))
            RipCorpseApart(self, Corpse, Pos, TugSpeed * 0.6)

            self:SaveCorpseProgress(Corpse, false)
        end

        TugCorpse(Corpse)
    end

    function ENT:PlayFeedSound(Now)
        if Now < self.NextFeedSound then return end

        local Group = Sounds.Feed
        if Group == nil or #Group == 0 then return end

        self.NextFeedSound = Now + math.Rand(1.4, 2.9)

        local Path = Group[math.random(#Group)]
        self:EmitSound(Path, 72, math.random(82, 116))
    end

    function ENT:StepFeed(Corpse, Now)
        local Loco = self.loco
        local Pos  = GetCorpsePos(Corpse)
        if Pos == nil then
            self:EndCorpse()
            return
        end

        Loco:FaceTowards(Pos)

        if not self:GetFeeding() then
            local TooFar = not self.CorpseParented
                    and GetCorpseDistSqr(self:GetPos(), Corpse) > FeedRangeSqr

            if TooFar then
                if Now <= self.StateUntil then
                    Loco:SetAcceleration(NoTargetAccel)
                    Loco:SetDeceleration(NoTargetAccel)
                    self:NavigateTowards(Pos, CorpseApproachSpeed)
                else
                    self:StartFetch(Now)
                end
                return
            end

            self:SetFeeding(true)
            self.NextBite      = Now + self.FeedBiteDelay
            self.NextFeedSound = Now + math.Rand(0.4, 1.2)
        end

        Loco:SetDesiredSpeed(0)
        Loco:SetAcceleration(600)
        Loco:SetDeceleration(600)

        self.CorpseDeadline = math.max(self.CorpseDeadline, Now + 120)

        self:PlayFeedSound(Now)

        if Now < self.NextBite then return end

        self.NextBite = Now + self.FeedBiteDelay
        self:Bite(Corpse, Now)
    end

    function ENT:CorpseStep()
        if self.CorpseState == nil then return false end

        local Corpse = self.Corpse
        local Now    = CurTime()

        if not IsCorpseUsable(Corpse) or Now > self.CorpseDeadline then
            self:EndCorpse()
            return false
        end

        local Threat = self.Target
        if IsEnemyValid(Threat, self) and GetEnemyDistSqr(self, Threat) <= CorpseThreatRangeSqr and CanSeeTarget(self, Threat) then
            self:EndCorpse()
            return false
        end

        if self:CheckCorpseStuck(Now) then return true end

        local State = self.CorpseState

        if State == "Fetch" then
            self:StepFetch(Corpse, Now)
        elseif State == "Drag" then
            self:StepDrag(Corpse, Now)
        else
            self:StepFeed(Corpse, Now)
        end

        return true
    end

    function ENT:FindNearestCorpse()
        local Best     = nil
        local BestDist = CorpseNoticeRangeSqr
        local List     = ents.FindByClass("prop_ragdoll")
        local MyPos    = self:GetPos()

        for i = 1, #List do
            local Corpse = List[i]

            if self:WantsCorpse(Corpse) then
                local Dist = GetCorpseDistSqr(MyPos, Corpse)

                if Dist < BestDist and self:CanReachCorpse(Corpse) then
                    Best     = Corpse
                    BestDist = Dist
                end
            end
        end

        return Best
    end

    function ENT:BehaviourStep()
        local Loco = self.loco
        local Now  = CurTime()

        self.Satiety = math.max((self.Satiety or 0) - SatietyDecay, 0)

        local Raging = self:IsRaging()
        if self.WasRaging and not Raging then
            self.ExhaustedUntil = Now + 4
            self:CalmDown()
        end
        self.WasRaging = Raging

        if IsAiDisabled() then
            Loco:SetDesiredSpeed(0)
            Loco:ClearStuck()
            return
        end

        if IsEnemyValid(self.Target, self) then
            local DistSqr  = self:GetPos():DistToSqr(self.Target:GetPos())
            local CanSmell = DistSqr <= SmellRangeSqr
            local Visible  = CanSeeTarget(self, self.Target)

            if Visible or CanSmell then
                self:RememberTarget(self.Target, Now)
            elseif self.LastSeenTarget == self.Target and Now - self.LastSeenTime >= LoseSightDelay then
                local LastPos = self.LastSeenPos
                self:StartSearch(LastPos, Now)
            end
        end

        if not IsEnemyValid(self.Target, self) or Now >= self.NextRetarget then
            local PrevTarget = self.Target
            local Lost       = not IsEnemyValid(self.Target, self)

            self.NextRetarget = Now + RetargetDelay
            local NewTarget   = self:FindNearestEnemy()

            if IsValid(NewTarget) and self.SearchPos ~= nil and NewTarget == self.LastSeenTarget and not CanSeeTarget(self, NewTarget) and (self:GetPos():DistToSqr(NewTarget:GetPos()) > SmellRangeSqr) then
                NewTarget = nil
            end

            if IsValid(NewTarget) then
                self.Target    = NewTarget
                self.SearchPos = nil
                self.HeardPos  = nil
                if Lost and NewTarget ~= self.LastSeenTarget then self:PlayVoice("Alert") end
            elseif Lost then
                self.Target = nil
                if IsValid(PrevTarget) and ((PrevTarget:IsPlayer() and not PrevTarget:Alive()) or (not PrevTarget:IsPlayer() and PrevTarget:Health() <= 0)) then
                    self.LastSeenTarget = nil
                    self.LastSeenPos    = nil
                    self.SearchPos      = nil
                    self.HeardPos       = nil
                    self:CalmDown()
                end
            end
        end

        if self.CorpseState ~= nil then
            local Threat = self.Target
            if IsEnemyValid(Threat, self) and GetEnemyDistSqr(self, Threat) <= CorpseThreatRangeSqr and CanSeeTarget(self, Threat) then
                self:EndCorpse()
                self:NavigateTowards(Threat:GetPos(), math.max(Speed * 1.1, 80))
                self:StartAttack(Threat)
                return
            end

            if self:CorpseStep() then return end
        end

        if self.Satiety < SatietySearchThreshold and self.CorpseState == nil and Now >= self.NextCorpseSearch then
            self.NextCorpseSearch = Now + 0.4
            local Corpse = self:FindNearestCorpse()
            if IsValid(Corpse) then
                self:StartCorpse(Corpse)
                if self:CorpseStep() then return end
            end
        end

        if IsEnemyValid(self.Target, self) then
            local Target    = self.Target
            local TargetPos = Target:GetPos()
            local DistSqr   = self:GetPos():DistToSqr(TargetPos)
            local CanSmell  = DistSqr <= SmellRangeSqr
            local Visible   = CanSeeTarget(self, Target)

            if Visible or CanSmell then
                self:RememberTarget(Target, Now)
                self:UpdateRageState(Target, Now)
                self:TryAmbush(Target, Now)

                if Now < self.AmbushUntil then
                    Loco:SetDesiredSpeed(0)
                    Loco:FaceTowards(TargetPos)
                    return
                end

                local BaseSpeed = Speed
                if Now < self.IrritatedUntil then BaseSpeed = BaseSpeed * 1.2 end
                if Now < self.ExhaustedUntil then BaseSpeed = BaseSpeed * 0.65 end
                if Now < self.AmbushRushUntil then BaseSpeed = math.max(BaseSpeed, Speed * 1.8) end

                if self.AttackState == "WINDUP" then
                    BaseSpeed = BaseSpeed * 0.35
                end

                local MoveSpeed

                if self:IsRaging() then
                    Loco:SetAcceleration(RageAcceleration)
                    Loco:SetDeceleration(RageDeceleration)
                    MoveSpeed = RageSpeed
                else
                    Loco:SetAcceleration(900)
                    Loco:SetDeceleration(900)
                    MoveSpeed = BaseSpeed
                end

                if not Visible then
                    MoveSpeed = math.min(MoveSpeed, UnseenChaseSpeed)
                    Loco:SetAcceleration(NoTargetAccel)
                    Loco:SetDeceleration(NoTargetAccel)
                end

                self:NavigateTowards(TargetPos, MoveSpeed)

                if DistSqr <= AttackRangeSqr then
                    self:StartAttack(Target)
                end

                self:UpdateEnvironment(Now)
                if Loco:IsStuck() then self:OnStuck() end
                return
            end

            if self.SearchPos == nil and self.LastSeenPos ~= nil and (Now - self.LastSeenTime) < SearchDuration then
                self:StartSearch(self.LastSeenPos, Now)
            end
        end

        if self:StepSearch(Now) then
            self:UpdateEnvironment(Now)
            return
        end

        if self:StepInvestigateSound(Now) then return end

        self:UpdateIdleBehaviour(Now)
        if Now >= self.IdleUntil then
            Loco:SetDesiredSpeed(0)
            Loco:ClearStuck()
        end
    end

    function ENT:RunBehaviour()
        while true do
            local Ok, Err = pcall(self.BehaviourStep, self)
            if not Ok then
                ErrorNoHalt("[GMM] [ERROR] PAVELZOMBIE BEHAVIOUR FAILED: " .. tostring(Err) .. "\n")
            end

            coroutine.wait(0.04)
        end
    end

    function ENT:OnInjured(Damage)
        self:EnterRage("INJURED")

        local Now      = CurTime()
        local Attacker = Damage:GetAttacker()

        local PavelHurt = IsValid(Attacker) and Attacker:IsPlayer() and IsPavelFriend(Attacker)
            and Attacker:Alive() and not Attacker:IsFlagSet(FL_NOTARGET)

        if PavelHurt or IsEnemyValid(Attacker) then
            local Grudge = PavelHurt and PavelGrudgeTime or GrudgeTime

            self.Target       = Attacker
            self.GrudgeTarget = Attacker
            self.GrudgeUntil  = Now + Grudge
            self.NextRetarget = Now + Grudge
            self:RememberTarget(Attacker, Now)
        end

        if Now >= self.NextHurtSound then
            self.NextHurtSound = Now + HurtSoundDelay
            self:PlayVoice("Hurt")
        end
    end

    function ENT:OnKilled(Damage)
        hook.Run("OnNPCKilled", self, Damage:GetAttacker(), Damage:GetInflictor())

        self:ResetRageArms()
        self:EndCorpse()
        self:PlayVoice("Death")

        local Color   = self:GetColor()
        local Ragdoll = self:BecomeRagdoll(Damage)
        local Skin    = self:GetSkin()
        local Scale   = self.ModelScale or 1

        if IsValid(Ragdoll) then
            Ragdoll:SetColor(Color)
            Ragdoll:SetSkin(Skin)
            Ragdoll:SetModelScale(Scale, 0)
        end
    end

    function ENT:OnRemove()
        self:ResetRageArms()
        self:EndCorpse()
    end

    local FeedArmBoneNames = {
        "ValveBiped.Bip01_L_UpperArm",
        "ValveBiped.Bip01_R_UpperArm",
        "ValveBiped.Bip01_L_Forearm",
        "ValveBiped.Bip01_R_Forearm",
        "ValveBiped.Bip01_L_Hand",
        "ValveBiped.Bip01_R_Hand"
    }

    function ENT:InitFeedArms()
        self.FeedArms = {}

        for i = 1, #FeedArmBoneNames do
            local Bone = self:LookupBone(FeedArmBoneNames[i])

            if Bone ~= nil and Bone >= 0 then
                self.FeedArms[#self.FeedArms + 1] = Bone
            end
        end
    end

    function ENT:ResetFeedArms()
        if not self.FeedArmsActive then return end
        self.FeedArmsActive = false

        for i = 1, #self.FeedArms do
            local Bone = self.FeedArms[i]
            if Bone >= 0 then
                self:ManipulateBoneAngles(Bone, Angle(0, 0, 0))
            end
        end

        local Spine = self:LookupBone("ValveBiped.Bip01_Spine1")
        if Spine ~= nil and Spine >= 0 then
            self:ManipulateBoneAngles(Spine, Angle(0, 0, 0))
        end
    end

    function ENT:UpdateFeedArms()
        if not self:GetFeeding() then
            self:ResetFeedArms()
            return
        end

        if #self.FeedArms == 0 then
            self:InitFeedArms()
        end

        local Now = CurTime()
        if Now < self.NextFeedArmUpdate then return end

        self.NextFeedArmUpdate = Now + 0.1
        self.FeedArmsActive    = true
        self.FeedTearDir       = -self.FeedTearDir

        local Dir = self.FeedTearDir

        for i = 1, #self.FeedArms do
            local Bone = self.FeedArms[i]
            if Bone >= 0 then
                local Side  = (i % 2 == 0) and 1 or -1
                local Pitch = math.Rand(-15, 15) * Dir
                local Yaw   = math.Rand(10, 25) * Side * Dir
                local Roll  = math.Rand(-10, 10) * Side

                self:ManipulateBoneAngles(Bone, Angle(Pitch, Yaw, Roll))
            end
        end

        local Spine = self:LookupBone("ValveBiped.Bip01_Spine1")
        if Spine ~= nil and Spine >= 0 then
            self:ManipulateBoneAngles(Spine, Angle(0, 24 + math.sin(Now * 3) * 4, 0))
        end
    end

    local function GiveCorpse(Ragdoll)
        if not IsValid(Ragdoll) then return end

        local Pos      = GetCorpsePos(Ragdoll) or Ragdoll:GetPos()
        local Best     = nil
        local BestDist = math.huge
        local Why      = nil
        local WhyDist  = math.huge
        local List     = ents.FindByClass(ClassName)

        for i = 1, #List do
            local Zombie = List[i]
            local Dist   = Zombie:GetPos():DistToSqr(Pos)

            if Dist < CorpseNoticeRangeSqr then
                local Wants, Reason = Zombie:WantsCorpse(Ragdoll)

                if Wants then
                    if Dist < BestDist and Zombie:CanReachCorpse(Ragdoll) then
                        Best     = Zombie
                        BestDist = Dist
                    end
                elseif Dist < WhyDist then
                    Why     = Reason
                    WhyDist = Dist
                end
            end
        end

        if Best ~= nil then
            Best:StartCorpse(Ragdoll)
            return
        end

        if Why ~= nil and IsDeveloper() then
            print("[GMM] [INFO] PAVELZOMBIE CORPSE REFUSED: " .. Why .. ", CLASS: " .. Ragdoll:GetClass())
        end
    end

    local function OfferCorpse(Ragdoll, Tries)
        if not IsValid(Ragdoll) then return end

        if Ragdoll:GetPhysicsObjectCount() < 1 then
            if Tries > 0 then
                timer.Simple(CorpseOfferRetry, function()
                    OfferCorpse(Ragdoll, Tries - 1)
                end)
            elseif IsDeveloper() then
                print("[GMM] [WARN] PAVELZOMBIE CORPSE NOT USABLE: " .. Ragdoll:GetClass() .. ", PHYS COUNT: " .. Ragdoll:GetPhysicsObjectCount())
            end

            return
        end

        GiveCorpse(Ragdoll)
    end

    hook.Add("DoPlayerDeath", "gmm_pavelzombie_player_snapshot", function(Ply, Attacker, Damage)
        Ply.GMMPavelSnap = nil

        local Inflictor = IsValid(Damage) and Damage:GetInflictor() or nil
        local ByPavel   = false

        if IsValid(Attacker) and Attacker:GetClass() == ClassName then ByPavel = true end
        if IsValid(Inflictor) and Inflictor:GetClass() == ClassName then ByPavel = true end

        if not ByPavel then return end

        if GMM.Func and GMM.Func.TakePlayerSnapshot then
            Ply.GMMPavelSnap = GMM.Func.TakePlayerSnapshot(Ply)
        end
    end)

    hook.Add("ShouldCollide", "gmm_pavelzombie_no_ragdoll_collide", function(EntA, EntB)
        if not IsValid(EntA) or not IsValid(EntB) then return end

        local AIsZombie = EntA:GetClass() == ClassName
        local BIsZombie = EntB:GetClass() == ClassName

        if not AIsZombie and not BIsZombie then return end

        local Other = AIsZombie and EntB or EntA
        if IsValid(Other) and Other:GetClass() == "prop_ragdoll" then
            return false
        end
    end)

    local function IsLockedCorpse(Ent)
        if not IsValid(Ent) then return false end

        local Owner = Ent.GMMEatenBy
        if not IsValid(Owner) then return false end
        if Owner:GetClass() ~= ClassName then return false end

        return Owner.CorpseState ~= nil
    end

    hook.Add("GravGunPickupAllowed", "gmm_pavelzombie_corpse_gravgun", function(Ply, Ent)
        if IsLockedCorpse(Ent) then return false end
    end)

    hook.Add("PhysgunPickup", "gmm_pavelzombie_corpse_physgun", function(Ply, Ent)
        if IsLockedCorpse(Ent) then return false end
    end)

    hook.Add("AllowPlayerPickup", "gmm_pavelzombie_corpse_use", function(Ply, Ent)
        if IsLockedCorpse(Ent) then return false end
    end)

    hook.Add("CanProperty", "gmm_pavelzombie_corpse_property", function(Ply, Property, Ent)
        if IsLockedCorpse(Ent) then return false end
    end)

    hook.Add("PostPlayerDeath", "gmm_pavelzombie_player_corpse", function(Ply)
        local Snap = Ply.GMMPavelSnap
        if Snap == nil then return end

        Ply.GMMPavelSnap = nil

        local DefaultRagdoll = Ply:GetRagdollEntity()
        if IsValid(DefaultRagdoll) then
            DefaultRagdoll:Remove()
        end

        if GMM.Func and GMM.Func.CreatePlayerRagdoll then
            local Corpse = GMM.Func.CreatePlayerRagdoll(Snap, PlayerCorpseLife)
            if IsValid(Corpse) then
                timer.Simple(CorpseOfferDelay, function()
                    OfferCorpse(Corpse, CorpseOfferTries)
                end)
            end
        end
    end)

    hook.Add("CreateEntityRagdoll", "gmm_pavelzombie_npc_corpse", function(Owner, Ragdoll)
        if IsValid(Owner) and Owner:GetClass() == ClassName then return end

        timer.Simple(CorpseOfferDelay, function()
            OfferCorpse(Ragdoll, CorpseOfferTries)
        end)
    end)

    hook.Add("EntityEmitSound", "gmm_pavelzombie_investigate_sound", function(Data)
        local Source = Data.Entity
        if IsValid(Source) and (Source:GetClass() == ClassName or IsPavelFriend(Source)) then return end
        if (Data.SoundLevel or 0) < SoundHearMin then return end

        local Now = CurTime()
        if IsValid(Source) then
            if (Source.GMMPavelSoundUntil or 0) > Now then return end
            Source.GMMPavelSoundUntil = Now + 0.35
        end

        local Position = Data.Pos
        if Position == nil and IsValid(Source) then Position = Source:WorldSpaceCenter() end
        if Position == nil then return end

        for _, Bot in ipairs(ents.FindByClass(ClassName)) do
            if IsValid(Bot) and Bot.CorpseState == nil and not IsEnemyValid(Bot.Target, Bot) then
                if Bot:GetPos():DistToSqr(Position) > (130 * 130) then
                    Bot:HearPosition(Position, Source, Now)
                end
            end
        end
    end)

    hook.Add("PlayerFootstep", "gmm_pavelzombie_investigate_footstep", function(Ply, Position)
        if not IsValid(Ply) or not Ply:Alive() or IgnorePlayers() or IsPavelFriend(Ply) then return end
        local Now = CurTime()
        for _, Bot in ipairs(ents.FindByClass(ClassName)) do
            if IsValid(Bot) and Bot.CorpseState == nil and not IsEnemyValid(Bot.Target, Bot) then
                Bot:HearPosition(Position, Ply, Now)
            end
        end
    end)
end

if CLIENT then
    local VoiceChannels = {}

    net.Receive(NetVoice, function()
        local Path   = net.ReadString()
        local Pitch  = net.ReadUInt(8)
        local Volume = net.ReadFloat()

        sound.PlayFile("sound/" .. Path, "noplay", function(Channel, ErrCode, ErrStr)
            if not IsValid(Channel) then
                print("[GMM] [ERROR] PAVELZOMBIE VOICE FAILED: " .. Path .. ", CODE: " .. tostring(ErrCode) .. ", MSG: " .. tostring(ErrStr))
                return
            end

            if #VoiceChannels >= 1 then
                for i = #VoiceChannels, 1, -1 do
                    local OldChannel = VoiceChannels[i]
                    if IsValid(OldChannel) then
                        OldChannel:Stop()
                    end
                    table.remove(VoiceChannels, i)
                end
            end

            Channel:SetPlaybackRate(Pitch / 100)
            Channel:SetVolume(Volume)
            Channel:Play()

            VoiceChannels[#VoiceChannels + 1] = Channel
        end)
    end)

    hook.Add("Think", "gmm_pavelzombie_voice_fx", function()
        local Count = #VoiceChannels
        if Count == 0 then return end

        for i = Count, 1, -1 do
            local Channel = VoiceChannels[i]

            if not IsValid(Channel) or Channel:GetState() == GMOD_CHANNEL_STOPPED then
                table.remove(VoiceChannels, i)
            end
        end
    end)

    local HaloColor = Color(255, 40, 40)
    local HaloList  = {}
    local HaloNext  = 0

    local HeadLightBone        = "ValveBiped.Bip01_Head1"
    local HeadLightAttachments = {"eyes", "eye", "Eyes", "Eye"}
    local HeadLightRed         = 255
    local HeadLightGreen       = 26
    local HeadLightBlue        = 26
    local HeadLightSize        = 96
    local HeadLightBrightness  = 2.6
    local HeadLightDecay       = 320
    local EyeSpread            = 2.4

    local HeadLightList     = {}
    local HeadLightNext     = 0
    local HeadLightUpdate   = 0
    local EyeGlowMaterial   = nil
    local EyeGlowFallback   = nil
    local EyeGlowColor      = Color(255, 34, 34, 220)
    local EyeGlowCore       = Color(255, 96, 96, 255)

    local function GetEyeGlowMaterial()
        if EyeGlowMaterial ~= nil then return EyeGlowMaterial end

        EyeGlowMaterial = Material("sprites/light_glow02_add")

        if EyeGlowMaterial == nil or EyeGlowMaterial:IsError() then
            EyeGlowMaterial = Material("sprites/glow04_noz")
        end

        if EyeGlowMaterial ~= nil and EyeGlowMaterial:IsError() then
            EyeGlowMaterial = nil
        end

        return EyeGlowMaterial
    end

    local function InitEyeVectors(Ent)
        Ent.GMMEyeMid     = Vector()
        Ent.GMMEyeLeft    = Vector()
        Ent.GMMEyeRight   = Vector()
        Ent.GMMEyeForward = Vector()
        Ent.GMMEyeSide    = Vector()
    end

    local function ResolveEyeData(Ent)
        if Ent.GMMEyeAttachment == nil then
            local Found = -1

            for i = 1, #HeadLightAttachments do
                local AttachmentId = Ent:LookupAttachment(HeadLightAttachments[i])

                if AttachmentId ~= nil and AttachmentId > 0 then
                    Found = AttachmentId
                    break
                end
            end

            Ent.GMMEyeAttachment = Found
        end

        if Ent.GMMEyeMid == nil then
            InitEyeVectors(Ent)
        end

        local Mid     = Ent.GMMEyeMid
        local Forward = Ent.GMMEyeForward
        local Side    = Ent.GMMEyeSide
        local EyePos  = nil

        if Ent.GMMEyeAttachment > 0 then
            local Attachment = Ent:GetAttachment(Ent.GMMEyeAttachment)

            if Attachment ~= nil and Attachment.Pos ~= nil then
                EyePos  = Attachment.Pos
                Forward = Attachment.Ang:Forward()
                Side    = Attachment.Ang:Right()
            end
        end

        if EyePos == nil then
            if Ent.GMMHeadLightBone == nil then
                Ent.GMMHeadLightBone = Ent:LookupBone(HeadLightBone)
            end

            local Bone = Ent.GMMHeadLightBone
            local HeadPos = nil

            if Bone ~= nil and Bone >= 0 then
                HeadPos = Ent:GetBonePosition(Bone)
            end

            if HeadPos == nil then
                HeadPos = Ent:WorldSpaceCenter()
            end

            local EntForward = Ent:GetForward()
            local EntRight   = Ent:GetRight()

            EyePos = HeadPos + EntForward * 6 + Vector(0, 0, 3)
            Forward = EntForward
            Side    = EntRight
        end

        local FwdX = Forward.x
        local FwdY = Forward.y
        local FwdZ = Forward.z
        local SideX = Side.x
        local SideY = Side.y
        local SideZ = Side.z

        Ent.GMMEyeForward.x = FwdX
        Ent.GMMEyeForward.y = FwdY
        Ent.GMMEyeForward.z = FwdZ

        Ent.GMMEyeSide.x = SideX
        Ent.GMMEyeSide.y = SideY
        Ent.GMMEyeSide.z = SideZ

        Mid.x = EyePos.x + FwdX * 1.5
        Mid.y = EyePos.y + FwdY * 1.5
        Mid.z = EyePos.z + FwdZ * 1.5

        local Left  = Ent.GMMEyeLeft
        local Right = Ent.GMMEyeRight

        Left.x = Mid.x - SideX * EyeSpread
        Left.y = Mid.y - SideY * EyeSpread
        Left.z = Mid.z - SideZ * EyeSpread

        Right.x = Mid.x + SideX * EyeSpread
        Right.y = Mid.y + SideY * EyeSpread
        Right.z = Mid.z + SideZ * EyeSpread
    end

    local function IsDefaultPavelSkin(Ent)
        local Skin = Ent:GetSkin()

        if Skin ~= 0 and Skin ~= 1 then return false end

        return true
    end

    local HeadEmptyBodygroup = 18

    local function IsHeadBodygroupEmpty(Ent)
        if Ent.GMMHeadGroup == nil then
            local Ok, Group = pcall(Ent.FindBodygroupByName, Ent, "Head")

            if not Ok or Group == nil then
                Group = -1
            end

            Ent.GMMHeadGroup = Group
        end

        local Group = Ent.GMMHeadGroup

        if Group < 0 then return false end

        local Count = Ent:GetBodygroupCount(Group)

        if Count <= HeadEmptyBodygroup then return false end

        return Ent:GetBodygroup(Group) == HeadEmptyBodygroup
    end

    local function UpdateHeadLight(Ent)
        if not IsValid(Ent) or Ent:GetNoDraw() then return end
        if string.lower(Ent:GetModel() or "") ~= string.lower(ModelPavel) then return end
        if not IsDefaultPavelSkin(Ent) then return end
        if IsHeadBodygroupEmpty(Ent) then return end

        ResolveEyeData(Ent)

        local DLight = DynamicLight(Ent:EntIndex())

        if DLight == nil then return end

        DLight.pos        = Ent.GMMEyeMid
        DLight.r          = HeadLightRed
        DLight.g          = HeadLightGreen
        DLight.b          = HeadLightBlue
        DLight.brightness = HeadLightBrightness
        DLight.decay      = HeadLightDecay
        DLight.size       = HeadLightSize
        DLight.dietime    = CurTime() + 0.25
        DLight.noworld    = false
        DLight.nomodel    = false
    end

    hook.Add("Think", "gmm_pavelzombie_head_light", function()
        local Now = RealTime()

        if Now < HeadLightUpdate then return end

        HeadLightUpdate = Now + 0.03

        for i = #HeadLightList, 1, -1 do
            if not IsValid(HeadLightList[i]) then
                table.remove(HeadLightList, i)
            end
        end

        if Now >= HeadLightNext then
            HeadLightNext = Now + 0.5

            table.Empty(HeadLightList)

            for _, Ent in ipairs(ents.FindByClass("gmm_pavelzombie")) do
                HeadLightList[#HeadLightList + 1] = Ent
            end
        end

        for i = 1, #HeadLightList do
            UpdateHeadLight(HeadLightList[i])
        end
    end)

    hook.Add("PostDrawTranslucentRenderables", "gmm_pavelzombie_eye_glow", function(bDrawingDepth, bDrawingSkybox)
        if bDrawingDepth or bDrawingSkybox then return end

        local Mat = GetEyeGlowMaterial()

        if Mat == nil then return end

        render.SetMaterial(Mat)

        for i = 1, #HeadLightList do
            local Ent = HeadLightList[i]

            if IsValid(Ent) and not Ent:GetNoDraw() and Ent.GMMEyeLeft ~= nil then
                if string.lower(Ent:GetModel() or "") == string.lower(ModelPavel) then
                    if IsDefaultPavelSkin(Ent) and not IsHeadBodygroupEmpty(Ent) then
                        render.DrawSprite(Ent.GMMEyeLeft, 26, 26, EyeGlowColor)
                        render.DrawSprite(Ent.GMMEyeRight, 26, 26, EyeGlowColor)
                        render.DrawSprite(Ent.GMMEyeLeft, 9, 9, EyeGlowCore)
                        render.DrawSprite(Ent.GMMEyeRight, 9, 9, EyeGlowCore)
                    end
                end
            end
        end
    end)

    hook.Add("PreDrawHalos", "gmm_pavelzombie_halos", function()
        local Now = RealTime()

        if Now >= HaloNext then
            HaloNext = Now + 0.5
            table.Empty(HaloList)

            for _, Ent in ipairs(ents.FindByClass("gmm_pavelzombie")) do
                if Ent:GetGlow() then HaloList[#HaloList + 1] = Ent end
            end
        end

        for i = #HaloList, 1, -1 do
            if not IsValid(HaloList[i]) then table.remove(HaloList, i) end
        end

        if #HaloList > 0 then
            halo.Add(HaloList, HaloColor, 2, 2, 1, true, false)
        end
    end)
end