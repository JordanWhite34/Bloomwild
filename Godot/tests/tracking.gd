extends "res://tests/pilot.gd"
const DT=.05

class CountPaths:
    extends "res://simulation/trails.gd"
    var calls=0
    func route(at:Vector2,to:Vector2)->Array:
        calls+=1
        return super.route(at,to)

var paths:CountPaths

func round_trip(g):
    return Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(g))))

func mark(a:Dictionary)->Dictionary:
    return {"title":Wild.book.bestiary[a.kind].name,"pos":a.pos,"actor_id":a.id,"color":World.SAGE,"icon":"paw"}

func chart():
    key(KEY_M)
    await get_tree().process_frame
    hit_key(panels,"travel")
    tick(DT)
    await get_tree().process_frame

func ui_route():
    w.navigation=paths
    var target=w.ranges.rares.redwind
    w.p.seen=[target.kind]
    w.player.fruits=4
    key(KEY_J)
    await get_tree().process_frame
    hit_key(panels,"call")
    await snap("tracking-map")
    check("track from journal",page=="map" and panels.selected_point.get("actor_id")==target.id)
    if page!="map":return
    hit_key(panels,"travel")
    for i in 4:tick(DT)
    await snap("tracking-go")
    check("passive route",w.command=="track" and is_same(w.destination,target) and w.route and not w.focus)
    var restored=round_trip(w)
    check("reload a live pin without walking",restored.waypoint.get("actor_id")==target.id and restored.waypoint.title=="Sirocco" and not restored.route and not restored.destination)
    key(KEY_ESCAPE)
    check("escape stops walking without pausing",not page and not w.route and not w.destination and w.waypoint.get("actor_id")==target.id)
    await chart()
    hit_key(hud,"cancel")
    check("mouse cancellation",not w.command and not w.route and w.waypoint.get("actor_id")==target.id)
    await chart()
    tick(DT,Vector2.RIGHT)
    check("manual movement takes over",not w.destination and not w.route and w.waypoint.get("actor_id")==target.id)
    await chart()
    var here=target.pos
    var ticks=ceili((here.distance_to(w.player.pos)/2.17+48.)/DT)
    for i in ticks:
        if not w.command or w.down:break
        if i%48==0:tick(DT)
        else:w.update(DT)
    tick(.033)
    view.move(.04,true)
    await snap("tracking-arrival")
    check("rogue moved",here.distance_to(target.pos)>5.)
    check("final approach tracks the live animal",w.player.pos.distance_to(target.pos)<11.3 and w.focus.get("id")==target.id)
    check("no automatic offer, attack or duet",w.player.fruits==4 and target.hp==Wild.book.bestiary[target.kind].health and not w.duet and not w.p.defeated)
    check("no chase after arrival",not w.waypoint and not w.route and not w.destination)
    var stop=w.player.pos
    w.update(.87)
    check("remains stopped",w.player.pos.distance_to(stop)<.36)

func walks():
    var prev=Wild.settings.difficulty
    Wild.settings.difficulty="Wild"
    for name_ in ["sentinel","leviathan","drifter","redwind"]:
        var g=World.new()
        g.day=.883
        g.navigation=paths
        paths.calls=0
        var a=g.ranges.rares[name_]
        var t=.0
        g.chart_point(mark(a),true)
        var ticks=ceili((a.pos.distance_to(g.player.pos)/2.17+48.)/DT)
        for i in ticks:
            if not g.command or g.down:break
            g.update(DT)
            g.events.clear()
            t+=DT
        var d=g.player.pos.distance_to(a.pos)
        print(name_,"   %.1f s   %.1f m   %d paths"%[t,d,paths.calls])
        check(name_+" passive stop",not g.down and not g.command and not g.route and g.focus.get("id")==a.id and not g.duet)
        check(name_+" stand clear",d>8.8 and d<11.3 and (a.role!="rogue" or a.aggro<=0.))
        check(name_+" bounded path cost",paths.calls>=1 and paths.calls<=1+ceili(t*.92))
    Wild.settings.difficulty=prev

