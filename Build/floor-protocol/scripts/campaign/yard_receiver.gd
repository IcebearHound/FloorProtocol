extends RefCounted
## Both original driveway bins share one disposal task. Their lids and
## collisions stay on the map; only the selected lid follows host progress.
const KEY="five_night_bin"
const Sound=preload("res://scripts/world_interaction_audio.gd")
var bins=[]
var last=-1.
var previous_bin=-1
var accepting=false
var loft=false
var flight: Transform3D
var released=false

static func face_house(visual: Node3D):
	for suffix in ["","_001"]:
		var body=visual.get_node("trash_can"+suffix)
		if body.has_meta("faces_driveway"): continue
		var lid=visual.get_node("trash_can_cover"+suffix)
		# The model's origin is off-centre. Rotate the two parts as one
		# about the footprint, including the original child collisions.
		var centre=body.transform*body.mesh.get_aabb().get_center()
		var turn=Basis(Vector3.UP,PI)
		for part in [body,lid]:
			part.transform=Transform3D(turn*part.basis,centre+turn*(part.position-centre))
		# Local X is the hinge. The two imported lids were left at
		# different angles. Square their long axis against the rim.
		var level=atan2(lid.basis.y.y,-lid.basis.z.y)
		lid.basis=lid.basis*Basis(Vector3.RIGHT,level)
		body.set_meta("faces_driveway",true)

func fit(w):
	var visual=w.c.map.get_node("Buildings/A02")
	face_house(visual)
	for suffix in ["","_001"]:
		var body=visual.get_node("trash_can"+suffix)
		var lid=visual.get_node("trash_can_cover"+suffix)
		var front=-body.global_basis.y.normalized()
		var lip=lid.global_position+front*.325
		var approach=w.root.to_local(lip+front*1.07-Vector3.UP*.88)
		var key=KEY+suffix
		w.anchor(key,"门口垃圾桶",w.root.to_local(lip+front*.12),approach)
		var area=w.c.targets[key]
		area.get_child(0).shape.size=Vector3(.72,.48,.65)
		area.global_basis=Basis.looking_at(-front)
		area.collision_layer=0
		if key!=KEY:
			w.c.targets.erase(key)
			area.set_meta("campaign_target",KEY)
			area.set_meta("door_secondary",true)
			var first=w.c.targets[KEY]
			first.set_meta("interaction_peers",[first.get_path_to(area)])
			area.set_meta("interaction_peers",[area.get_path_to(first)])
		bins.append({"body":body,"lid":lid,"closed":lid.basis,"hinge":lid.position,"area":area,"mouth":w.root.to_local(lip)})
	last=-1.

func restore():
	for bin in bins:
		if is_instance_valid(bin.lid): bin.lid.basis=bin.closed
	bins.clear()

func choose(c,p) -> int:
	var eye=p.global_position+c.Reach.EYE_OFFSET
	var forward=Vector3.FORWARD.rotated(Vector3.RIGHT,p.pitch).rotated(Vector3.UP,p.yaw)
	var best=-1
	var match_dot=-2.
	for i in bins.size():
		var area=bins[i].area
		if not c.Reach.accessible_surface(p,area): continue
		var score=forward.dot(eye.direction_to(area.global_position))
		if score>match_dot:
			best=i; match_dot=score
	return best

func follow(c,row: Dictionary,bundle: Node3D):
	var amount=clampf(row.lid,0.,1.)
	var selected=clampi(int(row.get("bin",0)),0,bins.size()-1)
	var active=bins[selected]
	var carried=row.wrapped and not row.disposed and int(row.carrier)>0
	if carried!=accepting:
		accepting=carried
		for bin in bins: bin.area.collision_layer=4 if carried else 0
	if selected!=previous_bin and previous_bin>=0:
		var old=bins[previous_bin]
		old.lid.basis=old.closed
		if last>0.: Sound.play(c,old.lid,"slat_catch",0.,.73)
		last=0.
	if amount!=last or selected!=previous_bin:
		previous_bin=selected
		var lift=smoothstep(0.,.63,amount) if row.disposed else smoothstep(0.,1.,amount)
		active.lid.basis=active.closed*Basis(Vector3.RIGHT,1.77*lift)
		if amount>0. and last==0.: Sound.play(c,active.lid,"lock_cam",0.,.77)
		if last>0. and amount==0.: Sound.play(c,active.lid,"slat_catch",0.,.73)
	# The throw starts only on a witnessed handoff, never on restore.
	if row.disposed and not released and bundle.visible and bundle.position.distance_to(active.mouth)<3.2:
		loft=true
		flight=bundle.transform
		released=true
		Sound.play(c,bundle,"cargo_store",.08,.88)
	if row.disposed:
		if loft:
			var u=clampf((1.-amount)*1.65,0.,1.)
			var point=flight.origin.lerp(active.mouth+Vector3.UP*.21,smoothstep(0.,.56,u))
			point.y+=.108*sin(u*PI)-.956*pow(maxf(0.,(u-.54)/.46),2.)
			var rot=flight.basis.slerp(Basis(Vector3.RIGHT,.23),smoothstep(.01,.79,u))
			bundle.transform=Transform3D(rot,point)
			if u>=1.:
				loft=false; Sound.play(c,active.body,"cargo_place",.32,.69)
		bundle.visible=loft
	else:
		loft=false; released=false
	last=amount
