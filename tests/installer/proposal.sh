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
mkdir installer
cp "$root/installer/deploy-dependencies.sh" installer/
git init -q
git config user.name Fixture
git config user.email fixture@example.invalid
printf '{}\n' >composer.lock
printf '{}\n' >package-lock.json
git add update.sh installer composer.lock package-lock.json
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
if [[ $(stat -c %s "$helper") != 4151 ]]; then
    policy=.git/security-auditor
    mkdir -m 700 "$policy"
    echo legal-desk-test > "$policy/target"
    ssh-keygen -q -t ed25519 -N '' -f "$tmp/admin"
    printf 'administrator %s\n' "$(cat "$tmp/admin.pub")" > "$policy/allowed_signers"
    args=("$base" "$candidate" review "$helper")
    cat > "$tmp/bin/php" <<'STUB'
#!/usr/bin/env bash
if [[ $* == 'installer/deployment-guard.php baseline' ]]; then
    echo 'Fixture deployment guard refused' >&2
    exit 99
fi
[[ $* == 'artisan security:deployment-lock --check-admission --no-ansi --no-interaction' ]] || exit 99
cat ../preflight
STUB
    echo 'Deployment lock available' > "$tmp/preflight"
    if bash update.sh --approval-request "${args[@]}" 2>/dev/null; then exit 1; fi
    echo auditor-preflight-clear-v1 > "$tmp/preflight"
    bash update.sh --approval-request "${args[@]}" > "$tmp/request"
    grep -Fxq "candidate=$candidate" "$tmp/request"
    grep -Fxq 'target=legal-desk-test' "$tmp/request"
    if bash update.sh --accept-proposal "${args[@]}" "$tmp/request" 2>/dev/null; then exit 1; fi
    ssh-keygen -q -Y sign -f "$tmp/admin" -n security-auditor-update-v1 "$tmp/request"
    if bash update.sh --deploy-proposal "${args[@]}" "$tmp/request" 2>/dev/null; then exit 1; fi
    if [[ $(stat -c %s "$helper") == 7537 ]]; then
        bash update.sh --deployment-request "${args[@]}" > "$tmp/deploy"
        grep -Fxq 'purpose=deploy-dependencies-writers-paused-v1' "$tmp/deploy"
        ssh-keygen -q -Y sign -f "$tmp/admin" -n security-auditor-update-v1 "$tmp/deploy"
        echo '/storage/app/' >> .git/info/exclude
        mkdir -p storage/app/security-auditor
        (
            flock -n 7
            if bash update.sh --deploy-proposal "${args[@]}" "$tmp/deploy" 2>"$tmp/error"; then exit 1; fi
            grep -q 'Application deployment lock occupied' "$tmp/error"
            if script -qec "bash update.sh --deploy-confirmed-proposal $(printf '%q ' "${args[@]}")" /dev/null >"$tmp/terminal"; then exit 1; fi
            grep -q 'Application deployment lock occupied' "$tmp/terminal"
        ) 7>>storage/app/security-auditor/deployment.lock
        if script -qec "bash update.sh --deploy-confirmed-proposal $(printf '%q ' "${args[@]}")" /dev/null >"$tmp/terminal"; then exit 1; fi
        grep -q 'Fixture deployment guard refused' "$tmp/terminal"
        if bash update.sh --deploy-proposal "${args[@]}" "$tmp/deploy" 2>"$tmp/error"; then exit 1; fi
        [[ -z $(find "$policy" -name 'accepted-*') && $(git rev-parse HEAD) == "$base" ]]
    fi
    mv "$tmp/preflight" "$tmp/hold"
    if bash update.sh --accept-proposal "${args[@]}" "$tmp/request" 2>/dev/null; then exit 1; fi
    [[ -z $(find "$policy" -name 'accepted-*') ]]
    mv "$tmp/hold" "$tmp/preflight"
    bash update.sh --accept-proposal "${args[@]}" "$tmp/request" > "$tmp/result"
    grep -Fxq "Administrator approval recorded without deployment: $candidate" "$tmp/result"
    if bash update.sh --accept-proposal "${args[@]}" "$tmp/request" 2>/dev/null; then exit 1; fi
    cmp "$tmp/request" "$policy"/accepted-*/request
    echo 'PASS signed request and one-time acceptance through update.sh'
else
    if bash update.sh --approval-request "$base" "$candidate" review "$helper" 2>/dev/null; then exit 1; fi
fi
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
