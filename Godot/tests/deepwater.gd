extends Node
# A player follows only the cue shown in the dive HUD. Each ascent
# returns to free swimming and every nursery is counted at most once.
const Sim=preload("res://simulation/simulation.gd")
const Archive=preload("res://simulation/archive.gd")
var w:Sim
var dt=.048
var checks=0
var failures=0
var reef=null
var sounds={}
var use_rock=false
var fast=false

func verify(ok:bool,label:String):
    checks+=1
    if not ok:
        failures+=1
        if failures<20:push_error("Dive · "+label+" %7.2f s "%w.clock+str(w.player.pos)+" "+w.dive.at+" "+w.dive.action)

func events():
    for e in w.events:
        if e.event=="sound":sounds[e.id]=sounds.get(e.id,0)+1
    w.events.clear()

func state():
    if not reef:return
    w.dive.contact=reef.clear
    reef.move(w.dive.body if w.dive.active else Vector3(w.player.pos.x,-2.,w.player.pos.y),
        Vector3(1.,.4,.2).normalized(),w.clock,.0,false,true)

func tick(steer=Vector2.ZERO,run=false,held=false):
    var was=w.dive.active
    var p=w.player.pos
    state()
    w.update(dt,steer,run,false,held)
    events()
    if not w.dive.active:return
    var d=w.dive
    verify(w.player.pos.is_finite() and w.player.pos.distance_to(w.CENTER)<=Wild.LIMIT+.01,"island boundary")
    verify(w.b.swim and d.depth>=0. and d.depth<=-Wild.soil(w.player.pos)+.001,"underwater position")
    verify(w.player.pos.distance_to(p)<dt*13.5+.175 or not was,"swim velocity")
    verify(d.breath>=.0 and d.breath<=1. and not w.can_edit,"safety")
    for g in d.groups:
        verify(g.center.is_finite() and g.center.y<.0,"group buoyancy")
        for fish in g.sight:verify(fish.is_finite() and fish.y<.0,"fish buoyancy")

func load_game():
    var data=JSON.parse_string(JSON.stringify(Archive.pack(w)))
    var reload=Archive.unpack(data)
    verify(reload!=null,"unpack")
    w=reload
    w.started=true

func swim(id:String="",offset=Vector2.ZERO):
    var at=w.dive.SITES[id][1] if id else Vector2(667.,929.)
    w.settle(at+offset)
    w.started=true
    w.player.food=100.
    w.b.safe=120.
    state()
    tick()
    verify(w.dive.can_enter(w),"site deep enough "+id)

func start(through_input=true):
    var last=w.clock
    if through_input:
        w.act("sense")
        while not w.dive.active and w.clock-last<.75:tick(Vector2.ZERO,false,true)
        verify(w.clock-last>=w.dive.HOLD,"hold")
    else:w.act("dive")
    verify(w.dive.active,"entry")
    if not w.dive.active:return
    tick()
    verify(w.route.is_empty() and not w.near and not w.focus,"surface target cleared")

func end():
    w.press_movement("jump")
    var stop=w.clock+2.8
    while w.dive.active and w.clock<stop:tick()
    verify(not w.dive.active and w.b.swim and not w.b.jump and w.b.y>=-.44,"breach")
    verify(w.can_edit,"return to normal")

func wait_air():
    var limit=w.clock+5.
    while w.dive.breath<.999 and w.clock<limit:tick()
    verify(w.dive.breath>=.999,"fresh air")

func lead_home(key:String):
    swim(key)
    var old=w.p.reefs.size()
    var dna=w.player.dna
    var id=w.dive.SITES[key]
    w.mark_location(id[1],id[0],"fish")
    start(old%2==0)
    var d=w.dive
    var stop=w.clock+51.
    var turns=0
    var calls=0
    var duration=.0
    var previous=""
    var after=.0
    var time=.0
    var stopped=.0
    while d.active and not d.rising and w.clock<stop:
        if d.action==d.CLEAR:break
        if not d.at:break
        if d.action==d.ANSWER and d.elapsed>.814:
            w.act("hail")
            calls+=1
        if previous!=d.action:
            turns+=1
            previous=d.action
        var direction=w.player.pos.direction_to(Wild.pos(d.target))
        var start_pos=w.player.pos
        if d.strength>.3:direction=Vector2.ZERO
        if stopped>.39:direction=direction.rotated(1.1)
        if stopped>.83:stopped=.0
        tick(direction)
        if w.player.pos.distance_to(start_pos)<dt*.64 and direction:
            stopped+=dt
        elif stopped<.39:stopped=.0
        if d.sonar>6.:w.act("sense")
        duration=d.elapsed
        after=d.breath
        time+=dt
    print("  ",key,"  ",snappedf(duration,.01)," s  ",calls," calls  ",snappedf(after*100.,.1),"% left · ",turns," turns · ",d.saved," safe")
    verify(calls==id[2].size(),"calls guide all young")
    verify(d.active and d.action==d.CLEAR and d.saved==d.all and d.saved>0,"rescue "+key)
    verify(w.p.reefs.size()==old+1 and key in w.p.reefs and not w.waypoint,"saved once")
    verify(w.player.dna-dna>=12 and w.player.dna-dna<=101,"costs")
    if not d.active:return
    if old==0:
        verify("part_gills" in w.player.owned,"first rescue grows gills")
        load_game()
        verify(not w.dive.active and w.b.swim and w.p.reefs==[key],"save surfaces")
        swim(key)
        start()
        verify(w.dive.action==w.dive.CLEAR,"resident shoal")
        var paid=w.player.dna
        w.dive.rescue(w)
        verify(w.player.dna==paid,"repeat reward")
    elif old==8:
        verify(w.dive.supply==INF,"water breathing")
    end()
    wait_air()

