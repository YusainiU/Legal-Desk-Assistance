#!/usr/bin/env bash
set -Eeuo pipefail
cd "$(dirname "$0")/../.."
for script in install.sh update.sh installer/*.sh; do bash -n "$script"; done
bash install.sh --help | grep -q -- '--check-only'
if bash install.sh --unknown-option; then echo 'Unknown option accepted' >&2; exit 1; fi
if bash install.sh --mode invalid; then echo 'Invalid mode accepted' >&2; exit 1; fi
if bash update.sh; then echo 'Missing updater arguments accepted' >&2; exit 1; fi
if bash update.sh main relative-backup; then echo 'Relative backup accepted' >&2; exit 1; fi
if output=$(DB_HOST=production.example.test bash update.sh main /tmp/unused-backup 2>&1); then
 echo 'Inherited database configuration accepted' >&2; exit 1
fi
grep -Fq 'Inherited configuration variable DB_HOST' <<< "$output"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
(
 verifier="$PWD/installer/verify-assets.php"
 cd "$tmp"
 mkdir -p public/build/assets
 manifest=public/build/manifest.json
 reject_build(){ if php "$verifier" 2>/dev/null; then echo 'Incomplete Vite build accepted' >&2; exit 1; fi; }
 reject_build
 echo '{' > "$manifest"
 reject_build
 echo '{}' > "$manifest"
 reject_build
 echo '{"resources/css/app.css":{"file":"assets/app.css","isEntry":true},"resources/js/case-summary.js":{"file":"assets/app.js","isEntry":true,"dynamicImports":["pdf"]},"pdf":{"file":"assets/pdf.js"}}' > "$manifest"
 echo js > public/build/assets/app.js
 echo pdf > public/build/assets/pdf.js
 reject_build
 touch public/build/assets/app.css
 reject_build
 echo css > public/build/assets/app.css
 php "$verifier"
 php "$verifier" --deployment
 reject_output(){ if php "$verifier" --deployment 2>/dev/null; then echo 'Unexpected build output accepted' >&2; exit 1; fi; }
 echo unused > public/build/assets/extra.js
 reject_output
 mv public/build/assets/extra.js public/build/extra.txt
 reject_output
 mv public/build/extra.txt unused
 ln -s app.css public/build/assets/linked.css
 reject_output
 mv public/build/assets/linked.css linked-css
 sed -i 's/pdf[.]js/pdf.txt/' "$manifest"
 mv public/build/assets/pdf.js public/build/assets/pdf.txt
 reject_output
 sed -i 's/pdf[.]txt/pdf.js/' "$manifest"
 mv public/build/assets/pdf.txt public/build/assets/pdf.js
 php "$verifier" --deployment
 mv public/build/assets/pdf.js pdf.js
 reject_build
 ln -s ../../../pdf.js public/build/assets/pdf.js
 reject_build
 mv public/build/assets/pdf.js linked
 mv pdf.js public/build/assets/pdf.js
 sed -i 's/\["pdf"\]/["unknown"]/' "$manifest"
 reject_build
 echo 'Vite build checks passed'
)
(
 cd "$tmp"
 printf 'APP_ENV=local\nAPP_DEBUG=true\nDB_PASSWORD=old\n' > .env.example
 export APP_URL=https://example.test INSTALL_MODE=production DB_HOST=127.0.0.1 DB_PORT=3306 DB_DATABASE=test DB_USERNAME=test DB_PASSWORD='safe-test-secret'
 source "$OLDPWD/installer/environment.sh"
 configure_environment
 grep -qx 'APP_ENV="production"' .env
 grep -qx 'APP_DEBUG="false"' .env
 grep -qx 'DB_PASSWORD="safe-test-secret"' .env
 [[ $(stat -c %a .env) == 600 ]]
 cp .env original
 if (configure_environment); then echo 'Existing environment overwritten' >&2; exit 1; fi
 cmp .env original
)
# shellcheck source=installer/database.sh
source installer/database.sh
[[ $(trim_input '  example  ') == example ]]
DB_DATABASE=test DB_USERNAME=test DB_HOST=localhost DB_PORT=3306 DB_PASSWORD=''
if valid_database_inputs; then echo 'Empty password accepted' >&2; exit 1; fi
DB_PASSWORD=test-secret
valid_database_inputs
DB_DATABASE=invalid-name
if valid_database_inputs; then echo 'Unsupported database name accepted' >&2; exit 1; fi
DB_DATABASE='test'
DB_PORT=65536
if valid_database_inputs; then echo 'Invalid port accepted' >&2; exit 1; fi
DB_PORT=3306 DB_HOST='localhost;dbname=other'
if valid_database_inputs; then echo 'Invalid host accepted' >&2; exit 1; fi
# Simulate conflict checks without a real database or administrator password.
(
 mysql(){
  case "$*" in
   *"SCHEMA_NAME='taken_db'"*"User='taken_user'"*) printf '1\t1\n';;
   *"SCHEMA_NAME='taken_db'"*) printf '1\t0\n';;
   *"User='taken_user'"*) printf '0\t1\n';;
   *) printf '0\t0\n';;
  esac
 }
 output=$(provision_database 2>&1 <<'INPUT' || true
2
taken_db
taken_user
yes
taken_db
free_user
yes
free_db
taken_user
yes
free_db
free_user
no
INPUT
 )
 grep -q 'Database already exists: taken_db' <<< "$output"
 grep -q 'Username already exists: taken_user' <<< "$output"
 [[ $(grep -c 'Database already exists:' <<< "$output") == 2 ]]
 [[ $(grep -c 'Username already exists:' <<< "$output") == 2 ]]
)
bash tests/installer/proposal.sh
echo 'Installer smoke checks passed'
