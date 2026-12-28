extends SceneTree
## One mechanical master in metres. Its origin lies on the long axis of
## the overhead tube. The enamel and the two moving carriages share it.
const Form=preload("res://scripts/campaign/residential_mesh.gd")
const ROLLER=Color(.0,0,0)
const METAL=Color(.2,0,0)
const LEATHER=Color(.4,0,0)
const PLASTIC=Color(.6,0,0)
const RUBBER=Color(.8,0,0)
const STUD=Color(1.,0,0)
var b=Form.new()

func _initialize():
	call_deferred("bake")

func bake():
	# The sliding ferrule wraps the 48 mm rail. Pin the folded strap
	# under it rather than poking a rectangular ribbon through the bar.
	var spin=Basis(Vector3.BACK,-PI*.5)
	b.turn(Vector3.ZERO,[Vector2(.024,-.036),Vector2(.031,-.036),Vector2(.036,-.032),Vector2(.036,.032),Vector2(.031,.036),Vector2(.024,.036)],ROLLER,b.PAINT,18,spin)
	for side in [-1.,1.]:
		b.rod(Vector3(side*.027,0,0),Vector3(side*.033,0,0),.0373,METAL,b.PAINT,18)
	# A quite different section from the solid, rounded phenolic handle.
	for side in [-1.,1.]:
		var row=Vector3(0,-.122,side*.0046)
		b.box(row,Vector3(.046,.198,.008),LEATHER)
	var pin=Vector3(0,-.206,0)
	b.soft(pin,Vector3(.068,.052,.034),.01,PLASTIC)
	b.rod(pin-Vector3.RIGHT*.037,pin+Vector3.RIGHT*.037,.01,METAL,b.PAINT,12)
	for height in [-.056,-.156,-.207]:
		var mark=Vector3.UP*height
		var size=.011 if height<-.2 else .0056
		var depth=.018 if height<-.2 else .0094
		b.rod(mark-Vector3.BACK*depth,mark+Vector3.BACK*depth,size,STUD,b.PAINT,14)
		b.rod(mark-Vector3.BACK*(depth+.001),mark+Vector3.BACK*(depth+.001),size*.57,RUBBER,b.PAINT,12)
	handle()
	var mesh=b.bake()
	mesh.surface_set_material(0,null)
	var tris=mesh.surface_get_array_index_len(0)/3
	print("STRAP_MASTER ",mesh.get_aabb()," ",tris," tris")
	if mesh.get_surface_count()!=1 or tris>1950:
		quit(1)
		return
	var err=ResourceSaver.save(mesh,"res://assets/after_hours/car_grip.res",ResourceSaver.FLAG_COMPRESS)
	quit(0 if err==OK else 1)

func handle():
	# Turn the shoulder, radius and lower knuckle without a broken miter.
	# Four subtle finger saddles are cut into the inside of the lower bar.
	var path=[]
	for p in [Vector2(-.011,-.219),Vector2(-.023,-.238),Vector2(-.077,-.312),Vector2(-.084,-.326),Vector2(-.085,-.338),Vector2(-.081,-.348),Vector2(-.073,-.356),Vector2(-.062,-.359)]: path.append(p)
	var tail=path.duplicate()
	for i in range(-10,11):
		var x=i*.0056
		path.append(Vector2(x,-.36))
	tail.reverse()
	for p in tail: path.append(Vector2(-p.x,p.y))
	b.use(b.PAINT)
	var n=12
	for j in path.size():
		var pt=path[j]
		var along=(path[mini(j+1,path.size()-1)]-path[maxi(j-1,0)]).normalized()
		var up=Vector3(-along.y,along.x,0.)
		var width=1.-.24*smoothstep(-.34,-.236,pt.y)
		for i in n:
			var angle=TAU*i/n
			var normal=up*cos(angle)+Vector3.FORWARD*sin(angle)
			var inside=maxf(0.,cos(angle))
			var saddle=(.5-.5*cos(223.*pt.x))*.003*inside if j>=8 and j<path.size()-8 else 0.
			b.point(Vector3(pt.x,pt.y,0)+normal*(.018*width-saddle),normal,PLASTIC)
		if j: b.join(b.count-2*n,n)
