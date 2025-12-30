extends "res://tests/pilot.gd"
const Moves=preload("res://simulation/moves.gd")
const Lab=preload("res://simulation/atelier.gd")
const SAMPLE=1./42.

func stage(lv=4):
    w.p.level=lv
    w.p.stage=lv-1
    w.p.friendships=[]
    w.p.met=1
    w.p.eaten=2
    w.p.instincts=["trail","pack","spring","",""]
    w.player.dna=541
    w.player.food=80.
    w.refresh_stats()
    w.refresh_goals()
    w.b.safe=.0
    w.b.immunity=.0

func design(kind,move):
    var bench=Lab.new(w.player,w.rank)
    var paid=kind in w.player.owned
    var price=0 if paid else Wild.book.parts[kind].price
    var cash=w.player.dna
    if kind.begins_with("part_"):bench.add(kind.trim_prefix("part_"),true)
    else:bench.equip(Wild.book.parts[kind].slot,kind)
    var parts=bench.draft
    parts.technique=move
    var evolved=w.evolve(parts,w.player.name)
    check("learn "+kind,evolved and w.special.active==move)
    check("paid once "+kind,w.player.dna==cash-price)
    w.events.clear()

func anatomy():
    stage(2)
    for k in Moves.INDEX:
        var list=Moves.ORGANS[k]
        check("instruction "+k,not list.is_empty() and Wild.icon(Moves.INDEX[k][1]) and Moves.INDEX[k][3]>0)
        for item in list:
            check("published "+item,Wild.book.parts.has(item) and Moves.source(item)==k)
            var lab=Lab.new(w.player,2)
            if item.begins_with("part_"):lab.add(item.trim_prefix("part_"),true)
            else:lab.equip(Wild.book.parts[item].slot,item)
            check("supported "+item,Moves.supported(lab.draft).get(k)==item)
            var trial_model=Design.clean(lab.draft)
            trial_model.technique=k
            check("design "+item,Design.clean(trial_model).get("technique")==k)
            if Wild.book.parts[item].level>2:
                check("locked "+item,not w.evolve(trial_model,"Locked"))
    var bad=w.player.model.duplicate(true)
    bad.technique="spit"
    check("design cannot grant a move",w.evolve(bad,w.player.name) and not w.special.active)
    bad.technique=42
    check("invalid move",not Design.clean(bad).has("technique"))
    var staged=w.player.model.duplicate(true)
    staged.form.feet="claws"
    w.p.level=1
    w.p.stage=0
    w.p.eaten=0
    w.p.met=0
    check("preview under age",w.evolve(staged,w.player.name) and not w.special.active)
    w.act("technique")
    check("level one",w.cooldown.technique==.0)
    stage()
    check("grown",w.special.active=="pounce")
    w.player.model=Wild.book.base.duplicate(true)
    w.refresh_stats()

func clear_area(seed_pos:Vector2=Vector2.ZERO):
    for x in range(w.animals.size()-1,-1,-1):
        var a=w.animals[x]
        if a.id.begins_with("practice"):
            w.actors.erase(a.id)
            w.animals.remove_at(x)
        elif a.pos.distance_to(seed_pos)<16.:
            a.pos=seed_pos+Vector2(0.,-25.)+Wild.dir(a.seed*6.2)*1.28
            a.home=a.pos
            a.y=Wild.floor_at(a.pos)
            a.mode="idle"
            a.timer=120.
    w.awake.clear()
    w.cells.clear()
    w.events.clear()
    w.focus={}
    w.selected={}
    w.nearby={}
    w.near={}
    w.party=[]
    w.trial={}
    w.guardian=null
    w.battle=.0
    w.cooldown.technique=.0
    w.cooldown.bite=.0
    w.b.stun=.0
    w.b.hurt=.0
    w.b.lean=.0
    w.b.sing=.0
    w.b.bite=.0
    w.b.safe=.0
    w.b.immunity=.0
    w.b.peace=.0
    w.shocks.clear()
    w.duet={}
    w.settle(seed_pos)
    w.player.yaw=PI
    w.camera_yaw=.0
    w.player.stamina=100.
    w.player.health=w.health_max
    w.player.food=71.
    w.cooldown.sing=.0
    w.started=true

func animal(at:Vector2,kind:String="brist",mode="idle")->Dictionary:
    var a=w.make_animal({"id":"practice"+str(w.animals.size()),"kind":kind,"x":at.x,"z":at.y,"yaw":.0,"size":1.,"seed":.346,"timer":28.})
    a.mode=mode
    w.select(a)
    return a

func advance(seconds:float,direction=Vector2.ZERO,glide=false):
    var n=ceili(seconds/SAMPLE)
    for i in n:w.update(seconds/n,direction,false,glide)

func reload(data):
    return Archive.unpack(JSON.parse_string(JSON.stringify(data)))

