#!/usr/bin/env bash
# Detect frontend stack facts for the current project. Read-only.
set -euo pipefail
if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  cat <<'USAGE'
Usage: detect-frontend.sh [project-dir]
Prints: package manager, framework, TypeScript, styling, i18n, test/story tools,
available lint/typecheck/build scripts, and component directories.
Read-only. Default project-dir is the current directory.
USAGE
  exit 0
fi
dir="${1:-.}"
cd "$dir"
[ -f package.json ] || { echo "no package.json in $(pwd)"; exit 1; }

pm=npm
[ -f pnpm-lock.yaml ] && pm=pnpm
[ -f yarn.lock ] && pm=yarn
[ -f bun.lockb ] || [ -f bun.lock ] && pm=bun
echo "package_manager: $pm"

has() { grep -Eq "\"$1\"[[:space:]]*:" package.json; }
list=""
for d in nuxt next vue react svelte astro @angular/core typescript vue-tsc tailwindcss sass \
  styled-components @emotion/react unocss pinia vuex vue-router @nuxtjs/i18n vue-i18n \
  next-intl react-i18next i18next storybook @storybook/vue3 @storybook/react vitest jest \
  eslint stylelint prettier; do
  has "$d" && list="$list $d"
done
echo "dependencies_found:${list:- none}"

echo "scripts:"
for s in dev lint typecheck type-check build format; do
  if has "$s"; then
    v=$(grep -E "\"$s\"[[:space:]]*:" package.json | head -1 | sed 's/^[[:space:]]*//')
    echo "  $v"
  fi
done

echo "component_dirs:"
for c in components src/components app/components src/app/components src/views src/pages pages app; do
  [ -d "$c" ] && echo "  $c ($(find "$c" -type f \( -name '*.vue' -o -name '*.tsx' -o -name '*.jsx' -o -name '*.svelte' \) 2>/dev/null | wc -l | tr -d ' ') files)"
done
echo "config_files:"
ls tailwind.config.* postcss.config.* nuxt.config.* next.config.* vite.config.* tsconfig.json .storybook 2>/dev/null | sed 's/^/  /' || true
echo "locale_dirs:"
for l in locales i18n src/locales messages src/i18n lang; do [ -d "$l" ] && echo "  $l"; done
exit 0
