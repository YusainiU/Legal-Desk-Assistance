#!/usr/bin/env bash
# Synthetic Git installation only. Supply the reviewed Auditor helper for positive cases.
set -Eeuo pipefail
umask 077
root=$(cd "$(dirname "$0")/../.." && pwd -P)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
helper=${1:-}
if [[ -n $helper ]]; then helper=$(realpath -e "$helper"); fi
mkdir "$tmp/app" "$tmp/bin"
cd "$tmp/app"
cp "$root/update.sh" .
git init -q
git config user.name Fixture
git config user.email fixture@example.invalid
printf '{}\n' >composer.lock
printf '{}\n' >package-lock.json
git add update.sh composer.lock package-lock.json
git commit -qm base
base=$(git rev-parse HEAD)
printf '{"fixed":true}\n' | tee composer.lock >package-lock.json
git commit -qam candidate
candidate=$(git rev-parse HEAD)
git update-ref refs/remotes/origin/review "$candidate"
echo unrelated > unrelated
git add unrelated
git commit -qm unrelated
git update-ref refs/remotes/origin/other HEAD
git checkout -q --detach "$base"
for tool in php composer npm node mysqldump; do
    printf '#!/bin/sh\ntouch ../unexpected\nexit 99\n' > "$tmp/bin/$tool"
    chmod 700 "$tmp/bin/$tool"
done
export PATH="$tmp/bin:$PATH"
reject(){
    if bash update.sh --verify-proposal "$@" >"$tmp/output" 2>&1; then
        echo 'Unexpected proposal acceptance' >&2
        exit 1
    fi
}
reject "$base" "$candidate"
printf 'touch ../unexpected\n' > "$tmp/impostor"
truncate -s 4151 "$tmp/impostor"
reject "$base" "$candidate" review "$tmp/impostor"
grep -q 'Untrusted Auditor verifier' "$tmp/output"
[[ ! -e ../unexpected ]]
if [[ -z $helper ]]; then
    echo 'PASS argument and helper rejection. Supply the Auditor helper for integration cases.'
    exit 0
fi
verify(){ bash update.sh --verify-proposal "$base" "$candidate" review "$helper"; }
verify > "$tmp/output"
grep -Fxq "Verified Git target only: $candidate" "$tmp/output"
reject "$base" "$candidate" other "$helper"
reject "$candidate" "$candidate" review "$helper"
reject "$base" "$candidate" 'review~1' "$helper"
reject "$base" "$candidate" missing "$helper"
reject "$base" "$candidate" review "$tmp/absent"
mkdir -p storage/framework
echo /storage/framework/down >>.git/info/exclude
touch storage/framework/down
reject "$base" "$candidate" review "$helper"
grep -q 'maintenance mode' "$tmp/output"
mv storage/framework/down "$tmp/down"
(
    flock -n 8
    reject "$base" "$candidate" review "$helper"
    grep -q 'Another updater' "$tmp/output"
) 8>>.git/legal-desk-update.lock
echo dirty >>composer.lock
reject "$base" "$candidate" review "$helper"
grep -q 'Working tree is not clean' "$tmp/output"
[[ $(git rev-parse HEAD) == "$base" && ! -e ../unexpected && ! -e .git/FETCH_HEAD ]]
echo 'PASS updater Git verification, lock contention, stale targets and isolation'
