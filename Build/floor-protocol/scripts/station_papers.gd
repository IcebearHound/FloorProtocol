extends RefCounted
## The two departure papers, in metres. Keep the original indexed sheet as
## the backing. Only the lifted printed surface and its returns are new.
const FINISH=preload("res://shaders/station_papers.gdshader")
const PAPER=preload("res://assets/fieldwork/folded_linen.png")
const BLUE=preload("res://assets/fieldwork/blue_stock.png")
const TYPE=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
const NUMBER=preload("res://assets/fonts/Oswald-Variable.ttf")
const IVORY=Color("f5edcd")
const INK=Color("102932")
const TYPE_Z=.00162
const STOCK_Z=.00020
const TURN=.019

static func blueprint(hatch: String) -> ImageTexture:
	# Ink only. One non-scaled line diagram above the original doorway
	# view; the title block keeps a clear reserve for the actual rubbing.
	var grid=""
	for x in range(30,580,30): grid+="M%d 133V676"%x
	for y in range(150,680,30): grid+="M28 %dH572"%y
	var svg="""<svg xmlns="http://www.w3.org/2000/svg" width="900" height="1140" viewBox="0 0 600 760">
<g fill="none" stroke="#b2e1e0" stroke-width="3">
<path d="M24 25H576V735H24Z M24 123H576 M24 679H576"/>
<path d="%s" stroke-width="1.3" opacity=".42"/>
<path d="M24 136H46 M24 667H46 M554 136H576 M554 667H576" stroke-width="5"/>
<path d="M36 32H564V116H36Z" fill="#f8eecf" stroke="none"/>
<path d="M307 32V116" stroke="#18425b" stroke-width="3"/>
<path d="M65 233H415V157H535 M65 233V157 M415 233V305" stroke="#fff3cc" stroke-width="8" stroke-linejoin="round"/>
<g fill="#17415a" stroke="#fff3cc" stroke-width="6">
<rect x="54" y="146" width="22" height="22"/><rect x="455" y="146" width="12" height="22"/><rect x="404" y="268" width="22" height="12"/>
<circle cx="110" cy="233" r="12"/><circle cx="415" cy="233" r="8" fill="#fff3cc"/></g>
<path d="M24 323H576V390H24Z" fill="#183b51"/>
<g stroke-width="3.7" stroke-linejoin="round" stroke-linecap="round" stroke="#f8f0cd" transform="translate(98 401) scale(2.05)">%s</g>
</g></svg>"""%[grid,hatch]
	var image=Image.new()
	if image.load_svg_from_string(svg)!=OK:
		push_error("Cannot rasterize blueprint")
		return null
	image.fix_alpha_edges(); image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

static func finish(art: Texture2D,plan: bool) -> ShaderMaterial:
	var mat=ShaderMaterial.new()
	mat.shader=FINISH
	mat.set_shader_parameter("print_ink",art)
	mat.set_shader_parameter("paper",PAPER)
	mat.set_shader_parameter("blue",BLUE)
	mat.set_shader_parameter("plan",plan)
	mat.set_shader_parameter("close_exposure",.72 if plan else .75)
	return mat

static func dress(root: Node3D,face: MeshInstance3D,size: Vector2,art: Texture2D,plan: bool):
	# The imported mesh has a tilted presentation transform. Fitting that
	# tilt's bounding box left the print unsupported at opposite corners.
	for sheet in root.find_children("*","MeshInstance3D",true,false):
		if sheet==face: continue
		var frame=sheet.get_parent()
		while frame!=root:
			frame.transform=Transform3D.IDENTITY
			frame=frame.get_parent()
		var box=sheet.mesh.get_aabb()
		var axes=Basis(Vector3.RIGHT,PI*.5)*Basis.from_scale(Vector3(size.x,.001,size.y)/box.size)
		sheet.transform=Transform3D(axes,Vector3.BACK*(STOCK_Z-.0005)-axes*box.get_center())
		var stock=finish(art,plan)
		stock.set_shader_parameter("stock_size",box.size)
		stock.set_shader_parameter("stock_centre",box.get_center())
		sheet.material_override=stock
		break
	face.transform=Transform3D.IDENTITY
	face.mesh=fold(size,plan)
	face.material_override=finish(art,plan)

