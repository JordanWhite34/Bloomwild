extends "res://tests/folio.gd"
const Archive=preload("res://simulation/archive.gd")
const Track=preload("res://simulation/instincts.gd")
var checks=0

func check(test:bool,tag:String):
    checks+=1
    if not test:push_error("Failed "+tag)

func sample(tag:String):
    if graphics:await shot("instincts-"+tag)

func _ready():
    w=World.new()
    graphics=DisplayServer.get_name()!="headless"
    add_child(book)
    book.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    book.setup(w,1)
    book.show_page("instincts")
    await sample("start")
    check(not w.learn("fruit"),"locked")
    w.p.stage=1
    w.p.level=2
    w.refresh_stats()
    book.show_page("instincts")
    await sample("first")
    var range1=w.sense_range
    var delay=w.recovery.dash
    book.activate("choice:trail")
    book.activate("learn")
    check(w.sense_range==range1+14.,"sense")
    w.settle(Vector2(18.,0.))
    check(not w.learn("fleet"),"must visit home")
    book.activate("choice:fleet")
    await sample("away")
    book.activate("wayhome")
    check(book.page=="map" and book.selected_point.pos==w.nest.pos,"map directions")
    w.settle(w.nest.pos)
    check(w.learn("fleet") and w.recovery.dash<delay*.81,"dash charge")
    check(w.learn("fruit"),"forage")
    w.player.health=25.
    w.consume(w.closest_food(18.,"sunfruit"))
    check(w.player.fruits==2 and w.player.health==47.,"double fruit")
    w.p.level=6
    w.p.stage=5
    w.p.blooms=["grove","ember","tide","star"]
    w.refresh_stats()
    book.show_page("instincts")
    book.activate("choice:mimic")
    book.activate("learn")
    w.start_song({},"Test",3,1)
    check(w.duet.chances==4,"harmony")
    w.duet.clear()
    book.activate("choice:roar")
    await sample("call")
    book.activate("learn")
    check(w.instinct_call=="roar","call")
    var a=w.animals.filter(func(v):return v.kind=="cinder" and v.role!="young")[0]
    a.pos=w.player.pos+Vector2(1.,1.)
    a.mode="windup"
    a.timer=.25
    a.aggro=8.
    a.yaw=Wild.aim(w.player.pos-a.pos)
    check(w.learn("retort"),"hunter")
    w.act("dash")
    check(w.b.riposte==4.,"ready")
    var hp=a.hp
    w.attack(a)
    check(w.b.riposte==0. and hp-a.hp==w.power*2,"counter")
    w.act("call")
    check(a.stagger>2.94 and w.cooldown.call==21.,"stagger")
    w.live_world(.08)
    check(a.mode=="rest" and a.stagger>2.901,"interrupt")
    check(not w.learn("spring"),"combat lock")
    w.battle=0.
    w.cooldown.call=0.
    w.settle(w.nest.pos)
    check(w.learn("spring"),"healer")
    w.player.health=6
    w.act("call")
    check(w.player.health==42. and w.b.immunity==2.,"healing")
    check(w.learn("gust") and w.cooldown.call>0,"no reset via swap")
    w.cooldown.call=0.
    w.act("call")
    check(w.b.gust==8. and w.cooldown.call==24.,"sprint")
    w.p.friendships=["puffle","glint","brist","sentinel"]
    check(w.learn("alpha") and w.pack_limit==3,"alpha")
    check(w.learn("pack"),"pack")
    check(w.learn("tide"),"tide")
    for kind in w.p.friendships.slice(0,3):w.call_ally(kind)
    check(w.party.size()==3 and w.armor>=12,"party")
    book.activate("choice:alpha")
    await sample("chosen")
    book.show_page("journal","sentinel")
    await sample("pack")
    var g=Archive.pack(w)
    var reloaded=Archive.unpack(JSON.parse_string(JSON.stringify(g)))
    check(reloaded.p.instincts==w.p.instincts,"save 5 skills")
    check(reloaded.party.size()==3,"save party")
    check(reloaded.cooldown.call==24.,"save call")
    w.settle(w.nest.pos)
    check(w.learn("tracker") and w.party.size()==2,"smaller party")
    var dna=w.player.dna
    w.consume(w.closest_food(200.,"fossil"))
    check(w.player.dna==dna+30,"digging")
    check(w.learn("bound"),"bound")
    w.act("jump");w.act("jump");w.act("jump")
    check(w.b.jumps==2,"bonus jump")
    w.settle(w.nest.pos)
    check(w.learn("slip"),"ambush")
    check(w.learn("revive"),"survival")
    w.b.immunity=0.
    w.b.safe=0.
    w.b.peace=0.
    w.settle(Vector2(-25.,11.))
    w.damage(3000,"cinder")
    check(not w.down and w.player.health==ceilf(w.health_max*.5),"revive once")
    w.b.immunity=0.
    w.damage(3000,"cinder")
    check(w.down,"same day")
    check(Track.sanitize(["mimic","mimic","mimic",{"a":2},"alpha"],4)==["","mimic","","",""],"invalid save")
    check(Track.sanitize(null,6)==["","","","",""],"earlier save")
    print("Instinct tests done ",checks," checks")
    get_tree().quit()

