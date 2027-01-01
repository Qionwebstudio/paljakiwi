-- 오행별 공격 개성의 모습(2027-01-01, 규칙은 src/game/style.lua): 호랑이 발톱 · 토끼 활과 꽃밭 · 뱀 불길 · 말 불발굽·불칼·불수레 · 개 흙벽과 돌문 · 원숭이 금구슬·방망이·금종 · 돼지 물벼락·항아리·고래.
-- 몸 그림은 그대로 두고 때릴 때만 나타난다. 반투명 없이 픽셀 그림(코드로 만든 글리프)과 단색 도형만 쓴다. 대장은 한 칸 2px, 부하는 작은 글리프.
local R = require("src.game.rules")
local lg = love.graphics
local floor, min, max, sin, cos, sqrt, pi, atan2 = math.floor, math.min, math.max, math.sin, math.cos, math.sqrt, math.pi, math.atan2
local X = {}
local INK = { .09, .08, .12 }
local GREEN, LIGHT, DEEP = { .36, .78, .43 }, { .82, 1, .72 }, { .1, .26, .17 }
local FIRE = { k = { .44, .1, .1 }, r = { .91, .3, .2 }, o = { 1, .58, .2 }, y = { 1, .86, .36 }, w = { 1, .98, .82 } }
local GOLD = { k = INK, d = { .62, .42, .14 }, g = { .93, .7, .24 }, y = { 1, .87, .42 }, w = { 1, .99, .84 } }
local DIRT = { k = INK, d = { .36, .29, .24 }, b = { .55, .46, .38 }, l = { .72, .64, .54 }, w = { .88, .83, .74 }, g = { .5, .6, .4 } }
local STONE = { k = INK, d = { .34, .33, .34 }, b = { .52, .51, .5 }, l = { .71, .7, .67 }, w = { .9, .89, .85 } }
local CRYSTAL = { k = INK, d = { .42, .45, .54 }, b = { .6, .62, .68 }, l = { .8, .82, .86 }, w = { 1, 1, 1 } }
local WATER = { k = { .08, .15, .32 }, d = { .17, .38, .74 }, b = { .33, .6, .95 }, l = { .62, .84, 1 }, w = { .96, 1, 1 }, j = { .58, .4, .3 }, i = { .76, .56, .42 }, n = { .38, .25, .2 } }
local G = {}                                        -- 글리프
local list, free, time = {}, {}, 0
local pv                                            -- palview: 부하가 지금 있는 자리

-- 불꽃 글리프: 물방울 꼴, 안쪽부터 하양·노랑·주황·빨강·어두운 테두리. phase로 끝이 좌우로 흔들린다
local function flame(w, h, phase, Art)
  local rows = {}
  for y = 1, h do
    local t, row = (y - .5) / h, {}
    local half = (t < .62 and (t / .62) ^ 1.25 or sqrt(max(0, 1 - ((t - .62) / .4) ^ 2))) * w / 2
    local mid = w / 2 + sin(t * 5 + phase) * (1 - t) * w * .24
    for x = 1, w do
      local d = math.abs(x - .5 - mid) / max(.4, half)
      local low = max(0, .75 - t) * .9                -- 위로 갈수록 식은 색
      local c = "."
      if half > .3 and d <= 1 then
        local v = d + low
        c = v < .34 and "w" or v < .58 and "y" or v < .84 and "o" or "r"
      end
      row[x] = c
    end
    rows[y] = row
  end
  for y = 1, h do for x = 1, w do                     -- 어두운 테두리
    if rows[y][x] == "." then
      local function at(a, b) local q = rows[b] and rows[b][a]; return q and q ~= "." and q ~= "k" end
      if at(x - 1, y) or at(x + 1, y) or at(x, y - 1) or at(x, y + 1) then rows[y][x] = "k" end
    end
  end end
  for y = 1, h do rows[y] = table.concat(rows[y]) end
  return Art.glyph(rows, FIRE)
end
-- 불수레 바퀴: 테·살 여섯·가운데 축, 둘레에 불꽃 이빨
local function wheel(n, Art)
  local rows, c = {}, (n + 1) / 2
  for y = 1, n do
    local row = {}
    for x = 1, n do
      local dx, dy = x - c, y - c
      local r, a = sqrt(dx * dx + dy * dy) / (n / 2), atan2(dy, dx)
      local tooth = .84 + .14 * max(0, sin(a * 8 + r * 3))
      local spoke = math.abs(sin(a * 3)) * r * n / 2 < 1.4
      row[x] = r > tooth and "." or r > tooth - .1 and "r" or r > .7 and "o" or r > .56 and "y" or r > .48 and "k" or r < .16 and "w" or spoke and "y" or "."
    end
    rows[y] = table.concat(row)
  end
  return Art.glyph(rows, FIRE)
end
-- 칸마다 색을 정하는 함수로 글리프를 만들고 어두운 테두리를 두른다
local function shape(w, h, pick, colors, Art)
  local rows = {}
  for y = 1, h do rows[y] = {}; for x = 1, w do rows[y][x] = pick(x, y) or "." end end
  local out = {}
  for y = 1, h do
    local row = {}
    for x = 1, w do
      local c = rows[y][x]
      if c == "." then
        for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do local q = rows[y + d[2]] and rows[y + d[2]][x + d[1]]; if q and q ~= "." then c = "k" end end
      end
      row[x] = c
    end
    out[y] = table.concat(row)
  end
  return Art.glyph(out, colors)
end
function X.init(kit)
  local Art = kit.Art
  X.init2(Art); X.init3(Art); X.initMore(Art)
  pv = kit.pv
  G.flame = {}
  for s, q in ipairs({ { 7, 9 }, { 11, 15 }, { 15, 21 }, { 21, 29 } }) do G.flame[s] = {}; for f = 1, 3 do G.flame[s][f] = flame(q[1], q[2], f * 2.1, Art) end end
  G.wheel, G.wheel2 = wheel(27, Art), wheel(45, Art)
  local wood = { k = INK, b = { .55, .34, .2 }, l = { .78, .54, .32 }, g = GREEN, d = { .2, .5, .3 }, p = { 1, .7, .8 }, w = { 1, .97, .94 }, y = { 1, .84, .36 } }
  -- 새순 활: 오른쪽이 앞(활 배), 시위는 따로 선으로
  G.bow = shape(18, 36, function(x, y)
    local v = (y - 18.5) / 16.5
    if math.abs(v) > 1 then return end
    local mid = 3 + 10 * cos(v * pi / 2)
    local d = x - mid
    if math.abs(v) < .2 then return math.abs(d) < 2 and (d < 0 and "d" or "g") end      -- 손잡이: 초록 천
    if math.abs(d) < 1.5 then return d < 0 and "b" or "l" end
    local leaf = math.abs(math.abs(v) - .62)                                        -- 바깥으로 돋은 새순
    if d >= 1.5 and d < 5.2 - leaf * 24 and leaf < .14 then return leaf < .04 and "d" or "g" end
  end, wood, Art)
  G.arrow = Art.glyph({ ".kkk............", "kgggk.......kk..", ".kgdgkkkkkkkgkk.", "..kllllllllllggk", ".kgdgkkkkkkkgkk.", "kgggk.......kk..", ".kkk............" }, wood)
  G.arrow2 = Art.glyph({ "kk.....k.", "kgkkkkkgk", ".llllllgg", "kgkkkkkgk", "kk.....k." }, wood)
  G.leaf = Art.glyph({ "..kk.", ".kggk", "kgdgk", "kdgk.", ".kk.." }, wood)
  G.sprout = Art.glyph({ "kkk.kkk", "kggkggk", ".kdgdk.", "..kdk..", "..kdk..", "..kdk.." }, wood)
  G.flower = Art.glyph({ "....kkk....", "...kwwwk...", ".kkkwwpkkk.", "kwwkwpkwwwk", "kwwwkykwwpk", "kwppkyykppk", ".kkkyyykkk.", "..kwkykwwk.", ".kwwpkkpwwk", ".kwpk..kppk", "..kk....kk." }, wood)
  G.flower2 = shape(17, 17, function(x, y)           -- 목련 큰 꽃
    local dx, dy = x - 9, y - 9
    local r, a = sqrt(dx * dx + dy * dy), atan2(dy, dx)
    if r < 1.8 then return "y" end
    local edge = 4.6 + 3 * math.abs(cos(a * 2.5 + .4))
    return r < edge and (r < 3.4 and "p" or "w") or nil
  end, wood, Art)
  G.vine = Art.glyph({ "..kk......kk......kk..", ".kggk....kggk....kggk.", ".kdgk....kdgk....kdgk.", "kkkkkkkkkkkkkkkkkkkkkk", "gdggdggdggdggdggdggdgg", "kkkkkkkkkkkkkkkkkkkkkk", "....kgdk....kgdk......", "....kggk....kggk......", ".....kk......kk......." }, wood)
  -- 불칼: 왼쪽 손잡이, 오른쪽 끝
  G.sword = Art.glyph({ "......kk....rr....r...........", "......kbk.rroorrroorr.r.......", "......kbkroooyyooooyyrorr.....", "kkkkkkkbkoyyyyyyyyyyyyyooorr..", "kbbbbbbykyywwwwwwwwwwwyyyyyorr", "kbbbbbbykyywwwwwwwwwwwyyyyyorr", "kkkkkkkbkoyyyyyyyyyyyyyooorr..", "......kbkroooyyooooyyrorr.....", "......kbk..roorroorr.r........", "......kk.....rr...r..........." }, { k = INK, b = { .86, .64, .26 }, r = FIRE.r, o = FIRE.o, y = FIRE.y, w = FIRE.w })
