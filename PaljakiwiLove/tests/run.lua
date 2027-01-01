-- 순수 규칙 시험. 실행: lovec PaljakiwiLove --test (tools/love/test.ps1)
local G = require("src.saju.ganji")
local S = require("src.saju.saju")

return function()
  local pass, fail = 0, 0
  local function check(name, got, want)
    if got == want then pass = pass + 1
    else fail = fail + 1; print(("실패: %s → %s (기대 %s)"):format(name, tostring(got), tostring(want))) end
  end

  -- 간지
  check("甲子", G.name(0), "甲子")
  check("癸亥", G.name(59), "癸亥")
  for card = 0, 59 do
    check("index 왕복 " .. card, G.index(G.stem(card), G.branch(card)), card)
    local f = G.flip(card)
    check("flip 공명 유지 " .. card, G.resonates(f), G.resonates(card))
    check("flip 음양 반전 " .. card, G.isYang(f), not G.isYang(card))
    check("flip 두 번 " .. card, G.flip(f), card)
  end
  check("壬子 공명", G.resonates(G.index(8, 0)), true)
  check("子午 충", G.clash(0, 6), true)
  check("辰辰 자형", G.selfPunish(4, 16), true)
  check("子子 자형 아님", G.selfPunish(0, 12), false)
  check("申子辰 삼합", G.combo({ G.index(0, 8), G.index(0, 0), G.index(0, 4), 1 }), 3)
  check("寅卯辰 방합", G.combo({ G.index(0, 2), G.index(1, 3), G.index(0, 4), 0 }), 4)
  local seq, k = { 5, 17, 42, 59 }, 0
  local hand = G.deal(function(n) k = k + 1; return seq[k] end)
  check("deal 주입", table.concat(hand, ","), "5,17,42,59")

  -- 날짜
  check("1900-01-01", S.daysFromCivil(1900, 1, 1), -25567)
  check("2024년 2월", S.daysIn(2024, 2), 29)
  check("1900년 2월", S.daysIn(1900, 2), 28)

  -- 사주 네 기둥
  local p = S.pillars(1984, 6, 1, -1)
  check("1984 甲子년", G.name(p[1]), "甲子")
  check("시 모름", p[4], -1)
  check("2000-01-01 戊午일", G.name(S.pillars(2000, 1, 1, 6)[3]), "戊午")
  check("2000-01-01 입춘 전 己卯년", G.name(S.pillars(2000, 1, 1, 6)[1]), "己卯")
  check("2000-01-01 丙子월", G.name(S.pillars(2000, 1, 1, 6)[2]), "丙子")
  check("2000-01-01 午시 戊午시", G.name(S.pillars(2000, 1, 1, 6)[4]), "戊午")
  check("1996-12-07 축시 亥월", G.branch(S.pillars(1996, 12, 7, 1)[2]), 11)
  check("1996-12-07 오시 子월", G.branch(S.pillars(1996, 12, 7, 6)[2]), 0)
  check("쥐띠 친구", table.concat(S.friends(0), ","), "8,4,1")

  -- 만세력: 연주는 입춘 시각에, 월주는 절기에, 일주는 60일마다
  check("2024-01-01 甲子일", G.name(S.pillars(2024, 1, 1, 6)[3]), "甲子"); check("2000-01-07 甲子일", G.name(S.pillars(2000, 1, 7, 6)[3]), "甲子")
  check("2024-02-04 입춘(17:27) 전 신시 癸卯년", G.name(S.pillars(2024, 2, 4, 8)[1]), "癸卯"); check("입춘 뒤 유시 甲辰년 丙寅월", G.name(S.pillars(2024, 2, 4, 9)[1]) .. G.name(S.pillars(2024, 2, 4, 9)[2]), "甲辰丙寅")
  check("2025 입춘(2-03 23:10) 앞뒤", G.name(S.pillars(2025, 2, 3, 9)[1]) .. G.name(S.pillars(2025, 2, 4, 1)[1]), "甲辰乙巳")
  -- 내 사주 풀이 · 오늘의 운세
  do
    local D = require("src.saju.daily")
    local function wide(s) local n = 0; for c in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do n = n + (#c >= 3 and 32 or 16) end return n end      -- 본문 글꼴 32px에서의 너비
    local p94 = S.pillars(1994, 6, 15, 4)
    local r = D.read(p94); check("壬일간 = 큰 바다", r.who .. "/" .. r.nick, "끝없는 큰 바다/자유로운 모험가"); check("개띠 단짝", r.friends, "호랑이 · 말 · 토끼")
    check("별: 壬申일 甲戌년(역마 申 · 화개 없음)", table.concat(D.stars({ G.index(0, 10), G.index(6, 6), G.index(8, 8), G.index(0, 4) }), ","), "horse,canopy")
    check("壬辰일 甲子년 丁卯월: 귀인 卯 · 괴강 · 화개 辰", table.concat(D.stars({ 0, G.index(3, 3), G.index(8, 4), -1 }), ","), "noble,chief,canopy")
    check("십신: 壬이 甲 식신 · 丁 정재 · 戊 편관 · 壬 비견", D.god(8, 0) .. D.god(8, 3) .. D.god(8, 4) .. D.god(8, 8), "3671")
    check("지지 사이", D.bond(0, 1) .. " " .. D.bond(0, 6) .. " " .. D.bond(0, 4) .. " " .. D.bond(0, 0) .. " " .. D.bond(0, 9) .. " " .. D.bond(0, 2), "pair clash trio same peach horse")
    local a, b = D.fortune(p94, 2027, 1, 1), D.fortune(p94, 2027, 1, 1)
    check("같은 날은 같은 운세", table.concat(a.lines, "/"), table.concat(b.lines, "/")); check("일진은 만세력의 일주", a.card, S.pillars(2027, 1, 1, 6)[3]); check("운세는 셋만", #a.lines .. #D.AREAS, "33")
    local bad, long, count, all, first, story, most = 0, 0, { 0, 0, 0 }, {}, {}, {}, 0
    local function wrap(s, room)                     -- 낱말 단위로 접었을 때의 줄 수(화면의 printf와 같게)
      local lines, at = 1, 0
      for word in s:gmatch("%S+") do
        local w = wide(word)
        if at > 0 and at + 16 + w > room then lines, at = lines + 1, w else at = at + (at > 0 and 16 or 0) + w end
      end
      return lines
    end
    for me = 0, 59 do for d = 0, 59 do
      local f = D.fortune({ me, (me * 7) % 60, me, -1 }, 2027, 1, 1 + d)
      local w = wrap(f.story, 600); most = math.max(most, w); if not f.title or f.total < 1 or f.total > 5 then bad = bad + 1 end
      story[f.title .. f.story] = true
      for k = 1, 3 do
        local n = f.stars[k]; if n < 1 or n > 5 or not f.lines[k] then bad = bad + 1 end
        if wrap(f.lines[k], 600) > 3 then long = long + 1; print(f.lines[k]) end
        first[f.lines[k]:match("^(.-[.!]) ") or "?"] = true; all[f.lines[k]] = true; local tier = n <= 2 and 1 or n == 3 and 2 or 3; count[tier] = count[tier] + 1
      end
    end end
    check("모든 일주 × 60일: 별 1~5, 글 빠짐없음", bad, 0); check("재물·연애·건강은 세 줄까지", long, 0); check("총운은 열한 줄까지", most <= 11, true); print("총운 가장 긴 것 " .. most .. "줄")
    local n, m, o = 0, 0, 0; for _ in pairs(first) do n = n + 1 end; for _ in pairs(all) do m = m + 1 end; for _ in pairs(story) do o = o + 1 end
    check("운세 첫 문장 36개가 모두 나옴", n, 36); print("운세 글 " .. m .. "가지 · 총운 " .. o .. "가지")
    print(("운세 별: 1~2개 %d%% · 3개 %d%% · 4~5개 %d%%"):format(count[1] / 108 + .5, count[2] / 108 + .5, count[3] / 108 + .5))
    local over = 0; for i = 1, 10 do local t = D.ME[i]; if wide(t[1]) > 1860 or wide(t[2]) > 556 or wide(t[3]) > 556 then over = over + 1 end end; check("내 사주 글이 줄을 안 넘침", over, 0)
  end

  require("tests.game")(check)

  print(("시험 %d개 통과, %d개 실패"):format(pass, fail))
  return fail
end
