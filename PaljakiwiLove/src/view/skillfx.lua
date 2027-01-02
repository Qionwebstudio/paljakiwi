-- 오행별 공격 개성의 모습(2027-01-01, 규칙은 src/game/style.lua): 호랑이 발톱 · 토끼 활과 꽃밭 · 뱀 불길 · 말 불칼·불 회오리 · 개 돌방패와 바위 방패 · 원숭이 금구슬·방망이·금종 · 돼지 고드름·항아리·고래.
-- 몸 그림은 그대로 두고 때릴 때만 나타난다. 반투명 없이 픽셀 그림(코드로 만든 글리프)과 단색 도형만 쓴다. 대장은 한 칸 2px, 부하는 작은 글리프.
local R = require("src.game.rules")
local lg = love.graphics
local floor, min, max, sin, cos, sqrt, pi, atan2 = math.floor, math.min, math.max, math.sin, math.cos, math.sqrt, math.pi, math.atan2
local Mo = require("src.view.motion")
local Hit = require("src.view.strikefx")             -- 몸으로 부딪친 자리의 하얀 별(Hit.bump)
local VF = require("src.view.vfx")                    -- 내려받은 이펙트 시트(docs/EFFECTS.md에 어디에 쓰는지)
local X = {}
local INK = { .09, .08, .12 }
local GREEN, LIGHT, DEEP = { .36, .78, .43 }, { .82, 1, .72 }, { .1, .26, .17 }
local FIRE = { k = { .44, .1, .1 }, r = { .91, .3, .2 }, o = { 1, .58, .2 }, y = { 1, .86, .36 }, w = { 1, .98, .82 } }
local GOLD = { k = INK, d = { .62, .42, .14 }, g = { .93, .7, .24 }, y = { 1, .87, .42 }, w = { 1, .99, .84 } }
local DIRT = { k = INK, d = { .36, .29, .24 }, b = { .55, .46, .38 }, l = { .72, .64, .54 }, w = { .88, .83, .74 }, g = { .5, .6, .4 } }
local STONE = { k = INK, d = { .34, .33, .34 }, b = { .52, .51, .5 }, l = { .71, .7, .67 }, w = { .9, .89, .85 } }
local GLOW = { k = INK, d = STONE.d, b = STONE.b, l = STONE.l, w = STONE.w, a = { 1, .72, .24 } }      -- 빛이 새어 나오는 바위(양·개 영수)
local SKY = { k = { 0, .03, .07 }, d = { 0, .6, .85 }, b = { .02, .78, .96 }, l = { .1, .94, 1 }, w = { .85, 1, 1 } }      -- 돼지 왕의 우물물(그림에서 잰 하늘색)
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
  VF.load()
  X.init2(Art); X.init3(Art); X.initMore(Art)
  pv = kit.pv
  G.flame = {}
  for s, q in ipairs({ { 7, 9 }, { 11, 15 }, { 15, 21 }, { 21, 29 } }) do G.flame[s] = {}; for f = 1, 3 do G.flame[s][f] = flame(q[1], q[2], f * 2.1, Art) end end
  local wood = { k = INK, b = { .55, .34, .2 }, l = { .78, .54, .32 }, g = GREEN, d = { .2, .5, .3 }, p = { 1, .7, .8 }, w = { 1, .97, .94 }, y = { 1, .84, .36 } }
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
  -- 개의 돌방패(2027-01-02 사용자 요청: 늘 서 있던 벽돌 담 대신): 둥근 회색 돌방패에 호박빛 발자국. 작은 것 = 돌방패, 큰 것 = 영수의 바위 방패. crack 0~2 = 깨질수록 금이 는다
  local function shield(w, h, crack)
    return shape(w, h, function(x, y)
      local dx, dy = (x - w / 2 - .5) / (w / 2 - 1), (y - h / 2 - .5) / (h / 2 - 1)
      local r = sqrt(dx * dx + dy * dy)
      if r > 1 then return end
      local v = dx * .8 + dy                           -- 왼쪽 위가 밝다
      if r > .8 then return v < -.7 and "w" or v < .25 and "l" or "d" end
      if r > .72 then return "d" end                   -- 테두리 안쪽 홈
      if crack > 0 and math.abs(dx - .12 - math.abs((dy * 3.2) % 2 - 1) * .3) < .05 and dy < .55 then return "k" end
      if crack > 1 and math.abs(dy + .1 - math.abs((dx * 3.4) % 2 - 1) * .3) < .05 then return "k" end
      if (dx / .3) ^ 2 + ((dy - .22) / .24) ^ 2 < 1 then return "a" end      -- 발바닥과 발가락 넷
      for k = -1, 1, 2 do if ((dx - k * .42) / .12) ^ 2 + ((dy + .08) / .15) ^ 2 < 1 or ((dx - k * .15) / .12) ^ 2 + ((dy + .32) / .16) ^ 2 < 1 then return "a" end end
      return v < -.35 and "l" or "b"
    end, GLOW, Art)
  end
  G.shield = { { shield(24, 26, 0), shield(24, 26, 1), shield(24, 26, 2) }, { shield(36, 39, 0), shield(36, 39, 1), shield(36, 39, 2) } }
  G.chip = { Art.glyph({ ".kkk.", "klbbk", "kbbdk", "kbddk", ".kkk." }, STONE), Art.glyph({ "..kkkk..", ".klbbbk.", "klbbbddk", "kbbbdbdk", "kbdbbddk", ".kddddk.", "..kkkk.." }, STONE) }      -- 깨진 방패 조각
  G.clod = { Art.glyph({ ".kkk.", "klbbk", "kbbdk", "kbddk", ".kkk." }, DIRT), Art.glyph({ "..kkkk..", ".klbbbk.", "klbbbddk", "kbbbdbdk", "kbdbbddk", ".kddddk.", "..kkkk.." }, DIRT) }
  G.mound = shape(30, 11, function(x, y) local d = math.abs(x - 15.5) / 14; if d > 1 then return end; local top = 10 - sqrt(1 - d * d) * (7 + sin(x * 1.3) * 1.2); return y > top and y < 11 and (y < top + 2 and "l" or (x * 5 + y * 3) % 11 < 2 and "d" or "b") or nil end, DIRT, Art)
  G.orb = shape(15, 15, function(x, y) local dx, dy = x - 8, y - 8; local r = sqrt(dx * dx + dy * dy); if r > 6.4 or r < 3.1 then return end; local v = dx + dy; return v < -5 and "w" or v < 1 and "y" or v < 6 and "g" or "d" end, GOLD, Art)      -- 금가락지(2027-01-02에 금구슬에서 바꿈)
  G.jingle = Art.glyph({ "....kkk....", "...kg.gk...", "....kkk....", "...kyygk...", "..kywyygk..", ".kywyyyygk.", ".kyyyyyggk.", "kyyyyyyyggk", "kkkkkkkkkkk", "kyykkkkkggk", ".kyyykyggk.", "..kggkggk..", "...kkkkk..." }, GOLD)      -- 금방울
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
  local drop = { "..k..", "..k..", ".klk.", ".kbk.", "klbbk", "kwbdk", "kbbdk", ".kkk." }
  G.drop = Art.glyph(drop, WATER)
  local drop2 = { "....k....", "...klk...", "...kbk...", "..klbbk..", "..kbbbk..", ".klbbbbk.", "klwbbbdbk", "klwbbbddk", "kblbbbddk", ".kbbbddk.", "..kkkkk.." }
  G.drop2 = Art.glyph(drop2, WATER)
  local splash = { { "..k.......k..", ".klk..k..klk.", ".kbk.klk.kbk.", "..k..kbk..k..", ".....kbk.....", ".kk.klbbk.kk.", "klbkkbbbkkblk", ".kbbbbwbbbbk.", "..kkkkkkkkk.." }, { ".k..........k", "klk....k...lk", ".k....klk..k.", ".......k.....", "..k.......k..", ".klk.....klk.", "kbbbkkkkkbbbk", ".kkkbbbbbkkk.", "....kkkkk...." } }
  G.splash = { Art.glyph(splash[1], WATER), Art.glyph(splash[2], WATER) }
  G.sky = { drop = Art.glyph(drop, SKY), drop2 = Art.glyph(drop2, SKY), splash = { Art.glyph(splash[1], SKY), Art.glyph(splash[2], SKY) } }      -- 돼지 왕과 쥐 영수의 물
  G.moonDrop = Art.crisp(lg.newImage("assets/art/fx/moondrop.png", { mipmaps = true }), true); G.dropQ = { lg.newQuad(0, 0, 28, 34, 41, 34), lg.newQuad(30, 0, 11, 13, 41, 34) }      -- 쥐 영수가 들고 있는 달 물방울(tools/art/moon_drop.py)
  local bricks = brick(0, 0, 9, 6)
  G.well = shape(34, 27, function(x, y)             -- 돌우물(돼지 왕의 등에 진 것): 둥근 돌테 안에 물이 찼다
    local dx = (x - 17.5) / 15.5
    if math.abs(dx) > 1 then return end
    local rim = 5 * sqrt(1 - dx * dx)                -- 위쪽 테(타원)와 아래 둥근 밑
    if y < 7 - rim or y > 21 + rim then return end
    local r = dx * dx + ((y - 7) / 5) ^ 2
    if r < .52 then return (x + y * 2) % 9 < 2 and "W" or y < 7 and "B" or "L" end
    if r < 1 then return (x * 2 + y) % 11 == 0 and "d" or y < 7 and "l" or "w" end
    return dx > .62 and "d" or bricks(x, y)
  end, { k = INK, d = STONE.d, b = STONE.b, l = STONE.l, w = STONE.w, B = SKY.b, L = SKY.l, W = SKY.w }, Art)
  G.whale, G.whale1 = Art.get("spirits/pig"), Art.sized("spirits/pig", Art.PAL_AREA)      -- 물고래가 된 제 모습(대장, 부하)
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
  G.blade = Art.glyph({ "....kkkkk...", ".kkkwwwwwkk.", "kykdyyyyyyyk", ".kkkdddddkk.", "....kkkkk..." }, GOLD)      -- 닭 성체의 칼날 수리검
  G.star = Art.glyph({ "....k....", "...kwk...", "...kyk...", ".kkwydkk.", "kwyykyydk", ".kkydykk.", "...kyk...", "...kdk...", "....k...." }, GOLD)      -- 닭 영수의 표창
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
  local function slabs(list)                          -- 기울어 선 바위판(양 영수의 바위 동굴, 2027-01-02에 수정에서 바꿈): { 밑 x, 밑 y, 끝 x, 끝 y, 반너비 }. 끝은 뭉툭하고 가운데에 호박빛 금
    return shape(44, 44, function(x, y)
      for _, t in ipairs(list) do
        local dx, dy = t[3] - t[1], t[4] - t[2]
        local len = sqrt(dx * dx + dy * dy); dx, dy = dx / len, dy / len
        local along, side = (x - t[1]) * dx + (y - t[2]) * dy, (x - t[1]) * -dy + (y - t[2]) * dx
        local half = t[5] + .8 - (along > len - 4 and (along - len + 4) * .55 or 0) + sin(along * .7 + t[1]) * .5
        if along >= 0 and along <= len and math.abs(side) <= half then
          if math.abs(side - sin(along * .9) * 1.2) < .7 and along > len * .3 and along < len * .8 then return "a" end
          return math.abs(side) > half - .8 and side > 0 and "d" or side < -half * .62 and "w" or side < half * .1 and "l" or "b"
        end
      end
    end, GLOW, Art)
  end
  G.cageBack = slabs({ { 13, 38, 8, 8, 3.6 }, { 31, 38, 36, 6, 3.6 }, { 22, 36, 22, 3, 4 } })
  G.cage = slabs({ { 7, 42, 2, 20, 3.6 }, { 37, 42, 42, 18, 3.6 }, { 16, 43, 12, 29, 3.2 }, { 28, 43, 32, 28, 3.2 }, { 22, 43, 22, 33, 3 } })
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
  f.kind, f.t, f.life, f.x, f.y, f.to, f.big, f.n, f.a, f.small, f.gold, f.gray, f.sky = kind, 0, life, x, y, nil, nil, nil, nil, nil, nil, nil, nil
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
  colors = { INK = INK, GOLD = GOLD, DIRT = DIRT, WATER = WATER, SKY = SKY, FIRE = FIRE, STONE = STONE }, bump = function(...) Hit.bump(...) end })
