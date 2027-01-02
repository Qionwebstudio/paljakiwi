-- 십이지 창의 동물 목록(2027-01-01 사용자 결정): 가진 동물을 등급마다 한 장씩 센 차례로 왼쪽 위부터, 아직 없는 동물은 그 뒤에.
-- 카드 바탕은 등급 색을 진하게 칠한다(2027-01-02 사용자 결정). 없는 동물도 따로 나누지 않고 이어서 놓으며, 어둡게 하고 "미보유"만 적는다.
-- 위아래로 끌거나 마우스 바퀴로 넘긴다. 카드를 누르면 동물 창(pick), 조각 교환 중이면 10 → 1 교환(swapPiece). arg = 등급 × 100 + 동물 번호
-- 카드를 아래 동물 칸으로 끌면 바로 넣거나 바꾼다(2027-01-01 사용자 요청): 잠깐 누르고 있거나, 옆으로 끌거나, 목록 아래로 나가면 들린다(teamstrip.lua carry).
-- 차례는 rules.lua(R.roster)가 정하고, 여기는 그리기와 손짓만 한다.
local G = require("src.saju.ganji")
local R = require("src.game.rules")
local Art = require("src.view.art")
local lg = love.graphics
local floor, min, max, abs, sin = math.floor, math.min, math.max, math.abs, math.sin
local L = { scroll = 0 }
local K
local X, W = 20, 660                              -- 카드 줄의 왼쪽·너비(오른쪽은 넘김 막대)
local N, CW, CH, PX, PY = 5, 126, 184, 133, 192   -- 한 줄 다섯 장, 카드 크기, 간격
local DRAG, HOLD = 14, .2                         -- 이만큼 움직이면 끌기 · 이만큼(초) 가만히 누르면 들기
local top, high = 0, 0                            -- 보이는 곳(그리는 좌표)
local list, seen, seenAt = {}, nil, -9
local tall = 0
local T = { on = false }
local KEY = {}
local INK = { 0, 0, 0 }                            -- 카드 왼쪽 위 한자의 색(매번 새 표를 만들지 않게)
for i = 1, 100 do KEY[i] = { "alLv" .. i, "alNm" .. i, "alSh" .. i } end

-- 카드 바탕 그림(처음에 한 번만 만든다): 등급 다섯 × 가짐·없음. 짙은 테두리 · 밝은 안테두리 · 등급 색과 열두 갈래 빛살 · 아래 이름 칸
local DEEP = { { .86, .66, .36 }, { .42, .76, .16 }, { .13, .46, .98 }, { .60, .22, .94 }, { .05, .70, .70 } }      -- 새끼 모래빛 · 성체 초록 · 왕 파랑 · 영수 보라 · 신수 청록
local FOOT, DENSE = 110, 2                         -- 이름 칸이 시작하는 높이 · 화면 한 칸에 그림 두 칸
local face = {}
local function bake(c, own)
  local w, h, r = CW, CH - 8, 13
  local d = love.image.newImageData(w * DENSE, h * DENSE)
  d:mapPixel(function(px, py)
    local x, y = (px + .5) / DENSE, (py + .5) / DENSE
    local qx, qy = max(abs(x - w / 2) - w / 2 + r, 0), max(abs(y - h / 2) - h / 2 + r, 0)
    local inn = r - math.sqrt(qx * qx + qy * qy)     -- 가장자리에서 안쪽으로 들어온 길이
    if qx == 0 or qy == 0 then inn = min(w / 2 - abs(x - w / 2), h / 2 - abs(y - h / 2)) end
    local a = max(0, min(1, inn * DENSE + .5))
    if a == 0 then return 0, 0, 0, 0 end
    local lift                                       -- 1이면 등급 색 그대로, 크면 하양 쪽으로, 작으면 어둡게
    if inn < 2.5 then lift = .26
    elseif inn < 5 then lift = y > FOOT and 1.1 or 1.5
    elseif y >= FOOT then lift = y < FOOT + 2 and 1.45 or .5
    else
      local dx, dy = x - w / 2, y - 62
      local far = math.sqrt(dx * dx + dy * dy)
      local ray = math.atan2(dy, dx) * 12 / math.pi
      lift = .86 + max(0, 1 - far / 74) * .5 + (floor(ray + .5) % 2 == 0 and .07 or 0)
    end
    local m, n, o = c[1], c[2], c[3]
    if lift > 1 then local k = lift - 1; m, n, o = m + (1 - m) * k, n + (1 - n) * k, o + (1 - o) * k
    else m, n, o = m * lift, n * lift, o * lift end
    if not own then local k = .5; m, n, o = (m * .8 + .06) * k + .05, (n * .8 + .06) * k + .04, (o * .8 + .06) * k + .05 end
    return m, n, o, a
  end)
  local im = lg.newImage(d); im:setFilter("linear", "linear")
  return im
