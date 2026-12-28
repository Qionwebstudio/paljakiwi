-- 성장·전투 규칙(시제품). 순수 Lua(love.* 미참조). 화면은 step()이 남긴 events를 읽어 연출만 한다.
-- 전통에서 온 것: 오행 상극, 삼합·방합·충·자형(ganji.lua). 게임이 정한 것: 수치, 공명 보너스, 한입, 대운 카드 효과.
local G = require("src.saju.ganji")
local R = {}

R.WAVES = 8                 -- 한 단계: 동물 7마리 + 우두머리
R.BOSS_TIME = 30            -- 우두머리 제한 시간(초)
R.EVOLVE = { 1, 15, 40, 80 }  -- 새끼·성체·왕·영수가 되는 레벨
R.TIER_MULT = { 1, 1.6, 2.6, 4.2 }
R.TIER_DIRS = { "cubs", "adults", "kings", "spirits" }
R.TIER_NAMES = { "새끼", "성체", "왕", "영수" }
R.OFFLINE_MAX = 8 * 3600
R.WALK, R.EAT, R.DOWN = .8, .45, 1.6   -- 장면 길이(초)
R.CHOMP_CD = 8

-- 기운 강화(오행 다섯). max가 있으면 그 레벨까지만
R.UPGRADES = {
  { name = "회복", max = 100 },   -- 목
  { name = "공격" },              -- 화
  { name = "체력" },              -- 토
  { name = "치명", max = 100 },   -- 금
  { name = "속도", max = 100 },   -- 수
}

-- 대운 카드: 10단계를 넘을 때마다 3장 중 1장
R.FORTUNES = {
  { name = "불꽃 대운", text = "공격 +20%", element = 1 },
  { name = "큰산 대운", text = "체력 +20%", element = 2 },
  { name = "금맥 대운", text = "정기 +25%", element = 3 },
  { name = "새싹 대운", text = "경험치 +25%", element = 0 },
  { name = "큰입 대운", text = "한입 기준 +3%p", element = 4 },
  { name = "바람 대운", text = "한입 대기 -10%", element = 0 },
}
R.DEX_STEPS = { 10, 50, 200, 1000, 5000 }   -- 도감: 먹은 수 단계마다 공격·체력 +2%

local floor, min, max = math.floor, math.min, math.max
local function round(x) return floor(x + .5) end

-- 오행 상극(전통): 목극토·토극수·수극화·화극금·금극목
function R.beats(a, b) return (a + 2) % 5 == b end
function R.elementRate(attacker, defender)
  if R.beats(attacker, defender) then return 1.5 end
  if R.beats(defender, attacker) then return .8 end
  return 1
end

function R.tier(level)
  for t = 4, 1, -1 do if level >= R.EVOLVE[t] then return t end end
  return 1
end
function R.expNeed(level) return round(18 * 1.13 ^ (level - 1)) end
function R.upgradeCost(level) return round(8 * 1.13 ^ level) end

function R.dexSteps(count)
  local n = 0
  for i = 1, #R.DEX_STEPS do if count >= R.DEX_STEPS[i] then n = i end end
  return n
end

-- 명식 보너스: 글자마다 그 오행 능력, 공명·삼합·방합은 이롭고 충·자형은 불리하다
function R.handBonus(hand)
  local letters = { 0, 0, 0, 0, 0 }
  local resonance, bad = 0, 0
  for i = 1, 4 do
    local c = hand[i]
    local s, b = G.stemElement(c) + 1, G.branchElement(c) + 1
    letters[s] = letters[s] + 1
    letters[b] = letters[b] + 1
    if G.resonates(c) then resonance = resonance + 1 end
    for j = i + 1, 4 do
      if G.clash(c, hand[j]) or G.selfPunish(c, hand[j]) then bad = bad + 1 end
    end
  end
  local combo = G.combo(hand)
  local all = 1 + .1 * resonance - .05 * bad
  if combo >= 4 then all = all + .2 elseif combo >= 0 then all = all + .25 end
  return { letters = letters, resonance = resonance, bad = bad, combo = combo, all = all }
