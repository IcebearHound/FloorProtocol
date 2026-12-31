extends RefCounted
## B01, local metres after the turn to the road. Install before layout capture:
## real partitions, the thermal camera and both loading paths share the same fit.
const Architecture=preload("res://scripts/campaign/huaiyin_hospital_architecture.gd")
const Deck=preload("res://scripts/campaign/clinic_deck.gd")
const ROOT="res://assets/clinic_2013/"
const SURVEY=preload("res://assets/clinic_2013/survey.tres")
const FLOORS=["outpatient","diagnostics","inpatient"]
const Street=preload("res://scripts/campaign/street_visibility.gd")
const FINISH=preload("res://shaders/clinic_fixtures.gdshader")
const STOCK=["Bed","Iv_bag_holder","IV_bag","Cabinet_1","Cabinet_2","Cabinet_3",
	"Bench","Wheel_chair","Plant_leaves","Exit_sign","Ceiling_Light"]
const EMITTERS={"Lamp":2.64,"Cold":.46,"Amber":1.58,"Vdu":.72,"EnamelInk":.19,
	"Art_radiograph":.81,"Art_sonogram":.76,"Art_lineup":.14,"Art_shift":.16}
var finishes={}
var pieces={}
var forms={}

static func apply(map: Node3D,loading=null,ticket: int=0):
	var b=map.get_node("Buildings/B01")
	if not b.has_meta("hospital_architecture") or b.has_node("Clinic2013"): return
	# The direct layout builder stays synchronous. Only the menu needs
	# breaks between the existing architectural and furnishing passes.
	if loading and loading.preloading and not loading.foreground_claimed:
		await loading.next_work_frame(ticket)
		if ticket!=loading.generation: return
	Deck.reframe(b.get_node("HospitalUpper"))
	services(b,map.get_node("Buildings/Hospital"))
	var shop=new()
	for i in 3:
		var storey=b if i==0 else b.get_node("HospitalUpper/Floor"+str(i+1))
		if loading and loading.preloading and not loading.foreground_claimed:
			await loading.next_work_frame(ticket)
			if ticket!=loading.generation: return
		await shop.install(storey,i,loading,ticket)
		if loading and ticket!=loading.generation: return

static func services(b: Node3D,hall: Node3D):
	# The exchange, its story closeup and the four line keys must all move
	# with the original mesh. Only change X/Z; the rig reads the table height.
	var plan: Dictionary=SURVEY.get_meta("stations")
	var at: Vector3=plan.five_medical_phone[0]
	var handset: MeshInstance3D=b.get_node("Landline_phone")
	handset.rotation.y=0.
	var phone_box: AABB=handset.transform*handset.get_aabb()
	handset.position+=Vector3(at.x,phone_box.get_center().y,at.z)-phone_box.get_center()

	var window: Array=plan.hospital_pharmacy
	var counter: Area3D=hall.get_node("Interact_hospital_pharmacy")
	counter.position=window[0]
	counter.set_meta("approach",window[1])
	counter.set_meta("title","西药房 · 取药")
	var collider=counter.get_child(0) as CollisionShape3D
	var shape=BoxShape3D.new()
	shape.size=window[2]
	collider.shape=shape
	if hall.has_node("Pharmacy"): hall.get_node("Pharmacy").position=window[1]
	# Keep Chen, her seat, and their original solid children in register.
	var turn=Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(11.33,0,7.15))
	for person in [hall.get_node("药师陈姐"),hall.get_node("Pharmacist"),b.get_node("Chair")]:
		person.position-=Vector3(6,0,2.5)
		person.transform=turn*person.transform
	for jar in ["Med_9","Med_18"]:
		var item=b.get_node("HospitalUpper/"+jar)
		item.position=Vector3(10.163,item.position.y,7.74 if jar=="Med_9" else 7.967)
		item.rotate_y(-PI*.5)

