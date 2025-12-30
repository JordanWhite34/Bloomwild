extends Node
const World=preload("res://simulation/simulation.gd")
const Founder=preload("res://simulation/founders.gd")
const Archive=preload("res://simulation/archive.gd")
const Territory=preload("res://simulation/colonies.gd")
var checks=0
var failures=0

func check(test:bool,text:String):
    checks+=1
    if not test:
        failures+=1
        printerr("FAILED ",text)

func _ready():
    var w=World.new()
    var species=Wild.book.bestiary.keys()
    var original_at_nest=w.ranges.dens.size()
    var count=w.animals.size()
    var first_player=w.player.duplicate(true)
    var key_order=Founder.KIN.keys()
    var capacity=0
    var sites=[Vector2(-72.,-3.),Vector2(184.,171.),Vector2(-208.,43.),Vector2(189.,-393.),Vector2(332.,415.),Vector2(-221.,-364.)]
    for index in 6:
        var key=Territory.SLOTS[index]
        check(key==w.colony.empty_slot(),"first available territory")
        var aim=Territory.propose(w,sites[index],key,103.)
        if not aim.is_finite():aim=Territory.near_player(w,key)
        print("Site ",key," ",aim," height ",Wild.soil(aim)," in ",Wild.habitat(aim))
        check(Territory.clear_site(w,aim),"legal location")
        var d=w.colony.draft(w,key,aim)
        check(d.habits.temper=="gentle" and d.introducing,"new stock draft")
        var original=Founder.design(key_order[index])
        var family={"1":Founder.design("veil")} if index==0 else {}
        var style={"temper":Territory.HABITS.keys()[index%3],"nest":Territory.NESTS[index],"count":index%3,"scale":2-index%3}
        var title="Colony "+str(index+1)
        var ok=w.colony.commit(w,key,original,title,aim,style,family)
        check(ok,"place "+key)
        if not ok:continue
        var pop=Territory.members(style)
        capacity+=pop
        var house=w.ranges.dens[Territory.den_id(key)]
        check(w.fauna[key].name==title and w.fauna[key].temper==style.temper,"identity")
        check(house.adults.size()+house.young.size()==pop,"mixed ages")
        check(house.variant==style.nest and w.ranges.available_jobs.has(house.id),"nest")
        check(w.stock.census[key].size()==pop,"census")
        check(w.stock.document(w,key).samples==Territory.draws(key,style),"editor census")
        var groups={}
        for id in house.adults+house.young:
            var animal=w.actors[id]
            groups[animal.build]=true
            check(animal.kind==key and animal.den==house.id and w.stock.animal(animal).foundation==key,"family "+id)
            check(animal.gait>0. and animal.home.distance_to(aim)<13. and Wild.soil(animal.home)>-.499,"wild birth")
        check(groups.size()==3,"each relative represented")
        check(w.stock.profile(key).size==Territory.METERS[2-index%3],"height")
        check(w.stock.document(w,key).model.cranium==original.cranium,"builder identity")
        check(w.orchard.named(w.foods,house.id+"berry0").type=="berry","parents can forage")
        check(not w.colony.commit(w,key,original,title,w.nest.pos,style),"protect home nest")
        check(not w.colony.commit(w,key,original,title,Vector2(15033,402),style),"reject distant water")
        w.settle(house.pos+Vector2(0,3.4))
        w.ranges.visit(w,house)
        check(w.known(key) and key not in w.p.seen,"separate discoveries")
        w.events.clear()
        w.b.safe=60.
        for i in 13:w.update(.137)
        check(w.ranges.begin(w,house.id,"stray"),"begin task")
        w.ranges.finish(w,false,false)
    check(w.colony.empty_slot()=="","all six slots")
    check(w.animals.size()==capacity+count,"population")
    check(w.ranges.dens.size()==original_at_nest+6,"density")
    check(Wild.book.bestiary.keys()==species and World.new().fauna.keys()==species,"no global population change")
    check(w.player.model==first_player.model and w.player.owned==first_player.owned,"unchanged player")
    var copied=Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w),"",true,true)))
    if copied:
        check(copied.colony.pack()==w.colony.pack(),"save and return")
        check(copied.stock.drawings.keys()==w.stock.drawings.keys(),"wild models")
        check(copied.fauna.size()==species.size()+6,"restored terrain")
        check(copied.stock.families.has("herd0") and copied.stock.families.herd0.has("1"),"broad variant saved")
        for key in Territory.SLOTS:
            if key not in copied.stock.introduced:
                check(false,"missing "+key)
                continue
            check(w.stock.census[key]==copied.stock.census[key] and w.stock.profile(key).name==copied.stock.profile(key).name,"restored family")
            check(copied.stock.appearance(key).form==w.stock.appearance(key).form,"restored proportions")
        var key="herd2"
        var den=Territory.den_id(key)
        var row=copied.ranges.dens[den]
        var recruit=copied.actors[row.adults[-1]]
        copied.p.friendships.append(key)
        copied.join(recruit,true)
        check(copied.has(key),"hunter joins pack")
        var change=Territory.propose(copied,Vector2(81.,151.),key,92.)
        var fewer={"temper":"wary","count":0,"nest":"ring","scale":0}
        check(copied.colony.commit(copied,key,Founder.design("piper"),"Reed beetle",change,fewer),"rehouse and reprofile")
        var changed=copied.ranges.dens[den]
        check(copied.has(key) and copied.actors.has(copied.party[0].id),"keep companion")
        check(changed.adults.size()==3 and changed.young.size()==1 and changed.pos==change,"changed brood")
        check(copied.stock.profile(key).temper=="wary","new behavior")
        check(copied.stock.census[key].size()==4 and not copied.actors.has(recruit.id),"fewer members")
        var again=Archive.unpack(Archive.pack(copied))
        check(again.has(key) and again.stock.profile(key).name=="Reed beetle","pack came back")
        var bad=Archive.pack(copied).duplicate(true)
        bad.colonies.herd3.x="NaN"
        bad.colonies.herd2.habits={"scale":1e9,"count":-1,"nest":"unknown","temper":"enemy"}
        bad.stock.herd4.model=15
        bad.colonies.herd5=bad.colonies.herd0
        var sanitized=Archive.unpack(bad)
        check(sanitized.stock.introduced.size()==3 and sanitized.fauna.herd2.temper=="gentle","sanitize bad recipes and conflicting nests")
        var resident=again.party.front()
        var sample=again.Calls.trace(again.Calls.animal(again,resident))
        again.p.voices[key]=sample.duplicate()
        var legacy=Archive.pack(again).duplicate(true)
        legacy.progress.erase("voice_prizes")
        var heard=Archive.unpack(legacy)
        check(heard.p.voice_prizes==[key] and heard.Journal.calls_heard(heard.p)==1,"legacy territory credited once")
        again.p.voice_prizes.append(key)
        var before=again.stock.turn(key)
        var diet=again.foods.size()
        again.p.studies.portrait={"day":1,"subject":key,"region":"meadow","print":""}
        again.p.stories.append(den+"_defense")
        again.p.kin.append(den)
        again.p.rivals.append(key)
        again.waypoint={"actor_id":resident.id,"pos":resident.pos}
        again.selected=resident
        again.destination=resident
        again.hints={}
        again.battle=2.0
        check(not again.colony.retire(again,key) and again.known(key),"block during encounter")
        again.battle=.0
        check(not again.colony.retire(again,"grazer"),"protect native family")
        check(again.colony.retire(again,key),"archive territory")
        check(not again.colony.retire(again,key),"cannot archive again")
        check(not again.party and not again.has(key) and not again.orders.runner,"release pack")
        check(not again.selected and not again.waypoint and not again.destination,"release selection")
        check(not again.known(key) and not again.stock.recorded(again,key),"forget friends")
        check(again.colony.empty_slot()==key and key not in again.fauna and key not in again.stock.introduced,"remove family")
        check(not again.animals.any(func(a):return a.kind==key) and resident.id not in again.actors,"no parents or young")
        check(again.stock.turn(key)>before and key not in again.stock.relatives,"versions")
        check(den not in again.p.kin and den not in again.p.visits and key not in again.p.rivals,"release day records")
        check(again.foods.size()==diet-2 and den not in again.ranges.dens and den not in again.ranges.available_jobs,"no nest or berry patch")
        check(again.p.studies.portrait.caption=="Reed beetle" and again.p.studies.portrait.subject=="former","keep caption")
        var after=Archive.unpack(Archive.pack(again))
        check(not after.known(key) and not after.party and after.p.studies.portrait.caption=="Reed beetle","restored absence")
        check(after.colony.reserves.size()==1,"archive saved")
        check(not again.p.voices.has(key) and not after.p.voices.has(key) and after.colony.reserves[0].get("recording")==sample,"call remains with retired herd")
        var article=after.colony.transplant(after,key,change,0)
        check(article.name=="Reed beetle" and article.habits==fewer and article.model.cranium==Founder.design("piper").cranium,"recover morphology")
        check(not after.colony.release_archive(9) and not after.colony.release_archive(-1),"protect missing stored designs")
        check(after.colony.commit(after,key,article.model,"New family",change,article.habits,article.family),"resettle")
        check(after.colony.resettle(after,key,0) and not after.colony.reserves,"consume archive")
        check(after.p.voices.get(key)==sample and Archive.unpack(Archive.pack(after)).p.voices.get(key)==sample,"recover original field call")
        check(not after.colony.honor(key),"no repeated visit reward")
        check(after.stock.profile(key).name=="New family" and after.p.studies.portrait.caption=="Reed beetle","do not relabel photos")
        for id in Territory.SLOTS:
            check(after.colony.retire(after,id),"retire "+id)
        check(after.colony.reserves.size()==6 and after.ranges.dens.size()==original_at_nest,"all removed")
        check(after.animals.size()==count and after.fauna.keys()==species,"original fauna")
        var broken=Archive.pack(after).duplicate(true)
        broken.reserve[1].model=false
        broken.reserve[2].family=false
        broken.reserve[4].preview=1
        broken.reserve.append(broken.reserve[0])
        check(Archive.unpack(broken).colony.reserves.size()==5,"sanitize archive")
    else:check(false,"save readable")
    print("Colonies ",checks," checks, ",failures," failures")
    get_tree().quit(int(failures>0))

