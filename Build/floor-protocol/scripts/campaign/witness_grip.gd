extends "res://scripts/campaign/linen_grip.gd"
## The false patrol is visible through the real door camera. Local +Z faces
## the door. All offsets here are relative to the standing visitors, in metres.
const Trim=preload("res://scripts/campaign/route_objects.gd")
const Ink=preload("res://scripts/registry_skin.gd")
const RED=Color("a63827")
const BLUE=Color("183d58")
var role: int
var head_bone=-1
var neck_bone=-1
var chest_bone=-1
# Measured after the gait, before the modifier stack restores the skin. Only
# this visitor's skeleton changes; never stretch its collision or footfall.
var approach_age=-1.
var outline: Array[Vector3]=[]
var extension=0.
var fingertips={}
var paper: MeshInstance3D
var pen: MeshInstance3D
var line: Label3D
var on_porch=false
var talking=0.
var lift=0.
var clock=0.
var scribble=0.
var reaction=0.

func install(avatar,index: int):
	role=index
	bind(avatar)
	name="PorchWitness"
	for i in rig.get_bone_count():
		match actor.Motion.tag(rig.get_bone_name(i)):
			"head": head_bone=i
			"neck": neck_bone=i
			"chest": chest_bone=i
		if "index1" in rig.get_bone_name(i).to_lower():
			for side in chains:
				if rig.get_bone_parent(i)==chains[side].hand: fingertips[side]=i
	if role==0: build_notice()
	if role==1: build_register()

func ink(content: String,at: Vector2,height: float,tint: Color,tilt=0.) -> Label3D:
	var label=Label3D.new()
	label.font=Ink.BODY; label.font_size=80; label.pixel_size=height/80.
	label.text=content; label.modulate=tint; label.outline_size=0
	label.double_sided=false; label.alpha_cut=Label3D.ALPHA_CUT_OPAQUE_PREPASS
	label.position=Vector3(at.x,at.y,.014)
	label.rotation.z=tilt
	paper.add_child(label)
	return label

func build_notice():
	var size=Vector3(.205,.276,.006)
	var sheet=Trim.new()
	sheet.box(Vector3.ZERO,size,Color("ddcda6"))
	sheet.box(Vector3(0,.056,.004),Vector3(.176,.004,.001),RED)
	for i in 6:
		sheet.box(Vector3(0,.024-.011*i,.004),Vector3(.159 if i<5 else .102,.002,.001),Color("786651"))
	sheet.turn(Vector3(.041,-.077,.004),[Vector2(.032,0),Vector2(.032,.001),Vector2(.029,.001)],RED,sheet.PAINT,28,sheet.FACE)
	sheet.box(Vector3(0,-.009,.006),Vector3(.20,.002,.001),Color("c7b897"))
	paper=sheet.mount(actor,"OldCircular")
	ink("入户通告",Vector2(0,.087),.039,RED)
	ink("巡",Vector2(.041,-.076),.031,RED,-.16)

func build_register():
	var board=Trim.new()
	board.soft(Vector3.ZERO,Vector3(.306,.014,.308),.016,Color("603f27"),board.PAINT,board.FACE)
	board.box(Vector3(0,-.003,.008),Vector3(.284,.278,.004),Color("ebdfc3"))
	board.box(Vector3(0,.080,.011),Vector3(.26,.053,.002),BLUE)
	for y in [.034,-.028,-.09]:
		board.box(Vector3(.0,y,.011),Vector3(.246,.0015,.001),Color("847458"))
	board.box(Vector3(-.035,-.028,.011),Vector3(.0015,.124,.001),Color("847458"))
	board.soft(Vector3(0,.134,.012),Vector3(.105,.022,.036),.008,board.STEEL,board.METAL,board.FACE)
	board.tube([Vector3(-.04,.141,.022),Vector3(-.04,.17,.03),Vector3(.04,.17,.03),Vector3(.04,.141,.022)],.004,board.INK)
	board.turn(Vector3(.089,-.112,.011),[Vector2(.027,0),Vector2(.027,.001),Vector2(.024,.001)],RED,board.PAINT,28,board.FACE)
	paper=board.mount(actor,"WitnessRegister")
	ink("来访登记",Vector2(0,.081),.038,board.IVORY)
	ink("事由",Vector2(-.079,.004),.030,board.INK)
	line=ink("巡查",Vector2(.043,.006),.042,BLUE,.053)
	ink("人数",Vector2(-.079,-.058),.030,board.INK)
	ink("三人",Vector2(.043,-.057),.045,BLUE,-.08)
	ink("核",Vector2(.089,-.112),.023,RED,.15)
	var biro=Trim.new()
	biro.turn(Vector3.ZERO,[Vector2(.001,0),Vector2(.006,.022),Vector2(.006,.145),Vector2(.0,.145)],BLUE)
	biro.turn(Vector3.ZERO,[Vector2(.006,.108),Vector2(.0065,.108),Vector2(.0065,.126)],biro.BRASS)
	pen=biro.mount(actor,"Biro")

