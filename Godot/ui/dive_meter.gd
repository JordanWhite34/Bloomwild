extends RefCounted
const SEA=Color("b9f4e4")
const SALT=Color("fff9e9")
const KELP=Color("0e2022cf")
const SUN=Color("ffda98")
const LOW=Color("ffb78a")

static func offer(h)->bool:
    var w=h.w
    return not w.route and w.b.swim and w.dive.can_enter(w) and (Wild.settings.hints or w.dive.held>.0 or not w.p.reefs or w.guide.get("kind") in ["reefs","bells"] or w.tidebells.present)

static func invite(h,subtle:bool,beside=false):
    var w=h.w
    var d=w.dive
    var center=h.dims.x*.5
    var y=h.dims.y-(116. if subtle else 164.)
    var b=w.tidebells
    if not beside and b.present and d.held<=.0:
        if b.breach.active:return
        if b.breach.ask>.0:
            if b.breach.give_room and Wild.settings.hints:
                var hint="Swim aside to give Deepbell room"
                var span=h.width(hint,16)+38.
                h.slab(center-span*.5,y-20.,span,40.,KELP,Color(SEA,.24),20)
                h.label(hint,center,y-11.,16,SALT,h.NUM,1,0)
            return
        if b.breach.can_call(w,b):
            var name="Call Deepbell"
            var reach=h.width(name,16)+71.
            var square=Rect2(center-reach-6.,y-21.,reach,42.)
            var hot=h.hit("hail",square,"Call for a breach")
            h.slab(square.position.x,square.position.y,reach,42.,Color("113a38dd") if hot else KELP,Color(SEA,.42 if hot else .24),21)
            h.slab(square.position.x+12.,y-11.5,33.,23.,Color(SALT,.136),Color(SALT,.32),6)
            h.label("Up" if h.pad else "Y",square.position.x+28.,y-10.,14,SALT,h.NUM,1,0)
            h.label(name,square.position.x+54.,y-11.,16,SALT,h.NUM,0,0)
            beside=true
    var key="LB" if h.pad else "Q"
    var id=d.closest(w,25.)
    var caption="Dive" if not id else "Dive   ·   "+d.SITES[id][0]
    if not id and not beside and w.tidebells.guides(w):caption="Dive   ·   Deepbell   %d m"%ceili(w.tidebells.range_to)
    if d.breath<.63:caption="Catching breath"
    var width=h.width(caption,16)+137.
    var left=center+6. if beside else center-width*.5
    var box=Rect2(left,y-21.,width,42.)
    var hover=h.hit("dive",box,"Swim beneath the surface")
    h.slab(left,y-21.,width,42.,Color("113a38dd") if hover else KELP,Color(SEA,.42 if hover else .246),21)
    var meter=clampf(d.held/d.HOLD,.0,1.) if d.breath>=.63 else d.breath
    if meter>.0:h.arc(Vector2(left+21.,y),13.,SEA,meter,1.82)
    h.glyph("waves",left+21.,y,19.,SEA)
    h.label("Hold",left+39.,y-10.,15,Color(SALT,.789),h.NUM,0,0)
    h.slab(left+83.,y-11.5,26.,23.,Color(SALT,.136),Color(SALT,.32),6)
    h.label(key,left+96.,y-10.,14,SALT,h.NUM,1,0)
    h.label(caption,left+116.,y-11.,16,SALT,h.NUM,0,0)

static func control(h,key:String,text:String,command:String,x:float,y:float,tint:Color)->float:
    var cap=maxf(27.,h.width(key,14,h.NUM)+16.)
    var width=cap+9.+h.width(text,16,h.NUM)
    var hot=h.hit(command,Rect2(x-7.,y-21.,width+15.,42.),text)
    h.slab(x,y-12.,cap,24.,Color(tint,.28 if hot else .12),Color(tint,.56 if hot else .34),6)
    h.label(key,x+cap*.5,y-10.,14,tint,h.NUM,1,0)
    h.label(text,x+cap+9.,y-11.,16,SALT,h.NUM,0,2)
    return width+24.

