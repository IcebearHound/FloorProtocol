extends Node3D
## The seven beats start at the same wall clock on both paths. The player
## is free to watch the needle, follow the sound, or walk out altogether.
## Only the escapement is private. The two time hands belong to HomeMemory.
const Foley=preload("res://scripts/campaign/hall_foley.gd")
const Experience=preload("res://scripts/campaign/five_day_experience.gd")
const Boarding=preload("res://scripts/campaign/five_day_boarding.gd")
const Voice=preload("res://scripts/dialogue/qwen_voice.gd")
const FILM=preload("res://shaders/east_condensation.gdshader")
const PLASTER=preload("res://shaders/clock_plaster.gdshader")
const Guest=preload("res://scripts/campaign/rain_guest.gd")
const Palm=preload("res://assets/fieldwork/behind_glass.png")
const Visitor=preload("res://scripts/campaign/listener_puppet.gd")
# Keep even the shortest two steps more than the director's .1 s cap
# apart. A slow frame must not swallow a detent on the way back.
const RETURN=[7.15,7.286,7.405,7.513,7.615,7.72,7.837]
enum {NONE, CLOCK, PANE}
var c
var room
var air: Foley
var dial: Vector3
var wall: MeshInstance3D
var case_shadow: ShaderMaterial
var glass: MeshInstance3D
var visitor: Visitor
var film: ShaderMaterial
var time=0.
var focus=0.
var subject=NONE
var episode=""
var stop_at=-1
var encountered=false
var side=1.
var recognition=-1.
var gaze=0.
var returned=0
var beam=0.
var window_beam=0.

static func receiver(parent: Node3D,label: String,size: Vector2,shader: Shader) -> MeshInstance3D:
	var surface=MeshInstance3D.new()
	surface.name=label
	Guest.optical(surface)
	var patch=QuadMesh.new()
	patch.size=size
	surface.mesh=patch
	var coat=ShaderMaterial.new()
	coat.shader=shader
	coat.render_priority=3
	if shader==FILM:
		coat.set_shader_parameter("salt",Palm)
		coat.set_shader_parameter("grain",Guest.Grain)
	surface.material_override=coat
	surface.hide()
	parent.add_child(surface)
	return surface

# GLES also links the *empty* view through the east glass on the first
# shoulder turn. Cover the turn in one small, wide draw under the existing
# arrival curtain. No live camera change, encounter state or extra wait.
static func prepare(camera: Camera3D,home):
	if not is_instance_valid(home) or not is_instance_valid(home.second_hand): return
	var view=SubViewport.new()
	view.name="DiningRoomTurn"
	view.size=Vector2i(368,160)
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	view.use_occlusion_culling=camera.get_viewport().use_occlusion_culling
	view.positional_shadow_atlas_size=256
	view.world_3d=camera.get_world_3d()
	var lens=Camera3D.new()
	lens.environment=camera.environment
	lens.near=camera.near; lens.far=camera.far; lens.cull_mask=camera.cull_mask
	lens.fov=102.
	var face: Transform3D=home.second_hand.get_parent().global_transform
	lens.transform=face.translated_local(Vector3(-.17,-.23,1.32))
	lens.rotate_object_local(Vector3.UP,PI-.42)
	lens.rotate_object_local(Vector3.RIGHT,.135)
	view.add_child(lens)
	var sample=Visitor.new()
	lens.add_child(sample)
	sample.scale=Vector3.ONE*.068; sample.position=Vector3(0,.016,-.38); sample.show()
	for shader in [FILM,PLASTER]:
		var patch=receiver(sample,"Sample",Vector2.ONE,shader)
		patch.position.x=1. if shader==FILM else -1.
		patch.show()
	camera.add_child(view)
	RenderingServer.frame_post_draw.connect(view.queue_free,CONNECT_ONE_SHOT)