func changes():
    var g=World.new()
    g.navigation=paths
    var a=g.ranges.rares.drifter
    g.chart_point(mark(a),false)
    g.started=true
    g.update(1.4)
    check("mark alone follows position",not g.route and g.waypoint.pos==a.pos and g.player.pos==Vector2.ZERO)
    var study=Research.target(g,"rogue")
    g.chart_point(study,true)
    var restored=round_trip(g)
    check("study pin restores",restored.waypoint.get("icon")=="camera" and restored.waypoint.get("actor_id")==study.actor_id)
    g.mark_location(g.nest.pos)
    check("replace the pin",not g.route and not g.command and g.waypoint.pos==g.nest.pos)
    g.chart_point(mark(a),true)
    a.mode="dead"
    a.timer=40.
    g.update(.09)
    check("target lost",not g.command and not g.route and not g.waypoint and not g.destination)
    g.chart_point(mark(a),true)
    check("a stale card cannot start a walk",not g.route and not g.waypoint)
    a.mode="idle"
    g.chart_point(mark(a),true)
    g.p.friendships.append(a.kind)
    g.join(a)
    g.update(.08)
    check("no following a new companion",not g.command and not g.route and not g.waypoint and a.ally)
    g.mark_location(g.nest.pos)
    check("unavailable tracks do not redirect to an old pin",not g.track_species(a.kind) and g.waypoint.pos==g.nest.pos)
    var raw=Archive.pack(g)
    raw.waypoint={"x":6.,"z":-12.}
    raw.version=1
    var legacy=raw.duplicate(true)
    legacy.erase("survey")
    check("old static pin",Archive.unpack(legacy).waypoint.pos==Wild.Continent.previous(Vector2(6.,-12.)))
    for value in [7,{},["roam_redwind"],"absent","roam_redwind"]:
        raw.waypoint.actor_id=value
        raw.waypoint.kind="wrong"
        restored=Archive.unpack(raw)
        check("invalid link stays static",restored.waypoint.pos==Vector2(6.,-12.) and not restored.waypoint.has("actor_id"))
    var beast=g.ranges.rares.sentinel
    raw.waypoint.actor_id=beast.id
    raw.waypoint.kind=["sentinel"]
    check("reject malformed species",not Archive.unpack(raw).waypoint.has("actor_id"))
    raw.waypoint.kind=beast.kind
    raw.waypoint.icon={"not":"an icon"}
    raw.waypoint.title="arbitrary"
    restored=Archive.unpack(raw)
    check("no arbitrary saved labels or icons",restored.waypoint.title!="arbitrary" and restored.waypoint.icon=="paw")

func nearby():
    var g=World.new()
    g.navigation=paths
    var a=g.closest_beast(50,"wild","puffle")
    var fruits=g.player.fruits
    g.p.eaten=2
    g.refresh_goals()
    var goal=g.marker()
    check("Find my target carries the actor",goal.get("actor_id")==a.id)
    g.p.eaten=0
    g.refresh_goals()
    g.chart_point(goal,true)
    for i in 200:
        if not g.command:break
        g.update(DT)
    check("ordinary animal in reach of discovery",a.kind in g.p.seen and not g.duet and g.player.fruits==fruits)
    g.interact(a,"sing")
    for i in 140:
        if g.duet:break
        g.update(DT)
    check("deliberate song still works",g.duet.get("animal",{}).get("id")==a.id)
    g.leave_song()
    var fruit=g.closest_food(60.,"sunfruit")
    g.chart_point({"title":"Sunfruit","icon":"fruit","pos":fruit.pos,"color":g.GOLD},true)
    for i in 240:
        if not g.route:break
        g.update(DT)
    check("static travel still works",g.player.pos.distance_to(fruit.pos)<.42 and not g.p.eaten)
    g.interact(fruit)
    check("explicit interaction still works",g.p.eaten==1)

func flight():
    await entered_world
    manual_mode=true
    paths=CountPaths.new()
    tick(.04)
    await ui_route()
    if not visual:
        walks()
        changes()
        nearby()
    print("Tracking ",checks," checks, ",errors," failures")
    quit_safely(true)
