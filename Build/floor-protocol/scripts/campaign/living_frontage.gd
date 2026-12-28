extends Node3D
## The blackout lets the house peek at the street. When the resident
## returns to close the blinds the very same panes are looking in.
## The moving bathroom sash and the witness behind the western screen
## keep control of their own hardware. No hit boxes or invisible blockers.
const FILM=preload("res://shaders/living_pane.gdshader")
const ZINC=preload("res://assets/fieldwork/old_zinc.png")
const GLAZE=-.091
var panes={}
var last=0.
var spoken=false
var pulse=-1
var source=""
var rest=0.
var block: ShaderMaterial
var bays=[]
var halted=0.
var breath=-1
var listen_after=0.
var chorus=0.

static func active(f) -> bool:
	if f.get("failed",false): return false
	if f.event=="D1-05":
		return f.done.has("map") and not f.done.has("flashlight") or f.done.has("paper_map") and not f.done.has("store") and f.world.get("rain",{}).get("mode","gone")=="gone"
	if f.event=="D4-02" and f.done.has("pickup") and not f.done.has("windows"):
		var sealed=f.world.get("preparation",{}).get("boarding",{})
		for pane in ["east","north","entry_side","west_front","west","south","north_room"]:
			if not sealed.get(pane,false): return true
	return false

func mount(w):
	name="Facade"
	var lamps=w.c.neighborhood_environment.lamps
	if w.c.public.five_day.event=="D1-05" and lamps:
		block=lamps.flats
		for wall in lamps.towers:
			bays.append(wall.global_transform*wall.get_aabb())
	var family=w.preparation.boarding
	for key in family.WINDOWS:
		var board=family.boards[key]
		var glass=MeshInstance3D.new()
		var slip=QuadMesh.new()
		var width=maxf(.12,board.plank_width-.057)
		var height=maxf(.22,board.height-.043)
		var count=3. if key in ["north","east"] else 1.
		slip.size=Vector2(width,height)
		slip.subdivide_width=39 if count==1. else 101
		slip.subdivide_depth=28
		glass.name="Watching_"+key
		glass.mesh=slip
		glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glass.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
		glass.set_meta("optical_only",true)
		glass.extra_cull_margin=.26
		var film=ShaderMaterial.new()
		film.shader=FILM
		film.render_priority=2
		film.set_shader_parameter("skin",ZINC)
		film.set_shader_parameter("span",slip.size)
		film.set_shader_parameter("sockets",count)
		film.set_shader_parameter("seed",panes.size()*3.345)
		glass.material_override=film
		add_child(glass)
		glass.global_transform=board.global_transform.translated_local(Vector3(0,0,GLAZE))
		panes[key]={"film":film,"glass":glass,"board":board,"count":count,"look":Vector2.ZERO,"open":0.,"level":0.,"jolt":0.,"n":panes.size(),"draw":false}

