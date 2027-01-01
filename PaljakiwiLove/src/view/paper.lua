-- 고화질 두루마리(2027-01-01 사용자 결정): 오늘의 운세·사주 자세히 창과 밝은 창 모두(skin.lua)가 함께 쓰는 종이·글자·별·그림(명식판처럼 부드럽게 그린다, 픽셀풍 통일의 예외).
-- 그림은 Codex가 그린 assets/art/ui/fate. 글꼴은 명식판과 같은 jua(본문·제목) + 문카이(간지 한자).
local P = {}
local lg = love.graphics
local floor, sin, cos, pi, sqrt = math.floor, math.sin, math.cos, math.pi, math.sqrt
local img, fonts = {}, {}
P.BROWN, P.SOFT, P.GOLD, P.RED = { .29, .17, .1 }, { .52, .37, .25 }, { .72, .37, .04 }, { .77, .22, .15 }
P.CARD, P.EDGE, P.SHADE = { 1, .965, .89 }, { .8, .58, .36 }, { .9, .76, .58 }
P.EL = { { .46, .75, .5 }, { .95, .52, .42 }, { .72, .72, .75 }, { .96, .8, .36 }, { .45, .66, .95 } }         -- 오행 바탕(목 초록 · 화 주홍 · 토 회색 · 금 금색 · 수 파랑)
P.PEN = { { .14, .47, .22 }, { .79, .26, .15 }, { .41, .41, .45 }, { .67, .43, .02 }, { .12, .36, .74 } }      -- 오행 글자
local PX = { body = 56, head = 96 }
P.LINE = 1.24                                     -- 본문 줄 간격
local SPLIT, MID = 560, 120                       -- 두루마리에서 늘이는 민무늬 가운데(그림 픽셀)

-- 주아·문카이에 없는 글자(→ 陽 陰 등)는 Galmuri11로
local spares = {}
function P.spare(px) if not spares[px] then spares[px] = lg.newFont("assets/fonts/Galmuri11.ttf", px); spares[px]:setFilter("linear", "linear") end return spares[px] end
function P.load()
  if P.w then return end
  for _, n in ipairs({ "scroll", "total", "money", "love", "health", "star", "star-off" }) do
    local im = lg.newImage("assets/art/ui/fate/" .. n .. ".png", { mipmaps = true })
    im:setFilter("linear", "linear"); img[n] = im
  end
  for v, name in ipairs({ "rat", "ox", "tiger", "rabbit", "dragon", "snake", "horse", "goat", "monkey", "rooster", "dog", "pig" }) do v = v - 1; local im = lg.newImage("assets/art/ui/myeongsik/animal-" .. name .. ".png", { mipmaps = true }); im:setFilter("linear", "linear"); img[v] = im end      -- 명식판의 동물 그림
  for k, px in pairs(PX) do
    local f, kai = lg.newFont("assets/fonts/jua-board.ttf", px), lg.newFont("assets/fonts/kai-board.ttf", px)
    f:setFilter("linear", "linear"); kai:setFilter("linear", "linear"); f:setFallbacks(kai, P.spare(px))
    fonts[k] = f
  end
  fonts.body:setLineHeight(P.LINE)
  fonts.kai = lg.newFont("assets/fonts/kai-board.ttf", 112); fonts.kai:setFilter("linear", "linear")
  local w, h = img.scroll:getDimensions()
  P.quad = { lg.newQuad(0, 0, w, SPLIT, w, h), lg.newQuad(0, SPLIT, w, MID, w, h), lg.newQuad(0, SPLIT + MID, w, h - SPLIT - MID, w, h) }
  P.w, P.h = w, h
  -- 창 조각: 가로 셋(양 끝 300칸 · 구름 없는 가운데) × 세로 셋(위 막대 · 종이 · 아래 막대)
  P.cut = {}
  for j, v in ipairs({ { 8, 74 }, { 330, 180 }, { 1148, 68 } }) do for i, u in ipairs({ { 0, 300 }, { 300, 32 }, { w - 300, 300 } }) do P.cut[(j - 1) * 3 + i] = lg.newQuad(u[1], v[1], u[2], v[2], w, h) end end
