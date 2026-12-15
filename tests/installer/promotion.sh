#!/usr/bin/env bash
# Synthetic directories and Git locks only. No Laravel host or real dependencies.
set -Eeuo pipefail
umask 077
export LC_ALL=C
cd "$(dirname "$0")/../.."
source installer/deploy-dependencies.sh
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir "$tmp/installer"
cp installer/verify-assets.php "$tmp/installer/"
cd "$tmp"
git init -q
git config user.name Fixture
git config user.email fixture@example.invalid
for file in composer.json composer.lock package.json package-lock.json; do echo '{}' > "$file"; done
git add composer.json composer.lock package.json package-lock.json
git commit -qm baseline
base=$(git rev-parse HEAD)
echo '{"changed":true}' > composer.lock
git commit -qam candidate
candidate=$(git rev-parse HEAD)
mkdir -p .git/security-auditor ci/public/build/assets
record=".git/security-auditor/assets-$candidate.sha256"
(
 cd ci
 echo '{"resources/css/app.css":{"file":"assets/app.css","isEntry":true},"resources/js/case-summary.js":{"file":"assets/app.js","isEntry":true}}' > public/build/manifest.json
 echo css > public/build/assets/app.css
 echo js > public/build/assets/app.js
)
if verify_ci_assets ci; then exit 1; fi
(cd ci && sha256sum public/build/manifest.json public/build/assets/*) > "$record"
verify_ci_assets ci
echo changed >> ci/public/build/assets/app.js
if verify_ci_assets ci; then exit 1; fi
echo 'PASS complete CI asset record, missing record and byte drift'

ownership=fixture
deployment_guard(){
 [[ $2 == "$ownership" && -f down && -d vendor && -d bootstrap/cache && ! -e hold ]] || return 1
 if [[ $1 == release ]]; then mv down "$operation/released"; fi
}
for stop in 0 1 2 3 4 5 6 changed held; do
 operation="$tmp/run-$stop"
 mkdir -p "$operation"/{stage,previous,failed}
 touch down
 git checkout -q --detach "$candidate"
 for part in vendor public/build bootstrap/cache; do
  mkdir -p "$part" "$operation/stage/$part"
  echo baseline > "$part/version"
  echo candidate > "$operation/stage/$part/version"
 done
 record_trees
 (
  phase=preparation
  trap deployment_failure EXIT
  step=0
  mv(){
   if [[ $step == "$stop" ]]; then unset -f mv; exit 77; fi
   command mv "$@"
   step=$((step+1))
  }
  git checkout -q --detach "$base"
  promote_trees
  unset -f mv
  if [[ $stop == changed ]]; then mv bootstrap/cache "$operation/unknown"; mkdir bootstrap/cache; fi
  if [[ $stop == held ]]; then touch hold; fi
  exit 77
 ) 2>"$operation/log" &
 pid=$!
 rc=0
 wait "$pid" || rc=$?
 [[ $rc != 0 ]]
 case $stop in
  1|5|changed|held)
   [[ -f down && ! -e $operation/released && -d $operation/previous/vendor && $(git rev-parse HEAD) == "$candidate" ]]
   mv down "$operation/held"
   ;;
  *)
   [[ $rc == 77 && -f $operation/released && $(cat "$operation/status") == RESTORED && $(git rev-parse HEAD) == "$base" ]]
   for part in vendor public/build bootstrap/cache; do [[ $(cat "$part/version") == baseline ]]; done
   ;;
 esac
 for part in vendor public/build bootstrap/cache; do
  if [[ -d $part ]]; then mv "$part" "$operation/end-${part##*/}"; fi
 done
done
echo 'PASS promotion boundaries, missing vendor or cache, unexpected identity and admission hold'
