extends RefCounted
## Credential changes require the current PIN. Drafts never touch stored values.
var lock
var phase="overview"
var operation=""
var notice=""
func reset():
	if lock and lock.scan_context=="security": lock.cancel_scan()
	phase="overview"; operation=""; notice=""
func refresh(): lock.phone.open("settings",false)
func finish(text: String):
	reset(); notice=text; refresh()
func begin(value: String):
	reset(); operation=value; phase="authenticate"; refresh()
func cancel(): reset(); refresh()
func page():
	var phone=lock.phone; var s=phone.settings; var a=phone.apps; var p=phone.c.panel_body
	match phase:
		"overview":
			if not lock.configured:
				s.value_row(s.group(),"设备密码","未启用")
				s.link(s.group(),"创建六位密码","",lock.enroll)
				s.note("启用后，每次打开手机都需要解锁。设置密码后可选录入游戏角色的人脸。")
				return
			var status=s.group(); s.value_row(status,"设备密码","已设置 · 六位数字")
			s.value_row(status,"人脸识别","已录入" if lock.has_face() else "未录入")
			var actions=s.group()
			s.link(actions,"更改密码","",begin.bind("pin"))
			s.link(actions,"重新录入人脸" if lock.has_face() else "录入人脸","",begin.bind("face"))
			if lock.has_face(): s.link(actions,"删除人脸","",begin.bind("delete"))
			s.note("密码用于解锁手机。人脸识别可随时录入或删除；未录入时使用密码解锁。")
			if not notice.is_empty(): s.text(p,notice,16,s.BLUE)
		"authenticate","new":
			var title="输入当前密码" if phase=="authenticate" else "输入新密码"
			s.text(p,title,24); s.note("请输入六位数字。")
			lock.build_pin_pad(p,submit); a.action(p,"取消",cancel)
		"delete":
			a.card(p,"删除人脸？","删除后，手机将使用密码解锁。可以随时重新录入。")
			a.action(p,"确认删除人脸",confirm_delete); a.action(p,"取消",cancel)
		"face":
			s.note("围绕人脸中心移动鼠标一圈即可录入，框内框外均可。")
			lock.scan_context="security"; lock.face_preview()
			lock.message=a.text(p,"围绕人脸中心移动鼠标一圈",15,a.MUTED)
			a.action(p,"开始录入",lock.start_recording); a.action(p,"取消",cancel)
func submit():
	if not is_instance_valid(lock.field) or lock.field.is_queued_for_deletion(): return
	var value=lock.field.text
	if value.length()!=6: lock.show_error("请输入六位数字。"); return
	if phase=="authenticate":
		if not lock.verify_pin(value): lock.show_error("当前密码错误，请重试。"); lock.set_pin_text(""); return
		phase="new" if operation=="pin" else "face" if operation=="face" else "delete"; refresh(); lock.phone.c.game.sound.ui("confirm"); return
	if phase!="new": return
	if not lock.change_pin(value): lock.show_error("密码保存失败，请重试。"); return
	finish("密码已更改"); lock.phone.c.game.sound.ui("success")
func confirm_delete():
	if phase!="delete" or operation!="delete": return
	if not lock.delete_face(): finish("人脸删除失败，请重试。"); lock.phone.c.game.sound.ui("error"); return
	finish("人脸已删除，下次请使用密码解锁"); lock.phone.c.game.sound.ui("success")
