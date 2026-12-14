extends Control
## North-up, metre-scaled reception plan. Walls and markers are read from
## the loaded room, not a second copy of the navigable layout.
const INK=Color("e0e9e0")
const PASS=preload("res://scripts/campaign/shelter_pass.gd")
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const GRID=Color("42615e57")
const FLOOR=Color("1d3636")
const MINT=Color("90c8b8")
var pass_view=PASS.new()
var snapshot=[]
const AMBER=Color("f1c784")
const PLAYER_INK=Color("#87eaff")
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
	if elapsed>=.2:
		elapsed=0
		update_pass()
		queue_redraw()

func update_pass():
	var c=chapter
	var row=c.safe07.live_row(c.game.multiplayer.get_unique_id())
	var state=[row,c.public.stage,c.public.get("evidence",{}).has("morning_list")]
	if state==snapshot: return
	snapshot=state.duplicate(true)
	pass_view.issue(c)

func project(at: Vector3,scale_m: float) -> Vector2:
	return size*.5+Vector2(at.x,at.z)*scale_m

func _draw():
	if not is_instance_valid(chapter.map) or not is_instance_valid(chapter.game.local_player): return
	var s=minf((size.x-64)/22.,(size.y-70)/16.)
	if s<=0.: return
	draw_rect(Rect2(Vector2.ZERO,size),Color("122426"))
	var top=project(Vector3(-11,0,-8),s)
	draw_rect(Rect2(top,Vector2(22,16)*s),FLOOR)
	for i in 23: draw_line(top+Vector2(i,0)*s,top+Vector2(i,16)*s,GRID)
	for i in 17: draw_line(top+Vector2(0,i)*s,top+Vector2(22,i)*s,GRID)
	for wall in walls:
		draw_rect(Rect2(size*.5+wall.position*s,(wall.size*s).max(Vector2(2,2))),Color("84a59a"))
	var step=chapter.safe_guidance()
	var selected=step.key
	for i in chapter.safe07.BED_POINTS.size():
		var bed=chapter.safe07.BED_POINTS[i]
		var at=project(bed,s)
		var mine=i==pass_view.bed
		var rect=Rect2(at-Vector2(.57,.91)*s,Vector2(1.14,1.82)*s)
		draw_rect(rect,AMBER if mine else Color("395956"))
		draw_rect(rect,AMBER if mine else Color("6c8d81"),false,1.3)
		draw_rect(Rect2(rect.position+Vector2(.1,.13)*s,Vector2(.94,.35)*s),FLOOR if mine else MINT)
		draw_string(PASS.DIGITS,at+Vector2(-20,s*.47),"%02d"%(i+1),HORIZONTAL_ALIGNMENT_CENTER,40,clampi(roundi(.62*s),12,22),FLOOR if mine else INK)
	for i in 2:
		var x=-7.4 if not i else 7.4
		var here=pass_view.bed>=0 and chapter.safe07.room_for(pass_view.bed)==chapter.safe07.DOORS[i]
		var at=project(Vector3(x,0,-2.92),s)
		Signs.stamp(self,at-Vector2(34,0),"bed",21,AMBER if here else INK)
		legend(at+Vector2(8,0),"西寝室" if not i else "东寝室",AMBER if here else INK)
	var desks=[["register","接待台"],["medical","医务台"],["meal","配餐台"]]
	for station in desks:
		var key=station[0]
		var target=chapter.targets.get(key)
		if not is_instance_valid(target): continue
		var at=project(chapter.map.to_local(target.global_position),s)
		var tint=AMBER if selected==key else MINT
		var icon=at+Vector2(0,-s*1.87)
		draw_circle(icon,25,Color("122426"),true,-1,true)
		PASS.stamp(self,icon,key,tint)
		legend(at+Vector2(0,-s*.72),station[1],tint)
	if chapter.public.stage=="morning":
		for station in [["morning_log","门禁"],["alarm","值守台"]]:
			var key=station[0]
			if not chapter.targets.has(key): continue
			var mark=project(chapter.map.to_local(chapter.targets[key].global_position),s)
			var tint=AMBER if key==selected else INK
			draw_circle(mark,13,Color("122426"),true,-1,true)
			Signs.stamp(self,mark,Signs.symbol(key),19,tint)
			legend(mark+Vector2(0,26 if key=="morning_log" else -26),station[1],tint)
	elif chapter.targets.has("safe_meal_table"):
		var mat=project(chapter.map.to_local(chapter.targets.safe_meal_table.global_position),s)
		draw_rect(Rect2(mat-Vector2(.51,.51)*s,Vector2.ONE*s),Color("41776a"))
		Signs.stamp(self,mat,"meal",19,INK)
		legend(mat+Vector2(1.42*s,0),"餐桌",AMBER if selected=="safe_meal_table" else INK)
	Signs.stamp(self,Vector2(22,20),"north",19,INK)
	draw_string(FACE,Vector2(38,26),"北",HORIZONTAL_ALIGNMENT_LEFT,-1,15,INK)
	if chapter.targets.has(selected):
		var pos=project(chapter.map.to_local(chapter.targets[selected].global_position),s)
		draw_circle(pos,19,Color(AMBER,.19),true,-1,true)
		draw_circle(pos,13,AMBER,false,3,true)
		if selected not in ["safe_meal_table","morning_log","alarm"] and selected not in chapter.safe07.BED_KEYS:
			draw_circle(pos,4,AMBER,true,-1,true)
	var player=chapter.game.local_player
	var me=project(chapter.map.to_local(player.global_position),s)
	var forward=chapter.map.global_basis.inverse()*(-player.global_basis.z)
	var dir=Vector2(forward.x,forward.z).normalized()
	draw_circle(me,11,Color("122426"),true,-1,true)
	draw_colored_polygon(PackedVector2Array([me+dir*16,me-dir*9+dir.orthogonal()*8,me-dir*5,me-dir*9-dir.orthogonal()*8]),PLAYER_INK)

func legend(at: Vector2,caption: String,tint: Color):
	draw_string(FACE,at+Vector2(-48,6),caption,HORIZONTAL_ALIGNMENT_CENTER,96,18,tint)

func page(apps):
	var c=apps.c
	name="ReceptionFloorPlan"; chapter=c; custom_minimum_size.y=clampf(c.panel.size.y-175,350,640)
	var layout=apps.row(c.panel_body)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	layout.add_child(self)
	var key=VBoxContainer.new(); key.custom_minimum_size.x=338
	key.add_theme_constant_override("separation",14); layout.add_child(key)
	key.add_child(pass_view)
	update_pass()
	key.add_child(HSeparator.new())
	# The destination can change while the map is open (e.g. a team-mate
	# checks the other morning record). Keep its caption and marker together.
	var destination=apps.row(key)
	var symbol=Signs.image(destination,"register",27,AMBER)
	var caption=apps.text(destination,"",24,AMBER)
	var place=apps.text(key,"",19,INK)
	var legend_row=apps.row(key)
	apps.text(legend_row,"▲  你的位置",17,PLAYER_INK)
	apps.text(legend_row,"◎  目的地",17,AMBER)
	var refresh=func():
		var now=c.safe_guidance(); caption.text=now.place; place.text=now.text
		symbol.texture=Signs.icon("bed" if now.key.is_empty() else Signs.symbol(now.key))
	refresh.call(); draw.connect(refresh)
