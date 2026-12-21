extends "res://scripts/campaign/casting_surface.gd"
## One die for nine two-sided interior leaves. The source is a box with
## printed knobs on its diffuse map. Only its finish changes; the original
## bounds, navigation links, door separation and hit bodies are untouched.
const ENAMEL=11
const CREAM=Color("efe8d9")
const SILL=Color("aba99b")
const BERRY=Color("863c2d")
const SPINDLE=Vector3(.836,1.026,0.)
const SHAFT=.03386
const MOUNT=Vector3(.4696,0.,0.)
const SERIES={
	"bedroom_door":"moon","interior_Door_004":"moon",
	"interior_Door_006":"sun","interior_Door_001":"star",
	"bath_door":"rain","interior_Door_005":"rain",
	"interior_Door_003":"linen","hall_door":"garage","interior_Door_009":"linen"
}
static var dies={}
static var base_coat: StandardMaterial3D

class ReturnSpring extends MeshInstance3D:
	var shut=Basis.IDENTITY
	var previous=0.
	var held=0.
	var age=1.
	var down=0.
	var level=0.

	func _ready():
		shut=basis
		previous=get_parent().rotation.y
		set_notify_transform(true)
		set_process(false)

	func _notification(what: int):
		if what==NOTIFICATION_TRANSFORM_CHANGED and is_inside_tree() and not is_equal_approx(previous,get_parent().rotation.y):
			set_process(true)

	func press(depth: float):
		# During an intrusion the handle slowly turns before the knock.
		# This is a secondary motion on the spindle, never on the hinge.
		held=depth
		expose()

	func expose():
		var offset=maxf(down,held)
		if absf(offset-level)<.0002: return
		level=offset
		basis=shut*Basis(Vector3.BACK,level)

	func _process(delta: float):
		var angle=get_parent().rotation.y
		var motion=absf(angle-previous)
		if motion>.62: age=1.
		elif absf(previous)<.019 and absf(angle)>=.019: age=0.
		previous=angle
		age+=minf(delta,.08)
		down=.38*smoothstep(0.,.096,age)*(1.-smoothstep(.115,.36,age))
		expose()
		if is_zero_approx(motion) and age>.36: set_process(false)

static func fit(home: Node3D,layer: int):
	if not base_coat:
		base_coat=StandardMaterial3D.new()
		base_coat.albedo_texture=preload("res://assets/fieldwork/rain_limewash.png")
		base_coat.albedo_color=Color("d9d4cd")
		base_coat.roughness=.54
		base_coat.uv1_scale=Vector3(1.,2.41,1.)
		base_coat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	for key in SERIES:
		var pivot=home.get_node_or_null("Door_"+key)
		if not pivot or pivot.has_node("ReturnSpring"): continue
		for leaf in pivot.find_children("*","MeshInstance3D",true,false):
			var dims=pivot.global_transform.affine_inverse()*leaf.global_transform*leaf.get_aabb()
			if absf(dims.size.y-2.507)>.002 or absf(maxf(dims.size.x,dims.size.z)-.93927)>.002: continue
			leaf.set_surface_override_material(0,base_coat)
			var along=Vector3.RIGHT if dims.size.x>dims.size.z else Vector3.BACK
			along*=signf(dims.get_center().dot(along))
			var face=Basis(along,Vector3.UP,along.cross(Vector3.UP))
			var zero=dims.get_center()-Vector3.UP*(dims.size.y*.5)-along*.4696
			var pose_at=Transform3D(face,zero)
			for family in ["joinery",SERIES[key],"grip"]:
				if not dies.has(family):
					var part=new()
					part.form(family)
					dies[family]=part.bake()
				var fitting=ReturnSpring.new() if family=="grip" else MeshInstance3D.new()
				fitting.name="ReturnSpring" if family=="grip" else ("Muntins" if family=="joinery" else "Cloisonne")
				fitting.mesh=dies[family]
				fitting.layers=layer
				fitting.transform=pose_at
				if family=="grip": fitting.position=pose_at*SPINDLE
				fitting.visibility_range_end=17.
				fitting.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				pivot.add_child(fitting)
			break

func surface(finish: int) -> StandardMaterial3D:
	if finish!=ENAMEL: return super.surface(finish)
	var m=base_coat.duplicate()
	m.uv1_triplanar=true; m.uv1_scale=Vector3.ONE*1.1
	m.vertex_color_is_srgb=true; m.vertex_color_use_as_albedo=true
	m.albedo_color=Color.WHITE
	return m

func form(family: String):
	for side in [1,-1]:
		pose=Transform3D(Basis(Vector3.UP,PI if side<0 else 0.),(Vector3.ZERO if family=="grip" else MOUNT)+Vector3.BACK*side*SHAFT)
		if family=="joinery": frame(side)
		elif family=="grip": lever(side)
		else: jewel(family)

