extends Control
## Both views share this short performance. The host decides contact first;
## the sleeve, open palm, head recoil and crack then follow one local clock.
const Ink=preload("res://scripts/registry_skin.gd")
const Pad=preload("res://scripts/pad_caps.gd")
const Relax=preload("res://scripts/campaign/parcel_hold.gd")
const MIRROR=Transform3D(Basis.FLIP_X,Vector3.ZERO)
const SHOW_TIME=1.32
const STRIKE=.125
const HOLD=.064
const FINISH=.59
const STUN=.72
const MINT=Color("a8e7ce")
var last_start=-1.
var actor
var mark
var mine=false
var wind=0.
var cost=0
var release=-1.
var hit=false
var remaining=1.
var soft=false
var who=""
var burst=Vector2.ZERO
var joints={}

func _ready():
	name="SlapCue"
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()

func present(c,s: Dictionary,delta: float,windup: float):
	var g=c.game
	var now=float(g.state.elapsed)
	actor=g.players.get(s.actor)
	mark=g.players.get(s.mark)
	if not is_instance_valid(actor) or not is_instance_valid(mark) or now>=s.until:
		hide(); return
	if last_start!=s.start:
		# A result can be the first delivered frame. Start with the arm
		# already raised and still present one complete contact locally.
		last_start=s.start; wind=0. if s.result.is_empty() else windup
		release=-1.; hit=false
		joints.clear()
		cheek() # fit during the draw, never on the impact frame
		mine=g.local_player==actor
		cost=int(c.slap.SLAP_COST)
		soft=not g.head_bob
		who=str(g.roster.get(s.mark if mine else s.actor,{}).get("name","同伴")).left(8)
		if s.result.is_empty(): g.sound.effect("cloth",-23.,1.38)
	if release<STRIKE:
		accessibility_name="保持瞄准，准备扇巴掌" if mine else who+" 抬手了。"+dodge_hint()
	wind=minf(wind+delta,windup)
	remaining=0. if not s.result.is_empty() else 1. if s.pending else clampf((s.until-now)/windup,0.,1.)
	if release>=0.:
		var before=release
		release+=minf(delta,.075) if release<STRIKE else delta
		if before<STRIKE and release>=STRIKE:
			# Give even a slow display one frame of actual contact.
			release=STRIKE
			if hit:
				var p=g.local_player
				p.set_meta(&"slap_contact",int(p.get_meta(&"slap_contact",0))+1)
				g.sound.effect("cheek_slap",-9.5 if mine else -5.,1.02 if mine else .96)
				if not mine and is_instance_valid(g.field_pad) and g.field_pad.receiver.opened: g.field_pad.close_remote()
				accessibility_name="啪！扇中了 "+who if mine else "啪！"+who+" 扇了你一巴掌"
			else:
				accessibility_name="挥空了" if mine else "躲开了 "+who+" 的巴掌"
			burst=contact_screen()
	elif not s.result.is_empty():
		hit=s.result=="slapped"
		release=0.
		g.sound.effect("sleeve_swish",-20. if hit else -16.,1.04 if hit else .9)
	modulate.a=1.-smoothstep(STRIKE+STUN,SHOW_TIME,release)
	show(); queue_redraw()

func stunned() -> bool:
	return visible and not mine and hit and release>=STRIKE and release<STRIKE+STUN

# The lens follows the sideways snap, catches, then settles. Applied
# relative to the walking view each tick; never feed recoil back into aim.
func kick() -> Vector3:
	if soft or not stunned(): return Vector3.ZERO
	var t=release-STRIKE
	var snap=smoothstep(0.,.075,t)*(1.-smoothstep(.12,.54,t))
	var settle=sin(PI*smoothstep(.41,STUN,t))
	return Vector3(.105,.46,.15)*snap-Vector3(.071,.055,.024)*settle

func guard() -> float:
	if not hit: return 0.
	var age=release-STRIKE
	return smoothstep(.035,.21,age)*(1.-smoothstep(.39,STUN,age))

func cheek() -> Vector3:
	var e=mark.equipment
	if is_instance_valid(e):
		var mouth=e.pizza_mouth()
		if mouth.has("point"):
			var face=e.pizza_face_cache
			var head=face.source.get_ref().global_transform*e.rig.get_bone_global_pose(face.bone)
			if not face.has("cheek"):
				face.cheek=fit_cheek(e,mark.avatar.global_transform.affine_inverse()*head)
			return head*face.cheek
	return mark.to_global(Vector3(.067,1.59,-.086))

