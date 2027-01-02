-- 스킬 설명(2027-01-02 사용자 요청): 앞의 적 몇 마리를 어떻게 때리고, 공격력의 몇 %의 피해를 입히는지 규칙과 같은 숫자로 적는다.
-- 대장일 때 기준이고, 치명타·오행 강약·밤낮 보너스는 빼고 센다. 범위와 배율은 style.lua·style2.lua와 같아야 한다(tests/game.lua가 실제로 때려 보고 견준다).
-- 창에서 세 줄 안에 들어가야 한다(main.lua의 --shot이 잰다). 순수 Lua.
local R = require("src.game.rules")
local floor = math.floor
local T = {}
local function n(v) return floor(v + .5) .. "%" end
local function q(v) return floor(v * 1000 + .5) / 10 .. "%" end      -- 비율 → 소수 한 자리까지
-- 대장 한 대의 배율(R.leadPower와 같다): 느리게 때리는 만큼 세고, 원거리는 10% 약하다
function T.rate(a, t)
  local far = R.isFar(a, t)
  return (far and R.FAR_COOL * R.FAR_POWER or R.BITE_COOL) / R.BITE_COOL * (R.PACE[a] or 1) * R.tempo(a, t)
end
local ONE = "앞의 적 1마리"
-- 평타 한 줄: 몇 마리에게 몇 %를, 몇 초마다(2027-01-02 사용자 결정: 한 마리만 때리는 것이 원칙이고 영수 셋만 둘레까지)
function T.basic(a, t)
  local p, k = T.rate(a, t) * 100, a == 8 and R.SURE or 1
  local gap = (R.isFar(a, t) and R.FAR_COOL or R.BITE_COOL) * (R.PACE[a] or 1) * R.tempo(a, t)
  local hit = a == 5 and floor(p * R.HEAT[1] + .5) .. "~" .. n(p * R.HEAT[2]) or n(p * k * (R.splashes(a, t) and R.SPLASH[1] or 1))
  return "적 1마리 " .. hit .. (R.splashes(a, t) and " + 둘레 " .. R.SPLASH_N .. "마리 " .. n(p * k * R.SPLASH[2]) or "") .. " · " .. ("%.2f"):format(gap) .. "초마다"
end
-- 쿨타임 한 마디(2027-01-02 사용자 요청): 그 스킬을 다시 쓸 때까지의 초. 늘 켜진 버프(계절 동물)는 없다(nil)
function T.cool(a, t, k) local v = R.skillCool(a, t, k); return v and ("쿨타임 %.1f초"):format(v) or nil end
local HIT, HURT = "의 피해를 입힌다.", "의 피해를 입히고 "
-- 앞의 적 하나에게 main, 나머지(who)에게 side
local function two(p, main, who, side, tail) return ONE .. "에게 공격력의 " .. n(p * main) .. ", " .. who .. "에게 " .. n(p * side) .. (tail or HIT) end
local NEAR, ROUND, LINE, FRONT = "그 둘레의 적 모두", "내 둘레의 적 모두", "같은 줄에 선 적 모두", "앞쪽 가까이 있는 적 모두"
local STUN = " 맞은 적은 %s초 동안 못 움직인다."
local function stun(s) return STUN:format(s) end
-- 뱀: 식었을 때 ~ 다 달궈졌을 때
local function heat(p, c) return floor(p * c * R.HEAT[1] + .5) .. "~" .. n(p * c * R.HEAT[2]) end
local RAN = " 달려온 뒤에는 " .. 1 + R.CHARGE[1] .. "배까지 세진다."
local function fire(life, k) return " " .. life .. "초 동안 불이 남아 0.5초마다 " .. n(R.FIRE_POWER * (k or 1) * 100) .. "." end
local WET = " 맞은 적은 " .. R.WET_TIME .. "초 동안 젖어, 부하의 공격이 " .. R.WET[1] .. "배 아프다."
local LAST = R.LINGER_TIME .. "초 동안 "

