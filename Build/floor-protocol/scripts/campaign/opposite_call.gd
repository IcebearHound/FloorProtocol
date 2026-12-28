extends Node3D
## A signal in the room across the lane. Only the local eye can answer it.
## No story flag, extra item, forced camera turn or change to the power grid.
const Experience=preload("res://scripts/campaign/five_day_experience.gd")
const Voice=preload("res://scripts/dialogue/qwen_voice.gd")
const PANE=preload("res://assets/audio/field/locker_tap.wav")
const FRAME=preload("res://assets/audio/field/door_knock.wav")
const GLASS=[1.42,2.41]
const WOOD=[.0,1.24,2.59]
const ROOM=[Vector2(903.,406.),Vector2(1282.,355.),Vector2(1707.,303.)]
const FACE=Vector3(-7.913,5.414,-1.141)
enum {IDLE,ARRIVING,RETURNING,ASHORE,WAIT_FOR_TURN}
var c
var west
var lane
var panes: Node3D
var at: Vector3
var print_face: MeshInstance3D
var voice: AudioStreamPlayer3D
var timber: AudioStreamPlayer3D
var phase=IDLE
var time=0.
var held=0.
var light=0.
var missed=0.
var beat=0
var responded=false
var caption=""
var seen=0.
var unlocked=false

func source(label,clip,reach: float,limit: float) -> AudioStreamPlayer3D:
	var speaker=AudioStreamPlayer3D.new()
	speaker.name=label
	speaker.bus=&"SFX"
	speaker.stream=clip
	speaker.unit_size=reach
	speaker.max_distance=limit
	speaker.max_db=-4.
	speaker.volume_db=-80.
	add_child(speaker)
	return speaker

func fit(chapter):
	name="OppositeCall"
	c=chapter
	var home=c.home_lighting.memory
	west=home.lodgings
	lane=home.street
	panes=c.five_day.window.pane_parts
	print_face=lane.get_node("LanternPrint")
	at=west.to_global(FACE)
	voice=source("Weft",PANE,11.,53.)
	timber=source("Frame",FRAME,2.34,12.)
	voice.global_position=at+Vector3(0,0,.24)
	voice.attenuation_filter_cutoff_hz=4100.
	voice.attenuation_filter_db=-12.

func hush():
	for s in [voice,timber]:
		if s.volume_db<=-80.: continue
		s.volume_db=-80.
		s.stop()

func clear():
	hush()
	if is_instance_valid(west): west.answer(1. if west.lit else 0.,0.,0.,0.)
	if is_instance_valid(lane): lane.block.set_shader_parameter("shore",Vector3.ZERO)

func _exit_tree():
	if voice: clear()

func looking(p) -> bool:
	var eye=p.camera.global_position
	var d=at-eye
	if d.length_squared()>691.69 or d.length_squared()<8. or d.x<.61*d.length(): return false
	if -p.camera.global_basis.z.dot(d)<.994*d.length() or not p.camera.is_position_in_frustum(at): return false
	# Glass is solid to a body, not to an eye. Only skip the specific bay
	# hit, then test the same segment again. Never exempt the whole house.
	var q=PhysicsRayQueryParameters3D.create(eye,at,9)
	var space=c.game.get_world_3d().direct_space_state
	var hit=space.intersect_ray(q)
	if hit.is_empty(): return true
	if not is_instance_valid(panes) or not panes.is_ancestor_of(hit.collider): return false
	if c.home_lighting.memory.screens.get("east",false): return false
	q.exclude=[hit.rid]
	return space.intersect_ray(q).is_empty()

func seeing_print(p) -> bool:
	var goal=print_face.to_global(Vector3(.395,.06,.085))
	var d=goal-p.camera.global_position
	if d.length_squared()>23.04 or d.dot(print_face.global_basis.z)>-.34*d.length(): return false
	return -p.camera.global_basis.z.dot(d)>.932*d.length() and c.game.clear_line(p.camera.global_position,goal)

