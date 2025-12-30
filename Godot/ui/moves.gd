extends RefCounted

const Kit=preload("res://ui/kit.gd")
const Moves=preload("res://simulation/moves.gd")
var browse=""
const NATURE={"spit":"Ranged attack","scoop":"Fishing","rise":"Flight","pounce":"Hunting","brace":"Defense","dance":"Courtship"}
const NOTES={
    "spit":"Turn to face your prey, then spit. Aim for a still target or wait for the end of a charge. Trees, boulders and high ground can stop the stream.",
    "scoop":"Look for ripples near shore. Scoop an Opalfin for food and DNA. Fish scatter after each catch and regroup after 42 seconds.",
    "rise":"Launch from land or water, or gain height in midair. Hold {jump} on the way down to ride the air. Each beat uses 22 stamina.",
    "pounce":"Leap up to 7 m at nearby prey. A hit staggers smaller animals. Start from solid ground with 18 stamina.",
    "brace":"Face a charge and brace for 1.6 seconds. Block the hit, then bite within 4 seconds for double damage. Jump to avoid ground waves.",
    "dance":"Entice a calm adult within 14 m. Sing within 14 seconds for one extra try. Lyre antlers let you sing to hunters without fruit."
}
static func header(e):
    var choices=Moves.supported(e.w.draft)
    var which=Moves.preferred(e.w.draft,choices)
    var x=e.aside+309.
    var space=minf(193.,e.size.x-335.-x)
    var label=Moves.INDEX[which][0] if which else "Body moves"
    var b=e.btn(e.history,"open_moves",label if space>112 else "",x-e.aside+14.,17.,maxf(43.,space),42.,"plain",Moves.INDEX[which][1] if which else "claw",false,15,Kit.BOLD)
    if which:b.add_theme_color_override("font_color",Moves.INDEX[which][4])
    b.set_meta("label",b.text)
    shortcut(e,e.pad_mode)

static func shortcut(e,pad:bool):
    var b=e.history.get_node_or_null("open_moves")
    if not b:return
    var key="Down" if pad else "X"
    var label=str(b.get_meta("label",""))
    var hint=label+"   ·   "+key
    if label and Kit.BOLD.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+38.<=b.size.x:
        b.text=hint
    else:b.text=label
    Kit.center_pair(b)
    b.tooltip_text="Body moves   ·   "+key+"\nSee which parts let you hunt, fish, fly or perform a display."

func open(e):
    var available=Moves.supported(e.w.draft)
    browse=Moves.preferred(e.w.draft,available)
    if not browse:browse="spit"
    show(e)

func switch(e,option:String):
    var key=option.get_slice(":",0)
    var value=option.get_slice(":",1)
    match key:
        "tab":
            if value in Moves.INDEX:browse=value
            show(e)
        "pick":
            if not browse in Moves.supported(e.w.draft):return
            e.w.start()
            e.w.draft.technique=browse
            e.w.commit()
            e.dismiss()
            e.display_stats()
            e.toast(hint(e))
        "fit":
            if not value in Moves.ORGANS[browse]:return
            var p=Wild.book.parts[value]
            var mounted=value.begins_with("part_")
            if mounted and e.w.ornaments.size()>=e.Design.MAX_DETAILS:
                e.dismiss()
                e.toast("Remove a part to attach another.")
                return
            var original=e.w.draft.get("technique","")
            e.dismiss()
            # Place and assign in one history entry. A single Undo restores
            # both the original animal and the previous preferred move.
            e.w.start()
            e.w.draft.technique=browse
            if mounted:
                if e.page!="Details":e.set_page("Parts")
                e.place_detail(value.trim_prefix("part_"))
            else:
                e.slot=p.slot
                e.set_page("Traits")
                e.act("part:"+value)
            if original!=browse:e.toast(hint(e))

func hint(e)->String:
    var key="Y" if e.pad_mode else "X"
    return Moves.INDEX[browse][0]+("   ·   Press "+key+" in the wild" if e.w.rank>=Moves.LEVEL else "   ·   Available at level 2")

