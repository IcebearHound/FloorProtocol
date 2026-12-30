extends RefCounted
## Only the close-up copy of the loan pack. The world Skin, meter and
## charge harness still own their contacts and the held slot owns the draw.
const CLIP="LoanPack/Support"
const MIRROR=Transform3D(Basis.FLIP_X,Vector3.ZERO)
const TRANSFER=.43
# Half angles on paired roll/link joints. Carry's four fingertips already
# lie on the bottom plane. Turn the thumb up the OUTSIDE of the rubber foot
# to the near upright, below both the display and the side input.
const THUMB={
	"ThumbBase":Vector3(-.465,-.536,.34),
	"ThumbMid":Vector3(-.05,-.1,-.1),
	"ThumbTip":Vector3(-.02,-.03,-.1)
}
var from_tray=Transform3D.IDENTITY
var receipt=-INF
var lifted=-INF
var epoch=-1
var wall=0.

static func install(poses: AnimationPlayer):
	var clip: Animation=poses.get_animation(&"Carry").duplicate()
	for i in clip.get_track_count():
		if clip.track_get_type(i)!=Animation.TYPE_ROTATION_3D: continue
		var path=clip.track_get_path(i)
		if not path.get_subname_count(): continue
		var key=str(path.get_subname(0)).trim_suffix("Roll")
		if not THUMB.has(key): continue
		var v=THUMB[key]
		var bend=Basis(Vector3.BACK,v.z)*Basis(Vector3.UP,v.y)*Basis(Vector3.RIGHT,v.x)
		clip.track_set_key_value(i,clip.track_get_key_count(i)-1,bend.get_rotation_quaternion())
	var library=AnimationLibrary.new()
	library.add_animation(&"Support",clip)
	poses.add_animation_library(&"LoanPack",library)

# Sample the original pack once, at the handoff between the two lenses.
# The pan slides back independently. Never chase it or replay a saved grant.
func collect(view,drawer,model: Node3D,now: float):
	if drawer==null or drawer.taken==receipt or now<drawer.taken or now-drawer.taken>.34: return
	if view.player.held_item.phase!="raising" or not drawer.base.is_visible_in_tree(): return
	receipt=drawer.taken
	var source=drawer.loadout.get_node("portable_power")
	var body=model.get_child(0)
	var center=source.to_global(body.transform.affine_inverse().origin)
	var cam=view.player.camera
	if not cam.is_position_in_frustum(center): return
	var rect=cam.get_viewport().get_visible_rect()
	var uv=(cam.unproject_position(center)-rect.position)/rect.size
	var lens=view.view_camera
	var local=cam.get_camera_transform().affine_inverse()
	var depth=-(local*center).z*body.scale.x*lens.get_camera_projection().y.y/cam.get_camera_projection().y.y
	# A high aim cannot extend the sleeves beyond their open shoulders.
	# Keep the sightline while limiting reach against the lower frustum.
	var reach=minf(1.06,.535/maxf(.1,1.-uv.y))
	var at=lens.project_position(uv*Vector2(view.viewport.size),clampf(depth,.53,reach))
	from_tray=Transform3D((local.basis*source.global_basis).orthonormalized(),at)
	lifted=now

func pose(view,chapter,model: Node3D,shift: Vector3,lower: Vector3,stow: float) -> Transform3D:
	wall=0.
	var age=INF
	if is_instance_valid(chapter) and chapter.active:
		var fuel=chapter.five_day.fuel
		var socket=fuel.charge_panel.target
		if is_instance_valid(socket):
			# Leave the harness its own left hand before the plug can rise.
			wall=1.-smoothstep(2.75,4.,socket.global_position.distance_to(view.player.camera.global_position))
			var plug=fuel.charge_panel.plug
			if is_instance_valid(plug) and plug.hand!=null and plug.hand.visible(): wall=1.
		if chapter.public.get("five_day",{}).get("event","")=="D2-03":
			if epoch!=chapter.session_clock_epoch:
				epoch=chapter.session_clock_epoch
				receipt=-INF; lifted=-INF
			var now=float(chapter.public.total_time)
			collect(view,fuel.drawer,model,now)
			if fuel.drawer and receipt==fuel.drawer.taken: age=now-lifted
	var at=Vector3(.259,-.186,-.89).lerp(Vector3(.337,-.211,-.916),wall)
	var angles=Vector3(.03,-.392,-.034).lerp(Vector3(.13,-.062,-.042),wall)
	var rotation=Basis.from_euler(angles+Vector3(-.12,.04,-.1)*stow)*Basis(Vector3.UP,PI)
	var ready=Transform3D(rotation,at+shift*.61+lower)
	if age<0. or age>=TRANSFER: return ready
	# Clear the lip before drawing back. Settle under load, without a
	# camera impulse or a delayed switch if the player puts it straight away.
	var held=view.player.held_item
	var draw=clampf(age/held.RAISE_TIME,.001,1.)
	var released=1.-smoothstep(0.,draw,1.-held.lowered)
	var take=lerpf(smoothstep(.055,.36,age),1.,released)
	var carry=from_tray.interpolate_with(ready,take)
	var heave=smoothstep(0.,.115,age)*(1.-smoothstep(.115,.31,age))
	var settle=smoothstep(.24,.35,age)*(1.-smoothstep(.35,TRANSFER,age))
	carry.origin+=Vector3(0,.044,.026)*heave+Vector3.DOWN*.012*settle
	carry.basis=Basis(Vector3.RIGHT,.067*heave-.021*settle)*carry.basis
	return carry

static func support(view,palm,base: Transform3D,release: float) -> float:
	if not palm.poses.has_animation(CLIP): install(palm.poses)
	var seat=Vector3(.0865,-.0005,.046)+Vector3(.051,-.246,.052)*release
	var target=base*Transform3D(Basis(Vector3.UP,-.84),seat)
	var error=palm.place(target,CLIP,1.)
	var lens=view.view_camera
	view.tuck_sleeve(lens.global_position,Vector3(0,1,-1./lens.get_camera_projection().y.y).normalized(),palm)
	return error+palm.model.global_position.distance_to(target.origin)

func hold(view,shown: Node3D):
	# Rebase at RubberFeet, in metres with +Z towards the front panel.
	# Mirror the arm, never the lettering or the plug.
	var body=shown.get_child(0)
	var base=Transform3D(body.global_basis.orthonormalized()*Basis(Vector3.UP,PI),body.global_position)
	view.grip_error=support(view,view.hand,base,0.)
	var spare=view.driver_hand
	if wall>=1. or view.contact.age>=0. or (is_instance_valid(spare.model) and spare.model.visible): return
	if not is_instance_valid(spare.model): spare.build(view.player)
	spare.match_sleeve(view.hand)
	spare.model.show()
	view.driver_error=support(view,spare,MIRROR*base*MIRROR,wall)
	spare.model.global_transform=MIRROR*spare.model.global_transform
