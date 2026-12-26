GMM.Data = GMM.Data or {}

GMM.Data.MapAssets = {
    Music = {
        Default = {
            {
                GMM.Data.Musics.PTSR_anomaly,
                GMM.Data.Musics.PTSR_jail
            }, {
                GMM.Data.Musics.BAKGROUND_Resume,
                GMM.Data.Musics.BOC_Blood_In_The_Labyrinth,
                GMM.Data.Musics.C418_Cubic_Lands,
                GMM.Data.Musics.CB_VAF_Lighters,
            }
        },

        Anhedonia = {
            {
                GMM.Data.Musics.PTSR_saint_side
            }, {
                GMM.Data.Musics.AY_Chthonic_Symphony,
                GMM.Data.Musics.AK_New_Dawn,
                GMM.Data.Musics.AO_Dopamine_for_Her_Professing_Edit,
                GMM.Data.Musics.Burial_Forgive,
                GMM.Data.Musics.CB_VAF_Deep_Under_the_Surface_of_Level_7,
            }
        },

        Flood = {
            {
                
            }, {
                GMM.Data.Musics.AK_New_Dawn,
                GMM.Data.Musics.AO_AY_Betrayal,
                GMM.Data.Musics.CVJ_Not_Dreaming,
                GMM.Data.Musics.CB_VAF_Deep_Under_the_Surface_of_Level_7,
                GMM.Data.Musics.CB_VAF_WaterWorld43,
            }
        },

        Old = {
            {
                
            }, {
                GMM.Data.Musics._0SS_Dreamscape,
                GMM.Data.Musics.BE_Equilibrium,
                GMM.Data.Musics.C418_Beginning_2,
                GMM.Data.Musics.C418_Dreiton,
            }
        },

        Dark = {
            {
                
            }, {
                GMM.Data.Musics.AY_Chthonic_Symphony,
                GMM.Data.Musics.AB_BH_AS_LB_RT_Soft_Hearted,
                GMM.Data.Musics.AK_Darkwood,
                GMM.Data.Musics.AO_AY_Betrayal,
                GMM.Data.Musics.BB_Misanthrop,
                GMM.Data.Musics.BOC_Blood_In_The_Labyrinth,
                GMM.Data.Musics.Burial_Forgive,
                GMM.Data.Musics.CB_VAF_Lighters,
            }
        },

        Goofy = {
            {
                
            }, {
                GMM.Data.Musics._77yolan_bluudud_2,
                GMM.Data.Musics.A2_Reykjavik,
                GMM.Data.Musics.Brisk_Vagabond_The_Only_Ones_Original_Mix,
                GMM.Data.Musics.Broosnica_Black_Black_Heart_Rave_Mix,
                GMM.Data.Musics.CEJ_Korrekt_Schnitzel,
                GMM.Data.Musics.Castision_How_You_Feel,
                GMM.Data.Musics.Castision_Null,
                GMM.Data.Musics.CS_Rent_Due,
                GMM.Data.Musics.CM_Happy_Generation_AleX_Tune_Future_Hardcore_Remix,
            }
        },

        Pavel = {
            {
                
            }, {
                GMM.Data.Musics.AH_Planquadrat,
                GMM.Data.Musics.A2_Reykjavik,
                GMM.Data.Musics.BOC_Aquarius_Version_3,
                GMM.Data.Musics.C418_Chirp,
            }
        },

        Backrooms = {
            {
                
            }, {
                GMM.Data.Musics.AO_Leisure_Time,
                GMM.Data.Musics.AO_Morbid_Curiosity,
                GMM.Data.Musics.Betatrip_useless
            }
        },

        Lane = {
            {
                
            }, {
                GMM.Data.Musics.AH_Planquadrat,
                GMM.Data.Musics.AO_AY_Betrayal,
                GMM.Data.Musics.BOC_Blood_In_The_Labyrinth,
                GMM.Data.Musics.CVJ_Not_Dreaming
            }
        },

        Multiplayer = {
            {
                
            }, {
                GMM.Data.Musics.Castision_Null,
                GMM.Data.Musics.Crescent_Yandere_ionwan2go
            }
        },

        SToilet = {
            {
                
            }, {
                
            }
        },
    },

    -- Звуки: maps, sound = "путь/к/файлу.wav" или "https://ссылка", либо url = "https://ссылка", pos, minDist = 100, maxDist = 1500, volume = 1, delay = 0, speed = 1, music = false
    -- pos может быть числом (ID позиции из GMM_S.Data.Positions) или Vector.
    Sounds = {
        { maps = {"Default", "Nastol", "Flood", "Old", "Pavel"}, sound = "woowz11/music/greetings.wav", pos = Vector(392, 488, 1328), minDist = 10, maxDist = 500, volume = 50, speed = 0.9, music = true },
        { maps = {"Dark"}, sound = "woowz11/music/greetings.wav", pos = Vector(392, 488, 1328), minDist = 10, maxDist = 500, volume = 50, speed = 0.7, music = true },
        { maps = {"Default", "Nastol", "Flood", "Old", "Pavel"}, sound = "woowz11/music/concrete_halls.wav", pos = 1, minDist = 10, maxDist = 300, volume = 20, speed = 1, music = true },
        { maps = {"Default", "Nastol", "Flood", "Old", "Pavel"}, sound = "friends/friend_online.wav", pos = Vector(-355, 175, 302), minDist = 10, maxDist = 200, volume = 10, speed = 0.1 },
        { maps = {"Default", "Nastol", "Flood", "Old"}, sound = "ambient/wind/wind_rooftop1.wav", pos = Vector(1405, 473, 2489), minDist = 100, maxDist = 1000 },
        { maps = {"Default", "Nastol", "Flood", "Old"}, sound = "ambient/atmosphere/inside_lighthouse_amb.wav", pos = Vector(-488, -667, 2546), minDist = 100, maxDist = 2000 },
        { maps = {"Default", "Nastol", "Flood"}, sound = "ambient/machines/combine_shield_touch_loop1.wav", pos = Vector(-565, -643, 512), minDist = 100, maxDist = 500, volume = 0.3 },
        { maps = {"Default"}, sound = "ambient/alarms/razortrain_horn1.wav", pos = Vector(0, 0, 0), minDist = 100, maxDist = 500, speed = 2 },
        { maps = {"Default", "Nastol", "Flood", "Dark"}, sound = "ambient/machines/engine4.wav", pos = Vector(-1527, 508, 1401), minDist = 250, maxDist = 750, volume = 2 },
        { maps = {"Default", "Nastol", "Old"}, sound = "ambient/forest_night.wav", pos = Vector(1400, 491, 637), minDist = 100, maxDist = 750 },
        { maps = {"Default", "Nastol", "Old"}, sound = "ambient/gas/steam_loop1.wav", pos = Vector(1364, 747, -1984), minDist = 100, maxDist = 500 },
        { maps = {"Default", "Nastol", "Old"}, sound = "ambient/wind/wind_bass.wav", pos = Vector(1084, 1786, 640), minDist = 500, maxDist = 2500, volume = 0.75 },
        { maps = {"Default", "Nastol", "Old"}, sound = "ambient/guit1.wav", pos = Vector(456, -589, 519), minDist = 100, maxDist = 500, music = true },
        { maps = {"Default"}, sound = "ambient/water/corridor_water.wav", pos = Vector(1415, 723, -3854), minDist = 100, maxDist = 2000 },
        { maps = {"Default"}, sound = "ambient/machines/train_wheels_overhead_loop1.wav", pos = Vector(2444, 647, 96), minDist = 10, maxDist = 200, volume = 0.5 },
        { maps = {"Default"}, sound = "vo/npc/male01/yeah02.wav", pos = 2, minDist = 10, maxDist = 50, volume = 200, speed = 2 },
        { maps = {"Default", "Nastol", "Dark"}, sound = "ambient/creatures/town_moan1.wav", pos = Vector(-1264, -389, 579), minDist = 10, maxDist = 100, volume = 1 },
        { maps = {"Default"}, sound = "ambient/forest_day.wav", pos = Vector(-2354, -624, 656), minDist = 200, maxDist = 1000 },
        { maps = {"Real"}, sound = "ambient/weather/rumble_rain_nowind.wav", pos = Vector(-969, -306, 424 + 2), minDist = 50, maxDist = 400 },
        { maps = {"Real"}, sound = "ambient/weather/rumble_rain_nowind.wav", pos = Vector(-969, -954, 424 + 2), minDist = 50, maxDist = 400 },
        { maps = {"Real"}, sound = "ambient/weather/rumble_rain_nowind.wav", pos = Vector(-73 , -954, 424 + 2), minDist = 50, maxDist = 400 },
        { maps = {"Real"}, sound = "ambient/weather/rumble_rain_nowind.wav", pos = Vector(-73 , -306, 424 + 2), minDist = 50, maxDist = 400 },
        { maps = {"Real"}, sound = "ambient/wind/lightwind.wav", pos = Vector(-465, -626, 1515), minDist = 200, maxDist = 500 },
        { maps = {"Old"}, sound = "ambient/gas/steam_loop1.wav", pos = Vector(1415, 723, -3854), minDist = 100, maxDist = 2000 },
        { maps = {"Old"}, sound = "vo/npc/male01/yeah02.wav", pos = 2, minDist = 10, maxDist = 50, volume = 200, speed = 4 },
        { maps = {"Flood"}, sound = "vo/npc/male01/yeah02.wav", pos = 2, minDist = 50, maxDist = 200, volume = 200, speed = 0.75 },
        { maps = {"Flood"}, sound = "ambient/weather/rumble_rain_nowind.wav", pos = Vector(-231, 1546, 9331), minDist = 100, maxDist = 1500 },
        { maps = {"Flood"}, sound = "ambient/weather/rumble_rain_nowind.wav", pos = Vector(-245, 1553, 1181), minDist = 100, maxDist = 500 },
        { maps = {"Flood"}, sound = "ambient/water/lake_water.wav", pos = Vector(1377, 544, 1095), minDist = 1000, maxDist = 1500 },
        { maps = {"Flood"}, sound = "ambient/water/water_flow_loop1.wav", pos = Vector(-518, -658, 1011), minDist = 50, maxDist = 350 },
        { maps = {"Flood"}, sound = "ambient/water/drip_loop1.wav", pos = Vector(-488, -667, 2546), minDist = 100, maxDist = 2500 },
        { maps = {"Flood"}, sound = "ambient/weather/rumble_rain_nowind.wav", pos = Vector(-357, 1182, 2679), minDist = 100, maxDist = 500 },
        { maps = {"Flood"}, sound = "ambient/weather/rumble_rain_nowind.wav", pos = Vector(-44, 620, 1020), minDist = 100, maxDist = 200 },
        { maps = {"Flood"}, sound = "ambient/outro/messagepacketsmultiple02.wav", pos = Vector(-1511, 437, 445), minDist = 100, maxDist = 500 },
        { maps = {"Dark"}, sound = "woowz11/other/siren.wav", pos = Vector(573, 1643, 872), minDist = 300, maxDist = 700 },
        { maps = {"Default"}, sound = "ambient/weather/lake_water.wav", pos = Vector(2554, -1637, 1328), minDist = 500, maxDist = 1200 },
        { maps = {"Default"}, sound = "ambient/wind/lightwind.wav", pos = Vector(3744, -4194, 1370), minDist = 1000, maxDist = 2000 },
        { maps = {"Default"}, sound = "ambient/water/wave1.wav", pos = Vector(4264, -2859, 1269), minDist = 50, maxDist = 400, volume = 0.25, delay = 5 },
        { maps = {"Default"}, sound = "ambient/water/wave3.wav", pos = Vector(5388, -2757, 1274), minDist = 50, maxDist = 400, volume = 0.25, delay = 7 },
        { maps = {"Pavel"}, sound = "ambient/atmosphere/station_ambience_loop2.wav", pos = Vector(-1960, 3039, 195), minDist = 50, maxDist = 300 },

        { maps = {"Backrooms"}, sound = "woowz11/ambient/fluorescent_lamp.wav", pos = Vector(-236,  542, 537), minDist = 50, maxDist = 400 },
        { maps = {"Backrooms"}, sound = "woowz11/ambient/fluorescent_lamp.wav", pos = Vector(-142,  876, 660), minDist = 50, maxDist = 400 },
        { maps = {"Backrooms"}, sound = "woowz11/ambient/fluorescent_lamp.wav", pos = Vector(-513,  879, 576), minDist = 50, maxDist = 300 },
        { maps = {"Backrooms"}, sound = "woowz11/ambient/fluorescent_lamp.wav", pos = Vector(-954,  878, 576), minDist = 50, maxDist = 300 },
        { maps = {"Backrooms"}, sound = "woowz11/ambient/fluorescent_lamp.wav", pos = Vector(-958,  498, 576), minDist = 50, maxDist = 300 },
        { maps = {"Backrooms"}, sound = "woowz11/ambient/fluorescent_lamp.wav", pos = Vector(-959,  3  , 576), minDist = 50, maxDist = 300 },
        { maps = {"Backrooms"}, sound = "woowz11/ambient/fluorescent_lamp.wav", pos = Vector(-463, -653, 773), minDist = 100, maxDist = 700 },
        { maps = {"Backrooms"}, sound = "woowz11/ambient/fluorescent_lamp.wav", pos = Vector(-511,  192, 512), minDist = 100, maxDist = 400 },
        { maps = {"Backrooms"}, sound = "woowz11/ambient/fluorescent_lamp.wav", pos = Vector( 181, -59 , 496), minDist = 100, maxDist = 400 },

        { maps = {"Default"}, sound = GMM.Data.Musics.PTSR_2_floor, pos = Vector(2485, 1236, 66), minDist = 300, maxDist = 600, volume = 4, music = true },
    },

    -- Зоны дождя: maps, type = "Rain", from, to, color, density = 5
    Zones = {
        { maps = {"Default", "Nastol", "Flood"}, type = "Rain", from = Vector(-44, -983, 4049), to = Vector(-629, -275, 2061), color = Vector(0.5, 0.5, 0.5), density = 1 },
        { maps = {"Flood"}, type = "Rain", from = Vector(-579, -558, 1200), to = Vector(-548, -593, 1189), color = Vector(0.5, 0.5, 0.5), density = 5 },
        { maps = {"Flood"}, type = "Rain", from = Vector(-451, -738, 1168), to = Vector(-422, -768, 1149), color = Vector(0.5, 0.5, 0.5), density = 5 },
        { maps = {"Flood"}, type = "Rain", from = Vector(-495, 1616, 992), to = Vector(-16, 1488, 9231), color = Vector(0.25, 0.25, 0.25) },
        { maps = {"Flood"}, type = "Rain", from = Vector(1007, 1040, 9232), to = Vector(-972, 2031, 10203), density = 15 },
        { maps = {"Flood"}, type = "Rain", from = Vector(-8, 888, 3064), to = Vector(-352, 1463, 2615), color = Vector(0.5, 0.5, 0.5) },
        { maps = {"Flood"}, type = "Rain", from = Vector(-503, 1024, 3064), to = Vector(-384, 1376, 2579), color = Vector(0.25, 0.25, 0.25) },
        { maps = {"Flood"}, type = "Rain", from = Vector(-1, 702, 2048), to = Vector(-96, 515, 1995), color = Vector(0.25, 0.25, 0.25) },
    },

    -- Частицы: maps, type, pos, delay = 0, angle = Angle(0, 0, 0), power = 0, count = 1
    -- Для Droplet angle может быть функцией, возвращающей Angle.
    Particles = {
        { maps = {"Real"}, type = "Cockroach", pos = Vector(322, 212, 432), delay = 240 },
        { maps = {"Flood"}, type = "Bubbles", pos = Vector(1352, 176, 240), delay = 1 },
        { maps = {"Flood"}, type = "Bubbles", pos = Vector(2434, 641, 32), delay = 1.2 },
        { maps = {"Flood"}, type = "Bubbles", pos = Vector(2443, 646, 32), delay = 2.1 },
        { maps = {"Flood"}, type = "Bubbles", pos = Vector(2450, 636, 32), delay = 2.3 },
        { maps = {"Flood"}, type = "Bubbles", pos = Vector(103, -468, 428), delay = 0.9 },
        { maps = {"Flood"}, type = "Bubbles", pos = Vector(-451, 262, 624), delay = 3 },
        { maps = {"Real"}, type = "Droplet", pos = Vector(-969, -306, 424 + 2), delay = 0, angle = function() return Angle(-90 + math.random(-30, 30), math.random(0, 360), 0) end, power = 300, count = 3 },
        { maps = {"Real"}, type = "Droplet", pos = Vector(-969, -954, 424 + 2), delay = 0, angle = function() return Angle(-90 + math.random(-30, 30), math.random(0, 360), 0) end, power = 300, count = 3 },
        { maps = {"Real"}, type = "Droplet", pos = Vector(-73 , -954, 424 + 2), delay = 0, angle = function() return Angle(-90 + math.random(-30, 30), math.random(0, 360), 0) end, power = 300, count = 3 },
        { maps = {"Real"}, type = "Droplet", pos = Vector(-73 , -306, 424 + 2), delay = 0, angle = function() return Angle(-90 + math.random(-30, 30), math.random(0, 360), 0) end, power = 300, count = 3 },
    },

    -- Точки навмеша: maps, pos
    Navmesh = {
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(-517, 490, 448) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(-1301, 1978, 608) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(-1047, 1121, 784) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(-702, 709, 624) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(-561, -123, 848) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(-361, 256, 848) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(-861, 539, 848) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(-194, 614, 768) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(-990, 1847, 32) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(-1397, 1831, 32) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(-969, 2526, -1016) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(106, 1400, -224) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(526, 366, -792) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(703, -343, -800) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(817, 301, -496) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(-128, 21, -224) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(-453, 175, 232) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(-547, 384, -224) },
        { maps = {"Default"}, pos = Vector(-2086, -527, 384) },
        { maps = {"Default"}, pos = Vector(-1717, -683, 432) },
        { maps = {"Default"}, pos = Vector(-1733, -629, 576) },
        { maps = {"Default"}, pos = Vector(-1621, -945, 528) },
        { maps = {"Default"}, pos = Vector(-1167, -961, 528) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(-461, -949, 1216) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(-593, -320, 1216) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(-126, -163, 1024) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(71, -491, 1024) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(334, -437, 1024) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(752, -353, 1040) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(1192, -334, 1040) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(629, 247, 624) },
        { maps = {"Default"}, pos = Vector(1270, 1527, -1016) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(1190, 1813, 984) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(1132, 1859, 1424) },
        { maps = {"Default"}, pos = Vector(1320, 674, 2016) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(1318, 577, 2464) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(1526, 545, 2464) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(1581, 564, 2656) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(557, 94, -496) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(574, 98, -360) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(1965, 787, 816) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(479, 1002, 816) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(2719, 464, 16) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(1184, 1101, 16) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(378, 1123, 240) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(1247, 840, -3929) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(204, 929, 1264) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(175, 941, 1032) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(342, 102, 1032) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(-1200, 143, 1040) },
        { maps = {"Default"}, pos = Vector(-1138, 125, 1544) },
        { maps = {"Default"}, pos = Vector(-3358, -2288, 440) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(6651, 916, 544) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(-426, 1318, 9232) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(-590, -905, 2598) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(-526, -860, 2143) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(-223, -421, 1886) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(481, 1740, 808) },
        { maps = {"Default"}, pos = Vector(486, 2234, 1656) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(393, -583, 432) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(1307, 1077, 624) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(379, -589, 624) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(849, -431, -2040) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(537, 604, 8) },
        { maps = {"Default", "Nastol", "Old"}, pos = Vector(891, 579, 240) },
        { maps = {"Old"}, pos = Vector(2363, 956, 816) },
        { maps = {"Old"}, pos = Vector(-131, 1548, 432) },
        { maps = {"Old"}, pos = Vector(768, 1376, 592) },
        { maps = {"Old"}, pos = Vector(-879, 145, 688) },
    },
}

