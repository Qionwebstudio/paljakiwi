-- 열두 동물 굴 그리기(2027-01-01, 규칙은 src/game/den.lua): 섬의 동굴 입구와 표지판, 굴 안 바닥·벽·등불·문, 지도.
-- 오행마다 모양이 다르다: 목 속 빈 큰 나무 · 화 용암이 흐르는 화산 · 토 고인돌 · 금 금수정 바위 · 수 얼음 동굴.
-- 모두 코드로 만든 임시 픽셀 그림(들판 땅과 같이 한 칸 4px). 나중에 Codex 그림으로 바꿔 끼운다.
local M = require("src.game.map")
local G = require("src.saju.ganji")
local Art = require("src.view.art")
local lg = love.graphics
local floor, max, min, abs, sin, cos, sqrt, pi = math.floor, math.max, math.min, math.abs, math.sin, math.cos, math.sqrt, math.pi
local D = {}
local K                                             -- view.lua가 넘긴 도구(outlined, face, time, ELEMENT, CREAM …)
local INK = { .09, .08, .12 }
local PX = 4                                        -- 한 칸

-- ── 잡음: 128칸마다 되풀이되는 표(한 번만 만든다). 굵은 무늬와 잔 무늬 ──
local WIDE, FINE = {}, {}
local function hash(a, b, c) local v = sin(a * 127.1 + b * 311.7 + c * 74.7) * 43758.5453; return v - floor(v) end
do
  local function field(out, step, seed)
    local n = 128 / step
    for y = 0, 127 do
      for x = 0, 127 do
        local gx, gy = floor(x / step), floor(y / step)
        local tx, ty = x / step - gx, y / step - gy
        tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
        local a, b = hash(gx % n, gy % n, seed), hash((gx + 1) % n, gy % n, seed)
        local c, d = hash(gx % n, (gy + 1) % n, seed), hash((gx + 1) % n, (gy + 1) % n, seed)
        out[y * 128 + x] = (a + (b - a) * tx) * (1 - ty) + (c + (d - c) * tx) * ty
      end
    end
  end
  field(WIDE, 16, 3); field(FINE, 4, 8)
end
local function wide(x, y) return WIDE[floor(y) % 128 * 128 + floor(x) % 128] end
local function fine(x, y) return FINE[floor(y) % 128 * 128 + floor(x) % 128] end

-- ── 오행마다 색 ── rock: 어두운 것부터 다섯, floor: 바닥 넷, top: 벽 위, glow: 빛나는 것 둘
local SKIN = {
  { rock = { { .2, .13, .1 }, { .31, .2, .14 }, { .43, .29, .19 }, { .56, .39, .25 }, { .7, .52, .34 } }, floor = { { .3, .25, .17 }, { .36, .3, .2 }, { .41, .35, .23 }, { .47, .41, .27 } }, top = { .1, .11, .09 }, glow = { { .62, .95, .5 }, { .36, .72, .34 } }, leaf = { { .13, .33, .2 }, { .22, .48, .27 }, { .38, .66, .34 }, { .6, .82, .42 } } },
  { rock = { { .17, .09, .11 }, { .27, .13, .14 }, { .38, .19, .17 }, { .5, .27, .21 }, { .64, .38, .28 } }, floor = { { .24, .14, .15 }, { .3, .17, .17 }, { .35, .21, .19 }, { .41, .25, .22 } }, top = { .09, .05, .07 }, glow = { { 1, .84, .36 }, { .98, .46, .16 } } },
  { rock = { { .24, .23, .23 }, { .37, .36, .34 }, { .5, .48, .45 }, { .63, .61, .57 }, { .78, .76, .7 } }, floor = { { .36, .34, .31 }, { .43, .41, .37 }, { .49, .47, .42 }, { .55, .53, .48 } }, top = { .12, .115, .12 }, glow = { { 1, .9, .58 }, { .93, .68, .3 } }, moss = { .44, .54, .33 } },
  { rock = { { .28, .19, .1 }, { .43, .3, .14 }, { .59, .43, .19 }, { .76, .58, .27 }, { .92, .77, .42 } }, floor = { { .43, .33, .19 }, { .5, .39, .22 }, { .57, .45, .26 }, { .65, .53, .31 } }, top = { .13, .09, .06 }, glow = { { 1, .97, .74 }, { 1, .8, .3 } } },
  { rock = { { .12, .25, .42 }, { .2, .38, .58 }, { .33, .55, .74 }, { .52, .74, .88 }, { .78, .92, .98 } }, floor = { { .22, .38, .52 }, { .27, .45, .6 }, { .33, .52, .67 }, { .4, .6, .74 } }, top = { .06, .1, .18 }, glow = { { .88, 1, 1 }, { .45, .86, 1 } }, snow = { { .8, .9, .97 }, { .95, .99, 1 } } },
}
local VOID = { .035, .03, .05 }

