extends SceneTree
## Isolated LineEdits and the public pad edges only. No game, network, IME
## or clipboard. Test failures print their labels, never field contents.
const Typist=preload("res://scripts/campaign/desk_typist.gd")
const A=JOY_BUTTON_A
const X=JOY_BUTTON_X
const Y=JOY_BUTTON_Y
const B=JOY_BUTTON_B
const LEFT=JOY_BUTTON_DPAD_LEFT
const RIGHT=JOY_BUTTON_DPAD_RIGHT
const UP=JOY_BUTTON_DPAD_UP
const DOWN=JOY_BUTTON_DPAD_DOWN
const LB=JOY_BUTTON_LEFT_SHOULDER
const RB=JOY_BUTTON_RIGHT_SHOULDER

var board=Typist.new()
var page=Control.new()
var checks=0
var failures=[]
var changes=0
var submits=0
var validations=0
var closures=0

func _initialize(): run.call_deferred()

func check(ok: bool,label: String):
	checks+=1
	if not ok: failures.append(label); push_error(label)

func tap(button: int):
	board.edge(button,true)
	board.edge(button,false)

func field(id: String,limit=0) -> LineEdit:
	var f=LineEdit.new()
	f.name=id; f.max_length=limit
	f.position=Vector2(390,220); f.size=Vector2(540,50)
	f.text_changed.connect(func(_v): changes+=1)
	f.text_submitted.connect(func(_v): submits+=1)
	page.add_child(f)
	f.grab_focus()
	return f

func sample(view: SubViewport,tag: String):
	var dock=board._dock()
	check(board._keys.size()==4*board._columns and Rect2(Vector2.ZERO,board.size).encloses(dock) and not dock.intersects(board._bounds),"keys and live field fit: "+tag)
	await process_frame
	var dir=OS.get_environment("FLOOR_PROTOCOL_QA_DIR")
	if DisplayServer.get_name()=="headless" or dir.is_empty(): return
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	check(view.get_texture().get_image().save_webp(dir.path_join("type-"+tag+".webp"),true,.96)==OK,"frame "+tag)

