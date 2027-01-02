-- 십이지 창 초상화(2027-01-02 사용자 결정): 화질 좋은 그림에 아주 살짝만 픽셀풍. 등급마다 크기가 달라 새끼 < 성체 < 왕 < 영수가 한눈에 보인다.
-- 그림 한 장(ui/portraits.png)과 자리표(portraitdata.lua)는 tools/art/portraits.py가 만든다. 십이지 창 밖(전장·동물 정보창)은 픽셀 그림 그대로다.
local Data = require("src.view.portraitdata")
local P = {}
local lg = love.graphics
local sheet
local quads = {}                                   -- [등급][동물 번호 + 1]

function P.load()
  sheet = lg.newImage("assets/art/ui/portraits.png"); sheet:setFilter("linear", "linear")
  for t = 1, #Data do
    quads[t] = {}
    for i, d in pairs(Data[t]) do quads[t][i] = lg.newQuad(d[1], d[2], d[3], d[4], sheet:getDimensions()) end
  end
end
function P.has(a, t) return quads[t] ~= nil and quads[t][a + 1] ~= nil end
-- cx: 가로 가운데, foot: 발끝 높이. 등급 사이 크기 차이는 그림에 들어 있다. 초상화가 없으면(계절 신수) false
function P.draw(a, t, cx, foot, scale)
  if not P.has(a, t) then return false end
  local d = Data[t][a + 1]
  scale = (scale or 1) / Data.dense
  lg.draw(sheet, quads[t][a + 1], math.floor(cx - d[3] * scale / 2 + .5), math.floor(foot - d[4] * scale + .5), 0, scale, scale)
  return true
end

return P
