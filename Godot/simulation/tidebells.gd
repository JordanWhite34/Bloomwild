extends RefCounted
# Site, centre, bearing in degrees, long and short axes, children's song,
# fundamental. One family circulates in each stretch of deep water.
const SONGS={
    "sound":["The Long Sound",Vector2(1051,570),0.,70.,35.,[1,0],.954],
    "reach":["South Reach",Vector2(-352,1209),-75.,64.,28.,[0,1,0],.866],
    "strait":["Northern Strait",Vector2(-861,-1278),17.,74.,33.,[1,1,0,1],1.072]
}
const HEIGHT=[2.417,.963,.826]
const COLOR=Color("f6cd9f")
const FORM="deepbell"
const HIGH=1
const LOW=0
const VOICES=["belldive","bellrise"]
const PULSE=1.446
const EARSHOT=219.
const INVITE=22.
const RETAIN=36.
const SILENT=0
const GREETING=1
const LISTEN=2
const ANSWER=3
const CADENCE=4
const DANCE=5
var present=false
var id=""
var adult=Vector3.ZERO
var young=PackedVector3Array([Vector3.ZERO,Vector3.ZERO])
var rot=PackedFloat32Array([.0,.0,.0])
var tilt=PackedFloat32Array([.0,.0,.0])
var stroke=PackedFloat32Array([.0,.0,.0])
var glow=PackedFloat32Array([.0,.0,.0])
var clock=.0
var arc=.0
var ahead=Vector2.DOWN
var glide=1.
var speed=.0
var wake=.0
var breach=preload("res://simulation/sounding.gd").new()
var depth=5.
var last_call=.0
var call_in=.0
var range_to=INF
var conversation=SILENT
var age=.0
var response=.0
var completed=.0
var refrain=[]
var cursor=0
var note=-1
var wrong=.0
var echo=.0
var tune=1.
var cleared=false
var prize=""
var playing:bool:
    get:return conversation!=SILENT

static func closest(w,undone=false)->String:
    var nearest=""
    var distance=INF
    for k in SONGS:
        if undone and k in w.p.bells:continue
        var d=w.player.pos.distance_squared_to(SONGS[k][1])
        if d<distance:
            nearest=k
            distance=d
    return nearest

static func pin(k:String)->Dictionary:
    if not k in SONGS:return {}
    return {"pos":SONGS[k][1],"title":SONGS[k][0],"icon":"waves","color":COLOR,"bells":k}

func point(index:int)->Vector3:
    return adult if not index else young[index-1]

func along()->Vector3:
    return Vector3(sin(rot[0]),.0,cos(rot[0]))

func snout()->Vector3:
    return adult+along()*4.09+Vector3.UP*.843

func start(w,k:String):
    id=k
    present=false
    range_to=INF
    var path=SONGS[k]
    tune=path[6]
    refrain=path[5]
    ahead=Wild.dir(deg_to_rad(path[2]))
    var offset=SONGS.keys().find(k)*2.24
    clock=w.p.elapsed*tune+offset*11.565
    arc=fposmod(w.p.elapsed*2.524/(path[3]+path[4])*2.+offset,TAU)
    glide=1.
    speed=2.524
    conversation=SILENT
    wake=.0
    breach.reset()
    completed=.0
    call_in=2.245
    last_call=19.
    depth=5.
    for i in 3:
        glow[i]=.0
        stroke[i]=fposmod(clock+i*2.16,TAU)
        tilt[i]=.0
    position(w,.0,true)

func step(w,dt:float):
    if w.down or w.dive.practice:
        present=false
        id=""
        return
    if not id or w.player.pos.distance_squared_to(SONGS[id][1])>308.*308.:
        if w.player.pos.distance_squared_to(w.CENTER)<966.*966.:
            present=false
            id=""
            return
        var k=closest(w)
        if w.player.pos.distance_squared_to(SONGS[k][1])>302.*302.:
            present=false
            id=""
            return
        start(w,k)
    if breach.active or breach.ask>.0 or breach.cooldown>.0:breach.prepare(w,self,dt)
    position(w,dt,false)
    range_to=Wild.pos(adult).distance_to(w.player.pos)
    present=range_to<=EARSHOT
    last_call+=dt
    if not present:return
    var d=w.dive
    var reading=d.active and not d.rising and not d.at and d.elapsed>.543
    if not reading or range_to>RETAIN:
        conversation=SILENT
    if reading and range_to<INVITE and conversation==SILENT and not breach.active:
        begin(w)
    elif playing:
        sing(w,dt)
    elif range_to<201.:
        call_in-=dt
        if call_in<=.0 and last_call>10.:parent(w,false)
    if d.active and not d.rising and guides(w):
        d.target=young[note] if conversation==LISTEN and note>=0 else snout()
        d.range_to=d.target.distance_to(d.body)
        d.goal=SONGS[id][0]

