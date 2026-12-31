-- 섬 땅 타일(2026-12-30): assets/art/tiles/<섬>.png 한 장 = 16×16 칸 8열 × 5줄
--   1줄: 바닥 4 · 길 4 / 2~3줄: 바닥↔길 경계 16(2027-01-01부터 안 씀) / 4~5줄: 바닥↔물(못·용암) 경계 16
--   경계 칸 번호 n = 길(물)인 모서리: 왼쪽 위 1 + 오른쪽 위 2 + 오른쪽 아래 4 + 왼쪽 아래 8
-- 세계는 64단위 칸(타일 한 픽셀 = 4단위 = 4분의 1 캔버스 한 칸). 모서리마다 바닥·길·물을 정해 칸 그림을 고른다.
-- 길은 칸으로 찍지 않는다(칸으로 찍으면 너비가 들쑥날쑥하다): 너비가 일정한 띠를 살짝 파인 모양으로 그린다(T.roads, 2027-01-01 사용자 요청)
-- 1024단위 덩이마다 SpriteBatch를 한 번 만들어 두고 다시 쓴다(매 프레임 새로 만들지 않는다).
local M = require("src.game.map")
local T = {}
local lg = love.graphics
local floor = math.floor
local CELL, CHUNK = 64, 16                       -- 칸 크기(세계 단위), 덩이 = 16×16칸
local NAMES = { "wood", "fire", "earth", "metal", "water", "town" }
local GROUND_ODDS = { 0, 0, 0, 0, 0, 0, 0, 1, 2, 3 }   -- 민바닥이 대부분, 잔풀·돌·무늬는 가끔
local img, quads, chunks = {}, {}, {}
T.base = {}                                     -- 섬마다 민바닥 평균색(바닥 밑칠·그림자·건너편 섬 색)
local function hash(a, b, c) local v = math.sin(a * 127.1 + b * 311.7 + c * 74.7) * 43758.5453; return v - floor(v) end

function T.load()
  for i = 1, #NAMES do
    local data = love.image.newImageData("assets/art/tiles/" .. NAMES[i] .. ".png")
    local r, g, b = 0, 0, 0
    for y = 0, 15 do for x = 0, 15 do local pr, pg, pb = data:getPixel(x, y); r, g, b = r + pr, g + pg, b + pb end end
    T.base[i] = { r / 256, g / 256, b / 256 }
    img[i] = lg.newImage(data); img[i]:setFilter("nearest", "nearest")
    chunks[i] = {}
  end
  T.loadRoads()
  local w, h = img[1]:getDimensions()
  for k = 0, 39 do quads[k] = lg.newQuad(k % 8 * 16, floor(k / 8) * 16, 16, 16, w, h) end
end

-- 모서리 종류: 0 바닥, 2 물(못·용암. 분화구는 언덕이 그린다)
local function corner(i, x, y)
  local f = M.lakeAt(i, x, y)
  if f and not f.crater then return 2 end
  return 0
end
local kinds = {}
local function build(i, ci, cj)
  local batch = lg.newSpriteBatch(img[i], CHUNK * CHUNK, "static")
  local x0, y0 = ci * CHUNK, cj * CHUNK
  for v = 0, CHUNK do for u = 0, CHUNK do kinds[v * (CHUNK + 1) + u] = corner(i, (x0 + u) * CELL, (y0 + v) * CELL) end end
  local reach = M.extent[i] + CELL * 2
  local c = M.center[i]
  for v = 0, CHUNK - 1 do
    for u = 0, CHUNK - 1 do
      local cx, cy = x0 + u, y0 + v
      local wx, wy = cx * CELL, cy * CELL
      if math.abs(wx - c.x) < reach and math.abs(wy - c.y) < reach and M.inside(i, wx + 32, wy + 32, -CELL * 1.5) then
        local s = v * (CHUNK + 1) + u
        local a, b, d, e = kinds[s], kinds[s + 1], kinds[s + CHUNK + 2], kinds[s + CHUNK + 1]   -- 왼위·오위·오아래·왼아래
        local n = (a == 2 and 1 or 0) + (b == 2 and 2 or 0) + (d == 2 and 4 or 0) + (e == 2 and 8 or 0)
        local q = n == 0 and GROUND_ODDS[floor(hash(cx, cy, i) * 10) + 1] or 24 + n
        batch:add(quads[q], wx, wy, 0, 4, 4)
      end
    end
  end
  return batch
end

