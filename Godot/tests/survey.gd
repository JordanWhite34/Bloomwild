extends "res://tests/living.gd"
# Poses in metres on the expanded survey. Keep the local starter grove and
# the lagoon unscaled. Yaws are camera bearings from the creature (+Z = 0).
const POINTS=[
    ["meadow",Vector2(.01,.01),.0,.371,.0,.95],["walk",Vector2(8,-11),.28,.361,-.12,1.12],
    ["entry",Wild.Continent.ENTRY,-2.967,.372,-.152,.896],
    ["glade",Vector2(-467,-304),.512,.558,-.118,1.11],
    ["coast",Vector2(-49,28)+Wild.Continent.BAY,.993,.526,-.151,1.21],
    ["hills",Vector2(278,-132),-1.373,.461,-.087,.99],
    ["fen",Vector2(180,723),-1.113,.47,-.087,1.09],
    ["volcano",Vector2(832,-168),-2.024,.364,.135,.93],
    ["summit",Vector2(-94,-628),2.356,.565,-.02,1.14],
    ["fjord",Vector2(-56,-1112),-2.387,.519,.121,1.09],
    ["offshore",Vector2(-1016,-496),-.719,.32,-.031,1.15],
    ["vents",Vector2(785,-149),-.211,.683,-.123,1.24],
    ["marsh",Vector2(216,662),-2.512,.302,-.13,1.16],
    ["shores",Vector2(64,844),-1.992,.441,-.017,1.14],
    ["bluff",Vector2(-56,590),-2.787,.634,.127,1.123],
    ["caldera",Vector2(736,-288),2.984,.434,-.119,1.179],
    ["current",Vector2(-1024,-530),.971,.439,-.016,.794],
    ["channel",Vector2(80,880),-1.271,.387,-.101,.886],
    ["reedbank",Vector2(-122,636),-2.67,.631,-.105,1.03],
    ["crossing",Vector2(155,748),-.723,.694,-.117,1.101],
    ["storm",Vector2(-48,23)+Wild.Continent.BAY,-1.832,.788,-.127,1.09],
    ["golden",Vector2(-333,89),1.153,.734,-.131,1.11],
    ["dark",Vector2(-486,-306),-.29,.901,-.018,1.13]]
func _ready():
    var args=OS.get_cmdline_user_args()
    vis=DisplayServer.get_name()!="headless"
    Wild.settings.quality="High" if "--high" in args else "Performance" if "--lite" in args else "Balanced"
    Wild.settings.depth="--sharp" not in args
    get_viewport().msaa_3d=Viewport.MSAA_DISABLED
    get_viewport().screen_space_aa=Viewport.SCREEN_SPACE_AA_SMAA if Wild.settings.quality!="Performance" else Viewport.SCREEN_SPACE_AA_FXAA
    w=Sim.new()
    view=Habitat.new()
    add_child(view)
    view.setup(w)
    view.climate.preset="Clear"
    for p in POINTS:
        if "--select" in args and p[0] not in args:continue
        view.cam.manual=10.
        view.climate.preset="Rain" if p[0]=="storm" else "Auto" if p[0]=="entry" else "Clear"
        w.clock=5.21+12.37*(.5+.5*sin(.376))-.076 if p[0]=="storm" else 6.18 if p[0] in ["vents","marsh","caldera","bluff","shores"] else .0
        w.day=p[3]
        w.started=p[0]!="meadow"
        w.settle(Wild.resolve(p[1],.5,Wild.floor_at(p[1])))
        w.camera_yaw=p[2]
        w.player.yaw=-.476 if p[0]=="entry" else w.camera_yaw+(2.21 if w.started else 1.124)
        w.camera_zoom=p[5]
        w.camera_pitch=p[4]
        for i in 3:w.update(.033)
        if p[0] in ["current","channel"]:
            for j in 26:w.update(.032,Vector2(.917,-.242))
            w.camera_yaw=w.player.yaw-2.134
            w.b.moving=1.
            w.b.run=.42
            print("Swimming ",w.b.swim," water depth ",-Wild.soil(w.player.pos))
        await shot(("ref-" if "--baseline" in args else "view-")+p[0],2)
    print("done")
    get_tree().quit()
