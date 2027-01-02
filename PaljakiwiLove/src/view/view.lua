-- 오행 섬 화면(게임 좌표 720×1280). 규칙은 고치지 않고, 누를 수 있는 곳만 buttons에 등록한다.
local G = require("src.saju.ganji")
local R = require("src.game.rules")
local M = require("src.game.map")
local S = require("src.saju.saju")
local Art = require("src.view.art")
local Board = require("src.view.board")
local V = { noBoss = { dead = 1 }, time = 0, shake = 0, noticeTime = 0, hint = true, stick = nil, cardGlow = 0, slotGlow = 0 }

local lg = love.graphics
local W, H = 720, 1280
local CX, CY = 360, 590                       -- 내 동물이 놓이는 화면 자리
local floor, min, max, sin, cos, abs, pi, sqrt = math.floor, math.min, math.max, math.sin, math.cos, math.abs, math.pi, math.sqrt
local font = {}
local INK, PANEL, CARD, LINE = { .07, .07, .12 }, { .11, .11, .18 }, { .17, .17, .26 }, { .29, .29, .4 }
local WHITE = { 1, 1, 1 }
local CREAM, DIM, GOLD, RED = { .97, .93, .83 }, { .62, .61, .68 }, { .97, .77, .34 }, { .9, .33, .3 }
-- 오행 색(AGENTS 규칙, 2026-12-31 게임 전체 적용): 목 초록 · 화 주홍 · 토 회색 · 금 금색 · 수 파랑
local ELEMENT = { { .36, .72, .43 }, { .91, .39, .3 }, { .61, .61, .64 }, { .89, .71, .29 }, { .32, .56, .9 } }
-- 섬별 색 {땅, 무늬, 장식, 바다, 길 테두리, 길}
local LANDS = {
  { { .32, .5, .35 }, { .37, .56, .39 }, { .16, .35, .25 }, { .15, .36, .42 }, { .46, .38, .25 }, { .69, .58, .38 } },
  { { .55, .31, .24 }, { .62, .37, .27 }, { .35, .16, .16 }, { .3, .12, .16 }, { .3, .17, .16 }, { .76, .52, .36 } },
  { { .6, .58, .54 }, { .68, .66, .61 }, { .44, .42, .39 }, { .22, .37, .43 }, { .42, .39, .35 }, { .82, .79, .72 } },   -- 토: 회색빛 돌 언덕(2026-12-29 사용자 결정)
  { { .88, .82, .6 }, { .94, .89, .68 }, { .74, .62, .3 }, { .2, .27, .42 }, { .66, .52, .24 }, { .98, .95, .84 } },   -- 금: 밝은 금빛 벌(2026-12-29 사용자 결정, 눈밭에서 바꿈)
  { { .518, .8, .918 }, { .6, .86, .95 }, { .36, .62, .76 }, { .12, .3, .52 }, { .4, .27, .17 }, { .74, .53, .33 } },   -- 수: 연못과 통나무다리(2027-01-01 사용자 결정)
  { { .66, .76, .45 }, { .7, .8, .5 }, { .5, .62, .32 }, { .15, .32, .46 }, { .47, .44, .4 }, { .76, .73, .66 } },   -- 배꽃 마을: 밝은 풀밭과 돌길(2027-01-01 중세풍)
}
local DIVINE = { "azure-dragon", "vermilion-bird", "earth-dragon", "white-tiger", "black-tortoise" }
local PILLARS = { "연주", "월주", "일주", "시주" }
-- 동물 그림 경로(다섯째 = 신수, 번호 12~19): 매 프레임 글자를 잇지 않게 미리 만든다. ART[단계][동물 번호 + 1]
local ART = {}
for t = 1, 4 do ART[t] = {}; for a = 1, 12 do ART[t][a] = R.TIER_DIRS[t] .. "/" .. G.animalIds[a] end end
ART[R.HOLY_GRADE] = {}
for h = 1, 8 do ART[R.HOLY_GRADE][12 + h] = R.HOLY[h].art or R.HOLY[h].look end
function V.face(a, t)                             -- 작은 칸에 넣을 얼굴: 신수 그림은 두 배로 커서 반으로 줄인 것
  if a > 11 then return Art.half(ART[R.HOLY_GRADE][a + 1]) end
  return Art.get(ART[t][a + 1])
end
-- 4방향: 옆(왼쪽 그림, 오른쪽은 뒤집기) · 앞(<id>-front, 아래로 갈 때) · 뒤(<id>-back, 위로 갈 때). 없으면 옆모습
local LOOK = { front = {}, back = {} }
for look, list in pairs(LOOK) do for t = 1, 4 do list[t] = {}; for a = 1, 12 do list[t][a] = ART[t][a] .. "-" .. look end end end
-- 움직인 방향으로 보는 쪽을 정한다(멈추면 마지막 방향 유지). o에 지난 자리를 기억한다
V.heroLook = {}
local function lookOf(o, x, y)
  local dx, dy = x - (o.lookX or x), y - (o.lookY or y)
  o.lookX, o.lookY = x, y
  if dx * dx + dy * dy > .04 then
    if abs(dy) > abs(dx) * 1.2 then o.look = dy > 0 and "front" or "back" else o.look = "side" end
  end
  return o.look or "side"
end
local function lookArt(t, a, look)
  if t > 4 then return Art.third(ART[t][a]), false end      -- 대장 신수: 옆모습 하나, 영수만 하게 줄여서
  if look ~= "side" then
    local p = LOOK[look][t][a]
    if Art.exists(p) then return Art.get(p), true end
  end
  return Art.get(ART[t][a]), false
end
local SLOT_KEYS = {}
for k = 1, 8 do SLOT_KEYS[k] = "slot" .. k end
-- 소환 동물 관계(전통 이름)와 색: 좋은 관계는 금빛, 나쁜 관계는 붉은빛·보랏빛
local SYN = { { "trio", "삼합" }, { "season", "방합" }, { "pair", "육합" }, { "clash", "충" }, { "punish", "형" }, { "self", "자형" } }
local SYN_COLOR = { trio = { .97, .77, .34 }, season = { .97, .77, .34 }, pair = { .97, .77, .34 }, clash = { .9, .33, .3 }, punish = { .72, .45, .9 }, self = { .72, .45, .9 } }
local SYN_KEYS = {}
local SYN_FMT = {}
-- 관계마다 효과 하나(rules R.SYNERGY). v = 개수(삼합은 개수 × 10 + 오행 번호)
local SYN_TEXT = { pair = "체력+%d%%", clash = "치명+%d%%", punish = "받는피해+%d%%", self = "회복-%d%%" }
for i = 1, #SYN do
  local kind = SYN[i][1]
  SYN_KEYS[i] = "syn" .. kind
  SYN_FMT[i] = function(v)
    if kind == "trio" then return "삼합 " .. G.elementHanja[v % 10 + 1] .. "+50%" end
    if kind == "season" then return "방합 스킬 자주" end
    return SYN[i][2] .. " " .. SYN_TEXT[kind]:format(floor(R.SYNERGY[kind] * 100 * v + .5))
  end
end

-- ── 수 표기: 1000부터 1.0k, 이어서 M·B·T… 같은 값이면 글자를 새로 만들지 않는다 ──
local UNITS = { "k", "M", "B", "T", "Qa", "Qi", "Sx", "Sp" }
function V.number(v)
  v = floor(v + 1e-6)
  if v < 1000 then return ("%d"):format(v) end
  local u = 0
  while v >= 1000 and u < #UNITS do v, u = v / 1000, u + 1 end
  return ("%.1f%s"):format(floor(v * 10 + 1e-6) / 10, UNITS[u])      -- 내림: 1999는 1.9k
end
local memoValue, memoText = {}, {}
local function memo(slot, value, make)
  if memoValue[slot] ~= value then memoValue[slot], memoText[slot] = value, make(value) end
  return memoText[slot]
end
local function num(slot, v) return memo(slot, floor(v + 1e-6), V.number) end
local function level(v) return "LV " .. v end

-- ── 단추: 그릴 때마다 자리를 다시 등록하되 표는 재사용한다 ──
local buttons, count = {}, 0
local Skin = require("src.view.skin")
local function button(id, arg, x, y, w, h)
  count = count + 1
  y = y + Skin.dy
  local b = buttons[count] or {}
  buttons[count] = b
  b.id, b.arg, b.x, b.y, b.w, b.h = id, arg, x, y, w, h
  return V.held == id and V.heldArg == arg
end
function V.hit(x, y)
  for i = count, 1, -1 do
    local b = buttons[i]
    if x >= b.x and y >= b.y and x <= b.x + b.w and y <= b.y + b.h then return b.id, b.arg end
  end
end

local function color(c, a) c = Skin.fill(c); lg.setColor(c[1], c[2], c[3], a or 1) end

-- ── 픽셀 UI 도형(2026-12-28): 모든 UI를 2px 칸에 맞추고 모서리는 계단으로 ──
-- 전장은 먹색 판 + 금빛 갈색 테두리, 창은 밝은 나무 틀 + 한지(skin.lua). 누르는 단추는 아래 4px 두께
local rawRect = love.graphics.rectangle
local function snap(v) return floor(v / 2 + .5) * 2 end
local function steps(w, h, r) return (r and r > 0) and min(3, floor(r / 4) + 1, floor(min(w, h) / 8)) or 0 end
local function prect(x, y, w, h, r)
  if Skin.on then Skin.rect(x, y, w, h, r); return end      -- 창은 부드럽게
  x, y, w, h = snap(x), snap(y), snap(w), snap(h)
  local k = steps(w, h, r)
  if k <= 0 then rawRect("fill", x, y, w, h); return end
  rawRect("fill", x, y + 2 * k, w, h - 4 * k)
  for j = 0, k - 1 do
    local inset = 2 * (k - j)
    rawRect("fill", x + inset, y + 2 * j, w - 2 * inset, 2)
    rawRect("fill", x + inset, y + h - 2 * j - 2, w - 2 * inset, 2)
  end
end
local function pframe(x, y, w, h, r, t)
  if Skin.on then Skin.frame(x, y, w, h, r, t); return end
  x, y, w, h, t = snap(x), snap(y), snap(w), snap(h), max(2, snap(t or 2))
  local k = steps(w, h, r)
  local c = 2 * k
  rawRect("fill", x + c, y, w - 2 * c, t); rawRect("fill", x + c, y + h - t, w - 2 * c, t)
  rawRect("fill", x, y + c, t, h - 2 * c); rawRect("fill", x + w - t, y + c, t, h - 2 * c)
  for j = 1, k - 1 do                            -- 모서리 계단
    local a, b = 2 * (k - j), 2 * j
    rawRect("fill", x + a, y + b, t, t); rawRect("fill", x + w - a - t, y + b, t, t)
    rawRect("fill", x + a, y + h - b - t, t, t); rawRect("fill", x + w - a - t, y + h - b - t, t, t)
  end
end
local function pcircle(x, y, r)
  if Skin.on then lg.circle("fill", x, y, r); return end
  x, y, r = snap(x), snap(y), max(2, snap(r))
  for dy = -r, r - 2, 2 do
    local m = dy + 1
    local half = snap(math.sqrt(max(0, r * r - m * m)))
    if half > 0 then rawRect("fill", x - half, y + dy, 2 * half, 2) end
  end
end
local function pring(x, y, r, t)
  if Skin.on then t = t or 2; lg.setLineWidth(t); lg.circle("line", x, y, r - t / 2); return end
  x, y, r = snap(x), snap(y), max(2, snap(r))
  local ri = max(0, r - max(2, snap(t or 2)))
  for dy = -r, r - 2, 2 do
    local m = dy + 1
    local ho = snap(math.sqrt(max(0, r * r - m * m)))
    local hi = abs(m) < ri and snap(math.sqrt(ri * ri - m * m)) or 0
    if hi > 0 then rawRect("fill", x - ho, y + dy, ho - hi, 2); rawRect("fill", x + hi, y + dy, ho - hi, 2)
    elseif ho > 0 then rawRect("fill", x - ho, y + dy, 2 * ho, 2) end
  end
end
local EDGE = { .62, .48, .29 }                   -- 판 테두리: 금빛 갈색
local SHADE = {}                                 -- 누르는 단추의 두께 색
local function box(x, y, w, h, c, r, a)
  r = r or 10
  if Skin.on and Skin.box(x, y, w, h, c, a) then return end
  local sh = SHADE[c]
  if sh and (a or 1) >= 1 and h >= 36 then color(sh); prect(x, y + 4, w, h, r) end
  color(c, a); prect(x, y, w, h, r)
  if c == CARD and (a or 1) >= .9 then color(EDGE, .8); pframe(x, y, w, h, r, 2) end
end
SHADE[GOLD], SHADE[CREAM], SHADE[RED], SHADE[ELEMENT[1]] = { .62, .42, .16 }, { .66, .58, .46 }, { .56, .16, .14 }, { .2, .45, .27 }
-- 먹색 판: 테두리 + 위쪽 밝은 줄
local function panel(x, y, w, h, a)
  if Skin.on then Skin.panel(x, y, w, h); return end
  color(INK, a or .82); prect(x, y, w, h, 12)
  color(EDGE); pframe(x, y, w, h, 12, 2)
  color(CREAM, .12); prect(x + 6, y + 4, w - 12, 2, 0)
end
local function text(s, x, y, w, align, f, c, a)
  c = Skin.pen(c or CREAM)
  Skin.setFont(font[f or 24]); lg.setColor(c[1], c[2], c[3], a or 1); Skin.printf(s, x, y, w, align or "left")
end
-- 밝은 창의 이름 현판: 가운데 x, 위 y
function V.plaque(s, cx, y, w)
  Skin.plaque(cx - w / 2, y, w)
  Skin.title(s, cx - w / 2, y, w)
end
-- 창 하나: 나무 틀과 한지, 위에 이름 현판(title이 없으면 틀만)
function V.sheet(title, x, y, w, h)
  button("panel", nil, x - 6, y - 6, w + 12, h + 12); Skin.panel(x, y, w, h)
  if title then V.plaque(title, x + w / 2, y - 34, max(260, font[48]:getWidth(title) + 120)) end
end
local function outlined(s, x, y, w, align, f, c, a)
  local o = Skin.on and Skin.OUT or INK
  Skin.setFont(font[f]); lg.setColor(o[1], o[2], o[3], a or 1)
  for dx = -2, 2, 2 do for dy = -2, 2, 2 do Skin.printf(s, x + dx, y + dy, w, align) end end
  lg.setColor(c[1], c[2], c[3], a or 1); Skin.printf(s, x, y, w, align)
end
local function bar(x, y, w, h, ratio, c)
  if Skin.on then lg.setColor(.45, .29, .17); prect(x, y, w, h, h / 2); lg.setColor(.83, .71, .54); prect(x + 2, y + 2, w - 4, h - 4, h / 2 - 2) else box(x, y, w, h, INK, h / 2) end
  ratio = max(0, min(1, ratio))
  if ratio > 0 then color(c); prect(x + 2, y + 2, max(h - 4, (w - 4) * ratio), h - 4, h / 2 - 2) end
end
-- 체력 막대: 네모, 검은 테두리, 체력 숫자는 막대 안에
-- 체력 막대: 굵은 검정 테두리 + 채움(입체감은 2026-12-30 사용자 결정으로 없앰). 숫자는 막대 위아래 가운데, 테두리 4px
V.HP_FONT_TOP = 10                                -- 체력 막대 숫자 글꼴(22px)에서 숫자 그림 가운데까지
V.GAIN_TOP, V.GAIN_DIGIT = 9, 22                   -- 능력치 숫자: 체력 막대 숫자와 같은 글꼴(V.barFont, 숫자 18px), 아이콘 높이 = 숫자 + 먹색 테두리(22px, 2026-12-31 사용자 요청: 모두 2px 작게)
V.BAR_W = 128                                      -- 모든 체력 막대 안쪽 길이(새끼 내 동물 막대 크기, 2026-12-30 사용자 결정)
function V.barW(e)
  if e.kind == "boss" or e.kind == "elite" then return floor(V.BAR_W * e.size / 108 / 4 + .5) * 4 end   -- 우두머리 약 1.4배 · 신수 약 2.3배
  return V.BAR_W
end
local function hpBar(x, y, w, h, ratio, c, s, hero)   -- hero: 들판 막대(테두리 4px, 숫자 18px)
  local b = hero and 4 or 6
  lg.setColor(0, 0, 0); lg.rectangle("fill", x - b, y - b, w + b * 2, h + b * 2)
  lg.setColor(.2, .18, .22); lg.rectangle("fill", x, y, w, h)
  ratio = max(0, min(1, ratio))
  if ratio > 0 then lg.setColor(c[1], c[2], c[3]); lg.rectangle("fill", x, y, floor(w * ratio + .5), h) end
  V.boldOutlined(s, x - 40, y + floor(h / 2) - (hero and 9 or V.HP_FONT_TOP), w + 80, "center", CREAM, hero and V.barFont or true)
end
-- 체력 숫자: 먹색 테두리 4px(2px 여덟 방향 + 4px 네 방향)
local RIM = { -2, -2, 0, -2, 2, -2, -2, 0, 2, 0, -2, 2, 0, 2, 2, 2, -4, 0, 4, 0, 0, -4, 0, 4 }
function V.boldOutlined(s, x, y, w, align, c, small)   -- small: 작은 글꼴(체력 막대 숫자 true, 능력치 숫자는 그 글꼴), 테두리 2px
  Skin.setFont(small == true and V.hpFont or small or font[24]); color(INK)
  for k = 1, small and 16 or #RIM, 2 do Skin.printf(s, x + RIM[k], y + RIM[k + 1], w, align) end
  color(c); Skin.printf(s, x, y, w, align)
end
local function coin(x, y, r) color(INK); lg.circle("fill", x, y, r + 4); color(GOLD); lg.circle("fill", x, y, r); color(INK, .5); lg.setLineWidth(2); lg.circle("line", x, y, r * .55) end
-- 다이아: 명식을 다시 뽑고 뒤집는 데 쓴다(규칙 이름은 luck)
local diamond                                    -- 묶음(지역 변수 200개 제한)
do
local GEM = { "...kkkkkkk...", "..kwwcwccbk..", ".kwwcwwccbbk.", "kwwccwwcccbbk", "kkkkkkkkkkkkk", "kcccbccbbbddk", ".kccbccbbddk.", "..kccccbbdk..", "...kccbbdk...", "....kcbdk....", ".....kdk.....", "......k......" }
local gem
function diamond(x, y)
  gem = gem or Art.glyph(GEM, { k = INK, w = { .94, 1, 1 }, c = { .55, .88, .98 }, b = { .3, .66, .94 }, d = { .18, .44, .78 } })
  Art.icon(gem, x, y, 42)
end
end
-- 호리병: 찬 만큼 금빛
local function gourd(x, y, s, fill)
  color(INK); lg.circle("fill", x, y + 13 * s, 21 * s); lg.circle("fill", x, y - 12 * s, 14 * s); lg.rectangle("fill", x - 5 * s, y - 33 * s, 10 * s, 12 * s)
  color({ .55, .36, .24 }); lg.circle("fill", x, y + 13 * s, 18 * s); lg.circle("fill", x, y - 12 * s, 11 * s)
  if fill > 0 then color(GOLD); lg.circle("fill", x, y + 13 * s, 18 * s * min(1, .35 + .65 * fill)); if fill > .8 then lg.circle("fill", x, y - 12 * s, 11 * s) end end
end

-- 체력 글자(값이 바뀔 때만 새로 만든다)와 내 체력 색(초록 → 노랑 → 빨강)
local function hpText(o)
  local v = math.ceil(o.hp)
  if o.hpSeen ~= v then o.hpSeen, o.hpText = v, V.number(v) end
  return o.hpText
end
local hpColor = { 0, 0, .28 }
function V.heroColor(ratio)
  ratio = max(0, min(1, ratio))
  hpColor[1] = ratio > .5 and .3 + (1 - ratio) * 1.3 or .95
  hpColor[2] = ratio > .5 and .82 or .2 + ratio * 1.24
  return hpColor
end

