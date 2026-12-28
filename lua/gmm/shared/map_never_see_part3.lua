return [==[                                local JitX, JitY = 0, 0
                                if GlitchK > 0.25 then
                                    ScaleMul = 1 + math.sin(Now * 11 + It.X * 0.1) * 0.10 * GlitchK
                                    if Hash(SeedId, math.floor(Now * 6)) > 0.92 then
                                        ScaleMul = ScaleMul + 0.5 * GlitchK
                                    end
                                end
                                if GlitchK > 0.35 and Hash(SeedId, math.floor(Now * 17)) > 0.7 then
                                    JitX = math.random(-10, 10) * GlitchK
                                    JitY = math.random(-10, 10) * GlitchK
                                end
                                Mdl:SetModelScale((MD.Scale or 1) * ScaleMul, 0)

                                -- ровно на пол: нижняя точка модели = уровень пола
                                -- (функция учитывает смещение origin от низа)
                                local Fly = MD.FlyHeight or 0
                                if Fly > 0 then Fly = Fly + math.sin(Now * 2 + SeedId) * 8 end
                                -- +26 дефолтный подъём: заметно над полом, не «под» ним
                                local BaseZ = ModelFloorZ(MD.Path, (MD.Scale or 1) * ScaleMul, MazeZ) + Fly

                                -- ==============================================
                                -- ГЛАВНЫЙ ФИКС 3D-МОДЕЛЕЙ: компенсация sin -> tan
                                -- ==============================================
                                -- Софтверный рейкаст проецирует ВСЁ (стены, пол,
                                -- спрайты) формулой  (Perp / Dist) * FocalPixels,
                                -- где Dist - ЕВКЛИДОВО расстояние. То есть через
                                -- SIN угла отклонения от оси взгляда.
                                -- cam.Start3D - настоящая перспектива движка:
                                --   (Perp / Fwd) * Focal, то есть TANGENS угла.
                                -- Фокалы при этом совпадают: FocalPixels =
                                -- Width*0.5/HalfTanH, а HalfTanH считается по той
                                -- же 4:3-формуле Source, что и fov в cam.Start3D
                                -- (HalfTanH = tan(Fov/2)*(W/H)/(4/3)). Значит
                                -- единственное расхождение - именно sin против tan.
                                --
                                -- ЧИСЛЕННО ПО ТВОЕМУ ЛОГУ (DRAW #22, ящик):
                                --   eye=909,708  model=576,704  -> Dist=333, Fwd=63.5, Perp=326.9
                                --   угол от оси взгляда = 79°
                                --   софт-проекция:   x = 960 + sin(79°)*732.7 = 1679  -> В ЭКРАНЕ (CenterCi=167)
                                --   проекция движка: x = 960 + tan(79°)*732.7 = 4733  -> ЗА ЭКРАНОМ (ширина 1920)
                                -- DrawModel() честно вызывался (nodraw=true - это
                                -- норма для ручной отрисовки), а пиксели улетали за
                                -- границу кадра. Чем дальше от центра экрана - тем
                                -- сильнее расхождение, поэтому моделей не было видно
                                -- ВООБЩЕ, и никаких ошибок движок не сообщал.
                                --
                                -- КОМПЕНСАЦИЯ ТОЧНАЯ, а не приблизительная:
                                -- сдвигаем модель вдоль оси взгляда с Fwd на Dist.
                                --   tan(θ') = Perp / Dist = sin(θ)  -> ТОТ ЖЕ пиксель, что у стен;
                                --   размер  = h / Fwd' = h / Dist   -> ТОТ ЖЕ размер, что у спрайта;
                                --   вертикаль = Δz / Dist           -> ТОТ ЖЕ горизонт.
                                -- PushOut = Dist - Fwd >= 0 всегда (Dist = корень из Fwd²+Perp²).
                                -- ==============================================
                                local PushOut = Dist - Fwd
                                if PushOut < 0 then PushOut = 0 end

                                -- ВТОРАЯ ПОЛОВИНА ФИКСА: вертикаль.
                                -- Рейкаст: y = HorizonY - (dz / Dist) * FocalPixels
                                -- Движок (камера pitch=0, вьюпорт на весь экран,
                                -- горизонт в центре): y = ScreenH/2 - (dz' / Dist) * FocalPixels
                                -- Приравниваем и решаем относительно dz':
                                --   dz' = dz + (ScreenH/2 - HorizonY) * Dist / FocalPixels
                                -- То есть модель нужно ПОДНЯТЬ/ОПУСТИТЬ ровно на ту
                                -- разницу, на которую рейкаст сдвинул горизонт,
                                -- пересчитанную из пикселей в мировые юниты.
                                -- Проверка по твоему логу (ТВ, pitch вниз 29.11°):
                                --   HorizonY=108, ScreenH/2=540, Dist=165, Focal=732.7
                                --   ShearZ = (540-108)*165/732.7 = +97.2
                                --   dz = -15980 - (-15912) = -68  ->  dz' = -68 + 97 = +29
                                --   движок: y = 540 - (29/165)*732.7 = 411
                                --   рейкаст: y = 108 + (68/165)*732.7 = 410   <-- совпало
                                -- Без сдвига движок рисовал ТВ на y = 842 вместо 410,
                                -- поэтому вне центра экрана моделей и не было видно.
                                -- Диапазон покрыт полностью: clamp горизонта в рейкасте
                                -- (+-0.4*ScreenH = +-0.59 в единицах Focal) плюс
                                -- полуугол камеры tan(VFov/2) = 0.727 дают ровно тот же
                                -- интервал dz/Dist, который показывает рейкаст.
                                local ShearZ = 0
                                if FocalPixels > 0 then
                                    ShearZ = (ScreenH * 0.5 - HorizonY) * Dist / FocalPixels
                                end

                                -- ============================================
                                -- ОКОНЧАТЕЛЬНОЕ РЕШЕНИЕ: НАСТОЯЩАЯ МИРОВАЯ ПОЗИЦИЯ
                                -- ============================================
                                -- Предыдущие две версии (PushOut по горизонтали и
                                -- ShearZ по вертикали) подгоняли модель под формулу
                                --   x = W/2 + (Perp/Dist)*Focal,  y = HorizonY - (dz/Dist)*Focal
                                -- Это SIN-проекция. Но стены рейкаст строит по-другому:
                                -- луч каждой колонки берётся из
                                --   OffAngle[i] = math.atan(Frac * HalfTanH)
                                -- то есть стены - ЧЕСТНАЯ перспектива (tan), а sin-формула
                                -- в проекте используется только для 2D-спрайтов.
                                -- Подгонка под sin давала именно те два бага, что ты видел:
                                --   * ЛЕВИТАЦИЯ: U = dz + ShearZ, а ShearZ растёт линейно с
                                --     Dist (0.59*Dist при максимальном наклоне) -> на 1000
                                --     юнитах модель поднималась на ~40 единиц над полом;
                                --   * СКВОЗЬ СТЕНЫ: Dep = Dist и R = Perp физически уносят
                                --     модель в сторону на sqrt(Dist^2+Perp^2), то есть тем
                                --     дальше, чем шире угол -> «боковым зрением сквозь стены».
                                --     Проверка окклюзии при этом честно стреляла в НАСТОЯЩУЮ
                                --     позицию, поэтому и расходилась с тем, что нарисовано.
                                -- Раз стены - настоящая перспектива, камере нужен настоящий
                                -- питч, а модели - настоящие координаты. Тогда модель стоит
                                -- НА ПОЛУ, закрывается СВОЕЙ ЖЕ проверкой CastRay и попадает
                                -- в тот же пиксель, что и стена за ней.
                                -- PushOut/ShearZ оставлены ТОЛЬКО как диагностика в строке PROJ.
                                local PosX = It.X + JitX
                                local PosY = It.Y + JitY
                                local PosZ = BaseZ + Bob
                                Mdl:SetPos(Vector(PosX, PosY, PosZ))

                                -- Расчёт базиса камеры (Dep/Dz/PerpV/PR/CosP/SinP/Upv
                                -- и OldX/OldY/OldZ) УДАЛЁН: он был продублирован
                                -- дважды и выполнялся для КАЖДОЙ видимой модели КАЖДЫЙ
                                -- кадр, хотя нужен был только отладочной строке PROJ.
                                -- Отладочная команда gmm_maze_modeldebug удалена, поэтому
                                -- блок был чистым расходом: ~14 локалов и ~20 операций
                                -- с плавающей точкой на модель на кадр. Значения для PROJ
                                -- (PerpV, SoftX, EngX, SoftY, EngY) считаются внутри
                                -- собственного guard-а if DbgOn - см. ниже.
                                Mdl:SetAngles(Angle(PitchS, (It.Yaw or 0) + (MD.YawOffset or 0), RollS))
                                -- clientside-модель с SetNoDraw не получает авто-костей:
                                -- без SetupBones анимированные модели не рисуются
                                Mdl:SetupBones()

                                -- дистанционное затемнение (псевдо-туман) + playercolor
                                local Bright = 0.3 + (1 - Fwd / TraceDistance) * 0.55
                                local CR, CG, CB = Bright * 0.9, Bright * 0.9, Bright
                                if It.PC then
                                    CR = Bright * It.PC.x
                                    CG = Bright * It.PC.y
                                    CB = Bright * It.PC.z
                                end
                                if MD.BlackOut then
                                    -- тёмная сущность: чисто чёрный силуэт
                                    CR, CG, CB = 0.02, 0.02, 0.02
                                end
                                if GlitchK > 0.25 then
                                    -- цвет плывёт по каналам + редкая инверсия
                                    local Sh = GlitchK * 0.7 * Bright
                                    CR = CR + math.sin(Now * 9 + It.Y * 0.05) * Sh
                                    CG = CG + math.sin(Now * 7 + It.X * 0.04) * Sh
                                    CB = CB + math.sin(Now * 13 + SeedId) * Sh
                                    if Hash(SeedId * 3.7, math.floor(Now * 5)) > 0.96 then
                                        CR, CG, CB = 1.1 - CR, 1.1 - CG, 1.1 - CB
                                    end
                                end
                                render.SetColorModulation(math.Clamp(CR, 0, 2), math.Clamp(CG, 0, 2), math.Clamp(CB, 0, 2))
                                -- SetPlayerColor есть не во всех билдах у ClientsideModel -
                                -- вызываем, только если метод существует
                                if It.PC and Mdl.SetPlayerColor ~= nil then
                                    Mdl:SetPlayerColor(It.PC)
                                end
                                -- фантом полупрозрачный; реальный образ плавно проявляется.
                                -- 100% непрозрачный рисуем БЕЗ SetBlend (opaque-проход),
                                -- иначе translucency ломает буфер глубины
                                -- РЕАЛЬНЫЕ модели рисуем через ПОЛУПРОЗРАЧНЫЙ проход
                                -- (blend 0.999). В DrawOverlay непрозрачный проход движка
                                -- уже закрыт - opaque DrawModel молча не рисуется, поэтому
                                -- раньше были видны ТОЛЬКО фантомы (blend 0.5). Единый
                                -- translucent-проход чинит и реальные, и фантомные.
                                local Blend = ((It.Ghost or 0) > 0 and 0.5 or 0.999) * (It.Fade or 1)
                                -- защита от «невидимки»: Fade может доехать до 0.00
                                -- (плавное проявление из-за угла), и тогда
                                -- render.SetBlend(0) рисует модель полностью
                                -- прозрачной - пикселей нет, ошибок тоже нет.
                                -- Видимость уже проверена софтверно (Visible),
                                -- поэтому держим минимальный непрозрачный вклад.
                                if Blend < 0.03 then Blend = 0.03 end
                                Blend = math.Clamp(Blend, 0, 1)
                                render.SetBlend(Blend)

                                -- решающая диагностика DrawModel: что именно ушло в движок
                                if DbgOn and #Dbg < 40 then
                                    local P = Mdl:GetPos()
                                    local Mn, Mx = Mdl:OBBMins(), Mdl:OBBMaxs()
                                    local PerpV  = dx * ViewSin - dy * ViewCos
                                    local SoftX  = ScreenW * 0.5 + (PerpV / Dist) * FocalPixels
                                    local EngX   = ScreenW * 0.5 + (PerpV / math.max(Fwd, 0.001)) * FocalPixels
                                    local AngDeg = math.deg(math.atan2(PerpV, Fwd))
                                    Dbg[#Dbg + 1] = string.format(
                                            "DRAW #%d %s pos=%.0f,%.0f,%.0f scale=%.2f nodraw=%s dormant=%s obbz=%.0f..%.0f blend=%.3f ghost=%d",
                                            idx, MD.Path, P.x, P.y, P.z, Mdl:GetModelScale(),
                                            tostring(Mdl:GetNoDraw()), tostring(Mdl:IsDormant()),
                                            Mn.z, Mx.z, Blend, GhostLink)
                                    -- softX - куда модель ставит рейкаст (sin),
                                    -- engX - куда бы её поставил движок БЕЗ фиксации
                                    -- (tan). После фикса модель физически сдвинута на
                                    -- push вдоль оси взгляда, поэтому движок рисует её
                                    -- ровно в softX. Если engX вне 0..ScreenW - вот
                                    -- почему пикселей не было.
                                    -- вертикаль: softY - куда ставит рейкаст,
                                    -- engY_bez - куда поставил бы движок БЕЗ ShearZ.
                                    -- Если они расходятся - модель уезжает по высоте.
                                    local DzOrig = (BaseZ + Bob) - ViewZ
                                    local SoftY  = HorizonY - (DzOrig / Dist) * FocalPixels
                                    local EngY   = ScreenH * 0.5 - (DzOrig / math.max(Dist, 0.001)) * FocalPixels
                                    Dbg[#Dbg + 1] = string.format(
                                            "PROJ #%d ANGLE=%.1f DEG FWD=%.0f DIST=%.0f PUSH=%.0f SHEARZ=%.0f SOFTX=%.0f ENGX_BEZ=%.0f SOFTY=%.0f ENGY_BEZ=%.0f SCREEN=%dx%d",
                                            idx, AngDeg, Fwd, Dist, PushOut, ShearZ, SoftX, EngX, SoftY, EngY, ScreenW, ScreenH)
                                end

                                Mdl:DrawModel()
                                render.SetBlend(1)
                            end
                        end
                    end
                end
            end
        end

        -- ----------------------------------------------------------------------
        -- Портальные образы: объект виден не только напрямую, но и сквозь узлы
        -- (как лучи). Для точки возвращаем реальную позицию + по одному образу
        -- на каждую сторону каждого узла, рядом с которым она стоит.
        -- ----------------------------------------------------------------------
        local GhostBuf = {}
        GMM.Maze.__BuildPortalIndex = function(M)
            local BucketCells = 4
            local CellStep = CellSize * BucketCells
            local BucketW = math.ceil(M.W / BucketCells)
            local BucketH = math.ceil(M.H / BucketCells)
            local Grid = {}
            local Rainbow = {}
            local AddFace = function(LinkIdx, Ex, Ey, Ed, Nx, Ny, Nd)
                local FxX = (Ex + 0.5) * CellSize + DirVec[Ed].x * CellSize * 0.5
                local FxY = (Ey + 0.5) * CellSize + DirVec[Ed].y * CellSize * 0.5
                local FeX = (Nx + 0.5) * CellSize + DirVec[Nd].x * CellSize * 0.5
                local FeY = (Ny + 0.5) * CellSize + DirVec[Nd].y * CellSize * 0.5
                local Delta = Wrap180(DirAngle[DirOpp[Ed]] - DirAngle[Nd])
                local Rad = math.rad(-Delta)
                local Bx = math.floor(FxX / CellStep) % BucketW
                local By = math.floor(FxY / CellStep) % BucketH
                if Bx < 0 then Bx = Bx + BucketW end
                if By < 0 then By = By + BucketH end
                local Key = By * BucketW + Bx
                local List = Grid[Key]
                if List == nil then
                    List = {}
                    Grid[Key] = List
                end
                List[#List + 1] = { FxX, FxY, FeX, FeY, Delta, math.cos(Rad), math.sin(Rad), LinkIdx }
            end
            for i = 1, #M.Links do
                local L = M.Links[i]
                if L ~= nil then
                    if L.Rainbow then
                        Rainbow[#Rainbow + 1] = i
                    else
                        AddFace(i, L.x2, L.y2, L.dir2, L.x1, L.y1, L.dir1)
                        AddFace(i, L.x1, L.y1, L.dir1, L.x2, L.y2, L.dir2)
                    end
                end
            end
            M.__PortalIndex = {
                Grid = Grid,
                BucketW = BucketW,
                BucketH = BucketH,
                RadBuckets = math.ceil((TraceDistance + CellSize) / CellStep) + 1,
            }
            M.__PortalRainbow = Rainbow
        end
        local GetPortalImages = function(M, X, Y, Yaw)
            local N = 0
            local SpanX = M.W * CellSize
            local SpanY = M.H * CellSize
            local R2 = TraceDistance * TraceDistance
            local QX = X - ViewX
            local QY = Y - ViewY
            QX = QX - SpanX * math.Round(QX / SpanX)
            QY = QY - SpanY * math.Round(QY / SpanY)
            local MaxR = TraceDistance * 3 + CellSize
            if QX * QX + QY * QY > MaxR * MaxR then return GhostBuf, 0 end
            -- каждый образ заворачиваем в ближайший образ тора относительно камеры,
            -- чтобы сущности были видны и через границу лабиринта
            local AddImg = function(AX, AY, AYaw, Ghost)
                local dx = AX - ViewX
                local dy = AY - ViewY
                dx = dx - SpanX * math.Round(dx / SpanX)
                dy = dy - SpanY * math.Round(dy / SpanY)
                if dx * dx + dy * dy > R2 then return end
                N = N + 1
                GhostBuf[N] = GhostBuf[N] or {}
                GhostBuf[N][1] = ViewX + dx
                GhostBuf[N][2] = ViewY + dy
                GhostBuf[N][3] = AYaw
                GhostBuf[N][4] = Ghost -- 0 = реальный, i = призрак узла i
            end
            -- реальный объект (ближайший тора-образ)
            AddImg(X, Y, Yaw, 0)
            local Idx = M.__PortalIndex
            if Idx == nil then
                GMM.Maze.__BuildPortalIndex(M)
                Idx = M.__PortalIndex
            end
            local Grid = Idx.Grid
            local BucketW = Idx.BucketW
            local BucketH = Idx.BucketH
            local CellStep = CellSize * 4
            local Obx = math.floor(X / CellStep) % BucketW
            local Oby = math.floor(Y / CellStep) % BucketH
            if Obx < 0 then Obx = Obx + BucketW end
            if Oby < 0 then Oby = Oby + BucketH end
            local RadB = Idx.RadBuckets
            local SpanW = math.min(BucketW, RadB * 2 + 1)
            local SpanH = math.min(BucketH, RadB * 2 + 1)
            local OffW = math.floor(SpanW * 0.5)
            local OffH = math.floor(SpanH * 0.5)
            for iy = 0, SpanH - 1 do
                local By = ((Oby - OffH + iy) % BucketH + BucketH) % BucketH
                local RowOff = By * BucketW
                for ix = 0, SpanW - 1 do
                    local Bx = ((Obx - OffW + ix) % BucketW + BucketW) % BucketW
                    local List = Grid[RowOff + Bx]
                    if List ~= nil then
                        for e = 1, #List do
                            local Entry = List[e]
                            local RX = X - Entry[1]
                            local RY = Y - Entry[2]
                            RX = RX - SpanX * math.Round(RX / SpanX)
                            RY = RY - SpanY * math.Round(RY / SpanY)
                            if RX * RX + RY * RY < R2 then
                                AddImg(Entry[3] + RX * Entry[6] - RY * Entry[7], Entry[4] + RX * Entry[7] + RY * Entry[6], Yaw - Entry[5], Entry[8])
                            end
                        end
                    end
                end
            end
            local Rainbow = M.__PortalRainbow
            if Rainbow ~= nil then
                for ri = 1, #Rainbow do
                    local i = Rainbow[ri]
                    local L = M.Links[i]
                    if L ~= nil then
                        for side = 1, 2 do
                            local ex, ey, ed, nx, ny, nd
                            if side == 1 then
                                ex, ey, ed = L.x2, L.y2, L.dir2
                                nx, ny, nd = L.x1, L.y1, L.dir1
                            else
                                ex, ey, ed = L.x1, L.y1, L.dir1
                                nx, ny, nd = L.x2, L.y2, L.dir2
                            end
                            local DL = M.Links[L.DestIdx or 0]
                            if DL then
                                if (L.DestSide or 0) == 0 then ex, ey, ed = DL.x1, DL.y1, DL.dir1
                                else ex, ey, ed = DL.x2, DL.y2, DL.dir2 end
                                if side == 1 then nx, ny, nd = L.x1, L.y1, L.dir1
                                else nx, ny, nd = L.x2, L.y2, L.dir2 end
                            end
                            local FxX = (ex + 0.5) * CellSize + DirVec[ed].x * CellSize * 0.5
                            local FxY = (ey + 0.5) * CellSize + DirVec[ed].y * CellSize * 0.5
                            local RX = X - FxX
                            local RY = Y - FxY
                            RX = RX - SpanX * math.Round(RX / SpanX)
                            RY = RY - SpanY * math.Round(RY / SpanY)
                            if RX * RX + RY * RY < R2 then
                                local Delta = Wrap180(DirAngle[DirOpp[ed]] - DirAngle[nd])
                                local FeX = (nx + 0.5) * CellSize + DirVec[nd].x * CellSize * 0.5
                                local FeY = (ny + 0.5) * CellSize + DirVec[nd].y * CellSize * 0.5
                                local Rad  = math.rad(-Delta)
                                local CosD = math.cos(Rad)
                                local SinD = math.sin(Rad)
                                AddImg(FeX + RX * CosD - RY * SinD, FeY + RX * SinD + RY * CosD, Yaw - Delta, i)
                            end
                        end
                    end
                end
            end
            return GhostBuf, N
        end

        -- ближайшее расстояние до объекта с учётом порталов и тора (для эффектов)
        GMM.Maze.NearestImageDist = function(M, X, Y)
            local Imgs, N = GetPortalImages(M, X, Y, 0)
            local Best = nil
            for k = 1, N do
                local dx = Imgs[k][1] - ViewX
                local dy = Imgs[k][2] - ViewY
                local D = dx * dx + dy * dy
                if not Best or D < Best then Best = D end
            end
            return Best
        end

        -- реальная тора-точка объекта БЕЗ портальных призраков: объект за порталом
        -- не рисуется (иначе «вижу, иду, телепортируюсь - объект исчезает»)
        local RealTorusImage = function(M, X, Y)
            local SpanX = M.W * CellSize
            local SpanY = M.H * CellSize
            local dx = X - ViewX
            local dy = Y - ViewY
            dx = dx - SpanX * math.Round(dx / SpanX)
            dy = dy - SpanY * math.Round(dy / SpanY)
            return ViewX + dx, ViewY + dy
        end

        local DrawModels3D = function(Now)
            local DbgOn = (GMM.Maze.ModelDebugLeft or 0) > 0
            if DbgOn then
                GMM.Maze.ModelDebugOut = {}
                GMM.Maze.MDRealTotal = 0
                GMM.Maze.MDGhostTotal = 0
                GMM.Maze.MDGhostLogged = 0
            end
            if not UseModels then
                if DbgOn then print("[GMM] [MODELS] USEMODELS=FALSE - MODELS DISABLED") GMM.Maze.ModelDebugLeft = 0 end
                return
            end
            local M = GMM.Maze.Current
            if not M then
                if DbgOn then print("[GMM] [MODELS] GMM.MAZE.CURRENT=NIL - MAZE NOT GENERATED") GMM.Maze.ModelDebugLeft = 0 end
                return
            end
            local Ply = LocalPlayer()
            if not IsValid(Ply) then
                if DbgOn then print("[GMM] [MODELS] LOCALPLAYER INVALID") GMM.Maze.ModelDebugLeft = 0 end
                return
            end

            Models3DList = {}
            for i = 1, #M.Objects do
                local O = M.Objects[i]
                if MODEL_DEFS[O.Type] then
                    local Imgs, N = GetPortalImages(M, O.X, O.Y, O.Yaw)
                    for k = 1, N do
                        local Im = Imgs[k]
                        Models3DList[#Models3DList + 1] = { MD = MODEL_DEFS[O.Type], X = Im[1], Y = Im[2], Yaw = Im[3], ID = i, Ghost = Im[4], Fade = (Im[4] > 0) and 1 or (ObjFade[i] or 1), PC = MODEL_DEFS[O.Type].PlayerColor }
                    end
                end
            end
            for _, E in pairs(RemoteEnts) do
                if MODEL_DEFS[E.Type] then
                    local Imgs, N = GetPortalImages(M, E.X, E.Y, E.Yaw)
                    for k = 1, N do
                        local Im = Imgs[k]
                        local PC = MODEL_DEFS[E.Type].PlayerColor
                        if E.Type == ENT_PISECHNIK and E.ID then PC = BrightColor(E.ID) end
                        Models3DList[#Models3DList + 1] = { MD = MODEL_DEFS[E.Type], X = Im[1], Y = Im[2], Yaw = Im[3], ID = E.ID, Moving = E.Moving, Ghost = Im[4], State = E.State, Fade = (Im[4] > 0) and 1 or (EntFade[E.ID] or 1), PC = PC }
                    end
                end
            end
            if #Models3DList == 0 then
                if DbgOn then
                    print("[GMM] [MODELS] LIST=0 - NO MODEL IN RANGE (GETPORTALIMAGES) OR MODEL_DEFS MISSING. #OBJECTS=" .. #M.Objects)
                    GMM.Maze.ModelDebugLeft = 0
                end
                return
            end

            -- ------------------------------------------------------------------
            -- 3D-КАМЕРА. ФИКС «МОДЕЛИ НЕ РЕНДЕРЯТСЯ ВООБЩЕ, ОШИБОК НЕТ»
            -- ------------------------------------------------------------------
            -- БЫЛО:
            --   cam.Start3D(pos, Angle(0, yaw, 0), fov, 0, HorizonY - ScreenH*0.5, ScreenW, ScreenH)
            -- Сигнатура GMod:
            --   cam.Start3D(origin, angles, fov, x, y, w, h, znear, zfar)
            -- то есть 4 аргумента после fov - это ПРЯМОУГОЛЬНИК ВЬЮПОРТА, а не
            -- znear/zfar (near/far вообще не передавались).
            --   y = HorizonY - ScreenH*0.5
            --     = -math.Clamp(ViewPitch * PixelsPerDegree, -0.4*ScreenH, 0.4*ScreenH)
            --       (+ глитч-дрейф до ~35 px при Collapse > 0)
            -- При взгляде ВНИЗ (ViewPitch > 0) y становится ОТРИЦАТЕЛЬНЫМ, при
            -- взгляде ВВЕРХ - больше нуля: вьюпорт уезжает за границу кадра на
            -- величину до 40% высоты. Source такой rect режет/отбрасывает, и
            -- 3D-проход не выдаёт НИ ОДНОГО пикселя, не сообщая об ошибке.
            -- Это ровно картина из лога: vis=true, mdl=true, fade=0.93,
            -- camerr=nil - DrawModel() честно вызывается, а на экране пусто.
            -- Работало только при идеально ровном взгляде (y == 0), поэтому
            -- «раньше работали, потом перестали полностью».
            --
            -- СТАЛО: вьюпорт ВСЕГДА полный экран (0, 0, ScreenW, ScreenH) +
            -- явные znear/zfar, а смещение горизонта перенесено в PITCH камеры
            -- ТОЙ ЖЕ формулой, которой рейкаст считает HorizonY:
            --   PitchDeg = -(HorizonY - ScreenH*0.5) / PixelsPerDegree
            -- Проекция остаётся идентичной (горизонт в том же пикселе, включая
            -- глитч-дрейф), но frustum всегда валиден и never выходит за экран.
            -- ------------------------------------------------------------------
            local PixPerDeg = PixelsPerDegree
            if PixPerDeg == nil or PixPerDeg <= 0 then PixPerDeg = ScreenH / 90 end

            -- ПИТЧ КАМЕРЫ ОБЯЗАН БЫТЬ НУЛЕВЫМ. Версия с реальным питчем
            -- (CamPitch = -(HorizonY - ScreenH*0.5)/PixelsPerDegree) геометрически
            -- НЕ СОВПАДАЕТ с рейкастом: рейкаст рисует вертикаль как
            --   y = HorizonY - (dz / Dist) * FocalPixels,
            -- то есть это «shear»-проекция с питчем 0 и СДВИНУТЫМ горизонтом,
            -- а повёрнутая камера даёт настоящую перспективу
            --   y = H/2 - F * (dz*cos(p) - fwd*sin(p)) / (fwd*cos(p) + dz*sin(p)).
            -- При pitch=29° расхождение такое, что модель улетает по высоте за
            -- кадр: видно только то, что стоит ровно по центру ( angle ~ 0 ).
            -- ПРОМЕЖУТОЧНАЯ ВЕРСИЯ (питч 0 + сдвиг модели по Z) давала ТОЧНУЮ
            -- позицию на экране, но модель всегда получалась видна СБОКУ: камера
            -- горизонтальна, поэтому верх ящика/стола не виден никогда, даже
            -- когда игрок смотрит straight down. Это и была жалоба «смотрю на
            -- ящик будто сбоку».
            --
            -- ПРАВИЛЬНОЕ РЕШЕНИЕ: камере возвращаем РЕАЛЬНЫЙ питч (модель
            -- рассматривается под настоящим углом - сверху видно верх), а
            -- положение модели решаем ОБРАТНОЙ задачей в базисе камеры так,
            -- чтобы её экранные координаты ТОЧНО совпали с рейкастом:
            --   глубина вдоль оси камеры  Dep = Dist        (размер как у спрайта)
            --   смещение вправо           R   = Perp        (тот же столбец)
            --   смещение вверх            U   = dz + ShearZ (тот же горизонт)
            -- откуда мировая позиция = Eye + f*Dep + r*R + u*U.
            -- При pitch = 0 эта формула вырождается ровно в прошлый фикс
            -- (PushOut по горизонтали + ShearZ по вертикали), так что horizontаль
            -- и вертикаль продолжают совпадать с рейкастом, а вид модели
            -- становится честным трёхмерным.
            -- ==========================================================
            -- ПИТЧ КАМЕРЫ СОГЛАСОВАН С ГОРИЗОНТОМ РЕЙКАСТА (фикс «модель
            -- уезжает вверх, когда взгляд опущен до упора»).
            -- Рейкаст кладёт горизонт так:
            --   HorizonY = ScreenH*0.5
            --              - math.Clamp(ViewPitch * PixelsPerDegree,
            --                           -ScreenH*0.4, ScreenH*0.4)
            -- СДВИГ ГОРИЗОНТА ЗАЖАТ: на 1080p это +-432 px (~29°). Камера
            -- раньше брала ViewPitch напрямую и продолжала наклоняться ПОСЛЕ
            -- того, как горизонт упёрся в лимит. Её собственный горизонт
            -- (ScreenH*0.5 - tan(pitch)*FocalPixels) уезжал выше рейкастного,
            -- и модели «всплывали» вверх относительно стен - тем сильнее,
            -- чем ниже опущена камера.
            -- Теперь питч ВЫВОДИТСЯ из фактического HorizonY через арктангенс:
            --   tan(pitch) = (ScreenH*0.5 - HorizonY) / FocalPixels
            -- значит горизонт камеры попадает РОВНО в HorizonY при любом
            -- сдвиге: и до упора, и на самом упоре, и при глитч-дрейфе
            -- (HorizonY уже содержит синусоиду Collapse).
            -- ==========================================================
            local ShiftPx  = ScreenH * 0.5 - HorizonY
            local CamPitch = 0
            if FocalPixels > 0 then
                CamPitch = math.deg(math.atan(ShiftPx / FocalPixels))
            end
            CamPitch = math.Clamp(CamPitch, -89, 89)

            local CamZNear = 1
            local CamZFar  = math.max(8192, TraceDistance * 8)
            local CamVPY   = 0
            local CamFOV   = Ply:GetFOV()

            -- cam.Start3D ТОЖЕ под pcall и строго в паре с cam.End3D: висящий
            -- 3D-контекст (Start3D без End3D) оставляет движок в 3D, и вся
            -- последующая 2D-отрисовка - миникарта, радар, HUD - молча уходит
            -- в никуда. Это ещё один путь к «миникарта пропала без ошибок».
            local Ok, Err = pcall(cam.Start3D, Vector(ViewX, ViewY, ViewZ),
                    Angle(CamPitch, math.deg(ViewYawRad), 0),
                    CamFOV, 0, CamVPY, ScreenW, ScreenH, CamZNear, CamZFar)

            if Ok then
                -- 2D-стены/пол уже заполнили z-буфер, а модели живут на z = -16000:
                -- без IgnoreZ они не проходят depth-тест. Окклюзия стенами у нас
                -- софтверная (Visible), поэтому сквозь стены модели не просвечивают.
                pcall(cam.IgnoreZ, true)

                -- Весь 3D-блок exception-safe: ЛЮБАЯ ошибка внутри гасится, а cam.End3D /
                -- cam.IgnoreZ(false) / сброс состояния выполняются ВСЕГДА (миникарта в безопасности).
                local ListOk, ListErr = pcall(function()
                    pcall(render.ClearDepth)
                    -- ТУМАН КАРТЫ. Вторая причина «пикселей нет»: на z = -16000 модель
                    -- целиком попадает в fog карты (fog_start/fog_end у карт обычно
                    -- сотни-тысячи юнитов), и движок рисует её цветом тумана/чернотой.
                    -- 2D-спрайты и стены туман НЕ затрагивает - отсюда асимметрия
                    -- «стены видны, модели нет». Глушим fog на время 3D-прохода.
                    if MATERIAL_FOG_NONE ~= nil then
                        pcall(render.FogMode, MATERIAL_FOG_NONE)
                        pcall(render.FogStart, 0)
                        pcall(render.FogEnd, 0)
                        pcall(render.FogMaxDensity, 0)
                    end
                    pcall(render.SuppressEngineLighting, true)
                    pcall(render.ResetModelLighting, 0.62, 0.62, 0.68)
                    render.SetBlend(1)
                    RenderModelList(Now)
                end)

                -- очистка состояния ВЫПОЛНЯЕТСЯ ВСЕГДА (даже при ошибке выше):
                -- порядок обратный открытию, End3D - последней строкой
                pcall(render.SetColorModulation, 1, 1, 1)
                pcall(render.SetBlend, 1)
                pcall(render.SuppressEngineLighting, false)
                if MATERIAL_FOG_NONE ~= nil then pcall(render.FogMode, MATERIAL_FOG_NONE) end
                pcall(cam.IgnoreZ, false)
                pcall(cam.End3D)

                -- ошибка списка моделей пробрасывается наружу под тем же именем Err,
                -- чтобы существующая диагностика (camerr=...) её показала
                if not ListOk then
                    Ok  = false
                    Err = ListErr
                end
            end -- if Ok then (камера открылась)

            -- публикуем параметры камеры для отладки (gmm_maze_modeldebug)
            GMM.Maze.MDCam = {
                Pitch = CamPitch, Yaw = math.deg(ViewYawRad), Fov = CamFOV,
                VPX = 0, VPY = CamVPY, VPW = ScreenW, VPH = ScreenH,
                ZNear = CamZNear, ZFar = CamZFar, HorizonY = HorizonY, PPD = PixPerDeg,
            }

            if not Ok and Models3DError ~= Err then
                Models3DError = Err
                print("[GMM] [ERROR] FAILED DrawModels3D: " .. tostring(Err) .. "!")
            end

            if DbgOn then
                local Lines = {}
                Lines[#Lines + 1] = "[GMM] [MODELS] USEMODELS=" .. tostring(UseModels) .. " LIST=" .. #Models3DList
                        .. " REAL=" .. tostring(GMM.Maze.MDRealTotal or 0) .. " GHOST=" .. tostring(GMM.Maze.MDGhostTotal or 0)
                        .. " FOV=" .. tostring(Ply:GetFOV()) .. " CAMERR=" .. tostring(Err)
                Lines[#Lines + 1] = string.format("[GMM] [MODELS] CAM EYE=%.0f,%.0f,%.0f PITCH=%.2f YAW=%.1f FOV=%.0f VP=%d,%d,%d,%d ZNEAR=%d ZFAR=%d",
                        ViewX, ViewY, ViewZ, CamPitch, math.deg(ViewYawRad), CamFOV, 0, CamVPY, ScreenW, ScreenH, CamZNear, CamZFar)
                Lines[#Lines + 1] = string.format("[GMM] [MODELS] PROJ HORIZONY=%.1f SCREENH=%d PIXELSPERDEGREE=%.2f FOCAL=%.1f (LEGACY VIEWPORT Y WOULD BE %.1f)",
                        HorizonY, ScreenH, PixPerDeg, FocalPixels, HorizonY - ScreenH * 0.5)
                Lines[#Lines + 1] = "[GMM] [MODELS] FORCE=" .. tostring(GMM.Maze.ModelDebugForce == true)
                        .. " (IN DEBUG FRAME REAL MODELS ARE FORCED, BYPASSING OCCLUSION)"
                local Out = GMM.Maze.ModelDebugOut or {}
                for i = 1, #Out do
                    Lines[#Lines + 1] = "[GMM] [MODELS] " .. Out[i]
                end
                if #Out == 0 then
                    Lines[#Lines + 1] = "[GMM] [MODELS] LOOP CONTAINS NO ENTRIES: ALL FWD<=2 OR >=TRACEDISTANCE OR DIST<=1"
                end

                -- АНТИ-СПАМ: 10 запрошенных кадров больше не заливают консоль
                -- десятью одинаковыми простынями. Если снимок кадра не отличается
                -- от предыдущего - печатается одна короткая строка, а полный дамп
                -- выводится только при реальном изменении.
                local Dump = table.concat(Lines, "\n")
                if Dump == GMM.Maze.MDLastDump then
                    GMM.Maze.MDSameFrames = (GMM.Maze.MDSameFrames or 0) + 1
                    print("[GMM] [MODELS] FRAME UNCHANGED (REPEAT #" .. tostring(GMM.Maze.MDSameFrames) .. ")")
                else
                    if (GMM.Maze.MDSameFrames or 0) > 0 then
                        print("[GMM] [MODELS] CONSECUTIVE IDENTICAL FRAMES: " .. tostring(GMM.Maze.MDSameFrames))
                    end
                    GMM.Maze.MDSameFrames = 0
                    GMM.Maze.MDLastDump = Dump
                    print(Dump)
                end

                -- счётчик КАДРОВ (gmm_maze_modeldebug N), а не сброс в ноль:
                -- иначе многокадровый снимок всегда ограничивался одним кадром
                GMM.Maze.ModelDebugLeft = math.max(0, (GMM.Maze.ModelDebugLeft or 1) - 1)
                GMM.Maze.ModelDebugOut = {}
                if (GMM.Maze.ModelDebugLeft or 0) == 0 then
                    GMM.Maze.MDLastDump = nil
                    GMM.Maze.MDSameFrames = 0
                end
            end
        end

        -- ----------------------------------------------------------------------

        -- ----------------------------------------------------------------------
        -- Сущности: 2D-спрайты для того, что без 3D-модели
        -- ----------------------------------------------------------------------
        local DrawEntities = function(Now, Intensity)
            local M = GMM.Maze.Current
            if not M then return end


            -- статичные объекты: реальный образ + портальные призраки (гнутая окклюзия)
            for i = 1, #M.Objects do
                local O  = M.Objects[i]
                local RD = ENT_RENDER[O.Type]
                if RD and not HasModel(O.Type) then
                    local Imgs, N = GetPortalImages(M, O.X, O.Y, O.Yaw)
                    for k = 1, N do
                        local Im = Imgs[k]
                        DrawSprite(RD[1], Im[1], Im[2], RD[2], RD[3], RD[4], Now, i, 0, nil, RD[5], Im[4], (Im[4] > 0) and 1 or (ObjFade[i] or 1))
                    end
                end
            end

            -- Ворота: реальный образ + призраки
            local G = M.Gate
            local GImgs, GN = GetPortalImages(M, G.X, G.Y, 0)
            for k = 1, GN do
                local Im = GImgs[k]
                DrawSprite(SPR_GATE, Im[1], Im[2], 150, 120, ANIM_GATE, Now, 7, GateActive and 1 or 0, nil, nil, Im[4])
            end

            -- детали: ТОЛЬКО реальная тора-точка (где собираются), без портальных
            -- призраков - иначе игрок идёт к призраку и артефакт не подбирается
            local SpanX = M.W * CellSize
            local SpanY = M.H * CellSize
            for i = 1, #M.Parts do
                if not PartsTaken[i] then
                    local P = M.Parts[i]
                    local Bob = math.sin(Now * 2 + i * 1.3) * 4
                    local dx = P.X - ViewX
                    local dy = P.Y - ViewY
                    dx = dx - SpanX * math.Round(dx / SpanX)
                    dy = dy - SpanY * math.Round(dy / SpanY)
                    -- спрайт артефакта назначен сидом (уникальная перестановка 1..15)
                    local Spr = P.Sprite or i
                    local PMat = PART_SPRITES[Spr] or PART_SPRITES[i] or PART_SPRITES[1]
                    DrawSprite(PMat, ViewX + dx, ViewY + dy, 30, 30, ANIM_PART, Now, i, 0, 14 + Bob)
                end
            end

            -- монстры от сервера: реальный образ + портальные призраки
            for ID, E in pairs(RemoteEnts) do
                local RD = ENT_RENDER[E.Type]
                if RD and not HasModel(E.Type) then
                    if E.Type == ENT_SPIKES or E.Type == ENT_TABLET or E.Type == ENT_RESET or E.Type == ENT_PHASE or E.Type == ENT_GLITCHPILL then
                        -- шипы/таблетки/сброс/фаза: ТОЛЬКО реальная точка (без фантомов)
                        local AX, AY = RealTorusImage(M, E.X, E.Y)
                        DrawSprite(RD[1], AX, AY, RD[2], RD[3], RD[4], Now, ID, E.State, RD[6], RD[5], nil, EntFade[ID] or 1)
                    else
                        local Imgs, N = GetPortalImages(M, E.X, E.Y, E.Yaw)
                        for k = 1, N do
                            local Im = Imgs[k]
                            DrawSprite(RD[1], Im[1], Im[2], RD[2], RD[3], RD[4], Now, ID, E.State, RD[6], RD[5], Im[4], (Im[4] > 0) and 1 or (EntFade[ID] or 1))
                        end
                    end
                end
            end
        end

        -- ----------------------------------------------------------------------
        -- УДАЛЁННЫЕ ИГРОКИ: ТОЛЬКО БИЛЛБОРД-СПРАЙТ.
        -- Никаких нарисованных прямоугольников/глаз: рисуется материал
        -- GMM.Maze.PlayerSprite (materials/.../darkmaze/player.png|vmt),
        -- умноженный на уникальный цвет игрока (GMM.Maze.PlayerTint).
        -- Если файла ещё нет, DrawSprite показывает МАДЖЕНТА-заглушку -
        -- это и есть место, куда кладётся нарисованная текстура.
        -- ----------------------------------------------------------------------
        local DrawShadows = function(Now, Intensity)
            local Me  = LocalPlayer()
            local M   = GMM.Maze.Current
            if not M then return end
            local SpanX  = M.W * CellSize
            local SpanY  = M.H * CellSize
            local Sprite = GMM.Maze.PlayerSprite
            local AllSync = GMM.Maze.__PlayerSync or {}
            local Dt = FrameTime()
            for _, Ply in ipairs(player.GetAll()) do
                if IsValid(Ply) and Ply ~= Me then
                    local Sync = AllSync[Ply:EntIndex()]
                    local Alive = Ply:Alive()
                    if Sync ~= nil and Sync.Alive ~= nil then Alive = Sync.Alive end
                    if Alive then
                        local TX, TY, TZ
                        if Sync ~= nil then
                            local EP = Ply:GetPos()
                            TX = Sync.X or EP.x
                            TY = Sync.Y or EP.y
                            TZ = MazeZ + EyeHeight
                        else
                            local Pos = Ply:GetPos()
                            TX, TY, TZ = Pos.x, Pos.y, Pos.z
                        end
                        local Sm  = PlayerSmooth[Ply]
                        if not Sm then
                            Sm = { TX, TY, TZ, 0 }
                            PlayerSmooth[Ply] = Sm
                        end
                        local K   = math.min(1, Dt * 14)
                        local SDX = TX - Sm[1]
                        local SDY = TY - Sm[2]
                        SDX = SDX - SpanX * math.Round(SDX / SpanX)
                        SDY = SDY - SpanY * math.Round(SDY / SpanY)
                        if SDX * SDX + SDY * SDY > (CellSize * 2) * (CellSize * 2) then
                            Sm[1], Sm[2] = TX, TY
                        else
                            Sm[1] = ((Sm[1] + SDX * K) % SpanX + SpanX) % SpanX
                            Sm[2] = ((Sm[2] + SDY * K) % SpanY + SpanY) % SpanY
                        end
                        Sm[3] = Sm[3] + (TZ - Sm[3]) * K
                        local CrouchTarget = (Sync ~= nil and Sync.Crouch) and 1 or 0
                        local CrouchAmt = Sm[4] or 0
                        CrouchAmt = CrouchAmt + (CrouchTarget - CrouchAmt) * math.min(1, Dt * 8)
                        Sm[4] = CrouchAmt

                        local JumpOff = 0
                        if Sync ~= nil and (Sync.AirLeft or 0) > 0 then
                            local AirRemain = Sync.AirLeft - (Now - (Sync.At or Now))
                            if AirRemain > 0.55 then AirRemain = 0.55 end
                            if AirRemain > 0 then
                                JumpOff = math.sin((1 - AirRemain / 0.55) * math.pi) * 14
                            end
                        end

                        local Tint = GMM.Maze.PlayerTint(Ply)
                        -- высота спрайта = высота игрока в лабиринте (EyeHeight),
                        -- а не 72: силуэт совпадает с телом по росту
                        local SprH = GMM.Maze.PlayerSpriteHeight or EyeHeight
                        local SprW = GMM.Maze.PlayerSpriteWidth or (EyeHeight * 0.5)
                        local SprHCur = SprH - CrouchAmt * 18
                        if SprHCur < 20 then SprHCur = 20 end
                        -- реальный образ + портальные призраки (как у сущностей и моделей).
                        -- GetPortalImages вызывается ДО отсечения по Forward: игрок может
                        -- быть позади камеры, но виден через портал впереди.
                        local PImgs, PN = GetPortalImages(M, Sm[1], Sm[2], 0)
                        for k = 1, PN do
                            local Im = PImgs[k]
                            local IX = Im[1] - ViewX
                            local IY = Im[2] - ViewY
                            local IFwd = IX * ViewCos + IY * ViewSin
                            if IFwd > 24 and IFwd < TraceDistance then
                                local Ghost = Im[4]
                                local IFade = (Ghost > 0) and 1 or math.Clamp(1 - IFwd / TraceDistance, 0, 1)
                                DrawSprite(Sprite, Im[1], Im[2], SprHCur, SprW, ANIM_STATIC, Now,
                                        Ply:EntIndex(), 0, JumpOff, nil, Ghost, IFade, Tint)
                            end
                        end
                        -- ник только у реального образа (не у портального призрака)
                        local RX = Sm[1] - ViewX
                        local RY = Sm[2] - ViewY
                        RX = RX - SpanX * math.Round(RX / SpanX)
                        RY = RY - SpanY * math.Round(RY / SpanY)
                        local Forward = RX * ViewCos + RY * ViewSin
                        if Forward > 24 and Forward < TraceDistance then
                            local Fade  = math.Clamp(1 - Forward / TraceDistance, 0, 1)
                            local SX    = ScreenW * 0.5 + ((RX * ViewSin - RY * ViewCos) / Forward) * FocalPixels
                            local HeadY = HorizonY + ((ViewZ - (MazeZ + SprHCur + 4 + JumpOff)) / Forward) * FocalPixels
                            local ci    = math.floor(SX / (ScreenW / RayCount)) + 1
                            if ci >= 1 and ci <= RayCount and Forward < SolidDepth[ci] - 6 then
                                draw.SimpleText(Ply:Nick(), "GMM_Maze_SeedSub", SX, HeadY,
                                        Color(Tint.r, Tint.g, Tint.b, 240 * Fade),
                                        TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
                                GMM.Maze.ResetSurfaceState()
                            end
                        end
                    end
                end
            end
        end

        local DrawHallucinations = function(Now, Intensity)
            local PaletteCount = math.max(1, math.floor(Lerp(Intensity, 1, #Palette)))
            local AlphaMax     = Lerp(Intensity, 50, 210)
            for i = 1, #Hallucinations do
                local H    = Hallucinations[i]
                local Type = H[1]
                local T = (Now - H[5]) / H[6]
                if T >= 0 and T <= 1 then
                    local Color__ = Palette[1 + math.floor(Hash(H[7], 99) * PaletteCount)]
                    PaintColor[1] = Color__[1]
                    PaintColor[2] = Color__[2]
                    PaintColor[3] = Color__[3]
                    PaintColor[4] = math.sin(T * math.pi) * AlphaMax
                    Painters[Type](H[2], H[3], H[4], T, H[7], H[8], H[9], Now)
                end
            end
        end

        -- выхлопные газы губки: клубы красно-серого дыма, поднимаются и тают
        local DrawSmoke = function(Now)
            local ColW = ScreenW / RayCount
            for i = #SpongeSmoke, 1, -1 do
                local S = SpongeSmoke[i]
                local Age = Now - S[4]
                if Age > 1.4 then
                    table.remove(SpongeSmoke, i)
                else
                    local RX = S[1] - ViewX
                    local RY = S[2] - ViewY
                    local Forward = RX * ViewCos + RY * ViewSin
                    if Forward > 20 and Forward < TraceDistance then
                        local Right = RX * ViewSin - RY * ViewCos
                        local SX = ScreenW * 0.5 + (Right / Forward) * FocalPixels
                        local SY = HorizonY + ((ViewZ - (S[3] + Age * 34)) / Forward) * FocalPixels
                        local Rad = (10 + Age * 46) / Forward * FocalPixels
                        local Fade = 1 - Age / 1.4
                        local ci = math.floor(SX / ColW)
                        if ci >= 1 and ci <= RayCount and Forward < SolidDepth[ci] + 40 then
                            surface.SetDrawColor(190, 45, 30, 80 * Fade)
                            DrawCircleLines(SX, SY, Rad)
                            surface.SetDrawColor(110, 30, 25, 55 * Fade)
                            DrawCircleLines(SX, SY, Rad * 0.6)
                        end
                    end
                end
            end
        end

        local DrawGlobal = function(Now, Intensity)
            -- БЕЗ белых вспышек и белых полос: только мягкие цветные свечения,
            -- плавно нарастающие с интенсивностью (безопасно для глаз)

            -- аура: лёгкая цветная кромка
            if AuraK > 0 then
                surface.SetDrawColor(AuraR, AuraG, AuraB, AuraK * 38)
                surface.DrawOutlinedRect(0, 0, ScreenW, ScreenH, 12)
            end

            -- медленное красное «дыхание» (плавно, не мигает)
            local Beat = math.pow(math.abs(math.sin(Now * Lerp(Intensity, 0.5, 1.1) * math.pi)), 4)
            surface.SetDrawColor(120, 0, 12, 34 * Beat * (0.25 + Intensity))
            surface.DrawRect(0, 0, ScreenW, ScreenH)

            -- пульс портала: мягкая цветная кромка, без белых полос
            local PulseLeft = GMM.Maze.LoopPulseUntil - Now
            if PulseLeft > 0 then
                local PulseT = PulseLeft / 0.7
                surface.SetDrawColor(150, 200, 255, 30 * PulseT)
                surface.DrawOutlinedRect(0, 0, ScreenW, ScreenH, 10)
            end

            -- касание: мягкая красная кромка, без белой заливки
            local TouchLeft = GMM.Maze.TouchFlashUntil - Now
            if TouchLeft > 0 then
                local T = TouchLeft / 0.9
                surface.SetDrawColor(255, 60, 60, 70 * T)
                surface.DrawOutlinedRect(0, 0, ScreenW, ScreenH, 16)
            end

            -- GOLU: тёплая красная дымка
            -- VOID-G: фиолетово-чёрная пульсация поверх экрана, пока он рядом.
            -- У GOLU вспышка красная (200,30,40) и короткая; здесь наоборот -
            -- холодный цвет и она держится, пока сущность в радиусе действия.
            local VoidGLeft = (GMM.Maze.VoidGFlashUntil or 0) - Now
            if VoidGLeft > 0 then
                local VT = VoidGLeft / 0.45
                surface.SetDrawColor(70 + math.floor(40 * math.sin(Now * 9)), 20, 120, 70 * VT)
                surface.DrawRect(0, 0, ScreenW, ScreenH)
            end

            local GoluLeft = GMM.Maze.GoluFlashUntil - Now
            if GoluLeft > 0 then
                local T = GoluLeft / 1.2
                surface.SetDrawColor(200, 30, 40, 34 * T)
                surface.DrawRect(0, 0, ScreenW, ScreenH)
            end

            -- распад: лёгкая цветная виньетка по краям, без белых разрывов
            if Collapse > 0 then
                surface.SetDrawColor(90, 20, 40, 26 * Collapse)
                surface.DrawOutlinedRect(0, 0, ScreenW, ScreenH, 20)
            end
        end

        local DrawPostFX = function(Now, Intensity)
            surface.SetDrawColor(0, 0, 0, 24)
            for Y = 0, ScreenH, 4 do
                surface.DrawLine(0, Y, ScreenW, Y)
            end
            for v = 1, 10 do
                local Off = v * 7
                surface.SetDrawColor(0, 0, 0, (11 - v) * 9)
                surface.DrawOutlinedRect(Off, Off, ScreenW - Off * 2, ScreenH - Off * 2, 7)
            end
        end

        -- ----------------------------------------------------------------------
        -- Миникарта: только изученные территории (снизу справа)
        -- ----------------------------------------------------------------------
        local MapPoly = { { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 } }


        -- ----------------------------------------------------------------------
        -- Миникарта "heading-up": вращается КАРТА (стрелка игрока всегда вверх),
        -- круглая, с учётом ближайшего образа тора.
        -- ----------------------------------------------------------------------
        local MapQuad = { { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 } }

        -- PortalColors объявлен выше (в состоянии): нужен и миникарте, и рамке

        -- ======================================================================
        -- ЕДИНЫЙ РЕНДЕР КАРТЫ: миникарта и полная карта (M) рисуют лабиринт
        -- ОДНОЙ функцией, поэтому выглядят одинаково - та же шахматка пола,
        -- та же толщина линий, те же цвета мерцающих ворот и границы тора.
        -- Различаются только преобразованием координат и обрезкой:
        --   миникарта  - heading-up (карта вращается, стрелка игрока вверх),
        --                обрезка по радиусу круга, только изученные клетки;
        --   полная карта - north-up, на весь экран, по умолчанию все стены.
        -- Всё различие передаётся через Opts, логика не дублируется.
        -- ======================================================================
        -- буферы вершин и опций - ПОЛЯ GMM.Maze, а не local: клиентский IIFE
        -- близок к лимиту LuaJIT в 200 локалов, а эти таблицы нужны обоим
        -- проходам и не должны плодить новые слоты.
        GMM.Maze.__MQ = {
            { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 },
            { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 },
        }
        GMM.Maze.__MapOpts = {}

        -- общие буферы вершин: треугольник и квад. Поля, а не local -
        -- клиентский IIFE близок к лимиту LuaJIT в 200 локалов.
        GMM.Maze.__MP = {
            { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 },
            { x = 0, y = 0, u = 0, v = 0 },
        }

        -- линия-квад заданной полутолщины: общая для миникарты и полной карты
        GMM.Maze.MapLineW = function(x1, y1, x2, y2, LW)
            local Q = GMM.Maze.__MQ
            local dx, dy = x2 - x1, y2 - y1
            local Len = math.sqrt(dx * dx + dy * dy)
            if Len < 0.001 then return end
            local W = LW or 1
            local nx, ny = -dy / Len * W, dx / Len * W
            Q[1].x = x1 + nx Q[1].y = y1 + ny
            Q[2].x = x2 + nx Q[2].y = y2 + ny
            Q[3].x = x2 - nx Q[3].y = y2 - ny
            Q[4].x = x1 - nx Q[4].y = y1 - ny
            surface.DrawPoly(Q)
        end

        -- окружность из отрезков (40 шагов): общая для обоих карт
        GMM.Maze.MapCircleW = function(cx, cy, r, LW)
            local Steps = 40
            local px, py = cx + r, cy
            for i = 1, Steps do
                local A = i * (math.pi * 2 / Steps)
                local nx2, ny2 = cx + math.cos(A) * r, cy + math.sin(A) * r
                GMM.Maze.MapLineW(px, py, nx2, ny2, LW)
                px, py = nx2, ny2
            end
        end

        -- ======================================================================
        -- СИМВОЛЫ СУЩНОСТЕЙ НА КАРТЕ: ОДНА функция на миникарту и полную карту,
        -- поэтому значки выглядят одинаково (раньше на полной карте были просто
        -- квадраты). Тело перенесено ДОСЛОВНО из DrawMinimap: общие алиасы
        -- MapPoly/MapQuad/MapLine/MapCircle/S создаются здесь, так что ни одна
        -- ветка не правилась и поведение каждого типа сохранено 1:1.
        --   LW      - полутолщина линий (миникарта 1, полная карта по масштабу)
        --   SymSize - размер символа в пикселях (миникарта 5, карта по масштабу)
        -- ======================================================================
        GMM.Maze.DrawEntSymbol = function(T, X, Y, LW, SymSize)
            local MapPoly = GMM.Maze.__MP
            local MapQuad = GMM.Maze.__MQ
            local S = SymSize or 5
            local W2 = LW or 1
            local function MapLine(x1, y1, x2, y2) GMM.Maze.MapLineW(x1, y1, x2, y2, W2) end
            local function MapCircle(cx, cy, r) GMM.Maze.MapCircleW(cx, cy, r, W2) end
            if T == 1 then
                surface.SetDrawColor(225, 220, 210, 235)
                MapCircle(X, Y, S)
            elseif T == 2 then
                surface.SetDrawColor(120, 205, 90, 240)
                MapPoly[1].x = X; MapPoly[1].y = Y - S
                MapPoly[2].x = X - S; MapPoly[2].y = Y + S
                MapPoly[3].x = X + S; MapPoly[3].y = Y + S
                surface.DrawPoly(MapPoly)
            elseif T == 3 then
                surface.SetDrawColor(90, 165, 255, 240)
                MapQuad[1].x = X; MapQuad[1].y = Y - S
                MapQuad[2].x = X + S; MapQuad[2].y = Y
                MapQuad[3].x = X; MapQuad[3].y = Y + S
                MapQuad[4].x = X - S; MapQuad[4].y = Y
                surface.DrawPoly(MapQuad)
            elseif T == 4 then
                surface.SetDrawColor(255, 60, 50, 245)
                surface.DrawRect(X - S, Y - S, S * 2, S * 2)
            elseif T == 5 then
                surface.SetDrawColor(20, 20, 25, 245)
                MapLine(X - S, Y - S, X + S, Y + S)
                MapLine(X - S, Y + S, X + S, Y - S)
            elseif T == 6 then
                surface.SetDrawColor(255, 45, 55, 245)
                local px, py = X + S, Y
                for k = 1, 6 do
                    local A = k * math.pi / 3
                    local nx, ny = X + math.cos(A) * S, Y + math.sin(A) * S
                    MapLine(px, py, nx, ny)
                    px, py = nx, ny
                end
            elseif T == 11 then
                -- ШИПЫ (ENT_SPIKES). БЫЛО: плоский серый треугольник
                -- (160,165,175,235) поверх тёмно-серого фона круга миникарты
                -- (14,15,22,235) - визуально неотличим от артефакта или от
                -- битой текстуры, поэтому и читался как «серый треугольник».
                -- СТАЛО: тёмная подложка + три явных шипа предупреждающего
                -- стального цвета, символ однозначно читается как шипы.
                surface.SetDrawColor(10, 12, 16, 235)
                MapPoly[1].x = X; MapPoly[1].y = Y - S - 1
                MapPoly[2].x = X - S - 1; MapPoly[2].y = Y + S + 1
                MapPoly[3].x = X + S + 1; MapPoly[3].y = Y + S + 1
                surface.DrawPoly(MapPoly)
                surface.SetDrawColor(205, 228, 255, 245)
                for k = -1, 1 do
                    local KX = X + k * (S * 0.72)
                    MapPoly[1].x = KX; MapPoly[1].y = Y - S
                    MapPoly[2].x = KX - 2; MapPoly[2].y = Y + S
                    MapPoly[3].x = KX + 2; MapPoly[3].y = Y + S
                    surface.DrawPoly(MapPoly)
                end
            elseif T == 12 then
                surface.SetDrawColor(235, 235, 240, 235)
                surface.DrawRect(X - S, Y - S, S * 2, S * 2)
            elseif T == 13 then
                surface.SetDrawColor(205, 170, 120, 240)
                MapPoly[1].x = X; MapPoly[1].y = Y - S
                MapPoly[2].x = X - S; MapPoly[2].y = Y + S
                MapPoly[3].x = X + S; MapPoly[3].y = Y + S
                surface.DrawPoly(MapPoly)
            elseif T == 14 then
                surface.SetDrawColor(255, 70, 70, 245)
                MapPoly[1].x = X - S; MapPoly[1].y = Y - S
                MapPoly[2].x = X + S; MapPoly[2].y = Y - S
                MapPoly[3].x = X; MapPoly[3].y = Y + S
                surface.DrawPoly(MapPoly)
            elseif T == 15 then
                -- таблетка: бело-красная капсула
                surface.SetDrawColor(235, 235, 240, 240)
                MapCircle(X, Y, S)
                surface.SetDrawColor(220, 60, 70, 240)
                surface.DrawRect(X, Y - 2, S, 4)
            elseif T == 16 then
                -- существо сброса: зелёное кольцо с точкой
                surface.SetDrawColor(120, 255, 170, 245)
                MapCircle(X, Y, S)
                surface.DrawRect(X - 1, Y - 1, 3, 3)
            elseif T == 17 then
                -- фаза: бирюзовый треугольник
                surface.SetDrawColor(140, 255, 220, 245)
                MapPoly[1].x = X; MapPoly[1].y = Y - S
                MapPoly[2].x = X - S; MapPoly[2].y = Y + S
                MapPoly[3].x = X + S; MapPoly[3].y = Y + S
                surface.DrawPoly(MapPoly)
            elseif T == 18 then
                -- глючная таблетка: пурпурный ромб
                surface.SetDrawColor(255, 80, 220, 245)
                MapQuad[1].x = X; MapQuad[1].y = Y - S
                MapQuad[2].x = X + S; MapQuad[2].y = Y
                MapQuad[3].x = X; MapQuad[3].y = Y + S
                MapQuad[4].x = X - S; MapQuad[4].y = Y
                surface.DrawPoly(MapQuad)
            elseif T == 20 then
                -- WITHER / УВЯДАНИЕ: всегда видимый большой чёрный крутящийся квадрат
                local R = S * 2.0
                local A = RealTime() * 1.7
                local C, Sn = math.cos(A), math.sin(A)
                surface.SetDrawColor(0, 0, 0, 255)
                MapQuad[1].x = X + (-R) * C - (-R) * Sn; MapQuad[1].y = Y + (-R) * Sn + (-R) * C
                MapQuad[2].x = X + ( R) * C - (-R) * Sn; MapQuad[2].y = Y + ( R) * Sn + (-R) * C
                MapQuad[3].x = X + ( R) * C - ( R) * Sn; MapQuad[3].y = Y + ( R) * Sn + ( R) * C
                MapQuad[4].x = X + (-R) * C - ( R) * Sn; MapQuad[4].y = Y + (-R) * Sn + ( R) * C
                surface.DrawPoly(MapQuad)
            elseif T == 7 then
                -- ТВ (ENT_TV): корпус + светящийся экран (раньше падал в
                -- общий серый фолбэк и выглядел как артефакт)
                surface.SetDrawColor(120, 125, 135, 235)
                surface.DrawRect(X - S, Y - S * 0.7, S * 2, S * 1.4)
                surface.SetDrawColor(120, 190, 255, 235)
                surface.DrawRect(X - S + 2, Y - S * 0.7 + 2, S * 2 - 4, S * 1.4 - 4)
            elseif T == 8 then
                -- стул (ENT_CHAIR): коричневый ромб
                surface.SetDrawColor(176, 132, 88, 240)
                MapQuad[1].x = X; MapQuad[1].y = Y - S
                MapQuad[2].x = X + S; MapQuad[2].y = Y
                MapQuad[3].x = X; MapQuad[3].y = Y + S
                MapQuad[4].x = X - S; MapQuad[4].y = Y
                surface.DrawPoly(MapQuad)
            elseif T == 9 then
                -- лампа (ENT_LAMP): жёлтый круг + лучи
                surface.SetDrawColor(255, 214, 110, 245)
                MapCircle(X, Y, S * 0.7)
                surface.SetDrawColor(255, 236, 170, 165)
                MapLine(X - S - 2, Y, X + S + 2, Y)
                MapLine(X, Y - S - 2, X, Y + S + 2)
            elseif T == 10 then
                -- ящик / bombbox (ENT_BOX): песочный квадрат с крестом
                surface.SetDrawColor(196, 164, 110, 240)
                surface.DrawRect(X - S, Y - S, S * 2, S * 2)
                surface.SetDrawColor(90, 70, 45, 220)
                MapLine(X - S, Y - S, X + S, Y + S)
                MapLine(X - S, Y + S, X + S, Y - S)
            else
                -- НЕИЗВЕСТНЫЙ тип: намеренно кричащий маркер (пурпур +
                -- жёлтая обводка). Пропуск в таблице символов теперь видно
                -- сразу, он больше не маскируется под «серый квадрат».
                surface.SetDrawColor(255, 60, 255, 245)
                surface.DrawRect(X - 3, Y - 3, 6, 6)
                surface.SetDrawColor(255, 235, 80, 245)
                surface.DrawOutlinedRect(X - 4, Y - 4, 8, 8, 1)
            end
        end

        -- ======================================================================
        -- ПОРТАЛЫ НА КАРТЕ: ОДНА функция на миникарту и полную карту.
        -- Тело перенесено ДОСЛОВНО из DrawMinimap: обёртка создаёт локальные
        -- алиасы M / ToMap / MapLine / R / CXc / CYc / Now, поэтому ни одна
        -- ветка не правилась и поведение сохранено 1:1 (радужные порталы,
        -- линия связи к текущему адресату, выносные маркеры за край круга).
        --   ClipR/ClipCX/ClipCY - обрезка по кругу миникарты; для полной карты
        --   передаётся огромный радиус, и ветка «за краем» просто не срабатывает.
        -- ======================================================================
        GMM.Maze.__MapPOpts = {}
        GMM.Maze.DrawMapPortals = function(Opts)
            local M      = Opts.M
            local ToMap  = Opts.ToMap
            local R      = Opts.ClipR or 1e+09
            local CXc    = Opts.ClipCX or 0
            local CYc    = Opts.ClipCY or 0
            local Now    = Opts.Now or RealTime()
            local LW     = Opts.LineW or 1
            local function MapLine(x1, y1, x2, y2) GMM.Maze.MapLineW(x1, y1, x2, y2, LW) end
            -- порталы: пройденные, ВСЕГДА видны (за краем - выносной маркер)
            local ClampEdge = function(Ox, Oy)
                local D = math.sqrt(Ox * Ox + Oy * Oy)
                if D < 1 then return CXc, CYc end
                local K = (R - 5) / D
                return CXc + Ox * K, CYc + Oy * K
            end
            local DrawFace = function(cx, cy, dir, Col)
                local Xw = cx * CellSize
                local Yw = cy * CellSize
                local Mcx, Mcy, Ox, Oy = ToMap(Xw + CellSize * 0.5, Yw + CellSize * 0.5)
                surface.SetDrawColor(Col[1], Col[2], Col[3], 235)
                if Ox * Ox + Oy * Oy <= R * R then
                    local Ax1, Ay1 = ToMap(Xw, Yw)
                    local Bx1, By1 = ToMap(Xw + CellSize, Yw)
                    local Cx1, Cy1 = ToMap(Xw + CellSize, Yw + CellSize)
                    local Dx1, Dy1 = ToMap(Xw, Yw + CellSize)
                    if dir == WALL_N then MapLine(Ax1, Ay1, Bx1, By1)
                    elseif dir == WALL_E then MapLine(Bx1, By1, Cx1, Cy1)
                    elseif dir == WALL_S then MapLine(Dx1, Dy1, Cx1, Cy1)
                    else MapLine(Ax1, Ay1, Dx1, Dy1) end
                else
                    local Ex, Ey = ClampEdge(Ox, Oy)
                    surface.DrawRect(Ex - 2, Ey - 2, 5, 5)
                end
            end
            for i = 1, #M.Links do
                local L = M.Links[i]
                if L and not L.Boundary and UsedLinks[i] then
                    local Col
                    if L.Rainbow then
                        -- радужный: всегда виден, переливается всеми цветами
                        local H = (Now * 2 + i) % 6
                        local Xc = 1 - math.abs(H % 2 - 1)
                        local rr, gg, bb
                        if H < 1 then rr, gg, bb = 1, Xc, 0
                        elseif H < 2 then rr, gg, bb = Xc, 1, 0
                        elseif H < 3 then rr, gg, bb = 0, 1, Xc
                        elseif H < 4 then rr, gg, bb = 0, Xc, 1
                        elseif H < 5 then rr, gg, bb = Xc, 0, 1
                        else rr, gg, bb = 1, 0, Xc end
                        Col = { rr * 255, gg * 255, bb * 255 }
                    else
                        Col = GMM.Maze.PortalColors[((i - 1) % #GMM.Maze.PortalColors) + 1]
                    end
                    DrawFace(L.x1, L.y1, L.dir1, Col)
                    DrawFace(L.x2, L.y2, L.dir2, Col)
                    -- линия связи: у радужного ведёт к ТЕКУЩЕМУ адресату
                    local Tx, Ty = L.x2, L.y2
                    if L.Rainbow then
                        local DL = M.Links[L.DestIdx or 0]
                        if DL then
                            if (L.DestSide or 0) == 0 then Tx, Ty = DL.x1, DL.y1
                            else Tx, Ty = DL.x2, DL.y2 end
                        end
                    end
                    local AX, AY, AOx, AOy = ToMap((L.x1 + 0.5) * CellSize, (L.y1 + 0.5) * CellSize)
                    local BX, BY, BOx, BOy = ToMap((Tx + 0.5) * CellSize, (Ty + 0.5) * CellSize)
                    local ax, ay, bx, by
                    if AOx * AOx + AOy * AOy <= R * R then ax, ay = AX, AY else ax, ay = ClampEdge(AOx, AOy) end
                    if BOx * BOx + BOy * BOy <= R * R then bx, by = BX, BY else bx, by = ClampEdge(BOx, BOy) end
                    surface.SetDrawColor(Col[1], Col[2], Col[3], 75)
                    MapLine(ax, ay, bx, by)
                end
            end
        end

        GMM.Maze.DrawMapCells = function(Opts)
            local M        = Opts.M
            local ToMap    = Opts.ToMap
            local Explored = Opts.Explored
            local Reveal   = Opts.RevealAll == true
            local ClipR    = Opts.ClipR
            local LW       = Opts.LineW or 1
            local Q        = GMM.Maze.__MQ
            local CellRad  = Opts.CellRad
            local Win      = CellRad ~= nil and Opts.CenterCX ~= nil and Opts.CenterCY ~= nil and M.W > CellRad * 2 + 1
            if Win then
                CellRad = math.floor(CellRad)
            else
                CellRad = 0
            end
            local RowCount = Win and (CellRad * 2 + 1) or M.H
            local ColCount = Win and (CellRad * 2 + 1) or M.W
            local CellList = Opts.CellList
            local UseList = (CellList ~= nil) and not Win and not Reveal
            if UseList then
                RowCount = 1
                ColCount = #CellList
            end

            -- линия как квад заданной полутолщины (тот же приём, что у миникарты:
            -- 1px линии на карте не читаются, поэтому линия = квад шириной 2*LW)
            local function Line(x1, y1, x2, y2)
                local dx, dy = x2 - x1, y2 - y1
                local Len = math.sqrt(dx * dx + dy * dy)
                if Len < 0.001 then return end
                local nx, ny = -dy / Len * LW, dx / Len * LW
                Q[1].x = x1 + nx Q[1].y = y1 + ny
                Q[2].x = x2 + nx Q[2].y = y2 + ny
                Q[3].x = x2 - nx Q[3].y = y2 - ny
                Q[4].x = x1 - nx Q[4].y = y1 - ny
                surface.DrawPoly(Q)
            end

            local ClipR2 = (ClipR ~= nil) and (ClipR * ClipR) or nil
            local FA     = M.FlickerAt
            local CellsDrawn = 0

            for yi = 1, RowCount do
                local y = yi
                local ERow = nil
                if not UseList then
                    if Win then y = ((Opts.CenterCY + yi - 1 - CellRad) % M.H + M.H) % M.H + 1 end
                    ERow = Explored and Explored[y] or nil
                end
                for xi = 1, ColCount do
                    local x = xi
                    local CellOn
                    if UseList then
                        local Index = CellList[xi]
                        y = math.floor(Index / M.W) + 1
                        x = Index % M.W + 1
                        CellOn = true
                    else
                        if Win then x = ((Opts.CenterCX + xi - 1 - CellRad) % M.W + M.W) % M.W + 1 end
                        CellOn = Reveal or (ERow ~= nil and (ERow[x] or 0) > 0)
                    end
                    if CellOn then
                        local Xw = (x - 1) * CellSize
                        local Yw = (y - 1) * CellSize
                        local MXc, MYc, Ox, Oy = ToMap(Xw + CellSize * 0.5, Yw + CellSize * 0.5)
                        if ClipR2 == nil or (Ox * Ox + Oy * Oy < ClipR2) then
                            CellsDrawn = CellsDrawn + 1
                            local Ax, Ay = ToMap(Xw, Yw)
                            local Bx, By = ToMap(Xw + CellSize, Yw)
                            local Cx, Cy = ToMap(Xw + CellSize, Yw + CellSize)
                            local Dx, Dy = ToMap(Xw, Yw + CellSize)
                            Q[1].x = Ax Q[1].y = Ay
                            Q[2].x = Bx Q[2].y = By
                            Q[3].x = Cx Q[3].y = Cy
                            Q[4].x = Dx Q[4].y = Dy
                            -- шахматный фон как на полу: паритет тот же, что у
                            -- рейкаста (Sq = 1.0 -> «светлая» плитка). У гигантского
                            -- лабиринта палитра своя: ярко-красная + тёмно-серая.
                            if M.Super == true then
                                if ((x - 1) + (y - 1)) % 2 == 0 then
                                    surface.SetDrawColor(214, 34, 38, 235)
                                else
                                    surface.SetDrawColor(112, 14, 18, 235)
                                end
                            elseif M.Big == true then
                                if ((x - 1) + (y - 1)) % 2 == 0 then
                                    surface.SetDrawColor(206, 44, 48, 235)
                                else
                                    surface.SetDrawColor(88, 90, 100, 235)
                                end
                            elseif ((x - 1) + (y - 1)) % 2 == 0 then
                                surface.SetDrawColor(66, 72, 98, 225)
                            else
                                surface.SetDrawColor(34, 38, 54, 225)
                            end
                            surface.DrawPoly(Q)

                            -- все 4 стены клетки рисуем в НЕЙ (иначе кажется, что проход).
                            -- Мерцающие ворота - уникальным цветом по ТЕКУЩЕМУ состоянию
                            -- (F.Solid ставит UpdateFlicker тем же расписанием, что и стены):
                            --   закрыты -> янтарный, открыты -> зелёный
                            local B = M.Cells[y][x]
                            local KX, KY = x - 1, y - 1
                            local FN = FA and FA[LinkKey(KX, KY, WALL_N)] or nil
                            local FE = FA and FA[LinkKey(KX, KY, WALL_E)] or nil
                            local FS = FA and FA[LinkKey(KX, KY, WALL_S)] or nil
                            local FW = FA and FA[LinkKey(KX, KY, WALL_W)] or nil

                            if bit.band(B, WALL_N) ~= 0 then
                                if FN == nil then surface.SetDrawColor(150, 160, 195, 210)
                                elseif FN.Solid == false then surface.SetDrawColor(110, 255, 150, 245)
                                else surface.SetDrawColor(255, 176, 60, 245) end
                                Line(Ax, Ay, Bx, By)
                            end
                            if bit.band(B, WALL_E) ~= 0 then
                                if FE == nil then surface.SetDrawColor(150, 160, 195, 210)
                                elseif FE.Solid == false then surface.SetDrawColor(110, 255, 150, 245)
                                else surface.SetDrawColor(255, 176, 60, 245) end
                                Line(Bx, By, Cx, Cy)
                            end
                            if bit.band(B, WALL_S) ~= 0 then
                                if FS == nil then surface.SetDrawColor(150, 160, 195, 210)
                                elseif FS.Solid == false then surface.SetDrawColor(110, 255, 150, 245)
                                else surface.SetDrawColor(255, 176, 60, 245) end
                                Line(Dx, Dy, Cx, Cy)
                            end
                            if bit.band(B, WALL_W) ~= 0 then
                                if FW == nil then surface.SetDrawColor(150, 160, 195, 210)
                                elseif FW.Solid == false then surface.SetDrawColor(110, 255, 150, 245)
                                else surface.SetDrawColor(255, 176, 60, 245) end
                                Line(Ax, Ay, Dx, Dy)
                            end

                            -- граница тора: бирюзовый (отличается от стен и от ворот)
                            surface.SetDrawColor(70, 225, 210, 240)
                            if x == 1 then Line(Ax, Ay, Dx, Dy) end
                            if x == M.W then Line(Bx, By, Cx, Cy) end
                            if y == 1 then Line(Ax, Ay, Bx, By) end
                            if y == M.H then Line(Dx, Dy, Cx, Cy) end
                        end
                    end
                end
            end

            return CellsDrawn
        end

        local DrawMinimap = function(Now)
            local M = GMM.Maze.Current
            if not M or not Explored[1] then return end

            -- страховка на уровне самой миникарты: MapPoly/MapQuad рисуются
            -- БЕЗ текстуры, поэтому белый материал ставим прямо здесь (фикс
            -- «серого треугольника» - это веер MapPoly текстурой чужого спрайта)
            GMM.Maze.ResetSurfaceState()

            -- все линии миникарты на 1px толще: линия = квад шириной 2px
            local MapLine = function(x1, y1, x2, y2)
                local dx, dy = x2 - x1, y2 - y1
                local Len = math.sqrt(dx * dx + dy * dy)
                if Len < 0.001 then return end
                local nx, ny = -dy / Len, dx / Len
                MapQuad[1].x = x1 + nx MapQuad[1].y = y1 + ny
                MapQuad[2].x = x2 + nx MapQuad[2].y = y2 + ny
                MapQuad[3].x = x2 - nx MapQuad[3].y = y2 - ny
                MapQuad[4].x = x1 - nx MapQuad[4].y = y1 - ny
                surface.DrawPoly(MapQuad)
            end
            local MapCircle = function(cx, cy, r)
                for i = 1, CircleSteps do
                    MapLine(cx + CircleCos[i] * r, cy + CircleSin[i] * r, cx + CircleCos[i + 1] * r, cy + CircleSin[i + 1] * r)
                end
            end

            local R      = 132                      -- радиус круга (интерфейс x1.5)
            local Scale  = 9 / CellSize             -- мировые юниты -> пиксели (x1.5)
            local HeaderH = 20
            local PanelW = R * 2 + 20
            local PanelH = R * 2 + 20 + HeaderH
            local X0 = ScreenW - PanelW - 18
            local Y0 = ScreenH - PanelH - 18
            local CXc = X0 + PanelW * 0.5
            local CYc = Y0 + HeaderH + 10 + R

            -- процент изучения
            local ExploredCount = GMM.Maze.ExploredCount or 0
            local TotalCells = M.W * M.H
            local Pct = math.floor(ExploredCount / TotalCells * 100)

            -- САМОДИАГНОСТИКА МИНИКАРТЫ (включается командой gmm_maze_huddebug):
            -- печатаем факт вызова и реальную геометрию панели. Если X0/Y0 вне
            -- экрана или ExploredCount = 0 - миникарта не «сломалась», ей просто
            -- нечего/негде рисовать. Печатаем каждый 20-й кадр, чтобы не залить
            -- консоль, но и не замолчать навсегда.
            -- ==================================================================
            -- ПОЛНАЯ ОТЛАДКА МИНИКАРТЫ (включается: gmm_maze_huddebug)
            -- ==================================================================
            -- Отвечает на вопрос «данные не пришли» или «данные есть, но не
            -- рисуются» БЕЗ догадок: считает всё то же самое, что и боевой код,
            -- но read-only, и печатает промежуточные значения.
            -- ==================================================================
            if (GMM.Maze.HudDebugFrames or 0) > 0 then
                GMM.Maze.HudDebugFrames = GMM.Maze.HudDebugFrames - 1
                if GMM.Maze.HudDebugFrames % 30 == 0 then
                    -- CosY/SinY/SpanX/SpanY объявлены в DrawMinimap НИЖЕ этого блока,
                    -- поэтому здесь свои копии: иначе они резолвятся как nil-глобалы
                    -- и арифметика на них роняет весь DrawMinimap.
                    local DCosY  = math.cos(ViewYawRad)
                    local DSinY  = math.sin(ViewYawRad)
                    local DSpanX = M.W * CellSize
                    local DSpanY = M.H * CellSize
                    local St2 = GMM.Maze.__SurfReset

                    -- 1. сколько строк в Explored и сколько ячеек открыто
                    local DRows = 0
                    for _ in pairs(Explored) do DRows = DRows + 1 end

                    -- 2. моя клетка и её значение (именно её Explored>0 gating'ует всё)
                    local DMyX = math.floor(ViewX / CellSize)
                    local DMyY = math.floor(ViewY / CellSize)
                    DMyX = ((DMyX % M.W) + M.W) % M.W
                    DMyY = ((DMyY % M.H) + M.H) % M.H
                    local DMyVal = -1
                    if Explored[DMyY + 1] then DMyVal = Explored[DMyY + 1][DMyX + 1] or -2 end

                    -- 3. симуляция цикла ячеек: сколько пройдёт Explored и радиус
                    local DPassExpl, DPassRad, DCells = 0, 0, 0
                    for Dy = 1, M.H do
                        local DRow = Explored[Dy]
                        for Dx = 1, M.W do
                            if DRow and DRow[Dx] and DRow[Dx] > 0 then
                                DPassExpl = DPassExpl + 1
                                local DWx = (Dx - 1) * CellSize + CellSize * 0.5
                                local DWy = (Dy - 1) * CellSize + CellSize * 0.5
                                local Ddx = DWx - ViewX
                                local Ddy = DWy - ViewY
                                Ddx = Ddx - DSpanX * math.Round(Ddx / DSpanX)
                                Ddy = Ddy - DSpanY * math.Round(Ddy / DSpanY)
                                local Dsx = (Ddx * DSinY - Ddy * DCosY) * Scale
                                local Dsy = -(Ddx * DCosY + Ddy * DSinY) * Scale
                                if Dsx * Dsx + Dsy * Dsy < (R - 3) * (R - 3) then
                                    DPassRad = DPassRad + 1
                                end
                            end
                        end
                    end
                    DCells = M.W * M.H

                    -- 4. порталы / сущности / детали / ворота
                    local DUsed = 0
                    for i = 1, #M.Links do
                        if M.Links[i] and not M.Links[i].Boundary and UsedLinks[i] then DUsed = DUsed + 1 end
                    end
                    local DEnts = 0
                    for _ in pairs(RemoteEnts) do DEnts = DEnts + 1 end

                    print("[GMM] [MAP] ======== MINIMAP SNAPSHOT ========")
                    print(string.format("[GMM] [MAP] 1 GEOMETRY: SCREEN=%dx%d PANEL X0=%.0f Y0=%.0f W=%.0f H=%.0f CENTER=%.1f,%.1f R=%.0f SCALE=%.4f CELLSIZE=%d",
                            ScreenW, ScreenH, X0, Y0, PanelW, PanelH, CXc, CYc, R, Scale, CellSize))
                    print(string.format("[GMM] [MAP] 2 VIEW: VIEWX=%.0f VIEWY=%.0f YAWRAD=%.3f M.W=%d M.H=%d DSPANX=%.0f DSPANY=%.0f",
                            ViewX, ViewY, ViewYawRad, M.W, M.H, DSpanX, DSpanY))
                    print(string.format("[GMM] [MAP] 3 EXPLORED: ROWS=%d (NEEDED %d), CELLS>0=%d OF %d (%.1f%%), MY CELL=(%d,%d) VALUE=%s",
                            DRows, M.H, DPassExpl, DCells, Pct, DMyX, DMyY, tostring(DMyVal)))
                    print(string.format("[GMM] [MAP] 4 CELL LOOP: EXPLORED>0=%d, RADIUS PASS=%d (DRAWPOLY MUST RUN %d TIMES + WALLS)",
                            DPassExpl, DPassRad, DPassRad))
                    print(string.format("[GMM] [MAP] 5 OBJECTS: LINKS USED=%d OF %d, ENTITIES=%d, PARTS LEFT=%d, GATE EXPLORED=%s",
                            DUsed, #M.Links, DEnts,
                            (function() local N = 0 for i = 1, #M.Parts do if not PartsTaken[i] then N = N + 1 end end return N end)(),
                            tostring(Explored[math.floor(M.Gate.Y / CellSize) + 1] ~= nil
                                    and Explored[math.floor(M.Gate.Y / CellSize) + 1][math.floor(M.Gate.X / CellSize) + 1] > 0)))
                    print(string.format("[GMM] [MAP] 6 RENDER STATE: RESET=%s RESETDISABLED=%s CURRENT=%s ACTIVE=%s",
                            tostring(St2 ~= nil and St2.Mode or "NOT CALLED"),
                            tostring(GMM.Maze.ResetDisabled == true),
                            tostring(GMM.Maze.Current ~= nil), tostring(GMM.Maze.Active)))

                    -- 7. ВЕРДИКТ: где именно рвётся цепочка
                    if X0 < 0 or Y0 < 0 or X0 + PanelW > ScreenW or Y0 + PanelH > ScreenH then
                        print("[GMM] [MAP] VERDICT: PANEL OUTSIDE SCREEN - CHECK SCREENW/SCREENH")
                    elseif DRows < M.H then
                        print("[GMM] [MAP] VERDICT: EXPLORED ROWS < M.H - TABLE NOT FULLY INITIALIZED")
                    elseif DPassExpl == 0 then
                        print("[GMM] [MAP] VERDICT: ZERO EXPLORED CELLS - MINIMAP HAS NOTHING TO DRAW. "
                                .. "ISSUE IS NOT RENDERING BUT EXPLORED FILLING (GMM.MAZE.UPDATE / NET GMM_MAZE_PART / SERVER BROADCAST). "
                                .. "ENTITY MARKERS REMAIN VISIBLE BECAUSE THEY DO NOT CHECK EXPLORED.")
                    elseif DPassRad == 0 then
                        print("[GMM] [MAP] VERDICT: CELLS EXPLORED BUT NONE PASS RADIUS TEST - SCALE/R/TOMAP PROJECTION")
                    else
                        print("[GMM] [MAP] VERDICT: DATA EXISTS AND CELLS PASS RADIUS TEST (" .. DPassRad .. " CELLS) - DRAWPOLY IS CALLED, "
                                .. "SO THE ISSUE IS RENDER STATE. CHECK gmm_maze_resetmat 0 (DISABLE MATERIAL RESET) "
                                .. "AND LINE 6 ABOVE (RESET=DRAW.NOTEXTURE).")
                    end
                end
            end

            -- ==================================================================
            -- ВИЗУАЛЬНЫЙ ТЕСТ МИНИКАРТЫ (только в режиме gmm_maze_huddebug)
            -- ==================================================================
            -- Отладка выше доказала: данные есть, 40 клеток проходят радиус-тест,
            -- ошибок проходов нет, DrawPoly вызывается. Значит гадать дальше
            -- бессмысленно - нужно посмотреть, КАКОЙ ПРИМИТИВ вообще достигает
            -- экрана в этой области. Рисуем три заведомо ярких фигуры разными
            -- примитивами в фиксированных точках панели:
            --   A маджента-квадрат  (surface.DrawRect)   - левый верх панели
            --   B зелёный треугольник (surface.DrawPoly) - центр панели
            --   C циан-диагональ     (surface.DrawLine)  - через всю панель
            -- ЧИТАЕТСЯ ОДНОЗНАЧНО:
            --   видны ВСЕ  -> конвейер 2D жив, значит ячейки/стены либо рисуются
            --                 своим (тёмным) цветом впустую, либо их ПЕРЕКРЫВАЕТ
            --                 что-то после DrawMinimap (радар/оверлеи);
            --   A есть, B нет -> сломан именно DrawPoly (материал/вершины);
            --   ничего нет   -> вся область миникарты перекрыта или 2D-состояние
            --                   убито до DrawMinimap (тогда gmm_maze_resetmat 0/1).
            -- ==================================================================
            if (GMM.Maze.HudDebugFrames or 0) > 0 then
                GMM.Maze.ResetSurfaceState()

                surface.SetDrawColor(255, 0, 255, 255)
                surface.DrawRect(X0 + 6, Y0 + 26, 40, 40)

                MapPoly[1].x = CXc; MapPoly[1].y = CYc - 34
                MapPoly[2].x = CXc - 34; MapPoly[2].y = CYc + 24
                MapPoly[3].x = CXc + 34; MapPoly[3].y = CYc + 24
                surface.SetDrawColor(0, 255, 0, 255)
                surface.DrawPoly(MapPoly)

                surface.SetDrawColor(0, 255, 255, 255)
                surface.DrawLine(X0, Y0, X0 + PanelW, Y0 + PanelH)
                surface.DrawLine(X0 + PanelW, Y0, X0, Y0 + PanelH)

                if (GMM.Maze.HudDebugFrames or 0) > 115 then print(string.format("[GMM] [MAP] 7 TEST (LEGACY INVALID: COVERED BY PANEL AND FAN) A=%.0f,%.0f B=%.0f,%.0f",
                        X0 + 6, Y0 + 26, CXc, CYc)) end

                GMM.Maze.ResetSurfaceState()
            end

            surface.SetDrawColor(5, 5, 8, 205)
            surface.DrawRect(X0, Y0, PanelW, PanelH)
            surface.SetDrawColor(120, 130, 160, 120)
            surface.DrawOutlinedRect(X0, Y0, PanelW, PanelH, 2)
            -- подсказка НАД панелью миникарты: полная карта по клавише M
            draw.SimpleText("[M] КАРТА", "GMM_Maze_SeedSub", X0 + PanelW * 0.5, Y0 - 6,
                    Color(200, 205, 220, 175), TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
            -- draw.SimpleText привязал атлас шрифта: возвращаем белую текстуру,
            -- иначе следующий за ним DrawPoly (веер круга) рисуется глифами
            GMM.Maze.ResetSurfaceState()
            draw.SimpleText("ИЗУЧЕНО " .. Pct .. "%", "GMM_Maze_SeedSub", X0 + 10, Y0 + 3, Color(190, 195, 210, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

            -- ================================================================
            -- ГЛАВНЫЙ ФИКС МИНИКАРТЫ.
            -- draw.SimpleText ВНУТРИ привязывает к поверхности МАТЕРИАЛ ШРИФТА
            -- (атлас глифов). После этого любой surface.DrawPoly / DrawRect /
            -- DrawLine рисует НЕ цветом, а куском атласа шрифта. Именно поэтому:
            --   * панель и её рамка видны (они нарисованы ДО текста);
            --   * маркеры сущностей видны (они нарисованы ПОСЛЕ сброса материала);
            --   * а веер круга, ячейки, стены, граница тора, пройденные порталы,
            --     Ворота, детали и СТРЕЛКА ИГРОКА - всё, что идёт между ними, -
            --     не видны: они рисовались атласом шрифта тёмным цветом поверх
            --     тёмного фона, то есть фактически пустотой и без ошибок.
            -- Возвращаем белую текстуру сразу после текста.
            -- ================================================================
            GMM.Maze.ResetSurfaceState()

            -- фон круга (треугольный веер)
            surface.SetDrawColor(14, 15, 22, 235)
            for i = 1, CircleSteps do
                MapPoly[1].x = CXc
                MapPoly[1].y = CYc
                MapPoly[2].x = CXc + CircleCos[i] * R
                MapPoly[2].y = CYc + CircleSin[i] * R
                MapPoly[3].x = CXc + CircleCos[i + 1] * R
                MapPoly[3].y = CYc + CircleSin[i + 1] * R
                surface.DrawPoly(MapPoly)
            end
            surface.SetDrawColor(120, 130, 160, 140)
            MapCircle(CXc, CYc, R)

            -- поворот мира: направление взгляда игрока -> вверх экрана
            local CosY = math.cos(ViewYawRad)
            local SinY = math.sin(ViewYawRad)
            local SpanX = M.W * CellSize
            local SpanY = M.H * CellSize

            -- мировая точка -> пиксели карты (с ближайшим образом тора)
            local ToMap = function(WX, WY)
                local dx = WX - ViewX
                local dy = WY - ViewY
                dx = dx - SpanX * math.Round(dx / SpanX)
                dy = dy - SpanY * math.Round(dy / SpanY)
                local sx = dx * SinY - dy * CosY
                local sy = -(dx * CosY + dy * SinY)
                return CXc + sx * Scale, CYc + sy * Scale, sx * Scale, sy * Scale
            end

            -- ячейки, стены, мерцающие ворота и граница тора рисуются ОБЩЕЙ
            -- функцией GMM.Maze.DrawMapCells - той же самой, что и полная карта
            -- по клавише M. Опции кладём в переиспользуемую таблицу-поле, чтобы
            -- не alloc'ировать новую каждый кадр и не заводить local.
            GMM.Maze.__MapOpts.M        = M
            GMM.Maze.__MapOpts.ToMap    = ToMap
            GMM.Maze.__MapOpts.Explored = Explored
            GMM.Maze.__MapOpts.RevealAll = false
            GMM.Maze.__MapOpts.ClipR    = R - 3
            GMM.Maze.__MapOpts.LineW    = 1
            GMM.Maze.__MapOpts.CenterCX = ((math.floor(ViewX / CellSize) % M.W) + M.W) % M.W
            GMM.Maze.__MapOpts.CenterCY = ((math.floor(ViewY / CellSize) % M.H) + M.H) % M.H
            GMM.Maze.__MapOpts.CellRad  = math.ceil(R / (CellSize * Scale)) + 2
            GMM.Maze.__MapOpts.CellList = nil
            GMM.Maze.DrawMapCells(GMM.Maze.__MapOpts)

            -- порталы рисуются ОБЩЕЙ функцией - той же, что и полная карта,
            -- поэтому вид одинаковый: цветные грани на стенах + линия связи
            GMM.Maze.__MapPOpts.M       = M
            GMM.Maze.__MapPOpts.ToMap   = ToMap
            GMM.Maze.__MapPOpts.ClipR   = R
            GMM.Maze.__MapPOpts.ClipCX  = CXc
            GMM.Maze.__MapPOpts.ClipCY  = CYc
            GMM.Maze.__MapPOpts.LineW   = 1
            GMM.Maze.__MapPOpts.Now     = Now
            GMM.Maze.DrawMapPortals(GMM.Maze.__MapPOpts)

            -- сущности на миникарте: свой цвет + форма символа, видно движение
            -- маркеры рисуются полигонами БЕЗ текстуры: перед циклом гарантируем
            -- белый материал (иначе любой спрайт из DrawScene даёт серый/текстурный
            -- треугольник вместо символа)
            GMM.Maze.ResetSurfaceState()
            for _, E in pairs(RemoteEnts) do
                local EX, EY, EOx, EOy = ToMap(E.X, E.Y)
                if E.Type == ENT_WITHER then
                    -- WITHER виден на миникарте ВСЕГДА: за пределами круга
                    -- прижимаем его маркер к краю, чтобы знать направление.
                    if EOx * EOx + EOy * EOy > R * R then
                        local D = math.sqrt(EOx * EOx + EOy * EOy)
                        if D > 0.001 then
                            local K = (R - 11) / D
                            EX, EY = CXc + EOx * K, CYc + EOy * K
                        end
                        GMM.Maze.DrawEntSymbol(E.Type, EX, EY, 1, 4)
                    else
                        GMM.Maze.DrawEntSymbol(E.Type, EX, EY, 1, 5)
                    end
                elseif EOx * EOx + EOy * EOy <= R * R then
                    GMM.Maze.DrawEntSymbol(E.Type, EX, EY, 1, 5)
                end
            end

            -- другие игроки (если их ячейка изучена)
            local Me = LocalPlayer()
            local AllSync = GMM.Maze.__PlayerSync or {}
            for _, Ply in ipairs(player.GetAll()) do
                if IsValid(Ply) and Ply ~= Me then
                    local Sync = AllSync[Ply:EntIndex()]
                    local Show = Ply:Alive()
                    if Sync ~= nil and Sync.Alive ~= nil then Show = Sync.Alive end
                    if Show then
                        local PP = Ply:GetPos()
                        local PXw = (Sync ~= nil and Sync.X) or PP.x
                        local PYw = (Sync ~= nil and Sync.Y) or PP.y
                        local CXi = math.floor(PXw / CellSize)
                        local CYi = math.floor(PYw / CellSize)
                        CXi = ((CXi % M.W) + M.W) % M.W
                        CYi = ((CYi % M.H) + M.H) % M.H
                        if Explored[CYi + 1] and Explored[CYi + 1][CXi + 1] > 0 then
                            local PXp, PYp, Ox, Oy = ToMap(PXw, PYw)
                            if Ox * Ox + Oy * Oy < R * R then
                                -- направление взгляда игрока в повёрнутой системе карты:
                                -- тот же SinY/CosY, что и в ToMap, поэтому метка
                                -- смотрит туда же, куда игрок в мире
                                local OA = math.rad((Sync ~= nil and Sync.Yaw) or Ply:EyeAngles().y)
                                local ODX = math.cos(OA)
                                local ODY = math.sin(OA)
                                local SVX = ODX * SinY - ODY * CosY
                                local SVY = -(ODX * CosY + ODY * SinY)
                                local L2 = math.sqrt(SVX * SVX + SVY * SVY)
                                if L2 < 0.001 then SVX, SVY, L2 = 1, 0, 1 end
                                SVX, SVY = SVX / L2, SVY / L2
                                local NXp, NYp = -SVY, SVX
                                MapPoly[1].x = PXp + SVX * 9;          MapPoly[1].y = PYp + SVY * 9
                                MapPoly[2].x = PXp - SVX * 5 + NXp * 5; MapPoly[2].y = PYp - SVY * 5 + NYp * 5
                                MapPoly[3].x = PXp - SVX * 5 - NXp * 5; MapPoly[3].y = PYp - SVY * 5 - NYp * 5
                                surface.SetDrawColor(25, 8, 10, 230)
                                surface.DrawPoly(MapPoly)
                                MapPoly[1].x = PXp + SVX * 7;          MapPoly[1].y = PYp + SVY * 7
                                MapPoly[2].x = PXp - SVX * 4 + NXp * 4; MapPoly[2].y = PYp - SVY * 4 + NYp * 4
                                MapPoly[3].x = PXp - SVX * 4 - NXp * 4; MapPoly[3].y = PYp - SVY * 4 - NYp * 4
                                local Tint = GMM.Maze.PlayerTint(Ply)
                                surface.SetDrawColor(Tint.r, Tint.g, Tint.b, 245)
                                surface.DrawPoly(MapPoly)
                            end
                        end
                    end
                end
            end

            -- Ворота: иконка ТОЛЬКО на изученной клетке (не видна заранее)
            local GCX = math.floor(M.Gate.X / CellSize)
            local GCY = math.floor(M.Gate.Y / CellSize)
            if Explored[GCY + 1] and Explored[GCY + 1][GCX + 1] > 0 then
                local GX, GY, GOx, GOy = ToMap(M.Gate.X, M.Gate.Y)
                if GOx * GOx + GOy * GOy <= R * R then
                    local Pl = GateActive and (0.5 + 0.5 * math.sin(Now * 3)) or 0.3
                    surface.SetDrawColor(255, 210, 120, 150 + 100 * Pl)
                    local GS = 6
                    MapQuad[1].x = GX; MapQuad[1].y = GY - GS
                    MapQuad[2].x = GX + GS; MapQuad[2].y = GY
                    MapQuad[3].x = GX; MapQuad[3].y = GY + GS
                    MapQuad[4].x = GX - GS; MapQuad[4].y = GY
                    surface.DrawPoly(MapQuad)
                end
            end
            -- артефакты: иконки ТОЛЬКО на изученной территории
            for i = 1, #M.Parts do
                if not PartsTaken[i] then
                    local P = M.Parts[i]
                    local PCX = math.floor(P.X / CellSize)
                    local PCY = math.floor(P.Y / CellSize)
                    if Explored[PCY + 1] and Explored[PCY + 1][PCX + 1] > 0 then
                        local PXp, PYp, POx, POy = ToMap(P.X, P.Y)
                        if POx * POx + POy * POy <= R * R then
                            local Pl = 0.5 + 0.5 * math.sin(Now * 2.5 + i)
                            surface.SetDrawColor(255, 230, 150, 160 + 80 * Pl)
                            surface.DrawRect(PXp - 2, PYp - 2, 5, 5)
                        end
                    end
                end
            end

            -- СПАВН: красный крест на карте - та же точка, что и в мире.
            -- Рисуется всегда, независимо от изучения: точка старта известна.
            local SpawnPt = M.Spawns and M.Spawns[1]
            if SpawnPt then
                local SpX, SpY, SpOx, SpOy = ToMap(SpawnPt[1], SpawnPt[2])
                if SpOx * SpOx + SpOy * SpOy <= R * R then
                    surface.SetDrawColor(12, 3, 4, 235)
                    MapLine(SpX - 8, SpY - 8, SpX + 8, SpY + 8)
                    MapLine(SpX - 8, SpY + 8, SpX + 8, SpY - 8)
                    surface.SetDrawColor(238, 32, 36, 250)
                    MapLine(SpX - 7, SpY - 7, SpX + 7, SpY + 7)
                    MapLine(SpX - 7, SpY + 7, SpX + 7, SpY - 7)
                    surface.SetDrawColor(255, 214, 214, 245)
                    surface.DrawRect(SpX - 1, SpY - 1, 3, 3)
                end
            end

            -- стрелка игрока: всегда в центре и смотрит вверх, цвет - цвет игрока
            MapPoly[1].x = CXc
            MapPoly[1].y = CYc - 7
            MapPoly[1].u = 0
            MapPoly[1].v = 0
            MapPoly[2].x = CXc - 5
            MapPoly[2].y = CYc + 5
            MapPoly[3].x = CXc + 5
            MapPoly[3].y = CYc + 5
            local MyTint = GMM.Maze.PlayerTint(Me)
            surface.SetDrawColor(MyTint.r, MyTint.g, MyTint.b, 245)
            surface.DrawPoly(MapPoly)

            -- ==================================================================
            -- РЕШАЮЩИЙ ТЕСТ (включается: gmm_maze_huddebug)
            -- ==================================================================
            -- Прошлый тест был НЕВАЛИДЕН: он рисовался ДО панели и веера круга,
            -- и они его закрашивали (панель alpha=205 -> 80% непрозрачности,
            -- веер alpha=235 -> 92%). Поэтому маджента выглядела пурпурной,
            -- циан - голубым, а зелёный треугольник не выжил вовсе.
            -- Этот тест рисуется В САМОМ КОНЦЕ DrawMinimap и ВНЕ панели
            -- (левая половина экрана), перекрыть его нечему.
            --   E - жёлтый квадрат 60x60  (surface.DrawRect)
            --   D - жёлтый треугольник 200x200 (surface.DrawPoly)
            -- ЧИТАЕТСЯ ОДНОЗНАЧНО:
            --   E виден, D НЕТ  -> surface.DrawPoly не работает вообще, миникарта
            --                      не при чём: ломается сам примитив;
            --   видны ОБА       -> DrawPoly работает, значит ячейки/стены/стрелка
            --                      рисуются, но их перекрывает то, что идёт после
            --                      DrawMinimap в DrawHUD (первый подозреваемый -
            --                      DrawRadar, он вызывается следующим);
            --   НЕ виден ни один -> убито всё 2D-состояние до DrawMinimap.
            -- ==================================================================
            if (GMM.Maze.HudDebugFrames or 0) > 0 then
                GMM.Maze.ResetSurfaceState()

                surface.SetDrawColor(255, 255, 0, 255)
                surface.DrawRect(300, 200, 60, 60)

                MapPoly[1].x = 400; MapPoly[1].y = 200
                MapPoly[2].x = 600; MapPoly[2].y = 200
                MapPoly[3].x = 500; MapPoly[3].y = 400
                surface.SetDrawColor(255, 255, 0, 255)
                surface.DrawPoly(MapPoly)

                surface.SetDrawColor(255, 255, 0, 255)
                surface.DrawRect(620, 200, 60, 60)
            end
        end

        -- ----------------------------------------------------------------------
        -- HUD испытания: здоровье, детали, подсказки, кровь, смерть, победа
        -- ----------------------------------------------------------------------
        local DrawHealthHUD = function(Now)
            local BW, BH = 190, 13
            local BX, BY = 24, ScreenH - 60
            draw.SimpleText("ЦЕЛОСТНОСТЬ", "GMM_Maze_SeedSub", BX, BY - 18, Color(190, 120, 120, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            GMM.Maze.ResetSurfaceState() -- draw.SimpleText выше привязал атлас шрифта: возвращаем белую текстуру, иначе полосы рисуются глифами
            surface.SetDrawColor(20, 5, 8, 210)
            surface.DrawRect(BX, BY, BW, BH)
            local Frac  = GMM.Maze.Health / 100
            local Flick = 1
            if Now < BleedUntil then Flick = 0.75 + 0.25 * math.sin(Now * 12) end
            surface.SetDrawColor(200 * Flick + 40, 30, 35, 230)
            surface.DrawRect(BX + 1, BY + 1, (BW - 2) * Frac, BH - 2)
            surface.SetDrawColor(170, 60, 70, 160)
            surface.DrawOutlinedRect(BX, BY, BW, BH, 1)

            -- ГЛЮЧНОСТЬ: ползунок рядом с целостностью, цвет плывёт с ростом,
            -- на высоких значениях дёргается
            local GX = BX + BW + 24
            local GF = GMM.Maze.Intensity
            draw.SimpleText("ГЛЮЧНОСТЬ", "GMM_Maze_SeedSub", GX, BY - 18, Color(150, 130, 190, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            GMM.Maze.ResetSurfaceState() -- draw.SimpleText выше привязал атлас шрифта: возвращаем белую текстуру, иначе полосы рисуются глифами
            surface.SetDrawColor(8, 5, 20, 210)
            surface.DrawRect(GX, BY, BW, BH)
            local Jit = 0
            if GF > 0.5 then Jit = math.random(-3, 3) * GF end
            -- полоса переливается случайными цветами
            local T = Now * 3
            local GR = 128 + 127 * math.sin(T)
            local GG = 128 + 127 * math.sin(T + 2.1)
            local GB = 128 + 127 * math.sin(T + 4.2)
            if math.random() < 0.12 then GR, GG, GB = math.random(255), math.random(255), math.random(255) end
            surface.SetDrawColor(GR, GG, GB, 230)
            surface.DrawRect(GX + 1, BY + 1, math.max(0, (BW - 2) * GF + Jit), BH - 2)
            surface.SetDrawColor(140, 100, 180, 160)
            surface.DrawOutlinedRect(GX, BY, BW, BH, 1)
            draw.SimpleText(math.floor(GF * 100) .. "%", "GMM_Maze_SeedSub", GX + BW + 8, BY - 1, Color(GR, GG, GB, 220), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        end

        local DrawPartsHUD = function(Now)
            local M = GMM.Maze.Current
            local Total = (M and M.Parts and #M.Parts) or 5
            local Taken = 0
            for i = 1, Total do
                if PartsTaken[i] then Taken = Taken + 1 end
            end
            draw.SimpleText("ДЕТАЛИ: " .. Taken .. "/" .. Total, "GMM_Maze_SeedSub", 24, 84, Color(215, 205, 150, 200), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            GMM.Maze.ResetSurfaceState() -- draw.SimpleText выше привязал атлас шрифта: возвращаем белую текстуру, иначе полосы рисуются глифами
            for i = 1, Total do
                local SX = 24 + (i - 1) * 16
                if PartsTaken[i] then
                    surface.SetDrawColor(240, 200, 110, 220)
                    surface.DrawRect(SX, 104, 10, 10)
                else
                    surface.SetDrawColor(60, 55, 45, 180)
                    surface.DrawRect(SX, 104, 10, 10)
                    surface.SetDrawColor(140, 130, 100, 120)
                    surface.DrawOutlinedRect(SX, 104, 10, 10, 1)
                end
            end
        end

        local DrawHints = function(Now)
            local M = GMM.Maze.Current
            if not M then return end

            -- гул рядом с деталью
            local NearPart = false
            for i = 1, #M.Parts do
                if not PartsTaken[i] then
                    local P  = M.Parts[i]
                    local DX = P.X - ViewX
                    local DY = P.Y - ViewY
                    if DX * DX + DY * DY < 256 * 256 then NearPart = true end
                end
            end
            if NearPart and math.sin(Now * 2.6) > -0.4 then
                draw.SimpleText("ЧТО-ТО ГУДИТ РЯДОМ", "GMM_Maze_SeedSub", ScreenW * 0.5, ScreenH - 46, Color(235, 215, 150, 160), TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
            end

            -- телевизор = модуль пропаганды Павла: рядом вещает и разгоняет безумие
            local SpanXT = M.W * CellSize
            local SpanYT = M.H * CellSize
            local NearTV = false
            for i = 1, #M.Objects do
                local O = M.Objects[i]
                if O.Type == ENT_TV then
                    local DX = math.abs(O.X - ViewX)
                    local DY = math.abs(O.Y - ViewY)
                    DX = math.min(DX, SpanXT - DX)
                    DY = math.min(DY, SpanYT - DY)
                    if DX * DX + DY * DY < 340 * 340 then NearTV = true break end
                end
            end
            if NearTV then
                GMM.Maze.PlayTime = GMM.Maze.PlayTime + FrameTime() * 3
                local Line = TVPropaganda[1 + math.floor(Now * 0.5) % #TVPropaganda]
                local Fl = 0.6 + 0.4 * math.sin(Now * 9)
                draw.SimpleText(Line, "GMM_Maze_SeedSub", ScreenW * 0.5, ScreenH - 96, Color(120, 220, 120, 180 * Fl), TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
                -- ТВ снова говорит фразами Павла
                if Now >= (GMM.Maze.TVNextSound or 0) then
                    GMM.Maze.TVNextSound = Now + 1.4
                    surface.PlaySound("woowz11/pavelzombie/voice" .. math.random(1, 20) .. ".wav")
                end
            end

            if PartFlashUntil > Now then
                local T = math.min(1, (PartFlashUntil - Now) / 1.2)
                draw.SimpleText(PartFlashText, "GMM_Maze_Seed", ScreenW * 0.5 + 2, ScreenH * 0.3 + 2, Color(120, 20, 20, 180 * T), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                draw.SimpleText(PartFlashText, "GMM_Maze_Seed", ScreenW * 0.5, ScreenH * 0.3, Color(255, 235, 170, 235 * T), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end

            if GateFlashUntil > Now then
                local T = math.min(1, (GateFlashUntil - Now) / 2)
                draw.SimpleText("ВОРОТА ПРОБУДИЛИСЬ - НАЙДИ ИХ", "GMM_Maze_Seed", ScreenW * 0.5, ScreenH * 0.24, Color(255, 220, 140, 230 * T), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end

            -- таблетка: надпись посреди экрана о снятой глючности
            if TabletFlashUntil > Now then
                local T = math.min(1, (TabletFlashUntil - Now) / 1.2)
                local IsPlus = string.sub(TabletFlashText, 1, 1) == "+"
                local MainCol = IsPlus and Color(255, 70, 100, 235 * T) or Color(150, 255, 170, 235 * T)
                local ShadCol = IsPlus and Color(60, 10, 20, 180 * T) or Color(20, 60, 30, 180 * T)
                draw.SimpleText(TabletFlashText, "GMM_Maze_Seed", ScreenW * 0.5 + 2, ScreenH * 0.42 + 2, ShadCol, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                draw.SimpleText(TabletFlashText, "GMM_Maze_Seed", ScreenW * 0.5, ScreenH * 0.42, MainCol, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end

            -- шёпот ближайшей сущности (лор Литуизма)
            local NearType, NearD = nil, 600 * 600
            local SpanX = M.W * CellSize
            local SpanY = M.H * CellSize
            for _, E in pairs(RemoteEnts) do
                local DX = math.abs(E.X - ViewX)
                local DY = math.abs(E.Y - ViewY)
                DX = math.min(DX, SpanX - DX)
                DY = math.min(DY, SpanY - DY)
                local D = DX * DX + DY * DY
                if D < NearD then NearD = D NearType = E.Type end
            end
            if NearType and EntityWhispers[NearType] then
                local Pool = EntityWhispers[NearType]
                local Line = Pool[1 + math.floor(Now * 0.4) % #Pool]
                local Fade = 0.6 + 0.4 * math.sin(Now * 2)
                local Col
                if NearType == 6 or NearType == 5 then
                    Col = Color(255, 60, 70, 210 * Fade)
                else
                    Col = Color(205, 185, 175, 175 * Fade)
                end
                draw.SimpleText(Line, "GMM_Maze_SeedSub", ScreenW * 0.5, ScreenH - 72, Col, TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
            end
        end

        local DrawBleedOverlay = function(Now)
            if Now < BleedUntil then
                local Pl = 0.5 + 0.5 * math.sin(Now * 6)
                surface.SetDrawColor(160, 10, 15, 26 + 20 * Pl)
                surface.DrawOutlinedRect(0, 0, ScreenW, ScreenH, 18)
            end
            if GMM.Maze.Health < 30 then
                local Pl = 0.5 + 0.5 * math.sin(Now * 2.2)
                surface.SetDrawColor(140, 0, 8, (30 - GMM.Maze.Health) * 1.6 * Pl)
                surface.DrawOutlinedRect(0, 0, ScreenW, ScreenH, 26)
            end
            local HL = HitFlashUntil - Now
            if HL > 0 then
                -- при уроне ВЕСЬ экран краснеет и плавно отпускает
                surface.SetDrawColor(210, 0, 0, 165 * (HL / 0.5))
                surface.DrawRect(0, 0, ScreenW, ScreenH)
            end
        end

        local DrawDeathOverlay = function(Now)
            local Left = DeathUntil - Now
            if Left <= 0 then return end
            local T = Left / 1.6
            surface.SetDrawColor(110, 0, 6, 200 * T)
            surface.DrawRect(0, 0, ScreenW, ScreenH)
            for i = 1, 8 do
                surface.SetDrawColor(255, 40, 40, 90 * T)
                surface.DrawRect(math.random(-50, 50), math.random(0, ScreenH), ScreenW, math.random(2, 14))
            end
            local Txt = "СУБЪЕКТ РАЗОРВАН"
            if math.random() < 0.3 then Txt = CorruptText(Txt, 40) end
            draw.SimpleText(Txt, "GMM_Maze_Seed", ScreenW * 0.5 + 3, ScreenH * 0.45, Color(255, 220, 220, 220 * T), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end

        local DrawWinOverlay = function(Now)
            local Left = WinUntil - Now
            if Left <= 0 then return end
            local T    = 1 - Left / 9
            local Fade = math.min(1, T * 3)

            surface.SetDrawColor(235, 235, 230, 230 * Fade)
            surface.DrawRect(0, 0, ScreenW, ScreenH)

            if T > 0.12 then
                for i = 1, 4 do
                    surface.SetDrawColor(20, 20, 25, 70)
                    surface.DrawRect(0, math.random(0, ScreenH), ScreenW, math.random(1, 4))
                end
                local Txt = "DARKMAZE ПРОЙДЕН"
                if math.random() < 0.2 then Txt = CorruptText(Txt, 25) end
                draw.SimpleText(Txt, "GMM_Maze_Seed", ScreenW * 0.5 + 3, ScreenH * 0.34 + 2, Color(200, 40, 40, 200 * Fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                draw.SimpleText(Txt, "GMM_Maze_Seed", ScreenW * 0.5, ScreenH * 0.34, Color(15, 15, 20, 240 * Fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end

            if T > 0.38 then
                draw.SimpleText("ДОСТУП К WOOWZCORE JAVA РАЗРЕШЁН", "GMM_Maze_Seed", ScreenW * 0.5, ScreenH * 0.46, Color(15, 15, 20, 240 * Fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end

            if T > 0.55 then
                -- ФИНАЛЬНЫЙ ТЕКСТ: WoowzCore Java. Терминальный стиль сохранён
                -- (строки выводятся по очереди, как в консоли), цвета тёмные -
                -- они рисуются поверх белой заливки оверлея.
                local Lines = {
                    "> WOOWZCORE JAVA v0.2.7 // BOOTLEG INIT",
                    "> JVM: HotSpot 64-Bit Server VM",
                    "> HEAP: 640К ДОСТАТОЧНО   |   GC: СОН ЗАВЕРШЁН",
                    "> CLASSPATH: i_will_never_see_it_again",
                    "> EXCEPTION IN THREAD main: ВЫХОД НАЙДЕН",
                    "> System.out.println(ДОБРО ПОЖАЛОВАТЬ ОБРАТНО);",
                }
                -- 6 строк при шаге 0.09 успевают появиться ровно к T = 1
                local Shown = math.min(#Lines, math.floor((T - 0.55) / 0.09) + 1)
                for i = 1, Shown do
                    draw.SimpleText(Lines[i], "GMM_Maze_SeedSub", ScreenW * 0.5, ScreenH * 0.56 + (i - 1) * 20, Color(40, 40, 45, 220 * Fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
                end

                -- в одиночной игре после оверлея следует кик в меню: предупреждаем
                -- заранее, чтобы разрыв соединения не выглядел ошибкой
                if game.SinglePlayer() then
                    draw.SimpleText("СОЕДИНЕНИЕ БУДЕТ РАЗОРВАНО - WoowzCore Java запущен",
                            "GMM_Maze_SeedSub", ScreenW * 0.5, ScreenH * 0.56 + #Lines * 20 + 16,
                            Color(150, 30, 30, 235 * Fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
                else
                    draw.SimpleText("ЛАБИРИНТ ПЕРЕРОДИТСЯ С НОВЫМ СИДОМ - УПРАВЛЕНИЕ ВЕРНЁТСЯ",
                            "GMM_Maze_SeedSub", ScreenW * 0.5, ScreenH * 0.56 + #Lines * 20 + 16,
                            Color(40, 40, 45, 225 * Fade), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
                end
            end
        end

        -- ----------------------------------------------------------------------
        -- Радар/компас: стрелка на ближайший несобранный артефакт (с учётом тора).
        -- Когда все детали собраны - указывает на Ворота. Развёртка + пульс-блип.
        -- ----------------------------------------------------------------------
        local RadarPoly = { { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 }, { x = 0, y = 0, u = 0, v = 0 } }

        local DrawRadar = function(Now)
            local M = GMM.Maze.Current
            if not M then return end

            -- радар проявляется плавно: невидим до 30% глючности, полный к 50%
            local GF = GMM.Maze.Intensity
            local RA = math.Clamp((GF - 0.30) / 0.20, 0, 1)
            if RA <= 0 then return end
            local SetC = function(r, g, b, a) surface.SetDrawColor(r, g, b, a * RA) end

            local SpanX, SpanY = M.W * CellSize, M.H * CellSize
            local TDX, TDY, BestD = nil, nil, nil
            local Taken = 0
            for i = 1, #M.Parts do
                if PartsTaken[i] then
                    Taken = Taken + 1
                else
                    local P  = M.Parts[i]
                    local DX = P.X - ViewX
                    local DY = P.Y - ViewY
                    DX = DX - SpanX * math.Round(DX / SpanX)
                    DY = DY - SpanY * math.Round(DY / SpanY)
                    local D = math.sqrt(DX * DX + DY * DY)
                    if not BestD or D < BestD then BestD, TDX, TDY = D, DX, DY end
                end
            end

            local IsGate = false
            if Taken == #M.Parts then
                IsGate = true
                local DX = M.Gate.X - ViewX
                local DY = M.Gate.Y - ViewY
                DX = DX - SpanX * math.Round(DX / SpanX)
                DY = DY - SpanY * math.Round(DY / SpanY)
                BestD, TDX, TDY = math.sqrt(DX * DX + DY * DY), DX, DY
            end
            if not TDX then return end

            local R  = 46
            local CX = ScreenW - R - 34
            local CY = R + 44

            -- фон-круг + кольцо
            SetC(8, 6, 12, 205)
            for i = 1, CircleSteps do
                RadarPoly[1].x = CX
                RadarPoly[1].y = CY
                RadarPoly[2].x = CX + CircleCos[i] * R
                RadarPoly[2].y = CY + CircleSin[i] * R
                RadarPoly[3].x = CX + CircleCos[i + 1] * R
                RadarPoly[3].y = CY + CircleSin[i + 1] * R
                surface.DrawPoly(RadarPoly)
            end
            SetC(150, 120, 90, 150)
            DrawCircleLines(CX, CY, R)

            -- деления по сторонам
            SetC(120, 100, 80, 120)
            for k = 0, 3 do
                local A = k * math.pi * 0.5
                surface.DrawLine(CX + math.cos(A) * (R - 5), CY + math.sin(A) * (R - 5), CX + math.cos(A) * R, CY + math.sin(A) * R)
            end

            -- развёртка
            local Sweep = (Now * 1.4) % PiTwo
            SetC(200, 160, 90, 55)
            surface.DrawLine(CX, CY, CX + math.cos(Sweep) * R, CY + math.sin(Sweep) * R)

            -- направление на цель относительно взгляда (вперёд = вверх)
            local Fwd = TDX * ViewCos + TDY * ViewSin
            local Rgt = TDX * ViewSin - TDY * ViewCos
            local Bearing = math.atan2(Rgt, Fwd)
            local Jit = 0
            if GF > 0.5 then Jit = math.random(-3, 3) * GF end
            local NX = CX + math.sin(Bearing) * (R - 10) + Jit
            local NY = CY - math.cos(Bearing) * (R - 10) + Jit

            local CR, CG, CB
            if IsGate then CR, CG, CB = 255, 215, 120 else CR, CG, CB = 235, 170, 80 end

            -- стрелка + наконечник
            SetC(CR, CG, CB, 220)
            surface.DrawLine(CX, CY, NX, NY)
            local HA = math.atan2(NY - CY, NX - CX)
            RadarPoly[1].x = NX
            RadarPoly[1].y = NY
            RadarPoly[2].x = NX - math.cos(HA - 0.4) * 8
            RadarPoly[2].y = NY - math.sin(HA - 0.4) * 8
            RadarPoly[3].x = NX - math.cos(HA + 0.4) * 8
            RadarPoly[3].y = NY - math.sin(HA + 0.4) * 8
            surface.DrawPoly(RadarPoly)

            -- блип цели: ярче, когда развёртка проходит рядом
            local NeedleAng = math.atan2(NY - CY, NX - CX)
            local Diff = (Sweep - NeedleAng) % PiTwo
            if Diff > math.pi then Diff = PiTwo - Diff end
            local Blip  = (Diff < 0.35) and 1 or 0.45
            local Pulse = 0.6 + 0.4 * math.sin(Now * 3)
            SetC(CR, CG, CB, 255 * Blip * Pulse)
            surface.DrawRect(NX - 3, NY - 3, 6, 6)

            -- подпись + дистанция в клетках
            local Label = IsGate and "ВОРОТА" or "АРТЕФАКТ"
            if GF > 0.6 and math.random() < 0.1 then Label = CorruptText(Label, 40) end
            draw.SimpleText(Label, "GMM_Maze_SeedSub", CX, CY - R - 8, Color(CR, CG, CB, 210 * RA), TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
            local CellsAway = math.max(1, math.floor(BestD / CellSize + 0.5))
            draw.SimpleText(CellsAway .. " КЛ", "GMM_Maze_SeedSub", CX, CY + R + 6, Color(190, 170, 140, 190 * RA), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)

            -- центральная точка (игрок)
            SetC(230, 230, 235, 200)
            surface.DrawRect(CX - 2, CY - 2, 4, 4)
        end

        local DrawSeedHUD = function(Now)
            local SeedText = "СИД: " .. string.format("%08d", GMM.Maze.Seed)
            if Hash(math.floor(Now * 1.2), 7) > 0.86 then
                SeedText = CorruptText(SeedText, 30)
            end
            draw.SimpleText(SeedText, "GMM_Maze_Seed", 27, 21, Color(255, 40, 40, 130), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            draw.SimpleText(SeedText, "GMM_Maze_Seed", 24, 20, Color(228, 228, 235, 220), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
            local M = GMM.Maze.Current
            local SubText = "УЗЛОВ: " .. #M.Links .. " // РАЗМЕР: " .. M.W .. "X" .. M.H
            draw.SimpleText(SubText, "GMM_Maze_SeedSub", 24, 52, Color(170, 170, 180, 140), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
        end

        -- 3D-сцена (её крутим/зумим при смерти через framebuffer)
        -- большие красные кресты на полу в точках спавна игрока
        GMM.Maze.DrawSpawnMarks = function()
            local M = GMM.Maze.Current
            if not M then return end
            local CosV, SinV, HalfW = ViewCos, ViewSin, ScreenW * 0.5
            local Z = MazeZ + 1
            local L, Wd = 36, 10
            -- ОДИН крест - стартовый спавн (Spawns[1]), где появляются все игроки
            for i = 1, 1 do
                local Sp = M.Spawns[i]
                local SX, SY = Sp[1], Sp[2]
                local ax, ay = ProjectPoint(SX - L, SY - Wd, Z, CosV, SinV, HalfW)
                local bx, by = ProjectPoint(SX + L, SY - Wd, Z, CosV, SinV, HalfW)
                local cx, cy = ProjectPoint(SX + L, SY + Wd, Z, CosV, SinV, HalfW)
                local dx, dy = ProjectPoint(SX - L, SY + Wd, Z, CosV, SinV, HalfW)
                if ax and bx and cx and dx then
                    PolyVerts[1].x = ax PolyVerts[1].y = ay
                    PolyVerts[2].x = bx PolyVerts[2].y = by
                    PolyVerts[3].x = cx PolyVerts[3].y = cy
                    PolyVerts[4].x = dx PolyVerts[4].y = dy
                    surface.SetDrawColor(215, 22, 22, 215)
                    surface.DrawPoly(PolyVerts)
                end
                ax, ay = ProjectPoint(SX - Wd, SY - L, Z, CosV, SinV, HalfW)
                bx, by = ProjectPoint(SX + Wd, SY - L, Z, CosV, SinV, HalfW)
                cx, cy = ProjectPoint(SX + Wd, SY + L, Z, CosV, SinV, HalfW)
                dx, dy = ProjectPoint(SX - Wd, SY + L, Z, CosV, SinV, HalfW)
                if ax and bx and cx and dx then
                    PolyVerts[1].x = ax PolyVerts[1].y = ay
                    PolyVerts[2].x = bx PolyVerts[2].y = by
                    PolyVerts[3].x = cx PolyVerts[3].y = cy
                    PolyVerts[4].x = dx PolyVerts[4].y = dy
                    surface.SetDrawColor(215, 22, 22, 215)
                    surface.DrawPoly(PolyVerts)
                end
            end
        end

        -- ----------------------------------------------------------------------
        -- СБРОС 2D-СОСТОЯНИЯ ПОВЕРХНОСТИ - фикс пропадающей миникарты
        -- ----------------------------------------------------------------------
        -- ПРИЧИНА БАГА (найдена по коду, ошибок в консоли не даёт):
        --   DrawSprite() делает surface.SetMaterial(Spr) и НЕ возвращает белый
        --   материал обратно. Дальше по кадру ВСЕ surface.DrawPoly / DrawRect /
        --   DrawLine (дым, галлюцинации, DrawGlobal, DrawPostFX и главное -
        --   DrawMinimap/DrawRadar) рисуются ТЕКСТУРОЙ ПОСЛЕДНЕГО СПРАЙТА.
        --   Отсюда ровно два заявленных симптома:
        --     * «серый треугольник» на миникарте - это фоновый веер MapPoly
        --       (3 вершины) и маркеры сущностей, растянутые чужой текстурой;
        --     * миникарта ПРОПАДАЕТ ЦЕЛИКОМ - если последний спрайт в кадре
        --       оказался почти прозрачным (Fade/Alpha ~0, мигание глитч-таблетки)
        --       или если это DeathMat (render target смерти), полигоны просто
        --       невидимы. Симптом плавающий, потому что зависит от того,
        --       КАКОЙ спрайт отрисовался последним в этом кадре.
        -- ЛЕЧЕНИЕ: единая точка сброса на границах проходов (см. DrawScene).
        -- Helper объявлен в do-блоке и хранится в GMM.Maze.* - новых
        -- верхнеуровневых local в клиентском IIFE не появляется (лимит 200).
        -- ----------------------------------------------------------------------
        do
            -- БЕЗОПАСНАЯ ВЕРСИЯ. Правила, по которым она не может ничего сломать:
            --   1. НЕ создаём материал через CreateMaterial: рантайм-материал с
            --      непрогрузившимся $basetexture рисует ПУСТОТУ (а не мадженту),
            --      и тогда исчезает всё, что рисуется полигонами - миникарта
            --      целиком. Именно это и произошло в прошлой версии.
            --   2. Биндим только то, что ПРОВЕРЕНО: Material("vgui/white") после
            --      IsError(), и/или surface.GetTextureID("vgui/white") >= 0.
            --   3. Если ничего не доступно - НЕ биндим вообще ничего, то есть
            --      оставляем состояние движка по умолчанию (ровно как было в
            --      оригинале, миникарта при этом рисуется).
            --   4. Все потенциально опасные вызовы под pcall: функция не может
            --      бросить исключение и утянуть за собой весь HUD.
            --   5. Порядок: сначала SetMaterial, ПОТОМ SetTexture - завершаем на
            --      канонической белой текстуре (тот самый дефолт surface.Draw*).
            GMM.Maze.ResetSurfaceState = function()
                -- аварийный выключатель: gmm_maze_resetmat 0 полностью отключает
                -- сброс материала (поведение ровно как в оригинале). Нужен, чтобы
                -- за одну команду проверить, не сброс ли виноват в пропадании
                -- миникарты, вместо гадания по логам.
                if GMM.Maze.ResetDisabled == true then return end

                local St = GMM.Maze.__SurfReset
                if St == nil then
                    St = { Mode = "none", Tex = -1, Mat = nil }

                    -- ПЕРВИЧНЫЙ И ЕДИНСТВЕННО ПРАВИЛЬНЫЙ ПУТЬ: draw.NoTexture().
                    -- Это ШТАТНАЯ функция GMod, которая привязывает дефолтную белую
                    -- текстуру движка - ту же, что используют draw.RoundedBox и весь
                    -- VGUI. Она ничего не создаёт в рантайме и не может «не
                    -- прогрузиться», в отличие от CreateMaterial / Material, которыми
                    -- я в прошлой версии убил миникарту (рантайм-материал с
                    -- непрогрузившимся $basetexture рисует пустоту без ошибок).
                    if draw ~= nil and draw.NoTexture ~= nil then
                        St.Mode = "draw.NoTexture"
                    else
                        -- запасные пути - только если draw.NoTexture вдруг нет
                        local OkT, Tex = pcall(surface.GetTextureID, "vgui/white")
                        if OkT and type(Tex) == "number" and Tex >= 0 then
                            St.Tex = Tex
                            St.Mode = "surface.SetTexture"
                        else
                            local OkM, Mat = pcall(Material, "vgui/white")
                            if OkM and Mat ~= nil then
                                local OkE, IsErr = pcall(function() return Mat:IsError() end)
                                if OkE and IsErr == false then
                                    St.Mat = Mat
                                    St.Mode = "surface.SetMaterial"
                                end
                            end
                        end
                    end

                    GMM.Maze.__SurfReset = St
                    if St.Mode == "none" then
                        print("[GMM] [MAZE] WARNING: NO WAY TO RESTORE WHITE TEXTURE - "
                                .. "MATERIAL RESET DISABLED; ORIGINAL BEHAVIOUR RESTORED.")
                    end
                end

                -- снимаем POINT-фильтр спрайтов, если он был запушен:
                -- по флагу, поэтому повторных pop-ов не бывает и стек не течёт
                if GMM.Maze.__PointFilterOn == true then
                    GMM.Maze.__PointFilterOn = false
                    pcall(render.PopFilterMin)
                    pcall(render.PopFilterMag)
                end

                render.SetColorModulation(1, 1, 1)
                render.SetBlend(1)
                surface.SetDrawColor(255, 255, 255, 255)

                -- ==============================================================
                -- ФИНАЛЬНЫЙ ДИАГНОЗ МИНИКАРТЫ (подтверждён визуальным тестом):
                --   A surface.DrawRect  -> ВИДЕН
                --   C surface.DrawLine  -> ВИДЕН
                --   B surface.DrawPoly  -> НЕ ВИДЕН
                -- А DrawPoly в миникарте - это ВСЁ: веер круга, ячейки, стены,
                -- граница тора, порталы, Ворота, детали, стрелка игрока и радар.
                -- Причина: surface.DrawPoly рисует только если привязан МАТЕРИАЛ
                -- (surface.SetMaterial); привязанная ТЕКСТУРА (surface.SetTexture,
                -- а именно её ставит draw.NoTexture) для DrawPoly не годится.
                -- В оригинале материал случайно оставался от DrawSprite - поэтому
                -- миникарта то рисовалась текстурой спрайта («серый треугольник»),
                -- то пропадала вовсе (прозрачный спрайт). Мой сброс через
                -- draw.NoTexture убрал и этот случайный материал -> DrawPoly
                -- перестал рисовать всегда.
                -- ЛЕЧЕНИЕ: привязываем НАСТОЯЩИЙ белый материал, приготовленный
                -- ЗАРАНЕЕ, на этапе загрузки (см. блок ниже).
                -- ==============================================================
                -- страховка поверх материала: culling отключён и на уровне
                -- render-state, чтобы DrawPoly рисовал полигоны с ЛЮБЫМ обходом
                if MATERIAL_CULLMODE_NONE ~= nil then pcall(render.CullMode, MATERIAL_CULLMODE_NONE) end

                local WM = GMM.Maze.__WhiteMat
                if WM ~= nil then
                    surface.SetMaterial(WM)
                    St.Mode = "surface.SetMaterial(white)"
                elseif St.Mode == "draw.NoTexture" then
                    pcall(draw.NoTexture)
                elseif St.Mode == "surface.SetTexture" then
                    pcall(surface.SetTexture, St.Tex)
                elseif St.Mode == "surface.SetMaterial" then
                    pcall(surface.SetMaterial, St.Mat)
                end
            end

            -- ------------------------------------------------------------------
            -- БЕЛЫЙ МАТЕРИАЛ ГОТОВИТСЯ ОДИН РАЗ И НА ЭТАПЕ ЗАГРУЗКИ ФАЙЛА.
            -- Это принципиально: CreateMaterial/Material, вызванные ВНУТРИ
            -- render-хука, могут вернуть нерабочий материал (именно так
            -- миникарта пропала в первый раз). Здесь мы ещё не в кадре.
            -- Кандидаты перебираются по порядку, каждый проверяется на IsError,
            -- поэтому берётся только реально работающий.
            -- ------------------------------------------------------------------
            (function()  -- собственное замыкание: у него СВОЙ счётчик локалов (лимит 200 на функцию)
                -- ==========================================================
                -- ГЛАВНЫЙ ФИКС МИНИКАРТЫ: $nocull 1.
                -- surface.DrawPoly строит triangle-fan, а материал без $nocull
                -- ОТСЕКАЕТ задние грани. Половина полигонов миникарты имеет
                -- обратный обход (ToMap делает sy = -(...), то есть зеркалит
                -- мир по Y; MapLine даёт cross = -L), поэтому они молча не
                -- рисовались: ячейки, стены, стрелка игрока, часть маркеров.
                -- Веер круга при этом виден - у него обход положительный.
                -- Создаём материал ЗДЕСЬ, на этапе загрузки файла (не внутри
                -- render-хука, где CreateMaterial может вернуть нерабочий).
                -- ==========================================================
                local OkN, MatN = pcall(CreateMaterial, "GMM_Maze_WhiteNoCull", "UnlitGeneric", {
                    ["$basetexture"] = "vgui/white",
                    ["$vertexcolor"] = "1",
                    ["$vertexalpha"] = "1",
                    ["$nocull"]      = "1",
                })
                if OkN and MatN ~= nil then
                    local OkE0, IsErr0 = pcall(function() return MatN:IsError() end)
                    if OkE0 and IsErr0 == false then
                        -- проверяем, что материал ДЕЙСТВИТЕЛЬНО уважает vertex color:
                        -- если $vertexcolor не проставился, surface.SetDrawColor
                        -- игнорируется и весь кадр становится белым
                        local VC0 = nil
                        pcall(function() VC0 = MatN:GetKeyValue("$vertexcolor") end)
                        GMM.Maze.__WhiteMat = MatN
                        GMM.Maze.__WhiteHow = "CreateMaterial(GMM_Maze_WhiteNoCull, $nocull 1, $vertexcolor=" .. tostring(VC0) .. ")"
                        if VC0 == nil then
                            print("[GMM] [MAZE] WARNING: WHITE MATERIAL HAS NO $VERTEXCOLOR - SETDRAWCOLOR IGNORED, EVERYTHING DRAWS WHITE. THIS IS THE COLOR LOSS SYMPTOM.")
                        end
                    end
                end

                local Cands = { "vgui/white", "models/debug/debugwhite", "color/white", "engine/writez" }
                for i = 1, (GMM.Maze.__WhiteMat == nil and #Cands or 0) do
                    local OkM, Mat = pcall(Material, Cands[i])
                    if OkM and Mat ~= nil then
                        local OkE, IsErr = pcall(function() return Mat:IsError() end)
                        if OkE and IsErr == false then
                            local VC = nil
                            pcall(function() VC = Mat:GetKeyValue("$vertexcolor") end)
                            if VC ~= nil then
                                GMM.Maze.__WhiteMat = Mat
                                GMM.Maze.__WhiteHow = "Material(\"" .. Cands[i] .. "\", $vertexcolor=" .. tostring(VC) .. ")"
                                break
                            end
                        end
                    end
                end

                if GMM.Maze.__WhiteMat == nil then
                    -- запасной путь: свой UnlitGeneric на существующей белой текстуре
                    local OkC, Mat = pcall(CreateMaterial, "GMM_Maze_WhitePoly", "UnlitGeneric", {
                        ["$basetexture"] = "vgui/white",
                        ["$vertexcolor"] = "1",
                        ["$vertexalpha"] = "1",
                    })
                    if OkC and Mat ~= nil then
                        local OkE2, IsErr2 = pcall(function() return Mat:IsError() end)
                        if OkE2 and IsErr2 == false then
                            GMM.Maze.__WhiteMat = Mat
                            GMM.Maze.__WhiteHow = "CreateMaterial(GMM_Maze_WhitePoly)"
                        end
                    end
                end

                if GMM.Maze.__WhiteMat == nil then
                    GMM.Maze.__WhiteHow = "НЕТ (остался draw.NoTexture - surface.DrawPoly рисовать не будет)"
                end

                -- сразу видно в консоли при загрузке, какой путь выбран
                print("[GMM] [MAZE] WHITE MATERIAL FOR SURFACE.DRAWPOLY: " .. tostring(GMM.Maze.__WhiteHow))
                GMM.Maze.__SurfReset = GMM.Maze.__SurfReset or { Mode = "pending", Tex = -1, Mat = GMM.Maze.__WhiteMat }
                GMM.Maze.__SurfReset.Mat = GMM.Maze.__WhiteMat
            end)()

            -- ------------------------------------------------------------------
            -- ПОЭТАПНАЯ ИЗОЛЯЦИЯ ПРОХОДОВ ОТРИСОВКИ
            -- ------------------------------------------------------------------
            -- ГЛАВНАЯ ПРИЧИНА «МИНИКАРТА ПРОПАДАЕТ БЕЗ ОШИБОК»:
            --   GMM.Maze.Draw = DrawScene() + DrawHUD() вызывался ОДНИМ pcall
            --   из хука (SafeRun). Любое исключение внутри DrawScene (чаще всего
            --   в спрайте: материал, UV, DepthArr) обрывало всю функцию ->
            --   DrawHUD не выполнялся ВООБЩЕ, то есть миникарта, радар, сид,
            --   детали, здоровье и подсказки исчезали разом. При этом SafeRun
            --   печатал ошибку только ПЕРВЫЙ раз для каждого уникального текста
            --   (HookErrors[Err]), поэтому дальше пропадание шло ПОЛНОСТЬЮ
            --   МОЛЧА - ровно симптом «иногда, при рендере спрайтов, без ошибок».
            -- ЛЕЧЕНИЕ: каждый проход рисуется в собственном pcall. Падение
            -- спрайтов больше не отменяет ни модели, ни миникарту, ни HUD.
            -- Лог ограничен по частоте (не чаще раза в 2 с на проход), но НЕ
            -- замолкает навсегда: последнее состояние всегда доступно в
            -- GMM.Maze.StageError[имя прохода].
            -- ------------------------------------------------------------------
            GMM.Maze.StageError = GMM.Maze.StageError or {}
            GMM.Maze.StageErrorAt = GMM.Maze.StageErrorAt or {}

            -- ==============================================================
            -- ПАЛИТРА ГИГАНТСКОГО ЛАБИРИНТА 128x128 / 512x512 (M.Big == true)
            -- ==============================================================
            -- Обычный лабиринт НЕ трогается: функция возвращает цвет как есть.
            --   пол     -> тёмно-серая шахматка, причём «светлая» плитка КРАСНАЯ
            --   стены   -> темнее обычных
            --   потолок -> чисто тёмно-красный
            -- Яркость оригинала сохраняется как множитель L, поэтому градиент
            -- глубины, мерцание и глитч-эффекты продолжают работать как раньше.
            -- Плитка пола определяется по Sq (1.0 / 0.45), а НЕ по яркости:
            -- яркость меняется с расстоянием, и красные плитки мигали бы серым.
            -- ==============================================================
            GMM.Maze.Pal = function(R, G, B, Kind, Param, Param2)
                local M = GMM.Maze.Current
                if M == nil then return R, G, B end
                if M.Super == true then
                    if Kind == "ceil" or Kind == "wall" then
                        if R > 255 then R = 255 elseif R < 0 then R = 0 end
                        if G > 255 then G = 255 elseif G < 0 then G = 0 end
                        if B > 255 then B = 255 elseif B < 0 then B = 0 end
                        return R, G, B
                    end
                    if Kind == "floor" then
                        local L = (R * 0.30 + G * 0.59 + B * 0.11) / 255
                        if Param ~= nil and Param > 0.7 then
                            return math.min(255, 210 + 45 * L), math.min(255, 26 + 14 * L), math.min(255, 32 + 14 * L)
                        end
                        return math.min(255, 108 + 38 * L), math.min(255, 10 + 8 * L), math.min(255, 16 + 10 * L)
                    end
                elseif M.Big ~= true then
                    return R, G, B
                end
                local L = (R * 0.30 + G * 0.59 + B * 0.11) / 255
                -- ПОТОЛОК: белые линии-швы и красные плитки (два оттенка по
                -- шахматке), а не сплошная красно-красная заливка.
                if Kind == "ceil" then
                    if Param == true then
                        local V = 238 + 17 * L
                        if V > 255 then V = 255 end
                        local V2 = V + 4
                        if V2 > 255 then V2 = 255 end
                        return V, V, V2
                    end
                    if Param2 ~= nil and Param2 > 0.7 then
                        return math.min(255, 196 + 46 * L), math.min(255, 32 + 12 * L), math.min(255, 38 + 14 * L)
                    end
                    return math.min(255, 118 + 30 * L), math.min(255, 20 + 8 * L), math.min(255, 24 + 10 * L)
                    -- СТЕНЫ: темнее обычных, но НЕ чёрные - силуэт коридора обязан
                    -- читаться. Оставляем долю исходного цвета (0.62), чтобы градиент
                    -- глубины и глитч-переливы продолжали работать.
                elseif Kind == "wall" then
                    return R * 0.62 + 40, G * 0.62 + 40, B * 0.66 + 48
                end
                -- ПОЛ: шахматка, «светлая» плитка ЯРКО-КРАСНАЯ, «тёмная» - тёмно-серая.
                -- Обе заметно светлее прошлой версии (раньше в лабиринте было
                -- невозможно ничего разглядеть).
                if Param ~= nil and Param > 0.7 then
                    return 206 + 44 * L, 40 + 12 * L, 44 + 12 * L
                end
                return 92 + 22 * L, 94 + 22 * L, 104 + 24 * L
            end

            GMM.Maze.SafeStage = function(Name, Fn, A, B)
                local Ok, Err = pcall(Fn, A, B)
                if Ok then
                    -- Проход отработал штатно, но мог оставить после себя ЧУЖОЙ
                    -- материал: draw.SimpleText привязывает атлас шрифта, DrawSprite
                    -- - материал спрайта, death-проход - render target. Убираем за
                    -- собой, чтобы СЛЕДУЮЩИЙ проход не рисовал чужой текстурой
                    -- (именно так health/глючность/детали «съедали» радар и подсказки).
                    GMM.Maze.ResetSurfaceState()
                    return true
                end

                local Msg = tostring(Err)
                GMM.Maze.StageError[Name] = Msg

                local NowT = RealTime()
                local Last = GMM.Maze.StageErrorAt[Name] or 0
                if NowT - Last >= 2 then
                    GMM.Maze.StageErrorAt[Name] = NowT
                    print("[GMM] [ERROR] FAILED stage [" .. Name .. "]: " .. Msg .. "!")
                end

                -- проход упал на середине -> состояние поверхности могло остаться
                -- грязным (привязанный материал спрайта, blend, colormod)
                GMM.Maze.ResetSurfaceState()
                return false
            end
        end

        -- ======================================================================
        -- ТАЙМЕР НА МЕРЦАЮЩИХ ВОРОТАХ (тех, что случайно открываются/закрываются)
        -- ======================================================================
        -- Формула состояния - ТОЧНО та же, что в GMM.Maze.UpdateFlicker:
        --     cyc   = (CurTime() + F.Phase) % F.Period
        --     solid = cyc < F.Period * F.Duty        (solid = ворота ЗАКРЫТЫ)
        -- Поэтому надпись всегда согласована с реальным состоянием грани и на
        -- сервере, и на клиенте: всё детерминированно по CurTime, сеть не нужна.
        -- Проекция - та же sin-формула, что у стен и спрайтов, иначе подпись
        -- уезжала бы относительно самой грани.
        -- ======================================================================
        GMM.Maze.DrawFlickerTimers = function(Now)
            local M = GMM.Maze.Current
            if not M or not M.Flicker or #M.Flicker == 0 then return end
            if LastFov == 0 then return end

            local T     = CurTime()
            local SpanX = M.W * CellSize
            local SpanY = M.H * CellSize
            local Shown = 0

            for i = 1, #M.Flicker do
                local F = M.Flicker[i]
                local V = DirVec[F.D]
                -- центр грани: середина клетки + полклетки в сторону грани
                local WX = F.X * CellSize + CellSize * 0.5 + V.x * CellSize * 0.5
                local WY = F.Y * CellSize + CellSize * 0.5 + V.y * CellSize * 0.5

                -- ближайший образ тора, как у миникарты и спрайтов
                local dx = WX - ViewX
                local dy = WY - ViewY
                dx = dx - SpanX * math.Round(dx / SpanX)
                dy = dy - SpanY * math.Round(dy / SpanY)

                local Dist = math.sqrt(dx * dx + dy * dy)
                if Dist > 8 and Dist < TraceDistance then
                    local Fwd = dx * ViewCos + dy * ViewSin
                    if Fwd > 24 then
                        local Perp = dx * ViewSin - dy * ViewCos
                        local SX = ScreenW * 0.5 + (Perp / Dist) * FocalPixels
                        -- подпись висит на 60% потолка своей клетки: в залах выше
                        local LabelCeil = GMM.Maze.RoomCeilingHeight(M, WX, WY)
                        local SY = HorizonY - ((LabelCeil * 0.60 - ViewEyeHeight) / Dist) * FocalPixels
                        if SX > -120 and SX < ScreenW + 120 and SY > 0 and SY < ScreenH then
                            -- не подписываем сквозь стены
                            if GMM.Maze.CastRay(M, ViewX, ViewY, dx / Dist, dy / Dist, nil, true) >= Dist - 16 then
                                -- состояние и остаток берём ПРЯМО из расписания
                                -- UpdateFlicker (F.Solid / F.NextT), поэтому надпись
                                -- не может разойтись с реальной стенкой: источник
                                -- истины один и тот же
                                local Solid = (F.Solid == true)
                                local LeftT = math.max(0, (F.NextT or T) - T)
                                local Txt, Col
                                if Solid then
                                    Txt = "ЗАКРЫТО " .. string.format("%.1f", LeftT)
                                    Col = Color(255, 120, 110, 235)
                                else
                                    Txt = "ОТКРЫТО " .. string.format("%.1f", LeftT)
                                    Col = Color(140, 255, 170, 235)
                                end
                                -- подложка, чтобы текст читался на любой стене
                                surface.SetDrawColor(8, 8, 12, 170)
                                surface.DrawRect(SX - 66, SY - 11, 132, 22)
                                draw.SimpleText(Txt, "GMM_Maze_SeedSub", SX, SY, Col, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                                Shown = Shown + 1
                                -- не больше 6 подписей за кадр: каждая требует CastRay
                                if Shown >= 6 then break end
                            end
                        end
                    end
                end
            end

            -- после draw.SimpleText привязан атлас шрифта: возвращаем белую
            -- текстуру, иначе следующие DrawPoly рисовались бы глифами
            GMM.Maze.ResetSurfaceState()
        end

        -- ======================================================================
        -- ПОЛНАЯ КАРТА ПО КЛАВИШЕ M
        -- ======================================================================
        -- Почему через RENDER TARGET, а не рисуя клетки каждый кадр:
        -- в гигантском лабиринте 128x128 это 16384 клетки и до 65 тысяч линий,
        -- в 512x512 - 262144 клетки, поэтому RT перестраивается редко
        -- стен. Рисовать их каждый кадр невозможно. Поэтому статичная геометрия
        -- (стены + подсветка комнат) строится В ОДИН ПРОХОД в render target при
        -- открытии карты, а дальше каждый кадр выводится один квад + живые
        -- метки (игрок, сущности, порталы, Ворота, детали).
        -- Перестройка нужна только при смене сида или разрешения экрана.
        -- ======================================================================
        -- вершины стрелки игрока для ПОЛНОЙ карты: отдельная таблица в GMM.Maze
        -- (MapPoly занят миникартой, а общий буфер дал бы гонку двух проходов).
        -- Полем, а не local: не тратим слот в клиентском IIFE (лимит 200).
        GMM.Maze.__FullMapTri = {
            { x = 0, y = 0, u = 0, v = 0 },
            { x = 0, y = 0, u = 0, v = 0 },
            { x = 0, y = 0, u = 0, v = 0 },
        }

        GMM.Maze.FullMapOpen = false
        -- false = только ИЗУЧЕННЫЕ области (как миникарта) - значение по
        --         умолчанию; RT перестраивается не чаще раза в секунду по мере
        --         изучения, поэтому рост карты не дёргает кадр
        -- true  = показать ВЕСЬ лабиринт, включая неизученные стены
        GMM.Maze.FullMapRevealAll = false
        -- прозрачность слоя карты: 255 = непрозрачная, 0 = невидимая.
        -- Фон render target при этом ещё и сам cleared с альфой 150, поэтому
        -- пустые области просвечивают сильнее, чем стены и пол.
        GMM.Maze.FullMapAlpha = 205

        do
            hook.Add("Think", "gmm_Maze_FullMapKey", function()
                if not GMM.Maze.Current then return end
                if GMM.Limbo and GMM.Limbo.Restricted then return end
                if input == nil or input.IsKeyDown == nil or KEY_M == nil then return end
                -- переключение по НАЖАТИЮ (не по удержанию), с защитой от дребезга
                if input.IsKeyDown(KEY_M) then
                    if GMM.Maze.__MapKeyWas ~= true then
                        GMM.Maze.__MapKeyWas = true
                        GMM.Maze.FullMapOpen = not GMM.Maze.FullMapOpen
                    end
                else
                    GMM.Maze.__MapKeyWas = false
                end
            end)
        end

        -- ======================================================================
        -- УПРАВЛЕНИЕ ОТНОСИТЕЛЬНО КАРТЫ, ПОКА ОНА ОТКРЫТА
        -- ======================================================================
        -- Карта north-up: мировой +X вправо на экране, мировой +Y вниз. Значит
        -- «вперёд» (W) должно двигать игрока ВВЕРХ по карте = -Y мира,
        -- «назад» (S) = +Y, «вправо» (D) = +X, «влево» (A) = -X - и это НЕ
        -- зависит от того, куда повёрнут взгляд.
        --
        -- Серверный Move-хук лабиринта переводит команду в мировую скорость так:
        --     VX = CosY * F + SinY * S
        --     VY = SinY * F - CosY * S
        -- Нам нужно VX = S_cmd и VY = -F_cmd. Решая систему относительно новых
        -- F' и S', получаем чистый поворот:
        --     F' =  CosY * S_cmd - SinY * F_cmd
        --     S' =  SinY * S_cmd + CosY * F_cmd
        -- Поворот сохраняет длину вектора (F'^2 + S'^2 == F^2 + S^2), поэтому
        -- скорость и спринт работают как обычно.
        --
        -- Делаем это в CreateMove: он выполняется на клиенте ДО отправки
        -- CUserCmd серверу, поэтому и клиентская предикция, и серверный Move
        -- видят одни и те же значения - рассинхрона и «резины» не будет.
        -- ======================================================================
        -- УПРАВЛЕНИЕ ПОД ОТКРЫТОЙ КАРТОЙ: ОБЫЧНОЕ, БЕЗ ПЕРЕМАПА.
        -- ======================================================================
        -- Раньше здесь был хук gmm_Maze_FullMapInput, который пересчитывал
        -- Forward/Side так, чтобы «вперёд» означало «вверх по карте». По
        -- требованию убран: управление игроком всегда штатное (куда смотришь,
        -- туда и идёшь), открытая карта на него больше не влияет.
        -- Хук обязательно СНЯМАТ явно - иначе он пережил бы перезагрузку
        -- аддона (bootstrap.lua чистит только хуки с префиксом gmm_, но
        -- оставшийся в таблице хук продолжал бы переписывать ввод).
        -- ======================================================================
        hook.Remove("CreateMove", "gmm_Maze_FullMapInput")

        GMM.Maze.BuildFullMapRT = function(M)
            local W, H = ScrW(), ScrH()
            local RTName  = "GMM_MazeFullMapRT_" .. W .. "x" .. H
            local MatName = "GMM_MazeFullMapMat_" .. W .. "x" .. H

            local RT = GetRenderTarget(RTName, W, H)
            if RT == nil then
                if GMM.Maze.__MapRTWarned ~= true then
                    GMM.Maze.__MapRTWarned = true
                    print("[GMM] [MAZE] GETRENDERTARGET RETURNED NIL - FULL MAP UNAVAILABLE")
                end
                return nil
            end

            -- материал создаётся по образцу рабочего DeathMat из этого же файла:
            -- UnlitGeneric + $basetexture на RT, плюс $vertexcolor/$vertexalpha
            -- (без них SetDrawColor игнорируется и кадр выходит белым) и $nocull
            -- $translucent ОБЯЗАТЕЛЕН, иначе альфа из SetDrawColor при блите
            -- игнорируется и карта остаётся полностью непрозрачной
            local Mat = CreateMaterial(MatName, "UnlitGeneric", {
                ["$basetexture"] = RTName,
                ["$vertexcolor"] = "1",
                ["$vertexalpha"] = "1",
                ["$translucent"] = "1",
                ["$nocull"]      = "1",
            })
            if Mat == nil or Mat:IsError() then
                if GMM.Maze.__MapMatWarned ~= true then
                    GMM.Maze.__MapMatWarned = true
                    print("[GMM] [MAZE] FULL MAP MATERIAL NOT CREATED - MAP UNAVAILABLE")
                end
                return nil
            end
            GMM.Maze.__MapMat = Mat

            -- вся карта вписывается в экран с полями
            local Margin = 70
            local Sc = math.min((W - Margin * 2) / (M.W * CellSize), (H - Margin * 2) / (M.H * CellSize))
            local OX = (W - M.W * CellSize * Sc) * 0.5
            local OY = (H - M.H * CellSize * Sc) * 0.5
            GMM.Maze.__MapXform = { Sc = Sc, OX = OX, OY = OY }

            local CS = CellSize * Sc
            render.PushRenderTarget(RT)
            -- фон карты полупрозрачный (альфа 150 вместо 255): стены и пол
            -- рисуются своей альфой 225-245, поэтому остаются читаемыми, а
            -- пустое место просвечивает лабиринтом. Если у render target нет
            -- альфа-канала, движок это просто проигнорирует - ничего не сломается.
            render.Clear(6, 7, 10, 150, true, true)
            GMM.Maze.ResetSurfaceState()

            -- ТА ЖЕ функция рендера, что и у миникарты, поэтому полная карта
            -- выглядит идентично: шахматка пола, стены той же толщины, подсветка
            -- мерцающих ворот по их состоянию и бирюзовая граница тора.
            -- Отличается только преобразование координат (north-up, без вращения
            -- и без заворачивания тора) и отсутствием обрезки по радиусу.
            --
            -- Подсветку комнат габаритными прямоугольниками убрали НАМЕРЕННО:
            -- у комнат-форм (кольцо, колонны, крест, диагональ) bbox сильно
            -- больше реально открытой площади, и на карте рисовались «фейковые
            -- залы», которых в лабиринте нет. Теперь пол каждой клетки рисуется
            -- честно, и залы видны как открытые области.
            GMM.Maze.__MapOpts.M         = M
            GMM.Maze.__MapOpts.ToMap     = function(wx, wy) return OX + wx * Sc, OY + wy * Sc, 0, 0 end
            GMM.Maze.__MapOpts.Explored  = Explored
            GMM.Maze.__MapOpts.RevealAll = (GMM.Maze.FullMapRevealAll == true)
            GMM.Maze.__MapOpts.ClipR     = nil
            GMM.Maze.__MapOpts.CenterCX  = nil
            GMM.Maze.__MapOpts.CenterCY  = nil
            GMM.Maze.__MapOpts.CellRad   = nil
            GMM.Maze.__MapOpts.CellList  = (not GMM.Maze.__MapOpts.RevealAll) and GMM.Maze.ExploredList or nil
            -- толщина линий пропорциональна размеру клетки на экране, иначе на
            -- 128x128/512x512 клетка ~7/3 px и двухпиксельная линия залила бы всё
            GMM.Maze.__MapOpts.LineW     = math.max(0.6, CS * 0.09)

            local T0 = SysTime()
            local Drawn = GMM.Maze.DrawMapCells(GMM.Maze.__MapOpts)
            local Ms = (SysTime() - T0) * 1000
            print(string.format("[GMM] [MAZE] MAP BUILT: CELLS %d, TIME %.0f MS (%dx%d, REVEALALL=%s)",
                    Drawn or 0, Ms, M.W, M.H, tostring(GMM.Maze.FullMapRevealAll == true)))

            render.PopRenderTarget()
            GMM.Maze.ResetSurfaceState()
            return RT
        end

        -- изучена ли клетка, в которой стоит мировая точка. Объявляется ОДИН раз
        -- при загрузке как поле GMM.Maze.* (захватывает Explored и CellSize как
        -- upvalue): объявлять её внутри DrawFullMap означало бы новое замыкание
        -- каждый кадр, а вызывать до определения - nil-глобал.
        GMM.Maze.ExploredAt = function(wx, wy)
            local MM = GMM.Maze.Current
            if MM == nil then return false end
            local cx = math.floor(wx / CellSize)
            local cy = math.floor(wy / CellSize)
            if cx < 0 or cy < 0 or cx >= MM.W or cy >= MM.H then return false end
            local Row = Explored[cy + 1]
            return Row ~= nil and (Row[cx + 1] or 0) > 0
        end
        GMM.Maze.DrawFullMap = function(Now)
            if GMM.Maze.FullMapOpen ~= true then return end
            local M = GMM.Maze.Current
            if not M then return end

            local W, H = ScrW(), ScrH()

            -- перестройка нужна при смене сида/разрешения, а в режиме
            -- «только изученные» - ещё и по мере изучения (не чаще раза в секунду)
            local NeedBuild = (GMM.Maze.__MapRT == nil)
                    or (GMM.Maze.__MapRTSeed ~= M.Seed)
                    or (GMM.Maze.__MapRTW ~= W) or (GMM.Maze.__MapRTH ~= H)
            if not NeedBuild and GMM.Maze.FullMapRevealAll ~= true then
                local ExplNow = GMM.Maze.ExploredCount or 0
                if ExplNow ~= (GMM.Maze.__MapRTExpl or -1) and Now >= (GMM.Maze.__MapRTNext or 0) then
                    GMM.Maze.__MapRTExpl = ExplNow
                    GMM.Maze.__MapRTNext = Now + ((M.W >= 256) and 8 or 1)
                    NeedBuild = true
                end
            end

            if NeedBuild then
                GMM.Maze.__MapRT = GMM.Maze.BuildFullMapRT(M)
                GMM.Maze.__MapRTSeed = M.Seed
                GMM.Maze.__MapRTW, GMM.Maze.__MapRTH = W, H
            end

            local RT  = GMM.Maze.__MapRT
            local Mat = GMM.Maze.__MapMat
            local Xf  = GMM.Maze.__MapXform
            if RT == nil or Mat == nil or Xf == nil then return end

            local Sc, OX, OY = Xf.Sc, Xf.OX, Xf.OY

            GMM.Maze.ResetSurfaceState()
            -- затемнение под картой ослаблено (165 -> 70): лабиринт за картой
            -- должен просматриваться, а не тонуть в чёрном
            surface.SetDrawColor(0, 0, 0, 70)
            surface.DrawRect(0, 0, W, H)

            -- сам слой карты тоже полупрозрачный: FullMapAlpha можно менять
            -- на месте (255 = полностью непрозрачная, как было)
            local MapA = GMM.Maze.FullMapAlpha
            if type(MapA) ~= "number" then MapA = 205 end
            surface.SetDrawColor(255, 255, 255, MapA)
            surface.SetMaterial(Mat)
            surface.DrawTexturedRect(0, 0, W, H)
            GMM.Maze.ResetSurfaceState()

            -- ЖИВЫЕ МЕТКИ (дешёвые, рисуются каждый кадр поверх карты)
            -- порталы: ТА ЖЕ общая функция, что и на миникарте - цветные грани
            -- на стенах и линия связи. Прежние самодельные квадратики 5x5 px на
            -- карте 1920 px было невозможно разглядеть, поэтому и казалось,
            -- что порталов на карте нет вообще.
            GMM.Maze.__MapPOpts.M      = M
            GMM.Maze.__MapPOpts.ToMap  = function(wx, wy) return OX + wx * Sc, OY + wy * Sc, 0, 0 end
            GMM.Maze.__MapPOpts.ClipR  = nil
            GMM.Maze.__MapPOpts.LineW  = math.max(0.8, CellSize * Sc * 0.12)
            GMM.Maze.__MapPOpts.Now    = Now
            GMM.Maze.DrawMapPortals(GMM.Maze.__MapPOpts)
            GMM.Maze.ResetSurfaceState()

            -- ==============================================================
            -- МЕТКИ ТОЛЬКО НА ИЗУЧЕННОЙ ТЕРРИТОРИИ.
            -- БАГ: полная карта рисовала сущности, Ворота и детали БЕЗ проверки
            -- Explored, поэтому позиции всего содержимого лабиринта выдавались
            -- заранее - даже там, где игрок ни разу не был и где стены ещё не
            -- показаны (RevealAll = false). Миникарта Ворота и детали gating'ует
            -- по изученной клетке, здесь теперь то же правило.
            -- Пройденные порталы не трогаем: UsedLinks[i] ставится только когда
            -- игрок реально прошёл сквозь узел, то есть обе его клетки уже
            -- изучены по определению (и на миникарте они тоже «всегда видны»).
            -- ==============================================================
            -- сущности: ТЕ ЖЕ символы, что и на миникарте (общая функция),
            -- только размер и толщина линий масштабируются под клетку карты.
            -- CellPx считаем ЗДЕСЬ: CS из BuildFullMapRT - локал другой функции,
            -- и обращение к нему дало бы nil-глобал и ошибку каждый кадр.
            local CellPx = CellSize * Sc
            local SymS = math.max(3, CellPx * 0.30)
            local SymW = math.max(0.6, CellPx * 0.09)
            local EntShown = 0
            for _, E in pairs(RemoteEnts) do
                if E.Type == ENT_WITHER or GMM.Maze.ExploredAt(E.X, E.Y) then
                    local EX = OX + E.X * Sc
                    local EY = OY + E.Y * Sc
                    GMM.Maze.DrawEntSymbol(E.Type, EX, EY, SymW, SymS)
                    EntShown = EntShown + 1
                end
            end

            -- Ворота и детали - только если их клетка изучена
            if GMM.Maze.ExploredAt(M.Gate.X, M.Gate.Y) then
                surface.SetDrawColor(255, 210, 120, 245)
                surface.DrawRect(OX + M.Gate.X * Sc - 4, OY + M.Gate.Y * Sc - 4, 9, 9)
            end
            local PartsShown = 0
            for i = 1, #M.Parts do
                local P = M.Parts[i]
                if not PartsTaken[i] and GMM.Maze.ExploredAt(P.X, P.Y) then
                    surface.SetDrawColor(255, 230, 150, 235)
                    surface.DrawRect(OX + P.X * Sc - 2, OY + P.Y * Sc - 2, 5, 5)
                    PartsShown = PartsShown + 1
                end
            end
            GMM.Maze.__MapMarks = GMM.Maze.__MapMarks or {}
            GMM.Maze.__MapMarks.Ent = EntShown
            GMM.Maze.__MapMarks.Parts = PartsShown

            -- СПАВН: красный крестик на большой карте (как в мире и на миникарте).
            -- Точка старта известна всегда, поэтому Explored её не скрывает.
            local SpawnPtF = M.Spawns and M.Spawns[1]
            if SpawnPtF then
                local SpX, SpY = OX + SpawnPtF[1] * Sc, OY + SpawnPtF[2] * Sc
                local SpS = math.max(9, CellSize * Sc * 0.45)
                local SpO = math.max(2, math.floor(SpS * 0.28))
                surface.SetDrawColor(12, 3, 4, 240)
                for k = -SpO, SpO do
                    surface.DrawLine(SpX - SpS + k, SpY - SpS, SpX + SpS + k, SpY + SpS)
                    surface.DrawLine(SpX - SpS + k, SpY + SpS, SpX + SpS + k, SpY - SpS)
                end
                surface.SetDrawColor(238, 32, 36, 250)
                for k = -1, 1 do
                    surface.DrawLine(SpX - SpS + k, SpY - SpS, SpX + SpS + k, SpY + SpS)
                    surface.DrawLine(SpX - SpS + k, SpY + SpS, SpX + SpS + k, SpY - SpS)
                end
                surface.SetDrawColor(255, 220, 220, 245)
                surface.DrawRect(SpX - 2, SpY - 2, 5, 5)
                GMM.Maze.__MapMarks.Spawn = true
            end

            -- игрок: белый треугольник, повёрнут по направлению взгляда.
            -- По просьбе: метка дополнительно развёрнута на 180° относительно
            -- предыдущей версии (+pi к прежнему YA) и увеличена.
            local PX = OX + ViewX * Sc
            local PY = OY + ViewY * Sc
            local YA = -ViewYawRad
            local Tri = GMM.Maze.__FullMapTri
            -- тёмная окантовка: на светлых стенах белая метка больше не теряется
            Tri[1].x = PX + math.cos(YA) * 19;      Tri[1].y = PY - math.sin(YA) * 19
            Tri[2].x = PX + math.cos(YA + 2.5) * 15; Tri[2].y = PY - math.sin(YA + 2.5) * 15
            Tri[3].x = PX + math.cos(YA - 2.5) * 15; Tri[3].y = PY - math.sin(YA - 2.5) * 15
            surface.SetDrawColor(4, 5, 8, 220)
            surface.DrawPoly(Tri)
            Tri[1].x = PX + math.cos(YA) * 15;      Tri[1].y = PY - math.sin(YA) * 15
            Tri[2].x = PX + math.cos(YA + 2.5) * 12; Tri[2].y = PY - math.sin(YA + 2.5) * 12
            Tri[3].x = PX + math.cos(YA - 2.5) * 12; Tri[3].y = PY - math.sin(YA - 2.5) * 12
            local MePly = LocalPlayer()
            local MyTint = IsValid(MePly) and GMM.Maze.PlayerTint(MePly) or Color(255, 255, 255)
            surface.SetDrawColor(MyTint.r, MyTint.g, MyTint.b, 250)
            surface.DrawPoly(Tri)

            -- другие игроки: метки цветом игрока со своим направлением взгляда.
            -- Видны только на изученной территории, как и остальные метки.
            local AllSync = GMM.Maze.__PlayerSync or {}
            for _, OtherPly in ipairs(player.GetAll()) do
                if OtherPly ~= LocalPlayer() and IsValid(OtherPly) then
                    local Sync = AllSync[OtherPly:EntIndex()]
                    local Show = OtherPly:Alive()
                    if Sync ~= nil and Sync.Alive ~= nil then Show = Sync.Alive end
                    if Show then
                        local OP = OtherPly:GetPos()
                        local OXw = (Sync ~= nil and Sync.X) or OP.x
                        local OYw = (Sync ~= nil and Sync.Y) or OP.y
                        if GMM.Maze.ExploredAt(OXw, OYw) then
                            local OYA = -math.rad((Sync ~= nil and Sync.Yaw) or OtherPly:EyeAngles().y)
                            local OXP  = OX + OXw * Sc
                            local OYP  = OY + OYw * Sc
                            Tri[1].x = OXP + math.cos(OYA) * 11;      Tri[1].y = OYP - math.sin(OYA) * 11
                            Tri[2].x = OXP + math.cos(OYA + 2.5) * 8; Tri[2].y = OYP - math.sin(OYA + 2.5) * 8
                            Tri[3].x = OXP + math.cos(OYA - 2.5) * 8; Tri[3].y = OYP - math.sin(OYA - 2.5) * 8
                            local OTint = GMM.Maze.PlayerTint(OtherPly)
                            surface.SetDrawColor(OTint.r, OTint.g, OTint.b, 245)
                            surface.DrawPoly(Tri)
                        end
                    end
                end
            end

            local Marks = GMM.Maze.__MapMarks or {}
            draw.SimpleText("КАРТА ЛАБИРИНТА  -  " .. M.W .. "x" .. M.H
                    .. (GMM.Maze.FullMapRevealAll and "  (показаны все стены)" or "  (только изученное)")
                    .. "   |   меток: сущности " .. tostring(Marks.Ent or 0)
                    .. ", детали " .. tostring(Marks.Parts or 0) .. " из " .. tostring(#M.Parts)
                    .. "   |   [M] закрыть",
                    "GMM_Maze_SeedSub", W * 0.5, 20, Color(235, 235, 245, 235), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
            GMM.Maze.ResetSurfaceState()
        end

        -- ======================================================================
        -- ДОПОЛНИТЕЛЬНЫЕ ГЛИТЧ-УЗОРЫ ПРИ ВЫСОКОЙ ГЛУЧНОСТИ
        -- ======================================================================
        -- Раньше на высокой интенсивности были только мягкие свечения и полосы
        -- сканлайнов. Здесь - набор «цифрового распада»: рваные RGB-полосы,
        -- битые блоки, вертикальный ролл, шум, хроматическая кайма, бегущие
        -- глифы и инверсные плиты. Количество примитивов растёт вместе с
        -- интенсивностью, поэтому на низкой глючности проход почти бесплатный.
        -- Случайность через Hash (детерминированно по номеру кадра), чтобы
        -- узоры не дрожали между колонками рейкаста.
        -- ======================================================================
        GMM.Maze.DrawGlitchFX = function(Now, Intensity)
            if Intensity == nil or Intensity <= 0.35 then return end
            local K = math.Clamp((Intensity - 0.35) / 0.65, 0, 1)
            local Frame = math.floor(Now * 12)
            GMM.Maze.ResetSurfaceState()

            -- 1) рваные горизонтальные полосы с хроматическим сдвигом.
            -- БЫЛО 2 + K*13 (до 15 полос за кадр) - мельтешили и бесили.
            -- СТАЛО: только на очень высокой глючности и не больше двух.
            local Bars = 0
            if K > 0.82 then Bars = 1 end
            if K > 0.95 then Bars = 2 end
            for i = 1, Bars do
                local Sd = Frame + i * 31
                if Hash(Sd, 3) > 0.42 then
                    local BY    = Hash(Sd, 7) * ScreenH
                    local BH    = 2 + Hash(Sd, 11) * (5 + 30 * K)
                    local Shift = (Hash(Sd, 13) - 0.5) * (50 + 320 * K)
                    surface.SetDrawColor(255, 40, 60, 22 + 62 * K)
                    surface.DrawRect(Shift, BY, ScreenW, BH)
                    surface.SetDrawColor(40, 220, 255, 22 + 62 * K)
                    surface.DrawRect(-Shift, BY + 2, ScreenW, BH)
                end
            end

            -- 2) битые блоки: маджента/чёрные «выбитые» пиксели
            local Blocks = math.floor(K * 22)
            for i = 1, Blocks do
                local Sd = Frame * 3 + i * 17
                if Hash(Sd, 5) > 0.55 then
                    local BX = Hash(Sd, 9) * ScreenW
                    local BY = Hash(Sd, 19) * ScreenH
                    local BW = 6 + Hash(Sd, 23) * (40 + 130 * K)
                    local BHh = 4 + Hash(Sd, 29) * (10 + 40 * K)
                    if Hash(Sd, 31) > 0.5 then
                        surface.SetDrawColor(255, 0, 255, 40 + 90 * K)
                    else
                        surface.SetDrawColor(0, 0, 0, 60 + 120 * K)
                    end
                    surface.DrawRect(BX, BY, BW, BHh)
                end
            end

            -- 3) вертикальный ролл: полоса, бегущая сверху вниз (как на ЭЛТ).
            -- Поднят порог - это вторая по назойливости «полоса».
            if K > 0.68 then
                local RollY = ((Now * (60 + 260 * K)) % (ScreenH + 220)) - 110
                surface.SetDrawColor(190, 220, 255, 14 + 40 * K)
                surface.DrawRect(0, RollY, ScreenW, 26 + 60 * K)
                surface.SetDrawColor(0, 0, 0, 30 + 60 * K)
                surface.DrawRect(0, RollY + 26 + 60 * K, ScreenW, 6)
            end

            -- 4) статический шум
            local Noise = math.floor(K * 90)
            for i = 1, Noise do
                local Sd = Frame * 7 + i * 13
                local NX = Hash(Sd, 41) * ScreenW
                local NY = Hash(Sd, 43) * ScreenH
                local NS = 1 + Hash(Sd, 47) * 3
                local NV = Hash(Sd, 53)
                if NV > 0.5 then
                    surface.SetDrawColor(255, 255, 255, 30 + 90 * K)
                else
                    surface.SetDrawColor(0, 0, 0, 40 + 110 * K)
                end
                surface.DrawRect(NX, NY, NS, NS)
            end

            -- 5) хроматическая кайма по краям экрана
            if K > 0.35 then
                local EW = 6 + 46 * K
                local EA = 20 + 70 * K
                surface.SetDrawColor(255, 30, 60, EA)
                surface.DrawRect(0, 0, EW, ScreenH)
                surface.SetDrawColor(30, 200, 255, EA)
                surface.DrawRect(ScreenW - EW, 0, EW, ScreenH)
                surface.SetDrawColor(120, 40, 255, EA * 0.7)
                surface.DrawRect(0, 0, ScreenW, EW * 0.6)
                surface.DrawRect(0, ScreenH - EW * 0.6, ScreenW, EW * 0.6)
            end

            -- 6) инверсные плиты: крупные куски экрана «вывернуты»
            if K > 0.6 then
                local Plates = math.floor((K - 0.6) * 8)
                for i = 1, Plates do
                    local Sd = Frame * 5 + i * 71
                    if Hash(Sd, 59) > 0.72 then
                        local PX = Hash(Sd, 61) * ScreenW * 0.8
                        local PY = Hash(Sd, 67) * ScreenH * 0.8
                        surface.SetDrawColor(235, 235, 240, 26 + 60 * K)
                        surface.DrawRect(PX, PY, 60 + Hash(Sd, 71) * 220, 20 + Hash(Sd, 73) * 90)
                    end
                end
            end

            -- 7) бегущие глифы: «дождь» из символов распадается с ростом глючности
            if K > 0.45 then
                local Glyphs = { "0", "1", "#", "?", "!", "X", "%", "@", "7", "Z" }
                local GN = math.floor((K - 0.45) * 34)
                for i = 1, GN do
                    local Sd = Frame * 2 + i * 97
                    local GX = Hash(Sd, 79) * ScreenW
                    local GY = (Hash(Sd, 83) * ScreenH + Now * (90 + 320 * Hash(Sd, 89))) % ScreenH
                    local Gi = 1 + math.floor(Hash(Sd, 101) * #Glyphs)
                    draw.SimpleText(Glyphs[Gi], "GMM_Maze_SeedSub", GX, GY,
                            Color(150 + math.floor(105 * Hash(Sd, 103)), 220, 170, math.floor(60 + 150 * K)),
                            TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                end
                -- draw.SimpleText привязал атлас шрифта - возвращаем белую текстуру
                GMM.Maze.ResetSurfaceState()
            end

            -- 8) дрожащие сканлайны: яркость строк плывёт
            if K > 0.25 then
                local Step = 3
                for Y = 0, ScreenH, Step * 2 do
                    local Fl = Hash(math.floor(Y / Step) + Frame, 107)
                    if Fl > 0.9 then
                        surface.SetDrawColor(255, 255, 255, 8 + 34 * K)
                        surface.DrawRect(0, Y, ScreenW, Step)
                    end
                end
            end

            -- ==============================================================
            -- 9) ПЛЫВУЩИЙ КОД - главная замена мельтешащим полосам.
            -- ==============================================================
            -- Строки NASM-подобного скрипта изредка проплывают перед глазами:
            -- медленно едут поперёк экрана, меняются примерно раз в секунду и
            -- дышат по прозрачности. На низкой глючности их нет вообще, на
            -- высокой - до четырёх строк одновременно.
            -- Список строк создаётся ОДИН раз и хранится в GMM.Maze (не local:
            -- экономим слоты IIFE и не alloc-ируем таблицу каждый кадр).
            -- Позиции детерминированы по Hash, поэтому строки не дрожат между
            -- кадрами и не прыгают случайно.
            -- ==============================================================
            if K > 0.4 then
                local Code = GMM.Maze.__GlitchCode
                if Code == nil then
                    Code = {
                        "section .text",
                        "global _start",
                        "_start:",
                        "    mov   eax, 1",
                        "    xor   ebx, ebx",
                        "    push  dword [esp+8]",
                        "    call  render_frame",
                        "    jmp   $",
                        "    lea   esi, [darkmaze]",
                        "    cmp   ecx, 0",
                        "    jne   .loop",
                        "    int   0x80",
                        "    db    'i_will_never_see_it_again', 0",
                        "    dw    0xDEAD",
                        "    times 512 db 0",
                        "    ret",
                    }
                    GMM.Maze.__GlitchCode = Code
                end

                local CodeTick = math.floor(Now * 0.9)
                local Lines    = math.floor(1 + (K - 0.4) * 5)   -- 1..4 строки
                for i = 1, Lines do
                    local Idx = 1 + math.floor(Hash(CodeTick, i * 17) * #Code)
                    if Idx > #Code then Idx = #Code end
                    local Speed = 34 + Hash(i, 211) * 96
                    local YBase = Hash(i, 223) * ScreenH
                    local XPos  = ((Now * Speed + Hash(i, 227) * ScreenW * 2) % (ScreenW + 560)) - 280
                    local Pulse = 0.55 + 0.45 * math.sin(Now * 1.3 + i)
                    local Alpha = math.Clamp(math.floor((26 + 84 * K) * Pulse), 0, 255)
                    draw.SimpleText(Code[Idx], "GMM_Maze_SeedSub", XPos, YBase,
                            Color(120, 255, 180, Alpha), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
                end
                -- draw.SimpleText привязал атлас шрифта: возвращаем белую текстуру,
                -- иначе следующий проход рисовал бы глифами
                GMM.Maze.ResetSurfaceState()
            end
        end

        GMM.Maze.DrawScene = function()
            if LastFov == 0 then return end
            local Now       = RealTime()
            local Intensity = GMM.Maze.Intensity
            local Stage     = GMM.Maze.SafeStage
            -- кадр начинаем с чистого белого материала: потолок/пол/стены не
            -- должны наследовать текстуру спрайта из ПРЕДЫДУЩЕГО кадра
            GMM.Maze.ResetSurfaceState()
            Stage("Ceiling", DrawCeiling, Now, Intensity)
            Stage("Floor", DrawFloor, Now, Intensity)
            Stage("SpawnMarks", GMM.Maze.DrawSpawnMarks)
            Stage("Footprints", DrawFootprints, Now, Intensity)
            Stage("Walls", DrawWalls, Now, Intensity)
            Stage("Entities", DrawEntities, Now, Intensity)
            -- DrawSprite оставил на себе материал спрайта - сбрасываем СРАЗУ,
            -- иначе дым/глобальные/пост-эффекты и весь HUD рисуются им же
            GMM.Maze.ResetSurfaceState()
            -- таймер мерцающих ворот: поверх стен и спрайтов, чтобы читался
            Stage("FlickerTimers", GMM.Maze.DrawFlickerTimers, Now)
            GMM.Maze.ResetSurfaceState()
            Stage("Shadows", DrawShadows, Now, Intensity)
            Stage("Models3D", DrawModels3D, Now)
            -- 3D-проход тоже может оставить blend/colormod/материал: гасим
            GMM.Maze.ResetSurfaceState()
            Stage("Smoke", DrawSmoke, Now)
            Stage("Hallucinations", DrawHallucinations, Now, Intensity)
            Stage("Global", DrawGlobal, Now, Intensity)
            -- цифровые узоры распада: поверх мира, но до виньетки/сканлайнов
            Stage("GlitchFX", GMM.Maze.DrawGlitchFX, Now, Intensity)
            GMM.Maze.ResetSurfaceState()
            Stage("PostFX", DrawPostFX, Now, Intensity)
        end

        -- фаза: бирюзовая кромка, таймер и лёгкая дымка поверх мира
        local DrawPhaseOverlay = function(Now)
            local Left = PhaseUntilLocal - CurTime()
            if Left <= 0 then return end
            local Pl = 0.5 + 0.5 * math.sin(Now * 8)
            surface.SetDrawColor(90, 255, 220, 10)
            surface.DrawRect(0, 0, ScreenW, ScreenH)
            surface.SetDrawColor(90, 255, 220, 34 + 30 * Pl)
            surface.DrawOutlinedRect(0, 0, ScreenW, ScreenH, 14)
            draw.SimpleText("ФАЗА: " .. string.format("%.1f", Left) .. "С - СКВОЗЬ СТЕНЫ", "GMM_Maze_SeedSub", ScreenW * 0.5, 64, Color(150, 255, 225, 215), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
        end

        -- интерфейс (НЕ трогаем при смерти - рисуется поверх ровно)
        -- сила банни-хопа: надпись, пока цепочка прыжков копит скорость
        GMM.Maze.DrawHopHUD = function(Now)
            local Stacks = GMM.Maze.ClientHop.Stacks
            if Stacks < 2 then return end
            local Mul = 1 + Stacks * 0.12
            local Pulse = 0.7 + 0.3 * math.sin(Now * 10)
            draw.SimpleText("BUNNY HOP ×" .. string.format("%.2f", Mul), "GMM_Maze_Seed", ScreenW * 0.5, ScreenH * 0.66, Color(120, 255, 200, 225 * Pulse), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            draw.SimpleText("СИЛА: " .. Stacks .. " / 8", "GMM_Maze_SeedSub", ScreenW * 0.5, ScreenH * 0.66 + 26, Color(180, 255, 220, 180), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
        end

        -- расстояние до WITHER в клетках: только на лабиринте 512x512,
        -- надпись по центру у самого верхнего края экрана
        GMM.Maze.DrawWitherHUD = function(Now)
            local M = GMM.Maze.Current
            if not M then return end
            if not (M.Super == true or M.W >= 512) then return end
            local W = nil
            for _, E in pairs(RemoteEnts) do
                if E.Type == ENT_WITHER then W = E break end
            end
            if not W then return end
            local SpanX = M.W * CellSize
            local SpanY = M.H * CellSize
            local DX = W.X - ViewX
            local DY = W.Y - ViewY
            DX = DX - SpanX * math.Round(DX / SpanX)
            DY = DY - SpanY * math.Round(DY / SpanY)
            local Cells = math.max(0, math.floor(math.sqrt(DX * DX + DY * DY) / CellSize + 0.5))
            local Growth = math.Clamp((200 - Cells) / 150, 0, 1)
            local Pulse = 0.5 + 0.5 * math.sin(Now * (4 + 3 * Growth))
            local Word = "КЛЕТОК"
            local Mod10, Mod100 = Cells % 10, Cells % 100
            if Mod10 == 1 and Mod100 ~= 11 then
                Word = "КЛЕТКА"
            elseif Mod10 >= 2 and Mod10 <= 4 and (Mod100 < 12 or Mod100 > 14) then
                Word = "КЛЕТКИ"
            end
            local Txt = "ДО УВЯДАНИЯ: " .. Cells .. " " .. Word
            local FontSize = (15 + Growth * 36) * (1 + 0.12 * Growth * Pulse)
            local Font = "GMM_Maze_Wither_15"
            if FontSize >= 60 then
                Font = "GMM_Maze_Wither_66"
            elseif FontSize >= 52 then
                Font = "GMM_Maze_Wither_56"
            elseif FontSize >= 44 then
                Font = "GMM_Maze_Wither_48"
            elseif FontSize >= 37 then
                Font = "GMM_Maze_Wither_41"
            elseif FontSize >= 31 then
                Font = "GMM_Maze_Wither_34"
            elseif FontSize >= 25 then
                Font = "GMM_Maze_Wither_28"
            elseif FontSize >= 21 then
                Font = "GMM_Maze_Wither_23"
            elseif FontSize >= 17 then
                Font = "GMM_Maze_Wither_19"
            end
            local Alpha = 195 + 55 * Pulse
            draw.SimpleText(Txt, Font, ScreenW * 0.5 + 2, 8, Color(20, 0, 0, 200), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
            draw.SimpleText(Txt, Font, ScreenW * 0.5, 6, Color(255, 90, 90, Alpha), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
            if Cells < 50 then
                local BigFont = (Pulse > 0.5) and "GMM_Maze_Wither_BigPulse" or "GMM_Maze_Wither_Big"
                local TxtNum = string.format("%d", Cells)
                draw.SimpleText(TxtNum, BigFont, ScreenW * 0.5 + 3, ScreenH * 0.5 + 3, Color(20, 0, 0, 220), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
                draw.SimpleText(TxtNum, BigFont, ScreenW * 0.5, ScreenH * 0.5, Color(255, 60, 60, 215 + 40 * Pulse), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
            end
        end

        GMM.Maze.DrawHUD = function()
            if LastFov == 0 then return end
            -- весь HUD рисуется полигонами/квадами без текстуры: белый материал
            -- обязателен, иначе миникарта наследует спрайт из DrawScene
            GMM.Maze.ResetSurfaceState()
            local Now   = RealTime()
            local Stage = GMM.Maze.SafeStage
            -- каждый элемент HUD в собственном pcall: падение одного (например
            -- миникарты на повреждённой ячейке Explored) больше не убирает
            -- радар, сид, детали, здоровье и подсказки
            Stage("Minimap", DrawMinimap, Now)
            Stage("Radar", DrawRadar, Now)
            Stage("WitherHUD", GMM.Maze.DrawWitherHUD, Now)
            Stage("SeedHUD", DrawSeedHUD, Now)
            Stage("PartsHUD", DrawPartsHUD, Now)
            Stage("HealthHUD", DrawHealthHUD, Now)
            Stage("BleedOverlay", DrawBleedOverlay, Now)
            Stage("PhaseOverlay", DrawPhaseOverlay, Now)
            Stage("HopHUD", GMM.Maze.DrawHopHUD, Now)
            Stage("Hints", DrawHints, Now)
            Stage("DeathOverlay", DrawDeathOverlay, Now)
            Stage("WinOverlay", DrawWinOverlay, Now)
            -- полная карта поверх ВСЕГО интерфейса (открывается клавишей M)
            Stage("FullMap", GMM.Maze.DrawFullMap, Now)

            -- ==============================================================
            -- ПЛАШКА ДОСТИЖЕНИЯ РИСУЕТСЯ ПОВЕРХ DARKMAZE.
            -- gmm/shared/achievements.lua рисует её в HUDPaint, а HUDPaint
            -- вызывается РАНЬШЕ DrawOverlay. Наш оверлей закрашивает весь экран
            -- рейкаст-сценой и интерфейсом, поэтому в лабиринте уведомление о
            -- достижении было не видно вовсе («отбрасывалось»).
            -- Перерисовываем его последним слоем через ПУБЛИЧНУЮ функцию модуля
            -- GMM_C.Achievements.RenderNotification.
            -- Повторный вызов за кадр безопасен: очередь плашка снимает только
            -- когда Current == nil, то есть двойная отрисовка не «съедает»
            -- уведомление и не сбрасывает его таймер (StartTime ставится один раз).
            -- ==============================================================
            if GMM_C ~= nil and GMM_C.Achievements ~= nil
                    and type(GMM_C.Achievements.RenderNotification) == "function" then
                -- ВАЖНО: именно GMM.Maze.SafeStage, а не SafeRun. SafeRun -
                -- это local, объявленный НИЖЕ по файлу (после DrawHUD), поэтому
                -- внутри DrawHUD он резолвился бы как nil-глобал и вызов падал
                -- с "attempt to call a nil value" каждый кадр. Поле GMM.Maze.*
                -- резолвится в момент вызова и от порядка определений не зависит.
                -- SafeStage к тому же сам сбрасывает состояние поверхности.
                GMM.Maze.SafeStage("AchievementPopup", GMM_C.Achievements.RenderNotification)
                -- модуль оставляет за собой scissor: гасим, иначе следующий кадр
                -- (или «прозрение» ниже) обрезался бы прямоугольником плашки
                pcall(render.SetScissorRect, 0, 0, 0, 0, false)
            end

            -- ==============================================================
            -- ПРОЗРЕНИЕ: сплошной чёрный квад поверх ВСЕГО - и сцены, и HUD,
            -- поэтому рисуется последним, после всех оверлеев. За 60 секунд
            -- альфа уходит с 255 до 0, и кажется, что игрок постепенно
            -- обретает зрение. Кривая не линейная: первые секунды темнота
            -- держится плотнее, к концу светлеет быстрее - так естественнее.
            -- ==============================================================
            local SightStart = GMM.Maze.SightStart
            if SightStart ~= nil and SightStart > 0 then
                local K = (Now - SightStart) / 60
                if K < 1 then
                    GMM.Maze.ResetSurfaceState()
                    local A = math.Clamp(1 - K, 0, 1)
                    A = A * A * (3 - 2 * A)          -- smoothstep: плавный вход и выход
                    surface.SetDrawColor(0, 0, 0, math.floor(A * 255))
                    surface.DrawRect(0, 0, ScreenW, ScreenH)
                end
            end
        end

        GMM.Maze.Draw = function()
            -- Сцена и HUD НЕЗАВИСИМЫ. Раньше оба вызова шли одним pcall из хука:
            -- исключение в DrawScene (обычно в спрайте) обрывало функцию до
            -- DrawHUD, и миникарта исчезала ЦЕЛИКОМ и МОЛЧА (SafeRun печатал
            -- ошибку только один раз на уникальный текст).
            GMM.Maze.SafeStage("Scene", GMM.Maze.DrawScene)
            GMM.Maze.SafeStage("HUD", GMM.Maze.DrawHUD)
        end

        -- ======================================================================
        -- ОТЛАДОЧНАЯ КОМНАТА: gmm_darkmaze_showroom
        -- ======================================================================
        -- Команда СЕРВЕРНАЯ: сервер проверяет gmm/golu_darkmaze_gate.dat (пишется
        -- при ПЕРВОМ прохождении DARKMAZE) и шлёт net запрашивающему игроку.
        --
        -- Комната чисто клиентская: экспонаты - ClientsideModel и биллборды
        -- материалов, а НЕ энтити. Поэтому у них по построению НЕТ ИИ и их
        -- НЕЛЬЗЯ подобрать. Позиция в лабиринте не меняется.
        --   WASD - ходить, мышь - смотреть, gmm_darkmaze_showroom - выйти
        --
        -- Экспонаты показываются ТАК ЖЕ, как в лабиринте: те же секвенции
        -- (walk/idle), тот же цикл, покачивание BobAmp, подъём FlyHeight с
        -- синусоидой, skin Павла в гневе, YawOffset Спанча, BlackOut Тени,
        -- PlayerColor, дистанционное затемнение - а не застывшая моделька.
        -- ======================================================================
        GMM.Maze.Showroom = false
        GMM.Maze.ShowroomPos = Vector(0, -760, 0)

        -- выход в меню: сервер просит клиента отключиться через N секунд.
        -- RunConsoleCommand("disconnect") выполняется НА КЛИЕНТЕ, поэтому
        -- работает и в одиночной игре (Ply:Kick на локальном хосте - нет).
        net.Receive("GMM_Maze_ToMenu", function()
            local Delay = net.ReadFloat()
            if type(Delay) ~= "number" or Delay < 0.5 then Delay = 0.5 end
            timer.Create("GMM_Maze_ToMenuTimer", Delay, 1, function()
                print("[GMM] [DARKMAZE] DARKMAZE COMPLETED - RETURNING TO MAIN MENU.")
                RunConsoleCommand("disconnect")
            end)
        end)

        net.Receive("GMM_Maze_Showroom", function()
            GMM.Maze.Showroom = not GMM.Maze.Showroom
            GMM.Maze.ShowroomPos = Vector(0, -760, 0)
            print("[GMM] [SHOWROOM] DEBUG ROOM " .. (GMM.Maze.Showroom
                    and "ENABLED: WASD MOVE, MOUSE LOOK, gmm_darkmaze_showroom EXIT"
                    or "DISABLED"))
        end)

        -- ==================================================================
        -- В КОМНАТЕ ПЕРСОНАЖ НЕ ИДЁТ В ЛАБИРИНТЕ.
        -- CreateMove выполняется на клиенте ДО отправки CUserCmd серверу,
        -- поэтому обнулённое движение видит и клиентская предикция, и серверный
        -- Move-хук: рассинхрона и резинового движения не будет.
        -- КНОПКИ НЕ ТРОГАЕМ намеренно: комната читает их через Ply:KeyDown
        -- (WASD для камеры, присед для высоты глаз), а серверный Move при
        -- нулевых Forward/Side выходит рано (if F == 0 and S == 0 then return end),
        -- то есть персонаж гарантированно стоит на месте. Прыжок тоже безопасен:
        -- он лишь ставит AirUntil/стек, а перемещения не даёт.
        -- ==================================================================
        hook.Add("CreateMove", "gmm_Maze_ShowroomInput", function(Cmd)
            if GMM.Maze.Showroom ~= true then return end
            if Cmd.ClearMovement ~= nil then Cmd:ClearMovement() end
        end)

        if GMM.Maze.__ShowNames == nil then
            GMM.Maze.__ShowNames = {
                [ENT_PISECHNIK]  = "Писечник",
                [ENT_PAVEL]      = "Павел (зомби ТВ)",
                [ENT_CRYBIRD]    = "Крайбёрд",
                [ENT_SPONGE]     = "Сраный Спанч (жрёт следы)",
                [ENT_SHADOW]     = "Тень (движется, когда не смотришь)",
                [ENT_GOLU]       = "GOLU (ивент-гигант)",
                [ENT_TV]         = "ТВ со статикой",
                [ENT_CHAIR]      = "Стул",
                [ENT_LAMP]       = "Лампа",
                [ENT_BOX]        = "Ящик / bombbox",
                [ENT_SPIKES]     = "Шипы на полу",
                [ENT_TOILET]     = "Унитаз (Toiletman)",
                [ENT_CARDBOARD]  = "Картонная статуэтка",
                [ENT_SKULL]      = "Хромовый красный череп",
                [ENT_TABLET]     = "Таблетка",
                [ENT_RESET]      = "Существо сброса",
                [ENT_PHASE]      = "ФАЗА (5-10 с сквозь стены)",
                [ENT_GLITCHPILL] = "Глитч-таблетка",
                [ENT_VOIDG]      = "VOID-G (обратное GOLU: сводит с ума)",
                [ENT_WITHER]     = "Wither / Увядание (преследует, не входит в порталы)",
            }
            GMM.Maze.__ShowPartNames = {
                "Шестерня", "Лампа", "Плата", "Ядро", "Катушка",
                "Пружина", "Ключ", "Линза", "Провод", "Диск",
                "Штырь", "Фильтр", "Резонатор", "Катод", "Осколок",
            }
        end

        GMM.Maze.DrawShowroom = function()
            local Ply = LocalPlayer()
            if not IsValid(Ply) then return end

            if GMM.Maze.__ShowModels == nil then
                local Lst = {}
                for Type, MD in pairs(MODEL_DEFS) do Lst[#Lst + 1] = { T = Type, MD = MD } end
                table.sort(Lst, function(a, b) return a.T < b.T end)
                GMM.Maze.__ShowModels = Lst
            end
            if GMM.Maze.__ShowSprites == nil then
                local Lst2 = {}
                pcall(function()
                    for Type, RD in pairs(ENT_RENDER) do
                        if RD ~= nil and (RD[1] ~= nil or Type == ENT_WITHER) then
                            -- ENT_RENDER: [1]=материал, [2]=WorldH, [3]=WorldW, [4]=Anim
                            -- (порядок из сигнатуры DrawSprite(Spr, WX, WY, WorldH, WorldW, ...)).
                            -- Раньше H и W были перепутаны -> шипы выходили высокими
                            -- вместо широких.
                            Lst2[#Lst2 + 1] = { T = Type, Mat = RD[1], H = RD[2] or 90, W = RD[3] or 60 }
                        end
                    end
                end)
                pcall(function()
                    if SPR_GATE ~= nil then
                        Lst2[#Lst2 + 1] = { T = -1, Mat = SPR_GATE, W = 150, H = 120, Name = "Ворота DARKMAZE (открываются после всех деталей лабиринта)" }
                    end
                    for i = 1, #PART_SPRITES do
                        if PART_SPRITES[i] ~= nil then
                            Lst2[#Lst2 + 1] = { T = -100 - i, Mat = PART_SPRITES[i], W = 30, H = 30,
                                                Name = "Деталь " .. i .. ": " .. (GMM.Maze.__ShowPartNames[i] or "?") }
                        end
                    end
                end)
                table.sort(Lst2, function(a, b) return a.T < b.T end)
                GMM.Maze.__ShowSprites = Lst2
            end

            -- ходьба по комнате (клиентская камера, сервер не трогаем)
            local Pos = GMM.Maze.ShowroomPos
            local Ang = Ply:EyeAngles()
            local FwdK, SideK = 0, 0
            if Ply:KeyDown(IN_FORWARD) then FwdK = FwdK + 6 end
            if Ply:KeyDown(IN_BACK) then FwdK = FwdK - 6 end
            if Ply:KeyDown(IN_MOVERIGHT) then SideK = SideK + 6 end
            if Ply:KeyDown(IN_MOVELEFT) then SideK = SideK - 6 end
            if FwdK ~= 0 or SideK ~= 0 then
                local FV = Ang:Forward()
                local RV = Ang:Right()
                FV.z = 0
                RV.z = 0
                if FV:Length() > 0.01 then Pos = Pos + FV:GetNormalized() * FwdK end
                if RV:Length() > 0.01 then Pos = Pos + RV:GetNormalized() * SideK end
                Pos.z = 0
                GMM.Maze.ShowroomPos = Pos
            end

            local Now    = RealTime()
            local Names  = GMM.Maze.__ShowNames
            local Labels = {}
            -- высота глаз ТОЧНО как в лабиринте: EyeHeight (88) минус присед.
            -- Было +64, из-за чего модель в комнате выглядела не так, как в игре,
            -- и сравнивать было невозможно. CrouchAmount живой: его обновляет
            -- GMM.Maze.UpdateCamera, который продолжает работать и в комнате.
            local Eye    = Vector(Pos.x, Pos.y, Pos.z + EyeHeight - CrouchAmount * 18)
            local White  = GMM.Maze.__WhiteMat

            cam.Start3D(Eye, Angle(Ang.p, Ang.y, 0), Ply:GetFOV(), 0, 0, ScrW(), ScrH(), 1, 30000)
            local Ok, Err = pcall(function()
                pcall(render.SuppressEngineLighting, true)
                pcall(render.ResetModelLighting, 0.95, 0.95, 1.0)
                render.SetBlend(1)
                if White ~= nil then render.SetMaterial(White) end
                render.SetColorModulation(1, 1, 1)

                -- ==============================================================
                -- ПОЛ: СЕРЫЙ (не белый), а сетка рисуется ПО ВЕРХ него и выше по Z,
                -- чтобы читалось расстояние от пола до модели.
                -- Цвет задаётся аргументом Color у DrawQuadEasy (vertex color),
                -- а не SetColorModulation - так результат не зависит от того,
                -- какое состояние модуляции осталось от предыдущего экспоната.
                -- ==============================================================
                render.DrawQuadEasy(Vector(600, 1200, -2), Vector(0, 0, 1), 9000, 9000, Color(58, 62, 70, 255), 0)

                -- ПОТОЛОК: ВЫШЕ, чем в коридорах лабиринта, - как в комнатах.
                -- Пол MazeZ, потолок коридора MazeZ + WallHeight (150), здесь -
                -- WallHeight + RoomCeilingExtra. Витрина не давит сверху,
                -- а модели по-прежнему можно сравнивать по габаритам.
                -- Нормаль смотрит ВНИЗ, чтобы плоскость была видна изнутри.
                render.DrawQuadEasy(Vector(600, 1200, WallHeight + GMM.Maze.RoomCeilingExtra),
                        Vector(0, 0, -1), 9000, 9000, Color(24, 27, 33, 255), 0)
                -- балки под потолком: читаются высота и масштаб комнаты
                for gb = -2400, 4200, 800 do
                    render.DrawQuadEasy(Vector(600, gb, WallHeight + GMM.Maze.RoomCeilingExtra - 6),
                            Vector(0, 0, -1), 9000, 14, Color(48, 54, 64, 255), 0)
                end

                -- сетка поверх пола: z = 0.6, шаг 200 юнитов, линия 3 юнита
                for gx = -3000, 4200, 200 do
                    render.DrawQuadEasy(Vector(gx, 1200, 0.6), Vector(0, 0, 1), 3, 9000, Color(116, 126, 146, 255), 0)
                end
                for gy = -3000, 4200, 200 do
                    render.DrawQuadEasy(Vector(600, gy, 0.6), Vector(0, 0, 1), 9000, 3, Color(116, 126, 146, 255), 0)
                end

                -- общая функция: крест на полу под экспонатом + вертикаль до него.
                -- Крест показывает ТОЧКУ standing, вертикаль - ВЫСОТУ над полом
                -- (для черепа и летающих сущностей сразу видно, насколько они подняты).
                local function MarkFloor(X, Y, TopZ)
                    render.DrawQuadEasy(Vector(X, Y, 1.2), Vector(0, 0, 1), 74, 7, Color(255, 214, 120, 255), 0)
                    render.DrawQuadEasy(Vector(X, Y, 1.2), Vector(0, 0, 1), 7, 74, Color(255, 214, 120, 255), 0)
                    render.DrawQuadEasy(Vector(X, Y, 1.4), Vector(0, 0, 1), 16, 16, Color(255, 240, 190, 255), 0)
                    if TopZ > 4 then
                        local Dir = Eye - Vector(X, Y, TopZ * 0.5)
                        Dir.z = 0
                        if Dir:Length() < 1 then Dir = Vector(0, -1, 0) else Dir = Dir:GetNormalized() end
                        render.DrawQuadEasy(Vector(X, Y, TopZ * 0.5), Dir, 2, TopZ, Color(255, 214, 120, 190), 0)
                    end
                end

                -- ==============================================================
                -- РЯД 1: 3D-модели - ЖИВЫЕ, как в лабиринте
                -- ==============================================================
                local List = GMM.Maze.__ShowModels
                local LastRow = 0
                for i = 1, #List do
                    local It = List[i]
                    local MD = It.MD
                    local Col = (i - 1) % 3
                    local Row = math.floor((i - 1) / 3)
                    LastRow = Row
                    local X = (Col - 1) * 380
                    local Y = 320 + Row * 470
                    local Mdl = GetModel(MD.Path, MD.Scale)
                    if IsValid(Mdl) then
                        -- та же выборка walk/idle-секвенций, что и в лабиринте
                        local Anim = ModelAnimSeq[MD.Path]
                        if Anim == nil then
                            local Find = function(NmList)
                                for _, Nm in ipairs(NmList) do
                                    local Sq = Mdl:LookupSequence(Nm)
                                    if Sq >= 0 then return Sq end
                                end
                                return -1
                            end
                            local Walk = Find({ "walk_all", "run_all", "walk", "run", "walk_unarmed", "run_unarmed", "walk_all_holdgun", "walk_holding", "walk_calm", "walkAngry" })
                            local Idle = Find({ "idle_all", "idle", "idle_unarmed", "idle_all_01", "idle_all_02", "idle_subtle", "idle_calm", "idleAngry", "idle1", "idle2" })
                            if Walk < 0 then Walk = 0 end
                            if Idle < 0 then Idle = Walk end
                            Anim = { walk = Walk, idle = Idle }
                            ModelAnimSeq[MD.Path] = Anim
                        end

                        -- в комнате сущность «идёт на месте» - как при преследовании
                        Mdl:SetSequence(Anim.walk)
                        Mdl:SetCycle((Now * 0.9 + It.T * 0.13) % 1)
                        if MD.AngrySkin then Mdl:SetSkin(MD.AngrySkin) end

                        local ScaleMul = 1
                        local Bob = 0
                        if (MD.BobAmp or 0) > 0 then
                            Bob = math.sin(Now * 1.7 + X * 0.04) * MD.BobAmp
                        end
                        -- лёгкое «дыхание» масштаба - как глитч-пульс в лабиринте
                        ScaleMul = 1 + math.sin(Now * 1.3 + It.T) * 0.012
                        Mdl:SetModelScale((MD.Scale or 1) * ScaleMul, 0)

                        -- подъём над полом с той же синусоидой, что в лабиринте
                        local Fly = MD.FlyHeight or 0
                        if Fly > 0 then Fly = Fly + math.sin(Now * 2 + It.T) * 8 end
                        local BaseZ = ModelFloorZ(MD.Path, (MD.Scale or 1) * ScaleMul, 0) + Fly

                        Mdl:SetPos(Vector(X, Y, BaseZ + Bob))
                        -- медленный поворот + YawOffset, чтобы модель можно было осмотреть
                        Mdl:SetAngles(Angle(0, (Now * 22 + It.T * 37 + (MD.YawOffset or 0)) % 360, 0))
                        Mdl:SetupBones()

                        -- дистанционное затемнение как в лабиринте + BlackOut/PlayerColor
                        local D = math.sqrt((X - Eye.x) ^ 2 + (Y - Eye.y) ^ 2)
                        local Bright = math.Clamp(0.45 + (1 - D / 3000) * 0.55, 0.35, 1.05)
                        local CR, CG, CB = Bright * 0.92, Bright * 0.92, Bright
                        if MD.PlayerColor ~= nil then
                            CR = Bright * MD.PlayerColor.x
                            CG = Bright * MD.PlayerColor.y
                            CB = Bright * MD.PlayerColor.z
                        end
                        if MD.BlackOut then CR, CG, CB = 0.02, 0.02, 0.02 end
                        render.SetColorModulation(math.Clamp(CR, 0, 2), math.Clamp(CG, 0, 2), math.Clamp(CB, 0, 2))
                        if MD.PlayerColor ~= nil and Mdl.SetPlayerColor ~= nil then
                            Mdl:SetPlayerColor(MD.PlayerColor)
                        end
                        render.SetBlend(1)
                        Mdl:DrawModel()

                        render.SetColorModulation(1, 1, 1)
                        if White ~= nil then render.SetMaterial(White) end
                        MarkFloor(X, Y, BaseZ + Bob)

                        Labels[#Labels + 1] = { Vector(X, Y, BaseZ + Bob + 165),
                                                (Names[It.T] or ("тип " .. tostring(It.T))) .. "  -  3D-модель" }
                    end
                end

                -- ==============================================================
                -- РЯД 2: спрайты - БИЛЛБОРДЫ, всегда повёрнуты к игроку
                -- ==============================================================
                local Spr = GMM.Maze.__ShowSprites
                local SprBase = 320 + (LastRow + 1) * 470 + 480
                for i = 1, #Spr do
                    local It = Spr[i]
                    local X = (((i - 1) % 4) - 1.5) * 360
                    local Y = SprBase + math.floor((i - 1) / 4) * 420
                    local H = It.H or 90
                    local W = It.W or 60
                    local BobY = math.sin(Now * 1.6 + i * 0.7) * 4
                    if It.T == ENT_WITHER then
                        -- WITHER парит выше и заметнее
                        BobY = math.sin(Now * 2.2 + i * 0.7) * 14 + 18
                    end

                    -- нормаль ОТ спрайта К камере (в плоскости пола) - биллборд.
                    -- Высота отрицательная: с горизонтальной нормалью DrawQuadEasy
                    -- кладёт v=0 вниз, и без этого спрайт вверх ногами.
                    local Dir = Eye - Vector(X, Y, 0)
                    Dir.z = 0
                    if Dir:Length() < 1 then Dir = Vector(0, -1, 0) else Dir = Dir:GetNormalized() end

                    -- цвета как в лабиринте: Ворота пульсируют закрытые/открытые,
                    -- GOLU дышит по альфе
                    local Cl = Color(255, 255, 255, 255)
                    if It.T == -1 then
                        local Fl = 0.5 + 0.5 * math.sin(Now * 1.7)
                        Cl = Color(math.floor(120 * Fl), math.floor(120 * Fl), math.floor(150 * Fl), 255)
                    elseif It.T == ENT_GOLU then
                        Cl = Color(255, 255, 255, math.floor(255 * (0.6 + 0.4 * math.sin(Now * 3.5))))
                    elseif It.T == ENT_GLITCHPILL then
                        -- глитч-таблетка: случайный цвет КАЖДЫЙ КАДР, как в лабиринте.
                        -- Здесь math.random уместен: биллборд один, согласовывать
                        -- колонки между собой не нужно.
                        Cl = Color(math.random(40, 255), math.random(40, 255), math.random(40, 255), 255)
                    end

                    if It.T == ENT_WITHER and It.Mat == nil then
                        -- пока спрайт wither не нарисован: большой чёрный
                        -- крутящийся квадрат-заглушка (как в лабиринте)
                        local Sq = math.max(W, H) * 0.88
                        if White ~= nil then render.SetMaterial(White) end
                        render.SetColorModulation(0, 0, 0)
                        render.SetBlend(1)
                        render.DrawQuadEasy(Vector(X, Y, H * 0.5 + BobY), Dir, Sq, -Sq, Color(0, 0, 0, 255), (Now * 90) % 360)
                        render.SetColorModulation(1, 1, 1)
                    else
                        render.SetMaterial(It.Mat)
                        render.SetColorModulation(1, 1, 1)
                        render.SetBlend(1)
                        render.DrawQuadEasy(Vector(X, Y, H * 0.5 + BobY), Dir, W, -H, Cl, 0)
                    end

                    if White ~= nil then render.SetMaterial(White) end
                    MarkFloor(X, Y, H + BobY)

                    Labels[#Labels + 1] = { Vector(X, Y, H + BobY + 60),
                                            (It.Name or Names[It.T] or ("тип " .. tostring(It.T))) .. "  -  спрайт (биллборд)" }
                end

                -- ==============================================================
                -- ЭКСПОНАТ «ИГРОК»: БИЛЛБОРД-СПРАЙТ С ТОЙ ЖЕ ТЕКСТУРОЙ.
                -- Текстура: materials/woowz_map/gm_garrymod_map_by_woowz_map_garry_game/
                --           other/darkmaze/player.png (или player.vmt).
                -- Цвет умножается (multiply), как и у игроков в лабиринте.
                -- Стоит слева от первого ряда, виден сразу при входе.
                -- ==============================================================
                local PlayerX = -760
                local PlayerY = 200
                local PlayerDir = Eye - Vector(PlayerX, PlayerY, 0)
                PlayerDir.z = 0
                if PlayerDir:Length() < 1 then
                    PlayerDir = Vector(0, -1, 0)
                else
                    PlayerDir = PlayerDir:GetNormalized()
                end

                local PlBob  = math.sin(Now * 1.4) * 3
                -- в шоуруме ровно тот же рост, что у игрока в лабиринте
                local BodyH = GMM.Maze.PlayerSpriteHeight or 88
                local BodyW = GMM.Maze.PlayerSpriteWidth or (BodyH * 0.5)
                local PlayerTint = GMM.Maze.PlayerTint(Ply)
                local PlayerMat  = GMM.Maze.PlayerSprite

                if PlayerMat ~= nil and not PlayerMat:IsError() then
                    render.SetMaterial(PlayerMat)
                    render.SetColorModulation(PlayerTint.r / 255, PlayerTint.g / 255, PlayerTint.b / 255)
                    render.SetBlend(1)
                    render.DrawQuadEasy(Vector(PlayerX, PlayerY, PlBob + BodyH * 0.5), PlayerDir,
                            BodyW, -BodyH, Color(255, 255, 255, 255), 0)
                    render.SetColorModulation(1, 1, 1)
                else
                    -- файла ещё нет: маджента-заглушка на месте будущей текстуры
                    if White ~= nil then render.SetMaterial(White) end
                    render.SetColorModulation(1, 1, 1)
                    render.DrawQuadEasy(Vector(PlayerX, PlayerY, PlBob + BodyH * 0.5), PlayerDir,
                            BodyW, -BodyH, Color(255, 0, 255, 255), 0)
                    render.DrawQuadEasy(Vector(PlayerX, PlayerY, PlBob + BodyH * 0.5), PlayerDir,
                            BodyW * 0.5, -BodyH * 0.5, Color(20, 0, 20, 255), 0)
                end

                if White ~= nil then render.SetMaterial(White) end
                MarkFloor(PlayerX, PlayerY, PlBob + BodyH)
                Labels[#Labels + 1] = { Vector(PlayerX, PlayerY, PlBob + BodyH + 60),
                                        Ply:Nick() .. "  |  PLAYER SPRITE: " .. GMM.Maze.PlayerSpritePath }
            end)

            render.SetColorModulation(1, 1, 1)
            render.SetBlend(1)
            pcall(render.SuppressEngineLighting, false)
            cam.End3D()

            if not Ok and GMM.Maze.ShowroomErr ~= Err then
                GMM.Maze.ShowroomErr = Err
                print("[GMM] [ERROR] FAILED Showroom: " .. tostring(Err) .. "!")
            end

            GMM.Maze.ResetSurfaceState()
            for k = 1, #Labels do
                local SP = Labels[k][1]:ToScreen()
                if SP.visible then
                    draw.SimpleText(Labels[k][2], "GMM_Maze_SeedSub", SP.x, SP.y,
                            Color(235, 235, 245, 235), TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
                end
            end
            GMM.Maze.ResetSurfaceState()

            draw.SimpleText("ОТЛАДОЧНАЯ КОМНАТА: модели без ИИ, подобрать нельзя  |  WASD ходить, мышь смотреть, gmm_darkmaze_showroom выйти",
                    "GMM_Maze_SeedSub", ScrW() * 0.5, 24, Color(255, 225, 150, 235), TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
        end




        -- ----------------------------------------------------------------------
        -- Страховочная сетка: в GMod ошибка внутри хука УДАЛЯЕТ хук навсегда
        -- (поэтому раньше интерфейс пропадал целиком). Все критичные хуки
        -- выполняются через pcall, ошибка логируется один раз (без спама).
        -- ----------------------------------------------------------------------
        local HookErrors = {}
        local SafeRun = function(HookName, Fn)
            local Ok, Err = pcall(Fn)
            if not Ok and HookErrors[Err] == nil then
                HookErrors[Err] = true
                print("[GMM] [ERROR] FAILED hook [" .. HookName .. "]: " .. tostring(Err) .. "!")
            end
        end

        do
            local CleanupSmooth = function()
                for Ply in pairs(PlayerSmooth) do
                    if not IsValid(Ply) then PlayerSmooth[Ply] = nil end
                end
                local Tints = GMM.Maze.__PlayerTints
                if Tints ~= nil then
                    for Ply in pairs(Tints) do
                        if not IsValid(Ply) then Tints[Ply] = nil end
                    end
                end
            end

            hook.Add("Think", "gmm_Maze_SmoothCleanup", function()
                SafeRun("Think", CleanupSmooth)
                if GMM.Maze.Active and GMM.Maze.Current
                        and not (GMM.Limbo and GMM.Limbo.Restricted) then
                    local NowT = RealTime()
                    if NowT >= (GMM.Maze.__NextUiSweep or 0) then
                        GMM.Maze.__NextUiSweep = NowT + 0.5
                        if GMM.Maze.SuppressModUI then
                            SafeRun("SuppressModUI", function() GMM.Maze.SuppressModUI(true) end)
                        end
                    end
                end
            end)
        end

        hook.Add("RenderScene", "gmm_Maze_Render", function()
            if not GMM.Maze.Current then return end
            -- экран лимбо ("ДОСТУП ЗАПРЕЩЁН") важнее лабиринта
            if GMM.Limbo and GMM.Limbo.Restricted then return end
            SafeRun("RenderScene", GMM.Maze.Update)
            render.Clear(0, 0, 0, 255, true, true)
            return true
        end)

        -- падение на бок при смерти: сцена рендерится в RT и поворачивается на 90°.
        -- do-блок: 5 локалей живут только здесь (замыкания хуков держат их как апвэлью)
        do
            local DeathRT, DeathMat, DeathRTW, DeathRTH
            local EnsureDeathRT = function()
                local W, H = ScrW(), ScrH()
                if not DeathRT or DeathRTW ~= W or DeathRTH ~= H then
                    DeathRT = GetRenderTarget("GMM_MazeDeathRT", W, H)
                    -- $vertexcolor/$vertexalpha ОБЯЗАТЕЛЬНЫ: без них surface.SetDrawColor
                    -- игнорируется и весь кадр рисуется БЕЛЫМ с сохранённой альфой
                    -- (симптом «цвета пропали, фон чёрный»). $nocull - для DrawPoly.
                    DeathMat = CreateMaterial("GMM_MazeDeathMat", "UnlitGeneric", { ["$basetexture"] = "GMM_MazeDeathRT", ["$vertexcolor"] = "1", ["$vertexalpha"] = "1", ["$nocull"] = "1" })
                    DeathRTW, DeathRTH = W, H
                end
            end

            hook.Add("DrawOverlay", "gmm_Maze_Overlay", function()
                if not GMM.Maze.Current then return end
                if GMM.Limbo and GMM.Limbo.Restricted then return end
                -- отладочная комната полностью заменяет кадр лабиринта
                if GMM.Maze.Showroom == true then
                    SafeRun("Showroom", GMM.Maze.DrawShowroom)
                    return
                end
                local Now = RealTime()
                local Dying = DeathUntil > Now
                local Shaking = ShakeUntil > Now
                if Dying or Shaking then
                    -- ДЕТЕКТОР БЕЛОГО ЭКРАНА №2. В этом проходе сцена рисуется в
                    -- render target DeathRT, а на экран выводится квадом с
                    -- материалом DeathMat ($basetexture = GMM_MazeDeathRT). Если
                    -- RT не создался/не прогрузился, на экран выходит БЕЛЫЙ квад
                    -- (дефолтное содержимое текстуры), а не сцена - и выглядит это
                    -- ровно как «всё стало белым на пару секунд»: Dying живёт 1.6 с,
                    -- Shaking 0.35 с. Срабатывает от урона/смерти, поэтому условие
                    -- и выглядит случайным.
                    if Now > (GMM.Maze.WhiteoutAt or 0) + 2 then
                        GMM.Maze.WhiteoutAt = Now
                        print("[GMM] [RENDER] WHITEOUT CANDIDATE: DEATH/SHAKE RENDER TARGET PASS (DYING="
                                .. tostring(Dying) .. ", Shaking=" .. tostring(Shaking) .. "). "
                                .. "IF SCREEN IS WHITE, DEATHRT/DEATHMAT DID NOT LOAD.")
                    end
                    EnsureDeathRT()
                    -- в framebuffer только 3D-сцена
                    render.PushRenderTarget(DeathRT)
                    render.Clear(0, 0, 0, 255, true, true)
                    SafeRun("DrawScene", GMM.Maze.DrawScene)
                    render.PopRenderTarget()
                    local cx, cy = ScreenW * 0.5, ScreenH * 0.5
                    local zoom, roll = 1, 0
                    if Dying then
                        local T = 1 - (DeathUntil - Now) / 1.6
                        roll = T * T * 90            -- заваливаемся на бок
                        zoom = 1 + T * 1.0           -- зум: края не видны при повороте
                        cy = cy + T * ScreenH * 0.12
                    end
                    if Shaking then
                        local Amp = (ShakeUntil - Now) / 0.35 * 16
                        cx = cx + math.Rand(-Amp, Amp)
                        cy = cy + math.Rand(-Amp, Amp)
                    end
                    surface.SetDrawColor(255, 255, 255, 255)
                    surface.SetMaterial(DeathMat)
                    surface.DrawTexturedRectRotated(cx, cy, ScreenW * zoom, ScreenH * zoom, roll)
                    -- КРИТИЧНО: DeathMat (render target) остался привязанным к
                    -- поверхности. Без сброса миникарта во время смерти/тряски
                    -- рисуется содержимым DeathMat -> «серый треугольник» или
                    -- полное исчезновение. Возвращаем белый материал.
                    GMM.Maze.ResetSurfaceState()
                    -- интерфейс поверх, БЕЗ поворота/тряски
                    SafeRun("DrawHUD", GMM.Maze.DrawHUD)
                else
                    SafeRun("DrawOverlay", GMM.Maze.Draw)
                end
            end)
        end

        hook.Add("HUDShouldDraw", "gmm_Maze_HideHUD", function()
            if GMM.Maze.Current then return false end
        end)

        hook.Add("SpawnMenuOpen", "gmm_Maze_BlockSpawnMenu", function()
            if GMM.Maze.Current then return false end
        end)

        hook.Add("ContextMenuOpen", "gmm_Maze_BlockContextMenu", function()
            if GMM.Maze.Current then return false end
        end)

        hook.Add("ScoreboardShow", "gmm_Maze_BlockScoreboard", function()
            if GMM.Maze.Current then return false end
        end)
    end)()
end
-- <<<< [SECTION:CLIENT] <<<<]==]