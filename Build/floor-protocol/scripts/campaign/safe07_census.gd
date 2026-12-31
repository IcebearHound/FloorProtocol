extends RefCounted
## Two mechanical witnesses to the counterfoil. The ledger can lie.
## It never becomes a player, a collision body, or an interlock input.
const Air=preload("res://scripts/campaign/safe07_airlock.gd")
const Drum=preload("res://shaders/check_odometer.gdshader")
const Film=preload("res://shaders/check_afterimage.gdshader")
const HOLD=2.85
const FIRST=.31
const STRIKE=1.19
const FOLLOW=1.31
const UNWIND=1.78
# Outer door -> independent load cell. Older saves only had the east scale.
const CELLS={Air.D:"headcount",Air.A:"headcount_in"}
var outer: String
var heads=[null,null]
var reels=[null,null]
var prints=[null,null]
var last=[Vector3.ZERO,Vector3.ZERO]

func _init(key: String):
	outer=key

static func gate(book: Dictionary) -> String:
	return book.get("rollcall_gate",Air.D)

static func start_time(book: Dictionary,key: String) -> float:
	return book.get("rollcall",INF) if gate(book)==key else INF

static func weigh(game,key: String):
	var cell=CELLS[key]
	var s=game.state
	var book=s.imprints
	var n=0
	for p in game.players.values():
		if not p.captured and not p.hidden and Air.inside(p.position,key): n+=1
	var before=book.get(cell,{}).get("n",0)
	if n==0 and not book.has("emptylock") and s.elapsed>=start_time(book,key)+HOLD:
		book["emptylock"]=s.elapsed
	if n!=before:
		book[cell]={"n":n,"was":before,"change":s.elapsed}

# Seek a reel from absolute shift times. The latest of a real crossing and
# a false click determines its previous page, even after a mid-stroke save.
static func stroke(s: Dictionary,row: int,key: String=Air.D) -> Vector3:
	var book=s.get("imprints",{})
	var load_cell=book.get(CELLS[key],{})
	var n=int(load_cell.get("n",0))
	var before=int(load_cell.get("was",0))
	var change=load_cell.get("change",-INF)
	var start=start_time(book,key)
	var added=0
	var ghost=0
	var click=INF
	if s.elapsed>=start:
		if s.section_file.choice=="sign":
			click=start+(FIRST if row==0 else FOLLOW)
			ghost=1
		elif row==1 and s.section_file.choice=="withdraw":
			click=start+FIRST
			ghost=1
			if s.elapsed>=start+UNWIND:
				click=start+UNWIND
				ghost=-1
	if s.elapsed>=click:
		if ghost==1: added=1
		if click>=change:
			change=click
			before=n-ghost
	var roll=smoothstep(0.,.223,s.elapsed-change)
	return Vector3(before+added,n+added,roll)

func fit(skin: Node3D,stock,side: int):
	# Facing the exterior from the lock: the blue ledger is on the left.
	# Back and front of one leaf share one physical reading.
	var row=0 if side>0 else 1
	var wheel=ShaderMaterial.new()
	wheel.shader=Drum
	wheel.set_shader_parameter("ink",stock.store.fetch("res://assets/last_service/check_headcount.png"))
	reels[row]=wheel
	for face in [-1.,1.]:
		var unit=stock.piece("check_headbook" if row==0 else "check_headscale",skin,Vector3(0.,.964,.072*face))
		if face<0.:
			unit.rotation.y=PI
			heads[row]=unit
		unit.find_child("LS_MeterDrum",true,false).material_override=wheel
	var mark=MeshInstance3D.new()
	var pane=QuadMesh.new()
	pane.size=Vector2(.443,.77)
	mark.mesh=pane
	mark.name="Counterprint"
	mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.position=Vector3(0.,.298,-.004)
	mark.rotation.y=PI
	var wet=ShaderMaterial.new()
	wet.shader=Film
	wet.set_shader_parameter("beads",stock.BEADS)
	wet.set_shader_parameter("contact",stock.store.fetch("res://assets/last_service/check_photogram.png"))
	wet.set_shader_parameter("palm",row==1)
	wet.render_priority=3
	mark.material_override=wet
	skin.add_child(mark)
	mark.hide()
	prints[row]=mark

func present(game):
	var s=game.state
	var book=s.get("imprints",{})
	var audio=game.world.imprint
	for row in 2:
		var page=stroke(s,row,outer)
		if last[row]!=page:
			last[row]=page
			reels[row].set_shader_parameter("stroke",page)
	var ledger=heads[0].global_position
	var scale=heads[1].global_position
	var cell=book.get(CELLS[outer],{})
	audio.play(game,cell.get("change",INF)+.129,"case_clasp",ledger,-16.)
	var start=start_time(book,outer)
	var t=s.elapsed-start
	if t<0. or s.section_file.choice=="retire":
		for mark in prints:
			if mark.visible: mark.hide()
		if t>=0. and t<HOLD: audio.play(game,start+FIRST,"case_clasp",ledger,-8.)
		return
	var signed=s.section_file.choice=="sign"
	var flush=smoothstep(1.81,2.48,t)
	var contact=smoothstep(STRIKE-.074,STRIKE+.044,t)
	var weight=.963*smoothstep(.484,.968,t)*(1.-flush)
	var hand=.955*contact*(1.-flush)+(.288*flush if signed else 0.)
	for row in 2:
		var mark=prints[row]
		var opacity=weight if row==0 else hand
		mark.visible=opacity>.001
		if not mark.visible: continue
		var drop=.0 if signed else .492*flush
		if row==1: drop+=.056*(1.-contact)
		mark.material_override.set_shader_parameter("weight",opacity)
		mark.material_override.set_shader_parameter("slide",drop)
	if t>HOLD: return
	audio.play(game,start+FIRST+.078,"drawer_catch",ledger if signed else scale,-7.)
	audio.play(game,start+STRIKE,"desk_knock",scale+Vector3.DOWN*.71,-3.)
	if signed:
		audio.play(game,start+FOLLOW+.13,"case_clasp",scale,-5.)
	else:
		audio.play(game,start+UNWIND,"spindle_return",scale,-8.)
