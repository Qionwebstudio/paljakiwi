-- 명식판 창: 화면 가운데에 두루마리 명식판(천명록 Unity 마지막 판 myeongsik)을 열고 음양 뒤집기·기둥·행·전체 리롤을 한다.
-- 리롤하면 바뀐 칸이 룰렛처럼 글자를 굴리다 왼쪽 기둥부터 차례로 멈춘다(2026-12-29).
-- 배치값은 assets/art/ui/myeongsik/layout.json(판 1584×801)을 옮겨 적었다. 연주·월주 이름표는 뺐다(2026-12-29 사용자 결정).
-- 칸·알약·배지는 myeongsik-reference(오행 × 음양 칸, 양은 밝게·음은 어둡게)를 쓴다.
local G = require("src.saju.ganji")
local R = require("src.game.rules")
local Art = require("src.view.art")
local Sfx = require("src.view.sfx")
local lg = love.graphics
local floor, min, max, sin = math.floor, math.min, math.max, math.sin

local B = {}
local ui                                          -- view.lua의 그리기 도움 함수(B.init로 받는다)
local DIR, REF = "ui/myeongsik/", "ui/myeongsik-reference/"
local TILE = {}                                   -- TILE[오행 + 1][양이면 1, 음이면 2]
for e, n in ipairs({ "wood", "fire", "earth", "metal", "water" }) do TILE[e] = { REF .. "tile-" .. n .. "-yang", REF .. "tile-" .. n .. "-yin" } end
local COMBOS = { "삼합 목", "삼합 화", "삼합 금", "삼합 수", "방합 봄", "방합 여름", "방합 가을", "방합 겨울" }
local GLYPHS = { G.stems, G.branches }
local NAMES = { G.stemNames, G.branchNames }
local ANIMAL = {}
for b = 1, 12 do ANIMAL[b] = "animals/animal-" .. (b - 1) end
local GOLD, RED, CREAM = { .97, .77, .34 }, { .9, .33, .3 }, { .99, .95, .86 }
local INK = { { 1, .97, .9 }, { 1, .88, .6 } }        -- 칸 글자: 양 = 흰 크림, 음 = 옅은 금빛
local PILL_INK = { { .22, .145, .08 }, { 1, .95, .84 } }   -- 알약 글자: 양 알약은 어둡게, 음 알약은 밝게(layout.json polarityStyle)

-- 판 원본 좌표 → 화면: 판 너비 1584가 화면 너비에 들어오게 줄이고 화면 가운데에 둔다
local S = .45
local OX, OY = floor(360 - 792 * S), 400
local function px(x) return OX + x * S end
local function py(y) return OY + y * S end
local TOP = { { 187, 220, 281, 178 }, { 468, 220, 281, 178 }, { 746, 220, 281, 178 }, { 1023, 220, 281, 178 } }
local BOTTOM = { { 187, 421, 281, 188 }, { 468, 421, 281, 188 }, { 746, 421, 281, 188 }, { 1023, 421, 281, 188 } }
local PILLS = { { 249, 140, 166, 55 }, { 526, 140, 167, 55 }, { 803, 140, 167, 55 }, { 1082, 140, 166, 55 } }   -- 이름표를 빼서 20 위로
local BADGE = { { 255, 380, 152, 49 }, { 536, 380, 152, 49 }, { 814, 380, 152, 49 }, { 1091, 380, 152, 49 } }
local COLUMN = { { 249, 646, 170, 63 }, { 526, 646, 170, 63 }, { 803, 646, 170, 63 }, { 1080, 646, 170, 63 } }
local ALL, ROWS = { 1314, 202, 109, 74 }, { { 1314, 302, 109, 74 }, { 1314, 502, 109, 74 } }

-- 그림 하나를 원본 칸 r에 맞춰 그린다(pad = 그림의 사방 투명 여백 px, grow = 가운데 기준 배율)
local function part(name, r, a, grow, pad)
  local img = Art.get(name).img
  local iw, ih = img:getDimensions()
  local k, p = grow or 1, pad or 0
  local w, h = r[3] * S * k, r[4] * S * k
  local x, y = px(r[1] + r[3] / 2) - w / 2, py(r[2] + r[4] / 2) - h / 2
  lg.setColor(1, 1, 1, a or 1)
  lg.draw(img, x, y, 0, w / (iw - 2 * p), h / (ih - 2 * p), p, p)
