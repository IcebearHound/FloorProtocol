extends RefCounted
## Trim boxes in the unmodified sheets. The live room and its camera
## negative print the same physical slips, not two versions of the story.
const Press=preload("res://scripts/campaign/safe07_print.gd")
const PLATES="reception/plates"
const TOKENS="reception/tokens"
const FORMS="reception/forms"
const STOCK="reception/stock"
const WEST=Rect2i(6,7,756,197)
const EAST=Rect2i(774,7,756,197)
const QUIET=Rect2i(33,232,700,151)
const LATCH=Rect2i(805,240,709,139)
const DELIVERY=Rect2i(37,440,691,128)
const READER=Rect2i(800,443,717,125)
const CALL=Rect2i(6,608,756,178)
const CHANNEL=Rect2i(774,608,756,178)
const AWAY=[Rect2i(6,798,756,216),Rect2i(774,798,756,216)]

const BADGE=Rect2i(77,1016,164,177)
const NUMBER=Rect2i(84,1060,150,133)
const BEDS=Rect2i(6,517,304,225)
const MEAL=Rect2i(322,517,301,225)
const TAP=Rect2i(691,550,180,164)
const REPLY=Rect2i(1019,550,164,164)
const SCRUB=Rect2i(337,1019,272,139)
const DINING=Rect2i(641,1025,285,142)
const CHECKED=Rect2i(957,1006,281,209)

const ROUTINE=Rect2i(6,7,617,408)
const TRANSFER=Rect2i(631,7,617,408)
const REGISTER=Rect2i(6,424,617,409)
const PUNCH=Rect2i(631,424,617,409)
const DOCKET=Rect2i(6,843,617,404)
const CUSTODY=Rect2i(645,862,589,361)

const SUPPER=Rect2i(8,8,612,313)
const BREAKFAST=Rect2i(635,8,612,313)
const TICKET=Rect2i(7,338,613,263)
const KITCHEN=Rect2i(636,338,610,262)
const SCREEN=Rect2i(8,615,612,298)
const BAND=Rect2i(635,615,612,298)
const BOOK=Rect2i(8,930,611,313)
const SPINE=Rect2i(136,1011,398,124)
const LEDGER=Rect2i(635,930,612,313)

static func bedside(index: int) -> Rect2i:
	return Rect2i(6+313*(index%4),9 if index<4 else 263,303,241)

static func keycap(index: int) -> Rect2i:
	return Rect2i(15+313*index,807,285,108)

static func display(host: Node3D,at: Vector3,size: Vector2) -> MeshInstance3D:
	return Press.face(host,at,size,STOCK,SCREEN,Basis.IDENTITY,.62)

static func pass_plate(host: Node3D):
	Press.face(host,Vector3(0,.558,-4.39),Vector2(.701,.201),STOCK,KITCHEN,Basis.IDENTITY,.39)
