-- 열두 동물 굴(2027-01-01 사용자 요청): 오행 섬마다 그 섬 동물의 굴 하나씩(토 넷, 나머지 둘), 굴마다 1굴 → 2굴(3굴은 한 바퀴가 너무 길어 없앰). 2굴 끝에 그 동물의 왕.
-- 굴 한 층 = 작은 섬 하나(섬 번호 7~30). 이동·전투·저장은 섬과 같은 규칙을 쓴다. 순수 Lua(그림은 src/view/denview.lua).
-- 들어가기: 섬의 동굴 문으로 걸어 들어가면 1굴, 안쪽 문은 다음 굴, 아래쪽 문은 앞 굴(1굴이면 밖).
local G = require("src.saju.ganji")
return function(M, cells, CELL)
  local floor, abs, max, min = math.floor, math.abs, math.max, math.min
  M.DEN_FLOORS, M.DEN_CELL = 2, 128
  M.dens, M.doors = {}, {}                          -- dens[섬 번호] = 굴 정보, doors[섬 번호] = 문 목록
  function M.denId(animal, n) return M.TOWN + animal * M.DEN_FLOORS + n end
  function M.homeOf(i) local d = M.dens[i]; return d and d.home or i end        -- 굴이면 그 굴이 있는 섬

  -- 굴 평면: # 바위 · . 바닥 · I 들어온 문 · O 다음 굴 문 · m 몬스터 · L 센 몬스터 · K 왕. 한 칸 128. 동물에 따라 좌우를 뒤집는다
  local PLANS = {
    { { "###############", "###############", "####O##########", "###....########", "###.m..###...##", "###....##..m.##", "###...###....##", "####..####..###", "###...####..###",
        "##..m.......m##", "##...L......###", "##......##.####", "####..####..###", "####..####...##", "###...###..m.##", "##..m..##....##", "##.....##...###", "###.......m.###", "####..m....####", "######...######", "######...######", "#######I#######" },
      { "###############", "###############", "##########O####", "########....###", "##...###..m.###", "##.m..##....###", "##.........####", "###...##..#####", "####..##..#####",
        "###..m.#...####", "###....#..m..##", "####..##.....##", "##........L..##", "##..m...#...###", "###...###..####", "####.####..####", "####..##.m..###", "#####......m.##", "######..m...###", "#######..######", "######...######", "#######I#######" },
      { "###############", "###############", "#######O#######", "######...######", "####...m...####", "###....L....###", "###..#####..###", "##...#####...##", "##.m.#####.m.##",
        "##...#####...##", "###..#####..###", "###....m....###", "####..L....####", "######...######", "######...######", "####.......####", "###.m.....m.###", "###....m....###", "####.......####", "######...######", "######...######", "#######I#######" },
      { "###############", "###############", "###O###########", "##...####...###", "##.m..##..m..##", "##...........##", "###..L##.....##", "####..###...###", "####..####..###",
        "###...####..###", "##..m..##..m.##", "##.....##....##", "##...........##", "###.m.##L...###", "####.####..####", "####..###..####", "###.m.......###", "###.....m...###", "#####......####", "######...######", "######...######", "#######I#######" } },
    { { "###############", "###############", "####.......####", "###.........###", "##...........##", "##.....K.....##", "##...........##", "##.m.......m.##", "###.........###",
        "####..L....####", "######...######", "######...######", "###.....m...###", "##.m..###....##", "##....###..m.##", "###..#####..###", "###.m.###...###", "####.m...L.####", "#####......####", "######...######", "######...######", "#######I#######" },
      { "###############", "###############", "#####......####", "####........###", "###..........##", "###....K.....##", "###..........##", "###.m......m.##", "####........###",
        "#####....L.####", "#######..######", "####.....######", "###..m..#######", "##......###..##", "##.m..####.m.##", "###..####...###", "###.m.....m.###", "####..L....####", "######....#####", "######...######", "######...######", "#######I#######" } },
  }
  -- 굴은 위 평면의 가로·세로 두 배, 넓이 네 배(2027-01-01 사용자 요청 "세 배 이상 크게"). 벽 모서리는 비스듬히 깎고(Scale2x), 몬스터는 2027-01-02 사용자 결정으로 세 배 남짓에서 한 배 반으로 줄임 놓는다.
  local MORE, GAP = 1.5, 520                          -- 몬스터 수의 배, 서로 떨어지는 거리
  local function grow(plan, seed)
    local w, h = #plan[1], #plan
    local out, marks = {}, {}
    local function rock(x, y) local c = plan[y] and plan[y]:byte(x); return c == nil or c == 35 or c == 79 end
    for y = 1, h do
      local a, b = {}, {}
      for x = 1, w do
        local c, u, d, l, r = rock(x, y), rock(x, y - 1), rock(x, y + 1), rock(x - 1, y), rock(x + 1, y)
        local function pick(p, q, o, s) local v = c; if p == q and p ~= o and q ~= s then v = p end; return v and "#" or "." end
        a[#a + 1], a[#a + 2] = pick(l, u, d, r), pick(u, r, l, d)
        b[#b + 1], b[#b + 2] = pick(l, d, u, r), pick(d, r, l, u)
        local k = plan[y]:sub(x, x)
        if k ~= "#" and k ~= "." then marks[#marks + 1] = { k, x * 2 - 1, y * 2 - 1 } end
      end
      out[#out + 1], out[#out + 2] = a, b
    end
    out[h * 2] = nil                                  -- 들어온 문이 있는 맨 아랫줄은 한 줄만
    local put = {}
    local function near(x, y, d) for _, m in ipairs(put) do if (m[2] - x) ^ 2 + (m[3] - y) ^ 2 < (d / M.DEN_CELL) ^ 2 then return true end end end
    local foes, K = 0, nil
    for _, m in ipairs(marks) do
      local k, x, y = m[1], m[2], m[3]
      if k == "I" then                                -- 문은 한 칸, 옆은 바위
        for q = 1, w * 2 do out[y][q] = q == x and "I" or "#" end
        out[y - 1][x - 1], out[y - 1][x], out[y - 1][x + 1] = ".", ".", "."
      elseif k == "O" then
        y = y + 1
        out[y][x], out[y][x - 1], out[y][x + 1], out[y - 1][x] = "O", "#", "#", "#"
        for q = -1, 1 do out[y + 1][x + q], out[y + 2][x + q] = ".", "." end
      else
        out[y][x] = k
        if k == "K" then K = { x, y } else foes = foes + 1 end
      end
      put[#put + 1] = { k, x, y }
    end
    local want, s = floor(foes * MORE + .5), seed
    for _ = 1, 4000 do
      if foes >= want then break end
      s = (s * 16807) % 2147483647; local x = s % (w * 2 - 2) + 2
      s = (s * 16807) % 2147483647; local y = s % (#out - 4) + 3
      local free = true
      for v = -1, 1 do for u = -1, 1 do if out[y + v][x + u] == "#" or out[y + v][x + u] == "O" then free = false end end end
      if free and not near(x, y, GAP) and not (K and (x - K[1]) ^ 2 + (y - K[2]) ^ 2 < 20) then
        foes = foes + 1; out[y][x] = foes % 7 == 0 and "L" or "m"; put[#put + 1] = { "m", x, y }
      end
    end
    for y = 1, #out do out[y] = table.concat(out[y]) end
    return out
  end

  -- 굴마다 세기(2027-01-01 사용자 결정): 포탈에서 가까운 굴은 쉽고 먼 굴은 어렵다. { 1굴 고리, 2굴 고리 }
  -- 목 섬은 토끼굴이 쉽고 호랑이굴이 어렵다(2027-01-02 사용자 결정, 전에는 반대)
  -- 토 섬은 굴 넷을 네모 꼴로 놓고 개(가까움) < 소 = 양 < 용(가장 멂)
  local RANKS = { [2] = { { 1, 3 }, { 4, 6 } }, [4] = { { 1, 3 }, { 3, 5 }, { 3, 5 }, { 5, 6 } } }
  -- 권장 레벨(표지판, 2027-01-02 사용자 결정: 5단위로 10레벨 구간). 2굴 고리 → 시작 레벨. 자동 사냥으로 키운 캐릭터를 굴 몬스터와 하나씩 싸우게 해 잰 값:
  -- 시작 = 2굴의 보통 몬스터를 혼자 이기는 레벨, 끝(+10) = 2굴의 왕을 잡는 무렵. 몬스터나 성장 수치를 바꾸면 다시 잰다
  M.DEN_LEVEL, M.DEN_SPAN = { [3] = 10, [5] = 20, [6] = 25 }, 10
  local WANT = M.DEN_AT                             -- 동물 번호 → 놓고 싶은 자리(map.lua)
  local function orderOf(home)                      -- 쉬운 굴부터 동물 번호
    if home == 1 then return { 3, 2 } end             -- 토끼 · 호랑이
    if home ~= 3 then return M.REGIONS[home].animals end
    return { 10, 1, 7, 4 }                            -- 개 · 소 · 양 · 용
  end
  local NEXT = { "1굴", "2굴" }

  -- ── 굴 안 ──
  local function open(d, x, y)
    local cx, cy = floor(x / M.DEN_CELL) + 1, floor(y / M.DEN_CELL) + 1
    local row = d.rows[cy]
    return row ~= nil and cx >= 1 and cx <= d.w and row:byte(cx) ~= 35
  end
  function M.denOpen(i, x, y, r)                     -- 바위에서 r 넘게 떨어진 바닥인가
    local d = M.dens[i]
    r = r or 0
    for k = 1, #M.doors[i] do                        -- 다음 굴 문(바위 속으로 난 입)
      local o = M.doors[i][k]
      if o.up and abs(x - o.x) < 46 and y > o.y - 60 and y <= o.y + r + 4 then return true end
    end
    return open(d, x - r, y - r * .6) and open(d, x + r, y - r * .6) and open(d, x - r, y + r * .6) and open(d, x + r, y + r * .6)
  end
  for i = 1, M.TOWN do M.doors[i] = {} end
  for home = 1, 5 do
    local list = orderOf(home)
    for q, animal in ipairs(list) do
      for n = 1, M.DEN_FLOORS do
        local i = M.denId(animal, n)
        local plan, rows = grow(PLANS[n][(q - 1) % #PLANS[n] + 1], 77 + animal * 31 + n), {}
        local flip = animal % 2 == 1
        for k = 1, #plan do rows[k] = flip and plan[k]:reverse() or plan[k] end
        local d = { id = i, animal = animal, floor = n, home = home, rows = rows, w = #rows[1], h = #rows, rank = q, ring = RANKS[#list][q][n], level = M.DEN_LEVEL[RANKS[#list][q][M.DEN_FLOORS]], marks = {} }
        M.dens[i], M.doors[i] = d, {}
        M.REGIONS[i] = { name = G.animalNames[animal + 1] .. "굴 " .. NEXT[n], animals = { animal }, den = true }
        M.paths[i], M.elites[i], M.gates[i], M.safe[i], M.hills[i], M.lakes[i], M.patches[i] = {}, {}, {}, {}, {}, {}, {}
        local C = M.DEN_CELL
        for y = 1, d.h do
          for x = 1, d.w do
            local c, px, py = rows[y]:sub(x, x), (x - .5) * C, (y - .5) * C
            if c == "I" then
              d.inX, d.inY = px, py - C * .7
              M.doors[i][#M.doors[i] + 1] = { x = px, y = py + 20, to = n > 1 and i - 1 or home, animal = animal, floor = n - 1, inX = px, inY = py - C * .7, down = true }
            elseif c == "O" then
              M.doors[i][#M.doors[i] + 1] = { x = px, y = py + C / 2, to = i + 1, animal = animal, floor = n + 1, inX = px, inY = py + C * 1.3, up = true }
            elseif c ~= "#" and c ~= "." then d.marks[#d.marks + 1] = { kind = c, x = px, y = py } end
          end
        end
        M.center[i], M.extent[i] = { x = d.w * C / 2, y = d.h * C / 2 }, d.h * C / 2
      end
    end
  end

  -- ── 섬의 동굴 문 자리: 큰길의 가로로 뻗은 곳 북쪽, 평평하고 비어 있는 곳. 큰길에서 문 앞까지 샛길을 낸다 ──
  M.DEN_W, M.DEN_H = 272, 380                        -- 동굴 그림의 반너비·높이(땅 자리에서 위로). 2027-01-02 사용자 요청 "더 화려하고 크게"로 1.7배
  M.SIGN_X, M.SIGN_Y = -238, 56                      -- 표지판 자리: 문에서 왼쪽 앞(오른쪽은 메뉴에 가린다)
  local function free(i, x, y, side)
    for py = y - M.DEN_H - 30, y + 90, 40 do
      for px = x - 322, x + 322, 46 do
        local foot = py > y - M.DEN_H * .7             -- 발치만 평평하면 된다(지붕 뒤로 언덕·못이 보이는 것은 괜찮다)
        if foot and (M.tier(i, px, py) > 0 or M.lakeAt(i, px, py, 24)) or not M.inside(i, px, py, foot and 90 or 40) or side and py < y and M.onRoad(i, px, py) then return false end
      end
    end
    if M.safeAt(i, x, y, 330) or M.nearGate(i, x, y, 430) then return false end
    for k = 1, 3 do local e = M.elites[i][k]; if (x - e.x) ^ 2 + (y - e.y) ^ 2 < 480 ^ 2 then return false end end
    local b = M.bosses[i]
    if (x - b.x) ^ 2 + (y - b.y) ^ 2 < 620 ^ 2 then return false end
    for _, o in ipairs(M.doors[i]) do if (x - o.x) ^ 2 + (y - o.y) ^ 2 < 800 ^ 2 then return false end end
    return true
  end
  local function lane(i, x, y0, y1)                  -- 문 앞 샛길이 평평한가
    for y = min(y0, y1), max(y0, y1), 30 do
      for k = -1, 1 do if M.tier(i, x + k * 60, y) > 0 or M.lakeAt(i, x + k * 60, y, 20) then return false end end
    end
    return true
  end
  local function apart(i, x1, y1, x2, y2)            -- (x1,y1)에서 길 위의 (x2,y2)로 가는 곧은 샛길이 다른 길에 나란히 붙지 않나(갈라지는 곳 둘레는 빼고)
    local d = max(abs(x2 - x1), abs(y2 - y1))
    local ux, uy = (x2 - x1) / d, (y2 - y1) / d
    local touch = 0
    for s = 0, d - 230, 32 do
      if M.onRoad(i, x1 + ux * s, y1 + uy * s) then return false end
      for k = -1, 1, 2 do if M.onRoad(i, x1 + ux * s - uy * 170 * k, y1 + uy * s + ux * 170 * k) then touch = touch + 1 end end
    end
    return touch <= 3
  end
  local function pave(i, p)                          -- 길 하나를 더한다(땅 그림·길 빠르기·지도에 함께 쓰인다)
    M.paths[i][#M.paths[i] + 1] = p
    for k = 1, #p - 3, 2 do
      local x1, y1, x2, y2, h = p[k], p[k + 1], p[k + 2], p[k + 3], p.half
      for cx = floor((min(x1, x2) - h) / CELL), floor((max(x1, x2) + h) / CELL) do
        for cy = floor((min(y1, y2) - h) / CELL), floor((max(y1, y2) + h) / CELL) do
          local key = cx * 1000 + cy
          local c = cells[i][key] or {}
          cells[i][key] = c
          local n = #c
          c[n + 1], c[n + 2], c[n + 3], c[n + 4], c[n + 5] = x1, y1, x2, y2, h
        end
      end
    end
  end
  -- 굴마다 놓고 싶은 자리에서 가장 가까운 빈 곳을 길 전체에서 찾는다. 가로 길이면 바로 위로, 세로 길이면 옆으로 나갔다 위로 가는 샛길을 낸다
  for home = 1, 5 do
    local list, count = orderOf(home), #M.paths[home]        -- 굴 샛길을 더하기 전의 길만 본다
    for q, animal in ipairs(list) do
      local want, prev, best, far = WANT[animal], home ~= 3 and M.doors[home][q - 1], nil, 1e18
      local function try(px, py, rx, ry, turn)               -- 문 자리 px, py · 길에서 갈라지는 자리 rx, ry
        local d = (px - want[1]) ^ 2 + (py - want[2]) ^ 2
        if d >= far or prev and px * px + py * py <= prev.x ^ 2 + prev.y ^ 2 then return end      -- 어려운 굴은 앞 굴보다 포탈에서 멀어야 한다
        if not lane(home, px, py, ry) or turn and not lane(home, (px + rx) / 2, ry - 60, ry + 60) or not free(home, px, py, true) then return end
        if turn then if not apart(home, px, ry, rx, ry) or not apart(home, px, py, px, ry + 230) then return end
        elseif not apart(home, px, py, rx, ry) then return end
        best, far = { px, py, rx, ry }, d
      end
      for n = 1, count do
        local p = M.paths[home][n]
        for k = 3, #p - 3, 2 do
          local x, y = p[k], p[k + 1]
          if y == p[k - 1] and y == p[k + 3] then
            local px = floor(x / 64) * 64 + 32
            for D = 352, 992, 64 do try(px, floor((y - D) / 32) * 32, px, y) end
          elseif x == p[k - 2] and x == p[k + 2] then
            local turn = floor(y / 64) * 64 + 32
            for D = 416, 864, 64 do
              for up = 128, 448, 64 do for side = -1, 1, 2 do try(floor((x + side * D) / 64) * 64 + 32, turn - up, x, turn, true) end end
            end
          end
        end
      end
      if best then
        local x, y = best[1], best[2]
        if best[3] == x then pave(home, { half = M.PATH, x, y + 10, x, (y + best[4]) / 2, x, best[4] })
        else pave(home, { half = M.PATH, x, y + 10, x, best[4], best[3], best[4] }) end
        M.doors[home][#M.doors[home] + 1] = { x = x, y = y, to = M.denId(animal, 1), animal = animal, floor = 1, inX = x, inY = y + 120, up = true, cave = true }
      else M.noDen = (M.noDen or "") .. G.animalNames[animal + 1] end
    end
  end
  -- 문에 발을 들였나: 위로 난 문은 입 속으로, 아래로 난 문은 바닥 끝으로
  function M.doorAt(i, x, y)
    local list = M.doors[i]
    for k = 1, #list do
      local o = list[k]
      if abs(x - o.x) < 48 and (o.up and y < o.y - 16 and y > o.y - 80 or o.down and y > o.y) then return o end
    end
  end
  function M.nearDoor(i, x, y, d)
    local list = M.doors[i]
    for k = 1, #list do local o = list[k]; if (x - o.x) ^ 2 + (y - o.y) ^ 2 < d * d then return o end end
  end
  function M.nearCave(i, x, y)                       -- 동굴 그림과 표지판을 가리거나 가려지는 자리(장식을 두지 않는다)
    local list = M.doors[i]
    for k = 1, #list do local o = list[k]; if o.cave and abs(x - o.x) < 390 and y > o.y - 560 and y < o.y + 290 then return true end end
    return false
  end
  -- 동굴 바위와 표지판은 지나갈 수 없다(문 입만 빼고)
  function M.caveBlock(i, x, y)
    local list = M.doors[i]
    for k = 1, #list do
      local o = list[k]
      local dx, dy = x - o.x, y - o.y
      if o.cave and dy < 4 and dy > -M.DEN_H * .7 and abs(dx) < M.DEN_W - 14 and not (abs(dx) < 46 and dy > -80) then return true end
      if o.cave and abs(dx - M.SIGN_X) < 40 and abs(dy - M.SIGN_Y + 6) < 22 then return true end
    end
    return false
  end
  -- 문 너머에 서는 자리
  function M.doorLanding(from, to)
    local list = M.doors[to]
    for k = 1, #list do if list[k].to == from then return list[k].inX, list[k].inY end end
  end
  -- 저장해 둔 자리가 굴 벽 속이면(굴 모양이 바뀐 옛 저장) 들어온 문 앞으로
  function M.fixDen(i, x, y)
    local d = M.dens[i]
    if not d or M.denOpen(i, x, y, 20) then return x, y end
    return d.inX, d.inY
  end
end
