-- 얻은 능력치 알림(gainpop.lua)의 오행 아이콘(2027-01-02 사용자 요청): 초록 하트(목, 18칸 × 2 = 36px)와 크기를 모두 맞췄다.
-- 모양과 색은 icons/stat-*.png와 같고, 늘리면 픽셀이 깨져서 18칸으로 다시 찍었다. 몬스터 위·창 안의 아이콘은 stat-*.png 그대로 쓴다.
local K = { 0, 0, 0 }
local A = {}
A.SIZE = 18                                        -- 하트의 긴 쪽 칸 수
-- 화 · 토 · 금 · 수 (목은 icons/stat-wood 그대로)
A.STAT = { false,
  { { ".........kkk......", "......kkkllrk.....", "....kkwwlrkk...k..", "...kwwwwlk...kkrk.", "..kwwwlrk..kklrrk.", "..kwwrkk..kllrrk..", ".kllkk..kkwlrkk...", ".krk...kwwlrk.....", "kdk...kwwlrk...kk.", ".k..kkwwlrk...krrk", "...klllrrk..kkrlk.", "..klllrkk..klllk..", ".kllrdk...kllwk...", ".krrkk..kklwwwk...", "kddk...krlwwwk....", ".kk...krlwkkk.....", ".....krkkk........", "......k..........." },
    { k = K, w = { 1, .62, .45 }, l = { 1, .33, .15 }, r = { .82, .2, .08 }, d = { .45, .06, .03 } } },
  { { "........k........", ".......kwk.......", "......kwwlk......", ".....kwwlldk.....", "....kwwllllgk....", "....kkkwllkkk....", "......kwllk......", "kkkkkkkwllkkkkkkk", "kwwwwwwwllllllllk", "kwllllllllllllldk", "klllllllllllllgdk", "kggggggllggggggdk", "kkkkkkklllkkkkkkk", "......klllk......", "......klllk......", "......kllgk......", "......kgggk......", "......kkkkk......" },
    { k = K, w = { .86, .86, .86 }, l = { .66, .66, .66 }, g = { .47, .47, .47 }, d = { .36, .36, .36 } } },
  { { "..kkkkkkkkkkkkk..", "..khhhhhwhhhhhk..", "kkkhyyyywyyyyhkkk", "khhyyyyywyyyyyhhk", "kyyyyyyywyyyyyyyk", ".kyyyyyywyyyyyyk.", ".kyyyyyywyyyyyyk.", ".kdyyyyywyyyyydk.", ".kdyyyyywyyyyydk.", ".kddyyyywyyyyddk.", "..kdyyyywyyyydk..", "..kddyyywyyyddk..", "...kdyyywyyydk...", "....kdyywyydk....", ".....kdywydk.....", "......kdwdk......", ".......kwk.......", "........k........" },
    { k = K, w = { 1, .95, .55 }, h = { 1, .89, .43 }, y = { .9, .78, .3 }, d = { .74, .6, .16 } } },
  { { "......kk......", ".....kbbk.....", ".....kbbk.....", "....kbbbbk....", "....kbbbbk....", "...kbwbbbbk...", "..kbwwbbbbbk..", "..kwwbbbbbbk..", ".kbwbbbbbbbbk.", ".kbbbbbsbbbbk.", "kbbbbbbsbbbbbk", "kbbbbsssssbbbk", "kdbbbbbsbbbbdk", "kddbbbbsbbbddk", ".kdddbbbbdddk.", ".kddddddddddk.", "..kkddddddkk..", "....kkkkkk...." },
    { k = K, w = { .65, .86, 1 }, b = { .2, .5, 1 }, s = { .97, 1, .86 }, d = { .09, .28, .74 } } },
}
-- 속성 공격력: 날이 그 오행 색인 칼. 전 칼 그림(15칸)의 날을 세 칸 늘려 18칸으로
A.BLADE = { "..............kkkk", ".............kwwck", "............kwwcck", "...........kwwcck.", "..........kwwcck..", ".........kwwcck...", "........kwwcck....", ".......kwwcck.....", "......kwwcck......", ".kk..kwwcck.......", ".kykkwccck........", ".kyykwcck.........", "..kyyyck..........", "...kyyyk..........", "..kbkkyyk.........", ".kbk..kkk.........", "kbk...............", "kk................" }
return A
