#!/bin/bash
# DEV ONLY, not shipped. Test runner used by the agent, so ONE permission rule covers all test runs.
# Never touches the real project: everything runs on a copy in /tmp/awc_t.
#   dev/agent_test.sh sync                          copy the project to /tmp/awc_t and import it
#   dev/agent_test.sh scenario <name> <fps> <secs>  run dev/watch_death.gd (late|aimkill|dance) host + client headless
#   dev/agent_test.sh script <res://dev/x.gd> [args...]  run any dev script headless on the copy
B=~/Applications/Godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64
SRC=/home/remus/Documents/GameDev/AWC_Godot
DST=/tmp/awc_t

case "$1" in
sync)
	mkdir -p "$DST"
	rsync -a --delete --exclude .git --exclude .godot "$SRC"/ "$DST"/
	cd "$DST" && "$B" --headless --path . --import 2>&1 | tail -5
	;;
scenario)
	S=$2; F=${3:-60}; T=${4:-60}
	cd "$DST" || exit 1
	timeout "$T" "$B" --headless --max-fps "$F" --path . -s res://dev/watch_death.gd -- nosteam host "$S" > /tmp/h_${S}_$F.log 2>&1 &
	sleep 3
	timeout "$T" "$B" --headless --max-fps "$F" --path . -s res://dev/watch_death.gd -- nosteam client "$S" > /tmp/c_${S}_$F.log 2>&1
	wait
	echo "== $S @ $F fps"
	grep -h "CHECK\|ERROR\|SCRIPT" /tmp/h_${S}_$F.log /tmp/c_${S}_$F.log | sort -u
	;;
script)
	shift
	cd "$DST" || exit 1
	timeout 120 "$B" --headless --path . -s "$@" 2>&1 | tail -60
	;;
*)
	echo "usage: $0 sync | scenario <name> <fps> <secs> | script <res://...gd> [args]"
	exit 1
	;;
esac
