-- 지도(순수 Lua). 오행마다 가로세로로 넓은 섬 하나. 한쪽 물가의 마을에서 구불구불한 큰길이 반대편 신수 터까지 이어지고,
-- 샛길이 갈라져 우두머리 터로 가거나 다시 큰길과 만난다.
-- 월드: 다섯 섬이 오각형을 이룬다. 전통 오행 상생 그림처럼 화가 맨 위, 시계 방향으로 토·금·수·목. 이웃 섬은 상생 관계다.
-- 이웃한 섬끼리는 마주 보는 물가의 건너가기 포탈(M.gates)로 바로 오간다. 마을·쉼터 포탈은 아무 섬이나 고른다.
-- 순서는 상생(목→화→토→금→수). 동물은 그 오행의 지지다(전통: 寅卯 목, 巳午 화, 辰戌丑未 토, 申酉 금, 亥子 수).
-- 좌표: 섬마다 마을 가운데가 (0,0). (d, l) = 마을에서 섬 가운데 쪽으로 간 거리, 옆으로 벗어난 거리.
local M = {}

M.HOME = 240                 -- 섬 포탈 자리에서 길로 치는 반지름
-- 2026-12-29 사용자 요청: 섬 넓이를 4분의 1로(가로·세로 절반). 길 설계도·고리·지형 자리를 M.K배로 줄인다. 바닷길 폭·포탈 사이(1300)는 그대로
-- 2026-12-30 사용자 요청: 넓이를 다시 절반으로(가로·세로 × .7) → .5 × .7 = .35
M.K = .35
M.S = M.K / .5                 -- 2026-12-29 크기(.5) 대비 배율: 지형 크기·띄움 거리도 함께 줄인다
M.RADIUS, M.MIDDLE = 6900 * M.K, 5650 * M.K      -- 섬 평균 반지름, 마을에서 섬 가운데까지
M.START, M.RING = 2000 * M.K, 1600 * M.K         -- 첫 사냥터까지 거리, 고리 하나의 폭(마을에서 곧은 거리로 잰다)
M.RINGS = 6
M.REST_RADIUS = 240
M.PAD = 62                   -- 포탈 반지름
M.TILE = 64                  -- 땅 칸 크기(타일 한 칸). 길은 이 칸에 맞춘다
M.ROAD, M.PATH = 96, 64      -- 큰길·샛길 반폭: 큰길 3칸(192), 샛길 2칸(128)
M.REGIONS = {
  { name = "푸른 숲", animals = { 2, 3 }, angle = 198, plan = 1, flip = 1 },
  { name = "불타는 들", animals = { 5, 6 }, angle = -90, plan = 2, flip = 1 },
  { name = "잿빛 언덕", animals = { 4, 10, 1, 7 }, angle = -18, plan = 3, flip = 1 },
  { name = "금빛 벌", animals = { 8, 9 }, angle = 54, plan = 1, flip = -1 },
  { name = "깊은 못", animals = { 11, 0 }, angle = 126, plan = 2, flip = -1 },
  { name = "배꽃 마을", animals = {}, angle = 0, flip = 1, town = true },   -- 6번: 다섯 섬 한가운데 마을(2026-12-30 사용자 결정)
}
-- 가운데 마을(6번 섬): 오각형 한가운데의 둥근 섬. 대장간·의뢰 NPC·회복·부활 자리·포탈이 있고, 아주 약한 오행 몬스터가 마을 어디든 듬성듬성 다닌다.
-- 회복·부활·정기 담기는 여기서만 된다(다섯 섬의 쉼터는 없앴고, 섬 마을은 포탈 자리만 남았다).
M.TOWN, M.TOWN_R = 6, 2600               -- 마을 섬 번호, 반지름. 2026-12-30 사용자 요청: 시작 마을이라 다섯 섬(평균 반지름 2415)보다 크게(전 1472)
M.TOWN_PUSH = M.TOWN_R - 850              -- 마을이 커진 만큼 다섯 섬을 바깥으로 민다(섬 안쪽 마을 자리가 바닷길에 잘리지 않게)
-- 2027-01-02 사용자 결정 "정확한 원은 로봇 같다": 마당과 마을 터는 크기가 다른 둥근 땅 셋을 겹쳐 한쪽이 조금씩 불룩하다. { 가운데 x, y, 반지름 }
M.PLAZA = 370                            -- 가운데 마당의 대략 크기. 회복·부활·포탈 자리는 M.TOWN_YARD 안. 몬스터도 들어온다
-- 2027-01-02 사용자 결정 "마을을 너무 정중앙 말고 좀 더 왼쪽으로": 마을 한가운데를 (M.HX, M.HY)로 옮겼다. 아래 자리는 모두 거기서 잰다
M.HX, M.HY = -512, 0
local HX, HY = M.HX, M.HY
M.TOWN_YARD = { { HX - 100, HY - 35, 290 }, { HX + 125, HY + 15, 300 }, { HX - 15, HY + 140, 285 } }          -- 흙 마당
M.TOWN_ROOM = { { HX - 195, HY + 25, 590 }, { HX + 170, HY - 30, 600 }, { HX + 35, HY + 195, 560 } }           -- 마을 터(건물 자리, 걸을 수 있는 곳)
M.INN = { x = HX - 25, y = HY - 395, w = 185, h = 330 }   -- 주막(2027-01-02, 전에는 중세 성): 밑동 자리와 반너비. 걸어서 지나가지 못한다(뒤로 돌아가 숨지도 못하게 울타리까지 막음)
M.SMITH, M.NPC = { x = HX - 400, y = HY - 70 }, { x = HX + 600, y = HY - 45 }   -- 대장간·의뢰 NPC 자리(상점 건물은 2027-01-01 사용자 요청으로 없앰: 상점은 오른쪽 위 단추로만)
M.TALK = 110                             -- NPC와 말할 수 있는 거리
M.PORTAL_SPOT = 220                      -- 섬 마을(포탈 자리) 반지름: 몬스터는 못 들어오지만 회복은 없다
-- 길 설계도 셋(d, l). main: 큰길(마을 → 신수), rest: 쉼터가 놓일 큰길 점 번호, side: 샛길(앞 셋의 끝은 2·4·6번째 고리 우두머리 터)
-- angle: 오각형 가운데에서 본 섬 방향. 마을은 오각형 안쪽, 신수 터는 바깥쪽 끝이다
M.APART = 13300 * M.K                -- 이웃한 두 섬 가운데 사이
M.GATE = M.APART / 2 - 650           -- 섬 가운데에서 건너가기 포탈까지(물가 400 안쪽, 마주 보는 포탈 사이 1300)
M.GATE_RADIUS = 70
local GD, GL = M.MIDDLE - M.GATE * math.cos(math.rad(54)), M.GATE * math.sin(math.rad(54))     -- 포탈 자리(d, ±l). +l이 다음(내가 생하는) 섬 쪽
local PLANS = {
  { main = { 0,0, 1000,100, 2200,1500, 3600,3300, 5200,2900, 5300,900, 4700,-1300, 6000,-3000, 7900,-2700, 8700,-700, 8500,1300, 9700,2100, 10700,1100, 11200,0 }, rest = { 5, 9 },
    side = { { 5300,900, 3700,800 }, { 5200,2900, 6200,3300, 6900,4400 }, { 8700,-700, 9600,-1800, 10500,-3000 },
      { 6200,3300, 7500,2500, 8500,1300 }, { 1000,100, GD,-GL }, { 3600,3300, GD,GL } } },
  { main = { 0,0, 1000,0, 2000,-1400, 3700,-2300, 5000,-1000, 4400,900, 3300,2400, 4600,4100, 6700,4000, 7500,2200, 7100,300, 8000,-1500, 9700,-1700, 10700,-900, 11200,0 }, rest = { 7, 11 },
    side = { { 4400,900, 3800,0 }, { 5000,-1000, 5700,-2300, 6600,-3800 }, { 7500,2200, 8900,2100, 10300,3000 },
      { 5700,-2300, 6900,-2500, 8000,-1500 }, { 1000,0, 1900,1300, 3300,2400 }, { 3300,2400, GD,GL }, { 3700,-2300, GD,-GL } } },
  { main = { 0,0, 1000,-200, 1500,900, 2400,2800, 4900,3700, 6300,2400, 5700,500, 4300,-700, 4100,-2700, 5900,-4000, 7900,-3500, 8500,-1600, 8100,400, 9200,1900, 10600,1400, 11200,200 }, rest = { 5, 10 },
    side = { { 4300,-700, 3400,-1700 }, { 6300,2400, 6900,2900, 7150,3800 }, { 8500,-1600, 9500,-2000, 10700,-2900 },
      { 5700,500, 6900,900, 8100,400 }, { 1000,-200, GD,-GL }, { 2400,2800, GD,GL } } },
}
for _, plan in ipairs(PLANS) do                 -- 설계도 숫자를 M.K배로(포탈 자리 GD·GL은 이미 줄인 값)
  local function shrink(list) for k = 1, #list do local v = list[k]; if v ~= GD and v ~= GL and v ~= -GL then list[k] = v * M.K end end end
  shrink(plan.main)
  for _, side in ipairs(plan.side) do shrink(side) end
