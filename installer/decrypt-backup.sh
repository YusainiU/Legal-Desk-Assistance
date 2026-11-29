#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
die(){ echo "$*" >&2; exit 1; }
[[ $# == 3 && $3 == /* ]] || die 'Usage: bash installer/decrypt-backup.sh ENCRYPTED_FILE PRIVATE_KEY ABSOLUTE_NEW_DIRECTORY'
for cmd in age python3 realpath mktemp mv; do command -v "$cmd" >/dev/null || die "Missing dependency: $cmd"; done
script_dir=$(cd -- "$(dirname -- "$0")" && pwd -P)
[[ -f $1 && -f $2 && ! -L $2 ]] || die 'Missing encrypted file or invalid key file'
[[ ! -e $3 && ! -L $3 ]] || die 'Destination already exists'
dest=$(realpath -m -- "$3")
[[ ! -e $dest ]] || die 'Destination already exists'
tmp=$(mktemp -d -- "$(dirname -- "$dest")/.decrypted-backup.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
mkdir "$tmp/files"
age --decrypt --identity "$2" --output "$tmp/archive.tar" "$1"
python3 - "$tmp/archive.tar" "$tmp/files" <<'PY'
import pathlib, shutil, sys, tarfile
expected = {'STATUS', 'SHA256SUMS', 'database.sql', 'environment',
            'storage.tar.gz', 'previous-commit', 'target-commit'}
seen = set()
with tarfile.open(sys.argv[1], 'r:') as archive:
    for member in archive:
        if member.name not in expected or member.name in seen or not member.isfile():
            sys.exit('Unexpected or unsafe archive member')
        seen.add(member.name)
        with archive.extractfile(member) as source, (pathlib.Path(sys.argv[2]) / member.name).open('xb') as target:
            shutil.copyfileobj(source, target)
if seen != expected:
    sys.exit('Missing backup archive members')
PY
bash "$script_dir/verify-backup.sh" "$tmp/files"
mv -T --no-clobber -- "$tmp/files" "$dest"
[[ ! -e $tmp/files ]] || die 'Destination appeared during recovery'
echo "Decrypted and verified backup: $dest"
echo 'Contains confidential plaintext. Keep on protected storage.'
