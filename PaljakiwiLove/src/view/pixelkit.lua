-- 픽셀 부품을 코드로 한 칸씩 칠해 만든다(2026-12-29). 명식판 칸·테두리·알약·딱지·나무 단추·아이콘·태극.
-- 줄인 손그림은 글자·선이 깨져서, 모양이 분명하도록 칸 단위로 다시 그린다. 그림은 B.init에서 한 번만 만든다.
local lg = love.graphics
local floor, sqrt, atan2, pi = math.floor, math.sqrt, math.atan2, math.pi

local PK = {}

local function rgb(r, g, b, a) return { r / 255, g / 255, b / 255, (a or 255) / 255 } end
PK.rgb = rgb
local function shade(c, k) return { math.min(1, c[1] * k), math.min(1, c[2] * k), math.min(1, c[3] * k), c[4] or 1 } end
PK.shade = shade

local function image(data)
  local im = lg.newImage(data)
  im:setFilter("nearest", "nearest")
  return im
end
local function set(d, x, y, c) if x >= 0 and y >= 0 and x < d:getWidth() and y < d:getHeight() then d:setPixel(x, y, c[1], c[2], c[3], c[4] or 1) end end

-- 칸 (x, y)가 모서리 반지름 r인 둥근 네모(0..w-1, 0..h-1) 안인가(칸 가운데로 잰다)
local function inside(x, y, w, h, r)
  local cx, cy = x + .5, y + .5
  local qx = cx < r and r or (cx > w - r and w - r or cx)
  local qy = cy < r and r or (cy > h - r and h - r or cy)
  local dx, dy = cx - qx, cy - qy
  return dx * dx + dy * dy <= r * r
end
-- 둥근 네모 겹: layers = { {안쪽으로 들어간 칸, 색}, ... } 바깥부터
local function rounded(d, w, h, r, layers)
  for _, l in ipairs(layers) do
    local s, c = l[1], l[2]
    for y = s, h - 1 - s do
      for x = s, w - 1 - s do
        if inside(x - s, y - s, w - 2 * s, h - 2 * s, math.max(0, r - s)) then set(d, x, y, c) end
      end
    end
  end
end

-- 명식 칸: 먹 테두리 1 + 금 테 1 + 면(위쪽 윤, 아래 그늘)
function PK.tile(w, h, face)
  local d = love.image.newImageData(w, h)
  rounded(d, w, h, 5, { { 0, rgb(28, 20, 16) }, { 1, rgb(214, 168, 86) }, { 2, rgb(28, 20, 16) }, { 3, face } })
  local light, dark = shade(face, 1.18), shade(face, .78)
  for y = 3, h - 4 do
    for x = 3, w - 4 do
      local _, _, _, a = d:getPixel(x, y)
      if a > 0 then
        local yy = y - 3
        if yy < 2 then set(d, x, y, light)                       -- 위쪽 윤 2칸
        elseif y >= h - 6 then set(d, x, y, dark) end             -- 아래 그늘 2칸
      end
    end
  end
  for x = 6, floor(w * .45) do set(d, x, 4, shade(face, 1.45)) end   -- 반짝 줄
  return image(d)
end
-- 빛 테: 칸 둘레 2칸 금빛(바깥 1칸은 옅게)
function PK.glow(w, h, c)                         -- 칸보다 사방 2칸 큰 빛 테: 바깥 1칸 반투명 + 진한 3칸
  local d = love.image.newImageData(w, h)
  rounded(d, w, h, 8, { { 0, { c[1], c[2], c[3], .6 } }, { 1, c }, { 4, { 0, 0, 0, 0 } } })
  -- 안쪽을 비운다(겹 칠하기라 투명을 덮어 쓴다)
  for y = 4, h - 5 do for x = 4, w - 5 do
    if inside(x - 4, y - 4, w - 8, h - 8, 4) then d:setPixel(x, y, 0, 0, 0, 0) end
  end end
  return image(d)
end
-- 알약·딱지: 먹 테 1 + 테 색 1 + 면, 위 1칸 윤
function PK.capsule(w, h, face, rim, outline)
  local d = love.image.newImageData(w, h)
  local r = floor(h / 2)
  rounded(d, w, h, r, { { 0, outline or rgb(28, 20, 16) }, { 1, rim }, { 2, face } })
  for x = r, w - 1 - r do set(d, x, 2, shade(face, 1.3)) end
  return image(d)
end
-- 나무 단추: 먹 테 + 나무 면 + 위 윤 + 아래 두께(depth칸). face·side를 주면 다른 색 단추(옻칠 확정 단추)
function PK.wood(w, h, depth, face, side)
  local d = love.image.newImageData(w, h)
  face, side = face or rgb(176, 112, 56), side or rgb(104, 60, 28)
  local hi = shade(face, 1.25)
  rounded(d, w, h, 4, { { 0, rgb(40, 22, 10) }, { 1, side } })
  local top = love.image.newImageData(w, h - depth)
  rounded(top, w, h - depth, 4, { { 0, rgb(40, 22, 10) }, { 1, face } })
  for x = 4, w - 5 do top:setPixel(x, 2, hi[1], hi[2], hi[3], 1) end
  for y = 0, h - depth - 1 do for x = 0, w - 1 do
    local r, g, b, a = top:getPixel(x, y)
    if a > 0 then d:setPixel(x, y, r, g, b, a) end
  end end
  return image(d)
end
-- 칸 모양 줄(rows)로 아이콘. "X" = 색, 아래 1칸 그림자
function PK.icon(rows, c, shadow)
  local w, h = #rows[1], #rows
  local d = love.image.newImageData(w, h + 1)
  for y = 1, h do for x = 1, w do
    if rows[y]:sub(x, x) == "X" then set(d, x - 1, y, shadow) end
  end end
  for y = 1, h do for x = 1, w do
    if rows[y]:sub(x, x) == "X" then set(d, x - 1, y - 1, c) end
  end end
  return image(d)
