extends Node3D
## A phantom crossing, a walk through dry pavement and a shadow that
## doesn't stop with its owner. Everything is attached to a sampled floor.
const Keeper=preload("res://scripts/campaign/rain_keeper.gd")
const Ground=preload("res://scripts/campaign/rain_ground.gd")
const Sheet=preload("res://scripts/campaign/rain_backwash.gd")
const Tread=preload("res://shaders/rain_tread.gdshader")
const GRAIN=preload("res://assets/fieldwork/carriage_condensation.png")
var c
var coat: Keeper
var sheet: Sheet
var steps: Array[MeshInstance3D]=[]
var stamped=[]
var forward: Vector3
var right: Vector3
var start: Vector3
var ahead: Vector3
var side=1.
var pale=false
var tread=0.
var footfalls=0
var next=.51
var watched=0.
var unobserved=0.
var leaving=-1.
var still=0.
var quick=false
var passed=false
var ago=0.
var age=0.
var nameplate=""

func offer(chapter,p,card: String,rng: RandomNumberGenerator,inside: bool) -> bool:
	c=chapter
	nameplate=card
	side=1. if rng.randf()>.5 else -1.
	forward=Ground.flat(Ground.forward(p)).normalized()
	right=forward.cross(Vector3.UP)
	start=p.global_position
	pale=rng.randf()>.52 and c.public.five_day.event>="D2-01"
	if card=="crossing": return crossing(p,rng)
	if card=="soles": return footprints(p,rng,inside)
	if card=="borrow":
		sheet=Sheet.new(); add_child(sheet)
		sheet.settle(c,start,forward)
		if sheet.depth<4.: return false
		tread=rng.randf_range(.41,.72)
		return true
	return false

func crossing(p,rng) -> bool:
	var eye=p.camera.global_position
	var far=rng.randf_range(12.7,16.5)
	for lateral in [side,-side]:
		for offset in [3.7,5.5,2.79]:
			var point=Ground.road(c,start+forward*far+right*offset*lateral)
			if not point.is_finite() or not c.game.clear_line(eye,point+Vector3.UP*1.52): continue
			if not c.game.clear_line(eye,point+Vector3.UP*.41): continue
			side=lateral
			coat=Keeper.new()
			coat.set_meta("optical_only",true)
			add_child(coat)
			coat.dress(pale)
			for piece in coat.draw_parts:
				piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				piece.set_meta("optical_only",true)
				piece.layers=1<<16
			coat.global_position=point
			coat.global_rotation=Vector3(0,atan2(forward.x,forward.z)+side*1.17,0)
			coat.hide()
			return true
	return false

func wait_for_eyes(p,dt: float) -> bool:
	var point=coat.global_position
	var face=point+Vector3.UP*1.49
	var line=Ground.watching(c,p,face,.75)
	var focus=Ground.watching(c,p,face,.949)
	var distance=p.global_position.distance_to(point)
	if leaving<0.:
		if age<.33:
			sound(.04,"step_water_2",point,-8.)
			return false
		coat.show()
		if age<1.34: coat.dissolve(1.-smoothstep(.33,1.34,age))
		elif not coat.seep.is_empty(): coat.dissolve(0.)
		if focus: watched+=dt*(1.64 if p.effective_flashlight() else 1.)
		if not line: unobserved+=dt
		else: unobserved=0.
		# The head turns first. The coat doesn't move while nobody watches.
		if watched>1.22:
			var toward=p.global_position-point
			coat.global_rotation=Vector3(0,lerp_angle(coat.global_rotation.y,atan2(toward.x,toward.z),1.-exp(-3.06*dt)),0)
		if distance<5.3 or watched>3.13 or age>=9. or unobserved>1.6:
			leaving=age
			c.game.sound.spatial("cloth",face,-12.)
	var away=age-leaving if leaving>=0. else 0.
	coat.animate(age,"retreat" if leaving>=0. else "held" if watched>1.73 else "listen" if watched>.54 else "waiting",minf(watched,.61))
	coat.head.rotation.y+=side*.86*smoothstep(.65,1.04,watched)*(1.-smoothstep(1.23,2.16,watched))
	if leaving<0.: return false
	if away>.24: coat.dissolve(smoothstep(.24,1.31,away))
	if distance<2.35 or away>1.32: coat.hide()
	sound(leaving+.94,"rain_tap",point+Vector3.UP*.17,-12.)
	sound(leaving+1.28,"step_water_1",p.global_position-right*side*1.22,-18.)
	return away>1.45

