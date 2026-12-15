extends RefCounted
## One indexed solid for each serving. The bowl, wood, food and filling all
## have their own roughness and UV islands. Construction units: millimetres.
const POT=preload("res://assets/fieldwork/kitchen_stock.png")
const OVEN=preload("res://assets/fieldwork/bread_day.png")
const MARKET=preload("res://assets/fieldwork/steamer_skin.png")
const GLAZE=preload("res://assets/fieldwork/china_ware.png")
const IVORY=Color("fff3dc")
const JADE=Color("5e9682")
const BLUE=Color("204886")
const WARM=Color("e4ae63")

class Batch:
	var mesh=PackedVector3Array()
	var uv=PackedVector2Array()
	var color=PackedColorArray()
	var normal=PackedVector3Array()
	var indices=PackedInt32Array()
	var texture: Texture2D
	var matte: float
	func _init(sheet: Texture2D,rough: float):
		texture=sheet
		matte=rough
	func point(v: Vector3,coord: Vector2,tint=Color.WHITE):
		mesh.append(v*.001)
		normal.append(Vector3.ZERO)
		uv.append(coord)
		color.append(tint.srgb_to_linear())

	func triangle(a: int,b: int,c: int):
		var cross=(mesh[c]-mesh[a]).cross(mesh[b]-mesh[a])
		if cross.length_squared()<1.e-22:return
		indices.append(a); indices.append(b); indices.append(c)
		for idx in [a,b,c]:normal[idx]+=cross

	# Each row goes round the item, back seam duplicated for UV wrapping.
	func stitch(steps: int,rows: int):
		var pitch=steps+1
		var base=mesh.size()-rows*pitch
		for j in rows-1:
			for i in steps:
				var k=base+j*pitch+i
				triangle(k,k+pitch,k+1)
				triangle(k+1,k+pitch,k+pitch+1)
		for j in rows:
			var n=base+j*pitch
			if mesh[n].distance_squared_to(mesh[n+steps])<1.e-12:
				var edge=normal[n]+normal[n+steps]
				normal[n]=edge; normal[n+steps]=edge
			if mesh[n].distance_squared_to(mesh[n+steps/2])<1.e-12:
				# Smooth the fan wrapped round a single point.
				var sum=Vector3.ZERO
				for i in steps:sum+=normal[n+i]
				for i in pitch:normal[n+i]=sum

	func bake(out: ArrayMesh):
		if indices.is_empty():return
		for i in normal.size():
			normal[i]=normal[i].normalized() if normal[i].length_squared()>1.e-24 else Vector3.UP
		var arrays=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=mesh
		arrays[Mesh.ARRAY_NORMAL]=normal
		arrays[Mesh.ARRAY_TEX_UV]=uv
		arrays[Mesh.ARRAY_COLOR]=color
		arrays[Mesh.ARRAY_INDEX]=indices
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		var mat=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.albedo_texture=texture
		mat.roughness=matte
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		mat.texture_repeat=false
		out.surface_set_material(out.get_surface_count()-1,mat)

var stew=Batch.new(POT,.35)
var bread=Batch.new(OVEN,.76)
var veg=Batch.new(MARKET,.62)
var clay=Batch.new(GLAZE,.29)
var bamboo=Batch.new(GLAZE,.71)
var accent=Batch.new(null,.52)
var tasted=false

func cook(key: String,after=false) -> ArrayMesh:
	tasted=after
	match key:
		"food","noodle_soup","curry":bowl(key)
		"bread":loaf()
		"sandwich":sandwich()
		"muffin":muffin()
		"dumplings":basket()
	var out=ArrayMesh.new()
	for batch in [stew,bread,veg,clay,bamboo,accent]:batch.bake(out)
	out.resource_name="HalfServing_"+key if tasted else "Serving_"+key
	return out

func quad(uv: Vector2,index: int) -> Vector2:
	return Vector2(index%2,index>>1)*.5+Vector2(.009,.009)+uv.clamp(Vector2.ZERO,Vector2.ONE)*.482

