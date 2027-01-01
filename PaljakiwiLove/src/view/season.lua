-- 계절 신수(봄·여름·가을·겨울) 임시 그림(2027-01-01): 그림 파일이 아직 없어 코드로 만든 둥근 정령. Codex 그림이 오면 이 파일을 지우고 R.HOLY의 look을 그 경로로 바꾼다.
-- 32×32칸을 2배로 늘려 64×64로 만든다(한 칸 = 2px). 왼쪽을 본다.
local Season = {}
local floor, sqrt, abs = math.floor, math.sqrt, math.abs
local INK = { .09, .08, .12 }
local LOOK = {                                     -- 밝은색, 바탕, 어두운색
  ["season/spring"] = { { .72, .93, .55 }, { .46, .79, .43 }, { .27, .58, .36 } },
  ["season/summer"] = { { 1, .72, .42 }, { .95, .43, .26 }, { .74, .24, .2 } },
  ["season/autumn"] = { { 1, .9, .52 }, { .92, .71, .27 }, { .71, .47, .16 } },
  ["season/winter"] = { { .76, .9, 1 }, { .42, .66, .96 }, { .25, .43, .8 } },
}
local function paint(name, c)
  local px = {}
  local function put(x, y, col) if x >= 1 and x <= 30 and y >= 1 and y <= 30 then px[y * 32 + x] = col end end
  local function blob(cx, cy, rx, ry, col) for y = floor(cy - ry), floor(cy + ry + 1) do for x = floor(cx - rx), floor(cx + rx + 1) do if ((x - cx) / rx) ^ 2 + ((y - cy) / ry) ^ 2 <= 1 then put(x, y, col) end end end end
  local W, PINK, YEL, RED, LEAF = { 1, 1, 1 }, { 1, .62, .74 }, { 1, .86, .34 }, { .86, .3, .2 }, { .36, .72, .36 }
  -- 꼬리와 몸: 왼쪽 위가 밝고 오른쪽 아래가 어둡다
  blob(25, 25, 3.4, 2.6, c[3]); blob(28, 22, 1.8, 2.2, c[2])
  for y = 8, 29 do for x = 4, 27 do
    local d = ((x - 15.5) / 10.4) ^ 2 + ((y - 19) / 9.4) ^ 2
    if d <= 1 then
      local l = ((x - 11.5) / 10.4) ^ 2 + ((y - 14.5) / 9.4) ^ 2
      put(x, y, l < .3 and c[1] or l > 1.05 and c[3] or c[2])
    end
  end end
  blob(11, 28.5, 2.6, 1.4, c[3]); blob(20, 28.5, 2.6, 1.4, c[3])        -- 발
  if name == "season/spring" then                  -- 새싹 둘과 꽃
    for y = 5, 10 do put(15, y, LEAF) end
    blob(11, 5, 3.6, 1.9, LEAF); blob(19, 4, 3.6, 1.9, LEAF); put(10, 4, c[1]); put(11, 4, c[1]); put(18, 3, c[1]); put(19, 3, c[1])
    for _, q in ipairs({ { 0, -2 }, { 2, 0 }, { 0, 2 }, { -2, 0 } }) do blob(23 + q[1], 12 + q[2], 1.3, 1.3, PINK) end
    blob(23, 12, .9, .9, YEL)
  elseif name == "season/summer" then              -- 불꽃 머리
    for _, q in ipairs({ { 9, 4, 6 }, { 15.5, 1, 9 }, { 22, 4, 6 } }) do
      for y = q[2], 12 do local w = (y - q[2]) / q[3] * 3.4; for x = floor(q[1] - w + .5), floor(q[1] + w + .5) do put(x, y, abs(x - q[1]) < w * .45 and y > q[2] + 2 and YEL or { 1, .58, .22 }) end end
    end
  elseif name == "season/autumn" then              -- 단풍잎
    for _, q in ipairs({ { -6, -1 }, { -4, -5 }, { 0, -7 }, { 4, -5 }, { 6, -1 } }) do
      for k = 0, 8 do blob(15.5 + q[1] * k / 8, 9 + q[2] * k / 8, 1.5 - k * .1, 1.5 - k * .1, RED) end
    end
    for y = 4, 11 do put(15, y, { 1, .62, .3 }) end
  else                                             -- 눈 모자와 얼음 뿔
    for _, q in ipairs({ { 10, 3 }, { 15.5, 1 }, { 21, 3 } }) do for y = q[2], 10 do local w = (y - q[2]) / 8 * 2.2; for x = floor(q[1] - w + .5), floor(q[1] + w + .5) do put(x, y, x < q[1] and { .88, .97, 1 } or { .6, .82, 1 }) end end end
    blob(15.5, 11.5, 8.6, 2.6, W); blob(8.5, 13, 2, 1.8, W); blob(22.5, 13, 2, 1.8, W)
  end
  -- 얼굴: 왼쪽을 본다
  for _, x in ipairs({ 9, 16 }) do for y = 17, 20 do put(x, y, INK); put(x + 1, y, INK) end; put(x, 17, W) end
  put(7, 22, PINK); put(8, 22, PINK); put(18, 22, PINK); put(19, 22, PINK)
  put(12, 21, INK); put(13, 22, INK); put(14, 21, INK)
  local data = love.image.newImageData(64, 64)
  for y = 0, 31 do for x = 0, 31 do
    local col = px[y * 32 + x]
    if not col and (px[y * 32 + x - 1] or px[y * 32 + x + 1] or px[y * 32 + x - 32] or px[y * 32 + x + 32]) then col = INK end      -- 먹 테두리
    if col then for k = 0, 3 do data:setPixel(x * 2 + k % 2, y * 2 + floor(k / 2), col[1], col[2], col[3], 1) end end
  end end
  local img = love.graphics.newImage(data)
  img:setFilter("nearest", "nearest")
  return { img = img, data = data, pixel = true, cx = 32, cy = 32, foot = 62, w = 62, h = 62 }
end
function Season.load(Art) for name, c in pairs(LOOK) do Art.put(name, paint(name, c)) end end
return Season
