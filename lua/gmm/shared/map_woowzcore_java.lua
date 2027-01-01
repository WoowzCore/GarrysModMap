--[[ ======================================================================
    GMM: WOOWZCORE JAVA MAP SUBSYSTEM
    STRICT PURE LUA 5.1. SHARED FILE.

    OPEN API
    GMM.Java.IsPlayerNormal(Ply)
        RETURNS THE SUBJECT MODE FOR Ply OR THE LOCAL SUBJECT.
    GMM.Java.SetPlayerNormal(Value, Ply)
        SERVER SETTER. CLIENT CALLS SEND A REQUEST TO THE SERVER.
    GMM.Java.TogglePlayerNormal(Ply)
        TOGGLES THE MODE AND RETURNS THE NEW VALUE.
    GMM.Java.ApplyPlayerNormal(Ply)
        SERVER. APPLIES WALK MODE OR THE FREE FLYING OBSERVER CAMERA.
    GMM.Java.SendNormalState(Ply)
        SERVER. SENDS THE MODE TO ONE PLAYER.
    GMM.Java.GiveEmptyHands(Ply, Select)
        SERVER. GIVES THE DEFAULT EMPTY HANDS WHEN MISSING.
    GMM.Java.EnsureEmptyHands()
        SERVER. RESTORES EMPTY HANDS FOR EVERY LIVING PLAYER.
    GMM.Java.ForgetNpcEnemy(Ply)
        SERVER. CLEARS THE NPC ENEMY MEMORY POINTED AT Ply.
    GMM.Java.CapturePlayerFOV()
        CLIENT. COPIES THE PLAYER FOV INTO NormalFOV,
        CameraDefaultFOV AND ViewModelReferenceFOV ONCE AT START.
    GMM.Java.GetMouseSensitivity()
        CLIENT. RETURNS sensitivity, m_yaw AND m_pitch.
    GMM.Java.GetCameraSpeedMultiplier()
        CLIENT. SHIFT 4, SHIFT+CAPSLOCK 0.25, CAPSLOCK 0.05, ELSE 1.
    GMM.Java.MoveFOV(Delta, Multiply)
        CLIENT. CHANGES THE FOV WITH THE 1..179 CLAMP.
    GMM.Java.CanRotateCamera(Ply)
        CLIENT. FALSE WHILE THE PHYSGUN IS HELD WITH E PRESSED.
    GMM.Java.IsWeaponHeld()
        CLIENT. TRUE WHEN A REAL WEAPON IS ACTIVE.
    GMM.Java.ClearCameraRecoil(Ply)
        CLEARS VIEW PUNCH EVERY TICK IN CAMERA MODE, SO WEAPONS DO NOT
        KICK THE VIEW.
    GMM.Java.SetHandsVisible(Visible)
        CLIENT. HIDES OR SHOWS THE PLAYER HANDS ENTITY.
    GMM.Java.EnsureHandsWrapper()
        CLIENT. WRAPS GAMEMODE.PreDrawPlayerHands DIRECTLY.
    GMM.Java.EnsureViewModelWrapper()
        CLIENT. WRAPS GAMEMODE.PreDrawViewModel DIRECTLY, SO THE VIEW
        MODEL FREEZE RUNS AFTER EVERY SWEP HOOK AND CANNOT BE UNDONE.
    GMM.Java.SuppressPickupNotices()
        CLIENT. SUPPRESSES WEAPON AND AMMO PICKUP TEXTS.
    GMM.Java.SyncViewModelFOV()
        CLIENT. KEEPS THE VIEW MODEL APPARENT SIZE CONSTANT.
        DRIVES viewmodel_fov INVERSELY TO THE WORLD FOV SO THE MODEL
        ALWAYS LOOKS AS IT DOES AT ViewModelReferenceFOV.
    GMM.Java.CalcViewModel(Weapon, ViewModel, OldPos, OldAng, Pos, Ang)
        CLIENT. CalcViewModelView PASS. ANCHORS THE VIEW MODEL TO THE
        CLIENT CAMERA IN CAMERA MODE AND KEEPS ITS ROLL, SO IT FOLLOWS
        THE INVERTED WORLD EXACTLY AS THE CAMERA DOES.
    GMM.Java.CamState
        CLIENT. Init, Yaw, Pitch, RenderPitch, RenderYaw, Roll,
        Inverted, WrittenYaw, WrittenPitch, PitchPerCount,
        YawPerCount, NextRaw, RawMouseX, RawMouseY.
    GMM.Java.CamReset()
        RESETS CAMERA ANGLES, ARROWS AND THE UPSIDE DOWN STATE.
    GMM.Java.CamComputeRender()
        CONVERTS THE UNWRAPPED PITCH AND YAW INTO RENDER PITCH, YAW
        AND ROLL. ROLL IS 180 WHEN LOOKING PAST THE VERTICAL POLE.
    GMM.Java.ClientResetView()
        CLIENT. RESETS VIEW STATE, FOV AND HOME EDGE DETECTION.
    GMM.Java.ResetCamera()
        CLIENT. HOME. TELEPORTS TO ZERO AND RESETS THE VIEW.
    GMM.Java.RequestReset()
        CLIENT. ASKS THE SERVER TO MOVE THE BODY TO ZERO.
    GMM.Java.UpdateCamera()
        CLIENT. Think PASS. HANDLES WHEEL AND KEY FOV CHANGES.
    GMM.Java.CalcCameraView(Ply, Pos, Angles, Fov)
        CLIENT. CalcView PASS. ADDS THE UPSIDE DOWN ROLL AND THE
        SMOOTH ViewFOV.
    GMM.Hud.WoowzCoreJava()
        CLIENT. DRAWS THE WOOWZCORE JAVA WINDOW HUD: THE WINDOWGUI
        FRAME, BITMAP TITLE, FPS, DECORATIVE WINDOW BUTTONS, REAL TIME
        CLOCK, AND THE COMPASS MODEL. DRAWN ONLY WHEN THE JAVA HUD IS THE
        ACTIVE HUD (CONVAR hud OR THE MAP DEFAULT).
    GMM.Java.WorldRadius
        SHARED. RADIUS OF THE PLAYABLE SPHERE, 15000 UNITS FROM THE ORIGIN.
    GMM.Java.WorldWalkMargin
        SHARED. WALK MODE WRAPS THIS CLOSE TO THE SPHERE BECAUSE THE
        PLAYER HULL STOPS SHORT OF THE BOUNDARY.
    GMM.Java.WorldCleanMargin
        SERVER. PROPS AND NPCS WITHIN THIS DISTANCE OF THE SPHERE ARE
        DELETED INSTEAD OF WRAPPED.
    GMM.Java.WrapWorldPosition(Pos, WishX, WishY, Walking)
        SHARED. RETURNS THE OPPOSITE SIDE POSITION OR NIL WHEN INSIDE.
    GMM.Hud.WoowzCoreJava_ShouldDraw(Name)
        RETURNS FALSE FOR SUPPRESSED DEFAULT HUD ELEMENTS.
    GMM.Hud.WoowzCoreJava_DrawDeathNotice()
        SUPPRESSES DEATH NOTICES.
    GMM.Hud.WoowzCoreJava_HUDDrawTargetID()
        SUPPRESSES TARGET ID.
    GMM.Java.GetSkyboxMaterial()
        RETURNS THE IMPORTED PNG MATERIAL OR NIL.
    GMM.Java.DrawSkyboxScreen()
        SCREEN SPACE PASS, EXACT FULLSCREEN STRETCH.
    GMM.Java.GetSphereMaterial()
        IMPORTS sky2.png AND BUILDS THE gmm_java_sky2 MODEL MATERIAL.
    GMM.Java.ApplySphereMaterial(Sphere)
        APPLIES gmm_java_sky2 TO THE SPHERE SUB MATERIAL INDEX 0.
    GMM.Java.EnsureSphere()
        CREATES THE ClientsideModel WITH RETRIES WHILE CONTENT LOADS.
    GMM.Java.MeasureSphere(Sphere)
        MEASURES THE MODEL BOUNDS AND APPLIES THE AUTO SCALE.
    GMM.Java.StartSphereRetry()
        STARTS OR RESTARTS THE CONTENT RETRY TIMER.
    GMM.Java.GetSphereEntity()
        RETURNS THE CACHED ClientsideModel OR NIL.
    GMM.Java.DrawSkyboxSphere()
        3D PASS. DRAWS THE SPHERE CENTERED ON THE CAMERA.
    GMM.Java.ResetSkybox()
        CLEARS THE CACHED PNG MATERIAL AND THE SKY SPHERE CACHE.
    GMM.Java.Models
        ENUM OF PORTED SCENE MODELS FOR GMM.Java.SpawnObject.
    GMM.Java.SpawnObject(Model, Pos, Size, Rotation)
        SERVER. SPAWNS A SCENE MODEL AT JAVA WORLD POSITION Pos WITH JAVA
        Transform.Scale Size AND OPTIONAL JAVA EULER Rotation IN DEGREES.
        APPLIES THE PORT TRANSFORM TABLE: SCALE, ROTATION AND ORIGIN OFFSET
        CORRECTION. NON-UNIFORM Size VECTORS USE THE GEOMETRIC MEAN SCALE.
    GMM.Java.HasScene()
        SERVER. TRUE WHEN ANY GMMJavaScene PROP EXISTS.
    GMM.Java.CreateScene()
        SERVER. REMOVES PREVIOUS SCENE PROPS AND BUILDS THE FIRST SCENE.

    CAMERA
        MOUSE ROTATION IS TAKEN FROM THE ENGINE Cmd VIEW ANGLES, SO
        SENSITIVITY, ACCELERATION AND RAW INPUT ARE EXACTLY THE PLAYER
        ONES. ARROWS ARE APPLIED IN THE SAME CreateMove TICK WITH
        engine.TickInterval, SO THEY NEVER LAG BEHIND.
        PITCH IS A CONTINUOUS CYCLE 0..360 AND NEVER CLAMPED:
        0..90 IS UPRIGHT, 90..270 IS UPSIDE DOWN WITH ROLL 180 AND
        REFLECTED PITCH, 270..360 IS UPRIGHT AGAIN. THE SEAM IS
        HANDLED BY KEEPING THE ACCUMULATED ANGLE AND SWITCHING TO RAW
        MOUSE COUNTS FOR ONE TICK AFTER EVERY FLIP.
        WASD FLY. SPACE UP. LEFT CONTROL DOWN. SHIFT 4X.
        SHIFT+CAPSLOCK 0.25X. CAPSLOCK 0.05X.
        EQUAL DECREASES FOV. MINUS INCREASES FOV AT 45 DEGREES PER
        SECOND, SCALED BY THE SPEED MULTIPLIER. THE WHEEL ZOOMS WITH
        POWER = |STEPS|^2 / 20 AND ONLY WHEN NO REAL WEAPON IS HELD.
        HOME WORKS ONLY IN CAMERA MODE AND RESETS POSITION AND VIEW.

    VIEW MODEL
        PLAYER FOV IS NEVER TOUCHED. viewmodel_fov IS INVERTED AGAINST
        THE WORLD FOV:
        viewmodel_fov = base - ViewModelCompensation * (world - ref)
        WITH ViewModelCompensation 0.994 THE VIEW MODEL KEEPS THE SAME
        APPARENT SIZE IT HAS AT ViewModelReferenceFOV. THE REFERENCE IS
        THE PLAYER FOV CAPTURED AT MAP START, SO NORMAL MODE NEVER
        CHANGES viewmodel_fov. THE ORIGINAL VALUE IS RESTORED ON
        SHUTDOWN. THE ACTIVE WEAPON IS NEVER STRIPPED, SO THE VIEW
        MODEL STAYS IN HANDS IN BOTH MODES.
        CalcViewModelView RETURNS THE CAMERA POSITION AND ANGLES WITH
        ROLL, SO THE VIEW MODEL IS ANCHORED TO THE CAMERA AND FOLLOWS
        THE INVERTED WORLD.

    MODES
        NORMAL: VISIBLE SUBJECT IN NOCLIP. WEAPONS AND TOOLS WORK.
        CAMERA: THE SAME BODY IN NOCLIP WITH A HIDDEN MODEL. THE BODY
        FOLLOWS THE VIEW, SO TOOLS SPAWN AT THE CAMERA. NPCS FORGET
        THE SUBJECT AND IT HAS NO COLLISION WITH OTHER ENTITIES.
        THE ACTIVE WEAPON IS KEPT AND ITS CLIPS AND RESERVE AMMO ARE
        REFILLED EVERY TICK, SO RELOADING IS NEVER REQUIRED. FIRE AND
        SECONDARY DELAYS ARE CLAMPED TO CameraFireDelay ON BOTH REALMS.
        VIEW PUNCH IS CLEARED EVERY TICK, SO GUNS DO NOT KICK THE VIEW.
        THE VIEW MODEL IS HELD ON ITS IDLE POSE, SO FIRE AND RELOAD
        ANIMATIONS NEVER PLAY. THE FREEZE RUNS THROUGH THE GAMEMODE
        PreDrawViewModel CHAIN AFTER ANY SWEP HOOK, SO SWEP CODE CANNOT
        OVERRIDE IT.
        A PROP SPAWNED FURTHER THAN 512 UNITS FROM THE CAMERA IS MOVED
        CLOSE IN FRONT OF IT INSTEAD OF THE FAR TRACE ENDPOINT.
        MODE SWITCH NEVER RESPAWNS THE BODY. CameraFOV IS PRESERVED
        ACROSS SWITCHES AND IS LERPED THROUGH ViewFOV.
        A SPAWN OR RESPAWN RESETS THE VIEW AND RESTORES THE FOV.

    COMMAND
        gmm_woowzcore_changeplayerstate
        NO ARGUMENT TOGGLES THE MODE.
        normal OR 1 SWITCHES TO THE VISIBLE SUBJECT.
        camera OR 0 SWITCHES TO THE FREE FLYING CAMERA.
        CLIENT THINK POLLS THE PHYSICAL t KEY WITH EDGE DETECTION,
        SO THE MODE SWITCH NEVER TOUCHES THE PLAYER CONFIG. THE DEFAULT
        impulse 201 SPRAY IS BLOCKED ON t.

    NETWORK
        gmm_wcj_normal: BOOL SUBJECT MODE SENT TO ONE PLAYER.
        gmm_wcj_normal_request: BOOL REQUEST SENT TO THE SERVER.
        gmm_wcj_reset: RESET REQUEST SENT TO THE SERVER.
====================================================================== ]]

GMM     = GMM or {}
GMM.Hud = GMM.Hud or {}

local SuppressedHud = {
    CHudHealth          = true,
    CHudBattery         = true,
    CHudSuitPower       = true,
    CHudAmmo            = true,
    CHudSecondaryAmmo   = true,
    CHudCrosshair       = true,
    CHudHistoryResource = true,
    CHudPickup          = true,
    CHudDeathNotice     = true,
    CHudZoom            = true
}

