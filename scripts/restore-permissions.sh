#!/usr/bin/env bash
set -Eeuo pipefail
umask 0027

WEB_USER=www-data
WEB_GROUP=www-data
PHP_BIN=php8.5

trap 'echo "ERROR: Recovery stopped at line $LINENO. Some permissions may already have changed." >&2' ERR
fail() { echo "ERROR: $*" >&2; exit 1; }
[[ $# == 0 ]] || fail 'Run without arguments.'
[[ $EUID != 0 ]] || fail 'Run as the deployment owner, not root.'
current_user=$(id -un)
read -r -p "Application owner [$current_user]: " OWNER
OWNER=${OWNER:-$current_user}
[[ "$OWNER" == "$current_user" ]] || fail "Log in as $OWNER and run this script again."
id "$OWNER" >/dev/null || fail 'Unknown owner.' 
read -r -p "Application directory [$(pwd -P)]: " APP_DIR
APP_DIR=${APP_DIR:-$(pwd -P)}
[[ "$APP_DIR" == /* ]] || fail 'Enter an absolute application directory path.'
[[ -d "$APP_DIR" && ! -L "$APP_DIR" ]] || fail 'Application directory missing or symlinked.'
cd -- "$APP_DIR" || fail 'Cannot access application directory.'
APP_DIR=$(pwd -P)
[[ "$APP_DIR" != / ]] || fail 'Refusing to repair filesystem root.'
[[ $(stat -c %U .) == "$OWNER" ]] || fail 'Application directory is not owned by the selected owner.' 
[[ -f artisan && ! -L artisan && -f composer.json && ! -L composer.json && -f .env && ! -L .env ]] || fail 'Expected Laravel checkout with local .env.'
[[ -f vendor/autoload.php && -f public/build/manifest.json ]] || fail 'Dependencies or compiled assets missing; permission repair cannot recreate them.'
for dir in app bootstrap config database packages resources routes vendor public storage bootstrap/cache; do
    [[ -d "$dir" && ! -L "$dir" ]] || fail "Missing or symlinked directory: $dir"
done
command -v "$PHP_BIN" >/dev/null
getent group "$WEB_GROUP" >/dev/null
id "$WEB_USER" >/dev/null
printf 'Target: %s\nOwner: %s\nWeb group: %s\n' "$APP_DIR" "$OWNER" "$WEB_GROUP"
echo 'Confirm storage and bootstrap/cache are exclusive to this checkout, not shared or bind-mounted.'
read -r -p 'Type RESTORE to continue: ' answer
[[ "$answer" == RESTORE ]] || fail 'Cancelled.'
sudo -v
parent=$(dirname -- "$APP_DIR")
while :; do
    sudo -u "$WEB_USER" test -x "$parent" || fail "Web user cannot traverse parent directory: $parent. No permissions changed."
    [[ "$parent" == / ]] && break
    parent=$(dirname -- "$parent")
done

echo '[1/5] Repairing application directory and entry files...'
sudo chgrp "$WEB_GROUP" . artisan composer.json
sudo chmod g+rx,g+s .
sudo chmod g+r artisan composer.json

echo '[2/5] Repairing source, dependencies and public assets...'
for dir in app bootstrap config database packages resources routes vendor public; do
    sudo find -P "$dir" -xdev -type d -exec chgrp "$WEB_GROUP" {} + -exec chmod g+rx,g+s {} +
    sudo find -P "$dir" -xdev -type f -exec chgrp "$WEB_GROUP" {} + -exec chmod g+r {} +
done

echo '[3/5] Repairing writable Laravel directories...'
for dir in storage bootstrap/cache; do
    sudo find -P "$dir" -xdev -type d -exec chgrp "$WEB_GROUP" {} + -exec chmod g+rwx,g+s {} +
    sudo find -P "$dir" -xdev -type f -exec chgrp "$WEB_GROUP" {} + -exec chmod g+rw {} +
done

echo '[4/5] Securing environment configuration...'
sudo chown "$OWNER:$WEB_GROUP" .env
sudo chmod 640 .env

echo '[5/5] Verifying access as Apache...'
sudo -u "$WEB_USER" test -r .env
sudo -u "$WEB_USER" test -r public/build/manifest.json
sudo -u "$WEB_USER" test -w storage
sudo -u "$WEB_USER" test -w bootstrap/cache
sudo -u "$WEB_USER" "$PHP_BIN" -r 'require $argv[1]; echo "Composer autoload OK\n";' "$APP_DIR/vendor/autoload.php"
sudo -u "$WEB_USER" "$PHP_BIN" artisan --version
echo 'Permission repair and CLI checks passed.'
read -r -p 'Run Case Management database migration verification? [y/N]: ' verify
if [[ "$verify" =~ ^[Yy]$ ]]; then
    if sudo -u "$WEB_USER" "$PHP_BIN" artisan migrations:check-deployment; then
        echo 'Database migration verification passed.'
    else
        echo 'WARNING: Database migration verification failed; permission repair passed.' >&2
        exit 2
    fi
else
    echo 'Database migration verification skipped.'
fi
echo 'Verify the application in your browser.'
