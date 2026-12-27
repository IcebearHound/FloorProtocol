extends Node3D
## Upstairs has no tenants. A local eye-line, never a replicated pursuer.
## Read the public story and already fitted doors. No area, collision, pull
## on the camera, inventory write or new action competing with E/Q/F.
const Puppet=preload("res://scripts/campaign/listener_puppet.gd")
const Paces=preload("res://scripts/campaign/listener_footfalls.gd")
const Porch=preload("res://scripts/campaign/rain_porch.gd")
const Press=preload("res://scripts/campaign/rain_trace.gd")
const Hardware=preload("res://scripts/world_interaction_audio.gd")
enum {QUIET, LINTEL, STAIR, SLIT, RETURN, PACES}
var c
var house: Node3D
var puppet: Puppet
var footprints: Paces
var shot=QUIET
var spent={}
var episode=""
var age=0.
var before=0.
var rest=0.
var inspected=false
var anchor: Transform3D
var gap=""
var charge=0.
var decision=""
var decided=0.
var launch=Vector3.ZERO
var approach=Vector3.ZERO
var last_seen=0.
var focus=0.
var pane: ShaderMaterial
var reflection=false
var lens_time=0.
var umbrella: Porch
var stain: Press
var wet_age=0.
var saw_drop=false

func install(world):
	name="Upstairs"
	c=world.c
	house=c.map.get_node("Buildings/HouseA")
	world.root.add_child(self)
	puppet=Puppet.new()
	add_child(puppet)

func cue(at: float,key: String,from: Vector3,gain: float):
	if before<at and at<=age: c.game.sound.spatial(key,from,gain)

func begin(kind: int,frame: Transform3D):
	shot=kind; spent[kind]=true; anchor=frame
	age=0.; before=0.; charge=0.; decision=""; focus=0.; last_seen=0.
	puppet.hide()

func end():
	if is_instance_valid(footprints):
		footprints.hide(); footprints.queue_free(); footprints=null
	if shot!=QUIET: rest=12.
	shot=QUIET
	puppet.hide()
	if is_instance_valid(pane): pane.set_shader_parameter("reflection",0.)
	pane=null; reflection=false

func clear_porch():
	if is_instance_valid(umbrella):
		umbrella.hide(); umbrella.queue_free(); umbrella=null

func clear_mark():
	if is_instance_valid(stain):
		stain.hide(); stain.queue_free(); stain=null

func _exit_tree():
	# The trace lives on the hinged leaf, outside the encounter subtree.
	clear_mark()

func _process(delta: float):
	if not is_instance_valid(c) or not c.active or c.game.phase!="playing" or not is_instance_valid(house):
		if shot!=QUIET: end()
		clear_porch(); clear_mark()
		return
	var p=c.game.local_player
	var f=c.public.get("five_day",{})
	if not is_instance_valid(p) or c.public.get("stage","")!="home" or c.failure or f.get("failed",false):
		if shot!=QUIET: end()
		clear_porch(); clear_mark()
		return
	var event=str(f.get("event",""))
	if event!=episode:
		end(); clear_porch(); clear_mark()
		episode=event; inspected=false; lens_time=0.
	if c.paused: return
	var dt=minf(delta,.10)
	rest=maxf(0.,rest-dt)
	if is_instance_valid(stain):
		wet_age+=dt
		stain.advance(wet_age)
		if wet_age>=stain.dry_at or f.done.has("admit"): clear_mark()
	if not spent.has(LINTEL) and episode=="D1-01" and not f.done.has("admit"):
		var lens=c.actions.lens
		if is_instance_valid(lens) and lens.visible and is_instance_valid(lens.camera) and lens.camera.current:
			peephole(lens,f,dt)
			return
	clear_porch()
	if p.downed or p.captured or p.traversing or p.lift_riding or p.monitor or c.life_view.sleeping or c.game.ui_block or not p.camera.current or p.dev_third_person:
		if shot!=QUIET: end()
		return
	if shot==QUIET:
		if rest>0.: return
		if p.hidden:
			check_cabinet(p,f)
		elif episode=="D1-01" and inspected and f.done.has("slip") and not f.done.has("callback") and not spent.has(LINTEL) and not f.done.has("admit"):
			check_door(p)
		elif episode=="D1-05" and f.done.has("store") and not spent.has(STAIR):
			check_stairs(p)
		elif episode=="D2-04" and f.done.has("escape") and not spent.has(PACES):
			var room=Paces.entrance(house.to_local(p.global_position))
			if room!=Paces.OUTSIDE:
				begin(PACES,house.global_transform)
				footprints=Paces.new()
				add_child(footprints)
				footprints.start(house,p,room)
		elif episode=="D4-04" and f.done.has("sweep_0") and not spent.has(RETURN):
			check_glass(p)
		if shot==QUIET: return
	if p.hidden!=(shot==SLIT):
		end()
		if p.hidden: rest=0.
		return
	before=age
	age+=dt
	match shot:
		LINTEL: lintel(p)
		SLIT: slit(p)
		STAIR: hang(p,dt)
		RETURN: bedroom(p,dt)
		PACES:
			if footprints.advance(p,age,dt): end()

