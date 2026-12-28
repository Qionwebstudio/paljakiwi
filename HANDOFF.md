# HANDOFF

- 날짜: 2026-12-28
- 작업한 도구: Claude
- 한 일: 엔진을 Unity → LÖVE 11.5로 바꿨다. `PaljakiwiUnity/` 삭제(git 이력에 남음), 게임은 `PaljakiwiLove/`(conf.lua·main.lua). 사주 코드 `Ganji.cs`·`Saju.cs`를 순수 Lua `src/saju/ganji.lua`·`saju.lua`로 옮기고 시험 261개(`tests/run.lua`) 통과.
- 한 일: 그림을 `PaljakiwiLove/assets/art/`로 옮김(.meta 삭제). 한글 글꼴 Galmuri11(OFL) 추가. 실행·시험·스크린샷 `tools/love/run.ps1`, .love 묶기 `tools/love/pack.ps1`, VS Code 작업·`.luarc.json`. 사용법 `docs/LOVE.md`.
- 한 일: 화풍을 픽셀아트(GPT → Pixel Snapper)로 정함(AGENTS.md). 첫 화면은 명식 네 기둥 + 띠 동물 새끼, 탭하면 리롤(세팅 확인용).
- 다음 할 일: `docs/CONCEPT.md` "정할 것"(주인공·성장 루프·사주 쓰임·화면 방향). 포식왕 키우기는 재미 구조만 참고. Codex는 십이지 픽셀아트 시안.
- 알려진 문제: 지금 그림은 천명록 손그림 임시본(픽셀아트 아님). Android 빌드(love-android)는 아직 세팅·확인 안 함. 화면 방향 미정(임시 세로 720×1280).
