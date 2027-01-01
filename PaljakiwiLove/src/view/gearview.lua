-- 장신구 강화 창 · 상점 창(2026-12-30). 규칙은 src/game/gear.lua·rules.lua, 여기서는 그리기만 한다.
-- 의뢰 창(2026-12-30): townQuest(창 열고 닫기) · questClaim(보고하고 주문서 받기)
-- 단추 id(main.lua가 받는다): gear(창 열고 닫기) · gearSlot(칸 고르기) · gearUp(강화) · incenseUse(향 쓰기 켜고 끄기)
--                            shop(창 열고 닫기) · buy(arg: "incense" 또는 칸 번호 = 실패 한도 +1) · shopGear(상점 → 장신구 창)
local R = require("src.game.rules")
local Art = require("src.view.art")
local Gear = R.Gear
local floor = math.floor
local GV = {}
local K                                          -- view.lua가 넘겨준 그리기 도구·색
local ITEMS = { "ring", "norigae", "shoes", "binyeo", "okpae", "dagger", "cloak" }   -- assets/art/items, Gear.SLOTS 순서
local STAT = { "치명", "치명 피해", "이동속도", "명중", "방어", "보스 피해", "회피" }
local GRADE_COLOR = { { 1, 1, 1 }, { .36, .9, .4 }, { .32, .62, 1 }, { .76, .42, 1 }, { 1, .58, .16 } }   -- 일반 하양 · 레어 초록 · 매직 파랑 · 에픽 보라 · 유니크 주황(2027-01-01 사용자 결정, dropview.lua와 같게)
local GOODS = { { "incense", "행운 향", "다음 강화 +10%" }, { "swift", "축지부", "5분 동안 걸음 +40%" } }   -- 금화로 사는 낱개: 이름은 g의 칸과 같다
local art = {}
local W = 720

GV.ITEMS = ITEMS
function GV.init(kit)
  K = kit
  for i, c in ipairs({ { .4, .34, .3 }, { .1, .5, .16 }, { .1, .36, .82 }, { .52, .2, .82 }, { .84, .38, .02 } }) do K.skin.ink(GRADE_COLOR[i], c) end      -- 밝은 창에서는 진하게
  for i = 1, #ITEMS do art[i] = Art.get("items/" .. ITEMS[i]) end
  art.scroll, art.incense, art.knot = Art.get("items/scroll"), Art.get("items/incense"), Art.get("items/knot")
  art.swift = Art.get("items/swift")
end

local function pct(v) return ("+%.1f%%"):format(v * 100) end
local function key(name, a, b) return name .. a .. "_" .. (b or 0) end   -- memo 자리 이름
local function closeButton(id, y)
  local dy = K.button(id, nil, 230, y, 260, 88) and 4 or 0
  K.box(230, y + 4 + dy, 260, 76, K.GOLD); K.text("닫기", 230, y + 24 + dy, 260, "center", 36, K.INK)
end
-- 가진 수: 그림 + 숫자(오른쪽 위)
local function count(a, n, x, y)
  love.graphics.setColor(1, 1, 1); Art.icon(a, x, y, 44)
  K.outlined(K.memo(key("gvc", x), n, tostring), x + 28, y - 16, 100, "left", 24, K.CREAM)
end

