extends "res://ui/ink.gd"
const Sim=preload("res://simulation/simulation.gd")
const Habitat=preload("res://world/habitat.gd")
const Bust=preload("res://ui/specimen.gd")
const Journal=preload("res://simulation/journey.gd")
const Field=preload("res://ui/field_hud.gd")
var field=Field.new()
var coach=preload("res://ui/coach.gd").new()
const ACTIONS=["bite","sing","dash","sense"]
const KEYS=["1","2","3","4"]
const COLORS=[Color("863f30"),Color("88612a"),Color("20665f"),Color("304e75")]
const ACTION_HELP=["Bite nearby prey  ·  %d damage","Sing to a creature  ·  %.1f m","Dodge an attack  ·  17 stamina","Reveal food and tracks  ·  %d m\nHold to approach quietly and listen"]
const BEARINGS=["N","NE","E","SE","S","SW","W","NW"]
const BARS=[Color("dc7050"),Color("edbc60"),Color("71c8ab")]
const ALMOST=Color("121c1bc9")
const VIOLET=Color("e4b4fa")
const MILK=Color("fff1d2")
const DARK=Color("0e1719")
const RADAR=23.
const Channels=preload("res://ui/river_chart.gd")
const PACK_COMMAND={
    "fetch":["Fetch","fruit","Your pack fetches nearby fruit. If the bush is farther\naway, follow your companion to the patch."],
    "recall":["Call back","paw","Whistle your companion back before it picks the fruit."],
    "bringing":["Returning","fruit","Your friend is bringing sunfruit. Stay nearby."],
    "resting":["Fetch","fruit","Your pack needs a moment before fetching more fruit."],
    "cover":["Fall back","shield","Call your pack out of a charge and give them time to heal."],
    "attack":["Attack","bite","Let companions rejoin the fight when they’re ready."],
    "healing":["Resting","heart","Hurt companions rest beside you until they can rejoin."]
}
var w:Sim
var view:Habitat
var portrait=Bust.new()
var portrait_dirty=true
var now=.0
var messages=[]
var numbers=[]
var headlines=[]
var pin={}
var hit_alpha=.0
var saving=.0
var blink=.0
var landmarks=[]
var retreat=.0
var glow=.0
var idle=.0
var vacant=0.
var signal_text=""
var read_time=0.
var held=""
var vfx:ShaderMaterial
var last_goal=""
var mark_time=.0
var danger=""
var clear_time=.0
var no_labels=false
var compact=false
var pulse=.0

func _init():
    super._init()
    add_child(portrait)

func setup(world:Sim,habitat:Habitat,effects:ShaderMaterial=null):
    view=habitat
    vfx=effects
    w=world
    field.reset()
    coach.reset(w)
    portrait_dirty=true
    danger=""
    clear_time=.0
    numbers.clear()
    headlines.clear()
    messages.clear()
    pin={}
    held=""
    hover=""
    active=""
    tick(0.)

func event(e:Dictionary):
    match e.event:
        "bloom_part":
            field.bloom_site=e.site
            field.bloom_until=w.clock+18.
        "toast":
            if messages.size() and messages[0].label==e.label:
                messages[0].age=.18
                return
            messages.push_front({"age":.0,"label":e.label,"icon":e.icon,"color":e.color,"y":-7.})
            if messages.size()>4:messages.pop_back()
        "banner":
            headlines.append({"age":.0,"label":e.label,"detail":e.detail,"icon":e.icon,"wanderer":e.get("wanderer","")})
            if headlines.size()>3:headlines.remove_at(1)
        "text":
            var origin=Wild.point(e.at,e.h)
            var bias=Vector2(sin(now*622.)*9.,0.)
            for v in numbers:
                if v.origin.distance_squared_to(origin)<1.2 and v.age<.37:bias.y+=21.
            numbers.append({"origin":origin,"age":.0,"label":e.label,"color":e.color,"offset":bias})
        "morph":
            portrait_dirty=true
        "shake":
            # A nearby stomp or a successful block can move the lens.
            # Only tint the player's view when a strike caused an injury.
            if e.get("injury",false):hit_alpha=maxf(hit_alpha,e.force*4.3)

# Keep the cue and health bar still throughout the fight. A competing
# discovery stays in the queue until the player is free to read it.
func guarding()->bool:
    return not w.duet and not w.trial.get("peace",false) and w.trial.get("target",{}).get("boss",false)

func quiet_banner()->bool:
    return guarding() or clear_time>0.

func tick(dt:float):
    # Only Full displays the portrait. Rebuild once after a morph or switching modes.
    if portrait_dirty and Wild.settings.hud=="Full":
        portrait.show_model(view.actors.hero.sculpt)
        portrait_dirty=false
    now+=dt
    pulse=.5 if Wild.settings.reduce_motion else .5+.5*sin(now*4.)
    saving=maxf(.0,saving-dt)
    glow=maxf(.0,glow-dt)
    hit_alpha=maxf(.0,hit_alpha-2.41*dt)
    danger=w.Guardian.field_cue(w,view.cam.heading,pad) if w.shocks or w.battle>.0 else ""
    # A predator may attack again after a short recovery. Keep the
    # discovery queued across successive warnings, then let it resume.
    if danger:clear_time=2.13
    elif w.battle<=.0 or w.epic.active:clear_time=.0
    else:clear_time=maxf(.0,clear_time-dt)
    for i in range(headlines.size()-1,-1,-1):
        var kind=headlines[i].wanderer
        if kind and not w.ranges.can_introduce(w,kind):headlines.remove_at(i)
    if not headlines.is_empty() and not quiet_banner():
        headlines[0].age+=dt
        if headlines[0].age>3.7:headlines.pop_front()
    for i in range(messages.size()-1,-1,-1):
        var m=messages[i]
        m.age+=dt
        m.y=lerpf(m.y,float(i)*37.,1.-exp(-dt*17.))
        if m.age>3.6:messages.remove_at(i)
    for i in range(numbers.size()-1,-1,-1):
        numbers[i].age+=dt
        if numbers[i].age>1.521:numbers.remove_at(i)
    if vfx:
        vfx.set_shader_parameter("pain",.13*hit_alpha if Wild.settings.reduce_motion else hit_alpha)
        vfx.set_shader_parameter("hungry",(.541+.137*pulse)*clampf(1.-w.player.health/(w.health_max*.27),0.,1.))
        vfx.set_shader_parameter("sense",.32*minf(1.,w.scanned))
    pin=w.marker()
    if w.orders.scouting and not w.outing.targets(w):
        var scout=w.orders.runner
        pin={"pos":scout.pos,"title":w.fauna[scout.kind].name,"icon":"paw","color":AU,"actor_id":scout.id}
    coach.advance(self,dt)
    field.advance(self,dt)
    queue_redraw()

