-- 열두 동물 굴 그리기(2027-01-01, 규칙은 src/game/den.lua): 섬의 동굴 입구와 표지판, 굴 안 바닥·벽·등불·장식·문, 지도.
-- 2027-01-02 사용자 요청 "동물마다 특색있게, 더 화려하고 크게, 굴 안쪽도 컨셉에 맞춰": 열두 동물이 저마다 다른 그림을 쓴다.
-- 그림은 assets/art/den/<동물>/(tools/art/den_art.py가 코덱스 합본에서 만든 2px 픽셀): cave 입구 · sign 표지판 · gate 안쪽 문 · lamp 등불 · d1~d3 장식 · floor 바닥 무늬 · wall 벽 앞면.
-- 굴 안 한 층은 벽 모양에 맞춰 한 장으로 미리 그려 둔다(build). 여러 프레임에 나눠 만들어 화면이 멎지 않는다.
local M = require("src.game.map")
local G = require("src.saju.ganji")
local Art = require("src.view.art")
local DATA = require("src.view.dendata")
local ffi = require("ffi")
local lg = love.graphics
local floor, max, min, abs, sin = math.floor, math.max, math.min, math.abs, math.sin
local D = {}
local K                                             -- view.lua가 넘긴 도구(outlined, face, time, ELEMENT, CREAM …)
local INK, VOID = { .09, .08, .12 }, { .035, .03, .05 }
local PX = 2                                        -- 한 칸(동물과 같은 굵기)
local DIR = "assets/art/den/"

-- ── 잡음: 128칸마다 되풀이되는 표(한 번만 만든다). 벽 가장자리를 울퉁불퉁하게 ──
local WIDE = {}
local function hash(a, b, c) local v = sin(a * 127.1 + b * 311.7 + c * 74.7) * 43758.5453; return v - floor(v) end
for y = 0, 127 do
  for x = 0, 127 do
    local gx, gy = floor(x / 16), floor(y / 16)
    local tx, ty = x / 16 - gx, y / 16 - gy
    tx, ty = tx * tx * (3 - 2 * tx), ty * ty * (3 - 2 * ty)
    local a, b = hash(gx % 8, gy % 8, 3), hash((gx + 1) % 8, gy % 8, 3)
    local c, d = hash(gx % 8, (gy + 1) % 8, 3), hash((gx + 1) % 8, (gy + 1) % 8, 3)
    WIDE[y * 128 + x] = (a + (b - a) * tx) * (1 - ty) + (c + (d - c) * tx) * ty
  end
end

-- ── 동물마다 ── rough: 벽 가장자리가 흔들리는 폭(칸). 사람이 지은 듯한 굴(성·벽돌·금 궁전·도장)은 반듯하다
-- mote: 떠다니는 것 { 색 둘, 옆·아래로 가는 빠르기, 너비, 높이 }
local LOOK = {
  { rough = 20, mote = { { .8, .95, 1 }, { .45, .75, .98 }, 0, 260, 4, 10 } },          -- 쥐: 떨어지는 물방울
  { rough = 3, mote = { { .8, .78, .74 }, { .6, .58, .55 }, 16, -8, 4, 4 } },           -- 소: 돌가루
  { rough = 22, mote = { { .6, .82, .3 }, { .36, .6, .24 }, -26, 42, 8, 4 } },          -- 호랑이: 대나무 잎
  { rough = 22, mote = { { 1, .72, .8 }, { .98, .9, .94 }, -18, 34, 6, 4 } },           -- 토끼: 꽃잎
  { rough = 20, mote = { { 1, .78, .3 }, { .95, .6, .2 }, 8, -26, 4, 4 } },             -- 용: 호박빛 티끌
  { rough = 22, mote = { { 1, .62, .22 }, { .93, .3, .16 }, 0, -46, 4, 4 } },           -- 뱀: 불씨
  { rough = 20, mote = { { 1, .82, .34 }, { 1, .48, .16 }, 22, -92, 4, 6 } },           -- 말: 튀는 불티
  { rough = 18, mote = { { .98, .96, .9 }, { .84, .82, .78 }, 12, 14, 6, 6 } },         -- 양: 양털 솜
  { rough = 3, mote = { { 1, .93, .6 }, { 1, .8, .3 }, 0, -12, 4, 4 } },                -- 원숭이: 금가루
  { rough = 3, mote = { { 1, .84, .36 }, { .85, .25, .22 }, -14, 48, 8, 4 } },          -- 닭: 깃털
  { rough = 3, mote = { { .82, .78, .7 }, { .66, .62, .56 }, 14, -6, 4, 4 } },          -- 개: 흙먼지
  { rough = 8, mote = { { 1, 1, 1 }, { .84, .94, 1 }, -10, 58, 4, 4 } },                -- 돼지: 눈
}
local function shade(c, k) return { min(1, c[1] * k), min(1, c[2] * k), min(1, c[3] * k) } end
for a = 1, 12 do
  local L, d = LOOK[a], DATA[a]
  L.floor, L.wall = d.floor, d.wall
  L.top = { d.wall[1] * .16 + .02, d.wall[2] * .16 + .02, d.wall[3] * .16 + .03 }        -- 벽 위(캄캄한 바위 속)
  L.edge = shade(d.wall, .62)
