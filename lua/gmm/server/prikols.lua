if GMM.Maps.Default then
    local TriggerPos       = Vector(2072, 1835, -4576) -- Координаты центральной точки-триггера
    local TriggerRadius    = 200                       -- Радиус срабатывания
    local TriggerRadiusSqr = TriggerRadius * TriggerRadius

    local TriggerSound     = "ambient/creatures/town_child_scream1.wav" -- Звук при активации
    local SpawnSound       = "beams/beamstart5.wav"                     -- Звук спавна самого зомби
    local SpawnZ           = -4575                                      -- Общая высота (Z) для всех зомби

    local IgnorePlayersCvar = GetConVar("ai_ignoreplayers")

    -- Массив координат спавна { X, Y }
    local ZombieSpawnPoints = {
        { 2144, 781 },
        { 1335, 786 },
        { 1156, 1298 },
        { 1294, 2723 },
        { 2209, 2695 },
        { 3169, 1441 },
        { 3128, 1815 },
        { 3292, 2954 },
        { 3075, 674 },
        { 892, 1417 },
        { 1094, 2961 },
    }

    local TrapTriggered = false

    -- ----------------------------------------------------------------------
    -- Эффект появления зомби
    -- ----------------------------------------------------------------------
    local function CreateZombieSpawnEffect(Ent, SpawnPos)
        local PropEffect = EffectData()
        PropEffect:SetOrigin(SpawnPos)
        PropEffect:SetEntity(Ent)
        util.Effect("propspawn", PropEffect, true, true)

        local BurstEffect = EffectData()
        BurstEffect:SetOrigin(SpawnPos + Vector(0, 0, 36))
        BurstEffect:SetNormal(Vector(0, 0, 1))
        BurstEffect:SetScale(1)
        util.Effect("cball_explode", BurstEffect, true, true)

        local DustEffect = EffectData()
        DustEffect:SetOrigin(SpawnPos)
        DustEffect:SetScale(64)
        util.Effect("ThumperDust", DustEffect, true, true)

        sound.Play(SpawnSound, SpawnPos, 85, math.random(90, 110), 0.8)
    end

    -- ----------------------------------------------------------------------
    -- Логика спавна и проверки
    -- ----------------------------------------------------------------------
    local function SpawnZombieTrap()
        TrapTriggered = true
        timer.Remove("gmm_PavelZombie_Trap")

        sound.Play(TriggerSound, TriggerPos, 100, 100, 1)

        for i = 1, #ZombieSpawnPoints do
            local Point    = ZombieSpawnPoints[i]
            local SpawnPos = Vector(Point[1], Point[2], SpawnZ)

            local Ent = ents.Create("gmm_pavelzombie")
            if (IsValid(Ent)) then
                local Dir = TriggerPos - SpawnPos
                local Ang = Dir:Angle()

                Ent:SetPos(SpawnPos)
                Ent:SetAngles(Angle(0, Ang.y, 0))
                Ent:Spawn()
                Ent:Activate()

                CreateZombieSpawnEffect(Ent, SpawnPos)
            end
        end
    end

    local function StartZombieTrapTimer()
        TrapTriggered = false

        timer.Create("gmm_PavelZombie_Trap", 0.2, 0, function()
            if (TrapTriggered) then return end
            if (IgnorePlayersCvar and IgnorePlayersCvar:GetBool()) then return end

            for _, Ply in ipairs(player.GetAll()) do
                if (IsValid(Ply) and Ply:Alive() and not Ply:IsFlagSet(FL_NOTARGET)) then
                    if (Ply:GetPos():DistToSqr(TriggerPos) <= TriggerRadiusSqr) then
                        SpawnZombieTrap()
                        break
                    end
                end
            end
        end)
    end

    StartZombieTrapTimer()
    hook.Add("PostCleanupMap", "gmm_PavelZombie_TrapReset", StartZombieTrapTimer)
end 