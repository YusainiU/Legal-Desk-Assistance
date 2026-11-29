#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
root=$(cd -- "$(dirname -- "$0")/../.." && pwd -P)
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
fail(){ echo "FAIL: $*" >&2; exit 1; }
reject(){ if "$@"; then fail 'Unexpected success'; fi; }
encrypt(){ bash "$root/installer/encrypt-backup.sh" "$@"; }
decrypt(){ bash "$root/installer/decrypt-backup.sh" "$@"; }
mkdir -p "$tmp/source" "$tmp/storage/app/private"
printf 'fictional document\n' > "$tmp/storage/app/private/test.txt"
cd "$tmp/source"
printf 'SELECT 1;\n' > database.sql
printf 'APP_ENV=testing\n' > environment
printf '%040d\n' 1 > previous-commit
printf '%040d\n' 2 > target-commit
tar -C "$tmp" -czf storage.tar.gz storage/app
sha256sum database.sql environment storage.tar.gz previous-commit target-commit > SHA256SUMS
printf 'COMPLETE\n' > STATUS
age-keygen -o "$tmp/key"
age-keygen -o "$tmp/wrong-key"
recipient=$(age-keygen -y "$tmp/key")
encrypt "$tmp/source" "$recipient" "$tmp/backup.age"
[[ $(stat -c %a "$tmp/backup.age") == 600 ]] || fail 'Encrypted permissions'
decrypt "$tmp/backup.age" "$tmp/key" "$tmp/recovered"
diff -rq "$tmp/source" "$tmp/recovered"
[[ $(stat -c %a "$tmp/recovered") == 700 ]] || fail 'Directory permissions'
for file in "$tmp/recovered/"*; do
 [[ $(stat -c %a "$file") == 600 ]] || fail 'File permissions'
done
reject decrypt "$tmp/backup.age" "$tmp/wrong-key" "$tmp/wrong"
[[ ! -e $tmp/wrong ]] || fail 'Wrong key destination'
cp "$tmp/backup.age" "$tmp/corrupt.age"
truncate -s -32 "$tmp/corrupt.age"
reject decrypt "$tmp/corrupt.age" "$tmp/key" "$tmp/corrupt"
[[ ! -e $tmp/corrupt ]] || fail 'Corrupt destination'
reject decrypt "$tmp/backup.age" "$tmp/key" "$tmp/recovered"
reject encrypt "$tmp/source" "$recipient" "$tmp/backup.age"
diff -rq "$tmp/source" "$tmp/recovered"
# An authenticated archive is not necessarily a safe or trusted archive.
python3 - "$tmp/unsafe.tar" <<'PY'
import io, sys, tarfile
with tarfile.open(sys.argv[1], 'w') as archive:
    member = tarfile.TarInfo('../escape')
    member.size = 1
    archive.addfile(member, io.BytesIO(b'x'))
PY
age -r "$recipient" -o "$tmp/unsafe.age" "$tmp/unsafe.tar"
reject decrypt "$tmp/unsafe.age" "$tmp/key" "$tmp/unsafe"
[[ ! -e $tmp/unsafe && ! -e $tmp/escape ]] || fail 'Unsafe archive'
printf 'changed\n' >> database.sql
reject encrypt "$tmp/source" "$recipient" "$tmp/invalid.age"
[[ ! -e $tmp/invalid.age ]] || fail 'Invalid backup published'
[[ -z $(find "$tmp" -maxdepth 1 \( -name '.decrypted-backup.*' -o -name '.encrypted-backup.*' \) -print) ]] || fail 'Temporary files remain'
echo 'Encryption regression checks passed'
