extends "res://tests/pilot.gd"

# Matched casts of the actual selection screen at alternative viewpoints.
const VIEWS={
    "foothill":[-12.25,9.71,-2.802,.36,.091,36.,.046],
    "willow":[-14.12,8.94,-2.974,.326,.092,34.,.046],
    "bed":[-14.81,9.81,-2.871,.344,.082,37.,.046],
    "cairn":[-14.13,11.04,-2.763,.36,.071,36.,.043],
    "lake":[-13.81,12.31,-3.117,.372,.118,34.,.051],
    "root":[-11.94,1.61,2.584,.35,.089,36.,.045],
    "rock":[-12.35,-.86,2.421,.343,.071,36.,.047],
    "water":[-13.12,1.61,-2.967,.372,.09,36.,.039],
    "pearl":[-13.12,1.61,-2.873,.32,.052,34.,.054],
    "rush":[-13.12,1.61,-2.695,.36,.078,32.,.071],
    "rushes":[-16.27,9.32,-2.729,.35,.123,38.,.047],
    "dusk":[-13.12,1.61,-2.774,.319,.075,29.,.056],
    "dun":[-13.12,1.61,-2.886,.294,.112,32.,.042],
    "rapids":[-7.8,-6.87,2.91,.648,.096,39.,.054],
    "fern":[26.53,15.971,-2.751,.331,.082,35.,.041],
    "mist":[22.91,14.34,-.671,.692,.093,34.,.052],
    "burn":[27.97,12.931,-2.742,.372,.088,31.,.048],
}
func flight():
    await entered_world
    manual_mode=true
    var args=OS.get_cmdline_user_args()
    var label="choice"
    if not choosing:offer_founders(1,true)
    for x in args:
        if x.begins_with("tag="):label=x.trim_prefix("tag=")
        if x in choosing.Kin:choosing.choose(x)
    for k in VIEWS:
        if k not in args and "all" not in args:continue
        var l=VIEWS[k]
        var p=Vector2(l[0],l[1])
        w.settle(p)
        choosing.bearing=l[2]
        w.day=l[3]
        view.cam.portrait_pitch=l[4]
        view.cam.portrait_lens=l[5]
        view.cam.portrait_blur=l[6]
        w.clock=.19
        choosing.clock=.0
        choosing.update(.04,true)
        print("View ",k," ",view.cam.global_position," to ",view.cam.target)
        await snap(label+"-"+k)
    await shutdown_test()

