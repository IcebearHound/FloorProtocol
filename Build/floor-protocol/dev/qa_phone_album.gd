extends SceneTree
## Headless contact-sheet test. Only the decoder is substituted; controls,
## cropping, comparison, pointer capture and button geometry are real.
const Album=preload("res://scripts/campaign/phone_album.gd")
const Cursor=preload("res://scripts/campaign/desk_cursor.gd")
const POSE=[0.,1.5,0.,0.,0.,-1.,0.,1.,0.]
class Sheet extends "res://scripts/campaign/phone_album.gd":
	var reads=0
	func read(i: int) -> Image:
		reads+=1
		if items[i].file=="missing.png": return null
		var big=items[i].has("frame")
		var image=Image.create(800 if big else 160,500 if big else 100,false,Image.FORMAT_RGB8)
		image.fill(Color("522646") if items[i].get("thermal",false) else Color("427475"))
		image.fill_rect(Rect2i(32,18,40,25),Color("ffd487"))
		return image

var view=SubViewport.new()
var panel=Control.new()
var sheet: Sheet
var c={}
var apps
var phone
var album="mock"
var photos=[]
var selected=""
var next_page=""
var removed=""
var checks=0
var failures=0

func _initialize(): run.call_deferred()

func check(ok: bool,what: String):
	checks+=1
	if not ok:
		failures+=1
		push_error(what)

func row(parent):
	var r=HBoxContainer.new(); r.add_theme_constant_override("separation",14); parent.add_child(r); return r

func text(parent,value,px,ink=Color.WHITE):
	var l=Label.new(); l.text=value; l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal=Control.SIZE_EXPAND_FILL; l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	Album.Registry.type(l,Album.Registry.BODY,px,ink); parent.add_child(l); return l

func button(title,callback,width):
	var b=Button.new(); b.custom_minimum_size=Vector2(width,40)
	b.text=title; b.add_theme_font_size_override("font_size",17); b.pressed.connect(callback)
	return b

func open(page,_sound=true): next_page=page
func delete_photo(file):
	removed=file; return true

func show_sheet():
	if is_instance_valid(sheet): sheet.free()
	sheet=Sheet.new()
	panel.add_child(sheet)
	sheet.position=Vector2(40,106)
	sheet.size=panel.size-Vector2(80,160)
	sheet.setup(self)
	for i in 5: await process_frame
	check(sheet.size.x<=panel.size.x-80 and sheet.size.y<=panel.size.y-160,"album fits "+str(panel.size))

func center(button):
	return button.get_global_transform_with_canvas()*(button.size*.5)

func move(at: Vector2,down=false):
	var ev=InputEventMouseMotion.new()
	ev.position=at; ev.global_position=at
	if down: ev.button_mask=MOUSE_BUTTON_MASK_LEFT
	view.push_input(ev,true)

func edge(at: Vector2,down: bool,double=false,index=MOUSE_BUTTON_LEFT):
	var ev=InputEventMouseButton.new()
	ev.position=at; ev.global_position=at; ev.button_index=index
	ev.pressed=down; ev.double_click=double
	view.push_input(ev,true)

func click(at: Vector2,double=false):
	move(at); edge(at,true,double); edge(at,false)

func drag(from: Vector2,to: Vector2):
	move(from); edge(from,true); move(to,true); edge(to,false)