func peephole(lens,f: Dictionary,dt: float):
	if f.done.has("callback"): return
	if not is_instance_valid(umbrella):
		umbrella=Porch.new()
		add_child(umbrella)
		umbrella.place(c,lens.camera)
	lens_time+=dt
	inspected=f.done.has("ask")
	umbrella.observe(c,lens,house,inspected,f.done.has("slip"),dt)

func check_door(p):
	var pivot=c.door_pivot("home_door")
	if not is_instance_valid(pivot) or absf(pivot.rotation.y)>.026: return
	var leaf=pivot.get_node("Door")
	var bounds: AABB=leaf.transform*leaf.get_aabb()
	var at=pivot.to_global(Vector3(bounds.get_center().x-.0062,1.582,-bounds.size.z*.5-.014))
	var eye=p.camera.global_position
	# Follow the inner brass fitted to the leaf, not the camera outside.
	var frame=pivot.global_basis.orthonormalized()*Basis(Vector3.UP,PI)
	if (eye-at).dot(frame.z)<.38 or eye.distance_squared_to(at)>4.6: return
	if not c.game.clear_line(eye,at+frame.z*.12): return
	if -p.camera.global_basis.z.dot((at-eye).normalized())<.47: return
	begin(LINTEL,Transform3D(frame,at))
	saw_drop=false

func lintel(p):
	var eye: Vector3=p.camera.global_position
	var to_eye=anchor.affine_inverse()*eye
	if c.public.flags.get("home_door_open",false) or to_eye.z<.37 or to_eye.length()>3.35 or age>3.56:
		end(); return
	var hand=smoothstep(.03,.72,age)
	var tap=smoothstep(.62,.74,age)-smoothstep(.76,.93,age)+smoothstep(.93,1.04,age)-smoothstep(1.08,1.27,age)
	var lower=smoothstep(.34,1.43,age)
	var freeze=smoothstep(1.41,1.66,age)
	var flee=smoothstep(2.35,2.69,age)
	# The player returns from the lens looking down at the latch. Slide
	# past the brass, then dip once more in the space vacated by the hand.
	var drop=Vector3(.13-.11*lower,1.55-1.54*lower-.138*freeze+.014*sin(age*4.1)+1.90*flee,.161)
	var head=anchor.translated_local(drop)
	var roll=.31-.54*freeze+.19*flee
	puppet.hang(head,eye,age,roll,smoothstep(1.23,1.92,age),.23*freeze,0.,flee,.45)
	var part=smoothstep(1.07,1.48,age)
	var reach=Vector3(.016-.221*part,1.43-1.274*hand+.033*(1.-tap)-.127*part+1.89*flee,.038+.051*(1.-tap)+.078*part)
	puppet.grasp(0,reach-drop,.11+.17*(1.-tap),-.08,.006)
	# After answering the caller, the other hand reaches down and actually
	# depresses the inside handle. The upper sleeve trails back to the lintel.
	var pull=smoothstep(1.37,1.97,age)*(1.-smoothstep(2.21,2.47,age))
	var grip=Vector3(.215,.066+.043*cos(age*4.1),-.078)
	var on_handle=Vector3(.257,-.449-.021*smoothstep(1.95,2.04,age),.085)
	puppet.grasp(1,grip.lerp(on_handle-drop,pull),.49-.26*lower-.18*pull,.07-.15*pull,.085+.293*smoothstep(1.88,2.07,age)*pull)
	if before<1.96 and age>=1.96:
		var pivot=c.door_pivot("home_door")
		var latch=pivot.get_node_or_null("Latch") if pivot else null
		if latch and latch.test_bolt(): Hardware.play(c,latch,"lock_cam",0.,.85)
	cue(.12,"cloth",anchor*Vector3(-.21,.88,0),-17.)
	cue(.73,"rain_tap",anchor*Vector3(.02,.03,0),-8.)
	cue(1.04,"rain_tap",anchor.origin,-11.)
	cue(1.59,"bed_drip",anchor*Vector3(-.13,.46,0),-18.)
	cue(2.39,"enemy_attic_lintel",anchor*Vector3(.07,1.12,.12),-13.)
	cue(3.18,"step_wet",anchor*Vector3(-.6,1.48,-1.5),-17.)
	if before<.73 and age>=.73:
		var pivot=c.door_pivot("home_door")
		if is_instance_valid(pivot):
			stain=Press.new()
			stain.press(pivot,anchor.translated_local(Vector3(.036,.144,.002)).rotated_local(Vector3.BACK,PI+.123),1.,15.)
			wet_age=0.
	if age>=1.34 and age<=2.36 and not saw_drop:
		saw_drop=p.camera.is_position_in_frustum(puppet.head.global_position)
	if age>2.7: puppet.hide()
	if before<2.87 and age>=2.87 and saw_drop and (c.notice_time<.75 or c.notice.text=="看清了维修单"):
		c.message("那两下，是从屋里敲的。得先确认外面真是老周。",3.7,"activity")

