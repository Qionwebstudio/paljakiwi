-- 떨어지는 아이템(2027-01-01 사용자 요청): 쓰러진 몬스터 밑에서 솟아올라 땅에 떨어지고, 뒤에서 등급 색 빛이 반짝인다. 잠시 뒤 나에게 날아온다.
-- 빛 색 = 등급: 하양 일반 · 초록 레어 · 파랑 매직 · 보라 에픽 · 주황 유니크. 좋은 것일수록 빛이 크고 오래 머문다(매직부터 빛기둥).
-- 보기만 하는 연출이다: 규칙(rules.lua)은 잡는 순간 이미 주었다. 빛은 반투명 대신 점을 성기게 찍은 픽셀 그림
local M = require("src.game.map")
local R = require("src.game.rules")
local Art = require("src.view.art")
local lg = love.graphics
local floor, max, min, sin, cos, pi, sqrt = math.floor, math.max, math.min, math.sin, math.cos, math.pi, math.sqrt
local P = { list = {} }
local K
P.COLOR = { { 1, 1, 1 }, { .36, .9, .4 }, { .32, .62, 1 }, { .76, .42, 1 }, { 1, .58, .16 } }
P.NAMES = R.Gear.GRADES
P.RISE, P.BOUNCE, P.FLY = .5, .22, .28              -- 솟았다 떨어지기, 한 번 튀기, 나에게 날아오기(초)
P.STAY = { .9, 1.3, 1.6, 2, 2.6 }                   -- 등급마다 땅에 머무는 초
P.COIN = .35                                        -- 돈은 짧게
P.HIGH = 130
P.MAX = 40
local list, free = P.list, {}
local RADIUS, glow, beam, star = { 20, 22, 24, 28, 33 }, {}, {}, {}
local BAYER = { 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5 }

local function picture(w, h, pick)
  local data = love.image.newImageData(w, h)
  for y = 0, h - 1 do for x = 0, w - 1 do
    local c = pick(x + .5, y + .5, (BAYER[y % 4 * 4 + x % 4 + 1] + .5) / 16)
    if c then data:setPixel(x, y, c[1], c[2], c[3], 1) end
  end end
  local img = lg.newImage(data); img:setFilter("nearest", "nearest")
  return img
end
function P.init(kit)
  K = kit
  for q = 1, 5 do
    local c, r = P.COLOR[q], RADIUS[q]
    local pale = { c[1] * .45 + .55, c[2] * .45 + .55, c[3] * .45 + .55 }
    glow[q] = {}
    for f = 1, 4 do                                  -- 돌아가는 햇살 여덟 갈래(네 장이면 한 갈래만큼 돈다)
      glow[q][f] = picture(r * 2, r * 2, function(x, y, d)
        local dx, dy = x - r, y - r
        local len, a = sqrt(dx * dx + dy * dy) / r, math.atan2(dy, dx) + (f - 1) * pi / 16
        if len > 1 then return end
        local ray = max(0, cos(a * 8))
        local v = max(1.5 - len * 1.7, ray > .25 and ray * .6 + 1.15 - len * 1.25 or 0)
        if v > d then return len < .34 and pale or c end
      end)
    end
    if q >= 3 then
      local w, h = 6 + q * 2, 26 + q * 14
      beam[q] = picture(w, h, function(x, y, d)
        local side, up = math.abs(x - w / 2) / (w / 2), y / h
        if (1.5 - side) * up * 1.3 > d then return side < .4 and up > .35 and pale or c end
      end)
    end
    star[q] = { picture(5, 5, function(x, y) return (floor(x) == 2 or floor(y) == 2) and pale or nil end), picture(3, 3, function(x, y) return (floor(x) == 1 or floor(y) == 1) and pale or nil end) }
  end
end

