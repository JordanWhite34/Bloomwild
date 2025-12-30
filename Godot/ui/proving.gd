extends Control
# A test run keeps the real island, vegetation and weather on the GPU.
# The draft gets its own save-free simulation, wildlife, trails and camera.
const K=preload("res://ui/kit.gd")
const World=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
const Habitat=preload("res://world/habitat.gd")
const BACKDROP=Color("0a1518e7")
const EDGE=Color("e9e6db4a")
const SITES=["Riverbank","Shallows","Updraft","Here","Reef"]
const WATER=4
var sea=null
var tide=null
var on_dive=false
var lens=Habitat.Lens.new()
var skyflocks=preload("res://world/skyflocks.gd").new()
var actors=Habitat.Population.new()
var signs=Habitat.Signs.new()
var relatives=preload("res://world/trial_family.gd").new()
var relatives_button:Button
var shoals=Habitat.Shoals.new()
var terrain:Habitat
var sim:World
var host
var suspended={}
var chrome=Control.new()
var dragging=false
var place=0
var range_name=""
var focal_point=Vector2.INF
var approach=Vector2.INF
var facing=.0
var wide_ratio=1.
var lift_by=.0
var action_label:Label
var notice:Label
var life=.0
var ready_to_play=false

func setup(root,body:Dictionary):
    host=root
    name="Field test"
    K.fill(self)
    mouse_filter=Control.MOUSE_FILTER_STOP
    terrain=host.view
    sim=Archive.unpack(Archive.pack(host.w).duplicate(true))
    if not sim:sim=World.new()
    for id in host.w.ranges.dens:
        if not sim.ranges.dens.has(id):
            sim.ranges.dens[id]=host.w.ranges.dens[id].duplicate(true)
    sim.player.model=host.edit.w.draft.duplicate(true)
    sim.player.name=host.edit.w.moniker
    sim.day=host.w.day
    sim.days=host.w.days
    sim.clock=host.w.clock
    sim.p.elapsed=maxf(99.,sim.p.elapsed)
    sim.started=true
    sim.dive.practice=true
    find_range()
    sim.refresh_stats()
    if not sim.special.active and sim.special.choices:
        sim.special.active=sim.special.preferred(sim.player.model,sim.special.choices)
    sim.events.clear()
    for n in [terrain.actors,terrain.skyflocks,terrain.valves,terrain.shoals,terrain.signs,terrain.scar,terrain.crossing]:
        suspended[n]=n.visible
        n.hide()
    if terrain.deepbells:
        suspended[terrain.deepbells]=terrain.deepbells.visible
        terrain.deepbells.hide()
    for n in [lens,actors,skyflocks,shoals,signs,relatives]:terrain.add_child(n)
    actors.prepare_player(body)
    actors.setup(sim)
    relatives.setup(self,host.edit)
    actors.parcel.skin=terrain.garden.kind_material("food")
    shoals.setup(sim,terrain.climate,lens,terrain.ground)
    shoals.fisher=actors.hero
    sim.special.scoop=shoals.try_scoop
    signs.setup(sim,terrain.climate,lens,terrain.ground)
    signs.microclimates(terrain.garden.vents)
    lens.current=true
    add_child(chrome)
    K.fill(chrome)
    chrome.mouse_filter=MOUSE_FILTER_IGNORE
    ready_to_play=true
    resized.connect(layout)
    host.audio_mix.listen_to(sim)
    travel(WATER if host.edit.s.action=="Swim" and not host.edit.wild_kind else 0)

func restore():
    ready_to_play=false
    set_process_input(false)
    terrain.cam.current=true
    sim.special.scoop=Callable()
    sim.water_step=Callable()
    if sea:
        sea.layers(false)
        terrain.remove_child(sea)
        sea.queue_free()
        sea=null
    for n in [lens,actors,skyflocks,shoals,signs,relatives]:
        terrain.remove_child(n)
        n.queue_free()
    for n in suspended:n.visible=suspended[n]
    suspended.clear()
    terrain.move(.0,true)
    host.audio_mix.listen_to(null)
    host=null

