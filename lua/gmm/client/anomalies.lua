-- ----------------------------------------------------------------------
-- Магнит (Сингулярность) — клиентский рендер.
-- Визал масштабируется от Power (0..1): чем сильнее магнит, тем крупнее,
-- ярче и больше эффектов (кольца, лучи, ореол, граница поля).
-- ----------------------------------------------------------------------

do
    local NetMagnet = "gmm_Anomaly_Magnet"
    local ActiveMagnets = {}

    local RingMaterial = Material("effects/laser1")
    local GlowMaterial = Material("sprites/light_glow02_add")

    net.Receive(NetMagnet, function()
        local MagnetId = net.ReadUInt(32)
        local IsActive = net.ReadBool()

        if not IsActive then
            ActiveMagnets[MagnetId] = nil
            return
        end

        local Pos       = net.ReadVector()
        local Radius    = net.ReadFloat()
        local Duration  = net.ReadFloat()
        local IsAttract = net.ReadBool()
        local Power     = net.ReadFloat()

        ActiveMagnets[MagnetId] = {
            Pos       = Pos,
            Radius    = Radius,
            IsAttract = IsAttract,
            Power     = Power,
            Duration  = Duration,
            Born      = CurTime(),
            EndTime   = CurTime() + Duration
        }
    end)

    hook.Add("PostDrawTranslucentRenderables", "gmm_Anomaly_Magnet_Draw", function()
        local CurrentTime = CurTime()

        for MagnetId, Magnet in pairs(ActiveMagnets) do
            if CurrentTime > Magnet.EndTime then
                ActiveMagnets[MagnetId] = nil
            else
                local Pos       = Magnet.Pos
                local IsAttract = Magnet.IsAttract
                local Power     = Magnet.Power

                -- огибающая: плавное проявление в первые 10% и угасание в последние 15%
                local Life     = (CurrentTime - Magnet.Born) / Magnet.Duration
                local FadeIn   = math.Clamp(Life / 0.1, 0, 1)
                local FadeOut  = math.Clamp((1 - Life) / 0.15, 0, 1)
                local Envelope = FadeIn * FadeOut

                -- пульсация быстрее и глубже у сильных магнитов
                local PulseSpeed = 4 + Power * 5
                local Pulse      = math.sin(CurrentTime * PulseSpeed) * (0.1 + Power * 0.12) + 1.0
                local Scale      = (0.55 + Power * 0.9) * Envelope
                local Bright     = (0.45 + Power * 0.55) * Envelope

                -- притяжение — холодный циан, отталкивание — горячий янтарь
                local CoreColor = IsAttract and Color(60, 160, 255, 240 * Bright) or Color(255, 90, 40, 240 * Bright)
                local RingColor = IsAttract and Color(120, 200, 255, 140 * Bright) or Color(255, 140, 60, 140 * Bright)

                -- 1. Динамический свет: яркость и радиус растут с силой
                local DynLight = DynamicLight(MagnetId + 90000)
                if DynLight then
                    DynLight.pos        = Pos
                    DynLight.r          = CoreColor.r
                    DynLight.g          = CoreColor.g
                    DynLight.b          = CoreColor.b
                    DynLight.brightness = (1.5 + Power * 3) * Pulse * Envelope
                    DynLight.decay      = 800
                    DynLight.size       = (200 + Power * 320) * Pulse * Envelope
                    DynLight.dietime    = CurrentTime + 0.1
                end

                -- 2. Ядро: размер и ореол зависят от силы
                render.SetMaterial(GlowMaterial)
                local CoreSize = (55 + Power * 70) * Pulse * Envelope
                render.DrawSprite(Pos, CoreSize, CoreSize, CoreColor)
                render.DrawSprite(Pos, CoreSize * 2, CoreSize * 2, Color(CoreColor.r, CoreColor.g, CoreColor.b, 50 * Bright))
                if Power > 0.55 then
                    -- у сильных — третий, внешний ореол
                    render.DrawSprite(Pos, CoreSize * 3.2, CoreSize * 3.2, Color(CoreColor.r, CoreColor.g, CoreColor.b, 28 * Bright))
                end

                -- 3. Вращающиеся кольца поля: 1 у слабых, до 3 у сильных
                render.SetMaterial(RingMaterial)
                local RingCount = 1 + math.floor(Power * 2.99)
                local RingSize  = (110 + Power * 90 + math.sin(CurrentTime * 4) * 18) * Pulse * Envelope

                render.DrawQuadEasy(Pos, Angle(CurrentTime * 45, CurrentTime * 30, 0):Forward(), RingSize, RingSize, RingColor, CurrentTime * 50)
                if RingCount >= 2 then
                    render.DrawQuadEasy(Pos, Angle(0, CurrentTime * -60, CurrentTime * 45):Up(), RingSize * 1.2, RingSize * 1.2, RingColor, CurrentTime * -40)
                end
                if RingCount >= 3 then
                    render.DrawQuadEasy(Pos, Angle(CurrentTime * -35, 0, CurrentTime * 70):Right(), RingSize * 0.8, RingSize * 0.8, RingColor, CurrentTime * 30)
                end

                -- 4. Лучи сингулярности: 3 у слабых, до 8 у сильных
                local RayCount = 3 + math.floor(Power * 5)
                for Step = 1, RayCount do
                    local AngleOffset    = (Step / RayCount) * math.pi * 2 + CurrentTime * (1.5 + Power * 1.5)
                    local DistanceFactor = math.sin(CurrentTime * 3 + Step) * 0.5 + 0.5
                    local CurrentDist    = Magnet.Radius * 0.4 * DistanceFactor

                    local OffsetVector = Vector(math.cos(AngleOffset) * CurrentDist, math.sin(AngleOffset) * CurrentDist, math.sin(AngleOffset * 2) * (CurrentDist * 0.3))
                    local ParticlePos  = IsAttract and (Pos + OffsetVector) or (Pos + OffsetVector * (1.0 - DistanceFactor))
                    local ParticleSize = (14 + Power * 16) * Envelope

                    render.DrawSprite(ParticlePos, ParticleSize, ParticleSize, CoreColor)
                end

                -- 5. Граница поля: только у сильных магнитов — плоский диск радиуса
                if Power > 0.7 then
                    local BoundarySize = Magnet.Radius * 2 * Envelope
                    render.DrawQuadEasy(Pos, Vector(0, 0, 1), BoundarySize, BoundarySize, Color(CoreColor.r, CoreColor.g, CoreColor.b, 30 * Envelope), CurrentTime * 10)
                end
            end
        end
    end)
end