extends RefCounted
## A record stays valid without optional game data. Only installed models
## may enter a sale or spawn. Model keys have no "_" (reserved for serials).
const ROOT="res://assets/rides/"
const LOCAL=ROOT+"coachwork/"
const DUTY=["frackcruiser91baero","frackenforcer","frackwarden"]
# Hull: width without mirrors, centre Z. Axles: half track, tyre radius,
# front and rear Z. Drive: sport limit (m/s), launch acceleration, lateral
# grip (m/s²), voice. Cells: gameplay litres, district range in metres.
# Rows: outer hip X, Y, Z, places including centre.
const MODELS={
	"elva":{"name":"McLaren Elva","line":"无顶双座","size":Vector3(2.24,1.09,4.6),"hull":Vector2(1.99,0),
		"axles":Vector4(.845,.337,-1.218,1.545),"drive":Vector4(41,8.95,13.4,1.12),"cell":Vector2(72,2440),"rows":[Vector4(.305,.392,.075,2)]},
	"bwc360":{"name":"BWC 360","line":"运动轿车","size":Vector3(2.07,1.41,4.78),"hull":Vector2(1.81,.188),
		"axles":Vector4(.7405,.318,-1.38,1.38),"drive":Vector4(32,6.15,10.9,1.01),"cell":Vector2(54,3040),"rows":[Vector4(.4,.5,.135,2),Vector4(.247,.49,.96,2)]},
	"bwcdiligence":{"name":"BWC Diligence","line":"经典轿车","size":Vector3(1.83,1.43,4.59),"hull":Vector2(1.71,.106),
		"axles":Vector4(.733,.314,-1.318,1.318),"drive":Vector4(25,4.2,8.85,.86),"cell":Vector2(58,3280),"rows":[Vector4(.4,.5,.045,2),Vector4(.247,.49,.864,2)]},
	"bwckoerier":{"name":"BWC Koerier","line":"紧凑旅行","size":Vector3(1.81,1.39,4.33),"hull":Vector2(1.67,.109),
		"axles":Vector4(.703,.304,-1.285,1.285),"drive":Vector4(27,4.94,9.24,.98),"cell":Vector2(44,3580),"rows":[Vector4(.385,.477,.15,2),Vector4(.25,.465,.934,2)]},
	"bwcklomp":{"name":"BWC Klomp","line":"猎装双座","size":Vector3(1.76,1.3,4.09),"hull":Vector2(1.71,.015),
		"axles":Vector4(.7355,.317,-1.223,1.223),"drive":Vector4(35,7.24,11.85,1.045),"cell":Vector2(49,2770),"rows":[Vector4(.37,.398,.365,2)]},
	"bwchoogland":{"name":"BWC Hoogland","line":"四驱越野","size":Vector3(1.94,1.72,4.67),"hull":Vector2(1.88,.087),
		"axles":Vector4(.7865,.369,-1.41,1.41),"drive":Vector4(29,5.24,9.41,.884),"cell":Vector2(68,2810),"rows":[Vector4(.43,.705,.194,2),Vector4(.27,.691,1.001,2)]},
	"bwccommissaris":{"name":"BWC Commissaris","line":"行政长轴","size":Vector3(1.95,1.49,5.09),"hull":Vector2(1.91,.14),
		"axles":Vector4(.804,.351,-1.495,1.495),"drive":Vector4(31,5.91,10.27,.88),"cell":Vector2(64,3080),"rows":[Vector4(.42,.513,.137,2),Vector4(.27,.5,1.071,2)]},
	"frackcruiser91baero":{"name":"Frack Cruiser 91-B Aero","line":"经典巡逻","size":Vector3(2.15,1.69,5.41),"hull":Vector2(2.03,-.043),
		"axles":Vector4(.94,.34,-1.63,1.53),"drive":Vector4(28,4.9,8.94,.81),"cell":Vector2(74,2940),"rows":[Vector4(.43,.633,.063,2),Vector4(.48,.622,.879,3)]},
	"frackenforcer":{"name":"Frack Enforcer","line":"巡逻轿车","size":Vector3(2.15,1.65,5.52),"hull":Vector2(1.96,.214),
		"axles":Vector4(.8,.338,-1.4565,1.4565),"drive":Vector4(32,6.13,10.2,.88),"cell":Vector2(70,3010),"rows":[Vector4(.4,.625,.051,2),Vector4(.435,.604,1.012,3)]},
	"frackhearth":{"name":"Frack Hearth","line":"三排家用","size":Vector3(2.18,1.75,5.06),"hull":Vector2(1.955,.04),
		"axles":Vector4(.82,.345,-1.51,1.51),"drive":Vector4(25,4.52,8.86,.965),"cell":Vector2(64,3430),"rows":[Vector4(.42,.782,-.166,2),Vector4(.52,.756,.826,3),Vector4(.375,.748,1.798,2)]},
	"frackhomestead":{"name":"Frack Homestead","line":"全尺寸越野","size":Vector3(2.28,1.92,5.07),"hull":Vector2(1.995,.128),
		"axles":Vector4(.84,.389,-1.475,1.475),"drive":Vector4(28,5.11,9.14,.82),"cell":Vector2(78,2690),"rows":[Vector4(.4,.794,-.078,2),Vector4(.443,.737,.99,3)]},
	"frackstampede":{"name":"Frack Stampede","line":"长头肌肉","size":Vector3(1.97,1.32,4.65),"hull":Vector2(1.84,0),
		"axles":Vector4(.78,.33,-1.28,1.28),"drive":Vector4(34,7.44,10.26,.84),"cell":Vector2(62,2320),"rows":[Vector4(.4,.511,.16,2),Vector4(.34,.51,.822,2)]},
	"frackwarden":{"name":"Frack Warden","line":"巡逻越野","size":Vector3(2.28,2.52,5.21),"hull":Vector2(1.995,.055),
		"axles":Vector4(.84,.389,-1.475,1.475),"drive":Vector4(30,5.66,9.43,.815),"cell":Vector2(76,2820),"rows":[Vector4(.4,.794,-.078,2),Vector4(.443,.737,.99,3)]},
	"spagattialfresco":{"name":"Spagatti Alfresco","line":"敞篷四座","size":Vector3(1.98,1.24,4.68),"hull":Vector2(1.82,.048),
		"axles":Vector4(.785,.34,-1.33,1.33),"drive":Vector4(36,7.38,11.7,1.08),"cell":Vector2(58,2650),"rows":[Vector4(.4,.428,.146,2),Vector4(.26,.462,.901,2)]},
	"spagattishu":{"name":"Spagatti Shū","line":"低重心 GT","size":Vector3(2.15,1.14,4.82),"hull":Vector2(2.04,.009),
		"axles":Vector4(.94,.34,-1.45,1.35),"drive":Vector4(39,8.26,12.53,1.14),"cell":Vector2(70,2490),"rows":[Vector4(.415,.311,.188,2)]},
	"spagattivongola":{"name":"Spagatti Vongola","line":"经典中置","size":Vector3(1.9,1.16,4.3),"hull":Vector2(1.775,-.033),
		"axles":Vector4(.735,.325,-1.23,1.23),"drive":Vector4(33,6.89,10.92,1.15),"cell":Vector2(52,2280),"rows":[Vector4(.41,.408,.224,2)]}
}

