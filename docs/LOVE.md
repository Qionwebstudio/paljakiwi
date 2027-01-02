# LÖVE 개발 · 그림 변환 · Android 빌드

## 설치·도구
- LÖVE 11.5: `C:\Program Files\LOVE\` (`love.exe` 창만, `lovec.exe` 콘솔 함께). 다른 컴퓨터에서도 같은 버전을 깐다.
- VS Code 확장 `sumneko.lua`(추천 목록에 있음). `.luarc.json`이 LuaJIT·`love` 자동완성을 켠다. 처음 열 때 "LÖVE 환경 적용" 물으면 수락.
- 글꼴(2026-12-29): 본문은 `assets/fonts/neodgm.ttf`(Neo둥근모 v1.601, 16px 격자, SIL OFL 1.1, `neodgm-OFL.txt`). 픽셀이 고르게 16의 배수(32·48·64)로만 쓴다. 한자·일부 기호는 Neo둥근모에 없어 `Galmuri11.ttf`(OFL, `Galmuri-OFL.txt`)가 같은 픽셀 굵기(12의 배수)로 대신 그린다(`setFallbacks`). 기본 폰트에는 한글이 없다.

## 실행·시험
| 할 일 | VS Code (Ctrl+Shift+B / 작업 실행) | 터미널 |
|---|---|---|
| 게임 실행 | `게임 실행` | `powershell -ExecutionPolicy Bypass -File tools/love/run.ps1` |
| 규칙 시험 | `시험` | `… run.ps1 --test` (실패 있으면 종료 코드 1) |
| 스크린샷 | — | `… run.ps1 --shot`(셋으로 나눠 함께 찍어 17초쯤. `--only deep,shop`처럼 붙이면 그 장면만) → `%APPDATA%\LOVE\paljakiwi\shot-<장면>.png` 13장(저장 파일은 안 건드림) |
| 연습 모드 | 게임 안 **설정 → 연습 모드**(묶어서 내보낸 출시판에서는 안 보임). 또는 바탕 화면 `팔자키우기 연습` | `… run.ps1 --practice` 이동 정상·빠르게(8배) 단추·저장 안 함·쓰러지지 않음·금전과 다이아 무한. **공격 단추(평타·스킬)는 처음에 모두 꺼져 있고 아무도 때리지 않는다. 켠 것만 나가고, 여럿을 켜면 차례로 나간다. 소환 동물은 평타를 켰을 때만 평타만 친다**(2027-01-02 사용자 결정). 십이지 48마리와 신수·계절 동물 여덟이 모두 레벨 100(승급도 다 함)이고, 소환 칸 여섯이 다 열린 내 레벨 45에서 시작한다. 단추 또는 Q·E(동물)·1~4(새끼·성체·왕·영수)·`-` `=`(내 레벨 1씩). 내 레벨은 -10·-1·+1·+10 단추로 1~99까지 바꾸고, 동물·등급을 바꿔도 그대로다. 소환 칸도 그 레벨대로 열리고 닫힌다 |
| .love 묶기 | `.love 묶기` | `… tools/love/pack.ps1` → `build/paljakiwi.love` |

- 탐색기에서 `PaljakiwiLove` 폴더를 `love.exe` 위로 끌어다 놓아도 실행된다.
- 저장 파일 위치: `%APPDATA%\LOVE\paljakiwi\` (`conf.lua`의 `t.identity`).
- 화면은 게임 좌표 720×1280(세로, 임시)으로 그리고 창 크기에 맞춰 늘린다(`main.lua`의 `fit`).
- 처음부터 다시: 저장 폴더의 `field.txt`와 `field.txt.bak`을 지운다.

## 그림: GPT → Pixel Snapper → 게임
0. **Claude가 Codex를 바로 부르기(2026-12-31, 사용자가 "코덱스 시켜서"라고 할 때만. 사용자가 모델을 말하면 `-m <이름> --effort <단계>`로 그대로 쓴다. 이름은 `~/.codex/models_cache.json`)**: VS Code Codex 확장 안의 `codex.exe`(`~/.vscode/extensions/openai.chatgpt-*/bin/windows-x86_64/`)로 `codex exec -s workspace-write --effort low --no-subagents -C <작업 폴더> -i <화풍 기준 그림> - < 프롬프트.txt`. 쓰기 범위를 그 작업 폴더로 묶고, 커밋·HANDOFF·변환은 하지 말라고 프롬프트에 적는다(Claude가 한다). 그림 1장에 약 1만 6천 토큰.
1. **GPT(Codex)로 생성**: 요청에 "pixel art sprite, 64x64 grid, transparent background, limited palette, no anti-aliasing, side view facing left"처럼 격자 크기·투명 배경·방향을 적는다. 원본은 `ArtConcepts/<날짜>_<작업명>/`에 둔다.
2. **Pixel Snapper로 변환**: `https://spritefusion.com/pixel-snapper`에서 색 수를 정하고(캐릭터 16에서 시작, 뭉개지면 24~32) PNG를 올린 뒤 내려받는다. 같은 묶음은 같은 색 수로 변환한다. 여러 장은 명령줄 버전(`pip install pixel-snapper`, `k_colors`)도 있다.
   - **단계별 격자(2026-12-28)**: 십이지 4단계는 GPT에서 **한 칸 = 16×16px 덩어리**로 모두 같게 그린다. 캔버스는 몸 모양대로 고른다: 가로로 길면 1536×1024(96×64칸), 세로로 길면 1024×1536(64×96칸), 비슷하면 1024×1024(64×64칸). 단계 차이는 몸의 **긴 변** 칸 수로 낸다: 새끼 약 40칸 · 성체 약 50칸 · 왕 약 60칸 · 영수 약 88칸(세로로 긴 영수는 세로가 88칸). 게임은 네 단계를 같은 정수 배율로 그려 화면의 픽셀 크기가 같다. 사방 여백 3칸 이상(Claude가 스내퍼 결과를 잘라 맞춘다). 색 수는 묶음 전체 32. 발밑 그림자는 그리지 않는다(게임 코드가 그린다).
   - **스내퍼가 격자를 잘못 읽을 때**: 결과가 예상(약 64×64)보다 1.5~2배 크면 너무 촘촘하게 읽은 것이다. Claude가 `tools/art/pixel_grid.py`로 원본에서 실제 픽셀 간격을 찾아 다시 변환한다(돼지 새끼·영수가 그랬다, 2026-12-28). 결과는 반투명 없음·32색·여백 6px.
   - **격자가 고르지 않을 때(쥐, 2026-12-28)**: GPT 그림의 칸 크기가 들쭉날쭉하면(격자 신호 약함) 스내퍼·격자 찾기 모두 크기가 어긋난다. 이때는 `pixel_grid.py --size <긴 변 칸 수>`로 몸(알파 128 넘는 부분) 긴 변을 정해 둔 칸 수(40·50·60·88)로 바로 줄인다. 크기는 언제나 맞고, 대신 외곽선이 조금 부드러워진다.
   - **십이지 48마리의 걷기·공격 동작(2027-01-02)**: `assets/art/motion/<단계>/<id>.png`(대장·몬스터)와 `motion/pal-<단계>/`(소환 동물). 한 줄에 여덟 장면 = 걷기 넷 · 준비 · 나감 · 때림 · 돌아옴. 가만히 있을 때는 원래 그림이다. Codex 시트(4×2칸)를 `tools/art/motion_sheet.py`가 바꾸고 `src/view/motion.lua`가 때리는 때에 맞춰 튼다(때림 장면 = 규칙이 때린 바로 그 순간). **동물 그림을 바꾸면 그 동물의 시트도 다시 받아야 한다**: `ArtConcepts/2027-01-02_걷기공격동작/`에서 `원본/<이름>.png`의 이름을 바꿔 두고 `프롬프트만들기.py` → `시키기.sh 1 <이름>` → 저장소 루트에서 `motion_sheet.py <이름>`. **공격 모습은 마리마다 둘(2027-01-02 사용자 결정)**: 둘째 네 장면은 같은 폴더의 `<id>-2.png`이고, 때릴 때마다 반반으로 하나가 나온다(`motion.lua` `Mo.pick`, 그림만 다르고 피해·사거리는 같다). 원본은 그림 한 장에 두 마리씩(토큰 절약) `ArtConcepts/2027-01-02_공격동작둘/원본/<윗줄>-<아랫줄>.png`, 그 폴더에서 `프롬프트만들기.py` → `시키기.sh 6 <이름…>` → 저장소 루트에서 `motion_sheet.py 둘째 <이름>`. 뱀 성체·왕·영수의 둘째 공격은 입 자리(`Mo.MOUTH2`)도 다시 잰다. 뱀이 불을 계속 뿜는 동안은 0.67초마다 다시 고른다. 쥐 성체는 `쥐2다시-쥐2다시둘.png`의 윗줄을 쓴다(첫 그림은 꼬리가 앞으로 안 나왔다, `motion_sheet.py` `AGAIN`). **호랑이 새끼만 걷기가 여덟 장면**(2027-01-02, 두 번 다시 만듦): 서 있는 그림의 머리·몸통·꼬리는 그대로 두고 네 다리를 실제 네발 걸음 차례(왼뒤 → 왼앞 → 오른뒤 → 오른앞)로 그린다. 저장소 루트에서 `python tools/art/tiger_cub_walk.py`(공격 네 장면은 그대로 이어 붙인다, `motion.lua` `Mo.WALKS`). `motion_sheet.py 호랑이1`을 돌리면 옛 걷기로 돌아가니 그 뒤에 다시 돌린다. **걷기를 다시 받은 넷(2027-01-02, `ArtConcepts/2027-01-02_걷기다시/`, `motion_sheet.py` `WALK`)**: 소 = 다리를 모으고 떠서 나는 모습, 호랑이 = 앞발을 작게·가까이, 토끼 = 점잖은 걸음에 팔도 살짝 흔들림, **용 왕 = 떠올라 꼬리를 저어 날기**(생김새 그대로. 움직일 때만 26칸 뜨고(`LIFT`) 꼬리가 위 → 뒤 → 아래 → 뒤로 오감(`ORDER`), 서거나 때릴 때는 땅에 앉음). 쥐 영수는 던지는 순간 손의 물방울을 지우고(`LOOSE`) 같은 물방울이 3분의 2 크기로 날아간다(`tools/art/moon_drop.py`). **동물 그림은 모두 한 칸 1px(`FINE = 2`)**: 차례는 `zodiac_pixel.py` → `motion_sheet.py` · `motion_sheet.py 둘째` → `tiger_cub_walk.py`.
   - **걷기 프레임(2026-12-28. 이제 동작 시트가 없는 요괴만)**: `art.lua`가 픽셀 동물(영수 제외)을 불러올 때 다리를 찾아 2프레임을 만든다(아래 3줄을 건너뛰고, 한 줄에 덩어리가 둘 이상인 구역의 바닥 덩어리 = 다리. 하나 건너 하나씩 2칸 이상 들어 앞으로, 디딘 다리는 뒤로 1칸). 걸을 때 앞 → 서기 → 뒤 → 서기(0.1초씩)와 1칸 들썩임. 그림 파일은 따로 없다. 앉은 자세처럼 다리가 안 보이면 움직이지 않는다.
   - **같은 단계 크기**: AGENTS.md 규칙대로 몸 면적을 돼지에 맞춘다(`--area 1685·3094·3274`. 새끼는 가로·세로 길이를 비슷하게, `zodiac_pixel.py`). 쥐가 처음 적용(2026-12-28).
   - **4방향 모습(2026-12-28)**: 옆 = `<단계>/<id>.png`(왼쪽 보기, 오른쪽은 뒤집기), 앞(아래로 갈 때) = `<id>-front.png`, 뒤(위로 갈 때) = `<id>-back.png`. 앞·뒤 그림이 없으면 옆모습을 쓴다. 앞·뒤도 같은 단계 크기 규칙(몸 면적)을 따른다.
   - **게임 배율**: 긴 변 160px 이하 그림은 픽셀아트로 보고 nearest로 그린다. 들판은 모든 픽셀아트를 2배(`Art.PIXEL`)로 고정, 칸 아이콘은 칸에 들어가는 정수 배율.
   - **픽셀 들판(2026-12-28)**: 들판(땅·길·장식·캐릭터·효과)은 절반 크기 화면(360×640)에 그린 뒤 nearest로 2배 키운다. 코드로 그린 도형도 캐릭터와 같은 크기의 픽셀이 된다. 숫자·체력 막대·남은 시간은 원래 해상도로 위에 얹고, UI는 그대로 원래 해상도. 카메라와 픽셀 그림 자리는 2px 단위로 맞춘다.
   - **섬 장식(2026-12-28)**: `assets/art/field/`. 큰 장식(`<섬>-<이름>`)은 캐릭터와 함께 발 위치 순서로, 작은 무늬(`<섬>-d1~6`)는 땅에 깔아 그린다. 내 동물이 큰 장식 뒤에 가려지면 장식이 비친다. 시트는 `pixel_grid.py` → `split_sheet.py`로 나눈다(Pixel Snapper 사이트를 거치지 않아도 된다).