func direction(u: float) -> Vector2:
	return Vector2(sin(TAU*(u-.5)),cos(TAU*(u-.5)))

func radial(p: Vector2,y: float) -> Vector3:
	return Vector3(p.x,y,p.y)

# Turn a coloured rim or one of the continuous printed bands on the pot.
func turn(path: Array,band: int=-1,segments=56):
	var batch=accent if band<0 else clay if band<2 else bamboo
	for row in path:
		for i in segments+1:
			var u=i/float(segments)
			var uv=Vector2.ZERO if band<0 else Vector2(.005+.99*u,band*.25+.0045+row[2]*.241)
			batch.point(radial(direction(u)*row[0],row[1]),uv,row[2] if band<0 else Color.WHITE)
	batch.stitch(segments,path.size())

func bowl(key: String):
	var jade=key=="food"
	var trim=JADE if jade else BLUE if key=="noodle_soup" else Color("90552e")
	var ceramic=Color("dce6cf") if jade else IVORY
	turn([[0,-29,ceramic],[31,-29,ceramic],[32,-32,trim],[36,-32,ceramic],[38,-30,ceramic],[38,-26,trim],[41,-24,trim]])
	turn([[41,-24,1.],[53,-20,.87],[66,-12,.67],[76,-1,.48],[82,12,.24],[85,23,0.]],1 if jade else 0)
	turn([[85,23,trim],[86,25,trim],[86,27,trim],[85,28.8,ceramic],[83.5,29.4,ceramic],[81.5,29,ceramic],[80.5,27,trim],[80,25,trim],[79,21,ceramic],[76,11,ceramic],[72,0,ceramic],[61,-12,ceramic],[40,-19,ceramic],[0,-19,ceramic]])
	var tile=0 if jade else 1 if key=="noodle_soup" else 2
	var radius=74.4 if tasted else 78.7
	var surface=4. if tasted else 18.
	fill(tile,radius,surface)
	if tile!=1:
		for i in 7:
			var pos=Vector2(.618,.52)+Vector2.RIGHT.rotated(i*2.39)*(.024+i*.014)
			var height=surface+food_height(tile,pos)
			onion(radial((pos-Vector2(.5,.5))*radius*2.,height+1.),i*1.6)

# SAFE-07 has wider enamel ware, but serves the same rice and curry.
# Keep the food one separate mesh so the echo never alters the real plate.
func ration(radius: float,waterline: float) -> ArrayMesh:
	fill(2,78.7,18.)
	for j in stew.mesh.size():
		var v=stew.mesh[j]
		stew.mesh[j]=Vector3(v.x*radius/.0787,(v.y-.018)*.94+waterline,v.z*radius/.0787)
		stew.normal[j]*=Vector3(.0787/radius,1./.94,.0787/radius)
	var out=ArrayMesh.new()
	stew.bake(out)
	return out

func fill(tile: int,radius: float,surface: float):
	# Lift real silhouettes through the stock, including the egg and its yolk.
	for j in 22:
		var r=1.-j/21.
		for k in 65:
			var dir=direction(k/64.)
			var pc=dir*r
			var uv=pc*.496+Vector2(.5,.5)
			var offset=food_height(tile,uv)*(1.-smoothstep(.79,1.,r))
			var point=radial(pc*radius,surface+offset)
			stew.point(point,quad(uv,tile),Color.WHITE.darkened(.085*smoothstep(.84,1.,r)))
	stew.stitch(64,22)
	if tile==2:rice(surface)

func mound(uv: Vector2,center: Vector2,radii: Vector2) -> float:
	var d=(uv-center)/radii
	return 1.-smoothstep(.25,1.,d.length_squared())

