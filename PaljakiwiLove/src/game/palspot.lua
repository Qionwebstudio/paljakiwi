-- 소환 동물이 싸울 때 설 자리(순수 Lua). 2027-01-02 사용자 결정: 몬스터들이 어디 있든, 체력 막대와 그 위에 쌓이는 피해 숫자에 가려지지 않는 곳을 골라 선다.
--   · 근거리: 때릴 몬스터의 몸 둘레 가운데 잘 보이는 자리에 서서, 그 자리에서 살짝 들이받기만 한다(R.BUTT px). 멀리서 오가지 않는다.
--   · 원거리: 대장 곁(R.FAR_LEASH 안)에서 몬스터와 거리를 두고 쏜다.
--   · 한 번 선 자리는 지킨다: 가려지거나 대장·다른 부하와 겹칠 때만 더 나은 곳으로 옮긴다(왔다 갔다 하지 않게).
-- 자리는 보이기만 할 뿐 때릴 수 있는지·피해와 상관없다(거리는 늘 대장 자리에서 잰다, R.palReach).
return function(R)
  local min, max, abs, cos, sin, sqrt, pi, atan2 = math.min, math.max, math.abs, math.cos, math.sin, math.sqrt, math.pi, math.atan2
  R.FAR_GAP, R.FAR_LEASH = 165, 230                   -- 원거리 부하: 몬스터 몸에서 띄우는 거리, 대장에게서 가장 먼 거리
  R.PAL_HALF, R.PAL_TALL, R.BAR_HALF = 22, 44, 68     -- 부하 그림의 반 너비·키, 대장 체력 막대의 반 너비
  R.HURT_HALF, R.HURT_TALL = 44, 120                  -- 내가 받은 피해 숫자가 쌓이는 곳: 막대 위 반 너비·높이(네 줄쯤)
  R.NUM_HALF, R.NUM_TALL = 46, 130                    -- 몬스터가 받은 피해 숫자가 쌓이는 곳: 막대 위 반 너비·높이(대여섯 줄)
  R.BUTT, R.BUTT_GAP = 22, 36                         -- 근거리 부하: 들이받으러 나가는 거리, 몬스터 몸(크기 × .42)에서 띄워 서는 거리
  R.SEAT_EVERY, R.SEAT_KEEP = .25, 260                -- 자리를 다시 살피는 간격(초), 이만큼 더 나은 자리가 있어야 옮긴다
  -- 발끝이 (x, y)인 부하가 대장 그림이나 체력 막대를 가리는가. bodyHalf·barDrop은 화면(V.barDrop)이 실제 그림에서 재어 준다
  function R.palCovers(g, x, y, pad, body)            -- body: 대장 그림만 본다(막대는 늘 맨 위에 그려져 가려지지 않는다)
    local top = R.heroSize(g) - (g.barDrop or 0)
    local dx, up = abs(x - g.x) - R.PAL_HALF - pad, g.y - y            -- up: 대장 발끝보다 얼마나 위인가
    if up + R.PAL_TALL + pad < 0 or up > top + 37 + pad then return false end      -- 발밑보다 아래, 막대보다 위
    return dx < (g.bodyHalf or top * .5) and up < top - 20 + pad or not body and dx < R.BAR_HALF and up + R.PAL_TALL + pad > top - 12      -- 머리는 막대보다 20쯤 아래
  end
  function R.palHides(g, x, y)                        -- 막대 위에 쌓이는 내가 받은 피해 숫자를 가리는가
    local up = g.y - y - (R.heroSize(g) - (g.barDrop or 0))
    return abs(x - g.x) < R.HURT_HALF + R.PAL_HALF and up > 37 - R.PAL_TALL and up < 37 + R.HURT_TALL
  end
  local function under(o, x, y)                       -- 몬스터 o의 막대·피해 숫자에 부하가 얼마나 덮이는가(0~1)
    local w = R.NUM_HALF + R.PAL_HALF - abs(x - o.x)
    if w <= 0 then return 0 end
    local low = o.y - o.size
    local h = min(y, low - 28) - max(y - R.PAL_TALL, low - 69 - R.NUM_TALL)
    return h > 0 and min(1, w / (R.PAL_HALF * 2)) * min(1, h / R.PAL_TALL) or 0
  end
  function R.palBuried(g, x, y, e)                    -- 둘레 모든 몬스터의 숫자에 덮이는 정도를 더한 값. e: 때리는 상대(g.near에 없어도 센다)
    local sum, seen = 0, false
    for i = 1, #g.near do
      local o = g.near[i]
      if o == e then seen = true end
      if o.dead <= 0 then sum = sum + under(o, x, y) end
    end
    return e and not seen and sum + under(e, x, y) or sum
  end
  local function onBody(o, x, y) return abs(x - o.x) < o.size * .36 + 11 and y > o.y - o.size * .8 and y < o.y + 22 end
  -- 자리 (x, y)가 나쁜 정도: 0이면 아주 좋다
  local function cost(g, slot, e, x, y, far)
    local c = R.palCovers(g, x, y, 6) and 3000 or 0
    if R.palHides(g, x, y) then c = c + 900 end
    c = c + 1000 * R.palBuried(g, x, y, e)
    for i = 1, #g.near do local o = g.near[i]; if o ~= e and o.dead <= 0 and onBody(o, x, y) then c = c + 240 end end
    for k = 2, 6 do                                   -- 이미 자리를 잡은 다른 부하
      local s = k ~= slot and g.seats[k]
      if s and s.e == e then
        local sx, sy = s.x + (s.far and g.x or e.x), s.y + (s.far and g.y or e.y)
        local dx, dy = abs(x - sx), abs(y - sy)
        if dx < 46 and dy < 36 then c = c + 2000 + (46 - dx) * (36 - dy) end
      end
    end
    if abs(x - g.x) > 330 then c = c + 800 end         -- 화면 밖
    if far then
      local ex, ey = x - e.x, (y - e.y + e.size * .35 - 14) / .6
      if ex * ex + ey * ey < (e.size * .5 + R.FAR_GAP * .75) ^ 2 then c = c + 2500 end      -- 대장 곁으로 당겨져 몬스터에 너무 붙는 자리
    end
    return c
  end
  local FAN = { [2] = -32, [3] = 32, [4] = -64, [5] = 64, [6] = 95 }      -- 원거리: 대장 쪽에서 벌려 설 각도
  local function farAt(g, e, a, more)
    local r = e.size * .5 + R.FAR_GAP + more
    local x, y = e.x + cos(a) * r, e.y - e.size * .35 + 14 + sin(a) * r * .6
    local dx, dy = x - g.x, y - (g.y - 30)
    local d = sqrt(dx * dx + dy * dy)
    if d > R.FAR_LEASH then x, y = g.x + dx / d * R.FAR_LEASH, g.y - 30 + dy / d * R.FAR_LEASH end
    return x, y
  end
  local function nearAt(e, a, more)
    local r = e.size * .42 + R.BUTT_GAP + more
    return e.x + cos(a) * r, e.y - e.size * .3 + 14 + sin(a) * r * .75
  end
  local function search(g, slot, e, far)              -- 돌려주는 값: 자리, 그 자리의 나쁜 정도
    local bx, by, bc, best
    local function try(x, y, taste)                   -- taste: 같은 값이면 더 좋은 쪽(작을수록)
      local c = cost(g, slot, e, x, y, far)
      if not best or c + taste < best then bx, by, bc, best = x, y, c, c + taste end
    end
    if far then
      local dx, dy = g.x - e.x, (g.y - e.y) / .6
      local base, narrow = atan2(dy, dx), min(1, 165 / max(1, sqrt(dx * dx + dy * dy)))      -- 대장이 멀수록 좁게 벌려 곁을 지킨다
      local want = FAN[slot] * narrow
      for off = -175, 175, 7 do
        local taste = abs(off - want) * 1.5
        for more = 0, 90, 45 do local x, y = farAt(g, e, base + off * pi / 180, more); try(x, y, taste + more * .8) end
      end
      if bc > 300 then                                -- 몬스터에 둘러싸여 빈 곳이 없다: 대장 둘레를 통째로 살핀다
        local ix, iy = farAt(g, e, base + want * pi / 180, 0)
        for k = 0, 23 do for r = 110, R.FAR_LEASH, 40 do
          local x, y = g.x + cos(k * pi / 12) * r, g.y - 30 + sin(k * pi / 12) * r
          try(x, y, 60 + sqrt((x - ix) ^ 2 + (y - iy) ^ 2) * .5)
        end end
      end
    else
      local at = R.PAL_AT[slot]
      local hx, hy = g.x + at[1], g.y - R.heroSize(g) + at[2]
      for k = 0, 35 do
        local a = k * pi / 18
        local high = max(0, -sin(a)) * 130            -- 몬스터 머리 위는 얼굴을 가리니 되도록 옆과 아래
        for more = 0, 60, 20 do
          local x, y = nearAt(e, a, more)
          try(x, y, high + more * 2.5 + sqrt((x - hx) ^ 2 + (y - hy) ^ 2) * .5)
        end
      end
    end
    return bx, by, bc
  end
  -- 칸 slot의 부하가 상대 e와 싸울 때 떠 있는 발끝 자리. 근거리는 몬스터를, 원거리는 대장을 따라 함께 움직인다
  function R.palSeat(g, slot, e)
    g.seats = g.seats or {}
    local s, far, now = g.seats[slot], R.slotFar(g, slot), g.palT or 0
    local ox, oy = far and g.x or e.x, far and g.y or e.y
    local new = not s or s.e ~= e or s.far ~= far
    if new or now - s.t >= R.SEAT_EVERY or now < s.t or far and abs(g.x - s.gx) + abs(g.y - s.gy) > 30 then
      if new then s = { e = e, far = far }; g.seats[slot] = nil end
      local x, y, c = search(g, slot, e, far)
      if new or cost(g, slot, e, ox + s.x, oy + s.y, far) > c + R.SEAT_KEEP then s.x, s.y = x - ox, y - oy end
      s.t, s.gx, s.gy = now, g.x, g.y
      g.seats[slot] = s
    end
    return ox + s.x, oy + s.y
  end
  -- 근거리 부하가 들이받는 순간의 자리: 선 자리에서 몬스터 쪽으로 R.BUTT만큼. 셋째·넷째 값 = 그쪽 방향
  function R.palButt(g, slot, e)
    local x, y = R.palSeat(g, slot, e)
    local dx, dy = e.x - x, e.y - e.size * .3 + 14 - y
    local d = max(1, sqrt(dx * dx + dy * dy))
    local go = R.BUTT + min(20, max(0, d - (e.size * .42 + R.BUTT_GAP)))      -- 한 줄 뒤에 섰으면 조금 더
    return x + dx / d * go, y + dy / d * go, dx / d, dy / d
  end
end
