-- 토끼 영수의 나비 한 마리(2027-01-02 사용자 결정 "몸 위쪽에서 따라다니는 컨셉", 둘에서 하나로): 그림에서 몸과 떨어진 조각을 떼어,
-- 전장에서는 몸 위에서 날갯짓하며 한 박자 늦게 따라온다. 보이기만 할 뿐 규칙과 상관없다. 창·초상화·부하는 그림 그대로(나비도 함께) 그린다
local B = {}
local floor, sin, min, abs = math.floor, math.sin, math.min, math.abs
local PATH, CELL, FAR = "assets/art/spirits/rabbit.png", 1, 260
local set                                            -- { bare = 나비 없는 몸 그림, 나비 }

-- 붙어 있는 덩어리마다 칸 번호를 모은다(가장 큰 것이 몸)
local function blobs(data, w, h)
  local seen, list = {}, {}
  for start = 0, w * h - 1 do
    local _, _, _, al = data:getPixel(start % w, floor(start / w))
    if al > .5 and not seen[start] then
      local b, i = { start }, 1; seen[start] = true
      while b[i] do
        local x, y = b[i] % w, floor(b[i] / w); i = i + 1
        for dy = -1, 1 do for dx = -1, 1 do
          local u, v = x + dx, y + dy
          if u >= 0 and v >= 0 and u < w and v < h and not seen[v * w + u] then
            local _, _, _, q = data:getPixel(u, v)
            if q > .5 then seen[v * w + u] = true; b[#b + 1] = v * w + u end
          end
        end end
      end
      list[#list + 1] = b
    end
  end
  table.sort(list, function(a, b) return #a > #b end)
  return list
end
local function image(data) return require("src.view.art").crisp(love.graphics.newImage(data)) end
local function build()
  local data = love.image.newImageData(PATH)
  local w, h = data:getDimensions()
  local list = blobs(data, w, h)
  set = {}
  for n = 2, min(2, #list) do
    local b, x0, y0, x1, y1 = list[n], w, h, 0, 0
    for _, i in ipairs(b) do local x, y = i % w, floor(i / w); x0, x1, y0, y1 = min(x0, x), math.max(x1, x), min(y0, y), math.max(y1, y) end
    local bw, bh = x1 - x0 + 1, y1 - y0 + 1
    local open = love.image.newImageData(bw, bh)
    for _, i in ipairs(b) do local x, y = i % w, floor(i / w); open:setPixel(x - x0, y - y0, data:getPixel(x, y)); data:setPixel(x, y, 0, 0, 0, 0) end
    local head = floor(bw * .36)                     -- 날개를 접은 모습: 머리와 더듬이는 그대로, 날개만 반으로(칸 크기는 같다)
    local sw = head + math.max(2, floor((bw - head) * .5 + .5))
    local shut = love.image.newImageData(sw, bh)
    for y = 0, bh - 1 do for x = 0, sw - 1 do shut:setPixel(x, y, open:getPixel(x < head and x or min(bw - 1, head + floor((x - head + .5) * (bw - head) / (sw - head))), y)) end end
    set[#set + 1] = { open = image(open), shut = image(shut), w = bw, sw = sw, h = bh, mx = x0 + bw / 2, my = y0 + bh / 2 }
  end
  set.bare = image(data)
end

-- 나비를 뗀 몸 그림(a와 같은 자리·크기)
local bare
function B.body(a)
  if not set then build() end
  bare = bare or { img = set.bare, pixel = true, fine = true, cell = 1, cx = a.cx, cy = a.cy, foot = a.foot, w = a.w, h = a.h }
  return bare
end
-- 시간만큼 따라간다: (x, y)는 내 동물 발끝, flip이면 오른쪽을 본다
function B.update(x, y, flip, dt)
  if not bare then return end                        -- 아직 한 번도 그리지 않았다
  for i = 1, #set do
    local b = set[i]
    local tx, ty = x + (b.mx - bare.cx) * CELL * (flip and -1 or 1), y + (b.my - bare.foot) * CELL
    if not b.x or abs(tx - b.x) + abs(ty - b.y) > FAR then b.x, b.y = tx, ty end
    local k = min(1, dt * 10)
    b.x, b.y = b.x + (tx - b.x) * k, b.y + (ty - b.y) * k
    b.up = min(44, abs(tx - b.x) * .5)               -- 돌아볼 때는 얼굴 앞이 아니라 머리 위로 넘어간다
  end
end
function B.draw(flip, time)
  for i = 1, #set do
    local b = set[i]
    if b.x then
      local shut = (time * 5 + i * .37) % 1 > .6
      local px, py = b.x + sin(time * 1.5 + i * 2.1) * 9, b.y - b.up + sin(time * 2.7 + i * 1.3) * 7 + (shut and 2 or 0)
      love.graphics.draw(shut and b.shut or b.open, floor(px / CELL + .5) * CELL, floor(py / CELL + .5) * CELL, 0, flip and -CELL or CELL, CELL, floor(b.w / 2), floor(b.h / 2))
    end
  end
end
-- 동물 창(2027-01-02): 걸어 다니는 그림 곁에서 난다. a = 원래 그림, (x, y) 발끝, cell = 한 칸의 화면 px
function B.near(a, x, y, flip, time, cell)
  B.body(a)
  for i = 1, #set do
    local b = set[i]
    local shut = (time * 5 + i * .37) % 1 > .6
    local px, py = x + (b.mx - a.cx) * cell * (flip and -1 or 1) + sin(time * 1.5) * 8 * cell, y + (b.my - a.foot + sin(time * 2.7) * 6 + (shut and 2 or 0)) * cell
    love.graphics.draw(shut and b.shut or b.open, floor(px + .5), floor(py + .5), 0, flip and -cell or cell, cell, floor(b.w / 2), floor(b.h / 2))
  end
end
function B.count() if not set then build() end return #set end
return B
