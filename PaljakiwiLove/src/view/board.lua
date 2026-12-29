-- 명식판 창: 천명록 Unity 최신 명식판과 같은 모양·자리·크기·글자·연출을 세로 화면(720×1280) 가운데에 그린다(2026-12-29).
-- 숫자(자리·손질값·색·연출 시간)는 모두 src/view/boardlayout.lua(판 그림 1584×801 픽셀)에서 읽는다.
-- 게임 규칙(리롤 무료 2회 뒤 다이아 1·리롤 후보·음양 전환 무료·확정)은 팔자키우기 rules.lua 그대로다.
-- 픽셀풍(2026-12-29 사용자 결정): 부품은 tools/art/board_pixel.py가 한 칸 = 화면 2px로 줄인 myeongsik-pixel/을 쓴다.
-- 판 좌표(1584×801)로 작은 캔버스(K = .225칸/판px)에 그리고 그 캔버스를 2배 nearest로 화면에 올린다. 글자는 픽셀 글꼴(Galmuri11·Neo둥근모).
local G = require("src.saju.ganji")
local R = require("src.game.rules")
local L = require("src.view.boardlayout")
local Art = require("src.view.art")
local Sfx = require("src.view.sfx")
local lg = love.graphics
local floor, min, max, sin, cos, abs, pi = math.floor, math.min, math.max, math.sin, math.cos, math.abs, math.pi

local B = {}
local ui                                          -- view.lua의 그리기 도움 함수(B.init로 받는다)
local T, C, P = L.tune, L.color, L.pixel
local PIX = "ui/myeongsik-pixel/"
local ELEMENT_NAME = { "wood", "fire", "earth", "metal", "water" }
local ANIMAL_NAME = { "rat", "ox", "tiger", "rabbit", "dragon", "snake", "horse", "goat", "monkey", "rooster", "dog", "pig" }
local COMBOS = { "삼합 목", "삼합 화", "삼합 금", "삼합 수", "방합 봄", "방합 여름", "방합 가을", "방합 겨울" }
local TIER_TEXT = { [2] = { "×2", "성체" }, [3] = { "×3", "왕" }, [4] = { "×4", "영수" } }
local TIER_COLOR = { [2] = C.tierAdult, [3] = C.tierKing, [4] = C.tierSpirit }
local GOLD, RED = { .97, .77, .34 }, { .9, .33, .3 }

-- 판 배율과 자리: 판(801)과 밑 리롤 비용 줄(틈 25 + 203)을 한 덩어리로 화면 세로 가운데에
local S, K = .45, .225                            -- 화면 배율, 캔버스 배율(한 칸 = 화면 2px)
local BW, BH = L.board.w, L.board.h
local COST_GAP, COST_H = 25, 203
local CW, CH = floor(BW * K + .5), floor((BH + COST_GAP + COST_H) * K + .5)   -- 캔버스 356×232칸
local OX, OY = 360 - CW, 2 * floor((640 - CH) / 2)                           -- 짝수 자리(2px 격자)
local canvas
local function sx(x) return OX + x * S end
local function sy(y) return OY + y * S end

-- 그림 이름 표(매 프레임 문자열을 만들지 않게 미리)
local TILE, STEM_G, BRANCH_G, ANIMAL = {}, {}, {}, {}          -- TILE[오행][양 1·음 2][천간 1·지지 2]
for e = 1, 5 do
  TILE[e] = {}
  for k, p in ipairs({ "yang", "yin" }) do TILE[e][k] = { PIX .. "tile-" .. ELEMENT_NAME[e] .. "-" .. p .. "-top", PIX .. "tile-" .. ELEMENT_NAME[e] .. "-" .. p .. "-bottom" } end
end
for v = 0, 9 do STEM_G[v + 1] = ("%sstem-%02d"):format(PIX, v) end
for v = 0, 11 do BRANCH_G[v + 1], ANIMAL[v + 1] = ("%sbranch-%02d"):format(PIX, v), PIX .. "animal-" .. ANIMAL_NAME[v + 1] end
local GLOW_IMG = { PIX .. "tile-glow-top", PIX .. "tile-glow-bottom" }