end
function L.init(kit)
  K = kit
  for t = 1, 5 do face[t] = { [true] = bake(DEEP[t], true), [false] = bake(DEEP[t], false) } end
end
local function color(c, a) c = K.skin.fill(c); lg.setColor(c[1], c[2], c[3], a or 1) end
function L.reset() L.scroll, seen = 0, nil end
function L.at(i) return list[i] end                -- i번째 카드(확인용)
function L.stale() seen = nil end                  -- 레벨업·교환 뒤 바로 다시 줄 세운다
local function limit() return max(0, tall - high) end
local function nameOf(c)
  local h = R.holyOf(c.a)
  return h and R.HOLY[h].name or R.TIER_NAMES[c.t] .. " " .. G.animalNames[c.a + 1]
end
local function spot(i) return X + (i - 1) % N * PX, floor((i - 1) / N) * PY + 8 end      -- i번째 카드 자리(목록 위에서부터)
-- 초상화는 그림 칸의 아래 가운데, 레벨은 오른쪽 위에 조금 작게(2027-01-02 사용자 결정). 강화 화살표와 금빛 +는 레벨을 가리지 않게 조각 막대 오른쪽 끝에
local function card(g, i, c, x, y, swap)
  local h, t, el = R.holyOf(c.a), c.t, K.ELEMENT[R.element(c.a) + 1]
  local n = h and g.holy[h] or g[R.SH[t]][c.a + 1]
  local need = R.shardNeed(c.lv)
  -- 누르는 자리는 보이는 만큼만
  local y0, y1 = max(y, top), min(y + CH, top + high)
  if y1 > y0 then K.button(swap and "swapPiece" or "pick", t * 100 + c.a, x, y0, CW, y1 - y0) end
  lg.setColor(1, 1, 1); lg.draw(face[h and 5 or t][c.own], x, y, 0, 1 / DENSE, 1 / DENSE)
  if not c.own then lg.setColor(.56, .53, .58) end                                -- 아직 없는 동물은 어둡게
  if not K.portrait.draw(c.a, t, x + CW / 2, y + 103) then Art.center(K.face(c.a, t), x + CW / 2, y + 56, 92) end
  local pen, dim = K.skin.pen(el), c.own and 1 or .6                              -- 왼쪽 위: 한지 동그라미에 오행 색 글자
  lg.setColor(.16, .09, .06); lg.circle("fill", x + 21, y + 21, 16, 32); lg.setColor(1 * dim, .96 * dim, .87 * dim); lg.circle("fill", x + 21, y + 21, 13.5, 32)
  INK[1], INK[2], INK[3] = pen[1] * dim, pen[2] * dim, pen[3] * dim
  if h then K.skin.setFont(K.small); lg.setColor(INK); K.skin.printf(G.elementHanja[R.element(c.a) + 1], x + 1, y + 9, 40, "center")
  else K.branch(c.a, x + 21, y + 21, 21, INK) end                                -- 명식판과 같은 붓글씨
  if c.own then K.outlined(K.memo(KEY[i][1], c.lv, K.level), x, y + 11, CW - 13, "right", 22, K.CREAM) end
  K.skin.setFont(K.small); if c.own then lg.setColor(1, .98, .92) else lg.setColor(.72, .69, .72) end
  K.skin.printf(K.memo(KEY[i][2], t * 100 + c.a, function() return nameOf(c) end), x - 10, y + 115, CW + 20, "center")
  -- 모은 조각
  if swap then
    local can = not h and R.canExchange(g, c.a, t)
    K.bar(x + 8, y + 138, CW - 16, 28, can and 1 or 0, K.GOLD)
    K.outlined(K.memo(KEY[i][3], -n * 10 - t, function() return (h or t > 3) and "-" or n .. "/" .. R.EXCHANGE end), x, y + 140, CW, "center", 22, can and K.CREAM or K.PALE)
  elseif not c.own then
    K.outlined("미보유", x, y + 141, CW, "center", 24, K.CREAM)
  else
    K.bar(x + 8, y + 138, CW - 16, 28, n / need, K.GOLD)
    K.outlined(K.memo(KEY[i][3], n * 1000 + need, function() return n .. "/" .. need end), x, y + 140, CW, "center", 22, K.CREAM)
  end
  if R.usedAt(g, c.a, t) then lg.setColor(.95, .6, .05); K.pframe(x - 2, y - 2, CW + 4, CH - 4, 12, 4) end      -- 팀에 있음
  if K.glow(c.a, t) > 0 then color(K.GOLD, .5 * K.glow(c.a, t)); K.prect(x, y, CW, CH - 8, 10) end
  local up = h and R.canHolyUp(g, h) or not h and (R.canUpgrade(g, c.a, t) or c.own and R.canPromote(g, c.a, t))
  if up then K.arrow(x + CW - 18, y + 152 + floor(sin(K.time() * 5) * 2 + .5) * 2, 12)
  elseif h and R.tradeMax(g, h) > 0 then           -- 왕 조각 셋이 다 있다: 금빛 +
    lg.setColor(.25, .12, .05); K.prect(x + CW - 36, y + 138, 28, 28, 6); color(K.GOLD); K.prect(x + CW - 32, y + 149, 20, 6, 0); K.prect(x + CW - 25, y + 142, 6, 20, 0)
  end