func show(e):
    var h=minf(675.,e.size.y-64.)
    var width=minf(1016.,e.size.x-57.)
    var window=e.modal_frame(width,h)
    e.modal="moves"
    var active=Moves.supported(e.w.draft)
    var equipped=Moves.preferred(e.w.draft,active)
    var index=Moves.INDEX[browse]
    var hue=index[4]
    Kit.text(window,"Body moves",32,17,427,51,29,Kit.IVORY,Kit.TITLE)
    var use="Y" if e.pad_mode else "X"
    var cycle="D-pad Right" if e.pad_mode else "Z"
    var lead="Press "+use+" to use your move and "+cycle+" to switch moves."
    var proven=e.practiced.size()
    if e.w.rank<Moves.LEVEL:lead="Fit a part now. At level 2, press "+use+" to use its move and "+cycle+" to switch moves."
    elif proven>=3:lead+=" All moves recover %d%% faster."%(10*mini(2,int(proven/3)))
    else:lead+=" Prove three moves to shorten recovery."
    Kit.text(window,lead,33,65,width-205.,35,15,Kit.MUTED)
    Kit.text(window,"%d / 6  proven"%proven,width-173.,65,133.,35,16,Kit.GREEN if proven else Kit.MUTED,Kit.BOLD,2)
    e.btn(window,"cancel_modal","",width-77,24,41,41,"circle","close")
    Kit.line(window,32,110,width-64)
    var rail=277.
    var gap=clampf((h-143.)/6.,58.,94.)
    var i=0
    for id in Moves.INDEX:
        var chosen=id==browse
        var installed=id in active
        var row=e.btn(window,"move:tab:"+id,"",28,129+gap*i,rail,gap-8,"tile","",chosen)
        var m=Moves.INDEX[id]
        var y=(gap-8)*.5
        Kit.panel(row,13.,y-22.,44.,44.,m[4].darkened(.77),m[4].darkened(.34) if chosen else Kit.CLEAR,23)
        Kit.icon(row,m[1],24.,y-11.,22.,m[4])
        Kit.text(row,m[0],70,y-25.,147,28,19,Kit.IVORY,Kit.BOLD)
        var state="Selected" if equipped==id else "Fitted" if installed else NATURE[id]
        if id in e.practiced:state+="  ·  Proven"
        Kit.text(row,state,70,y+1.,176,24,14,Kit.GREEN if installed or id in e.practiced else Kit.MUTED,Kit.BOLD)
        if equipped==id:Kit.icon(row,"check",rail-46.,y-11.,22.,Kit.GREEN)
        elif chosen:Kit.icon(row,"right",rail-45.,y-10.,20.,Kit.GOLD)
        i+=1
    var x=340.
    var room=width-375.
    Kit.text(window,index[0],x,128,room-140,42,28,hue,Kit.BOLD)
    var recovery=Moves.cooldown_for({"practiced":e.practiced},browse)
    Kit.icon(window,"timer",x+room-156.,141,19,Kit.MUTED)
    Kit.text(window,"%.1f s recovery"%recovery,x+room-134.,133,134,35,15,Kit.GREEN if proven>=3 else Kit.MUTED,Kit.BOLD,2)
    var note=NOTES[browse].format({"jump":"A" if e.pad_mode else "Space"})
    var copy_text=Kit.text(window,note,x,181,room,76,16,Kit.LIGHT,Kit.FONT,0,true)
    copy_text.vertical_alignment=VERTICAL_ALIGNMENT_TOP
    Kit.spaced(Kit.text(window,"FIT ONE OF THESE PARTS",x,263,room,26,16,Kit.GOLD,Kit.SMALL),1)
    var opts=Moves.ORGANS[browse]
    var columns=2
    var height=clampf((h-397.)/maxi(3,ceili(opts.size()*.5)),52.,77.)
    var cell=floorf((room-8.)*.5)
    var worn=Moves.Parts.loadout(e.w.draft,Wild.book.slots)
    var body=Kit.scrollbar(window,x,298,room+11.,h-390.)
    var field=Kit.group(body)
    field.custom_minimum_size=Vector2(room,ceili(opts.size()*.5)*height)
    for j in opts.size():
        var k=opts[j]
        var named=Wild.book.parts[k]
        var on=k in worn
        var owned=k in e.w.owned
        var locked=not owned and named.level>e.w.rank
        var mounted=k.begins_with("part_")
        var state="Fitted" if on else "Owned" if owned else "Level %d"%named.level if locked else "%d DNA"%int(named.price)
        var text_color=Kit.GREEN if owned else Kit.MUTED if locked else Kit.GOLD
        var help=named.info+"\n"+("Already fitted" if on else "Preview in the builder")
        var card=e.btn(field,"move:"+("pick" if on else "fit:"+k),"",(j%columns)*(cell+8),floorf(j*.5)*height,cell,height-7,"tile","",on,17,Kit.BOLD,help)
        var center=(height-7.)*.5
        var plate=Wild.plate("detail-"+k.trim_prefix("part_")) if mounted else Wild.plate("part-"+k)
        Kit.image(card,plate,4,3,64,height-14)
        Kit.text(card,named.title,77.,center-23.,cell-112.,26,15,Kit.IVORY,Kit.BOLD)
        var part_type="Part" if mounted else Wild.book.slotNames[named.slot]
        Kit.text(card,part_type+"   ·   "+state,77.,center+1.,cell-107.,21,13,text_color,Kit.BOLD)
        Kit.icon(card,"check" if on else "lock" if locked else "plus",cell-32.,center-8.,17,Kit.GREEN if on else Kit.MUTED)
    Kit.line(window,x,h-85.,room)
    e.btn(window,"move:pick" if browse in active else "cancel_modal","Use "+index[0] if browse in active else "Keep editing",width-211,h-65,176,43,"primary" if browse in active else "plain","check" if browse in active else "")
    var foot="Select a part to preview it. Apply to buy it." if not browse in active else "No extra DNA to change your move."
    Kit.text(window,foot,x,h-65.,room-191.,43,14,Kit.MUTED,Kit.BOLD,0,true)

