extends Node3D
## Visual and picking surfaces for portable supply points. A searched box
## has exactly one authority: the original shared container in Storage.
const Press=preload("res://scripts/campaign/safe07_print.gd")
const Items=preload("res://scripts/storage.gd")
const Well=preload("res://scripts/campaign/custody_tray.gd")
const HINGE=Vector3(0,.320,-.219)
const CLOSED_LIMIT=.76
var clasps=preload("res://scripts/campaign/safe07_clasps.gd").new()
var lid: Node3D
var label: MeshInstance3D
var target_lid: CollisionShape3D
var amount=0.
var key=""
var wells={}
var initialized=false

func install(stock,index: int,area: Area3D):
	name="DispatchCase"
	key="supply_"+str(index)
	# Work from the datum of the authored model. Rotating the whole prop
	# group in the editor must still carry its case, plate and interaction.
	# Angle the clasps into the working aisle rather than opening a lid
	# into the adjacent rack, bench or northern wall.
	match index:
		0,2,5: rotation.y=PI*.5
		1: rotation.y=-PI*.5
		3,4,8: rotation.y=PI
	var series="power" if index in [3,4] else ("clinic" if index==5 else "registry")
	stock.piece("check_case_frame",self)
	stock.piece("check_case_"+series,self)
	clasps.install(stock,self,Vector3(.198,.259,.235))
	lid=stock.piece("check_cover_"+series,self,HINGE)
	stock.piece("check_case_stub",self,Vector3(0,.320,.206))
	stock.piece("check_case_seal",lid,Vector3(0,0,.425))
	var serial=index if index<6 else index-1
	var cell=Press.tile([0,627,1254],[0,314,627,941,1254],serial)
	label=Press.face(lid,Vector3(0,.0946,.219),Vector2(.252,.126),
		"issue",cell,Basis(Vector3.RIGHT,-PI*.5),.245)
	# Standalone authoring previews have no World. In play, extend the
	# existing interaction area only over the actual moving lid.
	if area:
		target_lid=CollisionShape3D.new()
		target_lid.name="DispatchCover"
		var shape=BoxShape3D.new()
		shape.size=Vector3(.594,.106,.44)
		target_lid.shape=shape
		area.add_child(target_lid)
		pose()

func pose():
	clasps.pose(inverse_lerp(.045,.355,amount),inverse_lerp(.408,.738,amount))
	# Cancellation before Storage accepts the search leaves both halves
	# of the numbered strip perfectly registered.
	lid.rotation.x=-1.79*smoothstep(CLOSED_LIMIT,1.,amount)
	if target_lid:
		target_lid.global_transform=lid.global_transform*Transform3D(Basis.IDENTITY,Vector3(0,.043,.219))

func sync(game,delta: float,opened: bool,items: Dictionary):
	var goal=1. if opened else 0.
	if not opened:
		for p in game.players.values():
			if p.hold_key==key: goal=maxf(goal,minf(CLOSED_LIMIT,p.hold_progress/2.))
	if goal!=amount:
		var previous=amount
		# A saved or late-join box is already open. Do not replay a
		# search, and do not leave the previous round's contents in view.
		if not initialized or (not opened and amount>CLOSED_LIMIT):
			amount=goal
		else:
			amount=move_toward(amount,goal,delta*(1.08 if amount>=CLOSED_LIMIT and opened else 3.4))
			if not opened and game.phase=="playing" and is_visible_in_tree():
				clasps.clicks(game.sound,previous,amount,.162,.53)
		pose()
	initialized=true
	if not opened or amount<=CLOSED_LIMIT:
		for item in wells.values(): item.hide()
		return
	for index in Items.ITEMS.size():
		var item=Items.ITEMS[index]
		var count=int(items.get(item,0))
		if count>0 and not wells.has(item): fill(index,item,game.world.library)
		if not wells.has(item): continue
		wells[item].visible=count>0
		if item=="battery": wells[item].amount(count)

func fill(index: int,item: String,library):
	var part=Well.new()
	part.position=Vector3((index%3-1)*.176,.2325,(floori(index/3.)-.5)*.176)
	part.scale=Vector3.ONE*.72
	add_child(part)
	if item=="battery": part.batteries(library)
	else: part.fit(item,library)
	wells[item]=part