func install(storey: Node3D,deck: int,loading=null,ticket: int=0):
	var beds: Array[Node3D]=[]
	for item in storey.get_children():
		var part=item.get_meta("source_node",item.get_meta("hospital_source_part",""))
		if deck==0 and part=="Tile_Wall" and absf(absf(item.position.x)-2.)<.02 and item.position.z< -6.:
			# The rear of the old stair is now 103 and the pass-through.
			# Keep the surveyed source meshes for the window seam finish.
			for solid in item.get_children():
				if solid is StaticBody3D: solid.free()
			item.hide()
			continue
		if deck>0:
			if item.has_meta("hospital_prop"):
				if deck==2 and item.get_meta("hospital_prop")=="bed_hospital":
					beds.append(item)
				else: item.free()
				continue
			if part=="Tile_Wall":
				# The new wing boundaries, not the old grid, own inside walls.
				var bounds: AABB=item.transform*item.get_aabb()
				var centre=bounds.get_center()
				if absf(centre.x)<11.91 and absf(centre.z)<9.91:
					for child in item.get_children():
						if child is StaticBody3D: child.free()
					item.hide()
				continue
			if item is OmniLight3D or part in ["Table","Chair"]:
				item.free()
				continue
			if item.has_node("Backing"): lettering(item,deck)
		# D3 drives the real doors, chair, partition return, clock, phone,
		# medicine counter, bedside props and practical. None live in STOCK.
		if part in STOCK: item.free()
		elif deck==0 and item is OmniLight3D:
			item.omni_range=minf(5.4,item.omni_range)
	if deck==2: place_beds(beds)
	var path=FLOORS[deck]
	var fit=Node3D.new()
	fit.name="Clinic2013"
	storey.add_child(fit)
	place(fit,path,[])
	var groups: Dictionary=SURVEY.get_meta(path+"_instances")
	var start=Time.get_ticks_usec()
	for key in groups:
		place(fit,key,groups[key])
		if loading and loading.preloading and not loading.foreground_claimed and Time.get_ticks_usec()-start>=loading.FRAME_BUDGET_US:
			await loading.next_work_frame(ticket)
			if ticket!=loading.generation: return
			start=Time.get_ticks_usec()
	var body=StaticBody3D.new()
	body.name="Interior"
	body.collision_mask=0
	fit.add_child(body)
	var bounds: Array=SURVEY.get_meta(path+"_bodies")
	for i in bounds.size():
		var box: AABB=bounds[i]
		if not forms.has(box.size):
			var shape=BoxShape3D.new()
			shape.size=box.size
			forms[box.size]=shape
		var fixed=CollisionShape3D.new()
		fixed.name="Footprint"+str(i)
		fixed.shape=forms[box.size]
		fixed.position=box.get_center()
		body.add_child(fixed)
	# circulation.py groups x/y/z: [position, radius, energy, colour].
	var lights: Array=SURVEY.get_meta(path+"_lights")
	for i in lights.size():
		var row=lights[i]
		var lamp=SpotLight3D.new()
		lamp.name="Ballast"+str(i)
		lamp.position=row[0]
		lamp.light_color=Color(row[3])
		lamp.light_energy=row[2]
		lamp.rotation.x=-PI*.5
		# Tip the reflectors above the west bench and the 205 queue
		# towards their hatches. Keep the tubes and circuits in place.
		if deck==0 and lamp.position.is_equal_approx(Vector3(-9.49,2.24,7.61)):
			lamp.basis=Basis.looking_at(Vector3(.49,-1.,-.26))
		elif deck==1 and lamp.position.is_equal_approx(Vector3(-6.62,2.24,-3.954)):
			lamp.basis=Basis.looking_at(Vector3(.21,-1.,-.61))
		lamp.spot_angle=68.
		lamp.spot_angle_attenuation=.69
		lamp.spot_range=row[1]
		lamp.spot_attenuation=.98
		lamp.light_specular=.26
		lamp.light_bake_mode=Light3D.BAKE_DISABLED
		lamp.distance_fade_enabled=true
		lamp.distance_fade_begin=12.
		lamp.distance_fade_length=5.
		fit.add_child(lamp)

static func lettering(board: Node3D,deck: int):
	var point=board.position
	var caption: String
	if absf(point.z)>9.:
		caption=("2F  医技 · 保健" if deck==1 else "3F  康复病区") if point.z>0 else "楼梯  STAIRS"
	else:
		var gates: Dictionary=SURVEY.get_meta(FLOORS[deck]+"_gates")
		var row: Array=gates[Architecture.quadrant(point)]
		var gate: Vector3=row[0]
		caption=row[1]
		board.rotation.y=gate.z*PI*.5
		if deck==2:
			# The enamel blade reads down the aisle. On the wall the same
			# number heads the staff card, not a second full-size sign.
			board.position=row[2]
			board.scale=Vector3.ONE*.352
		else:
			board.position=Vector3(gate.x,2.32,gate.y)+board.basis.z*.112
	for label in board.get_children():
		if label is Label3D: label.text=caption