func fit(chapter):
	name="BorrowedSeconds"
	c=chapter
	room=c.home_lighting.memory
	dial=room.second_hand.to_global(Vector3.BACK*.025)
	time=c.public.five_day.elapsed
	air=Foley.new()
	add_child(air)
	air.fit(c.Layout.house_node(c,"HouseA"),dial)
	wall=receiver(self,"Plaster",Vector2(1.07,1.404),PLASTER)
	wall.global_transform=room.second_hand.get_parent().global_transform.translated_local(Vector3(0,.516,.003))
	case_shadow=wall.material_override.duplicate()
	case_shadow.set_shader_parameter("on_rim",true)
	# This surveyed mesh spans three openings. Use the right half of
	# the centre one, just inside the pane and behind the real mullions.
	var row=Boarding.WINDOWS.east
	var window=c.map.get_node("Buildings/A02/"+row[0])
	var box=window.global_transform*window.mesh.get_aabb()
	var inward: Vector3=row[1]
	var right=Vector3.UP.cross(inward)
	var center=box.get_center()+inward*(absf(box.size.dot(inward))*.5+.007)
	center+=right*absf(box.size.dot(right))*.099+Vector3.UP*.12
	glass=receiver(self,"Breath",Vector2(.93,1.86),FILM)
	film=glass.material_override
	glass.global_transform=Transform3D(Basis(right,Vector3.UP,inward),center)
	normal()

func normal():
	var beat=floori(time)
	room.set_seconds(beat,beat)

func cancel():
	air.silence()
	release()

func release():
	focus=0.
	if stop_at<0: return
	stop_at=-1
	beam=0.; window_beam=0.
	glass.hide()
	wall.hide()
	if is_instance_valid(room):
		for band in room.bezel: band.material_overlay=null
		room.enamel.set_shader_parameter("touch",Vector3.ZERO)
		room.enamel.set_shader_parameter("flex",Vector4.ZERO)
		room.enamel.set_shader_parameter("separation",0.)
		normal()

func _exit_tree():
	if air: cancel()

func studying(p) -> int:
	if Vector2(p.velocity.x,p.velocity.z).length()>.34: return NONE
	var camera: Camera3D=p.camera
	var toward=dial-camera.global_position
	var d=toward.length()
	var facing=-camera.global_basis.z
	if air.clear and d>=.38 and d<=3.75 and toward.dot(room.second_hand.global_basis.z)<-.61*d:
		var precision=clampf(.29/d,.117,.265)
		if facing.dot(toward)>cos(precision)*d and camera.is_position_in_frustum(dial): return CLOCK
	# Either end of the sound path can be discovered first. Do not
	# compete with a resident deliberately working the shutters.
	if episode=="D4-02": return NONE
	var point=glass.to_global(Vector3.BACK*.085)
	var window=point-camera.global_position
	var reach=window.length()
	if reach<1.14 or reach>4.35 or window.dot(glass.global_basis.z)>-.74*reach: return NONE
	if facing.dot(window)>.979*reach and camera.is_position_in_frustum(point) and c.game.clear_line(camera.global_position,point): return PANE
	return NONE

func quiet(f: Dictionary) -> bool:
	if f.event=="D1-01":
		if f.done.has("ask"): return false
	elif f.event=="D1-05" or not preload("res://scripts/campaign/rain_score.gd").eligible(f):
		return false
	if not c.five_day.exchange.line().is_empty() or not Experience.undisturbed(c.public): return false
	var prank=c.paper_ghost.current(c)
	if not prank.is_empty() and c.game.local_player.peer_id in [prank.actor,prank.mark]: return false
	if c.game.sound.music_duck_left>0. or Voice.active_players>0: return false
	var east=c.five_day.preparation.boarding.boards.get("east")
	return is_instance_valid(east) and not east.secured and east.last<=.01 and not room.screens.get("east",false)