func food_height(tile: int,p: Vector2) -> float:
	var rough=sin(23*p.x+17*p.y)+.53*cos(42*p.x-28*p.y)
	if tile==1:
		var egg=mound(p,Vector2(.76,.478),Vector2(.216,.278))
		var yolk=mound(p,Vector2(.755,.477),Vector2(.16,.188))
		return egg*9.7+yolk*4.3+(1.-egg)*(rough*.85+sin(116*p.y+cos(p.x*31.))*.59+1.2)
	if tile==2:
		return 1.+rough*.55+11.*mound(p,Vector2(.455,.563),Vector2(.254,.225))+7.*mound(p,Vector2(.757,.739),Vector2(.19,.185))+5.*mound(p,Vector2(.824,.368),Vector2(.172,.184))
	return 1.+rough*.68+10.*mound(p,Vector2(.35,.188),Vector2(.23,.175))+8.*mound(p,Vector2(.55,.52),Vector2(.174,.16))+12.*mound(p,Vector2(.5,.812),Vector2(.212,.184))+8.*mound(p,Vector2(.799,.38),Vector2(.193,.172))

func onion(center: Vector3,angle: float):
	var pose=Basis(Vector3.UP,angle)*Basis(Vector3.RIGHT,.38)
	var green=Color("65982d")
	for pair in [[2.9,-1.9],[3.4,1.6],[1.85,1.4],[1.4,-1.9],[2.9,-1.9]]:
		for j in 10:
			accent.point(center+pose*radial(direction(j/9.)*pair[0]*Vector2(1.48,1),pair[1]),Vector2.ZERO,green.lightened(.14 if pair[1]>0 else 0.))
	accent.stitch(9,5)

func rice(surface: float):
	for j in 15:
		var r=1.-j/14.
		for k in 49:
			var pc=direction(k/48.)*r
			var top=1.-pc.length_squared()
			var h=surface+22.*sqrt(top if top>0. else 0.)-2.
			var at=Vector2(-27.,0.)+pc*Vector2(39.,59.)
			h+=1.25*sin(at.x*1.8+at.y)*top
			stew.point(radial(at,h),quad(pc*.485+Vector2(.5,.5),3))
	stew.stitch(48,15)
	# Lift a few intact grains over the curved surface so the edge catches
	# the light even from across the canteen window.
	for i in 66:
		var s=Vector2.RIGHT.rotated(i*2.39996)*sqrt((i+.43)/78.)
		var pos=Vector2(-27.,0.)+s*Vector2(39.,59.)
		var rise=maxf(.01,1.-s.length_squared())
		var up=Vector3(s.x*22./39.,sqrt(rise),s.y*22./59.).normalized()
		var align=Basis(Quaternion(Vector3.UP,up))*Basis(Vector3.UP,1.88*i)
		var at=radial(pos,surface+22.*sqrt(rise)-1.6)
		for row in [[0.,-1.1],[1.,-.25],[.88,.64],[0.,1.34]]:
			for k in 7:
				var dir=direction(k/6.)
				var grain=radial(dir*row[0]*Vector2(3.2,1.5),row[1])
				var tone=Color.WHITE.darkened(.026*(i%4))
				stew.point(at+align*grain,quad(Vector2(.41,.39)+dir*.043*row[0],3),tone)
		stew.stitch(6,4)

# A cross-section is common to the farmer's loaf, the cake crown and the
# laminated sandwich. At the mouth remove one end, then turn back across
# a newly exposed, slightly scooped cut. No duplicate food at the lip.
enum Bake { LOAF, CAKE, BASE, PASTRY }
func pastry(kind: int,x: float,s: Vector2) -> Vector3:
	var scale=sqrt(maxf(0.,1.-x*x))
	var top=-s.x
	var side=s.y
	var warp=cos(13.*x+side*2.)*.41+sin(18.*side+7.*x)*.56
	match kind:
		Bake.LOAF:
			var rise=pow(scale,.71)
			var high=top*rise
			var slash=sin((x+.53*side*rise)*11.6+.6)
			var crumb=high*43.+1.45*warp*rise-4.4*pow(maxf(0.,slash),7.)*maxf(0.,high)
			return Vector3(x*99.,maxf(-35.,crumb),side*52.*rise)
		Bake.CAKE:
			var r=1.+.03*warp
			return Vector3(x*42.,maxf(7.,15.+top*23.5*scale*r),side*42.*scale*r)
		Bake.BASE:
			return Vector3(x*84.,maxf(-34.,-19.+16.*top*pow(scale,.68)),side*46.*pow(scale,.7)+9.*x*x)
		_:
			var fold=pow(.5+.5*cos(19.*x+side*1.7),.36)
			var radius=(.82+.20*fold)*pow(scale,.61)
			var top_y=maxf(3.,11.-8.*absf(x)+(27.*radius+warp*.85*scale)*top)
			return Vector3(x*87.,top_y,side*48.*radius+18.*x*x-6.)