func _draw():
    if not w:return
    begin()
    compact=dims.x<1310.
    if no_labels:return
    if w.dive.active:
        preload("res://ui/dive_meter.gd").paint(self,field)
        return
    if w.nacre.active and not w.duet and not w.down:
        field.shell_rhythm(self)
        return
    if w.tailwind.active:
        field.in_flight(self)
        return
    var subtle=Wild.settings.hud=="Field" and w.duet.is_empty()
    if w.prowl.active and not w.duet and not w.down and not w.battle and not w.trial and not w.epic.present and not danger:
        world_labels(subtle,false)
        if subtle:
            field.compass(self)
            field.vitality(self)
            field.field_menu(self)
        else:
            vital()
            compass()
            map_corner()
        field.listening(self,subtle)
        notifications(subtle)
        return
    if w.aloft and w.b.has("windborne") and w.Updrafts.unoccupied(w):
        if subtle:
            field.compass(self)
            field.field_menu(self)
            field.vitality(self)
        else:
            vital()
            compass()
            map_corner()
        preload("res://ui/air_meter.gd").paint(self,field)
        notifications(subtle)
        return
    if w.duet.is_empty():
        var epic=w.get("epic")
        var boss=epic and epic.active
        world_labels(subtle,boss)
        if boss:field.epic_bar(self,epic)
        if subtle:
            field.paint(self,boss)
        else:
            vital()
            if not boss:compass()
            map_corner()
            var meeting=field.visiting(w)
            if not meeting and not boss:
                if w.outing.targets(w):pass
                elif w.trial.is_empty() and w.ranges.job.is_empty():goal()
                else:challenge()
            action_row()
            tips_and_keys()
            mutate()
            if meeting:field.ray_prompt(self,false)
            elif not boss:
                if preload("res://ui/dive_meter.gd").offer(self):preload("res://ui/dive_meter.gd").invite(self,false)
                else:
                    context()
                    if not field.tree_prompt(self,false):field.yearling(self,false)
    else:
        duet()
    if w.duet.is_empty():
        coach.paint(self)
        notifications(subtle)
    if not hover.is_empty() and hover in tips and hover==key_at(get_local_mouse_position()):
        tooltip(get_local_mouse_position()/unit,tips[hover])

func vital():
    var p=w.player
    var center=Vector2(70,71)
    var studio=hit("studio",Rect2(21,19,94,108),"Open the creature builder  ·  V")
    circle(center,47.,Color("0b1413b8"))
    arc(center,45.,Color(AU,.67),1.,1.)
    circle(center,40.5,Color("243531"))
    circle(center+Vector2(6,1),34.5,Color("3a483c"))
    disc(portrait.get_texture(),center,40.8)
    arc(center,41.,MILK if studio else Color("e9c78b"),1.,1.76)
    var badge=center+Vector2(0,38)
    tile(badge,15.,SHADOW,Color("f3bd6f"),1.18)
    tile(badge,12.,DARK,EDGE)
    label(str(w.rank),badge.x,badge.y-11.,16,MILK,NUM,1)
    var name=fit(p.name,182,23,TITLE)
    var edge=label(name,127,21,23,IV,TITLE,0,4)
    var level=Wild.book.levelNames[clampi(w.rank-1,0,Wild.book.levelNames.size()-1)].to_upper()
    spread(level,138+edge,30.,13,AU,NARROW,1.633,0,3)
    var vals=[p.health,p.food,p.stamina]
    for i in 3:
        var high=w.health_max if not i else 100
        var val=vals[i]
        var y=64.+i*19.
        var fill=Color("fa644e").lerp(Color("ffe1a7"),pulse*.37) if val<19. else BARS[i]
        glyph(["heart","meat","bolt"][i],135,y,15.,fill,true)
        progress(Vector2(151,y-6.),143.,12.,val/high,fill,Color("afae9172"),4)
        label("%d / %d"%[ceili(val),high],307,y-8.4,14,MILK,NARROW,0,4)
        hit("vital"+str(i),Rect2(123,y-9,245,18),["Health  ·  Rest at your nest to recover","Nutrition  ·  Eat to keep up your strength","Stamina  ·  Used to sprint and dash"][i])
    if not w.party.is_empty():
        for j in w.party.size():
            var a=w.party[j]
            var info=w.fauna[a.kind]
            var at=Vector2(52+j*55,146)
            var tip=info.name+"  ·  "+info.gift
            var working=a.id==w.orders.runner.get("id")
            var hurt=w.orders.recovering.has(a.kind)
            if a.hp<info.health and not w.trial:tip+="\nPet your companion to restore 12 health."
            var hot=hit("pack-"+a.kind,Rect2(at-Vector2.ONE*21,Vector2.ONE*42),tip,a.kind)
            circle(at,22.,DARK)
            disc(w.stock.face(a.kind),at,19.)
            arc(at,20.,EDGE)
            var color=RUST if hurt else AU if working else JADE
            arc(at,20.,MILK if hot else color,a.hp/info.health,2.)
            circle(at+Vector2(14,13),8.,OLIVE)
            glyph("heart" if hurt else "fruit" if working else "link",at.x+14,at.y+13,11.,color)
        order(32.+55.*w.party.size())

func order(x:float):
    var cmd=w.orders.option(w)
    if not cmd:return
    var info=PACK_COMMAND[cmd]
    var busy=cmd in ["bringing","resting","healing"]
    var label_text=info[0]
    var color=DUST if busy else AU if cmd in ["attack","recall"] else JADE
    var hot=hit("pack",Rect2(x,128.,138.,36.),info[2])
    slab(x,128.,138.,36.,OLIVE if hot and not busy else ALMOST,color if hot or held=="pack" else EDGE,6)
    if busy:
        var badge=Vector2(x+19.,146.)
        if cmd=="resting":
            var wait=w.orders.ready-w.p.elapsed
            arc(badge,11.,JADE,1.-wait/w.orders.BREATHER,1.6)
            label(str(ceili(wait)),badge.x,badge.y-9.,14,IV,NUM,1,0)
        else: glyph(info[1],badge.x,badge.y,19.,AU if cmd=="bringing" else JADE)
    else:keycap("RS" if pad else "G",x+7.,135.,14,22)
    if cmd in ["resting","fetch","attack","cover","recall"]:
        glyph(info[1],x+47.,146.,17.,color)
        label(label_text,x+62.,136.,15,IV if hot else color,NUM,0,0)
    else:label(label_text,x+38.,136.,15,IV,NUM,0,0)