static func place_beds(beds: Array[Node3D]):
	var plan: PackedVector4Array=SURVEY.get_meta("beds")
	if beds.size()!=plan.size():
		push_error("B01 requires the eight original bed frames and their solid children.")
		return
	# Pillow is at local +X. The survey puts the unturned frame (18) first;
	# Observation06 borrows the same two surfaces in those original axes.
	for i in beds.size():
		var bed=beds[i]
		var point=plan[i]
		if point.w!=0: bed.rotate_y(point.w*PI*.5)
		var sheet: MeshInstance3D=bed.find_children("*","MeshInstance3D",true,false)[0]
		var bounds: AABB=bed.transform*sheet.transform*sheet.get_aabb()
		bed.position+=Vector3(point.x,0,point.y)-Vector3(bounds.get_center().x,bounds.position.y,bounds.get_center().z)
		bed.set_meta("inpatient_number",int(point.z))

func material(key: String) -> Material:
	if finishes.has(key): return finishes[key]
	if key=="Frost":
		var pane=StandardMaterial3D.new()
		pane.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		pane.albedo_color=Color(.77,.85,.94,.145)
		pane.roughness=.235
		pane.metallic=.14
		finishes[key]=pane
		return pane
	var skin=ShaderMaterial.new()
	skin.resource_name="B01 "+key
	skin.shader=FINISH
	skin.set_shader_parameter("glow",EMITTERS.get(key,.186 if key.begins_with("Art_signs_") else .028))
	var image=""
	if key.begins_with("Art_"): image=key.trim_prefix("Art_")
	elif key in ["Amber","EnamelInk","Vdu"]: image="enamel"
	if not image.is_empty():
		skin.set_shader_parameter("plate",load(ROOT+image+".png"))
		skin.set_shader_parameter("print_face",true)
		if key=="Art_lineup":
			skin.set_shader_parameter("late_shift",preload("res://assets/clinic_2013/after_hours.png"))
			skin.set_shader_parameter("silver_print",true)
	if key.begins_with("Art_vinyl_"):
		skin.set_shader_parameter("satin",.652)
		skin.set_shader_parameter("alloy",0.)
	elif key=="Chrome":
		skin.set_shader_parameter("alloy",.61)
		skin.set_shader_parameter("satin",.334)
	elif key in ["Textile","Art_coverlet"]:
		skin.set_shader_parameter("cloth",true)
		skin.set_shader_parameter("satin",.834)
	elif key=="Wood":
		skin.set_shader_parameter("veneer",true)
	elif key=="Cold" or key=="Amber":
		skin.set_shader_parameter("failing",true)
	skin.set_shader_parameter("surface",preload("res://assets/fieldwork/old_zinc.png"))
	if key in ["Textile","Art_coverlet"]: skin.set_shader_parameter("surface",preload("res://assets/fieldwork/clinic_linen.png"))
	if key=="CastStone":
		skin.set_shader_parameter("surface",preload("res://assets/fieldwork/huaiyin_aggregate.png"))
		skin.set_shader_parameter("satin",.719)
	if key=="Wood": skin.set_shader_parameter("surface",preload("res://assets/fieldwork/ash.png"))
	finishes[key]=skin
	return skin

func place(parent: Node3D,key: String,poses: Array):
	if not pieces.has(key):
		var batch=[]
		var set_piece=load(ROOT+key+".glb").instantiate()
		for node in set_piece.find_children("*","MeshInstance3D",true,false):
			batch.append([str(node.name).trim_prefix("LS_"),node.mesh])
		set_piece.free()
		pieces[key]=batch
	for piece in pieces[key]:
		var finish: String=piece[0]
		var item: GeometryInstance3D
		if poses.is_empty():
			var fixed=MeshInstance3D.new()
			fixed.mesh=piece[1]
			item=fixed
		else:
			var group=MultiMesh.new()
			group.transform_format=MultiMesh.TRANSFORM_3D
			group.mesh=piece[1]
			group.instance_count=poses.size()
			for i in poses.size():
				var p: Vector4=poses[i]
				group.set_instance_transform(i,Transform3D(Basis(Vector3.UP,PI*.5*p.w),Vector3(p.x,p.y,p.z)))
			var stock=MultiMeshInstance3D.new()
			stock.multimesh=group
			item=stock
		item.name=key+"_"+finish
		item.set_meta(Street.MANAGED,true)
		item.material_override=material(finish)
		item.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		if finish in ["Frost","Lamp","Cold","Amber","Vdu"] or finish.begins_with("Art_vinyl_"): item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		item.visibility_range_end=43. if poses.is_empty() else 32.
		item.visibility_range_end_margin=2.
		parent.add_child(item)
