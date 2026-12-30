extends RefCounted
## The spring bail rides the offset pin on the lever, not the lid.
## Toggle over centre, tip the loop off its hook, then let it fall.
var levers: Array[Node3D]=[]
var bails: Array[Node3D]=[]

func install(stock,parent: Node3D,pin: Vector3):
	for side in [-1,1]:
		var lever=stock.piece("check_case_toggle",parent,Vector3(pin.x*side,pin.y,pin.z))
		var bail=stock.piece("check_case_bail",lever,Vector3(0,-.020,.012))
		levers.append(lever)
		bails.append(bail)

func pose(left: float,right: float):
	for i in 2:
		var turn=left if i==0 else right
		var lever=-1.22*smoothstep(0.,.36,turn)+.81*smoothstep(.5,1.,turn)
		levers[i].rotation.x=lever
		bails[i].rotation.x=2.562*smoothstep(.27,1.,turn)-lever

# Openings only. Returning the spring after an interrupted hold must
# not sound like a second player undoing the other catch.
func clicks(sound,previous: float,current: float,left: float,right: float):
	if previous<left and current>=left: sound.spatial("case_clasp",levers[0].global_position,-15.)
	elif previous<right and current>=right: sound.spatial("drawer_catch",levers[1].global_position,-16.)