-- M[동물][스킬 번호](p): p = 평타에 견준 스킬 배율 × 대장 한 대의 배율 × 100
local M = {
  [0] = {
    function(p) return ONE .. "에게 물방울 5발을 잇달아 쏴, 한 발에 공격력의 " .. n(p * 1.2 / 5) .. HIT end,
    function(p) return ONE .. "에게 얼음 창을 던져 공격력의 " .. n(p * 1.2) .. HURT .. R.BUBBLE .. "초 동안 느리게 한다." end,
    function(p) return two(p, 1, NEAR, .5) .. " 부하들이 기다리지 않고 바로 공격한다." end,
    function(p) return ONE .. "에게 공격력의 " .. n(p) .. HIT .. " " .. R.CHEER_TIME .. "초 동안 부하들이 " .. R.CHEER[1] .. "배 빠르게 공격한다." end,
    function(p) return "비를 쏟아 " .. two(p, 1, NEAR, .55, HURT) .. "1.2초 동안 느리게 한다." end,
    function(p) return "쥐 떼가 " .. ONE .. "를 두 번, 둘레의 적 4마리까지 한 번씩 물어, 한 번에 공격력의 " .. n(p * .5) .. HIT end,
  },
  {
    function(p) return "땅을 울려 " .. two(p, 1, ROUND, .5) .. stun(R.STUN) end,
    function(p) return "돌기둥이 줄줄이 솟아 " .. two(p, 1, LINE, .6) end,
    function(p) return ONE .. "에게 공격력의 " .. n(p) .. HIT .. " " .. R.ROCK_TIME .. "초 동안 내가 받는 피해가 " .. q(R.ROCK[1]) .. " 줄어든다." end,
    function(p) return "바위를 던져 " .. two(p, 1.1, NEAR, .6) end,
    function(p) return "앞으로 땅을 갈아엎어 " .. two(p, 1, LINE, .55, HURT) .. "2초 동안 느리게 한다." end,
    function(p) return "땅이 세 번 흔들린다. 한 번에 " .. two(p, .4, ROUND, .3) .. " 흔들릴수록 더 넓게 퍼진다." end,
  },
  {
    function(p) return ONE .. "를 할퀴어 공격력의 " .. n(p * 1.2) .. HIT .. " 입힌 피해의 " .. q(R.LEECH * 2) .. "만큼 체력을 되찾는다(최대 체력의 " .. q(R.LEECH_MAX[1] * 2) .. "까지)." end,
    function(p) return ONE .. "에게 공격력의 " .. n(p * 1.2) .. HIT .. " " .. R.WOUND_TIME .. "초 동안 상처가 남아, 그 적을 때릴 때마다 최대 체력의 " .. q(R.WOUND) .. "를 되찾는다." end,
    function(p) return ONE .. "에게 공격력의 " .. n(p * 1.2) .. HIT .. " 내 체력이 적을수록 세져서 최대 " .. n(p * 1.2 * 1.8) .. "까지 오른다." end,
    function(p) return "크게 울부짖어 " .. two(p, 1, ROUND, .55) .. stun(.8) end,
    function(p) return "대나무가 솟아 " .. two(p, 1, NEAR, .55) end,
    function(p) return ONE .. "를 덮쳐 꼭 치명타로 공격력의 " .. n(p) .. HIT .. " 입힌 피해의 " .. q(R.LEECH * 3) .. "만큼 체력을 되찾는다(최대 체력의 " .. q(R.LEECH_MAX[1] * 3) .. "까지)." end,
  },
  {
    function(p) return ONE .. "에게 화살을 쏴 공격력의 " .. n(p * 1.2) .. HURT .. "최대 체력의 " .. q(R.MEND[1] * 3) .. "를 되찾는다." end,
    function(p) return "앞의 적과 둘레의 적까지 3마리에게 화살을 한 발씩 쏴, 한 발에 공격력의 " .. n(p * .42) .. HURT .. "1초 동안 느리게 한다." end,
    function(p) return ONE .. "에게 공격력의 " .. n(p) .. HIT .. " 내 자리에 " .. R.BLOOM_TIME .. "초 동안 꽃밭이 피어, 안에 있으면 1초마다 최대 체력의 " .. q(R.BLOOM[1]) .. "를 되찾는다." end,
    function(p) return "씨앗이 날아가 " .. two(p, 1, "둘레의 적 최대 4마리", .5) .. " 둘레의 적을 맞힐 때마다 최대 체력의 " .. floor(R.MEND[1] * 5000 + .5) / 100 .. "%를 되찾는다." end,
    function(p) return "나비 떼가 모여들어 " .. two(p, 1, NEAR, .6, HURT) .. "최대 체력의 " .. q(R.MEND[1] * 3) .. "를 되찾는다." end,
    function(p) return "꽃 5송이가 쏟아진다. 한 송이마다 바로 밑의 적 1마리에게 공격력의 " .. n(p * .38) .. ", 둘레의 적 모두에게 " .. n(p * .35) .. HIT end,
  },
  {
    function(p) return "돌을 쏟아부어 " .. two(p, 1, NEAR, .6) end,
    function(p) return "적을 한곳으로 끌어모으며 " .. two(p, 1, "둘레의 적 모두", .5) end,
    function(p) return "땅을 뒤집어 " .. two(p, 1, "내 둘레 아주 넓은 곳의 적 모두", .6) end,
    function(p) return ONE .. "에게 공격력의 " .. n(p * .7) .. HIT .. " " .. LAST .. "늪이 남아, 밟은 적 모두에게 0.5초마다 " .. n(p * R.LINGER) .. HURT .. "느리게 한다." end,
    function(p) return "큰 산을 떨어뜨려 " .. two(p, 1.1, NEAR, .6) .. stun(.8) end,
    function(p) return ONE .. "에게 공격력의 " .. n(p * .7) .. HIT .. " " .. LAST .. "땅이 갈라져, 내 둘레의 적 모두에게 0.5초마다 " .. n(p * R.LINGER) .. HIT end,
  },
  {
    function(p) return "불덩이를 던져 " .. ONE .. "에게 공격력의 " .. heat(p, 1) .. ", 둘레의 적 최대 2마리에게 " .. heat(p, .5) .. HIT .. " 오래 뿜을수록 세다." end,
    function(p) return "불의 고리로 " .. ONE .. "에게 공격력의 " .. heat(p, 1) .. ", " .. ROUND .. "에게 " .. heat(p, .7) .. HIT .. " 오래 뿜을수록 세다." end,
    function(p, t) return ONE .. "에게 공격력의 " .. n(p * .5) .. HIT .. " " .. R.SUN_TIME .. "초 동안 평타가 한 대에 " .. n(T.rate(5, t) * R.SUN[1] * 100) .. "로 세진다(평소 " .. heat(T.rate(5, t) * 100, 1) .. ")." end,
    function(p) return ONE .. "에게 공격력의 " .. heat(p, .75) .. HIT .. " 불이 붙어 그 뒤로 " .. heat(p, .45) .. "를 더 입힌다. 오래 뿜을수록 세다." end,
    function(p) return "불비늘을 흩뿌려 " .. ONE .. "에게 공격력의 " .. heat(p, 1) .. ", " .. FRONT .. "에게 " .. heat(p, .6) .. HIT .. " 오래 뿜을수록 세다." end,
    function(p) return "모은 열을 터뜨려 " .. ONE .. "에게 공격력의 " .. floor(p * .7 + .5) .. "~" .. n(p * 1.6) .. ", " .. NEAR .. "에게 " .. floor(p * .35 + .5) .. "~" .. n(p * .8) .. HIT .. " 열이 많을수록 세다." end,
  },
  {
    function(p) return "앞으로 돌진해 " .. two(p, 1, LINE, .7) .. fire(R.FIRE_TIME * .6) .. RAN end,
    function(p) return "불칼을 휘둘러 " .. two(p, 1, FRONT, .6) .. RAN end,
    function(p) return "불 회오리로 " .. two(p, 1, NEAR, .5) .. fire(R.FIRE_TIME, 2) .. RAN end,
    function(p) return "발을 굴러 " .. two(p, 1, ROUND, .6) .. fire(1.6) .. RAN end,
    function(p) return ONE .. "에게 공격력의 " .. n(p) .. HIT .. " " .. R.FIRE_TIME .. "초 동안 불길이 나를 둘러싸 닿은 적 모두에게 0.5초마다 " .. n(R.FIRE_POWER * 150) .. "." .. RAN end,
    function(p) return "별똥별로 " .. two(p, 1, "둘레의 적 최대 2마리", .6) .. " 떨어진 곳 둘레는 " .. n(p * .3) .. "." .. fire(1.8) .. RAN end,
  },
  {
    function(p) return ONE .. "를 세게 들이받아 공격력의 " .. n(p * 1.2) .. HURT .. "멀리 밀어낸다." end,
    function(p) return "바위를 굴려 " .. two(p, 1, LINE, .65) end,
    function(p) return ONE .. "에게 공격력의 " .. n(p) .. HIT .. " 그 적과 둘레의 적까지 3마리를 " .. R.CAGE .. "초 동안 바위에 가둬 못 움직이게 한다." end,
    function(p) return "돌바퀴를 굴려 " .. two(p, 1, LINE, .6, HURT) .. "앞으로 밀어낸다." end,
    function(p) return "바위 5개가 쏟아진다. 한 개마다 바로 밑의 적 1마리에게 공격력의 " .. n(p * .38) .. ", 둘레의 적 모두에게 " .. n(p * .35) .. HIT end,
    function(p) return ONE .. "에게 공격력의 " .. n(p) .. HIT .. " 그 적과 내 둘레의 적까지 5마리를 " .. R.SLEEP .. "초 동안 재워 공격하지 못하게 한다." end,
  },
  {
    function(p) return "금가락지를 튕겨 " .. two(p * R.SURE, 1, "둘레의 적 최대 3마리", .5) end,
    function(p) return "방망이를 길게 늘여 " .. two(p * R.SURE, 1, LINE, .6) end,
    function(p) return "금종을 울려 " .. two(p * R.SURE, 1, ROUND, .6) .. " " .. R.IRON_TIME .. "초 동안 내가 받는 피해가 " .. q(R.IRON_MAX[1]) .. " 줄어든다." end,
    function(p) return "구름에서 내려찍어 " .. two(p * R.SURE, 1, NEAR, .55) end,
    function(p) return "분신들과 함께 " .. ONE .. "를 4번 때려, 한 번에 공격력의 " .. n(p * R.SURE * .3) .. HIT end,
    function(p) return "금종이 쏟아져 " .. two(p * R.SURE, 1, NEAR, .6) end,
  },
  {
    function(p) return "수리검을 부채처럼 던져 " .. two(p, 1, FRONT, .6) end,
    function(p) return ONE .. "를 두 칼날로 2번 베어, 한 번에 공격력의 " .. n(p * .65) .. HIT end,
    function(p) return ONE .. "에게 공격력의 " .. n(p) .. HIT .. " 나와 부하들의 다음 공격 한 번이 꼭 치명타가 된다." end,
    function(p) return "깃털 칼을 사방으로 날려 " .. two(p, 1, ROUND, .6) end,
    function(p) return ONE .. "에게 별 표창 7개를 잇달아 던져, 한 개에 공격력의 " .. n(p * 1.2 / 7) .. HIT end,
    function(p) return "황금 알이 0.6초 뒤 터져 " .. two(p, 1.1, NEAR, .7) end,
  },
  {
    function(p) return ONE .. "에게 공격력의 " .. n(p * 1.2) .. HIT .. " 공격을 한 번 막아 주는 돌방패를 하나 든다." end,
    function(p) return ONE .. "에게 공격력의 " .. n(p * 1.2) .. HIT .. " 그 적과 둘레의 적까지 3마리를 " .. R.BURY .. "초 동안 땅에 파묻어 못 움직이게 한다." end,
    function(p) return ONE .. "에게 공격력의 " .. n(p * .8) .. HIT .. " " .. R.DOOR_TIME .. "초 동안 최대 체력의 " .. q(R.DOOR[1]) .. "까지 막는 방패를 들고, 사라질 때 " .. ROUND .. "에게 " .. n(p * .6) .. "." end,
    function(p) return "뼈다귀가 날아갔다 돌아오며 2번 때린다. 한 번에 " .. two(p, .6, LINE, .4) end,
    function(p) return "땅속에서 솟아 " .. ONE .. "에게 꼭 치명타로 공격력의 " .. n(p * .95) .. ", 바로 옆의 적 모두에게 " .. n(p * .4) .. HIT .. stun(1) end,
    function(p) return "크게 짖어 " .. two(p, 1, ROUND, .55, HURT) .. "멀리 쫓아낸다. 돌방패도 하나 든다." end,
  },
  {
    function(p) return "고드름으로 " .. ONE .. "에게 공격력의 " .. n(p * 1.2) .. HURT .. "1.5초 동안 느리게 한다." .. WET end,
    function(p) return "우물물을 쏟아 " .. two(p, 1, ROUND, .5) .. WET end,
    function(p) return "앞으로 물을 뿜어 " .. two(p, 1, LINE, .7) .. WET end,
    function(p) return "물풍선을 터뜨려 " .. two(p, 1.05, NEAR, .6) .. WET end,
    function(p) return "얼음으로 " .. two(p, 1, ROUND, .5, HURT) .. "2초 동안 느리게 한다." .. WET end,
    function(p) return ONE .. "에게 공격력의 " .. n(p * .7) .. HIT .. " " .. LAST .. "물기둥이 남아, 그 안의 적 모두에게 0.5초마다 " .. floor(p * R.LINGER * R.WET[2] + .5) .. "~" .. n(p * R.LINGER * R.WET[1]) .. HURT .. "적신다." end,
  },      -- 물기둥은 젖은 적에게 드는 부하 피해처럼 젖은 만큼 더 아프다(규칙이 그렇다)
}
-- 계절 동물의 늘 켜진 버프(R.HOLY의 kind)
local BUFF = { hp = "내 최대 체력이 %s 늘어난다.", regen = "체력이 차는 속도가 %s 빨라진다.", all = "나와 부하 모두의 공격력이 %s 오른다.", lead = "대장의 공격력이 %s 오른다.", crit = "치명타 확률이 %s 오른다.",
  critDamage = "치명타 피해가 %s 늘어난다.", guard = "내가 받는 피해가 %s 줄어든다.", evade = "적의 공격을 피할 확률이 %s 오른다.", boss = "우두머리에게 입히는 피해가 %s 늘어난다.", pal = "부하들의 공격력이 %s 오른다.",
  haste = "부하들의 공격 속도가 %s 빨라진다.", palSkill = "부하들의 스킬 피해가 %s 늘어난다." }
