-- 전장 아래 동물 칸의 손짓(2026-12-31 사용자 요청)
--  · 끌기: 동물을 다른 칸에 놓으면 자리를 바꾼다(대장 칸과 바꾸면 대장이 바뀐다). 소환 동물을 칸 밖에 놓으면 빠진다(2027-01-02 사용자 요청)
--  · 누르기: 칸 바로 위에 소환하지 않은 동물이 전투력 높은 차례로 왼쪽부터 가로로 나온다. 누르면 바로 바뀐다
--  · 프리셋 1~5: 동물 칸 바로 위 작은 숫자. 저장은 십이지 창의 "프리셋 저장"
-- 규칙은 rules.lua(R.swapSlots·R.bench·R.usePreset·R.savePreset), 여기는 그리기와 손짓만 한다.
local R = require("src.game.rules")
local Art = require("src.view.art")
local S = { slot = nil, list = {}, saving = false }     -- slot: 후보 줄을 연 칸, saving: 저장할 번호를 고르는 중
function S.levelText(v) return (v < 100 and "LV " or "LV") .. v end      -- 세 자리는 붙여 써서 옆 칸 글씨와 닿지 않게
local K
local W = 720
local floor, min, max, abs, sin = math.floor, math.min, math.max, math.abs, math.sin
local DRAG = 14                                    -- 이만큼 넘게 움직이면 누르기가 아니라 끌기
local CARD, PITCH, TOP, H = 84, 92, 966, 124       -- 후보 카드 크기·간격, 후보 줄 자리
local scroll = 0
local T = { on = false, id = nil, arg = 0, x0 = 0, y0 = 0, x = 0, y = 0, far = 0, scroll = 0, can = false }   -- 지금 누르고 있는 손가락(재사용)
local popK, popT = -1, -9                          -- 방금 바뀐 칸(0 = 모두) 반짝임
local NUM, KL, KP = {}, {}, {}
for n = 1, R.PRESETS do NUM[n] = tostring(n) end
for k = 1, 20 do KL[k], KP[k] = "bnL" .. k, "bnP" .. k end

function S.init(kit) K = kit end
local function color(c, a) c = K.skin.fill(c); love.graphics.setColor(c[1], c[2], c[3], a or 1) end

-- ── 후보 줄 ──
function S.open(g, k)
  S.list, scroll = R.bench(g, k), 0
  S.slot = #S.list > 0 and k or nil
  return S.slot ~= nil