-- 떨어뜨리기. draw(x, y): 그림, grade: 1~5, name: 땅에 떨어지면 뜨는 이름(없으면 안 뜸), done: 나에게 닿은 순간 할 일
function P.add(g, x, y, grade, draw, name, done, coin)
  if #list >= P.MAX then local o = table.remove(list, 1); if o.done then o.done() end; free[#free + 1] = o end
  local o = table.remove(free) or {}
  P.turn = (P.turn or 0) + 1
  local a, r = P.turn * 2.4, coin and 34 + P.turn % 3 * 12 or 62
  local tx, ty = x + cos(a) * r, y + sin(a) * r * .55 + 6
  if not M.walk(g.island, tx, ty) or M.lakeAt(g.island, tx, ty, 10) then tx, ty = x, y end
  o.x0, o.y0, o.x1, o.y1, o.x, o.y, o.z = x, y, tx, ty, x, y, 0
  o.t, o.grade, o.draw, o.name, o.done, o.coin, o.island, o.landed = -(coin and P.turn % 4 * .05 or 0), grade, draw, name, done, coin, g.island, false
  o.drop = true
  list[#list + 1] = o
  return o
end
function P.update(g, dt)
  for i = #list, 1, -1 do
    local o = list[i]
    o.t = o.t + dt
    local stay = o.coin and P.COIN or P.STAY[o.grade]
    local t = o.t - P.RISE
    if t < 0 then
      local u = max(0, o.t) / P.RISE
      o.x, o.y, o.z = o.x0 + (o.x1 - o.x0) * u, o.y0 + (o.y1 - o.y0) * u, 4 * P.HIGH * (o.coin and .6 or 1) * u * (1 - u)
    elseif t < P.BOUNCE then
      local u = t / P.BOUNCE
      o.x, o.y, o.z = o.x1, o.y1, 4 * 24 * u * (1 - u)
      if not o.landed then o.landed = true; if not o.coin and K.land then K.land(o) end end
    elseif t < P.BOUNCE + stay then o.x, o.y, o.z = o.x1, o.y1, 0
    else
      local u = min(1, (t - P.BOUNCE - stay) / P.FLY)
      o.x, o.y, o.z = o.x1 + (g.x - o.x1) * u * u, o.y1 + (g.y - o.y1) * u * u, 46 * u + 30 * sin(u * pi)
      o.fly = true
    end
    if o.island ~= g.island or t >= P.BOUNCE + stay + P.FLY then     -- 닿았거나, 그새 다른 곳으로 갔으면 바로 받는다
      table.remove(list, i); o.fly = false
      if o.done then o.done() end
      o.done, o.draw, o.name = nil, nil, nil
      free[#free + 1] = o
    end
  end
end
function P.stands(g, order)                         -- 발 순서에 끼워 그린다
  for i = 1, #list do local o = list[i]; if o.t >= 0 and math.abs(o.x - g.x) < 480 and math.abs(o.y - g.y) < 1000 then order[#order + 1] = o end end
end
local function put(img, x, y, s) local w, h = img:getDimensions(); lg.draw(img, floor((x - w * s / 2) / 2 + .5) * 2, floor((y - h * s / 2) / 2 + .5) * 2, 0, s, s) end
function P.draw(o)
  local q, t, x, y = o.grade, K.time(), o.x, o.y - o.z
  local low = o.coin and 12 or 32
  lg.setColor(0, 0, 0, .25); lg.ellipse("fill", o.x, o.y, o.coin and 11 or 24, o.coin and 4 or 8)
  lg.setColor(1, 1, 1)
  if not o.coin then
    if beam[q] and o.landed and not o.fly then local w, h = beam[q]:getDimensions(); local s = min(1, (o.t - P.RISE) * 5); lg.draw(beam[q], floor((x - w * 1) / 2 + .5) * 2, floor((y - h * 2 * s) / 2) * 2, 0, 2, 2 * s) end
    put(glow[q][floor(t * 9) % 4 + 1], x, y - low, 2)
  end
  o.draw(floor(x / 2 + .5) * 2, floor((y - low) / 2 + .5) * 2)
  if o.landed then                                   -- 반짝이
    for k = 1, o.coin and 1 or 2 + q do
      local p = (t * 1.1 + k * .37 + o.x1 * .01) % 1
      local a, r = k * 2.4 + floor(t * 1.1 + k * .37 + o.x1 * .01) * 1.7, o.coin and 12 or RADIUS[q] * 1.7
      if p < .55 then lg.setColor(1, 1, 1); put(star[q][(p < .12 or p > .4) and 2 or 1], x + cos(a) * r, y - low + sin(a) * r * .9, 2) end
    end
  end
end
function P.labels(g, lift)                          -- 아이템 이름(등급 색, 원래 해상도)
  for i = 1, #list do
    local o = list[i]
    if o.name and o.landed and not o.fly and o.island == g.island then K.outlined(o.name, o.x - 150, o.y - lift + 8, 300, "center", 24, P.COLOR[o.grade]) end
  end
end
-- 아이템 그림은 3분의 2로 줄여 들판 캐릭터와 같은 한 칸 2px로 그린다(또렷하게)
function P.icon(path) local a; return function(x, y) a = a or Art.third(path); lg.setColor(1, 1, 1); lg.draw(a.img, x, y, 0, 2, 2, a.cx, a.cy) end end
function P.clear() for i = #list, 1, -1 do free[#free + 1] = table.remove(list, i) end end
return P
