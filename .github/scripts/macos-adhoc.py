import re
from pathlib import Path

app = Path('siyuan/app')
config = app / 'electron-builder-darwin-arm64.yml'
source = config.read_text()
for key in ('sign', 'identity', 'provisioningProfile', 'hardenedRuntime', 'entitlements', 'entitlementsInherit'):
    source, count = re.subn(rf'^  {key}:.*\n', '', source, flags=re.MULTILINE)
    if count > 1:
        raise SystemExit(f'Unexpected macOS config: {key}')
if source.count('mac:\n') != 1 or source.count('afterPack: "./scripts/afterPack.js"') != 1:
    raise SystemExit('macOS packaging changed; review before building')
source = source.replace('mac:\n', 'mac:\n  identity: null\n  notarize: false\n')
source = source.replace('afterPack: "./scripts/afterPack.js"', 'afterPack: "./scripts/afterPack-adhoc.cjs"')
# Models and the source-built runtime are staged before launching electron-builder.
before_pack = 'beforePack: "./scripts/beforePack.js"\n'
if source.count(before_pack) != 1:
    raise SystemExit('Upstream OCR packaging changed; review before building')
config.write_text(source.replace(before_pack, ''))
