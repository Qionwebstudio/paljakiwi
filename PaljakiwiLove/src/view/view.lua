-- 오행 섬 화면(게임 좌표 720×1280). 규칙은 고치지 않고, 누를 수 있는 곳만 buttons에 등록한다.
local G = require("src.saju.ganji")
local R = require("src.game.rules")
local M = require("src.game.map")
local S = require("src.saju.saju")
local Art = require("src.view.art")
local Board = require("src.view.board")
local V = { noBoss = { dead = 1 }, time = 0, shake = 0, noticeTime = 0, bag = false, hint = true, stick = nil, cardGlow = 0, slotGlow = 0 }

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
  { { .42, .68, .74 }, { .5, .76, .8 }, { .26, .5, .6 }, { .12, .3, .52 }, { .28, .46, .54 }, { .82, .9, .88 } },   -- 수: 밝은 물빛(2026-12-29 사용자 결정)
  { { .53, .69, .43 }, { .6, .75, .5 }, { .4, .55, .36 }, { .15, .32, .46 }, { .52, .42, .3 }, { .79, .66, .47 } },   -- 배꽃 마을: 목 섬보다 연한 풀밭과 흙(2026-12-30, 마을 타일 오기 전)
}
local DIVINE = { "azure-dragon", "vermilion-bird", "earth-dragon", "white-tiger", "black-tortoise" }
local PILLARS = { "연주", "월주", "일주", "시주" }
local CHARMS = { "덩굴", "불씨", "지진", "칼날", "물결" }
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
local SLOT_KEYS, CARD_KEYS = {}, {}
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
local SLOT_GAP = 114
local function slotX(k) return 24 + (k - 1) * SLOT_GAP end
for a = 1, 12 do CARD_KEYS[a] = { "clv" .. a, "csh" .. a } end
for h = 1, 8 do CARD_KEYS[12 + h] = { "hlv" .. h, "hsh" .. h } end   -- 신수·계절 동물 카드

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
local function button(id, arg, x, y, w, h)
  count = count + 1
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

local function color(c, a) lg.setColor(c[1], c[2], c[3], a or 1) end

-- ── 픽셀 UI 도형(2026-12-28): 모든 UI를 2px 칸에 맞추고 모서리는 계단으로 ──
-- 우리 게임 형식: 먹색 판 + 금빛 갈색 테두리, 누르는 단추(금·한지색)는 아래 4px 두께
local rawRect = love.graphics.rectangle
local function snap(v) return floor(v / 2 + .5) * 2 end
local function steps(w, h, r) return (r and r > 0) and min(3, floor(r / 4) + 1, floor(min(w, h) / 8)) or 0 end
local function prect(x, y, w, h, r)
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
  x, y, r = snap(x), snap(y), max(2, snap(r))
  for dy = -r, r - 2, 2 do
    local m = dy + 1
    local half = snap(math.sqrt(max(0, r * r - m * m)))
    if half > 0 then rawRect("fill", x - half, y + dy, 2 * half, 2) end
  end
end
local function pring(x, y, r, t)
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
  local sh = SHADE[c]
  if sh and (a or 1) >= 1 and h >= 36 then color(sh); prect(x, y + 4, w, h, r) end
  color(c, a); prect(x, y, w, h, r)
  if c == CARD and (a or 1) >= .9 then color(EDGE, .8); pframe(x, y, w, h, r, 2) end
end
SHADE[GOLD], SHADE[CREAM] = { .62, .42, .16 }, { .66, .58, .46 }
-- 먹색 판: 테두리 + 위쪽 밝은 줄
local function panel(x, y, w, h, a)
  color(INK, a or .82); prect(x, y, w, h, 12)
  color(EDGE); pframe(x, y, w, h, 12, 2)
  color(CREAM, .12); prect(x + 6, y + 4, w - 12, 2, 0)
end
local function text(s, x, y, w, align, f, c, a)
  lg.setFont(font[f or 24]); color(c or CREAM, a); lg.printf(s, x, y, w, align or "left")
end
local function outlined(s, x, y, w, align, f, c, a)
  lg.setFont(font[f]); color(INK, a)
  for dx = -2, 2, 2 do for dy = -2, 2, 2 do lg.printf(s, x + dx, y + dy, w, align) end end
  color(c, a); lg.printf(s, x, y, w, align)
