-- 간지(천간·지지) 기본 표와 명식 계산. 순수 Lua(love.* 미참조). 천명록 Ganji.cs에서 옮겼다.
-- LÖVE 11.5는 LuaJIT(Lua 5.1)이라 //, ~ 연산자가 없다. 정수 나눗셈은 math.floor를 쓴다.
-- 명식 카드 = 60갑자 번호 0..59(甲子 = 0). 천간 = card % 10, 지지 = card % 12.
-- 번호는 모두 0부터 센다. 표는 Lua 표라 1부터 들어 있으니 꺼낼 때 [번호 + 1]로 읽는다.
-- 표와 지지 관계는 전통에서 가져왔고, 공명·음양 전환·리롤은 천명록이 만든 게임 개념이다(docs/SAJU.md).
local G = {}

G.stems       = { "甲", "乙", "丙", "丁", "戊", "己", "庚", "辛", "壬", "癸" }
G.branches    = { "子", "丑", "寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥" }
G.stemNames   = { "갑", "을", "병", "정", "무", "기", "경", "신", "임", "계" }
G.branchNames = { "자", "축", "인", "묘", "진", "사", "오", "미", "신", "유", "술", "해" }
G.elementNames = { "목", "화", "토", "금", "수" }
G.elementHanja = { "木", "火", "土", "金", "水" }
G.animalNames = { "쥐", "소", "호랑이", "토끼", "용", "뱀", "말", "양", "원숭이", "닭", "개", "돼지" }
-- 그림 파일 이름(assets/art/<단계>/<id>.png)
G.animalIds = { "rat", "ox", "tiger", "rabbit", "dragon", "snake", "horse", "goat", "monkey", "rooster", "dog", "pig" }
-- 지지 오행(0 목, 1 화, 2 토, 3 금, 4 수)
G.branchElements = { 4, 2, 0, 0, 2, 1, 1, 2, 3, 3, 2, 4 }
-- 같은 오행의 반대 음양 지지: 子↔亥, 丑↔辰, 寅↔卯, 巳↔午, 未↔戌, 申↔酉 (음양 전환에 쓴다)
G.oppositeBranch = { 11, 4, 3, 2, 1, 6, 5, 10, 9, 8, 7, 0 }

-- 지지 관계(전통)
-- 삼합: 亥卯未 목, 寅午戌 화, 巳酉丑 금, 申子辰 수 / 방합: 寅卯辰 봄, 巳午未 여름, 申酉戌 가을, 亥子丑 겨울
G.trios   = { { 11, 3, 7 }, { 2, 6, 10 }, { 5, 9, 1 }, { 8, 0, 4 } }
G.seasons = { { 2, 3, 4 }, { 5, 6, 7 }, { 8, 9, 10 }, { 11, 0, 1 } }
-- 충: 정반대 글자(6칸 차이) / 자형: 辰辰·午午·酉酉·亥亥
G.selfPunishBranches = { [4] = true, [6] = true, [9] = true, [11] = true }

function G.stem(card) return card % 10 end
function G.branch(card) return card % 12 end
function G.stemElement(card) return math.floor(card % 10 / 2) end
function G.branchElement(card) return G.branchElements[card % 12 + 1] end
-- 60갑자는 천간·지지 음양이 항상 같다
function G.isYang(card) return card % 10 % 2 == 0 end
-- 천간·지지 번호 → 60갑자 번호 (Lua의 %는 음수도 0..59로 돌려준다)
function G.index(stem, branch) return (6 * stem - 5 * branch) % 60 end
function G.name(card) return G.stems[card % 10 + 1] .. G.branches[card % 12 + 1] end

-- 공명(게임 개념): 한 기둥의 천간·지지 오행이 같다(예: 壬子 수·수)
function G.resonates(card) return G.stemElement(card) == G.branchElement(card) end

-- 명식 네 기둥: 60갑자에서 독립 균등 추첨. draw(n)은 0..n-1을 돌려준다.
function G.deal(draw)
  return { draw(60), draw(60), draw(60), draw(60) }
end

-- 음양 전환(게임 개념): 천간 음양을 뒤집고 지지를 같은 오행의 반대 음양으로 바꾼다. 공명 여부는 그대로다.
function G.flip(card)
  local s = card % 10
  local stem = s % 2 == 0 and s + 1 or s - 1
  local branch = G.oppositeBranch[card % 12 + 1]
  for candidate = stem, 59, 10 do
    if candidate % 12 == branch then return candidate end
  end
  return card
end

-- 지지별 공명 기둥 수(표 [지지 + 1], 길이 12). 천명록 소환: 같은 동물 공명 1·2·3·4개 → 새끼·성체·왕·영수
function G.resonanceCounts(hand)
  local counts = { 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0 }
  for _, card in ipairs(hand) do
    if G.resonates(card) then
      local b = card % 12 + 1
      counts[b] = counts[b] + 1
    end
  end
  return counts
end

function G.clash(a, b) return (a % 12 - b % 12) % 12 == 6 end
function G.selfPunish(a, b) return a % 12 == b % 12 and G.selfPunishBranches[a % 12] == true end
-- 육합(전통): 子丑·寅亥·卯戌·辰酉·巳申·午未 — 두 지지 번호의 합이 12로 나눠 1이 남는다
function G.sixPair(a, b) return a % 12 ~= b % 12 and (a % 12 + b % 12) % 12 == 1 end
-- 형(전통, 자형 뺀 것): 삼형 寅巳申·丑戌未(그중 둘), 상형 子卯
local punishGroup = { [2] = 1, [5] = 1, [8] = 1, [1] = 2, [10] = 2, [7] = 2, [0] = 3, [3] = 3 }
function G.punish(a, b)
  a, b = a % 12, b % 12
  return a ~= b and punishGroup[a] ~= nil and punishGroup[a] == punishGroup[b]
end

-- 네 기둥 지지에 삼합(0–3)·방합(4–7)이 있으면 그 번호, 없으면 -1
function G.combo(hand)
  local has = {}
  for _, card in ipairs(hand) do has[card % 12] = true end
  for i = 0, 7 do
    local group = i < 4 and G.trios[i + 1] or G.seasons[i - 3]
    if has[group[1]] and has[group[2]] and has[group[3]] then return i end
  end
  return -1
end

return G
