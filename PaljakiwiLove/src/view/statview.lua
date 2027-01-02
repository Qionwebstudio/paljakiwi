-- 십이지 창 맨 위의 능력치 다섯(2027-01-02 사용자 요청): 목 최대 체력 · 화 대장 공격 · 토 회복 · 금 방어 · 수 부하 공격, 아이콘은 그 오행 것 하나씩.
-- 위에 세 칸, 아래에 두 칸, 가로로 긴 단추로 놓는다(2027-01-02 사용자 결정). 단추나 오른쪽 위 느낌표를 누르면 "능력치" 창이 뜬다:
-- 설명 글 없이 한 줄에 아이콘·이름·숫자 하나(치명타·보스·이동 속도까지), 아래에 오행 표와 데미지 계산식. 줄을 누르면 그 숫자가 나온 계산(더하기·곱하기)이 뜬다.
-- 값은 rules.lua(R.refresh의 g.stats), 계산식은 statinfo.lua가 정하고, 여기는 그리기만 한다.
local R = require("src.game.rules")
local G = require("src.saju.ganji")
local I = require("src.game.statinfo")
local P = require("src.view.paper")
local Art = require("src.view.art")
local lg = love.graphics
local floor = math.floor
local S = { open = false }
local K
local NAME = { "최대 체력", "대장 공격", "회복", "방어", "부하 공격" }
local KEY = { "sv1", "sv2", "sv3", "sv4", "sv5" }
local LOCK = { ".kkkk.", "kw..wk", "kw..wk", "kkkkkk", "kyyyyk", "kykkyk", "kyyyyk", "kkkkkk" }
local lock
function S.init(kit) K = kit; lock = Art.glyph(LOCK, { k = K.INK, w = { .8, .82, .9 }, y = K.GOLD }) end
local function value(g, i) return K.memo(KEY[i], K.ability[i][2](g.stats), K.ability[i][3]) end
local function tint(i, x, y, w, h, a, r) local c = K.ELEMENT[i]; lg.setColor(c[1], c[2], c[3], a); lg.rectangle("fill", x, y, w, h, r or 14) end

-- 맨 위 다섯 단추(위 셋 · 아래 둘, 양 끝을 맞춘다)와 오른쪽 위 느낌표
local WIDE, GAP, TALL = 680, 8, 56
function S.top(g, x, y)
  for i = 1, 5 do
    local n, k = i < 4 and 3 or 2, i < 4 and i - 1 or i - 4
    local w = (WIDE - GAP * (n - 1)) / n
    local cx, cy = x + k * (w + GAP), y + (i < 4 and 0 or TALL + GAP)
    cy = cy + (K.button("statHelp", i, cx, cy, w, TALL) and 3 or 0)
    P.box(cx, cy, w, TALL, P.CARD, 16); tint(i, cx + 2, cy + 2, w - 4, TALL - 4, .34 + .4 * K.glow[i], 14)
    K.icon[i](cx + 25, cy + TALL / 2, 36, 1)
    P.text(NAME[i], cx + 47, cy + 18, 120, "left", 20, P.BROWN)
    P.text(value(g, i), cx + 47, cy + 14, w - 58, "right", 27, P.PEN[i])
  end
  local dy = K.button("statHelp", nil, 556, 26, 74, 74) and 3 or 0
  P.ball(594, 67, 21, { .72, .47, .12 }); P.ball(594, 63 + dy, 21, { 1, .82, .34 })
  P.text("!", 569, 44 + dy, 50, "center", 34, P.BROWN)
end

