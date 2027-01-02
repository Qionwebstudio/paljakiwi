-- 동물 창(2026-12-30): 십이지 창에서 동물을 누르면 열린다. 등급 고르기 · 큰 그림 · 속성(음양·오행) · 레벨업·승급·스킬 탭 · 칸에 넣기.
-- 프로필 창도 여기 스킬 줄·보너스 줄을 빌려 쓴다. 규칙은 rules.lua, 여기서는 그리기만 한다.
-- 단추 id(main.lua가 받는다): grade(등급 고르기) · upgrade(arg 동물: 고른 등급 레벨 올리기) · summon(arg 동물: 고른 칸에 고른 등급으로) · animal(닫기)
--   animalTurn(arg ±1: 앞·뒤 동물) · animalTab(1 레벨업 · 2 승급 · 3 스킬) · rankUp(arg 동물: 고른 등급 승급)
local G = require("src.saju.ganji")
local R = require("src.game.rules")
local Tell = require("src.game.skilltext")       -- 스킬 설명(앞의 적 몇 마리에게 공격력의 몇 %)
local Art = require("src.view.art")
local floor, max, min = math.floor, math.max, math.min
local AV = {}
local K                                          -- view.lua가 넘겨준 그리기 도구·색
local W = 720
local GRADE_COLOR = { { .93, .89, .77 }, { .71, .92, .33 }, { .25, .55, 1 }, { .70, .35, 1 }, { .36, .86, .84 } }   -- 새끼·성체·왕·영수·신수(명식판 딱지와 같은 색)
local GREEN = { .42, .86, .38 }
local skill = {}                                 -- R.skills 결과를 담아 두는 표(매 프레임 새로 만들지 않는다)
AV.GRADE_COLOR, AV.GREEN = GRADE_COLOR, GREEN

function AV.init(kit)
  K = kit
  K.skin.ink(GREEN, { .13, .5, .16 })              -- 밝은 창에서는 진한 초록 글자
end

local function key(name, a) return name .. a end   -- memo 자리 이름
local function color(c, a) c = K.skin.fill(c); love.graphics.setColor(c[1], c[2], c[3], a or 1) end
local function dark(a) local c = K.skin.OUT; love.graphics.setColor(c[1], c[2], c[3], a or 1) end      -- 그림·꼬리표의 짙은 테두리

-- 초록 위쪽 화살표(레벨을 올릴 수 있음). x, y = 가운데, s = 반 너비
function AV.arrow(x, y, s)
  local lg = love.graphics
  for pass = 1, 2 do
    local e = pass == 1 and 3 or 0
    if pass == 1 then dark() else color(GREEN) end
    lg.polygon("fill", x - s - e, y + e * .4, x, y - s - e * 1.4, x + s + e, y + e * .4)
    K.prect(x - s * .45 - e, y - 2, s * .9 + 2 * e, s + e + 2, 0)
  end
end

-- 스킬 세 칸: 그 등급에 없는 칸은 빈 자리, 아직이면 자물쇠 + 열리는 레벨, 열렸으면 이름 + 강화 점 다섯
function AV.skillRow(g, t, lv, x, y, w)
  local lg = love.graphics
  R.skills(t, lv, skill)
  local cw = floor((w - 16) / 3)
  for k = 1, 3 do
    local cx, st = x + (k - 1) * (cw + 8), skill[k]
    if k > R.SKILL_COUNT[t] then
      color(K.INK, .5); K.prect(cx, y, cw, 84, 8)
    else
      color(st >= 0 and K.CARD or K.INK); K.prect(cx, y, cw, 84, 8)
      color(st >= 0 and GRADE_COLOR[t] or K.LINE); K.pframe(cx, y, cw, 84, 8, 2)
      if st < 0 then
        K.lock(cx + 34, y + 30, .5)
        K.text(K.memo(key("avo", k), R.SKILL_OPEN[k], K.level), cx + 56, y + 24, cw - 64, "left", 24, K.DIM)
      else
        K.text("스킬 " .. k, cx, y + 10, cw, "center", 24, K.CREAM)
        for p = 1, R.SKILL_MAX do                -- 강화 단계: 채운 점
          color(p <= st and K.GOLD or K.LINE); K.prect(cx + floor(cw / 2) - 54 + (p - 1) * 22, y + 52, 16, 16, 0)
        end
      end
    end
  end
  lg.setColor(1, 1, 1)
end

