#!/usr/bin/env bash
# Isolated recovery drill only. Never point this utility at a live database.
set -Eeuo pipefail
umask 077
die(){ echo "$*" >&2; exit 1; }
[[ $(id -u) != 0 ]] || die 'Run as an unprivileged user'
[[ $# == 2 && $2 == /* ]] || die 'Usage: bash restore.sh BACKUP_DIRECTORY ABSOLUTE_NEW_APP_DIRECTORY'
# Reject inherited application settings before invoking Laravel or Composer.
for setting in $(compgen -e); do
 case "$setting" in
 APP_*|DB_*|DATABASE_URL|MYSQL_*|MAIL_*|QUEUE_*|CACHE_*|SESSION_*|FILESYSTEM_*|AI_*|OPENAI_*|DOCUMENT_SCAN_*|REDIS_*)
  printf 'Inherited configuration variable %s; unset it before proceeding.\n' "$setting" >&2
  exit 1;;
 esac
done
script_dir=$(cd -- "$(dirname -- "$0")" && pwd -P)
backup=$(realpath -e -- "$1")
dest=$(realpath -m -- "$2")
[[ ! -e $2 && ! -L $2 && ! -e $dest ]] || die 'Destination must not exist'
for cmd in git docker python3 php composer npm node openssl sha256sum tar; do
 command -v "$cmd" >/dev/null || die "Missing dependency: $cmd"
done
bash "$script_dir/installer/verify-backup.sh" "$backup"
revision=$(cat "$backup/previous-commit")
# Only accept the single-database format produced by the updater.
db=$(python3 - "$backup/database.sql" <<'PY'
import re,sys
s=open(sys.argv[1],encoding='utf-8').read()
names=re.findall(r'^USE `([A-Za-z0-9_]+)`;\s*$',s,re.M)
creates=re.findall(r'^CREATE DATABASE[^\n]*?`([A-Za-z0-9_]+)`',s,re.M)
if len(names)!=1 or creates!=names or names[0].lower() in ('mysql','sys','information_schema','performance_schema'):
    sys.exit('Unsupported dump database format')
print(names[0])
PY
)
python3 - "$backup/storage.tar.gz" <<'PY'
import tarfile,sys,pathlib
with tarfile.open(sys.argv[1],'r:gz') as t:
    for m in t:
        p=pathlib.PurePosixPath(m.name)
        if p.is_absolute() or '..' in p.parts or p.parts[:2]!=('storage','app') or not (m.isfile() or m.isdir()):
            sys.exit('Unsafe storage archive member')
PY
# Check the daemon before creating any recovery files.
if ! docker_error=$(docker info --format '{{.ServerVersion}}' 2>&1); then
 printf 'Docker connectivity check failed: %s\n' "$docker_error" >&2
 if [[ $docker_error == *"permission denied"* ]]; then
  echo 'Check Docker group membership (groups; getent group docker). Activate authorised membership in a fresh session or with newgrp docker. Docker group access is root-equivalent.' >&2
 else
  echo 'Check that the local Docker daemon is running and the Docker context is correct.' >&2
 fi
 die 'Recovery cancelled before cloning; do not run restore.sh with sudo.'
fi
# The application connects to localhost; remote Docker daemons are unsupported.
endpoint=${DOCKER_HOST:-}
if [[ -z $endpoint ]]; then
 endpoint=$(docker context inspect --format '{{.Endpoints.docker.Host}}') || die 'Cannot inspect Docker context'
fi
[[ $endpoint == unix://* ]] || die 'Recovery requires a local Unix-socket Docker daemon'
port_available(){
 python3 - "$1" <<'PY'
import socket,sys
try:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.bind(("127.0.0.1", int(sys.argv[1])))
except OSError:
    sys.exit(1)
PY
}
default_port=3308
while ! port_available "$default_port"; do
 ((default_port+=1))
 ((default_port<=3399)) || die 'No available suggested port in 3308-3399; free a port and retry'
done
while true; do
 read -rp "Loopback MySQL port for NEW Docker container [$default_port]: " port || die 'Cancelled'
 port=${port:-$default_port}
 if [[ ! $port =~ ^[0-9]{1,5}$ ]] || ((10#$port < 1024 || 10#$port > 65535)); then
  echo 'Invalid port; enter a number from 1024 to 65535.' >&2
  continue
 fi
 port=$((10#$port))
 if ! port_available "$port"; then
  printf 'Port %s is already occupied or unavailable; choose another port.\n' "$port" >&2
  continue
 fi
 break
done
container="legal-desk-restore-$(openssl rand -hex 6)"
printf 'Revision: %s\nDatabase: %s\nDestination: %s\nNew container: %s\nPort: %s\n' "$revision" "$db" "$dest" "$container" "$port"
read -rp 'Confirm trusted backup, disposable test data and isolated recovery host [yes/no]: ' answer
[[ $answer == yes ]] || die 'Cancelled'
port_available "$port" || die 'Selected port became unavailable; retry recovery before cloning'
phase=checkout
trap 'rc=$?; if ((rc)); then printf "Recovery failed during %s. Inspect %s and container %s; no automatic deletion performed.\n" "$phase" "$dest" "$container" >&2; fi' EXIT
mkdir -- "$dest"
git clone https://github.com/YusainiU/Legal-Desk-Assistance.git "$dest"
cd -- "$dest"
git checkout --detach "$revision"
phase=environment
root_password=$(openssl rand -hex 32)
app_password=$(openssl rand -hex 32)
# Construct a minimal drill environment rather than copying live service credentials.
RECOVERY_PASSWORD="$app_password" bash "$script_dir/installer/recovery-environment.sh" "$backup/environment" "$db" "$port"
phase=database
if ! docker run -d --name "$container" -e MYSQL_ROOT_PASSWORD="$root_password" -p "127.0.0.1:$port:3306" mysql:8.0; then
 echo "Docker container creation failed. Check docker ps -a and port $port; inspect the named container and destination before retrying." >&2
 exit 1
fi
ready=0
for ((i=0;i<90;i++)); do
 if docker exec -e MYSQL_PWD="$root_password" "$container" mysql --no-defaults -h 127.0.0.1 -u root -N -e 'SELECT 1' >/dev/null 2>&1; then ready=1; break; fi
 sleep 2
done
((ready)) || die 'Recovery MySQL did not become ready'
docker exec -i -e MYSQL_PWD="$root_password" "$container" mysql --no-defaults -u root < "$backup/database.sql"
docker exec -i -e MYSQL_PWD="$root_password" "$container" mysql -u root <<SQL
CREATE USER 'legal_desk_recovery'@'%' IDENTIFIED BY '$app_password';
GRANT ALL PRIVILEGES ON \`$db\`.* TO 'legal_desk_recovery'@'%';
SQL
unset root_password app_password
phase=storage
mkdir -p storage/app/private storage/app/public storage/framework/cache/data storage/framework/sessions storage/framework/views storage/logs bootstrap/cache
tar --no-same-owner --no-same-permissions -xzf "$backup/storage.tar.gz"
phase=dependencies
composer install --prefer-dist --no-interaction
composer check-platform-reqs
npm ci
npm run build
php "$script_dir/installer/verify-assets.php"
phase=verification
php artisan config:clear
RECOVERY_EXPECTED_DB="$db" RECOVERY_EXPECTED_PORT="$port" php <<'PHP'
<?php
require 'vendor/autoload.php';
$app=require 'bootstrap/app.php';
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();
$c=config('database.connections.mysql');
if(config('database.default')!=='mysql'||$c['host']!=='127.0.0.1'||(string)$c['port']!==getenv('RECOVERY_EXPECTED_PORT')||$c['database']!==getenv('RECOVERY_EXPECTED_DB')||$c['username']!=='legal_desk_recovery'||!empty($c['url'])||!empty($c['unix_socket']))exit(1);
Illuminate\Support\Facades\DB::connection()->getPdo();
PHP
php artisan migrate:status
echo "Recovery built at $dest; container: $container"
echo 'Review migration status, stored integration settings and network isolation before launching.'
echo 'No migrations executed. No workers or scheduler started.'
echo 'After review: php artisan serve --host=127.0.0.1 --port=8003'