func run():
	var view=SubViewport.new(); view.size=Vector2i(1440,900)
	view.disable_3d=true; root.add_child(view)
	view.add_child(page); page.size=Vector2(view.size)
	var layer=CanvasLayer.new(); layer.layer=231
	view.add_child(layer); layer.add_child(board)
	board.closed.connect(func(): closures+=1)
	var address=field("NetworkAddress",300)
	await process_frame
	check(address.has_focus() and not board.opened and not board.visible,"automatic focus never opens the panel")
	address.editable=false
	check(not board.open(address),"read-only fields refuse the panel")
	address.editable=true; address.grab_focus()
	address.text="127.0.0.1"; address.caret_column=3; address.select(0,3)
	check(board.open(address) and board.visible and address.has_focus(),"explicit open keeps the real field focused")
	var dock=board._dock()
	await sample(view,"address")
	board.edge(A,true)
	await sample(view,"press")
	board.edge(A,false)
	await process_frame
	check(changes==1 and address.text=="1.0.0.1" and address.caret_column==1 and not address.has_selection(),"replace a real selection and notify once")
	tap(B)
	check(changes==2 and not board.opened and address.text=="127.0.0.1" and address.caret_column==3 and address.get_selected_text()=="127","cancel restores text, caret, selection and dependent UI")
	board.open(address)
	tap(JOY_BUTTON_LEFT_STICK); tap(X)
	await process_frame
	check(address.text.is_empty() and changes==3,"select all and erase")
	board.aim(Vector2.RIGHT); tap(A)
	board.aim(Vector2.ZERO); board.aim(Vector2.RIGHT); tap(A)
	board.aim(Vector2.ZERO); board.aim(Vector2.RIGHT); tap(A)
	tap(RIGHT); tap(A); tap(DOWN); tap(A)
	check(address.text=="123.:" and changes==8,"stick neutral gate, directions and address separators")
	tap(X); tap(X)
	tap(Y); tap(DOWN); tap(Typist.LT)
	check(board._upper and board._columns==10 and board._dock()==dock,"case and page preserve the housing and input lane")
	await sample(view,"letters")
	tap(A); tap(Typist.LT); tap(RIGHT); tap(A)
	tap(Y)
	await sample(view,"marks")
	tap(Y); tap(UP); tap(A)
	check(address.text=="123Qw.com","case, letters, wraparound and domain suffix")
	tap(LB); tap(A); tap(RB); tap(X)
	check(address.text=="123Qw.co.com","native caret movement, insertion and backspace")
	tap(Typist.RT)
	board.close()
	check(closures==2 and not board.opened and address.has_focus() and submits==0,"finish is idempotent and never joins")
	var name_field=field("EmployeeName",2)
	name_field.text="林"; name_field.caret_column=1
	board.open(name_field); tap(Y); tap(RIGHT)
	var before=changes
	board.edge(A,true); board.edge(A,true); board.edge(A,false)
	tap(A)
	check(name_field.text=="林陈" and changes==before+1,"name keys, repeated down and max length")
	tap(JOY_BUTTON_START)
	var msg=field("PhoneMessageInput",3)
	board.open(msg)
	tap(Y)
	await sample(view,"phrases")
	tap(A); tap(DOWN); tap(A)
	check(msg.text=="收到先" and msg.caret_column==3,"native partial truncation for quick replies")
	tap(X); tap(Y); tap(DOWN); tap(A)
	check(msg.text=="收到-","symbol page")
	board.close(); tap(A)
	check(msg.text=="收到-" and not board.opened and submits==0,"switching to mouse preserves a draft without sending")
	var amount=field("JuxinTransferAmount",12)
	board.open(amount)
	await sample(view,"amount")
	tap(A); tap(UP); tap(A); tap(RIGHT); tap(A); tap(RIGHT)
	await sample(view,"finish")
	tap(A)
	check(amount.text=="1.0" and not board.opened and submits==0,"decimal keypad and finish key do not transfer")
	var pin=field("PhonePasscode",6)
	pin.secret=true
	pin.text_changed.connect(func(value):
		pin.text=value
		pin.caret_column=value.length()
		if value.length()==6:
			validations+=1
			pin.hide())
	board.open(pin)
	await sample(view,"pin")
	tap(A); tap(A); board.close()
	board.open(pin)
	check(board._original.is_empty() and pin.text.length()==2,"no snapshot of partially entered secrets")
	tap(B)
	check(pin.text.is_empty() and not board.opened and validations==0,"secret cancel clears the partial code")
	board.open(pin)
	for i in 6: tap(A)
	check(validations==1 and not board.opened and submits==0,"sixth digit runs only the native validator, even when it hides the page")
	check(not board.open(pin),"a hidden field cannot reopen")
	var place=field("MapPlaceQuery")
	board.open(place); tap(A)
	check(place.text=="回家","local map keywords")
	msg.grab_focus(); tap(A)
	check(not board.opened and place.text=="回家" and not board.open(place),"focus transfer closes without editing either field")
	board.open(msg)
	view.size=Vector2i(960,600)
	msg.position.y=530
	board.aim(Vector2.ZERO)
	await process_frame
	check(board.opened and board.size==Vector2(view.size) and msg.has_focus(),"resize while editing follows the viewport")
	await sample(view,"small")
	page.hide()
	check(not board.opened and not board.visible,"parent disappearing closes the board")
	page.show(); msg.grab_focus(); board.open(msg)
	msg.editable=false; board.aim(Vector2.ZERO)
	check(not board.opened,"becoming read-only stops editing")
	msg.editable=true; msg.grab_focus(); board.open(msg)
	msg.free(); tap(A)
	check(not board.opened and submits==0,"destroyed field releases all input")
	view.free()
	print("DESK_TYPIST checks=",checks," failures=",failures)
	quit(0 if failures.is_empty() else 1)
