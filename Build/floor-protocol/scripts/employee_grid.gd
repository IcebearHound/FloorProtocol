extends Control

var game: Node
var cells=[]

func use_uniform():
	game.custom_skin=false
	game.select_post(game.selected_role)
	game.save_settings()
	var entries=game.cast.employees()
	for i in cells.size(): cells[i].button_pressed=entries[i].key==game.selected_skin

const ATLAS="res://assets/textures/staff-grid.png"

func _ready():
	var entries=game.cast.employees()
	var sheet=load(ATLAS) if ResourceLoader.exists(ATLAS) else null
	for i in range(81):
		var entry=entries[i]
		var button=Button.new()
		button.position=Vector2(378+(i%9)*76,112+int(i/9)*76)
		button.size=Vector2(70,70)
		button.tooltip_text=entry.label
		button.focus_mode=Control.FOCUS_ALL
		button.toggle_mode=true
		button.button_pressed=entry.key==game.selected_skin
		if sheet:
			var texture=AtlasTexture.new()
			texture.atlas=sheet
			texture.region=Rect2((i%9)*108,int(i/9)*108,108,108)
			button.icon=texture
			button.expand_icon=true
		else: button.text="%02d" % (i+1)
		button.pressed.connect(func():
			game.custom_skin=true
			game.selected_skin=entry.key
			game.save_settings()
			for j in range(cells.size()): cells[j].button_pressed=j==i
		)
		add_child(button)
		cells.append(button)
