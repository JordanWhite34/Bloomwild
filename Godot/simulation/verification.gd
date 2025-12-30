extends RefCounted
# Optional offline smoke test for a packaged build. Uses a separate QA
# lineage and never opens or writes the player's real saves.
var main
var w
var checks=0
var failures=0

func check(ok:bool,name:String):
    checks+=1
    if not ok:
        failures+=1
        push_error("Verification failed: "+name)

func shot(tag:String):
    await main.get_tree().process_frame
    await main.get_tree().process_frame
    if main.visual:
        await RenderingServer.frame_post_draw
        var image=main.get_viewport().get_texture().get_image()
        var result=image.save_png(Wild.save_dir+"release-"+tag+".png")
        check(result==OK,"screenshot "+tag)
    print("Verified scene ",tag)

func run(game):
    main=game
    if not Wild.test_run or not main.manual_mode:return
    w=main.w
    print("Packaged game verification · ",OS.get_name()," ",Engine.get_version_info().string)
    check(w.ranges.dens.size()==43,"nest database")
    check(Wild.book.bestiary.size()==24,"species library")
    check(w.animals.size()==665 and w.ranges.young_count==69 and w.ranges.flocks.size()==15,"resident families")
    check(w.foods.size()==1715 and w.fossil_count==99,"feeding grounds")
    for key in Wild.book.bestiary:
        check(Wild.plate("face-"+key).get_width()>=200 and Wild.plate("fauna-"+key).get_width()>=256,"field plates "+key)
        for mark in 3:
            var member=w.stock.member(key,mark)
            var path="res://art/population/"+key+"_2"+("_relative"+str(mark) if mark else "")+".res"
            var data=load(path)
            check(data!=null and data.get_meta("blueprint","")==Wild.recipe_key(member),"regional mesh "+key+str(mark))
    for spec in Wild.book.bestiary:
        for key in ["fauna-","face-"]:
            check(ResourceLoader.exists("res://assets/plates/"+key+spec+".webp"),spec)
        for lod in [0,1,2]:check(ResourceLoader.exists("res://art/population/"+spec+"_"+str(lod)+".res"),spec)
    for track in main.Mixer.TRACKS:
        var key="res://sound/score/"+track+".mp3"
        check(ResourceLoader.exists(key) and load(key).get_length()>24.,track)
    var voice=preload("res://sound/call.gd")
    for register in voice.CATALOG:
        var clip="res://sound/effects/v_"+register+".wav"
        check(ResourceLoader.exists(clip),"call recording "+register)
        check(voice.shape(register).level.size()>8 and absf(load(clip).get_length()-voice.shape(register).seconds)<.018,"jaw envelope "+register)
    for kind in Wild.book.features:
        if kind in Wild.Faces.DIETS:continue
        check(FileAccess.file_exists("res://art/fauna/detail_"+kind+".bio"),kind)
    check(ResourceLoader.exists("res://assets/plates/starfall.webp"),"atlas")
    for specimen in main.view.signs.Pollinators.SPECIMENS:
        check(FileAccess.file_exists("res://art/pollinators/"+specimen+".bio"),specimen)
    check(ResourceLoader.exists("res://shaders/pollinator.gdshader"),"pollinator shading")
    check(Wild.book.noses.size()>=10,"nose selection")
    check(main.view.shoals.sites.size()==Wild.Continent.SCHOOL_COUNT,"underwater schools")
    check(ResourceLoader.exists("res://assets/AppIcon.png"),"product icon")
    check(ResourceLoader.exists("res://shaders/canopy.gdshaderinc"),"clouds")
    check(main.view.actors.model("zephyr",1).mesh.get_surface_count()==1,"flight mesh")
    for id in preload("res://simulation/templates.gd").FORMS:
        check(ResourceLoader.exists("res://assets/plates/type-"+id+".webp"),"founder "+id)
    var paws=preload("res://simulation/appendages.gd")
    for shape in paws.DIGITS:
        check(ResourceLoader.exists("res://assets/plates/foot-"+shape+".webp"),"foot gallery "+shape)
        for digit in paws.DIGITS[shape]:
            for part in ["sole_","ungual_"]:
                for suffix in ["","_game","_light"]:
                    var foot=part+shape+str(digit)+suffix
                    check(FileAccess.file_exists("res://art/fauna/"+foot+".bio"),foot)
    check(Wild.Wings.PROFILES.size()==3 and Wild.Wings.TIPS.size()==3,"wing controls")
    check(main.view.actors.hero.r.orbits.size()==2,"eye rig")
    check(main.Research.GUIDE.size()==8 and w.p.studies.is_empty(),"field studies")
    main.offer_founders(1,true)
    for id in main.choosing.Kin:
        check(ResourceLoader.exists("res://assets/plates/founder-"+id+".webp"),"choice "+id)
        main.choosing.choose(id)
        main.tick(.026)
        check(w.player.dna==30 and w.p.mutations==0 and w.player.model.foundation==id,"preview "+id)
    main.choosing.choose("veil")
    main.tick(.086)
    await shot("founders")
    main.choosing.choose("stalker")
    main.founder_action("enter")
    check(not main.choosing and main.first_saved and w.player.dna==30,"choose founder")
    main.tick(.033)
    await shot("wild")
    main.actuate("food")
    for i in 134:w.update(.025)
    main.tick(.046)
    check(w.p.eaten==1,"eat fruit")
    var tracks=main.view.signs.tracks
    check(tracks.multimesh.instance_count>=144 and tracks.SHAPES.size()==8,"track library")
    w.p.friendships.append("puffle")
    w.call_ally("puffle")
    main.actuate("pack")
    check(not w.orders.runner.is_empty(),"sent a forager")
    for i in 310:
        if w.orders.picked:break
        w.update(.025)
    main.tick(.025)
    check(w.orders.picked and main.view.actors.parcel.fruit and main.view.actors.parcel.fruit.visible,"held sunfruit")
    await shot("pack")
    for i in 310:
        if not w.orders.runner:break
        w.update(.025)
    main.tick(.025)
    check(w.p.eaten==2 and w.player.fruits==2,"returned food")
    main.actuate("map")
    await shot("map")
    check(main.page=="map","field map")
    main.go_back()
    main.open_page("journal","Studies")
    await shot("studies")
    check(main.panels.listing=="Studies" and main.page=="journal","research book")
    main.go_back()
    main.actuate("evolve")
    check(is_instance_valid(main.edit),"creature builder")
    if is_instance_valid(main.edit):
        var e=main.edit
        e.s.stopped=true
        var untouched=e.w.draft.duplicate(true)
        e.act("locomotion")
        e.act("gaitlab:run")
        e.act("gaitlab:bones")
        e.gait_studio.scrub(.41,e)
        e.gait_studio.settings_ui.rise[0].value=1.19
        await shot("locomotion")
        check(e.gait_studio.study.total==4 and e.s.actor.r.rhythm.y>1.18,"editable step height")
        e.act("gaitlab:cancel")
        e.act("calls")
        e.act("voice:key_reed")
        e.act("voice:age2")
        await shot("call")
        check(e.s.actor.juvenile>.8 and e.calls_panel.selected==2,"hatchling voice")
        e.act("voice:cancel")
        e.act("origins")
        e.act("lineage:young_1")
        e.act("lineage:bones")
        e.act("lineage:pose_Walk")
        await shot("growth")
        check(e.modal=="lineage" and e.s.actor.juvenile>.1,"growth preview")
        e.act("lineage:leave")
        check(e.w.draft==untouched and not e.w.is_dirty and e.s.actor.juvenile==.0,"studio cancel")
        e.act("browse_forms")
        check(e.lineups.keys().size()==12 and e.modal=="frames","body plan gallery")
        e.act("forms:littoral")
        e.act("forms:apply")
        await shot("creeping")
        check(e.w.draft.caudal=="rudder" and e.s.actor.r.creeping,"creeping profile")
        e.act("undo")
        check(not e.w.is_dirty,"restore anatomy")
        e.act("group:Paws")
        for op in ["sole:web","digits:4","nails:hook"]:e.act(op)
        await shot("paws")
        var leg=e.s.actor.r.legs[0]
        check(leg.sole=="web" and leg.digits==4 and leg.nails=="hook","webbed hind foot")
        e.act("group:Tail")
        e.act("caudal:curl")
        check(e.w.draft.caudal=="curl","tail shaping")
        e.act("group:Head")
        e.act("cranium:insect")
        e.act("group:Face")
        e.act("vision:six")
        e.act("nose:tubes")
        e.w.equip("mouth","shears")
        e.act("page:Details")
        e.place_detail("pincer",{"zone":"body","u":.717,"angle":-1.694,"tilt":.531,"roll":-.31,"size":.843,"twist":.343})
        e.act("limb_page:Joints")
        check(e.s.focus=="Attachment" and e.s.actor.r.carriers[0].size()==2,"articulated arms")
        e.act("limb_page:Tip")
        for choice in ["f_sole:grip","f_digits:5","f_nails:hook"]:e.act(choice)
        check(e.w.selected.limb.digits==5 and e.w.selected.limb.sole=="grip","fitted hand")
        await shot("hands")
        e.act("remove")
        e.s.show_angle("Whole")
        e.place_detail("stalk",{"zone":"head","u":.41,"angle":-.528})
        e.s.show_angle("Head")
        await shot("eyestalks")
        check(e.s.actor.r.placed_eyes and e.s.actor.r.carriers[0][0].has("eye"),"eyestalk articulation")
        e.act("remove")
        e.place_detail("horns",{"zone":"body","u":.714,"angle":-.681})
        await shot("studio")
        e.act("shape_page:Shape")
        e.act("contour:Sweep")
        check(e.s.sculpting and is_equal_approx(e.w.selected.endFore,-.811),"shape horns")
        await shot("contour")
        var specimen=e.w.draft.duplicate(true)
        check(specimen.vision=="six" and specimen.nose=="tubes","face changes")
        check(e.w.price<=w.player.dna,"purchases fit budget")
        main.exit_editor(true,specimen,"Field test")
        check(w.player.model.decorations.size()==1 and w.player.model.form.mouth=="shears","purchase")
    check(main.commit_save(false),"save")
    var reloaded=main.Archive.resume(main.save_slot)
    check(reloaded and reloaded.player.name=="Field test" and reloaded.player.model.vision=="six","read saved model")
    check(reloaded and reloaded.player.model.caudal=="curl","tail persistence")
    check(reloaded and is_equal_approx(reloaded.player.model.decorations[0].endFore,-.811),"save horn shape")
    check(reloaded and paws.sole(reloaded.player.model,0)=="web","save paws")
    main.tick(.027)
    await shot("adapted")
    var hero=main.view.actors.hero
    check(hero.r.orbits.size()==6,"six eyes posed")
    if main.visual:
        for socket in hero.r.orbits:
            var joint=socket.bone+1
            var expected=hero.pose[joint]*socket.pupil
            var actual=RenderingServer.skeleton_bone_get_transform(hero.skeleton,joint)*socket.pupil
            check(actual.distance_to(expected)<.00002,"rendered pupil position")
    await movement()
    print("Package verification complete ",checks-failures,"/",checks,"  failures=",failures)
    main.quit_safely(true)

