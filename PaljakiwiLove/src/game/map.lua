-- 지도(순수 Lua). 오행마다 가로세로로 넓은 섬 하나. 한쪽 물가의 마을에서 구불구불한 큰길이 반대편 신수 터까지 이어지고,
-- 샛길이 갈라져 우두머리 터로 가거나 다시 큰길과 만난다. 섬끼리는 포탈로 오간다.
-- 순서는 상생(목→화→토→금→수). 동물은 그 오행의 지지다(전통: 寅卯 목, 巳午 화, 辰戌丑未 토, 申酉 금, 亥子 수).
-- 좌표: 섬마다 마을 가운데가 (0,0). (d, l) = 마을에서 섬 가운데 쪽으로 간 거리, 옆으로 벗어난 거리.
local M = {}

M.HOME = 420                 -- 마을 반지름
M.RADIUS, M.MIDDLE = 6900, 5650      -- 섬 평균 반지름, 마을에서 섬 가운데까지(2026-12-28 사용자 요청: 길쭉한 섬 → 가로세로 넓은 섬)
M.START, M.RING = 2000, 1600         -- 첫 사냥터까지 거리, 고리 하나의 폭(마을에서 곧은 거리로 잰다)
M.RINGS = 6
M.REST_RADIUS = 240
M.PAD = 62                   -- 포탈 반지름
M.ROAD, M.PATH = 85, 55      -- 큰길·샛길 반폭
M.REGIONS = {
  { name = "푸른 숲", animals = { 2, 3 }, angle = 0, plan = 1, flip = 1 },
  { name = "불타는 들", animals = { 5, 6 }, angle = -50, plan = 2, flip = 1 },
  { name = "누런 언덕", animals = { 4, 10, 1, 7 }, angle = -90, plan = 3, flip = 1 },
  { name = "은빛 벌", animals = { 8, 9 }, angle = 180, plan = 1, flip = -1 },
  { name = "깊은 못", animals = { 11, 0 }, angle = -135, plan = 2, flip = -1 },
}
-- 길 설계도 셋(d, l). main: 큰길(마을 → 신수), rest: 쉼터가 놓일 큰길 점 번호, side: 샛길(앞 셋의 끝은 2·4·6번째 고리 우두머리 터)
local PLANS = {
  { main = { 0,0, 1000,100, 2200,1500, 3600,3300, 5200,2900, 5300,900, 4700,-1300, 6000,-3000, 7900,-2700, 8700,-700, 8500,1300, 9700,2100, 10700,1100, 11200,0 }, rest = { 5, 9 },
    side = { { 4700,-1300, 3600,-2100, 2700,-3600 }, { 5200,2900, 6200,3300, 6900,4400 }, { 8700,-700, 9600,-1800, 10500,-3000 },
      { 6200,3300, 7500,2500, 8500,1300 }, { 1000,100, 2300,-700, 3600,-2100 } } },
  { main = { 0,0, 1000,0, 2000,-1400, 3700,-2300, 5000,-1000, 4400,900, 3300,2400, 4600,4100, 6700,4000, 7500,2200, 7100,300, 8000,-1500, 9700,-1700, 10700,-900, 11200,0 }, rest = { 7, 11 },
    side = { { 3700,-2300, 2900,-2900, 2700,-3900 }, { 5000,-1000, 5700,-2300, 6600,-3800 }, { 7500,2200, 8900,2100, 10300,3000 },
      { 5700,-2300, 6900,-2500, 8000,-1500 }, { 1000,0, 1900,1300, 3300,2400 } } },
  { main = { 0,0, 1000,-200, 2500,800, 3100,2700, 4900,3700, 6300,2400, 5700,500, 4300,-700, 4100,-2700, 5900,-4000, 7900,-3500, 8500,-1600, 8100,400, 9200,1900, 10600,1400, 11200,200 }, rest = { 5, 10 },
    side = { { 4100,-2700, 3300,-2900, 2600,-3600 }, { 6300,2400, 6900,2900, 7400,3900 }, { 8500,-1600, 9500,-2000, 10700,-2900 },
      { 5700,500, 6900,900, 8100,400 }, { 1000,-200, 2400,-1300, 4300,-700 } } },
}
local sin, cos, floor, abs, min, max, pi, sqrt, atan2 = math.sin, math.cos, math.floor, math.abs, math.min, math.max, math.pi, math.sqrt, math.atan2
for _, r in ipairs(M.REGIONS) do r.a = math.rad(r.angle); r.cos, r.sin = cos(r.a), sin(r.a) end