end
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
  if i > M.TOWN then return M.denOpen(i, x, y, max(0, margin or 0)) end      -- 굴(den.lua)
  local shore, r = reach(i, x, y)
  return r < shore - (margin or 0)
end
-- 바다로 못 나가게 되돌린다
function M.clamp(i, x, y)
  if i > M.TOWN then return x, y end                -- 굴은 M.walk가 바위로 막는다
  local shore, r = reach(i, x, y)
  if r <= shore - 20 then return x, y end
  local c, k = M.center[i], (shore - 21) / r
  return c.x + (x - c.x) * k, c.y + (y - c.y) * k
end
-- 마을에서 멀수록 센 고리 1..6
function M.ring(x, y) return max(1, min(M.RINGS, floor((sqrt(x * x + y * y) - M.START) / M.RING) + 1)) end

-- ── 길: 칸에 맞춰 계단으로 오르내리는 길(2027-01-02 사용자 결정. 참고 그림처럼 반듯한 칸 몇 개를 가다가 한 칸씩 올라서거나 내려선다. 손으로 그린 듯한 구불길은 쓰지 않는다) ──
-- 설계도의 점을 차례로 잇는다. 두 점이 비스듬하면 긴 쪽으로 몇 칸, 짧은 쪽으로 한두 칸을 번갈아 간다. 큰길 가운데는 64의 배수, 샛길 가운데는 64의 배수 + 32라서 너비가 늘 같다
-- M.paths[i][n] = { half = 반폭, x1, y1, x2, y2, … }(간격 약 STEP). 1번이 큰길
local STEP = 60                                    -- 점 간격
local function share(total, parts, seed)           -- total칸을 parts토막으로: 거의 고르되 조금씩 길이가 다르다(늘 같은 모습)
  local out, one = {}, floor(total / parts)
  for k = 1, parts do out[k] = one end
  for k = 1, total - one * parts do local at = (k * parts + seed) % parts + 1; while out[at] > one do at = at % parts + 1 end; out[at] = one + 1 end
  for k = 1, parts - 1, 2 do if (seed + k) % 3 == 0 and out[k] > 3 then out[k], out[k + 1] = out[k] - 1, out[k + 1] + 1 end end
  return out
