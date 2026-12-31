-- 명식판 창: 천명록 Unity 최신 명식판과 같은 모양·자리·크기·글자·연출을 세로 화면(720×1280) 가운데에 그린다(2026-12-29).
-- 숫자(자리·손질값·색·연출 시간)는 모두 src/view/boardlayout.lua(판 그림 1584×801 픽셀)에서 읽는다.
-- 게임 규칙(리롤 무료 2회 뒤 다이아 1·리롤 후보·음양 전환 무료·확정)은 팔자키우기 rules.lua 그대로다.
-- 고화질(2026-12-31 사용자 결정): 픽셀풍으로 바꾸기 전 천명록 손그림 부품(ui/myeongsik·-reference·-glyphs·-hangul)과 jua 글꼴로 그린다.
-- 이 창만 픽셀이 아니다. 자리 단위는 칸(1칸 = 화면 2px = 판 그림 1/K px)이고, 작은 캔버스 없이 화면에 바로 부드럽게 그린다.
local G = require("src.saju.ganji")
local R = require("src.game.rules")
local L = require("src.view.boardlayout")
local Art = require("src.view.art")
local PK = require("src.view.pixelkit")
local Sfx = require("src.view.sfx")
local lg = love.graphics
local floor, min, max, sin, cos, abs, pi = math.floor, math.min, math.max, math.sin, math.cos, math.abs, math.pi

local B = {}
local ui                                          -- view.lua의 그리기 도움 함수(B.init로 받는다)
local T, C = L.tune, L.color
local DIR, REF, GLY, HAN = "ui/myeongsik/", "ui/myeongsik-reference/", "ui/myeongsik-glyphs/", "ui/myeongsik-hangul/"
local function rgb(r, g, b, a) return { r / 255, g / 255, b / 255, (a or 255) / 255 } end
local ELEMENT_NAME = { "wood", "fire", "earth", "metal", "water" }
local ANIMAL_NAME = { "rat", "ox", "tiger", "rabbit", "dragon", "snake", "horse", "goat", "monkey", "rooster", "dog", "pig" }
-- 같은 동물 공명 1·2·3·4개 딱지: 기둥마다 조각 ×2·×4·×8·×16(2026-12-30 사용자 결정)
local TIER_TEXT = {}                              -- "×2"·"×4"·"×8"·"×16"(R.TIMES)
for n = 1, 4 do TIER_TEXT[n] = "×" .. R.TIMES[n] end
local GOLD, RED = { .97, .77, .34 }, { .9, .33, .3 }

-- 판 배율과 자리: 판(801)과 밑 리롤 비용 줄(틈 25 + 203)을 한 덩어리로 화면 세로 가운데에
local K = .225                                    -- 판 그림 1px = .225칸(한 칸 = 화면 2px)
local BW, BH = L.board.w, L.board.h
local COST_GAP, COST_H = 25, 203
local CW, CH = floor(BW * K + .5), floor((BH + COST_GAP + COST_H) * K + .5)   -- 판 + 비용 줄 356×232칸
local OX, OY = 360 - CW, 2 * floor((640 - CH) / 2)                           -- 짝수 자리(2px 격자)

-- 그림 이름 표(매 프레임 문자열을 만들지 않게 미리)
local TILE, STEM_G, STEM_H, BRANCH_G, BRANCH_H, ELEMENT_G, ANIMAL = {}, {}, {}, {}, {}, {}, {}
for e = 1, 5 do TILE[e] = { REF .. "tile-" .. ELEMENT_NAME[e] .. "-yang", REF .. "tile-" .. ELEMENT_NAME[e] .. "-yin" }; ELEMENT_G[e] = GLY .. "element-" .. (e - 1) end
for v = 0, 9 do STEM_G[v + 1], STEM_H[v + 1] = ("%sstem-%02d"):format(GLY, v), ("%sstem-%02d"):format(HAN, v) end
for v = 0, 11 do
  BRANCH_G[v + 1], BRANCH_H[v + 1] = ("%sbranch-%02d"):format(GLY, v), ("%sbranch-%02d"):format(HAN, v)
  ANIMAL[v + 1] = DIR .. "animal-" .. ANIMAL_NAME[v + 1]
end
-- 설명서의 작은 칸 색(오행 × 양·음): 천명록 칸 그림의 가운데 색
local FACE_COLOR = {
  { rgb(53, 120, 64), rgb(39, 77, 66) }, { rgb(150, 70, 55), rgb(88, 48, 47) }, { rgb(95, 102, 111), rgb(59, 68, 78) },
  { rgb(139, 102, 50), rgb(80, 65, 42) }, { rgb(48, 97, 146), rgb(32, 65, 96) },
}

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
    PILL[i] = tuned({ p.pill[1], T.pillTop, p.pill[3], p.pill[4] }, T.pill)
    TOP[i] = { p.top[1], start, p.top[3], hTop }
    BOTTOM[i] = { p.bottom[1], start + hTop + T.tileGap, p.bottom[3], total - hTop }
    local mid = (TOP[i][2] + TOP[i][4] + BOTTOM[i][2]) / 2
    RES[i] = tuned({ p.resonance[1], mid - 49 / 2, 152, 49 }, T.resonance)
    TIER[i] = tuned({ p.tier[1], BOTTOM[i][2] + BOTTOM[i][4] - T.tierOverlap, 175, 49 }, T.tier)
    COLUMN[i] = tuned({ BOTTOM[i][1] + BOTTOM[i][3] / 2 - bw / 2, T.buttonTop, bw, bh }, T.columnButton)
  end
  local function right(r, cy, t) return tuned({ r[1], cy - r[4] / 2, r[3], r[4] }, t) end
  B.ALL = right(L.right.all, T.pillTop + 55 / 2, T.rerollAll)
  B.STEMS = right(L.right.stems, TOP[1][2] + TOP[1][4] / 2, T.rerollStems)
  B.BRANCHES = right(L.right.branches, BOTTOM[1][2] + BOTTOM[1][4] / 2, T.rerollBranches)
end
local COST_BOX = { (BW - 532) / 2, BH + COST_GAP + (COST_H - 165) / 2, 532, 165 }

-- ── 칸 좌표: 판 그림 좌표를 칸으로 바꿔 둔다 ──
local function cell(v) return v * K end
local function cellRect(r) local x, y = cell(r[1]), cell(r[2]); return { x, y, cell(r[1] + r[3]) - x, cell(r[2] + r[4]) - y } end
local BWC, BHC = cell(BW), cell(BH)
local cTOP, cBOTTOM, cPILL, cRES, cTIER, cCOLUMN = {}, {}, {}, {}, {}, {}
for i = 1, 4 do
  cTOP[i], cBOTTOM[i], cPILL[i] = cellRect(TOP[i]), cellRect(BOTTOM[i]), cellRect(PILL[i])
  cRES[i], cTIER[i], cCOLUMN[i] = cellRect(RES[i]), cellRect(TIER[i]), cellRect(COLUMN[i])
end
local cALL, cSTEMS, cBRANCHES, cCOST, cCONFIRM = cellRect(B.ALL), cellRect(B.STEMS), cellRect(B.BRANCHES), cellRect(COST_BOX), cellRect(L.confirm.rect)
do -- 리롤 비용 칸과 확정 단추는 같은 크기(108×40칸)로 판 가운데 줄에서 좌우 대칭(사이 16칸)
  local w, h, gap = 108, 40, 16
  local y = cCOST[2] + floor((cCOST[4] - h) / 2)
  local mid = floor(BWC / 2)
  cCOST[1], cCOST[2], cCOST[3], cCOST[4] = mid - gap / 2 - w, y, w, h
  cCONFIRM[1], cCONFIRM[2], cCONFIRM[3], cCONFIRM[4] = mid + gap / 2, y, w, h