local function ResolveMusicUrl(Value)
    if type(Value) == "table" then Value = Value.url or Value.Url or Value.src or Value[1] end
    if type(Value) ~= "string" or Value == "" then return nil end
    if string.find(Value, "^https?://") then return Value end

    local Alias = GMM.Data and GMM.Data.Musics and GMM.Data.Musics[Value]
    if type(Alias) == "table" then Alias = Alias.url or Alias.Url or Alias.src or Alias[1] end
    if type(Alias) == "string" and Alias ~= "" then return Alias end
    return nil
end

GMM.Data.MapAssets.GetMusicList = function(MapKey)
    local Music = GMM.Data.MapAssets.Music
    if type(Music) ~= "table" then return {} end

    local ExplicitKey = MapKey ~= nil
    if not ExplicitKey then
        if GMM.Func and GMM.Func.GetMapKeyOrNil then MapKey = GMM.Func.GetMapKeyOrNil() end
        if MapKey == nil then MapKey = GMM.CurrentMap end
    end

    local Entry = nil
    if MapKey ~= nil then Entry = Music[MapKey] end
    if Entry == nil and not ExplicitKey and GMM.CurrentMap then Entry = Music[GMM.CurrentMap] end
    if type(Entry) == "string" then Entry = { Entry } end
    if type(Entry) ~= "table" then return {} end

    local Mode = 0
    if GMM.ConVars ~= nil and GMM.ConVars.GetInt ~= nil then
        local Ok, Value = pcall(GMM.ConVars.GetInt, "music_list")
        if Ok and type(Value) == "number" then Mode = Value end
    end

    local Tables = Entry
    if type(Entry[1]) ~= "table" then Tables = { Entry } end

    local Count = Mode == 1 and 2 or 1
    if Count > #Tables then Count = #Tables end

    local List = {}
    for k = 1, Count do
        local Tracks = Tables[k]
        if type(Tracks) == "string" then Tracks = { Tracks } end
        if type(Tracks) == "table" then
            for i = 1, #Tracks do
                local Url = ResolveMusicUrl(Tracks[i])
                if Url ~= nil then
                    List[#List + 1] = Url
                    if #List >= 255 then break end
                end
            end
        end
        if #List >= 255 then break end
    end

    return List
end