-- ── 판 위 자리 계산(한 번만) ──
local PILL, TOP, BOTTOM, RES, TIER, COLUMN = {}, {}, {}, {}, {}, {}
local function tuned(r, t)                        -- 가운데 기준 scale배 + x·y 옮김
  local k = t.scale or 1
  local w, h = r[3] * k, r[4] * k
  return { r[1] + r[3] / 2 - w / 2 + (t.x or 0), r[2] + r[4] / 2 - h / 2 + (t.y or 0), w, h }
end
do
  local start = T.pillTop + L.pillars[1].pill[4] + T.pillToTile
  local stop = T.buttonTop - T.badgeToButton - L.pillars[1].tier[4] + T.tierOverlap
  local total = stop - start - T.tileGap
  local hTop = floor(total * 178 / (178 + 188) + .5)
  local bw, bh = L.right.stems[3], L.right.stems[4]
  for i, p in ipairs(L.pillars) do
    PILL[i] = tuned({ p.pill[1], T.pillTop, p.pill[3], p.pill[4] }, { x = T.pill.x, y = T.pill.y, scale = P.pillScale })
    TOP[i] = { p.top[1], start, p.top[3], hTop }
    BOTTOM[i] = { p.bottom[1], start + hTop + T.tileGap, p.bottom[3], total - hTop }
    local mid = (TOP[i][2] + TOP[i][4] + BOTTOM[i][2]) / 2
    RES[i] = tuned({ p.resonance[1], mid - 49 / 2, 152, 49 }, { x = T.resonance.x, y = T.resonance.y, scale = P.badgeScale })
    TIER[i] = tuned({ p.tier[1], BOTTOM[i][2] + BOTTOM[i][4] - T.tierOverlap, 175, 49 }, { x = T.tier.x, y = T.tier.y, scale = P.badgeScale })
    COLUMN[i] = tuned({ BOTTOM[i][1] + BOTTOM[i][3] / 2 - bw / 2, T.buttonTop, bw, bh }, T.columnButton)
  end
  local function right(r, cy, t) return tuned({ r[1], cy - r[4] / 2, r[3], r[4] }, t) end
  B.ALL = right(L.right.all, T.pillTop + 55 / 2, T.rerollAll)
  B.STEMS = right(L.right.stems, TOP[1][2] + TOP[1][4] / 2, T.rerollStems)
  B.BRANCHES = right(L.right.branches, BOTTOM[1][2] + BOTTOM[1][4] / 2, T.rerollBranches)
end
local COST_BOX = { (BW - 532) / 2, BH + COST_GAP + (COST_H - 165) / 2, 532, 165 }

-- ── 글꼴: 픽셀 글꼴을 제 크기(캔버스 칸)로. small = Galmuri11 12칸, big = Neo둥근모 16칸 ──
local small, big
local function ptext(s, x, y, w, h, f, c, a)       -- 판 좌표 (x, y, w, h) 가운데에 글자(칸에 맞춰 반올림). 그림자 1칸 먼저
  local tw, th = f:getWidth(s) / K, f:getHeight() / K
  local tx, ty = floor((x + (w - tw) / 2) * K + .5) / K, (floor((y + (h - th) / 2) * K + .5) - 1) / K   -- 글꼴 아래 여백만큼 1칸 위로
  lg.setFont(f)
  lg.setColor(C.letterShadow[1], C.letterShadow[2], C.letterShadow[3], C.letterShadow[4] * (a or 1))
  lg.print(s, tx, ty + 1 / K, 0, 1 / K)
  lg.setColor(c[1], c[2], c[3], a or 1)
  lg.print(s, tx, ty, 0, 1 / K)
end

-- ── 그림 그리기 도움 ──
local function img(name) return Art.get(name).img end
local function fill(name, r, a, c)                -- 사각형에 꽉 채워 늘림
  local im = img(name)
  local iw, ih = im:getDimensions()
  if c then lg.setColor(c[1], c[2], c[3], a or 1) else lg.setColor(1, 1, 1, a or 1) end
  lg.draw(im, r[1], r[2], 0, r[3] / iw, r[4] / ih)