end
-- ── 글꼴(jua): small 12칸·big 16칸, 2배짜리도 따로 만든다. 화면 크기의 두 배로 만들어 줄여 그려서 큰 화면에서도 또렷하다 ──
local small, big
local function font(size)
  local f = lg.newFont("assets/fonts/jua-board.ttf", size * 4)
  f:setFilter("linear", "linear")
  return f
end
local function width(s, f, scale) return f[scale or 1]:getWidth(s) / 4 end
local function text(s, cx, cy, f, scale, kx, c, a)   -- (cx, cy) 가운데에(칸 단위). 그림자 먼저
  local ft, k = f[scale or 1], .25 * (kx or 1)
  local x, y = cx - ft:getWidth(s) * k / 2, cy - ft:getHeight() / 8 + ft:getHeight() * .02      -- jua는 글자가 줄 위쪽에 붙어 있어 조금 내린다
  lg.setFont(ft)
  lg.setColor(C.letterShadow[1], C.letterShadow[2], C.letterShadow[3], .6 * (a or 1))
  lg.print(s, x, y + .8, 0, k, .25)
  lg.setColor(c[1], c[2], c[3], a or 1)
  lg.print(s, x, y, 0, k, .25)
end

-- ── 그림: 손그림이라 linear + 밉맵(줄여도 지글거리지 않게). 한 번만 불러온다 ──
local images = {}
local function img(name)
  local im = images[name]
  if not im then
    im = lg.newImage("assets/art/" .. name .. ".png", { mipmaps = true })
    im:setFilter("linear", "linear"); im:setMipmapFilter("linear", .5)
    images[name] = im
  end
  return im
end
local function fill(name, x, y, w, h, a, c)      -- 사각형에 꽉 채워 늘림
  local im = img(name)
  if c then lg.setColor(c[1], c[2], c[3], a or 1) else lg.setColor(1, 1, 1, a or 1) end
  lg.draw(im, x, y, 0, w / im:getWidth(), h / im:getHeight())
end
local function fit(name, cx, cy, w, h, a, kx)    -- 비율을 지켜 (w, h) 안 가운데에. kx = 가로만 더 줄이기(뒤집기)
  local im = img(name)
  local iw, ih = im:getDimensions()
  local k = min(w / iw, h / ih)
  lg.setColor(1, 1, 1, a or 1)
  lg.draw(im, cx, cy, 0, k * (kx or 1), k, iw / 2, ih / 2)
end
-- 모서리 둥근 면. 가장자리는 부드러운 선을 한 번 더 그어 매끈하게
local function round(c, x, y, w, h, r, a)
  a = (a or 1) * (c[4] or 1)
  lg.setColor(c[1], c[2], c[3], a); lg.rectangle("fill", x, y, w, h, r)
  if a >= 1 then lg.setLineWidth(.5); lg.rectangle("line", x, y, w, h, r) end
end
local function outline(c, x, y, w, h, r, t, a) lg.setColor(c[1], c[2], c[3], a or 1); lg.setLineWidth(t); lg.rectangle("line", x, y, w, h, r) end
local NIGHT, BRASS = rgb(28, 22, 18), rgb(201, 158, 82)
local function plate(x, y, w, h, r) round(NIGHT, x, y, w, h, r, .92); outline(BRASS, x, y, w, h, r, .8, .8) end       -- 먹색 판 + 금빛 가는 테
-- 옻칠 단추(천명록 소환 단추): 아래 두께, 테, 면, 위쪽 윤. down = 눌려 내려간 칸 수
local function lacquer(x, y, w, h, down, c, edge)
  round(edge, x, y + 2.2, w, h - 2.2, 7.5); round(edge, x, y + down, w, h - 2.2, 7.5)
  round(c, x + 1.1, y + down + 1.1, w - 2.2, h - 4.4, 6.4)
  lg.setColor(1, 1, 1, .14); lg.rectangle("fill", x + 4, y + down + 2.4, w - 8, 2.2, 1.1)
end
local YELLOW, YELLOW_EDGE, BLACK = rgb(250, 204, 48), rgb(170, 120, 18), rgb(20, 16, 12)     -- 한번 더

-- 글자 그림(256px 캔버스, 본체 약 204px): 자리 가운데 + 옮김에 size 크기로. 색을 곱한다(판 그림 px 단위)
local function glyph(name, slot, item, k, c, a)
  local im = img(name)
  local iw, ih = im:getDimensions()
  local side = item.size * 256 / 204
  lg.setColor(c[1], c[2], c[3], a or 1)
  lg.draw(im, slot[1] + slot[3] / 2 + item.x * k, slot[2] + slot[4] / 2 + item.y, 0, side / iw * k, side / ih, iw / 2, ih / 2)
end
-- TileSlot: 원본 칸(orig) 기준 자리(slot)를 지금 칸(x, y, w, h)으로 옮긴다. 결과는 재사용 표에
local PLACE = { 0, 0, 0, 0 }
local function place(slot, orig, x, y, w, h)
  local k, down = w / orig[3], (h - orig[4]) / 2
  PLACE[1], PLACE[2], PLACE[3], PLACE[4] = x + (slot[1] - orig[1]) * k, y + down + (slot[2] - orig[2]), slot[3] * k, slot[4]
  return PLACE
end
-- 칸 얼굴 하나: row 0 = 천간(v 0~9), 1 = 지지(v 0~11). (x, y, w, h)는 칸 단위, w가 원래보다 좁으면 뒤집기 중
local function face(i, row, v, x, y, w, h, a)
  lg.push(); lg.scale(K)                           -- 안에서는 판 그림 px 단위
  x, y, w, h = x / K, y / K, w / K, h / K
  local p = L.pillars[i]
  local e = row == 0 and floor(v / 2) or G.branchElements[v + 1]
  local orig = row == 0 and p.top or p.bottom
  local k, ink = w / orig[3], C.ink[e + 1]
  fill(TILE[e + 1][v % 2 + 1], x, y, w, h, a)
  if row == 0 then
    glyph(STEM_G[v + 1], place(p.stemText, orig, x, y, w, h), T.stemHanja, k, ink, a)
    glyph(STEM_H[v + 1], place(p.stemNameText, orig, x, y, w, h), T.stemName, k, ink, a)
    glyph(ELEMENT_G[e + 1], place(p.elementTopText, orig, x, y, w, h), T.elementMark, k, ink, a)
  else
    glyph(BRANCH_G[v + 1], place(p.branchText, orig, x, y, w, h), T.branchHanja, k, ink, a)
    glyph(BRANCH_H[v + 1], place(p.nameText, orig, x, y, w, h), T.branchName, k, ink, a)
    glyph(ELEMENT_G[e + 1], place(p.elementBottomText, orig, x, y, w, h), T.elementMark, k, ink, a)
    local q, t = place(p.animal, orig, x, y, w, h), T.animal
    fit(ANIMAL[v + 1], q[1] + q[3] / 2 + t.x * k, q[2] + q[4] / 2 + t.y, q[3] / k * t.scale, q[4] * t.scale, a, k)
  end
  lg.pop()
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
    B.endBurst()                                 -- 판을 새로 열면 확정 연출을 지운다
    for k = 1, 4 do for r = 0, 1 do setFx(k, r, "swap", (4 - k) * .06 + r * .03, old[k]) end end
  elseif what == "flip" then setFx(i, 0, "flip", 0, old[i]); setFx(i, 1, "flip", .05, old[i]) end
