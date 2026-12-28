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

  require("tests.game")(check)

  print(("시험 %d개 통과, %d개 실패"):format(pass, fail))
  return fail
end