end
local function stairs(pts, half, hold)             -- pts: 월드 좌표 점들. hold: 마지막 점은 옮기지 않는다. 돌려주는 값: 길, 실제로 지나간 점들
  local base, n, T = half == M.PATH and 32 or 0, #pts / 2, M.TILE
  local function snap(v) return floor((v - base) / T + .5) * T + base end
  local x, y = snap(pts[1]), snap(pts[2])
  local out, met, dir, sign = { half = half, x, y }, { x, y }, nil, 0
  local function go(nx, ny)                        -- 가로 또는 세로로 곧게
    local len = abs(nx - x) + abs(ny - y)
    if len == 0 then return end
    dir, sign = nx ~= x and "h" or "v", (nx - x + ny - y) > 0 and 1 or -1
    local parts = max(1, floor(len / STEP))
    for k = 1, parts do out[#out + 1] = x + (nx - x) * k / parts; out[#out + 1] = y + (ny - y) * k / parts end
    x, y = nx, ny
  end
  local function move(way, cells) if way == "h" then go(x + cells * T, y) else go(x, y + cells * T) end end
  for k = 2, n do
    local tx, ty = snap(pts[k * 2 - 1]), snap(pts[k * 2])
    local dx, dy = (tx - x) / T, (ty - y) / T
    local long = abs(dx) >= abs(dy) and "h" or "v"
    local L, S = long == "h" and dx or dy, long == "h" and dy or dx                 -- 긴 쪽·짧은 쪽으로 갈 칸 수(부호 있음)
    local short = long == "h" and "v" or "h"
    if S ~= 0 and dir == long and L * sign < 0 then                                  -- 되돌아가야 하면 먼저 옆으로 비켜서(길끼리 붙지 않게)
      local first = min(abs(S), 5); move(short, S > 0 and first or -first); S = S - (S > 0 and first or -first)
    end
    if S == 0 then move(long, L)
    else
      local l, s, ls, ss = abs(L), abs(S), L > 0 and 1 or -1, S > 0 and 1 or -1
      local rises = max(1, min(s, floor(l / 2) - 1))                                 -- 한 번에 적어도 두 칸은 곧게 간다
      local a, c = share(l, rises + 1, k * 7 + l), share(s, rises, k * 5 + s)
      for q = 1, rises do move(long, a[q] * ls); move(short, c[q] * ss) end
      move(long, a[rises + 1] * ls)
    end
    met[k * 2 - 1], met[k * 2] = tx, ty
  end
  return out, met
end
-- 월드 좌표에서 섬 가운데. 섬 안 좌표와 방향이 같다(돌리지 않는다)
M.place = {}
for i = 1, 5 do
  local a, r = M.REGIONS[i].a, M.APART / (2 * sin(pi / 5)) + M.TOWN_PUSH
  M.place[i] = { x = cos(a) * r, y = sin(a) * r }
end
M.place[M.TOWN] = { x = 0, y = 0 }               -- 가운데 마을: 섬 가운데가 곧 마을 가운데(0,0)
-- 섬 j 좌표의 (0,0)이 월드 어디인가
local function origin(j)
  if j == M.TOWN then return 0, 0 end
  local bx, by = M.world(j, M.MIDDLE, 0)
  return M.place[j].x - bx, M.place[j].y - by
end
-- 섬 i의 좌표계에서 본 섬 j의 원점(j 섬 좌표에 더하면 i 섬 좌표가 된다)
function M.offset(i, j)
  local jx, jy = origin(j); local ix, iy = origin(i)
  return jx - ix, jy - iy
end
function M.neighbors(i) return i % 5 + 1, (i + 3) % 5 + 1 end        -- 다음(상생) 섬, 앞 섬
-- 마을(섬 i)에서 처음 서는 자리: 시작·깨어남·포탈로 온 곳
function M.homeAt(i) if i == M.TOWN then return M.HX, M.HY + 90 end return 0, 90 end
M.gates = {}
for i = 1, 5 do
  local to, from = M.neighbors(i)
  M.gates[i] = {}
  for k = 1, 2 do
    local x, y = M.world(i, GD, k == 1 and GL or -GL)
    local ix, iy = M.world(i, M.MIDDLE, 0)
    local dx, dy = (ix - x) / M.GATE, (iy - y) / M.GATE            -- 섬 안쪽 방향
    M.gates[i][k] = { x = x, y = y, to = k == 1 and to or from, inX = x + dx * 190, inY = y + dy * 190, dx = -dx, dy = -dy, far = 1300 }
  end
end
-- 발밑의 건너가기 포탈
M.gates[M.TOWN] = {}                             -- 가운데 마을 ↔ 다섯 섬의 걸어가는 포탈은 길을 다 놓은 뒤 아래에서 넣는다(M.TOWN_DOORS)
function M.gateAt(i, x, y)
  for k = 1, #M.gates[i] do local s = M.gates[i][k]; if (x - s.x) ^ 2 + (y - s.y) ^ 2 < M.GATE_RADIUS ^ 2 then return s end end
end
-- 섬 to에 내리는 자리: i 섬 쪽 포탈의 조금 안쪽
function M.nearGate(i, x, y, d)                   -- 건너가기 포탈에서 d 안인가
  for k = 1, #M.gates[i] do local s = M.gates[i][k]; if (x - s.x) ^ 2 + (y - s.y) ^ 2 < d * d then return true end end
  return false
end
function M.landing(i, to)
  for k = 1, #M.gates[to] do local s = M.gates[to][k]; if s.to == i then return s.inX, s.inY end end
end
M.paths, M.elites, M.bosses = {}, {}, {}
local CELL = 400
local cells = {}                                  -- 길 찾기용 바둑판: cells[i][칸] = { 조각 x1, y1, x2, y2, 반폭, … }
for i = 1, 5 do
  local plan, flip = PLANS[M.REGIONS[i].plan], M.REGIONS[i].flip
  local paths, seen = {}, {}                       -- seen: 설계도 점 → 길이 실제로 지나간 자리(샛길이 큰길에 딱 붙게)
  local function lay(list, half)
    local pts, key, last = {}, {}, #list / 2
    for k = 1, last do
      local d, l = list[k * 2 - 1], list[k * 2]
      key[k] = d .. "," .. l
      local at = seen[key[k]]
      if at then pts[k * 2 - 1], pts[k * 2] = at[1], at[2] else pts[k * 2 - 1], pts[k * 2] = M.world(i, d, l * flip) end
    end
    local gate = list[last * 2 - 1] == GD
    local p, met = stairs(pts, half, gate or seen[key[last]])
    for k = 1, last do seen[key[k]] = seen[key[k]] or { met[k * 2 - 1], met[k * 2] } end
    paths[#paths + 1] = p
  end
  lay(plan.main, M.ROAD)
  for k = 1, #plan.side do lay(plan.side[k], M.PATH) end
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
-- 가운데 마을 길(2026-12-30 사용자 결정: 다섯 갈래 대신 만든 사람이 정한 한 갈래 순례길).
-- 광장 → 동쪽 들머리(약한 몬스터) → 북쪽 고갯길(중간 몬스터) → 서쪽 골짜기(센 요괴) → 남쪽 결투장. 길 둘레(M.TOWN_WALK)만 걸을 수 있고
-- 그 밖은 배나무 숲과 울타리로 막힌다(M.walk). 샛길 둘에는 상자가 있다(M.TOWN_BOX)
M.ARENA = { x = 0, y = 1450, w = 1000, h = 640 }  -- 결투장 흙 마당(가운데·너비·높이)
M.TOWN_WALK = 300                                   -- 길 가운데에서 이만큼까지 걸을 수 있다(몬스터는 길 옆에 선다)
-- 2027-01-02 사용자 결정: 손으로 그린 듯한 구불길 대신, 반듯한 칸으로 계단처럼 오르내리는 길(stairs). 점과 점 사이가 비스듬하면 계단이 된다
M.TOWN_ROUTE = {                                    -- 순례길 꺾는 점(마당 동쪽 → 결투장 서쪽)
  -256, 64, 832, 64, 1856, -384,                                                             -- 1구간 동쪽 들머리: 오른쪽 위로 오르는 계단
  1856, -704, 1216, -1280, 1216, -1472, 768, -1600,                                          -- 2구간 북쪽 고갯길
  -192, -1600, -640, -1408, -1152, -1408, -1792, -704,                                       -- 3구간 서쪽 골짜기: 왼쪽 아래로 내려가는 계단
  -1792, 320, -1216, 960, -1216, 1216, -832, 1408, -448, 1408 }                              -- 결투장 앞
M.TOWN_SIDES = {                                    -- 샛길
  { 1376, -96, 1376, 352, 1632, 736, 1632, 992, 1184, 1248, 416, 1248 },                    -- 동쪽 들머리 → 결투장 오른쪽 위(2027-01-02 사용자 요청)
  { 416, -1568, 416, -1376, 608, -1120 },                                                    -- 북쪽 고갯길에서 내려오는 막다른 길
  -- 2027-01-02 사용자 결정: 마을에서 바깥길로 바로 나가는 길 둘. 반듯이 꺾지 않고 비스듬히 계단으로
  { -864, 32, -1824, -352 },                                                                 -- 마을 왼쪽 → 서쪽 골짜기
  { -224, -96, -96, -736, -416, -1504 } }                                                    -- 마을 위 → 북쪽 고갯길(주막 오른쪽으로 돌아 올라간다)
-- 바깥길에서 다섯 섬으로 가는 길(2027-01-02 사용자 결정). 길 끝에 그 섬으로 건너가는 포탈이 있고, 그 앞을 문지기가 지킨다(R.GATE_BOSS)
M.TOWN_DOORS = { { -1824, -480, -2208, -672 }, { 288, -1568, 96, -2272 }, { 1824, -576, 2336, -736 }, { 1184, 1248, 1440, 1888 }, { -1056, 1312, -1376, 1888 } }
M.TOWN_BOX = { { 1610, 1230 }, { 608, -1080 } }     -- 샛길 상자 둘: 결투장 가는 샛길의 꺾이는 모퉁이 · 막다른 길 끝
local function polar(a, r) return cos(math.rad(a)) * r, sin(math.rad(a)) * r end
do
  local paths = { (stairs(M.TOWN_ROUTE, M.ROAD)) }
  M.townRoute = paths[1]                            -- 순례길 점들(앞에서 뒤로): 몬스터 순서·걸을 수 있는 곳에 쓴다
  for k = 1, #M.TOWN_SIDES do paths[#paths + 1] = (stairs(M.TOWN_SIDES[k], M.PATH)) end
  M.doorPaths = {}
  for i = 1, 5 do
    local p = (stairs(M.TOWN_DOORS[i], M.PATH))
    paths[#paths + 1], M.doorPaths[i] = p, p
    M.gates[M.TOWN][i] = { x = p[#p - 1], y = p[#p], to = i }
  end
  -- 걸을 수 있는 둘레와 울타리는 계단을 펴서 이은 부드러운 선을 따른다(울타리가 계단마다 들쭉날쭉하지 않게)
  M.townLines = {}
  for n, p in ipairs(paths) do
    local line, count, W = {}, #p / 2, 5
    for k = 1, count do
      local w, sx, sy = min(W, k - 1, count - k), 0, 0
      for q = k - w, k + w do sx, sy = sx + p[q * 2 - 1], sy + p[q * 2] end
      line[k * 2 - 1], line[k * 2] = sx / (2 * w + 1), sy / (2 * w + 1)
    end
    M.townLines[n] = line
  end
  M.paths[M.TOWN], cells[M.TOWN], M.elites[M.TOWN] = paths, {}, {}
  for _, p in ipairs(paths) do
    for k = 1, #p - 3, 2 do
      local x1, y1, x2, y2, h = p[k], p[k + 1], p[k + 2], p[k + 3], p.half
      for cx = floor((min(x1, x2) - h) / CELL), floor((max(x1, x2) + h) / CELL) do
        for cy = floor((min(y1, y2) - h) / CELL), floor((max(y1, y2) + h) / CELL) do
          local key = cx * 1000 + cy
          local c = cells[M.TOWN][key] or {}
          cells[M.TOWN][key] = c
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
-- 걸을 수 있는 곳(2026-12-30): 가운데 마을은 광장·결투장·길 둘레(M.TOWN_WALK)만, 다른 섬은 어디든
local function inRounds(list, x, y, m)             -- 겹친 둥근 땅(M.TOWN_YARD·M.TOWN_ROOM) 안인가. m: 그만큼 넓혀서
  for k = 1, #list do local c = list[k]; if (x - c[1]) ^ 2 + (y - c[2]) ^ 2 < (c[3] + m) ^ 2 then return true end end
  return false
end
function M.inYard(x, y, m) return inRounds(M.TOWN_YARD, x, y, m or 0) end
function M.inRoom(x, y, m) return inRounds(M.TOWN_ROOM, x, y, m or 0) end
M.ARENA_ROUND = 240                                 -- 결투장 둘레의 둥근 모서리
function M.nearArena(x, y, m)                      -- 결투장 흙 마당에서 m 안인가(모서리는 둥글다)
  local A, r = M.ARENA, M.ARENA_ROUND
  local dx, dy = abs(x - A.x) - (A.w / 2 + m - r), abs(y - A.y) - (A.h / 2 + m - r)
  if dx > r or dy > r then return false end
  return dx <= 0 or dy <= 0 or dx * dx + dy * dy < r * r
end
function M.walk(i, x, y)
  if i > M.TOWN then return M.denOpen(i, x, y, 24) end
  if i ~= M.TOWN then return not M.caveBlock(i, x, y) end
  local I = M.INN
  if abs(x - I.x) < I.w and y < I.y + 6 and y > I.y - I.h then return false end
  if M.inRoom(x, y) or M.nearArena(x, y, 120) then return true end
  return M.roadNear(x, y, M.TOWN_WALK)
end
-- 마을 길(순례길·샛길) 가운데에서 d 안인가
function M.roadNear(x, y, d)
  local list = M.townLines
  for n = 1, #list do
    local p = list[n]
    for k = 1, #p - 3, 2 do
      local x1, y1, x2, y2 = p[k], p[k + 1], p[k + 2], p[k + 3]
      if x > min(x1, x2) - d and x < max(x1, x2) + d and y > min(y1, y2) - d and y < max(y1, y2) + d and segment(x, y, x1, y1, x2, y2) < d * d then return true end
    end
  end
  return false
end
-- 마을 울타리(2027-01-02 사용자 결정으로 돌담에서 나무 울타리로): 걸을 수 있는 곳의 가장자리를 따라 둘러, 막힌 곳을 한눈에 알게 한다(배나무는 지나갈 수 있는 장식).
-- 자리 = 안쪽은 걸을 수 있고 바깥쪽은 막힌 가장자리 점들(간격 M.WALL_STEP). 화면이 그 자리에 말뚝을 박고 가로대로 잇는다(townview.lua)
M.WALL_STEP = 90
function M.buildWalls()
  local list, D = {}, M.WALL_STEP
  local I = M.INN
  local function add(x, y, nx, ny)
    if abs(x - I.x) < I.w + 40 and y < I.y + 60 and M.inRoom(x, y, 20) then return end         -- 주막이 막은 자리에는 담을 쌓지 않는다
    if M.walk(M.TOWN, x, y) or not M.walk(M.TOWN, x - nx * 50, y - ny * 50) then return end   -- 가장자리 바로 바깥만
    if not M.inside(M.TOWN, x, y, 30) then return end                                          -- 바다 쪽은 쌓지 않는다
    for k = 1, #list, 2 do if (list[k] - x) ^ 2 + (list[k + 1] - y) ^ 2 < (D * .75) ^ 2 then return end end
    list[#list + 1] = floor(x); list[#list + 1] = floor(y)
  end
  for n = 1, #M.townLines do                     -- 길 양옆
    local p = M.townLines[n]
    for k = 1, #p - 3, 2 do
      local x1, y1, x2, y2 = p[k], p[k + 1], p[k + 2], p[k + 3]
      local dx, dy = x2 - x1, y2 - y1
      local len = max(1, sqrt(dx * dx + dy * dy))
      local nx, ny = -dy / len, dx / len
      for j = 0, floor(len / (D * .25)) do             -- 촘촘히 훑어 굽은 곳도 끊기지 않게
        local t = j * D * .25 / len
        local x, y = x1 + dx * t, y1 + dy * t
        for side = -1, 1, 2 do add(x + nx * side * (M.TOWN_WALK + 25), y + ny * side * (M.TOWN_WALK + 25), nx * side, ny * side) end
      end
    end
    for k = 1, #p - 1, 2 do                        -- 꺾이는 곳 바깥쪽과 막다른 끝은 둥글게 잇는다
      local x, y = p[k], p[k + 1]
      local turn = 1
      if k > 1 and k < #p - 1 then turn = abs((x - p[k - 2]) * (p[k + 3] - y) - (y - p[k - 1]) * (p[k + 2] - x)) / (STEP * STEP) end
      if turn > .05 then
        for q = 0, 71 do local c, s = cos(q * pi / 36), sin(q * pi / 36); add(x + c * (M.TOWN_WALK + 25), y + s * (M.TOWN_WALK + 25), c, s) end
      end
    end
  end
  for k = 0, 431 do                              -- 마을 터 둘레
    local o, a = M.TOWN_ROOM[floor(k / 144) + 1], k * pi / 72
    local c, s = cos(a), sin(a)
    add(o[1] + c * (o[3] + 25), o[2] + s * (o[3] + 25), c, s)
  end
  local A, r = M.ARENA, M.ARENA_ROUND            -- 결투장 둘레(모서리는 둥글게)
  local hw, hh = A.w / 2 + 120, A.h / 2 + 120
  for x = r - hw, hw - r, D * .5 do add(A.x + x, A.y - hh - 25, 0, -1); add(A.x + x, A.y + hh + 25, 0, 1) end
  for y = r - hh, hh - r, D * .5 do add(A.x - hw - 25, A.y + y, -1, 0); add(A.x + hw + 25, A.y + y, 1, 0) end
  for k = 0, 71 do
    local c, s = cos(k * pi / 36), sin(k * pi / 36)
    add(A.x + (c < 0 and -1 or 1) * (hw - r) + c * (r + 25), A.y + (s < 0 and -1 or 1) * (hh - r) + s * (r + 25), c, s)
  end
  M.townWall = list
end
-- 울타리 바깥 먼 곳(배나무 숲 자리): 울타리가 나무에 가리지 않게 가장자리에서 조금 더 떨어진 곳
function M.townDeep(x, y)
  local m = 110
  if M.inRoom(x, y, m) or M.nearArena(x, y, 120 + m) then return false end
  return not M.roadNear(x, y, M.TOWN_WALK + m)
end
-- 순례길 위 t(0..1) 자리와 그 점의 진행 방향
function M.routeAt(t)
  local p = M.townRoute
  local n = #p / 2
  local k = max(1, min(n - 1, floor(t * (n - 1)) + 1))
  local dx, dy = p[k * 2 + 1] - p[k * 2 - 1], p[k * 2 + 2] - p[k * 2]
  local d = max(1, sqrt(dx * dx + dy * dy))
  return p[k * 2 - 1], p[k * 2], dx / d, dy / d
end
function M.onRoad(i, x, y)
  if i > M.TOWN then return true end                -- 굴 바닥은 단단해서 길처럼 빠르다
  if i == M.TOWN then
    if M.inYard(x, y) then return true end
    local A = M.ARENA
    if abs(x - A.x) < A.w / 2 and abs(y - A.y) < A.h / 2 then return true end   -- 결투장 흙 마당
  elseif x * x + y * y < M.HOME * M.HOME then return true end
  local c = cells[i][floor(x / CELL) * 1000 + floor(y / CELL)]
  if not c then return false end
  for k = 1, #c, 5 do if segment(x, y, c[k], c[k + 1], c[k + 2], c[k + 3]) < c[k + 4] ^ 2 then return true end end
  return false
end
-- 길 p(점 목록)를 앞에서 d만큼 간 자리와 앞 방향. d를 안 주면 길 전체 길이(상대를 길 차례로 놓을 때 쓴다)
function M.roadAt(p, d)
  if not p.long then
    local sum = { 0 }
    for k = 3, #p - 1, 2 do sum[#sum + 1] = sum[#sum] + sqrt((p[k] - p[k - 2]) ^ 2 + (p[k + 1] - p[k - 1]) ^ 2) end
    p.long = sum
  end
  local sum = p.long
  if not d then return sum[#sum] end
  local k = 1
  while k < #sum - 1 and sum[k + 1] < d do k = k + 1 end
  local x, y, dx, dy = p[k * 2 - 1], p[k * 2], p[k * 2 + 1] - p[k * 2 - 1], p[k * 2 + 2] - p[k * 2]
  local n = max(1, sqrt(dx * dx + dy * dy))
  local t = max(0, min(1, (d - sum[k]) / n))
  return x + dx * t, y + dy * t, dx / n, dy / n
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
    -- 이웃 섬 쪽은 바닷길(폭 500)을 남기고 자른다
    for n = 1, 2 do
      local at = atan2(M.gates[i][n].dy, M.gates[i][n].dx)
      local c = cos(a - at)
      if c > .45 then r = min(r, (M.APART / 2 - 250) / c) end
    end
    -- 가운데 마을 쪽도 바닷길(폭 450)을 남기고 자른다
    local tx, ty = M.offset(i, M.TOWN)
    local vx, vy = tx - cx, ty - cy
    local t = vx * cos(a) + vy * sin(a)
    local d2, D = vx * vx + vy * vy - t * t, M.TOWN_R + 450
    if t > 0 and d2 < D * D then r = min(r, t - sqrt(D * D - d2)) end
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
do                                                -- 가운데 마을: 살짝 일그러진 둥근 섬
  local s = {}
  for k = 0, M.SHORE - 1 do
    local a = k / M.SHORE * 2 * pi
    s[k + 1] = M.TOWN_R * (1 + .05 * sin(3 * a + 1) + .03 * sin(5 * a + 2) + .015 * sin(11 * a))
  end
  s[M.SHORE + 1] = s[1]
  M.center[M.TOWN], M.shore[M.TOWN], M.extent[M.TOWN] = { x = 0, y = 0 }, s, M.TOWN_R * 1.1
end
-- 큰길을 따라 마을에서 신수 터까지 t(0..1)만큼 간 자리
function M.along(i, t)
  if i > M.TOWN then return M.dens[i].inX, M.dens[i].inY end
  local p = M.paths[i][1]
  local k = floor(max(0, min(1, t)) * (#p / 2 - 1))
  return p[k * 2 + 1], p[k * 2 + 2]
end

-- 특별한 자리. pad: 포탈 자리. heal: 빨리 낫고 정기를 담고 쓰러지면 여기서 깬다. open: 몬스터도 들어온다
-- 2026-12-30 사용자 결정: 다섯 섬에는 회복할 곳이 없다(장승 쉼터 없앰). 섬 마을은 포탈 자리만(몬스터는 못 들어옴, 회복 없음)
M.safe = {}
for i = 1, 5 do
  M.safe[i] = { { x = 0, y = 0, r = M.PORTAL_SPOT, padX = 0, padY = -120, village = true } }
end
M.safe[M.TOWN] = { { x = M.HX, y = M.HY, r = M.PLAZA, padX = M.HX, padY = M.HY + 200, village = true, heal = true, open = true, town = true } }
function M.safeAt(i, x, y, margin)
  if i == M.TOWN then return M.inYard(x, y, margin) and M.safe[i][1] or nil end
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

-- ── 지형: 섬마다 다른 언덕·못·땅 무늬(2026-12-28 사용자 요청: 섬마다 특색, 언덕, 다양한 지형지물) ──
-- 언덕: 층층이 올라가는 단(올라가면 그림이 층마다 M.LIFT만큼 위로). 못(물·용암·서리 호수)과 분화구: 못 지나간다(가장자리로 미끄러진다).
-- 땅 무늬(a, b): 보기만 다르다. 모양은 일그러진 타원, 언제나 같은 자리(고정 난수)
M.LIFT, M.SQUASH = 32, .72
M.FLOOR = 1 - .3                                  -- 한 단 올라갈 때마다 줄어드는 비율(1, .7, .4)
local THEMES = {                                  -- {언덕 수, 낮은 단, 높은 단, 못 수, 무늬 a, 무늬 b, 화산 수}
  { 11, 1, 2, 5, 11, 11, 0 },                     -- 푸른 숲: 풀 언덕, 꽃밭, 이끼 숲
  { 6, 1, 2, 9, 11, 11, 6 },                      -- 불타는 들: 화산, 용암 못, 재, 갈라진 땅
  { 20, 2, 3, 1, 10, 10, 0 },                     -- 잿빛 언덕: 높은 언덕이 많다, 밭, 마른 땅
  { 12, 2, 3, 5, 13, 9, 0 },                      -- 금빛 벌: 바위 언덕, 금빛 호수, 금모래
  { 5, 1, 1, 16, 11, 11, 0 },                     -- 깊은 못: 못이 많다, 갯벌, 모래톱
}
function M.blob(f, a) return f.r * (1 + .13 * sin(2 * a + f.p) + .09 * sin(3 * a + 2 * f.p) + .05 * sin(5 * a + 3 * f.p)) end
-- 모양 안에서 어디쯤인가: 0 가운데, 1 가장자리(1보다 크면 바깥)
local function within(f, x, y, room)
  local dx, dy = x - f.x, (y - f.y) / M.SQUASH
  local d2 = dx * dx + dy * dy
  if d2 > (f.r * 1.3 + (room or 0)) ^ 2 then return 9 end
  return sqrt(d2) / M.blob(f, atan2(dy, dx))
end
-- 동물 굴을 놓고 싶은 자리(동물 번호 → 섬 번호, x, y. 포탈이 0,0). 언덕·못은 여기를 비워 두고, 굴은 여기서 가장 가까운 빈 곳에 선다(den.lua). 가까운 쪽이 쉬운 굴
M.DEN_AT = {
  [3] = { -928, -1824, 1 }, [2] = { -2848, -1824, 1 }, [5] = { -352, -864, 2 }, [6] = { 1376, -2976, 2 },
  [10] = { 1504, 288, 3 }, [1] = { 1184, -2080, 3 }, [7] = { 2208, -672, 3 }, [4] = { 2560, -2208, 3 },
  [8] = { 928, -96, 4 }, [9] = { 1056, 2656, 4 }, [11] = { -1888, 672, 5 }, [0] = { -480, 2016, 5 } }
M.hills, M.lakes, M.patches = {}, {}, {}
for i = 1, 5 do
  local t, seed = THEMES[i], 4000 + i * 977
  local function rnd(a, b) seed = seed * 16807 % 2147483647; return a + (b - a) * (seed / 2147483647) end
  local hills, lakes, patches, solid = {}, {}, {}, {}
  M.hills[i], M.lakes[i], M.patches[i] = hills, lakes, patches
  local function put(list, r, blocks, f)
    for _ = 1, 200 do                              -- 가운데 마을 쪽 물가를 깎아 자리가 줄어 더 여러 번 찾는다
      local a, d = rnd(0, 2 * pi), sqrt(rnd(0, 1)) * 7600 * M.K
      local x, y = M.center[i].x + cos(a) * d, M.center[i].y + sin(a) * d
      if M.inside(i, x, y, r + (blocks and 260 * M.S or 60)) then
        local ok = true
        if blocks then
          ok = not M.safeAt(i, x, y, r * 1.3 + 120 * M.S) and (x - M.bosses[i].x) ^ 2 + (y - M.bosses[i].y) ^ 2 > (r * 1.3 + 420 * M.S) ^ 2
          for k = 1, 2 do local e = M.gates[i][k]; if (x - e.x) ^ 2 + (y - e.y) ^ 2 < (r * 1.3 + 400 * M.S) ^ 2 then ok = false end end
          for k = 1, 3 do local e = M.elites[i][k]; if (x - e.x) ^ 2 + (y - e.y) ^ 2 < (r * 1.3 + 380 * M.S) ^ 2 then ok = false end end
          for k = 1, #solid do local o = solid[k]; if (x - o.x) ^ 2 + (y - o.y) ^ 2 < ((r + o.r) * 1.15 + 130 * M.S) ^ 2 then ok = false; break end end
          for a = 0, 11 do local w = M.DEN_AT[a]; if w[3] == i and (x - w[1]) ^ 2 + (y - w[2] + 130) ^ 2 < (r * 1.3 + 420) ^ 2 then ok = false end end
          ok = ok and M.roadGap(i, x, y) > r * 1.22 + 130 * M.S
        else
          for k = 1, #patches do local o = patches[k]; if (x - o.x) ^ 2 + (y - o.y) ^ 2 < ((r + o.r) * .75) ^ 2 then ok = false; break end end
        end
        if ok then
          f.x, f.y, f.r, f.p = floor(x), floor(y), floor(r), rnd(0, 6)
          list[#list + 1] = f
          if blocks then solid[#solid + 1] = f end
          return f
        end
      end
    end
  end
  local function few(n) return n > 0 and max(1, floor(n * .4 + .5)) or 0 end   -- 섬이 4분의 1이 되어 지형 수도 줄인다
  for _ = 1, few(t[7]) do                         -- 화산: 세 단, 꼭대기는 분화구
    local f = put(hills, rnd(480, 620) * M.S, true, { tiers = 3, crater = true })
    if f then lakes[#lakes + 1] = { x = f.x, y = f.y, r = f.r * .4, p = f.p, crater = true } end
  end
  for k = 1, few(t[1]) do put(hills, rnd(260, k % 3 == 0 and 640 or 460) * M.S, true, { tiers = floor(rnd(t[2], t[3] + .99)) }) end
  for k = 1, few(t[4]) do
    if not put(lakes, rnd(200, k % 3 == 0 and 620 or 400) * M.S, true, {}) and #lakes == 0 then put(lakes, 170 * M.S, true, {}) end   -- 자리가 없으면 작은 못이라도 하나
  end
  for k = 1, few(t[5] + t[6]) do put(patches, rnd(420, 1000) * M.S, false, { kind = k % 2 == 0 and 1 or 2 }) end
  table.sort(hills, function(a, b) return a.y < b.y end)
end
M.hills[M.TOWN], M.lakes[M.TOWN], M.patches[M.TOWN] = {}, {}, {}   -- 가운데 마을: 평지
-- 언덕의 몇 단 위인가(평지 0)
function M.tier(i, x, y)
  local list = M.hills[i]
  for k = 1, #list do
    local f = list[k]
    if abs(x - f.x) < f.r * 1.3 and abs(y - f.y) < f.r then
      local w = within(f, x, y)
      if w < 1 then
        local n = 1
        while n < f.tiers and w < 1 - n * (1 - M.FLOOR) do n = n + 1 end
        return n
      end
    end
  end
  return 0
end
-- 못·분화구 안(가장자리에서 margin까지)이면 그 못
function M.lakeAt(i, x, y, margin)
  local list = M.lakes[i]
  for k = 1, #list do
    local f = list[k]
    local far = f.r * 1.3 + (margin or 0)
    if abs(x - f.x) < far and abs(y - f.y) < far and within(f, x, y, margin and margin * 1.3) < 1 + (margin or 0) / f.r then return f end
  end
end
-- 못에 들어서면 가장자리로 밀어낸다
function M.push(i, x, y)
  local f = M.lakeAt(i, x, y, 18)
  if not f then return x, y end
  local dx, dy = x - f.x, (y - f.y) / M.SQUASH
  local d = sqrt(dx * dx + dy * dy)
  if d < 1 then dx, dy, d = 0, 1, 1 end
  local k = (M.blob(f, atan2(dy, dx)) * (1 + 18 / f.r) + .5) / d
  return f.x + dx * k, f.y + dy * k * M.SQUASH
end


-- ── 숲 덩어리(2026-12-29): 큰 나무는 고르게 흩지 않고 숲으로 뭉치고, 사이에 빈터가 생긴다 ──
-- 값 잡음(격자 FOREST_CELL마다 난수, 그 사이는 부드럽게 이음). 0..1, 클수록 빽빽한 숲. 마을·쉼터 둘레는 옅게(길 위는 화면에서 비운다)
M.FOREST_CELL, M.FOREST = 1100, .64         -- 잡음 격자 크기, 이 값을 넘으면 숲
M.WOODED = { true, true, false, false, false, false }   -- 숲이 있는 섬: 목·화만(2026-12-29 사용자 결정, 토·금·수는 나무 없음), 몬스터 자리도 이 두 섬에서만 숲을 피한다(2027-01-01)
local function noise(i, gx, gy)
  local n = math.sin(gx * 127.1 + gy * 311.7 + i * 74.7) * 43758.5453
  return n - math.floor(n)
end
function M.forest(i, x, y)
  local fx, fy = x / M.FOREST_CELL, y / M.FOREST_CELL
  local gx, gy = math.floor(fx), math.floor(fy)
  local tx, ty = fx - gx, fy - gy
  tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
  local a, b = noise(i, gx, gy), noise(i, gx + 1, gy)
  local c, d = noise(i, gx, gy + 1), noise(i, gx + 1, gy + 1)
  local v = (a + (b - a) * tx) * (1 - ty) + (c + (d - c) * tx) * ty
  if M.safeAt(i, x, y, 380) then v = v * .4 end
  return v
end
require("src.game.den")(M, cells, CELL)              -- 열두 동물 굴: 섬 번호 7~42
-- 섬에서 배꽃 마을로 걸어 돌아오는 포탈(2027-01-02): 섬 마을(포탈 자리)에서 바다 건너 마을 쪽으로 난 짧은 길 끝. 언덕·굴 자리가 바뀌지 않게 지형을 다 정한 뒤에 놓는다
M.BACK_GATE = 440
for i = 1, 5 do
  local x, y = M.world(i, -M.BACK_GATE, 0)
  x, y = floor(x / 64) * 64 + 32, floor(y / 64) * 64 + 32
  local p = (stairs({ 0, 0, x, y }, M.PATH))
  M.paths[i][#M.paths[i] + 1] = p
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
  M.gates[i][3] = { x = x, y = y, to = M.TOWN }
  local function face(s, ox, oy)                   -- 마주 보는 포탈 쪽(dx, dy)과 그 사이 거리, 내리는 자리(포탈 조금 안쪽)
    local dx, dy = ox - s.x, oy - s.y
    s.far = sqrt(dx * dx + dy * dy)
    s.dx, s.dy = dx / s.far, dy / s.far
  end
  local t, ox, oy = M.gates[M.TOWN][i], M.offset(M.TOWN, i)
  face(t, x + ox, y + oy); face(M.gates[i][3], t.x - ox, t.y - oy)
  local d = sqrt(x * x + y * y)
  M.gates[i][3].inX, M.gates[i][3].inY = x - x / d * 150, y - y / d * 150
  local q = M.doorPaths[i]
  local qx, qy = M.roadAt(q, M.roadAt(q) - 190)
  t.inX, t.inY = qx, qy
  t.bossX, t.bossY = M.roadAt(q, M.roadAt(q) - 330)        -- 문지기가 서는 곳: 포탈로 가는 길 한가운데
end
-- 수 섬은 땅 전체가 연못이고 어디든 걸어 다닌다(2027-01-01 사용자 결정): 막는 못이 없다. 길은 통나무다리(빠른 길). 옛 못 자리(M.deep)는 그리지도 막지도 않는다(확인용)
M.deep, M.lakes[5] = M.lakes[5], {}
return M
