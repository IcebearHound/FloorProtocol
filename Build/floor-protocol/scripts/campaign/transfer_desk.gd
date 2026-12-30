extends Node3D
## A carbon copy pulls out from under the register. The numbered meal stub
## appears only after the authoritative comparison, including on reconnect.
const Press=preload("res://scripts/campaign/safe07_print.gd")
const PAGES=[Rect2i(6,7,408,665),Rect2i(424,7,406,665)]
var game
var carbon: Node3D
var photo
var lamp: MeshInstance3D
var handset: MeshInstance3D
var light: OmniLight3D

func build(g,scene: Node3D):
	game=g
	var w=game.world; var m=w.mats
	scene.get_node("office_paper_stack").hide()
	var folder=Node3D.new(); add_child(folder)
	folder.position=Vector3(-17,.844,-6.44); folder.rotation.y=.19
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
	var lamp_at=Vector3(-17.63,.84,-6.28)
	w.box(lamp_at,Vector3(.25,.04,.22),m.black,false,self)
	w.tube(lamp_at,lamp_at+Vector3(0,.58,0),.018,m.brass,self)
	w.tube(lamp_at+Vector3(0,.58,0),lamp_at+Vector3(.26,.58,0),.018,m.brass,self)
	var head=lamp_at+Vector3(.28,.53,0)
	w.box(head,Vector3(.29,.115,.195),blue,false,self)
	preload("res://scripts/campaign/clearance_relief.gd").fit(self,lamp_at+Vector3(0,.36,.021),.208)
	w.box(head-Vector3.UP*.061,Vector3(.235,.01,.14),m.warm_emit,false,self)
	light=OmniLight3D.new(); add_child(light)
	light.position=head-Vector3.UP*.14; light.light_color=Color("ffd196")
	light.omni_range=1.55; light.light_energy=.85
	# An actual call station beside the escape ladder.
	var bank=preload("res://scripts/campaign/safe07_levels.gd").place(Vector3(9,1.3,-58.64))
	w.box(bank,Vector3(.51,.73,.22),m.trim,false,self)
	w.box(bank+Vector3(0,.06,.12),Vector3(.43,.48,.04),m.black,false,self)
	for i in 6: w.box(bank+Vector3(.085,.18-i*.032,.15),Vector3(.165,.018,.01),m.trim,false,self)
	handset=w.box(bank+Vector3(-.105,.04,.19),Vector3(.079,.33,.075),m.red,false,self)
	for side in [-1,1]: w.box(Vector3(0,.157*side,.03),Vector3(.124,.09,.105),m.red,false,handset)
	lamp=w.box(bank+Vector3(.08,-.1,.16),Vector3(.095,.059,.023),m.red_emit,false,self)
	Press.face(self,bank+Vector3(0,-.265,.112),Vector2(.458,.098),"records/emergency",Rect2i(9,1126,1006,207))
	var phone=scene.get_node("office_desk_phone_with_cable")
	phone.scale=Vector3.ONE*1.42
	phone.position.y=.85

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
	handset.position.z=-58.45+.17*call
