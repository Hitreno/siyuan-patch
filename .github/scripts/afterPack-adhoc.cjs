const {execFileSync} = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');
const upstreamAfterPack = require('./afterPack');

module.exports = async function afterPack(context) {
  await upstreamAfterPack(context);
  const app = path.join(context.appOutDir, context.packager.appInfo.productFilename + '.app');
  const sign = target => execFileSync('codesign', ['--force', '--sign', '-', '--timestamp=none', target], {stdio: 'inherit'});
  function visit(target) {
    const stat = fs.lstatSync(target);
    if (stat.isSymbolicLink()) return;
    if (stat.isDirectory()) {
      for (const name of fs.readdirSync(target)) visit(path.join(target, name));
      if (/\.(app|appex|xpc|framework)$/.test(target)) sign(target);
    } else if (stat.isFile() && stat.size >= 4) {
      // Electron, the kernel, Quick Look, and native dependencies may all contain Mach-O code.
      const kind = execFileSync('file', ['-b', target], {encoding: 'utf8'});
      if (kind.startsWith('Mach-O')) sign(target);
    }
  }
  visit(app);
  execFileSync('codesign', ['--verify', '--deep', '--strict', '--verbose=2', app], {stdio: 'inherit'});
};
