-- 그림 불러오기: 처음 쓸 때 한 번만 읽고, 투명 여백을 재서 발끝·가운데를 맞춘다.
local Art = {}
local cache = {}

function Art.get(path)
  local a = cache[path]
  if a then return a end
  local data = love.image.newImageData("assets/art/" .. path .. ".png")
  local w, h = data:getDimensions()
  local x0, y0, x1, y1 = w, h, 0, 0
  for y = 0, h - 1, 4 do
    for x = 0, w - 1, 4 do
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
  -- 지금 그림은 손그림 임시본이라 부드럽게 줄인다. 픽셀아트로 바뀌면 이 두 줄을 지워 nearest로 그린다.
  local img = love.graphics.newImage(data, { mipmaps = true })
  img:setFilter("linear", "linear")
  a = { img = img, cx = (x0 + x1) / 2, cy = (y0 + y1) / 2, foot = y1, w = x1 - x0 + 4, h = y1 - y0 + 4 }
  cache[path] = a
  return a
end

-- 발끝을 (x, y)에 두고 긴 변을 size로. flip이면 오른쪽을 본다(원본은 왼쪽 보기)
function Art.stand(a, x, y, size, flip, sx, sy, angle)
  local s = size / math.max(a.w, a.h)
  love.graphics.draw(a.img, x, y, angle or 0, s * (sx or 1) * (flip and -1 or 1), s * (sy or 1), a.cx, a.foot)
end

function Art.center(a, x, y, size)
  local s = size / math.max(a.w, a.h)
  love.graphics.draw(a.img, x, y, 0, s, s, a.cx, a.cy)
end

return Art
