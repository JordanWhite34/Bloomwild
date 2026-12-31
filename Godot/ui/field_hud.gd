extends RefCounted
# Field view shares the same actions and hit-test surface as the full HUD.
# All positions are logical canvas units. Godot scales once for Retina.
const INK=Color("f7f6ef")
const ASH=Color("121516")
const EMBER=Color("edb88c")
const SAND=Color("edd3a0")
const PINE=Color("b9e0ca")
const PERIL=Color("ff886d")
const TAPE=["N","NE","E","SE","S","SW","W","NW"]
const ACTIVE=["bite","sing","dash","sense","call","technique","cycle"]
var actions=.91
var nutrition=.0
var guided=1.
var cue_id=""
var cue_age=0.
var cue_rows=[]
var once={}
var exposure=.0
var food=-1.
var last_dna=-1
var recent_gain=0
var flash_gain=.0
var rewards=.0
var previous_hp=-1.
var peak_hp=.0
var wound=.0
var last_guide=""
var next_goal=.0
var grace=.0
var band:GradientTexture2D
var shade:GradientTexture2D
var pennant:GradientTexture2D
var epic_shown=false
var bloom_site=""
var bloom_until=.0

func _init():
    band=falloff(.34)
    shade=falloff(.65)
    pennant=falloff(.808)
    pennant.gradient.offsets=PackedFloat32Array([.0,.476,.758,1.])

func falloff(alpha:float)->GradientTexture2D:
    var image=GradientTexture2D.new()
    image.width=128
    image.height=48
    image.fill=GradientTexture2D.FILL_RADIAL
    image.fill_from=Vector2(.5,.5)
    image.fill_to=Vector2(1.,.5)
    var colors=Gradient.new()
    colors.colors=PackedColorArray([Color(ASH,alpha),Color(ASH,alpha*.81),Color(ASH,alpha*.32),Color(ASH,.0)])
    colors.offsets=PackedFloat32Array([.0,.38,.68,1.])
    image.gradient=colors
    return image

func reset():
    actions=.91
    nutrition=.0
    guided=1.
    cue_id=""
    cue_age=.0
    cue_rows=[]
    once.clear()
    exposure=.0
    food=-1.
    last_dna=-1
    rewards=.0
    recent_gain=0
    flash_gain=.0
    previous_hp=-1.
    peak_hp=.0
    wound=.0
    last_guide=""
    next_goal=.0
    grace=.0
    epic_shown=false
    bloom_site=""

# Hints use the existing Journey and Evolve controls. They never move a
# marker, change an active job or equip a part on the animal in the field.
static func free_roam(w)->bool:
    if not Wild.settings.hints or not w.can_edit or w.epic.present or w.aloft:return false
    if w.prowl.active or w.nacre.active or w.outing.active or visiting(w):return false
    return not w.orders.scouting and not w.route and not w.waypoint and not w.offering.site

static func early_path(w)->bool:
    if w.p.stage!=2 or not w.guiding or w.p.first_route or w.p.tracked_goal>=0:return false
    var g=w.guide
    return g.get("kind")=="discover" and g.have>=3 and g.have<g.total and free_roam(w)

func preview_part(w)->String:
    if not bloom_site or w.clock>=bloom_until or not free_roam(w):return ""
    if bloom_site not in w.p.blooms or bloom_site not in Wild.book.trials:return ""
    var part=Wild.book.trials[bloom_site].part
    if not part in w.player.owned or w.form[Wild.book.parts[part].slot]==part:return ""
    return part

func advance(h,dt:float):
    if Wild.settings.hud!="Field":return
    var w=h.w
    var p=w.player
    var target=w.guide
    var step=target.get("label","")
    var active=h.hover in ACTIVE or w.battle>0. or w.scanned>0. or not w.trial.is_empty()
    if active:
        grace=1.55
    else:
        grace=maxf(.0,grace-dt)
        for key in w.cooldown:
            if key in ACTIVE and w.cooldown[key]>.0:grace=maxf(.45,grace)
    if last_guide!=step and last_guide:next_goal=4.3
    flash_gain=maxf(.0,flash_gain-dt)
    if last_dna!=-1 and p.dna!=last_dna:
        rewards=3.6
        if p.dna>last_dna:
            recent_gain=(recent_gain if flash_gain>1.08 else 0)+int(p.dna-last_dna)
            flash_gain=2.16
        else:
            flash_gain=.0
            recent_gain=0
    if food>=.0 and p.food>food+.45:exposure=4.1
    if not Wild.settings.reduce_motion and previous_hp>=.0 and p.health<previous_hp-.35:
        peak_hp=maxf(peak_hp,previous_hp) if wound>.0 else previous_hp
        wound=.93
    if h.hover in ["vital0","vital1","vital2","food","pouch"]:exposure=1.8
    last_guide=step
    last_dna=p.dna
    food=p.food
    previous_hp=p.health
    next_goal=maxf(.0,next_goal-dt)
    wound=maxf(.0,wound-dt)
    rewards=maxf(.0,rewards-dt)
    exposure=maxf(.0,exposure-dt)
    var smoothing=1. if Wild.settings.reduce_motion else 1.-exp(-dt*9.)
    var fresh=w.p.elapsed<16. and w.p.stage==0
    var intensity=1. if active or grace>.0 else .82 if fresh else .532
    actions=lerpf(actions,intensity,smoothing)
    nutrition=lerpf(nutrition,1. if p.food<34. or exposure>0. or w.scanned>.0 else .0,smoothing)
    guidance(h,dt,active)

# One tip at a time. Nothing stops the simulation or intercepts a click.
# Wait for movement if the camera has not left the very first view.
func next_tip(h)->String:
    var w=h.w
    if not Wild.settings.hints or w.p.lesson>=0:return ""
    if w.outing.active or w.outing.offered(w) or w.dive.active or preload("res://ui/dive_meter.gd").offer(h):return ""
    if w.coldlight.guest or visiting(w):return ""
    if w.has_wings() and w.b.jump<3.7 and not w.b.glide and w.near.get("tag")=="spring" and not w.route and w.Updrafts.unoccupied(w):return "wind"
    if w.prowl.active:return ""
    if ("gallop" not in once and w.gallop.weight>.2 and not w.b.glide and w.gallop.available(w)
        and not w.near and not w.epic.present and w.ranges.migration.joined<0):
        return "gallop"
    if not w.guiding:return ""
    if w.duet or w.epic.present or w.trial or w.ranges.job or w.battle>0. or w.down or w.waypoint or w.route:return ""
    var step=w.guide.get("kind","")
    if w.p.stage>1 or (w.p.stage==1 and step=="friend" and once.has("friend")):
        if "prowl" not in once and not w.p.voices and not w.b.swim and not w.b.jump and not w.sprinting:
            var animal=w.near if w.near.get("tag")=="animal" else w.focus
            if animal and animal.get("tag")=="animal" and animal.mode!="sleep" and w.prowl.eligible(animal) and animal.pos.distance_squared_to(w.player.pos)<144.:return "prowl"
        return ""
    if w.p.stage==0 and w.p.elapsed<2.1 and not w.p.eaten:return "move"
    if step=="food" and w.p.elapsed<64.:
        if w.near.get("tag")=="food" and w.near.get("type")=="sunfruit":return ""
        if not w.p.eaten and not w.started:return "move"
        if h.pin and h.pin.pos.distance_squared_to(w.player.pos)<65.61:return "forage"
        if w.p.eaten:return "sense"
        return "marker"
    if step=="meet":return "hail" if w.p.elapsed<104. else ""
    if w.p.stage!=1:return ""
    if step=="friend":
        if w.near.get("tag")=="animal" and w.near.role!="young" and not w.near.ally:return "friend"
        if h.pin and h.pin.pos.distance_squared_to(w.player.pos)<112.:return "friend"
    if step=="adapt" and w.can_edit:return "parts"
    return ""

