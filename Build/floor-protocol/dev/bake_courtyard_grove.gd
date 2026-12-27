extends "res://dev/bake_courtyard_cedar.gd"
## Replant the three old crossed cards in their own survey coordinates.
## A branch ends in fans of individual leaves. Distant draws exchange
## the fan, not the entire tree, for a folded silhouette at that point.
const GARDEN="res://scenes/neighborhood/courtyard_garden.scn"
const NAMES=["plane","locust","poplar"]
const CAPTIONS=["法桐","洋槐","青杨"]
const H=[5.4,3.8,6.2]
const R=[2.52,2.38,1.56]
const UP=Vector3.UP
var variety=0
var h=0.
var r=0.
var blossoms=0
var fan_count=0
var centre=Vector3.ZERO

func grow():
	var folder=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if folder.is_empty(): quit(2); return
	var scene=load(GARDEN).instantiate()
	var root_node=scene.get_node("GardenLandscape/PlantBatches")
	var okay=true
	for i in NAMES.size():
		var survey=root_node.find_child("Canopy%d_*"%i,false,false).multimesh.mesh
		variety=i
		if not make_tree(survey.get_aabb(),folder): okay=false
	scene.free()
	quit(0 if okay else 1)

func make_tree(survey: AABB,folder: String) -> bool:
	points.clear(); normals.clear(); tones.clear(); tex.clear()
	detail.clear(); street.clear(); far.clear(); horizon.clear()
	branches=0; blossoms=0; fan_count=0
	dice.seed=8887134+variety*537
	h=H[variety]; r=R[variety]
	centre=Vector3.UP*(h*.63)
	old_wood()
	var n=17 if variety==2 else 13
	for i in n:
		var f=float(i)/float(n-1)
		var angle=2.399963*i+dice.randf_range(-.31,.31)
		var aim=NORTH.rotated(UP,angle)
		var spread=sqrt(maxf(.005,1.-pow(f*.97,2.)))
		var rise=lerpf(.52,.935,f)
		if variety==2:
			spread=pow(maxf(.05,1.-f),.42)
			rise=lerpf(.41,.926,f)
		var d=r*spread*dice.randf_range(.62,.936)
		var from_y=(.28+f*.49)*h
		if variety==1: from_y=(.245+f*.48)*h
		var target=aim*d+UP*(rise*h+dice.randf_range(-.156,.12))
		fork(trunk_at(from_y),target,aim,1.-f,i)
	var fit=AABB(Vector3.ZERO,Vector3.ZERO)
	for pt in points: fit=fit.expand(pt)
	# Tree_03_006 alone was authored Z-up. Its group matrices carry
	# the rotation as well as a wider vertical than lateral scale.
	var axes=Basis(Vector3.RIGHT,Vector3.BACK,Vector3.DOWN) if variety==0 else Basis.IDENTITY
	var sizes=(axes.inverse()*survey.size).abs()
	var factor=sizes.y/h
	var foot=survey.get_center()-axes.y*sizes.y*.5
	var spread=Vector3(
		minf(1.,.476*sizes.x/(factor*maxf(-fit.position.x,fit.end.x))),
		.984*h/fit.end.y,
		minf(1.,.476*sizes.z/(factor*maxf(-fit.position.z,fit.end.z))))
	var bounds=AABB(foot,Vector3.ZERO)
	for i in points.size():
		points[i]=foot+axes*(points[i]*spread)*factor
		normals[i]=axes*(normals[i]/spread).normalized()
		bounds=bounds.expand(points[i])
	if not survey.grow(.00001).encloses(bounds):
		push_error("Outside planting: "+str(bounds)+" in "+str(survey)); return false
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=points
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_COLOR]=tones
	data[Mesh.ARRAY_TEX_UV]=tex
	data[Mesh.ARRAY_INDEX]=detail
	var tree=ArrayMesh.new()
	tree.resource_name="槐荫里 · "+CAPTIONS[variety]
	# The renderer selects a MultiMesh LOD for the whole tile. Tile
	# scale is 1, even where one authored transform scales by 160.
	tree.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{.008:street,.023:far,.063:horizon})
	tree.custom_aabb=survey
	tree.set_meta("foot",foot)
	tree.set_meta("scale",factor)
	tree.set_meta("cultivar",variety+1)
	tree.set_meta("blossoms",blossoms)
	tree.set_meta("fans",fan_count)
	var save=ResourceSaver.save(tree,folder.path_join("huaiyin-v6-courtyard-"+NAMES[variety]+".res"),ResourceSaver.FLAG_COMPRESS)
	print("TREE ",NAMES[variety]," size=",bounds.size/factor," fit=",spread," fans=",fan_count," blooms=",blossoms," vertices=",points.size()," triangles=",[detail.size()/3,street.size()/3,far.size()/3,horizon.size()/3]," saved=",save)
	return save==OK and tree.get("_surfaces")[0].lods.size()==6

