extends "res://dev/build_startup_scene.gd"
## Record the actual cache consumption at the production static capture
## signal, before the stock partitioning code runs its own scene parity test.
const Offline=preload("res://scripts/campaign/offline_preparation.gd")

func capture(map: Node3D):
	var expected=Offline.required_steps()
	if not Offline.available() or Offline.data.steps.keys()!=expected or Offline.hits!=expected.size() or Offline.misses!=0:
		push_error("Startup did not consume every prepared static step: hits=%s misses=%s expected=%s"%[Offline.hits,Offline.misses,expected.size()])
		bake_game.campaign_loading.cancel()
		return
	print("OFFLINE_WORLD_CONSUMED renderer=",RenderingServer.get_current_rendering_method()," hits=",Offline.hits," expected=",expected.size()," misses=0")
	super.capture(map)
