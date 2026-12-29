extends "res://scripts/campaign/night_tailor.gd"
## SAFE-07. The milky linen over the red sleeves belongs to the serving
## hatch, not to a second copy of the actor. The skirt stays with her
## pelvis as the chest bends over the cold side of the counter.
const PINE=Color("215655")
const JADE=Color("478178")
const ECRU=Color("fff1d7")
const HEM=Color("dbceb5")
const OCHRE=Color("bb8148")
var hands: SkeletonModifier3D
var bodice: MeshInstance3D
var skirt: MeshInstance3D
var linen: MeshInstance3D
var torso=0.
var brow=Basis.IDENTITY
# The server can take a step between skeleton updates (several physics
# ticks per draw). Keep both fitted landmarks on the same moving rig as
# the fabric, but sample them from the modified bones, not the mesh.
var hip_anchor=Vector3.INF
var collar_anchor=Vector3.INF
var fitted_hip: Vector3:
	get: return hands.rig.to_global(hip_anchor) if hip_anchor.is_finite() else Vector3.INF
var fitted_collar: Vector3:
	get: return hands.rig.to_global(collar_anchor) if collar_anchor.is_finite() else Vector3.INF

func fit(pose_driver):
	if not pose_driver.joints.has_all(["hips","head","neck","left_arm","right_arm"]): return
	hands=pose_driver
	var rig=hands.rig
	var cut_sheet=get_script().new()
	cut_sheet.tunic()
	bodice=cut_sheet.mount(hands,"Kitchen03",1,34.)
	cut_sheet=get_script().new()
	cut_sheet.hemline()
	skirt=cut_sheet.mount(hands,"Oilcloth",1,34.)
	cut_sheet=get_script().new()
	cut_sheet.kerchief()
	linen=cut_sheet.mount(hands,"TiedCap",1,34.)
	brow=(rig.global_basis*rig.get_bone_global_rest(hands.joints.head).basis).orthonormalized().inverse()*hands.actor.global_basis
	rig.skeleton_updated.connect(stitch)
	stitch()

func joint(tag: String) -> Vector3:
	return hands.pose(hands.joints[tag]).origin

func stitch():
	if not is_instance_valid(bodice) or not hands.actor.visible: return
	# Snapshot the fitted endpoints before SkeletonModifier3D restores
	# the rest of the animation at the end of the rig update.
	hip_anchor=hands.rig.get_bone_global_pose(hands.joints.hips).origin
	collar_anchor=hands.rig.get_bone_global_pose(hands.joints.neck).origin
	var hip=fitted_hip
	var axis=fitted_collar-hip
	var up=axis.normalized()
	var across=(joint("left_arm")-joint("right_arm")).slide(up).normalized()
	torso=axis.length()
	bodice.global_transform=Transform3D(Basis(across,up*torso/.5,across.cross(up)),hip)
	skirt.global_transform=Transform3D(hands.actor.global_basis,hip)
	var head=hands.pose(hands.joints.head)
	linen.global_transform=Transform3D(head.basis.orthonormalized()*brow,head.origin)

func kerchief():
	# The edge is doubled and bound behind the ears.
	cut([[.132,.095,.119,-.002],[.154,.105,.121,-.009],[.182,.111,.126,-.012],[.212,.106,.119,-.014],[.226,.094,.112,-.018],[.242,.069,.081,-.023],[.25,.026,.032,-.029],[.253,.001,.001,-.028]],ECRU,.02,44)
	band(.139,.102,.126,.019,PINE,-.005,0.,CLOTH)
	band(.151,.104,.126,.005,JADE,-.006,0.,CLOTH)
	for side in [-1.,1.]:
		tube([Vector3(side*.098,.145,0.),Vector3(side*.088,.125,-.077),Vector3(side*.062,.102,-.105),Vector3(0,.083,-.124)],.009,PINE,CLOTH)
		soft(Vector3(side*.021,.045,-.132),Vector3(.038,.014,.116),.008,JADE,CLOTH,Basis(Vector3.BACK,side*.42)*FRONT)
	soft(Vector3(0,.083,-.135),Vector3(.052,.034,.035),.012,PINE,CLOTH)
	for n in 10:
		var a=TAU*n/10.
		tube([Vector3(cos(a)*.104,.156,sin(a)*.122-.009),Vector3(cos(a)*.111,.186,sin(a)*.126-.012),Vector3(cos(a)*.104,.214,sin(a)*.12-.014),Vector3(cos(a)*.069,.241,sin(a)*.082-.023)],.0013,HEM,CLOTH)

