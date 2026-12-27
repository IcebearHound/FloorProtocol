extends Control
## Only the owner opens this panel, after a deliberate edit gesture. Keep
## focus, selection, validation and all submission actions on the real field.
signal closed
const LT=101
const RT=102
const ARROWS={JOY_BUTTON_DPAD_UP:Vector2i.UP,JOY_BUTTON_DPAD_DOWN:Vector2i.DOWN,
	JOY_BUTTON_DPAD_LEFT:Vector2i.LEFT,JOY_BUTTON_DPAD_RIGHT:Vector2i.RIGHT}
const LETTERS=["1234567890","qwertyuiop","asdfghjkl.","zxcvbnm :-"]
const MARKS=[".,:;!?@#&%","-_/+=*~$^|","()[]{}<>\\'","，。！？、：；…“”"]
const ADDRESS=["1","2","3",".","4","5","6",":","7","8","9","-",".com","0",".cn","完成"]
const PHRASES=["收到","等一下","跟我走","我在这里","先别开门","有人吗？","快回来","小心","需要帮忙","我去拿","谢谢","没事","一楼","门口","车站","医院"]
const NAMES=["林","陈","李","周","许","苏","沈","吴","安","宁","小","川","月","晓","雨","橙"]
const PLACES=["回家","医院","公寓","保安亭","快递站","便利店","餐馆","洗衣店","公交站","设备间","花园","加油站","水塔","宠物","披萨","旧宅"]
const Ink=preload("res://scripts/registry_skin.gd")
const Caps=preload("res://scripts/pad_caps.gd")
const FACE=preload("res://assets/dispatch_pad/field_remote.png")
const PAPER=Color("ede1ce")
const GLOW=Color("ffbf79")
const GREEN=Color("9ae0c7")
# Source pixels of the five wells on each row of the 1536 x 1024 remote.
const SEAMS=[58,350,636,919,1196,1478]
const WIDTHS={3:532.,4:800.,10:800.}
const TOP=Rect2(0,42,1536,330)
const BOTTOM=Rect2(0,775,1536,204)
const BUTTONS={"A":JOY_BUTTON_A,"X":JOY_BUTTON_X,"Y":JOY_BUTTON_Y,"B":JOY_BUTTON_B,
	"LB":JOY_BUTTON_LEFT_SHOULDER,"RB":JOY_BUTTON_RIGHT_SHOULDER,"L3":JOY_BUTTON_LEFT_STICK,"LT":LT,"RT":RT}

var opened=false
var _field: LineEdit
var _original=""
var _caret=0
var _selection=Vector2i(-1,-1)
var _secret=false
var _title=""
var _pages=[]
var _page=0
var _keys=[]
var _columns=0
var _choice=0
var _upper=false
var _held={}
var _repeat=-1
var _next_time=0
var _axis=Vector2i.ZERO
var _neutral=false
var _bounds=Rect2()

func _ready():
	mouse_filter=MOUSE_FILTER_IGNORE
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	focus_mode=FOCUS_NONE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()
	get_window().focus_exited.connect(close)

func _eligible(target: LineEdit) -> bool:
	return is_instance_valid(target) and not target.is_queued_for_deletion() and target.is_visible_in_tree() and target.editable and target.has_focus() and target.get_viewport()==get_viewport()

func open(target: LineEdit) -> bool:
	if not _eligible(target) or target.has_ime_text(): return false
	if opened: return target==_field
	_field=target
	_secret=target.secret
	# Never snapshot a passcode, including a partially entered one.
	if not _secret: _original=target.text
	_caret=target.caret_column
	_selection=Vector2i(target.get_selection_from_column(),target.get_selection_to_column()) if target.has_selection() else Vector2i(-1,-1)
	var kind=target.virtual_keyboard_type
	if target.name==&"PhonePasscode" or (_secret and target.max_length==6):
		_title="六位密码"; _pages=["数字"]
	elif _secret:
		_title="密码"; _pages=["字母","符号"]
	elif target.name==&"JuxinTransferAmount" or kind==LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL:
		_title="金额"; _pages=["金额"]
	elif kind==LineEdit.KEYBOARD_TYPE_NUMBER:
		_title="数字"; _pages=["数字"]
	elif target.name in [&"NetworkAddress",&"NetworkPublicAddress"] or kind==LineEdit.KEYBOARD_TYPE_URL:
		_title="联机地址"; _pages=["地址","字母","符号"]
	elif target.name in [&"EmployeeName",&"CharacterName",&"NetworkName"]:
		_title="姓名"; _pages=["字母","汉字","符号"]
	elif target.name==&"MapPlaceQuery":
		_title="搜索地点"; _pages=["地点","字母","符号"]
	else:
		_title="输入"; _pages=["字母","速语","符号"]
	_page=0; _upper=false; _neutral=false
	_field.focus_exited.connect(close)
	_field.tree_exiting.connect(close)
	_field.visibility_changed.connect(_check)
	_field.text_changed.connect(_changed)
	opened=true
	_bounds=_field.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,_field.size)
	_layout()
	show()
	return true

