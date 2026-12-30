-- 섬 땅 타일(2026-12-30): assets/art/tiles/<섬>.png 한 장 = 16×16 칸 8열 × 5줄
--   1줄: 바닥 4 · 길 4 / 2~3줄: 바닥↔길 경계 16 / 4~5줄: 바닥↔물(못·용암) 경계 16
--   경계 칸 번호 n = 길(물)인 모서리: 왼쪽 위 1 + 오른쪽 위 2 + 오른쪽 아래 4 + 왼쪽 아래 8
-- 세계는 64단위 칸(타일 한 픽셀 = 4단위 = 4분의 1 캔버스 한 칸). 모서리마다 바닥·길·물을 정해 칸 그림을 고른다.
-- 1024단위 덩이마다 SpriteBatch를 한 번 만들어 두고 다시 쓴다(매 프레임 새로 만들지 않는다).
local M = require("src.game.map")
local T = {}
local lg = love.graphics
local floor = math.floor
local CELL, CHUNK = 64, 16                       -- 칸 크기(세계 단위), 덩이 = 16×16칸
local NAMES = { "wood", "fire", "earth", "metal", "water", "town" }
local GROUND_ODDS = { 0, 0, 0, 0, 0, 0, 0, 1, 2, 3 }   -- 민바닥이 대부분, 잔풀·돌·무늬는 가끔
local img, quads, chunks = {}, {}, {}
-- 배꽃 마을 돌담(2026-12-30, Codex): assets/art/tiles/town-wall.png 16×16칸 8열 × 3줄
--   1줄: 윗면 4 · 앞면 4(왼쪽 끝·가운데 둘·오른쪽 끝) / 2~3줄: 바닥↔윗면 경계 16(모서리 번호 규칙은 땅 타일과 같다)
--   앞면은 위 두 모서리가 돌담, 아래 두 모서리가 바닥인 칸(경계 번호 3)에 경계 대신 깐다
local wallImg, wallQuads, wallChunks = nil, {}, {}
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
  local w, h = img[1]:getDimensions()
  for k = 0, 39 do quads[k] = lg.newQuad(k % 8 * 16, floor(k / 8) * 16, 16, 16, w, h) end
  wallImg = lg.newImage("assets/art/tiles/town-wall.png"); wallImg:setFilter("nearest", "nearest")
  for k = 0, 23 do wallQuads[k] = lg.newQuad(k % 8 * 16, floor(k / 8) * 16, 16, 16, 128, 48) end
end

-- 모서리 종류: 0 바닥, 1 길, 2 물(못·용암. 분화구는 언덕이 그린다)
local function corner(i, x, y)
  local f = M.lakeAt(i, x, y)
  if f and not f.crater then return 2 end
  if M.onRoad(i, x, y) then return 1 end
  local paths = M.paths[i]
  for n = 1, math.min(4, #paths) do              -- 신수·우두머리 터(길 끝 둥근 마당)
    local p = paths[n]
    local r = n == 1 and 190 or 150
    if (x - p[#p - 1]) ^ 2 + (y - p[#p]) ^ 2 < r * r then return 1 end
  end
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
        local want = (a == 2 or b == 2 or d == 2 or e == 2) and 2 or 1
        local n = (a == want and 1 or 0) + (b == want and 2 or 0) + (d == want and 4 or 0) + (e == want and 8 or 0)
        local q
        if n == 0 then q = GROUND_ODDS[floor(hash(cx, cy, i) * 10) + 1]
        elseif n == 15 and want == 1 then q = 4 + GROUND_ODDS[floor(hash(cx, cy, i + 9) * 10) + 1]
        else q = (want == 2 and 24 or 8) + n end
        batch:add(quads[q], wx, wy, 0, 4, 4)
      end
    end
  end
  return batch
end

-- 마을 돌담 덩이: 모서리마다 돌담인지 보고 윗면·경계·앞면을 고른다
local walls = {}
local function buildWall(ci, cj)
  local batch = lg.newSpriteBatch(wallImg, CHUNK * CHUNK, "static")
  local x0, y0, W = ci * CHUNK - 1, cj * CHUNK, CHUNK + 3       -- 앞면 끝을 고르려고 좌우 한 칸씩 더 잰다
  for v = 0, CHUNK do for u = 0, W - 1 do walls[v * W + u] = M.wallAt((x0 + u) * CELL, (y0 + v) * CELL) end end
  local function nOf(u, v)                         -- u: 0..W-2
    local s = v * W + u
    return (walls[s] and 1 or 0) + (walls[s + 1] and 2 or 0) + (walls[s + W + 1] and 4 or 0) + (walls[s + W] and 8 or 0)
  end
  for v = 0, CHUNK - 1 do
    for u = 1, CHUNK do
      local n = nOf(u, v)
      if n > 0 then
        local cx, cy = x0 + u, y0 + v
        local q
        if n == 15 then q = floor(hash(cx, cy, 31) * 4)
        elseif n == 3 then                            -- 앞면: 옆 칸도 앞면이면 가운데, 아니면 끝
          local l, r = nOf(u - 1, v) == 3, nOf(u + 1, v) == 3
          q = (l and r) and (6 + floor(hash(cx, cy, 32) * 2) - 1) or (l and 7 or 4)
          if not l and not r then q = 4 end
        else q = 8 + n end
        batch:add(wallQuads[q], cx * CELL, cy * CELL, 0, 4, 4)
      end
    end
  end
  return batch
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
      if i == M.TOWN then
        local w = wallChunks[key]
        if not w then w = buildWall(ci, cj); wallChunks[key] = w end
        lg.draw(w)
      end
    end
  end
end

return T