function M.world(i, d, l)
  local r = M.REGIONS[i]
  return d * r.cos - l * r.sin, d * r.sin + l * r.cos
end
function M.locate(i, x, y)
  local r = M.REGIONS[i]
  return x * r.cos + y * r.sin, y * r.cos - x * r.sin
end

-- ── 해안: 섬 가운데에서 잰 각도마다 반지름(M.shore). 길을 다 놓은 뒤 아래에서 만든다 ──
M.SHORE = 720
M.center, M.shore, M.extent = {}, {}, {}
-- 그 방향 물가까지의 거리와 섬 가운데에서의 거리
local function reach(i, x, y)
  local c = M.center[i]
  local dx, dy = x - c.x, y - c.y
  local t = atan2(dy, dx) / (2 * pi) % 1 * M.SHORE
  local k = min(M.SHORE - 1, floor(t))
  local s = M.shore[i]
  return s[k + 1] + (s[k + 2] - s[k + 1]) * (t - k), sqrt(dx * dx + dy * dy)
end
-- 물가에서 margin 넘게 안쪽인가
function M.inside(i, x, y, margin)
  local shore, r = reach(i, x, y)
  return r < shore - (margin or 0)
end
-- 바다로 못 나가게 되돌린다
function M.clamp(i, x, y)
  local shore, r = reach(i, x, y)
  if r <= shore - 20 then return x, y end
  local c, k = M.center[i], (shore - 21) / r
  return c.x + (x - c.x) * k, c.y + (y - c.y) * k
end
-- 마을에서 멀수록 센 고리 1..6
function M.ring(x, y) return max(1, min(M.RINGS, floor((sqrt(x * x + y * y) - M.START) / M.RING) + 1)) end

