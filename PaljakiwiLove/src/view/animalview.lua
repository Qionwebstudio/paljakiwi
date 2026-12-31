-- 동물 창(2026-12-30): 십이지 창에서 동물을 누르면 열린다. 등급 고르기 · 큰 그림 · 속성(음양·오행) · 레벨업·승급·스킬 탭 · 칸에 넣기.
-- 프로필 창도 여기 스킬 줄·보너스 줄을 빌려 쓴다. 규칙은 rules.lua, 여기서는 그리기만 한다.
-- 단추 id(main.lua가 받는다): grade(등급 고르기) · upgrade(arg 동물: 고른 등급 레벨 올리기) · summon(arg 동물: 고른 칸에 고른 등급으로) · animal(닫기)
--   animalTurn(arg ±1: 앞·뒤 동물) · animalTab(1 레벨업 · 2 승급 · 3 스킬) · rankUp(arg 동물: 고른 등급 승급)
local G = require("src.saju.ganji")
local R = require("src.game.rules")
local Art = require("src.view.art")
local floor, max, min = math.floor, math.max, math.min
local AV = {}
local K                                          -- view.lua가 넘겨준 그리기 도구·색
local W = 720
local GRADE_COLOR = { { .93, .89, .77 }, { .71, .92, .33 }, { .25, .55, 1 }, { .70, .35, 1 } }   -- 새끼·성체·왕·영수(명식판 딱지와 같은 색)
local GREEN = { .42, .86, .38 }
local skill = {}                                 -- R.skills 결과를 담아 두는 표(매 프레임 새로 만들지 않는다)
AV.GRADE_COLOR, AV.GREEN = GRADE_COLOR, GREEN

function AV.init(kit) K = kit end

local function key(name, a) return name .. a end   -- memo 자리 이름
local function color(c, a) love.graphics.setColor(c[1], c[2], c[3], a or 1) end

-- 초록 위쪽 화살표(레벨을 올릴 수 있음). x, y = 가운데, s = 반 너비
function AV.arrow(x, y, s)
  local lg = love.graphics
  for pass = 1, 2 do
    local e = pass == 1 and 3 or 0
    if pass == 1 then color(K.INK) else color(GREEN) end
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
local TABS = { { "레벨업", "icons/q-level" }, { "승급", "icons/q-rank" }, { "스킬", "icons/q-skill" } }
AV.tab = 1
local function row(x, y, w, h, on)
  color(on and K.CARD or K.INK); K.prect(x, y, w, h, 8)
  color(on and K.GOLD or K.LINE); K.pframe(x, y, w, h, 8, 2)
end
local function check(x, y) color(GREEN); love.graphics.setLineWidth(6); love.graphics.line(x - 12, y, x - 4, y + 9, x + 13, y - 10) end
local function tag(x, y, w, c, s, sc)
  color(K.INK); K.prect(x - 4, y - 4, w + 8, 56, 10); color(c); K.prect(x, y, w, 48, 8)
  K.text(s, x, y + 8, w, "center", 24, sc)
end
-- 드는 것 한 칸: 그림 + 가진 수/드는 수
local function cost(slotName, x, y, w, have, need, draw)
  local ok = have >= need
  color(K.INK); K.prect(x, y, w, 100, 10); color(ok and GREEN or K.LINE); K.pframe(x, y, w, 100, 10, 2)
  draw(x + w / 2, y + 36)
  K.outlined(K.memo(slotName, have * 100000 + need, function() return K.number(have) .. "/" .. K.number(need) end), x, y + 64, w, "center", 24, ok and K.CREAM or K.RED)
end
local costArt, costAlpha
local function drawShard(x, y) love.graphics.setColor(1, 1, 1, costAlpha); Art.center(costArt, x, y, 72) end
local function drawStone(x, y) love.graphics.setColor(1, 1, 1); Art.icon(K.stoneArt(), x, y, 56, 1, 2) end
local function big(id, a, x, y, w, h, on, s)
  local dy = K.button(id, a, x, y, w, h) and 4 or 0
  K.box(x, y + 4 + dy, w, h - 16, on and K.GOLD or K.LINE, 12)
  K.text(s, x, y + h / 2 - 20 + dy, w, "center", 36, on and K.INK or K.DIM)
end