if CLIENT then
    local HudPath__ = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/java/"

    local WoowzUnknownGlyph = { 0, 0, 1 }

    local WoowzGlyphs = {
        [" "]        = { -1, -1, 0.6 },
        ["!"]        = { 12, 1, 0.2 },
        ["\""]       = { 3, 1, 0.3 },
        ["#"]        = { 7, 2, 0.7 },
        ["$"]        = { 6, 2, 0.6 },
        ["%"]        = { 16, 0, 1 },
        ["&"]        = { 5, 2, 0.6 },
        ["'"]        = { 2, 1, 0.2 },
        ["("]        = { 14, 1, 0.3 },
        [")"]        = { 15, 1, 0.3 },
        ["*"]        = { 11, 0, 0.5 },
        ["+"]        = { 13, 0, 1 },
        [","]        = { 1, 1, 0.2 },
        ["-"]        = { 12, 0, 1 },
        ["."]        = { 0, 1, 0.2 },
        ["/"]        = { 10, 1, 0.6 },
        ["0"]        = { 1, 0, 0.6 },
        ["1"]        = { 2, 0, 0.6 },
        ["2"]        = { 3, 0, 0.6 },
        ["3"]        = { 4, 0, 0.6 },
        ["4"]        = { 5, 0, 0.6 },
        ["5"]        = { 6, 0, 0.6 },
        ["6"]        = { 7, 0, 0.6 },
        ["7"]        = { 8, 0, 0.6 },
        ["8"]        = { 9, 0, 0.6 },
        ["9"]        = { 10, 0, 0.6 },
        [":"]        = { 1, 2, 0.2 },
        [";"]        = { 2, 2, 0.2 },
        ["<"]        = { 6, 1, 1 },
        ["="]        = { 14, 0, 1 },
        [">"]        = { 7, 1, 1 },
        ["?"]        = { 13, 1, 0.3 },
        ["@"]        = { 3, 2, 1 },
        ["A"]        = { 0, 3, 0.6 },
        ["B"]        = { 1, 3, 0.6 },
        ["C"]        = { 2, 3, 0.6 },
        ["D"]        = { 3, 3, 0.6 },
        ["E"]        = { 4, 3, 0.6 },
        ["F"]        = { 5, 3, 0.6 },
        ["G"]        = { 6, 3, 0.6 },
        ["H"]        = { 7, 3, 0.6 },
        ["I"]        = { 8, 3, 0.3 },
        ["J"]        = { 9, 3, 0.6 },
        ["K"]        = { 10, 3, 0.6 },
        ["L"]        = { 11, 3, 0.6 },
        ["M"]        = { 12, 3, 0.6 },
        ["N"]        = { 13, 3, 0.6 },
        ["O"]        = { 14, 3, 0.6 },
        ["P"]        = { 15, 3, 0.6 },
        ["Q"]        = { 16, 3, 0.6 },
        ["R"]        = { 17, 3, 0.6 },
        ["S"]        = { 18, 3, 0.6 },
        ["T"]        = { 19, 3, 0.8 },
        ["U"]        = { 20, 3, 0.8 },
        ["V"]        = { 21, 3, 0.8 },
        ["W"]        = { 22, 3, 0.6 },
        ["X"]        = { 23, 3, 0.6 },
        ["Y"]        = { 24, 3, 0.6 },
        ["Z"]        = { 25, 3, 0.6 },
        ["["]        = { 16, 1, 0.3 },
        ["\\"]       = { 11, 1, 0.6 },
        ["]"]        = { 17, 1, 0.3 },
        ["^"]        = { 5, 1, 0.6 },
        ["_"]        = { 8, 1, 1 },
        ["`"]        = { 4, 1, 0.2 },
        ["a"]        = { 0, 4, 0.6 },
        ["b"]        = { 1, 4, 0.6 },
        ["c"]        = { 2, 4, 0.6 },
        ["d"]        = { 3, 4, 0.6 },
        ["e"]        = { 4, 4, 0.6 },
        ["f"]        = { 5, 4, 0.5 },
        ["g"]        = { 6, 4, 0.5 },
        ["h"]        = { 7, 4, 0.6 },
        ["i"]        = { 8, 4, 0.3 },
        ["j"]        = { 9, 4, 0.3 },
        ["k"]        = { 10, 4, 0.6 },
        ["l"]        = { 11, 4, 0.3 },
        ["m"]        = { 12, 4, 0.7 },
        ["n"]        = { 13, 4, 0.6 },
        ["o"]        = { 14, 4, 0.6 },
        ["p"]        = { 15, 4, 0.6 },
        ["q"]        = { 16, 4, 0.6 },
        ["r"]        = { 17, 4, 0.6 },
        ["s"]        = { 18, 4, 0.5 },
        ["t"]        = { 19, 4, 0.5 },
        ["u"]        = { 20, 4, 0.5 },
        ["v"]        = { 21, 4, 0.5 },
        ["w"]        = { 22, 4, 0.6 },
        ["x"]        = { 23, 4, 0.5 },
        ["y"]        = { 24, 4, 0.5 },
        ["z"]        = { 25, 4, 0.5 },
        ["{"]        = { 18, 1, 0.3 },
        ["|"]        = { 9, 1, 0.1 },
        ["}"]        = { 19, 1, 0.3 },
        ["~"]        = { 0, 2, 1 },
        ["§"]        = { 10, 5, 0.6 },
        ["©"]        = { 0, 5, 0.7 },
        ["«"]        = { 20, 1, 0.6 },
        ["¬"]        = { 8, 2, 1 },
        ["®"]        = { 7, 5, 0.7 },
        ["±"]        = { 17, 0, 1 },
        ["»"]        = { 21, 1, 0.6 },
        ["¼"]        = { 18, 0, 0.3 },
        ["½"]        = { 19, 0, 0.3 },
        ["¾"]        = { 20, 0, 0.3 },
        ["Ё"]        = { 5, 5, 0.6 },
        ["А"]        = { 0, 3, 0.6 },
        ["Б"]        = { 1, 5, 0.6 },
        ["В"]        = { 2, 5, 0.6 },
        ["Г"]        = { 3, 5, 0.6 },
        ["Д"]        = { 4, 5, 0.6 },
        ["Е"]        = { 4, 3, 0.6 },
        ["Ж"]        = { 6, 5, 0.8 },
        ["З"]        = { 4, 0, 0.6 },
        ["И"]        = { 8, 5, 0.6 },
        ["Й"]        = { 9, 5, 0.6 },
        ["К"]        = { 10, 3, 0.6 },
        ["Л"]        = { 11, 5, 0.6 },
        ["М"]        = { 12, 3, 0.6 },
        ["Н"]        = { 7, 3, 0.6 },
        ["О"]        = { 14, 3, 0.6 },
        ["П"]        = { 14, 5, 0.6 },
        ["Р"]        = { 15, 3, 0.6 },
        ["С"]        = { 2, 3, 0.6 },
        ["Т"]        = { 19, 3, 0.8 },
        ["У"]        = { 15, 5, 0.8 },
        ["Ф"]        = { 16, 5, 0.8 },
        ["Х"]        = { 23, 3, 0.6 },
        ["Ц"]        = { 17, 5, 0.6 },
        ["Ч"]        = { 18, 5, 0.6 },
        ["Ш"]        = { 19, 5, 0.6 },
        ["Щ"]        = { 20, 5, 0.6 },
        ["Ъ"]        = { 21, 5, 0.6 },
        ["Ы"]        = { 22, 5, 0.6 },
        ["Ь"]        = { 23, 5, 0.6 },
        ["Э"]        = { 24, 5, 0.6 },
        ["Ю"]        = { 25, 5, 0.6 },
        ["Я"]        = { 26, 5, 0.6 },
        ["а"]        = { 0, 6, 0.6 },
        ["б"]        = { 1, 6, 0.6 },
        ["в"]        = { 2, 6, 0.6 },
        ["г"]        = { 3, 6, 0.6 },
        ["д"]        = { 4, 6, 0.6 },
        ["е"]        = { 4, 4, 0.6 },
        ["ж"]        = { 6, 6, 0.6 },
        ["з"]        = { 7, 6, 0.6 },
        ["и"]        = { 8, 6, 0.6 },
        ["й"]        = { 9, 6, 0.6 },
        ["к"]        = { 10, 6, 0.6 },
        ["л"]        = { 11, 6, 0.6 },
        ["м"]        = { 12, 6, 0.6 },
        ["н"]        = { 13, 6, 0.6 },
        ["о"]        = { 14, 4, 0.6 },
        ["п"]        = { 14, 6, 0.6 },
        ["р"]        = { 15, 4, 0.6 },
        ["с"]        = { 2, 4, 0.6 },
        ["т"]        = { 15, 6, 0.6 },
        ["у"]        = { 24, 4, 0.6 },
        ["ф"]        = { 16, 6, 0.6 },
        ["х"]        = { 23, 4, 0.6 },
        ["ц"]        = { 17, 6, 0.6 },
        ["ч"]        = { 18, 6, 0.6 },
        ["ш"]        = { 19, 6, 0.6 },
        ["щ"]        = { 20, 6, 0.6 },
        ["ъ"]        = { 21, 6, 0.6 },
        ["ы"]        = { 22, 6, 0.6 },
        ["ь"]        = { 23, 6, 0.6 },
        ["э"]        = { 24, 6, 0.6 },
        ["ю"]        = { 25, 6, 0.6 },
        ["я"]        = { 26, 6, 0.6 },
        ["ё"]        = { 5, 6, 0.6 },
        ["№"]        = { 4, 2, 1 },
        ["≈"]        = { 15, 0, 1 }
    }

    local HudMaterials__ = {}
    local HudMaterialRetryAt__ = 0

    local function GetHudMaterial__(Name__)
        local Path__ = HudPath__ .. Name__
        local Mat__ = HudMaterials__[Path__]
        local Now__ = RealTime()

        if Mat__ ~= nil and not Mat__:IsError() then
            return Mat__
        end

        if Mat__ ~= nil and Mat__:IsError() and Now__ < HudMaterialRetryAt__ then
            return nil
        end

        local Import__ = Material(Path__, "noclamp point")

        if Import__ == nil or Import__:IsError() then
            HudMaterialRetryAt__ = Now__ + 1
            HudMaterials__[Path__] = Import__
            return nil
        end

        local Texture__ = Import__:GetTexture("$basetexture")

        if Texture__ == nil then
            HudMaterialRetryAt__ = Now__ + 1
            return nil
        end

        Mat__ = CreateMaterial("gmm_java_hud_" .. string.gsub(Name__, "[^%w]", "_"), "UnlitGeneric", {
            ["$basetexture"]         = Texture__:GetName(),
            ["$vertexcolor"]         = 1,
            ["$vertexalpha"]         = 1,
            ["$translucent"]         = 1,
            ["$nolod"]               = 1,
            ["$nomip"]               = 1,
            ["$pointsamplemagfilter"] = 1
        })

        if Mat__ == nil or Mat__:IsError() then
            HudMaterialRetryAt__ = Now__ + 1
            HudMaterials__[Path__] = Mat__
            return nil
        end

        HudMaterials__[Path__] = Mat__

        return Mat__
    end

    local function NextUtf8Char__(Text__, Index__)
        local Byte__ = string.byte(Text__, Index__)

        if Byte__ == nil then
            return nil, Index__
        end

        local Length__ = 1

        if Byte__ >= 240 then
            Length__ = 4
        elseif Byte__ >= 224 then
            Length__ = 3
        elseif Byte__ >= 192 then
            Length__ = 2
        end

        return string.sub(Text__, Index__, Index__ + Length__ - 1), Index__ + Length__
    end

    local function MeasureText__(Text__, Size__)
        local MaxWidth__ = 0
        local LineWidth__ = 0
        local Lines__ = 1
        local Index__ = 1

        while true do
            local Char__, Next__ = NextUtf8Char__(Text__, Index__)

            if Char__ == nil then
                break
            end

            Index__ = Next__

            if Char__ == "\n" then
                if LineWidth__ > MaxWidth__ then
                    MaxWidth__ = LineWidth__
                end

                LineWidth__ = 0
                Lines__ = Lines__ + 1
            else
                local Glyph__ = WoowzGlyphs[Char__] or WoowzUnknownGlyph

                LineWidth__ = LineWidth__ + Glyph__[3] * Size__
            end
        end

        if LineWidth__ > MaxWidth__ then
            MaxWidth__ = LineWidth__
        end

        return MaxWidth__, Lines__ * Size__ * 2
    end

    local function DrawBitmapText__(Text__, X__, Y__, Size__, Color__, AlignX__, AlignY__)
        if not isstring(Text__) or Text__ == "" or not isnumber(Size__) or Size__ <= 0 then
            return 0, 0
        end

        local Mat__ = GetHudMaterial__("font.png")

        if Mat__ == nil then
            return 0, 0
        end

        local Width__, Height__ = MeasureText__(Text__, Size__)
        local DrawX__ = X__
        local DrawY__ = Y__

        if AlignX__ == TEXT_ALIGN_CENTER then
            DrawX__ = DrawX__ - Width__ * 0.5
        elseif AlignX__ == TEXT_ALIGN_RIGHT then
            DrawX__ = DrawX__ - Width__
        end

        if AlignY__ == TEXT_ALIGN_CENTER then
            DrawY__ = DrawY__ - (Height__ - Size__) * 0.5
        elseif AlignY__ == TEXT_ALIGN_BOTTOM then
            DrawY__ = DrawY__ - (Height__ - Size__)
        end

        surface.SetMaterial(Mat__)
        surface.SetDrawColor(Color__.r or 255, Color__.g or 255, Color__.b or 255, Color__.a or 255)

        local CursorX__ = DrawX__
        local CursorY__ = DrawY__
        local Index__ = 1

        while true do
            local Char__, Next__ = NextUtf8Char__(Text__, Index__)

            if Char__ == nil then
                break
            end

            Index__ = Next__

            if Char__ == "\n" then
                CursorX__ = DrawX__
                CursorY__ = CursorY__ + Size__ * 2
            else
                local Glyph__ = WoowzGlyphs[Char__] or WoowzUnknownGlyph
                local Column__ = Glyph__[1]
                local Row__ = Glyph__[2]

                if Column__ >= 0 and Row__ >= 0 then
                    surface.DrawTexturedRectUV(
                            CursorX__,
                            CursorY__,
                            Size__,
                            Size__,
                            Column__ / 32,
                            Row__ / 8,
                            (Column__ + 1) / 32,
                            (Row__ + 1) / 8
                    )
                end

                CursorX__ = CursorX__ + Glyph__[3] * Size__
            end
        end

        return Width__, Height__
    end

    local function DrawWindowSlice__(Mat__, X__, Y__, Width__, Height__, SX__, SY__, SW__, SH__)
        if Width__ <= 0 or Height__ <= 0 then
            return
        end

        surface.SetMaterial(Mat__)
        surface.SetDrawColor(255, 255, 255, 255)
        surface.DrawTexturedRectUV(
                X__,
                Y__,
                Width__,
                Height__,
                SX__ / 800,
                SY__ / 600,
                (SX__ + SW__) / 800,
                (SY__ + SH__) / 600
        )
    end

    local function DrawWindowFrame__(Mat__, ScreenW__, ScreenH__)
        local Scale__ = ScreenH__ / 600
        local Left__ = 80 * Scale__
        local Right__ = 80 * Scale__
        local Top__ = 128 * Scale__
        local Bottom__ = 88 * Scale__
        local TopRight__ = 210 * Scale__
        local TopEnd__ = 80 * Scale__
        local MiddleW__ = ScreenW__ - Left__ - TopEnd__ - TopRight__
        local BorderH__ = ScreenH__ - Top__ - Bottom__

        DrawWindowSlice__(Mat__, 0, 0, Left__, Top__, 0, 0, 80, 128)

        if MiddleW__ > 0 then
            DrawWindowSlice__(Mat__, Left__, 0, MiddleW__, Top__, 80, 0, 430, 128)
        end

        DrawWindowSlice__(Mat__, ScreenW__ - TopRight__ - TopEnd__, 0, TopEnd__, Top__, 510, 0, 80, 128)
        DrawWindowSlice__(Mat__, ScreenW__ - TopRight__, 0, TopRight__, Top__, 590, 0, 210, 128)

        if BorderH__ > 0 then
            DrawWindowSlice__(Mat__, 0, Top__, Left__, BorderH__, 0, 128, 80, 384)
            DrawWindowSlice__(Mat__, ScreenW__ - Right__, Top__, Right__, BorderH__, 720, 128, 80, 384)
        end

        local BottomY__ = ScreenH__ - Bottom__
        local BottomMiddleW__ = ScreenW__ - Left__ - Right__

        DrawWindowSlice__(Mat__, 0, BottomY__, Left__, Bottom__, 0, 512, 80, 88)

        if BottomMiddleW__ > 0 then
            DrawWindowSlice__(Mat__, Left__, BottomY__, BottomMiddleW__, Bottom__, 80, 512, 640, 88)
        end

        DrawWindowSlice__(Mat__, ScreenW__ - Right__, BottomY__, Right__, Bottom__, 720, 512, 80, 88)
    end

    local function DrawHudButton__(Mat__, Index__, CenterX__, CenterY__, Width__, Height__)
        if Mat__ == nil or Width__ <= 0 or Height__ <= 0 then
            return
        end

        surface.SetMaterial(Mat__)
        surface.SetDrawColor(255, 255, 255, 255)
        surface.DrawTexturedRectUV(
                CenterX__ - Width__ * 0.5,
                CenterY__ - Height__ * 0.5,
                Width__,
                Height__,
                Index__ / 3,
                0,
                (Index__ + 1) / 3,
                0.5
        )
    end

    local function DrawClockHand__(CenterX__, CenterY__, Length__, Width__, Rotation__, Color__)
        if Length__ <= 0 or Width__ <= 0 then
            return
        end

        Length__ = math.max(Length__, 2)
        Width__  = math.max(Width__, 1)

        local Radians__ = math.rad(Rotation__)
        local DirX__   = math.sin(Radians__)
        local DirY__   = -math.cos(Radians__)
        local SideX__  = math.cos(Radians__)
        local SideY__  = math.sin(Radians__)
        local Half__   = Width__ * 0.5
        local TipX__   = CenterX__ + DirX__ * Length__
        local TipY__   = CenterY__ + DirY__ * Length__

        surface.SetDrawColor(Color__.r, Color__.g, Color__.b, Color__.a)
        draw.NoTexture()

        surface.DrawPoly({
            { x = CenterX__ - SideX__ * Half__, y = CenterY__ - SideY__ * Half__ },
            { x = TipX__ - SideX__ * Half__,    y = TipY__ - SideY__ * Half__ },
            { x = TipX__ + SideX__ * Half__,    y = TipY__ + SideY__ * Half__ },
            { x = CenterX__ + SideX__ * Half__, y = CenterY__ + SideY__ * Half__ }
        })
    end

    local CompassModel__ = nil
    local CompassModelRetryAt__ = 0

    local function EnsureCompassModel__()
        if IsValid(CompassModel__) then
            return CompassModel__
        end

        local Now__ = RealTime()

        if Now__ < CompassModelRetryAt__ then
            return nil
        end

        CompassModel__ = ClientsideModel(
                "models/woowz11/other/woowzcore_compass.mdl",
                RENDERGROUP_OTHER
        )

        if not IsValid(CompassModel__) then
            CompassModel__ = nil
            CompassModelRetryAt__ = Now__ + 1
            return nil
        end

        CompassModel__:SetNoDraw(true)
        CompassModel__:SetPos(Vector(0, 0, -20000))

        return CompassModel__
    end

    local function DrawCompass__(CenterX__, CenterY__, Size__, Yaw__, Pitch__)
        local Mdl__ = EnsureCompassModel__()

        if not IsValid(Mdl__) or Size__ <= 0 then
            return
        end

        local Fov__ = 20
        local ViewSize__ = math.max(math.ceil(Size__ * 2), 16)
        local Focal__ = (ViewSize__ * 0.5) / math.tan(math.rad(Fov__ * 0.5))
        local Distance__ = 44.72 * Focal__ / Size__
        local Base__ = Vector(0, 0, -20000)
        local RenderAng__ = Angle(0, 0, 0)

        RenderAng__:RotateAroundAxis(Vector(0, 0, 1), -Yaw__)
        RenderAng__:RotateAroundAxis(Vector(0, 1, 0), -Pitch__)

        Mdl__:SetPos(Base__)
        Mdl__:SetAngles(RenderAng__)

        cam.Start3D(
                Base__ + Vector(Distance__, 0, 0),
                Angle(0, 180, 0),
                Fov__,
                math.floor(CenterX__ - ViewSize__ * 0.5),
                math.floor(CenterY__ - ViewSize__ * 0.5),
                ViewSize__,
                ViewSize__,
                1,
                Distance__ * 4
        )

        render.SuppressEngineLighting(true)
        render.ResetModelLighting(1, 1, 1)
        render.SetModelLighting(BOX_FRONT, 1, 1, 1)
        render.SetModelLighting(BOX_BACK, 1, 1, 1)
        render.SetModelLighting(BOX_RIGHT, 1, 1, 1)
        render.SetModelLighting(BOX_LEFT, 1, 1, 1)
        render.SetModelLighting(BOX_TOP, 1, 1, 1)
        render.SetModelLighting(BOX_BOTTOM, 1, 1, 1)
        render.SetLightingMode(2)
        render.SetBlend(0.999)
        Mdl__:DrawModel()
        render.SetBlend(1)
        render.SetLightingMode(0)
        render.SuppressEngineLighting(false)

        cam.End3D()
        render.SetViewPort(0, 0, ScrW(), ScrH())
    end

    hook.Add("ShutDown", "gmm_java_hud_compass_shutdown", function()
        if IsValid(CompassModel__) then
            CompassModel__:Remove()
        end

        CompassModel__ = nil
    end)

    local FpsValue__ = 60
    local NextFpsAt__ = 0
    local ClockHour__ = 0
    local ClockMinute__ = 0
    local ClockSecond__ = 0
    local NextClockAt__ = 0

    local HudTextColor__       = Color(255, 255, 255, 255)
    local HudFpsBadColor__     = Color(255, 0, 0, 255)
    local HudClockHandColor__  = Color(20, 20, 25, 255)
    local HudClockSecondColor__ = Color(205, 45, 45, 255)

    GMM.Hud.WoowzCoreJava = function()
        local Ply__ = LocalPlayer()

        if not IsValid(Ply__) then
            return
        end

        if not (GMM.Maps ~= nil and GMM.Maps.WoowzCoreJava) then
            if GMM_C == nil or GMM_C.HUD == nil or GMM_C.HUD.Active == nil
                    or GMM_C.HUD.Active ~= GMM.Constant.HUD.WoowzCoreJava then
                return
            end
        end

        local W__ = ScrW()
        local H__ = ScrH()

        if W__ <= 0 or H__ <= 0 then
            return
        end

        local S__ = H__ / 600
        local Now__ = RealTime()

        if Now__ >= NextFpsAt__ then
            NextFpsAt__ = Now__ + 0.2
            FpsValue__ = math.Clamp(math.Round(1 / math.max(FrameTime(), 0.0001)), 1, 9999)
        end

        if Now__ >= NextClockAt__ then
            NextClockAt__ = Now__ + 0.25

            local Time__ = os.date("*t")

            ClockHour__ = Time__.hour or 0
            ClockMinute__ = Time__.min or 0
            ClockSecond__ = Time__.sec or 0
        end

        local WindowMat__ = GetHudMaterial__("windowgui.png")

        if WindowMat__ ~= nil then
            DrawWindowFrame__(WindowMat__, W__, H__)
        end

        DrawBitmapText__(
                "Woowzcore GMM EDITION",
                20 * S__,
                33 * S__,
                25 * S__,
                HudTextColor__,
                TEXT_ALIGN_LEFT,
                TEXT_ALIGN_BOTTOM
        )

        local FpsColor__ = HudTextColor__

        if FpsValue__ < 20 then
            FpsColor__ = HudFpsBadColor__
        end

        DrawBitmapText__(
                "FPS: " .. tostring(FpsValue__),
                40 * S__,
                120 * S__,
                25 * S__,
                FpsColor__,
                TEXT_ALIGN_LEFT,
                TEXT_ALIGN_BOTTOM
        )

        local ButtonsMat__ = GetHudMaterial__("buttons.png")

        if ButtonsMat__ ~= nil then
            local ButtonW__ = 57 * S__
            local ButtonH__ = 22 * S__
            local ButtonY__ = 23 * S__

            DrawHudButton__(ButtonsMat__, 0, W__ - 178 * S__, ButtonY__, ButtonW__, ButtonH__)
            DrawHudButton__(ButtonsMat__, 1, W__ - 109 * S__, ButtonY__, ButtonW__, ButtonH__)
            DrawHudButton__(ButtonsMat__, 2, W__ - 40 * S__, ButtonY__, ButtonW__, ButtonH__)
        end

        local ClockX__ = math.floor(38 * S__)
        local ClockY__ = math.floor(562 * S__)
        local HourAngle__ = ((ClockHour__ % 12) + ClockMinute__ / 60 + ClockSecond__ / 3600) * 30
        local MinuteAngle__ = (ClockMinute__ + ClockSecond__ / 60) * 6
        local SecondAngle__ = ClockSecond__ * 6

        DrawBitmapText__(
                string.format("%02d:%02d", ClockHour__, ClockMinute__),
                ClockX__,
                ClockY__,
                12.5 * S__,
                HudTextColor__,
                TEXT_ALIGN_CENTER,
                TEXT_ALIGN_CENTER
        )

        DrawClockHand__(ClockX__, ClockY__, 12 * S__, 3 * S__, HourAngle__, HudClockHandColor__)
        DrawClockHand__(ClockX__, ClockY__, 20 * S__, 2 * S__, MinuteAngle__, HudClockHandColor__)
        DrawClockHand__(ClockX__, ClockY__, 20 * S__, 1.2 * S__, SecondAngle__, HudClockSecondColor__)
        surface.DrawCircle(
                ClockX__,
                ClockY__,
                math.max(2 * S__, 2),
                HudClockHandColor__.r,
                HudClockHandColor__.g,
                HudClockHandColor__.b,
                255
        )

        local Yaw__ = 0
        local Pitch__ = 0

        if GMM.Java ~= nil and GMM.Java.CamState ~= nil and GMM.Java.IsPlayerNormal ~= nil
                and not GMM.Java.IsPlayerNormal() then
            Yaw__ = GMM.Java.CamState.RenderYaw or 0
            Pitch__ = GMM.Java.CamState.RenderPitch or 0
        else
            local Angles__ = Ply__:EyeAngles()

            if isangle(Angles__) then
                Yaw__ = Angles__.y or 0
                Pitch__ = Angles__.p or 0
            end
        end

        DrawCompass__(W__ * 0.9, H__ * 0.2, 54 * S__, Yaw__, Pitch__)

        local NormalMode__ = not (GMM.Java ~= nil and GMM.Java.IsPlayerNormal ~= nil
                and not GMM.Java.IsPlayerNormal())

        if NormalMode__ and Ply__:Alive() then
            local function FormatAmmoPair__(Clip__, Reserve__)
                local HasClip__    = isnumber(Clip__) and Clip__ >= 0
                local HasReserve__ = isnumber(Reserve__) and Reserve__ >= 0

                if HasClip__ then
                    if HasReserve__ then
                        return tostring(Clip__) .. " / " .. tostring(Reserve__)
                    end
                    return tostring(Clip__)
                elseif HasReserve__ then
                    return tostring(Reserve__)
                end

                return nil
            end

            local Health__ = math.max(0, math.floor(Ply__:Health() or 0))
            local Armor__ = math.max(0, math.floor(Ply__:Armor() or 0))

            local HealthText__ = tostring(Health__)
            local ArmorText__  = tostring(Armor__)

            local HealthT__ = math.Clamp(Health__ / 100, 0, 1)
            local HealthColor__ = Color(255, math.floor(255 * HealthT__), math.floor(255 * HealthT__), 255)

            local ArmorT__ = math.Clamp(Armor__ / 100, 0, 1)
            local ArmorColor__ = Color(
                math.floor(120 * ArmorT__),
                math.floor(70 + 150 * ArmorT__),
                255,
                255
            )

            local AmmoColor__ = Color(255, 220, 60, 255)
            local AltAmmoColor__ = Color(190, 110, 255, 255)

            local PrimaryText__ = nil
            local SecondaryText__ = nil
            local Wep__ = Ply__:GetActiveWeapon()

            if IsValid(Wep__) then
                local PriType__ = Wep__:GetPrimaryAmmoType()
                local PriReserve__ = (PriType__ ~= nil and PriType__ > -1) and Ply__:GetAmmoCount(PriType__) or -1
                PrimaryText__ = FormatAmmoPair__(Wep__:Clip1(), PriReserve__)

                local SecType__ = Wep__:GetSecondaryAmmoType()
                local SecReserve__ = (SecType__ ~= nil and SecType__ > -1) and Ply__:GetAmmoCount(SecType__) or -1
                SecondaryText__ = FormatAmmoPair__(Wep__:Clip2(), SecReserve__)
            end

            local StatSize__ = 25 * S__
            local StatY__ = H__ - 34 * S__
            local StatGap__ = 24 * S__
            local LeftX__ = 96 * S__
            local RightX__ = W__ - 96 * S__

            local HealthW__ = DrawBitmapText__(
                HealthText__,
                LeftX__,
                StatY__,
                StatSize__,
                HealthColor__,
                TEXT_ALIGN_LEFT,
                TEXT_ALIGN_BOTTOM
            )

            if Armor__ > 0 then
                DrawBitmapText__(
                    ArmorText__,
                    LeftX__ + HealthW__ + StatGap__,
                    StatY__,
                    StatSize__,
                    ArmorColor__,
                    TEXT_ALIGN_LEFT,
                    TEXT_ALIGN_BOTTOM
                )
            end

            if PrimaryText__ ~= nil then
                local PrimaryW__ = DrawBitmapText__(
                    PrimaryText__,
                    RightX__,
                    StatY__,
                    StatSize__,
                    AmmoColor__,
                    TEXT_ALIGN_RIGHT,
                    TEXT_ALIGN_BOTTOM
                )

                if SecondaryText__ ~= nil then
                    DrawBitmapText__(
                        SecondaryText__,
                        RightX__ - PrimaryW__ - StatGap__,
                        StatY__,
                        StatSize__,
                        AltAmmoColor__,
                        TEXT_ALIGN_RIGHT,
                        TEXT_ALIGN_BOTTOM
                    )
                end
            elseif SecondaryText__ ~= nil then
                DrawBitmapText__(
                    SecondaryText__,
                    RightX__,
                    StatY__,
                    StatSize__,
                    AltAmmoColor__,
                    TEXT_ALIGN_RIGHT,
                    TEXT_ALIGN_BOTTOM
                )
            end
        end
    end