# Store the contact in head space, so turning can't detach it. A portrait
# has a real lip socket and a dense, rigid cheek. Its tiny front triangles
# can fall below the ray epsilon and leave a hit on the back of the head.
static func fit_cheek(e,head: Transform3D) -> Vector3:
	var face=e.pizza_face_cache
	var lip=head*face.local
	var binds={}
	for slot in face.skin.get_bind_count():
		var id=face.skin.get_bind_bone(slot)
		if id<0: id=e.rig.find_bone(face.skin.get_bind_name(slot))
		if id!=face.bone: continue
		var bind=face.skin.get_bind_pose(slot)
		if face.mesh.has_meta("lip_socket"):
			var surface=face.mesh.surface_find_by_name("portrait")
			var goal=face.mesh.get_meta("lip_socket")*Vector3(-.048,.032,-.018)
			if surface<0: return goal
			var aim_local=bind.affine_inverse()*goal
			var best=INF
			var nearest=aim_local
			for vertex in face.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				var distance=vertex.distance_squared_to(aim_local)
				if distance<best:
					best=distance; nearest=vertex
			return bind*nearest
		binds[slot]=head*bind
	# The original low-poly cast instead has sparse shared face/hair
	# panels. Find the outer triangle, not the nearest corner.
	var aim=Vector3(lip.x-.053,lip.y+.037,0.)
	var band=[]
	for surface in face.mesh.get_surface_count():
		var rows=face.mesh.surface_get_arrays(surface)
		var vertices=rows[Mesh.ARRAY_VERTEX]; var bones=rows[Mesh.ARRAY_BONES]; var weights=rows[Mesh.ARRAY_WEIGHTS]
		if bones==null or weights==null or vertices.is_empty(): continue
		var stride=int(bones.size()/vertices.size()); var skin={}
		for v in vertices.size():
			for j in stride:
				var at=v*stride+j
				if weights[at]>=.75 and binds.has(bones[at]):
					skin[v]=binds[bones[at]]*vertices[v]; break
		var indices=rows[Mesh.ARRAY_INDEX]
		if indices==null or indices.is_empty(): indices=range(vertices.size())
		for i in range(0,indices.size()-2,3):
			var a=indices[i]; var b=indices[i+1]; var d=indices[i+2]
			if not skin.has(a) or not skin.has(b) or not skin.has(d): continue
			if aim.y<minf(skin[a].y,minf(skin[b].y,skin[d].y)) or aim.y>maxf(skin[a].y,maxf(skin[b].y,skin[d].y)): continue
			band.append([skin[a],skin[b],skin[d]])
	var point=lip+Vector3(-.053,.037,-.042)
	# Locate the lower face from the front, then meet its outermost layer
	# along the sweep. A few costumes have a gap straight through the face.
	for axis in [Vector3.BACK,Vector3(-1,0,1).normalized()]:
		var front=-INF
		for tri in band:
			var contact=Geometry3D.segment_intersects_triangle(aim+axis*.5,aim-axis*.5,tri[0],tri[1],tri[2])
			if contact!=null and contact.dot(axis)>front:
				front=contact.dot(axis); point=contact
		aim=point
	return head.affine_inverse()*point

func contact_screen() -> Vector2:
	# A miss should follow the empty swing, not tag someone who ducked
	# out of view or slipped behind a door.
	if not hit and mine: return size*Vector2(.55,.49)
	if mine and actor.camera.current and not actor.camera.is_position_behind(cheek()):
		return actor.camera.unproject_position(cheek())*size/actor.get_viewport().get_visible_rect().size
	return size*Vector2(.79,.43)

func weight() -> float:
	return smoothstep(.0,.28,wind)*(1.-smoothstep(.29,FINISH,release))

func swing() -> float:
	# Slow draw, accelerating sweep. The last few centimetres go by fastest.
	var t=clampf(release/STRIKE,0.,1.)
	return t*t*(1.6-.6*t)

func follow() -> float:
	var at=STRIKE+(HOLD if hit else 0.)
	return smoothstep(at,at+.156,release)