end
-- ── 확정 연출(2026-12-30 사용자 요청): 왼쪽 기둥부터 하나씩 제자리에서 흔들리다 터지고, 기둥은 어두워지며
--    그 위에 초상화(테두리 색 = 등급) × 조각 수가 뜬다. 빠르게(네 기둥 1초 안쪽) ──
local burst = { got = nil, start = 0, played = 0 }
local GAP, SHAKE, POP = .16, .14, .12             -- 기둥 사이 · 흔들림 · 터져 나오는 시간(초)
local GRADE_FRAME = { rgb(238, 226, 196), C.tierAdult, C.tierKing, C.tierSpirit }   -- 새끼·성체·왕·영수
function B.burst(got) burst.got, burst.start, burst.played = got, now, 0 end   -- got.holy가 있으면 네 기둥이 꺼진 뒤 신수 하나가 크게 뜬다
function B.bursting() return burst.got ~= nil end
local HOLY_AT = GAP * 3 + SHAKE + .1              -- 신수가 뜨는 때
function B.burstDone() return burst.got ~= nil and now - burst.start >= (burst.got.holy and HOLY_AT or GAP * 3 + SHAKE) + POP end
function B.skipBurst() burst.start = now - 10 end
function B.endBurst() burst.got = nil end
local function burstAt(i) return burst.got and now - burst.start - (i - 1) * GAP or -1 end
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
  if burst.got then                               -- 기둥이 터질 때마다 소리(왕 이상은 진화 소리)
    for i = burst.played + 1, 4 do
      if burstAt(i) < SHAKE then break end
      burst.played = i
      local p = burst.got[i]
      if burst.got.holy and burst.got.holy.rest ~= i then Sfx.play("tick")
      elseif p and p.n > 0 then Sfx.play(p.grade >= 3 and "evolve" or p.grade == 2 and "level" or "chomp") end
    end
    if burst.got.holy and burst.played == 4 and now - burst.start >= HOLY_AT then
      burst.played = 5
      Sfx.play(burst.got.holy.grade >= 2 and "evolve" or "level")
    end
  end
end

-- 판 안만 보이게 자르기(지금 변환을 거친 화면 좌표로). unclip은 앞서 있던 자르기로 되돌린다
local cx0, cy0, cw0, ch0
local function clipBoard()
  cx0, cy0, cw0, ch0 = lg.getScissor()
  local ax, ay = lg.transformPoint(0, 0); local bx, by = lg.transformPoint(BWC, BHC)
  lg.intersectScissor(ax, ay, bx - ax, by - ay)
end
local function unclip() lg.setScissor(); if cx0 then lg.setScissor(cx0, cy0, cw0, ch0) end end
local function value(row, c) return row == 0 and c % 10 or c % 12 end

-- 칸 하나를 연출과 함께 그린다(칸 단위)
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
      face(i, row, old, x - BWC * e, y, w, h, a)
      local nx = x + BWC * (1 - e)
      face(i, row, new, nx, y, w, h, a)
      lg.setColor(1, .95, .8, .55 * (1 - p)); lg.rectangle("fill", nx - 1, y, 3, h)
      lg.setColor(1, .9, .6, .18 * (1 - p)); lg.rectangle("fill", nx, y, 9, h)
    else
      face(i, row, old, x, y - BHC * e, w, h, a)
      local ny = y + BHC * (1 - e)
      face(i, row, new, x, ny, w, h, a)
      lg.setColor(1, .95, .8, .55 * (1 - p)); lg.rectangle("fill", x, ny - 1, w, 2)
      lg.setColor(1, .9, .6, .18 * (1 - p)); lg.rectangle("fill", x, ny, w, 8)
    end
    unclip()
  elseif f.kind == "swap" then                    -- 휘어 들어오기: 옛 칸은 왼쪽 위로 휘어 나가고 새 칸이 오른쪽 위에서 휘어 든다
    local Rr, tilt = L.fx.swapRadius * K, L.fx.swapTilt * pi / 180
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
      if b > .8 then lg.setColor(1, .92, .7, (1 - b) * 5); lg.setLineWidth(.7); lg.rectangle("line", -w / 2, -h / 2, w, h, 2) end
      lg.pop()
    end
  else                                            -- 뒤집기: 세로축으로 가로만 줄였다 편다
    local k = max(.02, abs(cos(p * pi)))
    local nw = w * k
    local nx = x + (w - nw) / 2
    face(i, row, p < .5 and old or new, nx, y, nw, h, a)
    lg.setColor(0, 0, 0, .45 * (1 - k)); lg.rectangle("fill", nx, y, nw, h, min(2, nw / 2))
    lg.setColor(1, 1, 1, .22 * sin(p * pi))
    local bx = nx - 7 + (nw + 14) * p
    local l, rr = max(nx, bx), min(nx + nw, bx + 7)
    if rr > l then lg.rectangle("fill", l, y, rr - l, h) end
  end
end

local GLOW_PAD = L.glowPad * K
local function glow(r, gold, a)                   -- 칸 둘레 빛 테: 공명 = 금빛, 삼합·방합 = 청록(또렷하게 선을 하나 더)
  fill(REF .. "tile-glow", r[1] - GLOW_PAD, r[2] - GLOW_PAD, r[3] + GLOW_PAD * 2, r[4] + GLOW_PAD * 2, a, not gold and C.divine or nil)
  if not gold then outline(C.divine, r[1] + 1.2, r[2] + 1.2, r[3] - 2.4, r[4] - 2.4, 4, 1.6, a) end
end
-- 누르는 자리(칸 단위 r → 화면, grow = 화면 px로 넓히기, shrink = 칸 단위로 줄이기)
local function hit(id, arg, r, grow, shrink)
  local d = shrink or 0
  return ui.button(id, arg, OX + (r[1] + d) * 2 - grow, OY + (r[2] + d) * 2 - grow, (r[3] - 2 * d) * 2 + 2 * grow, (r[4] - 2 * d) * 2 + 2 * grow)
end

-- 나무 단추(비율을 지켜 맞춤) + 아이콘. icon: "reroll"·"swap"·"column"(↓↑, swap을 돌려 반쪽씩). 누르면 살짝 작아진다
local quadTop, quadBottom
local function woodButton(id, arg, r, icon)
  local down = hit(id, arg, r, 12) and .92 or 1
  local cx, cy = r[1] + r[3] / 2, r[2] + r[4] / 2
  local scale = r[3] / L.right.stems[3]            -- 아이콘 크기(판 px)를 이 단추 크기로
  lg.push(); lg.translate(cx, cy); lg.scale(down)
  fit(DIR .. "button-wood-square", 0, 0, r[3], r[4])
  lg.setColor(1, 1, 1)
  if icon == "column" then
    local gw, gh = L.icon.swap[1] * scale, L.icon.swap[2] * scale
    local im = img(DIR .. "icon-swap")
    local iw, ih = im:getDimensions()
    lg.rotate(pi / 2)                              -- 90° 시계 방향
    lg.draw(im, quadTop, -gw * .475, -gh / 2 - 1.5 * scale, 0, gw * .95 / iw, gh / ih)
    lg.draw(im, quadBottom, -gw * .475, 1.5 * scale, 0, gw * .95 / iw, gh / ih)
  else
    local w, h = L.icon[icon][1] * scale, L.icon[icon][2] * scale
    fill(DIR .. (icon == "reroll" and "icon-reroll" or "icon-swap"), -w / 2, -h / 2, w, h)
  end
  lg.pop()
end