func goal():
    var y=180. if w.party.size() else 144.
    var count=mini(3,w.journal.size())
    var hot=hit("goals",Rect2(20,y,282,36+25*count),"Journey log  ·  L")
    var x=43.
    var color=IV if hot else AU
    tile(Vector2(x,y+13),9.,ALMOST,color)
    glyph("sparkles",x,y+13,10.,color)
    var branch=Field.choosing_path(w)
    var early=Field.early_path(w)
    var title="CHOOSE A PATH" if branch else w.chapter.title.to_upper()
    var span=spread(title,x+17,y,20,color,NARROW,1.219,0,4)
    glyph("right",x+30+span,y+13,16.,color,true)
    y+=33.
    var start=0
    if w.journal.size()>count:
        start=clampi(w.journal.find(w.guide),0,w.journal.size()-count)
    for i in range(start,start+count):
        if early and i>0:
            var prompt="Choose a path    "+("LT + Right" if pad else "L") if i==1 else "Fossils, nest help or body moves"
            label(prompt,x+17.,y,16 if i==1 else 14,AU if i==1 else MILK,NUM,0,4)
            y+=25.
            continue
        var g=w.journal[i]
        var done=g.have==g.total
        var c=JADE if done else IV
        if done:glyph("check",x,y+10.,15.,JADE,true)
        else:tile(Vector2(x,y+10.),4.87,Color(AU,.39) if w.guide==g else ALMOST,AU)
        var text=g.label
        if branch and g.choice and i>start:text="or   "+text
        if g.kind=="practice" and not branch and Field.practice_cue(self):text=Field.practice_cue(self)
        label(fit(text,167.,16,NUM),x+17.,y,16,c,NUM,0,4)
        label("%d / %d"%[g.have,g.total],x+231.,y+.81,16,c if done else MILK,NARROW,2,4)
        y+=25.
    if w.Instincts.next_choice(w.p)>=0:
        y+=11.
        var h=hit("instincts",Rect2(29,y,246,43),"Choose one instinct per level")
        slab(29,y,246,43,OLIVE if h else NIGHT,AU if h else Color("bfa078"),5)
        glyph("adaptation",51,y+21,22.,AU)
        label("Instinct" if pad else "Choose an instinct",73,y+10.,16,AU if not h else IV,NUM,0,0)
        keycap("LT + Down" if pad else "K",175. if pad else 240.,y+10.,14,23)
        y+=44.
    elif w.Skills.ready(w.p) and w.can_edit:
        y+=11.
        var h=hit("skills",Rect2(29,y,246,43),"Open the skill tree")
        slab(29,y,246,43,OLIVE if h else NIGHT,AU if h else Color("bfa078"),5)
        glyph("level",51,y+21,22.,AU)
        label("Spend a skill point",73,y+10.,16,AU if not h else IV,NUM,0,0)
        if not pad:keycap("6",240.,y+10.,14,23)
        y+=44.
    if not w.ranges.offer.is_empty():
        var offer=w.ranges.offer
        y+=16
        var h=hit("invitation",Rect2(29,y,251,63),"Track a nearby encounter  ·  "+w.ranges.dens[offer.id].title)
        slab(28,y,254,63,ALMOST,AU if h else EDGE,5)
        glyph(offer.icon,51,y+32,24.,AU)
        spread("NEARBY  /  "+str(roundi(offer.pos.distance_to(w.player.pos)))+" M",76,y+8,13,AU,NARROW,1.4,0,0)
        label(offer.title,76,y+26,16,IV,NUM,0,0)
        glyph("right",257,y+31,16.,DUST)

func compass():
    var x=dims.x*.5
    var y=69.
    var wide=minf(191.,x-378.)
    var yaw=view.cam.heading
    var region=w.location_name()
    spread(region,x,16.,22,IV,TITLE,1.561,1,4)
    var tick=wide/13.
    for i in range(-13,13):
        var tone=Color(IV,.472*(1.-pow(absf((i+.5)/13.),2.)))
        draw_line(Vector2(x+tick*i,y),Vector2(x+tick*(i+1),y),tone,1.,true)
    for i in 64:
        var d=wrapf(yaw+float(i)*PI/32.,-PI,PI)*wide/1.243
        if absf(d)>wide:continue
        var opacity=clampf(3.-absf(d)/wide*3.,0.,1.)
        var h=8. if i%4==0 else 4.
        draw_line(Vector2(x+d,y-h),Vector2(x+d,y),Color(IV,.71*opacity),1.,true)
        if i%8==0:spread(BEARINGS[int(i/8)],x+d,47.,14,Color(MILK,opacity),NARROW,.9,1,3)
    tile(Vector2(x,y+1),6.7,AU,VOID,1.5)
    if not pin.is_empty() and w.trial.get("site","") not in ["ember","star"]:
        var delta=pin.pos-w.player.pos
        var angle=wrapf(PI+yaw-Wild.aim(delta),-PI,PI)
        var pos=clampf(angle/1.243,-1.,1.)*wide
        var edge=absf(pos)>=wide-.01
        var s="%s   %d m"%[pin.title,ceili(delta.length())]
        var dx=x+pos
        var tint=pin.color.lightened(.16)
        if not edge:tile(Vector2(dx,y+1),5.6,tint,VOID,1.)
        var l=width(s,15)
        dx=clampf(dx,x-wide-8.+l*.5,x+wide+8.-l*.5)
        glyph(pin.icon,dx-l*.5-14.,y+22.,17.,tint,true)
        label(s,dx,y+12.,15,tint,NUM,1,4)
        if edge:
            var ax=dx+(-l*.5-33. if pos<0 else l*.5+15.)
            glyph("left" if pos<0 else "right",ax,y+22.,15.,tint,true)
        hit("map",Rect2(dx-l*.5-34.,y+6.,l+62.,31.),"View on the island map  ·  M")

func can_show_clock()->bool:
    return w.can_edit and not w.aloft and not w.b.swim and not w.nacre.active and not w.b.glide and w.Shelters.rest_site(w)!=""

func rest_clock(x:float,y:float):
    var time=clock_label(w.day*1440.,true)
    var tip="Day %d   ·   Sleep until sunrise or nightfall"%w.days
    var shortcut="LT + Up → RS" if pad else "N"
    var span=149.+maxf(21.,width(shortcut,13)+13.)
    if pad:tip+="\nOn the map, click the right stick."
    var hot=hit("rest_time",Rect2(x,y-17.,span,34.),tip)
    slab(x,y-17.,span,34.,OLIVE if hot else Color("0a1417bc"),AU if hot else K.CLEAR,17)
    glyph("moon" if w.night else "day",x+19.,y,17.,AU,true)
    label(time,x+34.,y-10.,15,IV,NUM,0,2)
    label("Sleep",x+87.,y-10.,15,AU if hot else IV,NUM,0,2)
    keycap(shortcut,x+138.,y-10.,13,21.)