# A species gets the nearest existing nest as a reference point. Founding or
# moving a herd instead uses the draft site, even before that nest exists.
func find_range():
    var kind=host.edit.wild_kind
    var draft=host.edit
    if not kind:return
    if draft.habitat.on:
        sim.preview_scale=sim.colony.METERS[draft.w.state.habits.scale]
        focal_point=draft.habitat.at
        range_name=Wild.book.regions[Wild.habitat(focal_point)].name
    elif kind==sim.epic.ID:
        sim.preview_scale=sim.epic.SIZE
        focal_point=sim.epic.FORD
        range_name="Longwater"
    else:
        sim.preview_scale=sim.stock.profile(kind).size
        var nearest=INF
        for home in sim.ranges.dens.values():
            if home.kind!=kind:continue
            var dist=home.pos.distance_squared_to(host.w.player.pos)
            if dist>=nearest:continue
            focal_point=home.pos
            range_name=home.title
            nearest=dist
        if not focal_point.is_finite():
            for animal in sim.animals:
                if animal.kind==kind:
                    focal_point=animal.home
                    range_name=Wild.book.regions[Wild.habitat(focal_point)].name
                    break
    if not focal_point.is_finite():return
    # Favour stable footing, a clear sightline to the nest and room for
    # the camera to follow the largest species through its first turn.
    var score=-INF
    var r=sim.scale
    for i in 28:
        var bearing=.17+2.399963*i
        var ahead=Wild.dir(bearing)
        var at=focal_point-ahead*(4.477+3.719*r+float(i%3)*1.352)
        var level=Wild.floor_at(at)
        var free=Wild.resolve(at,r*.512,level+.1)
        if free.distance_to(at)>.04:continue
        var damp=Wild.soil(at)<-.147
        var cost=1.4 if damp else 0.
        cost+=absf(level-Wild.floor_at(at+ahead*r))*.977
        for t in [-6.,-3.,1.,2.,3.,4.]:
            var test=at+ahead*(t*clampf(r,.72,1.61))
            var ground=Wild.floor_at(test)
            cost+=maxf(0.,ground-level-.384*r)*.293
            if Wild.resolve(test,.446*r,ground+.149).distance_to(test)>.048:cost+=1.9
        if -cost>score:
            score=-cost
            approach=at
            facing=bearing
    if not approach.is_finite():
        approach=focal_point
        facing=.0

func travel(index:int):
    place=index
    if sea and sea.hot:sea.layers(false)
    on_dive=false
    if place==WATER and relatives.active:relatives.toggle()
    var intro=sim.dive.SITES.amber
    var bank=Wild.Continent.ENTRY
    var spots=[bank,Vector2(-19.42,11.72),sim.thermals[Wild.Continent.GLIDING_SLOPE].pos,host.w.player.pos,intro[1]]
    var native=place==3 and approach.is_finite()
    var destination=approach if native else spots[place]
    if sim.preview_scale>0.:
        destination=Wild.resolve(destination,.482*sim.scale,Wild.floor_at(destination)+.114)
    sim.settle(destination)
    sim.player.yaw=[-.476,1.44,-.09,host.w.player.yaw,deg_to_rad(intro[2][0].x)][place]
    sim.camera_yaw=[-2.967,-1.863,3.052,host.w.camera_yaw,sim.player.yaw-PI][place]
    sim.camera_pitch=[-.152,-.119,.032,host.w.camera_pitch,.137][place]
    sim.camera_zoom=[.896,.903,1.126,host.w.camera_zoom,1.069][place]
    if native:
        sim.player.yaw=facing
        sim.camera_yaw=wrapf(facing+PI+.627,-PI,PI)
        sim.camera_pitch=-.019
        sim.camera_zoom=1.079
    wide_ratio=1.
    lift_by=.0
    if relatives.active:frame_herd()
    for k in sim.cooldown:sim.cooldown[k]=.0
    for k in World.DECAY:sim.b[k]=.0
    lens.manual=3.161
    lens.focus_time=.0
    lens.tremor=.0
    sim.b.safe=12.
    sim.player.stamina=100.
    sim.player.health=sim.health_max
    sim.player.food=98.
    sim.events.clear()
    dragging=false
    life=.0
    relatives.reset()
    if place==WATER:
        sim.battle=.0
        sim.jump_held=false
        if not sea:
            sea=preload("res://world/pelagic.gd").new()
            terrain.add_child(sea)
            sea.setup(terrain,self)
        sim.act("dive")
        if sim.dive.active:
            # A trial opens in clear water, facing a real school. Press
            # R to repeat and return to the surface to change sites.
            for i in 22:sim.update(.055)
            on_dive=true
    layout()
    draw_world(.016,true)

