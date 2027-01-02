#!/bin/bash
# 코덱스에게 동작 시트를 맡긴다: bash 시키기.sh <동시에 몇> <이름...>   (이미 있는 것은 건너뜀)
cd "$(dirname "$0")"; C=$(ls -d ~/.vscode/extensions/openai.chatgpt-*/bin/windows-x86_64 | tail -1)/codex.exe; export C
n=$1; shift; mkdir -p 기록
one() { [ -f "원본/$1.png" ] && exit 0; "$C" exec -s workspace-write --effort medium -m gpt-6-sol --no-subagents -C "$PWD" -i "기준/$1.png" - < "프롬프트/$1.txt" > "기록/$1.txt" 2>&1; [ -f "원본/$1.png" ] && echo "$1 됨" || echo "$1 실패"; }
export -f one
printf '%s\n' "$@" | xargs -P "$n" -I{} bash -c 'one {}'
