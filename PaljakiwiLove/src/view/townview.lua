-- 배꽃 마을의 모습(2027-01-02 사용자 결정): 집·장터·살림살이 자리, 나무 울타리(전에는 돌담), 걸어서 건너가는 포탈의 켜짐·꺼짐.
-- 그림은 tools/art/town_hanok.py · town_life.py · gate_sheet.py가 만든다. 한 칸 = 화면 2px
local Art = require("src.view.art")
local R = require("src.game.rules")
local M = require("src.game.map")
local lg = love.graphics
local floor, abs, max, min, sin, cos, sqrt, pi = math.floor, math.abs, math.max, math.min, math.sin, math.cos, math.sqrt, math.pi
local T = {}
local K                                            -- view.lua가 넘겨 주는 것: outlined, time, ELEMENT, CREAM, GOLD

-- ── 집과 살림살이 ── 자리는 마을 한가운데(M.HX, M.HY)에서 잰다. 길(왼쪽·위·동쪽)과 마당, 포탈 앞은 비운다
-- { x, y, 좌우 뒤집기, 그림, wide·tall = 둘레에서 나무·바위를 치우는 반너비·높이, flat = 그림자 안 깖(앞뜰째 그린 큰 집) }
local HX, HY = M.HX, M.HY
T.HOUSES = {
  { M.INN.x, M.INN.y, false, "town/inn", wide = 320, tall = 420, flat = true },                                  -- 주막
  { M.SMITH.x - 20, M.SMITH.y - 40, false, "town/forge", wide = 250, tall = 320, flat = true },                  -- 대장간
  { M.NPC.x + 20, M.NPC.y - 40, false, "town/board", wide = 220, tall = 280 },                                   -- 의뢰소
  { HX - 128, HY - 218, false, "town/fruit", wide = 150, tall = 220 }, { HX + 118, HY - 218, false, "town/cloth", wide = 150, tall = 220 },      -- 장터: 과일 · 옷감
  { HX - 400, HY - 400, false, "town/barn", wide = 190, tall = 260 }, { HX + 560, HY - 300, false, "town/giwa", wide = 200, tall = 280 },        -- 외양간 · 기와집
  { HX + 140, HY + 655, false, "town/mill", wide = 210, tall = 290 },                                            -- 물레방앗간
  { HX - 590, HY + 290, false, "town/choga" }, { HX + 455, HY + 345, true, "town/choga" }, { HX - 250, HY + 580, true, "town/choga" },
  { HX + 390, HY + 570, false, "town/umul", wide = 120, tall = 200 }, { HX - 62, HY + 540, false, "town/pear", wide = 130, tall = 240 },         -- 우물 · 정자나무
  { HX - 62, HY + 612, false, "town/table", wide = 110, tall = 130 },                                            -- 나무 아래 평상과 술상
  { HX - 500, HY + 455, false, "town/garden", wide = 130, tall = 170 }, { HX - 420, HY + 540, false, "town/stack", wide = 80, tall = 150 },       -- 텃밭 · 볏짚
  { HX - 445, HY + 300, false, "town/jars", wide = 90, tall = 140 }, { HX - 655, HY - 150, false, "town/cart", wide = 100, tall = 140 },          -- 장독대 · 달구지
  { HX + 470, HY + 455, false, "town/laundry", wide = 110, tall = 160 },                                         -- 빨랫줄
  { HX - 330, HY + 165, false, "town/lamp", wide = 60, tall = 170 }, { HX + 285, HY + 190, true, "town/lamp", wide = 60, tall = 170 },            -- 등불
  { HX + 232, HY - 480, false, "town/lamp", wide = 60, tall = 170 },
  { -1390, -300, false, "town/pavilion", wide = 190, tall = 300 },                                              -- 왼쪽 길가의 정자
  { HX - 735, HY - 60, false, "town/sotdae", wide = 80, tall = 170 }, { HX + 470, HY - 500, false, "town/sotdae", wide = 80, tall = 170 },        -- 마을 어귀 솟대
  { HX - 700, HY + 150, false, "field/jangseung", wide = 90, tall = 190 }, { HX + 740, HY + 190, true, "field/jangseung", wide = 90, tall = 190 } }   -- 마을 어귀 장승
for k = 1, #T.HOUSES do local h = T.HOUSES[k]; h.y = h[2]; h.home = true end
-- 집 둘레에는 나무·바위 같은 장식을 두지 않는다(집이 가려지거나 붙어 보이지 않게)
function T.nearHouse(x, y)
  for k = 1, #T.HOUSES do
    local h = T.HOUSES[k]
    local dy = y - h[2]
    if abs(x - h[1]) < (h.wide or 210) and dy > -(h.tall or 260) and dy < 130 then return true end
  end
  return false