-- ── 장신구 창: 7칸 + 고른 칸 강화 ──
function GV.gear(g)
  local lg = love.graphics
  K.veil()
  K.sheet("장신구", 10, 96, 700, 1120)
  count(art.scroll, g.scrolls, 520, 154); count(art.incense, g.incense, 616, 154)
  local pick = GV.slot or 1
  for i = 1, Gear.N do
    local c, r = (i - 1) % 4, floor((i - 1) / 4)
    local x, y = 20 + c * 172, 190 + r * 250
    local grade, lv = g.gearGrade[i], g.gearLv[i]
    local dy = K.button("gearSlot", i, x, y, 164, 236) and 4 or 0
    K.box(x, y + dy, 164, 228, K.CARD, 14)
    if i == pick then lg.setColor(K.GOLD); lg.setLineWidth(6); lg.rectangle("line", x + 3, y + 3 + dy, 158, 222, 12) end
    lg.setColor(1, 1, 1); Art.icon(art[i], x + 82, y + 84 + dy, 104, grade > 0 and 1 or .3)
    K.text(Gear.SLOTS[i].name, x, y + 146 + dy, 164, "center", 24, grade > 0 and K.CREAM or K.DIM)
    if grade > 0 then
      K.text(K.memo(key("gvg", i), grade * 100 + lv, function() return Gear.GRADES[grade] .. " +" .. lv end), x, y + 184 + dy, 164, "center", 24, GRADE_COLOR[grade])
    else K.text("없음", x, y + 184 + dy, 164, "center", 24, K.DIM) end
  end
  -- 고른 칸 자세히
  local y = 700
  K.box(30, y, 660, 380, K.CARD)
  local i = pick
  local grade, lv, fails = g.gearGrade[i], g.gearLv[i], g.gearFail[i]
  lg.setColor(1, 1, 1); Art.icon(art[i], 100, y + 74, 88, grade > 0 and 1 or .3)
  if grade < 1 then
    K.text(Gear.SLOTS[i].name .. " · " .. STAT[i], 170, y + 34, 500, "left", 36, K.CREAM)
    K.text("우두머리·신수가 드물게 떨군다", 170, y + 84, 500, "left", 24, K.DIM)
    closeButton("gear", 1110)
    return
  end
  K.text(K.memo(key("gvt", i), grade * 100 + lv, function() return Gear.SLOTS[i].name .. " · " .. Gear.GRADES[grade] .. " +" .. lv end), 170, y + 30, 500, "left", 36, GRADE_COLOR[grade])
  local now = Gear.value(i, grade, lv)
  local maxed = lv >= Gear.MAX_LV
  K.text(K.memo(key("gvv", i), grade * 100 + lv, function()
    return STAT[i] .. " " .. pct(now) .. (maxed and "" or " → " .. pct(Gear.value(i, grade, lv + 1)))
  end), 170, y + 80, 500, "left", 24, K.CREAM)
  local use = GV.incense and g.incense > 0
  local rate = Gear.rate(lv, use)
  local limit = Gear.failMax(g, i)
  K.text(K.memo(key("gvr", i), floor(rate * 100 + .5) * 1000 + fails * 30 + limit, function()
    return ("성공 %d%%   실패 %d/%d"):format(floor(rate * 100 + .5), fails, limit)
  end), 60, y + 150, 600, "left", 36, fails >= limit and K.RED or K.CREAM)
  -- 향 쓰기(켜면 다음 강화 +10%, 한 번 쓰고 사라짐)
  local dy = K.button("incenseUse", nil, 50, y + 214, 290, 110) and 4 or 0
  K.box(50, y + 218 + dy, 290, 96, K.LINE, 12)
  lg.setColor(1, 1, 1); Art.icon(art.incense, 100, y + 266 + dy, 60, g.incense > 0 and 1 or .35)
  K.text("향 +10%", 140, y + 228 + dy, 190, "left", 24, g.incense > 0 and K.CREAM or K.DIM)
  lg.setColor(use and K.GOLD or K.DIM); lg.setLineWidth(4); lg.rectangle("line", 146, y + 268 + dy, 32, 32, 4)
  if use then lg.rectangle("fill", 154, y + 276 + dy, 16, 16) end
  -- 강화 단추: 못 하면 이유를 적는다
  local why = maxed and "최대" or fails >= limit and "실패 한도" or g.scrolls < 1 and "주문서 없음" or nil
  dy = K.button("gearUp", nil, 360, y + 214, 310, 110) and 4 or 0
  K.box(360, y + 218 + dy, 310, 96, why and K.LINE or K.GOLD, 12)
  lg.setColor(1, 1, 1); Art.icon(art.scroll, 410, y + 266 + dy, 56, why and .35 or 1)
  K.text(why or "강화", 446, y + 246 + dy, 210, "center", 36, why and K.DIM or K.INK)
  closeButton("gear", 1110)
end

-- ── 상점: 행운 향 · 실패 한도 +1(칸마다) ──
-- 의뢰 창: 의뢰소를 누르면 열린다. 이야기 의뢰(섬 순서)면 몇 번째인지, 다 채웠으면 보고 단추
function GV.quest(g)
  local q = Gear.current(g)
  K.veil()
  K.sheet("의뢰", 40, 350, 640, 590)
  if q then
    local story = g.quest <= Gear.STORY
    K.text(story and K.memo("gvqs", g.quest, function(n) return "이야기 " .. n .. "/" .. Gear.STORY end) or "곁가지 의뢰", 40, 420, 640, "center", 24, K.DIM)
    K.text(q.text, 40, 470, 640, "center", 36, K.CREAM)
    local have = math.min(g.questHave, q.need)
    K.bar(100, 540, 520, 40, have / q.need, Gear.questDone(g) and K.GOLD or K.GREEN)
    K.outlined(K.memo("gvqh", have * 1000 + q.need, function() return have .. " / " .. q.need end), 100, 544, 520, "center", 24, K.CREAM)
    love.graphics.setColor(1, 1, 1); Art.icon(art.scroll, 290, 640, 52)
    K.text(K.memo("gvqr", q.reward, function(n) return "주문서 " .. n end), 324, 622, 200, "left", 36, K.CREAM)
    if Gear.questDone(g) then
      local dy = K.button("questClaim", nil, 230, 690, 260, 88) and 4 or 0
      K.box(230, 694 + dy, 260, 76, K.GREEN); K.text("보고", 230, 714 + dy, 260, "center", 36, K.INK)
    end
  end
  closeButton("townQuest", 830)
