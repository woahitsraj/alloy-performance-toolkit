import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

support = Path.home() / 'Library/Application Support'
original = b'NOTPROTON_RETINA=1 D3DM_ENABLE_METALFX=1 CX_GRAPHICS_BACKEND=d3dmetal WINEMSYNC=1 %command%'
alloy = b'NOTPROTON_RETINA=1 CX_GRAPHICS_BACKEND=dxmt NOTPROTON_RUNNER_VARIANT=alloy-metaphor WINEMSYNC=1 %command%'
variant = b'alloy-metaphor' if (support / 'notproton/variants/alloy-metaphor.conf').exists() else b'alloy-toolkit'
alloy = alloy.replace(b'alloy-metaphor', variant)
limited = b'DXMT_CONFIG=d3d11.preferredMaxFrameRate=60 ' + alloy
presets = {
    'restore': original, 'alloy': alloy, 'off': limited,
    'smooth': b'ALLOY_FRAMEGEN_LOW_DELAY=0 ' + limited,
    'low-delay': b'ALLOY_FRAMEGEN_LOW_DELAY=1 ' + limited,
}
presets['toolkit'] = (b'NOTPROTON_ALLOY_BACKUP=1 NOTPROTON_ALLOY_CACHE=1 ALLOY_QUEUE=1 '
                      + presets['smooth'])
if len(sys.argv) != 2 or sys.argv[1] not in presets:
    sys.exit('Use metaphor.py ' + '|'.join(presets))
target = presets[sys.argv[1]]
if sys.argv[1] == 'toolkit' and not (support / 'notproton/alloy/install.plist').exists():
    sys.exit('Install the toolkit first.')
if subprocess.run(['pgrep', '-x', 'steam_osx'], stdout=subprocess.DEVNULL).returncode != 1:
    sys.exit('Quit Steam first.')
paths = [f for f in (support / 'Steam/userdata').glob('*/config/localconfig.vdf')
         if (f.parents[1] / '2679460/remotecache.vdf').exists()]
if len(paths) != 1:
    sys.exit('Expected one Metaphor account.')
path = paths[0]
data = path.read_bytes()
app = re.search(rb'^(\t+)"2679460"\s*\{(.*?)^\1\}', data, re.S | re.M)
options = re.findall(rb'"LaunchOptions"\s*"([^"]*)"', app[2]) if app else []
if len(options) != 1 or options[0] not in presets.values():
    sys.exit('Metaphor settings have changed. Use Steam Properties > Compatibility.')
updated = data[:app.start()] + app[0].replace(options[0], target, 1) + data[app.end():]
with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as f:
    f.write(updated)
    os.fchmod(f.fileno(), path.stat().st_mode & 0o777)
if path.read_bytes() != data:
    Path(f.name).unlink()
    sys.exit('Steam changed its settings. No edits made.')
os.replace(f.name, path)
print('Metaphor:', target.decode())
