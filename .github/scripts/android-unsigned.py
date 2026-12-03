import re
from pathlib import Path

path = Path('siyuan-android/app/build.gradle')
source = path.read_text()
# Keep the patch's application ID and channel behavior. Only detach debug signing.
anchor = 'signingConfig signingConfigs.debug'
if source.count(anchor) != 1 or not re.search(r'''keyAlias\s*[=]?\s*["']debug["']''', source):
    raise SystemExit('Android signing config changed; review before building')
path.write_text(source.replace(anchor, 'signingConfig = null'))