static func fold(size: Vector2,plan: bool) -> ArrayMesh:
	# The free edges lift, while the lower right pinch is always flat.
	# The plan's triangular return shows the unprinted verso.
	var extent=size-Vector2(.0036,.0046)
	var us=[0.,TURN/extent.x,.245,.25,.258,.493,.50,.506,.744,.75,.756,.94,1.]
	var vs=[0.,TURN/extent.y,.22,.49,.50,.51,.79,.965,1.]
	var st=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var points=[]
	for v in vs:
		for u in us:
			var p=Vector3(extent.x*(u-.5)+.0009,extent.y*(.5-v)+.0011,.0011)
			if u==.25 or u==.75: p.z-=.00032
			if u==.50: p.z+=.00020
			if v==.50: p.z-=.00018
			if u==0.: p.z+=(.0036 if plan else .0024)*pow(1.-v,2.)
			if u==1.: p.z+=.0025*pow(1.-v,3.)
			# The Paper clip closes to +0.598 mm at the thumb pad and
			# -0.842 mm at the index. Compress the return here, not the hand.
			if u>.85 and v>.76: p.z=.00053
			if plan and u==0. and v==0.:
				p+=Vector3(TURN*.978,-TURN*.978,.0026)
			points.append(p)
	var w=us.size()
	var rim=[]
	for x in w-1:
		for y in vs.size()-1:
			var a=x+y*w
			for i in [a,a+1,a+w,a+1,a+w+1,a+w]:
				st.set_uv(Vector2(us[i%w],vs[i/w]))
				st.add_vertex(points[i])
		if not plan or x>0: rim.append([x,x+1])
		rim.append([points.size()-w+x+1,points.size()-w+x])
	for y in vs.size()-1:
		rim.append([(y+1)*w-1,(y+2)*w-1])
		if not plan or y>0: rim.append([(y+1)*w,y*w])
	if plan: rim.append([w,1])
	for edge in rim:
		var a=points[edge[0]]
		var b=points[edge[1]]
		var low_a=Vector3(a.x,a.y,STOCK_Z)
		var low_b=Vector3(b.x,b.y,STOCK_Z)
		for vertex in [b,a,low_b,a,low_a,low_b]:
			st.set_uv(Vector2(-1,-1))
			st.add_vertex(vertex)
	st.generate_normals()
	st.index()
	return st.commit()

static func type_on(line: Label3D,centre: Vector2,height: float,ink: Color,max_width: float):
	line.font=TYPE
	line.font_size=48
	line.line_spacing=-9
	line.double_sided=false
	line.modulate=ink
	line.rotation=Vector3.ZERO
	line.position=Vector3(centre.x,centre.y,TYPE_Z)
	fit(line,height,max_width)

static func fit(line: Label3D,height: float,max_width: float):
	var px=height/float(line.font_size)
	for row in line.text.split("\n"):
		var width=line.font.get_string_size(row,HORIZONTAL_ALIGNMENT_LEFT,-1,line.font_size).x
		if width>0: px=minf(px,max_width/width)
	line.pixel_size=px

static func title_block(title: Label3D,section: Label3D,hatch: Label3D,foot: Label3D):
	type_on(title,Vector2(-.042,.1115),.0156,INK,.081)
	type_on(section,Vector2(.049,.112),.029,Color("7b2418"),.075)
	section.font=NUMBER
	section.rotation.z=.054
	type_on(hatch,Vector2(.001,.0094),.0126,IVORY,.173)
	type_on(foot,Vector2(.001,-.1172),.0114,IVORY,.163)

static func record(provider,title: String):
	provider.paper.transform=Transform3D.IDENTITY
	dress(provider.paper,provider.face,provider.SIZE,provider.texture,false)
	provider.labels[0].text=title
	type_on(provider.labels[0],Vector2(-.009,.0798),.0153,INK,.16)
	for i in 3:
		type_on(provider.labels[i+1],Vector2((i-1)*.084,-.0138),.0102,INK,.076)
	type_on(provider.record_label,Vector2(-.004,-.0562),.014,Color("102943"),.213)