-- 레벨 보너스 다섯 칸: 이 등급 레벨이 준 것(+n%), 그 아래 다음 보너스 레벨
function AV.bonusRow(lv, x, y, w)
  local cw = floor((w - 32) / 5)
  local nextLv, nextKind = R.nextLevelBonus(lv)
  for k = 1, 5 do
    local cx, n = x + (k - 1) * (cw + 8), R.levelBonusCount(lv, k)
    local on = n > 0
    color(on and K.CARD or K.INK); K.prect(cx, y, cw, 76, 8)
    if k == nextKind then color(K.GOLD); K.pframe(cx, y, cw, 76, 8, 2) end
    K.text(R.LV_BONUS_NAMES[k], cx, y + 6, cw, "center", 24, on and K.CREAM or K.DIM)
    K.text(K.memo(key("avb", k), n, function(v) return "+" .. floor(v * R.LV_BONUS_STEP * 100 + .5) .. "%" end), cx, y + 40, cw, "center", 24, on and K.GOLD or K.DIM)
  end
  K.text(K.memo("avnext", nextLv * 10 + nextKind, function() return "다음 LV " .. nextLv .. " " .. R.LV_BONUS_NAMES[nextKind] .. " +5%" end), x, y + 82, w, "center", 24, K.DIM)
end

-- ── 동물 창(2026-12-31 다시 짬): 위 = 등급·그림·속성(음양·오행)·전투력, 가운데 = 탭 내용, 아래 = 레벨업·승급·스킬 ──
-- 속성 색은 AGENTS 오행 색 규칙(토 회색·금 금색). 음양은 전통대로 지지 차례의 홀짝: 子寅辰午申戌 양, 丑卯巳未酉亥 음
local FIVE = { { .36, .72, .43 }, { .91, .39, .3 }, { .61, .61, .64 }, { .89, .71, .29 }, { .32, .56, .9 } }
local YANG, YIN = { .97, .93, .83 }, { .3, .28, .42 }
local TABS = { { "레벨", "icons/q-level" }, { "승급", "icons/q-rank" }, { "스킬", "icons/q-skill" } }
local HOLY_TABS = { TABS[1], { "합치기", "icons/q-rank" }, TABS[3] }      -- 신수는 승급이 없고, 그 자리에서 왕 조각을 합친다
AV.tab = 1
local function row(x, y, w, h, on)
  color(on and K.CARD or K.INK); K.prect(x, y, w, h, 8)
  color(on and K.GOLD or K.LINE); K.pframe(x, y, w, h, 8, 2)
end
local NEAR_C, FAR_C = { .95, .66, .38 }, { .7, .62, .95 }          -- 근거리 살구색 · 원거리 연보라(오행·강약 색과 겹치지 않게)
local BOW_EDGES = { k = { .09, .08, .12 }, w = { .96, .95, .9 }, b = { .55, .34, .18 }, s = { .68, .7, .78 } }
local BOW = { "....kkkk....", "...kbbbbkk..", "....kkkkbbk.", ".......kkbbk", "..k......kbk", ".kwkkkkkkkkk", "kwwssssssssk", ".kwkkkkkkkkk", "..k......kbk", ".......kkbbk", "....kkkkbbk.", "...kbbbbkk.." }
local function check(x, y) color(GREEN); love.graphics.setLineWidth(6); love.graphics.line(x - 12, y, x - 4, y + 9, x + 13, y - 10) end
local function tag(x, y, w, h, c, s, sc)
  dark(); K.prect(x - 4, y - 4, w + 8, h + 8, 10); love.graphics.setColor(c[1], c[2], c[3]); K.prect(x, y, w, h, 8)
  local f = K.tagFont
  K.skin.setFont(f); love.graphics.setColor(sc[1], sc[2], sc[3]); K.skin.printf(s, x, y + floor((h - f:getHeight()) / 2) + 2, w, "center")
end
-- 속성 단추의 말풍선: 마우스를 올린 동안, 또는 누른 뒤 TIP_TIME초(폰). k = 1 거리, 2 음양. 단추 바로 위에 뜬다
local TIP_TIME = 3
function AV.touchTip(k)
  if AV.tip == k and K.time() - AV.tipAt < TIP_TIME then AV.tip = nil else AV.tip, AV.tipAt = k, K.time() end
end
local function tipOn(k, a, x, y, w, h)
  if AV.tipFor ~= a then AV.tip, AV.tipFor = nil, a end      -- 다른 동물로 넘기면 닫는다
  K.button("animalTip", k, x, y, w, h)
  if AV.tip == k and K.time() - AV.tipAt < TIP_TIME then return true end
  local mx, my = K.mouse()
  return mx and mx >= x and mx <= x + w and my >= y + K.skin.dy and my <= y + h + K.skin.dy
end
local function tip(cx, s)                          -- cx = 단추 가운데
  local w = K.tagFont:getWidth(s) + 36
  dark(); K.prect(cx - w / 2 - 4, 458, w + 8, 52, 10); love.graphics.polygon("fill", cx - 14, 508, cx + 14, 508, cx, 524)
  love.graphics.setColor(1, .97, .9); K.prect(cx - w / 2, 462, w, 44, 8); love.graphics.polygon("fill", cx - 9, 506, cx + 9, 506, cx, 517)
  K.skin.setFont(K.tagFont); dark(); K.skin.printf(s, cx - w / 2, 462 + floor((44 - K.tagFont:getHeight()) / 2) + 2, w, "center")
