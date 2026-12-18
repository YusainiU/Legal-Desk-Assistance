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

# Compare the complete validated output with the protected CI record.
verify_ci_assets(){
 local root=$1 verifier="$PWD/installer/verify-assets.php" record=".git/security-auditor/assets-$candidate.sha256"
 [[ -f $record && ! -L $record && -O $record && $(stat -c %a "$record") == 600 ]] || return 1
 (
  export LC_ALL=C
  cd "$root" || exit 1
  env -i "PATH=$PATH" php "$verifier" --deployment || exit 1
  sha256sum public/build/manifest.json public/build/assets/*
 ) | cmp -s "$record" -
}

# Laravel creates these two generated manifests while bootstrapping after promotion.
publish_runtime_manifests(){
 local manifest
 for manifest in bootstrap/cache/{packages,services}.php; do
  if [[ ! -e $manifest && ! -L $manifest ]]; then continue; fi
  [[ -f $manifest && ! -L $manifest && -O $manifest && $(stat -c %h "$manifest") == 1 ]] || return 1
  chmod 644 -- "$manifest" || return 1
 done
}

# A failed rename may leave a gap. Record both directory identities before
# checkout so even an abrupt stop leaves evidence for offline reconciliation.
record_trees(){
 local part
 for part in vendor public/build bootstrap/cache; do
  [[ -d $part && ! -L $part && -d $operation/stage/$part && ! -L $operation/stage/$part ]] || return 1
  stat -c '%d:%i %n' "$part" "$operation/stage/$part" || return 1
 done > "$operation/trees"
}

tree_id(){
 if [[ -L $1 ]]; then return 1
 elif [[ -d $1 ]]; then stat -c '%d:%i' "$1"
 elif [[ ! -e $1 ]]; then echo absent
 else return 1
 fi
}

promote_trees(){
 local part
 # Lockfiles are published inputs. The web account needs read access for health.
 (umask 022; git checkout -q --detach "$candidate")
 phase=promoting
 for part in vendor public/build bootstrap/cache; do
  mv -T "$part" "$operation/previous/${part##*/}"
  mv -T "$operation/stage/$part" "$part"
 done
 verify_revision "$candidate"
}

recover_dependencies(){
 local part previous live staged saved old new path
 local -a moved=() replaced=()
 # A missing runtime or changed hold blocks unattended recovery.
 deployment_guard owned "$ownership"
 verify_revision "$candidate"
 # Validate the entire layout before moving any evidence.
 for part in vendor public/build bootstrap/cache; do
  previous="$operation/previous/${part##*/}"
  read -r old path && [[ $path == "$part" ]] || return 1
  read -r new path && [[ $path == "$operation/stage/$part" ]] || return 1
  live=$(tree_id "$part") || return 1
  staged=$(tree_id "$operation/stage/$part") || return 1
  saved=$(tree_id "$previous") || return 1
  [[ ! -e $operation/failed/${part##*/} && ! -L $operation/failed/${part##*/} ]] || return 1
  case "$live $staged $saved" in
   "$old $new absent") continue ;;
   "absent $new $old") ;;
   "$new absent $old") replaced+=("$part") ;;
   *) return 1 ;;
  esac
  moved+=("$part")
 done < "$operation/trees"
 for part in "${replaced[@]}"; do
  mv -T "$part" "$operation/failed/${part##*/}"
 done
 for part in "${moved[@]}"; do
  mv -T "$operation/previous/${part##*/}" "$part"
 done
 (umask 022; git checkout -q --detach "$base")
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
  if [[ $phase == promoting ]]; then recover_dependencies; fi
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

