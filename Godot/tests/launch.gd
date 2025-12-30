extends "res://bloomwild.gd"

# Run the same staged startup as a cold launch, including the map request.
var results=0
var errors=0
var samples=0
var last_progress=.0
var headings=[]
var catalog_seen=false
var coast_seen=false
var meadow_seen=false
var actors_seen=false
var game_seen=false

func verify(condition:bool,msg:String):
    results+=1
    if not condition:
        errors+=1
        if errors<15:push_error("Launch   "+msg)

func _ready():
    call_deferred("observe")
    super._ready()

func observe():
    verify(Wild.staged_load(),"expected --opening")
    verify(not in_game and Wild.preparation<Wild.STAGES,"work before opening")
    var limited=false
    while not in_game and samples<28:
        if is_instance_valid(intro):
            var p=intro.completion
            verify(p>=last_progress and p<=1.,"monotone")
            last_progress=p
            if intro.message not in headings:headings.append(intro.message)
            if visual and not w:verify(get_viewport().disable_3d,"early camera")
            if Wild.preparation==2:catalog_seen=Wild.book.has("base") and Wild.tiles.size()==Wild.TOTAL
            if view:
                if view.ground.is_inside_tree():coast_seen=true
                if view.garden.is_inside_tree():meadow_seen=coast_seen
                if view.actors.is_inside_tree():actors_seen=meadow_seen and view.actors.hero!=null
            if Wild.preparation<Wild.STAGES and Wild.map_in_flight:limited=true
            if "--stop-early" in OS.get_cmdline_user_args() and Wild.preparation==2:
                print("Quit during survey")
                quit_safely()
                return
            if "--stop-late" in OS.get_cmdline_user_args() and coast_seen and not meadow_seen:
                print("Quit before garden")
                quit_safely()
                return
            samples+=1
        await get_tree().process_frame
    verify(catalog_seen and coast_seen and meadow_seen and actors_seen,"all build phases")
    verify(limited and not Wild.map_in_flight,"handover")
    verify(last_progress==1. and headings.size()>=4,"progress and local region")
    verify(in_game and is_instance_valid(choosing),"first ancestor")
    verify(not get_viewport().disable_3d,"camera restored")
    verify(panels.chart.texture and panels.chart.texture==Wild.plate("starfall"),"same map")
    verify(view and hud.w==w and panels.w==w and view.w==w,"same lineage")
    verify(view.actors.hero!=null and not w.animals.is_empty() and not w.foods.is_empty(),"animal ready")
    if in_game and choosing:
        var id=choosing.current
        var clock=w.clock
        for i in 5:
            await get_tree().process_frame
        verify(id==choosing.current and w.clock==clock,"no play behind title")
    print("Stages ",headings," frames ",samples)
    print("Launch ",results," checks, ",errors," failures")
    get_tree().quit(1 if errors else 0)
