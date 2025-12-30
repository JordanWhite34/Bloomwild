extends Control
const Archive=preload("res://simulation/archive.gd")
const Form=preload("res://simulation/atelier.gd")
const DT=1./30.
var checks=0
var failed=0

func check(value:bool,label:String):
    checks+=1
    if not value:
        failed+=1
        push_error("Longwater • "+label)

func visit():
    var w=Archive.World.new()
    w.started=true
    w.settle(w.epic.BANK)
    check(not w.epic.eligible(w),"requires level 2")
    check(not w.stock.document(w,w.epic.ID),"undiscovered")
    w.p.level=2
    w.p.stage=1
    w.refresh_goals()
    w.waypoint={}
    w.events.clear()
    var objective=w.guide
    w.act("sense")
    check(w.epic.found,"sense detects track")
    check(not w.waypoint and w.guide==objective,"sense leaves the selected journey intact")
    check(w.events.any(func(e):return e.event=="toast" and "Longwater" in e.label),"first sound and clue")
    w.events.clear()
    w.epic.reveal(w)
    check(not w.events.any(func(e):return e.event=="toast" or e.event=="sound"),"no repeated callout")
    w.mark_location(w.nest.pos,"My chosen route")
    w.epic.reveal(w,true)
    check(w.waypoint.title=="My chosen route","detection respects an existing pin")
    w.waypoint={}
    w.act("use")
    check(w.epic.present and not w.epic.active and w.epic.stage=="rumble","investigate bank")
    return w

func until(w,key:String,timeout:float=15.)->bool:
    for frame in ceili(timeout/DT):
        if w.epic.stage==key:return true
        w.update(DT)
    check(false,"timed out looking for "+key+" found "+w.epic.stage)
    return false

func restore(w):
    return Archive.unpack(JSON.parse_string(JSON.stringify(Archive.pack(w))))

func song():
    var w=visit()
    var e=w.epic
    if not until(w,"emerge"):return
    check(e.active and e.known and not w.can_edit,"first sight")
    check(w.stock.document(w,e.ID).model.colossus,"epic builder")
    var fled=0
    for a in w.animals:
        if a.mode=="bolt" and a.pos.distance_to(e.body)<64.:fled+=1
    check(fled>0,"herd scatters")
    if not until(w,"rear"):return
    w.act("sing")
    check(e.notes==0,"answer on time only")
    var start=w.player.health
    if not until(w,"rest"):return
    check(w.player.health<start,"shockwave hit")
    w.act("sing")
    check(e.notes==1 and e.stage=="answer","call answered")
    if not until(w,"inhale"):return
    start=w.player.health
    var danger=e.threat
    w.settle(w.player.pos+Vector2(-5.6,-.83))
    check(e.threat==danger,"spit aim marked")
    if not until(w,"rest"):return
    check(w.player.health>=start,"dash clear")
    w.player.fruits=0
    w.act("offer")
    check(e.notes==1,"need fruit")
    w.player.fruits=1
    var before=w.player.dna
    w.act("offer")
    check(w.player.fruits==0 and e.victory=="calm" and e.stage=="calm","shared fruit")
    check(w.player.dna>=before+e.PAYOUT and w.player.owned.has("part_plates") and w.player.owned.has("six"),"award")
    if not until(w,"sleep",31.):return
    check(not e.active and not e.present and e.cooling>200.,"exit crossing")
    var custom=w.stock.document(w,e.ID)
    var bench=Form.new(custom,10)
    var g=bench.draft.duplicate(true)
    g.tailArc=.27
    check(w.stock.assign(w,e.ID,g),"publish edited epic")
    var recovered=restore(w)
    check(recovered.epic.cooling>200. and recovered.epic.victory=="calm","cooldown persists")
    check(recovered.stock.appearance(e.ID).get("colossus",false) and absf(recovered.stock.appearance(e.ID).tailArc-.27)<.001,"wild edits persist")
    recovered.started=true
    recovered.epic.cooling=0.
    recovered.settle(e.BANK)
    recovered.battle=.0
    recovered.act("use")
    if not until(recovered,"emerge"):return
    before=recovered.player.dna
    recovered.epic.complete(recovered,"hunt")
    check(recovered.player.dna==before,"one-time reward")