# Joint at the corners: the same profile travels around a miter, without
# overlapping four cuboids or painting a shadow into an unlit texture.
func raised(at: Vector3,w: float,h: float):
	var corners=[Vector3(-1,1,0),Vector3(1,1,0),Vector3(1,-1,0),Vector3(-1,-1,0)]
	var sections_at=[Vector2(0,-.001),Vector2(.002,.005),Vector2(.006,.009),Vector2(.010,.009),Vector2(.013,.006),Vector2(.016,.006),Vector2(.017,.012),Vector2(.020,.015),Vector2(.024,.015),Vector2(.029,.009),Vector2(.042,.001)]
	use(ENAMEL)
	for i in 4:
		var from=corners[i]
		var to=corners[(i+1)%4]
		var out=(from+to)*.5
		for j in range(1,sections_at.size()):
			var a=sections_at[j-1]; var b=sections_at[j]
			var n=(out*(b.y-a.y)+Vector3.BACK*(b.x-a.x)).normalized()
			var start=count
			for p in [a,b]:
				var ext=Vector3(w*.5-p.x,h*.5-p.x,0.)
				for corner in [from,to]:
					point(at+corner*ext+Vector3.BACK*p.y,n,SILL if j in [1,4,5] else CREAM)
			join(start,2,false)

func frame(side: int):
	raised(Vector3(0,.54,0),.622,.674)
	raised(Vector3(0,1.773,0),.622,1.176)
	for at in [.29,1.23,2.23]:
		var base=Vector3(-.455*side,at,.004)
		for k in 3:
			var p=base+Vector3.UP*(k-1)*.032
			rod(p-Vector3.UP*.015,p+Vector3.UP*.015,.0089,Color.WHITE if k==1 else SHADE,COPPER,14)
		for k in [-1,1]:
			rod(base+Vector3.UP*k*.048,base+Vector3.UP*k*.052,.010,Color.WHITE,ZINC,14)
	if side==1:
		# The lock face stays visible edge-on while the door is ajar.
		var end=Vector3(.4696,1.006,-SHAFT)
		var outer=Basis(Vector3.UP,PI*.5)*FACE
		soft(end,Vector3(.041,.003,.175),.005,Color.WHITE,ZINC,outer,.0008)
		for dy in [-.071,.071]: stud(end+Vector3(.001,dy,0),.4,outer)
		soft(end+Vector3(.003,.02,0),Vector3(.021,.009,.036),.004,Color.WHITE,COPPER,outer,.002)
	var seat=Vector3((SPINDLE.x-MOUNT.x)*side,SPINDLE.y,0)
	casting(seat-Vector3.UP*.034,Vector3(.080,.206,.007),.022,RUBBER)
	casting(seat+Vector3(0,-.034,.004),Vector3(.074,.201,.008),.022,COPPER)
	for height in [-.118,.05]: stud(seat+Vector3(0,height,.008),.45)
	var lock=seat+Vector3(0,-.076,.008)
	turn(lock,[Vector2(.021,0),Vector2(.020,.003),Vector2(.017,.005),Vector2(.014,.005),Vector2(.014,.004),Vector2(0,.004)],Color.WHITE,ZINC,24,FACE)
	if side==1:
		casting(lock+Vector3(0,0,.009),Vector3(.010,.026,.011),.004,COPPER)
	else:
		rod(lock+Vector3.BACK*.003,lock+Vector3.BACK*.005,.005,INK,GLAZE)
		box(lock+Vector3(0,-.005,.005),Vector3(.005,.011,.001),INK,GLAZE)
	turn(seat,[Vector2(.033,.008),Vector2(.032,.011),Vector2(.027,.014),Vector2(.021,.014),Vector2(.020,.016),Vector2(.015,.017),Vector2(0,.017)],Color.WHITE,COPPER,32,FACE)

func lever(side: int):
	var line=Vector3.BACK
	turn(Vector3.ZERO,[Vector2(.013,.015),Vector2(.012,.019),Vector2(.012,.033),Vector2(.016,.039),Vector2(.017,.053),Vector2(.014,.064),Vector2(.011,.066),Vector2(0,.066)],Color.WHITE,COPPER,28,FACE)
	rod(line*.065,line*.067,.007,SHADE,ZINC,14)
	var along=Basis(Vector3.UP,PI if side==1 else 0.)*AXLE
	var base=line*.051
	turn(base,[Vector2(.013,.009),Vector2(.013,.022),Vector2(.016,.027),Vector2(.016,.033),Vector2(.010,.033),Vector2(.010,.132),Vector2(.015,.133),Vector2(.015,.138),Vector2(.012,.143),Vector2(0,.143)],Color.WHITE,COPPER,24,along)
	turn(base,[Vector2(.012,.032),Vector2(.014,.035),Vector2(.012,.045),Vector2(.012,.060),Vector2(.015,.112),Vector2(.016,.125),Vector2(.014,.134)],IVORY,GLAZE,28,along)
	for d in [.038,.118,.124]:
		turn(base,[Vector2(.014,d-.0012),Vector2(.016,d),Vector2(.016,d+.002),Vector2(.014,d+.003)],Color.WHITE,COPPER,20,along)