end

-- 능력치 다시 계산(레벨·강화·명식·대운·도감이 바뀔 때만 부른다)
function R.refresh(g)
  local hb = R.handBonus(g.hand)
  local L, f = hb.letters, g.fortunes
  local dex = 0
  for i = 1, 12 do dex = dex + R.dexSteps(g.eaten[i]) end
  local grow = 1.045 ^ (g.level - 1) * R.TIER_MULT[R.tier(g.level)] * hb.all * (1 + .02 * dex)
  local s = g.stats
  s.atk = 6 * 1.07 ^ g.up[2] * grow * (1 + .08 * L[2]) * (1 + .2 * f[1])
  s.hp = 70 * 1.07 ^ g.up[3] * grow * (1 + .08 * L[3]) * (1 + .2 * f[2])
  s.regen = (.01 + .0004 * g.up[1]) * (1 + .1 * L[1])          -- 초당 최대 체력 비율
  s.crit = min(.8, .05 + .005 * g.up[4])
  s.critDamage = 2 + .1 * L[4]
  s.speed = (1 + .01 * g.up[5]) * (1 + .03 * L[5])
  s.gold = 1 + .25 * f[3]
  s.exp = 1 + .25 * f[4]
  s.chompLine = .25 + .03 * min(f[5], 10)
  s.chompCd = R.CHOMP_CD * .9 ^ f[6]
  g.bonus = hb
  g.hp = min(g.hp or s.hp, s.hp)
end

-- 새 게임. draw(n)은 0..n-1
function R.new(animal, draw)
  local g = {
    animal = animal, level = 1, exp = 0, gold = 0, luck = 5,
    stage = 1, best = 1, wave = 1, farming = false,
    up = { 0, 0, 0, 0, 0 }, eaten = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 },
    fortunes = { 0, 0, 0, 0, 0, 0 }, pending = 0, auto = true,
    hand = G.deal(draw),
  }
  return R.start(g, draw)
end

-- 저장하지 않는 전투 상태를 붙인다(새 게임·불러오기 공용)
function R.start(g, draw)
  g.draw, g.stats, g.events, g.enemy = draw, {}, {}, {}
  g.chomp, g.choices = 0, {}
  R.refresh(g)
  g.hp = g.stats.hp
  if g.pending > 0 then R.offerFortune(g) end
  R.spawn(g)
  return g
end

