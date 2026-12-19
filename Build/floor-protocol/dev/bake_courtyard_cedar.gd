extends SceneTree
## 07 courtyard. Bake in metres, then restore the local coordinate system
## of the surveyed evergreen. Every tile keeps its original instance buffer.
const SOURCE="res://assets/courtyard/forest/Tree_Type2__1.obj"
const HEIGHT=6.4
const NORTH=Vector3.FORWARD
var dice=RandomNumberGenerator.new()
var points=PackedVector3Array()
var normals=PackedVector3Array()
var tones=PackedColorArray()
var tex=PackedVector2Array()
var detail=PackedInt32Array()
var street=PackedInt32Array()
var far=PackedInt32Array()
var horizon=PackedInt32Array()
var branches=0
var shoots=0

func _initialize(): grow.call_deferred()

func grow():
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if folder.is_empty(): quit(2); return
	var base=load(SOURCE).get_aabb()
	var factor=base.size.y/HEIGHT
	var foot=base.get_center()
	foot.y=base.position.y
	dice.seed=4107053
	trunk()
	for whorl in 14:
		var level=float(whorl)/14.
		var y=lerpf(1.978,6.25,level)+dice.randf_range(-.084,.084)
		var spread=int(lerpf(8.,4.1,level))
		var turn=2.39996*whorl+dice.randf_range(-.52,.68)
		for j in spread:
			var angle=turn+TAU*j/spread+dice.randf_range(-.22,.22)
			var radial=NORTH.rotated(Vector3.UP,angle)
			var reach=(1.18-.91*level-.09*level*level)*dice.randf_range(.72,1.045)
			if j==0 and whorl in [1,3,6,9]: reach*=.46
			bough(y+dice.randf_range(-.11,.096),level,radial,reach)
	for i in 9:
		var radial=NORTH.rotated(Vector3.UP,i*2.4)
		var y=6.13+i*.021
		spray(spine(y),spine(HEIGHT-.035)+radial*(.142-i*.014),radial.cross(Vector3.UP),.86,.85,.28)
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	var bounds=AABB(foot,Vector3.ZERO)
	for i in points.size():
		# Leave five centimetres for a moving tip inside this fixed tile.
		points[i]=foot+points[i]*Vector3(.89,1.,.89)*factor
		bounds=bounds.expand(points[i])
	# Clip no branches at runtime. Any radical change to the crown must be
	# reconciled with the clearance survey here, not on the player's machine.
	if not base.grow(.015).encloses(bounds):
		push_error("Check the render envelope: "+str(bounds)+" in "+str(base)); quit(1); return
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=tones
	arrays[Mesh.ARRAY_TEX_UV]=tex
	arrays[Mesh.ARRAY_INDEX]=detail
	var tree=ArrayMesh.new()
	tree.resource_name="槐荫里 · 泥土里的雪松"
	var lods={.012*factor:street,.032*factor:far,.095*factor:horizon}
	tree.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],lods)
	# MultiMesh derives local bounds from the original pivot, not the wind.
	tree.custom_aabb=base
	tree.set_meta("scale",factor)
	tree.set_meta("foot",foot)
	tree.set_meta("shoots",shoots)
	var file=folder.path_join("huaiyin-v6-courtyard-cedar.res")
	var result=ResourceSaver.save(tree,file,ResourceSaver.FLAG_COMPRESS)
	print("CEDAR wood=",branches," sprays=",shoots," vertices=",points.size()," triangles=",[detail.size()/3,street.size()/3,far.size()/3,horizon.size()/3]," bounds=",bounds," fit=",base," saved=",result)
	quit(0 if result==OK and tree.get("_surfaces")[0].lods.size()==6 else 1)

func v(at: Vector3,n: Vector3,ink: Color,uv=Vector2.ZERO):
	points.append(at)
	normals.append(n.normalized())
	tones.append(ink)
	tex.append(uv)

func all_tiers(tris):
	detail.append_array(tris)
	street.append_array(tris)
	far.append_array(tris)
	horizon.append_array(tris)

func spine(y: float) -> Vector3:
	var ratio=y/HEIGHT
	return Vector3(.05*sin(1.4*y)*ratio,y,.085*sin(y*.8)*ratio)

func trunk():
	var count=18
	var start=points.size()
	for h in [0.,.067,.22,.37,.8,1.485,2.,2.79,3.5,4.32,5.,5.65,6.13,HEIGHT]:
		var k=points.size()
		var radius=.16*pow(1.-h/HEIGHT,.67)+.005
		for j in count:
			var angle=TAU*j/count
			var r=radius*(1.+.044*sin(angle*7.3)+(.32+.27*cos(angle*5.))*pow(maxf(0.,1.-h/.33),2.))
			var n=NORTH.rotated(Vector3.UP,angle)
			v(spine(h)+n*r,n+Vector3.UP*.085,Color(.6,.12,0.,0.))
			if start==k: continue
			var x=k+j
			var z=k+(j+1)%count
			all_tiers(PackedInt32Array([x-count,x,z,z,z-count,x-count]))
	branches+=1

