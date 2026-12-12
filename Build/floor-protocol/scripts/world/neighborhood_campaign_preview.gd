extends Node
## F6 previews the same controller and loading package as the playable game.
func _ready():
	var game=load("res://scenes/main.tscn").instantiate(); add_child(game)
	await get_tree().process_frame; await get_tree().process_frame
	game.campaign.model.save_path="user://campaign-huaiyin-v6-preview.json"
	await game.campaign_loading.begin(false)