end
local function fit(name, cx, cy, w, h, a, kx)     -- 비율을 지켜 (w, h) 안 가운데에. kx = 가로만 더 줄이기(뒤집기)
  local im = img(name)
  local iw, ih = im:getDimensions()
  local k = min(w / iw, h / ih)
  lg.setColor(1, 1, 1, a or 1)
  lg.draw(im, cx, cy, 0, k * (kx or 1), k, iw / 2, ih / 2)
end
-- 글자 그림(256px 캔버스, 본체 약 204px): 자리 가운데 + 옮김에 size 크기로. 색을 곱한다
local function glyph(name, slot, item, k, c, a)
  local im = img(name)
  local iw, ih = im:getDimensions()
  local side = item.size * 256 / 204
  lg.setColor(c[1], c[2], c[3], a or 1)
  lg.draw(im, slot[1] + slot[3] / 2 + item.x * k, slot[2] + slot[4] / 2 + item.y, 0, side / iw * k, side / ih, iw / 2, ih / 2)
end

-- TileSlot: 원본 칸(orig) 기준 자리(slot)를 지금 칸(x, y, w, h)으로 옮긴다. 결과는 재사용 표 out에
local function place(out, slot, orig, x, y, w, h)
  local k, down = w / orig[3], (h - orig[4]) / 2
  out[1], out[2], out[3], out[4] = x + (slot[1] - orig[1]) * k, y + down + (slot[2] - orig[2]), slot[3] * k, slot[4]
  return out
end
local SLOT = { 0, 0, 0, 0 }

-- 칸 얼굴 하나: row 0 = 천간(v 0~9), 1 = 지지(v 0~11). 기둥 i의 원본 칸 기준으로 (x, y, w, h)에 그린다
local FACE = { 0, 0, 0, 0 }
-- 작은 글자(독음·오행 표식): 원본 자리 가운데 + 손질 옮김에 Galmuri11. 뒤집기로 좁아지면 가로를 같이 줄인다
local function word(s, slot, item, k, c, a)
  local f = small
  local tw, th = f:getWidth(s) / K * k, f:getHeight() / K
  local cx, cy = slot[1] + slot[3] / 2 + item.x * k, slot[2] + slot[4] / 2 + item.y
  lg.setFont(f)
  lg.setColor(C.letterShadow[1], C.letterShadow[2], C.letterShadow[3], C.letterShadow[4] * (a or 1))
  lg.print(s, cx - tw / 2, cy - th / 2 + 1 / K, 0, k / K, 1 / K)
  lg.setColor(c[1], c[2], c[3], a or 1)
  lg.print(s, cx - tw / 2, cy - th / 2, 0, k / K, 1 / K)
end
local function face(i, row, v, x, y, w, h, a)
  local p = L.pillars[i]
  local e = row == 0 and floor(v / 2) or G.branchElements[v + 1]
  local orig = row == 0 and p.top or p.bottom
  local k = w / orig[3]
  FACE[1], FACE[2], FACE[3], FACE[4] = x, y, w, h
  fill(TILE[e + 1][v % 2 + 1][row + 1], FACE, a)
  local ink = C.ink[e + 1]
  if row == 0 then
    glyph(STEM_G[v + 1], place(SLOT, p.stemText, orig, x, y, w, h), P.stemHanja, k, ink, a)
    word(G.stemNames[v + 1], place(SLOT, p.stemNameText, orig, x, y, w, h), P.stemName, k, ink, a)
    word(G.elementHanja[e + 1], place(SLOT, p.elementTopText, orig, x, y, w, h), T.elementMark, k, ink, a)
  else
    glyph(BRANCH_G[v + 1], place(SLOT, p.branchText, orig, x, y, w, h), P.branchHanja, k, ink, a)
    word(G.branchNames[v + 1], place(SLOT, p.nameText, orig, x, y, w, h), P.branchName, k, ink, a)
    word(G.elementHanja[e + 1], place(SLOT, p.elementBottomText, orig, x, y, w, h), T.elementMark, k, ink, a)
    local s, t = place(SLOT, p.animal, orig, x, y, w, h), T.animal
    fit(ANIMAL[v + 1], s[1] + s[3] / 2 + t.x * k, s[2] + s[4] / 2 + t.y, s[3] / k * t.scale, s[4] * t.scale, a, k)
  end