-- ── 능력치 창: 글자는 열 때 한 번만 만든다(창이 떠 있는 동안 게임은 멈춰 있다) ──
local X, W = 64, 592                               -- 줄 왼쪽·너비
local ROW, TOP, TABLE = 46, 148, 736               -- 줄 높이 · 첫 줄 · 오행 표 첫 줄
local GEAR = { [6] = "items/shoes", [7] = "items/ring", [8] = "items/norigae", [9] = "items/dagger", [10] = "items/cloak", [11] = "items/binyeo", [12] = "items/okpae" }      -- 그 능력치를 올리는 장신구 그림
local ICON = { 1, 3, 2, 5, 4 }                       -- 그 능력치의 오행 아이콘(목 체력 · 토 회복 · 화 대장 공격 · 수 부하 공격 · 금 방어)
local ORDER = { 1, 2, 3, 4, 5, 7, 8, 9, 6, 10, 11, 12 }
local EL_ATTACK = { "목 공격", "화 공격", "토 공격", "금 공격", "수 공격" }
local page, info
local function small(v) return v < 100 and v ~= floor(v) and (("%.1f"):format(floor(v * 10 + 1e-6) / 10):gsub("%.0$", "")) or K.number(v) end
local function percent(v) return (("%.1f"):format(v * 100):gsub("%.0$", "")) .. "%" end
local function show(kind, v) return kind == "p" and percent(v) or kind == "x" and ("×%.2f"):format(v) or small(v) end
local function signed(kind, v) return (v < 0 and "-" or "+") .. (kind == "x" and ("%.2f"):format(math.abs(v)) or show(kind, math.abs(v))) end
local function build(g)
  page = { rows = {}, eat = {}, knife = {}, sum = {}, held = {} }
  for k = 1, I.N do page.rows[k] = k == 9 and signed("p", I.value(g, k) - 1) or show(I.KIND[k], I.value(g, k)) end
  for e = 1, 5 do
    page.eat[e], page.knife[e] = I.comma(g.absorb[e]), signed("p", R.powerMult(g.power[e]) - 1)
    page.sum[e], page.held[e] = show("x", g.stats.element[e]), g.absorb[e] > g.stats.eat.cap
  end
  local base, eat, animal, element, hit, own = I.damage(g)
  page.hit = { { small(base), "기본" }, { "+" }, { small(eat), "모은 오행" }, { "×" }, { ("%.2f"):format(animal), "동물" }, { "×" }, { ("%.2f"):format(element), EL_ATTACK[own] }, { "=" }, { small(hit), "한 대" } }
  page.more = ("강 ×%d · 약 ×%.1f · 치명타 %s · 보스 ×%.2f"):format(R.STRONG, R.WEAK, page.rows[8], g.stats.bossDamage)
end
function S.show() S.open, S.more, page, info = true, nil, nil, nil end
function S.detail(k) S.more, info = k, nil end
local function dashes(x, y, w)
  lg.setColor(P.EDGE[1], P.EDGE[2], P.EDGE[3], .75)
  for k = 0, floor(w / 20) do lg.rectangle("fill", x + k * 20, y, 12, 2.5) end
end
local function icon(k, x, y, size)
  if k > I.N then lg.setColor(1, 1, 1); Art.icon(K.knife[k - I.N], x, y, size)
  elseif GEAR[k] then lg.setColor(1, 1, 1); Art.icon(Art.get(GEAR[k]), x, y, size) else K.icon[ICON[k]](x, y, size, 1) end
end
local function closeAt(id, x, y) K.skin.close(x, y + (K.button(id, nil, x - 12, y - 12, 86, 86) and 4 or 0)) end
local function fit(s, x, y, w, align, size, c)      -- 길면 글자를 줄여 칸에 맞춘다
  local wide = P.width(s, size)
  if wide > w then P.text(s, x, y + size * (1 - w / wide) * .6, w + 2, align, size * w / wide, c) else P.text(s, x, y, w, align, size, c) end
end
-- 줄을 누르면 뜨는 계산: 더하기 칸 · 곱하기 칸 · 맨 아래 식
local function block(title, total, list, y, kind, mark)
  local h = 62 + #list * 38
  P.box(112, y, 496, h, P.CARD, 14)
  P.text(title, 130, y + 11, 200, "left", 27, P.BROWN); P.text(total, 130, y + 11, 460, "right", 27, P.BROWN)
  lg.setColor(P.EDGE[1], P.EDGE[2], P.EDGE[3]); lg.rectangle("fill", 130, y + 47, 460, 2.5)
  for i = 1, #list do
    local ry, s = y + 56 + (i - 1) * 38, mark == "x" and show("x", list[i][2]) or signed(kind, list[i][2])
    fit(list[i][1], 130, ry, 330, "left", 25, P.SOFT); P.text(s, 130, ry, 460, "right", 25, P.BROWN)
    local a, b = 130 + math.min(330, P.width(list[i][1], 25)) + 10, 590 - P.width(s, 25) - 10
    lg.setColor(P.EDGE[1], P.EDGE[2], P.EDGE[3], .8); for x = a, b - 4, 10 do lg.rectangle("fill", x, ry + 17, 4, 3) end
  end
  return y + h + 12