func footprints(p,rng,inside: bool) -> bool:
	var stride=.432 if inside else rng.randf_range(.664,.766)
	var count=7 if inside else rng.randi_range(10,13)
	var floorplan=[]
	# Survey away from the listener, then play the trail in reverse.
	# If a kerb intervenes the final step should still reach the listener,
	# not stop several metres away on the other side of the road.
	for lateral in [side,-side]:
		var lane=[]
		var first=start+right*lateral*(.45 if inside else .84)+forward*(.72 if inside else 1.09)
		for i in count:
			var lean=(.106 if i%2 else -.106)+.048*sin(i*1.31)
			# Follow a continuous grade beyond the initial ray's height
			# window, but still stop at an actual step or obstruction.
			var guess=first+forward*(stride*i)+right*lean
			if not lane.is_empty(): guess.y=lane.back().position.y
			var hit=Ground.floor_hit(c,guess,.29,.32)
			if hit.is_empty() or not c.game.clear_line(p.camera.global_position,hit.position+Vector3.UP*.12): break
			if not lane.is_empty() and absf(hit.position.y-guess.y)>.17: break
			lane.append(hit)
		if lane.size()>floorplan.size(): floorplan=lane
		if floorplan.size()==count: break
	if floorplan.size()<5: return false
	floorplan.reverse()
	var shape=QuadMesh.new()
	shape.size=Vector2(.78,.78)
	for i in floorplan.size():
		var foot=MeshInstance3D.new()
		foot.name="Afterimage%d"%i
		foot.layers=1<<16; foot.mesh=shape
		foot.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		foot.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		foot.set_meta("optical_only",true)
		var toe=1. if (floorplan.size()-1-i)%2 else -1.
		var ink_wet=ShaderMaterial.new()
		ink_wet.shader=Tread
		ink_wet.set_shader_parameter("grain",GRAIN)
		ink_wet.set_shader_parameter("toe",toe)
		ink_wet.set_shader_parameter("splash",.16 if inside else 1.)
		foot.material_override=ink_wet
		add_child(foot)
		# A horizontal 78 cm ripple clips the uphill side of even a gentle
		# parking slope. Tilt both the sole and its halo onto the contact plane.
		var normal: Vector3=floorplan[i].normal
		var pose=Basis(Quaternion(Vector3.UP,normal))*Basis(-right,-forward,Vector3.UP)
		foot.global_transform=Transform3D(pose.rotated(normal,toe*.118),floorplan[i].position+normal*.013)
		steps.append(foot)
		foot.hide()
	tread=rng.randf_range(.42,.57)
	return true

func oncoming(p) -> bool:
	if age>=next and stamped.size()<steps.size():
		var i=stamped.size()
		var at=steps[i].global_position
		if i>=3 and still>.36 and not quick:
			quick=true
			next=age+.76
		else:
			stamped.append(age)
			steps[i].show()
			c.game.sound.spatial(Ground.splash(i),at,-13. if not quick else -10.)
			next=age+(.214 if quick else tread-.015*i)
	for i in stamped.size():
		var film=steps[i].material_override
		film.set_shader_parameter("age",age-stamped[i])
		film.set_shader_parameter("beam",.89 if p.effective_flashlight() else .07)
	if stamped.size()==steps.size():
		var where=steps[-1].global_position+Vector3.UP*.22
		sound(next+.37,Ground.splash(stamped.size()),where,-16.)
		sound(next+1.37,"step_scrape",where+Vector3.UP*1.4,-17.)
		return age>next+5.8
	return false

func borrowed(p,dt: float) -> bool:
	if not passed:
		ahead=p.global_position+right*side*.48
		if age>4.7 or still>.47 and age>1.59: passed=true
	else:
		ahead+=forward*dt*(1.78+age*.286)
	var wet=smoothstep(.17,1.62,age)*(1.-smoothstep(5.43,6.95,age))
	sheet.project(c,ahead,forward,pale,age,4.8+.78*sin(age*.89)+1.23*float(passed),.56,wet,0.)
	if age>next and age<6.2:
		c.game.sound.spatial(Ground.splash(footfalls),ahead+forward*1.6,-16. if not passed else -11.)
		footfalls+=1
		next=age+(tread if not passed else .32)
	sound(6.54,"rain_tap",ahead+Vector3.UP*1.56,-12.)
	return age>7.

func sound(moment: float,cue: String,point: Vector3,db: float):
	if ago<moment and age>=moment: c.game.sound.spatial(cue,point,db)

func advance(p,dt: float) -> bool:
	ago=age; age+=dt
	still=still+dt if Ground.flat(p.velocity).length()<.3 else 0.
	match nameplate:
		"crossing": return wait_for_eyes(p,dt)
		"soles": return oncoming(p)
		"borrow": return borrowed(p,dt)
	return true