func observe(p,f: Dictionary,dt: float):
	var looking=studying(p)
	if looking!=subject:
		subject=looking
		focus=0.
	if looking==NONE: return
	if not quiet(f):
		focus=0.
		return
	focus+=dt*(1.+.52*p.study.phase)
	if focus<(1.85 if looking==CLOCK else 2.62): return
	# Meet the spindle on the last *audible* ordinary tick. Keep the
	# advancing shadow on the clear side of the fingers at any minute.
	stop_at=floori(time)+2
	side=1. if sin((stop_at+3.5)*TAU/60.)>=0. else -1.
	recognition=-1.; gaze=0.; returned=0
	for band in room.bezel: band.material_overlay=case_shadow
	if not visitor:
		visitor=Visitor.new()
		glass.add_child(visitor)

func listen_back(p,t: float,dt: float):
	glass.visible=t>-.64 and t<11.7
	if not glass.visible: return
	var eye=p.camera.global_position
	var at=glass.to_global(Vector3(-.04,.025,.086))
	if recognition<0. and t>.64 and t<6.45:
		var to=at-eye
		var looking=to.dot(-p.camera.global_basis.z)>(.86 if p.shoulder.amount>.94 else .942)*to.length()
		if looking and p.camera.is_position_in_frustum(at) and c.game.clear_line(eye,at):
			gaze+=dt
			if gaze>=.19: recognition=t
		else: gaze=0.
	var seen=t-recognition if recognition>=0. else 0.
	var away=maxf(smoothstep(6.38,7.68,t),smoothstep(1.23,2.48,seen))
	var decay=1.-smoothstep(8.3,11.7,t)
	window_beam=move_toward(window_beam,1. if Guest.lit(c,p,at,.183) else 0.,dt*3.6)
	var watch=smoothstep(.05,.96,seen)
	if away<1.: hang(eye,t,watch,away)
	else: visitor.hide()
	film.set_shader_parameter("sky",room.sky_in_glass)
	film.set_shader_parameter("beam",window_beam)
	film.set_shader_parameter("mouth",Vector2(-.047,.108))
	film.set_shader_parameter("press",Vector2(.184,-.065))
	film.set_shader_parameter("age",t)
	film.set_shader_parameter("away",away)
	film.set_shader_parameter("wet",smoothstep(.94,2.37,t)*decay)
	# Someone watching the glass cannot also see the needle catch up.
	# Both trails obey gravity at first. Only the one under the index
	# goes back into its fingerprint, one movement per real detent.
	var rewind=float(returned)
	if returned>0: rewind-=1.-smoothstep(0.,.077,t-RETURN[returned-1])
	var index=.213*smoothstep(3.06,7.12,t)*(1.-rewind/RETURN.size())
	var ring=.154*smoothstep(4.31,10.87,t)
	film.set_shader_parameter("trails",Vector2(index,ring))

func hang(eye: Vector3,t: float,watch: float,away: float):
	# The sleeve and face are outside the window. Only the print stays
	# fixed to the pane. Leave the hand there a little longer than the head.
	var lift=1.-smoothstep(-.63,1.31,t)+away
	var click=smoothstep(.0,.049,fposmod(t,1.))*(1.-smoothstep(.055,.27,fposmod(t,1.)))
	var offset=Vector3(-.044,.019+1.62*lift+.007*sin(2.47*t),-.248-.142*lift)
	var pose=glass.global_transform.translated_local(offset).scaled_local(Vector3.ONE*1.1)
	var glance=pose*Vector3(.71,-.22,1.06)
	var roll=-.47+.59*watch+.04*sin(1.82*t)
	visitor.hang(pose,glance.lerp(eye,watch),t,roll,watch,.04+.052*click,window_beam,away,.57)
	visitor.grasp(0,Vector3(-.195,.235+.039*sin(1.8*t),.031),.6,-.23,.04)
	var delay=.15*sin(PI*away)
	visitor.grasp(1,Vector3(.21,-.036-delay,.12-.087*away),.083+.16*click+.52*away,.103,-.15)

