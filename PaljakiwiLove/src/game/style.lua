-- 오행별 공격 개성(2027-01-01 사용자 결정, 기획은 docs/CONCEPT.md "오행별 공격 개성"). 열두 동물 모두.
-- 동물마다 평타의 특징 하나와 스킬 여섯. 여기는 1(성체)·2(왕)·3(영수), 4(왕)·5·6(영수)은 style2.lua. 대장일 때가 온전하고 부하일 때는 작게 붙는다.
-- 순수 규칙만 있다. 모습은 src/view/skillfx.lua. 수치는 모두 임시(한 동물의 초당 피해는 서로 ±17% 안).
-- 목 = 체력을 되찾는다 · 화 = 공격이 세진다 · 토 = 땅으로 버틴다 · 금 = 무기와 갑옷 · 수 = 부하와 함께
return function(R, strike, emit)
  local min, max, sqrt = math.min, math.max, math.sqrt
  local S = {}
  -- 스킬 이름·한마디(동물 창)
  R.MOVES = {
    [0] = { { "물방울 연발", "한 마리에게 물방울 다섯 발을 빠르게 연달아 쏴요" }, { "얼음 방울", "얼음 창을 던져 한 마리를 얼음 방울에 가둬요. 2.5초 동안 느려져요" }, { "밀물", "둘레까지 물로 때리고, 부하들이 기다리지 않고 바로 공격해요" } },
    [1] = { { "땅 울림", "발을 쾅! 둘레 몬스터를 모두 때리고 잠깐 못 움직이게 해요" }, { "돌기둥 줄", "앞으로 돌기둥이 줄줄이 솟아 한 줄에 선 몬스터를 모두 때려요" }, { "바위 갑옷", "때린 뒤 5초 동안 바위를 둘러 받는 피해가 30% 줄어요" } },
    [4] = { { "돌비", "몬스터 위로 돌을 쏟아부어 둘레까지 때려요" }, { "흙바람", "흩어진 몬스터들을 한곳으로 끌어모으며 때려요" }, { "땅 뒤집기", "내 둘레 아주 넓은 곳의 몬스터를 모두 때려요" } },
    [7] = { { "큰 박치기", "한 마리를 세게 들이받아 아주 멀리 밀어내요" }, { "구르는 바위", "바위가 앞으로 굴러가며 한 줄에 선 몬스터를 모두 때려요" }, { "바위 동굴", "셋까지 바위 속에 2초 동안 가둬요. 갇히면 움직이지도 때리지도 못해요" } },
    [9] = { { "수리검 부채", "꼬리 수리검을 부채처럼 펼쳐 앞쪽 몬스터를 넓게 때려요" }, { "쌍칼 베기", "두 칼날 날개로 한 마리를 두 번 세게 베어요" }, { "새벽 울음", "크게 울면 나와 부하들의 다음 공격이 꼭 치명타가 돼요" } },
    [2] = { { "깊은 발톱", "한 마리를 세게 할퀴고, 체력을 평소의 두 배로 되찾아요" }, { "덩굴 상처", "3초 동안 덩굴 상처를 남겨요. 그 몬스터를 때릴 때마다 체력이 차요" }, { "숲의 왕", "내 체력이 적을수록 더 세게 때려요. 위험할 때 가장 강해요" } },
    [3] = { { "새순 화살", "한 마리에게 센 화살을 쏘고, 체력을 평소의 세 배로 채워요" }, { "덩굴 화살", "화살 세 발을 셋에게 나눠 쏴요. 맞으면 잠깐 느려져요" }, { "목련 꽃밭", "내 자리에 5초 동안 꽃밭이 펴요. 안에 서 있으면 체력이 계속 차요" } },
    [5] = { { "불덩이", "한 마리에게 불덩이를 던져요. 옆의 둘에게도 불이 옮겨붙어요" }, { "불의 고리", "내 둘레로 불이 둥글게 퍼져 가까운 몬스터를 모두 태워요" }, { "태양 숨결", "3초 동안 내뿜는 불이 아주 세져요" } },
    [6] = { { "꿰뚫는 돌진", "앞으로 꿰뚫어 한 줄을 모두 때려요. 지나간 자리에 불이 남아요" }, { "불칼 베기", "불칼을 크게 휘둘러 앞쪽을 넓게 베어요" }, { "불 회오리", "불 회오리가 둘레까지 휩쓸고, 그 자리에 넓은 불길이 남아요" } },
    [8] = { { "금가락지 튕기기", "꼬리의 금가락지가 몬스터 사이를 튕기며 넷까지 때려요" }, { "금 방망이", "방망이가 길게 늘어나 한 줄에 선 몬스터를 모두 때려요" }, { "금종 울림", "종을 울려 둘레를 때리고, 6초 동안 받는 피해가 20% 줄어요" } },
    [10] = { { "돌방패 들기", "한 마리를 세게 때리고 돌방패를 들어요. 방패 하나가 공격을 한 번 막아 줘요" }, { "파묻기", "셋까지 땅에 파묻어요. 2초 동안 발이 묶여 못 움직여요" }, { "바위 방패", "5초 동안 커다란 바위 방패가 대신 맞아 주고, 끝나면 터지며 둘레를 때려요" } },
    [11] = { { "고드름 벼락", "한 마리에게 큰 고드름을 떨어뜨려 느리게 하고 적셔요. 젖으면 부하 공격이 더 아파요" }, { "우물 쏟기", "등에 진 우물물을 쏟아 둘레를 때리고 모두 적셔요. 젖으면 부하 공격이 더 아파요" }, { "고래 물결", "고래가 얼음 기둥을 세우며 한 줄을 꿰뚫고 모두 적셔요. 젖으면 부하 공격이 더 아파요" } },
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
  R.WALL_TIME, R.WALL_MAX = { 5, 16 }, 2                -- 개: 돌방패(코드 이름은 wall)가 다시 생기는 초(대장, 부하), 쌓아 둘 수 있는 수
  R.BURY = 2                                            -- 파묻기: 발이 묶이는 초(우두머리·신수는 느려지기만)
  R.DOOR, R.DOOR_TIME, R.DOOR_R = { .12, .03 }, 5, 190  -- 바위 방패(코드 이름은 door): 대신 맞는 양(최대 체력의 배), 서 있는 초, 터지는 반지름
  R.WET, R.WET_TIME = { 1.2, 1.06 }, 4                  -- 돼지: 젖은 상대가 부하에게 더 아픈 배율(대장, 부하), 마르는 초
  R.STUN = .8                                           -- 소의 땅 울림: 발이 멈추는 초
  R.ROCK, R.ROCK_TIME = { .3, .08 }, 5                  -- 바위 갑옷: 이만큼 덜 아프다(대장, 부하), 남는 초
  R.PUSH_BIG = 300                                      -- 양의 큰 박치기: 나에게서 이만큼 멀어지게
  R.CAGE = 2                                            -- 바위 동굴: 갇히는 초(우두머리·신수는 느려지기만)
  R.BUBBLE = 2.5                                        -- 쥐의 얼음 방울: 느려지는 초

  -- 되찾은 체력은 모았다가 한 번에 보인다(.5초마다)
  local function heal(g, v)
    v = min(v, g.stats.hp - g.hp)
    if v > 0 then g.hp, g.mend = g.hp + v, (g.mend or 0) + v end
  end
  S.heal = heal
  -- 지금 이 동물의 등급(u = 대장이면 g, 부하면 그 부하)과 등급에 따른 공격 간격 배율
  local function tier(g, u, palAtk) return palAtk and R.slotGrade(g, u.slot) or R.heroTier(g) end
  local function tempo(g, u, palAtk) return R.tempo(palAtk and u.animal or g.animal, tier(g, u, palAtk)) end
  local function share(palAtk) return palAtk and 2 or 1 end
  -- 땅에 남는 것: kind "fire"(몬스터가 아픔) · "bloom"(내가 회복). 오래된 것부터 지운다
  local function field(g, kind, x, y, r, life, power)
    local list = g.fields
    if #list > 40 then table.remove(list, 1) end
    list[#list + 1] = { kind = kind, x = x, y = y, r = r, life = life, t = 0, power = power, island = g.island }
  end
  S.field, S.share = field, share
  local function others(g, e, test, fn)                 -- 가까운 상대 가운데 e 말고 test에 드는 것마다
    for i = 1, #g.near do
      local o = g.near[i]
      if o ~= e and o.dead <= 0 and o.kind ~= "box" and test(o) then fn(o) end
    end
  end
  -- 평타: 한 마리만. 영수 셋(R.splashes)만 둘레 둘까지 번진다
  local function plain(g, u, e, rate, el, palAtk, sure)
    if not R.splashes(palAtk and u.animal or g.animal, tier(g, u, palAtk)) then strike(g, e, rate, el, palAtk, sure); return end
    local x, y, left = e.x, e.y, R.SPLASH_N
    strike(g, e, rate * R.SPLASH[1], el, palAtk, sure)
    others(g, e, function(o) return (o.x - x) ^ 2 + (o.y - y) ^ 2 < R.SKILL_WIDE ^ 2 end, function(o) if left > 0 then left = left - 1; strike(g, o, rate * R.SPLASH[2], el, palAtk) end end)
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
    if dealt then heal(g, min(dealt * R.LEECH, g.stats.hp * R.LEECH_MAX[share(palAtk)] * tempo(g, u, palAtk)) * (k == 1 and 2 or 1)) end
  end
  S[3] = function(g, u, e, k, power, rate, el, palAtk)
    local n = share(palAtk)
    heal(g, g.stats.hp * R.MEND[n] * (k == 1 and 3 or 1) * tempo(g, u, palAtk))      -- 빨리 쏠수록 한 번에 조금씩: 초당 회복은 그대로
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
  S.ran = function(g, u, palAtk)                        -- 말의 달려온 힘. 부하 말도 달려온 뒤 한 번만
    if g.charge and (not palAtk or u.charged ~= g.charged) then u.charged = g.charged; return 1 + R.CHARGE[share(palAtk)] * g.charge end
    return 1
  end
  S[6] = function(g, u, e, k, power, rate, el, palAtk)
    local n = share(palAtk)
    rate = rate * S.ran(g, u, palAtk)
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
    if not k then plain(g, u, e, rate, el, palAtk, sure); return end
    strike(g, e, power * rate, el, palAtk, sure)
    if k == 1 then                                      -- 튕기는 금구슬: 맞은 상대에게서 다음 상대로
      local left, px, py = 3, x, y
      others(g, e, within(x, y, 190), function(o)
        if left > 0 then left = left - 1; emit(g, "orb", px, py, 3 - left, nil, o); px, py = o.x, o.y; strike(g, o, power * .5 * rate, el, palAtk) end
      end)
    elseif k == 2 then others(g, e, ahead(fx, fy, dx, dy, 330, 40), function(o) strike(g, o, power * .6 * rate, el, palAtk) end)
    elseif k == 3 then others(g, e, within(g.x, g.y, 200), function(o) strike(g, o, power * .6 * rate, el, palAtk) end) end
  end
  S[10] = function(g, u, e, k, power, rate, el, palAtk) -- 개: 돌방패는 S.step이 채운다
    local n = share(palAtk)
    strike(g, e, k and power * (k == 3 and .8 or 1.2) * rate or rate, el, palAtk)
    if k == 1 then g.wall = min(R.WALL_MAX, (g.wall or 0) + 1); emit(g, "wallUp", g.x, g.y, 1)
    elseif k == 2 then
      local left = 2
      local function bury(o) if o.kind == "elite" or o.kind == "boss" then o.slow = max(o.slow or 0, R.BURY) else o.root = R.BURY end end
      if e.dead <= 0 then bury(e) end
      others(g, e, within(e.x, e.y, 150), function(o) if left > 0 and o.angry > 0 then left = left - 1; bury(o) end end)
    elseif k == 3 then                                  -- 돌문: 대신 맞고, 깨지거나 때가 되면 터진다
      g.door, g.doorMax, g.doorT = g.stats.hp * R.DOOR[n], g.stats.hp * R.DOOR[n], R.DOOR_TIME
      g.doorPower, g.doorAtk, g.doorEl = power * .6 * rate, palAtk, el
      emit(g, "wallUp", g.x, g.y, 2)
    end
  end
  S[11] = function(g, u, e, k, power, rate, el, palAtk) -- 돼지: 맞은 상대가 젖는다
    local n = share(palAtk)
    local function wet(o) if o.dead <= 0 then o.wet, o.wetBy = max(o.wet or 0, R.WET_TIME), max((o.wet or 0) > 0 and o.wetBy or 1, R.WET[n]) end end
    local fx, fy, dx, dy = aim(g, u, e, palAtk)
    wet(e)
    if k == 1 then e.slow = max(e.slow or 0, 1.5) end
    if not k then plain(g, u, e, rate, el, palAtk); return end
    strike(g, e, power * (k == 1 and 1.2 or 1) * rate, el, palAtk)
    if k == 2 then others(g, e, within(g.x, g.y, 210), function(o) wet(o); strike(g, o, power * .5 * rate, el, palAtk) end)
    elseif k == 3 then others(g, e, ahead(fx, fy, dx, dy, 360, 64), function(o) wet(o); strike(g, o, power * .7 * rate, el, palAtk) end) end
  end
  -- ③ 쥐·소·용·양·닭
  local function heavy(o) return o.kind == "elite" or o.kind == "boss" end
  local function combo(g, e, n, mult, el, palAtk, sure) -- n번 연달아: 첫 대는 지금, 나머지는 .08초마다(rules의 pecks)
    strike(g, e, mult, el, palAtk, sure)
    g.pecks[#g.pecks + 1] = { e = e, n = n - 1, t = .08, rate = mult, el = el, atk = palAtk, sure = sure or g.dawnHit }
  end
  local function shove(e, dx, dy, by, time, rest)       -- 한쪽으로 미끄러뜨리고 잠깐 멈추게(우두머리·신수·상자는 안 밀림)
    if e.kind ~= "wild" and e.kind ~= "lone" or e.dead > 0 then return false end
    e.pushX, e.pushY, e.pushBy, e.daze, e.dazeCd = dx, dy, by, time or R.DAZE, rest or R.DAZE_REST
    return true
  end
  S.others, S.within, S.ahead, S.aim, S.shove, S.combo, S.heavy = others, within, ahead, aim, shove, combo, heavy
  S[0] = function(g, u, e, k, power, rate, el, palAtk)  -- 쥐: 약하지만 빠르고, 부하를 재촉한다
    if not k then
      if palAtk then combo(g, e, 2, rate / 2, el, palAtk) else strike(g, e, rate, el, palAtk) end
      return
    end
    if k == 1 then combo(g, e, 5, power * 1.2 * rate / 5, el, palAtk); return end
    local x, y = e.x, e.y
    if k == 2 then e.slow, e.bubble = max(e.slow or 0, R.BUBBLE), R.BUBBLE end
    strike(g, e, power * (k == 2 and 1.2 or 1) * rate, el, palAtk)
    if k == 3 then                                      -- 밀물: 부하들의 쿨타임이 바로 끝난다(부하 쥐면 다른 부하들만 반으로)
      for i = 1, #g.pals do local p = g.pals[i]; if p ~= u then p.cool = palAtk and p.cool * .5 or 0 end end
      others(g, e, within(x, y, 130), function(o) strike(g, o, power * .5 * rate, el, palAtk) end)
    end
  end
  S[1] = function(g, u, e, k, power, rate, el, palAtk)  -- 소: 체력이 가장 많다(R.OX_HP)
    local fx, fy, dx, dy = aim(g, u, e, palAtk)
    local function stun(o) if o.dead > 0 then return elseif heavy(o) then o.slow = max(o.slow or 0, R.STUN) else o.root = max(o.root or 0, R.STUN) end end
    if k == 1 then stun(e) end
    strike(g, e, k and power * rate or rate, el, palAtk)
    if k == 1 then others(g, e, within(g.x, g.y, 210), function(o) if o.angry > 0 then stun(o) end; strike(g, o, power * .5 * rate, el, palAtk) end)
    elseif k == 2 then others(g, e, ahead(fx, fy, dx, dy, 340, 44), function(o) strike(g, o, power * .6 * rate, el, palAtk) end)
    elseif k == 3 then g.rock, g.rockT = max(g.rock or 0, R.ROCK[share(palAtk)]), R.ROCK_TIME end
  end
  S[4] = function(g, u, e, k, power, rate, el, palAtk)  -- 용: 클수록 느리고 묵직하다(R.HEAVY)
    if not k then plain(g, u, e, rate, el, palAtk); return end
    local x, y = e.x, e.y
    strike(g, e, power * rate, el, palAtk)
    if k == 1 then others(g, e, within(x, y, 170), function(o) strike(g, o, power * .6 * rate, el, palAtk) end)
    elseif k == 2 then                                  -- 흙바람: 때린 상대 곁으로 끌어모은다
      others(g, e, within(x, y, 230), function(o)
        local px, py = x - o.x, y - o.y
        local d = max(1, sqrt(px * px + py * py))
        if o.angry > 0 and d > 60 and (o.dazeCd or 0) <= 0 then shove(o, px / d, py / d, min(d - 50, palAtk and 60 or 180)) end
        strike(g, o, power * .5 * rate, el, palAtk)
      end)
    else others(g, e, within(g.x, g.y, 300), function(o) strike(g, o, power * .6 * rate, el, palAtk) end) end
  end
  S[7] = function(g, u, e, k, power, rate, el, palAtk)  -- 양: 4번째마다 밀어내고, 큰 박치기는 언제나 더 멀리
    local fx, fy, dx, dy = aim(g, u, e, palAtk)
    local x, y = e.x - g.x, e.y - g.y
    local d = max(1, sqrt(x * x + y * y))
    if k == 1 or k ~= 3 and u.count % R.PUSH_EVERY == 0 and (e.dazeCd or 0) <= 0 then
      if shove(e, x / d, y / d, max(R.PUSH, (k == 1 and not palAtk and R.PUSH_BIG or R.PUSH_TO) - d)) then emit(g, "push", e.x, e.y, e) end
    end
    if k == 3 then                                      -- 수정 동굴: 셋까지 가둔다. 갇힌 동안 못 움직이고 못 때린다
      local left = palAtk and 0 or 2
      local function lock(o) if heavy(o) then o.slow = max(o.slow or 0, R.CAGE) elseif shove(o, 0, 0, 0, R.CAGE, R.CAGE + R.DAZE_REST) then o.cage = R.CAGE end end
      lock(e)
      others(g, e, within(e.x, e.y, 170), function(o) if left > 0 and o.angry > 0 then left = left - 1; lock(o) end end)
    end
    strike(g, e, k and power * (k == 1 and 1.2 or 1) * rate or rate, el, palAtk)
    if k == 2 then others(g, e, ahead(fx, fy, dx, dy, 360, 56), function(o) strike(g, o, power * .65 * rate, el, palAtk) end) end
  end
  S[9] = function(g, u, e, k, power, rate, el, palAtk)  -- 닭: 한 번에 세 번
    if not k then combo(g, e, R.PECK, rate / R.PECK, el, palAtk)
    elseif k == 2 then combo(g, e, 2, power * .65 * rate, el, palAtk)
    else
      local fx, fy, dx, dy = aim(g, u, e, palAtk)
      strike(g, e, power * rate, el, palAtk)
      if k == 1 then                                    -- 부채꼴 120도
        others(g, e, function(o)
          local px, py = o.x - fx, o.y - fy
          local q = sqrt(px * px + py * py)
          return q < 240 + o.size * .25 and px * dx + py * dy > .5 * q
        end, function(o) strike(g, o, power * .6 * rate, el, palAtk) end)
      else                                              -- 새벽 울음: 다음 한 대가 꼭 치명타(부하 닭이면 부하들만)
        if not palAtk then g.dawn = true end
        for i = 1, #g.pals do g.pals[i].dawn = true end
      end
    end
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
    return damage * (1 - (g.iron or 0)) * (1 - (g.rock or 0))
  end
  local function shelter(g, dt)                         -- 돌방패가 다시 차고, 금 갑옷과 돌문의 때가 간다
    local every = g.animal == 10 and R.WALL_TIME[1] or nil
    if not every then for i = 1, #g.pals do if g.pals[i].animal == 10 then every = R.WALL_TIME[2] end end end
    if every then
      if (g.wall or 0) < 1 then
        g.wallT = min(g.wallT or 0, every) + dt
        if g.wallT >= every then g.wall, g.wallT = 1, 0; emit(g, "wallUp", g.x, g.y) end
      else g.wallT = 0 end
    elseif g.wall then g.wall, g.wallT = nil, nil end
    if g.door then g.doorT = g.doorT - dt; if g.doorT <= 0 then burst(g) end end
    if g.cheer then g.cheerT = g.cheerT - dt; if g.cheerT <= 0 then g.cheer = nil end end
    if g.rock then g.rockT = g.rockT - dt; if g.rockT <= 0 then g.rock = nil end end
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
    S.bombs(g, dt)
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
      elseif f.kind ~= "bloom" then fire = true; if f.follow then f.x, f.y = g.x, g.y end
      elseif (g.x - f.x) ^ 2 + (g.y - f.y) ^ 2 < f.r * f.r then heal(g, g.stats.hp * f.power * dt) end
    end
    for i = 1, #g.near do
      local e = g.near[i]
      if e.wound then e.wound = e.wound > dt and e.wound - dt or nil end
      if e.wet then e.wet = e.wet > dt and e.wet - dt or nil end
      if e.root then e.root = e.root > dt and e.root - dt or nil end
      if e.sleep then e.sleep = e.sleep > dt and e.sleep - dt or nil end
      if e.cage then e.cage = e.cage > dt and e.cage - dt or nil end
      if e.bubble then e.bubble = e.bubble > dt and e.bubble - dt or nil end
      -- 불길: 나와 싸우는 몬스터만 아프다(지나가며 순한 몬스터를 깨우지 않게). 겹쳐도 가장 센 것 하나만
      if fire and e.dead <= 0 and e.angry > 0 and e.kind ~= "box" then
        e.burnT = (e.burnT or 0) - dt
        if e.burnT <= 0 then
          local best, most, own = nil, 0, g.stats.atk * R.skyRate(g, g.animal)
          for k = 1, #list do
            local f = list[k]
            if f.kind ~= "bloom" and f.power * (f.atk or own) > most and (e.x - f.x) ^ 2 + (e.y - f.y) ^ 2 < (f.r + e.size * .2) ^ 2 then best, most = f, f.power * (f.atk or own) end
          end
          if best then
            e.burnT = R.FIRE_TICK
            if best.kind == "sand" then e.slow = max(e.slow or 0, .6) elseif best.kind == "spout" and not e.wet then e.wet, e.wetBy = 1, R.WET[2] end
            strike(g, e, best.power, best.el or 1, best.atk or own)
          end
        end
      end
    end
    g.mendT = (g.mendT or 0) - dt
    if g.mendT <= 0 and (g.mend or 0) > 0 then g.mendT = .5; emit(g, "heal", g.x, g.y, g.mend); g.mend = 0 end
  end
  require("src.game.style2")(R, strike, emit, S)
  return S
end
