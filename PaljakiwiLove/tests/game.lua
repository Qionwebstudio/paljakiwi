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

  -- 지도
  local ok, land = true, true
  for i = 1, 5 do
    for d = 500, 8500, 500 do
      local l = M.road(i, d)
      local x, y = M.world(i, d, l)
      local dd = M.locate(i, x, y)
      if math.abs(dd - d) > .01 or not M.onRoad(i, x, y) or math.abs(l) > M.half(i, d, l < 0 and -1 or 1) - 100 then ok = false end
    end
    local x, y = M.clamp(i, M.world(i, 20000, 5000))
    local d, l = M.locate(i, x, y)
    if d > M.LENGTH or l > M.half(i, d, 1) then land = false end
    for _, s in ipairs(M.safe[i]) do if not M.onPad(i, s.padX, s.padY) or M.onPad(i, s.x, s.y + 90) then land = false end end
  end
  check("길이 섬 안에 이어짐", ok, true); check("바다로 못 나감·포탈 자리", land, true)

  -- 내 사주로 시작: 2000-01-01 午시 = 己卯년 丙子월 戊午일 → 토끼띠, 일간 戊(토) → 누런 언덕 마을
  local me = R.new(R.birth(S.pillars(2000, 1, 1, 6)), rng(5))
  check("띠 동물", me.animal, 3); check("시작 섬", M.REGIONS[me.island].name, "누런 언덕"); check("첫 부적", me.equip[3], 1)
  me.gold = 25; R.raise(me, 3); check("일주에 내 간지", G.name(me.hand[3]), "戊午")
  check("포탈 밖에서는 이동 불가", R.travel(me, 1), false)
  me.x, me.y = M.safe[3][1].padX, M.safe[3][1].padY
  check("포탈 이동", R.travel(me, 1), true); check("도착 섬", me.island, 1)
  R.step(me, 1 / 60, 0, 0); check("도착하자마자 다시 열리지 않음", me.pad, false)

  local g = R.new(0, rng(7))
  local match, calm, road, sea = true, true, true, false
  for _, e in ipairs(g.enemies) do
    if e.kind ~= "boss" and G.branchElement(e.animal) ~= e.element then match = false end
    local d, l = M.locate(e.dir, e.hx, e.hy)
    if math.abs(l) > M.half(e.dir, d, l < 0 and -1 or 1) then sea = true end
    if e.hx ^ 2 + e.hy ^ 2 < 1300 ^ 2 then calm = false end
    if e.kind == "wild" and math.abs(l - M.road(e.dir, d)) < R.sight(e) - 40 then road = false end
  end
  check("맵 오행과 동물 오행", match, true)
  check("마을 가까이에는 상대 없음", calm, true)
  -- 오행 흡수: 표시된 만큼, 맡은 능력만 오른다
  local w = R.new(0, rng(11))
  local names, right = { "regen", "atk", "defense", "critDamage", "haste" }, true
  for i = 1, 5 do
    local before = {}
    for k, name in ipairs(names) do before[k] = w.stats[name] end
    w.absorb[i] = w.absorb[i] + 10; R.refresh(w)
    for k, name in ipairs(names) do if (w.stats[name] > before[k]) ~= (k == i) then right = false end end
  end
  check("오행마다 맡은 능력", right, true)
  check("흡수량", R.absorbAmount(1, "wild") .. "," .. R.absorbAmount(2, "elite") .. "," .. R.absorbAmount(6, "boss"), "1,10,150")
  check("길 한가운데는 안전", road, true); check("바다에 놓인 상대 없음", sea, false)

  -- 호리병: 가득 차면 돌아가지 않아도 담긴다
  local e = g.enemies[1]
  g.island, g.x, g.y, g.level = e.dir, e.x - 60, e.y, 20
  R.refresh(g); g.hp, g.pouch = g.stats.hp, g.stats.pouch - 1
  for _ = 1, 120 do R.step(g, 1 / 60, 0, 0); if g.gold > 0 then break end end
  check("가득 차면 담김", g.gold >= g.stats.pouch, true)
  check("먹은 만큼 흡수", g.absorb[e.element + 1] >= e.gain, true)
  g.gold = 25
  check("어디서든 기둥 세우기", R.raise(g, 1), true); check("간지 새김", g.hand[1] >= 0, true)
  check("정기 부족", R.raise(g, 1), false); check("복 부족", R.reroll(g, 1), false)

  -- 저절로 낫기: 싸우는 중에도 조금씩, 3초 동안 안 맞으면 더 빨리
  g.x, g.y = M.world(g.island, 1000, 300); g.scan, g.hp, g.calm = 0, 1, 0
  R.step(g, .5, 0, 0); local slow = g.hp - 1
  g.hp, g.calm = 1, 5; R.step(g, .5, 0, 0)
  check("싸우는 중 회복", slow > 0, true); check("쉴 때 4배", math.floor((g.hp - 1) / slow + .5), 4)

  -- 쓰러지면 들른 쉼터에서 깨어나고, 쏟은 정기는 되찾는다
  local rest = M.safe[2][2]
  g.island = 2
  g.x, g.y, g.pouch = rest.x, rest.y, 0; R.step(g, 1 / 60, 0, 0)
  local b = g.bosses[2]
  g.x, g.y, g.pouch, g.hp, g.scan, g.level = b.x, b.y, 3, .1, 0, 1
  for _ = 1, 600 do R.step(g, 1 / 60, 0, 0); if g.down > 0 then break end end
  check("쏟음", g.spill, 3); check("호리병 0", g.pouch, 0)
  for _ = 1, 120 do R.step(g, 1 / 60, 0, 0) end
  check("쉼터에서 깨어남", M.safeAt(g.island, g.x, g.y), rest)
  local gold = g.gold
  g.spillX, g.spillY = g.x, g.y; R.step(g, 1 / 60, 0, 0)
  check("되찾음", g.gold - gold, 3)
  check("기둥 없으면 자리비움 0", R.offline(R.new(0, rng(1)), 9999), 0)
  check("자리비움 상한", R.offline(g, 1e9), R.offline(g, 8 * 3600))

  -- 다섯 신수를 모두 먹으면 다음 운

  local n = R.new(0, rng(3))
  n.level = 90; R.refresh(n)
  for i = 1, 5 do
    n.island = i
    n.x, n.y, n.scan, n.hp = n.bosses[i].x - 80, n.bosses[i].y, 0, n.stats.hp
    for _ = 1, 600 do R.step(n, 1 / 60, 0, 0); if n.beaten[i] == 1 or n.era > 1 then break end end
  end
  check("다음 운", n.era, 2); check("대운 카드", #n.choices, 3)
  R.chooseFortune(n, 1); R.step(n, 1 / 60, 0, 0)
  check("새 들판에서 이어짐", n.pending == 0 and n.island == n.home and n.x == 0 and n.bosses[1].dead == 0, true)

  -- 자동 사냥꾼: 지금 힘에 맞는 가까운 상대를 찾아다닌다. 다치면 물러나 저절로 낫는다
  local s = R.new(2, rng(20261228))
  local dt, log, falls, back, bosses = 1 / 30, {}, 0, false, 0
  for tick = 1, 60 * 60 * 30 do
    local tx, ty, at = s.x, s.y, s.island
    if s.hp < s.stats.hp * .35 then back = true elseif s.hp > s.stats.hp * .9 then back = false end
    if back then tx, ty = s.restX, s.restY; if s.restAt ~= s.island then tx, ty = 0, 0 end
    else
      if tick % 30 == 1 or not s.goal or s.goal.dead > 0 then
        local best, score
        for _, e in ipairs(s.enemies) do
          if e.dead <= 0 and s.stats.hp / e.atk > (e.kind == "wild" and 14 or 16) and e.maxHp / s.stats.atk < (e.kind == "wild" and 8 or 45) then
            local way = e.dir == s.island and ((e.x - s.x) ^ 2 + (e.y - s.y) ^ 2) ^ .5 or (e.x ^ 2 + e.y ^ 2) ^ .5 + (s.x ^ 2 + s.y ^ 2) ^ .5 + 600
            local v = e.exp / (way / 280 + e.hp / s.stats.atk * .3 + .5)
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
    if mx * mx + my * my < 50 ^ 2 then mx, my = 0, 0 end
    R.step(s, dt, mx, my)
    for _, ev in ipairs(s.events) do
      if ev.kind == "down" then falls = falls + 1 end
      if ev.kind == "boss" then bosses = bosses + 1; log[#log + 1] = ("신수%d %d분"):format(bosses, tick / 1800) end
    end
    clear(s)
    if s.pending > 0 then R.chooseFortune(s, 1); s.goal = nil end
    if tick % 60 == 0 then
      local pick
      for i = 1, 4 do if R.canRaise(s, i) and (not pick or s.pillars[i] < s.pillars[pick]) then pick = i end end
      if pick then R.raise(s, pick) end
    end
    if tick == 9000 or tick == 27000 or tick == 54000 or tick == 108000 then
      log[#log + 1] = ("%d분 Lv%d 기둥%d"):format(tick / 1800, s.level, R.pillarSum(s))
    end
  end
  print("모의 흡수 목화토금수: " .. table.concat(s.absorb, " ") .. (" / 공격 %.0f 체력 %.0f 받는 피해 %.0f%% 치명 %.1f배 속도 %.2f배"):format(s.stats.atk, s.stats.hp, s.stats.guard * 100, s.stats.critDamage, s.stats.haste))
  print("모의 사냥: " .. table.concat(log, " / ") .. (" / 쓰러짐 %d번, %d번째 운"):format(falls, s.era))
  check("1시간 안에 신수", bosses > 0, true)
  check("체력 정상", s.hp == s.hp and s.hp <= s.stats.hp, true)

  -- 저장 왕복
  local b, time = Save.decode(Save.encode(s, 1234))
  check("저장 시각", time, 1234); check("저장 정기", b.gold, s.gold); check("저장 호리병", b.pouch, s.pouch); check("저장 위치", b.x, s.x)
  for _, k in ipairs({ "hand", "pillars", "charms", "equip", "beaten", "absorb", "natal", "eaten", "fortunes" }) do
    check("저장 " .. k, table.concat(b[k], ","), table.concat(s[k], ","))
  end
  check("깨진 저장", Save.decode("abc"), nil)
  check("항목 빠진 저장", Save.decode("version=1\nanimal=3\n").hand[1], -1)
  local old = Save.decode("version=1\nanimal=3\ngold=5\npouch=7\nx=2000\nbeaten=1,0,1,0\n")
  check("옛 저장 신수", table.concat(old.beaten, ","), "1,0,0,1,0"); check("옛 저장 정기", old.gold, 12); check("옛 저장 자리", old.x, 0); check("옛 저장 섬", old.island, 1); check("옛 저장 사주 없음", old.born, 0)
end
