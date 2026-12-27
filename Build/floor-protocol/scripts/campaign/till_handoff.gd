extends Area3D
## Six-Twelve. Only these two purchases come across the bare till. The parcel
## on the doorstep, steel drawer, and four-door case are their own sources.
const Space=preload("res://scripts/campaign/campaign_space.gd")
const DECK=Vector3(4.647,1.888,-77.268)
const TRAVEL=.412
const FIRST="D1-05/flashlight/flashlight"
const LAST="D1-05/paper_map/paper_map"
var presented_at=-1.
var destination=Vector3.ZERO
var article: Node3D

static func sync(w):
	if not is_instance_valid(w.root): return
	var f=w.c.public.five_day
	var key=""
	if f.event=="D1-05":
		var id="paper_map" if f.done.has("refuse") else "flashlight"
		var task=w.Rules.find_task(w.c.public,id)
		if not task.is_empty() and w.Rules.available(w.c.public,task):
			if id=="flashlight": key=FIRST
			elif f.get("world",{}).get("actors",{}).get("shop_customer",{}).get("phase","left") in ["departed","left"]: key=LAST
	var stock=w.physical_sources
	if not key.is_empty() and not is_instance_valid(stock.get(key)):
		var site=w.station_target("shop")
		if is_instance_valid(site):
			var fresh=new()
			fresh.install(w,key==LAST)
			stock[key]=fresh
	for i in stock:
		var slip=stock[i]
		if is_instance_valid(slip):
			slip.present(i==key,float(w.c.public.get("total_time",0)))

func install(w,paper: bool):
	name="StreetMapAtTill" if paper else "LampAtTill"
	monitoring=false; monitorable=false; collision_mask=0; collision_layer=0
	set_meta("campaign_target","shop")
	destination=Space.point(w.c,"B05",DECK)
	position=destination
	var sensor=CollisionShape3D.new()
	sensor.shape=BoxShape3D.new()
	sensor.shape.size=Vector3(.306,.06,.248) if paper else Vector3(.21,.09,.236)
	sensor.position.y=sensor.shape.size.y*.5
	add_child(sensor)
	var lib=preload("res://scripts/asset_library.gd").new()
	article=load("res://scripts/held_prop_factory.gd").create("paper_map" if paper else "flashlight",lib)
	add_child(article)
	if paper:
		# The printed face looks up. The customer stands on the +X side.
		article.basis=Basis(Vector3.UP,1.513)*Basis(Vector3.RIGHT,-PI/2.)
		article.position.y=.00086
	else:
		# The focus ring and tail grip have different diameters. Rest both
		# ridges on the formica rather than balancing on the centre pivot.
		article.basis=Basis(Vector3.UP,.43)*Basis(Vector3.RIGHT,.0381)
		article.position.y=.02897
	hide()
	w.root.add_child(self)

func present(wanted: bool,now: float):
	if not wanted:
		if visible:
			hide()
			collision_layer=0
		return
	if not visible:
		presented_at=now
		show()
		collision_layer=4
	if presented_at<0.: return
	var t=clampf((now-presented_at)/.46,0.,1.)
	position.x=destination.x-TRAVEL*(1.-smoothstep(0.,1.,t))
	if t>=1.: presented_at=-1.
