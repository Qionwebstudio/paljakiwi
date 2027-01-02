-- 그림 불러오기: 처음 쓸 때 한 번만 읽고, 투명 여백을 재서 발끝·가운데를 맞춘다.
local Art = {}
local cache = {}
local floor, abs, min, max = math.floor, math.abs, math.min, math.max
-- 픽셀아트 배율: 정수로 맞춘다(free면 그대로, 사라지는 연출용)
-- stand(들판)은 가까운 정수로, center(칸 아이콘)는 넘치지 않게 내림
local function scale(a, size, free, fit)
  local s = size / math.max(a.w, a.h)
  if a.fine and not free then s = math.max(1, fit and floor(s * 2) or floor(s * 2 + .5)) / 2      -- 십이지: 한 칸 1px 그림이라 예전 2px 칸으로 센 크기의 반
  elseif a.pixel and not free then s = math.max(1, fit and floor(s) or floor(s + .5)) end
  return s
end
-- 들판의 픽셀아트는 모든 그림을 같은 배율로 그린다(화면의 픽셀 크기가 같게). 그 배율이 되는 size
Art.PIXEL = 2
-- 십이지 48마리는 한 칸 = 화면 1px(2027-01-02 사용자 결정 "동물 픽셀풍 조금만 덜", 소환 동물과 같은 촘촘함). 크기는 그대로이고 칸만 반으로 잘다.
-- 작은 창이나 아이콘으로 줄여 그릴 때는 칸이 빠지지 않게 부드럽게 줄인다(linear), 키울 때는 칸을 살린다(nearest)
local TIERS = { cubs = true, adults = true, kings = true, spirits = true }
function Art.crisp(img, mip) img:setFilter("linear", "nearest"); if mip then img:setMipmapFilter("linear", .6) end return img end
Art.PROP = 2                                       -- 들판 장식(나무·바위·집)의 한 칸. 땅도 장식도 동물과 같은 2px(2027-01-02 사용자 결정 "맵 전체를 좀만 덜 픽셀스럽게")
function Art.fixed(a, size) if a.pixel then return math.max(a.w, a.h) * (a.cell or Art.PIXEL) end return size end
-- 픽셀아트는 1~5% 숨쉬기 같은 작은 늘림을 무시한다(격자가 일렁이지 않게)
local function tweak(a, k) if a.pixel and abs((k or 1) - 1) < .05 then return 1 end return k or 1 end