end
local function skyText(yang) return (yang == 1 and "낮에 +" or "밤에 +") .. floor((R.SKY_POWER - 1) * 100 + .5) .. "%" end
-- 드는 것 한 칸: 그림 + 가진 수/드는 수
local SHORT = { 1, .62, .55 }                     -- 모자란 수(짙은 테두리 위)
local function cost(slotName, x, y, w, have, need, draw)
  local ok = have >= need
  color(K.INK); K.prect(x, y, w, 100, 10); color(ok and GREEN or K.LINE); K.pframe(x, y, w, 100, 10, 2)
  draw(x + w / 2, y + 36)
  K.outlined(K.memo(slotName, have * 100000 + need, function() return K.number(have) .. "/" .. K.number(need) end), x, y + 64, w, "center", 24, ok and K.CREAM or SHORT)
end
local costArt, costAlpha
local function drawShard(x, y) love.graphics.setColor(1, 1, 1, costAlpha); Art.center(costArt, x, y, 72) end
local function drawStone(x, y) love.graphics.setColor(1, 1, 1); Art.icon(K.stoneArt(), x, y, 56) end
local function big(id, a, x, y, w, h, on, s)
  local dy = K.button(id, a, x, y, w, h) and 4 or 0
  K.box(x, y + 4 + dy, w, h - 16, on and K.GOLD or K.LINE, 12)
  K.text(s, x, y + h / 2 - 20 + dy, w, "center", 36, on and K.INK or K.DIM)
end

