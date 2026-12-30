extends "res://scripts/campaign/casting_surface.gd"
## Local Z=0 is the plaster. The rear tray sits inside the 180 mm wall;
## the gasket, metal lip and glass stand proud by only 45 mm in total.
const PORCELAIN=Color("c4d0d8")
const EDGE=Color("778797")
const GRAPHITE=Color("202b39")
const BLACK=Color("080f19")
const BOND=.045
const FULL=Vector2(.666,.616)
const STRIP=Vector2(.884,.191)
const CENTER=Vector3(0,.047,BOND)

static func center(key: String) -> Vector3:
	match key:
		"medical_station": return Vector3(0,.432,BOND)
		"relay_pump": return Vector3(0,.565,BOND)
	return CENTER

func frame(reader: bool):
	casting(Vector3(0,0,-.043),Vector3(.78,.94,.104),.052,RUBBER)
	casting(Vector3(0,0,.009),Vector3(.762,.922,.034),.046,METAL,EDGE)
	casting(Vector3(0,0,.021),Vector3(.75,.91,.026),.042,PAINT,PORCELAIN)
	casting(Vector3(0,CENTER.y,.033),Vector3(.703,.653,.018),.03,METAL,GRAPHITE)
	casting(Vector3(0,CENTER.y,.041),Vector3(.684,.634,.007),.02,GLAZE,BLACK)
	# Flush optical stack above the screen. Rounded recess and lens rings
	# share the chassis mesh; there is no separate emissive cube.
	if reader:
		casting(Vector3(0,.412,.034),Vector3(.185,.053,.007),.026,GLAZE,GRAPHITE)
		for ring in [[.021,.037,.039,EDGE],[.017,.039,.04,BLACK],[.01,.04,.041,Color("27618b")]]:
			rod(Vector3(0,.412,ring[1]),Vector3(0,.412,ring[2]),ring[0],ring[3],GLAZE,24)
		for x in [-.057,.057]:
			rod(Vector3(x,.412,.037),Vector3(x,.412,.039),.009,BLACK,GLAZE,16)
		rod(Vector3(.003,.417,.041),Vector3(.003,.417,.0415),.003,LIGHT,GLAZE)
	else:
		casting(Vector3(0,.413,.034),Vector3(.211,.012,.005),.006,METAL,GRAPHITE)
	for side in [-1,1]:
		for end in [-1,1]: stud(Vector3(.331*side,.413*end,.033),.73)
		for i in 7:
			casting(Vector3((.202+.017*i)*side,-.36,.0335),Vector3(.007,.064,.005),.003,PAINT,GRAPHITE)
	# Contact pad and raised lip below the data glass.
	casting(Vector3(0,-.36,.033),Vector3(.32,.123,.01),.027,METAL,EDGE)
	casting(Vector3(0,-.36,.038),Vector3(.306,.109,.011),.022,GLAZE,GRAPHITE)
	if reader:
		# Etched contactless arcs across the face of the badge reader.
		for i in 4:
			var arc=[]
			for j in 9:
				var a=(j-4)*.146
				arc.append(Vector3(-.075+(.042+.009*i)*cos(a),-.36+(.042+.009*i)*sin(a),.0435))
			tube(arc,.0021,PORCELAIN,PAINT)
		casting(Vector3(.052,-.36,.044),Vector3(.068,.047,.003),.006,PAINT,PORCELAIN)
		box(Vector3(.052,-.351,.046),Vector3(.068,.009,.0015),GRAPHITE)
	else:
		for i in 3:
			casting(Vector3((i-1)*.079,-.36,.0435),Vector3(.056,.009,.003),.004,PAINT,PORCELAIN)

func strip(key: String):
	# A compact strip leaves both moving packs and the switch throw clear.
	if key=="relay_pump":
		casting(Vector3(0,.104,-.038),Vector3(1.095,1.164,.092),.039,RUBBER)
		casting(Vector3(0,.104,.006),Vector3(1.073,1.143,.012),.031,METAL,EDGE)
	else:
		# A common flush surround holds the dispensers and their display.
		casting(Vector3(0,0,-.053),Vector3(1.04,1.24,.13),.044,METAL,EDGE)
		casting(Vector3(0,0,-.008),Vector3(.992,1.19,.068),.036,PAINT,PORCELAIN)
		for x in [-.447,.447]:
			for y in [-.567,.567]: stud(Vector3(x,y,.025),.81)
	var at=center(key)
	casting(Vector3(0,at.y,.024),Vector3(.937,.238,.034),.023,METAL,GRAPHITE)
	casting(Vector3(0,at.y,.04),Vector3(.902,.209,.009),.016,GLAZE,BLACK)