func draw_world(dt:float,force=false):
    var climate=terrain.climate
    var ground=terrain.ground
    climate.apply(sim.day,sim.days,sim.clock,sim.region)
    actors.hero.body.set_instance_shader_parameter("moonwash",climate.night*.917+climate.dusk*.197)
    actors.exposure=climate.day
    actors.player(sim,dt,force)
    lens.move(sim,actors.hero,dt,force)
    if sea and sim.dive.active and lens.position.y<-.018:
        actors.swim(sim,dt)
        shoals.step(dt,force)
        sea.tick(dt,force)
        return
    if sea and sea.hot:sea.layers(false)
    relatives.step(dt,force)
    ground.under_body(actors.hero)
    actors.move(sim,lens,dt,force)
    skyflocks.step(sim,lens,climate,actors,dt,force)
    shoals.step(dt,force)
    ground.update(actors.hero.position,actors.footprint,actors.last_swim)
    ground.waves.set_shader_parameter("bearing",Wild.dir(sim.player.yaw))
    ground.waves.set_shader_parameter("momentum",sim.b.moving*(.718+.351*sim.b.run))
    terrain.garden.move(sim,lens.position,force,actors.hero,lens)
    signs.step(dt,actors)
    if sea:sea.tick(dt,force)

func tick(dt:float,direction:Vector2,run:bool,jumping:bool):
    if not ready_to_play:return
    sim.b.safe=12.
    sim.b.immunity=12.
    sim.player.health=sim.health_max
    sim.player.food=98.
    sim.update(dt,direction.rotated(-lens.heading),run,jumping,place==WATER and host.listening())
    if sim.dive.active!=on_dive:
        on_dive=sim.dive.active
        layout()
    if on_dive and is_instance_valid(tide):
        tide.pad=host.hud.pad
        tide.queue_redraw()
    life=maxf(.0,life-dt)
    for e in sim.events:
        match e.event:
            "sound","cry","sky_wing":host.audio_mix.event(e)
            "shake":lens.tremor=maxf(lens.tremor,e.force*.67)
            "toast":
                if sim.special.active and e.icon in [sim.special.INDEX[sim.special.active][1],"bolt","target","shield","eye","claw","wind"]:
                    notice.text=e.label
                    life=1.65
            _:signs.event(e)
    sim.events.clear()
    notice.visible=life>0
    draw_world(dt)
    update_hint()

func lift()->Dictionary:
    if sim.b.jump>.005:return {}
    for spring in sim.thermals:
        if spring.pos.distance_squared_to(sim.player.pos)<3.9:return spring
    return {}

func frame_herd():
    if relatives.active:
        var wider=clampf(sim.camera_zoom,1.893 if place==2 and sim.has_wings() else 1.397,2.556)
        wide_ratio=wider/sim.camera_zoom
        lift_by=clampf(.049-sim.camera_pitch,.0,.213)
        sim.camera_zoom=wider
        sim.camera_pitch+=lift_by
    else:
        sim.camera_zoom=clampf(sim.camera_zoom/wide_ratio,.393,2.556)
        sim.camera_pitch=clampf(sim.camera_pitch-lift_by,-.314,1.245)
        wide_ratio=1.
        lift_by=.0

