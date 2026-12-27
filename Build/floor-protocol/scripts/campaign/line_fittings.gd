extends "res://scripts/campaign/route_objects.gd"
## The evacuation and facility cars share the PSX carriage, not transforms:
## one slides along street X, the other along world Z. Build in car space.
static func carriage(frame: Node3D,center: Vector3,yaw: float):
	var b=new()
	b.locate(center,yaw)
	b.handholds()
	b.mount(frame,"StrapsAndRails",1,25.)

# An actual backlit header just inside the boarding vestibule. +Z faces
# the boarding gap. Leave the crossing slab and all train bodies alone.
static func baggage(frame: Node3D,center: Vector3) -> Node3D:
	var panel=Node3D.new(); panel.name="ToolboxLightbox"
	frame.add_child(panel); panel.position=center
	var casework=new()
	casework.soft(Vector3.ZERO,Vector3(1.18,.225,.086),.031,STEEL,METAL)
	casework.box(Vector3(0,0,.044),Vector3(1.14,.187,.018),Color("0c2524"))
	for x in [-.427,.427]:
		casework.rod(Vector3(x,.102,0),Vector3(x,.791,0),.014,STEEL)
		casework.box(Vector3(x,.126,0),Vector3(.082,.047,.067),RUBBER)
	casework.mount(panel,"Cabinet")
	var glyph=new()
	var glow=Color("ffcf77")
	var mid=Vector3(-.437,-.014,.056)
	glyph.box(mid,Vector3(.14,.091,.005),glow)
	glyph.box(mid+Vector3.UP*.051,Vector3(.063,.029,.005),glow)
	for side in [-1.,1.]:
		glyph.box(Vector3(.479*side,-.077,.057),Vector3(.087,.008,.005),glow)
		glyph.box(Vector3(.469+.024*side,-.001,.057),Vector3(.077,.014,.005),glow,PAINT,Basis(Vector3.BACK,side*.711))
	var icon=glyph.mount(panel,"Luggage")
	var light=icon.get_active_material(0)
	light.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var nameplate=Label3D.new(); nameplate.name="Boarding"
	panel.add_child(nameplate); nameplate.position=Vector3(.016,0,.056)
	nameplate.text="带好工具箱，上车"
	nameplate.font=preload("res://scripts/registry_skin.gd").BODY
	nameplate.font_size=48; nameplate.pixel_size=.00198
	nameplate.modulate=Color("cfefdd"); nameplate.outline_size=0
	nameplate.double_sided=false; nameplate.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.hide()
	return panel

func handholds():
	for side in [-1,1]:
		for span in [[-8.86,1.54,2],[-3.44,4.62,6],[3.54,4.62,6],[8.85,1.54,2]]:
			var at=Vector3(span[0],2.395,side*.883)
			var w=span[1]-.106
			rod(at-Vector3.RIGHT*w/2,at+Vector3.RIGHT*w/2,.024,STEEL)
			for end in [-1,1]:
				var p=at+Vector3.RIGHT*end*w/2
				tube([p,p+Vector3(0,.193,0),p+Vector3(0,.312,side*.116),p+Vector3(0,.555,side*.116)],.022,STEEL)
				rod(p-Vector3.UP*.04,p+Vector3.UP*.054,.035,SAFFRON,PAINT)
			for i in span[2]:
				var p=at+Vector3.RIGHT*(w*((i+.5)/span[2]-.5))
				var tint=SAFFRON if i==0 or i==span[2]-1 else IVORY
				rod(p-Vector3.RIGHT*.035,p+Vector3.RIGHT*.035,.039,RUBBER,PAINT,8)
				box(p-Vector3.UP*.133,Vector3(.051,.236,.021),Color("704331"))
				rod(p+Vector3(0,-.182,-.014),p+Vector3(0,-.182,.014),.009,STEEL)
				tube([p+Vector3(-.014,-.23,0),p+Vector3(-.088,-.346,0),p+Vector3(-.081,-.368,0),p+Vector3(.081,-.368,0),p+Vector3(.088,-.346,0),p+Vector3(.014,-.23,0)],.016,tint,PAINT)
				box(p+Vector3(0,-.228,0),Vector3(.055,.045,.036),tint)
			# Dark kick strip and bright lip along the existing seat pedestal.
			box(Vector3(span[0],.23,1.112*side),Vector3(w,.24,.054),NAVY)
			box(Vector3(span[0],.325,1.08*side),Vector3(w,.039,.026),STEEL,METAL)
		for door in [-6.94,0.,6.94]:
			box(Vector3(door,-.021,1.478*side),Vector3(1.716,.017,.319),STEEL,METAL)
			for j in 4: box(Vector3(door,-.01,(1.373+.057*j)*side),Vector3(1.68,.005,.018),RUBBER)

