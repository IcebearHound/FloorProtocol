extends "res://scripts/campaign/field_hardware.gd"
## Local copies, not another inventory. The station owns the numbers and
## quantities. A reconnect gets its counterfoil from the same meal record.
const Catalog=preload("res://scripts/campaign/item_catalog.gd")
const Carbon=preload("res://scripts/campaign/counterfoil_stock.gd")
const Palm=preload("res://scripts/campaign/ward_push.gd")
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Prompts=preload("res://scripts/campaign/safe07_actions.gd")
const Digits=preload("res://scripts/campaign/safe07_digits.gd")
const Print=preload("res://scripts/campaign/safe07_reception_print.gd")
const RECEIPT=Vector2(.246,.145)
const SLIP=Vector2(.179,.077)
const TONGUE=Vector3(.065,.032,0)
# 45 degrees around the existing porcelain profile (r=.135, top y=.038).
const RIM=Vector3(-.09546,.036,.09546)
const SEAL=Color("962f22")
const BLUE=Color("11387c")
const STOCK=Color("e5c890")
var copy: Node3D
var serial: Digits
var registration_number: Label3D
var portion: Digits
var ticket: Node3D
var clip: Node3D
var counts=[]
var assigned: Label3D
var pending: MeshInstance3D
var stamp: Node3D
var slip_home: Transform3D
var clipped=false
var last_task=""
var previous=0.
var contact_rig: Skeleton3D
var links=[]

func setup(code: String,serving: int=12):
	copy=mount(self,Vector3.ZERO)
	copy.name="B07Counterfoil"
	var leaves=Carbon.new()
	leaves.build(RECEIPT,BLUE)
	leaves.mount(copy,"Carbon",2,0.)
	# Leave the folded bottom corner, the bed assignment and the seal free.
	Press.face(copy,Vector3(0,.02,.00155),Vector2(.238,.098),Print.FORMS,Print.CUSTODY,Basis.IDENTITY,.4)
	for i in 3:
		var x=(i-1)*.076
		var icon=Sprite3D.new()
		icon.texture=Catalog.ui_icon(["aid","battery","parts"][i])
		icon.pixel_size=.037/float(icon.texture.get_width())
		icon.position=Vector3(x-.014,.002,.002)
		copy.add_child(icon)
		counts.append(print_on(copy,Vector3(x+.019,.002,.002),"",.026,INK))
	assigned=print_on(copy,Vector3(-.054,-.048,.002),"",.021,INK)
	pending=Press.face(copy,assigned.position,Vector2(.082,.024),"actions",Prompts.plate(Prompts.PENDING))
	stamp=mount(copy,Vector3(.05,-.047,.002))
	stamp.rotation.z=.049
	for side in [-1,1]:
		plate(stamp,Vector3(0,.016*side,0),Vector3(.117,.0016,.0009),SEAL)
		plate(stamp,Vector3(.058*side,0,0),Vector3(.0016,.033,.0009),SEAL)
	Press.face(stamp,Vector3(-.037,0,.0006),Vector2(.04,.03),Print.TOKENS,Print.CHECKED,Basis.IDENTITY,.4)
	plate(stamp,Vector3(-.016,0,0),Vector3(.0016,.032,.0009),SEAL)
	registration_number=print_on(stamp,Vector3(.021,0,.001),code,.024,SEAL)
	ticket=mount(self,Vector3.ZERO)
	ticket.name="SupperTwelve"
	plate(ticket,Vector3.ZERO,Vector3(SLIP.x,SLIP.y,.0016),STOCK)
	Print.inset(ticket,Vector3(0,0,.001),SLIP)
	plate(ticket,Vector3(-.0615,0,.0011),Vector3(.046,.067,.0001),BLUE)
	portion=Digits.put(ticket,Vector3(-.0615,0,.0016),"%02d"%serving,.026,Color("fff4d5"),.041)
	print_on(ticket,Vector3(.022,.019,.0016),"晚餐　/　07",.014,BLUE)
	var cuts=Castings.new()
	for i in 14:
		cuts.box(Vector3(-.032,.0325-.005*i,.0011),Vector3(.0009,.002,.0001),SEAL)
	cuts.attach(ticket,"Perforation")
	serial=Digits.put(ticket,Vector3(.027,-.01,.0016),code,.0202,INK,.101)
	# Folded spring clip: the rear jaw stays inside the rim, the front
	# jaw bites the ticket at TONGUE. Neither part sits over the serial.
	clip=mount(self,Vector3.ZERO)
	clip.name="RimClip"
	var clasp=preload("res://scripts/campaign/intake_strap.gd").new()
	clasp.clip()
	clasp.attach(clip,"Spring")
	for piece in [copy,ticket,clip]:
		piece.hide()
		for node in piece.find_children("*","GeometryInstance3D",true,false):
			node.layers=2
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func reprint(code: String,serving: int):
	registration_number.text=code
	serial.text=code
	portion.text="%02d"%serving

func hide_all():
	copy.hide()
	ticket.hide()
	clip.hide()
	clipped=false