-- 음양 알약: 양 = "양 ☯"(밝은 갈색), 음 = "☯ 음"(남색). 누르면 음양 전환(비용 없음)
local PILL_WORD = { 0, 0, 0, 0 }
local function drawPill(yang, r)                   -- r: 판 그림 px
  lg.push(); lg.scale(K)
  fill(REF .. (yang and "pill-yang" or "pill-yin"), r[1], r[2], r[3], r[4])
  local cx, cy, w = r[1] + r[3] / 2, r[2] + r[4] / 2, r[3]
  local ww, side = w * .36, r[4] * .74 * T.pillMark.scale
  PILL_WORD[1], PILL_WORD[2], PILL_WORD[3], PILL_WORD[4] = cx + (yang and -.32 or .32) * w / 2 - ww / 2, r[2] - 1, ww, r[4]
  glyph(HAN .. (yang and "yang" or "yin"), PILL_WORD, T.pillWord, 1, C.letter)
  fit(DIR .. "icon-taegeuk", cx + (yang and .36 or -.36) * w / 2 + T.pillMark.x, cy + T.pillMark.y, side, side)
  lg.pop()
end
local function pill(i, c)
  local r = cPILL[i]
  local held = hit("flip", i, r, 12)
  drawPill(G.isYang(c), PILL[i])
  if held then outline(C.gold, r[1] - .5, r[2] - .5, r[3] + 1, r[4] + 1, r[4] / 2, 1) end
end

-- 딱지 셋(공명·×n·삼합 방합 이름)은 픽셀풍(2026-12-31 사용자 결정). 높이 15칸, 자리 r의 가운데에 정수 칸으로 맞춰 놓는다
local BADGE = { h = 15 }                           -- B.init에서 그림을 만든다: res·resText·tier[n]·combo, w(공명·×n 폭)·cw(이름 딱지 폭), font
local function badge(im, w, r, up)
  local x, y = floor(r[1] + (r[3] - w) / 2 + .5), floor(r[2] + (r[4] - BADGE.h) / 2 + .5) - (up or 0)
  lg.setColor(1, 1, 1); lg.draw(im, x, y)
  return x, y
end
local function badgeText(s, x, y, w, c)            -- Galmuri11 12칸, 아래 1칸 그림자
  local f = BADGE.font
  local tx, ty = x + floor((w - f:getWidth(s)) / 2 + .5), y + 1
  local old = lg.getFont()
  lg.setFont(f)
  lg.setColor(C.letterShadow[1], C.letterShadow[2], C.letterShadow[3], .7); lg.print(s, tx, ty + 1)
  lg.setColor(c); lg.print(s, tx, ty)
  lg.setFont(old)
end
local function resBadge(r)                         -- 손으로 찍은 작은 "★ 공명"(9칸)
  local x, y = badge(BADGE.res, BADGE.w, r)
  local t = BADGE.resText
  lg.draw(t, x + floor((BADGE.w - t:getWidth()) / 2 + .5), y + floor((BADGE.h - t:getHeight() + 1) / 2))
end
local function tierBadge(r, n)                     -- ×2·×4·×8·×16
  local x, y = badge(BADGE.tier[n], BADGE.w, r)
  badgeText(TIER_TEXT[n], x, y, BADGE.w, C.paper)
end
-- 삼합·방합 딱지(2026-12-31 사용자 요청으로 되살림): 세 지지 중 가운데 기둥 아래에 이름
local COMBOS = { "삼합 목", "삼합 화", "삼합 금", "삼합 수", "방합 봄", "방합 여름", "방합 가을", "방합 겨울" }
local function comboBadge(r, h, up)
  local x, y = badge(BADGE.combo, BADGE.cw, r, up)
  badgeText(COMBOS[h], x, y, BADGE.cw, C.paper)
end
local HOVER = { false, false, false, false, false, false, false, false }

-- 확정 연출 그리기(칸 단위): 터진 기둥은 어둡게, 터지는 순간 빛과 조각 파편, 그 위에 초상화(테두리 = 등급) × 조각 수
local DIRS = { { 1, 0 }, { .7, -.7 }, { 0, -1 }, { -.7, -.7 }, { -1, 0 }, { -.7, .7 }, { 0, 1 }, { .7, .7 } }
local RIGHT_BUTTONS = { cALL, cSTEMS, cBRANCHES }
function B.drawBurst()
  for i = 1, 4 do
    local p, t = burst.got[i], burstAt(i)
    local holy = burst.got.holy
    if holy and holy.rest == i then holy = nil end   -- 신수에 안 든 한 기둥은 제 동물 조각을 따로 보인다
    if p and (p.n > 0 or holy) and t >= SHAKE then
      local top, bot = cTOP[i], cBOTTOM[i]
      local x, y, w, h = top[1], top[2], top[3], bot[2] + bot[4] - top[2]
      local cx, cy = x + w / 2, y + h / 2 - (holy and 0 or 18)   -- 초상화 아래에 등급별 조각 수가 들어간다
      local frame = holy and C.divine or GRADE_FRAME[p.grade]
      lg.setColor(.04, .03, .06, .82); lg.rectangle("fill", x, y, w, h, 3)        -- 기둥은 어두워진다
      local e = min(1, (t - SHAKE) / POP)
      if e < 1 then                                 -- 터지는 빛 + 등급 색 파편
        lg.setColor(1, .96, .85, .8 * (1 - e)); lg.rectangle("fill", x, y, w, h, 4)
        lg.setColor(frame[1], frame[2], frame[3], 1 - e)
        for k = 1, 8 do
          local d = DIRS[k]
          lg.circle("fill", cx + d[1] * (8 + e * 34), cy + d[2] * (8 + e * 40), 1.8)
        end
      end
      if i == 4 then                                -- 맨 오른쪽 기둥이 꺼질 때 오른쪽 전체·행 리롤 단추도 함께(2026-12-30 사용자 요청)
        lg.setColor(.04, .03, .06, .82)
        for _, q in ipairs(RIGHT_BUTTONS) do lg.rectangle("fill", q[1], q[2], q[3], q[4], 5) end
      end
      -- 같은 열의 음양 알약·리롤 단추도 기둥과 함께 꺼진다(2026-12-30 사용자 요청)
      lg.setColor(.04, .03, .06, .82)
      local q = cPILL[i]; lg.rectangle("fill", q[1], q[2], q[3], q[4], q[4] / 2)
      q = cCOLUMN[i]; lg.rectangle("fill", q[1], q[2], q[3], q[4], 5)
      if not holy then
      -- 초상화(왼쪽) + ×조각 수(오른쪽). 그림은 네모 안에 꽉 차게(빈 여백을 잘라 긴 변을 맞춘다)
      local s = ui.memo("bn" .. i, p.n, B.timesText)
      local tw = width(p.n % 10 == 0 and "×160" or "×16", small)   -- 네모는 모든 기둥에서 같은 크기(×10 뽑기면 넓은 글자 몫)
      local size = min(w - 10 - tw, h - 8)          -- 양옆 기둥과 헷갈리지 않게 살짝 띄운다(2026-12-30, 전 w - 6 - tw)
      local fx0, fy0 = x + 4, cy - size / 2 + (1 - e) * 6
      B.portrait(R.TIER_DIRS[p.grade] .. "/" .. ANIMAL_NAME[p.animal + 1], fx0, fy0, size, frame, true, p.grade == 4)
      text(s, fx0 + size + 3 + tw / 2, cy + (1 - e) * 6, small, 1, 1, B.timesColor(p.n))
      if p.n ~= 1 and p.n ~= R.MANY then B.gradeRows(p.by, cx, cy + size / 2 + 11 + (1 - e) * 6, i) end   -- 공명 기둥만
      end
    end
  end
  if burst.got.holy then B.drawHolyBurst(burst.got.holy) end