else
    GMM.Hud.WoowzCoreJava = function()
    end
end

GMM.Hud.WoowzCoreJava_ShouldDraw = function(Name)
    if SuppressedHud[Name] then return false end
end

GMM.Hud.WoowzCoreJava_DrawDeathNotice = function() return false end
GMM.Hud.WoowzCoreJava_HUDDrawTargetID = function() return false end

if not (GMM.Maps ~= nil and GMM.Maps.WoowzCoreJava) then
    return
end

GMM.Java = GMM.Java or {}

GMM.Java.PlayerNormal         = false
GMM.Java.NormalState          = GMM.Java.NormalState or {}
GMM.Java.CameraScroll         = 0
GMM.Java.CameraFOV            = 90
GMM.Java.CameraDefaultFOV     = 90
GMM.Java.CameraMinFOV         = 1
GMM.Java.CameraMaxFOV         = 179
GMM.Java.CameraBaseSpeed      = 300
GMM.Java.CameraBaseRotateSpeed = 90
GMM.Java.CameraFOVRate        = 45
GMM.Java.CameraSpeedMultiplier = 1
GMM.Java.NormalFOV            = 90
GMM.Java.ViewFOV              = 90
GMM.Java.FOVLerpSpeed         = 6
GMM.Java.HomeHeld             = false
GMM.Java.HandsVisible         = true
GMM.Java.NormalFovInit        = false
GMM.Java.FovCaptured          = false

GMM.Java.ViewModelFovConVar    = nil
GMM.Java.ViewModelBaseFOV      = 54
GMM.Java.ViewModelFovInit      = false
GMM.Java.ViewModelReferenceFOV = 90
GMM.Java.ViewModelCompensation = 0.994
GMM.Java.LastViewModelFOV      = -1

GMM.Java.SensitivityConVar = nil
GMM.Java.MouseYawConVar    = nil
GMM.Java.MousePitchConVar  = nil

GMM.Java.EmptyHandsClass      = "gmm_empty_hands"
GMM.Java.EmptyHandsRegistered = false
GMM.Java.CameraFireDelay      = 0.05

GMM.Java.WorldRadius      = 15000
GMM.Java.WorldRadiusSqr   = GMM.Java.WorldRadius * GMM.Java.WorldRadius
GMM.Java.WorldWalkMargin  = 24
GMM.Java.WorldCleanMargin = 8

function GMM.Java.WrapWorldPosition(Pos__, WishX__, WishY__, Walking__)
    if not isvector(Pos__) then
        return nil
    end

    local Radius__    = GMM.Java.WorldRadius
    local RadiusSqr__ = GMM.Java.WorldRadiusSqr
    local X__         = Pos__.x
    local Y__         = Pos__.y
    local Z__         = Pos__.z
    local HorizSqr__  = X__ * X__ + Y__ * Y__
    local DistSqr__   = HorizSqr__ + Z__ * Z__

    WishX__ = WishX__ or 0
    WishY__ = WishY__ or 0

    local Wrap__ = DistSqr__ >= RadiusSqr__

    if not Wrap__ and Walking__ then
        local Limit__   = Radius__ - GMM.Java.WorldWalkMargin
        local Outward__ = X__ * WishX__ + Y__ * WishY__

        if DistSqr__ >= Limit__ * Limit__ and Outward__ > 0 then
            Wrap__ = true
        end
    end

    if not Wrap__ then
        return nil
    end

    local SafeRadius__ = Radius__

    if DistSqr__ >= RadiusSqr__ then
        SafeRadius__ = Radius__ - 1
    end

    local MaxHorizSqr__ = SafeRadius__ * SafeRadius__ - Z__ * Z__

    if MaxHorizSqr__ < 0 then
        MaxHorizSqr__ = 0
    end

    local NewX__ = -X__
    local NewY__ = -Y__
    local NewZ__ = Z__

    if HorizSqr__ > MaxHorizSqr__ and HorizSqr__ > 0 then
        local Scale__ = math.sqrt(MaxHorizSqr__ / HorizSqr__)
        NewX__ = NewX__ * Scale__
        NewY__ = NewY__ * Scale__
    end

    if math.abs(NewZ__) > SafeRadius__ then
        local MaxZ__ = SafeRadius__ - 1

        if NewZ__ < 0 then
            NewZ__ = -MaxZ__
        else
            NewZ__ = MaxZ__
        end
    end

    return Vector(NewX__, NewY__, NewZ__)