func settle(delta: float,state: Dictionary,asked: bool,speaking: bool,age: float=0.):
	var phase=state.phase
	approach_age=age if phase=="arriving" and int(state.get("leg",0))==0 else -1.
	on_porch=not state.has("door_hunt") and not state.get("chasing",false) and phase in ["waiting","persuading","pen_stopped","side_look"]
	if paper: paper.visible=on_porch
	if pen: pen.visible=on_porch
	if not on_porch: return
	clock+=delta
	if phase=="waiting": scribble+=delta
	talking=move_toward(talking,1. if speaking else 0.,delta*4.)
	lift=move_toward(lift,1. if asked else 0.,delta*1.88)
	reaction=move_toward(reaction,0. if phase=="waiting" else 1.,delta*2.8)

func grip_edge(side: String,at: Vector3,axis: Vector3):
	var joint=paper.to_global(at)
	solve(side,joint)
	# Keep the hand along the edge instead of letting the index poke
	# through the middle of the sheet as the forearm lifts.
	if fingertips.has(side):
		swing(chains[side].hand,fingertips[side],joint+paper.global_basis*axis)

func shift_joint(joint: int,offset: Vector3):
	var parent=world_pose(rig.get_bone_parent(joint))
	rig.set_bone_pose_position(joint,rig.get_bone_pose_position(joint)+parent.basis.inverse()*offset)

func passing():
	var t=approach_age
	var amount=smoothstep(1.24,1.91,t)*(1.-smoothstep(3.16,3.61,t))
	if amount<=0. or neck_bone<0 or head_bone<0 or chest_bone<0: return
	# At the same step the shoulders rise and both sleeves fall past the
	# knees. The three heads bend in different directions, then snap back.
	var frame=actor.global_basis.orthonormalized()
	var bend=[-.37,.11,.36][role]+.09*sin(5.*t+role)
	var up=[.81,1.16,.94][role]
	var skull=world_pose(head_bone)
	shift_joint(chest_bone,frame*Vector3(-bend*.22,.32,.06)*amount)
	shift_joint(neck_bone,frame*Vector3(bend*.38,up*.42,-.13)*amount)
	shift_joint(head_bone,frame*Vector3(bend*.85,up*.58,.26)*amount)
	orient(head_bone,Basis(frame.z,(bend*1.9+.17)*amount)*skull.basis.orthonormalized())
	var head=world_pose(head_bone).origin
	outline.append(head+Vector3.UP*.24)
	for side in chains:
		var chain=chains[side]
		var sign_x=signf(actor.to_local(world_pose(chain.arm).origin).x)
		var drag=sin(6.3*t+role)*sign_x
		var elbow=actor.global_position+frame*Vector3(.58*sign_x,1.14+.06*drag,-.26)
		var hand=actor.global_position+frame*Vector3(.38*sign_x,.16+.04*drag,.27*drag)
		var wrist=world_pose(chain.hand).origin
		shift_joint(chain.forearm,(elbow-world_pose(chain.forearm).origin)*amount)
		shift_joint(chain.hand,wrist.lerp(hand,amount)-world_pose(chain.hand).origin)
		outline.append(world_pose(chain.forearm).origin)
		outline.append(world_pose(chain.hand).origin)
	extension=clampf((head.y-skull.origin.y)/(up+.32),0.,1.)

func _process_modification_with_delta(_delta: float):
	outline.clear()
	extension=0.
	if approach_age>=0.:
		passing()
		return
	if not on_porch: return
	hand_error=0.
	var frame=actor.global_basis.orthonormalized()
	var nod=.018*sin(clock*2.6+role)+talking*(.065*sin(clock*9.)+.045)
	var aside=0.
	match role:
		0:
			var offer=lift*.75+.25*talking
			paper.position=Vector3(-.104,1.14+.224*offer+.012*sin(clock*3.),.314)
			paper.rotation=Vector3(-.16,.09,.11-.07*talking)
			solve("right",paper.to_global(Vector3(-.092,-.091,-.054)))
			if reaction>0:
				solve("left",actor.to_global(Vector3(.25,1.04+.18*reaction,.04+.34*reaction)))
		1:
			paper.position=Vector3(.0,1.16+.164*lift+.004*sin(clock*3.),.297)
			paper.rotation=Vector3(-.18-.38*(1.-lift),0.,.036)
			var tip=Vector3(-.105+.01*sin(scribble*12.),-.112+.006*cos(scribble*24.),.017+reaction*.035)
			pen.global_transform=paper.global_transform*Transform3D(Basis(Vector3.BACK,1.06)*Basis(Vector3.RIGHT,.14),tip)
			grip_edge("left",Vector3(.174,-.085,-.036),Vector3(-.015,.145,.043))
			grip_edge("right",Vector3(-.184,-.116,-.032),Vector3(.015,.145,.091))
			nod+=.22*(1.-lift)-reaction*.1
		2:
			aside=-.45*talking
			if talking>0:
				var at=world_pose(chains.right.hand).origin
				solve("right",at.lerp(actor.to_global(Vector3(-.3,1.427,.247)),talking))
	var turn=Basis(frame.y,aside)*Basis(frame.x,nod)
	orient(head_bone,turn*world_pose(head_bone).basis.orthonormalized())
