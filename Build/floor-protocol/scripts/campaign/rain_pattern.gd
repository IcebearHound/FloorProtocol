extends RefCounted
## The tailor and the moving figure share these bind points. All coat vertices
## are cut in hip space, including the support bones at the two elbows.
enum { LOIN, BACK, CANE, CANE_FOLD, CANE_CUFF, BELL, BELL_FOLD, BELL_CUFF,
	LEFT_KNEE, LEFT_HEM, RIGHT_KNEE, RIGHT_HEM, TRAIN, CORD, COUNT }
const SHOULDER=Vector3(.234,.486,-.011)
const UPPER=.321
const LOWER=.353
const HANDLE=Vector3(.053,.004,.041)
const LOOP=Vector3(-.023,-.079,.044)
const KNOT=Vector3(.126,.088,.129)

static func socket(side: int) -> Vector3:
	return Vector3(side*SHOULDER.x,SHOULDER.y,SHOULDER.z)