end

-- ── 연출: 칸 8개(기둥 4 × 행 2)마다 { 종류, 시작 시각, 옛 간지 } ──
local now = 0
local fx = {}
for k = 1, 8 do fx[k] = { kind = nil, start = 0, old = 0, began = false } end
local DUR = { swipe = L.fx.swipe, rise = L.fx.swipe, swap = L.fx.swap, flip = L.fx.flip }
local function cellOf(i, row) return (i - 1) * 2 + row + 1 end
local function progress(f) return (now - f.start) / DUR[f.kind] end
local function active(f) return f.kind ~= nil and progress(f) < 1 end
local function setFx(i, row, kind, delay, old)
  local f = fx[cellOf(i, row)]
  f.kind, f.start, f.old, f.began = kind, now + delay, old, false
end
-- 규칙이 바꾼 뒤 main.lua가 부른다. what: "cell"·"row"·"column"·"all"·"flip", old = 바꾸기 전 hand 복사본
function B.startFx(what, i, row, old)
  if what == "cell" then setFx(i, row, "swap", 0, old[i])
  elseif what == "row" then for k = 1, 4 do setFx(k, row, "swipe", 0, old[k]) end
  elseif what == "column" then setFx(i, 0, "rise", 0, old[i]); setFx(i, 1, "rise", 0, old[i])
  elseif what == "all" then
    for k = 1, 4 do for r = 0, 1 do setFx(k, r, "swap", (4 - k) * .06 + r * .03, old[k]) end end
  elseif what == "flip" then setFx(i, 0, "flip", 0, old[i]); setFx(i, 1, "flip", .05, old[i]) end
end
function B.busy() for k = 1, 8 do if active(fx[k]) then return true end end return false end
local function pillarBusy(i) return active(fx[cellOf(i, 0)]) or active(fx[cellOf(i, 1)]) end

function B.update(g, dt, open)
  now = now + dt
  local tick, land = false, false
  for k = 1, 8 do
    local f = fx[k]
    if f.kind then
      local p = progress(f)
      if p >= 0 and not f.began then f.began, tick = true, true end
      if p >= 1 then f.kind, land = nil, true end
    end
  end
  if land then Sfx.play("land") elseif tick then Sfx.play("tick") end
end

-- 판 안만 보이게 자르기(지금 변환을 거친 화면 좌표로)
local function clipBoard()
  local ax, ay = lg.transformPoint(0, 0)
  local bx, by = lg.transformPoint(BW, BH)
  lg.setScissor(floor(ax), floor(ay), floor(bx - ax + .5), floor(by - ay + .5))
end
local function value(row, c) return row == 0 and c % 10 or c % 12 end

