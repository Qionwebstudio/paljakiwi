-- 섬 땅 타일 합본(8칸 × 5줄) → 게임용 타일 띠 128×80(칸마다 16×16). Python 없는 컴퓨터용, 창 없음.
--   lovec tools/art/tile_cut <합본.png> <게임용.png> [Codex 칸 그대로.png]
-- 게임용은 경계 16칸 두 묶음을 compose.lua로 다시 합성한 것.
-- 칸 찾기: 불투명 칸 수의 가로·세로 투영에서 최댓값의 절반을 넘는 구간 = 칸(틈의 색 번짐은 듬성해서 빠진다).
-- 줄이기: 칸을 16×16으로 나눠 각 조각의 가운데 근처 3×3 평균(칸 그림이 이미 큰 픽셀이라 가운데를 읽으면 깨끗하다).
local function load(path)
  local f = assert(io.open(path, "rb")); local s = f:read("*a"); f:close()
  return love.image.newImageData(love.filesystem.newFileData(s, "a.png"))
end
local function runs(count, n, want)
  local top = 0
  for i = 0, n - 1 do if count[i] > top then top = count[i] end end
  local out, start = {}, nil
  for i = 0, n do
    local on = i < n and count[i] > top * .5
    if on and not start then start = i elseif not on and start then
      if i - start > 40 then out[#out + 1] = { start, i - 1 } end
      start = nil
    end
  end
  return out
end
function love.load(args)
  local d = load(args[1])
  local w, h = d:getDimensions()
  local cols, rows = {}, {}
  for x = 0, w - 1 do cols[x] = 0 end
  for y = 0, h - 1 do rows[y] = 0 end
  for y = 0, h - 1 do for x = 0, w - 1 do
    local _, _, _, a = d:getPixel(x, y)
    if a > .95 then cols[x] = cols[x] + 1; rows[y] = rows[y] + 1 end
  end end
  local cx, cy = runs(cols, w), runs(rows, h)
  if #cx ~= 8 or #cy ~= 5 then print(("칸 %d열 × %d줄: 8×5가 아니다. 멈춤"):format(#cx, #cy)); love.event.quit(1); return end
  local out = love.image.newImageData(128, 80)
  for r = 1, 5 do for c = 1, 8 do
    local x0, x1, y0, y1 = cx[c][1], cx[c][2], cy[r][1], cy[r][2]
    local sw, sh = (x1 - x0 + 1) / 16, (y1 - y0 + 1) / 16
    for ty = 0, 15 do for tx = 0, 15 do
      local px, py = math.floor(x0 + (tx + .5) * sw), math.floor(y0 + (ty + .5) * sh)
      local R, G, B = 0, 0, 0
      for oy = -1, 1 do for ox = -1, 1 do local pr, pg, pb = d:getPixel(px + ox, py + oy); R, G, B = R + pr, G + pg, B + pb end end
      out:setPixel((c - 1) * 16 + tx, (r - 1) * 16 + ty, R / 9, G / 9, B / 9, 1)
    end end
  end end
  if args[3] then local f = assert(io.open(args[3], "wb")); f:write(out:encode("png"):getString()); f:close() end
  require("compose").run(out)
  print(("칸 %dx%d 근처"):format(cx[1][2] - cx[1][1] + 1, cy[1][2] - cy[1][1] + 1))
  local f = assert(io.open(args[2], "wb")); f:write(out:encode("png"):getString()); f:close()
  love.event.quit()
end
