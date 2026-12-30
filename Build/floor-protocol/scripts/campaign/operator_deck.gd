extends Control
## A local monitoring head. Pressing one of the keys reads a take, not a
## receipt. Only the host can commit the tape or charge a handset.
const Tape=preload("res://scripts/campaign/night_line.gd")
const Sound=preload("res://scripts/campaign/night_recordings.gd")
const Face=preload("res://scripts/campaign/operator_controls.gd")
const CASE=preload("res://assets/fieldwork/operator_deck.png")
const SIGNAL=preload("res://shaders/operator_deck.gdshader")
var apps
var c
var entry
var f
var roll=""
var clips=[]
var ports=[]
var keys=[]
var slots={}
var erase: Button
var sticker: Label
var device: TextureRect
var player: AudioStreamPlayer
var line=""
var status: Label
var cost: Label
var saved=""
var live=false
var held=-1
var punch=0.
var travel=0.
var level=0.
var last_charge=-1
var run=0.
var arm=""
var panel: VBoxContainer

func setup(phone_apps,page,available: Array):
	name="OperatorDeck"
	apps=phone_apps; c=apps.c; entry=page
	f=c.public.five_day; roll=entry.selected; clips=available
	live=Tape.live(f)
	saved=f.get("night_line",{}).get(roll,"")
	size_flags_horizontal=SIZE_EXPAND_FILL
	mouse_filter=MOUSE_FILTER_IGNORE
	custom_minimum_size.y=clampf(c.panel.size.y-154,475,736)
	player=AudioStreamPlayer.new(); player.bus="Voice"; add_child(player)
	player.finished.connect(end_take)
	visibility_changed.connect(silence)
	var rail=Face.label(self,"回线底带",20,Face.INK)
	rail.name="ArchiveTitle"
	for id in clips:
		var slot=Face.Roll.new()
		var data=Tape.ROLLS[id]
		Face.clear(slot)
		slot.photo=Face.crop(int(data[0])-1)
		slot.number=data[0]
		slot.title=data[1] if id!="visit" else "第四双鞋"
		slot.name="LineRoll"+data[0]
		slot.current=id==roll
		slot.filled=f.get("night_line",{}).has(id)
		slot.state=f.night_line[id]+" 轨封存" if slot.filled else "可比对" if live else "失联"
		if Tape.bridges(f).has(id):
			slot.state="已搭线" if not slot.filled else "封存 · 已搭线"
			slot.filled=true
		slot.pressed.connect(switch.bind(id))
		add_child(slot); ports.append(slot)
	machine()
	panel=VBoxContainer.new(); panel.name="Switches"
	panel.add_theme_constant_override("separation",10)
	add_child(panel)
	sources()
	var ready=not saved.is_empty()
	if ready:
		make_cut(saved,"已留 "+saved+" 轨",Tape.clip(f,roll,saved),false)
		make_cut("reply","回话",c.public.evidence.get("line_"+roll,{}).get("text",""),true)
	elif live:
		for i in 2:
			var track="AB"[i]
			make_cut(track,track+" 轨",Tape.clip(f,roll,track),false)
	else:
		var dead=Face.label(panel,"原带未录。洗衣机旁接过这一路。" if Tape.bridges(f).has(roll) else "错过了录音。",20,Face.QUIET)
		dead.size_flags_vertical=SIZE_EXPAND_FILL
	bottom()
	resized.connect(layout)
	layout.call_deferred()
	apply_choice()
	if ready:
		if entry.result==roll+":"+saved and Time.get_ticks_msec()-entry.request_time<10000:
			play("reply")
		entry.confirm=""; entry.result=""
	elif live and not entry.confirm.is_empty():
		arm=entry.confirm
		apply_choice()

func sources():
	var info=Tape.ROLLS[roll]
	var caption=HBoxContainer.new()
	panel.add_child(caption)
	var title=Face.label(caption,info[1],26,Face.INK)
	title.size_flags_horizontal=SIZE_EXPAND_FILL
	var path=Face.label(caption,"原始记录",17,Face.MINT)
	path.autowrap_mode=TextServer.AUTOWRAP_OFF
	var stack=VBoxContainer.new(); stack.add_theme_constant_override("separation",5)
	panel.add_child(stack)
	for id in info[2]:
		var item=c.public.evidence[id]
		Face.label(stack,item.source,16,Face.MINT)
		Face.label(stack,item.text,18,Face.INK)
	if saved.is_empty() and live:
		Face.label(panel,"哪一轨和记录对得上？",18,Face.QUIET)