static func instructions(id:String,pad:bool)->Array:
    match id:
        "move":return [["LS","Move"],["RS","Look"],["LT","Sprint"],["A","Jump"]] if pad else [["WASD","Move"],["Drag","Look"],["Shift","Sprint"],["Space","Jump"]]
        "forage":return [["Left" if pad else "F","Approach and eat the orange fruit"]]
        "sense":return [["LB" if pad else "Q","Reveal more fruit and tracks"]]
        "marker":return [["LB" if pad else "Q","Look for the gold marker"]]
        "hail":return [["Up" if pad else "Y","Call out and listen for a reply"]]
        "prowl":return [["Hold LB" if pad else "Hold Q","Creep behind an adult and stop to hear its call"]]
        "friend":return [["RB","Sing"],["RT","Bite"],["Down","Offer fruit"]] if pad else [["2","Sing"],["1","Bite"],["R","Offer fruit"]]
        "gallop":return [["LT" if pad else "Shift","Hold to gallop"],["A" if pad else "Space","Clear a rock or stream for speed"]]
        "wind":return [["A" if pad else "Space","Hold to climb, then steer away to glide"]]
        "parts":return [["LT + View","Open the parts shop"]] if pad else [["V","Choose a part, then click or drag to fit it"]]
    return []

func guidance(h,dt:float,active:bool):
    var id=next_tip(h)
    if not id:
        cue_rows=[]
        guided=.0
        return
    if id!=cue_id:
        cue_id=id
        cue_age=.0
    var show=not active and not h.headlines and id not in once
    if show and h.w.started:
        cue_age+=dt
        if cue_age>(11. if id=="forage" else 7.5) and id!="move":
            once[id]=true
            show=false
    cue_rows=instructions(id,h.pad)
    var target=1. if show else .0
    if Wild.settings.reduce_motion or not h.w.started:guided=target
    else:guided=move_toward(guided,target,dt*5.)

func paint_guide(h,center:float,y:float):
    if guided<=.02 or not cue_rows:return
    var span=-21.
    for pair in cue_rows:
        span+=maxf(25.,h.width(pair[0],14,h.NUM)+18.)+8.+h.width(pair[1],16,h.NUM)+21.
    var left=center-span*.5
    var ink=Color(INK,guided)
    h.slab(left-17.,y-22.,span+34.,44.,Color("0b1415",.83*guided),Color(INK,.15*guided),22)
    for pair in cue_rows:
        var k=maxf(25.,h.width(pair[0],14,h.NUM)+18.)
        h.slab(left,y-12.,k,24.,Color(INK,.135*guided),Color(INK,.31*guided),6)
        h.label(pair[0],left+k*.5,y-10.,14,ink,h.NUM,1,0)
        left+=k+8.
        left+=h.label(pair[1],left,y-11.,16,ink,h.NUM,0,0)+21.

# The visitor is a real member of a shoal, not a combat target.
# Avoid offering a second conversation with a creature on either bank.
static func visiting(w)->bool:
    return w.coldlight.guest!=null or (not w.outing.active and Wild.settings.hints and w.coldlight.prompt and w.coldlight.available(w) and not w.route and not w.down)

func ray_prompt(h,subtle:bool):
    var c=h.w.coldlight
    if c.answered:return
    var inviting=c.guest==null
    var center=h.dims.x*.5
    var y=h.dims.y-(104. if subtle else 160.)
    var text="Call the Veilray" if inviting else "Float still"
    var key="Up" if h.pad else "Y"
    var cap=maxf(25.,h.width(key,14,h.NUM)+18.) if inviting else .0
    var width=68.+cap+h.width(text,16)
    var dual=inviting and preload("res://ui/dive_meter.gd").offer(h)
    if dual:preload("res://ui/dive_meter.gd").invite(h,subtle,true)
    var left=center-width-6. if dual else center-width*.5
    if dual:y=h.dims.y-(116. if subtle else 164.)
    var hot=inviting and h.hit("hail",Rect2(left,y-22.,width,44.),"Release movement after calling")
    var tone=INK if hot else c.TINT
    h.slab(left,y-22.,width,44.,Color("123638e1") if hot else Color("0b1415d6"),Color(tone,.66 if hot else .29),22)
    left+=18.
    if inviting:
        h.slab(left,y-12.,cap,24.,Color(INK,.135),Color(INK,.31),6)
        h.label(key,left+cap*.5,y-10.,14,INK,h.NUM,1,0)
        left+=cap+6.
    var at=Vector2(left+10.,y)
    if inviting:h.glyph("fish",at.x,at.y,19.,tone)
    else:
        h.arc(at,10.,Color(tone,.22),1.,2.)
        h.arc(at,10.,tone,clampf(c.near/c.STILL,.0,1.),2.6)
        h.circle(at,2.8,tone)
    h.label(text,left+28.,y-11.,16,INK,h.NUM,0,0)

func tree_prompt(h,subtle:bool)->bool:
    var w=h.w
    if not Wild.settings.hints or w.trial or w.ranges.job or w.destination or w.route or w.down or w.near:return false
    var ride=w.wind.canopy
    var site=ride.cue(w)
    if not site:return false
    var d=w.player.pos.distance_to(site.point)
    var title=site.name+"   ·   "+str(ceili(d))+" m"
    if d<ride.RADIUS:
        title="Fit wings to rise" if not w.has_wings() else "Stand still and hold "+("A" if h.pad else "Space")+" to rise"
    var size=h.width(title,16,h.NUM)+56.
    var center=h.dims.x*.5
    var y=h.dims.y-(119. if subtle else 164.)
    h.slab(center-size*.5,y-20.,size,40.,Color("142523ed"),Color(ride.TINT,.26),20)
    h.glyph("tree",center-size*.5+22.,y,20.,ride.TINT,true)
    h.label(title,center-size*.5+39.,y-11.,16,INK,h.NUM,0,0)
    return true

func paint(h,boss:bool):
    epic_shown=boss
    if not boss:compass(h)
    vitality(h)
    if boss:
        if h.w.party:pack(h)
        return
    field_menu(h)
    if h.w.party:pack(h)
    var meeting=visiting(h.w)
    if not meeting:
        if h.w.outing.targets(h.w):pass
        elif not h.w.trial and not h.w.ranges.job:objective(h)
        elif not boss:h.challenge()
    action_strip(h)
    if meeting:ray_prompt(h,true)
    elif preload("res://ui/dive_meter.gd").offer(h):preload("res://ui/dive_meter.gd").invite(h,true)
    elif not tree_prompt(h,true):yearling(h,true)
    prompts(h)

func shadow(h,center:Vector2,width:float,height:float,strong=false,alpha=1.):
    var size=Vector2(width,height)
    h.draw_texture_rect(shade if strong else band,Rect2(center-.5*size,size),false,Color(1.,1.,1.,alpha))

func diamond(h,at:Vector2,size:float,c:Color,solid=false):
    var pts=PackedVector2Array([at+Vector2.UP*size,at+Vector2.RIGHT*size,at+Vector2.DOWN*size,at+Vector2.LEFT*size,at+Vector2.UP*size])
    h.draw_polyline(pts,Color(ASH,c.a*.79),3.8,true)
    h.draw_polyline(pts,c,1.43,true)
    if solid:h.tile(at,size*.51,c)
    else:h.circle(at,1.51,c)

func line(h,a:Vector2,b:Vector2,tint:Color,thick=1.):
    h.draw_line(a+Vector2.DOWN,b+Vector2.DOWN,Color(ASH,.74*tint.a),thick+1.14,true)
    h.draw_line(a,b,tint,thick,true)

# Heading zero looks down -Z. A right turn makes camera yaw negative.
static func bearing(yaw:float)->float:
    return fposmod(-yaw,TAU)

