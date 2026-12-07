class_name AstraCoastalNetwork
extends RefCounted
## Independent half-day logistics. Each recovered cell consumes regional salvage.
const WEATHERS := ["limpo", "tempestade", "limpo", "anomalia", "neblina", "limpo"]


static func phase() -> int:
	return (Game.day-1)*2 + int(Game.hour/12.0)


static func simulate(city: String) -> Dictionary:
	var region := Game.region_state(city)
	var now := phase()
	if not region.has("consorcio"):
		region.consorcio = {"turn":0, "salvage":18, "cells":2, "trust":0, "research":0}
	var network: Dictionary = region.consorcio
	var elapsed := maxi(0,now-int(network.turn))
	var converted := mini(elapsed, int(network.salvage)/2)
	network.salvage = int(network.salvage)-converted*2
	network.cells = int(network.cells)+converted
	network.research = int(network.research)+converted
	network.turn = maxi(now,int(network.turn))
	return network


static func weather(city: String) -> String:
	return WEATHERS[(phase() + (2 if city=="maceio" else 0)) % WEATHERS.size()]


static func trade(city: String) -> bool:
	var n := simulate(city)
	var inv := Game.inventory
	if int(n.cells) <= 0 or not inv.has("sucata"):
		return false
	# Receipt first ensures a full backpack never loses payment.
	if inv.add("bateria",1) != 0:
		return false
	inv.remove("sucata",1)
	n.cells = int(n.cells)-1
	n.salvage = int(n.salvage)+1
	n.trust = mini(6,int(n.trust)+1)
	return true
