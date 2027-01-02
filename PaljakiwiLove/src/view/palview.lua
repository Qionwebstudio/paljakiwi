-- 소환 동물(부하) 그리기: 대장을 따라다니는 요정(2027-01-01 사용자 결정).
--   · 크기는 모두 같다(2027-01-01 사용자 결정): 새끼 부하보다 살짝 크게, 성체·왕·영수·신수가 되어도 그대로(몸 넓이 P.AREA칸, 한 칸 = 화면 1px, Art.sized).
--   · 정령처럼(2027-01-01 사용자 요청): 제자리에서 위아래로 둥실거리고, 제 오행 색 빛가루가 뒤를 따라온다(서 있으면 밑으로 흩날린다).
--   · 대장의 체력 막대 둘레 다섯 자리(왼쪽·오른쪽·위·왼쪽 아래·오른쪽 아래)에 떠서 제자리에서 살랑살랑 흔들린다(2027-01-02 사용자 결정). 대장이 움직이면 다섯이 함께 한 박자 늦게 따라붙는다(rules.lua R.palSpot·pals).
--   · 싸울 때: 근거리 부하는 몬스터 앞으로 나서서, 저마다 자기 공격속도(R.PAL_COOL)에 맞춰 달려들어 부딪치고 살짝 물러났다가 또 달려든다.
--     원거리 부하는 대장 곁에서 부채꼴로 벌려 몬스터와 거리를 두고 서서(R.palFarSpot, 대장 몸과 체력 막대 앞은 비운다), 몸을 뒤로 젖혀 기운을 모았다가 앞으로 내지르며 쏜다.
--     막대 위의 부하는 싸우는 동안 옆 위로 비켜, 내가 받은 피해 숫자를 가리지 않는다. 싸움이 끝나면 제자리로 돌아온다. 때리는 순간과 피해는 규칙(palCast)이 정하고 여기서는 그때에 맞춰 보이기만 한다(R.palNext).
local R = require("src.game.rules")
local Art = require("src.view.art")
local Mo = require("src.view.motion")
local lg = love.graphics
local floor, min, max, abs, sin, sqrt, pi = math.floor, math.min, math.max, math.abs, math.sin, math.sqrt, math.pi
local P = {}
P.LUNGE, P.STEP = .11, .17             -- 달려드는 시간, 부딪친 뒤 물러나는 시간(초)
P.HOP = 12                             -- 튕겨 오르는 높이
P.KICK = .2                            -- 원거리 부하: 쏘며 앞으로 내지른 몸이 돌아오는 시간
P.WIND, P.HOLD = .26, .3                -- 원거리 부하: 쏘기 전 몸을 젖혀 기운을 모으는 시간 · 대장이 잠깐 움직여도 자리를 지키는 시간(초)
P.AREA = Art.PAL_AREA                  -- 몸 넓이(px²). 전에는 새끼 748, 성체 1685, 왕 3094, 영수 3274였다
P.SWAY, P.SWAY_SPEED = 3, 1.9             -- 좌우로 흔들리는 폭(px), 빠르기
P.BOB, P.BOB_SPEED = 4, 3             -- 둥실거리는 높이(위아래 px), 빠르기
P.DUST, P.DUST_STEP, P.DUST_LIFE = 14, .045, .62   -- 빛가루: 한 마리의 알갱이 수, 떨구는 간격, 남는 시간(초)
local ART, ELEMENT, fx
local LIGHT = {}                       -- 갓 나온 빛가루: 오행 색을 밝게
function P.init(kit)
  ART, ELEMENT, fx = kit.ART, kit.ELEMENT, kit.fx
  for i = 1, 5 do local c = ELEMENT[i]; LIGHT[i] = { c[1] + (1 - c[1]) * .65, c[2] + (1 - c[2]) * .65, c[3] + (1 - c[3]) * .65 } end