func map_corner():
    var at=Vector2(dims.x-109.,101.)
    var r=77.
    var turn=view.cam.heading
    var me=w.player.pos
    var hot=hit("map",Rect2(at-Vector2.ONE*80.,Vector2.ONE*162),"Island map  ·  M")
    circle(at,82.,Color("0a1111ad"))
    arc(at,80.,AU if hot else Color("d4bf8f9c"),1.,1.)
    circle(at,77.,Color("17383c"))
    disc(Wild.plate("starfall"),at,r,(me-w.CENTER)/Wild.SPAN+Vector2(.5,.5),RADAR/Wild.SPAN,turn,Color("d2ddca"))
    Channels.radar(self,at,r,me,RADAR,turn)
    arc(at,75.5,Color("20282175"),1.,3.)
    for a in w.animals:
        var delta=a.pos-me
        if delta.length_squared()>RADAR*RADAR*.91 or a.mode=="dead":continue
        var size=3.21 if a.size>1.8 else 2.48 if a.role!="young" else 1.9
        var q=at+delta.rotated(turn)*r/RADAR
        var hunter=w.fauna[a.kind].temper=="hunter"
        var c=JADE if a.ally or a.kind in w.p.friendships else RUST if a.aggro>0 or hunter else AU if a.role in ["giant","rogue"] else IV
        if a.ally:size=3.7
        if w.Nemesis.same(w,a):
            size=4.2
            c=RUST
            arc(q,size+3.,RUST,1.,1.6)
        circle(q,size+1.,VOID)
        circle(q,size-.4,c)
        if a.aggro>0 and a.prey=="player":arc(q,size+1.4,Color(RUST,.73),1.,1.4)
    for a in w.food_near(me,RADAR):
        if a.timer>0 or me.distance_squared_to(a.pos)>RADAR*RADAR*.89:continue
        var bones=a.type=="fossil"
        if bones and w.form.tail!="lantern" and not w.fitted("lure") and not w.instinct("trail") and w.scanned<=0:continue
        var q=at+(a.pos-me).rotated(turn)*r/RADAR
        if bones:tile(q,3.25,CYAN,VOID)
        elif a.type in ["sunfruit","berry"] and w.feeding("sip"):circle(q,2.188,AU)
        elif w.scanned>0 or a.type=="sunfruit":circle(q,1.58,Color("ffb756"))
    for den in w.ranges.dens.values()+w.sites.values()+[w.nest]:
        var delta=den.pos-me
        if delta.length_squared()>RADAR*RADAR*.889:continue
        var q=at+delta.rotated(turn)*r/RADAR
        var is_site=den.tag=="site"
        var c=den.tint if is_site else AU if den.tag=="nest" else JADE if den.id in w.p.visits else IV
        circle(q,7.2,ALMOST)
        glyph("bloom" if is_site else "nest",q.x,q.y,11.,c)
    if w.scanned>0.:
        var t=1.-posmod(int(w.scanned*100),210)*.01/2.1
        arc(at,r*t,Color(CYAN,1.-t),1.,1.8)
    if not pin.is_empty():
        var delta=(pin.pos-me).rotated(turn)
        var q=at+(delta*r/RADAR).limit_length(r-3.)
        tile(q,7.7,VOID,pin.color,1.5)
        tile(q,3.,pin.color)
    pointer(at,PI+turn-w.player.yaw,9.5)
    var np=at+Vector2.UP.rotated(turn)*(r-10.)
    circle(np,9.,ALMOST)
    label("N",np.x,np.y-9.,14,MILK,NARROW,1,0)
    keycap("LT + Up" if pad else "M",at.x+(9. if pad else 50.),at.y+52.,13,21)
    var daylight=w.day
    var icon="moon" if w.night else "dusk" if daylight<.30 or daylight>.675 else "day"
    var time="Day %d   ·   %s"%[w.days,clock_label(daylight*1440.,true)]
    if can_show_clock():rest_clock(at.x-(163. if pad else 85.),at.y+99.)
    else:
        glyph("drop" if view.climate.rain>.1 else icon,at.x-62,at.y+99,17,AU,true)
        label(time,at.x+9.,at.y+89.,15,IV,NUM,1,4)
    for i in 3:
        var xy=Vector2(at.x-115,57+i*44)
        var key=["pause","sound","journal"][i]
        var name=["pause","sound" if Wild.settings.sound else "muted","book"][i]
        var h=hit(key,Rect2(xy-Vector2.ONE*19.,Vector2.ONE*38.),["Pause  ·  Esc","Mute or restore sound  ·  U","Field guide  ·  J"][i])
        circle(xy,18.,OLIVE if h else ALMOST)
        arc(xy,18.,AU if h else EDGE,1.,1.)
        glyph(name,xy.x,xy.y,19.,AU if h else IV)

func action_row():
    var call_id=w.instinct_call
    var body_move=w.special.active
    var count=4+int(call_id!="")+int(body_move!="")
    var can_cycle=w.special.choices.size()>1
    var active=!w.special.barred(w,body_move)
    var pitch=89. if count>4 else 92.
    for i in count:
        var x=dims.x*.5+(i-(count-1)*.5)*pitch
        var y=dims.y-86.
        var at=Vector2(x,y)
        var move=i==count-1 and body_move!=""
        var call_slot=i==4 and not move
        var extra=call_slot or move
        var ability=w.Moves.INDEX[body_move] if move else w.Instincts.INDEX[call_id] if call_slot else []
        var tone=ability[4].darkened(.482) if move else w.Instincts.COLORS[call_id].darkened(.48) if call_slot else COLORS[i]
        var a="technique" if move else "call" if call_slot else ACTIONS[i]
        var tip=ability[2].replace(". ",".\n") if extra else ACTION_HELP[i]%w.power if i==0 else ACTION_HELP[i]%w.voice_range if i==1 else ACTION_HELP[i] if i==2 else ACTION_HELP[i]%w.sense_range
        if move:
            tip=ability[0]+"   ·   "+Wild.book.parts[w.special.choices[body_move]].title+"   ·   %.1f s recovery"%w.Moves.cooldown_for(w.p,body_move)+"\n"+ability[2]
            if can_cycle:tip+="\nZ   ·   Switch body moves"
            if not active:
                tone=Color("434c4b")
                tip+="\nAvailable after this encounter"
        var h=hit(a,Rect2(x-40.,y-39.,80.,109.),tip)
        var left=w.cooldown[a]
        var percent=clampf(1.-left/w.recovery[a],0.,1.)
        var active_state=w.b.bite>0 if i==0 else w.b.sing>0 if i==1 else w.b.dash>0 if i==2 else w.scanned>0.
        if extra:active_state=w.special.running(body_move) if move else w.b.gust>0.
        var c=IV if h else AU if active_state else Color("dcc093")
        circle(at,36.,Color("0e1615dd"))
        arc(at,34.,c if not left else EDGE,1.,1.127)
        arc(at,30.,c,1. if left<=0 else percent,1.922)
        circle(at,27.,tone.darkened(.55))
        circle(at+Vector2(0,-.8),26.,tone.darkened(.169))
        circle(at+Vector2(0,-3.4),21.,tone)
        if h or held==a:circle(at,27.,Color(IV,.163))
        glyph(ability[1] if extra else a,x,y,32.,MILK,true)
        if not i and w.b.riposte>0.:
            arc(at,38.,AU,w.b.riposte*.25,3.)
            label("×2",x+23,y-40.,17,AU,NUM,1,4)
        if call_slot and w.b.gust>0.:arc(at,38.,CYAN,w.b.gust*.125,3.)
        if move and w.special.running("brace"):
            arc(at,38.,ability[4],1.-w.special.age/w.special.duration,3.71)
        elif left>.198:
            circle(at,27.,Color(VOID,.687))
            label("%.1f"%left,x,y-14.,20,IV,NUM,1)
        keycap(preload("res://ui/controller.gd").ACTIONS.get(a,"") if pad else "X" if move else "5" if call_slot else KEYS[i],x-36,y-36,13,20)
        if move and can_cycle:
            var choice=w.special.choices.keys()
            var other=choice[(choice.find(body_move)+1)%choice.size()]
            var next=w.Moves.INDEX[other]
            var target=Vector2(x+60.,y)
            var swap=hit("cycle",Rect2(x+43.,y-31.,47.,68.),"Z   ·   Switch to "+next[0]+"\n"+next[2])
            circle(target,18.5,OLIVE if swap else ALMOST)
            arc(target,18.5,AU if swap else EDGE,1.,1.45)
            glyph(next[1],target.x,target.y,20.,next[4])
            keycap("Right" if pad else "Z",target.x-(22. if pad else 10.),y+18.,13,19.)
        spread((ability[0] if extra else a).to_upper(),x,y+41.,15 if extra else 16,MILK if h else IV,NARROW,1.27 if extra else 1.72,1,4)

