extends "res://scripts/campaign/casting_surface.gd"
## The original guided service chest and its two carrying scales. One die,
## in metres at 420 mm, centred on the top of the original indexed lid.
## Compression catches, a recessed seal, captive loops and riveted stencil.
const SIZE=Vector3(.23476,.2078,.42)
const TOP=Basis.IDENTITY
const BIT=Color("372f2b")
const DRY=Color("b9894e")
static var dies={}

static func fit(parent: Node3D,top: Vector3,inner: Vector3,carrying: bool):
	var holder=Node3D.new()
	holder.name="Tooling07"; parent.add_child(holder)
	holder.transform=Transform3D(Basis.from_scale(inner/SIZE),top)
	if not dies.has(carrying):
		var b=new()
		b.lid(carrying)
		b.sides()
		dies[carrying]=b.bake()
	var shell=MeshInstance3D.new(); shell.name="Drawbolts"; shell.mesh=dies[carrying]
	holder.add_child(shell)
	return holder

func lid(carrying: bool):
	# The guide already provides a carriage. Fit the pop-up bow only
	# under it or to a hand, never two clashing handles at once.
	var top=Vector3(0,.001,.13)
	soft(top,Vector3(.151,.006,.078),.011,Color.WHITE,RUBBER)
	soft(top+Vector3.UP*.003,Vector3(.139,.005,.071),.006,Color.WHITE,COPPER,TOP,.001)
	soft(top+Vector3.UP*.006,Vector3(.111,.002,.058),.004,BELT,PAINT,TOP,.0004)
	for sign_x in [-1,1]:
		stud(top+Vector3(sign_x*.062,.005,0),.36,TOP)
		box(top+Vector3(sign_x*.046,.0073,0),Vector3(.002,.001,.039),DRY,PAINT)
	var stamp=top+Vector3.UP*.0074
	for y in [-1,1]: box(stamp+Vector3(-.018,0,.018*y),Vector3(.019,.001,.005),BIT,GLAZE)
	for side in [-1,1]: box(stamp+Vector3(-.018+.010*side,0,0),Vector3(.005,.001,.037),BIT,GLAZE)
	box(stamp+Vector3(.016,0,-.018),Vector3(.026,.001,.005),BIT,GLAZE)
	box(stamp+Vector3(.019,.00005,0),Vector3(.006,.001,.042),BIT,GLAZE,Basis(Vector3.UP,-.42))
	var hinge=Vector3(0,.001,-.132)
	soft(hinge,Vector3(.145,.006,.069),.01,Color.WHITE,ZINC)
	soft(hinge+Vector3.UP*.002,Vector3(.136,.005,.061),.007,SHADE,IRON)
	# A captive code wheel, an index witness and a narrow return slot.
	soft(hinge+Vector3(.019,.005,.001),Vector3(.074,.003,.025),.004,Color.WHITE,RUBBER)
	for i in 7:
		box(hinge+Vector3(-.009+.006*i,.007,0),Vector3(.003,.001,.014),BELT if i<5 else DRY,PAINT)
	turn(hinge+Vector3(-.039,.004,0),[Vector2(.021,0),Vector2(.019,.003),Vector2(.015,.005),Vector2(0,.005)],Color.WHITE,COPPER,24)
	soft(hinge+Vector3(-.039,.012,.001),Vector3(.023,.009,.007),.003,BIT,GLAZE,TOP,.0016)
	for sign_x in [-1,1]:
		for i in 2:
			var p=Vector3(sign_x*(.077+.016*i),-.002,0)
			soft(p,Vector3(.011,.012,.314),.004,SHADE,IRON)
		if not carrying: continue
		var foot=Vector3(.070*sign_x,.006,0)
		soft(foot,Vector3(.045,.008,.102),.012,Color.WHITE,ZINC,TOP,.002)
		for y in [-1,1]: stud(foot+Vector3(0,.003,.035*y),.55,TOP)
		turn(foot,[Vector2(.018,.003),Vector2(.017,.012),Vector2(.011,.018),Vector2(.007,.018)],Color.WHITE,COPPER,24)
		# The actual bar joint stands 70 mm above the lid.
		var p0=Vector3(.07*sign_x,0,0)
		var corner=[p0+Vector3.UP*.016]
		for j in 7:
			var a=j*PI/12.
			corner.append(Vector3(sign_x*(.056+.014*cos(a)),.056+.014*sin(a),0))
		corner.append(Vector3(sign_x*.05,.07,0))
		tube(corner,.0066,Color.WHITE,ZINC)
		var end=Vector3(sign_x*.053,.070,0)
		turn(end,[Vector2(.007,-.006),Vector2(.012,-.004),Vector2(.012,.004),Vector2(.007,.006)],Color.WHITE,COPPER,18,AXLE)
	for side in [-1,1]:
		var gusset=Vector3(.094*side,.006,0)
		soft(gusset,Vector3(.016,.004,.135),.003,BELT,PAINT,TOP,.0009)
		for j in [-1,0,1]:
			box(gusset+Vector3(0,.002,.039*j),Vector3(.014,.001,.011),BIT,GLAZE,Basis(Vector3.UP,-.44))