func check_cabinet(p,f: Dictionary):
	if spent.has(SLIT) or p.hide_cabinet.get("phase","")!="inside": return
	if episode not in ["D1-01","D1-02","D1-04","D1-05","D2-01","D2-04","D3-05","D4-02"]: return
	if episode=="D1-02" and f.done.has("parcel"): return
	if episode=="D2-04" and not f.done.has("escape"): return
	if episode=="D2-01" and f.done.has("open") and not f.done.has("escape"): return
	gap=p.hide_cabinet.key
	if gap not in ["cabinet_housea_foyer","cabinet_housea_upper"]: return
	var rig=c.wardrobe.cabinets.rig(gap)
	if not is_instance_valid(rig): return
	var z: Vector3=rig.global_basis.z.normalized()
	var eye: Vector3=p.camera.global_position
	# The hinges are flush but the free edges are open a crack. Stand
	# beyond those edges, including the thickness of the real door slabs.
	var depth=0.
	for leaf in rig.leaves:
		var slab=leaf.node.get_node("DoorCollision").get_child(0)
		var half: Vector3=slab.shape.size*.5
		var normal=slab.global_basis.transposed()*z
		depth=maxf(depth,(slab.global_position-eye).dot(z)+half.dot(normal.abs()))
	begin(SLIT,Transform3D(Basis.looking_at(z),eye+z*depth))

func slit(p):
	if p.hide_cabinet.get("phase","")!="inside" or p.hide_cabinet.get("key","")!=gap or age>6.8:
		end(); return
	var slide=smoothstep(1.09,2.87,age)
	var fast=smoothstep(3.42,3.64,age)
	var leave=smoothstep(5.06,5.34,age)
	var at=Vector3(lerpf(-.67,-.052,slide)-.67*leave,.045*(1.-fast)+1.75*leave,-.83+.34*slide+.185*fast)
	cue(.68,"step_wet",anchor*Vector3(-.67,0,-1.4),-17.)
	cue(1.81,"step_wet",anchor*Vector3(-.37,0,-.86),-14.)
	cue(3.47,"locker_tap",anchor.origin,-10.)
	cue(4.04,"enemy_attic_slit",anchor.origin,-15.)
	cue(5.16,"step_scrape",anchor*Vector3(.44,.34,-.31),-16.)
	cue(6.32,"rain_tap",anchor*Vector3(.36,.41,.16),-11.)
	if age<.96 or age>5.36: puppet.hide(); return
	puppet.hang(anchor.translated_local(at),p.camera.global_position,age,-.28*(1.-fast),smoothstep(3.67,4.04,age),.06,0.,fast-leave,.42)
	puppet.spread(age,.1)

func check_stairs(p):
	var feet=house.to_local(p.global_position)
	if feet.x< -1.3 or feet.x>3.85 or feet.y<.3 or feet.y>2.26 or absf(feet.z-.17)>.89: return
	var at=house.to_global(Vector3(-1.51,3.35,.17))
	var eye=p.camera.global_position
	if not c.game.clear_line(eye,at): return
	if -p.camera.global_basis.z.dot((at-eye).normalized())<.35: return
	begin(STAIR,Transform3D(house.global_basis.orthonormalized()*Basis(Vector3.UP,PI*.5),at))

func check_glass(p):
	var trail=c.five_day.lure.recovery.trail
	if not is_instance_valid(trail) or trail.timers[1]<.0 or trail.timers[1]>1.44: return
	var mark: MeshInstance3D=trail.marks[1][0]
	if not mark.visible: return
	var ray=mark.global_position-p.camera.global_position
	if ray.length_squared()>12.25 or -p.camera.global_basis.z.dot(ray.normalized())<.78: return
	if not c.game.clear_line(p.camera.global_position,mark.global_position+mark.global_basis.z*.12): return
	var bed=house.to_global(Vector3(-5.48,5.39,.91))
	begin(RETURN,Transform3D(house.global_basis.orthonormalized()*Basis(Vector3.UP,PI*.5),bed))
	pane=mark.material_override
	reflection=true

