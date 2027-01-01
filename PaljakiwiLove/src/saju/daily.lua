-- 내 사주 쉬운 풀이와 오늘의 운세(2027-01-01 사용자 요청: 만세력 기준, 어려운 말 없이 흥미로운 것만). 순수 Lua(love.* 미참조).
-- 전통에서 온 것: 일진(그날의 일주), 내 일간과 그날 천간의 십신, 지지의 합·충·형, 신살(도화·역마·화개·천을귀인·괴강).
-- 게임이 지은 것: 풀이 문구, 별 수, 쉬운 별 이름. 게임 능력치에는 아무 영향이 없다.
local G = require("src.saju.ganji")
local S = require("src.saju.saju")
local D = {}
local floor, min, max = math.floor, math.min, math.max

-- ── 내 사주: 일간(나)마다 성격 두 문장 · 연애 · 돈 ──
D.ME = {
  { "한번 정한 길은 끝까지 가는 뚝심파. 새로운 일을 시작할 때 가장 빛나요.", "먼저 다가가 든든하게 지켜요", "새 일을 벌일 때 돈이 따라요" },
  { "부드러워 보여도 속은 끈질긴 사람. 어디서든 길을 찾아내요.", "천천히 스며들어 오래가요", "사람 인연이 돈이 돼요" },
  { "들어서기만 해도 분위기가 환해져요. 솔직함이 가장 큰 매력이에요.", "좋아하면 바로 티가 나요", "잘 벌고 시원하게 써요" },
  { "겉은 차분해도 속은 따뜻한 불씨. 남의 작은 변화도 금방 알아채요.", "말없이 챙기는 다정한 타입", "한 우물을 파면 크게 모여요" },
  { "쉽게 흔들리지 않는 묵직한 사람. 힘들 때 가장 먼저 떠오르는 얼굴이에요.", "느리지만 한번 주면 안 변해요", "차곡차곡 쌓는 저축왕" },
  { "사람을 품고 길러 내는 다정함. 덕분에 잘된 사람이 많아요.", "세심하게 돌보는 포근한 사랑", "알뜰해서 새는 돈이 없어요" },
  { "옳고 그름이 분명한 의리파. 결단이 빠르고 행동이 시원해요.", "돌려 말하지 않는 직진형", "큰 승부에 강해요" },
  { "좋은 것을 알아보는 눈을 가졌어요. 작은 부분까지 빈틈없어요.", "눈이 높은 만큼 깊게 사랑해요", "안목이 곧 재산이에요" },
  { "생각이 넓고 자유로운 사람. 낯선 곳에서 더 큰 힘이 나요.", "친구처럼 편한 사랑이 좋아요", "크게 돌고 크게 들어와요" },
  { "조용하지만 누구보다 깊이 생각해요. 남들이 못 본 것을 먼저 알아채요.", "상대 마음을 먼저 읽어요", "정보가 빨라 기회를 잡아요" },
}
-- 타고난 별(신살의 쉬운 이름). 삼합 묶음(목·화·금·수)마다 도화·역마·화개 지지
local PEACH, HORSE, CANOPY = { 0, 3, 6, 9 }, { 5, 8, 11, 2 }, { 7, 10, 1, 4 }
local NOBLE = { { 1, 7 }, { 0, 8 }, { 11, 9 }, { 11, 9 }, { 1, 7 }, { 0, 8 }, { 1, 7 }, { 6, 2 }, { 5, 3 }, { 5, 3 } }   -- 천을귀인: 일간마다 두 지지
D.STARS = {
  noble = { "귀인별", "도움 운" }, peach = { "매력별", "인기쟁이" }, horse = { "여행별", "모험가" },
  chief = { "대장별", "카리스마" }, canopy = { "예술별", "감각파" }, late = { "노력별", "대기만성" },     -- late: 다른 별이 없을 때(전통 이름 아님)
}
local function trioOf(b)
  for n = 1, 4 do local t = G.trios[n]; if t[1] == b or t[2] == b or t[3] == b then return n end end
end
-- 연지·일지를 기준으로 나머지 기둥에서 찾는다. 많아야 셋(귀한 차례로)
function D.stars(p)
  local has = {}
  for _, base in ipairs({ 1, 3 }) do
    local n = trioOf(G.branch(p[base]))
    for i = 1, 4 do
      if i ~= base and p[i] >= 0 then
        local b = G.branch(p[i])
        if b == PEACH[n] then has.peach = true end
        if b == HORSE[n] then has.horse = true end
        if b == CANOPY[n] then has.canopy = true end
      end
    end
  end
  local noble = NOBLE[G.stem(p[3]) + 1]
  for i = 1, 4 do if p[i] >= 0 and (G.branch(p[i]) == noble[1] or G.branch(p[i]) == noble[2]) then has.noble = true end end
  local day = G.name(p[3])
  has.chief = day == "庚辰" or day == "庚戌" or day == "壬辰" or day == "壬戌" or day == "戊戌"       -- 괴강
  local out = {}
  for _, k in ipairs({ "noble", "peach", "chief", "horse", "canopy" }) do if has[k] and #out < 3 then out[#out + 1] = k end end
  if #out == 0 then out[1] = "late" end
  return out
