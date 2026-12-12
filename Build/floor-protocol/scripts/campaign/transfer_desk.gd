extends Node3D
## A carbon copy pulls out from under the register. The numbered meal stub
## appears only after the authoritative comparison, including on reconnect.
var game
var carbon: Node3D
var slip: Node3D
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
	var ink=w.mat("68574c")
	w.box(Vector3.ZERO,Vector3(.85,.035,.55),m.green,false,folder)
	for side in [-1,1]:
		w.box(Vector3(.202*side,.032,0),Vector3(.373,.024,.51),paper,false,folder)
		for i in 11:
			w.box(Vector3(.202*side,.045,-.15+i*.034),Vector3(.315,.001,.002),ink,false,folder)
		w.box(Vector3(.272*side,.045,.02),Vector3(.002,.001,.37),m.red,false,folder)
	for i in 3: w.tube(Vector3(-.045,.052,-.17+i*.17),Vector3(.045,.052,-.17+i*.17),.008,m.brass,folder)
	w.box(Vector3(.208,.046,-.195),Vector3(.31,.003,.032),m.red,false,folder)
	carbon=Node3D.new(); folder.add_child(carbon)
	w.box(Vector3(0,.059,0),Vector3(.32,.009,.39),w.mat("536c71",0,.8,.14),false,carbon)
	for i in 9: w.box(Vector3(0,.065,-.128+i*.032),Vector3(.271,.002,.003),paper,false,carbon)
	slip=Node3D.new(); folder.add_child(slip)
	slip.position=Vector3(.28,.075,.06); slip.rotation.y=-.24
	w.box(Vector3.ZERO,Vector3(.23,.004,.14),paper,false,slip)
	w.box(Vector3(-.072,.005,0),Vector3(.06,.004,.14),m.red,false,slip)
	mark(slip,"13",Vector3(.03,.01,0),-.5*PI,.0021,Color("842925"))
	var lamp_at=Vector3(-17.63,.84,-6.28)
	w.box(lamp_at,Vector3(.25,.04,.22),m.black,false,self)
	w.tube(lamp_at,lamp_at+Vector3(0,.58,0),.018,m.brass,self)
	w.tube(lamp_at+Vector3(0,.58,0),lamp_at+Vector3(.26,.58,0),.018,m.brass,self)
	var head=lamp_at+Vector3(.28,.53,0)
	w.box(head,Vector3(.29,.115,.195),m.green,false,self)
	w.box(head-Vector3.UP*.061,Vector3(.235,.01,.14),m.warm_emit,false,self)
	light=OmniLight3D.new(); add_child(light)
	light.position=head-Vector3.UP*.14; light.light_color=Color("ffd196")
	light.omni_range=1.55; light.light_energy=.85
	# An actual call station beside the escape ladder.
	var bank=Vector3(9,1.3,-58.64)
	w.box(bank,Vector3(.51,.73,.22),m.trim,false,self)
	w.box(bank+Vector3(0,.06,.12),Vector3(.43,.48,.04),m.black,false,self)
	for i in 6: w.box(bank+Vector3(.085,.18-i*.032,.15),Vector3(.165,.018,.01),m.trim,false,self)
	handset=w.box(bank+Vector3(-.105,.04,.19),Vector3(.079,.33,.075),m.red,false,self)
	for side in [-1,1]: w.box(Vector3(0,.157*side,.03),Vector3(.124,.09,.105),m.red,false,handset)
	lamp=w.box(bank+Vector3(.08,-.1,.16),Vector3(.095,.059,.023),m.red_emit,false,self)
	mark(self,"07 / 接应",bank+Vector3(0,-.265,.12),0,.0023,Color("ffe4b0"))
	mark(self,"B–07",Vector3(21,.47,6.44),0,.0025,Color("ffe4b0"))
	var phone=scene.get_node("office_desk_phone_with_cable")
	phone.scale=Vector3.ONE*1.42
	phone.position.y=.85

func mark(parent: Node3D,word: String,at: Vector3,angle: float,scale_px: float,ink: Color):
	var tag=Label3D.new(); parent.add_child(tag)
	tag.position=at; tag.rotation.x=angle; tag.text=word; tag.font=game.world.font
	tag.pixel_size=scale_px; tag.font_size=32; tag.outline_size=0; tag.modulate=ink

func _process(_delta):
	if not is_visible_in_tree(): return
	var s=game.state
	var done=s.get("campaign_manifest",false)
	var progress=1. if done else 0.
	var call=0.
	for p in game.players.values():
		if p.hold_key=="campaign_manifest": progress=maxf(progress,p.hold_progress/3.)
		if p.hold_key=="campaign_service": call=maxf(call,p.hold_progress/3.)
	carbon.position.x=.204-.52*smoothstep(0.,1.,progress)
	carbon.rotation.y=-.14*progress
	slip.visible=done and game.campaign.public.get("evidence",{}).has("morning_stub")
	lamp.material_override=game.world.mats.emit if done and s.get("power_done",false) and s.get("wing_relays",{}).get("relay_pump",false) else game.world.mats.red_emit
	handset.position.z=-58.45+.17*call
