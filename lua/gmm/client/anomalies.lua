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
        local Strength  = net.ReadFloat()

        ActiveMagnets[MagnetId] = {
            Pos       = Pos,
            Radius    = Radius,
            EndTime   = CurTime() + Duration,
            Duration  = Duration,
            IsAttract = IsAttract,
            Strength  = Strength,
            DieTime   = CurTime() + Duration
        }
    end)

    hook.Add("PostDrawTranslucentRenderables", "gmm_Anomaly_Magnet_Draw", function()
        local CurrentTime = CurTime()

        for MagnetId, Magnet in pairs(ActiveMagnets) do
            if CurrentTime > Magnet.DieTime then
                ActiveMagnets[MagnetId] = nil
            else
                local Pos       = Magnet.Pos
                local IsAttract = Magnet.IsAttract
                local Pulse     = math.sin(CurrentTime * 6) * 0.15 + 1.0

                -- Цвет в зависимости от притяжения (Холодный циановый/синий) или отталкивания (Горячий янтарно-красный)
                local CoreColor = IsAttract and Color(60, 160, 255, 240) or Color(255, 90, 40, 240)
                local RingColor = IsAttract and Color(120, 200, 255, 140) or Color(255, 140, 60, 140)

                -- 1. Динамический источник света
                local DynLight = DynamicLight(MagnetId + 90000)
                if DynLight then
                    DynLight.pos         = Pos
                    DynLight.r           = CoreColor.r
                    DynLight.g           = CoreColor.g
                    DynLight.b           = CoreColor.b
                    DynLight.brightness  = 3 * Pulse
                    DynLight.decay       = 1000
                    DynLight.size        = 350 * Pulse
                    DynLight.dietime     = CurrentTime + 0.1
                end

                -- 2. Центральная сфера / ядро
                render.SetMaterial(GlowMaterial)
                render.DrawSprite(Pos, 90 * Pulse, 90 * Pulse, CoreColor)
                render.DrawSprite(Pos, 180 * Pulse, 180 * Pulse, Color(CoreColor.r, CoreColor.g, CoreColor.b, 60))

                -- 3. Вращающиеся кольца поля
                render.SetMaterial(RingMaterial)

                local AnglesPitch = Angle(CurrentTime * 45, CurrentTime * 30, 0)
                local AnglesYaw   = Angle(0, CurrentTime * -60, CurrentTime * 45)
                local AnglesRoll  = Angle(CurrentTime * -35, 0, CurrentTime * 70)

                local RingSize = (140 + math.sin(CurrentTime * 4) * 20) * Pulse

                render.DrawQuadEasy(Pos, AnglesPitch:Forward(), RingSize, RingSize, RingColor, CurrentTime * 50)
                render.DrawQuadEasy(Pos, AnglesYaw:Up(), RingSize * 1.2, RingSize * 1.2, RingColor, CurrentTime * -40)
                render.DrawQuadEasy(Pos, AnglesRoll:Right(), RingSize * 0.8, RingSize * 0.8, RingColor, CurrentTime * 30)

                -- 4. Векторные лучи сингулярности (притяжение к центру / выброс от центра)
                for Step = 1, 6 do
                    local AngleOffset = (Step / 6) * math.pi * 2 + (CurrentTime * 2)
                    local DistanceFactor = (math.sin(CurrentTime * 3 + Step) * 0.5 + 0.5)
                    local CurrentDist = Magnet.Radius * 0.4 * DistanceFactor

                    local OffsetVector = Vector(math.cos(AngleOffset) * CurrentDist, math.sin(AngleOffset) * CurrentDist, math.sin(AngleOffset * 2) * (CurrentDist * 0.3))
                    local ParticlePos = IsAttract and (Pos + OffsetVector) or (Pos + OffsetVector * (1.0 - DistanceFactor))

                    render.DrawSprite(ParticlePos, 24, 24, CoreColor)
                end
            end
        end
    end)
end 