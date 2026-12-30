extends Control
const Signs=preload("res://scripts/campaign/wayfinding.gd")
const FacilityDrawing=preload("res://scripts/campaign/safe07_facility_drawing.gd")
var chapter
const PLACES=[["bed","住所 · 3F"],["parcel_desk","快递站"],["door_302","302 · 3F"],["shop","便利店"],["records","保安厅 · 1F"],["transport","公交站"],["power_home","大堂配电箱"],["journal","住所居民资料"],["laundry","洗衣店",Vector3(-52,-6.4,18)],["diner","松安餐厅",Vector3(-46,-6.4,40)],["gas","加油站",Vector3(57,-6.4,18)],["trailers","移动住宅区",Vector3(4,-6.4,-42)],["pet_keeper","宠物寄养点"]]
func _process(_delta): queue_redraw()
func _draw():
	if not is_instance_valid(chapter): return
	var g=chapter.game
	var font=g.hud.theme.default_font
	draw_rect(Rect2(Vector2.ZERO,size),Color("212023"))
	if not chapter.active:
		if g.subway.active():
			Signs.stamp(self,Vector2(27,26),"metro",24,Color("f5b285"))
			draw_string(font,Vector2(48,32),"末班车站 · 在任务页选择核验目标",HORIZONTAL_ALIGNMENT_LEFT,-1,15)
			return
		if not FacilityDrawing.known(g,g.local_player):
			draw_string(font,Vector2(19,32),"定位中断  /  上次读数已保留",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("f7c494"))
			return
		var current=FacilityDrawing.L.number(g.local_player.position)
		var plate=FacilityDrawing.survey(g.world,current)
		var bounds=plate.extent
		var factor=minf((size.x-42.)/bounds.size.x,(size.y-66.)/bounds.size.y)
		if factor<=0.: return
		var origin=size*.5+Vector2(0.,12.)-bounds.get_center()*factor
		var pose=Transform2D(0.,Vector2.ONE*factor,0.,origin)
		for zone in plate.rooms:
			draw_colored_polygon(pose*zone.poly,Color("494d58") if zone.hall else Color("3c3d45"))
		plate.walls(self,origin,factor,Color("c7cfdd"),1.47)
		draw_string(font,Vector2(18.,25.),FacilityDrawing.L.name_of(current),HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("f3d7b8"))
		for leg in FacilityDrawing.trace(g.guidance):
			if leg.deck==current and leg.points.size()>1:
				draw_polyline(pose*leg.points,Color("ffbe76"),2.3,true)
		for job in g.guidance.catalogue():
			if FacilityDrawing.L.private_floor(job.pos) or FacilityDrawing.L.number(job.pos)!=current: continue
			var goal=origin+Vector2(job.pos.x,job.pos.z)*factor
			var active=job.key==g.guidance.selected
			draw_circle(goal,11 if active else 8,Color("212023"),true,-1,true)
			Signs.stamp(self,goal,Signs.symbol(job.key),18 if active else 13,Color("f5b285") if active else Color("e5ddc9"))
		var me=origin+Vector2(g.local_player.position.x,g.local_player.position.z)*factor
		draw_circle(me,6,Color("172941")); draw_circle(me,4,Color("a7c6e7"))
		return
	if not is_instance_valid(chapter.map): return
	if chapter.map_kind!="home":
		draw_string(font,Vector2(16,32),"街区地图离线 · 按任务提示完成现场核验",HORIZONTAL_ALIGNMENT_LEFT,-1,15); return
	var minimum=Vector2(-72,-56); var maximum=Vector2(88,94)
	var factor=minf((size.x-40)/160.0,(size.y-36)/150.0)
	var origin=size*.5-(minimum+maximum)*.5*factor
	draw_rect(Rect2(origin+Vector2(-72,24)*factor,Vector2(160,8)*factor),Color("39383b"))
	draw_rect(Rect2(origin+Vector2(26,-56)*factor,Vector2(8,150)*factor),Color("39383b"))
	draw_line(origin+Vector2(-72,28)*factor,origin+Vector2(88,28)*factor,Color("908d8a"),1)
	for box in [Rect2(-32,-28,16,24),Rect2(-8,-8,16,24),Rect2(3,38,14,8),Rect2(-39,0,22,18),Rect2(-59,7,17,11),Rect2(-62,40,31,29),Rect2(39,-35,36,53),Rect2(-7,-50,7,15),Rect2(8,-50,7,15)]: draw_rect(Rect2(origin+box.position*factor,box.size*factor),Color("464548"))
	var placed=[]
	for i in PLACES.size():
		var key=PLACES[i][0]
		if not chapter.targets.has(key) and PLACES[i].size()<3: continue
		var at=PLACES[i][2] if PLACES[i].size()>2 else chapter.targets[key].global_position-chapter.ORIGIN
		var point=origin+Vector2(at.x,at.z)*factor
		var pin=point+Vector2(-14 if key=="bed" else 14 if key=="door_302" else 0,0)
		if key=="journal": pin+=Vector2(-16,-26)
		while placed.any(func(other): return other.distance_to(pin)<23): pin+=Vector2(0,-24)
		placed.append(pin)
		draw_line(point,pin,Color("85827f"),1)
		draw_circle(pin,10,Color("f5b285") if key==chapter.handbook.destination() else Color("d4bda7"))
		Signs.stamp(self,pin,Signs.symbol(key),16,Color("212023"))
		draw_string(font,pin+Vector2(14,5),str(PLACES[i][1]),HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("e5ddc9"))
	var selected=chapter.handbook.destination()
	for kind in chapter.public.get("companions",{}):
		var pet=chapter.public.companions[kind]; var at=Vector2(pet.position[0],pet.position[2]); var pin=origin+at*factor
		Signs.stamp(self,pin,"dog",17,Color("c4a9d5")); draw_string(font,pin+Vector2(11,5),"犬",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("c4a9d5"))
	if chapter.targets.has(selected):
		var at=chapter.targets[selected].global_position-chapter.ORIGIN
		var goal=origin+Vector2(at.x,at.z)*factor
		draw_arc(goal,13,0,TAU,32,Color("f5b285"),2,true)
		if not placed.any(func(other):return other.distance_to(goal)<20):
			Signs.stamp(self,goal,Signs.symbol(selected),18,Color("f5b285"))
	var player=g.local_player.position-chapter.ORIGIN
	var marker=origin+Vector2(player.x,player.z)*factor
	draw_circle(marker,4,Color("a7c6e7")); draw_arc(marker,7,0,TAU,16,Color("a7c6e7"),1)