# Driver fit in Hull coordinates. Glass centre Y/Z and clear width/height
# in mm; glass rake / resting sightline drop (rad), column extension and
# grip radius (mm). Keep the physical wheel and both sets of hands in sync.
const COCKPITS={
	"elva":[Vector4(784,-616,266,85),Vector4(.20,.142,20,170)],
	"bwc360":[Vector4(923,-414,364,101),Vector4(.24,.116,55,185)],
	"bwcdiligence":[Vector4(932,-573,364,117),Vector4(.24,.099,0,185)],
	"bwckoerier":[Vector4(908,-386,364,101),Vector4(.24,.127,24,183)],
	"bwcklomp":[Vector4(852,-77,316,94),Vector4(.14,.098,119,177)],
	"bwchoogland":[Vector4(1128,-339,364,101),Vector4(.23,.090,55,186)],
	"bwccommissaris":[Vector4(923,-414,346,111),Vector4(.16,.094,92,190)],
	"frackcruiser91baero":[Vector4(927,-482,309,88),Vector4(.25,.132,0,142)],
	"frackenforcer":[Vector4(937,-545,317,92),Vector4(.25,.127,0,188)],
	"frackhearth":[Vector4(1125,-714,306,89),Vector4(.28,.160,0,188)],
	"frackhomestead":[Vector4(1153,-736,304,89),Vector4(.26,.112,0,188)],
	"frackstampede":[Vector4(860,-378,364,112),Vector4(.24,.146,0,177)],
	"frackwarden":[Vector4(1153,-736,304,89),Vector4(.26,.112,0,188)],
	"spagattialfresco":[Vector4(855,-433,364,104),Vector4(.23,.133,0,177)],
	"spagattishu":[Vector4(686,-407,446,63),Vector4(.09,.066,0,178)],
	"spagattivongola":[Vector4(824,-341,364,100),Vector4(.22,.094,0,153)]
}

