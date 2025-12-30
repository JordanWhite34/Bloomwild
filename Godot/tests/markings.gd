extends "res://tests/editor.gd"
const World=preload("res://simulation/simulation.gd")
const Plans=preload("res://simulation/templates.gd")
const Design=preload("res://simulation/designs.gd")
const Ink=Design.Markings
const Cross=preload("res://simulation/inheritance.gd")
const Archive=preload("res://simulation/archive.gd")
const Sculpt=preload("res://actors/sculpt.gd")
const Coat=preload("res://actors/coat_sample.gd")
const Layers=preload("res://simulation/ancestry.gd")
var checks=0
var faults=0

func check(ok:bool,label:String):
    checks+=1
    if not ok:
        if faults<12:push_error("Markings "+label)
        faults+=1

func designs():
    var g=Plans.sculpt("stalker")
    var p=Plans.sculpt("piper")
    var naked=g.duplicate(true)
    Ink.store(naked,Ink.PROFILES.Natural)
    check(not naked.has("markings"),"legacy neutral")
    var sample=naked.duplicate(true)
    sample.markings={"mask":INF,"bib":true,"extra":.4,"edge":.32,"width":19.,"ink":.0,"offset":-.82,"legs":[]}
    check(Design.clean(sample).get("markings")=={"width":1.71,"ink":.0,"offset":-.5},"sanitize")
    sample.markings=[.6,.4]
    check(not Design.clean(sample).has("markings"),"invalid collection")
    var world=World.new()
    world.player.model=p.duplicate(true)
    world.refresh_stats()
    var save=Archive.unpack(Archive.pack(world))
    check(save and save.player.model.get("markings")==p.get("markings"),"saved game")
    check(Plans.shape_only("piper",naked).get("markings")==null,"borrow shape")
    for k in Ink.PROFILES:
        var original=g.duplicate(true)
        Ink.store(original,Ink.PROFILES[k])
        var loaded=Design.clean(JSON.parse_string(JSON.stringify(original)))
        check(Ink.named(loaded)==k,k+" reload")
        var borrowed=Cross.weave(p,original,{"coat":1.})
        check(Ink.named(borrowed)==k,k+" coat")
        var half=Cross.weave(p,original,{"coat":.5})
        check(Ink.pattern(half).is_equal_approx(Ink.pattern(p).lerp(Ink.pattern(original),.5)),k+" blend")
        check(Ink.regions(half).is_equal_approx(Ink.regions(p).lerp(Ink.regions(original),.5)),k+" patches")
        check(Ink.named(Cross.weave(original,p,{"skin":1.}))==k,k+" independent of skin")
        check(Plans.shape_only("piper",original).get("markings")==original.get("markings"),k+" preserve")
    var seen={}
    for id in Plans.profiles()+Wild.book.species+["ridgeback"]:
        var original=Plans.sculpt(id)
        var rebuilt=Design.clean(JSON.parse_string(JSON.stringify(original)))
        var group=original.get("markings",{})
        if group:seen[JSON.stringify(group,"",true)]=id
        check(rebuilt.get("markings",{})==group,id+" round trip")
        check(Layers.layers(original).back().model.get("markings",{})==group,id+" layers")
        var rig=Sculpt.new().rig_only(rebuilt,0)
        var coat=Coat.new()
        coat.setup(rig)
        for kind in Wild.book.patterns:
            coat.pattern=kind
            for k in 12:
                var u=float(k)/11.
                var pos=Vector3(.3,rig.core.y+.35*rig.g.form.bulk,rig.half*(u*2.-1.))
                var col=coat.pigment(Color(.51,.42,.33),pos,1.,Vector4(u,.6,.8,0.))
                check(is_finite(col.r+col.g+col.b) and col.r>=.0 and col.g>=.0 and col.b>=.0,id+" portable "+kind)
    check(seen.size()>=32,"native palettes "+str(seen))
    print("Distinct native distributions ",seen.size())
    var rig=Sculpt.new().rig_only(naked,0)
    var coat=Coat.new()
    coat.setup(rig)
    var color=Color(.4,.31,.25)
    var cases=[
        ["mask",rig.eyes,1.,Vector4(.883,.92,.2,.0)],
        ["bib",rig.head,1.,Vector4(.723,.1,-.995,.0)],
        ["legs",rig.legs[0].heel,2.,Vector4(.881,.6,.8,.0)],
        ["legs",rig.legs[0].heel,9.,Vector4(.881,.6,.8,.07)],
        ["tail",rig.tail[3],1.,Vector4(.02,.6,.8,.0)]]
    for sample_data in cases:
        var colors=[]
        for t in [-1.,.0,1.]:
            var settings={}
            settings[sample_data[0]]=t
            coat.zones=Ink.regions({"markings":settings})
            var result=coat.pigment(color,sample_data[1],sample_data[2],sample_data[3])
            colors.append(result.get_luminance())
        check(colors[0]<colors[1] and colors[1]<colors[2],sample_data[0]+" gradient "+str(colors))