func hunt():
    var w=visit()
    var e=w.epic
    if not until(w,"slam"):return
    var start=w.player.health
    var distance=w.player.pos.distance_to(e.threat)
    for i in 90:
        if distance-e.pulse<6.32:break
        w.update(DT)
    w.act("jump")
    if not until(w,"rest"):return
    check(w.player.health>=start,"evade wave with leap")
    w.settle(e.contact(w))
    var old=e.hp
    w.act("bite")
    check(e.hp<old,"attack foot")
    for i in 66:
        w.update(DT)
    e.hp=1.
    w.act("bite")
    check(e.hp==0. and e.victory=="hunt" and e.stage=="fall","hunt completed")
    if not until(w,"sleep"):return
    check(not e.present and e.reward>0,"after hunt")

func leave():
    var w=visit()
    if not until(w,"emerge"):return
    w.settle(w.epic.FORD+Vector2(64,4))
    w.update(DT)
    check(w.epic.stage in ["retreat","sleep"] and not w.epic.active,"can leave")
    if not until(w,"sleep",20.):return
    check(not w.epic.settled and w.epic.cooling<50.,"no victory on retreat")

const Pose=preload("res://simulation/epic_pose.gd")
const Design=preload("res://simulation/designs.gd")
const Crossing=preload("res://world/crossing.gd")

func pause_at(w,phase:String):
    var e=w.epic
    e.active=true
    e.present=true
    e.known=true
    e.body=e.FORD
    e.yaw=PI
    e.stride=.316
    e.weight=.0
    e.begin(phase)
    e.hp=e.max_hp
    e.low=false
    e.cycle=0
    e.injured=.0
    e.counter=.0
    e.anatomy.sync(w,e)
    w.settle(e.BANK)
    w.player.health=w.health_max
    w.player.stamina=100.
    w.b.safe=.0
    w.b.riposte=.0
    w.b.immunity=.0
    w.b.stun=.0
    w.cooldown.dash=.0
    w.cooldown.bite=.0
    w.events.clear()

func cadence(w):
    var e=w.epic
    for fps in [17,30,60]:
        for leap in [true,false]:
            pause_at(w,"bellow")
            e.cycle=0 if leap else 1
            e.choose(w,leap)
            var stage="rear" if leap else "inhale"
            check(e.stage==stage,"chooses "+stage)
            var danger=e.threat
            var start=w.player.health
            var action_time=-1.
            var impact_time=-1.
            for i in fps*6:
                var now=float(i)/fps
                if e.urgent and action_time<.0:
                    check("now" in e.warning.to_lower(),"urgent "+stage)
                    w.player.yaw=PI*.5
                    w.act("jump" if leap else "dash")
                    action_time=now
                w.update(1./fps)
                if e.hit and impact_time<.0:impact_time=now
                if e.stage=="rest":break
            var interval=impact_time-action_time
            print("Cue ",stage," ",fps," Hz, lead ",snappedf(interval,.001)," s")
            check(action_time>.0 and interval>.276 and interval<.51,"actionable "+stage+" "+str(fps))
            check(e.threat==danger and e.stage=="rest","locked forecast "+stage)
            check(w.player.health>=start and e.evaded and e.counter>1.91,"clean dodge "+stage)
            if leap:
                w.settle(e.contact(w))
                w.act("bite")
                check(e.counter<=.0 and e.hp<e.max_hp,"one counter on contact")
            else:
                e.update(w,2.41)
                check(e.counter<=.0 and e.stage=="rest","counter expires while call remains open")
    pause_at(w,"bellow")
    e.cycle=1
    e.choose(w)
    w.player.stamina=0.
    e.begin("sweep")
    e.elapsed=.094
    e.remaining=e.LENGTHS.sweep-e.elapsed
    e.cue(w)
    check("Jump" in e.warning,"no dash without stamina")
    e.update(w,.45)
    check(w.player.health<w.health_max and not e.evaded,"direct stone hit")
    var before=w.player.health
    e.update(w,.17)
    check(w.player.health==before,"single stone contact")
    pause_at(w,"bellow")
    e.hp=e.max_hp*.461
    e.choose(w,true)
    var first=e.remaining
    check(is_equal_approx(first,2.131) and not e.low,"first windup unchanged")
    e.cycle=2
    e.choose(w)
    var slow=e.remaining
    check(e.low and "Fast" in e.warning and slow<first,"anger tell")
    e.cycle=4
    e.hp=e.max_hp*.071
    e.choose(w)
    check(e.remaining<slow and e.remaining>1.2,"progressive but readable")
    pause_at(w,"bellow")
    w.settle(e.body+Vector2(0.,-6.))
    e.cycle=1
    e.choose(w)
    check(e.stage=="rear","uses a slam under the muzzle, never a backward throw")
    var fruit=w.player.fruits
    w.player.fruits=0
    e.opening(w)
    check("Answer [2]" in e.warning and "[R]" not in e.warning,"empty pouch leaves a call")
    w.player.fruits=1
    e.opening_cue(w)
    check("Fruit [R]" in e.warning and "[1]" in e.warning,"rest names both approaches")
    w.player.fruits=fruit
    w.settle(e.body+Vector2(0.,-56.))
    e.opening_cue(w)
    check("closer" in e.warning and "[2]" not in e.warning,"out of earshot")
    pause_at(w,"bellow")
    e.cycle=1
    e.choose(w)
    check(e.dodge_cue(w,true).begins_with("Dash"),"dash available at the bank")
    w.act("dash")
    check(e.dodge_cue(w,true)=="Dashing","a dash does not instantly request a jump")
    w.b.dash=0.
    w.b.immunity=0.
    check(e.dodge_cue(w,true).begins_with("Dash"),"cue stays consistent within one attack")
    pause_at(w,"bellow")
    w.cooldown.dash=1.
    e.cycle=1
    e.choose(w)
    check(e.dodge_cue(w,true).begins_with("Jump"),"a spent dash prompts a jump on the next attack")