-- ── 길: 땅보다 살짝 낮은 흙길 ──
-- 길 모양(띠 + 끝의 둥근 마당)을 섬마다 메시로 만들어 두고 겹쳐 그려 파인 느낌을 낸다(빛은 왼쪽 위에서):
--   땅 가장자리 밝은 선 → 위·왼쪽 벽(밝은 줄, 짙은 줄) → 벽 그늘 → 바닥(타일 그림의 길 무늬)
-- 겹마다 위쪽·왼쪽을 보는 가장자리만 안으로 들인다: LAYERS = { 위쪽 들이기, 왼쪽 들이기 }(세계 단위, 4 = 땅 캔버스 한 칸)
local LAYERS = { { 0, 0 }, { 4, 0 }, { 12, 4.4 }, { 20, 8.8 } }
local roads, roadBase = {}, {}
local ELITE, BOSS = 150, 190                       -- 우두머리·신수 터 반지름
local function shape(i, up, left)
  local v = {}
  local function point(x, y) v[#v + 1] = { x, y, x / 512, y / 512 } end
  local function edge(x, y, nx, ny, r)             -- (x, y)에서 바깥 방향 (nx, ny)로 r만큼 간 가장자리
    r = r - math.max(0, -ny) * up - math.max(0, -nx) * left
    return x + nx * r, y + ny * r
  end
  local function disc(x, y, r)
    local n = r > 100 and 48 or 20
    for k = 1, n do
      local a, b = (k - 1) / n * 2 * math.pi, k / n * 2 * math.pi
      point(x, y); point(edge(x, y, math.cos(a), math.sin(a), r)); point(edge(x, y, math.cos(b), math.sin(b), r))
    end
  end
  for n, p in ipairs(M.paths[i]) do
    local h, count = p.half, #p / 2
    local lx, ly, rx, ry
    for k = 1, count do
      local a, b = math.max(1, k - 1), math.min(count, k + 1)
      local dx, dy = p[b * 2 - 1] - p[a * 2 - 1], p[b * 2] - p[a * 2]
      local d = math.max(1, math.sqrt(dx * dx + dy * dy))
      local x, y, nx, ny = p[k * 2 - 1], p[k * 2], -dy / d, dx / d
      local x1, y1 = edge(x, y, nx, ny, h)
      local x2, y2 = edge(x, y, -nx, -ny, h)
      if lx then point(lx, ly); point(rx, ry); point(x1, y1); point(rx, ry); point(x1, y1); point(x2, y2) end
      lx, ly, rx, ry = x1, y1, x2, y2
    end
    disc(p[1], p[2], h)
    disc(p[#p - 1], p[#p], i ~= M.TOWN and (n == 1 and BOSS or n <= 4 and ELITE) or h)
  end
  if i == M.TOWN then
    local A = M.ARENA
    local x0, y0, x1, y1 = A.x - A.w / 2 + left, A.y - A.h / 2 + up, A.x + A.w / 2, A.y + A.h / 2
    point(x0, y0); point(x1, y0); point(x1, y1); point(x0, y0); point(x1, y1); point(x0, y1)
  end
  return v
end
function T.loadRoads()
  for i = 1, #NAMES do
    local data = love.image.newImageData("assets/art/tiles/" .. NAMES[i] .. ".png")
    local r, g, b = 0, 0, 0
    for y = 0, 15 do for x = 64, 79 do local pr, pg, pb = data:getPixel(x, y); r, g, b = r + pr, g + pg, b + pb end end
    roadBase[i] = { r / 256, g / 256, b / 256 }
    local tex = love.image.newImageData(128, 128)  -- 길 칸 8×8을 이어 붙인 되풀이 무늬
    for ty = 0, 7 do for tx = 0, 7 do tex:paste(data, tx * 16, ty * 16, 64 + GROUND_ODDS[floor(hash(tx, ty, i + 9) * 10) + 1] * 16, 0, 16, 16) end end
    local im = lg.newImage(tex); im:setFilter("nearest", "nearest"); im:setWrap("repeat", "repeat")
    roads[i] = {}
    for k = 1, #LAYERS do roads[i][k] = lg.newMesh(shape(i, LAYERS[k][1], LAYERS[k][2]), "triangles", "static") end
    roads[i][#LAYERS]:setTexture(im)
  end
end
local function tone(c, k) lg.setColor(math.min(1, c[1] * k), math.min(1, c[2] * k), math.min(1, c[3] * k)) end
function T.roads(i)
  local m, land, road = roads[i], T.base[i], roadBase[i]
  tone(land, 1.14); lg.draw(m[1], 0, -4); lg.draw(m[1], -4, 0); tone(land, 1.22); lg.draw(m[1], 0, 4); lg.draw(m[1], 4, 0)
  tone(land, .68); lg.draw(m[1]); tone(land, .5); lg.draw(m[2])
  tone(road, .8); lg.draw(m[3])
  lg.setColor(1, 1, 1); lg.draw(m[4])
end

-- 화면에 걸친 덩이만 그린다(세계 좌표 범위)
function T.draw(i, x0, y0, x1, y1)
  local size = CELL * CHUNK
  local list = chunks[i]
  lg.setColor(1, 1, 1)
  for cj = floor(y0 / size), floor(y1 / size) do
    for ci = floor(x0 / size), floor(x1 / size) do
      local key = ci * 4096 + cj
      local b = list[key]
      if not b then b = build(i, ci, cj); list[key] = b end
      lg.draw(b)
    end
  end
end

return T
