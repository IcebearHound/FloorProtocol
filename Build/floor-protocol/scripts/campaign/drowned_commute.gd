extends "res://scripts/campaign/guest_stage.gd"
## The tiled passage itself remembers the train. Only the reaching hands
## ever come out of the wall. Nothing here certifies a crossing.
const Passing=preload("res://shaders/drowned_commute.gdshader")
const Press=preload("res://shaders/pressing_in.gdshader")
const Mist=preload("res://assets/fieldwork/carriage_condensation.png")
const Cast=preload("res://scripts/campaign/visitor_cast.gd")
const RUN=3.64
const BRAKE=1.62
var faces=[]
var walls=[]
var water: ShaderMaterial
var wrists=[]
var spots=[]
var halted=false
var departed=false
var last=-1.
var rolling=-1
var still=-1.
var away=-1.
var off=false

static func active(f) -> bool:
	return f.done.has("steps") and not f.done.has("bridge")

static func on_boards(p,center: Vector3) -> bool:
	var delta=p.global_position-center
	return absf(delta.z)<.53 and delta.y>.037 and delta.y<.34 and absf(delta.x)<2.83

func tick(w,_dt: float):
	if off: return
	var c=w.c
	var now=c.model.data.five_day.event_seconds
	var at=c.ORIGIN+w.evacuation.bridge
	var nearby=false
	var board=[]
	var halted_here=true
	for p in c.game.players.values():
		if not present_body(p) or p.perch.active() or p.lift_riding: continue
		var delta=p.global_position-at
		if absf(delta.x)>6.5 or absf(delta.z)>1.28 or absf(delta.y)>.62: continue
		nearby=true
		if not on_boards(p,at): continue
		board.append(p)
		if Vector2(p.velocity.x,p.velocity.z).length()>.16: halted_here=false
	if not nearby:
		still=-1.
		if not shared.is_empty():
			if away<0.: away=now
			if now-away>2.9:
				off=shared.stop>=0.
				shared={}
		return
	away=-1.
	if shared.is_empty(): shared={"at":now,"stop":-1.,"center":0.,"side":0,"tap":-1.}
	if shared.stop<0.:
		if board.is_empty() or not halted_here:
			still=-1.
			return
		if still<0.: still=now
		if now-still>.73 and now-shared.at>1.25:
			shared.stop=now
			shared.center=clampf(board.front().global_position.x-at.x,-2.12,2.12)
		return
	var delay=now-shared.stop
	if delay>9.26:
		shared={}
		off=true
		return
	if delay<BRAKE*.78 or shared.side!=0 or delay>6.71: return
	# Whoever looks through a door first determines which side opens.
	# No movement, treatment or grip input is intercepted by this event.
	for p in board:
		for side in [-1,1]:
			var mark=at+Vector3(shared.center,1.33,side*(w.evacuation.route.half_width-.025))
			if not sees(c,p,mark,3.46,.83): continue
			shared.side=side
			shared.tap=now
			remember(w,"tram","浅水桥 · 临时停靠","脚下一共十块木板。脚步一停，"+("左墙" if side>0 else "右墙")+"的砖缝里就开了一扇车门。车里的人没有下来，伸出手摸着同一根栏杆。")
			return

func guide(c,s: Dictionary) -> Array:
	var p=c.game.local_player
	if not present_body(p) or not on_boards(p,c.ORIGIN+c.five_day.evacuation.bridge) or s.side!=0: return []
	if s.stop<0.: return []
	var t=c.public.five_day.event_seconds-s.stop
	if t<.47 or t>6.31: return []
	return ["临时停靠","砖缝后面有人。","想看车门就往侧面看，桥心的灯变白再走"]

# The route owns the puddle. Give its existing material a reflection for
# exactly as long as the stage is visible, even if the party walks away.
func release_water():
	if water: water.set_shader_parameter("passing",Vector4.ZERO)

