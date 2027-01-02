-- 능력치 창의 숫자와 계산식(2027-01-02 사용자 요청): 능력치 하나가 어떤 값들을 더하고 곱해 나왔는지 풀어 준다. 순수 Lua, 읽기만 한다.
-- 규칙은 rules.lua(R.refresh)가 정한다. 여기 식이 그 값과 같은지는 tests/game.lua가 본다(규칙을 바꾸면 시험이 알려 준다).
-- 번호: 1 최대 체력 · 2 회복 · 3 대장 공격 · 4 부하 공격 · 5 방어 · 6 이동 속도 · 7 치명타 확률 · 8 치명타 피해 · 9 보스·대인 피해 · 10 회피 · 11 명중 · 12 받는 피해 · 13~17 목화토금수 속성 공격
local R = require("src.game.rules")
local G = require("src.saju.ganji")
local Gear = R.Gear
local floor, min, max = math.floor, math.min, math.max
local I = { N = 12 }
local EL = { "목", "화", "토", "금", "수" }
I.NAME = { "최대 체력", "체력 회복 (1초)", "대장 공격", "부하 공격", "방어", "이동 속도", "치명타 확률", "치명타 피해", "보스·대인 피해", "회피", "명중", "받는 피해" }
I.KIND = { "n", "n", "n", "n", "n", "n", "p", "x", "p", "p", "p", "p" }      -- n 수 · p 퍼센트 · x 배
for e = 1, 5 do I.NAME[I.N + e], I.KIND[I.N + e] = EL[e] .. " 속성 공격", "x" end

function I.comma(n)                                -- 1234567 → "1,234,567"
  local s = ("%d"):format(floor(n + 1e-6))
  local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
  return (out:gsub("^,", ""))
end
local function num(k) return (("%.4f"):format(k):gsub("0+$", ""):gsub("%.$", "")) end
local function regen(s) return s.hp * s.regen * s.regenSpeed + s.regenFlat end
local VALUE = {
  function(g, s) return s.hp end, function(g, s) return regen(s) end, function(g, s) return s.atk end, function(g, s) return s.palSum end, function(g, s) return s.def end,
  function(g, s) return s.speed * (g.swiftT > 0 and 1 + R.SWIFT or 1) end, function(g, s) return s.crit end, function(g, s) return s.critDamage end, function(g, s) return s.bossDamage end,
  function(g, s) return s.evade end, function(g, s) return s.accuracy end, function(g, s) return s.guard end,
}
function I.value(g, k) if k > I.N then return g.stats.element[k - I.N] end return VALUE[k](g, g.stats) end

