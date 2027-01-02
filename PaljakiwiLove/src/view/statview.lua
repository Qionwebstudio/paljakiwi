-- 십이지 창 맨 위의 능력치 다섯(2027-01-02 사용자 요청): 목 최대 체력 · 화 대장 공격 · 토 회복 · 금 방어 · 수 부하 공격, 아이콘은 그 오행 것 하나씩.
-- 오른쪽 위 느낌표를 누르면 "능력치 자세히" 창: 한 줄에 뜻 하나씩, 숫자가 무엇인지 풀어 적는다. 아무 데나 누르면 닫힌다.
-- 값은 rules.lua(R.refresh의 g.stats)가 정하고, 여기는 그리기만 한다.
local R = require("src.game.rules")
local G = require("src.saju.ganji")
local P = require("src.view.paper")
local Art = require("src.view.art")
local lg = love.graphics
local floor = math.floor
local S = { open = false }
local K
local NAME = { "최대 체력", "대장 공격", "회복", "방어", "부하 공격" }
local MEAN = { "다 닳으면 쓰러져요", "대장이 한 번 때리는 힘", "1초마다 다시 차는 체력", "높을수록 맞을 때 덜 아파요", "부하들이 한 번씩 때리는 힘의 합" }
local KEY = {}
for i = 1, 5 do KEY[i] = { "sv" .. i, "svEat" .. i, "svKnife" .. i, "svSum" .. i } end
local LOCK = { ".kkkk.", "kw..wk", "kw..wk", "kkkkkk", "kyyyyk", "kykkyk", "kyyyyk", "kkkkkk" }
local lock
function S.init(kit) K = kit; lock = Art.glyph(LOCK, { k = K.INK, w = { .8, .82, .9 }, y = K.GOLD }) end
local function value(g, i) return K.memo(KEY[i][1], K.ability[i][2](g.stats), K.ability[i][3]) end
local function tint(i, x, y, w, h, a, r) local c = K.ELEMENT[i]; lg.setColor(c[1], c[2], c[3], a); lg.rectangle("fill", x, y, w, h, r or 14) end

-- 맨 위 다섯 칸과 느낌표
function S.top(g, x, y)
  for i = 1, 5 do
    local cx = x + (i - 1) * 122
    P.box(cx, y, 117, 122, P.CARD, 14); tint(i, cx + 2, y + 2, 113, 118, .2 + .4 * K.glow[i], 12)
    K.icon[i](cx + 58, y + 27, 44, 1)
    P.text(NAME[i], cx, y + 50, 117, "center", 22, P.SOFT)
    P.text(value(g, i), cx - 6, y + 79, 129, "center", 30, P.PEN[i])
  end
  local dy = K.button("statHelp", nil, 630, y + 8, 80, 90) and 3 or 0
  P.ball(665, y + 45, 21, { .72, .47, .12 }); P.ball(665, y + 41 + dy, 21, { 1, .82, .34 })
  P.text("!", 640, y + 22 + dy, 50, "center", 34, P.BROWN)
end

-- ── 능력치 자세히 ──
local X, W = 38, 644
local function head(s, mean, y)
  P.text(s, X + 4, y, W, "left", 30, P.BROWN)
  P.text(mean, X + 4, y + 34, W, "left", 23, P.SOFT)
end
local function chip(i, y, s, knife)                 -- 오행 한 칸: 그 오행 글자(속성 칼은 칼 그림) + 값
  local x = X + (i - 1) * 130
  P.box(x, y, 124, 50, P.CARD, 12); tint(i, x + 2, y + 2, 120, 46, .16, 10)
  if knife then lg.setColor(1, 1, 1); Art.icon(K.knife[i], x + 22, y + 25, 30) else P.text(G.elementHanja[i], x + 4, y + 7, 36, "center", 30, P.PEN[i]) end
  P.text(s, x + 36, y + 11, 82, "right", 25, P.PEN[i])
end
local function tenth(n) local v = floor((R.powerMult(n) - 1) * 1000 + .5) / 10; return "+" .. (v >= 10 and floor(v) or v) .. "%" end
local function percent(v) return (v >= 100 and "+" or "-") .. math.abs(v - 100) .. "%" end
local function first(e) return G.elementHanja[e] .. " 먼저! 가장 적은 오행이 늘면 모든 동물이 세져요" end
function S.draw(g)
  K.button("statClose", nil, 0, 0, 720, 1280)
  lg.setColor(.12, .08, .05, .62); lg.rectangle("fill", 0, 0, 720, 1280)
  K.sheet("능력치 자세히", 10, 120, 700, 1000)
  K.button("statClose", nil, 0, 0, 720, 1280)       -- 창 안을 눌러도 닫힌다
  for i = 1, 5 do                                   -- 한 줄에 능력치 하나: 아이콘 · 이름 · 뜻 · 값
    local y = 166 + (i - 1) * 78
    P.box(X, y, W, 72, P.CARD, 14); tint(i, X + 2, y + 2, W - 4, 68, .14, 12)
    K.icon[i](X + 38, y + 36, 44, 1)
    P.text(NAME[i], X + 76, y + 5, 240, "left", 30, P.BROWN)
    P.text(MEAN[i], X + 76, y + 40, 400, "left", 23, P.SOFT)
    P.text(value(g, i), X + W - 220, y + 15, 204, "right", 36, P.PEN[i])
  end
  local eat, held = g.stats.eat, false
  head("모은 오행", "몬스터를 잡으면 늘고, 바로 위 능력치를 올려 줘요", 572)
  for i = 1, 5 do
    chip(i, 634, K.memo(KEY[i][2], floor(g.absorb[i]), K.number))
    if g.absorb[i] > eat.cap then held = true; lg.setColor(1, 1, 1); Art.icon(lock, X + (i - 1) * 130 + 112, 634, 24) end      -- 넘친 만큼은 잠김
  end
  lg.setColor(.93, .6, .08); lg.setLineWidth(4); lg.rectangle("line", X + (eat.low - 1) * 130, 634, 124, 50, 12)
  P.text(K.memo("svLow", eat.low, first), X + 4, 692, W, "left", 23, P.GOLD)
  if held then P.text("자물쇠: 너무 앞선 만큼은 잠겨요. 적은 오행이 늘면 풀려요", X + 4, 720, W, "left", 23, P.SOFT) end
  head("속성 칼", "칼 표시가 있는 몬스터를 잡으면 늘고, 그 오행 공격이 세져요", 760)
  for i = 1, 5 do chip(i, 822, K.memo(KEY[i][3], g.power[i], tenth), true) end
  head("속성 공격 합계", "속성 칼 + 동물 배치 + 내 사주를 모두 합친 값이에요", 890)
  for i = 1, 5 do chip(i, 952, K.memo(KEY[i][4], floor(g.stats.element[i] * 100 + .5), percent)) end
  P.text("아무 곳이나 누르면 닫혀요", X, 1046, W, "center", 23, P.SOFT)
end
return S