3. **확인**: 투명 배경인지, 픽셀 크기가 고른지 본다(AGENTS.md "그림 분리·연결 기준", `tools/art/`).
4. **저장**: 최종본을 `PaljakiwiLove/assets/art/<종류>/<영어소문자>.png`로 저장하고 HANDOFF에 적는다.
5. **게임에서 그리기**: `nearest` 필터(`main.lua`에서 켬)와 정수 배율(2·3·4배)로 그린다.

## Android(Google Play) 빌드 — 출시 직전에 세팅
1. 필요한 것: Android Studio(SDK·NDK), JDK 17, Git.
2. `git clone --recurse-submodules -b 11.5 https://github.com/love2d/love-android` (이 저장소 밖에 둔다).
3. `tools/love/pack.ps1`로 만든 `build/paljakiwi.love`를 `love-android/app/src/embed/assets/game.love`로 복사.
4. `app/build.gradle`(또는 `gradle.properties`)에서 앱 ID(`app.paljakiwi` 등)·버전·이름, `app/src/main/res/`에서 아이콘을 바꾼다. 세로 고정은 `AndroidManifest.xml`의 `screenOrientation`.
5. 시험 APK: `gradlew assembleEmbedNoRecordDebug` / Play 올리기(AAB): `gradlew bundleEmbedNoRecordRelease` + 서명 키(키 파일은 git에 올리지 않는다).
6. Play는 매년 최신 target API를 요구한다. 빌드 전에 love-android 최신 안내를 확인한다.

## 지역 변수 200개 제한
- LuaJIT은 파일 하나(함수 하나)에 `local`을 200개까지만 둔다. `view.lua`가 거의 찼으므로 새 도우미는 `do ... end`로 묶고 밖에서 쓰는 함수만 `local`로 꺼낸다. `--test`가 화면 파일 문법도 확인하고, `--test`·`--shot`은 오류가 나면 내용을 찍고 바로 끝난다.

## 화면이 검게 나올 때(2026-12-31)
- 오래된 AMD 드라이버(2022-06, 22.20)에서는 기본 OpenGL로 도형이 그려지지 않는다. 드라이버를 새로 깔거나 `$env:LOVE_GRAPHICS_USE_OPENGLES = "1"`을 먼저 치고 실행한다.