func tips_and_keys():
    var x=32.
    var y=dims.y-127.
    var dx=keycap("LS" if pad else "WASD",x,y)
    label("Move",x+dx+7.,y+1.,14,IV,NUM,0,3)
    if pad:keycap("RS",x+116.,y)
    else:glyph("mouse",x+124,y+11.,17.,IV,true)
    label("Look" if pad else "Drag to look",x+(160. if pad else 140.),y+1.,14,IV,NUM,0,3)
    y+=28
    dx=keycap("LT" if pad else "Shift",x,y)
    label("Sprint",x+dx+7.,y+1.,14,IV,NUM,0,3)
    dx=keycap("A" if pad else "Space",x+116.,y)
    label("Jump / Glide" if w.has_wings() else "Jump",x+dx+123.,y+1.,14,IV,NUM,0,3)
    y+=33
    var h=hit("help",Rect2(x,y,127,34))
    slab(x,y,127,34,OLIVE if h else ALMOST,AU if h else EDGE,4)
    if pad:
        keycap("View",x+9.,y+6.,13)
        label("Controls",x+55.,y+7.,15,IV,NUM,0,0)
    else:
        glyph("keyboard",x+19.,y+17.,17.,IV)
        label("Controls",x+35.,y+7.,15,IV,NUM,0,0)
        keycap("H",x+97.,y+6.,13)
    if saving>0:
        var alpha=minf(saving*1.76,1.)
        glyph("save",x+151,y+17,16,Color(JADE,alpha))
        label("Saved",x+165,y+7,14,Color(IV,alpha),NUM)

func mutate():
    var x=dims.x-211.
    var y=dims.y-82.
    var p=w.player
    var ok=w.can_edit
    var buying=w.guide.get("kind")=="adapt"
    var fact=("Open the parts shop  ·  V" if buying else "Evolve your creature  ·  V") if ok else "Reach safety or finish the encounter to evolve"
    var gift=field.preview_part(w)
    if gift:fact="Preview in the builder. Apply to keep the change."
    var h=hit("evolve",Rect2(x,y,178.,53.),fact)
    var c=(Color("c6f9d8") if h or w.guide.get("kind")=="adapt" and pulse>.68 else Color("9bdabe")) if ok else Color("738d80")
    var pigment=Color("132624")
    var outline=Color("172320b6")
    var points=PackedVector2Array([Vector2(x,y+8.),Vector2(x+8.,y),Vector2(x+178,y),Vector2(x+178,y+45.),Vector2(x+170.,y+53.),Vector2(x,y+53.)])
    draw_colored_polygon(points,c)
    points.append(points[0])
    draw_polyline(points,outline,2.,true)
    draw_rect(Rect2(x+5.,y+5.,168.,43.),Color(VOID,.233),false,1.)
    if gift:
        label("Try "+Wild.book.parts[gift].title,x+89.,y+5.,16,pigment,NUM,1,0)
        label("LT + View" if pad else "V",x+89.,y+27.,14,pigment,NUM,1,0)
    elif pad:
        keycap("LT + View",x+13.,y+16.,13,22,IV)
        label("Parts" if buying else "Evolve",x+97.,y+13.,18,pigment,NUM,0,0)
    else:
        glyph("dna",x+30.,y+27.,26.,pigment)
        spread("PARTS" if buying else "EVOLVE",x+57.,y+12.,22,pigment,NARROW,2.116,0,0)
        keycap("V",x+144.,y+16.,14,22,IV)
    var row=y-24.
    var right=dims.x-32.
    var span=label("%d DNA"%p.dna,right,row-12.,18,IV,NARROW,2,4)
    glyph("dna",right-span-15.,row,20,JADE,true)
    var n=label(str(int(p.fruits)),right-span-45.,row-12.,18,IV,NARROW,2,4)
    glyph("fruit",right-span-60.-n,row,19,AU,true)
    hit("pouch",Rect2(right-span-78.-n,row-15.,span+78.+n,30.),"Spend DNA on anatomy. Offer sunfruit to wary animals.")

func context():
    var a=w.near
    var walking=w.destination.is_empty() and not w.route.is_empty()
    var routed=walking or (not w.route.is_empty() and w.live(w.destination))
    if routed:a=w.destination
    if w.trial or not walking and not w.live(a) or w.b.stun>0.:return
    var tracking=routed and w.command=="track"
    var hint={"icon":"route","color":AU} if walking else w.waypoint if tracking else w.describe(a)
    if hint.is_empty():return
    var s="Stop walking" if walking else "Track  "+hint.title if tracking else hint.verb+"  "+hint.title
    if not walking and a.tag=="nest":s=hint.verb+"   ·   "+hint.title
    if routed and not tracking and not walking:s="Approach  "+hint.title
    var extra=false
    if not walking and not tracking and a.tag=="animal" and not a.ally and not a.has("crossing") and hint.icon!="fruit":
        extra=w.offer_hint(a)
    var length=width(s,17)+(108. if routed else 90.)
    var offer_size=142. if pad else 113.
    var x=dims.x*.5-(length+(offer_size+6. if extra else 0.))*.5
    var y=dims.y-181.
    var hover_a=hit("cancel" if routed else "use",Rect2(x,y,length,42.),"Stop following" if routed else "Interact  ·  E")
    slab(x,y,length,42.,OLIVE if hover_a else NIGHT,hint.color if hover_a else EDGE,6,1,true)
    var span=keycap(("B" if routed else "X") if pad else "Esc" if routed else "E",x+9.,y+9.,14,24)
    glyph(hint.icon,x+span+30.,y+21.,21.,hint.color)
    label(s,x+span+49.,y+9.,17,IV,NUM,0,0)
    if extra:
        x+=length+6
        var offer=hit("offer",Rect2(x,y,offer_size,42.),"Give a sunfruit to this creature")
        slab(x,y,offer_size,42.,OLIVE if offer else NIGHT,AU if offer else EDGE,6)
        keycap("Down" if pad else "R",x+9.,y+9.,14,24)
        if pad:x+=29.
        glyph("fruit",x+52.,y+21.,19.,AU)
        label("Offer",x+69.,y+11.,15,IV,NUM,0,0)

func project(pt:Vector3)->Vector2:
    if view.cam.is_position_behind(pt):return Vector2.INF
    var xy=view.cam.unproject_position(pt)/unit
    return xy if Rect2(Vector2(5.,4.),dims-Vector2(10.,15.)).has_point(xy) else Vector2.INF

func free_label(xy:Vector2,span:float,h=22.)->bool:
    if not xy.is_finite():return false
    var r=Rect2(xy-Vector2(span,h)*.5,Vector2(span,h))
    if r.position.y<115. or r.end.y>dims.y-134. or r.position.x<10 or r.end.x>dims.x-12:return false
    if w.party and r.position.x<344. and r.position.y<170.:return false
    if (r.position.x<281. and r.position.y<(304. if w.party.size() or not w.ranges.offer.is_empty() else 235.)) or (r.end.x>dims.x-235. and r.position.y<221.):return false
    if not headlines.is_empty() and r.position.y<212. and r.position.x<dims.x*.5+217 and r.end.x>dims.x*.5-217:return false
    for prev in landmarks:
        if prev.intersects(r):return false
    landmarks.append(r)
    return true

