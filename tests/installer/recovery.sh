#!/usr/bin/env bash
set -Eeuo pipefail
cd "$(dirname "$0")/../.."
root=$PWD
[[ $(id -u) != 0 ]] || { echo 'Run recovery tests as non-root' >&2; exit 1; }
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/backup" "$tmp/files/storage/app/private"
# Never allow these commands to touch a real service.
for cmd in git docker composer npm php node; do
 printf '#!/bin/bash\necho unexpected-command >&2\nexit 99\n' > "$tmp/bin/$cmd"
 chmod +x "$tmp/bin/$cmd"
done
export PATH="$tmp/bin:$PATH"
b="$tmp/backup"
dest="$tmp/recovered"
printf "CREATE DATABASE \`test_db\`;\nUSE \`test_db\`;\n" > "$b/database.sql"
printf 'APP_KEY=base64:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=\n' > "$b/environment"
printf '%040d\n' 1 > "$b/previous-commit"
printf '%040d\n' 2 > "$b/target-commit"
printf 'COMPLETE\n' > "$b/STATUS"
printf 'sample document\n' > "$tmp/files/storage/app/private/sample.txt"
tar -czf "$b/storage.tar.gz" -C "$tmp/files" storage/app
manifest(){ (cd "$b"; sha256sum database.sql environment storage.tar.gz previous-commit target-commit > SHA256SUMS); }
manifest
reject(){
 local expected=$1 output
 shift
 if output=$("$@" 2>&1); then echo "Unexpected success: $expected" >&2; exit 1; fi
 grep -Fq "$expected" <<< "$output" || { printf '%s\n' "$output" >&2; exit 1; }
 [[ ! -e $dest ]]
}
bash -n restore.sh
bash installer/verify-backup.sh "$b"
reject 'Usage:' bash restore.sh
reject 'No such file' bash restore.sh "$tmp/missing" "$dest"
mkdir "$tmp/existing"
reject 'Destination must not exist' bash restore.sh "$b" "$tmp/existing"
printf 'INCOMPLETE\n' > "$b/STATUS"
reject 'not marked COMPLETE' bash restore.sh "$b" "$dest"
printf 'COMPLETE\n' > "$b/STATUS"
printf 'corruption\n' >> "$b/database.sql"
reject 'FAILED' bash restore.sh "$b" "$dest"
printf "CREATE DATABASE \`test_db\`;\nUSE \`test_db\`;\n" > "$b/database.sql"
manifest
cp "$b/storage.tar.gz" "$tmp/good.tar.gz"
ln -s /etc/passwd "$tmp/files/storage/app/private/link"
tar -czf "$b/storage.tar.gz" -C "$tmp/files" storage/app
manifest
reject 'Unsafe storage archive member' bash restore.sh "$b" "$dest"
cp "$tmp/good.tar.gz" "$b/storage.tar.gz"
manifest
for port in abc 0 1023 65536; do
 reject 'Invalid port' bash restore.sh "$b" "$dest" <<< "$port"
done
reject 'Cancelled' bash restore.sh "$b" "$dest" <<< $'3308\nno'
reject 'Cancelled' bash restore.sh "$b" "$dest" <<< $'\n'
# A simulated clone failure must leave the new directory for inspection.
if output=$(bash "$root/restore.sh" "$b" "$dest" <<< $'3308\nyes' 2>&1); then
 echo 'Mock clone unexpectedly succeeded' >&2; exit 1
fi
grep -Fq 'Recovery failed during checkout' <<< "$output"
[[ -d $dest ]]
echo 'Recovery safeguard checks passed'