end

hook.Add("FinishMove", "gmm_java_world_wrap", function(Ply__, Mv__)
    if not IsValid(Ply__) or Mv__ == nil then
        return
    end

    if CLIENT and Ply__ ~= LocalPlayer() then
        return
    end

    local Walking__ = GMM.Java.IsPlayerNormal(Ply__)
    local WishX__   = 0
    local WishY__   = 0

    if Walking__ then
        local Angles__ = Mv__:GetAngles()

        if isangle(Angles__) then
            local Pitch__ = math.rad(Angles__.p or 0)
            local Yaw__   = math.rad(Angles__.y or 0)
            local CosYaw__   = math.cos(Yaw__)
            local SinYaw__   = math.sin(Yaw__)
            local CosPitch__ = math.cos(Pitch__)
            local ForwardSpeed__ = Mv__:GetForwardSpeed() or 0
            local SideSpeed__    = Mv__:GetSideSpeed() or 0

            WishX__ = CosPitch__ * CosYaw__ * ForwardSpeed__ + SinYaw__ * SideSpeed__
            WishY__ = CosPitch__ * SinYaw__ * ForwardSpeed__ - CosYaw__ * SideSpeed__
        end
    end

    local Wrapped__ = GMM.Java.WrapWorldPosition(Mv__:GetOrigin(), WishX__, WishY__, Walking__)

    if Wrapped__ ~= nil then
        Mv__:SetOrigin(Wrapped__)
    end
end)

GMM.Java.HandsWrappedGamemode      = nil
GMM.Java.OriginalPreDrawPlayerHands = nil
GMM.Java.ViewModelWrapperGamemode  = nil
GMM.Java.OriginalPreDrawViewModel  = nil
GMM.Java.HandsCheckTime            = 0
GMM.Java.HiddenHands               = {}
GMM.Java.PickupNoticesSuppressed   = nil

GMM.Java.SkyboxMaterialPathPNG = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/java/desktop.png"
GMM.Java.SkyboxMaterialFlags   = "noclamp smooth"
GMM.Java.SkyboxColor           = Color(255, 255, 255, 255)
GMM.Java.SkyboxVisible         = true
GMM.Java.SkyboxMaterial        = nil
GMM.Java.SkyboxMaterialTried   = false
GMM.Java.SphereModel           = "models/woowz11/other/skysphere.mdl"
GMM.Java.SphereScale           = 1
GMM.Java.SphereAngle           = Angle(0, 180, 0)
GMM.Java.SphereMaterialPathPNG = "woowz_map/gm_garrymod_map_by_woowz_map_garry_game/woowzcore/java/sky2.png"
GMM.Java.SphereMaterialFlags   = "noclamp smooth"
GMM.Java.SphereMaterialName    = "gmm_java_sky2"
GMM.Java.SphereSubMaterial     = "!gmm_java_sky2"
GMM.Java.SphereMaterial        = nil
GMM.Java.SphereMaterialTried   = false
GMM.Java.SphereMaterialApplied = false
GMM.Java.SphereEntity          = nil
GMM.Java.SphereMissingLogged   = false
GMM.Java.SphereAutoScale       = true
GMM.Java.SphereRadius          = 8000
GMM.Java.SphereBaseRadius      = nil
GMM.Java.SphereRetries         = 0
GMM.Java.SphereMaxRetries      = 120
GMM.Java.SphereDrawTime        = -1
GMM.Java.SphereRender          = nil

local NetNormal        = "gmm_wcj_normal"
local NetNormalRequest = "gmm_wcj_normal_request"
local NetReset         = "gmm_wcj_reset"

-- ----------------------------------------------------------------------

local function RegisterEmptyHands__()
    if GMM.Java.EmptyHandsRegistered then
        return true
    end

    if weapons == nil or weapons.Register == nil then
        return false
    end

    if weapons.GetStored ~= nil and weapons.GetStored(GMM.Java.EmptyHandsClass) ~= nil then
        GMM.Java.EmptyHandsRegistered = true
        return true
    end

    local BaseTable__ = nil

    if weapons.Get ~= nil then
        BaseTable__ = weapons.Get("weapon_base")
    end

    local Empty__ = {
        Base = "weapon_base"
    }

    if istable(BaseTable__) then
        Empty__ = table.Copy(BaseTable__)
    end

    Empty__.Base            = "weapon_base"
    Empty__.PrintName       = "!NULL"
    Empty__.Author          = "GMM"
    Empty__.Contact         = ""
    Empty__.Purpose         = "Оружие по умолчанию. Его нельзя выбросить или удалить."
    Empty__.Category        = "GMM"
    Empty__.Slot            = 0
    Empty__.SlotPos         = 0
    Empty__.Spawnable       = false
    Empty__.AdminOnly       = false
    Empty__.ViewModel       = ""
    Empty__.WorldModel      = ""
    Empty__.UseHands        = false
    Empty__.HoldType        = "normal"
    Empty__.Weight          = 0
    Empty__.AutoSwitchTo    = false
    Empty__.AutoSwitchFrom  = false
    Empty__.AllowDrop       = false
    Empty__.NeverDrop       = true
    Empty__.DrawAmmo        = false
    Empty__.DrawCrosshair   = false
    Empty__.Primary         = { Ammo = "", ClipSize = -1, Automatic = false }
    Empty__.Secondary       = { Ammo = "", ClipSize = -1, Automatic = false }

    function Empty__:Initialize()
    end

    function Empty__:Deploy()
        return true
    end

    function Empty__:Holster()
        return true
    end

    function Empty__:PrimaryAttack()
    end

    function Empty__:SecondaryAttack()
    end

    function Empty__:Reload()
    end

    function Empty__:DrawWorldModel()
    end

    function Empty__:DrawWorldModelTranslucent()
    end

    function Empty__:ShouldDropOnDie()
        return false
    end

    function Empty__:CanBePickedUpByNPCs()
        return false
    end

    function Empty__:OnDrop()
        local Owner__ = nil

        if self.GetOwner ~= nil then
            Owner__ = self:GetOwner()
        end

        if SERVER and IsValid(Owner__) then
            timer.Simple(0, function()
                if IsValid(Owner__) then
                    GMM.Java.GiveEmptyHands(Owner__, false)
                end
            end)
        end
    end

    local Registered__ = pcall(weapons.Register, Empty__, GMM.Java.EmptyHandsClass, true)

    if Registered__ then
        if weapons.GetStored ~= nil then
            GMM.Java.EmptyHandsRegistered = weapons.GetStored(GMM.Java.EmptyHandsClass) ~= nil
        else
            GMM.Java.EmptyHandsRegistered = true
        end
    end

    return GMM.Java.EmptyHandsRegistered
end

RegisterEmptyHands__()

local function NormalKey(Ply__)
    if not IsValid(Ply__) then
        return nil
    end

    local SteamId__ = Ply__:SteamID64()

    if isstring(SteamId__) and SteamId__ ~= "" then
        return SteamId__
    end

    return tostring(Ply__:UserID())
end

-- ----------------------------------------------------------------------

function GMM.Java.IsPlayerNormal(Ply__)
    if SERVER and IsValid(Ply__) then
        local Key__ = NormalKey(Ply__)

        if Key__ == nil then
            return true
        end

        local State__ = GMM.Java.NormalState[Key__]

        if State__ == nil then
            return false
        end

        return State__ == true
    end

    return GMM.Java.PlayerNormal == true
end

function GMM.Java.SendNormalState(Ply__)
    if not SERVER or not IsValid(Ply__) then
        return
    end

    net.Start(NetNormal)
    net.WriteBool(GMM.Java.IsPlayerNormal(Ply__))
    net.Send(Ply__)
end

function GMM.Java.GiveEmptyHands(Ply__, Select__)
    if not SERVER or not IsValid(Ply__) or not Ply__:Alive() then
        return false
    end

    if not GMM.Java.EmptyHandsRegistered then
        RegisterEmptyHands__()
    end

    local Weapon__ = Ply__:GetWeapon(GMM.Java.EmptyHandsClass)

    if not IsValid(Weapon__) then
        Ply__:Give(GMM.Java.EmptyHandsClass)
        Weapon__ = Ply__:GetWeapon(GMM.Java.EmptyHandsClass)
    end

    if not IsValid(Weapon__) then
        return false
    end

    if Select__ then
        timer.Simple(0, function()
            if not IsValid(Ply__) or not Ply__:Alive() then
                return
            end

            if IsValid(Ply__:GetWeapon(GMM.Java.EmptyHandsClass)) then
                Ply__:SelectWeapon(GMM.Java.EmptyHandsClass)
            end
        end)
    end

    return true
end

function GMM.Java.EnsureEmptyHands()
    if not SERVER then
        return
    end

    for _, Ply__ in ipairs(player.GetAll()) do
        if IsValid(Ply__) and Ply__:Alive() then
            if not IsValid(Ply__:GetWeapon(GMM.Java.EmptyHandsClass)) then
                local Select__ = not IsValid(Ply__:GetActiveWeapon())

                GMM.Java.GiveEmptyHands(Ply__, Select__)
            end
        end
    end
end

function GMM.Java.ForgetNpcEnemy(Ply__)
    if not SERVER or not IsValid(Ply__) then
        return false
    end

    for _, Npc__ in ipairs(ents.FindByClass("npc_*")) do
        if IsValid(Npc__) and Npc__.GetEnemy ~= nil then
            local Enemy__ = Npc__:GetEnemy()

            if Enemy__ == Ply__ then
                if Npc__.ClearEnemyMemory ~= nil then
                    Npc__:ClearEnemyMemory()
                end

                if Npc__.SetEnemy ~= nil then
                    Npc__:SetEnemy(NULL)
                end

                if Npc__.ClearSchedule ~= nil then
                    Npc__:ClearSchedule()
                end
            end
        end
    end

    return true
end

function GMM.Java.ApplyPlayerNormal(Ply__)
    if not SERVER or not IsValid(Ply__) then
        return
    end

    if GMM.Java.IsPlayerNormal(Ply__) then
        if Ply__:GetObserverMode() ~= OBS_MODE_NONE then
            Ply__:UnSpectate()
            Ply__:Spectate(OBS_MODE_NONE)
        end

        Ply__:SetObserverMode(OBS_MODE_NONE)
        Ply__:SetMoveType(MOVETYPE_NOCLIP)
        Ply__:SetSolid(SOLID_BBOX)
        Ply__:SetNotSolid(false)
        Ply__:SetNoDraw(false)
        Ply__:SetNoTarget(false)
        Ply__:Freeze(false)

        if Ply__.SetNoCollision ~= nil then
            Ply__:SetNoCollision(false)
        end

        if not Ply__:Alive() and Ply__.Spawn ~= nil then
            Ply__:Spawn()
        end

        GMM.Java.GiveEmptyHands(Ply__, false)
    else
        if not Ply__:Alive() and Ply__.Spawn ~= nil then
            Ply__:Spawn()
        end

        if Ply__:GetObserverMode() ~= OBS_MODE_NONE then
            Ply__:UnSpectate()
            Ply__:Spectate(OBS_MODE_NONE)
        end

        Ply__:SetObserverMode(OBS_MODE_NONE)
        Ply__:SetMoveType(MOVETYPE_NOCLIP)
        Ply__:SetSolid(SOLID_NONE)
        Ply__:SetNotSolid(true)
        Ply__:SetNoDraw(true)
        Ply__:SetNoTarget(true)
        Ply__:Freeze(false)
        Ply__:SetHealth(Ply__:Health())

        if Ply__.SetNoCollision ~= nil then
            Ply__:SetNoCollision(true)
        end

        GMM.Java.ForgetNpcEnemy(Ply__)
    end

    GMM.Java.SendNormalState(Ply__)
end

function GMM.Java.SetPlayerNormal(Value__, Ply__)
    if SERVER then
        if IsValid(Ply__) then
            local Key__ = NormalKey(Ply__)

            if Key__ ~= nil then
                GMM.Java.NormalState[Key__] = Value__ == true
            end

            GMM.Java.PlayerNormal = Value__ == true

            local Active__ = Ply__:GetActiveWeapon()
            local ActiveClass__ = nil

            if IsValid(Active__) then
                ActiveClass__ = Active__:GetClass()
            end

            GMM.Java.ApplyPlayerNormal(Ply__)

            if ActiveClass__ ~= nil then
                timer.Simple(0, function()
                    if not IsValid(Ply__) then
                        return
                    end

                    local Weapon__ = Ply__:GetWeapon(ActiveClass__)

                    if IsValid(Weapon__) and Ply__:GetActiveWeapon() ~= Weapon__ then
                        Ply__:SelectWeapon(ActiveClass__)
                    end
                end)
            end

            return Value__ == true
        end

        GMM.Java.PlayerNormal = Value__ == true

        for _, Target__ in ipairs(player.GetAll()) do
            if IsValid(Target__) then
                local TargetKey__ = NormalKey(Target__)

                if TargetKey__ ~= nil then
                    GMM.Java.NormalState[TargetKey__] = Value__ == true
                end

                GMM.Java.ApplyPlayerNormal(Target__)
            end
        end

        return Value__ == true
    end

    net.Start(NetNormalRequest)
    net.WriteBool(Value__ == true)
    net.SendToServer()

    return Value__ == true
end

function GMM.Java.TogglePlayerNormal(Ply__)
    if SERVER and IsValid(Ply__) then
        return GMM.Java.SetPlayerNormal(not GMM.Java.IsPlayerNormal(Ply__), Ply__)
    end

    local NewValue__ = not GMM.Java.IsPlayerNormal()

    GMM.Java.SetPlayerNormal(NewValue__, Ply__)

    return NewValue__
end

-- ----------------------------------------------------------------------

local function ClampCameraFire(Ply__)
    if not IsValid(Ply__) then
        return
    end

    local Weapon__ = Ply__:GetActiveWeapon()

    if not IsValid(Weapon__) or Weapon__:GetClass() == GMM.Java.EmptyHandsClass then
        return
    end

    local Ammo1__ = Weapon__:GetPrimaryAmmoType()

    if not isnumber(Ammo1__) or Ammo1__ < 0 then
        return
    end

    local Now__ = CurTime()
    local Next1__ = Weapon__:GetNextPrimaryFire()

    if isnumber(Next1__) and Next1__ - Now__ > GMM.Java.CameraFireDelay then
        Weapon__:SetNextPrimaryFire(Now__ + GMM.Java.CameraFireDelay)
    end

    local Ammo2__ = Weapon__:GetSecondaryAmmoType()

    if isnumber(Ammo2__) and Ammo2__ >= 0 then
        local Next2__ = Weapon__:GetNextSecondaryFire()

        if isnumber(Next2__) and Next2__ - Now__ > GMM.Java.CameraFireDelay then
            Weapon__:SetNextSecondaryFire(Now__ + GMM.Java.CameraFireDelay)
        end
    end
end

function GMM.Java.ClearCameraRecoil(Ply__)
    if not IsValid(Ply__) then
        return
    end

    if GMM.Java.IsPlayerNormal(Ply__) then
        return
    end

    if Ply__.GetViewPunchAngles == nil or Ply__.SetViewPunchAngles == nil then
        return
    end

    local Punch__ = Ply__:GetViewPunchAngles()

    if not isangle(Punch__) then
        return
    end

    if math.abs(Punch__.p) > 0.001 or math.abs(Punch__.y) > 0.001 or math.abs(Punch__.r) > 0.001 then
        Ply__:SetViewPunchAngles(Angle(0, 0, 0))
    end
end

-- ----------------------------------------------------------------------

