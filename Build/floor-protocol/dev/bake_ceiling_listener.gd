extends SceneTree
## Offline lofts for the upstairs tenant. Coordinates on the face are the
## landmarks of listener.png (1086 x 1448); the pivot runs through the eyes.
## No editor plugin or external modelling package required.
const DEST="res://assets/fieldwork/listener/"
const PX=.000224
const BONE=Color("cdb999")
const CUFF=Color("383a34")
const SHIRT=Color("292a28")
const THREAD=Color("961d17")
const HAIR=Color("211e1b")

class Loft:
	var points=PackedVector3Array()
	var tex=PackedVector2Array()
	var tint=PackedColorArray()
	var faces=PackedInt32Array()

	func vertex(v: Vector3,uv: Vector2,color: Color):
		points.append(v); tex.append(uv); tint.append(color)

	# Radius around +Y. Rings are built bottom first, looking out of +Z.
	func join_rings(start: int,n: int):
		for i in n:
			var a=start+i
			var b=start+(i+1)%n
			faces.append_array(PackedInt32Array([a,a+n,b,b,a+n,b+n]))

	func sweep(path: Array,color: Color,sides=12,folds=0.):
		# Each profile point is x/y/z, radius, optional front thickness, tint.
		for k in path.size():
			var p=path[k]
			var shade=p[5] if p.size()>5 else 1.
			var depth=p[4] if p.size()>4 else p[3]
			for i in sides:
				var a=i*TAU/sides
				var fold=folds*(cos(a*7.+p[1]*3.)+.32*sin(a*13.-p[1]*6.))
				var at=Vector3(p[0],p[1],p[2])+Vector3(p[3]*sin(a),0,depth*cos(a))*(1.+fold)
				vertex(at,Vector2(float(i)/sides,float(k)/(path.size()-1)),color*Color(shade,shade,shade,1.))
			if k>0: join_rings(points.size()-sides*2,sides)

	func save(part: String):
		var normals=PackedVector3Array()
		normals.resize(points.size())
		for i in range(0,faces.size(),3):
			var a=faces[i]; var b=faces[i+1]; var c=faces[i+2]
			var n=(points[c]-points[a]).cross(points[b]-points[a])
			for j in [a,b,c]: normals[j]+=n
		for i in normals.size(): normals[i]=normals[i].normalized()
		var data=[]
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX]=points
		data[Mesh.ARRAY_TEX_UV]=tex
		data[Mesh.ARRAY_NORMAL]=normals
		data[Mesh.ARRAY_COLOR]=tint
		data[Mesh.ARRAY_INDEX]=faces
		var mesh=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		var path=DEST+part+".res"
		var error=ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)
		print("ATTIC mesh=",part," vertices=",points.size()," tris=",faces.size()/3," status=",error)
		return error==OK

func bump(x: float,v: float,cx: float,cy: float,width: float,height: float) -> float:
	return exp(-pow((x-cx)/width,2.)-pow((v-cy)/height,2.))

# Map the painted face orthographically onto
# the front, retaining the bridge, orbits, upper lip and mandible in profile.
func face() -> Loft:
	var mesh=Loft.new()
	var outline=[[10,16],[18,83],[44,171],[94,258],[173,333],[286,392],
		[409,428],[533,441],[689,426],[792,396],[911,363],[1000,337],
		[1101,296],[1199,239],[1312,157],[1396,88],[1427,55],[1435,5]]
	var count=104
	for j in 101:
		var v=lerpf(1435.,10.,j*.01)
		var k=1
		while outline[k][0]<v: k+=1
		var low=outline[k-1]; var high=outline[k]
		var radius=lerpf(low[1],high[1],inverse_lerp(low[0],high[0],v))
		var slope=clampf((v-775.)/650.,0.,1.)
		var edge=-.009+.074*pow(slope,1.8)
		for i in count:
			var a=TAU*i/count
			var sx=sin(a)
			var front=cos(a)
			var x=radius*sx
			var u=absf(x)
			var z=edge+front*radius*PX*1.18
			if front>=0.:
				var width=clampf(radius/420.,0.,1.)
				z=edge+pow(front,.74)*(.099+.008*slope)*pow(width,.81)
				z-=.023*bump(u,v,218.,586.,124.,101.)
				z+=.010*bump(u,v,199.,443.,166.,69.)
				z+=.014*bump(u,v,267.,734.,145.,107.)
				z-=.006*bump(u,v,293.,904.,135.,97.)
				z+=.020*bump(x,v,0.,716.,62.,244.)
				z+=.028*bump(x,v,0.,855.,83.,78.)
				z+=.009*bump(u,v,82.,870.,48.,47.)
				z-=.006*bump(u,v,65.,908.,23.,19.)
				z+=.009*bump(x,v,0.,1027.,142.,96.)
				z-=.009*bump(x,v,0.,1090.-.0008*x*x,226.,25.)
				z+=.006*bump(x,v,0.,1137.,141.,41.)
				z+=.009*bump(x,v,0.,1289.,105.,77.)
			var ink=Color(1.,1.,1.,smoothstep(-.07,.31,front))
			mesh.vertex(Vector3(x*PX,(582.-v)*PX,z),Vector2((543.+x)/1086.,v/1448.),ink)
		if j>0: mesh.join_rings(mesh.points.size()-count*2,count)
	return mesh