end
local function inner(r, fx, fy, fw, fh) return { r[1] + r[3] * fx, r[2] + r[4] * fy, r[3] * fw, r[4] * fh } end

-- ── 룰렛: 칸마다(기둥 4 × 행 2) 굴러가는 상태 ──
local shown = {}                                  -- 마지막으로 본 명식(바뀌면 굴린다)
local reel = {}                                   -- reel[칸] = { t, dur, steps, target, last, land }
for k = 1, 8 do reel[k] = { t = 0, dur = 0, steps = 0, target = 0, last = 0, land = 0 } end
local function cellOf(i, row) return (i - 1) * 2 + row + 1 end
local function spin(i, row, target, old, n)
  local r = reel[cellOf(i, row)]
  r.t = -(i - 1) * .06 - row * .03                -- 왼쪽 기둥부터 살짝 늦게 출발
  r.dur = .75 + (i - 1) * .2 + row * .08          -- 오른쪽으로 갈수록 오래 돌다 멈춘다
  r.steps = n + (i > 2 and n or 0) + (target - old) % n   -- 한두 바퀴 돌고, 띠의 첫 글자가 옛 글자가 되게
  r.target, r.last, r.land = target, -1, 0
end
local function rolling(r) return r.dur > 0 and r.t < r.dur end
local function pos(r)                             -- 지금까지 지나간 글자 수(감속: 3제곱 ease-out)
  local p = max(0, min(1, r.t / r.dur))
  return r.steps * (1 - (1 - p) ^ 3)
end
function B.busy() for k = 1, 8 do if rolling(reel[k]) then return true end end return false end

function B.update(g, dt, open)
  for i = 1, 4 do
    local c, old = g.hand[i], shown[i]
    if open and old and c ~= old and c >= 0 and old >= 0 then
      if c % 10 ~= old % 10 then spin(i, 0, c % 10, old % 10, 10) end
      if c % 12 ~= old % 12 then spin(i, 1, c % 12, old % 12, 12) end
    end
    shown[i] = c
  end
  local tick, land = false, false
  for k = 1, 8 do
    local r = reel[k]
    if r.land > 0 then r.land = max(0, r.land - dt * 3) end
    if rolling(r) then
      r.t = r.t + dt
      if r.t >= r.dur then r.land, land = 1, true
      elseif r.t > 0 then
        local n = floor(pos(r))
        if n ~= r.last then r.last, tick = n, true end
      end
    end
  end
  if land then Sfx.play("land") elseif tick then Sfx.play("tick") end
end

-- 칸 하나(천간이나 지지 글자 v). 칸 색 = 오행, 밝기 = 음양. 굴러가는 중이면 dy만큼 내려 그린다
local function cell(row, v, r, dy, scale)
  local e = row == 0 and floor(v / 2) or G.branchElements[v + 1]
  local yin = v % 2 + 1                           -- 천간·지지 모두 짝수 번호가 양
  local x, y, w, h = px(r[1]), py(r[2]) + dy, r[3] * S, r[4] * S
  if scale ~= 1 then
    lg.push(); lg.translate(x + w / 2, y + h / 2); lg.scale(scale); lg.translate(-x - w / 2, -y - h / 2)
  end
  local img = Art.get(TILE[e + 1][yin]).img
  local iw, ih = img:getDimensions()
  lg.setColor(1, 1, 1); lg.draw(img, x, y, 0, w / iw, h / ih)
  -- 글자는 칸 밝기와 상관없이 읽히도록 크림색 + 먹 테두리(음 칸은 조금 더 밝은 금빛)
  local ink, left = INK[yin], row == 0 and .62 or .58
  ui.outlined(GLYPHS[row + 1][v + 1], x + 4, y - 2, w * left, "center", 48, ink)
  ui.outlined(NAMES[row + 1][v + 1], x + 4, y + h - 36, w * left, "center", 24, ink)
  ui.outlined(G.elementHanja[e + 1], x + w * .72, y + 4, w * .24, "center", 24, ink)
  if row == 1 then lg.setColor(1, 1, 1); Art.center(Art.get(ANIMAL[v + 1]), x + w * .78, y + h * .66, w * .38) end
  if scale ~= 1 then lg.pop() end