func sync_walls():
	var showing=is_visible_in_tree()
	if not showing: release_water()
	for row in walls:
		if not is_instance_valid(row.mesh): continue
		if showing:
			row.mesh.material_overlay=row.paint
		elif row.mesh.material_overlay==row.paint:
			row.mesh.material_overlay=row.previous

func retire():
	hide()
	sync_walls()
	walls.clear()
	water=null

# A single car repeats every seven metres. Seven copies per bust alternate
# down the front row. No per-passenger scripts, physics or camera passes.
func front_row(wall: Node3D,parts: Dictionary,side: int) -> ShaderMaterial:
	var glass=ShaderMaterial.new()
	glass.shader=Press
	glass.set_shader_parameter("moisture",Mist)
	for kind in 3:
		var group=MultiMesh.new()
		group.transform_format=MultiMesh.TRANSFORM_3D
		group.use_custom_data=true
		group.mesh=parts["Window"+str(kind)]
		group.instance_count=7
		group.custom_aabb=AABB(Vector3(-3.012,0.,-.01),Vector3(6.024,2.31,.06))
		for j in 7:
			var seat=3*j+kind
			var seed=seat+side*17
			group.set_instance_transform(j,Transform3D.IDENTITY)
			group.set_instance_custom_data(j,Color(seat/20.,fposmod(seed*.618,1.),fposmod(seed*.461,1.),fposmod(seed*.353,1.)))
		var rank=MultiMeshInstance3D.new()
		rank.name="Passengers"+str(kind)
		rank.multimesh=group
		rank.material_override=glass
		rank.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rank.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		rank.set_meta("optical_only",true)
		wall.add_child(rank)
	return glass

func mount(w):
	position=w.evacuation.bridge
	water=w.evacuation.route.water_surface
	var lamp=Fit.new()
	var width=w.evacuation.route.half_width
	var gallery=w.c.map.get_node("Underground/CompactV8Passages/metro-service_1" if w.evacuation.Space.active(w.c) else "Underground/MetroLayoutStudy/ServiceGallery")
	var parts=Cast.reflections()
	for j in 2:
		var side=2*j-1
		var wall=branch(self,Vector3(0.,0.,side*width))
		if side>0: wall.rotation.y=PI
		var paint=ShaderMaterial.new()
		paint.shader=Passing
		paint.set_shader_parameter("moisture",Mist)
		paint.set_shader_parameter("oxidation",preload("res://assets/fieldwork/old_zinc.png"))
		paint.set_shader_parameter("wall_origin",wall.global_position)
		# Include authored cuts and renamed/prepared walls. Pick by the actual
		# face, not the generated name, and never draw a second wall or frame.
		for part in gallery.get_children():
			if not part is MeshInstance3D or not part.mesh: continue
			var bounds=wall.global_transform.affine_inverse()*part.global_transform*part.get_aabb()
			if bounds.size.z>.23 or bounds.size.y<2. or absf(bounds.end.z)>.025: continue
			if bounds.end.x< -4.4 or bounds.position.x>4.4: continue
			walls.append({"mesh":part,"paint":paint,"previous":part.material_overlay})
		faces.append([paint,front_row(wall,parts,side)])
		for material in faces[j]:
			material.set_shader_parameter("inward",float(-side))
			material.set_shader_parameter("tile_origin",Vector2(position.x-11.485,position.y+10.07639))
		var lamp_base=lamp.light(wall,Vector3(0.,1.28,.42),Color("ff9c52") if j else Color("749ed6"),.0,2.04)
		lamp_base.shadow_enabled=false
		lamp_base.light_cull_mask=1
		spots.append(lamp_base)
		for i in 4:
			var arm=Hand.new()
			wall.add_child(arm)
			arm.flesh.set_shader_parameter("ambient",.57)
			arm.flesh.set_shader_parameter("cuff",-.29)
			arm.flesh.set_shader_parameter("stain",Color("a3ad94"))
			arm.scale=Vector3(-1. if i%2 else 1.,1.,1.)*(1.38+.13*(i%3))
			# Soaked uniform sleeves vanish into the dark between faces,
			# even at the longest reach. Four different wristband numbers.
			var cloth=Cast.part(arm,"Cuff"+str(i+1),Vector3.ZERO,parts)
			cloth.name="WornCuff"
			Cast.pose(cloth,0.,0.,.233,.64)
			wrists.append(arm)
	lamp.free()
	visibility_changed.connect(sync_walls)
	sync_walls()