func trunk_at(y: float) -> Vector3:
	var t=clampf(y/h,0.,1.)
	var curve=Vector3(sin(t*7.)*.098,t*h,(cos(t*9.)-1.)*.065)
	if variety==1: curve.x+=t*.16
	if variety==2: curve.z*=.51
	return curve

func old_wood():
	var ring=12
	var size=[.386,.296,.235][variety]
	var ripple=[]
	for i in ring: ripple.append(dice.randf_range(-.12,.118))
	var height=[0.,.073,.164,.33,.63,.83,.248*h,.33*h,.43*h,.52*h,.63*h,.72*h,.83*h,.91*h]
	for i in height.size():
		var y=height[i]; var t=y/h
		var radius=size*(.99-pow(t,1.31))+.003
		var flare=1.-smoothstep(0.,.43,y)
		for j in ring:
			var radial=NORTH.rotated(UP,TAU*j/ring+t*.84)
			var knee=.11 if j%2==0 else .43
			var at=trunk_at(y)+radial*radius*(1.+ripple[j]+knee*flare)
			v(at,radial+UP*(flare*knee+.024),Color(.51,.11,t*t*.15,0.))
		if i==0: continue
		for j in ring:
			var a=ring*(i-1)+j; var b=ring*(i-1)+(j+1)%ring
			all_tiers(PackedInt32Array([a,a+ring,b,b,a+ring,b+ring]))
	for i in 6:
		var radial=NORTH.rotated(UP,i*1.047+dice.randf_range(-.31,.31))
		shaft(trunk_at(.26)+radial*size*.45,radial*size*dice.randf_range(1.52,2.1)+UP*.024,.082,.018,0.,0.)

func fork(start: Vector3,end: Vector3,radial: Vector3,low: float,index: int):
	var wing=radial.cross(UP)
	var width=(.035+low*.037)*[1.67,1.44,1.27][variety]
	var side=dice.randf_range(-.17,.17)
	var elbow=start.lerp(end,.39)+wing*side+UP*dice.randf_range(.044,.27)
	var joint=start.lerp(end,.74)-wing*side*.8+UP*dice.randf_range(-.065,.137)
	shaft(start,elbow,width,width*.66,.076,.121)
	shaft(elbow,joint,width*.67,width*.41,.121,.176)
	shaft(joint,end,width*.43,.012,.176,.29)
	var lift=.52 if variety==2 else .26
	for i in 6:
		var u=float(i)/5.
		var part=elbow.lerp(joint,u*1.58) if u<.63 else joint.lerp(end,(u-.63)*2.7)
		var sign_side=-1. if (i+index)%2 else 1.
		var reach=dice.randf_range(.286,.56)*(1.32 if variety==0 else 1.)
		var facing=(wing*sign_side+radial*dice.randf_range(-.27,.78)).normalized()
		var tip=part+reach*(facing+UP*(lift+dice.randf_range(-.42,.44)))
		if variety==2: tip+=UP*.225
		var stem=part.lerp(tip,.44)+radial*.055+UP*.083
		small_wood(part,stem,.021,.012,.196,.26)
		small_wood(stem,tip,.012,.005,.26,.39)
		for j in 3:
			var turn=dice.randf_range(-.195,.195)+1.16*(j-1)
			var bearing=facing.rotated(UP,turn)
			var origin=tip.lerp(stem,.36 if j!=1 else .09)
			var bud=origin+(bearing+UP*dice.randf_range(-.68,.71))*dice.randf_range(.235,.413)
			if variety==2: bud+=UP*.132
			small_wood(origin,bud,.008,.003,.38,.55)
			cluster(bud,bearing)
			if variety==1 and j==2 and dice.randf()<.67 and low>.12: flowers(bud)
	for i in 4: cluster(end,radial.rotated(UP,i*1.57))

