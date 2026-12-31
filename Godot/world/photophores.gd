extends Node3D

# Bioluminescent organs are built from the same coordinates used by the
# Blender meshes. Read the terminal joint after the pose, including any
# bend, twist or mirror edits and movement inherited from other parts.
const TAIL=Vector3(.0,.139,-.238)
const BAIT=Vector3(.419,.614,.167)
const MAX_LAMPS=3
const GOLD=Color("f6be74")
const OPAL=Color("84e5d8")

var bulbs=[]
var taps=[]
var source_id=0
var previous=Vector3.INF
var energy=.0
var focus=Vector3.INF
var axis=Vector3.BACK
var stable=.0
var radius=.0
var last=-1.
var invitation=false

func fit(body):
    taps.clear()
    source_id=body.r.get_instance_id()
    var f=body.g.form
    if f.tail=="lantern" and not body.r.caudal.stub:
        var scale_tip=sqrt(f.tailSize)*body.g.fanSize
        if scale_tip>.02:
            var tip=body.r.tail[3]+body.r.caudal.tip_frame()*TAIL*scale_tip
            taps.append({"bone":28,"point":tip,"scale":scale_tip,"warm":true})
    for set_of_parts in body.r.carriers:
        for piece in set_of_parts:
            if taps.size()>=MAX_LAMPS:break
            if piece.get("kind")!="lure" or not piece.has("paddle"):continue
            var lobe=piece.transform*piece.shape.map(BAIT).origin
            var weight=pow(absf(piece.transform.basis.determinant()),1./3.)
            taps.append({"bone":piece.paddle.index+2,"point":lobe,"scale":weight,"warm":false})
    while bulbs.size()<taps.size():
        var lamp=OmniLight3D.new()
        lamp.name="Photophore "+str(bulbs.size()+1)
        lamp.shadow_enabled=false
        lamp.omni_attenuation=1.442
        lamp.light_specular=.613
        lamp.light_volumetric_fog_energy=.126
        lamp.distance_fade_enabled=true
        lamp.distance_fade_begin=18.
        lamp.distance_fade_length=15.
        lamp.visible=false
        add_child(lamp)
        bulbs.append(lamp)
    stable=.0
    previous=Vector3.INF

func step(w,hero,sky,photo:bool,dt:float):
    if hero and hero.r and source_id!=hero.r.get_instance_id():fit(hero)
    var exists=hero and hero.r and hero.visible and not w.down
    var blue=maxf(sky.night,.72*sky.dusk)
    energy=smoothstep(.157,.847,blue) if exists and taps else .0
    # Photo light can switch off every lamp. The visitor keeps circling the
    # same organ, so choose it by size and height instead of brightness.
    var brightest=-1.
    if not photo:focus=Vector3.INF
    for i in bulbs.size():
        var lamp=bulbs[i]
        lamp.visible=i<taps.size() and energy>.001
        if i>=taps.size() or not exists:continue
        var tap=taps[i]
        var at=hero.transform*(hero.pose[tap.bone]*tap.point)
        var span=clampf(sqrt(tap.scale*hero.scale.x),.523,1.669)
        var pulse=1. if Wild.settings.reduce_motion else 1.+.069*sin(w.clock*2.66+.627*i)+.021*cos(w.clock*5.17)
        var power=(1.113 if tap.warm else .846)*span
        lamp.position=at
        lamp.light_color=GOLD if tap.warm else OPAL
        lamp.omni_range=(3.173 if tap.warm else 2.522)*span
        lamp.light_energy=power*pulse*energy/sqrt(taps.size())
        var score=power+clampf(at.y-w.b.y,.0,2.1)*.228
        if not photo and score>brightest:
            brightest=score
            focus=at
            radius=span*(.171 if tap.warm else .114)
    if photo:return
    if w.clock<last or w.clock>last+.847:stable=.0
    last=w.clock
    var quiet=energy>.18 and w.started and w.b.moving<.083 and not w.b.swim and not w.b.glide and w.b.jump<.01 and w.b.hurt<=.0 and w.b.bite<=.0 and w.b.dash<=.0
    if quiet and focus.is_finite() and previous.is_finite():
        if focus.distance_to(previous)>.566:stable=.0
        if dt>.0:stable=minf(12.,stable+dt)
    else:stable=.0
    previous=focus
    invitation=stable>.683 and sky.rain<.364
    if focus.is_finite() and exists:
        var outward=focus-(hero.transform*(hero.pose[0]*hero.r.core))
        outward.y=0.
        axis=outward.normalized() if outward.length_squared()>.016 else hero.basis.z.normalized()

func clear_path(p:Vector3,goal:Vector3)->bool:
    var steps=maxi(1,ceili(p.distance_to(goal)/.52))
    for i in range(1,steps+1):
        var q=p.lerp(goal,float(i)/steps)
        var horizontal=Wild.pos(q)
        if Wild.soil(horizontal)>q.y-.09:return false
        if Wild.resolve(horizontal,-.093,q.y).distance_squared_to(horizontal)>.007:return false
    return true