func run():
	phone=self; c.panel=panel; apps=self
	view.size=Vector2i(1440,900); view.disable_3d=true
	root.add_child(view); view.add_child(panel)
	panel.size=Vector2(1376,852); panel.position=Vector2(32,24)
	panel.theme=Album.Glass.create(Album.Registry.BODY)
	await show_sheet()
	check(sheet.rows.is_empty() and not sheet.remove.visible,"empty means no destructive control")
	click(center(sheet.find_child("ResumeCamera",true,false)))
	check(next_page=="camera","first frame opens the actual camera action")
	photos=[{"day":1,"time":"08:00","zoom":1.,"lens":"后置","thermal":true,"file":"heat.png","frame":POSE,"taken":9.,"scene":"home"},
		{"day":1,"time":"08:00","zoom":1.,"lens":"后置","thermal":false,"file":"light.png","frame":POSE,"taken":6.,"scene":"home"}]
	await show_sheet()
	var glass=sheet.loupe
	var wipe=sheet.wipe
	const Pair=preload("res://scripts/campaign/contact_flag.gd")
	check(Pair.offer(photos[0],photos[1],true,false,true)==KEY_T,"heat first: offer the optical sensor")
	check(Pair.offer(photos[0],photos[1],false,false,true)==KEY_P,"at the same angle and magnification, offer the shutter")
	check(Pair.offer(photos[0],photos[1],false,true,true)==KEY_G,"pair completes at the album")
	check(Pair.offer(photos[0],photos[1],false,false,false)==KEY_G,"no invitation if the last slot is gone")
	for mismatch in [{"lens":"前置"},{"day":2},{"zoom":2.},{"taken":130.},{"scene":"intake"},{"frame":[]},{"frame":[.4,0.,0.,0.,0.,1.,0.,1.,0.]}]:
		var off=photos[1].duplicate()
		off.merge(mismatch,true)
		check(Pair.offer(photos[0],off,false,false,true)==KEY_G,"no false alignment: "+str(mismatch))
	check(sheet.partner==1 and sheet.selected==0 and sheet.compare.visible and sheet.reads==2,"first pair decodes once per shot")
	var rect=glass.bounds()
	var from=glass.get_global_transform_with_canvas()
	var spot=from*(rect.position+rect.size*Vector2(.3,.4))
	click(spot,true)
	check(glass.zoom==2 and glass.region.size==Vector2(400,250) and glass.region.position.distance_to(Vector2(120,100))<2.,"double click preserves pointed pixel")
	drag(spot,spot+Vector2(-90,25))
	check(glass.region.position.x>120 and glass.region.position.y<100,"drag pans a locked crop")
	click(center(sheet.compare))
	check(wipe.visible and not sheet.remove.visible and not sheet.picture.visible and wipe.infrared==sheet.picture.texture,"thermal right, deletion unavailable in compare")
	check(wipe.visible_light.region==wipe.infrared.region,"same pixel rectangle on both sensors")
	var location=glass.region
	drag(spot,spot+Vector2(74,-30))
	check(glass.region!=location and wipe.visible_light.region==wipe.infrared.region,"both exposures pan together")
	for pair in [Vector2(.5,.46),Vector2(.46,.76)]:
		var r=wipe.bounds()
		drag(from*(r.position+r.size*Vector2(pair.x,.74)),from*(r.position+r.size*Vector2(pair.y,.74)))
		check(absf(wipe.split-pair.y)<.01,"native wipe position "+str(pair.y))
	var key=InputEventKey.new(); key.keycode=KEY_LEFT; key.pressed=true
	view.push_input(key,true); key.pressed=false; view.push_input(key,true)
	check(absf(wipe.split-.72)<.01,"focused wipe keyboard")
	click(center(sheet.enlarge))
	check(glass.zoom==1 and wipe.visible and wipe.infrared==sheet.picture.texture,"one press restores both full frames")
	click(center(sheet.rows[1]))
	check(sheet.selected==1 and selected=="light.png" and sheet.picture.visible and not wipe.visible,"selection disarms wipe")
	click(center(sheet.compare)); click(center(sheet.compare))
	check(sheet.reads==2 and not wipe.visible and sheet.picture.visible,"comparison reuses original textures")
	var pad=Cursor.new(); view.add_child(pad); pad.enter()
	pad.press(MOUSE_BUTTON_LEFT,true)
	await create_timer(.35).timeout
	check(glass.zoom==3,"real pad hold magnifies")
	pad.leave()
	check(glass.zoom==1,"canceled release restores original")
	edge(spot,true,false,MOUSE_BUTTON_WHEEL_UP); edge(spot,false,false,MOUSE_BUTTON_WHEEL_UP)
	check(glass.zoom==2,"wheel zoom")
	click(center(sheet.enlarge))
	var old=center(sheet.remove)
	click(old)
	check(sheet.cancel.visible and center(sheet.remove).distance_to(old)>100 and not sheet.compare.visible,"confirmation moves away from the first click")
	click(old)
	check(removed=="" and not sheet.cancel.visible,"repeat click at the old point keeps photo")
	click(center(sheet.remove)); click(center(sheet.rows[0]))
	check(not sheet.cancel.visible and selected=="heat.png","selection disarms deletion")
	click(center(sheet.remove)); sheet.hide()
	check(not sheet.cancel.visible,"leaving the sheet cancels confirmation immediately")
	sheet.show()
	click(center(sheet.remove))
	album="next"
	click(center(sheet.remove))
	check(removed=="" and not sheet.cancel.visible,"a stale confirmation cannot delete a same-name frame on a different roll")
	album="mock"
	click(center(sheet.remove)); click(center(sheet.remove))
	check(removed=="heat.png" and next_page=="gallery","two deliberate button clicks delete only the selected frame")
	for i in 58: photos.append({"file":"old%d.png"%i,"time":"11:15","day":2,"lens":"未登记镜头"})
	photos[40].file="missing.png"
	selected=photos.back().file
	panel.size=Vector2(1216,672)
	await show_sheet()
	check(sheet.partner==-1 and sheet.rows.size()==60 and sheet.strip.get_global_rect().has_point(center(sheet.rows[59])),"legacy selection scrolled into view at 1280x720")
	var frame=sheet.rows[59]
	check(Album.Registry.INDEX.get_string_size(frame.stamp,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+Album.Registry.BODY.get_string_size(frame.lens,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x<=frame.size.x-22,"received-frame stamp and lens fit")
	check(sheet.previews[54].texture!=null,"scrolling prioritizes visible negatives")
	for i in 62: await process_frame
	check(sheet.reads==60 and not sheet.is_processing(),"one decode per frame in a full roll, then idle")
	sheet.select(40)
	check(sheet.unavailable.visible and not sheet.compare.visible and not sheet.enlarge.visible,"missing file cannot be enlarged or registered")
	print("ALBUM_LOUPE checks=",checks," failures=",failures)
	quit(1 if failures else 0)