end
-- 내 사주 한 장: 나(두 줄) · 성격 · 연애 · 돈 · 단짝 띠 · 별 · 가장 많은 오행
function D.read(p)
  local me = G.stem(p[3])
  local t, define = D.ME[me + 1], S.define(p)
  local cut = define:find(" · ", 1, true)
  local f = S.friends(G.branch(p[1]))
  local counts = S.elements(p)
  return {
    who = define:sub(1, cut - 1), nick = define:sub(cut + #" · "), element = G.stemElement(p[3]), zodiac = G.branch(p[1]),
    story = t[1], love = t[2], money = t[3], stars = D.stars(p), counts = counts, most = S.most(counts),
    friends = G.animalNames[f[1] + 1] .. " · " .. G.animalNames[f[2] + 1] .. " · " .. G.animalNames[f[3] + 1],
  }
end

-- ── 오늘의 운세(2027-01-01 사용자 결정: 재물운·연애운·건강운 셋만, 한 줄씩 아주 짧게) ──
-- 십신: 내 일간이 그날 천간을 만나는 사이. 오행 차이 0 같음 · 1 내가 낳음 · 2 내가 이김 · 3 나를 이김 · 4 나를 낳음, 음양이 같으면 앞, 다르면 뒤
D.GODS = {                                         -- 별(재물·연애·건강)
  { 3, 3, 4 }, { 2, 3, 4 },                        -- 비견 · 겁재
  { 4, 4, 5 }, { 3, 4, 3 },                        -- 식신 · 상관
  { 5, 4, 3 }, { 4, 4, 3 },                        -- 편재 · 정재
  { 2, 3, 2 }, { 3, 4, 3 },                        -- 편관 · 정관
  { 3, 2, 3 }, { 3, 3, 5 },                        -- 편인 · 정인
}
function D.god(me, stem) return (floor(stem / 2) - floor(me / 2)) % 5 * 2 + (me % 2 == stem % 2 and 1 or 2) end
-- 내 일지가 그날 지지를 만나는 사이: 별에 더하는 값
D.BONDS = {
  pair = { 0, 1, 1 }, clash = { -1, -1, -1 }, trio = { 1, 1, 0 }, punish = { 0, -1, -1 },     -- 육합 · 충 · 삼합의 두 글자 · 형
  same = { 0, 0, 1 }, peach = { 0, 1, 0 }, horse = { 1, 0, 0 }, calm = { 0, 0, 0 },          -- 같은 글자 · 도화 · 역마 · 없음
}
function D.bond(mine, today)
  if (mine + today) % 12 == 1 then return "pair" end
  if G.clash(mine, today) then return "clash" end
  if mine == today then return "same" end
  local n = trioOf(mine)
  if n == trioOf(today) then return "trio" end
  if G.punish(mine, today) then return "punish" end
  return today == PEACH[n] and "peach" or today == HORSE[n] and "horse" or "calm"
end
-- 이름 · 별 1~2개 · 3개 · 4~5개일 때의 한 줄 넷씩
D.AREAS = {
  { "재물운", { "충동구매만 참으면 이득!", "오늘은 지갑을 쉬게 해요", "큰돈 쓸 일은 내일로", "영수증을 한 번 더 봐요" },
    { "나간 만큼 다시 들어와요", "계획대로 쓰면 넉넉해요", "작은 절약이 빛나요", "공짜 커피 정도의 행운" },
    { "뜻밖의 행운이 들어와요", "좋은 물건을 싸게 만나요", "노력한 만큼 돌아와요", "반가운 소식이 돈이 돼요" } },
  { "연애운", { "서운한 말은 하루만 참아요", "혼자만의 시간이 약이에요", "답장이 늦어도 괜찮아요", "오늘은 들어 주는 쪽이 이겨요" },
    { "안부 한마디가 통해요", "편하게 웃으면 가까워져요", "칭찬 하나면 충분해요", "익숙한 사람이 새로워 보여요" },
    { "눈이 마주치면 좋은 신호!", "마음을 전하기 좋은 날", "매력이 반짝이는 날", "반가운 사람을 만나요" } },
  { "건강운", { "일찍 자는 게 최고예요", "무리하지 말고 쉬어 가요", "따뜻하게 입고 나가요", "잠깐 눈을 쉬게 해요" },
    { "물을 자주 마셔요", "가볍게 걸으면 개운해요", "기지개 한 번이면 충분해요", "제때 먹으면 든든해요" },
    { "몸이 가벼운 날이에요", "움직일수록 힘이 나요", "잘 먹고 잘 자는 날", "기운이 넘쳐요!" } },
}
-- p: 내 사주 네 기둥. 같은 사람의 같은 날은 언제나 같은 운세다
function D.fortune(p, year, month, day)
  local today = S.pillars(year, month, day, -1)[3]
  local god, bond = D.god(G.stem(p[3]), G.stem(today)), D.bond(G.branch(p[3]), G.branch(today))
  local mix = p[1] + p[2] * 3 + p[3] * 7 + today + floor(today / 4)
  local out = { card = today, god = god, bond = bond, stars = {}, lines = {} }
  for k = 1, 3 do
    local n = max(1, min(5, D.GODS[god][k] + D.BONDS[bond][k]))
    out.stars[k] = n
    out.lines[k] = D.AREAS[k][n <= 2 and 2 or n == 3 and 3 or 4][(mix + k * 5) % 4 + 1]
  end
  return out
end
return D
