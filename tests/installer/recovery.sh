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
export REAL_PYTHON=$(command -v python3)
cat > "$tmp/bin/docker" <<'MOCK'
#!/bin/bash
case "$1" in
 info)
  case "${MOCK_DOCKER:-ok}" in
   denied) echo 'permission denied while trying to connect to the docker API' >&2; exit 1;;
   stopped) echo 'Cannot connect to the Docker daemon' >&2; exit 1;;
  esac
  echo 28.0;;
 context) echo "${MOCK_ENDPOINT:-unix:///var/run/docker.sock}";;
 *) echo unexpected-docker-command >&2; exit 99;;
esac
MOCK
cat > "$tmp/bin/python3" <<'MOCK'
#!/bin/bash
if [[ $# == 2 && $1 == - && $2 =~ ^[0-9]+$ ]]; then
 [[ $2 != "${MOCK_OCCUPIED_PORT:-}" ]]
else
 exec "$REAL_PYTHON" "$@"
fi
MOCK
chmod +x "$tmp/bin/docker" "$tmp/bin/python3"
unset DOCKER_HOST DOCKER_CONTEXT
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
reject 'Docker group membership' env MOCK_DOCKER=denied bash restore.sh "$b" "$dest"
reject 'local Docker daemon is running' env MOCK_DOCKER=stopped bash restore.sh "$b" "$dest"
reject 'local Unix-socket Docker daemon' env MOCK_ENDPOINT=tcp://remote:2375 bash restore.sh "$b" "$dest"
for port in abc 0 1023 65536; do
 reject 'Invalid port' bash restore.sh "$b" "$dest" <<< "$port"
done
reject 'Port 3308 is already occupied' env MOCK_OCCUPIED_PORT=3308 bash restore.sh "$b" "$dest" <<< 
reject 'Cancelled' bash restore.sh "$b" "$dest" <<< $'3308\nno'
reject 'Cancelled' bash restore.sh "$b" "$dest" <<< $'\n'
# A simulated clone failure must leave the new directory for inspection.
if output=$(bash "$root/restore.sh" "$b" "$dest" <<< $'3308\nyes' 2>&1); then
 echo 'Mock clone unexpectedly succeeded' >&2; exit 1
fi
grep -Fq 'Recovery failed during checkout' <<< "$output"
[[ -d $dest ]]
echo 'Recovery safeguard checks passed'

# Exercise the real environment generator without a database.
(
 mkdir "$tmp/env-test"
 cd "$tmp/env-test"
 cp "$b/environment" source.env
 printf 'DB_HOST=production.example.test\nDB_PASSWORD=production-secret\nMAIL_PASSWORD=mail-secret\nOPENAI_API_KEY=ai-secret\nDB_URL=mysql://production\n' >> source.env
 export RECOVERY_PASSWORD=test-recovery-password
 helper="$root/installer/recovery-environment.sh"
 bash "$helper" source.env test_db 3308
 diff <(grep '^APP_KEY=' source.env) <(grep '^APP_KEY=' .env)
 for setting in APP_ENV=local APP_DEBUG=false DB_CONNECTION=mysql DB_HOST=127.0.0.1 DB_PORT=3308 DB_DATABASE=test_db DB_USERNAME=legal_desk_recovery DB_PASSWORD=test-recovery-password MAIL_MAILER=log QUEUE_CONNECTION=sync AI_CASE_ASSISTANT_ENABLED=false DOCUMENT_SCAN_ENABLED=false; do
  grep -Fxq "$setting" .env
 done
 if grep -Eq 'production|mail-secret|ai-secret|^DB_URL=|^OPENAI_API_KEY=|^MAIL_PASSWORD=' .env; then
  echo 'Source credentials leaked into recovery environment' >&2; exit 1
 fi
 [[ $(stat -c %a .env) == 600 ]]
 cp .env expected.env
 if bash "$helper" source.env test_db 3308; then echo 'Existing environment overwritten' >&2; exit 1; fi
 cmp .env expected.env
 rm .env
 printf 'APP_ENV=local\n' > invalid.env
 if bash "$helper" invalid.env test_db 3308; then echo 'Missing APP_KEY accepted' >&2; exit 1; fi
 [[ ! -e .env ]]
 cat source.env source.env > duplicate.env
 if bash "$helper" duplicate.env test_db 3308; then echo 'Duplicate APP_KEY accepted' >&2; exit 1; fi
 [[ ! -e .env ]]
)
echo 'Recovery environment checks passed'
3308\n3309\nno'
reject 'Port: 3309' env MOCK_OCCUPIED_PORT=3308 bash restore.sh "$b" "$dest" <<< 
reject 'Cancelled' bash restore.sh "$b" "$dest" <<< $'3308\nno'
reject 'Cancelled' bash restore.sh "$b" "$dest" <<< $'\n'
# A simulated clone failure must leave the new directory for inspection.
if output=$(bash "$root/restore.sh" "$b" "$dest" <<< $'3308\nyes' 2>&1); then
 echo 'Mock clone unexpectedly succeeded' >&2; exit 1
fi
grep -Fq 'Recovery failed during checkout' <<< "$output"
[[ -d $dest ]]
echo 'Recovery safeguard checks passed'

# Exercise the real environment generator without a database.
(
 mkdir "$tmp/env-test"
 cd "$tmp/env-test"
 cp "$b/environment" source.env
 printf 'DB_HOST=production.example.test\nDB_PASSWORD=production-secret\nMAIL_PASSWORD=mail-secret\nOPENAI_API_KEY=ai-secret\nDB_URL=mysql://production\n' >> source.env
 export RECOVERY_PASSWORD=test-recovery-password
 helper="$root/installer/recovery-environment.sh"
 bash "$helper" source.env test_db 3308
 diff <(grep '^APP_KEY=' source.env) <(grep '^APP_KEY=' .env)
 for setting in APP_ENV=local APP_DEBUG=false DB_CONNECTION=mysql DB_HOST=127.0.0.1 DB_PORT=3308 DB_DATABASE=test_db DB_USERNAME=legal_desk_recovery DB_PASSWORD=test-recovery-password MAIL_MAILER=log QUEUE_CONNECTION=sync AI_CASE_ASSISTANT_ENABLED=false DOCUMENT_SCAN_ENABLED=false; do
  grep -Fxq "$setting" .env
 done
 if grep -Eq 'production|mail-secret|ai-secret|^DB_URL=|^OPENAI_API_KEY=|^MAIL_PASSWORD=' .env; then
  echo 'Source credentials leaked into recovery environment' >&2; exit 1
 fi
 [[ $(stat -c %a .env) == 600 ]]
 cp .env expected.env
 if bash "$helper" source.env test_db 3308; then echo 'Existing environment overwritten' >&2; exit 1; fi
 cmp .env expected.env
 rm .env
 printf 'APP_ENV=local\n' > invalid.env
 if bash "$helper" invalid.env test_db 3308; then echo 'Missing APP_KEY accepted' >&2; exit 1; fi
 [[ ! -e .env ]]
 cat source.env source.env > duplicate.env
 if bash "$helper" duplicate.env test_db 3308; then echo 'Duplicate APP_KEY accepted' >&2; exit 1; fi
 [[ ! -e .env ]]
)
echo 'Recovery environment checks passed'
\nno'
reject 'Port: 3310' bash restore.sh "$b" "$dest" <<< 
reject 'Cancelled' bash restore.sh "$b" "$dest" <<< $'3308\nno'
reject 'Cancelled' bash restore.sh "$b" "$dest" <<< $'\n'
# A simulated clone failure must leave the new directory for inspection.
if output=$(bash "$root/restore.sh" "$b" "$dest" <<< $'3308\nyes' 2>&1); then
 echo 'Mock clone unexpectedly succeeded' >&2; exit 1
fi
grep -Fq 'Recovery failed during checkout' <<< "$output"
[[ -d $dest ]]
echo 'Recovery safeguard checks passed'

# Exercise the real environment generator without a database.
(
 mkdir "$tmp/env-test"
 cd "$tmp/env-test"
 cp "$b/environment" source.env
 printf 'DB_HOST=production.example.test\nDB_PASSWORD=production-secret\nMAIL_PASSWORD=mail-secret\nOPENAI_API_KEY=ai-secret\nDB_URL=mysql://production\n' >> source.env
 export RECOVERY_PASSWORD=test-recovery-password
 helper="$root/installer/recovery-environment.sh"
 bash "$helper" source.env test_db 3308
 diff <(grep '^APP_KEY=' source.env) <(grep '^APP_KEY=' .env)
 for setting in APP_ENV=local APP_DEBUG=false DB_CONNECTION=mysql DB_HOST=127.0.0.1 DB_PORT=3308 DB_DATABASE=test_db DB_USERNAME=legal_desk_recovery DB_PASSWORD=test-recovery-password MAIL_MAILER=log QUEUE_CONNECTION=sync AI_CASE_ASSISTANT_ENABLED=false DOCUMENT_SCAN_ENABLED=false; do
  grep -Fxq "$setting" .env
 done
 if grep -Eq 'production|mail-secret|ai-secret|^DB_URL=|^OPENAI_API_KEY=|^MAIL_PASSWORD=' .env; then
  echo 'Source credentials leaked into recovery environment' >&2; exit 1
 fi
 [[ $(stat -c %a .env) == 600 ]]
 cp .env expected.env
 if bash "$helper" source.env test_db 3308; then echo 'Existing environment overwritten' >&2; exit 1; fi
 cmp .env expected.env
 rm .env
 printf 'APP_ENV=local\n' > invalid.env
 if bash "$helper" invalid.env test_db 3308; then echo 'Missing APP_KEY accepted' >&2; exit 1; fi
 [[ ! -e .env ]]
 cat source.env source.env > duplicate.env
 if bash "$helper" duplicate.env test_db 3308; then echo 'Duplicate APP_KEY accepted' >&2; exit 1; fi
 [[ ! -e .env ]]
)
echo 'Recovery environment checks passed'
abc\n3310\nno'
reject 'Cancelled' bash restore.sh "$b" "$dest" <<< $'3308\nno'
reject 'Cancelled' bash restore.sh "$b" "$dest" <<< $'\n'
# A simulated clone failure must leave the new directory for inspection.
if output=$(bash "$root/restore.sh" "$b" "$dest" <<< $'3308\nyes' 2>&1); then
 echo 'Mock clone unexpectedly succeeded' >&2; exit 1
fi
grep -Fq 'Recovery failed during checkout' <<< "$output"
[[ -d $dest ]]
echo 'Recovery safeguard checks passed'

# Exercise the real environment generator without a database.
(
 mkdir "$tmp/env-test"
 cd "$tmp/env-test"
 cp "$b/environment" source.env
 printf 'DB_HOST=production.example.test\nDB_PASSWORD=production-secret\nMAIL_PASSWORD=mail-secret\nOPENAI_API_KEY=ai-secret\nDB_URL=mysql://production\n' >> source.env
 export RECOVERY_PASSWORD=test-recovery-password
 helper="$root/installer/recovery-environment.sh"
 bash "$helper" source.env test_db 3308
 diff <(grep '^APP_KEY=' source.env) <(grep '^APP_KEY=' .env)
 for setting in APP_ENV=local APP_DEBUG=false DB_CONNECTION=mysql DB_HOST=127.0.0.1 DB_PORT=3308 DB_DATABASE=test_db DB_USERNAME=legal_desk_recovery DB_PASSWORD=test-recovery-password MAIL_MAILER=log QUEUE_CONNECTION=sync AI_CASE_ASSISTANT_ENABLED=false DOCUMENT_SCAN_ENABLED=false; do
  grep -Fxq "$setting" .env
 done
 if grep -Eq 'production|mail-secret|ai-secret|^DB_URL=|^OPENAI_API_KEY=|^MAIL_PASSWORD=' .env; then
  echo 'Source credentials leaked into recovery environment' >&2; exit 1
 fi
 [[ $(stat -c %a .env) == 600 ]]
 cp .env expected.env
 if bash "$helper" source.env test_db 3308; then echo 'Existing environment overwritten' >&2; exit 1; fi
 cmp .env expected.env
 rm .env
 printf 'APP_ENV=local\n' > invalid.env
 if bash "$helper" invalid.env test_db 3308; then echo 'Missing APP_KEY accepted' >&2; exit 1; fi
 [[ ! -e .env ]]
 cat source.env source.env > duplicate.env
 if bash "$helper" duplicate.env test_db 3308; then echo 'Duplicate APP_KEY accepted' >&2; exit 1; fi
 [[ ! -e .env ]]
)
echo 'Recovery environment checks passed'