# The three bedrooms have the same porcelain keys as their landing doors:
# a moon in the west, the sun to the south, and the north star.
func jewel(family: String):
	var centre=Vector3(0,1.61,.002)
	var dye={"moon":"405f67","sun":"904e3c","star":"415469","rain":"477d77","garage":"536059","linen":"846b51"}[family]
	turn(centre,[Vector2(.067,-.003),Vector2(.066,.003),Vector2(.062,.006),Vector2(.056,.006),Vector2(.054,.003),Vector2(0,.003)],Color.WHITE,COPPER,36,FACE)
	turn(centre,[Vector2(.055,.003),Vector2(.052,.006),Vector2(.047,.007),Vector2(0,.007)],Color(dye),GLAZE,36,FACE)
	centre.z+=.0075
	if family=="moon":
		use(GLAZE)
		# The returned arc meets both horns, not an offset disk decal.
		var last=-1
		for i in 25:
			var a=float(i)/24.*PI
			var y=.032*cos(a)
			var x=.002+.013*absf(cos(a))
			var start=count
			point(centre+Vector3(x-.039*sin(a),y,0),Vector3.BACK,IVORY)
			point(centre+Vector3(x-.017*sin(a),y,0),Vector3.BACK,IVORY)
			if last>=0: join(last,2,false)
			last=start
		rod(centre+Vector3(.021,.006,-.001),centre+Vector3(.021,.006,.001),.003,IVORY,GLAZE,10)
	elif family=="star":
		for i in 4:
			var axis=Basis(Vector3.BACK,i*TAU/4.)
			use(GLAZE)
			var at=count
			point(centre,Vector3.BACK,IVORY)
			point(centre+axis*Vector3(-.006,.006,0),Vector3.BACK,IVORY)
			point(centre+axis*Vector3.UP*(.036 if i%2==0 else .027),Vector3.BACK,IVORY)
			point(centre+axis*Vector3(.006,.006,0),Vector3.BACK,IVORY)
			tri(at,at+1,at+2); tri(at,at+2,at+3)
	elif family=="sun":
		rod(centre-Vector3.BACK*.001,centre+Vector3.BACK*.001,.018,IVORY,GLAZE,26)
		for i in 12:
			var a=Basis(Vector3.BACK,i*TAU/12.)*Vector3.UP
			rod(centre+a*.023,centre+a*.034,.002,IVORY,GLAZE,8)
	elif family=="rain":
		for i in 3:
			var path=[]
			for k in 16:
				path.append(centre+Vector3((k-7.5)*.004,(i-1)*.014+sin(k*.68)*.0037,0))
			tube(path,.002,IVORY,GLAZE)
	else:
		for i in 3:
			var angle=Basis(Vector3.BACK,PI/2. if family=="linen" else -.23)
			box(centre+angle*Vector3((i-1)*.015,0,0),Vector3(.006,.044,.001),IVORY,GLAZE,angle)

# The latch bottoms before the visitor raises an arm. Send the click from
# the real spindle so a second player can hear the correct side of the hall.
static func latch(sound,at: Vector3,release: bool):
	var key="spindle_return" if release else "spindle_stop"
	if not sound.samples.has(key):
		var sample_rate=24000
		var data=PackedByteArray()
		data.resize(2*roundi(sample_rate*(.141 if release else .237)))
		var grain=RandomNumberGenerator.new(); grain.seed=1289
		var low=0.
		for i in data.size()/2:
			var t=float(i)/sample_rate
			var rub=grain.randf_range(-1.,1.)
			low=lerpf(low,rub,.19)
			var value=0.
			if not release:
				# Bolt dragging in its mortice, two teeth crossing a spring.
				var friction=smoothstep(0.,.063,t)*(1.-smoothstep(.071,.117,t))
				value=friction*(low*.58+.079*sin(TAU*(479.+341.*t)*t))
			var age=t-(.004 if release else .103)
			if age>0.:
				var tap=age-(.028 if release else .043)
				var body=sin(TAU*(263. if release else 186.)*age)*.48+sin(TAU*472.*age)*.16
				var ring=sin(TAU*2278.*age)*.196+sin(TAU*1531.*age)*.215
				value+=.28*rub*exp(-282.*age)+body*exp(-72.*age)+ring*exp(-42.*age)
				if tap>0.: value+=(low*.79+.27*sin(TAU*914.*tap)+.19*sin(TAU*381.*tap))*exp(-78.*tap)
			value*=1.-smoothstep(.092,.129,age)
			data.encode_s16(2*i,roundi(tanh(value*1.32)*31900.))
		var wave=AudioStreamWAV.new()
		wave.format=AudioStreamWAV.FORMAT_16_BITS
		wave.mix_rate=sample_rate; wave.data=data
		sound.samples[key]=wave
	sound.spatial(key,at,-14 if release else -11)