-- 더하는 줄. 배율이 걸린 바탕은 배율마다 늘어난 만큼을 한 줄로 적는다(다 더하면 꼭 맞는다)
local function plus(o, text, v) if math.abs(v) > 1e-9 then o.add[#o.add + 1] = { text, v }; o.sum = o.sum + v end end
local function times(o, text, v) if math.abs(v - 1) > 1e-9 then o.mul[#o.mul + 1] = { text, v }; o.times = o.times * v end end
local function grow(o, v, list) for i = 1, #list do local d = v * (list[i][2] - 1); plus(o, list[i][1], d); v = v + d end end
local function eaten(o, s, e, per) plus(o, "모은 " .. EL[e] .. " " .. I.comma(s.eat[e]) .. " × " .. num(per), s.eat[e] * per) end
local function least(o, s, per) plus(o, "가장 적은 오행 " .. I.comma(s.eat.min) .. " × " .. num(per), s.eat.min * per) end
local function gear(g, i) return min(Gear.SLOTS[i].cap, Gear.value(i, g.gearGrade[i], g.gearLv[i])) end

-- → { add = { { 글, 수 } … }, mul = { { 글, 배 } … }, sum 더한 값, times 곱한 값, total }
function I.make(g, k)
  local o = { add = {}, mul = {}, sum = 0, times = 1, kind = I.KIND[k] }
  local s, f, L, B = g.stats, g.fortunes, g.bonus.letters, g.stats.buff
  local all, own = g.bonus.all, R.element(g.animal) + 1
  local hl, grown = s.lvBonus[own], 1.088 ^ (g.level - 1)
  local c = (g.synergy or R.teamBonus(g)).count
  local lead = R.gradeMult(R.heroTier(g), R.slotLevel(g, 1)) * R.rankMult(R.slotRank(g, 1))
  if k == 1 then
    local body = lead * hl[1] * (g.animal == 1 and R.OX_HP[1] or 1)
    for j = 2, R.TEAM do
      local a = g.team[j]
      if a and a >= 0 then body = body + R.gradeMult(max(1, R.slotGrade(g, j)), R.slotLevel(g, j)) * R.rankMult(R.slotRank(g, j)) * s.lvBonus[R.element(a) + 1][1] * R.PAL_SHARE * (a == 1 and R.OX_HP[2] or 1) end
    end
    plus(o, "레벨 " .. g.level, 90 * grown)
    grow(o, 90 * grown, { { "명식", all * (1 + .06 * L[1]) }, { "대운", 1 + .2 * f[2] }, { "동물", body }, { "육합", 1 + R.SYNERGY.pair * (c.pair or 0) } })
    eaten(o, s, 1, R.EAT_HP); least(o, s, R.EAT_HP)
    times(o, "계절 신수", 1 + B.hp)
  elseif k == 2 then
    plus(o, "최대 체력 × 0.3%", s.hp * .003)
    grow(o, s.hp * .003, { { "대운", 1 + .3 * f[5] }, { "명식", 1 + .1 * L[3] }, { "레벨 보너스", hl[3] }, { "자형", max(.2, 1 - R.SYNERGY.self * (c.self or 0)) }, { "계절 신수", 1 + B.regen } })
    eaten(o, s, 3, R.EARTH_REGEN)
  elseif k == 3 then
    plus(o, "레벨 " .. g.level, 7 * grown)
    grow(o, 7 * grown, { { "명식", all * (1 + .06 * L[2]) }, { "대운", 1 + .2 * f[1] }, { "레벨 보너스", hl[2] } })
    o.base = o.sum                                 -- 오행을 더하기 전
    if own == 2 then eaten(o, s, 2, R.EAT_ALL + R.EAT_OWN) else eaten(o, s, 2, R.EAT_ALL); eaten(o, s, own, R.EAT_OWN) end
    least(o, s, R.EAT_LOW)
    times(o, "동물", lead * R.holyAtk(g.animal, true)); times(o, "계절 신수", (1 + B.all) * (1 + B.lead))
  elseif k == 4 then
    for j = 2, R.TEAM do
      local a = g.team[j]
      if a and a >= 0 then local h = R.holyOf(a); plus(o, h and R.HOLY[h].name or R.TIER_NAMES[max(1, R.slotGrade(g, j))] .. " " .. G.animalNames[a + 1], s.palAtk[j]) end
    end
  elseif k == 5 then
    eaten(o, s, 4, R.METAL_ARMOR); times(o, "명식", 1 + .06 * L[4]); times(o, "레벨 보너스", hl[4])
  elseif k == 6 then
    plus(o, "기본", R.WALK); times(o, "대운", 1 + .06 * min(f[6], 5)); times(o, "동물", R.stride(g.animal, R.heroTier(g))); times(o, "꽃신", 1 + gear(g, 3)); times(o, "축지부", g.swiftT > 0 and 1 + R.SWIFT or 1)
  elseif k == 7 then
    plus(o, "기본", .15); plus(o, "충", R.SYNERGY.clash * (c.clash or 0)); plus(o, "가락지", gear(g, 1)); plus(o, "계절 신수", B.crit)
  elseif k == 8 then
    plus(o, "기본", 2); plus(o, "노리개", gear(g, 2)); plus(o, "계절 신수", B.critDamage)
  elseif k == 9 then
    plus(o, "기본", 1); times(o, "은장도", 1 + gear(g, 6)); times(o, "계절 신수", 1 + B.boss)
  elseif k == 10 then plus(o, "망토", gear(g, 7)); plus(o, "계절 신수", B.evade)
  elseif k == 11 then plus(o, "비녀", gear(g, 4))
  elseif k == 12 then
    plus(o, "기본", 1); times(o, "형", 1 + R.SYNERGY.punish * (c.punish or 0)); times(o, "옥패", 1 - gear(g, 5)); times(o, "계절 신수", 1 - min(.5, B.guard))
  else
    local e = k - I.N
    plus(o, "기본", 1)
    times(o, "속성 칼 " .. I.comma(g.power[e]) .. " × " .. num(R.POWER_PER * 100) .. "%", R.powerMult(g.power[e]))
    times(o, "동물 배치", s.element[e] / R.natalMult(s.natal[e]) / R.powerMult(g.power[e]))
    times(o, "내 사주 글자 " .. s.natal[e] .. "개", R.natalMult(s.natal[e]))
  end
  o.total = o.sum * o.times
  if k == 7 then o.total = min(1, o.total) end
  return o
end
-- 대장 한 대의 피해 = (기본 + 모은 오행) × 동물 × 속성 공격 → 기본, 모은 오행, 동물, 속성 공격, 한 대
function I.damage(g)
  local o, e = I.make(g, 3), R.element(g.animal) + 1
  return o.base, o.sum - o.base, o.times, g.stats.element[e], g.stats.atk * g.stats.element[e], e
end
return I