func hemline():
	cut([[-.348,.224,.172,.019],[-.336,.227,.173,.019],[-.316,.225,.172,.019],[-.24,.211,.17,.018],[-.102,.202,.158,.01],[-.033,.196,.149],[.018,.184,.141],[.052,.171,.133]],JADE,.026,44,CLOTH,false)
	band(-.329,.231,.184,.016,PINE,.018,0.,CLOTH)
	band(-.305,.23,.182,.005,ECRU,.018,0.,CLOTH)
	# Belt, tie, pouch with a folded dish cloth.
	band(-.011,.196,.178,.057,PINE,.003,0.,CLOTH)
	band(-.026,.197,.18,.006,ECRU,.003,0.,CLOTH)
	for side in [-1.,1.]:
		soft(Vector3(side*.033,-.015,-.163),Vector3(.038,.018,.162),.01,PINE,CLOTH,Basis(Vector3.BACK,side*.51)*FRONT)
	soft(Vector3(0,.012,-.168),Vector3(.061,.041,.033),.01,JADE,CLOTH)
	for i in 5:
		var a=(i-2)*.176
		var r=Basis(Vector3.UP,a)
		soft(r*Vector3(0,-.159,.2),Vector3(.045,.019,.146),.008,PINE,CLOTH,r*FRONT)
		box(r*Vector3(0,-.094,.211),Vector3(.042,.005,.002),HEM,CLOTH,r)
	for j in 3:
		var r=Basis(Vector3.UP,.54+j*.097)
		soft(r*Vector3(0,-.114,.19),Vector3(.031,.019,.234-j*.009),.009,HEM if j==1 else ECRU,CLOTH,r*FRONT)

# A curved bib with rolled edges. The hem is tucked below the belt.
func bib(x: float,u: float) -> Vector3:
	var w=lerpf(.165,.124,smoothstep(.24,.95,u))
	var y=lerpf(-.026,.389,u)
	# Eased under the apron band. Carry the allowance all the way out
	# to the two straps so the blouse never cuts through the cloth.
	var depth=.167+.026*smoothstep(.45,.82,u)-.014*smoothstep(.93,1.,u)
	return Vector3(x*w,y,depth-.014*x*x-.015*pow(x,6)+.002*sin(13*x-u*2.))

func tunic():
	use(CLOTH)
	for j in 21:
		for i in 29:
			var t=1.-i/14.
			var u=j/20.
			var dye=PINE if i==0 or i==28 or j==20 else HEM if i%26==1 or j in [1,18] else ECRU
			point(bib(t,u),Vector3(.65*t,-.023,1.).normalized(),dye)
		if j: join(count-58,29,false)
	for side in [-1.,1.]:
		var edge=[]
		for j in 21: edge.append(bib(side,j/20.))
		tube(edge,.0036,JADE,CLOTH)
		var anchor=bib(.765*side,.963)
		var route=[anchor,Vector3(.094*side,.405,.143),Vector3(.099*side,.45,.096),Vector3(.103*side,.486,.039),Vector3(.101*side,.488,-.047),Vector3(.094*side,.417,-.119),Vector3(.071*side,.254,-.148),Vector3(.123*side,.02,-.108)]
		for j in range(1,route.size()):
			var first=route[j-1]; var to=route[j]
			var along=(to-first).normalized()
			var out=Vector3.RIGHT.cross(along).normalized()
			box(first.lerp(to,.5),Vector3(.033,first.distance_to(to)+.005,.006),PINE,CLOTH,Basis(along.cross(out),along,out))
		soft(anchor+Vector3(0,-.016,.003),Vector3(.034,.009,.055),.007,JADE,CLOTH,FRONT)
		rod(anchor+Vector3(0,-.021,.003),anchor+Vector3(0,-.021,.011),.005,OCHRE,METAL,14)
	# Canteen 03. Stitched digits and slightly uneven mending below.
	var patch=Vector3(0,.252,.195)
	soft(patch,Vector3(.108,.012,.079),.009,PINE,CLOTH,FRONT)
	for i in 2:
		var p=patch+Vector3(i*.044-.022,0,.007)
		for y in [-.022,0.,.022]:
			if i==0 and y==0.: continue
			box(p+Vector3(0,y,0),Vector3(.031,.006,.003),ECRU)
		for x in [-.013,.013]:
			if i==1 and x<0: continue
			box(p+Vector3(x,0,0),Vector3(.006,.041,.003),ECRU)
	for i in 4:
		var hem=bib(-.32+i*.067,.44)
		rod(hem+Vector3(-.005,.004,.003),hem+Vector3(.004,-.006,.003),.0017,OCHRE,CLOTH)