X.SLAM = .33                                        -- 불칼 베기가 땅을 내려치는 때(blaze 열한 번째 장면)
-- 한 대가 들어간 순간(bite·palCast). k = 스킬 번호(0 평타, 4~6은 skillfx2.lua). 돌려주는 값: 이 동물의 모습을 여기서 그렸나
function X.hit(g, u, animal, e, k, tier)
  if not R.MOVES[animal] then return false end
  if k > 3 then if animal == 5 then u.flameE = e end; return X.more(g, u, animal, e, k) end
  local lead = u == g
  local x, y = body(e)
  local fx, fy = hub(g, u)
  local a = atan2(y - fy, x - fx)
  local left, z = x < fx, lead and 2 or 1            -- 왼쪽을 보나, 이펙트 한 칸의 크기(대장 2px, 부하 1px)
  local big = lead and (tier >= 3 or k > 0) and 3 or z      -- 발톱·칼자국: 왕·영수와 스킬은 더 크게
  local way = left and -1 or 1
  if animal == 2 and tier == 4 then                  -- 영수: 주먹 쥔 산신. 발톱 자국이 아니라 내려친 주먹의 충격(2027-01-02)
    if k > 0 then VF.play("rockhit", x, e.y + 6, left, big) end
    Hit.bump(x, y, GREEN, way, lead); local r = add("ring5", .34, x, e.y - 6); r.n = (k > 0 and 130 or 70) * (lead and 1 or .6)
    local c = add("clods", .32, x, e.y - 8); c.n, c.big = lead and (k > 0 and 12 or 6) or 3, k > 0
  elseif animal == 2 and tier == 1 then Hit.bump(x, y, GREEN, way, false)      -- 새끼: 발톱이 안 보이는 두툼한 앞발로 툭
  elseif animal == 2 then
    VF.play("clawG", x, y, left, big)
    if k > 0 then VF.play("clawG", x + 10 * z, y - 6 * z, not left, big, .08) end
    if k == 2 then VF.play("thorns", e.x, e.y + 10, left, z) end
  end
  if animal == 2 then
    for i = 1, lead and (k == 1 and 6 or 3) or 1 do local m = add("leaf", .34 + i * .05, x + (i % 3 - 1) * 16, y - i * 5); m.to = u; m.n = i end
  elseif animal == 3 then
    if k == 1 then for i = 1, 6 do local m = add("leaf", .4 + i * .05, x + cos(i) * 22, y + sin(i) * 18); m.to, m.n = u, i end end
    if tier == 1 then Hit.bump(x, y, GREEN, way, false) else VF.play("arrowhit", x, y, left, k == 1 and big or z) end      -- 새끼는 활이 없다: 뒷발차기
    if k == 3 then VF.play("heal", g.x, g.y + 4, false, z, 0, 1, true) end
    local f = add("pop", .22, x, y); f.small = not lead
  elseif animal == 5 then
    u.flameE = tier > 1 and e or nil                  -- 새끼는 불을 못 뿜고 머리로 콕 박는다(불티만 튄다)
    if tier == 1 then Hit.bump(x, y, FIRE.r, way, false); local b = add("burst", .26, x, y); b.n, b.small = 3, true end
    if k == 1 then local f = add("ball", .14, fx, fy); f.to, f.small = e, not lead end
  elseif animal == 6 then
    local charge = lead and g.charge or 0
    if tier < 3 and k == 0 or not lead then local b = add("burst", .3, x, y + e.size * .2); b.n = lead and (k > 0 and 8 or 4 + floor(charge * 5)) or 3; b.big, b.small = k > 0 or charge > .5, not lead end
    if k == 3 then                                    -- 불 회오리 셋: 가운데는 서 있고 양옆은 벌어진다
      for i = 0, lead and 2 or 0 do local f = VF.play("tornado", e.x + (i == 1 and -34 or i == 2 and 34 or 0), e.y + (i == 0 and 12 or 4), i == 1, z, i * .06); f.life = .95; f.dx, f.dy = i == 1 and -120 or i == 2 and 120 or 0, 0 end
    elseif k == 2 then                                -- 불칼 베기(2027-01-02 더 크게): 가로 베고, 엇베고, 내려쳐 몬스터 발밑의 땅을 가른다
      local f = VF.play("blaze", e.x, e.y + 2, left, z); f.on, f.hold = e, X.SLAM
      f = VF.play("fissure", e.x, e.y + 2, false, z, X.SLAM, 1, true); f.on, f.hold = e, 0
      for i = 0, lead and 2 or 0 do local b = add("burst", .36, e.x + (i == 1 and -60 or i == 2 and 60 or 0), e.y - 10); b.n, b.big, b.small, b.t = i == 0 and 12 or 6, lead, not lead, -X.SLAM - i * .03 end
      if lead then X.joltT = X.SLAM end
      local dx, dy = e.x - fx, e.y - (lead and g.y or u.y)                 -- 함께 베인 부채꼴 안의 다른 몬스터에게도 불칼 자국(규칙과 같은 120도·200)
      local d = max(1, sqrt(dx * dx + dy * dy))
      for i = 1, #g.near do
        local o = g.near[i]
        local px, py = o.x - (lead and g.x or u.x), o.y - (lead and g.y or u.y)
        local q = sqrt(px * px + py * py)
        if o ~= e and o.dead <= 0 and o.kind ~= "box" and q < 200 + o.size * .25 and px * dx / d + py * dy / d > .5 * q then VF.play("slashF", o.x, o.y - o.size * .38, left, z, .08) end
      end
    elseif k == 1 or tier == 4 then VF.play("dash", x, y, left, k == 1 and big or z)
    elseif tier == 3 then VF.play("slashF", x, y, left, big) end
  elseif animal == 10 and tier == 4 and k == 0 then    -- 영수: 바위 발톱 두 번
    VF.play("clawS", x, y, left, big); VF.play("clawS", x + 8 * z, y - 4 * z, not left, big, .09)
    local c = add("clods", .3, x, e.y - 8); c.n = lead and 6 or 3
  elseif animal == 10 and k == 0 and tier > 1 then     -- 성체: 돌 갈기로 밀치기 · 왕: 돌뼈다귀 방망이로 내려치기
    if tier == 3 then VF.play("rockhit", x, e.y + 4, left, z) end
    Hit.bump(x, y, tier == 2 and STONE.l or DIRT.l, way, tier == 3 and lead)
    if tier == 3 then local c = add("clods", .32, x, e.y - 8); c.n, c.big = lead and 7 or 3, true end
  elseif animal == 10 and tier == 2 then                -- 성체의 스킬: 세게 들이받는다(입에서 흙이 나오는 것처럼 보여 흙을 뺐다, 2027-01-02)
    Hit.bump(x, y, STONE.l, way, lead)
  elseif animal == 10 then                          -- 발로 파낸 흙이 상대에게 쏟아진다
    local f = add("dig", .3, fx, fy + 24); f.to, f.n, f.small = e, lead and (k > 0 and 12 or 5 + tier) or 4, not lead
    if k == 2 then local m = add("bury", .5, e.x, e.y); m.to = e end
  elseif animal == 8 then
    if k == 2 then local f = add("rod", .34, fx, fy); f.a, f.small, f.to = a, not lead, u
    elseif k == 3 then VF.play("thunder", g.x, g.y + 6, false, z); local f = add("bell", .5, g.x, g.y - R.heroSize(g) - 84); f.n = 1; local r = add("ring3", .5, g.x, g.y); r.n = 200
    elseif tier == 4 then local r = add("ring3", .3, x, y + 10); r.n = lead and 62 or 36                                    -- 영수: 종소리가 닿아 울려 퍼진다
    elseif k > 0 then
    elseif tier == 1 then local f = add("jingle", .32, x, y); f.small, f.n = not lead, way      -- 새끼: 꼬리 금방울로 딸랑
    elseif tier == 2 then VF.play("slashY", x, y, left, z)                                      -- 성체: 금가락지 낀 꼬리가 휙 지나간다
    else Hit.bump(x, y, GOLD.g, way, lead); local r = add("ring3", .28, x, y + 14); r.n = lead and 54 or 30 end      -- 왕: 금방망이로 쿵
    local sure = (u.count or 0) % R.SURE_EVERY == 0
    for i = 1, lead and (sure and 7 or 3) or 2 do local f = add("glint", sure and .42 or .26, x + cos(i * 2.2) * (sure and 34 or 20), y + sin(i * 2.2) * (sure and 30 or 16)); f.n = i end
  elseif animal == 11 then
    local wet = tier > 2 and k ~= 1                     -- 새끼·성체는 물 없이 몸으로 들이받기만(2027-01-02 사용자 요청)
    if wet and (tier < 4 or k > 0) then local f = add("pour", .26, fx, fy); f.to, f.n, f.small, f.sky = e, lead and 6 + tier * 2 or 4, not lead, tier == 3 end
    if wet then local s = add("splash", .28, x, e.y); s.small, s.sky = not lead, tier == 3
    else if k == 1 then VF.play("icicle", e.x, e.y + 8, left, big) end; Hit.bump(x, y, WATER.b, way, lead and tier == 2) end
    if k == 1 then
    elseif k == 2 then local f = add("well", .6, g.x, g.y - R.heroSize(g) - 74); f.a = x < fx and -1 or 1; local r = add("ring4", .55, g.x, g.y); r.n, r.t, r.sky = 210, -.12, tier == 3
    elseif k == 3 then                              -- 고래가 지나간 자리마다 얼음 기둥
      local f = add("whale", .55, fx, fy); f.a, f.small = a, not lead
      for i = 1, 5 do local d = 24 + i * 62; VF.play("icespike", fx + cos(a) * d, fy + sin(a) * d + R.heroSize(g) * .32, left, z, i * .07, 1.2) end
    end
  elseif animal == 0 then                           -- 쥐: 물방울이 톡톡
    if k == 1 then                                    -- 물방울 다섯이 휘어 날아가 한곳에서 터진다
      for i = 1, 5 do local f = add("missile", .17, fx, fy); f.to, f.n, f.small, f.t = e, i, not lead, -(i - 1) * .08 end
      VF.play("missilehit", x, y, false, z, .16)
    elseif k == 2 then local f = add("lance", .13, fx, fy); f.to, f.small = e, not lead; VF.play("lancehit", x, y, false, z, .13)
    elseif k == 3 then VF.play("wave", e.x, e.y + 14, left, z) end
    for i = 1, k == 0 and tier > 1 and not lead and 2 or 0 do      -- 새끼는 꼬리 물방울로 직접 친다(날리지 않는다)
      local f = add("dart", .12, fx, fy); f.to, f.n, f.small, f.t = e, 1, not lead, -(i - 1) * .07; f.a = i % 2 * 2 - 1
    end
    if k == 0 then local s = add("splash", tier == 4 and .24 or .18, x, y + (tier == 4 and lead and 24 or 12)); s.small, s.sky = tier < 4 or not lead, tier == 4 end      -- 영수는 달 물방울이 터진다
  elseif animal == 1 then
    if k == 1 then                                    -- 땅 울림: 둘레에 돌기둥이 물결처럼
      for i = 1, lead and 16 or 8 do local q = i * (lead and pi / 4 or pi / 4) + (i > 8 and pi / 8 or 0); local r = i > 8 and 170 or 96; local f = add("pillar", .5, g.x + cos(q) * r, g.y + sin(q) * r * .6 + 6); f.t, f.small, f.n = i > 8 and -.09 or 0, not lead, .7 end
    elseif k == 2 then
      for i = 1, 4 do local d = 16 + i * 80; VF.play("stone", fx + cos(a) * d, fy + sin(a) * d + R.heroSize(g) * .32, i % 2 == 0, z, (i - 1) * .07, 1.3) end
    else local f = add("pillar", .36, x, e.y + 8); f.small, f.n = not lead, .7 + tier * .12 end
    local c = add("clods", .3, x, e.y - 8); c.n = lead and 5 or 3
  elseif animal == 4 then
    if k == 1 then
      VF.play("rockhit", e.x, e.y + 6, left, z, .2)
      for i = 1, lead and 11 or 6 do local q = i * 2.4; local r = i == 1 and 0 or 50 + (i * 37) % 110; local f = add("drop", .34, e.x + cos(q) * r, e.y + sin(q) * r * .6); f.n, f.t, f.small = i % 2 + 1, -(i % 4) * .06, not lead end
    elseif k == 2 then local f = add("gust", .6, e.x, e.y - 10); f.small, f.to = not lead, e
    elseif k == 3 then                                 -- 벼락이 떨어지고 땅이 뒤집힌다
      VF.play("bolt", e.x, e.y + 8, left, z)
      for i = 1, lead and 26 or 12 do local r = sqrt(i / 26) * 285; local q = i * 2.4; local f = add("slab", .5, g.x + cos(q) * r, g.y + sin(q) * r * .6); f.t, f.n, f.small = -r / 285 * .16, i, not lead end
    else
      if not R.isFar(4, tier) then Hit.bump(x, y, STONE.l, way, false) end      -- 새끼: 단단한 알껍데기 머리로 콩
      if R.isFar(4, tier) then VF.play("rockhit", e.x, e.y + 6, left, lead and tier == 4 and 3 or z)      -- 떨어진 바위가 부서진다
      else local c = add("clods", .34, x, y); c.n, c.big, c.a = lead and 10 or 4, lead, lead and 92 or nil end
    end
  elseif animal == 7 then
    if k == 2 then local f = add("roll", .5, fx, fy + 8); f.a, f.small = a, not lead
    elseif k == 3 then local c = add("clods", .4, e.x, e.y); c.n, c.big = 10, true
    else
      if tier < 3 then                                 -- 새끼·성체: 복실한 이마와 말린 뿔로 들이받는다(바위판이 없다). 털이 퐁 날린다
        Hit.bump(x, y, STONE.w, way, k == 1)
        for i = 1, lead and (k == 1 and 7 or 3) or 2 do local f = add("wool", .4, x, y); f.a, f.n, f.gold = i * 2.4, k == 1 and 90 or 40, true end      -- gold: 먹색 털
        if k == 1 then local r = add("ring2", .36, x, e.y); r.n = lead and 110 or 60 end
      else VF.play("rockhit", e.x, e.y + 6, left, lead and tier == 4 and 3 or z) end      -- 왕: 바위 공이 된 몸 · 영수: 돌주먹
      local c = add("clods", .32, x, y); c.n, c.big, c.a = (k == 1 and 14 or 6), k == 1 and lead, k == 1 and 90 or nil
    end
  elseif animal == 9 then
    if k == 1 then for i = -4, 4 do local f = add("fan", .3, fx, fy); f.a, f.small, f.n, f.gold = a + i * .24, not lead, i, true end      -- 꼬리의 칼날 수리검이 부채처럼
    elseif k == 2 then VF.play("comboY", e.x, e.y + 2, left, big)      -- 두 칼날 날개로 잇달아 벤다(마지막 땅 고리는 몬스터 발밑)
    elseif k == 3 then
      VF.play("smite", e.x, e.y + 8, left, z)          -- 새벽빛이 기둥으로 내려꽂힌다
      local f = add("dawn", .7, g.x, g.y); f.small = not lead
      local r = add("ring3", .5, g.x, g.y); r.n = 210; local q = add("ring3", .5, g.x, g.y); q.n, q.t = 210, -.14
    else
      local far = R.isFar(9, tier)                    -- 성체는 칼날 수리검, 영수는 표창, 왕은 날개 칼, 새끼는 콕콕 쪼기만
      if tier == 3 then VF.play("slashY", x, y, left, big); VF.play("slashY", x + 6 * z, y + 4 * z, not left, big, .09) end
      for i = 1, lead and R.PECK or 2 do
        if far and not (lead and i == 1) then local f = add("dart", .1, fx, fy + (i - 2) * 12); f.to, f.n, f.small, f.t, f.a = e, tier == 4 and 3 or 2, not lead, -(i - 1) * .08, i - 2 end
        local s = add("glint", .22, x + (i - 2) * 16, y + (i % 2) * 18 - 8); s.n, s.t = 1, -(i - 1) * .08 - .05
      end
    end
  end
  return true