func guides(w)->bool:
    return present and not w.dive.at and not w.dive.practice and (playing or range_to<93. or w.waypoint.get("bells")==id or w.guide.get("kind")=="bells")

func position(w,dt:float,first:bool):
    var path=SONGS[id]
    var u:Vector2=ahead*path[3]
    var v:Vector2=ahead.orthogonal()*path[4]
    # Advance by world distance along the ellipse, easing to a slow
    # travelling song when a swimmer comes alongside the mother.
    var target=.096 if playing and conversation!=DANCE else .539 if w.dive.active and range_to<62. else 1.
    glide=lerpf(glide,target,1.-exp(-dt*1.32))
    speed=2.534*glide*tune
    var lift=breach.tide(breach.age) if breach.active else .0
    speed=lerpf(speed,breach.SURGE,lift)
    clock+=dt*tune
    arc=fposmod(arc+dt*speed/maxf((cos(arc)*u-sin(arc)*v).length(),.01),TAU)
    var centre:Vector2=path[1]+u*sin(arc)+v*cos(arc)
    var axis:Vector2=(cos(arc)*u-sin(arc)*v).normalized()
    var side=axis.orthogonal()
    rot[0]=Wild.aim(axis)
    var crest=.5+.5*cos(clock*.1763)
    var level=lerpf(5.76,1.14,pow(crest,3.4))
    var to=lerpf(4.154+.318*sin(clock*.84),level,smoothstep(.132,.814,glide)) if not first else level
    var old=depth
    depth=to if first else move_toward(depth,to,1.243*dt)
    tilt[0]=lerpf(tilt[0],clampf((depth-old)/maxf(dt,.0001)*.296,-.225,.239),1.-exp(-dt*2.71))
    adult=Vector3(centre.x,-depth,centre.y)
    var calf_depth=depth
    if breach.active:
        # The calves keep swimming their gradual turn independently.
        var line=breach.corridor(centre,axis,speed)
        adult.x=line.x
        adult.z=line.y
        rot[0]=Wild.aim(breach.facing)
        var holding=lerpf(-breach.first_y,4.13,smoothstep(.0,breach.LIFT,breach.age))
        calf_depth=lerpf(holding,to,smoothstep(breach.BELOW,breach.LENGTH,breach.age))
        depth=-breach.y(to)
        tilt[0]=breach.tilt()
        adult.y=-depth
        breach.track(w,self,dt)
    wake=maxf(.0,wake-dt)
    if not first and not breach.active and old>1.486 and depth<=1.486 and present:
        wake=2.43
        w.sound("bellwake",tune,.71,Wild.pos(snout()))
    for i in 3:
        glow[i]=maxf(.0,glow[i]-dt)
        var cadence=.984+.661*glide if i==0 else 1.54+.763*glide+.194*i
        if i==0:cadence*=1.+1.43*lift-1.974*smoothstep(breach.OUT-.13,breach.TOP,breach.age)*(1.-smoothstep(breach.TOP+.335,breach.ENTRY,breach.age))
        stroke[i]=fposmod(stroke[i]+dt*cadence,TAU)
    for j in 2:
        var offset=clock*(.552-.068*j)+float(j)*1.214
        var parallel=-3.462+2.091*cos(offset)
        var spread=(4.73+.793*sin(offset*.735))*(1. if j==0 else -1.)
        var anchor=centre+axis*parallel+side*spread
        var pulse=sin(PI*clampf(glow[j+1]/1.26,.0,1.))
        var deep=maxf(1.19,calf_depth*.741+1.433+.49*sin(offset*1.37)+(1.68 if j==0 else -1.98)*pulse)
        var now=Vector3(anchor.x,-deep,anchor.y)
        var delta=now-young[j]
        young[j]=now
        if first:
            rot[j+1]=rot[0]
            tilt[j+1]=.0
        else:
            var angle=Wild.aim(Wild.pos(delta)+axis*dt*.83)
            rot[j+1]=lerp_angle(rot[j+1],angle,1.-exp(-dt*3.539))
            tilt[j+1]=lerpf(tilt[j+1],clampf(-delta.y*.395/maxf(.001,dt),-.579,.579),1.-exp(-dt*6.15))

