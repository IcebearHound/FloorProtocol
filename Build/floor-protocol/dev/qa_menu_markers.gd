extends "res://dev/qa_menu_object_labels.gd"
## Measure the actual pin, title, second line and connecting route for every prop.
func pose(id: String,pointer: Vector2,drawer: String="",sidebar: bool=false):
	await super.pose(id,pointer,drawer,sidebar)
	var entries=stage.object_labels.entries
	var occupied=[]
	var rows=[]
	var visible=0
	for k in entries:
		var b=entries[k]
		if not b.visible: continue
		visible+=1
		if sidebar:
			if k=="tape":
				check(not b.marker and stage.pointer_target(b.get_global_rect().get_center())==k,"the tape title opens the player")
				continue
			check(b.modulate.a==0. and b.mouse_filter==Control.MOUSE_FILTER_IGNORE,"quiet close view: "+k)
			continue
		var rect=b.get_global_rect()
		var projected=stage.camera.unproject_position(stage.object_labels.marker_world(stage,k))
		if b.marker:
			check(b.size.distance_to(Vector2.ONE*32)<.01 and absf(rect.size.x-rect.size.y)<.1,id+" / square touch area: "+k+" "+str(b.size)+" "+str(rect.size))
			check(rect.get_center().distance_to(projected)<16.5*game.hud.canvas.scale.y,id+" / anchored input: "+k)
		for previous in occupied: check(not rect.grow(2).intersects(previous),id+" / pins clear of other controls: "+k)
		occupied.append(rect)
		stage.select(k); stage._layout_objects()
		var pose2d=b.get_global_transform()
		var ticket=pose2d*b.slip.merge(b.detail)
		check(b.hot and b.detail.position.y>=b.slip.end.y and b.command!="",id+" / action below the heading: "+k)
		check(b.title_width<=b.slip.size.x+.1 and b.command_width<=b.detail.size.x+.1,id+" / name and action fit: "+k)
		check(root.get_visible_rect().encloses(ticket) and ticket.end.y<790.*game.hud.canvas.scale.y,id+" / ticket above footer: "+k)
		for other in entries.values():
			if other==b or not other.visible: continue
			check(not ticket.intersects(other.get_global_rect()),id+" / expanded "+k+" clear of "+other.key)
		var first=pose2d*b.anchor
		var last=pose2d*b.detail.get_center()
		var linked=stage.pointer_target(rect.get_center())==k and stage.pointer_target(pose2d*b.slip.get_center())==k
		for step in 12:
			linked=linked and stage.pointer_target(first.lerp(last,step/11.))==k
		check(linked,id+" / connector and verb are clickable: "+k)
		rows.append({"key":k,"pin":first,"label":ticket,"physical_target":stage.props.pick(first)})
		stage.select(""); stage._layout_objects()
	if not sidebar: check(visible==(2 if drawer!="" else 19),id+" / every active prop appears once")
	measurements.back().targets=rows
	if not sidebar and pointer==Vector2.ZERO: arrows(id)

# Traverse the graph the player actually gets, not hard-coded neighbours.
func arrows(label: String):
	var entries=stage.object_labels.entries
	var remaining=[]
	for k in entries:
		var button=entries[k]
		if button.visible and not button.disabled: remaining.append(k)
	var queue=["identity" if stage.drawer_inspecting else "door"]
	var visited=[]
	while not queue.is_empty():
		var k=queue.pop_front()
		if k in visited: continue
		visited.append(k)
		remaining.erase(k)
		var tag=entries[k]
		for action in ["ui_left","ui_right","ui_up","ui_down"]:
			tag.grab_focus()
			stage.select(k)
			var event=InputEventAction.new(); event.action=action; event.pressed=true
			stage.input(event)
			var target=stage.hover
			check(entries[target].has_focus() and not entries[target].disabled,label+" / real keyboard focus: "+k+" "+action)
			if not target in visited: queue.append(target)
	check(remaining.is_empty(),label+" / arrows reach all unlocked controls, missing "+str(remaining))
	stage.select(""); stage._layout_objects()