end
function X.orb(x, y, e, i) local f = add("orb", .15, x, y - 30); f.to, f.t = e, -(i - 1) * .11 end
-- 개의 돌방패가 막고·깨지고·터질 때, 원숭이가 단단해질 때. 방패는 그 순간에만 나타난다(2027-01-02 사용자 결정): 공격을 막을 때, 방패를 드는 스킬을 쓸 때.
-- n: 1 돌방패 · 2 바위 방패. 저절로 다시 생길 때(n 없음)는 아무것도 안 보이고, 체력 막대 밑 가는 막대가 차는 것으로만 안다
local function raise(life, big, crack) X.shT, X.shLife, X.shBig, X.shCrack = 0, life, big, crack end
function X.guard(g, kind, n)
  if kind == "iron" then for i = 1, 5 do local f = add("glint", .4, g.x + cos(i * 1.26) * 44, g.y - 50 + sin(i * 1.26) * 44); f.n = i end
  elseif kind == "wallUp" then if n then raise(n == 2 and .8 or .55, n == 2, nil) end
  elseif kind == "block" then
    local big = n == 2
    local left = big and max(0, g.door or 0) / (g.doorMax or 1) or 0
    raise(big and .34 or .26, big, big and (left > .66 and 1 or left > .33 and 2 or 3) or 2)
    local f = add("clods", .42, g.x + (X.side or 1) * R.heroSize(g) * .5, g.y - R.heroSize(g) * .3); f.n, f.big, f.gray = big and 4 or 9, not big, true
    if not big then f.t = -.2 end                      -- 금이 간 뒤에 흩어진다
  else local f = add("clods", .6, g.x, g.y - 40); f.n, f.big, f.a, f.gray = 26, true, 190, true; local r = add("ring2", .4, g.x, g.y); r.n = 190; raise(.16, true, 3) end