func _ready():
    graphics=DisplayServer.get_name()!="headless"
    if not graphics:designs()
    var world=World.new()
    world.player.model=Plans.sculpt("piper")
    world.player.name="Cala"
    e=Editor.new()
    add_child(e)
    e.lineups.stock=world.stock
    e.lineups.discovered=Wild.book.bestiary.keys()
    e.testable=true
    e.setup(world.player,1)
    e.s.stopped=true
    await get_tree().process_frame
    e.act("page:Paint")
    e.act("paintmode:Markings")
    e.s.show_angle("Side")
    await capture("marks-lake")
    check(e.region_sliders.size()==9 and e.preset_buttons.size()==6,"controls")
    var hero=e.s.actor
    var mesh=hero.body.mesh
    var original=e.w.draft.duplicate(true)
    var money=e.w.price
    var before=e.w.prior.size()
    for style in ["Lynx","Natural","Moor","Harrier"]:
        e.act("markstyle:"+style)
        check(Ink.named(e.w.draft)==style and Ink.named(hero.g)==style,style+" shader")
        check(hero.body.mesh==mesh,style+" same mesh")
        if style=="Moor":await capture("marks-moor")
    check(e.w.prior.size()==before+4 and money==e.w.price,"cost")
    for i in 4:e.act("undo")
    check(e.w.draft==original,"undo")
    e.act("redo")
    check(Ink.named(e.w.draft)=="Lynx","redo")
    e.s.resolve_surface()
    e.bar.scroll_vertical=1000
    for i in 2:await get_tree().process_frame
    var slider=e.region_sliders.tail
    var old_count=e.w.prior.size()
    slider.drag_started.emit()
    for i in 32:
        slider.value=-.9+.06*i
        check(e.w.prior.size()==old_count,"coalesced drag")
    slider.drag_ended.emit(true)
    check(e.w.prior.size()==old_count+1,"one undo")
    check(absf(Ink.regions(e.w.draft).w-.96)<.001,"position")
    check(hero.material.get_shader_parameter("mark_zones").is_equal_approx(Ink.regions(e.w.draft)),"live slider")
    e.act("zoneview:Head")
    await capture("marks-eye")
    check(e.s.focus=="Head","mask closeup")
    e.act("zoneview:Head")
    check(e.s.focus=="Side","return")
    e.act("motif:plain")
    await capture("marks-regions")
    check(e.region_sliders.size()==4 and e.region_sliders.has("bib"),"plain regions")
    e.act("motif:rosettes")
    e.act("markstyle:Fallow")
    e.act("zoneview:Whole")
    await capture("marks-fallow")
    check(e.w.draft.marks==original.marks and e.w.draft.decorations==original.decorations,"layers intact")
    print("Markings ",checks," checks, ",faults," failures")
    get_tree().quit(1 if faults else 0)