if SERVER then
    util.AddNetworkString(NetNormal)
    util.AddNetworkString(NetNormalRequest)
    util.AddNetworkString(NetReset)

    net.Receive(NetNormalRequest, function(_, Ply__)
        GMM.Java.SetPlayerNormal(net.ReadBool(), Ply__)
    end)

    net.Receive(NetReset, function(_, Ply__)
        if not IsValid(Ply__) or not Ply__:Alive() then
            return
        end

        Ply__:SetPos(Vector(0, 0, 0))
        Ply__:SetVelocity(Vector(0, 0, 0))
        Ply__:SetEyeAngles(Angle(0, 0, 0))
    end)

    hook.Add("PlayerInitialSpawn", "gmm_java_mode_initial", function(Ply__)
        local Key__ = NormalKey(Ply__)

        if Key__ ~= nil then
            GMM.Java.NormalState[Key__] = false
        end

        timer.Simple(0.5, function()
            if IsValid(Ply__) then
                GMM.Java.ApplyPlayerNormal(Ply__)
                GMM.Java.GiveEmptyHands(Ply__, false)
            end
        end)
    end)

    hook.Add("PlayerSpawn", "gmm_java_mode_spawn", function(Ply__)
        timer.Simple(0, function()
            if not IsValid(Ply__) then
                return
            end

            Ply__:StripWeapons()
            GMM.Java.ApplyPlayerNormal(Ply__)
            GMM.Java.GiveEmptyHands(Ply__, true)

            net.Start(NetReset)
            net.Send(Ply__)
        end)
    end)

    hook.Add("InitPostEntity", "gmm_java_empty_hands_register", function()
        RegisterEmptyHands__()
        GMM.Java.EnsureEmptyHands()
    end)

    timer.Create("gmm_java_empty_hands", 1, 0, function()
        GMM.Java.EnsureEmptyHands()
    end)

    hook.Add("PlayerDroppedWeapon", "gmm_java_empty_hands_drop", function(Ply__, Weapon__)
        if not IsValid(Weapon__) or Weapon__:GetClass() ~= GMM.Java.EmptyHandsClass then
            return
        end

        local Pos__ = Weapon__:GetPos()

        Weapon__:Remove()

        timer.Simple(0, function()
            if not IsValid(Ply__) then
                return
            end

            GMM.Java.GiveEmptyHands(Ply__, false)

            if isvector(Pos__) then
                local Current__ = Ply__:GetWeapon(GMM.Java.EmptyHandsClass)

                if IsValid(Current__) then
                    Current__:SetPos(Pos__)
                end
            end
        end)
    end)

    hook.Add("PlayerLoadout", "gmm_java_mode_loadout", function()
        return true
    end)

    hook.Add("Think", "gmm_java_mode_enforce", function()
        local Now__ = CurTime()
        local CleanNpc__ = Now__ - (GMM.Java.NpcForgetTime or 0) > 0.5

        if CleanNpc__ then
            GMM.Java.NpcForgetTime = Now__
        end

        for _, Ply__ in ipairs(player.GetAll()) do
            if IsValid(Ply__) and Ply__:Alive() and not GMM.Java.IsPlayerNormal(Ply__) then
                if Ply__:GetMoveType() ~= MOVETYPE_NOCLIP then
                    Ply__:SetMoveType(MOVETYPE_NOCLIP)
                end

                if Ply__:GetNoDraw() == false then
                    Ply__:SetNoDraw(true)
                end

                Ply__:SetNoTarget(true)

                local Weapon__ = Ply__:GetActiveWeapon()

                if IsValid(Weapon__) and Weapon__:GetClass() ~= GMM.Java.EmptyHandsClass then
                    local Max1__ = Weapon__:GetMaxClip1()

                    if isnumber(Max1__) and Max1__ > 0 and Weapon__:Clip1() ~= Max1__ then
                        Weapon__:SetClip1(Max1__)
                    end

                    local Max2__ = Weapon__:GetMaxClip2()

                    if isnumber(Max2__) and Max2__ > 0 and Weapon__:Clip2() ~= Max2__ then
                        Weapon__:SetClip2(Max2__)
                    end

                    local Ammo1__ = Weapon__:GetPrimaryAmmoType()

                    if isnumber(Ammo1__) and Ammo1__ >= 0 and Ply__:GetAmmoCount(Ammo1__) < 9999 then
                        Ply__:SetAmmo(9999, Ammo1__)
                    end

                    local Ammo2__ = Weapon__:GetSecondaryAmmoType()

                    if isnumber(Ammo2__) and Ammo2__ >= 0 and Ply__:GetAmmoCount(Ammo2__) < 9999 then
                        Ply__:SetAmmo(9999, Ammo2__)
                    end
                end

                ClampCameraFire(Ply__)
                GMM.Java.ClearCameraRecoil(Ply__)
            end
        end

        if CleanNpc__ then
            for _, Ply__ in ipairs(player.GetAll()) do
                if IsValid(Ply__) and not GMM.Java.IsPlayerNormal(Ply__) then
                    GMM.Java.ForgetNpcEnemy(Ply__)
                end
            end
        end
    end)

    hook.Add("PlayerSpawnedProp", "gmm_java_camera_prop_spawn", function(Ply__, _, Prop__)
        if not IsValid(Ply__) or not IsValid(Prop__) then
            return
        end

        if GMM.Java.IsPlayerNormal(Ply__) then
            return
        end

        local Eye__ = Ply__:GetShootPos()

        if not isvector(Eye__) then
            return
        end

        if Eye__:DistToSqr(Prop__:GetPos()) <= 512 * 512 then
            return
        end

        local Forward__ = Ply__:EyeAngles():Forward()
        local Size__ = Prop__:OBBMaxs():Distance(Prop__:OBBMins()) * 0.5

        if not isnumber(Size__) or Size__ < 1 then
            Size__ = 32
        end

        local Distance__ = math.Clamp(Size__ + 48, 64, 192)
        local Phys__ = Prop__:GetPhysicsObject()

        Prop__:SetPos(Eye__ + Forward__ * Distance__)

        if IsValid(Phys__) then
            Phys__:SetVelocity(Vector(0, 0, 0))
            Phys__:Wake()
        end
    end)

    hook.Add("PlayerDisconnected", "gmm_java_mode_leave", function(Ply__)
        local Key__ = NormalKey(Ply__)

        if Key__ ~= nil then
            GMM.Java.NormalState[Key__] = nil
        end
    end)
end

-- ----------------------------------------------------------------------