func shaft(from: Vector3,to: Vector3,width: float,end: float,weight: float,tip: float):
	var axis=(to-from).normalized()
	var cross_axis=axis.cross(Vector3.UP).normalized()
	var k=points.size()
	for j in 4:
		var side=cross_axis.rotated(axis,TAU*j/4.)
		v(from+side*width,side,Color(.48,.06,weight,0.))
		v(to+side*end,side,Color(.65,.05,tip,0.))
	for j in 4:
		var x=k+j*2
		var z=k+((j+1)%4)*2
		all_tiers(PackedInt32Array([x,x+1,z,z,x+1,z+1]))

func bough(y: float,level: float,radial: Vector3,reach: float):
	var base=spine(y)
	var across=radial.cross(Vector3.UP)
	var elbow=base+radial*.44*reach+Vector3.UP*(.005+.205*level+dice.randf_range(-.14,.1))
	var rise=dice.randf_range(-.285,.112)+.264*level+.068*sin(y*8.2)
	var tip=base+radial*reach+Vector3.UP*rise+across*dice.randf_range(-.091,.16)
	var size=.008+.034*reach
	shaft(base,elbow,size,.57*size,0.,.135)
	shaft(elbow,tip,.59*size,.004,.135,.68)
	branches+=1
	var hands=dice.randi_range(5,7)
	var season=dice.randf()
	for j in hands:
		for signum in [-1.,1.]:
			var t=.12+.76*(float(j)+.34+signum*.2)/hands
			var joint=base.lerp(elbow,t/.44) if t<.44 else elbow.lerp(tip,(t-.44)/.56)
			var fork=signum*across*dice.randf_range(.64,1.15)+radial*(.57+.46*t)
			fork.y=dice.randf_range(-.59,.31)+level*.49-.09*cos(y*3.6)
			var length=clampf((.319+.21*reach-.226*t)*dice.randf_range(.78,1.16),.142,.497)
			var end=joint+length*fork.normalized()
			var light=clampf(.17+level*.19+t*.59+dice.randf_range(-.16,.13),.13,.98)
			var wing=fork.cross(Vector3.UP).normalized().rotated(fork.normalized(),dice.randf_range(-.71,.75))
			spray(joint,end,wing,light,t*.65,season)
	spray(tip.lerp(elbow,.3),tip+radial*.118+Vector3.UP*.12,across,.96,.56,season)

func spray(origin: Vector3,target: Vector3,wing: Vector3,light: float,flex: float,season: float):
	var core=Vector3(origin.x,0.,origin.z).normalized()
	target.y=minf(target.y,HEIGHT-.06)
	var axis=target-origin
	var lift=axis.cross(wing).normalized()
	if lift.y<0: lift=-lift
	var exposure=(Vector3.UP*.87+core*.63+lift*.28).normalized()
	var bow=dice.randf_range(-.10,.021)
	var length=axis.length()
	var reach=clampf(length*.465,.073,.205)
	var color=Color(light,season,flex,1.)
	var tip=color
	tip.r=minf(light+.14,1.)
	tip.b=minf(flex+.33,1.)
	var k=points.size()
	v(origin,exposure,color,Vector2(0.,0.))
	var mid=origin.lerp(target,.51)+Vector3.UP*bow
	for side in [-1.,1.]:
		v(mid+side*wing*.253*reach,exposure+side*wing*.28,color,Vector2(side,.51))
	v(target,exposure,tip,Vector2(0.,1.))
	var stem=PackedInt32Array([k,k+1,k+2,k+1,k+3,k+2])
	all_tiers(stem)
	for step in 5:
		for side in [-1.,1.]:
			var t=.075+step*.157+side*.034
			var start=origin.lerp(mid,t/.51) if t<.51 else mid.lerp(target,(t-.51)/.49)
			var gap=reach*(.61+.34*sin(3.7*t))*dice.randf_range(.81,1.16)
			var end=start+(wing*side+axis.normalized()*(.62+.6*t))*gap+lift*dice.randf_range(-.075,.093)
			end.y=minf(end.y,HEIGHT-.018)
			var basis=(end-start).cross(lift).normalized()
			var n=(exposure+side*wing*.52+lift*dice.randf_range(-.096,.39)).normalized()
			var index=points.size()
			var at=start.lerp(end,.47)
			var scaled=clampf(gap*.142,.008,.026)
			var a=color.lerp(tip,t)
			var b=tip
			b.r=clampf(light+dice.randf_range(-.08,.29),.08,1.)
			v(start,n,a,Vector2(0.,0.))
			v(at-basis*scaled,n-.28*basis,a,Vector2(-1.,.45))
			v(at+basis*scaled,n+.28*basis,a,Vector2(1.,.45))
			v(end,n,b,Vector2(0.,1.))
			var fan=PackedInt32Array([index,index+1,index+2,index+1,index+3,index+2])
			detail.append_array(fan)
			if step!=0: street.append_array(fan)
			if step in [1,3]:
				far.append_array(fan)
				if step==1: horizon.append_array(fan)
			# Two upturned scales break the outer edge of each spray.
			if step in [0,2,4]:
				v(end+side*basis*scaled*2.09+lift*.037-axis*.12,n+lift*.14,b,Vector2(.82*side,.96))
				detail.append_array(PackedInt32Array([index+1,index+4,index+2]))
	shoots+=1