end
function X.vineShot(g, u, e) local x, y = hub(g, u); local f = add("shot", .14, x, y); f.to = e; local q = add("bind", .8, 0, 0); q.to = e end
function X.leap(x, y, e) local f = add("ball", .2, x, y - 30); f.to, f.n = e, 1 end
function X.ring(x, y, r) VF.play("firering", x, y + 4, false, r > 110 and 2 or 1, 0, 1, true) end

function X.count() return #list + #VF.list end            -- 지금 그리고 있는 이펙트 수(--shot이 스킬이 끝나는 때를 잰다)
function X.clear() VF.clear(); while #list > 0 do free[#free + 1] = table.remove(list) end end      -- 그리던 것을 모두 거둔다
function X.update(g, dt)
  time = time + dt; VF.update(dt)
  if X.joltT then X.joltT = X.joltT - dt; if X.joltT <= 0 then X.joltT, X.jolt = nil, 9 end end      -- 땅을 내려친 순간 화면이 흔들린다(view.lua가 읽는다)
  if X.shT then X.shT = X.shT + dt; if X.shT >= X.shLife then X.shT = nil end end
  local e = g and g.target                                 -- 방패는 싸우는 상대 쪽에 든다(첫 화면에서는 아직 g가 없다)
  if e and e.dead <= 0 and e.dir == g.island then X.side = e.x < g.x and -1 or 1 end
  for i = #list, 1, -1 do local f = list[i]; f.t = f.t + dt; if f.t >= f.life then free[#free + 1] = table.remove(list, i) end end