confirm_dependency_deployment(){
 local branch=$1 verifier=$2 policy=.git/security-auditor installation record digest answer resolved verified
 [[ -t 0 && -t 1 ]] || die 'Confirmation requires an authenticated deployment terminal'
 [[ -d $policy && ! -L $policy && -O $policy && $(stat -c %a "$policy") == 700 &&
    -f $policy/target && ! -L $policy/target && -O $policy/target &&
    $(stat -c %a "$policy/target") == 600 ]] || die 'Private installation policy required'
 installation=$(cat "$policy/target")
 [[ $installation =~ ^[A-Za-z0-9][A-Za-z0-9._-]{0,127}$ ]] || die 'Invalid installation ID'
 record="$policy/assets-$candidate.sha256"
 digest=$(sha256sum < "$record")
 printf 'Installation: %s\nBase: %s\nCandidate: %s\n' "$installation" "$base" "$candidate"
 git --no-pager diff --stat --no-ext-diff "$base" "$candidate" -- composer.lock package-lock.json
 read -r -t 300 -p 'Deploy this reviewed update with all writers paused and recovery ready [yes/no]? ' answer ||
  die 'Deployment confirmation absent or expired'
 [[ $answer == yes ]] || die 'Dependency deployment cancelled'
 resolved=$(git rev-parse --verify "refs/remotes/origin/$branch^{commit}")
 verified=$(bash -s -- verify-target "$base" "$candidate" "$resolved" <<<"$verifier")
 [[ $verified == "$candidate" && $(cat "$policy/target") == "$installation" &&
    $(sha256sum < "$record") == "$digest" ]] || die 'Deployment scope changed after confirmation'
 verify_revision "$base"
 verify_ci_assets "$operation/stage" || die 'CI asset verification failed after confirmation'
 deployment_guard baseline
 # Bind the confirmation to this operation under both locks.
 printf 'confirmed_at=%s\naccount=%s\ninstallation=%s\nbase=%s\ncandidate=%s\nci_record_sha256=%s\n' \
  "$(date -u +%FT%TZ)" "$(id -un)" "$installation" "$base" "$candidate" "${digest%% *}" > "$operation/confirmation"
}

deploy_dependencies(){
 base=$1
 candidate=$2
 local branch=$3 verifier=$4 approval=$5 request=$6 lock=storage/app/security-auditor/deployment.lock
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
 ) 8>&- 9>&-
 for part in vendor public/build bootstrap/cache; do
  [[ -d $part && ! -L $part && $(stat -c %d "$part") == "$(stat -c %d "$operation")" ]] || die 'Unsafe deployment layout'
 done
 verify_revision "$base"
 for part in composer.json composer.lock package.json package-lock.json; do
  git cat-file blob "$candidate:$part" | cmp -s - "$operation/stage/$part"
 done
 verify_ci_assets "$operation/stage" || die 'Missing or mismatched CI asset record'
 record_trees
 deployment_guard baseline
 case $approval in
  check-deployment)
   resolved=$(git rev-parse --verify "refs/remotes/origin/$branch^{commit}")
   claimed=$(bash -s -- claim-deployment "$base" "$candidate" "$resolved" "$request" <<<"$verifier")
   [[ $claimed == "$candidate" ]] || die 'Unexpected deployment claim'
   ;;
  confirm-deployment) confirm_dependency_deployment "$branch" "$verifier" ;;
  *) die 'Unsupported deployment approval' ;;
 esac
 ownership=$(deployment_guard enter)
 [[ $ownership =~ ^[a-f0-9]{64}$ ]] || die 'Unverified maintenance identity'
 echo "$ownership" > "$operation/maintenance"
 echo PROMOTING > "$operation/status"
 deployment_guard owned "$ownership"
 promote_trees
 deployment_guard owned "$ownership"
 publish_runtime_manifests || die 'Unsafe generated Laravel runtime manifests'
 php artisan security:audit --composer --npm --no-interaction --no-ansi > "$operation/audit"
 grep -Fxq 'COMPOSER: passed' "$operation/audit"
 grep -Fxq 'NPM: passed' "$operation/audit"
 verify_ci_assets .
 deployment_guard health "$ownership"
 verify_revision "$candidate"
 phase=release
 deployment_guard release "$ownership"
 echo VERIFIED > "$operation/status"
 trap - EXIT INT TERM
 echo "Verified dependency deployment: $candidate"
}
