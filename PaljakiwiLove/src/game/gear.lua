-- 장신구: 오행 능력에 없는 능력치(치명타·회피·명중·방어·보스 피해·이동속도)를 따로 올리는 장비. 순수 Lua(love.* 안 씀)
-- 게임 규칙(2026-12-30 사용자 결정):
--   · 우두머리·신수를 잡을 때만 아주 낮은 확률로 떨어진다. 능력치마다 한 칸, 7칸.
--   · 등급 5단계. 같은 칸에 더 센 것이 나오면 저절로 바꿔 끼고, 약한 것은 주문서 1장으로 나눈다.
--   · 주문서 강화: +0→+1은 100%, 한 단계 오를 때마다 10%씩 낮아진다(최저 10%). 실패해도 부서지지 않고 실패 횟수만 쌓인다.
--     실패 횟수가 한도에 닿으면 더 강화할 수 없다. 한도는 등급마다 다르고 '실패 한도 늘리기'로 늘린다.
--   · 강화 확률 +10%(한 번 쓰고 사라짐)·실패 한도 +1은 금화로 산다. 주문서는 드랍과 의뢰(퀘스트)로만 얻는다.
local floor, min, max = math.floor, math.min, math.max
local Gear = {}

-- 칸: 이름(전통 장신구), 능력치 키, 기본 값(일반 +0), 한계
Gear.SLOTS = {
  { name = "가락지", stat = "crit",     base = .02,  cap = .85 },   -- 치명타 확률(기본 15%에 더함)
  { name = "노리개", stat = "critDmg",  base = .10,  cap = 4 },     -- 치명타 피해(기본 2배에 더함)
  { name = "꽃신",   stat = "move",     base = .04,  cap = .6 },    -- 이동속도(2026-12-31 사용자 결정, 전에는 회피. 수치는 임시)
  { name = "비녀",   stat = "accuracy", base = .02,  cap = .5 },    -- 명중률: 센 상대의 회피를 깎는다
  { name = "옥패",   stat = "guard",    base = .03,  cap = .7 },    -- 방어: 받는 피해를 줄인다(비율)
  { name = "은장도", stat = "boss",     base = .05,  cap = 5 },     -- 보스 피해: 우두머리·신수에게 주는 피해 더하기
  { name = "망토",   stat = "evade",    base = .015, cap = .6 },    -- 회피율: 받는 공격을 피한다(2026-12-31 사용자 결정, 꽃신에서 옮김)
}
Gear.N = #Gear.SLOTS
Gear.GRADES = { "일반", "레어", "매직", "에픽", "유니크" }
Gear.GRADE_MULT = { 1, 1.6, 2.5, 4, 6 }
Gear.FAIL_MAX = { 3, 4, 5, 6, 8 }      -- 등급별 실패 한도
Gear.MAX_LV = 10
Gear.LV_STEP = .12                      -- 강화 한 단계마다 기본 값의 12%씩 더

-- 떨어질 확률(한 마리 잡을 때)과 등급 확률(1000분율, 일반부터)
Gear.DROP = { elite = .005, boss = .03 }
Gear.GRADE_ODDS = { elite = { 700, 230, 60, 9, 1 }, boss = { 450, 330, 160, 50, 10 } }
Gear.SCROLL_DROP = { elite = .04, boss = .25 }   -- 주문서 떨어질 확률

-- 장신구 하나의 능력치 값
function Gear.value(slot, grade, lv)
  if grade < 1 then return 0 end
  local s = Gear.SLOTS[slot]
  return s.base * Gear.GRADE_MULT[grade] * (1 + Gear.LV_STEP * lv)
end
-- 다음 강화 성공 확률(행운 향 쓰면 +10%)
function Gear.rate(lv, incense) return min(1, max(.1, 1 - .1 * lv) + (incense and .1 or 0)) end
function Gear.failMax(g, slot) return Gear.FAIL_MAX[max(1, g.gearGrade[slot])] + g.gearExtra[slot] end
function Gear.canUpgrade(g, slot)
  return g.gearGrade[slot] > 0 and g.gearLv[slot] < Gear.MAX_LV and g.gearFail[slot] < Gear.failMax(g, slot) and g.scrolls > 0
