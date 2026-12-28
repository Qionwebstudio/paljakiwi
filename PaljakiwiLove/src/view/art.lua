-- 그림 불러오기: 처음 쓸 때 한 번만 읽고, 투명 여백을 재서 발끝·가운데를 맞춘다.
local Art = {}
local cache = {}
local floor, abs = math.floor, math.abs
-- 픽셀아트 배율: 정수로 맞춘다(free면 그대로, 사라지는 연출용)
-- stand(들판)은 가까운 정수로, center(칸 아이콘)는 넘치지 않게 내림
local function scale(a, size, free, fit)
  local s = size / math.max(a.w, a.h)
  if a.pixel and not free then s = math.max(1, fit and floor(s) or floor(s + .5)) end
  return s
end
-- 들판의 픽셀아트는 모든 그림을 같은 배율로 그린다(화면의 픽셀 크기가 같게). 그 배율이 되는 size
Art.PIXEL = 2
function Art.fixed(a, size) if a.pixel then return math.max(a.w, a.h) * Art.PIXEL end return size end
-- 픽셀아트는 1~5% 숨쉬기 같은 작은 늘림을 무시한다(격자가 일렁이지 않게)
local function tweak(a, k) if a.pixel and abs((k or 1) - 1) < .05 then return 1 end return k or 1 end

function Art.get(path)
  local a = cache[path]
  if a then return a end
  local data = love.image.newImageData("assets/art/" .. path .. ".png")
  local w, h = data:getDimensions()
  local x0, y0, x1, y1 = w, h, 0, 0
  local pixel = math.max(w, h) <= 160          -- 작은 그림 = 픽셀아트(한 칸 = 1픽셀)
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
  if pixel then
    img = love.graphics.newImage(data)
    img:setFilter("nearest", "nearest")
    x1, y1 = x1 + 1, y1 + 1
    foot = y1                                    -- 마지막 픽셀 줄의 아래 끝
  else
    img = love.graphics.newImage(data, { mipmaps = true })
    img:setFilter("linear", "linear")
    x1, y1 = x1 + 4, y1 + 4
  end
  a = { img = img, pixel = pixel, cx = floor((x0 + x1) / 2), cy = floor((y0 + y1) / 2), foot = foot, w = x1 - x0, h = y1 - y0 }
  cache[path] = a
  return a
end

-- 발끝을 (x, y)에 두고 긴 변을 size로. flip이면 오른쪽을 본다(원본은 왼쪽 보기)
function Art.stand(a, x, y, size, flip, sx, sy, angle)
  local s = scale(a, size)
  if a.pixel then x, y = floor(x / Art.PIXEL + .5) * Art.PIXEL, floor(y / Art.PIXEL + .5) * Art.PIXEL end   -- 픽셀 칸에 맞춘다
  love.graphics.draw(a.img, x, y, angle or 0, s * tweak(a, sx) * (flip and -1 or 1), s * tweak(a, sy), a.cx, a.foot)
end

function Art.center(a, x, y, size, free)
  local s = scale(a, size, free, true)
  if a.pixel and not free then x, y = floor(x + .5), floor(y + .5) end
  love.graphics.draw(a.img, x, y, 0, s, s, a.cx, a.cy)
end

return Art
