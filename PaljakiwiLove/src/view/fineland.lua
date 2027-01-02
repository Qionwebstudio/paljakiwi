-- 그림으로 만든 땅(2027-01-01 사용자 요청): 배꽃 마을(풀밭 위 계단 흙길·흙 마당)과 수 섬(연못과 통나무다리). 나머지 섬은 tiles.lua 타일을 쓴다.
-- 그림은 assets/art/ground(tools/art/fine_land.py → mid_pixel.py, 한 칸 = 화면 2px)라 반 크기 캔버스(V.landSheet)에 두 배로 그린다(2027-01-02 사용자 결정 "좀만 덜 픽셀스럽게", 전에는 4px).
local M = require("src.game.map")
local T = require("src.view.tiles")
local lg = love.graphics
local floor, min, max, abs, sin = math.floor, math.min, math.max, math.abs, math.sin
local F = {}
local WATER = 5
local img = {}
function F.has(i) return i == M.TOWN or i == WATER end
function F.load()
  for _, n in ipairs({ "grass", "grass-flower", "pond", "deck", "logs-v", "logs-h", "logs-v-s", "logs-h-s" }) do
    img[n] = lg.newImage("assets/art/ground/" .. n .. ".png"); img[n]:setFilter("nearest", "nearest")
  end
  img.pond:setWrap("repeat", "repeat"); img["logs-v"]:setWrap("clamp", "repeat"); img["logs-v-s"]:setWrap("clamp", "repeat"); img["logs-h"]:setWrap("repeat", "clamp"); img["logs-h-s"]:setWrap("repeat", "clamp")
  F.pond, F.strip = lg.newQuad(0, 0, 256, 256, 256, 256), lg.newQuad(0, 0, 32, 32, 32, 32)
  T.base[WATER] = { .518, .8, .918 }; T.base[M.TOWN] = { .68, .77, .46 }        -- 건너편에서 본 섬 색·그림자 바탕
end
-- 배꽃 마을의 흙길·마당·결투장(2027-01-02 사용자 결정 "계단식으로 올라가거나 내려가는 느낌"): 다른 섬처럼 64단위 칸에 맞춘다. 칸 모서리가 길인지 보고 경계 칸을 고른다.
-- 흙 무늬는 땅에 붙어 8칸마다 되풀이되므로, 처음 한 번 경계 16칸 × 흙 자리 64곳을 그림 한 장(1024×1024)에 모아 두고 덩이마다 SpriteBatch로 그린다
local ffi = require("ffi")
local CELL, CHUNK = 64, 16
local atlas, cells, chunks = nil, {}, {}
local function gather()                            -- road-edge.png: 알파 128 = 흙(밝기 R/200배), 255 = 그 색, 0 = 풀밭(안 그림). tools/art/road_step.py가 만든다
  local edge, dirt, out = love.image.newImageData("assets/art/ground/road-edge.png"), love.image.newImageData("assets/art/ground/dirt.png"), love.image.newImageData(1024, 1024)
  local e, d, o = ffi.cast("uint8_t*", edge:getFFIPointer()), ffi.cast("uint8_t*", dirt:getFFIPointer()), ffi.cast("uint8_t*", out:getFFIPointer())
  for y = 0, 1023 do for x = 0, 1023 do
    local n, to = floor(y / 256) * 4 + floor(x / 256), (y * 1024 + x) * 4
    local from = ((floor(n / 8) * 32 + y % 32) * 256 + n % 8 * 32 + x % 32) * 4
    local a = e[from + 3]
    if a == 255 then for c = 0, 3 do o[to + c] = e[from + c] end
    elseif a > 0 then
      local soil, k = (y % 256 * 256 + x % 256) * 4, e[from] / 200
      for c = 0, 2 do o[to + c] = d[soil + c] * k end
      o[to + 3] = 255
    end
  end end
  atlas = lg.newImage(out); atlas:setFilter("nearest", "nearest")
  for k = 0, 1023 do cells[k] = lg.newQuad(k % 32 * 32, floor(k / 32) * 32, 32, 32, 1024, 1024) end
end
local function build(i, ci, cj)
  local batch = lg.newSpriteBatch(atlas, CHUNK * CHUNK, "static")
  for cy = cj * CHUNK, cj * CHUNK + CHUNK - 1 do for cx = ci * CHUNK, ci * CHUNK + CHUNK - 1 do
    local x, y = cx * CELL, cy * CELL
    local n = T.corner(i, x, y) + 2 * T.corner(i, x + CELL, y) + 4 * T.corner(i, x + CELL, y + CELL) + 8 * T.corner(i, x, y + CELL)
    if n > 0 then batch:add(cells[(floor(n / 4) * 8 + cy % 8) * 32 + n % 4 * 8 + cx % 8], x, y, 0, 2, 2) end
  end end
  return batch
end
local function town(i, x0, y0, x1, y1)
  for cy = floor(y0 / 512), floor(y1 / 512) do for cx = floor(x0 / 512), floor(x1 / 512) do
    lg.draw((cx * 5 + cy * 3) % 4 < 2 and img["grass-flower"] or img.grass, cx * 512, cy * 512, 0, 2, 2)
  end end
  if not atlas then gather() end
  local size = CELL * CHUNK
  for cj = floor(y0 / size), floor(y1 / size) do for ci = floor(x0 / size), floor(x1 / size) do
    local key = ci * 4096 + cj
    if not chunks[key] then chunks[key] = build(i, ci, cj) end
    lg.draw(chunks[key])
  end end