func recoil() -> float:
	if not hit or release<STRIKE: return 0.
	var t=release-STRIKE
	return smoothstep(0.,.076,t)*(1.-smoothstep(.12,.49,t))-.14*sin(PI*smoothstep(.39,STUN,t))

func turn(e,key: String,rotation: Basis):
	var id=e.rig.get_instance_id()
	if not joints.has(id):
		var indices={}
		for i in e.rig.get_bone_count():
			var tag=e.actor.Motion.tag(e.rig.get_bone_name(i))
			if not tag.is_empty(): indices[tag]=i
		joints[id]=indices
	var bone=int(joints[id].get(key,-1))
	if bone>=0: e.orient(bone,rotation*e.world_pose(bone).basis.orthonormalized())

# Shorter cast members need a weight transfer, not a longer forearm.
# Plant the trailing shoe and step through on the striking side.
# Only the rendered rig moves. The actor root and physics stay put.
func step_in(e,arm: Dictionary,goal: Vector3,amount: float):
	var slots=joints[e.rig.get_instance_id()]
	if amount<=0. or not slots.has("hips"): return
	for side in ["left","right"]:
		for part in ["_thigh","_shin","_foot"]:
			if not slots.has(side+part): return
	var shoulder=e.world_pose(arm.arm).origin
	var elbow=e.world_pose(arm.forearm).origin
	var reach=shoulder.distance_to(elbow)+elbow.distance_to(e.world_pose(arm.hand).origin)-.008
	var gap=goal-shoulder
	if gap.length()<=reach: return
	var flat=Vector3(gap.x,0.,gap.z)
	var right=e.world_pose(slots.right_foot)
	var left=e.world_pose(slots.left_foot)
	var leg=maxf(.5,e.world_pose(slots.right_thigh).origin.distance_to(right.origin))
	var slide=0.
	var drop=0.
	for iteration in 6:
		slide=clampf(flat.length()-sqrt(maxf(0.,reach*reach-pow(gap.y+drop,2.))),0.,.375)
		drop=leg-sqrt(leg*leg-slide*slide)
	# At longer range bring the trailing foot along for the extra stride.
	# Keep the original planted-foot solve for close and uphill contacts.
	var stride=flat.normalized()*maxf(0.,flat.length()-sqrt(maxf(0.,reach*reach-pow(gap.y+drop,2.)))-slide)*amount
	var advance=flat.normalized()*slide*amount+stride
	right.origin+=stride
	var hip=slots.hips
	var parent=e.rig.get_bone_parent(hip)
	var axes=e.world_pose(parent).basis if parent>=0 else e.rig.global_basis
	var change=advance-Vector3.UP*drop*amount
	var pole=-actor.global_basis.z
	# At the edge of a higher landing the last few centimetres come from
	# pushing off the ball of the rear foot, rather than lowering the hips.
	var push=smoothstep(.11,.27,gap.y)*smoothstep(.15,.34,slide)*amount
	if push>0.:
		var roll=Basis(actor.global_basis.x,-.50*push)
		var toe=(pole*.215-Vector3.UP*.09)*leg
		var lift=toe-roll*toe
		right.origin+=lift
		right.basis=roll*right.basis
		change.y+=lift.y
	e.rig.set_bone_pose_position(hip,e.rig.get_bone_pose_position(hip)+axes.inverse()*change)
	e.bend(slots.right_thigh,slots.right_shin,slots.right_foot,right.origin,pole)
	e.orient(slots.right_foot,right.basis.orthonormalized())
	var step=advance*1.16+Vector3.UP*.03*sin(PI*amount)
	e.bend(slots.left_thigh,slots.left_shin,slots.left_foot,left.origin+step,pole)
	e.orient(slots.left_foot,left.basis.orthonormalized())

