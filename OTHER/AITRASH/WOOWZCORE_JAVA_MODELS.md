# WoowzCore Java — список моделей для конвертации

Источник мешей: `Woowz11/Woowzcore-very-very-very-old`,
`src/main/resources/assets/meshes/`.
Все цифры замерены по исходникам (вершины, грани, габариты), не на глаз.
Дата: 2026-12-12.

---

## 1. Готовые OBJ (уже лежат в аддоне)

| OBJ | Геометрия | UV | Назначение |
|---|---|---|---|
| `models/woowz11/scene/source/woowzcore_cube.obj` | 24 v / 6 квадов, 64×64×64 | 0..1 на грань | кубы сцены |
| `models/woowz11/scene/source/woowzcore_square.obj` | 4 v / 1 квад, 64×64, плоскость XY, +Z | 0..1 | панель/декаль |
| `models/woowz11/scene/source/woowzcore_floor.obj` | 4 v / 1 квад, 8192×8192, XZ при Y=0 | 0..16 (тайл 512) | пол |

Все три: Y-up, начало координат в центре (у пола верхняя плоскость в Y=0),
обход граней совпадает с нормалями (`minNormalDot = 1`).

Импорт в Blender: обычный, `Up = Y`, без поворотов.

---

## 2. Модели, которые нужно сконвертировать

★ — минимум для сцены, ☆ — галерея/опционально.

Целевая папка: `models/woowz11/scene/` (MDL + VVD + VTX),
исходники — в `models/woowz11/scene/source/`, QC рядом с SMD.

| # | MDL | Источник | Verts / Faces | Размер источника | Масштаб → размер в Source | Origin | Физика | Материал |
|---|---|---|---|---|---|---|---|---|
| 1 ★ | `models/woowz11/scene/woowzcore_cube.mdl` | `woowzcore_cube.obj` (готов) | 24 / 6 | 2×2×2 | 1 (уже 64³) | центр | box 64³, mass 20 | новый `.../woowzcore/java/windowgui_prop` |
| 2 ★ | `models/woowz11/scene/woowzcore_floor.mdl` | `woowzcore_floor.obj` (готов) | 4 / 1 | 2×2 | 1 (уже 8192²) | верх в Z=0 | box 8192×8192×16, static | `woowzcore/concrete` или новый бежевый `floor` |
| 3 ★ | `models/woowz11/scene/woowzcore_square.mdl` | `woowzcore_square.obj` (готов) | 4 / 1 | 2×2 | 1 | центр | нет | `windowgui_prop` |
| 4 ★ | `models/woowz11/scene/woowzcore_car.mdl` | `test.obj` — **Alfa Romeo 147** | 53012 / 97214 | 76.10×164.16×64.83 | 1 → 76×164×65 | колёса в Z=0, центр по X | `$concave`, mass 1200 | `woowzcore/black` + `concrete` (текстур нет) |
| 5 ☆ | `models/woowz11/scene/woowzcore_teapot.mdl` | `131.obj` — **Utah teapot** | 530 / 1024 | 182.72×89.54×113.70 | 0.5 → 91×45×57 | низ по центру | convex, mass 50 | `woowzcore/crystal` |
| 6 ☆ | `models/woowz11/scene/woowzcore_pear.mdl` | `test3.obj` — **груша** | 928 / 1528 | 195.57×271.61×205.37 | 0.3 → 59×81×62 | низ по центру | convex, mass 5 | `woowzcore/crystal2` |
| 7 ☆ | `models/woowz11/scene/woowzcore_rock.mdl` | `test2.obj` — бугристый шар | 930 / 1024 | 578.02×568.45×552.16 | 0.1 → 58×57×55 | низ по центру | convex, mass 20 | `woowzcore/concrete` |
| 8 ☆ | `models/woowz11/scene/woowzcore_mannequin.mdl` | `neyznaha.obj` — гуманоид | 273 / 292 | 0.98×1.81×0.32 | 40 → 39×72×13 | низ по центру | convex, mass 70 | `woowzcore/gray` |
| 9 ☆ | `models/woowz11/scene/woowzcore_blocky.mdl` | `test4.obj` — блочный проп | 64 / 48 | 2.87×7.91×14.35 | 10 → 29×79×143 | низ по центру | convex, mass 20 | `woowzcore/concrete` |
| 10 ☆ | `models/woowz11/scene/woowzcore_orb.mdl` | `test5.fbx` — каркасный шар | 178060 / 178176 | 1.98×1.96×2.00 | 32 → ⌀63 | центр | convex, mass 50 | `woowzcore/chromotest` |

