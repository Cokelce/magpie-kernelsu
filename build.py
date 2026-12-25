import hashlib, json, os, re, subprocess, sys, time, urllib.error, urllib.request, zipfile
from pathlib import Path

repo = 'Cokelce/magpie-kernelsu'

class UpstreamNotReady(Exception):
    pass
asset = 'magpie-cli-android-arm64'
base = 'f48cb5810953f8f1ffac3b4e0c54eeaa665d3114917dc7a48ac278b2f354ae4c'
def run(*cmd):
    return subprocess.check_output(cmd)
def fetch(url):
    return run('curl','--proto','=https','-fsSL','--retry','2','--max-time','300',url)
def github_json(url, attempts=4):
    delay = 0
    for attempt in range(attempts):
        if delay: time.sleep(delay)
        try:
            req = urllib.request.Request(url, headers={'Accept':'application/vnd.github+json','User-Agent':'magpie-kernelsu-builder'})
            with urllib.request.urlopen(req, timeout=30) as r:
                if r.status == 200:
                    return json.load(r)
        except urllib.error.HTTPError as e:
            if e.code not in (403, 404, 429, 500, 502, 503, 504):
                raise
            retry = e.headers.get('Retry-After')
            delay = min(int(retry) if retry and retry.isdigit() else (30 if attempt == 0 else 60 * (attempt + 1)), 300)
        except (urllib.error.URLError, TimeoutError):
            delay = min(30 * (attempt + 1), 300)
    raise UpstreamNotReady(url)
def sha(b): return hashlib.sha256(b).hexdigest()
def ver(v):
    if not re.fullmatch(r'[0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6}',v): raise ValueError(v)
    return tuple(map(int,v.split('.')))
def check(ok):
    if not ok: raise ValueError('Release verification failed')

publish = sys.argv[1:] == ['--publish']
info = json.loads(fetch('https://usemagpie.ai/api/latest?channel=every'))
v = info['version']
check(ver(v) >= ver('0.1.6738'))
prefix = 'v1.1.2-core.'
tag = prefix + v
if publish:
    check(os.environ.get('GITHUB_REPOSITORY') == repo)
    releases = json.loads(run('gh','api',f'repos/{repo}/releases?per_page=100'))
    for r in releases:
        if not r['draft'] and r['tag_name'].startswith(prefix) and ver(r['tag_name'][len(prefix):]) >= ver(v):
            print('Already published',r['tag_name']); sys.exit(0)
try:
    meta = github_json(f'https://api.github.com/repos/yetone/magpie-releases/releases/tags/v{v}')
except UpstreamNotReady:
    print(f'Upstream release v{v} is not ready yet; skip this run and retry next schedule')
    sys.exit(0)
check(meta['tag_name']=='v'+v and not meta['draft'])
a, = [a for a in meta['assets'] if a['name']==asset]
d = info['assets'][asset]['sha256']
check(re.fullmatch('[0-9a-f]{64}',d) and a['digest']=='sha256:'+d)
url = f'https://github.com/yetone/magpie-releases/releases/download/v{v}/{asset}'
check(a['browser_download_url']==url)
license_data = fetch(f'https://raw.githubusercontent.com/yetone/magpie/v{v}/LICENSE')
check(license_data==Path('LICENSE.magpie').read_bytes())
core = Path(sys.argv[1]).read_bytes() if not publish and len(sys.argv)==2 else fetch(url)
check(len(core)==a['size'] and sha(core)==d and core[:6]==b'\x7fELF\x02\x01' and core[18:20]==b'\xb7\0')
major,minor,patch = ver(v)
check(major<18 and minor<100 and patch<1000000)
code = 300000000 + major*100000000 + minor*1000000 + patch
files = {'magpie':core}
for name in ['module.prop','action.sh','customize.sh','logrotate.sh','service.sh','README.md','LICENSE.magpie','log.conf']:
    b=Path(name).read_bytes()
    if name in ('service.sh','customize.sh'):
        check(b.count(base.encode())==1); b=b.replace(base.encode(),d.encode())
    if name=='service.sh':
        check(b.count(b'export MP_VERSION=0.1.6738')==1)
        b=b.replace(b'export MP_VERSION=0.1.6738',b'export MP_VERSION='+v.encode())
    if name.endswith('.sh'): subprocess.run(['sh','-n'],input=b,check=True)
    if name=='module.prop':
        b=re.sub(rb'(?m)^versionCode=.*$',f'versionCode={code}'.encode(),b)
        b=re.sub(rb'(?m)^version=.*$',('version='+tag).encode(),b)
    files[name]=b
out='Magpie-KSU-'+tag+'.zip'
with zipfile.ZipFile(out,'w',zipfile.ZIP_DEFLATED,compresslevel=1) as z:
    for name,b in files.items():
        i=zipfile.ZipInfo(name); i.create_system=3
        i.external_attr=(0o100755 if name.endswith('.sh') or name=='magpie' else 0o100644)<<16
        z.writestr(i,b,compress_type=zipfile.ZIP_DEFLATED,compresslevel=1)
with zipfile.ZipFile(out) as z: check(z.testzip() is None and all(z.read(n)==b for n,b in files.items()))
digest=sha(Path(out).read_bytes()); print(out,digest)
if publish:
    run('gh','release','create',tag,out,'-R',repo,'--target',os.environ['GITHUB_SHA'],'--title',f'Magpie KernelSU v1.1.2 · Core {v}',
        '--notes',f'模块脚本版本：v1.1.2\n内置 Magpie 核心：{v}\n\n尝鲜通道 every 自动打包，未逐版实机验证。请下载模块 ZIP。\n\nSHA-256: `{digest}`')