func borrow(beat: int):
	# The first tick is by the case. It crosses the joists off-axis,
	# then stops against the window. Turning cannot drag it round.
	var along=beat/7.
	var at=dial.lerp(glass.global_position,along)
	at+=Vector3.UP*(1.17*sin(PI*along))+glass.global_basis.x*(.91*sin(TAU*along))
	var gain=lerpf(-18.,-10.,along)
	air.click(stop_at+beat,at,gain,1.-.23*along)
	if beat in [3,6]: c.game.sound.mark_spatial_cue("stray_tick",at,gain)

func counting(t: float) -> Vector4:
	# The index stays on the pin. Count in from the little finger to
	# the thumb and back. Each bent knuckle lets go on its own click.
	var beat=floori(t+.4)
	var flex=Vector4.ZERO
	if beat>=1 and beat<=7:
		var phase=t-beat
		flex[absi(beat-4)]=smoothstep(-.37,-.012,phase)*(1.-smoothstep(.0,.19,phase))
	return flex

func show_loss(p,t: float,dt: float):
	if t>=0.: encountered=true
	# Even a glance completed just before a tick leaves one whole
	# second for the first shadow to enter the plaster from zero.
	var hold=smoothstep(-1.,-.09,t)*(1.-smoothstep(6.99,7.64,t))
	var crook=1.-smoothstep(-.72,.05,t)+.53*smoothstep(7.,7.26,t)
	var touch=Vector3(hold,crook,side)
	var flex=counting(t)
	var pressure=smoothstep(-1.,-.35,t)*(1.-smoothstep(6.91,7.89,t))
	wall.visible=pressure>.0
	if wall.visible:
		beam=move_toward(beam,1. if Guest.lit(c,p,dial,.137) else 0.,dt*3.6)
		pressure*=1.-.82*beam
	for surface in [room.enamel,case_shadow,wall.material_override]:
		surface.set_shader_parameter("touch",touch)
		surface.set_shader_parameter("flex",flex)
		if surface!=room.enamel: surface.set_shader_parameter("pressure",pressure)
	room.enamel.set_shader_parameter("separation",smoothstep(.23,1.63,t)*(1.-smoothstep(7.03,7.83,t)))
	var paid=returned
	while returned<RETURN.size() and t>=RETURN[returned]: returned+=1
	if returned>paid: air.click(stop_at+returned,dial,-23.+.67*returned,.91+.032*returned)
	listen_back(p,t,dt)
	if t-dt<1.37 and t>=1.37:
		air.wood(dial.lerp(glass.global_position,.52)+Vector3.UP*1.21)
	if t<0. or t>=8.:
		normal()
		return
	room.set_seconds(stop_at+returned,floori(time))

func advance(p,f: Dictionary,dt: float,free: bool,rested: bool):
	var prior=floori(time)
	time+=dt
	var beat=floori(time)
	if stop_at<0 and prior!=beat: normal()
	if not free or episode!=f.get("event",""):
		cancel()
		episode=f.get("event","")
		return
	var eye=p.camera.global_position
	if absf(eye.y-dial.y)>1.61 or eye.distance_squared_to(dial)>49. or not c.Layout.contains_home(c,p.global_position,"HouseA"):
		cancel()
		return
	# A chase elsewhere may veto a new sighting. It must not switch off
	# an ordinary fan or give a nearby player an extra enemy detector.
	if stop_at>=0 and (not rested or not quiet(f)):
		cancel()
		return
	var t=time-stop_at
	var absence=0.
	if stop_at>=0 and t>=11.7: release()
	if stop_at>=0:
		absence=smoothstep(-1.6,.77,t)*(1.-smoothstep(6.92,9.67,t))
		c.game.sound.hold_breath(absence)
	air.breathe(c.game,eye,dial,dt,absence)
	if beat!=prior:
		if stop_at>=0 and beat>stop_at and beat<=stop_at+7:
			borrow(beat-stop_at)
		elif air.clear or eye.distance_squared_to(dial)<12.:
			air.click(beat,dial,-21. if air.clear else -34.,.93)
	if stop_at>=0: show_loss(p,t,dt)
	elif rested and not encountered: observe(p,f,dt)
	else: focus=0.
