extends SceneTree
## Headless, no input injection. Flip devices with cues already on screen:
## a cached command must not change the requested key or reset a hold.
const Pad=preload("res://scripts/pad_caps.gd")
const Prompt=preload("res://scripts/field_prompt.gd")
const Door=preload("res://scripts/campaign/door_keycap.gd")
const Context=preload("res://scripts/campaign/field_context.gd")
const Action=preload("res://scripts/action_ui.gd")
const Indicator=preload("res://scripts/interaction_indicator.gd")
const HUD=preload("res://scripts/hud_layout.gd")
var failed=0
var checks=0

func _initialize(): call_deferred("run")

func check(ok: bool,title: String):
	checks+=1
	if not ok:
		failed+=1
		printerr("FAIL ",title)

func settle():
	for i in 4: await process_frame

func run():
	var screen=Control.new()
	root.add_child(screen)
	screen.size=Vector2(1440,900)
	var strip=HBoxContainer.new(); screen.add_child(strip)
	var door=Door.new(); door.configure("E","开门",true); strip.add_child(door)
	var leaf=Node3D.new(); screen.add_child(leaf); door.watch(leaf,false)
	var alternate=Door.new(); alternate.configure("Q","看猫眼",false); strip.add_child(alternate)
	alternate.watch(leaf,false)
	var push=Prompt.new(); push.configure("按住 C","拉回车厢",false); strip.add_child(push)
	var dual=Prompt.new(); dual.configure("鼠标左键 / E","继续",false); strip.add_child(dual)
	var warning=Context.new(); screen.add_child(warning)
	warning.configure("反向操作 · 请让开门板滑动路径",245.,"E")
	var footer=Label.new(); screen.add_child(footer)
	footer.size=Vector2(540,40)
	var cues=[Action.cue(&"light_toggle","F","F 取手电","取手电"),Action.cue(&"phone","Tab","Tab 打开手机"),Action.cue(&"bag","B","B 背包")]
	Action.draw_footer(footer,cues)
	var cached=footer.get_node("ActionHints")
	var phone=cached.get_child(1).get_child(0)
	var click=Action.keycap("LMB")
	screen.add_child(click)
	var look=Action.hint(&"look_back","中键","按住中键回望")
	var map=Action.hint(&"map","中键","按住中键平移")
	screen.add_child(look); screen.add_child(map)
	var rain=Action.hint(&"look_back","中键|Alt","按住中键或 Alt 回望红伞")
	var ring_out=Action.hint(&"move","Ctrl","铃在响，停步或按 Ctrl 蹲行")
	screen.add_child(rain); screen.add_child(ring_out)
	var ring=Indicator.new(); screen.add_child(ring)
	var command={"kind":"hold","event":"D3-02","id":"door","key":"E","title":"关上隔离门","progress":.47,"status":"active","seconds":2.}
	var original=command.duplicate(true)
	ring.present(command)
	await settle()
	var old=strip.get_combined_minimum_size()
	var keyboard=footer.get_node("ActionHints").get_combined_minimum_size()
	check(door.accessibility_name=="E  开门" and ring.key_label.text=="E" and phone.keyboard.visible,"keyboard initially")
	Pad.active=true
	await settle()
	var mapping={"E":"RT","Q":"X","F":"Y","鼠标左键":"LT","B":"RB","Tab":"LB","Ctrl":"B","空格":"A","Shift":"L3","Alt":"R3","W":"LS↑","A":"LS←","D":"LS→","S":"LS↓","R":"十字↑","N":"十字↓","C":"十字←","G":"十字→","Esc":"Menu","4":"View·4","H":"View·H","X":"View·X","V":"View·V","[":"View·[","]":"View·]","F11":"F11"}
	for key in mapping: check(Pad.label(key)==mapping[key],"world "+key)
	check(Pad.label("E / F")=="RT / Y" and Pad.label("按住 E")=="按住 RT","hold and alternatives")
	check(Pad.instruction("按住 E　·　Tab 回拨周师傅")=="按住 RT　·　LB 回拨周师傅" and Pad.instruction("打开 B-07")=="打开 B-07","instruction is not an item name")
	check(Pad.instruction("按 Esc · 按住 Shift · 按 E-02")=="按 Menu · 按住 L3 · 按 E-02","whole keys only")
	check(Pad.instruction("按住 W 上行 · 按住 S 下行 · 松键停留，可反向返回")=="左摇杆向上 / 向下推 · 松开停留，可反向返回","ladder stick")
	check(Pad.label("按住方向键 ←")=="推住 LS←" and Pad.label("连续按住 E")=="连续按住 RT","escape modes")
	check(door.binding=="E" and door.accessibility_name=="RT  开门" and alternate.motion=="iris" and alternate.accessibility_name=="X  看猫眼","existing door and peephole")
	check(door.custom_minimum_size.x==Prompt.width("E","开门")+35. and warning.accessibility_name.begins_with("RT ") and warning.custom_minimum_size.x<=245.,"retain miniature and wrapped condition")
	check(push.binding=="按住 C" and push.accessibility_name.begins_with("按住 十字←") and dual.accessibility_name.begins_with("LT / RT"),"passive bindings keep their source strings")
	check(command==original and ring.current==original and ring.key_label.text=="RT" and ring.bar.value==.47 and ring.dial.size.x==52,"compact hold uses same live progress")
	check(ring.dial.accessibility_name=="RT" and not ring.key_label.visible,"compact ring exposes a single legend")
	check(look.get_child(0).accessibility_name=="R3" and look.accessibility_name=="按住 R3 回望" and map.get_child(0).accessibility_name=="中键" and map.accessibility_name=="按住中键平移","look back only, not unrelated middle clicks")
	check(rain.get_child(0).accessibility_name=="R3" and not rain.get_child(1).visible and not rain.get_child(2).visible and rain.accessibility_name=="按住 R3 回望红伞","one right-stick glyph for both desktop alternatives")
	check(ring_out.get_child(0).accessibility_name=="B" and ring_out.accessibility_name=="铃在响，停步或按 B 蹲行","second walk remaps the crouch cue")
	var size_pad=strip.get_combined_minimum_size()
	var pad_footer=cached.get_combined_minimum_size()
	print("CAPS_SIZE keyboard=",old," pad=",size_pad," footer=",keyboard," -> ",pad_footer," compact=",ring.dial.size)
	var widest=0.
	for name in ["RT","LT","LB","RB","L3","R3","LS","RS"]:
		widest=maxf(widest,Pad.Ink.INDEX.get_string_size(name,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)
	print("CAPS_FACE max two-letter span=",widest," in 23px")
	check(widest<=20,"smallest footer has side insets")
	check(size_pad.x<=840 and size_pad.y==46 and pad_footer.x<540 and pad_footer.y<=40,"layout budgets")
	check(footer.get_meta("action_footer_cues")==cues and phone.accessibility_name=="LB" and not phone.keyboard.visible and click.accessibility_name=="LT","cached footer and mouse gesture redraw")
	Pad.cursor=true
	await settle()
	check(click.accessibility_name=="A" and Pad.label("Esc")=="B" and Pad.label("Ctrl")=="Ctrl" and Pad.label("F")=="Y" and Pad.label("Q")=="X" and Pad.label("Tab")=="LB" and Pad.label("B")=="RB","cursor click and back never masquerade as jump or crouch")
	check(Pad.label("RMB")=="LT" and Pad.label("滚轮")=="RS" and Pad.label("G")=="十字→","desk context click and scroll map to trigger and right stick")
	Pad.cursor=false
	var outlet=original.duplicate(true)
	outlet.event="D2-03"; outlet.id="charge"
	ring.present(outlet); await settle()
	check(ring.dial.accessibility_name=="便携电源 47% · RT 松开暂停" and not ring.key_label.visible,"battery exposes charge and mapped control")
	outlet.status="complete"; outlet.progress=1.
	ring.present(outlet)
	check(ring.key_label.visible and ring.key_label.text=="✓" and ring.dial.accessibility_name.contains("已充满"),"full pack has no trigger")
	var skill=original.duplicate(true)
	skill.kind="skill_check"; skill.tip="保持 E 操作 · 圆盘白区按空格成功"
	skill.skill_check={"round":"first","phase":"active","clock":.315,"running":true,"start":.45}
	ring.present(skill); await settle()
	check(ring.dial.size.x==74 and ring.skill_circle.key_label.text=="A" and ring.tip_label.text.begins_with("保持 RT"),"regular hold and skill action")
	Pad.active=false
	await settle()
	check(ring.skill_circle.key_label.text=="空格" and ring.skill_circle.clock==.315 and ring.key_label.text=="E" and ring.key_label.visible,"skill clock and original legend restored")
	check(strip.get_combined_minimum_size()==old and cached.get_combined_minimum_size()==keyboard and phone.keyboard.visible and door.binding=="E","uncropped keyboard widths return")
	check(rain.get_child(0).keyboard.visible and rain.get_child(1).visible and rain.get_child(2).visible and rain.get_child(2).accessibility_name=="Alt","both rain shortcuts return")
	check(look.get_child(0).accessibility_name=="中键" and look.get_child(0).keyboard.visible,"look back restores original keyboard hint")
	ring.present(original)
	Pad.active=true
	ring.present({},"complete")
	var until=ring.result_until
	Pad.active=false
	check(ring.result_until==until and ring.current.status=="complete" and original.progress==.47,"no hold restart or result extension")
	screen.queue_free(); await settle()
	Pad.active=true; Pad.active=false
	check(Pad.changes.changed.get_connections().is_empty(),"destroyed HUD releases subscriptions")
	print("PAD_CAPS ",checks," checks ",failed," failures")
	quit(0 if failed==0 else 1)
