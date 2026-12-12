extends Control
## North-up, metre-scaled reception plan. Walls and markers are read from
## the loaded room, not a second copy of the navigable layout.
const INK=Color("dad7d4")
const AMBER=Color("f1c784")
const PLAYER_INK=Color("#adc8e3")
const FACE=preload("res://assets/fonts/NotoSansCJKsc-Regular.otf")
var chapter
var walls: Array[Rect2]=[]
var elapsed=0.0

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	for child in chapter.map.get_children():
		if not child is MeshInstance3D or not child.mesh is BoxMesh: continue
		var box: AABB=child.transform*child.get_aabb()
		if box.size.y<2.5 or minf(box.size.x,box.size.z)>.6: continue
		walls.append(Rect2(box.position.x,box.position.z,box.size.x,box.size.z))

func _process(delta: float):
	elapsed+=delta
	if elapsed>=.2: elapsed=0; queue_redraw()

func project(at: Vector3,scale_m: float) -> Vector2:
	return size*.5+Vector2(at.x,at.z)*scale_m

func _draw():
	if not is_instance_valid(chapter.map) or not is_instance_valid(chapter.game.local_player): return
	draw_rect(Rect2(Vector2.ZERO,size),Color("1a292a"))
	var s=minf((size.x-64)/22.0,(size.y-70)/16.0)
	if s<=0: return
	var top=project(Vector3(-11,0,-8),s)
	draw_rect(Rect2(top,Vector2(22,16)*s),Color("38373a"))
	for wall in walls:
		draw_rect(Rect2(size*.5+wall.position*s,(wall.size*s).max(Vector2(2,2))),Color("868380"))
	for bed in chapter.safe07.BED_POINTS:
		draw_rect(Rect2(project(bed,s)-Vector2(.57,.97)*s,Vector2(1.14,1.94)*s),Color("605d5a"))
	var desks=[["register","接待台"],["medical","医务台"],["meal","餐厅"]]
	if chapter.public.stage=="morning": desks.append_array([["morning_log","门禁"],["alarm","值守台"]])
	for station in desks:
		var target=chapter.targets.get(station[0])
		if not is_instance_valid(target): continue
		var at=project(chapter.map.to_local(target.global_position),s)
		draw_string(FACE,at+Vector2(-44,-15),station[1],HORIZONTAL_ALIGNMENT_CENTER,88,19,INK)
	for room in [[-7,"西寝室"],[7,"东寝室"]]:
		draw_string(FACE,project(Vector3(room[0],0,-3.15),s)+Vector2(-48,3),room[1],HORIZONTAL_ALIGNMENT_CENTER,96,17,INK)
	draw_string(FACE,Vector2(16,25),"N ↑",HORIZONTAL_ALIGNMENT_LEFT,-1,15,INK)
	var step=chapter.safe_guidance()
	if chapter.targets.has(step.key):
		var pos=project(chapter.map.to_local(chapter.targets[step.key].global_position),s)
		draw_circle(pos,10,AMBER,false,2,true)
		draw_circle(pos,3,AMBER,true,-1,true)
	var player=chapter.game.local_player
	var me=project(chapter.map.to_local(player.global_position),s)
	var forward=chapter.map.global_basis.inverse()*(-player.global_basis.z)
	var dir=Vector2(forward.x,forward.z).normalized()
	draw_circle(me,8,Color("242326"),true,-1,true)
	draw_colored_polygon(PackedVector2Array([me+dir*12,me-dir*5+dir.orthogonal()*5,me-dir*5-dir.orthogonal()*5]),PLAYER_INK)

func page(apps):
	var c=apps.c
	name="ReceptionFloorPlan"; chapter=c; custom_minimum_size.y=clampf(c.panel.size.y-175,350,640)
	var layout=apps.row(c.panel_body)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	layout.add_child(self)
	var key=VBoxContainer.new(); key.custom_minimum_size.x=250
	key.add_theme_constant_override("separation",14); layout.add_child(key)
	apps.text(key,"SAFE-07    /    01F",16,AMBER)
	apps.text(key,"接待层",27)
	key.add_child(HSeparator.new())
	apps.text(key,"当前目的地",15,apps.MUTED)
	# The destination can change while the map is open (e.g. a team-mate
	# checks the other morning record). Keep its caption and marker together.
	var caption=apps.text(key,"",20)
	var place=apps.text(key,"",16,apps.MUTED)
	var spacer=Control.new(); spacer.custom_minimum_size.y=16; key.add_child(spacer)
	apps.text(key,"▲  你的位置",17,PLAYER_INK); apps.text(key,"◎  目的地",17,AMBER)
	var refresh=func():
		var now=c.safe_guidance(); caption.text=now.place; place.text=now.text
	refresh.call(); draw.connect(refresh)