end

-- 새 게임·옛 저장에 빈 장신구 칸을 붙인다
function Gear.init(g)
  for _, k in ipairs({ "gearGrade", "gearLv", "gearFail", "gearExtra" }) do
    g[k] = g[k] or {}
    for i = 1, Gear.N do g[k][i] = g[k][i] or 0 end
  end
  g.scrolls, g.incense, g.stones = g.scrolls or 0, g.incense or 0, g.stones or 0
  g.swift, g.swiftT = g.swift or 0, g.swiftT or 0      -- 축지부 수·남은 초(2026-12-31)   -- 승급석(아이템 상자, 2026-12-30)
  g.quest, g.questHave, g.questNo = g.quest or 0, g.questHave or 0, g.questNo or 0
  if (g.questV or 0) < 2 then g.quest, g.questHave, g.questNo, g.questV = 0, 0, 0, 2 end   -- 옛 저장: 섬 순서 이야기 처음부터(2026-12-30)
  if g.quest < 1 then Gear.nextQuest(g) end
end

-- 장신구 능력치를 stats에 더한다(R.refresh가 부른다). 한계를 넘지 않게 자른다
function Gear.apply(g, s)
  for i = 1, Gear.N do
    local slot = Gear.SLOTS[i]
    s[slot.stat] = min(slot.cap, Gear.value(i, g.gearGrade[i], g.gearLv[i]))
  end
  s.speed = s.speed * (1 + s.move)
  s.crit = min(1, s.critBase + s.crit)
  s.critDamage = 2 + s.critDmg
  s.guard = s.guard0 * (1 - s.guard)
  s.bossDamage = s.bossDamage * (1 + s.boss)
end

-- 고급 상대를 잡았을 때: 장신구·주문서가 떨어지는지 굴린다. 돌려주는 값: 칸 번호, 등급(없으면 nil), 주문서 수
function Gear.roll(g, kind)
  local chance = Gear.DROP[kind]
  if not chance then return nil end
  local scrolls = g.draw(10000) < Gear.SCROLL_DROP[kind] * 10000 and 1 or 0
  if scrolls > 0 then g.scrolls = g.scrolls + scrolls end
  if g.draw(100000) >= chance * 100000 then return nil, nil, scrolls end
  local slot, r, grade = g.draw(Gear.N) + 1, g.draw(1000), 1
  local odds = Gear.GRADE_ODDS[kind]
  for k = 1, 5 do if r < odds[k] then grade = k; break end r = r - odds[k] end
  Gear.take(g, slot, grade)
  return slot, grade, scrolls
end
-- 얻은 장신구: 지금 것보다 세면 바꿔 끼고(새것은 +0), 아니면 주문서 1장으로 나눈다. 돌려주는 값: 끼었으면 true
function Gear.take(g, slot, grade)
  if Gear.value(slot, grade, 0) > Gear.value(slot, g.gearGrade[slot], g.gearLv[slot]) then
    if g.gearGrade[slot] > 0 then g.scrolls = g.scrolls + 1 end          -- 빼낸 옛것도 주문서로
    g.gearGrade[slot], g.gearLv[slot], g.gearFail[slot], g.gearExtra[slot] = grade, 0, 0, 0
    return true
  end
  g.scrolls = g.scrolls + 1
  return false
end

-- 주문서로 강화. 돌려주는 값: "ok" 성공 · "fail" 실패 · nil 못 함
function Gear.upgrade(g, slot, useIncense)
  if not Gear.canUpgrade(g, slot) then return nil end
  local incense = useIncense and g.incense > 0
  local p = Gear.rate(g.gearLv[slot], incense)
  g.scrolls = g.scrolls - 1
  if incense then g.incense = g.incense - 1 end
  if g.draw(1000) < floor(p * 1000 + .5) then g.gearLv[slot] = g.gearLv[slot] + 1; return "ok" end
  g.gearFail[slot] = g.gearFail[slot] + 1
  return "fail"
end

