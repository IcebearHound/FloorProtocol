extends RefCounted
## The name, bed and switch plates are printed originals. Select a whole
## piece of enamel by its station or berth; never add floating glyphs.
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Line=preload("res://scripts/campaign/night_junction.gd")
const PAPERS=["metro/station_names","metro/sidings","metro/rail_prints","numbers","metro/negative_pressure","metro/airlock_prints","metro/paper_seals"]
const BEDS=[0,212,421,630,839,1028,1217,1407,1586]
const NAMES=[0,192,384,576,768,960,1152,1344,1536]
const BOARDS=[0,157,314,472,633,787,941,1098,1254]
const LABELS=[0,222,444,666,887]
const SEALS=[0,627,1254]
enum Board { GAP, ARRIVAL, RAILWAY, LUGGAGE, MUNICIPAL, RECEIPT, TURNBACK, EXIT }
enum Plaque { PORTAL, SAFE, TRIAGE, REGISTER, RECEPTION, EXCLUSIVE, SEVEN, DRAIN }
enum Seal { MARRIAGE, ARRIVED, SERIAL, RELEASE }

static func bed(host: Node3D,at: Vector3,number: int):
	Press.face(host,at,Vector2(1.797,.345),"metro/negative_pressure",Press.strip(BEDS,number-1,992),Basis.IDENTITY,.33)

static func destination(host: Node3D,at: Vector3,title: String,size:=Vector2(3.32,.686)):
	for i in Line.NAMES.size():
		var match_at=Line.NAMES[i].find(title)
		if match_at<0: continue
		var index=i*2+match_at
		var face=Press.face(host,at,size,"metro/station_names",Press.strip(NAMES,index,1024),Basis.IDENTITY,.76)
		face.set_meta("legend",title)
		return
	push_error("站牌图集没有“"+title+"”")

static func siding(host: Node3D,at: Vector3,kind: String):
	var face=Press.face(host,at,Vector2(3.32,.686),"metro/sidings",Press.strip(NAMES,Line.SIDINGS.find(kind),1024),Basis.IDENTITY,.76)
	face.set_meta("legend",Line.siding(kind))

static func board(host: Node3D,at: Vector3,size: Vector2,index: Board,glow:=.29) -> MeshInstance3D:
	return Press.face(host,at,size,"metro/rail_prints",Press.strip(BOARDS,index),Basis.IDENTITY,glow)

static func label(host: Node3D,at: Vector3,size: Vector2,index: Plaque,glow:=.26) -> MeshInstance3D:
	return Press.face(host,at,size,"metro/airlock_prints",Press.tile([0,887,1774],LABELS,index),Basis.IDENTITY,glow)

static func seal(host: Node3D,at: Vector3,span: float,index: Seal,glow:=.16) -> MeshInstance3D:
	return Press.face(host,at,Vector2.ONE*span,"metro/paper_seals",Press.tile(SEALS,SEALS,index),Basis.IDENTITY,glow)