end
P.FACE = 56                                       -- P.face 글꼴의 원래 크기
local faces = {}
function P.face(size, line)                        -- 창 글꼴: 화면 size로 줄여 그릴 때 줄 간격이 line이 되는 주아
  local key = size .. ":" .. line
  if not faces[key] then
    local f, kai = lg.newFont("assets/fonts/jua-board.ttf", P.FACE), lg.newFont("assets/fonts/kai-board.ttf", P.FACE)
    f:setFilter("linear", "linear"); kai:setFilter("linear", "linear"); f:setFallbacks(kai, P.spare(P.FACE))
    f:setLineHeight(line / size * P.FACE / f:getHeight()); faces[key] = f
  end
  return faces[key]
end
-- 어떤 크기의 창이든 두루마리로: 종이 가장자리를 (x, y, w, h)에 맞추고 위아래에 나무 막대를 걸친다
function P.window(x, y, w, h)
  local k = .56                                   -- 막대 굵기(그림 1칸 = 화면 k)
  local x0, full = x - 50 * k, w + 98 * k          -- 그림에서 종이 왼쪽 끝 50칸, 오른쪽 끝 48칸 안쪽
  local side = math.min(300, full / k / 2 - 8)
  local mid = (full - 2 * side * k) / 32
  lg.setColor(1, 1, 1)
  for j = 1, 3 do
    local py = j == 2 and y - 4 or j == 1 and y - 34 or y + h - 12
    local ky = j == 2 and (h + 4) / 180 or k
    for i = 1, 3 do
      local q = P.cut[(j - 1) * 3 + i]
      if side < 300 and i ~= 2 then               -- 좁은 창: 양 끝을 덜 쓴다
        local _, v, _, hh = q:getViewport(); q = P.narrow or lg.newQuad(0, 0, 1, 1, P.w, P.h); P.narrow = q
        q:setViewport(i == 1 and 0 or P.w - side, v, side, hh)
      end
      lg.draw(img.scroll, q, i == 1 and x0 or i == 2 and x0 + side * k or x0 + full - side * k, py, 0, i == 2 and mid or k, ky)
    end
    if j == 2 then lg.setColor(1, 1, 1) end
  end
end
-- 화면 가득 두루마리
function P.scroll()
  local k, y0, full = 720 / P.w, 4, 1272
  local rest = (P.h - MID) * k
  local my = full - rest
  lg.setColor(1, 1, 1)
  lg.draw(img.scroll, P.quad[1], 0, y0, 0, k, k)
  lg.draw(img.scroll, P.quad[2], 0, y0 + SPLIT * k - .5, 0, k, (my + 1) / MID)
  lg.draw(img.scroll, P.quad[3], 0, y0 + SPLIT * k + my, 0, k, k)
end
function P.pic(name, x, y, size, a) local im = img[name]; lg.setColor(1, 1, 1, a or 1); lg.draw(im, x - size / 2, y - size / 2, 0, size / im:getWidth()) end
function P.animal(v, cx, cy, size, a) local im = img[v]; local w, h = im:getDimensions(); local k = size / math.max(w, h); lg.setColor(1, 1, 1, a or 1); lg.draw(im, cx, cy, 0, k, k, w / 2, h / 2) end      -- 지지 번호의 동물
function P.stars(x, y, size, n, step) for i = 1, 5 do P.pic(i <= n and "star" or "star-off", x + (i - 1) * (step or size * 1.06), y, size) end end

-- 글: 크기 30까지는 본문 글꼴, 그보다 크면 제목 글꼴(줄여 그려서 또렷하다)
local function pick(size) local k = size <= 30 and "body" or "head"; return fonts[k], size / PX[k] end
function P.text(s, x, y, w, align, size, c, a)
  local f, k = pick(size)
  lg.setFont(f); c = c or P.BROWN; lg.setColor(c[1], c[2], c[3], a or 1)
  lg.printf(s, x, y, w / k, align or "left", 0, k, k)
end
function P.height(s, w, size)
  local f, k = pick(size)
  local _, lines = f:getWrap(s, w / k)
  return #lines * f:getHeight() * f:getLineHeight() * k