end
-- 초상화 한 칸(확정 연출·설명서): 둥근 테두리 = 등급 색, 게임 속 픽셀 동물을 긴 변에 맞춘다
local INSIDE = { .16, .13, .2 }
function B.portrait(name, x, y, size, frame, flip, shine)
  round({ .1, .07, .05 }, x - 1, y - 1, size + 2, size + 2, 4); round(frame, x, y, size, size, 3.5); round(INSIDE, x + 1.8, y + 1.8, size - 3.6, size - 3.6, 2.4)
  local a = Art.get(name)
  local k = (size - 6) / max(a.w, a.h)
  lg.setColor(1, 1, 1); lg.draw(a.img, x + size / 2, y + size / 2, 0, flip and -k or k, k, a.cx, a.cy)
  if shine then outline({ 1, .9, .5 }, x - 1.5, y - 1.5, size + 3, size + 3, 5, 1, .5 + .4 * sin(now * 8)) end
end
-- 등급별 조각 수(나온 등급만, 높은 등급이 위). 글자색 = 등급 색
local ROW_KEYS, ROW_FMT = {}, {}
for t = 1, 4 do
  ROW_KEYS[t] = {}
  for i = 0, 4 do ROW_KEYS[t][i] = "gr" .. t .. "_" .. i end
  ROW_FMT[t] = function(n) return R.TIER_NAMES[t] .. " " .. n end
end
function B.gradeRows(by, cx, y, slot)
  for t = 4, 1, -1 do
    if by[t] > 0 then text(ui.memo(ROW_KEYS[t][slot], by[t], ROW_FMT[t]), cx, y, small, 1, 1, GRADE_FRAME[t]); y = y + 13 end
  end
end
-- 신수 확정 연출: 남은 한 기둥을 비켜 어두워진 기둥들 가운데에 신수(테두리 = 가장 높은 등급) + 이름 · ×조각 수 · 등급별 조각 수
function B.drawHolyBurst(q)
  local t = now - burst.start - HOLY_AT
  if t < 0 then return end
  local e = min(1, t / POP)
  local d, frame = R.HOLY[q.h], GRADE_FRAME[q.grade]
  local top, bot = cTOP[1], cBOTTOM[1]
  local from, to = 1, 4                           -- 신수를 그릴 기둥들: 남은 기둥의 넓은 쪽
  if q.rest <= 2 then from = q.rest + 1 else to = q.rest - 1 end
  local wide = to - from >= 2
  local cx = (cTOP[from][1] + cTOP[to][1] + cTOP[to][3]) / 2 + (wide and 0 or 2)
  local cy = (top[2] + bot[2] + bot[4]) / 2 + (1 - e) * 8
  local size = wide and 76 or 56
  local x, y = cx - size - 2, cy - size / 2
  if e < 1 then
    lg.setColor(frame[1], frame[2], frame[3], 1 - e)
    for k = 1, 8 do lg.circle("fill", cx + DIRS[k][1] * (20 + e * 90), cy + DIRS[k][2] * (14 + e * 44), 2.4) end
  end
  if d.art then B.portrait(d.art, x, y, size, frame, false, q.grade == 4)
  else                                             -- 계절 동물은 그림이 아직 없다
    round(frame, x, y, size, size, 3.5); round(INSIDE, x + 1.8, y + 1.8, size - 3.6, size - 3.6, 2.4)
    text(d.name, x + size / 2, y + size / 2, big, 2, 1, C.ink[d.element + 1])
  end
  local tx = cx + (wide and 38 or 30)
  local rows = 0
  for t = 1, 4 do if q.by[t] > 0 then rows = rows + 1 end end
  local ty = cy - 20 - (rows - 1) * 5
  text(d.name, tx, ty - 6, big, 1, 1, C.paper)
  text(ui.memo("holyN", q.n, B.timesText), tx, ty + 13, big, 1, 1, q.n == 1 and C.paper or B.timesColor(q.n))
  B.gradeRows(q.by, tx, ty + 31, 0)
end
-- 삼합·방합 단추(2026-12-31 사용자 결정): 판 왼쪽 위. 조합이 서면 뜨고, 켜고 확정하면 신수 조각을 받는다
local comboKey, comboNow = -1, nil                -- 명식이 바뀔 때만 다시 센다
local function combo(g)
  local h = g.hand
  local key = ((h[1] * 61 + h[2]) * 61 + h[3]) * 61 + h[4]
  if key ~= comboKey then comboKey, comboNow = key, R.boardCombo(g) end
  return comboNow
end
local PICK_BTN = { 24, 284, 276, 84 }
local TEAL, DEEP = C.divine, { .07, .16, .17 }
function B.drawHolyButton(g)
  local h = combo(g)
  if not h or burst.got or B.help or B.busy() then return end
  local d, on, q = R.HOLY[h], g.holyPick == h, PICK_BTN
  local down = ui.button("holyPick", nil, q[1] - 4, q[2] - 8, q[3] + 8, q[4] + 16) and 4 or 0
  local x, y, w, h2 = q[1] / 2, (q[2] + down) / 2, q[3] / 2, q[4] / 2
  lg.push("all"); lg.setLineStyle("smooth"); lg.scale(2)
  if not on then round(TEAL, x - 2, y - 2, w + 4, h2 + 4, 8, .45 + .4 * sin(now * 5)) end   -- 누를 수 있다고 깜박인다
  round(on and TEAL or DEEP, x, y, w, h2, 6.5); round(on and DEEP or { .12, .24, .25 }, x + 4, y + 5, 32, 32, 5)
  if d.art then local a = Art.get(d.art); local k = 30 / max(a.w, a.h); lg.setColor(1, 1, 1); lg.draw(a.img, x + 20, y + 21, 0, k, k, a.cx, a.cy)
  else text(d.name, x + 20, y + 21, big, 1, 1, C.ink[d.element + 1]) end
  text(ui.memo("holyName", h, B.comboName), x + 88, y + 13, big, 1, 1, on and BLACK or C.paper)
  text(ui.memo("holyGive", R.holyCount(g, h), B.holyGive), x + 88, y + 30, big, 1, 1, on and BLACK or TEAL)
  lg.pop()
end
function B.comboName(h) return (h <= 4 and "삼합 " or "방합 ") .. R.HOLY[h].name end
function B.holyGive(n) return "조각 ×" .. n end
-- 곱하기 색: ×2 노랑 · ×4 초록 · ×8 파랑 · ×16 보라(×10 확정이면 10으로 나눈 값으로 고른다), ×1은 한지색
local TIMES_COLOR = { [2] = rgb(255, 214, 64), [4] = rgb(110, 220, 90), [8] = rgb(80, 150, 255), [16] = rgb(190, 110, 255) }
function B.timesColor(n)
  local c = TIMES_COLOR[n]
  if not c and n % 10 == 0 then c = TIMES_COLOR[n / 10] end
  return c or C.paper
end
function B.timesText(n) return "×" .. n end

