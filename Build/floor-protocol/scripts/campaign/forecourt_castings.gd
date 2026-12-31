extends RefCounted
## Ticket-local fixtures. Each row owns its CPU-only SurfaceTools. Neither
## the scene tree nor shared materials go to a worker; bake/attach, fonts
## and optional coachwork stay on the loading thread.
const Yard=preload("res://scripts/campaign/forecourt_yard.gd")
const Clock=preload("res://scripts/campaign/forecourt_clock.gd")
const Desk=preload("res://scripts/campaign/forecourt_dispatch.gd")
const Iron=preload("res://scripts/campaign/forecourt_iron.gd")
const Kit=preload("res://scripts/campaign/forecourt_garage.gd")
const Supplies=preload("res://scripts/campaign/forecourt_supply.gd")
const Delivery=preload("res://scripts/campaign/delivery_bodies.gd")
const Stock=preload("res://scripts/campaign/street_coachwork.gd")
const Car=preload("res://scripts/campaign/parked_saloons.gd")
var inspection=Yard.Fittings.new()
var drains=preload("res://scripts/campaign/forecourt_apron.gd").new()
var canopy=preload("res://scripts/campaign/forecourt_soffit.gd").new()
var clock=Clock.Press.new()
var phone=Desk.Phone.new()
var battery=Iron.new()
var cabinet=Iron.new()
var handle=Iron.new()
var bags=Kit.new()
var hose=Kit.new()
var service=Kit.new()
var seats=preload("res://scripts/campaign/forecourt_waiting.gd").new()
var air=Supplies.new()
var fixture=Supplies.new()
var cycle=preload("res://scripts/campaign/forecourt_bicycle.gd").new()
var full=Supplies.new()
var empty=Supplies.new()
var van=Delivery.new()
var hubs=Delivery.new()
var shell=Car.new()
var trim=Car.new()
var taxi=Car.new()
var bright=Car.new()
var line
var gear: Dictionary
var feet: Vector3

func read_saloon():
	line=Stock.new()
	feet=line.footprint() if line.scene else Vector3(.69,Car.REAR,Car.FRONT)

func read_running_gear():
	gear=Delivery.running_gear()

func jobs() -> Array:
	var dairy=[van.cab,van.refrigerator]
	var saloons=[]
	var puncture=[]
	if gear.is_empty(): dairy.append(van.wheels.bind(hubs))
	dairy.append(hubs.near_cab.bind(not gear.is_empty()))
	if not line.scene:
		saloons=[shell.shell,shell.cabin,shell.wheels.bind(trim),trim.fittings]
		puncture=[taxi.shell,taxi.cabin,taxi.wheels.bind(bright,true),bright.fittings]
	puncture.append(bright.contact_patch.bind(true,feet))
	var hub=Stock.HUB if line.scene else Vector3(.692,.265,Car.FRONT)
	var rows=[dairy,[canopy.raceways,canopy.drains],[seats.rest_stop],
		[drains.grate.bind(Vector3(-108.405,0,16.97),1.24,26),drains.annex],
		[cycle.assemble],[air.air_cart],[fixture.protect],[inspection.service],
		[phone.body],[clock.housing],[bags.luggage],[hose.hose],
		[service.taximeter,service.missing_wheel.bind(hub,feet.y)],
		[battery.crate],[cabinet.switch_box,handle.pull_handle],
		[empty.crate.bind(Vector3.ZERO,false),full.crate.bind(Vector3.ZERO,true)]]
	if not saloons.is_empty(): rows.push_front(saloons)
	rows.push_front(puncture)
	return rows

static func form(index: int,rows: Array):
	for stamp in rows[index]: stamp.call()