func on_rim(dish: Node3D):
	var anchor=dish.to_global(RIM)
	clip.global_transform=Transform3D(dish.global_basis*Basis(Vector3.UP,-PI*.25),anchor)
	var basis=dish.global_basis*Basis.from_euler(Vector3(-.47,-.21,.04))
	ticket.global_transform=Transform3D(basis,anchor-basis*TONGUE)
	slip_home=ticket.global_transform
	ticket.show()
	clip.show()
	clipped=true

func lay(place: Node3D,t: float):
	var flat=place.global_transform*Transform3D(Basis(Vector3.UP,.11)*Basis(Vector3.RIGHT,-PI*.5),Vector3(-.226,.006,.105))
	var k=smoothstep(.0,.18,t)
	ticket.global_transform=flat
	if k<1. and slip_home.origin.distance_to(place.global_position)<2.:
		ticket.global_transform=slip_home.interpolate_with(flat,k).translated(Vector3.UP*(.059*sin(k*PI)))
	ticket.show()

# Seat the underside on actual finger pads. The pose is read-only: a
# ticket cannot turn the player or pull the hand off the original rig.
func hold(arm,piece: Node3D,size: Vector2,offset: Vector2):
	var solver=arm.view_solver
	var basis=arm.palm_pose.basis*Basis(Vector3.RIGHT,-.63)
	var wrist=solver.world_pose(solver.chains.right.hand).origin
	var center=basis.inverse()*(arm.palm_pose.origin-wrist)+Vector3(offset.x,offset.y,0)
	var height=-INF
	for v in solver.palm_points("right",basis):
		if absf(v.x-center.x)<=size.x*.5 and absf(v.y-center.y)<=size.y*.5:
			height=maxf(height,v.z)
	if not is_finite(height): return
	center.z=height+.0014
	piece.global_transform=Transform3D(basis,wrist+basis*center)
	piece.show()

# Only the right edge crosses the palm. Interpolate the actual skin
# edges there: the broad triangles of a mitten can pass through the
# paper even when all their in-bounds vertices are behind it.
func present_copy(arm,offer: float,kick: float):
	var solver=arm.view_solver
	if contact_rig!=solver.rig:
		contact_rig=solver.rig
		links=Palm.edges(solver.palms.right)
	var basis=arm.palm_pose.basis*Basis(Vector3.RIGHT,-.57+.132*offer+.114*kick)
	basis=basis*Basis(Vector3.UP,-.238-.12*offer)*Basis(Vector3.BACK,-.218-.05*offer-.042*kick)
	var points=solver.palm_points("right",basis)
	# Leave the heel of the hand exposed. Only the last three centimetres
	# of these fingers carry paper, not a fixed offset from the wrist.
	var edge=solver.contact_bounds(points).position.x+.031
	var height=-INF; var bottom=INF; var top=-INF
	for v in points:
		if v.x>edge: continue
		height=maxf(height,v.z); bottom=minf(bottom,v.y); top=maxf(top,v.y)
	for pair in links:
		var a=points[pair.x]; var b=points[pair.y]
		if (a.x<=edge)==(b.x<=edge): continue
		var v=a.lerp(b,(edge-a.x)/(b.x-a.x))
		height=maxf(height,v.z); bottom=minf(bottom,v.y); top=maxf(top,v.y)
	var wrist=solver.world_pose(solver.chains.right.hand).origin
	var center=Vector3(edge-RECEIPT.x*.5,clampf(.076,top-.066,bottom+.066),height+Carbon.HALF+Carbon.CARBON+.0001)
	copy.global_transform=Transform3D(basis,wrist+basis*center)
	copy.show()

func registration(c,arm,row: Dictionary,offer:=0.,since:=-1.):
	for i in 3:
		var amount=str(int(c.public.custody.get(["aid","battery","parts"][i],0)))
		counts[i].text=amount
		counts[i].pixel_size=minf(.026,.055/amount.length())/56.
	var done=row.get("register",false)
	stamp.visible=done
	assigned.visible=done; pending.visible=not done
	assigned.text="%02d  床"%(int(row.bed)+1) if done else "待 核"
	# The signed return is already cued by the host. Let the free corner
	# spring back once at that click, without re-timing the receipt or arm.
	var kick=sin(since*31.)*exp(-since*10.) if done and since>=0. else 0.
	present_copy(arm,offer,kick)

func compare(arm):
	hold(arm,ticket,SLIP,Vector2(-.048,.018))

func cues(c,p,action: String,t: float,row: Dictionary):
	if action!=last_task:
		if last_task=="register" and row.get("register",false):
			c.game.sound.spatial("switch",p.camera.global_position,-14)
		if last_task=="medical" and row.get("medical",false):
			c.game.sound.spatial("scanner",p.camera.global_position,-21)
		previous=0.
		last_task=action
	if action=="register" and previous<.23 and t>=.23:
		c.game.sound.spatial("cloth",p.camera.global_position,-19)
	if action=="medical" and previous<.5 and t>=.5:
		c.game.sound.spatial("bandage" if not c.safe07.CounterService.record_for(c.public,c.safe07.patient_token(p.peer_id)).is_empty() else "switch",p.camera.global_position,-20)
	previous=t