func make_cut(track: String,tag: String,text: String,answer: bool):
	var pick=saved if answer else track
	var cue=Sound.sample(f,roll,pick,answer)
	var b=Face.Cut.new()
	b.name="LineTrack"+track; b.cue=text; b.key=track
	b.total=cue.get_length() if cue else 0.
	b.tag=tag if cue else tag+"  ·  转写"
	b.marks=Sound.envelope(cue)
	b.tint=Face.MINT if answer else Face.STRIPS[0 if pick=="A" else 1]
	b.pressed.connect(play.bind(track))
	Face.clear(b)
	b.message=Face.label(b,b.cue,19 if answer else 20)
	b.custom_minimum_size.y=108 if answer else 101
	b.size_flags_vertical=SIZE_EXPAND_FILL
	b.size_flags_stretch_ratio=1.36 if answer else 1.
	panel.add_child(b)
	slots[track]={"view":b,"file":cue}

func bottom():
	var row=HBoxContainer.new(); panel.add_child(row)
	row.add_theme_constant_override("separation",13)
	cost=Face.label(row,"",16,Face.QUIET)
	cost.size_flags_horizontal=SIZE_EXPAND_FILL
	if saved.is_empty() and live:
		erase=Button.new(); erase.name="LineConfirm"
		erase.custom_minimum_size=Vector2(172,51)
		erase.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		erase.add_theme_font_size_override("font_size",18)
		for state in ["normal","hover","pressed","disabled"]:
			var skin=StyleBoxFlat.new()
			skin.bg_color={"normal":Color("dc8c65"),"hover":Face.AMBER,"pressed":Face.INK,"disabled":Color("313739")}[state]
			erase.add_theme_stylebox_override(state,skin)
			erase.add_theme_color_override("font_"+state+"_color",Face.QUIET if state=="disabled" else Face.DEEP)
		erase.add_theme_color_override("font_color",Face.DEEP)
		erase.pressed.connect(seal)
		row.add_child(erase)
	else:
		var receipt=c.public.evidence.get("line_receipt",{})
		var brake=c.public.evidence.get("line_brake",{})
		cost.text=receipt.get("text",brake.get("text","07 回线   /   已封存，另一轨已抹去。" if not saved.is_empty() else "封存时间已过"))
		var next=next_open()
		if live and not next.is_empty():
			var go=apps.action(row,"下一卷   →",switch.bind(next))
			go.name="LineNext"

func next_open() -> String:
	for i in clips.size():
		var key=clips[(clips.find(roll)+i+1)%clips.size()]
		if not f.get("night_line",{}).has(key): return key
	return ""

func machine():
	device=TextureRect.new(); device.texture=CASE; device.name="PocketDeck"
	device.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	device.texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	device.mouse_filter=MOUSE_FILTER_IGNORE
	device.material=ShaderMaterial.new()
	device.material.shader=SIGNAL
	add_child(device)
	for i in 4:
		var key=Button.new()
		Face.clear(key)
		key.tooltip_text=["退回带头","播放 / 暂停   Space","停止","封存所选录音   Enter"][i]
		key.accessibility_name=key.tooltip_text
		key.name=["Rewind","Play","Stop","Seal"][i]
		device.add_child(key)
		key.pressed.connect(transport.bind(i))
		key.mouse_entered.connect(light.bind(i))
		key.mouse_exited.connect(light.bind(-1))
		key.focus_entered.connect(light.bind(i))
		key.focus_exited.connect(light.bind(-1))
		keys.append(key)
	status=Face.label(self,"",18,Face.MINT)
	status.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	sticker=Face.label(self,"",17,Face.QUIET)
	sticker.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

func place(node: Control,x: float,y: float,w: float,h: float):
	node.position=Vector2(roundf(x),roundf(y)); node.size=Vector2(roundf(w),roundf(h))

func layout():
	if not is_inside_tree() or size.x<100: return
	var rail=clampf(size.x*.189,199,249)
	var edge=minf(size.x*.5,rail+size.x*.308+22.)
	place(get_node("ArchiveTitle"),10,5,rail-24,34)
	var row=minf(108.,(size.y-109)/5.)
	for i in ports.size(): place(ports[i],0,50+i*row,rail-9,row)
	var h=minf(size.y-90.,(edge-rail-35.)*1.25)
	place(device,rail+(edge-rail-h*.8)*.5,(size.y-h)*.5-30,h*.8,h)
	for i in 4: place(keys[i],device.size.x*(.147+.193*i),device.size.y*.82,device.size.x*.187,device.size.y*.11)
	var base=device.position.y+device.size.y+10
	place(status,rail+6,base,edge-rail-12,30)
	place(sticker,rail+6,base+31,edge-rail-12,28)
	panel.add_theme_constant_override("separation",8 if size.y<600 else 12)
	place(panel,edge+10,5,maxf(420.,size.x-edge-18),size.y-15.)
	queue_redraw()