function B.icon(draw, x, y) lg.push(); lg.translate(x, y); lg.scale(.5); draw(0, 0, 12); lg.pop() end      -- 다이아·금전(화면 px 크기 그대로)
function B.draw(g)
  ui.button("pillars", nil, 0, 0, 720, 1280)      -- 판 밖을 누르면 닫는다
  ui.button("veil", nil, OX + 18, OY + 10, CW * 2 - 36, CH * 2 - 10)
  if burst.got then ui.button("burstOk", nil, 0, 0, 720, 1280) end   -- 연출 중에 누르면 끝까지 넘긴다(한번 더·그만하기 단추가 이 위에서 이긴다)
  -- 리롤을 다 써도 판을 흐리게 하지 않는다(2026-12-29 사용자 결정). 다이아가 모자라면 누를 때 알린다(main.lua)
  local counts = G.resonanceCounts(g.hand)
  lg.push("all"); lg.setLineStyle("smooth"); lg.translate(OX, OY); lg.scale(2)      -- 이 안은 칸 단위
  fill(DIR .. "board", 0, 0, BWC, BHC)
  -- 칸(누르는 자리를 먼저 깔아 알약·단추가 겹치는 곳에서 이긴다). 칸을 누르면 그 칸 하나만 리롤
  for i = 1, 4 do
    local c = g.hand[i]
    if c >= 0 then
      local h0 = hit("rerollCell", i * 10, cTOP[i], 0, 1)
      local h1 = hit("rerollCell", i * 10 + 1, cBOTTOM[i], 0, 1)
      local bt = burstAt(i)
      local shake = bt >= 0 and bt < SHAKE and sin(bt * 90) * 2 or 0   -- 터지기 전 제자리 흔들림(칸 단위)
      if shake ~= 0 then lg.push(); lg.translate(shake, 0) end
      tile(i, 0, c, cTOP[i]); tile(i, 1, c, cBOTTOM[i])
      if shake ~= 0 then lg.pop() end
      HOVER[i * 2 - 1], HOVER[i * 2] = h0, h1
    end
  end
  -- 빛 테는 칸을 모두 깐 뒤에 그린다(다음 기둥 칸이 오른쪽 테를 덮지 않게)
  -- 삼합·방합이 서면 단추를 켜지 않아도 그 세 지지에 청록 빛(숨 쉬듯), 켜면 환하게 그대로. 세 기둥이 돌아가는 동안은 쉰다
  local h, set, mid = not burst.got and combo(g) or nil, nil, 0   -- set = 조합에 안 든 남은 기둥 번호
  if h then
    set = R.holyRest(g, h)
    local k = 0
    for i = 1, 4 do
      if i ~= set then
        if pillarBusy(i) then set = nil; break end
        k = k + 1
        if k == 2 then mid = i end
      end
    end
    -- 가운데 기둥에 ×n 딱지가 있으면 딱지 없는 기둥으로 옮긴다(셋 다 공명이면 ×n 위에 얹는다)
    if set and G.resonates(g.hand[mid]) then
      for i = 1, 4 do if i ~= set and not G.resonates(g.hand[i]) then mid = i; break end end
    end
  end
  local breath = g.holyPick and 1 or .8 + .2 * sin(now * 3.2)
  for i = 1, 4 do
    local c = g.hand[i]
    if c >= 0 and not burst.got then
      local h0, h1 = HOVER[i * 2 - 1], HOVER[i * 2]
      if not pillarBusy(i) then
        local join = set and i ~= set
        if G.resonates(c) then glow(cTOP[i], true); if not join then glow(cBOTTOM[i], true) end end
        if join then glow(cBOTTOM[i], false, breath)
        elseif G.resonates(c) then
        else
          if h0 then glow(cTOP[i], true) end
          if h1 then glow(cBOTTOM[i], true) end
        end
      end
    end
  end
  -- 알약·단추
  for i = 1, 4 do
    if g.hand[i] >= 0 then pill(i, g.hand[i]) end
    woodButton("reroll", i, cCOLUMN[i], "column")
  end
  -- 공명·등급 딱지는 단추 위에(단추가 딱지 테두리를 덮지 않게). 그 기둥이 연출 중이면 그리지 않는다. 삼합·방합 이름 딱지는 ×n 딱지가 있으면 그 위에
  for i = 1, 4 do
    local c = g.hand[i]
    if c >= 0 and not pillarBusy(i) and not burst.got then
      local up = 0
      if G.resonates(c) then
        resBadge(cRES[i])
        local n = min(counts[c % 12 + 1], 4)
        if g.holyPick then n = i == set and 1 or 0 end            -- 켜면 세 기둥은 신수 몫, 남은 기둥은 혼자 ×2
        if n >= 1 then tierBadge(cTIER[i], n); up = BADGE.h + 1 end
      end
      if set and mid == i then comboBadge(cTIER[i], h, up) end
    end
  end
  woodButton("rerollAll", nil, cALL, "reroll")
  woodButton("rerollRow", 0, cSTEMS, "swap")
  woodButton("rerollRow", 1, cBRANCHES, "swap")
  if burst.got then                               -- 확정 뒤(2026-12-30 사용자 결정): 비용·확정 자리에 왼쪽 한번 더 · 오른쪽 그만하기
    local q = cCOST
    local down = hit("boardAgain", nil, q, 12) and 2 or 0
    lacquer(q[1], q[2], q[3], q[4], down, YELLOW, YELLOW_EDGE)
    if g.many then                                 -- ×10 뽑기로 연 판이면 한번 더 위에 ×10(다시 ×10으로 뽑는다)
      text("×10", q[1] + q[3] / 2, q[2] + down + 9, small, 1, 1, BLACK)
      text("한번 더", q[1] + q[3] / 2, q[2] + down + (q[4] - 3) / 2 + 6, big, 1, 1, BLACK)
    else text("한번 더", q[1] + q[3] / 2, q[2] + down + (q[4] - 3) / 2, big, 1, 1, BLACK) end
    q = cCONFIRM
    down = hit("boardStop", nil, q, 12) and 2 or 0
    lacquer(q[1], q[2], q[3], q[4], down, C.lacquer, C.lacquerEdge)
    text("그만하기", q[1] + q[3] / 2, q[2] + down + (q[4] - 3) / 2, big, 1, 1, C.paper)
  else
    -- 리롤 비용 칸(판 바로 밑)
    local r = cCOST
    plate(r[1], r[2], r[3], r[4], 8.5)
    -- ×1·×10은 판을 열기 전 뽑기 화면에서 고른다(2026-12-30 사용자 결정). 여기는 리롤 비용만
    local vy = r[2] + floor(r[4] / 2)
    local cost = R.rollCost(g)
    local free = cost == 0                          -- 무료가 남으면 "무료 n", 다 쓰면 다이아 + 비용
    if free then text(ui.memo("free", g.freeRolls, B.freeText), r[1] + r[3] / 2, vy, big, 1, 1, C.free)
    else
      local s = ui.memo("cost", cost, tostring)
      local w = 24 + width(s, big)
      B.icon(ui.diamond, r[1] + (r[3] - w) / 2 + 10, vy)
      text(s, r[1] + (r[3] + w) / 2 - width(s, big) / 2, vy, big, 1, 1, g.luck >= cost and C.paid or C.warn)
    end
    -- 확정 단추: 누르면 지금 명식을 쓰고 닫는다(확정 없이 판 밖을 누르면 되돌린다)
    local q = cCONFIRM
    local down = hit("confirm", nil, q, 12) and 2 or 0
    lacquer(q[1], q[2], q[3], q[4], down, C.lacquer, C.lacquerEdge)
    text("확정", q[1] + q[3] / 2, q[2] + down + (q[4] - 3) / 2, big, 1, 1, C.paper)
  end
  if burst.got then B.drawBurst() end
  lg.pop()
  -- 판 아래 명식 효과 칸(오행 글자 수·전체 배율)은 없앴다(2026-12-30 사용자 요청)
  B.drawHolyButton(g)
  B.drawHelpButton()
  if B.help then ui.button("boardHelp", nil, 0, 0, 720, 1280); B.drawHelp() end   -- 설명서가 떠 있으면 어디를 눌러도 닫는다
