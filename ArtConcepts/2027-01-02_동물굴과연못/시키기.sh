#!/bin/bash
# 코덱스에게 그림을 맡긴다: bash 시키기.sh <동시에 몇> [이름...]   (이미 있는 것은 건너뜀)
cd "$(dirname "$0")"; C=$(ls -d ~/.vscode/extensions/openai.chatgpt-*/bin/windows-x86_64 | tail -1)/codex.exe; export C
n=$1; shift; mkdir -p 기록; [ $# -gt 0 ] || set -- $(ls 프롬프트/*.txt | sed 's/.*\///; s/\.txt//')
one() { [ -f "원본/$1.png" ] && exit 0; a=(); while read -r r; do [ -n "$r" ] && a+=(-i "$r"); done < "프롬프트/$1.ref"
  "$C" exec -s workspace-write --effort medium -m gpt-6-sol --no-subagents -C "$PWD" "${a[@]}" - < "프롬프트/$1.txt" > "기록/$1.txt" 2>&1; [ -f "원본/$1.png" ] && echo "$1 됨" || echo "$1 실패"; }
export -f one
printf '%s\n' "$@" | xargs -P "$n" -I{} bash -c 'one {}'
