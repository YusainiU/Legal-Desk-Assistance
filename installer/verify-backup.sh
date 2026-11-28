#!/usr/bin/env bash
set -Eeuo pipefail
[[ $# == 1 && -d $1 ]] || { echo 'Usage: bash installer/verify-backup.sh BACKUP_DIRECTORY' >&2; exit 1; }
cd -- "$1"
for file in STATUS SHA256SUMS database.sql environment storage.tar.gz previous-commit target-commit; do
 [[ -f $file && ! -L $file && -s $file ]] || { echo "Missing or invalid backup file: $file" >&2; exit 1; }
done
[[ $(cat STATUS) == COMPLETE ]] || { echo 'Backup is not marked COMPLETE' >&2; exit 1; }
# Require exactly the expected manifest entries; never follow arbitrary paths.
expected=$(printf '%s\n' database.sql environment storage.tar.gz previous-commit target-commit | sort)
actual=$(awk 'NF != 2 || length($1)!=64 || $1 ~ /[^0-9a-f]/ {exit 1} {print $2}' SHA256SUMS | sort)
[[ $actual == "$expected" ]] || { echo 'Unexpected checksum manifest' >&2; exit 1; }
sha256sum -c SHA256SUMS
for file in previous-commit target-commit; do
 [[ $(cat "$file") =~ ^[0-9a-f]{40}$ ]] || { echo "Invalid revision: $file" >&2; exit 1; }
done
tar -tzf storage.tar.gz >/dev/null
echo 'Backup file verification passed. Database restore has not yet been tested.'