static func direction(yaw:float,delta:Vector2)->float:
    if delta.length_squared()<.00001:return .0
    return wrapf(atan2(delta.x,-delta.y)-bearing(yaw),-PI,PI)

func compass(h):
    var x=h.dims.x*.5
    var y=32.
    var yaw=h.view.cam.heading
    var width=minf(198.,h.dims.x*.113)
    var half_angle=PI*.438
    var rate=width/half_angle
    var pointer=Vector2(x,y+7.)
    var box=Rect2(x-width-8.,6.,width*2.+16.,50.)
    var heading=bearing(yaw)
    var name=h.w.location_name()
    var compass_text=name+"   ·   %03d°   ·   Map  [M]"%(roundi(rad_to_deg(heading))%360)
    var hot=h.hit("map",box,compass_text)
    shadow(h,Vector2(x,y-14.),width*2.82,98.,true,.721)
    for i in 64:
        var angle=wrapf(i*PI/32.-heading,-PI,PI)
        if absf(angle)>half_angle:continue
        var px=x+angle*rate
        var opacity=1.-smoothstep(.79,1.,absf(angle)/half_angle)
        var major=i%8==0
        var length=8. if major else 5. if i%4==0 else 2.32
        line(h,Vector2(px,y),Vector2(px,y-length),Color(INK,opacity*(.9 if major else .58)),1.23 if major else .84)
        if major:
            var index=i>>3
            var n=16 if index%2==0 else 14
            var tone=Color(INK,opacity*(1. if index%2==0 else .823))
            h.label(TAPE[index],px,y-30.+(16-n),n,tone,h.NUM,1,3)
    for k in 24:
        var left=x-width+width*k/12.
        var alpha=(1.-smoothstep(.57,1.,absf(k+.5-12.)/12.))*.71
        line(h,Vector2(left,y),Vector2(left+width/12.,y),Color(INK,alpha),.81)
    var c=SAND if hot else INK
    line(h,pointer+Vector2(-5.,3.),pointer+Vector2(0,-2.),c,1.84)
    line(h,pointer+Vector2(0,-2.),pointer+Vector2(5.,3.),c,1.84)
    var reply=h.w.contact_call
    if reply.speaker and reply.until>h.w.clock:
        var track=direction(yaw,reply.side-h.w.player.pos)
        var tx=x+clampf(track*rate,-width,width)
        var age=h.w.clock-reply.after
        var fade=smoothstep(.0,.174,age)*(1.-smoothstep(-.72,.0,h.w.clock-reply.until))
        var q=Vector2(tx,y+27.)
        var hue=Color(SAND if reply.familiar else INK,fade)
        if absf(track)>=half_angle:
            var tip=q+Vector2(signf(track)*19.,.0)
            for sign_y in [-1.,1.]:line(h,tip+Vector2(-5.*signf(track),sign_y*4.),tip,hue,1.43)
        for j in range(-3,4):
            var v=(1.-.195*absf(j))*(4.19+3.77*sin((.0 if Wild.settings.reduce_motion else age*13.74)+j*1.72))
            var point=q+Vector2(j*3.,0.)
            line(h,point-Vector2(0.,v),point+Vector2(0.,v),hue,1.712)
        h.label(reply.animal_name,tx,y+39.,14,hue,h.NUM,1,3)
    if h.pin.is_empty() or h.w.trial:return
    var offset=h.pin.pos-h.w.player.pos
    if offset.length()<.76:return
    var aim=direction(yaw,offset)
    var pos=Vector2(x+clampf(aim*rate,-width,width),y+1.)
    diamond(h,pos,5.95,SAND,true)
    if absf(aim)>half_angle:
        var far=pos+Vector2(12.*signf(aim),.0)
        line(h,far,far+Vector2(-3.8*signf(aim),3.8),SAND,1.61)
        line(h,far,far+Vector2(-3.8*signf(aim),-3.8),SAND,1.61)

func epic_bar(h,epic):
    var x=h.dims.x*.5
    var scale=clampf(h.dims.x*.379,422.,674.)
    var start=x-.5*scale
    var title=epic.title if epic.title else "Ridgeback Colossus"
    shadow(h,Vector2(x,23.),scale*1.52,142.,true)
    h.label("EPIC  —  "+title,x,7.,18,INK,h.NUM,1,4)
    h.slab(start-2.,34.,scale+4.,15.,Color("190e0ee8"),Color("e1ccacba"),2)
    var frac=clampf(epic.hp/maxf(1.,epic.max_hp),.0,1.)
    var span=(scale-3.)*frac
    if span>.001:
        h.draw_rect(Rect2(start+1.5,37.,span,9.),Color("ae251e"))
        h.draw_rect(Rect2(start+1.5,37.,span,2.),Color("e04e3f"))
        h.draw_rect(Rect2(start+1.5,39.,span,4.5),Color("cb382a"))
    line(h,Vector2(start+2.,49.),Vector2(start+scale-2.,49.),Color("efe7d55d"))
    if epic.warning:
        var urgent=epic.urgent and not epic.hit and epic.warning==epic.evasion
        var size=22 if urgent else 18
        # Shoulder and direction names need more room than single keycaps.
        var available=minf(h.dims.x-64.,maxf(scale-14.,526.))
        var warning=h.fit(h.controls(epic.warning),available,size,h.NUM)
        var warning_width=h.width(warning,size,h.NUM)
        shadow(h,Vector2(x,72.),warning_width+140.,64.,true)
        if urgent:
            diamond(h,Vector2(x-warning_width*.5-16.,68.),4.28,SAND,true)
            diamond(h,Vector2(x+warning_width*.5+16.,68.),4.28,SAND,true)
        h.label(warning,x,53. if urgent else 55.,size,SAND if urgent else Color("ffe5cd"),h.NUM,1,4)

# A suggested fossil is a direction, not the only route to level four.
# Replace the ordinary objective in place until the player picks a path.
static func choosing_path(w)->bool:
    return w.p.stage==2 and w.guiding and not w.p.first_route and w.p.tracked_goal<0 and w.guide.get("choice",false) and not w.waypoint and not w.orders.scouting and not w.trial and not w.ranges.job

static func practice_cue(h)->String:
    var w=h.w
    if w.guide.get("kind")!="practice" or not w.guiding or w.waypoint or w.orders.scouting or w.trial or w.ranges.job:return ""
    if not h.pin:return h.controls("V   ·   Fit a move") if w.can_edit else ""
    return h.controls(h.pin.get("type",""))

