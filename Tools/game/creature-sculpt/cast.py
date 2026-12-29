"""Write game-ready glTF props from the original CC0 studies.
Blender 4.5.9 --background --factory-startup --disable-autoexec --python cast.py -- <bundle.blend> [remnants|contact|reflections]
"""
import sys
from pathlib import Path
sys.dont_write_bytecode=True
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here))
from anatomy import topology
from clay import Glb
from hand import wrist
from portrait import head,marble
from remains import carapace,throat
from tailor import shroud,sleeve,forearm
from underseal import aperture,rack,feeler,corners


def residents(data):
    cast=Glb()
    cast.insert("Wrist",wrist(data))
    cast.insert("Votive",head(data,"votive"))
    cast.insert("Marble",marble())
    cast.insert("Carapace",carapace(data))
    cast.insert("Throat",throat(data))
    cast.insert("Gasp",head(data,"gasp"))
    cast.insert("Shroud",shroud())
    cast.insert("Sleeve",sleeve())
    cast.insert("Forearm",forearm())
    cast.insert("Seam",aperture())
    cast.insert("Bite",rack(data))
    cast.insert("Feeler",feeler())
    cast.insert("Corners",corners())
    return cast


def junction(data):
    from splints import visitor
    from pressure import grinder,papilla,damper
    cast=Glb()
    for mode,role in (("hooks","Strap"),("veil","Bride"),("ward","Patient"),("claim","Bearer")):
        skull,cover=visitor(data,mode)
        cast.insert(role,skull)
        cast.insert(role+"Shell",cover)
    cast.insert("Grinder",grinder())
    cast.insert("Papilla",papilla())
    cast.insert("Damper",damper())
    return cast


def reflections(data):
    from operator101 import caller
    from windows import commuter,cuff
    cast=Glb()
    cast.insert("Caller",caller(data))
    for i in range(3):
        cast.insert("Window"+str(i),commuter(data,i))
    for i in range(5):
        cast.insert("Cuff"+str(i),cuff(i))
    return cast


if __name__=="__main__":
    args=sys.argv[sys.argv.index("--")+1:]
    directory=here.parents[2]/"Build/floor-protocol/assets/plus_one"
    source=topology(Path(args[0]))
    for name,sculpt in (("remnants",residents),("contact",junction),("reflections",reflections)):
        if len(args)==1 or name in args[1:]:
            sculpt(source).write(directory/(name+".glb"))