end

-- 땅에 깔리는 것(캐릭터보다 먼저): 말의 불길, 토끼의 꽃밭
function X.ground(g, lift)
  X.armor(g, g.y - lift, -1)
  lg.push(); lg.translate(0, -lift); VF.draw(true); lg.pop()
  for i = 1, #list do local f = list[i]; if f.kind == "dawn" then local p = f.t / f.life; put(G.sun, g.x, g.y - lift - R.heroSize(g) * (.2 + .34 * min(1, p * 3)), p > .85 and 3 or 4, 0, false, true) end end      -- 새벽 울음: 등 뒤로 떠오르는 해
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

-- 뱀의 불길: 입에서 상대까지 끊기지 않는 불꽃. 달궈질수록 굵고 많다
local function stream(g, u)
  local e = u.flameE
  if not e or (u.flameT or 0) <= .15 or e.dead > 0 or e.dir ~= g.island or g.moving or g.down > 0 then return end      -- 걷기 시작하면 소환 뱀의 불길도 바로 꺼진다
  local lead = u == g
  local x0, y0 = hub(g, u)
  local x1, y1 = body(e)
  local mouth = lead and Mo.mouth(g, R.heroTier(g))      -- 입을 벌린 장면의 입 자리에서(motion.lua)
  local way = lead and (g.face > 0 and 1 or -1) or x1 < x0 and -1 or 1
  if mouth then x0, y0 = g.x + way * mouth[1] * 2, g.y - mouth[2] * 2 else x0 = x0 + way * 12 end
  local dy, d = y1 - y0, (x1 - x0) * way              -- d: 입에서 앞으로 얼마나 떨어져 있나(음수 = 입보다 안쪽)
  if d * d + dy * dy > 420 * 420 then return end
  -- 바짝 붙은 몬스터(2027-01-02 사용자 지적): 입보다 안쪽에 있으면 불길이 제 몸 쪽으로 꺾였다. 불길은 늘 바라보는 쪽 앞으로 나가게 하고(많아야 위아래 60도쯤),
  -- 빗나가 보이지 않게 몬스터 몸에 불이 붙는다
  local ahead = max(d, 18 + math.abs(dy) * .55)
  local burn = ahead - d > 8 or d < 60
  dy = dy * max(.6, min(1, (d + 100) / 100))          -- 몸 밑으로 들어올수록 고개를 덜 꺾는다
  local heat, sun = u.heat or 0, (u.sun or 0) > 0
  local long = sqrt(ahead * ahead + dy * dy)
  -- 불줄기 그림 한 장을 상대까지 닿게 늘인다. 등급이 오르고 달궈질수록 굵다. 태양 숨결 동안은 하얗게 달아오른 곧은 불
  local wide = lead and .9 + R.heroTier(g) * .2 + heat * .5 or .7 + heat * .3
  long = max(burn and (lead and .9 or .6) or lead and 1.2 or .7, min(lead and 2.6 or 2.2, (long + 26) / (sun and 126 or 104)))
  if burn then wide = wide * .8 end
  lg.setColor(1, 1, 1); VF.loop(sun and "thrower" or "breath", time, x0, y0, atan2(dy, ahead * way), long, way < 0 and -wide or wide)
  if burn then
    local n = e.size > 110 and 5 or 3
    for i = 1, n do fire(lead and (i % 2 == 0 and 3 or 2) or 1, e.x + (i - (n + 1) / 2) * e.size * .62 / n, e.y - e.size * (i % 2 == 0 and .12 or .02), lead and 2 or 1, i * 1.7, true) end
  end