func behavior():
    clear_area()
    design("part_bladder","spit")
    w.act("technique")
    check("empty field, no spend",w.cooldown.technique==0.)
    var a=animal(Vector2(0,-8.))
    var hp=a.hp
    a.role="young"
    w.act("technique")
    check("protect young",not w.special.action and a.hp==hp)
    a.role="wild"
    a.ally=true
    w.act("technique")
    check("protect pack",not w.special.action and a.hp==hp)
    a.ally=false
    a.tame=21.
    w.act("technique")
    check("protect a gift",not w.special.action)
    a.tame=.0
    w.act("technique")
    var clock=w.cooldown.technique
    check("windup",w.special.action=="spit" and clock==6.)
    advance(.229)
    check("venom leaves the jaw",not w.special.projectile.is_empty() and w.special.trace.size()>1 and a.hp==hp)
    advance(.43)
    check("strike",a.hp<hp and a.venom>3.1 and not w.special.projectile)
    check("proved spit","spit" in w.p.practiced)
    hp=a.hp
    advance(1.14)
    check("poison ticks",a.hp<hp)
    w.act("technique")
    check("recharge",not w.special.action)
    var snapshot=Archive.pack(w)
    var next=reload(snapshot)
    check("restore move and timer",is_equal_approx(next.cooldown.technique,w.cooldown.technique) and next.special.active=="spit")
    snapshot.progress=snapshot.progress.duplicate(true)
    var elapsed=w.p.elapsed
    snapshot.progress.shoal_rest={"12":elapsed+51,str(Wild.Continent.SCHOOL_COUNT-1):elapsed+11.,str(Wild.Continent.SCHOOL_COUNT):elapsed+2.,"14":elapsed-.01,"x":"oops"}
    snapshot.progress.catches=7
    next=reload(snapshot)
    check("school recovery",next.p.shoal_rest.size()==2 and next.p.shoal_rest.has(str(Wild.Continent.SCHOOL_COUNT-1)) and is_equal_approx(next.p.shoal_rest["12"],elapsed+42.) and next.p.catches==7)
    clear_area()
    a=animal(Vector2(0,-8.))
    hp=a.hp
    w.act("technique")
    advance(.2)
    a.pos.x=2.43
    advance(.64)
    check("dodged venom",hp==a.hp and not w.special.projectile and a.venom==0)
    clear_area()
    a=animal(Vector2(0,-8.))
    var cell=Vector2i(0,-1)
    var block={"x":.0,"z":-4.5,"top":42.,"r":.185}
    var existing=Wild.objects.has(cell)
    if not existing:Wild.objects[cell]=[]
    Wild.objects[cell].append(block)
    w.act("technique")
    advance(.72)
    check("intercepted by a trunk",a.hp==hp and not w.special.projectile and w.special.splash.z>-4.54 and w.special.splash.z<-4.)
    Wild.objects[cell].erase(block)
    if not existing:Wild.objects.erase(cell)
    clear_area()
    design("part_pincer","pounce")
    a=animal(Vector2(0,-6.2))
    w.player.stamina=4.
    w.act("technique")
    check("short of breath",not w.special.action and w.cooldown.technique==0.)
    w.player.stamina=100.
    w.act("technique")
    check("leap",w.special.action=="pounce" and w.player.stamina==82.)
    w.act("dash")
    check("dash locked",w.b.dash==0.)
    var peak=.0
    for i in 22:
        advance(.025)
        peak=maxf(peak,w.b.jump)
    check("travelled",w.player.pos.y<-3.62 and peak>.32)
    check("tackle",a.hp<hp and a.stagger>.53 and not w.special.action)
    check("proved pounce","pounce" in w.p.practiced)
    var left=w.cooldown.technique
    w.act("cycle")
    check("switch cooldown",w.cooldown.technique==left and w.special.active=="spit")
    clear_area()
    design("part_armor","brace")
    a=animal(Vector2(0,-2.22),"cinder","lunge")
    a.home=a.pos
    a.prey="player"
    a.aggro=6.
    a.timer=.29
    w.act("technique")
    hp=w.player.health
    check("armored",w.special.action=="brace")
    advance(.11)
    check("counter available",w.b.riposte>3. and w.player.health==hp and not w.special.action)
    check("proved brace","brace" in w.p.practiced)
    w.act("bite")
    check("counter used",w.b.riposte==0. and a.hp<Wild.book.bestiary.cinder.health)
    clear_area()
    w.act("technique")
    check("not covered from behind",not w.special.block(w,Vector2(0.,1.73)))
    w.shocks=[{"pos":Vector2(0,-1.),"radius":.83,"max":8.5,"speed":4.6,"kind":"warden","hit":false,"damage":19.}]
    hp=w.player.health
    advance(.051)
    check("floor wave ignores brace",hp>w.player.health and w.special.running("brace"))
    clear_area()
    design("wings","rise")
    w.act("technique")
    check("updraft",w.b.vy>10. and w.player.stamina==78.)
    advance(.57,Vector2.UP,true)
    check("high",w.b.jump>2.31)
    advance(.65,Vector2.UP,true)
    check("glide after lift",w.b.glide and w.p.glided>1.)
    check("proved rise","rise" in w.p.practiced)
    clear_area()
    design("part_plumes","dance")
    a=animal(Vector2(0,-8.),"mippit")
    w.act("technique")
    check("draw a partner",w.special.running("dance") and w.special.partner==a)
    advance(3.)
    check("approaches",a.pos.distance_to(w.player.pos)<w.voice_range and a.aggro<=0. and a.get("admired",false))
    check("proved dance","dance" in w.p.practiced)
    w.act("sing")
    check("earned tolerance",w.duet.get("chances")==3 and w.special.partner.is_empty())
    w.leave_song(false)
    clear_area()
    w.trial={"site":"tide","target":{},"peace":false}
    w.act("technique")
    check("no moves during race",not w.special.action)
    w.trial={}
    w.p.stage=3
    var prev=Wild.settings.difficulty
    Wild.settings.difficulty="Wild"
    w.settle(w.sites.ember.pos+Vector2(.35,1.52))
    check("guardian",w.begin_trial("ember"))
    if not w.trial.is_empty():
        a=w.trial.target
        var target_hp=a.hp
        w.special.active="spit"
        w.act("technique")
        advance(.484)
        check("Wild guard protects",a.hp==target_hp and not a.venom)
        w.stop_trial(false)
        check("leaving battle cancels projectile",not w.special.action and not w.special.projectile)
    Wild.settings.difficulty=prev

func flight():
    await entered_world
    manual_mode=true
    anatomy()
    behavior()
    await shutdown_test()
