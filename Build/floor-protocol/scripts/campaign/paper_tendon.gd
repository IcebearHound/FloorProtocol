extends Node3D
## Four continuous coils of thermal paper. Geometry is local to the lid;
## the visible fingertips never go past the authoritative recipient.
const Suit=preload("res://scripts/campaign/airless.gd")
const SEGMENTS=38
var paper: MeshInstance3D
var ink: ShaderMaterial
var wrist: MeshInstance3D
var fingers: Suit.Hand
var ext=0.
var roll=0.
var fed=false
var seen=""

static func impress(piece: MeshInstance3D,hand: bool) -> ShaderMaterial:
	if hand:
		piece.material_override.set_shader_parameter("printed",true)
		return piece.material_override
	var stamp=ShaderMaterial.new()
	stamp.shader=preload("res://shaders/ink_fingers.gdshader")
	piece.material_override=stamp
	return stamp

func assemble():
	name="SignForMe"
	paper=MeshInstance3D.new()
	paper.mesh=ImmediateMesh.new()
	paper.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paper.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	ink=ShaderMaterial.new()
	ink.shader=preload("res://shaders/parcel_paper.gdshader")
	add_child(paper)
	wrist=Suit.part(self,"wrist")
	fingers=Suit.grip(wrist,Vector3.DOWN*.414)
	impress(wrist,false)
	impress(fingers,true)

func draw_strip(index: int,tip: Vector3,x: Vector3,y: Vector3,t: float,pull: float):
	var geo=paper.mesh
	var length=tip.length()
	geo.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,ink)
	for i in SEGMENTS+1:
		var v=float(i)/SEGMENTS
		var f=sin(v*PI)
		var loop=TAU*(index*.25+v*(.23+.077*index+.116*length))+.37*sin(t*3.+index)
		var out=x*cos(loop)+y*sin(loop)
		var wide=-x*sin(loop)+y*cos(loop)
		var bend=.287+.063*cos(v*7.+index+.9*t)+.045*sin(t*4.+v*9.+index)
		var radius=.043+f*bend*(1.-pull*.37)*smoothstep(.04,.55,length)
		var point=tip*v+out*radius
		point.y+=f*(.092*sin(t*4.+index+.02*v)+.048)
		var edge=(wide+out*.53*sin(v*12.+index*4.5+t*4.)).normalized()*(.059+.031*float(index%2))
		for side in [-1.,1.]:
			geo.surface_set_normal(out)
			geo.surface_set_uv(Vector2(.5+.5*side,v*length))
			geo.surface_add_vertex(point+side*edge)
	geo.surface_end()

func follow(w,body,row: Dictionary,dt: float):
	var c=w.c
	var t=float(c.public.total_time)
	var box=w.visitors.fake_box
	global_position=box.global_position+Vector3.UP*.15 if is_instance_valid(box) else body.global_position+Vector3.UP*1.18
	var aim=row.end-global_position
	var axis=aim.normalized()
	var distance=aim.length()
	if distance<.13 or absf(axis.dot(Vector3.UP))>.988:
		hide()
		return
	var cue=c.public.five_day.world.actors.fake_courier.get("tell",{})
	var winding=cue.get("phase","")=="windup"
	var tug=clampf(1.-(float(cue.end)-t)/body.pursuit.TELL,0.,1.) if winding else 0.
	var length=clampf(row.paid-.3,0.,maxf(.01,distance-.36+.13*tug))
	if not fed and row.paid>.13 and row.id!=0:
		c.game.sound.spatial("lung_parcel",global_position,-16.)
		fed=true
	if row.id==0: fed=false
	var state=str(cue.get("phase",""))
	if seen!=state and winding: c.game.sound.spatial("lung_shutter",global_position,-18.)
	seen=state
	ext=move_toward(ext,length,dt*(15. if row.id==0 else 5.8))
	visible=ext>.047
	if not visible: return
	roll+=dt*(.33+1.64*tug)
	ink.set_shader_parameter("roll",fposmod(roll,1.))
	ink.set_shader_parameter("pull",tug)
	var scale_now=smoothstep(0.,.61,ext)*(1.03+.46*tug)
	var arm=scale_now*.414
	var x=axis.cross(Vector3.UP).normalized()
	var y=x.cross(axis)
	var palm=axis*maxf(.0,ext-.17*scale_now)+scale_now*(x*(.122+.044*sin(t*12.))+y*(.112+.043*cos(t*10.)))
	wrist.position=palm-axis*arm
	wrist.basis=Basis(Quaternion(Vector3.DOWN,axis))*Basis(Vector3.DOWN,1.7+.83*sin(t*4.3))*Basis.from_scale(Vector3.ONE*scale_now)
	fingers.rotation.x=.74+.27*sin(9.*t)-.59*tug
	fingers.rotation.z=.37*sin(5.2*t)
	fingers.reach(t,.28+.48*tug,.81-.26*tug,1.-tug)
	wrist.material_override.set_shader_parameter("printing",roll)
	fingers.material_override.set_shader_parameter("printing",roll)
	paper.mesh.clear_surfaces()
	for i in 4: draw_strip(i,palm-axis*.11*scale_now,x,y,t,tug)