if CLIENT then
    GMM.Java.CamState = GMM.Java.CamState or {}

    local Cam__ = GMM.Java.CamState

    Cam__.Init             = false
    Cam__.ForceZero        = false
    Cam__.Yaw              = 0
    Cam__.Pitch            = 0
    Cam__.RenderPitch      = 0
    Cam__.RenderYaw        = 0
    Cam__.Roll             = 0
    Cam__.Inverted         = false
    Cam__.WrittenYaw       = 0
    Cam__.WrittenPitch     = 0
    Cam__.PitchPerCount    = nil
    Cam__.YawPerCount      = nil
    Cam__.NextRaw          = false
    Cam__.RawMouseX        = 0
    Cam__.RawMouseY        = 0

    net.Receive(NetNormal, function()
        local IsNormal__ = net.ReadBool()

        GMM.Java.PlayerNormal = IsNormal__

        GMM.Java.CamReset()
        GMM.Java.CameraScroll = 0
        GMM.Java.LastViewModelFOV = -1

        if IsNormal__ then
            GMM.Java.SetHandsVisible(true)
        else
            GMM.Java.SetHandsVisible(false)

            timer.Simple(0, function()
                GMM.Java.SetHandsVisible(false)
            end)

            timer.Simple(0.25, function()
                GMM.Java.SetHandsVisible(false)
            end)
        end

        local Ply__ = LocalPlayer()

        if IsValid(Ply__) then
            Ply__:SetVelocity(Vector(0, 0, 0))
        end
    end)

    net.Receive(NetReset, function()
        GMM.Java.ClientResetView()
    end)

    local function Wrap360(Pitch__)
        return Pitch__ % 360
    end

    local function ShortestDelta(Current__, Previous__)
        local Delta__ = Current__ - Previous__

        if Delta__ > 180 then
            Delta__ = Delta__ - 360
        elseif Delta__ < -180 then
            Delta__ = Delta__ + 360
        end

        return Delta__
    end

    function GMM.Java.GetCameraSpeedMultiplier()
        local Shift__ = input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT)
        local Caps__ = input.IsKeyDown(KEY_CAPSLOCK)

        if Shift__ then
            if Caps__ then
                return 0.25
            end

            return 4
        end

        if Caps__ then
            return 0.05
        end

        return 1
    end

    function GMM.Java.MoveFOV(Delta__, Multiply__)
        local FOV__ = GMM.Java.CameraFOV

        if Multiply__ ~= nil then
            FOV__ = FOV__ * Multiply__
        else
            FOV__ = FOV__ + (Delta__ or 0)
        end

        GMM.Java.CameraFOV = math.Clamp(FOV__, GMM.Java.CameraMinFOV, GMM.Java.CameraMaxFOV)
    end

    function GMM.Java.RequestReset()
        net.Start(NetReset)
        net.SendToServer()
    end

    function GMM.Java.SetHandsVisible(Visible__)
        local Ply__ = LocalPlayer()

        if not IsValid(Ply__) then
            return
        end

        local Hidden__ = Visible__ ~= true

        if Ply__.GetHands ~= nil then
            local Ok__, Hands__ = pcall(Ply__.GetHands, Ply__)

            if Ok__ and IsValid(Hands__) then
                Hands__:SetNoDraw(Hidden__)

                if Hidden__ then
                    Hands__:SetRenderMode(RENDERMODE_TRANSALPHA)
                    Hands__:SetColor(Color(255, 255, 255, 0))
                else
                    Hands__:SetRenderMode(RENDERMODE_NORMAL)
                    Hands__:SetColor(Color(255, 255, 255, 255))
                end
            end
        end

        for _, Child__ in ipairs(Ply__:GetChildren()) do
            if IsValid(Child__) then
                local Model__ = Child__:GetModel()

                if isstring(Model__)
                        and (string.find(Model__, "hand", 1, true) ~= nil
                        or string.find(Model__, "arm", 1, true) ~= nil) then
                    Child__:SetNoDraw(Hidden__)
                end
            end
        end

        if Hidden__ then
            for _, Hand__ in ipairs(ents.FindByClass("gmod_hands")) do
                if IsValid(Hand__) then
                    local Owner__ = nil

                    if Hand__.GetOwner ~= nil then
                        Owner__ = Hand__:GetOwner()
                    end

                    if Owner__ == nil or Owner__ == Ply__ then
                        Hand__:SetNoDraw(true)
                        Hand__:SetRenderMode(RENDERMODE_TRANSALPHA)
                        Hand__:SetColor(Color(255, 255, 255, 0))
                        GMM.Java.HiddenHands[Hand__] = true
                    end
                end
            end
        else
            for Hand__ in pairs(GMM.Java.HiddenHands) do
                if IsValid(Hand__) then
                    Hand__:SetNoDraw(false)
                    Hand__:SetRenderMode(RENDERMODE_NORMAL)
                    Hand__:SetColor(Color(255, 255, 255, 255))
                end
            end

            GMM.Java.HiddenHands = {}
        end

        GMM.Java.HandsVisible = Visible__ == true
    end

    function GMM.Java.IsWeaponHeld()
        local Ply__ = LocalPlayer()

        if not IsValid(Ply__) then
            return false
        end

        local Weapon__ = Ply__:GetActiveWeapon()

        if not IsValid(Weapon__) then
            return false
        end

        return Weapon__:GetClass() ~= GMM.Java.EmptyHandsClass
    end

    function GMM.Java.CapturePlayerFOV()
        local Ply__ = LocalPlayer()

        if not IsValid(Ply__) or Ply__.GetFOV == nil then
            return false
        end

        local Ok__, Value__ = pcall(Ply__.GetFOV, Ply__)

        if not Ok__ or not isnumber(Value__) or Value__ < 1 then
            return false
        end

        local Fov__ = math.Clamp(Value__, 10, 170)

        GMM.Java.NormalFOV = Fov__
        GMM.Java.ViewModelReferenceFOV = Fov__

        if not GMM.Java.FovCaptured then
            GMM.Java.FovCaptured = true
            GMM.Java.CameraDefaultFOV = Fov__
            GMM.Java.CameraFOV = Fov__
            GMM.Java.ViewFOV = Fov__
            GMM.Java.LastViewModelFOV = -1
        end

        return true
    end

    function GMM.Java.GetMouseSensitivity()
        if GMM.Java.SensitivityConVar == nil then
            GMM.Java.SensitivityConVar = GetConVar("sensitivity")
            GMM.Java.MouseYawConVar = GetConVar("m_yaw")
            GMM.Java.MousePitchConVar = GetConVar("m_pitch")
        end

        local Sensitivity__ = 3
        local Yaw__ = 0.022
        local Pitch__ = 0.022

        if GMM.Java.SensitivityConVar ~= nil then
            local Value__ = GMM.Java.SensitivityConVar:GetFloat()

            if isnumber(Value__) and Value__ > 0 then
                Sensitivity__ = Value__
            end
        end

        if GMM.Java.MouseYawConVar ~= nil then
            local Value__ = GMM.Java.MouseYawConVar:GetFloat()

            if isnumber(Value__) then
                Yaw__ = Value__
            end
        end

        if GMM.Java.MousePitchConVar ~= nil then
            local Value__ = GMM.Java.MousePitchConVar:GetFloat()

            if isnumber(Value__) then
                Pitch__ = Value__
            end
        end

        return Sensitivity__, Yaw__, Pitch__
    end

    function GMM.Java.CanRotateCamera(Ply__)
        if not IsValid(Ply__) then
            return true
        end

        local Weapon__ = Ply__:GetActiveWeapon()

        if not IsValid(Weapon__) or Weapon__:GetClass() ~= "weapon_physgun" then
            return true
        end

        return not input.IsKeyDown(KEY_E)
    end

    function GMM.Java.SyncViewModelFOV()
        if not GMM.Java.ViewModelFovInit then
            local ConVar__ = GetConVar("viewmodel_fov")

            if ConVar__ ~= nil then
                GMM.Java.ViewModelFovInit = true
                GMM.Java.ViewModelFovConVar = ConVar__

                local Base__ = ConVar__:GetFloat()

                if isnumber(Base__) and Base__ > 0 then
                    GMM.Java.ViewModelBaseFOV = Base__
                end
            end
        end

        if not GMM.Java.ViewModelFovInit or GMM.Java.ViewModelFovConVar == nil then
            return
        end

        local Wanted__ = GMM.Java.ViewModelBaseFOV

        local World__ = math.Clamp(GMM.Java.ViewFOV, GMM.Java.CameraMinFOV, GMM.Java.CameraMaxFOV)
        local Reference__ = math.Clamp(GMM.Java.ViewModelReferenceFOV, 1, 179)

        Wanted__ = Wanted__ - GMM.Java.ViewModelCompensation * (World__ - Reference__)

        Wanted__ = math.Clamp(Wanted__, 10, 170)

        if math.abs(Wanted__ - (GMM.Java.LastViewModelFOV or -1)) < 0.5 then
            return
        end

        GMM.Java.LastViewModelFOV = Wanted__

        local Applied__ = false

        if GMM.Java.ViewModelFovConVar.SetFloat ~= nil then
            local Ok__ = pcall(
                    GMM.Java.ViewModelFovConVar.SetFloat,
                    GMM.Java.ViewModelFovConVar,
                    Wanted__
            )

            if Ok__ then
                local Now__ = GMM.Java.ViewModelFovConVar:GetFloat()
                Applied__ = math.abs(Now__ - Wanted__) < 1.5
            end
        end

        if not Applied__ then
            RunConsoleCommand("viewmodel_fov", string.format("%.2f", Wanted__))
        end
    end

    function GMM.Java.CamReset()
        local State__ = GMM.Java.CamState

        State__.Init          = false
        State__.Yaw           = 0
        State__.Pitch         = 0
        State__.RenderPitch   = 0
        State__.RenderYaw     = 0
        State__.Roll          = 0
        State__.Inverted      = false
        State__.WrittenYaw    = 0
        State__.WrittenPitch  = 0
        State__.PitchPerCount = nil
        State__.YawPerCount   = nil
        State__.RawMouseX     = 0
        State__.RawMouseY     = 0
        State__.NextRaw       = false
    end

    function GMM.Java.CamComputeRender()
        local State__ = GMM.Java.CamState
        local Cycle__ = Wrap360(State__.Pitch)
        local RenderPitch__ = Cycle__
        local RenderYaw__ = State__.Yaw
        local Roll__ = 0
        local Inverted__ = false

        if Cycle__ > 90 and Cycle__ < 270 then
            RenderPitch__ = 180 - Cycle__
            RenderYaw__ = State__.Yaw + 180
            Roll__ = 180
            Inverted__ = true
        elseif Cycle__ >= 270 then
            RenderPitch__ = Cycle__ - 360
        end

        State__.RenderPitch = math.Clamp(RenderPitch__, -89, 89)
        State__.RenderYaw = (RenderYaw__ + 180) % 360 - 180
        State__.Roll = Roll__
        State__.Inverted = Inverted__
    end

    function GMM.Java.CalcViewModel(_, _, _, _, Pos__, Ang__)
        local State__ = GMM.Java.CamState

        if GMM.Java.IsPlayerNormal() or not State__.Init then
            return
        end

        if not isvector(Pos__) or not isangle(Ang__) then
            return
        end

        return Pos__, Angle(State__.RenderPitch, State__.RenderYaw, State__.Roll)
    end

    function GMM.Java.ClientResetView()
        GMM.Java.CamReset()
        GMM.Java.CameraScroll = 0
        GMM.Java.CameraFOV = GMM.Java.CameraDefaultFOV
        GMM.Java.ViewFOV = GMM.Java.NormalFOV
        GMM.Java.HomeHeld = false
        GMM.Java.LastViewModelFOV = -1
    end

    function GMM.Java.ResetCamera()
        if GMM.Java.IsPlayerNormal() then
            return
        end

        GMM.Java.ClientResetView()
        GMM.Java.RequestReset()

        local State__ = GMM.Java.CamState

        State__.Init          = true
        State__.ForceZero     = true
        State__.Yaw           = 0
        State__.Pitch         = 0
        State__.WrittenYaw    = 0
        State__.WrittenPitch  = 0
        State__.PitchPerCount = nil

        GMM.Java.CamComputeRender()
    end

    function GMM.Java.UpdateCamera()
        local Ply__ = LocalPlayer()

        if not IsValid(Ply__) then
            return
        end

        local Frame__ = math.min(FrameTime(), 0.1)
        local Multiplier__ = GMM.Java.GetCameraSpeedMultiplier()
        local Scroll__ = GMM.Java.CameraScroll or 0

        GMM.Java.CameraScroll = 0

        if Scroll__ ~= 0 then
            local Power__ = math.pow(math.abs(Scroll__), 2) / 20

            if Scroll__ > 0 then
                GMM.Java.MoveFOV(nil, 1 - Power__)
            else
                GMM.Java.MoveFOV(nil, 1 + Power__)
            end
        end

        if input.IsKeyDown(KEY_EQUAL) then
            GMM.Java.MoveFOV(-Multiplier__ * Frame__ * GMM.Java.CameraFOVRate)
        end

        if input.IsKeyDown(KEY_MINUS) then
            GMM.Java.MoveFOV(Multiplier__ * Frame__ * GMM.Java.CameraFOVRate)
        end
    end

    function GMM.Java.CalcCameraView(_, Pos__, Angles__, Fov__)
        local State__ = GMM.Java.CamState

        if not isvector(Pos__) then
            return
        end

        if GMM.Java.IsPlayerNormal() then
            if isangle(Angles__) and isnumber(Fov__) and math.abs(GMM.Java.ViewFOV - Fov__) > 0.35 then
                -- Базовый вид движка/гамемода (включая camera tool) + дельта FOV,
                -- чтобы не ломать зум инструментов, меняющих камеру.
                local Base__ = GAMEMODE:CalcView(_, Pos__, Angles__, Fov__)

                if Base__ == nil then
                    Base__ = { origin = Pos__, angles = Angles__, fov = Fov__ }
                end

                return {
                    origin = Base__.origin or Pos__,
                    angles = Base__.angles or Angles__,
                    fov = (Base__.fov or Fov__) + (GMM.Java.ViewFOV - Fov__)
                }
            end

            return
        end

        if not State__.Init then
            return
        end

        return {
            origin = Pos__,
            angles = Angle(State__.RenderPitch, State__.RenderYaw, State__.Roll),
            fov = GMM.Java.ViewFOV,
            drawviewer = false
        }
    end

    function GMM.Java.SuppressPickupNotices()
        if GAMEMODE == nil then
            return
        end

        if GMM.Java.PickupNoticesSuppressed == GAMEMODE then
            return
        end

        GMM.Java.PickupNoticesSuppressed = GAMEMODE

        local Silent__ = function()
            return true
        end

        GAMEMODE.HUDWeaponPickedUp = Silent__
        GAMEMODE.HUDItemPickedUp = Silent__
        GAMEMODE.HUDWeaponAmmoPickedUp = Silent__
    end

    local function ResolveIdleSequence__(ViewModel__)
        local Activities__ = {
            ACT_VM_IDLE,
            ACT_VM_IDLE_EMPTY,
            ACT_VM_IDLE_LOWERED,
            ACT_VM_FIDGET
        }

        for _, Activity__ in ipairs(Activities__) do
            local Sequence__ = ViewModel__:SelectWeightedSequence(Activity__)

            if isnumber(Sequence__) and Sequence__ >= 0 then
                return Sequence__
            end
        end

        local Names__ = { "idle", "Idle", "IDLE", "idle1", "ref" }

        for _, Name__ in ipairs(Names__) do
            local Sequence__ = ViewModel__:LookupSequence(Name__)

            if isnumber(Sequence__) and Sequence__ >= 0 then
                return Sequence__
            end
        end
    end

    local function FreezeCameraViewModel__(ViewModel__)
        if not IsValid(ViewModel__) then
            return
        end

        if GMM.Java.IsPlayerNormal() then
            if ViewModel__:GetPlaybackRate() == 0 then
                ViewModel__:SetPlaybackRate(1)
            end

            return
        end

        local Current__ = ViewModel__:GetSequence()
        local Activity__ = ViewModel__:GetSequenceActivity(Current__)

        if Activity__ == ACT_VM_DRAW or Activity__ == ACT_VM_DRAW_EMPTY
                or Activity__ == ACT_VM_HOLSTER or Activity__ == ACT_VM_HOLSTER_EMPTY then
            return
        end

        local Idle__ = ResolveIdleSequence__(ViewModel__)

        if isnumber(Idle__) and Idle__ >= 0 and Current__ ~= Idle__ then
            ViewModel__:SetSequence(Idle__)
        end

        ViewModel__:SetCycle(0)
        ViewModel__:SetPlaybackRate(0)

        if ViewModel__.RemoveAllGestures ~= nil then
            ViewModel__:RemoveAllGestures()
        end
    end

    function GMM.Java.EnsureViewModelWrapper()
        if GAMEMODE == nil then
            return
        end

        if GMM.Java.ViewModelWrapperGamemode == GAMEMODE then
            return
        end

        GMM.Java.ViewModelWrapperGamemode = GAMEMODE
        GMM.Java.OriginalPreDrawViewModel = GAMEMODE.PreDrawViewModel

        local Wrapper__ = function(Self__, ViewModel__, Ply__, Weapon__, Flags__)
            local Result__ = nil

            if GMM.Java.OriginalPreDrawViewModel ~= nil then
                Result__ = GMM.Java.OriginalPreDrawViewModel(Self__, ViewModel__, Ply__, Weapon__, Flags__)
            end

            FreezeCameraViewModel__(ViewModel__)

            return Result__
        end

        GAMEMODE.GMMViewModelWrapper = Wrapper__
        GAMEMODE.PreDrawViewModel = Wrapper__
    end

    function GMM.Java.EnsureHandsWrapper()
        if GAMEMODE == nil then
            return
        end

        if GMM.Java.HandsWrappedGamemode == GAMEMODE then
            return
        end

        GMM.Java.HandsWrappedGamemode = GAMEMODE
        GMM.Java.OriginalPreDrawPlayerHands = GAMEMODE.PreDrawPlayerHands

        local Wrapper__ = function(Self__, Hands__, ViewModel__, Ply__, Weapon__, Flags__)
            if not GMM.Java.IsPlayerNormal() then
                return true
            end

            if GMM.Java.OriginalPreDrawPlayerHands ~= nil then
                return GMM.Java.OriginalPreDrawPlayerHands(Self__, Hands__, ViewModel__, Ply__, Weapon__, Flags__)
            end

            return false
        end

        GAMEMODE.GMMHandsWrapper = Wrapper__
        GAMEMODE.PreDrawPlayerHands = Wrapper__
    end

    -- ------------------------------------------------------------------

    hook.Add("CalcView", "gmm_java_camera_view", function(Ply__, Pos__, Angles__, Fov__)
        return GMM.Java.CalcCameraView(Ply__, Pos__, Angles__, Fov__)
    end)

    hook.Add("CalcViewModelView", "gmm_java_camera_viewmodel", function(Weapon__, ViewModel__, OldPos__, OldAng__, Pos__, Ang__)
        return GMM.Java.CalcViewModel(Weapon__, ViewModel__, OldPos__, OldAng__, Pos__, Ang__)
    end)

    hook.Add("InputMouseApply", "gmm_java_camera_input", function(_, MouseX__, MouseY__)
        local State__ = GMM.Java.CamState

        if GMM.Java.IsPlayerNormal() then
            State__.RawMouseX = 0
            State__.RawMouseY = 0
            return
        end

        if not GMM.Java.CanRotateCamera(LocalPlayer()) then
            State__.RawMouseX = 0
            State__.RawMouseY = 0
            return true
        end

        State__.RawMouseX = (State__.RawMouseX or 0) + (MouseX__ or 0)
        State__.RawMouseY = (State__.RawMouseY or 0) + (MouseY__ or 0)
    end)

    hook.Add("CreateMove", "gmm_java_camera_create_move", function(Cmd__)
        if GMM.Java.IsPlayerNormal() then
            GMM.Java.CamState.Init = false
            return
        end

        local State__ = GMM.Java.CamState
        local Engine__ = Cmd__:GetViewAngles()

        if State__.ForceZero then
            State__.ForceZero = false
            State__.RawMouseX = 0
            State__.RawMouseY = 0
            GMM.Java.CamComputeRender()
            Cmd__:SetViewAngles(Angle(0, 0, 0))
            State__.WrittenPitch = State__.RenderPitch
            State__.WrittenYaw = State__.RenderYaw
            return
        end

        if not State__.Init then
            State__.Yaw = Wrap360(Engine__.y or 0)
            State__.Pitch = Wrap360(Engine__.p or 0)
            State__.WrittenYaw = Engine__.y or 0
            State__.WrittenPitch = Engine__.p or 0
            State__.NextRaw = false
            State__.Init = true
            GMM.Java.CamComputeRender()
        else
            local DeltaYaw__ = 0
            local DeltaPitch__ = 0
            local RawX__ = State__.RawMouseX or 0
            local RawY__ = State__.RawMouseY or 0
            local PrevInverted__ = State__.Inverted
            local ForceRaw__ = State__.NextRaw == true
            local Tick__ = engine.TickInterval()

            if Tick__ == nil or Tick__ <= 0 then
                Tick__ = math.max(FrameTime(), 0.001)
            end

            State__.RawMouseX = 0
            State__.RawMouseY = 0
            State__.NextRaw = false

            if GMM.Java.CanRotateCamera(LocalPlayer()) then
                local Sensitivity__, DefaultYaw__, DefaultPitch__ = GMM.Java.GetMouseSensitivity()
                local PitchScale__ = State__.PitchPerCount or (DefaultPitch__ * Sensitivity__)
                local YawScale__ = State__.YawPerCount or (DefaultYaw__ * Sensitivity__)
                local EngineYaw__ = Engine__.y or 0
                local EnginePitch__ = Engine__.p or 0
                local EngineYawDelta__ = ShortestDelta(EngineYaw__, State__.WrittenYaw)
                local EnginePitchDelta__ = EnginePitch__ - (State__.WrittenPitch or EnginePitch__)
                local NearPole__ = math.abs(EnginePitch__) >= 88

                if ForceRaw__ or math.abs(EngineYawDelta__) > 90 then
                    DeltaYaw__ = RawX__ * YawScale__
                else
                    DeltaYaw__ = EngineYawDelta__

                    if RawX__ ~= 0 and math.abs(DeltaYaw__) > 0.00001 then
                        State__.YawPerCount = DeltaYaw__ / RawX__
                    end
                end

                if ForceRaw__ or PrevInverted__ or NearPole__ or math.abs(EnginePitchDelta__) > 45 then
                    DeltaPitch__ = RawY__ * PitchScale__
                else
                    DeltaPitch__ = EnginePitchDelta__

                    if RawY__ ~= 0 and math.abs(DeltaPitch__) > 0.00001 then
                        State__.PitchPerCount = DeltaPitch__ / RawY__
                    end
                end

                if PrevInverted__ then
                    DeltaYaw__ = -DeltaYaw__
                end

                local ArrowStep__ = GMM.Java.CameraBaseRotateSpeed * (GMM.Java.GetCameraSpeedMultiplier() or 1) * Tick__

                if input.IsKeyDown(KEY_LEFT) then
                    State__.Yaw = State__.Yaw + ArrowStep__
                end

                if input.IsKeyDown(KEY_RIGHT) then
                    State__.Yaw = State__.Yaw - ArrowStep__
                end

                if input.IsKeyDown(KEY_UP) then
                    State__.Pitch = State__.Pitch - ArrowStep__
                end

                if input.IsKeyDown(KEY_DOWN) then
                    State__.Pitch = State__.Pitch + ArrowStep__
                end

                State__.Yaw = Wrap360(State__.Yaw + DeltaYaw__)
                State__.Pitch = Wrap360(State__.Pitch + DeltaPitch__)

                GMM.Java.CamComputeRender()

                if State__.Inverted ~= PrevInverted__ then
                    State__.NextRaw = true
                end
            end
        end

        Cmd__:SetViewAngles(Angle(
                State__.RenderPitch,
                State__.RenderYaw,
                0
        ))

        if input.IsKeyDown(KEY_UP) or input.IsKeyDown(KEY_DOWN) then
            Cmd__:SetForwardMove(0)
            Cmd__:SetSideMove(0)
        end

        State__.WrittenPitch = State__.RenderPitch
        State__.WrittenYaw = State__.RenderYaw

        GMM.Java.ClearCameraRecoil(LocalPlayer())
    end)

    hook.Add("PlayerBindPress", "gmm_java_camera_arrows", function(_, Bind__, Pressed__)
        if GMM.Java.IsPlayerNormal() then
            return
        end

        if Bind__ == "+left" or Bind__ == "+right" then
            return true
        end
    end)

    hook.Add("PlayerBindPress", "gmm_java_camera_scroll", function(_, Bind__, Pressed__)
        if not Pressed__ or GMM.Java.IsPlayerNormal() then
            return
        end

        if GMM.Java.IsWeaponHeld() then
            return
        end

        local Steps__ = nil

        if Bind__ == "invnext" then
            Steps__ = 1
        elseif Bind__ == "invprev" then
            Steps__ = -1
        end

        if Steps__ == nil then
            return
        end

        GMM.Java.CameraScroll = (GMM.Java.CameraScroll or 0) - Steps__

        return true
    end)

    hook.Add("PlayerBindPress", "gmm_java_null_hands_wheel", function(_, Bind__, Pressed__)
        if not Pressed__ then
            return
        end

        if Bind__ ~= "invnext" and Bind__ ~= "invprev" then
            return
        end

        if GMM.Java.IsPlayerNormal() and not GMM.Java.IsWeaponHeld() then
            return true
        end
    end)

    hook.Add("PlayerBindPress", "gmm_java_camera_reload_block", function(_, Bind__, Pressed__)
        if not Pressed__ or Bind__ ~= "+reload" then
            return
        end

        if not GMM.Java.IsPlayerNormal() then
            return true
        end
    end)

    hook.Add("Think", "gmm_java_camera_think", function()
        if not GMM.Java.FovCaptured then
            GMM.Java.CapturePlayerFOV()
        end

        local InCamera__ = not GMM.Java.IsPlayerNormal()
        local Target__ = GMM.Java.NormalFOV

        if InCamera__ then
            GMM.Java.UpdateCamera()
            Target__ = GMM.Java.CameraFOV
        end

        local Frame__ = math.Clamp(FrameTime(), 0, 0.1)
        local Fraction__ = 1 - math.exp(-GMM.Java.FOVLerpSpeed * Frame__)

        GMM.Java.ViewFOV = GMM.Java.ViewFOV + (Target__ - GMM.Java.ViewFOV) * Fraction__

        GMM.Java.SyncViewModelFOV()

        if InCamera__ then
            local HandsNow__ = RealTime()

            if HandsNow__ - (GMM.Java.HandsCheckTime or 0) > 0.25 then
                GMM.Java.HandsCheckTime = HandsNow__
                GMM.Java.SetHandsVisible(false)
            end

            ClampCameraFire(LocalPlayer())
            GMM.Java.ClearCameraRecoil(LocalPlayer())
        end
    end)

    hook.Add("Think", "gmm_java_camera_home", function()
        if GMM.Java.IsPlayerNormal() then
            GMM.Java.HomeHeld = false
            return
        end

        local Down__ = input.IsKeyDown(KEY_HOME)

        if Down__ and not GMM.Java.HomeHeld then
            if not gui.IsConsoleVisible() and not gui.IsGameUIVisible() then
                GMM.Java.ResetCamera()
            end
        end

        GMM.Java.HomeHeld = Down__
    end)

    hook.Add("PreDrawPlayerHands", "gmm_java_camera_hands_block", function()
        if not GMM.Java.IsPlayerNormal() then
            return true
        end
    end)

    hook.Add("HUDShouldDraw", "gmm_java_no_pickup_hud", function(Name__)
        if Name__ == "CHudPickup" or Name__ == "CHudInventoryPickup" then
            return false
        end
    end)

    hook.Add("OnViewModelChanged", "gmm_java_camera_hands_refresh", function()
        if not GMM.Java.IsPlayerNormal() then
            GMM.Java.SetHandsVisible(false)
        end
    end)

    hook.Add("PlayerSetHandsModel", "gmm_java_camera_hands_refresh", function()
        if not GMM.Java.IsPlayerNormal() then
            timer.Simple(0, function()
                GMM.Java.SetHandsVisible(false)
            end)
        end
    end)

    hook.Add("Think", "gmm_java_mode_key", function()
        local Down__ = input.IsKeyDown(KEY_T)

        if Down__ and not GMM.Java.ModeKeyHeld then
            if not gui.IsConsoleVisible() and not gui.IsGameUIVisible() and vgui.GetKeyboardFocus() == nil then
                RunConsoleCommand("gmm_woowzcore_changeplayerstate")
            end
        end

        GMM.Java.ModeKeyHeld = Down__
    end)

    hook.Add("PlayerBindPress", "gmm_java_mode_key_spray_block", function(_, Bind__, Pressed__)
        if Pressed__ and Bind__ == "impulse 201" then
            return true
        end
    end)

    hook.Add("PreDrawViewModel", "gmm_java_camera_freeze_viewmodel", function(ViewModel__)
        FreezeCameraViewModel__(ViewModel__)
    end)

    hook.Add("InitPostEntity", "gmm_java_client_init", function()
        GMM.Java.FovCaptured = false
        GMM.Java.NormalFovInit = false
        RegisterEmptyHands__()
        GMM.Java.CapturePlayerFOV()
        GMM.Java.EnsureHandsWrapper()
        GMM.Java.EnsureViewModelWrapper()
        GMM.Java.SuppressPickupNotices()
    end)

    hook.Add("ShutDown", "gmm_java_viewmodel_restore", function()
        local ConVar__ = GMM.Java.ViewModelFovConVar

        if ConVar__ == nil then
            return
        end

        if math.abs(ConVar__:GetFloat() - GMM.Java.ViewModelBaseFOV) > 0.5 then
            RunConsoleCommand("viewmodel_fov", string.format("%.2f", GMM.Java.ViewModelBaseFOV))
        end
    end)

    concommand.Add("gmm_woowzcore_changeplayerstate", function(_, _, Args__)
        local Arg__ = nil

        if istable(Args__) and Args__[1] ~= nil then
            Arg__ = string.lower(Args__[1])
        end

        local Ply__ = LocalPlayer()

        if not IsValid(Ply__) then
            return
        end

        local InCamera__ = not GMM.Java.IsPlayerNormal()
        local WantCamera__ = not InCamera__

        if Arg__ == "normal" or Arg__ == "1" then
            WantCamera__ = false
        elseif Arg__ == "camera" or Arg__ == "0" then
            WantCamera__ = true
        end

        if WantCamera__ == InCamera__ then
            return
        end

        GMM.Java.CamReset()
        GMM.Java.CameraScroll = 0
        GMM.Java.LastViewModelFOV = -1

        GMM.Java.SetPlayerNormal(not WantCamera__)
    end)

    timer.Simple(0, function()
        RegisterEmptyHands__()
        GMM.Java.CapturePlayerFOV()
    end)

    timer.Create("gmm_java_fov_capture_retry", 1, 15, function()
        RegisterEmptyHands__()

        if GMM.Java.CapturePlayerFOV() and GMM.Java.FovCaptured then
            timer.Remove("gmm_java_fov_capture_retry")
        end
    end)

    -- ------------------------------------------------------------------

    local function SphereContentReady(Path__)
        if not isstring(Path__) or Path__ == "" then
            return false
        end

        local BasePath__ = string.gsub(Path__, "%.mdl$", "")

        if not file.Exists(Path__, "GAME") then
            return false
        end

        if not file.Exists(BasePath__ .. ".vvd", "GAME") then
            return false
        end

        return file.Exists(BasePath__ .. ".dx90.vtx", "GAME")
                or file.Exists(BasePath__ .. ".dx80.vtx", "GAME")
                or file.Exists(BasePath__ .. ".vtx", "GAME")
                or file.Exists(BasePath__ .. ".sw.vtx", "GAME")
                or file.Exists(BasePath__ .. ".360.vtx", "GAME")
    end

    function GMM.Java.GetSkyboxMaterial()
        if GMM.Java.SkyboxMaterial ~= nil and not GMM.Java.SkyboxMaterial:IsError() then
            return GMM.Java.SkyboxMaterial
        end

        if GMM.Java.SkyboxMaterialTried then
            return nil
        end

        GMM.Java.SkyboxMaterialTried = true

        local Mat__ = Material(GMM.Java.SkyboxMaterialPathPNG, GMM.Java.SkyboxMaterialFlags)

        if Mat__ == nil or Mat__:IsError() then
            return nil
        end

        GMM.Java.SkyboxMaterial = Mat__

        return Mat__
    end

    function GMM.Java.GetSphereMaterial()
        if GMM.Java.SphereMaterial ~= nil and not GMM.Java.SphereMaterial:IsError() then
            return GMM.Java.SphereMaterial
        end

        if GMM.Java.SphereMaterialTried then
            return nil
        end

        GMM.Java.SphereMaterialTried = true

        local Import__ = Material(GMM.Java.SphereMaterialPathPNG, GMM.Java.SphereMaterialFlags)

        if Import__ == nil or Import__:IsError() then
            return nil
        end

        local Texture__ = Import__:GetTexture("$basetexture")

        if Texture__ == nil then
            return nil
        end

        local Mat__ = CreateMaterial(GMM.Java.SphereMaterialName, "VertexLitGeneric", {
            ["$basetexture"] = Texture__:GetName(),
            ["$translucent"] = 1,
            ["$model"]       = 1,
            ["$nocull"]      = 1,
            ["$nolod"]       = 1,
            ["$realwidth"]   = tostring(Texture__:Width()),
            ["$realheight"]  = tostring(Texture__:Height())
        })

        if Mat__ == nil or Mat__:IsError() then
            return nil
        end

        GMM.Java.SphereMaterial = Mat__
        GMM.Java.SphereSubMaterial = "!" .. GMM.Java.SphereMaterialName

        return Mat__
    end

    function GMM.Java.ApplySphereMaterial(Sphere__)
        if not IsValid(Sphere__) then
            return false
        end

        if GMM.Java.GetSphereMaterial() == nil then
            return false
        end

        Sphere__:SetSubMaterial(0, GMM.Java.SphereSubMaterial)
        GMM.Java.SphereMaterialApplied = true

        return true
    end

    function GMM.Java.ResetSkybox()
        GMM.Java.SkyboxMaterial = nil
        GMM.Java.SkyboxMaterialTried = false
        GMM.Java.SphereMaterial = nil
        GMM.Java.SphereMaterialTried = false

        if IsValid(GMM.Java.SphereEntity) then
            GMM.Java.SphereEntity:Remove()
        end

        GMM.Java.SphereEntity = nil
        GMM.Java.SphereMaterialApplied = false
        GMM.Java.SphereMissingLogged = false
        GMM.Java.SphereBaseRadius = nil
        GMM.Java.SphereRetries = 0
        GMM.Java.SphereDrawTime = -1
        GMM.Java.SphereRender = nil

        timer.Remove("gmm_java_sky_sphere_wait")
    end

    local function ApplySphereScale(Sphere__)
        if not IsValid(Sphere__) then
            return
        end

        if not GMM.Java.SphereAutoScale then
            Sphere__:SetModelScale(GMM.Java.SphereScale or 1, 0)
            return
        end

        local BaseRadius__ = GMM.Java.SphereBaseRadius

        if BaseRadius__ == nil or BaseRadius__ <= 0 then
            return
        end

        Sphere__:SetModelScale((GMM.Java.SphereRadius or 8000) / BaseRadius__, 0)
    end

    function GMM.Java.MeasureSphere(Sphere__)
        if not IsValid(Sphere__) then
            return false
        end

        local Mins__, Maxs__ = nil, nil

        if Sphere__.GetModelBounds ~= nil then
            Mins__, Maxs__ = Sphere__:GetModelBounds()
        end

        if (Mins__ == nil or Maxs__ == nil) and Sphere__.GetRenderBounds ~= nil then
            Mins__, Maxs__ = Sphere__:GetRenderBounds()
        end

        if Mins__ == nil or Maxs__ == nil then
            return false
        end

        local Radius__ = math.max(Mins__:Length(), Maxs__:Length())

        if Radius__ <= 0 then
            return false
        end

        GMM.Java.SphereBaseRadius = Radius__
        ApplySphereScale(Sphere__)

        return true
    end

    function GMM.Java.GetSphereEntity()
        if IsValid(GMM.Java.SphereEntity) then
            return GMM.Java.SphereEntity
        end

        return nil
    end

    function GMM.Java.EnsureSphere()
        if IsValid(GMM.Java.SphereEntity) then
            return GMM.Java.SphereEntity
        end

        if not SphereContentReady(GMM.Java.SphereModel) then
            GMM.Java.SphereRetries = GMM.Java.SphereRetries + 1

            if GMM.Java.SphereRetries >= GMM.Java.SphereMaxRetries and not GMM.Java.SphereMissingLogged then
                GMM.Java.SphereMissingLogged = true
                timer.Remove("gmm_java_sky_sphere_wait")
            end

            return nil
        end

        local Sphere__ = ClientsideModel(GMM.Java.SphereModel, RENDERGROUP_OTHER)

        if not IsValid(Sphere__) then
            GMM.Java.SphereRetries = GMM.Java.SphereRetries + 1
            return nil
        end

        local AppliedModel__ = Sphere__:GetModel()

        if not isstring(AppliedModel__)
                or string.lower(AppliedModel__) ~= string.lower(GMM.Java.SphereModel) then
            Sphere__:Remove()
            GMM.Java.SphereRetries = GMM.Java.SphereRetries + 1
            return nil
        end

        Sphere__:SetNoDraw(true)
        Sphere__:SetModelScale(1, 0)
        Sphere__:SetRenderMode(RENDERMODE_NORMAL)
        Sphere__:SetAngles(GMM.Java.SphereAngle or Angle(0, 180, 0))

        GMM.Java.SphereEntity = Sphere__
        GMM.Java.SphereBaseRadius = nil

        GMM.Java.ApplySphereMaterial(Sphere__)

        local Attempts__ = 0

        local function TryMeasure__()
            if not IsValid(Sphere__) then
                return
            end

            if GMM.Java.MeasureSphere(Sphere__) then
                return
            end

            Attempts__ = Attempts__ + 1

            if Attempts__ < 20 then
                timer.Simple(0.1, TryMeasure__)
            end
        end

        timer.Simple(0.1, TryMeasure__)

        return Sphere__
    end

    function GMM.Java.StartSphereRetry()
        timer.Remove("gmm_java_sky_sphere_wait")

        GMM.Java.SphereRetries = 0
        GMM.Java.SphereMissingLogged = false

        timer.Create("gmm_java_sky_sphere_wait", 1, GMM.Java.SphereMaxRetries, function()
            if IsValid(GMM.Java.SphereEntity) then
                timer.Remove("gmm_java_sky_sphere_wait")
                return
            end

            GMM.Java.EnsureSphere()
        end)
    end

    function GMM.Java.DrawSkyboxSphere()
        if not GMM.Java.SkyboxVisible then
            return
        end

        local Now__ = RealTime()

        if Now__ - GMM.Java.SphereDrawTime < 0.001 then
            return
        end

        GMM.Java.SphereDrawTime = Now__

        local Sphere__ = GMM.Java.GetSphereEntity()

        if Sphere__ == nil then
            return
        end

        if not GMM.Java.SphereMaterialApplied then
            GMM.Java.ApplySphereMaterial(Sphere__)
        end

        ApplySphereScale(Sphere__)

        local View__ = render.GetViewSetup(true)
        local Origin__ = EyePos()
        local CameraAngles__ = EyeAngles()

        if View__ ~= nil then
            if isvector(View__.origin) then
                Origin__ = View__.origin
            end

            if isangle(View__.angles) then
                CameraAngles__ = View__.angles
            end
        end

        local Angles__ = GMM.Java.SphereAngle or Angle(0, 180, 0)

        if not isvector(Origin__) then
            Origin__ = Vector(0, 0, 0)
        end

        if not isangle(Angles__) then
            Angles__ = Angle(0, 180, 0)
        end

        local Render__ = GMM.Java.SphereRender

        if Render__ == nil then
            Render__ = {
                model = Sphere__:GetModel(),
                pos   = Vector(0, 0, 0),
                angle = Angle(0, 0, 0)
            }

            GMM.Java.SphereRender = Render__
        end

        Render__.model = Sphere__:GetModel()
        Render__.pos = Origin__
        Render__.angle = Angles__

        Sphere__:SetPos(Origin__)
        Sphere__:SetAngles(Angles__)

        cam.Start3D(Origin__, CameraAngles__, math.Clamp(GMM.Java.ViewFOV or 90, 1, 179))
        render.OverrideDepthEnable(true, false)
        render.SetBlend(1)
        render.SetColorModulation(1, 1, 1)
        render.CullMode(MATERIAL_CULLMODE_NONE)
        render.SuppressEngineLighting(true)
        render.ResetModelLighting(1, 1, 1)
        render.SetLightingMode(2)
        render.Model(Render__, Sphere__)
        render.SetLightingMode(0)
        render.ResetModelLighting(1, 1, 1)
        render.SuppressEngineLighting(false)
        render.CullMode(MATERIAL_CULLMODE_CCW)
        render.SetColorModulation(1, 1, 1)
        render.OverrideDepthEnable(false)
        cam.End3D()
    end

    function GMM.Java.DrawSkyboxScreen()
        if not GMM.Java.SkyboxVisible then
            return
        end

        local W__ = math.max(math.floor(ScrW()), 1)
        local H__ = math.max(math.floor(ScrH()), 1)
        local Mat__ = GMM.Java.GetSkyboxMaterial()

        cam.Start2D()
        surface.SetDrawColor(0, 0, 0, 255)
        surface.DrawRect(0, 0, W__, H__)

        if Mat__ ~= nil then
            local Color__ = GMM.Java.SkyboxColor or Color(255, 255, 255, 255)

            surface.SetMaterial(Mat__)
            surface.SetDrawColor(Color__.r, Color__.g, Color__.b, Color__.a)
            surface.DrawTexturedRectUV(0, 0, W__, H__, 0, 0, 1, 1)
        end

        cam.End2D()
    end

    hook.Add("PostDraw2DSkyBox", "gmm_java_skybox_2d", function()
        GMM.Java.DrawSkyboxScreen()
        GMM.Java.DrawSkyboxSphere()
    end)

    hook.Add("InitPostEntity", "gmm_java_skybox_init", function()
        GMM.Java.ResetSkybox()
        GMM.Java.GetSkyboxMaterial()
        GMM.Java.StartSphereRetry()
        GMM.Java.EnsureSphere()
    end)

    hook.Add("ShutDown", "gmm_java_skybox_shutdown", function()
        GMM.Java.ResetSkybox()
    end)
