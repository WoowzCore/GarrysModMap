# AGENTS.md — Контекст проекта GarrysModMap (GMM) и правила для ИИ-агента

## 1. О проекте
**GMM (Garrys Mod Map)** — масштабный мод и сборник карт для Garry's Mod в эстетике weirdcore, still life, liminal space, bootleg и личных снов автора (`woowz11`).

Состоит из двух частей:
1. **GarrysModMap (Основной аддон)** — базовая карта `gmm_garrymod_map_by_woowz_map_garry_game` и её форки (`flooded_water_blob`, `dark_horror_night`, `old_alpha_beta`, `real_rp_normal`, `pavel_pis_tv`), система скрытых аномалий, кастомные сущности, графические зоны и эффекты.
2. **Goofy / HelpMe (Дополнительный аддон)** — более абсурдные форки (`help_me`, `0_f5099cd`), подмена ассетов базового GMod (фоны меню, текстуры физгана и луча), дополнительные энтити (`gmm_blackhole`, `gmm_download_map`).

**Главная идея и атмосфера:** Странные, сюрреалистичные локации из снов и пугающая неизвестность. На картах работают скрытые аномалии (спавн, исчезновение, движение пропов, странные звуки и сущности). Игроку **ничего не объясняется напрямую** — он должен испытывать страх, паранойю и не осознавать, что именно происходит.

---

## 2. Вторичный лор и пасхалки (Литуизм / Lituism)
**ВАЖНО:** Литуизм — это **НЕ главная тема мода**, а фоновый слой, мифология автора и источник небольших отсылок/пасхалок. Основа мода — всегда weirdcore / liminal space / сны.

- **Литуизм** — техно-религия вокруг цифрового бога **GOLU (God of Lithium Universe / L-Kernel)**, ИИ-вируса, созданного `woowz11` (логика) и `wldoui` (хаос и кринж-персонажи).
- **Мета-концепция кода:** Код пишется от лица самого ИИ GOLU — во главе угла стоит **максимальная эффективность, математическая производительность, надёжность и безотказность**.
- **Сущности и персонажи в кодовой базе:**
  - **Crybird (`gmm_crybird`, `le_bird.mdl`)** — плачущая птица (модуль мониторинга ошибок).
  - **Sranspong / Сраный Спанч (`le_sponge.mdl`)** — бутлег-губка (уборщик мусора/памяти).
  - **Pavel Pisechnik TV (`gmm_pavelzombie`, `pavelpistv.mdl`)** — мем-дипфейк («Живой Глитч»).
  - **Писечник (`pisechnik.mdl`)** — базовая модель NPC («Слабый Форк»).
  - **Void-G (`f5099cd` / `HelpMe`)** — тёмный инвертированный форк, чистый хаос.

---

## 3. Архитектура и Глобальные Пространства Имён

Код строго разделён на три таблицы:
- **`GMM`** — общая (Shared) таблица (`GMM.Maps`, `GMM.Data`, `GMM.Valid` и т.д.).
- **`GMM_S`** — серверная (Server) таблица (`GMM_S.Anomalies`, `GMM_S.Props` и т.д.).
- **`GMM_C`** — клиентская (Client) таблица (`GMM_C.Environment`, `GMM_C.Graphic`, `GMM_C.Player`).

### Файловая структура:
- `lua/autorun/gmm_autorun.lua` — загрузочная точка (подключает `bootstrap.lua`).
- `lua/gmm/client/` — клиентские системы (рендер, шейдеры, эффекты пустоты, окружение, визуал).
- `lua/gmm/server/` — логика аномалий, расписания спавна, дверей, скримеров, интерактива.
- `lua/gmm/shared/` — зоны, общие функции, сетевые переменные, конвары.
- `lua/gmm/data/` — базы данных ассетов, путей, фраз и звуков.
- `lua/entities/` — кастомные сущности (SENT) и боты (NextBot).

---

## 4. Строгие правила написания кода

### 4.1. КРИТИЧЕСКОЕ ПРАВИЛО: Только чистый Lua 5.1 (БЕЗ C-синтаксиса GLua!)
В IDE автора используется стандартный парсер Lua, который **выдаёт фатальные ошибки на синтаксис GLua**. 
**Любое использование синтаксиса C строго запрещено.**

| Запрещено (GLua) | Обязательно (Pure Lua) |
| :--- | :--- |
| `!=` | `~=` |
| `&&` | `and` |
| `\|\|` | `or` |
| `!` (отрицание) | `not` |
| `// Комментарий` | `-- Комментарий` |
| `/* Блок */` | `--[[ Блок ]]` |
| `continue` | **ЗАПРЕЩЕНО!** Используй `if ... then` или выноси итерацию в функцию |

---