func objective(h):
    var w=h.w
    var g=w.guide
    var pin=h.pin
    var route=(w.waypoint or pin.has("offering")) and pin and not w.ranges.job and not w.orders.scouting
    var task=pin.title if route else g.get("label",w.chapter.title)
    var progress=""
    var choosing=choosing_path(w)
    var early=early_path(w)
    var move_cue=practice_cue(h)
    if choosing:
        task="Choose a path"
        progress="LT + Right" if h.pad else "L"
    elif w.orders.scouting:
        task="Follow "+pin.title
        progress="%d m"%ceili(w.orders.plant.pos.distance_to(w.player.pos))
    elif route:progress="LT + Up" if h.pad else "M"
    elif g.get("total",0)>1:progress="%d/%d"%[g.have,g.total]
    var top=33.
    var edge=h.dims.x-31.
    var cap=clampf(h.dims.x*.179,218.,286.)
    var width=h.width(progress,16,h.NUM)+15. if progress else 0.
    var title=h.fit(task,cap-width,18,h.NUM)
    var length=h.width(title,18,h.NUM)+width
    var x=edge-maxf(230.,length)
    var tip="Journey log  [L]"
    if pin.has("offering"):tip=h.controls(pin.description+"\nMap   [M]")
    elif choosing or early:tip=h.controls("Dig for fossils, help a wild nest or use two moves.\n"+tip)
    elif g and not route:tip=h.controls(g.hint)+"\n"+tip
    var target_height=51.
    if early:target_height=78. if pin else 56.
    var hot=h.hit("map" if route else "goals",Rect2(x-32.,top-9.,edge-x+42.,target_height),"View route   ·   M" if route and not pin.has("offering") else tip)
    shadow(h,Vector2(x+length*.5-4.,top+9.),length+199.,113.,true,.798)
    diamond(h,Vector2(x-19.,top+12.),8.,SAND if hot else INK,true)
    h.label(title,x,top,18,SAND if hot else INK,h.NUM,0,4)
    if progress:h.label(progress,x+length,top+2.,16,SAND if next_goal>0. else INK,h.NUM,2,4)
    var y=top+28.
    if choosing:
        h.label("Fossils, nest help or body moves",x,y,14,SAND,h.NUM,0,3)
        y+=22.
    elif move_cue:
        var distance=("   ·   "+("%d m"%ceili(pin.pos.distance_to(w.player.pos)))) if pin else ""
        h.label(h.fit(move_cue,cap-h.width(distance,14,h.NUM),14,h.NUM)+distance,x,y,14,SAND,h.NUM,0,3)
        y+=22.
    elif w.orders.scouting:
        h.label("Waiting for you" if w.orders.looking_back else "Tracking sunfruit",x,y,14,SAND,h.NUM,0,3)
        y+=22.
    elif pin and pin.has("offering"):
        var dist=pin.pos.distance_to(w.player.pos)
        var cue=pin.type
        if w.offering.picking(w):cue=h.controls("F   ·   Eat sunfruit")
        var distance="   ·   %d m"%ceili(dist)
        h.label(h.fit(cue,cap-h.width(distance,14,h.NUM),14,h.NUM)+distance,x,y,14,INK,h.NUM,0,3)
        y+=22.
    elif pin:
        var dist=pin.pos.distance_to(w.player.pos)
        var detail=("%d m"%ceili(dist)) if dist<999.5 else ("%.2f km"%(dist*.001))
        if not route and pin.title.to_lower() not in title.to_lower():
            detail=h.fit(pin.title,cap-74.,14)+"   ·   "+detail
        h.label(detail,x,y,14,Color(INK,.924),h.NUM,0,3)
        y+=22.
    if early:
        var shortcut="LT + Right" if h.pad else "L"
        h.label("Choose a path    "+shortcut,x,y,15,SAND,h.NUM,0,3)
        y+=23.
    y=maxf(y,top+44.)
    if w.Instincts.next_choice(w.p)>=0 and (not h.headlines or h.headlines[0].icon!="level"):
        var active=h.hit("instincts",Rect2(x-23.,y,edge-x+34.,30.),"Choose an instinct  [K]")
        h.glyph("adaptation",x-11.,y+15.,17.,INK if active else SAND,true)
        h.label("Pick an instinct    LT + Down" if h.pad else "Choose an instinct    K",x+5.,y+4.,15,INK if active else SAND,h.NUM,0,3)
        y+=30.
    elif w.Skills.ready(w.p) and w.can_edit:
        var active=h.hit("skills",Rect2(x-23.,y,edge-x+34.,30.),"Open the skill tree  [6]")
        h.glyph("level",x-11.,y+15.,17.,INK if active else SAND,true)
        h.label("Spend a skill point    View" if h.pad else "Spend a skill point    6",x+5.,y+4.,15,INK if active else SAND,h.NUM,0,3)
        y+=30.
    if w.ranges.offer:
        var info=w.ranges.offer
        var text="Track a nearby encounter  ·  "+w.ranges.dens[info.id].title
        var active=h.hit("invitation",Rect2(x-28.,y+4.,edge-x+39.,48.),text)
        var col=INK if active else SAND
        h.glyph(info.icon,x-16.,y+18.,19.,col,true)
        h.label(h.fit(info.title,edge-x,16),x,y+5.,16,col,h.NUM,0,4)
        h.label("Nearby   ·   %d m"%ceili(info.pos.distance_to(w.player.pos)),x,y+29.,14,INK,h.NUM,0,3)

func gauge(h,x:float,y:float,wide:float,amount:float,color:Color,alpha:float):
    var span=wide*clampf(amount,.0,1.)
    h.draw_rect(Rect2(x-.5,y-3.9,wide+1.,7.8),Color(ASH,.681*alpha))
    h.draw_rect(Rect2(x,y-2.83,wide,5.66),Color(INK,.174*alpha))
    if span>.01:
        h.draw_rect(Rect2(x,y-2.66,span,5.32),Color(color,alpha))
        h.draw_rect(Rect2(x,y-2.66,span,.79),Color(Color.WHITE,.85*alpha))

func bolt(h,p:Vector2,c:Color):
    var steps=PackedVector2Array([p+Vector2(4.,-9.),p+Vector2(-7,1.),p+Vector2(-1.,1.),p+Vector2(-3.,9.),p+Vector2(7.,-2.),p+Vector2(1.,-2.)])
    var outline=steps.duplicate()
    outline.append(steps[0])
    h.draw_polyline(outline,Color(ASH,.68),2.02,true)
    h.draw_colored_polygon(steps,c)
    h.draw_polyline(outline,c,.71,true)

func vitality(h):
    var w=h.w
    var p=w.player
    var y=h.dims.y-59.
    var x=71.
    var wide=clampf(h.dims.x*.124,172.,238.)
    var at=Vector2(x-17.,y)
    var hot=h.hit("vital0",Rect2(x-31.,y-10.,wide+38.,21.),"Life   %d / %d   ·   Rest at your nest"%[ceili(p.health),w.health_max])
    var energy=h.hit("vital2",Rect2(x-31.,y+11.,wide+38.,22.),"Stamina   %d / 100   ·   Shift to sprint"%ceili(p.stamina))
    var tint=PERIL if p.health<w.health_max*.25 else SAND if hot else INK
    var stamina=EMBER if p.stamina<17. else INK if energy else Color("e5e8e1")
    shadow(h,Vector2(x+wide*.38,y+8.),wide+215.,136.,true,.81)
    line(h,at+Vector2.LEFT*8.,at+Vector2.RIGHT*8.,Color(ASH,.67),7.5)
    line(h,at+Vector2.UP*8.,at+Vector2.DOWN*8.,Color(ASH,.67),7.5)
    h.draw_rect(Rect2(at.x-8.5,at.y-2.61,17.,5.22),tint)
    h.draw_rect(Rect2(at.x-2.61,at.y-8.5,5.22,17.),tint)
    bolt(h,at+Vector2(0.,22.),stamina)
    if wound>.0 and not Wild.settings.reduce_motion:
        var end=wide*clampf(peak_hp/w.health_max,.0,1.)
        var fill=wide*clampf(p.health/w.health_max,.0,1.)
        var fade=smoothstep(.0,.64,wound)
        if end>fill:h.draw_rect(Rect2(x+fill,y-2.66,(end-fill)*fade,5.32),Color(PERIL,fade))
    gauge(h,x,y,wide,p.health/w.health_max,tint,1.)
    gauge(h,x,y+22.,wide,p.stamina/100.,stamina,.931)
    if nutrition>.04:
        var pos=Vector2(x-17.,y-23.)
        var red=p.food<18.
        var ink=PERIL if red else SAND if p.food<34. else INK
        h.glyph("meat",pos.x,pos.y,17.,Color(ink,nutrition),true)
        gauge(h,x,y-23.,wide,p.food/100.,ink,nutrition)
        h.hit("vital1",Rect2(x-31.,y-34.,wide+38.,23.),"Nutrition   %d / 100   ·   Eat with F"%ceili(p.food))
    if p.food<34.:
        var text="Find food" if not w.scanned else "Eat nearby food"
        var key="sense" if not w.scanned else "food"
        if w.can_snack() and not w.find_meal():
            text="Eat from pouch"
            key="food"
        var flash=SAND if p.food>=18. else PERIL
        var active=h.hit(key,Rect2(x-32.,y-74.,wide+41.,38.),"Choose a sunfruit from your pouch" if text=="Eat from pouch" else "Sense nearby food with Q. Eat with F.")
        var k=("LB" if key=="sense" else "Left") if h.pad else ("Q" if key=="sense" else "F")
        h.label(k+"    "+text,x-24.,y-63.,15,INK if active else flash,h.NUM,0,4)
    if h.saving>.0:
        var fade=minf(1.,h.saving*2.1)
        h.glyph("save",x+wide+24.,y+12.,16.,Color(INK,fade),true)
    if h.hover.begins_with("vital"):
        h.label("%d / %d"%[ceili(p.health),w.health_max],x+wide+11.,y-9.,14,INK,h.NUM,0,4)
        h.label("%d / 100"%ceili(p.stamina),x+wide+11.,y+13.,14,INK,h.NUM,0,4)