-- ── 걷기 프레임: 픽셀아트 옆모습에서 다리를 찾아 번갈아 든다(2026-12-28) ──
-- 다리 = 맨 아래 줄부터 위로, 한 줄에 덩어리가 둘 이상인 동안의 구역에서 바닥에 닿는 덩어리.
-- 정렬한 다리를 하나 건너 하나씩(앞·뒤 대각선 짝) 2칸 넘게 들어 앞(왼쪽)으로, 디딘 다리는 뒤로 1칸 민다.
local function walkFrames(data, w, h, bottom)
  local function solid(x, y) local _, _, _, al = data:getPixel(x, y); return al > .5 end
  local top
  for y = bottom, 0, -1 do
    local runs, inside = 0, false
    for x = 0, w - 1 do local s = solid(x, y); if s and not inside then runs = runs + 1 end; inside = s end
    if runs >= 2 then top = y
    elseif top or y < bottom - 3 then break end    -- 맨 아래 3줄은 발 하나만 걸려도 건너뛴다
  end
  if not top or bottom - top < 2 then return nil end
  top = math.max(top, bottom - floor(h * .35))
  local label, legs = {}, {}
  for y = top, bottom do
    for x = 0, w - 1 do
      local k = y * w + x
      if not label[k] and solid(x, y) then
        local leg, stack, low, minx = {}, { x, y }, y, x
        label[k] = true
        while #stack > 0 do
          local py = table.remove(stack); local px = table.remove(stack)
          leg[#leg + 1] = px; leg[#leg + 1] = py
          if py > low then low = py end
          if px < minx then minx = px end
          for d = 1, 4 do
            local nx, ny = px + (d == 1 and 1 or d == 2 and -1 or 0), py + (d == 3 and 1 or d == 4 and -1 or 0)
            local nk = ny * w + nx
            if nx >= 0 and nx < w and ny >= top and ny <= bottom and not label[nk] and solid(nx, ny) then label[nk] = true; stack[#stack + 1] = nx; stack[#stack + 1] = ny end
          end
        end
        if low >= bottom - 3 and #leg >= 6 then leg.minx = minx; legs[#legs + 1] = leg end
      end
    end
  end
  if #legs < 2 then return nil end
  table.sort(legs, function(a, b) return a.minx < b.minx end)
  local zone = bottom - top + 1
  local lift = math.max(2, floor(zone / 3))
  local frames = {}
  for f = 1, 2 do
    local d = data:clone()
    for pass = 1, 2 do                            -- 디딘 다리 먼저, 든 다리를 위에
      for i = 1, #legs do
        local up = i % 2 == f % 2
        if (pass == 2) == up then
          local leg, colors = legs[i], {}
          local dx, dy = up and -1 or 1, up and -lift or 0
          for k = 1, #leg, 2 do local r, g, b, al = data:getPixel(leg[k], leg[k + 1]); colors[k] = { r, g, b, al } end
          for k = 1, #leg, 2 do d:setPixel(leg[k], leg[k + 1], 0, 0, 0, 0) end
          for k = 1, #leg, 2 do
            local nx, ny, c = leg[k] + dx, leg[k + 1] + dy, colors[k]
            if nx >= 0 and nx < w and ny >= 0 then d:setPixel(nx, ny, c[1], c[2], c[3], c[4]) end
          end
        end
      end
    end
    local img = love.graphics.newImage(d)
    img:setFilter("nearest", "nearest")
    frames[f] = img
  end
  return frames
end

-- 불러온 그림 중 픽셀아트가 아닌 것(긴 변 160 넘음)의 경로 목록. --shot이 찍고 나서 알린다(전부 픽셀풍인지 확인)
function Art.smooth()
  local list = {}
  for path, a in pairs(cache) do if not a.pixel then list[#list + 1] = path end end   -- 명식판 창의 손그림은 board.lua가 따로 불러와 여기 없다
  table.sort(list)
  return list
end
function Art.get(path)
  local a = cache[path]
  if a then return a end
  local data = love.image.newImageData("assets/art/" .. path .. ".png")
  local w, h = data:getDimensions()
  local x0, y0, x1, y1 = w, h, 0, 0
  local pixel = math.max(w, h) <= 300          -- 작은 그림 = 픽셀아트(한 칸 = 1픽셀). 큰 지형물은 290칸까지
  local step = pixel and 1 or 4
  for y = 0, h - 1, step do
    for x = 0, w - 1, step do
      local _, _, _, alpha = data:getPixel(x, y)
      if alpha > .3 then
        if x < x0 then x0 = x end
        if x > x1 then x1 = x end
        if y < y0 then y0 = y end
        if y > y1 then y1 = y end
      end
    end
  end
  if x1 < x0 then x0, y0, x1, y1 = 0, 0, w, h end
  -- 손그림 임시본은 부드럽게 줄이고, 픽셀아트는 nearest + 정수 배율로 그린다
  local img, foot = nil, y1
  local fine = TIERS[path:match("^(%a+)/") or ""]
  if pixel then
    img = love.graphics.newImage(data, fine and { mipmaps = true } or nil)
    if fine then Art.crisp(img, true) else img:setFilter("nearest", "nearest") end
    x1, y1 = x1 + 1, y1 + 1
    foot = y1                                    -- 마지막 픽셀 줄의 아래 끝
  else
    img = love.graphics.newImage(data, { mipmaps = true })
    img:setFilter("linear", "linear")
    x1, y1 = x1 + 4, y1 + 4
  end
  a = { img = img, pixel = pixel, fine = fine, cell = fine and 1 or nil, cx = floor((x0 + x1) / 2), cy = floor((y0 + y1) / 2), foot = foot, w = x1 - x0, h = y1 - y0 }
  -- 걷기 프레임(떠 있는 영수는 빼고): a.walk = { 앞, 뒤 } 같은 자리·크기의 그림
  if pixel and not fine and path:sub(1, 6) ~= "field/" and path:sub(1, 6) ~= "icons/" then
    local f = walkFrames(data, w, h, y1 - 1)
    if f then
      a.walk = {}
      for k = 1, 2 do a.walk[k] = { img = f[k], pixel = true, cx = a.cx, cy = a.cy, foot = a.foot, w = a.w, h = a.h } end
    end
  end
  cache[path] = a
  return a
end

-- 발끝을 (x, y)에 두고 긴 변을 size로. flip이면 오른쪽을 본다(원본은 왼쪽 보기)
function Art.stand(a, x, y, size, flip, sx, sy, angle)
  local s = scale(a, size)
  if a.pixel then local c = a.cell or Art.PIXEL; x, y = floor(x / c + .5) * c, floor(y / c + .5) * c end   -- 픽셀 칸에 맞춘다
  sx, sy = s * tweak(a, sx) * (flip and -1 or 1), s * tweak(a, sy)
  if a.quad then love.graphics.draw(a.img, a.quad, x, y, angle or 0, sx, sy, a.cx, a.foot)      -- 동작 띠의 한 장면(motion.lua)
  else love.graphics.draw(a.img, x, y, angle or 0, sx, sy, a.cx, a.foot) end
end

-- 배꽃 마을·바위 그림(2027-01-01): 1px 그림을 tools/art/mid_pixel.py로 줄인 한 칸 = 화면 2px(Art.PROP) 픽셀 그림. 여백을 재지 않고 그림 아래 끝이 발끝이다
local fines = {}
function Art.fine(path)
  local a = fines[path]
  if a then return a end
  local img = love.graphics.newImage("assets/art/" .. path .. ".png")
  img:setFilter("nearest", "nearest")
  local w, h = img:getDimensions()
  a = { img = img, pixel = true, cell = Art.PROP, cx = floor(w / 2), cy = floor(h / 2), foot = h - 1, w = w, h = h, ow = w * Art.PROP / 2, oh = h * Art.PROP / 2 }      -- 맨 아래 한 줄은 외곽선
  fines[path] = a
  return a
end
-- 들판 장식: 모두 한 칸 2px(2027-01-02 사용자 결정). 원래 그림이 2px 칸이라 그대로 쓴다
function Art.field(path) if path:sub(1, 5) == "town/" then return Art.fine(path) end return Art.get(path) end
-- 들판 장식용 반 해상도 그림(2026-12-30): 2×2칸을 1칸으로(가장 많은 색, 같으면 어두운 색). 한 칸 = 화면 4px(cell)로 그려
-- 크기는 원래와 같고 픽셀만 굵어진다. ow·oh = 원래 칸 수(그림자·가림 계산은 이것으로)
local halves = {}
function Art.half(path)
  local h = halves[path]
  if h then return h end
  local a = Art.get(path)
  if not a.pixel then halves[path] = a; return a end
  local src = love.image.newImageData("assets/art/" .. path .. ".png")
  local w, hh = src:getDimensions()
  local W, H = math.ceil(w / 2), math.ceil(hh / 2)
  local d = love.image.newImageData(W, H)
  local r, g, b, al = {}, {}, {}, {}
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local n = 0
      for k = 0, 3 do
        local px, py = x * 2 + k % 2, y * 2 + floor(k / 2)
        if px < w and py < hh then
          local cr, cg, cb, ca = src:getPixel(px, py)
          if ca > .5 then n = n + 1; r[n], g[n], b[n], al[n] = cr, cg, cb, 1 end
        end
      end
      if n >= 2 then
        local best, bestN, bestL = 1, 0, 9
        for i = 1, n do
          local c = 0
          for j = 1, n do if abs(r[i] - r[j]) + abs(g[i] - g[j]) + abs(b[i] - b[j]) < .02 then c = c + 1 end end
          local l = r[i] * .3 + g[i] * .59 + b[i] * .11
          if c > bestN or c == bestN and l < bestL then best, bestN, bestL = i, c, l end
        end
        d:setPixel(x, y, r[best], g[best], b[best], 1)
      end
    end
  end
  local img = love.graphics.newImage(d)
  img:setFilter("nearest", "nearest")
  h = { img = img, pixel = true, cell = Art.PIXEL * 2, cx = floor(a.cx / 2), cy = floor(a.cy / 2), foot = math.ceil(a.foot / 2), w = math.ceil(a.w / 2), h = math.ceil(a.h / 2), ow = a.w, oh = a.h }
  halves[path] = h
  return h
end

-- 큰 픽셀 그림을 2/3로(대장 신수, 2027-01-01): 3칸을 2칸으로, 겹치는 칸 가운데 가장 많은 색(같으면 어두운 색). 한 칸은 그대로 화면 2px이라 캐릭터와 픽셀 크기가 같다
local thirds = {}
-- 계단 모양 타원(그림자·발밑 고리): 가로줄을 한 칸(cell, 없으면 2px) 높이로 쌓는다. line = 고리 두께(칸 수, 없으면 속을 채움)
local lg = love.graphics
function Art.oval(x, y, rx, ry, line, cell)
  cell = cell or Art.PROP
  local rows = max(1, floor(ry / cell + .5))
  local X, Y = floor(x / cell + .5) * cell, floor(y / cell + .5) * cell
  for k = -rows, rows - 1 do
    local m = k + .5
    local w = floor(rx * (1 - (m / rows) ^ 2) ^ .5 / cell + .5) * cell
    local o = math.abs(m) + 1                      -- 바깥 줄의 너비까지 이어서 고리가 끊기지 않게
    local i = line and o < rows and math.min(w - line * cell, floor(rx * (1 - (o / rows) ^ 2) ^ .5 / cell + .5) * cell) or 0
    if w <= 0 then
    elseif i > 0 then lg.rectangle("fill", X - w, Y + k * cell, w - i, cell); lg.rectangle("fill", X + i, Y + k * cell, w - i, cell)
    else lg.rectangle("fill", X - w, Y + k * cell, w * 2, cell) end
  end
end
function Art.third(path)
  local h = thirds[path]
  if h then return h end
  local a = Art.get(path)
  if not a.pixel or a.data or max(a.w, a.h) < 90 then thirds[path] = a; return a end
  local src = love.image.newImageData("assets/art/" .. path .. ".png")
  local w, hh = src:getDimensions()
  local W, H = math.ceil(w * 2 / 3), math.ceil(hh * 2 / 3)
  local d = love.image.newImageData(W, H)
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local x0, y0, best, bestN, clear, count = floor(x * 1.5), floor(y * 1.5), nil, 0, 0, {}
      for py = y0, min(hh - 1, floor(y * 1.5 + 1)) do
        for px = x0, min(w - 1, floor(x * 1.5 + 1)) do
          local r, g, b, al = src:getPixel(px, py)
          local way = (x % 2 == 0 and (px == x0 and 2 or 1) or (px == x0 and 1 or 2)) * (y % 2 == 0 and (py == y0 and 2 or 1) or (py == y0 and 1 or 2))
          if al <= .5 then clear = clear + way
          else
            local k = floor(r * 255 + .5) * 65536 + floor(g * 255 + .5) * 256 + floor(b * 255 + .5)
            local c = count[k] or { 0, r, g, b }
            c[1] = c[1] + way; count[k] = c
          end
        end
      end
      for _, c in pairs(count) do
        local n = c[1] - (c[2] * .3 + c[3] * .59 + c[4] * .11) * .5
        if not best or n > bestN then best, bestN = c, n end
      end
      if best and clear < 5 then d:setPixel(x, y, best[2], best[3], best[4], 1) end
    end
  end
  local img = love.graphics.newImage(d)
  img:setFilter("nearest", "nearest")
  h = { img = img, pixel = true, cx = floor(a.cx * 2 / 3), cy = floor(a.cy * 2 / 3), foot = math.ceil(a.foot * 2 / 3), w = math.ceil(a.w * 2 / 3), h = math.ceil(a.h * 2 / 3) }
  thirds[path] = h
  return h
end

-- 몸 넓이를 area칸에 맞춘 그림(소환 동물, 2027-01-01 사용자 결정: 등급이 올라도 크기는 그대로). 한 칸 = 화면 1px로 그린다.
-- 키울 때는 먼저 계단을 다듬어 두 배로 늘리고(Scale2x), 그다음 겹치는 칸의 평균에 가장 가까운 원래 색으로 줄인다(가장 넓은 색으로 고르면 얼굴과 무늬가 지글거린다)
local sizes = {}
Art.PAL_AREA = 1500                                -- 소환 동물의 몸 넓이(px², 2027-01-02 사용자 요청으로 1120에서 키움: 길이 약 1.16배). tools/art/motion_sheet.py PAL_AREA와 같은 값
function Art.sized(path, area)
  local h = sizes[path]
  if h then return h end
  local a = Art.get(path)
  if not a.pixel then sizes[path] = a; return a end
  local src = a.data or love.image.newImageData("assets/art/" .. path .. ".png")
  local w, hh = src:getDimensions()
  local px, n = {}, 0                            -- 색 번호(투명 = -1)
  for y = 0, hh - 1 do
    for x = 0, w - 1 do
      local r, g, b, al = src:getPixel(x, y)
      if al > .5 then n = n + 1; px[y * w + x] = floor(r * 255 + .5) * 65536 + floor(g * 255 + .5) * 256 + floor(b * 255 + .5) else px[y * w + x] = -1 end
    end
  end
  local s, cx, foot = math.sqrt(area / max(1, n)), a.cx, a.foot
  if s > 1 then
    local big, W = {}, w * 2
    for y = 0, hh - 1 do
      for x = 0, w - 1 do
        local p = px[y * w + x]
        local u, d = y > 0 and px[(y - 1) * w + x] or -1, y < hh - 1 and px[(y + 1) * w + x] or -1
        local l, r = x > 0 and px[y * w + x - 1] or -1, x < w - 1 and px[y * w + x + 1] or -1
        local at = y * 2 * W + x * 2
        big[at] = l == u and l ~= d and u ~= r and u or p
        big[at + 1] = u == r and u ~= l and r ~= d and r or p
        big[at + W] = d == l and d ~= r and l ~= u and l or p
        big[at + W + 1] = r == d and r ~= u and d ~= l and d or p
      end
    end
    px, w, hh, s, cx, foot = big, W, hh * 2, s / 2, cx * 2, foot * 2
  end
  local W, H, k = math.ceil(w * s), math.ceil(hh * s), 1 / s
  local d = love.image.newImageData(W, H)
  local pal, seen = {}, {}                       -- 원래 그림의 색 {빨강, 초록, 파랑}
  for i = 0, w * hh - 1 do
    local c = px[i]
    if c >= 0 and not seen[c] then seen[c] = true; pal[#pal + 1] = { floor(c / 65536), floor(c / 256) % 256, c % 256 } end
  end
  for y = 0, H - 1 do
    for x = 0, W - 1 do
      local x0, x1, y0, y1, full, r, g, b = x * k, (x + 1) * k, y * k, (y + 1) * k, 0, 0, 0, 0
      for v = floor(y0), min(hh - 1, math.ceil(y1) - 1) do
        for u = floor(x0), min(w - 1, math.ceil(x1) - 1) do
          local c, way = px[v * w + u], (min(x1, u + 1) - max(x0, u)) * (min(y1, v + 1) - max(y0, v))
          if c >= 0 then full, r, g, b = full + way, r + floor(c / 65536) * way, g + floor(c / 256) % 256 * way, b + c % 256 * way end
        end
      end
      if full >= k * k * .5 then
        r, g, b = r / full, g / full, b / full
        local best, bestN = pal[1], 1e9
        for q = 1, #pal do
          local c = pal[q]
          local off = (c[1] - r) ^ 2 + (c[2] - g) ^ 2 + (c[3] - b) ^ 2
          if off < bestN then best, bestN = c, off end
        end
        d:setPixel(x, y, best[1] / 255, best[2] / 255, best[3] / 255, 1)
      end
    end
  end
  local img = love.graphics.newImage(d)
  img:setFilter("nearest", "nearest")
  h = { img = img, pixel = true, cx = floor(cx * s + .5), foot = math.ceil(foot * s) }
  sizes[path] = h
  return h
end

-- 코드로 만든 그림을 경로 이름으로 등록한다(그림 파일처럼 Art.get·Art.half로 꺼낸다)
function Art.put(path, a) cache[path], halves[path], thirds[path] = a, a, a end

-- 그림 파일이 있는지(한 번만 확인)
local known = {}
function Art.exists(path)
  local k = known[path]
  if k == nil then k = love.filesystem.getInfo("assets/art/" .. path .. ".png") ~= nil; known[path] = k end
  return k
end

-- 걷는 중의 그림: 앞 → 서기 → 뒤 → 서기 (t = 걸음 시간)
function Art.step(a, t)
  if not a.walk then return a end
  local p = floor(t * 10) % 4
  return p == 0 and a.walk[1] or p == 2 and a.walk[2] or a
end

function Art.center(a, x, y, size, free)
  local s = scale(a, size, free, true)
  if a.pixel and not free then x, y = floor(x + .5), floor(y + .5) end
  love.graphics.draw(a.img, x, y, 0, s, s, a.cx, a.cy)
end

-- 아이콘: 테두리 없이 그림만(2026-12-31 사용자 결정: 하얀 테두리는 전장 메뉴 아이콘 10개에만)
function Art.icon(a, x, y, size, alpha)
  love.graphics.setColor(1, 1, 1, alpha or 1)
  Art.center(a, x, y, size)
end
-- 전장 메뉴 아이콘(왼쪽 위 6개·오른쪽 세로 5개): 그림 모양 그대로 하얀 테두리 3px.
-- 긴 변 50칸, 동물과 같은 한 칸 = 화면 1px(2027-01-02 사용자 요청: 조금 작게, 조금 덜 픽셀스럽게. 전에는 30칸 × 2px). 그림은 tools/art/menu_icons.py가 원본에서 줄인다
local menus = {}
function Art.menu(path)
  local a = menus[path]
  if not a then
    local img = Art.crisp(love.graphics.newImage("assets/art/" .. path .. ".png"))
    a = { img = img, cx = floor(img:getWidth() / 2), cy = floor(img:getHeight() / 2) }; menus[path] = a
  end
  return a
end
local function stamp(a, x, y) love.graphics.draw(a.img, floor(x + .5), floor(y + .5), 0, 1, 1, a.cx, a.cy) end
function Art.menuGem(x, y) love.graphics.setColor(1, 1, 1); stamp(Art.menu("menu/gem"), x, y) end      -- 머리판의 다이아
local white
local AROUND = { -1, 0, 1, 0, 0, -1, 0, 1, -.7, -.7, .7, -.7, -.7, .7, .7, .7 }
function Art.menuIcon(a, x, y)
  white = white or love.graphics.newShader("vec4 effect(vec4 c, Image i, vec2 t, vec2 s) { return vec4(c.rgb, c.a * step(.5, Texel(i, t).a)); }")
  love.graphics.setShader(white); love.graphics.setColor(1, 1, 1)
  for k = 1, #AROUND, 2 do stamp(a, x + AROUND[k] * 3, y + AROUND[k + 1] * 3) end
  love.graphics.setShader()
  stamp(a, x, y)
end
-- 글자 줄로 만든 작은 픽셀 그림(그림 파일이 없는 아이콘). colors: 글자 → 색
function Art.glyph(rows, colors)
  local w, h = #rows[1], #rows
  local data = love.image.newImageData(w, h)
  for y = 1, h do for x = 1, w do local c = colors[rows[y]:sub(x, x)]; if c then data:setPixel(x - 1, y - 1, c[1], c[2], c[3], 1) end end end
  local img = love.graphics.newImage(data)
  img:setFilter("nearest", "nearest")
  return { img = img, pixel = true, cx = floor(w / 2), cy = floor(h / 2), foot = h, w = w, h = h }
end

return Art
