-- 그림으로 만든 땅(2027-01-01 사용자 요청): 배꽃 마을(중세풍 돌길·광장)과 수 섬(연못과 통나무다리). 나머지 섬은 tiles.lua 타일을 쓴다.
-- 그림은 assets/art/ground(tools/art/fine_land.py → mid_pixel.py, 한 칸 = 화면 4px)라 4분의 1 캔버스(V.ground4)에 네 배로 그린다(2027-01-01 사용자 결정 "좀 더 픽셀풍으로").
local M = require("src.game.map")
local T = require("src.view.tiles")
local lg = love.graphics
local floor, min, max, abs, sin = math.floor, math.min, math.max, math.abs, math.sin
local F = {}
local CELL, CHUNK = 64, 16
local WATER = 5
local img, quads, chunks = {}, {}, {}
function F.has(i) return i == M.TOWN or i == WATER end
function F.load()
  for _, n in ipairs({ "grass", "grass-flower", "pond", "cobble", "plaza", "deck", "logs-v", "logs-h", "logs-v-s", "logs-h-s" }) do
    img[n] = lg.newImage("assets/art/ground/" .. n .. ".png"); img[n]:setFilter("nearest", "nearest")
  end
  img.pond:setWrap("repeat", "repeat"); img["logs-v"]:setWrap("clamp", "repeat"); img["logs-v-s"]:setWrap("clamp", "repeat"); img["logs-h"]:setWrap("repeat", "clamp"); img["logs-h-s"]:setWrap("repeat", "clamp")
  for m = 0, 15 do for p = 0, 15 do quads[m * 16 + p] = lg.newQuad(m % 4 * 64 + p % 4 * 16, floor(m / 4) * 64 + floor(p / 4) * 16, 16, 16, 256, 256) end end
  F.pond, F.strip = lg.newQuad(0, 0, 128, 128, 128, 128), lg.newQuad(0, 0, 16, 16, 16, 16)
  T.base[WATER] = { .46, .74, .87 }; T.base[M.TOWN] = { .68, .77, .46 }        -- 건너편에서 본 섬 색·그림자 바탕
end
-- 돌길 한 덩이(1024단위): 길이 걸친 칸만
local kinds = {}
local function cobble(i, ci, cj)
  local batch, x0, y0 = lg.newSpriteBatch(img.cobble, 64, "static"), ci * CHUNK, cj * CHUNK
  for v = 0, CHUNK do for u = 0, CHUNK do kinds[v * (CHUNK + 1) + u] = T.corner(i, (x0 + u) * CELL, (y0 + v) * CELL) == 1 end end
  for v = 0, CHUNK - 1 do for u = 0, CHUNK - 1 do
    local s, cx, cy = v * (CHUNK + 1) + u, x0 + u, y0 + v
    local n = (kinds[s] and 1 or 0) + (kinds[s + 1] and 2 or 0) + (kinds[s + CHUNK + 2] and 4 or 0) + (kinds[s + CHUNK + 1] and 8 or 0)
    if n > 0 then batch:add(quads[n * 16 + cy % 4 * 4 + cx % 4], cx * CELL, cy * CELL, 0, 4, 4) end
  end end
  return batch
end
local function town(i, x0, y0, x1, y1)
  for cy = floor(y0 / 512), floor(y1 / 512) do for cx = floor(x0 / 512), floor(x1 / 512) do
    lg.draw((cx * 5 + cy * 3) % 4 < 2 and img["grass-flower"] or img.grass, cx * 512, cy * 512, 0, 4, 4)
  end end
  local size = CELL * CHUNK
  for cj = floor(y0 / size), floor(y1 / size) do for ci = floor(x0 / size), floor(x1 / size) do
    local key = ci * 4096 + cj
    chunks[key] = chunks[key] or cobble(i, ci, cj)
    lg.draw(chunks[key])
  end end