end
local function reelCell(i, row, c, r)
  local rl, n = reel[cellOf(i, row)], row == 0 and 10 or 12
  local v = row == 0 and c % 10 or c % 12
  if not rolling(rl) then cell(row, v, r, 0, 1 + .12 * sin(rl.land * math.pi)); return end
  -- 글자 띠: 마지막 글자(target)가 steps번째. 지금 자리 사이를 이어 그려 위에서 아래로 흐르게
  local p = pos(rl)
  local base, frac = floor(p), p - floor(p)
  local h = r[4] * S
  local sx, sy = lg.transformPoint(px(r[1]) - 4, py(r[2]))
  local ex, ey = lg.transformPoint(px(r[1] + r[3]) + 4, py(r[2] + r[4]))
  lg.setScissor(floor(sx), floor(sy), floor(ex - sx + .5), floor(ey - sy + .5))
  cell(row, (rl.target - rl.steps + base) % n, r, frac * h, 1)
  cell(row, (rl.target - rl.steps + base + 1) % n, r, (frac - 1) * h, 1)
  lg.setScissor()
  lg.setColor(1, 1, 1, .25); lg.rectangle("fill", px(r[1]), py(r[2]), r[3] * S, r[4] * S * .12)   -- 위쪽 빛
end

-- 나무 단추: 바탕 + 아이콘(누를 수 없으면 흐리게). hit은 손가락 크기만큼 넓힌다
local function woodButton(id, arg, r, icon, ok, square)
  local held = ui.button(id, arg, px(r[1]) - 12, py(r[2]) - 12, r[3] * S + 24, r[4] * S + 24)
  local k, a = held and .92 or 1, ok and 1 or .45
  part(DIR .. (square and "button-wood-square" or "button-wood"), r, a, k)
  local s = min(r[3], r[4]) * .8                  -- 아이콘은 단추 높이의 80% 정사각형(128px 그림, 여백 12)
  part(DIR .. icon, { r[1] + r[3] / 2 - s / 2, r[2] + r[4] / 2 - s / 2, s, s }, a, k, 12)
end

-- 음양 뒤집기 알약: 양은 밝은 갈색에 태극이 오른쪽, 음은 남색에 태극이 왼쪽. 누르면 그 기둥의 음양이 바뀐다
local function flipPill(i, c, ok)
  local r = PILLS[i]
  local held = ui.button("flip", i, px(r[1]) - 14, py(r[2]) - 30, r[3] * S + 28, r[4] * S + 44)
  local yang = G.isYang(c)
  local k, a, grow = held and .92 or 1, ok and 1 or .5, 1.25
  part(REF .. (yang and "pill-yang" or "pill-yin"), r, a, grow * k)
  local w, h = r[3] * S * grow * k, r[4] * S * grow * k
  local x, y = px(r[1] + r[3] / 2) - w / 2, py(r[2] + r[4] / 2) - h / 2
  local s = h * .82
  local ix = yang and x + w - s - h * .3 or x + h * .3
  local img = Art.get(DIR .. "icon-taegeuk").img
  lg.setColor(1, 1, 1, a); lg.draw(img, ix, y + (h - s) / 2, 0, s / 104, s / 104, 12, 12)
  local tx = yang and x or ix + s
  ui.text(yang and "양" or "음", tx, y + h / 2 - 16, w - s - h * .3, "center", 24, yang and PILL_INK[1] or PILL_INK[2], a)
end

