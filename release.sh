#!/usr/bin/env bash
set +x
set -euo pipefail

usage() {
  cat <<'HELP'
Usage: ./release.sh --check           Validate without publishing (default)
       ./release.sh --publish         Validate and publish using NPM_TOKEN
       ./release.sh "${NPM_TOKEN}"     Validate and publish using a token argument
HELP
}

fail() {
  printf '[release] ERROR: %s\n' "$*" >&2
  exit 1
}

release_token=''
export -n release_token
case "${1---check}" in
  --check) ;;
  --publish)
    release_token=${NPM_TOKEN:-}
    [[ -n "$release_token" ]] || fail 'Set NPM_TOKEN for --publish.'
    ;;
  --help|-h) usage; exit 0 ;;
  npm_*) release_token=$1 ;;
  *) usage >&2; exit 2 ;;
esac
(( $# <= 1 )) || fail 'Expected a single argument.'
if [[ -n "$release_token" && ! "$release_token" =~ ^npm_[[:alnum:]]+$ ]]; then
  fail 'Invalid npm token format.'
fi
unset NPM_TOKEN NODE_AUTH_TOKEN TCODE_RELEASE_AUTH
set --

repo_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
registry=https://registry.npmjs.org/
umask 077
work_dir=$(mktemp -d "${TMPDIR:-/tmp}/tcode-release.XXXXXXXX")
work_dir=$(cd -- "$work_dir" && pwd -P)
trap 'rm -rf -- "$work_dir"' EXIT
touch "$work_dir/user.npmrc" "$work_dir/global.npmrc"

npm_clean() {
  npm --registry="$registry" --userconfig="$work_dir/user.npmrc" --globalconfig="$work_dir/global.npmrc" \
    --cache="$work_dir/npm-cache" --ignore-scripts --no-audit --no-fund "$@"
}

printf '[release] Checking shell syntax and assembling the npm package\n'
for file in release.sh code.sh bin/tcode; do
  bash -n "$repo_dir/$file"
done
mkdir -p "$work_dir/package/bin" "$work_dir/workspace"
cp -- "$repo_dir/"{package.json,package-lock.json,README.md,code.sh} "$work_dir/package/"
cp -- "$repo_dir/bin/tcode" "$work_dir/package/bin/"
cd -- "$work_dir/package"

metadata=$(node <<'NODE'
const assert = require('node:assert/strict');
const pkg = require('./package.json');
const lock = require('./package-lock.json');
assert.match(pkg.name, /^[a-z0-9][a-z0-9._-]*$/);
assert.match(pkg.version, /^\d+\.\d+\.\d+$/);
assert.equal(pkg.bin.tcode, 'bin/tcode');
assert.equal(lock.name, pkg.name);
assert.equal(lock.version, pkg.version);
assert.equal(lock.packages[''].name, pkg.name);
assert.equal(lock.packages[''].version, pkg.version);
console.log(`${pkg.name} ${pkg.version}`);
NODE
)
read -r package_name version <<< "$metadata"
npm_clean ci --offline
npm_clean pack --json --pack-destination="$work_dir" > "$work_dir/pack.json"
tarball="$work_dir/$package_name-$version.tgz"
node - "$work_dir/pack.json" "$package_name" "$version" <<'NODE'
const assert = require('node:assert/strict');
const [report, name, version] = process.argv.slice(2);
const [pack] = require(report);
assert.equal(pack.id, `${name}@${version}`);
assert.equal(pack.filename, `${name}-${version}.tgz`);
assert.deepEqual(pack.files.map(file => file.path).sort(), [
  'README.md', 'bin/tcode', 'code.sh', 'package.json',
]);
NODE

printf '[release] Testing the installed tarball\n'
cd -- "$work_dir/workspace"
npm_clean install --offline --global --prefix="$work_dir/prefix" "$tarball"
(
  export PATH="$work_dir/prefix/bin:$PATH"
  export XDG_DATA_HOME="$work_dir/data" XDG_STATE_HOME="$work_dir/state"
  export OPENWORK_RUNTIME_DIR="$work_dir/runtime" BUN_INSTALL_CACHE_DIR="$work_dir/bun-cache"
  export OPENWORK_NO_SYSTEM_PACKAGES=1 TCODE_BIN_DIR="$work_dir/standalone-bin"
  export TCODE_REGISTER=1 OPENWORK_PROVIDER=ollama OLLAMA_HOST=http://127.0.0.1:0
  unset OPENWORK_MODEL OPENWORK_COMPLETION_MODEL OPENWORK_AUTOCOMPLETE OPENROUTER_API_KEY

  [[ $(command -v tcode) == "$work_dir/prefix/bin/tcode" ]] || fail 'npm did not install the tcode executable.'
  [[ $(tcode --version) == "tcode $version" ]] || fail 'The npm and launcher versions differ.'
  help_text=$(tcode --help)
  [[ "$help_text" == *Usage:* && "$help_text" == *--extract-only* ]] || fail 'The installed help command failed.'
  tcode --extract-only "$work_dir/source"
  source_dir="$work_dir/source"
  [[ $(bash "$source_dir/run.sh" --version) == "tcode $version" ]] || fail 'The embedded launcher version differs.'
  node -e 'require("node:assert/strict").equal(require(process.argv[1]).version, process.argv[2])' \
    "$source_dir/package.json" "$version"
  for file in "$source_dir"/run.sh "$source_dir"/scripts/*.sh; do
    bash -n "$file"
  done
  for file in "$source_dir"/{src,scripts,test}/*.js; do
    node --check "$file"
  done

  tcode --setup-only
  [[ ! -e "$TCODE_BIN_DIR" ]] || fail 'The npm launcher tried to register a standalone command.'
  tcode --test
  tcode --smoke
  tcode --benchmark-memory
)

printf '[release] Validation passed for %s@%s\n' "$package_name" "$version"
if [[ -n "$release_token" ]]; then
  cd -- "$work_dir"
  cat > publish.npmrc <<'NPMRC'
//registry.npmjs.org/:_authToken=${TCODE_RELEASE_AUTH}
NPMRC
  TCODE_RELEASE_AUTH="$release_token" npm publish "$tarball" \
    --registry="$registry" --userconfig="$work_dir/publish.npmrc" --globalconfig="$work_dir/global.npmrc" \
    --cache="$work_dir/npm-cache" --access=public --tag=latest --ignore-scripts --dry-run=false --logs-max=0
fi