end
-- 지금 둥실거린 높이. 달려들어 때리는 동안은 멈춘다(float 0..1)
local function bob(p) return sin((p.clock or 0) * P.BOB_SPEED + p.slot * 1.9) * P.BOB * (p.float or 1) end
local function sway(p) return sin((p.clock or 0) * P.SWAY_SPEED + p.slot * 2.6) * P.SWAY * (p.float or 1) end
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

-- 싸울 때 자리(제자리에서 얼마나 떨어졌나): 상대를 위쪽 반원으로 둘러싼다. 칸마다 방향이 정해져 겹치지 않는다.
-- far = 상대 가운데에서 떨어진 정도: 부딪칠 곳은 모두 똑같이 몬스터 한가운데(0, 2027-01-01 사용자 결정), 물러난 곳은 몸 바로 밖(크기 × .5 + 30)
local WAY = {}
for slot, deg in pairs({ [2] = 172, [3] = 8, [4] = 132, [5] = 48, [6] = 90 }) do WAY[slot] = { math.cos(deg * pi / 180), -.6 * sin(deg * pi / 180) } end
local function around(p, x, y, size, far)
  local w = WAY[p.slot]
  return x + w[1] * far - p.x, y - size * .35 + 14 + w[2] * far - (p.y - p.lift)
end
-- 부하 한 대가 들어간 순간(palCast): 몸을 상대에 붙이고, 여기서부터 물러난다
function P.hit(g, p, x, y, size, big)
  if R.slotFar(g, p.slot) then return end
  local side = WAY[p.slot][1] > 0 and 1 or -1        -- 튀는 쪽은 달려온 쪽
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
    local shooter = R.slotFar(g, p.slot)
    local t = e and R.palNext(g, p, e) or nil
    local wound = p.wind
    p.wind, p.shooter, p.next = nil, shooter, not shooter and t or nil
    if shooter then
      if wound and wound > .5 and p.cool > (p.was or p.cool) + .1 then p.recoil = 1 end      -- 방금 쏘았다(뱀의 불길처럼 날아가지 않는 것도)
      p.was, p.hold = p.cool, t and P.HOLD or max(0, (p.hold or 0) - dt)
    end
    if p.back then p.back = p.back > dt and p.back - dt or nil end
    p.look = nil
    if shooter and e and (t or p.hold > 0) then      -- 쏘는 자리로: 쏘는 순간(t = 0)에는 꼭 가 있게
      local cx, cy = R.palFarSpot(g, p.slot, e)
      cx, cy = cx - p.x, cy - (p.y - p.lift)
      ox, oy = ox + (p.hx or p.x) - p.x, oy + (p.hy or p.y - p.lift) - (p.y - p.lift)      -- 대장이 돌아서 제자리가 옮겨 가도 몸은 끌려가지 않는다
      local f = 1 - min(1, dt * 9)
      if t and t < P.LUNGE then f = min(f, t / (t + dt)) end
      ox, oy = cx + (ox - cx) * f, cy + (oy - cy) * f
      p.look = e.x > p.x + ox and 1 or -1
      if t and t < P.WIND then p.wind = 1 - t / P.WIND end
    elseif t and not shooter then
      p.look = e.x > p.x + ox and 1 or -1
      if t <= P.LUNGE then                         -- 때리는 순간에 꼭 닿게
        local cx, cy = around(p, e.x, e.y, e.size, 0)
        local f = left(t) / left(t + dt)
        ox, oy, p.back = cx + (ox - cx) * f, cy + (oy - cy) * f, nil
      else                                         -- 몬스터 바로 앞으로 살짝 물러난 자리
        local cx, cy = around(p, e.x, e.y, e.size, e.size * .5 + 30)
        local dx, up = p.x + cx - g.x, g.y - (p.y - p.lift + cy) - (R.heroSize(g) - (g.barDrop or 0))      -- 물러난 자리가 내 막대·피해 숫자 앞이면 옆으로 비킨다
        local room = up > -R.PAL_TALL and up < 37 + R.HURT_TALL and (up > 37 and R.HURT_HALF or R.BAR_HALF) + R.PAL_HALF or 0
        if abs(dx) < room then cx = cx + (dx < 0 and -room or room) - dx end
        local f = p.back and (p.back / (p.back + dt)) ^ 2 or 1 - min(1, dt * 12)
        ox, oy = cx + (ox - cx) * f, cy + (oy - cy) * f
      end
    else                                           -- 싸움이 끝났다: 제자리로
      local f = 1 - min(1, dt * 11)
      ox, oy = ox * f, oy * f
      if ox * ox + oy * oy < 1 then ox, oy = 0, 0 end
    end
    p.vx, p.vy = (ox - (p.ox or 0)) / dt, (oy - (p.oy or 0)) / dt
    p.ox, p.oy, p.hx, p.hy = ox, oy, p.x, p.y - p.lift
    p.float = (p.float or 1) + ((t and not shooter and 0 or p.look and .4 or 1) - (p.float or 1)) * min(1, dt * 7)
    dust(p, dt)
  end