end
function P.width(s, size) local f, k = pick(size); return f:getWidth(s) * k end
function P.hanja(s, cx, cy, size, c, a)            -- 한자 한 글자를 가운데에
  local f, k = fonts.kai, size / 112
  lg.setFont(f); c = c or P.BROWN; lg.setColor(c[1], c[2], c[3], a or 1)
  lg.print(s, cx - f:getWidth(s) * k / 2, cy - f:getHeight() * k / 2, 0, k, k)
end
function P.box(x, y, w, h, c, r, edge)
  r = r or 14
  lg.setColor(c[1], c[2], c[3], c[4] or 1); lg.rectangle("fill", x, y, w, h, r)
  if edge ~= false then edge = edge or P.EDGE; lg.setColor(edge[1], edge[2], edge[3]); lg.setLineWidth(2.5); lg.rectangle("line", x, y, w, h, r) end
end
function P.button(x, y, w, h, s, on, size, r)         -- 단추: 금빛(고름) · 한지색
  P.box(x, y + 5, w, h, on and { .78, .48, .1 } or { .78, .6, .4 }, r or h / 2.6, on and { .5, .27, .05 } or { .6, .42, .25 })
  P.box(x, y, w, h, on and { 1, .82, .34 } or P.CARD, r or h / 2.6, on and { .5, .27, .05 } or { .6, .42, .25 })
  if s then size = size or 36; P.text(s, x, y + h / 2 - size * .58, w, "center", size, P.BROWN) end
end
function P.ball(x, y, r, c, edge) lg.setColor(c[1], c[2], c[3]); lg.circle("fill", x, y, r, 48); edge = edge or P.BROWN; lg.setColor(edge[1], edge[2], edge[3]); lg.setLineWidth(2.5); lg.circle("line", x, y, r, 48) end
-- 화살표: 두 점 사이, 양 끝을 a·b만큼 줄인다
function P.arrow(x1, y1, x2, y2, a, b, c, t)
  local dx, dy = x2 - x1, y2 - y1
  local d = sqrt(dx * dx + dy * dy); dx, dy = dx / d, dy / d
  x1, y1, x2, y2 = x1 + dx * a, y1 + dy * a, x2 - dx * b, y2 - dy * b
  t = t or 4
  lg.setColor(c[1], c[2], c[3]); lg.setLineWidth(t); lg.line(x1, y1, x2 - dx * t * 2, y2 - dy * t * 2)
  lg.polygon("fill", x2, y2, x2 - dx * t * 3.4 - dy * t * 1.8, y2 - dy * t * 3.4 + dx * t * 1.8, x2 - dx * t * 3.4 + dy * t * 1.8, y2 - dy * t * 3.4 - dx * t * 1.8)
end
-- 오행 바퀴: 목이 위, 시계 방향 목화토금수. r(e) = 공 반지름
function P.wheelAt(cx, cy, R, e) local t = -pi / 2 + e * pi * 2 / 5; return cx + cos(t) * R, cy + sin(t) * R end
function P.wheel(cx, cy, R, r, hanja, label)
  for e = 0, 4 do
    local x, y = P.wheelAt(cx, cy, R, e)
    local n, k = (e + 1) % 5, (e + 2) % 5
    local x2, y2 = P.wheelAt(cx, cy, R, n); P.arrow(x, y, x2, y2, r[e + 1] + 7, r[n + 1] + 7, { .24, .58, .3 }, 5)      -- 상생
    x2, y2 = P.wheelAt(cx, cy, R, k); P.arrow(x, y, x2, y2, r[e + 1] + 7, r[k + 1] + 7, { .85, .42, .32 }, 3)              -- 상극
  end
  for e = 0, 4 do
    local x, y = P.wheelAt(cx, cy, R, e)
    P.ball(x, y, r[e + 1], P.EL[e + 1])
    P.hanja(hanja[e + 1], x, y - (label and 11 or 0), math.min(40, r[e + 1] * (label and .95 or 1.15)))
    if label then P.text(label(e), x - 60, y + 8, 120, "center", 20) end
  end
end
return P
