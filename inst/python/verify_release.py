"""Verify an exported internal review ZIP without installing the application."""
from pathlib import Path, PurePosixPath
import argparse,hashlib,json,math,re,zipfile

def sha(b):return hashlib.sha256(b).hexdigest()
def digest(x):return sha(json.dumps(x,sort_keys=True,ensure_ascii=False,allow_nan=False,separators=(',',':')).encode())
MAX_ARCHIVE_BYTES=512*1024**2
MAX_MEMBERS=1000

def read_json(raw):
    def pairs(items):
        result={}
        for key,value in items:
            if key in result:raise ValueError('Duplicate JSON object key')
            result[key]=value
        return result
    def constant(value):raise ValueError('Non-finite JSON number')
    def number(value):
        result=float(value)
        if not math.isfinite(result):raise ValueError('Non-finite JSON number')
        return result
    return json.loads(raw,object_pairs_hook=pairs,parse_constant=constant,parse_float=number)

def check(path):
    if Path(path).stat().st_size>MAX_ARCHIVE_BYTES:raise ValueError('Archive size limit')
    with zipfile.ZipFile(path) as z:
        names=z.namelist()
        if len(names)>MAX_MEMBERS:raise ValueError('Archive member limit')
        if len(names)!=len(set(names)):raise ValueError('Duplicate ZIP member')
        if any(not n or PurePosixPath(n).is_absolute() or '..' in PurePosixPath(n).parts or '\\' in n or ':' in n for n in names):
            raise ValueError('Unsafe ZIP member')
        if sum(i.file_size for i in z.infolist())>MAX_ARCHIVE_BYTES:raise ValueError('Archive size limit')
        if z.testzip():raise ValueError('ZIP CRC failure')
        manifest=read_json(z.read('manifest.json'))
        if not isinstance(manifest,dict) or not isinstance(manifest.get('files'),dict):raise ValueError('Invalid manifest')
        if type(manifest.get('revision')) is not int or manifest['revision']<1:raise ValueError('Invalid manifest revision')
        if not isinstance(manifest.get('event_head'),str) or not re.fullmatch('[a-f0-9]{64}',manifest['event_head']):raise ValueError('Invalid audit head')
        if not {'audit.jsonl','corpus.json'}<=set(manifest['files']):raise ValueError('Missing audit evidence')
        if set(z.namelist())!=set(manifest['files'])|{'manifest.json'}:raise ValueError('Manifest mismatch')
        for n,h in manifest['files'].items():
            if sha(z.read(n))!=h:raise ValueError('File mismatch: '+n)
        last='';seq=0
        for line in z.read('audit.jsonl').splitlines():
            item=read_json(line);ev=item['event'];seq+=1
            if ev['previous']!=last or type(ev['seq']) is not int or ev['seq']!=seq or digest(ev)!=item['sha256']:raise ValueError('Event chain mismatch')
            last=item['sha256']
        if not seq or last!=manifest['event_head'] or seq!=manifest['revision']:raise ValueError('Audit head mismatch')
        if digest(read_json(z.read('corpus.json')))!=ev['state_sha256']:raise ValueError('Corpus snapshot mismatch')
    return last

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('archive',type=Path)
    print('Verified audit head',check(p.parse_args().archive))