end
function X.shot(a, g)                               -- 날아가는 새순 화살 · 하늘에서 떨어지는 용의 바위 · 쥐 영수의 달 물방울. 돌려주는 값: 여기서 그렸나
  local e = a.e
  if a.animal == 0 and g.tgrade[a.slot] == 4 then
    local big, flip = a.slot == 1, e.x > a.x
    lg.setColor(1, 1, 1); lg.draw(G.moonDrop, G.dropQ[big and 1 or 2], floor(a.x + .5), floor(a.y + .5), 0, flip and -1 or 1, 1, big and 14 or 5.5, big and 17 or 6.5)
    return true
  end
  if a.animal ~= 3 and a.animal ~= 4 then return end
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
    return true
  end
  lg.setColor(1, 1, 1)
  VF.loop("arrow", time, a.x, a.y, atan2(e.y - e.size * .35 - a.y, e.x - a.x), a.slot == 1 and 2 or 1)
  return true
end

-- 개의 방패: 상대 쪽으로 쑥 내밀었다가 사라진다. 막은 것이면 부르르 떨고 금이 간다
local function guardShield(g)
  local t = X.shT
  if not t or g.down > 0 then return end
  local side, size = X.side or 1, R.heroSize(g)
  local hit = X.shCrack ~= nil
  local out = min(1, t / .07) * 12 - 12                -- 몸에서 앞으로
  local shake = hit and t < .16 and floor(t * 50) % 2 * 4 - 2 or 0
  local a = G.shield[X.shBig and 2 or 1][hit and t > .07 and X.shCrack or 1]
  if not hit and X.shLife - t < .15 and floor(t * 30) % 2 == 0 then return end      -- 깜빡이며 사라진다
  put(a, g.x + side * (size * .5 + out) + shake, g.y - size * .32, 2, 0, side < 0)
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
  guardShield(g)
  X.armor(g, g.y, 1)
  X.lasting(g); X.bombs(g); VF.draw(false)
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
    if e.cage and e.dead <= 0 then put(G.cage, e.x, e.y + 16, e.size > 110 and 4 or 2, 0, false, true) end      -- 바위 동굴에 갇힘
    if e.bubble and e.dead <= 0 then local x, y = body(e); put(G.bubble[e.size > 150 and 3 or e.size > 84 and 2 or 1], x, y - 4 + sin(time * 4) * 4, 2 + (e.size > 84 and 1 or 0)) end      -- 물방울 안
    if e.root and e.dead <= 0 then put(G.mound, e.x, e.y + 10, 2, 0, false, true) end      -- 파묻힌 발
  end
  for i = 1, #list do
    local f = list[i]
    local p, s, kind = f.t / f.life, f.small and 1 or 2, f.kind
    if kind == "leaf" then                        -- 되찾은 체력: 잎이 상대에게서 나에게로
      local x, y = hub(g, f.to)
      put(G.leaf, f.x + (x - f.x) * p * p, f.y + (y - f.y) * p * p - sin(p * pi) * (24 + f.n * 5), 2, floor(f.t * 14 + f.n) * pi / 2)
    elseif kind == "pop" then
      for k = 1, 5 do local a = k * 1.26 + .3; put(G.leaf, f.x + cos(a) * (10 + p * 42) * s / 2, f.y + sin(a) * (10 + p * 35) * s / 2, 2, k * pi / 2) end
    elseif kind == "ball" or kind == "shot" then
      local x, y = body(f.to)
      local qx, qy = f.x + (x - f.x) * p, f.y + (y - f.y) * p - (f.n and sin(p * pi) * 40 or 0)
      lg.setColor(1, 1, 1)
      VF.loop(kind == "ball" and "fireball" or "arrow", time, qx, qy, atan2(y - f.y, x - f.x), (f.small or f.n) and 1 or 2, (x < f.x and -1 or 1) * ((f.small or f.n) and 1 or 2))
    elseif kind == "bind" then local x, y = body(f.to); if f.t > .12 and f.to.dead <= 0 then put(G.vine, x, y + 14, 2) end
    elseif f.t < 0 then                               -- 아직 차례가 아니다
    elseif kind == "burst" then
      for k = 1, f.n do
        local a, q = k * 2 * pi / f.n + .5, (12 + p * (f.big and 80 or 50)) * s / 2
        fire((p < .5 and 3 or p < .8 and 2 or 1) - (f.big and 0 or 1), f.x + cos(a) * q, f.y + sin(a) * q * .6 - p * 12, s, k)
      end
    elseif kind == "ring" then
      for k = 1, 16 do local a, q = k * pi / 8, f.n * (.3 + .7 * (1 - (1 - p) ^ 2)); fire(p < .6 and 3 or p < .85 and 2 or 1, f.x + cos(a) * q, f.y + sin(a) * q * .6, 2, k, true) end
    elseif X.draw2[kind] then X.draw2[kind](f, p)
    elseif kind == "missile" or kind == "lance" then    -- 쥐: 휘어 날아가는 물방울 혜성 · 곧게 꽂히는 얼음 창
      local x, y = body(f.to)
      local a, d = atan2(y - f.y, x - f.x), sqrt((x - f.x) ^ 2 + (y - f.y) ^ 2)
      local bend = kind == "missile" and ((f.n % 2 == 0 and 1 or -1) * (26 + f.n * 9)) or 0
      local off, turn = sin(p * pi) * bend, kind == "missile" and math.atan(cos(p * pi) * pi * bend / max(60, d)) or 0
      lg.setColor(1, 1, 1); VF.loop(kind, time, f.x + (x - f.x) * p - sin(a) * off, f.y + (y - f.y) * p + cos(a) * off, a + turn, s, (x < f.x and -1 or 1) * s)
    elseif kind == "dart" then                        -- 날아가 꽂히는 것: 물방울(1) · 칼날 수리검(2) · 표창(3)
      local x, y = body(f.to)
      y = y + (f.a or 0) * 9
      local art = f.n == 1 and (f.small and G.drop or G.drop2) or f.n == 3 and G.star or G.blade
      put(art, f.x + (x - f.x) * p, f.y + (y - f.y) * p - (f.n == 1 and sin(p * pi) * 14 or 0), 2, atan2(y - f.y, x - f.x) + (f.n == 1 and pi / 2 or 0))
    elseif kind == "fan" then
      local d = 24 + 216 * (1 - (1 - p) ^ 2) * (f.small and .8 or 1)
      put(f.gold and G.blade or f.small and G.feather2 or G.feather, f.x + cos(f.a) * d, f.y + sin(f.a) * d, 2, f.a)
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
    elseif kind == "orb" then local x, y = body(f.to); put(G.orb, f.x + (x - f.x) * p, f.y + (y - f.y) * p - sin(p * pi) * 34, 2, p * 9)
    elseif kind == "glint" then if p > f.n * .05 then put(G.spark, f.x, f.y - p * 10, p > .75 and 1 or 2, 0) end
    elseif kind == "jingle" then                       -- 새끼 원숭이: 꼬리 금방울이 내려와 딸랑거린다
      put(G.jingle, f.x - f.n * (1 - min(1, p * 4)) * 26, f.y - (1 - min(1, p * 4)) * 34, s, sin(p * 22) * .5 * (1 - p))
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
    elseif kind == "ring3" or kind == "ring2" or kind == "ring4" or kind == "ring5" then      -- 5: 잎이 둥글게 날린다
      local q = f.n * (.25 + .75 * (1 - (1 - p) ^ 2))
      for k = 1, 18 do
        local a = k * pi / 9 + (kind == "ring3" and p or 0)
        local x, y = f.x + cos(a) * q, f.y + sin(a) * q * .6
        if kind == "ring5" then put(G.leaf, x, y - sin(p * pi) * 26, 2, floor(p * 8 + k) * pi / 2)
        elseif kind == "ring3" then put(G.spark, x, y - 10, p < .7 and 2 or 1) elseif kind == "ring2" then put(G.clod[k % 2 + 1], x, y - sin(p * pi) * 24, 2) else put((f.sky and G.sky or G).splash[floor(time * 9 + k) % 2 + 1], x, y, 2, 0, k % 2 == 0, true) end
      end
    elseif kind == "dig" then                         -- 흙덩이가 포물선으로
      local x, y = body(f.to)
      for k = 1, f.n do
        local q = p * 1.5 - (k % 4) * .12
        if q > 0 and q < 1 then put(G.clod[(f.small or k % 3 ~= 0) and 1 or 2], f.x + (x - f.x) * q + cos(k * 2.3) * 22 * q, f.y + (y - f.y) * q + sin(k * 2.3) * 20 * q - sin(q * pi) * (26 + k % 3 * 14), 2, k) end
      end
    elseif kind == "clods" and f.t < 0 then
    elseif kind == "clods" then
      for k = 1, f.n do local a, q = k * 2.4, (f.a or 46) * (.3 + .7 * ((k * 7) % 10) / 10) * p; put((f.gray and G.chip or G.clod)[f.big and k % 2 + 1 or 1], f.x + cos(a) * q, f.y + sin(a) * q * .6 - sin(p * pi) * 40 + p * 24, 2, k) end
    elseif kind == "bury" then for k = 1, 8 do put(G.clod[k % 2 + 1], f.x + cos(k * .8) * 50 * (1 - p), f.y + sin(k * .8) * 26 * (1 - p) - sin(p * pi) * 46, 2, k) end
    elseif kind == "pour" then                        -- 물을 끼얹는다: 방울 줄기
      local x, y = body(f.to)
      for k = 1, f.n do
        local q = p * 1.5 - k / f.n * .5
        if q > 0 and q < 1 then local w = f.sky and G.sky or G; put((f.small or k % 2 == 0) and w.drop or w.drop2, f.x + (x - f.x) * q, f.y + (y - f.y) * q + sin(k * 2.1) * (6 + q * 16) - sin(q * pi) * 30, 2, atan2(y - f.y, x - f.x) + pi / 2) end
      end
    elseif kind == "splash" then put((f.sky and G.sky or G).splash[p < .5 and 1 or 2], f.x, f.y + 6, f.small and 2.5 or 5, 0, false, true)
    elseif kind == "well" then
      local tip = min(1, p * 2.6) * 2.1 * f.a
      put(G.well, f.x, f.y, 2, tip)
      if p > .25 then for k = 1, 9 do local q = (p * 3 + k / 9) % 1; put(k % 2 == 0 and G.sky.drop or G.sky.drop2, f.x + f.a * (26 + q * 34) + (k % 3 - 1) * 9, f.y + 6 + q * q * 150, 2) end end
    elseif kind == "whale" then                       -- 물결을 탄 고래가 한 줄로
      local c, n = cos(f.a), sin(f.a)
      local d = 20 + 330 * p
      for k = 1, 8 do local q = d - k * 26; if q > 0 then put(G.splash[(k + floor(time * 10)) % 2 + 1], f.x + c * q, f.y + n * q + 34, k > 5 and 1 or 2, 0, k % 2 == 0, true) end end
      lg.setColor(1, 1, 1); local w = f.small and G.whale1 or G.whale; if w.fine then s = s / 2 end; lg.draw(w.img, floor((f.x + c * d) / 2) * 2, floor((f.y + n * d - sin(p * pi * 2) * 12) / 2) * 2 + R.heroSize(g) * .4, 0, c < 0 and s or -s, s, w.cx, w.foot)
    end
  end
  lg.setColor(1, 1, 1)
