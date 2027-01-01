-- 오행별 공격 개성의 모습(2027-01-01, 규칙은 src/game/style.lua): 호랑이 발톱 · 토끼 활과 꽃밭 · 뱀 불길 · 말 불발굽·불칼·불수레.
-- 몸 그림은 그대로 두고 때릴 때만 나타난다. 반투명 없이 픽셀 그림(코드로 만든 글리프)과 단색 도형만 쓴다. 대장은 한 칸 2px, 부하는 작은 글리프.
local R = require("src.game.rules")
local lg = love.graphics
local floor, min, max, sin, cos, sqrt, pi, atan2 = math.floor, math.min, math.max, math.sin, math.cos, math.sqrt, math.pi, math.atan2
local X = {}
local INK = { .09, .08, .12 }
local GREEN, LIGHT, DEEP = { .36, .78, .43 }, { .82, 1, .72 }, { .1, .26, .17 }
local FIRE = { k = { .44, .1, .1 }, r = { .91, .3, .2 }, o = { 1, .58, .2 }, y = { 1, .86, .36 }, w = { 1, .98, .82 } }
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
  f.kind, f.t, f.life, f.x, f.y, f.to, f.big, f.n, f.a, f.small = kind, 0, life, x, y, nil, nil, nil, nil, nil
  if #list > 60 then free[#free + 1] = table.remove(list, 1) end
  list[#list + 1] = f
  return f
end
local function hub(g, u)                            -- 때리는 쪽의 가슴(대장·부하)
  if u == g then return g.x, g.y - R.heroSize(g) * .42 end
  local x, y = pv.at(u)
  return x, y - 16
end
local function body(e) return e.x, e.y - e.size * .38 end

-- 한 대가 들어간 순간(bite·palCast). k = 스킬 번호(0 평타). 돌려주는 값: 이 동물의 모습을 여기서 그렸나
function X.hit(g, u, animal, e, k, tier)
  if not R.MOVES[animal] then return false end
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
  end
  return true
end
function X.vineShot(g, u, e) local x, y = hub(g, u); local f = add("shot", .14, x, y); f.to = e; local q = add("bind", .8, 0, 0); q.to = e end
function X.leap(x, y, e) local f = add("ball", .2, x, y - 30); f.to, f.n = e, 1 end
function X.ring(x, y, r) local f = add("ring", .42, x, y); f.n = r end

function X.update(g, dt)
  time = time + dt
  for i = #list, 1, -1 do local f = list[i]; f.t = f.t + dt; if f.t >= f.life then free[#free + 1] = table.remove(list, i) end end
end

-- 땅에 깔리는 것(캐릭터보다 먼저): 말의 불길, 토끼의 꽃밭
function X.ground(g, lift)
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
      else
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
      lg.setColor(DEEP); slash(x0, y0, x1, y1, 12 * s * f.a, 8 * s + 2, from, to)
      lg.setColor(GREEN); slash(x0, y0, x1, y1, 12 * s * f.a, 8 * s - 1, from, to)
      lg.setColor(LIGHT); slash(x0, y0, x1, y1, 12 * s * f.a, 3 * s, from, to)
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
function X.shot(a)                                  -- 날아가는 새순 화살
  local e = a.e
  local art = a.slot == 1 and G.arrow or G.arrow2
  lg.setColor(1, 1, 1)
  lg.draw(art.img, a.x, a.y, atan2(e.y - e.size * .35 - a.y, e.x - a.x), 2, 2, art.w / 2, art.h / 2)
end

-- 캐릭터 위에 그리는 것
function X.over(g)
  if g.animal == 5 then stream(g, g) end
  for i = 1, #g.pals do if g.pals[i].animal == 5 then stream(g, g.pals[i]) end end
  bow(g)
  if g.animal == 6 and g.moving and g.runT > R.CHARGE_FROM and g.down <= 0 then      -- 달리는 말의 불발굽
    local w, size = R.heroSize(g) * .28, g.runT > R.CHARGE_FULL and 3 or 2
    fire(size, g.x - w, g.y + 4, 2, 1, true); fire(size, g.x + w, g.y + 4, 2, 2, true)
    fire(size - 1, g.x, g.y + 8, 2, 3, true)
  end
  for i = 1, #g.near do                               -- 덩굴 상처가 난 상대
    local e = g.near[i]
    if e.wound and e.dead <= 0 then local x, y = body(e); put(G.vine, x, y - 6, 2); put(G.vine, x, y + 16, 2, 0, true) end
  end
  for i = 1, #list do
    local f = list[i]
    local p, s, kind = f.t / f.life, f.small and 1 or 2, f.kind
    if kind == "claw" then claw(f)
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
-- 체력 막대 아래 가는 막대: 뱀의 열, 말의 달린 힘(차오르는 만큼 세다)
function X.gauge(g, x, y, w)
  local v
  if g.animal == 5 then v = (g.sun or 0) > 0 and 1 or g.heat or 0
  elseif g.animal == 6 then v = max(0, min(1, (g.runT - R.CHARGE_FROM) / (R.CHARGE_FULL - R.CHARGE_FROM))) end
  if not v or v < .03 or g.down > 0 then return end
  lg.setColor(INK); lg.rectangle("fill", x, y, w, 12)
  lg.setColor(v >= .98 and FIRE.y or FIRE.o); lg.rectangle("fill", x + 3, y + 3, floor((w - 6) * v / 2) * 2, 6)
end
return X