-- 칸 하나를 연출과 함께 그린다
local function tile(i, row, c, r, a)
  local f = fx[cellOf(i, row)]
  local x, y, w, h = r[1], r[2], r[3], r[4]
  local new = value(row, c)
  if not active(f) then face(i, row, new, x, y, w, h, a); return end
  local p = progress(f)
  local old = value(row, f.old)
  if p < 0 then face(i, row, old, x, y, w, h, a); return end
  local e = 1 - (1 - p) ^ 3
  if f.kind == "swipe" or f.kind == "rise" then
    clipBoard()
    if f.kind == "swipe" then
      face(i, row, old, x - BW * e, y, w, h, a)
      local nx = x + BW * (1 - e)
      face(i, row, new, nx, y, w, h, a)
      lg.setColor(1, .95, .8, .55 * (1 - p)); lg.rectangle("fill", nx - 6, y, 12, h)
      lg.setColor(1, .9, .6, .18 * (1 - p)); lg.rectangle("fill", nx, y, 40, h)
    else
      face(i, row, old, x, y - BH * e, w, h, a)
      local ny = y + BH * (1 - e)
      face(i, row, new, x, ny, w, h, a)
      lg.setColor(1, .95, .8, .55 * (1 - p)); lg.rectangle("fill", x, ny - 5, w, 10)
      lg.setColor(1, .9, .6, .18 * (1 - p)); lg.rectangle("fill", x, ny, w, 34)
    end
    lg.setScissor()
  elseif f.kind == "swap" then                    -- 휘어 들어오기: 옛 칸은 왼쪽 위로 휘어 나가고 새 칸이 오른쪽 위에서 휘어 든다
    local Rr, tilt = L.fx.swapRadius, L.fx.swapTilt * pi / 180
    local cx, cy = x + w / 2, y + h / 2
    local go = min(1, max(0, p / .7)); go = go * go
    if go < 1 then
      local phi = go * pi / 2
      lg.push(); lg.translate(cx - Rr + Rr * cos(phi), cy - Rr * sin(phi)); lg.rotate(-tilt * go)
      face(i, row, old, -w / 2, -h / 2, w, h, (a or 1) * (1 - go)); lg.pop()
    end
    if p >= .12 then
      local b = min(1, max(0, (p - .12) / .88))
      local s = 1 - (1 - b) ^ 3
      local th = pi / 2 * (1 + s)
      lg.push(); lg.translate(cx + Rr + Rr * cos(th), cy - Rr * sin(th)); lg.rotate(tilt * (1 - s))
      face(i, row, new, -w / 2, -h / 2, w, h, (a or 1) * min(1, b * 3))
      if b > .8 then lg.setColor(1, .92, .7, (1 - b) * 5); lg.setLineWidth(3); lg.rectangle("line", -w / 2, -h / 2, w, h, 9) end
      lg.pop()
    end
  else                                            -- 뒤집기: 세로축으로 가로만 줄였다 편다
    local k = max(.02, abs(cos(p * pi)))
    local nw = w * k
    local nx = x + (w - nw) / 2
    face(i, row, p < .5 and old or new, nx, y, nw, h, a)
    lg.setColor(0, 0, 0, .45 * (1 - k)); lg.rectangle("fill", nx, y, nw, h, 9)
    lg.setColor(1, 1, 1, .22 * sin(p * pi))
    local bx = nx - 30 + (nw + 60) * p
    local l, rr = max(nx, bx), min(nx + nw, bx + 30)
    if rr > l then lg.rectangle("fill", l, y, rr - l, h) end
  end
end

local GLOW = { 0, 0, 0, 0 }
local function glow(r, pad, c, a)
  GLOW[1], GLOW[2], GLOW[3], GLOW[4] = r[1] - pad, r[2] - pad, r[3] + pad * 2, r[4] + pad * 2
  fill(GLOW_IMG[r[4] > TOP[1][4] and 2 or 1], GLOW, a, c)   -- 지지 칸(더 높음)은 지지용 빛
end
-- 누르는 자리(판 좌표 r을 화면으로, grow = 화면 px로 넓히기, shrink = 판 px로 줄이기)
local function hit(id, arg, r, grow, shrink)
  local d = shrink or 0
  return ui.button(id, arg, sx(r[1] + d) - grow, sy(r[2] + d) - grow, (r[3] - 2 * d) * S + 2 * grow, (r[4] - 2 * d) * S + 2 * grow)
end