func reserve_silhouette():
    var actor=view.actors.hero
    if not actor or not actor.r:return
    var body=actor.r
    var core=body.core
    var head=body.head
    if actor.pose.size()>1:head=actor.pose[1]*head
    for part in [[core,body.width*1.27,body.depth*1.46],[head,.375*body.size,.43*body.size],[body.neck,body.depth,body.depth]]:
        var center=project(actor.global_transform*part[0])
        if not center.is_finite():continue
        var horizon=project(actor.global_transform*part[0]+view.cam.global_basis.x*part[1]*w.scale)
        var crown=project(actor.global_transform*part[0]+view.cam.global_basis.y*part[2]*w.scale)
        if not horizon.is_finite() or not crown.is_finite():continue
        var radius=Vector2(horizon.distance_to(center),crown.distance_to(center))
        landmarks.append(Rect2(center-radius,radius*2.))

func young_bearing():
    var trip=w.outing
    if not trip.active or not Wild.settings.labels:return
    var lost=trip.gap>6.1
    var lead=trip.stage==trip.LEAD and trip.dig<=.0 or trip.stage==trip.SEEK and trip.index==2 and trip.visit_time>.0
    if not lost and not lead:return
    var child=trip.child
    var top=child.y+1.44
    if trip.index<view.actors.family.size():
        var body=view.actors.family[trip.index]
        if body.visible:
            var brow=body.global_transform*(body.pose[1]*body.r.head)
            top=maxf(top,brow.y+.514*child.size)
    var at=project(Vector3(child.pos.x,top+.442,child.pos.y))
    if not free_label(at,27.,23.):return
    var pts=PackedVector2Array([at+Vector2(-6.3,-1.),at+Vector2(.0,4.1),at+Vector2(6.3,-1.)])
    draw_polyline(pts,Color("051713c4"),4.86,true)
    draw_polyline(pts,JADE,2.62,true)

func world_labels(subtle=false,boss=false):
    landmarks.clear()
    if guarding() or danger:landmarks.append(Rect2(dims.x*.5-230.,73.,460.,114.))
    if subtle:reserve_silhouette()
    if w.outing.active:young_bearing()
    var pos=w.player.pos
    var can_show=Wild.settings.labels
    var scan=w.scanned>0.
    var hp=pin.get("id","")
    var looking=view.hovered.get("id","")
    var focus=w.focus.get("id","")
    var near=w.near.get("id","")
    var arr=[]
    for a in view.actors.visible_animals:
        if not w.live(a) or a.boss:continue
        var d=pos.distance_to(a.pos)
        var engaged=not a.ally and (a.aggro>0 and a.prey=="player" or a.hp<w.fauna[a.kind].health and d<6.)
        var hot=a.id==looking or a.id==focus or a.id==hp
        if a.ally and not hot and not scan:continue
        var rare=a.role in ["rogue","giant"] or w.Nemesis.same(w,a)
        var reach=26. if rare else w.sense_range if scan else 12.32 if can_show else 0.
        if subtle and not scan and not hot and not engaged and not rare and (not w.started or d>6.):continue
        if not hot and not engaged and d>reach:continue
        if a.role=="young" and not hot and not scan:continue
        var order=d-(35 if engaged else 31 if hot else 17. if rare else 0.)
        arr.append([order,a,engaged,hot,d])
    arr.sort_custom(func(a,b):return a[0]<b[0])
    var count=0
    for row in arr:
        var a=row[1]
        var q=project(view.actors.label_point(a))
        if not q.is_finite():continue
        var stats=w.fauna[a.kind]
        var foe=w.Nemesis.same(w,a)
        var rare=a.role in ["rogue","giant"] or foe
        var active_target=row[3]
        var color=RUST if row[2] or a.role=="raider" else JADE if a.ally or a.kind in w.p.friendships else AU if rare else IV
        var s=stats.name if a.has("ambush") or not a.role in ["young","raider"] else ("Yearling" if a.role=="young" else "Nest raider")
        if foe:
            s=w.Nemesis.title(w.p)
            color=RUST
        # Everyone's level, so a hard fight or a cold shoulder is no surprise.
        if w.Skills.measured(w,a) and not a.kind in w.p.friendships:
            s+="   Lv %d"%w.Skills.level(stats)
            if not rare and not row[2] and w.Skills.charm_gap(w,a) and w.Skills.might_gap(w,a):color=K.MUTED
        var icon="claw" if foe else "crown" if a.role=="giant" else "claw" if a.role=="rogue" else "link" if a.ally else "heart" if a.kind in w.p.friendships else "alert" if row[2] else ""
        var px=18 if rare or active_target or row[2] else 15
        q.y-=12
        var label_width=width(s,px)+30.
        var label_height=54. if row[2] or rare else 27.
        if foe:
            # A close rival can tower over the frame. Keep its name below
            # the compass, on its body, rather than losing it.
            q.y=maxf(q.y,160.)
            if q.x<label_width*.5+12. or q.x>dims.x-label_width*.5-12. or q.y>dims.y-150.:continue
            landmarks.append(Rect2(q-Vector2(label_width,label_height)*.5,Vector2(label_width,label_height)))
        elif not free_label(q,label_width,label_height):
            if not (row[2] or active_target and (scan or a.id==looking)):continue
            var open=false
            for step_y in [32.,65.,97.]:
                if free_label(q-Vector2(0,step_y),label_width,label_height):
                    q.y-=step_y
                    open=true
                    break
            if not open:continue
        var shift=9. if icon else 0.
        var span=label(s,q.x+shift,q.y-px*.64,px,color,NUM,1,4)
        if icon:glyph(icon,q.x-span*.5-6.,q.y,15.,color,true)
        if row[2] or (active_target and a.hp<stats.health):
            progress(q+Vector2(-48.,13.),96.,8.,a.hp/stats.health,color)
        elif rare:spread("RIVAL" if foe else a.role.to_upper(),q.x,q.y-31.,13,AU,NARROW,1.43,1,4)
        count+=1
        if count>=(9 if scan else 3):break
    var supplies=([view.hovered] if w.live(view.hovered) and view.hovered.tag not in ["animal","epic"] else [])
    if not boss and w.nacre.eligible(w):
        for f in w.nacre.fans.values():
            var distance=pos.distance_squared_to(f.pos)
            var seen_radius=w.sense_range if scan else 13.6
            if f.id not in w.p.shells and (distance<seen_radius*seen_radius or hp==f.id and distance<481.):supplies.append(f)
    if not supplies and w.epic.found and w.epic.eligible(w) and w.epic.visible_clue and scan:supplies.append(w.epic.scar())
    if not w.ranges.job.is_empty():supplies.append_array(w.ranges.job.sites)
    if hp and not hp in w.actors and (not subtle or scan or (w.started and not boss and not w.battle)):
        var pinned=w.orchard.named(w.foods,hp)
        if w.live(pinned):supplies.append(pinned)
    var fossil_sense=w.form.tail=="lantern" or w.fitted("lure") or w.instinct("trail")
    var smell=w.feeding("sip")
    if scan or fossil_sense or smell:
        var detection=w.sense_range
        for a in w.food_near(pos,detection):
            if not w.live(a):continue
            if not (scan or (fossil_sense and a.type=="fossil") or (smell and a.type in ["sunfruit","berry"])):continue
            if pos.distance_squared_to(a.pos)<detection*detection:supplies.append(a)
        if scan:
            for a in w.ranges.dens.values():
                if pos.distance_to(a.pos)<detection:supplies.append(a)
    var total=0
    var seen={}
    for a in supplies:
        if a.id in seen:continue
        seen[a.id]=true
        var focus_a=a.id==looking
        var tagged=a.id==hp
        var q=project(Wild.point(a.pos,1.83 if a.tag=="den" else 2.78 if a.tag=="site" else 1.18*a.get("size",1.)))
        if not free_label(q,135. if focus_a else 30.,42.):continue
        var desc=w.describe(a)
        var ink=desc.color
        var r=15. if focus_a or tagged else 11.
        if tagged:q.y-=4.*pulse
        circle(q,r,ALMOST)
        arc(q,r,Color(ink,.739),1.,1.1)
        glyph(desc.icon,q.x,q.y,r*1.341,ink)
        if focus_a:label(desc.title,q.x,q.y-39.,15,IV,NUM,1,4)
        if tagged:
            draw_polyline(PackedVector2Array([q+Vector2(-6,6.+r),q+Vector2(0,11.+r),q+Vector2(6,6.+r)]),AU,2.41,true)
        total+=1
        if total>=14:break
    if not pin.is_empty() and not hp and pos.distance_to(pin.pos)>3.2 and (not subtle or scan):
        var q=project(Wild.point(pin.pos,4.33))
        if free_label(q,40.,42.):
            circle(q,16.,ALMOST)
            arc(q,16.,pin.color)
            glyph(pin.icon,q.x,q.y,21.,pin.color)
            tile(q+Vector2(0.,23.),4.,pin.color)

