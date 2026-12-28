-- 들판 사냥 규칙 시험 + 자동 사냥꾼 모의(진행 속도 확인)
local R = require("src.game.rules")
local Save = require("src.game.save")
local G = require("src.saju.ganji")

local function rng(seed)
  return function(n) seed = (seed * 16807) % 2147483647; return seed % n end
end
local function clear(g) for i = #g.events, 1, -1 do g.events[i] = nil end end

return function(check)
  check("목극토", R.beats(0, 2), true); check("토극수", R.beats(2, 4), true)
  check("수극화", R.beats(4, 1), true); check("화극금", R.beats(1, 3), true); check("금극목", R.beats(3, 0), true)
  check("9레벨 새끼", R.tier(9), 1); check("10레벨 성체", R.tier(10), 2); check("36레벨 영수", R.tier(36), 4)
  check("부적 없음", R.charmGrade(0), 0); check("부적 셋", R.charmGrade(3), 2); check("부적 81", R.charmGrade(81), 5)
  check("삼합", R.handBonus({ G.index(4, 8), G.index(0, 0), G.index(0, 4), -1 }).combo, 3)
  check("충", R.handBonus({ G.index(0, 0), -1, -1, G.index(0, 6) }).bad, 1)
  check("빈 명식", R.handBonus({ -1, -1, -1, -1 }).all, 1)
  local sum = 0
  for _, n in ipairs(R.handBonus({ 0, 13, 27, 59 }).letters) do sum = sum + n end
  check("여덟 글자", sum, 8)

  -- 방위와 동물(방합): 동 寅卯辰
  local g = R.new(0, rng(7))
  local placed = true
  for _, e in ipairs(g.enemies) do
    if e.kind == "wild" and e.dir == 1 and not (e.animal >= 2 and e.animal <= 4 and e.x > 0) then placed = false end
  end
  check("동쪽 동물", placed, true)

  -- 마당 담기
  g.pouch = 40
  for _ = 1, 120 do R.step(g, 1 / 60, 0, 0) end
  check("담기", math.floor(g.gold + .5), 40); check("호리병 빔", g.pouch, 0)
  check("기둥 세우기", R.raise(g, 1), true); check("간지 새김", g.hand[1] >= 0, true)
  check("정기 부족", R.raise(g, 1), false); check("복 부족", R.reroll(g, 1), false)

  -- 쓰러지면 그 자리에 쏟고, 다시 가면 되찾는다
  g.x, g.y, g.pouch, g.hp = 2230, 0, 33, .1
  for _ = 1, 600 do R.step(g, 1 / 60, 0, 0); if g.down > 0 then break end end
  check("쏟음", g.spill, 33); check("호리병 0", g.pouch, 0)
  for _ = 1, 120 do R.step(g, 1 / 60, 0, 0) end
  check("마당에서 깨어남", R.atHome(g), true)
  g.spillX, g.spillY = g.x, g.y
  R.step(g, 1 / 60, 0, 0)
  check("되찾음", g.spill, 0)
  check("부적 칸 1", R.slots(g), 1)
  check("기둥 없으면 자리비움 0", R.offline(R.new(0, rng(1)), 9999), 0)
  check("자리비움 상한", R.offline(g, 1e9), R.offline(g, 8 * 3600))

  -- 자동 사냥꾼: 지금 힘에 맞는 고리에서 사냥, 가득 차거나 다치면 돌아와 기둥을 세운다
  local s = R.new(2, rng(20261228))
  local dt, log, falls, back, bosses, eras = 1 / 30, {}, 0, false, 0, nil
  for tick = 1, 60 * 60 * 30 do
    local mx, my = 0, 0
    if s.hp < s.stats.hp * .35 or s.pouch >= s.stats.pouch then back = true end
    if back then
      mx, my = -s.x, -s.y
      if R.atHome(s) and s.pouch == 0 and s.hp >= s.stats.hp * .95 then
        back = false
        for _ = 1, 20 do
          local pick
          for i = 1, 4 do if R.canRaise(s, i) and (not pick or s.pillars[i] < s.pillars[pick]) then pick = i end end
          if not pick then break end
          R.raise(s, pick)
        end
      end
    else
      if tick % 10 == 1 or not s.goal or s.goal.dead > 0 then
        local best, score
        for _, e in ipairs(s.enemies) do
          if e.dead <= 0 and s.stats.hp / e.atk > (e.kind == "wild" and 9 or 14) and e.maxHp / s.stats.atk < (e.kind == "wild" and 8 or 45) then
            local v = e.exp / (((e.x - s.x) ^ 2 + (e.y - s.y) ^ 2) ^ .5 / 250 + e.hp / s.stats.atk * .3 + .5)
            if not score or v > score then best, score = e, v end
          end
        end
        s.goal = best
      end
      if s.goal then mx, my = s.goal.x - s.x, s.goal.y - s.y end
      if mx * mx + my * my < 60 ^ 2 then mx, my = 0, 0 end
    end
    R.step(s, dt, mx, my)
    for _, e in ipairs(s.events) do
      if e.kind == "down" then falls, back = falls + 1, false end
      if e.kind == "boss" or e.kind == "era" then
        bosses = bosses + 1
        log[#log + 1] = ("신수%d %d분"):format(bosses, tick / 1800)
        s.goal = nil
      end
    end
    clear(s)
    if s.pending > 0 then R.chooseFortune(s, 1) end
    if tick == 9000 or tick == 27000 or tick == 54000 or tick == 108000 then
      log[#log + 1] = ("%d분 Lv%d 기둥%d"):format(tick / 1800, s.level, R.pillarSum(s))
    end
  end
  print("모의 사냥: " .. table.concat(log, " / ") .. (" / 쓰러짐 %d번, %d번째 운"):format(falls, s.era))
  check("두 번째 운에서 이어짐", s.era >= 2 and s.pending == 0, true)
  check("1시간 안에 신수", bosses > 0, true)
  check("체력 정상", s.hp == s.hp and s.hp <= s.stats.hp, true)

  -- 저장 왕복
  local b, time = Save.decode(Save.encode(s, 1234))
  check("저장 시각", time, 1234); check("저장 정기", b.gold, s.gold); check("저장 호리병", b.pouch, s.pouch); check("저장 위치", b.x, s.x)
  for _, k in ipairs({ "hand", "pillars", "charms", "equip", "beaten", "eaten", "fortunes" }) do
    check("저장 " .. k, table.concat(b[k], ","), table.concat(s[k], ","))
  end
  check("깨진 저장", Save.decode("abc"), nil)
  check("항목 빠진 저장", Save.decode("version=1\nanimal=3\n").hand[1], -1)
end