static func well_rim(parent: Node3D,center: Vector3):
	# The square pavement cut formerly left open corners around a round lid.
	# Each strip stops outside the .98 m swept diameter of the original hinge.
	var b=new()
	b.locate(center)
	b.use(PAINT)
	for j in 40:
		var a=TAU*j/40.
		var d=Vector3(cos(a),0,sin(a))
		b.point(d*.553/maxf(absf(d.x),absf(d.z))+Vector3.UP*.006,Vector3.UP,RUBBER)
	for j in 40:
		var a=TAU*j/40.
		var d=Vector3(cos(a),0,sin(a))
		b.point(d*.495+Vector3.UP*.006,Vector3.UP,RUBBER)
	b.join(0,40)
	for side in [-1,1]:
		for axis in 2:
			var rot=Basis(Vector3.UP,axis*PI/2)
			b.box(rot*Vector3(0,-.022,side*.54),Vector3(1.155-.18*axis,.066,.087),RUBBER,PAINT,rot)
			b.box(rot*Vector3(0,.013,side*.542),Vector3(1.135-.131*axis,.012,.065),STEEL,METAL,rot)
			for j in 7:
				var p=rot*Vector3((j-3)*.15,.016,.542*side)
				b.rod(p,p+Vector3.UP*.01,.015,INK,METAL,6)
	b.mount(parent,"DrainCollar")

static func crossing(body: Node3D,width: float,height: float,metro: bool):
	var b=new()
	var tint=ENAMEL if metro else CLAY
	# All rivets and braces move with the original lift gate; no static
	# geometry across the passage changes the clearance when it opens.
	for x in 5:
		var at=Vector3((x*.25-.5)*width,height*.5,.07)
		b.box(at,Vector3(.084,height,.184),RUBBER)
		for side in [-1,1]:
			b.box(at+Vector3(0,0,.097*side),Vector3(.052,height-.14,.016),tint)
	for y in [.14,1.01,height-.2]:
		b.box(Vector3(0,y,.07),Vector3(width,.165,.18),tint)
		for side in [-1,1]:
			var edge=Vector3(0,y,.07+.099*side)
			b.box(edge+Vector3.UP*.073,Vector3(width,.018,.028),STEEL,METAL)
			for i in 5:
				var at=edge+Vector3.RIGHT*((i*.25-.5)*width)
				b.box(at,Vector3(.163,.127,.039),RUBBER)
				for x in [-.045,.045]:
					var p=at+Vector3(x,0,.016*side)
					b.rod(p,p+Vector3.BACK*side*.017,.018,STEEL,METAL,6)
			for i in 4:
				var x=(i*.25-.375)*width
				for j in 3:
					b.box(edge+Vector3(x+.118*(j-1),0,0),Vector3(.063,.14,.014),SAFFRON,PAINT,Basis(Vector3.BACK,.47 if i<2 else -.47))
	b.mount(body,"EnamelCrossbars")

static func transfer(parent: Node3D,offset: Vector3):
	var b=new()
	b.locate(Vector3(20,-9.271,-73.83),PI)
	for x in [-1.2,1.2]:
		b.box(Vector3(x,-.366,.28),Vector3(1.212,.54,.046),ENAMEL)
		b.box(Vector3(x,-.159,.31),Vector3(1.216,.027,.018),IVORY)
		for side in [-1,1]:
			b.rod(Vector3(x+.53*side,-.62,.315),Vector3(x+.53*side,-.104,.315),.014,STEEL)
	b.clipboard(Vector3(.795,0,.057),-.069)
	b.stamp(Vector3(1.64,0,.105))
	b.mount(parent,"TransferLuggage").position=offset

static func platform(scene: Node3D,train: Node3D):
	carriage(train,Vector3(0,1.472,0),PI/2)
	preload("res://scripts/campaign/route_drum.gd").install(train)
	var b=new()
	# Tactile linear tiles, interrupted before the platform's three gates.
	for bay in 28:
		var z=38.5+bay
		var warning=absf(z-45)<1 or absf(z-52)<1 or absf(z-59)<1
		b.box(Vector3(.358,.008,z),Vector3(.444,.018,.979),SAFFRON if warning else KRAFT)
		for j in 5:
			var at=Vector3(.198+.08*j,.018,z)
			if warning:
				for k in 9:
					var point=at+Vector3(0,0,-.403+k*.101)
					b.rod(point,point+Vector3.UP*.009,.024,IVORY,PAINT,8)
			else: b.box(at,Vector3(.033,.015,.85),SAFFRON)
	for z in [41,48,55,62]:
		for y in [.237,2.625]:
			b.box(Vector3(-5.9,y,z),Vector3(.43,.134,.43),NAVY)
			b.box(Vector3(-5.9,y+.082,z),Vector3(.408,.025,.409),SAFFRON)
	for y in [.91,1.071,3.098]:
		b.box(Vector3(-7.904,y,52.5),Vector3(.041,.088 if y!=1.071 else .025,28.73),ENAMEL if y!=1.071 else KRAFT)
	b.locate(Vector3(-6.8,0,52.8),PI/2)
	b.soft(Vector3(0,.051,0),Vector3(.902,.102,.485),.034,NAVY)
	b.box(Vector3(0,1.745,0),Vector3(.856,.094,.471),ENAMEL)
	b.box(Vector3(0,1.714,.237),Vector3(.802,.016,.012),SAFFRON)
	for x in [-.394,.394]: b.rod(Vector3(x,.086,.024),Vector3(x,1.73,.024),.034,STEEL)
	b.mount(scene.get_node("Station"),"PlatformTiles",1,35.)
