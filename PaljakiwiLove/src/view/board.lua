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
local PK = require("src.view.pixelkit")
local ELEMENT_NAME = { "wood", "fire", "earth", "metal", "water" }
local ANIMAL_NAME = { "rat", "ox", "tiger", "rabbit", "dragon", "snake", "horse", "goat", "monkey", "rooster", "dog", "pig" }
-- 같은 동물 공명 1·2·3·4개 딱지: 기둥마다 조각 ×2·×4·×8·×16(2026-12-30 사용자 결정)
local TIER_TEXT = { "×2", "×4", "×8", "×16" }
local TIER_COLOR = { C.resonance, C.tierAdult, C.tierKing, C.tierSpirit }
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
local ANIMAL = {}
for v = 0, 11 do ANIMAL[v + 1] = PIX .. "animal-" .. ANIMAL_NAME[v + 1] end
-- 칸 면 색(오행 × 양·음): 천명록 칸 그림의 가운데 색. 양은 밝게, 음은 어둡게
local FACE_COLOR = {
  { PK.rgb(53, 120, 64), PK.rgb(39, 77, 66) }, { PK.rgb(150, 70, 55), PK.rgb(88, 48, 47) }, { PK.rgb(95, 102, 111), PK.rgb(59, 68, 78) },
  { PK.rgb(139, 102, 50), PK.rgb(80, 65, 42) }, { PK.rgb(48, 97, 146), PK.rgb(32, 65, 96) },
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

-- ── 칸 좌표: 판 그림 좌표를 캔버스 칸으로 바꿔 둔다(정수). 모든 그림·글자는 칸에 맞춰 그린다 ──
local function cell(v) return floor(v * K + .5) end
local function cellRect(r) local x, y = cell(r[1]), cell(r[2]); return { x, y, cell(r[1] + r[3]) - x, cell(r[2] + r[4]) - y } end
local BWC, BHC = cell(BW), cell(BH)
local cTOP, cBOTTOM, cPILL, cRES, cTIER, cMULT, cCOLUMN = {}, {}, {}, {}, {}, {}, {}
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
-- ── 글꼴: small = Galmuri11 12칸(한자는 2배 24칸), big = Neo둥근모 16칸. 늘 정수 칸에 놓는다 ──
local small, big
local function text(s, cx, cy, f, scale, kx, c, a)   -- (cx, cy) 가운데에. 그림자 1칸 먼저
  local sc = scale or 1
  local w, h = f:getWidth(s) * sc * (kx or 1), (f:getHeight() - 1) * sc
  local x, y = floor(cx - w / 2 + .5), floor(cy - h / 2 + .5)
  lg.setFont(f)
  lg.setColor(C.letterShadow[1], C.letterShadow[2], C.letterShadow[3], .7 * (a or 1))
  lg.print(s, x, y + 1, 0, sc * (kx or 1), sc)
  lg.setColor(c[1], c[2], c[3], a or 1)
  lg.print(s, x, y, 0, sc * (kx or 1), sc)
end
local function blit(im, x, y, kx, a, c)          -- 칸에 맞춰 그림 하나(kx = 가로 배율, 뒤집기)
  if c then lg.setColor(c[1], c[2], c[3], a or 1) else lg.setColor(1, 1, 1, a or 1) end
  local k = kx or 1
  local w = im:getWidth()
  lg.draw(im, floor(x + w * (1 - k) / 2 + .5), floor(y + .5), 0, k, 1)
end

-- ── 코드로 칠한 픽셀 부품(B.init에서 만든다) ──
local IMG = {}
local function img(name) return Art.get(name).img end

-- 칸 얼굴 하나: row 0 = 천간(v 0~9), 1 = 지지(v 0~11). (x, y, w, h)는 칸 단위, w가 원래보다 좁으면 뒤집기 중
-- 픽셀풍 배치(칸 단위, 칸 왼쪽 위 기준): 한자 24칸(Galmuri 2배)·이름 12칸·오행 글자 12칸이 서로 겹치지 않게 직접 정했다.
-- 천간 칸: 한자 가운데 위, 이름 그 밑, 오행 오른쪽 위. 지지 칸: 한자 왼쪽 위, 이름 그 밑, 동물 오른쪽, 오행 오른쪽 위.
local function face(i, row, v, x, y, w, h, a)
  local e = row == 0 and floor(v / 2) or G.branchElements[v + 1]
  local full = row == 0 and cTOP[i][3] or cBOTTOM[i][3]
  local k = w / full
  local cx = x + w / 2
  blit(IMG.tile[e + 1][v % 2 + 1][row + 1], x - (full - w) / 2, y, k, a)
  local ink = C.ink[e + 1]
  text(G.elementHanja[e + 1], cx + (full / 2 - 9) * k, y + 9, small, 1, k, ink, a)
  if row == 0 then
    text(G.stems[v + 1], cx + (-2) * k, y + 17, small, 2, k, ink, a)
    text(G.stemNames[v + 1], cx + (-2) * k, y + 36, small, 1, k, ink, a)
  else
    text(G.branches[v + 1], cx + (-14) * k, y + 20, small, 2, k, ink, a)
    text(G.branchNames[v + 1], cx + (-14) * k, y + 38, small, 1, k, ink, a)
    local im = img(ANIMAL[v + 1])
    blit(im, cx + (14) * k - im:getWidth() / 2, y + h - im:getHeight() - 7, k, a)   -- 동물은 그림 그대로(1배)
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
    B.endBurst()                                 -- 판을 새로 열면 확정 연출을 지운다
    for k = 1, 4 do for r = 0, 1 do setFx(k, r, "swap", (4 - k) * .06 + r * .03, old[k]) end end
  elseif what == "flip" then setFx(i, 0, "flip", 0, old[i]); setFx(i, 1, "flip", .05, old[i]) end
end
-- ── 확정 연출(2026-12-30 사용자 요청): 왼쪽 기둥부터 하나씩 제자리에서 흔들리다 터지고, 기둥은 어두워지며
--    그 위에 초상화(테두리 색 = 등급) × 조각 수가 뜬다. 빠르게(네 기둥 1초 안쪽) ──
local burst = { got = nil, start = 0, played = 0 }
local GAP, SHAKE, POP = .16, .14, .12             -- 기둥 사이 · 흔들림 · 터져 나오는 시간(초)
local GRADE_FRAME = { PK.rgb(238, 226, 196), C.tierAdult, C.tierKing, C.tierSpirit }   -- 새끼·성체·왕·영수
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
      if burst.got.holy then Sfx.play("tick")
      elseif p and p.n > 0 then Sfx.play(p.grade >= 3 and "evolve" or p.grade == 2 and "level" or "chomp") end
    end
    if burst.got.holy and burst.played == 4 and now - burst.start >= HOLY_AT then
      burst.played = 5
      Sfx.play(burst.got.holy.grade >= 2 and "evolve" or "level")
    end
  end
end

-- 판 안만 보이게 자르기(캔버스 칸)
local function clipBoard() lg.setScissor(0, 0, BWC, BHC) end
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
      local nx = floor(x + BWC * (1 - e) + .5)
      face(i, row, new, nx, y, w, h, a)
      lg.setColor(1, .95, .8, .55 * (1 - p)); lg.rectangle("fill", nx - 1, y, 3, h)
      lg.setColor(1, .9, .6, .18 * (1 - p)); lg.rectangle("fill", nx, y, 9, h)
    else
      face(i, row, old, x, y - BHC * e, w, h, a)
      local ny = floor(y + BHC * (1 - e) + .5)
      face(i, row, new, x, ny, w, h, a)
      lg.setColor(1, .95, .8, .55 * (1 - p)); lg.rectangle("fill", x, ny - 1, w, 2)
      lg.setColor(1, .9, .6, .18 * (1 - p)); lg.rectangle("fill", x, ny, w, 8)
    end
    lg.setScissor()
  elseif f.kind == "swap" then                    -- 휘어 들어오기: 옛 칸은 왼쪽 위로 휘어 나가고 새 칸이 오른쪽 위에서 휘어 든다
    local Rr, tilt = L.fx.swapRadius * K, L.fx.swapTilt * pi / 180
    local cx, cy = x + w / 2, y + h / 2
    local go = min(1, max(0, p / .7)); go = go * go
    if go < 1 then
      local phi = go * pi / 2
      lg.push(); lg.translate(floor(cx - Rr + Rr * cos(phi)), floor(cy - Rr * sin(phi))); lg.rotate(-tilt * go)
      face(i, row, old, -floor(w / 2), -floor(h / 2), w, h, (a or 1) * (1 - go)); lg.pop()
    end
    if p >= .12 then
      local b = min(1, max(0, (p - .12) / .88))
      local s = 1 - (1 - b) ^ 3
      local th = pi / 2 * (1 + s)
      lg.push(); lg.translate(floor(cx + Rr + Rr * cos(th)), floor(cy - Rr * sin(th))); lg.rotate(tilt * (1 - s))
      face(i, row, new, -floor(w / 2), -floor(h / 2), w, h, (a or 1) * min(1, b * 3))
      if b > .8 then lg.setColor(1, .92, .7, (1 - b) * 5); lg.rectangle("line", -floor(w / 2) + .5, -floor(h / 2) + .5, w - 1, h - 1) end
      lg.pop()
    end
  else                                            -- 뒤집기: 세로축으로 가로만 줄였다 편다
    local k = max(.02, abs(cos(p * pi)))
    local nw = max(1, floor(w * k + .5))
    local nx = x + floor((w - nw) / 2)
    face(i, row, p < .5 and old or new, nx, y, nw, h, a)
    lg.setColor(0, 0, 0, .45 * (1 - k)); lg.rectangle("fill", nx, y, nw, h)
    lg.setColor(1, 1, 1, .22 * sin(p * pi))
    local bx = floor(nx - 7 + (nw + 14) * p)
    local l, rr = max(nx, bx), min(nx + nw, bx + 7)
    if rr > l then lg.rectangle("fill", l, y, rr - l, h) end
  end
end

local function glow(r, gold, a)                   -- 칸 둘레 빛 테(칸보다 사방 2칸 크게)
  local im = (gold and IMG.glow or IMG.divine)[r[4] > cTOP[1][4] and 2 or 1]
  blit(im, r[1] - 2, r[2] - 2, 1, a)
end
-- 누르는 자리(칸 단위 r → 화면, grow = 화면 px로 넓히기, shrink = 칸 단위로 줄이기)
local function hit(id, arg, r, grow, shrink)
  local d = shrink or 0
  return ui.button(id, arg, OX + (r[1] + d) * 2 - grow, OY + (r[2] + d) * 2 - grow, (r[3] - 2 * d) * 2 + 2 * grow, (r[4] - 2 * d) * 2 + 2 * grow)
end

-- 나무 단추 + 아이콘. 누르면 1칸 내려앉는다
local function woodButton(id, arg, r, icon, kind)
  local down = hit(id, arg, r, 12) and 1 or 0
  local im = IMG.wood[kind]
  blit(im, r[1], r[2] + down)
  local ic = IMG[icon]
  blit(ic, r[1] + floor((r[3] - ic:getWidth()) / 2), r[2] + down + floor((r[4] - 2 - ic:getHeight()) / 2))
end

local PILL_SPREAD = 9                              -- 알약 가운데에서 글자·태극 가운데까지(칸)
-- 음양 알약: 양 = "양 ☯"(밝은 갈색), 음 = "☯ 음"(남색). 누르면 음양 전환(비용 없음), 누르는 동안 1칸 내려앉는다
local function pill(i, c)
  local r = cPILL[i]
  local down = hit("flip", i, r, 12) and 1 or 0
  local yang = G.isYang(c)
  blit(IMG.pill[yang and 1 or 2], r[1], r[2] + down)
  -- 태극과 글자를 알약 가운데에서 좌우 대칭으로(가운데 ± PILL_SPREAD칸). 양은 글자 왼쪽·태극 오른쪽, 음은 반대
  local tg = IMG.taegeuk
  local n = tg:getWidth()
  local cx, cy = r[1] + r[3] / 2, r[2] + down + r[4] / 2
  local d = yang and PILL_SPREAD or -PILL_SPREAD
  blit(tg, floor(cx + d - n / 2 + .5), r[2] + down + floor((r[4] - n) / 2))
  if yang then                                                 -- "양"은 ㅑ 가로획을 오른쪽으로 길게 손으로 찍은 글자
    local w = IMG.yang
    blit(w, floor(cx - d - w:getWidth() / 2 + .5), floor(cy - (w:getHeight() - 1) / 2 + .5))
  else text("음", cx - d, cy, small, 1, 1, C.letter) end
end

local function resBadge(r)                        -- 공명 딱지: 손으로 찍은 작은 "★ 공명"(9칸)
  blit(IMG.res, r[1], r[2])
  local t = IMG.resText
  blit(t, r[1] + floor((r[3] - t:getWidth()) / 2 + .5), r[2] + floor((r[4] - t:getHeight() + 1) / 2))
end
local function tierBadge(r, n, c)
  blit(IMG.tier[n], r[1], r[2])
  text(TIER_TEXT[n], r[1] + r[3] / 2, r[2] + r[4] / 2, small, 1, 1, c)
end
-- 삼합·방합 딱지(2026-12-31 사용자 요청으로 되살림): 세 지지 중 가운데 기둥 아래에 이름
local COMBOS = { "삼합 목", "삼합 화", "삼합 금", "삼합 수", "방합 봄", "방합 여름", "방합 가을", "방합 겨울" }
local function comboBadge(r, h, up)
  blit(IMG.combo, r[1], r[2] - up)
  text(COMBOS[h], r[1] + r[3] / 2, r[2] - up + r[4] / 2 + 1, small, 1, 1, C.paper)
end
local function inSet(c, set) local b = c % 12; return c >= 0 and (b == set[1] or b == set[2] or b == set[3]) end
local MANY_RECT = { {}, {} }
local HOVER = { false, false, false, false, false, false, false, false }

-- 확정 연출 그리기(캔버스 칸): 터진 기둥은 어둡게, 터지는 순간 빛과 조각 파편, 그 위에 초상화(테두리 = 등급) × 조각 수
local DIRS = { { 1, 0 }, { .7, -.7 }, { 0, -1 }, { -.7, -.7 }, { -1, 0 }, { -.7, .7 }, { 0, 1 }, { .7, .7 } }
local RIGHT_BUTTONS = { cALL, cSTEMS, cBRANCHES }
function B.drawBurst()
  for i = 1, 4 do
    local p, t = burst.got[i], burstAt(i)
    local holy = burst.got.holy
    if p and (p.n > 0 or holy) and t >= SHAKE then
      local top, bot = cTOP[i], cBOTTOM[i]
      local x, y, w, h = top[1], top[2], top[3], bot[2] + bot[4] - top[2]
      local cx, cy = x + floor(w / 2), y + floor(h / 2)
      local frame = holy and C.divine or GRADE_FRAME[p.grade]
      lg.setColor(.04, .03, .06, .82); lg.rectangle("fill", x, y, w, h)        -- 기둥은 어두워진다
      local e = min(1, (t - SHAKE) / POP)
      if e < 1 then                                 -- 터지는 빛 + 등급 색 파편
        lg.setColor(1, .96, .85, .8 * (1 - e)); lg.rectangle("fill", x - 1, y - 1, w + 2, h + 2)
        lg.setColor(frame[1], frame[2], frame[3], 1 - e)
        for k = 1, 8 do
          local d = DIRS[k]
          lg.rectangle("fill", floor(cx + d[1] * (8 + e * 34)), floor(cy + d[2] * (8 + e * 40)), 3, 3)
        end
      end
      if i == 4 then                                -- 맨 오른쪽 기둥이 꺼질 때 오른쪽 전체·행 리롤 단추도 함께(2026-12-30 사용자 요청)
        lg.setColor(.04, .03, .06, .82)
        for _, q in ipairs(RIGHT_BUTTONS) do lg.rectangle("fill", q[1], q[2], q[3], q[4]) end
      end
      -- 같은 열의 음양 알약·리롤 단추도 기둥과 함께 꺼진다(2026-12-30 사용자 요청)
      lg.setColor(.04, .03, .06, .82)
      local q = cPILL[i]; lg.rectangle("fill", q[1], q[2], q[3], q[4])
      q = cCOLUMN[i]; lg.rectangle("fill", q[1], q[2], q[3], q[4])
      if not holy then
      -- 초상화(왼쪽) + ×조각 수(오른쪽). 그림은 네모 안에 꽉 차게(빈 여백을 잘라 긴 변을 맞춘다)
      local s = ui.memo("bn" .. i, p.n, B.timesText)
      local tw = max(small:getWidth(s), small:getWidth("×16"))   -- 네모는 모든 기둥에서 같은 크기
      local size = min(w - 10 - tw, h - 8)          -- 양옆 기둥과 헷갈리지 않게 살짝 띄운다(2026-12-30, 전 w - 6 - tw)
      local fx0, fy0 = x + 4, cy - floor(size / 2) + floor((1 - e) * 6)
      lg.setColor(.1, .07, .05); lg.rectangle("fill", fx0 - 1, fy0 - 1, size + 2, size + 2)
      lg.setColor(frame); lg.rectangle("fill", fx0, fy0, size, size)
      lg.setColor(.16, .13, .2); lg.rectangle("fill", fx0 + 2, fy0 + 2, size - 4, size - 4)
      local a = Art.get(R.TIER_DIRS[p.grade] .. "/" .. ANIMAL_NAME[p.animal + 1])
      local inner = size - 6
      local k = inner / max(a.w, a.h)
      lg.setScissor(fx0 + 2, fy0 + 2, size - 4, size - 4)
      lg.setColor(1, 1, 1)
      lg.draw(a.img, fx0 + floor(size / 2), fy0 + floor(size / 2), 0, -k, k, a.cx, a.cy)   -- 오른쪽(판 가운데)을 보게
      lg.setScissor()
      if p.grade == 4 then lg.setColor(1, .9, .5, .5 + .4 * sin(now * 8)); lg.rectangle("line", fx0 - 1.5, fy0 - 1.5, size + 3, size + 3) end
      text(s, fx0 + size + 3 + floor(tw / 2), cy + floor((1 - e) * 6), small, 1, 1, B.timesColor(p.n))
      end
    end
  end
  if burst.got.holy then B.drawHolyBurst(burst.got.holy) end
end
-- 신수 확정 연출: 어두워진 네 기둥 한가운데에 신수(테두리 = 등급) + 등급·이름 · ×조각 수
function B.drawHolyBurst(q)
  local t = now - burst.start - HOLY_AT
  if t < 0 then return end
  local e = min(1, t / POP)
  local d, frame = R.HOLY[q.h], GRADE_FRAME[q.grade]
  local top, bot = cTOP[1], cBOTTOM[1]
  local cx = floor((cTOP[1][1] + cTOP[4][1] + cTOP[4][3]) / 2)
  local cy = floor((top[2] + bot[2] + bot[4]) / 2) + floor((1 - e) * 8)
  local size = 76
  local x, y = cx - size - 2, cy - floor(size / 2)
  if e < 1 then
    lg.setColor(frame[1], frame[2], frame[3], 1 - e)
    for k = 1, 8 do lg.rectangle("fill", floor(cx + DIRS[k][1] * (20 + e * 90)), floor(cy + DIRS[k][2] * (14 + e * 44)), 4, 4) end
  end
  lg.setColor(.1, .07, .05); lg.rectangle("fill", x - 1, y - 1, size + 2, size + 2)
  lg.setColor(frame); lg.rectangle("fill", x, y, size, size)
  lg.setColor(.16, .13, .2); lg.rectangle("fill", x + 3, y + 3, size - 6, size - 6)
  if d.art then
    local a = Art.get(d.art)
    local k = (size - 8) / max(a.w, a.h)
    lg.setColor(1, 1, 1); lg.draw(a.img, x + floor(size / 2), y + floor(size / 2), 0, k, k, a.cx, a.cy)
  else text(d.name, x + size / 2, y + size / 2, big, 2, 1, C.ink[d.element + 1]) end   -- 계절 동물은 그림이 아직 없다
  if q.grade == 4 then lg.setColor(1, .9, .5, .5 + .4 * sin(now * 8)); lg.rectangle("line", x - 1.5, y - 1.5, size + 3, size + 3) end
  local tx = cx + 44
  text(R.TIER_NAMES[q.grade], tx, cy - 24, big, 1, 1, frame)
  text(d.name, tx, cy - 4, big, 1, 1, C.paper)
  text(ui.memo("holyN", q.n, B.timesText), tx, cy + 21, big, 2, 1, q.n == 1 and C.paper or B.timesColor(q.n))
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
  local y = q[2] + down
  if not on then ui.box(q[1] - 4, y - 4, q[3] + 8, q[4] + 8, TEAL, 12, .45 + .4 * sin(now * 5)) end   -- 누를 수 있다고 깜박인다
  ui.box(q[1], y, q[3], q[4], on and TEAL or DEEP, 10)
  ui.box(q[1] + 8, y + 10, 64, 64, on and DEEP or { .12, .24, .25 }, 8)
  if d.art then local a = Art.get(d.art); local k = 60 / max(a.w, a.h); lg.setColor(1, 1, 1); lg.draw(a.img, q[1] + 40, y + 42, 0, k, k, a.cx, a.cy)
  else ui.text(d.name, q[1] + 8, y + 30, 64, "center", 24, C.ink[d.element + 1]) end
  local ink = on and ui.INK or C.paper
  ui.text(ui.memo("holyName", h, B.comboName), q[1] + 82, y + 14, q[3] - 86, "left", 24, ink)
  ui.text(ui.memo("holyGive", R.holyCount(g), B.holyGive), q[1] + 82, y + 46, q[3] - 86, "left", 24, on and ui.INK or TEAL)
end
function B.comboName(h) return (h <= 4 and "삼합 " or "방합 ") .. R.HOLY[h].name end
function B.holyGive(n) return "조각 ×" .. n end
-- 곱하기 색: ×2 노랑 · ×4 초록 · ×8 파랑 · ×16 보라(×10 확정이면 10으로 나눈 값으로 고른다), ×1은 한지색
local TIMES_COLOR = { [2] = PK.rgb(255, 214, 64), [4] = PK.rgb(110, 220, 90), [8] = PK.rgb(80, 150, 255), [16] = PK.rgb(190, 110, 255) }
function B.timesColor(n)
  local c = TIMES_COLOR[n]
  if not c and n % 10 == 0 then c = TIMES_COLOR[n / 10] end
  return c or C.paper
end
function B.timesText(n) return "×" .. n end

function B.draw(g)
  ui.button("pillars", nil, 0, 0, 720, 1280)      -- 판 밖을 누르면 닫는다
  ui.button("veil", nil, OX + 18, OY + 10, CW * 2 - 36, CH * 2 - 10)
  if burst.got then ui.button("burstOk", nil, 0, 0, 720, 1280) end   -- 연출 중에 누르면 끝까지 넘긴다(한번 더·그만하기 단추가 이 위에서 이긴다)
  -- 리롤을 다 써도 판을 흐리게 하지 않는다(2026-12-29 사용자 결정). 다이아가 모자라면 누를 때 알린다(main.lua)
  local counts = G.resonanceCounts(g.hand)
  lg.push("all"); lg.setCanvas(canvas); lg.clear(0, 0, 0, 0); lg.origin()
  lg.setLineStyle("rough"); lg.setLineWidth(1)
  blit(img(PIX .. "board"), 0, 0)
  -- 칸(누르는 자리를 먼저 깔아 알약·단추가 겹치는 곳에서 이긴다). 칸을 누르면 그 칸 하나만 리롤
  for i = 1, 4 do
    local c = g.hand[i]
    if c >= 0 then
      local h0 = hit("rerollCell", i * 10, cTOP[i], 0, 1)
      local h1 = hit("rerollCell", i * 10 + 1, cBOTTOM[i], 0, 1)
      local bt = burstAt(i)
      local shake = bt >= 0 and bt < SHAKE and floor(sin(bt * 90) * 2 + .5) or 0   -- 터지기 전 제자리 흔들림(칸 단위)
      if shake ~= 0 then lg.push(); lg.translate(shake, 0) end
      tile(i, 0, c, cTOP[i]); tile(i, 1, c, cBOTTOM[i])
      if shake ~= 0 then lg.pop() end
      HOVER[i * 2 - 1], HOVER[i * 2] = h0, h1
    end
  end
  -- 빛 테는 칸을 모두 깐 뒤에 그린다(다음 기둥 칸이 오른쪽 테를 덮지 않게)
  -- 삼합·방합이 서면 단추를 켜지 않아도 그 세 지지에 청록 빛(숨 쉬듯), 켜면 환하게 그대로. 세 기둥이 돌아가는 동안은 쉰다
  local h, set, mid = not burst.got and combo(g) or nil, nil, 0
  if h then
    set = R.HOLY[h].set
    local k = 0
    for i = 1, 4 do
      if inSet(g.hand[i], set) then
        if pillarBusy(i) then set = nil; break end
        k = k + 1
        if k == 2 then mid = i end
      end
    end
    -- 가운데 기둥에 ×n 딱지가 있으면 딱지 없는 기둥으로 옮긴다(셋 다 공명이면 ×n 위에 얹는다)
    if set and G.resonates(g.hand[mid]) then
      for i = 1, 4 do if inSet(g.hand[i], set) and not G.resonates(g.hand[i]) then mid = i; break end end
    end
  end
  local breath = g.holyPick and 1 or .8 + .2 * sin(now * 3.2)
  for i = 1, 4 do
    local c = g.hand[i]
    if c >= 0 and not burst.got then
      local h0, h1 = HOVER[i * 2 - 1], HOVER[i * 2]
      if not pillarBusy(i) then
        local join = set and inSet(c, set)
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
  -- 공명·등급 딱지(그 기둥이 연출 중이면 그리지 않는다). 삼합·방합 이름 딱지는 ×n 딱지가 있으면 그 위에
  for i = 1, 4 do
    local c = g.hand[i]
    if c >= 0 and not pillarBusy(i) and not burst.got then
      local up = 0
      if G.resonates(c) then
        resBadge(cRES[i])
        local n = min(counts[c % 12 + 1], 4)
        if n >= 1 and not g.holyPick then tierBadge(cMULT[i], n, C.paper); up = cMULT[i][4] + 1 end
      end
      if set and mid == i then comboBadge(cTIER[i], h, up > 0 and up or 3) end
    end
  end
  -- 알약·단추
  for i = 1, 4 do
    if g.hand[i] >= 0 then pill(i, g.hand[i]) end
    woodButton("reroll", i, cCOLUMN[i], "column", "column")
  end
  woodButton("rerollAll", nil, cALL, "reroll", "all")
  woodButton("rerollRow", 0, cSTEMS, "swap", "row")
  woodButton("rerollRow", 1, cBRANCHES, "swap", "row")
  if burst.got then                               -- 확정 뒤(2026-12-30 사용자 결정): 비용·확정 자리에 왼쪽 한번 더 · 오른쪽 그만하기
    local q = cCOST
    local down = hit("boardAgain", nil, q, 12) and 2 or 0
    blit(IMG.again, q[1], q[2] + down)
    if g.many then                                 -- ×10 뽑기로 연 판이면 한번 더 위에 ×10(다시 ×10으로 뽑는다)
      text("×10", q[1] + q[3] / 2, q[2] + down + 9, small, 1, 1, C.againText)
      text("한번 더", q[1] + q[3] / 2, q[2] + down + (q[4] - 3) / 2 + 6, big, 1, 1, C.againText)
    else text("한번 더", q[1] + q[3] / 2, q[2] + down + (q[4] - 3) / 2, big, 1, 1, C.againText) end
    q = cCONFIRM
    down = hit("boardStop", nil, q, 12) and 2 or 0
    blit(IMG.confirm, q[1], q[2] + down)
    text("그만하기", q[1] + q[3] / 2, q[2] + down + (q[4] - 3) / 2, big, 1, 1, C.paper)
  else
    -- 리롤 비용 칸(판 바로 밑)
    local r = cCOST
    blit(IMG.cost, r[1], r[2])
    -- ×1·×10은 판을 열기 전 뽑기 화면에서 고른다(2026-12-30 사용자 결정). 여기는 리롤 비용만
    local vy = r[2] + floor(r[4] / 2)
    local cost = R.rollCost(g)
    local free = cost == 0                          -- 무료가 남으면 "무료 n", 다 쓰면 다이아 + 비용
    if free then text(ui.memo("free", g.freeRolls, B.freeText), r[1] + r[3] / 2, vy, big, 1, 1, C.free)
    else
      local s = ui.memo("cost", cost, tostring)
      local w = IMG.gem:getWidth() + 3 + big:getWidth(s)
      local x = r[1] + floor((r[3] - w) / 2)
      blit(IMG.gem, x, vy - 6)
      text(s, x + IMG.gem:getWidth() + 3 + big:getWidth(s) / 2, vy, big, 1, 1, g.luck >= cost and C.paid or C.warn)
    end
    -- 확정 단추: 누르면 지금 명식을 쓰고 닫는다(확정 없이 판 밖을 누르면 되돌린다)
    local q = cCONFIRM
    local down = hit("confirm", nil, q, 12) and 2 or 0
    blit(IMG.confirm, q[1], q[2] + down)
    text("확정", q[1] + q[3] / 2, q[2] + down + (q[4] - 3) / 2, big, 1, 1, C.paper)
  end
  if burst.got then B.drawBurst() end
  lg.pop()                                         -- 캔버스·변환을 되돌리고 2배로 올린다
  lg.setColor(1, 1, 1); lg.draw(canvas, OX, OY, 0, 2, 2)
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
  lg.push("all"); lg.setCanvas(canvas); lg.clear(0, 0, 0, 0); lg.origin()
  lg.setLineStyle("rough"); lg.setLineWidth(1)
  local pw, ph = IMG.pickPanel:getWidth(), IMG.pickPanel:getHeight()
  local px, py = floor((CW - pw) / 2), floor((CH - ph) / 2)
  ui.button("veil", nil, OX + px * 2, OY + py * 2, pw * 2, ph * 2)
  blit(IMG.pickPanel, px, py)
  text("명식 뽑기", px + pw / 2, py + 26, big, 2, 1, C.resonance)
  local bw, bh = IMG.confirm:getWidth(), IMG.confirm:getHeight()
  for k = 1, 2 do
    local q = PICK[k]
    q[1], q[2], q[3], q[4] = floor(CW / 2) + (k == 1 and -bw - 8 or 8), py + ph - bh - 16, bw, bh
    local down = hit("drawPick", k == 1 and 1 or 10, q, 12) and 2 or 0
    blit(IMG.confirm, q[1], q[2] + down)
    local cx = q[1] + q[3] / 2
    local a = g.gold >= R.drawCost(k == 2) and 1 or .45          -- 금전이 모자라면 흐리게
    text(PICK_LABEL[k], cx, q[2] + down + (q[4] - 3) / 2 - 6, big, 1, 1, C.paper, a)
    local s = PICK_COST[k]
    local w = IMG.coin:getWidth() + 3 + small:getWidth(s)
    local x = floor(cx - w / 2)
    blit(IMG.coin, x, q[2] + down + q[4] - 17, 1, a)
    text(s, x + IMG.coin:getWidth() + 3 + small:getWidth(s) / 2, q[2] + down + q[4] - 11, small, 1, 1, C.resonance, a)
  end
  lg.pop()
  lg.setColor(1, 1, 1); lg.draw(canvas, OX, OY, 0, 2, 2)
end
-- 규칙 설명서(2026-12-30 사용자 요청): 판 위 느낌표 단추를 누르면 뜨고, 아무 곳이나 누르면 닫힌다
B.help, B.page = false, 1                         -- 1 = 동물 조각, 2 = 삼합·방합
local HELP_LINES = {                              -- { 글자, 색 이름 } 색: g 금 · c 한지 · d 흐림
  { "명식판 규칙", "g" },
  { "확정하면 기둥마다 띠 동물 조각", "c" },
  { "공명 = 천간·지지 오행이 같은 기둥", "d" },
  { "공명 아님: 새끼 조각 1개", "c" },
  { "공명 기둥 조각: 같은 띠 공명 수만큼", "c" },
  { "1개 ×2 · 2개 ×4 · 3개 ×8 · 4개 ×16", "g" },
  { "예) 용 공명 기둥 2개 → 두 기둥 모두 ×4", "d" },
  { "", "c" },
  { "공명 개수에 따른 등급 소환 확률", "c" },
}
local HELP_TAIL = {
  { "음양 뒤집기: 무료", "c" },
}
local HELP_HEAD = { "공명", "새끼", "성체", "왕", "영수" }
local HELP_ODDS = {}                              -- B.init에서 R.GRADE_ODDS로 한 번 만든다
local function pct(v) return v % 10 == 0 and (v / 10) .. "%" or ("%.1f%%"):format(v / 10) end
local HX, HY, HW = 20, 384, 680
local HOLY_LINES = {                              -- 둘째 쪽: 삼합·방합
  { "삼합·방합 규칙", "g" },
  { "띠 셋이 모이면 왼쪽 위 단추가 뜸", "c" },
  { "켜고 확정: 네 기둥 대신 신수 조각", "c" },
  { "끄고 확정: 원래대로 동물 조각", "d" },
  { "청룡 亥卯未 · 주작 寅午戌", "c" },
  { "백호 巳酉丑 · 현무 申子辰", "c" },
  { "봄 寅卯辰 · 여름 巳午未", "c" },
  { "가을 申酉戌 · 겨울 亥子丑", "c" },
  { "조각 수: 판 전체 공명 수만큼", "c" },
  { "0~4개: ×1 · ×2 · ×4 · ×8 · ×16", "g" },
  { "공명 개수에 따른 신수 등급 확률", "c" },
}
local HOLY_ODDS = {}
local PAGES = { "동물 조각", "삼합·방합" }
function B.drawHelp()
  local GOLDC, DIMC = { .97, .77, .34 }, { .62, .61, .68 }
  local holy = B.page == 2
  local lines, odds, first = holy and HOLY_LINES or HELP_LINES, holy and HOLY_ODDS or HELP_ODDS, holy and 0 or 1
  local n = #lines + (holy and 0 or #HELP_TAIL) + 6 - first
  ui.panel(HX, HY, HW, n * 44 + 100, 1)
  for k = 1, 2 do                                 -- 쪽 고르기
    local bx, on = HX + 24 + (k - 1) * 320, (B.page == 2) == (k == 2)
    ui.button("helpPage", k, bx, HY + 8, 312, 68)
    ui.box(bx, HY + 16, 312, 48, on and GOLDC or { .2, .19, .27 }, 10)
    ui.text(PAGES[k], bx, HY + 28, 312, "center", 24, on and ui.INK or DIMC)
  end
  local y = HY + 86
  for _, l in ipairs(lines) do
    ui.text(l[1], HX + 24, y, HW - 48, l[2] == "g" and "center" or "left", 24, l[2] == "g" and GOLDC or l[2] == "d" and DIMC or nil)
    y = y + 44
  end
  for r = first - 1, 4 do                         -- 표: 첫 줄 머리, 그다음 공명 1~4개(삼합·방합은 0개부터)
    for k = 1, 5 do
      local s = r == first - 1 and HELP_HEAD[k] or odds[r][k]
      ui.text(s, HX + 24 + (k - 1) * 126, y, 120, "center", 24, r == first - 1 and GOLDC or k == 1 and DIMC or nil)
    end
    y = y + 44
  end
  if not holy then for _, l in ipairs(HELP_TAIL) do ui.text(l[1], HX + 24, y, HW - 48, "left", 24); y = y + 44 end end
end
local HELP_BTN = { 316, 280, 88, 88 }           -- 명식판 정가운데 위(2026-12-30 사용자 요청으로 크게)
function B.drawHelpButton()
  local q = HELP_BTN
  local down = ui.button("boardHelp", nil, q[1] - 8, q[2] - 8, q[3] + 16, q[4] + 16) and 4 or 0
  ui.box(q[1] - 4, q[2] - 4 + down, q[3] + 8, q[4] + 8, { .97, .93, .83 }, 46)   -- 하얀 테두리
  ui.box(q[1], q[2] + down, q[3], q[4], { .97, .77, .34 }, 44)
  ui.text("!", q[1], q[2] + down + 14, q[3], "center", 72, ui.INK)
end
function B.freeText(v) return "무료 " .. v end
function B.allText(v) return ("×%.2f"):format(v) end

function B.init(t)
  ui = t
  HOLY_ODDS[0] = { "0개", "100%", "0%", "0%", "0%" }
  for r = 1, 4 do
    local o = R.GRADE_ODDS[r]
    HELP_ODDS[r] = { r .. "개", pct(o[1]), pct(o[2]), pct(o[3]), pct(o[4]) }
    o = R.HOLY_ODDS[r]
    HOLY_ODDS[r] = { r .. "개", pct(o[1]), pct(o[2]), pct(o[3]), pct(o[4]) }
  end
  small = lg.newFont("assets/fonts/Galmuri11.ttf", 12, "mono"); small:setFilter("nearest", "nearest")
  big = lg.newFont("assets/fonts/neodgm.ttf", 16, "mono"); big:setFilter("nearest", "nearest")
  big:setFallbacks(small)
  canvas = lg.newCanvas(CW, CH); canvas:setFilter("nearest", "nearest")
  img(PIX .. "board"):setFilter("nearest", "nearest")
  for v = 1, 12 do img(ANIMAL[v]):setFilter("nearest", "nearest") end
  -- 코드로 칠하는 부품: 칸(오행 × 음양 × 천간·지지 크기), 빛 테, 알약, 딱지, 단추, 아이콘, 태극, 비용 칸
  local tw, th, bh = cTOP[1][3], cTOP[1][4], cBOTTOM[1][4]
  IMG.tile = {}
  for e = 1, 5 do
    IMG.tile[e] = {}
    for k = 1, 2 do IMG.tile[e][k] = { PK.tile(tw, th, FACE_COLOR[e][k]), PK.tile(tw, bh, FACE_COLOR[e][k]) } end
  end
  local gold, teal = PK.rgb(255, 214, 110), C.divine
  IMG.glow = { PK.glow(tw + 4, th + 4, gold), PK.glow(tw + 4, bh + 4, gold) }
  IMG.divine = { PK.glow(tw + 4, th + 4, teal), PK.glow(tw + 4, bh + 4, teal) }
  local pw, ph = cPILL[1][3], cPILL[1][4]
  IMG.pill = { PK.capsule(pw, ph, PK.rgb(150, 96, 46), PK.rgb(222, 170, 96)), PK.capsule(pw, ph, PK.rgb(30, 56, 104), PK.rgb(98, 140, 200)) }
  IMG.taegeuk = PK.taegeuk(ph - 3, PK.rgb(250, 240, 214), PK.rgb(30, 44, 86), PK.rgb(28, 20, 16))
  -- 딱지는 글자 폭 + 14칸, 높이 15칸(글자 11칸 + 위아래 테)으로 다시 잡는다(가운데는 그대로)
  local function fitBadge(r, s)
    local w, h = small:getWidth(s) + 14, 15
    r[1], r[2], r[3], r[4] = floor(r[1] + (r[3] - w) / 2 + .5), floor(r[2] + (r[4] - h) / 2 + .5), w, h
  end
  for i = 1, 4 do
    fitBadge(cTIER[i], "방합 여름")
    local w, h = PK.width(PK.RESONANCE) + 14, 15                -- 공명 딱지: 높이는 그대로, 글자만 작게
    local r = cRES[i]
    r[1], r[2], r[3], r[4] = floor(r[1] + (r[3] - w) / 2 + .5), floor(r[2] + (r[4] - h) / 2 + .5), w, h
    -- ×2·×4·×8 딱지는 공명 딱지와 같은 크기로, 조합 딱지 자리 가운데에(2026-12-29 사용자 결정)
    local t = cTIER[i]
    cMULT[i] = { floor(t[1] + (t[3] - w) / 2 + .5), t[2], w, h }
  end
  local shadow = { C.letterShadow[1], C.letterShadow[2], C.letterShadow[3], .7 }
  IMG.res = PK.capsule(cRES[1][3], cRES[1][4], PK.rgb(70, 40, 22), PK.rgb(232, 186, 92))
  IMG.resOff = PK.capsule(cRES[1][3], cRES[1][4], PK.rgb(40, 30, 24), PK.rgb(120, 100, 76))   -- 안 고른 ×1·×10
  IMG.resText = PK.icon(PK.RESONANCE, C.resonance, shadow)
  IMG.yang = PK.icon(PK.YANG, C.letter, shadow)
  IMG.tier = {}
  for n = 1, 4 do IMG.tier[n] = PK.capsule(cMULT[1][3], cMULT[1][4], PK.shade(TIER_COLOR[n], .4), TIER_COLOR[n]) end
  IMG.combo = PK.capsule(cTIER[1][3], cTIER[1][4], PK.shade(teal, .35), teal)
  IMG.wood = { column = PK.wood(cCOLUMN[1][3], cCOLUMN[1][4], 2), all = PK.wood(cALL[3], cALL[4], 2), row = PK.wood(cSTEMS[3], cSTEMS[4], 2) }
  local cream, ink = PK.rgb(255, 238, 196), PK.rgb(60, 32, 14)
  IMG.reroll, IMG.swap, IMG.column = PK.icon(PK.REROLL, cream, ink), PK.icon(PK.SWAP, cream, ink), PK.icon(PK.COLUMN, cream, ink)
  IMG.cost = PK.panel(cCOST[3], cCOST[4], 6, PK.rgb(28, 22, 18, 240), PK.rgb(201, 158, 82))
  IMG.coin = PK.glyph(PK.COIN, { k = PK.rgb(28, 20, 16), w = { 1, .93, .62 }, g = { .95, .75, .32 }, d = { .72, .5, .18 } })
  IMG.gem = PK.glyph(PK.GEM, { k = PK.rgb(28, 20, 16), w = { .94, 1, 1 }, c = { .55, .88, .98 }, b = { .3, .66, .94 }, d = { .18, .44, .78 } })
  IMG.confirm = PK.wood(cCONFIRM[3], cCONFIRM[4], 3, C.lacquer, C.lacquerEdge)
  IMG.pickPanel = PK.panel(260, 110, 6, PK.rgb(28, 22, 18, 240), PK.rgb(201, 158, 82))   -- 명식 뽑기 판
  IMG.again = PK.wood(cCOST[3], cCOST[4], 3, PK.rgb(250, 204, 48), PK.rgb(170, 120, 18))   -- 한번 더: 노란 바탕
  C.againText = PK.rgb(20, 16, 12)                                                          -- 검정 글씨
end

return B
