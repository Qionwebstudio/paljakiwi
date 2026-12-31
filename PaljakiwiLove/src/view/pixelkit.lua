-- 명식판 딱지(공명·×2~×16·삼합·방합)만 쓰는 픽셀 부품(2026-12-31 사용자 결정: 판은 고화질, 딱지는 예전 픽셀풍).
-- 칸 하나하나를 코드로 칠한다. 나머지 부품(칸·알약·나무 단추 …)은 ArtConcepts/2026-12-29_명식판-코드픽셀/에 보관
local lg = love.graphics
local floor = math.floor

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

-- 알약·딱지: 먹 테 1 + 테 색 1 + 면, 위 1칸 윤
function PK.capsule(w, h, face, rim, outline)
  local d = love.image.newImageData(w, h)
  local r = floor(h / 2)
  rounded(d, w, h, r, { { 0, outline or rgb(28, 20, 16) }, { 1, rim }, { 2, face } })
  for x = r, w - 1 - r do set(d, x, 2, shade(face, 1.3)) end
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

return PK
