#!/usr/bin/env bash
# Run a command N times and report min / median / max wall time in milliseconds.
set -euo pipefail
usage() { cat <<'U'
Usage: bench.sh [-n runs] [-w warmup] -- <command> [args...]
  -n  measured runs (default 5)   -w  warmup runs, discarded (default 1)
Output goes to stdout of this script; the command's own output is discarded.
Exit status of the command must be 0, otherwise the script stops.
Example: bench.sh -n 5 -- curl -s -o /dev/null http://localhost:3000/
Use the same command, data and machine state for before and after.
U
}
runs=5; warm=1
while getopts "n:w:h" o; do case $o in n) runs=$OPTARG;; w) warm=$OPTARG;; h) usage; exit 0;; *) usage; exit 2;; esac; done
shift $((OPTIND-1))
[ "${1:-}" = "--" ] && shift
[ $# -gt 0 ] || { usage; exit 2; }
now_ms() { python3 -c 'import time;print(int(time.time()*1000))'; }
i=0; while [ $i -lt "$warm" ]; do "$@" >/dev/null 2>&1; i=$((i+1)); done
times=()
i=0; while [ $i -lt "$runs" ]; do
  s=$(now_ms); "$@" >/dev/null 2>&1; e=$(now_ms)
  times+=($((e-s))); i=$((i+1))
done
sorted=$(printf '%s\n' "${times[@]}" | sort -n)
min=$(printf '%s\n' "$sorted" | head -1)
max=$(printf '%s\n' "$sorted" | tail -1)
med=$(printf '%s\n' "$sorted" | awk '{a[NR]=$1} END{print (NR%2)?a[(NR+1)/2]:int((a[NR/2]+a[NR/2+1])/2)}')
echo "runs=$runs warmup=$warm all_ms=${times[*]}"
echo "min=${min}ms median=${med}ms max=${max}ms"
