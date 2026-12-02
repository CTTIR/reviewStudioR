"""Verify an exported internal review ZIP without installing the application."""
from pathlib import Path, PurePosixPath
import argparse,hashlib,json,zipfile

def sha(b):return hashlib.sha256(b).hexdigest()
def digest(x):return sha(json.dumps(x,sort_keys=True,ensure_ascii=False,separators=(',',':')).encode())
def check(path):
    with zipfile.ZipFile(path) as z:
        names=z.namelist()
        if len(set(names)) != len(names):raise ValueError('Duplicate ZIP member')
        for name in names:
            p=PurePosixPath(name)
            if p.is_absolute() or '..' in p.parts or '\\' in name or ':' in name:raise ValueError('Unsafe ZIP path')
        if sum(i.file_size for i in z.infolist()) > 512*1024**2:raise ValueError('Archive size limit')
        if z.testzip():raise ValueError('ZIP CRC failure')
        manifest=json.loads(z.read('manifest.json'))
        if set(z.namelist())!=set(manifest['files'])|{'manifest.json'}:raise ValueError('Manifest mismatch')
        for n,h in manifest['files'].items():
            if sha(z.read(n))!=h:raise ValueError('File mismatch: '+n)
        last='';seq=0
        for line in z.read('audit.jsonl').splitlines():
            item=json.loads(line);ev=item['event'];seq+=1
            if ev['previous']!=last or ev['seq']!=seq or digest(ev)!=item['sha256']:raise ValueError('Event chain mismatch')
            last=item['sha256']
        if last!=manifest['event_head'] or seq!=manifest['revision']:raise ValueError('Audit head mismatch')
        if digest(json.loads(z.read('corpus.json')))!=ev['state_sha256']:raise ValueError('Corpus snapshot mismatch')
    return last

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('archive',type=Path)
    print('Verified audit head',check(p.parse_args().archive))