end
local function detail(g)
  local k = S.more
  info = info or I.make(g, k)
  local o, plusOnly = info, #info.mul == 0
  if k > I.N and not plusOnly then o.add[1] = nil end      -- 속성 공격은 곱하기뿐
  local h = 60 + (#o.add > 0 and 74 + #o.add * 38 or 0) + (plusOnly and 0 or 74 + #o.mul * 38) + 92
  local y = floor((1280 - h) / 2)
  K.button("statBack", nil, 0, 0, 720, 1280)
  lg.setColor(.12, .08, .05, .62); lg.rectangle("fill", 0, 0, 720, 1280)
  K.sheet(I.NAME[k], 84, y, 552, h)
  K.button("statBack", nil, 0, 0, 720, 1280)
  icon(k, 128, y + 30, 40)
  closeAt("statBack", 590, y - 34)
  y = y + 58
  if #o.add > 0 then y = block("더하기", signed(o.kind, o.sum), o.add, y, o.kind, "+") end
  if not plusOnly then y = block("곱하기", show("x", o.times), o.mul, y, o.kind, "x") end
  P.box(112, y, 496, 66, { 1, .9, .62 }, 14)
  local total = show(o.kind, o.total)
  P.text((plusOnly or #o.add == 0) and "= " .. total or show(o.kind, o.sum) .. " × " .. ("%.2f"):format(o.times) .. " = " .. total, 112, y + 15, 496, "center", 32, P.BROWN)
end
function S.draw(g)
  if not page then build(g) end
  K.button("statClose", nil, 0, 0, 720, 1280)
  lg.setColor(.12, .08, .05, .62); lg.rectangle("fill", 0, 0, 720, 1280)
  K.sheet("능력치", 36, 96, 648, 1070)
  K.button("statClose", nil, 0, 0, 720, 1280)       -- 빈 곳을 누르면 닫힌다
  for i = 1, I.N do
    local k, y = ORDER[i], TOP + (i - 1) * ROW
    if K.button("statMore", k, X - 10, y, W + 20, ROW) then lg.setColor(1, .82, .34, .5); lg.rectangle("fill", X - 10, y + 1, W + 20, ROW - 4, 10) end
    icon(k, X + 20, y + 21, 36)
    P.text(I.NAME[k], X + 50, y + 7, 340, "left", 27, P.BROWN)
    P.text(page.rows[k], X + W - 240, y + 6, 236, "right", 29, P.BROWN)
    dashes(X, y + ROW - 3, W - 12)
  end
  P.text("모은 오행", X + 70, TABLE - 32, 170, "right", 23, P.SOFT); P.text("속성 칼", X + 260, TABLE - 32, 140, "right", 23, P.SOFT); P.text("속성 공격", X + 420, TABLE - 32, 168, "right", 23, P.SOFT)
  for e = 1, 5 do
    local y = TABLE + (e - 1) * ROW
    local dy = K.button("statMore", I.N + e, X - 10, y, W + 20, ROW) and 2 or 0
    P.box(X - 6, y + dy, W + 12, ROW - 5, P.CARD, 12); tint(e, X - 4, y + 2 + dy, W + 8, ROW - 9, .3, 10)
    P.text(G.elementHanja[e], X + 4, y + 4 + dy, 40, "center", 29, P.PEN[e])
    fit(page.eat[e], X + 50, y + 6 + dy, 190, "right", 27, P.PEN[e])
    if page.held[e] then lg.setColor(1, 1, 1); Art.icon(lock, X + 256, y + 20 + dy, 24) end      -- 넘친 만큼은 잠김(R.eaten)
    P.text(page.knife[e], X + 260, y + 6 + dy, 140, "right", 27, P.PEN[e])
    P.text(page.sum[e], X + 420, y + 6 + dy, 168, "right", 27, P.PEN[e])
  end
  local y = TABLE + 5 * ROW + 8                     -- 데미지 계산: 숫자 위, 이름 아래
  P.box(X - 6, y, W + 12, 150, { 1, .9, .62 }, 14)
  P.text("데미지 계산", X, y + 8, W, "center", 25, P.BROWN)
  local wide = 0
  for i = 1, #page.hit do local t = page.hit[i]; t.w = t[2] and math.max(P.width(t[1], 31), P.width(t[2], 20)) or P.width(t[1], 27); if i == 3 then t.w = t.w + 10 end; wide = wide + t.w + 12 end
  local x = X + W / 2 - (wide - 12) / 2
  for i = 1, #page.hit do
    local t = page.hit[i]
    P.text(t[1], x - 10, y + (t[2] and 42 or 45), t.w + (i == 3 and 10 or 20), "center", t[2] and 31 or 27, i == #page.hit and P.RED or t[2] and P.BROWN or P.SOFT)
    if t[2] then P.text(t[2], x - 20, y + 80, t.w + 40, "center", 20, P.SOFT) end
    if i == 1 then P.text("(", x - 12, y + 42, 20, "left", 31, P.SOFT) elseif i == 3 then P.text(")", x + t.w - 6, y + 42, 20, "left", 31, P.SOFT) end
    x = x + t.w + 12
  end
  P.text(page.more, X, y + 113, W, "center", 23, P.BROWN)
  closeAt("statClose", 634, 62)
  if S.more then detail(g) end
end
return S