end
function T.stands(g, order)                         -- 화면에 걸치는 집과 울타리를 발 순서에 끼운다
  for k = 1, #T.HOUSES do
    local h = T.HOUSES[k]
    if abs(h[1] - g.x) < 620 and h[2] - g.y > -720 and h[2] - g.y < 1180 then order[#order + 1] = h end
  end
  T.fence(g, order)
end

-- ── 나무 울타리 ── 걸을 수 있는 곳 가장자리(M.townWall)마다 말뚝을 박고, 이웃한 말뚝끼리 가로대 두 줄로 잇는다
local posts, rails, railImg, railQuad = {}, {}, nil, nil
local HIGH = { 58, 32 }                             -- 가로대 윗선의 땅에서 높이(말뚝의 새끼줄 자리)
-- 말뚝 사이 한 줄: 같은 높이로 이어지는 토막끼리 묶어 { x, y, 길이(칸) }
local function runs(x1, y1, x2, y2)
  local out, steep = {}, abs(y2 - y1) > abs(x2 - x1)
  if steep and y1 > y2 or not steep and x1 > x2 then x1, y1, x2, y2 = x2, y2, x1, y1 end
  local n = max(1, floor((steep and y2 - y1 or x2 - x1) / 2))
  local last
  for k = 0, n do
    local t = k / n
    local x, y = floor((x1 + (x2 - x1) * t) / 2 + .5) * 2, floor((y1 + (y2 - y1) * t) / 2 + .5) * 2
    if last and (steep and last.x == x or not steep and last.y == y) then last.n = last.n + 1
    else last = { x = x, y = y, n = 1 }; out[#out + 1] = last end
  end
  out.steep = steep
  return out
end
function T.buildFence()
  if not M.townWall then M.buildWalls() end
  local w, near = M.townWall, {}
  for k = 1, #w, 2 do posts[#posts + 1] = { fence = "post", x = floor(w[k] / 2 + .5) * 2, y = floor(w[k + 1] / 2 + .5) * 2, n = 0 } end
  for a = 1, #posts do
    for b = a + 1, #posts do
      local d = (posts[a].x - posts[b].x) ^ 2 + (posts[a].y - posts[b].y) ^ 2
      if d < 165 ^ 2 then near[#near + 1] = { d, a, b } end
    end
  end
  table.sort(near, function(p, q) return p[1] < q[1] end)
  for pass = 1, 2 do for _, v in ipairs(near) do    -- 가까운 것부터. 한 말뚝에 둘까지, 두 가로대가 너무 좁게 벌어지지 않게(지름길로 겹치지 않게). 두 번째 바퀴는 끊긴 끝을 옆 울타리에 붙인다
    local p, q = posts[v[2]], posts[v[3]]
    local ok = pass == 1 and p.n < 2 and q.n < 2 or pass == 2 and min(p.n, q.n) < 2 and max(p.n, q.n) < 3 and p.to ~= q and q.to ~= p
    for _, s in ipairs({ { p, q }, { q, p } }) do
      local o = s[1].to
      if ok and o then
        local ax, ay, bx, by = o.x - s[1].x, o.y - s[1].y, s[2].x - s[1].x, s[2].y - s[1].y
        if (ax * bx + ay * by) / sqrt((ax * ax + ay * ay) * (bx * bx + by * by)) > .35 then ok = false end
      end
    end
    if ok then
      p.n, q.n, p.to, q.to = p.n + 1, q.n + 1, p.to or q, q.to or p
      rails[#rails + 1] = { fence = "rail", x = (p.x + q.x) / 2, y = max(p.y, q.y) - .5, x1 = p.x, y1 = p.y, x2 = q.x, y2 = q.y, runs = runs(p.x, p.y, q.x, q.y) }
    end
  end end
  T.posts, T.rails = posts, rails
end
function T.fence(g, order)
  for pass = 1, 2 do
    local list = pass == 1 and rails or posts
    for k = 1, #list do
      local o = list[k]
      if abs(o.x - g.x) < 460 and o.y - g.y > -720 and o.y - g.y < 830 then order[#order + 1] = o end
    end
  end
end
-- 땅에 지는 그림자(땅 캔버스에)
function T.shade(g, c)
  lg.setColor(c)
  for k = 1, #T.HOUSES do
    local h = T.HOUSES[k]
    if not h.flat and abs(h[1] - g.x) < 620 and h[2] - g.y > -720 and h[2] - g.y < 1180 then
      local a = Art.field(h[4]); local w = a.ow or a.w
      lg.ellipse("fill", h[1], h[2] - 2, w * .95, max(6, w * .24))
    end
  end
  lg.setLineWidth(14)
  for k = 1, #rails do
    local o = rails[k]
    if abs(o.x - g.x) < 560 and o.y - g.y > -760 and o.y - g.y < 1140 then lg.line(o.x1 + 8, o.y1, o.x2 + 8, o.y2) end
  end
end
function T.draw(o)
  lg.setColor(1, 1, 1)
  if o.home then
    local a = Art.field(o[4])
    Art.stand(a, o[1], o[2], Art.fixed(a, 0), o[3])
  elseif o.fence == "post" then
    local a = Art.field("town/post")
    lg.draw(a.img, o.x - a.cx * 2, o.y - a.h * 2 + 2, 0, 2, 2)
  else
    local list = o.runs
    for r = 2, 1, -1 do
      for k = 1, #list do
        local s = list[k]
        railQuad:setViewport((s.x / 2) % 4, 0, s.n, 6)
        if list.steep then lg.draw(railImg, railQuad, s.x + 6, s.y - HIGH[r], pi / 2, 2, 2)      -- 세로로 뻗은 울타리: 가로대를 세워 그린다
        else lg.draw(railImg, railQuad, s.x, s.y - HIGH[r], 0, 2, 2) end
      end
    end
  end
end

-- ── 걸어서 건너가는 포탈 ── 켜짐 = 도는 푸른 소용돌이와 떠오르는 빛, 꺼짐 = 식은 회색 문에 쇠사슬과 자물쇠
T.GW, T.GH, T.GX, T.GFOOT = 84, 104, 42, 98          -- gate_sheet.py의 칸·기준점
local gateImg, gateQuad = nil, {}
function T.gate(x, y, on)
  local t = K.time()
  lg.setColor(1, 1, 1)
  lg.draw(gateImg, gateQuad[on and floor(t * 12) % 12 + 1 or 13], floor(x / 2 + .5) * 2, floor(y / 2 + .5) * 2, 0, 2, 2, T.GX, T.GFOOT)
  if not on then return end
  for k = 1, 9 do                                    -- 떠오르는 빛 조각
    local up = (t * .45 + k * .37) % 1
    local a = k * 2.4 + t * .8
    local s = up < .55 and 6 or 4
    if k % 3 == 0 then lg.setColor(1, 1, 1) else lg.setColor(.5, .8, 1) end
    lg.rectangle("fill", floor((x + cos(a) * (64 - up * 20)) / 2 + .5) * 2, floor((y + sin(a) * 12 - 10 - up * 170) / 2 + .5) * 2, s, s)
  end
end
-- 지도 위의 포탈 표시: 켜짐 = 흰 심이 있는 파랑, 꺼짐 = 짙은 회색에 가위표
function T.mark(x, y, r, on)
  x, y = floor(x + .5), floor(y + .5)
  lg.setColor(.08, .07, .1); lg.circle("fill", x, y, r + 3)
  if on then lg.setColor(.24, .6, 1); lg.circle("fill", x, y, r); lg.setColor(1, 1, 1); lg.circle("fill", x, y, r * .45)
  else lg.setColor(.42, .42, .46); lg.circle("fill", x, y, r); lg.setColor(.08, .07, .1); lg.setLineWidth(2); local d = r * .55; lg.line(x - d, y - d, x + d, y + d); lg.line(x - d, y + d, x + d, y - d) end
end
T.DIM = { .74, .74, .78 }
-- 글자(원래 해상도): 포탈 아래 가는 섬 이름, 꺼져 있으면 켜는 법 · 문지기 이름 · 건물 이름
local KEEPER = {}
for i = 1, 5 do KEEPER[i] = M.REGIONS[i].name .. " 문지기" end
T.KEEPER = KEEPER
function T.labels(g)
  local i = g.island
  for k = 1, #M.gates[i] do
    local s = M.gates[i][k]
    if abs(s.x - g.x) < 520 and abs(s.y - g.y) < 1000 then
      local on = R.gateOpen(g, i, s)
      K.outlined(M.REGIONS[s.to].name, s.x - 150, s.y + 18, 300, "center", 36, on and (K.ELEMENT[s.to] or K.GOLD) or T.DIM)
      if not on then K.outlined(i == M.TOWN and "문지기를 잡으면 켜짐" or "배꽃 마을에서 문지기 잡기", s.x - 200, s.y + 58, 400, "center", 24, K.CREAM) end
    end
  end
  if i ~= M.TOWN then return end
  for k = 1, #g.near do
    local e = g.near[k]
    if e.gate and e.dead <= 0 then K.outlined(KEEPER[e.gate], e.x - 180, e.y - e.size - 132, 360, "center", 36, K.GOLD) end
  end
  K.outlined("주막", M.INN.x - 150, M.INN.y - 44, 300, "center", 36, K.GOLD)      -- 평상 앞(바로 아래에는 장터가 있다)
end
function T.init(k) K = k end
function T.load()
  for k = 1, #T.HOUSES do Art.field(T.HOUSES[k][4]) end
  railImg = lg.newImage("assets/art/town/rail.png"); railImg:setFilter("nearest", "nearest"); railImg:setWrap("repeat", "clamp")
  railQuad = lg.newQuad(0, 0, 4, 6, 4, 6)
  gateImg = lg.newImage("assets/art/fx/gate.png"); gateImg:setFilter("nearest", "nearest")
  for k = 1, 13 do gateQuad[k] = lg.newQuad((k - 1) * T.GW, 0, T.GW, T.GH, gateImg:getDimensions()) end
  T.buildFence()
end
return T