-- 나무 단추(비율을 지켜 맞춤) + 아이콘. icon: "reroll"·"swap"·"column"(↓↑, swap을 돌려 반쪽씩)
local quadTop, quadBottom
local ICON_RECT = { 0, 0, 0, 0 }
local function woodButton(id, arg, r, icon, ok)
  local held = ok and hit(id, arg, r, 12)
  local k, a = held and .92 or 1, ok and 1 or .45
  local cx, cy = r[1] + r[3] / 2, r[2] + r[4] / 2
  local scale = r[3] / L.right.stems[3]
  lg.push(); lg.translate(cx, cy); lg.scale(k); lg.translate(-cx, -cy)
  fit(PIX .. "button-wood-square", cx, cy, r[3], r[4], a)
  lg.setColor(1, 1, 1, a)
  if icon == "column" then
    local gw, gh = L.icon.swap[1] * scale, L.icon.swap[2] * scale
    local gx, gy = cx - gw / 2, cy - gh / 2
    local im = img(PIX .. "icon-swap")
    local iw, ih = im:getDimensions()
    lg.push(); lg.translate(cx, cy); lg.rotate(pi / 2); lg.translate(-cx, -cy)    -- 90° 시계 방향
    lg.draw(im, quadTop, gx + gw * .025, gy - 1.5 * scale, 0, gw * .95 / iw, gh / ih)
    lg.draw(im, quadBottom, gx + gw * .025, cy + 1.5 * scale, 0, gw * .95 / iw, gh / ih)
    lg.pop()
  else
    local size = L.icon[icon]
    ICON_RECT[1], ICON_RECT[2], ICON_RECT[3], ICON_RECT[4] = cx - size[1] * scale / 2, cy - size[2] * scale / 2, size[1] * scale, size[2] * scale
    fill(PIX .. (icon == "reroll" and "icon-reroll" or "icon-swap"), ICON_RECT, a)
  end
  lg.pop()
end

-- 음양 알약: 양 = "양 ☯", 음 = "☯ 음". 누르면 음양 전환(비용 없음)
local PILL_WORD = { 0, 0, 0, 0 }
local function pill(i, c, ok)
  local r = PILL[i]
  local held = ok and hit("flip", i, r, 12)
  local yang = G.isYang(c)
  local a = ok and 1 or .45
  fill(PIX .. (yang and "pill-yang" or "pill-yin"), r, a)
  local cx, cy, w = r[1] + r[3] / 2, r[2] + r[4] / 2, r[3]
  local ww = w * .36
  PILL_WORD[1], PILL_WORD[2], PILL_WORD[3], PILL_WORD[4] = cx + (yang and -.32 or .32) * w / 2 - ww / 2, r[2] - 1, ww, r[4]
  ptext(yang and "양" or "음", PILL_WORD[1], PILL_WORD[2] + T.pillWord.y, PILL_WORD[3], PILL_WORD[4], small, C.letter, a)
  local side = r[4] * .74 * T.pillMark.scale
  fit(PIX .. "icon-taegeuk", cx + (yang and .36 or -.36) * w / 2 + T.pillMark.x, cy + T.pillMark.y, side, side, a)
  if held then lg.setColor(C.gold[1], C.gold[2], C.gold[3], 1); lg.setLineWidth(4); lg.rectangle("line", r[1] - 2, r[2] - 2, r[3] + 4, r[4] + 4, r[4] / 2) end
end

-- 등급 딱지: 바탕 그림에 등급 색을 곱하고, "×n"과 등급 이름을 따로 재서 사이를 글자 크기 .34배 띄운다
local function tierBadge(r, n, c)
  fill(PIX .. "badge-tier", r, 1, c)
  local f = small
  local t = TIER_TEXT[n]
  local w1, w2, gap = f:getWidth(t[1]) / K, f:getWidth(t[2]) / K, T.tier.size * .34
  local x = r[1] + (r[3] - w1 - w2 - gap) / 2
  ptext(t[1], x, r[2], w1, r[4], f, c)
  ptext(t[2], x + w1 + gap, r[2], w2, r[4], f, c)
end
local function inGroup(c, t) local b = c % 12; return c >= 0 and (b == t[1] or b == t[2] or b == t[3]) end
local COMBO_RECT = { 0, 0, 0, 0 }