-- ── 연출 ──
local floats, sparks, rings = {}, {}, {}
local function float(s, x, y, c, f)
  if #floats > 28 then table.remove(floats, 1) end
  floats[#floats + 1] = { s = s, x = x, y = y, c = c, f = f or 24, t = 0 }
end
local function ring(x, y, r, c, life) if #rings < 30 then rings[#rings + 1] = { x = x, y = y, r = r, c = c, t = 0, life = life or .35 } end end
local function fade(list, dt, life)
  for i = #list, 1, -1 do
    list[i].t = list[i].t + dt
    if list[i].t >= (list[i].life or life) then table.remove(list, i) end
  end
end
function V.say(s) V.notice, V.noticeTime = s, 2 end
local rnd = love.math.random

function V.heroSize(g) return R.heroSize(g) end
local enemyArt
do
local MON = { small = {}, large = {} }               -- 동물 몬스터 그림 경로: MON[크기][동물 + 1][종 + 1]
for size, list in pairs(MON) do
  for a = 1, 12 do list[a] = {}; for k = 1, R.MONSTER_KINDS do list[a][k] = ("monsters/%s/%s-%02d"):format(size, G.animalIds[a], k) end end
end
-- 아이템 상자 임시 그림(코드 픽셀, Codex 그림 `docs/CODEX-상자승급석.md`가 오면 바꾼다). 상자는 한 칸 4px
local BOX_ROWS = { "..kkkkkkkkkkkk..", ".kwwwwwwwwwwwwk.", "kwbbbbbbbbbbbbwk", "kbbbbbbbbbbbbbbk", "kggggggkkggggggk", "kdddddkyykdddddk",
  "kbbbbbkggkbbbbbk", "kbwbbbbkkbbbbwbk", "kbbbbbbbbbbbbbbk", "kgbbbbbbbbbbbbgk", "kgddddddddddddgk", "kkkkkkkkkkkkkkkk" }
function V.boxArt()
  if not V.boxImg then
    V.boxImg = Art.glyph(BOX_ROWS, { k = { .15, .1, .12 }, w = { .78, .56, .34 }, b = { .6, .4, .22 }, d = { .42, .27, .15 }, g = { .93, .74, .3 }, y = { 1, .93, .6 } })
    V.boxImg.cell = 4
  end
  return V.boxImg
end
function V.stoneArt()
  return Art.get("items/stone")                      -- Codex 그림(2026-12-30_상자승급석)
end
function enemyArt(e)
  if e.rock then return V.wv.rock(e.rock) end
  if e.kind == "box" then return V.boxArt() end
  if e.kind == "boss" then return Art.get("divine/" .. DIVINE[e.dir]) end
  if e.monster then return Art.get(MON[e.kind == "lone" and "large" or "small"][e.animal + 1][e.monster + 1]) end
  return Art.get(R.TIER_DIRS[e.tier] .. "/" .. G.animalIds[e.animal + 1])
end
end

-- 규칙이 남긴 일을 연출로 바꾼다. 소리는 play로 넘긴다
function V.consume(g, play)
  for i = 1, #g.events do
    local e = g.events[i]
    local k = e.kind
    if k == "hit" then                            -- 색 = 강약(강함 청록 · 약함 빨강 · 관련 없음 하양), 크기 = 대장 크게·부하 작게, 치명타 한 단계 크게 + "!"
      -- 2027-01-02 사용자 결정: 강한 속성으로 때리면 숫자와 그 왼쪽 한자가 모두 체력 막대 옆 강한 속성 한자와 같은 색(청록). 약한 속성(상극 당함)이면 둘 다 빨강. 강·약과 관련 없는 속성이면 한자는 하양.
      -- 치명타는 색을 바꾸지 않고(전에는 노랑) 느낌표와 큰 글자로만 알린다
      local rel = e.rel or 0
      local strong = rel > 0
      V.pushDmg(e.c or g, V.number(e.a) .. (e.b and "!" or ""), strong and V.STRONG or rel < 0 and V.WEAK or WHITE, e.b, e.small, e.el, strong and V.STRONG or rel < 0 and V.WEAK or WHITE)
      if not e.small then play("hit") end
    elseif k == "bite" then
      if not R.leadFar(g) or g.animal == 5 then V.motion.struck(g) end      -- 원거리의 bite는 쏜 것이 닿은 때라 몸은 움직이지 않는다
      if not R.leadFar(g) then V.lunge, V.lungeX, V.lungeY = 1, (e.x - g.x) * (g.animal == 6 and g.charge and 2 or 1), (e.y - g.y) * (g.animal == 6 and g.charge and 2 or 1) end      -- 뱀은 서서 뿜고, 달려온 말은 크게 들이받는다
      if not V.sx.hit(g, g, g.animal, e.c, e.b, R.heroTier(g)) then V.fx.add(g.animal, e.x, e.y - e.c.size * .4, R.heroTier(g), ELEMENT[R.element(g.animal) + 1], e.x < g.x and -1 or 1, e.b > 0, false) end
      if e.b > 0 then V.shake = max(V.shake or 0, 4) end
    elseif k == "shoot" then                      -- 쏠 때: 쏜 동물이 살짝 뒤로 밀린다
      if e.a == g then V.motion.struck(g); V.lunge, V.lungeX, V.lungeY = 1, e.c.x < g.x and 28 or -28, 0; play("hit") else V.pv.kick(e.a) end
    elseif k == "heal" then V.pushDmg(g, "+" .. V.number(max(1, e.a)), ELEMENT[1], false, true)      -- 돼지: 때리면 회복
    elseif k == "vineShot" then V.sx.vineShot(g, e.a, e.c) elseif k == "leap" then V.sx.leap(e.x, e.y, e.c) elseif k == "fireRing" then V.sx.ring(e.x, e.y, e.a)      -- 토끼·뱀 스킬
    elseif k == "boom" then if V.sx.boom(g, e.x, e.y, e.a) and not e.a.small then V.shake = max(V.shake or 0, e.a.kind == "mountain" and 10 or 5); play("hit") end      -- 떨어져 터지는 스킬
    elseif k == "orb" then V.sx.orb(e.x, e.y, e.c, e.a) elseif k == "iron" or k == "wallUp" or k == "block" or k == "doorBurst" then V.sx.guard(g, k, e.a); if k == "block" then play("hit") end      -- 원숭이·개
    elseif k == "push" then ring(e.x, e.y, 60, CREAM, .25)      -- 양: 밀어내기
    elseif k == "swing" then e.a.lunge = 1; V.motion.struck(e.a)
    elseif k == "palCast" then                    -- 부하 한 대: 근거리 평타는 몸으로 부딪치기만, 원거리와 스킬(b > 0)은 동물마다 다른 공격 모양(스킬은 크게)
      local p, c = e.a, ELEMENT[e.a.element + 1]
      V.pv.hit(g, p, e.x, e.y, e.c.size, e.b > 0, e.c)          -- 근거리 부하: 부딪치고 튕겨 돌아온다
      if V.sx.hit(g, p, p.animal, e.c, e.b, R.slotGrade(g, p.slot)) then
      elseif e.b > 0 or R.slotFar(g, p.slot) then V.fx.add(p.animal, e.x + (p.slot - 4) * 12, e.y - e.c.size * .45 + (p.slot % 2) * 16, max(1, R.slotGrade(g, p.slot)), c, p.x > e.x and -1 or 1, e.b > 0, true) end
      if e.b > 0 and R.slotFar(g, p.slot) and not R.MOVES[p.animal] then rings[#rings + 1] = { line = true, fx = p.x, fy = p.y - p.lift - 14, x = e.x, y = e.y, c = c, t = 0, life = .25 } end
    elseif k == "shards" then                     -- 확정으로 조각을 얻으면 소리(무엇을 얼마나는 확정 결과 창)
      if e.a > 0 then play("evolve") end
    elseif k == "trade" then V.say(R.HOLY[e.a].name .. " 조각 +" .. e.b); V.cardGlow, V.cardAnimal = 1, 511 + e.a; play("level"); V.list.stale()
    elseif k == "exchange" then V.say(G.animalNames[e.a + 1] .. " " .. R.TIER_NAMES[e.b] .. " 조각 +1"); V.cardGlow, V.cardAnimal = 1, e.b * 100 + e.a; play("level"); V.list.stale()
    elseif k == "holyUp" then V.say(R.HOLY[e.a].name .. " LV " .. e.b); V.cardGlow, V.cardAnimal = 1, 511 + e.a; play("evolve"); V.list.stale()
    elseif k == "obtain" then V.say(R.TIER_NAMES[e.c] .. " " .. G.animalNames[e.a + 1] .. " 얻음!"); V.cardGlow, V.cardAnimal = 1, e.c * 100 + e.a; play("evolve"); V.list.stale()
    elseif k == "open" then V.say("새 칸"); V.slotGlow = 1; play("evolve")
    elseif k == "swap" then V.flash = .5; play("level")
    elseif k == "hurt" then V.pushDmg(g, "-" .. V.number(e.a), RED); V.heroFlash = 1; V.shake = max(V.shake, 4)
    elseif k == "miss" then float("빗나감", e.x, e.y, DIM, 36)
    elseif k == "dodge" then float("회피", e.x, e.y - 130, CREAM, 36)
    elseif k == "gear" then                       -- 떨어지는 아이템(dropview.lua): 솟아올라 땅에 떨어지고 등급 색으로 빛난다. 나에게 닿으면 알림
      local s, q = R.Gear.SLOTS[e.a].name, e.b
      V.drop.add(g, e.x, e.y, q, V.dropArt[e.a], R.Gear.GRADES[q] .. " " .. s, function() V.say(R.Gear.GRADES[q] .. " " .. s); V.flash = .6; play("evolve") end)
    elseif k == "scroll" then local n = e.a; V.drop.add(g, e.x, e.y, 2, V.dropArt.scrolls, "주문서", function() V.gain.push("scrolls", n, V.gainIcon.scrolls); play("level") end)
    elseif k == "stone" then local n = e.a; V.drop.add(g, e.x, e.y, 3, V.dropArt.stones, "승급석", function() V.gain.push("stones", n, V.gainIcon.stones); play("level") end)
    elseif k == "shard" then V.gain.push(V.shardKey[e.a + 1], e.b, V.gainIcon[V.shardKey[e.a + 1]]); V.list.stale()      -- 요일 던전: 잡은 동물의 조각
    elseif k == "weekBonus" then                -- 요일 던전을 다 비운 덤
      local a, t = floor(e.a / 10), e.a % 10
      local s = ("%s %s 조각 %d개"):format(G.animalNames[a + 1], R.TIER_NAMES[t], e.b)
      V.drop.add(g, e.x + 90, e.y + 60, t + 1, V.dropArt["soul" .. R.element(a) + 1], s, function() V.say(s); V.flash = .6; play("evolve") end); V.list.stale()
    elseif k == "kingShard" then                -- 굴의 왕: 영수 조각
      local s = ("%s 영수 조각 %d개"):format(G.animalNames[e.a + 1], e.b)
      V.drop.add(g, e.x, e.y, 5, V.dropArt["soul" .. R.element(e.a) + 1], s, function() V.say(s); V.flash = .6; play("evolve") end)
    elseif k == "luck" then local n = e.a; V.drop.add(g, e.x, e.y, 4, V.dropArt.luck, "다이아", function() V.gain.push("luck", n, V.gainIcon.luck); play("level") end)
    elseif k == "quest" then V.say("의뢰 완료 · 주문서 +" .. e.a); V.gain.push("scrolls", e.a, V.gainIcon.scrolls); play("level")
    elseif k == "gearUp" then V.say(R.Gear.SLOTS[e.a].name .. " +" .. e.b .. " 성공"); play("evolve")
    elseif k == "gearFail" then V.say("강화 실패"); play("down")
    elseif k == "eat" then
      -- 상대가 작아지며 입으로 빨려 든다
      sparks[#sparks + 1] = { art = enemyArt(e.a), size = e.a.size, x = e.x, y = e.y, t = 0, life = .38 }
      rings[#rings + 1] = { follow = true, x = 0, y = 0, r = 80, c = ELEMENT[e.a.element + 1], t = -.25, life = .3 }
      for _ = 1, e.a.kind == "wild" and 9 or e.a.kind == "lone" and 16 or 24 do
        if #sparks < 90 then sparks[#sparks + 1] = { x = e.x + rnd(-40, 40), y = e.y - rnd(0, 70), t = 0, life = .3 + rnd() * .25, c = ELEMENT[e.a.element + 1], r = rnd(4, 9) } end
      end
      local a = e.a.element + 1
      local stat = e.a.gift ~= "power"                       -- 둘 중 하나만 준다
      if stat then V.glow[a] = 1 end
      local over = stat and g.absorb[a] > g.stats.eat.cap            -- 넘쳐서 잠긴 오행: 어느 오행을 먼저 먹을지 알려 준다
      if stat then V.gain.push(a, e.a.gain, V.popIcon[a], over) end          -- 캐릭터 왼쪽에 아이콘 + 초록 숫자
      local w = R.winner(e.a.element) + 1                    -- 속성 공격력: 오행 색 칼
      if not stat then V.gain.push(V.POWER_KEY[w], e.a.gain, V.popIcon[V.POWER_KEY[w]]) end
      if over and (V.noticeTime or 0) <= 0 then V.say(G.elementHanja[g.stats.eat.low] .. " 먼저 먹기") end
      for _ = 1, e.a.kind == "boss" and 7 or e.a.kind == "elite" and 5 or e.a.kind == "lone" and 3 or 1 do V.drop.add(g, e.x, e.y, 1, V.dropArt.gold, nil, nil, true) end      -- 정기(돈)
      V.gulp = 1; play("eat")
    elseif k == "slam" then ring(e.x, e.y, e.a, RED, .4); V.shake = 10; play("chomp")
    elseif k == "level" then float("플레이어 LV " .. e.a, e.x, e.y - V.barBase(g) - 172, ELEMENT[1], 36); V.levelFx.start(); play("level")
    elseif k == "animalLevel" then V.animalUp(g, e, play)      -- 사냥 경험치로 동물 레벨이 올랐다
    elseif k == "evolve" then V.flash = 1; V.shake = 12; V.say(R.TIER_NAMES[R.heroTier(g)] .. " 진화"); play("evolve")
    elseif k == "boss" then V.say(M.REGIONS[e.a].name .. " 신수 포식"); V.shake = 14; play("evolve")
    elseif k == "portal" then V.portal, V.stick = true, nil; play("tap")
    elseif k == "gateOpen" then V.say(M.REGIONS[e.a].name .. " 포탈이 켜졌어요!"); V.flash = .7; V.shake = 12; play("evolve")
    elseif k == "gateShut" then V.say(V.vil.KEEPER[e.a] .. "를 먼저 잡아요"); play("tap")
    elseif k == "arrive" then V.say(M.REGIONS[e.a].name); V.flash = .7; play("level")
    elseif k == "rest" then V.say(M.REGIONS[g.island].name); play("tap")
    elseif k == "sky" then V.say(R.isDay(g) and "낮! 양 동물 공격 +10%" or "밤! 음 동물 공격 +10%")
    elseif k == "era" then V.flash = 1; play("evolve")
    elseif k == "bank" then V.gourd = 1; float("+" .. V.number(e.a), g.x, g.y - 190, GOLD, 48); ring(g.x, g.y - 30, 90, GOLD, .4); play("bank")
    elseif k == "swift" then V.say("걸음 +" .. floor(R.SWIFT * 100 + .5) .. "%"); play("level")
    elseif k == "task" then V.say(V.tv.giftText(e.a, e.b)); V.gain.push(e.a, e.b, V.gainIcon[e.a]); play("evolve")
    elseif k == "rank" then V.say(R.TIER_NAMES[e.c] .. " " .. G.animalNames[e.a + 1] .. " 승급 " .. e.b); V.cardGlow, V.cardAnimal = 1, e.c * 100 + e.a; play("evolve"); V.list.stale()
    elseif k == "dunStart" then V.say(e.a == R.Tasks.WEEK_DUN and "요일 던전" or R.Tasks.DUNGEONS[e.a].name); V.flash = .7; play("level")
    elseif k == "rockStart" then V.say(R.Tasks.rockName(e.a) .. " 깨기!"); V.flash = .5; play("level")
    elseif k == "rockBreak" then                -- 와르르: 바위 조각이 사방으로
      for n = 1, 70 do sparks[#sparks + 1] = { x = e.x + rnd(-190, 190), y = e.y - rnd(0, 380), t = 0, life = .5 + rnd() * .7, c = V.ROCK_BITS[R.Tasks.rockLook(e.a)], r = rnd(8, 22) } end
      for n = 1, 3 do ring(e.x, e.y - 170, 120 + n * 90, CREAM, .3 + n * .12) end
      V.flash, V.shake = .8, 16; V.say(R.Tasks.rockName(e.a) .. "을(를) 깼다!"); play("evolve")
    elseif k == "rockEnd" then if e.b < 1 then V.say(e.c and floor(e.c * 100) .. "% 깼어요! 더 세져서 다시" or "나왔어요") end
    elseif k == "dunEnd" then V.say(e.c and e.c.week and "조각 +" .. e.c.shards .. " · 능력치 +" .. V.number(e.c.gained) or e.a .. "마리 · 경험치 +" .. V.number(e.b)); V.flash = .7; play("evolve")
    elseif k == "found" then V.say("되찾음"); play("bank")
    elseif k == "down" then V.say("호리병 깨짐"); V.shake = 14; play("down") end
  end
  for i = #g.events, 1, -1 do g.events[i] = nil end
end

-- 동물 레벨 업(2027-01-03 사용자 요청): 대장은 큰 이펙트, 소환 동물은 그 동물 자리에서 조그맣게. 스킬이 새로 열리면 알려 준다
function V.animalUp(g, e, play)
  local a, t = g.team[e.a], R.slotGrade(g, e.a)
  if e.a == 1 then float("LV " .. e.b, g.x, g.y - V.barBase(g) - 128, GOLD, 36); V.levelFx.start(); play("level")
  else
    for i = 1, #g.pals do
      local p = g.pals[i]
      if p.slot == e.a then local x, y = V.pv.at(p); float("LV " .. e.b, x, y - 92, GOLD); V.levelFx.startPal(p.slot); play("bank") end
    end
  end
  for lv = e.c + 1, e.b do
    if R.milestone(t, lv) == "open" then V.say(G.animalNames[a + 1] .. " 새 스킬!") end
  end
  V.list.stale()
end

local TIMERS = { "lunge", "heroFlash", "gulp", "gourd" }
function V.update(g, dt)
  V.time, V.dt = V.time + dt, dt
  V.motion.update(dt)
  if g then Board.update(g, dt, V.panel); V.sky.update(g, dt); g.barDrop = V.barDrop(g) end
  fade(floats, dt, .8); fade(sparks, dt); fade(rings, dt); V.dmgUpdate(dt); V.fx.update(dt); V.levelFx.update(dt); V.sx.update(g, dt); V.drop.update(g, dt); if g then V.dv.warm(g) end
  if V.sx.jolt then V.shake, V.sx.jolt = max(V.shake, V.sx.jolt), nil end
  V.shake = max(0, V.shake - 30 * dt)
  if g then V.ringA = (g.moving or g.down > 0) and max(0, (V.ringA or 0) - dt / V.RING_OUT) or min(1, (V.ringA or 0) + dt / V.RING_IN) end      -- 사거리 원: 멈추면 나타나고 걸으면 바로 사라진다
  V.noticeTime = max(0, V.noticeTime - dt)
  for i = 1, #TIMERS do local k = TIMERS[i]; V[k] = max(0, (V[k] or 0) - 6 * dt) end
  V.flash = max(0, (V.flash or 0) - 1.4 * dt)
  for i = 1, 5 do V.glow[i] = max(0, V.glow[i] - 2.5 * dt) end
  V.cardGlow = max(0, (V.cardGlow or 0) - 1.5 * dt); V.slotGlow = max(0, (V.slotGlow or 0) - .7 * dt)
  if g then
    for i = 1, #g.near do local e = g.near[i]; if e.lunge then e.lunge = e.lunge > 0 and e.lunge - 5 * dt or nil end end
    V.pv.update(g, dt)
    if g.animal == 3 then V.bugs.update(g.x, g.y, g.face > 0, dt) end
    V.gain.update(dt, V.blocked(g))
    if g.moving then V.hint = false end
    V.run(g, dt)
  end
end

-- ── 섬 땅 ──
-- 섬 모양은 바뀌지 않으므로 부채꼴 메시로 한 번만 만든다(가운데가 0,0)
local islands, shades = {}, {}
local function buildIslands()
  for i = 1, 6 do
    local v = { { 0, 0 } }
    for k = 0, M.SHORE do
      local a = k / M.SHORE * 2 * pi
      v[#v + 1] = { cos(a) * M.shore[i][k + 1], sin(a) * M.shore[i][k + 1] }
    end
    islands[i] = lg.newMesh(v, "fan", "static")
    -- 지도용 음영: 왼쪽 위는 밝게, 오른쪽 아래는 어둡게
    local s = { { 0, 0, 0, 0, 1, 1, 1, 0 } }
    for k = 2, #v do
      local x, y = v[k][1], v[k][2]
      local lit = (-x * .6 - y * .8) / sqrt(x * x + y * y)
      s[k] = lit > 0 and { x, y, 0, 0, 1, 1, .85, .3 * lit } or { x, y, 0, 0, 0, 0, .08, -.5 * lit }
    end
    shades[i] = lg.newMesh(s, "fan", "static")
  end
end
local function strip(i, grow, c)                  -- grow: 물가에서 바깥으로 넓히는 폭
  local k = 1 + grow / M.RADIUS
  color(c); lg.draw(islands[i], M.center[i].x, M.center[i].y, 0, k, k)
end
function V.landStencil() strip(V.stencilIsle, 0, V.tiles.base[V.stencilIsle]) end
-- 섬 장식 그림(assets/art/field): 큰 장식 4종은 발 위치 순서로, 작은 무늬 6종은 땅에 깔아 그린다
local ISLES = { "wood", "fire", "earth", "metal", "water", "town" }   -- 6: 배꽃 마을(작은 무늬·지형물은 목 섬 것을 빌림)
local BIG = {
  { "pine", "cherry-s", "oak", "mossrock", "pine-s", "bamboo", "cherry", "stump", "oak-s", "mossrock-s" },
  { "rock", "charpine", "basalt-s", "vent", "deadtree", "obsidian", "crystal-s", "deadtree-s", "rock-s", "basalt", "deadtree-s", "crystal" },   -- 화: 잎 있는 나무는 숯 소나무 하나
  { "mound", "boulder-s", "reed", "menhir-s", "dolmen", "boulder", "menhir", "mound", "boulder-s", "dolmen", "menhir-s" },   -- 토: 나무 없음
  { "menhir", "goldore", "crystal-s", "sword", "menhir-s", "goldore", "crystal", "sword", "menhir", "goldore", "crystal-s" },   -- 금: 눈 덮인 소나무·서리 나무는 뺌
  { "lotus1", "reed-s", "lotus2", "bluerock-s", "lotus1", "reed", "shellrock-s", "lotus3", "lotus1", "bluerock-s", "lotus2", "reed-s" },   -- 수: 하늘빛 연못에 연꽃(2027-01-02 사용자 결정. 붉은 산호와 연못 속 작은 못은 뺌)
  { "pear", "pear-s", "bush", "rock", "pear-s", "bush", "pear", "rock", "bush", "pear-s" } }   -- 배꽃 마을: 배나무·꽃덤불·이끼 바위만(2027-01-02 중세 소품은 뺌)
local FOREST_TREES = {
  { "forest-l", "forest-m", "forest-l", "forest-s", "forest-m", "oak" },
  { "burnt1", "burnt2", "burnt3", "burnt4", "deadtree", "burnt1", "burnt3", "deadtree-s", "burnt2", "burnt4", "burnt1", "forest-m" }, {}, {}, {}, { "pear", "pear", "pear-s", "bush", "pear", "pear-s" } }   -- 배꽃 마을: 길 둘레 밖을 막는 배나무 숲(2026-12-30)   -- 목은 숲 나무, 화는 앙상하게 불탄 나무(잎 있는 건 12그루에 1그루), 토·금·수는 숲 없음(M.WOODED, 2026-12-29 사용자 결정)
local MARKS = {   -- 지형물(2026-12-29 Codex 합본): 큰 것 둘 + 바닥 무늬 하나. 갈라진 땅·금모래는 바닥에서 보이게 다시 칠한 2번(Claude)
  { "shrinetree", "pavilion", "flowers" }, { "lavapool", "burntshrine", "cracked2" }, { "cairn", "mudwall", "gravel" },
  { "goldbell", "stele", "goldsand2" }, { "bridge", "well", "lotus4" }, { "shrinetree", "pavilion", "flowers" } }
local PROPS, DETAILS, HOUSE_ART = {}, {}, {}
for i = 1, 6 do
  PROPS[i], DETAILS[i], HOUSE_ART[i] = {}, {}, i == 6 and "town/choga" or "field/house-" .. ISLES[i]
  for k = 1, #BIG[i] do PROPS[i][k] = i == 6 and "town/" .. BIG[i][k] or "field/" .. ISLES[i] .. "-" .. BIG[i][k] end
  local d = i == 6 and "wood" or ISLES[i]
  for k = 1, 6 do DETAILS[i][k] = i == 5 and "field/water-" .. ({ "lotus5", "d2", "lotus4", "d2", "lotus5", "d2" })[k] or "field/" .. d .. "-d" .. k end    -- 수 섬은 연꽃과 연잎만 떠 있다
  PROPS[i].marks, DETAILS[i].flat = { "field/" .. d .. "-" .. MARKS[i][1], "field/" .. d .. "-" .. MARKS[i][2] }, i == 6 and "field/town-petals" or "field/" .. d .. "-" .. MARKS[i][3]
  PROPS[i].trees = {}                                                       -- 숲에 쓰는 나무만
  for k = 1, #FOREST_TREES[i] do local n = FOREST_TREES[i][k]; PROPS[i].trees[k] = i == 6 and "town/" .. n or "field/" .. ISLES[i] .. "-" .. n end
end
local props, propCount = {}, 0                   -- 이번 화면의 큰 장식(표 재사용)
local SHADE_K = .72                               -- 그림자 = 섬 바닥색 × .72(반투명 대신 단색, 2026-12-30)
local function shadow(a, x, y, k)
  local c, w = V.shadeColor, (a.ow or a.w) * (k or 1)
  if c then lg.setColor(c) else lg.setColor(0, 0, 0, .2) end
  lg.ellipse("fill", x, y - 2, w * .95, max(6, w * .24))
end
local function still(a, x, y, flip) Art.stand(a, x, y, Art.fixed(a, 0), flip) end
-- 내 동물이 뒤에 가려지면 비쳐 보이게
local function drawProp(g, o)
  local a, k = o.prop, o.scale or 1                 -- 그림자는 땅 캔버스에 PROPS.add 때 칠했다
  local hidden = o.y > g.y and o.y - g.y < (a.oh or a.h) * 2 * k and abs(o.x - g.x) < (a.ow or a.w) * k + 30
  lg.setColor(1, 1, 1, hidden and .5 or 1)
  if k == 1 then still(a, o.x, o.y, o.flip) else Art.stand(a, o.x, o.y, Art.fixed(a, 0) * k, o.flip) end
end
-- ── 지형 그리기: 땅 무늬 → 길 → 못 → 언덕 ──
-- 모양(M.blob)은 메시로 한 번만 만든다. 색은 섬마다: 무늬 a·b 바탕, 언덕 {절벽 밝은 띠, 절벽 어두운 띠, 윗면 가장자리, 윗면}, 못 {둑, 깊은 곳, 겉, 반짝임}
local RELIEF = {
  { a = { .4, .6, .36 }, b = { .24, .41, .31 }, hill = { { .47, .37, .25 }, { .38, .29, .21 }, { .55, .74, .42 }, { .39, .58, .37 } }, lake = { { .52, .46, .3 }, { .13, .36, .47 }, { .2, .5, .6 }, { .7, .9, .92 } } },
  { a = { .33, .23, .23 }, b = { .45, .22, .17 }, hill = { { .34, .2, .2 }, { .24, .14, .16 }, { .5, .3, .26 }, { .4, .24, .22 } }, lake = { { .2, .11, .12 }, { .78, .2, .08 }, { .95, .42, .12 }, { 1, .82, .32 } } },
  { a = { .52, .5, .46 }, b = { .76, .73, .67 }, hill = { { .5, .47, .43 }, { .4, .38, .35 }, { .78, .76, .7 }, { .65, .62, .57 } }, lake = { { .48, .46, .42 }, { .25, .45, .45 }, { .35, .58, .55 }, { .85, .93, .8 } } },
  { a = { 1, .93, .62 }, b = { .66, .52, .26 }, hill = { { .7, .56, .26 }, { .56, .43, .2 }, { .98, .91, .64 }, { .88, .76, .44 } }, lake = { { .72, .6, .32 }, { .26, .48, .66 }, { .46, .7, .82 }, { 1, .9, .5 } } },
  { a = { .47, .76, .89 }, b = { .58, .85, .94 }, hill = { { .62, .53, .38 }, { .48, .4, .3 }, { .68, .84, .52 }, { .52, .72, .44 } }, lake = { { .7, .8, .76 }, { .16, .42, .72 }, { .3, .62, .88 }, { .85, .96, 1 } } },
  { a = { .6, .75, .5 }, b = { .46, .6, .4 }, hill = { { .52, .42, .3 }, { .42, .33, .24 }, { .64, .79, .54 }, { .53, .69, .43 } }, lake = { { .6, .52, .38 }, { .2, .48, .62 }, { .31, .63, .73 }, { .8, .94, .95 } } },
}
local function buildRelief()
  local function mesh(f)
    local v = { { 0, 0 } }
    for k = 0, 72 do local a = k / 72 * 2 * pi; local r = M.blob(f, a); v[#v + 1] = { cos(a) * r, sin(a) * r * M.SQUASH } end
    f.mesh = lg.newMesh(v, "fan", "static")
  end
  for i = 1, 5 do
    for _, f in ipairs(M.hills[i]) do mesh(f) end
    for _, f in ipairs(M.lakes[i]) do if not f.crater then mesh(f) end end
    for n, f in ipairs(M.patches[i]) do
      mesh(f)
      f.marks = {}                                -- 무늬 위의 잔 표시: x, y, 종류
      for k = 1, floor(f.r / 11) do
        local a, d = (k * 2.39996 + n) % (2 * pi), sqrt((k - .5) / floor(f.r / 11)) * .9
        local r = M.blob(f, a) * d
        f.marks[#f.marks + 1] = floor(cos(a) * r); f.marks[#f.marks + 1] = floor(sin(a) * r * M.SQUASH); f.marks[#f.marks + 1] = (k * 7 + n * 3) % 11
      end
    end
  end
end
local function seen(g, f, up) return abs(f.x - g.x) < f.r * 1.3 + 380 and f.y - g.y < f.r + 680 + (up or 0) and g.y - f.y < f.r + 660 end
local FLOWERS = { { .97, .8, .35 }, { .95, .55, .65 }, { .93, .93, .97 } }
-- 못: 둑 → 깊은 곳 → 겉 물결. 용암은 꿈틀거리며 빛난다. up: 분화구가 놓인 높이
local function lake(i, f, mesh, k, up)
  local c, x, y = RELIEF[i].lake, f.x, f.y - up
  color(c[1]); lg.draw(mesh, x, y, 0, k * 1.07, k * 1.07)
  lg.setColor(c[1][1] * .6, c[1][2] * .6, c[1][3] * .6); lg.draw(mesh, x, y, 0, k, k)
  color(c[2]); lg.draw(mesh, x, y + 8, 0, k * .97, k * .95)
  local wave = .02 * sin(V.time * 1.6 + f.p)
  color(c[3]); lg.draw(mesh, x, y + 10, 0, k * (.8 + wave), k * (.78 + wave))
  local n = max(3, floor(f.r * k / 60))
  for j = 1, n do
    local a = j * 2.4 + f.p
    local r = f.r * k * .7 * sqrt(j / n)
    local px, py = x + cos(a) * r, y + 10 + sin(a) * r * M.SQUASH + sin(V.time * 1.3 + j) * 4
    if i == 2 then color(c[4], .5 + .4 * sin(V.time * 2 + j * 2)); lg.ellipse("fill", px, py, 14 + j % 3 * 8, 6 + j % 3 * 3)
    else color(c[4], .35 + .3 * sin(V.time * 1.8 + j * 2)); lg.rectangle("fill", px - 16, py, 32, 4); lg.rectangle("fill", px + 4, py + 8, 18, 3) end
  end
end
local function hill(i, f)
  local c = RELIEF[i].hill
  lg.setColor(V.shadeColor); lg.draw(f.mesh, f.x, f.y + 16, 0, 1.02, 1.02)
  for t = 1, f.tiers do
    local k, base = 1 - (t - 1) * (1 - M.FLOOR), f.y - (t - 1) * M.LIFT
    if t > 1 then color(c[2]); lg.draw(f.mesh, f.x, base + 12, 0, k * 1.03, k * 1.03) end
    for up = 0, M.LIFT - 4, 4 do color(c[(up / 4 + t) % 4 < 1 and 2 or up < 10 and 2 or 1]); lg.draw(f.mesh, f.x, base - up, 0, k, k) end      -- 절벽: 흙·바위 켜
    color(c[3]); lg.draw(f.mesh, f.x, base - M.LIFT, 0, k, k)
    local inner, light = k - 12 / f.r, (t - 1) * .035
    lg.setColor(c[4][1] + light, c[4][2] + light, c[4][3] + light); lg.draw(f.mesh, f.x, base - M.LIFT + 2, 0, inner, inner)
  end
  if f.crater then lake(i, f, f.mesh, .4 * .92, M.LIFT * f.tiers) end
end
-- 그 자리의 그림 높이
local function lift(i, x, y) return M.tier(i, x, y) * M.LIFT end
-- 층을 오르내릴 때 부드럽게: o에 지금 높이를 기억한다
local function rise(o, i, x, y)
  local to = lift(i, x, y)
  local z = o.riseZ or to
  z = z + (to - z) * min(1, (V.dt or .016) * 14)
  if abs(to - z) < 1 then z = to end
  o.riseZ = z
  return floor(z / 2 + .5) * 2
end
-- 자리마다 늘 같은 0..1 값(규칙적인 무늬가 보이지 않게 잘 섞인다)
local function hash(a, b, c) local v = sin(a * 127.1 + b * 311.7 + c * 74.7) * 43758.5453; return v - floor(v) end
local function nearGate(i, x, y)                 -- 건너가기 포탈 터와 그 앞은 비워 둔다
  for n = 1, #M.gates[i] do local s = M.gates[i][n]; if (x - s.x) ^ 2 + (y - s.y) ^ 2 < 240 ^ 2 then return true end end
end
-- 장식 하나를 이번 화면 목록에 넣는다(표 재사용) · 길·못에서 r만큼 비었는지
function PROPS.add(a, x, y, flip, up)
  propCount = propCount + 1
  local o = props[propCount] or {}
  props[propCount] = o
  o.prop, o.x, o.y, o.flip, o.z, o.scale = a, x, y, flip, up * M.LIFT, 1
  shadow(a, x, y - o.z)                           -- 땅 캔버스에 그림자
  return o
end
-- 지형물(기와집·무너진 다리 등): 섬마다 두 가지를 하나씩만, 정해진 자리에 3배로 크게(2026-12-30 사용자 결정. 그림이 이미 3배 크기)
-- 자리는 처음 한 번 찾는다: 평평하고, 길·못·쉼터·건너가기 포탈에서 넉넉히 떨어지고, 둘이 서로 멀리
PROPS.MARK_SCALE = 1                              -- 그림 자체를 3배 칸으로 다시 만들어(2026-12-30) 픽셀 크기가 다른 장식과 같다
PROPS.spots = {}
function PROPS.findSpots(i, nearGateF)
  local c, far = M.center[i], M.extent[i]
  local spots = {}
  for n = 1, 2 do
    local ang = .6 + (n - 1) * pi
    local tx, ty = c.x + cos(ang) * far * .45, c.y + sin(ang) * far * .45
    local best, bestD
    for gy = -12, 12 do
      for gx = -12, 12 do
        local x, y = floor(tx + gx * 90), floor(ty + gy * 90)
        local d = (x - tx) ^ 2 + (y - ty) ^ 2
        if (not bestD or d < bestD) and M.inside(i, x, y, 320) and not M.safeAt(i, x, y, 360) and not nearGateF(i, x, y) and not M.nearDoor(i, x, y, 720) then
          local up = M.tier(i, x, y)
          local flat = up == M.tier(i, x - 260, y) and up == M.tier(i, x + 260, y) and up == M.tier(i, x, y - 120) and up == M.tier(i, x, y + 60)
          local other = spots[1] and ((x - spots[1][1]) ^ 2 + (y - spots[1][2]) ^ 2) < 1400 ^ 2
          if flat and not other and PROPS.clear(i, x, y, 280) and PROPS.footClear(i, x, y, n) then best, bestD = { x, y, up }, d end
        end
      end
    end
    spots[n] = best or false
  end
  PROPS.spots[i] = spots
end
-- 그림이 차지하는 네모 전체(+여백 30)에 길·못이 하나도 없어야 한다(2026-12-30 사용자 요청: 큰 지형물은 길 위에 두지 않는다)
function PROPS.footClear(i, x, y, n)
  local a = Art.get(PROPS[i].marks[n])
  local w, h = a.w * Art.PIXEL * PROPS.MARK_SCALE / 2 + 30, a.h * Art.PIXEL * PROPS.MARK_SCALE + 30
  for py = y + 30, y - h, -40 do
    for px = x - w, x + w, 40 do
      if M.onRoad(i, px, py) or M.lakeAt(i, px, py, 0) then return false end
    end
  end
  return true
end
function PROPS.nearMark(i, x, y)                 -- 큰 지형물 둘레에는 다른 장식을 두지 않는다
  local sp = PROPS.spots[i]
  if not sp then return false end
  for n = 1, 2 do local m = sp[n]; if m and abs(x - m[1]) < 320 and y > m[2] - 580 and y < m[2] + 60 then return true end end
  return false
end
function PROPS.clear(i, x, y, r) return not M.onRoad(i, x - r, y) and not M.onRoad(i, x + r, y) and not M.onRoad(i, x, y - r * .5) and not M.onRoad(i, x, y + r * .5) and not M.lakeAt(i, x, y, r) end
local function ground(g)
  local i = g.island
  color(LANDS[i][4]); lg.rectangle("fill", g.x - 440, g.y - 720, 880, 1520)
  lg.setLineWidth(3)
  for cy = floor((g.y - 700) / 90), floor((g.y + 740) / 90) do             -- 물결
    for cx = floor((g.x - 420) / 170), floor((g.x + 420) / 170) do
      local x = cx * 170 + cy % 2 * 80 + sin(V.time * .8 + cy) * 16
      local sea = LANDS[i][4]; lg.setColor(sea[1] * .7 + .3, sea[2] * .7 + .3, sea[3] * .7 + .3); lg.arc("line", "open", x, cy * 90, 22, pi * 1.2, pi * 1.8)
    end
  end
  -- 바다 건너 이웃 섬과 그 사이 징검돌
  for n = 1, i == M.TOWN and 0 or 2 do
    local s = M.gates[i][n]
    if abs(s.x - g.x) < 2600 and abs(s.y - g.y) < 2600 then
      local ox, oy = M.offset(i, s.to)
      lg.push(); lg.translate(ox, oy); strip(s.to, 62, { .8, .9, .92 }); strip(s.to, 42, { .87, .79, .58 }); strip(s.to, 0, V.tiles.base[s.to]); lg.pop()
    end
  end
  for j = 1, 6 do                                -- 가운데 마을 ↔ 다섯 섬도 바다 건너 보인다
    if j ~= i and (i == M.TOWN or j == M.TOWN) then
      local ox, oy = M.offset(i, j)
      local c = M.center[j]
      if abs(c.x + ox - g.x) < M.extent[j] + 900 and abs(c.y + oy - g.y) < M.extent[j] + 1200 then
        lg.push(); lg.translate(ox, oy); strip(j, 62, { .8, .9, .92 }); strip(j, 42, { .87, .79, .58 }); strip(j, 0, V.tiles.base[j]); lg.pop()
      end
    end
  end
  strip(i, 62 + 8 * sin(V.time * 1.4), { .8, .9, .92 })          -- 물거품
  strip(i, 42, { .87, .79, .58 })                                -- 모래톱
  V.stencilIsle = i; lg.stencil(V.landStencil, "replace", 1); lg.setStencilTest("greater", 0)               -- 땅 타일은 섬 모양 안에만
  V.tiles.time = V.time; (V.fine.has(i) and V.fine or V.tiles).draw(i, g.x - 520, g.y - 780, g.x + 520, g.y + 1120); lg.setStencilTest()
  local size = 150
  propCount = 0
  local x0, x1, y0, y1 = floor((g.x - 460) / size), floor((g.x + 460) / size), floor((g.y - 720) / size), floor((g.y + 1060) / size)
  for n = 1, #M.gates[i] do                       -- 건너가기 포탈 터와 바다로 이어지는 징검돌
    local s = M.gates[i][n]
    if abs(s.x - g.x) < 1500 and abs(s.y - g.y) < 1800 then
      if V.fine.has(i) and i ~= M.TOWN then V.fine.disc("deck", s.x, s.y, .66)
      else color(LANDS[i][5]); lg.ellipse("fill", s.x, s.y, 150, 118); color(LANDS[i][6]); lg.ellipse("fill", s.x, s.y, 134, 104) end
      local on = R.gateOpen(g, i, s)
      for k = 1, floor((s.far - 320) / 88) do
        local d = 130 + k * 88
        local x, y = s.x + s.dx * d + sin(k * 2.3) * 12, s.y + s.dy * d + cos(k * 1.7) * 8
        lg.setColor(V.seaShade); lg.ellipse("fill", x, y + 10, 36, 22); lg.setColor(.42, .44, .5); lg.ellipse("fill", x, y + 6, 34, 20)
        lg.setColor(.66, .68, .72); lg.ellipse("fill", x, y, 34, 20); if on then lg.setColor(.3, .66, 1, .45 + .35 * sin(V.time * 3 - k * .7)); lg.ellipse("fill", x, y, 20, 11) end      -- 켜진 포탈의 징검돌은 푸른 빛이 건너간다
      end
    end
  end
  for k = 1, #M.hills[i] do local f = M.hills[i][k]; if seen(g, f, 100) then hill(i, f) end end
  -- 장식(2026-12-29): 숲 잡음(M.forest)이 큰 곳은 나무가 겹겹이 뭉친 숲, 가장자리는 작은 나무, 빈터는 장식이 드물다
  local list, trees, add, clear = PROPS[i], PROPS[i].trees, PROPS.add, PROPS.clear
  for cy = y0, y1 do
    for cx = x0, x1 do
      local h = hash(cx, cy, i + 20)
      local x, y = (cx + .15 + .7 * hash(cx, cy, 21)) * size, (cy + .15 + .7 * hash(cx, cy, 22)) * size
      if M.inside(i, x, y, 70) and not M.safeAt(i, x, y, 50) and not nearGate(i, x, y) and not (i == M.TOWN and PROPS.nearHouse(x, y)) and not PROPS.nearMark(i, x, y) and not M.nearCave(i, x, y) then
        local up, flip = M.tier(i, x, y), hash(cx, cy, 23) < .5
        local flat = up == M.tier(i, x - 50, y) and up == M.tier(i, x + 50, y) and up == M.tier(i, x, y + 24) and up == M.tier(i, x, y - 24)
        local wood = i == M.TOWN and (M.townDeep(x, y) and 1 or 0) or M.WOODED[i] and M.forest(i, x, y) or 0   -- 마을: 울타리 바깥 먼 곳은 배나무 숲
        if flat and wood > M.FOREST and clear(i, x, y, 90) then          -- 숲: 짙은 덤불 바닥 + 큰 나무 둘
          color(LANDS[i][3]); lg.ellipse("fill", x, y - up * M.LIFT, 120, 70)
          local n = #trees
          add(Art.field(trees[(cx * 3 + cy * 5) % n + 1]), x, y, flip, up)
          if h < .8 then
            local x2, y2 = x + (hash(cx, cy, 24) - .5) * 120, y + size * .5
            if clear(i, x2, y2, 80) then add(Art.field(trees[(cx * 7 + cy * 2 + 1) % n + 1]), x2, y2, not flip, up) end
          end
        elseif flat and wood > M.FOREST - .15 and h < .7 and clear(i, x, y, 60) then   -- 숲 가장자리: 작은 나무(2026-12-30 더 빽빽하게)
          add(Art.field(trees[(cx + cy * 3) % #trees + 1]), x, y, flip, up)
        elseif flat and h < .2 and clear(i, x, y, 60) then                           -- 빈터: 바위·나무(2026-12-30 두 배로)
          add(Art.field(list[(cx + cy * (#list == 11 and 4 or 3)) % #list + 1]), x, y, flip, up)
        elseif flat and i ~= M.TOWN and h >= .24 and h < .62 and not M.onRoad(i, x - 30, y) and not M.onRoad(i, x + 30, y) and not M.lakeAt(i, x, y, 30) then
          lg.setColor(1, 1, 1); still(Art.field(h < .27 and DETAILS[i].flat or DETAILS[i][(cx * 2 + cy * 3) % 6 + 1]), x, y - up * M.LIFT, flip)
        end
      end
    end
  end
  PROPS.marksIn(g)                                 -- 큰 지형물 둘(섬마다 하나씩, 그림자는 땅에)
  if i == M.TOWN then V.vil.shade(g, V.shadeColor or INK) end         -- 울타리·집 그림자
end

-- 큰 지형물 둘을 이번 화면 목록에 넣는다(화면 근처일 때만)
function PROPS.marksIn(g)
  local i = g.island
  if i == M.TOWN then return end                    -- 가운데 마을엔 큰 지형물이 없다
  if not PROPS.spots[i] then PROPS.findSpots(i, nearGate) end
  for n = 1, 2 do
    local m = PROPS.spots[i][n]
    if m and abs(m[1] - g.x) < 900 and m[2] - g.y > -620 and m[2] - g.y < 1300 then
      PROPS.add(Art.field(PROPS[i].marks[n]), m[1], m[2], n == 2, m[3])
    end
  end
end
function V.markSpot(i, n) if not PROPS.spots[i] then PROPS.findSpots(i, nearGate) end; return PROPS.spots[i][n] end   -- 스크린샷·시험용
-- 포탈: 돌문 그림 앞에 다섯 기운이 피어오른다
local function portal(x, y)
  local a = Art.field(V.inTown and "town/portal" or "field/portal")
  shadow(a, x, y); lg.setColor(1, 1, 1); still(a, x, y)
  for k = 1, 5 do
    local t = V.time * 1.3 + k * pi * .4
    local up = (V.time * .6 + k * .2) % 1
    color(ELEMENT[k], 1 - up); lg.circle("fill", x + cos(t) * 44, y - 6 + sin(t) * 10 - up * 110, 7 * (1 - up * .6))
  end
end
-- 장승 한 쌍: 쉼터 표시(하나는 뒤집어 마주 보게)
local function totem(x, y, flip)
  local a = Art.field("field/jangseung")
  shadow(a, x, y); lg.setColor(1, 1, 1); still(a, x, y, flip)
end
function PROPS.nearHouse(x, y) return V.vil.nearHouse(x, y) end      -- 집 자리는 townview.lua
local function yard(g)
  local i = g.island
  for k = 1, #M.safe[i] do
    local s = M.safe[i][k]
    if abs(s.x - g.x) < 900 and abs(s.y - g.y) < 1300 then
      if i == M.TOWN then return elseif V.fine.has(i) then V.fine.disc("deck", s.x, s.y, s.r / 220); else      -- 배꽃 마을 마당은 길과 함께 그린다(fineland.lua)
      lg.setColor(V.shadeColor); lg.circle("fill", s.x, s.y + 8, s.r + 6, 72)
      lg.setColor(.71, .58, .4); lg.circle("fill", s.x, s.y, s.r, 72)
      lg.setColor(.79, .67, .48); lg.circle("fill", s.x, s.y, s.r - 18, 72)
      color(ELEMENT[i] or GOLD); lg.setLineWidth(8); lg.circle("line", s.x, s.y, s.r - 34, 72) end
    end
  end
end
-- ── 움직이는 것들: 발 위치(y) 순서로 그린다 ──
local order = {}
local function byFoot(a, b) return (a.sortY or a.y) < (b.sortY or b.y) end   -- sortY: 소환 동물은 내 동물보다 먼저(밑에) 그린다
local gates = { { gate = true }, { gate = true }, { gate = true } }
local crossings = {}
for k = 1, 5 do crossings[k] = { cross = true } end
local totems = { { totem = true }, { totem = true }, { totem = true }, { totem = true } }
local function drawEnemy(g, e)
  if e.rock then return V.wv.drawRock(g, e, V.dt or 0) end
  local s = e.born * (2 - e.born)
  lg.setColor(0, 0, 0, .25); Art.oval(e.x, e.y, e.size * .38 * s, e.size * .11 * s)
  if e.kind == "elite" then color(GOLD, .7); Art.oval(e.x, e.y, e.size * .5, e.size * .17, 1)
  elseif e.kind == "lone" then color(RED, .75); Art.oval(e.x, e.y, e.size * .5, e.size * .17, 1) end   -- 센 요괴
  local l = e.lunge and max(0, e.lunge) or 0
  local art, turned = enemyArt(e), false
  if e.kind ~= "boss" and e.kind ~= "box" and not e.monster then art, turned = lookArt(e.tier, e.animal + 1, lookOf(e, e.x, e.y)) end
  local walks = e.moved or e.stroll
  local bob = walks and abs(sin(V.time * 9 + e.hx)) * 7 or 0
  local act = not e.monster and e.kind ~= "boss" and e.kind ~= "box" and V.motion.foe(e, e.tier)
  if act then art, turned, bob = act, false, 0
  elseif walks and art.walk then               -- 다리가 있는 픽셀 동물: 걷기 프레임 + 1칸 들썩임
    local t = V.time * (e.slow > 0 and .5 or 1) + e.hx % 7
    bob = floor(t * 10) % 2 == 1 and Art.PIXEL or 0
    art = Art.step(art, t)
  end
  if e.slow > 0 then lg.setColor(.6, .8, 1) else lg.setColor(1, 1, 1) end
  Art.stand(art, e.x + l * e.face * 24, e.y - bob, Art.fixed(art, e.size) * s * ((e.king or e.gate) and 2 or 1), e.face > 0 and not turned, 1, 1 + .02 * sin(V.time * 4 + e.hx))
end
-- 어그로 게이지(2027-01-02 사용자 결정): 체력 막대 바로 아래 가는 막대. 나에게 맞서는 동안 주황(범위 밖이면 닳으며 깜빡), 포기하고 집으로 가는 동안 회색으로 다시 찬다. 평소에는 안 보인다
function V.aggroBar(e, x, y, w)
  if not (e.mad or e.give) or e.dead > 0 then return end
  local v = max(0, min(1, e.aggro or 1))
  lg.setColor(0, 0, 0); lg.rectangle("fill", x - 4, y - 4, w + 8, 14)
  lg.setColor(.2, .18, .22); lg.rectangle("fill", x, y, w, 6)
  if e.give then lg.setColor(.62, .64, .7) elseif v < .999 and floor(V.time * 8) % 2 == 0 then lg.setColor(1, .86, .5) else lg.setColor(1, .6, .16) end
  lg.rectangle("fill", x, y, floor(w * v / 2 + .5) * 2, 6)
end
-- 체력 막대·글자는 픽셀 화면 위에 원래 해상도로 얹는다
local function enemyTop(g, e)
  if e.rock then return end                        -- 바위의 체력은 위쪽 큰 막대로
  local top = e.y - e.size - 52
  do                                             -- 상대 체력은 언제나 빨간색
    -- 크기(2026-12-30 사용자 결정): 내 동물·몬스터·상자 모두 같은 막대(V.BAR_W × 24, 테두리 4, 숫자 18px). 우두머리·신수만 몸 크기에 맞춰 길게
    local w = V.barW(e)
    hpBar(e.x - w / 2, top - 10, w, 24, e.hp / e.maxHp, RED, hpText(e), true)
    V.aggroBar(e, e.x - w / 2, top + 18, w)
    if not V.stacks[e] then V.gainMark(e, e.x - w / 2 - 6, top - 40) end      -- 잡으면 오르는 능력치: 체력 막대 위 왼쪽에 숫자 + 오행 아이콘. 피해 숫자가 뜨는 동안은 자리를 비켜 준다
    if not e.town then V.matchup(e, e.x + w / 2 + 13, top - 10) end   -- 배꽃 마을 상대는 강·약 없음                -- 체력 막대 바로 오른쪽(한자 가운데 = 체력 숫자 가운데): 이 상대에게 강한 오행(청록)·약한 오행(빨강)
  end
  -- 화남·위험 표시는 막대 왼쪽 옆에: 막대 바로 위는 피해 숫자 자리다(2027-01-02 사용자 결정)
  local side = e.x - V.barW(e) / 2 - 24
  if (e.rage or 0) > 40 then outlined("!!", side - 42, top - 18 - floor(abs(sin(V.time * 8)) * 3) * 2, 50, "center", 36, RED) end   -- 화남(우두머리·신수): 빨라지는 중
  -- 위험 표시: 몇 대 못 버티는 상대
  if e.kind ~= "boss" and g.stats.hp < e.atk * 7 then
    color(INK); lg.circle("fill", side, top + 2, 15); color(RED); lg.circle("fill", side, top + 2, 12)
    color(CREAM); lg.rectangle("fill", side - 2, top - 6, 4, 10); lg.rectangle("fill", side - 2, top + 6, 4, 4)
  end
end
-- 잡으면 얻는 오행 능력치(숫자 + 아이콘 icons/stat-*.png, Codex 2026-12-30). 아이콘 파일이 없으면 오행 한자를 그 색으로 쓴다
V.POWER_KEY = { "power1", "power2", "power3", "power4", "power5" }
V.GAIN_ICON = { "icons/stat-wood", "icons/stat-fire", "icons/stat-earth", "icons/stat-metal", "icons/stat-water" }
function V.gainMark(e, x, y)
  if not e.label then e.label = tostring(e.gain) end
  -- 숫자는 체력 막대 숫자와 같은 글꼴·테두리(숫자 18px), 아이콘은 숫자+테두리 높이(22px)로 미리 줄인 그림을 1배로: 위아래 길이를 맞추고 바로 붙인다
  local w = V.barFont:getWidth(e.label)
  V.boldOutlined(e.label, x, y, w + 8, "left", CREAM, V.barFont)
  local k = e.element + 1
  if e.gift == "power" then                          -- 속성 공격력을 주는 몬스터: 오행 색 칼만
    local s = V.powerArt[R.winner(e.element) + 1]
    lg.setColor(1, 1, 1); lg.draw(s.img, x + w + 4, y + V.GAIN_TOP - 9, 0, 1.2, 1.2)
    return
  end
  local path = V.GAIN_ICON[k]
  if V.gainArt == nil then V.gainArt = love.filesystem.getInfo("assets/art/" .. path .. ".png") and true or false end
  if V.gainArt then
    -- 흰 테두리 없이, 반투명 없는 진한 그림(2026-12-30 사용자 요청). 가운데 = 숫자 가운데
    local a = Art.get(path)
    local k = V.GAIN_DIGIT / a.h
    lg.setColor(1, 1, 1); lg.draw(a.img, x + w + 4 + floor(a.w * k / 2), y + V.GAIN_TOP, 0, k, k, a.cx, a.cy)
  else outlined(G.elementHanja[k], x + w + 4, y - 5, 60, "left", 24, ELEMENT[k]) end
end
-- 상극 표시(2026-12-30 사용자 결정): 이 상대를 이기는 오행 공격은 강하고(청록, 피해 ×1.2), 이 상대가 이기는 오행 공격은 약하다(빨강, ×0.8).
-- 예) 수 몬스터: 토극수라 土 청록, 수극화라 火 빨강. 글씨는 명식판과 같은 붓글씨에 짙은 테두리(hanja.lua, 2027-01-02 사용자 요청)
V.STRONG, V.WEAK = { .2, .9, .82 }, { 1, .3, .26 }      -- 강함·약함
function V.matchup(e, left, y)
  if not e.strong then
    for a = 0, 4 do
      if R.beats(a, e.element) then e.strong = a + 1 end
      if R.beats(e.element, a) then e.weak = a + 1 end
    end
  end
  V.hanja.draw(e.strong, 1, left - 6, y - 3, V.STRONG); V.hanja.draw(e.weak, 1, left + 25, y - 3, V.WEAK)      -- 붓글씨 한자(hanja.lua)
end
-- 의뢰 NPC 밑 글자: 지금 의뢰와 진행 수(바뀔 때만 새 글자를 만든다)
local questKey, questStr = -1, ""
function V.questLabel(g)
  local key = g.questNo * 10000 + g.questHave
  if key ~= questKey then
    local q = R.Gear.current(g)
    questKey, questStr = key, q and (q.text .. " " .. math.min(g.questHave, q.need) .. "/" .. q.need) or ""
  end
  return questStr
end
-- 사거리 원(2027-01-02 사용자 결정): 멈춰 섰을 때만 보일 듯 말 듯 연하게. 반지름 = 지금 대장의 사거리. 동물과 같은 2px 칸으로 한 번만 만들어 둔다
V.ringArt, V.RING_ALPHA, V.RING_IN, V.RING_OUT = {}, .28, .35, .12      -- 가장 진할 때, 나타나는·사라지는 데 걸리는 초
function V.reachRing(g, z)
  local a = V.ringA or 0
  if a <= 0 then return end
  local r = floor(R.leadReach(g) / 2 + .5)
  local img = V.ringArt[r]
  if not img then
    local d = love.image.newImageData(r * 2 + 2, r * 2 + 2)
    for k = 0, r * 8 do local t = k / (r * 8) * 2 * pi; d:setPixel(floor(r + .5 + cos(t) * r), floor(r + .5 + sin(t) * r), 1, 1, 1, 1) end
    img = lg.newImage(d); img:setFilter("nearest", "nearest"); V.ringArt[r] = img
  end
  color(CREAM, V.RING_ALPHA * a)
  lg.draw(img, floor(g.x / 2 + .5) * 2 - r * 2, floor((g.y - z) / 2 + .5) * 2 - r * 2, 0, 2, 2)
end
local function drawHero(g)
  local size = V.heroSize(g)
  local x, y, tilt = g.x, g.y, 0
  local art, turned = lookArt(R.heroTier(g), g.animal + 1, lookOf(V.heroLook, g.x, g.y))
  local stand = art
  local act, set = V.motion.hero(g, R.heroTier(g))      -- 걷기·공격 장면(2027-01-02). 서 있을 때와 신수는 원래 그림
  if act then art, turned = act, false
  elseif set then                                  -- 동작 그림이 있는 동물이 가만히 있다
  elseif g.moving and g.down <= 0 then
    if art.walk then                             -- 다리가 있는 픽셀 동물: 걷기 프레임 + 1칸 들썩임
      if floor(V.time * 10) % 2 == 1 then y = y - Art.PIXEL end
      art = Art.step(art, V.time)
    else y = y - abs(sin(V.time * 12)) * 11; tilt = sin(V.time * 12) * .06 end
  end
  if g.down > 0 then tilt = -g.face * min(1, (1.6 - g.down) * 4) * 1.4 end
  local l = V.lunge or 0
  if l > 0 then x, y = x + V.lungeX * l * .3, y + V.lungeY * l * .3 end
  lg.setColor(0, 0, 0, .3); Art.oval(g.x, g.y, size * .4, size * .12)
  color(CREAM, .85); Art.oval(g.x, g.y, size * .5, size * .17, 1)   -- 내 동물 표시
  local puff = 1 + .16 * (V.gulp or 0)
  local red = (V.heroFlash or 0) * .6
  lg.setColor(1, 1 - red, 1 - red)
  V.heroArt = act or nil
  local bugs = g.animal == 3 and R.heroTier(g) == 4      -- 토끼 영수: 나비는 몸과 따로 날며 따라온다
  local bare = bugs and V.bugs.body(stand)              -- 걷는 중에 처음 그려도 나비를 먼저 불러 둔다(전에는 여기서 멈췄다, 2027-01-02)
  Art.stand(bare and not act and bare or art, x, y, Art.fixed(art, size), g.face > 0 and not turned, puff, puff, tilt)
  if bugs then lg.setColor(1, 1, 1); V.bugs.draw(g.face > 0 and not turned, V.time) end
end
-- 대장 동물의 레벨(2027-01-03 사용자 결정으로 플레이어 레벨 대신): 막대 왼쪽 위에 작은 하얀 글씨 "LV 45". 배경 판 없이 얇은 검은 테두리만(밝은 땅에서도 보이게).
-- 막대 왼쪽 끝에 맞춰 왼쪽 정렬하고 그 밖으로 나가지 않는다. 힘 모으기 막대가 있는 동물(용·뱀·말·원숭이·개)은 체력 막대 밑에 그 막대가 붙는다
V.GAUGED = { [4] = true, [5] = true, [6] = true, [8] = true, [10] = true }
function V.heroLevel(g, x, y)                       -- x·y: 체력 막대 테두리의 왼쪽 위 모서리
  local s = memo("heroLv", R.slotLevel(g, 1), level)
  V.boldOutlined(s, x + 2, y - 17, 200, "left", WHITE, V.lvFont)      -- + 2: 테두리까지 막대 끝에 맞게
end
-- 체력 막대를 머리에 붙인다(2027-01-02 사용자 요청): 크기 값(R.heroSize)이 아니라 실제 그림의 머리 높이에 맞춘다. 막대와 머리 사이에는 힘 모으기 막대만 들어간다(레벨 글씨는 막대 위로 옮겨 더 바짝 붙였다).
-- 돌려주는 값 = 전보다 내린 px(올리지는 않는다). 소환 동물 다섯도 이만큼 같이 내려온다(R.palSpot)
V.BAR_GAP, V.BAR_GAUGE = 2, 11
function V.barDrop(g)
  local a = lookArt(R.heroTier(g), g.animal + 1, "side")
  local size = V.heroSize(g)
  local head = a.h * Art.fixed(a, size) / max(a.w, a.h)
  g.bodyHalf = a.w * Art.fixed(a, size) / max(a.w, a.h) / 2        -- 소환 동물이 비켜 설 대장 그림의 반 너비(R.palCovers)
  return max(0, floor(size - 5 - head - V.BAR_GAP - (V.GAUGED[g.animal] and V.BAR_GAUGE or 0)))
end
function V.barBase(g) return V.heroSize(g) - (g.barDrop or 0) end      -- 발끝에서 잰 막대 기준 높이
local function heroTop(g)
  local ratio = g.hp / g.stats.hp
  -- 참고 그림(2026-12-30 사용자 첨부) 비율: 테두리까지 길이 = 발밑 표시 원 폭(크기)의 1.25배, 안쪽 높이 24, 숫자 높이 20
  local w = V.BAR_W
  local y = g.y - V.barBase(g)
  hpBar(g.x - w / 2, y - 33, w, 24, ratio, V.heroColor(ratio), hpText(g), true)
  V.sx.gauge(g, g.x - w / 2, y - 7, w)
  -- 대장 동물의 경험치: 체력 막대 바로 위에 아주 얇은 금색 막대(2027-01-03 사용자 요청). 신수·최고 레벨은 없다
  local exp = R.expRatio(g, g.animal, R.heroTier(g))
  if exp then
    lg.setColor(0, 0, 0); lg.rectangle("fill", g.x - w / 2 - 4, y - R.BAR_TOP, w + 8, 8)
    lg.setColor(.2, .18, .22); lg.rectangle("fill", g.x - w / 2, y - 41, w, 4)
    lg.setColor(1, .8, .2); lg.rectangle("fill", g.x - w / 2, y - 41, floor(w * exp / 2 + .5) * 2, 4)
  end
  V.heroLevel(g, g.x - w / 2 - 4, y - (exp and R.BAR_TOP or 37))
end

-- 다시 나오기까지: 다시 나올 자리 땅에 둥근 시계(찬 만큼 다 됨)와 남은 시간(분:초)
local function clock(s) return ("%d:%02d"):format(floor(s / 60), s % 60) end
local function waitMark(g, e)
  if abs(e.hx - g.x) > 520 or e.hy - g.y < -720 or e.hy - g.y > 960 then return end
  local r, c = e.size * .55, ELEMENT[e.element + 1]
  local p = max(0, min(1, 1 - e.dead / R.respawn(e)))
  lg.push(); lg.translate(e.hx, e.hy); lg.scale(1, .36)
  lg.setColor(0, 0, 0, .42); lg.circle("fill", 0, 0, r)
  if p > 0 then color(c, .85); lg.arc("fill", 0, 0, r - 8, -pi / 2, -pi / 2 + p * 2 * pi) end
  color(INK, .9); lg.setLineWidth(12); lg.circle("line", 0, 0, r)
  color(e.kind == "wild" and c or e.kind == "lone" and RED or GOLD); lg.setLineWidth(7); lg.circle("line", 0, 0, r)
  lg.pop()
end
local function waitTop(g, e)
  if abs(e.hx - g.x) > 520 or e.hy - g.y < -720 or e.hy - g.y > 960 then return end
  local s = math.ceil(e.dead)
  if e.waitSeen ~= s then e.waitSeen, e.waitText = s, clock(s) end
  outlined(e.waitText, e.hx - 60, e.hy - 14, 120, "center", 24, CREAM, .9)
end

V.palOrder = {}                                    -- 소환 동물 그리기는 src/view/palview.lua
function V.byY(a, b) if a.y ~= b.y then return a.y < b.y end return a.slot < b.slot end

-- 들판은 절반 크기 화면(Art.PIXEL배 작게)에 그린 뒤 nearest로 키운다: 땅·길·원도 캐릭터와 같은 크기의 픽셀이 된다
local canvas
local camX, camY = 0, 0
local heroZ = 0
-- ── 피해 숫자(2026-12-30 사용자 결정): 맞은 몬스터·내 동물의 체력 막대 바로 위에 쌓인다. 새 숫자가 맨 아래에 터지듯 커졌다 줄고,
-- 먼저 뜬 숫자는 한 줄씩 위로 밀려 올라간다. 5줄까지 보이고 그 위는 지운다. 치명타는 크게(금색), 내가 받은 피해는 빨강
V.stacks = setmetatable({}, { __mode = "k" })     -- 맞은 대상 → 숫자 목록(새것이 1번)
V.DMG_LINES, V.DMG_LIFE = 8, .9
V.GOLD_DMG, V.CREAM_DMG, V.RED_DMG = GOLD, CREAM, RED   -- 스크린샷용
-- small: 부하의 숫자(작게). f 22 = V.hpFont
-- el: 때린 오행 1~5(숫자 왼쪽에 그 한자를 그 오행 색으로, 2027-01-02 사용자 요청). 내가 맞은 숫자에는 없다
function V.pushDmg(owner, s, c, crit, small, el, elColor)      -- elColor: 한자 색(없으면 그 오행 색)
  local list = V.stacks[owner]
  if not list then list = {}; V.stacks[owner] = list end
  local f, h = crit and 48 or 24, crit and 40 or 28
  if small then f, h = crit and 24 or 22, crit and 26 or 20 end
  table.insert(list, 1, { s = s, c = c, f = f, h = h, t = 0, at = -h * .15, el = el, ec = elColor, w = font[f]:getWidth(s) })
  for k = #list, V.DMG_LINES + 1, -1 do list[k] = nil end
end
function V.dmgUpdate(dt)
  local f = min(1, dt * 20)
  for owner, list in pairs(V.stacks) do
    local y = 0
    for k = #list, 1, -1 do
      local d = list[k]
      d.t = d.t + dt
      if d.t >= V.DMG_LIFE then table.remove(list, k) end
    end
    for k = 1, #list do local d = list[k]; d.at = d.at + (y - d.at) * f; y = y + d.h end   -- 위로 밀려 올라간다
    if #list == 0 then V.stacks[owner] = nil end
  end
end
-- 피해 숫자의 바닥 = 대상의 체력 막대 바로 위(월드 좌표. 몬스터도 2027-01-02 사용자 결정으로 막대에 붙임)
function V.dmgBase(g, o)
  if o == g then return g.y - V.barBase(g) - R.BAR_TOP - 3, heroZ end
  local z = floor((o.riseZ or 0) / 2 + .5) * 2
  return o.y - o.size - 52 - 17, z
end
function V.drawStacks(g)
  for o, list in pairs(V.stacks) do
    if o == g or (o.dir == g.island and abs(o.x - g.x) < 520) then
      local base, z = V.dmgBase(g, o)
      for k = #list, 1, -1 do
        local d = list[k]
        local pop = max(0, 1 - d.t / .14)
        local sc = 1 + (d.f == 48 and 1.1 or .7) * pop * pop           -- 처음 0.14초 크게 터졌다 줄어든다
        local a = min(1, (V.DMG_LIFE - d.t) * 5)
        local cy = base - z - d.at - d.h * .5
        lg.push(); lg.translate(o.x + floor(sin(d.t * 90) * 5 * pop + .5), cy); lg.scale(sc, sc)   -- 터질 때 좌우로 떨린다
        local k = d.el and (d.f == 48 and 3 or d.f == 22 and 2 or 1)
        local hw = k and V.hanja.SIZE[k] or 0       -- 한자와 숫자를 한 덩어리로 가운데에
        if k then V.hanja.draw(d.el, k, -(d.w + hw) / 2 - 1, -hw / 2, d.ec, a) end
        outlined(d.s, -200 + hw / 2 + 1, -(d.f == 48 and 24 or d.f == 22 and 11 or 16), 400, "center", d.f, pop > .6 and d.f ~= 48 and CREAM or d.c, a)
        lg.pop()
      end
    end
  end
end
-- ── 달리기 효과: 길에서는 흙먼지, 부스터가 붙으면 잔상·바람 줄·발밑 불꽃 ──
local ghosts, dust = {}, {}
local ghostTime, dustTime = 0, 0
function V.run(g, dt)
  fade(ghosts, dt, .3); fade(dust, dt)
  local dx, dy = g.x - (V.lastX or g.x), g.y - (V.lastY or g.y)
  V.lastX, V.lastY = g.x, g.y
  local d = sqrt(dx * dx + dy * dy)
  if d < .5 or d > 60 * (g.rush or 1) or g.down > 0 then return end
  V.dirX, V.dirY = dx / d, dy / d
  local boost = g.boost or 0
  ghostTime, dustTime = ghostTime + dt, dustTime + dt
  if boost > .5 and ghostTime > .05 then
    ghostTime = 0
    local art, turned = lookArt(R.heroTier(g), g.animal + 1, V.heroLook.look or "side")
    if V.heroArt then art, turned = V.heroArt, false elseif g.animal == 3 and R.heroTier(g) == 4 then art = V.bugs.body(art) end
    ghosts[#ghosts + 1] = { art = art, flip = g.face > 0 and not turned, x = g.x, y = g.y, z = heroZ, t = 0 }
  end
  if (g.road or boost > .3) and dustTime > (boost > .5 and .035 or .09) then
    dustTime = 0
    dust[#dust + 1] = { x = g.x - V.dirX * 26 + rnd(-16, 16), y = g.y - V.dirY * 12 + rnd(-6, 4), z = heroZ, vx = -V.dirX * 60 + rnd(-20, 20), vy = -V.dirY * 40 - rnd(10, 40), t = 0, life = .35 + rnd() * .2, r = rnd(6, 12), hot = boost > .5 and rnd() < .55 }
  end
end
local function trail(g)
  local c = ELEMENT[R.element(g.animal) + 1]
  for k = 1, #ghosts do
    local o = ghosts[k]
    color(c, .45 * (1 - o.t / .3)); Art.stand(o.art, o.x, o.y - o.z, Art.fixed(o.art, V.heroSize(g)), o.flip)
  end
  for k = 1, #dust do
    local o = dust[k]
    local p = min(1, o.t / o.life)
    if o.hot then color(p < .4 and GOLD or c, 1 - p) else color(LANDS[g.island][6], .8 * (1 - p)) end
    lg.circle("fill", o.x + o.vx * o.t, o.y - o.z + o.vy * o.t, o.r * (o.hot and 1 - p * .7 or 1 + p * .6))
  end
  local b = g.boost or 0
  if b > .5 and g.moving and V.dirX then           -- 바람 줄: 달리는 방향의 뒤로 흐른다
    lg.setLineWidth(4)
    for k = 1, 7 do
      local flow = (V.time * 2.6 + k * .37) % 1
      local side = (k - 4) * 26
      local x, y = g.x - V.dirX * (40 + flow * 170) - V.dirY * side, g.y - heroZ - 34 - V.dirY * (40 + flow * 170) + V.dirX * side
      color(CREAM, .75 * (1 - flow) * b); lg.line(x, y, x - V.dirX * 46, y - V.dirY * 46)
    end
  end
end
-- ── 섬마다 다른 날씨: 꽃잎 · 불티 · 흙바람 · 금빛 반짝이 · 비 ──
local function weather(g)
  if M.dens[g.island] then return V.dv.motes(g, camX, camY) end
  local i, t = g.island, V.time
  local left, top = -camX, -camY
  for k = 1, i == 5 and 34 or 26 do
    local a, b = hash(k, 1, 3), hash(k, 2, 5)
    local vx, vy = 0, 0
    if i == 1 then vx, vy = -34 - 30 * a, 42 + 30 * b elseif i == 2 then vx, vy = 14 * (a - .5), -70 - 60 * b
    elseif i == 3 then vx, vy = 190 + 140 * a, 8 elseif i == 4 then vx, vy = -12 + 24 * a, 16 + 20 * b elseif i == 6 then vx, vy = -40 - 30 * a, 50 + 30 * b else vx, vy = -120, 720 end
    -- 땅에 붙어 흐르게 자리를 세계 좌표로 잡고 화면 크기로 되감는다
    local x = left + (a * 720 + vx * t + (i == 1 and sin(t * 1.4 + k) * 26 or 0) - left) % 760 - 20
    local y = top + (b * 1280 + vy * t - top) % 1320 - 20
    if i == 1 then color(k % 3 == 0 and FLOWERS[2] or ELEMENT[1], .85); lg.rectangle("fill", x, y, 8, 4 + floor(t * 3 + k) % 2 * 4)
    elseif i == 2 then color(k % 2 == 0 and GOLD or ELEMENT[2], .5 + .4 * sin(t * 5 + k)); lg.rectangle("fill", x, y, 4 + k % 2 * 2, 4 + k % 2 * 2)
    elseif i == 3 then lg.setColor(.86, .85, .8, .35); lg.rectangle("fill", x, y, 40 + 40 * b, 2)
    elseif i == 4 then lg.setColor(1, .86, .4, .45 + .45 * sin(t * 4 + k * 1.3)); lg.rectangle("fill", x, y, 4 + k % 3 * 2, 4 + k % 3 * 2)
    elseif i == 6 then lg.setColor(1, .98, .95, .9); lg.rectangle("fill", x, y, 6, 4 + floor(t * 3 + k) % 2 * 2)   -- 배꽃 잎
    else lg.setColor(.75, .88, 1, .35); lg.rectangle("fill", x, y, 2, 22) end
  end
end
-- 그림자 색(땅색을 어둡게 한 단색): on이면 밤 색까지 곱한다(셰이더 없이 그리는 동물 그림자용)
function V.nightShade(on)
  for n = 1, 2 do
    local c = n == 1 and V.shadeColor or V.seaShade
    if on ~= c.night then
      c.night = on
      if on then c.day = c.day or {}; for i = 1, 3 do c.day[i] = c[i] end; V.sky.color(c.day, c)
      else for i = 1, 3 do c[i] = c.day[i] end end
    end
  end
end
local function world(g)
  local P = Art.PIXEL
  camX = floor((CX - g.x + sin(V.time * 71) * V.shake) / P) * P            -- 픽셀 칸에 맞춘 카메라
  camY = floor((CY + (g.dun and g.dun.rock and 190 or 0) - g.y +      -- 바위 깨기: 거대한 바위가 다 보이게 아래에서 올려다본다
     sin(V.time * 97) * V.shake * .6) / P) * P
  local sx, sy, sw, sh = lg.getScissor()
  local target = lg.getCanvas()                 -- 스크린샷 등 바깥 화면이 있으면 돌아갈 곳
  lg.setScissor()
  heroZ = rise(V.heroLook, g.island, g.x, g.y)
  V.sky.cave = M.dens[g.island] ~= nil             -- 굴 안은 낮밤에 물들지 않는다
  -- 땅·길·언덕·못·장식 그림자는 반 크기 캔버스(한 칸 = 화면 2px, 동물과 같은 굵기)에 그려 얹는다(2027-01-02 사용자 결정 "좀만 덜 픽셀스럽게", 전에는 4px)
  local fine = V.fine.has(g.island)               -- 배꽃 마을·수 섬은 그림으로 만든 땅
  local Q, sheet = P, V.landSheet
  V.inTown = g.island == M.TOWN
  local gx, gy = floor(camX / Q) * Q, floor(camY / Q) * Q
  local c1 = V.tiles.base[g.island]
  V.shadeColor = V.shadeColor or {}
  V.shadeColor[1], V.shadeColor[2], V.shadeColor[3], V.shadeColor[4] = c1[1] * SHADE_K, c1[2] * SHADE_K, c1[3] * SHADE_K, 1; V.shadeColor.night = false
  local sea = LANDS[g.island][4]
  V.seaShade = V.seaShade or {}
  V.seaShade[1], V.seaShade[2], V.seaShade[3], V.seaShade[4] = sea[1] * .7, sea[2] * .7, sea[3] * .7, 1; V.seaShade.night = false
  if not V.sky.dark then V.sky.update(g, 0) end
  lg.setCanvas({ sheet, stencil = true }); lg.clear(0, 0, 0, 1)
  lg.push(); lg.origin(); lg.scale(1 / Q); lg.setLineStyle("rough"); lg.translate(gx, gy)
  if M.dens[g.island] then propCount = 0; V.dv.ground(g) else ground(g); yard(g) end
  lg.pop()
  lg.setCanvas(canvas); lg.clear(0, 0, 0, 1)
  lg.push(); lg.origin(); lg.setColor(1, 1, 1); V.sky.shade(true); lg.draw(sheet, camX - gx, camY - gy, 0, Q, Q)
 ; V.sky.shade(false); V.nightShade(true)
  lg.translate(camX, camY)
  for i = 1, #g.near do
    local e = g.near[i]
    if e.dead <= 0 and e.cast > 0 then           -- 내려치기 예고
      color(RED, .22); lg.circle("fill", e.cx, e.cy, R.CAST_RADIUS); color(RED, .5); lg.circle("fill", e.cx, e.cy, R.CAST_RADIUS * (1 - e.cast / R.CAST_TIME))
    end
  end
  if g.spill > 0 and g.spillAt == g.island then
    color(GOLD, .25 + .15 * sin(V.time * 5)); lg.circle("fill", g.spillX, g.spillY, 62)
    for i = 0, 6 do coin(g.spillX + cos(i * 2.4) * (12 + i * 5), g.spillY + sin(i * 2.4) * (8 + i * 3), 11) end
  end
  for i = 1, #g.waiting do
    local e = g.waiting[i]
    e.markZ = e.markZ or lift(g.island, e.hx, e.hy)
    lg.push(); lg.translate(0, -e.markZ); waitMark(g, e); lg.pop()
  end
  V.reachRing(g, heroZ)
  trail(g)
  for i = #order, 1, -1 do order[i] = nil end
  for i = 1, #g.near do
    local e = g.near[i]
    if e.dead <= 0 and abs(e.x - g.x) < 520 and e.y - g.y > -720 and e.y - g.y < 960 then order[#order + 1] = e end
  end
  order[#order + 1] = g
  -- 소환 동물은 하늘에 떠서 다른 것 위에 그린다(아래 그림 차례 뒤). 여기서는 땅 그림자만
  if g.down <= 0 and #g.pals > 0 then
    lg.push(); lg.translate(0, -heroZ)
    for i = 1, #g.pals do V.pv.shadow(g.pals[i]) end
    for i = 1, #g.pals do V.pv.fire(g.pals[i]) end
    lg.pop()
  end
  if g.island == M.TOWN then V.vil.stands(g, order) end      -- 집과 울타리는 가운데 마을에만(섬 마을은 포탈 자리만)
  for k = 1, propCount do order[#order + 1] = props[k] end
  for k = 1, #M.safe[g.island] do
    local s, t = M.safe[g.island][k], gates[k]
    if abs(s.padX - g.x) < 520 and abs(s.padY - g.y) < 1000 then t.x, t.y = s.padX, s.padY - 16; order[#order + 1] = t end
  end
  for k = 1, #M.gates[g.island] do
    local s, t = M.gates[g.island][k], crossings[k]
    if abs(s.x - g.x) < 520 and abs(s.y - g.y) < 1000 then t.x, t.y, t.on = s.x, s.y - 10, R.gateOpen(g, g.island, s); order[#order + 1] = t end
  end
  V.drop.stands(g, order)
  V.dv.stands(g, order)                            -- 열두 동물 굴의 입구와 표지판
  table.sort(order, byFoot)
  V.sx.ground(g, heroZ)                            -- 말의 불길·토끼의 꽃밭
  for i = 1, #order do
    local o = order[i]
    local thing = not (o == g or o.pal or o.kind or o.drop)       -- 장식·집·포탈은 밤 색, 동물은 밝게
    if thing ~= V.shading then V.nightShade(not thing); V.sky.shade(thing) end
    V.shading = thing
    lg.push(); lg.translate(0, -((o == g or o.pal) and heroZ or o.drop and heroZ or o.prop and o.z or o.kind and rise(o, g.island, o.x, o.y) or 0))
    if o == g then
      if g.down <= 0 then for k = 1, #g.pals do local p = g.pals[k]; p.under = V.pv.under(g, p); if p.under then V.pv.draw(g, p) end end end      -- 대장과 겹친 부하는 대장 뒤로 지나간다
      drawHero(g)
    elseif o.drop then V.drop.draw(o)
    elseif o.stand then if o.stand == "cave" then V.dv.draw(o, g) else V.dv.drawSign(o) end
    elseif o.prop then drawProp(g, o) elseif o.fence or o.home then V.vil.draw(o) elseif o.cross then V.vil.gate(o.x, o.y, o.on) elseif o.gate and not o.kind then portal(o.x, o.y)
    elseif o.totem then totem(o.x, o.y, o.flip) else drawEnemy(g, o) end
    lg.pop()
  end
  V.sky.shade(false); V.shading = nil; V.nightShade(true)
  lg.push(); lg.translate(0, -heroZ)               -- 소환 동물·효과는 내 높이에 맞춘다
  if g.down <= 0 then                             -- 하늘의 소환 동물: 뒤(위쪽)에 있는 것부터
    local n, palOrder = 0, V.palOrder
    for i = 1, #g.pals do n = n + 1; palOrder[n] = g.pals[i] end
    for i = n + 1, #palOrder do palOrder[i] = nil end
    table.sort(palOrder, V.byY)
    for i = 1, n do if not palOrder[i].under then V.pv.draw(g, palOrder[i]) end end
  end
  for i = 1, #g.arrows do local a = g.arrows[i]; if not V.sx.shot(a, g) then V.fx.shot(a.animal, a.x, a.y, a.e.x > a.x, nil, g.tgrade[a.slot]) end end
  for i = 1, #rings do
    local r = rings[i]
    local p = max(0, r.t / r.life)
    if r.follow then r.x, r.y = g.x, g.y - 40 end
    if r.t < 0 then p = 1 end
    color(r.c, 1 - p)
    if r.line then
      lg.setLineWidth(9)
      local sx, sy = r.fx or g.x, r.fy or g.y - 30
      local mx, my = (sx + r.x) / 2, (sy + r.y - 30) / 2 - 30
      lg.line(sx, sy, mx, my, r.x, r.y - 30); lg.circle("fill", r.x, r.y - 30, 22 * (1 - p))
    else lg.setLineWidth(14 * (1 - p) + 2); lg.circle("line", r.x, r.y, r.r * (.4 + .6 * p)); color(r.c, .25 * (1 - p)); lg.circle("fill", r.x, r.y, r.r * (.4 + .6 * p)) end
  end
  V.fx.draw(); V.sx.over(g)                        -- 대장·부하 공격 모양
  for i = 1, #sparks do
    local s = sparks[i]
    local p = min(1, s.t / s.life)
    local x, y = s.x + (g.x - s.x) * p * p, s.y + (g.y - 45 - s.y) * p * p - 45 * sin(p * pi)
    if not s.art then local a = (1 - p) * p * 90; x, y = x + cos(p * 9 + s.r) * a, y + sin(p * 9 + s.r) * a * .6 end      -- 소용돌이
    if s.art then lg.setColor(1, 1, 1); Art.center(s.art, x, y - s.size * .4 * (1 - p), s.size * (1 - .85 * p), true)
    else color(s.c); lg.circle("fill", x, y, s.r * (1 - p * .4)) end
  end
  lg.pop()
  weather(g)
  lg.pop()
  lg.setCanvas(target and { target, stencil = true } or nil)
  if sx then lg.setScissor(sx, sy, sw, sh) end
  lg.setColor(1, 1, 1); lg.draw(canvas, 0, 0)
  -- 글자·체력 막대: 원래 해상도
  lg.push(); lg.translate(camX, camY)
  for i = 1, #g.waiting do local e = g.waiting[i]; lg.push(); lg.translate(0, -(e.markZ or 0)); waitTop(g, e); lg.pop() end
  if g.down <= 0 then for i = 1, #g.pals do local p = g.pals[i]; if V.levelFx.on(p.slot) then V.levelFx.drawPal(p.slot, V.pv.at(p)) end end end
  for i = 1, #order do
    local o = order[i]
    if o == g or o.kind then
      lg.push(); lg.translate(0, -(o == g and heroZ or floor((o.riseZ or 0) / 2 + .5) * 2))
      if o == g then V.levelFx.draw(g.x, g.y, V.heroSize(g)); heroTop(g) else enemyTop(g, o) end
      lg.pop()
    end
  end
  V.drawStacks(g)
  V.gain.draw(g.x - floor(V.heroSize(g) * .42) - 6, g.y - heroZ - 34)
  V.dv.labels(g); V.drop.labels(g, heroZ)
  V.vil.labels(g)                                   -- 건너가기 포탈 이름과 켜는 법, 문지기 이름, 주막
  if g.island == M.TOWN then outlined("대장간", M.SMITH.x - 150, M.SMITH.y + 10, 300, "center", 36, GOLD); outlined(R.Gear.questDone(g) and "의뢰 완료" or "의뢰", M.NPC.x - 150, M.NPC.y + 10, 300, "center", 36, GOLD); outlined(V.questLabel(g), M.NPC.x - 220, M.NPC.y + 52, 440, "center", 24, CREAM)   -- 가운데 마을 대장간·의뢰 NPC
    button("smith", nil, M.SMITH.x + camX - 160, M.SMITH.y + camY - 290, 320, 350)       -- 건물을 누르면 창이 열린다(2026-12-30 사용자 요청). 가까이 가기만 해서는 안 열린다
    button("townQuest", nil, M.NPC.x + camX - 130, M.NPC.y + camY - 270, 260, 330)
  end
  for i = 1, #floats do
    local f = floats[i]
    outlined(f.s, f.x - 150, f.y - heroZ - 60 * f.t, 300, "center", f.f, f.c, min(1, (.8 - f.t) * 4))
  end
  lg.pop()
end

-- ── 이 아래는 UI: lg.rectangle·lg.circle을 픽셀 도형으로 바꾼 lg를 쓴다 ──
local gfx = love.graphics
local lg = setmetatable({}, { __index = gfx })
function lg.rectangle(mode, x, y, w, h, r)
  if mode == "fill" then prect(x, y, w, h, r) else pframe(x, y, w, h, r, gfx.getLineWidth()) end
end
function lg.circle(mode, x, y, r)
  if mode == "fill" then pcircle(x, y, r) else pring(x, y, r, gfx.getLineWidth()) end
end

-- ── 화면 가장자리 길잡이: 가까운 쉼터·쏟은 정기 ──
local function guideTo(g, x, y, kind)
  local dx, dy = x - g.x, y - g.y
  if abs(dx) < 330 and dy > -430 and dy < 560 then return end
  local s = min((dx > 0 and 150 or 200) / max(1, abs(dx)), (dy < 0 and 370 or 380) / max(1, abs(dy)))
  local px, py, a = CX + dx * s, CY + dy * s, math.atan2(dy, dx)
  if kind == "home" then V.guideX, V.guideY = px, py
  elseif abs(px - V.guideX) < 80 and abs(py - V.guideY) < 80 then px = px + (px > CX and -90 or 90) end
  local c = kind == "home" and CREAM or GOLD
  color(INK, .8); lg.circle("fill", px, py, 34)
  color(c); lg.polygon("fill", px + cos(a) * 46, py + sin(a) * 46, px + cos(a + .5) * 32, py + sin(a + .5) * 32, px + cos(a - .5) * 32, py + sin(a - .5) * 32)
  if kind == "home" then lg.polygon("fill", px - 18, py - 1, px, py - 17, px + 18, py - 1); lg.rectangle("fill", px - 11, py - 1, 22, 14)
  else coin(px, py, 14) end
end
local function nearestSafe(g)
  local best, bd
  for k = 1, #M.safe[g.island] do
    local s = M.safe[g.island][k]
    local d = (s.x - g.x) ^ 2 + (s.y - g.y) ^ 2
    if not bd or d < bd then best, bd = s, d end
  end
  return best
end

-- ── 지도 ──
-- 배꽃 마을에서 못 가는 곳(2027-01-01 사용자 요청): 막힌 배나무 숲은 짙은 초록으로 덮고, 걸을 수 있는 땅만 밝게, 그 가장자리는 나무 울타리 갈색 띠로.
-- 모양은 규칙(M.walk)과 같다: 길 둘레 M.TOWN_WALK · 마을 터 M.TOWN_ROOM · 결투장 둘레 120
V.BLOCKED, V.FENCE = { .2, .34, .2 }, { .74, .53, .32 }
function V.townWalk(e)                             -- e: 바깥으로 더 넓히기
  local A, r, list = M.ARENA, M.TOWN_WALK + e, M.townLines
  lg.setLineWidth(r * 2)
  for n = 1, #list do
    local p = list[n]
    for k = 1, #p - 1, 2 do
      if p[k + 2] then lg.line(p[k], p[k + 1], p[k + 2], p[k + 3]) end
      gfx.circle("fill", p[k], p[k + 1], r)
    end
  end
  for k = 1, #M.TOWN_ROOM do local c = M.TOWN_ROOM[k]; gfx.circle("fill", c[1], c[2], c[3] + e) end
  local hw, hh = A.w / 2 + 120 + e, A.h / 2 + 120 + e
  rawRect("fill", A.x - hw, A.y - hh, hw * 2, hh * 2, M.ARENA_ROUND, M.ARENA_ROUND)
end
-- 섬 하나의 땅: 바다에 진 그림자 → 옆면 → 윗면 → 음영. 이미 그 섬 좌표로 옮겨져 있어야 한다. k: 화면에 줄인 배율
local function mapLand(i, k, detail)
  local thick = min(520, 11 / k)                  -- 섬 옆면 두께(지도에서 11px까지)
  local cx, cy = M.center[i].x, M.center[i].y
  lg.setColor(0, 0, .05, .3); lg.draw(islands[i], cx + thick * .5, cy + thick * 1.9)
  strip(i, 9 / k, { .55, .8, .85 })
  for up = 4, 0, -1 do
    local dark = .5 + .1 * (4 - up)
    lg.setColor(LANDS[i][5][1] * dark, LANDS[i][5][2] * dark, LANDS[i][5][3] * dark); lg.draw(islands[i], cx, cy + thick * up / 4)
  end
  strip(i, 1.5 / k, { .93, .85, .62 }); strip(i, 0, LANDS[i][1])
  for n = 1, #M.patches[i] do local f = M.patches[i][n]; color(RELIEF[i][f.kind == 1 and "a" or "b"]); gfx.draw(f.mesh, f.x, f.y) end
  if i == M.TOWN then
    strip(i, 0, V.BLOCKED)
    local wall = max(50, (detail and 4 or 2) / k)
    color(INK); V.townWalk(wall + 2 / k); color(V.FENCE); V.townWalk(wall); color(LANDS[i][1]); V.townWalk(0)
  end
  lg.setColor(1, 1, 1); lg.draw(shades[i], cx, cy)
  for n = 1, #M.lakes[i] do
    local f = M.lakes[i][n]
    if f.mesh then
      lg.setColor(0, 0, 0, .35); gfx.draw(f.mesh, f.x, f.y, 0, 1.08, 1.08)                            -- 파인 둑
      color(RELIEF[i].lake[2]); gfx.draw(f.mesh, f.x, f.y); color(RELIEF[i].lake[3]); gfx.draw(f.mesh, f.x, f.y + min(70, 2 / k), 0, .84, .84)
    end
  end
  lg.setLineJoin("bevel")
  local wide = detail and 1 or .7
  for pass = 0, 2 do                              -- 길: 그림자 → 테두리 → 길
    if pass == 0 then lg.setColor(0, 0, 0, .25) else color(LANDS[i][pass == 1 and 5 or 6]) end
    lg.push(); if pass == 0 then lg.translate(1.5 / k, 2.5 / k) end
    for n = #M.paths[i], 1, -1 do
      local p = M.paths[i][n]
      lg.setLineWidth(max(p.half * 2, (n == 1 and 3 or 2) * wide / k) + (pass == 1 and 2 / k or 0)); lg.line(p)
    end
    if i == M.TOWN then                            -- 결투장과 마을 마당의 흙
      local A, e = M.ARENA, pass == 1 and 2 / k or 0
      rawRect("fill", A.x - A.w / 2 - e, A.y - A.h / 2 - e, A.w + 2 * e, A.h + 2 * e, 130, 130)
      for n = 1, #M.TOWN_YARD do local c = M.TOWN_YARD[n]; gfx.circle("fill", c[1], c[2], c[3] + e) end
    end
    lg.pop()
  end
  for n = 1, #M.hills[i] do                       -- 언덕: 오른쪽 아래 그림자, 층마다 절벽과 윗면
    local f, h = M.hills[i][n], RELIEF[i].hill
    local rise = max(60, 2.4 / k)
    lg.setColor(0, 0, 0, .3); gfx.draw(f.mesh, f.x + rise * 1.2, f.y + rise * 1.3)
    for t = 1, f.tiers do
      local s, y = 1 - (t - 1) * (1 - M.FLOOR), f.y - (t - 1) * rise
      color(h[2]); gfx.draw(f.mesh, f.x, y, 0, s, s); color(h[1]); gfx.draw(f.mesh, f.x, y - rise * .5, 0, s, s)
      color(h[3]); gfx.draw(f.mesh, f.x, y - rise, 0, s, s); local e = s - .07; local c = h[4]; local b = 1 + (t - 1) * .07
      lg.setColor(c[1] * b, c[2] * b, c[3] * b); gfx.draw(f.mesh, f.x + f.r * .02, y - rise + f.r * .025, 0, e, e)
    end
    if f.crater then color(RELIEF[i].lake[2]); gfx.draw(f.mesh, f.x, f.y - f.tiers * rise, 0, .36, .36); color(RELIEF[i].lake[3]); gfx.draw(f.mesh, f.x, f.y - f.tiers * rise, 0, .26, .26) end
  end
end
local function spot(x, y, r, c)                   -- 지도 표시: 먹 테두리 + 색 + 왼쪽 위 빛
  color(INK); lg.circle("fill", x, y, r + 3); color(c); lg.circle("fill", x, y, r); lg.setColor(1, 1, 1, .45); lg.circle("fill", x - r * .3, y - r * .35, r * .35)
end
-- 지도의 상대: 살아 있는 동물은 빨간 점, 혼자 다니는 센 요괴는 보랏빛 점(우두머리 금빛·신수 큰 빨강은 islandMap에서).
-- 가까이 본 지도(near)는 한 마리씩 지금 자리에, 섬 전체 지도는 무리마다 점 하나. 상자 밖은 그리지 않는다
local GHOST = { .8, .5, 1 }
local function dot(x, y, r, c)
  x, y = floor(x + .5), floor(y + .5)
  color(INK); rawRect("fill", x - r - 2, y - r - 2, 2 * r + 4, 2 * r + 4); color(c); rawRect("fill", x - r, y - r, 2 * r, 2 * r)
end
local mobs                                    -- 묶음(지역 변수 200개 제한)
do
local lones, solos, lonesOf = {}, {}, nil
function mobs(g, i, near, fx, fy, cx, cy, k, bx, by, bw, bh)
  if lonesOf ~= g.enemies then                    -- 상대를 새로 놓았을 때만 요괴를 다시 고른다
    lonesOf, lones, solos = g.enemies, {}, {}
    for n = 1, #g.enemies do
      local e = g.enemies[n]
      if e.kind == "lone" then lones[#lones + 1] = e elseif e.kind == "wild" and not e.pack then solos[#solos + 1] = e end   -- 혼자 있는 몬스터도 점 하나씩
    end
  end
  for n = 1, #g.packs do
    local p = g.packs[n]
    if p.dir == i and p.dead <= 0 then
      local x, y = cx + (p.hx - fx) * k, cy + (p.hy - fy) * k
      if x > bx - 30 and y > by - 30 and x < bx + bw + 30 and y < by + bh + 30 then
        for m = 1, #p.members do
          local e = p.members[m]
          if e.dead <= 0 then
            if not near then dot(x, y, 5, RED); break end
            dot(cx + (e.x - fx) * k, cy + (e.y - fy) * k, 4, RED)
          end
        end
      end
    end
  end
  for n = 1, #lones do
    local e = lones[n]
    if e.dir == i and e.dead <= 0 then
      local x, y = cx + (e.x - fx) * k, cy + (e.y - fy) * k
      if x > bx - 10 and y > by - 10 and x < bx + bw + 10 and y < by + bh + 10 then dot(x, y, near and 5 or 6, GHOST) end
    end
  end
  for n = 1, #solos do
    local e = solos[n]
    if e.dir == i and e.dead <= 0 then
      local x, y = cx + (e.x - fx) * k, cy + (e.y - fy) * k
      if x > bx - 10 and y > by - 10 and x < bx + bw + 10 and y < by + bh + 10 then dot(x, y, near and 4 or 5, RED) end
    end
  end
end
end
-- 섬 i를 중심으로 한 지도. (fx, fy)(섬 좌표)를 화면 (cx, cy)에 두고 k배로 줄인다. 상자 밖은 자르고, 바다 건너 이웃 섬도 제자리에 보인다
-- 지도도 들판·명식판과 같은 픽셀 크기로(2026-12-30 사용자 요청): 반 크기 캔버스(들판 캔버스 재사용)에 그린 뒤 2배 nearest
do
  local sx, sy, sw, sh, target
  function V.pixelBegin()
    sx, sy, sw, sh = lg.getScissor()
    target = lg.getCanvas()
    lg.setScissor()
    lg.setCanvas(V.mapCanvas); lg.clear(0, 0, 0, 0)
    lg.push(); lg.origin(); lg.scale(1 / Art.PIXEL); lg.setLineStyle("rough")
  end
  function V.pixelEnd()
    lg.pop(); lg.setScissor()
    lg.setCanvas(target and { target, stencil = true } or nil)
    if sx then lg.setScissor(sx, sy, sw, sh) end
    lg.setColor(1, 1, 1); lg.draw(V.mapCanvas, 0, 0, 0, Art.PIXEL, Art.PIXEL)
  end
end
local function islandMap(g, i, fx, fy, cx, cy, k, bx, by, bw, bh, near)
  local sx, sy, sw, sh = lg.getScissor()
  local ax, ay = lg.transformPoint(bx, by); local ex, ey = lg.transformPoint(bx + bw, by + bh)
  lg.intersectScissor(ax, ay, max(0, ex - ax), max(0, ey - ay))
  color(LANDS[i][4]); rawRect("fill", bx, by, bw, bh)
  lg.setLineWidth(2)
  for wy = floor((fy * k - bh) / 34), M.dens[i] and -1e9 or floor((fy * k + bh) / 34) do          -- 물결
    for wx = floor((fx * k - bw) / 58), floor((fx * k + bw) / 58) do
      local x, y = cx - fx * k + wx * 58 + wy % 2 * 29, cy - fy * k + wy * 34
      lg.setColor(1, 1, 1, .1); lg.line(x - 8, y + 3, x - 3, y, x + 3, y, x + 8, y + 3)
    end
  end
  lg.push(); lg.translate(cx, cy); lg.scale(k); lg.translate(-fx, -fy)
  for n = 1, i == M.TOWN and 0 or min(2, #M.gates[i]) do                       -- 이웃 섬
    local j = M.gates[i][n].to
    local ox, oy = M.offset(i, j)
    lg.push(); lg.translate(ox, oy); mapLand(j, k, false); lg.pop()
  end
  for j = 1, M.dens[i] and 0 or 6 do if j ~= i and (i == M.TOWN or j == M.TOWN) then local ox, oy = M.offset(i, j); lg.push(); lg.translate(ox, oy); mapLand(j, k, false); lg.pop() end end   -- 가운데 마을 ↔ 섬
  if M.dens[i] then V.dv.mapLand(i, k) else mapLand(i, k, true) end
  lg.pop()
  mobs(g, i, near, fx, fy, cx, cy, k, bx, by, bw, bh)
  local function at(x, y) return cx + (x - fx) * k, cy + (y - fy) * k end
  for n = 1, #M.gates[i] do                       -- 건너가기 포탈: 바닷길 점선과 가는 섬 빛깔
    local s = M.gates[i][n]
    local x, y = at(s.x, s.y)
    for d = 1, floor(s.far / 162) - 1 do lg.setColor(1, 1, 1, .8); lg.circle("fill", x + s.dx * d * 162 * k, y + s.dy * d * 162 * k, 2) end
    V.vil.mark(x, y, 7, R.gateOpen(g, i, s))
  end
  if i == M.TOWN then for n = 1, #g.enemies do local e = g.enemies[n]; if e.gate and e.dead <= 0 then local x, y = at(e.hx, e.hy); spot(x, y, 6, GOLD) end end end      -- 문지기
  for n = 1, #M.safe[i] do
    local s = M.safe[i][n]
    local x, y = at(s.x, s.y)
    if n == 1 then color(INK); lg.polygon("fill", x - 15, y + 1, x, y - 15, x + 15, y + 1); lg.rectangle("fill", x - 10, y, 20, 12); color(CREAM); lg.polygon("fill", x - 10, y - 1, x, y - 11, x + 10, y - 1); lg.rectangle("fill", x - 7, y, 14, 9)
    else spot(x, y, 5, CREAM) end
  end
  V.dv.mapDoors(i, at, not near)
  for n = 1, #g.timed do
    local e = g.timed[n]
    if e.dir == i and (e.kind == "boss" or e.dead <= 0) then local x, y = at(e.hx, e.hy); spot(x, y, e.kind == "boss" and 9 or 6, e.kind ~= "boss" and GOLD or e.dead > 0 and DIM or RED) end
  end
  if g.spill > 0 and g.spillAt == i then local x, y = at(g.spillX, g.spillY); coin(x, y, 9) end
  if g.island == i then                           -- 나: 보는 쪽을 가리키는 화살
    local x, y = at(g.x, g.y)
    local dx, dy = V.dirX or g.face, V.dirY or 0
    color(INK); lg.polygon("fill", x + dx * 19, y + dy * 19, x - dx * 13 - dy * 14, y - dy * 13 + dx * 14, x - dx * 6, y - dy * 6, x - dx * 13 + dy * 14, y - dy * 13 - dx * 14)
    lg.setColor(.45, 1, .4); lg.polygon("fill", x + dx * 13, y + dy * 13, x - dx * 9 - dy * 9, y - dy * 9 + dx * 9, x - dx * 4, y - dy * 4, x - dx * 9 + dy * 9, y - dy * 9 - dx * 9)
  end
  lg.setScissor()
  if sx then lg.setScissor(sx, sy, sw, sh) end
end
local function frame(x, y, w, h)                  -- 지도 테두리: 안쪽 그늘 + 금빛 갈색
  for k = 0, 3 do lg.setColor(0, 0, 0, .3 - k * .06); lg.setLineWidth(2); lg.rectangle("line", x + 2 + k * 2, y + 2 + k * 2, w - 4 - k * 4, h - 4 - k * 4) end
  color(INK); lg.setLineWidth(6); lg.rectangle("line", x - 2, y - 2, w + 4, h + 4); color(EDGE); lg.setLineWidth(3); lg.rectangle("line", x, y, w, h)
end
local MAP = 208                                   -- 오른쪽 위 지도 한 변: 내 둘레 약 3200을 보여 준다
local function minimap(g)
  local x, y = W - MAP - 8, 104
  button("map", nil, x, y, MAP, MAP)
  lg.setColor(0, 0, 0, .35); lg.rectangle("fill", x + 4, y + 6, MAP, MAP)
  V.pixelBegin(); islandMap(g, g.island, g.x, g.y, x + MAP / 2, y + MAP / 2, MAP / 3200, x, y, MAP, MAP, true); V.pixelEnd()
  frame(x, y, MAP, MAP)
  -- 낮·밤: 해·달과 바뀔 때까지 남은 만큼 줄어드는 막대
  local day, bx = R.isDay(g), x - 72
  color(INK, .85); prect(bx, y, 60, 78, 10); color(EDGE); pframe(bx, y, 60, 78, 10, 2)
  if day then V.sky.sun(bx + 30, y + 31, 48) else V.sky.moon(bx + 30, y + 31, 48) end
  color(LINE); prect(bx + 8, y + 60, 44, 10, 0)
  color(day and GOLD or ELEMENT[5]); prect(bx + 8, y + 60, max(2, floor(22 * R.skyLeft(g) / R.DAY_TIME + .5) * 2), 10, 0)
end

-- 왼쪽 위: 내 동물 얼굴 + 레벨 띠 + 경험치 막대(%). 오른쪽 위: 돈·다이아·호리병을 칸마다 따로
local header                                    -- 묶음(지역 변수 200개 제한)
do
local function percent(v) return ("%d.%02d%%"):format(floor(v / 100), v % 100) end
local function pouchText(v) return V.number(floor(v / 1e6)) .. "/" .. V.number(v % 1e6) end
local function pill(x, y, w)
  lg.setColor(.05, .05, .1, .72); prect(x, y, w, 36, 8); color(EDGE, .8); pframe(x, y, w, 36, 8, 2)
end
function header(g)
  -- 레벨 띠와 경험치
  color(INK, .85); prect(60, 12, 262, 88, 10); color(EDGE); pframe(60, 12, 262, 88, 10, 2)
  color({ .5, .17, .16 }); prect(64, 16, 254, 42, 8); color({ .68, .25, .2 }); prect(64, 16, 254, 8, 0)
  outlined(memo("lv", g.level, level), 122, 17, 130, "left", 36, WHITE)
  local ratio = min(1, g.exp / R.expNeed(g.level))
  color(INK); prect(120, 64, 194, 28, 6); color(LINE); prect(122, 66, 190, 24, 4)
  if ratio > 0 then color(ELEMENT[1]); prect(122, 66, max(4, 190 * ratio), 24, 0) end
  outlined(memo("expPct", floor(ratio * 10000), percent), 122, 65, 190, "center", 24, WHITE)
  -- 프로필(내 사주): 빈 칸. 동물에 따라 바뀌지 않는다(2027-01-01 사용자 결정)
  local py = button("profile", nil, 8, 4, 108, 108) and 62 or 58
  color(EDGE); lg.circle("fill", 62, py, 54); color(INK); lg.circle("fill", 62, py, 50)
  color(EDGE); lg.circle("fill", 62, py, 48); color(PANEL); lg.circle("fill", 62, py, 42)
  -- 돈 · 다이아 / 호리병(찬 만큼 금빛)
  pill(372, 10, 162); coin(378, 28, 14); outlined(num("gold", g.gold), 404, 13, 122, "right", 24, GOLD)
  pill(562, 10, 150); Art.menuGem(568, 28); outlined(num("luck", g.luck), 594, 13, 110, "right", 24, CREAM)
  local fill = min(1, g.pouch / g.stats.pouch)
  pill(372, 56, 340)
  if fill > 0 then color(GOLD, .55); prect(376, 60, max(4, 332 * fill), 28, 0) end
  gourd(378, 74, .54 + .15 * (V.gourd or 0), fill)
  outlined(memo("pouch", floor(g.pouch) * 1e6 + floor(g.stats.pouch), pouchText), 404, 59, 300, "right", 24, CREAM)
  minimap(g)
  outlined(M.REGIONS[g.island].name, 520, 318, 184, "center", 24, CREAM)
  if g.era > 1 then outlined(memo("era", g.era, function(v) return v .. "운" end), 520, 346, 184, "center", 24, GOLD) end
  local b = g.bosses[g.island] or V.noBoss          -- 가운데 마을엔 신수가 없다
  if b.dead <= 0 and b.moved and (b.x - g.x) ^ 2 + (b.y - g.y) ^ 2 < 640 ^ 2 then
    hpBar(116, 240, 372, 34, b.hp / b.maxHp, RED, hpText(b))
    box(242, 278, 120, 44, INK, 9); box(245, 281, 114, 38, ELEMENT[b.element + 1], 8)
    text(memo("bossGain", b, function(o) return G.elementHanja[o.element + 1] .. " " .. o.gain end), 242, 282, 120, "center", 36, INK)
  end
end
end

-- 오행이 올려 주는 능력(십이지 창 능력치 판에 쓴다. 왼쪽 정보판은 없앴다, 2026-12-28)
local ABILITY = {
  { "체력", function(s) return s.hp end, function(v) return V.number(v) end },
  { "공격", function(s) return s.atk end, function(v) return V.number(v) end },
  { "회복", function(s) return s.hp * s.regen * s.regenSpeed + s.regenFlat end, function(v) return (v < 100 and ("%.1f"):format(floor(v * 10 + 1e-6) / 10) or V.number(v)) .. "/초" end },
  { "방어", function(s) return s.def end, function(v) return V.number(v) end },
  { "부하", function(s) return s.palSum end, function(v) return V.number(v) end },
}
V.glow = { 0, 0, 0, 0, 0 }
local function veil() button("veil", nil, 0, 0, W, H); lg.setColor(Skin.on and .12 or .03, Skin.on and .08 or .03, Skin.on and .05 or .07, Skin.on and .62 or .82); lg.rectangle("fill", 0, 0, W, H) end

-- 확정 결과: 확정으로 얻은 동물 조각(동물 그림 + "+n"), 4칸씩. 없으면 "공명 없음"
function V.drawGot(g)
  local list = V.got
  local rows = math.max(1, math.ceil(#list / 4))
  local h = 220 + rows * 170
  local y0 = floor((H - h) / 2)
  veil()
  V.sheet("얻은 조각", 40, y0, 640, h)
  if #list == 0 then
    text("공명 없음", 0, y0 + 110, W, "center", 36, CREAM)
    text("공명한 기둥이 있어야 조각", 0, y0 + 160, W, "center", 24, DIM)
  end
  for k, e in ipairs(list) do
    local col, row = (k - 1) % 4, floor((k - 1) / 4)
    local cnt = row < rows - 1 and 4 or #list - (rows - 1) * 4
    local x = CX + (col - (cnt - 1) / 2) * 148
    local y = y0 + 96 + row * 170
    box(x - 66, y, 132, 156, CARD, 12)
    lg.setColor(1, 1, 1); Art.center(Art.get(ART[1][e[1] + 1]), x, y + 62, 96)
    outlined(e[3], x - 66, y + 112, 132, "center", 36, GOLD)
  end
  local dy = button("gotOk", nil, CX - 130, y0 + h - 104, 260, 84) and 4 or 0
  box(CX - 130, y0 + h - 100 + dy, 260, 72, GOLD, 12); text("확인", CX - 130, y0 + h - 84 + dy, 260, "center", 36, INK)
end
local function fortune(g)
  veil()
  V.sheet("대운", 14, 360, 692, 470)
  for i = 1, 3 do
    local f, x = R.FORTUNES[g.choices[i]], 30 + (i - 1) * 224
    local held = button("fortune", i, x, 430, 212, 360) and 6 or 0
    box(x, 430 + held, 212, 360, CARD, 14)
    color(ELEMENT[f.element + 1]); lg.setLineWidth(4); lg.rectangle("line", x + 3, 433 + held, 206, 354, 12); lg.circle("fill", x + 106, 540, 54)
    text(G.elementHanja[f.element + 1], x, 517, 212, "center", 48, INK)
    text(f.name, x, 630, 212, "center", 24); text(f.text, x + 6, 680, 200, "center", 24, GOLD)
  end
end

-- ── 동물 칸: 화면 밑 8칸과 십이지 창 ──
local function lock(x, y, a)
  color(CREAM, a); lg.rectangle("fill", x - 12, y, 24, 18, 3)
  lg.setLineWidth(4); lg.arc("line", "open", x, y, 8, pi, 2 * pi)
end
function V.crown(x, y, w)
  V.crownArt = V.crownArt or Art.glyph({ "k...k...k", "kk.kyk.kk", "kykkykkyk", "kyyyyyyyk", "kyoyoyoyk", "kkkkkkkkk" }, { k = INK, y = GOLD, o = RED })
  lg.setColor(1, 1, 1); Art.icon(V.crownArt, x, y, w)
end
function V.canFill(g)                              -- 팀에 없는 동물을 가졌나
  for a = 0, 11 do
    if R.grade(g, a) > 0 then
      local used = false
      for k = 1, R.TEAM do if g.team[k] == a then used = true end end
      if not used then return true end
    end
  end
  return false
end
-- 칸 자리: 대장은 크게(96), 부하 다섯은 작게(84). 2026-12-31 사용자 요청으로 줄임(전 112·96)
function V.slotBox(k) if k == 1 then return 70, 1110, 96 end return 182 + (k - 2) * 96, 1120, 84 end
-- 한 칸. picked: 십이지 창에서 고른 칸
local function slot(g, k, x, y, size, picked)
  local open, a = k <= R.teamOpen(g), g.team[k]
  button("slot", k, x, y, size, size)
  box(x, y, size, size, open and CARD or INK, 12, open and .95 or .75)
  if k == 1 then color(GOLD); lg.setLineWidth(6); lg.rectangle("line", x - 3, y - 3, size + 6, size + 6, 14) end   -- 대장: 금테 + 왕관
  if not open then
    lock(x + size / 2, y + size * .3, .4)
    text(memo(SLOT_KEYS[k], R.TEAM_OPEN[k], level), x - 10, y + size - 32, size + 20, "center", 24, DIM)
  elseif a < 0 then
    color(CREAM, .55); lg.rectangle("fill", x + size / 2 - 4, y + size / 2 - 18, 8, 36); lg.rectangle("fill", x + size / 2 - 18, y + size / 2 - 4, 36, 8)
  else
    color(ELEMENT[R.element(a) + 1]); lg.setLineWidth(4); lg.rectangle("line", x + 2, y + 2, size - 4, size - 4, 10)
    local away = V.strip.lifted(k)                  -- 끌려 나간 동물은 흐리게
    lg.setColor(1, 1, 1, away and .3 or 1); V.strip.face(a, max(1, R.slotGrade(g, k)), x, y, size)
    if not away then outlined(memo(SLOT_KEYS[k], R.slotLevel(g, k), V.strip.levelText), x - 10, y + size - 28, size + 20, "center", 24, CREAM) end
  end
  if k == 1 then V.crown(x + 22, y + 16, 40) end
  if open and a >= 0 then V.sky.mark(g, a, x + size - 16, y + 18, V.time) end   -- 해 = 양, 달 = 음. 지금 세진 때면 밝다
  if k > 1 and open and a < 0 and V.canFill(g) then color(GOLD, .45 + .45 * sin(V.time * 5)); lg.setLineWidth(5); lg.rectangle("line", x - 3, y - 3, size + 6, size + 6, 14) end   -- 넣을 동물이 있는 빈 칸
  if picked then color(WHITE, .7 + .3 * sin(V.time * 6)); lg.setLineWidth(5); lg.rectangle("line", x - 5, y - 5, size + 10, size + 10, 15) end
end
local function news(g)          -- 강화할 수 있으면 십이지 단추에 금빛 점
  for a = 0, 11 do if R.canGrowAny(g, a) then return true end end
  return R.canHolyAny(g)
end
local SET_KEYS, SET_FMT = {}, {}
for e = 1, 5 do SET_KEYS[e] = "set" .. e; SET_FMT[e] = function(n) return G.elementHanja[e] .. " " .. n .. "마리 ×" .. R.SET_POWER end end
V.PAIR_LABEL = {}                        -- 음양 짝: "木 음양 ×1.6"
for e = 1, 5 do V.PAIR_LABEL[e] = G.elementHanja[e] .. " 음양 ×" .. R.YINYANG_POWER end
local function teamBar(g, picked)       -- picked: 십이지 창에서 고른 칸(창에서도 같은 자리에 그린다)
  if Skin.on then color(INK); prect(56, 1100, 608, 116, 12) else panel(56, 1100, 608, 116, .75) end
  for k = 1, R.TEAM do local sx, sy, sz = V.slotBox(k); slot(g, k, sx, sy, sz, k == picked) end
  if V.slotGlow > 0 then local x, sy, sz = V.slotBox(R.teamOpen(g)); color(GOLD, V.slotGlow); lg.setLineWidth(6); lg.rectangle("line", x - 6, sy - 6, sz + 12, sz + 12, 15) end
  if not picked and V.strip.slot then return end   -- 후보 줄이 열리면 그 자리(프리셋·관계 줄)를 덮는다
  V.strip.presets(g, picked ~= nil)
  local y = 1072                                   -- 관계 줄(y - 58)은 프리셋 바로 위
  if not picked and #g.pals == 0 and R.teamOpen(g) > 1 and V.canFill(g) then outlined("부하를 넣어 보세요", 0, y - 56, W, "center", 24, GOLD) end
  -- 소환 동물 관계: 칸 위에 관계 이름과 효과
  local s, bx = g.synergy, 24
  for e = 1, 5 do                                 -- 셋 모임: 같은 오행 3마리 이상
    local n = g.stats.same[e]
    if n >= R.SET_NEED then
      local label = memo(SET_KEYS[e], n, SET_FMT[e])
      local w = font[24]:getWidth(label) + 20
      box(bx, y - 58, w, 36, INK, 8, .85); color(ELEMENT[e]); pframe(bx, y - 58, w, 36, 8, 3)
      text(label, bx, y - 54, w, "center", 24, ELEMENT[e])
      bx = bx + w + 8
    end
    if g.stats.yinyang[e] then                    -- 음양 짝: 같은 오행 양·음 동물 함께(토 빼고)
      local label = V.PAIR_LABEL[e]
      local w = font[24]:getWidth(label) + 20
      box(bx, y - 58, w, 36, INK, 8, .85); color(ELEMENT[e]); pframe(bx, y - 58, w, 36, 8, 3)
      text(label, bx, y - 54, w, "center", 24, ELEMENT[e])
      bx = bx + w + 8
    end
  end
  for i = 1, #SYN do
    local kind = SYN[i][1]
    local n = s.count[kind] or 0
    if n > 0 then
      if kind == "trio" then for e = 1, 5 do if s.trio[e] > 0 then n = 10 + e - 1 end end end
      local c, label = Skin.pen(SYN_COLOR[kind]), memo(SYN_KEYS[i], n, SYN_FMT[i])
      local w = font[24]:getWidth(label) + 20
      if bx + w > W - 16 then break end
      box(bx, y - 58, w, 36, INK, 8, .85); color(c); lg.setLineWidth(3); lg.rectangle("line", bx, y - 58, w, 36, 8)
      text(label, bx, y - 54, w, "center", 24, c)
      bx = bx + w + 8
    end
  end
end
-- ── 십이지 창: 위 능력치 다섯(statview.lua) · 가운데 동물 12칸 · 명식판 돌리기 · 아래는 들판과 같은 자리의 동물 칸 ──
local teamPanel                                    -- 파일 하나의 지역 변수는 200개까지라 묶어 둔다
do
V.TEAM_UP = -92                                   -- 창 안의 동물 칸은 들판보다 이만큼 위에(2027-01-01 사용자 요청: 창을 조금 작게, 단추를 위로)
function teamPanel(g)
  veil()
  V.sheet("십이지", 10, 58, 700, 1140)
  V.stat.top(g, 20, 102)                          -- 맨 위: 목화토금수 능력치 다섯 + 자세히 보기(느낌표)
  -- 오행 갈래: 전체 · 목화토금수. 어느 갈래든 센 동물부터 나온다
  color(INK); prect(18, 236, 500, 56, 10)
  for e = 0, 5 do
    local tx, on = 22 + e * 82, (V.filter or 0) == e
    button("filter", e, tx, 228, 82, 70)
    if on then box(tx, 240, 78, 44, GOLD, 8) end
    if e == 0 then text("전체", tx, 250, 78, "center", 24, on and INK or CREAM)
    else text(G.elementHanja[e], tx, 242, 78, "center", 36, on and INK or ELEMENT[e]) end
  end
  local dy = button("swapMode", nil, 560, 228, 140, 68) and 4 or 0
  box(570, 244 + dy, 122, 36, V.swap and GOLD or LINE, 8)
  do local c = Skin.pen(INK); Skin.setFont(V.tagFont); lg.setColor(c[1], c[2], c[3]); Skin.printf("조각 교환", 570, 250 + dy, 122, "center") end
  V.list.draw(g, V.filter, 304, 566, V.swap)
  -- 동물 칸. 칸을 고르고 위에서 동물을 누르면 들어간다
  local c = Skin.pen(GOLD)
  Skin.setFont(font[24]); lg.setColor(c[1], c[2], c[3])
  Skin.printf(V.swap and "조각 " .. R.EXCHANGE .. "개 → 윗등급 조각 1개" or memo("teamPw", floor(R.teamPower(g)), function(v) return "팀 전투력 " .. V.number(v) end), 20, 882, 680, "center")
  lg.push(); lg.translate(0, V.TEAM_UP); Skin.dy = V.TEAM_UP
  teamBar(g, V.slot or 0)
  local s = V.slot
  local two = s and s > 1 and g.team[s] >= 0
  local ax = two and 170 or 250
  dy = button("autoTeam", nil, ax, 1222, 220, 62) and 2 or 0
  box(ax, 1228 + dy, 220, 46, GOLD); text("자동 배치", ax, 1233 + dy, 220, "center", 36, INK)
  if two then
    dy = button("unslot", nil, 410, 1222, 140, 62) and 2 or 0
    box(410, 1228 + dy, 140, 46, LINE); text("빼기", 410, 1233 + dy, 140, "center", 36, CREAM)
  end
  lg.pop(); Skin.dy = 0
  dy = button("team", nil, 634, 22, 86, 86) and 4 or 0
  Skin.close(646, 30 + dy)
end
end

-- ── 메뉴: 배경 없이 그림만, 아래에 검은 테두리 흰 글자. 왼쪽 위(설정·우편·VIP·장신구·축지부·운세)와 오른쪽 세로(상점·명식·십이지) ──
local MENU = {                                    -- {단추, 그림, 글자, 가운데 x, 위 y}
  { "settings", "menu/settings", "설정", 56, 124 }, { "mail", "menu/mail", "우편", 160, 124 }, { "vip", "menu/vip", "VIP", 264, 124 }, { "gear", "menu/gear", "장신구", 56, 226 }, { "swift", "menu/swift", "축지부", 160, 226 }, { "fate", "menu/fate", "운세", 264, 226 },   -- 프로필은 맨 왼쪽 위 둥근 칸을 누른다(2027-01-01 사용자 요청)
  { "shop", "menu/shop", "상점", 666, 376 }, { "pillars", "menu/pillars", "명식", 666, 482 }, { "book", "menu/book", "십이지", 666, 588 }, { "tasks", "menu/tasks", "퀘스트", 666, 694 }, { "week", "menu/week", "던전", 666, 800 },
}
local function menu(g)
  for k = 1, #MENU do
    local m = MENU[k]
    local id, x, y = m[1], m[4], m[5]
    local dy = button(id, nil, x - 48, y - 2, 96, 102) and 4 or 0
    lg.setColor(1, 1, 1)
    Art.menuIcon(Art.menu(m[2]), x, y + 34 + dy)
    if id == "vip" then text("貴", x - 30, y + 21 + dy, 60, "center", 24, CREAM) end      -- 귀인(貴人) 금패
    if id == "swift" and g.swiftT > 0 then         -- 축지부: 쓰는 중이면 이름 대신 남은 시간
      outlined(memo("swiftT", math.ceil(g.swiftT), function(v) return ("%d:%02d"):format(floor(v / 60), v % 60) end), x - 60, y + 64 + dy, 120, "center", 24, GOLD)
    else outlined(m[3], x - 60, y + 64 + dy, 120, "center", 24, WHITE) end
    if id == "swift" then outlined(memo("swiftN", g.swift, tostring), x - 4, y + 32 + dy, 46, "right", 24, g.swift > 0 and CREAM or DIM) end
    if id == "pillars" and g.gold >= R.DRAW_COST or id == "book" and news(g) or id == "fate" and V.sv.news(g) or id == "tasks" and V.tv.news(g) or id == "week" and V.wv.news(g) then
      color(INK); lg.circle("fill", x + 31, y + 9, 10); color(GOLD); lg.circle("fill", x + 31, y + 9, 7 + sin(V.time * 6) * 1.5)
    end
  end
end
-- 설정: 소리 켜고 끄기 · 연습 모드(파일을 따로 열지 않고 여기서 들어간다, 2027-01-02. 출시판에서는 V.canPractice가 꺼져 안 보인다) · 처음부터
local function settingsMenu()
  veil()
  V.sheet("설정", 110, 440, 500, V.canPractice and 504 or 400)
  local dy = button("sound", nil, 150, 510, 420, 90) and 4 or 0
  box(150, 512 + dy, 420, 80, LINE, 12)
  Art.icon(Art.get("icons/sound"), 200, 552 + dy, 60, V.sound and 1 or .35)
  text("소리", 250, 534 + dy, 150, "left", 36, CREAM); text(V.sound and "켬" or "끔", 430, 534 + dy, 110, "right", 36, V.sound and GOLD or DIM)
  local y = 614
  if V.canPractice then
    dy = button(V.practice and "practiceOff" or "practiceOn", nil, 150, y, 420, 90) and 4 or 0
    box(150, y + 2 + dy, 420, 80, LINE, 12)
    Art.icon(Art.get("icons/q-attack"), 200, y + 42 + dy, 60)
    text(V.practice and "연습 끝내기" or "연습 모드", 250, y + 24 + dy, 290, "left", 36, V.practice and GOLD or CREAM); y = y + 104
  end
  if not V.practice then                            -- 연습 중에는 내 저장을 지우는 단추를 숨긴다
    dy = button("restart", nil, 150, y, 420, 90) and 4 or 0
    box(150, y + 2 + dy, 420, 80, LINE, 12)
    Art.icon(Art.get("icons/restart"), 200, y + 42 + dy, 60)
    text("처음부터", 250, y + 24 + dy, 290, "left", 36, CREAM)
  end
  y = y + 120
  dy = button("settings", nil, 230, y, 260, 80) and 4 or 0
  box(230, y + 4 + dy, 260, 72, GOLD); text("닫기", 230, y + 20 + dy, 260, "center", 36, INK)
end
local function restartMenu()
  veil()
  V.sheet("처음부터", 80, 480, 560, 320)
  text("지금까지 키운 것이 모두 사라짐", 80, 566, 560, "center", 24, DIM)
  local no = button("restartNo", nil, 110, 650, 240, 110) and 4 or 0
  box(110, 654 + no, 240, 96, LINE, 14); text("취소", 110, 678 + no, 240, "center", 36, CREAM)
  local yes = button("restartYes", nil, 370, 650, 240, 110) and 4 or 0
  box(370, 654 + yes, 240, 96, RED, 14); text("다시 시작", 370, 678 + yes, 240, "center", 36, CREAM)
end

-- 포탈: 갈 섬 고르기
local function portalMenu(g)
  veil()
  V.sheet("포탈", 16, 130, 688, 1084)
  for n = 1, 6 do
    local i = n == 1 and M.TOWN or n - 1               -- 맨 위는 가운데 마을
    local y, here = 190 + (n - 1) * 150, i == g.island
    local held = button("travel", i, 40, y, 640, 138)
    local dy, c = held and 4 or 0, ELEMENT[i] or GOLD
    box(40, y + dy, 640, 138, LANDS[i][4], 16); color(LANDS[i][1]); lg.rectangle("fill", 48, y + 8 + dy, 624, 122, 12)
    color(c); lg.setLineWidth(5); lg.rectangle("line", 42, y + 2 + dy, 636, 134, 14)
    lg.circle("fill", 112, y + 69 + dy, 40)
    if i == M.TOWN then text("마을", 62, y + 50 + dy, 100, "center", 36, INK) else text(G.elementHanja[i], 62, y + 46 + dy, 100, "center", 48, INK) end
    outlined(M.REGIONS[i].name, 172, y + 22 + dy, 300, "left", 36, CREAM)
    if g.home == i then color(CREAM); lg.polygon("fill", 178, y + 96, 198, y + 78, 218, y + 96); lg.rectangle("fill", 185, y + 96, 26, 17) end
    if here then outlined("여기", 232, y + 82 + dy, 90, "left", 24, GOLD) end
    if i ~= M.TOWN then
      lg.setColor(1, 1, 1, g.beaten[i] == 1 and .3 or 1); Art.center(Art.get("divine/" .. DIVINE[i]), 590, y + 69 + dy, 112)
      if g.beaten[i] == 1 then color(GOLD); lg.setLineWidth(12); lg.line(560, y + 72, 582, y + 96, 626, y + 44) end
    end
  end
  button("portal", nil, 230, 1110, 260, 90); box(230, 1114, 260, 80, GOLD); text("닫기", 230, 1134, 260, "center", 36, INK)
end

local function pushButton(id, arg, x, y, w, h, c, s)
  local dy = button(id, arg, x, y, w, h + 8) and 4 or 0
  box(x, y + dy, w, h, c); text(s, x, y + h / 2 - 20 + dy, w, "center", 36, c == GOLD and INK or CREAM)
end
-- 섬 지도: 지금 섬(또는 월드맵에서 고른 섬) 전체
local function bigMap(g)
  local i = V.mapAt or g.island
  veil()
  V.sheet(M.REGIONS[i].name, 10, 180, 700, 960)
  button("mapDrag", nil, 20, 220, 680, 760)         -- 끌어서 지도 옮기기(main.lua). 아래 단추가 이긴다
  local k = 318 / M.extent[i]
  V.pixelBegin(); islandMap(g, i, M.center[i].x - (V.panX or 0) / k, M.center[i].y - (V.panY or 0) / k, 360, 600, k, 20, 220, 680, 760); V.pixelEnd()
  frame(20, 220, 680, 760)
  dot(88, 1004, 5, RED); text("동물", 106, 992, 90, "left", 24); dot(228, 1004, 6, GHOST); text("요괴", 246, 992, 90, "left", 24)
  spot(370, 1004, 6, GOLD); text("우두머리", 386, 992, 130, "left", 24); spot(556, 1004, 9, RED); text("신수", 574, 992, 90, "left", 24)
  pushButton("world", nil, 60, 1030, 280, 84, LINE, "월드맵"); pushButton("map", nil, 380, 1030, 280, 84, GOLD, "닫기")
end
-- 월드맵: 오각형을 이룬 다섯 섬. 섬을 누르면 그 섬 지도
local function worldMap(g)
  local bx, by, bw, bh = 14, 220, 692, 760
  local k, cx, cy = .0172 / M.K, 360 + (V.panX or 0), 636 + (V.panY or 0)
  veil()
  V.sheet("월드맵", 10, 180, 700, 960)
  button("mapDrag", nil, bx, by, bw, bh)           -- 끌어서 지도 옮기기. 섬 단추가 이긴다
  -- 바다·섬·포탈 길은 들판과 같은 픽셀(한 칸 = 화면 2px)로: 반 크기 캔버스에 그려 2배로 올린다. 글자는 원래 해상도
  V.pixelBegin()
  local ax, ay = lg.transformPoint(bx, by); local ex, ey = lg.transformPoint(bx + bw, by + bh)
  lg.intersectScissor(ax, ay, ex - ax, ey - ay)     -- 끌어 옮긴 지도가 틀 밖으로 나가지 않게
  color(LANDS[5][4]); rawRect("fill", bx, by, bw, bh)
  lg.setLineWidth(2)
  for wy = 0, 21 do
    for wx = 0, 11 do
      local x, y = bx + 24 + wx * 60 + wy % 2 * 28 + sin(V.time * .7 + wy) * 5, by + 20 + wy * 34
      if x < bx + bw - 12 then lg.setColor(1, 1, 1, .09); lg.line(x - 8, y + 3, x - 3, y, x + 3, y, x + 8, y + 3) end
    end
  end
  lg.push(); lg.translate(cx, cy); lg.scale(k)
  for n = 1, 5 do
    local i = n == 1 and 2 or n == 2 and 1 or n    -- 위에 있는 섬부터(화 → 목·토 → 금·수)
    lg.push(); lg.translate(M.place[i].x - M.center[i].x, M.place[i].y - M.center[i].y); mapLand(i, k, false); lg.pop()
  end
  mapLand(M.TOWN, k, false)                        -- 가운데 마을(섬 가운데가 월드 가운데)
  lg.pop()
  button("mapIsland", M.TOWN, cx - 70, cy - 70, 140, 140)   -- 가운데 마을 단추
  for i = 1, 5 do
    local x, y = cx + M.place[i].x * k, cy + M.place[i].y * k
    button("mapIsland", i, x - 105, y - 105, 210, 210)
    local s = M.gates[i][1]                        -- 다음 섬으로 가는 포탈 한 쌍
    local ox, oy = x - M.center[i].x * k, y - M.center[i].y * k
    local gx, gy = ox + s.x * k, oy + s.y * k
    for d = 0, 8 do lg.setColor(1, 1, 1, .5 + .5 * sin(V.time * 4 - d)); lg.circle("fill", gx + s.dx * s.far * k * d / 8, gy + s.dy * s.far * k * d / 8, 2) end
    V.vil.mark(gx, gy, 5, g.opened[s.to] == 1); V.vil.mark(gx + s.dx * s.far * k, gy + s.dy * s.far * k, 5, g.opened[i] == 1)
    local b = M.gates[M.TOWN][i]                   -- 배꽃 마을에서 걸어가는 포탈
    V.vil.mark(cx + (b.x - M.center[M.TOWN].x) * k, cy + (b.y - M.center[M.TOWN].y) * k, 5, g.opened[i] == 1)
  end
  V.pixelEnd()
  local sx, sy, sw, sh = lg.getScissor()            -- 섬 이름표도 틀 안에서만
  ax, ay = lg.transformPoint(bx, by); ex, ey = lg.transformPoint(bx + bw, by + bh)
  lg.intersectScissor(ax, ay, ex - ax, ey - ay)
  outlined(M.REGIONS[M.TOWN].name, cx - 110, cy - 12, 220, "center", 24, CREAM)   -- 가운데 마을
  if g.island == M.TOWN then spot(cx + g.x * k, cy + g.y * k, 7 + sin(V.time * 5) * 1.5, { .45, 1, .4 }) end
  for i = 1, 5 do
    local x, y = cx + M.place[i].x * k, cy + M.place[i].y * k
    box(x - 24, y - 44, 48, 48, INK, 8); box(x - 21, y - 41, 42, 42, ELEMENT[i], 8); text(G.elementHanja[i], x - 21, y - 38, 42, "center", 36, INK)
    outlined(M.REGIONS[i].name, x - 110, y + 10, 220, "center", 24, CREAM)
    if g.home == i then color(INK); lg.polygon("fill", x - 58, y - 18, x - 42, y - 34, x - 26, y - 18); lg.rectangle("fill", x - 53, y - 19, 22, 15); color(CREAM); lg.polygon("fill", x - 53, y - 20, x - 42, y - 31, x - 31, y - 20); lg.rectangle("fill", x - 50, y - 20, 16, 12) end
    if g.beaten[i] == 1 then color(INK); lg.setLineWidth(10); lg.line(x + 30, y - 22, x + 40, y - 11, x + 58, y - 36); color(GOLD); lg.setLineWidth(5); lg.line(x + 30, y - 22, x + 40, y - 11, x + 58, y - 36) end
    local door = M.homeOf(g.island) == i and g.island > M.TOWN and M.doors[i]
    if door then                                   -- 굴 안이면 그 굴 입구에
      for n = 1, #door do if door[n].animal == M.dens[g.island].animal then spot(x + (door[n].x - M.center[i].x) * k, y + (door[n].y - M.center[i].y) * k, 7 + sin(V.time * 5) * 1.5, { .45, 1, .4 }) end end
    end
    if g.island == i then
      local mx, my = x + (g.x - M.center[i].x) * k, y + (g.y - M.center[i].y) * k
      spot(mx, my, 7 + sin(V.time * 5) * 1.5, { .45, 1, .4 })
    end
  end
  lg.setScissor(); if sx then lg.setScissor(sx, sy, sw, sh) end
  frame(bx, by, bw, bh)
  pushButton("mapIsland", g.island, 60, 1030, 280, 84, LINE, "섬 지도"); pushButton("map", nil, 380, 1030, 280, 84, GOLD, "닫기")
end

-- ── 시작: 내 사주 ──
V.birth = { year = 1995, month = 1, day = 1, hour = -1, sex = 0 }      -- sex: 1 남자, 2 여자, 0 아직 안 고름(대운의 방향)
local HOURS = G.branchNames
function V.turn(field, way)
  local b = V.birth
  if field == "year" then b.year = max(S.minYear, min(S.maxYear, b.year + way))
  elseif field == "month" then b.month = (b.month - 1 + way) % 12 + 1
  elseif field == "day" then b.day = (b.day - 1 + way) % S.daysIn(b.year, b.month) + 1
  else
    b.hour = (b.hour + 1 + way) % 13 - 1
    if b.hour < 0 then b.guess = nil end           -- 모름을 고를 때마다 시주를 새로 뽑는다
  end
  b.day = min(b.day, S.daysIn(b.year, b.month))
  b.pillars = nil
end
-- 시를 모르면 시주는 무작위(2026-12-30 사용자 요청): 시지(子~亥)를 뽑고, 시간(時干)은 전통 규칙대로 일간에서 정한다(갑기일 갑자시…)
function V.birthPillars()
  local b = V.birth
  if not b.pillars then
    b.pillars = S.pillars(b.year, b.month, b.day, b.hour)
    if b.hour < 0 then
      b.guess = b.guess or love.math.random(0, 11)
      local day = b.pillars[3]
      b.pillars[4] = G.index((G.stem(day) * 2 + b.guess) % 10, b.guess)
    end
  end
  return b.pillars
end
-- 시진의 시각(한국 표준시 30분 기준): 子시 23:30~1:30 …
function V.hourSpan(h) return ((h * 2 + 23) % 24) .. ":30~" .. (h * 2 + 1) .. ":30" end
local function stepper(field, label, x, w)
  local y = 246
  text(label, x, y - 36, w, "center", 24, DIM)
  local b = V.birth
  local up = button("turnUp", field, x, y, w, 76) and 4 or 0; box(x, y + up, w, 72, LINE, 12)
  color(CREAM); lg.polygon("fill", x + w / 2 - 20, y + 46 + up, x + w / 2, y + 20 + up, x + w / 2 + 20, y + 46 + up)
  local value = field == "hour" and (b.hour < 0 and "모름" or HOURS[b.hour + 1] .. "시") or b[field]
  text(value, x, y + 84, w, "center", 48, GOLD)
  local down = button("turnDown", field, x, y + 146, w, 76) and 4 or 0; box(x, y + 146 + down, w, 72, LINE, 12)
  color(CREAM); lg.polygon("fill", x + w / 2 - 20, y + 170 + down, x + w / 2, y + 196 + down, x + w / 2 + 20, y + 170 + down)
end
-- keep: 옛 저장을 이어 하는 경우의 내 동물 번호(없으면 nil)
-- 타고난 명식의 오행 칩 다섯: 木+2% (글자 없는 오행은 흐리게). 시작 화면·프로필이 같이 쓴다
V.natalBuf = {}
function V.natalChips(natal, x, y, w, h, f)
  local n = R.natalCounts(natal, V.natalBuf)
  local gap = 8
  local cw = (w - gap * 4) / 5
  for e = 1, 5 do
    local cx = x + (e - 1) * (cw + gap)
    box(cx, y, cw, h, n[e] > 0 and ELEMENT[e] or INK, 8, n[e] > 0 and 1 or .55)
    text(G.elementHanja[e] .. "+" .. floor((R.natalMult(n[e]) - 1) * 100 + .5) .. "%", cx, y + (h - f) / 2 - 2, cw, "center", f, n[e] > 0 and INK or DIM)
  end
end
function V.drawBirth(keep)
  count = 0
  local p = V.birthPillars()
  if V.reading then                               -- 고른 뒤: 내 사주를 읽고 시작
    Skin.begin(); color(INK); lg.rectangle("fill", 0, 0, W, H); V.sv.draw(p, true, keep); Skin.finish(); return
  end
  -- 사주 자세히 창과 같은 두루마리(2027-01-01 사용자 결정)
  local home, P = G.stemElement(p[3]) + 1, require("src.view.paper")
  Skin.begin(); color(INK); lg.rectangle("fill", 0, 0, W, H); P.scroll()
  P.text("팔자키우기", 0, 110, W, "center", 50, P.GOLD)
  P.text(V.birth.hour == 0 and "밤 11:30 뒤에 태어났으면 다음 날로" or "태어난 날 (양력)", 0, 170, W, "center", 24, P.SOFT)
  stepper("year", "년", 62, 178); stepper("month", "월", 248, 126); stepper("day", "일", 382, 126); stepper("hour", "시", 516, 142)
  P.text(V.birth.hour < 0 and "몰라도 돼요" or V.hourSpan(V.birth.hour), 496, 474, 182, "center", 21, P.SOFT)
  -- 남자·여자: 10년마다 바뀌는 대운의 방향이 달라져 꼭 고른다
  local ask = V.askSex and abs(sin(V.time * 12)) or 0
  if ask > 0 then P.box(140, 500, 440, 94, { 1, .45, .3, .25 + .35 * ask }, 30, P.RED) end
  for k = 1, 2 do
    local x, on = 156 + (k - 1) * 212, V.birth.sex == k
    local dy = button("sex", k, x - 2, 502, 200, 86) and 4 or 0
    P.button(x, 512 + dy, 196, 62, k == 1 and "남자" or "여자", on, 30)
  end
  for i = 1, 4 do
    local x, guess = 88 + (i - 1) * 140, i == 4 and V.birth.hour < 0           -- 시 모름: 무작위 시주
    P.text(guess and "시주 ?" or PILLARS[i], x, 606, 124, "center", 25, i == 3 and P.RED or guess and P.SOFT or P.BROWN)
    Board.small(p[i], x + 19, 640, 86)
  end
  local y = 640 + Board.smallH(86) + 14
  V.natalChips(p, 64, y, 592, 46, 24)                -- 명식 오행 = 그 오행 동물 공격력·주문력
  y = y + 64
  P.box(62, y, 596, 1140 - y, P.CARD, 20)            -- 나는 누구: 자세한 풀이는 다음 장(내 사주)에서
  local animal, define = keep or p[1] % 12, S.define(p)
  local cut, mid = define:find(" · ", 1, true), (y + 1140) / 2
  lg.setColor(0, 0, 0, .18); lg.ellipse("fill", 150, mid + 66, 62, 13)
  lg.setColor(1, 1, 1); Art.stand(Art.get("cubs/" .. G.animalIds[animal + 1]), 150, mid + 66 - abs(sin(V.time * 3)) * 8, 150, true)
  P.text(define:sub(1, cut - 1), 252, mid - 82, 396, "left", 38, P.GOLD); P.text(define:sub(cut + #" · "), 252, mid - 30, 396, "left", 38)
  P.text("첫 대장 " .. G.animalNames[animal + 1], 252, mid + 28, 396, "left", 27, P.PEN[home])
  local dy = button("birthRead", nil, 190, 1144, 340, 112) and 4 or 0
  P.button(200, 1156 + dy, 320, 76, "내 사주 보기", true, 38)
  Skin.finish()
end

-- 연습 모드 단추: ◀ 동물 ▶ · 새끼·성체·왕·영수 / 평타·그 등급의 스킬들 / 내 레벨 -10 -1 +1 +10
V.STEPS, V.STEP_TEXT = { -10, -1, 1, 10 }, { "-10", "-1", "+1", "+10" }
local function practicePanel(g)
  local y, t = 704, R.heroTier(g)          -- 캐릭터 아래 빈 곳(이펙트를 가리지 않게. 2027-01-02 사용자 요청으로 44 올림). 아래 관계 표시(y 1015)를 덮지 않는 높이까지
  lg.push(); lg.translate(16, 0)
  panel(96, y - 6, 460, 62, .85)
  for k = -1, 1, 2 do
    local x = k < 0 and 102 or 252
    button("pAnimal", k, x + 16, y, 56, 50); box(x, y, 56, 50, CREAM, 10)
    text(k < 0 and "◀" or "▶", x, y + 7, 56, "center", 36, INK)
  end
  local name = R.nameOf(g.animal)
  local long = #name > 6                     -- 세 글자(호랑이·원숭이)는 작은 글씨로 한 줄에
  text(name, 150, y + (long and 13 or 7), 110, "center", long and 24 or 36, CREAM)
  for k = 1, 4 do
    local x = 314 + (k - 1) * 60
    button("pTier", k, x + 16, y, 56, 50); box(x, y, 56, 50, k == t and GOLD or DIM, 10)
    text(R.TIER_NAMES[k], x - 10, y + 13, 76, "center", 24, INK)
  end
  y = y + 64                                 -- 아래 줄: 평타·스킬. 켠 것만 나간다(처음에는 모두 꺼짐)
  local kit, moves = R.KIT[t], R.MOVES[g.animal]
  if moves then
    local rows = #kit > 1 and 2 or 1                 -- 두 칸씩
    panel(96, y - 6, 460, rows * 50 + 6, .85)
    for k = 0, #kit do
      local x, by = 102 + k % 2 * 226, y + floor(k / 2) * 50
      button("pSkill", k, x + 16, by, 222, 44); box(x, by, 222, 44, V.practiceK and V.practiceK[k] and GOLD or DIM, 10)
      text(k == 0 and "평타" or moves[kit[k]][1], x, by + 8, 222, "center", 24, INK)
    end
    y = y + rows * 50 + 8
  end
  panel(96, y - 6, 460, 56, .85)               -- 내 레벨: 올리고 내리기(2027-01-02 사용자 요청)
  for k = 1, 4 do
    local x = k < 3 and 102 + (k - 1) * 76 or 402 + (k - 3) * 76
    button("pLevel", V.STEPS[k], x + 16, y, 70, 44); box(x, y, 70, 44, CREAM, 10)
    text(V.STEP_TEXT[k], x, y + 8, 70, "center", 24, INK)
  end
  text(memo("practiceLv", g.level, level), 254, y + 8, 144, "center", 24, CREAM)
  y = y + 58
  panel(96, y - 6, 460, 56, .85); text("이동", 100, y + 8, 64, "center", 24, CREAM)      -- 이동 속도(2027-01-02 사용자 요청)
  for k = 1, 2 do
    local x = k == 1 and 166 or 250
    local w = k == 1 and 78 or 96
    button("pSpeed", k, x + 16, y, w, 44); box(x, y, w, 44, k == (V.practiceFast and 2 or 1) and GOLD or DIM, 10)
    text(k == 1 and "정상" or "빠르게", x, y + 8, w, "center", 24, INK)
  end
  button("practiceOff", nil, 356 + 16, y, 194, 44); box(356, y, 194, 44, CREAM, 10); text("연습 끝내기", 356, y + 8, 194, "center", 24, INK)
  lg.pop()
end

function V.blocked(g) return V.got ~= nil or V.settings or V.profile or V.fate or V.panel or V.pick or V.team or V.restart or V.portal or V.map or V.shop or V.gear or V.tasks or V.week or V.attend or g.pending > 0 end
function V.draw(g)
  count = 0
  world(g)
  lg.setLineStyle("rough")                       -- UI 선도 픽셀처럼(번짐 없이)
  if g.hp < g.stats.hp * .3 and g.down <= 0 then        -- 위험: 가장자리 붉은빛
    for i = 0, 5 do color(RED, .07); lg.setLineWidth(26 - i * 4); lg.rectangle("line", 0, 0, W, H) end
  end
  V.guideX, V.guideY = -999, -999
  local s = nearestSafe(g)
  if s and not g.dun then guideTo(g, s.x, s.y, "home") end
  if not g.dun and g.spill > 0 and g.spillAt == g.island then guideTo(g, g.spillX, g.spillY, "spill") end
  if V.blocked(g) then V.strip.close(); if not V.team then V.strip.cancel() end end    -- 다른 창이 뜨면 후보 줄·끌기는 그만둔다
  if g.dun then                                    -- 던전 안(2027-01-01 사용자 요청): 전투만 보이게. 남은 시간과 나가기 말고는 모두 숨긴다
    V.tv.hud(g)
  else
    header(g); menu(g); teamBar(g); V.strip.draw(g)
    if V.practice and not V.team then practicePanel(g) end
  end
  local st = V.stick
  if st then
    local b = g.boost or 0
    if b > 0 then                                -- 부스터: 테두리가 금빛으로 차오르고 미는 쪽에 불꽃 화살
      color(GOLD, .25 * b); lg.circle("fill", st.x, st.y, 92 + 6 * b); color(GOLD, b); lg.setLineWidth(8); lg.circle("line", st.x, st.y, 96 + 4 * sin(V.time * 14) * b)
      for k = 1, 2 do
        local d = 118 + k * 20 + sin(V.time * 14) * 4
        local x, y = st.x + st.mx * d, st.y + st.my * d
        color(k == 1 and GOLD or ELEMENT[2], b); lg.polygon("fill", x + st.mx * 16, y + st.my * 16, x - st.my * 20, y + st.mx * 20, x - st.mx * 2, y - st.my * 2, x + st.my * 20, y - st.mx * 20)
      end
    end
    lg.setLineWidth(5); color(b > .5 and GOLD or CREAM, .35 + .4 * b); lg.circle("line", st.x, st.y, 92); color(CREAM, .5 + .4 * b); lg.circle("fill", st.x + st.mx * 92, st.y + st.my * 92, 38)
  elseif V.hint then
    local p = sin(V.time * 2.2)
    lg.setLineWidth(5); color(CREAM, .5); lg.circle("line", CX, 960, 62); color(CREAM, .85); lg.circle("fill", CX + p * 50, 960, 24)
  end
  if V.flash > 0 then lg.setColor(1, 1, .9, V.flash * .8); lg.rectangle("fill", 0, 0, W, H) end
  if not (V.panel or V.pick) then Skin.begin() end  -- 창은 밝게. 명식판·뽑기는 제 그림이 따로 있다
  if V.got then V.drawGot(g) elseif g.pending > 0 then fortune(g)
  elseif V.restart then restartMenu() elseif V.settings then settingsMenu() elseif V.profile then V.sv.draw(V.sv.natal(g), false, g.natal[1] < 0 and g.animal < 12 and g.animal or nil, g) elseif V.fate then V.sv.drawFate(g)
  elseif V.shop then V.gv.shop(g) elseif V.gear then V.gv.gear(g) elseif V.quest then V.gv.quest(g)
  elseif V.tasks then V.tv.draw(g)
  elseif V.week then V.wv.draw(g)
  elseif V.attend then V.at.draw(g)
  elseif V.portal then portalMenu(g) elseif V.map then (V.world and worldMap or bigMap)(g)
  elseif V.panel then veil(); Board.draw(g)
  elseif V.pick then veil(); Board.drawPick(g)
  elseif V.team then teamPanel(g); if V.stat.open and not V.animal then V.stat.draw(g) end; if V.animal then V.av.draw(g, V.animal); if V.place then V.av.drawPlace(g, V.animal) end end end
  Skin.finish()
  if not V.animal and (V.team or not V.blocked(g)) then V.strip.drawDrag(g) end
  if V.noticeTime > 0 then outlined(V.notice, 0, 300, W, "center", 48, GOLD, min(1, V.noticeTime * 2)) end
end

-- 지금 위아래로 넘기는 것: 사주 자세히 창 또는 십이지 목록(press·move·release·wheel)
function V.scroll() return V.sv.deep and V.sv or V.list end
function V.load()
  Skin.ink(V.STRONG, { .05, .46, .5 }); Skin.ink(SYN_COLOR.trio, { .72, .42, .02 }); Skin.ink(SYN_COLOR.season, { .72, .42, .02 }); Skin.ink(SYN_COLOR.pair, { .72, .42, .02 })
  Skin.load({ INK = INK, PANEL = PANEL, CARD = CARD, LINE = LINE, EDGE = EDGE, CREAM = CREAM, DIM = DIM, GOLD = GOLD, RED = RED, ELEMENT = ELEMENT })
  -- 글꼴: Neo둥근모(16px 격자, OFL). 픽셀이 고르게 16의 배수로만 키운다(2026-12-29 사용자 결정).
  -- 코드의 크기 이름 24·36·48·72는 그대로 두고 실제 크기만 바꾼다. 한자·기호는 Galmuri11(12px 격자)이 같은 픽셀 굵기로 대신 그린다
  for size, px in pairs({ [24] = 32, [36] = 32, [48] = 48, [72] = 64 }) do
    local f = lg.newFont("assets/fonts/neodgm.ttf", px, "mono")
    local back = lg.newFont("assets/fonts/Galmuri11.ttf", px * 12 / 16, "mono")
    f:setFilter("nearest", "nearest"); back:setFilter("nearest", "nearest")
    f:setFallbacks(back)
    font[size] = f
    if size == 24 then V.tagFont = back end          -- 동물 창 속성 단추의 작은 글자(Galmuri11 24px)
  end
  -- 체력 막대 숫자·능력치 숫자(2026-12-30 사용자 요청으로 작게)
  V.barFont = require("src.view.barfont")()
  V.lvFont = require("src.view.barfont")(true)       -- 체력 막대 아래 내 레벨(14px)
  V.hpFont = lg.newFont("assets/fonts/neodgm.ttf", 22, "mono"); V.hpFont:setFilter("nearest", "nearest")
  V.signFont = lg.newFont("assets/fonts/neodgm.ttf", 16, "mono"); V.signFont:setFilter("nearest", "nearest")      -- 굴 표지판의 권장 레벨(글꼴의 원래 격자 크기라 또렷하다)
  font[22] = V.hpFont                                -- 부하 피해 숫자
  Skin.face(font[24], 28, 32); Skin.face(font[36], 30, 32); Skin.face(font[48], 42, 48); Skin.face(font[72], 58, 64); Skin.face(V.tagFont, 21, 26); Skin.face(V.hpFont, 20, 22)
  V.hanja = require("src.view.hanja"); V.hanja.load()      -- 강·약, 데미지 숫자의 오행 한자
  buildIslands(); buildRelief()
  V.tiles = require("src.view.tiles"); V.tiles.load()
  V.fine = require("src.view.fineland"); V.fine.load()
  V.vil = require("src.view.townview"); V.vil.init({ outlined = outlined, time = function() return V.time end, ELEMENT = ELEMENT, CREAM = CREAM, GOLD = GOLD }); V.vil.load()
  canvas = lg.newCanvas(W, H); canvas:setFilter("linear", "linear")                -- 들판(2027-01-01: 화면과 같은 크기로. 도형·글자 가장자리가 부드럽다)
  V.mapCanvas = lg.newCanvas(W / Art.PIXEL, H / Art.PIXEL); V.mapCanvas:setFilter("nearest", "nearest")      -- 지도는 한 칸 2px 그대로
  V.landSheet = lg.newCanvas(W / Art.PIXEL + 2, H / Art.PIXEL + 2); V.landSheet:setFilter("nearest", "nearest")
  -- 들판·단추 그림은 미리 읽어 걷는 중에 끊기지 않게 한다
  for i = 1, 6 do
    Art.get(HOUSE_ART[i])
    for k = 1, #PROPS[i] do Art.get(PROPS[i][k]) end
    for k = 1, #PROPS[i].trees do Art.get(PROPS[i].trees[k]) end
    for k = 1, 6 do Art.get(DETAILS[i][k]) end
    Art.get(PROPS[i].marks[1]); Art.get(PROPS[i].marks[2]); Art.get(DETAILS[i].flat)
  end
  for k = 1, #MENU do Art.menu(MENU[k][2]) end; Art.menu("menu/gem")
  Art.get("field/portal"); Art.get("field/jangseung"); Art.get("icons/sound")
  require("src.view.season").load(Art)              -- 계절 신수 임시 그림
  V.levelFx = require("src.view.levelfx"); V.levelFx.load()      -- 레벨 업 이펙트
  V.fx = require("src.view.strikefx")
  V.fx.load(Art)
  V.bugs = require("src.view.flutter")
  V.motion = require("src.view.motion")              -- 십이지 48마리의 걷기·공격 장면
  V.pv = require("src.view.palview"); V.pv.init({ ART = ART, ELEMENT = ELEMENT, fx = V.fx })      -- 소환 동물(요정)
  V.sx = require("src.view.skillfx"); V.sx.init({ Art = Art, pv = V.pv })      -- 호랑이·토끼·뱀·말의 공격 모습
  V.sky = require("src.view.sky"); V.sky.load()
  V.dv = require("src.view.denview"); V.dv.init({ outlined = outlined, bold = V.boldOutlined, signFont = V.signFont, face = V.face, time = function() return V.time end, ELEMENT = ELEMENT, CREAM = CREAM, GOLD = GOLD, LANDS = LANDS, base = V.tiles.base })   -- 열두 동물 굴
  V.av = require("src.view.animalview")
  V.sv = require("src.view.sajuview")               -- 내 사주(시작·프로필)·오늘의 운세
  V.sv.init({ skin = Skin, sheet = V.sheet, small = V.tagFont, font = font, pillar = Board.small, pillarH = Board.smallH, hourSpan = V.hourSpan, sex = function() return V.birth.sex end, birthDate = function() local b = V.birth; return { b.year, b.month, b.day, b.hour } end, button = button, text = text, outlined = outlined, box = box, memo = memo, veil = veil, prect = prect, pframe = pframe, pring = pring, natalChips = V.natalChips, birth = V.birthPillars, time = function() return V.time end,
    ELEMENT = ELEMENT, INK = INK, CARD = CARD, LINE = LINE, CREAM = CREAM, DIM = DIM, GOLD = GOLD })
  local function close(id)                            -- 창 오른쪽 위 닫기(×)
    local dy = button(id, nil, 612, 22, 90, 86) and 4 or 0
    Skin.close(624, 32 + dy)
  end
  V.av.init({ stamp = Board.stamp, skin = Skin, tagFont = V.tagFont, motion = V.motion, bugs = V.bugs, hero = function(t, a) return lookArt(t, a, "side") end, width = function(size, s) return Skin.width(font[size], s) end, close = close, stoneArt = V.stoneArt, RED = RED, bar = bar, button = button, text = text, outlined = outlined, panel = panel, box = box, memo = memo, veil = veil, number = V.number, prect = prect, pframe = pframe, bar = bar, lock = lock, level = level,
    grade = function() return V.animal and V.animal > 11 and R.HOLY_GRADE or V.grade or 1 end, face = V.face, slot = function() return V.slot end, crown = V.crown, time = function() return V.time end, mouse = function() return V.mx, V.my end,
    ART = ART, ELEMENT = ELEMENT, EDGE = EDGE, PANEL = PANEL, INK = INK, CARD = CARD, LINE = LINE, CREAM = CREAM, DIM = DIM, GOLD = GOLD })
  V.portrait = require("src.view.portrait"); V.portrait.load()                 -- 십이지 창 초상화(고화질)
  V.list = require("src.view.animallist")          -- 십이지 창 목록
  V.list.init({ portrait = V.portrait, skin = Skin, strip = function() return V.strip end, small = V.tagFont, button = button, text = text, outlined = outlined, box = box, bar = bar, memo = memo, prect = prect, pframe = pframe, level = level, face = V.face, arrow = V.av.arrow,
    time = function() return V.time end, glow = function(a, t) return V.cardGlow > 0 and V.cardAnimal == t * 100 + a and V.cardGlow or 0 end,
    ELEMENT = ELEMENT, EDGE = EDGE, INK = INK, CARD = CARD, LINE = LINE, CREAM = CREAM, DIM = DIM, GOLD = GOLD, PALE = { .87, .79, .66 } })
  V.strip = require("src.view.teamstrip")          -- 전장 아래 동물 칸: 끌기·후보 줄·프리셋
  V.strip.init({ portrait = V.portrait, window = function() return V.team end, button = button, text = text, outlined = outlined, panel = panel, box = box, memo = memo, number = V.number, prect = prect, pframe = pframe, level = level,
    slotBox = function(k) local x, y, s = V.slotBox(k); return x, y + (V.team and V.TEAM_UP or 0), s end, skin = Skin, face = V.face, time = function() return V.time end, ART = ART, ELEMENT = ELEMENT, INK = INK, CARD = CARD, LINE = LINE, CREAM = CREAM, DIM = DIM, GOLD = GOLD, RED = RED })
  V.tv = require("src.view.taskview")
  V.gv = require("src.view.gearview")
  V.gain = require("src.view.gainpop")              -- 얻은 능력치: 캐릭터 왼쪽 아이콘 + 초록 숫자
  V.gain.init({ outlined = outlined, number = V.number, font = font, time = function() return V.time end })
  V.gainIcon = {}                                   -- 1~5 오행 능력치, 이름 = 퀘스트 보상 종류(tasks.lua)
  local gainArt = require("src.view.gainart")
  V.popIcon = {}                                    -- 몬스터를 잡았을 때 알림에만 쓰는 오행 아이콘: 모두 초록 하트와 같은 크기(18칸 × 2)
  for e = 1, 5 do
    local d = gainArt.STAT[e]
    local art = d and Art.glyph(d[1], d[2])
    V.gainIcon[e] = function(x, y, size, a) Art.icon(Art.get(V.GAIN_ICON[e]), x, y, size, a) end
    V.popIcon[e] = function(x, y, size, a) Art.icon(art or Art.get(V.GAIN_ICON[e]), x, y, size, a) end; Art.get(V.GAIN_ICON[e])
  end
  V.powerArt = {}                                   -- 속성 공격력 아이콘: 날이 그 오행 색인 칼(코드 그림)
  for e = 1, 5 do
    local c = ELEMENT[e]
    local paint = { k = INK, w = { .5 + c[1] * .5, .5 + c[2] * .5, .5 + c[3] * .5 }, c = c, y = GOLD, b = { .6, .38, .22 } }
    V.powerArt[e] = Art.glyph({ "...........kkkk", "..........kwwck", ".........kwwcck", "........kwwcck.", ".......kwwcck..", "......kwwcck...", ".kk..kwwcck....", ".kykkwccck.....", ".kyykwcck......", "..kyyyck.......", "...kyyyk.......", "..kbkkyyk......", ".kbk..kkk......", "kbk............", "kk............." }, paint)
    local blade = Art.glyph(gainArt.BLADE, paint)
    V.gainIcon[V.POWER_KEY[e]] = function(x, y, size, a) Art.icon(V.powerArt[e], x, y, size, a) end
    V.popIcon[V.POWER_KEY[e]] = function(x, y, size, a) Art.icon(blade, x, y, size, a) end
  end
  for _, kind in ipairs({ "gold", "luck", "stones", "scrolls", "incense", "swift" }) do V.gainIcon[kind] = function(x, y, size, a) V.tv.gift(kind, x, y, size, a) end end
  V.drop = require("src.view.dropview")            -- 떨어지는 아이템과 등급 빛
  V.drop.init({ outlined = outlined, time = function() return V.time end, land = function() V.gain.ring() end })
  V.dropArt = { gold = function(x, y) coin(x, y, 9) end }
  V.dropArt.scrolls, V.dropArt.stones = V.drop.icon("items/scroll"), V.drop.icon("items/stone"); V.dropArt.luck = function(x, y) diamond(x, y) end
  for e = 1, 5 do                                   -- 영수 조각: 금테 두른 그 오행 색 보석(코드 그림)
    local c = ELEMENT[e]
    local gem = Art.glyph({ ".......kkk.......", "......kyyyk......", ".....kywwcyk.....", "....kywwcccyk....", "...kywwccwccyk...", "..kywwcccccccyk..", ".kywwcccwccccdyk.", "kywwcccwwwccccdyk", "kywccwwwwwwwccdyk", "kywcccwwwwwcccdyk", ".kywcccwwwcccdyk.", "..kywcwwcwwcdyk..", "...kycwcccwdyk...", "....kycccddyk....", ".....kycddyk.....", "......kyyyk......", ".......kkk......." },
      { k = INK, y = GOLD, w = { .6 + c[1] * .4, .6 + c[2] * .4, .6 + c[3] * .4 }, c = c, d = { c[1] * .6, c[2] * .6, c[3] * .6 } })
    V.dropArt["soul" .. e] = function(x, y) lg.setColor(1, 1, 1); lg.draw(gem.img, x, y, 0, 3, 3, gem.w / 2, gem.h / 2) end
  end
  for k = 1, R.Gear.N do V.dropArt[k] = V.drop.icon("items/" .. V.gv.ITEMS[k]) end
  V.at = require("src.view.attendview")            -- 7일 출석 창
  V.at.init({ button = button, gift = V.tv.gift, portrait = V.portrait, time = function() return V.time end })
  V.stat = require("src.view.statview")            -- 십이지 창 맨 위 능력치 다섯·자세히
  V.stat.init({ skin = Skin, button = button, memo = memo, number = V.number, sheet = V.sheet, ability = ABILITY, icon = V.popIcon, knife = V.powerArt, glow = V.glow, ELEMENT = ELEMENT, INK = INK, GOLD = GOLD })
  V.ROCK_BITS = { { .58, .42, .28 }, { .5, .56, .42 }, { .66, .62, .6 }, { .2, .2, .25 }, { .82, .5, .3 }, { .45, .5, .58 }, { .82, .85, .9 }, { .98, .78, .25 }, { .66, .4, .88 }, { .25, .78, .48 }, { .9, .22, .3 }, { .72, .93, 1 } }
  V.shardKey = {}
  for a = 0, 11 do V.shardKey[a + 1] = "shard" .. a; V.gainIcon["shard" .. a] = function(x, y, size, al) lg.setColor(1, 1, 1, al); Art.icon(V.face(a, 1), x, y, size, al) end end
  V.wv = require("src.view.weekview")
  V.wv.init({ skin = Skin, plaque = V.plaque, close = close, time = function() return V.time end, button = button, text = text, panel = panel, box = box, memo = memo, veil = veil, prect = prect, outlined = outlined, bar = bar, number = V.number, gift = V.tv.gift, RED = RED, face = V.face, statIcon = V.gainIcon, sun = V.sky.sun, moon = V.sky.moon,
    ELEMENT = ELEMENT, EDGE = EDGE, INK = INK, CARD = CARD, LINE = LINE, CREAM = CREAM, DIM = DIM, GOLD = GOLD, GREEN = ELEMENT[1] })
  V.tv.init({ skin = Skin, plaque = V.plaque, close = close, time = function() return V.time end, diamond = diamond, button = button, text = text, outlined = outlined, panel = panel, box = box, memo = memo, veil = veil, number = V.number, prect = prect, pframe = pframe, bar = bar, lock = lock, level = level,
    EDGE = EDGE, INK = INK, CARD = CARD, LINE = LINE, CREAM = CREAM, DIM = DIM, GOLD = GOLD, RED = RED, GREEN = ELEMENT[1] })
  V.gv.init({ skin = Skin, sheet = V.sheet, bar = bar, button = button, text = text, outlined = outlined, panel = panel, box = box, memo = memo, veil = veil, coin = coin, number = V.number, INK = INK, CARD = CARD, LINE = LINE, CREAM = CREAM, DIM = DIM, GOLD = GOLD, RED = RED, GREEN = ELEMENT[1] })
  Board.init({ button = button, text = text, outlined = outlined, panel = panel, box = box, memo = memo, diamond = diamond, coin = coin, ELEMENT = ELEMENT, INK = INK })
end

return V
