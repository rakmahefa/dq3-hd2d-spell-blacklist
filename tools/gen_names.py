#!/usr/bin/env python3
"""Génère dq3_noms.txt (Nom affiché=ID1,ID2) à partir des tables extraites de TON jeu.
Extraction préalable (voir README) : GOP_Magic et GOP_Text_Noun_FRENCH (.uasset + .uexp)
Usage : gen_names.py dossier_extrait [sortie]"""
import sys, struct, collections
ROOT = sys.argv[1].rstrip('/') + '/Game/Content/Nicola/Data/DataTable'
OUT = sys.argv[2] if len(sys.argv) > 2 else 'dq3_noms.txt'
D = ROOT
def i32(b,o): return struct.unpack_from('<i',b,o)[0]
def fstr(b,o):
    n=i32(b,o); o+=4
    if n>=0: return b[o:o+n-1].decode('latin1') if n else '', o+n
    return b[o:o-2*n-2].decode('utf-16le'), o-2*n
def names(path):
    b=open(path,'rb').read(); o=20
    cv=i32(b,o); o+=4+cv*20+4
    _,o=fstr(b,o); o+=4
    cnt,off=i32(b,o),i32(b,o+4); out=[]; o=off
    for _ in range(cnt):
        s,o=fstr(b,o); o+=4; out.append(s)
    return out
def table(base):
    N=names(base+'.uasset'); b=open(base+'.uexp','rb').read()
    def fname(o):
        i,num=i32(b,o),i32(b,o+4)
        return N[i]+(f'_{num-1}' if num else ''), o+8
    def props(o):
        d={}
        while True:
            name,o=fname(o)
            if name=='None': return d,o
            typ,o=fname(o); size=i32(b,o); o+=8; val=None
            if typ=='StructProperty': o+=24
            elif typ=='BoolProperty': val=bool(b[o]); o+=1
            elif typ in('ByteProperty','EnumProperty','ArrayProperty','SetProperty'): o+=8
            elif typ=='MapProperty': o+=16
            g=b[o]; o+=1+16*g
            if typ=='StrProperty': val=fstr(b,o)[0]
            elif typ in('NameProperty','EnumProperty'): val=fname(o)[0]
            elif typ=='IntProperty': val=i32(b,o)
            d[name]=val; o+=size
    _,o=props(0); o+=4; n=i32(b,o); o+=4; rows={}
    for _ in range(n):
        k,o=fname(o); rows[k],o=props(o)
    return rows

magic = table(D + '/GOP_Magic')
noun = table(D + '/GOP_Text_Noun_FRENCH')
by = collections.defaultdict(list)
for k, r in magic.items():
    if r.get('SkillUser') == 'ESkillUser::ENEMY':
        continue
    n = noun.get((r.get('NameTextId') or '').replace('Txt_', 'TEXT_NOUN_FRENCH_', 1))
    if n and n.get('SinglarNoun_M') and '<' not in n['SinglarNoun_M']:
        by[n['SinglarNoun_M']].append(k)
lines = []
for name, ids in sorted(by.items()):
    keep = [i for i in ids if '_ITEM_' not in i and '_ENEMY_' not in i]
    if keep:
        lines.append(name + '=' + ','.join(keep))
open(OUT, 'w', encoding='utf-8').write('\n'.join(lines) + '\n')
print(len(lines), 'noms écrits dans', OUT)