-- 레벨업: 다음 레벨 보상 다섯 줄. 목록은 동물·등급·레벨이 바뀔 때만 새로 만든다
local list, listKey = {}, nil
local function milestones(e, t, lv)
  local k = e * 1e6 + t * 1e5 + lv
  if listKey == k then return end
  listKey = k
  for i = 1, 5 do list[i] = nil end
  local at = max(5, min(R.MAX_ALV - 20, floor(lv / 5) * 5))      -- 방금 얻은 것 하나부터
  while #list < 5 and at <= R.MAX_ALV do
    local kind, n, step = R.milestone(t, at)
    if kind == "bonus" then list[#list + 1] = { at, "LV " .. at, G.elementNames[e] .. " 동물 " .. R.LV_BONUS_NAMES[n] .. " +5%" }
    elseif kind == "open" then list[#list + 1] = { at, "LV " .. at, "스킬 " .. n .. " 열림" }
    elseif kind == "up" then list[#list + 1] = { at, "LV " .. at, "스킬 " .. n .. " 강화 " .. step .. "단" } end
    at = at + 5
  end
end
local function levelTab(g, a, t, e, lv, own)
  milestones(e, t, lv)
  for i = 1, #list do
    local m, y = list[i], 720 + (i - 1) * 58
    local on = lv >= m[1]
    row(36, y, 648, 52, on)
    K.text(m[2], 56, y + 9, 130, "left", 24, on and K.GOLD or K.DIM); K.text(m[3], 196, y + 9, 420, "left", 24, on and K.CREAM or K.DIM)
    if on then check(650, y + 26) else K.lock(650, y + 22, .5) end
  end
  if lv >= R.MAX_ALV then K.text("최고 레벨", 36, 1046, 648, "center", 36, K.GOLD); return end
  cost("avcs", 36, 1016, 150, g[R.SH[t]][a + 1], R.shardNeed(lv), drawShard)
  if R.rankBlocked(g, a, t) then                  -- 관문: 승급 탭으로 보낸다
    local dy = K.button("animalTab", 2, 404, 1012, 280, 108) and 4 or 0
    K.box(404, 1016 + dy, 280, 92, K.CARD, 12); K.text("승급 먼저", 404, 1046 + dy, 280, "center", 36, GREEN)
    return
  end
  local can = R.canUpgrade(g, a, t)
  big("upgrade", a, 404, 1012, 280, 108, can, own and "레벨업" or "얻기")
end
local function gain(v) return v > 0 and "+" .. K.number(v) or "" end   -- 다음 레벨에 오를 만큼(아직 없으면 비움)
local function rankName(v) return "승급 " .. v end
local function rankTab(g, a, t, lv, rank)          -- 지금 관문의 세 번(다 했으면 마지막 관문)
  local first = min(floor(rank / R.RANK_EACH), #R.RANK_STEPS / R.RANK_EACH - 1) * R.RANK_EACH
  for i = 1, R.RANK_EACH do
    local n = first + i
    local s, y, on = R.RANK_STEPS[n], 720 + (i - 1) * 88, rank >= n
    row(36, y, 648, 80, on)
    K.text(K.memo(key("avrn", i), n, rankName), 56, y + 22, 140, "left", 36, on and K.GOLD or K.DIM)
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
local function skillTab(t, lv)
  R.skills(t, lv, skill)
  local n = R.SKILL_COUNT[t]
  for k = 1, 3 do
    local y, st = 720 + (k - 1) * 122, k <= n and skill[k] or -1
    local on = st >= 0
    row(36, y, 648, 112, on)
    color(on and GRADE_COLOR[t] or K.LINE); K.prect(50, y + 14, 84, 84, 8); color(K.PANEL); K.prect(54, y + 18, 76, 76, 6)
    love.graphics.setColor(1, 1, 1); Art.icon(Art.get("icons/q-skill"), 92, y + 56, 64, on and 1 or .3, 2)
    K.text(K.memo(key("avsn", k), k, function(v) return "스킬 " .. v end), 154, y + 16, 200, "left", 36, on and K.CREAM or K.DIM)
    if k > n then K.text("이 등급에는 없음", 154, y + 62, 400, "left", 24, K.DIM)
    elseif not on then
      K.text(K.memo(key("avso", k), R.SKILL_OPEN[k], function(v) return "LV " .. v .. " 열림" end), 154, y + 62, 300, "left", 24, K.DIM); K.lock(650, y + 50, .5)
    else
      K.text("효과 준비 중", 154, y + 62, 300, "left", 24, K.DIM)
      for p = 1, R.SKILL_MAX do color(p <= st and K.GOLD or K.LINE); K.prect(544 + (p - 1) * 24, y + 48, 16, 16, 0) end
    end
  end
end

function AV.draw(g, a)
  local lg = love.graphics
  local i, t = a + 1, K.grade()
  local e = G.branchElement(a) + 1
  local el = FIVE[e]
  local lv, rank = g[R.LV[t]][i], g[R.RANK[t]][i]
  local own = lv > 0
  costArt, costAlpha = Art.get(K.ART[t][i]), 1
  K.veil()
  K.button("panel", nil, 12, 12, 696, 1256)
  K.panel(12, 12, 696, 1256, .98); color(K.EDGE); K.pframe(18, 18, 684, 1244, 10, 2)
  -- 그림 자리: 오행 색을 옅게 깐 배경과 바닥
  color(el, .2); K.prect(24, 24, 672, 624, 10); color(el, .22); K.prect(24, 440, 672, 208, 0)
  color(K.INK, .45); lg.ellipse("fill", 360, 500, 170, 26)
  -- 등급 고르기
  for k = 1, 4 do
    local tx, on = 34 + (k - 1) * 144, t == k
    local dy = K.button("grade", k, tx, 28, 136, 72) and 4 or 0
    K.box(tx, 34 + dy, 136, 56, on and GRADE_COLOR[k] or K.LINE, 10)
    K.text(R.TIER_NAMES[k], tx, 46 + dy, 136, "center", 36, on and K.INK or K.CREAM)
    if R.canUpgrade(g, a, k) or R.canPromote(g, a, k) then AV.arrow(tx + 124, 38 + dy, 10)
    elseif g[R.LV[k]][i] < 1 then color(K.INK, .45); K.prect(tx, 34 + dy, 136, 56, 10) end      -- 아직 없는 등급은 어둡게
  end
  K.close("animal")
  -- 이름
  K.outlined(R.TIER_NAMES[t], 40, 112, 220, "left", 72, GRADE_COLOR[t])
  K.outlined(K.memo("avname", a, function() return G.branches[i] .. " " .. G.animalNames[i] end), 40, 184, 260, "left", 36, K.CREAM)
  if rank > 0 then K.outlined(K.memo("avrk", rank, rankName), 40, 226, 200, "left", 36, K.GOLD) end
  -- 큰 그림: 없으면 그림자
  if own then lg.setColor(1, 1, 1) else lg.setColor(.05, .05, .1, .85) end
  Art.center(costArt, 360, 336, 330)
  -- 앞·뒤 동물
  for way = -1, 1, 2 do
    local x = way < 0 and 28 or 612
    local dy = K.button("animalTurn", way, x, 280, 80, 104) and 4 or 0
    local cx = x + 40
    color(K.INK); lg.polygon("fill", cx + way * 28, 332 + dy, cx - way * 20, 292 + dy, cx - way * 20, 372 + dy)
    color(K.GOLD); lg.polygon("fill", cx + way * 20, 332 + dy, cx - way * 14, 303 + dy, cx - way * 14, 361 + dy)
  end
  -- 칸에 넣기
  local slot = K.slot()
  local placed = slot and g.team[slot] == a and R.slotGrade(g, slot) == t
  local okSlot = own and slot and slot <= R.teamOpen(g) and not placed
  if placed then K.outlined("소환 중", 500, 128, 180, "center", 36, GREEN)
  else big("summon", a, 508, 112, 172, 84, okSlot, slot == 1 and "내 동물로" or "소환") end
  -- 속성 둘: 음양 · 오행
  local yang = G.isYang(a)
  tag(222, 536, 130, yang and YANG or YIN, yang and "양 陽" or "음 陰", yang and K.INK or K.CREAM)
  tag(368, 536, 130, el, K.memo("avel", e, function(v) return G.elementNames[v] .. " " .. G.elementHanja[v] end), K.INK)
  -- 전투력 · 레벨 · 공격 · 체력(다음 레벨에 오를 만큼 초록)
  local atk, hp, power = R.animalPower(g, a, t, max(1, lv), rank)
  local atk2, hp2 = R.animalPower(g, a, t, lv + (own and lv < R.MAX_ALV and 1 or 0), rank)
  lg.setColor(1, 1, 1); Art.icon(Art.get("icons/q-power"), 204, 618, 60, 1, 2)
  K.outlined(K.memo("avpw", floor(power), function(v) return "전투력 " .. K.number(v) end), 246, 594, 420, "left", 48, own and K.GOLD or K.DIM)
  K.text(K.memo("avlv", lv, K.level), 36, 668, 130, "left", 36, K.CREAM)
  lg.setColor(1, 1, 1); Art.icon(Art.get("icons/q-attack"), 188, 684, 40, 1, 2); Art.icon(Art.get("icons/q-life"), 448, 684, 40, 1, 2)
  K.text(K.memo("avat", floor(atk), K.number), 216, 668, 110, "left", 24, K.CREAM); K.text(K.memo("avat2", floor(atk2) - floor(atk), gain), 316, 668, 110, "left", 24, GREEN)
  K.text(K.memo("avhp", floor(hp), K.number), 476, 668, 110, "left", 24, K.CREAM); K.text(K.memo("avhp2", floor(hp2) - floor(hp), gain), 576, 668, 110, "left", 24, GREEN)
  if AV.tab == 1 then levelTab(g, a, t, e, lv, own) elseif AV.tab == 2 then rankTab(g, a, t, lv, rank) else skillTab(t, lv) end
  for k = 1, 3 do
    local x, on = 36 + (k - 1) * 220, AV.tab == k
    local dy = K.button("animalTab", k, x, 1126, 208, 126) and 4 or 0
    K.box(x, 1130 + dy, 208, 116, on and K.GOLD or K.CARD, 12)
    lg.setColor(1, 1, 1); Art.icon(Art.get(TABS[k][2]), x + 104, 1172 + dy, 64, 1, 2)
    K.text(TABS[k][1], x, 1208 + dy, 208, "center", 24, on and K.INK or K.CREAM)
    if k == 1 and R.canUpgrade(g, a, t) or k == 2 and R.canPromote(g, a, t) then AV.arrow(x + 190, 1142 + dy, 12) end
  end
end

return AV
