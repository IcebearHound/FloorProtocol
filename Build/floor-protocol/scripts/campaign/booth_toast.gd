extends RefCounted
## One shared meal clock. A vacant place answers late; an occupied place
## only moves if its own player raises a cup. No task, loot or timer bonus.
const Album=preload("res://scripts/campaign/booth_album.gd")
const Objects=preload("res://scripts/campaign/route_objects.gd")
const SEATS=[0,2,1,3,4,6,5,7]
const TRAYS=[0,1,4,5]
const REST=Vector3(.286,.808,.512)
const TRAY_HEIGHT=.835
const DURATION=1.9
var cups=[]
var unclaimed: MeshInstance3D
var contacts: TableContacts
var taps=[]
var cleared={}
var serving=false
var played={}

static func place(seat: int) -> Vector3:
	return Vector3(58.38 if seat%2==0 else 61.56,.05,-62.35-2.32*int(seat/4)-1.67*int(seat/2%2))

static func facing(seat: int) -> float:
	return PI if (seat&2)==0 else 0.

static func available(s: Dictionary,id: int,duration: float) -> bool:
	if not s.get("active",false) or not s.seats.has(str(id)): return false
	return float(s.elapsed)<=duration-DURATION and not s.get("toasts",{}).has(str(int(s.seats[str(id)])))

static func occupied(s: Dictionary,seat: int) -> bool:
	for n in s.seats.values():
		if int(n)==seat: return true
	return false

static func age(s: Dictionary,seat: int) -> float:
	var start=s.get("toasts",{}).get(str(seat))
	return float(s.elapsed)-float(start) if start!=null else -1.

static func tray(seat: int) -> int:
	return (seat&1)+2*int(seat/4)

# Seat order fills opposite places first. With no opposite vacancy (even
# at eight), set down an extra cup at the short end, never on a human rig.
static func places(s: Dictionary,present: int) -> Array:
	if s.get("active",false): return s.seats.values().map(func(seat): return int(seat))
	var count=int(s.get("covers",present)) if s.get("eaten",false) else present
	return SEATS.slice(0,clampi(count,1,SEATS.size()))

static func vacant(seats: Array) -> int:
	for seat in seats:
		var across=int(seat)^2
		if not seats.has(across): return across
	return -1

static func extra_piece(seats: Array) -> Vector2i:
	var empty=vacant(seats)
	if empty<0: return Vector2i(0,4)
	return Vector2i(tray(empty),6 if (empty&2)==0 else 2)

static func served(s: Dictionary) -> Array:
	var places=[]
	for n in s.seats.values():
		var seat=int(n)
		places.append(seat)
		if not occupied(s,seat^2) and age(s,seat)>1.06: places.append(seat^2)
	return places

# Only a completed toast can leave a trace. Never treat a quiet human
# across the table as an empty seat, even in an eight-player session.
static func keepsake(s: Dictionary) -> int:
	if not s.get("active",false):return int(s.get("souvenir",Album.NEXT_DOOR))
	var snapshot=Album.NEXT_DOOR
	for who in s.seats.values():
		var seat=int(who)
		if age(s,seat)<1.06: continue
		if not occupied(s,seat^2): return Album.EMPTY
		if age(s,seat^2)>=1.06: snapshot=Album.FRIENDS
	return snapshot

# A single soft dip of the answering table's pendant, not a screen flash.
# Directly sample the meal clock so pausing and restoring never retrigger it.
static func pendant_dip(s: Dictionary,tray: int) -> float:
	if not s.get("active",false) or tray>=4: return 0.
	var front=(tray%2)+4*int(tray/2)
	for seat in [front,front+2]:
		if occupied(s,seat^2): continue
		var t=age(s,seat)
		if t>=.5: return smoothstep(.5,1.06,t)*(1.-smoothstep(1.18,1.98,t))
	return 0.

static func grasp(s: Dictionary,seat: int) -> float:
	var t=age(s,seat)
	return smoothstep(0.,.21,t)*(1.-smoothstep(1.38,1.62,t))

static func base(seat: int) -> Vector3:
	# The imported tabletops are 9 cm nearer the window than the bench midline.
	return REST+Vector3(0,0,.058 if (seat&2)!=0 else -.06)

