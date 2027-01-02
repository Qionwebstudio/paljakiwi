-- 들판 사냥 규칙 시험 + 자동 사냥꾼 모의(진행 속도 확인)
local R = require("src.game.rules")
local Save = require("src.game.save")
local G = require("src.saju.ganji")
local M = require("src.game.map")
local S = require("src.saju.saju")

local function rng(seed)
  return function(n) seed = (seed * 16807) % 2147483647; return seed % n end
end
local function clear(g) for i = #g.events, 1, -1 do g.events[i] = nil end end

return function(check)
  for _, file in ipairs({ "main.lua", "conf.lua", "src/view/view.lua", "src/view/art.lua", "src/view/sfx.lua", "src/view/board.lua" }) do   -- 화면 파일 문법(지역 변수 200개 제한 포함)
    local ok, why = love.filesystem.load(file)
    check(file .. " 문법 " .. (why or ""), ok ~= nil, true)
  end
  check("목극토", R.beats(0, 2), true); check("토극수", R.beats(2, 4), true)
  check("수극화", R.beats(4, 1), true); check("화극금", R.beats(1, 3), true); check("금극목", R.beats(3, 0), true)
  check("동물 14레벨 새끼", R.tier(14), 1); check("동물 15레벨 성체", R.tier(15), 2); check("동물 25레벨 왕", R.tier(25), 3); check("동물 35레벨 영수", R.tier(35), 4)
  check("삼합이어도 명식 보너스 없음", R.handBonus({ G.index(4, 8), G.index(0, 0), G.index(0, 4), -1 }).combo, -1)
  check("충", R.handBonus({ G.index(0, 0), -1, -1, G.index(0, 6) }).bad, 1)
  check("빈 명식", R.handBonus({ -1, -1, -1, -1 }).all, 1)
  local sum = 0
  for _, n in ipairs(R.handBonus({ 0, 13, 27, 59 }).letters) do sum = sum + n end
  check("여덟 글자", sum, 8)

  -- 상극 피해: 극하는 쪽 +20%, 극당하는 쪽에게 받는 피해 -20%
  check("강한 속성 2배", R.elementRate(0, 2), 2); check("약한 속성 10분의 1", R.elementRate(2, 0), .1); check("관련 없음", R.elementRate(0, 1), 1)

  do                                                -- 원거리 사거리: 동물마다 다르고 평균은 250쯤(2027-01-02 사용자 결정)
    local sum, n, kinds, seen = 0, 0, 0, {}
    for _, v in pairs(R.FAR_OF) do sum, n = sum + v, n + 1; if not seen[v] then seen[v], kinds = true, kinds + 1 end end
    check("원거리 사거리 평균 250 ±5", math.abs(sum / n - 250) <= 5, true); check("원거리 사거리가 여러 가지", kinds >= 7, true)
  end
  do                                                -- 7일 출석: 들어온 날만 세고, 쉬어도 이어지고, 일곱째 날 용 영수(2027-01-02)
    local A, g = R.Attend, R.new(6, rng(3))
    check("첫날 받을 것 있음", A.roll(g, 100) and A.can(g), true); check("같은 날은 한 번만", A.roll(g, 100), false); check("시계를 뒤로 돌려도 그대로", A.roll(g, 99), false)
    local luck = g.luck; check("첫날 선물", R.claimAttend(g), 1); check("다이아 3", g.luck - luck, 3); check("두 번은 못 받음", R.claimAttend(g), nil)
    A.roll(g, 105); check("며칠 쉬어도 이튿날", g.attendN, 2)
    A.roll(g, 106); check("안 받은 것까지 함께", R.claimAttend(g), 3)
    local b = Save.decode(Save.encode(g, 0)); check("출석 저장", b.attendDay .. "/" .. b.attendN .. "/" .. b.attendGot, "106/3/3")
    for d = 107, 110 do A.roll(g, d) end
    check("용 영수는 아직", R.levelOf(g, 4, 4), 0); check("일곱째 날", R.claimAttend(g), 7); check("용 영수가 내 동물로", R.levelOf(g, 4, 4), 1)
    check("여덟째 날은 없음", A.roll(g, 111) or A.can(g), false)
  end
  do                                                -- 능력치 창의 계산식(statinfo.lua)이 실제 값과 같은가: 아무 상태나 200번
    local I, pick, worst = require("src.game.statinfo"), rng(77), 0
    for n = 1, 200 do
      local g = R.new({ animal = pick(12), home = pick(5) + 1, natal = { pick(60), pick(60), pick(60), pick(60) } }, rng(n))
      g.level = 1 + pick(60)
      for e = 1, 5 do g.absorb[e], g.power[e] = pick(4000), pick(3000) end
      for k = 1, 6 do g.fortunes[k] = pick(3) end
      for k = 1, 4 do g.hand[k] = pick(61) - 1 end
      for k = 1, R.Gear.N do g.gearGrade[k], g.gearLv[k] = pick(6), pick(11) end
      for h = 1, 8 do g.hlv[h] = pick(2) * pick(60) end
      for t = 1, 4 do for a = 1, 12 do if g[R.LV[t]][a] == 0 then g[R.LV[t]][a] = pick(2) * pick(70) end end end
      for k = 2, R.TEAM do R.place(g, k, pick(20), 1 + pick(4)) end
      if pick(2) == 1 then g.swiftT = 60 end
      R.refresh(g)
      for k = 1, I.N + 5 do
        local o, v = I.make(g, k), I.value(g, k)
        local off = math.abs(o.total - v) / math.max(1, math.abs(v))
        if off > worst then worst = off; if off > 1e-6 then print("계산식이 다름", I.NAME[k], o.total, v) end end
      end
      local base, eat, animal, element, hit = I.damage(g)
      worst = math.max(worst, math.abs((base + eat) * animal * element - hit) / hit)
    end
    check("능력치 계산식 = 실제 값", worst < 1e-6, true); check("쉼표 숫자", I.comma(1234567) .. " " .. I.comma(999), "1,234,567 999")
  end

  -- 동물 칸: 1번째 칸은 시작 동물, 칸은 레벨로 열림, 명식판 돌리기 → 조각 → 강화 → 칸에 넣기
  local t = R.new(6, rng(9))
  check("1번째 칸 = 시작 동물", t.team[1], 6); check("시작 동물 LV1", t.alv[7], 1); check("1레벨 열린 칸", R.teamOpen(t), 1)
  -- 명식판 → 조각(2026-12-30): 확정하면 네 기둥마다 그 띠 동물 조각. 공명 안 한 기둥은 새끼 1개,
  -- 공명한 기둥은 같은 동물 공명 n개면 2^n개(등급은 기둥마다 한 번 뽑기). ×10 리롤을 했고 ×10으로 확정하면 10배
  local ws, wc = G.index(8, 0), G.index(0, 0)                         -- 壬子 공명(수·수), 甲子 공명 아님(목·수) — 둘 다 쥐
  local function total(a) local n = 0; for k = 1, 4 do n = n + t[R.SH[k]][a] end; return n end
  local function shardSum() local n = 0; for i = 1, 12 do n = n + total(i) end; return n end
  local function board(list) for i = 1, 4 do t.hand[i] = list[i] end; R.refresh(t) end
  local function zero() for k = 1, 4 do for a = 1, 12 do t[R.SH[k]][a] = 0 end end end
  local hand0, luck0 = { t.hand[1], t.hand[2], t.hand[3], t.hand[4] }, t.luck
  t.luck, t.gold = 99, 1e9
  local before = { t.hand[1], t.hand[2], t.hand[3], t.hand[4] }
  R.openBoard(t); local fresh = 0
  for i = 1, 4 do if t.hand[i] ~= before[i] then fresh = fresh + 1 end end
  check("열면 새 명식", fresh > 0 and t.keep[1] == before[1], true)
  R.closeBoard(t); check("확정 없이 닫으면 되돌림", t.hand[2], before[2])
  R.openBoard(t); zero(); board({ wc, wc, wc, wc }); R.confirmBoard(t)
  check("공명 없으면 기둥마다 새끼 1개", t.shards[1] * 10 + total(1), 44)
  R.openBoard(t); zero(); R.reroll(t, 1)
  check("리롤만으로는 조각 없음", shardSum(), 0)
  for _, case in ipairs({ { { wc, wc, wc, ws }, 5, 2, "확정: 공명 1개 → ×2, 나머지 새끼 1개씩" }, { { wc, wc, ws, ws }, 10, 4, "같은 동물 공명 2개 → 기둥마다 ×4" },
      { { wc, ws, ws, ws }, 25, 8, "3개 → ×8" }, { { ws, ws, ws, ws }, 64, 16, "4개 → ×16" } }) do
    R.openBoard(t); zero(); R.reroll(t, 1); board(case[1]); R.confirmBoard(t)
    check(case[4], total(1) * 100 + t.boardGot[4].n, case[2] * 100 + case[3])
  end
  R.confirmBoard(t); check("한 번만(다시 확정해도 더 없음)", total(1), 64)
  R.openBoard(t); zero(); R.setMany(t, true); t.luck = 10; R.reroll(t, 1); R.reroll(t, 1); check("×10도 무료 2번", t.luck .. "/" .. R.rollCost(t), "10/10"); R.reroll(t, 1); board({ wc, wc, ws, ws }); R.confirmBoard(t)
  check("×10: 다이아 10개, 확정 조각 10배", t.luck * 1000 + total(1), 100)
  R.openBoard(t); zero(); R.reroll(t, 1); R.setMany(t, true); board({ wc, wc, ws, ws }); R.confirmBoard(t)
  check("×10 리롤 없이 ×10만 고르고 확정하면 1배", total(1), 10)
  check("등급 뽑기: 처음은 새끼, 끝은 영수", R.rollGrade(0, 1) * 10 + R.rollGrade(R.ODDS_SIDES - 1, 4), 14)
  do                                                                  -- 확률표·배수를 고쳐도 지켜야 할 것(2026-12-31 사용자: 공명은 배수만, 등급 확률은 표 하나, 누가 뽑든 낮은 등급이 압도적으로 많게 → 2027-01-02 사용자 결정으로 공명 2개부터는 높은 등급이 크게 오른다)
    for n = 1, 4 do                                                   -- 줄 = 판 위 공명 기둥 수(2027-01-01 사용자 결정: 공명이 늘면 조금씩 오른다)
      local o, seen, was = R.GRADE_ODDS[n], { 0, 0, 0, 0 }, R.GRADE_ODDS[n - 1]
      check("확률 합 100% " .. n, math.floor((o[1] + o[2] + o[3] + o[4]) * 1000 + .5), 100000)
      for r = 0, R.ODDS_SIDES - 1 do local k = R.rollGrade(r, n); seen[k] = seen[k] + 1 end
      check("표대로 뽑힘 " .. n, table.concat(seen, ","), ("%d,%d,%d,%d"):format(o[1] * 1000 + .5, o[2] * 1000 + .5, o[3] * 1000 + .5, o[4] * 1000 + .5))
      check("성체 > 왕 > 영수 차례로 적어짐 " .. n, o[2] > o[3] and o[3] > o[4] and o[4] > 0, true)
      if was then check("공명이 늘면 새끼는 줄고 높은 등급이 오름 " .. n, o[1] < was[1] and o[3] > was[3] and o[4] > was[4], true) end
    end
    local keep = t.hand; t.hand = { ws, G.index(3, 5), wc, ws }; check("판 위 공명 기둥은 동물이 달라도 센다(壬子·丁巳·甲子·壬子)", R.resonant(t), 3); t.hand = keep
    check("공명 4개면 새끼가 나오지 않음", R.rollGrade(0, 4), 2)
    check("공명이 많을수록 배수가 큼", R.times(0) .. "," .. table.concat(R.TIMES, ","), "1,2,4,8,16")
  end
  do                                                                  -- 같은 판을 많이 확정하면 높은 등급도 나온다. 한 기둥의 조각은 모두 같은 등급(2027-01-01 사용자 결정)
    local seen, sum, mixed = { 0, 0, 0, 0 }, 0, 0
    for _ = 1, 3000 do
      R.openBoard(t); zero(); board({ ws, ws, ws, ws }); R.confirmBoard(t)
      local want = { 0, 0, 0, 0 }
      for i = 1, 4 do local p = t.boardGot[i]; seen[p.grade] = seen[p.grade] + 1; want[p.grade] = want[p.grade] + p.n; sum = sum + p.n end
      for k = 1, 4 do if t[R.SH[k]][1] ~= want[k] then mixed = mixed + 1 end end
    end
    check("공명 4개 판: 한 기둥 16개가 모두 같은 등급으로 들어옴", mixed .. "/" .. sum, "0/" .. 3000 * 64)
    check("기둥 12000개의 등급은 표대로", math.abs(seen[1] / 120 - R.GRADE_ODDS[4][1]) < 1.5 and seen[2] > seen[3] and seen[3] > seen[4] and seen[4] > 0, true)
    R.openBoard(t, true); zero(); board({ wc, ws, ws, ws }); R.confirmBoard(t); local p = t.boardGot
    check("×10도 한 기둥은 한 등급, 공명 안 한 기둥은 새끼", p[2].n .. "/" .. p[1].grade .. "," .. p[1].n .. "/" .. total(1), "80/1,10/250")
  end
  zero()
  R.openBoard(t); R.setMany(t, true); t.luck = 9; R.reroll(t, 1); R.reroll(t, 1); check("×10: 무료를 다 쓰고 다이아 모자라면 못 함", R.reroll(t, 1), false)
  R.openBoard(t); check("다시 열면 ×1·무료 2회", R.rollCost(t), 0)
  do                                                                  -- ×10 뽑기(명식판 앞 뽑기 화면)
    local u = R.new(6, rng(3)); u.gold = 9
    check("×1 뽑기: 금전 9면 못 열음", R.openBoard(u), false); u.gold = 10
    check("×1 뽑기: 금전 10", R.openBoard(u) and u.gold, 0); u.gold = 99
    check("×10 뽑기: 금전 99면 못 열음", R.openBoard(u, true), false)
    u.gold, u.luck = 100, 12; check("×10 뽑기: 금전 100, 다이아는 그대로", R.openBoard(u, true) and u.gold .. "," .. u.luck, "0,12"); u.gold = 1e9
    for i = 1, 4 do u.hand[i] = ({ wc, wc, ws, ws })[i] end; R.refresh(u)
    local n0 = 0; for k = 1, 4 do n0 = n0 + u[R.SH[k]][1] end
    R.confirmBoard(u)
    local n1 = 0; for k = 1, 4 do n1 = n1 + u[R.SH[k]][1] end
    check("×10 뽑기: 리롤 없이 확정해도 조각 10배", n1 - n0, 100)
  end
  do                                                                  -- 명식판 삼합·방합은 없앴다(2027-01-01): 삼합이 서도 네 기둥 모두 동물 조각
    local u = R.new(6, rng(5)); u.luck, u.gold = 99, 1e9
    R.openBoard(u); u.hand[1], u.hand[2], u.hand[3], u.hand[4] = G.index(1, 11), G.index(3, 3), G.index(7, 7), G.index(1, 11)
    check("亥卯未가 서도 새끼 조각 넷", R.confirmBoard(u), 4)
    local n = 0; for h = 1, 8 do n = n + u.holy[h] end
    check("명식판에서는 신수 조각이 안 나옴", n, 0)
  end
  R.confirmBoard(t); board(hand0); t.luck = luck0              -- 아래 시험을 위해 명식을 되돌린다
  t.shards[1] = 6
  check("필요 조각 1·2·3·35·65레벨", table.concat({ R.shardNeed(1), R.shardNeed(2), R.shardNeed(3), R.shardNeed(35), R.shardNeed(65) }, ","), "5,10,15,90,350")
  local inc = true
  for lv = 1, 200 do if R.shardNeed(lv + 1) < R.shardNeed(lv) or R.shardNeed(lv) % 5 ~= 0 then inc = false end end
  check("필요 조각은 5 단위로 줄지 않음", inc, true)
  local pick = t.shards[1] >= 2 and 0 or nil
  for a = 0, 11 do if not pick and a ~= 6 and t.shards[a + 1] >= 2 then pick = a end end
  check("없는 동물은 못 넣음", R.place(t, 1, pick), false)
  check("얻기", R.obtain(t, pick), true); check("얻은 동물 LV1", t.alv[pick + 1], 1); t.shards[pick + 1] = 999; check("얻은 뒤에는 조각으로 안 오름(사냥 경험치로)", R.obtain(t, pick), false); t.shards[pick + 1] = 0
  check("닫힌 칸에는 못 넣음", R.place(t, 2, pick), false)
  t.level = 5; R.refresh(t)
  check("5레벨 두 칸", R.teamOpen(t), 2)
  check("2번째 칸에 넣기", R.place(t, 2, pick), true); check("동료 하나", #t.pals, 1)
  check("나는 비울 수 없음", R.place(t, 1, -1), false)
  local atk = t.stats.atk
  R.feedAnimals(t, R.expNeed(R.slotLevel(t, 1)))
  check("내 동물 강화 → 공격", t.stats.atk > atk, true)
  -- 칸 하나 리롤(천명록 규칙): 그 칸만, 같은 음양 안 다른 글자
  do
    local luck, c = t.luck, G.index(4, 4)
    t.hand[1], t.hand[2], t.freeRolls, t.luck = c, G.index(5, 9), 0, 3
    check("지지 칸 리롤", R.rerollCell(t, 1, 1), true)
    local n = t.hand[1]
    check("천간은 그대로", n % 10, 4); check("지지는 다른 양 지지", n % 12 ~= 4 and n % 2 == 0, true)
    check("다른 기둥은 그대로", t.hand[2], G.index(5, 9)); check("다이아 1", t.luck, 2)
    R.rerollCell(t, 2, 0); check("천간 칸 리롤: 지지 그대로", t.hand[2] % 12 == 9 and t.hand[2] % 10 ~= 5, true)
    t.luck = 0; check("다이아 없으면 못 함", R.rerollCell(t, 1, 0), false)
    t.luck = luck
  end
  -- 신수·계절 동물(2027-01-01): 등급 없이 한 단계, 세 띠 동물의 왕 조각 1개씩 → 조각 1개(청룡 = 亥卯未, 봄 = 寅卯辰)
  for a = 1, 12 do t.shards[a], t.shards2[a], t.shards3[a], t.shards4[a] = 9, 9, 0, 9 end
  check("왕 조각이 아니면 못 합침", R.trade(t, 1), false)
  t.shards3[12], t.shards3[4] = 2, 1
  check("셋 가운데 하나라도 없으면 못 합침", R.trade(t, 1), false)
  t.shards3[8] = 3
  check("청룡 합치기", R.trade(t, 1), true); check("청룡 조각 1", t.holy[1], 1)
  check("왕 조각만 1개씩 씀", t.shards3[12] * 100 + t.shards3[4] * 10 + t.shards3[8] .. "/" .. t.shards[12] + t.shards2[4] + t.shards4[8], "102/27")
  check("남은 조각으로는 못 합침(卯 0)", R.trade(t, 1), false)
  t.shards3[3], t.shards3[4], t.shards3[5] = 5, 5, 5
  check("봄은 寅卯辰", R.tradeMax(t, 5), 5); check("여름은 아직", R.tradeMax(t, 6), 0)
  R.trade(t, 5, 3); check("봄 세 번", t.holy[5] * 10 + t.shards3[3], 32)
  check("모두 합치기는 되는 만큼만", R.trade(t, 5, 1e9) and t.holy[5] .. "/" .. t.shards3[3], "5/0"); t.holy[5] = 3
  check("조각 모자라면 레벨 못 올림", R.canHolyUp(t, 1), false)
  for a = 1, 12 do t.shards[a], t.shards2[a], t.shards3[a], t.shards4[a] = 0, 0, 0, 0 end
  t.shards[1], t.shards2[1] = 25, 0
  check("새끼 10 → 성체 1", R.exchange(t, 0, 1) and t.shards[1] .. "/" .. t.shards2[1], "15/1")
  R.exchange(t, 0, 1); check("새끼 5는 못 바꿈", R.exchange(t, 0, 1), false)
  t.shards4[1] = 99; check("영수는 더 위가 없음", R.exchange(t, 0, 4), false)
  check("봄 얻기", R.holyUp(t, 5), true); check("봄 LV1", t.hlv[5], 1); check("봄 조각 씀", t.holy[5], 3 - R.shardNeed(0))
  do                                                                  -- 신수를 팀에(2027-01-01 사용자 결정)
    local u = R.start(Save.decode("version=5\nanimal=11\nlevel=45\ngradeV=1\nalv=3,1,1,1,2,0,0,0,0,0,0,5\nalv4=0,0,9,0,0,0,0,0,0,0,0,0\nteam=11,0,-1,-1,-1,-1\ntgrade=1,1,0,0,0,0\nholy=1,0,0,0,0,0,0,0\nholy3=4,0,0,0,0,0,0,0\nhlv2=7,0,0,0,0,0,0,0\nhlv4=3,0,0,0,2,0,0,0\n"), rng(3))
    check("옛 등급별 신수는 한 단계로(조각은 더하고 레벨은 높은 것)", u.holy[1] .. "/" .. u.hlv[1] .. "/" .. u.hlv[5], "5/7/2")
    local again = R.start(Save.decode(Save.encode(u, 1)), rng(3)); check("저장·읽기를 되풀이해도 그대로", again.holy[1] .. "/" .. again.hlv[1], "5/7")
    check("안 가진 신수는 못 넣음", R.place(u, 3, 14), false); check("안 가진 신수는 대장으로도 못 씀", R.place(u, 1, 14), false)
    local p0, a0 = R.teamPower(u), u.stats.element[1]
    check("부하 칸에 청룡", R.place(u, 3, 12) and u.team[3] .. ":" .. R.slotGrade(u, 3) .. ":" .. R.slotLevel(u, 3), "12:5:7")
    check("청룡을 넣으면 팀이 세짐", R.teamPower(u) > p0, true)
    check("신수 1마리는 그 오행 1마리로 셈", u.stats.same[1] .. "/" .. math.floor((u.stats.element[1] - a0) * 100 + .5), "1/10")
    check("신수를 대장과 바꿈: 영수만 한 크기", R.swapSlots(u, 3, 1) and table.concat({ u.animal, u.team[1], u.team[3], R.heroTier(u), R.heroSize(u) <= 188 and 1 or 0 }, " "), "12 12 11 5 1")
    do
      local b = R.start(Save.decode(Save.encode(u, 1)), rng(3)); check("신수 대장 저장·읽기", b.animal .. "/" .. b.team[1] .. "/" .. b.team[3], "12/12/11")
      b.hlv[1] = 0; b = R.start(b, rng(3)); check("안 가진 신수가 대장이면 가진 십이지로", b.animal .. "/" .. b.team[1], "0/0")
    end
    check("대장으로 돌아오기", R.swapSlots(u, 1, 3) and u.team[1] .. "," .. u.team[3], "11,12")
    check("부하끼리는 바꿈", R.swapSlots(u, 3, 2) and u.team[2] .. "," .. u.team[3], "12,0"); R.swapSlots(u, 3, 2)
    check("같은 신수는 한 칸에만", R.place(u, 4, 12) and u.team[3] .. "," .. u.team[4], "-1,12"); R.place(u, 3, 12)
    -- 레벨: 5레벨마다 그 오행 보너스, 10·20·30에 스킬, 40부터 강화(동물과 같다)
    u.hlv[1] = 4; R.refresh(u); local b0 = u.stats.lvBonus[1][1]; u.holy[1] = R.shardNeed(4)
    check("신수 5레벨: 목 동물 체력 +5%", R.holyUp(u, 1) and math.floor((u.stats.lvBonus[1][1] - b0) * 100 + .5), 5)
    check("신수 스킬 3개: 10·20·30·40레벨", table.concat(R.skills(5, 9), ",") .. " " .. table.concat(R.skills(5, 10), ",") .. " " .. table.concat(R.skills(5, 30), ",") .. " " .. table.concat(R.skills(5, 40), ","), "-1,-1,-1 0,-1,-1 0,0,0 1,0,0")
    u.hlv[1] = R.MAX_ALV; u.holy[1] = 1e6; check("신수도 100레벨까지", R.holyUp(u, 1), false)
    local bad = 0
    for h = 1, 8 do
      local d = R.HOLY[h]
      if #d.skills ~= 3 or (d.season or false) ~= (h > 4) then bad = bad + 1 end
      for k = 1, 3 do
        local q, known = d.skills[k], d.season == nil
        for i = 1, #R.BUFFS do if R.BUFFS[i] == q.kind then known = true end end
        if not known or not q.name or not (q.power or q.buff) or d.season and q.power then bad = bad + 1 end
      end
      for a = 11 + h, 11 + h do if not R.PAL_COOL[a] or not R.PAL_LAG[a] or not R.TRAIT[a] then bad = bad + 1 end end
    end
    check("신수 여덟: 스킬 셋씩, 앞 넷은 공격·뒤 넷은 버프", bad, 0)
    -- 계절 버프: 팀에 있을 때만, 열린 것만, 강화하면 커진다
    local function stat(h, lv) u.hlv[h] = lv; R.place(u, 5, -1); R.refresh(u); local s = u.stats; local o = { s.hp, s.crit, s.guard, s.palAtk[2], s.atk, s.palHaste, s.evade, s.critDamage, s.bossDamage, s.palSkill }; R.place(u, 5, 11 + h); s = u.stats; return o, { s.hp, s.crit, s.guard, s.palAtk[2], s.atk, s.palHaste, s.evade, s.critDamage, s.bossDamage, s.palSkill } end
    u.team[3], u.team[4] = -1, -1; R.pals(u); R.refresh(u)
    local o, n = stat(6, 9); check("여름 9레벨: 팀 공격 +5%만", math.floor((n[5] / o[5] - 1) * 1000 + .5) .. "/" .. math.floor((n[2] - o[2]) * 100 + .5), "50/0")
    o, n = stat(6, 20); check("여름 20레벨: 대장 공격 +10%와 치명타 +5%p", math.floor((n[5] / o[5] / 1.05 - 1) * 100 + .5) .. "/" .. math.floor((n[2] - o[2]) * 100 + .5), "10/5")
    R.place(u, 5, -1); o, n = stat(7, 30); check("가을 30레벨: 받는 피해·피하기·우두머리", math.floor((1 - n[3] / o[3]) * 100 + .5) .. "/" .. math.floor((n[7] - o[7]) * 100 + .5) .. "/" .. math.floor((n[9] / o[9] - 1) * 100 + .5), "6/4/12")
    R.place(u, 5, -1); o, n = stat(8, 30); check("겨울 30레벨: 부하 공격·빠르기·스킬", math.floor((n[4] / o[4] / 1.05 - 1) * 100 + .5) .. "/" .. math.floor((n[6] - 1) * 100 + .5) .. "/" .. math.floor((n[10] - 1) * 100 + .5), "12/6/20")
    check("강화 5단계면 버프 2배", math.floor(R.holyBuff(8, 1, 5) / R.holyBuff(8, 1, 0) * 10 + .5), 20)
    -- 같은 30레벨이면: 공격 신수는 영수보다 팀을 더 세게, 계절 신수도 영수만큼은 도움이 된다
    u.alv4[3] = 30; for h = 1, 8 do u.hlv[h] = 30 end
    local function with(a, t) for k = 2, 6 do u.team[k], u.tgrade[k] = -1, 0 end; u.team[2], u.tgrade[2], u.team[3], u.tgrade[3] = 0, 1, a, t; R.pals(u); R.refresh(u); return R.teamPower(u) end
    local spirit, line = with(2, 4), {}
    for h = 1, 8 do line[h] = with(11 + h, 5) / spirit end
    check("공격 신수는 영수보다 셈", line[1] > 1 and line[2] > 1 and line[3] > 1 and line[4] > 1, true)
    -- 여섯 칸이 찬 팀(모두 30레벨 영수)에서 한 칸을 신수로 바꿨을 때
    for a = 1, 12 do u.alv4[a] = 30 end
    local function full(a, t) for k, v in ipairs({ 11, 2, 5, 8, 7, 0 }) do u.team[k], u.tgrade[k] = v, 4 end; u.animal = 11; u.team[6], u.tgrade[6] = a, t; R.pals(u); R.refresh(u); return R.teamPower(u) end
    local base, low = full(4, 4), 9
    for h = 1, 8 do line[h] = math.floor(full(11 + h, 5) / base * 100 + .5); low = math.min(low, line[h] / 100) end
    check("찬 팀에서도 신수 여덟 모두 영수 못지않음", low >= 1, true)
    if os.getenv("HOLY") then print("찬 팀, 용 영수 대비 %", unpack(line)) end
    -- 대장을 신수로 바꿨을 때(같은 30레벨 영수 대장과 견줌)
    for h = 1, 8 do local f = full(4, 4); u.animal, u.team[1], u.tgrade[1] = 11 + h, 11 + h, 5; R.pals(u); R.refresh(u); line[h] = math.floor(R.teamPower(u) / f * 100 + .5) end
    if os.getenv("HOLY") then
      print("대장 신수, 개 영수 대장 대비 %", unpack(line))
      for a = 0, 11 do full(4, 4); u.team[1], u.animal = a, a; for k = 2, 6 do if u.team[k] == a then u.team[k] = 11 end end; R.pals(u); R.refresh(u); line[a + 1] = math.floor(R.teamPower(u) / full(4, 4) * 100 + .5) end
      print("영수 대장 열둘", unpack(line))
    end
    R.autoTeam(u); local lead, count = u.team[1], 0; for k = 2, 6 do if u.team[k] > 11 then count = count + 1 end end
    check("자동 배치는 신수를 대장·부하 어디에나 씀", lead >= 0 and count + (lead > 11 and 1 or 0) > 0, true)
    do local n = 0; for _, c in ipairs(R.bench(u)) do if c.a > 11 then n = n + 1 end end; for k = 1, 6 do if u.team[k] > 11 then n = n + 1 end end; check("후보 줄에 안 쓰는 신수도 모두", n, 8) end
    R.savePreset(u, 2); again = R.start(Save.decode(Save.encode(u, 1)), rng(3)); check("신수가 든 팀·프리셋 저장·읽기", R.presetOn(again, 2) and R.presetUsed(again, 2), true)
    again.hlv = { 0, 0, 0, 0, 0, 0, 0, 0 }; R.fixPresets(again); check("안 가진 신수가 적힌 프리셋은 비움", R.presetUsed(again, 2), false)
    -- 싸움: 신수 스킬이 실제로 나가고 오류가 없다
    for page = 0, 1 do
      for k = 2, 6 do u.team[k], u.tgrade[k] = -1, 0 end
      for k = 2, 5 do u.team[k], u.tgrade[k] = 11 + page * 4 + k - 1, 5 end
      R.pals(u); R.refresh(u)
      local foe; for i = 1, #u.enemies do local e = u.enemies[i]; if e.kind == "wild" and e.dir == u.home then foe = e; break end end
      foe.maxHp, foe.hp, foe.atk, foe.dead = 1e15, 1e15, 0, 0; u.island, u.x, u.y, u.scan = u.home, foe.x - 60, foe.y, 0
      local cast, skill = {}, {}
      for _ = 1, 60 * 20 do
        u.hp = u.stats.hp; R.step(u, 1 / 60, 0, 0)
        for i = 1, #u.events do local v = u.events[i]; if v.kind == "palCast" then cast[v.a.animal] = true; if v.b > 0 then skill[v.a.animal] = (skill[v.a.animal] or 0) + 1 end end end
        u.events = {}
      end
      local c, s = 0, 0; for a = 12 + page * 4, 15 + page * 4 do if cast[a] then c = c + 1 end; if skill[a] then s = s + 1 end end
      check(page == 0 and "공격 신수 넷: 때리고 스킬도 나감" or "계절 신수 넷: 때리기만(스킬은 늘 켜진 버프)", c .. "/" .. s, page == 0 and "4/4" or "4/0")
    end
  end
  do                                                                  -- 몬스터 공격 간격(2027-01-02 사용자 결정): 전(.506초)보다 모두 느리고, 몬스터마다 조금씩 다르다
    local s = R.new(2, rng(7)); local seen, n, lo, hi = {}, 0, 9, 0
    for _, e in ipairs(s.enemies) do if e.kind ~= "box" then
      local c = R.foeCool(e); lo, hi = math.min(lo, c), math.max(hi, c)
      local k = math.floor(c * 1000 + .5); if not seen[k] then seen[k], n = true, n + 1 end
    end end
    check("몬스터는 모두 전보다 느리게(.75~1.06초)", lo >= .75 and hi <= 1.061, true)
    check("몬스터마다 공격 간격이 다름(20가지 넘게)", n > 20, true)
    local sum = 0; for a = 0, 11 do sum = sum + R.FOE_COOL[a] end
    check("평균 .9초쯤, 쥐가 가장 빠르고 소가 가장 느림", math.abs(sum / 12 - .9) < .01 and R.FOE_COOL[0] < .81 and R.FOE_COOL[1] > 1.01, true)
  end
  do                                                                  -- 소환 동물 = 요정(2027-01-01): 가만히 → 한 박자 늦게 출발 → 빠르게 따라붙기 → 제자리
    local s = R.start(Save.decode("version=5\nanimal=11\nlevel=45\ngradeV=1\nalv=3,1,1,1,2,0,0,0,0,0,0,5\nteam=11,0,1,2,3,4\ntgrade=1,1,1,1,1,1\n"), rng(3))
    local function run(t, mx) for _ = 1, t * 60 do R.step(s, 1 / 60, mx or 0, 0); s.events = {} end end
    run(2)
    local function seat(i) local p = s.pals[i]; return p.x - s.palX, p.lift - (p.y - s.palY) - (R.heroSize(s) - (s.barDrop or 0)) end      -- 막대 밑 가운데에서 본 발끝(오른쪽 +, 위 +)
    local function regular()                                            -- 다섯이 제 칸 자리(R.PAL_AT)에 있나
      for i = 1, 5 do local x, up = seat(i); local at = R.PAL_AT[s.pals[i].slot]; if math.abs(x - at[1]) > .5 or math.abs(up + at[2]) > .5 then return false end end
      return true
    end
    check("소환 동물 다섯이 제자리에", regular() and #s.pals, 5)
    check("소환 칸 차례 = 막대 왼쪽·오른쪽·위·왼쪽 아래·오른쪽 아래", (function()      -- 2027-01-02 사용자 결정. 막대: 반 너비 R.BAR_HALF, 밑에서 5~41
      local x, up = {}, {}; for i = 1, 5 do x[i], up[i] = seat(i) end
      local side = up[1] < 41 and up[1] + R.PAL_TALL > 5 and up[1] == up[2] and x[1] < -R.BAR_HALF and x[2] == -x[1]
      return side and x[3] == 0 and up[3] >= 41 + 12 and up[4] < 0 and up[4] == up[5] and x[4] < 0 and x[5] == -x[4] and x[4] > x[1]
    end)(), true)
    local px, cover = {}, 0
    for i = 1, 5 do px[i] = s.pals[i].x end
    run(3); local still = true
    for i = 1, 5 do local p = s.pals[i]; still = still and p.x == px[i]
      for dx = -3, 3, 3 do for dy = -4, 4, 4 do          -- 흔들림(좌우 3, 위아래 4)까지: 체력 막대(반 너비 68, 밑 5 ~ 위 41)와 모서리 8px 넘게 겹치면 가린 것
        local x, up = math.abs(p.x + dx - s.x) - R.PAL_HALF, p.lift - (p.y - s.y) + dy - (R.heroSize(s) - (s.barDrop or 0))
        if 68 - x > 8 and math.min(up + R.PAL_TALL, 41) - math.max(up, 5) > 8 then cover = cover + 1 end
        if math.abs(p.x + dx - s.x) - R.PAL_HALF < 50 and up < -7 then cover = cover + 1 end      -- 머리 높이 아래에서는 대장 곁 50px 밖
      end end end
    check("소환 동물: 돌지 않고 제자리", still, true)
    check("소환 동물: 흔들려도 대장·체력 막대를 안 가림", cover, 0)
    local hi, x0 = s.palX, s.x
    run(.1, 1); check("소환 동물: 내가 움직여도 한 박자 가만히", s.palX == hi and s.x > x0 + 10, true)
    local top, round = 0, true
    for _ = 1, 60 do local qx, hx = s.palX, s.x; run(1 / 60, 1); top = math.max(top, (s.palX - qx) / math.max(1, s.x - hx)); round = round and regular() end
    check("소환 동물: 나보다 빠르게 따라붙음", top > 1.3, true)
    check("소환 동물: 달리는 동안 바로 뒤에, 오각형 그대로", s.x - s.palX > 5 and s.x - s.palX < 45 and round, true)
    run(.8); check("소환 동물: 멈추면 대장 머리 위", s.palX == s.x and regular(), true)
    local a, b = s.pals[1], s.pals[3]; local ax, bx = a.x, b.x          -- 칸을 바꾸면 서로의 꼭짓점으로 날아간다
    R.swapSlots(s, a.slot, b.slot); run(1 / 60); check("소환 동물: 칸을 바꾸면 선 자리에서 출발", math.abs(a.x - ax) < 30 and math.abs(b.x - bx) < 30, true)
    run(1.5); local sx = R.palSpot(s, a.slot); check("소환 동물: 새 자리에 도착", math.abs(a.x - sx) < 1, true)
    check("싸우는 동안 막대 위 동물이 비켜서 받은 피해 숫자가 다 보임, 끝나면 돌아옴", (function()
      local foe; for _, e in ipairs(s.enemies) do if e.town and e.kind == "wild" then foe = e; break end end
      s.island, s.x, s.y, s.scan = M.TOWN, foe.x + 70, foe.y, 0; s.hp = s.stats.hp; run(.5)
      local hid = 0
      for _ = 1, 60 do
        s.hp, foe.hp, foe.dead = s.stats.hp, foe.maxHp, 0; run(1 / 60)
        local x, y, lift = R.palSpot(s, 4); if math.abs(x - s.palX) - R.PAL_HALF < R.HURT_HALF then hid = hid + 1 end
      end
      local busy = s.aside
      s.x, s.y = M.homeAt(M.TOWN); s.scan = 0; for _, e in ipairs(s.enemies) do if e.town then e.dead = 999 end end; run(4)
      return hid .. "/" .. busy .. "/" .. s.aside .. "/" .. tostring(regular())
    end)(), "0/1/0/true")
  end
  do                                                                  -- 연습 모드 이동 "빠르게": 같은 걸음을 여러 번 나눠 걷는다. 벽은 못 뚫는다
    local a, b = R.new(0, rng(3)), R.new(0, rng(3)); b.rush = 8
    for _, g2 in ipairs({ a, b }) do g2.x, g2.y = 300, 64; for _ = 1, 12 do g2.hp = g2.stats.hp; R.step(g2, 1 / 60, 1, 0); g2.events = {} end end
    check("빠르게 = 8배로 걸음", math.floor((b.x - 300) / (a.x - 300) + .5), 8)
    for _ = 1, 600 do b.hp = b.stats.hp; R.step(b, 1 / 60, 0, -1); b.events = {} end
    check("빠르게 걸어도 막힌 곳은 못 뚫음", M.walk(M.TOWN, b.x, b.y), true)
  end
  -- 전장 아래 동물 칸(2026-12-31): 끌어서 자리 바꾸기 · 후보 줄 · 프리셋
  do
    local s = R.start(Save.decode("version=5\nanimal=11\nlevel=45\ngradeV=1\nalv=3,1,0,0,2,0,0,0,0,0,0,5\nalv2=1,0,0,0,0,0,0,0,0,0,0,0\nteam=11,0,1,-1,-1,-1\ntgrade=1,1,1,0,0,0\n"), rng(3))
    local function team() local o = {}; for k = 1, 6 do o[k] = s.team[k] .. ":" .. s.tgrade[k] end return table.concat(o, " ") end
    check("시작 팀", team(), "11:1 0:1 1:1 -1:0 -1:0 -1:0")
    local p2 = s.pals[1]; p2.x = p2.x + 77; local x2 = p2.x
    check("부하끼리 맞바꿈", R.swapSlots(s, 2, 3) and team(), "11:1 1:1 0:1 -1:0 -1:0 -1:0")
    check("부하는 선 자리에서 새 칸으로", s.pals[2].animal == 0 and s.pals[2].slot == 3 and s.pals[2].x, x2)
    check("부하를 대장 칸으로 → 대장이 바뀜", R.swapSlots(s, 3, 1) and s.animal .. " " .. team(), "0 0:1 1:1 11:1 -1:0 -1:0 -1:0")
    check("대장을 부하 칸으로 → 되돌아옴", R.swapSlots(s, 1, 3) and s.animal, 11)
    check("부하를 빈 칸으로 옮김", R.swapSlots(s, 3, 6) and team(), "11:1 1:1 -1:0 -1:0 -1:0 0:1")
    check("대장은 빈 칸으로 못 감", R.swapSlots(s, 1, 4), false)
    check("빈 칸은 못 끌고, 제자리·칸 밖도 안 됨", R.swapSlots(s, 4, 2) or R.swapSlots(s, 2, 2) or R.swapSlots(s, 2, 7), false)
    s.level = 10; R.refresh(s); check("닫힌 칸에는 못 놓음", R.swapSlots(s, 2, 5), false); s.level = 45; R.refresh(s)
    local b = R.bench(s)
    local seen, down = {}, true
    for i = 1, #b do seen[i] = b[i].a .. ":" .. b[i].t; if i > 1 and b[i].power > b[i - 1].power then down = false end end
    check("후보 = 소환 안 한 동물(쥐는 안 쓰는 성체), 센 차례", table.concat(seen, " "), "0:2 4:1"); check("후보는 전투력 내림차순", down, true)
    local _, _, pw = R.animalPower(s, 4, 1, 2, 0); check("후보 전투력 = 동물 창 전투력", b[2].power, pw)
    check("후보를 누르면 그 칸에", R.place(s, 2, b[2].a, b[2].t) and team(), "11:1 4:1 -1:0 -1:0 -1:0 0:1")
    -- 프리셋
    check("처음에는 모두 빈 프리셋", R.presetUsed(s, 1) or R.presetUsed(s, 5) or R.usePreset(s, 1), false)
    local one = team(); R.savePreset(s, 1); check("저장하면 지금 팀과 같음", R.presetOn(s, 1), true)
    R.place(s, 1, 0, 2); R.place(s, 3, 1); local two = team(); R.savePreset(s, 5)
    check("팀을 바꾸면 1번과 다름", R.presetOn(s, 1), false)
    check("1번 누르기 → 그대로 돌아옴", R.usePreset(s, 1) and team() .. " " .. s.animal .. " " .. #s.pals, one .. " 11 2")
    check("같은 프리셋을 또 누르면 그대로", R.usePreset(s, 1), false)
    check("5번 누르기", R.usePreset(s, 5) and team() .. " " .. s.animal, two .. " 0")
    local power = R.teamPower(s); R.usePreset(s, 1); R.usePreset(s, 5); check("오가도 능력은 그대로", math.abs(R.teamPower(s) - power) < 1e-6, true)
    s.hp = 5; R.usePreset(s, 1); check("프리셋을 바꿔도 체력은 차지 않음", s.hp, 5)
    local again = R.start(Save.decode(Save.encode(s, 1)), rng(3))
    check("프리셋 저장·읽기", R.usePreset(again, 5) and again.team[1] .. ":" .. again.tgrade[1] .. " " .. again.team[3], "0:2 1")
    again.presetA[1] = 9; R.fixPresets(again); check("가지지 않은 동물이 적힌 프리셋은 비움", R.presetUsed(again, 1), false)
    check("옛 저장은 빈 프리셋", R.presetUsed(R.start(Save.decode("version=5\nanimal=1\nlevel=3\n"), rng(1)), 1), false)
  end
  local tk = Save.decode(Save.encode(t, 1))
  check("신수 조각·레벨 저장", tk.holy[1] * 10 + tk.hlv[5], t.holy[1] * 10 + 1)
  check("옛 저장은 신수 0", Save.decode("version=5\nanimal=1\nlevel=3\n").holy[8], 0)
  -- 단계는 내 사냥 레벨이 아니라 동물 레벨이 정한다
  local lv = t.level
  t.level = 60; check("사냥 레벨이 높아도 새끼", R.heroTier(t), 1); t.level = lv
  t.alv[7], t.shards[7] = 40, 100; R.refresh(t); check("새끼 레벨이 높아도 새끼(등급은 따로)", R.heroTier(t), 1)
  check("성체 조각 없으면 성체 못 얻음", R.obtain(t, 6, 2), false)
  t.shards2[7] = 2; clear(t); R.obtain(t, 6, 2)
  local evolved = false
  for _, ev in ipairs(t.events) do if ev.kind == "evolve" then evolved = true end end
  check("성체를 얻어도 칸 등급은 그대로", evolved or R.heroTier(t) * 10 + t.alv2[7], 11)
  clear(t); R.place(t, 1, 6, 2)
  for _, ev in ipairs(t.events) do if ev.kind == "evolve" then evolved = true end end
  check("칸을 성체로 바꾸면 진화", evolved and R.heroTier(t), 2)
  check("없는 등급은 못 넣음", R.place(t, 1, 6, 4), false)
  check("내 동물 레벨은 가장 높은 등급 레벨", R.alevel(t, 6), 1)
  check("칸 등급 저장", Save.decode(Save.encode(t, 1)).tgrade[1], 2)
  -- 등급 성장: 같은 레벨이면 높은 등급이 세고, 낮은 등급도 레벨 차이로 앞설 수 있다
  local up = true
  for lv = 1, 200, 7 do for k = 1, 3 do if R.gradeMult(k + 1, lv) <= R.gradeMult(k, lv) then up = false end end end
  check("같은 레벨이면 높은 등급이 셈", up, true)
  do                                                                 -- 새끼 10·20·30레벨 보상: 그 새끼 공격·체력 +10%씩
    local over = 0
    for lv = 1, 100 do if R.gradeMult(1, lv) >= R.gradeMult(2, lv) then over = over + 1 end end
    check("새끼 보상을 받아도 같은 레벨 성체보다 약함", over, 0)
    check("새끼 9·10·20·30·100레벨 보상", table.concat({ R.cubMult(9), R.cubMult(10), R.cubMult(20), R.cubMult(30), R.cubMult(100) }, ","), "1,1.1,1.2,1.3,1.3")
    local s = R.new(4, rng(4)); s.alv[5] = 9; R.refresh(s); local atk, hp = s.stats.atk, s.stats.hp
    s.alv[5] = 10; R.refresh(s)
    check("새끼 10레벨이 되면 공격 +10%와 한 레벨만큼", math.abs(s.stats.atk / atk - 1.1 * 1.9 / 1.8) < 1e-9 and math.abs(s.stats.hp / hp - 1.1 * 1.9 / 1.8) < 1e-9, true)
  end
  check("새끼 30 > 영수 10", R.gradeMult(1, 30) > R.gradeMult(4, 10), true)
  check("영수 LV11 배율", math.floor(R.gradeMult(4, 11) * 100 + .5), 416)
  -- 레벨 보너스: 5 체력 · 15 공격 · 25 회복 · 35 보스 · 45 주문력, 50마다 되풀이
  check("LV4 체력 보너스 없음", R.levelBonusCount(4, 1), 0)
  check("LV55 체력 보너스 2번", R.levelBonusCount(55, 1), 2)
  check("LV64 공격 1번", R.levelBonusCount(64, 2), 1)
  local nl, nk = R.nextLevelBonus(45); check("LV45 다음은 55 체력", nl * 10 + nk, 551)
  nl, nk = R.nextLevelBonus(0); check("LV0 다음은 5 체력", nl * 10 + nk, 51)
  local hp0 = t.stats.hp
  t.alv2[7] = 5; R.refresh(t)
  local hp5 = t.stats.hp
  t.alv2[7] = 1; R.refresh(t)
  local a2, p2 = t.team[2], 0                                        -- 부하 체력 20%씩 보탬(같은 오행 부하면 보너스도 함께)
  p2 = R.gradeMult(R.slotGrade(t, 2), R.slotLevel(t, 2)) * R.PAL_SHARE
  local same = G.branchElement(a2) == G.branchElement(6)
  local function body(lv, b) return R.gradeMult(2, lv) * b + p2 * (same and b or R.levelBonus(t)[G.branchElement(a2) + 1][1]) end
  check("LV5 체력 보너스 +1번(새끼 LV40이 이미 1번)", math.abs((hp5 - t.absorb[1]) / (t.stats.hp - t.absorb[1]) - body(5, 1.1) / body(1, 1.05)) < 1e-9, true)
  local lb = R.levelBonus({ alv = { 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0, 0 }, alv2 = { 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0, 0 }, alv3 = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }, alv4 = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 } })
  check("다른 등급 보너스는 따로 쌓임(목 체력 +10%)", math.floor(lb[1][1] * 100 + .5) * 10 + math.floor(lb[2][1] * 100 + .5) - 100, 1100)
  -- 스킬: 새끼 0 · 성체 1 · 왕 2 · 영수 3, 10·20·30에 열림, 40부터 10마다 차례로 강화(5단계까지)
  local sk = R.skills(4, 9); check("영수 LV9 스킬 잠김", sk[1], -1)
  sk = R.skills(4, 30); check("영수 LV30 스킬 셋 열림", sk[1] + sk[2] + sk[3], 0)
  sk = R.skills(4, 60); check("영수 LV60 각 1단계", sk[1] * 100 + sk[2] * 10 + sk[3], 111)
  sk = R.skills(4, 70); check("영수 LV70 첫째 2단계", sk[1], 2)
  sk = R.skills(2, 60); check("성체 LV60 첫째 3단계, 둘째 없음", sk[1] * 10 + sk[2] + 1, 30)
  sk = R.skills(3, 500); check("왕 강화는 5단계까지", sk[1] * 10 + sk[2], 55)
  sk = R.skills(1, 50); check("새끼는 스킬 없음", sk[1], -1)
  local _ = hp0
  check("1번째 칸 바꾸면 내 동물", R.place(t, 1, pick) and t.animal, pick); check("같은 동물·같은 등급은 한 칸만: 두 칸을 맞바꿈", t.team[2] ~= pick and t.team[2] >= 0, true)
  -- 동료가 상대를 문다
  local e2 = t.enemies[1]
  for _, e in ipairs(t.enemies) do if e.pack then e2 = e; break end end   -- 무리 시계 시험에 쓸 무리 몬스터
  for i = 1, 5 do t.absorb[i] = 150 end; R.refresh(t); t.hp = t.stats.hp   -- 무리는 짝수 고리(2고리부터)에 있어 넉넉한 힘으로 시험한다
  t.island, t.x, t.y, t.scan = e2.dir, e2.x - 90, e2.y, 0
  local bit = false
  for _ = 1, 300 do R.step(t, 1 / 60, 0, 0); for _, ev in ipairs(t.events) do if ev.kind == "palCast" then bit = true end end; clear(t) end
  check("부하도 함께 때림", bit, true)
  -- 무리마다 시계 하나: 다 잡아야 돈다
  local pk = e2.pack
  for _, m in ipairs(pk.members) do if m.dead <= 0 then m.hp = 1e-9; t.island, t.x, t.y, t.scan = m.dir, m.x - 60, m.y, 0; for _ = 1, 120 do if m.dead > 0 then break end; t.hp, t.down = t.stats.hp, 0; R.step(t, 1 / 60, 0, 0); clear(t) end end end   -- 4번째 고리 무리라 세서 체력을 채워 둔다
  check("무리 시계는 다 잡혀야", pk.dead > 0, true)
  t.x, t.y, t.scan = pk.hx, pk.hy, 0; R.step(t, 1 / 60, 0, 0)
  local shown = 0
  for _, w in ipairs(t.waiting) do if w == pk then shown = shown + 1 end; if w.pack then shown = -99 end end
  check("다시 나올 자리 표시(무리 하나)", shown, 1)
  local saw = pk.dead
  for _ = 1, 3 do t.scan = 0; R.step(t, 1 / 60, 0, 0) end
  check("무리 시계 흐름", pk.dead < saw, true)
  -- 소환 동물 관계(관계마다 효과 하나): 子丑 육합 + 子午 충 + 申子辰 삼합(수국)
  check("육합 子丑·寅亥", G.sixPair(0, 1) and G.sixPair(2, 11) and not G.sixPair(0, 0), true); check("형 子卯·寅申", G.punish(0, 3) and G.punish(2, 8) and not G.punish(2, 3), true)
  local syn = R.new(11, rng(1))
  syn.level, syn.alv = 45, { 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1 }
  R.refresh(syn)
  local hp0, crit0 = syn.stats.hp, syn.stats.crit
  for k, a in ipairs({ 0, 1, 8, 4, 6 }) do R.place(syn, k + 1, a) end
  local sb, st = syn.synergy, syn.stats
  check("관계 개수", (sb.count.pair or 0) .. "," .. sb.count.clash .. "," .. sb.count.trio, "0,1,1"); check("관계 선", #sb.pairs, 1)
  check("육합은 뺌, 부하 다섯이 체력 100% 보탬(소는 1.5배)", math.floor(st.hp / hp0 * 100 + .5), 210); check("충 → 치명 +8%p", math.floor((st.crit - crit0) * 100 + .5), 8)
  -- 수 속성: 삼합 수국 +50%, 소환 수 동물 子·辰? (子 수, 辰 토) → 수 동물 1마리 +10%
  check("삼합 수국 + 수 소환 1마리, 子亥 음양 짝 ×1.6", math.floor(st.element[5] * 100 + .5), 256)
  check("토 소환 2마리(丑·辰) +30%", math.floor(st.element[3] * 100 + .5), 130)
  for k = 2, 6 do R.place(syn, k, -1) end
  R.place(syn, 2, 4); check("같은 등급은 옮겨질 뿐", R.place(syn, 3, 4) and syn.team[2] .. "," .. syn.team[3], "-1,4")
  check("대장을 빈 칸으로 못 옮김", R.place(syn, 4, 11), false); check("대장 → 빈 칸은 미리보기 없음", R.previewTeam(syn, 11, 1)[4], false)
  check("대장과 부하 맞바꿈", R.place(syn, 1, 4) and syn.animal .. "," .. syn.team[3], "4,11"); R.place(syn, 1, 11)
  for t = 2, 4 do syn[R.LV[t]][5] = 1 end; syn.alv[2] = 1
  for t = 1, 4 do R.place(syn, t + 1, 4, t) end; R.place(syn, 6, 1)                    -- 辰 네 등급 + 丑: 辰辰은 자형(子子는 자형이 아니다)
  check("같은 오행 다섯 → +150%, 셋 모임 2배", math.floor(syn.stats.element[3] * 100 + .5), 500); check("辰辰 자형 → 회복 줄어듦", (syn.synergy.count.self or 0) > 0 and syn.stats.regenSpeed < R.new(0, rng(1)).stats.regenSpeed, true)
  for k = 2, 6 do R.place(syn, k, -1) end
  R.place(syn, 2, 0); check("돼지·쥐는 셋 모임 아님, 음양 짝만", math.floor(syn.stats.element[5] * 100 + .5), 176)
  syn.alv2[1] = 1; R.place(syn, 3, 0, 2); check("대장까지 수 셋 → (1 + 30%) × 2 × 음양 짝 1.6", math.floor(syn.stats.element[5] * 100 + .5), 416)
  syn.alv3[1] = 1; R.place(syn, 1, 0, 3); check("등급이 다른 쥐 셋도 됨", math.floor(syn.stats.element[5] * 100 + .5), 260)
  for k = 2, 6 do R.place(syn, k, -1) end
  R.place(syn, 2, 2); R.place(syn, 3, 5); check("형 → 받는 피해 +10%", math.floor(syn.stats.guard * 100 + .5), 110)
  check("소환 다섯", R.TEAM - 1, 5)
  local tb = Save.decode(Save.encode(t, 1))
  check("저장 칸", table.concat(tb.team, ","), table.concat(t.team, ",")); check("저장 조각", table.concat(tb.shards, ","), table.concat(t.shards, ","))
  check("저장 동물 레벨", table.concat(tb.alv, ","), table.concat(t.alv, ",")); check("저장 성체 레벨", table.concat(tb.alv2, ","), table.concat(t.alv2, ",")); check("저장 돌린 수", tb.spins, t.spins)
  check("옛 저장: 동물 레벨 27 → 새끼 14·성체 10·왕 3", (function() local o = Save.decode("version=5\nanimal=1\nlevel=3\nalv=0,27\n"); R.start(o, rng(1)); return o.alv[2] * 10000 + o.alv2[2] * 100 + o.alv3[2] end)(), 141003)
  local legacy = R.start(Save.decode("version=2\nanimal=4\nlevel=12\n"), rng(2))
  check("옛 저장 1번째 칸", legacy.team[1], 4); check("옛 저장 동물 LV1", legacy.alv[5], 1)

  -- 지도
  local ok, land = true, true
  for i = 1, 5 do
    for t = 0, 1, .02 do
      local x, y = M.along(i, t)
      if not M.onRoad(i, x, y) or not M.inside(i, x, y, 300) then ok = false end
    end
    for k = 1, 3 do local e = M.elites[i][k]; if not M.inside(i, e.x, e.y, 300) or M.ring(e.x, e.y) ~= k * 2 then ok = false; print("우두머리 자리", i, k, M.ring(e.x, e.y)) end end
    local x, y = M.clamp(i, M.world(i, 40000, 9000))
    if not M.inside(i, x, y) then land = false end
    for _, s in ipairs(M.safe[i]) do if not M.onPad(i, s.padX, s.padY) or M.onPad(i, s.x, s.y + 90) then land = false end end
  end
  local clear2, theme = true, true
  for i = 1, 5 do
    for t = 0, 1, .005 do local x, y = M.along(i, t); if M.lakeAt(i, x, y, 60) or M.tier(i, x, y) > 0 then clear2 = false end end
    if #M.hills[i] < 2 or i ~= 5 and #M.lakes[i] < 1 or #M.patches[i] < 6 then theme = false end   -- 섬이 4분의 1이 되어 수도 줄었다
    for _, f in ipairs(M.lakes[i]) do local x, y = M.push(i, f.x + 5, f.y); if M.lakeAt(i, x, y) then clear2 = false end end
  end
  local gates = true
  for i = 1, 5 do
    for k = 1, 2 do
      local s = M.gates[i][k]
      if not M.inside(i, s.x, s.y, 200) or not M.onRoad(i, s.x, s.y) or M.lakeAt(i, s.inX, s.inY, 60) or M.gateAt(i, s.inX, s.inY) then gates = false end
      local ox, oy = M.offset(i, s.to)            -- 마주 보는 포탈은 바다 건너 바로 앞
      for n = 1, 2 do local o = M.gates[s.to][n]; if o.to == i then local d = ((o.x + ox - s.x) ^ 2 + (o.y + oy - s.y) ^ 2) ^ .5; if math.abs(d - (M.APART + 2 * math.sin(math.pi / 5) * M.TOWN_PUSH - 2 * M.GATE)) > 1 then gates = false end end end
      local c = R.new(0, rng(3)); c.opened[s.to] = 1; c.island, c.x, c.y, c.pouch = i, s.x, s.y, 5
      R.step(c, 1 / 60, 0, 0)
      if c.island ~= s.to or not M.inside(c.island, c.x, c.y, 200) then gates = false end
      R.step(c, 1 / 60, 0, 0); if c.island ~= s.to then gates = false end
    end
    do                                            -- 배꽃 마을 바깥길 ↔ 섬: 꺼져 있으면 그대로, 켜지면 오간다
      local a, b = M.gates[M.TOWN][i], M.gates[i][3]
      local c = R.new(0, rng(3)); c.x, c.y = a.x, a.y
      R.step(c, 1 / 60, 0, 0); if c.island ~= M.TOWN then gates = false end
      c.opened[i] = 1; R.step(c, 1 / 60, 0, 0)
      if c.island ~= i or M.gateAt(i, c.x, c.y) or not M.inside(i, c.x, c.y, 200) then gates = false end
      c.x, c.y = b.x, b.y; R.step(c, 1 / 60, 0, 0)
      if c.island ~= M.TOWN or M.gateAt(M.TOWN, c.x, c.y) or not M.walk(M.TOWN, c.x, c.y) then gates = false end
      if not M.onRoad(M.TOWN, a.x, a.y) or not M.onRoad(i, b.x, b.y) then gates = false end
    end
    for k = 0, 359 do                             -- 이웃 섬과 겹치지 않음
      local a = math.rad(k); local r = M.shore[i][k * 2 + 1]
      local x, y = M.center[i].x + math.cos(a) * r, M.center[i].y + math.sin(a) * r
      for j = 1, 5 do if j ~= i then local ox, oy = M.offset(i, j); if M.inside(j, x - ox, y - oy) then gates = false end end end
    end
  end
  check("이웃 섬끼리 건너가기 포탈", gates, true)
  local wade = #M.deep > 0
  for _, f in ipairs(M.deep) do if M.lakeAt(5, f.x, f.y) or not M.walk(5, f.x, f.y) then wade = false end end
  check("수 섬: 연못 위도 걸어 다닌다", wade, true)
  check("큰길에 못·언덕 없음, 못에서 밀려남", clear2, true); check("섬마다 언덕·못·땅 무늬", theme, true)
  local function pace(x, y, push)                 -- 1초 동안 간 거리
    local r = R.new(0, rng(3)); r.enemies, r.packs, r.near, r.island, r.x, r.y = {}, {}, {}, 1, x, y
    for _ = 1, 60 do R.step(r, 1 / 60, 0, push) end
    return math.abs(r.y - y) / push
  end
  local rx, ry = M.world(1, 900 * M.S, 95 * M.S)
  local far = pace(rx, ry + 1500 * M.S, .9)
  local walkOn = R.new(0, rng(3)); check("걸음: 땅 230, 길 위 311", walkOn.stats.speed .. "/" .. math.floor(walkOn.stats.speed * R.ROAD + .5), "230/311")
  check("부스터로 빨라짐", pace(rx, ry + 1500 * M.S, 1) > far * 1.2, true)
  check("길이 섬 안에 이어짐", ok, true); check("바다로 못 나감·포탈 자리", land, true)

  -- 내 사주로 시작: 2000-01-01 午시 = 己卯년 丙子월 戊午일 → 토끼띠, 일간 戊(토) → 잿빛 언덕 마을
  local me = R.new(R.birth(S.pillars(2000, 1, 1, 6)), rng(5))
  check("띠 동물", me.animal, 3); check("시작은 가운데 마을, 고향 섬은 일간 오행", M.REGIONS[me.island].name .. "/" .. M.REGIONS[me.home].name, "배꽃 마을/잿빛 언덕")
  check("일주에 내 간지", G.name(me.hand[3]), "戊午"); check("네 기둥 모두 새김", me.hand[1] >= 0 and me.hand[4] >= 0, true)
  -- 타고난 명식 오행: 己卯 丙子 戊午 + 시주 → 8글자, 토·화 둘 이상. 글자 하나마다 그 오행 공격력 ×1.01
  local nc = R.natalCounts(me.natal)
  check("명식 8글자", nc[1] + nc[2] + nc[3] + nc[4] + nc[5], 8); check("토 글자", nc[3] >= 2, true); check("화 글자", nc[2] >= 2, true)
  local withNatal = me.stats.element[3]
  local keepNatal = me.natal; me.natal = { -1, -1, -1, -1 }; R.refresh(me)
  check("명식 토 보너스(글자마다 ×1.01)", math.floor(withNatal / me.stats.element[3] * 1e4 + .5), math.floor(1.01 ^ nc[3] * 1e4 + .5))
  me.natal = keepNatal; R.refresh(me)
  check("모르는 기둥은 안 셈", R.natalCounts({ -1, -1, me.natal[3], -1 })[3] + R.natalCounts({ -1, -1, me.natal[3], -1 })[2], 2)
  check("포탈 밖에서는 이동 불가", R.travel(me, 1), false)
  me.x, me.y = M.safe[me.island][1].padX, M.safe[me.island][1].padY
  check("포탈 이동", R.travel(me, 1), true); check("도착 섬", me.island, 1)
  R.step(me, 1 / 60, 0, 0); check("도착하자마자 다시 열리지 않음", me.pad, false)

  local g = R.new(0, rng(7))
  local match, calm, road, sea, lone = true, true, true, false, 0
  for _, e in ipairs(g.enemies) do
    if e.animal and e.kind ~= "boss" and G.branchElement(e.animal) ~= e.element then match = false end
    if e.kind == "lone" then lone = lone + 1 end
    if not M.inside(e.dir, e.hx, e.hy) or M.lakeAt(e.dir, e.hx, e.hy) then sea = true end
    if not e.town and not e.den and e.hx ^ 2 + e.hy ^ 2 < (M.START - 100) ^ 2 then calm = false end
    if e.kind == "wild" and not e.town and not e.den and M.roadGap(e.dir, e.hx, e.hy) < R.sight(e) - 40 then road = false end
  end
  check("맵 오행과 동물 오행", match, true); check("센 요괴 곳곳에(섬마다 고리마다 하나쯤)", lone >= 15, true)
  check("마을 가까이에는 상대 없음", calm, true)
  for seed = 7, 10 do                               -- 포탈 둘레에는 몬스터가 나오지 않는다. 토막마다 몬스터는 빠짐없이
    local p, near, few = seed == 7 and g or R.new(0, rng(seed)), 1e9, 99
    local count = {}
    for _, e in ipairs(p.enemies) do
      if e.kind ~= "box" then
        for k = 1, (e.town or e.den) and 0 or 2 do local s = M.gates[e.dir][k]; near = math.min(near, ((e.hx - s.x) ^ 2 + (e.hy - s.y) ^ 2) ^ .5) end
        if not e.town and not e.den then local c = e.dir * 10 + e.ring; count[c] = (count[c] or 0) + 1 end
      end
    end
    for i = 1, 5 do for ring = 1, R.RINGS do few = math.min(few, count[i * 10 + ring] or 0) end end
    check("포탈 둘레 비움·토막마다 몬스터(씨앗 " .. seed .. ")", tostring(near >= R.GATE_CLEAR - 120) .. "/" .. tostring(few >= 1), "true/true")
  end
  do                                                 -- 열두 동물 굴(den.lua)
    local per = {}
    for i = 1, 5 do per[i] = 0; for _, o in ipairs(M.doors[i]) do per[i] = per[i] + 1 end end
    check("섬마다 굴 수(목화토금수)", table.concat(per, ",") .. (M.noDen or ""), "2,2,4,2,2")
    local kinds, kings, same, lost, rise, doors = {}, 0, true, 0, true, 0
    for _, e in ipairs(g.enemies) do
      local d = M.dens[e.dir]
      if d then
        if e.animal ~= d.animal or not e.den then same = false end
        if e.king then kings = kings + 1; if d.floor ~= M.DEN_FLOORS or e.kind ~= "elite" then same = false end else kinds[e.animal * 20 + e.monster] = true end
      end
    end
    local n = 0; for _ in pairs(kinds) do n = n + 1 end
    check("굴에는 그 동물만, 2굴에 왕 하나씩, 동물마다 18종 모두", tostring(same) .. kings .. "/" .. n, "true12/" .. 12 * 18)
    for i = M.TOWN + 1, M.TOWN + 24 do                 -- 문에서 모든 몬스터·문까지 걸어갈 수 있다
      local d, seen, list = M.dens[i], {}, { { M.dens[i].inX, M.dens[i].inY } }
      for _, o in ipairs(M.doors[i]) do if M.doorAt(i, o.inX, o.inY) or not M.walk(i, o.inX, o.inY) then lost = lost + 1 end end
      while #list > 0 do
        local p = table.remove(list)
        for _, s in ipairs({ { 20, 0 }, { -20, 0 }, { 0, 20 }, { 0, -20 } }) do
          local x, y = p[1] + s[1], p[2] + s[2]; local key = math.floor(x / 20 + .5) * 1000 + math.floor(y / 20 + .5)
          if not seen[key] and M.walk(i, x, y) then seen[key] = true; list[#list + 1] = { x, y } end
        end
      end
      local function got(x, y) for a = -2, 2 do for b = -2, 2 do if seen[(math.floor(x / 20 + .5) + a) * 1000 + math.floor(y / 20 + .5) + b] then return true end end end end
      for _, m in ipairs(d.marks) do if not got(m.x, m.y) then lost = lost + 1; print("못 가는 자리", i, m.x, m.y) end end
      for _, o in ipairs(M.doors[i]) do doors = doors + 1; if not got(o.x, o.y + (o.up and -30 or 20)) then lost = lost + 1; print("못 가는 문", i, o.x, o.y) end end
      if d.floor > 1 and d.ring <= M.dens[i - 1].ring then rise = false end
    end
    local wrong = ""                                   -- 포탈에서 가까운 굴이 쉽다. 토 섬은 개 < 소 = 양 < 용
    for i = 1, 5 do for _, a in ipairs(M.doors[i]) do for _, b in ipairs(M.doors[i]) do
      local da, db = a.x ^ 2 + a.y ^ 2, b.x ^ 2 + b.y ^ 2
      if M.dens[a.to].ring < M.dens[b.to].ring and da >= db then wrong = wrong .. i .. ":" .. a.animal .. ">" .. b.animal .. " " end
    end end end
    check("포탈에서 가까운 굴일수록 쉬움", wrong, "")
    local function ring(a) return M.dens[M.denId(a, 1)].ring * 10 + M.dens[M.denId(a, 2)].ring end
    check("토 굴: 개가 가장 쉽고 소·양은 같고 용이 가장 어려움", ring(10) < ring(1) and ring(1) == ring(7) and ring(7) < ring(4), true)
    local odd, by = 0, {}                              -- 권장 레벨: 5단위 시작, 센 굴일수록 낮지 않게, 두 층이 같게
    for a = 0, 11 do
      local d, e = M.dens[M.denId(a, 1)], M.dens[M.denId(a, 2)]
      if d.level % 5 ~= 0 or d.level ~= e.level then odd = odd + 1 end
      for b = 0, 11 do if ring(a) < ring(b) and d.level > M.dens[M.denId(b, 1)].level then odd = odd + 1 end end
      by[a + 1] = d.level
    end
    check("굴 권장 레벨(쥐~돼지의 시작 레벨, +10까지)", odd .. "/" .. table.concat(by, ",") .. "/" .. M.DEN_SPAN, "0/25,20,25,10,25,10,25,20,10,25,10,10/10")
    check("목 섬: 토끼굴이 호랑이굴보다 쉬움", ring(3) .. "<" .. ring(2), "13<46")
    local few, area = 99, 0; for i = M.TOWN + 1, M.TOWN + 24 do few = math.min(few, #M.dens[i].marks); local d = M.dens[i]; area = math.max(area, d.w * d.h) end
    check("큰 굴: 넓이 4배, 층마다 몬스터 10 넘음(2027-01-02 줄임)", area >= 15 * 22 * 3.8 and few >= 11, true)
    check("굴 안 모든 자리와 문에 걸어갈 수 있음", lost .. "/" .. doors, "0/36"); check("깊은 굴일수록 셈", rise, true)
    local w, out = R.new(0, rng(3)), 0
    for i = 1, 5 do for _, o in ipairs(M.doors[i]) do
      w.island, w.x, w.y, w.scan = i, o.inX, o.inY, 0
      local function walk(mx, my, secs) for _ = 1, secs * 60 do local at = w.island; w.hp = w.stats.hp; R.step(w, 1 / 60, mx, my); w.events = {}; if w.island ~= at then return end end end
      walk(0, -1, 2); if w.island ~= o.to then out = out + 1; print("못 들어감", i, o.animal, w.island) end
      walk(0, 1, 2); if w.island ~= i then out = out + 1; print("못 나옴", i, o.animal, w.island) end
    end end
    check("동굴 문: 걸어 들어가고 걸어 나옴", out, 0)
    local id = M.denId(5, 2); w.island, w.x, w.y = id, M.dens[id].inX, M.dens[id].inY
    local souls = w.shards4[6]; for _, e in ipairs(w.enemies) do if e.king and e.dir == id then R.eat(w, e) end end
    check("왕을 잡으면 그 동물 영수 조각 10개", w.shards4[6] - souls, 10)
    R.snapshot(w); local back = R.start(Save.decode(Save.encode(w, 1)), rng(3)); local king; for _, e in ipairs(back.enemies) do if e.king and e.dir == id then king = e end end
    check("굴에서 저장해도 그 굴에서 이어지고, 왕은 20분 뒤", back.island == id and king.dead > 19 * 60 and king.dead <= 20 * 60, true)
    back.x, back.y = 5, 5; local fixed = R.start(Save.decode(Save.encode(back, 1)), rng(3)); check("벽 속이면 문 앞으로", M.walk(id, fixed.x, fixed.y), true)
    check("굴에서는 포탈 이동 없음", R.travel(back, id) or R.travel(back, 6), false)
  end
  local boxes, still = 0, true
  for _, e in ipairs(g.enemies) do if e.kind == "box" then boxes = boxes + 1; if M.onRoad(e.dir, e.hx, e.hy) then still = false end end end
  check("아이템 상자: 섬마다 6 + 마을 5, 길 위에는 없음", boxes .. "/" .. tostring(still), (5 * R.BOX_PER_ISLE + R.BOX_TOWN) .. "/true")
  local bg = R.new(0, rng(42)); local stones = 0
  for _, e in ipairs(bg.enemies) do if e.kind == "box" then
    bg.island, bg.x, bg.y = e.dir, e.x + 60, e.y; local x, y = e.x, e.y
    for _ = 1, 60 do R.step(bg, 1 / 60, 0, 0) end
    if e.x ~= x or e.y ~= y then still = false end
  end end
  check("상자는 움직이지 않음", still, true)
  local sg = R.new(0, rng(43)); sg.stones = 0
  sg.draw = function() return 0 end                 -- 확률 뽑기가 늘 맞게
  for _, e in ipairs(sg.enemies) do if e.kind == "box" then R.eat(sg, e); check("상자를 부수면 승급석(확률)·다시 나오기 3분", sg.stones .. "/" .. e.dead, "1/" .. R.BOX_RESPAWN); break end end
  -- 오행 흡수: 표시된 만큼, 맡은 능력만 오른다
  local w = R.new(0, rng(11))                             -- 쥐(수): 수는 대장 공격도 올린다(자기 오행)
  local names, right = { "hp", "atk", "regenFlat", "def", "spell" }, true
  local step = {}
  for i = 1, 5 do
    local before = {}
    for k, name in ipairs(names) do before[k] = w.stats[name] end
    w.absorb[i] = w.absorb[i] + 10; R.refresh(w)
    for k, name in ipairs(names) do if (w.stats[name] > before[k]) ~= (k == i or i == 5 and k == 2) then right = false end end
    step[i] = math.floor((w.stats[names[i]] - before[i]) * 100 + .5); if i < 5 then w.absorb[i] = 0; R.refresh(w) end
  end
  check("오행마다 맡은 능력", right, true)
  check("흡수 10: 체력+5·대장 공격+1·초당 회복+.1·방어+.5(명식 금 글자 둘 ×1.12)·부하 공격+1", table.concat(step, ","), "500,100,10,56,100")
  -- 골고루(2026-12-31 사용자 결정): 자기 오행 동물이 세지고, 가장 낮은 오행이 조화가 되고, 넘친 만큼은 잠긴다
  do
    local h = R.new(3, rng(11)); local function set(...) h.absorb = { ... }; R.refresh(h); return h.stats end
    local base, one = set(0, 0, 0, 0, 0).atk, nil
    one = set(20, 0, 0, 0, 0).atk; check("목을 먹으면 목 동물 공격 +.2씩", math.floor((one - base) * 100 + .5), 400)
    check("다른 오행은 목 동물 공격에 안 붙음", math.abs(set(0, 0, 20, 0, 0).atk - base) < 1e-9, true)
    local st = set(1000, 1000, 1000, 1000, 1000); local even, ehp = st.atk, st.hp
    st = set(4600, 100, 100, 100, 100); check("몰아 먹으면 훨씬 약함(공격·체력)", st.atk < even * .35 and st.hp < ehp * .45, true)
    check("넘친 만큼 잠김: 한도 = 가장 낮은 것 × 1.5 + 30", st.eat.cap .. "," .. st.eat[1] .. "," .. h.absorb[1], "180,180,4600")
    st = set(500, 400, 90, 400, 400); check("모자란 오행을 알려 줌", st.eat.low .. "," .. st.eat.min, "3,90")
    check("모자란 것을 채우면 풀림", set(500, 400, 400, 400, 400).atk > set(500, 400, 90, 400, 400).atk * 2, true)
    check("방어는 0이 되지 않음", R.armor(100, 1e6) > 0 and R.armor(100, 100) == 50, true)
    local ring = true; for e = 0, 4 do local prey = ({ 2, 3, 4, 0, 1 })[e + 1]; if not R.beats(e, prey) then ring = false end end
    check("물고 물림: 목→토→수→화→금→목", ring, true)
  end
  check("흡수량", R.absorbAmount(1, "wild") .. "," .. R.absorbAmount(2, "elite") .. "," .. R.absorbAmount(6, "boss"), "1,10,150"); check("요괴 흡수량", R.absorbAmount(2, "lone"), 6)
  check("길 한가운데는 안전", road, true); check("바다에 놓인 상대 없음", sea, false)

  -- 호리병: 가득 차면 돌아가지 않아도 담긴다
  local e = g.enemies[1]
  g.island, g.x, g.y, g.level = e.dir, e.x - 60, e.y, 20
  R.refresh(g); g.hp, g.pouch = g.stats.hp, g.stats.pouch - 1
  for _ = 1, 120 do R.step(g, 1 / 60, 0, 0); if g.gold > 0 then break end end
  check("가득 차면 담김", g.gold >= g.stats.pouch, true)
  check("먹은 만큼 흡수", g.absorb[e.element + 1] >= e.gain, true)
  check("능력치를 주는 몬스터는 속성 공격력은 안 줌", g.power[R.winner(e.element) + 1], 0)
  do                                               -- 몬스터 하나는 둘 중 하나만, 섬마다 반반
    local u = R.new(0, rng(7)); local n, both, bossOk = {}, false, true
    for i = 1, 5 do n[i] = 0 end
    for _, o in ipairs(u.enemies) do
      if o.kind == "boss" then bossOk = bossOk and o.gift == "stat" elseif n[o.dir] then n[o.dir] = n[o.dir] + (o.gift == "power" and 1 or -1) end
    end
    for i = 1, 5 do if math.abs(n[i]) > 3 then both = true; print("치우침", i, n[i]) end end
    check("능력치·공격력 몬스터가 섬마다 반반, 신수는 능력치", tostring(both) .. tostring(bossOk), "falsetrue")
    for _, o in ipairs(u.enemies) do if o.kind == "box" and o.gift == "power" then
      R.eat(u, o); check("공격력을 주는 것은 공격력만", u.power[R.winner(o.element) + 1] .. "/" .. u.absorb[o.element + 1], o.gain .. "/0"); break
    end end
  end
  do
    local wins = {}; for k = 0, 4 do wins[k + 1] = R.winner(k); if not R.beats(R.winner(k), k) then wins[k + 1] = "틀림" end end
    check("이기는 오행: 목←금 화←수 토←목 금←화 수←토", table.concat(wins, ","), "3,4,0,1,2")
    local u = R.new(0, rng(3)); local before = u.stats.element[5]; u.power[5] = 500; R.refresh(u); check("속성 공격력 50마다 +1%", math.floor((u.stats.element[5] / before - 1) * 1000 + .5), 100)
    local b = R.start(Save.decode(Save.encode(u, 1)), rng(3)); check("속성 공격력 저장", b.power[5], 500)
    u.absorb[2], u.power[5], u.powerV = 700, 0, 0; b = R.start(Save.decode(Save.encode(u, 1)), rng(3)); check("옛 저장: 먹은 화만큼 수 공격력", b.power[5] .. "/" .. b.power[2], "700/0")
  end
  check("돈으로 올리는 기둥 없음", R.raise, nil); check("복 부족", R.reroll(g, 1), false)
  do                                                -- 부적은 없앴다(2027-01-01 사용자 결정): 옛 저장에 남아 있어도 그냥 버린다
    local u = R.start(Save.decode(Save.encode(R.new(3, rng(5)), 1) .. "charms=3,1,0,0,0\nequip=1,1,0,0,0\n"), rng(3))
    check("옛 저장의 부적은 버림", tostring(u.charms) .. tostring(u.equip), "nilnil")
    -- 고른 생일은 이 기기 저장에만 남는다
    u = R.new(R.birth(S.pillars(2000, 1, 1, 6), { 2000, 1, 1, 6 }), rng(5)); u = R.start(Save.decode(Save.encode(u, 1)), rng(3))
    check("생일 저장", table.concat(u.birth, "-"), "2000-1-1-6"); check("생일을 모르는 옛 저장", R.start(Save.decode((Save.encode(u, 1):gsub("birth=[^\n]*\n", ""))), rng(3)).birth[1], 0)
    do                                               -- 대운: 방향·시작 나이·기둥, 절기까지 날수는 월주가 바뀌는 날과 맞대 본다
      local p = S.pillars(1994, 6, 15, 4)           -- 甲戌년 庚午월: 남자는 순행 → 辛未부터
      local a, b = S.luck(p, 1994, 6, 15, 4, 1), S.luck(p, 1994, 6, 15, 4, 2)
      check("대운: 양의 해 남자는 앞으로, 여자는 뒤로", tostring(a.forward) .. tostring(b.forward), "truefalse")
      check("대운 기둥: 월주 다음·이전부터", a.cards[1] .. "/" .. a.cards[8] .. "/" .. b.cards[1], (p[2] + 1) % 60 .. "/" .. (p[2] + 8) % 60 .. "/" .. (p[2] - 1) % 60)
      check("대운수: 소서까지 22일 → 7살", a.start, 7)
      local off = 0
      for n = 0, 299 do
        local y, m, d, sex = 1931 + n * 7 % 90, n * 5 % 12 + 1, n * 11 % 28 + 1, n % 2 + 1
        local q = S.pillars(y, m, d, -1)
        local l = S.luck(q, y, m, d, -1, sex)
        local way, k = l.forward and 1 or -1, 0
        while k < 40 do                              -- 하루씩 걸어 월주가 바뀌는 날
          if math.floor((S.sunLongitude(y, m, d + way * k, -1) - 315) % 360 / 30) ~= math.floor((S.sunLongitude(y, m, d, -1) - 315) % 360 / 30) then break end
          k = k + 1
        end
        if l.days > k + .05 or l.days < k - 1.05 or l.start < 1 or l.start > 11 or l.forward ~= ((q[1] % 2 == 0) == (sex == 1)) then off = off + 1 end
      end
      check("대운: 절기까지 날수가 맞음(300명)", off, 0)
      local g2 = R.new(R.birth(p, { 1994, 6, 15, 4 }, 2), rng(3))
      check("저장: 성별", Save.decode(Save.encode(g2, 1)).sex, 2); check("옛 저장: 성별 모름", Save.decode("version=5\nanimal=1\nlevel=3\n").sex, 0)
    end
    check("사주로 생일 찾기", table.concat(S.findDate(S.pillars(1994, 6, 15, 4)) or {}, "-"), "1994-6-15")
    -- 십이지 창 "전체": 센 차례, 없는 것은 맨 뒤
    u.alv2[6], u.alv4[1], u.alv[9], u.hlv[3] = 12, 3, 40, 5; R.refresh(u)
    local list, own = R.roster(u); local okOrder = true
    local four = ""; for i = 1, 4 do four = four .. R.nameOf(list[i].a) end; check("청룡·주작·백호·현무는 늘 맨 앞", four, "청룡주작백호현무")
    for i = 6, #list do if list[i].own and not list[i - 1].own or list[i].own and list[i].power > list[i - 1].power then okOrder = false end end
    check("전체 목록: 56장, 센 차례, 없는 동물은 맨 뒤", #list .. "/" .. own .. "/" .. tostring(okOrder), "56/5/true")
    local wood = R.roster(u, 1); local only = true; for i = 1, #wood do if R.element(wood[i].a) ~= 0 then only = false end end
    check("오행 갈래: 목 동물 둘 × 등급 넷 + 목 신수 둘", #wood .. tostring(only), "10true")
  end
  -- 몬스터: 웬만하면 혼자(무리는 가끔), 그림 번호는 고리 몫 3종 안, 그림 파일이 모두 있다
  do
    local solo, inPack, okLook, files = 0, 0, true, true
    for _, e in ipairs(g.enemies) do
      if e.kind == "wild" then if e.pack then inPack = inPack + 1 else solo = solo + 1 end end
      if e.monster and not e.den then
        okLook = okLook and e.monster >= (e.ring - 1) * 3 and e.monster <= (e.ring - 1) * 3 + 2
        local size = e.kind == "lone" and "large" or "small"
        files = files and love.filesystem.getInfo(("assets/art/monsters/%s/%s-%02d.png"):format(size, G.animalIds[e.animal + 1], e.monster + 1)) ~= nil
      end
    end
    check("혼자 있는 몬스터가 대부분", solo > inPack * 3, true)
    check("무리도 가끔 있음", inPack > 0, true)
    check("몬스터 그림 번호는 고리 몫", okLook, true); check("몬스터 그림 파일 있음", files, true)
  end
  -- 명식판 리롤: 열 때마다 무료 2회, 그다음 다이아 1. 음양 전환은 비용 없음. 기둥은 천간 오행·지지 둘 다 바뀌고, 행은 그 행만 같은 음양 다른 글자로
  do
    g.gold = g.gold + 1000; g.luck = 1; R.openBoard(g)                    -- 열면 새 명식이 나오므로 연 뒤의 명식과 비교
    local h = { g.hand[1], g.hand[2], g.hand[3], g.hand[4] }
    check("무료 리롤 비용 0", R.rollCost(g), 0)
    check("기둥 리롤", R.reroll(g, 2), true)
    check("기둥: 다른 오행·다른 동물", G.stemElement(g.hand[2]) ~= G.stemElement(h[2]) and g.hand[2] % 12 ~= h[2] % 12, true)
    check("기둥: 다른 기둥 그대로", g.hand[1] == h[1] and g.hand[3] == h[3] and g.hand[4] == h[4], true)
    h = { g.hand[1], g.hand[2], g.hand[3], g.hand[4] }
    check("행 리롤", R.rerollRow(g, 0), true)
    local ok = true
    for i = 1, 4 do ok = ok and g.hand[i] % 12 == h[i] % 12 and g.hand[i] % 10 ~= h[i] % 10 and g.hand[i] % 2 == h[i] % 2 end
    check("천간 행: 지지 그대로·천간 바뀜", ok, true)
    check("무료 다 씀 → 다이아 1", R.rollCost(g), 1)
    h = { g.hand[1], g.hand[2], g.hand[3], g.hand[4] }
    check("전체 리롤(다이아)", R.rerollAll(g), true); check("다이아 냄", g.luck, 0)
    ok = true
    for i = 1, 4 do ok = ok and g.hand[i] % 12 ~= h[i] % 12 end
    check("전체: 네 동물 모두 바뀜", ok, true)
    check("다이아 없으면 못 함", R.rerollRow(g, 1), false)
    local many = true
    for _ = 1, 30 do many = many and R.flip(g, 1) end
    check("음양 전환은 다이아 없이 몇 번이든", many and g.luck == 0, true)
    R.openBoard(g); check("다시 열면 무료 2", R.rerollRow(g, 1) and R.rerollRow(g, 1) and R.rollCost(g), 1)
    -- 확정: 열 때 명식을 남기고, 확정 없이 닫으면 되돌린다
    local before = table.concat(g.hand, ","); R.openBoard(g); R.rerollAll(g)   -- 남기는 것은 열기 전 명식
    check("열린 채 저장하면 확정 전 명식", table.concat(Save.decode(Save.encode(g, 1)).hand, ","), before)
    check("확정 없이 닫으면 되돌림", R.closeBoard(g) and table.concat(g.hand, ","), before)
    g.luck = 5; R.openBoard(g); R.rerollAll(g); local after = table.concat(g.hand, ","); R.confirmBoard(g)
    check("확정하면 새 명식", R.closeBoard(g) == false and table.concat(g.hand, ","), after)
    local all = true
    for c = 0, 59 do for row = 0, 1 do for _ = 1, 6 do local n = R.changeCell(c, row, function(k) return math.random(0, k - 1) end); all = all and n ~= c and (row == 0 and n % 12 == c % 12 or row == 1 and n % 10 == c % 10) end end end
    check("칸 바꾸기는 늘 올바른 60갑자", all, true)
    -- 음양이 섞인 기둥(양 천간 + 음 지지 등)은 어떤 리롤·전환으로도 나오지 않는다
    local same, seen = true, {}
    g.luck = 100000
    for n = 1, 3000 do
      R.openBoard(g)
      local k, i = n % 5, n % 4 + 1
      if k == 0 then R.reroll(g, i) elseif k == 1 then R.rerollRow(g, n % 2) elseif k == 2 then R.rerollAll(g)
      elseif k == 3 then R.rerollCell(g, i, n % 2) else R.flip(g, i) end
      for p = 1, 4 do
        local c = g.hand[p]
        same = same and c >= 0 and c < 60 and (c % 10) % 2 == (c % 12) % 2
        seen[c] = true
      end
    end
    local kinds = 0
    for _ in pairs(seen) do kinds = kinds + 1 end
    check("음양이 섞인 기둥은 나오지 않음", same, true); check("60갑자 모두 나올 수 있음", kinds, 60)
    R.closeBoard(g)
  end
  local refund = R.start(Save.decode("version=2\nanimal=1\ngold=10\npillars=2,0,0,1\n"), rng(4))
  check("옛 기둥 돌려받기", refund.gold, 10 + 25 + 40 + 25); check("옛 기둥 0", table.concat(refund.pillars, ","), "0,0,0,0")

  -- 저절로 낫기: 싸우는 중에도 조금씩, 3초 동안 안 맞으면 더 빨리
  local en, ne = g.enemies, g.near; g.enemies, g.near = {}, {}   -- 둘레 몬스터에게 맞지 않게 잠시 비운다
  g.x, g.y = M.world(g.island, 1000 * M.S, 300 * M.S); g.scan, g.hp, g.calm = 0, 1, 0
  R.step(g, .5, 0, 0); local slow = g.hp - 1
  g.hp, g.calm = 1, 5; R.step(g, .5, 0, 0)
  check("싸우는 중 회복", slow > 0, true); check("쉴 때 2배", math.floor((g.hp - 1) / slow + .5), 2)
  g.enemies, g.near = en, ne

  -- 다섯 섬에는 회복할 곳이 없고(섬 마을은 포탈 자리만), 쓰러지면 가운데 마을에서 깨어난다. 쏟은 정기는 되찾는다
  local heal = true
  for i = 1, 5 do for k = 1, #M.safe[i] do if M.safe[i][k].heal then heal = false end end end
  check("다섯 섬에는 회복 자리 없음", heal and #M.safe[2] == 1, true)
  g.island, g.x, g.y, g.hp, g.calm = 2, 0, 0, 1, 0; g.scan = 0; R.step(g, 1, 0, 0)
  check("섬 포탈 자리에서는 빨리 안 낫는다", g.hp < 1 + g.stats.hp * .05, true)
  check("포탈 문지기: 잡아야 그 섬 포탈만 켜지고 다시 안 나옴·저장", (function()      -- 2027-01-02 사용자 결정
    local p = R.new(0, rng(5))
    local foes, last, up = {}, 0, true
    for _, e in ipairs(p.enemies) do if e.gate then foes[e.gate] = e end end
    for _, i in ipairs(R.GATE_ORDER) do local e = foes[i]; if not e or e.maxHp <= last or not M.walk(M.TOWN, e.hx, e.hy) then up = false else last = e.maxHp end end
    local s = M.gates[M.TOWN][3]
    p.x, p.y, p.events = s.x, s.y, {}
    R.step(p, 1 / 60, 0, 0); R.step(p, 1 / 60, 0, 0)
    local shut = 0; for _, e in ipairs(p.events) do if e.kind == "gateShut" and e.a == 3 then shut = shut + 1 end end
    R.eat(p, foes[3])
    local said = false; for _, e in ipairs(p.events) do if e.kind == "gateOpen" and e.a == 3 then said = true end end
    local list = table.concat(p.opened)
    p = R.start(Save.decode(Save.encode(p, 1)), rng(5))
    local left = 0; for _, e in ipairs(p.enemies) do if e.gate then left = left + 1; if e.gate == 3 then left = 99 end end end
    local old = Save.decode((Save.encode(p, 1):gsub("opened=[^\n]*\n", "")))      -- 옛 저장에는 이 줄이 없다: 모두 꺼진 채로 시작
    return tostring(up) .. "/" .. shut .. "/" .. tostring(said) .. "/" .. list .. "/" .. table.concat(p.opened) .. "/" .. left .. "/" .. table.concat(old.opened)
  end)(), "true/1/true/00100/00100/4/00000")
  local b = g.bosses[2]
  g.x, g.y, g.pouch, g.hp, g.scan, g.level = b.x, b.y, 3, .1, 0, 1
  for _ = 1, 600 do R.step(g, 1 / 60, 0, 0); if g.down > 0 then break end end
  check("쏟음", g.spill, 3); check("호리병 0", g.pouch, 0)
  for _ = 1, 120 do R.step(g, 1 / 60, 0, 0) end
  local plaza = M.safeAt(g.island, g.x, g.y)
  check("가운데 마을에서 깨어남", g.island == M.TOWN and plaza ~= nil and plaza.heal, true)
  g.island, g.spillAt = 2, 2
  local gold = g.gold
  g.spillX, g.spillY = g.x, g.y; R.step(g, 1 / 60, 0, 0)
  check("되찾음", g.gold - gold, 3)
  -- 가운데 마을: 오행 다섯 몬스터가 하나씩, 아주 약하다. 상점·NPC는 곁에서만
  local town, els = 0, {}
  for _, e in ipairs(g.enemies) do if e.town and e.kind ~= "box" and not e.gate then town = town + 1; els[e.element + 1] = true end end
  local want = 0; for _, b in ipairs(R.TOWN_BANDS) do want = want + b[2] end
  for _, e in ipairs(g.enemies) do if e.town and e.kind == "wild" and ((e.hx - M.HX) ^ 2 + e.hy * e.hy) ^ .5 < 1100 and e.maxHp > R.enemyStats(1, "wild", 1) * .5 then town = -99 end end
  check("가운데 마을 몬스터 수·오행 골고루·광장 가까이는 약함", town == want and els[1] and els[2] and els[3] and els[4] and els[5], true)
  -- 2027-01-02: 결투장 오른쪽 위 ↔ 동쪽 들머리 샛길, 넓어진 광장
  check("샛길로 들머리 → 결투장까지 걸어감", (function()
    local p = M.TOWN_SIDES[1]
    local x, y, way = p[1], p[2], {}
    for k = 3, #p - 1, 2 do way[#way + 1] = { p[k], p[k + 1] } end
    for _, to in ipairs(way) do
      for _ = 1, 200 do local dx, dy = to[1] - x, to[2] - y; local d = (dx * dx + dy * dy) ^ .5; if d < 12 then break end; x, y = R.move(M.TOWN, x, y, dx / d * 10, dy / d * 10) end
    end
    return math.abs(x - p[#p - 1]) < 20 and math.abs(y - p[#p]) < 20 and M.nearArena(x, y, 0) and M.onRoad(M.TOWN, 800, 1248)
  end)(), true)
  check("광장 북쪽은 위로 난 길 하나만 트임", (function()      -- 2027-01-02: 주막 오른쪽으로 올라가는 길을 텄다. 주막 뒤·왼쪽은 그대로 막혀 있다
    local a, b
    for x = M.HX - 700, M.HX + 1000, 20 do
      local open = true
      for y = -860, -640, 10 do if not M.walk(M.TOWN, x, y) then open = false end end
      if open then if b and x - b > 20 then return "둘로 갈라짐" end; a, b = a or x, x end
    end
    return tostring(a and a > M.INN.x + M.INN.w - 30 and b < M.HX + 900) .. "/" .. tostring(M.onRoad(M.TOWN, -96, -736))
  end)(), "true/true")
  check("마을에서 바깥길로 걸어 나감(왼쪽·위)", (function()
    local out = ""
    for _, n in ipairs({ 3, 4 }) do
      local p = M.paths[M.TOWN][n + 1]
      local x, y = M.homeAt(M.TOWN)
      for k = 1, #p - 1, 2 do
        for _ = 1, 200 do local dx, dy = p[k] - x, p[k + 1] - y; local d = (dx * dx + dy * dy) ^ .5; if d < 12 then break end; x, y = R.move(M.TOWN, x, y, dx / d * 10, dy / d * 10) end
      end
      local near = 1e9
      for t = 0, 1, .002 do local rx, ry = M.routeAt(t); near = math.min(near, ((rx - x) ^ 2 + (ry - y) ^ 2) ^ .5) end
      out = out .. (near < 110 and "도착" or "막힘" .. math.floor(near)) .. " "
    end
    return out
  end)(), "도착 도착 ")
  check("마을 터 한가운데에는 울타리 조각이 없음", (function()      -- 2027-01-02: 주막 앞마당에 담이 하나 끼어든 적이 있다
    if not M.townWall then M.buildWalls() end
    for k = 1, #M.townWall, 2 do if M.inRoom(M.townWall[k], M.townWall[k + 1], -10) then return M.townWall[k] .. "," .. M.townWall[k + 1] end end
    return "없음"
  end)(), "없음")
  check("길은 칸에 맞춰 계단으로 오르내림(섬 여섯 모두)", (function()      -- 2027-01-02 사용자 결정: 비스듬한 길·손으로 그린 듯한 길은 없다. 꺾이는 점은 모두 칸 위, 한두 칸 오르고 두 칸 넘게 곧게
    local bad, steps = "", 0
    for i = 1, 6 do
      for n, p in ipairs(M.paths[i]) do
        local base, turns = p.half == M.PATH and 32 or 0, {}
        for k = 3, #p - 1, 2 do
          local dx, dy = math.abs(p[k] - p[k - 2]), math.abs(p[k + 1] - p[k - 1])
          if math.min(dx, dy) > .01 or dx + dy > 125 then if not (i < 6 and n > 7) then bad = bad .. i .. ":" .. n .. " " end end
          local way = dx > dy and "h" or "v"
          if #turns == 0 or turns[#turns][1] ~= way then turns[#turns + 1] = { way, 0, p[k - 2], p[k - 1] } end
          turns[#turns][2] = turns[#turns][2] + dx + dy
        end
        for k = 1, #turns do
          if n <= 7 and ((turns[k][3] - base) % 64 > .01 or (turns[k][4] - base) % 64 > .01) then bad = bad .. i .. ":" .. n .. "칸 " end
          if k > 1 and k < #turns and turns[k][2] <= 128 then steps = steps + 1 end
        end
      end
    end
    return bad .. (steps > 100 and "계단" or "평평 " .. steps)
  end)(), "계단")
  check("막힌 자리에 선 옛 저장은 광장으로", (function() local o = R.new(0, rng(3)); o.island, o.x, o.y = M.TOWN, M.INN.x, -500; o = R.start(Save.decode(Save.encode(o, 1)), rng(3)); return o.x .. "/" .. o.y end)(), M.HX .. "/90")
  local tg = R.new(0, rng(8)); tg.gold = 1e12; R.refresh(tg)
  check("새 게임은 가운데 마을 광장에서", tg.island == M.TOWN and M.safeAt(M.TOWN, tg.x, tg.y).heal, true)
  tg.island = 1; check("마을 밖에선 못 삼", R.buy(tg, "incense"), false); tg.island = M.TOWN
  check("마을 안에선 어디서나 삼(상점 단추로 연 창)", R.buy(tg, "incense") and tg.incense == 1, true)
  tg.questHave = 999
  check("의뢰는 NPC 곁에서 받음", R.claimQuest(tg), nil)
  tg.island = 1; check("마을 밖에선 의뢰 창 보고 안 됨", R.claimQuest(tg, true), nil); tg.island = M.TOWN
  tg.x, tg.y = M.NPC.x, M.NPC.y
  check("NPC에게 보고 → 주문서", R.claimQuest(tg) == 1 and tg.scrolls == 1 and tg.quest == 2, true)
  check("대장간 앞에 서도 창이 저절로 안 열림", (function()
    local s = R.new(0, rng(4)); s.events = {}; s.x, s.y = M.SMITH.x, M.SMITH.y; R.step(s, 1 / 60, 0, 0); R.step(s, 1 / 60, 0, 0)
    local n = 0; for _, e in ipairs(s.events) do if e.kind == "shop" then n = n + 1 end end
    return n
  end)(), 0)
  tg.gearGrade[2], tg.gearLv[2], tg.scrolls = 1, 0, 1
  local crit = tg.stats.critDamage
  check("장신구 강화: 주문서 쓰고 능력치 오름", R.upgradeGear(tg, 2) == "ok" and tg.scrolls == 0 and tg.gearLv[2] == 1 and tg.stats.critDamage > crit, true)
  check("주문서 없으면 강화 못 함", R.upgradeGear(tg, 2), nil)
  check("장신구 있어야 실패 한도 삼", R.buy(tg, "extra", 3), false)
  check("실패 한도 +1 삼", R.buy(tg, "extra", 2) and R.Gear.failMax(tg, 2) == R.Gear.FAIL_MAX[1] + 1, true)
  check("가운데 마을 포탈 → 섬, 섬 포탈 → 마을", (function()
    local p = R.new(0, rng(2)); p.x, p.y = M.safe[M.TOWN][1].padX, M.safe[M.TOWN][1].padY
    if not R.travel(p, 3) or p.island ~= 3 then return false end
    p.x, p.y = M.safe[3][1].padX, M.safe[3][1].padY
    return R.travel(p, M.TOWN) and p.island == M.TOWN
  end)(), true)

  -- 잡은 뒤 다시 나오기: 보통 2분(멀수록 길게), 우두머리 20분, 신수 30분. 우두머리·신수 시간은 저장된다
  check("다시 나오기", R.respawn({ kind = "wild", ring = 1 }) .. "," .. R.respawn({ kind = "wild", ring = 6 }) .. "," .. R.respawn({ kind = "lone" }) .. "," .. R.respawn({ kind = "elite" }) .. "," .. R.respawn({ kind = "boss" }), "120,220,300,1200,1800")
  local wt = R.new(0, rng(6))
  wt.timed[3].dead, wt.bosses[2].dead = 500, 1700; R.snapshot(wt)
  local wb = R.start(Save.decode(Save.encode(wt, 1)), rng(6))
  check("저장 우두머리 시간", wb.timed[3].dead, 500); check("저장 신수 시간", wb.bosses[2].dead, 1700)
  R.elapse(wb, 600); check("자리 비운 만큼 줄어듦", wb.bosses[2].dead, 1100)
  -- 다섯 신수를 모두 먹으면 다음 운

  local n = R.new(0, rng(3))
  n.level = 125; R.refresh(n)                                -- 쥐(수) 혼자라 토 신수는 10분의 1만 들어간다
  for i = 1, 5 do
    n.island = i
    n.x, n.y, n.scan, n.hp = n.bosses[i].x - 80, n.bosses[i].y, 0, n.stats.hp
    for _ = 1, 600 do R.step(n, 1 / 60, 0, 0); if n.beaten[i] == 1 or n.era > 1 then break end end
  end
  check("다음 운", n.era, 2); check("대운 카드", #n.choices, 3)
  R.chooseFortune(n, 1); R.step(n, 1 / 60, 0, 0)
  check("새 들판에서 이어짐(가운데 마을)", n.pending == 0 and n.island == M.TOWN and math.abs(n.x - M.HX) < 5 and n.bosses[1].dead == 0, true)

  -- 장신구·주문서 강화·의뢰(2026-12-30)
  local Gear = R.Gear
  local q = R.new(0, rng(42))
  check("장신구 빈 칸 7", #q.gearGrade, 7); check("빈 칸이면 기본 치명 15%·피해 2배", math.floor(q.stats.crit * 100 + .5) .. "/" .. q.stats.critDamage, "15/2")
  check("일반 상대는 장신구 안 떨굼", select(1, Gear.roll(q, "wild")), nil)
  Gear.take(q, 1, 3); R.refresh(q)
  check("매직 가락지 → 치명 +5%", math.floor(q.stats.crit * 100 + .5), 20)
  check("약한 것은 주문서로 나눔", Gear.take(q, 1, 1) == false and q.scrolls == 1, true)
  check("센 것은 바꿔 끼고 옛것은 주문서", Gear.take(q, 1, 5) and q.gearGrade[1] == 5 and q.scrolls == 2, true)
  check("강화 확률 100→90→…→10", Gear.rate(0) .. "/" .. Gear.rate(1) .. "/" .. Gear.rate(9) .. "/" .. Gear.rate(12), "1/0.9/0.1/0.1")
  check("행운 향 +10%", math.floor(Gear.rate(3, true) * 100 + .5), 80)
  q.scrolls = 100
  check("+0→+1은 반드시 성공", Gear.upgrade(q, 1), "ok")
  for _ = 1, 99 do Gear.upgrade(q, 1) end
  check("실패해도 안 부서지고 한도에서 멈춤", q.gearGrade[1] == 5 and (q.gearLv[1] == Gear.MAX_LV or q.gearFail[1] == Gear.failMax(q, 1)), true)
  check("한도면 더 못 함", Gear.canUpgrade(q, 1), q.gearLv[1] < Gear.MAX_LV and q.gearFail[1] < Gear.failMax(q, 1))
  q.gold = 1e12; R.refresh(q)
  check("금화로 실패 한도 +1", Gear.buy(q, "extra", 1) and q.gearExtra[1] == 1, true)
  check("금화로 행운 향", Gear.buy(q, "incense") and q.incense == 1, true)
  Gear.take(q, 3, 5); q.gearLv[3] = 10; R.refresh(q)
  check("꽃신은 이동속도(한계 60%), 회피 아님", math.abs(q.stats.speed / R.new(0, rng(1)).stats.speed - 1 - q.stats.move) < 1e-9 and q.stats.move > .5 and q.stats.move <= .6 and q.stats.evade == 0, true)
  Gear.take(q, 7, 5); q.gearLv[7] = 10; R.refresh(q)
  check("망토 회피 한계 60% 이하", Gear.SLOTS[7].name == "망토" and q.stats.evade <= .6 and q.stats.evade > 0, true)
  local qs = R.start(Save.decode(Save.encode(q, 1)), rng(1))
  check("장신구·주문서 저장", qs.gearGrade[1] .. "/" .. qs.gearLv[1] .. "/" .. qs.gearExtra[1] .. "/" .. qs.scrolls .. "/" .. qs.incense, q.gearGrade[1] .. "/" .. q.gearLv[1] .. "/1/" .. q.scrolls .. "/1")
  local old = Save.decode("version=5\nanimal=0\nlevel=3\n"); R.start(old, rng(1))
  check("옛 저장은 빈 장신구·첫 의뢰", old.gearGrade[6] == 0 and old.quest == 1 and old.scrolls == 0, true)
  local qq = R.new(0, rng(5)); local got = 0
  for _ = 1, 90 do if Gear.count(qq, "wild", 2) then got = got + 1 end end
  check("이야기 의뢰는 그 섬 상대만 셈", got .. "/" .. qq.questHave, "0/0")
  for _ = 1, 90 do if Gear.count(qq, "wild", 1) then got = got + 1 end end
  check("의뢰 다 채움 한 번, NPC 보고 전엔 주문서 없음", got .. "/" .. qq.scrolls .. "/" .. qq.questHave, "1/0/30")
  check("이야기 의뢰: 첫째 푸른 숲 동물, 스무째 깊은 못 신수, 다음은 곁가지", Gear.QUESTS[1].text .. "/" .. Gear.QUESTS[20].text .. "/" .. tostring(Gear.QUESTS[21].isle), "푸른 숲 동물 잡기/깊은 못 신수 잡기/nil")
  local qn = R.new(0, rng(6)); qn.questNo = 20; Gear.nextQuest(qn)
  check("이야기 다 끝나면 곁가지 의뢰를 돌아가며", qn.quest .. "/" .. (function() qn.questNo = 24; Gear.nextQuest(qn); return qn.quest end)(), "21/21")
  local drops, tries = 0, 20000
  local dg = R.new(0, rng(77))
  for _ = 1, tries do if Gear.roll(dg, "elite") then drops = drops + 1 end end
  check("우두머리 장신구 확률 약 0.5%", drops > tries * .003 and drops < tries * .008, true)

  do                                                                  -- 같은 사거리에 들어오면 상대가 살짝 먼저 친다
    local f = R.new(2, rng(5)); if f.pending > 0 then R.chooseFortune(f, 1) end; R.step(f, 1 / 60, 0, 0)
    local e
    for _, o in ipairs(f.enemies) do if o.kind == "wild" and o.dir ~= M.TOWN then e = o; break end end
    f.island = e.dir; f.x, f.y = e.x + R.REACH - 5, e.y; f.scan = 0; f.bite = 0
    local order = {}
    for _ = 1, 30 do
      clear(f); R.step(f, 1 / 60, 0, 0)
      for _, ev in ipairs(f.events) do if ev.kind == "swing" or ev.kind == "bite" then order[#order + 1] = ev.kind end end
    end
    check("사거리 안: 상대가 먼저(swing) 치고 내가 문다(bite)", (order[1] or "") .. "/" .. tostring(order[2] == "bite" or order[3] == "bite"), "swing/true")
    check("사거리는 몸 크기와 상관없이 같다", R.reach({ size = 90 }) == R.reach({ size = 250 }), true)
  end
  -- 자동 사냥꾼: 지금 힘에 맞는 가까운 상대를 찾아다닌다. 다치면 물러나 저절로 낫는다.
  -- 마을 몬스터는 고르지 않는다(마을은 돌담 순례길이라 곧장 걸어가면 막힌다)
  -- 가다가 쓰러지면 사람처럼 그 상대는 10분 동안 피한다(전에는 센 몬스터 뒤의 상자로 끝없이 되돌아가 죽어, 씨앗에 따라 성장이 멈췄다)
  local s = R.new(2, rng(tonumber(os.getenv("PALJA_SEED")) or 20261228))
  local dt, log, falls, back, bosses, avoid = 1 / 30, {}, 0, false, 0, {}
  local doorAt, caveBlock = M.doorAt, M.caveBlock     -- 모의 사람은 곧장만 걸으므로 동굴은 없는 셈 친다(굴에는 안 들어간다)
  M.doorAt, M.caveBlock = function() end, function() return false end
  for tick = 1, 60 * 60 * 30 do
    local tx, ty, at = s.x, s.y, s.island
    if s.hp < s.stats.hp * .35 then back = true elseif s.hp > s.stats.hp * .9 then back = false end
    if back then tx, ty, at = s.restX, s.restY, s.restAt   -- 회복은 가운데 마을에서만(섬에서는 포탈로 돌아간다)
    else
      if tick % 30 == 1 or not s.goal or s.goal.dead > 0 then
        local best, score
        for _, e in ipairs(s.enemies) do
          local rate = R.elementRate(G.branchElement(s.animal), e.element)      -- 사람처럼 강한 상대를 고르고 약한 상대는 피한다
          if e.dead <= 0 and e.dir ~= M.TOWN and not e.den and (avoid[e] or 0) < tick and s.stats.hp / e.atk > (e.kind == "wild" and 14 or 16) and e.maxHp / s.stats.atk / rate < (e.kind == "wild" and 8 or 45) then
            local way = e.dir == s.island and ((e.x - s.x) ^ 2 + (e.y - s.y) ^ 2) ^ .5 or (e.x ^ 2 + e.y ^ 2) ^ .5 + (s.x ^ 2 + s.y ^ 2) ^ .5 + 600
            local v = e.exp / (way / 280 + e.hp / s.stats.atk / rate * .3 + .5)
            if not score or v > score then best, score = e, v end
          end
        end
        s.goal = best
      end
      if s.goal then tx, ty, at = s.goal.x, s.goal.y, s.goal.dir end
    end
    if at ~= s.island then                      -- 다른 섬은 마을 포탈로 간다
      tx, ty = M.safe[s.island][1].padX, M.safe[s.island][1].padY
      if R.travel(s, at) then tx, ty = s.x, s.y end
    end
    local mx, my = tx - s.x, ty - s.y
    if mx * mx + my * my < (R.leadFar(s) and not back and s.goal and s.goal.dir == s.island and R.leadReach(s) - 20 or 50) ^ 2 then mx, my = 0, 0 end   -- 원거리는 사거리에서 멈춰 쏜다
    R.step(s, dt, mx, my)
    for _, ev in ipairs(s.events) do
      if ev.kind == "down" then
        falls = falls + 1
        if s.goal then avoid[s.goal], s.goal = tick + 18000, nil end
      end
      if ev.kind == "evolve" then log[#log + 1] = ("%s %d분"):format(R.TIER_NAMES[R.heroTier(s)], tick / 1800) end
      if ev.kind == "boss" then bosses = bosses + 1; log[#log + 1] = ("신수%d %d분"):format(bosses, tick / 1800) end
    end
    clear(s)
    if s.pending > 0 then R.chooseFortune(s, 1); s.goal = nil end
    if tick % 60 == 0 then
      if tick % 1800 == 0 then                   -- 1분마다: 돌리고, 강화하고, 빈 칸에 넣는다
        R.openBoard(s); R.rerollAll(s); R.rerollAll(s)   -- 명식판 무료 리롤 2번(+다이아)을 하고 확정해 조각
        while s.luck >= R.ROLL_COST and R.rerollAll(s) do end
        R.confirmBoard(s)
        for a = 0, 11 do for k = 1, 4 do R.obtain(s, a, k) end end
        for k = 2, R.teamOpen(s) do
          if s.team[k] < 0 then
            for a = 0, 11 do
              local used = false
              for j = 1, R.TEAM do if s.team[j] == a then used = true end end
              if R.grade(s, a) > 0 and s.team[k] < 0 and not used then R.place(s, k, a) end
            end
          end
        end
        for k = 1, R.teamOpen(s) do                -- 칸마다 지금 가장 센 등급으로(사람이 고르듯)
          local a, best, bt = s.team[k], 0, 0
          if a >= 0 then
            for t = 1, 4 do local lv = s[R.LV[t]][a + 1]; if lv > 0 and R.gradeMult(t, lv) > best then best, bt = R.gradeMult(t, lv), t end end
            if bt > 0 then R.place(s, k, a, bt) end
          end
        end
      end
    end
    if tick == 9000 or tick == 27000 or tick == 54000 or tick == 108000 then
      local pals = 0
      for k = 2, R.TEAM do if s.team[k] >= 0 then pals = pals + 1 end end
      log[#log + 1] = ("%d분 Lv%d 동료%d 내동물%s%d"):format(tick / 1800, s.level, pals, R.TIER_NAMES[R.heroTier(s)], R.slotLevel(s, 1))
    end
  end
  print("모의 흡수 목화토금수: " .. table.concat(s.absorb, " ") .. (" / 공격 %.0f 체력 %.0f 받는 피해 %.0f%% 보스 %.1f배 속도 %.2f배"):format(s.stats.atk, s.stats.hp, s.stats.guard * 100, s.stats.bossDamage, s.stats.haste))
  M.doorAt, M.caveBlock = doorAt, caveBlock
  print("모의 사냥: " .. table.concat(log, " / ") .. (" / 쓰러짐 %d번, %d번째 운"):format(falls, s.era))
  check("1시간 안에는 신수를 못 잡음(2026-12-30 신수·우두머리 훨씬 세게)", bosses, 0)
  -- 씨앗(PALJA_SEED) 1~9로 재면 18~21, 평균 20.3(2027-01-01 몬스터를 길 따라 세워 21.9로 올랐다가 오행 능력치를 절반으로 낮춘 뒤). 씨앗 0은 난수가 늘 0이라 쓰지 않는다
  -- 2027-01-01: 몬스터가 능력치와 공격력 가운데 하나만 주고 새끼 스킬이 없어져 조금 느려졌다(전에는 19부터)
  -- 2027-01-02: 몬스터 공격 간격을 늦춘 뒤 씨앗 여섯으로 재니 16~17(평균 16.8)로 늦추기 전(16~17, 평균 16.8)과 같다. 씨앗마다 한 레벨은 흔들려서 아래 끝을 16으로
  check("1시간에 16~25레벨(2~3시간에 30레벨, 2026-12-31 사용자 결정)", s.level >= 16 and s.level <= 25, true)
  check("체력 정상", s.hp == s.hp and s.hp <= s.stats.hp, true)

  -- 저장 왕복
  local b, time = Save.decode(Save.encode(s, 1234))
  check("저장 시각", time, 1234); check("저장 정기", b.gold, s.gold); check("저장 호리병", b.pouch, s.pouch); check("저장 위치", b.x, s.x)
  for _, k in ipairs({ "hand", "pillars", "beaten", "absorb", "natal", "eaten", "fortunes" }) do
    check("저장 " .. k, table.concat(b[k], ","), table.concat(s[k], ","))
  end
  local moved = Save.decode("version=2\nanimal=3\ngold=5\nspill=7\nx=9000\nisland=2\nrestX=7000\n")
  check("길쭉한 섬 저장 → 마을", moved.x == 0 and moved.restX == 0 and moved.island == 2, true); check("쏟은 정기 담음", moved.gold, 12)
  check("깨진 저장", Save.decode("abc"), nil)
  check("항목 빠진 저장", Save.decode("version=1\nanimal=3\n").hand[1], -1)
  local old = Save.decode("version=1\nanimal=3\ngold=5\npouch=7\nx=2000\nbeaten=1,0,1,0\n")
  check("옛 저장 신수", table.concat(old.beaten, ","), "1,0,0,1,0"); check("옛 저장 정기", old.gold, 12); check("옛 저장 자리", old.x, 0); check("옛 저장 섬", old.island, 1); check("옛 저장 사주 없음", old.born, 0)

  -- 퀘스트(2026-12-31)
  local T = R.Tasks
  local function near0(n) return 0 end
  local q = R.new(3, function(n) return math.random(0, n - 1) end)
  T.roll(q, 100, 14)
  for _, which in ipairs({ "day", "week" }) do
    local list, sum = T.group(q, which), 0
    for i = 1, #list do sum = sum + list[i].point end
    check(which .. " 점수 합 = 마지막 상자", sum, T.BOX_AT[#T.BOX_AT])
  end
  check("일일에 승급석 100%", T.DAILY[1].gift[1], "stones")
  check("덜 하면 못 받음", R.claimTask(q, "day", 1), false)
  local foe = { kind = "wild", gold = 0, exp = 0, element = 0, gain = 1, dir = 1, ring = 1, x = 0, y = 0 }
  for _ = 1, 100 do R.eat(q, foe) end
  check("잡은 수", q.dayN[1] .. "," .. q.weekN[1] .. "," .. q.total[1], "100,100,100")
  check("받기", R.claimTask(q, "day", 1), true); check("승급석 +1", q.stones, 1); check("두 번은 못 받음", R.claimTask(q, "day", 1), false)
  check("20점 상자", R.claimTask(q, "dayBox", 1), true); check("40점 상자는 아직", R.claimTask(q, "dayBox", 2), false)
  check("업적 1단계", R.claimTask(q, "ach", 2), true); check("업적 2단계는 아직", R.claimTask(q, "ach", 2), false)
  check("없는 번호", R.claimTask(q, "day", 99) or R.claimTask(q, "dayBox", 9) or R.claimTask(q, "ach", 99) or R.claimTask(q, "x", 1), false)
  T.roll(q, 101, 14)
  check("0시: 일일만 비움", q.dayN[1] + q.dayGot[1] + q.dayBox[1] .. "," .. q.weekN[1] .. "," .. q.total[1], "0,100,100")
  T.roll(q, 105, 15); check("월요일: 주간 비움", q.weekN[1], 0)
  q.gold = q.gold + R.DRAW_COST; R.openBoard(q); R.confirmBoard(q); check("명식 확정 셈", q.dayN[T.BOARD], 1)
  q.swift, q.rank2[4], q.dunUsed[1] = 2, 3, 1
  local back = Save.decode(Save.encode(q, 1))
  check("퀘스트 저장", back.swift .. "," .. back.rank2[4] .. "," .. back.dunUsed[1] .. "," .. back.total[1] .. "," .. back.achGot[2] .. "," .. back.taskDay, "2,3,1,100,1,105")
  local oldTask = Save.decode("version=5\nanimal=3\neaten=5,0,7\n"); R.start(oldTask, near0)
  check("옛 저장: 먹은 수를 업적에", oldTask.total[1], 12); check("옛 저장: 승급 0", oldTask.rank1[4], 0)

  -- 경험치 던전
  q.dunUsed[1] = 0; clear(q)
  q.island, q.x, q.y = 2, 500, 600
  local many, lv0, xp0 = #q.enemies, q.level, q.exp
  check("레벨 모자란 던전", R.enterDungeon(q, 4), false); check("입장", R.enterDungeon(q, 1), true); check("겹쳐 입장 못 함", R.enterDungeon(q, 1), false)
  R.step(q, 1 / 30, 0, 0)
  check("첫 떼", #q.enemies - many, T.DUN_WAVE)
  for _ = 1, 300 do R.step(q, 1 / 30, 1, 0) end
  local A = require("src.game.map").ARENA
  check("결투장 안", not q.dun or q.x <= A.x + A.w / 2, true)
  q.absorb[2], q.absorb[1] = 500, 50000; R.refresh(q); q.hp = q.stats.hp
  local got
  for tick = 1, 60 * 30 do
    local e = q.near[1]
    for i = 1, #q.near do if q.near[i].dun and q.near[i].dead <= 0 then e = q.near[i] end end
    q.hp = q.stats.hp                              -- 셈과 끝남만 본다(약한 시험 동물이 쓰러져 끝나지 않게)
    R.step(q, 1 / 30, e and (e.x - q.x) / 100 or 0, e and (e.y - q.y) / 100 or 0)
    for _, ev in ipairs(q.events) do if ev.kind == "dunEnd" then got = ev.a end end
    clear(q)
    if not q.dun then break end
  end
  check("던전 다 잡음", got, T.DUN_COUNT); check("들어온 자리로", q.island == 2 and math.abs(q.x - 500) < 20 and math.abs(q.y - 600) < 20, true); check("던전 괴물 치움", #q.enemies, many)
  check("경험치 오름", q.level > lv0 or q.exp > xp0, true)
  R.enterDungeon(q, 1); q.dun.over = true; q.pouch = 5; R.step(q, 1 / 30, 0, 0); check("쓰러져 나와도 호리병 그대로", q.dun == nil and q.pouch == 5 and q.down == 0, true)
  check("하루 두 번", R.enterDungeon(q, 1), false)
  -- 요일 던전: 그 요일 동물만, 그 동물 조각과 오행 능력치, 경험치 없음, 하루 두 번, 날이 바뀌면 다시
  do
    local monday = 4                                  -- 1970-01-05 = 월요일
    local want = { "음", "화", "수", "목", "금", "토", "양" }
    local bad, sum = 0, ""
    for d = 0, 6 do
      T.roll(q, monday + d, 1)
      local w = T.weekday(q.taskDay)
      local yy, el, count = d == 0 and 1 or d == 6 and 0, ({ [1] = 1, [2] = 4, [3] = 0, [4] = 3, [5] = 2 })[d], 0
      for a = 0, 11 do if yy and a % 2 == yy or el and G.branchElement(a) == el then count = count + 1 end end
      if w ~= d or #T.WEEK_ANIMALS[w] ~= count then bad = bad + 1 end
      for _, a in ipairs(T.WEEK_ANIMALS[w]) do if yy and a % 2 ~= yy or el and G.branchElement(a) ~= el then bad = bad + 1 end end
      sum = sum .. want[d + 1] .. count
    end
    check("요일마다 맞는 동물", sum .. bad, "음6화2수2목2금2토4양60")
    T.roll(q, monday + 1, 2); q.island, q.x, q.y, q.level, q.exp = 2, 500, 600, 20, 0; R.refresh(q)
    local function bag(k) local n = 0; for a = 1, 12 do n = n + q[k][a] end return n end
    local s1, s2, f1, xp = bag("shards"), bag("shards2"), q.absorb[2], 0
    check("요일 던전 입장", R.enterDungeon(q, T.WEEK_DUN), true)
    local only = true
    for _ = 1, 60 * 30 do
      for _, e in ipairs(q.enemies) do if e.dun and e.dead <= 0 then if G.branchElement(e.animal) ~= 1 then only = false end; R.eat(q, e) end end
      R.step(q, 1 / 30, 0, 0); clear(q)
      if not q.dun then break end
    end
    check("화요일엔 뱀·말만", only, true); check("한 마리에 새끼 조각 하나", bag("shards") - s1, T.DUN_COUNT); check("다 잡으면 성체 조각 덤(15레벨부터)", bag("shards2") - s2, 5)
    check("화 능력치 = 마리 × 고리 2 × 3배", q.absorb[2] - f1, T.DUN_COUNT * 2 * T.WEEK_GAIN); check("경험치는 없음", q.exp, xp)
    check("요일 던전 두 번째", R.enterDungeon(q, T.WEEK_DUN), true); R.leaveDungeon(q); check("하루 두 번까지", R.enterDungeon(q, T.WEEK_DUN), false)
    -- 바위 깨기: 가만히 있고, 모든 오행이 강하게, 깨면 보상과 다음 바위, 못 깨면 그대로
    local rises = true; for n = 2, 20 do if T.rockHp(n) <= T.rockHp(n - 1) then rises = false end end
    check("바위는 갈수록 단단", rises, true); check("처음엔 흙바위, 열두째는 다이아몬드", T.rockName(1) .. T.rockName(12) .. T.rockName(13), "흙바위다이아몬드다이아몬드 2")
    q.rockNo, q.scrolls = 1, 0; clear(q); q.hp = q.stats.hp
    check("바위 입장", R.enterRock(q), true); check("겹쳐 입장 못 함(바위)", R.enterRock(q), false)
    local r = q.enemies[#q.enemies]; r.maxHp, r.hp = 1e9, 1e9
    local rx, ry, hp, rel = r.x, r.y, q.hp, {}
    for _ = 1, 60 do R.step(q, 1 / 30, 0, 0); for _, ev in ipairs(q.events) do if ev.kind == "hit" and ev.c == r then rel[#rel + 1] = ev.rel end end; clear(q) end
    local all = #rel > 0; for _, v in ipairs(rel) do if v ~= 1 then all = false end end
    check("바위는 가만히, 때리지 않음", r.x == rx and r.y == ry and q.hp >= hp, true); check("모든 공격이 강함", all, true)
    for _ = 1, 31 * 30 do R.step(q, 1 / 30, 0, 0); clear(q) end
    check("시간이 다 되면 나옴, 바위는 그대로", tostring(q.dun == nil) .. q.rockNo .. q.scrolls, "true10")
    R.enterRock(q); q.enemies[#q.enemies].hp = 1
    for _ = 1, 4 * 30 do R.step(q, 1 / 30, 0, 0) end
    check("깨면 보상 + 다음 바위", tostring(q.dun == nil) .. q.rockNo .. q.scrolls, "true21"); clear(q)
    check("저장: 바위 번호", Save.decode(Save.encode(q, 1)).rockNo, 2); check("옛 저장: 첫 바위부터", Save.decode("version=5\nanimal=1\nlevel=3\n").rockNo, 1)
    T.roll(q, monday + 2, 2); check("다음 날 다시", T.dunOpen(q, T.WEEK_DUN), true)
  end

  -- 승급 · 축지부 · 음양
  q.alv2[4], q.shards2[4], q.stones, q.rank2[4] = 34, 60, 6, 0
  check("34레벨 승급 못 함", R.promote(q, 3, 2), false); q.alv2[4] = 35
  check("35레벨 승급", R.promote(q, 3, 2), true); check("드는 것", q.shards2[4] .. "," .. q.stones .. "," .. q.rank2[4], "45,5,1")
  q.shards2[4], q.stones = 1e6, 1e6
  R.place(q, 1, 3, 2); R.feedAnimals(q, 1e30)
  check("승급 셋 전엔 경험치가 가득 찬 채 레벨 막힘", q.alv2[4] .. "/" .. R.expRatio(q, 3, 2), "35/1"); R.promote(q, 3, 2); check("둘째 뒤도 막힘", q.alv2[4], 35); R.promote(q, 3, 2)
  check("셋째 승급을 하면 모아 둔 경험치로 바로 36레벨", q.alv2[4], 36); check("4번째는 45레벨부터", R.promote(q, 3, 2), false)
  local gates = {}
  for _ = 1, 50 do
    R.feedAnimals(q, 1e30)
    local r = q.rank2[4]; while R.promote(q, 3, 2) do end
    if q.rank2[4] == r then break end
    gates[#gates + 1] = (q.alv2[4] - (q.alv2[4] % 10 == 6 and 1 or 0)) .. ":" .. q.rank2[4]
  end
  check("관문 레벨:승급", table.concat(gates, " "), "45:6 55:9 65:12 75:15 85:18 95:21"); check("100레벨까지", q.alv2[4], 100)
  R.place(q, 1, 3, 2); q.rank2[4], q.alv2[4] = 0, 35; R.refresh(q); local a1 = q.stats.atk; q.rank2[4] = 1; R.refresh(q)
  check("승급 힘 +3%", math.abs(q.stats.atk / a1 - 1.03) < 1e-9, true)
  do                                                                 -- 동물 레벨 = 사냥 경험치(2027-01-03): 대장은 그대로, 부하는 반, 칸 밖은 없음. 48마리가 저마다 따로
    local u = R.new(0, rng(78)); u.level = 30; for t = 1, 4 do for a = 1, 12 do u[R.LV[t]][a] = 1 end end
    R.place(u, 1, 0, 4); R.place(u, 2, 0, 1); R.place(u, 3, 5, 3); clear(u)
    R.feedAnimals(u, 10); check("경험치: 대장 전부, 부하 반, 쉬는 동물은 없음", u.axp4[1] .. "/" .. u.axp[1] .. "/" .. u.axp3[6] .. "/" .. u.axp2[1], "10/5/5/0")
    local atk = u.stats.atk; R.feedAnimals(u, R.expNeed(1))
    local seen = {}; for _, ev in ipairs(u.events) do if ev.kind == "animalLevel" then seen[#seen + 1] = ev.a .. ":" .. ev.b end end
    check("대장만 먼저 레벨 업, 바로 세짐", table.concat(seen, " ") .. "/" .. tostring(u.stats.atk > atk), "1:2/true")
    check("플레이어 레벨과 따로(한도 없음)", u.level, 30); u.level = 1; R.feedAnimals(u, 1e6); check("플레이어 레벨을 넘을 수 있음", u.alv4[1] > 10 and u.level, 1)
    local s = R.start(Save.decode(Save.encode(u, 1)), rng(1)); check("저장: 동물 경험치", s.axp4[1] == u.axp4[1] and s.alv4[1], u.alv4[1])
    check("옛 저장: 경험치 0에서", Save.decode("version=5\nanimal=1\nlevel=3\n").axp4[12], 0)
  end

  -- 대장·부하(2026-12-31)
  do
    local u = R.new(0, rng(77)); u.level = 45; u.natal = { -1, -1, -1, -1 }
    for a = 1, 12 do u.alv[a] = 10 end
    for i = 1, 4 do u.hand[i] = -1 end
    R.refresh(u); local solo = u.stats.hp
    for i = 1, 5 do u.absorb[i] = 50 end
    for k = 2, 6 do R.place(u, k, k - 1) end
    check("부하 다섯의 한 대 = 대장 한 대(같은 레벨·오행 골고루)", math.abs(u.stats.palSum / u.stats.atk - 1) < 1e-9, true)
    check("부하 하나 = 대장의 20%", math.abs(u.stats.palAtk[2] / u.stats.atk - .2) < 1e-9, true)
    local a0, p0 = u.stats.atk, u.stats.palSum
    local p2, p6 = u.stats.palAtk[2], u.stats.palAtk[6]
    u.absorb[2] = 100; R.refresh(u); check("화는 대장과 화 부하(뱀)만", u.stats.atk > a0 and u.stats.palAtk[2] == p2 and u.stats.palAtk[6] > p6, true)
    a0 = u.stats.atk; u.absorb[5] = 100; R.refresh(u); check("수는 부하 모두와 수 대장(쥐)", u.stats.atk > a0 and u.stats.palAtk[2] > p2, true)
    -- 대장이 한 번 때리면 부하 다섯이 따라 때리고, 쿨타임마다 스킬
    u.alv2[12] = 10; R.place(u, 1, 11, 2)              -- 돼지 성체(수, 근거리)
    local e; for _, o in ipairs(u.enemies) do if o.kind == "lone" and o.dir ~= M.TOWN and G.branchElement(o.animal) == 0 then e = o; break end end
    for _, o in ipairs(u.enemies) do if o ~= e then o.dead = 1e9 end end
    e.hp, e.maxHp, e.atk, e.evade = 1e12, 1e12, 0, 0
    u.island, u.x, u.y, u.scan, u.bite = e.dir, e.x - 80, e.y, 0, 0
    clear(u)
    local bites, pals, skill, gaps, colors = 0, 0, 0, {}, {}
    for f = 1, 60 * 16 do
      R.step(u, 1 / 60, 0, 0)
      for _, ev in ipairs(u.events) do
        if ev.kind == "bite" then bites = bites + 1; if ev.b > 0 then skill = skill + 1; gaps[#gaps + 1] = f / 60 - (gaps.at or 0); gaps.at = f / 60 end
        elseif ev.kind == "palCast" then
          pals = pals + 1
        elseif ev.kind == "hit" then colors[(ev.small and "s" or "b") .. ev.rel] = true end
      end
      clear(u)
    end
    local want = 0; for k = 2, 6 do want = want + 16 / R.PAL_COOL[u.team[k]] end
    do                                                -- 부하 사거리는 대장 자리에서 잰다: 근거리 부하 140, 원거리 부하는 더 멀리. 부하가 떠 있는 곳은 상관없다
      local bad, near, far = 0, 0, 0
      for _, d in ipairs({ 100, 200, 330, 360 }) do
        for _, p in ipairs(u.pals) do
          local reach = R.slotFar(u, p.slot)
          if d == 200 then if reach then far = far + 1 else near = near + 1 end end
          u.x, u.y, u.target, u.scan, u.bite, e.x, e.y = e.hx - d, e.hy, e, 0, 99, e.hx, e.hy
          p.cool, p.x = 0, reach and e.x - 400 or e.x   -- 일부러 엉뚱한 곳에 둔다
          R.step(u, 1 / 240, 0, 0); clear(u)
          if (p.cool > .2) ~= (d < R.palReach(u, p.slot)) then bad = bad + 1; print("부하 사거리", d, p.slot, reach, p.cool) end
        end
      end
      check("부하 사거리는 대장 자리에서 잰다(근거리 " .. near .. "·원거리 " .. far .. ")", bad, 0)
      u.x, u.y, u.bite, u.scan, u.target = e.hx - 80, e.hy, 0, 0, nil
    end
    do                                                -- 싸울 때 설 자리(palspot.lua): 숫자·막대에 안 가리고, 대장과 서로를 안 가리게
      local team, near0 = { u.team[2], u.team[3], u.team[4], u.team[5], u.team[6] }, u.near
      local foe = { dead = 0, kind = "wild" }
      local function look(crowd)                       -- 상대 크기·거리·방향을 바꿔 가며 다섯의 자리를 잰다
        local r = { n = 0, wide = 0, cover = 0, hide = 0, near = 0, close = 0, bury = 0, out = 0 }
        local was = R.slotFar; R.slotFar = function() return true end
        for _, size in ipairs({ 60, 100, 150 }) do for _, d in ipairs({ 90, 140, 245, 330 }) do for deg = 0, 359, 10 do
          local a = deg * math.pi / 180
          foe.x, foe.y, foe.size = u.x + math.cos(a) * d, u.y + math.sin(a) * d, size
          u.near, u.seats, u.palT = { foe }, nil, 0
          for k = 1, crowd do local b = a + k * 2 * math.pi / (crowd + 1); u.near[k + 1] = { dead = 0, kind = "wild", size = 90, x = u.x + math.cos(b) * (k % 2 == 0 and 120 or 190), y = u.y + math.sin(b) * (k % 2 == 0 and 120 or 190) } end
          local at = {}
          for k = 2, 6 do
            local x, y = R.palSeat(u, k, foe)
            at[k], r.n = { x, y }, r.n + 1
            if ((x - u.x) ^ 2 + (y - u.y + 30) ^ 2) ^ .5 > R.FAR_LEASH + 1 then r.wide = r.wide + 1 end
            if R.palCovers(u, x, y, 0) then r.cover = r.cover + 1 end
            if R.palHides(u, x, y) then r.hide = r.hide + 1 end
            if R.palBuried(u, x, y, foe) > .3 then r.bury = r.bury + 1 end
            if math.abs(x - u.x) > 330 then r.out = r.out + 1 end
            local gap = ((x - foe.x) ^ 2 + ((y - foe.y + size * .35 - 14) / .6) ^ 2) ^ .5
            if gap < size * .5 + 110 then r.near = r.near + 1 end
            for j = 2, k - 1 do if math.abs(at[j][1] - x) < 20 and math.abs(at[j][2] - y) < 16 then r.close = r.close + 1 end end
          end
        end end end
        R.slotFar = was
        return r
      end
      do
        local name, one, many = "원거리", look(0), look(5)
        check(name .. " 부하 자리: 대장·막대를 안 가림(한 마리/여섯 마리)", one.cover .. "/" .. (many.cover < many.n * .01 and "1% 아래" or many.cover), "0/1% 아래")
        check(name .. " 부하 자리: 내가 받은 피해 숫자를 안 가림", one.hide < one.n * .01 and many.hide < many.n * .03 and "거의 없음" or one.hide .. "/" .. many.hide .. "/" .. many.n, "거의 없음")
        check(name .. " 부하 자리: 몬스터의 피해 숫자에 안 덮임", one.bury == 0 and many.bury < many.n * .03 and "거의 없음" or one.bury .. "/" .. many.bury .. "/" .. many.n, "거의 없음")
        check(name .. " 부하 자리: 서로 안 겹침, 화면 안, 대장 곁", one.close + many.close + one.out + many.out + one.wide + many.wide, 0)
        check(name .. " 부하 자리: 몬스터와 거리를 둠", one.near < one.n * .01 and many.near < many.n * .05 and "좋음" or one.near .. "/" .. many.near .. "/" .. many.n, "좋음")
      end
      do                                              -- 몬스터가 조금씩 움직여도 자리를 자꾸 바꾸지 않는다
        local was = R.slotFar; R.slotFar = function() return true end
        foe.size, u.seats, u.near = 90, nil, { foe }
        local last, jump = {}, 0
        for f = 1, 300 do
          u.palT = f / 60; foe.x, foe.y = u.x + 120 + math.sin(f / 40) * 12, u.y + math.cos(f / 50) * 12
          for k = 2, 6 do
            local x, y = R.palSeat(u, k, foe)
            if last[k] and (x - last[k][1]) ^ 2 + (y - last[k][2]) ^ 2 > 20 ^ 2 then jump = jump + 1 end
            last[k] = { x, y }
          end
        end
        R.slotFar = was
        check("부하 자리: 몬스터가 조금 움직여도 자리를 지킴(5초에 옮김 두 번 아래)", jump < 2 and "지킴" or jump, "지킴")
      end
      do                                              -- 근거리 부하는 자리를 잡지 않고 제자리에서 바로 달려든다: 닿는 곳은 몬스터 몸 앞이고 다섯이 서로 다른 곳
        local bad, same = 0, 0
        for _, size in ipairs({ 60, 100, 150 }) do for _, d in ipairs({ 120, 250, 330 }) do for deg = 0, 359, 10 do
          local a, at = deg * math.pi / 180, {}
          foe.x, foe.y, foe.size = u.x + math.cos(a) * d, u.y + math.sin(a) * d, size
          for _, p in ipairs(u.pals) do
            local hx, hy = p.x, p.y - p.lift
            local bx, by = R.palButt(u, p, foe); local cy = foe.y - size * .3 + 14
            local far, near = ((hx - foe.x) ^ 2 + (hy - cy) ^ 2) ^ .5, ((bx - foe.x) ^ 2 + (by - cy) ^ 2) ^ .5
            if near > math.max(size * .42 + R.BUTT_GAP + 1, far) then bad = bad + 1 end
            for _, q in ipairs(far > size and at or {}) do if math.abs(q[1] - bx) + math.abs(q[2] - by) < 4 then same = same + 1 end end
            if far > size then at[#at + 1] = { bx, by } end
          end
        end end end
        check("근거리 부하: 제자리에서 몬스터 몸 앞까지 달려듦", bad, 0)
        check("근거리 부하: 다섯이 한 점에 겹치지 않음", same, 0)
      end
      u.near, u.seats = near0, nil
    end
    do                                                -- 대장이 원거리면 근거리 부하도 대장의 사거리 안까지 바로 나선다. 그 밖이면 노리지 않아 곧장 제자리로
      local a, t = u.animal, u.tgrade[1]
      for _, q in ipairs({ { 9, 4 }, { 3, 2 }, { 0, 4 }, { 2, 4 } }) do
        u[R.LV[q[2]]][q[1] + 1] = math.max(1, u[R.LV[q[2]]][q[1] + 1]); R.place(u, 1, q[1], q[2]); R.pals(u)
        local p; for _, v in ipairs(u.pals) do if not R.slotFar(u, v.slot) then p = v end end
        local reach = R.isFar(q[1], q[2]) and R.leadReach(u) or R.REACH
        local out = {}
        for _, d in ipairs({ reach - 4, reach + 4 }) do
          u.x, u.y, u.target, u.scan, u.bite, u.aim, u.hp, e.x, e.y, p.cool = e.hx - d, e.hy, e, 0, 99, 0, u.stats.hp, e.hx, e.hy, 0
          out[#out + 1] = tostring(R.palFoe(u, p.slot) == e) .. (R.palFoe(u, p.slot) and R.palNext(u, p, e) or "-")
          R.step(u, 1 / 240, 0, 0); clear(u); out[#out + 1] = p.cool > .2 and "때림" or "안 때림"
        end
        check("근거리 부하의 사거리 = " .. (R.isFar(q[1], q[2]) and "원거리 대장" or "근거리") .. " " .. math.floor(reach), table.concat(out, " "), "true0 때림 false- 안 때림")
      end
      R.place(u, 1, a, t); R.pals(u); u.x, u.y, u.bite, u.scan, u.target = e.hx - 80, e.hy, 0, 0, nil
    end
    do                                                -- 원거리 부하는 대장이 가만히 서 있어야 쏜다(대장이 근거리여도)
      local shot, hit, far = 0, 0, nil
      u.alv2[4] = 1; R.place(u, 2, 3, 2); R.pals(u)   -- 토끼 성체 = 원거리
      for _, p in ipairs(u.pals) do if p.slot == 2 then far = p end end
      for pass = 1, 2 do
        for f = 1, 90 do
          u.x, u.y, u.target, u.scan, u.bite, u.hp, e.x, e.y = e.hx - 90, e.hy, e, 0, 99, u.stats.hp, e.hx, e.hy
          local was = far.cool
          R.step(u, 1 / 60, pass == 1 and (f % 2 == 0 and .3 or -.3) or 0, 0); clear(u)
          if far.cool > was + .2 then if pass == 1 then shot = shot + 1 else hit = hit + 1 end end
        end
      end
      check("원거리 부하: 걷는 동안 안 쏨, 서면 쏨", shot .. ":" .. tostring(hit > 0), "0:true")
      u.x, u.y, u.bite, u.scan, u.target = e.hx - 80, e.hy, 0, 0, nil
    end
    do                                                -- 대장이 원거리: 움직이는 동안 부하 모두 멈추고, 서는 순간 모두 바로 때린다
      local keepA, keepT = u.team[1], u.tgrade[1]
      u.alv2[4] = math.max(1, u.alv2[4]); R.place(u, 1, 3, 2); R.pals(u); u.arrows = {}
      local out = {}
      for pass = 1, 3 do                              -- 1 서서 싸움 · 2 움직임 · 3 다시 섬
        local n, by, last, foe = 0, {}, 0, 0
        for f = 1, pass == 3 and 15 or 90 do
          u.x, u.y, u.target, u.scan, u.bite, u.hp, e.x, e.y = e.hx - 90, e.hy, e, 0, 99, u.stats.hp, e.hx, e.hy
          local was = {}; for i, p in ipairs(u.pals) do was[i] = p.cool end
          R.step(u, 1 / 60, pass == 2 and (f % 2 == 0 and .3 or -.3) or 0, 0); clear(u)
          for i, p in ipairs(u.pals) do if p.cool > was[i] + .2 then n = n + 1; if not by[i] then by[i] = true; last = f end end; if R.palFoe(u, p.slot) then foe = foe + 1 end end
        end
        local all = 0; for _ in pairs(by) do all = all + 1 end
        out[pass] = pass == 2 and n .. "/" .. foe or all .. (pass == 3 and last <= 9 and "곧" or "")
      end
      check("원거리 대장: 움직이면 부하 모두 멈추고, 서면 .15초 안에 모두 때림", table.concat(out, " "), #u.pals .. " 0/0 " .. #u.pals .. "곧")
      u.arrows = {}; R.place(u, 1, keepA, keepT); R.pals(u); u.x, u.y, u.bite, u.scan, u.target = e.hx - 80, e.hy, 0, 0, nil
    end
    check("부하는 저마다 자기 공격속도로 때림", bites >= 26 and math.abs(pals - want) <= 8, true)
    do local off = 0; for a = 0, 11 do if math.abs(R.PAL_COOL[a] / R.BITE_COOL - 1) > .21 then off = off + 1 end end; check("부하 공격속도는 기본 간격과 비슷(20% 안)", off, 0) end
    -- 대장이 원거리(.9초)·호랑이(1.1초)·쥐(.28초)여도 서 있는 부하의 간격은 그대로이고, 물러났다가 다시 싸우면 다 같이 때린다
    for _, lead in ipairs({ { 3, 2 }, { 2, 1 }, { 0, 1 } }) do
      local w = R.new(lead[1], rng(9)); w.level = 45; for a = 1, 12 do w.alv[a], w.alv2[a] = 10, 1 end; R.refresh(w); w.tgrade[1] = lead[2]
      for k, a in ipairs({ 1, 6, 8, 10, 11 }) do R.place(w, k + 1, a, 1) end
      local o; for _, q in ipairs(w.enemies) do if q.kind == "lone" and q.dir == 1 then o = q end end
      for _, q in ipairs(w.enemies) do if q ~= o then q.dead = 1e9 end end
      o.hp, o.maxHp, o.atk, o.evade = 1e12, 1e12, 0, 0; w.island, w.x, w.y, w.scan = 1, o.x - 80, o.y, 0; clear(w)
      local first, last, n, lead1 = {}, {}, {}, nil
      local function go(f0, f1, away) for f = f0, f1 do
        o.x, o.y = w.x + (away and 900 or 100), w.y; w.scan = 0; R.step(w, 1 / 60, 0, 0)
        for _, ev in ipairs(w.events) do
          if ev.kind == "bite" then lead1 = lead1 or f
          elseif ev.kind == "palCast" then local a = ev.a.animal; first[a] = first[a] or f; last[a], n[a] = f, (n[a] or 0) + 1 end
        end
        clear(w) end end
      go(1, 1200)
      local off = 0; for _, a in ipairs({ 1, 6, 8, 10, 11 }) do if math.abs((last[a] - first[a]) / 60 / (n[a] - 1) - R.PAL_COOL[a]) > .002 then off = off + 1 end end
      check("서서 싸울 때 부하 간격 = 자기 공격속도, 대장 " .. lead[1], off, 0)
      go(1201, 1320, true); first, lead1 = {}, nil; go(1321, 1400)
      local lo, hi = 1e9, 0; for _, a in ipairs({ 1, 6, 8, 10, 11 }) do lo, hi = math.min(lo, first[a]), math.max(hi, first[a]) end
      check("쉬었다 싸우면 부하가 다 같이 때림(.12초 안), 대장 " .. lead[1], hi - lo <= 7, true)
    end
    do                                                -- 등급이 오를수록 공격이 빨라진다(소·용·양은 일부러 느리고 묵직하게). 빨라진 만큼 한 대가 가벼워 초당 피해는 같다. 평타는 한 마리, 영수 셋만 둘레까지
      local Tell, slow, wrong, wide, uneven = require("src.game.skilltext"), {}, 0, {}, 0
      for a = 0, 11 do
        for t = 2, 4 do if (R.tempo(a, t) > R.tempo(a, t - 1)) ~= (R.SLOWER[a] ~= nil) then wrong = wrong + 1 end end
        if R.SLOWER[a] then slow[#slow + 1] = G.animalNames[a + 1] end
        for t = 1, 4 do
          if R.splashes(a, t) then wide[#wide + 1] = G.animalNames[a + 1] .. t end
          if (Tell.basic(a, t):find("둘레") ~= nil) ~= R.splashes(a, t) then wrong = wrong + 1 end
          if R.isFar(a, t) == R.isFar(a, 1) and math.abs(Tell.rate(a, t) / R.tempo(a, t) - Tell.rate(a, 1)) > .001 then uneven = uneven + 1 end
        end
      end
      check("공격 속도: 등급이 오르면 빨라지고 셋만 느려짐", table.concat(slow, "·") .. " " .. wrong, "소·용·양 0")
      check("평타가 둘레까지 닿는 것은 영수 셋뿐", table.concat(wide, " "), "용4 원숭이4 돼지4")
      check("빨라지거나 느려져도 초당 피해는 같음", uneven, 0)
    end
    do                                                -- 스킬 쿨타임: 평균 3~4초, 센 스킬일수록 길고, 오래 남는 효과는 끝난 뒤에야 다시
      local Tell, sum, n, lo, hi, short, order, line = require("src.game.skilltext"), 0, 0, 99, 0, 0, 0, {}
      for a = 0, 11 do
        local row = {}
        for t = 2, 4 do for k, m in ipairs(R.KIT[t]) do
          local v = R.skillCool(a, t, k); sum, n, lo, hi = sum + v, n + 1, math.min(lo, v), math.max(hi, v)
          if R.skillLast(a, m) > 0 and v < R.skillLast(a, m) + R.SKILL_REST - .001 then short = short + 1 end
          if not Tell.cool(a, t, k):find(("%.1f"):format(v), 1, true) then short = short + 1 end
          row[#row + 1] = ("%.1f"):format(v)
        end end
        if R.skillCool(a, 4, 3) < R.skillCool(a, 4, 1) then order = order + 1 end      -- 30레벨 스킬이 10레벨 스킬보다 길다
        line[#line + 1] = G.animalNames[a + 1] .. " " .. table.concat(row, "·")
      end
      print(("스킬 쿨타임(성체·왕 둘·영수 셋) 평균 %.2f초, %.1f~%.1f: "):format(sum / n, lo, hi) .. table.concat(line, " / "))
      check("스킬 쿨타임 평균 3~4초", sum / n >= 3 and sum / n <= 4, true)
      check("센 스킬일수록 길고 오래 남는 것은 끝난 뒤에야", order .. "/" .. short, "0/0")
      line = {}; for a = 12, 15 do for k = 1, 3 do line[#line + 1] = ("%.1f"):format(R.skillCool(a, R.HOLY_GRADE, k)) end end; print("신수 쿨타임 " .. table.concat(line, "·"))
    end
    do local lag, same = {}, 0; for a = 0, 11 do local v = R.PAL_LAG[a]; if lag[v] or v > .12 then same = same + 1 end; lag[v] = true end; check("부하 열둘의 때리는 때: 모두 .12초 안, 서로 다름", same, 0) end
    do local off = 0; for _, v in ipairs(gaps) do if math.abs(v - R.skillCool(11, 2, 1)) > .2 then off = off + 1 end end; check("스킬은 적힌 쿨타임마다(처음에도 한 번 채운 뒤)", #gaps >= 5 and off, 0) end
    check("숫자 크기·강약 표시(돼지 수 → 관련 없음, 원숭이·닭 없음)", colors.b0 and colors.s0 and true, true)
    local function raise(a) local m = R.new(a, rng(4)); local before = m.stats.atk; m.absorb[4] = 100; R.refresh(m); return math.floor((m.stats.atk - before) * 100 + .5) end
    check("금만 먹으면 금 대장만 공격이 오르고 한도(30)까지만", raise(8) .. "," .. raise(9) .. "," .. raise(0) .. "," .. raise(2), "600,600,0,0")
    -- 근거리·원거리: 멈춰야 쏘고, 멀어지면 몬스터가 놓치고, 우두머리만 화난다
    do
      local function duel(leader, kind)
        local b = R.new(leader, rng(4)); b.alv2[leader + 1], b.tgrade[1] = 1, 2; R.refresh(b); b.stats.crit = 0;      -- 성체
        local o; for _, q in ipairs(b.enemies) do if q.kind == kind and q.dir == 1 then o = q; break end end
        for _, q in ipairs(b.enemies) do if q ~= o then q.dead = 1e9 end end
        o.hp, o.maxHp, o.evade, o.atk = 1e9, 1e9, 0, .01; b.island, b.x, b.y, b.scan = 1, o.x + 200, o.y, 0
        return b, o
      end
      local function go(b, secs, mx, each) local shots, hits, sum = 0, 0, 0
        for i = 1, secs * 60 do if each then each(i) end; R.step(b, 1 / 60, mx or 0, 0)
          for _, ev in ipairs(b.events) do if ev.kind == "shoot" then shots = shots + 1 elseif ev.kind == "hit" then hits, sum = hits + 1, sum + ev.a end end; clear(b) end
        return shots, hits, sum end
      local b, o = duel(3, "lone")
      local cubs, turns = 0, {}
      for a = 0, 11 do
        if R.isFar(a, 1) then cubs = cubs + 1 end
        turns[a + 1] = (R.isFar(a, 2) and 1 or 0) .. (R.isFar(a, 3) and 1 or 0) .. (R.isFar(a, 4) and 1 or 0)
      end
      check("새끼는 모두 근거리", cubs, 0)
      check("쥐·토끼·용·뱀은 성체부터, 닭은 성체와 영수, 원숭이는 영수만 원거리", table.concat(turns, " "), "111 000 000 111 111 111 000 000 001 101 000 000")
      local cub = R.new(3, rng(4)); check("토끼 새끼 대장은 근거리", R.leadFar(cub), false)
      cub.alv2[4], cub.tgrade[1] = 1, 2; check("토끼 성체 대장은 원거리", R.leadFar(cub), true)
      check("움직이면 못 쏨", (go(b, 1.5, 1, function() b.x, o.x, o.y = o.hx + 200, o.hx, o.hy end)), 0)
      b, o = duel(3, "lone"); check("멈추고 겨누기 전에는 안 쏨", (go(b, R.FAR_STOP - .05)), 0); check("겨누면 쏨", (go(b, .1)), 1)
      check("날아가 맞음", select(2, go(b, .5)) >= 1, true)
      local sums = {}
      for _, a in ipairs({ 1, 2, 3, 6 }) do b, o = duel(a, "lone"); o.element = G.branchElement(a); b.level = 1; local _, _, sum = go(b, 60, 0, function() b.hp = b.stats.hp; o.x, o.y, o.slow = b.x - 100, b.y, 0 end); sums[a] = sum / b.stats.atk end
      check("초당 피해: 호랑이는 말과 비슷, 토끼는 소보다 10% 약함", math.abs(sums[2] / sums[6] - 1) < .06 and math.abs(sums[3] / sums[1] - .9) < .06, true)
      do                                              -- 어그로 게이지(2027-01-02 사용자 결정)
        local function away(d) return function() b.x, b.y = o.x + d, o.y end end
        b, o = duel(3, "lone"); b.bite, o.angry = 9, 0; local see = R.sight(o)
        check("범위 밖에서는 가만히", (go(b, .5, 0, function() away(see + 60)(); b.bite = 9 end)) >= 0 and not o.mad, true)
        go(b, .2, 0, function() away(see - 20)(); b.bite = 9 end); check("범위 안에 들어오면 맞섬", o.mad and o.aggro, 1)
        o.hp = 5e8; o.x = o.hx + 320
        go(b, R.AGGRO_TIME * .5, 0, function() away(see + 60)(); b.bite = 9 end); check("범위 밖이면 게이지가 점점 닳음", o.mad and math.abs(o.aggro - .5) < .05, true)
        go(b, .6, 0, function() away(see - 20)(); b.bite = 9 end); check("다시 들어오면 게이지가 참", o.mad and o.aggro, 1)
        o.x = o.hx + 320; go(b, R.AGGRO_TIME + .1, 0, function() away(see + 60)(); b.bite = 9 end); check("다 닳으면 포기하고 집으로", not o.mad and o.give, true)
        local far, was = math.abs(o.x - o.hx), o.aggro; go(b, .6, 0, function() away(see + 60)(); b.bite = 9 end)
        check("돌아가며 게이지가 다시 참", o.give and math.abs(o.x - o.hx) < far - 40 and o.aggro > was + .2, true)
        local hurt = 0; b.hp = b.stats.hp; o.atk = 1
        for _ = 1, 90 do b.x, b.y, b.bite = o.x + 90, o.y, 9; R.step(b, 1 / 60, 0, 0); for _, ev in ipairs(b.events) do if ev.kind == "hurt" then hurt = hurt + 1 end end; b.events = {} end
        check("돌아가는 중에 들어오면 다시 맞서 공격", o.mad and hurt >= 1, true)
        o.x = o.hx + 320; o.mad, o.give, o.aggro, o.angry = nil, true, .1, 4; go(b, .05, 0, function() away(see + 60)(); b.bite = 9 end); check("돌아가는 중에 맞아도 다시 맞섬", o.mad and o.aggro > .9, true)
        go(b, 12, 0, function() away(see + 60)(); b.bite = 9 end); check("집에 와서 체력을 채움", o.hp > 9e8 and math.abs(o.x - o.hx) < 60 and not o.give and not o.mad and o.aggro, 1)
        b, o = duel(3, "lone"); o.mad, o.x = true, o.hx + R.LEASH + 400; go(b, R.AGGRO_TIME + .2, 0, function() o.y = o.hy; away(60)(); o.angry, b.bite = 4, 9; if not o.back then o.x = o.hx + R.LEASH + 400 end end)
        check("집에서 너무 멀면 곁에 있어도 포기", o.back and not o.mad, true)
      end
      -- 동물마다 특징: 초당 피해는 비슷하고, 저마다 다른 일이 일어난다
      do
        local lo, hi, names = 9, 0, {}
        for a = 0, 11 do
          local sum = 0                                 -- 1분 싸움을 세 번(치명타 운을 고르게)
          for _ = 1, 3 do
            b, o = duel(a, "lone"); o.element = G.branchElement(a); b.level = 1; b.stats.crit = .15; if _ > 1 then b.draw = rng(4 + _) end
            sum = sum + select(3, go(b, 60, 0, function() b.hp = b.stats.hp; o.x, o.y, o.slow, b.clock = b.x - 100, b.y, 0, G.isYang(a) and 0 or 700 end))
          end
          local v = sum / b.stats.atk / 180 * R.BITE_COOL / R.SKY_POWER / 1.15; lo, hi = math.min(lo, v), math.max(hi, v); names[a + 1] = ("%s %.2f"):format(G.animalNames[a + 1], v)
          check("특징 이름 " .. a, type(R.TRAIT[a]), "string")
        end
        print("특징 초당 피해: " .. table.concat(names, " · "))
        check("초당 피해는 서로 비슷(±17%)", lo > .83 and hi < 1.17, true)
        local function mark(b, kind, secs, each) local n = 0
          for _ = 1, secs * 60 do if each then each() end; R.step(b, 1 / 60, 0, 0); for _, ev in ipairs(b.events) do if ev.kind == kind then n = n + 1 end end; clear(b) end
          return n end
        b, o = duel(7, "lone"); b.x = o.x + 100; b.tgrade[1] = 1; local far = 0
        local n = mark(b, "push", 6, function() b.hp = b.stats.hp; far = math.max(far, b.x - o.x) end); check("양은 밀어낸다", n >= 1 and far > 130, true)
        b, o = duel(7, "elite"); b.x = o.x + 100; b.tgrade[1] = 1; check("우두머리는 안 밀림", mark(b, "push", 6, function() b.hp = b.stats.hp end), 0)
        -- 개: 5초마다 돌방패가 생겨 한 대를 막는다. 돌문은 대신 맞다가 터진다 · 원숭이: 꼭 치명타마다 단단 · 돼지: 젖은 상대는 부하에게 더 아프다
        b, o = duel(10, "lone"); b.x = o.x + 60; o.atk, o.angry = 1, 9; local blocks = mark(b, "block", 21, function() b.hp, o.angry = b.stats.hp, 9 end); check("개의 돌방패는 5초마다 한 대", blocks >= 3 and blocks <= 4, true)
        b, o = duel(10, "lone"); b.x = o.x + 60; b.wall = 2; o.atk, o.angry = 1, 9; local hp0 = b.hp; local hurts = mark(b, "hurt", .45); check("돌방패가 있으면 안 아픔", hurts == 0 and b.wall, 1)
        b, o = duel(10, "lone"); b.x = o.x + 60; b.alv4[11], b.tgrade[1] = 30, 4; b.level = 45; R.refresh(b); b.stats.crit = 0; b.bite, b.scan = 0, 0; R.skillCue(b, 3); go(b, .2)
        check("돌문이 섬", (b.door or 0) > b.stats.hp * .1, true); o.atk = b.stats.hp; o.angry = 9; hp0 = b.hp; check("돌문은 대신 맞고 깨지며 터짐", mark(b, "doorBurst", R.foeCool(o) + .1) == 1 and b.hp >= hp0 * .99, true)
        b, o = duel(10, "wild"); b.x = o.x + 60; o.root, o.angry = 2, 9; b.x = o.x + 300; local ox = o.x; b.scan, b.bite = 0, 9; go(b, 1.5, 0, function() o.angry = 9 end); check("파묻힌 상대는 못 쫓아옴", math.abs(o.x - ox) < 1, true); go(b, 1, 0, function() o.angry = 9 end); check("2초 뒤 풀림", math.abs(o.x - ox) > 20, true)
        b, o = duel(8, "lone"); b.x = o.x + 60; go(b, 8, 0, function() b.hp = b.stats.hp end); check("원숭이는 치명타마다 단단", (b.iron or 0) >= .08, true); go(b, 12, 0, function() b.hp = b.stats.hp; o.dead = 1e9 end); check("싸움이 끝나면 풀림", b.iron, nil)
        b, o = duel(11, "lone"); b.x = o.x + 60; local _, _, dry = go(b, .1); go(b, 2); check("돼지는 젖게 함", o.wet and o.wetBy, R.WET[1])
        check("젖은 상대는 대장에게는 그대로", dry > 0, true)
        -- 호랑이·토끼·뱀·말(style.lua)
        b, o = duel(2, "lone"); b.x = o.x + 100; b.stats.regen, b.stats.regenFlat, b.hp = 0, 0, b.stats.hp * .5; local hp = b.hp; go(b, 6)
        check("호랑이는 때리면 회복(6초에 3~6%)", b.hp - hp > b.stats.hp * .03 and b.hp - hp < b.stats.hp * .06, true)
        b, o = duel(3, "lone"); b.x = o.x + 100; b.stats.regen, b.stats.regenFlat, b.hp = 0, 0, b.stats.hp * .5; hp = b.hp; go(b, 6)
        check("토끼는 쏘면 회복(6초에 2~4%)", b.hp - hp > b.stats.hp * .02 and b.hp - hp < b.stats.hp * .04, true)
        b, o = duel(5, "lone"); b.x = o.x + 100; local _, n0, cold = go(b, 1); go(b, 4, 0, function() b.hp = b.stats.hp; o.x, o.y = b.x - 100, b.y end); local hot = b.heat; local _, n1, warm = go(b, 1)
        check("뱀은 버틸수록 세짐", hot > .95 and warm / n1 > cold / n0 * 1.3, true); go(b, 2, 1, function() o.x, o.y = o.hx, o.hy end); check("걸으면 천천히 식음", b.heat < .8 and b.heat > .4, true)
        local function rush(t) b, o = duel(6, "lone"); b.x = o.x + 100; b.runT = t; local _, _, first = go(b, .3); return first, b.charge end
        local walk, run = rush(0), rush(2.3); check("말은 달려온 만큼 첫 방이 셈", math.floor(run / walk * 10 + .5), 22); check("조금 달리면 조금만", rush(1.2) > walk * 1.3 and rush(1.2) < run * .9, true)
        b, o = duel(6, "lone"); local mv = R.move; R.move = function(_, x, y, dx, dy) return x + dx, y + dy end
        go(b, 1.5, 1); R.move = mv; local n1 = #b.fields; check("말이 지나온 자리에 불길", n1 >= 4 and b.fields[1].kind, "fire")
        o.x, o.y, o.angry, b.bite = b.fields[n1].x, b.fields[n1].y, 4, 9; b.hp = b.stats.hp; local h0 = o.hp; go(b, .3); check("불길은 싸우는 몬스터만 아프게", o.hp < h0, true); go(b, 3); check("불길은 3초 뒤 꺼짐", #b.fields, 0)
        ;(function()                                    -- 스킬마다 하는 일(지역 변수 200개 제한 때문에 함수로)
        local b, o, ox
        local function ready(a, move, alone)            -- 다음 한 대가 move번 스킬인 대장(그 스킬을 쓰는 등급). 둘레에 보통 몬스터 둘
          local tier, turn; for t = 2, 4 do for k, m in ipairs(R.KIT[t]) do if m == move then tier, turn = t, k - 1 end end end
          local b, o = duel(a, "wild"); b[R.LV[tier]][a + 1], b.tgrade[1], b.level, b.alv[2] = 30, tier, 30, 10; R.refresh(b); b.stats.crit, b.stats.critDamage = 0, 2
          local foes = { o }; for _, q in ipairs(b.enemies) do if q.kind == "wild" and q.dir == 1 and q ~= o and #foes < (alone and 1 or 3) then foes[#foes + 1] = q end end
          b.x = o.x + 90; for i, q in ipairs(foes) do q.dead, q.hp, q.maxHp, q.evade, q.atk, q.angry = 0, 1e12, 1e12, 0, 0, 9; q.x, q.y = o.x - (i - 1) * 60, o.y + (i - 2) * (i > 1 and 120 or 0); q.hx, q.hy = q.x, q.y end
          b.bite, b.scan, b.aim = 0, 0, 9; R.skillCue(b, turn + 1); R.pals(b); clear(b)
          return b, o, foes
        end
        local function pain(armor) b, o = ready(1, 3, true); go(b, .1); if not armor then b.rock = nil end; o.atk = 50; for _ = 1, 180 do b.bite, o.angry = 9, 9; R.step(b, 1 / 60, 0, 0); for _, ev in ipairs(b.events) do if ev.kind == "hurt" then clear(b); return ev.a end end; clear(b) end; print("안 맞음", o.x - b.x, o.y - b.y, o.dead, b.hp, o.back) end
        check("소의 바위 갑옷: 약 30% 덜 아픔", math.abs(pain(true) / pain(false) - .7) < .03, true); pain(true); go(b, 5.1, 0, function() R.skillCue(b, 0); b.hp = b.stats.hp end); check("바위 갑옷은 5초 뒤 끝남", b.rock, nil)
        b, o = ready(1, 1); go(b, .1); check("소의 땅 울림: 발이 멈춤", (o.root or 0) > .5, true)
        local foes; b, o, foes = ready(4, 2); local wide = math.abs(foes[3].y - o.y); go(b, 1.2, 0, function() o.angry, foes[3].angry = 9, 9 end); check("용의 흙바람: 끌려 모임", math.abs(foes[3].y - foes[1].y) < wide, true)
        b, o = ready(7, 3); go(b, .5); ox = o.x; local caged = o.cage; b.x = b.x + 250; b.bite = 9; go(b, 1, 0, function() o.angry, b.bite = 9, 9 end); check("양의 수정 동굴: 갇혀서 못 움직임", caged and caged > 1 and math.abs(o.x - ox) < 1, true)
        b, o = ready(7, 1); go(b, .6); check("양의 큰 박치기: 멀리 밀림", b.x - o.x > 220, true)
        local sawLead, sawPal = false, false
        b, o = ready(9, 3); R.place(b, 2, 1, 1); R.pals(b); b.stats.crit = 0; for _ = 1, 100 do R.step(b, 1 / 60, 0, 0); for _, ev in ipairs(b.events) do if ev.kind == "hit" and ev.b then if ev.small then sawPal = true else sawLead = true end end end; clear(b) end
        check("닭의 새벽 울음: 나와 부하의 다음 한 대가 치명타", sawLead and sawPal and not b.pals[1].dawn, true)
        b, o = ready(0, 3); R.place(b, 2, 1, 1); R.pals(b); b.pals[1].cool = .6; local palHits = mark(b, "palCast", .15); check("쥐의 밀물: 부하가 바로 때림", palHits, 1)
        b, o = ready(0, 2); go(b, .6); check("쥐의 큰 물방울: 느려짐", o.bubble and o.slow > 1, true)
        -- 왕·영수만의 스킬(style2.lua): 등급마다 겹치지 않는 번호, 세기, 하는 일
        do
          local seen, names, twice, blank = {}, {}, 0, 0
          for t = 2, 4 do for _, m in ipairs(R.KIT[t]) do if seen[m] then twice = twice + 1 end; seen[m] = true end end
          for a = 0, 11 do for m = 1, 6 do local v = R.MOVES[a][m]; if not v or not v[1] or not v[2] then blank = blank + 1 elseif names[v[1]] then twice = twice + 1 else names[v[1]] = true end end end
          check("성체 1·왕 2·영수 3, 등급끼리 겹치지 않고 이름 일흔둘이 모두 다름", #R.KIT[2] .. #R.KIT[3] .. #R.KIT[4] .. "/" .. twice .. "/" .. blank, "123/0/0")
          do                                            -- 한 동물은 앞의 스킬이 완전히 끝나야 다음 스킬(2027-01-02 사용자 결정). 대장·소환 동물 모두, 끝난 뒤에는 세 스킬을 골고루 쓴다
            local early, casts, lazy = 0, 0, {}
            for a = 0, 11 do for t = 3, 4 do
              local b, o = ready(a, t == 3 and 4 or 5, true); b.cdOf = nil
              for s = 2, 6 do local p = (a + s * 2 - 3) % 12; b[R.LV[4]][p + 1] = 30; R.place(b, s, p, 4) end
              R.pals(b); R.refresh(b)
              local free, used = {}, {}
              for f = 1, 60 * 30 do
                b.hp, b.runT, o.x, o.y, o.slow, o.daze = b.stats.hp, 0, b.x - 90, b.y, 0, 0
                R.step(b, 1 / 60, 0, 0)
                for _, ev in ipairs(b.events) do if (ev.kind == "bite" or ev.kind == "palCast") and ev.b > 0 then
                  local u = ev.a; local who = u == b and a or u.animal
                  if free[u] and f / 60 < free[u] - .03 then early = early + 1 end
                  free[u], casts = f / 60 + R.skillTime(who, ev.b), casts + 1
                  if u == b then used[ev.b] = true end
                end end
                clear(b)
              end
              for _, m in ipairs(R.KIT[t]) do if not used[m] then lazy[#lazy + 1] = R.MOVES[a][m][1] end end
            end end
            check("앞의 스킬이 끝나기 전에 다음 스킬이 나간 횟수", casts > 1000 and early, 0)
            check("기다리느라 한 번도 못 쓰는 스킬 없음", table.concat(lazy, " "), "")
          end
          for t = 3, 4 do                               -- 서서 한 마리를 때릴 때 초당 피해(30레벨, 치명타 없음)
            local lo, hi, out = 9, 0, {}
            for a = 0, 11 do
              local b, o = ready(a, t == 3 and 4 or 5, true); b.cdOf = nil; o.element = G.branchElement(a); b.stats.critDamage = 1.5
              local _, _, sum = go(b, 40, 0, function() b.hp, b.runT = b.stats.hp, 0; o.x, o.y, o.slow, o.daze, b.clock = b.x - 90, b.y, 0, 0, G.isYang(a) and 0 or 700 end)
              local v = sum / b.stats.atk / 40 * R.BITE_COOL / R.SKY_POWER; lo, hi = math.min(lo, v), math.max(hi, v); out[a + 1] = ("%s %.2f"):format(G.animalNames[a + 1], v)
            end
            print((t == 3 and "왕" or "영수") .. " 초당 피해: " .. table.concat(out, " · "))
            check("스킬까지 넣은 초당 피해는 서로 비슷 " .. t, hi / lo < 1.5, true)
          end
        end
        b, o = ready(7, 6); go(b, .3); ox = o.x; check("양의 자장가: 잠들어 못 움직임", (o.sleep or 0) > .8 and o.daze > .8, true)
        b, o = ready(5, 4); go(b, .2); check("뱀의 불기둥: 불이 남음", (o.venom or 0) > 0, true)
        b, o = ready(0, 4); R.place(b, 2, 1, 1); R.pals(b); go(b, .6); check("쥐의 응원: 부하가 빨라짐", b.cheer, R.CHEER[1]); go(b, 4.5, 0, function() R.skillCue(b, 0) end); check("응원은 4초 뒤 끝남", b.cheer, nil)
        b, o = ready(10, 6); go(b, .4); check("개의 호통: 쫓아내고 돌방패", b.x - o.x > 180 and (b.wall or 0) >= 1, true)
        b, o = ready(4, 5); local fell = mark(b, "boom", 1); check("용의 산: 떨어져 맞고 멈춤", (o.root or 0) > 0 and fell, 1)
        b, o = ready(4, 6); go(b, .8); local pearl; for _, f in ipairs(b.fields) do if f.kind == "tremor" then pearl = f end end; local hp0 = o.hp; b.bite = 9; go(b, 1.1, 0, function() b.bite, o.angry = 9, 9 end); check("용의 지진: 나를 따라다니며 계속 아픔", pearl and pearl.x == b.x and o.hp < hp0, true); go(b, 4, 0, function() b.bite = 9 end); check("여의주는 4초 뒤 사라짐", #b.fields, 0)
        -- 스킬 설명(skilltext.lua)의 숫자가 실제로 때린 피해와 같다: 설명에 적힌 첫 피해가 정말 나오고, 나온 피해는 모두 설명에 있다
        ;(function()
          local Tell, wrong, checked = require("src.game.skilltext"), {}, 0
          local function fight(b, o, foes, a, t, k, name, heat)
            local text = Tell.text(a, t, k, 0)
            b.stats.critDamage, b.heat, b.runT = 1, heat, 0
            for e = 1, 5 do b.stats.element[e] = 1 end
            for _, q in ipairs(foes) do q.element, q.rock = R.element(a), nil end
            local said = {}; for v in text:gmatch("%d+") do said[tonumber(v)] = true end
            local first = heat == 1 and text:match("공격력의 %d+~(%d+)%%") or text:match("공격력의 (%d+)")
            local venom = a == 5 and R.KIT[t][k] == 4 or a == 13 and k == 1      -- 불이 붙는 스킬: 나눠서 아픈 것은 모아서 견준다
            local seen, odd, cast, shot = false, {}, nil, false      -- cast: 스킬이 나간 뒤 지난 걸음, shot: 이미 쐈다(다음 것은 막는다)
            for f = 1, 600 do
              b.hp, b.runT = b.stats.hp, 0
              for i, q in ipairs(foes) do q.angry = 9; q.x, q.y = o.x - (i - 1) * 40, o.y + (i == 1 and 0 or (i - 2.5) * 44); q.hp = 1e12 end
              if cast or shot then b.bite = 9 end
              R.skillCue(b, cast and 0 or k)
              R.step(b, 1 / 60, 0, 0)
              for _, ev in ipairs(b.events) do if ev.kind == "shoot" then shot = true elseif ev.kind == "bite" and ev.b > 0 then cast = cast or 0 end end
              local atk = b.stats.atk * R.skyRate(b, a)
              for _, ev in ipairs(b.events) do if ev.kind == "hit" and ev.a then
                local v, ok = ev.a / atk * 100, false
                for d = -1, 1 do local n = math.floor(v + .5) + d; if math.abs(n - v) < 1.01 and said[n] then ok = true end end
                if math.abs(v - tonumber(first)) < 1.01 then seen = true end
                if not ok then odd[#odd + 1] = ("%.1f"):format(v) end
              end end
              if venom and o.venom then local v = math.floor(o.venom / atk * 100 + .5); if not (said[v] or said[v - 1] or said[v + 1]) then odd[#odd + 1] = "불 " .. v end end
              clear(b)
              if cast then cast = cast + 1; if cast > (venom and 2 or 330) then break end end
            end
            checked = checked + 1
            if not seen or #odd > 0 then wrong[#wrong + 1] = name .. (heat and " 열" .. heat or "") .. ": " .. (seen and "" or "첫 피해가 안 나옴 ") .. table.concat(odd, ",", 1, math.min(4, #odd)) .. " / " .. text end
          end
          for a = 0, 11 do for t = 2, 4 do for k, m in ipairs(R.KIT[t]) do for heat = 0, a == 5 and 1 or 0 do
            local b, o, foes = ready(a, m); fight(b, o, foes, a, t, k, R.MOVES[a][m][1], a == 5 and heat or nil)
          end end end end
          for a = 12, 15 do for k = 1, 3 do
            local b, o, foes = ready(1, 1); b.hlv[a - 11] = 30; R.place(b, 1, a, R.HOLY_GRADE); R.refresh(b); b.stats.crit = 0; b.bite, b.scan, b.aim = 0, 0, 9; clear(b)
            fight(b, o, foes, a, R.HOLY_GRADE, k, R.HOLY[a - 11].skills[k].name)
          end end
          for _, s in ipairs(wrong) do print("  설명이 틀림 " .. s) end
          check("스킬 설명의 숫자가 실제 피해와 같음(십이지 78번·신수 12번)", checked .. "/" .. #wrong, "90/0")
          local blank = 0; for a = 16, 19 do for k = 1, 3 do for st = 0, 5 do if not Tell.text(a, R.HOLY_GRADE, k, st):find("%d%%") then blank = blank + 1 end end end end
          check("계절 동물 설명에도 모두 몇 %인지 있음", blank, 0)
        end)()
        end)()
        -- 등급마다 정해진 스킬이 차례로 나가고(대장·부하) 오류가 없다
        ;(function() local b
        for _, a in ipairs({ 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11 }) do for _, lead in ipairs({ true, false }) do for tier = 2, 4 do
          b = duel(lead and a or a == 1 and 11 or 1, "lone"); b[R.LV[tier]][a + 1] = 30; b.level = 45
          R.place(b, lead and 1 or 2, a, tier); b.stats.crit = 0; R.pals(b)
          local live = 0; for _, q in ipairs(b.enemies) do if q.kind == "wild" and q.dir == 1 and live < 3 then live = live + 1; q.dead, q.hp, q.maxHp, q.atk, q.evade = 0, 1e12, 1e12, 0, 0; q.hx, q.hy, q.x, q.y = b.x - 70 - live * 18, b.y - 30 + live * 22, b.x - 70 - live * 18, b.y - 30 + live * 22; q.pack = nil end end
          local seen, bloom, other = {}, false, 0; b.scan = 0
          for i = 1, 60 * (8 * tier - 7) do
            b.hp = b.stats.hp * .5; R.step(b, 1 / 60, 0, 0); if b.heat then other = math.max(other, b.sun or 0) end
            for _, f in ipairs(b.fields) do if f.kind == "bloom" then bloom = true end end
            for _, ev in ipairs(b.events) do if (ev.kind == "bite" and lead or ev.kind == "palCast" and not lead) and ev.b > 0 then seen[ev.b] = true end end; clear(b)
          end
          local got, want = {}, {}; for m = 1, 6 do if seen[m] then got[#got + 1] = m end end; for _, m in ipairs(R.KIT[tier]) do want[#want + 1] = m end; table.sort(want)
          if a == 3 and tier == 4 then check("토끼 꽃밭", bloom, true) end
          check("스킬 " .. G.animalNames[a + 1] .. " " .. R.TIER_NAMES[tier] .. (lead and " 대장" or " 부하"), table.concat(got, " "), table.concat(want, " "))
        end end end
        end)()
        local ox, pig = R.new(1, rng(4)), R.new(11, rng(4)); check("소는 가장 튼튼", ox.stats.hp > pig.stats.hp * 1.1, true)
      end
      -- 몬스터: 제자리 서성임, 몸으로 밀기, 나도 살짝 밀림(2027-01-01)
      do
        local free = R.move; R.move = function(_, x, y, dx, dy) return x + dx, y + dy end
        b, o = duel(1, "wild"); b.x = o.hx + 320; local most, went, stops, was = 0, 0, 0, false
        for _ = 1, 60 * 20 do
          b.scan = 0; local x, y = o.x, o.y; R.step(b, 1 / 60, 0, 0); clear(b); b.hp = b.stats.hp
          local v = math.abs(o.x - x) + math.abs(o.y - y) > .05; if v then went = went + 1 elseif was then stops = stops + 1 end; was = v
          most = math.max(most, ((o.x - o.hx) ^ 2 + (o.y - o.hy) ^ 2) ^ .5)
        end
        check("서성임: 아주 작은 반경 안에서", most > 8 and most <= R.ROAM + 1, true)
        check("1~2초 걷고 멈추기를 되풀이", stops >= 4 and stops <= 10 and went > 60 * 5 and went < 60 * 14, true)
        b, o = duel(1, "wild"); b.x, b.y = o.hx + 75, o.hy; b.scan = 0; local x0 = o.x; go(b, .4, -1); check("몸으로 밀면 뒤로 밀림", x0 - o.x > 30 and R.bodyGap(b, o) > -12, true)
        b, o = duel(1, "boss"); if o then b.x, b.y = o.hx + 110, o.hy; b.stats.speed = 230; b.scan = 0; x0 = o.x; local bx = b.x; go(b, .4, -1, function() o.cast, o.wait = 0, 9 end); check("신수는 거의 안 밀리고 내가 막힘", x0 - o.x < 15 and bx - b.x < 70, true) end
        b, o = duel(1, "wild"); b.x, b.y = o.hx + 120, o.hy; b.scan = 0; o.atk = 0; go(b, 2); local near = R.bodyGap(b, o); x0 = b.x; go(b, 3); check("싸우면 다가와 붙고, 나도 조금 밀림", near < 12 and b.x - x0 > 8 and b.x - x0 < 50, true)
        R.move = free
      end
      -- 쏜 직후 길을 벗어나면 1초에 걸쳐 천천히 느려진다. 쏘지 않았으면 바로 보통 걸음
      do
        local onRoad, move, on = M.onRoad, R.move, true
        M.onRoad = function() return on end; R.move = function(_, x, y, dx, dy) return x + dx, y + dy end
        local function leave(shot)
          b = duel(3, "lone"); on = true; go(b, 1, 1); b.shotT = shot; on = false
          local t, last, drop = {}, nil, 0
          for i = 1, 90 do local x = b.x; go(b, 1 / 60, 1); local v = (b.x - x) * 60 / b.stats.speed; if last then drop = math.max(drop, last - v) end; last, t[i] = v, v end
          return t, drop
        end
        local v, drop = leave(R.FAR_CALM)
        check("쏜 뒤 길 밖: 처음엔 빠르고 1초 뒤 보통 걸음", v[1] > 1.6 and v[30] > 1.25 and v[30] < 1.45 and math.abs(v[62] - 1) < .01, true)
        check("천천히 느려짐(한 번에 뚝 떨어지지 않음)", drop < .04, true)
        v = leave(0); check("쏘지 않았으면 길 밖은 바로 보통 빠르기", math.abs(v[1] - 1.4) < .01, true)
        M.onRoad, R.move = onRoad, move
      end
      b, o = duel(3, "lone"); go(b, 2); check("보통 몬스터는 화나지 않음", o.rage or 0, 0)
      b, o = duel(3, "elite"); go(b, 1.2, 0, function() o.x, o.y = b.x - 200, b.y end); check("우두머리는 못 때리면 빨라짐", o.rage > 30, true)
      go(b, 1, 0, function() o.x, o.y = b.x - 100, b.y end); check("한 대 때리면 처음으로", o.rage < 60, true)
    end
    -- 낮과 밤: 내 동물만 +10%, 몬스터 공격은 그대로
    local d3 = R.new(0, rng(4)); d3.clock = 0
    check("낮 = 양(쥐), 밤 = 음(소)", R.skyRate(d3, 0) .. "," .. R.skyRate(d3, 1), "1.1,1"); d3.clock = 600
    check("밤이면 뒤집힘", R.skyRate(d3, 0) .. "," .. R.skyRate(d3, 1), "1,1.1")
    local n = 0; for a = 0, 11 do if G.isYang(a) then n = n + 1 end end; check("양 여섯·음 여섯", n, 6)
    local function bite(clock)
      local b = R.new(0, rng(4)); b.clock = clock; b.stats.crit = 0
      local o; for _, q in ipairs(b.enemies) do if q.kind == "lone" and q.dir ~= M.TOWN then o = q; break end end
      for _, q in ipairs(b.enemies) do if q ~= o then q.dead = 1e9 end end
      o.hp, o.maxHp, o.evade = 1e12, 1e12, 0; local atk = o.atk
      b.island, b.x, b.y, b.scan, b.bite = o.dir, o.x - 80, o.y, 0, 0
      local dealt, got; for _ = 1, 900 do b.hp = b.stats.hp; R.step(b, 1 / 60, 0, 0)
        for _, ev in ipairs(b.events) do if ev.kind == "hit" and not dealt then dealt = ev.a end; if ev.kind == "hurt" and not got then got = ev.a end end
        clear(b); if dealt and got then break end end
      return dealt, got
    end
    local h1, u1 = bite(0); local h2, u2 = bite(700)
    check("쥐는 낮에 피해 1.1배", math.floor(h1 / h2 * 1000 + .5), 1100); check("몬스터 피해는 낮밤 같음", u1, u2)
    d3.clock = 599.99; clear(d3); R.step(d3, .05, 0, 0); local told; for _, ev in ipairs(d3.events) do if ev.kind == "sky" then told = true end end
    check("밤이 되면 알림", told and not R.isDay(d3), true); check("시각 저장", Save.decode(Save.encode(d3, 1)).clock, d3.clock)
    -- 미리보기: 팀을 바꾸지 않고, 놓은 뒤 실제 변화와 같다
    u.alv[7] = 40; R.refresh(u); u.hp = u.stats.hp * .5
    local team, hp, before = table.concat(u.team, ","), u.hp, R.teamPower(u)
    local d = R.previewTeam(u, 6, 1)
    check("미리보기는 팀·체력을 안 바꿈", table.concat(u.team, ",") == team and u.hp == hp and R.teamPower(u) == before, true)
    R.place(u, 1, 6, 1); check("미리보기 = 실제", math.abs(R.teamPower(u) - before - d[1]) < 1e-6 * before, true)
    check("센 동물은 대장 칸에서 더 오름", d[1] > d[2] and d[1] > 0, true)
    check("없는 등급은 미리보기 없음", R.previewTeam(u, 6, 4)[1], false)
    local p1 = R.teamPower(u); R.autoTeam(u); local most = 0
    for e = 1, 5 do most = math.max(most, u.stats.same[e]) end
    if os.getenv("PALJA_TEAM") then print("팀", table.concat(u.team, ","), p1, R.teamPower(u)) end
    local still = true; for a = 0, 11 do for t = 1, 4 do local d2 = R.previewTeam(u, a, t); for k = 1, 6 do if d2[k] and d2[k] > 1 then still = false end end end end
    local twice = false; for k = 1, 6 do if R.usedAt(u, u.team[k], R.slotGrade(u, k)) ~= k then twice = true end end; check("자동 배치: 같은 등급을 두 번 안 씀", twice, false)
    local od = R.new(0, rng(5)); od.level, od.alv[1], od.alv2[1], od.alv[3] = 45, 5, 2, 4; od.team, od.tgrade = { 0, 0, 0, 2, 2, -1 }, { 1, 1, 1, 1, 1, 0 }
    local fixed = R.start(Save.decode(Save.encode(od, 1)), rng(5)); check("겹친 옛 저장: 남는 등급으로 바꾸거나 비움", table.concat(fixed.team, ",") .. " " .. table.concat(fixed.tgrade, ","), "0,0,-1,2,-1,-1 1,2,0,1,0,0")
    check("자동 배치: 약해지지 않고, 셋 모임을 쓰고, 한 칸 바꿔 더 세지지 않음", R.teamPower(u) >= p1 and most >= 3 and still and u.team[1] == u.animal, true)
    check("다시 누르면 그대로", R.autoTeam(u), false)
    u.level = 1; for k = 2, 6 do u.team[k] = -1 end; R.pals(u); R.autoTeam(u); check("닫힌 칸은 비움", u.team[2], -1)
    local s = R.new(0, rng(1)); s.level = 45; for a = 1, 12 do s.alv[a] = 1 end
    for k, a in ipairs({ 2, 3, 4 }) do R.place(s, k + 1, a) end; check("방합은 뺌: 부하 스킬 쿨타임 그대로", s.stats.palCut, 1)
    s.alv[9] = 1; for k = 2, 6 do R.place(s, k, -1) end; R.place(s, 2, 5); R.place(s, 3, 8); check("뱀·원숭이(육합이자 형)는 효과 없음", (s.synergy.count.punish or 0) + (s.synergy.count.pair or 0), 0)
  end
  check("레벨 보상 표", table.concat({ R.milestone(4, 5) }, ",") .. "/" .. table.concat({ R.milestone(4, 45) }, ",") .. "/" .. table.concat({ R.milestone(4, 55) }, ",") .. "/" .. table.concat({ R.milestone(4, 20) }, ","), "bonus,1/bonus,5/bonus,1/open,2")
  local st = R.skills(4, 60); check("강화 표 = 규칙", st[3], ({ R.milestone(4, 60) })[3]); check("새끼 보상은 10·20·30레벨만", table.concat({ tostring(R.milestone(1, 10)), tostring(R.milestone(1, 20)), tostring(R.milestone(1, 30)), tostring(R.milestone(1, 40)), tostring(R.milestone(1, 5)) }, ","), "cub,cub,cub,nil,bonus")
  q.swift = 1; q.swiftT = 0
  check("축지부 쓰기", R.useSwift(q), true); check("축지부 5분", q.swiftT .. "," .. q.swift, "300,0"); check("없으면 못 씀", R.useSwift(q), false)
  local function walk(t) q.swiftT, q.island, q.x, q.y, q.boost = t, 1, 0, 90, 0; R.step(q, 1 / 60, .5, 0); return q.x end
  check("걸음 ×1.4", math.abs(walk(100) / walk(0) - 1.4) < 1e-6, true)
  local yin = {}; for a = 0, 11 do yin[a + 1] = G.isYang(a) and "양" or "음" end
  check("지지 음양", table.concat(yin), "양음양음양음양음양음양음")
  local yy = R.new(2, rng(4)); yy.level = 45; yy.alv[3], yy.alv[4], yy.alv[2], yy.alv[5] = 5, 5, 5, 5
  local e0 = yy.stats.element[1]; R.place(yy, 2, 3); local e1 = yy.stats.element[1]
  check("음양 짝: 寅卯 → 목 피해 ×1.6", math.floor(e1 / e0 * 100 + .5) .. "", math.floor(R.YINYANG_POWER * (1 + R.elementBonus(1)) * 100 + .5) .. "")
  check("토(丑辰)는 음양 짝 없음", R.yinYangPair({ animal = 1, team = { 1, 4, -1, -1, -1, -1 } }, 3), false)
  if os.getenv("PALJA_BAL") then          -- 오행마다 한 오행만 쓴 팀의 전투력(레벨 30, 동물 모두 30)
    local out = {}
    for e = 0, 4 do
      local b = R.new(0, rng(3)); b.level = 45
      for i = 1, 5 do b.absorb[i] = 300 end
      local lead
      for a = 0, 11 do if G.branchElement(a) == e then lead = lead or a; for t = 1, 4 do b[R.LV[t]][a + 1] = 30 end else for t = 1, 4 do b[R.LV[t]][a + 1] = 0 end end end
      R.place(b, 1, lead, 4); R.autoTeam(b)
      out[#out + 1] = G.elementHanja[e + 1] .. " " .. math.floor(R.teamPower(b)) .. " [" .. table.concat(b.team, ",") .. "]"
    end
    print("오행 팀 전투력: " .. table.concat(out, " / "))
  end
end