end
-- 누르고 있는 카드를 들어 올린다
local function lift(far)
  if T.id ~= "pick" or not T.own then return false end
  T.on, L.scroll, L.v = false, T.from, nil
  K.strip().carry(T.arg, T.x, T.y, far)
  return true
end
-- element: 고른 오행(없으면 nil), y·h: 보이는 곳
function L.draw(g, element, y, h, swap)
  top, high = y, h
  if seen ~= (element or 0) or K.time() - seenAt > 1 and not T.on then
    R.roster(g, element, list)
    seen, seenAt = element or 0, K.time()
    local _, last = spot(#list)
    tall = last + PY
  end
  if T.on and T.far <= DRAG and K.time() - T.t > HOLD then lift(0) end
  if not T.on and L.v then                          -- 손을 뗀 뒤 미끄러지기
    L.scroll = L.scroll + L.v; L.v = abs(L.v) > .6 and L.v * .93 or nil
  end
  L.scroll = max(0, min(limit(), L.scroll))
  K.button("teamList", nil, X - 6, y, W + 24, h)
  color(K.INK); K.prect(X - 8, y - 4, W + 30, h + 8, 10)
  local sx, sy, sw, sh = lg.getScissor()
  local ax, ay = lg.transformPoint(X - 6, y); local ex, ey = lg.transformPoint(X + W + 20, y + h)
  lg.intersectScissor(ax, ay, max(0, ex - ax), max(0, ey - ay))
  for i = 1, #list do
    local cx, cy = spot(i)
    cy = y + cy - floor(L.scroll / 2 + .5) * 2
    if cy < y + h and cy + CH > y then card(g, i, list[i], cx, cy, swap) end
  end
  lg.setScissor(); if sx then lg.setScissor(sx, sy, sw, sh) end
  if limit() > 0 then                              -- 넘김 막대
    local bh = max(40, h * h / tall)
    color(K.LINE); K.prect(X + W + 6, y + 2, 8, h - 4, 4)
    color(K.EDGE); K.prect(X + W + 6, y + 2 + (h - 4 - bh) * L.scroll / limit(), 8, bh, 4)
  end
end

-- ── 손짓: 카드는 손을 뗄 때 정한다(누르기와 넘기기를 가르려고) ──
function L.press(id, arg, x, y, g)
  if id ~= "teamList" and id ~= "pick" and id ~= "swapPiece" then return false end
  T.on, T.id, T.arg, T.x0, T.x, T.y0, T.y, T.from, T.far, L.v = true, id, arg, x, x, y, y, L.scroll, 0, nil
  T.t, T.own = K.time(), id == "pick" and g and R.levelOf(g, arg % 100, floor(arg / 100)) > 0
  return true
end
function L.move(y, x)
  if not T.on then return false end
  local dx, dy, first = x and x - T.x0 or 0, y - T.y0, T.far <= DRAG
  T.v, T.x, T.y, T.far = T.y - y, x or T.x, y, max(T.far, abs(dy), abs(dx))
  if T.far > DRAG and (first and (abs(dx) > abs(dy) or dy > 0 and T.from <= 0) or y > top + high) and lift(T.far) then return true end
  if T.far > DRAG then L.scroll = max(0, min(limit(), T.from + T.y0 - y)) end
  return true
end
function L.release()                               -- → 할 일 이름, 값
  if not T.on then return nil end
  T.on = false
  if T.far > DRAG then L.v = T.v; return nil end
  if T.id ~= "teamList" then return T.id, T.arg end
end
function L.cancel() T.on = false end
function L.wheel(n) L.v = nil; L.scroll = max(0, min(limit(), L.scroll - n * 96)) end
return L
