extends RefCounted
## One occluded light, always at the actual lens. Never repaint a wall in
## screen space: a door leaf, a figure and a shelf can all interrupt the beam.
static var image: ImageTexture
var travel=-1.
var sample_after=0.
var last_switch=-1
var reach=0.

static func reflector() -> Texture2D:
	if image: return image
	# The outer cup and the inner die are separate contributions. Slight
	# scalloping on the shoulder comes from the six anti-roll flats.
	var size=192
	var film=Image.create(size,size,false,Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var uv=(Vector2(x+.5,y+.5)*2.-Vector2.ONE*size)/size
			var r=uv.length()
			var fluted=r*(1.+.014*cos(uv.angle()*6.))
			var hot=exp(-12.*r*r)
			var spill=1.-smoothstep(.18,.96,fluted)
			var edge=exp(-pow((fluted-.425)*19.,2.))
			var power=.50*hot+.50*spill+.055*edge
			film.set_pixel(x,y,Color(1.,.98+.02*hot,.95+.05*hot,power))
	film.generate_mipmaps()
	image=ImageTexture.create_from_image(film)
	return image

static func output(travel_fraction: float,projected: bool) -> float:
	# A blocked lens stays dim. Once clear (about 35 cm), keep enough
	# light to read a dark door up close without bleaching white paint.
	var clear=smoothstep(0.,.014,travel_fraction)
	if not projected: return lerpf(lerpf(.118,.32,clear),1.43,travel_fraction)
	# The reflector absorbs light at the shoulder. Open the iris more
	# gradually through mid-range, where pale materials clip first.
	var aperture=travel_fraction*lerpf(.55,1.,travel_fraction)
	return lerpf(lerpf(.118,.43,clear),2.48,aperture)

static func setup(lamp: SpotLight3D):
	var cookie=RenderingServer.get_current_rendering_method()=="forward_plus"
	lamp.light_color=Color("fff4e3")
	lamp.light_energy=output(1.,cookie)
	lamp.light_specular=.19
	lamp.spot_attenuation=.65
	lamp.spot_angle_attenuation=1.08 if cookie else 3.5
	lamp.shadow_bias=.028
	lamp.shadow_normal_bias=.52
	lamp.shadow_blur=1.28
	if cookie: lamp.light_projector=reflector()

func throw_length(lamp: SpotLight3D) -> float:
	var at=lamp.global_position
	var basis=lamp.global_basis
	var state=lamp.get_world_3d().direct_space_state
	var ray=PhysicsRayQueryParameters3D.create(at,at-basis.z*5.,9)
	var hit=state.intersect_ray(ray)
	var distance=5. if hit.is_empty() else at.distance_to(hit.position)
	if distance<.92: return distance
	# Aiming out of a window often clears the centre ray but leaves a
	# white shutter in the shoulder of the cone. Probe that inner spill,
	# with lower weight than the optical axis, before opening the iris.
	for side in [basis.x,-basis.x,basis.y,-basis.y]:
		ray.to=at+(side*.33-basis.z)*minf(distance,3.1)
		hit=state.intersect_ray(ray)
		if not hit.is_empty(): distance=minf(distance,.46+at.distance_to(hit.position))
	return distance

func follow(player,delta: float,blocked: bool):
	var lamp=player.lamp
	var body=player.held_light
	# F changes the latched switch. Holstering, turning toward a companion
	# or briefly hiding the rig can blank the lamp without moving the latch.
	var switched=int(player.flashlight)
	if body.visible and player.held_item.phase=="ready":
		if last_switch>=0 and last_switch!=switched and is_instance_valid(player.game.campaign) and player.game.campaign.active:
			player.game.sound.effect("switch",-23.,1.08 if switched else .91)
		last_switch=switched
	else: last_switch=-1
	if not lamp.visible:
		travel=-1.
		sample_after=0.
		return
	sample_after-=delta
	if sample_after<=0. or blocked:
		reach=0. if blocked else throw_length(lamp)
		sample_after=.05
	# Brake immediately against a wall. Ride the return spring on release.
	var aim=smoothstep(.08,3.9,reach)
	if travel<0. or aim<travel: travel=aim
	else: travel=lerpf(travel,aim,1.-exp(-delta*9.))
	if absf(travel-aim)<.001: travel=aim
	lamp.light_energy=output(travel,lamp.light_projector!=null)
	lamp.spot_attenuation=lerpf(.11,.65,travel)
	# Keep the original range and angular envelope used by encounters.
	# Only the distribution changes: broad close inspection, tight throw.
	lamp.spot_angle_attenuation=lerpf(.84,1.22,travel) if lamp.light_projector else lerpf(2.6,3.9,travel)
	var band=body.get_node("Focus")
	band.rotation.z=lerpf(-.32,.38,travel)
	band.position.z=-.0028*travel
