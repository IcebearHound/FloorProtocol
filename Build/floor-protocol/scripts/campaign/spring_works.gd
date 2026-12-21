extends "res://scripts/campaign/casting_surface.gd"
## Floor-standing cold-water dispenser, in metres. Origin is the floor,
## centre of the cabinet; +Z is the face. Water, lever and meniscus are
## per-station, the castings and cylinder are shared by all four locations.
const Source=preload("res://scripts/campaign/spring_bottle.gd")
const CREAM=Color("f0eddf")
const COOL=Color("367d97")
const SLATE=Color("24434a")
const LIP=Vector3(.100,1.1,.300)
const TRAY=.805
const BOTTLE=Vector3(0,1.316,0)
const HANDLE=Vector3(.10,1.160,.291)
const JUG=preload("res://shaders/reserve_jug.gdshader")

func body():
	# Under-pan with four rubber feet. The lip returns behind the front door.
	for x in [-.164,.164]:
		for z in [-.155,.155]:
			rod(Vector3(x,0,z),Vector3(x,.047,z),.026,INK,PAINT,18)
	soft(Vector3(0,.06,0),Vector3(.403,.066,.425),.026,SLATE)
	soft(Vector3(0,.396,0),Vector3(.426,.645,.446),.028,CREAM)
	soft(Vector3(0,.718,0),Vector3(.403,.018,.425),.024,SLATE)
	soft(Vector3(0,.744,0),Vector3(.428,.047,.447),.026,CREAM)
	for side in [-1.,1.]:
		for i in 6:
			var vent=Vector3(side*.213,.171+i*.024,-.058)
			box(vent,Vector3(.002,.013,.19),SLATE)
			soft(vent+Vector3(.003*side,.006,0),Vector3(.009,.011,.195),.003,CREAM.darkened(.08))
	casting(Vector3(0,.396,.222),Vector3(.369,.578,.013),.026,IRON)
	casting(Vector3(0,.397,.228),Vector3(.358,.564,.016),.025,JADE)
	casting(Vector3(0,.598,.236),Vector3(.182,.048,.006),.018,IRON)
	casting(Vector3(0,.61,.25),Vector3(.178,.027,.032),.012,ZINC)
	casting(Vector3(0,.607,.265),Vector3(.162,.012,.007),.006,PAINT,CREAM)
	for i in 5:
		casting(Vector3(0,.176+i*.024,.237),Vector3(.226,.012,.004),.006,IRON)
		casting(Vector3(0,.182+i*.024,.24),Vector3(.229,.009,.01),.004,JADE)
	# Two raised flutes down either side of the filler cavity.
	soft(Vector3(0,.963,-.061),Vector3(.424,.412,.321),.026,CREAM)
	casting(Vector3(0,.96,.102),Vector3(.361,.382,.012),.037,IRON)
	for i in 18:
		casting(Vector3(-.153+i*.018,.956,.109),Vector3(.009,.322,.006),.004,ZINC,SHADE)
	for s in [-1.,1.]:
		soft(Vector3(s*.196,.97,.105),Vector3(.034,.45,.23),.014,CREAM)
		casting(Vector3(s*.196,.969,.221),Vector3(.017,.34,.009),.008,ZINC)
		stud(Vector3(s*.196,.814,.225),.47)
	soft(Vector3(0,1.218,0),Vector3(.432,.179,.457),.027,CREAM)
	soft(Vector3(0,1.31,0),Vector3(.434,.015,.461),.028,SLATE)
	soft(Vector3(0,1.326,0),Vector3(.437,.025,.463),.026,CREAM)
	turn(Vector3(0,1.337,0),[Vector2(.176,0),Vector2(.171,.009),Vector2(.149,.018),Vector2(.083,.019),Vector2(.071,.009)],SLATE,PAINT,48)
	turn(Vector3(0,1.345,0),[Vector2(.175,0),Vector2(.17,.004),Vector2(.163,.005)],Color.WHITE,ZINC,48)
	casting(Vector3(0,1.219,.229),Vector3(.385,.112,.009),.024,IRON)
	casting(Vector3(0,1.22,.234),Vector3(.375,.100,.009),.019,JADE)
	# The red tap is capped. Only the cold side dispenses water.
	for x in [-.164,.164]: stud(Vector3(x,1.221,.238),.52)
	for i in 3:
		var at=Vector3(-.116+i*.028,1.218,.24)
		rod(at,at+Vector3.BACK*.005,.008,SLATE,PAINT,18)
		rod(at+Vector3.BACK*.004,at+Vector3.BACK*.007,.0055,[Color("ac5737"),Color("6e9893"),Color("29729b")][i],GLAZE,18)
	for i in 4:
		var ring=Vector3(.018+i*.021,1.216,.243)
		soft(ring,Vector3(.009,.04,.008),.003,CREAM,PAINT,Basis(Vector3.BACK,-.36))
	casting(Vector3(.118,1.218,.242),Vector3(.036,.046,.011),.012,IRON)
	casting(Vector3(.118,1.218,.248),Vector3(.023,.034,.009),.009,PAINT,Color("c45d34"))
	# Tray dropped within the folded edge; its slats physically support the bottle.
	soft(Vector3(0,.782,.229),Vector3(.427,.034,.302),.034,SLATE)
	soft(Vector3(0,.776,.227),Vector3(.435,.025,.305),.036,CREAM)
	for i in 22:
		soft(Vector3(-.1785+i*.017,TRAY-.004,.239),Vector3(.008,.008,.235),.003,Color.WHITE,ZINC)
	for x in [-.126,.126]:
		soft(Vector3(x,.739,.240),Vector3(.036,.074,.079),.012,SLATE)
	# Brushed collars, water outlets and pivot pins.
	for s in [-1.,1.]:
		var tint=Color("ac493b") if s<0 else COOL
		var x=s*.1
		rod(Vector3(x,1.109,.176),Vector3(x,1.109,.272),.031,SLATE,PAINT,24)
		rod(Vector3(x,1.109,.222),Vector3(x,1.109,.263),.036,Color.WHITE,ZINC,24)
		soft(Vector3(x,1.127,.292),Vector3(.072,.053,.109),.020,CREAM,GLAZE)
		soft(Vector3(x,1.146,.29),Vector3(.074,.014,.107),.021,tint,GLAZE)
		rod(Vector3(x,1.148,.29),Vector3(x,1.165,.29),.017,Color.WHITE,ZINC,20)
		rod(Vector3(x,1.1,LIP.z),Vector3(x,1.116,LIP.z),.017,Color.WHITE,ZINC,24)
		rod(Vector3(x,1.099,LIP.z),Vector3(x,1.106,LIP.z),.009,SLATE,PAINT,20)
		if s<0.: cap_handle(Vector3(x,1.16,.291),tint)
	# Stamped scale on the cold return, visible beside the stream.
	for i in 9:
		box(Vector3(.196,.862+i*.027,.226),Vector3(.014 if i%4==0 else .009,.003,.002),SLATE)