-- 금화로 사는 것: 행운 향(다음 강화 +10%) · 실패 한도 +1. 값은 호리병 크기(성장에 따라 커짐)에 비례
Gear.PRICE = { incense = 3, extra = 6, swift = 2 }          -- swift = 축지부(이동속도, 2026-12-31 임시 값)
function Gear.price(g, what, slot)
  local p = Gear.PRICE[what] * g.stats.pouch
  if what == "extra" then p = p * (1 + g.gearExtra[slot]) end         -- 늘릴수록 비싸진다
  return floor(p + .5)
end
function Gear.buy(g, what, slot)
  if what == "extra" and (not slot or g.gearGrade[slot] < 1) then return false end
  local p = Gear.price(g, what, slot)
  if g.gold < p then return false end
  g.gold = g.gold - p
  if what == "incense" then g.incense = g.incense + 1 elseif what == "swift" then g.swift = g.swift + 1 else g.gearExtra[slot] = g.gearExtra[slot] + 1 end
  return true
end

-- 의뢰(퀘스트): 가운데 마을 의뢰 NPC가 하나씩 차례로 준다. 다 채우고 NPC에게 가면 주문서를 받고 다음 의뢰
-- 2026-12-30 사용자 결정: 먼저 섬 순서 이야기(목 → 화 → 토 → 금 → 수 섬마다 동물 → 센 요괴 → 우두머리 → 신수),
-- 다섯 신수를 다 잡으면 그다음부터는 어느 섬에서나 채우는 곁가지 의뢰를 돌아가며 준다
local ISLE_NAMES = { "푸른 숲", "불타는 들", "잿빛 언덕", "금빛 벌", "깊은 못" }   -- map.lua M.REGIONS 이름과 같다
Gear.STORY_STEPS = {
  { kind = "wild",  need = 30, reward = 1, text = "동물 잡기" },
  { kind = "lone",  need = 3,  reward = 1, text = "센 요괴 잡기" },
  { kind = "elite", need = 2,  reward = 2, text = "우두머리 잡기" },
  { kind = "boss",  need = 1,  reward = 3, text = "신수 잡기" },
}
Gear.QUESTS = {}
for i = 1, 5 do
  for _, q in ipairs(Gear.STORY_STEPS) do
    Gear.QUESTS[#Gear.QUESTS + 1] = { kind = q.kind, need = q.need, reward = q.reward, isle = i, text = ISLE_NAMES[i] .. " " .. q.text }
  end
end
Gear.STORY = #Gear.QUESTS                         -- 이야기 의뢰 수(20)
for _, q in ipairs({
  { kind = "wild",  need = 80, reward = 1, text = "동물 잡기" },
  { kind = "lone",  need = 6,  reward = 1, text = "센 요괴 잡기" },
  { kind = "elite", need = 2,  reward = 2, text = "우두머리 잡기" },
  { kind = "boss",  need = 1,  reward = 3, text = "신수 잡기" },
}) do Gear.QUESTS[#Gear.QUESTS + 1] = q end
function Gear.nextQuest(g)
  g.questNo = g.questNo + 1
  local n, side = g.questNo, #Gear.QUESTS - Gear.STORY
  g.quest = n <= Gear.STORY and n or Gear.STORY + (n - Gear.STORY - 1) % side + 1
  g.questHave = 0
end
function Gear.current(g) return Gear.QUESTS[g.quest] end
function Gear.questDone(g) local q = Gear.QUESTS[g.quest]; return q ~= nil and g.questHave >= q.need end
-- 잡을 때마다 부른다. 방금 다 채웠으면 true(NPC에게 가면 받는다)
function Gear.count(g, kind, isle)
  local q = Gear.QUESTS[g.quest]
  if not q or q.kind ~= kind or g.questHave >= q.need then return nil end
  if q.isle and q.isle ~= isle then return nil end   -- 이야기 의뢰는 그 섬 상대만 센다
  g.questHave = g.questHave + 1
  return g.questHave >= q.need or nil
end
-- 의뢰 NPC에게 보고: 받은 주문서 수(못 받으면 nil)
function Gear.claim(g)
  if not Gear.questDone(g) then return nil end
  local n = Gear.QUESTS[g.quest].reward
  g.scrolls = g.scrolls + n
  Gear.nextQuest(g)
  return n
end

return Gear