function B.draw(g)
  ui.button("pillars", nil, 0, 0, 720, 1280)      -- 판 밖을 누르면 닫는다
  ui.button("veil", nil, sx(40), sy(20), (BW - 80) * S, (BH + COST_GAP + COST_H - 20) * S)
  -- 리롤을 다 써도 판을 흐리게 하지 않는다(2026-12-29 사용자 결정). 다이아가 모자라면 누를 때 알린다(main.lua)
  local ok, canFlip = true, true
  local counts = G.resonanceCounts(g.hand)
  lg.push("all"); lg.setCanvas(canvas); lg.clear(0, 0, 0, 0); lg.origin(); lg.scale(K)
  lg.setLineStyle("rough")
  fill(PIX .. "board", { 0, 0, BW, BH })
  -- 칸(누르는 자리를 먼저 깔아 알약·단추가 겹치는 곳에서 이긴다). 칸을 누르면 그 칸 하나만 리롤
  local ta = 1
  for i = 1, 4 do
    local c = g.hand[i]
    if c >= 0 then
      local h0 = ok and hit("rerollCell", i * 10, TOP[i], 0, 6)
      local h1 = ok and hit("rerollCell", i * 10 + 1, BOTTOM[i], 0, 6)
      tile(i, 0, c, TOP[i], ta); tile(i, 1, c, BOTTOM[i], ta)
      if not pillarBusy(i) then
        if G.resonates(c) then glow(TOP[i], L.glowPad); glow(BOTTOM[i], L.glowPad)
        else
          if h0 then glow(TOP[i], L.glowPad) end
          if h1 then glow(BOTTOM[i], L.glowPad) end
        end
      end
    end
  end
  -- 삼합·방합: 세 기둥 중 공명이 하나라도 있으면 지지 칸에 청록 빛(숨 쉬듯), 가운데 기둥에 조합 딱지
  local combo, comboMid = g.bonus and g.bonus.combo or -1, nil
  if combo >= 0 then
    local group = combo < 4 and G.trios[combo + 1] or G.seasons[combo - 3]
    local n, any, quiet = 0, false, true
    for i = 1, 4 do
      local c = g.hand[i]
      if inGroup(c, group) then
        n = n + 1
        if G.resonates(c) then any = true end
        if pillarBusy(i) then quiet = false end
      end
    end
    if any and quiet then
      local breath, k = .65 + .35 * sin(now * 3.2), 0
      for i = 1, 4 do
        if inGroup(g.hand[i], group) then
          glow(BOTTOM[i], L.glowPad * 1.6, C.divine, breath)
          k = k + 1
          if k == floor((n + 1) / 2) then comboMid = i end
        end
      end
    end
  end
  -- 공명·등급·조합 딱지(그 기둥이 연출 중이면 그리지 않는다)
  for i = 1, 4 do
    local c = g.hand[i]
    if c >= 0 and not pillarBusy(i) then
      local up = 0
      if G.resonates(c) then
        local r = RES[i]
        fill(PIX .. "badge-resonance", r)
        ptext("★ 공명", r[1], r[2], r[3], r[4], small, C.resonance)
        local n = min(counts[c % 12 + 1], 4)
        if n >= 2 then tierBadge(TIER[i], n, TIER_COLOR[n]); up = TIER[i][4] + 4 end
      end
      if comboMid == i then
        local r = TIER[i]
        COMBO_RECT[1], COMBO_RECT[2], COMBO_RECT[3], COMBO_RECT[4] = r[1], r[2] - up, r[3], r[4]
        fill(PIX .. "badge-tier", COMBO_RECT, 1, C.divine)
        ptext(COMBOS[combo + 1], r[1], r[2] - up, r[3], r[4], small, C.divine)
      end
    end
  end
  -- 알약·단추
  for i = 1, 4 do
    local c = g.hand[i]
    if c >= 0 then pill(i, c, canFlip) end
    woodButton("reroll", i, COLUMN[i], "column", ok)
  end
  woodButton("rerollAll", nil, B.ALL, "reroll", ok)
  woodButton("rerollRow", 0, B.STEMS, "swap", ok)
  woodButton("rerollRow", 1, B.BRANCHES, "swap", ok)
  -- 리롤 비용 칸(판 바로 밑)
  local r = COST_BOX
  lg.setColor(0, 0, 0, .28); lg.rectangle("fill", r[1], r[2], r[3], r[4], 38)
  lg.setColor(201 / 255, 158 / 255, 82 / 255, .35); lg.setLineWidth(1 / K); lg.rectangle("line", r[1], r[2], r[3], r[4], 38)
  ptext("리롤 비용", r[1], r[2] + 16, r[3], 51, small, C.muted)
  local vy, vh = r[2] + 66, r[4] - 76
  local free = R.rollCost(g) == 0                 -- 무료가 남으면 "무료 n", 다 쓰면 다이아 + 1
  if free then ptext(ui.memo("free", g.freeRolls, B.freeText), r[1], vy, r[3], vh, big, C.free)
  else ptext(ui.memo("cost", R.ROLL_COST, tostring), r[1] + 50, vy, r[3], vh, big, g.luck >= R.ROLL_COST and C.paid or C.warn) end
  -- 확정 단추: 누르면 지금 명식을 쓰고 닫는다(확정 없이 판 밖을 누르면 되돌린다)
  local q = L.confirm
  local cr = q.rect
  local down = hit("confirm", nil, cr, 12) and q.depth or 0
  local c1, c2, c3 = C.lacquerEdge, C.lacquer, C.paper
  lg.setColor(c1[1], c1[2], c1[3]); lg.rectangle("fill", cr[1], cr[2] + q.depth, cr[3], cr[4] - q.depth, q.radius)   -- 아래 두께
  lg.rectangle("fill", cr[1], cr[2] + down, cr[3], cr[4] - q.depth, q.radius)
  lg.setColor(c2[1], c2[2], c2[3]); lg.rectangle("fill", cr[1] + q.edge, cr[2] + down + q.edge, cr[3] - 2 * q.edge, cr[4] - q.depth - 2 * q.edge, q.radius - q.edge)
  lg.setColor(1, 1, 1, .12); lg.rectangle("fill", cr[1] + q.edge * 3, cr[2] + down + q.edge * 2, cr[3] - q.edge * 6, 10, 5)                  -- 위쪽 윤
  ptext("확정", cr[1], cr[2] + down, cr[3], cr[4] - q.depth, big, c3)
  lg.pop()                                         -- 캔버스·변환을 되돌리고 2배로 올린다
  lg.setColor(1, 1, 1); lg.draw(canvas, OX, OY, 0, 2, 2)
  if not free then ui.diamond(sx(r[1] + r[3] / 2 - 50), sy(vy + vh / 2)) end
  -- 명식 효과(팔자키우기 정보): 오행 글자 수 · 합/충 · 전체 배율
  local b, by = g.bonus, floor(sy(BH + COST_GAP + COST_H)) + 12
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
function B.allText(v) return ("×%.2f"):format(v) end

