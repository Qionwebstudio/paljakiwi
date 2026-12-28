-- 성장·전투 규칙 시험 + 자동 진행 모의(진행 속도 확인)
local R = require("src.game.rules")
local Save = require("src.game.save")
local G = require("src.saju.ganji")

local function rng(seed)
  return function(n) seed = (seed * 16807) % 2147483647; return seed % n end
end

return function(check)
  check("목극토", R.beats(0, 2), true); check("토극수", R.beats(2, 4), true)
  check("수극화", R.beats(4, 1), true); check("화극금", R.beats(1, 3), true); check("금극목", R.beats(3, 0), true)
  check("상극 받음", R.elementRate(2, 0), .8)
  check("14레벨 새끼", R.tier(14), 1); check("15레벨 성체", R.tier(15), 2); check("80레벨 영수", R.tier(80), 4)

  -- 명식 보너스: 申子辰 삼합, 子午 충
  local trio = R.handBonus({ G.index(4, 8), G.index(0, 0), G.index(0, 4), G.index(3, 1) })
  check("삼합 보너스", trio.combo, 3)
  check("충 벌점", R.handBonus({ G.index(0, 0), G.index(0, 6), G.index(1, 1), G.index(1, 3) }).bad, 1)

  local g = R.new(0, rng(7))
  check("정기 없으면 강화 불가", R.upgrade(g, 2), false)
  g.gold = 8; local atk = g.stats.atk
  check("강화", R.upgrade(g, 2), true); check("강화 비용", g.gold, 0); check("공격 오름", g.stats.atk > atk, true)
  g.luck = 1
  check("리롤", R.reroll(g, 1), true); check("복 없으면 리롤 불가", R.reroll(g, 1), false)
  check("짧은 자리비움 보상 없음", (R.offline(g, 30)), 0)
  local a = R.offline(R.new(0, rng(7)), 8 * 3600)
  check("자리비움 8시간 상한", (R.offline(R.new(0, rng(7)), 99 * 3600)), a)

  -- 자동 진행: 가장 싼 강화를 계속 산다
  local s = R.new(2, rng(20261228))
  local falls, log, dt = 0, {}, 1 / 30
  for tick = 1, 3600 * 30 do
    R.step(s, dt)
    for i = #s.events, 1, -1 do
      if s.events[i].kind == "down" then falls = falls + 1 end
      s.events[i] = nil
    end
    if tick % 15 == 0 then
      for _ = 1, 5 do
        local pick
        for i = 1, 5 do if R.canUpgrade(s, i) and (not pick or s.up[i] < s.up[pick]) then pick = i end end
        if pick then R.upgrade(s, pick) end
      end
      if s.pending > 0 then R.chooseFortune(s, 1) end
      if s.farming and tick % 900 == 0 then R.challenge(s) end
    end
    if tick == 9000 or tick == 18000 or tick == 54000 or tick == 108000 then
      log[#log + 1] = ("%d분 %d단계 Lv%d"):format(tick / 1800, s.stage, s.level)
    end
  end
  print("모의 진행: " .. table.concat(log, " / ") .. (" / 패배 %d번"):format(falls))
  check("1시간 안에 진화", R.tier(s.level) >= 2, true)
  check("체력 정상", s.hp == s.hp and s.hp <= s.stats.hp, true)

  -- 저장 왕복
  local back, time = Save.decode(Save.encode(s, 1234))
  check("저장 시각", time, 1234); check("저장 정기", back.gold, s.gold); check("저장 단계", back.stage, s.stage)
  check("저장 명식", table.concat(back.hand, ","), table.concat(s.hand, ","))
  check("저장 도감", table.concat(back.eaten, ","), table.concat(s.eaten, ","))
  check("깨진 저장", Save.decode("abc"), nil)
  check("항목 빠진 저장", Save.decode("version=1\nanimal=3\n").level, 1)
end