func challenge():
    var trial=w.trial
    var x=dims.x*.5
    var y=184. if w.party.size() else 153.
    var job=w.ranges.job
    if not job.is_empty():
        var hint=controls(job.info.task)
        if job.type=="bloom" and job.started:hint="Return to the nest."
        var count="%d / %d"%[job.count,job.needed]
        var title=job.info.title
        glyph(job.info.icon,43,y+13,20,AU,true)
        spread(title.to_upper(),61,y,19,AU,NARROW,1.27,0,4)
        label(hint,34,y+30.,15,IV,NUM,0,4)
        progress(Vector2(34,y+61.),203.,10.,job.time/job.total,JADE if job.time>14 else RUST)
        label("%ds"%ceili(job.time),249,y+54.,16.,IV,NUM,0,4)
        label(count,299,y+54.,16.,AU,NUM,0,4)
        if job.type=="defend":
            for i in 4:glyph("egg",42+22*i,y+91,18,AU if i<job.shells else RUST,true)
        return
    if trial.site=="tide":
        tide_run(trial)
    elif not trial.target.is_empty():
        var a=trial.target
        var info=w.fauna[a.kind]
        progress(Vector2(x-206,119.),412.,15.,a.hp/info.health,RUST,EDGE,5)
        var hint=""
        var color=AU
        if w.guardian:
            var guard=w.guardian
            color=JADE if guard.exposed else AU
            if guard.jump_now(w,a) or a.mode=="lunge" or a.mode=="windup" and a.timer<=guard.LOCK_TIME:color=RUST
            var caption="Exposed" if guard.exposed else "Guarded" if guard.guarded() else "Armored"
            label(info.name,x-204.,84.,22,IV,TITLE,0,4)
            label("Phase %d   ·   "%guard.phase+caption,x+204.,90.,16,color,NUM,2,4)
            tile(Vector2(x,126.),5.,AU if guard.phase==1 else VOID,AU)
            hint=guard.cue(w,a,view.cam.heading,pad)
        else:
            label(info.name,x,84.,22,IV,TITLE,1,4)
            hint=w.Guardian.story_cue(w,a,view.cam.heading,pad)
            if hint.begins_with("Bite now"):color=JADE
            elif hint.begins_with("Jump now") or a.mode=="lunge" or a.mode=="windup" and a.timer<=w.Guardian.LOCK_TIME:color=RUST
        warning(hint,color)

func warning(text:String,tint:Color):
    var hint=controls(text)
    var x=dims.x*.5
    var span=width(hint,17,NUM)+32.
    slab(x-span*.5,142.,span,35.,NIGHT,Color(tint,.62),5)
    label(hint,x,148.,17,tint,NUM,1,0)

func notifications(subtle=false):
    for item in numbers:
        if subtle and (item.label.ends_with(" DNA") or item.label.ends_with(" food")):continue
        var point=project(item.origin)
        if not point.is_finite():continue
        var t=item.age
        var show=clampf((1.521-t)*2.6,.0,1.)
        # Let stacked hits rise and fade beneath the prompt instead of
        # pinning them all to the same row at its lower edge.
        var center=absf(point.x-dims.x*.5)<256. and (guarding() or danger)
        if center:point.y=maxf(276.,point.y)
        var y=point.y-(27. if Wild.settings.reduce_motion else t*57.)-item.offset.y
        if center:show*=smoothstep(179.,202.,y)
        label(item.label,point.x+item.offset.x,y,22 if t<.22 else 19,Color(item.color,show),NUM,1,4)
    if danger:warning(danger,AU if danger.begins_with("Watch") else RUST)
    if subtle:
        field.dispatches(self)
        return
    for m in messages:
        var t=m.age
        var alpha=clampf(minf(t*7.45,(3.6-t)*2.35),.0,1.)
        var y=dims.y-217.-m.y
        var span=width(controls(m.label),15)
        var x=dims.x-30.-span-51.
        var ink=Color(m.color,alpha)
        if alpha>.032:
            slab(x,y,span+51.,32.,Color(VOID,.814*alpha),Color(ink,.217*alpha),6)
            glyph(m.icon,x+19.,y+16,18.,ink)
            label(controls(m.label),x+35.,y+5.,15,Color(IV,alpha),NUM,0,0)
    if headlines.is_empty() or not w.duet.is_empty() or quiet_banner():return
    var head=headlines[0]
    var t=head.age
    var fade=clampf(minf(t*4.44,(3.7-t)*1.451),0.,1.)
    var cy=113.+(37. if not w.trial.is_empty() else 0.)-(0. if Wild.settings.reduce_motion else 11.)*(1.-fade)
    var x=dims.x*.5
    var wide=maxf(width(head.label,22,TITLE)+103.,width(controls(head.detail),15)+50.)
    slab(x-wide*.5,cy,wide,74.,Color(VOID,.804*fade),Color(AU,.356*fade),5)
    var dx=label(head.label,x+14.,cy+8.,22,Color(IV,fade),TITLE,1,0)
    glyph(head.icon,x-dx*.5-10.,cy+23.,25.,Color(AU,fade))
    label(controls(head.detail),x,cy+41.,15,Color(AU,fade),NUM,1,0)

