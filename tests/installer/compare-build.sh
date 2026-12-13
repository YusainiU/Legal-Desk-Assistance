#!/usr/bin/env bash
# Compare a fresh CI build and the deployment of the same reviewed revision.
set -euo pipefail
[[ $# == 2 ]] || { echo 'Expected CI_ROOT DEPLOYED_ROOT' >&2; exit 1; }
ci=$(realpath -e "$1")
deployed=$(realpath -e "$2")
revision=$(git -C "$ci" rev-parse --verify HEAD)
[[ $ci != "$deployed" && $revision == "$(git -C "$deployed" rev-parse --verify HEAD)" ]]
for tree in "$ci" "$deployed"; do
 (cd "$tree" && php installer/verify-assets.php)
done
diff --no-dereference -qr "$ci/public/build" "$deployed/public/build"
echo 'Verified matching CI and deployed Vite trees'
