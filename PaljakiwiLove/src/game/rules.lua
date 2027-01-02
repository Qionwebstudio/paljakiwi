-- 들판 사냥 규칙(시제품 3). 순수 Lua(love.* 미참조). 화면은 step()이 남긴 events를 읽어 연출만 한다.
-- 고리: 마을에서 길을 따라 사냥터로 → 사냥 → 먹고 자람 + 호리병에 정기 → 가득 차면 저절로 담김 → 명식판 돌리기·동물 강화 → 더 멀리.
-- 섬 다섯은 마을·쉼터의 포탈로 오간다. 시작 마을은 내 사주의 일간(나를 뜻하는 글자) 오행 섬이다.
-- 전통에서 온 것: 오행과 지지, 신수, 상극·삼합·충·자형. 게임이 정한 것: 수치, 호리병, 기둥 효과, 공명, 대운 카드.
local G = require("src.saju.ganji")
local M = require("src.game.map")
local Gear = require("src.game.gear")      -- 장신구·주문서 강화·의뢰
local Tasks = require("src.game.tasks")    -- 퀘스트: 경험치 던전·일일·주간·업적
local R = {}
R.Gear, R.Tasks = Gear, Tasks
R.Attend = require("src.game.attend")      -- 7일 출석

R.RINGS = M.RINGS           -- 멀수록 센 고리 1..6
-- 걸음(2027-01-01 사용자 요청 "길 위는 많이, 주변 땅도 낮춰줘"): 땅 280 → 230, 길 위 420 → 276(배수 1.5 → 1.2). 끝까지 밀면 땅 322, 길 386(전 392·588)
R.WALK = 230
R.ROAD, R.BOOST = 1.35, .4    -- (길은 2027-01-01 사용자 요청으로 1.2 → 1.35: 길에서는 쫓아오는 몬스터를 떼어 낼 수 있게. 몬스터는 길에서도 그대로) 길 위 걸음 배수, 조이스틱을 끝까지 밀었을 때(부스터) 더해지는 빠르기
R.NEAR = 1150               -- 이 안의 상대만 움직인다(넓은 맵에서도 가볍게)
R.EVOLVE = { 1, 15, 25, 35 }   -- 새끼·성체·왕·영수가 되는 동물 레벨(내 사냥 레벨이 아니다, 사용자 결정 2026-12-29)
R.TIER_DIRS = { "cubs", "adults", "kings", "spirits" }
R.TIER_NAMES = { "새끼", "성체", "왕", "영수", "신수" }   -- 다섯째는 신수(등급 없이 한 단계, 2027-01-01)
R.CAST_TIME, R.CAST_RADIUS = 1, 130
R.FORTUNES = {
  { name = "불꽃 대운", text = "공격 +20%", element = 1 },
  { name = "큰산 대운", text = "체력 +20%", element = 2 },
  { name = "금맥 대운", text = "정기 +25%", element = 3 },
  { name = "새싹 대운", text = "성장 +25%", element = 0 },
  { name = "샘물 대운", text = "회복 +30%", element = 4 },
  { name = "바람 대운", text = "걸음 +6%", element = 0 },
}

local floor, min, max, sqrt, cos, sin, pi = math.floor, math.min, math.max, math.sqrt, math.cos, math.sin, math.pi
local function round(x) return floor(x + .5) end

-- 오행 상극(전통): 목극토·토극수·수극화·화극금·금극목
function R.beats(a, b) return (a + 2) % 5 == b end
-- 게임 효과(2026-12-31 사용자 결정): 주는 피해는 강한 속성 2배, 약한 속성 10분의 1. a: 때리는 쪽 오행, b: 맞는 쪽 오행
-- 때릴 때만 있다. 맞을 때는 오행과 상관없이 같은 피해(2026-12-31 사용자 결정)
R.STRONG, R.WEAK = 2, .1
function R.relation(a, b) return R.beats(a, b) and 1 or R.beats(b, a) and -1 or 0 end   -- 1 강함 · 0 관련 없음 · -1 약함
function R.elementRate(a, b)
  local k = R.relation(a, b)
  return k > 0 and R.STRONG or k < 0 and R.WEAK or 1
end

-- ── 동물 칸(사용자 결정 2026-12-28) ──
-- 화면 밑 칸: 1번째 칸 = 내가 움직이는 동물, 2~6번째 칸 = 소환 동물 5마리(내 머리 둘레에 가만히 떠 있는 작은 요정, R.palSpot).
-- 칸은 내 레벨로 하나씩 열린다. 명식판을 돌리면 네 기둥 지지(띠 동물)의 조각을 얻고, 조각으로 동물마다 레벨을 올린다.
-- 같은 동물의 같은 등급은 한 칸에만 쓴다(2026-12-31 사용자 결정). 등급이 다르면 같은 동물도 함께 넣는다(자형이 생길 수 있다).
R.TEAM = 6
R.TEAM_OPEN = { 1, 5, 15, 25, 35, 45 }               -- 칸마다 열리는 내 레벨(2027-01-02 사용자 결정, 전에는 5·10·15·20·25)
-- 신수도 칸에 넣는다(2027-01-01 사용자 요청, 대장 칸에도: 2027-01-01 사용자 결정). 칸에는 동물 번호 12~19로 적는다: 11 + R.HOLY 번호. 등급 자리는 언제나 R.HOLY_GRADE
R.HOLY_GRADE = 5
function R.holyOf(a) return a and a > 11 and a - 11 or nil end                          -- 칸 번호 → R.HOLY 번호(십이지면 nil)
function R.element(a) return a > 11 and R.HOLY[a - 11].element or G.branchElement(a) end   -- 십이지·신수의 오행 0~4
function R.nameOf(a) return a > 11 and R.HOLY[a - 11].name or G.animalNames[a + 1] end
function R.levelOf(g, a, t) if a > 11 then return g.hlv[a - 11] end return g[R.LV[t]][a + 1] end
function R.rankOf(g, a, t) return a > 11 and 0 or g[R.RANK[t]][a + 1] end                 -- 신수는 승급이 없다
function R.teamOpen(g)
  local n = 0
  for k = 1, R.TEAM do if g.level >= R.TEAM_OPEN[k] then n = k end end
  return n
