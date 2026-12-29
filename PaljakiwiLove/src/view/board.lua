-- 명식판 창: 화면 가운데에 금장 명식판(천명록 부품 myeongsik-gold)을 열고 기둥·행·전체 리롤을 한다.
-- 리롤하면 바뀐 칸이 룰렛처럼 글자를 굴리다 왼쪽 기둥부터 차례로 멈춘다(2026-12-29).
-- 배치값은 assets/art/ui/myeongsik-gold/layout.json(1670×942 캔버스, 부품마다 사방 6px 투명 여백)을 옮겨 적었다.
local G = require("src.saju.ganji")
local R = require("src.game.rules")
local Art = require("src.view.art")
local Sfx = require("src.view.sfx")
local lg = love.graphics
local floor, min, max, sin = math.floor, math.min, math.max, math.sin

local B = {}
local ui                                          -- view.lua의 그리기 도움 함수(B.init로 받는다)
local DIR = "ui/myeongsik-gold/"
local TILE = { "tile-wood", "tile-fire", "tile-earth", "tile-metal", "tile-water" }
local PILLARS = { "연주", "월주", "일주", "시주" }
local COMBOS = { "삼합 목", "삼합 화", "삼합 금", "삼합 수", "방합 봄", "방합 여름", "방합 가을", "방합 겨울" }
local GLYPHS = { G.stems, G.branches }
local NAMES = { G.stemNames, G.branchNames }
local ANIMAL = {}
for b = 1, 12 do ANIMAL[b] = "animals/animal-" .. (b - 1) end
local INK, CREAM, GOLD, RED = { .2, .12, .08 }, { .99, .95, .86 }, { .97, .77, .34 }, { .9, .33, .3 }
local BROWN = { .45, .27, .14 }

-- 판 원본 좌표 → 화면: 원본 x 45~1500(두루마리 끝)이 화면 너비에 들어오게 줄이고 화면 가운데에 둔다
local S = .47
local OX, OY = floor(360 - 772 * S), floor(610 - 470 * S)
local function px(x) return OX + x * S end
local function py(y) return OY + y * S end
local TOP = { { 250, 258, 252, 207 }, { 503, 258, 241, 207 }, { 744, 258, 242, 207 }, { 987, 258, 241, 207 } }
local BOTTOM = { { 250, 470, 252, 204 }, { 503, 470, 241, 204 }, { 744, 470, 243, 204 }, { 987, 469, 241, 205 } }
local PILLS = { { 295, 180, 181, 76 }, { 542, 180, 177, 76 }, { 781, 180, 180, 76 }, { 1022, 180, 175, 76 } }
local COLUMN = { { 329, 680, 110, 77 }, { 567, 680, 110, 77 }, { 808, 680, 110, 77 }, { 1049, 680, 110, 77 } }
local ROWS = { { 1220, 320, 110, 81 }, { 1220, 530, 110, 81 } }
local ALL = { 1218, 680, 111, 81 }

-- 부품 하나를 원본 칸 r에 그린다(투명 여백 6px을 빼고 맞춘다)
local function part(name, r, a, grow)
  local img = Art.get(DIR .. name).img
  local iw, ih = img:getDimensions()
  local k = grow or 1
  local w, h = r[3] * S * k, r[4] * S * k
  local x, y = px(r[1] + r[3] / 2) - w / 2, py(r[2] + r[4] / 2) - h / 2
  lg.setColor(1, 1, 1, a or 1)
  lg.draw(img, x, y, 0, w / (iw - 12), h / (ih - 12), 6, 6)
end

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

-- 칸 하나(천간이나 지지 글자 v). 굴러가는 중이면 dy만큼 내려 그린다
local function cell(row, v, r, dy, scale)
  local e = row == 0 and floor(v / 2) or G.branchElements[v + 1]
  local x, y, w, h = px(r[1]), py(r[2]) + dy, r[3] * S, r[4] * S
  if scale ~= 1 then
    lg.push(); lg.translate(x + w / 2, y + h / 2); lg.scale(scale); lg.translate(-x - w / 2, -y - h / 2)
  end
  local img = Art.get(DIR .. TILE[e + 1]).img
  local iw, ih = img:getDimensions()
  lg.setColor(1, 1, 1); lg.draw(img, x, y, 0, w / (iw - 12), h / (ih - 12), 6, 6)
  ui.text(GLYPHS[row + 1][v + 1], x + 6, y + h * .1, w * .62, "center", 48, INK)
  ui.text(NAMES[row + 1][v + 1], x + 6, y + h * .6, w * .62, "center", 24, BROWN)
  ui.text(G.elementHanja[e + 1], x + w * .66, y + h * .1, w * .3, "center", 24, BROWN)
  if row == 1 then lg.setColor(1, 1, 1); Art.center(Art.get(ANIMAL[v + 1]), x + w * .79, y + h * .64, w * .38) end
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