-- 칸마다 색을 고르는 함수로 그림을 만들고 어두운 테두리를 두른다
local function paint(w, h, pick)
  local data, on = love.image.newImageData(w, h), {}
  for y = 0, h - 1 do for x = 0, w - 1 do local c = pick(x + .5, y + .5); if c then on[y * w + x] = true; data:setPixel(x, y, c[1], c[2], c[3], 1) end end end
  for y = 0, h - 1 do for x = 0, w - 1 do
    if not on[y * w + x] and (x > 0 and on[y * w + x - 1] or x < w - 1 and on[y * w + x + 1] or y > 0 and on[(y - 1) * w + x] or y < h - 1 and on[(y + 1) * w + x]) then data:setPixel(x, y, INK[1], INK[2], INK[3], 1) end
  end end
  local img = lg.newImage(data); img:setFilter("nearest", "nearest")
  return { img = img, w = w, h = h }
end
local function tone(list, v) return list[max(1, min(#list, floor(v * #list) + 1))] end
-- 둥근 문 입: 가운데에서 옆으로 dx, 바닥에서 위로 up
local function arch(dx, up, r, h) return dx < r and up < h - r or dx * dx + (up - h + r) ^ 2 < r * r end
local R0, H0 = 13, 28                               -- 문 입의 반너비·높이(칸)
local function hole(dx, up)                         -- 입 속: 안으로 갈수록 캄캄하다
  if arch(dx, up, R0 - 4, H0 - 7) then return VOID end
  return { .09, .08, .11 }
end
local function inTri(x, y, t)                       -- 세모(수정) 안이면 왼쪽 면인지 오른쪽 면인지
  local bx, by, tx, ty, w = t[1], t[2], t[3], t[4], t[5]
  local dx, dy = tx - bx, ty - by
  local len = sqrt(dx * dx + dy * dy); dx, dy = dx / len, dy / len
  local along, side = (x - bx) * dx + (y - by) * dy, (x - bx) * -dy + (y - by) * dx
  if along < 0 or along > len then return end
  local half = along > len * .68 and w * (len - along) / (len * .32) or w
  if abs(side) < half then return side / w end
end

-- ── 섬의 동굴 입구(가로 84 × 세로 74칸) ──
local W, H, C0 = 84, 74, 42
local CAVE = {}
CAVE[1] = function(x, y)                            -- 목: 속이 빈 아주 큰 나무 밑동. 뿌리가 벌어지고 위에 잎이 무성하다
  local S, dx, up = SKIN[1], x - C0, H - 2 - y
  if up < 0 then return end
  local function leaf(cx, cy, r)
    local q = ((x - cx) ^ 2 + ((y - cy) * 1.15) ^ 2) ^ .5 + (fine(x * 1.3, y * 1.3) - .5) * 5
    if q < r then return tone(S.leaf, .55 - (x - cx + (y - cy) * 1.6) / r * .32 + (fine(x * 2, y * 2) - .5) * .5) end
  end
  local front = leaf(14, 22, 11) or leaf(70, 20, 12) or leaf(28, 11, 11) or leaf(56, 10, 12) or leaf(42, 7, 9)
  if front then return front end
  local flare = max(0, 1 - up / 22)
  local half = 23 + flare ^ 2 * (11 + 3 * sin(x * .9))
  if abs(dx) > half or up > 58 then return end
  if arch(abs(dx), up, R0, H0) then return hole(abs(dx), up) end
  if arch(abs(dx), up, R0 + 3, H0 + 3) then return S.rock[(floor(up / 4) + (dx < 0 and 1 or 0)) % 2 == 0 and 5 or 4] end     -- 입 둘레 껍질
  local v = .56 - dx / half * .3 + (fine(x * 2.2 + sin(up * .16) * 3, y * .3) - .5) * .75
  if up < 14 and (fine(x, y) > .62) then return S.leaf[2] end                                                        -- 이끼
  return tone(S.rock, v)
end
CAVE[2] = function(x, y)                            -- 화: 꼭대기에서 용암이 흘러내리는 작은 화산
  local S, dx, up = SKIN[2], x - C0, H - 2 - y
  if up < 0 then return end
  local half = 11 + (60 - up) * .46 + max(0, 14 - up) * .3 + (fine(y * 1.2, 7 + (dx > 0 and 40 or 0)) - .5) * 5
  local rim = 58 + (fine(x * 1.4, 3) - .5) * 5
  if up > rim then                                  -- 솟는 불꽃
    local q = up - rim
    if abs(dx) < 8 - q * .7 + (fine(x * 2, 9) - .5) * 5 then return q < 4 and S.glow[1] or S.glow[2] end
    return
  end
  if abs(dx) > half then return end
  if arch(abs(dx), up, R0, H0) then return hole(abs(dx), up) end
  if arch(abs(dx), up, R0 + 2.4, H0 + 2.4) then return S.glow[arch(abs(dx), up, R0 + 1, H0 + 1) and 1 or 2] end
  for k = 1, 4 do                                   -- 용암 줄기
    local a = ({ -19, -5, 8, 22 })[k]
    local low = ({ 6, 36, 33, 12 })[k]
    local cx = a * (1 - (up - 20) / 60) + sin(up * .22 + k * 2) * 2.2
    local q = abs(dx - cx)
    if up > low and q < 2.6 + (up < low + 4 and 1 or 0) then return S.glow[q < 1.2 and 1 or 2] end
    if up > low - 1 and q < 3.8 then return S.rock[1] end
  end
  if up > rim - 3 then return S.glow[2] end
  return tone(S.rock, .5 - dx / half * .3 + (wide(x * 1.6, y * 1.6) - .5) * .5 + (fine(x * 1.5, y * 1.5) - .5) * .5)
end
CAVE[3] = function(x, y)                            -- 토: 고인돌. 선돌 둘 위에 큰 덮개돌, 옆에 둥근 돌무더기
  local S, dx, up = SKIN[3], x - C0, H - 2 - y
  if up < 0 then return end
  local function stone(cx, cu, rx, ru, k)           -- 네모에 가까운 둥근 돌
    local a, b = (dx - cx) / rx, (up - cu) / ru
    local q = (a * a * a * a + b * b * b * b) + (fine(x * 1.2 + k * 9, y * 1.2) - .5) * .28
    if q < 1 then
      if b > .45 and fine(x + k * 5, y + 30) > .55 then return S.moss end
      return tone(S.rock, .5 - a * .22 + b * .26 + (fine(x * 1.7 + k * 20, y * 1.7) - .5) * .5)
    end
  end
  local cap = stone(0, 46, 40, 10, 1)
  if cap then return cap end
  if up >= 54 then local s = stone(-9, 59, 13, 6, 9); if s then return s end end
  local side = stone(-21, 18, 8, 20, 2) or stone(21, 18, 8, 20, 3)
  if side then return side end
  local heap = stone(-35, 6, 7, 7, 4) or stone(35, 7, 7, 8, 5) or stone(-33, 17, 5, 5, 6) or stone(34, 19, 4, 4, 7)
  if heap then return heap end
  if abs(dx) < 15 and up < 38 then return abs(dx) < R0 - 3 and up < 29 and VOID or { .1, .095, .11 } end
end
local SPIKES = { { 14, 66, 6, 30, 5 }, { 24, 50, 17, 12, 6 }, { 42, 38, 42, 3, 7 }, { 60, 48, 68, 11, 6 }, { 71, 64, 80, 32, 5 }, { 32, 42, 29, 16, 4 }, { 52, 40, 56, 18, 4 } }
CAVE[4] = function(x, y)                            -- 금: 금수정이 솟은 바위, 금테 두른 문
  local S, dx, up = SKIN[4], x - C0, H - 2 - y
  if up < 0 then return end
  local d = abs(dx)
  if arch(d, up, R0, H0) then return hole(d, up) end
  if arch(d, up, R0 + 4, H0 + 4) then
    if up > H0 - 1 and d < 3.2 then return S.glow[1] end                                   -- 문 위 보석
    if floor(math.atan2(up - 15, dx) * 7) % 3 == 0 then return S.rock[3] end
    return arch(d, up, R0 + 1.5, H0 + 1.5) and S.rock[4] or S.glow[2]
  end
  local half = 38 * sqrt(max(0, 1 - (up / 47) ^ 2)) + (fine(x, y * 1.4) - .5) * 5
  if d < half then
    if fine(x * 2.3 + 17, y * 2.3) > .8 then return S.glow[2] end                            -- 박힌 금
    return tone(S.rock, .34 - dx / 40 * .22 + up / 47 * .24 + (wide(x * 2, y * 2) - .5) * .5 + (fine(x * 1.6, y * 1.6) - .5) * .35)
  end
  for k = 1, #SPIKES do
    local side = inTri(x, y, SPIKES[k])
    if side then return side < -.35 and S.glow[1] or side < .25 and S.glow[2] or side < .7 and S.rock[4] or S.rock[3] end
  end
end
CAVE[5] = function(x, y)                            -- 수: 눈 덮인 얼음 동굴. 입에 고드름, 양옆에 작은 물줄기
  local S, dx, up = SKIN[5], x - C0, H - 2 - y
  if up < 0 then return end
  local d = abs(dx)
  local icicle = (fine(x * 2.4, 5) - .25) * 13
  if arch(d, up, R0, H0) then
    local roof = H0 - R0 + sqrt(max(0, R0 * R0 - d * d))
    if up > roof - icicle then return up > roof - icicle + 2 and S.rock[5] or S.rock[4] end
    return hole(d, up)
  end
  local half = 39 * max(0, 1 - (up / 56) ^ 2.4) ^ .5 + (fine(x * .8, y) - .5) * 4
  if d > half then return end
  local snow = 40 - (dx / 39) ^ 2 * 16 + (fine(x * 1.3, 21) - .5) * 13
  if up > snow then return S.snow[(dx + 12 - (up - 44)) < 8 and 2 or 1] end
  if d > 24 and d < 30 then return (floor(up + x * 3) % 7 < 2) and S.snow[2] or S.rock[x % 3 < 1 and 5 or 4] end             -- 물줄기
  if up < 3 and d > 21 and d < 34 then return S.snow[2] end
  local facet = floor((x + y * .55 + wide(x, y) * 26) / 9) % 3
  return tone(S.rock, .52 - dx / 40 * .22 + facet * .12 - .1 + (fine(x * 1.4, y * 1.4) - .5) * .28)
end

-- ── 표지판(가로 32 × 세로 42칸): 밝은 판 위에 그 동물 그림. 판 가운데는 아래에서 27칸 ──
local SW, SH, MID = 32, 42, 27
local PAPER = { { .8, .7, .5 }, { .94, .87, .68 }, { .99, .95, .82 } }
local function paper(x, y, x0, y0, x1, y1) if x > x0 and x < x1 and y > y0 and y < y1 then return y < y0 + 2 and PAPER[1] or fine(x * 2, y * 2) > .72 and PAPER[2] or PAPER[3] end end
local SIGN = {}
SIGN[1] = function(x, y)                            -- 나무판과 새순
  local S = SKIN[1]
  if y < 6 then local a = (abs(x - 12) < 4 - abs(y - 3) * 1.2 or abs(x - 20) < 4 - abs(y - 3.4) * 1.3); return a and S.leaf[x < 16 and 4 or 3] or nil end
  local p = paper(x, y, 5, 9, 27, 27); if p then return p end
  if y > 5 and y < 30 and x > 1.5 + (floor(y / 6) % 2) * 1.2 and x < 30 - (floor(y / 7) % 2) then return tone(S.rock, .7 - (y - 6) / 40 + (fine(x * .5, y * 3) - .5) * .5) end
  if abs(x - 16) < 3 then return S.rock[x < 15 and 4 or 2] end
  if y > 38 and abs(x - 16) < 7 then return S.leaf[x % 3 < 1 and 4 or 2] end
end
SIGN[2] = function(x, y)                            -- 검은 돌판과 양옆 불그릇
  local S = SKIN[2]
  local p = paper(x, y, 6, 9, 26, 27); if p then return p end
  local top = 5 - abs(x - 16) * .1 + (fine(x * 2, 2) - .5) * 5
  if y > top and y < 32 and x > 3 and x < 29 then return (x < 5 or x > 27 or y > 29) and S.rock[1] or (abs(fine(x * 1.2, y * 1.2) - .5) < .05) and S.glow[2] or S.rock[x < 12 and 3 or 2] end
  if y >= 32 and (abs(x - 8) < 3 or abs(x - 24) < 3) then return S.rock[2] end
  if y > 38 and x > 3 and x < 29 then return S.rock[1] end
end
SIGN[3] = function(x, y)                            -- 둥근 머리 비석
  local S = SKIN[3]
  local p = paper(x, y, 6, 9, 26, 27); if p then return p end
  if y > 34 then return x > 1.5 and x < 30.5 and tone(S.rock, .75 - (y - 34) / 12 + (fine(x * 2, y * 2) - .5) * .3) or nil end
  local top = 3 + 8 * (1 - sqrt(max(0, 1 - ((x - 16) / 13) ^ 2)))
  if x > 3 and x < 29 and y > top then if fine(x * 1.4, y + 50) > .74 then return S.moss end; return tone(S.rock, .72 - (x - 3) / 40 + (fine(x * 2, y * 2) - .5) * .35) end
end
SIGN[4] = function(x, y)                            -- 금테 현판, 아래로 술
  local S = SKIN[4]
  local p = paper(x, y, 6, 9, 26, 27); if p then return p end
  if x > 2 and x < 30 and y > 5 and y < 31 then
    if (x < 6 or x > 26) and (y < 9 or y > 27) then return S.glow[1] end
    return (x < 4 or y < 7) and S.glow[1] or (x > 28 or y > 29) and S.rock[3] or S.glow[2]
  end
  if y <= 5 then return abs(x - 16) < 5 - abs(y - 3) and S.glow[2] or nil end
  if abs(x - 16) < 2.4 then return S.rock[x < 16 and 4 or 2] end
  if y < 38 and (abs(x - 6) < 2 or abs(x - 26) < 2) then return (floor(y) % 4 == 0) and S.glow[2] or { .78, .2, .2 } end
  if y > 38 and abs(x - 16) < 8 then return S.rock[3] end
end
SIGN[5] = function(x, y)                            -- 얼음판: 위에 눈, 아래에 고드름
  local S = SKIN[5]
  local p = paper(x, y, 6, 9, 26, 27); if p then return p end
  if x > 2 and x < 30 and y > 3 + (fine(x, 2) - .5) * 4 and y < 30 then return y < 8 and S.snow[y < 6 and 2 or 1] or S.rock[(x + y) % 9 < 2 and 5 or x < 6 and 4 or 3] end
  if y >= 30 and y < 30 + (fine(x * 3, 9) - .2) * 10 and x > 3 and x < 29 then return S.rock[5] end
  if abs(x - 16) < 3 then return S.rock[x < 15 and 4 or 2] end
  if y > 38 and abs(x - 16) < 8 then return S.snow[2] end
end
-- ── 굴 안 문(가로 44 × 세로 36칸)과 등불(가로 13 × 세로 16칸) ──
local function gate(el)
  local S = SKIN[el]
  return function(x, y)
    local dx, up = abs(x - 22), 35 - y
    if up < 0 then return end
    if arch(dx, up, R0, H0) then return hole(dx, up) end
    if el == 3 and (dx < 19 and up < 34 and up > 27 or dx < 18 and up <= 27) or el ~= 3 and arch(dx, up, R0 + 5, H0 + 5) then
      if el == 2 and arch(dx, up, R0 + 1.5, H0 + 1.5) then return S.glow[2] end
      if el == 1 and fine(x * 1.5, y * 1.5) > .62 then return S.leaf[3] end
      if el == 4 and floor(math.atan2(up - 15, x - 22) * 6) % 2 == 0 then return S.glow[2] end
      return tone(S.rock, .78 - (x - 22) / 60 + (fine(x * 1.6, y * 1.6) - .5) * .45)
    end
  end
end
local LAMP = {
  function(x, y)                                    -- 목: 빛나는 버섯 둘
    local S = SKIN[1]
    local function cap(cx, cy, r) local a, b = (x - cx) / r, (y - cy) / (r * .8); if b < .25 and a * a + b * b < 1 then return (floor(x * 1.3) + floor(y)) % 4 == 0 and S.glow[1] or S.glow[2] end end
    return cap(5, 6, 5) or cap(10, 11, 3) or (abs(x - 5) < 1.5 and y > 6 or abs(x - 10) < 1 and y > 11) and { .9, .88, .7 } or nil
  end,
  function(x, y) local S = SKIN[2]; if y > 9 and y < 12 and abs(x - 6.5) < 5.5 then return S.rock[4] end; if y >= 12 and abs(x - 6.5) < 4.6 - (y - 12) * .7 then return S.rock[2] end end,                  -- 화: 불그릇
  function(x, y) local S = SKIN[3]; if y < 3 and abs(x - 6.5) < 1 + y * 1.8 or y >= 3 and y < 5 and abs(x - 6.5) < 6 then return S.rock[5] end; if y >= 5 and y < 10 and abs(x - 6.5) < 4 then return abs(x - 6.5) < 2.3 and S.glow[2] or S.rock[3] end; if y >= 10 and y < 12 and abs(x - 6.5) < 5 then return S.rock[4] end; if y >= 12 and abs(x - 6.5) < (y > 14 and 5 or 2.2) then return S.rock[3] end end,   -- 토: 돌등
  function(x, y) local S = SKIN[4]; for _, t in ipairs({ { 3, 15, 1.5, 6, 2 }, { 7, 15, 7, 1, 2.8 }, { 10.5, 15, 12, 8, 1.8 } }) do local s = inTri(x, y, t); if s then return s < -.2 and S.glow[1] or s < .4 and S.glow[2] or S.rock[4] end end end,       -- 금: 수정
  function(x, y) local S = SKIN[5]; for _, t in ipairs({ { 3, 15, 2, 7, 2 }, { 7, 15, 6, 2, 2.8 }, { 10.5, 15, 11, 9, 1.8 } }) do local s = inTri(x, y, t); if s then return s < -.2 and S.snow[2] or s < .4 and S.glow[2] or S.rock[3] end end end,            -- 수: 얼음 기둥
}
local art = { cave = {}, sign = {}, gate = {}, lamp = {} }
function D.init(kit)
  K = kit
  for e = 1, 5 do
    art.cave[e], art.sign[e] = paint(W, H, CAVE[e]), paint(SW, SH, SIGN[e])
    art.gate[e], art.lamp[e] = paint(44, 36, gate(e)), paint(13, 16, LAMP[e])
  end
  for i in pairs(M.dens) do                         -- 다른 그리기가 쓰는 섬 색
    local S = SKIN[M.homeOf(i)]
    K.LANDS[i] = { S.floor[3], S.floor[4], S.floor[1], S.top, S.rock[1], S.floor[4] }
    K.base[i] = S.floor[2]
  end
end
local function put(a, x, y) lg.draw(a.img, floor(x / PX + .5) * PX, floor(y / PX + .5) * PX, 0, PX, PX, floor(a.w / 2), a.h) end

-- ── 굴 바닥 그림: 한 층을 한 번에 그려 둔다(480×704칸). 지금 굴의 것만 들고 있는다 ──
local made, lamps = {}, {}
local warming, warmTo                              -- 미리 만드는 중인 굴(코루틴)과 번호: 한 번에 만들면 화면이 잠깐 멎어서 여러 프레임에 나눠 만든다
local function rest(y) if warmTo and y % 2 == 0 and coroutine.running() then coroutine.yield() end end
local function build(i)
  local d = M.dens[i]
  local S, el = SKIN[d.home], d.home
  local CELL = M.DEN_CELL / PX                       -- 32칸
  local w, h = d.w * CELL, d.h * CELL
  local solid, down = {}, {}
  local wall = {}
  for cy = 0, d.h - 1 do for cx = 0, d.w - 1 do wall[cy * d.w + cx] = d.rows[cy + 1]:byte(cx + 1) == 35 or d.rows[cy + 1]:byte(cx + 1) == 79 end end
  local function at(x, y) local cx, cy = floor(x / CELL), floor(y / CELL); if cx < 0 or cy < 0 or cx >= d.w or cy >= d.h then return 1 end; return wall[cy * d.w + cx] and 1 or 0 end
  for y = 0, h - 1 do
    rest(y)
    for x = 0, w - 1 do
      local wx, wy = x + (WIDE[y % 128 * 128 + x % 128] - .5) * 13, y + (WIDE[x % 128 * 128 + y % 128] - .5) * 11      -- 벽 가장자리를 울퉁불퉁하게
      solid[y * w + x] = at(wx, wy) + at(wx - 5, wy - 4) + at(wx + 5, wy - 4) + at(wx - 5, wy + 4) + at(wx + 5, wy + 4) >= 3
    end
  end
  for x = 0, w - 1 do                                -- 아래로 바닥까지 몇 칸인가(벽 앞면)
    rest(x)
    local n = 99
    for y = h - 1, 0, -1 do local k = y * w + x; if solid[k] then n = n + 1 else n = 0 end; down[k] = n end
  end
  local data = love.image.newImageData(w, h)
  local rock, ground, glow, FACE = S.rock, S.floor, S.glow, 24
  for y = 0, h - 1 do
    rest(y)
    for x = 0, w - 1 do
      local k = y * w + x
      local n, f, c = WIDE[y % 128 * 128 + x % 128], FINE[y % 128 * 128 + x % 128], nil
      if solid[k] then
        local t = down[k]
        if t <= FACE then                            -- 앞면: 오행마다 결이 다르다
          local v = .2 + t / FACE * .42
          if el == 1 then v = v + (FINE[floor(y / 4) % 128 * 128 + x % 128] - .5) * .9; if f > .76 and t > 12 then c = S.leaf[2] end
          elseif el == 2 then
            v = v + ((y + floor(n * 9)) % 7 < 2 and -.16 or .04) + (f - .5) * .3
            local q = (x + floor((WIDE[x % 128 + 64 * 128] - .5) * 30)) % 41 + sin(y * .5) * .8; if q < 4 and t > 4 then c = glow[q > 1 and q < 3 and 1 or 2] elseif q < 5.5 then v = .05 end
          elseif el == 3 then local row = floor(y / 6); local bx = (x + row % 2 * 6) % 12; v = (bx == 0 or y % 6 == 0) and .1 or v + hash(floor((x + row % 2 * 6) / 12), row, 5) * .25
          elseif el == 4 then v = v + ((x + y * 2 + floor(n * 14)) % 11 < 3 and .2 or -.02) + (f - .5) * .3; if f > .84 then c = glow[2] end
          else v = v + (FINE[floor(y / 6) % 128 * 128 + x % 128] - .3) * .7; if t < (FINE[7 * 128 + x % 128] - .3) * 16 then v = .9 end end
          c = c or tone(rock, v)
          if t <= 2 then c = rock[1] end
        elseif t <= FACE + 2 then c = rock[5]
        elseif t == FACE + 3 then c = rock[3]
        else
          local side = x > 0 and not solid[k - 1] or x < w - 1 and not solid[k + 1] or x > 1 and not solid[k - 2] or x < w - 2 and not solid[k + 2] or y > 0 and not solid[k - w]
          c = side and rock[3] or S.top
          if not side and f > .8 and n > .5 then c = rock[1] end
        end
      else
        local v = .5 + (n - .5) * .9 + (f - .5) * .35
        if el == 1 then if n > .66 and f > .4 then c = S.leaf[f > .7 and 2 or 1] elseif f > .9 then c = S.leaf[4] end
        elseif el == 2 then local q = abs(n - .5); if q < .014 then c = glow[1] elseif q < .03 then c = glow[2] elseif q < .045 then c = rock[1] end
        elseif el == 3 then
          local row = floor(y / 13); local bx = (x + row % 2 * 9) % 19
          if bx == 0 or y % 13 == 0 then v = .05 else v = .3 + hash(floor((x + row % 2 * 9) / 19), row, 2) * .5 + (f - .5) * .25 end
          if n > .74 and f > .5 then c = S.moss end
        elseif el == 4 then v = v + ((x + floor(n * 30) + y * 3) % 17 < 2 and .22 or 0); if hash(x, y, 1) > .996 then c = glow[1] end
        else
          local q = (x + y * 2 + floor(n * 40)) % 46
          if n > .72 then c = S.rock[2]; if n < .74 then c = S.rock[4] end elseif q < 1 and f > .4 then c = S.rock[4] elseif f > .9 then c = S.snow[1] end
        end
        c = c or tone(ground, v)
        for s = 1, 5 do if y >= s and solid[k - s * w] then c = s < 4 and rock[1] or ground[1]; break end end      -- 벽 밑 그늘
        if x > 1 and (solid[k - 1] or solid[k - 2]) then c = ground[1] end
      end
      data:setPixel(x, y, c[1], c[2], c[3], 1)
    end
  end
  -- 등불: 벽 앞면 바로 아래, 문과 떨어진 곳
  local list = {}
  for cy = 2, d.h do
    for cx = 2, d.w - 1 do
      if d.rows[cy]:byte(cx) ~= 35 and d.rows[cy]:byte(cx) ~= 79 and d.rows[cy - 1]:byte(cx) == 35 and (cx * 2 + cy) % 3 == 0 then
        local x, y = (cx - .5) * M.DEN_CELL, (cy - 1) * M.DEN_CELL + 26
        if not M.nearDoor(i, x, y, 130) then list[#list + 1] = { x = x, y = y } end
      end
    end
  end
  local img = lg.newImage(data); img:setFilter("nearest", "nearest")
  return img, list
end
local function keep(i, img, list)
  for k in pairs(made) do if M.dens[k].animal ~= M.dens[i].animal then made[k]:release(); made[k], lamps[k] = nil, nil end end
  made[i], lamps[i] = img, list
end
local function work(seconds)                       -- 미리 만들던 것을 이어서(seconds초까지, 없으면 끝까지)
  local t0 = love.timer.getTime()
  repeat
    local ok, img, list = coroutine.resume(warming, warmTo)
    if not ok then warming, warmTo = nil, nil; error(img) end
    if coroutine.status(warming) == "dead" then local i = warmTo; warming, warmTo = nil, nil; keep(i, img, list); return end
  until seconds and love.timer.getTime() - t0 > seconds
end
-- 매 프레임: 굴 입구가 가까우면 그 굴 첫 층을, 굴 안이면 나머지 층을 조금씩 미리 만든다
function D.warm(g)
  if warming then return work(.003) end
  local list, best, bestD = M.doors[g.island], nil, M.dens[g.island] and 1e12 or 1100 ^ 2
  for k = 1, list and #list or 0 do                 -- 섬에서는 가장 가까운 굴 하나만(둘을 번갈아 만들지 않게)
    local o = list[k]
    local d = (o.x - g.x) ^ 2 + (o.y - g.y) ^ 2
    if M.dens[o.to] and d < bestD and not (M.dens[g.island] and made[o.to]) then best, bestD = o.to, d end
  end
  if best and not made[best] then warming, warmTo = coroutine.create(build), best end
end
local function sheet(i)
  if not made[i] and warmTo == i then work() end
  if not made[i] then local t = warmTo; warmTo = nil; local img, list = build(i); keep(i, img, list); warmTo = t end
  return made[i]
end
-- 땅 캔버스(한 칸 4px)에: 바닥·벽, 등불, 다음 굴 문, 밖으로 나가는 빛
function D.ground(g)
  local i, t = g.island, K.time()
  local d = M.dens[i]
  local S = SKIN[d.home]
  lg.setColor(S.top); lg.rectangle("fill", g.x - 460, g.y - 760, 920, 1560)
  lg.setColor(1, 1, 1); lg.draw(sheet(i), 0, 0, 0, PX, PX)
  for _, l in ipairs(lamps[i]) do
    if abs(l.x - g.x) < 480 and abs(l.y - g.y) < 900 then
      local a = floor(t * 7 + l.x) % 3
      lg.setColor(1, 1, 1); put(art.lamp[d.home], l.x, l.y)
      if d.home == 2 then                            -- 불그릇의 불
        for k, q in ipairs({ { 20, 2 }, { 12, 1 } }) do lg.setColor(S.glow[q[2]]); lg.polygon("fill", l.x - q[1], l.y - 26, l.x + (a - 1) * 4, l.y - 26 - q[1] * 2 - a * 4, l.x + q[1], l.y - 26) end
      elseif a == 0 or d.home == 3 then lg.setColor(S.glow[1]); lg.rectangle("fill", floor((l.x - 6) / 4) * 4, floor((l.y - (d.home == 3 and 36 or 50)) / 4) * 4, d.home == 3 and 12 or 8, d.home == 3 and 8 + a * 4 or 8) end
    end
  end
  for _, o in ipairs(M.doors[i]) do
    if o.up then lg.setColor(1, 1, 1); put(art.gate[d.home], o.x, o.y + 12)
    else                                             -- 아래쪽 문: 바깥 빛이 계단처럼 밝아진다
      for k = 0, 4 do
        local v, c = (k + 1) / 5, S.floor[4]
        lg.setColor(c[1] + (1 - c[1]) * v, c[2] + (.96 - c[2]) * v, c[3] + (.8 - c[3]) * v)
        lg.rectangle("fill", o.x - 48 + k * 4, o.y - 20 + k * 16, 96 - k * 8, 20)
      end
    end
  end
end
-- 섬의 동굴: 발 순서(byFoot)에 끼워 그린다. 표지판 속 동물은 그 굴 동물의 새끼 그림
function D.draw(o)
  lg.setColor(1, 1, 1); put(art.cave[M.homeOf(o.to)], o.cx, o.cy)
end
function D.drawSign(o)
  local e = M.homeOf(o.to)
  lg.setColor(1, 1, 1); put(art.sign[e], o.cx, o.cy)
  if e == 2 then local a = floor(K.time() * 7) % 3; for s = -1, 1, 2 do for _, q in ipairs({ { 10, 2 }, { 6, 1 } }) do lg.setColor(SKIN[2].glow[q[2]]); local x = o.cx + s * 52; lg.polygon("fill", x - q[1], o.cy - 128, x + (a - 1) * 3, o.cy - 130 - q[1] * 2.2 - a * 3, x + q[1], o.cy - 128) end end end
  local face = K.face(o.animal, 1)
  lg.setColor(1, 1, 1); Art.center(face, o.cx, o.cy - (SH - 18) * PX, max(face.w, face.h) * 2 > 84 and max(face.w, face.h) or max(face.w, face.h) * 2, true)
end
local stands = {}                                   -- 그리기 차례에 넣을 물건(문마다 동굴 하나, 표지판 하나)
function D.stands(g, order)
  local list = M.doors[g.island]
  for k = 1, #list do
    local o = list[k]
    if o.cave and abs(o.x - g.x) < 620 and o.y - g.y > -720 and o.y - g.y < 1040 then
      local s = stands[o]
      if not s then
        s = { { stand = "cave", cx = o.x, cy = o.y + 8, x = o.x, y = o.y - 84, to = o.to, animal = o.animal }, { stand = "sign", cx = o.x + M.SIGN_X, cy = o.y + 20, x = o.x + M.SIGN_X, y = o.y + 20, to = o.to, animal = o.animal } }
        stands[o] = s
      end
      order[#order + 1] = s[1]; order[#order + 1] = s[2]
    end
  end
end
-- 글자(원래 해상도): 굴 이름, 안쪽 문의 행선지, 왕 이름
local NAME, KING = {}, {}
for a = 0, 11 do NAME[a], KING[a] = G.animalNames[a + 1] .. "굴", G.animalNames[a + 1] .. " 왕" end
local STEP = { "1굴", "2굴" }
local LEVEL, LEVEL_COLOR = {}, { 1, .82, .35 }       -- 표지판 아래 권장 레벨(2027-01-02 사용자 결정: 쉬움·어려움 대신)
for a = 0, 11 do local d = M.dens[M.denId(a, 1)]; LEVEL[a] = ("권장레벨 : %d~%d레벨"):format(d.level, d.level + M.DEN_SPAN) end      -- 작은 글씨 한 줄(너비 약 160px): 표지판 너비를 크게 벗어나지 않게
function D.labels(g)
  local list, den = M.doors[g.island], M.dens[g.island]
  for k = 1, #list do
    local o = list[k]
    if abs(o.x - g.x) < 620 and abs(o.y - g.y) < 1000 then
      if o.cave then
        K.outlined(NAME[o.animal], o.x + M.SIGN_X - 100, o.y + 24, 200, "center", 36, K.CREAM); K.bold(LEVEL[o.animal], o.x + M.SIGN_X - 120, o.y + 61, 240, "center", LEVEL_COLOR, K.signFont)
      elseif o.up then K.outlined(STEP[o.floor], o.x - 100, o.y - 176, 200, "center", 36, K.CREAM)
      else K.outlined(o.floor == 0 and "밖" or STEP[o.floor], o.x - 100, o.y - 76, 200, "center", 36, K.CREAM) end
    end
  end
  if den and den.floor == M.DEN_FLOORS then
    for k = 1, #g.near do local e = g.near[k]; if e.king and e.dead <= 0 then K.outlined(KING[e.animal], e.x - 120, e.y - e.size - 132, 240, "center", 36, K.GOLD) end end
  end
end
-- 떠다니는 것: 반딧불 · 불티 · 흙먼지 · 금가루 · 물방울
function D.motes(g, camX, camY)
  local e, t = M.homeOf(g.island), K.time()
  local S = SKIN[e]
  for k = 1, 22 do
    local a, b = hash(k, 1, 3), hash(k, 2, 5)
    local vx, vy = (a - .5) * 30, e == 2 and -50 - 40 * b or e == 5 and 260 or e == 3 and 14 or -12 * b
    local x = -camX + (a * 720 + vx * t + sin(t * .9 + k) * 20 + camX) % 760 - 20
    local y = -camY + (b * 1280 + vy * t + camY) % 1320 - 20
    if sin(t * 2.2 + k * 1.7) > -.2 then lg.setColor(S.glow[k % 2 + 1]); lg.rectangle("fill", floor(x / 2) * 2, floor(y / 2) * 2, 4, e == 5 and 10 or 4) end
  end
end
-- 지도: 바닥 칸만 밝게(그 섬 좌표로 옮겨져 있어야 한다)
function D.mapLand(i, k)
  local d, C = M.dens[i], M.DEN_CELL
  local S = SKIN[d.home]
  for pass = 1, 2 do
    local e = pass == 1 and 3 / k or 0
    lg.setColor(pass == 1 and S.rock[3] or S.floor[4])
    for y = 1, d.h do for x = 1, d.w do local c = d.rows[y]:byte(x); if c ~= 35 and c ~= 79 then love.graphics.rectangle("fill", (x - 1) * C - e, (y - 1) * C - e, C + 2 * e, C + 2 * e) end end end
  end
end
-- 지도의 문 표시: 작은 동굴(테두리는 오행 색). 섬 지도에서는 동물 얼굴까지
function D.mapDoors(i, at, big)
  local list = M.doors[i]
  for k = 1, #list do
    local o = list[k]
    local x, y = at(o.x, o.y); x, y = floor(x / 2) * 2, floor(y / 2) * 2
    local r = big and 12 or 8
    lg.setColor(INK); love.graphics.rectangle("fill", x - r - 4, y - r - 6, r * 2 + 8, r * 2 + 6)
    lg.setColor(o.cave and K.ELEMENT[i] or K.CREAM); love.graphics.rectangle("fill", x - r - 2, y - r - 4, r * 2 + 4, r * 2 + 2)
    lg.setColor(VOID); love.graphics.rectangle("fill", x - r / 2, y - r + 2, r, r * 2 - 4)
    if big and o.cave then lg.setColor(1, 1, 1); Art.center(K.face(o.animal, 1), x, y - 40, 44) end
  end
end
return D
