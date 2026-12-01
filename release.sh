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
    --cache="$work_dir/npm-cache" --no-audit --no-fund "$@"
}

printf '[release] Checking shell syntax and assembling the npm package\n'
for file in release.sh code.sh bin/tcode; do
  bash -n "$repo_dir/$file"
done
node --check "$repo_dir/scripts/install-launchers.cjs"
mkdir -p "$work_dir/package/bin" "$work_dir/package/scripts" "$work_dir/workspace"
cp -- "$repo_dir/"{package.json,package-lock.json,README.md,code.sh} "$work_dir/package/"
cp -- "$repo_dir/bin/tcode" "$work_dir/package/bin/"
cp -- "$repo_dir/scripts/install-launchers.cjs" "$work_dir/package/scripts/"
cd -- "$work_dir/package"

metadata=$(node <<'NODE'
const assert = require('node:assert/strict');
const pkg = require('./package.json');
const lock = require('./package-lock.json');
assert.match(pkg.name, /^[a-z0-9][a-z0-9._-]*$/);
assert.match(pkg.version, /^\d+\.\d+\.\d+$/);
assert.deepEqual(pkg.bin, { vtcode: 'bin/tcode' });
assert.equal(lock.name, pkg.name);
assert.equal(lock.version, pkg.version);
assert.equal(lock.packages[''].name, pkg.name);
assert.equal(lock.packages[''].version, pkg.version);
console.log(`${pkg.name} ${pkg.version}`);
NODE
)
read -r package_name version <<< "$metadata"
npm_clean ci --offline --ignore-scripts
npm_clean pack --json --ignore-scripts --pack-destination="$work_dir" > "$work_dir/pack.json"
tarball="$work_dir/$package_name-$version.tgz"
node - "$work_dir/pack.json" "$package_name" "$version" <<'NODE'
const assert = require('node:assert/strict');
const [report, name, version] = process.argv.slice(2);
const results = require(report);
const packs = Array.isArray(results) ? results : Object.values(results);
assert.equal(packs.length, 1);
const [pack] = packs;
assert.equal(pack.id, `${name}@${version}`);
assert.equal(pack.filename, `${name}-${version}.tgz`);
assert.deepEqual(pack.files.map(file => file.path).sort(), [
  'README.md', 'bin/tcode', 'code.sh', 'package.json', 'scripts/install-launchers.cjs',
]);
NODE

printf '[release] Testing fresh npm installs and launcher migration\n'
cd -- "$work_dir/workspace"
fixture="$work_dir/npm-fixture"
mkdir -p "$fixture/"{tools,home/.local/bin,home/bin,path-bin,custom-bin,legacy/bin,unrelated/bin}
ln -s -- "$(command -v node)" "$fixture/tools/node"
ln -s -- "$(command -v npm)" "$fixture/tools/npm"
ln -s -- /bin/sh "$fixture/tools/sh"
script_allowance=()
if [[ $(npm_clean config get allow-scripts) != undefined ]]; then
  script_allowance=("--allow-scripts=file:$tarball")
fi
npm_fixture() {
  PATH="$fixture/tools:$fixture/path-bin" \
  HOME="$fixture/home" TCODE_BIN_DIR="$fixture/custom-bin" npm_clean \
    --offline --global --ignore-scripts=false "${script_allowance[@]}" "$@"
}

npm_fixture install --prefix="$work_dir/prefix" "$tarball"
[[ $("$work_dir/prefix/bin/vtcode" --version) == "tcode $version" ]]
[[ $("$work_dir/prefix/bin/tcode" --version) == "tcode $version" ]]

legacy_launchers=("$fixture/legacy/bin/tcode" "$fixture/home/.local/bin/tcode" "$fixture/path-bin/tcode" "$fixture/custom-bin/tcode")
for launcher in "${legacy_launchers[@]}"; do
  cat > "$launcher" <<'LEGACY'
#!/usr/bin/env bash
# Managed by Terminal IDE (tcode)
printf 'legacy %s\n' "$*"
LEGACY
  chmod +x "$launcher"
done
printf '%s\n' '#!/bin/sh' 'printf "unrelated\n"' > "$fixture/home/bin/tcode"
chmod +x "$fixture/home/bin/tcode"
npm_fixture install --prefix="$fixture/legacy" "$tarball"
for launcher in "${legacy_launchers[@]}"; do
  [[ $("$launcher" --version) == "tcode $version" ]] || fail "Could not migrate $launcher."
done
[[ $("$fixture/home/bin/tcode") == unrelated ]]
npm_fixture uninstall --prefix="$fixture/legacy" "$package_name"
for launcher in "${legacy_launchers[@]}"; do
  [[ $("$launcher" 'fallback arg') == 'legacy fallback arg' ]] || fail "Could not restore $launcher."
done

ln -s -- "$fixture/home/bin/tcode" "$fixture/unrelated/bin/tcode"
npm_fixture install --prefix="$fixture/unrelated" "$tarball"
[[ $(readlink -- "$fixture/unrelated/bin/tcode") == "$fixture/home/bin/tcode" ]]
[[ $("$fixture/unrelated/bin/tcode") == unrelated ]]
[[ $("$fixture/unrelated/bin/vtcode" --version) == "tcode $version" ]]

cp -a -- "$work_dir/package" "$fixture/previous"
(
  cd -- "$fixture/previous"
  node -e 'const fs=require("node:fs"); const p=require("./package.json"); p.version="0.0.0"; p.bin={tcode:"bin/tcode"}; delete p.scripts; fs.writeFileSync("package.json", JSON.stringify(p));'
  npm_clean pack --ignore-scripts --pack-destination="$fixture" --quiet
)
npm_fixture install --prefix="$fixture/upgrade" "$fixture/$package_name-0.0.0.tgz"
npm_fixture install --prefix="$fixture/upgrade" "$tarball"
[[ $("$fixture/upgrade/bin/vtcode" --version) == "tcode $version" ]]
[[ $("$fixture/upgrade/bin/tcode" --version) == "tcode $version" ]]

printf '[release] Testing the installed application\n'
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

  legacy_root="$XDG_DATA_HOME/openwork-ide/$version"
  mkdir -p "$legacy_root"
  printf '%s\n' "$version" > "$legacy_root/.openwork-source-version"
  printf '%s\n' 'exit 90' > "$legacy_root/run.sh"
  tcode --doctor

  bundles=("$XDG_DATA_HOME/openwork-ide/bundles/$version-"*)
  [[ ${#bundles[@]} == 1 ]] || fail 'Expected one bundle for this release.'
  current="${bundles[0]}/current"
  original_source=$(readlink -f -- "$current")
  cmp "$source_dir/src/app.js" "$original_source/src/app.js"
  tcode --doctor
  [[ $(readlink -f -- "$current") == "$original_source" ]] || fail 'Verified application source was not reused.'
  printf '%s\n' 'throw Error("stale renderer")' > "$original_source/src/app.js"

  tcode --setup-only
  repaired_source=$(readlink -f -- "$current")
  [[ "$original_source" != "$repaired_source" ]] || fail 'Modified application source was reused.'
  cmp "$source_dir/src/app.js" "$repaired_source/src/app.js"
  [[ ! -e "$TCODE_BIN_DIR" ]] || fail 'The npm launcher tried to register a standalone command.'
  python3 "$repo_dir/scripts/check-terminal-background.py" "$(command -v vtcode)"
  tcode --test
  tcode --smoke
  tcode --benchmark-memory
  [[ $(readlink -f -- "$current") == "$repaired_source" ]] || fail 'The installed application changed its source cache.'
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