static func motion(s: Dictionary,seat: int) -> Transform3D:
	var reply=not occupied(s,seat)
	var t=age(s,seat^2 if reply else seat)-(.43 if reply else 0.)
	var height=smoothstep(.21,.66,t)*(1.-smoothstep(1.0,1.39,t))
	var tilt=smoothstep(.46,.75,t)*(1.-smoothstep(.81,1.18,t))
	var at=base(seat).lerp(Vector3(.156,1.018,.542),height)
	if reply:
		# The other drink slides a little closer and stays there.
		at=base(seat).lerp(Vector3(.055,1.06,.636),height)+Vector3(-.031,0,.053)*smoothstep(.98,1.4,t)
	return Transform3D(Basis(Vector3.RIGHT,tilt*.16),at)

func build(meal):
	var shop=meal.c.map.get_node("Buildings/B06")
	for key in ["vessel_Soda_006","vessel_Soda_007","vessel_Soda_009","Dish_002","Dish_003","Dish_006","Money_002"]:
		var obj=shop.get_node_or_null(key)
		if obj: cleared[obj]=obj.visible
	var clip=ice()
	for seat in 8:
		var setting=meal.fittings.mount(meal.props,meal.Space.point(meal.c,"B06",place(seat)),facing(seat))
		var b=Objects.new()
		b.turn(Vector3.ZERO,[Vector2(0,0),Vector2(.035,0),Vector2(.036,.003),Vector2(.0388,.032)],b.IVORY,b.PAINT,36)
		b.turn(Vector3.ZERO,[Vector2(.0456,.111),Vector2(.048,.139),Vector2(.05,.144)],b.IVORY,b.PAINT,36)
		b.turn(Vector3.ZERO,[Vector2(.05,.139),Vector2(.051,.146),Vector2(.047,.148),Vector2(.044,.155),Vector2(0,.155)],b.PAPER)
		b.turn(Vector3.ZERO,[Vector2(.015,.155),Vector2(.014,.158),Vector2(0,.158)],b.IVORY)
		b.rod(Vector3.UP*.155,Vector3(.008,.223,0),.004,b.SAFFRON,b.PAINT)
		b.rod(Vector3(.008,.223,0),Vector3(.008,.224,0),.0027,b.INK,b.PAINT)
		var cup=b.mount(setting,"Soda")
		Album.sleeve(cup,(seat&2)==0)
		cups.append(cup)
		if seat==2:
			unclaimed=cup.duplicate()
			unclaimed.name="Unclaimed"
			meal.food[0].add_child(unclaimed)
			unclaimed.position=Vector3(-.285,REST.y-TRAY_HEIGHT,-.046)
			unclaimed.rotation.y=1.12
		taps.append(meal.fittings.sound(cup,clip,Vector3.UP*.08,-14.))
	if DisplayServer.get_name()!="headless":
		contacts=TableContacts.new()
		meal.props.add_child(contacts)
		contacts.setup(meal,shop)

func set_table(here: bool):
	if serving==here: return
	serving=here
	for obj in cleared:
		if is_instance_valid(obj): obj.visible=cleared[obj] and not here

func clear():
	set_table(false)
	cleared.clear(); played.clear(); cups.clear(); taps.clear(); unclaimed=null
	contacts=null

func sync(s: Dictionary,here: bool,seats: Array):
	set_table(here)
	if not here: return
	var empty=vacant(seats)
	unclaimed.visible=not s.packed and empty<0
	if not s.active: played.clear()
	for seat in cups.size():
		var cup=cups[seat]
		cup.visible=not s.packed and (seat==empty or seat in seats)
		cup.transform=motion(s,seat) if s.active else Transform3D(Basis.IDENTITY,base(seat))
		if not s.active: continue
		var reply=not occupied(s,seat)
		var t=age(s,seat^2 if reply else seat)-(.43 if reply else 0.)
		if t<.56 or played.has(seat): continue
		played[seat]=true
		if t<.86:
			taps[seat].pitch_scale=.88 if reply else 1.
			taps[seat].play()

