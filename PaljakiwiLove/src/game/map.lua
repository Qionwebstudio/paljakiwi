-- 지도(순수 Lua). 오행마다 섬 하나. 섬 끝의 마을에서 길 하나가 반대편 신수 터까지 이어지고, 섬끼리는 포탈로 오간다.
-- 순서는 상생(목→화→토→금→수). 동물은 그 오행의 지지다(전통: 寅卯 목, 巳午 화, 辰戌丑未 토, 申酉 금, 亥子 수).
-- 좌표: 섬마다 마을 가운데가 (0,0). 섬 안의 자리는 (d, l) = 길 방향 거리, 옆으로 벗어난 거리.
local M = {}

M.HOME = 420                 -- 마을 반지름
-- 크기(2026-12-28 사용자 요청으로 약 2배): 길이 18800, 반폭 3400
M.LENGTH = 18800             -- 마을에서 섬 끝까지
M.TAIL = 900                 -- 마을 뒤쪽 땅
M.HALF = 3400                -- 섬 반폭(가장 넓은 곳)
M.START, M.RING = 2200, 2700 -- 첫 사냥터까지 거리, 고리 하나의 길이
M.RINGS = 6
M.REST_RADIUS = 240
M.PAD = 62                   -- 포탈 반지름
M.BOSS = 18000
M.REGIONS = {
  { name = "푸른 숲", animals = { 2, 3 }, angle = 0, rest = { 7600, 12800 }, bend = 520 },
  { name = "불타는 들", animals = { 5, 6 }, angle = -50, rest = { 7400, 13200 }, bend = 380 },
  { name = "누런 언덕", animals = { 4, 10, 1, 7 }, angle = -90, rest = { 7800, 12900 }, bend = 640 },
  { name = "은빛 벌", animals = { 8, 9 }, angle = 180, rest = { 7600, 13300 }, bend = 280 },
  { name = "깊은 못", animals = { 11, 0 }, angle = -135, rest = { 7300, 12900 }, bend = 580 },
}
local sin, cos, floor, abs, min, max, pi = math.sin, math.cos, math.floor, math.abs, math.min, math.max, math.pi
for _, r in ipairs(M.REGIONS) do r.a = math.rad(r.angle); r.cos, r.sin = cos(r.a), sin(r.a) end

function M.world(i, d, l)
  local r = M.REGIONS[i]
  return d * r.cos - l * r.sin, d * r.sin + l * r.cos
end
function M.locate(i, x, y)
  local r = M.REGIONS[i]
  return x * r.cos + y * r.sin, y * r.cos - x * r.sin
end
-- 섬 반폭: 양 끝은 둥글고 해안은 울퉁불퉁하다. side: -1 왼쪽, 1 오른쪽
function M.half(i, d, side)
  local t = (d + M.TAIL) / (M.LENGTH + M.TAIL)
  if t <= 0 or t >= 1 then return 0 end
  local round = sin(pi * t) ^ .35
  return round * (M.HALF - 260 + 160 * sin(d / 860 + i * 1.7 + side) + 90 * sin(d / 300 + i * 3 + side * 2))
end
-- 구불구불한 길의 옆 자리
function M.road(i, d)
  if d < 700 then return 0 end
  return min(1, (d - 700) / 1400) * (sin(d / 1500 + i) * M.REGIONS[i].bend + sin(d / 560 + i * 2) * 90)
end
-- 샛길: 2·4·6번째 고리에서 우두머리 터로 갈라진다
function M.side(i, ring)
  local way = (ring / 2 + i) % 2 == 0 and 1 or -1
  return M.START + (ring - .5) * M.RING, way * (ring == 6 and 1500 or 2200)
end
function M.onRoad(i, x, y)
  if x * x + y * y < M.HOME * M.HOME then return true end
  local d, l = M.locate(i, x, y)
  if d < 0 or d > M.BOSS + 100 then return false end
  local r = M.road(i, d)
  if abs(l - r) < 85 then return true end
  for ring = 2, 6, 2 do
    local sd, sl = M.side(i, ring)
    if abs(d - sd) < 55 and (l - r) * sl > 0 and abs(l) < abs(sl) then return true end
  end
  return false
end
-- 바다로 못 나가게 되돌린다
function M.clamp(i, x, y)
  local d, l = M.locate(i, x, y)
  d = max(-M.TAIL + 40, min(M.LENGTH - 40, d))
  return M.world(i, d, max(-M.half(i, d, -1) + 20, min(M.half(i, d, 1) - 20, l)))
end

-- 섬마다 안전한 곳: 마을과 장승 쉼터. 상대가 못 들어오고 빨리 낫는다. pad: 포탈 자리
M.safe = {}
for i = 1, 5 do
  M.safe[i] = { { x = 0, y = 0, r = M.HOME, padX = 0, padY = 270, village = true } }
  for _, d in ipairs(M.REGIONS[i].rest) do
    local x, y = M.world(i, d, M.road(i, d))
    table.insert(M.safe[i], { x = x, y = y, r = M.REST_RADIUS, padX = x - 150, padY = y })
  end
end
function M.safeAt(i, x, y, margin)
  for k = 1, #M.safe[i] do
    local s = M.safe[i][k]
    local r = s.r + (margin or 0)
    if (x - s.x) ^ 2 + (y - s.y) ^ 2 < r * r then return s end
  end
end
function M.onPad(i, x, y)
  local s = M.safeAt(i, x, y)
  return s ~= nil and (x - s.padX) ^ 2 + (y - s.padY) ^ 2 < M.PAD * M.PAD
end

return M
