extends RefCounted
## Local +Z is the spindle. Keep the bearing fixed and the palm socket on
## the revolving crank, not on a world-space approximation of its orbit.
const Surface=preload("res://scripts/campaign/prop_surface.gd")
const RUBBER=Color("171e21")
const IRON=Color("414f53")
const STEEL=Color("a9b2af")
const BRASS=Color("dc9b45")
const TIP=Color("ffcb53")

static func cast_part(parent: Node3D,part,name: String):
	var mesh=MeshInstance3D.new()
	mesh.mesh=part.finish(); mesh.name=name
	mesh.rotation.x=PI*.5
	parent.add_child(mesh)

static func build(base: Node3D,rotor: Node3D,r: float,enamel: Color) -> Marker3D:
	var back=Surface.new()
	var o=Vector2.ZERO
	back.disc(o,r+13,-86,-70,RUBBER,48)
	back.disc(o,r+11,-70,-61,IRON,48)
	back.disc(o,r-3,-61,-60,RUBBER,48)
	back.disc(o,r-7,-60,-59,IRON,48)
	for i in 36:
		var ray=Vector2.RIGHT.rotated(TAU*i/36)
		if i%6==0:
			back.disc(ray*(r+3),5,-61,-55,STEEL,6)
			back.disc(ray*(r+3),2,-55,-54,RUBBER,6)
		else:
			back.strip(ray*(r-12),ray*(r-24 if i%3==0 else r-18),3,-59,-58,BRASS if i%3==0 else STEEL)
	back.disc(o,49,-59,-49,RUBBER,32)
	back.disc(o,43,-49,-36,IRON,32)
	back.disc(o,34,-36,-29,STEEL,32)
	back.disc(o,23,-29,-12,RUBBER,24)
	cast_part(base,back,"RatchetHousing")
	var casting=Surface.new()
	for i in 4:
		var axis=Vector2.RIGHT.rotated(i*PI*.5)
		var tangent=axis.orthogonal()
		var inner=axis*12; var outer=axis*r
		casting.slab([inner-tangent*16,inner+tangent*16,outer+tangent*9,outer-tangent*9],-10,6,enamel)
		casting.strip(axis*22,axis*(r-3),6,6,9,enamel.lightened(.13))
		if i!=0: casting.disc(outer,7,8,12,STEEL,6)
	casting.disc(o,32,-18,12,enamel,32)
	casting.disc(o,26,12,17,STEEL,32)
	casting.disc(o,20,17,18,RUBBER,24)
	casting.disc(o,16,18,29,BRASS,6)
	casting.disc(o,9,29,30,IRON)
	casting.strip(Vector2(-6,0),Vector2(6,0),3,30,31,RUBBER)
	var grip=Vector2(r,0)
	casting.disc(grip,19,-16,17,enamel,24)
	casting.disc(grip,14,17,30,STEEL)
	casting.disc(grip,19,30,37,BRASS)
	casting.disc(grip,16,37,106,RUBBER)
	for i in 8: casting.disc(grip,17.5,39+8*i,43+8*i,Color("323d3e"))
	casting.disc(grip,19,106,117,TIP,24)
	casting.disc(grip,13,117,118,BRASS)
	casting.disc(grip,8,118,120,IRON,6)
	cast_part(rotor,casting,"CastSpokesAndHandle")
	var rim=MeshInstance3D.new(); var torus=TorusMesh.new()
	torus.outer_radius=(r+11)*.001; torus.inner_radius=(r-11)*.001
	torus.rings=56; torus.ring_segments=12
	var paint=StandardMaterial3D.new()
	paint.albedo_color=enamel; paint.metallic=.26; paint.roughness=.34
	torus.material=paint
	rim.mesh=torus; rim.name="EnamelRim"; rim.rotation.x=PI*.5
	rotor.add_child(rim)
	var socket=Marker3D.new(); socket.name="Grip"
	rotor.add_child(socket); socket.position=Vector3(r*.001,0,.071)
	return socket