func basics():
    w=Sim.new()
    w.started=true
    w.act("dive")
    verify(not w.dive.active,"no dive on foot")
    w.settle(w.coldlight.NURSERY)
    w.act("dive")
    verify(not w.dive.active,"shallows")
    swim("amber")
    w.battle=1.
    w.act("dive")
    verify(not w.dive.active,"combat")
    w.battle=.0
    w.nacre.collecting=.24
    w.act("dive")
    verify(not w.dive.active,"avoid interrupting a garden")
    w.nacre.collecting=.0
    w.act("sense")
    for i in 4:tick(Vector2.ZERO,false,true)
    tick()
    verify(not w.dive.active and w.scanned>.0,"normal scan")
    start()
    w.act("bite")
    w.act("food")
    w.act("offer")
    w.act("cycle")
    w.approach(w.nest.pos)
    verify(not w.b.bite and not w.b.eat and not w.duet and not w.route,"suspend surface actions")
    for i in 54:tick()
    var level=w.dive.depth
    w.act("sense")
    for i in 39:tick(Vector2.ZERO,false,true)
    verify(w.dive.depth>level+.376,"manual descent")
    end()
    wait_air()
    swim("wall")
    start(false)
    while w.dive.active and w.dive.elapsed<45.:tick()
    verify(not w.dive.active and w.player.health>0. and w.dive.breath<.17,"automatic ascent")
    w.act("dive")
    verify(not w.dive.active,"regain breath before next dive")
    wait_air()
    swim("wall")
    start()
    var start_at=w.player.pos
    w.press_movement("dash",Vector2.RIGHT)
    for i in 13:tick()
    verify(w.player.pos.distance_to(start_at)>3. and w.cooldown.dash>.0,"kick")
    end()
    verify(sounds.has("pressure") and sounds.has("exhale") and sounds.has("plunge") and sounds.has("surface") and sounds.has("ping"),"dive cues")

func carry_over():
    w=Sim.new()
    swim("fans")
    start(false)
    var after=w.player.dna
    for i in 427:
        var d=w.dive
        if d.saved>0:break
        if d.action==d.ANSWER:w.act("use")
        tick(w.player.pos.direction_to(Wild.pos(d.target)))
    verify(w.dive.saved==1 and w.dive.active,"first group arrived")
    var slots=w.p.reef_young.duplicate()
    verify(slots.has("fans") and not w.p.reefs,"partial progress")
    end()
    load_game()
    verify(w.p.reef_young==slots,"save partial rescue")
    swim("fans")
    start()
    verify(w.dive.saved==1,"shorter next dive")
    for i in 427:
        var d=w.dive
        if d.action==d.CLEAR:break
        if d.action==d.ANSWER:w.act("use")
        tick(w.player.pos.direction_to(Wild.pos(d.target)))
    verify(w.dive.saved==2 and w.p.reefs==["fans"] and not w.p.reef_young,"second return finishes")
    verify(w.player.dna-after==16 and w.player.owned.has("part_gills"),"one payment for both")
    end()

func _ready():
    if ResourceLoader.exists("res://world/reef.gd") or "--with-reef" in OS.get_cmdline_user_args():
        reef=load("res://world/reef.gd").new()
        add_child(reef)
        reef.setup()
    basics()
    w=Sim.new()
    for id in w.dive.SITES:lead_home(id)
    verify(sounds.get("surge_chord",0)==9 and sounds.get("shoal",0)>=32,"cue per nursery")
    carry_over()
    var data=JSON.parse_string(JSON.stringify(Archive.pack(w)))
    data.progress.reef_young={"amber":1,"fans":15,"fold":.7,"wall":3,"cloisters":5,"unknown":1,"gate":"3"}
    data.progress.reefs=["amber",12,"amber","the unknown",null,{}]
    w=Archive.unpack(data)
    verify(w.p.reefs==["amber"],"reject unknown reefs and duplicates")
    verify(w.p.reef_young=={"cloisters":5},"ignore invalid masks")
    print("Deep water ",checks," checks, ",failures," failures")
    get_tree().quit(1 if failures else 0)
