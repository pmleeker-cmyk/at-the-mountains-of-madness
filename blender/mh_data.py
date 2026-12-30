"""Read the compact MakeHuman data in dyer_rpg_sources/ (CC0; see LICENSE.txt there)."""
import gzip,struct,json,os
import numpy as np
D=os.environ.get('MHDATA',os.path.join(os.path.dirname(os.path.abspath(__file__)),'dyer_rpg_sources')+'/')
T={'Uint32Array':'<u4','Uint8Array':'u1','Float32Array':'<f4','Uint16Array':'<u2','Int8Array':'i1','Int16Array':'<i2','Int32Array':'<i4'}
def load(f):
    b=gzip.decompress(open(os.path.join(D,f),'rb').read()); assert b[:4]==b'MHP1'
    n=struct.unpack('<I',b[4:8])[0]; h=json.loads(b[8:8+n]); o=8+n
    A={a['name']:np.frombuffer(b,T[a['type']],a['length'],o+a['offset']) for a in h['arrays']}
    return h['meta'],A