func _draw():
	if not is_instance_valid(panel): return
	var rail=clampf(size.x*.189,199,249)
	draw_line(Vector2(rail,10),Vector2(rail,size.y-12),Color("3d4043"))
	var window=Vector2(rail-52,29)
	draw_string(Face.DIGIT,window,"%d / 5"%clips.size(),HORIZONTAL_ALIGNMENT_LEFT,-1,18,Face.QUIET)
	var x=12.
	var y=size.y-42.
	var matches=0
	var log=Tape.routing(f)
	for id in log:
		if log[id]==Tape.channel(f,id): matches+=1
	var last=log.get("carrier","")==Tape.channel(f,"carrier")
	var count=mini(matches,3 if last else 2)
	draw_string(Face.BODY,Vector2(x,y+5),"下层",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Face.QUIET)
	for i in 3:
		var at=Vector2(x+60+i*36,y)
		draw_circle(at,7,Face.AMBER if i<count else Color("384465"),true,-1,true)
		draw_circle(at,9,Face.QUIET,false,1.,true)
	if Tape.rescued(f):
		draw_string(Face.BODY,Vector2(x+151,y+5),"接通",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Face.MINT)
	else:
		var where="收音机旁，红线还能再接" if Tape.at_receiver(c.public) else "接通三路，其中一路是空频"
		draw_string(Face.BODY,Vector2(x,y+30),where,HORIZONTAL_ALIGNMENT_LEFT,-1,15,Face.QUIET)

func switch(id: String):
	if id==roll: return
	silence()
	c.game.sound.effect("recorder_arm",-20,.88)
	entry.choose(apps,id)

func usable() -> bool:
	return is_visible_in_tree() and not c.paused and not c.failure and c.modal_key=="handbook" and c.handbook.page=="records" and apps.records_tab==entry.TAB and c.game.pointer.owns_focus()

func silence():
	if not is_instance_valid(player): return
	player.stop(); player.stream_paused=false
	device.material.set_shader_parameter("peak",0.)
	line=""; level=0.; run=0.

func light(id: int):
	held=id
	device.material.set_shader_parameter("key",float(id))

func clack(id: int):
	light(id); punch=.12
	c.game.sound.effect("recorder_arm",-20,.91+.03*id)

func play(id: String):
	if not usable() or id not in slots: return
	if line==id and (player.playing or player.stream_paused):
		transport(1)
		return
	silence()
	line=id
	if saved.is_empty(): entry.confirm=id; arm=id
	clack(1)
	player.stream=slots[id].file
	if player.stream: player.play()
	apply_choice()

func end_take():
	if slots.has(line): run=slots[line].view.total
	level=0.
	device.material.set_shader_parameter("peak",0.)
	apply_choice()

func transport(id: int):
	if not usable() or slots.is_empty(): return
	if id==3:
		if is_instance_valid(erase) and not erase.disabled: seal()
		return
	if id==2:
		clack(2); silence()
		if saved.is_empty(): arm=""; entry.confirm=""
		apply_choice()
		return
	if line.is_empty():
		play(arm if not arm.is_empty() else "reply" if slots.has("reply") else "A")
		return
	if not player.stream: return
	clack(id)
	# A paused playback exists even though AudioServer no longer
	# marks it playing. Never restart a paused tape on the play key.
	if id==0 or not (player.playing or player.stream_paused):
		player.stream_paused=false; run=0.; player.play()
	else: player.stream_paused=not player.stream_paused
	apply_choice()

func seal():
	if not usable() or not is_instance_valid(erase) or erase.disabled or arm not in ["A","B"]: return
	if not Tape.live(c.public.five_day) or c.public.five_day.get("night_line",{}).has(roll):
		apps.phone.open("records",false)
		return
	if c.phone_power.level()<Tape.COST+Tape.RESERVE:
		apply_choice()
		return
	silence(); clack(3)
	entry.confirm=""
	entry.result=roll+":"+arm; entry.request_time=Time.get_ticks_msec()
	apply_choice()
	c.request("five_line",entry.result,"phone")