end
-- ↻ 다시 돌리기(12×12 손으로 찍음): 두께 2칸 고리, 오른쪽 위 끝에 아래를 보는 화살촉
PK.REROLL = {
  "...XXXXX....",
  "..XXXXXXXX..",
  ".XX.....XXX.",
  "XX.....XXXXX",
  "XX......XXX.",
  "XX.......X..",
  "XX..........",
  "XX........XX",
  ".XX......XX.",
  ".XXX....XXX.",
  "..XXXXXXXX..",
  "....XXXX....",
}
-- 손으로 찍은 글자(줄마다 같은 길이). 글꼴(Galmuri11)보다 작거나 획을 고친 곳에만 쓴다
function PK.width(rows) return #rows[1] end
-- "★ 공명" 9칸 높이(Galmuri11 11칸보다 조금 작게)
PK.RESONANCE = {
  "..........XXXXXX...XXXX..X",
  "...X...........X...X..X.XX",
  "..XXX..........X...X..X..X",
  "XXXXXXX......X.....XXXX.XX",
  ".XXXXX....XXXXXXX........X",
  "..XXX......XXXXX....XXXXX.",
  ".XX.XX....X.....X..X.....X",
  ".X...X....X.....X..X.....X",
  "...........XXXXX....XXXXX.",
}
-- "양": Galmuri11 글자에서 ㅑ 가로획 두 개를 오른쪽으로 2칸 늘림
PK.YANG = {
  "..XXX....X...",
  ".X...X...XXX.",
  "X.....X..X...",
  "X.....X..XXX.",
  ".X...X...X...",
  "..XXX....X...",
  ".............",
  "..XXXXXXX....",
  ".X.......X...",
  ".X.......X...",
  "..XXXXXXX....",
}
PK.SWAP = {                                                     -- ⇄ 줄 바꾸기
  ".......X....",
  ".......XX...",
  "XXXXXXXXXX..",
  "XXXXXXXXXX..",
  ".......XX...",
  ".......X....",
  "....X.......",
  "...XX.......",
  "..XXXXXXXXXX",
  "..XXXXXXXXXX",
  "...XX.......",
  "....X.......",
}
PK.COLUMN = {                                                   -- ↓↑ 기둥 바꾸기
  "..XX....XX..",
  "..XX...XXXX.",
  "..XX..XXXXXX",
  "..XX....XX..",
  "..XX....XX..",
  "..XX....XX..",
  "..XX....XX..",
  "..XX....XX..",
  "..XX....XX..",
  "XXXXXX..XX..",
  ".XXXX...XX..",
  "..XX....XX..",
}
-- 태극(음양 문양): 분명한 원 테두리 + S자로 나뉜 두 면 + 반대 색 점 둘. d = 지름(칸)
function PK.taegeuk(n, light, dark, edge)
  local d = love.image.newImageData(n, n)
  local c = n / 2
  local R = c - 1                                               -- 테두리 안 반지름
  for y = 0, n - 1 do for x = 0, n - 1 do
    local dx, dy = x + .5 - c, y + .5 - c
    local dist = sqrt(dx * dx + dy * dy)
    if dist <= c then
      local col
      if dist > R then col = edge
      else
        local top2 = dx * dx + (dy + R / 2) ^ 2                   -- 위 작은 원(반지름 R/2)
        local bot2 = dx * dx + (dy - R / 2) ^ 2
        local isLight
        if top2 <= (R / 2) ^ 2 then isLight = true               -- 위 작은 원 = 밝은 면
        elseif bot2 <= (R / 2) ^ 2 then isLight = false
        else isLight = dx < 0 end                                -- 왼쪽 반 = 밝은 면
        local dot = R * .2 + .35
        if top2 <= dot * dot then isLight = false end            -- 반대 색 점
        if bot2 <= dot * dot then isLight = true end
        col = isLight and light or dark
      end
      set(d, x, y, col)
    end
  end end
  return image(d)
end
-- 반투명 둥근 판(리롤 비용 칸): 면 + 1칸 테
function PK.panel(w, h, r, face, rim)
  local d = love.image.newImageData(w, h)
  rounded(d, w, h, r, { { 0, rim }, { 1, face } })
  return image(d)
end

-- 여러 색 픽셀 그림: rows의 글자마다 map[글자] 색, "."은 투명
function PK.glyph(rows, map)
  local d = love.image.newImageData(#rows[1], #rows)
  for y = 1, #rows do for x = 1, #rows[1] do
    local c = map[rows[y]:sub(x, x)]
    if c then set(d, x - 1, y - 1, c) end
  end end
  return image(d)
end
-- 다이아(위 화면 다이아와 같은 모양, 한 칸 = 화면 2px)
PK.GEM = { "...kkkkkkk...", "..kwwcwccbk..", ".kwwcwwccbbk.", "kwwccwwcccbbk", "kkkkkkkkkkkkk", "kcccbccbbbddk", ".kccbccbbddk.", "..kccccbbdk..", "...kccbbdk...", "....kcbdk....", ".....kdk.....", "......k......" }
-- 금전(명식 뽑기 비용): 네모 구멍 엽전 12칸
PK.COIN = { "....kkkk....", "..kkwwwwkk..", ".kwwggggggk.", ".kwgggggggk.", "kwggkkkkggdk", "kwggk..kggdk", "kwggk..kggdk", "kwggkkkkggdk", ".kgggggggdk.", ".kggggggddk.", "..kkddddkk..", "....kkkk...." }

return PK
