extends "res://scripts/campaign/sheared_glass.gd"
## Local +Z runs across the glass; -X points into the living room.
## The cracked edge travels with the sliding leaf, the spray stays indoors.
const SNAP=.14
var rim: Node3D
var web: Node3D
var spray: Sill
var impact: Vector3

func fit(root: Node3D,leaf: Node3D,box: AABB,ground: float):
	var origin=box.get_center()
	var half=box.size*.5
	var centre=Vector3(0.,-half.y*.31,half.x*.63)
	var pose_at=Transform3D(Basis(Vector3.UP,PI/2),origin)
	spray=Sill.new(); spray.name="GlassSpray"
	root.add_child(spray); spray.transform=pose_at
	spray.add_child(spray.loose)
	impact=spray.to_global(centre)
	var returns=Node3D.new(); leaf.add_child(returns)
	returns.global_transform=spray.global_transform
	var cracks=preload("res://scripts/campaign/sheared_glass.gd").new()
	random.seed=3106
	var border=[]
	var teeth=[]
	var corners=[Vector3(0,-half.y,-half.x),Vector3(0,-half.y,half.x),Vector3(0,half.y,half.x),Vector3(0,half.y,-half.x)]
	for k in 4:
		var count_on_edge=14 if k%2 else 11
		for i in count_on_edge:
			var t=0. if not i else (i+random.randf_range(-.4,.4))/count_on_edge
			var edge_at=corners[k].lerp(corners[(k+1)%4],t)
			var torn=centre.lerp(edge_at,random.randf_range(.71,.985) if i%4 else random.randf_range(.49,.77))
			torn.x=random.randf_range(-.009,.009)
			border.append(edge_at); teeth.append(torn)
			var prev=centre
			for step in 4:
				var bend=centre.lerp(torn,(step+1)*.25)
				if step!=3: bend+=Vector3(0,random.randf_range(-.039,.039),random.randf_range(-.034,.034))
				cracks.score(prev,bend,.0036-.00065*step)
				if step==1 and i%2:
					cracks.score(bend,bend+Vector3(0,.043,.071),.0012)
				prev=bend
	for i in border.size():
		var j=(i+1)%border.size()
		var tint=Color(.47,.68,.7,random.randf_range(.12,.27))
		facet(border[i],teeth[i],teeth[j],tint,SHEET)
		facet(border[i],teeth[j],border[j],tint,SHEET)
		edge(teeth[i],teeth[j],Vector3.RIGHT)
		score(teeth[i],border[i],.0017)
	web=cracks.mount(returns,"StressStar",1,18.)
	rim=mount(returns,"TornEdge",1,24.)
	web.position.x=-half.z-.003
	for k in 17:
		var chip=preload("res://scripts/campaign/sheared_glass.gd").new()
		chip.random=random
		chip.debris(random.randf_range(.046,.123),k)
		var pack=chip.mount(spray.loose,"Spall"+str(k),1,15.)
		pack.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var start=centre.lerp(teeth[k*7%teeth.size()],random.randf_range(.08,.83))
		var end=Vector3(-random.randf_range(.22,1.57),ground+.004-origin.y,start.z+random.randf_range(-.35,.35))
		var spin=Vector3(random.randf_range(-2.,3.),random.randf_range(-4.,4.),random.randf_range(-5.,4.))
		spray.fall.append({"pack":pack,"from":start,"to":end,"spin":spin,"delay":random.randf_range(0.,.07),"time":sqrt(maxf(.01,start.y-end.y)/4.9)/.81})
	spray.settle()
	present(false,false,false,0.)

func present(broken: bool,fixed: bool,fresh: bool,age: float):
	web.visible=broken and not fixed and age<SNAP
	rim.visible=broken and not fixed and age>=SNAP
	spray.update(broken and not fixed,false,fresh,maxf(0.,age-SNAP))
	spray.loose.visible=rim.visible