static func air(h,f,x:float,y:float):
    var d=h.w.dive
    var age=d.breath
    var left=age*d.supply
    var tint=SEA if age>.222 else LOW
    var label="%.1f m"%d.depth
    f.shadow(h,Vector2(x+91.,y),348.,106.,true,.917)
    h.glyph("waves",x+9.,y+1.,19.,tint,true)
    h.label(label,x+27.,y-11.,16,SALT,h.NUM,0,3)
    if not is_finite(left):
        h.label("Water breathing",x+92.,y-10.,15,SEA,h.NUM,0,3)
        return
    var bar=Vector2(x+91.,y+.5)
    f.line(h,bar-Vector2(1.,0.),bar+Vector2(107.,.0),Color("07131899"),6.)
    f.line(h,bar,bar+Vector2(106.,.0),Color(tint,.219),4.)
    f.line(h,bar,bar+Vector2(106.*age,.0),tint,4.)
    h.label("%d s"%ceili(left),x+209.,y-10.,15,tint,h.NUM,0,3)
    if age<.222:h.label("Low air   ·   Rising soon",x,y-41.,16,LOW,h.NUM,0,3)

static func paint(h,f):
    var d=h.w.dive
    var center=h.dims.x*.5
    var y=h.dims.y-46.
    air(h,f,35.,y)
    var w=h.w
    var heading=h.view.cam.heading
    var aim=f.direction(heading,Wild.pos(d.target)-w.player.pos)
    var exposed=d.action!=d.CLEAR and not d.rising
    var waiting=d.action==d.ANSWER
    var back=d.action==d.RETURN
    var reward=d.returned>.0 and d.notice
    var key="X" if waiting and h.pad else "E" if waiting else "LB" if h.pad else "Q"
    var action="Call" if waiting else "Echo"
    var tint=SUN if back else SEA
    var revealed=waiting or d.ringing>.0 or back or not d.at or d.range_to<10.6
    var place=d.goal
    var bells=w.tidebells
    var guiding=not d.rising and bells.guides(w)
    if guiding:
        tint=SUN
        paint_song(h,f,bells,center,y)
        if bells.playing and bells.conversation!=bells.DANCE:return
    if place and not guiding:
        var statement=""
        if not d.at:statement="Nearest reef"
        elif d.action==d.CLEAR:statement="Shoal reunited"
        elif d.halted>.0:statement="Call the young again"
        elif d.strength>.193:statement="Slow down"
        elif waiting:statement="Call the young"
        elif back:statement="Lead them home"
        elif d.arrived>.0:statement="%d of %d shoals home"%[d.saved,d.all]
        elif d.elapsed<3.28 or d.sonar<4. or not w.p.reefs:statement="Find the young"
        else:statement="Young Opalfins"
        var title=d.notice if reward else place
        if d.rising:title="Swimming up";statement=""
        elif reward:statement=d.reward
        elif not d.at:title=place
        var gap=""
        if exposed and revealed and not reward and not waiting and (d.arrived<=.0 or back):
            gap="   ·   "+("%.1f km"%(d.range_to*.001) if d.range_to>999. else "%d m"%ceili(d.range_to))
        var display=statement+gap
        f.shadow(h,Vector2(center,36.),536.,169.,true,.936)
        if not d.practice:h.hit("map",Rect2(center-123.,8.,246.,69.),"Island map")
        h.label(title,center,20.,21,SALT,h.NUM,1,3)
        if display:h.label(display,center,48.,16,SUN if reward or d.strength>.193 else tint,h.NUM,1,3)
        if d.all>1 and not reward:
            var origin=center-11.*(d.all-1)
            for i in d.all:
                var a=Vector2(origin+22.*i,84.)
                var color=SUN if i<d.saved else SEA
                if i<d.saved+d.bound:
                    h.circle(a,4.,color)
                else:h.arc(a,3.7,Color(SALT,.739),1.,1.43)
    if d.rising:return
    var keys_width=24.+maxf(27.,h.width(key,14)+16.)+9.+h.width(action,16)
    var above="A" if h.pad else "Space"
    keys_width+=maxf(27.,h.width(above,14)+16.)+9.+h.width("Surface",16)+31.
    var right=h.dims.x-28.-keys_width
    h.slab(right,y-21.,keys_width,42.,KELP,Color(SALT,.143),21)
    var home=right+15.
    home+=control(h,key,action,"use" if waiting else "sense",home,y,tint)
    control(h,above,"Surface","surface",home,y,SALT)
    if w.dive.halted>.0:return
    if exposed and revealed and not reward:
        var sign=Vector2(sin(aim),-cos(aim))
        var inside=Vector2(center,h.dims.y*.473)
        var hint=inside+Vector2(sign.x*minf(h.dims.x*.321,334.),sign.y*(h.dims.y*.307))
        var cam=h.view.cam
        var in_view=not cam.is_position_behind(d.target)
        if in_view:
            var here=cam.unproject_position(d.target)/h.unit
            if here.x>99. and here.x<h.dims.x-99. and here.y>132. and here.y<h.dims.y-97.:
                hint=here-Vector2(.0,clampf(624./maxf(d.range_to,.7),28.,91.))
                sign=Vector2.DOWN
                if hint.y<116.:hint.y=116.
        var normal=sign.orthogonal()
        var a=hint+sign*4.
        for side in [-1.,1.]:
            var b=hint+normal*6.*side-sign*1.
            f.line(h,a,b,Color("06191b9e"),4.1)
            f.line(h,a,b,tint,1.93)
    if Wild.settings.hints and d.at and not reward and d.elapsed<7.41 and (not w.p.reefs or d.practice) and not waiting and not back:
        var clue="Hold "+("LB" if h.pad else "Q")+" to swim deeper"
        f.shadow(h,Vector2(center,y),268.,66.,true,.69)
        h.label(clue,center,y-11.,15,SALT,h.NUM,1,3)

