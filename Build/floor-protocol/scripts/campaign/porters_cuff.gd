extends RefCounted
## The gate tag, the thing round the spare crank and the one caught under
## the fingers share one pattern. Local +Y runs towards the wearer's hand.
const LOOM=preload("res://assets/after_hours/porters_weave.png")
const PAPER=preload("res://assets/after_hours/porters_note.png")
const Tools=preload("res://scripts/campaign/field_hardware.gd")
const STUDS=Color("c1a068")
const LINING=Color("351f18")
const N=48

static func shell(worn: bool) -> MeshInstance3D:
	var out=MeshInstance3D.new()
	out.name="PortersGauntlet"
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=LOOM
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.83
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var surface=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Hem ridges turned over the tough hide, with slack at the elbow.
	var rows=[[-.065,-.005,0.,.48],[-.066,.001,.012,.82],[-.063,.003,.037,1.],
		[-.059,.0007,.064,.82],[-.052,.0001,.11,.94],[-.028,0.,.28,1.],
		[.006,-.001,.53,.91],[.028,0.,.72,.88],[.05,-.001,.895,1.],
		[.055,.001,.935,.82],[.059,.002,.968,1.],[.061,.0002,.992,.86],[.06,-.005,1.,.5]]
	for i in rows.size():
		var row=rows[i]
		var dy=float(row[0])
		for j in range(N+1):
			var angle=(float(j)/N-.5)*TAU
			var wave=cos(5.*angle+dy*7.)*.0013+sin(9.*angle-dy*25.)*.00085
			var wide=.045-dy*.087 if worn else .061
			var deep=.042-dy*.088 if worn else .052
			var r=wave+row[1]
			var y=dy+cos(3.*angle+dy*19.)*.0014
			var point=Vector3((wide+r)*sin(angle),y,(deep+r)*cos(angle))
			var tint=float(row[3])-maxf(0.,sin(5.*angle+dy*5.))*.049
			surface.set_uv(Vector2(float(j)/N*2.,row[2]))
			surface.set_color(Color(tint,tint,tint))
			surface.add_vertex(point)
			if i>0 and j>0:
				var m=i*(N+1)+j
				for k in [m-N-2,m-1,m,m-N-2,m,m-N-1]: surface.add_index(k)
	surface.generate_normals()
	out.mesh=surface.commit()
	out.material_override=mat
	# Reinforced leather overlap and two dull brass press-studs.
	var kit=Tools.new()
	var tab=kit.mount(out,Vector3.ZERO,-.94 if worn else .08)
	var h=.044 if worn else .053
	kit.plate(tab,Vector3(0,0,h),Vector3(.027,.121,.005),LINING)
	for y in [-.042,.041]:
		var head=kit.plate(tab,Vector3(0,y,h+.003),Vector3.ONE,STUDS)
		head.rotation.x=PI/2
		var stud=CylinderMesh.new(); stud.top_radius=.005; stud.bottom_radius=.007; stud.height=.004; stud.radial_segments=14; stud.rings=1
		head.mesh=stud
	kit.free()
	return out

static func fit(hook: Area3D) -> Node3D:
	var kit=Tools.new()
	var roll=shell(false)
	hook.add_child(roll)
	roll.position=Vector3.UP*.127
	roll.rotation.z=-PI/2
	# A short string through the top eyelet, below the second grip.
	var loop=kit.mount(hook,Vector3(0,.118,.063),.34)
	loop.name="GateTicket"
	for k in [-1,1]:
		var tie=kit.plate(loop,Vector3(.006*k,-.042,0),Vector3(.003,.094,.003),Color("9b4822"))
		tie.rotation.z=-.18*k
	var note=MeshInstance3D.new()
	var quad=QuadMesh.new(); quad.size=Vector2(.15,.2)
	note.mesh=quad; loop.add_child(note)
	note.position=Vector3(0,-.169,0)
	var mat=StandardMaterial3D.new()
	mat.albedo_texture=PAPER; mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.roughness=.87
	note.material_override=mat
	var ink=kit.print_on(note,Vector3(0,.024,.0013),"给拉我起来的人",.014,Color("493029"))
	ink.rotation.z=.035
	for i in 3:
		kit.plate(note,Vector3(-.048+i*.012,-.013,.0012),Vector3(.003,.035,.001),Color("813925")).rotation.z=-1.46
	kit.light(hook,Vector3(-.105,.25,.18),Color("fff0c6"),.21,.54)
	kit.free()
	return loop
