extends RefCounted
## A task page presents a single live action; opening details never changes tracking.
var expanded=false
var scope=""

func reset():
	expanded=false; scope=""

func action(apps,parent: Control,title: String,callback: Callable,icon: String,primary: bool) -> Button:
	var button: Button=apps.action(parent,title,callback,icon)
	if primary:
		button.theme_type_variation="PhonePrimary"
		button.name="NextAction"
	return button

func details(apps,current_scope: String,can_switch: bool) -> VBoxContainer:
	if scope!=current_scope: reset(); scope=current_scope
	var root: Control=apps.c.panel_body
	var content=VBoxContainer.new()
	content.name="TaskSheetDetails"
	content.add_theme_constant_override("separation",10)
	var caption="切换追踪 / 详情" if can_switch else "查看详情"
	var toggle: Button=apps.action(root,caption,func(): pass,"records")
	toggle.name="TaskSheetToggle"; toggle.toggle_mode=true
	toggle.set_pressed_no_signal(expanded)
	toggle.toggled.connect(func(open):
		expanded=open; content.visible=open
		toggle.text="收起详情" if open else caption)
	root.add_child(content); content.visible=expanded
	if expanded: toggle.text="收起详情"
	return content