func movement():
    check(ResourceLoader.exists("res://assets/materials/coat_relief.png"),"fur, feather, scale and hide detail")
    check(w.ranges.passage.TRAILS.size()==6,"family crossing routes")
    for id in w.ranges.passage.TRAILS:
        var route=w.ranges.passage.TRAILS[id]
        check(w.ranges.dens.has(id) and w.ranges.dens.has(route[0]) and Wild.book.bestiary.has(route[1]),"passage "+id)
    check(main.view.shoals.fisher==main.view.actors.hero and w.special.scoop.is_valid(),"live fishing rig")
    w.p.stage=2
    w.p.level=3
    w.refresh_stats()
    w.refresh_goals()
    check(w.special.active=="pounce" and "brace" in w.special.choices,"body moves from existing model")
    w.gain(53)
    main.enter_editor()
    if not is_instance_valid(main.edit):
        check(false,"return to builder")
        return
    var e=main.edit
    e.s.stopped=true
    e.act("open_moves")
    e.act("move:tab:spit")
    check(e.modal=="moves" and e.moves.browse=="spit","choose a new move")
    await shot("moves")
    var cash=w.player.dna
    e.act("move:fit:part_bladder")
    check(e.w.draft.get("technique")=="spit" and e.w.price==16,"choose venom sac")
    main.exit_editor(true,e.w.draft.duplicate(true),w.player.name)
    check(w.special.active=="spit" and w.player.dna==cash-16,"venom sac charged once")
    main.actuate("cycle")
    check(w.special.active=="pounce","cycle fitted moves")
    main.tick(.021)
    check(main.commit_save(false),"save moves")
    var copy=main.Archive.resume(main.save_slot)
    check(copy and copy.special.active=="pounce" and "spit" in copy.special.choices,"persist moves")
    # A fresh bill can feed from the first pond, including through a real
    # render of the landing and rising fish. The school rests across saves.
    w.player.model=preload("res://simulation/founders.gd").design("piper")
    w.refresh_stats()
    w.settle(Vector2(-4.702946,-7.987073))
    var pool=main.view.shoals.sites[0]
    w.player.yaw=Wild.aim(pool.home-w.player.pos)
    w.player.food=33.
    main.view.move(.021,true)
    main.actuate("technique")
    check(w.p.catches==1 and w.player.food>=55. and w.cooldown.technique==6.,"fishing on shore")
    for i in 8:main.tick(.043)
    check(main.view.shoals.spray.hooked.visible,"Opalfin in jaws")
    await shot("scoop")
    var restored=main.Archive.unpack(main.Archive.pack(w))
    check(restored and restored.p.catches==1 and restored.p.shoal_rest.has("0") and restored.cooldown.technique>5.,"persist fishing")