end
-- 지금 몸이 있는 자리(발끝)와 땅 자리의 가로
function P.at(p)
  local x, y = p.x + (p.ox or 0) + sway(p), p.y - p.lift + (p.oy or 0) + bob(p)
  if p.back then y = y - sin(pi * p.back / P.STEP) * P.HOP end
  local look = p.look or p.face
  if p.recoil then x = x + look * 12 * p.recoil                       -- 내지르기
  elseif p.wind then x, y = x - look * 11 * p.wind, y - 5 * p.wind end   -- 뒤로 젖히기
  return x, y
end
-- 지금 대장 그림과 겹쳐 있는가: 그러면 대장보다 먼저 그려서 대장을 가리지 않는다(2027-01-02 사용자 결정)
function P.under(g, p)
  local x, y = P.at(p)
  return R.palCovers(g, x, y, 0, true)
end
function P.shadow(p)
  local x, y = P.at(p), p.y
  if p.shooter and p.oy then                       -- 쏘러 나간 부하: 그림자도 몸 바로 아래로
    local k = min(1, (math.abs(p.ox) + math.abs(p.oy)) / 60)
    y = p.y - p.lift + p.oy + p.lift * (1 - k) + 16 * k
  end
  lg.setColor(0, 0, 0, .22); Art.oval(x, y, 14, 5, nil, 2)
end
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
  local look = p.look or p.face
  local act = Mo.pal(p, max(1, R.slotGrade(g, p.slot)), p.next)      -- 공격 장면(신수는 없다)
  if act then lg.draw(act.img, act.quad, floor(x + .5), floor(y + .5), 0, look > 0 and -1 or 1, 1, act.cx, act.foot)
  else lg.draw(a.img, floor(x + .5), floor(y + .5), 0, look > 0 and -1 or 1, 1, a.cx, a.foot) end
  if p.wind or p.recoil then                       -- 입 앞에 오행 색 기운: 사방에서 모여 커지다가, 쏘는 순간 앞으로 터진다
    local c, l = ELEMENT[p.element + 1], LIGHT[p.element + 1]
    local mx, my = x + look * 30, y - 17
    for k = 0, 4 do
      local far, s, ang = p.recoil and (1 - p.recoil) * 30 + 6 or (1 - p.wind) * 24, p.recoil and 2 * math.ceil(p.recoil * 3) or 4
      if p.recoil then ang = (k - 2) * .5 else ang = k * 1.26 + p.wind * 2 end
      lg.setColor(c[1], c[2], c[3])
      lg.rectangle("fill", floor((mx + math.cos(ang) * far * look - s / 2) / 2) * 2, floor((my + sin(ang) * far - s / 2) / 2) * 2, s, s)
    end
    local s = 2 * math.ceil((p.recoil or p.wind) * 5)
    Art.oval(mx, my, s + 2, s + 2, nil, 2); lg.setColor(l[1], l[2], l[3]); Art.oval(mx, my, s - 2, s - 2, nil, 2)
  end
end
return P