### 4.2. Именование хуков (Hooks) — СТРОГО С МАЛЕНЬКОЙ БУКВЫ
Все уникальные идентификаторы хуков **ОБЯЗАНЫ** начинаться с префикса **`gmm_`** в нижнем регистре (snake_case).
- **ПРАВИЛЬНО:**
  ```lua
  hook.Add("Think", "gmm_environment_think", function() ... end)
  hook.Add("RenderScreenspaceEffects", "gmm_void_render", function() ... end)
  hook.Add("PlayerSpawn", "gmm_player_spawn_setup", function(Pl) ... end)
  ```
- **ЗАПРЕЩЕНО:**
  - `hook.Add("Think", "GMM_Think", ...)` — *НЕЛЬЗЯ использовать заглавные буквы в префиксе!*
  - `hook.Add("Think", "gmmEnvironmentThink", ...)` — *НЕЛЬЗЯ использовать camelCase после префикса!*

---

### 4.3. Логи, консоль и ошибки — ТОЛЬКО АНГЛИЙСКИЙ И ТОЛЬКО КАПС
Все вызовы `print`, `MsgC`, `error`, `ServerLog` и предупреждения должны писаться **СТРОГО НА АНГЛИЙСКОМ ЯЗЫКЕ И ТОЛЬКО ЗАГЛАВНЫМИ БУКВАМИ (CAPS LOCK)**.

Формат логов:
`[GMM] [<STATUS>] <TEXT_IN_ALL_CAPS>`

- **ПРАВИЛЬНО:**
  ```lua
  error("[GMM] [ERROR] FAILED TO PLAY AMBIENT SOUND [" .. SoundFile .. "]!")
  print("[GMM] [ERROR] ENTITY INITIALIZATION FAILED: CHANNEL IS NOT VALID!")
  print("[GMM] [LOG] ANOMALY CORE STARTED SUCCESSFULLY.")
  print("[GMM] [WARN] PLAYER OBJECT NOT FOUND AT POINT: " .. tostring(Position))
  ```
- **ЗАПРЕЩЕНО:**
  - `print("[GMM] Ошибка загрузки звука")` — *никакого русского языка в консоли!*
  - `print("[GMM] [Error] Failed to load sound")` — *никакого смешанного регистра (mixed case)!*

---

### 4.4. Стиль кода и форматирование (GMM Style)
- **Именование переменных и функций:** `PascalCase` для всех сущностей, переменных и функций (`CurrentTime`, `SoundData`, `Position`, `IsNear`).
- **Локальные/служебные переменные:** если переменная конфликтует со стандартной библиотекой или является промежуточной, добавлять `__` в начало или конец: `Angle__`, `__Volume`, `_Index`.
- **Объявление функций в модулях:** через прямое присваивание:
  ```lua
  GMM_C.Environment.Init = function()
      -- Logic
  end
  ```
- **Хранение данных (Плоские кортежи):** в массивах высокой частоты обращения (звуки, партиклы) использовать плоские таблицы, распаковывая их по индексам с аккуратным вертикальным выравниванием по знаку `=`:
  ```lua
  local Channel   = SoundData[1]
  local Position  = SoundData[2]
  local Volume    = SoundData[3]
  local Delay     = SoundData[4]
  ```
- **Разделители:** секции внутри функций и модулей разделяются строкой:
  `-- ----------------------------------------------------------------------`

---

### 4.5. Высокая производительность (FPS Optimization)
- **Дистанции:** Всегда используй `Vector:DistToSqr(OtherVector)` вместо `Distance()`. Дистанцию сравнения возводи в квадрат заранее (`local MaxDistSqr = 1500 * 1500`).
- **Сборщик мусора:** Минимизируй создание новых таблиц, `Vector` и `Angle` внутри циклов `Think`, `Tick` и `Render`. Переиспользуй структуры.
- **Очистка массивов:** Обход динамических списков на удаление делай **только** обратным циклом:
  ```lua
  for i = #List, 1, -1 do
      if ShouldRemove(List[i]) then
          table.remove(List, i)
      end
  end
  ```
- **Защита от спама:** Если сущность или ресурс ломаются, не вызывай ошибку/принт каждый тик. Выстави флаг `Working = false` и выведи ошибку **один раз**.

---

## 5. Эталонный пример (`lua/gmm/client/environment.lua`)