func family_preview():
    if place==WATER or on_dive:return
    relatives.toggle()
    frame_herd()
    layout()
    relatives.step(.0,true)

func update_hint():
    if on_dive:return
    if place==WATER:
        action_label.text="Hold LB to dive   ·   RS to change site" if host.hud.pad else "Hold Q to dive   ·   R to repeat"
        action_label.visible=true
        return
    if relatives.active:
        relatives_button.text="Herd  %d / 3"%relatives.ready_count if relatives.ready_count<3 else "Hide herd"
    var move=sim.special.active
    var hint=""
    if lift() and sim.b.jump<.3:hint="E   Ride updraft"
    if sim.sky.reachable(sim) and sim.clock>=sim.contact_call.ready:
        action_label.text="Up   Call to the flock" if host.hud.pad else "Y   Call to the flock"
        action_label.visible=true
        return
    if sim.has_wings() and sim.wind.source(sim.player.pos):
        action_label.text="Hold A to climb, then steer to glide" if host.hud.pad else "Hold Space to climb, then steer to glide"
        action_label.visible=true
        return
    if sim.has_wings() and (sim.b.air>.1 or hint!=""):hint+=("        " if hint else "")+"Hold Space   Glide"
    if move:
        if hint:hint+="        "
        hint+="X   "+sim.special.INDEX[move][0]
        if sim.special.choices.size()>1:hint+="      Z   Switch"
    action_label.text=hint
    action_label.visible=hint!=""

func layout():
    if not ready_to_play:return
    K.clear(chrome)
    var width=size.x
    tide=null
    if on_dive:
        tide=preload("res://ui/sea_trial.gd").new()
        chrome.add_child(tide)
        K.fill(tide)
        tide.w=sim
        tide.view={"cam":lens}
        tide.pad=host.hud.pad
        K.tag(K.button(chrome,"Back to builder",21,23,191,44,exit_field,"dark","back",false,15,K.BOLD,18,"Esc   ·   Leave field test"),"return")
        K.tag(K.button(chrome,"Repeat",width-157,23,134,44,travel.bind(WATER),"dark","reset",false,15,K.BOLD,18,"R   ·   Reset the shoal"),"reset")
        notice=K.text(chrome,"",0,97,width,28,15,K.IVORY,K.BOLD,1)
        return
    var bar=K.panel(chrome,21,20,width-42,69,BACKDROP,EDGE,18)
    var compact=bar.size.x<1208.
    var btn_step=clampf(floorf((bar.size.x-(471. if compact else 672.))/SITES.size()),87.,111.)
    var end=bar.size.x-(288. if compact else 447.)
    var x=roundf(end-SITES.size()*btn_step)
    var title_space=x-29.
    var section="FIELD TEST"
    if sim.preview_scale>0.:section+="     /     "+("FULL SIZE" if place!=3 else range_name.to_upper())
    var caption_line=K.text(bar,section,20,5,title_space,26,16,K.GOLD,K.SMALL)
    caption_line.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
    var animal=K.text(bar,sim.player.name,19,26,maxf(110.,minf(title_space,(width-491.)*.5-29.)),33,22,K.IVORY,K.TITLE)
    animal.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
    for i in SITES.size():
        var native=i==3 and approach.is_finite()
        var title=("Home" if compact else "Home range") if native else SITES[i]
        K.tag(K.button(bar,title,x+i*btn_step,14,btn_step-3.,41,travel.bind(i),"quiet","",place==i,14 if compact else 15,K.BOLD,18,range_name if native else ""),"site:"+str(i))
    relatives_button=K.button(bar,"Herd" if compact else "Add herd",end+4.,14,101. if compact else 156.,41,family_preview,"quiet","paw",relatives.active,15,K.BOLD,18,"Run with two adults and a young relative   ·   H")
    relatives_button.disabled=place==WATER
    K.tag(relatives_button,"herd")
    K.tag(K.button(bar,"",bar.size.x-(173. if compact else 270.),14,45,41,travel.bind(place),"plain","reset",false,15,K.BOLD,18,"Start here again   ·   R"),"reset")
    K.tag(K.button(bar,"Back" if compact else "Back to builder",bar.size.x-(119. if compact else 213.),14,105. if compact else 199.,41,exit_field,"primary","back",false,15,K.BOLD,18,"Return to your draft   ·   Esc"),"return")
    var strip_w=minf(1008.,width-42)
    var strip=K.panel(chrome,(width-strip_w)*.5,size.y-77,strip_w,49,BACKDROP,EDGE,6)
    var hints="WASD   Move      Shift   Run      Space   Jump      1   Bite      2   Call      3   Dash      Drag   Orbit      Tab   Hide"
    if host.hud.pad:hints="LS   Move       LT   Run       A   Jump       RT   Bite       B   Dash       Right stick   Look       RS   Next site"
    elif place==WATER:hints="WASD   Swim       Shift   Sprint       Drag   Orbit       Tab   Hide       Esc   Back"
    K.text(strip,hints,4,1,strip_w-8,47,15,K.LIGHT,K.BOLD,1)
    action_label=K.text(chrome,"",0,size.y-128,width,40,16,K.IVORY,K.BOLD,1)
    notice=K.text(chrome,"",0,105,width,38,17,K.IVORY,K.BOLD,1)
    for caption in [action_label,notice]:
        caption.add_theme_constant_override("outline_size",5)
        caption.add_theme_color_override("font_outline_color",Color("0b1619ad"))
    update_hint()

