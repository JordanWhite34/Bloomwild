extends Node3D
# Validate the survey grid, cloud height bounds, weather presets and
# continuity without a GPU. A graphical run also checks texture binding.
const Climate=preload("res://world/climate.gd")
const Atmosphere=preload("res://world/orographic.gd")
var checks=0
var failed=0
func test(value:bool,note:String):
    checks+=1
    if value:return
    failed+=1
    if failed<=10:push_error(note)

func state(c:Climate)->Array:
    var layer=c.layer
    var names=["pressure","front","storm","drift","daylight","light_axis","night","dusk","burst","cloaking"]
    var values=[]
    for item in names:values.append(layer.beam.get_shader_parameter(item))
    return values

func inspect(c:Climate):
    var bytes=FileAccess.get_file_as_bytes("res://art/highlands/stratus.dat")
    var decoded=bytes.decompress(201*201*4,FileAccess.COMPRESSION_ZSTD)
    test(decoded.size()==201*201*4,"raw length")
    var map=Atmosphere.belts()
    test(Atmosphere.belts()==map,"belt map reused")
    test(map.get_width()==201 and map.get_height()==201,"belt map dimensions")
    test(Wild.HALF+8.==1608. and Wild.Z0+8.==1800. and 16*map.get_width()==3216.,"grid origin")
    test(Wild.N==3201 and Wild.HALF==1600. and Wild.Z0==1792.,"simulation grid")
    var wet=0
    var dry=0
    for z in 201:
        for x in 201:
            var p=Vector2(x*16.-1600.,z*16.-1792.)
            var uv=(p+Vector2(1608.,1800.))/3216.
            test((uv*201.-Vector2(.5,.5)).distance_to(Vector2(x,z))<.00004,"texel centre")
            var a=4*(201*z+x)
            test(decoded[a]<=147 and decoded[a]>=4,"ascending lower bound")
            test(decoded[a+1]<=147 and decoded[a+1]>=8,"ridge top bound")
            if decoded[a+2]>127:wet+=1
            if decoded[a+3]<80:dry+=1
    test(wet>=201 and dry>201,"habitat range")
    print("Cold basins ",wet," exposed ",dry)
    Wild.settings.quality="Performance"
    c.quality()
    test(not c.layer.visible,"no layer in Performance")
    Wild.settings.quality="Balanced"
    c.quality()
    # On the dummy renderer quality() hides the visual layer. Enable
    # its update() path for the parameter and clock tests below.
    var dummy=DisplayServer.get_name()=="headless"
    if dummy:c.layer.visible=true
    else:
        test(c.layer.visible,"Balanced restored")
        test(c.layer.beam.get_shader_parameter("catchment")==map,"correct atlas")
    for preset in ["Auto","Clear","Rain","Mist"]:
        c.preset=preset
        for region in ["coast","fen","meadow"]:
            for day in [.1,.28,.372,.481,.711,.85]:
                for cycle in [1,2,17]:
                    for motion in [false,true]:
                        Wild.settings.reduce_motion=motion
                        var t=cycle*780.+day*780.
                        c.apply(day,cycle,t,region)
                        var values=state(c)
                        var air:Vector2=values[0]
                        test(air.is_finite() and air.x>=.0 and air.x<=1. and air.y>=.0 and air.y<=8.401,"pool limits")
                        test(values[9]>=0. and values[9]<=1.421,"density limits")
                        test(values[5]==c.direction,"light linked")
                        test(is_equal_approx(values[3],t*(.441 if motion else 1.)*.937),"travel")
                        if preset=="Mist":test(air.x==1.,"mist has a cold pool")
                        if preset=="Rain":test(air.y>=7.9,"lower cloud base")
                        if motion:test(values[8]==0.,"no strobe")
                        c.photo_time=.67
                        c.apply(day,cycle,t,region)
                        test(state(c)[3]==values[3],"photo holds advection")
                        c.photo_time=-1.
                        c.apply(.234,cycle+4,t+4000.,"basalt")
                        c.apply(day,cycle,t,region)
                        test(state(c)==values,"jump and restore")
    c.preset="Auto"
    for d in [.25,.5,.75,1.]:
        c.apply(d-.000001,5,210.,"fen")
        var first=state(c)
        if d>=1.:
            c.apply(.000001,6,210.,"fen")
        else:c.apply(d+.000001,5,210.,"fen")
        var second=state(c)
        test(first[0].distance_to(second[0])<.01,"front continuity")
    # The world may be paused when increasing quality in Options.
    # Even the disabled pass needs the latest clock for the next tier.
    Wild.settings.quality="Performance"
    c.quality()
    c.apply(.381,4,1758.37,"coast")
    test(is_equal_approx(c.layer.last_drift,1758.37*.441),"hidden drift")
    Wild.settings.quality="High"
    c.quality()
    if not dummy:
        test(c.layer.beam.get_shader_parameter("catchment")==map,"High reuses atlas")
        test(c.layer.beam.get_shader_parameter("intricate"),"high detail")
        var first=state(c)
        c.apply(.381,4,1758.37,"coast")
        test(state(c)==first,"paused change restores latest weather")
    print("Atmospheric survey ",checks," checks, ",failed," failures")

func _ready():
    var c=Climate.new()
    add_child(c)
    c.setup()
    inspect(c)
    get_tree().quit(1 if failed else 0)
