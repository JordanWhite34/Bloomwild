extends "res://tests/pilot.gd"

func live(key:String)->bool:
    for hit in panels.hits:
        if hit[0]==key and Rect2(Vector2.ZERO,panels.dims).encloses(hit[1]):
            return panels.key_at(hit[1].get_center()*panels.unit)==key
    return false

func photo(tag:String):
    await get_tree().process_frame
    await snap("shelter-"+tag)

func button(id:String):
    check(id+" active",live(id))
    hit_key(panels,id)
    await get_tree().process_frame

func flight():
    await entered_world
    manual_mode=true
    var nest=w.ranges.dens.den0
    var price=w.Shelters.COST
    w.p.level=2
    w.p.stage=1
    w.player.dna=price*3
    w.player.fruits=2
    w.refresh_stats()
    w.refresh_goals()
    w.settle(nest.pos)
    w.interact(nest)
    tick(.01)
    await photo("visit")
    check("visit",page=="den" and not live("shelter"))
    await button("feed")
    var bank=w.player.dna
    await photo("ready")
    await button("shelter")
    check("review price",page=="confirm" and w.player.dna==bank)
    key(KEY_ESCAPE)
    await photo("left")
    check("cancel returns to this nest",page=="den" and panels.selected_den==nest.id and w.p.shelters.is_empty())
    await button("shelter")
    await photo("cost")
    await button("confirm")
    await photo("built")
    check("built one shelter",w.p.shelters==["den0"] and w.player.dna==bank-price and not live("shelter"))
    await button("shelter_map")
    check("first map frame is finite",panels.meters>0. and is_finite(panels.meters) and is_finite(panels.zoom) and panels.chart_focus.is_finite())
    await photo("way-home")
    check("index opened",page=="map" and panels.shelter_index)
    check("can leave from a linked den",w.visit_offer("nest").ready)
    await button("visit:nest")
    check("return home",page=="" and w.player.pos.distance_to(w.nest.pos)<1.)
    var time=w.p.travelTime
    check("time passed",time>0.)
    key(KEY_M)
    await photo("map")
    await button("show_shelters:1")
    await photo("link")
    check("both stops",live("shelter_at:nest") and live("shelter_at:den0"))
    await button("shelter_at:nest")
    check("can't travel here again",not live("visit:nest"))
    await button("shelter_at:den0")
    await photo("return")
    await button("visit:den0")
    check("pack back at den",page=="" and w.player.pos.distance_to(nest.pos)<3.1)
    check("no repeated charges",w.player.dna==bank-price and w.p.travelTime>time)
    var record=Archive.resume(1)
    check("saved transfer",record and record.p.shelters==["den0"] and record.player.dna==bank-price)
    var before=Wild.settings.ui_scale
    for j in w.ranges.dens:
        if j in w.p.shelters:continue
        w.p.shelters.append(j)
        w.p.visits.append(j)
    w.player.dna=bank-price
    for scale2 in [1.25,1.,.8]:
        Wild.settings.ui_scale=scale2
        open_page("map")
        panels.activate("show_shelters:1")
        await photo("network-"+str(scale2))
        check("paged",panels.row_max>10 and live("down") and live("show_shelters:0"))
        for row in panels.hits:
            var id=row[0] as String
            if id.begins_with("shelter_at:") or id.begins_with("visit:") or id in ["travel","mark","locate"]:check("usable "+id,live(id))
        await button("down")
        check("page down",panels.top==1)
        await button("up")
        check("page up",panels.top==0)
        await button("show_shelters:0")
        check("map filters",not panels.shelter_index and live("layer:nests"))
        recover_view()
    Wild.settings.ui_scale=before
    w.p.shelters=["den0"]
    w.p.visits=["den0"]
    await shutdown_test()

