extends "res://ui/ink.gd"
# Practice uses the ordinary call, air and navigation cues. A trial
# deliberately has no journal, DNA awards, map or shipment of saves.
var field=preload("res://ui/field_hud.gd").new()
const Meter=preload("res://ui/dive_meter.gd")
var w
var view={}

func _draw():
    begin()
    if w and w.dive.active:Meter.paint(self,field)