end
-- 소환 동물끼리의 지지 관계(전통 이름)마다 효과 하나(게임 효과, 2026-12-29 사용자 요청: 관계마다 효과를 하나씩).
-- 삼합(세 지지가 한 오행으로 모임) = 그 오행 속성 공격력 +50% · 방합(같은 계절 셋) = 부하 스킬 쿨타임 -20%
-- 육합(두 지지의 짝) = 쌍마다 최대 체력 +10% · 충(정면으로 부딪침) = 쌍마다 치명타 확률 +8%p
-- 형(형벌) = 쌍마다 받는 피해 +10% · 자형(같은 지지 둘) = 쌍마다 체력 회복 -20%
R.SYNERGY = { trio = .5, season = .2, pair = .1, clash = .08, punish = .1, self = .2 }
-- 육합·방합은 전투에서 일단 뺐다(2026-12-31 사용자 결정). true로 바꾸면 돌아온다.
R.SYNERGY_ON = { pair = false, season = false }
R.TRIO_ELEMENT = { 0, 1, 3, 4 }   -- G.trios 순서: 亥卯未 목국 · 寅午戌 화국 · 巳酉丑 금국 · 申子辰 수국
function R.teamBonus(g)
  local t, has = g.team, {}
  local s = g.synergy or { pairs = {}, count = {} }
  for k in pairs(s.count) do s.count[k] = 0 end
  for i = #s.pairs, 1, -1 do s.pairs[i] = nil end
  local c = s.count
  s.trio = s.trio or {}
  for e = 1, 5 do s.trio[e] = 0 end
  local function add(kind, i, j)
    c[kind] = (c[kind] or 0) + 1
    if i then s.pairs[#s.pairs + 1] = { i, j, kind } end
  end
  for i = 2, R.TEAM do
    local a = t[i]
    if a and a >= 0 and a < 12 then                -- 신수는 지지 관계를 맺지 않는다
      has[a] = true
      for j = 2, i - 1 do
        local b = t[j]
        if b and b >= 0 and b < 12 then
          if G.sixPair(a, b) then if R.SYNERGY_ON.pair then add("pair", i, j) end     -- 꺼도 巳申이 형으로 바뀌지 않게 여기서 거른다
          elseif G.clash(a, b) then add("clash", i, j)
          elseif G.selfPunish(a, b) then add("self", i, j)
          elseif G.punish(a, b) then add("punish", i, j) end
        end
      end
    end
  end
  for n = 1, 4 do
    local tr, se = G.trios[n], G.seasons[n]
    if has[tr[1]] and has[tr[2]] and has[tr[3]] then add("trio"); s.trio[R.TRIO_ELEMENT[n] + 1] = 1 end
    if R.SYNERGY_ON.season and has[se[1]] and has[se[2]] and has[se[3]] then add("season") end
  end
  g.synergy = s
  return s
end
-- 드는 조각: 0 → 1(얻기)은 2개. 십이지는 얻을 때만 쓰고(2027-01-03, 레벨은 사냥 경험치로), 신수는 아래 표대로 레벨도 조각으로 올린다. 그다음은 5개 단위로, 초반 5·10·15 → 35레벨 90 → 65레벨 350쯤.
-- 초반은 로그로 빨리 오르다 느려지고, 뒤로 갈수록 거듭제곱으로 점점 크게 는다(100레벨 1035)
function R.shardNeed(lv)
  if lv < 1 then return 2 end
  return 5 * floor((5 + 7.2 * math.log(lv) + .00435 * lv ^ 2.68) / 5 + .5)
end
-- 등급 성장(2026-12-30 사용자 결정): 능력 배율 = 시작값 × (1 + 성장 × (레벨 - 1)), 레벨 한도 없음.
-- 같은 레벨이면 높은 등급이 언제나 세다. 초반에는 조각이 흔한 낮은 등급이 레벨 차이로 앞선다
R.GRADE_BASE = { 1, 1.1, 1.2, 1.3, 1.3 }            -- 다섯째 = 신수(바탕은 영수와 같고, 신수마다 R.HOLY의 atk를 곱한다)
R.GRADE_GROW = { .1, .13, .17, .22, .22 }
-- 새끼 보상(2026-12-31 사용자 요청): 새끼는 스킬이 없어서, 다른 등급이 스킬을 여는 10·20·30레벨에 그 새끼의 공격·체력이 +10%씩(모두 +30%).
-- 30레벨을 다 받아도 같은 레벨 성체보다는 약하다(같은 레벨이면 높은 등급이 언제나 세다는 규칙 그대로)
R.CUB_BONUS, R.CUB_STEP = { 10, 20, 30 }, .1
function R.cubMult(lv) return 1 + R.CUB_STEP * max(0, min(#R.CUB_BONUS, floor(lv / 10))) end
function R.gradeMult(t, lv) return R.GRADE_BASE[t] * (1 + R.GRADE_GROW[t] * (max(1, lv) - 1)) * (t == 1 and R.cubMult(lv) or 1) end   -- 공격·체력 배율
-- 대장(1번째 칸)·부하(2~6번째 칸) (2026-12-31 사용자 결정): 동물의 공격력·체력·스킬은 어디에 놓아도 같고, 자리가 쓰는 비율을 정한다.
-- 대장 100%, 부하 20%(공격은 대장이 때릴 때마다 함께, 체력은 내 체력에 보탠다). 부하 다섯 = 대장 하나라 피해가 반반
R.PAL_SHARE = .2
-- 부하의 공격 간격(초, 2027-01-01 사용자 결정): 부하마다 자기 공격속도와 쿨타임이 있다. 대장이 느리든 빠르든 그대로이고, 기본 간격(R.BITE_COOL)과 크게 다르지 않다.
-- 날쌘 동물이 조금 빠르고, 호랑이(느리고 세게)가 가장 느리다. 느린 만큼 한 대가 세서 초당 피해는 모두 같다
R.EASE = 1.1                     -- 모든 동물(대장·소환 동물·신수)의 공격 간격을 이만큼 늘린다(2027-01-02 사용자 결정 "공격속도 조금씩만 낮추자"). 한 대의 세기는 그대로라 평타의 초당 피해가 9% 준다
R.PAL_COOL = { [0] = .5, .6, .66, .51, .57, .56, .52, .58, .54, .55, .53, .59, .57, .53, .51, .63, .56, .54, .58, .61 }   -- 열셋째부터 신수(청룡·주작·백호·현무·봄·여름·가을·겨울)
for a = 0, #R.PAL_COOL do R.PAL_COOL[a] = R.PAL_COOL[a] * R.EASE end
-- 쉬다가 싸움을 시작할 때(쿨타임이 모두 끝나 있을 때)는 대장과 거의 같이 때린다. 동물마다 이만큼(초)만 늦다: 날쌘 동물이 먼저
R.PAL_LAG = { [0] = 0, .11, .07, .01, .08, .06, .02, .09, .04, .05, .03, .1, .045, .025, .015, .105, .055, .035, .075, .095 }
-- 레벨 보너스(2026-12-30 사용자 결정): 5 체력 · 15 공격 · 25 회복 · 35 보스·대인 · 45 주문력, 50레벨마다 되풀이(55 체력, 65 공격 …)
-- 한 번에 +5%, 그 동물 오행의 모든 동물에게. 같은 동물의 다른 등급 보너스는 따로 쌓인다
R.LV_BONUS = { 5, 15, 25, 35, 45 }
R.LV_BONUS_NAMES = { "체력", "공격", "회복", "방어", "부하" }   -- 다섯째 = 부하일 때 공격
R.LV_BONUS_STEP, R.LV_BONUS_CYCLE = .05, 50
function R.levelBonusCount(lv, k)
  local m = R.LV_BONUS[k]
  return lv >= m and floor((lv - m) / R.LV_BONUS_CYCLE) + 1 or 0
end
function R.nextLevelBonus(lv)          -- 다음 보너스 레벨과 종류
  local best, kind = math.huge, 1
  for k = 1, 5 do
    local m = R.LV_BONUS[k]
    local n = lv < m and m or m + (floor((lv - m) / R.LV_BONUS_CYCLE) + 1) * R.LV_BONUS_CYCLE
    if n < best then best, kind = n, k end
  end
  return best, kind
end
-- out[e][k]: 오행 e(1~5)의 보너스 k(1~5) 배율. 12동물 × 4등급 레벨을 다 더한다
function R.levelBonus(g, out)
  out = out or {}
  for e = 1, 5 do out[e] = out[e] or {}; for k = 1, 5 do out[e][k] = 0 end end
  for h = 1, 8 do                                 -- 신수도 똑같이 5·15·25·35·45레벨에 그 오행 보너스
    local lv, o = g.hlv and g.hlv[h] or 0, out[R.HOLY[h].element + 1]
    if lv > 0 then for k = 1, 5 do o[k] = o[k] + R.levelBonusCount(lv, k) end end
  end
  for a = 0, 11 do
    local o = out[G.branchElement(a) + 1]
    for t = 1, 4 do
      local lv = g[R.LV[t]][a + 1]
      if lv > 0 then for k = 1, 5 do o[k] = o[k] + R.levelBonusCount(lv, k) end end
    end
  end
  for e = 1, 5 do for k = 1, 5 do out[e][k] = 1 + R.LV_BONUS_STEP * out[e][k] end end
  return out
end
-- 동물 고유 스킬(2026-12-30 사용자 결정): 새끼 0 · 성체 1 · 왕 2 · 영수 3개.
-- 10·20·30레벨에 하나씩 열리고, 40레벨부터 10레벨마다 첫째·둘째·셋째 … 차례로 한 단계 강화(스킬마다 5단계까지)
R.SKILL_COUNT = { 0, 1, 2, 3, 3 }               -- 신수도 영수처럼 3개(2027-01-01 사용자 결정)
R.SKILL_OPEN = { 10, 20, 30 }
R.SKILL_UP, R.SKILL_EVERY, R.SKILL_MAX = 40, 10, 5
-- 스킬은 쿨타임이 다 돌면 평타 대신 나간다(2027-01-02 사용자 결정, 전에는 5대마다 차례로). 쿨타임은 skillcool.lua
-- 피해 = 그 자리의 평타 × 배율(첫째·둘째·셋째) + 강화 한 단계마다 +.3. 모양은 오행으로: 목·금 한 상대, 화·토·수 둘레까지(임시)
R.SKILL_POWER, R.SKILL_STEP, R.SKILL_WIDE = { 2.5, 3, 3.5 }, .3, 100
-- 왕·영수의 스킬 한 방에 곱하는 값(2027-01-02 사용자 결정 "스킬 한방 피해를 낮춰줘"): 쿨타임으로 바꾸며 스킬을 더 자주 써서 세진 만큼 낮춰, 동물마다 쿨타임 전의 초당 피해로 되돌린다. 쿨타임은 그대로
-- 오래 남는 스킬 때문에 다음 스킬을 늦게 쓰는 동물은 깎지 않는다(1). 쥐 왕만 올린다: 응원(4초)이 끝날 때까지 기다리느라 왕 가운데 혼자 약해져서
R.SKILL_CUT = {
  [3] = { [0] = 1.6, .83, .78, .8, .87, 1, .95, .83, .8, .76, .83, .79 },
  [4] = { [0] = .84, 1, .63, .96, .76, 1, 1, .73, .85, .6, 1, 1 },
}
function R.skillPower(k, step, a, t) return (R.SKILL_POWER[k] + R.SKILL_STEP * step) * (R.SKILL_CUT[t] and R.SKILL_CUT[t][a] or 1) end
-- out[k] = -1 잠김(그 등급에 없거나 아직), 0~5 강화 단계
function R.skills(t, lv, out)
  out = out or {}
  local n = R.SKILL_COUNT[t]
  local ups = lv >= R.SKILL_UP and floor((lv - R.SKILL_UP) / R.SKILL_EVERY) + 1 or 0
  for k = 1, 3 do
    if k > n or lv < R.SKILL_OPEN[k] then out[k] = -1
    else out[k] = min(R.SKILL_MAX, ups >= k and floor((ups - k) / n) + 1 or 0) end
  end
  return out
end
local skillBuf = {}
-- 신수 스킬(2027-01-01 사용자 결정): 여는 레벨·강화는 동물과 같다. 청룡·주작·백호·현무는 쿨타임마다 나가는 센 공격, 계절 동물은 팀에 있는 동안 늘 켜진 버프(R.HOLY의 skills)
function R.holyPower(h, k, step) return R.HOLY[h].skills[k].power + R.HOLY_STEP * step end          -- 공격 스킬 배율
function R.holyBuff(h, k, step) return R.HOLY[h].skills[k].buff * (1 + R.HOLY_BUFF_STEP * step) end   -- 버프 크기(비율)
-- 팀에 있는 계절 동물의 버프를 종류마다 더한다
R.BUFFS = { "all", "lead", "pal", "hp", "regen", "crit", "critDamage", "guard", "evade", "boss", "haste", "palSkill" }
function R.holyBuffs(g, out)
  out = out or {}
  for i = 1, #R.BUFFS do out[R.BUFFS[i]] = 0 end
  for slot = 1, R.TEAM do                          -- 대장이어도 버프는 똑같이
    local h = R.holyOf(slot == 1 and g.animal or g.team[slot])
    local d = h and R.HOLY[h]
    if d and d.season and g.hlv[h] > 0 then
      out.all = out.all + R.HOLY_AURA
      R.skills(R.HOLY_GRADE, g.hlv[h], skillBuf)
      for k = 1, 3 do if skillBuf[k] >= 0 then out[d.skills[k].kind] = out[d.skills[k].kind] + R.holyBuff(h, k, skillBuf[k]) end end
    end
  end
  return out
end
-- 어느 스킬이 언제 나가는가(쿨타임)와 전투력용 평균은 skillcool.lua
-- 소환 동물 오행 보너스: 같은 오행 소환 동물이 n마리면 그 오행 속성 공격력 +10%×n(n+1)/2 (1 → 10%, 3 → 60%, 5 → 150%)
function R.elementBonus(n) return .1 * n * (n + 1) / 2 end
-- 셋 모임(2026-12-31 사용자 결정): 대장까지 세어 같은 오행이 3마리 이상이면 그 오행 피해가 통째로 2배. 등급이 다른 같은 동물도 센다
R.SET_NEED, R.SET_POWER = 3, 2
function R.setRate(n) return n >= R.SET_NEED and R.SET_POWER or 1 end
-- 음양 짝(2026-12-31, 사용자가 맡김: 토의 충에 맞서는 다른 오행 보상): 목(寅卯)·화(午巳)·금(申酉)·수(子亥)는 양 동물 하나·음 동물 하나뿐이다.
-- 그 둘이 대장·부하 어디든 함께 있으면 그 오행 피해 ×1.6. 토(丑辰未戌)는 같은 오행 안의 충(丑未·辰戌)으로 치명타가 오르니 받지 않는다.
-- 전통: 같은 오행의 양·음 지지는 그 계절이 가장 왕성한 두 달(寅卯 봄 …)이다. 이름 붙은 관계는 아니고 효과는 게임이 정했다
R.YINYANG_POWER = 1.6
function R.yinYangPair(g, e)          -- e: 오행 번호 + 1. 팀에 그 오행의 양·음 동물이 다 있나
  if e == 3 then return false end
  local yang, yin = false, false
  for k = 1, R.TEAM do
    local a = k == 1 and g.animal or g.team[k]
    if a and a >= 0 and a < 12 and G.branchElement(a) + 1 == e then if G.isYang(a) then yang = true else yin = true end end
  end
  return yang and yin
end
-- 등급(2026-12-30 사용자 결정): 새끼·성체·왕·영수는 따로 열고 따로 레벨을 올리는 별개의 동물. 조각도 등급마다 따로.
-- g.shards·g.alv = 새끼, shards2·alv2 = 성체, shards3·alv3 = 왕, shards4·alv4 = 영수(동물 12칸씩)
R.SH = { "shards", "shards2", "shards3", "shards4" }
R.LV = { "alv", "alv2", "alv3", "alv4" }
R.AXP = { "axp", "axp2", "axp3", "axp4" }          -- 그 레벨에서 모은 경험치(2027-01-03)
-- ── 승급(2026-12-31 사용자 결정): 등급마다 따로. 35레벨부터 10레벨마다 세 번씩 — 35에서 1·2·3, 45에서 4·5·6, 55에서 7·8·9 … 95에서 19·20·21 ──
-- 그 세 번을 다 해야 다음 레벨로 오른다. 동물 레벨은 100까지. 드는 것(그 등급 조각 + 승급석)과 오르는 힘은 임시 수치
R.RANK = { "rank1", "rank2", "rank3", "rank4" }
R.MAX_ALV = 100
R.RANK_FROM, R.RANK_EVERY, R.RANK_EACH, R.RANK_GROW = 35, 10, 3, .03
R.RANK_STEPS = {}                     -- [n번째 승급] = { level = 열리는 레벨, shards, stones }
for n = 1, (floor((R.MAX_ALV - R.RANK_FROM) / R.RANK_EVERY) + 1) * R.RANK_EACH do
  local k = floor((n - 1) / R.RANK_EACH) + 1          -- 몇 번째 관문(1 = 35레벨)
  R.RANK_STEPS[n] = { level = R.RANK_FROM + (k - 1) * R.RANK_EVERY, shards = 15 * k, stones = k }
end
function R.rankMult(n) return 1 + R.RANK_GROW * n end     -- 힘(공격·체력·소환 스킬)에 곱한다: 승급 한 번에 +3%
function R.rankNeed(lv)               -- lv에서 다음 레벨로 오르려면 끝내야 하는 승급 수
  if lv < R.RANK_FROM then return 0 end
  return min(#R.RANK_STEPS, (floor((lv - R.RANK_FROM) / R.RANK_EVERY) + 1) * R.RANK_EACH)
end
-- 레벨업이 승급을 기다리고 있나
function R.rankBlocked(g, a, t) return g[R.RANK[t]][a + 1] < R.rankNeed(g[R.LV[t]][a + 1]) end
function R.canPromote(g, a, t)
  local s = R.RANK_STEPS[g[R.RANK[t]][a + 1] + 1]
  return s ~= nil and g[R.LV[t]][a + 1] >= s.level and g[R.SH[t]][a + 1] >= s.shards and g.stones >= s.stones
end
function R.slotRank(g, k)             -- 그 칸 동물·등급의 승급 단계
  local t = R.slotGrade(g, k)
  return t > 0 and R.rankOf(g, g.team[k], t) or 0
end
-- 신수마다 다른 공격 배율(십이지는 1). 대장일 때는 따로: 사신 R.HOLY_LEAD배, 계절 신수는 혼자서도 싸울 수 있게 십이지만큼
R.HOLY_LEAD = 1.4
function R.holyAtk(a, lead)
  if a < 12 then return 1 end
  local d = R.HOLY[a - 11]
  return lead and (d.season and 1 or R.HOLY_LEAD) or d.atk
end
-- 동물 창 숫자: 그 동물을 내 동물로 쓸 때의 기본 공격·체력(명식·흡수·장신구 빼고)과 전투력(공격 × 8 + 체력, 보기용)
function R.animalPower(g, a, t, lv, rank)
  local m = 1.088 ^ (g.level - 1) * R.gradeMult(t, lv) * R.rankMult(rank)
  local hl = g.stats.lvBonus[R.element(a) + 1]
  local atk, hp = 7 * m * hl[2] * R.holyAtk(a, true), 90 * m * hl[1] * (a == 1 and R.OX_HP[1] or 1)
  return atk, hp, atk * 8 + hp
end
-- 동물 레벨이 lv에 닿으면 얻는 것: "bonus", 종류 번호 · "cub"(새끼 공격·체력) · "open", 스킬 번호 · "up", 스킬 번호, 단계(없으면 nil)
function R.milestone(t, lv)
  if lv > R.MAX_ALV then return nil end
  if lv % 10 == 5 then return "bonus", floor(lv % R.LV_BONUS_CYCLE / 10) + 1 end
  if t == 1 then return lv >= 10 and lv % 10 == 0 and lv <= R.CUB_BONUS[#R.CUB_BONUS] and "cub" or nil end   -- 새끼는 스킬 대신
  local n = R.SKILL_COUNT[t]
  if lv < 1 or lv % 10 ~= 0 then return nil end
  if lv < R.SKILL_UP then
    if lv / 10 <= n then return "open", lv / 10 end
    return nil
  end
  local u = (lv - R.SKILL_UP) / R.SKILL_EVERY
  local k, step = u % n + 1, floor(u / n) + 1
  if step > R.SKILL_MAX then return nil end
  return "up", k, step
end
function R.grade(g, a)       -- 동물 a(0~11)의 가진 가장 높은 등급(없으면 0)
  for t = 4, 1, -1 do if g[R.LV[t]][a + 1] > 0 then return t end end
  return 0
end
function R.alevel(g, a)      -- 그 동물의 가장 높은 등급 레벨(능력·크기는 이것으로)
  local t = R.grade(g, a)
  return t > 0 and g[R.LV[t]][a + 1] or 0
end
function R.tier(level)       -- 옛 저장 옮기기용: 옛 동물 레벨 → 등급
  for t = 4, 1, -1 do if level >= R.EVOLVE[t] then return t end end
  return 1
end
-- 칸마다 쓰는 등급(2026-12-30 사용자 결정): g.tgrade[k] = 1~4. 그 등급을 안 가졌으면 가진 가장 높은 등급. 빈 칸은 0
function R.slotGrade(g, k)
  local a = g.team[k]
  if not a or a < 0 then return 0 end
  if a > 11 then return g.hlv[a - 11] > 0 and R.HOLY_GRADE or 0 end
  local t = g.tgrade and g.tgrade[k] or 0
  if t >= 1 and t <= 4 and g[R.LV[t]][a + 1] > 0 then return t end
  return R.grade(g, a)
end
function R.usedAt(g, a, t)            -- 동물 a의 등급 t를 이미 쓰는 칸(없으면 nil)
  for k = 1, R.TEAM do if g.team[k] == a and R.slotGrade(g, k) == t then return k end end
end
function R.slotLevel(g, k)           -- 그 칸 동물의 그 등급 레벨
  local t = R.slotGrade(g, k)
  return t > 0 and R.levelOf(g, g.team[k], t) or 0
end
function R.heroTier(g) return math.max(1, R.slotGrade(g, 1)) end   -- 내 동물(1번째 칸)의 등급
-- 내 동물 크기(화면 px 기준값): 단계마다 20씩, 단계 안에서도 레벨 따라 조금씩 큰다. 밑 표시 타원·소환 오각형도 이 크기를 따른다
function R.heroSize(g)
  local t = min(4, R.heroTier(g))                   -- 신수는 영수만큼
  return 108 + (t - 1) * 20 + 20 * min(1, (R.slotLevel(g, 1) - 1) / 30)
end
-- 다음 레벨까지 경험치. 2026-12-31 사용자 결정: 2~3시간 열심히 해야 30레벨. 모의: 던전 없이 약 3시간, 하루 던전을 다 돌면 약 2시간 10분
R.EXP_SLOW = .85
function R.expNeed(level) return round(14 * 1.2 ^ (level - 1) * (1 + R.EXP_SLOW * (level - 1))) end
local function oldPillarCost(level) return round(25 * 1.6 ^ level) end   -- 옛 저장 돌려주기용

-- 명식 보너스. 아직 세우지 않은 기둥은 -1
function R.handBonus(hand)
  local letters, built = { 0, 0, 0, 0, 0 }, {}
  local resonance, bad = 0, 0
  for i = 1, 4 do
    local c = hand[i]
    if c >= 0 then
      local s, b = G.stemElement(c) + 1, G.branchElement(c) + 1
      letters[s] = letters[s] + 1
      letters[b] = letters[b] + 1
      if G.resonates(c) then resonance = resonance + 1 end
      for _, o in ipairs(built) do if G.clash(c, o) or G.selfPunish(c, o) then bad = bad + 1 end end
      built[#built + 1] = c
    end
  end
  -- 삼합·방합 보너스는 없앴다(2026-12-30 사용자 결정). 전통 개념 표는 ganji.lua G.combo에 남겨 둔다
  local all = 1 + .1 * resonance - .05 * bad
  return { letters = letters, resonance = resonance, bad = bad, combo = -1, all = all }
end

R.EARTH_REGEN = .01  -- 토 100 = 초당 체력 회복 +1 (2027-01-01 사용자 요청 "회복이 너무 빠르다": 전 토 10 = +1. 다 차는 데 20~40초 → 1분 40초쯤)
-- ── 먹은 오행(2026-12-31 사용자 결정: 다섯을 골고루 올려야 강해지고, 서로 물고 물린다) ──
-- 하나, 먹은 오행 1 = 그 오행 동물의 공격 +R.EAT_OWN(대장·부하 모두). 금 동물로 목 몬스터를 잡으면 목 동물이 세지고 → 토 → 수 → 화 → 금 → 다시 목.
-- 둘, 오행마다 다른 능력: 목 최대 체력 · 화 대장 공격 · 토 회복 · 금 방어 · 수 부하 공격. 보스 피해와 치명타는 장신구로만(사용자 결정).
-- 셋, 조화 = 다섯 중 가장 낮은 오행. 조화 1 = 모든 동물 공격 +R.EAT_LOW, 최대 체력 +R.EAT_HP.
-- 넷, 한 오행은 가장 낮은 오행의 R.EAT_OVER배(+R.EAT_SPARE)까지만 힘이 된다. 넘친 만큼은 잠겼다가 낮은 오행을 채우면 풀린다(없어지지 않는다).
-- 2027-01-01 사용자 요청 "오행 능력치 다 낮춰줘": 모두 절반(전 .4·.2·.4·1, 금 .1)
R.EAT_OWN, R.EAT_ALL, R.EAT_LOW = .2, .1, .2
R.EAT_HP = .5                          -- 목 1과 조화 1이 올리는 최대 체력
R.EAT_OVER, R.EAT_SPARE = 1.5, 30
R.METAL_ARMOR = .05                   -- 금 20 = 방어 1. 맞는 피해 = 공격 × 공격 ÷ (공격 + 방어): 아무리 올려도 0이 되지 않는다
-- out = 힘이 되는 양 다섯, out.low = 가장 낮은 오행(1~5), out.min = 그 양(조화), out.cap = 힘이 되는 한도
function R.eaten(absorb, out)
  out = out or {}
  local low = 1
  for i = 2, 5 do if absorb[i] < absorb[low] then low = i end end
  out.low, out.min, out.cap = low, absorb[low], floor(absorb[low] * R.EAT_OVER) + R.EAT_SPARE
  for i = 1, 5 do out[i] = min(absorb[i], out.cap) end
  return out
end
-- 속성 공격력(2027-01-01 사용자 요청): 잡으면 **그 몬스터를 이기는 오행**의 속성 공격력이 오르는 몬스터가 있다.
-- 몬스터 하나는 오행 능력치와 속성 공격력 가운데 하나만 준다(e.gift, 2027-01-01 사용자 결정). 반반이고, 어느 쪽인지는 머리 위 아이콘으로 보인다.
-- 화 몬스터는 보통 수 동물로 잡으니 수 공격력이 는다. 1 = 그 속성 피해 +R.POWER_PER(50마다 +1%). 대장·부하·스킬 모두에 곱하고, 잠기는 한도가 없다
R.POWER_PER = .0002
function R.winner(e) return (e + 3) % 5 end        -- 오행 e를 이기는 오행(0~4)
function R.powerMult(n) return 1 + R.POWER_PER * n end
function R.armor(damage, def) return damage * damage / (damage + def) end
function R.refresh(g)
  local hb = R.handBonus(g.hand)
  local L, f, s = hb.letters, g.fortunes, g.stats
  local A = R.eaten(g.absorb, s.eat)                             -- 힘이 되는 만큼만(넘치면 잠김)
  s.eat = A
  local base = 1.088 ^ (g.level - 1) * hb.all                    -- 사냥 레벨 × 명식
  local lead = R.gradeMult(R.heroTier(g), R.slotLevel(g, 1)) * R.rankMult(R.slotRank(g, 1))   -- 대장 동물 배율
  local lb = R.levelBonus(g, s.lvBonus)                          -- 레벨 보너스: 대장 오행 것을 내 능력에, 부하는 부하 오행 것(다섯째)을
  s.lvBonus = lb
  local own = R.element(g.animal) + 1                            -- 대장 오행
  local hl = lb[own]
  -- 흡수한 오행(2026-12-30 사용자 결정: 바로 알아보게 고정 수치로 더한다): 목 1 = 최대 체력 +R.EAT_HP,
  -- 토 1 = 초당 회복 +R.EARTH_REGEN. 화·금·수는 R.EAT_*·R.METAL_ARMOR(2026-12-31). 명식 글자는 배율로 같은 능력을 돕는다
  -- 2026-12-31: 화 = 대장 공격, 수 = 부하 공격. 대장 한 대 = (기본 + 화) × 대장 배율, 부하 한 대 = (기본 + 수) × 그 동물 배율 × 20%
  s.atk = (7 * base * (1 + .06 * L[2]) * (1 + .2 * f[1]) * hl[2] + R.EAT_ALL * A[2] + R.EAT_OWN * A[own] + R.EAT_LOW * A.min) * lead * R.holyAtk(g.animal, true)
  s.spell = 7 * base * (1 + .06 * L[5]) + R.EAT_ALL * A[5] + R.EAT_LOW * A.min      -- 부하 공격의 바탕(동물 배율 전). 여기에 그 부하의 오행을 먹은 만큼 더한다
  s.palAtk = s.palAtk or {}
  s.palSum = 0
  local body = lead * hl[1] * (g.animal == 1 and R.OX_HP[1] or 1)      -- 체력: 대장 100% + 부하마다 20%
  for k = 2, R.TEAM do
    local a = g.team[k]
    if a and a >= 0 then
      local m, b = R.gradeMult(max(1, R.slotGrade(g, k)), R.slotLevel(g, k)) * R.rankMult(R.slotRank(g, k)), lb[R.element(a) + 1]
      s.palAtk[k] = (s.spell + R.EAT_OWN * A[R.element(a) + 1]) * m * R.holyAtk(a) * b[5] * R.PAL_SHARE
      s.palSum = s.palSum + s.palAtk[k]
      body = body + m * b[1] * R.PAL_SHARE * (a == 1 and R.OX_HP[2] or 1)
    else s.palAtk[k] = 0 end
  end
  s.hp = 90 * base * (1 + .06 * L[1]) * (1 + .2 * f[2]) * body
  s.pouch = round(40 * 1.1 ^ (g.level - 1) * 4 ^ (g.era - 1))   -- 호리병 크기: 가득 차면 저절로 담긴다
  s.speed = R.WALK * (1 + .06 * min(f[6], 5)) * R.stride(g.animal, R.heroTier(g))
  -- 초당 최대 체력 비율(토 배율 전). 3초 동안 안 맞으면 2배. 걸으며 다 차는 데 약 2분 47초(2026-12-30 사용자 요청: 8배 느리게), 쉼터는 그대로 빠름
  s.regen = .003 * (1 + .3 * f[5])
  s.regenSpeed = (1 + .1 * L[3]) * hl[3]                        -- 회복 배율(명식 토 글자)
  s.regenFlat = R.EARTH_REGEN * A[3]                            -- 흡수한 토: 초당 고정 회복
  local syn = g.synergy or R.teamBonus(g)
  local c = syn.count
  s.hp = s.hp * (1 + R.SYNERGY.pair * (c.pair or 0)) + R.EAT_HP * (A[1] + A.min)                         -- 육합, 흡수한 목은 그대로 더한다
  s.regenSpeed = s.regenSpeed * max(.2, 1 - R.SYNERGY.self * (c.self or 0))        -- 자형
  s.guard0 = 1 + R.SYNERGY.punish * (c.punish or 0)             -- 받는 피해 배율(형). 장신구 옥패가 더 줄인다
  s.critBase = .15 + R.SYNERGY.clash * (c.clash or 0)           -- 치명타 확률(충). 장신구 가락지가 더한다
  s.palCut = max(.4, 1 - R.SYNERGY.season * (c.season or 0))    -- 방합: 부하 스킬의 쿨타임 배율
  s.same = s.same or {}                                         -- 오행마다 팀에 있는 마리 수(대장 포함)
  s.element = s.element or {}                                   -- 오행 속성 공격력 배율: 삼합 + 같은 오행 소환 동물 수
  for e = 1, 5 do
    local n = 0
    for k = 2, R.TEAM do local a = g.team[k]; if a and a >= 0 and R.element(a) + 1 == e then n = n + 1 end end      -- 신수도 제 오행 1마리로 센다
    s.same[e] = n + (own == e and 1 or 0)
    s.element[e] = (1 + R.SYNERGY.trio * syn.trio[e] + R.elementBonus(n)) * R.setRate(s.same[e])
    s.yinyang = s.yinyang or {}
    s.yinyang[e] = R.yinYangPair(g, e)
    if s.yinyang[e] then s.element[e] = s.element[e] * R.YINYANG_POWER end
  end
  s.natal = R.natalCounts(g.natal, s.natal)                     -- 타고난 명식 글자: 그 오행 동물 공격력·주문력 ×1.01씩 곱
  for e = 1, 5 do s.element[e] = s.element[e] * R.natalMult(s.natal[e]) * R.powerMult(g.power[e]) end
  s.def = R.METAL_ARMOR * A[4] * (1 + .06 * L[4]) * hl[4]        -- 금: 방어(명식 금 글자·레벨 보너스 넷째도)
  s.bossDamage = 1                                              -- 보스·대인 피해는 장신구(은장도)로만 오른다(2026-12-31 사용자 결정)
  Gear.apply(g, s)                                              -- 장신구: 치명타 확률·치명타 피해(기본 2배에 더함)·회피·명중·방어·보스 피해
  local B = R.holyBuffs(g, s.buff)                              -- 계절 동물 버프(장신구까지 다 더한 뒤에 얹는다)
  s.buff = B
  s.atk, s.hp, s.regenSpeed = s.atk * (1 + B.all) * (1 + B.lead), s.hp * (1 + B.hp), s.regenSpeed * (1 + B.regen)
  for k = 2, R.TEAM do s.palAtk[k] = s.palAtk[k] * (1 + B.all) * (1 + B.pal) end
  s.palSum = s.palSum * (1 + B.all) * (1 + B.pal)
  s.crit, s.critDamage = min(1, s.crit + B.crit), s.critDamage + B.critDamage
  s.guard, s.evade, s.bossDamage = s.guard * (1 - min(.5, B.guard)), s.evade + B.evade, s.bossDamage * (1 + B.boss)
  s.palHaste, s.palSkill = 1 + B.haste, 1 + B.palSkill          -- 부하 공격속도, 부하 스킬 피해
  s.haste = 1                                                   -- 공격속도(수에서 뺐다. 지금은 고정)
  s.gold, s.exp = 1 + .25 * f[3], 1 + .25 * f[4]
  g.bonus = hb
  g.hp = min(g.hp or s.hp, s.hp)
end

-- 타고난 명식(처음 시작할 때 고른 사주) 8글자를 오행으로 센다: 천간 오행 + 지지 오행. 모르는 기둥(-1)은 세지 않는다
-- 게임 효과(2026-12-30 사용자 결정): 글자 하나마다 그 오행 동물(내 동물 물기·소환 동물 주문)의 공격력·주문력 ×1.01(곱으로 쌓임)
R.NATAL_PER = .01
function R.natalMult(n) return (1 + R.NATAL_PER) ^ n end
function R.natalCounts(natal, out)
  out = out or {}
  for e = 1, 5 do out[e] = 0 end
  for i = 1, 4 do
    local c = natal and natal[i] or -1
    if c and c >= 0 then
      local a, b = G.stemElement(c) + 1, G.branchElement(c) + 1
      out[a], out[b] = out[a] + 1, out[b] + 1
    end
  end
  return out
end
-- 내 사주로 시작할 때의 재료. pillars: 연·월·일·시주(모르면 -1). 동물은 띠, 시작 섬은 일간 오행
-- date: 고른 생일 { 년, 월, 일, 시(0 자시 … 11 해시, -1 모름) }. 운세 창에 보여 주려고 이 기기의 저장에만 남긴다
-- sex: 1 남자, 2 여자, 0 모름(옛 저장). 대운의 방향을 정하는 데만 쓰고 능력치에는 영향이 없다
function R.birth(pillars, date, sex)
  return { sex = sex or 0, animal = G.branch(pillars[1]), date = date, home = G.stemElement(pillars[3]) + 1, natal = { pillars[1], pillars[2], pillars[3], pillars[4] } }
end
-- start: R.birth() 결과, 또는 동물 번호만(그 동물 지지의 오행 섬에서 시작)
function R.new(start, draw)
  if type(start) == "number" then start = { animal = start, home = G.branchElement(start) + 1 } end
  local home = start.home
  local g = {
    animal = start.animal, home = home, island = M.TOWN, restAt = M.TOWN, spillAt = home,   -- 가운데 마을에서 시작(2026-12-30)
    born = start.natal and 1 or 0, natal = start.natal or { -1, -1, -1, -1 }, level = 1, clock = 0, exp = 0, gold = 0, pouch = 0, luck = 0, era = 1, pending = 0,
    x = M.HX, y = M.HY + 90, spill = 0, spillX = 0, spillY = 0, restX = M.HX, restY = M.HY + 90, opened = { 0, 0, 0, 0, 0 },
    pillars = { 0, 0, 0, 0 }, hand = { -1, -1, -1, -1 },
    absorb = { 0, 0, 0, 0, 0 }, power = { 0, 0, 0, 0, 0 }, beaten = { 0, 0, 0, 0, 0 },
    eaten = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }, fortunes = { 0, 0, 0, 0, 0, 0 },
    birth = start.date or { 0, 0, 0, -1 }, sex = start.sex or 0,
    team = { -1, -1, -1, -1, -1, -1 }, tgrade = { 0, 0, 0, 0, 0, 0 }, spins = 0,
    shards = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }, alv = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }, gradeV = 1, powerV = 1,
  }
  return R.start(g, draw)
end

-- 저장하지 않는 상태를 붙인다(새 게임·불러오기 공용)
function R.start(g, draw)
  g.draw, g.stats, g.events, g.arrows, g.choices = draw, {}, {}, {}, {}
  Gear.init(g)                            -- 장신구 칸·주문서·의뢰(옛 저장은 빈 칸)
  g.dun = nil                             -- 경험치 던전은 저장하지 않는다(중간에 끄면 끝)
  for t = 1, 4 do local k = R.RANK[t]; g[k] = g[k] or {}; for a = 1, 12 do g[k][a] = g[k][a] or 0 end end
  g.bite, g.calm, g.face, g.down = 0, 9, 1, 0
  g.pecks, g.fields, g.bombs, g.runT = {}, {}, {}, 0
  g.wall, g.wallT, g.door, g.iron = nil, nil, nil, nil
  -- 동물 칸 다듬기(옛 저장 포함): 1번째 칸은 언제나 내 동물. 없는 동물·겹친 동물·닫힌 칸은 비운다
  g.spins = g.spins or 0
  g.holy, g.hlv = g.holy or { 0, 0, 0, 0, 0, 0, 0, 0 }, g.hlv or { 0, 0, 0, 0, 0, 0, 0, 0 }      -- 신수·계절 동물 조각·레벨
  for t = 2, 4 do                                  -- 옛 저장(등급마다 따로): 조각은 모두 더하고 레벨은 가장 높은 것으로 한 단계에 합친다(2027-01-01)
    local s, l = g["holy" .. t], g["hlv" .. t]
    for h = 1, 8 do
      if s then g.holy[h], s[h] = g.holy[h] + s[h], 0 end
      if l then g.hlv[h], l[h] = max(g.hlv[h], l[h]), 0 end
    end
  end
  for h = 1, 8 do g.hlv[h] = min(g.hlv[h], R.MAX_ALV) end
  g.power = g.power or { 0, 0, 0, 0, 0 }
  if (g.powerV or 0) < 1 and g.power[1] + g.power[2] + g.power[3] + g.power[4] + g.power[5] == 0 then      -- 옛 저장: 지금까지 먹은 만큼 속성 공격력도 채워 준다
    for e = 0, 4 do g.power[R.winner(e) + 1] = g.absorb[e + 1] end
  end
  g.powerV = 1
  g.x, g.y = M.fixDen(g.island, g.x, g.y)
  if g.island == M.TOWN and not M.walk(M.TOWN, g.x, g.y) then g.x, g.y = M.homeAt(M.TOWN) end   -- 마을이 바뀌어 막힌 자리에 선 저장: 광장으로
  g.restAt = M.TOWN                                 -- 쓰러지면 언제나 가운데 마을에서 깬다(옛 저장의 섬 쉼터·옮기기 전 마을 자리도 여기서 고친다)
  g.restX, g.restY = M.homeAt(M.TOWN)
  g.opened = g.opened or { 0, 0, 0, 0, 0 }          -- 문지기를 잡아 켠 포탈(섬 1~5)
  for t = 2, 4 do
    local k, s = R.LV[t], R.SH[t]
    g[k], g[s] = g[k] or {}, g[s] or {}
    for a = 1, 12 do g[k][a], g[s][a] = g[k][a] or 0, g[s][a] or 0 end
  end
  for t = 1, 4 do local k = R.AXP[t]; g[k] = g[k] or {}; for a = 1, 12 do g[k][a] = g[k][a] or 0 end end
  if (g.gradeV or 0) < 1 then             -- 옛 저장: 동물 레벨 하나(레벨로 진화) → 등급마다 따로. 지난 등급은 다 채운 레벨, 지금 등급은 남은 레벨
    for a = 1, 12 do
      local old = g.alv[a]
      if old >= R.EVOLVE[2] then
        local top = R.tier(old)
        for t = 2, top do g[R.LV[t]][a] = t < top and R.EVOLVE[t + 1] - R.EVOLVE[t] or old - R.EVOLVE[top] + 1 end
        g.alv[a] = R.EVOLVE[2] - 1
      end
    end
    g.gradeV = 1
  end
  Tasks.init(g); R.Attend.init(g)
  if g.animal > 11 and g.hlv[g.animal - 11] < 1 then                 -- 안 가진 신수가 대장으로 적힌 저장: 가진 십이지로
    g.animal = 0
    for a = 11, 0, -1 do if R.grade(g, a) > 0 then g.animal = a end end
  end
  g.team[1] = g.animal
  if g.animal < 12 and R.grade(g, g.animal) < 1 then g.alv[g.animal + 1] = 1 end
  local open = R.teamOpen(g)
  for k = R.TEAM + 1, #g.team do g.team[k] = nil end        -- 옛 저장(8칸) → 6칸
  for k = 2, R.TEAM do
    local a = g.team[k] or -1
    if a < 0 or a > 19 or k > open or a > 11 and g.hlv[a - 11] < 1 or a < 12 and R.grade(g, a) < 1 then a = -1 end
    g.team[k] = a
  end
  g.tgrade = g.tgrade or {}                 -- 칸 등급: 옛 저장·새 게임은 가진 가장 높은 등급으로 정해 둔다
  for k = 1, R.TEAM do g.tgrade[k] = R.slotGrade(g, k) end
  for k = 2, R.TEAM do                      -- 옛 저장에서 겹친 칸: 같은 동물의 안 쓰는 등급으로 바꾸고, 없으면 비운다
    local a, t = g.team[k], g.tgrade[k]
    local first = a >= 0 and R.usedAt(g, a, t)
    if first and first < k then
      g.team[k], g.tgrade[k] = -1, 0
      if a < 12 then for n = 4, 1, -1 do if g.team[k] < 0 and g[R.LV[n]][a + 1] > 0 and not R.usedAt(g, a, n) then g.team[k], g.tgrade[k] = a, n end end end
    end
  end
  for k = R.TEAM + 1, #g.tgrade do g.tgrade[k] = nil end
  R.fixPresets(g)
  -- 옛 저장: 돈으로 올리던 기둥 레벨은 없앴다(2026-12-28) → 쓴 정기를 돌려준다. 빈 기둥에는 내 간지를 새긴다
  for i = 1, 4 do
    for lv = 0, g.pillars[i] - 1 do g.gold = g.gold + oldPillarCost(lv) end
    g.pillars[i] = 0
  end
  R.carve(g)
  g.pals = nil
  R.pals(g)
  R.refresh(g)
  g.hp = g.stats.hp
  R.populate(g)
  if g.pending > 0 then R.offerFortune(g) end
  return g
end

local function emit(g, kind, x, y, a, b, c) g.events[#g.events + 1] = { kind = kind, x = x, y = y, a = a, b = b, c = c } end   -- c: 맞은 상대(피해 숫자를 그 머리 위에 쌓는다)

-- ── 맵 채우기 ──
local KIND = {
  wild  = { hp = 1, atk = 1, gold = 1, exp = 1, size = 92, evade = 0 },
  -- 2026-12-31: 금의 보스 피해(1마다 +1%, 1시간이면 10배)를 없앤 만큼 체력을 낮춰 첫 신수를 잡는 때를 전과 비슷하게 맞췄다(우두머리 15 → 6, 신수 56 → 16)
  elite = { hp = 6, atk = 3, gold = 6, exp = 6, size = 150, evade = .1 },   -- 우두머리(중간보스): 2026-12-30 사용자 요청으로 체력 3배·공격 2배(전 5, 1.5)
  boss  = { hp = 16, atk = 4, gold = 25, exp = 25, size = 250, evade = .15 },  -- 신수: 같은 요청으로 체력 4배·공격 약 2.2배(전 14, 1.8)
  lone  = { hp = 4, atk = 1.5, gold = 5, exp = 5, size = 140, evade = .05 },   -- 혼자 다니는 센 요괴(천명록 적 그림, 2026-12-28)
  box   = { hp = 3, atk = 0, gold = 3, exp = 2, size = 90, evade = 0 },       -- 아이템 상자(2026-12-30): 움직이지·때리지 않음, 부수면 승급석 확률
}
-- 아이템 상자(2026-12-30 사용자 결정): 몬스터처럼 체력·오행(강약)·잡으면 오르는 능력치가 있고, 부수면 일정 확률로 승급석.
-- 섬마다 큰길을 따라 R.BOX_PER_ISLE개(멀수록 센 고리), 가운데 마을에 R.BOX_TOWN개. 3분 뒤 다시 나온다
R.BOX_PER_ISLE, R.BOX_TOWN, R.BOX_STONE, R.BOX_RESPAWN = 6, 5, .15, 180
-- 동물 몬스터 그림(천명록 적, 2026-12-29): 십이지 동물마다 18종(monsters/small·large/<동물>-01~18).
-- 고리마다 3종씩 맡는다: 1고리 01~03 … 6고리 16~18. e.monster = 0..17
R.MONSTER_KINDS = 18
function R.monsterLook(ring, draw) return min(R.MONSTER_KINDS - 1, (ring - 1) * 3 + draw(3)) end
R.HOLD = 1e9                                              -- 무리가 다 잡힐 때까지 쓰러진 채 기다림
function R.enemyStats(ring, kind, era)
  local d, k, e = ring - 1, KIND[kind], era - 1
  return 18 * 2.6 ^ d * k.hp * 14 ^ e, 3.4 * 2.35 ^ d * k.atk * 9 ^ e, 4 * 1.8 ^ d * k.gold * 4 ^ e, 4 * 1.9 ^ d * k.exp * 5 ^ e
end
-- 흡수량: 보통은 고리 번호(1~6), 요괴 3배, 우두머리 5배, 신수 25배
function R.absorbAmount(ring, kind) return ring * (kind == "boss" and 25 or kind == "elite" and 5 or kind == "lone" and 3 or kind == "box" and 2 or 1) end
-- 잡은 뒤 다시 나오기까지(사용자 결정 2026-12-28): 보통 무리 2분(먼 고리일수록 길게), 요괴 5분, 우두머리 20분, 신수 30분
-- 보통 동물은 무리마다 시계 하나: 무리를 모두 잡아야 시계가 돌기 시작하고, 다 되면 무리가 함께 나온다
-- 가운데 마을 몬스터(2026-12-30 사용자 요청으로 더 많이·더 세게): { 종류, 수, 세기·보상 배율, 가운데에서 거리 시작, 끝 }
-- 광장 가까이는 아주 약하고, 바깥으로 갈수록 세다. 맨 바깥 물가 쪽에는 센 요괴(lone)
-- 가운데 마을 몬스터(2026-12-30 사용자 결정): 순례길 앞(t 0)에서 뒤(t 1)로 약한 것부터. { 종류, 수, 세기 배율, 구간 시작 t, 끝 t }
-- 2027-01-02 사용자 결정 "동물 개수를 훨씬 줄여도 된다, 주는 능력치는 그대로": 마을 28 → 14마리, 섬마다 약 31 → 16마리, 굴 한 층 약 31 → 14마리. 한 마리의 세기·보상은 안 바꿨다
R.TOWN_BANDS = { { "wild", 4, .2, .04, .25 }, { "wild", 5, .45, .28, .58 }, { "wild", 3, .8, .6, .75 }, { "lone", 2, 1, .77, .95 } }
-- 한 걸음: 못이면 밀어내고, 가운데 마을에서 길 둘레 밖이면 막혀서 미끄러진다(가로·세로 따로)
function R.move(i, x, y, dx, dy)
  local nx, ny = M.push(i, M.clamp(i, x + dx, y + dy))
  if M.walk(i, nx, ny) then return nx, ny end
  if M.walk(i, x + dx, y) then return x + dx, y end
  if M.walk(i, x, y + dy) then return x, y + dy end
  return x, y
end
function R.respawn(e)
  if e.kind == "boss" then return 30 * 60 elseif e.kind == "elite" then return 20 * 60 elseif e.kind == "lone" then return 5 * 60 elseif e.kind == "box" then return R.BOX_RESPAWN end
  return 120 + (e.ring - 1) * 20
end
-- 공격 사거리: 내 동물·상대·소환 동물 모두 같다(2026-12-30 사용자 결정). 상대 몸 크기만큼 늘어난다
-- 2026-12-30 사용자 결정: 몸 크기와 상관없이 모두 같은 거리(R.REACH). 소환 동물 스킬도 이 거리(내 동물에서 잰다)
R.REACH = 140
function R.reach() return R.REACH end
-- 같은 사거리에 들어오면 상대가 아주 살짝 먼저 친다: 상대는 들어온 순간 치고, 나는 R.FIRST_GAP초 뒤부터 문다
R.FIRST_GAP = .08
-- 내 물기 간격(초)
R.BITE_COOL = .55 * R.EASE
-- 몬스터의 공격 간격(초, 2027-01-02 사용자 결정): 전에는 모두 .51초로 나보다 살짝 빨랐다. 전체적으로 늦추고(평균 .9초) 몬스터마다 조금씩 다르게.
-- 동물마다 다르고(날쌘 쥐가 가장 빠르고 무거운 소가 가장 느리다), 같은 동물도 생김새 셋이 조금씩 다르다(R.FOE_LOOK). 신수는 오행마다. 한 대의 피해는 그대로다
R.FOE_COOL = { [0] = .8, 1.02, .9, .82, .96, .84, .86, .98, .83, .88, .89, 1 }
R.FOE_LOOK = { [0] = -.04, 0, .04 }
R.FOE_BOSS = { [0] = .9, .84, 1, .86, .96 }        -- 청룡 · 주작 · 가운데(토) · 백호 · 현무
function R.foeCool(e)
  if e.kind == "boss" then return R.FOE_BOSS[e.element] end
  return (R.FOE_COOL[e.animal or 0] or .9) + R.FOE_LOOK[(e.monster or 1) % 3]
end
-- 쫓아오기 시작하는 거리: 2026-12-30 사용자 요청으로 전(신수 420 · 110 + 고리×25)의 3/4, 다만 사거리보다는 조금 멀게
function R.sight(e) return max(R.reach(e) + 15, (e.kind == "boss" and 420 or 110 + e.ring * 25) * .75) end   -- 가까운 고리일수록 순하다
-- ── 근거리·원거리(2026-12-31 사용자 결정) ── 대장의 거리로 싸운다. 부하는 자기 공격속도와 자기 사거리로 때리되, 거리는 대장 자리에서 잰다(2027-01-01). 멈춰 겨누기는 대장을 따른다.
-- 원거리 대장: 멈춰서 R.FAR_STOP초를 겨눠야 쏜다. 쏘는 사이에 걸어서 거리를 벌릴 수 있지만(카이팅), 길 밖 보통 걸음으로는 따라잡힌다
-- → 길 위(×1.5)·꽃신·축지부로 이동속도를 올릴 까닭이 된다. 느리게 쏘는 만큼 한 발이 세고, 안전한 값으로 10% 약하다(대장일 때만)
-- 새끼·성체·왕·영수 차례, 1 = 원거리(2027-01-02 사용자 결정). 쥐·토끼·용·뱀은 성체부터 원거리, 닭은 성체와 영수만, 원숭이는 영수만 원거리, 나머지 여섯(소·호랑이·말·양·개·돼지)은 끝까지 근거리.
-- 새끼는 모두 근거리. 같은 동물의 원거리 등급은 같은 무기를 쓴다
R.FAR = {
  [0] = { 0, 1, 1, 1 },                -- 쥐: 커다란 물방울
  [3] = { 0, 1, 1, 1 },                -- 토끼: 활
  [4] = { 0, 1, 1, 1 },                -- 용: 하늘에서 떨어지는 바위
  [5] = { 0, 1, 1, 1 },                -- 뱀: 입에서 뿜는 불
  [8] = { 0, 0, 0, 1 },                -- 원숭이: 금종 소리(영수만)
  [9] = { 0, 1, 0, 1 },                -- 닭: 성체 칼날 수리검, 영수 표창. 왕은 두 날개 칼로 가까이서 벤다
  [12] = { 0, 0, 0, 0, 1 },            -- 청룡: 번개
  [13] = { 0, 0, 0, 0, 1 },            -- 주작: 불 깃털
  [16] = { 0, 0, 0, 0, 1 }, [17] = { 0, 0, 0, 0, 1 }, [18] = { 0, 0, 0, 0, 1 }, [19] = { 0, 0, 0, 0, 1 },   -- 계절 동물: 꽃잎·햇살·낙엽·눈송이
}
R.FAR_REACH, R.FAR_STOP, R.FAR_COOL, R.FAR_POWER, R.FAR_SPEED = 250, .4, .9 * R.EASE, .9, 760
-- 원거리 동물마다 다른 사거리(2027-01-02 사용자 결정 "다 똑같게는 하지 말고 평균 250"). 십이지 여섯·공격 신수 둘·계절 넷의 평균이 저마다 250
R.FAR_OF = { [0] = 250, [3] = 300, [4] = 280, [5] = 200, [8] = 230, [9] = 240,      -- 쥐 물방울 · 토끼 활(가장 멀리) · 용 바위 · 뱀 불(가장 짧게) · 원숭이 종소리 · 닭 표창
  [12] = 270, [13] = 230, [16] = 240, [17] = 260, [18] = 230, [19] = 270 }            -- 청룡 번개 · 주작 깃털 · 봄 꽃잎 · 여름 햇살 · 가을 낙엽 · 겨울 눈송이
function R.farReach(a) return R.FAR_OF[a] or R.FAR_REACH end
R.PAL_MORE, R.PAL_FAR = 90, 360                      -- 소환 동물이면 제 사거리보다 이만큼 멀리(2027-01-02 사용자 요청 "너무 가까이 가야 때린다"), 한도(화면 옆 끝이 360쯤)
-- ── 동물마다 하나씩 특징(2026-12-31 사용자 결정) ── 새끼부터 영수까지 같다. 부하일 때도 작게 붙는다. 한 대의 세기를 맞춰 초당 피해는 서로 비슷하다
R.TRAIT = { [0] = "약하지만 빠름", "가장 튼튼", "세게, 체력 흡수", "쏘며 체력 회복", "클수록 한 방이 묵직", "버틸수록 세짐", "달릴수록 세짐", "밀어내기", "치명타마다 단단", "세 번 연달아", "돌방패로 막아 줌", "젖게 해 부하 강화" }
R.PACE = { [0] = .5, [2] = 2, [5] = .5 }             -- 쥐·뱀은 2배 빠르게 반만큼, 호랑이는 2배 느리게 2배만큼
-- ── 등급이 오를수록 빨라진다(2027-01-02 사용자 결정) ── 새끼 · 성체 · 왕 · 영수의 공격 간격 배율. 소·용·양은 일부러 점점 느려지고 한 방이 묵직해진다.
-- 빨라진 만큼 한 대는 가벼워지고 느려진 만큼 무거워져서 초당 피해는 그대로다(R.leadPower·palHit). 그래서 성장 속도와 동물끼리의 균형은 안 바뀐다
R.QUICK, R.HEAVY, R.SLOWER = { 1, .94, .88, .82 }, { 1, 1.08, 1.16, 1.24 }, { [1] = true, [4] = true, [7] = true }
R.STRIDE = { 1, 1.03, 1.06, 1.09 }                   -- 근거리 대장의 걸음. 원거리는 쏘면서 벌리기가 쉬워지지 않게 그대로
function R.tempo(a, t) return a > 11 and 1 or (R.SLOWER[a] and R.HEAVY or R.QUICK)[max(1, min(4, t))] end
function R.stride(a, t) return (a > 11 or R.isFar(a, t)) and 1 or R.STRIDE[max(1, min(4, t))] end
R.OX_HP = { 1.15, 1.5 }                              -- 소: 대장일 때 체력, 부하일 때 보태는 체력
-- 평타는 한 마리만 때린다(2027-01-02 사용자 결정). 둘레까지 번지는 것은 영수 셋뿐: 용(떨어진 바위가 튐)·원숭이(금종 소리)·돼지(큰 물결). 한 상대 .95배 + 둘레 둘까지 .4배
R.SPLASH, R.SPLASH_N, R.SPLASH_OF = { .95, .4 }, 2, { [4] = true, [8] = true, [11] = true }
function R.splashes(a, t) return t == 4 and R.SPLASH_OF[a] or false end
R.VENOM_TICK = .5                                    -- 주작 불 깃털: .5초마다 남은 불의 1/3
-- 열두 동물의 스킬과 나머지 특징의 수치는 style.lua
R.PUSH, R.PUSH_TO, R.PUSH_EVERY, R.DAZE, R.DAZE_REST = 45, 180, 4, .7, 2.5   -- 양: 4번째마다 (적어도 PUSH, 나에게서 PUSH_TO px까지) 밀고 잠깐 멈추게(우두머리·신수·상자는 안 밀림), 다시 밀릴 때까지
R.PECK = 3                                           -- 닭: 한 번에 세 번
-- 원거리 대장을 쫓는 걸음 = 180 + 고리 × 3. 길 밖 보통 걸음(R.WALK 230)보다 조금 느려 쏘면서 벌리기 어렵고, 길 위(310)·빠른 신발이면 쉽다(2027-01-01 내 걸음을 낮추며 같은 비율로: 전 215)
-- 쏜 뒤 R.FAR_CALM초 동안 길 밖에서는 부스터(+40%)가 안 붙는다
R.FAR_CHASE, R.FAR_CALM = 180, 2
-- 쏜 직후 길을 벗어나면 길 빠르기와 부스터가 R.ROAD_FADE초에 걸쳐 천천히 준다: 길 끝에서 한 바퀴 돌아 길로 돌아올 틈(2026-12-31 사용자 결정)
R.ROAD_FADE = 1
-- ── 어그로 게이지(2027-01-02 사용자 결정) ── e.aggro 0~1, e.mad = 나에게 맞서는 중, e.give = 포기하고 집으로 가는 중
--   · 내가 어그로 범위(R.sight) 안에 들어오거나 때리면 맞선다. 범위 안에 있으면 게이지가 차고, 밖으로 나가면 AGGRO_TIME초에 걸쳐 닳는다(맞으면 다시 가득).
--   · 다 닳으면 집으로 돌아간다. 돌아가며 AGGRO_HOME초에 걸쳐 다시 차고 체력도 낫는다. 그사이 내가 범위 안에 들어오면 다시 맞선다.
--   · 집에서 LEASH 넘게 끌려오면 곁에 있어도 닳고 맞아도 안 찬다. 그렇게 포기하면(e.back) 집에서 LEASH_BACK 안으로 돌아올 때까지는 안 돌아본다(끝없이 끌고 다니지 못하게).
--   · 던전 괴물은 게이지 없이 끝까지 쫓는다(LEASH_DUN).
R.AGGRO_TIME, R.AGGRO_NEAR, R.AGGRO_HOME = 3, .5, 2
R.LEASH, R.LEASH_DUN, R.LEASH_BACK, R.BACK_HEAL = 900, 620, 600, .4 -- (들판, 던전) 집에서 이만큼 끌려오면, 이만큼 안으로 돌아올 때까지, 끌려온 뒤 돌아가며 초당 회복
R.RAGE, R.RAGE_MAX = 75, 165           -- 우두머리·신수만: 원거리에게 맞으며 못 때리는 동안 초당 빨라지는 걸음, 한도(한 대 때리면 처음으로)
function R.isFar(a, t) return R.FAR[a] ~= nil and R.FAR[a][t] == 1 end      -- 동물 a의 등급 t(1~4)가 원거리인가
function R.slotFar(g, k) return R.isFar(g.team[k], R.slotGrade(g, k)) end
function R.leadFar(g) return R.isFar(g.animal, R.heroTier(g)) end
function R.leadCool(g) return (R.leadFar(g) and R.FAR_COOL or R.BITE_COOL) * (R.PACE[g.animal] or 1) * R.tempo(g.animal, R.heroTier(g)) end
function R.palCool(g, k) return R.PAL_COOL[g.team[k]] * R.tempo(g.team[k], R.slotGrade(g, k)) end      -- 칸 k의 소환 동물
function R.leadReach(g) return R.leadFar(g) and R.farReach(g.animal) or R.REACH end
-- 대장 한 대의 배율: 느린 만큼 세다(초당 피해가 같게). 원거리만 10% 약하다
function R.leadPower(g) return R.leadCool(g) / R.BITE_COOL * (R.leadFar(g) and R.FAR_POWER or 1) end
local function place(g, kind, ring, dir, x, y, animal, look)
  local e = { kind = kind, ring = ring, dir = dir, hx = x, hy = y, animal = animal, size = KIND[kind].size + ((kind == "wild" or kind == "lone") and ring * 5 or 0) }
  e.element = M.homeOf(dir) - 1            -- 맵의 오행 = 그 맵 동물 지지의 오행
  e.tier = min(4, floor((ring - 1) / 2) + (kind == "elite" and 2 or 1) + (g.era - 1))
  e.x, e.y, e.face, e.swing, e.slow, e.dead, e.born, e.cast, e.wait, e.angry = x, y, -1, .5, 0, 0, 1, 0, 3, 0
  if kind == "wild" or kind == "lone" then e.monster = look or R.monsterLook(ring, g.draw) end   -- 동물 몬스터 그림 번호
  e.maxHp, e.atk, e.gold, e.exp = R.enemyStats(ring, kind, g.era)
  e.hp = e.maxHp
  e.evade = KIND[kind].evade                -- 회피: 센 상대일수록 내 공격을 피한다(장신구 비녀의 명중이 깎는다)
  e.gain = R.absorbAmount(ring, kind)       -- 먹으면 얻는 양
  -- 무엇을 주나: "stat" 오행 능력치, "power" 속성 공격력. 섬·종류마다 번갈아라 다섯 섬이 똑같다. 신수는 언제나 능력치
  local key = dir .. kind
  g.gifts[key] = (g.gifts[key] or 0) + 1
  e.gift = kind ~= "boss" and g.gifts[key] % 2 == 0 and "power" or "stat"
  g.enemies[#g.enemies + 1] = e
  return e
end
-- 신수를 하나 먹을 때마다 남은 신수가 강해진다(한꺼번에 다 잡히지 않게)
local function harden(g)
  local n = 0
  for i = 1, 5 do n = n + g.beaten[i] end
  local hp, atk = R.enemyStats(R.RINGS, "boss", g.era)
  for i = 1, 5 do
    local b = g.bosses[i]
    b.maxHp, b.atk = hp * 1.35 ^ n, atk * 1.15 ^ n
    b.hp = b.maxHp
  end
end
-- ── 포탈 문지기(2027-01-02 사용자 결정 "배꽃 마을에서 특정 보스를 잡아야만 그 포탈들이 하나씩 열리도록") ──
-- 배꽃 마을 바깥길에서 다섯 섬으로 가는 길마다 문지기가 포탈 앞을 지킨다. 잡으면 그 섬으로 가는 포탈이 켜진 채로 남고, 문지기는 다시 나오지 않는다.
-- 1고리 우두머리의 몇 배인가: 섬 번호 차례로 { 동물, 체력, 공격, 보상 }. 순례길 차례로 세진다(동쪽 잿빛 언덕 → 북쪽 불타는 들 → 서쪽 푸른 숲 → 남서쪽 깊은 못 → 남동쪽 금빛 벌).
-- 모의 사냥으로 재어 대략 3분·8분·15분·30분·50분쯤 잡히게 한 임시값
R.GATE_BOSS = { { 2, 16, 1, 1.7 }, { 6, 9, .7, 1 }, { 10, 4, .5, .5 }, { 8, 60, 2.5, 4 }, { 11, 32, 1.6, 2.6 } }
R.GATE_ORDER = { 3, 2, 1, 5, 4 }
R.GATE_SIZE = 190
-- 이 포탈이 켜져 있나. from = 포탈이 있는 섬. 섬으로 가는 포탈은 그 섬의 문지기를, 배꽃 마을로 돌아가는 포탈은 지금 섬의 문지기를 잡아야 켜진다
function R.gateFoe(from, gate) return gate.to == M.TOWN and from or gate.to end
function R.gateOpen(g, from, gate) return g.opened[R.gateFoe(from, gate)] == 1 end
local function gatekeepers(g)
  for _, i in ipairs(R.GATE_ORDER) do
    if g.opened[i] ~= 1 then
      local s, b = M.gates[M.TOWN][i], R.GATE_BOSS[i]
      local e = place(g, "elite", 1, M.TOWN, s.bossX, s.bossY, b[1])
      e.gate, e.town, e.element, e.tier, e.size, e.gift = i, true, i - 1, 3, R.GATE_SIZE, "stat"
      e.maxHp, e.atk, e.gold, e.exp, e.gain = e.maxHp * b[2], e.atk * b[3], e.gold * b[4], e.exp * b[4], max(1, floor(e.gain * b[4] + .5))
      e.hp = e.maxHp
    end
  end
end
R.GATE_CLEAR = 600                     -- 건너가기 포탈 둘레 이만큼은 몬스터가 나오지 않는다(2027-01-01 사용자 요청. 화면 반 너비 360보다 넓게)
-- 큰길을 여섯 토막으로 나눈 자리 7개. 고르게 나눈 것과 마을에서 먼 정도(M.ring)로 나눈 것의 가운데
-- 포탈 둘레를 지나는 부분은 빼고 센다(몬스터를 못 세우는 길이 토막 하나를 다 차지하지 않게). free[칸] = 그 칸의 실제 길 거리, 한 칸 20
function R.roadCuts(dir)
  local main = M.paths[dir][1]
  local last = M.roadAt(main) - 420                       -- 신수 터 앞에서 멈춘다
  local cut, top, free = { 0 }, 1, {}
  for d = 0, last, 20 do
    local x, y = M.roadAt(main, d)
    if x * x + y * y > (M.START + 40) ^ 2 and not M.nearGate(dir, x, y, R.GATE_CLEAR) then
      free[#free + 1] = d
      local ring = M.ring(x, y)
      while top < ring do top = top + 1; cut[top] = (#free - 1) * 20 end
    end
  end
  last = (#free - 1) * 20
  for k = 2, R.RINGS do cut[k] = ((cut[k] or last) + last * (k - 1) / R.RINGS) / 2 end
  cut[R.RINGS + 1] = last
  return cut, free
end
-- 열두 동물 굴의 몬스터(2027-01-01): 굴마다 그 동물만. 1굴 01~09 · 2굴 10~18번 모습이라 두 굴을 다 돌면 18종을 모두 만난다.
-- 2굴 끝에는 그 동물의 왕: 우두머리의 2.5배 체력에 신수처럼 내려친다. 잡으면 그 동물의 영수 조각 10개(사용자 결정). 자리와 모습은 늘 같다(난수를 쓰지 않는다)
R.DEN_KING = { hp = 2.5, atk = 1.2, reward = 3, size = 230, shards = 10 }
function R.fillDens(g)
  for a = 0, 11 do
    for n = 1, M.DEN_FLOORS do
      local i, look = M.denId(a, n), 0
      local d = M.dens[i]
      for _, m in ipairs(d.marks) do
        if m.kind == "K" then
          local e, k = place(g, "elite", d.ring, i, m.x, m.y, a), R.DEN_KING
          e.king, e.den, e.tier, e.size = true, true, 3, k.size
          e.maxHp, e.atk, e.gold, e.exp, e.gain = e.maxHp * k.hp, e.atk * k.atk, e.gold * k.reward, e.exp * k.reward, e.gain * k.reward
          e.hp = e.maxHp
          g.timed[#g.timed + 1] = e
        else
          local e = place(g, m.kind == "L" and "lone" or "wild", d.ring, i, m.x, m.y, a, (n - 1) * 9 + look % 9)
          e.den = true
          look = look + 1
        end
      end
    end
  end
end
-- 섬의 큰길 토막(고리 1~6)마다 세우는 수. 한 마리가 주는 능력치·경험치·금화와 세기는 수와 상관없다
R.ISLE_WILD = { .42 }                  -- 혼자 있는 동물: 토막 안의 자리(0 시작 ~ 1 끝)마다 하나
R.ISLE_LONE = { 0, 1, 0, 1, 0, 1 }     -- 센 몬스터: 짝수 토막 = 우두머리 바로 앞, 홀수 토막 = 토막 끝 길가
function R.populate(g)
  g.enemies, g.bosses, g.near, g.scan, g.timed, g.waiting, g.packs, g.gifts = {}, {}, {}, 0, {}, {}, {}, {}
  local function open(dir, x, y) return not M.nearDoor(dir, x, y, 420) and not M.nearGate(dir, x, y, R.GATE_CLEAR) and M.inside(dir, x, y, 260 * M.S) and not M.safeAt(dir, x, y, 420 * M.S) and not M.lakeAt(dir, x, y, 270 * M.S) and not (M.WOODED[dir] and M.forest(dir, x, y) >= M.FOREST) end   -- 숲 속에는 두지 않는다(가려짐). 나무 없는 섬(토·금·수)은 안 따진다
  local function apart(spots, x, y, gap)                    -- 이미 놓은 자리들과 gap 넘게 떨어졌나
    for k = 1, #spots, 2 do if (x - spots[k]) ^ 2 + (y - spots[k + 1]) ^ 2 < gap * gap then return false end end
    return true
  end
  -- 무리 하나: 서너 마리. 길 바로 옆에는 두지 않아 길 위는 비교적 안전하다
  -- 무리(p)는 다시 나오기 시계 하나와 땅 표시 자리(가운데)를 가진다
  local function pack(dir, ring, x, y)
    local animals = M.REGIONS[dir].animals
    local p = { kind = "wild", ring = ring, dir = dir, element = dir - 1, dead = 0, hx = 0, hy = 0, members = {} }
    local n = 3 + g.draw(2)                               -- 서너 마리
    for k = 1, n do
      local e = place(g, "wild", ring, dir, x + g.draw(240) - 120, y + g.draw(240) - 120, animals[g.draw(#animals) + 1])
      e.pack, p.members[k] = p, e
      p.hx, p.hy = p.hx + e.hx / n, p.hy + e.hy / n
    end
    p.size = KIND.wild.size + ring * 5 + 150
    g.packs[#g.packs + 1] = p
  end
  -- 그 고리 안의 빈 자리를 찾는다: 길에서 near~far 떨어지고 이미 놓은 자리(spots)와 gap 넘게 떨어진 곳
  local function spot(dir, ring, near, far, gap, spots)
    local from = M.START + (ring - 1) * M.RING
    for _ = 1, 60 do
      local a, r = (g.draw(3000) / 3000 - .5) * pi, from + g.draw(ring == R.RINGS and floor(2400 * M.K) or M.RING)
      local x, y = M.world(dir, r * cos(a), r * sin(a))
      if open(dir, x, y) then
        if apart(spots, x, y, gap) then
          local road = M.roadGap(dir, x, y)
          if road >= near and road <= far then spots[#spots + 1] = x; spots[#spots + 1] = y; return x, y end
        end
      end
    end
  end
  -- 2027-01-01 사용자 요청: 몬스터를 길 가까이, 잡을 차례가 보이게. 큰길을 여섯 토막(고리)으로 나눠 약한 것부터 차례로 세운다(마릿수는 그대로):
  --   토막마다 혼자 있는 몬스터 3(길 왼쪽·오른쪽 번갈아) → 센 몬스터 1(토막 끝 문지기, 짝수 토막은 우두머리 바로 앞 샛길 위) → 샛길 끝 우두머리, 큰길 끝 신수
  -- 길 p를 d만큼 간 자리에서 옆으로 off 떨어진 곳. 막히면 앞뒤로 흔들고 반대편도 보고 차츰 넓힌다
  -- free를 주면 d는 포탈 둘레를 뺀 거리다(R.roadCuts)
  local function beside(dir, p, d, side, off, slack, gap, spots, free)
    for try = 0, 59 do
      local at = d + (g.draw(201) - 100) / 100 * (30 + slack * try / 30)
      if free then at = free[max(1, min(#free, floor(at / 20) + 1))] + at % 20 end
      local px, py, dx, dy = M.roadAt(p, at)
      local s = (try % 6 < 3 and 1 or -1) * side * (off > 0 and off + g.draw(40) + try * 2 or 0)
      local x, y = px - dy * s, py + dx * s
      local ok = x * x + y * y > M.START * M.START
      if off == 0 then ok = ok and not M.nearDoor(dir, x, y, 420) and not M.nearGate(dir, x, y, R.GATE_CLEAR) and M.inside(dir, x, y, 260 * M.S) and not M.safeAt(dir, x, y, 420 * M.S)   -- 길 위
      else ok = ok and open(dir, x, y) and M.roadGap(dir, x, y) >= off - 25 end
      if ok and apart(spots, x, y, gap) then spots[#spots + 1] = x; spots[#spots + 1] = y; return x, y end
    end
  end
  for dir = 1, 5 do
    local spots = { M.bosses[dir].x, M.bosses[dir].y }
    for k = 1, 3 do spots[#spots + 1] = M.elites[dir][k].x; spots[#spots + 1] = M.elites[dir][k].y end
    for k = 1, 2 do spots[#spots + 1] = M.gates[dir][k].x; spots[#spots + 1] = M.gates[dir][k].y end
    local main, animals = M.paths[dir][1], M.REGIONS[dir].animals
    local cut, free = R.roadCuts(dir)
    for ring = 1, R.RINGS do
      local from, long = cut[ring], cut[ring + 1] - cut[ring]
      local off = max(205, R.sight({ kind = "wild", ring = ring }) + 30)   -- 길 한가운데로 걸으면 먼저 덤비지 않는 거리
      -- 2026-12-29 사용자 결정: 몬스터는 웬만하면 혼자, 무리는 가끔(섬마다 4번째 토막에 하나). 2026-12-30: 듬성듬성(토막마다 혼자 3 + 센 몬스터 1)
      if ring == 4 then
        local x, y = beside(dir, main, from + long * .5, 1, off + 110, long * .5, 380, spots, free)
        if not x then x, y = spot(dir, ring, off, 9999, 380, spots) end
        if x then pack(dir, ring, x, y) end
      end
      for k = 1, #R.ISLE_WILD do
        local x, y = beside(dir, main, from + long * R.ISLE_WILD[k], (ring + k) % 2 == 0 and 1 or -1, off, long * .3, 260, spots, free)
        if not x then x, y = spot(dir, ring, off, off + 220, 260, spots) end
        if not x then x, y = spot(dir, ring, off, 9999, 260, spots) end
        if x then place(g, "wild", ring, dir, x, y, animals[g.draw(#animals) + 1]) end
      end
      local x, y
      local lone = R.ISLE_LONE[ring] > 0
      if lone and ring % 2 == 0 then                        -- 우두머리 바로 앞 샛길 위(큰길에서는 떨어져 있어 지나가는 사람에게 덤비지 않는다)
        local side = M.paths[dir][ring / 2 + 1]
        x, y = beside(dir, side, M.roadAt(side) - min(330, M.roadAt(side) * .6), 1, 0, 60, 260, spots)
      end
      if lone and not x then x, y = beside(dir, main, from + long * .94, ring % 2 == 0 and 1 or -1, off, long * .3, 260, spots, free) end
      if lone and not x then x, y = spot(dir, ring, off, off + 220, 260, spots) end
      if lone and not x then x, y = spot(dir, ring, off, 1600 * M.S, 260, spots) end
      if x then place(g, "lone", ring, dir, x, y, animals[g.draw(#animals) + 1]) end
      if ring % 2 == 0 then
        local at = M.elites[dir][ring / 2]
        local e = place(g, "elite", ring, dir, at.x, at.y, animals[ring / 2 % #animals + 1])
        g.timed[#g.timed + 1] = e
      end
    end
    local boss = place(g, "boss", R.RINGS, dir, M.bosses[dir].x, M.bosses[dir].y, 4)
    g.timed[#g.timed + 1] = boss
    g.bosses[dir] = boss
  end
  -- 가운데 마을: 순례길 구간마다 약한 몬스터부터 차례로(2026-12-30 사용자 결정), 길 양옆에 번갈아 선다. 목화토금수 골고루
  local spots, k = { M.SMITH.x, M.SMITH.y, M.NPC.x, M.NPC.y }, 0
  for i = 1, 5 do local s = M.gates[M.TOWN][i]; for _, v in ipairs({ s.bossX, s.bossY, s.x, s.y }) do spots[#spots + 1] = v end end      -- 문지기와 포탈 자리는 비운다
  for _, band in ipairs(R.TOWN_BANDS) do
    local kind, n, mult, t0, t1 = band[1], band[2], band[3], band[4], band[5]
    for q = 1, n do
      local el = k % 5
      k = k + 1
      for try = 1, 60 do
        local px, py, dx, dy = M.routeAt(t0 + (t1 - t0) * (q - .5 + (g.draw(40) - 20) / 100 * min(3, 1 + try / 10)) / n)   -- 못 놓으면 차츰 넓게 찾는다
        local side, off = ((q + floor(try / 3)) % 2 == 0) and 1 or -1, 150 + g.draw(90)
        local x, y = px - dy * side * off, py + dx * side * off
        local A = M.ARENA
        local ok = M.walk(M.TOWN, x, y) and not M.onRoad(M.TOWN, x, y) and not (math.abs(x - A.x) < A.w / 2 + 100 and math.abs(y - A.y) < A.h / 2 + 100)   -- 결투장은 비운다
        for q = 1, #spots, 2 do if (x - spots[q]) ^ 2 + (y - spots[q + 1]) ^ 2 < 330 ^ 2 then ok = false; break end end
        if ok then for w = 1, #spots, 2 do if (x - spots[w]) ^ 2 + (y - spots[w + 1]) ^ 2 < 200 ^ 2 then ok = false; break end end end
        if ok then
          local animals = M.REGIONS[el + 1].animals
          local e = place(g, kind, 1, M.TOWN, x, y, animals[g.draw(#animals) + 1])
          e.element, e.town = el, true
          e.maxHp, e.atk, e.gold, e.exp, e.gain = e.maxHp * mult, e.atk * mult, e.gold * mult, e.exp * mult, max(1, floor(e.gain * mult + .5))
          e.hp = e.maxHp
          spots[#spots + 1] = x; spots[#spots + 1] = y
          break
        end
      end
    end
  end
  -- 아이템 상자: 섬마다 큰길 옆(길에서 조금 비켜), 가운데 마을은 아무 데나. 길 위·못 안에는 놓지 않는다
  -- 상자를 부수는 동안 옆의 몬스터가 덤비지 않게, 알아채는 거리(R.sight) 밖에 둔다. 자리가 없으면 차츰 좁힌다
  local function quiet(i, x, y, less)
    for k = 1, #g.enemies do
      local e = g.enemies[k]
      if e.dir == i and e.kind ~= "box" and (x - e.hx) ^ 2 + (y - e.hy) ^ 2 < max(170, R.sight(e) + 150 - less) ^ 2 then return false end
    end
    return true
  end
  for i = 1, 5 do
    for b = 1, R.BOX_PER_ISLE do
      local t = (b - .5) / R.BOX_PER_ISLE
      for try = 1, 90 do
        local x, y = M.along(i, t + (g.draw(40) - 20) / 1000 * (1 + try / 15))
        local a = g.draw(3600) / 3600 * 2 * pi
        x, y = x + cos(a) * (220 + g.draw(160)), y + sin(a) * (220 + g.draw(160))
        if x * x + y * y > M.START * M.START and M.inside(i, x, y, 150) and not M.onRoad(i, x, y) and not M.lakeAt(i, x, y, 60) and not M.safeAt(i, x, y, 80) and not M.nearDoor(i, x, y, 330) and quiet(i, x, y, max(0, try - 30) * 3) then   -- 섬 마을 가까이는 비운다
          place(g, "box", max(1, min(R.RINGS, math.ceil(t * R.RINGS))), i, x, y)
          break
        end
      end
    end
  end
  for b = 0, R.BOX_TOWN - 1 do                       -- 마을 상자: 샛길 둘(M.TOWN_BOX) + 순례길 옆 셋
    for _ = 1, 60 do
      local x, y
      if b < #M.TOWN_BOX then
        local s = M.TOWN_BOX[b + 1]
        x, y = s[1] + g.draw(160) - 80, s[2] + g.draw(160) - 80
      else
        local px, py, dx, dy = M.routeAt((b - #M.TOWN_BOX + .5) / (R.BOX_TOWN - #M.TOWN_BOX) + (g.draw(40) - 20) / 1000)
        local side = b % 2 == 0 and 1 or -1
        x, y = px - dy * side * (170 + g.draw(80)), py + dx * side * (170 + g.draw(80))
      end
      if M.walk(M.TOWN, x, y) and not M.onRoad(M.TOWN, x, y) then
        local e = place(g, "box", 1, M.TOWN, x, y)
        e.element, e.town = b % 5, true
        break
      end
    end
  end
  harden(g)
  R.fillDens(g)
  gatekeepers(g)
  -- 저장해 둔 우두머리·신수 다시 나오기까지 남은 시간(우두머리 15 + 신수 5 + 굴의 왕 12)
  if g.wait then
    for i = 1, #g.timed do if (g.wait[i] or 0) > 0 then g.timed[i].dead = g.wait[i] end end
    g.wait = nil
  end
end
-- 저장 전에 우두머리·신수의 남은 시간을 g.wait에 옮긴다
function R.snapshot(g)
  g.wait = g.wait or {}
  for i = 1, #g.timed do g.wait[i] = max(0, g.timed[i].dead) end
end
-- 자리 비운 시간만큼 우두머리·신수 시간을 줄인다(다 되면 다음 훑기에 되살아난다)
function R.elapse(g, seconds)
  for i = 1, #g.timed do local e = g.timed[i]; if e.dead > 0 then e.dead = max(.01, e.dead - seconds) end end
end

-- ── 자라기 ──
function R.gainExp(g, amount)
  g.exp = g.exp + amount
  local from, open = g.level, R.teamOpen(g)
  while g.exp >= R.expNeed(g.level) do
    g.exp, g.level = g.exp - R.expNeed(g.level), g.level + 1
  end
  if g.level > from then
    R.refresh(g)
    g.hp = min(g.stats.hp, g.hp + g.stats.hp * .3)
    for lv = from + 1, g.level do if lv % 5 == 0 then g.luck = g.luck + 1 end end   -- 5레벨마다 복 1개
    emit(g, "level", g.x, g.y, g.level)
    if R.teamOpen(g) > open then emit(g, "open", g.x, g.y, R.teamOpen(g)) end
  end
end
-- ── 동물 레벨(2027-01-03 사용자 결정): 사냥 경험치로 오른다. 48마리 저마다 따로. 조각은 얻기와 승급에만 쓴다(전에는 조각으로 올렸다) ──
-- 칸에 있는 동물만 받는다: 대장은 내가 받는 경험치 그대로, 부하는 R.PAL_EXP배. 다음 레벨까지 드는 경험치는 플레이어와 같은 표(R.expNeed)라
-- 늦게 얻은 동물도 낮은 레벨은 금방 지나 저절로 따라온다. 플레이어 레벨을 넘어도 된다. 승급 관문에서는 막대가 가득 찬 채 기다린다. 신수는 전처럼 조각으로 올린다
R.PAL_EXP = .5
local function climb(g, a, t)                      -- 모은 만큼 레벨을 올린다 → 올랐나
  local x, l, up = g[R.AXP[t]], g[R.LV[t]], false
  a = a + 1
  while l[a] < R.MAX_ALV and x[a] >= R.expNeed(l[a]) do
    if R.rankBlocked(g, a - 1, t) then x[a] = R.expNeed(l[a]); return up end
    x[a], l[a], up = x[a] - R.expNeed(l[a]), l[a] + 1, true
  end
  if l[a] >= R.MAX_ALV then x[a] = 0 end
  return up
end
function R.feedAnimals(g, amount)
  local any = false
  for k = 1, R.TEAM do
    local a, t = g.team[k], R.slotGrade(g, k)
    if a and a >= 0 and a < 12 and t > 0 then
      local x, from = g[R.AXP[t]], R.levelOf(g, a, t)
      x[a + 1] = x[a + 1] + amount * (k == 1 and 1 or R.PAL_EXP)
      if climb(g, a, t) then any = true; emit(g, "animalLevel", g.x, g.y, k, R.levelOf(g, a, t), from) end
    end
  end
  if any then R.refresh(g) end
end
function R.expRatio(g, a, t)                       -- 다음 레벨까지 찬 만큼(0~1). 신수와 최고 레벨은 nil
  if a > 11 or t < 1 then return nil end
  local lv = R.levelOf(g, a, t)
  if lv < 1 or lv >= R.MAX_ALV then return nil end
  return min(1, g[R.AXP[t]][a + 1] / R.expNeed(lv))
end
local function eat(g, e)
  if e.rock then                                    -- 바위 깨기: 보상을 주고 다음 바위로
    e.dead = R.HOLD
    local kind, n = Tasks.rockGift(e.rock)
    g[kind] = g[kind] + n
    g.rockNo = math.max(g.rockNo, e.rock + 1)
    if g.dun then g.dun.kills, g.dun.broken = 1, Tasks.ROCK_END end
    emit(g, "rockBreak", e.x, e.y, e.rock)
    emit(g, "task", g.x, g.y, kind, n)
    return
  end
  local gold = e.gold * g.stats.gold
  g.pouch = g.pouch + gold
  local a = e.element + 1
  local stat = e.gift ~= "power"
  if stat then g.absorb[a] = g.absorb[a] + e.gain
  else local w = R.winner(e.element) + 1; g.power[w] = g.power[w] + e.gain end   -- 이 몬스터를 이기는 오행 것이 오른다(화 몬스터 → 수)
  R.refresh(g)                                                  -- 흡수 연출과 상관없이 잡는 순간 능력치가 오른다
  if stat and a == 1 then g.hp = min(g.stats.hp, g.hp + e.gain) end      -- 목으로 늘어난 최대 체력만큼 지금 체력도 찬다
  emit(g, "eat", e.x, e.y, e, gold)
  if g.pouch >= g.stats.pouch then R.bank(g, 1.1) end        -- 가득 차면 그 자리에서 내 것이 된다(덤 10%)
  local grow = e.exp * g.stats.exp
  Tasks.kill(g, e.kind)                                           -- 일일·주간·업적
  if e.dun and g.dun then g.dun.kills, g.dun.exp = g.dun.kills + 1, g.dun.exp + grow end
  if e.dun and g.dun and g.dun.week then             -- 요일 던전: 한 마리에 그 동물 새끼 조각 하나
    g.dun.shards, g.dun.gained = g.dun.shards + 1, g.dun.gained + e.gain
    R.addShards(g, e.animal, 1, 1)
    emit(g, "shard", e.x, e.y, e.animal, 1)
  end
  local slot, grade, scroll = Gear.roll(g, e.kind)                -- 장신구·주문서: 우두머리·신수만, 아주 낮은 확률
  if slot then emit(g, "gear", e.x, e.y, slot, grade) elseif scroll and scroll > 0 then emit(g, "scroll", e.x, e.y, scroll) end
  if Gear.count(g, e.kind, M.homeOf(e.dir)) then emit(g, "questDone", g.x, g.y) end   -- 의뢰를 다 채움: 가운데 마을 NPC에게 가면 주문서
  if e.kind == "boss" then
    e.dead = R.respawn(e)
    g.luck = g.luck + 3
    g.beaten[e.dir] = 1
    emit(g, "boss", g.x, g.y, e.dir)
    emit(g, "luck", e.x, e.y, 3)
    local n = 0
    for i = 1, 5 do n = n + g.beaten[i] end
    if n == 5 then             -- 다섯 신수를 모두 먹으면 운이 바뀐다: 더 센 들판 + 대운 카드
      g.era, g.beaten = g.era + 1, { 0, 0, 0, 0, 0 }
      g.pending = g.pending + 1
      if g.pending == 1 then R.offerFortune(g) end
      g.reset = true
      emit(g, "era", g.x, g.y, g.era)
    else harden(g) end
  else
    if e.animal then
      g.eaten[e.animal + 1] = g.eaten[e.animal + 1] + 1
      if e.animal == g.animal and not e.dun then grow = grow * 2 end    -- 같은 종은 2배(컨셉 후보: 흡수 성장)
    end
    local p = e.pack
    if e.dun then e.dead = R.HOLD
    elseif p then                                             -- 무리: 마지막 한 마리를 잡아야 시계가 돈다
      e.dead = R.HOLD
      local left = false
      for k = 1, #p.members do if p.members[k].dead <= 0 then left = true end end
      if not left then p.dead = R.respawn(p) end
    else e.dead = R.respawn(e) end
    if e.gate then                                            -- 문지기: 그 섬으로 가는 포탈이 켜지고 다시 나오지 않는다
      e.dead, g.opened[e.gate] = R.HOLD, 1
      emit(g, "gateOpen", e.x, e.y, e.gate)
    end
    if e.king then                                            -- 굴의 왕: 그 동물의 영수 조각
      local n = R.DEN_KING.shards
      g.shards4[e.animal + 1] = g.shards4[e.animal + 1] + n
      emit(g, "kingShard", e.x, e.y, e.animal, n)
    end
    if e.kind == "box" and g.draw(1000) < R.BOX_STONE * 1000 then g.stones = (g.stones or 0) + 1; emit(g, "stone", e.x, e.y, 1) end   -- 승급석
  end
  R.gainExp(g, grow)
  R.feedAnimals(g, grow)
end

local SHARDS = { "shards", "shards2", "shards3", "shards4" }
function R.addShards(g, a, t, n) local s = g[SHARDS[t]]; s[a + 1] = s[a + 1] + n end

R.eat = eat                                       -- 시험용
-- palAtk: 부하가 때리면 그 부하의 한 대 피해(s.palAtk), 아니면 대장 공격력(평타·스킬). 오행 속성 공격력 보너스를 곱한다
-- 낮과 밤(2026-12-31 사용자 결정): 양 동물은 낮에, 음 동물은 밤에 공격력 +10%. 내 동물만, 몬스터는 그대로다.
-- 양 = 쥐·호랑이·용·말·원숭이·개, 음 = 소·토끼·뱀·양·닭·돼지(전통: 지지 차례의 홀짝). 게임을 하는 동안만 시간이 흐른다
R.DAY_TIME, R.SKY_POWER = 600, 1.1                  -- 낮 10분, 밤 10분
function R.isDay(g) return (g.clock or 0) < R.DAY_TIME end
function R.skyLeft(g) return R.DAY_TIME - (g.clock or 0) % R.DAY_TIME end     -- 바뀔 때까지 남은 초
function R.skyRate(g, a) return a < 12 and G.isYang(a) == R.isDay(g) and R.SKY_POWER or 1 end
local Style
local function strike(g, e, mult, element, palAtk, sure)      -- sure: 꼭 치명타. 돌려주는 값 = 준 피해
  if e.dead > 0 then return end
  if e.evade > g.stats.accuracy and g.draw(1000) < (e.evade - g.stats.accuracy) * 1000 then emit(g, "miss", e.x, e.y - e.size * .8); return end
  local crit = g.draw(1000) < g.stats.crit * 1000 or sure or g.dawnHit      -- dawnHit: 닭의 새벽 울음을 받은 한 대
  local rel = e.rock and 1 or e.town and 0 or R.relation(element, e.element)
  local damage = (palAtk or g.stats.atk * R.skyRate(g, g.animal)) * mult * g.stats.element[element + 1] * (e.rock and R.STRONG or e.town and 1 or R.elementRate(element, e.element)) *   -- 배꽃 마을 상대는 상극 없음(2026-12-30 사용자 결정)
     (crit and g.stats.critDamage or 1) * ((e.kind == "elite" or e.kind == "boss") and g.stats.bossDamage or 1)
  if palAtk and e.wet then damage = damage * e.wetBy end        -- 돼지가 적신 상대
  e.hp, e.angry = e.hp - damage, 4
  if not e.back and not e.tied then e.aggro = 1 end          -- 맞으면 어그로 게이지가 다시 가득
  emit(g, "hit", e.x, e.y - e.size * .8, damage, crit, e)
  local ev = g.events[#g.events]
  ev.rel, ev.small, ev.el = rel, palAtk ~= nil, element + 1      -- 숫자 색 = 강약, 숫자 크기 = 대장·부하, 숫자 왼쪽 한자 = 때린 오행(1~5)
  if e.wound then Style.struck(g, e) end
  if e.hp <= 0 then e.venom, e.venomT, e.wound, e.wet, e.root, e.cage, e.bubble, e.sleep = nil, nil, nil, nil, nil, nil, nil, nil; eat(g, e) end
  return damage, rel
end
require("src.game.palspot")(R)
Style = require("src.game.style")(R, strike, emit)
require("src.game.skillcool")(R)
R.fireMult = Style.fireMult

local function hurt(g, damage)
  if g.down > 0 or g.dun and g.dun.over then return end
  if g.stats.evade > 0 and g.draw(1000) < g.stats.evade * 1000 then emit(g, "dodge", g.x, g.y); return end   -- 장신구 망토
  damage = R.armor(damage, g.stats.def) * g.stats.guard            -- 금 방어, 그다음 장신구 옥패(비율)
  damage = Style.guard(g, damage)                                   -- 개의 돌방패·바위 방패, 원숭이의 금 갑옷
  if damage <= 0 then g.calm = 0; return end
  g.hp, g.calm = g.hp - damage, 0
  emit(g, "hurt", g.x, g.y, damage)
  if g.hp <= 0 and g.dun then g.hp, g.dun.over = 1, true; return end   -- 던전에서는 쓰러져도 호리병이 깨지지 않고 나오기만 한다
  if g.hp <= 0 then
    g.hp, g.down = 0, 1.6
    -- 호리병이 깨진다: 들고 있던 정기를 그 자리에 쏟는다(전에 쏟은 것과 합친다)
    if g.pouch > 0 then g.spill, g.spillX, g.spillY, g.pouch, g.spillAt = g.spill + g.pouch, g.x, g.y, 0, g.island end
    emit(g, "down", g.x, g.y)
  end
end

local function nearest(g, range)                     -- range 안의 가장 가까운 상대
  local best, bd
  for i = 1, #g.near do
    local e = g.near[i]
    if e.dead <= 0 then
      local d = (e.x - g.x) ^ 2 + (e.y - g.y) ^ 2
      if d < range * range and (not bd or d < bd) then best, bd = e, d end
    end
  end
  return best
end

-- 대장이 다음에 때릴 때까지 남은 초(닿는 상대가 없거나 걷는 원거리면 nil). 보여 주기용: 준비 동작을 때리는 순간에 맞춘다(motion.lua)
function R.leadNext(g)
  local far = R.leadFar(g)
  if g.down > 0 or g.sheltered or far and g.moving then return nil end
  local e = nearest(g, R.leadReach(g))
  if not e then return nil end
  local t = max(0, g.bite / g.stats.haste)
  if far then return max(t, R.FAR_STOP - (g.aim or 0)) end
  return e.kind ~= "box" and max(t, R.FIRST_GAP - (e.rangeT or 0)) or t
end

-- ── 소환 동물: 2~6번째 칸. 내 머리 둘레에 떠서 따라다니는 요정(2027-01-01 사용자 결정) ──
-- 부하도 평타를 친다(2026-12-31). 대장과 같은 상대를 자기 공격속도(R.PAL_COOL)로 때리고, 쿨타임이 돌면 고유 스킬이 나간다
-- 칸에 넣은 동물로 소환 목록을 다시 만든다. 같은 칸의 같은 동물은 자리를 이어 받는다
function R.pals(g)
  local old, list = g.pals or {}, {}
  for k = 2, R.TEAM do
    local a = g.team[k]
    if a and a >= 0 then
      local p
      for i = 1, #old do if old[i].slot == k and old[i].animal == a then p = old[i] end end
      p = p or { pal = true, slot = k, animal = a, x = g.x, y = g.y, face = 1, lift = 0, hits = 0, cool = R.palCool(g, k) }
      p.element = R.element(a)
      list[#list + 1] = p
    end
  end
  g.pals = list
  R.teamBonus(g)
end
-- 소환 동물 자리(2027-01-02 사용자 결정): 체력 막대를 둘러싼 다섯 자리. 돌지 않고 제자리에서 살랑살랑 흔들린다(흔들림은 palview.lua).
-- 소환 칸 차례(팀 칸 2~6) = 막대 왼쪽 · 오른쪽 · 위 · 왼쪽 아래 · 오른쪽 아래. 아래 둘은 대장 머리 양옆에 떠서 막대와 대장을 가리지 않는다.
-- { 가로, 세로 }: 대장 자리에서 얼마나(px, 세로는 위가 -). 막대 밑 높이만큼 더 떠 있다
R.PAL_AT = { [2] = { -109, -20 }, [3] = { 109, -20 }, [4] = { 0, -58 }, [5] = { -78, 36 }, [6] = { 78, 36 } }
-- 싸우는 동안(2027-01-02 사용자 결정): 막대 위의 동물은 옆 위로 비켜서, 막대 위에 쌓이는 내가 받은 피해 숫자를 가리지 않는다. 비키는 쪽은 상대의 반대쪽
R.PAL_ASIDE, R.PAL_ASIDE_SPEED, R.PAL_BUSY = { 104, -76 }, 10, 1.5      -- 비켜선 자리, 비키는 빠르기, 맞은 뒤에도 비켜 있는 시간(초)
-- 돌려주는 값: 땅 자리(그림자), 떠 있는 높이
function R.palSpot(g, slot)
  local s = R.PAL_AT[slot]
  local x, y = s[1], s[2]
  if slot == 4 and (g.aside or 0) > 0 then x, y = x + (R.PAL_ASIDE[1] * (g.asideTo or 1) - x) * g.aside, y + (R.PAL_ASIDE[2] - y) * g.aside end
  return (g.palX or g.x) + x, (g.palY or g.y) + y, R.heroSize(g) - (g.barDrop or 0)      -- barDrop: 체력 막대를 머리 쪽으로 내린 만큼(V.barDrop)
end
local function palAside(g, dt, fight)
  local e = fight and R.palFoe(g)
  if e or fight and g.calm < R.PAL_BUSY then
    if (g.aside or 0) == 0 then g.asideTo = (e and e.x < g.x or not e and g.face < 0) and 1 or -1 end      -- 싸움이 시작될 때 한 번만 정한다(왔다 갔다 하지 않게)
    g.aside = min(1, (g.aside or 0) + (1.05 - (g.aside or 0)) * min(1, dt * R.PAL_ASIDE_SPEED))
  elseif (g.aside or 0) > 0 then g.aside = g.aside > .01 and g.aside * (1 - min(1, dt * R.PAL_ASIDE_SPEED * .6)) or 0 end
end
-- 따라가기(2027-01-01 사용자 결정: 한 템포 살짝 늦게 출발해 빠르게 따라붙는다). 오각형 가운데(g.palX·palY)가 따라오므로 달리는 동안에도 오각형이 일그러지지 않는다.
-- 내가 움직이면 PAL_LATE초 가만히 있다가, 남은 거리 × PAL_CHASE의 빠르기로 쫓아온다. 자리는 보이기만 할 뿐 피해와 상관없다(g.rush: 연습 모드의 빠른 걸음에도 떨어지지 않게 그만큼 빨리 쫓는다)
-- 칸을 옮기거나 새로 나온 부하는 지금 선 자리에서 제 꼭짓점으로 날아간다(PAL_SEAT)
R.PAL_LATE, R.PAL_CHASE, R.PAL_WARP, R.PAL_SEAT = .14, 18, 460, 7
local function palCenter(g, dt)
  local x, y = g.palX or g.x, g.palY or g.y
  local dx, dy = g.x - x, g.y - y
  local far = dx * dx + dy * dy
  g.palFar = far
  if far > R.PAL_WARP ^ 2 then g.palX, g.palY, g.palLate = g.x, g.y, nil      -- 포탈·깨어남: 바로 제자리로
    return true
  elseif far < 1 then
    g.palX, g.palY = g.x, g.y
    if not g.moving then g.palLate = nil end                         -- 제자리에 섰다: 다음에 또 한 박자 늦게 출발
  else
    g.palX, g.palY = x, y
    g.palLate = (g.palLate or R.PAL_LATE) - dt
    if g.palLate <= 0 then
      local f = min(1, dt * R.PAL_CHASE * (g.rush or 1) * min(1, .3 - g.palLate * 7))      -- .1초 동안 빨라진다
      g.palX, g.palY = x + dx * f, y + dy * f
    end
  end
end
-- 한 대(대장·부하 공용): 쿨타임이 다 돈 스킬이 있으면 스킬, 아니면 평타. u = 세는 표(hits 때린 수, cds 남은 쿨타임), palAtk는 부하만
local function attack(g, u, slot, animal, e, palAtk, rate)      -- rate: 느리게 때리는 만큼의 배율
  local el, power, k = R.element(animal), R.nextSkill(g, u, slot)
  local sk = k and R.holyOf(animal) and R.HOLY[R.holyOf(animal)].skills[k]
  if palAtk then                                    -- 부하의 스킬은 대장일 때와 같은 쿨타임·같은 세기
    if k then power, rate = power * g.stats.palSkill, R.skillGap(animal, R.slotGrade(g, slot)) / R.BITE_COOL end
    palAtk, rate = palAtk * rate, 1
  end
  u.hits, u.count = (u.hits or 0) + 1, (u.count or 0) + 1
  emit(g, palAtk and "palCast" or "bite", e.x, e.y, u, k or 0, e)
  g.dawnHit, u.dawn = u.dawn, nil
  if R.MOVES[animal] then Style[animal](g, u, e, k, power, rate, el, palAtk)      -- 십이지: 저마다 특징과 스킬(style.lua)
  elseif not k then strike(g, e, rate, el, palAtk)
  elseif sk then                                    -- 신수의 센 스킬: 둘레까지(wide) · 꼭 치명타(sure) · 불이 남음(burn) · 내 체력 회복(heal) · 느려짐(slow)
    local x, y, dealt, rel = e.x, e.y, nil, nil
    if sk.slow then e.slow = max(e.slow or 0, sk.slow) end
    if sk.heal then g.hp = min(g.stats.hp, g.hp + g.stats.hp * sk.heal) end
    dealt, rel = strike(g, e, power * rate, el, palAtk, sk.sure)
    if sk.burn and dealt and e.dead <= 0 then e.venom, e.venomRel, e.venomT = (e.venom or 0) + dealt * sk.burn, rel, e.venomT or R.VENOM_TICK end
    if sk.wide then
      for i = 1, #g.near do
        local o = g.near[i]
        if o ~= e and o.dead <= 0 and (o.x - x) ^ 2 + (o.y - y) ^ 2 < R.HOLY_WIDE ^ 2 then
          if sk.slow then o.slow = max(o.slow or 0, sk.slow) end
          strike(g, o, power * rate * sk.wide, el, palAtk)
        end
      end
    end
  end
  g.dawnHit = nil
end
-- 연달아 때리는 나머지 대(닭·쥐)
local function pecks(g, dt)
  for i = #g.pecks, 1, -1 do
    local p = g.pecks[i]
    p.t = p.t - dt
    if p.t <= 0 then
      if p.e.dir == g.island then strike(g, p.e, p.rate, p.el, p.atk, p.sure) end
      p.n, p.t = p.n - 1, p.t + .08
      if p.n <= 0 or p.e.dead > 0 then table.remove(g.pecks, i) end
    end
  end
end
-- 남은 불(주작): .5초마다 남은 것의 1/3씩, 조금 남으면 한꺼번에
local function venom(g, e, dt)
  e.venomT = e.venomT - dt
  if e.venomT > 0 then return end
  local d = e.venom / 3
  if d < e.maxHp * .002 then d = e.venom end
  e.venom, e.venomT = e.venom - d, R.VENOM_TICK
  if e.venom <= 0 then e.venom, e.venomT = nil, nil end
  e.hp = e.hp - d
  emit(g, "hit", e.x, e.y - e.size * .8, d, false, e)
  local ev = g.events[#g.events]
  ev.rel, ev.small, ev.el = e.venomRel or 0, true, 2   -- 남은 불 = 화
  if e.hp <= 0 then e.venom, e.venomT = nil, nil; eat(g, e) end
end
-- 부하 한 대. 자기 간격이 긴 만큼 세게 친다(초당 피해는 어느 부하든 같다)
local function palHit(g, p, e)
  local rate = R.palCool(g, p.slot) / R.BITE_COOL
  attack(g, p, p.slot, p.animal, e, g.stats.palAtk[p.slot] * R.skyRate(g, p.animal), rate)
end
-- 날아가는 것(원거리 대장·부하): 상대를 따라가 닿으면 때린다
local function fire(g, u, slot, animal, e, x, y)
  if animal == 5 then                               -- 뱀의 불길은 날아가지 않고 바로 닿는다
    if slot == 1 then g.shotT = R.FAR_CALM; attack(g, g, 1, animal, e, nil, R.leadPower(g)) else palHit(g, u, e) end
    return
  end
  g.arrows[#g.arrows + 1] = { u = u, slot = slot, animal = animal, e = e, x = x, y = y, life = 1.5 }
  if slot == 1 then g.shotT = R.FAR_CALM end
  emit(g, "shoot", x, y, u, slot, e)
end
local function arrows(g, dt, shelter)
  for k = #g.arrows, 1, -1 do
    local a = g.arrows[k]
    local e = a.e
    local tx, ty = e.x, e.y - e.size * .35
    local dx, dy = tx - a.x, ty - a.y
    local d, go = max(1, sqrt(dx * dx + dy * dy)), R.FAR_SPEED * dt
    a.life = a.life - dt
    if shelter or a.life <= 0 or e.dead > 0 or e.dir ~= g.island or g.team[a.slot] ~= a.animal then table.remove(g.arrows, k)
    elseif d <= go + 6 then
      table.remove(g.arrows, k)
      if a.slot == 1 then attack(g, g, 1, a.animal, e, nil, R.leadPower(g)) else palHit(g, a.u, e) end
    else a.x, a.y, a.vx = a.x + dx / d * go, a.y + dy / d * go, dx end
  end
end
-- 부하가 때릴 상대: 대장이 때린 상대(g.target)만. 대장이 아직 아무도 안 때렸으면 없음 → 부하는 제자리에 가만히(2027-01-01 사용자 결정).
-- 전에는 대장이 지나가기만 해도 가장 가까운 상대에게 나섰다 돌아왔다.
-- 원거리 부하만(2027-01-02 사용자 요청): 대장이 멈춰 서 있으면(R.FAR_STOP초) 대장이 아직 안 때렸어도 사거리 안의 가장 가까운 몬스터(g.palMark)를 먼저 쏜다
local function palTarget(g, range, far)
  local e = g.target or far and g.palMark
  if e and e.dead <= 0 and e.dir == g.island and (e.x - g.x) ^ 2 + (e.y - g.y) ^ 2 < range * range then return e end
end
-- 쓰러졌거나 멀어진 상대는 잊는다: 다시 다가가도 대장이 먼저 때려야 부하가 나선다
-- 부하의 사거리(2027-01-01 사용자 결정): 부하가 떠 있는 곳이 아니라 대장이 선 자리에서 상대까지를 잰다. 그 거리가 부하 자신의 사거리(근거리·원거리) 안이면 때린다
-- 근거리 부하도 대장이 원거리면 대장의 사거리를 따른다(2027-01-02 사용자 결정): 그 안의 상대에게는 제자리에서 바로 달려들고, 상대가 그 밖으로 나가면 바로 돌아온다
R.PAL_LOOK = 40                                     -- 원거리 부하: 사거리 밖으로 이만큼 멀어질 때까지는 쏘는 자리를 지킨다(px)
function R.palReach(g, slot)
  if R.slotFar(g, slot) then return min(R.PAL_FAR, R.farReach(g.team[slot]) + R.PAL_MORE) end
  return R.leadFar(g) and R.leadReach(g) or R.REACH
end
local function teamReach(g)                       -- 대장과 부하 가운데 가장 먼 사거리
  local r = R.leadReach(g)
  for k = 1, #g.pals do r = max(r, R.palReach(g, g.pals[k].slot)) end
  return r
end
local function forget(g)
  if g.target and not palTarget(g, teamReach(g) + 50) then g.target = nil end
  if g.target or g.sheltered or g.down > 0 or (g.aim or 0) < R.FAR_STOP then g.palMark = nil; return end
  local far = 0                                     -- 원거리 부하 가운데 가장 먼 사거리
  for k = 1, #g.pals do local s = g.pals[k].slot; if R.slotFar(g, s) then far = max(far, R.palReach(g, s)) end end
  if g.palMark and palTarget(g, far + 50, true) then return end
  g.palMark = nil
  local best = far ^ 2
  if far > 0 then
    for i = 1, #g.near do
      local e = g.near[i]
      local d = (e.x - g.x) ^ 2 + (e.y - g.y) ^ 2
      if e.dead <= 0 and e.kind ~= "box" and d < best then g.palMark, best = e, d end
    end
  end
end
-- 원거리 부하는 대장이 가만히 서서 겨눈 뒤에만 쏜다: 대장이 근거리여도 원거리 대장과 같은 규칙(2027-01-01 사용자 결정).
-- 대장이 원거리면(2027-01-02 사용자 결정): 대장이 움직이는 순간 근거리·원거리 부하 모두 바로 멈추고 제자리로 돌아오고, 다시 서는 순간 겨누는 시간 없이 바로 때린다(이미 쏜 것은 날아가 맞는다).
-- 돌려주는 값 = 때려도 될 때까지 남은 시간(초), 0이면 지금
local function palHalt(g) return g.moving and R.leadFar(g) end
local function palGate(g, slot)
  if R.leadFar(g) then return g.moving and 9 or 0 end
  return R.slotFar(g, slot) and max(0, R.FAR_STOP - (g.aim or 0)) or 0
end
-- 보이기용: 부하가 노려볼 상대와, 부하 p가 다음에 때리기까지 남은 시간(초). 싸우는 중이 아니면 nil
function R.palFoe(g, slot)                          -- slot: 그 칸의 부하가 노리는 상대(안 주면 아무나)
  if g.sheltered or g.down > 0 or slot and palHalt(g) then return end
  local far = not slot or R.slotFar(g, slot)
  return palTarget(g, slot and R.palReach(g, slot) + (far and R.PAL_LOOK or 0) or teamReach(g) + 50, far)
end
function R.palNext(g, p, e)
  local far = R.slotFar(g, p.slot)
  if g.moving and far or palHalt(g) then return nil end      -- 원거리는 걷는 동안 쏘지 않는다
  local t, gate = max(0, p.cool / (g.stats.haste * g.stats.palHaste * (g.cheer or 1))), palGate(g, p.slot)
  if gate > 0 then t = max(t, gate + R.PAL_LAG[p.animal]) end
  if far and (e.x - g.x) ^ 2 + (e.y - g.y) ^ 2 >= R.palReach(g, p.slot) ^ 2 then t = max(t, .5) end      -- 아직 안 닿는다: 앞에 나서서 기다린다
  return t
end
-- 싸울 때 원거리 부하가 설 자리와 근거리 부하가 들이받는 자리는 palspot.lua
local function pals(g, dt, home)
  if home or g.down > 0 then g.target = nil end
  g.palT = (g.palT or 0) + dt
  forget(g)
  local fight = not home and g.down <= 0
  local warp = palCenter(g, dt)
  palAside(g, dt, fight)
  for k = 1, #g.pals do
    local p = g.pals[k]
    local tx, ty, lift = R.palSpot(g, p.slot)
    if p.seat ~= p.slot then p.seat, p.jx, p.jy = p.slot, p.x - tx, p.y - ty end      -- 새 꼭짓점까지 남은 거리
    local f = warp and 0 or max(0, 1 - dt * R.PAL_SEAT)
    p.jx, p.jy = p.jx * f, p.jy * f
    if p.jx * p.jx + p.jy * p.jy < 1 then p.jx, p.jy = 0, 0 end
    p.x, p.y, p.lift = tx + p.jx, ty + p.jy, lift
    p.face = g.face                                  -- 대장과 같은 쪽을 본다
    -- 자기 쿨타임대로 때린다. 못 때리는 동안에도 쿨타임은 돌아서, 물러났다가 다시 싸우면 다 같이 때린다
    local e = fight and palTarget(g, R.palReach(g, p.slot), R.slotFar(g, p.slot)) or nil      -- 대장 자리에서 잰 거리가 이 부하의 사거리 안인가
    p.cool = p.cool - dt * g.stats.haste * g.stats.palHaste * (g.cheer or 1)
    if not e or palGate(g, p.slot) > 0 then p.cool = max(p.cool, R.PAL_LAG[p.animal])
    elseif p.cool <= 0 then
      p.cool = p.cool + R.palCool(g, p.slot)                         -- 지나친 만큼 빼서 간격이 프레임에 밀리지 않는다
      if R.slotFar(g, p.slot) then
        local x, y = R.palSeat(g, p.slot, e)
        fire(g, p, p.slot, p.animal, e, x + (e.x > x and 14 or -14), y - 14)
      else palHit(g, p, e) end
    end
  end
end
-- ── 상대 움직임 ──
-- 가까운 상대만 추린다(0.25초마다). 멀어진 상대는 제자리로 돌려놓는다
local function scan(g, dt)
  g.scan = g.scan - dt
  if g.scan > 0 then return end
  g.scan = .25
  local near, waiting = g.near, g.waiting
  for i = #near, 1, -1 do near[i] = nil end
  for i = #waiting, 1, -1 do waiting[i] = nil end
  for i = 1, #g.packs do
    local p = g.packs[i]
    if p.dead > 0 then
      p.dead = p.dead - .25
      if p.dead <= 0 then                                 -- 무리가 함께 다시 나온다
        p.dead = 0
        for k = 1, #p.members do local e = p.members[k]; e.dead, e.hp, e.x, e.y, e.born, e.moved = 0, e.maxHp, e.hx, e.hy, 0, false; R.calm(e) end
      elseif p.dir == g.island and (p.hx - g.x) ^ 2 + (p.hy - g.y) ^ 2 < R.NEAR ^ 2 then waiting[#waiting + 1] = p end
    end
  end
  for i = 1, #g.enemies do
    local e = g.enemies[i]
    if (e.pack or e.dun or e.gate) and e.dead > 0 then    -- 무리 시계를 따른다 · 던전 괴물과 포탈 문지기는 다시 나오지 않는다
    elseif e.dead > 0 then
      e.dead = e.dead - .25
      if e.dead <= 0 then e.dead, e.hp, e.x, e.y, e.born, e.moved = 0, e.maxHp, e.hx, e.hy, 0, false; R.calm(e)
      elseif e.dir == g.island and (e.hx - g.x) ^ 2 + (e.hy - g.y) ^ 2 < R.NEAR ^ 2 then waiting[#waiting + 1] = e end   -- 다시 나올 자리 표시용
    elseif e.dir == g.island and (e.x - g.x) ^ 2 + (e.y - g.y) ^ 2 < R.NEAR ^ 2 then near[#near + 1] = e
    elseif e.moved or e.hp < e.maxHp then e.x, e.y, e.hp, e.moved, e.cast = e.hx, e.hy, e.maxHp, false, 0; e.venom, e.venomT = nil, nil; R.calm(e) end
  end
end
-- 제자리 서성임(2027-01-01 사용자 요청): 1~2초 걷다가 1~2.5초 멈추기를 되풀이. 제자리에서 R.ROAM px 안에서만. 난수는 몬스터마다 따로(게임 난수를 쓰지 않는다)
R.ROAM = 26
local function chance(e)
  e.seed = ((e.seed or floor(math.abs(e.hx * 7 + e.hy * 13)) % 65536 + 1) * 16807) % 2147483647
  return e.seed / 2147483647
end
local function roam(e, dt)
  e.roamT = (e.roamT or chance(e) * 2.5) - dt
  if e.roamT <= 0 then
    e.stroll = not e.stroll
    if e.stroll then
      local a, r = chance(e) * 2 * pi, R.ROAM * (.4 + .6 * chance(e))
      local dx, dy = e.hx + cos(a) * r - e.x, e.hy + sin(a) * r * .6 - e.y
      e.roamT = 1 + chance(e)
      e.roamX, e.roamY = dx / e.roamT, dy / e.roamT
      if math.abs(dx) > 4 then e.face = dx > 0 and 1 or -1 end
    else e.roamT = 1 + chance(e) * 1.5 end
  end
  if e.stroll then e.x, e.y = R.move(e.dir, e.x, e.y, e.roamX * dt, e.roamY * dt) end
end
-- 몸끼리 밀기(2027-01-01 사용자 요청): 걸어가 부딪치면 몬스터가 뒤로 밀린다(큰 몬스터는 덜 밀리고 나도 느려진다. 신수는 거의 벽).
-- 서서 싸우면 몬스터가 슬금슬금 다가와 붙고(R.CREEP), 붙은 채 나를 때릴 때마다 나도 R.SHOVE px쯤 밀린다. 세로는 눌러 본 그림이라 1.4배로 잰다
R.CREEP, R.SHOVE, R.SHOVE_MAX = 42, 5, 10
R.WEIGHT = { wild = .92, lone = .75, elite = .45, boss = .1 }   -- 겹친 만큼 가운데 몬스터가 물러나는 몫
function R.bodyGap(g, e)                          -- 몸이 닿을 때까지 남은 거리(음수 = 겹침)
  local dx, dy = e.x - g.x, (e.y - g.y) * 1.4
  return sqrt(dx * dx + dy * dy) - R.heroSize(g) * .2 - e.size * .27
end
local function bodies(g, dt, home)
  if g.down > 0 then g.shoveX, g.shoveY = 0, 0; return end
  local near = g.near
  for i = 1, #near do
    local e = near[i]
    if e.dead <= 0 and e.kind ~= "box" and not home then
      local gap = R.bodyGap(g, e)
      if gap < 0 then
        local dx, dy = e.x - g.x, e.y - g.y
        local d = sqrt(dx * dx + dy * dy)
        if d < 1 then dx, dy, d = g.face, 0, 1 end
        local push = min(-gap, 420 * dt)
        local w = g.moving and R.WEIGHT[e.kind] or 1                -- 서 있으면 몬스터만 비켜난다(나는 맞을 때만 밀린다)
        local x, y = e.x, e.y
        e.x, e.y = R.move(e.dir, e.x, e.y, dx / d * push * w, dy / d * push * w)
        e.moved = true
        if w < 1 and (e.x ~= x or e.y ~= y) then g.x, g.y = R.move(g.island, g.x, g.y, -dx / d * push * (1 - w), -dy / d * push * (1 - w)) end
      end
      if e.angry > 0 then                         -- 싸우는 몬스터끼리는 겹쳐 서지 않는다
        for k = i + 1, #near do
          local o = near[k]
          if o.dead <= 0 and o.angry > 0 and o.kind ~= "box" then
            local dx, dy = o.x - e.x, (o.y - e.y) * 1.4
            local r, d = (o.size + e.size) * .27, dx * dx + dy * dy
            if d < r * r then
              d = sqrt(d)
              if d < 1 then dx, dy, d = 1, i % 2 == 0 and 1 or -1, 1.5 end
              local push = min((r - d) / 2, 90 * dt)
              local we, wo = R.WEIGHT[e.kind], R.WEIGHT[o.kind]
              e.x, e.y = R.move(e.dir, e.x, e.y, -dx / d * push * we, -dy / d * push * we)
              o.x, o.y = R.move(o.dir, o.x, o.y, dx / d * push * wo, dy / d * push * wo)
              e.moved, o.moved = true, true
            end
          end
        end
      end
    end
  end
  local sx, sy = g.shoveX or 0, g.shoveY or 0                       -- 나를 미는 힘: 짧게 나눠 밀린다
  if sx ~= 0 or sy ~= 0 then
    local d = sqrt(sx * sx + sy * sy)
    if d > R.SHOVE_MAX then sx, sy, d = sx / d * R.SHOVE_MAX, sy / d * R.SHOVE_MAX, R.SHOVE_MAX end
    local go = min(d, 60 * dt)
    if home or g.moving then g.shoveX, g.shoveY = 0, 0
    else
      g.x, g.y = R.move(g.island, g.x, g.y, sx / d * go, sy / d * go)
      if g.dun then local A = M.ARENA; g.x, g.y = max(A.x - A.w / 2 + 40, min(A.x + A.w / 2 - 40, g.x)), max(A.y - A.h / 2 + 40, min(A.y + A.h / 2 - 40, g.y)) end
      g.shoveX, g.shoveY = sx - sx / d * go, sy - sy / d * go
    end
  end
end
function R.calm(e) e.angry, e.aggro, e.mad, e.give, e.back, e.tied = 0, 1, nil, nil, nil, nil end      -- 집에서 처음처럼
-- 어그로 게이지 한 걸음. 돌려주는 값: 나에게 맞서는가. off = 내가 안전지대에 있거나 쓰러졌다
local function temper(g, e, dt, d2, far, off)
  local sight = R.sight(e)
  e.tied = far >= R.LEASH ^ 2 or nil
  if e.back and far < R.LEASH_BACK ^ 2 then e.back = nil end
  local inside = d2 < sight * sight and not e.tied
  if off then if e.mad then e.mad, e.give, e.aggro, e.angry = nil, true, 0, 0 end      -- 상대가 사라졌다: 바로 포기
  elseif not e.mad and not e.back and (inside or e.angry > 0 and not e.tied) then
    if e.angry > 0 then e.aggro = 1 end
    e.mad, e.give = true, nil
  end
  if e.mad then
    if inside then e.aggro = min(1, (e.aggro or 1) + dt / R.AGGRO_NEAR) else e.aggro = (e.aggro or 1) - dt / R.AGGRO_TIME end
    if e.aggro <= 0 then e.mad, e.give, e.aggro, e.angry, e.back = nil, true, 0, 0, e.tied end
  else
    e.aggro = min(1, (e.aggro or 1) + dt / R.AGGRO_HOME)
    if e.give and far <= 100 and e.aggro >= 1 then e.give = nil end      -- 집에 왔고 다 찼다
  end
  return e.mad
end
local function enemies(g, dt, home)
  local shooter = R.leadFar(g)
  for i = 1, #g.near do
    local e = g.near[i]
    if e.dead <= 0 then
      e.born = min(1, e.born + dt * 2)
      local dx, dy = g.x - e.x, g.y - e.y
      local d2 = dx * dx + dy * dy
      e.angry, e.slow = max(0, e.angry - dt), max(0, e.slow - dt)
      if e.dazeCd then e.dazeCd = e.dazeCd > dt and e.dazeCd - dt or nil end
      if e.venom then if e.back then e.venom, e.venomT = nil, nil else venom(g, e, dt) end end
      local far = (e.x - e.hx) ^ 2 + (e.y - e.hy) ^ 2
      local sight = R.sight(e)
      local chase = false                                  -- 상자는 쫓지 않는다
      if e.dun then
        if e.back and far < 300 ^ 2 then e.back = nil elseif far >= R.LEASH_DUN ^ 2 then e.back = true end
        chase = e.kind ~= "box" and not home and g.down <= 0 and (d2 < sight * sight or e.angry > 0) and not e.back
      elseif e.kind ~= "box" then chase = temper(g, e, dt, d2, far, home or g.down > 0) or false end
      if (e.kind == "elite" or e.kind == "boss") and chase and e.angry > 0 and shooter then e.rage = min(R.RAGE_MAX, (e.rage or 0) + R.RAGE * dt) else e.rage = 0 end
      local d = max(1, sqrt(d2))
      local reach = R.REACH
      if d < reach then
        if (e.rangeT or 0) == 0 then e.swing = min(e.swing, 0) end   -- 들어온 순간 먼저 친다
        e.rangeT = (e.rangeT or 0) + dt
      else e.rangeT = 0 end
      local tx, ty = 0, 0
      if e.cast > 0 then                                  -- 신수의 내려치기: 붉은 원을 피한다
        e.cast = e.cast - dt
        if e.cast <= 0 then
          emit(g, "slam", e.cx, e.cy, R.CAST_RADIUS)
          if (g.x - e.cx) ^ 2 + (g.y - e.cy) ^ 2 < R.CAST_RADIUS ^ 2 then hurt(g, e.atk * 2) end
        end
      elseif (e.daze or 0) > 0 then                       -- 양에게 밀린 동안: 뒤로 미끄러지고 잠깐 멈춘다
        local go = min(dt, max(0, e.daze - (R.DAZE - .15))) / .15 * (e.pushBy or R.PUSH)
        if go > 0 then e.x, e.y = R.move(e.dir, e.x, e.y, e.pushX * go, e.pushY * go) end
        e.daze, e.moved = e.daze - dt, true
      elseif e.root and not (chase and d < reach) then e.moved = true      -- 개가 파묻은 상대: 제자리에서만 때린다
      elseif chase then
        e.moved = true
        e.stroll = false
        if d > reach - 8 then tx, ty = dx / d, dy / d         -- 사거리 안쪽까지 다가온다
        elseif not e.root and R.bodyGap(g, e) > 4 then                       -- 그다음은 몸이 닿을 때까지 슬금슬금
          local v = R.CREEP * (e.slow > 0 and .5 or 1) * dt
          e.x, e.y = R.move(e.dir, e.x, e.y, dx / d * v, dy / d * v)
        end
        e.swing = e.swing - dt
        if d < reach and e.swing <= 0 then
          e.swing = R.foeCool(e)
          emit(g, "swing", e.x, e.y, e)
          e.rage = 0
          hurt(g, e.atk)
          if not g.moving and R.bodyGap(g, e) < 12 then       -- 붙어서 때리면 나도 살짝 밀린다
            local k = R.SHOVE * (1.3 - R.WEIGHT[e.kind] * .5)
            g.shoveX, g.shoveY = (g.shoveX or 0) + dx / d * k, (g.shoveY or 0) + dy / d * k
          end
        end
        if e.kind == "boss" or e.king or e.gate then
          e.wait = e.wait - dt
          if e.wait <= 0 then e.wait, e.cast, e.cx, e.cy = 3.2, R.CAST_TIME, g.x, g.y end
        end
      else
        if far > 100 and (e.moved or far > (R.ROAM + 8) ^ 2) then e.moved = true; local b = sqrt(far); tx, ty = (e.hx - e.x) / b, (e.hy - e.y) / b else e.moved = false; if e.kind ~= "box" then roam(e, dt) end end
        if e.kind ~= "box" then e.hp = min(e.maxHp, e.hp + e.maxHp * (e.back and R.BACK_HEAL or .15) * dt) end   -- 상자는 저절로 안 낫는다
      end
      if (tx ~= 0 or ty ~= 0) and not e.root then
        local v = (chase and shooter and R.FAR_CHASE + e.ring * 3 + (e.rage or 0) or 125 + e.ring * 9) * (e.slow > 0 and .5 or 1) * dt
        e.x, e.y = R.move(e.dir, e.x, e.y, tx * v, ty * v)
        if math.abs(tx) > .1 then e.face = tx > 0 and 1 or -1 end
        local s = M.safeAt(e.dir, e.x, e.y, 30)                  -- 섬 포탈 자리에는 못 들어온다(가운데 마을 광장은 들어온다)
        if s and not s.open then
          local ox, oy = e.x - s.x, e.y - s.y
          local r = max(1, sqrt(ox * ox + oy * oy))
          e.x, e.y = s.x + ox / r * (s.r + 30), s.y + oy / r * (s.r + 30)
        end
      end
    end
  end
end

-- 호리병의 정기를 내 것으로 담는다. bonus: 가득 채웠을 때의 덤
function R.bank(g, bonus)
  if g.pouch <= 0 then return end
  local gold = g.pouch * (bonus or 1)
  g.gold, g.pouch = g.gold + gold, 0
  emit(g, "bank", g.x, g.y, gold)
end

-- 포탈로 다른 섬 마을에 간다. 마을이나 쉼터의 포탈 위에서만 된다
function R.travel(g, island)
  if g.down > 0 or not M.REGIONS[island] or island > M.TOWN or not M.onPad(g.island, g.x, g.y) then return false end
  R.bank(g)
  local x, y = M.homeAt(island)
  g.island, g.x, g.y, g.scan, g.pad = island, x, y, 0, false
  for i = #g.near, 1, -1 do g.near[i] = nil end
  for i = #g.waiting, 1, -1 do g.waiting[i] = nil end
  emit(g, "arrive", x, y, island)
  return true
end

-- 건너가기 포탈: 켜진 포탈에 들어서기만 하면 마주 보는 섬의 포탈 앞으로 바로 건너간다. 들고 있는 정기는 그대로다
function R.cross(g, to)
  local x, y = M.landing(g.island, to)
  if not x then return false end
  g.island, g.x, g.y, g.scan, g.pad = to, x, y, 0, false
  for i = #g.near, 1, -1 do g.near[i] = nil end
  for i = #g.waiting, 1, -1 do g.waiting[i] = nil end
  emit(g, "arrive", x, y, to)
  return true
end

-- 동굴 문(den.lua): 걸어 들어가면 굴 안으로, 굴 안의 문은 다음 굴이나 밖으로
function R.enterDoor(g, door)
  local x, y = M.doorLanding(g.island, door.to)
  if not x then return false end
  g.island, g.x, g.y, g.scan, g.pad = door.to, x, y, 0, false
  for i = #g.near, 1, -1 do g.near[i] = nil end
  for i = #g.waiting, 1, -1 do g.waiting[i] = nil end
  emit(g, "arrive", x, y, door.to)
  return true
end

-- ── 경험치 던전(2026-12-31): 가운데 마을 결투장에서 싸운다. 끝나면 들어온 자리로 돌아간다 ──
function R.enterDungeon(g, i)
  if g.dun or g.down > 0 or not Tasks.dunOpen(g, i) then return false end
  local week = i == Tasks.WEEK_DUN                  -- 요일 던전: 경험치 대신 조각과 오행 능력치
  local d, A = week and Tasks.WEEK_STAGE[Tasks.weekStage(g)] or Tasks.DUNGEONS[i], M.ARENA
  g.dunUsed[i] = g.dunUsed[i] + 1
  if not week then Tasks.add(g, Tasks.DUNGEON) end
  g.dun = { i = i, time = Tasks.DUN_TIME, kills = 0, born = 0, exp = 0, each = week and 0 or R.expNeed(g.level) * d.exp, ring = d.ring, week = week and Tasks.weekday(g.taskDay) or nil, stage = d, shards = 0, gained = 0, island = g.island, x = g.x, y = g.y }
  g.island, g.x, g.y, g.scan, g.pad, g.hp = M.TOWN, A.x, A.y, 0, false, g.stats.hp
  for k = #g.near, 1, -1 do g.near[k] = nil end
  for k = #g.waiting, 1, -1 do g.waiting[k] = nil end
  emit(g, "dunStart", g.x, g.y, i)
  return true
end
-- 바위 깨기: 결투장 한가운데 바위 하나. 상자처럼 가만히 있고 때리지도 낫지도 않는다
function R.enterRock(g)
  if g.dun or g.down > 0 then return false end
  local A = M.ARENA
  g.dun = { rock = g.rockNo, time = Tasks.ROCK_TIME, kills = 0, born = 1, exp = 0, island = g.island, x = g.x, y = g.y }
  g.island, g.x, g.y, g.scan, g.pad, g.hp, g.target = M.TOWN, A.x, A.y + 110, 0, false, g.stats.hp, nil
  for k = #g.near, 1, -1 do g.near[k] = nil end
  for k = #g.waiting, 1, -1 do g.waiting[k] = nil end
  local e = place(g, "box", 1, M.TOWN, A.x, A.y)
  e.rock, e.dun, e.town, e.size, e.evade, e.atk = g.rockNo, true, true, R.ROCK_SIZE, 0, 0
  e.maxHp = Tasks.rockHp(g.rockNo); e.hp = e.maxHp
  emit(g, "rockStart", g.x, g.y, g.rockNo)
  return true
end
R.ROCK_SIZE = 230                                 -- 맞는 연출이 놓이는 몸 크기(그림은 더 크다)
local function wave(g)                -- 다음 한 떼: 결투장 가장자리에서 둘러싸고 온다
  local u, A = g.dun, M.ARENA
  local pool = u.week and Tasks.WEEK_ANIMALS[u.week]
  for k = 1, Tasks.DUN_WAVE do
    local at = (k + g.draw(100) / 100) / Tasks.DUN_WAVE * 2 * pi
    local animal = pool and pool[g.draw(#pool) + 1] or g.draw(12)
    local e = place(g, "wild", u.ring, M.TOWN, A.x + cos(at) * (A.w / 2 - 80), A.y + sin(at) * (A.h / 2 - 60), animal)
    e.element, e.town, e.dun, e.exp, e.angry = G.branchElement(animal), true, true, u.each, Tasks.DUN_TIME
    if u.week then e.gift, e.gain = "stat", e.gain * Tasks.WEEK_GAIN end
    u.born = u.born + 1
  end
  g.scan = 0
end
function R.leaveDungeon(g)
  local u = g.dun
  if not u then return false end
  g.dun = nil
  local n = 0
  for k = 1, #g.enemies do local e = g.enemies[k]; if not e.dun then n = n + 1; g.enemies[n] = e end end
  for k = #g.enemies, n + 1, -1 do g.enemies[k] = nil end
  for k = #g.near, 1, -1 do g.near[k] = nil end
  g.island, g.x, g.y, g.scan, g.pad, g.hp = u.island, u.x, u.y, 0, true, max(g.hp, g.stats.hp * .5)   -- pad: 포탈 위에서 들어왔어도 창이 바로 열리지 않게
  if u.rock then emit(g, "rockEnd", g.x, g.y, u.rock, u.kills, u.part); return true end
  if u.week then
    if u.kills >= Tasks.DUN_COUNT then              -- 다 잡음: 그날 동물 하나의 더 높은 등급 조각
      local pool, t = Tasks.WEEK_ANIMALS[u.week], u.stage.grade
      local a = pool[g.draw(#pool) + 1]
      R.addShards(g, a, t, u.stage.bonus)
      emit(g, "weekBonus", g.x, g.y, a * 10 + t, u.stage.bonus)
    end
  elseif u.kills >= Tasks.DUN_COUNT then g.gold = g.gold + Tasks.amount(g, "gold", Tasks.DUNGEONS[u.i].gold) end
  emit(g, "dunEnd", g.x, g.y, u.kills, u.exp, u)
  return true
end
local function dungeon(g, dt)
  local u = g.dun
  if u.rock then
    if u.broken then u.broken = u.broken - dt; if u.broken <= 0 then R.leaveDungeon(g) end; return end
    if u.time <= 0 then
      for k = 1, #g.enemies do local e = g.enemies[k]; if e.rock then u.part = 1 - e.hp / e.maxHp end end      -- 얼마나 깼나(다음에 견주어 보게)
      R.leaveDungeon(g); return
    end
    u.time = u.time - dt
    return
  end
  u.time = u.time - dt
  if u.over or u.time <= 0 or u.kills >= Tasks.DUN_COUNT then R.leaveDungeon(g)
  elseif u.kills >= u.born then wave(g) end
end
-- 퀘스트 보상 받기(what·i는 tasks.lua T.can)
function R.claimTask(g, what, i)
  local kind, n = Tasks.claim(g, what, i)
  if not kind then return false end
  emit(g, "task", g.x, g.y, kind, n)
  return true
end

-- 7일 출석: 밀린 것까지 모두 받는다 → 받은 마지막 날(못 받으면 nil). 일곱째 날 용 영수는 아직 없으면 바로 내 동물이 된다
function R.claimAttend(g)
  local A, last = R.Attend, nil
  while A.can(g) do
    local day, kind, n = A.claim(g)
    last = day
    if kind == "animal" then
      R.addShards(g, A.ANIMAL, A.TIER, n)
      if R.levelOf(g, A.ANIMAL, A.TIER) < 1 then R.obtain(g, A.ANIMAL, A.TIER) end
    end
  end
  return last
end

-- dt초 진행. mx, my: 끄는 방향(길이 0..1)
function R.step(g, dt, mx, my)
  if g.pending > 0 then return end
  if g.reset then
    g.reset = nil
    g.island, g.restAt, g.spill = M.TOWN, M.TOWN, 0    -- 새 운은 가운데 마을에서
    g.x, g.y = M.homeAt(M.TOWN)
    g.restX, g.restY = g.x, g.y
    R.refresh(g); g.hp = g.stats.hp; R.populate(g)
  end
  local day = R.isDay(g)
  g.clock = ((g.clock or 0) + dt) % (R.DAY_TIME * 2)
  if R.isDay(g) ~= day then emit(g, "sky", g.x, g.y) end
  if g.dun then dungeon(g, dt) end
  local s = g.stats
  scan(g, dt)
  if g.down > 0 then
    g.down = g.down - dt
    if g.down <= 0 then g.island = g.restAt; g.down, g.x, g.y, g.hp, g.scan = 0, g.restX, g.restY, s.hp, 0 end
    enemies(g, dt, true)
    return
  end
  local len = sqrt(mx * mx + my * my)
  if len > 1 then mx, my = mx / len, my / len end
  g.moving = len > .1
  g.swiftT = max(0, g.swiftT - dt)
  -- 부스터: 끝까지 밀고 있으면 0.4초에 걸쳐 붙고, 놓으면 금방 식는다
  g.shotT = max(0, (g.shotT or 0) - dt)
  g.runT = g.moving and min(R.CHARGE_FULL + .3, g.runT + dt) or max(0, g.runT - dt * 3)      -- 말이 달린 시간
  local road, was = M.onRoad(g.island, g.x, g.y), g.roadT or 0
  g.roadT = road and 1 or (was < 1 or g.shotT > 0) and max(0, was - dt / R.ROAD_FADE) or 0      -- 1 = 길 위, 0 = 길 밖
  if len >= .98 and (road or g.shotT <= 0) then g.boost = min(1, (g.boost or 0) + dt * 2.5)
  else g.boost = max(0, (g.boost or 0) - dt * (len >= .98 and g.roadT > 0 and 1 / R.ROAD_FADE or 5)) end
  if g.moving then
    g.road = road
    local v = s.speed * (1 + (R.ROAD - 1) * g.roadT) * (1 + R.BOOST * g.boost) * (g.swiftT > 0 and 1 + R.SWIFT or 1) * dt       -- 길 위에서는 빠르다
    local n = g.rush or 1                            -- 연습 모드의 "빠르게": 같은 걸음을 여러 번 나눠 걷는다(벽·문을 뚫고 지나가지 않게)
    for _ = 1, n do g.x, g.y = R.move(g.island, g.x, g.y, mx * v, my * v) end
    if g.dun then                                                  -- 던전에서는 결투장 밖으로 못 나간다
      local A = M.ARENA
      g.x, g.y = max(A.x - A.w / 2 + 40, min(A.x + A.w / 2 - 40, g.x)), max(g.dun.rock and A.y + 30 or A.y - A.h / 2 + 40, min(A.y + A.h / 2 - 40, g.y))      -- 바위 뒤로는 못 간다
    end
    if math.abs(mx) > .1 then g.face = mx > 0 and 1 or -1 end
  end
  local gate = M.gateAt(g.island, g.x, g.y)
  local shut = gate and not R.gateOpen(g, g.island, gate)
  if shut and not g.shut then emit(g, "gateShut", gate.x, gate.y, R.gateFoe(g.island, gate)) end      -- 꺼진 포탈: 올라설 때 한 번만 알린다
  g.shut = shut
  if gate and not shut then R.cross(g, gate.to) end
  local door = not gate and g.down <= 0 and M.doorAt(g.island, g.x, g.y)
  if door then R.enterDoor(g, door) end
  local spot = M.safeAt(g.island, g.x, g.y)
  local home = spot and spot.heal and spot                       -- 회복·부활·정기 담기: 가운데 마을 광장뿐
  local shelter = spot and not spot.open                          -- 섬 포탈 자리: 몬스터가 못 들어오고 싸우지 않는다
  g.calm = g.calm + dt
  g.hp = min(s.hp, g.hp + (home and s.hp * .3 or (s.hp * s.regen * s.regenSpeed + s.regenFlat) * (g.calm > 3 and 2 or 1)) * dt)
  if home then
    if g.restAt ~= g.island or g.restX ~= home.x or g.restY ~= home.y + 90 then   -- 들른 마을에서 다시 깨어난다
      g.restAt, g.restX, g.restY = g.island, home.x, home.y + 90
      emit(g, "rest", g.x, g.y, home.village)
    end
    R.bank(g)
  end
  if g.island == M.TOWN and Gear.questDone(g) then R.claimQuest(g) end   -- 의뢰 NPC 곁에 가면 저절로 보고
  -- 포탈에 올라서면 한 번만 알린다(내려왔다가 다시 올라서야 또 열린다)
  local pad = M.onPad(g.island, g.x, g.y)
  if pad and not g.pad then emit(g, "portal", g.x, g.y) end
  g.pad = pad
  if g.spill > 0 and g.spillAt == g.island and (g.x - g.spillX) ^ 2 + (g.y - g.spillY) ^ 2 < 70 ^ 2 then
    g.gold = g.gold + g.spill
    emit(g, "found", g.x, g.y, g.spill)
    g.spill = 0
  end
  -- 물기: 닿는 거리의 가장 가까운 상대를 저절로 문다
  local far = R.leadFar(g)
  g.aim = g.moving and 0 or (g.aim or 0) + dt               -- 원거리: 멈춰서 겨눈 시간
  g.bite = g.bite - dt * s.haste
  R.skillTick(g, dt)
  if g.bite <= 0 and not shelter and (not far or g.aim >= R.FAR_STOP) then
    local e = nearest(g, R.leadReach(g))
    if e and not far and e.kind ~= "box" and (e.rangeT or 0) < R.FIRST_GAP then e = nil end   -- 상대가 먼저 친 뒤에 문다
    if e then
      g.bite = R.leadCool(g)
      g.face = e.x > g.x and 1 or -1
      g.target = e
      g.charge = g.runT > R.CHARGE_FROM and min(1, (g.runT - R.CHARGE_FROM) / (R.CHARGE_FULL - R.CHARGE_FROM)) or false; g.runT = 0      -- 0~1
      if g.charge then g.charged = (g.charged or 0) + 1 end
      if far then fire(g, g, 1, g.animal, e, g.x, g.y - 40) else attack(g, g, 1, g.animal, e, nil, R.leadPower(g)) end
    end
  end
  g.sheltered = shelter and true or false
  pals(g, dt, shelter)
  arrows(g, dt, shelter)
  pecks(g, dt)
  Style.step(g, dt)
  enemies(g, dt, shelter)
  bodies(g, dt, shelter)
end

-- 축지부(2026-12-31 사용자 요청: 이동속도 올리는 아이템, 수치는 임시): 한 장에 5분 동안 걸음 +40%. 이어 쓰면 시간이 쌓인다(30분까지)
-- 이름은 먼 길을 줄여 걷는다는 옛이야기 축지법에서 왔다. 효과는 게임이 정한 것
R.SWIFT, R.SWIFT_TIME, R.SWIFT_MAX = .4, 300, 1800
function R.useSwift(g)
  if g.swift < 1 or g.swiftT >= R.SWIFT_MAX then return false end
  g.swift, g.swiftT = g.swift - 1, min(R.SWIFT_MAX, g.swiftT + R.SWIFT_TIME)
  emit(g, "swift", g.x, g.y)
  return true
end

-- 가운데 마을 의뢰 NPC 곁인가
function R.near(g, at) return g.island == M.TOWN and (g.x - at.x) ^ 2 + (g.y - at.y) ^ 2 < M.TALK * M.TALK end
-- 상점에서 금화로 산다(행운 향 · 장신구 실패 한도 +1)
-- 가운데 마을 안인가: 상점 단추·의뢰소를 눌러 연 창에서는 마을 어디서나 사고 보고한다(2026-12-30 사용자 요청)
function R.inTown(g) return g.island == M.TOWN end
function R.buy(g, what, slot)
  if not R.inTown(g) then return false end
  return Gear.buy(g, what, slot)
end
-- 장신구를 주문서로 강화(어디서나). useIncense: 행운 향을 쓴다. 돌려주는 값: "ok" · "fail" · nil(못 함)
function R.upgradeGear(g, slot, useIncense)
  local r = Gear.upgrade(g, slot, useIncense)
  if r == "ok" then R.refresh(g) end
  if r then emit(g, r == "ok" and "gearUp" or "gearFail", g.x, g.y, slot, g.gearLv[slot]) end
  return r
end
-- 의뢰 NPC에게 보고하고 주문서를 받는다
function R.claimQuest(g, tapped)
  if not (R.near(g, M.NPC) or tapped and R.inTown(g)) then return nil end   -- 곁에 가거나, 의뢰 창에서 보고
  local n = Gear.claim(g)
  if n then emit(g, "quest", g.x, g.y, n) end
  return n
end

-- 옛 저장에 사주를 붙인다: 자란 것은 그대로 두고 시작 섬과 새길 간지만 정한다
function R.setBirth(g, start)
  g.home, g.natal, g.born, g.birth, g.sex = start.home, start.natal, 1, start.date or { 0, 0, 0, -1 }, start.sex or 0
  g.island, g.x, g.y = M.TOWN, M.homeAt(M.TOWN)
  g.restAt, g.restX, g.restY = M.TOWN, g.x, g.y
  g.scan, g.pad = 0, false
  R.carve(g); R.refresh(g)
end

-- ── 네 기둥(명식) ──
-- 빈 기둥에 내 사주의 간지를 새긴다(사주를 모르면 아무 간지). 기둥은 돈으로 올리지 않고 복으로 바꾸기만 한다
function R.carve(g)
  for i = 1, 4 do
    if g.hand[i] < 0 then g.hand[i] = g.natal[i] >= 0 and g.natal[i] or g.draw(60) end
  end
end
-- 명식판 리롤(2026-12-29 사용자 결정): 기둥 하나·행(천간 넷 또는 지지 넷)·전체·칸 하나.
-- 기둥은 늘 60갑자 번호(0~59)라 천간과 지지의 음양이 같다(양간+양지, 음간+음지). 칸 하나를 바꿀 때도 같은 음양 글자만 고른다.
-- 명식판을 열 때마다 무료 2회, 그다음부터 한 번에 다이아(luck) 1개. 무료 횟수는 저장하지 않는다.
-- 음양 전환(R.flip)은 비용 없이 몇 번이든(2026-12-29 사용자 결정)
R.FREE_ROLLS, R.ROLL_COST = 2, 1
-- 확정(2026-12-29 사용자 결정): 명식판을 열 때 지금 명식을 g.keep에 남긴다. 확정을 누르면 새 명식을 쓰고,
-- 확정 없이 닫으면 남긴 명식으로 되돌린다. 리롤에 쓴 다이아는 돌려주지 않는다
-- 뽑기 비용(2026-12-31 사용자 결정): ×1 뽑기 = 금전 10, ×10 뽑기 = 그 10배인 100. 모자라면 열지 않고 false. 확정 없이 닫아도 돌려주지 않는다
-- many: ×10 뽑기(명식판 앞 뽑기 화면). 이 판의 리롤은 무료 2번 뒤 한 번에 다이아 10개, 확정하면 조각 10배(공명 조각도 기둥마다 10개)
R.DRAW_COST = 10
function R.drawCost(many) return many and R.DRAW_COST * R.MANY or R.DRAW_COST end
function R.openBoard(g, many)
  local cost = R.drawCost(many)
  if g.gold < cost then return false end
  g.gold = g.gold - cost
  local h = g.hand
  g.keep = { h[1], h[2], h[3], h[4] }
  -- 열 때마다 새 명식 네 기둥(2026-12-30 사용자 결정): 잘 나왔으면 리롤 없이 바로 확정해도 된다. 확정 없이 닫으면 남긴 명식으로 되돌린다
  for i = 1, 4 do h[i] = g.draw(60) end
  R.refresh(g)
  g.freeRolls, g.many, g.rolledMany = R.FREE_ROLLS, false, false
  if many then g.many, g.rolledMany = true, true end
  R.clearGot(g)                                    -- 이번 확정으로 기둥마다 얻은 조각(확정 연출)
  return true
end
-- 동물 조각(2026-12-30 사용자 결정): 확정을 누르면 네 기둥마다 그 띠 동물 조각을 받는다.
--   · 공명 안 한 기둥: 새끼 조각 1개.
--   · 공명한 기둥: 같은 동물 공명 수에 따라 조각 배수만 커진다(R.TIMES: 1 → ×2, 2 → ×4, 3 → ×8, 4 → ×16), 기둥마다 따로.
--     등급은 **기둥마다 한 번** 뽑아 그 기둥의 조각은 모두 같은 등급이다(2027-01-01 사용자 결정: "2개 이상 조각은 무조건 똑같은 것", ×10도 같다).
--     확률은 **판 위 공명 기둥 수**(동물 상관없이 1~4개)에 따라 조금씩 오른다(R.GRADE_ODDS, 2027-01-01 사용자 결정: "공명이 되면 확률은
--     조금씩 올려주면 좋겠다. 광고를 보게 하고 싶다" → 리롤로 공명을 하나 더 만들 때마다 공명한 기둥 모두가 좋아진다.
--     2027-01-02 사용자 결정: "확률에 비해 메리트가 너무 작다. 새끼에서 깎고 확률을 더 올려줘" → 2개부터 크게 오르고, 4개면 새끼가 아예 안 나온다)
-- ×10(g.many): 무료 2번은 그대로 있고(2026-12-31 사용자 결정), 그다음 리롤 한 번에 다이아 10개. 이번에 ×10 리롤을 한 번이라도 했고 ×10을 고른 채 확정하면 조각 10배.
R.MANY = 10
-- ▼ 조정하는 곳은 이 두 줄뿐이다. 설명서의 배수·확률 그림은 여기서 저절로 바뀐다
R.TIMES = { 2, 4, 8, 16 }                -- 공명 1·2·3·4개 → 기둥마다 조각 몇 개(공명 0개는 1개)
R.GRADE_ODDS = {                         -- 공명한 기둥의 조각이 새끼·성체·왕·영수일 확률(%, 줄마다 합 100, 소수점 셋째 자리까지)
  { 81, 15, 3.5, .5 },                   -- 판에 공명 기둥 1개
  { 55, 30, 14, 1 },                     -- 2개(2~4개 줄은 2027-01-02 사용자가 정한 값)
  { 15, 50, 25, 10 },                    -- 3개
  { 0, 45, 30, 25 },                     -- 4개
}
-- 명식판의 삼합·방합(신수 조각)은 완전히 없앴다(2027-01-01 사용자 결정). 신수는 세 동물의 왕 조각을 합쳐서만 만든다(R.trade)
function R.times(n) return n < 1 and 1 or R.TIMES[n] end
function R.toggleMany(g) g.many = not g.many end
function R.setMany(g, on) g.many = on and true or false end
function R.clearGot(g)
  local got = g.boardGot or {}
  for i = 1, 4 do                                  -- 기둥마다: 동물, 등급, 조각 수
    local p = got[i] or {}
    p.animal, p.grade, p.n = -1, 0, 0
    got[i] = p
  end
  g.boardGot = got
end
R.ODDS_SIDES = 100000
function R.resonant(g)                 -- 판 위 공명 기둥 수(동물 상관없이)
  local n = 0
  for i = 1, 4 do if g.hand[i] >= 0 and G.resonates(g.hand[i]) then n = n + 1 end end
  return n
end
function R.rollGrade(r, all)           -- r: 0..99999, all = 판 위 공명 기둥 수(1~4)
  local odds = R.GRADE_ODDS[all]
  for t = 4, 2, -1 do local w = round(odds[t] * 1000); if r >= R.ODDS_SIDES - w then return t end r = r + w end
  return 1                             -- 남는 몫은 새끼
end
-- 기둥 하나의 등급: 공명(n)이 있으면 표의 all째 줄대로 한 번 뽑고, 없으면 새끼
function R.drawGrade(g, n, all) return n < 1 and 1 or R.rollGrade(g.draw(R.ODDS_SIDES), all) end
function R.confirmBoard(g)
  if not g.keep then return 0 end                -- 판이 열려 있을 때만(확정은 한 번 열 때 한 번)
  g.keep = nil
  R.clearGot(g)
  local counts, k = G.resonanceCounts(g.hand), (g.many and g.rolledMany) and R.MANY or 1
  local sum, all = 0, R.resonant(g)
  for i = 1, 4 do
    local c = g.hand[i]
    if c >= 0 then
      local a, p = c % 12, g.boardGot[i]
      local same = G.resonates(c) and counts[a + 1] or 0   -- 이 기둥과 같은 동물 공명 수(공명 안 한 기둥은 0)
      local n = R.times(same) * k
      p.animal, p.grade, p.n = a, R.drawGrade(g, same, all), n
      local s = g[R.SH[p.grade]]; s[a + 1] = s[a + 1] + n
      sum = sum + n
    end
  end
  g.rolledMany = false
  Tasks.add(g, Tasks.BOARD)
  emit(g, "shards", g.x, g.y, sum)
  return sum
end
function R.closeBoard(g)
  local k = g.keep
  if not k then return false end
  for i = 1, 4 do g.hand[i] = k[i] end
  g.keep = nil
  R.refresh(g)
  return true
end
function R.rollCost(g)
  if (g.freeRolls or 0) > 0 then return 0 end                   -- 무료 2번은 ×1·×10 모두
  return g.many and R.ROLL_COST * R.MANY or R.ROLL_COST
end
function R.canRoll(g) return g.hand[1] >= 0 and g.luck >= R.rollCost(g) end
local function payRoll(g)
  if not R.canRoll(g) then return false end
  if (g.freeRolls or 0) > 0 then g.freeRolls = g.freeRolls - 1 else g.luck = g.luck - R.rollCost(g) end
  if g.many then g.rolledMany = true end
  return true
end
-- 기둥 다시 뽑기: 지금과 천간 오행도, 지지 동물도 다른 60갑자 40개 중에서 고르게(rok 규칙)
function R.redraw(old, draw)
  if old < 0 then return draw(60) end
  local k = draw(40)
  for n = 0, 59 do
    if G.stemElement(n) ~= G.stemElement(old) and n % 12 ~= old % 12 then
      if k == 0 then return n end
      k = k - 1
    end
  end
end
-- 한 칸 바꾸기: row 0 = 천간, 1 = 지지. 다른 칸은 그대로, 음양이 같은 다른 글자로(천간 4개·지지 5개 중)
function R.changeCell(c, row, draw)
  local stem, branch, parity = c % 10, c % 12, c % 2
  if row == 0 then
    local pick = parity + 2 * draw(4)
    if pick >= stem then pick = pick + 2 end
    return G.index(pick, branch)
  end
  local pick = parity + 2 * draw(5)
  if pick >= branch then pick = pick + 2 end
  return G.index(stem, pick)
end
function R.reroll(g, i)                -- 기둥 하나
  if g.hand[i] < 0 or not payRoll(g) then return false end
  g.hand[i] = R.redraw(g.hand[i], g.draw)
  R.refresh(g)
  return true
end
function R.rerollCell(g, i, row)       -- 칸 하나(천명록 규칙: 칸을 누르면 그 칸만). 같은 음양 안 다른 글자로
  if g.hand[i] < 0 or not payRoll(g) then return false end
  g.hand[i] = R.changeCell(g.hand[i], row, g.draw)
  R.refresh(g)
  return true
end
function R.rerollRow(g, row)           -- 행: 0 = 천간 넷, 1 = 지지 넷
  if not payRoll(g) then return false end
  for i = 1, 4 do if g.hand[i] >= 0 then g.hand[i] = R.changeCell(g.hand[i], row, g.draw) end end
  R.refresh(g)
  return true
end
function R.rerollAll(g)                -- 네 기둥 모두
  if not payRoll(g) then return false end
  for i = 1, 4 do if g.hand[i] >= 0 then g.hand[i] = R.redraw(g.hand[i], g.draw) end end
  R.refresh(g)
  return true
end
function R.flip(g, i)                  -- 음양 전환: 비용 없음
  if g.hand[i] < 0 then return false end
  g.hand[i] = G.flip(g.hand[i])
  R.refresh(g)
  return true
end

-- ── 동물 강화·칸 바꾸기 ──
-- t: 등급(1 새끼 ~ 4 영수). 그 등급 조각 둘(R.shardNeed(0))로 얻는다. 얻은 뒤의 레벨은 사냥으로 오른다(R.feedAnimals)
function R.canObtain(g, a, t) return g[R.LV[t or 1]][a + 1] < 1 and g[R.SH[t or 1]][a + 1] >= R.shardNeed(0) end
function R.obtain(g, a, t)
  t = t or 1
  if not R.canObtain(g, a, t) then return false end
  local i, s = a + 1, g[R.SH[t]]
  s[i], g[R.LV[t]][i], g[R.AXP[t]][i] = s[i] - R.shardNeed(0), 1, 0
  R.refresh(g)
  emit(g, "obtain", g.x, g.y, a, 1, t)                     -- 새 등급을 얻어도 칸 등급은 그대로(칸에 넣을 때 고른다)
  return true
end
function R.promote(g, a, t)            -- 승급: 조각 + 승급석
  if not R.canPromote(g, a, t) then return false end
  local i, r = a + 1, g[R.RANK[t]]
  local s = R.RANK_STEPS[r[i] + 1]
  g[R.SH[t]][i], g.stones, r[i] = g[R.SH[t]][i] - s.shards, g.stones - s.stones, r[i] + 1
  climb(g, a, t)                                    -- 관문에서 기다리던 경험치로 바로 오른다
  R.refresh(g)
  emit(g, "rank", g.x, g.y, a, r[i], t)
  return true
end
function R.canGrowAny(g, a)            -- 어느 등급이든 얻거나 승급할 수 있으면(십이지 단추의 금빛 점)
  for t = 1, 4 do if R.canObtain(g, a, t) or R.canPromote(g, a, t) then return true end end
  return false
end
-- ── 신수·계절 동물(2026-12-29 시작, 2027-01-01 사용자 결정으로 다시 짬) ──
-- 등급 없이 한 단계. 정해진 띠 동물 셋의 **왕 조각 1개씩**을 합치면 그 신수 조각 1개. 조각으로 레벨을 올린다(필요 조각·5레벨마다 속성·10레벨마다 스킬은 동물과 같다. 승급만 없다).
-- 어느 칸에나 넣는다(대장도, 2027-01-01 사용자 결정). 청룡·주작·백호·현무 = 공격이 센 신수, 봄·여름·가을·겨울 = 팀을 돕는 신수.
-- 전통 개념: 신수 셋은 삼합(세 지지가 한 오행 국을 이룸 — 亥卯未 목국, 寅午戌 화국, 巳酉丑 금국, 申子辰 수국)을 그 오행의 사신에 짝지었다.
--   계절 동물은 방합(같은 계절 세 지지 — 寅卯辰 봄, 巳午未 여름, 申酉戌 가을, 亥子丑 겨울).
-- 게임이 정한 것: 짝짓기·합치기·스킬·수치(모두 임시 수치). 황룡(토)은 토국 삼합이 없어 아직 없다.
-- atk = 공격 배율. 공격 스킬: power(평타의 몇 배), wide(둘레에는 그만큼), sure·burn·heal·slow. 버프: kind(R.BUFFS), buff(비율)
R.HOLY_STEP, R.HOLY_WIDE = .5, 150               -- 공격 스킬 강화 한 단계마다 +.5배, 둘레 반지름
R.HOLY_BUFF_STEP, R.HOLY_AURA = .2, .05          -- 버프 강화 한 단계마다 +20%(5단계면 2배), 계절 동물은 곁에 있기만 해도 팀 공격 +5%
R.HOLY = {
  { name = "청룡", set = G.trios[1], art = "divine/azure-dragon", element = 0, atk = 1.7, skills = {      -- 亥卯未 목국
    { name = "번개 발톱", text = "한 방을 세게", tell = "한 마리를 번개처럼 세게 할퀴어요", power = 4.5 }, { name = "돌개바람", text = "둘레까지", tell = "회오리를 일으켜 둘레까지 때려요", power = 3.5, wide = .7 }, { name = "용의 숨", text = "세게 + 체력 회복", tell = "한 마리를 세게 때리고 내 체력도 채워요", power = 4.5, heal = .03 } } },
  { name = "주작", set = G.trios[2], art = "divine/vermilion-bird", element = 1, atk = 1.7, skills = {    -- 寅午戌 화국
    { name = "불 깃털", text = "불이 남음", tell = "불 깃털이 박혀 불이 붙고 계속 아파요", power = 3.5, burn = .4 }, { name = "불바다", text = "둘레까지", tell = "둘레를 불바다로 만들어 모두 태워요", power = 3.5, wide = .7 }, { name = "불사조", text = "아주 세게", tell = "불사조가 날아올라 한 마리를 아주 세게 때려요", power = 6 } } },
  { name = "백호", set = G.trios[3], art = "divine/white-tiger", element = 3, atk = 1.7, skills = {       -- 巳酉丑 금국
    { name = "할퀴기", text = "한 방을 세게", tell = "한 마리를 세게 할퀴어요", power = 4.5 }, { name = "칼바람", text = "둘레까지", tell = "날카로운 바람이 둘레까지 베어요", power = 3.5, wide = .7 }, { name = "번쩍 베기", text = "꼭 치명타", tell = "번쩍 베어요. 언제나 꼭 치명타예요", power = 4, sure = true } } },
  { name = "현무", set = G.trios[4], art = "divine/black-tortoise", element = 4, atk = 1.7, skills = {    -- 申子辰 수국
    { name = "물대포", text = "세게 + 느려짐", tell = "한 마리에게 센 물대포를 쏘고 느리게 해요", power = 4, slow = 1.5 }, { name = "큰 파도", text = "둘레까지 + 느려짐", tell = "큰 파도가 둘레까지 덮쳐 모두 느려져요", power = 3, wide = .7, slow = 1.5 }, { name = "등딱지 쿵", text = "아주 세게", tell = "등딱지로 한 마리를 아주 세게 내리찍어요", power = 6 } } },
  { name = "봄", look = "season/spring", set = G.seasons[1], element = 0, atk = .6, season = true, skills = {      -- 寅卯辰
    { name = "새싹", text = "최대 체력", tell = "팀에 있는 동안 내 최대 체력이 늘어나요", kind = "hp", buff = .1 }, { name = "봄비", text = "체력 회복", tell = "팀에 있는 동안 체력이 더 빨리 차요", kind = "regen", buff = .25 }, { name = "꽃바람", text = "모두 공격", tell = "팀에 있는 동안 모두의 공격이 세져요", kind = "all", buff = .08 } } },
  { name = "여름", look = "season/summer", set = G.seasons[2], element = 1, atk = .6, season = true, skills = {    -- 巳午未
    { name = "햇볕", text = "대장 공격", tell = "팀에 있는 동안 대장의 공격이 세져요", kind = "lead", buff = .1 }, { name = "소나기", text = "치명타 확률", tell = "팀에 있는 동안 치명타가 더 자주 나와요", kind = "crit", buff = .05 }, { name = "한여름", text = "치명타 피해", tell = "팀에 있는 동안 치명타가 더 아파져요", kind = "critDamage", buff = .25 } } },
  { name = "가을", look = "season/autumn", set = G.seasons[3], element = 3, atk = .6, season = true, skills = {    -- 申酉戌
    { name = "황금 들판", text = "받는 피해 줄임", tell = "팀에 있는 동안 맞아도 덜 아파요", kind = "guard", buff = .06 }, { name = "단풍", text = "피하기", tell = "팀에 있는 동안 공격을 더 자주 피해요", kind = "evade", buff = .04 }, { name = "가을걷이", text = "우두머리 피해", tell = "팀에 있는 동안 우두머리를 더 세게 때려요", kind = "boss", buff = .12 } } },
  { name = "겨울", look = "season/winter", set = G.seasons[4], element = 4, atk = .6, season = true, skills = {    -- 亥子丑
    { name = "눈꽃", text = "부하 공격", tell = "팀에 있는 동안 부하들의 공격이 세져요", kind = "pal", buff = .12 }, { name = "눈보라", text = "부하 빠르기", tell = "팀에 있는 동안 부하들이 더 빨리 때려요", kind = "haste", buff = .06 }, { name = "얼음 별", text = "부하 스킬 피해", tell = "팀에 있는 동안 부하들의 스킬이 세져요", kind = "palSkill", buff = .2 } } },
}
R.TRAIT[12], R.TRAIT[13], R.TRAIT[14], R.TRAIT[15] = "공격 신수", "공격 신수", "공격 신수", "공격 신수"
for a = 16, 19 do R.TRAIT[a] = "도움 신수" end
-- 합치기: 세 띠 동물의 왕 조각 1개씩 → 신수 조각 1개
R.HOLY_FROM = 3
function R.tradeMax(g, h)              -- 지금 합칠 수 있는 횟수(세 동물 중 가장 적은 것)
  local a, s = R.HOLY[h].set, g[R.SH[R.HOLY_FROM]]
  return min(s[a[1] + 1], s[a[2] + 1], s[a[3] + 1])
end
function R.trade(g, h, times)
  local n = min(times or 1, R.tradeMax(g, h))
  if n < 1 then return false end
  local s = g[R.SH[R.HOLY_FROM]]
  for _, a in ipairs(R.HOLY[h].set) do s[a + 1] = s[a + 1] - n end
  g.holy[h] = g.holy[h] + n
  emit(g, "trade", g.x, g.y, h, n)
  return true
end
-- 조각 교환(2026-12-30 사용자 결정): 같은 동물의 한 등급 조각 10개 → 다음 등급 조각 1개(새끼 → 성체 → 왕 → 영수)
R.EXCHANGE = 10
function R.canExchange(g, a, t) return t >= 1 and t < 4 and g[R.SH[t]][a + 1] >= R.EXCHANGE end
function R.exchange(g, a, t)
  if not R.canExchange(g, a, t) then return false end
  local i = a + 1
  g[R.SH[t]][i] = g[R.SH[t]][i] - R.EXCHANGE
  g[R.SH[t + 1]][i] = g[R.SH[t + 1]][i] + 1
  emit(g, "exchange", g.x, g.y, a, t + 1)
  return true
end
function R.canHolyUp(g, h) return g.hlv[h] < R.MAX_ALV and g.holy[h] >= R.shardNeed(g.hlv[h]) end
function R.canHolyAny(g) for h = 1, 8 do if R.canHolyUp(g, h) or R.tradeMax(g, h) > 0 then return true end end return false end      -- 신수 단추의 초록 화살표
function R.holyUp(g, h)
  if not R.canHolyUp(g, h) then return false end
  g.holy[h], g.hlv[h] = g.holy[h] - R.shardNeed(g.hlv[h]), g.hlv[h] + 1
  R.refresh(g)
  emit(g, "holyUp", g.x, g.y, h, g.hlv[h])
  return true
end
-- 팀 칸이 바뀐 뒤 마무리: 내 동물·부하·능력치를 다시 맞춘다. before = 바꾸기 전 대장 등급
local function settle(g, before)
  if g.team[1] == g.animal and R.heroTier(g) > before then emit(g, "evolve", g.x, g.y) end   -- 내 동물을 높은 등급으로 바꿈
  if g.animal ~= g.team[1] then g.animal = g.team[1]; emit(g, "swap", g.x, g.y, g.team[1]) end
  R.pals(g)
  R.refresh(g)
end
-- slot 칸에 동물 a를 등급 gr(없으면 가진 가장 높은 등급)로 넣는다(a = -1이면 뺀다). 1번째 칸을 바꾸면 내 동물이 바뀐다
function R.place(g, slot, a, gr)
  if not slot or slot < 1 or slot > R.teamOpen(g) then return false end
  local t = g.team
  local before = R.heroTier(g)
  if a < 0 then
    if slot == 1 or t[slot] < 0 then return false end
    t[slot], g.tgrade[slot] = -1, 0
  else
    gr = a > 11 and R.HOLY_GRADE or gr or R.grade(g, a)
    if gr < 1 or gr > 4 and a < 12 or R.levelOf(g, a, gr) < 1 then return false end
    if t[slot] == a and R.slotGrade(g, slot) == gr then return false end
    local from = R.usedAt(g, a, gr)                           -- 이미 다른 칸에서 쓰면 두 칸을 맞바꾼다
    if from == 1 and t[slot] < 0 then return false end      -- 대장 칸은 비울 수 없다
    if from then t[from], g.tgrade[from] = t[slot], R.slotGrade(g, slot) end
    t[slot], g.tgrade[slot] = a, gr
  end
  settle(g, before)
  return true
end
-- ── 전장 아래 동물 칸(2026-12-31 사용자 요청): 끌어서 자리 바꾸기 · 눌러서 바꿔 넣기 · 프리셋 다섯 ──
-- i번째 칸 동물을 j번째 칸으로 끌어다 놓기: 서로 자리를 바꾸고, 빈 칸이면 옮긴다. 대장 칸은 비울 수 없다
function R.swapSlots(g, i, j)
  local t = g.team
  if i == j or j < 1 or j > R.teamOpen(g) or not t[i] or t[i] < 0 or i == 1 and t[j] < 0 then return false end
  for k = 1, #g.pals do                          -- 부하끼리는 지금 선 자리에서 새 자리로 날아간다
    local p = g.pals[k]
    if p.slot == i then p.slot = j elseif p.slot == j then p.slot = i end
  end
  return R.place(g, j, t[i], R.slotGrade(g, i))
end
-- 십이지 창 "전체"(2027-01-01 사용자 결정): 가진 동물(등급마다 한 장)과 신수를 센 차례로, 아직 없는 것은 맨 뒤에(지금 얻을 수 있는 것 먼저, 그다음 낮은 등급부터).
-- element: 1~5면 그 오행만. out은 재사용한다. 돌려주는 값: 목록, 가진 수
local ROSTER = {}
for a = 0, 11 do for t = 1, 4 do ROSTER[#ROSTER + 1] = { a = a, t = t } end end
for h = 1, 8 do ROSTER[#ROSTER + 1] = { a = 11 + h, t = R.HOLY_GRADE } end
function R.roster(g, element, out)
  out = out or {}
  local n, own = 0, 0
  for i = 1, #ROSTER do
    local c = ROSTER[i]
    if not element or R.element(c.a) + 1 == element then
      local h = R.holyOf(c.a)
      c.lv = R.levelOf(g, c.a, c.t)
      c.own = c.lv > 0
      c.can = not c.own and (h and (R.canHolyUp(g, h) or R.tradeMax(g, h) > 0) or not h and R.canObtain(g, c.a, c.t)) or false
      local _, _, power = R.animalPower(g, c.a, c.t, max(1, c.lv), R.rankOf(g, c.a, c.t))
      c.power = power
      n = n + 1; out[n] = c
      if c.own then own = own + 1 end
    end
  end
  for i = #out, n + 1, -1 do out[i] = nil end
  table.sort(out, function(p, q)
    local ph, qh = p.a > 11 and p.a < 16, q.a > 11 and q.a < 16      -- 청룡·주작·백호·현무는 영수보다 센 신수라 늘 맨 앞(2027-01-02 사용자 결정)
    if ph ~= qh then return ph end
    if ph then return p.a < q.a end
    if p.own ~= q.own then return p.own end
    if p.own and p.power ~= q.power then return p.power > q.power end
    if p.can ~= q.can then return p.can end
    if p.t ~= q.t then return p.t < q.t end
    return p.a < q.a
  end)
  return out, own
end
-- 지금 소환하지 않은 동물들: 동물 창의 전투력(R.animalPower)이 높은 차례. 동물마다 한 장(쓰지 않는 등급 가운데 가장 센 것). 가진 신수도 함께
function R.bench(g)
  local out = {}
  for a = 12, 19 do
    local lv = g.hlv[a - 11]
    if lv > 0 and not R.usedAt(g, a, R.HOLY_GRADE) then
      local _, _, power = R.animalPower(g, a, R.HOLY_GRADE, lv, 0)
      out[#out + 1] = { a = a, t = R.HOLY_GRADE, lv = lv, power = power }
    end
  end
  for a = 0, 11 do
    local c
    for t = 1, 4 do
      local lv = g[R.LV[t]][a + 1]
      if lv > 0 and not R.usedAt(g, a, t) then
        local _, _, power = R.animalPower(g, a, t, lv, g[R.RANK[t]][a + 1])
        if not c or power > c.power then c = { a = a, t = t, lv = lv, power = power } end
      end
    end
    out[#out + 1] = c
  end
  table.sort(out, function(p, q) if p.power ~= q.power then return p.power > q.power end return p.a < q.a end)
  return out
end
-- 프리셋 1~5: 여섯 칸의 동물·등급을 그대로 적어 두고 한 번에 바꾼다. g.presetA(동물)·g.presetT(등급)에 여섯 개씩 이어 적는다
R.PRESETS = 5
function R.presetUsed(g, n) return g.presetA[(n - 1) * R.TEAM + 1] >= 0 end
function R.presetOn(g, n)                         -- 지금 팀이 그 프리셋 그대로인가
  local at = (n - 1) * R.TEAM
  for k = 1, R.TEAM do
    local a = g.presetA[at + k]
    if a ~= g.team[k] or a >= 0 and g.presetT[at + k] ~= R.slotGrade(g, k) then return false end
  end
  return true
end
function R.savePreset(g, n)
  if n < 1 or n > R.PRESETS then return false end
  local at = (n - 1) * R.TEAM
  for k = 1, R.TEAM do g.presetA[at + k], g.presetT[at + k] = g.team[k], R.slotGrade(g, k) end
  return true
end
function R.usePreset(g, n)
  if n < 1 or n > R.PRESETS or not R.presetUsed(g, n) or R.presetOn(g, n) then return false end
  local at, before, open = (n - 1) * R.TEAM, R.heroTier(g), R.teamOpen(g)
  for k = 1, R.TEAM do
    local a, t = g.presetA[at + k], g.presetT[at + k]
    if a < 0 or k > open then a, t = -1, 0 end
    g.team[k], g.tgrade[k] = a, t
  end
  settle(g, before)
  return true
end
-- 저장을 읽은 뒤: 옛 저장은 빈 프리셋으로 채우고, 가지지 않은 동물이 적힌 프리셋은 비운다
function R.fixPresets(g)
  g.presetA, g.presetT = g.presetA or {}, g.presetT or {}
  for n = 1, R.PRESETS do
    local at, bad = (n - 1) * R.TEAM, false
    for k = 1, R.TEAM do
      local a, t = g.presetA[at + k] or -1, g.presetT[at + k] or 0
      if a < 0 then a, t = -1, 0; if k == 1 then bad = true end
      elseif a > 11 then if a > 19 or g.hlv[a - 11] < 1 then bad = true end; t = R.HOLY_GRADE
      elseif t < 1 or t > 4 or g[R.LV[t]][a + 1] < 1 then bad = true end
      g.presetA[at + k], g.presetT[at + k] = a, t
    end
    if bad then for k = 1, R.TEAM do g.presetA[at + k], g.presetT[at + k] = -1, 0 end end
  end
end

-- ── 팀 전투력·미리보기·자동 배치(2026-12-31) ──
-- 팀 전투력(보기용) = 한 번에 때리는 피해(대장 + 부하, 스킬 평균·치명타·오행 속성) × 8 + 체력 ÷ 받는 피해
function R.teamPower(g)
  local s = g.stats
  local hit = s.atk * (R.leadFar(g) and R.FAR_POWER or 1) * s.element[R.element(g.animal) + 1] * R.skillAverage(g, 1)
  for k = 2, R.TEAM do
    local a = g.team[k]
    if a and a >= 0 then hit = hit + s.palAtk[k] * s.palHaste * s.element[R.element(a) + 1] * R.skillAverage(g, k) end
  end
  return hit * (1 + min(1, s.crit) * (s.critDamage - 1)) * 8 + s.hp / max(.1, s.guard) + s.def * 15
end
-- 팀을 잠깐 바꿔 재고 그대로 되돌린다. fn 안에서는 g.team·g.tgrade·g.animal만 바꾼다
local keepT, keepG = {}, {}
local function trial(g, fn)
  for k = 1, R.TEAM do keepT[k], keepG[k] = g.team[k], g.tgrade[k] end
  local animal, hp = g.animal, g.hp
  local out = fn()
  for k = 1, R.TEAM do g.team[k], g.tgrade[k] = keepT[k], keepG[k] end
  g.animal = animal
  R.teamBonus(g); R.refresh(g)
  g.hp = hp
  return out
end
local function measure(g)
  g.animal = g.team[1]
  R.teamBonus(g); R.refresh(g)
  return R.teamPower(g)
end
-- 동물 a(등급 t)를 칸마다 놓으면 팀 전투력이 얼마나 바뀌나: out[k] = 차이(닫힌 칸·못 놓는 칸은 false)
function R.previewTeam(g, a, t, out)
  out = out or {}
  if a > 11 then t = R.HOLY_GRADE end
  local open, own = R.teamOpen(g), R.levelOf(g, a, t) > 0
  for k = 1, R.TEAM do out[k] = false end
  if not own then return out end
  trial(g, function()
    local now = measure(g)
    local from = R.usedAt(g, a, t)                -- 이미 쓰는 칸이 있으면 맞바꾼 결과를 잰다
    for k = 1, open do
      local oa, ot = g.team[k], g.tgrade[k]
      if from ~= 1 or oa >= 0 then
        if from then g.team[from], g.tgrade[from] = oa, ot end
        g.team[k], g.tgrade[k] = a, t
        out[k] = measure(g) - now
        if from then g.team[from], g.tgrade[from] = a, t end
        g.team[k], g.tgrade[k] = oa, ot
      end
    end
  end)
  return out
end
-- 자동 배치: 가진 동물·등급을 한 칸씩 바꿔 보며 팀 전투력이 더 오르지 않을 때까지. 같은 동물의 같은 등급은 한 번만 쓴다
function R.autoTeam(g)
  local list, best = {}, {}
  for a = 0, 11 do
    for t = 1, 4 do
      local lv = g[R.LV[t]][a + 1]
      if lv > 0 then list[#list + 1] = { a = a, t = t, m = R.gradeMult(t, lv) * R.rankMult(g[R.RANK[t]][a + 1]) } end
    end
  end
  for h = 1, 8 do if g.hlv[h] > 0 then list[#list + 1] = { a = 11 + h, t = R.HOLY_GRADE, m = R.gradeMult(R.HOLY_GRADE, g.hlv[h]) * R.HOLY[h].atk } end end
  table.sort(list, function(p, q) if p.m ~= q.m then return p.m > q.m end if p.a ~= q.a then return p.a < q.a end return p.t < q.t end)
  local open = R.teamOpen(g)
  trial(g, function()
    for k = 1, R.TEAM do
      if k > open then g.team[k], g.tgrade[k] = -1, 0 end
      best[k] = { g.team[k], g.tgrade[k] }
    end
    local record = measure(g)
    local function climb()                        -- 한 칸 바꾸기·두 칸 맞바꾸기로 더 오르지 않을 때까지
      local top = measure(g)
      for _ = 1, 6 do
        local better = false
        for k = 1, open do
          for i = 1, #list do
            local c, oa, ot = list[i], g.team[k], g.tgrade[k]
            if not R.usedAt(g, c.a, c.t) then
              g.team[k], g.tgrade[k] = c.a, c.t
              local p = measure(g)
              if p > top * 1.000001 then top, better = p, true else g.team[k], g.tgrade[k] = oa, ot end
            end
          end
        end
        for k = 2, open do
          if g.team[k] >= 0 and (g.team[k] ~= g.team[1] or g.tgrade[k] ~= g.tgrade[1]) then
            g.team[1], g.team[k], g.tgrade[1], g.tgrade[k] = g.team[k], g.team[1], g.tgrade[k], g.tgrade[1]
            local p = measure(g)
            if p > top * 1.000001 then top, better = p, true
            else g.team[1], g.team[k], g.tgrade[1], g.tgrade[k] = g.team[k], g.team[1], g.tgrade[k], g.tgrade[1] end
          end
        end
        if not better then break end
      end
      if top > record * 1.000001 then
        record = top
        for k = 1, R.TEAM do best[k][1], best[k][2] = g.team[k], g.tgrade[k] end
      end
    end
    -- 시작을 달리해 여러 번 오른다: 0 = 센 순서대로, 1~5 = 그 오행으로 채움(셋 모임은 한 칸씩 바꿔서는 못 찾을 때가 있다)
    for e = 0, 5 do
      local n, own = 0, 0
      for pass = 1, 2 do                          -- 그 오행 먼저, 남는 칸은 센 순서대로
        for i = 1, #list do
          local mine = e == 0 or R.element(list[i].a) + 1 == e
          if n < open and (n > 0 or list[i].a < 12) and mine == (pass == 1) then n = n + 1; g.team[n], g.tgrade[n] = list[i].a, list[i].t; if mine then own = own + 1 end end
        end
      end
      for k = n + 1, open do g.team[k], g.tgrade[k] = -1, 0 end
      if own > 0 then climb() end
    end
  end)
  local changed, before = false, R.heroTier(g)
  for k = 1, R.TEAM do
    if g.team[k] ~= best[k][1] or best[k][1] >= 0 and g.tgrade[k] ~= best[k][2] then changed = true end
    g.team[k], g.tgrade[k] = best[k][1], best[k][2]
  end
  settle(g, before)
  return changed
end

-- 대운: 서로 다른 카드 3장 중 1장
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

return R
