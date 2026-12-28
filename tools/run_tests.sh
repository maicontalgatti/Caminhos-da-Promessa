#!/usr/bin/env bash
# Roda as verificações do projeto em paralelo no Linux, cada processo com seu próprio
# user:// (XDG_DATA_HOME isolado). Equivale a tools/run_tests.ps1.
#
#   tools/run_tests.sh                 # tudo
#   tools/run_tests.sh world view3d    # só o que interessa
#   JOBS=3 tools/run_tests.sh          # máquinas mais modestas
cd "$(dirname "$0")/.." || exit 1
export GODOT="${GODOT:-./tools/godot/Godot_v4.7.2-stable_linux.x86_64}"
[ -x "$GODOT" ] || { echo "Godot não encontrado: $GODOT"; exit 1; }
WORK="$(mktemp -d "${TMPDIR:-/tmp}/cdp-tests-XXXXXX")"; export WORK

one() {
	local n="$1" bad code status=ok
	local -a a
	case "$n" in
		flow) a=(--script res://tests/flow_smoke.gd) ;;
		validate) a=(--script res://tools/validate_content.gd) ;;
		factory) a=(--script res://tools/factory.gd -- check) ;;
		sounds) a=(--script res://tools/audio/audit_audio.gd) ;;
		core|world|journeys|quests|systems|routines|scenes|playtest|content|audio|music|gameplay|menu|view3d)
			a=(res://tests/test_runner.tscn -- "--only=$n") ;;
		*) echo "Desconhecido: $n"; return 1 ;;
	esac
	mkdir -p "$WORK/$n"
	XDG_DATA_HOME="$WORK/$n" timeout "${TIMEOUT:-300}" "$GODOT" --headless --path . "${a[@]}" > "$WORK/$n.txt" 2>&1
	code=$?
	bad="$(grep -E '^\s+FAIL |SCRIPT ERROR|Parse Error' "$WORK/$n.txt" | sort -u | head -12)"
	if [ "$code" -ne 0 ] || [ -n "$bad" ]; then status=FALHOU; fi
	printf '%-10s %-7s %s\n' "$n" "$status" "$(grep '^====' "$WORK/$n.txt" | tail -1)"
	[ -n "$bad" ] && echo "$bad"
	[ "$status" = ok ]
}
export -f one

names=("$@")
[ ${#names[@]} -gt 0 ] || names=(core world journeys quests systems routines scenes playtest content audio music gameplay menu view3d flow validate factory sounds)
if printf '%s\n' "${names[@]}" | xargs -P "${JOBS:-6}" -I{} bash -c 'one "$1"' _ {}; then
	echo "Tudo certo em ${SECONDS} s."
	rm -rf "$WORK"
else
	echo "Houve falhas (${SECONDS} s). Saídas em $WORK"
	exit 1
fi