# The note positions convey pitch even with sound turned off. A player
# can answer directly with the note controls, keys or controller.
static func paint_song(h,f,b,center:float,y:float):
    var phrase=b.conversation
    var can_play=phrase==b.ANSWER
    var listening=phrase==b.LISTEN
    var encore=phrase==b.DANCE
    var done=phrase==b.CADENCE or encore
    var title="Deepbell   ·   "+b.SONGS[b.id][0]
    var notice="Swim beside the family   ·   %d m"%ceili(b.range_to)
    if can_play:notice="Your turn" if b.wrong<=.0 else "Try that note again"
    elif listening:notice="Listen to the calves"
    elif phrase==b.GREETING:notice="The mother calls"
    elif phrase==b.CADENCE:notice="Listen"
    elif encore:
        title="Song learned" if not b.cleared and b.completed<6. else title
        notice=b.prize if b.completed<6. else "Swimming together"
    f.shadow(h,Vector2(center,43.),534.,186.,true,.961)
    h.hit("map",Rect2(center-171.,6.,342.,65.),"Island map")
    h.label(title,center,18.,21,SALT,h.NUM,1,3)
    h.label(notice,center,46.,16,SUN if done or b.wrong>.0 else SEA,h.NUM,1,3)
    if not b.playing or encore:return
    var n=b.refrain.size()
    var start=center-31.*(n-1)
    for i in n:
        var high=b.refrain[i]==1
        var seen=done or can_play or listening and i<b.cursor
        var answered=done or can_play and i<b.cursor
        var focus=can_play and i==b.cursor or listening and i+1==b.cursor
        var at=Vector2(start+62.*i,95.+((-6. if high else 6.) if seen else .0))
        if not seen:
            h.arc(at,3.63,Color(SALT,.468),1.,1.4)
            continue
        var hue=SEA if answered else SUN if focus else SALT
        var width=52.
        var box=Rect2(at.x-.5*width,at.y-14.,width,28.)
        h.slab(box.position.x,box.position.y,width,28.,Color("243d39ec") if answered else KELP,Color(hue,.948 if focus else .274),14)
        if answered:h.glyph("check",at.x,at.y,18.,hue)
        else:h.label("High" if high else "Low",at.x,at.y-10.,14,hue,h.NUM,1,2)
    var above="A" if h.pad else "Space"
    var first="LB" if h.pad else "Q"
    var other="X" if h.pad else "E"
    var total=6.
    for k in [[first,"Low"],[other,"High"],[above,"Surface"]]:
        total+=maxf(27.,h.width(k[0],14,h.NUM)+16.)+33.+h.width(k[1],16)
    var x=h.dims.x-28.-total
    h.slab(x,y-21.,total,42.,KELP,Color(SALT,.143),21)
    var at=x+15.
    at+=control(h,first,"Low","sense",at,y,SUN if can_play and b.refrain[b.cursor]==0 else SEA)
    at+=control(h,other,"High","use",at,y,SUN if can_play and b.refrain[b.cursor]==1 else SEA)
    control(h,above,"Surface","surface",at,y,SALT)

