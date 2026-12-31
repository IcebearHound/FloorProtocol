extends RefCounted
## Minimal rolling-save envelope. Use the live passenger and train generators
## so these tests exercise the same records as a resumed transfer.
const Rail=preload("res://scripts/subway.gd")

static func floor_state() -> Dictionary:
	return {"campaign_mode":true,"seed":703,"elapsed":24.,"remaining":876.,"rules":[],"monsters":[],"containers":{}}

static func arrival() -> Dictionary:
	var m={"stage":"arriving","cycle":1,"at":24.,"inspected":{},"verified":{},"rejected":0,"result_reason":""}
	var rng=RandomNumberGenerator.new()
	rng.seed=703
	var train={"game":{"state":{"metro":m,"code":521},"rng":rng},"truth":{}}
	Rail.Pulse.create(train,[1])
	m.facts=Rail.service(m,rng)
	return m