end
-- 명식 뽑기 화면(2026-12-30 사용자 결정): 명식 단추를 누르면 판 대신 먼저 뜬다. ×1 뽑기(금전 10) · ×10 뽑기(금전 100, 조각 10배).
-- 단추는 확정 단추와 같은 옻칠 나무. 누르면 새 명식 판이 연출 없이 바로 보인다
local PICK, PICK_LABEL = { {}, {} }, { "×1 뽑기", "×10 뽑기" }
local PICK_COST = { tostring(R.drawCost(false)), tostring(R.drawCost(true)) }
function B.drawPick(g)
  ui.button("pillars", nil, 0, 0, 720, 1280)      -- 밖을 누르면 닫는다
  lg.push("all"); lg.setLineStyle("smooth"); lg.translate(OX, OY); lg.scale(2)
  local pw, ph = 260, 110
  local px, py = (CW - pw) / 2, (CH - ph) / 2
  ui.button("veil", nil, OX + px * 2, OY + py * 2, pw * 2, ph * 2)
  plate(px, py, pw, ph, 9)
  text("명식 뽑기", px + pw / 2, py + 26, big, 2, 1, C.resonance)
  local bw, bh = cCONFIRM[3], cCONFIRM[4]
  for k = 1, 2 do
    local q = PICK[k]
    q[1], q[2], q[3], q[4] = floor(CW / 2) + (k == 1 and -bw - 8 or 8), py + ph - bh - 16, bw, bh
    local down = hit("drawPick", k == 1 and 1 or 10, q, 12) and 2 or 0
    lacquer(q[1], q[2], q[3], q[4], down, C.lacquer, C.lacquerEdge)
    local cx = q[1] + q[3] / 2
    local a = g.gold >= R.drawCost(k == 2) and 1 or .45          -- 금전이 모자라면 흐리게
    text(PICK_LABEL[k], cx, q[2] + down + (q[4] - 3) / 2 - 6, big, 1, 1, C.paper, a)
    local s = PICK_COST[k]
    local w = 16 + width(s, small)
    B.icon(ui.coin, cx - w / 2 + 6, q[2] + down + q[4] - 12)
    text(s, cx + w / 2 - width(s, small) / 2, q[2] + down + q[4] - 12, small, 1, 1, C.resonance, a)
  end
  lg.pop()
end
-- 규칙 설명서: 판 위 느낌표 단추를 누르면 뜨고, 아무 곳이나 누르면 닫힌다.
-- 글 대신 그림으로 설명한다(2026-12-31 사용자 요청). 진짜 명식판 칸·동물 그림·딱지를 그대로 쓴다(한 칸 = 화면 2px)
B.help, B.page = false, 1                         -- 1 = 동물 조각, 2 = 삼합·방합
local HELP_ODDS = {}                              -- B.init에서 확률표(R.GRADE_ODDS)로 한 번 만든다
local function pct(v) return ("%g%%"):format(v) end
local PAGES = { "동물 조각", "삼합 방합" }
local HW, HH, HX = 340, { 463, 412 }, 20          -- 설명서 칸 크기(쪽마다 높이), 화면 왼쪽
local DIMC, SLOT = { .62, .61, .68 }, { .2, .19, .27 }
local function head(s, y) text(s, HW / 2, y, small, 1, 1, C.resonance) end
local function arrow(x, y, both)                    -- 글꼴에 없는 화살표는 직접 그린다
  lg.setColor(C.paper); lg.setLineWidth(1.4); lg.line(x - 5, y, x + 4, y); lg.polygon("fill", x + 6.5, y, x + 2, y - 3.2, x + 2, y + 3.2)
  if both then lg.polygon("fill", x - 6.5, y, x - 2, y - 3.2, x - 2, y + 3.2) end
end
local function animal(v, cx, bottom, size) fit(ANIMAL[v + 1], cx, bottom - size / 2, size, size) end     -- 손그림 동물(발끝을 bottom에)
local function rect(c, x, y, w, h, a) lg.setColor(c[1], c[2], c[3], a or 1); lg.rectangle("fill", x, y, w, h) end
local function card(name, x, y, size, frame, flip) B.portrait(name, x, y, size, frame, flip) end
local RAT = {}
for t = 1, 4 do RAT[t] = R.TIER_DIRS[t] .. "/rat" end
local function pips(x, y, n, all)                 -- 공명 수: 별 all개 가운데 n개가 켜진다
  for k = 1, all do text("✦", x + (k - 1) * 11, y, small, 1, 1, k <= n and C.resonance or SLOT) end
end
local function pillar(stem, branch, x, y, on)     -- 진짜 칸으로 그린 기둥 하나. 돌려주는 값: 폭, 높이
  local tw, th, bh = cTOP[1][3], cTOP[1][4], cBOTTOM[1][4]
  face(1, 0, stem, x, y, tw, th); face(1, 1, branch, x, y + th + 2, tw, bh)
  if on then
    glow({ x, y, tw, th }, true); glow({ x, y + th + 2, tw, bh }, true)
    local r = cRES[1]
    resBadge({ x + (tw - r[3]) / 2, y + th + 1 - r[4] / 2, r[3], r[4] })
  end
  return tw, th + 2 + bh
end
local function oddsRow(y)                         -- 등급 넷의 초상화·이름·확률 한 줄(높이 81). 공명 수와 상관없이 하나뿐이다
  for t = 1, 4 do
    local x = 53 + (t - 1) * 78
    card(RAT[t], x - 17, y, 34, GRADE_FRAME[t]); text(R.TIER_NAMES[t], x, y + 43, small, 1, 1, GRADE_FRAME[t]); text(HELP_ODDS[t], x, y + 60, big, 1, 1, GRADE_FRAME[t])
  end
end
local function pageShards()                       -- 1쪽: 공명 → 같은 동물 공명 수 = 배수 → 조각마다 등급 뽑기 → 확률표 하나
  local y = 47
  head("천간과 지지 오행이 같으면 공명", y); y = y + 12
  local w, h = pillar(8, 0, 22, y, true)           -- 壬子: 수·수
  local my = y + floor(h / 2)
  arrow(22 + w + 13, my); card(RAT[1], 22 + w + 26, my - 17, 34, GRADE_FRAME[1]); text(TIER_TEXT[1], 22 + w + 43, my + 27, big, 1, 1, B.timesColor(2))
  pillar(0, 0, 188, y, false)                      -- 甲子: 목·수
  arrow(188 + w + 13, my); card(RAT[1], 188 + w + 26, my - 17, 34, GRADE_FRAME[1]); text("×1", 188 + w + 43, my + 27, big, 1, 1, C.paper)
  y = y + h + 14
  head("같은 동물 공명이 많을수록 기둥마다 조각 더 많이", y); y = y + 11
  for n = 1, 4 do                                  -- 네 기둥 가운데 n개가 쥐 공명
    local x = 15 + (n - 1) * 81
    for k = 1, 4 do
      local qx, qy, on = x + (k - 1) % 2 * 34, y + floor((k - 1) / 2) * 30, k <= n
      rect(on and C.resonance or SLOT, qx, qy, 33, 29); rect(on and FACE_COLOR[5][1] or { .1, .1, .15 }, qx + 1, qy + 1, 31, 27)
      if on then animal(0, qx + 16.5, qy + 28, 27) end
    end
    text(TIER_TEXT[n], x + 34, y + 70, big, 1, 1, B.timesColor(2 ^ n))
  end
  y = y + 92
  head("조각은 하나씩 따로 뽑음", y); y = y + 13
  text(TIER_TEXT[3], 26, y + 14, big, 1, 1, B.timesColor(8)); arrow(49, y + 14)
  for k = 1, 8 do local t = k == 6 and 2 or 1; card(RAT[t], 70 + (k - 1) * 31, y, 28, GRADE_FRAME[t]) end
  y = y + 46
  head("공명하면 나오는 등급 확률", y); y = y + 11
  oddsRow(y); y = y + 81
  local q = PILL[1]                                -- 음양 뒤집기는 무료
  drawPill(true, { 92 / K, y / K, q[3], q[4] }); drawPill(false, { 154 / K, y / K, q[3], q[4] })
  arrow(142, y + q[4] * K / 2, true)
  text("무료", 224, y + q[4] * K / 2, big, 1, 1, C.free)
