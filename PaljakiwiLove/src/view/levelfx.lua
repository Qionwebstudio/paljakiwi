-- 레벨 업 이펙트(2027-01-01 사용자가 고름): VfxSmith "Level up"(MIT, assets/art/fx/level-up-LICENSE.txt). 시트는 tools/art/level_up.py가 만든다.
-- 시트: 176×138칸, 9열 90장, 30fps, 발 자리 (88, 114). 한 칸 = 화면 2px. 내 동물이 크면 글자만 위로 올리고 그 사이는 빛기둥을 이어 그린다.
local lg = love.graphics
local floor, min = math.floor, math.min
local L = {}
local W, H, COLS, N, FPS, FX, FY, P = 176, 138, 9, 90, 30, 88, 114, 2
local CUT, BAND = 64, 20                           -- 글자가 끝나는 줄 · 이어 그릴 빛기둥 토막 높이(칸)
local TEXT = 104                                  -- 발에서 글자 아래 끝까지(화면 px)
local img, quad, t
local small = {}                                 -- 소환 동물의 작은 이펙트: 칸 → 지난 시간
function L.load()
  img = lg.newImage("assets/art/fx/level-up.png"); img:setFilter("nearest", "nearest")
  quad = lg.newQuad(0, 0, W, H, img:getDimensions())
end
function L.start() t = 0 end
function L.startPal(slot) small[slot] = 0 end
function L.on(slot) if slot then return small[slot] ~= nil end return t ~= nil end
function L.update(dt)
  if t then t = t + dt; if t * FPS >= N then t = nil end end
  for k, v in pairs(small) do v = v + dt; small[k] = v * FPS < N and v or nil end
end
local function part(f, v, h, x, y, s) quad:setViewport(f % COLS * W, floor(f / COLS) * H + v, W, h, img:getDimensions()); lg.draw(img, quad, x, y, 0, s or P, s or P) end
-- 소환 동물(2027-01-03 사용자 요청): 같은 그림을 한 칸 1px로 그 동물 발밑에 조그맣게. 글자가 저절로 머리 위에 온다
function L.drawPal(slot, x, y)
  local v = small[slot]
  if not v then return end
  lg.setColor(1, 1, 1)
  part(min(N - 1, floor(v * FPS)), 0, H, floor(x + .5) - FX, floor(y + .5) - FY, 1)
end
-- (x, y) = 발, size = 동물 키. 글자는 체력 막대 위에 온다
function L.draw(x, y, size)
  if not t then return end
  local f = min(N - 1, floor(t * FPS))
  x, y = floor(x / P) * P - FX * P, floor(y / P) * P - FY * P
  local up = math.max(0, floor((size + 46 - TEXT) / P))      -- 올릴 칸 수
  lg.setColor(1, 1, 1)
  part(f, 0, CUT, x, y - up * P)
  local at = 0
  while at < up do local h = min(BAND, up - at); part(f, CUT, h, x, y + (CUT - up + at) * P); at = at + h end
  part(f, CUT, H - CUT, x, y + CUT * P)
end
return L
