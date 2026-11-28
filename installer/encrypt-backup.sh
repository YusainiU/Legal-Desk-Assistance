#!/usr/bin/env bash
# Encrypt a verified backup without deleting its original files.
set -Eeuo pipefail
umask 077
die(){ echo "$*" >&2; exit 1; }
[[ $# == 3 ]] || die 'Usage: bash installer/encrypt-backup.sh BACKUP_DIRECTORY AGE_RECIPIENT ABSOLUTE_OUTPUT_FILE'
[[ $3 == /* && $2 == age1* ]] || die 'Use an age public recipient and absolute output path'
for cmd in age tar realpath mktemp ln; do command -v "$cmd" >/dev/null || die "Missing dependency: $cmd"; done
script_dir=$(cd -- "$(dirname -- "$0")" && pwd -P)
backup=$(realpath -e -- "$1")
out=$(realpath -m -- "$3")
[[ ! -e $3 && ! -L $3 && ! -e $out ]] || die 'Output already exists'
[[ $out != "$backup" && $out != "$backup/"* ]] || die 'Output must be outside backup directory'
bash "$script_dir/verify-backup.sh" "$backup"
tmp=$(mktemp -- "$(dirname -- "$out")/.encrypted-backup.XXXXXX")
trap 'rm -f -- "$tmp"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
tar -C "$backup" -cf - STATUS SHA256SUMS database.sql environment storage.tar.gz previous-commit target-commit |
 age --encrypt --recipient "$2" --output "$tmp"
[[ -s $tmp ]] || die 'Encrypted output is empty'
ln -- "$tmp" "$out"
echo "Encrypted backup created: $out"
echo 'Original plaintext retained. Test decryption on an isolated host before applying retention policy.'
