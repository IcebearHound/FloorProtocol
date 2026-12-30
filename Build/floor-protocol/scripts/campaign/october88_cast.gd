extends "res://scripts/campaign/casting_surface.gd"
## Front is +Z. One cast per assembly; only the paper, lenses and shears
## move separately. The circular prints trim the sheet in UV, not alpha.
const ENAMEL=preload("res://assets/october88/enamel.png")
const SEALS=preload("res://assets/october88/doors.png")
const TYPE=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const BLUE=Color("234991")
const NIGHT=Color("101f40")
const CREAM=Color("f9e4b8")
const SILK=Color("de271d")
const VARNISH=Color("9d2117")
const GOLD=Color("ffbb55")
const YELLOW=Color("ffe4a1")
const PLATES=[0,316,629,943,1254]

static func pivot(parent: Node3D,key: String,at: Vector3,yaw=.0) -> Node3D:
	var part=Node3D.new()
	part.name=key
	part.transform=Transform3D(Basis(Vector3.UP,yaw),at)
	parent.add_child(part)
	return part

static func letters(parent: Node3D,at: Vector3,text: String,height: float,tint: Color=CREAM) -> Label3D:
	var label=Label3D.new()
	label.name="Engraving"
	label.font=TYPE; label.font_size=56; label.pixel_size=height/56.; label.outline_size=0
	label.position=at; label.modulate=tint; label.text=text
	label.visibility_range_end=9.
	label.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(label)
	return label

static func stock(texture: Texture2D,glow: float) -> StandardMaterial3D:
	var finish=StandardMaterial3D.new()
	finish.albedo_texture=texture; finish.roughness=.56
	finish.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	finish.texture_repeat=false
	finish.emission_enabled=true
	finish.emission=Color.WHITE
	finish.emission_texture=texture
	finish.emission_energy_multiplier=glow
	return finish

static func paper(parent: Node3D,at: Vector3,size: Vector2,texture: Texture2D,glow:=.32) -> MeshInstance3D:
	var holder=MeshInstance3D.new()
	var leaf=QuadMesh.new()
	leaf.size=size
	holder.mesh=leaf
	holder.name="Cutting"
	holder.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.position=at; holder.material_override=stock(texture,glow)
	holder.visibility_range_end=14.
	parent.add_child(holder)
	return holder

static func sign_at(parent: Node3D,at: Vector3,width: float,row: int) -> MeshInstance3D:
	var plate=paper(parent,at,Vector2(width,width*.25),ENAMEL,.43)
	var skin=plate.material_override as StandardMaterial3D
	skin.uv1_scale=Vector3(.996,(PLATES[row+1]-PLATES[row]-4.)/1254.,1.)
	skin.uv1_offset=Vector3(.002,(PLATES[row]+2.)/1254.,0.)
	return plate

func seal(parent: Node3D,at: Vector3,index: int,r: float,sheet: Texture2D=SEALS,columns:=3.) -> MeshInstance3D:
	turn(at,[Vector2(r*1.10,-.024),Vector2(r*1.10,.01),Vector2(r*1.05,.021),
		Vector2(r,.021),Vector2(r,.01),Vector2(0,.01)],Color.WHITE,COPPER,48,FACE)
	var face=MeshInstance3D.new()
	var tool_face=SurfaceTool.new()
	tool_face.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 65:
		var v=Vector2.ZERO if i==64 else Vector2.from_angle(TAU*i/64.)
		tool_face.set_uv(Vector2((index+.5+.49*v.x)/columns,.5-.49*v.y))
		tool_face.set_normal(Vector3.BACK)
		tool_face.add_vertex(at+Vector3(v.x*r,v.y*r,.013))
	for i in 64:
		tool_face.add_index(64); tool_face.add_index((i+1)%64); tool_face.add_index(i)
	face.mesh=tool_face.commit(); face.material_override=stock(sheet,.36)
	face.name="Woodcut"
	face.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.visibility_range_end=13.
	parent.add_child(face)
	return face

func jewel(parent: Node3D,at: Vector3,r: float,tint: Color) -> StandardMaterial3D:
	rod(at,at+Vector3.BACK*.017,r*1.32,Color.WHITE,COPPER,20)
	rod(at+Vector3.BACK*.017,at+Vector3.BACK*.021,r*1.14,NIGHT,RUBBER,20)
	var eye=MeshInstance3D.new()
	var glass=SphereMesh.new()
	glass.radius=r; glass.height=r*2.; glass.radial_segments=16; glass.rings=8
	eye.mesh=glass; eye.position=at+Vector3.BACK*.021; eye.scale.z=.56
	eye.visibility_range_end=14.
	eye.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lens=StandardMaterial3D.new()
	lens.albedo_color=tint.darkened(.58); lens.roughness=.18
	lens.emission_enabled=true; lens.emission=tint; lens.emission_energy_multiplier=.0
	eye.material_override=lens
	parent.add_child(eye)
	return lens

static func pool(parent: Node3D,at: Vector3,power:=.59):
	var light=OmniLight3D.new()
	light.position=at
	light.light_color=Color("ffda91"); light.omni_range=2.03
	light.light_energy=power; light.light_specular=.24
	light.distance_fade_enabled=true; light.distance_fade_begin=6.; light.distance_fade_length=2.5
	parent.add_child(light)