func in_flight(h):
    var wind=h.w.tailwind
    var center=h.dims.x*.5
    var right=h.dims.x-36.
    var high=h.dims.y-74.
    var caught=wind.caught
    var waiting=wind.index
    field_menu(h)
    shadow(h,Vector2(right-90.,26.),359.,114.,true,.91)
    h.label("Homeward flight",right-214.,23.,18,INK,h.NUM,0,4)
    h.label("%d / 9"%caught,right,23.,18,PINE if wind.happy>.0 else INK,h.NUM,2,4)
    for i in 9:
        var at=Vector2(right-206.+24.9*i,64.)
        var good=wind.hits&(1<<i)
        diamond(h,at,6.46 if waiting==i else 4.73,SAND if waiting==i else PINE if good else Color(INK,.38 if i<waiting else .76),good or waiting==i)
    if not wind.incoming:
        var aim=wind.current(waiting,wind.age)-h.w.player.pos
        var angle=atan2(-aim.x,maxf(1.,aim.y))
        var radius=clampf(h.dims.x*.22,194.,421.)
        var x=center+clampf(angle*radius*1.19,-radius,radius)
        var dest=Vector2(x,43.)
        shadow(h,dest,164.,83.,true,.76)
        h.glyph("wind",x-22.,43.,21.,SAND,true)
        h.label("%d m"%ceili(aim.length()),x-6.,32.,16,INK,h.NUM,0,4)
        if absf(angle)>.78:
            var arrow=dest+Vector2(54.*signf(angle),.0)
            for q in [-1.,1.]:line(h,arrow,arrow+Vector2(-6.*signf(angle),q*5.),SAND,2.21)
    var text="A / D   Steer      W / S   Speed      Space   Flap      E   Leave"
    if h.pad:text="LS   Steer and change speed      A   Flap      X   Leave"
    if wind.incoming:text="Landing at home"
    elif not Wild.settings.hints or wind.age>10.:
        text="Flap   "+("A" if h.pad else "Space")+"      Leave   "+("X" if h.pad else "E")
    var size=h.width(text,16,h.NUM)
    h.slab(center-size*.5-19.,high-7.,size+38.,40.,Color("101b1ce3"),Color("ffffff21"),20,1)
    h.label(text,center,high+1.,16,INK,h.NUM,1,2)
    if not wind.incoming:
        var label="Current caught" if wind.happy>.65 else "Missed current" if wind.miss>.39 else ""
        if label:
            shadow(h,Vector2(center,high-33.),201.,58.,true,.69)
            h.label(label,center,high-46.,17,PINE if wind.happy>.65 else INK,h.NUM,1,4)
        var resting=wind.cool>.0 or h.w.player.stamina<18.
        h.glyph("feather",41.,high+12.,24.,Color(INK,.59) if resting else INK,true)
        gauge(h,62.,high+12.,134.,h.w.player.stamina*.01,PINE if not resting else INK,1.)

func field_menu(h):
    var active=h.hover in ["pause","sound","journal"]
    var tone=Color(INK,1. if active else .759)
    var y=41.
    shadow(h,Vector2(78.,y),211.,82.,true,.63 if active else .461)
    for i in 3:
        var x=44.+36.*i
        var key=["pause","journal","sound"][i]
        var icon=["menu","book","sound" if Wild.settings.sound else "muted"][i]
        var tip=["Pause   ·   Esc","Field guide   ·   J","Mute or restore sound   ·   U"][i]
        var hot=h.hit(key,Rect2(x-17.,y-19.,34.,38.),tip)
        h.glyph(icon,x,y,20.,SAND if hot else tone,true)
    if h.can_show_clock():
        h.rest_clock(143.,y)
    elif active or h.w.scanned>0.:
        var detail="Day %d    %s"%[h.w.days,h.clock_label(h.w.day*1440.,true)]
        h.label(detail,145.,y-11.,15,INK,h.NUM,0,4)

func pack(h):
    var w=h.w
    var y=90.
    var x=50.
    for animal in w.party:
        var a=w.fauna[animal.kind]
        var hurt=w.orders.recovering.has(animal.kind)
        var active=w.orders.runner.get("id")==animal.id
        var health=clampf(animal.hp/a.health,.0,1.)
        var tip=a.name+"   ·   "+a.gift
        if animal.hp<a.health and not w.trial:tip+="\nPet your companion to restore 12 health."
        var hot=h.hit("pack-"+animal.kind,Rect2(x-20.,y-20.,40.,40.),tip,animal.kind)
        var center=Vector2(x,y)
        h.circle(center,19.,h.ALMOST)
        h.disc(w.stock.face(animal.kind),center,16.7)
        h.arc(center,18.,INK if hot else PERIL if hurt else SAND if active else PINE,health,1.63)
        if hurt or active:
            h.circle(center+Vector2(14.,13.),9.3,h.ALMOST)
            h.glyph("heart" if hurt else "fruit",x+14.,y+13.,12.,PERIL if hurt else SAND)
        x+=45.
    var order=w.orders.option(w)
    if not order:return
    var row=h.PACK_COMMAND[order]
    var busy=order in ["bringing","resting","healing"]
    var hot=h.hit("pack",Rect2(x-17.,y-18.,134.,36.),row[2])
    h.slab(x-17.,y-17.,134.,34.,Color("172626de") if hot else Color("111817c7"),Color(INK,.6 if hot else .26),4)
    var label=row[0]
    if busy:
        h.glyph(row[1],x+3.,y,18.,PINE)
        if order=="resting":label+="  %ds"%ceili(maxf(.0,w.orders.ready-w.p.elapsed))
    else:h.label("RS" if h.pad else "G",x+1.,y-10.,15,SAND,h.NUM,1,2)
    h.label(h.fit(label,94.,15),x+18.,y-10.,15,INK,h.NUM,0,2)

