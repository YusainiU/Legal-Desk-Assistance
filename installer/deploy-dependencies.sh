# Sourced only by update.sh after verification. No migrations or storage changes.
deployment_guard(){
 local result
 result=$(php installer/deployment-guard.php "$@") || return 1
 if [[ $1 == enter ]]; then
  [[ $result =~ ^[a-f0-9]{64}$ ]] || return 1
  echo "$result"
 else
  [[ $result == guard-ok ]]
 fi
}

verify_revision(){
 local file
 [[ $(git rev-parse --verify HEAD) == "$1" ]] || return 1
 git diff --quiet HEAD -- && git diff --cached --quiet HEAD -- || return 1
 for file in composer.json composer.lock package.json package-lock.json; do
  git cat-file blob "$1:$file" | cmp -s - "$file" || return 1
 done
}

recover_dependencies(){
 # Fail closed if maintenance, admission or the deployed revision changed.
 deployment_guard owned "$ownership"
 verify_revision "$candidate"
 for part in vendor public/build bootstrap/cache; do
  mv -T "$part" "$operation/failed/${part##*/}"
  mv -T "$operation/previous/${part##*/}" "$part"
 done
 git checkout -q --detach "$base"
 verify_revision "$base"
 deployment_guard health "$ownership"
 deployment_guard release "$ownership"
 echo RESTORED > "$operation/status"
 echo 'Previous dependency trees and assets restored and verified. Deployment failed.' >&2
}

deployment_failure(){
 local rc=$?
 trap - EXIT INT TERM
 if ((rc)); then
  echo "Deployment failed. Preserve $operation and keep writers paused." >&2
  if [[ $phase == promoted ]]; then recover_dependencies; fi
 fi
 exit "$rc"
}

# Run project JavaScript offline. Only the Vite output persists outside the sandbox.
build_assets(){
 local node npm
 node=$(realpath -e "$(command -v node)") || return 1
 npm=$(realpath -e "$(command -v npm)") || return 1
 [[ $npm == */bin/npm-cli.js && -d public && ! -L public && -d node_modules && ! -L node_modules ]] || return 1
 mkdir public/build node_modules/.vite-temp || return 1
 /usr/bin/bwrap --unshare-all --unshare-user --disable-userns --die-with-parent --new-session \
  --clearenv --setenv HOME /tmp --setenv PATH /tools:/usr/bin \
  --ro-bind /usr /usr --symlink usr/bin /bin --symlink usr/lib /lib --symlink usr/lib64 /lib64 \
  --ro-bind "$node" /tools/node --ro-bind "${npm%/bin/npm-cli.js}" /tools/npm-cli \
  --proc /proc --dev /dev --tmpfs /tmp --ro-bind "$PWD" /stage \
  --tmpfs /stage/node_modules/.vite-temp --bind "$PWD/public/build" /stage/public/build \
  --chdir /stage -- /tools/node /tools/npm-cli/bin/npm-cli.js run build --ignore-scripts </dev/null
}

deploy_dependencies(){
 base=$1
 candidate=$2
 local branch=$3 request=$4 verifier=$5 lock=storage/app/security-auditor/deployment.lock
 local resolved claimed part
 [[ -f $lock && ! -L $lock && ! -e public/hot && ! -L public/hot ]] || die 'Missing lock or Vite development server present'
 exec 8<"$lock"
 flock -n 8 || die 'Application deployment lock occupied'
 deployment_guard baseline
 # Building under .git changes Tailwind source discovery. Use a private sibling.
 [[ -O .. && $(stat -c %a ..) == 700 ]] || die 'Private fixture parent required'
 operation=$(mktemp -d ../legal-desk-deploy.XXXXXXXX)
 operation=$(realpath "$operation")
 echo "Deployment evidence: $operation"
 phase=preparation
 trap deployment_failure EXIT
 trap 'exit 130' INT
 trap 'exit 143' TERM
 mkdir "$operation"/{stage,previous,failed,home}
 printf '%s\n' "$base" "$candidate" > "$operation/revisions"
 echo PREPARING > "$operation/status"
 (umask 022; git archive "$candidate" | tar -xf - -C "$operation/stage")
 deployment_guard candidate "$operation/stage/composer.lock"
 (
  cd "$operation/stage" || exit 1
  clean=(env -i "PATH=$PATH" "HOME=$operation/home" "COMPOSER_HOME=$operation/home/composer"
         "npm_config_cache=$operation/home/npm" GIT_TERMINAL_PROMPT=0 SSH_ASKPASS_REQUIRE=never)
  umask 022
  "${clean[@]}" composer --no-plugins --no-scripts install --no-dev --prefer-dist --optimize-autoloader --no-interaction
  "${clean[@]}" composer --no-plugins --no-scripts check-platform-reqs --no-dev
  "${clean[@]}" npm ci --ignore-scripts --no-audit
  build_assets
  "${clean[@]}" php installer/verify-assets.php --deployment
 ) 8>&- 9>&-
 for part in vendor public/build bootstrap/cache; do
  [[ -d $part && ! -L $part && $(stat -c %d "$part") == "$(stat -c %d "$operation")" ]] || die 'Unsafe deployment layout'
 done
 verify_revision "$base"
 for part in composer.json composer.lock package.json package-lock.json; do
  git cat-file blob "$candidate:$part" | cmp -s - "$operation/stage/$part"
 done
 deployment_guard baseline
 resolved=$(git rev-parse --verify "refs/remotes/origin/$branch^{commit}")
 claimed=$(bash -s -- claim-deployment "$base" "$candidate" "$resolved" "$request" <<<"$verifier")
 [[ $claimed == "$candidate" ]] || die 'Unexpected deployment claim'
 ownership=$(deployment_guard enter)
 [[ $ownership =~ ^[a-f0-9]{64}$ ]] || die 'Unverified maintenance identity'
 echo "$ownership" > "$operation/maintenance"
 echo PROMOTING > "$operation/status"
 deployment_guard owned "$ownership"
 git checkout -q --detach "$candidate"
 for part in vendor public/build bootstrap/cache; do
  mv -T "$part" "$operation/previous/${part##*/}"
  mv -T "$operation/stage/$part" "$part"
 done
 phase=promoted
 verify_revision "$candidate"
 deployment_guard owned "$ownership"
 php artisan security:audit --composer --npm --no-interaction --no-ansi > "$operation/audit"
 grep -Fxq 'COMPOSER: passed' "$operation/audit"
 grep -Fxq 'NPM: passed' "$operation/audit"
 deployment_guard health "$ownership"
 verify_revision "$candidate"
 phase=release
 deployment_guard release "$ownership"
 echo VERIFIED > "$operation/status"
 trap - EXIT INT TERM
 echo "Verified dependency deployment: $candidate"
}