function B.init(t)
  ui = t
  small = lg.newFont("assets/fonts/Galmuri11.ttf", 12, "mono"); small:setFilter("nearest", "nearest")
  big = lg.newFont("assets/fonts/neodgm.ttf", 16, "mono"); big:setFilter("nearest", "nearest")
  big:setFallbacks(small)
  canvas = lg.newCanvas(CW, CH); canvas:setFilter("nearest", "nearest")
  local names = { PIX .. "board", PIX .. "button-wood-square", PIX .. "icon-reroll", PIX .. "icon-swap", PIX .. "icon-taegeuk",
    PIX .. "pill-yang", PIX .. "pill-yin", PIX .. "badge-resonance", PIX .. "badge-tier", GLOW_IMG[1], GLOW_IMG[2] }
  for e = 1, 5 do for k = 1, 2 do names[#names + 1] = TILE[e][k][1]; names[#names + 1] = TILE[e][k][2] end end
  for v = 1, 10 do names[#names + 1] = STEM_G[v] end
  for v = 1, 12 do names[#names + 1] = BRANCH_G[v]; names[#names + 1] = ANIMAL[v] end
  for _, n in ipairs(names) do img(n):setFilter("nearest", "nearest") end   -- 픽셀 부품
  local iw, ih = img(PIX .. "icon-swap"):getDimensions()
  quadTop = lg.newQuad(0, 0, iw, ih / 2, iw, ih)
  quadBottom = lg.newQuad(0, ih / 2, iw, ih / 2, iw, ih)
end

return B
