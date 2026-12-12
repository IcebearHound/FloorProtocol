extends "res://scripts/campaign/loading_screen.gd"
## An offline generator can block on a resource read. Keep the actual
## assembly and sensor contracts, not the player's worker scheduling.
func request_resources(paths: Array,start: int) -> Error:
	for index in range(start,mini(paths.size(),start+RESOURCE_CONCURRENCY)):
		var asset: String=paths[index]
		if resources.has(asset): continue
		var resource=ResourceLoader.load(asset)
		if resource==null: return ERR_CANT_OPEN
		resources[asset]=resource
	return OK