# Three short, inharmonic ice ticks with the soft knock of a paper wall.
func ice() -> AudioStreamWAV:
	var wav=AudioStreamWAV.new()
	wav.format=AudioStreamWAV.FORMAT_16_BITS; wav.mix_rate=22050
	var pcm=PackedByteArray(); pcm.resize(11024)
	for i in 5512:
		var t=float(i)/wav.mix_rate
		var v=.56*sin(TAU*287*t)*exp(-76.*t)
		for k in 3:
			var x=t-[.014,.052,.129][k]
			if x>0: v+=(.35-.072*k)*exp(-47.*x)*sin(TAU*(2234.+k*341)*x)*smoothstep(0.,.001,x)
		pcm.encode_s16(i*2,int(30000.*v))
	wav.data=pcm
	return wav

# The same shallow receiver as the house furniture. One draw for all booths
# and the till; only the actual horizontal surface below an object takes ink.
class TableContacts extends MultiMeshInstance3D:
	var fixed=0
	var cursor=0

	func mark(at: Vector3,width: float,depth: float=0.,yaw: float=0.):
		var size=Vector3(width,.028,depth if depth>0. else width)
		multimesh.set_instance_transform(cursor,Transform3D(Basis(Vector3.UP,yaw).scaled_local(size),at))
		multimesh.set_instance_custom_data(cursor,Color(1./3. if depth>0. else 0.,0.,0.))
		cursor+=1

	func anchor(node: Node3D,width: float,depth: float=0.):
		var pose=global_transform.affine_inverse()*node.global_transform
		mark(pose.origin,width,depth,pose.basis.get_euler().y)

	func frame(print_mesh: MeshInstance3D):
		var holder=print_mesh.get_parent()
		var pose=global_transform.affine_inverse()*holder.global_transform
		var w=print_mesh.mesh.size.x+.026
		mark(pose*Vector3(0,-w*.55*.49,0),w+.084,.116,pose.basis.get_euler().y)

	func setup(meal,shop: Node3D):
		name="TableContacts"
		cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		set_meta("optical_only",true)
		visibility_range_end=14.
		var ink=ShaderMaterial.new()
		ink.shader=preload("res://shaders/ground_contact.gdshader")
		ink.set_shader_parameter("fitted_base",true)
		ink.render_priority=preload("res://scripts/render_quality.gd").STREET_AIR_PRIORITY-2
		material_override=ink
		var table_y=meal.food[0].global_position.y+meal.drinks.REST.y-meal.drinks.TRAY_HEIGHT
		var jars=[]
		for node in shop.get_children():
			if not node is MeshInstance3D or not node.visible: continue
			var tag=str(node.get_meta("source_node",node.name))
			if not tag.begins_with("Sauces") and not tag.begins_with("napkinring"): continue
			var bounds=node.global_transform*node.get_aabb()
			var base=bounds.get_center()
			base.y=bounds.position.y
			if absf(base.y-table_y)>.012: continue
			jars.append([to_local(base),bounds.size,tag.begins_with("napkinring")])
		var batch=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_custom_data=true
		batch.mesh=BoxMesh.new()
		# Fixed: condiment sets, two pictures, bell and phone. Moving:
		# four trays, eight cups, the spare cup and the take-out box.
		batch.instance_count=jars.size()+4+meal.food.size()+meal.drinks.cups.size()+2
		batch.visible_instance_count=0
		multimesh=batch
		for row in jars:
			if row[2]: mark(row[0],row[1].x+.072,row[1].z+.072)
			else: mark(row[0],row[1].x*1.82)
		var rig=meal.fittings
		frame(rig.booth_print)
		frame(rig.counter_print)
		anchor(rig.bell.get_parent(),.236)
		anchor(rig.ring.get_parent(),.30,.266)
		fixed=cursor

	func serve(meal):
		cursor=fixed
		var drinks=meal.drinks
		for plate in meal.food:
			if plate.visible: mark(to_local(plate.global_position)+Vector3.UP*(drinks.REST.y-drinks.TRAY_HEIGHT),.63)
		for cup in drinks.cups:
			if cup.visible and cup.position.y-drinks.REST.y<.013: anchor(cup,.141)
		if drinks.unclaimed.is_visible_in_tree(): anchor(drinks.unclaimed,.141)
		var box=meal.fittings.box
		if box.visible and box.position.y<.013: anchor(box,.56,.56)
		multimesh.visible_instance_count=cursor