func pose(e):
	if not visible or not is_instance_valid(actor) or not is_instance_valid(mark): return
	if e.player==mark:
		var snap=recoil()
		var cover=guard()
		if is_zero_approx(snap) and cover<=0.: return
		var axes=mark.global_basis.orthonormalized()
		turn(e,"spine",Basis(axes.x,.17*snap-.09*cover)*Basis(axes.y,.22*snap)*Basis(axes.z,.10*snap))
		turn(e,"head",Basis(axes.y,.61*snap)*Basis(axes.z,.19*snap)*Basis(axes.x,.12*snap-.14*cover))
		if cover>0. and e.chains.has("left"):
			var free=e.chains.left
			var wrist_at=e.world_pose(free.hand).origin.lerp(cheek()+axes*Vector3(-.10,-.12,-.09),cover)
			e.bend(free.arm,free.forearm,free.hand,wrist_at,axes*Vector3(-.75,-1.,-.18))
		return
	if e.player!=actor or release>=FINISH or not e.palms.has("left"): return
	var w=weight()
	var arm=e.chains.left
	var frame=actor.global_basis.orthonormalized()
	var travel=swing()
	var twist=lerpf(.13,-.36,travel)-.07*follow()
	turn(e,"spine",Basis(frame.x,-.31*w*travel)*Basis(frame.y,twist*w))
	turn(e,"head",Basis(frame.y,-twist*w*.72)*Basis(frame.x,.18*w*travel))
	# Use the original open fingers and measure this costume's actual skin,
	# including the low-poly mitts. Never scale the bones to bridge a gap.
	Relax.relax(e,"left")
	var joint=e.world_pose(arm.hand)
	var rest=joint.basis.orthonormalized()*e.palms.left.frame
	if not e.palms.left.has("slap_pad"):
		e.palms.left.slap_pad=e.palm_contact("left",rest,0,1.)
	var pad=e.palms.left.slap_pad
	var start=actor.to_global(Vector3(-.419,1.59+.046*smoothstep(.1,.48,wind),-.229))
	var point=cheek() if hit else actor.to_global(Vector3(-.06,1.59,-.59))
	var contact=start.lerp(point,travel)
	var through=follow()
	# Pull away from the cheek before crossing centre. The empty swing
	# keeps travelling instead, with no contact hold.
	contact+=frame*Vector3(.10*through if hit else .41,-.13,.23 if hit else .08)*through
	contact.y+=.053*sin(travel*PI)
	var fingers=(frame*Vector3(lerpf(.13,-.23,travel),.86,lerpf(-.36,-.55,travel))).normalized()
	var normal=(frame*Vector3(1.,.015,-.56)).slide(fingers).normalized()
	var palm=Basis(normal,fingers,normal.cross(fingers))
	var wrist=joint.origin.lerp(contact-palm*pad,w)
	e.reach_with_clavicle(arm,wrist)
	if hit: step_in(e,arm,point-palm*pad,smoothstep(.0,.79,travel)*(1.-smoothstep(.205,.49,release)))
	e.bend(arm.arm,arm.forearm,arm.hand,wrist,frame*Vector3(-.77,-.92,.15))
	e.orient(arm.hand,rest.slerp(palm,w)*e.palms.left.frame.inverse())

func sleeve(view):
	if not visible or not is_instance_valid(actor) or not is_instance_valid(mark): return
	if (mine and release>=FINISH) or (not mine and guard()<=0.): return
	var owner_player=actor if mine else mark
	if not is_instance_valid(owner_player.equipment) or not owner_player.equipment.chains.has("right"): return
	# The stock left hand shares the right-hand subviewport; never bring
	# back a stale right grip when swiping with an empty inventory slot.
	var left=view.driver_hand
	if not is_instance_valid(left.model): left.build(owner_player)
	left.dress(owner_player.equipment)
	if is_instance_valid(view.hand.model) and not owner_player.held_arms.visible: view.hand.model.hide()
	owner_player.held_arms.show(); left.model.show()
	var w=weight(); var travel=swing()
	var home=Vector3(-.23,-.55,-.42)
	if not mine:
		# Bring the free hand up across the lower edge of the struck view.
		# Keep the right hand and its actual item in their original grip.
		var cover=guard()
		var palm_at=home.lerp(Vector3(.065,-.108,-.36),cover)
		var fingers=Vector3(-.64,.77,.08).normalized()
		var inside=Vector3(.05,.02,1.).slide(fingers).normalized()
		var cover_pose=Transform3D(Basis(-fingers,inside,inside.cross(fingers)),Basis.FLIP_X*palm_at)
		view.driver_error=left.place(cover_pose,"Carry",.22+.55*(1.-cover))
		left.model.global_transform=MIRROR*left.model.global_transform
		return
	var open=Vector3(-.344,.018+.033*smoothstep(.13,.45,wind),-.53)
	var end=Vector3(-.03,-.05,-.61)
	if hit and not actor.camera.is_position_behind(cheek()):
		var uv=actor.camera.unproject_position(cheek())/actor.get_viewport().get_visible_rect().size
		end=view.view_camera.project_position(uv*Vector2(view.viewport.size),.61)
	var point=open.lerp(end,travel)
	point.y+=sin(PI*travel)*.03
	point+=Vector3(.078 if hit else .31,-.13,.095)*follow()
	point=home.lerp(point,w)
	# Carry's flat palm presses along +Y, fingers along -X. Clutch would
	# leave a curled thumb and fingers reaching for an invisible handle.
	var direction=Vector3(lerpf(-.31,.04,travel),.90,lerpf(-.27,-.59,travel)).normalized()
	var normal=Vector3(-.89,.035,-.66).slide(direction).normalized()
	var grip=Transform3D(Basis(-direction,normal,normal.cross(direction)),Basis.FLIP_X*point)
	view.driver_error=left.place(grip,"Carry",.06+.76*(1.-w))
	left.model.global_transform=MIRROR*left.model.global_transform