end

-- ----------------------------------------------------------------------

if SERVER then
    GMM.Java.Models = {
        Cube      = 1,
        Square    = 2,
        Car       = 3,
        Teapot    = 4,
        Pear      = 5,
        Platonic  = 6,
        Statue    = 7,
        Blocky    = 8,
        Orb       = 9,
        SkySphere = 10,
        Compass   = 11,
        Sphere    = 12
    }

    local ModelInfo__ = {
        [GMM.Java.Models.Cube] = {
            Path = "models/woowz11/other/woowzcore/cube.mdl",
            FitScale = 32,
            Angle = Angle(0, 90, 0),
            Offset = Vector(0, 0, 0),
            Rot = {{0, -1, 0}, {1, 0, 0}, {0, 0, 1}},
            Perm = {3, 1, 2}
        },
        [GMM.Java.Models.Square] = {
            Path = "models/woowz11/other/woowzcore/square.mdl",
            FitScale = 32,
            Angle = Angle(0, -90, 0),
            Offset = Vector(0, 0, 0),
            Rot = {{0, 1, 0}, {-1, 0, 0}, {0, 0, 1}},
            Perm = {3, 1, 2}
        },
        [GMM.Java.Models.Car] = {
            Path = "models/woowz11/other/woowzcore/car.mdl",
            FitScale = 1,
            Angle = Angle(90, -90, 0),
            Offset = Vector(-12.793, 0, -32.5247),
            Rot = {{0, 1, 0}, {0, 0, -1}, {-1, 0, 0}},
            Perm = {2, 1, 3}
        },
        [GMM.Java.Models.Teapot] = {
            Path = "models/woowz11/other/woowzcore/teapot.mdl",
            FitScale = 0.25,
            Angle = Angle(0, -90, 0),
            Offset = Vector(0.277, -1.729, -1.2237),
            Rot = {{0, 1, 0}, {-1, 0, 0}, {0, 0, 1}},
            Perm = {3, 1, 2}
        },
        [GMM.Java.Models.Pear] = {
            Path = "models/woowz11/other/woowzcore/pear.mdl",
            FitScale = 1,
            Angle = Angle(0, -90, 0),
            Offset = Vector(38.4592, -14.5518, -144.2361),
            Rot = {{0, 1, 0}, {-1, 0, 0}, {0, 0, 1}},
            Perm = {3, 1, 2}
        },
        [GMM.Java.Models.Platonic] = {
            Path = "models/woowz11/other/woowzcore/platonic.mdl",
            FitScale = 0.25,
            Angle = Angle(0, -90, 0),
            Offset = Vector(-0.0004, -0.0002, 0.0001),
            Rot = {{0, 1, 0}, {-1, 0, 0}, {0, 0, 1}},
            Perm = {3, 1, 2}
        },
        [GMM.Java.Models.Statue] = {
            Path = "models/woowz11/other/woowzcore_statue.mdl",
            FitScale = 39.72185,
            Angle = Angle(0, -90, 0),
            Offset = Vector(-0.0926, 0, -35.8672),
            Rot = {{0, 1, 0}, {-1, 0, 0}, {0, 0, 1}},
            Perm = {3, 1, 2}
        },
        [GMM.Java.Models.Blocky] = {
            Path = "models/woowz11/other/woowzcore/blocky.mdl",
            FitScale = 10,
            Angle = Angle(0, -90, 0),
            Offset = Vector(-102.25, -20.355, 0.05),
            Rot = {{0, 1, 0}, {-1, 0, 0}, {0, 0, 1}},
            Perm = {3, 1, 2}
        },
        [GMM.Java.Models.Orb] = {
            Path = "models/woowz11/other/woowzcore/orb.mdl",
            FitScale = 0.99725,
            Angle = Angle(0, -90, 0),
            Offset = Vector(-0.1573, -1.2517, -0.286),
            Rot = {{0, 1, 0}, {-1, 0, 0}, {0, 0, 1}},
            Perm = {3, 1, 2}
        },
        [GMM.Java.Models.SkySphere] = {
            Path = "models/woowz11/other/skysphere.mdl",
            FitScale = 0.5,
            Angle = Angle(0, -90, 0),
            Offset = Vector(0, 0, 0),
            Rot = {{0, 1, 0}, {-1, 0, 0}, {0, 0, 1}},
            Perm = {3, 1, 2}
        },
        [GMM.Java.Models.Compass] = {
            Path = "models/woowz11/other/woowzcore_compass.mdl",
            FitScale = 20,
            Angle = Angle(0, -90, 0),
            Offset = Vector(0.1349, 0, 0),
            Rot = {{0, 1, 0}, {-1, 0, 0}, {0, 0, 1}},
            Perm = {3, 1, 2}
        },
        [GMM.Java.Models.Sphere] = {
            Path = "models/woowz11/other/sphere.mdl",
            FitScale = 128,
            Angle = Angle(-90, -180, 0),
            Offset = Vector(0, 0, 0),
            Rot = {{0, 0, 1}, {0, -1, 0}, {1, 0, 0}},
            Perm = {2, 3, 1}
        }
    }

    GMM.Java.ModelTransforms = ModelInfo__

    local JavaToGmod__ = {
        {1, 0, 0},
        {0, 0, -1},
        {0, 1, 0}
    }

    local GmodToJava__ = {
        {1, 0, 0},
        {0, 0, 1},
        {0, -1, 0}
    }

    local function MatMul__(A__, B__)
        local R__ = {}

        for I__ = 1, 3 do
            R__[I__] = {}
            for J__ = 1, 3 do
                R__[I__][J__] = A__[I__][1] * B__[1][J__] + A__[I__][2] * B__[2][J__] + A__[I__][3] * B__[3][J__]
            end
        end

        return R__
    end

    local function JavaRotationMatrix__(Deg__)
        if not isvector(Deg__) then
            return {{1, 0, 0}, {0, 1, 0}, {0, 0, 1}}
        end

        local X__ = math.rad(Deg__.x or 0)
        local Y__ = math.rad(Deg__.y or 0)
        local Z__ = math.rad(Deg__.z or 0)
        local Cx__, Sx__ = math.cos(X__), math.sin(X__)
        local Cy__, Sy__ = math.cos(Y__), math.sin(Y__)
        local Cz__, Sz__ = math.cos(Z__), math.sin(Z__)
        local Rx__ = {{1, 0, 0}, {0, Cx__, -Sx__}, {0, Sx__, Cx__}}
        local Ry__ = {{Cy__, 0, Sy__}, {0, 1, 0}, {-Sy__, 0, Cy__}}
        local Rz__ = {{Cz__, -Sz__, 0}, {Sz__, Cz__, 0}, {0, 0, 1}}

        return MatMul__(Rx__, MatMul__(Ry__, Rz__))
    end

    local function MatrixToAngle__(M__)
        local SinPitch__ = -M__[3][1]

        if SinPitch__ > 1 then
            SinPitch__ = 1
        elseif SinPitch__ < -1 then
            SinPitch__ = -1
        end

        local Pitch__ = math.asin(SinPitch__)
        local CosPitch__ = math.sqrt(math.max(0, 1 - SinPitch__ * SinPitch__))
        local Yaw__
        local Roll__

        if CosPitch__ > 0.0001 then
            Yaw__  = math.atan2(M__[2][1], M__[1][1])
            Roll__ = math.atan2(M__[3][2], M__[3][3])
        elseif M__[3][1] < 0 then
            Yaw__  = math.atan2(-M__[1][2], M__[1][3])
            Roll__ = 0
        else
            Yaw__  = math.atan2(-M__[1][2], -M__[1][3])
            Roll__ = 0
        end

        return Angle(math.deg(Pitch__), math.deg(Yaw__), math.deg(Roll__))
    end

    local function SizeComponent__(Size__, Axis__)
        if Axis__ == 1 then
            return Size__.x
        elseif Axis__ == 2 then
            return Size__.y
        end
        return Size__.z
    end

    function GMM.Java.SpawnObject(Model__, Pos__, Size__, Rotation__)
        local Info__ = ModelInfo__[Model__]

        if Info__ == nil or not isvector(Pos__) then
            return nil
        end

        if Size__ == nil then
            Size__ = 1
        end

        local Uniform__ = nil

        if isvector(Size__) then
            local Perm__ = Info__.Perm
            local Sx__ = 32 * math.abs(SizeComponent__(Size__, Perm__[1])) / Info__.FitScale
            local Sy__ = 32 * math.abs(SizeComponent__(Size__, Perm__[2])) / Info__.FitScale
            local Sz__ = 32 * math.abs(SizeComponent__(Size__, Perm__[3])) / Info__.FitScale

            if math.abs(Sx__ - Sy__) <= 0.000001 and math.abs(Sy__ - Sz__) <= 0.000001 then
                Uniform__ = Sx__
            else
                Uniform__ = (Sx__ * Sy__ * Sz__) ^ (1 / 3)
            end
        else
            Uniform__ = 32 * math.abs(Size__) / Info__.FitScale
        end

        if Uniform__ == nil or Uniform__ <= 0 then
            return nil
        end

        local G__ = Info__.Rot

        if isvector(Rotation__) then
            local JavaRot__ = JavaRotationMatrix__(Rotation__)
            local GmodRot__ = MatMul__(JavaToGmod__, MatMul__(JavaRot__, GmodToJava__))
            G__ = MatMul__(GmodRot__, Info__.Rot)
        end

        local Angles__ = MatrixToAngle__(G__)
        local Offset__ = Info__.Offset
        local OffX__ = G__[1][1] * Offset__.x + G__[1][2] * Offset__.y + G__[1][3] * Offset__.z
        local OffY__ = G__[2][1] * Offset__.x + G__[2][2] * Offset__.y + G__[2][3] * Offset__.z
        local OffZ__ = G__[3][1] * Offset__.x + G__[3][2] * Offset__.y + G__[3][3] * Offset__.z
        local WorldPos__ = Vector(
            Pos__.x * 64 - Uniform__ * OffX__,
            -Pos__.z * 64 - Uniform__ * OffY__,
            Pos__.y * 64 - Uniform__ * OffZ__
        )

        local Ent__ = ents.Create("prop_dynamic_override")

        if not IsValid(Ent__) then
            return nil
        end

        Ent__:SetModel(Info__.Path)
        Ent__:SetPos(WorldPos__)
        Ent__:SetAngles(Angles__)
        Ent__:Spawn()
        Ent__:Activate()
        Ent__:SetCollisionGroup(COLLISION_GROUP_WORLD)
        Ent__:SetMoveType(MOVETYPE_NONE)
        Ent__:DrawShadow(true)
        Ent__:SetModelScale(Uniform__, 0)
        Ent__.GMMJavaScene = true
        Ent__.GMMJavaKeep = true
        Ent__.GMMJavaModel = Model__

        return Ent__
    end

    function GMM.Java.HasScene()
        for _, Ent__ in ipairs(ents.GetAll()) do
            if IsValid(Ent__) and Ent__.GMMJavaScene then
                return true
            end
        end

        return false
    end

    function GMM.Java.CreateScene()
        local AllEnts__ = ents.GetAll()

        for I__ = #AllEnts__, 1, -1 do
            local Ent__ = AllEnts__[I__]

            if IsValid(Ent__) and Ent__.GMMJavaScene then
                Ent__:Remove()
            end
        end

        local Models__ = GMM.Java.Models
        local Spawn__  = GMM.Java.SpawnObject

        for X__ = 0, 9 do
            for Y__ = 0, 9 do
                for Z__ = 0, 9 do
                    Spawn__(Models__.Cube, Vector(X__ * 4, Y__ * 4, Z__ * 4), 1)
                end
            end
        end

        do
            local CarRot__ = Vector(90, 0, 0)

            for X__ = 0, 19 do
                Spawn__(Models__.Car, Vector(X__ * 100, 0, 100), 1, CarRot__)
            end
        end

        Spawn__(Models__.Teapot, Vector(0, 300, 0), 1)

        Spawn__(Models__.Square, Vector(10, -100, 0), 1)
        Spawn__(Models__.Cube, Vector(15, -100, 0), 1)
        Spawn__(Models__.Statue, Vector(20, -100, 0), 1)
        Spawn__(Models__.Platonic, Vector(0, -500, 0), 1)
        Spawn__(Models__.Pear, Vector(0, -1000, 0), 1)
        Spawn__(Models__.Blocky, Vector(200, -100, 0), 1)
        Spawn__(Models__.Blocky, Vector(500, -100, 0), 100)
        Spawn__(Models__.Blocky, Vector(500, -500, 0), 500)
        Spawn__(Models__.Blocky, Vector(2000, -2000, 0), 1000)
        Spawn__(Models__.Orb, Vector(0, 0, 0), 100)

        local PhysicsPositions__ = {
            {0, -100, 10}, {1, -100, 10}, {2, -100, 10},
            {0, -100, 11}, {2, -100, 11},
            {0, -100, 12}, {1, -100, 12}, {2, -100, 12},
            {0, -99, 10}, {2, -99, 10},
            {0, -99, 12}, {2, -99, 12},
            {0, -98, 10}, {1, -98, 10}, {2, -98, 10},
            {0, -98, 11}, {2, -98, 11},
            {0, -98, 12}, {1, -98, 12}, {2, -98, 12}
        }

        for I__ = 1, #PhysicsPositions__ do
            local P__ = PhysicsPositions__[I__]
            Spawn__(Models__.Cube, Vector(P__[1], P__[2], P__[3]), 1)
        end

        for X__ = 0, 9 do
            for Y__ = 0, 9 do
                for Z__ = 0, 9 do
                    Spawn__(Models__.Sphere, Vector(X__ * 2 - 100, Y__ * 2 - 100, Z__ * 2 + 100), 1)
                end
            end
        end

        for I__ = 0, 9 do
            Spawn__(Models__.Sphere, Vector(I__ * 10 - 100, -100, -100), 5)
        end
    end

    for _, Info__ in pairs(ModelInfo__) do
        util.PrecacheModel(Info__.Path)
    end

    hook.Add("InitPostEntity", "gmm_java_scene_init", function()
        if not GMM.Java.HasScene() then
            GMM.Java.CreateScene()
        end
    end)

    hook.Add("PlayerInitialSpawn", "gmm_java_scene_player", function()
        if not GMM.Java.HasScene() then
            GMM.Java.CreateScene()
        end
    end)

    hook.Add("PostCleanupMap", "gmm_java_scene_cleanup", function()
        GMM.Java.CreateScene()
    end)

    GMM.Java.WorldCleanupAt = 0

    hook.Add("Think", "gmm_java_world_cleanup", function()
        local Now__ = CurTime()

        if Now__ < (GMM.Java.WorldCleanupAt or 0) then
            return
        end

        GMM.Java.WorldCleanupAt = Now__ + 0.5

        local Radius__  = GMM.Java.WorldRadius
        local Edge__    = Radius__ - GMM.Java.WorldCleanMargin
        local EdgeSqr__ = Edge__ * Edge__

        local function RemoveOutside__(Class__)
            for _, Ent__ in ipairs(ents.FindByClass(Class__)) do
                if IsValid(Ent__) and not Ent__.GMMJavaKeep then
                    local Min__, Max__
                    if isfunction(Ent__.WorldSpaceAABB) then
                        Min__, Max__ = Ent__:WorldSpaceAABB()
                    elseif isfunction(Ent__.OBBMins) and isfunction(Ent__.OBBMaxs) then
                        local Pos__ = Ent__:GetPos()
                        Min__ = Pos__ + Ent__:OBBMins()
                        Max__ = Pos__ + Ent__:OBBMaxs()
                    end
                    local DistSqr__ = nil

                    if Min__ ~= nil and Max__ ~= nil then
                        local Fx__ = math.max(math.abs(Min__.x), math.abs(Max__.x))
                        local Fy__ = math.max(math.abs(Min__.y), math.abs(Max__.y))
                        local Fz__ = math.max(math.abs(Min__.z), math.abs(Max__.z))
                        DistSqr__ = Fx__ * Fx__ + Fy__ * Fy__ + Fz__ * Fz__
                    else
                        local Pos__ = Ent__:GetPos()
                        DistSqr__ = Pos__.x * Pos__.x + Pos__.y * Pos__.y + Pos__.z * Pos__.z
                    end

                    if DistSqr__ ~= nil and DistSqr__ > EdgeSqr__ then
                        Ent__:Remove()
                    end
                end
            end
        end

        RemoveOutside__("prop_*")
        RemoveOutside__("npc_*")
    end)
end
