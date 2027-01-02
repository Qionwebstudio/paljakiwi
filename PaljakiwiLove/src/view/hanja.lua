-- 전장의 오행 한자(2027-01-02 사용자 요청): 명식판과 같은 붓글씨(kai-board)를 굵은 테두리로 다듬은 그림에 색을 입혀 그린다.
-- 체력 막대 오른쪽의 강·약 한자와, 데미지 숫자 왼쪽의 "어떤 오행으로 때렸나"에 쓴다. 그림은 tools/art/hanja_brush.py가 만든다.
local H = { SIZE = { 30, 24, 48 } }                -- 크기 셋(테두리 포함): 1 보통 · 2 작게(부하) · 3 크게(대장 치명타)
H.TINT = { { .42, .92, .46 }, { 1, .5, .3 }, { .8, .8, .84 }, { 1, .82, .3 }, { .42, .7, 1 } }      -- 목 초록 · 화 주홍 · 토 회색 · 금 금색 · 수 파랑(어두운 땅에서도 보이게 밝은 쪽)
local lg = love.graphics
local floor = math.floor
local sheet
local quads, empty = {}, {}                        -- empty: 속이 빈 글자(색 없이 흰 테만)
function H.load()
  sheet = lg.newImage("assets/art/ui/hanja.png"); sheet:setFilter("linear", "linear")
  local y, half = 0, H.SIZE[1] + H.SIZE[2] + H.SIZE[3]
  for s = 1, #H.SIZE do
    local c = H.SIZE[s]
    quads[s], empty[s] = {}, {}
    for e = 1, 5 do quads[s][e] = lg.newQuad((e - 1) * c, y, c, c, sheet:getDimensions()); empty[s][e] = lg.newQuad((e - 1) * c, half + y, c, c, sheet:getDimensions()) end
    y = y + c
  end
end
-- e: 오행 1~5, (x, y): 왼쪽 위, c: 색(없으면 그 오행 색, H.EMPTY = 색 없이 속이 빈 글자)
H.EMPTY = { 1, 1, 1 }
function H.draw(e, size, x, y, c, a)
  c = c or H.TINT[e]
  lg.setColor(c[1], c[2], c[3], a or 1); lg.draw(sheet, (c == H.EMPTY and empty or quads)[size][e], floor(x + .5), floor(y + .5))
end
return H
