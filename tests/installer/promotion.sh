#!/usr/bin/env bash
# Synthetic directories and Git locks only. No Laravel host or real dependencies.
set -Eeuo pipefail
umask 077
export LC_ALL=C
cd "$(dirname "$0")/../.."
root=$PWD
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
echo '{"changed":true}' > package-lock.json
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
   if [[ $stop == held ]]; then mv hold "$operation/guard-hold"; fi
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

(
 operation="$tmp/readable-lockfiles"
 mkdir -p "$operation"/{stage,previous,failed}
 git checkout -q --detach "$base"
 for part in vendor public/build bootstrap/cache; do
  mkdir -p "$part" "$operation/stage/$part"
 done
 record_trees
 touch down
 promote_trees
 [[ $(stat -c %a composer.lock) == 644 && $(stat -c %a package-lock.json) == 644 ]]
 recover_dependencies
 [[ $(stat -c %a composer.lock) == 644 && $(stat -c %a package-lock.json) == 644 ]]
 [[ $(cat "$operation/status") == RESTORED ]]
 for part in vendor public/build bootstrap/cache; do
  mv "$part" "$operation/restored-${part##*/}"
 done
)
echo 'PASS promoted and restored lockfiles remain readable with a private updater umask'

(
 mkdir -p bootstrap/cache
 touch bootstrap/cache/{packages,services,config}.php
 publish_runtime_manifests
 [[ $(stat -c %a bootstrap/cache/packages.php) == 644 ]]
 [[ $(stat -c %a bootstrap/cache/services.php) == 644 ]]
 [[ $(stat -c %a bootstrap/cache/config.php) == 600 ]]
 mv bootstrap/cache/packages.php bootstrap/cache/retained-packages.php
 ln -s config.php bootstrap/cache/packages.php
 if publish_runtime_manifests; then exit 1; fi
 mv bootstrap/cache/packages.php bootstrap/cache/rejected-link
 ln bootstrap/cache/config.php bootstrap/cache/packages.php
 if publish_runtime_manifests; then exit 1; fi
 [[ $(stat -c %a bootstrap/cache/config.php) == 600 ]]
)
echo 'PASS only regular generated runtime manifests become readable'

if printf 'yes\n' | bash "$root/update.sh" --deploy-confirmed-proposal "$base" "$candidate" review /unused > "$tmp/nonterminal" 2>&1; then
 exit 1
fi
grep -Fq 'Confirmation requires an authenticated deployment terminal' "$tmp/nonterminal"

cd "$tmp"
git checkout -q --detach "$base"
git update-ref refs/remotes/origin/review "$candidate"
chmod 700 .git/security-auditor
printf 'test-installation\n' > .git/security-auditor/target
operation="$tmp/confirm"
mkdir -p "$operation/stage"
cp -R ci/public "$operation/stage/"
printf 'js\n' > "$operation/stage/public/build/assets/app.js"
export root base candidate operation
cat > "$tmp/confirm.sh" <<'BASH'
#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
source "$root/installer/deploy-dependencies.sh"
die(){ printf '%s\n' "$*" >&2; exit 1; }
deployment_guard(){
 [[ $1 == baseline && ! -e $operation/hold ]] || die 'Fixture admission held'
}
verifier='[[ $1 == verify-target && $(git rev-parse HEAD) == "$2" && $3 == "$4" ]] || exit 1; echo "$3"'
confirm_dependency_deployment review "$verifier"
BASH
if printf 'no\n' | script -qec "bash '$tmp/confirm.sh'" /dev/null > "$tmp/declined"; then exit 1; fi
grep -Fq 'Dependency deployment cancelled' "$tmp/declined"
[[ ! -e $operation/confirmation ]]
git update-ref refs/remotes/origin/review "$base"
if printf 'yes\n' | script -qec "bash '$tmp/confirm.sh'" /dev/null > "$tmp/stale"; then exit 1; fi
[[ ! -e $operation/confirmation ]]
git update-ref refs/remotes/origin/review "$candidate"
touch "$operation/hold"
if printf 'yes\n' | script -qec "bash '$tmp/confirm.sh'" /dev/null > "$tmp/held"; then exit 1; fi
grep -Fq 'Fixture admission held' "$tmp/held"
[[ ! -e $operation/confirmation ]]
mv "$operation/hold" "$operation/checked-hold"
printf 'yes\n' | script -qec "bash '$tmp/confirm.sh'" /dev/null > "$tmp/confirmed"
grep -Fxq "candidate=$candidate" "$operation/confirmation"
grep -Fxq 'installation=test-installation' "$operation/confirmation"
grep -Fxq "account=$(id -un)" "$operation/confirmation"
[[ $(git rev-parse HEAD) == "$base" ]]
echo 'PASS terminal confirmation, non-terminal refusal, cancellation, changed review branch and admission refusal'
