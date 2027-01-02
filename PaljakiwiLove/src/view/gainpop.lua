-- 얻은 능력치 알림(2027-01-01 사용자 요청): 캐릭터 바로 왼쪽에 "아이콘 + 초록 숫자".
--   띠링 소리와 함께 아래에서 쏙 올라오며 나타나고 → 잠시 머물렀다가 → 위로 올라가며 사라진다.
--   몬스터를 잡았을 때(오행 능력치)와 퀘스트·의뢰·상자 보상에 쓴다. 광고 보상도 만들면 P.push 하나만 부르면 된다.
--   같은 것을 잇달아 얻으면 새로 띄우지 않고 숫자가 올라간다. 창이 열려 있는 동안에는 기다렸다가 닫으면 나온다.
local P = {}
local lg = love.graphics
local floor, min, max, sin, pi = math.floor, math.min, math.max, math.sin, math.pi
P.RISE, P.HOLD, P.OUT = .2, .8, .35                -- 나타남 · 머묾 · 사라짐(초)
P.GAP, P.ROW, P.MAX = .14, 42, 5                   -- 잇달아 뜰 때 사이 시간, 한 줄 높이, 한꺼번에 보이는 줄
local FROM, AWAY, ICON = 40, 46, 38                -- 올라오는 거리, 사라지며 올라가는 거리, 아이콘 크기
local GREEN, DIM = { .5, .95, .42 }, { .68, .66, .72 }
local INK, RIM = { 0, 0, 0 }, 3                    -- 숫자 테두리: 검정 3px(2027-01-02 사용자 요청으로 1px 두껍게). 획이 2px라 2px씩 옮겨 빈틈없이 채운다
local wait, list, free = {}, {}, {}
local gap, K = 0, nil
P.list, P.wait = list, wait
function P.init(kit) K = kit end
function P.clear() for i = #list, 1, -1 do list[i] = nil end; for i = #wait, 1, -1 do wait[i] = nil end end
local function write(p) p.s = (p.n >= 0 and "+" or "") .. K.number(p.n) end
-- key: 같은 것끼리 더하는 이름, n: 얻은 수, draw(x, y, 크기, 투명도): 아이콘 그리기, locked: 넘쳐서 아직 힘이 안 되는 능력치(회색)
function P.push(key, n, draw, locked)
  for i = 1, #list do                              -- 아직 머무는 중이면 숫자만 올린다
    local p = list[i]
    if p.key == key and p.t < P.RISE + P.HOLD then
      p.n, p.locked = p.n + n, locked
      p.t, p.bump = min(p.t, P.RISE), 1; write(p); P.ring()
      return
    end
  end
  for i = 1, #wait do if wait[i].key == key then wait[i].n, wait[i].locked = wait[i].n + n, locked; return end end
  local p = table.remove(free) or {}
  p.key, p.n, p.draw, p.locked, p.t, p.at, p.bump = key, n, draw, locked, 0, 0, 0
  wait[#wait + 1] = p
end
local last = -1
function P.ring()                                  -- 띠링(너무 잦으면 쉰다)
  local now = K.time()
  if P.play and (now - last > .12 or now < last) then last = now; P.play("gain") end
end
function P.update(dt, blocked)
  if blocked then return end
  gap = max(0, gap - dt)
  if #wait > 0 and gap <= 0 then
    local p = table.remove(wait, 1)
    write(p); table.insert(list, 1, p); gap = P.GAP; P.ring()
    if #list > P.MAX then free[#free + 1] = table.remove(list) end
  end
  local f = min(1, dt * 16)
  for i = #list, 1, -1 do
    local p = list[i]
    p.t, p.bump = p.t + dt, max(0, p.bump - dt * 6)
    p.at = p.at + ((i - 1) * P.ROW - p.at) * f       -- 새것이 밑에서 나오면 먼저 것은 위로 밀린다
    if p.t >= P.RISE + P.HOLD + P.OUT then free[#free + 1] = table.remove(list, i) end
  end
end
-- (x, y) = 캐릭터 왼쪽 가장자리, 맨 아랫줄 가운데 높이
function P.draw(x, y)
  for i = #list, 1, -1 do
    local p = list[i]
    local a, dy, s = 1, 0, 1 + .25 * sin(pi * p.bump)
    if p.t < P.RISE then
      local u = p.t / P.RISE - 1
      local e = 1 + 2.7 * u ^ 3 + 1.7 * u ^ 2          -- 살짝 지나쳤다가 제자리로
      dy, a = FROM * (1 - e), min(1, p.t / P.RISE * 2)
    elseif p.t > P.RISE + P.HOLD then
      local u = (p.t - P.RISE - P.HOLD) / P.OUT
      dy, a = -AWAY * u * u, 1 - u
    end
    local w = K.font[36]:getWidth(p.s)
    lg.push(); lg.translate(floor(x / 2 + .5) * 2, floor((y - p.at + dy) / 2 + .5) * 2)
    p.draw(-w - ICON / 2 - 8, 0, ICON, a)
    lg.scale(s, s)
    lg.setFont(K.font[36]); lg.setColor(INK[1], INK[2], INK[3], a)
    for ox = -RIM, RIM, 2 do for oy = -RIM, RIM, 2 do lg.print(p.s, -w - 2 + ox, -18 + oy) end end
    local c = p.locked and DIM or GREEN
    lg.setColor(c[1], c[2], c[3], a); lg.print(p.s, -w - 2, -18)
    lg.pop()
  end
  lg.setColor(1, 1, 1)
end
return P
