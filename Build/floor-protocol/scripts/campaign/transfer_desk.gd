extends Node3D
## A carbon copy pulls out from under the register. The numbered meal stub
## appears only after the authoritative comparison, including on reconnect.
const Press=preload("res://scripts/campaign/safe07_print.gd")
const PAGES=[Rect2i(6,7,408,665),Rect2i(424,7,406,665)]
var game
var carbon: Node3D
var photo
var lamp: MeshInstance3D
var handset: Node3D

func build(g):
	game=g
	var w=game.world; var m=w.mats
	var folder=Node3D.new(); add_child(folder)
	folder.global_transform=w.layout.frames.manifest.global_transform
	var paper=w.mat("efe4c4",0,.91,.17)
	var blue=w.mat("233979",.16,.48,.22)
	var flat=Basis(Vector3.RIGHT,-PI/2)
	w.box(Vector3.ZERO,Vector3(.85,.035,.55),blue,false,folder)
	for i in 2:
		var x=.404*i-.202
		w.box(Vector3(x,.032,0),Vector3(.373,.024,.51),paper,false,folder)
		Press.face(folder,Vector3(x,.045,0),Vector2(.372,.509),"records/desk",PAGES[i],flat)
	for i in 3: w.tube(Vector3(-.045,.052,-.17+i*.17),Vector3(.045,.052,-.17+i*.17),.008,m.brass,folder)
	carbon=Node3D.new(); folder.add_child(carbon)
	w.box(Vector3(0,.059,0),Vector3(.32,.009,.39),w.mat("4a568e",0,.8,.14),false,carbon)
	Press.face(carbon,Vector3(0,.0645,0),Vector2(.319,.389),"records/desk",Rect2i(841,7,408,665),flat)
	photo=preload("res://scripts/campaign/transfer_print.gd").new()
	add_child(photo); photo.install(game,folder)
	# The latch below the steel tray belongs to the same issuing office.
	preload("res://scripts/campaign/clearance_relief.gd").fit(folder,Vector3(.567,-.399,-.095),.184)
	var phone=Node3D.new(); add_child(phone)
	phone.global_transform=w.layout.frames.fallback.global_transform
	handset=w.get_node("Floor07/Areas/B3/Details/hotline")
	lamp=w.box(Vector3(.107,-.101,.082),Vector3(.157,.034,.007),m.red_emit,false,phone)

func _exit_tree():
	if is_instance_valid(handset): handset.rotation.x=0.

func _process(delta):
	if not is_visible_in_tree(): return
	var s=game.state
	var done=s.get("campaign_manifest",false)
	var progress=1. if done else 0.
	var call=0.
	for p in game.players.values():
		if p.hold_key=="campaign_manifest": progress=maxf(progress,p.hold_progress/photo.EXPOSURE)
		if p.hold_key=="campaign_service": call=maxf(call,p.hold_progress/3.)
	carbon.position.x=.204-.52*smoothstep(0.,1.,progress)
	carbon.rotation.y=-.14*progress
	photo.inspect_print(game,done,delta)
	lamp.material_override=game.world.mats.emit if done and s.get("power_done",false) and s.get("wing_relays",{}).get("relay_pump",false) else game.world.mats.red_emit
	handset.rotation.x=.46*smoothstep(0.,.43,call)
