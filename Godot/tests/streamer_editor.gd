extends "res://tests/sockets.gd"

# Place a shop part by ray-casting against the displayed organ, change
# the supporting anatomy, then re-open the serialized genome unchanged.
var args=OS.get_cmdline_user_args()
const Samples=preload("res://tests/streamers.gd")

func _ready():
    if not Wild.test_run:
        get_tree().quit(2)
        return
    graphics=DisplayServer.get_name()!="headless"
    var gen=Samples.new()
    var count=0
    for key in Samples.EXTRAS:
        if graphics and key not in args and "all" not in args:continue
        var g=gen.genome(key)
        var region=gen.region(key)
        var tail=region=="tailtip"
        e=Editor.new()
        add_child(e)
        e.setup({"model":g,"name":"Floodplain","owned":Wild.book.defaultParts,"dna":511},6,"Details")
        e.s.stopped=true
        achieved.clear()
        stored.clear()
        var cams=["Tail","Side","Whole"] if tail else ["Side","Whole"]
        for cam in cams:
            e.s.show_angle(cam)
            await capture(key+"-"+cam)
            surface_hit([region])
            if achieved.has(region):break
        if not achieved.has(region):
            push_error("No visible surface for "+key)
            get_tree().quit(1)
            return
        var kind="feather" if tail else "gems" if region=="dorsal" else "barbs"
        e.mirror=true
        e.place_detail(kind,achieved[region])
        e.w.selected.size=.347 if tail else .296
        e.w.selected.tilt=-.377
        e.changed()
        await capture(key+"-mounted")
        var a=e.s.actor
        var k=e.w.picked
        var hit=a.bound(a.r.mounts[k][0].origin,a.r.anchors[k][0])
        var error=hit.distance_to(stored[region][1])
        print(key,"   hit error ",error,"   ",a.r.anchors[k])
        assert(error<.0071)
        var start:Vector3=a.r.mounts[k][0].origin
        e.w.start()
        if tail:
            e.change_held("tipTurn",.691)
            e.change_held("fanSize",1.31)
        else:e.change_held("backSize",1.338)
        e.end_edit()
        await capture(key+"-changed")
        var b=e.s.actor
        assert(b.r.mounts[k].size()==2)
        var final:Vector3=b.r.mounts[k][0].origin
        assert(final.distance_to(start)>.001)
        var saved=Design.clean(JSON.parse_string(JSON.stringify(e.w.draft)))
        assert(saved.decorations.size()==1)
        assert(saved.decorations[0].site.key=="regalia_"+key)
        var compact=Samples.Sculpt.new().rig_only(saved,2)
        for side in 2:
            assert(compact.mounts[k][side].origin.distance_to(b.r.mounts[k][side].origin)<.0001)
        e.free()
        count+=1
    gen.free()
    print("Streamer mounts verified in workshop ",count)
    get_tree().quit(0)