func action_strip(h):
    var w=h.w
    var move=w.special.active
    var call_id=w.instinct_call
    var entries=["bite","sing","dash","sense"]
    if call_id:entries.append("call")
    if move:entries.append("technique")
    if move and w.special.choices.size()>1:entries.append("cycle")
    var center=h.dims.x*.5
    var pitch=minf(57.,(h.dims.x-722.)/entries.size())
    var y=h.dims.y-44.
    var span=entries.size()*pitch
    var fighting=w.battle>0. or epic_shown or not w.trial.is_empty()
    var bright=fighting or h.hover in ACTIVE
    var alpha=1. if bright else actions
    shadow(h,Vector2(center,y+3.),span+114.,89.,true,alpha*.886)
    for i in entries.size():
        var action=entries[i]
        var x=center+(i-(entries.size()-1)*.5)*pitch
        var icon=action
        var label=action.capitalize()
        var key=str(i+1)
        var tip=""
        var blocked=false
        var active=false
        if i<4:
            tip=h.ACTION_HELP[i]%w.power if i==0 else h.ACTION_HELP[i]%w.voice_range if i==1 else h.ACTION_HELP[i] if i==2 else h.ACTION_HELP[i]%w.sense_range
            active=w.b.bite>.0 if i==0 else w.b.sing>.0 if i==1 else w.b.dash>.0 if i==2 else w.scanned>.0
        elif action=="call":
            var call_info=w.Instincts.INDEX[call_id]
            label=call_info[0]
            icon=call_info[1]
            tip=call_info[2].replace(". ",".\n")
            active=w.b.gust>.0
        else:
            var choice=move
            if action=="cycle":
                var keys=w.special.choices.keys()
                choice=keys[(keys.find(move)+1)%keys.size()]
            var info=w.Moves.INDEX[choice]
            key="X" if action=="technique" else "Z"
            label=info[0]
            icon=info[1]
            if action=="cycle":
                tip="Z   ·   Switch to "+label+"\n"+info[2]
                label="Switch"
            else:
                active=w.special.running(move)
                blocked=w.special.barred(w,move)
                tip=Wild.book.parts[w.special.choices[move]].title+"   ·   %.1f s recovery"%w.Moves.cooldown_for(w.p,move)+"\n"+info[2]
                if blocked:tip+="\nAvailable after this encounter"
        if h.pad:key=preload("res://ui/controller.gd").ACTIONS.get(action,key)
        var box=Rect2(x-pitch*.45,y-21.,pitch*.9,52.)
        var caption=key+"   ·   "+label
        var hot=h.hit(action,box,caption+"\n"+tip)
        var at=Vector2(x,y-4.)
        var left=w.cooldown.get(action,.0)
        var tint=Color(SAND if active or hot or h.held==action else INK,.44 if blocked else alpha)
        if hot or h.held==action:
            h.circle(at,21.,Color(ASH,.625))
            h.arc(at,20.,Color(INK,.76),1.,1.14)
        if left>.18:
            var elapsed=clampf(1.-left/w.recovery[action],0.,1.)
            h.arc(at,16.,PINE,elapsed,1.66)
            h.label("%.1f"%left,x,y-15.,15,INK,h.NUM,1,3)
        else:
            h.glyph(icon,at.x,at.y,24. if action!="cycle" else 18.,tint,true)
        h.label(key,x,y+9.,14,tint,h.NUM,1,3)
        if not i and w.b.riposte>0.:
            h.arc(at,18.,SAND,w.b.riposte*.25,2.)
            h.label("×2",x+15,y-30.,14,SAND,h.NUM,1,3)
        if action=="call" and w.b.gust>0.:h.arc(at,18.,PINE,w.b.gust*.125,2.)
        if action=="technique" and w.special.running("brace"):
            h.arc(at,18.,PINE,1.-w.special.age/maxf(.001,w.special.duration),2.)
    if not w.outing.active and not w.outing.offered(w):paint_guide(h,center,y-60.)

static func prompt_text(tip:Dictionary,a:Dictionary)->String:
    # Leave room for the action and the key on small screens. The home
    # icon and the selected animal's name already identify the target.
    if a.tag=="animal" and tip.icon=="lock":return tip.title+" is too wary"
    if a.tag=="nest":return "Rest at home" if tip.verb=="Rest" else tip.verb
    if a.tag=="animal" and tip.icon=="fruit":
        return "Offer two sunfruit" if a.role=="giant" else "Offer sunfruit"
    if a.tag in ["trace","epic"] and tip.verb in ["Call","Answer"]:
        return tip.verb+" the Colossus"
    if a.tag in ["food","trace"]:return tip.verb+" "+tip.title.to_lower()
    return tip.verb+" "+tip.title

func prompts(h):
    var w=h.w
    var p=w.player
    var end=h.dims.x-34.
    var y=h.dims.y-44.
    var left=end-213.
    var a=w.near
    var walking=w.destination.is_empty() and not w.route.is_empty() and not w.trial
    var routed=walking or (not w.route.is_empty() and w.live(w.destination))
    if routed:a=w.destination
    var available=not visiting(w) and not w.trial and w.live(a) and w.b.stun<=.0
    var offer=false
    var tip={}
    var text=""
    if walking:
        tip={"icon":"route"}
        text="Stop walking"
    elif available:
        var tracking=routed and w.command=="track"
        tip=w.waypoint if tracking else w.describe(a)
        if tip:
            text="Track "+tip.title if tracking else "Approach "+tip.title if routed else prompt_text(tip,a)
            if not tracking and a.tag=="animal" and not a.ally and not a.has("crossing") and tip.icon!="fruit":
                offer=w.offer_hint(a)
    if text:
        var size=16
        var action="cancel" if routed else "use"
        var key=("B" if routed else "X") if h.pad else ("Esc" if routed else "E")
        var label=h.fit(text,217.,size)
        var width=70.+h.width(label,size)
        var top=y-65.
        left=end-width
        var hot=h.hit(action,Rect2(left-4.,top,width+11.,39.),"Stop following" if routed else "Interact   ·   E")
        shadow(h,Vector2(end-width*.45,top+20.),width+135.,87.,true)
        var k=h.keycap(key,left,top+7.,14,24,INK)
        h.glyph(tip.icon,left+k+17.,top+19.,18.,SAND if hot else INK,true)
        h.label(label,left+k+36.,top+7.,size,INK,h.NUM,0,4)
        if offer:
            var give=h.hit("offer",Rect2(end-202.,top-37.,212.,39.),"Give a sunfruit to this creature")
            h.keycap("Down" if h.pad else "R",end-(197. if h.pad else 174.),top-29.,14,23)
            h.glyph("fruit",end-134.,top-17.,19.,SAND if give else INK,true)
            h.label("Offer sunfruit",end-112.,top-28.,16,INK,h.NUM,0,4)
    elif guided<.02 and not visiting(w) and not epic_shown and not w.battle and not w.trial and w.p.stage==0 and w.guide.get("kind")=="food" and w.started and not w.scanned and h.pin and h.pin.pos.distance_squared_to(p.pos)<65.:
        var hint=h.hit("food",Rect2(end-188.,y-65.,195.,38.),"Eat nearby food   ·   F")
        h.keycap("Left" if h.pad else "F",end-(193. if h.pad else 174.),y-58.,14,23)
        h.label("Eat nearby food",end-141.,y-57.,16,SAND if hint else INK,h.NUM,0,4)
    var focus=w.guide.get("kind")=="adapt"
    if not text and (rewards>0. or focus or h.hover in ["evolve","pouch"]) and not h.tips.has("food"):
        var info="%d DNA     ·     %d sunfruit"%[p.dna,p.fruits]
        var bag=h.hit("pouch",Rect2(end-212.,y-59.,222.,35.),"Pack and progress   ·   B")
        var span=h.width(info,15,h.NUM)
        shadow(h,Vector2(end-span*.5,y-42.),span+194.,58.,true,.781)
        h.label(info,end,y-52.,15,SAND if bag else INK,h.NUM,2,4)
        if flash_gain>.0 and recent_gain>0:
            var fade=smoothstep(.0,.336,flash_gain)
            var bounce=.0 if Wild.settings.reduce_motion else sin(PI*smoothstep(1.83,2.16,flash_gain))*4.1
            h.label("+%d"%recent_gain,end-span-12.,y-52.-bounce,15,Color(h.JADE,fade),h.NUM,2,4)
    var gift=preview_part(w)
    if gift:
        var action="Try "+Wild.book.parts[gift].title
        var binding="LT + View" if h.pad else "V"
        var wide=h.width(action,16)+h.width(binding,15)+22.
        var hit=h.hit("evolve",Rect2(end-wide-6.,y-20.,wide+16.,42.),"Preview in the builder. Apply to keep the change.")
        shadow(h,Vector2(end-wide*.5,y),wide+147.,87.,true)
        h.label(binding,end-wide,y-10.,15,INK,h.NUM,0,4)
        h.label(action,end,y-11.,16,INK if hit else SAND,h.NUM,2,4)
        if not h.pad:
            var edge=end-wide-22.
            var help=h.hit("help",Rect2(edge-104.,y-20.,105.,42.),"See all controls   ·   H")
            h.label("H",edge-96.,y-10.,15,INK,h.NUM,0,4)
            h.label("Controls",edge-4.,y-11.,16,SAND if help else INK,h.NUM,2,4)
        return
    if h.pad:
        shadow(h,Vector2(end-85.,y),274.,84.,true,.73)
        h.label("View     Quick access",end,y-11.,16,INK,h.NUM,2,4)
        return
    var shortcut="Open the parts shop   ·   V" if focus else "Open the creature builder   ·   V"
    var evolve=h.hit("evolve",Rect2(end-84.,y-20.,94.,42.),shortcut if w.can_edit else "Reach safety or finish the encounter to evolve")
    var glow=1. if evolve or focus else .851
    var shade_color=Color(SAND if evolve or focus else INK,glow if w.can_edit else .51)
    shadow(h,Vector2(end-111.,y),364.,97.,true,.673)
    h.label("V",end-77.,y-10.,15,shade_color,h.NUM,0,4)
    h.label("Parts" if focus else "Evolve",end,y-11.,16,shade_color,h.NUM,2,4)
    var helper=h.hit("help",Rect2(end-208.,y-20.,109.,42.),"See all controls   ·   H")
    h.label("H",end-201.,y-10.,15,INK if helper else Color(INK,.85),h.NUM,0,4)
    h.label("Controls",end-108.,y-11.,16,SAND if helper else Color(INK,.85),h.NUM,2,4)
    line(h,Vector2(end-93.,y-7.),Vector2(end-93.,y+8.),Color(INK,.5))

