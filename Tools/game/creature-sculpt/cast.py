"""Write game-ready glTF props from the original CC0 studies.
Blender 4.5.9 --background --factory-startup --disable-autoexec --python cast.py -- <bundle.blend>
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


if __name__=="__main__":
    args=sys.argv[sys.argv.index("--")+1:]
    directory=here.parents[2]/"Build/floor-protocol/assets/plus_one"
    source=topology(Path(args[0]))
    residents(source).write(directory/"remnants.glb")