func locks() -> Loft:
	var mesh=Loft.new()
	var random=RandomNumberGenerator.new()
	random.seed=712
	# The head hangs upside down; +Y in skull space points at the floor.
	# Stagger clumped locks with flyaway hairs and exposed wet scalp.
	for side in [-1.,1.]:
		for i in 47:
			var band=i%4
			var x=side*random.randf_range(.074,.097)
			var y=random.randf_range(-.066,.032)
			var z=random.randf_range(-.082,.039) if band else random.randf_range(.047,.071)
			var r=random.randf_range(.002,.007) if i<21 else random.randf_range(.00034,.0017)
			var length=random.randf_range(.23,.49)
			var curl=random.randf_range(-.035,.026)
			var phi=random.randf_range(.0,TAU)
			var path=[]
			for j in 21:
				var t=j/20.
				var offset=.015*sin(PI*t)+.005*sin(6.*t+phi)+curl*t*t
				var p=x+side*offset-side*.019*(1.-smoothstep(.0,.23,t))
				var back=z-.02*t+.008*cos(13.*t+phi)
				back*=.69+.31*smoothstep(.0,.15,t)
				path.append([p,y+length*t,back,r*(1.-.995*pow(t,2.6)),r*.59*(1.-t),.6+.49*sin(t*PI)])
			mesh.sweep(path,HAIR,5)
		# The hairline follows the forehead before the strands pull free.
		for i in 19:
			var t=i/18.
			var x=side*(.013+.078*t)
			var y=.112-.084*pow(t,2.)
			var r=random.randf_range(.0004,.0024)
			var twist=random.randf_range(.004,.04)*side
			var length=random.randf_range(.19,.40)
			var fringe=[]
			for j in 16:
				var k=j/15.
				var back=.012+.023*sin(PI*t)+.024*sin(k*4.)+.008*sin(k*6.+i)
				fringe.append([x+twist*sin(k*3.)+.002*cos(k*13.+i),y+length*k,back,r*(1.-k*.993)])
			mesh.sweep(fringe,HAIR,5)
	for i in 15:
		var x=random.randf_range(-.074,.074)
		var spread=random.randf_range(-.043,.043)
		var path=[]
		var r=random.randf_range(.0012,.009)
		var length=random.randf_range(.14,.29)
		for j in 10:
			var t=j/9.
			path.append([x+t*spread+.009*sin(7.*t+i),.064+length*t,-.026+.005*sin(8.*t),r*(1.-t*.99)])
		mesh.sweep(path,HAIR,6)
	return mesh

func shroud() -> Loft:
	var mesh=Loft.new()
	# The neck disappears into the collar. Rucked fabric broadens at the
	# two shoulder seams, then narrows again as it enters the ceiling.
	mesh.sweep([[0,-.06,0,.036],[0,.02,0,.064],[.006,.15,0,.047],[0,.28,0,.058]],Color("76695b"),32,.047)
	mesh.sweep([[0,.092,.012,.058,.047],[0,.115,.014,.072,.062],[0,.122,.015,.074,.062],
		[0,.134,.011,.065,.053],[0,.181,.011,.093,.076],[0,.202,0,.183,.092],
		[.004,.237,0,.222,.115],[.005,.286,0,.225,.132],[.009,.344,0,.185,.115],
		[-.008,.41,0,.168,.106],[0,.49,0,.151,.1],[0,.62,0,.14,.119],[.016,.91,0,.133,.107],
		[.04,1.2,0,.163,.09],[.013,1.76,0,.11,.088],[0,2.31,0,.127,.074],[0,3.6,0,.13,.07]],SHIRT,48,.103)
	for j in 3:
		var at=.105+.009*j
		mesh.sweep([[0,at,.013,.073,.066],[0,at+.003,.013,.074,.067],[0,at+.006,.013,.073,.066]],THREAD if j==2 else CUFF,34,.029)
	for side in [-1.,1.]:
		# Uneven pleats with frayed ends along the collarbone.
		for j in 7:
			var n=j*.023
			mesh.sweep([[side*(.076+n),.126+.011*(j%3),.04,.0002],
				[side*(.071+n),.192,.051,.009],[side*(.059+n),.251,.074,.019],
				[side*(.026+n),.338,.086,.023],[side*(.029+n*.6),.49,.061,.009]],SHIRT.lightened(.026),8)
	return mesh

