-- 경계 16칸을 다시 합성한다: Codex 경계 칸은 칸마다 경계가 변을 지나는 자리가 달라 이어 붙이면 이음매가 보인다.
-- 바닥·길·물 무늬(1줄 칸 1·5, 5줄 칸 16)와 경계 띠 색은 Codex 그림에서 가져오고, 모양만 코드로 만든다.
-- 모양: 네 모서리 값(길·물 = 1)의 쌍선형 보간 + 16칸 주기 잡음 > .5 이면 길·물. 변 위의 값은 그 변 두 모서리로만 정해지고
-- 잡음은 16칸마다 되풀이되므로, 같은 모서리를 나누는 옆 칸과 경계가 꼭 이어진다.
local C = {}
local floor = math.floor
local function lattice(n, seed)                  -- n×n 격자 값(되풀이), 0..1
  local t = {}
  for k = 0, n * n - 1 do local v = math.sin(k * 12.9898 + seed * 78.233) * 43758.5453; t[k] = v - floor(v) end
  return t
end
local L4, L8 = lattice(4, 1), lattice(8, 2)
local function smooth(t, n, x, y)               -- x,y: 0..16, 주기 16
  local s = 16 / n
  local gx, gy = x / s, y / s
  local x0, y0 = floor(gx), floor(gy)
  local fx, fy = gx - x0, gy - y0
  local function at(a, b) return t[(a % n) + (b % n) * n] end
  local a = at(x0, y0) + (at(x0 + 1, y0) - at(x0, y0)) * fx
  local b = at(x0, y0 + 1) + (at(x0 + 1, y0 + 1) - at(x0, y0 + 1)) * fx
  return a + (b - a) * fy - .5
end
local function field(n, x, y)                   -- x,y: 칸 안 픽셀(밖은 변에 붙인다)
  local u = math.max(0, math.min(1, (x + .5) / 16))
  local v = math.max(0, math.min(1, (y + .5) / 16))
  local tl, tr, br, bl = n % 2, floor(n / 2) % 2, floor(n / 4) % 2, floor(n / 8) % 2
  local top, bot = tl + (tr - tl) * u, bl + (br - bl) * u
  local px, py = (x + .5) % 16, (y + .5) % 16
  return top + (bot - top) * v + .34 * smooth(L4, 4, px, py) + .12 * smooth(L8, 8, px, py)
end
local function mean(d, x0, y0) local r, g, b = 0, 0, 0
  for y = 0, 15 do for x = 0, 15 do local pr, pg, pb = d:getPixel(x0 + x, y0 + y); r, g, b = r + pr, g + pg, b + pb end end
  return r / 256, g / 256, b / 256
end
local function edgeColor(d, row, base, other)    -- Codex 경계 칸에서 바닥·건너편 어느 쪽과도 먼 픽셀의 평균 = 띠 색
  local r, g, b, n = 0, 0, 0, 0
  for y = row * 16, row * 16 + 31 do for x = 0, 127 do
    local pr, pg, pb = d:getPixel(x, y)
    local d1 = (pr - base[1]) ^ 2 + (pg - base[2]) ^ 2 + (pb - base[3]) ^ 2
    local d2 = (pr - other[1]) ^ 2 + (pg - other[2]) ^ 2 + (pb - other[3]) ^ 2
    if d1 > .012 and d2 > .012 then r, g, b, n = r + pr, g + pg, b + pb, n + 1 end
  end end
  if n < 20 then return { (base[1] + other[1]) * .4, (base[2] + other[2]) * .4, (base[3] + other[3]) * .4 } end
  return { r / n, g / n, b / n }
end
function C.run(d)                                -- d: 128×80 Codex 칸(16×16)을 받아 2~5줄을 고쳐 쓴다
  local gm = { mean(d, 0, 0) }
  local tex = { { 64, 0 }, { 112, 64 } }         -- 길 무늬(1줄 칸 5), 물 무늬(5줄 칸 16)
  for band = 0, 1 do
    local tx, ty = tex[band + 1][1], tex[band + 1][2]
    local om = { mean(d, tx, ty) }
    local ec = edgeColor(d, 1 + band * 2, gm, om)
    local ground, other = {}, {}
    for y = 0, 15 do for x = 0, 15 do
      ground[y * 16 + x] = { d:getPixel(x, y) }; other[y * 16 + x] = { d:getPixel(tx + x, ty + y) }
    end end
    for n = 0, 15 do
      local ox, oy = (n % 8) * 16, 16 + band * 32 + floor(n / 8) * 16
      for y = 0, 15 do for x = 0, 15 do
        local on = field(n, x, y) >= .5
        local c = on and other[y * 16 + x] or ground[y * 16 + x]
        if not on and (field(n, x - 1, y) >= .5 or field(n, x + 1, y) >= .5 or field(n, x, y - 1) >= .5 or field(n, x, y + 1) >= .5) then c = ec end
        d:setPixel(ox + x, oy + y, c[1], c[2], c[3], 1)
      end end
    end
  end
end
return C