func small_wood(start: Vector3,end: Vector3,a: float,b: float,stiff: float,flex: float):
	var axis=(end-start).normalized()
	var normal=axis.cross(UP).normalized()
	var base=points.size()
	for i in 3:
		var outward=normal.rotated(axis,TAU*i/3.)
		v(start+outward*a,outward,Color(.58,.04,stiff,0))
		v(end+outward*b,outward,Color(.62,.03,flex,0))
	for i in 3:
		var j=base+i*2; var k=base+((i+1)%3)*2
		var indices=PackedInt32Array([j,j+1,k,k,j+1,k+1])
		detail.append_array(indices)
		street.append_array(indices)
		if a>.01: far.append_array(indices)
		elif i==0: far.append_array(indices)
		if i==0: horizon.append_array(indices)

# Terminal fans. Roseate tips are hand-scattered in bunches. A normal
# points out through the crown as well as away from each folded blade.
func cluster(start: Vector3,bearing: Vector3):
	fan_count+=1
	var ambient=clampf(.24+.41*start.y/h+.21*Vector2(start.x,start.z).length()/r+dice.randf_range(-.123,.136),.18,.941)
	var amber=dice.randf()
	var surface=(start-centre).normalized()
	var cant=dice.randf_range(-.4,.21)
	for face in 3:
		var dir=bearing.rotated(UP,(face-1)*1.9+dice.randf_range(-.28,.28))
		var upness=cant+.32*(face-1)+dice.randf_range(-.374,.42)
		var axis=(dir+UP*upness).normalized()
		var side=dir.cross(UP)
		var length=dice.randf_range(.276,.462)
		var from=start-axis*.024
		var vein=from+axis*length
		rib(from,from.lerp(vein,.71),.0032,.51,.67)
		var lit=clampf(ambient+.065*(face-1),.14,.96)
		for i in 9:
			var side_sign=1. if i%2 else -1.
			var t=i*.088
			var limb=from.lerp(vein,t)
			var outline=axis*(.45+t*.72)+side*side_sign*(1.-.54*t)
			var along=(outline+UP*dice.randf_range(-.59,.53)).normalized()
			if i==8: along=axis-UP*.17
			var size=length*dice.randf_range(.392,.598)
			var wide=size*dice.randf_range(.24,.436)
			if variety==1:
				size*=.81
				wide*=.72
			var bar=along.cross(UP).normalized().rotated(along.normalized(),dice.randf_range(-.88,.89))
			var n=(bar.cross(along)+surface*.81+UP*.18).normalized()
			var mid=limb+along*size*.531
			var edge_a=mid-bar*wide
			var edge_b=mid+bar*wide
			var tip=limb+along*size-UP*size*.31
			var heat=clampf(lit+t*.119+dice.randf_range(-.083,.082),.02,1.)
			var base=points.size()
			var mark=Color(heat,amber,.67+t*.17,1.)
			if variety==1:
				leaflet(limb,along,bar,n,size,wide,t,mark)
				continue
			v(limb,n,Color(heat*.83,amber,.51+t*.22,1.))
			v(edge_a,n-bar*.23,mark,Vector2(-1.,.46))
			v(mid+UP*.02,n,mark,Vector2(0.,.49))
			v(edge_b,n+bar*.23,mark,Vector2(1.,.52))
			v(tip,n-along*.21,Color(minf(1.,heat+.085),amber,.87+t*.17,1.),Vector2(0,1))
			detail.append_array(PackedInt32Array([base,base+1,base+2,base,base+2,base+3,base+1,base+4,base+2,base+2,base+4,base+3]))
			street.append_array(PackedInt32Array([base,base+1,base+3,base+1,base+4,base+3]))
		# Retain the bends, tips and undercuts at street-crossing scale.
		var low=points.size()
		var face_normal=surface+UP*.57
		var hue=Color(lit,amber,.74,1.)
		var p=from.lerp(vein,.48)
		v(from,face_normal,Color(lit*.81,amber,.56,1.))
		v(p-side*.156,face_normal-side*.37,hue,Vector2(-1,.45))
		v(p+UP*.07,face_normal,hue,Vector2(0,.49))
		v(p+side*.179,face_normal+side*.42,hue,Vector2(1,.57))
		v(vein+axis*.084-UP*.07,face_normal,Color(minf(1.,lit+.13),amber,.903,1.),Vector2(0,1))
		far.append_array(PackedInt32Array([low,low+1,low+2,low,low+2,low+3,low+1,low+4,low+2,low+2,low+4,low+3]))
		horizon.append_array(PackedInt32Array([low,low+1,low+3,low+1,low+4,low+3]))