func bedroom(p,dt: float):
	if not reflection:
		hang(p,dt)
		return
	var trail=c.five_day.lure.recovery.trail
	if not is_instance_valid(trail): end(); return
	var glass: MeshInstance3D=trail.marks[1][0]
	var eye=p.camera.global_position
	var ray=glass.global_position-eye
	var facing=-p.camera.global_basis.z.dot(ray.normalized())
	var reflex=smoothstep(.48,1.46,age)*(1.-smoothstep(2.16,2.47,age))
	pane.set_shader_parameter("reflection",reflex)
	cue(.81,"bed_ring",glass.global_position,-22.)
	cue(1.71,"rain_tap",anchor.origin,-9.)
	cue(2.01,"rain_tap",anchor.origin,-9.)
	# A quick turn after the first tap should still hear the reply.
	if (age>=2.01 and facing<.57) or age>=2.5:
		pane.set_shader_parameter("reflection",0.)
		reflection=false; age=0.
	elif ray.length_squared()>17.: end()

# The stair landing and the west bedroom both offer the same defence.
# A steady torch forces it back. A missed beam lets it dart to the last
# spot it saw, not to a moving camera, and never through a shut door.
func hang(p,dt: float):
	var cam=p.camera
	var eye: Vector3=cam.global_position
	var local_eye=anchor.affine_inverse()*eye
	if local_eye.length()>6.45 or local_eye.z<.04 or age>11.:
		end(); return
	var stair=shot==STAIR
	var fall=smoothstep(.18,1.17,age) if stair else smoothstep(.01,.92,age)
	var steady=Vector3(.027*sin(age*2.01),.032*sin(age*2.4)+(1.-fall)*(1.92 if stair else 1.43),.06*fall)
	var at=anchor*steady
	if stair:
		cue(.01,"enemy_attic_draw",anchor*Vector3(-.07,.58,1.21),-12.)
		cue(.55,"step_wet",anchor*Vector3(.24,.79,.13),-12.)
	else:
		cue(.14,"step_scrape",anchor.origin,-15.)
		cue(.68,"bed_drip",anchor*Vector3(-.24,.41,.12),-13.)
	if decision.is_empty():
		var to_face=at-eye
		var dot=-cam.global_basis.z.dot(to_face.normalized())
		var clear=fall>.42 and dot>.46 and c.game.clear_line(eye,at)
		if clear:
			last_seen=age
			if fall>.9 and dot>.76: focus+=dt
		var lit=clear and p.effective_flashlight() and dot>.952
		charge=move_toward(charge,1. if lit else 0.,dt*(1.53 if lit else 2.35))
		var nearby=to_face.length()<1.50
		if charge>=.999:
			decision="light"
		elif clear and (focus>2.13 or nearby and focus>.41) and charge<.08 and dot>.68:
			decision="dart"
		elif age>8.5 or local_eye.z<.48 or (last_seen>0. and age-last_seen>2.23):
			decision="passed"
		if not decision.is_empty():
			decided=age; launch=at
			var toward=to_face.normalized().slerp(-cam.global_basis.z,.45) if decision=="dart" else to_face.normalized()
			approach=eye+toward*(.397 if c.game.head_bob else .56)
			if decision=="dart" and not c.game.clear_line(launch,approach): decision="passed"
			var hit=decision=="dart"
			c.game.sound.spatial("cloth",launch,-10. if hit else -13.)
	var snap=0.
	var retreat=0.
	if not decision.is_empty():
		var since=age-decided
		var dart=decision=="dart"
		if dart:
			snap=smoothstep(.0,.186 if c.game.head_bob else .39,since)
			cue(decided+.16,"enemy_attic_dart",approach,-10.)
			cue(decided+.23,"attack_breath",approach,-18.)
		var pause=.55 if dart else .18
		retreat=smoothstep(pause,pause+.39,since)
		at=launch.lerp(approach,snap*(1.-retreat))+Vector3.UP*retreat*3.7
		if dart and retreat==0. and (at-eye).dot((launch-approach).normalized())<.28:
			end(); return
		cue(decided+pause+.14,"enemy_attic_flee",launch+Vector3.UP*.6,-13.)
		cue(decided+pause+.83,"rain_tap",launch+Vector3.UP*1.14,-12.)
		if since>pause+.97:
			end(); return
		if retreat>.96 or eye.distance_to(at)<.231:
			puppet.hide(); return
	var jerk=smoothstep(.32,.43,focus)
	var roll=.34-.47*jerk-.18*snap+.09*sin(36.*age)*charge
	var gaze=smoothstep(.08,.55,focus)
	var body=anchor.basis.scaled(Vector3.ONE*(1.18-.18*snap)) if stair else anchor.basis
	puppet.hang(Transform3D(body,at),eye,age,roll,gaze,.18*jerk+.81*snap,charge,snap-retreat,1. if stair else .39)
	puppet.spread(age,.62*charge+.96*snap)
