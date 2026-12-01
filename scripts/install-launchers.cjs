'use strict';

const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');

const standaloneHeader = '#!/usr/bin/env bash\n# Managed by Terminal IDE (tcode)\n';
const forwardingStart = '# Begin npm launcher forwarding\n';
const forwardingEnd = '# End npm launcher forwarding\n';
const quote = value => "'" + value.replaceAll("'", "'\\''") + "'";

function ifPresent(read) {
  try {
    return read();
  } catch (error) {
    if (error.code !== 'ENOENT' && error.code !== 'ENOTDIR') throw error;
  }
}

function forwardStandalone(file, stat, launcher) {
  const original = fs.readFileSync(file, 'utf8');
  if (!original.startsWith(standaloneHeader)) return;

  let fallback = original.slice(standaloneHeader.length);
  if (fallback.startsWith(forwardingStart)) {
    const end = fallback.indexOf(forwardingEnd, forwardingStart.length);
    if (end === -1) return;
    fallback = fallback.slice(end + forwardingEnd.length);
  }

  const target = quote(launcher);
  const updated = standaloneHeader + forwardingStart +
    `if [[ -x ${target} ]]; then exec ${target} "$@"; fi\n` + forwardingEnd + fallback;
  if (updated === original) return;

  const stageDir = fs.mkdtempSync(path.join(path.dirname(file), '.tcode-'));
  const stage = path.join(stageDir, 'launcher');
  try {
    fs.writeFileSync(stage, updated, { flag: 'wx', mode: 0o600 });
    fs.chmodSync(stage, Number(stat.mode & 0o777n));
    const current = ifPresent(() => fs.lstatSync(file, { bigint: true }));
    if (current?.dev === stat.dev && current.ino === stat.ino && current.ctimeNs === stat.ctimeNs) {
      fs.renameSync(stage, file);
    }
  } finally {
    fs.rmSync(stageDir, { recursive: true, force: true });
  }
}

const prefix = process.env.npm_config_global_prefix;
if (process.env.npm_config_global !== 'true' || !prefix || !path.isAbsolute(prefix)) return;

// npm checks bin collisions before lifecycle scripts. Let npm own vtcode, then
// use its bin target for tcode and forward any older standalone launchers.
const bin = ifPresent(() => fs.realpathSync(path.join(prefix, 'bin')));
if (!bin) return;
const npmBin = path.join(bin, 'vtcode');
const npmLink = ifPresent(() => fs.lstatSync(npmBin));
if (!npmLink?.isSymbolicLink()) return;
const link = fs.readlinkSync(npmBin);
const launcher = path.resolve(bin, link);
if (ifPresent(() => fs.realpathSync(launcher)) !== fs.realpathSync(path.join(__dirname, '../bin/tcode'))) return;

const tcode = path.join(bin, 'tcode');
if (!ifPresent(() => fs.lstatSync(tcode))) {
  try {
    fs.symlinkSync(link, tcode);
  } catch (error) {
    if (error.code !== 'EEXIST') throw error;
  }
}

const uid = BigInt(process.getuid());
if (uid === 0n && process.env.SUDO_USER && process.env.SUDO_USER !== 'root') return;
const home = os.homedir();
const seen = new Set();
for (const dir of [bin, path.join(home, '.local/bin'), path.join(home, 'bin'), process.env.TCODE_BIN_DIR, ...(process.env.PATH ?? '').split(path.delimiter)]) {
  if (!dir || !path.isAbsolute(dir)) continue;
  try {
    const realDir = fs.realpathSync(dir);
    if (seen.has(realDir)) continue;
    seen.add(realDir);
    const dirStat = fs.statSync(realDir, { bigint: true });
    if (!dirStat.isDirectory() || dirStat.uid !== uid) continue;
    const file = path.join(realDir, 'tcode');
    const stat = ifPresent(() => fs.lstatSync(file, { bigint: true }));
    if (stat?.isFile() && stat.uid === uid) {
      forwardStandalone(file, stat, launcher);
    }
  } catch (error) {
    if (!['ENOENT', 'ENOTDIR', 'EACCES', 'EPERM', 'EROFS'].includes(error.code)) throw error;
  }
}