---

## 3. Уже есть в аддоне — конвертировать не надо

| MDL | Источник | Verts (SMD) | Габарит SMD |
|---|---|---|---|
| `models/woowz11/other/sphere.mdl` | `sphere.obj` (QC `$scale 4`) | 602 | 64×64×64 |
| `models/woowz11/other/skysphere.mdl` | `skysphere.fbx` | 218 | 129.7×129.7×129.7 |
| `models/woowz11/other/woowzcore_statue.mdl` | своя кристальная геометрия | 271 | 38.8×12.7×71.7 |
| `models/woowz11/other/broken_statue.mdl` | своя геометрия | 180 | 64.2×8.8×29.1 |
| `models/woowz11/other/woowzcore_compass.mdl` | `arrow.obj` (HUD) | 15 | 11.18×11.18×1.64 |

---

## 4. Оси и импорт

- Все OBJ, кроме машины, — **Y-up** (человечек 1.81 по Y). Импорт по умолчанию:
  `Up = Y`, `Forward = -Z`.
- `test.obj` (Alfa 147) — **Z-up**: колёса на `z ≈ 0.11`, длина по Y.
  Импортировать с `Up = Z` либо после импорта повернуть на `-90°` по X.
- `.mesh` (cube/square/sprite/polygon/line) — кастомный формат, готовые OBJ его заменяют.
- `$autocenter` в QC сдвинет начало в центр габарита. Для пропов с
  origin «низ по центру» его лучше не ставить, а выставить pivot вручную.

---

## 5. Машина (важно)

В репозитории **одна** машина: `test.obj`, Alfa Romeo 147.
20 групп материалов: `Alfa_147.*Mtl`, `Alfa-alu`, `Alfa-logo`,
`Alfa-wheel-inside`, `Felge*.Mtl`, `Reifen*.Mtl`, `FIAT_INTERIOR`.

- MTL `Alfa147_bymaterial.mtl` и текстуры **отсутствуют** в репозитории.
- Варианты материала:
  1. простой `woowzcore/black.vmt` на кузов + `concrete` на колёса;
  2. дать свою текстуру/UV-развёртку;
  3. натянуть `windowgui.png` (как Java делала на кубах).
- Коллизия: `$concave` (машина полая внутри), mass ~1200.

---

## 6. Материалы

Существующие в аддоне (`materials/woowz_map/.../woowzcore/`):
`concrete`, `crystal`, `crystal2`, `crystal3`, `crystal4`, `glow`, `glow2`,
`gray`, `black`, `wireframe`, `chromotest`, `planks_vertex`, `concrete_vertex`.

Новые, если нужны:
- `materials/woowz_map/.../woowzcore/java/windowgui_prop.vmt` —
  `LightmappedGeneric`, `$basetexture` = VTF из `windowgui.png`, `$surfaceprop concrete`.
- `materials/woowz_map/.../woowzcore/java/floor.vmt` —
  бежевый пол; можно просто указать `$basetexture` на существующий `woowzcore/concrete`
  и крутить `$basetexturetransform` / UV-тайл 0..16.

---

## 7. Что прислать обратно

1. Итоговые пути MDL, которые реально сконвертированы.
2. Пути VMT для пола/кубов (если делаешь новые).
3. Изменённый масштаб, если отличается от таблицы.
4. Решение по текстуре машины.

После этого в `lua/gmm/shared/map_woowzcore_java.lua` добавляется спавн сцены:
пол с `GMMJavaKeep`, сетка кубов, машина, галерея, свет.