end

local art = {}                                      -- art[동물 + 1] = { cave, sign, gate, lamp, d1, d2, d3 }
local function picture(a, name)
  local img = lg.newImage(DIR .. G.animalIds[a] .. "/" .. name .. ".png"); img:setFilter("nearest", "nearest")
  return { img = img, w = img:getWidth(), h = img:getHeight() }
end
function D.init(kit)
  K = kit
  for a = 1, 12 do
    art[a] = {}
    for _, n in ipairs({ "cave", "sign", "gate", "lamp", "d1", "d2", "d3" }) do art[a][n] = picture(a, n) end
  end
  for i, d in pairs(M.dens) do                      -- 다른 그리기가 쓰는 섬 색
    local L = LOOK[d.animal + 1]
    K.LANDS[i] = { L.floor, shade(L.floor, 1.1), shade(L.floor, .6), L.top, L.edge, shade(L.floor, 1.15) }
    K.base[i] = L.floor
  end
end
local function put(a, x, y) lg.draw(a.img, floor(x / PX + .5) * PX, floor(y / PX + .5) * PX, 0, PX, PX, floor(a.w / 2), a.h) end

-- ── 굴 한 층 그림(960×1408칸). 지금 굴의 것만 들고 있는다 ──
local FACE = 56                                     -- 벽 앞면 높이(칸) = wall.png의 높이
local made, things = {}, {}
local warming, warmTo                              -- 미리 만드는 중인 굴(코루틴)과 번호
local function rest(y) if warmTo and y % 2 == 0 and coroutine.running() then coroutine.yield() end end
local function pixels(data) return ffi.cast("uint32_t*", data:getFFIPointer()) end
local function pack(c, k) k = k or 1; local function b(v) return floor(min(1, v * k) * 255 + .5) end; return b(c[1]) + b(c[2]) * 256 + b(c[3]) * 65536 + 255 * 16777216 end
local function build(i)
  local d = M.dens[i]
  local L, id = LOOK[d.animal + 1], G.animalIds[d.animal + 1]
  local C = M.DEN_CELL / PX                          -- 64칸
  local w, h = d.w * C, d.h * C
  -- 벽 모양: 8칸마다 둘레의 바위 비율을 재 두고 사이를 이어 부드러운 경계를 얻는다
  local STEP = 8
  local nw, nh = w / STEP + 3, h / STEP + 3
  local field = ffi.new("float[?]", nw * nh)
  local function rock(x, y) local cx, cy = floor(x / C), floor(y / C); if cx < 0 or cy < 0 or cx >= d.w or cy >= d.h then return 1 end; local c = d.rows[cy + 1]:byte(cx + 1); return (c == 35 or c == 79) and 1 or 0 end
  for ny = 0, nh - 1 do
    rest(ny)
    for nx = 0, nw - 1 do
      local x, y, n = (nx - 1) * STEP, (ny - 1) * STEP, 0
      for v = -2, 2 do for u = -2, 2 do n = n + rock(x + u * 6, y + v * 6) end end
      field[ny * nw + nx] = n / 25
    end
  end
  local solid, rough = ffi.new("uint8_t[?]", w * h), L.rough
  for y = 0, h - 1 do
    rest(y)
    for x = 0, w - 1 do
      local p, q = floor(x / 2) % 128, floor(y / 2) % 128
      local fx = (x + (WIDE[q * 128 + p] - .5) * rough) / STEP + 1
      local fy = (y + (WIDE[p * 128 + q] - .5) * rough * .8) / STEP + 1
      fx, fy = max(0, min(nw - 1.01, fx)), max(0, min(nh - 1.01, fy))
      local ix, iy = floor(fx), floor(fy)
      local tx, ty, k = fx - ix, fy - iy, iy * nw + ix
      local v = (field[k] * (1 - tx) + field[k + 1] * tx) * (1 - ty) + (field[k + nw] * (1 - tx) + field[k + nw + 1] * tx) * ty
      solid[y * w + x] = v > .5 and 1 or 0
    end
  end
  -- 칠하기: 아래에서 위로 올라가며 바닥까지 몇 칸인지 센다(벽 앞면 = 바닥 바로 위 FACE칸)
  local data = love.image.newImageData(w, h)
  local floorData, wallData = love.image.newImageData(DIR .. id .. "/floor.png"), love.image.newImageData(DIR .. id .. "/wall.png")
  local out, ground, wall, FW, FH, WW = pixels(data), pixels(floorData), pixels(wallData), floorData:getWidth(), floorData:getHeight(), wallData:getWidth()
  local dim, dark = ffi.new("uint32_t[?]", FW * FH), ffi.new("uint32_t[?]", FW * FH)      -- 벽 밑 그늘에 쓰는 어두운 바닥
  for k = 0, FW * FH - 1 do
    local v = ground[k]
    local r, g, b = v % 256, floor(v / 256) % 256, floor(v / 65536) % 256
    dim[k] = floor(r * .78) + floor(g * .78) * 256 + floor(b * .8) * 65536 + 255 * 16777216
    dark[k] = floor(r * .55) + floor(g * .55) * 256 + floor(b * .6) * 65536 + 255 * 16777216
  end
  local TOP, TOP2, EDGE, LINE = pack(L.top), pack(L.top, 1.5), pack(L.edge), pack(INK)
  local up = ffi.new("int32_t[?]", w)
  for x = 0, w - 1 do up[x] = 999 end
  for y = h - 1, 0, -1 do
    rest(y)
    for x = 0, w - 1 do
      local k = y * w + x
      if solid[k] == 1 then
        local t = up[x] + 1
        up[x] = t
        if t <= FACE then out[k] = wall[(FACE - t) * WW + x % WW]
        elseif t == FACE + 1 then out[k] = LINE
        else                                         -- 벽 위: 캄캄하고, 바닥과 닿는 가장자리만 밝다
          local near = 9
          for s = 1, 5 do if x >= s and solid[k - s] == 0 or x + s < w and solid[k + s] == 0 or y >= s and solid[k - s * w] == 0 then near = s; break end end
          out[k] = near == 1 and LINE or near <= 5 and EDGE or t <= FACE + 4 and EDGE or WIDE[floor(y / 3) % 128 * 128 + floor(x / 3) % 128] > .66 and TOP2 or TOP
        end
      else
        up[x] = 0
        local q = y % FH * FW + x % FW
        local c = ground[q]
        for s = 1, 11 do if y >= s and solid[k - s * w] == 1 then c = s < 5 and dark[q] or dim[q]; break end end      -- 벽 밑 그늘
        if x > 3 and (solid[k - 1] == 1 or solid[k - 4] == 1) then c = dim[q] end
        out[k] = c
      end
    end
  end
  -- 벽 앞에 세우는 것: 등불은 고르게, 그 사이에 장식 셋을 섞어서. 문과 떨어진 곳에만
  local list, turn = {}, 0
  for cy = 2, d.h do
    for cx = 2, d.w - 1 do
      local c, n = d.rows[cy]:byte(cx), d.rows[cy - 1]:byte(cx)
      if c ~= 35 and c ~= 79 and n == 35 then
        local x, y = (cx - .5) * M.DEN_CELL, (cy - 1) * M.DEN_CELL + 20
        local lamp = (cx * 2 + cy) % 3 == 0
        if not M.nearDoor(i, x, y, 170) and (lamp or hash(cx, cy, 6) < .6) then
          if not lamp then turn = turn + 1 end
          list[#list + 1] = { x = x + (hash(cx, cy, 8) - .5) * 16, y = y + hash(cx, cy, 9) * 10, name = lamp and "lamp" or "d" .. (turn % 3 + 1) }
        end
      end
    end
  end
  local img = lg.newImage(data); img:setFilter("nearest", "nearest")
  data:release(); floorData:release(); wallData:release()
  return img, list
end
local function keep(i, img, list)
  for k in pairs(made) do if M.dens[k].animal ~= M.dens[i].animal then made[k]:release(); made[k], things[k] = nil, nil end end
  made[i], things[i] = img, list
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
-- 땅 캔버스에: 바닥·벽, 등불·장식, 다음 굴 문, 밖으로 나가는 빛
function D.ground(g)
  local i, t = g.island, K.time()
  local d = M.dens[i]
  local L, A = LOOK[d.animal + 1], art[d.animal + 1]
  lg.setColor(L.top); lg.rectangle("fill", g.x - 460, g.y - 760, 920, 1560)
  lg.setColor(1, 1, 1); lg.draw(sheet(i), 0, 0, 0, PX, PX)
  for _, o in ipairs(things[i]) do
    if abs(o.x - g.x) < 480 and abs(o.y - g.y) < 900 then
      local a = o.name == "lamp" and floor(t * 6 + o.x) % 4 == 0 and .88 or 1      -- 등불은 깜박인다
      lg.setColor(a, a, a); put(A[o.name], o.x, o.y)
    end
  end
  for _, o in ipairs(M.doors[i]) do
    if o.up then lg.setColor(1, 1, 1); put(A.gate, o.x, o.y + 12)
    else                                             -- 아래쪽 문: 바깥 빛이 계단처럼 밝아진다
      for k = 0, 4 do
        local v, c = (k + 1) / 5, L.floor
        lg.setColor(c[1] + (1 - c[1]) * v, c[2] + (.96 - c[2]) * v, c[3] + (.8 - c[3]) * v)
        lg.rectangle("fill", o.x - 48 + k * 4, o.y - 20 + k * 16, 96 - k * 8, 20)
      end
    end
  end
end
-- 섬의 동굴: 발 순서(byFoot)에 끼워 그린다. 내 동물이 뒤로 가면 비쳐 보인다
function D.draw(o, g)
  local hidden = g.y < o.y and g.y > o.cy - M.DEN_H and abs(g.x - o.cx) < M.DEN_W
  lg.setColor(1, 1, 1, hidden and .5 or 1); put(art[o.animal + 1].cave, o.cx, o.cy)
end
-- 표지판: 빈 판 가운데에 그 굴 동물의 새끼 그림
function D.drawSign(o)
  local n = DATA[o.animal + 1]
  lg.setColor(1, 1, 1); put(art[o.animal + 1].sign, o.cx, o.cy)
  local face = K.face(o.animal, 1)
  local size = max(face.w, face.h)
  lg.setColor(1, 1, 1); Art.center(face, o.cx, o.cy - n.signUp * PX, size * 2 <= n.signBox * PX + 8 and size * 2 or size, true)
end
local stands = {}                                   -- 그리기 차례에 넣을 물건(문마다 동굴 하나, 표지판 하나)
function D.stands(g, order)
  local list = M.doors[g.island]
  for k = 1, #list do
    local o = list[k]
    if o.cave and abs(o.x - g.x) < 360 + M.DEN_W + 20 and o.y - g.y > -720 and o.y - g.y < 740 + M.DEN_H then
      local s = stands[o]
      if not s then
        local sx, sy = o.x + M.SIGN_X, o.y + M.SIGN_Y
        s = { { stand = "cave", cx = o.x, cy = o.y + 8, x = o.x, y = o.y - 84, animal = o.animal }, { stand = "sign", cx = sx, cy = sy, x = sx, y = sy, animal = o.animal } }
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
        K.outlined(NAME[o.animal], o.x + M.SIGN_X - 100, o.y + M.SIGN_Y + 4, 200, "center", 36, K.CREAM); K.bold(LEVEL[o.animal], o.x + M.SIGN_X - 120, o.y + M.SIGN_Y + 41, 240, "center", LEVEL_COLOR, K.signFont)
      elseif o.up then K.outlined(STEP[o.floor], o.x - 100, o.y - 232, 200, "center", 36, K.CREAM)
      else K.outlined(o.floor == 0 and "밖" or STEP[o.floor], o.x - 100, o.y - 76, 200, "center", 36, K.CREAM) end
    end
  end
  if den and den.floor == M.DEN_FLOORS then
    for k = 1, #g.near do local e = g.near[k]; if e.king and e.dead <= 0 then K.outlined(KING[e.animal], e.x - 120, e.y - e.size - 132, 240, "center", 36, K.GOLD) end end
  end
end
-- 떠다니는 것(동물마다 다르다: LOOK의 mote)
function D.motes(g, camX, camY)
  local m, t = LOOK[M.dens[g.island].animal + 1].mote, K.time()
  for k = 1, 22 do
    local a, b = hash(k, 1, 3), hash(k, 2, 5)
    local x = -camX + (a * 720 + (m[3] + (a - .5) * 30) * t + sin(t * .9 + k) * 20 + camX) % 760 - 20
    local y = -camY + (b * 1280 + m[4] * (.6 + .8 * b) * t + camY) % 1320 - 20
    if sin(t * 2.2 + k * 1.7) > -.2 then lg.setColor(m[k % 2 + 1]); lg.rectangle("fill", floor(x / 2) * 2, floor(y / 2) * 2, m[5], m[6]) end
  end
end
-- 지도: 바닥 칸만 밝게(그 섬 좌표로 옮겨져 있어야 한다)
function D.mapLand(i, k)
  local d, C = M.dens[i], M.DEN_CELL
  local L = LOOK[d.animal + 1]
  for pass = 1, 2 do
    local e = pass == 1 and 3 / k or 0
    lg.setColor(pass == 1 and L.edge or L.floor)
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