func apply_choice():
	var enough=c.phone_power.level()>=Tape.RESERVE+Tape.COST
	last_charge=int(enough)
	var pending=not entry.result.is_empty() and Time.get_ticks_msec()-entry.request_time<3500
	var armed=not arm.is_empty()
	if is_instance_valid(erase):
		erase.disabled=not armed or not enough or pending
		erase.text="等待回执" if pending else "至少需要 8%" if not enough else "封存 "+arm+" 轨   ↵" if armed else "先试听一轨"
		cost.text="封存耗电 3% · 保留 5% 应急" if not enough else "全队共用底带，封存会抹去另一轨。"
	keys[3].disabled=not is_instance_valid(erase) or erase.disabled
	keys[3].tooltip_text="封存所选录音   Enter" if not keys[3].disabled else "已封存" if not saved.is_empty() else "需先选中一轨" if not armed else "无法封存"
	for i in 3: keys[i].disabled=slots.is_empty() or (i!=1 and line.is_empty())
	device.material.set_shader_parameter("armed",0. if keys[3].disabled else 1.)
	var active=player.playing and not player.stream_paused
	for id in slots:
		var b=slots[id].view
		b.aimed=id==line or line.is_empty() and arm==id
		b.playing=id==line and active
		b.time=run if id==line else 0.
		b.queue_redraw()
	status.text=idle_caption()
	sticker.text="抹除另一轨   ·   电量 −3%" if armed else "1 / 2   试听" if saved.is_empty() and live else "Space   重听" if not saved.is_empty() else ""
	if not line.is_empty():
		status.text=("回话" if line=="reply" else line+" 轨")+"    /    "+("播放中" if active else "已暂停" if player.stream_paused else "听毕" if player.stream else "转写")
		sticker.text="Space    暂停" if active else "Space    继续" if player.stream_paused else "Space    重听" if player.stream else ""
		if armed and not pending: cost.text="电量 −3%  ·  另一轨会从全队底带抹去" if enough else cost.text
	queue_redraw()

func idle_caption() -> String:
	if Tape.at_receiver(c.public) and not Tape.rescued(c.public.five_day): return "夏禾　／　去收音机旁接线"
	if not saved.is_empty(): return "底带已封存   /   "+saved
	return "待机   /   07" if live else "信号中断"

func _process(delta):
	if not is_visible_in_tree() or not is_instance_valid(player): return
	if not usable():
		if player.playing and not player.stream_paused:
			player.stream_paused=true; apply_choice()
		return
	if not entry.result.is_empty() and Time.get_ticks_msec()-entry.request_time>3500:
		entry.result=""; apply_choice()
	if last_charge!=int(c.phone_power.level()>=Tape.RESERVE+Tape.COST): apply_choice()
	if punch>0.:
		punch=maxf(0.,punch-delta)
		if punch==0.: light(-1)
		device.material.set_shader_parameter("press",punch/.12)
	if player.playing and not player.stream_paused and not line.is_empty():
		var b=slots[line].view
		run=clampf(player.get_playback_position(),0.,b.total)
		travel+=delta
		if b.total>0 and not b.marks.is_empty():
			var amp=b.marks[mini(int(run/b.total*b.marks.size()),b.marks.size()-1)]
			level=lerpf(level,minf(amp*1.31,1.),minf(delta*21.,1.))
			b.time=run; b.queue_redraw()
		device.material.set_shader_parameter("run",travel)
	elif line.is_empty() and Tape.at_receiver(c.public) and not Tape.rescued(c.public.five_day):
		# The transport is still off. The other end turns it backwards,
		# drawing the meter twice in step with the lamp over the washer.
		var phase=fmod(float(c.public.five_day.elapsed),2.8)
		level=.14+.67*exp(-powf((phase-.37)*9.,2.))+.67*exp(-powf((phase-.71)*9.,2.))
		travel-=delta*(.24+level)
		device.material.set_shader_parameter("run",travel)
	else:
		if level<.002: return
		level=move_toward(level,0.,delta*3.)
	device.material.set_shader_parameter("peak",level)

func _input(event):
	if not event is InputEventKey or not event.pressed or event.echo or event.alt_pressed or event.is_command_or_control_pressed() or not usable(): return
	var key=event.physical_keycode if event.physical_keycode else event.keycode
	var viewport=get_viewport()
	match key:
		KEY_1,KEY_2:
			if slots.is_empty(): return
			if saved.is_empty(): play("A" if key==KEY_1 else "B")
			else: play(saved if key==KEY_1 else "reply")
		KEY_R: transport(0)
		KEY_SPACE: transport(1)
		KEY_ENTER,KEY_KP_ENTER:
			var focus=get_viewport().gui_get_focus_owner()
			if focus and focus is Button and is_ancestor_of(focus) and focus!=erase and (not is_instance_valid(erase) or erase.disabled): return
			if is_instance_valid(erase): seal()
			else: transport(1)
		KEY_LEFT,KEY_RIGHT: switch(clips[posmod(clips.find(roll)+(1 if key==KEY_RIGHT else -1),clips.size())])
		_: return
	viewport.set_input_as_handled()
