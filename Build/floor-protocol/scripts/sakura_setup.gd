extends ConfirmationDialog
## Local-only setup shared by the desk phone and the in-game phone.
const Appearance=preload("res://scripts/registry_skin.gd")
const Tunnel=preload("res://scripts/sakura_tunnel.gd")
var session
var client=""
var config=""
var selections=[]
var status: Label

func open(owner):
	session=owner
	name="SakuraSetup"
	title="SakuraFrp  ·  房主映射"
	exclusive=true; unresizable=true; dialog_hide_on_ok=false
	# Keep setup local to this modal; the rest of the game shares its theme.
	theme=theme.duplicate()
	var plate=StyleBoxFlat.new(); plate.bg_color=Color("202937")
	plate.set_content_margin_all(18)
	theme.set_stylebox("panel","AcceptDialog",plate)
	var rim=plate.duplicate(); rim.bg_color=Color("37465a"); rim.set_corner_radius_all(6)
	rim.expand_margin_top=30; rim.expand_margin_left=3; rim.expand_margin_right=3; rim.expand_margin_bottom=3
	theme.set_stylebox("embedded_border","Window",rim)
	theme.set_stylebox("embedded_unfocused_border","Window",rim)
	var button_face=plate.duplicate(); button_face.bg_color=Color("374960"); button_face.set_corner_radius_all(5)
	button_face.set_content_margin_all(8)
	theme.set_stylebox("normal","Button",button_face)
	var hot=button_face.duplicate(); hot.bg_color=Color("4c6179")
	theme.set_stylebox("hover","Button",hot)
	var save=button_face.duplicate(); save.bg_color=Color("efb576")
	get_ok_button().add_theme_stylebox_override("normal",save)
	get_ok_button().add_theme_color_override("font_color",Color("182131"))
	get_ok_button().text="保存并启动"
	get_cancel_button().text="取消"
	confirmed.connect(submit); canceled.connect(queue_free)
	client=session.tunnel.executable; config=session.tunnel.profile
	var body=VBoxContainer.new(); body.add_theme_constant_override("separation",12); add_child(body)
	var lead=Label.new()
	lead.text="选择官方客户端和房间的 UDP 配置"
	Appearance.type(lead,Appearance.BODY,21,Color("f8dfba")); body.add_child(lead)
	var instructions=Label.new()
	instructions.text="一条 UDP 隧道，映射至本机 127.0.0.1:%d\n启动后，持有公网地址的人可以加入房间。离开房间时停止映射。"%session.game.listen_port
	Appearance.type(instructions,Appearance.BODY,16,Color("d6ddea")); body.add_child(instructions)
	for i in 2:
		var row=HBoxContainer.new(); body.add_child(row)
		var heading=Label.new(); heading.text="客户端" if i==0 else "隧道配置"
		heading.custom_minimum_size.x=88; Appearance.type(heading,Appearance.BODY,16,Color("c3cfdf")); row.add_child(heading)
		var button=Button.new(); selections.append(button)
		button.name="SakuraClient" if i==0 else "SakuraProfile"
		button.custom_minimum_size=Vector2(390,42); button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button.clip_text=true; button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		button.pressed.connect(choose.bind(i)); row.add_child(button)
	status=Label.new(); status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size=Vector2(510,40)
	Appearance.type(status,Appearance.BODY,15,Color("ffc184")); body.add_child(status)
	var help=LinkButton.new(); help.text="查看官方教程：下载 frpc，生成 frpc.ini"
	help.pressed.connect(func(): OS.shell_open("https://doc.natfrp.com/frpc/usage.html"))
	body.add_child(help)
	refresh()
	popup_centered(Vector2i(610,394))

func choose(index: int):
	var picker=FileDialog.new()
	picker.file_mode=FileDialog.FILE_MODE_OPEN_FILE
	picker.access=FileDialog.ACCESS_FILESYSTEM
	picker.use_native_dialog=true
	picker.title="选择可信的 SakuraFrp 客户端" if index==0 else "选择房间的 UDP 配置"
	picker.add_filter("*.exe" if index==0 else "*.ini","SakuraFrp")
	add_child(picker)
	var old=client if index==0 else config
	if Tunnel.local_file(old): picker.current_dir=old.get_base_dir()
	elif index==1 and Tunnel.local_file(client): picker.current_dir=client.get_base_dir()
	picker.file_selected.connect(func(path):
		if index==0: client=path
		else: config=path
		refresh()
		picker.queue_free())
	picker.canceled.connect(picker.queue_free)
	picker.popup_centered_ratio(.75)

func refresh():
	selections[0].text=client.get_file() if not client.is_empty() else "选择 frpc.exe…"
	selections[1].text=config.get_file() if not config.is_empty() else "选择 frpc.ini…"
	selections[0].tooltip_text=client; selections[1].tooltip_text=config
	get_ok_button().disabled=true
	if client.is_empty() or config.is_empty():
		status.text="游戏只记录文件路径。请勿把含密钥的配置发给队友。"
		return
	var parsed=Tunnel.validate(client,config,session.game.listen_port)
	if not parsed.error.is_empty():
		status.text=parsed.error; return
	get_ok_button().disabled=false
	status.text="UDP   /   %s    →    本机 %d"%[parsed.display,session.game.listen_port]

func submit():
	if not session.can_map():
		queue_free(); return
	var error=session.tunnel.configure(client,config,session.game.listen_port)
	if not error.is_empty():
		status.text=error; return
	session.toggle_mapping()
	queue_free()
