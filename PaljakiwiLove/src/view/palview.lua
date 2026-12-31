-- 소환 동물(부하) 그리기: 대장을 따라다니는 요정(2027-01-01 사용자 결정).
--   · 작게: 그림 한 칸 = 화면 1px, 같은 등급 대장의 딱 절반(줄여 그리면 얼굴이 뭉개져서 배율만 반으로).
--   · 제자리에 가만히 떠 있다가 대장이 움직이면 한 박자 늦게 따라붙는다(자리·따라가기는 rules.lua R.palSpot·pals).
--   · 근거리 부하는 때릴 때 상대에게 날아가 부딪치고 튕겨 돌아온다. 때리는 순간과 피해는 규칙(palCast)이 정하고 여기서는 보이기만 한다.
local R = require("src.game.rules")
local Art = require("src.view.art")
local lg = love.graphics
local floor, min, max, sin, pi = math.floor, math.min, math.max, math.sin, math.pi
local P = {}
P.BACK, P.HOP = .26, 22                -- 부딪친 뒤 돌아오는 시간(초), 튕겨 오르는 높이
P.KICK = .16                           -- 원거리 부하: 쏠 때 뒤로 밀렸다 돌아오는 시간
local ART, ELEMENT, fx
function P.init(kit) ART, ELEMENT, fx = kit.ART, kit.ELEMENT, kit.fx end

-- 부딪칠 곳: 상대 몸의 부하 쪽 옆구리. 제자리에서 얼마나 떨어졌는지로 적는다
local function aim(p, x, y, size)
  local side = p.x < x and -1 or 1
  p.dashX, p.dashY = x + side * size * .22 - p.x, y - size * .3 - (p.y - p.lift)
end
-- 부하 한 대가 들어간 순간(palCast): 상대에게 닿은 자리에서 시작해 돌아온다
function P.hit(g, p, x, y, size, big)
  if R.slotFar(g, p.slot) then return end
  aim(p, x, y, size)
  p.dash, p.back = 1, true
  fx.bump(p.x + p.dashX, p.y - p.lift + p.dashY - 14, ELEMENT[p.element + 1], p.dashX > 0 and -1 or 1, big)
end
function P.kick(p) p.recoil = 1 end
function P.update(g, dt)
  for i = 1, #g.pals do
    local p = g.pals[i]
    local e = g.target
    if p.wait and e and e.dead <= 0 and not (p.animal == 2 and p.rest) and not R.slotFar(g, p.slot) then   -- 때릴 차례를 기다리는 동안 날아간다(호랑이는 두 번에 한 번)
      if not p.going then p.going, p.from = p.wait + dt, not p.back and 0 or p.dash or 0 end
      aim(p, e.x, e.y, e.size)
      p.back, p.dash = nil, max(p.from, min(1, 1 - p.wait / p.going))
    else
      p.going = nil
      if p.dash then
        p.back = true
        p.dash = p.dash - dt / P.BACK
        if p.dash <= 0 then p.dash, p.back = nil, nil end
      end
    end
    if p.recoil then p.recoil = p.recoil - dt / P.KICK; if p.recoil <= 0 then p.recoil = nil end end
  end
end
-- 지금 몸이 있는 자리(발끝)와 땅 자리의 가로
function P.at(p)
  local x, y, d = p.x, p.y - p.lift, p.dash
  if d then
    local w = d * d                                -- 갈 때는 점점 빠르게, 올 때는 확 튕겼다가 살며시
    x, y = x + p.dashX * w, y + p.dashY * w
    if p.back then y = y - sin(pi * d) * P.HOP end
  end
  if p.recoil then x = x - p.face * 8 * p.recoil end
  return x, y
end
function P.shadow(p) local x = P.at(p); lg.setColor(0, 0, 0, .22); lg.ellipse("fill", x, p.y, 12, 4) end
function P.draw(g, p)
  local x, y = P.at(p)
  local d = p.dash
  if d and d > .1 then                             -- 날아간 길에 오행 색 가루(단색 네모)
    local c = ELEMENT[p.element + 1]
    lg.setColor(c[1], c[2], c[3])
    for k = 1, 3 do
      local w = max(0, d - k * .13) ^ 2
      local s = 8 - k * 2
      lg.rectangle("fill", floor((p.x + p.dashX * w - s / 2) / 2) * 2, floor((p.y - p.lift + p.dashY * w - 14 - s / 2) / 2) * 2, s, s)
    end
  end
  local a = Art.get(ART[max(1, R.slotGrade(g, p.slot))][p.animal + 1])
  local right = p.face > 0
  if d then right = p.dashX > 0 end
  lg.setColor(1, 1, 1)
  lg.draw(a.img, floor(x + .5), floor(y + .5), 0, right and -1 or 1, 1, a.cx, a.foot)
end
-- 소환 관계 줄의 끝: 부하는 떠 있는 자리(때리러 날아가도 줄은 그대로), 대장은 가슴
function P.link(g, slot)
  for i = 1, #g.pals do
    local p = g.pals[i]
    if p.slot == slot then return p.x, p.y - p.lift - 16 end
  end
  return g.x, g.y - 34
end
return P