func cap_handle(at: Vector3,tint: Color):
	rod(at-Vector3.RIGHT*.026,at+Vector3.RIGHT*.026,.014,Color.WHITE,ZINC,18)
	soft(at+Vector3(0,.012,.043),Vector3(.055,.022,.105),.01,tint,GLAZE)
	for i in 4:
		soft(at+Vector3(0,.023,.052+i*.009),Vector3(.048,.005,.004),.001,tint.lightened(.19),GLAZE)


func vessel() -> ArrayMesh:
	# The label is printed half way round a straight band, not floating
	# in front of the bottle. The rolled shoulders deliberately catch light.
	var wall_mesh=ArrayMesh.new()
	var st=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var polymer=ShaderMaterial.new()
	polymer.shader=JUG; polymer.set_shader_parameter("dew",Source.DEW)
	st.set_material(polymer)
	var profile=[Vector2(.056,.002),Vector2(.057,.037),Vector2(.064,.048),
		Vector2(.111,.063),Vector2(.144,.078),Vector2(.153,.091),Vector2(.159,.103)]
	for height in [.108,.135,.338,.365,.396]:
		for knot in [Vector2(.16,0),Vector2(.169,.003),Vector2(.172,.006),Vector2(.172,.013),Vector2(.167,.017),Vector2(.160,.021)]:
			profile.append(knot+Vector2(0,height))
	profile.append_array([Vector2(.159,.426),Vector2(.151,.441),Vector2(.139,.45),Vector2(.124,.453),Vector2(.108,.449),Vector2(.045,.444),Vector2(0,.439)])
	var n=56
	for i in profile.size():
		var section=profile[i]
		var tangent=(profile[mini(i+1,profile.size()-1)]-profile[maxi(i-1,0)]).normalized()
		for k in n:
			var dir=Vector3(cos(TAU*k/n),0,sin(TAU*k/n))
			st.set_normal(dir*tangent.y-Vector3.UP*tangent.x)
			st.add_vertex(dir*section.x+Vector3.UP*section.y)
			if i==0: continue
			var last=(i-1)*n+k; var next=(i-1)*n+(k+1)%n
			st.add_index(last); st.add_index(next); st.add_index(last+n)
			if section.x>0.:
				st.add_index(next); st.add_index(next+n); st.add_index(last+n)
	st.commit(wall_mesh)
	var wrap=SurfaceTool.new(); wrap.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paper=StandardMaterial3D.new(); paper.albedo_texture=Source.LABEL; paper.roughness=.42
	paper.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	wrap.set_material(paper)
	for j in 33:
		var u=j/32.
		var normal=Vector3.BACK.rotated(Vector3.UP,(u-.5)*2.27)
		for side in 2:
			wrap.set_normal(normal)
			wrap.set_uv(Vector2(u,1.-side))
			wrap.add_vertex(normal*.161+Vector3.UP*(.183+.121*side))
		if j>0:
			for ix in [0,1,2,2,1,3]: wrap.add_index((j-1)*2+ix)
	wrap.commit(wall_mesh)
	return wall_mesh

