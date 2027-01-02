-- 그림으로 만든 땅(2027-01-01 사용자 요청): 배꽃 마을(풀밭 위 흙길·흙 마당)과 수 섬(연못과 통나무다리). 나머지 섬은 tiles.lua 타일을 쓴다.
-- 그림은 assets/art/ground(tools/art/fine_land.py → mid_pixel.py, 한 칸 = 화면 4px)라 4분의 1 캔버스(V.ground4)에 네 배로 그린다(2027-01-01 사용자 결정 "좀 더 픽셀풍으로").
local M = require("src.game.map")
local T = require("src.view.tiles")
local lg = love.graphics
local floor, min, max, abs, sin = math.floor, math.min, math.max, math.abs, math.sin
local F = {}
local WATER = 5
local img = {}
function F.has(i) return i == M.TOWN or i == WATER end
function F.load()
  for _, n in ipairs({ "grass", "grass-flower", "pond", "dirt", "deck", "logs-v", "logs-h", "logs-v-s", "logs-h-s" }) do
    img[n] = lg.newImage("assets/art/ground/" .. n .. ".png"); img[n]:setFilter("nearest", "nearest")
  end
  img.pond:setWrap("repeat", "repeat"); img.dirt:setWrap("repeat", "repeat"); img["logs-v"]:setWrap("clamp", "repeat"); img["logs-v-s"]:setWrap("clamp", "repeat"); img["logs-h"]:setWrap("repeat", "clamp"); img["logs-h-s"]:setWrap("repeat", "clamp")
  F.pond, F.strip = lg.newQuad(0, 0, 128, 128, 128, 128), lg.newQuad(0, 0, 16, 16, 16, 16)
  T.base[WATER] = { .46, .74, .87 }; T.base[M.TOWN] = { .68, .77, .46 }        -- 건너편에서 본 섬 색·그림자 바탕
end
-- 배꽃 마을의 흙길과 마당(2027-01-02 사용자 결정 "각지고 정확한 원은 로봇 같다"): 길 가장자리와 마당 둘레가 손으로 그린 듯 살짝 울퉁불퉁하다.
-- 모양은 메시로 한 번만 만들고(늘 같은 모습), 겹쳐 그린다: 짙은 풀 가장자리 → 파인 흙벽 → 흙. 흙을 아래로 조금 내려 위쪽에만 흙벽이 보인다(살짝 파인 느낌)
local LAYERS = { { e = 7, y = 0, c = { .40, .43, .2 } }, { e = 2, y = 0, c = { .55, .42, .27 } }, { e = -2, y = 5, c = { 1, 1, 1 }, soil = true } }
local function wave(s, seed, big, small)           -- -big..big의 완만한 흔들림 + 잔 흔들림
  return (love.math.noise(s / 340, seed) - .5) * 2 * big + (love.math.noise(s / 95, seed + 40) - .5) * 2 * small
end
local function soilMesh(list, mode, layer)
  for k = 1, #list do local v = list[k]; v[2] = v[2] + layer.y; v[3], v[4] = v[1] / 512, v[2] / 512 end
  local m = lg.newMesh(list, mode, "static")
  if layer.soil then m:setTexture(img.dirt) end
  return m
end
local function road(p, seed, layer)                -- 길 하나: 왼쪽·오른쪽 가장자리가 따로 흔들리는 띠
  local list, s, n = {}, 0, #p / 2
  for k = 1, n do
    local a, b = max(1, k - 1), min(n, k + 1)
    local dx, dy = p[b * 2 - 1] - p[a * 2 - 1], p[b * 2] - p[a * 2]
    local d = max(1, math.sqrt(dx * dx + dy * dy))
    local x, y = p[k * 2 - 1], p[k * 2]
    local steps = k < n and 3 or 1                  -- 점 사이를 셋으로 나눠 잔 흔들림까지
    for q = 0, steps - 1 do
      local t = q / 3
      local px, py = x + (k < n and (p[k * 2 + 1] - x) * t or 0), y + (k < n and (p[k * 2 + 2] - y) * t or 0)
      local l, r = p.half + layer.e + wave(s, seed, 11, 5), p.half + layer.e + wave(s, seed + 9, 11, 5)
      list[#list + 1] = { px - dy / d * l, py + dx / d * l }; list[#list + 1] = { px + dy / d * r, py - dx / d * r }
      s = s + 20
    end
  end
  return soilMesh(list, "strip", layer)
end
local function round(cx, cy, reach, seed, layer)   -- 둥근 땅: reach(각도) = 가운데에서 가장자리까지
  local list, N = { { cx, cy } }, 120
  for q = 0, N do
    local a = q % N * 2 * math.pi / N
    local c, s = math.cos(a), math.sin(a)
    local r = reach(c, s, a) + layer.e + (love.math.noise(c * 1.7 + seed, s * 1.7) - .5) * 30 + (love.math.noise(c * 6 + seed, s * 6) - .5) * 14
    list[#list + 1] = { cx + c * r, cy + s * r }
  end
  return soilMesh(list, "fan", layer)
end
local function yardReach(c, s)                     -- 겹친 둥근 땅 셋(M.TOWN_YARD)의 바깥선
  local best = 0
  for k = 1, #M.TOWN_YARD do
    local o = M.TOWN_YARD[k]
    local along = c * o[1] + s * (o[2] - 40)
    best = max(best, along + math.sqrt(max(0, along * along - o[1] ^ 2 - (o[2] - 40) ^ 2 + o[3] ^ 2)))
  end
  return best
end
local function arenaReach(c, s) local A = M.ARENA; return (abs(c / (A.w / 2)) ^ 5 + abs(s / (A.h / 2)) ^ 5) ^ -.2 end      -- 모서리가 둥근 네모
local soil
local function dig()
  soil = {}
  for l = 1, #LAYERS do
    local layer, list = LAYERS[l], {}
    for n = #M.paths[M.TOWN], 1, -1 do
      local p = M.paths[M.TOWN][n]
      list[#list + 1] = road(p, n * 17, layer)
      for _, k in ipairs({ 1, #p - 1 }) do list[#list + 1] = round(p[k], p[k + 1], function() return p.half - 4 end, n * 5 + k, layer) end      -- 길 끝
    end
    list[#list + 1] = round(0, 40, yardReach, 3, layer); list[#list + 1] = round(M.ARENA.x, M.ARENA.y, arenaReach, 8, layer)
    soil[l] = list
  end
end
local function town(i, x0, y0, x1, y1)
  for cy = floor(y0 / 512), floor(y1 / 512) do for cx = floor(x0 / 512), floor(x1 / 512) do
    lg.draw((cx * 5 + cy * 3) % 4 < 2 and img["grass-flower"] or img.grass, cx * 512, cy * 512, 0, 4, 4)
  end end
  if not soil then dig() end
  for l = 1, #LAYERS do
    lg.setColor(LAYERS[l].c)
    for n = 1, #soil[l] do lg.draw(soil[l][n]) end
  end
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
