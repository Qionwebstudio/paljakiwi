-- 스킬 쿨타임(2027-01-02 사용자 결정 "스킬마다 쿨타임, 센 스킬일수록 길게, 평균 3~4초"). 전에는 5대마다 하나씩 차례로 나갔다. 순수 Lua.
--   · 스킬마다 쿨타임이 따로 돈다. 다 돈 스킬이 있으면 다음 한 대가 평타 대신 그 스킬이 된다(여럿이면 가장 오래 기다린 것부터).
--   · 쿨타임은 스킬이 센 만큼 길다: 한 대가 묵직한 동물(호랑이·용)일수록, 뒤에 배우는 스킬일수록, 여럿을 때리거나 오래 남는 스킬일수록 길다.
--     한 마리에게 주는 피해로 어림하면 공격력의 100%마다 1초쯤이다. 강화해서 세져도 쿨타임은 그대로다.
--   · 오래 남는 효과(방패·꽃밭·불길 …)는 다 끝나고 1초 뒤에야 다시 쓸 수 있다(늘 켜져 있지 않게).
--   · 대장이든 소환 동물이든 쿨타임과 배율이 같다. 새로 내보낸 동물은 쿨타임이 한 번 찬 뒤부터 쓴다(바꿔 끼우며 계속 쓰지 못하게).
return function(R)
  local max, floor, ceil = math.max, math.floor, math.ceil
  R.SKILL_COOL = 1.59                                 -- 쿨타임 = 공격 간격 × 이 값 × 스킬 배율 × 무게, 공격 간격의 배수로 맞춘다(보이는 숫자대로 나가게). 공격을 10% 늦춘 뒤에도 평균 3~4초이게 1.8에서 줄임
  R.SKILL_LOAD = { 1, 1.15, 1.3 }                     -- 무게: 1 한 마리만 · 2 여럿 또는 덤이 있음 · 3 못 움직이게 하거나 오래 남음
  R.SKILL_REST = 1                                    -- 오래 남는 효과가 끝난 뒤 쉬는 초
  -- 동물마다 스킬 1~6번(R.MOVES 차례)의 무게
  R.SKILL_KIND = { [0] = "123322", "323223", "122323", "123222", "232333", "223223", "223232", "123223", "223212", "213212", "233233", "222223" }
  local LAST = {                                      -- 오래 남는 스킬: [동물][스킬 번호] = 남는 초
    [0] = { [4] = R.CHEER_TIME }, [1] = { [3] = R.ROCK_TIME }, [3] = { [3] = R.BLOOM_TIME }, [4] = { [4] = R.LINGER_TIME, [6] = R.LINGER_TIME }, [5] = { [3] = R.SUN_TIME },
    [6] = { [3] = R.FIRE_TIME, [5] = R.FIRE_TIME }, [8] = { [3] = R.IRON_TIME }, [10] = { [3] = R.DOOR_TIME }, [11] = { [6] = R.LINGER_TIME },
  }
  function R.skillLast(a, move) return LAST[a] and LAST[a][move] or 0 end
  -- 대장일 때의 공격 간격 = 스킬 한 대의 세기(소환 동물의 스킬도 이 세기로 때린다. 쿨타임이 같으니 세기도 같아야 초당 피해가 맞는다)
  function R.skillGap(a, t) return (R.isFar(a, t) and R.FAR_COOL or R.BITE_COOL) * (R.PACE[a] or 1) * R.tempo(a, t) end
  local memo = {}
  -- 동물 a(0~11, 12부터 신수)의 등급 t, k번째 스킬(1~3)의 쿨타임(초). 계절 동물은 늘 켜진 버프라 없다(nil)
  function R.skillCool(a, t, k)
    local key = a * 100 + t * 10 + k
    if memo[key] == nil then
      local h, v = R.holyOf(a), false
      local s, gap = h and R.HOLY[h].skills[k], R.skillGap(a, t)
      if h and not s.buff then
        v = gap * floor(R.SKILL_COOL * s.power * R.SKILL_LOAD[s.sure and 3 or (s.wide or s.burn or s.heal or s.slow) and 2 or 1] + .5)
      elseif not h and R.KIT[t][k] then
        local move = R.KIT[t][k]
        local n, last = R.SKILL_COOL * R.SKILL_POWER[k] * R.SKILL_LOAD[tonumber(R.SKILL_KIND[a]:sub(move, move))], R.skillLast(a, move)
        v = gap * max(floor(n + .5), last > 0 and ceil((last + R.SKILL_REST) / gap) or 0)
      end
      memo[key] = v
    end
    return memo[key] or nil
  end
  -- 그 자리 동물의 남은 쿨타임 표. u = 대장이면 g, 소환 동물이면 그 부하
  function R.skillCools(g, u, slot)
    local a, t = g.team[slot], max(1, R.slotGrade(g, slot))
    if u.cdOf ~= a * 10 + t then
      u.cdOf, u.cds = a * 10 + t, u.cds or {}
      for k = 1, 3 do u.cds[k] = R.skillCool(a, t, k) or 0 end
    end
    return u.cds, a, t
  end
  function R.skillTick(g, dt)                         -- 공격 간격과 같은 빠르기로 돈다(소환 동물은 응원·눈보라로 빨라진 만큼 빨리)
    local c = R.skillCools(g, g, 1)
    for k = 1, 3 do c[k] = max(-60, c[k] - dt * g.stats.haste) end
    dt = dt * g.stats.haste * g.stats.palHaste * (g.cheer or 1)
    for i = 1, #g.pals do
      local p = g.pals[i]
      c = R.skillCools(g, p, p.slot)
      for k = 1, 3 do c[k] = max(-60, c[k] - dt) end
    end
  end
  local buf = {}
  -- 이번 한 대에 쓸 스킬: 배율, 스킬 번호(1~6, 신수는 1~3). 다 돈 것이 없으면 nil
  function R.nextSkill(g, u, slot)
    local c, a, t = R.skillCools(g, u, slot)
    local h, best = R.holyOf(a), nil
    R.skills(t, R.slotLevel(g, slot), buf)
    local near = (slot == 1 and R.skillGap(a, t) or R.palCool(g, slot)) * .3      -- 거의 다 돈 것은 지금 쓴다(쏜 것이 날아가는 시간 때문에 한 대씩 밀리지 않게)
    for k = 1, 3 do if buf[k] >= 0 and c[k] <= near and R.skillCool(a, t, k) and (not best or c[k] < c[best]) then best = k end end
    if not best then return nil end
    c[best] = R.skillCool(a, t, best) * (slot > 1 and g.stats.palCut or 1)
    if h then return R.holyPower(h, best, buf[best]), best end
    return R.skillPower(best, buf[best]), R.KIT[t][best]      -- 등급마다 다른 스킬(style2.lua)
  end
  -- 평타만 칠 때에 견준 초당 피해(전투력 계산용): 스킬마다 쿨타임에 한 번 평타 하나를 대신한다
  function R.skillAverage(g, slot)
    local a, t = g.team[slot], max(1, R.slotGrade(g, slot))
    local h, full = R.holyOf(a), R.skillGap(a, t)
    local own, out = slot == 1 and full or R.palCool(g, slot), 1
    R.skills(t, R.slotLevel(g, slot), buf)
    for k = 1, 3 do
      local cool = buf[k] >= 0 and R.skillCool(a, t, k)
      if cool then
        local p = (h and R.holyPower(h, k, buf[k]) or R.skillPower(k, buf[k])) * (slot > 1 and g.stats.palSkill or 1)
        out = out + (p * full - own) / (cool * (slot > 1 and g.stats.palCut or 1))
      end
    end
    return out
  end
  -- 연습·시험용: k번째 스킬만 바로 나가게 하고 나머지는 막는다(k = 0이면 모두 막아 평타만)
  function R.skillCue(g, k, u, slot)
    local c = R.skillCools(g, u or g, slot or 1)
    for i = 1, 3 do c[i] = i == k and 0 or 9 end
  end
end
