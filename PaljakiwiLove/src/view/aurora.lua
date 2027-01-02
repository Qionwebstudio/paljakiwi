-- 소환 동물 뒤의 옅은 오로라(2027-01-02 사용자 요청): 제 오행 색 빛 커튼이 몸 뒤에서 천천히 일렁인다.
-- 들판 픽셀에 맞춰 한 칸 2px, 진하기는 네 단계. 일렁이는 장면을 시작할 때 한 장에 모두 구워 두고, 그릴 때는 부하마다 한 번만 찍는다(저사양 폰에서도 가볍게).
local lg = love.graphics
local floor, min, max, sin, pi = math.floor, math.min, math.max, math.sin, math.pi
local A = { ALPHA = .68, FPS = 7 }                 -- 가장 진한 곳의 진하기, 초당 장면 수
local W, H, N, CELL = 54, 48, 16, 2                -- 장면 크기(칸), 장면 수, 한 칸(px)
local sheet
local quads = {}                                   -- [오행 1~5][장면 1~16]
-- 커튼 한 겹: 아래 끝은 물결치고, 위로 갈수록 옅어진다. 세로 빛살이 옆으로 흐른다. p = 한 바퀴 도는 장면의 각
local function veil(x, y, p, n)
  local u = (x + .5) / W * 2 - 1                   -- -1 왼쪽 ~ 1 오른쪽
  local side = max(0, 1 - u * u) ^ .45             -- 양옆은 사라진다
  local foot = H - 6 - n * 9 + 4.5 * sin(u * 4.2 + p + n * 2.4)
  local ray = .5 + .3 * sin(u * 21 + 2 * p + n * 1.3) + .2 * sin(u * 34 - p + n * 4)      -- 세로 빛살: 곳에 따라 길고 짧다
  local tall = (H - 14 - n * 4) * side * (.35 + .65 * ray)
  local up = foot - y
  if up < 0 or up > tall then return 0 end
  if up < 3 then return side * .8 end              -- 물결치는 밝은 아래 끝
  return side * (1 - up / tall) * (.25 + .75 * ray)
end
function A.load(colors)
  local d = love.image.newImageData(W * N, H * 5)
  for e = 1, 5 do
    local c, v = colors[e], {}
    local gray = (c[1] + c[2] + c[3]) / 3
    for k = 1, 3 do v[k] = max(0, min(1, gray + (c[k] - gray) * 1.5 + .06)) end      -- 땅 위에서도 무슨 색인지 보이게 조금 더 선명하게
    quads[e] = {}
    for f = 1, N do
      local p = (f - 1) / N * 2 * pi
      for y = 0, H - 1 do for x = 0, W - 1 do
        local a = max(veil(x, y, p, 0), veil(x, y, p, 1) * .75)
        local step = floor(min(1, a * 1.15) * 4 + .45)      -- 0~4단계
        if step > 0 then
          local light = .4 * max(0, y / H - .35)     -- 아래쪽일수록 밝은 빛, 위는 제 색
          d:setPixel((f - 1) * W + x, (e - 1) * H + y, v[1] + (1 - v[1]) * light, v[2] + (1 - v[2]) * light, v[3] + (1 - v[3]) * light, min(4, step) / 4)
        end
      end end
    end
  end
  sheet = lg.newImage(d); sheet:setFilter("nearest", "nearest")
  for e = 1, 5 do for f = 1, N do quads[e][f] = lg.newQuad((f - 1) * W, (e - 1) * H, W, H, N * W, 5 * H) end end
end
-- x, y: 발끝, e: 오행 0~4, clock: 그 부하의 시계(부하마다 어긋나 있다), seed: 부하마다 다른 시작 장면
function A.draw(x, y, e, clock, seed)
  lg.setColor(1, 1, 1, A.ALPHA)
  lg.draw(sheet, quads[e + 1][floor(clock * A.FPS + seed * 5) % N + 1], floor((x - W * CELL / 2) / CELL) * CELL, floor((y - H * CELL + 12) / CELL) * CELL, 0, CELL, CELL)
end
return A