func dispatches(h):
    var y0=h.dims.y-196.
    var shown=0
    for row in h.messages:
        # Announce progression once. Keep the animal and its response visible.
        var milestone=not h.headlines.is_empty() and h.headlines[0].icon=="level"
        if milestone and row.label.begins_with("Open Body moves"):continue
        if shown>=(1 if milestone or epic_shown or h.w.trial else 2):break
        var fade=clampf(minf(row.age*7.45,(3.6-row.age)*2.35),.0,1.)
        if fade<.021:continue
        var label=h.fit(h.controls(row.label),minf(424.,.32*h.dims.x),16)
        var x=h.dims.x-36.
        var width=h.width(label,16)
        var y=y0-37.*shown+(0. if Wild.settings.reduce_motion else clampf(-h.messages[0].y,.0,7.))
        shown+=1
        if not Wild.settings.reduce_motion:x+=13.*(1.-fade)
        shadow(h,Vector2(x-width*.45-17.,y+11.),width+136.,64.,true,.9*fade)
        h.label(label,x,y,16,Color(INK,fade),h.NUM,2,4)
        h.glyph(row.icon,x-width-17.,y+11.,19.,Color(row.color,fade),false)
    if h.headlines.is_empty() or h.quiet_banner():return
    var item=h.headlines[0]
    var time=item.age
    var alpha=clampf(minf(.368+time*5.84,(3.7-time)*2.157),.0,1.)
    if alpha<=.01:return
    var x=.5*h.dims.x
    var top=91. if not h.w.trial or epic_shown else 167.
    if not Wild.settings.reduce_motion:top-=9.*(1.-alpha)
    var title=h.fit(item.label,574.,29,h.TITLE)
    var sub=h.fit(h.controls(item.detail),631.,16,h.NUM)
    var width=maxf(183.,maxf(h.width(title,29,h.TITLE),h.width(sub,16)))
    var color=Color(INK,alpha)
    var gold=Color(SAND,alpha)
    # Against mist, the scrim should darken before the letters arrive.
    var size=Vector2(width*1.58+221.,182.)
    var bounds=Rect2(Vector2(x,top+32.)-size*.5,size)
    h.draw_texture_rect(pennant,bounds,false,Color(1.,1.,1.,sqrt(alpha)))
    var sweep=.5*width*(1. if Wild.settings.reduce_motion else .37+.63*alpha)
    for sign in [-1.,1.]:
        var end=Vector2(x+sign*16.,top)
        line(h,end,Vector2(x+sign*sweep,top),Color(SAND,.718*alpha))
    h.glyph(item.icon,x,top,21.,gold)
    h.label(title,x,top+10.,29,color,h.TITLE,1,4)
    h.label(sub,x,top+48.,16,gold,h.NUM,1,4)

# The reply timing is both heard and visible. Its action is always E or
# controller X, with the full panel a pointer target for the same input.
func shell_rhythm(h):
    var n=h.w.nacre
    var center=Vector2(roundf(h.dims.x*.5),h.dims.y-111.)
    var left=center.x-177.
    var accent=n.TINT
    var hot=h.hit("use",Rect2(left,center.y-67.,354.,135.),"Answer as the lines meet")
    var ink=INK if not n.open else accent
    var lit=n.open or n.response=="hit" and n.flash>.0
    h.slab(left,center.y-67.,354.,135.,Color("0f191ced"),accent if lit or hot else Color(INK,.244),28,1)
    var x=center.x
    var y=center.y
    h.label("Shell garden",left+22.,y-51.,19,INK,h.NUM,0,0)
    for i in n.total:
        var p=Vector2(x+146.-(n.total-i-1)*22.,y-38.)
        diamond(h,p,5.,accent if i<=n.index else Color(INK,.38),i<n.index)
    var u=n.at
    var length=144.
    var reach=length*n.window
    h.slab(x-length,y-3.,length*2.,5.,Color("475558"),Color.TRANSPARENT,3)
    h.slab(x-reach,y-4.,2.*reach,7.,accent,Color.TRANSPARENT,4)
    for side in [-1.,1.]:
        var marker=Vector2(x+side*length*(1.-u*2.),y-.5)
        if Wild.settings.reduce_motion:
            h.slab(x-length,y-4.,u*length*2.,7.,Color(INK,.94),Color.TRANSPARENT,3)
            break
        h.circle(marker,9.,Color("0f191c"))
        h.circle(marker,6.,accent if lit else INK)
    h.circle(center+Vector2.UP*.5,11. if not lit else 14.,accent if lit else Color("142622"))
    h.glyph("shell",x,y-.5,16.,Color("112820") if lit else accent)
    var prompt="Answer when the dots meet" if not Wild.settings.reduce_motion else "Answer on the green band"
    if n.response=="miss" and n.flash>.0:prompt="Wait for the pulse"
    if n.response=="hit" and n.flash>.0:prompt="In tune"
    if n.open:prompt="Answer now"
    var wide=h.width(prompt,16,h.NUM)+34.
    h.keycap("X" if h.pad else "E",x-wide*.5,y+24.,14,23,ink)
    h.label(prompt,x+16.,y+24.,16,ink,h.NUM,1,0)
    var key="B" if h.pad else "Esc"
    var exit=Vector2(x+218.,y+3.)
    var hover=h.hit("cancel",Rect2(exit.x-29.,exit.y-21.,112.,42.),"Walk away")
    shadow(h,exit+Vector2(24.,.0),198.,100.,true,.79)
    var span=h.keycap(key,exit.x-15.,exit.y-11.,14,23)
    h.label("Leave",exit.x-7.+span,exit.y-11.,15,SAND if hover else INK,h.NUM,0,3)


