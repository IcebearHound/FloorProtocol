extends Node3D
## Shared +Z sheet frame. One path in millimetres drives both nib and ink.
const Pen=preload("res://scripts/campaign/intake_pen.gd")
const Pinch=preload("res://scripts/campaign/pliers_pinch.gd")
const DEPTH=.0023
var pen: MeshInstance3D
var ink: ImmediateMesh
var strokes=[]
var progress=-1.
var rise=0.
var nib=Vector3.ZERO
var contact=false
var pinch

func caption(text: String,x: float,y: float,width: float) -> Label3D:
	var label=Label3D.new()
	label.font=load("res://assets/fonts/NotoSansCJKsc-Regular.otf")
	label.font_size=48; label.outline_size=0; label.modulate=Color("263c43")
	label.text=text
	label.pixel_size=minf(12.,width/maxi(1,text.length()))/48000.
	label.position=Vector3(x,-y,2.)*.001
	add_child(label)
	return label

func mount_tools():
	pen=Pen.attach(self,"WritingPen")
	ink=ImmediateMesh.new()
	var marks=MeshInstance3D.new(); marks.name="BallpointInk"; add_child(marks)
	marks.mesh=ink
	var material=StandardMaterial3D.new()
	material.albedo_color=Color("173577")
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.roughness=.87
	marks.material_override=material

func set_layers(layer: int):
	for child in get_children():
		preload("res://scripts/render_layers.gd").set_mask(child,layer)
		child.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		child.gi_mode=GeometryInstance3D.GI_MODE_DISABLED

func stroke(points: Array,x: float,y: float,start: float,stop: float):
	var line=Curve2D.new()
	line.bake_interval=.65
	for i in range(0,points.size(),2):
		line.add_point(Vector2(x+points[i],-y-points[i+1]))
	strokes.append({"start":start,"stop":stop,"line":line})

func point(at: Vector2) -> Vector3:
	return Vector3(at.x*.001,at.y*.001,DEPTH)

func trace(line: Curve2D,amount: float) -> Vector3:
	var path=line.get_baked_points()
	var distance=line.get_baked_length()*amount
	var end=line.sample_baked(distance)
	if distance<.01: return point(end)
	ink.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var length=0.
	for i in path.size():
		var at=path[i]
		if i>0: length+=path[i-1].distance_to(at)
		var dir=path[mini(i+1,path.size()-1)]-path[maxi(i-1,0)]
		var edge=dir.orthogonal().normalized()*(.74+.09*sin(length*.37))
		if length>=distance: at=end
		ink.surface_add_vertex(point(at+edge))
		ink.surface_add_vertex(point(at-edge))
		if length>=distance: break
	ink.surface_end()
	return point(end)

func draw_to(t: float):
	progress=t; contact=false; ink.clear_surfaces()
	var last=Vector3(-.060,-.075,.042); var previous=0.
	for row in strokes:
		if t<row.start:
			# Lift between digits and rows. Never draw the intervening diagonal.
			var u=smoothstep(previous,row.start,t)
			nib=last.lerp(point(row.line.get_point_position(0)),u)+Vector3.BACK*.009*sin(PI*u)
			return
		last=trace(row.line,clampf((t-row.start)/(row.stop-row.start),0.,1.))
		if t<=row.stop:
			nib=last; contact=true
			return
		previous=row.stop
	nib=last+Vector3(.026,-.016,.038)*smoothstep(previous,1.,t)

func pose_pen(t: float,active: bool,delta: float,close_up: bool) -> bool:
	if t!=progress: draw_to(t)
	# On a short pause the tip lifts off the last mark before the sheet
	# lowers. Neither the release nor picking it up again lays down ink.
	rise=move_toward(rise,1. if active else 0.,delta*7.) if close_up else float(active)
	pen.visible=rise>0.
	if not active: contact=false
	if not pen.visible: return false
	pen.position=nib if active else nib+Vector3(.014,-.007,.026)*(1.-rise)
	var barrel=Vector3(.67+.06*sin(t*TAU*3.),.09+.075*cos(t*TAU*5.),.74).normalized()
	pen.basis=Basis(Quaternion(Vector3.UP,barrel))
	return true

func view_hands(view):
	var sheet=get_parent() as Node3D
	var left=view.driver_hand; var right=view.hand
	if not is_instance_valid(left.model): left.build(view.player)
	left.match_sleeve(right); left.model.show()
	var mirror=Transform3D(Basis.FLIP_X,Vector3.ZERO)
	var corner=(mirror*sheet.global_transform*mirror).translated_local(Vector3(.13,-.095,0))
	view.driver_error=left.place(corner,"Paper",1.)
	left.model.global_transform=mirror*left.model.global_transform
	# Close the existing skinned thumb and index finger onto the ferrule.
	var seat=pen.to_global(Vector3.UP*.043)
	if pinch==null:
		right.place(Transform3D.IDENTITY,"Pliers",1.)
		pinch=Pinch.new(right)
	var turn=pinch.frame(Vector3(.73,.683,0).normalized())
	view.grip_error=right.place(Transform3D(turn,seat),"Pliers",1.)
	pinch.close(right,1.)
	var pads=pinch.index_pad(right).lerp(pinch.thumb_pad(right),.5)
	right.model.global_position+=seat-pads
	# The next unrelated grip must resample the unmodified clip.
	right.curl=-1.
	var bottom=Vector3(0,1,-1./view.view_camera.get_camera_projection().y.y).normalized()
	view.tuck_sleeve(view.view_camera.global_position,bottom,right,seat)
	view.player.held_arms.show()

func world_hands(equipment):
	# Pose both real arms in the same card frame used by the nib. The sheet
	# stays chest-high even on the shorter and crouching resident rigs.
	var actor=equipment.actor
	var face=actor.global_basis.orthonormalized()*Basis(Vector3.UP,PI)*Basis.from_euler(Vector3(-.92,-.05,.04))
	var center=actor.to_global(Vector3(.024,.83 if equipment.player.crouching else 1.19,.375))
	var sheet=get_parent() as Node3D
	sheet.global_transform=Transform3D(face,center)
	for side in ["left","right"]:
		var writing=side=="right"
		var fingers=(Vector3(-.8,.36,-.46) if writing else Vector3(.83,.54,-.14)).normalized()
		var palm=(Vector3(-.49,-.77,-.37) if writing else Vector3.BACK).slide(fingers).normalized()
		var frame=face*Basis(palm,fingers,palm.cross(fingers))
		var at=pen.to_global(Vector3.UP*.047) if writing else sheet.to_global(Vector3(-.123,-.076,0))
		var target=at-frame*(Vector3(.035,.097,-.024) if writing else Vector3(.004,.091,0))
		equipment.reach_with_clavicle(equipment.chains[side],target)
		equipment.solve(side,target)
		equipment.orient_grip(side,frame)