end
function S.close() S.slot = nil end
function S.pop(k) popK, popT = k, K.time() end
local function frame()                             -- 줄의 왼쪽·너비: 누른 칸 가운데에 맞추되 화면 밖으로 나가지 않게
  local x, _, size = K.slotBox(S.slot)
  local w = min(W - 16, #S.list * PITCH + 16)
  return max(8, min(W - 8 - w, x + size / 2 - w / 2)), w
end
local function maxScroll() return max(0, #S.list * PITCH + 16 - (W - 16)) end
-- 칸 안 동물 그림. 칸보다 큰 영수는 칸 안쪽까지만 보인다
function S.portrait(art, x, y, size)
  local lg, cx, cy = love.graphics, x + size / 2, y + size / 2 - 6
  if max(art.w, art.h) <= size - 8 then Art.center(art, cx, cy, size - 9); return end
  local sx, sy, sw, sh = lg.getScissor()
  local ax, ay = lg.transformPoint(x + 4, y + 4); local ex, ey = lg.transformPoint(x + size - 4, y + size - 4)
  lg.intersectScissor(ax, ay, max(0, ex - ax), max(0, ey - ay))
  Art.center(art, cx, cy, size - 9)
  lg.setScissor(); if sx then lg.setScissor(sx, sy, sw, sh) end
end
-- 십이지 창에서는 화질 좋은 초상화(등급마다 크기가 다르다), 전장에서는 픽셀 그림. 작은 그림은 아래 레벨 글자에 덜 가리게 조금 올린다
local LIFT = { 26, 20, 11, 4, 4 }
function S.face(a, t, x, y, size)
  if K.window() and K.portrait.draw(a, t, x + size / 2, y + size - LIFT[t], size / 84 * .76) then return end
  S.portrait(K.face(a, t), x, y, size)
end
local function tile(a, t, x, y, size, alpha)       -- 동물 한 칸: 먹색 바탕 + 오행 색 테두리
  color(K.CARD, .95 * alpha); K.prect(x, y, size, size, 12)
  color(K.ELEMENT[R.element(a) + 1], alpha); K.pframe(x, y, size, size, 12, 4)
  love.graphics.setColor(1, 1, 1, alpha); S.face(a, t, x, y, size)
end
function S.draw(g)
  if not S.slot then return end
  local lg = love.graphics
  local x, w = frame()
  K.button("benchBack", nil, x, TOP - 4, w, H + 8)
  K.panel(x, TOP, w, H, .95)
  local bx, by, size = K.slotBox(S.slot)
  color(K.GOLD); K.pframe(bx - 4, by - 4, size + 8, size + 8, 14, 4)
  for pass = 1, 2 do                               -- 어느 칸 것인지 가리키는 세모(먹색 테두리)
    local e = pass == 1 and 4 or 0
    color(pass == 1 and K.INK or K.GOLD)
    for j = 0, 4 do K.prect(bx + size / 2 - 10 - e + j * 2, TOP + H + j * 2, 20 + e * 2 - j * 4, 2, 0) end
  end
  local sx, sy, sw, sh = lg.getScissor()
  local ax, ay = lg.transformPoint(x + 6, TOP); local ex, ey = lg.transformPoint(x + w - 6, TOP + H)
  lg.intersectScissor(ax, ay, max(0, ex - ax), max(0, ey - ay))
  for i = 1, #S.list do
    local c, cx = S.list[i], x + 12 + (i - 1) * PITCH - scroll
    local l, r = max(cx - 4, x), min(cx + CARD + 4, x + w)
    if r > l then
      K.button("bench", i, l, TOP - 4, r - l, H + 8)
      tile(c.a, c.t, cx, TOP + 8, CARD, 1)
      if T.on and T.id == "bench" and T.arg == i and T.far <= DRAG then color(K.GOLD); K.pframe(cx - 2, TOP + 6, CARD + 4, CARD + 4, 12, 4) end
      K.outlined(K.memo(KL[i], c.lv, S.levelText), cx - 10, TOP + CARD - 20, CARD + 20, "center", 24, K.CREAM)
      K.outlined(K.memo(KP[i], floor(c.power), K.number), cx - 4, TOP + CARD + 12, CARD + 8, "center", 22, K.GOLD)
    end
  end
  lg.setScissor(); if sx then lg.setScissor(sx, sy, sw, sh) end
end

-- ── 프리셋 1~5: 지금 팀과 같으면 금색, 저장돼 있으면 밝게, 비었으면 어둡게 ──
function S.presets(g, window)
  for n = 1, R.PRESETS do
    local x = (window and 56 or 188) + (n - 1) * 72   -- 전장에서는 화면 한가운데(2027-01-01 사용자 요청), 십이지 창에서는 저장 단추 왼쪽
    local dy = K.button("preset", n, x - 8, 1048, 72, 50) and 2 or 0
    local used = R.presetUsed(g, n)
    local on = used and R.presetOn(g, n)
    K.box(x, 1054 + dy, 56, 38, on and K.GOLD or used and K.CARD or K.INK, 8, used and 1 or .85)
    if not used then color(K.LINE); K.pframe(x, 1054 + dy, 56, 38, 8, 2) end
    K.text(NUM[n], x, 1057 + dy, 56, "center", 24, on and K.INK or used and K.CREAM or K.DIM)
    if window and S.saving then color(K.GOLD, .55 + .45 * sin(K.time() * 6)); K.pframe(x - 4, 1050, 64, 48, 10, 4) end
  end
  if window then                                   -- 저장: 누르고 번호를 고르면 지금 배치가 그 번호에 담긴다
    local dy = K.button("presetSave", nil, 448, 1046, 224, 52) and 2 or 0
    K.box(452, 1054 + dy, 212, 38, S.saving and K.GOLD or K.CARD, 8)
    K.text(S.saving and "몇 번에?" or "프리셋 저장", 452, 1057 + dy, 212, "center", 24, S.saving and K.INK or K.CREAM)
  end
end

-- ── 손짓: 칸·후보는 손을 뗄 때 정한다(누르기와 끌기를 가르려고) ──
local function slotAt(x, y)                        -- 놓은 자리의 칸(위아래로 넉넉하게)
  for k = 1, R.TEAM do
    local bx, by, s = K.slotBox(k)
    if x >= bx - 6 and x <= bx + s + 6 and y >= by - 90 and y <= by + s + 70 then return k end
  end
end
function S.press(g, id, arg, x, y)                 -- 여기서 맡으면 true
  if id ~= "preset" and id ~= "presetSave" then S.saving = false end
  if id ~= "slot" and id ~= "bench" and id ~= "benchBack" then S.close(); return false end
  T.on, T.id, T.arg, T.x0, T.y0, T.x, T.y, T.far, T.scroll = true, id, arg, x, y, x, y, 0, scroll
  T.can = id == "slot" and g.team[arg] >= 0
  return true
end
function S.move(x, y)
  if not T.on then return false end
  T.x, T.y, T.far = x, y, max(T.far, abs(x - T.x0), abs(y - T.y0))
  if T.id ~= "slot" and T.far > DRAG then scroll = max(0, min(maxScroll(), T.scroll + T.x0 - x)) end
  return true
end
function S.release()                               -- → 할 일 이름, 값
  if not T.on then return nil end
  T.on = false
  if T.id == "slot" then
    local to = slotAt(T.x, T.y)
    if T.far <= DRAG or to == T.arg and T.far < 40 then return "slot", T.arg end
    if T.can and to and to ~= T.arg then return "slotSwap", T.arg * 10 + to end
    if T.can and not to and T.arg > 1 then return "slotOut", T.arg end
  elseif T.id == "card" then                       -- 십이지 창 목록에서 든 동물: 칸에 놓으면 넣기, 그 자리에서 떼면 그냥 누른 것
    local to = slotAt(T.x, T.y)
    if T.far <= DRAG then return "pick", T.arg elseif to then return "cardPlace", T.arg * 10 + to end
  elseif T.id == "bench" and (T.far <= DRAG or maxScroll() == 0 and T.far < 40) then return "bench", T.arg end
end
function S.cancel() T.on = false end
-- 십이지 창의 카드를 들어 올린다(2027-01-01 사용자 요청): 그 뒤는 칸 끌기와 같다. arg = 등급 × 100 + 동물
function S.carry(arg, x, y, far)
  T.on, T.id, T.arg, T.can, T.x0, T.y0, T.x, T.y, T.far = true, "card", arg, true, x, y, x, y, far or 0
end
function S.carrying() return T.on and T.id == "card" and T.arg or nil end
function S.lifted(k) return T.on and T.id == "slot" and T.can and T.far > DRAG and T.arg == k end      -- 끌려 나간 칸인가
function S.drawDrag(g)
  if K.time() - popT < .45 then                    -- 방금 바뀐 칸 반짝
    for k = 1, R.teamOpen(g) do
      if popK == 0 or popK == k then
        local bx, by, s = K.slotBox(k)
        color(K.GOLD, 1 - (K.time() - popT) / .45); K.pframe(bx - 6, by - 6, s + 12, s + 12, 14, 6)
      end
    end
  end
  local held = S.carrying()
  if not (T.on and T.can and (held or T.far > DRAG)) then return end
  local to = slotAt(T.x, T.y)
  if held and not to then                          -- 들고 있는 동안: 넣을 수 있는 칸을 알려 준다
    for k = 1, R.teamOpen(g) do local bx, by, s = K.slotBox(k); color(K.GOLD, .5 + .4 * sin(K.time() * 6)); K.pframe(bx - 4, by - 4, s + 8, s + 8, 14, 4) end
  end
  if to and (held or to ~= T.arg) then                       -- 놓을 칸: 되면 금색, 안 되면 빨강
    local bx, by, s = K.slotBox(to)
    local c = to <= R.teamOpen(g) and not (not held and T.arg == 1 and g.team[to] < 0) and K.GOLD or K.RED
    color(c, .4); K.prect(bx, by, s, s, 12); color(c); K.pframe(bx - 6, by - 6, s + 12, s + 12, 14, 6)
  end
  local tx, ty = floor(T.x - 42), floor(T.y - 72)                -- 손가락에 가리지 않게 조금 위로
  tile(held and held % 100 or g.team[T.arg], held and floor(held / 100) or max(1, R.slotGrade(g, T.arg)), tx, ty, 84, .95)
  if not held and not to and T.arg > 1 then                     -- 칸 밖: 여기서 놓으면 빠진다
    color(K.RED); K.pframe(tx - 4, ty - 4, 92, 92, 14, 6)
    K.outlined("빼기", tx - 20, ty - 38, 124, "center", 24, K.RED)
  end
end

return S
