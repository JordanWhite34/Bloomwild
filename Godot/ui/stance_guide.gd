extends "res://ui/skeleton_guide.gd"

const Balance=preload("res://simulation/balance.gd")
var load_line=Balance.new()
var last
var delta:Label
var measure:Label
var button:Button
var shown=false
var active=false

func panel(e):
    active=shown
    var x=e.PAD
    var span=e.form_width
    var y=e.position_y
    e.btn(e.body,"balance","Standing balance",x,y,span,36.,"plain","fit",shown,14,K.BOLD,
        "Check the center of mass over the feet on level ground    ·    B")
    e.position_y+=44.
    if not shown:return
    y=e.position_y
    delta=K.text(e.body,"",x+1,y,span,24.,14,K.GREEN,K.BOLD)
    measure=K.text(e.body,"",x+1,y+24.,span,42.,14,K.LIGHT,K.FONT,0,true)
    button=e.btn(e.body,"fit_stance","Center feet",x,y+69.,span,34.,"plain","paw",false,14,K.BOLD,
        "Shift the reach of walking feet toward the estimated body center. Undo to compare.")
    e.position_y+=117.
    update_map(true)

func update_map(force=false):
    if not active or not studio or not is_instance_valid(studio.actor) or not studio.actor.r:return
    var rig=studio.actor.r
    if rig==last and not force:return
    last=rig
    load_line.estimate(rig)
    var m=load_line
    var free=m.feet==0
    var supported=m.margin>=-.001
    var middle=absf(m.bias)<=maxf(.014,.021*m.width)
    var cm=roundi(absf(m.bias)*100.)
    delta.text="Body supported on belly" if free else "Weight centered" if middle else ("Center %d cm "%cm)+("forward" if m.bias>.0 else "back")
    delta.add_theme_color_override("font_color",K.GREEN if supported else K.GOLD)
    var region="Within the footprint" if supported else "Beyond the toes" if m.bias>.0 else "Behind the heels"
    measure.text="Estimated from the resting body shape. Feet are absent." if free else "%s   ·   %d cm\nEstimate for a standing animal on level ground."%[region,roundi(absf(m.margin)*100.)]
    button.disabled=free or middle or rig.ground_pairs<=0
    queue_redraw()

func _draw():
    if not active or not studio or not studio.actor or not studio.actor.r or not studio.camera.is_inside_tree():return
    if DisplayServer.get_name()=="headless":return
    var m=load_line
    if not m.feet or not is_finite(m.width):return
    var axis=Vector3(.0,.047,m.center.z)
    var above=studio.mapped(m.center)
    var floor_mark=studio.mapped(axis)
    var a=studio.mapped(Vector3(.0,.047,m.back))
    var b=studio.mapped(Vector3(.0,.047,m.front))
    var line=Vector2(.0,1.) if a.distance_to(b)<1. else (b-a).normalized().orthogonal()
    for v in m.footprint:
        var horizontal=studio.mapped(Vector3(0.,.047,v.z))
        var sole=studio.mapped(Vector3(v.x,.047,v.z))
        link(sole,horizontal,Color(MINT,.581),1.21)
        node_at(sole,MINT,3.7)
    link(a,b,MINT,3.4)
    for p in [a,b]:link(p+line*6.,p-line*6.,MINT,2.07)
    var mid=a.lerp(b,.5)
    link(mid+line*5.,mid-line*5.,STONE,1.8)
    var col=GOLD if m.margin<-.001 else STONE
    if m.overhang>.0:link(b if m.bias>.0 else a,floor_mark,GOLD,3.3)
    if above.is_finite() and floor_mark.is_finite():
        draw_dashed_line(above,floor_mark,EDGE,4.5,8.)
        draw_dashed_line(above,floor_mark,col,1.85,8.)
    node_at(above,GOLD,8.2)
    node_at(floor_mark,col,5.4)
    if above.is_finite():
        for d in [Vector2.RIGHT,Vector2.UP]:
            link(above+d*8.,above+d*16.,GOLD,1.74)
            link(above-d*8.,above-d*16.,GOLD,1.74)