end
local function brick(w, h, bw, bh)                  -- 돌쌓기 무늬
  return function(x, y)
    local row = floor((y - 1) / bh)
    local q, r = (x - 1 + (row % 2) * floor(bw / 2)) % bw, (y - 1) % bh
    if q == bw - 1 or r == bh - 1 then return "d" end
    return (q == 0 or r == 0) and "l" or "b"
  end
end
function X.init2(Art)                               -- 개·원숭이·돼지
  local wall = brick(0, 0, 8, 5)
  G.wall = shape(30, 18, function(x, y) if x < 2 or x > 29 or y < 3 + (floor((x - 1) / 7) % 2) * 2 or y > 17 then return end; if y < 6 and (x * 3 + y) % 7 < 2 then return "g" end; return wall(x, y) end, DIRT, Art)
  local door = brick(0, 0, 11, 7)
  local function gate(crack)                        -- 돌문: 아치 꼭대기, 가운데 틈과 둥근 고리. crack 0~2 = 금
    return shape(36, 40, function(x, y)
      local dx = math.abs(x - 18.5)
      if dx > 16.5 or y > 39 then return end
      local top = 17 - sqrt(max(0, 1 - (dx / 17) ^ 2)) * 15
      if y < top then return end
      if crack > 0 and (math.abs(x - 9 - sin(y * .9) * 2 - y * .1) < .8 or crack > 1 and math.abs(x - 27 + sin(y * 1.1) * 2 + y * .12) < .9) then return "k" end
      if dx > 12.5 or y < top + 4 then return door(x, y) end
      if dx < .6 then return "k" end
      local r = sqrt((dx - 4) ^ 2 + (y - 25) ^ 2)
      if r > 1.6 and r < 3.1 then return "w" end
      return (dx > 11.5 or y < top + 5) and "d" or (y % 9 == 0) and "d" or "l"
    end, DIRT, Art)
  end
  G.door = { gate(0), gate(1), gate(2) }
  G.clod = { Art.glyph({ ".kkk.", "klbbk", "kbbdk", "kbddk", ".kkk." }, DIRT), Art.glyph({ "..kkkk..", ".klbbbk.", "klbbbddk", "kbbbdbdk", "kbdbbddk", ".kddddk.", "..kkkk.." }, DIRT) }
  G.mound = shape(30, 11, function(x, y) local d = math.abs(x - 15.5) / 14; if d > 1 then return end; local top = 10 - sqrt(1 - d * d) * (7 + sin(x * 1.3) * 1.2); return y > top and y < 11 and (y < top + 2 and "l" or (x * 5 + y * 3) % 11 < 2 and "d" or "b") or nil end, DIRT, Art)
  G.orb = shape(13, 13, function(x, y) local dx, dy = x - 7, y - 7; local r = sqrt(dx * dx + dy * dy); if r > 5.4 then return end; local v = dx + dy; return (dx + 2) ^ 2 + (dy + 2) ^ 2 < 2.4 and "w" or v < -2 and "y" or v > 4 and "d" or "g" end, GOLD, Art)
  G.spark = Art.glyph({ "...k...", "..kyk..", ".kywyk.", "kywwwyk", ".kywyk.", "..kyk..", "...k..." }, GOLD)
  -- 금 방망이: 손잡이·몸통·끝(몸통은 길이대로 늘여 그린다)
  G.rod = Art.glyph({ "kkkkkkkkkk", "wwwwwwwwww", "yyyyyyyyyy", "gggggggggg", "gggggggggg", "dddddddddd", "kkkkkkkkkk" }, GOLD)
  G.rodEnd = Art.glyph({ ".kkkkkkk.", "kywykywyk", "kywykywyk", "kggykggyk", "kggykggyk", "kggykggyk", "kggykggyk", "kdgdkdgdk", "kdgdkdgdk", ".kkkkkkk." }, GOLD)
  G.bell = shape(27, 29, function(x, y)
    local dx = x - 14
    if y < 5 then local r = sqrt(dx * dx + (y - 4) ^ 2); return r < 3.4 and r > 1.3 and "g" or nil end
    if y > 27 then return end
    local half = y < 10 and 4 + (y - 5) * 1.15 or 9 + (y - 10) * .17 + (y > 23 and 1.2 or 0)
    if math.abs(dx) > half then return end
    if y == 11 or y == 23 then return "d" end
    if y > 12 and y < 16 and math.abs(dx) > 2 and x % 3 == 0 then return "d" end
    if dx * dx + (y - 19) ^ 2 < 5 then return "w" end
    return dx < -half * .45 and "y" or dx > half * .55 and "d" or "g"
  end, GOLD, Art)
  G.drop = Art.glyph({ "..k..", "..k..", ".klk.", ".kbk.", "klbbk", "kwbdk", "kbbdk", ".kkk." }, WATER)
  G.drop2 = Art.glyph({ "....k....", "...klk...", "...kbk...", "..klbbk..", "..kbbbk..", ".klbbbbk.", "klwbbbdbk", "klwbbbddk", "kblbbbddk", ".kbbbddk.", "..kkkkk.." }, WATER)
  G.splash = { Art.glyph({ "..k.......k..", ".klk..k..klk.", ".kbk.klk.kbk.", "..k..kbk..k..", ".....kbk.....", ".kk.klbbk.kk.", "klbkkbbbkkblk", ".kbbbbwbbbbk.", "..kkkkkkkkk.." }, WATER), Art.glyph({ ".k..........k", "klk....k...lk", ".k....klk..k.", ".......k.....", "..k.......k..", ".klk.....klk.", "kbbbkkkkkbbbk", ".kkkbbbbbkkk.", "....kkkkk...." }, WATER) }
  G.fall = shape(20, 20, function(x, y) local dx = math.abs(x - 10.5); if dx > 9 then return end; return (x * 7 + floor(sin(x * 2) * 3)) % 5 < 1 and "w" or x % 4 == 1 and "l" or dx > 7 and "d" or "b" end, WATER, Art)
  G.jar = shape(28, 27, function(x, y)              -- 항아리: 주둥이가 위
    local dx = x - 14.5
    if y < 4 then return math.abs(dx) < 9 and (y < 2 and "i" or "n") or nil end
    if y < 6 then return math.abs(dx) < 7 and "n" or nil end
    local v = (y - 15) / 11
    if math.abs(v) >= 1 then return end
    local half = 13 * sqrt(1 - v * v) ^ .8
    if math.abs(dx) > half then return end
    if y == 13 or y == 14 then return (x + y) % 4 < 2 and "l" or "d" end
    return dx < -half * .5 and "i" or dx > half * .5 and "n" or "j"
  end, WATER, Art)
  G.whale = shape(52, 28, function(x, y)            -- 고래: 오른쪽을 본다
    local dx, dy = (x - 32) / 18, (y - 15) / 11
    local r = dx * dx + dy * dy
    if r < 1 then
      if (x - 43) ^ 2 + (y - 14) ^ 2 < 3 then return "k" end
      if y > 19 + (x - 30) * .08 then return x % 4 == 0 and "l" or "w" end
      return r > .72 and y > 14 and "d" or y < 9 and "l" or "b"
    end
    if x < 20 and x > 5 and math.abs(y - 13 - (20 - x) * -.25) < 1.5 + (x - 5) * .32 then return y > 14 and "d" or "b" end      -- 꼬리 자루
    if x < 11 and math.abs(math.abs(y - 9) - (11 - x) * .75) < 2.4 then return "b" end      -- 꼬리 갈래
  end, WATER, Art)