func exit_field():
    if ready_to_play:host.return_from_test()

func _input(e:InputEvent):
    if not ready_to_play:return
    if e is InputEventMouseButton and not e.pressed:dragging=false
    if not e is InputEventKey or not e.pressed or e.echo or e.is_command_or_control_pressed():return
    if on_dive and e.keycode not in [KEY_T,KEY_ESCAPE,KEY_V,KEY_TAB,KEY_R,KEY_C,KEY_PAGEUP]:
        match e.keycode:
            KEY_E,KEY_Y,KEY_2:sim.act("use")
            KEY_Q,KEY_4:sim.act("sense")
            KEY_X,KEY_3:sim.act("dash")
            KEY_SPACE:sim.act("surface")
            _:return
        get_viewport().set_input_as_handled()
        return
    match e.keycode:
        KEY_T,KEY_ESCAPE,KEY_V:exit_field()
        KEY_PAGEUP:travel((place+1)%SITES.size())
        KEY_TAB:chrome.visible=not chrome.visible
        KEY_R:travel(place)
        KEY_H:family_preview()
        KEY_C:lens.recenter(sim)
        KEY_Y:
            if not sim.sky.hail(sim):sim.Calls.utter(sim,sim.player,.734)
        KEY_E:
            var site=lift()
            if site:sim.interact(site)
        KEY_SPACE:sim.act("jump")
        KEY_1:sim.b.bite=.43;sim.sound("bite")
        KEY_2:
            sim.b.sing=.86
            sim.Calls.utter(sim,sim.player,.811)
            relatives.regroup()
        KEY_3:sim.act("dash")
        KEY_F:sim.b.eat=.782
        KEY_X:sim.act("technique")
        KEY_Z:sim.act("cycle")
        _:return
    get_viewport().set_input_as_handled()

func _gui_input(e:InputEvent):
    if not ready_to_play:return
    if e is InputEventMagnifyGesture:lens.magnify(sim,-log(clampf(e.factor,.611,1.622)))
    if e is InputEventMouseButton:
        if on_dive and tide and chrome.visible and e.button_index==MOUSE_BUTTON_LEFT and e.pressed:
            var action=tide.key_at(e.position)
            if action:
                sim.act(action)
                accept_event()
                return
        match e.button_index:
            MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT:dragging=e.pressed
            MOUSE_BUTTON_WHEEL_UP:lens.magnify(sim,-.094*e.factor)
            MOUSE_BUTTON_WHEEL_DOWN:lens.magnify(sim,.094*e.factor)
    if e is InputEventMouseMotion and dragging:lens.orbit(sim,e.relative)

