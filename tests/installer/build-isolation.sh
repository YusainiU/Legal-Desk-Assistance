#!/usr/bin/env bash
# Run on the disposable deployment host with its actual Node and npm.
set -euo pipefail
umask 077
cd "$(dirname "$0")/../.."
source installer/deploy-dependencies.sh
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp"
mkdir -p stage/public stage/node_modules
echo private > marker
cd stage
echo '{"name":"fixture","scripts":{"build":"node build.cjs"}}' > package.json
cat > build.cjs <<'JS'
const fs = require('node:fs');
const assert = require('node:assert/strict');
assert.equal(process.cwd(), '/stage');
assert.equal(process.env.FIXTURE_PRIVATE, undefined);
assert.equal(fs.existsSync('../marker'), false);
assert.equal(fs.existsSync(fs.readFileSync('marker-path', 'utf8').trim()), false);
assert.throws(() => fs.writeFileSync('unexpected', 'test'), {code: 'EROFS'});
assert.throws(() => fs.writeFileSync('node_modules/unexpected', 'test'), {code: 'EROFS'});
assert.equal(Object.keys(require('node:os').networkInterfaces()).some(name => name !== 'lo'), false);
fs.writeFileSync('node_modules/.vite-temp/scratch', 'temporary');
fs.writeFileSync('public/build/result', 'isolated');
JS
echo "$tmp/marker" > marker-path
export FIXTURE_PRIVATE=private
build_assets
[[ $(cat public/build/result) == isolated && ! -e node_modules/.vite-temp/scratch ]]
if build_assets 2>/dev/null; then echo 'Reused output directory' >&2; exit 1; fi
echo 'PASS isolated npm build, read-only inputs, private scratch and fresh output'
