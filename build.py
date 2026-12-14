"""Build only the listed module files. Python 3.10+."""
from pathlib import Path
import subprocess, os
import hashlib, gzip, io, json, tarfile, urllib.request, zipfile

root = Path(__file__).resolve().parent
m = root / 'module'
info = json.loads((root/'update.json').read_text())
props = dict(line.split('=',1) for line in (m/'module.prop').read_text(encoding='utf-8').splitlines())
if props['version'] != info['version'] or int(props['versionCode']) != info['versionCode']:
    raise ValueError('module.prop and update.json differ')
sources = {
    'sing-box': 'SagerNet/sing-box/releases/download/v1.14.9/sing-box-1.14.9-android-arm64.tar.gz',
    'mihomo': 'MetaCubeX/mihomo/releases/download/v1.19.35/mihomo-android-arm64-v8-v1.19.35.gz',
    'hev': 'heiher/hev-socks5-tunnel/releases/download/2.21.0/hev-socks5-tunnel-android-arm64-v8a',
}
for line in (m/'checksums').read_text().splitlines():
    digest, name = line.split()
    target = m/name
    if target.exists():
        data = target.read_bytes()
    else:
        with urllib.request.urlopen('https://github.com/'+sources[name], timeout=120) as r:
            data = r.read()
        if name == 'sing-box':
            with tarfile.open(fileobj=io.BytesIO(data), mode='r:gz') as t:
                data = t.extractfile('sing-box-1.14.9-android-arm64/sing-box').read()
        elif name == 'mihomo':
            data = gzip.decompress(data)
    if hashlib.sha256(data).hexdigest() != digest:
        raise ValueError('checksum mismatch for '+name)
    if not target.exists():
        target.write_bytes(data)
subprocess.run(['go','build','-trimpath','-ldflags=-s -w','-o',str(m/'vfupdate'),str(root/'updater/main.go'),str(root/'updater/rules.go')],env=dict(os.environ,GOOS='android',GOARCH='arm64',CGO_ENABLED='0'),check=True)
files = """vfupdate module.prop checksums LICENSE LICENSE-hev LICENSE-mihomo cores.sh customize.sh follow.sh
panel.sh select.sh service.sh settings.sh uninstall.sh webroot/index.html webroot/app.js webroot/app.css""".split()
files += sorted("rules/"+p.name for p in (m/"rules").glob("*.srs"))
output = root / info['zipUrl'].split('/')[-1]
with zipfile.ZipFile(output,'w',zipfile.ZIP_DEFLATED,compresslevel=1) as z:
    for name in files + list(sources):
        z.write(m/name,name)
print(output.name,hashlib.sha256(output.read_bytes()).hexdigest())
