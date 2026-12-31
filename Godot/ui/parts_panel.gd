extends RefCounted

const Kit=preload("res://ui/kit.gd")
const Tile=preload("res://ui/component_tile.gd")
const Store=preload("res://simulation/parts.gd")
const D=preload("res://simulation/designs.gd")
const Moves=preload("res://simulation/moves.gd")
const PAD=24
const SORT=["Jaws","Sense","Limbs","Armor","Display","All"]
const SORT_NAMES={"Jaws":"Mouths","Sense":"Senses","Display":"Detail"}
const Body=preload("res://ui/body_parts.gd")

static func show(e):
    var w=e.w
    var item=w.selected
    var body=e.body
    var width=e.form_width
    if e.part_page=="Edit" and item:
        var showing=e.handles and not (e.limb_page=="Tip" and item.get("type") in Store.MOVING_LIMBS)
        e.btn(body,"handles","Handles",e.aside-156,e.position_y-6,123,35,"quiet","eye" if showing else "hidden",showing,14)
    var native=e.part_page=="Edit" and item.is_empty() and e.organ!=""
    var heading=Body.ORGANS[e.organ][0] if native else Store.OPTIONS[item.type][0] if e.part_page=="Edit" and item else "Body parts"
    e.heading(heading,"" if native or e.part_page=="Edit" and item else str(w.ornaments.size())+" / "+str(D.MAX_DETAILS)+" fitted")
    var toggles=["Shop","Edit","Attached","Saved"]
    e.choices("part_page",toggles,e.part_page,{"Edit":"Adjust","Saved":"Library"},4,36)
    if e.part_page not in ["Shop","Saved"]:e.pin_navigation()
    if e.part_page=="Saved":
        e.choices("craft_source",["Saved","Wildlife"],e.crafted.source,{"Saved":"My parts","Wildlife":"From wildlife"},2,36)
        e.pin_navigation()
        e.crafted.show(e)
    elif e.part_page=="Shop":
        # Keep all six filters visible without a second row competing with
        # the local navigation. Allocate spare width after measuring labels.
        var free=width
        for key in SORT:free-=Kit.BOLD.get_string_size(SORT_NAMES.get(key,key),HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
        var left=float(PAD)
        for key in SORT:
            var span=floorf(Kit.BOLD.get_string_size(SORT_NAMES.get(key,key),HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+free/SORT.size())
            var active=key==e.category
            var filter_button=e.btn(body,"category:"+key,SORT_NAMES.get(key,key),left,e.position_y,span,35,"tab","",active,14)
            if active:filter_button.add_theme_color_override("font_color",Kit.GOLD)
            left+=span
        e.position_y+=45
        e.btn(body,"pair_new","Mirror "+("on" if e.mirror else "off"),PAD,e.position_y,134,33,"plain","mirror",e.mirror,13)
        var matches=0
        for id in Store.OPTIONS:
            if e.category=="All" or Store.OPTIONS[id][1]==e.category and not id in Wild.Faces.DIETS:matches+=1
        e.btn(body,"swap_parts","Replace "+("on" if e.swap_parts else "off"),PAD+141,e.position_y,134,33,"plain","switch",e.swap_parts,13,Kit.BOLD,"New eyes and ears take the place of the old ones. Turn off to add extra pairs.")
        var caption="%d parts"%matches if matches!=1 else "1 part"
        if width>360:Kit.text(body,caption,PAD+283,e.position_y,width-283,33,14,Kit.MUTED,Kit.FONT,2)
        e.position_y+=49
        e.pin_navigation()
        if e.category!="All":
            Body.tiles(e,Body.groups(e.category))
            e.heading("Add more")
        var cw=floor((width+7.)/3.)
        var h=107.
        var i=0
        var items=Store.types(w.draft)
        for id in Store.OPTIONS:
            var spec=Store.OPTIONS[id]
            if e.category!="All" and (spec[1]!=e.category or id in Wild.Faces.DIETS):continue
            var real=Store.shop_name(id)
            var owned=real in w.owned
            var chosen=id in items
            var cost=w.cost_of(real)
            var learned=real in w.taught and not owned
            var text="Owned" if owned else "Added" if chosen else "Lv. "+str(spec[3]) if spec[3]>w.rank else str(cost)
            var has_level=spec[3]<=w.rank
            var available=has_level and w.dna>=cost+w.price
            var tint=Kit.GREEN if owned else Kit.GOLD if chosen or available else Kit.MUTED if not has_level else Kit.RED
            var tile=Tile.new()
            tile.component=id
            tile.tooltip_text=spec[0]+"   ·   "+("Owned" if owned else str(cost)+" DNA"+("   ·   Half price, learned in the wild" if learned else ""))+"\n"+spec[5]+Moves.ability_note(real)+"\nClick to fit or drag onto the animal."
            tile.set_meta("tex",e.detail_texture(id))
            tile.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
            tile.grabbed.connect(e.grab_tile)
            tile.pressed.connect(tile.equip.bind(e))
            Kit.tag(tile,"detail:"+id)
            Kit.themed(tile,"tile",chosen)
            body.add_child(tile)
            Kit.rect(tile,PAD+(i%3)*cw,e.position_y+floor(i/3.)*(h+7),cw-7,h)
            Kit.image(tile,tile.get_meta("tex"),5,5,cw-17,h-54,Color.WHITE if has_level or owned else Color("ffffffac"))
            Kit.text(tile,spec[0],0,h-50,cw-7,23,13 if spec[0].length()<12 else 12,Kit.GOLD if chosen else Kit.LIGHT,Kit.BOLD,1)
            var tw=Kit.BOLD.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
            var offset=round((cw-7.-tw-21.)/2.)
            Kit.icon(tile,"check" if owned or chosen else "dna" if has_level else "lock",offset,h-23,15,tint)
            Kit.text(tile,text,offset+20,h-27,tw+4,22,12,tint,Kit.BOLD)
            var move=Moves.source(real)
            if move:
                Kit.icon(tile,Moves.INDEX[move][1],7,7,15,Moves.INDEX[move][4])
            if chosen:Kit.icon(tile,"check",cw-30,6,16,Kit.GOLD)
            elif learned:Kit.icon(tile,"paw",cw-30,6,15,Kit.GREEN)
            i+=1
        e.position_y+=ceil(i/3.)*(h+7)+9
        if e.category=="All":Body.tiles(e,Body.groups("All"))
        e.note("Buy each type once. Mirror it, duplicate it or reuse it in later designs for free. A paw marks parts you learned by befriending or beating an animal that wears them. They cost half as much. DNA is spent when you apply changes.",112)
    elif e.part_page=="Attached":
        Body.listing(e)
        if w.ornaments.is_empty():
            e.note("Choose a part from the shop to start building.")
            e.btn(body,"part_page:Shop","Browse body parts",PAD,e.position_y,width,43,"primary","grid")
            e.position_y+=54
            return
        var zones=Store.anatomy_zones(w.draft)
        for j in w.ornaments.size():
            var d=w.ornaments[j]
            var row=e.btn(body,"picked:"+str(j),"",PAD,e.position_y,width,79,"tile","",j==w.picked)
            Kit.image(row,e.detail_texture(d.type),8,7,65,62)
            Kit.text(row,Wild.book.ornamentNames[d.type],82,10,width-151,28,15,Kit.LIGHT,Kit.BOLD)
            Kit.text(row,D.Grafts.name(d,w.draft,zones)+("   ·   Pair" if d.mirrored else "   ·   Single"),82,40,width-151,24,13,Kit.MUTED)
            e.btn(row,"detach:"+str(j),"",width-52,18,41,42,"quiet","delete",false,15,Kit.FONT,"Remove part")
            e.position_y+=88
    else:
        if item.is_empty():
            if native:
                Body.panel(e)
                return
            e.note("Click a part of the animal to change it, or drag a new one from the shop.",68)
            e.btn(body,"part_page:Shop","Choose a part",PAD,e.position_y,width,41,"primary","plus")
            e.position_y+=52
            return
        editor(e,item)

static func editor(e,item):
    var w=e.w
    var body=e.body
    var width=e.form_width
    var spec=Store.OPTIONS[item.type]
    var owned=Store.shop_name(item.type) in w.owned
    var price="Owned" if owned else str(spec[2])+" DNA"
    var limb=item.type in Store.MOVING_LIMBS
    var shape=item.type in D.Shape.SPANS
    var compact=(limb and e.limb_page!="Transform") or (shape and e.shape_page=="Shape")
    var h=68.
    if not compact:
        var rows=Kit.FONT.get_multiline_string_size(spec[5],HORIZONTAL_ALIGNMENT_LEFT,width-28.,14)
        h=84.+ceilf(rows.y*1.12)
    var plate=Kit.panel(body,PAD,e.position_y,width,h,Color("1c2a2e"),Kit.SEAM,6)
    Kit.image(plate,e.detail_texture(item.type),10,10,72,55)
    var fs=16
    var loc=D.Grafts.name(item,w.draft,Store.anatomy_zones(w.draft))
    while fs>13 and Kit.BOLD.get_string_size(loc,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>width-187.:fs-=1
    Kit.text(plate,loc,91,8,width-187,32,fs,Kit.IVORY,Kit.BOLD)
    Kit.text(plate,price,width-94,9,80,28,14,Kit.GREEN if owned else Kit.GOLD,Kit.BOLD,2)
    var x=91
    for key in spec[4]:
        Kit.icon(plate,Wild.book.symbols[key],x,43,16,Kit.GOLD)
        Kit.text(plate,"+%d"%int(spec[4][key])+("%" if key=="guard" else ""),x+21,39,48,23,13,Kit.IVORY,Kit.BOLD)
        x+=65
    if spec[4].is_empty():Kit.text(plate,"Appearance",x,39,151,23,13,Kit.MUTED)
    if not compact:Kit.text(plate,spec[5],15,68,width-28,h-75,14,Kit.MUTED,Kit.FONT,0,true)
    e.position_y+=h+9
    e.btn(body,"prev","",PAD,e.position_y,31,36,"quiet","left")
    e.btn(body,"next","",PAD+34,e.position_y,31,36,"quiet","right")
    Kit.text(body,"Part %d of %d"%[w.picked+1,w.ornaments.size()],PAD+72,e.position_y,width-206,35,14,Kit.IVORY,Kit.BOLD)
    e.btn(body,"focus_part","",PAD+width-128,e.position_y,39,35,"plain","focus",e.s.focus=="Attachment",15,Kit.BOLD,"Focus on part  ·  F")
    e.btn(body,"copy","",PAD+width-84,e.position_y,39,35,"plain","copy",false,15,Kit.BOLD,"Duplicate  ·  ⌘D")
    e.btn(body,"remove","",PAD+width-40,e.position_y,40,35,"plain","delete",false,15,Kit.BOLD,"Remove")
    e.position_y+=45
    e.crafted.edit_row(e,item)
    if shape:
        e.choices("shape_page",["Transform","Shape"],e.shape_page,{},2,36)
        if compact:
            contour(e)
            return
    if limb:
        var end="Hand" if item.type=="pincer" else "Foot"
        e.choices("limb_page",["Transform","Joints","Tip"],e.limb_page,{"Tip":end},3,36)
        if compact:
            joint_panel(e,item,end)
            return
    e.btn(body,"mirror","Mirror "+("on" if item.mirrored else "off"),PAD,e.position_y,124,36,"plain","mirror",item.mirrored,13)
    e.btn(body,"flip","",PAD+131,e.position_y,39,36,"plain","switch",item.flip,14,Kit.FONT,"Flip the part")
    var tones=D.EYE_TONES if item.type in D.EYE_PARTS else D.TONES
    var step=minf(37.,floorf((width-216.)/tones.size()))
    for j in tones.size():
        var tone=tones[j]
        var left=PAD+width-40-(tones.size()-j)*step
        var active=tone==D.tone_of(item) and item.tint==""
        var z=e.btn(body,"tone:"+tone,"",left,e.position_y,step-3,36,"plain","",active,14,Kit.FONT,"Use "+tone)
        var color=w.draft.iris if tone=="iris" else w.draft.form[tone]
        Kit.panel(z,5,6,step-13,24,Color(color),Kit.CLEAR,3)
    var picker=ColorPickerButton.new()
    picker.edit_alpha=false
    picker.color=Color(D.part_color(w.draft,item))
    picker.tooltip_text="Custom pigment for this part"
    body.add_child(picker)
    Kit.rect(picker,PAD+width-38,e.position_y,38,36)
    Kit.tag(picker,"color:detail")
    picker.pressed.connect(func():e.active_picker=picker)
    picker.color_changed.connect(func(c):w.start();item.tint="#"+c.to_html(false);e.s.rebuild(w.draft,true))
    picker.popup_closed.connect(func():e.active_picker=null;e.changed())
    e.position_y+=45
    if item.type=="strider":
        e.btn(body,"plant","Plant feet" if item.plant else "Free joints",PAD,e.position_y,width,34,"plain","feet",item.plant,14,Kit.BOLD,"Toggle ground contact and inverse kinematics")
        e.position_y+=45
    if item.type=="membrane":
        e.flight_readout()
        var options=Wild.Wings.Patagium.GRAFTS
        e.choices("membraneType",options.keys(),item.membraneType,options,4,35)
        e.range_row("d_size")
        e.range_row("d_stretch","Wingspan")
        e.range_row("d_depth","Wing width")
        e.range_row("d_width","Spar thickness")
        e.range_row("d_bend","Wrist bend")
        if Wild.Wings.Patagium.equipped(item):
            for k in Wild.Wings.Patagium.CONTROLS:e.range_row("d_"+k)
            e.range_row("d_phase","Beat timing")
        for key in ["tilt","roll","twist","offset"]:e.range_row("d_"+key)
    else:
        for key in ["size","width","stretch","depth","tilt","roll","twist","offset"]:e.range_row("d_"+key)
    if item.type in Store.MOVING_LIMBS:
        e.position_y+=12
        e.heading("Articulation")
        e.range_row("d_bend")
        if item.type=="strider" and item.plant:
            e.range_row("d_splay")
            e.range_row("d_stride")
        e.range_row("d_phase")
    elif item.type in preload("res://actors/water_organs.gd").NAMES:
        e.position_y+=12
        e.heading("Motion")
        e.range_row("d_stride","Stroke" if item.type in ["web","flippers"] else "Amplitude")
        e.range_row("d_bend","Flex")
        e.range_row("d_phase","Timing")
        e.btn(body,"action:Swim","Preview swimming",PAD,e.position_y,width,38,"plain","waves",e.s.action=="Swim",15,Kit.BOLD)
        e.position_y+=42
    e.position_y+=14
    e.heading("Attachment")
    if item.get("site"):
        e.note("Attached to "+loc+". Drag it to adjust the mount, or choose a body region to detach it.",68)
    else:
        e.range_row("d_u")
        e.range_row("d_angle")
    e.position_y+=11
    var zones=Store.anatomy_zones(w.draft)
    e.choices("zone",zones.keys(),"" if item.get("site") else item.zone,zones,3,33)
    e.btn(body,"part_reset","Reset part",PAD,e.position_y,width,37,"plain","reset")
    e.position_y+=48

static func contour(e):
    var middle=e.s.shape_point==1
    e.choices("section",["1","2"],str(e.s.shape_point),{"1":"1   Middle","2":"2   Tip"},2,33)
    var keys=["hinge","curveSide","curveFore","barrel"] if middle else ["stretch","endSide","endFore","flare"]
    for k in keys:e.range_row("d_"+k)
    e.position_y+=6.
    e.range_row("d_coil")
    e.position_y+=8.
    e.choices("contour",D.Shape.PRESETS.keys(),"",{},4,33)
    e.btn(e.body,"reset_contour","Reset shape",PAD,e.position_y,e.form_width,33,"plain","reset",false,14)
    e.position_y+=48
    e.heading("Dimensions")
    e.range_row("d_width")
    e.range_row("d_depth")
    e.position_y+=8
    e.note("Orbit to bend in another direction. Parts you add to this one follow its shape.",58)

static func joint_panel(e,item,end:String):
    var j=Store.Joints
    var hand=item.type=="pincer"
    var fit=item.limb
    if e.limb_page=="Tip":
        var count=fit.digits if fit.digits else j.NATURAL.get(fit.sole,0)
        e.sole_choices(fit,fit.sole,count,hand,true)
        e.range_row("f_paw",end+" size")
        e.range_row("f_turn",end+" angle")
        e.note("Changing this attachment’s shape keeps its ability and DNA cost.",61)
        return
    var names=j.ARM_JOINTS if hand else j.ARTICULATIONS
    var labels={}
    for i in range(1,4):labels[str(i)]=str(i)+"  "+names[i]
    e.choices("fit_joint",["1","2","3"],str(e.fitted_joint),labels,3,36)
    var row=e.fitted_joint
    var titles={"lift":"Elbow height" if hand else "Knee height","bend":"Elbow bend" if hand else "Knee bend",
        "bow":"Elbow spread" if hand else "Knee spread","jointScale":"Elbow size" if hand else "Knee size",
        "heel":"Wrist bend" if hand else "Hock bend","ankle":"Wrist height" if hand else "Hock height",
        "heelSpan":"Wrist spread" if hand else "Hock spread","tendon":"Forearm size" if hand else "Calf size",
        "palm":"Arm length" if hand else "Leg length","base":end+" spread","reach":end+" reach",
        "paw":end+" size","turn":end+" angle"}
    for key in j.KEYS[row]:
        if key=="palm" and not hand and item.plant:continue
        e.range_row("f_"+key,titles[key])
    e.position_y+=9
    var width=e.form_width
    if not hand:
        var half=floor((width-6.)*.5)
        e.btn(e.body,"plant","Plant feet" if item.plant else "Free joints",PAD,e.position_y,half,35,"plain",
            "feet",item.plant,14,Kit.BOLD,"Keep the foot on the ground")
        e.btn(e.body,"reset_fit","Reset "+names[row].to_lower(),PAD+half+6,e.position_y,half,35,"quiet","reset",false,14)
    else:
        e.btn(e.body,"reset_fit","Reset "+names[row].to_lower(),PAD,e.position_y,width,35,"quiet","reset",false,14)
    e.position_y+=46
    if not hand and item.plant and row==3:e.note("A planted foot slides along the ground. Turn off Plant feet to lift it.",58)
    else:e.note("Drag the numbered joints on the animal. Orbit for another angle, or try Walk to see the pose in motion.",79)