end
-- 체력 막대 아래 가는 막대: 뱀의 열, 말의 달린 힘(차오르는 만큼 세다), 원숭이의 금 갑옷(금색), 개의 다음 돌방패(돌색. 차 있으면 한 대를 막는다)와 바위 방패(호박색, 남은 힘), 소의 바위 갑옷(돌색, 남은 시간)
function X.gauge(g, x, y, w)
  local v, c
  if g.animal == 5 then v = (g.sun or 0) > 0 and 1 or g.heat or 0
  elseif g.animal == 6 then v = max(0, min(1, (g.runT - R.CHARGE_FROM) / (R.CHARGE_FULL - R.CHARGE_FROM)))
  elseif g.animal == 8 then v, c = (g.iron or 0) / R.IRON_MAX[1], GOLD.g
  elseif g.rock then v, c = g.rockT / R.ROCK_TIME, STONE.l
  elseif g.animal == 10 and (g.door or 0) > 0 then v, c = g.door / g.doorMax, GLOW.a
  elseif g.animal == 10 then v, c = (g.wall or 0) > 0 and 1 or (g.wallT or 0) / R.WALL_TIME[1], STONE.l end
  if not v or v < .03 or g.down > 0 then return end
  lg.setColor(INK); lg.rectangle("fill", x, y, w, 12)
  lg.setColor(c or v >= .98 and FIRE.y or FIRE.o); lg.rectangle("fill", x + 3, y + 3, floor((w - 6) * v / 2) * 2, 6)
end
return X