func variants(w):
    var e=w.epic
    var original=w.stock.appearance(e.ID)
    var four=original.duplicate(true)
    four.form.feet="springs"
    four.posture="runner"
    four.gait="spring"
    four.joints[0].base=.433
    four.joints[1].reach=.579
    four.joints[1].turn=-.571
    four.joints[1].sole="web"
    four.joints[1].paw=.773
    var two=four.duplicate(true)
    two.gait="slink"
    two.posture="raptor"
    two.joints[1].mode="hand"
    two.joints[1].sole="grip"
    var low=two.duplicate(true)
    low.form.length=.714
    low.form.bulk=.838
    low.joints[1].mode="off"
    low.joints[0].mode="off"
    var fitted=low.duplicate(true)
    var leg=Design.ornament("strider",true,0)
    leg.u=.677
    leg.limb.sole="gecko"
    leg.limb.paw=1.262
    fitted.decorations=[leg]
    var high=original.duplicate(true)
    high.gait="wade"
    high.joints[1].turn=-.585
    high.joints[1].paw=1.511
    high.joints[1].reach=.571
    high.joints[1].base=.717
    var last_forecast=Vector2.ZERO
    var cross=Crossing.new()
    cross.state=w
    cross.sky={"night":.0,"dusk":.0}
    cross.stone=MeshInstance3D.new()
    cross.beast=Pose.Beast.new()
    cross.add_child(cross.stone)
    cross.add_child(cross.beast)
    add_child(cross)
    check(cross.surge.get_parent()==cross,"crossing owns impact waves")
    cross.surge.setup({"advanced":false,"breeze":.0,"direction":Vector3.UP,"lightning":.0})
    for item in [[original,6,"native"],[high,6,"wide"],[four,4,"springs"],[two,2,"biped"],[low,0,"crawler"],[fitted,2,"striders"]]:
        var plan=item[2]
        check(w.stock.assign(w,e.ID,item[0]),"applied "+plan)
        pause_at(w,"track")
        var rig=e.anatomy.rig
        check(rig.g.gait==item[0].gait and e.anatomy.has_feet==(item[1]>0),"updated limbs "+plan)
        cross.beast.install({"rig":Pose.Sculpt.new().rig_only(w.stock.appearance(e.ID),0),"mesh":null,"lod":0})
        for i in 4:
            e.yaw=.178+i*1.392
            e.weight=.947
            e.stride=.332+i*1.512
            cross.shape(e)
            var visible=Pose.supports(cross.beast)
            check(visible.size()==item[1],"support count "+plan)
            var model=e.anatomy.sample(w,e)
            check(not model.body and not model.skeleton.is_valid(),"no GPU allocation")
            var simulated=Pose.supports(model)
            for j in visible.size():
                check(visible[j].pad.is_equal_approx(simulated[j].pad),"same walking pose "+plan)
            model.free()
        if plan=="striders":
            var meadow=ShaderMaterial.new()
            meadow.shader=preload("res://shaders/grasses.gdshader")
            cross.surge.reeds=meadow
            cross.surge.step(4.,null)
            var weighted=.0
            for i in 74:
                e.stride=i*.177
                cross.shape(e)
                cross.surge.step(.033,cross.beast)
                var marks=meadow.get_shader_parameter("heavy_paws")
                weighted=maxf(weighted,marks[0].w+marks[1].w)
            check(weighted>.87,"articulated feet flatten grass")
            check(cross.surge.trail.size()>=2,"articulated feet strike the bank")
        e.yaw=PI
        e.choose(w,true)
        var call=e.threat
        check(call.is_finite() and call.distance_to(last_forecast)>.074,"specific impact "+plan)
        last_forecast=call
        if not item[1]:check("chest" in e.warning,"crawler warning")
        e.update(w,e.remaining)
        cross.shape(e)
        var landed=Pose.center(Pose.landing_sites(cross.beast))
        check(call.distance_to(landed)<.081,"forecast reaches impact "+plan)
        cross.surge.step(4.,null)
        cross.surge.slam(cross.beast)
        check(cross.surge.trail.size()==(2 if item[1] else 1),"physical strikes "+plan)
        e.opening(w)
        cross.shape(e)
        var supports=Pose.supports(cross.beast)
        for row in supports:
            var paw=Wild.pos(row.pad*Vector3(.0,.0,.113))
            w.settle(paw)
            check(e.contact(w).distance_to(paw)<.61,"exact foot reachable "+plan)
            var hp=e.hp
            w.cooldown.bite=.0
            w.act("bite")
            check(e.hp<hp,"bite lands "+plan)
        if not item[1]:
            var ghost=e.body+Vector2(-9.82,-8.26)
            w.settle(ghost)
            var hp=e.hp
            w.act("bite")
            check(e.hp==hp,"removed leg no longer a target")
            w.settle(e.body+Vector2(e.anatomy.clearance(e,Vector2.RIGHT)+.57,.0))
            e.update(w,.033)
            w.cooldown.bite=.0
            w.act("bite")
            check(e.hp<hp,"crawler flank reachable")
            check("Bite flank" in e.warning,"crawler action names reachable area")
        e.begin("sweep")
        e.threat=e.BANK
        cross.shape(e)
        var jaw=cross.beast.transform*(cross.beast.pose[Pose.Beast.JAW]*rig.jaw)
        var tip=cross.beast.transform*cross.beast.browser.lowest_point(cross.beast)
        check(cross.stone.visible and tip.distance_to(cross.stone.position)<tip.distance_to(jaw),"release at mouth "+plan)
        e.elapsed=e.LENGTHS.sweep*Pose.STONE_TIME+.002
        e.remaining=e.LENGTHS.sweep-e.elapsed
        cross.shape(e)
        check(not cross.stone.visible,"projectile retires on impact "+plan)
    cross.free()
    var before=Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
    for i in 12:e.contact(w)
    check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)==before,"no leaked pose probes")
    w.stock.assign(w,e.ID,{})

func combat():
    var w=visit()
    pause_at(w,"bellow")
    variants(w)
    cadence(w)


func _ready():
    combat()
    song()
    hunt()
    leave()
    print("Longwater crossing ",checks," checks, ",failed," failures")
    get_tree().quit(1 if failed>0 else 0)