-- 리롤 단추: 바탕 + 아이콘(누를 수 없으면 흐리게). hit은 손가락 크기만큼 넓힌다
local function rollButton(id, arg, r, icon, ok)
  local held = ui.button(id, arg, px(r[1]) - 10, py(r[2]) - 10, r[3] * S + 20, r[4] * S + 20)
  local k = held and .92 or 1
  part(id == "rerollAll" and "button-all" or id == "rerollRow" and "button-row" or "button-column", r, ok and 1 or .45, k)
  part(icon, { r[1] + r[3] * .25, r[2] + r[4] * .22, r[3] * .5, r[4] * .5 }, ok and 1 or .45, k)
end

function B.draw(g)
  ui.button("pillars", nil, 0, 0, 720, 1280)      -- 판 밖을 누르면 닫는다
  ui.button("veil", nil, px(60), py(60), 1440 * S, 830 * S)
  lg.setColor(1, 1, 1); lg.draw(Art.get(DIR .. "board").img, OX, OY, 0, S, S)
  ui.outlined("명식", 0, py(70), 720, "center", 36, GOLD)
  local ok = R.canRoll(g)
  for i = 1, 4 do
    local c = g.hand[i]
    -- 음양 알약: 누르면 음양 바꾸기
    local yang = c < 0 or G.isYang(c)
    ui.button("flip", i, px(PILLS[i][1]), py(PILLS[i][2]) - 6, PILLS[i][3] * S, PILLS[i][4] * S + 12)
    part(yang and "pill-yang" or "pill-yin", PILLS[i])
    local pr = PILLS[i]
    lg.setColor(1, 1, 1); lg.draw(Art.get(DIR .. "icon-taegeuk").img, px(pr[1] + 14), py(pr[2] + 12), 0, 52 * S / 432, 52 * S / 432)
    ui.text(PILLARS[i], px(pr[1] + 60), py(pr[2] + 18), (pr[3] - 66) * S, "center", 24, yang and INK or CREAM)
    if c >= 0 then
      reelCell(i, 0, c, TOP[i]); reelCell(i, 1, c, BOTTOM[i])
      if G.resonates(c) and not rolling(reel[cellOf(i, 0)]) and not rolling(reel[cellOf(i, 1)]) then
        local br = { TOP[i][1] + TOP[i][3] / 2 - 70, 440, 139, 53 }
        part("badge-resonance", br)
        ui.text("공명", px(br[1]), py(br[2] + 8), br[3] * S, "center", 24, INK)
      end
    end
    rollButton("reroll", i, COLUMN[i], "icon-column", ok)
  end
  rollButton("rerollRow", 0, ROWS[1], "icon-row", ok)
  rollButton("rerollRow", 1, ROWS[2], "icon-row", ok)
  rollButton("rerollAll", nil, ALL, "icon-reroll", ok)
  -- 비용: 무료가 남았으면 "무료 n", 다 쓰면 다이아 1
  local y = py(890)
  ui.panel(200, y, 320, 64, .9)
  if R.rollCost(g) == 0 then ui.text(ui.memo("free", g.freeRolls, B.freeText), 200, y + 14, 320, "center", 36, GOLD)
  else ui.diamond(300, y + 32); ui.text(ui.memo("cost", g.luck, B.costText), 330, y + 14, 180, "left", 36, g.luck >= R.ROLL_COST and CREAM or RED) end
  -- 명식 효과: 오행 글자 수 · 합/충 · 전체 배율
  local b, by = g.bonus, y + 84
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
  for e = 1, 5 do Art.get(DIR .. TILE[e]) end
  for b = 1, 12 do Art.get(ANIMAL[b]) end
  for _, n in ipairs({ "icon-column", "icon-row", "icon-reroll" }) do Art.get(DIR .. n).img:setFilter("linear", "linear") end   -- 작은 손그림도 부드럽게
end

return B
