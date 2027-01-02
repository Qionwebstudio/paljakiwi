-- 왕·영수만의 스킬(2027-01-01 사용자 요청 "성체·왕·영수 스킬을 모두 다르게"). 동물마다 여섯: 1 성체 · 4 2 왕 · 5 6 3 영수(R.KIT).
-- 1·2·3번은 style.lua, 여기는 4(왕)·5·6(영수). 동물의 특징(흡혈·치유·달린 힘·젖음 …)은 새 스킬에도 그대로 붙는다. 순수 규칙만. 모습은 src/view/skillfx2.lua
-- 세기 기준: 한 상대만이면 배율 × 1.2, 둘레까지면 본체 × 1 + 둘레 × .5~.6, 남는 것은 본체 × .7 + 4초 동안 나눠서. 수치는 모두 임시
return function(R, strike, emit, S)
  local min, max, sqrt, cos, sin, pi = math.min, math.max, math.sqrt, math.cos, math.sin, math.pi
  local heal, field, others, within, ahead, aim, share, shove, combo, heavy = S.heal, S.field, S.others, S.within, S.ahead, S.aim, S.share, S.shove, S.combo, S.heavy
  R.KIT = { {}, { 1 }, { 4, 2 }, { 5, 6, 3 } }          -- 등급마다 쓰는 스킬(차례대로 10·20·30레벨에 열림)
  for a, list in pairs({
    [0] = { { "찍찍 응원", "때리면서 응원해요. 4초 동안 부하들의 공격이 빨라져요" }, { "소나기", "비를 쏟아 넓은 곳을 모두 때리고 잠깐 느리게 해요" }, { "쥐 떼", "쥐들이 달려 나가 가까운 몬스터 다섯까지 물어요" } },
    { { "바위 던지기", "큰 바위를 던져요. 떨어진 자리 둘레까지 함께 아파요" }, { "밭 갈기", "앞으로 한 줄을 갈아엎어 모두 때리고 2초 동안 느리게 해요" }, { "큰 지진", "땅이 세 번 흔들려요. 한 번 흔들릴 때마다 더 넓게 퍼져요" } },
    { { "산울림 포효", "크게 울부짖어 둘레를 모두 때리고 잠깐 얼어붙게 해요" }, { "대나무 숲", "몬스터 발밑에서 대나무가 솟아 둘레까지 함께 찔러요" }, { "달밤 덮치기", "한 마리를 덮쳐 꼭 치명타! 체력도 세 배로 되찾아요" } },
    { { "민들레 씨앗", "씨앗이 다섯까지 날아가요. 맞힐 때마다 체력도 차요" }, { "나비 떼", "나비들이 우르르 모여들어 둘레까지 때리고 체력을 많이 채워요" }, { "꽃비", "큰 꽃 다섯 송이가 하늘에서 쏟아져 그 자리를 때려요" } },
    { { "모래 늪", "4초 동안 늪이 남아요. 밟은 몬스터는 느려지고 계속 아파요" }, { "산 떨어뜨리기", "큰 산을 떨어뜨려 넓게 때리고 잠깐 못 움직이게 해요" }, { "지진", "4초 동안 둘레의 땅이 갈라지고 돌이 솟아 가까운 몬스터를 때려요" } },
    { { "불기둥", "불기둥이 솟아요. 불이 붙어서 그 뒤로도 계속 아파요" }, { "불비늘", "앞으로 불비늘을 흩뿌려 넓게 태워요" }, { "열 폭발", "그동안 모은 열을 한꺼번에 펑! 오래 싸웠을수록 세져요" } },
    { { "불발굽 짓밟기", "발을 쿵쿵 굴러 둘레를 모두 때리고 발밑에 불을 남겨요" }, { "불길 한 바퀴", "불길이 나를 둥글게 둘러싸요. 다가온 몬스터가 계속 아파요" }, { "별똥별", "몬스터 셋에게 별똥별이 떨어지고 그 자리에 불이 남아요" } },
    { { "돌바퀴 굴리기", "등의 소용돌이 돌들이 바퀴처럼 굴러가 한 줄을 때리고 앞으로 밀어내요" }, { "바위 비", "바위 다섯 개가 하늘에서 쏟아져 그 자리를 때려요" }, { "자장가", "둘레 몬스터가 1.5초 동안 잠들어요. 자는 동안 공격하지 못해요" } },
    { { "구름 타고 쿵", "구름을 타고 뛰어올라 내려찍어요. 둘레까지 함께 아파요" }, { "분신술", "분신들과 함께 한 마리를 네 번 연달아 때려요" }, { "금종 비", "작은 금종이 넓게 쏟아져 그 안의 몬스터를 모두 때려요" } },
    { { "깃털 폭풍", "깃털 칼이 사방으로 날아가 둘레를 모두 때려요" }, { "표창 난사", "한 마리에게 별 표창 일곱 개를 번개처럼 던져요" }, { "황금 알", "황금 알을 놓아요. 잠시 뒤 펑 터져 둘레까지 크게 아파요" } },
    { { "뼈다귀 던지기", "뼈다귀가 날아갔다 돌아와요. 한 줄을 두 번 때려요" }, { "땅굴 기습", "땅속으로 파고들어 꼭 치명타! 1초 동안 못 움직이게 해요" }, { "멍멍 호통", "크게 짖어 둘레를 멀리 쫓아내고 돌방패도 하나 들어요" } },
    { { "물풍선", "물풍선이 펑! 둘레까지 적셔요. 젖으면 부하 공격이 더 아파요" }, { "얼음 파티", "둘레를 얼음으로 뒤덮어 모두 적시고 2초 동안 느리게 해요" }, { "용오름", "물기둥이 4초 동안 남아 안에 있는 몬스터를 계속 때려요" } },
  }) do for k = 1, 3 do R.MOVES[a][k + 3] = list[k] end end
  R.CHEER, R.CHEER_TIME = { 1.3, 1.1 }, 4               -- 쥐의 응원: 부하 공격속도(대장 쥐, 부하 쥐), 초
  R.SLEEP = 1.5                                         -- 양의 자장가: 잠드는 초(우두머리·신수는 느려지기만)
  R.LINGER, R.LINGER_TIME = .065, 4                     -- 모래 늪·지진·용오름: .5초마다 스킬 배율의 이만큼, 남는 초

  -- 잠시 뒤 떨어지거나 터지는 것. main = 때린 상대, side = 둘레 배율, fn = 맞은 상대마다 할 일, test = 둘레 대신 쓸 범위
  local function bomb(g, kind, e, x, y, r, t, main, side, el, palAtk, o)
    local list = g.bombs
    if #list >= 40 then table.remove(list, 1) end
    local b = o or {}
    b.kind, b.e, b.x, b.y, b.r, b.t, b.life, b.main, b.side, b.el, b.atk, b.island = kind, e, x, y, r, t, t, main, side, el, palAtk, g.island
    b.sure, b.fromX, b.fromY, b.small = b.sure or g.dawnHit, b.fromX or g.x, b.fromY or g.y, palAtk ~= nil
    list[#list + 1] = b
  end
  function S.bombs(g, dt)
    local list = g.bombs
    for i = #list, 1, -1 do
      local b = list[i]
      b.t = b.t - dt
      if b.island ~= g.island then table.remove(list, i)
      elseif b.t <= 0 then
        table.remove(list, i)
        emit(g, "boom", b.x, b.y, b)
        local e = b.e
        if e and e.dead <= 0 and e.dir == g.island then
          if b.fn then b.fn(e) end
          strike(g, e, b.main, b.el, b.atk, b.sure)
        end
        others(g, e, b.test or within(b.x, b.y, b.r), function(o) if b.fn then b.fn(o) end; strike(g, o, b.side, b.el, b.atk, b.sure) end)
        if b.after then b.after() end
      end
    end
  end
  local function stop(o, t) if heavy(o) then o.slow = max(o.slow or 0, t) else o.root = max(o.root or 0, t) end end
  local function slow(o, t) o.slow = max(o.slow or 0, t) end
  local function fan(fx, fy, dx, dy, r)                 -- 부채꼴 120도
    return function(o)
      local px, py = o.x - fx, o.y - fy
      local q = sqrt(px * px + py * py)
      return q < r + o.size * .25 and px * dx + py * dy > .5 * q
    end
  end
  local function rain(g, kind, e, main, side, el, palAtk)      -- 다섯이 차례로: 셋은 때린 상대, 둘은 옆
    for i = 0, 4 do
      local a = i * 2.5
      local r = i % 2 == 0 and 14 or 70
      bomb(g, kind, i % 2 == 0 and e or nil, e.x + cos(a) * r, e.y + sin(a) * r * .6, 84, .22 + i * .1, main, side, el, palAtk)
    end
  end
  local function linger(g, kind, x, y, r, power, el, palAtk, follow)      -- 남아서 계속 아픈 것(S.step이 때린다)
    field(g, kind, x, y, r, R.LINGER_TIME, power * R.LINGER)
    local f = g.fields[#g.fields]
    f.el, f.atk, f.follow = el, palAtk or g.stats.atk * R.skyRate(g, g.animal), follow
  end

  -- p = 스킬 배율(달린 힘·열까지 곱한 것)
  local N = {}
  N[0] = function(g, u, e, k, p, el, palAtk)
    local x, y = e.x, e.y
    if k == 4 then                                      -- 응원
      g.cheer, g.cheerT = R.CHEER[share(palAtk)], R.CHEER_TIME
      strike(g, e, p, el, palAtk)
    elseif k == 5 then
      slow(e, 1.2); strike(g, e, p, el, palAtk)
      others(g, e, within(x, y, 190), function(o) slow(o, 1.2); strike(g, o, p * .55, el, palAtk) end)
    else
      local left = 4
      combo(g, e, 2, p * .5, el, palAtk)
      others(g, e, within(x, y, 240), function(o) if left > 0 then left = left - 1; strike(g, o, p * .5, el, palAtk) end end)
    end
  end
  N[1] = function(g, u, e, k, p, el, palAtk)
    local fx, fy, dx, dy = aim(g, u, e, palAtk)
    if k == 4 then bomb(g, "rock", e, e.x, e.y, 120, .3, p * 1.1, p * .6, el, palAtk, { fromX = fx, fromY = fy })
    elseif k == 5 then
      slow(e, 2); strike(g, e, p, el, palAtk)
      others(g, e, ahead(fx, fy, dx, dy, 360, 60), function(o) slow(o, 2); strike(g, o, p * .55, el, palAtk) end)
    else for i = 0, 2 do bomb(g, "quake", e, g.x, g.y, 130 + i * 80, .02 + i * .28, p * .4, p * .3, el, palAtk) end end
  end
  N[2] = function(g, u, e, k, p, el, palAtk)
    local function drink(dealt, x) if dealt then heal(g, min(dealt * R.LEECH, g.stats.hp * R.LEECH_MAX[share(palAtk)]) * x) end end
    local x, y = e.x, e.y
    if k == 6 then drink(strike(g, e, p, el, palAtk, true), 3); return end
    if k == 4 then stop(e, .8) end
    drink(strike(g, e, p, el, palAtk), 1)
    others(g, e, k == 4 and within(g.x, g.y, 200) or within(x, y, 170), function(o) if k == 4 and o.angry > 0 then stop(o, .8) end; drink(strike(g, o, p * .55, el, palAtk), .3) end)
  end
  N[3] = function(g, u, e, k, p, el, palAtk)
    local mend = g.stats.hp * R.MEND[share(palAtk)]
    heal(g, mend * (k == 5 and 3 or 1))
    if k == 4 then
      local left, x, y = 4, e.x, e.y
      strike(g, e, p, el, palAtk)
      others(g, e, within(x, y, 220), function(o) if left > 0 then left = left - 1; heal(g, mend * .5); strike(g, o, p * .5, el, palAtk) end end)
    elseif k == 5 then bomb(g, "moon", e, e.x, e.y, 150, .34, p, p * .6, el, palAtk)
    else rain(g, "carrot", e, p * .38, p * .35, el, palAtk) end
  end
  N[4] = function(g, u, e, k, p, el, palAtk)
    if k == 5 then bomb(g, "mountain", e, e.x, e.y, 190, .45, p * 1.1, p * .6, el, palAtk, { fn = function(o) stop(o, .8) end }); return end
    strike(g, e, p * .7, el, palAtk)
    if k == 4 then linger(g, "sand", e.x, e.y, 130, p, el, palAtk) else linger(g, "tremor", g.x, g.y, 165, p, el, palAtk, true) end
  end
  N[5] = function(g, u, e, k, p, el, palAtk, raw)
    u.flameT = .75
    local x, y = e.x, e.y
    if k == 4 then
      local dealt, rel = strike(g, e, p * .75, el, palAtk)
      if dealt and e.dead <= 0 then e.venom, e.venomRel, e.venomT = (e.venom or 0) + dealt * .6, rel, e.venomT or R.VENOM_TICK end
    elseif k == 5 then
      local fx, fy, dx, dy = aim(g, u, e, palAtk)
      strike(g, e, p, el, palAtk)
      others(g, e, fan(fx, fy, dx, dy, 230), function(o) strike(g, o, p * .6, el, palAtk) end)
    else                                                -- 모은 열을 한꺼번에: 다 달궈졌으면 1.6배, 쓰고 나면 열이 반으로
      p = raw * (.7 + .9 * (u.heat or 0))
      u.heat = (u.heat or 0) * .5
      strike(g, e, p, el, palAtk)
      others(g, e, within(x, y, 180), function(o) strike(g, o, p * .5, el, palAtk) end)
    end
  end
  N[6] = function(g, u, e, k, p, el, palAtk)
    local atk = palAtk or nil
    local function flame(x, y, r, life, power) field(g, "fire", x, y, r, life, power); g.fields[#g.fields].atk = atk end
    if k == 6 then
      local left = 2
      local function star(o, t, main) bomb(g, "meteor", o, o.x, o.y, 90, t, main, p * .3, el, palAtk, { after = function() flame(o.x, o.y, 60, 1.8, R.FIRE_POWER) end }) end
      star(e, .3, p)
      others(g, e, within(e.x, e.y, 260), function(o) if left > 0 then left = left - 1; star(o, .54 - left * .12, p * .6) end end)
      return
    end
    strike(g, e, p, el, palAtk)
    if k == 4 then
      others(g, e, within(g.x, g.y, 170), function(o) strike(g, o, p * .6, el, palAtk) end)
      flame(g.x, g.y, 110, 1.6, R.FIRE_POWER)
    else for i = 0, 7 do flame(g.x + cos(i * pi / 4) * 130, g.y + sin(i * pi / 4) * 96, R.FIRE_R + 8, R.FIRE_TIME, R.FIRE_POWER * 1.5) end end
  end
  N[7] = function(g, u, e, k, p, el, palAtk)
    local fx, fy, dx, dy = aim(g, u, e, palAtk)
    if k == 5 then rain(g, "shard", e, p * .38, p * .35, el, palAtk)
    elseif k == 4 then                                  -- 아기 양 떼: 앞으로 밀며 지나간다
      local function nudge(o) if o.angry > 0 and (o.dazeCd or 0) <= 0 then shove(o, dx, dy, 90) end end
      strike(g, e, p, el, palAtk); nudge(e)
      others(g, e, ahead(fx, fy, dx, dy, 340, 70), function(o) strike(g, o, p * .6, el, palAtk); nudge(o) end)
    else                                                -- 자장가: 잠든 동안 못 움직이고 못 때린다
      local left = palAtk and 1 or 4
      local function lull(o) if heavy(o) then slow(o, R.SLEEP) elseif shove(o, 0, 0, 0, R.SLEEP, R.SLEEP + R.DAZE_REST) then o.sleep = R.SLEEP end end
      strike(g, e, p, el, palAtk); lull(e)
      others(g, e, within(g.x, g.y, 230), function(o) if left > 0 and o.angry > 0 then left = left - 1; lull(o) end end)
    end
  end
  N[8] = function(g, u, e, k, p, el, palAtk)
    local n, sure = share(palAtk), (u.count or 0) % R.SURE_EVERY == 0
    p = p * R.SURE
    if sure then
      if (g.iron or 0) < R.IRON_MAX[n] then g.iron = min(R.IRON_MAX[n], (g.iron or 0) + R.IRON[n]) end
      g.ironT = R.IRON_TIME
      if not palAtk then emit(g, "iron", g.x, g.y) end
    end
    if k == 4 then bomb(g, "cloud", e, e.x, e.y, 150, .32, p, p * .55, el, palAtk, { sure = sure or nil })
    elseif k == 5 then combo(g, e, 4, p * .3, el, palAtk, sure)
    else
      local x, y = e.x, e.y
      strike(g, e, p, el, palAtk, sure)
      others(g, e, within(x, y, 200), function(o) strike(g, o, p * .6, el, palAtk) end)
    end
  end
  N[9] = function(g, u, e, k, p, el, palAtk)
    if k == 5 then combo(g, e, 7, p * 1.2 / 7, el, palAtk)
    elseif k == 6 then bomb(g, "egg", e, e.x, e.y + 20, 180, .6, p * 1.1, p * .7, el, palAtk)
    else
      strike(g, e, p, el, palAtk)
      others(g, e, within(g.x, g.y, 220), function(o) strike(g, o, p * .6, el, palAtk) end)
    end
  end
  N[10] = function(g, u, e, k, p, el, palAtk)
    local fx, fy, dx, dy = aim(g, u, e, palAtk)
    if k == 4 then                                      -- 뼈다귀: 나가며 한 번, 돌아오며 한 번
      local line = ahead(fx, fy, dx, dy, 310, 46)
      strike(g, e, p * .6, el, palAtk)
      others(g, e, line, function(o) strike(g, o, p * .4, el, palAtk) end)
      bomb(g, "bone", e, e.x, e.y, 60, .5, p * .6, p * .4, el, palAtk, { test = line })
    elseif k == 5 then bomb(g, "burrow", e, e.x, e.y, 80, .4, p * .95, p * .4, el, palAtk, { sure = true, fromX = fx, fromY = fy, fn = function(o) stop(o, 1) end })
    else                                                -- 호통: 둘레를 쫓아내고 돌방패 하나
      g.wall = min(R.WALL_MAX, (g.wall or 0) + 1); emit(g, "wallUp", g.x, g.y, 1)
      local function chase(o)
        local x, y = o.x - g.x, o.y - g.y
        local d = max(1, sqrt(x * x + y * y))
        if o.angry > 0 and d < 220 and (o.dazeCd or 0) <= 0 then shove(o, x / d, y / d, (palAtk and 140 or 230) - min(d, 130)) end
      end
      strike(g, e, p, el, palAtk); chase(e)
      others(g, e, within(g.x, g.y, 210), function(o) strike(g, o, p * .55, el, palAtk); chase(o) end)
    end
  end
  N[11] = function(g, u, e, k, p, el, palAtk)
    local n = share(palAtk)
    local function wet(o) if o.dead <= 0 then o.wet, o.wetBy = max(o.wet or 0, R.WET_TIME), max((o.wet or 0) > 0 and o.wetBy or 1, R.WET[n]) end end
    if k == 4 then bomb(g, "balloon", e, e.x, e.y, 140, .32, p * 1.05, p * .6, el, palAtk, { fn = wet }); return end
    wet(e)
    if k == 5 then
      slow(e, 2); strike(g, e, p, el, palAtk)
      others(g, e, within(g.x, g.y, 220), function(o) wet(o); slow(o, 2); strike(g, o, p * .5, el, palAtk) end)
    else
      strike(g, e, p * .7, el, palAtk)
      linger(g, "spout", e.x, e.y, 105, p, el, palAtk)
    end
  end
  for a = 0, 11 do
    local old, new = S[a], N[a]
    S[a] = function(g, u, e, k, power, rate, el, palAtk)
      if not k or k < 4 then return old(g, u, e, k, power, rate, el, palAtk) end
      local p = power * rate
      if a == 5 then p = p * S.fireMult(g, u, palAtk) elseif a == 6 then p = p * S.ran(g, u, palAtk) end
      return new(g, u, e, k, p, el, palAtk, power * rate)
    end
  end
end