-- ── 길: 설계도의 점을 지나는 부드러운 곡선(캣멀롬) + 잔 굽이 ──
-- M.paths[i][n] = { half = 반폭, x1, y1, x2, y2, … }. 1번이 큰길
local STEP = 80
local function curve(i, plan, half, wave)
  local out, flip, n = { half = half }, M.REGIONS[i].flip, #plan / 2
  local function at(k) k = max(1, min(n, k)); return plan[k * 2 - 1], plan[k * 2] * flip end
  out.knots = {}
  for k = 1, n - 1 do
    local ax, ay = at(k - 1); local bx, by = at(k); local cx, cy = at(k + 1); local ex, ey = at(k + 2)
    local len = sqrt((cx - bx) ^ 2 + (cy - by) ^ 2)
    local parts = max(2, floor(len / STEP))
    out.knots[k] = #out / 2 + 1
    for p = 0, k == n - 1 and parts or parts - 1 do
      local t = p / parts
      local a, b, c, e = -.5 * t ^ 3 + t * t - .5 * t, 1.5 * t ^ 3 - 2.5 * t * t + 1, -1.5 * t ^ 3 + 2 * t * t + .5 * t, .5 * t ^ 3 - .5 * t * t
      local w = wave * sin(2 * pi * t) * (k % 2 == 0 and 1 or -1)              -- 점 자리에서는 0
      local d, l = a * ax + b * bx + c * cx + e * ex - (cy - by) / len * w, a * ay + b * by + c * cy + e * ey + (cx - bx) / len * w
      local x, y = M.world(i, d, l)
      out[#out + 1] = x; out[#out + 1] = y
    end
  end
  out.knots[n] = #out / 2
  return out
end
M.paths, M.elites, M.bosses = {}, {}, {}
local CELL = 400
local cells = {}                                  -- 길 찾기용 바둑판: cells[i][칸] = { 조각 x1, y1, x2, y2, 반폭, … }
for i = 1, 5 do
  local plan = PLANS[M.REGIONS[i].plan]
  local paths = { curve(i, plan.main, M.ROAD, 110) }
  for k = 1, #plan.side do paths[k + 1] = curve(i, plan.side[k], M.PATH, 60) end
  M.paths[i], cells[i] = paths, {}
  M.elites[i] = {}
  for k = 1, 3 do local p = paths[k + 1]; M.elites[i][k] = { x = p[#p - 1], y = p[#p] } end
  local main = paths[1]
  M.bosses[i] = { x = main[#main - 1], y = main[#main] }
  for _, p in ipairs(paths) do
    for k = 1, #p - 3, 2 do
      local x1, y1, x2, y2, h = p[k], p[k + 1], p[k + 2], p[k + 3], p.half
      for cx = floor((min(x1, x2) - h) / CELL), floor((max(x1, x2) + h) / CELL) do
        for cy = floor((min(y1, y2) - h) / CELL), floor((max(y1, y2) + h) / CELL) do
          local key = cx * 1000 + cy
          local c = cells[i][key] or {}
          cells[i][key] = c
          local n = #c
          c[n + 1], c[n + 2], c[n + 3], c[n + 4], c[n + 5] = x1, y1, x2, y2, h
        end
      end
    end
  end
end
local function segment(x, y, x1, y1, x2, y2)       -- 점과 선분 사이 거리의 제곱
  local dx, dy = x2 - x1, y2 - y1
  local t = max(0, min(1, ((x - x1) * dx + (y - y1) * dy) / (dx * dx + dy * dy)))
  return (x - x1 - dx * t) ^ 2 + (y - y1 - dy * t) ^ 2
end
function M.onRoad(i, x, y)
  if x * x + y * y < M.HOME * M.HOME then return true end
  local c = cells[i][floor(x / CELL) * 1000 + floor(y / CELL)]
  if not c then return false end
  for k = 1, #c, 5 do if segment(x, y, c[k], c[k + 1], c[k + 2], c[k + 3]) < c[k + 4] ^ 2 then return true end end
  return false
end
-- 가장 가까운 길까지의 거리(상대를 놓을 때만 쓴다)
function M.roadGap(i, x, y)
  local best = 1e18
  for _, p in ipairs(M.paths[i]) do
    for k = 1, #p - 3, 2 do best = min(best, segment(x, y, p[k], p[k + 1], p[k + 2], p[k + 3])) end
  end
  return sqrt(best)
end
-- 해안 만들기: 큰 만과 곶 + 잔 굴곡. 길과 마을 둘레에는 땅이 넉넉히 남도록 넓힌다
for i = 1, 5 do
  local cx, cy = M.world(i, M.MIDDLE, 0)
  M.center[i] = { x = cx, y = cy }
  local need = {}
  for k = 0, M.SHORE - 1 do need[k] = 0 end
  local function keep(x, y, room)                 -- (x, y)에서 물가까지 room 넘게. 옆으로 갈수록 완만히 줄인다
    local dx, dy = x - cx, y - cy
    local r, at = sqrt(dx * dx + dy * dy), floor(atan2(dy, dx) / (2 * pi) % 1 * M.SHORE)
    for off = -60, 60 do
      local k = (at + off) % M.SHORE
      need[k] = max(need[k], r + room - (abs(off) / 60) ^ 2 * 1500)
    end
  end
  keep(0, 0, 780)
  for _, p in ipairs(M.paths[i]) do for k = 1, #p, 6 do keep(p[k], p[k + 1], 750) end end
  local s, far = {}, 0
  for k = 0, M.SHORE - 1 do
    local a = k / M.SHORE * 2 * pi
    local r = M.RADIUS * (1 + .06 * sin(2 * a + i * 2.3) + .1 * sin(3 * a + i * 1.7) + .06 * sin(5 * a + i * 2.9) + .025 * sin(9 * a + i * 4.1))
    r = max(r, need[k]) + 60 * sin(17 * a + i) * sin(2 * a + i) + 45 * sin(41 * a + i * 2) * sin(3 * a)
    s[k + 1] = r
    far = max(far, abs(r * cos(a)), abs(r * sin(a)))
  end
  for _ = 1, 6 do                                 -- 넓힌 자리의 꺾인 곳을 다듬는다
    local o = {}
    for k = 1, M.SHORE do o[k] = (s[(k - 2) % M.SHORE + 1] + s[k] * 2 + s[k % M.SHORE + 1]) / 4 end
    s = o
  end
  s[M.SHORE + 1] = s[1]
  M.shore[i], M.extent[i] = s, far
end
-- 큰길을 따라 마을에서 신수 터까지 t(0..1)만큼 간 자리
function M.along(i, t)
  local p = M.paths[i][1]
  local k = floor(max(0, min(1, t)) * (#p / 2 - 1))
  return p[k * 2 + 1], p[k * 2 + 2]
end

-- 섬마다 안전한 곳: 마을과 장승 쉼터. 상대가 못 들어오고 빨리 낫는다. pad: 포탈 자리
M.safe = {}
for i = 1, 5 do
  M.safe[i] = { { x = 0, y = 0, r = M.HOME, padX = 0, padY = 270, village = true } }
  local main = M.paths[i][1]
  for _, n in ipairs(PLANS[M.REGIONS[i].plan].rest) do
    local k = main.knots[n]
    local x, y = main[k * 2 - 1], main[k * 2]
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