func crust(kind: int):
	var rim=[]
	var start=[-.71,-.62,-.8,-.785][kind] if tasted else -1.
	var tile=[0,1,2,2][kind]
	var n=64 if kind==Bake.PASTRY else 40
	var steps=36
	for j in n+1:
		var t=j/float(n)
		var x=lerpf(start,1.,(1.-cos(t*PI))*.5)
		for i in steps+1:
			var s=direction(i/float(steps))
			var drift=(.028*sin(12.*s.y+3.*s.x)+.024*s.x)*pow(1.-t,7.) if tasted else 0.
			var v=pastry(kind,x+drift,s)
			if j==0 and tasted:rim.append(v)
			var uv=Vector2(.5+x*.485,.5+s.y*pow(maxf(0.,1.-x*x),.22)*.495)
			if kind==Bake.CAKE:uv=Vector2(.5+v.x/89.,.5+v.z/88.)
			if kind==Bake.PASTRY:uv=Vector2(.5+v.z/120.,.5+x*.48)
			var shade=smoothstep(-.18,.8,s.x)*.36
			bread.point(v,quad(uv,tile),Color.WHITE.darkened(shade))
	bread.stitch(steps,n+1)
	if not tasted:return
	var box=AABB(rim[0],Vector3.ZERO)
	for p in rim:box=box.expand(p)
	var middle=box.get_center()
	for j in 6:
		var t=j/5.
		for v in rim:
			var p=middle.lerp(v,t)
			p.x+=(1.-t)*(5.+2.*sin(p.z*1.24)*sin(p.y*.84))
			bread.point(p,quad(Vector2(.5,.5)+Vector2(p.z-middle.z,p.y-middle.y)*.011,3),Color.WHITE.darkened(.13*t*t))
	bread.stitch(steps,6)

func loaf():crust(Bake.LOAF)

func muffin():
	# Real ridges catch the side light through the printed paper.
	var rings=[[0.,-38.,1.],[25.,-38.,.97],[26.,-36.,.94],[33.,8.,0.],[32.,9.,.02],[30.,5.,.21],[0.,5.,.25]]
	for ring in rings:
		for i in 65:
			var dir=direction(i/64.)
			var r=ring[0]+(i%2)*1.88 if ring[0]>0. else 0.
			veg.point(radial(r*dir,ring[1]),quad(Vector2(i/64.,ring[2]),3),Color("ecd9c5") if i%2==0 else Color.WHITE)
	veg.stitch(64,rings.size())
	crust(Bake.CAKE)