# Each phrase uses the same three key labels on the ribbon and the buttons.
# Pitch, position and symbols all convey information without colour or sound.
func duet():
    var d=w.duet
    var x=dims.x*.5
    var y=dims.y-252.
    var state=d.phase
    var keys=["X","A","Y"] if pad else ["1","2","3"]
    var responding=state=="echo"
    var message={"listen":"Listen","echo":"Your turn","oops":"Try again","cheer":"In harmony"}[state]
    if state=="cheer" and d.earned and d.round==d.rounds and not d.voice in w.p.cadences:
        message="In rhythm    +5 DNA"
    elif state=="oops" and d.mistakes==d.chances:message="Call interrupted"
    var tone=RUST if state=="oops" else JADE if state=="cheer" else IV
    var leave_box=Rect2(dims.x-157.,28.,126.,44.)
    var leave=hit("leave-song",leave_box,"Leave this duet")
    slab(leave_box.position.x,28.,126.,44.,OLIVE if leave else NIGHT,AU if leave else K.CLEAR,22)
    var back="B" if pad else "Esc"
    var span=keycap(back,dims.x-145.,38.,14,24)
    label("Leave",dims.x-134.+span,39.,16,IV,NUM,0,0)
    field.shadow(self,Vector2(x,57.),639.,159.,true,.838)
    label(fit(d.title,501.,29),x,25.,29,IV,NUM,1,3)
    var caption=("Duet    ·    Round %d of %d"%[d.round,d.rounds]) if d.rounds>1 else "Duet"
    if d.get("listening",false):caption+="    ·    Extra chance for listening"
    label(caption,x,69.,16,IV,BODY,1,3)
    slab(x-313.,y,626.,221.,Color("0f191bf5"),Color("ffffff27"),28,1,true)
    label(message,x,y+17.,23,tone,NUM,1,0)
    for i in d.chances:
        glyph("heart",x-274.+i*21.,y+35.,17.,K.RED if i<d.chances-d.mistakes else Color("637071"))
    if state not in ["cheer","oops"]:
        var replay=hit("replay",Rect2(x+148.,y+10.,145.,44.),"Hear this phrase again")
        glyph("repeat",x+180.,y+35.,18.,AU if replay else IV)
        label("Replay",x+196.,y+24.,15,AU if replay else IV,NUM,0,0)
        keycap("LB" if pad else "R",x+252.,y+23.,14,23)
    var count=d.notes.size()
    var spacing=minf(62.,493./maxi(1,count-1))
    var start=x-float(count-1)*spacing*.5
    var at=y+89.
    for i in count:
        var k=d.notes[i]
        var point=Vector2(start+i*spacing,at)
        var known=i<d.heard or state!="listen"
        var finished=i<d.reply and state!="listen"
        var highlight=(responding and d.reply==i) or (state=="listen" and d.heard-1==i and d.flash>0.)
        var c=Journal.TONES[k] if known else GREY
        if i:draw_line(point+Vector2(-spacing+23.,0.),point-Vector2(23.,0.),Color("52605f"),1.8,true)
        if highlight:
            arc(point,23.,Color(c,.459),1.,2.1)
            if responding and d.last_note>=.0 and not Wild.settings.reduce_motion:
                var amount=clampf((w.clock-d.last_note)/maxf(.01,d.interval),0.,1.)
                arc(point,23.,IV,amount,2.5)
        if finished:
            var timed=d.accents[i]
            circle(point,17.5,Color(AU if timed else c,.138))
            glyph("music" if timed else "check",point.x,point.y,19.,AU if timed else c)
            arc(point,17.5,AU if timed else c,1.,1.4)
        elif known:
            circle(point,17.5,c)
            label(keys[k],point.x,point.y-12.,17,VOID,NUM,1,0)
        else:
            circle(point,17.5,OLIVE)
            circle(point,3.3,GREY)
    for i in 3:
        var left=x-290.+197.*i
        var col=Journal.TONES[i]
        var position=Vector2(left,y+132.)
        var hot=hit("note-"+str(i),Rect2(position,Vector2(186.,58.)))
        var playing=d.key==i and d.flash>0.
        var clicked=hot and responding
        var pressed=playing or clicked or d.pending==i
        var fill=col if playing or d.pending==i else col.darkened(.12) if clicked else OLIVE
        if playing and state=="oops":fill=K.RED
        var ink=VOID if pressed else IV
        slab(left,y+132.,186.,58.,fill,col if pressed else K.CLEAR,16)
        var box=Vector2(left+34.,y+161.)
        circle(box,16.,Color(VOID,.78) if pressed else col)
        label(keys[i],box.x,box.y-11.,16,IV if pressed else VOID,NUM,1,0)
        label(Journal.NOTES[i],left+62.,y+148.,18,ink,NUM,0,0)
        for step in 3:
            var high=[5.,9.,6.][step]*(1. if playing else .717)
            var p=Vector2(left+151.+step*5.,y+161.)
            draw_line(p-Vector2(0,high),p+Vector2(0,high),ink if pressed else col,2.2,true)
    var line="Repeat the notes in order. Any speed works."
    if state=="cheer":line="Listen for the next phrase" if d.round<d.rounds else "Duet complete"
    elif state=="oops":line="Keep your place and try the highlighted note." if d.mistakes<d.chances else "Sing again to retry."
    elif responding:
        if d.in_sync:line="On beat"
        elif d.voice not in w.p.cadences:line="Match the rhythm for a bonus."
        else:line="Follow the highlighted notes."
    label(line,x,y+195.,14,AU if d.in_sync and responding else DUST,BODY,1,0)


func tide_run(run:Dictionary):
    var remaining=(57. if Wild.settings.difficulty=="Story" else 44.)-run.time
    if run.countdown>0.:
        var center=dims.x*.5
        var baseline=dims.y*.307
        var p=Vector2(center,baseline+42.)
        field.shadow(self,p+Vector2(0.,28.),453.,275.,true,.813)
        var fraction=ceili(run.countdown)-run.countdown
        arc(p,51.,Color(IV,.38),1.,3.)
        arc(p,51.,AU,1. if Wild.settings.reduce_motion else fraction,3.2)
        label(str(ceili(run.countdown)),center,p.y-42.,59,IV,NUM,1,3)
        var controls="LT  Sprint      B  Dash" if pad else "Shift  Sprint      3  Dash"
        label(controls,center,baseline+117.,18,IV,NUM,1,3)
    var left=dims.x-282.
    var top=31.
    # Both HUD modes reserve this area during an active trial.
    if Wild.settings.hud=="Full":
        left=38.
        top=194. if w.party else 151.
    var record=w.p.stage==6 and not w.p.tideMastered
    var split=run.get("has_delta",false)
    var height=165. if record and split else 141.
    field.shadow(self,Vector2(left+118.,top+48.),452.,height*1.364,true,.885)
    glyph("flag",left+10.,top+13.,20.,AU,true)
    label("Gate %d of %d"%[mini(run.gate+1,w.course.size()),w.course.size()],left+30.,top+1.,18,IV,NUM,0,4)
    label("%.1f s left"%maxf(0.,remaining),left+244.,top+3.,15,RUST if remaining<9. else Color(IV,.9),NUM,2,3)
    for i in w.course.size():
        var color=JADE if i<run.gate else AU if i==run.gate else Color(IV,.405)
        var width=244./w.course.size()
        slab(left+i*width,top+37.,width-3.,4.,color,K.CLEAR,2)
    top+=52.
    label("%.2f s"%run.time,left,top,19,IV,NUM,0,4)
    if split:
        var ahead=run.delta<-.005
        var gap=absf(run.delta)
        var words="Even" if gap<.005 else "%.2f s "%gap+("ahead" if ahead else "behind")
        label(words,left+244.,top+1.,16,JADE if ahead else IV if gap<.005 else AU,NUM,2,4)
    elif w.p.bestTime>0.:
        label("Best   %.2f"%w.p.bestTime,left+244.,top+1.,16,IV,NUM,2,4)
    if record:
        var on_pace=run.time==0. or Journal.mastery_time(run.time)
        label("Mastery    %d seconds"%Journal.MASTERY_SECONDS,left,top+31.,15,JADE if on_pace else DUST,NUM,0,4)

