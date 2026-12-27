extends "res://scripts/tailor_folds.gd"
## 202’s wash is not the clinic canvas or the mending job's work coat.
## Open shirt cuffs on the pile; two woven blue selvedges on the clean stack.
const BAND=Color("457ba8")
const ECRU=Color("fffdf3")
const WORN=Color("ad9d87")
const NAVY=Color("37465c")
static var stacks={}
var rumpled=false
var layer=0
var pressing=false

static func create(key: String) -> Node3D:
	var bundle=Node3D.new(); bundle.name="Held_"+key
	if not stacks.has(key):
		var tailor=new()
		tailor.rumpled=key=="dirty_laundry"
		if tailor.rumpled: tailor.hamper()
		else: tailor.towels()
		tailor.finish(bundle,"Laundry")
		if not tailor.rumpled: bands(bundle.get_child(0).mesh.surface_get_material(0))
		stacks[key]=bundle.get_child(0).mesh
	else:
		var folds=MeshInstance3D.new()
		folds.name="Laundry"; folds.mesh=stacks[key]; bundle.add_child(folds)
	return bundle

func vertex(at: Vector3,uv: Vector2,dye: Color):
	if rumpled and not pressing:
		# A broad turn through the pile, with smaller alternating puckers.
		var ridge=sin(93.*at.x+24.*at.z+layer)+.47*cos(118.*at.z-33.*at.x)
		var top=smoothstep(-.063,.06,at.y)
		at.y+=top*(.012*ridge+.019*sin(36.*at.z+layer))
		at.x+=.012*top*sin(44.*at.z+layer)
		dye=dye.darkened(.15-.09*ridge)
	elif not rumpled:
		cloth.set_uv2(Vector2(at.x/.28+.5,.5))
	super.vertex(at,uv,dye)

# UV1 stays on the linen. Use the second channel for 4 mm woven stripes;
# baking them into the sparse fold vertices smears them across the towel.
static func bands(cotton: StandardMaterial3D):
	var thread=Image.create_empty(280,1,false,Image.FORMAT_RGBA8)
	thread.fill(Color.TRANSPARENT)
	for x in [221,231]: thread.fill_rect(Rect2i(x,0,4,1),BAND)
	thread.generate_mipmaps()
	cotton.detail_albedo=ImageTexture.create_from_image(thread)
	cotton.detail_uv_layer=BaseMaterial3D.DETAIL_UV_2
	cotton.detail_enabled=true

func towels():
	for i in 3:
		var offset=Vector3(.002*(i%2),(i-1)*.039,.005*(i%2))
		var turn=-.018+i*.02
		for side in [-1,1]:
			var tint=ECRU if side==1 else Color("e9e8e1")
			roll(tint,offset+Vector3(0,.009*side,.004*side),Vector3(.272,.022,.175),turn,1.3*i+side,Color("e2dfd0"))

func hamper():
	roll(NAVY,Vector3(.008,-.043,0),Vector3(.256,.058,.193),.17,.83)
	layer=1
	roll(WORN,Vector3(.008,-.017,.018),Vector3(.208,.05,.159),-.44,.27,Color("66859a"))
	roll(Color("717c89"),Vector3(-.048,.001,.008),Vector3(.112,.056,.216),-.5,2.13)
	layer=2
	roll(Color("e5d8bf"),Vector3(.037,.01,-.029),Vector3(.15,.045,.145),.62,.45,WORN)
	roll(NAVY,Vector3(.059,.022,.052),Vector3(.105,.062,.137),-.66,.41)
	roll(Color("919fa4"),Vector3(-.063,.024,.026),Vector3(.115,.044,.149),-.98,1.77,NAVY)
	# Pressed collar points over a dark neck, placket, and two metal snaps.
	pressing=true
	var shirt=Color("f0e1c7")
	roll(shirt,Vector3(.006,.046,-.017),Vector3(.149,.052,.122),-.23,.36,WORN)
	panel(Color("554538"),[Vector3(-.039,.08,-.062),Vector3(.059,.078,-.067),Vector3(.009,.078,-.01),Vector3(-.005,.076,-.013)],.001,WORN)
	roll(WORN,Vector3(.012,.079,-.063),Vector3(.101,.025,.029),.13,.5,shirt)
	panel(shirt,[Vector3(-.005,.08,-.012),Vector3(.015,.08,-.014),Vector3(.002,.046,.067),Vector3(-.021,.051,.066)],.006,WORN)
	for s in [-1,1]:
		panel(shirt,[Vector3(.012+s*.042,.091,-.066),Vector3(.012+s*.06,.075,-.046),Vector3(-.004+s*.041,.074,.015),Vector3(.002+s*.005,.085,-.013)],.011,WORN)
	stud(Vector3(.003,.081,-.003),.0064)
	stud(Vector3(-.004,.07,.026),.006)
	cuff(Vector3(.066,.011,.115),-.3,NAVY)
	cuff(Vector3(-.074,.02,.105),.42,Color("758693"))

# Sweep the fabric back into each open sleeve instead of sealing its end.
func cuff(end: Vector3,yaw: float,dye: Color):
	var rot=Basis.from_euler(Vector3(.37,yaw,-.16))
	var rings=[[-.072,1.15],[-.035,1.],[-.032,1.08],[-.009,1.05],[-.006,1.01],[-.004,1.06],[0.,1.],[.001,.84],[-.005,.78],[-.05,.45]]
	for j in rings.size():
		for i in 29:
			var a=i*TAU/28.
			var r=rings[j][1]*(1.+.048*cos(3.*a+j*.5))
			var pos=Vector3(cos(a)*.038*r,sin(a)*.023*r,rings[j][0]+.002*cos(4.*a))
			var hem=dye.lightened(.32) if j==4 or j==1 else dye
			vertex(end+rot*pos,Vector2(pingpong(i/7.,1.),j/10.),hem.darkened(.69 if j>=8 else .08))
			if i and j: close_cell(29)