end
function X.init3(Art)                               -- 쥐·소·용·양·닭
  local function rock(w, h, seed)                     -- 모난 바위: 왼쪽 위가 밝고 금이 간 덩이
    return shape(w, h, function(x, y)
      local dx, dy = (x - w / 2 - .5) / (w / 2 - 1), (y - h / 2 - .5) / (h / 2 - 1)
      local a = atan2(dy, dx)
      if sqrt(dx * dx + dy * dy) > .9 + .1 * cos(a * 5 + seed) then return end
      local v = dx * .8 + dy + sin(x * .9 + seed) * .12
      if math.abs(dx * .7 - dy * .5 + .2 + sin(y * .8 + seed) * .08) < .045 and dy > -.3 then return "d" end
      return v < -.75 and "w" or v < -.15 and "l" or v < .55 and "b" or "d"
    end, STONE, Art)
  end
  G.rock = { rock(11, 10, 1), rock(17, 15, 2), rock(31, 29, 4) }
  -- 용의 바위: 모난 바위에 호박빛 금. 작은 것부터 넷
  local AMBER = { k = INK, d = { .34, .33, .34 }, b = { .52, .51, .5 }, l = { .71, .7, .67 }, w = { .9, .89, .85 }, a = { 1, .7, .2 }, y = { 1, .9, .45 } }
  local function boulder(n)
    local c, sides = (n + 1) / 2, { { 0, .96 }, { .9, .88 }, { 1.75, .98 }, { 2.7, .86 }, { 3.6, .97 }, { 4.5, .9 }, { 5.4, .93 } }
    return shape(n, n, function(x, y)
      local dx, dy, face = (x - c) / (c - 1), (y - c) / (c - 1), 0
      for i = 1, #sides do if cos(sides[i][1]) * dx + sin(sides[i][1]) * dy > sides[i][2] * .9 then return end end
      local zig = math.abs((dy * 1.6 + 2) % 1 - .5) * .7 - .17                 -- 번개처럼 꺾인 금 한 줄
      if math.abs(dx - zig) * (c - 1) < (n > 20 and 1.6 or n > 15 and 1.1 or .8) and math.abs(dy) < .74 then return dx < zig and "y" or "a" end
      face = dx * .7 + dy
      return face < -.75 and "w" or face < -.15 and "l" or face < .6 and "b" or "d"
    end, AMBER, Art)
  end
  G.boulder = { boulder(13), boulder(19), boulder(29), boulder(43) }
  G.star = Art.glyph({ "....k....", "...kwk...", "...kyk...", ".kkwydkk.", "kwyykyydk", ".kkydykk.", "...kyk...", "...kdk...", "....k...." }, GOLD)      -- 닭의 네 갈래 별 표창
  G.pillar = shape(16, 34, function(x, y)           -- 땅에서 솟는 모난 돌기둥: 왼쪽 면이 밝다
    local dx = x - 8.5
    local top = 3 + math.abs(dx + 1.5) * 1.1
    if y < top or math.abs(dx) > 5 + y * .06 then return end
    if y < top + 3 then return "w" end
    if (y * 3 + x) % 23 == 0 or y == 15 and dx > 0 or y == 24 and dx < 1 then return "d" end
    return dx < -1.5 and "l" or dx < 3 and "b" or "d"
  end, STONE, Art)
  G.slab = shape(22, 19, function(x, y)              -- 뒤집힌 땅덩이: 위는 풀, 아래로 좁아지는 흙
    local dx = x - 11.5
    if y < 3 + sin(x * 1.7) or math.abs(dx) > 10 - max(0, y - 9) * .55 + sin(y * 2) * .7 or y > 18 then return end
    return y < 6 + sin(x * 2.3) and "g" or (x * 5 + y * 7) % 11 < 2 and "w" or dx < -3 and "l" or dx < 3 and "b" or "d"
  end, DIRT, Art)
  local function crystals(list)                       -- 기울어 선 수정: { 밑 x, 밑 y, 끝 x, 끝 y, 반너비 }
    return shape(44, 44, function(x, y)
      for _, t in ipairs(list) do
        local dx, dy = t[3] - t[1], t[4] - t[2]
        local len = sqrt(dx * dx + dy * dy); dx, dy = dx / len, dy / len
        local along, side = (x - t[1]) * dx + (y - t[2]) * dy, (x - t[1]) * -dy + (y - t[2]) * dx
        local half = along > len * .66 and t[5] * (len - along) / (len * .34) or t[5]
        if along >= 0 and along <= len and math.abs(side) <= half then return math.abs(side) > half - .8 and "d" or side < -half * .15 and "w" or side < half * .5 and "l" or "b" end
      end
    end, CRYSTAL, Art)
  end
  G.cageBack = crystals({ { 13, 38, 8, 8, 3.6 }, { 31, 38, 36, 6, 3.6 }, { 22, 36, 22, 3, 4 } })
  G.cage = crystals({ { 7, 42, 2, 20, 3.6 }, { 37, 42, 42, 18, 3.6 }, { 16, 43, 12, 29, 3.2 }, { 28, 43, 32, 28, 3.2 }, { 22, 43, 22, 33, 3 } })
  -- 쇠깃털 칼: 오른쪽이 끝
  G.feather = Art.glyph({ "....kkkkkkk.....", "kkkkgygygygkkk..", "dddkyyyyyyyywwkk", "ggggwwwwwwwwwwwk", "dddkgygygygygykk", "kkkkdgdgdgdkkk..", "....kkkkkkk....." }, GOLD)
  G.feather2 = Art.glyph({ "..kkkkk..", "kkygygykk", "ddwwwwwwk", "kkgdgdgkk", "..kkkkk.." }, GOLD)
  G.sun = shape(35, 20, function(x, y)               -- 떠오르는 해: 반원과 햇살
    local dx, dy = x - 18, y - 19
    local r, a = sqrt(dx * dx + dy * dy), atan2(-dy, dx)
    if y > 19 then return end
    if r < 9 then return r < 5 and "w" or "y" end
    if r > 10.5 and r < 17 and math.abs(sin(a * 4.5 + .8)) > .8 then return r < 14 and "y" or "g" end
  end, GOLD, Art)
  local function bubble(n)                            -- 물방울 감옥: 속이 빈 테와 반짝임
    return shape(n, n, function(x, y)
      local dx, dy = x - n / 2 - .5, y - n / 2 - .5
      local r, a = sqrt(dx * dx + dy * dy), atan2(dy, dx)
      local R0 = n / 2 - 1.5
      if r > R0 or r < R0 - 2.2 then
        if r < R0 - 4 and r > R0 - 6.5 and a > -2.7 and a < -1.9 then return "w" end
        if (dx - R0 * .45) ^ 2 + (dy - R0 * .45) ^ 2 < 2.6 then return "l" end
        return
      end
      return a > -2.8 and a < -1.2 and "w" or a > .2 and a < 1.8 and "b" or "l"
    end, WATER, Art)
  end
  G.bubble = { bubble(27), bubble(41), bubble(61) }
  G.crest = shape(26, 24, function(x, y)             -- 말려 올라간 물마루: 오른쪽으로 넘어간다
    local back = 22 - 19 * sin(min(1, x / 17) * pi / 2)
    local dx, dy = x - 17, y - 11
    local r = sqrt(dx * dx + dy * dy)
    if x <= 17 and y >= back and y < 24 then
      if r < 4 and y > 8 then return "d" end
      return y < back + 2 and "w" or y < back + 5 and "l" or x % 5 == 0 and "l" or "b"
    end
    if x > 17 and y < 24 then
      if r < 9 and r > 4.5 and y < 13 then return r > 7.5 and "w" or "l" end
      if y > 17 + (x - 17) * .5 then return y < 19 + (x - 17) * .5 and "w" or "b" end
    end
  end, WATER, Art)
end
local function put(a, x, y, s, angle, flip, foot)
  lg.setColor(1, 1, 1)
  lg.draw(a.img, floor(x / 2 + .5) * 2, floor(y / 2 + .5) * 2, angle or 0, flip and -s or s, s, a.w / 2, foot and a.h or a.h / 2)
