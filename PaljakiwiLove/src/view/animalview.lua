-- 동물 창(2026-12-30): 십이지 창에서 동물을 누르면 열린다. 등급 고르기 · 레벨 올리기 · 스킬 · 레벨 보너스 · 칸에 넣기.
-- 프로필 창도 여기 스킬 줄·보너스 줄을 빌려 쓴다. 규칙은 rules.lua, 여기서는 그리기만 한다.
-- 단추 id(main.lua가 받는다): grade(등급 고르기) · upgrade(arg 동물: 고른 등급 레벨 올리기) · summon(arg 동물: 고른 칸에 고른 등급으로) · animal(닫기)
local G = require("src.saju.ganji")
local R = require("src.game.rules")
local Art = require("src.view.art")
local floor = math.floor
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

-- ── 동물 창 ──
function AV.draw(g, a)
  local lg = love.graphics
  local i, t = a + 1, K.grade()
  local e = G.branchElement(a) + 1
  local el = K.ELEMENT[e]
  local lv, n = g[R.LV[t]][i], g[R.SH[t]][i]
  local need, own = R.shardNeed(lv), lv > 0
  K.veil()
  local x, y, w, h = 28, 96, 664, 1100
  K.button("panel", nil, x, y, w, h)
  K.panel(x, y, w, h, .98)
  color(K.EDGE); K.pframe(x + 6, y + 6, w - 12, h - 12, 10, 2)
  -- 이름표: 지지 한자 + 동물 이름
  color(K.INK); K.prect(210, 68, 300, 60, 10); color(K.EDGE); K.pframe(210, 68, 300, 60, 10, 4)
  K.outlined(G.branches[i] .. " " .. G.animalNames[i], 210, 72, 300, "center", 48, el)
  -- 등급 고르기
  for k = 1, 4 do
    local tx, on = 52 + (k - 1) * 156, t == k
    local dy = K.button("grade", k, tx, 150, 148, 70) and 4 or 0
    K.box(tx, 154 + dy, 148, 56, on and GRADE_COLOR[k] or K.LINE, 10)
    K.text(R.TIER_NAMES[k], tx, 166 + dy, 148, "center", 36, on and K.INK or K.CREAM)
    if g[R.LV[k]][i] > 0 or R.canUpgrade(g, a, k) then
      if R.canUpgrade(g, a, k) then AV.arrow(tx + 136, 158 + dy, 10) end
    else color(K.INK, .45); K.prect(tx, 154 + dy, 148, 56, 10) end      -- 아직 없는 등급은 어둡게
  end
  -- 초상화: 등급 색 테두리, 없으면 그림자
  local px, py, ps = 200, 236, 320
  color(K.INK); K.prect(px, py + 6, ps, ps, 14)
  color(own and GRADE_COLOR[t] or K.LINE); K.prect(px, py, ps, ps, 14)
  color(K.PANEL, own and .7 or .85); K.prect(px + 8, py + 8, ps - 16, ps - 16, 10)
  if own then lg.setColor(1, 1, 1) else lg.setColor(.05, .05, .1, .85) end
  Art.center(Art.get(K.ART[t][i]), px + ps / 2, py + ps / 2 + 4, ps * .8)
  K.box(px + 12, py + 14, 56, 56, el, 8); K.text(G.elementHanja[e], px + 12, py + 20, 56, "center", 36, K.INK)
  if own then K.outlined(K.memo("avlv", lv, K.level), px, py + ps - 52, ps - 16, "right", 48, K.CREAM) end
  -- 능력 배율(같은 레벨이면 높은 등급이 세다)
  K.text("힘", 72, 584, 120, "left", 24, K.DIM)
  K.text(K.memo("avmul", floor(R.gradeMult(t, math.max(1, lv)) * 100 + .5), function(v) return ("×%d.%02d"):format(floor(v / 100), v % 100) end), 72, 610, 200, "left", 36, own and K.CREAM or K.DIM)
  K.text("성장", 72, 664, 120, "left", 24, K.DIM)
  K.text(K.memo("avgrow", t, function(v) return "+" .. floor(R.GRADE_GROW[v] * 100 + .5) .. "%/LV" end), 72, 690, 200, "left", 36, K.CREAM)
  -- 조각 + 올리기 단추
  color(K.LINE); K.prect(258, 594, 380, 40, 8); K.bar(260, 596, 376, 36, n / need, K.GOLD)
  K.outlined(K.memo("avsh", n * 100000 + need, function(v) return K.number(floor(v / 100000)) .. "/" .. K.number(v % 100000) end), 260, 598, 376, "center", 24, K.CREAM)
  local can = R.canUpgrade(g, a, t)
  local dy = K.button("upgrade", a, 258, 644, 380, 92) and 4 or 0
  K.box(258, 648 + dy, 380, 76, can and GREEN or K.LINE, 12)
  if can then AV.arrow(310, 696 + dy, 16) end
  K.text(own and "레벨 업" or "얻기", 258, 666 + dy, 380, "center", 36, can and K.INK or K.DIM)
  -- 스킬
  K.text("스킬", 52, 752, 616, "left", 24, K.GOLD)
  if R.SKILL_COUNT[t] == 0 then K.text("새끼는 스킬 없음", 52, 752, 616, "right", 24, K.DIM) end
  AV.skillRow(g, t, lv, 52, 786, 616)
  -- 레벨 보너스(그 오행 동물 전부)
  K.text("레벨 보너스", 52, 888, 300, "left", 24, K.GOLD)
  K.box(560, 884, 108, 36, el, 8); K.text(G.elementHanja[e] .. " 전부", 560, 886, 108, "center", 24, K.INK)
  AV.bonusRow(math.max(0, lv), 52, 928, 616)
  -- 칸에 넣기 · 닫기
  local slot = K.slot()
  local placed = slot and g.team[slot] == a and R.slotGrade(g, slot) == t
  local okSlot = own and slot and slot <= R.teamOpen(g) and not placed
  dy = K.button("summon", a, 52, 1060, 300, 100) and 4 or 0
  K.box(52, 1064 + dy, 300, 84, okSlot and K.GOLD or K.LINE, 12)
  K.text(placed and "소환 중" or slot == 1 and "내 동물로" or "소환", 52, 1088 + dy, 300, "center", 36, okSlot and K.INK or K.DIM)
  dy = K.button("animal", nil, 368, 1060, 300, 100) and 4 or 0
  K.box(368, 1064 + dy, 300, 84, K.CARD, 12); K.text("닫기", 368, 1088 + dy, 300, "center", 36, K.CREAM)
end

return AV