static func installed_mask() -> int:
	var mask=0
	var bit=1
	for model in MODELS:
		if not path_for(model).is_empty(): mask|=bit
		bit<<=1
	return mask

static func keys() -> Array:
	var out=[]
	for model in MODELS:
		if not path_for(model).is_empty(): out.append(model)
	return out

static func asset(model: String,ext: String) -> String:
	if not MODELS.has(model): return ""
	var path=(ROOT if model=="elva" else LOCAL)+model+ext
	return path if ResourceLoader.exists(path) else ""

static func path_for(model: String) -> String:
	return asset(model,".scn")

static func icon_for(model: String) -> String:
	return asset(model,".res")

static func saleable(model: String) -> bool:
	return model not in DUTY and not path_for(model).is_empty()

static func name_for(model: String) -> String:
	return MODELS[model].name if MODELS.has(model) else ""

static func size_for(model: String) -> Vector3:
	return MODELS[model].size

static func seat_count(model: String) -> int:
	var total=0
	for row in MODELS[model].rows: total+=int(row.w)
	return total

static func row_at(model: String,seat: int) -> int:
	var index=0
	for row in MODELS[model].rows:
		if seat<int(row.w): return index
		seat-=int(row.w); index+=1
	return -1

static func hip(model: String,seat: int) -> Vector3:
	for row in MODELS[model].rows:
		if seat<int(row.w): return Vector3([-row.x,row.x,0.][seat],row.y,row.z)
		seat-=int(row.w)
	return Vector3.INF

static func place(model: String,seat: int) -> String:
	if seat==0: return "驾驶席"
	if seat==1: return "副驾驶"
	var row=row_at(model,seat)
	var x=hip(model,seat).x
	return ("第二排" if row==1 else "第三排")+("左座" if x<0. else "右座" if x>0. else "中座")

static func cap(model: String) -> Vector3:
	var spec=MODELS[model]
	if model=="elva": return Vector3(.918,.722,.832)
	return Vector3(spec.hull.x*.487,clampf(spec.size.y*.54,.68,1.02),spec.axles.w*.68)

# Keep the antenna out of the seat and camera height calculations.
static func roof(model: String) -> float:
	match model:
		"frackwarden": return 1.92
		"frackcruiser91baero": return 1.51
		"frackenforcer": return 1.48
	return size_for(model).y

static func envelope(model: String) -> Vector3:
	var spec=MODELS[model]
	return Vector3(spec.hull.x,maxf(1.4,spec.size.y),spec.size.z)