func sandwich():
	crust(Bake.BASE)
	# Ruffled leaves under tomato slices, then a corner of folded cheese.
	for j in 7:
		var t=j/6.
		for i in 77:
			var dir=direction(i/76.)
			var r=1.-t
			var d=dir*r
			var ripple=sin(TAU*13.*i/76.)+sin(TAU*26.*i/76.+r*6.)
			var leaf=Vector3(77*d.x,-9.+r*4.*ripple,d.y*(49.+r*ripple*4.)+12.*d.x*d.x)
			leaf.x=maxf(-64. if tasted else -82.,leaf.x)
			veg.point(leaf,quad(Vector2(.5,.5)+d*.48,0))
	veg.stitch(76,7)
	for j in 3:
		var center=Vector3((j-1)*41.,-3.+abs(j-1),6.+13.*abs(j-1))
		var rings=[[0.,-4.],[24.,-4.],[26.,-3.],[26.,3.4],[24.,4.],[0.,4.]]
		for ring in rings:
			for k in 25:
				var d=direction(k/24.)*ring[0]
				var tomato=center+radial(d,ring[1]+d.y*.04)
				tomato.x=maxf(-64. if tasted else -81.,tomato.x)
				veg.point(tomato,quad(Vector2(.5,.5)+d/56.,1))
		veg.stitch(24,6)
	for h in [[0.,-.5],[1.,-.5],[1.,3.7],[0.,3.7]]:
		for i in 37:
			var dir=direction(i/36.)
			var edge=dir/maxf(absf(dir.x),absf(dir.y))
			var t=h[0]
			var point=Vector3(edge.x*62.*t,h[1]-absf(edge.y)*t*2.8,edge.y*40.*t)
			point=Basis(Vector3.UP,.25)*point
			point.x=maxf(-64. if tasted else -78.,point.x)
			accent.point(point,Vector2.ZERO,Color("ebad3f"))
	accent.stitch(36,4)
	crust(Bake.PASTRY)

func basket():
	turn([[0,-28,WARM],[81,-28,WARM],[85,-26,Color("aa6c34")],[86,-23,WARM]])
	turn([[86,-23,1.],[85,-19,.85],[85,12,0.]],2)
	turn([[85,12,Color("9c5929")],[85.6,14,WARM],[84.5,15,WARM],[81,15,WARM],[80,14,Color("b4783f")],[80,-17,Color("b37639")]])
	turn([[85,-17,WARM],[86.4,-16,WARM],[86.4,-14,Color("b5783a")],[85,-13,Color("985529")]])
	for r in [80.,0.]:
		for k in 57:
			var dir=direction(k/56.)
			bamboo.point(radial(dir*r,-15.),Vector2(.5,.875)+dir*r*Vector2(.0057,.00146))
	bamboo.stitch(56,2)
	for i in 7:
		if i==0 and tasted:continue
		var angle=TAU*i/6.
		var pos=Vector3(sin(angle),0.,-cos(angle))*(53. if i!=6 else 0.)
		dumpling(pos,angle+.085*sin(i*23.))

func dumpling(center: Vector3,heading: float):
	# A row of folded crescent seams, not a row of fluted cylinders.
	var axis=Basis(Vector3.UP,-heading)
	for j in 37:
		var t=j/36.
		var x=-cos(t*PI)
		var radius=pow(maxf(0.,sin(t*PI)),.73)
		var pleat=TAU*t*8.
		for i in 25:
			var dir=direction(i/24.)
			var pinch=maxf(0.,-dir.x)
			var front=smoothstep(-.1,.6,dir.y)
			var fold=pow(.5+.5*cos(pleat+dir.y*1.72),.9)*front
			var high=pinch*pinch
			var yy=-1.+radius*(-dir.x*15.5+4.*high+1.8*fold)+x*x*3.
			var zz=radius*(18.4*dir.y*(1.-.64*high)+3.6*pinch*fold)+9.*x*x-3.
			var at=Vector3(24.*x,maxf(-15.,yy),zz)
			var ink=Color.WHITE.darkened(.092*(1.-fold)*pinch+.12*maxf(dir.x,0.))
			veg.point(axis*at+center,quad(Vector2(.5+.47*x,.5+.42*dir.y),2),ink)
	veg.stitch(24,37)
	# Flattened, scalloped sealing lip sits above the filled crescent.
	for i in 45:
		var t=i/44.
		var x=t*2.-1.
		var r=pow(maxf(0.,1.-x*x),.4)
		var wave=sin(7.5*TAU*t)
		for k in 9:
			var dir=direction(k/8.)
			var edge=Vector3(x*23.9,1.9+17.*r+wave*r-dir.x*5.*r,9.*x*x-3.+r*(1.6*dir.y+2.8*wave))
			veg.point(axis*edge+center,quad(Vector2(t,.62+dir.y*.25),2))
	veg.stitch(8,45)