func close():
	if not opened: return
	opened=false
	if is_instance_valid(_field):
		_field.focus_exited.disconnect(close)
		_field.tree_exiting.disconnect(close)
		_field.visibility_changed.disconnect(_check)
		_field.text_changed.disconnect(_changed)
	_field=null; _original=""
	_held.clear(); _repeat=-1; _axis=Vector2i.ZERO
	hide()
	closed.emit()

func _check() -> bool:
	if opened and (not _eligible(_field) or _field.secret!=_secret): close()
	return opened

func _changed(_value: String):
	queue_redraw()

func _cancel():
	if _secret:
		if not _field.text.is_empty(): _field.clear()
	else:
		var changed=_field.text!=_original
		if changed: _field.text=_original
		_field.deselect()
		_field.caret_column=_caret
		if _selection.x>=0: _field.select(_selection.x,_selection.y)
		if changed: _field.text_changed.emit(_field.text)
	close()

func _layout():
	_choice=0
	_columns=4
	match _pages[_page]:
		"数字","金额":
			_columns=3
			_keys=["1","2","3","4","5","6","7","8","9","." if _pages[_page]=="金额" else "删除","0","完成"]
		"地址": _keys=ADDRESS
		"速语": _keys=PHRASES
		"汉字": _keys=NAMES
		"地点": _keys=PLACES
		_:
			_columns=10; _keys=[]
			for row in (LETTERS if _pages[_page]=="字母" else MARKS):
				for ch in row: _keys.append(ch)
	queue_redraw()

func _insert(value: String):
	# delete_text schedules the normal deferred change signal. Plain
	# insert_text_at_caret enforces max_length but does not emit that signal.
	var selection=_field.has_selection()
	if selection:
		var start=_field.get_selection_from_column()
		var end=_field.get_selection_to_column()
		_field.deselect()
		_field.delete_text(start,end)
		_field.caret_column=start
	if value.is_empty():
		if not selection: _field.delete_char_at_caret()
		return
	var field=_field
	var length=field.text.length()
	field.insert_text_at_caret(value)
	if not selection and is_instance_valid(field) and field.text.length()!=length:
		field.text_changed.emit(field.text)

func _step(button: int):
	if button in ARROWS:
		_move(ARROWS[button])
	elif button==JOY_BUTTON_X:
		_insert("")
	else:
		var left=button==JOY_BUTTON_LEFT_SHOULDER
		var pos=_field.caret_column
		if _field.has_selection():
			pos=_field.get_selection_from_column() if left else _field.get_selection_to_column()
			_field.deselect()
		elif left and pos>0: pos=_field.get_previous_composite_character_column(pos)
		elif not left and pos<_field.text.length(): pos=_field.get_next_composite_character_column(pos)
		_field.caret_column=pos

func edge(button: int,pressed: bool):
	if not _check() or _held.has(button)==pressed: return
	if button not in ARROWS: queue_redraw()
	if not pressed:
		_held.erase(button)
		if button==_repeat: _repeat=-1
		return
	_held[button]=true
	if button in ARROWS or button in [JOY_BUTTON_X,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER]:
		_repeat=button; _next_time=Time.get_ticks_msec()+380
		_step(button)
		return
	match button:
		JOY_BUTTON_A:
			var key=_keys[_choice]
			if key=="完成": close()
			elif key=="删除": _insert("")
			else: _insert(key.to_upper() if _upper and _pages[_page]=="字母" else key)
		JOY_BUTTON_B: _cancel()
		JOY_BUTTON_Y:
			if _pages.size()>1:
				_page=(_page+1)%_pages.size(); _layout()
		LT:
			if _pages[_page]=="字母":
				_upper=not _upper
		JOY_BUTTON_LEFT_STICK:
			if not _secret: _field.select_all()
		JOY_BUTTON_START,RT: close()