end
-- 통나무다리: 길마다 꺾이지 않는 토막으로 나눠 두고(한 번만), 걷는 방향에 맞는 그림을 이어 그린다. 꺾이는 곳은 나중 토막이 위에 겹친다
local runs
local function bridges(i)
  runs = {}
  for n = #M.paths[i], 1, -1 do                    -- 샛길 먼저, 큰길이 위
    local p = M.paths[i][n]
    local k = 1
    while k < #p - 2 do
      local flat, e = abs(p[k + 3] - p[k + 1]) < 1, k + 2
      while e < #p - 2 and (abs(p[e + 3] - p[e + 1]) < 1) == flat and (flat or abs(p[e + 2] - p[e]) < 1) do e = e + 2 end
      local wide = p.half > 80
      runs[#runs + 1] = { flat = flat, half = (wide and 212 or 148) / 2, art = (flat and "logs-h" or "logs-v") .. (wide and "" or "-s"),
        x0 = min(p[k], p[e]), x1 = max(p[k], p[e]), y0 = min(p[k + 1], p[e + 1]), y1 = max(p[k + 1], p[e + 1]) }
      k = e
    end
  end
end
local function pond(i, x0, y0, x1, y1)
  local t = T.time or 0
  local bx, by, w, h = floor(x0 / 4) * 4, floor(y0 / 4) * 4, floor(x1 - x0), floor(y1 - y0)
  F.pond:setViewport(bx / 4 + floor(sin(t * .5) * 2.5), by / 4 + floor(sin(t * .37) * 1.8), w / 4, h / 4, 128, 128)      -- 물결이 천천히 일렁인다
  lg.draw(img.pond, F.pond, bx, by, 0, 4, 4)
  for n = 1, #M.deep do                            -- 깊은 곳: 짙은 물빛
    local f = M.deep[n]
    if f.mesh and abs(f.x - (x0 + x1) / 2) < f.r * 1.4 + w / 2 and abs(f.y - (y0 + y1) / 2) < f.r + h / 2 then
      lg.setColor(.16, .46, .78, .3); lg.draw(f.mesh, f.x, f.y); lg.setColor(.1, .36, .7, .3); lg.draw(f.mesh, f.x, f.y + 6, 0, .8, .8)
    end
  end
  if not runs then bridges(i) end
  for pass = 1, 2 do                               -- 1 물에 비친 그늘, 2 통나무
    for n = 1, #runs do
      local r = runs[n]
      local ax, bx2, ay, by2 = r.x0 - r.half, r.x1 + r.half, r.y0 - r.half, r.y1 + r.half
      if bx2 > x0 and ax < x1 and by2 > y0 and ay < y1 then
        if pass == 1 then lg.setColor(.1, .32, .52, .45); lg.rectangle("fill", ax + 4, ay + 14, bx2 - ax - 8, by2 - ay - 4, 16)
        else
          local im = img[r.art]
          local iw, ih = im:getDimensions()
          lg.setColor(1, 1, 1)
          if r.flat then
            local a, b = max(ax, floor(x0 / 288) * 288), min(bx2, x1 + 8)
            a = floor(a / 4) * 4; F.strip:setViewport(a % 288 / 4, 0, (b - a) / 4, ih, iw, ih); lg.draw(im, F.strip, a, r.y0 - r.half, 0, 4, 4)
          else
            local a, b = max(ay, floor(y0 / 288) * 288), min(by2, y1 + 8)
            a = floor(a / 4) * 4; F.strip:setViewport(0, a % 288 / 4, iw, (b - a) / 4, iw, ih); lg.draw(im, F.strip, r.x0 - r.half, a, 0, 4, 4)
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
function F.disc(name, x, y, k) local im = img[name]; lg.setColor(1, 1, 1); k = (k or 1) * 4; lg.draw(im, x, y, 0, k, k, im:getWidth() / 2, im:getHeight() / 2) end
function F.draw(i, x0, y0, x1, y1) lg.setColor(1, 1, 1); if i == WATER then pond(i, x0, y0, x1, y1) else town(i, x0, y0, x1, y1) end end
return F