end
-- 통나무다리: 길마다 꺾이지 않는 토막으로 나눠 두고(한 번만), 걷는 방향에 맞는 그림을 이어 그린다. 꺾이는 곳은 나중 토막이 위에 겹친다.
-- 계단 길(2027-01-02)의 짧은 턱은 따로 깔지 않는다: 앞뒤 토막이 서로 닿아서, 어긋나게 이어 붙인 다리 판처럼 보인다
local runs
local function bridges(i)
  runs = {}
  for n = #M.paths[i], 1, -1 do                    -- 샛길 먼저, 큰길이 위
    local p = M.paths[i][n]
    local wide, list, k = p.half > 80, {}, 1
    while k < #p - 2 do
      local flat, e = abs(p[k + 3] - p[k + 1]) < 1, k + 2
      while e < #p - 2 and (abs(p[e + 3] - p[e + 1]) < 1) == flat and (flat or abs(p[e + 2] - p[e]) < 1) do e = e + 2 end
      list[#list + 1] = { flat = flat, half = (wide and 212 or 148) / 2, art = (flat and "logs-h" or "logs-v") .. (wide and "" or "-s"), long = abs(p[e] - p[k]) + abs(p[e + 1] - p[k + 1]),
        x0 = min(p[k], p[e]), x1 = max(p[k], p[e]), y0 = min(p[k + 1], p[e + 1]), y1 = max(p[k + 1], p[e + 1]) }
      k = e
    end
    for q = 1, #list do                            -- 턱: 앞뒤 토막보다 길지 않고, 둘이 서로 닿을 만큼 짧은 토막
      local r, u, v = list[q], list[q - 1], list[q + 1]
      r.skip = u and v and not u.skip and r.long <= (wide and 192 or 128) and r.long <= u.long and r.long <= v.long
      if not r.skip then runs[#runs + 1] = r end
    end
  end
end
function F.gaps()                                  -- 확인용: 다리가 안 깔린 길 점의 수(0이어야 한다)
  if not runs then bridges(WATER) end
  local bad = 0
  for _, p in ipairs(M.paths[WATER]) do for k = 1, #p - 1, 2 do
    for side = -1, 1 do for up = -1, 1 do
      local x, y, on = p[k] + side * (p.half - 34), p[k + 1] + up * (p.half - 34), false
      if M.onRoad(WATER, x, y) then
        for _, r in ipairs(runs) do if x >= r.x0 - r.half and x <= r.x1 + r.half and y >= r.y0 - r.half and y <= r.y1 + r.half then on = true; break end end
        if not on then bad = bad + 1 end
      end
    end end
  end end
  return bad
end
-- 연못 물은 한 가지 하늘색(사용자 그림의 132·204·234)이다. 짙은 물빛 얼룩은 2027-01-02 사용자 결정으로 없앴다
local function pond(i, x0, y0, x1, y1)
  local t = T.time or 0
  local bx, by, w, h = floor(x0 / 2) * 2, floor(y0 / 2) * 2, floor(x1 - x0), floor(y1 - y0)
  F.pond:setViewport(bx / 2 + floor(sin(t * .5) * 5), by / 2 + floor(sin(t * .37) * 3.6), w / 2, h / 2, 256, 256)      -- 물결이 천천히 일렁인다
  lg.draw(img.pond, F.pond, bx, by, 0, 2, 2)
  if not runs then bridges(i) end
  for pass = 1, 2 do                               -- 1 물에 비친 그늘, 2 통나무
    for n = 1, #runs do
      local r = runs[n]
      local ax, bx2, ay, by2 = r.x0 - r.half, r.x1 + r.half, r.y0 - r.half, r.y1 + r.half
      if bx2 > x0 and ax < x1 and by2 > y0 and ay < y1 then
        if pass == 1 then lg.setColor(.4, .66, .79); lg.rectangle("fill", ax + 4, ay + 14, bx2 - ax - 8, by2 - ay - 4, 16)
        else
          local im = img[r.art]
          local iw, ih = im:getDimensions()
          lg.setColor(1, 1, 1)
          if r.flat then
            local a, b = max(ax, floor(x0 / 288) * 288), min(bx2, x1 + 8)
            a = floor(a / 2) * 2; F.strip:setViewport(a % 288 / 2, 0, (b - a) / 2, ih, iw, ih); lg.draw(im, F.strip, a, r.y0 - r.half, 0, 2, 2)
          else
            local a, b = max(ay, floor(y0 / 288) * 288), min(by2, y1 + 8)
            a = floor(a / 2) * 2; F.strip:setViewport(0, a % 288 / 2, iw, (b - a) / 2, iw, ih); lg.draw(im, F.strip, r.x0 - r.half, a, 0, 2, 2)
          end
        end
      end
    end
  end
  for n = 1, 4 do                                  -- 신수·우두머리 터: 둥근 나무 마당
    local p = M.paths[i][n]
    local x, y, k = p[#p - 1], p[#p], (n == 1 and 200 or 158) / 226
    if x > x0 - 240 and x < x1 + 240 and y > y0 - 240 and y < y1 + 240 then F.disc("deck", x, y, k) end
  end
end
function F.disc(name, x, y, k) local im = img[name]; lg.setColor(1, 1, 1); k = (k or 1) * 2; lg.draw(im, x, y, 0, k, k, im:getWidth() / 2, im:getHeight() / 2) end
function F.draw(i, x0, y0, x1, y1) lg.setColor(1, 1, 1); if i == WATER then pond(i, x0, y0, x1, y1) else town(i, x0, y0, x1, y1) end end
return F
