"""Repack the supplied customized PyInstaller executable without touching
the bootloader, runtime DLLs, original MIT engine, or PYZ modules.

Usage with Python 3.13 (only to inspect the simple outer wrapper, not execute
the embedded 3.14 engine):
  python3 Reempaquetar_retorno.py old.exe new.exe
"""
from pathlib import Path
import marshal
import struct
import sys
import zlib

MAGIC=b"MEI\014\013\012\013\016"
COOKIE="!8sIIII64s"
ENTRY="!iIIIBc"

def read_archive(blob):
    m=blob.rfind(MAGIC)
    assert m>=0
    magic,length,toc,tlen,ver,dll=struct.unpack_from(COOKIE,blob,m)
    assert ver==314 and m+88==len(blob)
    start=m+88-length
    entries={}
    i=start+toc
    while i<start+toc+tlen:
        e,pos,cl,ul,c,kind=struct.unpack_from(ENTRY,blob,i)
        name=blob[i+18:i+e].split(b"\0")[0].decode()
        entries[name]=(i-start-toc,e,pos,cl,ul,c,kind)
        i+=e
    assert i==start+toc+tlen
    return start,toc,tlen,ver,dll,entries

def main(src,dest):
    old=Path(src).read_bytes()
    start,toc,tlen,ver,dll,entries=read_archive(old)
    _,_,pos,cl,ul,comp,kind=entries["main"]
    assert comp==1 and kind==b"s"
    raw=zlib.decompress(old[start+pos:start+pos+cl])
    outer=marshal.loads(raw)
    wrapper=outer.co_consts[0]
    assert isinstance(wrapper,str) and len(outer.co_consts)==2
    needle="    _atf_skin.customize(globals())\n    main()"
    assert wrapper.count(needle)==1
    layer=Path(__file__).with_name("Retorno_seguro.py").read_text(encoding="utf-8")
    setup=("    _atf_skin.VERSION = '1.3.5'\n"
           "    _atf_skin.customize(globals())\n"
           "    _atf_return = _atf_types.ModuleType('atf_safe_return')\n"
           f"    exec(compile({layer!r}, 'Retorno_seguro.py', 'exec'), _atf_return.__dict__)\n"
           "    _atf_return.install(globals())\n"
           "    main()")
    changed=wrapper.replace(needle,setup).replace("AutoTranslate Forever 1.3.2: error de arranque","AutoTranslate Forever 1.3.5: error de arranque")
    compile(changed,"main.py","exec")
    # Change just the UTF-8 string and its 32-bit marshal size in place. Do
    # not recompile the 3.14 bytecode with a different Python interpreter.
    before,after=wrapper.encode(),changed.encode()
    idx=raw.index(before)
    assert raw[idx-5]&127==ord("u") and struct.unpack_from("<I",raw,idx-4)[0]==len(before)
    newraw=raw[:idx-4]+struct.pack("<I",len(after))+after+raw[idx+len(before):]
    assert marshal.loads(newraw).co_consts[0]==changed
    newmain=zlib.compress(newraw,9)
    delta=len(newmain)-cl
    data=old[start:start+pos]+newmain+old[start+pos+cl:start+toc]
    assert len(data)==toc+delta
    table=bytearray(old[start+toc:start+toc+tlen])
    for name,(offset,e,epos,ecl,eul,ec,ekind) in entries.items():
        if name=="main":
            struct.pack_into(ENTRY,table,offset,e,epos,len(newmain),len(newraw),ec,ekind)
        elif epos>=pos+cl:
            struct.pack_into(ENTRY,table,offset,e,epos+delta,ecl,eul,ec,ekind)
    cookie=struct.pack(COOKIE,MAGIC,len(data)+tlen+88,len(data),tlen,ver,dll)
    result=old[:start]+data+bytes(table)+cookie
    ns,nt,ntl,nv,nd,ne=read_archive(result)
    assert (ns,ntl,nv,nd)==(start,tlen,ver,dll)
    assert result[:start]==old[:start] and entries.keys()==ne.keys()
    for name,(_,_,p,c,_,_,_) in entries.items():
        _,_,np,nc,_,_,_=ne[name]
        if name!="main":
            assert old[start+p:start+p+c]==result[ns+np:ns+np+nc],name
    Path(dest).write_bytes(result)
    print("Validated archive: only the startup wrapper was changed; all original engine and bootloader bytes preserved.")

if __name__=="__main__":
    main(sys.argv[1],sys.argv[2])