# Quiet movement takes the place of the action strip. Wind points in
# screen space toward the direction scent is travelling. The small dot
# marks the animal relative to the camera, even when it is behind you.
func listening(h,subtle:bool):
    var w=h.w
    var walk=w.prowl
    var a=walk.subject
    var face=h.view.cam.heading
    var label="Prowl"
    var description="Move behind a wild animal"
    var important=false
    var ready=false
    var answer=false
    var mark=false
    var risk=walk.threat
    var hot=risk>=1.
    var tint=PERIL if hot else SAND if risk>.83 else PINE
    if a:
        var gap=a.pos.distance_to(w.player.pos)
        var data=walk.readings[a.id]
        var heard=walk.learned==a.id
        answer=heard and walk.match_call(w,a) and a.kind not in w.p.friendships
        mark=walk.ambush(w,a) and gap<=w.use_range(a,"bite")
        var animal=w.fauna[a.kind].name if w.known(a.kind) else "Wild adult"
        label=h.fit(animal,153.,16)+"   "+str(ceili(gap))+" m"
        if hot:
            if data.danger>=risk:
                description={"Scent carried":"Move across the wind","In sight":"Move out of sight","Footsteps":"Stop moving"}.get(walk.clue,"Back away")
            else:description="Hunter nearby"
            important=true
        elif data.noticed:description="Give it space"
        elif a.mode=="sleep":description="Asleep"
        elif answer:
            description="Answer   "+("RB" if h.pad else "2")
            important=true
            ready=true
        elif heard:
            description="Call saved" if a.role=="giant" or a.kind in w.p.friendships else "Come closer to answer"
            ready=true
        elif walk.phrase:description="Listening"
        elif gap>walk.range_m:description="Approach from behind"
        elif walk.still:description="Listen"
        else:description="Stop and listen"
        if mark and not hot and not walk.phrase:
            description+="    ·    Bite   "+("RT" if h.pad else "1")
            important=true
    elif walk.rain>.66:description="Rain softens your steps"
    var center=h.dims.x*.5
    var y=h.dims.y-(51. if subtle else 164.)
    var space=minf(544.,h.dims.x-556.)
    var change=walk.readings.size()>1
    var before=maxf(102. if change else .0,h.width(label,16))+(108. if change else 75.)
    var text=h.fit(description,maxf(160.,space-before-49.),16)
    var after=h.width(text,16)+57.
    var start=center-(before+after)*.5
    var edge=start+before
    var wind_at=Vector2(start+30.,y)
    var ring=Vector2(edge+22.,y)
    var picked=false
    if answer and not hot:
        picked=h.hit("sing",Rect2(edge,y-22.,after,44.),"Answer this call and start a duet")
    elif mark and not hot:
        picked=h.hit("bite",Rect2(edge,y-22.,after,44.),"Bite from behind")
    var wall=Color("132523ee") if picked else Color("0a1518df")
    shadow(h,Vector2(center,y+7.),before+after+77.,82.,true,.62)
    h.slab(start,y-25.,before+after,50.,wall,Color(tint,.52 if hot or picked else .25),25)
    h.arc(wind_at,14.,Color(INK,.316),1.,1.5)
    var angle=direction(face,walk.wind)
    var axis=Vector2.UP.rotated(angle)
    var wing=axis.orthogonal()
    var tip=wind_at+axis*10.3
    line(h,wind_at-axis*8.3,tip,INK,1.92)
    line(h,tip,tip-7.*axis+4.2*wing,INK,1.92)
    line(h,tip,tip-7.*axis-4.2*wing,INK,1.92)
    if a:
        var point=wind_at+Vector2.UP.rotated(direction(face,a.pos-w.player.pos))*14.
        h.circle(point,4.32,ASH)
        h.circle(point,3.07,tint)
    if change:
        var control="X" if h.pad else "E"
        var load_next=h.hit("use",Rect2(start,y-25.,before,50.),"Next animal   ·   "+control)
        if load_next:label="Next animal"
        h.keycap(control,edge-44.,y-11.,13,22,SAND if load_next else INK)
        h.glyph("right",edge-13.,y,14.,SAND if load_next else Color(INK,.69))
    h.label(label,start+56.,y-11.,16,INK,h.NUM,0,0)
    line(h,Vector2(edge,y-11.),Vector2(edge,y+11.),Color(INK,.19))
    if important or ready:
        h.glyph("alert" if hot else "sing" if answer else "voice" if ready else "bite",ring.x,ring.y,18.,tint)
    else:
        var progress=walk.progress()
        h.arc(ring,9.,Color(tint,.33),1.,1.64)
        h.arc(ring,9.,tint,progress,2.38)
        h.circle(ring,2.6,tint)
    h.label(text,edge+39.,y-11.,16,INK if picked else tint,h.NUM,0,0)


# One short prompt lives above the actions on both HUDs. Start and
# cancel are explicit. Calling wild animals still works at home.
func yearling(h,subtle:bool):
    var w=h.w
    var trip=w.outing
    if not trip.active and not trip.offered(w):return
    if w.prowl.active or w.trial or w.down or w.battle or w.ranges.job:return
    var text=trip.message(w,h.pad) if trip.active else trip.title(w)
    var button=trip.action(w,h.pad) if trip.active else "LT + RS" if h.pad else "O"
    var action="outing" if not trip.active else "hail" if trip.ready(w) else "food" if button else ""
    var tip="Take a yearling out from your nest" if not trip.active else "Walk up to a sunfruit to eat" if action=="food" else "Call, then wait for your yearling’s answer"
    var icon="hatch"
    var fade=.0
    if trip.active:
        if trip.stage==trip.HEAR:
            icon="voice"
            fade=1.-clampf((trip.echo-w.clock)/(trip.answer.duration+.1),.0,1.)
        elif trip.stage==trip.SEEK:
            icon=trip.ICONS[trip.index]
            if trip.index==1:fade=trip.wet/trip.SHARED_SWIM
            elif trip.index==2:fade=trip.visit_time/1.073
        elif trip.stage==trip.HOME:icon="nest"
        elif trip.ready(w):icon="voice"
    var center=h.dims.x*.5
    var y=h.dims.y-(111. if subtle else 226.)
    var key_width=h.width(button,14,h.NUM)+15. if button else .0
    var total=65.+h.width(text,16,h.NUM)+key_width
    var left=center-.5*total
    var distance=""
    if trip.targets(w) and trip.goal and w.player.pos.distance_squared_to(trip.goal.pos)>12.:
        distance="   %d m"%ceili(w.player.pos.distance_to(trip.goal.pos))
        var over=h.width(distance,15,h.NUM)
        total+=over
        left-=.5*over
    var hot=action and h.hit(action,Rect2(left,y-22.,total,44.),tip)
    var ink=PINE if hot else INK
    if trip.active and trip.stage==trip.CALL:ink=PINE
    h.slab(left,y-22.,total,44.,Color("173c36e9") if hot else Color("0a1417e5"),Color(ink,.73 if hot else .28),22)
    var x=left+16.
    if button:
        h.slab(x-3.,y-12.,key_width,24.,Color(INK,.119),Color(INK,.32),6)
        h.label(button,x-3.+.5*key_width,y-10.,14,INK,h.NUM,1,0)
        x+=key_width+6.
    var p=Vector2(x+10.,y)
    if fade>.001:
        h.arc(p,9.,Color(PINE,.24),1.,2.)
        h.arc(p,9.,PINE,clampf(fade,0.,1.),2.27)
        h.circle(p,2.24,PINE)
    else:h.glyph(icon,p.x,p.y,19.,PINE)
    var length=h.label(text,x+28.,y-11.,16,ink,h.NUM,0,0)
    if distance:h.label(distance,x+28.+length,y-10.,15,SAND,h.NUM,0,0)
    if trip.active:
        var cancel=h.hit("outing",Rect2(left+total+4.,y-20.,40.,40.),h.controls("End outing   ·   O"))
        h.circle(Vector2(left+total+24.,y),17.,Color("183d36ec") if cancel else Color("0a1417d8"))
        h.glyph("close",left+total+24.,y,15.,PINE if cancel else INK)

