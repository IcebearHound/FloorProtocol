"""Blender 4.5 LTS DCC entry point. See the field book in this directory."""
from pathlib import Path
from collections import defaultdict
import argparse
import json
import sys
sys.dont_write_bytecode=True
HERE=Path(__file__).resolve().parent
sys.path[:0]=[str(HERE),str(HERE.parent)]

import mill
from shop import stock, FOLDER, FINISH, rng, np
from drawing import SPEC, Drawing, merged, portions
from fabric import fronts, structural, window
from portals import portal, leaf, STYLES
from rises import core
from overhead import ceiling, switches
from emit import Scene
import indication,waybook,haul,overhead,stationery,commons,administration,medical,plant,proof,annex,recurrence


def dice(extra):
    dies=overhead.DIES.copy()
    dies.update(stationery.DIES)
    dies.update(commons.DIES)
    dies.update(medical.DIES)
    dies.update(plant.DIES)
    dies.update(proof.DIES)
    dies.update(annex.DIES)
    dies.update(recurrence.DIES)
    dies.update(haul.DIES)
    dies.update(indication.DIES)
    dies.update(extra)
    for style in STYLES:
        dies[style+'_fold']=lambda style=style:leaf(style,True,True)
        for slide in (False,True):
            uses=(style+'_runner' if slide else style+'_hinge')
            dies[uses]=lambda style=style,slide=slide:leaf(style,slide)
    return dies


def save(name,contacts=True):
    assert len(stock.parts)>0, name
    stock.normals()
    for k,s in stock.parts.items():
        if k not in FINISH: raise LookupError(k)
        if not len(s.tri) or not np.isfinite(s.p).all(): raise ValueError((k,len(s.tri)))
    if contacts:stock.occlude()
    mill.glb(name)


def region(dwg,u,v):
    # Held separately for culling. Never partition a pane or machine across two files.
    wing=(0 if u<24 else 1 if u<=54 else 2) if dwg.code!='P' else int(u//21)
    return wing,min(3,max(0,int(v//12)))


def form(dwg,r):
    fronts(dwg,r,dwg.skin(r))
    core(dwg,r)
    ceiling(dwg,r)
    waybook.post(dwg,r)
    if dwg.code=='B1':administration.dress(dwg,r)
    elif dwg.code=='B2':medical.dress(dwg,r)
    elif dwg.code=='B3':plant.dress(dwg,r)
    elif dwg.code=='B4':proof.dress(dwg,r)
    elif dwg.code=='P':annex.dress(dwg,r)


def stamp(dwg,options):
    rng.seed("atrium:"+dwg.code)
    jobs=defaultdict(list)
    for r in dwg.rooms:
        jobs[region(dwg,r.x,r.z)].append((form,r))
    for key,v in dwg.edges.items():
        for lo,hi in merged(v):
            for a,b in portions(lo,hi,dwg.breaks[key]):
                if b-a<.001:continue
                point=((a+b)/2,key[1]) if key[0]=='h' else (key[1],(a+b)/2)
                jobs[region(dwg,*point)].append((structural,key,a,b))
    for g in dwg.doors+dwg.windows:
        cluster=jobs[region(dwg,g.x,g.z)]
        if g.glass: cluster.append((window,g))
        else: cluster.extend([(portal,g),(switches,g)])
    for (u,v),tasks in sorted(jobs.items()):
        name='atrium_%s_%d%d'%(dwg.code.lower(),u,v)
        stock.reset(name)
        for fn,*args in tasks:fn(dwg,*args)
        if options.bake:save(name,False)
        dwg.bays.append(name)


def record(dwg,path):
    data={k:getattr(dwg,k) for k in ('code','ox','oz','y','motions','fittings','lamps','targets','solids','hulls','bays','pieces')}
    path.mkdir(parents=True,exist_ok=True)
    (path/('atrium-'+dwg.code+'.json')).write_text(json.dumps(data,ensure_ascii=False),encoding='utf8')


def main(opts):
    for file in FOLDER.glob('atrium_*.png'):mill.import_card(file)
    mill.import_card(FOLDER/'atrium_empty03.jpg')
    mill.finishes()
    drawings=[]
    for code in (opts.sheets or ([] if opts.loops else SPEC.keys())):
        dwg=Drawing(code)
        stamp(dwg,opts)
        drawings.append(dwg)
    if opts.loops or not opts.sheets:
        for code,fn in recurrence.LENGTHS.items():
            name='atrium_loop_'+code.lower()
            stock.reset(name)
            rng.seed(name)
            dwg=recurrence.length(code,fn)
            if opts.bake:save(name,False)
            dwg.bays.append(name)
            drawings.append(dwg)
    names={item[0] for d in drawings for item in d.pieces}
    names.update(l[0] for d in drawings for row in d.motions.values() for l in row['leaves'])
    for die,fn in dice({}).items():
        key='atrium_'+die
        if key not in names:continue
        if (FOLDER/(key+'.glb')).exists() and not opts.dies:continue
        rng.seed(key)
        stock.reset(key)
        fn()
        save(key)
    for d in drawings:
        if opts.bake:Scene(d).write(d.code in recurrence.LENGTHS)
        if opts.views:record(d,Path(opts.views))


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('sheets',nargs='*')
    parser.add_argument('--loops',action='store_true',help='Recast the continuous sections')
    parser.add_argument('--dies',action='store_true',help='Recut shared fittings')
    parser.add_argument('--views',help='Write transforms for an offline DCC preview')
    parser.add_argument('--layout',action='store_false',dest='bake',help='Positions only; preserve previous shells')
    main(parser.parse_args(sys.argv[sys.argv.index('--')+1:]))