end
local function holyCard(d, x, y, size)             -- 신수 그림, 계절 동물은 그림이 아직 없어 글자
  if d.art then card(d.art, x, y, size, C.divine)
  else
    round(C.divine, x, y, size, size, 3.5); round({ .07, .16, .17 }, x + 1.8, y + 1.8, size - 3.6, size - 3.6, 2.4)
    text(d.name, x + size / 2, y + size / 2, small, 1, 1, C.ink[d.element + 1])
  end
end
local function pageHoly()                          -- 2쪽: 어떤 띠 셋이 모이나 → 단추 켜고 확정 → 확률
  local y = 48
  text("삼합", 88, y, big, 1, 1, C.divine); text("방합", 252, y, big, 1, 1, C.divine); y = y + 12
  for h = 1, 8 do
    local d, x, qy = R.HOLY[h], h <= 4 and 10 or 174, y + (h - 1) % 4 * 45
    for k = 1, 3 do
      local v = d.set[k]
      local e = G.branchElements[v + 1]
      local qx = x + (k - 1) * 34
      rect({ .05, .04, .06 }, qx, qy, 33, 40); rect(FACE_COLOR[e + 1][v % 2 + 1], qx + 1, qy + 1, 31, 38)
      animal(v, qx + 16.5, qy + 27, 25); fill(BRANCH_G[v + 1], qx + 8, qy + 24, 17, 17, 1, C.ink[e + 1])
    end
    arrow(x + 110, qy + 20)
    if d.art then holyCard(d, x + 119, qy, 28); text(d.name, x + 133, qy + 35, small, 1, 1, C.paper) else holyCard(d, x + 119, qy + 4, 32) end
  end
  y = y + 4 * 45 + 8
  head("단추를 켜면 셋은 신수, 남은 하나는 따로", y); y = y + 11
  for k = 1, 2 do
    local on, qy = k == 1, y + (k - 1) * 38
    round(C.divine, 14, qy, 92, 32, 5); if not on then round({ .07, .16, .17 }, 15.6, qy + 1.6, 88.8, 28.8, 4) end
    card(R.HOLY[1].art, 18, qy + 4, 24, on and { .07, .16, .17 } or { .12, .24, .25 })
    text(on and "켬" or "끔", 74, qy + 16, big, 1, 1, on and { .07, .12, .12 } or C.paper)
    text("+", 116, qy + 16, big, 1, 1, C.paper)
    lacquer(126, qy + 1, 60, 30, 0, C.lacquer, C.lacquerEdge); text("확정", 126 + 30, qy + 15, big, 1, 1, C.paper)
    arrow(200, qy + 16)
    if on then holyCard(R.HOLY[1], 212, qy, 32); text("+", 258, qy + 16, big, 1, 1, C.paper); card(R.TIER_DIRS[1] .. "/tiger", 272, qy + 2, 28, GRADE_FRAME[1])
    else for q = 1, 4 do card(R.TIER_DIRS[1] .. "/" .. ANIMAL_NAME[({ 12, 4, 8, 3 })[q]], 212 + (q - 1) * 30, qy + 2, 28, GRADE_FRAME[1]) end end
  end
  y = y + 84
  head("셋의 공명이 많을수록 조각 더 많이", y); y = y + 18
  for r = 0, 3 do                                  -- 공명 0~3개 → 배수
    local x = 53 + r * 78
    pips(x - 11, y, r, 3); text(r == 0 and "×1" or TIER_TEXT[r], x, y + 17, big, 1, 1, r == 0 and C.paper or B.timesColor(2 ^ r))
  end
  y = y + 38
  head("등급 확률은 동물 조각과 같음", y)
end
function B.drawHelp()
  local h = HH[B.page]
  local y = 2 * floor((640 - h) / 2)
  lg.push("all"); lg.setLineStyle("smooth"); lg.translate(HX, y); lg.scale(2)
  round({ .07, .06, .1 }, 0, 0, HW, h, 8); outline(BRASS, 1, 1, HW - 2, h - 2, 7, .8, .8)
  for k = 1, 2 do                                 -- 쪽 고르기
    local bx, on = 12 + (k - 1) * 160, B.page == k
    ui.button("helpPage", k, HX + bx * 2, y + 8, 312, 68)
    round(on and GOLD or SLOT, bx, 8, 156, 24, 6)
    text(PAGES[k], bx + 78, 20, big, 1, 1, on and BLACK or DIMC)
  end
  if B.page == 1 then pageShards() else pageHoly() end
  lg.pop()
end
local HELP_BTN = { 316, 280, 88, 88 }           -- 명식판 정가운데 위(2026-12-30 사용자 요청으로 크게)
function B.drawHelpButton()
  local q = HELP_BTN
  local down = ui.button("boardHelp", nil, q[1] - 8, q[2] - 8, q[3] + 16, q[4] + 16) and 4 or 0
  lg.push("all"); lg.setLineStyle("smooth"); lg.scale(2)
  local cx, cy, r = (q[1] + q[3] / 2) / 2, (q[2] + q[4] / 2 + down) / 2, q[3] / 4
  round(BLACK, cx - r - 2, cy - r - 2, r * 2 + 4, r * 2 + 4, r + 2)               -- 먹색 테두리(하얀 테두리는 전장 메뉴 아이콘에만)
  round(GOLD, cx - r, cy - r, r * 2, r * 2, r)
  text("!", cx, cy, big, 2, 1, BLACK)
  lg.pop()
end
function B.freeText(v) return "무료 " .. v end
function B.allText(v) return ("×%.2f"):format(v) end

function B.init(t)
  ui = t
  for t = 1, 4 do HELP_ODDS[t] = pct(R.GRADE_ODDS[t]) end
  small, big = { font(12), font(24) }, { font(16), font(32) }
  do -- 픽셀 딱지
    local f = lg.newFont("assets/fonts/Galmuri11.ttf", 12, "mono"); f:setFilter("nearest", "nearest")
    BADGE.font, BADGE.w, BADGE.cw = f, PK.width(PK.RESONANCE) + 14, f:getWidth("방합 여름") + 14
    BADGE.res = PK.capsule(BADGE.w, BADGE.h, PK.rgb(70, 40, 22), PK.rgb(232, 186, 92))
    BADGE.resText = PK.icon(PK.RESONANCE, C.resonance, { C.letterShadow[1], C.letterShadow[2], C.letterShadow[3], .7 })
    BADGE.tier = {}
    for n = 1, 4 do local c = B.timesColor(R.TIMES[n]); BADGE.tier[n] = PK.capsule(BADGE.w, BADGE.h, PK.shade(c, .4), c) end
    BADGE.combo = PK.capsule(BADGE.cw, BADGE.h, PK.shade(C.divine, .35), C.divine)
  end
  local swap = img(DIR .. "icon-swap")
  local iw, ih = swap:getDimensions()
  quadTop, quadBottom = lg.newQuad(0, 0, iw, ih / 2, iw, ih), lg.newQuad(0, ih / 2, iw, ih / 2, iw, ih)
  -- 처음 열 때 멈칫하지 않게 미리 읽는다
  for _, n in ipairs({ DIR .. "board", DIR .. "button-wood-square", DIR .. "icon-reroll", DIR .. "icon-taegeuk", REF .. "pill-yang", REF .. "pill-yin",
    REF .. "tile-glow", HAN .. "yang", HAN .. "yin" }) do img(n) end
  for e = 1, 5 do img(TILE[e][1]); img(TILE[e][2]); img(ELEMENT_G[e]) end
  for v = 1, 10 do img(STEM_G[v]); img(STEM_H[v]) end
  for v = 1, 12 do img(BRANCH_G[v]); img(BRANCH_H[v]); img(ANIMAL[v]) end
end

return B