# Cubic brake spends its velocity before the alignment point. At the stop
# a door seam, not a window, stands opposite the resident.
static func scroll(s,elapsed: float,base: float,center: float) -> float:
	if s.stop<0.: return fposmod(base,7.)
	var roll=RUN*(s.stop-s.at)
	var rest=roundf((roll+RUN*BRAKE*.5-center)/7.)*7.+center
	if rest-roll<1.05: rest+=7.
	var x=clampf(elapsed/BRAKE,0.,1.)
	var stamp=lerpf(roll,rest,x*x*(3.-2.*x))+RUN*BRAKE*x*(1.-x)*(1.-x)
	var leave=maxf(0.,elapsed-7.28)
	stamp+=leave*leave*1.21
	return fposmod(stamp+3.5,7.)-3.5

func sample(w,s: Dictionary,_dt: float):
	var t=time-s.at
	var stop=time-s.stop if s.stop>=0. else -1.
	var knock=time-s.tap if s.tap>=0. else -1.
	var ramp=smoothstep(.0,1.15,t)*(1.-smoothstep(8.23,9.25,stop))
	var still_here=smoothstep(.37,1.63,stop)*(1.-smoothstep(7.04,7.71,stop))
	var gap=smoothstep(.11,.59,knock)*(1.-smoothstep(6.91,7.25,stop))
	var flash=sin(2.5*t)+sin(13.42*t)*.24
	var passing=Vector4(0.,0.,ramp,gap*s.side)
	for j in 2:
		var side=j*2-1
		var offset=-side*s.center
		var open=gap if s.side==side else 0.
		var across=scroll(s,stop,t*RUN,offset)
		passing[j]=across
		for material in faces[j]:
			material.set_shader_parameter("carriage",Vector4(t,across,open,still_here))
			material.set_shader_parameter("aperture",Vector3(ramp,offset,flash))
		var lamp=spots[j]
		lamp.position.x=clampf(across,-2.86,2.86)
		lamp.light_energy=ramp*(.44+.079*flash+.32*open)
		for i in 4:
			var arm=wrists[j*4+i]
			arm.visible=open>.12
			if not arm.visible: continue
			var rise=smoothstep(.26+.112*i,.84+.18*i,knock)*open
			var position_x=offset+(i-1.5)*.19
			var y=[1.52,1.076,.964,1.254][i]
			var reach=1.-smoothstep(6.29,6.94,stop)
			arm.position=Vector3(position_x,y+.026*sin(time*5.+i),-.39+rise*(w.evacuation.route.half_width-.55+.12*reach))
			arm.rotation=Vector3(1.71+.28*rise+.095*sin(i+time*2.13),.12*(i-1.5),.47*sin(i*11.1))
			arm.reach(time+.57*i,.09+.61*rise+.08*sin(time*3.+i),.91,.25 if i!=0 else 1.)
	if water: water.set_shader_parameter("passing",passing)
	if last!=s.at:
		last=s.at
		rolling=-1
		halted=false
		departed=false
	if stop<.3:
		var phase=floori(t/3.94)
		if rolling!=phase:
			rolling=phase
			if phase<3 or phase%3==0: w.c.game.sound.spatial("other_commute",global_position+Vector3(1.,.71,.0),-20)
	if not halted and stop>.33:
		if stop<.77: w.c.game.sound.spatial("other_station",global_position+Vector3(s.center,1.33,0.),-17)
		halted=true
	if not departed and knock>.06:
		if knock<.52: w.c.game.sound.spatial("other_release",global_position+Vector3(s.center,1.19,s.side*.89),-16)
		departed=true