function B.draw(g)
  ui.button("pillars", nil, 0, 0, 720, 1280)      -- 판 밖을 누르면 닫는다
  ui.button("veil", nil, px(40), py(20), 1500 * S, 760 * S)
  lg.setColor(1, 1, 1); lg.draw(Art.get(DIR .. "board").img, OX, OY, 0, S, S)
  ui.outlined("명식", 0, OY - 56, 720, "center", 48, GOLD)
  local ok = R.canRoll(g)
  for i = 1, 4 do
    local c = g.hand[i]
    if c >= 0 then
      flipPill(i, c, g.luck >= 1)
      reelCell(i, 0, c, TOP[i]); reelCell(i, 1, c, BOTTOM[i])
      if G.resonates(c) and not rolling(reel[cellOf(i, 0)]) and not rolling(reel[cellOf(i, 1)]) then
        -- 공명: 두 칸에 금빛 테두리, 사이에 별 배지
        part(REF .. "tile-glow", TOP[i], 1, 1, 2); part(REF .. "tile-glow", BOTTOM[i], 1, 1, 2)
        part(REF .. "badge-resonance", BADGE[i], 1, 1.15)
        part(DIR .. "icon-star", inner(BADGE[i], .5 - 30 / 152, -.1, 60 / 152, 1.2), 1, 1, 12)
      end
    end
    woodButton("reroll", i, COLUMN[i], "icon-column", ok)
  end
  woodButton("rerollAll", nil, ALL, "icon-reroll", ok, true)
  woodButton("rerollRow", 0, ROWS[1], "icon-swap", ok, true)
  woodButton("rerollRow", 1, ROWS[2], "icon-swap", ok, true)
  -- 비용: 무료가 남았으면 "무료 n", 다 쓰면 다이아 1
  local y = py(801) + 12
  local tw, th = 273 * .7, 93 * .7
  lg.setColor(1, 1, 1); lg.draw(Art.get(DIR .. "tag-free").img, 360 - tw / 2, y, 0, .7, .7)
  if R.rollCost(g) == 0 then ui.text(ui.memo("free", g.freeRolls, B.freeText), 360 - tw / 2, y + th / 2 - 16, tw, "center", 36, { .62, .93, .4 })
  else ui.diamond(312, y + th / 2); ui.text(ui.memo("cost", g.luck, B.costText), 336, y + th / 2 - 16, 120, "left", 36, g.luck >= R.ROLL_COST and CREAM or RED) end
  -- 명식 효과: 오행 글자 수 · 합/충 · 전체 배율
  local b, by = g.bonus, y + th + 12
  ui.panel(20, by, 680, 76, .9)
  for i = 1, 5 do
    local x = 34 + (i - 1) * 58
    ui.box(x, by + 14, 52, 48, ui.ELEMENT[i], 8, b.letters[i] > 0 and 1 or .3)
    ui.text(ui.memo("let" .. i, b.letters[i], tostring), x, by + 20, 52, "center", 36, ui.INK)
  end
  local mark = b.combo >= 0 and COMBOS[b.combo + 1] or b.bad > 0 and "충·자형" or b.resonance > 0 and "공명" or ""
  ui.text(mark, 324, by + 28, 200, "center", 24, b.combo < 0 and b.bad > 0 and RED or GOLD)
  ui.text(ui.memo("all", b.all, B.allText), 520, by + 20, 166, "right", 36, b.all >= 1 and GOLD or RED)
end
function B.freeText(v) return "무료 " .. v end
function B.costText(v) return R.ROLL_COST .. "  (" .. v .. ")" end
function B.allText(v) return ("×%.2f"):format(v) end

function B.init(t)
  ui = t
  Art.get(DIR .. "board")
  for e = 1, 5 do Art.get(TILE[e][1]); Art.get(TILE[e][2]) end
  for b = 1, 12 do Art.get(ANIMAL[b]) end
  -- 큰 손그림을 많이 줄여 그리므로 부드럽게 거른다
  for _, n in ipairs({ "board", "button-wood", "button-wood-square", "icon-column", "icon-reroll", "icon-swap", "icon-star", "icon-taegeuk", "tag-free" }) do
    Art.get(DIR .. n).img:setFilter("linear", "linear")
  end
  for _, n in ipairs({ "pill-yang", "pill-yin", "badge-resonance", "tile-glow" }) do Art.get(REF .. n).img:setFilter("linear", "linear") end
  for e = 1, 5 do Art.get(TILE[e][1]).img:setFilter("linear", "linear"); Art.get(TILE[e][2]).img:setFilter("linear", "linear") end
end

return B
