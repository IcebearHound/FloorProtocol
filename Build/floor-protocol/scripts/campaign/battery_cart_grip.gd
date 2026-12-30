extends RefCounted
## Forecourt trolley only. The cart marker is 13 mm in front of the
## axle. ForecourtIron.crate has an X knurl at z=.270, crest radius 34 mm.
const AXLE=Vector3(0,0,-.013)
const RADIUS=.034
const BORE=Vector3(0,.001,-.003)
const PAD_RADIUS=.013
const CLIP="BatteryCart/Push"
const LINKS=["Base","Mid","Tip"]
# Corrections in the Clutch wrist frame. Bring the four pads over the
# tread and turn the distal thumb across its underside, towards the index.
const TURN={
	"Index":[Vector3(-.17,0,0),Vector3(.14,0,0),Vector3(-.16,0,0)],
	"Middle":[Vector3(-.075,0,0),Vector3(.15,0,0),Vector3(-.03,0,0)],
	"Ring":[Vector3(-.04,0,0),Vector3(.12,0,0),Vector3(-.03,0,0)],
	"Little":[Vector3(.11,0,0),Vector3(.02,0,0),Vector3(.12,0,0)],
	"Thumb":[Vector3(.10,.17,0),Vector3(.94,0,-.69),Vector3(-.15,-.24,.05)]
}

# Keep the original opening, socket, cuff and reach. Give this hand its
# own clip so a cancellation straight into another Clutch cannot leak curl.
static func install(poses: AnimationPlayer):
	var clip: Animation=poses.get_animation(&"Clutch").duplicate()
	var tracks={}
	for i in clip.get_track_count():
		if clip.track_get_type(i)!=Animation.TYPE_ROTATION_3D: continue
		var path=clip.track_get_path(i)
		if path.get_subname_count(): tracks[str(path.get_subname(0))]=i
	for digit in TURN:
		var parent=Basis.IDENTITY
		for i in LINKS.size():
			var joint=digit+LINKS[i]
			var roll=tracks[joint+"Roll"]
			var link=tracks[joint]
			var a=clip.track_get_key_value(roll,clip.track_get_key_count(roll)-1)
			var b=clip.track_get_key_value(link,clip.track_get_key_count(link)-1)
			var base=Basis(a*b)
			var v=TURN[digit][i]
			var delta=Basis(Vector3.BACK,v.z)*Basis(Vector3.UP,v.y)*Basis(Vector3.RIGHT,v.x)
			var bend=parent.inverse()*delta*parent*base
			var half=Quaternion.IDENTITY.slerp(bend.orthonormalized().get_rotation_quaternion(),.5)
			for track in [roll,link]:
				var start=clip.track_get_key_value(track,0)
				for k in range(1,clip.track_get_key_count(track)):
					clip.track_set_key_value(track,k,start.slerp(half,clip.track_get_key_time(track,k)/clip.length))
			parent*=base
	var library=AnimationLibrary.new()
	library.add_animation(&"Push",clip)
	poses.add_animation_library(&"BatteryCart",library)

static func push(view,handle: Node3D,at: Vector3,uv: Vector2,age: float):
	var cam=view.player.camera
	var lens=view.view_camera
	var hand=view.hand
	view.prepare_hand(view.player.equipment)
	if not hand.poses.has_animation(CLIP): install(hand.poses)
	var local=cam.get_camera_transform().affine_inverse()
	var across=view.Contact.project_axis(cam,at,handle.global_basis.x,false,Vector3.RIGHT)
	var up=Vector3.BACK.cross(across)
	var away=local.basis*(-handle.global_basis.z)
	var roll=clampf(atan2(-away.z,away.dot(up)),.85,1.17)
	var frame=Basis(across,up,Vector3.BACK)*Basis(Vector3.RIGHT,-roll)
	# Match the two lenses' apparent cylinder radii without changing FOV
	# or scaling the arm. Limit travel at the edge of the allowed stance.
	var focal=lens.get_camera_projection().y.y
	var depth=-(local*at).z*focal*PAD_RADIUS/(cam.get_camera_projection().y.y*RADIUS)
	var seat=lens.project_position(uv*Vector2(view.viewport.size),clampf(depth,.49,.86))
	var center=Vector3(.27,-.46,-.36).lerp(seat,smoothstep(0.,.08,age))
	var target=Transform3D(frame,center-frame*BORE)
	view.grip_error=hand.place(target,CLIP,smoothstep(.04,.105,age),true)
	view.tuck_sleeve(lens.global_position,Vector3(0,1,-1./focal).normalized(),hand,center)
	view.player.held_arms.show()
