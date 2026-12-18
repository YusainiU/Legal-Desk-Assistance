#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
cd -- "$(dirname -- "$0")"
die(){ printf '%s\n' "$*" >&2; exit 1; }
[[ $(id -u) != 0 ]] || die 'Run as deployment user, not root.'
check_mode=
case ${1:-} in
 --verify-proposal) check_mode='verify-target' ;;
 --approval-request) check_mode='approval-request' ;;
 --accept-proposal) check_mode='accept-proposal' ;;
 --deployment-request) check_mode='deployment-request' ;;
 --deploy-proposal) check_mode='check-deployment' ;;
 --deploy-confirmed-proposal) check_mode='confirm-deployment' ;;
esac
if [[ $check_mode == accept-proposal || $check_mode == check-deployment ]]; then
 [[ $# == 6 ]] || die 'Expected BASE_SHA CANDIDATE_SHA ORIGIN_BRANCH ABSOLUTE_VERIFIER_PATH ABSOLUTE_REQUEST_PATH'
elif [[ -n $check_mode ]]; then
 [[ $# == 5 ]] || die 'Expected BASE_SHA CANDIDATE_SHA ORIGIN_BRANCH ABSOLUTE_VERIFIER_PATH'
 if [[ $check_mode == confirm-deployment ]]; then
  [[ -t 0 && -t 1 ]] || die 'Confirmation requires an authenticated deployment terminal'
 fi
else
 [[ $# == 2 ]] || die 'Usage: bash update.sh REVIEWED_REF ABSOLUTE_BACKUP_DIRECTORY'
fi
# Reject inherited application settings before invoking Laravel or Composer.
for setting in $(compgen -e); do
 case "$setting" in
 APP_*|DB_*|DATABASE_URL|MYSQL_*|MAIL_*|QUEUE_*|CACHE_*|SESSION_*|FILESYSTEM_*|AI_*|OPENAI_*|DOCUMENT_SCAN_*|REDIS_*)
  printf 'Inherited configuration variable %s; unset it before proceeding.\n' "$setting" >&2
  exit 1;;
 esac
done
[[ -d .git ]] || die 'Existing Git installation required'
if [[ -n $check_mode ]]; then
 export GIT_NO_REPLACE_OBJECTS=1 GIT_OPTIONAL_LOCKS=0 GIT_NO_LAZY_FETCH=1
else
 ref=$1
 backup_root=$2
 [[ $ref != -* && $backup_root == /* ]] || die 'Invalid arguments'
 [[ -f artisan && -f .env && -f vendor/autoload.php ]] || die 'Existing Git installation required'
 for cmd in git php composer npm node mysqldump tar flock realpath sha256sum; do command -v "$cmd" >/dev/null || die "Missing $cmd"; done
fi
exec 9>>.git/legal-desk-update.lock
flock -n 9 || die 'Another updater is running'
status=$(git status --porcelain)
[[ -z $status ]] || die 'Working tree is not clean; review changes first'
[[ ! -e storage/framework/down && ! -L storage/framework/down ]] || die 'Application already in maintenance mode; investigate first'
if [[ -n $check_mode ]]; then
 # Check an already fetched origin branch.
 git check-ref-format "refs/remotes/origin/$4" || die 'Invalid review branch'
 target=$(git rev-parse --verify "refs/remotes/origin/$4^{commit}") || die 'Review branch unavailable'
 [[ $5 == /* && -f $5 && ! -L $5 ]] || die 'Missing Auditor verifier'
 # Only the historical Git check may use the previous pinned helper.
 size=$(stat -c %s -- "$5")
 [[ $size == 7537 || $size == 7037 || ( $size == 4151 && $check_mode == verify-target ) ]] || die 'Untrusted Auditor verifier'
 verifier=$(head -c "$size" -- "$5")
 digest=$(printf '%s\n' "$verifier" | sha256sum)
 case ${digest%% *} in
  8275548f9a2359e21d29c0d2b0c77f169488c5ad927f2aa0186e17c85cc41a17) ;;
  088c9e86a701e3e7153887a92e8eeda41b20e902908ec27d693e65647381fcc6)
   [[ $check_mode != *deployment* ]] || die 'Verifier does not support execution' ;;
  7a1bb414a412471539c1cb41f8f2840be85985cb4683fbba480a6c50756fad2e)
   [[ $check_mode == verify-target ]] || die 'Verifier does not support approval' ;;
  *) die 'Untrusted Auditor verifier' ;;
 esac
 if [[ $check_mode != verify-target ]]; then
  # The host must have the admission-aware package. An older lock check is insufficient.
  preflight=$(php artisan security:deployment-lock --check-admission --no-ansi --no-interaction) ||
   die 'Application deployment preflight blocked or unavailable'
  [[ $preflight == auditor-preflight-clear-v1 ]] || die 'Unexpected deployment preflight result'
 fi
 verifier_mode=$check_mode
 if [[ $check_mode == confirm-deployment ]]; then verifier_mode='verify-target'; fi
 args=("$verifier_mode" "$2" "$3" "$target")
 if [[ $check_mode == accept-proposal || $check_mode == check-deployment ]]; then args+=("$6"); fi
 verified=$(bash -s -- "${args[@]}" <<<"$verifier") || die 'Auditor verification failed'
 if [[ $check_mode == check-deployment || $check_mode == confirm-deployment ]]; then
  [[ $verified == "$target" ]] || die 'Unexpected Auditor verification result'
  # Keep the updater lock open until promotion or recovery finishes.
  source installer/deploy-dependencies.sh
  deploy_dependencies "$2" "$3" "$4" "$verifier" "$check_mode" "${6:-}"
 elif [[ $check_mode == approval-request || $check_mode == deployment-request ]]; then
  printf '%s\n' "$verified"
 else
  [[ $verified == "$target" ]] || die 'Unexpected Auditor verification result'
  if [[ $check_mode == accept-proposal ]]; then
   printf 'Administrator approval recorded without deployment: %s\n' "$verified"
  else
   printf 'Verified Git target only: %s\n' "$verified"
  fi
 fi
 exit 0
fi
root=$(pwd -P)
backup_root=$(realpath -m "$backup_root")
[[ $backup_root != "$root" && $backup_root != "$root/"* ]] || die 'Backups must be outside application tree'
git fetch --tags origin
target=$(git rev-parse --verify "refs/remotes/origin/$ref^{commit}" 2>/dev/null || git rev-parse --verify "$ref^{commit}")
old=$(git rev-parse HEAD)
git merge-base --is-ancestor "$old" "$target" || die 'Target is not a forward upgrade'
git cat-file -e "$target:composer.lock"
git cat-file -e "$target:package-lock.json"
printf 'Current: %s\nTarget: %s\nBackup directory: %s\n' "$old" "$target" "$backup_root"
read -rp 'Confirm reviewed target, tested restore plan, and paused ALL database and document writers (including web traffic, workers, scheduler and external integrations) on all hosts [yes/no]: ' answer
[[ $answer == yes ]] || die 'Cancelled'
# Missing storage is ambiguous: never silently assume that documents are absent.
if [[ ! -d storage/app ]]; then
 echo 'storage/app is missing. Verify configured document storage and confirm no files are missing.'
 read -rp 'Confirmed empty local storage; create required directories? [yes/no]: ' answer
 [[ $answer == yes ]] || die 'Storage validation cancelled'
 mkdir -p storage/app/private storage/app/public
fi
[[ -r storage/app && -x storage/app && -r .env ]] || die 'Backup source not readable'
mkdir -p -- "$backup_root"
[[ -w $backup_root ]] || die 'Backup directory not writable'
# Conservative storage-only estimate; SQL and dependency growth need additional headroom.
storage_kb=$(du -sk storage/app | cut -f1)
available_kb=$(df -Pk "$backup_root" | awk 'END {print $4}')
app_available_kb=$(df -Pk "$root" | awk 'END {print $4}')
[[ $storage_kb =~ ^[0-9]+$ && $available_kb =~ ^[0-9]+$ && $app_available_kb =~ ^[0-9]+$ ]] || die 'Cannot estimate disk space'
((available_kb >= storage_kb + 1048576 && app_available_kb >= 1048576)) || die 'Insufficient disk space: require storage size plus 1 GiB backup headroom and 1 GiB application headroom'
[[ -z $(find storage/app -type l -print -quit) ]] || die 'Symlinked storage is unsupported'
[[ ! -L storage && ! -L storage/app ]] || die 'Symlinked storage root is unsupported'
backup=$(mktemp -d "$backup_root/legal-desk-$(date -u +%Y%m%dT%H%M%SZ)-XXXXXX")
printf '%s\n' "$old" > "$backup/previous-commit"
printf '%s\n' "$target" > "$backup/target-commit"
phase=preflight
maintenance=0
printf '%s\n' INCOMPLETE > "$backup/STATUS"
cleanup(){
 local rc=$?
 trap - EXIT
 rm -f -- "$backup/mysql.cnf"
 if ((rc != 0)); then
  printf 'Update failed during %s. Backup directory: %s\n' "$phase" "$backup" >&2
  if [[ $phase == preflight || $phase == backup ]]; then
   echo 'No application upgrade started. Backup may be incomplete.' >&2
   if ((maintenance)); then
    if php artisan up; then echo 'Application access restored; inspect backup and retry.' >&2
    else echo 'Could not restore access; investigate and run php artisan up when safe.' >&2; fi
   fi
  else
   echo 'Keep application offline; inspect failure and verified backup before recovery. Do not blindly rerun or migrate.' >&2
  fi
 fi
 exit "$rc"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
# Use effective Laravel configuration, including cached configuration.
php <<'PHP' > "$backup/mysql.cnf"
<?php
require 'vendor/autoload.php';
$app=require 'bootstrap/app.php';
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$c=config('database.connections.'.config('database.default'));
if(config('filesystems.default')!=='local'||config('filesystems.disks.local.root')!==storage_path('app/private')||config('filesystems.disks.public.root')!==storage_path('app/public')){
 fwrite(STDERR,"Unsupported storage configuration; manual backup required.\n");exit(1);
}
if(($c['driver']??null)!=='mysql'||!empty($c['url'])||!empty($c['unix_socket'])||!empty($c['read'])||!empty($c['write']))exit(1);
foreach(['host','port','database','username','password'] as $k){
 if(!isset($c[$k])||!is_scalar($c[$k])||preg_match('/[\x00-\x1f]/',(string)$c[$k]))exit(1);
}
if(!preg_match('/^[A-Za-z0-9_]{1,64}$/',$c['database']))exit(1);
$env=Dotenv\Dotenv::createArrayBacked(getcwd())->load();
foreach(['host'=>'DB_HOST','port'=>'DB_PORT','database'=>'DB_DATABASE','username'=>'DB_USERNAME','password'=>'DB_PASSWORD'] as $key=>$name){
 if(!array_key_exists($name,$env)||(string)$c[$key] !== (string)$env[$name]){
  fwrite(STDERR,"Effective database configuration differs from .env: $name\n");exit(1);
 }
}
if(($c['host']??'')==='localhost'){fwrite(STDERR,"Use an explicit TCP database host (127.0.0.1 for local MySQL) before updating.\n");exit(1);}
if(($env['DB_CONNECTION']??'')!=='mysql'||!empty($env['DB_URL'])||!empty($env['DB_SOCKET']))exit(1);
echo "[client]\n";
foreach(['host'=>'host','port'=>'port','username'=>'user','password'=>'password'] as $k=>$opt){
 echo $opt.'="'.addcslashes((string)$c[$k],"\\\"")."\"\n";
}
PHP
db=$(php -r 'require "vendor/autoload.php";$a=require "bootstrap/app.php";$a->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();echo config("database.connections.".config("database.default").".database");')
[[ $db =~ ^[A-Za-z0-9_]+$ ]] || die 'Unsupported database name'
phase=backup
maintenance=1
php artisan down
echo 'Backing up environment...'
cp -p .env "$backup/environment"
chmod 600 "$backup/environment"
echo 'Backing up database...'
mysqldump --defaults-file="$backup/mysql.cnf" --protocol=TCP --single-transaction --quick --no-tablespaces --triggers --databases "$db" > "$backup/database.sql"
rm -f -- "$backup/mysql.cnf"
test -s "$backup/database.sql"
echo 'Backing up application storage...'
tar -czf "$backup/storage.tar.gz" storage/app
tar -tzf "$backup/storage.tar.gz" >/dev/null
cmp -s .env "$backup/environment"
echo 'Verifying backup checksums...'
(cd "$backup" && sha256sum database.sql environment storage.tar.gz previous-commit target-commit > SHA256SUMS && sha256sum -c SHA256SUMS)
printf '%s\n' COMPLETE > "$backup/STATUS"
echo "Backups created: $backup"
phase=checkout
# Application artifacts need normal deployment permissions, not backup-only modes.
umask 022
git checkout --detach "$target"
phase=dependencies
composer install --no-dev --prefer-dist --optimize-autoloader --no-interaction
composer check-platform-reqs --no-dev
npm ci
npm run build
php installer/verify-assets.php
cmp -s .env "$backup/environment" || die 'Environment changed unexpectedly'
php artisan config:clear
php artisan route:clear
php artisan view:clear
php artisan event:clear
phase=migration
php artisan migrate --force
phase=verification
php artisan config:cache
php artisan view:cache
php artisan migrate:status
php artisan schedule:list
php artisan queue:restart
cmp -s .env "$backup/environment" || die 'Environment changed unexpectedly'
php artisan up
maintenance=0
trap - EXIT INT TERM
echo "Updated to $target. Resume scheduler/workers and verify HTTPS, authentication, documents and email."
echo "Retain protected backups at $backup according to firm policy."
