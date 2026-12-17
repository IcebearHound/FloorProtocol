extends Node3D
## The shopkeeper's last sale is the working lamp in the player's hand.
## These two loose cells really sit in a clear sack on the other side of the
## display window. No extra inventory, floating label or evidence camera.
const Cast=preload("res://scripts/campaign/casting_surface.gd")
const GRIP=Vector3(.136,1.444,.375)
const HEIGHT=.192
var grip
var sack
var rest=0.
var clock=0.
var lifting=true

func install(person: Node3D):
	name="ShopEvidenceBag"
	person.add_child(self)
	sack=preload("res://scripts/campaign/five_day_assets.gd").instantiate("transparent_bag")
	add_child(sack)
	for n in sack.get_children():
		if n is MeshInstance3D: n.hide()
	fold_film()
	var trim=Cast.new()
	# The split handles converge on the wrists. Pale seams catch the beam.
	for side in [-1.,1.]:
		for z in [-.047,.047]:
			trim.tube([Vector3(side*.102,.075,z),Vector3(side*.126,.118,.014),Vector3(side*GRIP.x,HEIGHT,.002)],.007,Color("e1e4cb"),Cast.GLAZE)
		trim.rod(Vector3(side*GRIP.x-.025,HEIGHT,0),Vector3(side*GRIP.x+.025,HEIGHT,0),.011,Color("e9e4d1"),Cast.GLAZE)
	trim.attach(sack,"Loops")
	for i in 2: cell(i)
	seat()

func fold_film():
	var tool=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows=[
		Vector3(.091,-.082,.031),Vector3(.126,-.056,.056),Vector3(.116,.011,.057),
		Vector3(.142,.079,.052),Vector3(.118,.103,.036)]
	for side in [-1,1]:
		for j in rows.size():
			var row=rows[j]
			for i in 19:
				var t=i/18.
				var fold=sin(2.765*i+.51*j)*.007+cos(2.255*i-.53*j)*.004
				var x=side*(2.*t-1.)
				var ends=smoothstep(.73,1.,absf(x))
				tool.set_uv(Vector2(t,(.108-row.y)*5.))
				tool.add_vertex(Vector3(x*row.x,row.y+fold,side*(row.z+fold)*(1.-ends)))
				if i==0 or j==0: continue
				var k=j*19+i+(95 if side==1 else 0)
				for slot in [k-20,k-1,k,k,k-19,k-20]: tool.add_index(slot)
	tool.generate_normals()
	var m=StandardMaterial3D.new()
	m.albedo_texture=preload("res://assets/fieldwork/carriage_condensation.png")
	m.albedo_color=Color(1.16,1.27,1.23,.27)
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.roughness=.29
	m.metallic_specular=.75
	tool.set_material(m)
	var sleeve=sack.get_node("TranslucentBag")
	sleeve.position=Vector3.ZERO
	sleeve.mesh=tool.commit()
	sleeve.material_override=null
	sleeve.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sleeve.show()

func cell(index: int):
	var b=Cast.new()
	var neck=Vector3(0,.033,0)
	var tube_color=Color("193253")
	b.turn(Vector3.ZERO,[Vector2(.024,-.056),Vector2(.027,-.053),Vector2(.027,.028)],tube_color,Cast.GLAZE)
	b.turn(Vector3.ZERO,[Vector2(.027,.028),Vector2(.027,.051),Vector2(.022,.056),Vector2(0,.056)],Color.WHITE,Cast.ORANGE)
	b.turn(Vector3.ZERO,[Vector2(.028,-.056),Vector2(.028,-.05)],Color.WHITE,Cast.ZINC)
	b.rod(Vector3(0,-.058,0),Vector3(0,-.055,0),.024,Color.WHITE,Cast.ZINC)
	b.rod(neck,Vector3(0,.062,0),.011,Color.WHITE,Cast.ZINC)
	b.box(Vector3(0,-.004,.027),Vector3(.031,.006,.0015),Color.WHITE,Cast.PAINT)
	b.box(Vector3(0,-.004,.027),Vector3(.006,.031,.0015),Color.WHITE,Cast.PAINT)
	var cell_body=b.attach(sack,"Cell"+str(index))
	cell_body.position=Vector3(-.048 if index==0 else .041,-.012,.004)
	cell_body.rotation.z=.51 if index==0 else -.21
	cell_body.rotation.y=.14 if index==0 else -.18

func seat():
	position=Vector3(0,GRIP.y-HEIGHT,GRIP.z)
	var avatar=get_parent().avatar
	if not is_instance_valid(avatar.skeleton): return
	grip=preload("res://scripts/campaign/linen_grip.gd").new()
	grip.bind(avatar,GRIP)

func _process(delta):
	if not is_instance_valid(grip):
		seat()
		return
	clock+=delta
	rest=move_toward(rest,0. if lifting else 1.,delta*2.25)
	var ease=smoothstep(0.,1.,rest)
	var wrist=GRIP.lerp(Vector3(.173,1.107,.297),ease)
	wrist.y+=.009*sin(clock*2.75)+ease*.025*sin(clock*8.73)
	grip.handle=wrist
	rotation.x=.065*sin(clock*2.35)+ease*.15*sin(clock*8.91)
	position=Vector3(0,wrist.y,wrist.z)-basis.y*HEIGHT