func sides():
	# Set the splits on the indexed shell's two ledges, 57/71 mm below the lid.
	for seam in [-.058,-.071]:
		var d=.003 if seam>-.06 else .005
		soft(Vector3(0,seam,0),SIZE*Vector3(1,0,1)+Vector3(d,.007,d),.016,Color.WHITE,ZINC if d<.005 else RUBBER,TOP,.0015)
	for direction in [-1,1]:
		pose=Transform3D(Basis(Vector3.UP,PI if direction<0 else 0.),Vector3.ZERO)
		# Corner protectors wrap the real case feet; nothing below the
		# original base or across the guide ID on its two short ends.
		for side in [-1,1]:
			var corner=Vector3(side*.092,-.181,.182)
			soft(corner,Vector3(.055,.053,.063),.009,Color.WHITE,RUBBER)
			soft(corner+Vector3(0,-.009,0),Vector3(.057,.012,.065),.01,Color.WHITE,ZINC)
			var runner=Vector3(side*.092,-.038,.182)
			soft(runner,Vector3(.055,.049,.063),.01,SHADE,IRON)
			stud(runner+Vector3(0,0,.029),.63)
		# Folding drawbolts along the long sides sit outside the stamped
		# ends; their wire actually passes around the upper keeper.
		pose=Transform3D(Basis(Vector3.UP,direction*PI*.5),Vector3.ZERO)
		for i in [-1,1]:
			var p=Vector3(i*.104,-.07,.116)
			casting(p,Vector3(.053,.097,.011),.007,RUBBER)
			casting(p+Vector3(0,.028,.007),Vector3(.045,.026,.011),.004,ZINC)
			casting(p+Vector3(0,-.018,.006),Vector3(.044,.049,.013),.007,COPPER)
			var lip=p+Vector3(0,.033,.012)
			rod(lip-Vector3.RIGHT*.023,lip+Vector3.RIGHT*.023,.006,Color.WHITE,ZINC,16)
			tube([p+Vector3(-.017,-.01,.013),lip+Vector3(-.017,.008,0),lip+Vector3(.017,.008,0),p+Vector3(.017,-.01,.013)],.0029,Color.WHITE,ZINC)
			casting(p+Vector3(0,-.024,.016),Vector3(.031,.046,.009),.005,ZINC)
			stud(p+Vector3(0,-.018,.020),.52)
		for i in 5:
			casting(Vector3((i-2)*.017,-.132,.116),Vector3(.012,.102,.009),.004,IRON)
	pose=Transform3D.IDENTITY

static func bar_mesh() -> ArrayMesh:
	if not dies.has("grip"):
		var b=new()
		b.turn(Vector3.ZERO,[Vector2(.0058,-.054),Vector2(.009,-.049),Vector2(.009,.049),Vector2(.0058,.054)],Color.WHITE,RUBBER,24,AXLE)
		for i in 13:
			b.turn(Vector3((i-6)*.007,0,0),[Vector2(.0088,-.0018),Vector2(.0096,-.0014),Vector2(.0096,.0014),Vector2(.0088,.0018)],Color.WHITE if i not in [1,11] else BELT,RUBBER if i not in [1,11] else PAINT,20,AXLE)
		dies.grip=b.bake()
	return dies.grip