func _move(by: Vector2i):
	var col=posmod(_choice%_columns+by.x,_columns)
	var row=posmod(_choice/_columns+by.y,4)
	_choice=row*_columns+col
	queue_redraw()

func aim(raw: Vector2):
	if not _check(): return
	var rect=_field.get_global_transform_with_canvas()*Rect2(Vector2.ZERO,_field.size)
	if rect!=_bounds: _bounds=rect; queue_redraw()
	var now=Time.get_ticks_msec()
	if _repeat>=0:
		if now>=_next_time:
			_next_time=now+95
			_step(_repeat)
		return
	if raw.length()<.32:
		_neutral=true; _axis=Vector2i.ZERO
		return
	if not _neutral or raw.length()<.60: return
	var axis=Vector2i(int(signf(raw.x)),0) if absf(raw.x)>absf(raw.y) else Vector2i(0,int(signf(raw.y)))
	if _axis!=Vector2i.ZERO and _axis!=axis and raw.dot(Vector2(_axis))>.35 and absf(absf(raw.x)-absf(raw.y))<.16:
		axis=_axis
	if axis==_axis and now<_next_time: return
	_next_time=now+(98 if axis==_axis else 355)
	_axis=axis
	_move(axis)

func _text(at: Vector2,value: String,px: int,color: Color,font: Font=Ink.BODY):
	var w=font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	draw_string(font,(at+Vector2(-w,font.get_ascent(px)-font.get_descent(px))*.5).round(),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func _dock() -> Rect2:
	# Pages of the same editor share one chassis, even across 4 / 10 columns.
	var board=Vector2(WIDTHS[_columns],398.)
	var above=_bounds.position.y
	var below=size.y-_bounds.end.y
	var zoom=clampf(minf((size.x-32)/board.x,(maxf(above,below)-24)/board.y),.1,1.)
	var x=clampf(_bounds.get_center().x-board.x*zoom*.5,16.,size.x-board.x*zoom-16.)
	var y=14. if above>below else size.y-board.y*zoom-14.
	return Rect2(Vector2(x,y).round(),board*zoom)

# Extend the flat centre only. Keep the brass screws, bezel and switch
# shoulders circular on the short keypad and on the wide address keys.
func _strip(dst: Rect2,src: Rect2,lip: float=160.,edge: float=48.,tint: Color=Color.WHITE):
	draw_texture_rect_region(FACE,Rect2(dst.position,Vector2(edge,dst.size.y)),Rect2(src.position,Vector2(lip,src.size.y)),tint)
	draw_texture_rect_region(FACE,dst.grow_individual(-edge,0,-edge,0),src.grow_individual(-lip,0,-lip,0),tint)
	draw_texture_rect_region(FACE,Rect2(dst.end.x-edge,dst.position.y,edge,dst.size.y),Rect2(src.end.x-lip,src.position.y,lip,src.size.y),tint)

func _well(i: int,stride: float) -> Rect2:
	return Rect2(20+i%_columns*stride,100+i/_columns*59,stride,59)

func _case(width: float,stride: float):
	_strip(Rect2(0,342,width,62),BOTTOM,160,48,Color("00000088"))
	_strip(Rect2(0,0,width,100),TOP)
	_strip(Rect2(0,336,width,62),BOTTOM)
	for y in [100,218]:
		draw_texture_rect_region(FACE,Rect2(0,y,20,118),Rect2(0,372,58,403))
		draw_texture_rect_region(FACE,Rect2(width-20,y,20,118),Rect2(1478,372,58,403))
	# Keep all the atlas regions together in the canvas batch.
	for i in _keys.size():
		var col=(i+2*(i/_columns))%5
		var lower=(i/_columns+(i%_columns)/5)%2
		var src=Rect2(SEAMS[col],571 if lower else 372,SEAMS[col+1]-SEAMS[col],204 if lower else 199)
		var dst=_well(i,stride)
		if i==_choice and _held.has(JOY_BUTTON_A):
			# The upper lip travels down into the well; the rail stays put.
			draw_texture_rect_region(FACE,Rect2(dst.position,Vector2(stride,2)),Rect2(src.position,Vector2(src.size.x,6)))
			dst.position.y+=2; dst.size.y-=2; src.size.y-=7
		if _columns==10: draw_texture_rect_region(FACE,dst,src)
		else: _strip(dst,src,40,12)

func _guide(at: Vector2,button: String,caption: String,ink: Color):
	var pair=button=="LB"
	var x=roundf(at.x-(51. if pair else 35.))
	for token in (["LB","RB"] if pair else [button]):
		Caps.glyph(self,Rect2(x,at.y-14,28,28),token,ink,_held.has(BUTTONS[token]))
		x+=32.
	_text(Vector2(x+20,at.y),caption,18,ink)

func _screen(width: float):
	for y in range(36,80,3):
		draw_line(Vector2(42,y),Vector2(width-42,y),Color(GLOW,.055))
	_text(Vector2(60+12*_title.length(),56),_title,24,GLOW)
	if _pages.size()>1:
		var first=width*.5-37*_pages.size()+76
		_guide(Vector2(first-86,56),"Y","换页",PAPER)
		for i in _pages.size():
			var x=first+74*i
			_text(Vector2(x,55),_pages[i],19,GREEN if i==_page else Color("c6bba8"))
			if i==_page: draw_rect(Rect2(x-21,71,42,3),GREEN)
	elif not _secret:
		_guide(Vector2(width*.5,56),"LB","光标",PAPER)
	# The actual LineEdit remains the only text preview, including for PINs.
	var length=_field.text.length()
	if _secret and _columns==3:
		for i in 6:
			draw_circle(Vector2(width-202+i*26,57),6.,GREEN if i<length else PAPER,i<length,-1. if i<length else 1.5,true)
	else:
		var count=str(length)
		if _field.max_length>0: count+=" / "+str(_field.max_length)
		draw_string(Ink.INDEX,Vector2(width-189,65),count,HORIZONTAL_ALIGNMENT_RIGHT,130,20,GLOW)

func _legend(i: int,key: String,slot: Rect2):
	var hot=i==_choice
	var down=hot and _held.has(JOY_BUTTON_A)
	var face=slot.grow_individual(-8,-8,-8,-11)
	var ink=PAPER
	if key in ["完成","删除"]:
		ink=GREEN if key=="完成" else Ink.RED
		if not hot: draw_rect(face,Color(ink,.11))
	elif key in [" ",".com",".cn"] or (_pages[_page]=="地址" and i%4==3):
		ink=GREEN
	if hot:
		if down: face.position.y+=2
		draw_rect(face,Color(GLOW,.87 if down else .13))
		draw_rect(face,GLOW,false,2.)
		var bar=minf(44.,face.size.x*.48)
		draw_rect(Rect2(face.get_center().x-bar*.5,face.position.y-2,bar,4),GLOW)
		ink=Ink.BASE if down else GLOW
	var label="空格" if key==" " else key.to_upper() if _upper and _pages[_page]=="字母" else key
	var latin=label.unicode_at(0)<128
	var px=(27 if label.length()==1 else 23) if latin else (23 if label.length()==1 else 20)
	_text(face.get_center()-Vector2.DOWN,label,px,ink,Ink.INDEX if latin else Ink.BODY)

func _footer(width: float):
	var action=_keys[_choice] if _keys[_choice] in ["完成","删除"] else "输入"
	var hints=[["A",action],["X","退格"]]
	if _pages[_page]=="字母": hints.append(["LT","abc" if _upper else "ABC"])
	if _columns!=3: hints.append(["LB","光标"])
	if not _secret: hints.append(["L3","全选"])
	hints.append(["B","清空" if _secret else "取消"])
	hints.append(["RT","完成"])
	# Reserve a second glyph width in the cursor slot only.
	var pitch=(width-88.-(32. if _columns!=3 else 0.))/hints.size()
	var x=44.
	for hint in hints:
		var span=pitch+32. if hint[0]=="LB" else pitch
		var ink=GLOW if hint[0]=="A" else GREEN if hint[0]=="RT" else PAPER
		_guide(Vector2(x+span*.5,363),hint[0],hint[1],ink)
		x+=span

func _draw():
	if not opened or not is_instance_valid(_field) or size.x<=32 or size.y<=24: return
	var dock=_dock()
	var width=WIDTHS[_columns]
	var stride=(width-40.)/_columns
	draw_set_transform(dock.position,0.,Vector2.ONE*(dock.size.x/width))
	_case(width,stride)
	_screen(width)
	for i in _keys.size(): _legend(i,_keys[i],_well(i,stride))
	_footer(width)