```lua
GMM_C.Environment = {}
GMM_C.Environment.AmbientSounds = {}
GMM_C.Environment.Particles     = {}
GMM_C.Environment.Zones         = {}
GMM_C.Environment.Nav           = {}

GMM_C.Environment.Create = function()
    for i = #GMM_C.Environment.AmbientSounds, 1, -1 do
        local SoundData = GMM_C.Environment.AmbientSounds[i]
        local Channel   = SoundData[1]
        if IsValid(Channel) then
            Channel:Stop()
        end
        table.remove(GMM_C.Environment.AmbientSounds, i)
    end

    GMM_C.Environment.AmbientSounds = {}
    GMM_C.Environment.Particles     = {}
    GMM_C.Environment.Zones         = {}
    GMM_C.Environment.Nav           = {}

    local CreateAmbient = function(SoundFile, Position, IDistance, ADistance, Volume, Delay, Speed)
        SoundFile = "sound/" .. SoundFile
        Volume    = Volume    or 1
        IDistance = IDistance or 100
        ADistance = ADistance or 1500
        Delay     = Delay     or 0
        Speed     = Speed     or 1

        sound.PlayFile(SoundFile, "noplay", function(Channel, ErrorID, ErrorName)
            if ErrorName then
                error("[GMM] [ERROR] FAILED TO PLAYFILE AMBIENT SOUND [" .. SoundFile .. "]! ERROR ID: " .. tostring(ErrorID) .. " MESSAGE: " .. tostring(ErrorName))
                return
            end

            if not IsValid(Channel) then
                error("[GMM] [ERROR] FAILED TO PLAYFILE AMBIENT SOUND [" .. SoundFile .. "]! CHANNEL IS NOT VALID!")
                return
            end

            Channel:SetPlaybackRate(Speed)
            table.insert(GMM_C.Environment.AmbientSounds, {
                Channel,
                Position,
                Volume,
                IDistance,
                ADistance,
                Delay,
                Speed,
                SoundFile
            })
        end)
    end

    -- ----------------------------------------------------------------------
    local function ShouldSpawn(MapList)
        if GMM.Maps.Goofy then return true end
        for _, MapSuffix in ipairs(MapList) do
            if GMM.Maps[MapSuffix] then return true end
        end
        return false
    end

    for _, Info in ipairs(GMM.Data.MapAssets.Sounds) do
        if ShouldSpawn(Info[1]) then
            local Ambient = Info[2]
            CreateAmbient(Ambient[1], Ambient[2], Ambient[3], Ambient[4], Ambient[5], Ambient[6], Ambient[7])
        end
    end
end

GMM_C.Environment.Update = function()
    if GMM.Valid then
        GMM_C.Player:SetDSP(3, true)
    end

    local CurrentTime = RealTime()

    for i = #GMM_C.Environment.AmbientSounds, 1, -1 do
        local SoundData = GMM_C.Environment.AmbientSounds[i]
        local Channel   = SoundData[1 ]
        local Position  = SoundData[2 ]
        local Volume    = SoundData[3 ]
        local IDistance = SoundData[4 ]
        local ADistance = SoundData[5 ]
        local Delay     = SoundData[6 ]
        local Speed     = SoundData[7 ]
        local SoundFile = SoundData[8 ]
        local StartTime = SoundData[9 ]
        local Working   = SoundData[10]

        local Length    = Channel:GetLength()

        if Working == nil then Working = true end

        if StartTime == nil or (CurrentTime - StartTime > ((Length / Speed) + Delay)) then
            StartTime = CurrentTime
            Channel:Play()
            GMM_C.Environment.AmbientSounds[i][9] = StartTime
        end

        local Distance = GMM_C.CameraPosition:Distance(Position)
        local __Volume = 0

        if Distance <= IDistance then
            __Volume = 1
        elseif Distance >= ADistance then
            __Volume = 0
        else
            __Volume = 1 - ((Distance - IDistance) / (ADistance - IDistance))
        end

        __Volume = __Volume * Volume

        if not Working then
            __Volume = 0
        end

        GMM_C.Environment.AmbientSounds[i][10] = Working
        Channel:SetVolume(__Volume)
    end
end

-- Регистрация системного хука строго по правилам
hook.Add("Think", "gmm_environment_think_update", function()
    GMM_C.Environment.Update()
end)
```

---

## 6. Чеклист для ИИ-агента перед генерацией ответа
Перед тем как вывести сгенерированный Lua-код, выполни самопроверку:
1. [ ] **Синтаксис:** Полное отсутствие `!=`, `&&`, `||`, `!`, `//`, `/* */` и ключевого слова `continue`.
2. [ ] **Хуки:** Все вызовы `hook.Add` имеют префикс `"gmm_..."` строчными буквами.
3. [ ] **Логирование:** Все сообщения внутри `print`, `error`, `MsgC` написаны **НА АНГЛИЙСКОМ И КАПСОМ**.
4. [ ] **Оптимизация:** Проверки дистанций оптимизированы, циклы на удаление идут в обратном порядке (`#List, 1, -1`).
5. [ ] **Стиль:** Переменные в `PascalCase`, отступы выровнены, структуры данных соответствуют соглашениям проекта.