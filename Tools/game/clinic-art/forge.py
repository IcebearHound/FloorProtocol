"""Run with Blender 4.5.9; writes only source meshes, import cards and the B01
drawing resource. No Godot instance, environment, baked game or release files.
"""
import sys
from pathlib import Path
import re

sys.dont_write_bytecode=True
ROOT=Path(__file__).resolve().parent
sys.path[:0]=[str(ROOT),str(ROOT.parent/'last_service')]
import mill
# mill prepends last_service, which also has a stairwell module. Resolve
# the clinic stair and top rail from this drawing set, not the SAFE kit.
sys.path.insert(0,str(ROOT))
from shop import FINISH, stock
from plan import OUT, drawing
from circulation import emit
from fixtures import type_sheet, MODULES, SHARED, atlas
from stairwell import switchback
MODULES['switchback']=switchback


def imports():
    sizes={'window_seat':1280,'carbon':1536,'contact':0,'roster':1024,'vinyl_wait':1152,
           'vinyl_inpatient':0,'vinyl_hall':0,'vinyl_lab':0,'vinyl_outpatient':1280,'chart':640,'enamel':0,'shift':1024,'pharmacy':1280,'lineup':1152,'after_hours':1152,
           'paint':1024,'river':0,'files':768,'sonogram':768,'booklet':512,'radiograph':768}
    for source in sorted(OUT.glob('*.png')):
        mill.import_card(source)
        key=source.stem
        card=source.with_suffix('.png.import')
        params=card.read_text('utf8')
        params=re.sub(r'process/size_limit=\d+', 'process/size_limit='+str(0 if key.startswith('signs_') else sizes.get(key,896)),params)
        card.write_text(params,encoding='utf8',newline='\n')


def mesh(key, make):
    stock.reset('B01/'+key)
    make()
    for k in stock.parts:
        if k not in FINISH:
            emit_light=k in ('Vdu','Amber','Cold','Art_radiograph','Art_sonogram')
            FINISH[k]=('',.51,.06,1. if emit_light else 0.,0.,0)
    stock.normals()
    stock.occlude()
    mill.glb(key)


def main(folder,options):
    mill.FOLDER=OUT
    type_sheet(folder/'type.json')
    imports()
    floors=drawing()
    emit(floors,OUT/'survey.tres',SHARED,atlas)
    for key in SHARED:
        if not options or 'loose' in options or key in options: mesh(key,MODULES[key])
    for floor in floors:
        if not options or 'fixed' in options or floor.name in options:
            from interior import fit
            mesh(floor.name,lambda:fit(floor))


if __name__=='__main__':
    args=sys.argv[sys.argv.index('--')+1:]
    main(Path(args[0]),set(args[1:]))