local function emit(g, kind, a, b)
  g.events[#g.events + 1] = { kind = kind, a = a, b = b }
end

function R.enemyStats(stage, boss)
  local d = stage - 1
  local hp, atk, gold, exp = 24 * 1.34 ^ d, 3 * 1.29 ^ d, 7 * 1.24 ^ d, 6 * 1.19 ^ d
  if boss then return hp * 6, atk * 1.8, gold * 8, exp * 6 end
  return hp, atk, gold, exp
end

function R.spawn(g)
  local e = g.enemy
  e.boss = g.wave == R.WAVES
  e.animal = g.draw(12)
  e.element = G.branchElement(e.animal)
  e.divine = e.boss and g.stage % 5 == 0
  if e.divine then e.element = (g.stage / 5 - 1) % 5 end    -- 5단계마다 신수(목→화→토→금→수)
  e.tier = min(4, 1 + floor(g.stage / 12))
  if e.boss then e.tier = min(4, e.tier + 1) end
  e.maxHp, e.atk, e.gold, e.exp = R.enemyStats(g.stage, e.boss)
  e.hp = e.maxHp
  g.phase, g.timer = "walk", 0
  g.heroSwing, g.enemySwing = .25, .7
  g.bossTime = R.BOSS_TIME
end

function R.gainExp(g, amount)
  g.exp = g.exp + amount
  local before, from = R.tier(g.level), g.level
  while g.exp >= R.expNeed(g.level) do
    g.exp = g.exp - R.expNeed(g.level)
    g.level = g.level + 1
  end
  if g.level > from then
    R.refresh(g)
    g.hp = g.stats.hp
    emit(g, R.tier(g.level) > before and "evolve" or "level", g.level)
  end
end

-- 상대를 먹기 시작한다. whole: 한입으로 통째로 먹으면 정기 2배
local function beginEat(g, whole)
  g.enemy.hp = 0
  g.phase, g.timer, g.whole = "eat", 0, whole
  emit(g, "eat", whole)
end

local function finishEat(g)
  local e = g.enemy
  local gold = e.gold * g.stats.gold * (g.whole and 2 or 1)
  g.gold = g.gold + gold
  emit(g, "gold", gold)
  if not e.divine then
    local i = e.animal + 1
    local before = R.dexSteps(g.eaten[i])
    g.eaten[i] = g.eaten[i] + 1
    if R.dexSteps(g.eaten[i]) > before then R.refresh(g); emit(g, "dex", e.animal) end
  end
  R.gainExp(g, e.exp * g.stats.exp)
  if e.boss then
    g.luck = g.luck + (e.divine and 3 or 1)
    if g.stage % 10 == 0 and g.stage >= g.best then
      g.pending = g.pending + 1
      R.offerFortune(g)
    end
    g.stage = g.stage + 1
    g.best = max(g.best, g.stage)
    g.wave = 1
    g.hp = g.stats.hp
    emit(g, "clear", g.stage)
  elseif g.farming then
    g.wave = g.wave % (R.WAVES - 1) + 1     -- 사냥 반복: 우두머리 앞까지만 돈다
  else
    g.wave = g.wave + 1
  end
  R.spawn(g)
end

local function fall(g)
  -- 우두머리에게 지면 같은 단계에서 사냥하며 힘을 기르고, 보통 상대에게 지면 한 단계 물러난다
  if not g.enemy.boss then g.stage = max(1, g.stage - 1) end
  g.farming = true
  g.phase, g.timer = "down", 0
  emit(g, "down")
end

local function hurtEnemy(g, damage, crit)
  local e = g.enemy
  e.hp = e.hp - damage
  emit(g, "hit", damage, crit)
  if e.hp <= 0 then beginEat(g, false) end
end

-- 한입: 공격의 3배로 물고, 남은 체력이 기준 이하면 통째로 먹는다(우두머리는 기준의 40%)
function R.chompLine(g) return g.stats.chompLine * (g.enemy.boss and .4 or 1) end
function R.canChomp(g) return g.phase == "fight" and g.chomp <= 0 end
function R.chompNow(g)
  if not R.canChomp(g) then return false end
  local e = g.enemy
  g.chomp = g.stats.chompCd
  emit(g, "chomp")
  local damage = g.stats.atk * 3 * R.elementRate(G.branchElement(g.animal), e.element)
  if e.hp - damage <= e.maxHp * R.chompLine(g) then beginEat(g, true) else hurtEnemy(g, damage, true) end
  return true
end

-- 전투를 dt초 진행한다. 대운 카드를 고르는 동안은 멈춘다.
function R.step(g, dt)
  if g.pending > 0 then return end
  local s, e = g.stats, g.enemy
  g.chomp = max(0, g.chomp - dt)
  g.timer = g.timer + dt
  if g.phase ~= "down" then g.hp = min(s.hp, g.hp + s.hp * s.regen * dt) end

  if g.phase == "walk" then
    if g.timer >= R.WALK then g.phase, g.timer = "fight", 0 end
  elseif g.phase == "eat" then
    if g.timer >= R.EAT then finishEat(g) end
  elseif g.phase == "down" then
    if g.timer >= R.DOWN then g.wave, g.hp = 1, s.hp; R.spawn(g) end
  else
    if e.boss then
      g.bossTime = g.bossTime - dt
      if g.bossTime <= 0 then return fall(g) end
    end
    -- 자동 한입: 통째로 먹을 수 있을 때 쓴다
    if g.auto and g.chomp <= 0 then
      local bite = s.atk * 3 * R.elementRate(G.branchElement(g.animal), e.element)
      if e.hp - bite <= e.maxHp * R.chompLine(g) or e.boss then R.chompNow(g) end
      if g.phase ~= "fight" then return end
    end
    g.heroSwing = g.heroSwing - dt
    if g.heroSwing <= 0 then
      g.heroSwing = g.heroSwing + .8 / s.speed
      local crit = g.draw(1000) < s.crit * 1000
      local damage = s.atk * (.9 + g.draw(21) / 100) * R.elementRate(G.branchElement(g.animal), e.element)
      hurtEnemy(g, crit and damage * s.critDamage or damage, crit)
      if g.phase ~= "fight" then return end
    end
    g.enemySwing = g.enemySwing - dt
    if g.enemySwing <= 0 then
      g.enemySwing = g.enemySwing + 1.1
      local damage = e.atk * R.elementRate(e.element, G.branchElement(g.animal))
      g.hp = g.hp - damage
      emit(g, "hurt", damage)
      if g.hp <= 0 then g.hp = 0; fall(g) end
    end
  end
end

-- 우두머리에게 다시 도전
function R.challenge(g)
  if not g.farming or g.phase == "down" then return false end
  g.farming, g.wave, g.hp = false, R.WAVES, g.stats.hp
  R.spawn(g)
  return true
end

function R.canUpgrade(g, i)
  local m = R.UPGRADES[i].max
  return not (m and g.up[i] >= m) and g.gold >= R.upgradeCost(g.up[i])
end
function R.upgrade(g, i)
  if not R.canUpgrade(g, i) then return false end
  g.gold = g.gold - R.upgradeCost(g.up[i])
  g.up[i] = g.up[i] + 1
  local ratio = g.hp / g.stats.hp
  R.refresh(g)
  g.hp = g.stats.hp * ratio
  return true
end

-- 명식 다듬기: 복 1개로 한 기둥 리롤 또는 음양 전환
function R.reroll(g, i)
  if g.luck < 1 then return false end
  g.luck = g.luck - 1
  g.hand[i] = g.draw(60)
  R.refresh(g)
  return true
end
function R.flip(g, i)
  if g.luck < 1 then return false end
  g.luck = g.luck - 1
  g.hand[i] = G.flip(g.hand[i])
  R.refresh(g)
  return true
end

-- 대운: 서로 다른 카드 3장
function R.offerFortune(g)
  local pool = { 1, 2, 3, 4, 5, 6 }
  for i = 1, 3 do
    local k = i + g.draw(#pool - i + 1)
    pool[i], pool[k] = pool[k], pool[i]
    g.choices[i] = pool[i]
  end
end
function R.chooseFortune(g, i)
  if g.pending < 1 or not g.choices[i] then return false end
  g.fortunes[g.choices[i]] = g.fortunes[g.choices[i]] + 1
  g.pending = g.pending - 1
  R.refresh(g)
  if g.pending > 0 then R.offerFortune(g) end
  return true
end

-- 자리 비운 동안: 지금 단계의 보통 상대를 4초에 하나씩 먹은 것으로 친다(최대 8시간)
function R.offline(g, seconds)
  seconds = max(0, min(seconds, R.OFFLINE_MAX))
  if seconds < 60 then return 0, 0 end
  local _, _, gold, exp = R.enemyStats(g.stage, false)
  local n = floor(seconds / 4)
  gold, exp = gold * n * g.stats.gold, exp * n * g.stats.exp
  g.gold = g.gold + gold
  R.gainExp(g, exp)
  return gold, exp, seconds
end

return R
