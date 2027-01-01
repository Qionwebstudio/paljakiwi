-- 오행별 공격 개성(2027-01-01 사용자 결정, 기획은 docs/CONCEPT.md "오행별 공격 개성"). 호랑이·토끼·뱀·말, 이어서 개·돼지·원숭이.
-- 동물마다 평타의 특징 하나와 스킬 셋(1 성체 · 2 왕 · 3 영수). 대장일 때가 온전하고 부하일 때는 작게 붙는다.
-- 순수 규칙만 있다. 모습은 src/view/skillfx.lua. 수치는 모두 임시(한 동물의 초당 피해는 서로 ±17% 안).
-- 목 = 체력을 되찾는다 · 화 = 공격이 세진다 · 토 = 땅으로 버틴다 · 금 = 무기와 갑옷 · 수 = 부하와 함께
return function(R, strike, emit)
  local min, max, sqrt = math.min, math.max, math.sqrt
  local S = {}
  -- 스킬 이름·한마디(동물 창). 아직 안 만든 동물은 이름 없이 "스킬 1·2·3"
  R.MOVES = {
    [2] = { { "깊은 발톱", "세게 + 체력 2배로" }, { "덩굴 상처", "3초간 때리면 회복" }, { "숲의 왕", "다칠수록 세게" } },
    [3] = { { "새순 화살", "세게 + 회복 3배" }, { "덩굴 화살", "세 발 + 느려짐" }, { "목련 꽃밭", "안에 서면 회복" } },
    [5] = { { "불덩이", "옆으로 옮겨붙음" }, { "불의 고리", "내 둘레를 모두" }, { "태양 숨결", "3초간 아주 세게" } },
    [6] = { { "꿰뚫는 돌진", "한 줄로 꿰뚫음" }, { "불칼 베기", "앞을 넓게" }, { "태양 수레", "넓은 불길이 남음" } },
    [8] = { { "금구슬 튕기기", "넷까지 튕김" }, { "금 방망이", "길어져 한 줄로" }, { "금종 울림", "둘레 + 아주 단단" } },
    [10] = { { "흙벽 세우기", "세게 + 벽 하나 더" }, { "파묻기", "2초간 발을 묶음" }, { "돌문", "막다가 터짐" } },
    [11] = { { "물벼락", "세게 + 느려짐" }, { "항아리 쏟기", "둘레가 모두 젖음" }, { "고래 물결", "한 줄로 꿰뚫음" } },
  }
  R.LEECH, R.LEECH_MAX = .08, { .01, .0025 }            -- 호랑이: 준 피해의 8%를 되찾되 한 대에 최대 체력의 1%(대장)·.25%(부하)까지
  R.WOUND, R.WOUND_TIME = .001, 3                       -- 덩굴 상처: 그 상대를 때릴 때마다 누구든 최대 체력의 .1%
  R.MEND = { .005, .0012 }                              -- 토끼: 쏠 때마다 최대 체력의 이만큼 회복(대장, 부하)
  R.BLOOM, R.BLOOM_TIME, R.BLOOM_R = { .008, .002 }, 5, 120      -- 목련 꽃밭: 안에 서 있으면 초당 회복
  R.HEAT, R.HEAT_PAL, R.HEAT_UP, R.HEAT_DOWN = { .75, 1.18 }, { .92, 1.1 }, 4, 6      -- 뱀: 식었을 때·다 달궈졌을 때 배율, 차오르는·식는 데 걸리는 초
  R.SUN, R.SUN_TIME = { 1.55, 1.25 }, 3                 -- 태양 숨결: 3초 동안 한도를 넘긴 배율
  R.CHARGE, R.CHARGE_FROM, R.CHARGE_FULL = { 1.2, .5 }, .4, 2    -- 말: 달린 시간만큼 첫 방에 더하는 배율(대장, 부하), 쌓이기 시작·다 차는 초
  R.FIRE_TIME, R.FIRE_TICK, R.FIRE_R, R.FIRE_GAP = 3, .5, 52, 46 -- 말이 지나온 자리의 불길: 남는 초, 아픈 간격, 반지름, 불길 사이
  R.FIRE_POWER = .12                                    -- 불길 한 번의 피해(평타의 배)

  R.SURE, R.SURE_EVERY = .92, 4                        -- 원숭이: 한 대의 세기, 몇 번째마다 꼭 치명타
  R.IRON, R.IRON_MAX, R.IRON_TIME = { .04, .01 }, { .2, .05 }, 6    -- 원숭이: 꼭 치명타마다 이만큼씩 덜 아프다(대장, 부하), 한도, 남는 초
  R.WALL_TIME, R.WALL_MAX = { 5, 16 }, 2                -- 개: 흙벽이 다시 서는 초(대장, 부하), 쌓아 둘 수 있는 벽
  R.BURY = 2                                            -- 파묻기: 발이 묶이는 초(우두머리·신수는 느려지기만)
  R.DOOR, R.DOOR_TIME, R.DOOR_R = { .12, .03 }, 5, 190  -- 돌문: 대신 맞는 양(최대 체력의 배), 서 있는 초, 터지는 반지름
  R.WET, R.WET_TIME = { 1.2, 1.06 }, 4                  -- 돼지: 젖은 상대가 부하에게 더 아픈 배율(대장, 부하), 마르는 초

  -- 되찾은 체력은 모았다가 한 번에 보인다(.5초마다)
  local function heal(g, v)
    v = min(v, g.stats.hp - g.hp)
    if v > 0 then g.hp, g.mend = g.hp + v, (g.mend or 0) + v end
  end
  S.heal = heal
  local function share(palAtk) return palAtk and 2 or 1 end
  -- 땅에 남는 것: kind "fire"(몬스터가 아픔) · "bloom"(내가 회복). 오래된 것부터 지운다
  local function field(g, kind, x, y, r, life, power)
    local list = g.fields
    if #list > 40 then table.remove(list, 1) end
    list[#list + 1] = { kind = kind, x = x, y = y, r = r, life = life, t = 0, power = power, island = g.island }
  end
  S.field = field
  local function others(g, e, test, fn)                 -- 가까운 상대 가운데 e 말고 test에 드는 것마다
    for i = 1, #g.near do
      local o = g.near[i]
      if o ~= e and o.dead <= 0 and o.kind ~= "box" and test(o) then fn(o) end
    end
  end
  local function within(x, y, r) return function(o) return (o.x - x) ^ 2 + (o.y - y) ^ 2 < (r + o.size * .25) ^ 2 end end
  S.fireMult = function(g, u, palAtk)                   -- 뱀의 지금 배율
    local n, h = share(palAtk), palAtk and R.HEAT_PAL or R.HEAT
    return (u.sun or 0) > 0 and R.SUN[n] or h[1] + (h[2] - h[1]) * (u.heat or 0)
  end

  S[2] = function(g, u, e, k, power, rate, el, palAtk)
    local mult = k and power * 1.2 * rate or rate
    if k == 3 then mult = mult * (1 + .8 * (1 - g.hp / g.stats.hp)) end
    local dealt = strike(g, e, mult, el, palAtk)
    if k == 2 and e.dead <= 0 then e.wound = R.WOUND_TIME end
    if dealt then heal(g, min(dealt * R.LEECH, g.stats.hp * R.LEECH_MAX[share(palAtk)]) * (k == 1 and 2 or 1)) end
  end
  S[3] = function(g, u, e, k, power, rate, el, palAtk)
    local n = share(palAtk)
    heal(g, g.stats.hp * R.MEND[n] * (k == 1 and 3 or 1))
    if k == 2 then                                      -- 세 발: 셋에게 하나씩, 모자라면 같은 상대에게
      local x, y, left = e.x, e.y, 2
      e.slow = max(e.slow or 0, 1)
      others(g, e, within(x, y, 170), function(o)
        if left > 0 then left, o.slow = left - 1, max(o.slow or 0, 1); emit(g, "vineShot", o.x, o.y, u, nil, o); strike(g, o, power * .42 * rate, el, palAtk) end
      end)
      for _ = 0, left do if e.dead <= 0 then strike(g, e, power * .42 * rate, el, palAtk) end end
      return
    end
    if k == 3 then field(g, "bloom", g.x, g.y, R.BLOOM_R, R.BLOOM_TIME, R.BLOOM[n]) end
    strike(g, e, k and power * (k == 3 and 1 or 1.2) * rate or rate, el, palAtk)
  end
  S[5] = function(g, u, e, k, power, rate, el, palAtk)
    u.flameT = .75
    local x, y, m = e.x, e.y, S.fireMult(g, u, palAtk) * rate
    if k == 3 then u.sun = R.SUN_TIME; strike(g, e, power * .5 * rate, el, palAtk); return end
    strike(g, e, k and power * m or m, el, palAtk)
    if k == 1 then                                      -- 옆 둘에게 옮겨붙는다
      local left = 2
      others(g, e, within(x, y, 150), function(o) if left > 0 then left = left - 1; emit(g, "leap", x, y, nil, nil, o); strike(g, o, power * .5 * m, el, palAtk) end end)
    elseif k == 2 then
      emit(g, "fireRing", g.x, g.y, 190)
      others(g, e, within(g.x, g.y, 190), function(o) strike(g, o, power * .7 * m, el, palAtk) end)
    end
  end
  S[6] = function(g, u, e, k, power, rate, el, palAtk)
    local n = share(palAtk)
    if g.charge and (not palAtk or u.charged ~= g.charged) then      -- 부하 말도 달려온 뒤 한 번만
      u.charged = g.charged; rate = rate * (1 + R.CHARGE[n] * g.charge)
    end
    local x, y = e.x, e.y
    local fx, fy = palAtk and u.x or g.x, palAtk and u.y or g.y
    local dx, dy = x - fx, y - fy
    local d = max(1, sqrt(dx * dx + dy * dy)); dx, dy = dx / d, dy / d
    strike(g, e, k and power * rate or rate, el, palAtk)
    if k == 1 then
      others(g, e, function(o)
        local px, py = o.x - fx, o.y - fy
        local along = px * dx + py * dy
        return along > 0 and along < 300 and math.abs(px * dy - py * dx) < 46 + o.size * .25
      end, function(o) strike(g, o, power * .7 * rate, el, palAtk) end)
      for s = 1, 5 do field(g, "fire", fx + dx * s * 56, fy + dy * s * 56, R.FIRE_R, R.FIRE_TIME * .6, R.FIRE_POWER) end
    elseif k == 2 then                                  -- 부채꼴 120도
      others(g, e, function(o)
        local px, py = o.x - fx, o.y - fy
        local q = sqrt(px * px + py * py)
        return q < 200 + o.size * .25 and px * dx + py * dy > .5 * q
      end, function(o) strike(g, o, power * .6 * rate, el, palAtk) end)
    elseif k == 3 then
      others(g, e, within(x, y, 160), function(o) strike(g, o, power * .5 * rate, el, palAtk) end)
      field(g, "fire", x, y, 130, R.FIRE_TIME, R.FIRE_POWER * 2)
    end
  end
  local function ahead(fx, fy, dx, dy, long, half)      -- 앞으로 뻗은 한 줄 안
    return function(o)
      local px, py = o.x - fx, o.y - fy
      local along = px * dx + py * dy
      return along > 0 and along < long and math.abs(px * dy - py * dx) < half + o.size * .25
    end
  end
  local function aim(g, u, e, palAtk)
    local fx, fy = palAtk and u.x or g.x, palAtk and u.y or g.y
    local dx, dy = e.x - fx, e.y - fy
    local d = max(1, sqrt(dx * dx + dy * dy))
    return fx, fy, dx / d, dy / d
  end
  S[8] = function(g, u, e, k, power, rate, el, palAtk)  -- 원숭이: 4번째는 꼭 치명타이고 그때마다 단단해진다
    local n, sure = share(palAtk), (u.count or 0) % R.SURE_EVERY == 0
    rate = rate * R.SURE
    if sure or k == 3 then
      local most = R.IRON_MAX[n]
      if (g.iron or 0) < most then g.iron = k == 3 and most or min(most, (g.iron or 0) + R.IRON[n]) end
      g.ironT = R.IRON_TIME
      if not palAtk then emit(g, "iron", g.x, g.y) end
    end
    local x, y = e.x, e.y
    local fx, fy, dx, dy = aim(g, u, e, palAtk)
    strike(g, e, k and power * rate or rate, el, palAtk, sure)
    if k == 1 then                                      -- 튕기는 금구슬: 맞은 상대에게서 다음 상대로
      local left, px, py = 3, x, y
      others(g, e, within(x, y, 190), function(o)
        if left > 0 then left = left - 1; emit(g, "orb", px, py, 3 - left, nil, o); px, py = o.x, o.y; strike(g, o, power * .5 * rate, el, palAtk) end
      end)
    elseif k == 2 then others(g, e, ahead(fx, fy, dx, dy, 330, 40), function(o) strike(g, o, power * .6 * rate, el, palAtk) end)
    elseif k == 3 then others(g, e, within(g.x, g.y, 200), function(o) strike(g, o, power * .6 * rate, el, palAtk) end) end
  end
  S[10] = function(g, u, e, k, power, rate, el, palAtk) -- 개: 흙벽은 S.step이 세운다
    local n = share(palAtk)
    strike(g, e, k and power * (k == 3 and .8 or 1.2) * rate or rate, el, palAtk)
    if k == 1 then g.wall = min(R.WALL_MAX, (g.wall or 0) + 1); emit(g, "wallUp", g.x, g.y)
    elseif k == 2 then
      local left = 2
      local function bury(o) if o.kind == "elite" or o.kind == "boss" then o.slow = max(o.slow or 0, R.BURY) else o.root = R.BURY end end
      if e.dead <= 0 then bury(e) end
      others(g, e, within(e.x, e.y, 150), function(o) if left > 0 and o.angry > 0 then left = left - 1; bury(o) end end)
    elseif k == 3 then                                  -- 돌문: 대신 맞고, 깨지거나 때가 되면 터진다
      g.door, g.doorMax, g.doorT = g.stats.hp * R.DOOR[n], g.stats.hp * R.DOOR[n], R.DOOR_TIME
      g.doorPower, g.doorAtk, g.doorEl = power * .6 * rate, palAtk, el
      emit(g, "wallUp", g.x, g.y)
    end
  end
  S[11] = function(g, u, e, k, power, rate, el, palAtk) -- 돼지: 맞은 상대가 젖는다
    local n = share(palAtk)
    local function wet(o) if o.dead <= 0 then o.wet, o.wetBy = max(o.wet or 0, R.WET_TIME), max((o.wet or 0) > 0 and o.wetBy or 1, R.WET[n]) end end
    local fx, fy, dx, dy = aim(g, u, e, palAtk)
    wet(e)
    if k == 1 then e.slow = max(e.slow or 0, 1.5) end
    strike(g, e, k and power * (k == 1 and 1.2 or 1) * rate or rate, el, palAtk)
    if k == 2 then others(g, e, within(g.x, g.y, 210), function(o) wet(o); strike(g, o, power * .5 * rate, el, palAtk) end)
    elseif k == 3 then others(g, e, ahead(fx, fy, dx, dy, 360, 64), function(o) wet(o); strike(g, o, power * .7 * rate, el, palAtk) end) end
  end
  local function burst(g)                               -- 돌문이 터진다
    local power, atk, el = g.doorPower, g.doorAtk, g.doorEl
    g.door, g.doorT = nil, 0
    emit(g, "doorBurst", g.x, g.y)
    others(g, nil, within(g.x, g.y, R.DOOR_R), function(o) if o.angry > 0 then strike(g, o, power, el, atk) end end)
  end
  -- 맞기 직전(rules의 hurt가 부른다): 돌려주는 값 = 나에게 남는 피해(0이면 다 막음)
  function S.guard(g, damage)
    if (g.door or 0) > 0 then
      g.door = g.door - damage
      emit(g, "block", g.x, g.y, 2)
      if g.door <= 0 then burst(g) end
      return 0
    end
    if (g.wall or 0) > 0 then g.wall = g.wall - 1; emit(g, "block", g.x, g.y, 1); return 0 end
    return damage * (1 - (g.iron or 0))
  end
  local function shelter(g, dt)                         -- 흙벽이 다시 서고, 금 갑옷과 돌문의 때가 간다
    local every = g.animal == 10 and R.WALL_TIME[1] or nil
    if not every then for i = 1, #g.pals do if g.pals[i].animal == 10 then every = R.WALL_TIME[2] end end end
    if every then
      if (g.wall or 0) < 1 then
        g.wallT = min(g.wallT or 0, every) + dt
        if g.wallT >= every then g.wall, g.wallT = 1, 0; emit(g, "wallUp", g.x, g.y) end
      else g.wallT = 0 end
    elseif g.wall then g.wall, g.wallT = nil, nil end
    if g.door then g.doorT = g.doorT - dt; if g.doorT <= 0 then burst(g) end end
    if g.iron then g.ironT = g.ironT - dt; if g.ironT <= 0 then g.iron = nil end end
  end
  -- 덩굴 상처: 누가 때려도(strike가 부른다)
  function S.struck(g, e) if (e.wound or 0) > 0 then heal(g, g.stats.hp * R.WOUND) end end

  local function warm(u, dt, still)                     -- 뱀의 열: 서서 뿜는 동안 차오르고 걸으면 천천히 식는다
    u.flameT, u.sun = max(0, (u.flameT or 0) - dt), max(0, (u.sun or 0) - dt)
    if still and u.flameT > 0 then u.heat = min(1, (u.heat or 0) + dt / R.HEAT_UP) else u.heat = max(0, (u.heat or 0) - dt / R.HEAT_DOWN) end
  end
  function S.step(g, dt)
    if g.animal == 5 then warm(g, dt, not g.moving) elseif g.heat then g.heat, g.flameT, g.sun = nil, nil, nil end
    for i = 1, #g.pals do local p = g.pals[i]; if p.animal == 5 then warm(p, dt, true) end end
    shelter(g, dt)
    -- 말이 지나온 자리
    if g.animal == 6 and g.moving and g.runT > R.CHARGE_FROM and not g.sheltered and g.down <= 0 then
      local ox, oy = g.trailX or 1e9, g.trailY or 1e9
      if (g.x - ox) ^ 2 + (g.y - oy) ^ 2 > R.FIRE_GAP ^ 2 then
        g.trailX, g.trailY = g.x, g.y
        field(g, "fire", g.x, g.y, R.FIRE_R, R.FIRE_TIME, R.FIRE_POWER)
      end
    end
    local list, fire = g.fields, false
    for i = #list, 1, -1 do
      local f = list[i]
      f.t = f.t + dt
      if f.t >= f.life or f.island ~= g.island then table.remove(list, i)
      elseif f.kind == "fire" then fire = true
      elseif (g.x - f.x) ^ 2 + (g.y - f.y) ^ 2 < f.r * f.r then heal(g, g.stats.hp * f.power * dt) end
    end
    for i = 1, #g.near do
      local e = g.near[i]
      if e.wound then e.wound = e.wound > dt and e.wound - dt or nil end
      if e.wet then e.wet = e.wet > dt and e.wet - dt or nil end
      if e.root then e.root = e.root > dt and e.root - dt or nil end
      -- 불길: 나와 싸우는 몬스터만 아프다(지나가며 순한 몬스터를 깨우지 않게). 겹쳐도 가장 센 것 하나만
      if fire and e.dead <= 0 and e.angry > 0 and e.kind ~= "box" then
        e.burnT = (e.burnT or 0) - dt
        if e.burnT <= 0 then
          local power = 0
          for k = 1, #list do local f = list[k]; if f.kind == "fire" and f.power > power and (e.x - f.x) ^ 2 + (e.y - f.y) ^ 2 < (f.r + e.size * .2) ^ 2 then power = f.power end end
          if power > 0 then e.burnT = R.FIRE_TICK; strike(g, e, power, 1, g.stats.atk * R.skyRate(g, g.animal)) end
        end
      end
    end
    g.mendT = (g.mendT or 0) - dt
    if g.mendT <= 0 and (g.mend or 0) > 0 then g.mendT = .5; emit(g, "heal", g.x, g.y, g.mend); g.mend = 0 end
  end
  return S
end
