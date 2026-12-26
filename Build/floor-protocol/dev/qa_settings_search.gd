extends SceneTree
## Exercise the actual settings page and its text_changed/pressed signals.
class Apps:
	const Glass=preload("res://scripts/campaign/phone_glass_theme.gd")
	func skin(): pass

class Power:
	var level=73
	func preference(_key): return true
	func shown_percent(): return level

class Phone:
	var apps=Apps.new()
	var c={"game":{"display_name":"住户"},"handbook":{"page":"settings"},"phone_power":Power.new()}
	var connected=false
	var online=true
	func wifi_online(): return connected and online
	func wifi_connected(): return connected

class Settings:
	extends "res://scripts/campaign/phone_settings.gd"
	var selected=[]
	func navigate(value: String,focus_title: String=""):
		selected.append([value,focus_title])

var checks=0
var failures=0
var page=Settings.new()
var search: LineEdit
var results: VBoxContainer

func _initialize(): call_deferred("run")

func check(ok: bool,title: String):
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",title)

func query(value: String,expected: Array):
	search.text=value
	search.text_changed.emit(value)
	var visible=[]
	for child in results.get_children():
		if child.is_visible_in_tree():
			visible.append(child.get_meta("setting_title") if child is Button else "|")
	check(visible==expected,value+" rows and dividers: "+str(visible))

func run():
	var phone=Phone.new()
	var body=VBoxContainer.new(); root.add_child(body)
	body.theme=phone.apps.Glass.create(preload("res://scripts/registry_skin.gd").BODY)
	body.size=Vector2(386,600)
	phone.c.panel_body=body; page.phone=phone; page.page()
	search=body.find_child("PhoneSettingsSearch",true,false)
	results=page.groups.back()[1]
	var empty=body.get_child(-1)
	var battery=body.find_child("Settings_电池",true,false)
	var network=body.find_child("Settings_网络与连接",true,false)
	check(results.get_child_count()==0,"opening settings builds no hidden result buttons")
	query("  bGm ",["播放背景音乐","|","背景音乐"])
	var first=results.get_child(0)
	check(results.get_child_count()==3 and not battery.is_visible_in_tree(),"build only the two matches")
	query(" WiFi ",["网络与连接","|","Wi-Fi","|","House Wi-Fi"])
	query("音量",["声音","|","主音量","|","背景音乐"])
	query("不存在的设置",[])
	check(empty.is_visible_in_tree(),"empty result note")
	query("BGM",["播放背景音乐","|","背景音乐"])
	check(first==results.find_child("Settings_播放背景音乐",true,false),"reuse after clearing a filter")
	first.pressed.emit()
	check(page.selected==[["sound","播放背景音乐"]],"one press, correct section and focus title")
	phone.connected=true; phone.c.phone_power.level=51; page.update()
	query("   ",[])
	check(not empty.visible and battery.is_visible_in_tree() and network.is_visible_in_tree(),"restore normal groups")
	check(battery.tooltip_text=="电池 · 51%" and network.tooltip_text=="网络与连接 · House Wi-Fi · 已联网","live summaries")
	phone.online=false; page.update()
	await process_frame; await process_frame
	var status=network.find_children("*","Label",true,false)[1]
	var width=status.get_theme_font("font").get_string_size(status.text,HORIZONTAL_ALIGNMENT_LEFT,-1,status.get_theme_font_size("font_size")).x
	check(status.text=="House Wi-Fi · 无互联网连接" and status.size.x>=width,"longest Wi-Fi summary fits the handset")
	for item in page.SEARCH_ITEMS:
		search.text_changed.emit(item[0])
		var button=results.find_child("Settings_"+item[0],true,false)
		check(button!=null and button.is_visible_in_tree(),"visible result: "+item[0])
		if button:
			button.pressed.emit()
			check(page.selected.back()==[item[1],item[0]],"destination: "+item[0])
	check(results.get_child_count()==2*page.SEARCH_ITEMS.size()-1,"no duplicate controls")
	query("亮度",["显示与亮度","|","屏幕亮度","|","游戏亮度"])
	query("",[])
	body.free()
	print("SETTINGS_SEARCH %d checks %d failures"%[checks,failures])
	quit(1 if failures else 0)