func blink(c,eye: Dictionary,view: Vector3,t: float,dt: float,early: bool) -> float:
	var board=eye.board
	var glass=eye.glass
	var local=glass.to_local(view)
	var d=local.length()
	var drawing=clampf(board.last,0.,1.)
	if d>24. or board.secured:
		glass.hide()
		eye.level=0.
		return INF
	var peeking=local.z<-.08
	if absf(local.z)<.21:
		glass.hide()
		return INF
	# The first night, a narrow slit opens only for passers-by. It will
	# not stare at the people inside until they bring the equipment home.
	var amount=(.75 if peeking else 0.) if early else 1.
	var close=1.-smoothstep(14.,22.,d)
	var offset=eye.n*.46
	var phase=t*.94-offset
	var swell=pow(.5-.5*cos(phase),1.68)
	var shut=smoothstep(.04,.32,absf(fposmod(phase+.24,TAU)-.24))
	var flinch=1.-smoothstep(.048,.144,absf(fposmod(t+offset,9.3)-2.34))
	var reach=1.-smoothstep(1.3,6.8,d)
	var pull=not early and drawing>.026
	if pull and not eye.draw:
		eye.jolt=1.
		if rest<=0.:
			c.game.sound.spatial("lung_shutter",glass.global_position,-16.)
			rest=.74
	eye.draw=pull
	eye.jolt=move_toward(eye.jolt,0.,dt*1.57)
	var loss=smoothstep(.06,.67,drawing)
	eye.level=move_toward(eye.level,close*amount*(1.-loss),dt*1.7)
	glass.visible=eye.level>.002
	if not glass.visible: return INF
	var slit=(.39+.39*swell if early else .77+.22*reach)*shut*(1.-flinch)
	eye.open=lerpf(eye.open,slit*(1.-smoothstep(.06,.44,drawing)),1.-exp(-dt*27.))
	var look=Vector2(local.x,-local.y)/maxf(.58,absf(local.z))
	look=look.limit_length(.98)
	look.y+=.71*loss
	look+=Vector2(sin(phase*3.),cos(phase*2.05))*.041
	eye.look=eye.look.lerp(look,1.-exp(-dt*12.6))
	eye.film.set_shader_parameter("side",-1. if peeking else 1.)
	eye.film.set_shader_parameter("look",eye.look)
	eye.film.set_shader_parameter("presence",eye.level)
	eye.film.set_shader_parameter("pressure",swell)
	eye.film.set_shader_parameter("age",t)
	eye.film.set_shader_parameter("lid",eye.open)
	eye.film.set_shader_parameter("startle",eye.jolt)
	eye.film.set_shader_parameter("intruder",1.-smoothstep(.86,1.93,d))
	if rest>0. or d>10. or eye.level<.51 or eye.open<.09: return INF
	if not c.game.clear_line(view,glass.global_position+glass.global_basis.z*(.24 if not peeking else -.24)): return INF
	return d

func lower_blinds():
	if block: block.set_shader_parameter("roll_call",Vector3.ZERO)

func closest(view: Vector3) -> Vector3:
	var nearest=Vector3.INF
	var d=INF
	for wall in bays:
		var sill=view.clamp(wall.position,wall.end)
		sill.y=wall.position.y+6.38
		var dist=view.distance_squared_to(sill)
		if dist<d:
			d=dist
			nearest=sill
	return nearest

func roll_call(c,p,view: Vector3,dt: float):
	# All the dark flats take a breath together. If the pedestrian stops,
	# the nearest windows hold it and put their faces against the glass.
	var speed=Vector2(p.velocity.x,p.velocity.z).length()
	var outside=not c.Layout.contains_home(c,view) and not p.hidden and not p.monitor
	chorus=move_toward(chorus,1. if outside else 0.,dt*.92)
	halted=move_toward(halted,1. if speed<.29 and outside else 0.,dt*(.46 if speed<.29 else 2.3))
	block.set_shader_parameter("roll_call",Vector3(fposmod(last,6.8),chorus,halted))
	if chorus<.71 or breath==floori(last/6.8) or rest>0. or last<listen_after: return
	var at=closest(view)
	if view.distance_squared_to(at)>21.*21.:
		listen_after=last+.36
		return
	breath=floori(last/6.8)
	c.game.sound.spatial("lung_draw",at,-12.)
	rest=2.02

func present(c,dt: float):
	var early=c.public.five_day.event=="D1-05"
	var view=c.game.local_player.camera.global_position
	var now=float(c.public.total_time)
	last=now if c.game.authority else clampf(last+dt,now,now+.16)
	rest-=dt
	if early and block: roll_call(c,c.game.local_player,view,dt)
	var nearest=INF
	var closest=""
	for key in panes:
		var distance=blink(c,panes[key],view,last,dt,early)
		if distance<nearest:
			nearest=distance
			closest=key
	if rest>0.: return
	rest=.13
	if closest.is_empty(): return
	var at=panes[closest].glass.global_position
	var number=floori((last*.94-panes[closest].n*.46+TAU*.72)/TAU)
	if not spoken:
		c.game.sound.spatial("lung_shutter",at,-16.)
		spoken=true
		source=closest
		pulse=number
		rest=1.12
	elif pulse!=number or source!=closest:
		source=closest
		pulse=number
		c.game.sound.spatial("lung_draw",at,-18. if early else -20.)
		rest=5.8