func scales():
	# Raised tick marks at each of the eight stops follow the profile
	# above and below the printed band.
	for i in range(1,9):
		var rot=Basis(Vector3.UP,-1.28)
		box(rot*Vector3(0,.085+.043*i,.161),Vector3(.038 if i%4==0 else .017,.002,.003),CREAM,PAINT,rot)

static func cast_parts() -> Array:
	var base=new(); base.body()
	var lever=new(); lever.cap_handle(Vector3.ZERO,COOL)
	var marks=new(); marks.scales()
	return [base.bake(),lever.bake(),base.vessel(),marks.bake()]

static func fit(map: Node3D):
	var designs=[]
	for holder in map.get_node("Buildings").get_children():
		var anchor=holder.get_node_or_null("WaterDispenser")
		if not is_instance_valid(anchor) or holder.has_node("SpringWorks"): continue
		for target in holder.get_children():
			if not target is Area3D or not str(target.get_meta("campaign_target","")).begins_with("water_"): continue
			var key=str(target.get_meta("campaign_target"))
			var reserve=holder.get_children().filter(func(n):
				return n.get_meta("water_source","")==key or n.get_meta("facility","")=="water_bottle")
			if reserve.is_empty(): continue
			# The apartment has a rebuilt tank and an obsolete pour point
			# from before it was rotated. Use the collar above the original
			# solid as centre and carry the visual pour point with the tap.
			var seat=reserve.front().global_position
			seat.y=anchor.global_position.y
			var row=Station.new()
			row.name="SpringWorks"; holder.add_child(row)
			row.global_transform=Transform3D(anchor.global_basis.orthonormalized(),seat)
			target.set_meta("spout",holder.to_local(row.to_global(LIP)))
			var meshes=anchor.find_children("*","MeshInstance3D",true,false)
			var layer=meshes.front().layers
			for n in meshes: n.hide()
			for n in reserve.front().find_children("*","MeshInstance3D",true,false): n.hide()
			if designs.is_empty(): designs=cast_parts()
			row.build(designs,layer,key)
			break

class Station extends Node3D:
	var key: String
	var jug: MeshInstance3D
	var lever: MeshInstance3D
	var portions=-1
	var volume=-1.

	func part(design: ArrayMesh,tag: String,at: Vector3,layer: int) -> MeshInstance3D:
		var mesh=MeshInstance3D.new()
		mesh.name=tag; mesh.mesh=design; mesh.layers=layer
		mesh.position=at; mesh.visibility_range_end=22.
		if tag!="Enclosure":
			mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mesh)
		return mesh

	func build(designs: Array,layer: int,station: String):
		key=station
		part(designs[0],"Enclosure",Vector3.ZERO,layer)
		lever=part(designs[1],"DrawPaddle",HANDLE,layer)
		jug=part(designs[2],"Reserve",BOTTLE,layer)
		part(designs[3],"Gradations",BOTTLE,layer)

	func show_level(remaining: int,pressure: float,dt: float):
		portions=remaining
		var next=float(remaining) if volume<0. or remaining>volume else move_toward(volume,float(remaining),dt*3.)
		if next!=volume:
			volume=next
			jug.set_instance_shader_parameter("portions",volume)
		if not is_equal_approx(lever.rotation.x,pressure*.21): lever.rotation.x=move_toward(lever.rotation.x,pressure*.21,dt*4.)
