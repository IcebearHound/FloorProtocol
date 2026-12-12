extends "res://scripts/campaign/campaign_state.gd"
## Disposable startup state must never write a real campaign save.
var save_attempts=0
func save_game(_path: String="") -> bool:
	save_attempts+=1
	return false
