-- 손그림 → 작은 픽셀 그림(몸 면적 맞춤). Python이 없는 컴퓨터용으로 pixel_grid.py --area를 Lua로 옮긴 것(색 수 제한은 없음).
--   lovec tools/art/monster_pixel <원본폴더> <결과폴더> <칸 수> [<칸 수2> <결과폴더2> ...]
--   원본폴더 안의 하위 폴더(동물 이름)마다 *.png를 읽어 결과폴더/<파일 이름>으로 저장한다.
--   칸 수 앞에 s를 붙이면(예: s100) 몸 면적 대신 몸의 긴 변을 그 칸 수로 맞춘다.
-- 결과: 반투명 없음(알파 128 기준), 몸 면적(불투명 칸 수)을 목표 ±1%로, 투명 여백 잘라 사방 6px.
local floor, ceil, sqrt, max, min = math.floor, math.ceil, math.sqrt, math.max, math.min

local function load(path)
  local f = assert(io.open(path, "rb")); local s = f:read("*a"); f:close()
  return love.image.newImageData(love.filesystem.newFileData(s, "a.png"))
end
-- 원본을 표로(곱한 알파) 한 번만 읽는다
local function grab(d)
  local w, h = d:getDimensions()
  local R, G, B, A = {}, {}, {}, {}
  for y = 0, h - 1 do for x = 0, w - 1 do
    local r, g, b, a = d:getPixel(x, y)
    local i = y * w + x
    R[i], G[i], B[i], A[i] = r * a, g * a, b * a, a
  end end
  return { w = w, h = h, R = R, G = G, B = B, A = A }
end
-- 배율 k로 상자 평균 축소. 돌려주는 값: 칸 표, 너비, 높이, 불투명 칸 수
local function shrink(s, k)
  local nw, nh = max(1, ceil(s.w * k)), max(1, ceil(s.h * k))
  local out, area = {}, 0
  for y = 0, nh - 1 do
    local y0, y1 = floor(y / k), min(s.h, max(floor(y / k) + 1, floor((y + 1) / k)))
    for x = 0, nw - 1 do
      local x0, x1 = floor(x / k), min(s.w, max(floor(x / k) + 1, floor((x + 1) / k)))
      local r, g, b, a, n = 0, 0, 0, 0, 0
      for yy = y0, y1 - 1 do for xx = x0, x1 - 1 do
        local i = yy * s.w + xx
        r, g, b, a, n = r + s.R[i], g + s.G[i], b + s.B[i], a + s.A[i], n + 1
      end end
      if n > 0 and a / n > .5 then out[y * nw + x] = { r / a, g / a, b / a }; area = area + 1 end
    end
  end
  return out, nw, nh, area
end
local function fit(s, target, side)
  if side then                                   -- 긴 변을 side칸으로(몸 크기 기준)
    local x0, y0, x1, y1 = s.w, s.h, 0, 0
    for i = 0, s.w * s.h - 1 do if s.A[i] > .5 then local x, y = i % s.w, floor(i / s.w); x0, y0, x1, y1 = min(x0, x), min(y0, y), max(x1, x), max(y1, y) end end
    local out, nw, nh, area = shrink(s, side / max(x1 - x0 + 1, y1 - y0 + 1))
    return out, nw, nh, area
  end
  local full = 0
  for i = 0, s.w * s.h - 1 do if s.A[i] > .5 then full = full + 1 end end
  local k = sqrt(target / full)
  local out, nw, nh, area
  for _ = 1, 12 do
    out, nw, nh, area = shrink(s, k)
    if math.abs(area - target) <= target * .01 then break end
    k = k * sqrt(target / area) * (area > target and .998 or 1.002)
  end
  return out, nw, nh, area
end
local function save(out, nw, nh, path)
  local x0, y0, x1, y1 = nw, nh, -1, -1
  for i, _ in pairs(out) do
    local x, y = i % nw, floor(i / nw)
    x0, y0, x1, y1 = min(x0, x), min(y0, y), max(x1, x), max(y1, y)
  end
  local d = love.image.newImageData(x1 - x0 + 13, y1 - y0 + 13)
  for i, c in pairs(out) do d:setPixel(i % nw - x0 + 6, floor(i / nw) - y0 + 6, c[1], c[2], c[3], 1) end
  local f = assert(io.open(path, "wb")); f:write(d:encode("png"):getString()); f:close()
end

function love.load(args)
  local src = args[1]
  local jobs = {}
  for i = 2, #args - 1, 2 do
    local t = args[i + 1]
    jobs[#jobs + 1] = { dir = args[i], target = tonumber((t:gsub("^s", ""))), side = t:sub(1, 1) == "s" }
  end
  local list = io.popen('dir /b /s "' .. src:gsub("/", "\\") .. '\\*.png"')
  local n, worst = 0, 0
  for path in list:lines() do
    local name = path:match("([^\\]+)%.png$")
    local s = grab(load(path))
    for _, j in ipairs(jobs) do
      local out, nw, nh, area = fit(s, j.target, j.side and j.target)
      save(out, nw, nh, j.dir .. "/" .. name .. ".png")
      if not j.side then worst = max(worst, math.abs(area - j.target) / j.target) end
    end
    n = n + 1
  end
  list:close()
  print(("그림 %d장 변환, 면적 차이 최대 %.2f%%"):format(n, worst * 100))
  love.event.quit()
end