# Broad, soft collision along the spine. Each swimmer keeps a clear
# passage underneath the flank even as the adult follows the surface.
# The camera uses these same three capsules with its smaller radius.
func clear(p:Vector3,radius:float)->Vector3:
    if not present or adult.distance_squared_to(p)>262.:return p
    var open=p
    for i in 3:
        var centre=point(i)
        var axis=Vector3(sin(rot[i])*cos(tilt[i]),-sin(tilt[i]),cos(rot[i])*cos(tilt[i]))
        var size=HEIGHT[i]
        var on_axis=clampf((open-centre).dot(axis),-2.444*size,2.936*size)
        var nearest=centre+axis*on_axis
        var thickness=lerpf(.843,.487,smoothstep(1.136*size,2.74*size,absf(on_axis)))
        var offset=open-nearest
        var span=thickness*size+radius
        if offset.length_squared()>=span*span:continue
        if offset.length_squared()<.00003:offset=axis.cross(Vector3.UP)
        open=nearest+offset.normalized()*span
    return open

func begin(w):
    completed=.0
    response=.0
    cleared=false
    cursor=0
    note=-1
    prize=""
    age=.0
    echo=.0
    wrong=.0
    conversation=GREETING
    if last_call>=8.:
        parent(w,true)
        response=2.153
    else:response=clampf(2.274-last_call,1.232,2.274)
    w.dive.ringing=.0
    w.dive.ready=false
    w.reached_object(pin(id))

func parent(w,close:bool):
    last_call=.0
    glow[0]=2.571
    call_in=21.+6.*cos(clock)
    w.sound("deepbell",tune,.83 if close else .694,Wild.pos(snout()))

func sing(w,dt:float):
    age+=dt
    response=maxf(.0,response-dt)
    wrong=maxf(.0,wrong-dt)
    echo=maxf(.0,echo-dt)
    if conversation in [GREETING,LISTEN] and response<=.0:
        if cursor>=refrain.size():
            conversation=ANSWER
            cursor=0
            age=.0
            return
        note=refrain[cursor]
        glow[1+note]=1.26
        w.sound(VOICES[note],tune,.79,Wild.pos(young[note]))
        conversation=LISTEN
        response=PULSE
        cursor+=1
        age=.0
    elif conversation==CADENCE and response<=.0:
        finish(w)
    elif conversation==DANCE:
        completed+=dt
        if completed>10. and last_call>=9. and call_in<=.0:parent(w,false)
        call_in-=dt

func input(w,key:String)->bool:
    if not key in ["sense","use","call","hail","sing"]:return false
    if not playing or conversation==DANCE:return false
    if conversation!=ANSWER or echo>.206:return true
    var voice=LOW if key=="sense" else HIGH
    echo=.536
    w.dive.mouth=.525
    if refrain[cursor]!=voice:
        # The calf repeats just the missed note. Never take away a note
        # a player has already matched, or require a timed response.
        if wrong<=.0:
            note=refrain[cursor]
            glow[note+1]=1.26
            w.sound(VOICES[note],tune,.71,Wild.pos(young[note]))
            wrong=1.445
        return true
    wrong=.0
    note=voice
    cursor+=1
    w.sound("ping",.76 if voice==LOW else 1.33,.671)
    w.emit("dive_ping")
    if cursor>=refrain.size():
        conversation=CADENCE
        response=.36
    return true

func finish(w):
    conversation=DANCE
    completed=.0
    cleared=id in w.p.bells
    call_in=12.
    glow[0]=3.413
    w.sound("bellclear",tune,.82,Wild.pos(snout()))
    w.dive.breath=1.
    breach.promise()
    w.b.happy=1.87
    if cleared:
        prize="Breath restored"
        return
    w.p.bells.append(id)
    var credits=18+6*w.p.bells.size()
    prize="+%d DNA"%credits
    if w.p.bells.size()==1:prize="Deepbell in Builder   ·   "+prize
    elif w.p.bells.size()==2:prize="Longer swim burst   ·   "+prize
    elif w.p.bells.size()==SONGS.size():
        var form=preload("res://simulation/templates.gd").sculpt(FORM)
        for key in Wild.Parts.loadout(form,Wild.book.slots):
            if key not in w.player.owned:w.player.owned.append(key)
        prize="All Deepbell parts   ·   "+prize
    w.gain(credits,w.player.pos,false)
    w.record(SONGS[id][0]+"   ·   Deepbell song","waves")
    w.refresh_goals()
    w.save()

