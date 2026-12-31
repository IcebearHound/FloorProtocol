extends RefCounted
## Hands are rendered in their own World3D so they can't clip through the
## level. Reconstruct the local incident light there using the two existing
## lamps. Only resample nearby world lights; never copy the screen or render
## an extra camera. Turning the view still changes light direction each frame.
const SOURCES=&"district_hand_sources"
var fill: DirectionalLight3D
var rim: DirectionalLight3D
var ambient: Environment
var active=false
var remaining=0.
var direction=Vector3.UP
var incident: Vector3
var tint: Color
var intensity: float
var indirect: float
var reflected=0.
var bedside_fill=false

func setup(main: DirectionalLight3D,edge: DirectionalLight3D,settings: Environment):
	fill=main; rim=edge; ambient=settings

static func register(lamp: Light3D,map: Node3D):
	if not (lamp is OmniLight3D or lamp is SpotLight3D): return
	if lamp.get_parent() is DirectionalLight3D or not map.is_ancestor_of(lamp): return
	lamp.add_to_group(SOURCES)

func receive(toward: Vector3,color: Color,energy: float):
	intensity+=energy
	incident+=toward*energy
	tint=tint.lerp(color,energy/intensity)

func local_light(lamp: Light3D,point: Vector3,space: PhysicsDirectSpaceState3D):
	if lamp.light_energy<=0. or not lamp.is_visible_in_tree(): return
	var offset=lamp.global_position-point
	var radius=lamp.spot_range if lamp is SpotLight3D else lamp.omni_range
	var d2=offset.length_squared()
	if d2>=radius*radius or d2<.0001: return
	var toward=offset/sqrt(d2)
	var fade=1.-pow(d2/(radius*radius),2.)
	var weight=lamp.light_energy*fade*fade/(1.+d2*.42)
	if lamp is SpotLight3D:
		var edge=cos(deg_to_rad(lamp.spot_angle))
		var cone=(lamp.global_basis.z.dot(toward)-edge)/maxf(.001,1.-edge)
		if cone<=0.: return
		weight*=pow(cone,lamp.spot_angle_attenuation)
	if weight<.008: return
	# Stop short of the fitting itself. A lamp on the next floor or on
	# the opposite side of a closed door cannot warm the player's palm.
	var ray=PhysicsRayQueryParameters3D.create(point,lamp.global_position-toward*.12,9)
	if not space.intersect_ray(ray).is_empty(): return
	receive(toward,lamp.light_color,weight*1.56)
	indirect+=weight*.26

func sample(player,chapter):
	var house=chapter.home_lighting
	var sun=house.receivers.sun
	var point=player.camera.global_position
	var inside=house.receivers.sheltered(point)
	var space=player.get_world_3d().direct_space_state
	var night=chapter.neighborhood_environment.last_night
	var daylight=not night and point.y>-.9
	tint=Color("c3d6eb") if daylight else Color("86aadb")
	intensity=.14 if daylight else .05
	indirect=.14 if daylight else .034
	incident=Vector3(-.5,.8,.32)*intensity
	if not inside and point.y>-.9 and sun.is_visible_in_tree() and sun.light_energy>0.:
		var toward=sun.global_basis.z.normalized()
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(point,point+toward*65.,9)).is_empty():
			receive(toward,sun.light_color,sun.light_energy*1.54)
	for lamp in player.get_tree().get_nodes_in_group(SOURCES):
		if not lamp.light_cull_mask & (house.LAYER if inside else 1): continue
		local_light(lamp,point,space)
	for peer in player.game.players.values():
		if peer!=player and is_instance_valid(peer.lamp): local_light(peer.lamp,point,space)
	# Only a nearby surface returns much light to the knuckles. Sample the
	# physical lens, so pointing out into the street doesn't light the arm.
	reflected=0.
	if player.lamp.visible:
		var lens=player.lamp.global_position
		var axis=player.lamp.global_basis.z
		var hit=space.intersect_ray(PhysicsRayQueryParameters3D.create(lens,lens-axis*6.,9))
		if not hit.is_empty():
			reflected=(1.-smoothstep(.6,6.,lens.distance_to(hit.position)))*maxf(.28,hit.normal.dot(axis))

func update(player,chapter,delta: float,shown: bool) -> bool:
	if not is_instance_valid(chapter) or not chapter.active or not is_instance_valid(chapter.home_lighting.receivers):
		if active:
			fill.rotation_degrees=Vector3(-32,-28,0); fill.light_color=Color("d3ccbb")
			rim.rotation_degrees=Vector3(12,155,0)
			rim.light_color=Color("738b9b"); rim.light_energy=.3
			ambient.ambient_light_color=Color("8b969c"); ambient.ambient_light_energy=.24
			active=false; remaining=0.
		return false
	if not shown:
		remaining=-1.
		return true
	# The protected arm is lit in the room, but the left palm is in a
	# separate viewport. Bring that same near light into the existing pair
	# of lamps only for this patient's reach, including the first frame.
	var lamp: OmniLight3D
	if player.arm_motion.contact.left_on_fitting():
		var f=chapter.public.get("five_day",{})
		if f.get("event","")=="D5-07" and int(f.get("injury",{}).get("actor",0))==player.peer_id:
			lamp=chapter.five_day.wound_visuals.view_light
	if bedside_fill!=is_instance_valid(lamp):
		bedside_fill=is_instance_valid(lamp)
		remaining=-1.
	var blend=1.-exp(-delta*12.) if active and remaining>=0. else 1.
	remaining-=delta
	if remaining<=0.:
		sample(player,chapter)
		if bedside_fill:
			var energy=clampf(lamp.light_energy,.30,.47)
			receive(player.camera.global_basis*Vector3(.23,.26,.94).normalized(),lamp.light_color,energy*1.65)
			indirect=maxf(indirect,.26)
		remaining=.10
	if not active: rim.rotation_degrees=Vector3(-26,-143,0)
	active=true
	direction=direction.lerp(incident.normalized(),blend)
	var key=player.camera.global_basis.inverse()*direction.normalized()
	if key.length_squared()>.01:
		fill.basis=Basis.looking_at(-key,Vector3.BACK if absf(key.y)>.995 else Vector3.UP)
	var beam=player.lamp.visible
	var spill=reflected if beam else 0.
	fill.light_color=fill.light_color.lerp(tint,blend)
	fill.light_energy=lerpf(fill.light_energy,minf(1.15,intensity),blend)
	ambient.ambient_light_color=ambient.ambient_light_color.lerp(Color("829aba").lerp(tint,.42),blend)
	ambient.ambient_light_energy=lerpf(ambient.ambient_light_energy,minf(.31,indirect)+.036*spill,blend)
	# Only actual light returning from the beam catches the forward edges.
	rim.light_color=rim.light_color.lerp(Color("ffe3bd") if beam else Color("84acdb"),blend)
	rim.light_energy=lerpf(rim.light_energy,(.13 if beam else .08)+.17*spill+minf(.15,indirect*.72),blend)
	return true
