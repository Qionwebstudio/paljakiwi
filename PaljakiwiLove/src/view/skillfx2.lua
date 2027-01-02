-- 왕·영수만의 스킬 모습(2027-01-01, 규칙은 src/game/style2.lua). skillfx.lua의 도구를 받아 쓴다.
-- 날아가거나 떨어지는 것은 규칙의 g.bombs를 그대로 따라 그리고, 터지면 boom 이벤트로 부서진다. 반투명 없이 픽셀 그림과 단색만.
local R = require("src.game.rules")
local lg = love.graphics
local floor, min, max, sin, cos, sqrt, pi, atan2, abs = math.floor, math.min, math.max, math.sin, math.cos, math.sqrt, math.pi, math.atan2, math.abs
return function(X, T)
  local VF = require("src.view.vfx")
  local G, put, add, fire, hub, body, shape = T.G, T.put, T.add, T.fire, T.hub, T.body, T.shape
  local C, Art = T.colors, nil
  local INK = C.INK
  local WOOD = { k = INK, b = { .55, .34, .2 }, l = { .78, .54, .32 }, g = { .36, .78, .43 }, d = { .2, .5, .3 }, w = { 1, .97, .94 }, p = { 1, .7, .8 }, y = { 1, .9, .5 }, o = { 1, .55, .2 }, r = { .82, .36, .14 } }
  local WOOL = { k = INK, w = { 1, .98, .94 }, l = { .88, .85, .82 }, d = { .66, .63, .64 } }

  function X.initMore(kit)
    Art = kit
    G.bamboo = shape(11, 42, function(x, y)           -- 대나무: 마디 넷, 끝은 비스듬히 잘림
      if x < 3 or x > 9 or y < 2 + (x - 3) * 1.2 then return end
      if y % 10 == 0 then return "d" end
      if y % 10 == 1 then return "w" end
      return x < 5 and "w" or x < 8 and "g" or "d"
    end, WOOD, Art)
    G.moon = shape(37, 37, function(x, y)
      local dx, dy = x - 19, y - 19
      if dx * dx + dy * dy > 290 then return end
      for _, c in ipairs({ { -6, -4, 9 }, { 5, 5, 14 }, { -3, 9, 5 }, { 8, -7, 6 } }) do if (dx - c[1]) ^ 2 + (dy - c[2]) ^ 2 < c[3] then return "l" end end
      return dx + dy < -12 and "w" or "y"
    end, { k = INK, w = { 1, 1, .9 }, y = { 1, .93, .62 }, l = { .88, .78, .46 } }, Art)
    local WING = { k = INK, y = { 1, .88, .3 }, w = { 1, .98, .8 }, g = { .5, .82, .36 } }
    G.bug = { Art.glyph({ ".kkk...kkk.", "kyyyk.kyyyk", "kywyykyywyk", "kyyyykyyyyk", ".kkyykyykk.", ".kggkkkggk.", "kgggk.kgggk", "kggk...kggk", ".kk.....kk." }, WING),      -- 나비: 펼침 · 접음(봄나비 토끼)
      Art.glyph({ ".kk.kk.", "kyykyyk", "kwykywk", "kyykyyk", ".kykyk.", ".kgkgk.", ".kgkgk.", "..k.k.." }, WING) }
    G.seed = Art.glyph({ "..k.k.k..", ".kwkwkwk.", "kwwwwwwwk", ".kwwwwwk.", "kwwwwwwwk", ".kkkwkkk.", "...kwk...", "...kdk...", "...kdk...", "....k...." }, WOOD)
    G.mountain = shape(64, 50, function(x, y)         -- 산: 봉우리 셋에 눈, 아래는 바위
      local top = min(3 + abs(x - 33) * 1.15, 17 + abs(x - 14) * 1.3, 14 + abs(x - 51) * 1.3) + sin(x * 1.9) * 1.2
      if y < top or y > 48 - abs(sin(x * .5)) * 3 then return end
      if y < top + 7 + sin(x * 1.3) * 2.5 and top < 26 then return "w" end
      local v = (x * 7 + y * 11) % 17
      return v < 2 and "d" or (x < 33 and x > 20 or x < 14 or x > 42 and x < 51) and "l" or v < 9 and "b" or "d"
    end, C.STONE, Art)
    G.wheel = shape(23, 23, function(x, y)            -- 소용돌이 돌바퀴(양 왕의 등딱지 한 장): 둥근 돌판에 파인 소용돌이
      local dx, dy = x - 12, y - 12
      local r, a = sqrt(dx * dx + dy * dy), atan2(dy, dx)
      if r > 10.4 then return end
      if r < 8.6 and sin(a - r * .95) > .5 then return "d" end
      return dx + dy < -7 and "w" or dx + dy < 3 and "l" or "b"
    end, C.STONE, Art)
    G.zed = Art.glyph({ "kkkkkkk", "kwwwwwk", "kkkkwwk", ".kkwwk.", "kkwwkk.", "kwwkkkk", "kwwwwwk", "kkkkkkk" }, WOOL)
    G.puff = shape(19, 15, function(x, y)             -- 양털 구름
      for _, c in ipairs({ { 6, 9, 4.6 }, { 10, 6, 4.8 }, { 14, 9, 4.4 }, { 10, 10, 4 } }) do if (x - c[1]) ^ 2 + (y - c[2]) ^ 2 < c[3] ^ 2 then return y > 10 and "l" or "w" end end
    end, WOOL, Art)
    G.puffD = shape(19, 15, function(x, y)            -- 먹색 양털(새끼·성체)
      for _, c in ipairs({ { 6, 9, 4.6 }, { 10, 6, 4.8 }, { 14, 9, 4.4 }, { 10, 10, 4 } }) do if (x - c[1]) ^ 2 + (y - c[2]) ^ 2 < c[3] ^ 2 then return y > 10 and "d" or y < 5 and "w" or "l" end end
    end, { k = INK, w = { .46, .42, .47 }, l = { .33, .3, .35 }, d = { .23, .21, .26 } }, Art)
    G.cloud = shape(46, 24, function(x, y)            -- 금빛 구름(근두운)
      for _, c in ipairs({ { 11, 15, 7.5 }, { 21, 10, 8.5 }, { 33, 12, 8 }, { 39, 17, 5.5 }, { 24, 17, 6 } }) do
        local q = (x - c[1]) ^ 2 + (y - c[2]) ^ 2
        if q < c[3] ^ 2 then return q > (c[3] - 1.8) ^ 2 and y > c[2] and "g" or y < 9 and "w" or y > 17 and "g" or "y" end
      end
    end, C.GOLD, Art)
    G.bellS = Art.glyph({ "....kkk....", "....kgk....", "...kyygk...", "..kywygdk..", "..kywygdk..", "..kywygdk..", ".kyywyggdk.", ".kyyyyggdk.", "kyyyyygggdk", "kkkkkkkkkkk", "....kgk....", "....kkk...." }, C.GOLD)      -- 작은 금종
    G.egg = shape(25, 31, function(x, y)
      local dx, dy = (x - 13) / 11, (y - 17) / (y < 17 and 15 or 12.5)
      if dx * dx + dy * dy > 1 then return end
      if (dx + .35) ^ 2 + (dy + .4) ^ 2 < .05 then return "w" end
      if abs(y - 17 - ((x % 8 < 4) and x % 4 or 4 - x % 4) * 1.2) < 1 then return "d" end
      return dx + dy < -.5 and "w" or dx + dy > .6 and "g" or "y"
    end, C.GOLD, Art)
    G.bone = shape(26, 12, function(x, y)
      for _, c in ipairs({ { 4.5, 4, 3 }, { 4.5, 9, 3 }, { 22.5, 4, 3 }, { 22.5, 9, 3 } }) do if (x - c[1]) ^ 2 + (y - c[2]) ^ 2 < c[3] ^ 2 then return y > 8 and "l" or "w" end end
      if x > 4 and x < 23 and abs(y - 6.5) < 2.2 then return y > 7 and "l" or "w" end
    end, C.STONE, Art)
    local function arc(colors) return shape(13, 27, function(x, y) local r = sqrt((x + 10) ^ 2 + (y - 14) ^ 2); return r > 17 and r < 21 and abs(y - 14) < 12.5 and (r > 19.4 and "l" or "b") or nil end, colors, Art) end
    G.shout = { arc({ k = INK, b = WOOD.d, l = WOOD.g }), arc(C.DIRT) }      -- 소리 물결: 오른쪽으로 퍼진다
    G.balloon = shape(25, 27, function(x, y)
      local dx, dy = x - 13, y - 12
      if y > 22 then return abs(dx) < (y - 21) * .9 and y < 27 and "d" or nil end
      local r = sqrt(dx * dx + dy * dy)
      if r > 10.6 then return end
      if (dx + 4) ^ 2 + (dy + 4) ^ 2 < 7 then return "w" end
      return dx + dy < -5 and "l" or dx + dy > 8 and "d" or "b"
    end, C.SKY, Art)                                  -- 돼지 왕만 던진다: 우물물과 같은 하늘색
    G.cheer = Art.glyph({ "....k....", "...klk...", "..klwlk..", ".klwbwlk.", "klwbbbwlk", "kkkbbbkkk", "..kbbbk..", "..kkkkk.." }, C.WATER)
    G.scale = Art.glyph({ "..kkkk...", ".krrook..", "kroyyook.", "krowwwyyk", "kroyyook.", ".krrook..", "..kkkk..." }, C.FIRE)
    G.rat = Art.get("cubs/rat")
    for _, id in ipairs({ "monkey", "dog" }) do G[id] = Art.sized("spirits/" .. id, Art.PAL_AREA) end      -- 분신·땅굴에서 튀어나오는 몸: 지금의 제 모습(2027-01-02)
  end
  local function mini(a, x, y, right, angle)          -- 작은 동물(부하와 같은 크기). 그림은 왼쪽을 본다
    lg.setColor(1, 1, 1)
    local s = a.fine and .5 or 1
    lg.draw(a.img, floor(x / 2) * 2, floor(y / 2) * 2, angle or 0, right and -s or s, s, a.cx, a.foot)
  end
  local function grow(art, x, y, s, h)                -- 땅에서 솟는 것: 윗부분부터 h만큼
    local rows = max(1, floor(art.h * max(0, min(1, h))))
    art.cut = art.cut or lg.newQuad(0, 0, art.w, art.h, art.w, art.h)
    art.cut:setViewport(0, 0, art.w, rows)
    lg.setColor(1, 1, 1); lg.draw(art.img, art.cut, floor(x / 2) * 2, floor(y / 2) * 2 - rows * s, 0, s, s, art.w / 2, 0)
  end
  local function near(g, e, x, y, r, n, fn)           -- 규칙과 같은 차례로 둘레의 상대 n마리
    for i = 1, #g.near do
      local o = g.near[i]
      if n > 0 and o ~= e and o.dead <= 0 and o.kind ~= "box" and (o.x - x) ^ 2 + (o.y - y) ^ 2 < (r + o.size * .25) ^ 2 then n = n - 1; fn(o) end
    end
  end
  local function level(g, e, u, fx)                   -- 발밑끼리 잰 방향(규칙의 한 줄과 같게)
    return atan2(e.y - (u == g and g.y or u.y), e.x - fx)
  end
  local function shout(g, n, r)
    for w = 0, 1 do for i = 1, 8 do local f = add("shout", .42, g.x, g.y - 30); f.a, f.n, f.big, f.t = i * pi / 4, n, r, -w * .12 end end
  end
  local M = {}
  M[0] = function(g, u, e, k, x, y, fx, fy, lead)
    if k == 4 then local r = add("ring4", .5, g.x, g.y); r.n = 110; local s = add("splash", .26, x, e.y); s.small = true
    elseif k == 5 then for i = 1, lead and 42 or 16 do local a, q = i * 2.4, sqrt(i / 42) * 180; local f = add("rain", .3, e.x + cos(a) * q, e.y + sin(a) * q * .6); f.t, f.n = -(i * 7 % 10) * .045, i end
    else
      local from = fx + (x < fx and -1 or 1) * 46        -- 물보라가 솟고 쥐들이 달려 나온다(소용돌이 문은 2027-01-02부터 지도 포탈이 쓴다)
      for i = 0, 2 do local s = add("splash", .34, from + (i - 1) * 22, g.y + 12); s.t, s.small = -i * .08, not lead end
      fx = from
      for i = 1, 2 do local f = add("mouse", .3, fx, g.y); f.to, f.n, f.t = e, i, -(i - 1) * .07 end
      near(g, e, e.x, e.y, 240, 4, function(o) local f = add("mouse", .32, fx, g.y); f.to, f.n = o, 3 end)
    end
  end
  M[1] = function(g, u, e, k, x, y, fx, fy, lead)
    if k == 5 then
      local a = level(g, e, u, fx)
      for i = 1, 9 do local f = add("furrow", .75, fx + cos(a) * (20 + i * 37), fy + sin(a) * (20 + i * 37) + R.heroSize(g) * .3); f.t, f.small = -(i - 1) * .03, not lead end
    end
  end
  M[2] = function(g, u, e, k, x, y, fx, fy, lead)
    if k == 4 then shout(g, 1, 200)
    elseif k == 5 then for i = 1, lead and 12 or 7 do local a, q = i * 2.4, i == 1 and 0 or 50 + (i * 41) % 115; local f = add("bamboo", .6, e.x + cos(a) * q, e.y + sin(a) * q * .6 + 8); f.t, f.small = -(i % 5) * .035, not lead end
    else
      local m = add("moon", .55, x, y - 70); m.small = not lead
      VF.play("rockhit", x, e.y + 6, x < fx, lead and 3 or 1, .08); local r = add("ring5", .42, x, e.y - 6); r.n = lead and 150 or 70; T.bump(x, y, WOOD.g, x < fx and -1 or 1, true)      -- 두 주먹으로 내려친다
      local c = add("clods", .4, x, e.y - 8); c.n, c.big, c.a = lead and 14 or 5, lead, 80
    end
  end
  M[3] = function(g, u, e, k, x, y, fx, fy, lead)
    if k == 4 then
      local function seed(o, n) for i = 1, lead and 3 or 1 do local f = add("seed", .42 + i * .05, fx, fy); f.to, f.n = o, n + i end end
      seed(e, 0); near(g, e, e.x, e.y, 220, 4, function(o) seed(o, 3) end)
    end                                              -- 나비 떼(5)·꽃비(6)는 X.bombs가 그린다
  end
  M[4] = function(g, u, e, k, x, y, fx, fy, lead) if k ~= 5 then local c = add("clods", .34, x, y); c.n, c.big = 8, true end end
  M[5] = function(g, u, e, k, x, y, fx, fy, lead)
    local a = atan2(y - fy, x - fx)
    if k == 4 then VF.play("pillar", e.x, e.y + 8, false, lead and 2 or 1)
    elseif k == 5 then for i = -4, 4 do local f = add("scales", .3, fx, fy); f.a, f.small, f.n = a + i * .24, not lead, i end
    else VF.play("meteorhit", e.x, e.y + 6, x < fx, lead and 2 or 1); VF.play("firering", e.x, e.y + 6, false, lead and 2 or 1, .05, 1.3, true) end
  end
  M[6] = function(g, u, e, k, x, y, fx, fy, lead)
    if k == 4 then local r = add("ring", .36, g.x, g.y); r.n = 170; local b = add("burst", .3, x, e.y); b.n, b.big = 7, true
    elseif k == 5 then local r = add("ring", .3, g.x, g.y); r.n = 140; local b = add("burst", .28, x, y); b.n = 6 end
  end
  M[7] = function(g, u, e, k, x, y, fx, fy, lead)
    if k == 4 then
      local a = level(g, e, u, fx)
      for i = 1, lead and 5 or 3 do local f = add("flock", .62, fx, fy + R.heroSize(g) * .32); f.a, f.n, f.t = a, i, -(i % 3) * .05 end
    elseif k == 6 then for i = 1, 14 do local f = add("wool", .6, g.x, g.y - 20); f.a, f.n = i * pi / 7, 220 end end
  end
  M[8] = function(g, u, e, k, x, y, fx, fy, lead)
    if k == 5 then for i = 1, 4 do local f = add("clone", .34, x, e.y + 8); f.n, f.t, f.to = i, -(i - 1) * .08, e; local s = add("glint", .24, x + cos(i * 2.2) * 24, y + sin(i * 2.2) * 20); s.n, s.t = 1, -(i - 1) * .08 - .06 end
    elseif k == 6 then for i = 1, lead and 24 or 10 do local a, q = i * 2.4, sqrt(i / 24) * 195; local f = add("coin", .44, e.x + cos(a) * q, e.y + sin(a) * q * .6); f.t, f.n = -(i * 7 % 10) * .03, i end end
  end
  M[9] = function(g, u, e, k, x, y, fx, fy, lead)
    if k == 4 then for w = 0, 1 do for i = 1, 12 do local f = add("fan", .34, fx, fy); f.a, f.small, f.n, f.t = i * pi / 6 + w * .26, not lead, i, -w * .1 end end
    elseif k == 5 then for i = 1, 7 do local f = add("dart", .09, fx, fy + (i % 3 - 1) * 16); f.to, f.n, f.small, f.t, f.a = e, 3, not lead, -(i - 1) * .08, (i * 5) % 7 / 2 - 1.5; local s = add("glint", .2, x + cos(i * 2.2) * 26, y + sin(i * 2.2) * 22); s.n, s.t = 1, -(i - 1) * .08 - .05 end end
  end
  M[10] = function(g, u, e, k, x, y, fx, fy, lead)
    if k == 4 then local f = add("bone", .95, fx, fy); f.a, f.small = level(g, e, u, fx), not lead
    elseif k == 6 then shout(g, 2, 215) end
  end
  M[11] = function(g, u, e, k, x, y, fx, fy, lead)
    if k == 5 then VF.play("frost", g.x, g.y + 8, false, lead and 3 or 1, 0, 1, true); for i = 1, lead and 9 or 4 do local a, q = i * 2.4, sqrt(i / 9) * 190; local f = add("foam", .8, g.x + cos(a) * q, g.y + sin(a) * q * .6); f.n, f.t = i, -(i % 5) * .05 end
    elseif k == 6 then local s = add("splash", .3, x, e.y) end
  end
  function X.more(g, u, animal, e, k)
    local x, y = body(e)
    local fx, fy = hub(g, u)
    M[animal](g, u, e, k, x, y, fx, fy, u == g)
    return true
  end

  -- 떨어지거나 날아가는 중인 것
  function X.bombs(g)
    local time = T.time()
    for i = 1, #g.bombs do
      local b = g.bombs[i]
      local p, k = 1 - b.t / b.life, b.kind
      local s = b.small and 1 or 2
      local arc = sin(p * pi) * 90
      local px, py = b.fromX + (b.x - b.fromX) * p, b.fromY + (b.y - 20 - b.fromY) * p - arc
      if k == "rock" then put(G.rock[3], px, py, s, p * 7)
      elseif k == "balloon" then put(G.balloon, px, py, s, sin(time * 14) * .2)
      elseif k == "moon" then                          -- 나비 떼: 사방에서 소용돌이치며 상대에게 모여든다
        for n = 1, b.small and 5 or 12 do
          local a, far = n * 2.4 + p * 5, (1 - p * p) * (70 + n * 31 % 80) + 8
          put(G.bug[floor(time * 12 + n) % 2 + 1], b.x + cos(a) * far, b.y - 34 + sin(a) * far * .6 - (1 - p) * 30, 2)
        end
      elseif k == "carrot" then if b.t < .3 then put(G.flower2, b.x + sin(b.t * 20 + i) * 8, b.y - 10 - b.t / .3 * 340, 2, floor(b.t * 20 + i) * pi / 4) end      -- 꽃비
      elseif k == "shard" then if b.t < .3 then put(G.rock[i % 2 + 2], b.x, b.y - b.t / .3 * 340, i % 2 == 0 and 2 or 1, floor(b.t * 16 + i) * pi / 2, i % 2 == 0) end      -- 바위 비
      elseif k == "mountain" then put(G.mountain, b.x, b.y + 16 - (1 - p * p) * 520, b.small and 2 or 4, 0, false, true)
      elseif k == "meteor" then if b.t < .34 then
        lg.setColor(1, 1, 1); VF.cell("meteor", max(1, min(8, 1 + floor((1 - b.t / .34) * 8))), b.x, b.y + 6, 0, s)
      end
      elseif k == "cloud" then put(G.cloud, b.x, b.y - 30 - (1 - p * p) * 240, b.small and 2 or 3); if not b.small then put(G.rod, b.x, b.y - 90 - (1 - p * p) * 240, 4, pi / 2) end
      elseif k == "egg" then put(G.egg, b.x + (p > .4 and sin(time * 50) * 4 * p or 0), b.y + 8 - max(0, 1 - p * 5) * 60, b.small and 2 or p > .85 and 4 or 3, 0, false, true)
      elseif k == "burrow" then                        -- 땅속을 지나가는 흙더미
        local qx, qy = b.fromX + (b.x - b.fromX) * p, b.y + (1 - p) * 20
        put(G.mound, qx, qy + 10, 2, 0, false, true)
        for n = 1, 3 do put(G.clod[1], qx - n * 12 * (b.x > b.fromX and 1 or -1), qy - abs(sin(time * 18 + n)) * 18, 2, n) end
      end
    end
  end
  -- 터진 순간
  function X.boom(g, x, y, b)
    local k = b.kind
    local function chunks(n, far, big) local f = add("clods", .5, x, y - 16); f.n, f.a, f.big = n, far, big end
    local function wave(kind, r) local f = add(kind, .42, x, y); f.n = r; return f end
    if k == "rock" then VF.play("rockhit", x, y + 6, false, b.small and 1 or 3); chunks(10, 120, true)
    elseif k == "quake" then wave("ring2", b.r)
    elseif k == "mountain" then chunks(28, 190, true); wave("ring2", 185); local f = add("peak", .5, x, y + 16); f.small = b.small
    elseif k == "moon" then
      for i = 1, 8 do local f = add("bug", .6, x, y - 30); f.a, f.n = i * pi / 4 + .3, 120 end      -- 나비가 흩어져 날아간다
      for i = 1, 10 do local f = add("petal", .5, x, y - 10); f.a, f.n = i * pi / 5, 130 end
    elseif k == "carrot" then add("pop", .26, x, y - 8); for i = 1, 4 do local f = add("petal", .34, x, y - 8); f.a, f.n = i * pi / 2 + .5, 44 end
    elseif k == "shard" then for i = 1, 5 do local f = add("chip", .36, x, y - 6); f.a, f.n = i * 1.26, 46 end; chunks(4, 50)
    elseif k == "meteor" then VF.play("meteorhit", x, y + 6, false, b.small and 1 or 2)
    elseif k == "cloud" then wave("ring3", 150); for i = 1, 6 do local f = add("glint", .4, x + cos(i) * 40, y - 20 + sin(i) * 30); f.n = i end
    elseif k == "egg" then wave("ring3", 175); wave("ring3", 90); for i = 1, 12 do local f = add("fan", .34, x, y - 20); f.a, f.n = i * pi / 6, i end
    elseif k == "balloon" then wave("ring4", 135).sky = true; add("splash", .34, x, y).sky = true
    elseif k == "burrow" then chunks(14, 80, true); local f = add("digger", .4, x, y + 6) end
    return k ~= "bone" and k ~= "carrot" and k ~= "shard"
  end

  -- 땅에 남는 것: 모래 늪 · 지진 · 용오름(지진과 물기둥은 몸 위에도 그린다)
  function X.sand(f, y0, left)
    local time = T.time()
    local open = min(1, f.t * 5, left * 4)
    for k = 1, 40 do
      local q = sqrt(k / 40) * f.r * open
      local a = k * 2.4 + time * (2.6 - q / f.r * 1.8)
      put(k % 4 == 0 and G.clod[2] or G.clod[1], f.x + cos(a) * q, y0 + sin(a) * q * .5, 2, floor(a * 2))
    end
  end
  function X.lasting(g)
    local time = T.time()
    for i = 1, #g.fields do
      local f = g.fields[i]
      local left = f.life - f.t
      if f.kind == "tremor" then                       -- 지진: 돌기둥이 물결치듯 솟고, 바위가 튀고, 흔들림이 고리로 번진다
        local open = min(1, f.t * 4, left * 4)
        for k = 1, 14 do
          local q = sqrt((k + .5) / 15) * f.r * open
          local a, h = k * 2.4, sin(time * 7 - q * .03)
          local x, y = f.x + cos(a) * q, f.y + sin(a) * q * .6
          if h > .05 and q > 34 then grow(G.pillar, x, y + 10, k % 3 == 0 and 2 or 1, h * 1.3) end
          if k % 3 == 1 then put(G.boulder[1], x + 16, y - max(0, h) * 34, 2, floor(time * 5 + k) * pi / 2) else put(G.clod[k % 2 + 1], x - 12, y - max(0, h) * 24, 2, k) end
        end
        local wave = time * 1.4 % 1
        for k = 1, 20 do local a = k * pi / 10; put(G.clod[1], f.x + cos(a) * f.r * wave * open, f.y + sin(a) * f.r * .6 * wave * open, wave > .8 and 1 or 2) end
      elseif f.kind == "spout" then                    -- 용오름: 위로 갈수록 넓은 물기둥
        local h = min(1, f.t * 4, left * 4)
        for k = 1, 9 do
          local q = k / 9
          if q <= h then
            local w = 10 + q * 30
            for n = 0, 2 do local a = time * 9 + k * .7 + n * 2.1; put(n == 0 and G.drop2 or G.drop, f.x + cos(a) * w, f.y - q * 150 + sin(a) * w * .3, 2, pi / 2) end
            put(G.splash[(k + floor(time * 10)) % 2 + 1], f.x + sin(time * 7 + k * .6) * 7, f.y - q * 150 + 12, q > .55 and 3 or 2, 0, k % 2 == 0, true)
          end
        end
      end
    end
    for i = 1, #g.near do                              -- 잠든 상대: Z가 떠오른다
      local e = g.near[i]
      if e.sleep and e.dead <= 0 then for k = 0, 2 do local q = (time * .9 + k / 3) % 1; put(G.zed, e.x + 14 + q * 26, e.y - e.size * .55 - q * 46, q > .5 and 3 or 2) end end
    end
    if g.cheer then                                    -- 응원: 부하마다 위로 솟는 물빛 화살표
      for i = 1, #g.pals do local x, y = T.pal(g.pals[i]); local q = (time * 1.6 + i * .2) % 1; put(G.cheer, x, y - 44 - q * 16, 2) end
    end
  end

  local O = {}
  function O.rain(f, p)
    if p < .6 then put(G.drop2, f.x, f.y - (1 - p / .6) * 300, 2) else put(G.splash[1], f.x, f.y + 4, f.n % 3 == 0 and 2 or 1, 0, false, true) end
  end
  function O.mouse(f, p)
    local q = min(1, p * 1.2)
    local off = (f.n - 2) * 14
    local x, y = f.x + (f.to.x - f.x) * q, f.y + (f.to.y - f.y) * q + off
    mini(G.rat, x, y - abs(sin(p * pi * 4)) * 14, f.to.x > f.x, sin(p * 20) * .12)
  end
  function O.furrow(f, p) local h = min(1, p * 6); if p < .85 then put(G.mound, f.x, f.y + 8 - h * 2, f.small and 1 or 2, 0, false, true) end; if p < .5 then for k = 1, 3 do put(G.clod[1], f.x + (k - 2) * (10 + p * 40), f.y - sin(p * 2 * pi) * 34, 2, k) end end end
  function O.bamboo(f, p) grow(G.bamboo, f.x, f.y, f.small and 1 or 2, min(p * 6, (1 - p) * 4)); if p < .4 then put(G.leaf, f.x + 12, f.y - 30 - p * 80, 2, p * 9) end end
  function O.moon(f, p) put(G.moon, f.x, f.y - min(1, p * 4) * 24, f.small and 1 or (p < .1 or p > .9) and 2 or 3) end
  function O.seed(f, p)
    local x, y = body(f.to)
    put(G.seed, f.x + (x - f.x) * p + sin(p * 7 + f.n * 2) * 22 * (1 - p), f.y + (y - f.y) * p - sin(p * pi) * (30 + f.n % 3 * 22), 2, sin(p * 8 + f.n) * .5)
  end
  function O.scales(f, p) local d = 24 + 206 * (1 - (1 - p) ^ 2); put(G.scale, f.x + cos(f.a) * d, f.y + sin(f.a) * d, f.small and 1 or 2, f.a); fire(p < .6 and 2 or 1, f.x + cos(f.a) * (d - 20), f.y + sin(f.a) * (d - 20), f.small and 1 or 2, f.n) end
  function O.flock(f, p)                                -- 소용돌이 돌바퀴가 통통 튀며 굴러간다
    local d, c, n = 10 + 350 * p, cos(f.a), sin(f.a)
    local side = (f.n - 3) * 26
    put(G.wheel, f.x + c * d - n * side, f.y + n * d + c * side * .8 - 18 - abs(sin(p * 13 + f.n)) * 12, 2, (c < 0 and -1 or 1) * (p * 15 + f.n))
    put(G.clod[1], f.x + c * (d - 26) - n * side, f.y + n * (d - 26) + c * side * .8 - p * 8 % 6, 2, f.n)
  end
  function O.wool(f, p) local q = 30 + f.n * p; put(f.gold and G.puffD or G.puff, f.x + cos(f.a) * q, f.y + sin(f.a) * q * .6 - sin(p * pi) * 20, (f.gold or p > .8) and 1 or 2) end
  function O.clone(f, p)                                -- 분신: 둘레 네 곳에서 차례로 달려든다
    local a = f.n * pi / 2 + .6
    local q = 84 * (1 - sin(min(1, p * 1.3) * pi / 2) * .55)
    mini(G.monkey, f.to.x + cos(a) * q, f.y + sin(a) * q * .55, cos(a) < 0)
    if p < .25 or p > .8 then put(G.puff, f.to.x + cos(a) * q, f.y + sin(a) * q * .55 - 18, 2) end
  end
  function O.coin(f, p)                                -- 금종 비(2027-01-02에 금화에서 바꿈: 욕심을 내려놓은 도사)
    if p < .6 then put(G.bellS, f.x, f.y - 10 - (1 - p / .6) * 320, 2, sin(p * 30 + f.n) * .3)
    else put(G.bellS, f.x, f.y - 10 - abs(sin((p - .6) / .4 * pi)) * 18, 2, sin(p * 40 + f.n) * .5); if f.n % 3 == 0 then put(G.spark, f.x + 16, f.y - 30, 1) end end
  end
  function O.bone(f, p)
    local d = 20 + 290 * sin(p * pi)
    put(G.bone, f.x + cos(f.a) * d, f.y + sin(f.a) * d + 8, f.small and 1 or 2, p * 26)
  end
  function O.shout(f, p) local d = 40 + (f.big - 40) * p; put(G.shout[f.n], f.x + cos(f.a) * d, f.y + sin(f.a) * d * .65, 2, atan2(sin(f.a) * .65, cos(f.a))) end
  function O.foam(f, p) put(G.bubble[1], f.x + sin(p * 6 + f.n) * 8, f.y - p * 80, f.n % 3 == 0 and 2 or 1); if p > .85 then put(G.drop, f.x - 10, f.y - p * 80, 1); put(G.drop, f.x + 10, f.y - p * 80, 1) end end
  function O.peak(f, p) put(G.mountain, f.x, f.y + (p > .6 and (p - .6) * 60 or 0), f.small and 2 or 4, 0, false, true) end
  function O.petal(f, p) local q = f.n * (1 - (1 - p) ^ 2); put(f.a % 1.3 < .6 and G.flower or G.flower2, f.x + cos(f.a) * q, f.y + sin(f.a) * q * .6 - sin(p * pi) * 30, p > .8 and 1 or 2, p * 3) end
  function O.bug(f, p) local q = f.n * p; put(G.bug[floor(T.time() * 12 + f.a) % 2 + 1], f.x + cos(f.a) * q, f.y + sin(f.a) * q * .6 - p * 70 - sin(p * 9 + f.a) * 6, p > .8 and 1 or 2) end
  function O.chip(f, p) put(G.rock[1], f.x + cos(f.a) * f.n * p, f.y + sin(f.a) * f.n * p * .6 - sin(p * pi) * 24, 1, f.a + p * 5) end
  function O.digger(f, p) mini(G.dog, f.x - 30, f.y - sin(p * pi) * 54, true, -.3) end
  X.draw2 = O
end
