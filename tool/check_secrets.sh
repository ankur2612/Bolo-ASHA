#!/usr/bin/env bash
# Scans the repo for things that look like real secrets before you push or
# publish (README, screenshots' source, docs). Exits non-zero on a finding.
#   bash tool/check_secrets.sh
set -u
cd "$(dirname "$0")/.."
patterns=(
  'AIza[0-9A-Za-z_-]{35}'                 # Google API key
  'sk-ant-[A-Za-z0-9_-]{20,}'             # Anthropic key
  'sk-(proj-)?[A-Za-z0-9]{32,}'           # OpenAI-style key
  '\bfl-[A-Za-z0-9]{16,}'                 # Wispr Flow org key
  'AKIA[0-9A-Z]{16}'                      # AWS access key
  '-----BEGIN (RSA |EC )?PRIVATE KEY-----'
  '"private_key":'                        # service-account JSON
  'ghp_[A-Za-z0-9]{36}'                   # GitHub token
)
found=0
files=$(git ls-files 2>/dev/null || find . -type f \
  -not -path './build/*' -not -path './.dart_tool/*' -not -path '*/node_modules/*' \
  -not -path './functions/lib/*' -not -path './android/.gradle/*' -not -name '*.png' -not -name '*.jar')
for p in "${patterns[@]}"; do
  hits=$(echo "$files" | tr '\n' '\0' | xargs -0 grep -nIE -- "$p" 2>/dev/null | grep -v 'tool/check_secrets.sh' || true)
  if [ -n "$hits" ]; then echo "POSSIBLE SECRET ($p):"; echo "$hits"; found=1; fi
done
for f in env/dev.json env/prod.json google-services.json functions/.secret.local android/key.properties; do
  if [ -f "$f" ] && git check-ignore -q "$f" 2>/dev/null; then :; elif [ -f "$f" ] && [ -d .git ]; then
    echo "NOT IGNORED: $f"; found=1; fi
done
[ $found -eq 0 ] && echo "check_secrets: no secrets found ✔"
exit $found