static func dodge_hint() -> String:
	return "按 %s 蹲下，或后退躲开"%Pad.label("Ctrl")

func _draw():
	var age=release-STRIKE
	if age<0.:
		var at=size*.5+Vector2(-157,163)
		var tone=Ink.WARM if mine else Ink.RED
		draw_rect(Rect2(at,Vector2(314,63)),Color("101519ed"))
		draw_rect(Rect2(at,Vector2(3,63)),tone)
		draw_string(Ink.BODY,at+Vector2(18,25),"抬手了" if mine else who+" 抬手了！",HORIZONTAL_ALIGNMENT_LEFT,282,20,tone)
		draw_string(Ink.BODY,at+Vector2(18,49),"保持瞄准  ·  体力 −%d"%cost if mine else dodge_hint(),HORIZONTAL_ALIGNMENT_LEFT,280,17,Ink.INK)
		draw_rect(Rect2(at+Vector2(3,61),Vector2(311*remaining,2)),tone)
		return
	if hit and not mine:
		var center=size*.5+Vector2(0,189)
		var box=Rect2(center-Vector2(172,26),Vector2(344,52))
		draw_rect(box,Color("201414f2"))
		draw_string(Ink.BODY,box.position+Vector2(8,33),who+" 扇了你一巴掌！",HORIZONTAL_ALIGNMENT_CENTER,328,22,Ink.INK)
		draw_rect(Rect2(box.position+Vector2(0,49),Vector2(344*clampf(1.-age/STUN,0.,1.),3)),Ink.RED)
		if not soft and age<.36:
			# A warm transient on the struck side, fading toward the reticle.
			var alpha=.38*(1.-smoothstep(0.,.36,age))
			draw_polygon(PackedVector2Array([Vector2(size.x*.57,0),Vector2(size.x,0),size,Vector2(size.x*.57,size.y)]),PackedColorArray([Color(Ink.WARM,0),Color(Ink.WARM,alpha),Color(Ink.WARM,alpha),Color(Ink.WARM,0)]))
	if hit and not soft and age<.25:
		# Short dry-brush rays, never a full-screen hurt flash.
		var t=1.-pow(1.-age/.25,3)
		for i in 11:
			var axis=Vector2.from_angle(i*TAU/11.+.18)
			var mid=burst+axis*(21.+38.*t)
			var edge=axis.orthogonal()*lerpf(5.,.5,t)
			var tip=mid+axis*(38.+(i*23%44))*(1.-.61*t)
			draw_colored_polygon(PackedVector2Array([mid-edge,tip,mid+edge]),Color(Ink.WARM,1.-t))
	var text="啪！" if hit else "挥空了" if mine else "躲开了！"
	var px=32 if hit else 25
	var width=Ink.BODY.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var offset=-96. if hit and mine else 65. if mine else -62.
	var at=(burst+Vector2(offset,-48.-18.*smoothstep(.0,.27,age))).clamp(Vector2(90,84),size-Vector2(110,90))
	draw_set_transform(at,-.14 if hit else .0)
	draw_string_outline(Ink.BODY,Vector2(-width*.5,9),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,6,Color("191819"))
	draw_string(Ink.BODY,Vector2(-width*.5,9),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Ink.WARM if hit else MINT)
	draw_set_transform(Vector2.ZERO)