end
local function fire(size, x, y, s, seed, foot)
  local set = G.flame[max(1, min(4, size))]
  put(set[floor(time * 11 + seed) % 3 + 1], x, y, s, 0, floor(time * 5 + seed) % 2 == 0, foot)
end
local function add(kind, life, x, y)
  local f = table.remove(free) or {}
  f.kind, f.t, f.life, f.x, f.y, f.to, f.big, f.n, f.a, f.small, f.gold = kind, 0, life, x, y, nil, nil, nil, nil, nil, nil
  if #list > 120 then free[#free + 1] = table.remove(list, 1) end
  list[#list + 1] = f
  return f
end
local function hub(g, u)                            -- 때리는 쪽의 가슴(대장·부하)
  if u == g then return g.x, g.y - R.heroSize(g) * .42 end
  local x, y = pv.at(u)
  return x, y - 16
end
local function body(e) return e.x, e.y - e.size * .38 end

require("src.view.skillfx2")(X, { G = G, put = put, add = add, fire = fire, hub = hub, body = body, shape = shape, time = function() return time end, pal = function(p) return pv.at(p) end,
  colors = { INK = INK, GOLD = GOLD, DIRT = DIRT, WATER = WATER, FIRE = FIRE, STONE = STONE, CRYSTAL = CRYSTAL } })
-- 한 대가 들어간 순간(bite·palCast). k = 스킬 번호(0 평타, 4~6은 skillfx2.lua). 돌려주는 값: 이 동물의 모습을 여기서 그렸나
function X.hit(g, u, animal, e, k, tier)
  if not R.MOVES[animal] then return false end
  if k > 3 then if animal == 5 then u.flameE = e end; return X.more(g, u, animal, e, k) end
  local lead = u == g
  local x, y = body(e)
  local fx, fy = hub(g, u)
  local a = atan2(y - fy, x - fx)
  if animal == 2 then
    local f = add("claw", k > 0 and .42 or .32, x, y)
    f.a, f.n, f.big, f.small = x < fx and -1 or 1, k == 3 and 5 or 3, (k > 0 and 1.5 or 1) * (k == 3 and 1.25 or 1) * (.85 + tier * .1), not lead
    for i = 1, lead and (k == 1 and 6 or 3) or 1 do local m = add("leaf", .34 + i * .05, x + (i % 3 - 1) * 16, y - i * 5); m.to = u; m.n = i end
  elseif animal == 3 then
    if k == 1 then for i = 1, 6 do local m = add("leaf", .4 + i * .05, x + cos(i) * 22, y + sin(i) * 18); m.to, m.n = u, i end end
    local f = add("pop", .22, x, y); f.small = not lead
  elseif animal == 5 then
    u.flameE = e
    if k == 1 then local f = add("ball", .14, fx, fy); f.to, f.small = e, not lead end
  elseif animal == 6 then
    local charge = lead and g.charge or 0
    local b = add("burst", .3, x, y + e.size * .2); b.n = lead and (k > 0 and 8 or 4 + floor(charge * 5)) or 3; b.big, b.small = k > 0 or charge > .5, not lead
    if k == 3 or tier == 4 then local f = add("wheel", k == 3 and .34 or .22, fx, fy); f.to, f.big, f.small = e, k == 3, not lead end
    if tier >= 3 and k ~= 1 and (tier == 3 or k == 2) then local f = add("sword", k == 2 and .3 or .2, fx, fy); f.a, f.big, f.small, f.n = a, k == 2, not lead, x < fx and -1 or 1; f.to = u end
  elseif animal == 10 then                          -- 발로 파낸 흙이 상대에게 쏟아진다
    local f = add("dig", .3, fx, fy + 24); f.to, f.n, f.small = e, lead and (k > 0 and 12 or 5 + tier) or 4, not lead
    if k == 2 then local m = add("bury", .5, e.x, e.y); m.to = e end
  elseif animal == 8 then
    if k == 2 then local f = add("rod", .34, fx, fy); f.a, f.small, f.to = a, not lead, u
    elseif k == 3 then local f = add("bell", .5, g.x, g.y - R.heroSize(g) - 84); f.n = 1; local r = add("ring3", .5, g.x, g.y); r.n = 200
    elseif tier == 4 then local r = add("ring3", .3, x, y + 10); r.n = lead and 62 or 36                                    -- 영수: 종소리가 닿아 울려 퍼진다
    elseif tier == 1 then local f = add("poke", .18, fx, fy); f.a, f.small, f.to, f.n = a, not lead, u, x < fx and -1 or 1 end
    local sure = (u.count or 0) % R.SURE_EVERY == 0
    for i = 1, lead and (sure and 7 or 3) or 2 do local f = add("glint", sure and .42 or .26, x + cos(i * 2.2) * (sure and 34 or 20), y + sin(i * 2.2) * (sure and 30 or 16)); f.n = i end
  elseif animal == 11 then
    if tier < 4 or k > 0 then local f = add("pour", .26, fx, fy); f.to, f.n, f.small = e, lead and 6 + tier * 2 or 4, not lead end
    local s = add("splash", .28, x, e.y); s.small = not lead
    if k == 1 then local f = add("fall", .5, e.x, e.y); f.small = not lead
    elseif k == 2 then local f = add("jar", .6, g.x, g.y - R.heroSize(g) - 74); f.a = x < fx and -1 or 1; local r = add("ring4", .55, g.x, g.y); r.n, r.t = 210, -.12
    elseif k == 3 then local f = add("whale", .55, fx, fy); f.a, f.small = a, not lead end
  elseif animal == 0 then                           -- 쥐: 물방울이 톡톡
    for i = 1, k == 1 and 5 or (tier == 1 and lead or not lead) and 2 or 0 do
      local f = add("dart", .12, fx, fy); f.to, f.n, f.small, f.t = e, 1, not lead, -(i - 1) * (k == 1 and .08 or .07); f.a = i % 2 * 2 - 1
    end
    if k == 2 then local s = add("splash", .3, x, e.y); s.small = not lead
    elseif k == 3 then local f = add("tide", .6, fx, g.y); f.a, f.small = a, not lead
    else local s = add("splash", .18, x, y + 12); s.small = true end
  elseif animal == 1 then
    if k == 1 then                                    -- 땅 울림: 둘레에 돌기둥이 물결처럼
      for i = 1, lead and 16 or 8 do local q = i * (lead and pi / 4 or pi / 4) + (i > 8 and pi / 8 or 0); local r = i > 8 and 170 or 96; local f = add("pillar", .5, g.x + cos(q) * r, g.y + sin(q) * r * .6 + 6); f.t, f.small, f.n = i > 8 and -.09 or 0, not lead, .7 end
    elseif k == 2 then
      for i = 1, 6 do local f = add("pillar", .55, fx + cos(a) * (30 + i * 52), fy + sin(a) * (30 + i * 52) + R.heroSize(g) * .3); f.t, f.small, f.n = -(i - 1) * .045, not lead, .8 + i * .06 end
    else local f = add("pillar", .36, x, e.y + 8); f.small, f.n = not lead, .7 + tier * .12 end
    local c = add("clods", .3, x, e.y - 8); c.n = lead and 5 or 3
  elseif animal == 4 then
    if k == 1 then
      for i = 1, lead and 11 or 6 do local q = i * 2.4; local r = i == 1 and 0 or 50 + (i * 37) % 110; local f = add("drop", .34, e.x + cos(q) * r, e.y + sin(q) * r * .6); f.n, f.t, f.small = i % 2 + 1, -(i % 4) * .06, not lead end
    elseif k == 2 then local f = add("gust", .6, e.x, e.y - 10); f.small, f.to = not lead, e
    elseif k == 3 then
      for i = 1, lead and 26 or 12 do local r = sqrt(i / 26) * 285; local q = i * 2.4; local f = add("slab", .5, g.x + cos(q) * r, g.y + sin(q) * r * .6); f.t, f.n, f.small = -r / 285 * .16, i, not lead end
    else
      if not R.isFar(4, tier) then local f = add("dig", .26, fx, fy); f.to, f.n, f.small = e, lead and 6 or 3, not lead end      -- 새끼: 흙을 끼얹는다
      local c = add("clods", .34, x, y); c.n, c.big, c.a = lead and 10 or 4, lead, lead and 92 or nil
      if lead and tier > 1 then local r = add("ring2", .34, e.x, e.y); r.n = 40 + tier * 16 end      -- 떨어진 자리의 땅울림
    end
  elseif animal == 7 then
    if k == 2 then local f = add("roll", .5, fx, fy + 8); f.a, f.small = a, not lead
    elseif k == 3 then local c = add("clods", .4, e.x, e.y); c.n, c.big = 10, true
    else
      if tier ~= 2 or k == 1 or not lead then local f = add("ram", k == 1 and .24 or .16, fx, fy); f.to, f.n, f.small = e, k == 1 and 3 or 2, not lead end
      local c = add("clods", .32, x, y); c.n, c.big, c.a = (k == 1 and 14 or 6), k == 1 and lead, k == 1 and 90 or nil
    end
  elseif animal == 9 then
    if k == 1 then for i = -4, 4 do local f = add("fan", .3, fx, fy); f.a, f.small, f.n = a + i * .24, not lead, i end
    elseif k == 2 then
      for i = 0, 1 do local f = add("claw", .34, x, y); f.a, f.n, f.big, f.small, f.t, f.gold = i == 0 and 1 or -1, 3, 1.5, not lead, -i * .08, true end
    elseif k == 3 then
      local f = add("dawn", .7, g.x, g.y); f.small = not lead
      local r = add("ring3", .5, g.x, g.y); r.n = 210; local q = add("ring3", .5, g.x, g.y); q.n, q.t = 210, -.14
    else
      local far = R.isFar(9, tier)                    -- 원거리 등급은 별 표창, 왕은 날개 칼, 새끼는 콕콕 쪼기만
      if tier == 3 then local f = add("claw", .28, x, y); f.a, f.n, f.big, f.small, f.gold = x < fx and -1 or 1, 2, 1.1, not lead, true end
      for i = 1, lead and R.PECK or 2 do
        if far and not (lead and i == 1) then local f = add("dart", .1, fx, fy + (i - 2) * 12); f.to, f.n, f.small, f.t, f.a = e, 2, not lead, -(i - 1) * .08, i - 2 end
        local s = add("glint", .22, x + (i - 2) * 16, y + (i % 2) * 18 - 8); s.n, s.t = 1, -(i - 1) * .08 - .05
      end
    end
  end
  return true
end
function X.orb(x, y, e, i) local f = add("orb", .15, x, y - 30); f.to, f.t = e, -(i - 1) * .11 end
-- 개의 흙벽이 서고·막고·돌문이 터질 때, 원숭이가 단단해질 때
function X.guard(g, kind, n)
  if kind == "iron" then for i = 1, 5 do local f = add("glint", .4, g.x + cos(i * 1.26) * 44, g.y - 50 + sin(i * 1.26) * 44); f.n = i end
  elseif kind == "wallUp" then X.rise = 0
  elseif kind == "block" then X.hurtT = .18; local f = add("clods", .36, g.x + (X.side or 1) * 52, g.y - 26); f.n, f.big = n == 2 and 4 or 9, n ~= 2
  else local f = add("clods", .6, g.x, g.y - 40); f.n, f.big, f.a = 26, true, 190; local r = add("ring2", .4, g.x, g.y); r.n = 190 end
end
function X.vineShot(g, u, e) local x, y = hub(g, u); local f = add("shot", .14, x, y); f.to = e; local q = add("bind", .8, 0, 0); q.to = e end
function X.leap(x, y, e) local f = add("ball", .2, x, y - 30); f.to, f.n = e, 1 end
function X.ring(x, y, r) local f = add("ring", .42, x, y); f.n = r end

function X.clear() while #list > 0 do free[#free + 1] = table.remove(list) end end      -- 그리던 것을 모두 거둔다
function X.update(g, dt)
  time = time + dt
  X.rise, X.hurtT = min(1, (X.rise or 1) + dt * 5), max(0, (X.hurtT or 0) - dt)
  local e = g.target                                 -- 벽은 싸우는 상대 쪽에 선다
  if e and e.dead <= 0 and e.dir == g.island then X.side = e.x < g.x and -1 or 1 end
  for i = #list, 1, -1 do local f = list[i]; f.t = f.t + dt; if f.t >= f.life then free[#free + 1] = table.remove(list, i) end end
end

-- 땅에 깔리는 것(캐릭터보다 먼저): 말의 불길, 토끼의 꽃밭
function X.ground(g, lift)
  X.armor(g, g.y - lift, -1)
  for i = 1, #list do local f = list[i]; if f.kind == "dawn" then local p = f.t / f.life; put(G.sun, g.x, g.y - lift - R.heroSize(g) * (.2 + .34 * min(1, p * 3)), p > .85 and 4 or 6, 0, false, true) end end      -- 새벽 울음: 등 뒤로 떠오르는 해
  for i = 1, #g.near do local e = g.near[i]; if e.cage and e.dead <= 0 then put(G.cageBack, e.x, e.y - lift + 8, e.size > 110 and 4 or 2, 0, false, true) end end
  for i = 1, #g.fields do
    local f = g.fields[i]
    local left, y0 = f.life - f.t, f.y - lift
    if math.abs(f.x - g.x) < 560 and math.abs(f.y - g.y) < 860 then
      if f.kind == "fire" then
        local big = f.r > 90
        local size = left < .4 and 1 or (f.t < .12 or left < .9) and 2 or big and 3 or 2
        for k = 1, big and 9 or 3 do
          local a, q = k * 2.4 + i, big and f.r * (.25 + .75 * (k % 3) / 2) * .8 or 20
          fire(size - (k % 2 == 0 and size > 1 and 1 or 0), f.x + cos(a) * q, y0 + sin(a) * q * .5 + 8, 2, k * 1.7 + i, true)
        end
      elseif f.kind == "sand" then X.sand(f, y0, left)
      elseif f.kind == "bloom" then
        for k = 1, 14 do                             -- 꽃이 하나씩 피고, 끝날 때 하나씩 진다
          local a, q = k * 2.4, f.r * sqrt((k - .5) / 14) * .95
          local open = f.t - k * .03
          if open > 0 and left > (14 - k) * .03 then
            put(open < .14 and G.sprout or k % 3 == 0 and G.flower or G.flower2, f.x + cos(a) * q, y0 + sin(a) * q * .5 + (floor(time * 3 + k) % 4 == 0 and -2 or 0), 2, 0, k % 2 == 0)
          end
        end
      end
    end
  end
end

-- 낫 모양 한 줄(발톱): 굵기가 가운데에서 가장 크다
local function slash(x0, y0, x1, y1, bend, w, from, to)
  local nx, ny = -(y1 - y0), x1 - x0
  local d = max(1, sqrt(nx * nx + ny * ny)); nx, ny = nx / d, ny / d
  local px, py, pw
  for i = 0, 7 do
    local s = from + (to - from) * i / 7
    local b = sin(pi * s)
    local x, y, h = x0 + (x1 - x0) * s + nx * bend * b, y0 + (y1 - y0) * s + ny * bend * b, max(.6, w * sin(pi * min(1, s * .8 + .12)))
    if px then lg.polygon("fill", px - nx * pw, py - ny * pw, x - nx * h, y - ny * h, x + nx * h, y + ny * h, px + nx * pw, py + ny * pw) end
    px, py, pw = x, y, h
  end
end
local function claw(f)
  local s = f.big * (f.small and .55 or 1)
  for i = 1, f.n do
    local p = (f.t - (i - 1) * .025) / (f.life - .1)
    if p > 0 and p < 1 then
      local to, from = min(1, p * 4), max(0, (p - .45) / .55)
      local off = (i - (f.n + 1) / 2) * 22 * s
      local x0, y0 = f.x + (off - 26 * s) * f.a, f.y - 46 * s
      local x1, y1 = f.x + (off + 20 * s) * f.a, f.y + 42 * s
      lg.setColor(f.gold and GOLD.d or DEEP); slash(x0, y0, x1, y1, 12 * s * f.a, 8 * s + 2, from, to)
      lg.setColor(f.gold and GOLD.g or GREEN); slash(x0, y0, x1, y1, 12 * s * f.a, 8 * s - 1, from, to)
      lg.setColor(f.gold and GOLD.w or LIGHT); slash(x0, y0, x1, y1, 12 * s * f.a, 3 * s, from, to)
    end
  end
end
-- 뱀의 불길: 입에서 상대까지 끊기지 않는 불꽃. 달궈질수록 굵고 많다
local function stream(g, u)
  local e = u.flameE
  if not e or (u.flameT or 0) <= .15 or e.dead > 0 or e.dir ~= g.island or u == g and (g.moving or g.down > 0) then return end
  local lead = u == g
  local x0, y0 = hub(g, u)
  local x1, y1 = body(e)
  local dx, dy = x1 - x0, y1 - y0
  local d = max(1, sqrt(dx * dx + dy * dy))
  if d > 420 then return end
  local ux, uy = dx / d, dy / d
  local near = lead and R.heroSize(g) * .32 or 12
  x0, y0, d = x0 + ux * near, y0 + uy * near * .5, max(20, d - near)
  local heat, sun = u.heat or 0, (u.sun or 0) > 0
  local n = floor(d / (lead and 15 or 12)) + 3 + (sun and 3 or 0)
  local top = (lead and 2 or 1) + (heat > .55 and 1 or 0) + (sun and 1 or 0)
  for k = n, 1, -1 do
    local f = (time * 2.6 + k / n) % 1
    local side = sin(time * 17 + k * 2.3) * (3 + f * (lead and 12 or 6))
    fire(floor(1 + f * (top - .01) + .35), x0 + ux * d * f - uy * side, y0 + uy * d * f + ux * side, lead and 2 or 1, k)
  end
  if sun and lead then                                -- 태양 숨결: 입가에 작은 해
    local r = 15 + sin(time * 20) * 2
    lg.setColor(FIRE.o)
    for k = 0, 7 do local a = k * pi / 4 + time * 3; lg.polygon("fill", x0 + cos(a) * (r + 13), y0 + sin(a) * (r + 13), x0 + cos(a + .3) * r, y0 + sin(a + .3) * r, x0 + cos(a - .3) * r, y0 + sin(a - .3) * r) end
    lg.circle("fill", x0, y0, r); lg.setColor(FIRE.w); lg.circle("fill", x0, y0, r - 5)
  end
end
-- 토끼의 활: 겨누는 동안 앞에 떠 있고, 시위가 당겨졌다가 쏘면 돌아온다
local function bow(g)
  local e = g.target
  if g.animal ~= 3 or not R.leadFar(g) or g.down > 0 or g.moving or not e or e.dead > 0 or e.dir ~= g.island then return end
  local x, y = hub(g, g)
  local tx, ty = body(e)
  local d = sqrt((tx - x) ^ 2 + (ty - y) ^ 2)
  if d > R.FAR_REACH + 120 then return end
  local a = atan2(ty - y, tx - x)
  local c, s = cos(a), sin(a)
  x, y = x + c * R.heroSize(g) * .36, y + s * R.heroSize(g) * .26
  local pull = max(0, min(1, 1 - g.bite / (R.leadCool(g) * .7)))
  local sx, sy = x - c * (13 + pull * 18), y - s * (13 + pull * 18)
  lg.setLineWidth(2); lg.setColor(1, .97, .9)
  lg.line(x - c * 13 + s * 33, y - s * 13 - c * 33, sx, sy, x - c * 13 - s * 33, y - s * 13 + c * 33)
  lg.setColor(1, 1, 1)
  lg.draw(G.bow.img, x, y, a, 2, 2, G.bow.w / 2, G.bow.h / 2)
  if pull > .25 then lg.draw(G.arrow.img, sx, sy, a, 2, 2, 2, G.arrow.h / 2) end
end
function X.shot(a, g)                               -- 날아가는 새순 화살 · 하늘에서 떨어지는 용의 바위
  local e = a.e
  if a.animal == 4 then                              -- 머리 위에서 떠올라 크게 호를 그리고 상대에게 내리꽂힌다
    local lead, x, y = a.slot == 1, body(e)
    local tier = g.tgrade[a.slot] or 2
    local far = sqrt((x - a.x) ^ 2 + (y - a.y) ^ 2)
    if not a.full then a.full, a.fx, a.fy = max(far, 60), a.x, a.y - (lead and 30 + tier * 14 or 0) end
    local p = 1 - min(1, far / a.full)
    local turn = (x < a.fx and -1 or 1) * floor(p * 5) * pi / 2             -- 90도씩만 돌려 픽셀이 뭉개지지 않게
    local qx, qy = a.fx + (x - a.fx) * p, a.fy + (y - a.fy) * p * p - sin(p * pi) * (40 + a.full * .22)
    put(G.boulder[lead and tier or 1], qx, qy, 2, turn)
    if lead and tier > 2 then for k = -1, 1, 2 do put(G.boulder[1], qx + k * (30 + tier * 7), qy - 10 + k * 12, 2, turn * k) end end
    return
  end
  local art = a.slot == 1 and G.arrow or G.arrow2
  lg.setColor(1, 1, 1)
  lg.draw(art.img, a.x, a.y, atan2(e.y - e.size * .35 - a.y, e.x - a.x), 2, 2, art.w / 2, art.h / 2)
end

-- 개의 흙벽(쌓인 만큼)과 돌문: 상대 쪽 앞을 막아 선다
local function guardWall(g)
  if g.down > 0 then return end
  local side, shake = X.side or 1, (X.hurtT or 0) > 0 and (floor(time * 40) % 2 * 4 - 2) or 0
  local x = g.x + side * R.heroSize(g) * .52 + shake
  if (g.door or 0) > 0 then
    local left = g.door / g.doorMax
    put(G.door[left > .66 and 1 or left > .33 and 2 or 3], x, g.y + 14, 2, 0, false, true)
  end
  for i = 1, g.door and 0 or g.wall or 0 do
    local a = G.wall
    local h = i == g.wall and X.rise or 1              -- 땅에서 솟는다: 윗부분부터 보이게 잘라 그린다
    local rows = max(1, floor(a.h * h))
    G.cut = G.cut or lg.newQuad(0, 0, a.w, a.h, a.w, a.h)
    G.cut:setViewport(0, 0, a.w, rows)
    lg.setColor(1, 1, 1)
    lg.draw(a.img, G.cut, floor((x + (i - 1) * side * 12) / 2) * 2, floor((g.y + 12 - (i - 1) * 16) / 2) * 2 - rows * 2, 0, 2, 2, a.w / 2, 0)
  end
end
-- 소의 바위 갑옷: 돌 다섯이 몸을 돈다. side -1 = 몸 뒤(땅 그릴 때), 1 = 몸 앞
function X.armor(g, y, side)
  if not g.rock or g.down > 0 then return end
  local n, r = g.rock > .2 and 5 or 2, R.heroSize(g) * .46 + 12
  for k = 1, n do
    local a = time * 2.6 + k * 2 * pi / n
    if sin(a) * side >= 0 and (g.rockT > .5 or floor(time * 12) % 2 == 0) then put(G.rock[2], g.x + cos(a) * r, y - R.heroSize(g) * .34 + sin(a) * r * .42, 2, k) end
  end
end
-- 캐릭터 위에 그리는 것
function X.over(g)
  if g.animal == 5 then stream(g, g) end
  for i = 1, #g.pals do if g.pals[i].animal == 5 then stream(g, g.pals[i]) end end
  bow(g)
  guardWall(g)
  X.armor(g, g.y, 1)
  X.lasting(g); X.bombs(g)
  if g.dawn and g.down <= 0 then put(G.spark, g.x, g.y - R.heroSize(g) * .9 - 12 - (floor(time * 6) % 2) * 2, 2) end      -- 새벽 울음: 다음 한 대가 치명타
  for i = 1, #g.pals do local p = g.pals[i]; if p.dawn then local x, y = pv.at(p); put(G.spark, x, y - 46 - (floor(time * 6 + i) % 2) * 2, 1) end end
  if g.animal == 6 and g.moving and g.runT > R.CHARGE_FROM and g.down <= 0 then      -- 달리는 말의 불발굽
    local w, size = R.heroSize(g) * .28, g.runT > R.CHARGE_FULL and 3 or 2
    fire(size, g.x - w, g.y + 4, 2, 1, true); fire(size, g.x + w, g.y + 4, 2, 2, true)
    fire(size - 1, g.x, g.y + 8, 2, 3, true)
  end
  for i = 1, #g.near do                               -- 덩굴 상처가 난 상대
    local e = g.near[i]
    if e.wound and e.dead <= 0 then local x, y = body(e); put(G.vine, x, y - 6, 2); put(G.vine, x, y + 16, 2, 0, true) end
    if e.wet and e.dead <= 0 then                     -- 젖은 상대: 물방울이 뚝뚝
      local x, y = body(e)
      for k = 1, 3 do local q = (time * 1.3 + k * .37) % 1; put(G.drop, x + (k - 2) * e.size * .24, y - e.size * .12 + q * e.size * .42, 2) end
    end
    if e.cage and e.dead <= 0 then put(G.cage, e.x, e.y + 16, e.size > 110 and 4 or 2, 0, false, true) end      -- 수정 동굴에 갇힘
    if e.bubble and e.dead <= 0 then local x, y = body(e); put(G.bubble[e.size > 150 and 3 or e.size > 84 and 2 or 1], x, y - 4 + sin(time * 4) * 4, 2 + (e.size > 84 and 1 or 0)) end      -- 물방울 안
    if e.root and e.dead <= 0 then put(G.mound, e.x, e.y + 10, 2, 0, false, true) end      -- 파묻힌 발
  end
  for i = 1, #list do
    local f = list[i]
    local p, s, kind = f.t / f.life, f.small and 1 or 2, f.kind
    if kind == "claw" then if f.t >= 0 then claw(f) end
    elseif kind == "leaf" then                        -- 되찾은 체력: 잎이 상대에게서 나에게로
      local x, y = hub(g, f.to)
      put(G.leaf, f.x + (x - f.x) * p * p, f.y + (y - f.y) * p * p - sin(p * pi) * (24 + f.n * 5), 2, floor(f.t * 14 + f.n) * pi / 2)
    elseif kind == "pop" then
      for k = 1, 5 do local a = k * 1.26 + .3; put(G.leaf, f.x + cos(a) * (8 + p * 34) * s / 2, f.y + sin(a) * (8 + p * 28) * s / 2, 2, k * pi / 2) end
    elseif kind == "ball" or kind == "wheel" or kind == "shot" then
      local x, y = body(f.to)
      local qx, qy = f.x + (x - f.x) * p, f.y + (y - f.y) * p - (f.n and sin(p * pi) * 40 or 0)
      if kind == "ball" then fire(f.small and 2 or 4, qx, qy, 2, i); fire(2, qx - (x - f.x) * .1, qy - (y - f.y) * .1, 2, i + 1)
      elseif kind == "shot" then lg.setColor(1, 1, 1); lg.draw(G.arrow.img, qx, qy, atan2(y - f.y, x - f.x), 2, 2, 8, 3)
      else put(f.big and G.wheel2 or G.wheel, qx, qy, s, f.t * (x < f.x and -22 or 22)) end
    elseif kind == "bind" then local x, y = body(f.to); if f.t > .12 and f.to.dead <= 0 then put(G.vine, x, y + 14, 2) end
    elseif kind == "burst" then
      for k = 1, f.n do
        local a, q = k * 2 * pi / f.n + .5, (10 + p * (f.big and 64 or 40)) * s / 2
        fire((p < .5 and 3 or p < .8 and 2 or 1) - (f.big and 0 or 1), f.x + cos(a) * q, f.y + sin(a) * q * .6 - p * 12, s, k)
      end
    elseif kind == "ring" then
      for k = 1, 16 do local a, q = k * pi / 8, f.n * (.3 + .7 * (1 - (1 - p) ^ 2)); fire(p < .6 and 3 or p < .85 and 2 or 1, f.x + cos(a) * q, f.y + sin(a) * q * .6, 2, k, true) end
    elseif f.t < 0 then                               -- 아직 차례가 아니다
    elseif X.draw2[kind] then X.draw2[kind](f, p)
    elseif kind == "dart" then                        -- 날아가 꽂히는 것: 물방울(1) · 별 표창(2)
      local x, y = body(f.to)
      y = y + (f.a or 0) * 9
      local art = f.n == 1 and (f.small and G.drop or G.drop2) or G.star
      put(art, f.x + (x - f.x) * p, f.y + (y - f.y) * p - (f.n == 1 and sin(p * pi) * 14 or 0), 2, atan2(y - f.y, x - f.x) + (f.n == 1 and pi / 2 or 0))
    elseif kind == "fan" then
      local d = 24 + 216 * (1 - (1 - p) ^ 2) * (f.small and .8 or 1)
      put(f.small and G.feather2 or G.feather, f.x + cos(f.a) * d, f.y + sin(f.a) * d, 2, f.a)
    elseif kind == "pillar" then                      -- 땅에서 솟았다가 내려간다: 윗부분부터 보이게 잘라 그린다
      local art, h = G.pillar, min(1, p * 5, (1 - p) * 4)
      local rows, q = max(1, floor(art.h * h)), (f.small and 1 or 2) * (f.n > 1.05 and 1.5 or 1)
      G.cut2 = G.cut2 or lg.newQuad(0, 0, art.w, art.h, art.w, art.h)
      G.cut2:setViewport(0, 0, art.w, rows)
      lg.setColor(1, 1, 1); lg.draw(art.img, G.cut2, floor(f.x / 2) * 2, floor(f.y / 2) * 2 - rows * q, 0, q, q, art.w / 2, 0)
      put(G.clod[1], f.x - 14 * s / 2 - p * 12, f.y - sin(p * pi) * 16, 2); put(G.clod[1], f.x + 14 * s / 2 + p * 12, f.y - sin(p * pi) * 20, 2)
    elseif kind == "drop" then                        -- 하늘에서 떨어지는 돌, 땅에 닿으면 부서진다
      if p < .6 then put(G.boulder[f.small and 1 or f.n], f.x + (1 - p / .6) * 50, f.y - (1 - (p / .6) ^ 2) * 320, 2, floor(p * 7) * pi / 2)
      else local q = (p - .6) / .4; for k = 1, 4 do local a = k * 1.57 + .7; put(G.clod[1], f.x + cos(a) * (8 + q * 26), f.y + sin(a) * (4 + q * 12) - sin(q * pi) * 16, 2, k) end end
    elseif kind == "gust" then                        -- 소용돌이: 흙덩이가 돌며 안으로 모인다
      for k = 1, f.small and 14 or 30 do
        local r = (1 - p) * (70 + (k * 53) % 150) + 16
        local a = k * 2.4 + p * 9
        local up = (1 - r / 230) * ((k % 5) * 20 + 10)
        put(G.clod[k % 3 == 0 and not f.small and 2 or 1], f.to.x + cos(a) * r, f.to.y + sin(a) * r * .55 - up, 2, k + p * 8)
      end
    elseif kind == "slab" then                        -- 땅덩이가 뒤집혀 튀어 오른다
      put(G.slab, f.x, f.y - sin(p * pi) * 46, s, (f.n % 2 == 0 and 1 or -1) * p * 2.6, f.n % 3 == 0)
    elseif kind == "roll" then
      local d = 20 + 350 * p
      local x, y = f.x + cos(f.a) * d, f.y + sin(f.a) * d
      for k = 1, 4 do put(G.clod[k % 2 + 1], x - cos(f.a) * (20 + k * 20), y - sin(f.a) * (20 + k * 20) + 20 - math.abs(sin(p * 14 + k)) * 14, 2, k) end
      put(G.rock[3], x, y - math.abs(sin(p * pi * 3)) * 12, s, (cos(f.a) < 0 and -1 or 1) * p * 12)
    elseif kind == "ram" then                         -- 바위를 앞세워 들이받는다
      local x, y = body(f.to)
      local q = min(1, p * 1.25)
      put(G.rock[f.small and f.n - 1 or f.n], f.x + (x - f.x) * q * .8, f.y + (y - f.y) * q * .8, 2, q * .6)
    elseif kind == "tide" then                        -- 밀물: 물마루 다섯이 나란히 밀려간다
      local d, c, n = -60 + 250 * p, cos(f.a), sin(f.a)
      for k = -2, 2 do
        local x, y = f.x + c * (d - math.abs(k) * 16) - n * k * 46 * s / 2, f.y + n * (d - math.abs(k) * 16) + c * k * 40 * s / 2
        put(G.crest, x, y - sin(p * pi) * 10 + sin(time * 12 + k) * 3, s, 0, c < 0, true)
      end
    elseif kind == "orb" then local x, y = body(f.to); put(G.orb, f.x + (x - f.x) * p, f.y + (y - f.y) * p - sin(p * pi) * 34, 2)
    elseif kind == "glint" then if p > f.n * .05 then put(G.spark, f.x, f.y - p * 10, p > .75 and 1 or 2, 0) end
    elseif kind == "poke" then                        -- 새끼 원숭이: 짧은 금 방망이로 톡
      local x, y = hub(g, f.to); local q = sin(p * pi) * 30 * s / 2
      lg.setColor(1, 1, 1); lg.draw(G.rod.img, x + cos(f.a) * (16 + q), y + sin(f.a) * (16 + q), f.a, s * 2, s, 0, 3.5); lg.draw(G.rodEnd.img, x + cos(f.a) * (16 + q + s * 20), y + sin(f.a) * (16 + q + s * 20), f.a, s, s, 0, 5)
    elseif kind == "rod" then                         -- 길어지는 금 방망이
      local x, y = hub(g, f.to); local long = 330 * (p < .35 and p / .35 or p > .75 and (1 - p) / .25 or 1)
      local c, n = cos(f.a), sin(f.a)
      lg.setColor(1, 1, 1); lg.draw(G.rod.img, x + c * 14, y + n * 14, f.a, max(1, long - 28) / 10, s * 1.5, 0, 3.5)
      lg.draw(G.rodEnd.img, x + c * 8, y + n * 8, f.a, s * 1.5, s * 1.5, 0, 5); lg.draw(G.rodEnd.img, x + c * long, y + n * long, f.a, s * 1.5, s * 1.5, 9, 5)
    elseif kind == "swing" then                       -- 영수 원숭이: 금종을 휘두른다
      local x, y = hub(g, f.to); local now = f.a + f.n * (p - .5) * 2.2; local r = 66 * s / 2
      lg.setColor(1, 1, 1); lg.draw(G.bell.img, x + cos(now) * r, y + sin(now) * r * .8, now - pi / 2, s, s, G.bell.w / 2, 6)
      for k = 1, 3 do local a = now - f.n * k * .3; put(G.spark, x + cos(a) * (r + 26 * s), y + sin(a) * (r + 26 * s) * .8, s) end
    elseif kind == "bell" then put(G.bell, f.x, f.y - (1 - min(1, p * 5)) * 30, 2, sin(p * 26) * .32 * (1 - p))
    elseif kind == "ring3" or kind == "ring2" or kind == "ring4" then
      local q = f.n * (.25 + .75 * (1 - (1 - p) ^ 2))
      for k = 1, 18 do
        local a = k * pi / 9 + (kind == "ring3" and p or 0)
        local x, y = f.x + cos(a) * q, f.y + sin(a) * q * .6
        if kind == "ring3" then put(G.spark, x, y - 10, p < .7 and 2 or 1) elseif kind == "ring2" then put(G.clod[k % 2 + 1], x, y - sin(p * pi) * 24, 2) else put(G.splash[floor(time * 9 + k) % 2 + 1], x, y, 2, 0, k % 2 == 0, true) end
      end
    elseif kind == "dig" then                         -- 흙덩이가 포물선으로
      local x, y = body(f.to)
      for k = 1, f.n do
        local q = p * 1.5 - (k % 4) * .12
        if q > 0 and q < 1 then put(G.clod[(f.small or k % 3 ~= 0) and 1 or 2], f.x + (x - f.x) * q + cos(k * 2.3) * 22 * q, f.y + (y - f.y) * q + sin(k * 2.3) * 20 * q - sin(q * pi) * (26 + k % 3 * 14), 2, k) end
      end
    elseif kind == "clods" then
      for k = 1, f.n do local a, q = k * 2.4, (f.a or 46) * (.3 + .7 * ((k * 7) % 10) / 10) * p; put(G.clod[f.big and k % 2 + 1 or 1], f.x + cos(a) * q, f.y + sin(a) * q * .6 - sin(p * pi) * 40 + p * 24, 2, k) end
    elseif kind == "bury" then for k = 1, 8 do put(G.clod[k % 2 + 1], f.x + cos(k * .8) * 50 * (1 - p), f.y + sin(k * .8) * 26 * (1 - p) - sin(p * pi) * 46, 2, k) end
    elseif kind == "pour" then                        -- 물을 끼얹는다: 방울 줄기
      local x, y = body(f.to)
      for k = 1, f.n do
        local q = p * 1.5 - k / f.n * .5
        if q > 0 and q < 1 then put((f.small or k % 2 == 0) and G.drop or G.drop2, f.x + (x - f.x) * q, f.y + (y - f.y) * q + sin(k * 2.1) * (6 + q * 16) - sin(q * pi) * 30, 2, atan2(y - f.y, x - f.x) + pi / 2) end
      end
    elseif kind == "splash" then put(G.splash[p < .5 and 1 or 2], f.x, f.y + 6, f.small and 2 or 4, 0, false, true)
    elseif kind == "fall" then                        -- 물벼락: 하늘에서 물기둥
      local a, n = G.fall, 7
      local top, bottom = p > .6 and (p - .6) / .4 or 0, min(1, p * 4)
      for k = 1, n do local q = k / n; if q > top and q <= bottom then put(a, f.x + (floor(time * 20 + k) % 2) * 2, f.y - (1 - q) * 300, s * 1, 0, k % 2 == 0, true) end end
      if p > .22 then put(G.splash[floor(time * 12) % 2 + 1], f.x, f.y + 10, s * 2, 0, false, true) end
    elseif kind == "jar" then
      local tip = min(1, p * 2.6) * 2.1 * f.a
      put(G.jar, f.x, f.y, 2, tip)
      if p > .25 then for k = 1, 9 do local q = (p * 3 + k / 9) % 1; put(k % 2 == 0 and G.drop or G.drop2, f.x + f.a * (26 + q * 34) + (k % 3 - 1) * 9, f.y + 6 + q * q * 150, 2) end end
    elseif kind == "whale" then                       -- 물결을 탄 고래가 한 줄로
      local c, n = cos(f.a), sin(f.a)
      local d = 20 + 330 * p
      for k = 1, 8 do local q = d - k * 26; if q > 0 then put(G.splash[(k + floor(time * 10)) % 2 + 1], f.x + c * q, f.y + n * q + 34, k > 5 and 1 or 2, 0, k % 2 == 0, true) end end
      lg.setColor(1, 1, 1); local w = G.whale; lg.draw(w.img, f.x + c * d, f.y + n * d - sin(p * pi * 2) * 12, c < 0 and f.a + pi or f.a, c < 0 and -s or s, s, w.w / 2, w.h / 2)
    elseif kind == "sword" then                       -- 불칼: 상대 쪽으로 반원을 그으며, 지나간 자리에 불꽃
      local x, y = hub(g, f.to)
      local wide, r = f.big and 2.1 or 1.5, (f.big and 86 or 62) * s / 2
      local now = f.a + f.n * wide * (min(1, p * 1.3) - .5)
      for k = 1, f.big and 7 or 4 do
        local a = now - f.n * k * .2
        if (a - (f.a - f.n * wide / 2)) * f.n > 0 then fire(f.big and 3 or 2, x + cos(a) * (r + 26 * s / 2), y + sin(a) * (r + 26 * s / 2) * .85, s, k) end
      end
      lg.setColor(1, 1, 1); lg.draw(G.sword.img, x + cos(now) * r, y + sin(now) * r * .85, now, s * (f.big and 1.5 or 1), s * (f.big and 1.5 or 1), 12, G.sword.h / 2)
    end
  end
  lg.setColor(1, 1, 1)
end
-- 체력 막대 아래 가는 막대: 뱀의 열, 말의 달린 힘(차오르는 만큼 세다), 원숭이의 금 갑옷(금색), 개의 다음 흙벽(흙색), 소의 바위 갑옷(돌색, 남은 시간)
function X.gauge(g, x, y, w)
  local v, c
  if g.animal == 5 then v = (g.sun or 0) > 0 and 1 or g.heat or 0
  elseif g.animal == 6 then v = max(0, min(1, (g.runT - R.CHARGE_FROM) / (R.CHARGE_FULL - R.CHARGE_FROM)))
  elseif g.animal == 8 then v, c = (g.iron or 0) / R.IRON_MAX[1], GOLD.g
  elseif g.rock then v, c = g.rockT / R.ROCK_TIME, STONE.l
  elseif g.animal == 10 then v, c = (g.wall or 0) > 0 and 1 or (g.wallT or 0) / R.WALL_TIME[1], DIRT.l end
  if not v or v < .03 or g.down > 0 then return end
  lg.setColor(INK); lg.rectangle("fill", x, y, w, 12)
  lg.setColor(c or v >= .98 and FIRE.y or FIRE.o); lg.rectangle("fill", x + 3, y + 3, floor((w - 6) * v / 2) * 2, 6)
end
return X