end
function GV.shop(g)
  local lg = love.graphics
  local here = R.inTown(g)
  K.veil()
  K.sheet("상점", 10, 96, 700, 1120)
  K.coin(560, 150, 16); K.outlined(K.memo("gvgold", floor(g.gold), K.number), 586, 132, 130, "left", 24, K.CREAM)
  K.text(here and "배꽃 마을 상점" or "배꽃 마을에서만 살 수 있음", 0, 194, W, "center", 24, here and K.CREAM or K.RED)
  -- 행운 향 · 축지부
  for n = 1, #GOODS do
    local it, y = GOODS[n], 236 + (n - 1) * 144
    K.box(30, y, 660, 136, K.CARD)
    lg.setColor(1, 1, 1); Art.icon(art[it[1]], 96, y + 68, 84)
    K.text(it[2], 160, y + 14, 200, "left", 36, K.CREAM)
    K.text(it[3], 160, y + 52, 320, "left", 24, K.DIM)
    K.text(K.memo(key("gvinc", n), g[it[1]], function(v) return "가진 것 " .. v end), 160, y + 90, 300, "left", 24, K.DIM)
    local price = Gear.price(g, it[1])
    local ok = here and g.gold >= price
    local dy = K.button("buy", it[1], 480, y + 20, 190, 96) and 4 or 0
    K.box(480, y + 24 + dy, 190, 84, ok and K.GOLD or K.LINE, 12)
    K.coin(512, y + 66 + dy, 12); K.text(K.memo(key("gvpi", n), price, K.number), 530, y + 48 + dy, 136, "center", 24, ok and K.INK or K.DIM)
  end
  -- 오색 매듭: 장신구마다 실패 한도 +1
  local y = 530
  K.box(30, y, 660, 470, K.CARD)
  lg.setColor(1, 1, 1); Art.icon(art.knot, 100, y + 70, 84)
  K.text("오색 매듭", 170, y + 26, 300, "left", 36, K.CREAM)
  K.text("고른 장신구 실패 한도 +1", 170, y + 74, 480, "left", 24, K.DIM)
  for i = 1, Gear.N do
    local c, r = (i - 1) % 4, floor((i - 1) / 4)
    local x, by = 44 + c * 160, y + 140 + r * 160
    local has = g.gearGrade[i] > 0
    local p = has and Gear.price(g, "extra", i) or 0
    local can = here and has and g.gold >= p
    local dy = K.button("buy", i, x, by, 152, 148) and 4 or 0
    K.box(x, by + dy, 152, 140, can and K.CARD or K.INK, 12)
    lg.setColor(1, 1, 1); Art.icon(art[i], x + 44, by + 56 + dy, 72, has and 1 or .3)
    if has then
      K.text(K.memo(key("gvf", i), g.gearFail[i] * 100 + Gear.failMax(g, i), function() return g.gearFail[i] .. "/" .. Gear.failMax(g, i) end), x + 82, by + 38 + dy, 66, "center", 24, K.CREAM)
      K.coin(x + 22, by + 116 + dy, 10); K.text(K.memo(key("gvp", i), p, K.number), x + 34, by + 98 + dy, 112, "center", 24, can and K.GOLD or K.DIM)
    else K.text("없음", x + 82, by + 38 + dy, 66, "center", 24, K.DIM) end
  end
  -- 주문서는 팔지 않는다(드랍·의뢰로만)
  y = 1012
  lg.setColor(1, 1, 1); Art.icon(art.scroll, 80, y + 30, 52)
  K.text("주문서는 사냥·의뢰로", 124, y + 14, 400, "left", 24, K.DIM)
  local dy = K.button("shopGear", nil, 500, y - 8, 190, 84) and 4 or 0
  K.box(500, y - 2 + dy, 190, 64, K.LINE, 12); K.text("장신구", 500, y + 12 + dy, 190, "center", 36, K.CREAM)
  closeButton("shop", 1110)
end

return GV
