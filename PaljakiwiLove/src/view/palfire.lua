-- 소환 동물의 오행 불길(2027-01-02 사용자 결정, 옅은 오로라를 바꿈): 발밑에서 몸 뒤를 타고 위로 타오른다. 색만 봐도 무슨 오행을 데리고 다니는지 안다.
-- 들판 픽셀에 맞춰 한 칸 2px, 반투명 없이 네 색(짙은 테두리·제 색·밝은 색·속불). 장면을 시작할 때 한 장에 모두 구워 두고, 그릴 때는 부하마다 한 번만 찍는다(저사양 폰에서도 가볍게).
local lg = love.graphics
local floor, min, max, sin, pi = math.floor, math.min, math.max, math.sin, math.pi
local F = { FPS = 12 }                             -- 초당 장면 수
local W, H, N, CELL = 46, 46, 16, 2                -- 장면 크기(칸), 장면 수, 한 칸(px)
local FOOT = 5                                     -- 발끝 아래로 내려오는 칸 수
-- 불꽃 혀 {가운데에서 옆으로, 키, 굵기, 어긋남}: 몸에 가리지 않는 양옆이 잘 보이게 벌려 놓는다
local TONGUES = { { 0, 41, 7, 0 }, { -7, 35, 5.5, 2.1 }, { 7.5, 36, 5.5, 4.4 }, { -13.5, 29, 4.5, 3.3 }, { 13.5, 28, 4.5, .9 } }
-- 떨어져 나와 올라가는 불씨 {옆으로, 처음 높이, 늦게 나오는 만큼}
local SPARKS = { { -12, 27, 0 }, { 11, 27, .37 }, { -4, 33, .7 } }
local sheet
local quads = {}                                   -- [오행 1~5][장면 1~16]
-- 그 칸이 불꽃 속으로 얼마나 깊은가(0 이하 = 바깥). up = 바닥에서 위로 몇 칸, p = 한 바퀴 도는 장면의 각
local function depth(u, up, p)
  local best = 0
  up = up - (u / 17) ^ 2 * 7                       -- 밑은 둥글게: 가장자리일수록 바닥이 올라간다
  for i = 1, #TONGUES do
    local t = TONGUES[i]
    local tall = t[2] * (.86 + .14 * sin(p * (i % 2 + 1) + t[4]))
    local h = up / tall
    if h >= 0 and h < 1 then
      local mid = t[1] * (.8 + .4 * min(1, h * 2.5) - .12 * h) + 3.4 * h * sin(up * .24 - p * 2 + t[4])        -- 물결이 아래에서 위로 지나간다
      local wide = t[3] * min(1, .55 + h * 2.4) * (1 - h) ^ .8 * (1 + .25 * sin(up * .42 - p * 3 + t[4]))
      local d = (wide - math.abs(u - mid)) / t[3] * (1 - h * .45)
      if d > best then best = d end
    end
  end
  return best
end
-- 다섯 오행 × 장면을 한 장에 굽는다(그림 데이터)
function F.bake(colors)
  local d = love.image.newImageData(W * N, H * 5)
  local step = {}
  for f = 1, N do
    local p = (f - 1) / N * 2 * pi
    for y = 0, H - 1 do for x = 0, W - 1 do
      local v = depth(x + .5 - W / 2, H - 2 - y, p)
      step[y * W + x] = v > .66 and 3 or v > .36 and 2 or v > .02 and 1 or 0
    end end
    for i = 1, #SPARKS do
      local s = SPARKS[i]
      local t = ((f - 1) / N + s[3]) % 1           -- 올라가며 작아진다
      local size, sx, sy = t < .55 and 2 or 1, floor(W / 2 + s[1] + 1.5 * sin(t * 2 * pi + i)), floor(H - 2 - s[2] - t * 13)
      for a = 0, size - 1 do for b = 0, size - 1 do if sy + b > 0 and t < .9 then step[(sy + b) * W + sx + a] = 2 end end end
    end
    for e = 1, 5 do
      local c = colors[e]
      local gray = (c[1] + c[2] + c[3]) / 3
      local tone = { {}, {}, {}, {} }              -- 테두리, 제 색, 밝은 색, 속불
      for k = 1, 3 do
        local v = max(0, min(1, gray + (c[k] - gray) * 1.45))
        tone[1][k], tone[2][k], tone[3][k], tone[4][k] = v * .42, v, v + (1 - v) * .32, v + (1 - v) * .62
      end
      for y = 0, H - 1 do for x = 0, W - 1 do
        local s = step[y * W + x]
        if s == 0 and ((x > 0 and step[y * W + x - 1] > 0) or (x < W - 1 and step[y * W + x + 1] > 0) or (y > 0 and step[(y - 1) * W + x] > 0) or (y < H - 1 and step[(y + 1) * W + x] > 0)) then s = -1 end
        if s ~= 0 then
          local t = tone[s < 0 and 1 or s + 1]
          d:setPixel((f - 1) * W + x, (e - 1) * H + y, t[1], t[2], t[3], 1)
        end
      end end
    end
  end
  return d
end
function F.load(colors)
  sheet = lg.newImage(F.bake(colors)); sheet:setFilter("nearest", "nearest")
  for e = 1, 5 do
    quads[e] = {}
    for f = 1, N do quads[e][f] = lg.newQuad((f - 1) * W, (e - 1) * H, W, H, N * W, 5 * H) end
  end
end
-- x, y: 발끝, e: 오행 0~4, clock: 그 부하의 시계(부하마다 어긋나 있다), seed: 부하마다 다른 시작 장면
function F.draw(x, y, e, clock, seed)
  lg.setColor(1, 1, 1)
  lg.draw(sheet, quads[e + 1][floor(clock * F.FPS + seed * 5) % N + 1], floor((x - W * CELL / 2) / CELL) * CELL, floor(y / CELL + FOOT - H) * CELL, 0, CELL, CELL)
end
return F