func tap(i: int):
	voice.pitch_scale=.91 if i==0 else .74
	voice.volume_db=-7.5 if i==0 else -6.
	voice.play()

func knock(i: int):
	var uv=ROOM[i]/Vector2(2021.,778.)
	timber.global_position=print_face.to_global(Vector3((uv.x-.5)*2.2,(.5-uv.y)*.847,.04))
	timber.pitch_scale=[1.18,1.,.79][i]
	timber.volume_db=[-13.,-12.,-9.][i]
	timber.play()

func begin_paper():
	west.answer(0.,0.,0.,0.)
	phase=ASHORE
	seen=0.
	beat=0
	time=0.
	caption="对面灭了灯。客厅那幅画上，\n第一扇窗从前是亮的吗？"
	lane.block.set_shader_parameter("shore",Vector3(.6,0,0))
	knock(0)

func on_paper(p,dt: float):
	if unlocked: return
	if not seeing_print(p):
		seen=0.
		return
	seen+=dt
	if seen<.25: return
	time+=dt
	if beat+1<WOOD.size() and time>=WOOD[beat+1]:
		beat+=1
		knock(beat)
	var travel=time-WOOD[beat]
	lane.block.set_shader_parameter("shore",Vector3(1.,beat,smoothstep(.036,.816,travel)))
	if beat==2 and travel>1.03:
		caption="她从画里第一扇窗，走到了第三扇。\n她一直没把手放下来。"
		unlocked=true

func listen(p,dt: float,watch: bool):
	time+=dt
	missed=.0 if watch else missed+dt
	if missed>.53:
		west.answer(1.,0.,0.,0.)
		phase=WAIT_FOR_TURN
		time=0.
		return
	var walk=smoothstep(.0,1.32,time)
	var knock_wave=0.
	if beat<2 and time>=GLASS[beat]:
		tap(beat)
		beat+=1
	for t in GLASS: knock_wave+=smoothstep(t-.18,t,time)*(1.-smoothstep(t+.033,t+.303,time))
	var lean=smoothstep(.95,1.16,time)*(.41*sin(time*2.32)+.42)
	if beat==2 and watch:
		# We can see the sender's bulb, not a projected beam reaching a
		# wall 19 m away. The actual held light must have finished rising.
		var on=p.effective_flashlight() and is_instance_valid(p.lamp) and p.lamp.visible
		light=light+dt if on else 0.
		if light>.26 and time>2.98:
			responded=true
			phase=RETURNING
			time=0.
	var back=smoothstep(5.98,7.14,time) if not responded else 0.
	west.answer(1.-.774*knock_wave,walk*(1.-back),knock_wave,lean)
	if back>=1.:
		phase=WAIT_FOR_TURN
		time=0.

func advance(p,dt: float,free: bool,ready: bool):
	if not free or not Experience.undisturbed(c.public):
		hush()
		held=0.
		if phase==ARRIVING:
			west.answer(1.,0.,0.,0.)
			phase=WAIT_FOR_TURN
			time=0.
		return
	if Voice.active_players>0 or not c.five_day.exchange.line().is_empty() or c.game.sound.music_duck_left>0.: return
	if phase==ASHORE:
		on_paper(p,dt)
		return
	if phase==RETURNING:
		time+=dt
		var dim=smoothstep(.49,.786,time)
		west.answer(1.-dim,1.,.0,.71*(1.-dim))
		if time>1.265: begin_paper()
		return
	var watch=looking(p)
	if phase==WAIT_FOR_TURN:
		if not watch: time+=dt
		if time>1.34: phase=IDLE
		return
	if phase==ARRIVING:
		c.game.sound.hold_breath(.29)
		listen(p,dt,watch)
		return
	var still=Vector2(p.velocity.x,p.velocity.z).length()<.55
	held=held+dt if watch and still and ready else .0
	if held>=lerpf(.93,.39,p.study.phase):
		phase=ARRIVING
		beat=0
		missed=0.
		light=0.
		held=0.
		time=0.