# A folded, oval leaflet. Its two shoulders and rounded toe distinguish
# the locust from the longer plane and the saw-edged poplar.
func leaflet(origin: Vector3,along: Vector3,bar: Vector3,n: Vector3,size: float,w: float,t: float,mark: Color):
	var first=points.size()
	var toe=origin+along*size-UP*size*.217
	var ink=mark
	ink.r*=.84
	ink.b=.51+t*.22
	v(origin,n,ink)
	for u in [.18,.58,.85]:
		var at=origin.lerp(toe,u)+UP*size*.091*sin(u*PI)
		var thick=1.-2.9*(u-.51)*(u-.51)
		var dye=mark
		dye.b=lerpf(ink.b,.868+t*.15,u)
		for side in [-1,1]:
			v(at+bar*(w*side*thick),n+bar*(side*.35)-along*(u-.36)*.38,dye,Vector2(side*thick,u))
	ink=mark; ink.r=minf(1.,mark.r+.056); ink.b=.868+t*.15
	v(toe,n-along*.26,ink,Vector2(0,1))
	var i=first
	detail.append_array(PackedInt32Array([i,i+1,i+2,i+1,i+3,i+2,i+2,i+3,i+4,i+3,i+5,i+4,i+4,i+5,i+6,i+5,i+7,i+6]))
	street.append_array(PackedInt32Array([i,i+1,i+2,i+1,i+3,i+2,i+2,i+3,i+4,i+3,i+7,i+4]))

# A narrow woody core carries each set of leaflets and flower bells.
func rib(a: Vector3,b: Vector3,w: float,firm: float,flex: float):
	var axis=(b-a).normalized()
	var side=axis.cross(UP).normalized()
	var n=axis.cross(side).normalized()
	var i=points.size()
	for edge in [side,n]:
		v(a-edge*w,n,Color(.3,.02,firm,0))
		v(a+edge*w,n,Color(.3,.02,firm,0))
		v(b+edge*w*.49,n,Color(.46,.02,flex,0))
		v(b-edge*w*.49,n,Color(.46,.02,flex,0))
		var face=PackedInt32Array([i,i+1,i+2,i,i+2,i+3])
		detail.append_array(face)
		if edge==side: street.append_array(face)
		i+=4

func flowers(start: Vector3):
	var size=dice.randf_range(.177,.299)
	for i in 3:
		blossoms+=1
		var stem=start+Vector3(dice.randf_range(-.136,.136),-.095,dice.randf_range(-.109,.109))
		var fall=Vector3(dice.randf_range(-.071,.071),-size,dice.randf_range(-.037,.037))
		rib(start,stem,.003,.55,.52)
		rib(stem,stem+fall,.0026,.52,.79)
		var tone=dice.randf_range(.42,.88)
		for j in 12:
			var t=j/12.
			var at=stem+fall*t
			var outward=NORTH.rotated(UP,2.4*j+i*1.64)
			var side=outward.cross(UP)
			var hint=outward*(.048-.029*t)
			var c=Color(tone,.84,.52+t*.27,.67)
			var a=points.size()
			v(at,outward,c)
			v(at+hint+side*.021-UP*.016,outward+side*.53,c,Vector2(1,.43))
			v(at+hint-side*.021-UP*.016,outward-side*.53,c,Vector2(-1,.45))
			v(at+hint*.84-UP*.048,outward-UP*.34,c,Vector2(0,1))
			v(at+hint*.96+side*.015-UP*.039,outward+side*.6-UP*.33,c,Vector2(.65,.84))
			v(at+hint*.96-side*.015-UP*.039,outward-side*.6-UP*.33,c,Vector2(-.65,.84))
			v(at+hint*1.14-UP*.023,outward,c,Vector2(.1,.51))
			detail.append_array(PackedInt32Array([a,a+1,a+6,a,a+6,a+2,a+1,a+4,a+6,a+6,a+4,a+3,a+6,a+3,a+5,a+2,a+6,a+5]))
			if j%2==0:
				street.append_array(PackedInt32Array([a,a+1,a+2,a+1,a+3,a+2]))
		var a=points.size()
		var c=Color(tone,.84,.59,.67)
		v(stem,NORTH,c)
		v(stem+fall*.45+Vector3.LEFT*.043,NORTH,c,Vector2(1,.5))
		v(stem+fall*.45+Vector3.RIGHT*.043,NORTH,c,Vector2(-1,.5))
		v(stem+fall,NORTH,c,Vector2(0,1))
		far.append_array(PackedInt32Array([a,a+1,a+2,a+1,a+3,a+2]))