func hand() -> Loft:
	var mesh=Loft.new()
	# Back of the hand faces the eye; the fingertips point at the floor.
	# Long tendons run behind individual nails, phalanges and tendon knots.
	mesh.sweep([[0,-.03,0,.003],[0,-.018,0,.039,.014],[0,0,0,.052,.019],
		[.002,.031,0,.05,.018],[.005,.065,0,.039,.021],[.005,.105,0,.03,.021],
		[.002,.15,-.006,.029,.026,.83],[.005,.185,-.009,.028,.026,.62],[.006,.217,-.013,.001]],BONE,24,.025)
	for i in 4:
		var start=mesh.points.size()
		var x=(i-1.5)*.025
		var length=[.138,.168,.147,.114][i]
		var reach=[-.025,-.008,.023,.047][i]
		var profile=[[.0,.010],[.045,.012],[.10,.013],[.16,.010],[.26,.009],[.36,.008],[.408,.010],[.44,.011],[.47,.009],[.57,.008],[.68,.007],[.73,.009],[.78,.007],[.84,.0064],[.91,.0062],[.96,.0057],[.98,.005],[1.,.001]]
		var path=[]
		for ring in profile:
			var t=ring[0]; var r=ring[1]
			var z=.006+.026*sin(t*PI)-.014*t
			path.push_front([x+reach*t,.014-length*t,z,r,r*1.04,(.81+.17*cos(13.*t))*(1.-.54*smoothstep(.52,.98,t))])
		mesh.sweep(path,BONE,14)
		var tip=x+reach
		mesh.sweep([[tip+reach*.05,-length-.003,-.018,.0003],
			[tip,.014-length,-.001,.004,.001],[tip-reach*.05,.014-length*.94,.003,.0054,.0017],
			[tip-reach*.12,.014-length*.85,.010,.005,.002],[tip-reach*.16,.015-length*.84,.012,.003,.001]],Color("483831"),9)
		mesh.sweep([[x,0,.015,.005],[x*.95,.024,.017,.0037],[x*.6,.067,.019,.0029],[x*.25,.15,.018,.0008]],Color("c3b69e"),9)
		if i==2:
			for h in [0.,.004,.008]:
				mesh.sweep([[x+.009,-.046+h,.025,.011],[x+.008,-.042+h,.025,.0115]],THREAD,12)
		# The nail, skin and thread always flex together. Alpha is the
		# finger ID, including where two neighbouring knuckles overlap.
		for j in range(start,mesh.points.size()):
			mesh.tint[j].a=(i+1)*.2
	mesh.sweep([[-.085,-.056,-.038,.0005],[-.086,-.051,-.032,.006],[-.079,-.014,-.016,.012],
		[-.074,-.009,-.01,.014],[-.066,.015,-.009,.013],[-.051,.033,-.006,.018],[-.029,.068,0,.017],[-.02,.086,0,.005]],BONE,12)
	# Frayed sleeve, with paired faded piping around the cuff.
	mesh.sweep([[.003,.153,-.007,.043,.039],[.003,.17,-.007,.046,.04],
		[.004,.18,-.007,.047,.04],[.005,.194,-.009,.038,.035],[.008,.224,-.016,.057,.051],
		[.014,.257,-.023,.046,.044],[.024,.285,-.035,.061],[.045,.386,-.059,.063],
		[.058,.415,-.075,.055],[.062,.45,-.077,.077],[.068,.498,-.087,.064],
		[.049,.54,-.084,.068],[0,.66,-.085,.078],[-.036,.762,-.113,.07],[-.068,.94,-.122,.063],
		[-.093,1.56,-.122,.049],[-.11,2.7,-.122,.054],[-.11,3.45,-.122,.052]],SHIRT,28,.11)
	for h in [.164,.176]:
		mesh.sweep([[.003,h,-.007,.048,.042],[.003,h+.004,-.007,.049,.043]],CUFF.lightened(.14),28,.107)
	return mesh

func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	var ok=face().save("mask") and locks().save("hair") and shroud().save("coat") and hand().save("hand")
	quit(0 if ok else 1)
