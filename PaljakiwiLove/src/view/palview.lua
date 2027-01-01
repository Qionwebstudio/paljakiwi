-- 소환 동물(부하) 그리기: 대장을 따라다니는 요정(2027-01-01 사용자 결정).
--   · 크기는 모두 같다(2027-01-01 사용자 결정): 새끼 부하보다 살짝 크게, 성체·왕·영수·신수가 되어도 그대로(몸 넓이 P.AREA칸, 한 칸 = 화면 1px, Art.sized).
--   · 정령처럼(2027-01-01 사용자 요청): 제자리에서 위아래로 둥실거리고, 제 오행 색 빛가루가 뒤를 따라온다(서 있으면 밑으로 흩날린다).
--   · 제자리에 떠 있다가 대장이 움직이면 한 박자 늦게 따라붙는다(자리·따라가기는 rules.lua R.palSpot·pals).
--   · 싸울 때: 근거리 부하는 몬스터 앞으로 나서서, 저마다 자기 공격속도(R.PAL_COOL)에 맞춰 달려들어 부딪치고 살짝 물러났다가 또 달려든다.
--     싸움이 끝나면 제자리로 돌아온다. 때리는 순간과 피해는 규칙(palCast)이 정하고 여기서는 그때에 맞춰 보이기만 한다(R.palNext).
local R = require("src.game.rules")
local Art = require("src.view.art")
local lg = love.graphics
local floor, min, max, sin, sqrt, pi = math.floor, math.min, math.max, math.sin, math.sqrt, math.pi
local P = {}
P.LUNGE, P.STEP = .11, .17             -- 달려드는 시간, 부딪친 뒤 물러나는 시간(초)
P.HOP = 12                             -- 튕겨 오르는 높이
P.KICK = .16                           -- 원거리 부하: 쏠 때 뒤로 밀렸다 돌아오는 시간
P.AREA = 1120                          -- 몸 넓이(px²). 전에는 새끼 748, 성체 1685, 왕 3094, 영수 3274였다
P.BOB, P.BOB_SPEED = 7, 3.4             -- 둥실거리는 높이(위아래 px), 빠르기
P.DUST, P.DUST_STEP, P.DUST_LIFE = 14, .045, .62   -- 빛가루: 한 마리의 알갱이 수, 떨구는 간격, 남는 시간(초)
local ART, ELEMENT, fx
local LIGHT = {}                       -- 갓 나온 빛가루: 오행 색을 밝게
function P.init(kit)
  ART, ELEMENT, fx = kit.ART, kit.ELEMENT, kit.fx
  for i = 1, 5 do local c = ELEMENT[i]; LIGHT[i] = { c[1] + (1 - c[1]) * .65, c[2] + (1 - c[2]) * .65, c[3] + (1 - c[3]) * .65 } end
end
-- 지금 둥실거린 높이. 달려들어 때리는 동안은 멈춘다(float 0..1)
local function bob(p) return sin((p.clock or 0) * P.BOB_SPEED + p.slot * 1.9) * P.BOB * (p.float or 1) end
-- 빛가루 떨구기: 지나온 자리를 돌려 쓰는 표에 적는다(새 표를 만들지 않게 처음 한 번만)
local function dust(p, dt)
  p.clock = (p.clock or 0) + dt
  local d = p.dust
  if not d then
    d = { n = 0, t = 0, x = {}, y = {}, at = {} }
    for k = 1, P.DUST do d.x[k], d.y[k], d.at[k] = 0, 0, -9 end
    p.dust = d
  end
  d.t = d.t + dt
  if d.t < P.DUST_STEP then return end
  d.t = d.t % P.DUST_STEP
  d.n = d.n + 1
  local k, x, y = d.n % P.DUST + 1, P.at(p)
  d.x[k], d.y[k], d.at[k] = x + sin(d.n * 2.4) * 11, y - 10 + sin(d.n * 1.7) * 6, p.clock
end
local function drawDust(p)
  local d = p.dust
  if not d then return end
  local c, l = ELEMENT[p.element + 1], LIGHT[p.element + 1]
  for k = 1, P.DUST do
    local age = (p.clock - d.at[k]) / P.DUST_LIFE
    if age >= 0 and age < 1 then                   -- 반투명 없이 작아지며 사라진다
      local s, col = 2 * math.ceil((1 - age) * 4), age < .35 and l or c
      lg.setColor(col[1], col[2], col[3])
      lg.rectangle("fill", floor((d.x[k] + sin(age * 5 + k) * 4 - s / 2) / 2) * 2, floor((d.y[k] + age * 30 - s / 2) / 2) * 2, s, s)
    end
  end
end