end
local function bar(x, y, w, h, ratio, c)
  box(x, y, w, h, INK, h / 2)
  ratio = max(0, min(1, ratio))
  if ratio > 0 then box(x + 2, y + 2, max(h - 4, (w - 4) * ratio), h - 4, c, h / 2 - 2) end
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
  lg.setFont(small == true and V.hpFont or small or font[24]); color(INK)
  for k = 1, small and 16 or #RIM, 2 do lg.printf(s, x + RIM[k], y + RIM[k + 1], w, align) end
  color(c); lg.printf(s, x, y, w, align)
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
      V.pushDmg(e.c or g, V.number(e.a) .. (e.b and "!" or ""), (e.rel or 0) > 0 and V.STRONG or (e.rel or 0) < 0 and V.WEAK or WHITE, e.b, e.small)
      if not e.small then play("hit") end
    elseif k == "bite" then
      if not R.leadFar(g) and g.animal ~= 5 then V.lunge, V.lungeX, V.lungeY = 1, (e.x - g.x) * (g.animal == 6 and g.charge and 2 or 1), (e.y - g.y) * (g.animal == 6 and g.charge and 2 or 1) end      -- 뱀은 서서 뿜고, 달려온 말은 크게 들이받는다
      if not V.sx.hit(g, g, g.animal, e.c, e.b, R.heroTier(g)) then V.fx.add(g.animal, e.x, e.y - e.c.size * .4, R.heroTier(g), ELEMENT[R.element(g.animal) + 1], e.x < g.x and -1 or 1, e.b > 0, false) end
      if e.b > 0 then V.shake = max(V.shake or 0, 4) end
    elseif k == "shoot" then                      -- 쏠 때: 쏜 동물이 살짝 뒤로 밀린다
      if e.a == g then V.lunge, V.lungeX, V.lungeY = 1, e.c.x < g.x and 28 or -28, 0; play("hit") else V.pv.kick(e.a) end
    elseif k == "heal" then V.pushDmg(g, "+" .. V.number(max(1, e.a)), ELEMENT[1], false, true)      -- 돼지: 때리면 회복
    elseif k == "vineShot" then V.sx.vineShot(g, e.a, e.c) elseif k == "leap" then V.sx.leap(e.x, e.y, e.c) elseif k == "fireRing" then V.sx.ring(e.x, e.y, e.a)      -- 토끼·뱀 스킬
    elseif k == "boom" then if V.sx.boom(g, e.x, e.y, e.a) and not e.a.small then V.shake = max(V.shake or 0, e.a.kind == "mountain" and 10 or 5); play("hit") end      -- 떨어져 터지는 스킬
    elseif k == "orb" then V.sx.orb(e.x, e.y, e.c, e.a) elseif k == "iron" or k == "wallUp" or k == "block" or k == "doorBurst" then V.sx.guard(g, k, e.a); if k == "block" then play("hit") end      -- 원숭이·개
    elseif k == "push" then ring(e.x, e.y, 60, CREAM, .25)      -- 양: 밀어내기
    elseif k == "swing" then e.a.lunge = 1
    elseif k == "palCast" then                    -- 부하 한 대: 근거리 평타는 몸으로 부딪치기만, 원거리와 스킬(b > 0)은 동물마다 다른 공격 모양(스킬은 크게)
      local p, c = e.a, ELEMENT[e.a.element + 1]
      V.pv.hit(g, p, e.x, e.y, e.c.size, e.b > 0)          -- 근거리 부하: 부딪치고 튕겨 돌아온다
      if V.sx.hit(g, p, p.animal, e.c, e.b, R.slotGrade(g, p.slot)) then
      elseif e.b > 0 or R.slotFar(g, p.slot) then V.fx.add(p.animal, e.x + (p.slot - 4) * 12, e.y - e.c.size * .45 + (p.slot % 2) * 16, max(1, R.slotGrade(g, p.slot)), c, p.x > e.x and -1 or 1, e.b > 0, true) end
      if e.b > 0 and R.slotFar(g, p.slot) and not R.MOVES[p.animal] then rings[#rings + 1] = { line = true, fx = p.x, fy = p.y - p.lift - 14, x = e.x, y = e.y, c = c, t = 0, life = .25 } end
    elseif k == "shards" then                     -- 확정으로 조각을 얻으면 소리(무엇을 얼마나는 확정 결과 창)
      if e.a > 0 then play("evolve") end
    elseif k == "trade" then V.say(R.HOLY[e.a].name .. " 조각 +" .. e.b); V.cardGlow, V.cardAnimal = 1, 100 + e.a; play("level")
    elseif k == "exchange" then V.say(G.animalNames[e.a + 1] .. " " .. R.TIER_NAMES[e.b] .. " 조각 +1"); V.cardGlow, V.cardAnimal = 1, e.a; play("level")
    elseif k == "holyUp" then V.say(R.HOLY[e.a].name .. " LV " .. e.b); V.cardGlow, V.cardAnimal = 1, 100 + e.a; play("evolve")
    elseif k == "upgrade" then V.say(R.TIER_NAMES[V.grade or 1] .. " " .. G.animalNames[e.a + 1] .. " LV " .. e.b); V.cardGlow, V.cardAnimal = 1, e.a; play("evolve")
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
      if stat then V.gain.push(a, e.a.gain, V.gainIcon[a], over) end          -- 캐릭터 왼쪽에 아이콘 + 초록 숫자
      local w = R.winner(e.a.element) + 1                    -- 속성 공격력: 오행 색 칼
      if not stat then V.gain.push(V.POWER_KEY[w], e.a.gain, V.gainIcon[V.POWER_KEY[w]]) end
      if over and (V.noticeTime or 0) <= 0 then V.say(G.elementHanja[g.stats.eat.low] .. " 먼저 먹기") end
      for _ = 1, e.a.kind == "boss" and 7 or e.a.kind == "elite" and 5 or e.a.kind == "lone" and 3 or 1 do V.drop.add(g, e.x, e.y, 1, V.dropArt.gold, nil, nil, true) end      -- 정기(돈)
      V.gulp = 1; play("eat")
    elseif k == "vine" then rings[#rings + 1] = { line = true, x = e.x, y = e.y, c = ELEMENT[1], t = 0, life = .25 }
    elseif k == "quake" then ring(e.x, e.y, e.a, ELEMENT[3])
    elseif k == "emberBoom" then ring(e.x, e.y, e.a, ELEMENT[2])
    elseif k == "slam" then ring(e.x, e.y, e.a, RED, .4); V.shake = 10; play("chomp")
    elseif k == "level" then float("LV " .. e.a, e.x, e.y - V.heroSize(g) - 80, ELEMENT[1], 36); play("level")
    elseif k == "evolve" then V.flash = 1; V.shake = 12; V.say(R.TIER_NAMES[R.heroTier(g)] .. " 진화"); play("evolve")
    elseif k == "charm" then V.say(CHARMS[e.a + 1] .. " 부적 " .. e.b); play("level")
    elseif k == "boss" then V.say(M.REGIONS[e.a].name .. " 신수 포식"); V.shake = 14; play("evolve")
    elseif k == "portal" then V.portal, V.stick = true, nil; play("tap")
    elseif k == "arrive" then V.say(M.REGIONS[e.a].name); V.flash = .7; play("level")
    elseif k == "rest" then V.say(M.REGIONS[g.island].name); play("tap")
    elseif k == "sky" then V.say(R.isDay(g) and "낮! 양 동물 공격 +10%" or "밤! 음 동물 공격 +10%")
    elseif k == "era" then V.flash = 1; play("evolve")
    elseif k == "bank" then V.gourd = 1; float("+" .. V.number(e.a), g.x, g.y - 190, GOLD, 48); ring(g.x, g.y - 30, 90, GOLD, .4); play("bank")
    elseif k == "swift" then V.say("걸음 +" .. floor(R.SWIFT * 100 + .5) .. "%"); play("level")
    elseif k == "task" then V.say(V.tv.giftText(e.a, e.b)); V.gain.push(e.a, e.b, V.gainIcon[e.a]); play("evolve")
    elseif k == "rank" then V.say(R.TIER_NAMES[e.c] .. " " .. G.animalNames[e.a + 1] .. " 승급 " .. e.b); V.cardGlow, V.cardAnimal = 1, e.a; play("evolve")
    elseif k == "dunStart" then V.say(R.Tasks.DUNGEONS[e.a].name); V.flash = .7; play("level")
    elseif k == "dunEnd" then V.say(e.a .. "마리 · 경험치 +" .. V.number(e.b)); V.flash = .7; play("evolve")
    elseif k == "found" then V.say("되찾음"); play("bank")
    elseif k == "down" then V.say("호리병 깨짐"); V.shake = 14; play("down") end
  end
  for i = #g.events, 1, -1 do g.events[i] = nil end
end

local TIMERS = { "lunge", "heroFlash", "gulp", "gourd" }
function V.update(g, dt)
  V.time, V.dt = V.time + dt, dt
  if g then Board.update(g, dt, V.panel); V.sky.update(g, dt) end
  fade(floats, dt, .8); fade(sparks, dt); fade(rings, dt); V.dmgUpdate(dt); V.fx.update(dt); V.sx.update(g, dt); V.drop.update(g, dt)
  V.shake = max(0, V.shake - 30 * dt)
  V.noticeTime = max(0, V.noticeTime - dt)
  for i = 1, #TIMERS do local k = TIMERS[i]; V[k] = max(0, (V[k] or 0) - 6 * dt) end
  V.flash = max(0, (V.flash or 0) - 1.4 * dt)
  for i = 1, 5 do V.glow[i] = max(0, V.glow[i] - 2.5 * dt) end
  V.cardGlow = max(0, (V.cardGlow or 0) - 1.5 * dt); V.slotGlow = max(0, (V.slotGlow or 0) - .7 * dt)
  if g then
    for i = 1, #g.near do local e = g.near[i]; if e.lunge then e.lunge = e.lunge > 0 and e.lunge - 5 * dt or nil end end
    V.pv.update(g, dt)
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
  { "reed", "lotus", "shellrock-s", "coral-s", "bluerock", "lotus", "reed", "shellrock", "reed-s", "coral", "bluerock-s", "pond" },   -- 수: 나무 없음
  { "pear", "pear-s", "pearbush", "pear2", "mossrock", "pear-s", "wall", "pearbush", "well", "pear" } }   -- 배꽃 마을: 배나무·배꽃 덤불·이끼 돌·돌담·우물(2026-12-30 Codex)
local FOREST_TREES = {
  { "forest-l", "forest-m", "forest-l", "forest-s", "forest-m", "oak" },
  { "burnt1", "burnt2", "burnt3", "burnt4", "deadtree", "burnt1", "burnt3", "deadtree-s", "burnt2", "burnt4", "burnt1", "forest-m" }, {}, {}, {}, { "pear", "pear2", "pear", "pearbush", "pear2", "pear-s" } }   -- 배꽃 마을: 길 둘레 밖을 막는 배나무 숲(2026-12-30)   -- 목은 숲 나무, 화는 앙상하게 불탄 나무(잎 있는 건 12그루에 1그루), 토·금·수는 숲 없음(M.WOODED, 2026-12-29 사용자 결정)
local MARKS = {   -- 지형물(2026-12-29 Codex 합본): 큰 것 둘 + 바닥 무늬 하나. 갈라진 땅·금모래는 바닥에서 보이게 다시 칠한 2번(Claude)
  { "shrinetree", "pavilion", "flowers" }, { "lavapool", "burntshrine", "cracked2" }, { "cairn", "mudwall", "gravel" },
  { "goldbell", "stele", "goldsand2" }, { "bridge", "well", "puddle" }, { "shrinetree", "pavilion", "flowers" } }
local PROPS, DETAILS, HOUSE_ART = {}, {}, {}
for i = 1, 6 do
  PROPS[i], DETAILS[i], HOUSE_ART[i] = {}, {}, i == 6 and "field/town-house1" or "field/house-" .. ISLES[i]
  for k = 1, #BIG[i] do PROPS[i][k] = "field/" .. ISLES[i] .. "-" .. BIG[i][k] end
  local d = i == 6 and "wood" or ISLES[i]
  for k = 1, 6 do DETAILS[i][k] = "field/" .. d .. "-d" .. (i == 5 and k == 3 and 2 or k) end    -- 물결(water-d3)은 점처럼 보여 연잎으로 대신
  PROPS[i].marks, DETAILS[i].flat = { "field/" .. d .. "-" .. MARKS[i][1], "field/" .. d .. "-" .. MARKS[i][2] }, i == 6 and "field/town-petals" or "field/" .. d .. "-" .. MARKS[i][3]
  PROPS[i].trees = {}                                                       -- 숲에 쓰는 나무만
  for k = 1, #FOREST_TREES[i] do local n = FOREST_TREES[i][k]; PROPS[i].trees[k] = n:sub(1, 1) == "@" and "field/" .. n:sub(2) or "field/" .. ISLES[i] .. "-" .. n end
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
  local a, k = o.prop, o.scale or 1                 -- 그림자는 땅(4px 캔버스)에 PROPS.add 때 칠했다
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
  { a = { .32, .56, .6 }, b = { .84, .9, .84 }, hill = { { .34, .5, .58 }, { .26, .4, .48 }, { .6, .82, .84 }, { .46, .7, .74 } }, lake = { { .7, .8, .76 }, { .16, .42, .72 }, { .3, .62, .88 }, { .85, .96, 1 } } },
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
  shadow(a, x, y - o.z)                           -- 땅 캔버스에 그림자(굵은 픽셀)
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
        if (not bestD or d < bestD) and M.inside(i, x, y, 320) and not M.safeAt(i, x, y, 360) and not nearGateF(i, x, y) and not M.nearDoor(i, x, y, 560) then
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
  for n = 1, #M.gates[i] do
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
  V.tiles.draw(i, g.x - 520, g.y - 780, g.x + 520, g.y + 1120); lg.setStencilTest()
  local size = 150
  propCount = 0
  local x0, x1, y0, y1 = floor((g.x - 460) / size), floor((g.x + 460) / size), floor((g.y - 720) / size), floor((g.y + 1060) / size)
  for n = 1, #M.gates[i] do                       -- 건너가기 포탈 터와 바다로 이어지는 징검돌
    local s = M.gates[i][n]
    if abs(s.x - g.x) < 1500 and abs(s.y - g.y) < 1800 then
      color(LANDS[i][5]); lg.ellipse("fill", s.x, s.y, 150, 118); color(LANDS[i][6]); lg.ellipse("fill", s.x, s.y, 134, 104)
      for k = 1, 11 do
        local d = 130 + k * 88
        local x, y = s.x + s.dx * d + sin(k * 2.3) * 12, s.y + s.dy * d + cos(k * 1.7) * 8
        lg.setColor(V.seaShade); lg.ellipse("fill", x, y + 10, 36, 22); lg.setColor(.42, .44, .5); lg.ellipse("fill", x, y + 6, 34, 20)
        lg.setColor(.66, .68, .72); lg.ellipse("fill", x, y, 34, 20); color(ELEMENT[s.to], .35 + .3 * sin(V.time * 3 - k * .7)); lg.ellipse("fill", x, y, 20, 11)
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
      if M.inside(i, x, y, 70) and not M.safeAt(i, x, y, 50) and not nearGate(i, x, y) and not PROPS.nearMark(i, x, y) and not M.nearDoor(i, x, y + 90, 290) then
        local up, flip = M.tier(i, x, y), hash(cx, cy, 23) < .5
        local flat = up == M.tier(i, x - 50, y) and up == M.tier(i, x + 50, y) and up == M.tier(i, x, y + 24) and up == M.tier(i, x, y - 24)
        local wood = i == M.TOWN and (M.townDeep(x, y) and 1 or 0) or M.WOODED[i] and M.forest(i, x, y) or 0   -- 마을: 돌담 바깥 먼 곳은 배나무 숲
        if flat and wood > M.FOREST and clear(i, x, y, 90) then          -- 숲: 짙은 덤불 바닥 + 큰 나무 둘
          color(LANDS[i][3]); lg.ellipse("fill", x, y - up * M.LIFT, 120, 70)
          local n = #trees
          add(Art.half(trees[(cx * 3 + cy * 5) % n + 1]), x, y, flip, up)
          if h < .8 then
            local x2, y2 = x + (hash(cx, cy, 24) - .5) * 120, y + size * .5
            if clear(i, x2, y2, 80) then add(Art.half(trees[(cx * 7 + cy * 2 + 1) % n + 1]), x2, y2, not flip, up) end
          end
        elseif flat and wood > M.FOREST - .15 and h < .7 and clear(i, x, y, 60) then   -- 숲 가장자리: 작은 나무(2026-12-30 더 빽빽하게)
          add(Art.half(trees[(cx + cy * 3) % #trees + 1]), x, y, flip, up)
        elseif flat and h < .2 and clear(i, x, y, 60) then                           -- 빈터: 바위·나무(2026-12-30 두 배로)
          add(Art.half(list[(cx + cy * (#list == 11 and 4 or 3)) % #list + 1]), x, y, flip, up)
        elseif flat and h >= .24 and h < .62 and not M.onRoad(i, x - 30, y) and not M.onRoad(i, x + 30, y) and not M.lakeAt(i, x, y, 30) then
          lg.setColor(1, 1, 1); still(Art.half(h < .27 and DETAILS[i].flat or DETAILS[i][(cx * 2 + cy * 3) % 6 + 1]), x, y - up * M.LIFT, flip)
        end
      end
    end
  end
  PROPS.marksIn(g)                                 -- 큰 지형물 둘(섬마다 하나씩, 그림자는 땅에)
  if i == M.TOWN then PROPS.wallsIn(g) end         -- 마을 돌담
end

-- 마을 돌담(2026-12-30): 걸을 수 있는 곳 가장자리에 돌담 조각. 자리마다 뻗은 방향에 맞는 그림(M.townWallDir)
-- { 그림, 벽 가운데 땅 자리에서 그림 맨 아래까지(4px 칸) }: 비스듬하거나 세로인 벽은 그림 아래 끝이 벽 가운데보다 남쪽이다
PROPS.WALL = { [0] = { "field/town-wall", 0 }, { "field/town-wall-d1", 7 }, { "field/town-wall-d2", 14 }, { "field/town-wall-d3", 15 }, { "field/town-wall-v", 15 } }
function PROPS.wallsIn(g)
  if not M.townWall then M.buildWalls() end
  local w = M.townWall
  for k = 1, #w, 2 do
    local x, y = w[k], w[k + 1]
    if abs(x - g.x) < 560 and y - g.y > -760 and y - g.y < 1140 then
      local d = M.townWallDir[(k + 1) / 2]
      local p = PROPS.WALL[abs(d)]
      local flip = d < 0
      if d == 0 or d == 4 then flip = k % 4 == 1 end
      PROPS.add(Art.half(p[1]), x, y + p[2] * 4, flip, 0)
    end
  end
end
-- 큰 지형물 둘을 이번 화면 목록에 넣는다(화면 근처일 때만)
function PROPS.marksIn(g)
  local i = g.island
  if i == M.TOWN then return end                    -- 가운데 마을엔 큰 지형물이 없다
  if not PROPS.spots[i] then PROPS.findSpots(i, nearGate) end
  for n = 1, 2 do
    local m = PROPS.spots[i][n]
    if m and abs(m[1] - g.x) < 900 and m[2] - g.y > -620 and m[2] - g.y < 1300 then
      PROPS.add(Art.half(PROPS[i].marks[n]), m[1], m[2], n == 2, m[3])
    end
  end
end
function V.markSpot(i, n) if not PROPS.spots[i] then PROPS.findSpots(i, nearGate) end; return PROPS.spots[i][n] end   -- 스크린샷·시험용
-- 포탈: 돌문 그림 앞에 다섯 기운이 피어오른다
local function portal(x, y, to)                  -- to: 건너가기 포탈이면 가는 섬(그 오행 빛깔)
  local a = Art.half("field/portal")
  if to then
    for k = 1, 3 do color(ELEMENT[to], .16); lg.ellipse("fill", x, y - 70, 60 + k * 14 + sin(V.time * 3) * 4, 74 + k * 14) end
  end
  shadow(a, x, y); lg.setColor(1, 1, 1); still(a, x, y)
  if to then color(ELEMENT[to], .6 + .15 * sin(V.time * 4)); lg.circle("fill", x + 2, y - 70, 36); color(CREAM, .5); lg.setLineWidth(4); for k = 0, 2 do local t = V.time * 2 + k * 2.1; lg.arc("line", "open", x + 2, y - 70, 12 + k * 9, t, t + 2) end end
  for k = 1, 5 do
    local t = V.time * 1.3 + k * pi * .4
    local up = (V.time * .6 + k * .2) % 1
    color(ELEMENT[to or k], 1 - up); lg.circle("fill", x + cos(t) * 44, y - 6 + sin(t) * 10 - up * 110, 7 * (1 - up * .6))
  end
end
local function house(x, y, i, art)
  local a = Art.half(art or HOUSE_ART[i])
  shadow(a, x, y); lg.setColor(1, 1, 1); still(a, x, y)
end
-- 장승 한 쌍: 쉼터 표시(하나는 뒤집어 마주 보게)
local function totem(x, y, flip)
  local a = Art.half("field/jangseung")
  shadow(a, x, y); lg.setColor(1, 1, 1); still(a, x, y, flip)
end
local HOUSES = { { M.SMITH.x, M.SMITH.y - 40, 1, "field/town-smith" }, { M.NPC.x, M.NPC.y - 40, 1, "field/town-guild" }, { -300, 230, .9, "field/town-house1" }, { 300, 230, .9, "field/town-house2" } }   -- 가운데 마을: 대장간·의뢰소·민가 둘
local function yard(g)
  local i = g.island
  for k = 1, #M.safe[i] do
    local s = M.safe[i][k]
    if abs(s.x - g.x) < 900 and abs(s.y - g.y) < 1300 then
      lg.setColor(V.shadeColor); lg.circle("fill", s.x, s.y + 8, s.r + 6, 72)
      lg.setColor(.71, .58, .4); lg.circle("fill", s.x, s.y, s.r, 72)
      lg.setColor(.79, .67, .48); lg.circle("fill", s.x, s.y, s.r - 18, 72)
      color(ELEMENT[i] or GOLD); lg.setLineWidth(8); lg.circle("line", s.x, s.y, s.r - 34, 72)
    end
  end
end
local function pillar(g, i)
  local x, c = (i - 2.5) * 92, g.hand[i]
  lg.setColor(0, 0, 0, .25); lg.ellipse("fill", x, -92, 38, 12)
  lg.setColor(.45, .4, .4); lg.rectangle("fill", x - 32, -112, 64, 20, 4)
  if c < 0 then lg.setColor(.35, .31, .33); lg.polygon("fill", x - 20, -112, x - 16, -138, x - 2, -128, x + 10, -146, x + 20, -112); return end
  local h = 120
  color(G.resonates(c) and GOLD or { .34, .2, .2 }); lg.rectangle("fill", x - 25, -112 - h, 50, h, 5)
  color(ELEMENT[G.stemElement(c) + 1]); lg.rectangle("fill", x - 20, -108 - h, 40, 38, 4)
  color(ELEMENT[G.branchElement(c) + 1]); lg.rectangle("fill", x - 20, -67 - h, 40, 38, 4)
  text(G.stems[c % 10 + 1], x - 25, -108 - h, 50, "center", 36, INK); text(G.branches[c % 12 + 1], x - 25, -67 - h, 50, "center", 36, INK)
  lg.setColor(.24, .3, .42); lg.polygon("fill", x - 40, -110 - h, x, -134 - h, x + 40, -110 - h)
end

-- ── 움직이는 것들: 발 위치(y) 순서로 그린다 ──
local order = {}
local function byFoot(a, b) return (a.sortY or a.y) < (b.sortY or b.y) end   -- sortY: 소환 동물은 내 동물보다 먼저(밑에) 그린다
local pillarSpot = { y = -92 }
local gates = { { gate = true }, { gate = true }, { gate = true } }
local crossings = { { gate = true }, { gate = true } }
local totems = { { totem = true }, { totem = true }, { totem = true }, { totem = true } }
for k = 1, 4 do HOUSES[k].y = HOUSES[k][2] end
local function drawEnemy(g, e)
  local s = e.born * (2 - e.born)
  lg.setColor(0, 0, 0, .25); lg.ellipse("fill", e.x, e.y, e.size * .38 * s, e.size * .11 * s)
  if e.kind == "elite" then color(GOLD, .7); lg.setLineWidth(4); lg.ellipse("line", e.x, e.y, e.size * .5, e.size * .17)
  elseif e.kind == "lone" then color(RED, .75); lg.setLineWidth(4); lg.ellipse("line", e.x, e.y, e.size * .5, e.size * .17) end   -- 센 요괴
  local l = e.lunge and max(0, e.lunge) or 0
  local art, turned = enemyArt(e), false
  if e.kind ~= "boss" and e.kind ~= "box" and not e.monster then art, turned = lookArt(e.tier, e.animal + 1, lookOf(e, e.x, e.y)) end
  local walks = e.moved or e.stroll
  local bob = walks and abs(sin(V.time * 9 + e.hx)) * 7 or 0
  if walks and art.walk then                   -- 다리가 있는 픽셀 동물: 걷기 프레임 + 1칸 들썩임
    local t = V.time * (e.slow > 0 and .5 or 1) + e.hx % 7
    bob = floor(t * 10) % 2 == 1 and Art.PIXEL or 0
    art = Art.step(art, t)
  end
  if e.slow > 0 then lg.setColor(.6, .8, 1) else lg.setColor(1, 1, 1) end
  Art.stand(art, e.x + l * e.face * 24, e.y - bob, Art.fixed(art, e.size) * s * (e.king and 2 or 1), e.face > 0 and not turned, 1, 1 + .02 * sin(V.time * 4 + e.hx))
end
-- 체력 막대·글자는 픽셀 화면 위에 원래 해상도로 얹는다
local function enemyTop(g, e)
  local top = e.y - e.size - 52
  do                                             -- 상대 체력은 언제나 빨간색
    -- 크기(2026-12-30 사용자 결정): 내 동물·몬스터·상자 모두 같은 막대(V.BAR_W × 24, 테두리 4, 숫자 18px). 우두머리·신수만 몸 크기에 맞춰 길게
    local w = V.barW(e)
    hpBar(e.x - w / 2, top - 10, w, 24, e.hp / e.maxHp, RED, hpText(e), true)
    V.gainMark(e, e.x - w / 2 - 6, top - 40)               -- 잡으면 오르는 능력치: 체력 막대 위 왼쪽에 숫자 + 오행 아이콘
    if not e.town then V.matchup(e, e.x + w / 2 + 13, top - 10) end   -- 배꽃 마을 상대는 강·약 없음                -- 체력 막대 바로 오른쪽(한자 가운데 = 체력 숫자 가운데): 이 상대에게 강한 오행(청록)·약한 오행(빨강)
  end
  if (e.rage or 0) > 40 then outlined("!!", e.x + 4, top - 52 - floor(abs(sin(V.time * 8)) * 3) * 2, 80, "center", 36, RED) end   -- 화남(우두머리·신수): 빨라지는 중
  -- 위험 표시: 몇 대 못 버티는 상대
  if e.kind ~= "boss" and g.stats.hp < e.atk * 7 then
    color(INK); lg.circle("fill", e.x, top - 44, 15); color(RED); lg.circle("fill", e.x, top - 44, 12)
    color(CREAM); lg.rectangle("fill", e.x - 2, top - 52, 4, 10); lg.rectangle("fill", e.x - 2, top - 40, 4, 4)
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
-- 예) 수 몬스터: 토극수라 土 청록, 수극화라 火 빨강. 얇은 한자가 잘 안 보여서 2px 겹쳐 굵게 + 먹색 테두리로 그린다
V.STRONG, V.WEAK = { .2, .9, .82 }, { 1, .3, .26 }
function V.boldHanja(s, x, y, c)
  lg.setFont(font[24]); color(INK)
  for dx = -2, 4, 2 do for dy = -2, 2, 2 do lg.print(s, x + dx, y + dy) end end
  color(c); lg.print(s, x, y); lg.print(s, x + 2, y)
end
-- 체력 막대와 함께 0.8배로 줄인다(2026-12-30 사용자 요청). 작은 픽셀 글꼴은 한자가 깨져서, 24 글꼴로 또렷하게 그린 그림을 부드럽게 줄인다
V.HANJA_K = .8
function V.hanjaArt()
  V.hanja = {}
  local cw, ch = font[24]:getWidth(G.elementHanja[1]) + 10, 38
  for k = 1, 5 do
    V.hanja[k] = {}
    for j = 1, 2 do
      local cv = lg.newCanvas(cw, ch)
      lg.setCanvas(cv); lg.clear(0, 0, 0, 0)
      V.boldHanja(G.elementHanja[k], 2, 2, j == 1 and V.STRONG or V.WEAK)
      lg.setCanvas(); cv:setFilter("linear", "linear")
      V.hanja[k][j] = cv
    end
  end
  V.hanjaW = (cw - 6) * V.HANJA_K + 4
end
function V.matchup(e, left, y)
  if not e.strong then
    for a = 0, 4 do
      if R.beats(a, e.element) then e.strong = a + 1 end
      if R.beats(e.element, a) then e.weak = a + 1 end
    end
  end
  local k = V.HANJA_K
  lg.setColor(1, 1, 1)
  lg.draw(V.hanja[e.strong][1], left, y, 0, k, k)
  lg.draw(V.hanja[e.weak][2], left + V.hanjaW, y, 0, k, k)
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
local function drawHero(g)
  local size = V.heroSize(g)
  local x, y, tilt = g.x, g.y, 0
  local art, turned = lookArt(R.heroTier(g), g.animal + 1, lookOf(V.heroLook, g.x, g.y))
  if g.moving and g.down <= 0 then
    if art.walk then                             -- 다리가 있는 픽셀 동물: 걷기 프레임 + 1칸 들썩임
      if floor(V.time * 10) % 2 == 1 then y = y - Art.PIXEL end
      art = Art.step(art, V.time)
    else y = y - abs(sin(V.time * 12)) * 11; tilt = sin(V.time * 12) * .06 end
  end
  if g.down > 0 then tilt = -g.face * min(1, (1.6 - g.down) * 4) * 1.4 end
  local l = V.lunge or 0
  if l > 0 then x, y = x + V.lungeX * l * .3, y + V.lungeY * l * .3 end
  lg.setColor(0, 0, 0, .3); lg.ellipse("fill", g.x, g.y, size * .4, size * .12)
  color(CREAM, .85); lg.setLineWidth(4); lg.ellipse("line", g.x, g.y, size * .5, size * .17)   -- 내 동물 표시
  local puff = 1 + .16 * (V.gulp or 0)
  local red = (V.heroFlash or 0) * .6
  lg.setColor(1, 1 - red, 1 - red)
  Art.stand(art, x, y, Art.fixed(art, size), g.face > 0 and not turned, puff, puff, tilt)
  if g.equip[4] == 1 and g.down <= 0 and not M.safeAt(g.island, g.x, g.y) then        -- 금 칼날
    local n = 1 + R.charmGrade(g.charms[4])
    for i = 1, n do
      local a = g.spin + i * 2 * pi / n
      local bx, by = g.x + cos(a) * R.BLADE, g.y - 30 + sin(a) * R.BLADE * .8
      local tx, ty = -sin(a) * 26, cos(a) * 26
      color(INK); lg.polygon("fill", bx - tx * 1.2, by - ty * 1.2, bx + cos(a) * 13, by + sin(a) * 13, bx + tx * 1.2, by + ty * 1.2, bx - cos(a) * 9, by - sin(a) * 9)
      color(ELEMENT[4]); lg.polygon("fill", bx - tx, by - ty, bx + cos(a) * 9, by + sin(a) * 9, bx + tx, by + ty, bx - cos(a) * 5, by - sin(a) * 5)
    end
  end
end
local function heroTop(g)
  local ratio = g.hp / g.stats.hp
  -- 참고 그림(2026-12-30 사용자 첨부) 비율: 테두리까지 길이 = 발밑 표시 원 폭(크기)의 1.25배, 안쪽 높이 24, 숫자 높이 20
  local w = V.BAR_W
  hpBar(g.x - w / 2, g.y - V.heroSize(g) - 33, w, 24, ratio, V.heroColor(ratio), hpText(g), true)
  V.sx.gauge(g, g.x - w / 2, g.y - V.heroSize(g) - 7, w)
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
function V.pushDmg(owner, s, c, crit, small)
  local list = V.stacks[owner]
  if not list then list = {}; V.stacks[owner] = list end
  local f, h = crit and 48 or 24, crit and 40 or 28
  if small then f, h = crit and 24 or 22, crit and 26 or 20 end
  table.insert(list, 1, { s = s, c = c, f = f, h = h, t = 0, at = -h * .5 })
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
-- 대상의 체력 막대 위쪽 가장자리(월드 좌표). 몬스터는 막대 위 능력치 표시 줄 위, 신수는 몸 위
function V.dmgBase(g, o)
  if o == g then return g.y - V.heroSize(g) - 40, heroZ end
  local z = floor((o.riseZ or 0) / 2 + .5) * 2
  return o.y - o.size - 52 - 50, z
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
        outlined(d.s, -200, -(d.f == 48 and 24 or d.f == 22 and 11 or 16), 400, "center", d.f, pop > .6 and CREAM or d.c, a)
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
  if d < .5 or d > 60 or g.down > 0 then return end
  V.dirX, V.dirY = dx / d, dy / d
  local boost = g.boost or 0
  ghostTime, dustTime = ghostTime + dt, dustTime + dt
  if boost > .5 and ghostTime > .05 then
    ghostTime = 0
    local art, turned = lookArt(R.heroTier(g), g.animal + 1, V.heroLook.look or "side")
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
  camY = floor((CY - g.y + sin(V.time * 97) * V.shake * .6) / P) * P
  local sx, sy, sw, sh = lg.getScissor()
  local target = lg.getCanvas()                 -- 스크린샷 등 바깥 화면이 있으면 돌아갈 곳
  lg.setScissor()
  heroZ = rise(V.heroLook, g.island, g.x, g.y)
  V.sky.cave = M.dens[g.island] ~= nil             -- 굴 안은 낮밤에 물들지 않는다
  -- 땅·길·언덕·못·장식 그림자는 4분의 1 캔버스(한 칸 = 화면 4px)에 그려 2배로 얹는다(2026-12-30: 픽셀을 굵게)
  local Q = P * 2
  local gx, gy = floor(camX / Q) * Q, floor(camY / Q) * Q
  local c1 = V.tiles.base[g.island]
  V.shadeColor = V.shadeColor or {}
  V.shadeColor[1], V.shadeColor[2], V.shadeColor[3], V.shadeColor[4] = c1[1] * SHADE_K, c1[2] * SHADE_K, c1[3] * SHADE_K, 1; V.shadeColor.night = false
  local sea = LANDS[g.island][4]
  V.seaShade = V.seaShade or {}
  V.seaShade[1], V.seaShade[2], V.seaShade[3], V.seaShade[4] = sea[1] * .7, sea[2] * .7, sea[3] * .7, 1; V.seaShade.night = false
  if not V.sky.dark then V.sky.update(g, 0) end
  lg.setCanvas({ V.ground4, stencil = true }); lg.clear(0, 0, 0, 1)
  lg.push(); lg.origin(); lg.scale(1 / Q); lg.setLineStyle("rough"); lg.translate(gx, gy)
  if M.dens[g.island] then propCount = 0; V.dv.ground(g) else ground(g); yard(g) end
  lg.pop()
  lg.setCanvas(canvas); lg.clear(0, 0, 0, 1)
  lg.push(); lg.origin(); lg.setColor(1, 1, 1); V.sky.shade(true); lg.draw(V.ground4, (camX - gx) / P, (camY - gy) / P, 0, 2, 2); V.sky.shade(false); V.nightShade(true)
  lg.scale(1 / P); lg.setLineStyle("rough")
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
    lg.pop()
  end
  if g.island == M.TOWN and g.x * g.x + g.y * g.y < 2.2e6 then   -- 명식 기둥·집은 가운데 마을에만(섬 마을은 포탈 자리만)
    order[#order + 1] = pillarSpot
    for k = 1, 4 do order[#order + 1] = HOUSES[k] end
  end
  for k = 1, propCount do order[#order + 1] = props[k] end
  for k = 1, #M.safe[g.island] do
    local s, t = M.safe[g.island][k], gates[k]
    if abs(s.padX - g.x) < 520 and abs(s.padY - g.y) < 1000 then t.x, t.y = s.padX, s.padY - 16; order[#order + 1] = t end
  end
  for k = 1, #M.gates[g.island] do
    local s, t = M.gates[g.island][k], crossings[k]
    if abs(s.x - g.x) < 520 and abs(s.y - g.y) < 1000 then t.x, t.y, t.to = s.x, s.y - 10, s.to; order[#order + 1] = t end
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
    if o == g then drawHero(g) elseif o == pillarSpot then for k = 1, 4 do pillar(g, k) end
    elseif o.drop then V.drop.draw(o)
    elseif o.stand then if o.stand == "cave" then V.dv.draw(o) else V.dv.drawSign(o) end
    elseif o.prop then drawProp(g, o) elseif o.gate then portal(o.x, o.y, o.to)
    elseif o.totem then totem(o.x, o.y, o.flip) elseif o[1] then house(o[1], o[2], g.island, o[4]) else drawEnemy(g, o) end
    lg.pop()
  end
  V.sky.shade(false); V.shading = nil; V.nightShade(true)
  lg.push(); lg.translate(0, -heroZ)               -- 소환 동물·부적·효과는 내 높이에 맞춘다
  if g.down <= 0 then                             -- 하늘의 소환 동물: 뒤(위쪽)에 있는 것부터
    local n, palOrder = 0, V.palOrder
    for i = 1, #g.pals do n = n + 1; palOrder[n] = g.pals[i] end
    for i = n + 1, #palOrder do palOrder[i] = nil end
    table.sort(palOrder, V.byY)
    for i = 1, #g.synergy.pairs do                -- 소환 관계 줄: 떠 있는 요정끼리(요정 밑에 깔린다)
      local p = g.synergy.pairs[i]
      local x1, y1 = V.pv.link(g, p[1]); local x2, y2 = V.pv.link(g, p[2])
      color(INK, .6); lg.setLineWidth(6); lg.line(x1, y1, x2, y2)
      color(SYN_COLOR[p[3]], .75 + .25 * sin(V.time * 4)); lg.setLineWidth(3); lg.line(x1, y1, x2, y2)
    end
    for i = 1, n do V.pv.draw(g, palOrder[i]) end
  end
  for i = 1, #g.arrows do local a = g.arrows[i]; if a.animal == 3 then V.sx.shot(a) else V.fx.shot(a.animal, a.x, a.y, a.e.x > a.x) end end
  for i = 1, #g.shots do
    local s = g.shots[i]
    if s.element == 1 then color(ELEMENT[2]); lg.circle("fill", s.x, s.y, 15); color(GOLD); lg.circle("fill", s.x, s.y, 8)
    else
      local a = math.atan2(s.vy, s.vx)
      lg.setLineWidth(12); color(ELEMENT[5], .85); lg.arc("line", "open", s.x - s.vx * .06, s.y - s.vy * .06, 48, a - .95, a + .95)
      lg.setLineWidth(4); color(CREAM, .8); lg.arc("line", "open", s.x - s.vx * .06, s.y - s.vy * .06, 53, a - .7, a + .7)
    end
  end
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
  lg.setColor(1, 1, 1); lg.draw(canvas, 0, 0, 0, P, P)
  -- 글자·체력 막대: 원래 해상도
  lg.push(); lg.translate(camX, camY)
  for i = 1, #g.waiting do local e = g.waiting[i]; lg.push(); lg.translate(0, -(e.markZ or 0)); waitTop(g, e); lg.pop() end
  for i = 1, #order do
    local o = order[i]
    if o == g or o.kind then
      lg.push(); lg.translate(0, -(o == g and heroZ or floor((o.riseZ or 0) / 2 + .5) * 2))
      if o == g then heroTop(g) else enemyTop(g, o) end
      lg.pop()
    end
  end
  V.drawStacks(g)
  V.gain.draw(g.x - floor(V.heroSize(g) * .42) - 6, g.y - heroZ - 34)
  V.dv.labels(g); V.drop.labels(g, heroZ)
  for k = 1, #M.gates[g.island] do                -- 건너가기 포탈 아래에 가는 섬 이름
    local s = M.gates[g.island][k]
    if abs(s.x - g.x) < 520 and abs(s.y - g.y) < 1000 then outlined(M.REGIONS[s.to].name, s.x - 150, s.y + 18, 300, "center", 36, ELEMENT[s.to]) end
  end
  if g.island == M.TOWN then outlined("대장간", M.SMITH.x - 150, M.SMITH.y + 10, 300, "center", 36, GOLD); outlined(R.Gear.questDone(g) and "의뢰 완료" or "의뢰", M.NPC.x - 150, M.NPC.y + 10, 300, "center", 36, GOLD); outlined(V.questLabel(g), M.NPC.x - 220, M.NPC.y + 52, 440, "center", 24, CREAM)   -- 가운데 마을 대장간·의뢰 NPC
    button("smith", nil, M.SMITH.x + camX - 110, M.SMITH.y + camY - 290, 220, 350)       -- 건물을 누르면 창이 열린다(2026-12-30 사용자 요청). 가까이 가기만 해서는 안 열린다
    button("townQuest", nil, M.NPC.x + camX - 110, M.NPC.y + camY - 290, 220, 350)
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
-- 배꽃 마을에서 못 가는 곳(2027-01-01 사용자 요청): 막힌 배나무 숲은 짙은 초록으로 덮고, 걸을 수 있는 땅만 밝게, 그 가장자리는 돌담 회색 띠로.
-- 모양은 규칙(M.walk)과 같다: 길 둘레 M.TOWN_WALK · 광장 M.PLAZA_WALK · 결투장 둘레 120
V.BLOCKED, V.STONE = { .2, .34, .2 }, { .74, .74, .7 }
function V.townWalk(e)                             -- e: 바깥으로 더 넓히기
  local A, r, list = M.ARENA, M.TOWN_WALK + e, M.paths[M.TOWN]
  lg.setLineWidth(r * 2)
  for n = 1, #list do
    local p = list[n]
    for k = 1, #p - 1, 2 do
      if p[k + 2] then lg.line(p[k], p[k + 1], p[k + 2], p[k + 3]) end
      gfx.circle("fill", p[k], p[k + 1], r)
    end
  end
  gfx.circle("fill", 0, 0, M.PLAZA_WALK + e)
  local hw, hh = A.w / 2 + 120 + e, A.h / 2 + 120 + e
  rawRect("fill", A.x - hw, A.y - hh, hw * 2, hh * 2)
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
    color(INK); V.townWalk(wall + 2 / k); color(V.STONE); V.townWalk(wall); color(LANDS[i][1]); V.townWalk(0)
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
    if i == M.TOWN then local A, e = M.ARENA, pass == 1 and 2 / k or 0; lg.rectangle("fill", A.x - A.w / 2 - e, A.y - A.h / 2 - e, A.w + 2 * e, A.h + 2 * e) end   -- 결투장 흙 마당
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
    lg.setCanvas(canvas); lg.clear(0, 0, 0, 0)
    lg.push(); lg.origin(); lg.scale(1 / Art.PIXEL); lg.setLineStyle("rough")
  end
  function V.pixelEnd()
    lg.pop(); lg.setScissor()
    lg.setCanvas(target and { target, stencil = true } or nil)
    if sx then lg.setScissor(sx, sy, sw, sh) end
    lg.setColor(1, 1, 1); lg.draw(canvas, 0, 0, 0, Art.PIXEL, Art.PIXEL)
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
  for n = 1, #M.gates[i] do                       -- 이웃 섬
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
    for d = 1, 7 do lg.setColor(1, 1, 1, .8); lg.circle("fill", x + s.dx * d * 162 * k, y + s.dy * d * 162 * k, 2) end
    spot(x + s.dx * 1300 * k, y + s.dy * 1300 * k, 5, ELEMENT[i]); spot(x, y, 7, ELEMENT[s.to])
  end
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
  pill(372, 10, 162); coin(378, 28, 17); outlined(num("gold", g.gold), 404, 13, 122, "right", 24, GOLD)
  pill(562, 10, 150); diamond(568, 28); outlined(num("luck", g.luck), 594, 13, 110, "right", 24, CREAM)
  local fill = min(1, g.pouch / g.stats.pouch)
  pill(372, 56, 340)
  if fill > 0 then color(GOLD, .55); prect(376, 60, max(4, 332 * fill), 28, 0) end
  gourd(378, 74, .62 + .15 * (V.gourd or 0), fill)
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
-- 부적 그림: 종이 부적에 오행 글자
local function charm(x, y, s, i, on)
  if on then color(GOLD); lg.rectangle("fill", x - 24 * s - 4, y - 34 * s - 4, 48 * s + 8, 68 * s + 8, 5) end
  color(INK, on and 1 or .5); lg.rectangle("fill", x - 24 * s, y - 34 * s, 48 * s, 68 * s, 5)
  color(on and CREAM or LINE); lg.rectangle("fill", x - 21 * s, y - 31 * s, 42 * s, 62 * s, 4)
  color(ELEMENT[i], on and 1 or .5); lg.rectangle("fill", x - 21 * s, y - 31 * s, 42 * s, 9 * s); lg.rectangle("fill", x - 21 * s, y + 22 * s, 42 * s, 9 * s)
  text(G.elementHanja[i], x - 30, y - 18, 60, "center", 36, on and INK or DIM)
end


local function veil() button("veil", nil, 0, 0, W, H); lg.setColor(.03, .03, .07, .82); lg.rectangle("fill", 0, 0, W, H) end

-- 확정 결과: 확정으로 얻은 동물 조각(동물 그림 + "+n"), 4칸씩. 없으면 "공명 없음"
function V.drawGot(g)
  local list = V.got
  local rows = math.max(1, math.ceil(#list / 4))
  local h = 220 + rows * 170
  local y0 = floor((H - h) / 2)
  veil()
  panel(40, y0, 640, h)
  outlined("얻은 조각", 0, y0 + 26, W, "center", 36, GOLD)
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
local function bag(g)
  veil()
  outlined("부적", 0, 250, W, "center", 48, GOLD)
  if R.slots(g) < 1 then text("성체부터 쓸 수 있음", 0, 322, W, "center", 24, GOLD)
  else text(memo("slots", R.equipped(g) * 10 + R.slots(g), function(v) return floor(v / 10) .. " / " .. v % 10 end), 0, 316, W, "center", 36) end
  for i = 1, 5 do
    local y, n = 380 + (i - 1) * 124, g.charms[i]
    local grade, on = R.charmGrade(n), g.equip[i] == 1
    button("charm", i - 1, 40, y, 640, 112)
    box(40, y, 640, 112, CARD, 14)
    if on then color(GOLD); lg.setLineWidth(4); lg.rectangle("line", 42, y + 2, 636, 108, 13) end
    charm(94, y + 56, 1.2, i, n > 0)
    text(CHARMS[i], 154, y + 16, 200, "left", 36, n > 0 and CREAM or DIM)
    for k = 1, 5 do color(k <= grade and GOLD or LINE); lg.circle("fill", 164 + (k - 1) * 26, y + 82, 9) end
    if grade > 0 and grade < 5 then bar(330, y + 74, 200, 16, (n - 3 ^ (grade - 1)) / (3 ^ grade - 3 ^ (grade - 1)), ELEMENT[i]) end
    if n > 0 then
      color(on and ELEMENT[1] or LINE); lg.circle("fill", 624, y + 56, 24)
      if on then color(INK); lg.setLineWidth(6); lg.line(613, y + 57, 621, y + 66, 636, y + 47) end
    end
  end
  lg.setColor(1, 1, 1); Art.icon(V.stoneArt(), 84, 1066, 36)                            -- 승급석(아이템 상자에서)
  text(memo("stones", g.stones or 0, function(n) return "승급석 " .. n end), 112, 1048, 200, "left", 24, CREAM)
  button("bag", nil, 380, 1020, 260, 90); box(380, 1024, 260, 80, GOLD); text("닫기", 380, 1044, 260, "center", 36, INK)
end

local function fortune(g)
  veil()
  outlined("대운", 0, 330, W, "center", 48, GOLD)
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
    lg.setColor(1, 1, 1, away and .3 or 1); V.strip.portrait(V.face(a, max(1, R.slotGrade(g, k))), x, y, size)
    if not away then outlined(memo(SLOT_KEYS[k], R.slotLevel(g, k), level), x - 10, y + size - 28, size + 20, "center", 24, CREAM) end
  end
  if k == 1 then V.crown(x + 22, y + 16, 40) end
  if open and a >= 0 then V.sky.mark(g, a, x + size - 16, y + 18, V.time) end   -- 해 = 양, 달 = 음. 지금 세진 때면 밝다
  if k > 1 and open and a < 0 and V.canFill(g) then color(GOLD, .45 + .45 * sin(V.time * 5)); lg.setLineWidth(5); lg.rectangle("line", x - 3, y - 3, size + 6, size + 6, 14) end   -- 넣을 동물이 있는 빈 칸
  if picked then color(WHITE, .7 + .3 * sin(V.time * 6)); lg.setLineWidth(5); lg.rectangle("line", x - 5, y - 5, size + 10, size + 10, 15) end
end
local function news(g)          -- 강화할 수 있으면 십이지 단추에 금빛 점
  for a = 0, 11 do if R.canUpgradeAny(g, a) then return true end end
  return R.canHolyAny(g)
end
local SET_KEYS, SET_FMT = {}, {}
for e = 1, 5 do SET_KEYS[e] = "set" .. e; SET_FMT[e] = function(n) return G.elementHanja[e] .. " " .. n .. "마리 ×" .. R.SET_POWER end end
V.PAIR_LABEL = {}                        -- 음양 짝: "木 음양 ×1.6"
for e = 1, 5 do V.PAIR_LABEL[e] = G.elementHanja[e] .. " 음양 ×" .. R.YINYANG_POWER end
local function teamBar(g, picked)       -- picked: 십이지 창에서 고른 칸(창에서도 같은 자리에 그린다)
  panel(56, 1100, 608, 116, .75)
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
      box(bx, y - 58, w, 36, INK, 8, .85); color(ELEMENT[e]); lg.setLineWidth(3); lg.rectangle("line", bx, y - 58, w, 36, 8)
      text(label, bx, y - 54, w, "center", 24, ELEMENT[e])
      bx = bx + w + 8
    end
    if g.stats.yinyang[e] then                    -- 음양 짝: 같은 오행 양·음 동물 함께(토 빼고)
      local label = V.PAIR_LABEL[e]
      local w = font[24]:getWidth(label) + 20
      box(bx, y - 58, w, 36, INK, 8, .85); color(ELEMENT[e]); lg.setLineWidth(3); lg.rectangle("line", bx, y - 58, w, 36, 8)
      text(label, bx, y - 54, w, "center", 24, ELEMENT[e])
      bx = bx + w + 8
    end
  end
  for i = 1, #SYN do
    local kind = SYN[i][1]
    local n = s.count[kind] or 0
    if n > 0 then
      if kind == "trio" then for e = 1, 5 do if s.trio[e] > 0 then n = 10 + e - 1 end end end
      local c, label = SYN_COLOR[kind], memo(SYN_KEYS[i], n, SYN_FMT[i])
      local w = font[24]:getWidth(label) + 20
      if bx + w > W - 16 then break end
      box(bx, y - 58, w, 36, INK, 8, .85); color(c); lg.setLineWidth(3); lg.rectangle("line", bx, y - 58, w, 36, 8)
      text(label, bx, y - 54, w, "center", 24, c)
      bx = bx + w + 8
    end
  end
end
-- ── 십이지 창: 위 능력치(오행) · 가운데 동물 12칸 · 명식판 돌리기 · 아래는 들판과 같은 자리의 동물 칸 ──
local teamPanel                                    -- 파일 하나의 지역 변수는 200개까지라 묶어 둔다
do
local EDGES = { k = INK, w = { .95, .96, 1 }, s = { .68, .72, .82 }, b = { .6, .38, .22 }, y = GOLD, r = RED, p = { 1, .68, .62 }, g = ELEMENT[1], h = { .72, .93, .72 } }
local STAT = {                                   -- {그림, 이름, 값, 표기}
  { { "..........kkk", ".........kwwk", "........kwwsk", ".......kwwsk.", "......kwwsk..", ".....kwwsk...", ".kk.kwwsk....", ".kykwwsk.....", "..kyysk......", "..kyyk.......", ".kbkkyk......", "kbk..kk......", "kk..........." }, "대장 공격", ABILITY[2] },
  { { ".kkk...kkk.", "krrrk.krrrk", "krpprkrrrrk", "krprrrrrrrk", "krrrrrrrrrk", ".krrrrrrrk.", "..krrrrrk..", "...krrrk...", "....krk....", ".....k....." }, "최대 체력", ABILITY[1] },
  { { ".kkk...kkk.", "kgggk.kgggk", "kghggkggggk", "kgggwwwgggk", "kgggwwwgggk", ".kwwwwwwwk.", "..kgwwwgk..", "...kwwwk...", "....kgk....", ".....k....." }, "회복", ABILITY[3] },
}
for i = 1, #STAT do STAT[i].art = false end
-- 능력치 판: 공격·체력·회복, 그 아래 목화토금수 흡수량과 올려 주는 능력, 여섯째 칸은 동물 관계 배율
local RAISE = { "체력", "대장", "회복", "방어", "부하" }   -- 화 = 대장 공격, 수 = 부하 공격
local POWER_KEYS = { "pw1", "pw2", "pw3", "pw4", "pw5" }
local function powerText(n) local v = floor((R.powerMult(n) - 1) * 1000 + .5) / 10; return "+" .. (v >= 10 and floor(v) or v) .. "%" end
local LOCK = { ".kkkk.", "kw..wk", "kw..wk", "kkkkkk", "kyyyyk", "kykkyk", "kyyyyk", "kkkkkk" }
local function harmony(v) return "조화 " .. V.number(floor(v / 8)) .. " · " .. G.elementHanja[v % 8] .. " 먼저" end
local function stats(g, x, y, w, h)
  color(CREAM); prect(x, y, w, h, 10); color(EDGE); pframe(x, y, w, h, 10, 4)
  -- 조화 = 가장 낮은 오행(2026-12-31 사용자 결정: 골고루 올려야 강해진다). 그 오행을 먹으라고 알려 준다
  local eat = g.stats.eat
  text(memo("harmony", eat.min * 8 + eat.low, harmony), x, y + 8, w, "center", 24, INK)
  for i = 1, 3 do
    local s, sx = STAT[i], x + 16 + (i - 1) * 216
    s.art = s.art or Art.glyph(s[1], EDGES)
    Art.icon(s.art, sx + 28, y + 78, 44)
    text(s[2], sx + 64, y + 42, 150, "left", 24, { .45, .36, .28 })
    text(memo("st" .. i, s[3][2](g.stats), s[3][3]), sx + 64, y + 68, 152, "left", 36, INK)
  end
  for i = 1, 6 do
    local cx, cy = x + 12 + (i - 1) % 3 * 216, y + 122 + floor((i - 1) / 3) * 74
    color(PANEL); prect(cx, cy, 208, 66, 8)
    if i <= 5 then
      if V.glow[i] > 0 then color(ELEMENT[i], .45 * V.glow[i]); prect(cx, cy, 208, 66, 8) end
      box(cx + 8, cy + 9, 48, 48, ELEMENT[i], 8); text(G.elementHanja[i], cx + 8, cy + 14, 48, "center", 36, INK)
      text(num("abs" .. i, g.absorb[i]), cx + 62, cy + 1, 90, "left", 36, ELEMENT[i])
      text(RAISE[i], cx + 130, cy + 5, 70, "right", 24, DIM)
      lg.setColor(1, 1, 1); Art.icon(V.powerArt[i], cx + 104, cy + 48, 30)      -- 속성 공격력(이 오행이 이기는 몬스터를 잡을 때마다)
      text(memo(POWER_KEYS[i], g.power[i], powerText), cx + 112, cy + 35, 88, "right", 24, V.STRONG)
      if g.absorb[i] > eat.cap then                 -- 넘친 만큼은 잠김
        V.lockImg = V.lockImg or Art.glyph(LOCK, { k = INK, w = { .8, .82, .9 }, y = GOLD })
        lg.setColor(1, 1, 1); Art.icon(V.lockImg, cx + 52, cy + 52, 24)
      end
      if i == eat.low then color(GOLD); pframe(cx, cy, 208, 66, 8, 4) end
    else
      local best = 1                              -- 소환 동물로 가장 크게 오른 오행 속성 공격력
      for e = 2, 5 do if g.stats.element[e] > g.stats.element[best] then best = e end end
      local v = g.stats.element[best]
      box(cx + 8, cy + 9, 48, 48, v > 1 and ELEMENT[best] or LINE, 8); text(G.elementHanja[best], cx + 8, cy + 14, 48, "center", 36, INK)
      text("속성", cx + 130, cy + 8, 70, "right", 24, DIM)
      text(memo("elemBest", floor(v * 100 + .5), function(x) return "+" .. (x - 100) .. "%" end), cx + 64, cy + 30, 136, "right", 36, v > 1 and GOLD or DIM)
    end
  end
end
local CELL_W, CELL_H = 104, 216
local function card(g, a, x, y)
  local i, el = a + 1, ELEMENT[G.branchElement(a) + 1]
  local t = V.grade or 1                             -- 고른 등급(새끼·성체·왕·영수)의 레벨·조각
  local lv, n = g[R.LV[t]][i], g[R.SH[t]][i]
  local need = R.shardNeed(lv)
  local own, placed = lv > 0, false
  for k = 1, R.TEAM do if g.team[k] == a then placed = true end end
  button(V.swap and "swapPiece" or "pick", a, x, y, CELL_W, CELL_H - 8)   -- 누르면 동물 창(레벨 업·스킬·소환), 조각 교환 중이면 10 → 1 교환
  color(INK); prect(x, y + 4, CELL_W, CELL_W, 10)
  color(own and el or LINE); prect(x, y, CELL_W, CELL_W, 10)
  color(PANEL, own and .62 or .8); prect(x + 4, y + 4, CELL_W - 8, CELL_W - 8, 8)
  if own then lg.setColor(1, 1, 1) else lg.setColor(.05, .05, .1, .85) end          -- 아직 없는 동물은 그림자
  Art.center(Art.get(ART[t][i]), x + CELL_W / 2, y + CELL_W / 2 + 2, 82)
  if V.cardGlow > 0 and V.cardAnimal == a then color(GOLD, .5 * V.cardGlow); prect(x, y, CELL_W, CELL_W, 10) end
  outlined(G.branches[i], x + 8, y + 6, 40, "left", 24, own and el or DIM)
  if own then outlined(memo(CARD_KEYS[i][1], lv, level), x, y + CELL_W - 30, CELL_W - 8, "right", 24, CREAM) end
  V.sky.mark(g, a, x + 18, y + CELL_W - 18, V.time)
  if placed then color(GOLD); pframe(x - 4, y - 4, CELL_W + 8, CELL_W + 8, 12, 4) end     -- 소환 중
  text(G.animalNames[i], x - 6, y + 110, CELL_W + 12, "center", 24, own and CREAM or DIM)
  -- 아래: 고른 등급 조각이 모인 만큼 차오른다. 어느 등급이든 올릴 수 있으면 오른쪽 위 초록 화살표(2026-12-30 사용자 요청)
  if V.swap then                                   -- 조각 교환: 가진 조각 수와 다음 등급. 10개 넘으면 금빛
    local can = R.canExchange(g, a, t)
    box(x - 2, y + 144, CELL_W + 4, 34, can and GOLD or LINE, 8)
    outlined(memo("sw" .. i, n * 10 + t, function() return t < 4 and n .. "/" .. R.EXCHANGE or "최고" end), x - 6, y + 146, CELL_W + 12, "center", 24, can and CREAM or DIM)
  else
  color(LINE); prect(x - 2, y + 144, CELL_W + 4, 34, 8); bar(x, y + 146, CELL_W, 30, n / need, GOLD)
    outlined(memo(CARD_KEYS[i][2], n * 1000 + need, function(v) return floor(v / 1000) .. "/" .. v % 1000 end), x, y + 148, CELL_W, "center", 24, CREAM)
  end
  if R.canUpgradeAny(g, a) then V.av.arrow(x + CELL_W - 14, y + 18 + floor(sin(V.time * 5) * 2 + .5) * 2, 12) end
end
-- 신수·계절 동물 카드(2027-01-01 등급을 없애며 다시 짬): 누르면 신수 창(레벨업·합치기·스킬·배치). 왕 조각을 합칠 수 있으면 금테
local function holyCard(g, h, x, y)
  local d, a, el = R.HOLY[h], 11 + h, ELEMENT[R.HOLY[h].element + 1]
  local lv, n = g.hlv[h], g.holy[h]
  local need, own = R.shardNeed(lv), lv > 0
  local dy = button("pick", a, x, y, CELL_W, CELL_H - 8) and 3 or 0
  color(INK); prect(x, y + 4, CELL_W, CELL_W, 10)
  color(own and el or LINE); prect(x, y + dy, CELL_W, CELL_W, 10)
  color(PANEL, own and .62 or .8); prect(x + 4, y + 4 + dy, CELL_W - 8, CELL_W - 8, 8)
  if own then lg.setColor(1, 1, 1) else lg.setColor(.05, .05, .1, .85) end
  Art.center(V.face(a), x + CELL_W / 2, y + CELL_W / 2 + 2 + dy, 82)
  if V.cardGlow > 0 and V.cardAnimal == 100 + h then color(GOLD, .5 * V.cardGlow); prect(x, y, CELL_W, CELL_W, 10) end
  if own then outlined(memo(CARD_KEYS[12 + h][1], lv, level), x, y + CELL_W - 30 + dy, CELL_W - 8, "right", 24, CREAM) end
  for k = 2, R.TEAM do if g.team[k] == a then color(GOLD); pframe(x - 4, y - 4 + dy, CELL_W + 8, CELL_W + 8, 12, 4) end end      -- 소환 중
  text(d.name, x - 6, y + 110, CELL_W + 12, "center", 24, own and CREAM or DIM)
  color(LINE); prect(x - 2, y + 144, CELL_W + 4, 34, 8); bar(x, y + 146, CELL_W, 30, n / need, GOLD)
  outlined(memo(CARD_KEYS[12 + h][2], n * 1000 + need, function(v) return floor(v / 1000) .. "/" .. v % 1000 end), x, y + 148, CELL_W, "center", 24, CREAM)
  if R.canHolyUp(g, h) then V.av.arrow(x + CELL_W - 14, y + 18 + floor(sin(V.time * 5) * 2 + .5) * 2, 12)
  elseif R.tradeMax(g, h) > 0 then                 -- 왕 조각 셋이 다 있다: 금빛 +
    color(INK); prect(x + CELL_W - 30, y + 4, 28, 28, 6); color(GOLD); prect(x + CELL_W - 26, y + 15, 20, 6, 0); prect(x + CELL_W - 19, y + 8, 6, 20, 0)
  end
end
function teamPanel(g)
  veil()
  local x, y, w, h = 8, 60, 704, 920
  button("panel", nil, x, y, w, h)
  panel(x, y, w, h, .97)
  color(EDGE); pframe(x + 6, y + 6, w - 12, h - 12, 10, 2)
  color(INK); prect(230, 32, 260, 60, 10); color(EDGE); pframe(230, 32, 260, 60, 10, 4)      -- 이름표
  outlined("십이지", 230, 36, 260, "center", 48, GOLD)
  stats(g, 28, 100, 664, 276)
  -- 오행 갈래: 고른 오행의 동물만
  -- 2026-12-30 사용자 요청: 목화토금수를 넓게, 금화 표시는 없앰, 신수는 아래 등급 줄 오른쪽으로, 오른쪽에 조각 교환
  color(INK); prect(18, 384, 500, 56, 10)
  for e = 0, 5 do                                  -- 전체 · 목화토금수
    local tx, on = 22 + e * 82, V.filter ~= 6 and (V.filter or 0) == e
    button("filter", e, tx, 374, 82, 72)
    if on then box(tx, 388, 78, 46, GOLD, 8) end
    if e == 0 then text("전체", tx, 398, 78, "center", 24, on and INK or CREAM)
    else text(G.elementHanja[e], tx, 390, 78, "center", 36, on and INK or ELEMENT[e]) end
  end
  if V.filter ~= 6 then
    local dy = button("swapMode", nil, 526, 378, 176, 68) and 4 or 0
    box(526, 384 + dy, 176, 56, V.swap and GOLD or LINE, 10)
    text("조각 교환", 526, 396 + dy, 176, "center", 24, V.swap and INK or CREAM)
  end
  color(INK); prect(18, 448, 684, 446, 10)
  local n = 0
  if V.filter == 6 then
    -- 윗줄 = 공격이 센 신수(삼합), 아랫줄 = 팀을 돕는 계절 신수(방합). 오른쪽에 한마디씩
    for h = 1, 8 do holyCard(g, h, slotX((h - 1) % 4 + 1) - 4, 460 + floor((h - 1) / 4) * CELL_H) end
    for row = 0, 1 do
      local y0 = 460 + row * CELL_H
      color(CARD, .6); prect(470, y0, 218, 178, 10)
      outlined(row == 0 and "공격" or "도움", 470, y0 + 14, 218, "center", 48, row == 0 and RED or ELEMENT[1])
      text(row == 0 and "세게 때림" or "팀이 세짐", 470, y0 + 78, 218, "center", 24, CREAM)
      text("왕 조각 셋을", 470, y0 + 112, 218, "center", 24, DIM); text("합쳐서 얻기", 470, y0 + 140, 218, "center", 24, DIM)
    end
    n = 12
  else
    for a = 0, 11 do
      if not V.filter or G.branchElement(a) + 1 == V.filter then card(g, a, slotX(n % 6 + 1) - 4, 460 + floor(n / 6) * CELL_H); n = n + 1 end
    end
  end
  for k = n, 11 do color(CARD, .45); prect(slotX(k % 6 + 1) - 4, 460 + floor(k / 6) * CELL_H, CELL_W, CELL_W, 10) end
  if V.swap and V.filter ~= 6 then                 -- 조각 교환 규칙 한 줄
    local t = V.grade or 1
    outlined(memo("swrule", t, function() return t < 4 and R.TIER_NAMES[t] .. " 조각 " .. R.EXCHANGE .. "개 → " .. R.TIER_NAMES[t + 1] .. " 1개" or "영수는 가장 높은 등급" end), 18, 852, 684, "center", 24, GOLD)
  end
  for t = 1, 5 do                                 -- 등급 고르기: 새끼·성체·왕·영수(따로 열고 따로 올린다) · 신수(신수·계절 동물)
    local tx = 28 + (t - 1) * 134
    local on = t == 5 and V.filter == 6 or t < 5 and V.filter ~= 6 and (V.grade or 1) == t
    local dy = (t == 5 and button("filter", 6, tx, 900, 124, 70) or t < 5 and button("grade", t, tx, 900, 124, 70)) and 4 or 0
    box(tx, 904 + dy, 124, 56, on and GOLD or LINE, 10)
    text(R.TIER_NAMES[t], tx, 916 + dy, 124, "center", 36, on and INK or CREAM)
    if t == 5 and R.canHolyAny(g) then V.av.arrow(tx + 112, 908 + dy, 12) end
  end
  -- 닫기
  local dy = button("team", nil, 634, 28, 86, 86) and 4 or 0
  color({ .5, .14, .14 }); prect(646, 40, 64, 64, 10); color(RED); prect(646, 34 + dy, 64, 64, 10); color(INK); pframe(646, 34 + dy, 64, 64, 10, 2)
  for pass = 1, 2 do
    if pass == 1 then color(INK) else lg.setColor(1, 1, 1) end
    lg.setLineWidth(pass == 1 and 16 or 8)
    lg.line(664, 52 + dy, 692, 80 + dy); lg.line(692, 52 + dy, 664, 80 + dy)
  end
  -- 들판과 같은 자리의 동물 칸. 칸을 고르고 위에서 동물을 누르면 들어간다
  color(EDGE); prect(20, 996, 176, 2, 0); prect(524, 996, 176, 2, 0)
  outlined(memo("teamPw", floor(R.teamPower(g)), function(v) return "팀 전투력 " .. V.number(v) end), 200, 981, 320, "center", 24, GOLD)
  teamBar(g, V.slot or 0)
  local s = V.slot
  dy = button("autoTeam", nil, 190, 1220, 220, 60) and 2 or 0
  box(190, 1226 + dy, 220, 46, GOLD); text("자동 배치", 190, 1231 + dy, 220, "center", 36, INK)
  if s and s > 1 and g.team[s] >= 0 then
    dy = button("unslot", nil, 430, 1220, 140, 60) and 2 or 0
    box(430, 1226 + dy, 140, 46, CARD); text("빼기", 430, 1231 + dy, 140, "center", 36, CREAM)
  end
end
end

-- ── 메뉴: 배경 없이 그림만, 아래에 검은 테두리 흰 글자. 왼쪽 위(설정·우편·VIP·장신구·축지부·운세)와 오른쪽 세로(상점·명식·십이지) ──
local MENU = {                                    -- {단추, 그림, 글자, 가운데 x, 위 y}
  { "settings", "icons/settings", "설정", 56, 124 }, { "mail", "icons/mail", "우편", 160, 124 }, { "vip", nil, "VIP", 264, 124 }, { "gear", "items/norigae", "장신구", 56, 226 }, { "swift", "items/swift", "축지부", 160, 226 }, { "fate", nil, "운세", 264, 226 },   -- 프로필은 맨 왼쪽 위 둥근 칸을 누른다(2027-01-01 사용자 요청)
  { "shop", "icons/shop", "상점", 666, 376 }, { "pillars", "icons/pillars", "명식", 666, 482 }, { "book", "icons/book", "십이지", 666, 588 }, { "tasks", "icons/q-quest", "퀘스트", 666, 694 },
}
local function menu(g)
  for k = 1, #MENU do
    local m = MENU[k]
    local id, x, y = m[1], m[4], m[5]
    local dy = button(id, nil, x - 48, y - 2, 96, 102) and 4 or 0
    lg.setColor(1, 1, 1)
    if m[2] then Art.menuIcon(Art.get(m[2]), x, y + 34 + dy, 60)
    elseif id == "fate" then Art.menuIcon(V.sv.orb, x, y + 34 + dy, 60)      -- 오늘의 운세 구슬
    else                                          -- VIP: 귀인(貴人) 금패. 그림이 오면 바꾼다
      lg.setColor(1, 1, 1); lg.circle("fill", x, y + 34 + dy, 36); color(INK); lg.circle("fill", x, y + 34 + dy, 32); color(GOLD); lg.circle("fill", x, y + 34 + dy, 28)
      color(RED); lg.circle("fill", x, y + 34 + dy, 22); text("貴", x - 30, y + 15 + dy, 60, "center", 36, CREAM)
    end
    if id == "swift" and g.swiftT > 0 then         -- 축지부: 쓰는 중이면 이름 대신 남은 시간
      outlined(memo("swiftT", math.ceil(g.swiftT), function(v) return ("%d:%02d"):format(floor(v / 60), v % 60) end), x - 60, y + 68 + dy, 120, "center", 24, GOLD)
    else outlined(m[3], x - 60, y + 68 + dy, 120, "center", 24, WHITE) end
    if id == "swift" then outlined(memo("swiftN", g.swift, tostring), x, y + 34 + dy, 46, "right", 24, g.swift > 0 and CREAM or DIM) end
    if id == "pillars" and g.gold >= R.DRAW_COST or id == "book" and news(g) or id == "fate" and V.sv.news(g) or id == "tasks" and V.tv.news(g) then
      color(INK); lg.circle("fill", x + 36, y + 6, 12); color(GOLD); lg.circle("fill", x + 36, y + 6, 8 + sin(V.time * 6) * 2)
    end
  end
end
-- 설정: 소리 켜고 끄기 · 처음부터
local function settingsMenu()
  veil()
  box(110, 400, 500, 440, CARD, 18)
  outlined("설정", 110, 430, 500, "center", 48, GOLD)
  local dy = button("sound", nil, 150, 510, 420, 90) and 4 or 0
  box(150, 512 + dy, 420, 80, LINE, 12)
  Art.icon(Art.get("icons/sound"), 200, 552 + dy, 60, V.sound and 1 or .35)
  text("소리", 250, 534 + dy, 150, "left", 36, CREAM); text(V.sound and "켬" or "끔", 430, 534 + dy, 110, "right", 36, V.sound and GOLD or DIM)
  dy = button("restart", nil, 150, 614, 420, 90) and 4 or 0
  box(150, 616 + dy, 420, 80, LINE, 12)
  Art.icon(Art.get("icons/restart"), 200, 656 + dy, 60)
  text("처음부터", 250, 638 + dy, 290, "left", 36, CREAM)
  dy = button("settings", nil, 230, 734, 260, 80) and 4 or 0
  box(230, 738 + dy, 260, 72, GOLD); text("닫기", 230, 754 + dy, 260, "center", 36, INK)
end
local function restartMenu()
  veil()
  box(80, 440, 560, 360, CARD, 18)
  outlined("처음부터", 80, 480, 560, "center", 48, GOLD)
  text("지금까지 키운 것이 모두 사라짐", 80, 566, 560, "center", 24, DIM)
  local no = button("restartNo", nil, 110, 650, 240, 110) and 4 or 0
  box(110, 654 + no, 240, 96, LINE, 14); text("취소", 110, 678 + no, 240, "center", 36, CREAM)
  local yes = button("restartYes", nil, 370, 650, 240, 110) and 4 or 0
  box(370, 654 + yes, 240, 96, RED, 14); text("다시 시작", 370, 678 + yes, 240, "center", 36, CREAM)
end

-- 포탈: 갈 섬 고르기
local function portalMenu(g)
  veil()
  outlined("포탈", 0, 120, W, "center", 48, GOLD)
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
  outlined(M.REGIONS[i].name, 0, 130, W, "center", 48, GOLD)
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
  button("mapDrag", nil, bx, by, bw, bh)           -- 끌어서 지도 옮기기. 섬 단추가 이긴다
  outlined("월드맵", 0, 130, W, "center", 48, GOLD)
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
    for d = 0, 8 do lg.setColor(1, 1, 1, .5 + .5 * sin(V.time * 4 - d)); lg.circle("fill", gx + s.dx * 1300 * k * d / 8, gy + s.dy * 1300 * k * d / 8, 2) end
    spot(gx, gy, 5, ELEMENT[s.to]); spot(gx + s.dx * 1300 * k, gy + s.dy * 1300 * k, 5, ELEMENT[i])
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
V.birth = { year = 1995, month = 1, day = 1, hour = -1 }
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
  local y = 248
  text(label, x, y - 44, w, "center", 24, DIM)
  local up = button("turnUp", field, x, y, w, 76); box(x, y, w, 72, up and LINE or CARD, 12)
  color(CREAM); lg.polygon("fill", x + w / 2 - 20, y + 48, x + w / 2, y + 22, x + w / 2 + 20, y + 48)
  local b = V.birth
  local value = field == "hour" and (b.hour < 0 and "모름" or HOURS[b.hour + 1] .. "시") or b[field]
  text(value, x, y + 88, w, "center", 48, GOLD)
  local down = button("turnDown", field, x, y + 156, w, 76); box(x, y + 156, w, 72, down and LINE or CARD, 12)
  color(CREAM); lg.polygon("fill", x + w / 2 - 20, y + 180, x + w / 2, y + 206, x + w / 2 + 20, y + 180)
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
    color(INK); lg.rectangle("fill", 0, 0, W, H); V.sv.draw(p, true, keep); return
  end
  local home = G.stemElement(p[3]) + 1
  local land = LANDS[home]
  color(land[4]); lg.rectangle("fill", 0, 0, W, H)
  for i = 0, 11 do lg.setColor(1, 1, 1, .09); lg.setLineWidth(4); lg.arc("line", "open", (i * 197 + V.time * 14) % 800 - 40, 620 + i * 53, 30, pi * 1.2, pi * 1.8) end
  outlined("팔자키우기", 0, 56, W, "center", 72, GOLD)
  text(V.birth.hour == 0 and "밤 11:30 뒤에 태어났으면 다음 날로" or "태어난 날 (양력)", 0, 146, W, "center", 24)
  stepper("year", "년", 30, 190); stepper("month", "월", 236, 140); stepper("day", "일", 392, 140); stepper("hour", "시", 548, 142)
  lg.setFont(V.tagFont); color(CREAM); lg.printf(V.birth.hour < 0 and "몰라도 돼요" or V.hourSpan(V.birth.hour), 520, 482, 198, "center")
  for i = 1, 4 do
    local x, c = 88 + (i - 1) * 140, p[i]
    local me = i == 3
    local guess = i == 4 and V.birth.hour < 0           -- 시 모름: 무작위 시주
    text(guess and "시주 ?" or PILLARS[i], x, 520, 124, "center", 24, me and GOLD or guess and DIM or CREAM)
    for k = 0, 1 do
      local e = c < 0 and 0 or (k == 0 and G.stemElement(c) or G.branchElement(c)) + 1
      box(x + 20, 556 + k * 92, 84, 84, e > 0 and ELEMENT[e] or CARD)
      if e > 0 then text(k == 0 and G.stems[c % 10 + 1] or G.branches[c % 12 + 1], x + 20, 574 + k * 92, 84, "center", 48, INK) end
    end
    if me then color(CREAM); lg.setLineWidth(5); lg.rectangle("line", x + 18, 554, 88, 88, 11) end       -- 일간 = 나
  end
  V.natalChips(p, 40, 750, 640, 52, 24)          -- 명식 오행 = 그 오행 동물 공격력·주문력
  panel(36, 830, 648, 250, .9)                      -- 나는 누구: 자세한 풀이는 다음 장(내 사주)에서
  local animal, define = keep or p[1] % 12, S.define(p)
  local cut = define:find(" · ", 1, true)
  lg.setColor(0, 0, 0, .25); lg.ellipse("fill", 140, 1034, 62, 13)
  lg.setColor(1, 1, 1); Art.stand(Art.get("cubs/" .. G.animalIds[animal + 1]), 140, 1034 - abs(sin(V.time * 3)) * 8, 150, true)
  text("나는", 252, 866, 410, "left", 24, DIM)
  text(define:sub(1, cut - 1), 252, 906, 420, "left", 36, GOLD); text(define:sub(cut + #" · "), 252, 950, 420, "left", 36, CREAM)
  text("첫 대장 " .. G.animalNames[animal + 1], 252, 1008, 420, "left", 24, ELEMENT[home])
  local held = button("birthRead", nil, 150, 1124, 420, 100)
  box(150, 1128 + (held and 4 or 0), 420, 88, GOLD, 16); text("내 사주 보기", 150, 1142 + (held and 4 or 0), 420, "center", 48, INK)
end

-- 연습 모드 단추: ◀ 동물 ▶ · 새끼·성체·왕·영수
local function practicePanel(g)
  local y, t = 346, R.heroTier(g)          -- 왼쪽 위 메뉴·신수 체력 막대 아래
  lg.push(); lg.translate(16, 0)
  panel(96, y - 6, 460, 76, .85)
  for k = -1, 1, 2 do
    local x = k < 0 and 102 or 252
    button("pAnimal", k, x + 16, y, 56, 64); box(x, y, 56, 64, CREAM, 10)
    text(k < 0 and "◀" or "▶", x, y + 14, 56, "center", 36, INK)
  end
  text(R.nameOf(g.animal), 158, y + 14, 94, "center", 36, CREAM)
  for k = 1, 4 do
    local x = 314 + (k - 1) * 60
    button("pTier", k, x + 16, y, 56, 64); box(x, y, 56, 64, k == t and GOLD or DIM, 10)
    text(R.TIER_NAMES[k], x - 10, y + 20, 76, "center", 24, INK)
  end
  lg.pop()
end

function V.blocked(g) return V.got ~= nil or V.settings or V.profile or V.fate or V.bag or V.panel or V.pick or V.team or V.restart or V.portal or V.map or V.shop or V.gear or V.tasks or g.pending > 0 end
function V.draw(g)
  count = 0
  world(g)
  lg.setLineStyle("rough")                       -- UI 선도 픽셀처럼(번짐 없이)
  if g.hp < g.stats.hp * .3 and g.down <= 0 then        -- 위험: 가장자리 붉은빛
    for i = 0, 5 do color(RED, .07); lg.setLineWidth(26 - i * 4); lg.rectangle("line", 0, 0, W, H) end
  end
  V.guideX, V.guideY = -999, -999
  local s = nearestSafe(g)
  if s then guideTo(g, s.x, s.y, "home") end
  if g.spill > 0 and g.spillAt == g.island then guideTo(g, g.spillX, g.spillY, "spill") end
  if V.blocked(g) then V.strip.close(); if not V.team then V.strip.cancel() end end    -- 다른 창이 뜨면 후보 줄·끌기는 그만둔다
  header(g); menu(g); teamBar(g); V.strip.draw(g)
  if g.dun then V.tv.hud(g) end
  if V.practice and not V.team then practicePanel(g) end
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
  if V.got then V.drawGot(g) elseif g.pending > 0 then fortune(g) elseif V.bag then bag(g)
  elseif V.restart then restartMenu() elseif V.settings then settingsMenu() elseif V.profile then V.sv.draw(V.sv.natal(g), false, g.natal[1] < 0 and g.animal < 12 and g.animal or nil) elseif V.fate then V.sv.drawFate(g)
  elseif V.shop then V.gv.shop(g) elseif V.gear then V.gv.gear(g) elseif V.quest then V.gv.quest(g)
  elseif V.tasks then V.tv.draw(g)
  elseif V.portal then portalMenu(g) elseif V.map then (V.world and worldMap or bigMap)(g)
  elseif V.panel then veil(); Board.draw(g)
  elseif V.pick then veil(); Board.drawPick(g)
  elseif V.team then teamPanel(g); if V.animal then V.av.draw(g, V.animal); if V.place then V.av.drawPlace(g, V.animal) end end end
  if not V.animal and (V.team or not V.blocked(g)) then V.strip.drawDrag(g) end
  if V.noticeTime > 0 then outlined(V.notice, 0, 300, W, "center", 48, GOLD, min(1, V.noticeTime * 2)) end
end

function V.load()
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
  V.hpFont = lg.newFont("assets/fonts/neodgm.ttf", 22, "mono"); V.hpFont:setFilter("nearest", "nearest")
  font[22] = V.hpFont                                -- 부하 피해 숫자
  V.hanjaArt()   -- 강·약 한자 그림(체력 막대와 함께 0.8배)
  buildIslands(); buildRelief()
  V.tiles = require("src.view.tiles"); V.tiles.load()
  canvas = lg.newCanvas(W / Art.PIXEL, H / Art.PIXEL)
  V.ground4 = lg.newCanvas(W / Art.PIXEL / 2 + 2, H / Art.PIXEL / 2 + 2); V.ground4:setFilter("nearest", "nearest")
  canvas:setFilter("nearest", "nearest")
  -- 들판·단추 그림은 미리 읽어 걷는 중에 끊기지 않게 한다
  for i = 1, 6 do
    Art.get(HOUSE_ART[i])
    for k = 1, #PROPS[i] do Art.get(PROPS[i][k]) end
    for k = 1, #PROPS[i].trees do Art.get(PROPS[i].trees[k]) end
    for k = 1, 6 do Art.get(DETAILS[i][k]) end
    Art.get(PROPS[i].marks[1]); Art.get(PROPS[i].marks[2]); Art.get(DETAILS[i].flat)
  end
  for k = 1, #MENU do if MENU[k][2] then Art.get(MENU[k][2]) end end
  for k = 1, 4 do Art.get(HOUSES[k][4]) end
  Art.get("field/portal"); Art.get("field/jangseung"); Art.get("icons/sound")
  require("src.view.season").load(Art)              -- 계절 신수 임시 그림
  V.fx = require("src.view.strikefx")
  V.fx.load(Art)
  V.pv = require("src.view.palview"); V.pv.init({ ART = ART, ELEMENT = ELEMENT, fx = V.fx })      -- 소환 동물(요정)
  V.sx = require("src.view.skillfx"); V.sx.init({ Art = Art, pv = V.pv })      -- 호랑이·토끼·뱀·말의 공격 모습
  V.sky = require("src.view.sky"); V.sky.load()
  V.dv = require("src.view.denview"); V.dv.init({ outlined = outlined, face = V.face, time = function() return V.time end, ELEMENT = ELEMENT, CREAM = CREAM, GOLD = GOLD, LANDS = LANDS, base = V.tiles.base })   -- 열두 동물 굴
  V.av = require("src.view.animalview")
  V.sv = require("src.view.sajuview")               -- 내 사주(시작·프로필)·오늘의 운세
  V.sv.init({ leading = function(h) font[24]:setLineHeight(h) end, button = button, text = text, outlined = outlined, box = box, memo = memo, veil = veil, prect = prect, pframe = pframe, pring = pring, natalChips = V.natalChips, birth = V.birthPillars, time = function() return V.time end,
    ELEMENT = ELEMENT, INK = INK, CARD = CARD, LINE = LINE, CREAM = CREAM, DIM = DIM, GOLD = GOLD })
  local function close(id)                            -- 창 오른쪽 위 닫기(×)
    local dy = button(id, nil, 612, 22, 90, 86) and 4 or 0
    color({ .5, .14, .14 }); prect(624, 38, 64, 64, 10); color(RED); prect(624, 32 + dy, 64, 64, 10); color(INK); pframe(624, 32 + dy, 64, 64, 10, 2)
    lg.setColor(1, 1, 1); lg.setLineWidth(8); lg.line(642, 50 + dy, 670, 78 + dy); lg.line(670, 50 + dy, 642, 78 + dy)
  end
  V.av.init({ tagFont = V.tagFont, close = close, stoneArt = V.stoneArt, RED = RED, button = button, text = text, outlined = outlined, panel = panel, box = box, memo = memo, veil = veil, number = V.number, prect = prect, pframe = pframe, bar = bar, lock = lock, level = level,
    grade = function() return V.animal and V.animal > 11 and R.HOLY_GRADE or V.grade or 1 end, face = V.face, slot = function() return V.slot end, crown = V.crown, time = function() return V.time end, mouse = function() return V.mx, V.my end,
    ART = ART, ELEMENT = ELEMENT, EDGE = EDGE, PANEL = PANEL, INK = INK, CARD = CARD, LINE = LINE, CREAM = CREAM, DIM = DIM, GOLD = GOLD })
  V.strip = require("src.view.teamstrip")          -- 전장 아래 동물 칸: 끌기·후보 줄·프리셋
  V.strip.init({ button = button, text = text, outlined = outlined, panel = panel, box = box, memo = memo, number = V.number, prect = prect, pframe = pframe, level = level,
    slotBox = V.slotBox, face = V.face, time = function() return V.time end, ART = ART, ELEMENT = ELEMENT, INK = INK, CARD = CARD, LINE = LINE, CREAM = CREAM, DIM = DIM, GOLD = GOLD, RED = RED })
  V.tv = require("src.view.taskview")
  V.gv = require("src.view.gearview")
  V.gain = require("src.view.gainpop")              -- 얻은 능력치: 캐릭터 왼쪽 아이콘 + 초록 숫자
  V.gain.init({ outlined = outlined, number = V.number, font = font, time = function() return V.time end })
  V.gainIcon = {}                                   -- 1~5 오행 능력치, 이름 = 퀘스트 보상 종류(tasks.lua)
  for e = 1, 5 do V.gainIcon[e] = function(x, y, size, a) Art.icon(Art.get(V.GAIN_ICON[e]), x, y, size, a) end; Art.get(V.GAIN_ICON[e]) end
  V.powerArt = {}                                   -- 속성 공격력 아이콘: 날이 그 오행 색인 칼(코드 그림)
  for e = 1, 5 do
    local c = ELEMENT[e]
    V.powerArt[e] = Art.glyph({ "...........kkkk", "..........kwwck", ".........kwwcck", "........kwwcck.", ".......kwwcck..", "......kwwcck...", ".kk..kwwcck....", ".kykkwccck.....", ".kyykwcck......", "..kyyyck.......", "...kyyyk.......", "..kbkkyyk......", ".kbk..kkk......", "kbk............", "kk............." },
      { k = INK, w = { .5 + c[1] * .5, .5 + c[2] * .5, .5 + c[3] * .5 }, c = c, y = GOLD, b = { .6, .38, .22 } })
    V.gainIcon[V.POWER_KEY[e]] = function(x, y, size, a) Art.icon(V.powerArt[e], x, y, size, a) end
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
  V.tv.init({ close = close, time = function() return V.time end, diamond = diamond, button = button, text = text, outlined = outlined, panel = panel, box = box, memo = memo, veil = veil, number = V.number, prect = prect, pframe = pframe, bar = bar, lock = lock, level = level,
    EDGE = EDGE, INK = INK, CARD = CARD, LINE = LINE, CREAM = CREAM, DIM = DIM, GOLD = GOLD, RED = RED, GREEN = ELEMENT[1] })
  V.gv.init({ button = button, text = text, outlined = outlined, panel = panel, box = box, memo = memo, veil = veil, coin = coin, number = V.number, INK = INK, CARD = CARD, LINE = LINE, CREAM = CREAM, DIM = DIM, GOLD = GOLD, RED = RED, GREEN = ELEMENT[1] })
  Board.init({ button = button, text = text, outlined = outlined, panel = panel, box = box, memo = memo, diamond = diamond, coin = coin, ELEMENT = ELEMENT, INK = INK })
end

return V