-- 레벨업: 다음 레벨 보상 다섯 줄. 목록은 동물·등급·레벨이 바뀔 때만 새로 만든다
local list, listKey = {}, nil
local function milestones(a, e, t, lv)
  local k, h = a * 1e6 + t * 1e5 + lv, R.holyOf(a)
  if listKey == k then return end
  listKey = k
  for i = 1, 5 do list[i] = nil end
  local at = max(5, min(R.MAX_ALV - 20, floor(lv / 5) * 5))      -- 방금 얻은 것 하나부터
  while #list < 5 and at <= R.MAX_ALV do
    local kind, n, step = R.milestone(t, at)
    if kind == "bonus" then list[#list + 1] = { at, "LV " .. at, G.elementNames[e] .. " 동물 " .. (n == 5 and "부하 공격" or R.LV_BONUS_NAMES[n]) .. " +5%" }
    elseif kind == "cub" then list[#list + 1] = { at, "LV " .. at, "새끼 " .. G.animalNames[a + 1] .. " 공격·체력 +" .. floor(R.CUB_STEP * 100 + .5) .. "%" }
    elseif kind == "open" then list[#list + 1] = { at, "LV " .. at, (h and "스킬: " .. R.HOLY[h].skills[n].name or "스킬 " .. n) .. " 열림" }
    elseif kind == "up" then list[#list + 1] = { at, "LV " .. at, (h and R.HOLY[h].skills[n].name or "스킬 " .. n) .. " 강화 " .. step .. "단" } end
    at = at + 5
  end
end
local function levelTab(g, a, t, e, lv, own)
  milestones(a, e, t, lv)
  for i = 1, #list do
    local m, y = list[i], 720 + (i - 1) * 58
    local on = lv >= m[1]
    row(36, y, 648, 52, on)
    K.text(m[2], 56, y + 9, 130, "left", 24, on and K.GOLD or K.DIM); K.text(m[3], 196, y + 9, 420, "left", 24, on and K.CREAM or K.DIM)
    if on then check(650, y + 26) else K.lock(650, y + 22, .5) end
  end
  if lv >= R.MAX_ALV then K.text("최고 레벨", 36, 1046, 648, "center", 36, K.GOLD); return end
  local h = R.holyOf(a)
  if own and not h then                            -- 십이지는 사냥 경험치로 저절로 오른다(2027-01-03 사용자 결정). 조각은 얻기와 승급에만
    local gate, need = R.rankBlocked(g, a, t), R.expNeed(lv)
    local have, w = min(need, floor(g[R.AXP[t]][a + 1])), gate and 348 or 648
    K.bar(36, 1022, w, 44, have / need, K.GOLD)
    K.outlined(K.memo("avxp", have * 1e7 + need, function() return "경험치 " .. K.number(have) .. " / " .. K.number(need) end), 36, 1031, w, "center", 24, K.CREAM)
    K.text(gate and "승급하면 올라요" or "칸에 넣고 사냥하면 올라요", 36, 1080, w, "center", 24, K.DIM)
    if gate then                                   -- 관문: 승급 탭으로 보낸다
      local dy = K.button("animalTab", 2, 404, 1012, 280, 108) and 4 or 0
      K.box(404, 1016 + dy, 280, 92, K.CARD, 12); K.text("승급 먼저", 404, 1046 + dy, 280, "center", 36, GREEN)
    end
    return
  end
  cost("avcs", 36, 1016, 150, h and g.holy[h] or g[R.SH[t]][a + 1], R.shardNeed(lv), drawShard)
  if h then
    local can = R.canHolyUp(g, h)
    if not can and R.tradeMax(g, h) > 0 then       -- 조각이 모자라고 왕 조각이 있다: 합치기로 보낸다
      local dy = K.button("animalTab", 2, 404, 1012, 280, 108) and 4 or 0
      K.box(404, 1016 + dy, 280, 92, K.CARD, 12); K.text("합치기 먼저", 404, 1046 + dy, 280, "center", 36, GREEN)
      return
    end
    big("holyUp", h, 404, 1012, 280, 108, can, own and "레벨업" or "얻기")
    return
  end
  big("obtain", a, 404, 1012, 280, 108, R.canObtain(g, a, t), "얻기")
end
local function gain(v) return v > 0 and "+" .. K.number(v) or "" end   -- 다음 레벨에 오를 만큼(아직 없으면 비움)
-- 승급은 별로 보여 준다(2027-01-02 사용자 결정): 다섯까지 한 줄, 여섯~열은 두 줄, 열하나부터는 "★ × 숫자". (x, y) = 왼쪽, 세로 가운데
local STAR = {}
for k = 0, 9 do local a, r = k * math.pi / 5 - math.pi / 2, k % 2 == 0 and 1 or .5; STAR[k + 1] = { math.cos(a) * r, math.sin(a) * r } end
local function star(x, y, r)
  for pass = 1, 2 do
    local s = pass == 1 and r + 4 or r
    if pass == 1 then dark() else love.graphics.setColor(1, .8, .2) end
    for k = 1, 10 do local p, q = STAR[k], STAR[k % 10 + 1]; love.graphics.polygon("fill", x, y, x + p[1] * s, y + p[2] * s, x + q[1] * s, y + q[2] * s) end
  end
end
local function times(v) return "× " .. v end
function AV.stars(name, n, x, y, r)
  if n < 1 then return end
  if n > 10 then star(x + r * 1.35, y, r * 1.35); K.outlined(K.memo(name, n, times), x + r * 2.7 + 12, y - 20, 160, "left", 36, K.GOLD); return end
  local gap = r * 2 + 3
  for k = 1, n do star(x + r + (k - 1) % 5 * gap, n > 5 and y + (k > 5 and .5 or -.5) * gap or y, r) end
end
local function rankTab(g, a, t, lv, rank)          -- 지금 관문의 세 번(다 했으면 마지막 관문)
  local first = min(floor(rank / R.RANK_EACH), #R.RANK_STEPS / R.RANK_EACH - 1) * R.RANK_EACH
  for i = 1, R.RANK_EACH do
    local n = first + i
    local s, y, on = R.RANK_STEPS[n], 720 + (i - 1) * 88, rank >= n
    row(36, y, 648, 80, on)
    AV.stars(key("avrn", i), n, 54, y + 40, 12)
    K.text(K.memo(key("avrm", i), n, function(v) return "공격·체력 +" .. floor((R.rankMult(v) - 1) * 100 + .5) .. "%" end), 204, y + 22, 310, "left", 24, on and K.CREAM or K.DIM)
    if on then check(640, y + 40)
    else K.text(K.memo(key("avrl", i), s.level, K.level), 520, y + 22, 144, "right", 24, lv >= s.level and GREEN or K.DIM) end
  end
  local s = R.RANK_STEPS[rank + 1]
  if s then
    cost("avrs", 36, 1016, 150, g[R.SH[t]][a + 1], s.shards, drawShard)
    cost("avrt", 200, 1016, 150, g.stones, s.stones, drawStone)
    big("rankUp", a, 404, 1012, 280, 108, R.canPromote(g, a, t), lv < s.level and K.memo("avrw", s.level, K.level) or "승급")
  else K.text("승급 끝", 36, 1046, 648, "center", 36, K.GOLD) end
end
-- 신수 합치기: 세 동물의 왕 조각 1개씩 → 신수 조각 1개
local function mergeTab(g, h)
  local lg, d, s, ways = love.graphics, R.HOLY[h], g[R.SH[R.HOLY_FROM]], R.tradeMax(g, h)
  for k = 1, 3 do
    local a, x = d.set[k], 36 + (k - 1) * 158
    local have = s[a + 1]
    color(K.INK); K.prect(x, 724, 136, 176, 10); color(have > 0 and GREEN or K.LINE); K.pframe(x, 724, 136, 176, 10, 4)
    lg.setColor(1, 1, 1, have > 0 and 1 or .35); Art.center(Art.get(K.ART[R.HOLY_FROM][a + 1]), x + 68, 784, 84)
    K.text(K.memo(key("avhm", k), a, function(v) return G.animalNames[v + 1] end), x, 836, 136, "center", 24, K.CREAM)
    K.text(K.memo(key("avhn", k), have, function(v) return K.number(v) .. "개" end), x, 866, 136, "center", 24, have > 0 and GREEN or K.RED)
    if k < 3 then color(K.GOLD); K.prect(x + 139, 800, 16, 4, 0); K.prect(x + 145, 794, 4, 16, 0) end
  end
  color(K.GOLD); lg.polygon("fill", 498, 788, 522, 808, 498, 828)
  color(K.INK); K.prect(532, 724, 152, 176, 10); color(ways > 0 and K.GOLD or K.LINE); K.pframe(532, 724, 152, 176, 10, 4)
  lg.setColor(1, 1, 1); Art.center(K.face(11 + h), 608, 784, 84)
  K.text("조각 1개", 532, 836, 152, "center", 24, K.CREAM)
  K.text(K.memo("avho", g.holy[h], function(v) return "지금 " .. K.number(v) end), 532, 866, 152, "center", 24, K.GOLD)
  K.text("왕 조각 1개씩 합쳐 신수 조각 1개", 36, 930, 648, "center", 24, K.DIM)
  big("trade", h, 36, 1012, 312, 108, ways > 0, "합치기")
  big("tradeAll", h, 372, 1012, 312, 108, ways > 0, K.memo("avha", ways, function(v) return "모두 (" .. v .. "번)" end))
end
local function skillTab(t, lv, h, a)
  local moves, kit = R.MOVES[a], R.KIT[t]           -- 십이지: 등급마다 다른 스킬의 이름(style.lua·style2.lua). 설명은 skilltext.lua
  R.skills(t, lv, skill)
  local n = R.SKILL_COUNT[t]
  -- 맨 위 한 줄: 평타가 몇 마리를 얼마나(한 마리가 원칙, 영수 셋만 둘레까지. 2027-01-02 사용자 결정)
  row(36, 714, 648, 42, true)
  K.skin.setFont(K.tagFont)
  local c = K.skin.pen(K.GOLD); love.graphics.setColor(c[1], c[2], c[3]); K.skin.printf("평타", 54, 722, 80, "left")
  c = K.skin.pen(K.CREAM); love.graphics.setColor(c[1], c[2], c[3])
  K.skin.printf(K.memo("avbasic", a * 10 + t, function() return Tell.basic(a, t) end), 150, 722, AV.SKILL_W, "left")
  for k = 1, n do                                   -- 스킬이 없는 자리는 그냥 빈칸(2027-01-02 사용자 결정)
    local y, st = 762 + (k - 1) * 121, skill[k]
    local move = moves and moves[kit[k]]
    local on = st >= 0
    row(36, y, 648, 116, on)
    color(on and GRADE_COLOR[t] or K.LINE); K.prect(50, y + 16, 84, 84, 8); color(K.PANEL); K.prect(54, y + 20, 76, 76, 6)
    love.graphics.setColor(1, 1, 1); Art.icon(Art.get("icons/q-skill"), 92, y + 58, 64, on and 1 or .3)
    -- 윗줄: 이름 · 강화 점(아직이면 열리는 레벨), 아래 세 줄까지: 앞의 적 몇 마리에게 공격력의 몇 %를 어떻게(2027-01-02 사용자 결정)
    K.text(h and R.HOLY[h].skills[k].name or move[1], 150, y + 4, 300, "left", 36, on and K.CREAM or K.DIM)
    K.skin.setFont(K.tagFont)
    local cool = K.memo(key("avsc", k), a * 10 + t, function() return Tell.cool(a, t, k) or "" end)      -- 쿨타임(2027-01-02 사용자 요청): 이름 바로 뒤
    local cc = K.skin.pen(on and FIVE[5] or K.DIM); love.graphics.setColor(cc[1], cc[2], cc[3])
    K.skin.printf(cool, 380, y + 8, 170, "right")
    if on then for p = 1, R.SKILL_MAX do color(p <= st and K.GOLD or K.LINE); K.prect(562 + (p - 1) * 22, y + 11, 16, 16, 0) end
    else
      local c = K.skin.pen(K.DIM); love.graphics.setColor(c[1], c[2], c[3])
      K.skin.printf(K.memo(key("avso", k), R.SKILL_OPEN[k], function(v) return "LV " .. v .. " 열림" end), 522, y + 8, 150, "right")
    end
    local c = K.skin.pen(on and K.CREAM or K.DIM); love.graphics.setColor(c[1], c[2], c[3])
    K.skin.printf(K.memo(key("avst", k), a * 1e4 + t * 1e3 + k * 10 + max(0, st), function() return Tell.text(a, t, k, st) end), 150, y + 38, AV.SKILL_W, "left")
  end
end
AV.SKILL_W, AV.SKILL_LINES = 528, 3                 -- 설명 칸의 너비와 들어가는 줄 수(main.lua의 --shot이 잰다)

-- 걸어 다니는 그림(2027-01-02 사용자 결정): 전장의 캐릭터 그림 그대로 좌우로 계속 걷는다. 한 칸 = 화면 2px(새끼·성체)·1.5px(왕·영수). 등급이 높을수록 크다
local CELLS, FLOOR, LEFT, RIGHT, WALK = { 2, 2, 1.5, 1.5 }, 460, 128, 592, 80      -- 바닥 높이, 걷는 곳의 양 끝, 걷는 빠르기(초당 px)
local walk = {}                                    -- of: 지금 걷는 동물, at: 걷기 시작한 때
local function walker(a, t, own)
  local lg, now = love.graphics, K.time()
  if walk.of ~= a * 10 + t then walk.of, walk.at = a * 10 + t, now end
  local art = K.hero(t, a + 1)
  local cell = CELLS[t] or max(2, floor(250 / max(art.w, art.h)))
  local act = K.motion.walking(t, a + 1, now)
  local half = art.w * cell / 2
  local span = max(20, RIGHT - LEFT - half * 2)      -- 왼쪽 끝에서 오른쪽 끝까지. 가운데에서 왼쪽으로 걷기 시작한다
  local p = ((now - walk.at) * WALK + span * 1.5) % (span * 2)
  local right = p < span
  local x, y = LEFT + half + (right and p or span * 2 - p), FLOOR
  if span == 20 then x = x - 10 + (LEFT + RIGHT) / 2 - LEFT - half end
  dark(.16); lg.ellipse("fill", x, FLOOR - 2, half * .85, 16)
  if own then lg.setColor(1, 1, 1) else lg.setColor(.3, .24, .2, .6) end      -- 아직 없으면 그림자
  x = floor(x / cell + .5) * cell
  if act then lg.draw(act.img, act.quad, x, y, 0, right and -cell or cell, cell, act.cx, act.foot)
  else lg.draw(art.img, x, y - floor(math.abs(math.sin(now * 6)) * 5) * cell, math.sin(now * 6) * .04, right and -cell or cell, cell, art.cx, art.foot) end      -- 신수: 전장처럼 통통 튀며
  if a == 3 and t == 4 then K.bugs.near(art, x, y, right, now, cell) end
end

local function shift(v)                            -- 이 뒤로 그리는 것과 단추 자리를 함께 옮긴다(처음 자리 기준)
  love.graphics.translate(0, v - K.skin.dy); K.skin.dy = v
end
function AV.draw(g, a)
  local lg = love.graphics
  local i, t, h = a + 1, K.grade(), R.holyOf(a)      -- h: 신수면 R.HOLY 번호
  local e = R.element(a) + 1
  local el = FIVE[e]
  local lv, rank = R.levelOf(g, a, t), R.rankOf(g, a, t)
  local own = lv > 0
  costArt, costAlpha = Art.get(K.ART[t][i]), 1
  K.veil()
  K.button("panel", nil, 12, 40, 696, 1180)
  K.panel(12, 40, 696, 1180)
  -- 그림 자리: 오행 색을 옅게 깐 배경과 바닥
  color(el, .2); K.prect(24, 52, 672, 572, 10); color(el, .18); K.prect(24, 452, 672, 172, 0)
  shift(28)                                        -- 창을 조금 작게(2027-01-01 사용자 요청): 위쪽은 내리고 아래쪽은 올린다
  -- 등급 고르기
  AV.bow = AV.bow or Art.glyph(BOW, BOW_EDGES)
  for k = h and 9 or 1, 4 do                       -- 신수는 등급이 없다
    local tx, on = 34 + (k - 1) * 144, t == k
    local dy = K.button("grade", k, tx, 28, 136, 72) and 4 or 0
    K.box(tx, 34 + dy, 136, 56, on and GRADE_COLOR[k] or K.LINE, 10)
    K.text(R.TIER_NAMES[k], tx, 46 + dy, 136, "center", 36, on and K.INK or K.CREAM)
    if R.isFar(a, k) then lg.setColor(1, 1, 1); Art.center(AV.bow, tx + 18, 62 + dy, 24, true) end      -- 활 = 이 단계는 원거리
    if R.canObtain(g, a, k) or R.canPromote(g, a, k) then AV.arrow(tx + 124, 38 + dy, 10)
    elseif g[R.LV[k]][i] < 1 then lg.setColor(1, .97, .9, .55); K.prect(tx, 34 + dy, 136, 56, 10) end      -- 아직 없는 등급은 흐리게
  end
  K.close("animal")
  walker(a, t, own)
  -- 이름 크게, 그 오른쪽에 승급 별, 아래에 등급 작게(2027-01-02 사용자 결정)
  local name = h and R.HOLY[h].name or G.animalNames[i]
  local nx = h and 40 or 126                       -- 왼쪽 위 한자는 명식판의 칸과 붓글씨 그대로(2027-01-02 사용자 요청)
  if not h then K.stamp(a, 42, 108, 70) end
  K.outlined(name, nx, 112, 460, "left", 72, K.CREAM)
  AV.stars("avrk", rank, nx + K.width(72, name) + 14, 150, 13)
  K.outlined(h and (R.HOLY[h].season and "계절 신수" or "신수") or R.TIER_NAMES[t], 40, 190, 260, "left", 36, GRADE_COLOR[t])
  if h then costArt = K.face(a) end                 -- 조각 칸에는 작은 그림
  -- 앞·뒤 동물
  for way = -1, 1, 2 do
    local x = way < 0 and 28 or 612
    local dy = K.button("animalTurn", way, x, 280, 80, 104) and 4 or 0
    local cx = x + 40
    dark(); lg.polygon("fill", cx + way * 28, 332 + dy, cx - way * 20, 292 + dy, cx - way * 20, 372 + dy)
    color(K.GOLD); lg.polygon("fill", cx + way * 20, 332 + dy, cx - way * 14, 303 + dy, cx - way * 14, 361 + dy)
  end
  -- 칸에 넣기
  big("summon", a, 508, 112, 172, 84, own, "배치")
  for k = 1, R.TEAM do
    if g.team[k] == a and R.slotGrade(g, k) == t then K.outlined(k == 1 and "대장" or "부하", 508, 200, 172, "center", 24, GREEN); break end
  end
  shift(-24)
  -- 속성 둘: 음양 · 오행
  local yang = G.isYang(a)
  local far = R.isFar(a, t)
  -- 거리 · 음양 · 오행: 같은 크기 단추 셋(2027-01-02 사용자 결정: 거리 앞의 그림은 없애고 음양에도 한자를). 단추 셋만 가운데에(2027-01-01 사용자 결정). 설명은 마우스를 올리거나 누르면 위에 말풍선으로: 거리 → 사거리, 음양 → 낮/밤에 +10%
  tag(188, 532, 104, 40, far and FAR_C or NEAR_C, far and "원거리" or "근거리", K.INK)
  if h then tag(308, 532, 104, 40, R.HOLY[h].season and GREEN or K.RED, R.HOLY[h].season and "도움" or "공격", K.INK)
  else tag(308, 532, 104, 40, yang and YANG or YIN, yang and "양 陽" or "음 陰", yang and K.INK or K.CREAM) end
  tag(428, 532, 104, 40, el, K.memo("avel", e, function(v) return G.elementNames[v] .. " " .. G.elementHanja[v] end), K.INK)
  local show = tipOn(1, a, 180, 516, 120, 72) and 1 or tipOn(2, a, 300, 516, 120, 72) and 2
  if show == 1 then tip(240, far and "사거리 " .. R.farReach(a) or "사거리 " .. R.REACH)
  elseif show and h then tip(360, R.HOLY[h].season and K.memo("avaura", R.HOLY_AURA, function(v) return "늘 팀 공격 +" .. floor(v * 100 + .5) .. "%" end) or "공격 ×" .. R.HOLY[h].atk)
  elseif show then tip(360, K.memo("avsky", yang and 1 or 0, skyText)) end
  -- 전투력 · 레벨 · 공격 · 체력(다음 레벨에 오를 만큼 초록)
  local atk, hp, power = R.animalPower(g, a, t, max(1, lv), rank)
  local atk2, hp2 = R.animalPower(g, a, t, lv + (own and lv < R.MAX_ALV and 1 or 0), rank)
  lg.setColor(1, 1, 1); Art.icon(Art.get("icons/q-power"), 204, 618, 60)
  K.outlined(K.memo("avpw", floor(power), function(v) return "전투력 " .. K.number(v) end), 246, 594, 420, "left", 48, own and K.GOLD or K.DIM)
  K.text(K.memo("avlv", lv, K.level), 36, 668, 130, "left", 36, K.CREAM)
  lg.setColor(1, 1, 1); Art.icon(Art.get("icons/q-attack"), 188, 684, 40); Art.icon(Art.get("icons/q-life"), 448, 684, 40)
  K.text(K.memo("avat", floor(atk), K.number), 216, 668, 110, "left", 24, K.CREAM); K.text(K.memo("avat2", floor(atk2) - floor(atk), gain), 316, 668, 110, "left", 24, GREEN)
  K.text(K.memo("avhp", floor(hp), K.number), 476, 668, 110, "left", 24, K.CREAM); K.text(K.memo("avhp2", floor(hp2) - floor(hp), gain), 576, 668, 110, "left", 24, GREEN)
  if AV.tab == 1 then levelTab(g, a, t, e, lv, own) elseif AV.tab == 3 then skillTab(t, lv, h, a) elseif h then mergeTab(g, h) else rankTab(g, a, t, lv, rank) end
  for k = 1, 3 do
    local x, on = 36 + (k - 1) * 220, AV.tab == k
    local dy = K.button("animalTab", k, x, 1126, 208, 104) and 4 or 0
    K.box(x, 1130 + dy, 208, 92, on and K.GOLD or K.CARD, 12)
    lg.setColor(1, 1, 1); Art.icon(Art.get((h and HOLY_TABS or TABS)[k][2]), x + 104, 1162 + dy, 52)
    K.text((h and HOLY_TABS or TABS)[k][1], x, 1188 + dy, 208, "center", 24, on and K.INK or K.CREAM)
    if h and (k == 1 and R.canHolyUp(g, h) or k == 2 and R.tradeMax(g, h) > 0) or not h and (k == 1 and R.canObtain(g, a, t) or k == 2 and R.canPromote(g, a, t)) then AV.arrow(x + 190, 1142 + dy, 12) end
  end
  shift(0)
end

-- ── 배치 창(2026-12-31): 칸마다 팀 전투력이 얼마나 바뀌는지 ▲▼로 보여 주고, 칸을 누르면 거기 놓는다 ──
local diff, diffKey, diffAt = {}, nil, 0
local function delta(v) return (v >= 0 and "+" or "-") .. K.number(math.abs(v)) end
local function tri(x, y, up, c)
  local s = up and -1 or 1
  color(c); love.graphics.polygon("fill", x - 11, y - s * 8, x + 11, y - s * 8, x, y + s * 9)
end
local PLACE = {}                                   -- 칸 자리: 대장 크게 가운데 위, 부하 다섯 아래
for k = 1, R.TEAM do PLACE[k] = k == 1 and { 276, 432, 168 } or { 40 + (k - 2) * 132, 744, 112 } end
function AV.resetPlace() diffKey = nil end
function AV.drawPlace(g, a)
  local lg, t = love.graphics, K.grade()
  if diffKey ~= a * 10 + t or K.time() - diffAt > .5 then
    diffKey, diffAt = a * 10 + t, K.time()
    R.previewTeam(g, a, t, diff)
  end
  local best
  for k = 1, R.TEAM do if diff[k] and diff[k] > .5 and (not best or diff[k] > diff[best]) then best = k end end
  K.button("placeClose", nil, 0, 0, W, 1280)
  dark(.55); lg.rectangle("fill", 0, 0, W, 1280)
  K.button("panel", nil, 20, 270, 680, 720)
  K.panel(20, 270, 680, 720)
  lg.setColor(1, 1, 1); Art.center(K.face(a, t), 90, 332, 90)
  K.text("어디에 놓을까요?", 140, 306, 520, "left", 48, K.GOLD)
  K.text("대장: 공격·체력 100%", 40, 392, 640, "center", 24, K.CREAM)
  K.text(K.memo("avshare", R.PAL_SHARE, function(v) return "부하: 공격·체력 " .. floor(v * 100 + .5) .. "%씩 함께" end), 40, 704, 640, "center", 24, K.CREAM)
  for k = 1, R.TEAM do
    local q = PLACE[k]
    local x, y, s = q[1], q[2], q[3]
    local open, o = k <= R.teamOpen(g), g.team[k]
    if open then K.button("summonAt", k, x - 6, y - 8, s + 12, s + 74) end
    color(open and K.CARD or K.INK); K.prect(x, y, s, s, 10)
    color(best == k and GREEN or k == 1 and K.GOLD or K.LINE); K.pframe(x - 2, y - 2, s + 4, s + 4, 12, best == k and 6 or 4)
    if k == 1 then K.crown(x + 32, y + 24, 54) end
    if not open then
      K.lock(x + s / 2, y + s * .3, .5); K.text(K.memo(key("avpl", k), R.TEAM_OPEN[k], K.level), x, y + s - 40, s, "center", 24, K.DIM)
    elseif o >= 0 then
      lg.setColor(1, 1, 1); Art.center(K.face(o, max(1, R.slotGrade(g, k))), x + s / 2, y + s / 2, s * .8)
    else K.text("빈 칸", x, y + s / 2 - 16, s, "center", 24, K.DIM) end
    local d = diff[k]
    if open and d then
      if o == a and R.slotGrade(g, k) == t then K.outlined("지금", x - 20, y + s + 14, s + 40, "center", 24, K.CREAM)
      else
        local c = d >= .5 and GREEN or d <= -.5 and K.RED or K.DIM
        if math.abs(d) >= .5 then tri(x + s / 2, y + s + 14, d > 0, c) end
        K.outlined(K.memo(key("avpd", k), floor(d + .5), delta), x - 20, y + s + 26, s + 40, "center", 24, c)
      end
    end
  end
  K.text("숫자 = 팀 전투력 변화", 40, 920, 640, "center", 24, K.DIM)
end

return AV