T.BUFF = BUFF
local function holy(h, k, step)
  local s = R.HOLY[h].skills[k]
  if s.buff then return "팀에 있는 동안 " .. BUFF[s.kind]:format(q(R.holyBuff(h, k, step))) end
  local p = R.holyPower(h, k, step) * T.rate(11 + h, R.HOLY_GRADE) * 100
  local out = s.wide and two(p, 1, NEAR, s.wide) or ONE .. "에게 " .. (s.sure and "꼭 치명타로 " or "") .. "공격력의 " .. n(p) .. HIT
  if s.burn then out = out .. " 불이 붙어 그 뒤로 " .. n(p * s.burn) .. "를 더 입힌다." end
  if s.heal then out = out .. " 내 최대 체력의 " .. q(s.heal) .. "를 되찾는다." end
  if s.slow then out = out .. " 맞은 적은 " .. s.slow .. "초 동안 느려진다." end
  return out
end
-- a 동물(0~11, 12부터 신수), t 등급, k 몇 번째 스킬(1~3), step 강화 단계(잠긴 스킬은 0으로 보여 준다)
function T.text(a, t, k, step)
  step = math.max(0, step or 0)
  local h = R.holyOf(a)
  if h then return holy(h, k, step) end
  return M[a][R.KIT[t][k]](R.skillPower(k, step, a, t) * T.rate(a, t) * 100, t)
end
return T
