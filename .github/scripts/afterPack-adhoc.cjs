const {execFileSync} = require('node:child_process');
const fs = require('node:fs');
const path = require('node:path');
const upstreamAfterPack = require('./afterPack');
const {extensionName, extensionEntitlements} = require('./quicklook');

module.exports = async function afterPack(context) {
  await upstreamAfterPack(context);
  const {productFilename} = context.packager.appInfo;
  const app = path.join(context.appOutDir, `${productFilename}.app`);
  const executableName = execFileSync('/usr/libexec/PlistBuddy', [
    '-c', 'Print :CFBundleExecutable', path.join(app, 'Contents', 'Info.plist'),
  ], {encoding: 'utf8'}).trim();
  const mainExecutable = path.join(app, 'Contents', 'MacOS', executableName);
  const quickLook = path.join(app, 'Contents', 'PlugIns', extensionName);

  function sign(target) {
    const args = ['--force', '--sign', '-', '--timestamp=none'];
    if (target === quickLook) args.push('--entitlements', extensionEntitlements);
    execFileSync('codesign', [...args, target], {stdio: 'inherit'});
  }

  function visit(target) {
    // codesign treats the main executable as the enclosing app, not as a leaf.
    if (target === mainExecutable) return;
    const stat = fs.lstatSync(target);
    if (stat.isSymbolicLink()) return;
    if (stat.isDirectory()) {
      for (const name of fs.readdirSync(target)) visit(path.join(target, name));
      if (/\.(app|appex|xpc|framework)$/.test(target)) sign(target);
    } else if (stat.isFile() && stat.size >= 4) {
      // Electron, the kernel, Quick Look, and native dependencies may contain Mach-O code.
      const kind = execFileSync('file', ['-b', target], {encoding: 'utf8'});
      if (kind.startsWith('Mach-O')) sign(target);
    }
  }
  visit(app);
  execFileSync('codesign', ['--verify', '--strict', '--verbose=2', quickLook], {stdio: 'inherit'});
  execFileSync('codesign', ['--verify', '--deep', '--strict', '--verbose=2', app], {stdio: 'inherit'});
};