-- 싸울 때 자리(제자리에서 얼마나 떨어졌나): 상대를 위쪽 반원으로 둘러싼다. 칸마다 방향이 정해져 겹치지 않는다(왼쪽 부하는 왼쪽, 오른쪽 부하는 오른쪽. 대장이 왼쪽을 보면 뒤집는다).
-- far = 상대 가운데에서 떨어진 정도: 부딪칠 곳은 모두 똑같이 몬스터 한가운데(0, 2027-01-01 사용자 결정), 물러난 곳은 몸 바로 밖(크기 × .5 + 30)
local WAY = {}
for slot, deg in pairs({ [2] = 172, [3] = 8, [4] = 132, [5] = 48, [6] = 90 }) do WAY[slot] = { math.cos(deg * pi / 180), -.6 * sin(deg * pi / 180) } end
local function around(p, x, y, size, far)
  local w = WAY[p.slot]
  return x + w[1] * far * (p.side or 1) - p.x, y - size * .35 + 14 + w[2] * far - (p.y - p.lift)
end
-- 부하 한 대가 들어간 순간(palCast): 몸을 상대에 붙이고, 여기서부터 물러난다
function P.hit(g, p, x, y, size, big)
  if R.slotFar(g, p.slot) then return end
  local side = WAY[p.slot][1] * (p.side or 1) > 0 and 1 or -1        -- 튀는 쪽은 달려온 쪽
  p.ox, p.oy = around(p, x, y, size, 0)
  p.back = P.STEP
  fx.bump(p.x + p.ox, p.y - p.lift + p.oy - 14, ELEMENT[p.element + 1], side, big)
end
function P.kick(p) p.recoil = 1 end
local function left(t) t = min(1, t / P.LUNGE); return 1 - (1 - t) ^ 2 end      -- 달려들 때 남은 거리의 비율: 점점 빠르게
function P.update(g, dt)
  if dt <= 0 then return end
  local foe = R.palFoe(g)
  for i = 1, #g.pals do
    local p = g.pals[i]
    if p.recoil then p.recoil = p.recoil - dt / P.KICK; if p.recoil <= 0 then p.recoil = nil end end
    local ox, oy = p.ox or 0, p.oy or 0
    local e = foe
    local t = e and not R.slotFar(g, p.slot) and R.palNext(g, p, e) or nil
    if p.back then p.back = p.back > dt and p.back - dt or nil end
    p.look = nil
    if t then
      p.look = e.x > p.x + ox and 1 or -1
      if t <= P.LUNGE then                         -- 때리는 순간에 꼭 닿게
        local cx, cy = around(p, e.x, e.y, e.size, 0)
        local f = left(t) / left(t + dt)
        ox, oy, p.back = cx + (ox - cx) * f, cy + (oy - cy) * f, nil
      else                                         -- 몬스터 바로 앞으로 살짝 물러난 자리
        local cx, cy = around(p, e.x, e.y, e.size, e.size * .5 + 30)
        local f = p.back and (p.back / (p.back + dt)) ^ 2 or 1 - min(1, dt * 12)
        ox, oy = cx + (ox - cx) * f, cy + (oy - cy) * f
      end
    else                                           -- 싸움이 끝났다: 제자리로
      local f = 1 - min(1, dt * 11)
      ox, oy = ox * f, oy * f
      if ox * ox + oy * oy < 1 then ox, oy = 0, 0 end
    end
    p.vx, p.vy = (ox - (p.ox or 0)) / dt, (oy - (p.oy or 0)) / dt
    p.ox, p.oy = ox, oy
    p.float = (p.float or 1) + ((t and 0 or 1) - (p.float or 1)) * min(1, dt * 7)
    dust(p, dt)
  end
end
-- 지금 몸이 있는 자리(발끝)와 땅 자리의 가로
function P.at(p)
  local x, y = p.x + (p.ox or 0), p.y - p.lift + (p.oy or 0) + bob(p)
  if p.back then y = y - sin(pi * p.back / P.STEP) * P.HOP end
  if p.recoil then x = x - p.face * 8 * p.recoil end
  return x, y
end
function P.shadow(p) local x = P.at(p); lg.setColor(0, 0, 0, .22); lg.ellipse("fill", x, p.y, 12, 4) end
function P.draw(g, p)
  local x, y = P.at(p)
  local vx, vy = p.vx or 0, p.vy or 0
  local v = sqrt(vx * vx + vy * vy)
  drawDust(p)
  if v > 260 then                                  -- 달려든 길에 오행 색 가루(단색 네모)
    local c = ELEMENT[p.element + 1]
    lg.setColor(c[1], c[2], c[3])
    for k = 1, 3 do
      local s = 8 - k * 2
      lg.rectangle("fill", floor((x - vx / v * k * 12 - s / 2) / 2) * 2, floor((y - vy / v * k * 12 - 14 - s / 2) / 2) * 2, s, s)
    end
  end
  local path = ART[max(1, R.slotGrade(g, p.slot))][p.animal + 1]
  local a = Art.sized(path, P.AREA)
  lg.setColor(1, 1, 1)
  lg.draw(a.img, floor(x + .5), floor(y + .5), 0, (p.look or p.face) > 0 and -1 or 1, 1, a.cx, a.foot)
end
-- 소환 관계 줄의 끝: 부하는 떠 있는 자리(때리러 날아가도 줄은 그대로), 대장은 가슴
function P.link(g, slot)
  for i = 1, #g.pals do
    local p = g.pals[i]
    if p.slot == slot then return p.x, p.y - p.lift - 16 + bob(p) end
  end
  return g.x, g.y - 34
end
return P
