#!/usr/bin/env bash
# List dangerous-sink candidates by category so each can be traced back to untrusted input.
set -euo pipefail
usage() { cat <<'U'
Usage: find-sinks.sh [-c category] [path ...]
Categories: sql exec eval xss ssrf path deser crypto authz cors all (default: all)
Prints file:line:match for each candidate. Candidates are NOT findings; trace input to sink first.
Read-only. Uses grep -E; works on macOS and Linux.
U
}
cat_sel=all
while getopts "c:h" o; do case $o in c) cat_sel=$OPTARG;; h) usage; exit 0;; *) usage; exit 2;; esac; done
shift $((OPTIND-1))
paths=("${@:-.}")
EXC=(--exclude-dir=node_modules --exclude-dir=vendor --exclude-dir=.git --exclude-dir=dist --exclude-dir=build --exclude-dir=.venv --exclude-dir=target --exclude=*.min.js --exclude=*.lock --exclude=package-lock.json)
run() { # category regex
  [ "$cat_sel" = all ] || [ "$cat_sel" = "$1" ] || return 0
  echo "## $1"
  grep -rnE "${EXC[@]}" -I -e "$2" "${paths[@]}" 2>/dev/null | cut -c1-220 | head -60 || true
}
run sql    '(query|execute|exec|raw|whereRaw|selectRaw|orderByRaw)\(.*(\+|\$\{|\$[a-zA-Z_]|%s|\.format\(|f")|(SELECT|INSERT|UPDATE|DELETE)[^;]*(\+ *[a-zA-Z_]|\$\{|\{\$)'
run exec   '(child_process|execSync|spawnSync|\bexec\(|\bspawn\(|shell_exec|passthru|proc_open|system\(|popen\(|subprocess\.(call|run|Popen)|os\.system|exec\.Command|Runtime\.getRuntime)'
run eval   '(\beval\(|new Function\(|\bassert\(.*\$|create_function|setTimeout\(["'"'"']|vm\.runIn|__import__|\bcompile\()'
run xss    '(innerHTML|outerHTML|dangerouslySetInnerHTML|v-html|document\.write|insertAdjacentHTML|\|\s*safe\b|\{!!|mark_safe|Html\.Raw|bypassSecurityTrust)'
run ssrf   '(fetch\(|axios\.|requests\.(get|post)|urllib|http\.Get|curl_exec|file_get_contents\(|HttpClient|redirect\(|res\.redirect|Location:)'
run path   '(readFile|createReadStream|sendFile|send_file|open\(|fopen|file_get_contents|include|require)\(.*(req\.|request\.|\$_(GET|POST|REQUEST)|params|input)|\.\./'
run deser  '(unserialize\(|pickle\.loads?|yaml\.load\(|ObjectInputStream|Marshal\.load|node-serialize|BinaryFormatter)'
run crypto '(md5|sha1)\(|createHash\(.(md5|sha1)|Math\.random|rand\(\)|mt_rand|random\.random|DES|ECB|verify\s*[:=]\s*(False|false)|rejectUnauthorized\s*:\s*false|InsecureSkipVerify'
run authz  '(app|router)\.(get|post|put|patch|delete)\(|@(Get|Post|Put|Patch|Delete|RequestMapping)|Route::(get|post|put|patch|delete)|@app\.route|path\(|HandleFunc'
run cors   '(Access-Control-Allow-Origin|cors\(|allow_origins|AllowAnyOrigin|DEBUG\s*=\s*(True|true|1)|APP_DEBUG|app\.debug|helmet)'
exit 0
