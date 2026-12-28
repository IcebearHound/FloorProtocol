extends SceneTree
## Bake the complete bed from the 781 planting records. Data on the source
## cards is not reliable under --headless. Height and soil are surveyed.
const Forms=preload("res://dev/lane_flowers.gd")
const Garden="res://scenes/neighborhood/courtyard_garden.scn"
const DYES={
	"rose":["c02c31","f8aca0","b52743"],
	"stock":["a787bd","f1cfdd","84659a"],
	"dahlia":["ee7a40","df5022","ffd065"],
	"gypsophila":["e4dde2","f3e9d8","f7eee5"],
	"feverfew":["fff4c8","feefd6","e5ddbb"],
	"carnation":["e78879","fbad9e","c95061"],
	"freesia":["ffc663","f2ba54","fff4d1"],
	"snapdragon":["c83538","f46442","9c2637"]
}

# A compact two-channel planting map in garden metres. One channel
# displaces the boundary between soil and lawn; one follows the roots.
const FIELD=Vector2(-56.,-48.)
const RES=Vector2i(1920,2000)
func tilth(records: Array) -> ImageTexture:
	var soil=PackedByteArray()
	soil.resize(RES.x*RES.y*2)
	for plant in records:
		var centre=(Vector2(plant.at[0],plant.at[1])-FIELD)*20.-Vector2.ONE*.5
		var span=20.*(.354+1.965*plant.radius)
		var d=ceili(span)+1
		var root=20.*(.068+.926*plant.radius)
		for y in range(maxi(0,floori(centre.y)-d),mini(RES.y,floori(centre.y)+d+1)):
			for x in range(maxi(0,floori(centre.x)-d),mini(RES.x,floori(centre.x)+d+1)):
				var delta=centre-Vector2(x,y)
				var r=delta.length()
				var field=smoothstep(span,.0,r)
				var shade=.61*smoothstep(root,.0,r)+.39*smoothstep(root*2.1,.0,r)
				var pos=2*(y*RES.x+x)
				soil[pos]=maxi(soil[pos],roundi(field*255))
				soil[pos+1]=maxi(soil[pos+1],roundi(shade*255))
	var image=Image.create_from_data(RES.x,RES.y,false,Image.FORMAT_RG8,soil)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _initialize():
	var output=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if output.is_empty():
		quit(2); return
	var source=load(Garden).instantiate()
	var bed=source.get_node("GardenLandscape/FlowerBeds")
	var manuscript=bed.get_meta("flowers")
	var bundle=Node3D.new()
	bundle.name="Flowering"
	var tool=RandomNumberGenerator.new()
	tool.seed=27091937
	var dye=ShaderMaterial.new()
	dye.shader=preload("res://shaders/curb_blossom.gdshader")
	dye.set_shader_parameter("pore",preload("res://assets/fieldwork/rain_limewash.png"))
	var forms={}
	var regions={}
	for key in DYES: forms[key]=Forms.new().cut(key)
	for row in manuscript:
		var key="%s_%02d"%[row.species,int(row.patch)]
		if not regions.has(key): regions[key]=[]
		regions[key].append(row)
	var count=0
	for key in regions:
		var rows=regions[key]
		var kind=rows[0].species
		var tile=MultiMeshInstance3D.new()
		tile.name=key
		var group=MultiMesh.new()
		group.mesh=forms[kind]
		group.transform_format=MultiMesh.TRANSFORM_3D
		group.use_custom_data=true
		group.instance_count=rows.size()
		var packed=PackedFloat32Array()
		var volume=AABB()
		for row in rows:
			var point=Vector3(row.at[0],row.soil,row.at[1])
			var h=row.height
			var w=row.radius/Forms.RADIUS
			var tint=Color(DYES[kind][row.variant-1])
			var xz=Vector2.from_angle(tool.randf_range(-PI,PI))*w
			packed.append_array(PackedFloat32Array([
				xz.x,0.,xz.y,point.x,0.,h,0.,point.y,-xz.y,0.,xz.x,point.z,
				tint.r,tint.g,tint.b,tool.randf()]))
			var radius=row.radius*1.56
			var offset=Vector3(radius,.003,radius)
			var stem=AABB(point-offset,offset*2.+Vector3.UP*h)
			volume=stem if volume.size==Vector3.ZERO else volume.merge(stem)
			count+=1
		group.buffer=packed
		group.custom_aabb=volume
		tile.multimesh=group
		tile.visibility_range_end=49.
		tile.visibility_range_end_margin=4.
		tile.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tile.material_override=dye
		bundle.add_child(tile)
		tile.owner=bundle
		# Only the close clusters need a directional shadow. Use the same
		# vertex stream and wind phase as their visible counterparts.
		var shadow=MultiMeshInstance3D.new()
		shadow.name="NearShade"
		shadow.multimesh=group
		shadow.material_override=dye
		shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shadow.visibility_range_end=10.5
		shadow.visibility_range_end_margin=1.5
		shadow.lod_bias=.55
		tile.add_child(shadow)
		shadow.owner=bundle
	bundle.set_meta("count",count)
	bundle.set_meta("tilth",tilth(manuscript))
	var scene=PackedScene.new()
	var ok=count==781 and scene.pack(bundle)==OK
	if ok: ok=ResourceSaver.save(scene,output.path_join("parterre.scn"),ResourceSaver.FLAG_COMPRESS)==OK
	print("BEDS ",count," stems, ",regions.size()," clusters, saved=",ok)
	bundle.free()
	source.free()
	quit(0 if ok else 1)
