extends RefCounted

const Timeline=preload("res://scripts/execution_timeline.gd")
var player
var blood: Control
var actor: Node3D
var token=-1.0
var active=false
var start_rotation=Quaternion.IDENTITY
var source_rotation=Quaternion.IDENTITY
var actor_origin=Vector3.ZERO
var last_time=-1.0
var event_count=0
var staged_light=Transform3D.IDENTITY
var start_height=1.64
var anchors={}
var focus=Vector3.ZERO
var saved_view=Transform3D.IDENTITY
var saved_fov=79.0
var saved_view_fov=58.0

func anchor(role: String,fallback: Vector3) -> Vector3:
	if not anchors.has(role): return fallback
	var a=anchors[role]
	return a.rig.global_transform*a.rig.get_bone_global_pose(a.bone).origin

func prepare(p,key: String):
	player=p
	if not is_instance_valid(blood):
		var overlay=CanvasLayer.new(); overlay.layer=3; player.add_child(overlay)
		blood=load("res://scripts/blood_overlay.gd").new(); overlay.add_child(blood)
	if not is_instance_valid(player.arm_motion.stage): return
	if is_instance_valid(actor) and actor.appearance==key: return
	if is_instance_valid(actor):
		actor.get_parent().remove_child(actor); actor.queue_free()
	actor=load("res://scripts/staff_avatar.gd").new()
	player.arm_motion.stage.add_child(actor)
	actor.build(true,3,key)
	actor.set_process(false)
	actor.animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	actor.animation.play("motion/kill_grab"); actor.animation.seek(0,true)
	player.prepare_viewmodel(actor)
	# Center on this rig's head, not a guessed identical origin for all assets.
	var head=Vector3(0,1.76,0)
	anchors.clear()
	var rigs=[]; actor.Motion.find_rigs(actor.model,rigs)
	for rig in rigs:
		for i in range(rig.get_bone_count()):
			var role=actor.Motion.tag(rig.get_bone_name(i))
			if role in ["head","left_hand","right_hand"]: anchors[role]={"rig":rig,"bone":i}
			if actor.Motion.tag(rig.get_bone_name(i))=="head":
				head=actor.to_local(rig.global_transform*rig.get_bone_global_pose(i).origin)
	actor_origin=Vector3(-head.x,-head.y+.06,-head.z-1.40)
	actor.visible=false

func start():
	prepare(player,player.death_actor)
	blood.clear()
	active=true; token=player.death_started; last_time=-1; event_count=0
	start_rotation=player.camera.global_basis.orthonormalized().get_rotation_quaternion()
	var direction=player.death_source-(player.global_position+Vector3(0,1.64,0))
	direction.y=0
	if direction.length()<.01: direction=-player.camera.global_basis.z
	source_rotation=Basis.looking_at(direction.normalized()).get_rotation_quaternion()
	staged_light=player.held_light.transform
	saved_view=player.arm_motion.view_camera.transform
	saved_fov=player.camera.fov; saved_view_fov=player.arm_motion.view_camera.fov
	start_height=player.camera.position.y
	player.game.hud.close_modal()
	player.game.hud.backpack.close(false)
	player.game.hud.rules_visible=false
	player.monitor=false; player.badge=false
	actor.animation.play("motion/kill_"+player.death_style,0)
	actor.animation.speed_scale=1.0

func update(delta: float):
	if not player: return
	var elapsed=player.game.state.get("elapsed",0.0)
	if player.captured or player.death_until<=elapsed or player.game.phase!="playing":
		stop(); return
	if not active or token!=player.death_started: start()
	var t=clampf(elapsed-player.death_started,0,Timeline.DURATION)
	actor.visible=true
	actor.animation.seek(t,true)
	actor.position=actor_origin+Vector3(0,.56*Timeline.fall(t),Timeline.curve(t,[[0,-.12],[.12,.08],[.45,0],[.78,.10],[1.15,-.04],[1.43,.10],[2.15,.04]]))
	actor.rotation=Vector3.ZERO
	actor.weapon.sync()
	preload("res://scripts/render_layers.gd").set_mask(actor.weapon.particles,2)
	# Sample the posed rig AFTER seeking and positioning the actual attacker.
	# Both worlds use this same aim: zooming only the level camera misses the monster.
	focus=anchor("head",actor.position+Vector3(0,1.76,0))+Vector3(0,.055,0)
	var hands=(anchor("left_hand",focus)+anchor("right_hand",focus))*.5
	focus=focus.lerp(hands,Timeline.impact(t)*.06)
	var view=player.arm_motion.view_camera
	var direction=focus-view.position
	if direction.z>-.24: direction.z=-.24
	var roll=Timeline.curve(t,[[0,0],[.12,-.04],[.40,.025],[.78,.10],[1.15,-.035],[1.43,-.15],[1.95,-.26],[2.15,-.26]])
	var shake=Timeline.impact(t)*.009
	var aim=Basis.looking_at(direction.normalized())*Basis.from_euler(Vector3(sin(t*63)*shake,cos(t*57)*shake,roll))
	view.basis=Basis(saved_view.basis.get_rotation_quaternion().slerp(aim.get_rotation_quaternion(),smoothstep(0,.12,t)))
	player.camera.global_basis=Basis(start_rotation.slerp(source_rotation,smoothstep(0,.14,t)))*view.basis
	var upright=lerpf(start_height,1.64,smoothstep(0,.14,t))
	var wish=player.global_position+Vector3(0,lerpf(upright,.66,Timeline.fall(t)),0)
	# Remain inside the capsule's horizontal footprint even next to a wall.
	player.camera.global_position=wish
	var zoom=smoothstep(0,.18,t)
	player.camera.fov=lerpf(saved_fov,49.0,zoom)-Timeline.impact(t)*2
	view.fov=lerpf(saved_view_fov,39.0,zoom)-Timeline.impact(t)*2
	player.velocity=Vector3.ZERO; player.lamp.visible=false
	player.arm_motion.execution_pose(t,staged_light)
	for i in range(Timeline.IMPACTS.size()):
		var at=Timeline.IMPACTS[i]
		if last_time<at and t>=at and t-at<.22:
			player.game.sound.effect(["attack_grab","attack_hit","attack_fall"][i],[-14,-12,-13][i],.86 if player.death_style=="slam" else 1.0)
			actor.weapon.burst(); preload("res://scripts/render_layers.gd").set_mask(actor.weapon.particles,2)
			var hit=view.unproject_position(actor.weapon.tip())
			blood.impact(hit/view.get_viewport().get_visible_rect().size*blood.get_viewport_rect().size,i)
			event_count+=1
	if last_time<.25 and t>=.25 and t<.47: player.game.sound.effect("attack_breath",-21)
	last_time=t

func stop():
	if is_instance_valid(blood): blood.clear()
	if is_instance_valid(actor): actor.visible=false
	if not active: return
	active=false; token=-1; last_time=-1
	player.camera.position=Vector3(0,1.64,0)
	player.camera.rotation=Vector3(player.pitch,0,0); player.camera.fov=player.game.walking_fov
	player.arm_motion.view_camera.transform=saved_view
	player.arm_motion.view_camera.fov=saved_view_fov
	player.arm_motion.fill.light_energy=.65
