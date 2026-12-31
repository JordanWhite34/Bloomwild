extends Control
const Store=preload("res://simulation/parts.gd")
const Anatomy=preload("res://ui/anatomy_menu.gd")
const PartsPanel=preload("res://ui/parts_panel.gd")
const Kit=preload("res://ui/kit.gd")
const Stock=preload("res://simulation/stock.gd")
const Desk=preload("res://ui/studio.gd")
const Workshop=preload("res://simulation/atelier.gd")
const Design=preload("res://simulation/designs.gd")
const Tile=preload("res://ui/component_tile.gd")
const Body=preload("res://ui/body_parts.gd")
const PAGES={"Anatomy":"bone","Parts":"claw","Traits":"adaptation","Paint":"palette"}
const LABELS={"freckles":"Dapple","bands":"Stripes","blaze":"Blaze","plain":"Solid","marble":"Marble","rosettes":"Rosettes","saddle":"Saddle"}
const BRUSHES={"solid":"Ink","soft":"Mist","scar":"Scar","erase":"Erase"}
const SWATCHES=["#281f1b","#513b31","#9b5f44","#c59069","#d5ba8c","#e3dcc2","#975047","#45323a","#304045","#648078","#938541","#b27436"]
const Shells=preload("res://simulation/nacre.gd")
var milestones:Array=[]
const AirGifts=preload("res://simulation/canopy_flight.gd")
var canopy_colors:Array=[]
var shell_colors:Array=[]
var coldlight=false
const Albums=preload("res://simulation/studies.gd")
var rare_colors=[]
var water_bonuses={}
var swim_text:Label
const DIVE=preload("res://simulation/downcurrent.gd")
var wild_calls={}
const PALETTES=["Scree","Peat","Shale","Marten","Clay","Olive","Heather","Rough bark","Umber","Blue ash","Bloodwood","Marsh","Ochre","Deepwater","Pale stone"]
const HEAD=76
const FOOT=74
const PAD=24
signal leave(apply:bool,model:Dictionary,animal_name:String)
signal cue(sound:String)
signal field_test
signal hear(note:Dictionary)
var testable=false
var w:Workshop
var wild_kind=""
var habitat=preload("res://ui/habitats.gd").new()
var family_book=preload("res://ui/family_book.gd").new()
var revert_species=false
var portraits={}
var s:Desk
var outer:Control
var fixed:Control
var body:Control
var header:Control
var footer:Control
var strip:Control
var tools:Control
var navigation:Control
var divider:Control
var pad_mode=false
var pad_guide=true
var mouse_guide=""
var info:Control
var camera_tools:Control
var history:Control
var bar:ScrollContainer
var overlay:Control
var confirm_panel:Control
var modal=""
var practiced=[]
var moves=preload("res://ui/moves.gd").new()
var lineage_view=preload("res://ui/lineage_view.gd").new()
var inherit_parts=preload("res://ui/inherit.gd").new()
var variations=preload("res://ui/variations.gd").new()
var lineups=preload("res://ui/lineups.gd").new()
var lift_label:Label
var stance_guide=preload("res://ui/stance_guide.gd").new()
var gait_studio=preload("res://ui/gait_studio.gd").new()
var calls_panel=preload("res://ui/call_studio.gd").new()
var tips:Label
var snack:Label
var name_edit:LineEdit
var message=""
var snack_time=.0
var page="Anatomy"
var group="Overview"
var slot="crown"
# Setup accepts a page name or a preview of a newly earned trait.
# Keep Undo available and skip confirmation for an untouched preview.
var gift_part=""
var gift_draft={}
var trait_moves={}
const BLOOM_GIFTS={
    "antlers":"You gained a pack slot. Apply to wear the antlers.",
    "plates":"You gained 15 max health. Apply to wear the scales.",
    "fins":"You already swim faster. Apply to wear the sails."
}
var paint_tab="Coat"
var region_sliders={}
var preset_buttons={}
var category="Jaws"
var organ=""
var swap_parts=true
var carried_area={}
var part_page="Shop"
var crafted=preload("res://ui/crafted_parts.gd").new()
var rows=preload("res://ui/rows.gd").new()
var limb_page="Transform"
var shape_page="Transform"
var fitted_joint=1
var part_scroll={}
var handles=false
var mirror=true
var mode_before_spine=false
var active_picker:ColorPickerButton
var position_y=0.
var form_width=0.
var aside=421.
var show_angles=false
var studio_only=false
var saved_studio={}
var sidebar:Panel
var changing=false
var last_slide=.0
var scrolled={}
var pending_scroll=-1
var arrows:Dictionary={}
var pressed_pins=false
var current_trait=""
var lib_scroll=0
var file_dialog:FileDialog
var closing=false
var writing=false
const GLB=preload("res://actors/glb.gd")
const Coat=preload("res://actors/coat_canvas.gd")
var worker:Thread
var exporting:GLB
var file_target=""
var picked_tile:Tile
var held_at=Vector2.ZERO
var carried_tag:Control
var carried_label:Label

func setup(player:Dictionary,level:int,initial:String="Anatomy"):
    Kit.fill(self)
    w=Workshop.new(player,level)
    crafted.load_parts()
    wild_kind=player.get("wild","")
    family_book.samples=player.get("samples",[])
    habitat.setup(self,player)
    page=initial
    if initial in BLOOM_GIFTS:
        page="Traits"
        if not wild_kind and initial in w.owned:
            slot=Wild.book.parts[initial].slot
            if w.draft.form[slot]!=initial:
                gift_part=initial
                w.equip(slot,gift_part)
                gift_draft=w.state.duplicate(true)
    mouse_filter=Control.MOUSE_FILTER_STOP
    outer=Kit.group(self)
    Kit.fill(outer)
    s=Desk.new()
    outer.add_child(s)
    aside=clampf(size.x*.289,388,466)
    Kit.rect(s,aside,HEAD,size.x-aside,size.y-HEAD-FOOT)
    s.setup(w.draft)
    if gift_part:
        s.show_angle("Head" if slot=="crown" else "Whole")
        if gift_part=="fins" and not Wild.settings.reduce_motion:s.preview("Swim")
    s.overlay.add_child(stance_guide)
    Kit.fill(stance_guide)
    stance_guide.setup(s)
    s.overlay.draw.connect(stance_guide.queue_redraw)
    s.open_region.connect(choose_region)
    s.organ_picked.connect(pick_organ)
    s.organ_removed.connect(func(id):
        Body.remove(self,id)
        cue.emit("back"))
    s.part_removed.connect(func():
        w.remove()
        cue.emit("back")
        toast("Part removed   ·   Undo to bring it back"))
    s.part_resized.connect(resize_under)
    s.controlled.connect(change_held)
    s.start_edit.connect(begin_edit)
    s.moved_detail.connect(move_detail)
    s.failure.connect(toast)
    s.ended.connect(end_edit)
    fixed=Kit.group(self)
    Kit.fill(fixed)
    overlay=Kit.group(self)
    Kit.fill(overlay)
    resized.connect(layout)
    layout()

func layout():
    if not fixed:return
    aside=clampf(size.x*.289,388,466)
    Kit.rect(s,aside,HEAD,size.x-aside,size.y-HEAD-FOOT)
    s.lay_out()
    if is_instance_valid(bar) and pending_scroll<0:pending_scroll=bar.scroll_vertical
    Kit.clear(fixed)
    header=Kit.panel(fixed,0,0,size.x,HEAD,Color("0e1618"),Kit.CLEAR,0)
    footer=Kit.panel(fixed,0,size.y-FOOT,size.x,FOOT,Color("0e1618"),Kit.CLEAR,0)
    Kit.line(header,0,HEAD-1,size.x)
    Kit.line(footer,0,0,size.x)
    var dark=Kit.panel(fixed,0,HEAD,aside,size.y-HEAD-FOOT,Color("141f22"),Kit.CLEAR,0)
    sidebar=dark
    Kit.line(dark,aside-1,0,1,dark.size.y)
    var back=Kit.button(header,"",25,17,42,42,act.bind("back"),"circle","back",false,15,Kit.BOLD,18,"Return to the wilds  ·  Esc")
    Kit.tag(back,"back")
    # Keep the name and stats outside the camera, even in close-up.
    info=Kit.group(header,79,0,aside-104.,HEAD)
    Kit.text(info,"Wildlife studio" if wild_kind else "Creature builder",5,6,info.size.x,22,14,Kit.MUTED,Kit.BOLD)
    history=Kit.group(header,aside-14,0,414,HEAD)
    btn(header,"library","Designs",size.x-306,16,125,44,"quiet","library")
    btn(header,"save","Save design",size.x-171,16,147,44,"island","save").add_theme_color_override("font_color",Kit.GOLD)
    tools=Kit.group(dark,0,0,aside-1,79)
    navigation=Kit.group(dark,0,80,aside-1,0)
    divider=Kit.line(dark,PAD,80,aside-2*PAD-8.,1)
    divider.hide()
    bar=Kit.scrollbar(dark,0,80,aside-1,dark.size.y-80)
    bar.get_v_scroll_bar().value_changed.connect(func(v):divider.visible=v>0.)
    bar.sort_children.connect(restore_scroll,CONNECT_DEFERRED)
    body=Kit.group(bar)
    body.mouse_filter=Control.MOUSE_FILTER_PASS
    body.custom_minimum_size=Vector2(aside-9,40)
    form_width=aside-PAD*2-8
    name_edit=Kit.field(info,w.moniker,0,24,229,44,25)
    name_edit.tooltip_text="Rename species" if not wild_kind or habitat.on else "Species name"
    Kit.tag(name_edit,"species_name")
    name_edit.focus_entered.connect(w.start)
    name_edit.text_changed.connect(func(value):w.start();w.moniker=value;scale_name())
    name_edit.focus_exited.connect(finish_name)
    name_edit.editable=not wild_kind or habitat.on
    if wild_kind and not habitat.on:
        name_edit.add_theme_color_override("font_uneditable_color",Kit.IVORY)
        name_edit.focus_mode=Control.FOCUS_NONE
    var pen=Kit.button(info,"",136,26,36,39,name_edit.grab_focus,"quiet","pencil",false,15,Kit.FONT,16,"Rename species")
    pen.name="Pencil"
    pen.visible=name_edit.editable
    scale_name()
    strip=Kit.group(fixed,aside,size.y-FOOT,size.x-aside-389.,FOOT)
    camera_tools=Kit.group(fixed,aside,HEAD,s.size.x,s.size.y)
    tips=Kit.halo(Kit.text(fixed,"",aside+12,size.y-FOOT-34,s.size.x-24,24,14,Kit.LIGHT,Kit.FONT,1))
    snack=Kit.halo(Kit.text(fixed,message,aside+22,HEAD+29,maxf(28.,s.size.x-326.),43,16,Kit.GOLD,Kit.BOLD,0,true))
    snack.visible=snack_time>0
    refresh()
    if studio_only:
        arrange_preview()
        camera_bar()
    if modal=="gait":gait_studio.show(self)
    elif modal=="voice":calls_panel.show(self)
    elif modal=="ecology":habitat.show(self,true)
    elif modal=="family":family_book.show(self)
    elif modal=="frames":lineups.show(self)
    elif modal=="variants":variations.show(self)
    elif modal=="row":rows.show(self)
    elif modal=="inherit":inherit_parts.show(self)
    elif modal=="lineage":lineage_view.show(self)
    elif modal=="moves":moves.show(self)
    elif modal=="library":show_library()
    elif modal=="review":review()
    elif modal=="confirm":confirm_panel.position=(size-confirm_panel.size)/2

func scale_name():
    var length=25
    var pen=info.get_node_or_null("Pencil")
    var limit=info.size.x-(38. if pen and pen.visible else .0)
    var value=name_edit.text if name_edit.text else name_edit.placeholder_text
    while length>12 and Kit.BOLD.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,length).x+20.>limit:length-=1
    name_edit.add_theme_font_size_override("font_size",length)
    var width=clampf(Kit.BOLD.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,length).x+17.,58.,limit)
    name_edit.size.x=width
    if pen:pen.position.x=width+1

func finish_name():
    if closing or not is_instance_valid(name_edit):return
    w.moniker=Design.label(w.moniker)
    name_edit.text=w.moniker
    w.commit()
    scale_name()
    display_stats()

func btn(parent:Control,key:String,title:String,x,y,width,height,style="plain",icon="",picked=false,font_size=15,face=Kit.BOLD,tip="",icon_size=18)->Button:
    var b=Kit.button(parent,title,x,y,width,height,act.bind(key),style,icon,picked,font_size,face,icon_size,tip)
    Kit.tag(b,key)
    return b

func restore_scroll():
    # ScrollContainer clamps against the previous panel's height until
    # layout finishes. Wait for the new scroll range before restoring it.
    if pending_scroll<0:return
    # Moving the header can produce two layout passes, the first one
    # with the *previous* scroll range. Don't lose a saved position there.
    var track=bar.get_v_scroll_bar()
    if pending_scroll>0 and (track.max_value+1.<body.custom_minimum_size.y or track.page>bar.size.y+1.):return
    var target=pending_scroll
    pending_scroll=-1
    bar.scroll_vertical=target

func pin_navigation():
    # Pin just the controls for switching sections. The item list keeps
    # its own scroll position and the same hit regions at every zoom.
    for control in body.get_children():control.reparent(navigation,false)
    navigation.size.y=position_y-5.
    position_y=8.

func refresh(clear_scroll=false):
    var prior=pending_scroll if pending_scroll>=0 else bar.scroll_vertical
    Kit.clear(tools)
    Kit.clear(navigation)
    navigation.size.y=0.
    Kit.clear(body)
    trait_moves.clear()
    arrows.clear()
    stance_guide.active=false
    var col=tools.size.x/4.0
    var x=.0
    for p in PAGES:
        var selected_tab=(p==page or p=="Parts" and page=="Details")
        var b=btn(tools,"page:"+p,"",x+4.,9.,col-8.,66.,"tab","",selected_tab)
        var color=Kit.GOLD if selected_tab else Kit.MUTED
        Kit.icon(b,PAGES[p],(b.size.x-23)*.5,9.,23,color)
        Kit.text(b,p,0,34,b.size.x,25,15,color,Kit.BOLD,1)
        x+=col
    position_y=18.
    match page:
        "Anatomy":anatomy()
        "Traits":traits()
        "Details":details()
        "Paint":paint()
    var start=navigation.position.y+navigation.size.y
    divider.position.y=start-1.
    Kit.rect(bar,0,start,aside-1,sidebar.size.y-start)
    body.custom_minimum_size.y=position_y+24.
    if clear_scroll:bar.scroll_vertical=0
    pending_scroll=0 if clear_scroll else prior
    bar.queue_sort.call_deferred()
    if not name_edit.has_focus():name_edit.text=Stock.entry(wild_kind).name if wild_kind and not habitat.on else w.moniker;scale_name()
    display_stats()
    camera_bar()
    display_handles()

func display_handles():
    if group=="Overview" and page=="Anatomy":handles=false
    var painting=page=="Paint" and paint_tab=="Brush"
    s.section="Frame" if group=="Overview" else group
    s.joint_mode=group=="Limbs" and page=="Anatomy"
    stance_guide.visible=s.joint_mode and stance_guide.shown
    var adjusting=page=="Details" and part_page=="Edit" and not w.selected.is_empty()
    s.limb_page=limb_page if adjusting and w.selected.get("type") in Store.MOVING_LIMBS else ""
    s.fitted_joint=fitted_joint
    s.sculpting=adjusting and shape_page=="Shape" and w.selected.get("type") in Design.Shape.SPANS
    s.tweak=adjusting and handles and not s.sculpting and s.limb_page not in ["Joints","Tip"]
    s.organ_selected=organ if page=="Details" and part_page=="Edit" and w.selected.is_empty() else ""
    s.active_pair=w.pair
    s.active_joint=w.joint
    s.modeling=page=="Anatomy" and group=="Sculpt"
    s.pulling=page=="Anatomy" and group=="Reshape"
    s.update_handles(page,handles and not s.modeling and not s.pulling,group=="Spine",w.picked,w.node,painting)
    var text="Drag to orbit     •     Pinch or wheel to zoom     •     Shift-drag to pan"
    if page=="Anatomy" and group=="Overview":
        text="Double-click the animal to edit a body part"
    elif page=="Anatomy" and handles:
        text="Drag a handle to sculpt     •     Option-drag to orbit     •     Pinch or wheel to zoom"
        if group=="Tail" and w.draft.caudal=="none":text="Choose a tail profile to grow it back"
        if group=="Spine":text="Drag a joint to bend     •     Pull the rim for depth     •     Orbit for width"
        if group=="Limbs":text="Drag a joint to reshape the pair     •     Option-drag to orbit"
    if page=="Details":
        match part_page:
            "Attached":
                if w.ornaments:text="Choose a part to adjust it     •     Delete to remove"
            "Edit":
                if w.selected:text="Drag to move     •     Drag off the body to remove     •     Wheel to resize"
                elif organ:text="Click any body part to change it     •     Drag eyes or ears to move them"
            "Saved":
                if has_recipes():text="Click to fit     •     Drag onto the animal to choose a position"
            _:text="Drag a part onto the animal     •     Click the animal to change what it has"
    if s.tweak:text="Drag the center to move     •     Drag the ring controls to resize or turn"
    if s.sculpting:text="Drag 1 to bend     •     Pull 2 to grow     •     Drag the arrow to taper" if handles else "Drag to orbit     •     Show handles to sculpt"
    if s.limb_page=="Joints" and handles:text="Drag a joint to shape the limb     •     Option-drag to orbit"
    elif s.limb_page in ["Tip","Joints"]:text="Drag to orbit     •     Pinch or wheel to zoom     •     Shift-drag to pan"
    if painting:text="Paint on the animal     •     Option-drag to orbit     •     Pinch or wheel to zoom"
    if s.pulling:text="Drag the animal to reshape     •     Option-drag to orbit     •     Ctrl for finer changes"
    if s.modeling:text="Drag to sculpt     •     Option-drag to orbit     •     [  ] to resize"
    mouse_guide=text
    guide_line()

func has_recipes()->bool:
    return not (crafted.wild if crafted.source=="Wildlife" else crafted.list).is_empty()

func set_controller(on:bool,show_actions:bool):
    if pad_mode==on and pad_guide==show_actions:return
    var changed_device=pad_mode!=on
    pad_mode=on
    if changed_device and is_instance_valid(history):
        if not wild_kind:moves.shortcut(self,on)
        for tag in trait_moves:tag.text=trait_moves[tag]+("   Y" if on else "   X")
        if modal=="moves":moves.show(self)
    pad_guide=show_actions
    guide_line()

func guide_line():
    if not is_instance_valid(tips):return
    if not pad_mode:
        tips.text=mouse_guide
        return
    if not pad_guide:
        tips.text=""
        return
    var tool="A   Select or drag"
    if page=="Details" and (part_page=="Shop" or (part_page=="Saved" and has_recipes())):tool="A   Fit or drag"
    elif s.painting:tool="A   Paint"
    elif s.pulling or s.modeling or s.sculpting:tool="A   Sculpt"
    elif s.tweak:tool="A   Adjust"
    var test="     Y   Field test" if testable else ""
    var play="X   Play" if s.stopped else "X   Pause"
    tips.text="Left stick   Aim     "+tool+"     Right stick   Turn     LT / RT   Zoom or scroll     "+play+test+"     B   Back"

func refresh_swim():
    if not is_instance_valid(swim_text) or not swim_text.is_inside_tree() or swim_text.is_queued_for_deletion():return
    var swim=DIVE.performance(w.draft,w.rank,water_bonuses)
    var air="%.0f s air"%swim.air if is_finite(swim.air) else "Water breathing"
    swim_text.text="%s      %.1f m/s      %.1f m call"%[air,swim.pace,swim.radius]

func display_stats():
    update_flight()
    refresh_swim()
    if not is_instance_valid(history):return
    Kit.clear(history)
    btn(history,"undo","",6,17,42,42,"quiet","undo",false,15,Kit.FONT,"Undo  ·  ⌘Z").disabled=w.prior.is_empty()
    btn(history,"redo","",51,17,42,42,"quiet","redo",false,15,Kit.FONT,"Redo  ·  ⇧⌘Z").disabled=w.future.is_empty()
    Kit.line(history,105,23,1,30)
    btn(history,"reset","",119,17,42,42,"quiet","reset",false,15,Kit.BOLD,"Reset creature").disabled=not w.is_dirty
    btn(history,"variants","Variations",166,17,141,42,"quiet","random",false,15,Kit.BOLD,"Combine two animals to meet six possible offspring")
    if not wild_kind:moves.header(self)
    var pos_lineage=437. if wild_kind else 525.
    var available_space=size.x-335.-history.position.x-pos_lineage
    if available_space>=42.:
        btn(history,"origins","Lineage" if available_space>=137. else "",pos_lineage,17,minf(150.,available_space),42,"quiet","dna",false,15,Kit.BOLD,"Build steps, edit history and growth    ·    G")
    Kit.clear(strip)
    var base=Wild.stats(w.original.model,w.rank)
    var changes=Wild.stats(w.draft,w.rank)
    if wild_kind:
        var book=wild_kind!=Stock.Epic.ID
        if habitat.on:habitat.count(self)
        var origin=Wild.book.regions[Wild.habitat(habitat.at) if habitat.on else Stock.entry(wild_kind).habitat].name
        var note_text="EPIC     /     LONGWATER" if not book else Workshop.Lineage.NAMES[w.active].to_upper()+"     /     "+origin
        if habitat.on:note_text=note_text+"    /    "+habitat.C.HABITS[w.state.habits.temper][0]
        Kit.text(strip,note_text,0,5 if book else 0,strip.size.x,34 if book else FOOT,14,Kit.GOLD,Kit.BOLD,1,true)
        if book:
            btn(history,"herd","Herd",313,17,108,42,"plain","paw",false,15,Kit.BOLD,"Compare wild relatives and edit their frequency.")
        Kit.clear(footer)
        Kit.icon(footer,"paw",24,26,22,Kit.GOLD)
        Kit.text(footer,"No DNA cost",57,13,137,25,16,Kit.IVORY,Kit.BOLD)
        Kit.text(footer,"This save only",57,37,144,23,14,Kit.MUTED)
        if habitat.on:btn(footer,"ecology","Behavior",aside-201,15,177,45,"plain","nest",false,16,Kit.BOLD,"Choose a temperament, nest, adult size and number of residents.")
        else:btn(footer,"restore_species","Original form",aside-201,15,177,45,"plain","reset",false,16,Kit.BOLD,"Restore the native species, all relatives and their proportions. Undo to go back.")
        if book:
            var affected=family_book.affected(w)
            btn(strip,"herd",affected,0,34,strip.size.x,34,"quiet","paw",false,15,Kit.BOLD,"See every body plan in this herd and adjust the mix.")
        btn(footer,"back","Cancel",size.x-388,15,129,45,"quiet","",false,17,Kit.BOLD)
        btn(footer,"apply",("Found herd" if habitat.starting else "Update herd") if habitat.on else "Update species",size.x-239,13,211,48,"primary","check",false,17,Kit.BOLD)
        return
    var step=minf(143.,strip.size.x/Wild.book.skills.size())
    var center=(strip.size.x-step*(Wild.book.skills.size()-1))*.5
    Kit.line(strip,0,15,1,44)
    for stat in Wild.book.skills:
        var n=int(changes[stat])
        var diff=n-int(base[stat])
        var value=str(n)+("%" if stat=="guard" else "")
        var change="%+d"%diff if diff else ""
        var n_width=Kit.BOLD.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
        var delta=Kit.BOLD.get_string_size(change,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+6. if diff else .0
        var start=roundf(center-(24.+n_width+delta)*.5)
        Kit.icon(strip,Wild.book.symbols[stat],start,14,19,Kit.IVORY)
        Kit.text(strip,value,start+24.,9,n_width+3.,28,17,Kit.IVORY,Kit.BOLD)
        if diff:Kit.text(strip,change,start+30.+n_width,10,delta,28,14,Kit.GREEN if diff>0 else Kit.RED,Kit.BOLD)
        Kit.text(strip,Wild.book.skillNames[stat],center-step*.5,37,step,24,14,Kit.MUTED,Kit.FONT,1)
        center+=step
    Kit.clear(footer)
    var cost=w.price
    var locked=w.restriction
    var money_y=8. if cost else 21.
    Kit.icon(footer,"dna",24,money_y+4.,23,Kit.GOLD)
    var funds=str(w.dna)+" DNA"
    var place=aside-263. if locked else aside-146.
    var space=(place-61.) if cost else aside-77.
    var fsz=18
    if Kit.BOLD.get_string_size(funds,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x>space:funds=str(w.dna)
    while fsz>12 and Kit.BOLD.get_string_size(funds,HORIZONTAL_ALIGNMENT_LEFT,-1,fsz).x>space:fsz-=1
    Kit.text(footer,funds,54,money_y,space,31,fsz,Kit.IVORY,Kit.BOLD)
    if cost:
        btn(footer,"cost","−"+str(cost)+" DNA",place,money_y-2.,111,35,"island","list",false,15,Kit.BOLD,"Review purchases").add_theme_color_override("font_color",Kit.RED if locked else Kit.GOLD)
        if locked:
            btn(footer,"revert","Undo buys",aside-145.,money_y-2.,123,35,"plain","reset",false,14,Kit.BOLD)
        var note=locked if locked else str(w.dna-cost)+" DNA left after purchase"
        Kit.text(footer,note,24,41,aside-44.,24,14,Kit.RED if locked else Kit.MUTED,Kit.BOLD)
    btn(footer,"back","Cancel",size.x-388,15,129,45,"quiet","",false,17,Kit.BOLD)
    btn(footer,"apply","Buy & apply" if cost else "Apply changes",size.x-239,13,211,48,"primary","check",false,17,Kit.BOLD,locked).disabled=not locked.is_empty()

func camera_bar():
    if pad_mode:guide_line()
    Kit.clear(camera_tools)
    var c=camera_tools
    if studio_only:
        btn(c,"clean_studio","Back to builder",c.size.x-217.,27.,190.,46.,"dark","shrink",false,16,Kit.BOLD,"Restore the editing tools   ·   Tab")
        return
    var x=c.size.x-27.
    var bright=s.lamp in [0,1,4]
    var full=c.size.x>767.
    var wide=141. if full else 51.
    # A single camera menu holds zoom, preset views and automatic rotation.
    var panel=Kit.panel(c,x-wide-111.,24.,wide+111.,48.,Color("0b1416b4"),Kit.CLEAR,25)
    btn(panel,"light",s.LAMPS[s.lamp][0] if full else "",4,4,wide-3.,40.,"quiet","sun" if bright else "moon",false,15,Kit.BOLD,"Change the light   ·   "+s.LAMPS[s.lamp][0])
    Kit.line(panel,wide+4.,13.,1.,22.,Color("ffffff30"))
    btn(panel,"views","",wide+9.,4.,47.,40.,"quiet","camera",show_angles,15,Kit.BOLD,"Choose a view or rotate the animal",21)
    btn(panel,"clean_studio","",wide+58.,4.,47.,40.,"quiet","expand",false,15,Kit.BOLD,"Hide the editing tools   ·   Tab",21)
    var list=["Idle","Walk","Run","Swim","Feed","Bite","Call"]
    if w.draft.form.back=="wings" or "membrane" in Store.types(w.draft):list.append("Glide")
    if s.action=="Swim" and not wild_kind:
        var water=Kit.panel(c,(c.size.x-388.)*.5,c.size.y-144.,388.,36.,Color("0b171ad2"),Kit.CLEAR,20)
        Kit.icon(water,"waves",18,9,18,Kit.GREEN)
        swim_text=Kit.text(water,"",38.,4.,334.,28.,15,Kit.IVORY,Kit.BOLD,1)
        refresh_swim()
    var extra=152. if testable else .0
    var cell=clampf(floorf((c.size.x-extra-104.)/list.size()),53.,78.)
    var reserve=65.+list.size()*cell
    var left=roundf((c.size.x-reserve-extra)*.5)
    var transport=Kit.panel(c,left,c.size.y-97.,reserve,56,Color("0a1215e6"),Kit.CLEAR,32,true)
    btn(transport,"hold","",8,6,43,44,"quiet","play" if s.stopped else "pause",false,14,Kit.BOLD,"Play  ·  Space" if s.stopped else "Pause  ·  Space")
    Kit.line(transport,54,17,1,22,Color("ffffff2f"))
    for j in list.size():
        var key=list[j]
        btn(transport,"action:"+key,key,59.+j*cell,7,cell-2.,42,"island" if s.action==key else "quiet","",s.action==key,15,Kit.BOLD)
    if testable:
        btn(c,"test_field","Field test",left+reserve+14.,c.size.y-95.,135.,52.,"dark","paw",false,16,Kit.BOLD,"Try your animal on the island before spending DNA   ·   T")
    if show_angles:
        var pop=Kit.panel(c,0.,0.,c.size.x,c.size.y,Kit.CLEAR,Kit.CLEAR,0,false,false)
        pop.gui_input.connect(func(event):
            if event is InputEventMouseButton and event.pressed:
                pop.accept_event()
                act("views"))
        var p=Kit.panel(pop,x-288.,83.,288.,347.,Color("101b1efa"),Kit.SEAM,19,true,false)
        Kit.text(p,"Camera",19,13,202,30,19,Kit.IVORY,Kit.BOLD)
        btn(p,"views","",240.,10.,36.,36.,"quiet","close",false,14,Kit.BOLD,"Close")
        btn(p,"zoomOut","",13.,59.,47.,39.,"plain","minus",false,15,Kit.BOLD,"Zoom out")
        btn(p,"home","Reset",65.,59.,106.,39.,"plain","fit")
        btn(p,"zoomIn","",176.,59.,47.,39.,"plain","plus",false,15,Kit.BOLD,"Zoom in")
        btn(p,"spin","",228.,59.,47.,39.,"plain","spin",s.spin,15,Kit.BOLD,"Turntable")
        var j=0
        for key in s.CAMERAS:
            btn(p,"view:"+key,key,13+(j%2)*134.,112.+floori(j/2.)*44.,127.,40.,"quiet","",key==s.focus,15,Kit.BOLD)
            j+=1

func toggle_studio(value:bool):
    if not s.actor or modal or is_instance_valid(picked_tile) or s.dragging:return
    if studio_only==value:return
    if value:
        saved_studio={"ink":s.painting,"model":s.modeling,"pull":s.pulling,"handles":s.handles,"page":s.edit_page,"spin":s.spin}
        s.resolve_surface()
        s.edit_page="Preview"
        s.painting=false
        s.pulling=false
        s.modeling=false
        s.handles=false
    else:
        s.painting=saved_studio.ink
        s.modeling=saved_studio.model
        s.pulling=saved_studio.pull
        s.handles=saved_studio.handles
        s.edit_page=saved_studio.page
        s.spin=saved_studio.spin
    studio_only=value
    arrange_preview()
    camera_bar()

func arrange_preview():
    var live=not studio_only
    for control in [header,footer,info,strip,sidebar,tips,s.overlay]:
        control.visible=live
    snack.visible=live and snack_time>0.
    if live:
        Kit.rect(s,aside,HEAD,size.x-aside,size.y-HEAD-FOOT)
        display_handles()
    else:
        Kit.rect(s,0.,0.,size.x,size.y)
    Kit.rect(camera_tools,s.position.x,s.position.y,s.size.x,s.size.y)
    s.lay_out()

func heading(title:String,detail:String=""):
    Kit.heading(body,title,PAD,position_y,form_width)
    if detail:Kit.text(body,detail,PAD,position_y,form_width,26,14,Kit.MUTED,Kit.BOLD,2)
    position_y+=36

func note(txt:String,height:float=51):
    Kit.text(body,txt,PAD,position_y,form_width,height,14,Kit.MUTED,Kit.FONT,0,true)
    position_y+=height+6

func choices(key:String,values:Array,which:String,labels:Dictionary={},rows:int=0,h:float=37):
    if rows<=0:rows=values.size()
    var cw=form_width/rows
    var row_count=ceili(float(values.size())/rows)
    for i in row_count:
        var count=mini(rows,values.size()-i*rows)
        Kit.panel(body,PAD,position_y,form_width,h+4,Color("0c1619"),Kit.CLEAR,12)
        cw=form_width/count
        for j in count:
            var v=values[i*rows+j]
            var title=labels.get(v,String(v).capitalize())
            var point=15 if cw>91. else 14 if cw>70 else 13
            while point>11 and Kit.BOLD.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,point).x>cw-11.:point-=1
            btn(body,key+":"+v,title,PAD+j*cw+3,position_y+3,cw-6,h-2,"segment","",v==which,point)
        position_y+=h+8
    position_y+=8

func anatomy():
    if group=="Overview":
        # Use the full usable height after backing out of a pinned panel.
        bar.size.y=sidebar.size.y-navigation.position.y
        Anatomy.overview(self)
        return
    if group=="Reshape":
        s.direct.panel(self)
        return
    if group=="Sculpt":
        s.clay.panel(self)
        return
    if group=="Paws":
        foot_panel()
        return
    var base=w.draft
    Anatomy.tools(self)
    pin_navigation()
    if group=="Frame":heading("Proportions")
    if group=="Frame" and (lineups.discovered.has("ridgeback") or base.get("colossus",false) or base.get("ridgeBill",false) or base.get("bracers",false)):
        heading("Ridgeback anatomy")
        var keys=["ridgeBill","bracers","colossus"]
        var titles=["Visor","Guards","Wide set"]
        var details=["Use the plated crushing beak. Changing mouths releases the visor.","Scutes on the neck and limbs. Equips shield scales.","Spread the six weight-bearing legs. Each joint is still adjustable."]
        var cell_width=floor((form_width+5.)/3.)
        for j in keys.size():
            btn(body,"ridge_style:"+keys[j],titles[j],PAD+cell_width*j,position_y,cell_width-5.,36,"plain","",base.get(keys[j],false),14,Kit.BOLD,details[j])
        position_y+=44.
        note("Try each trait on its own. Its base part appears in the cost before you apply the design.",64)
    if group=="Head":
        heading("Skull profile")
        var names=Wild.Faces.FORMS.keys()
        var col=floor((form_width+6.)/3.)
        var rh=82 if size.y>=900 else 76
        for i in names.size():
            var key=names[i]
            var picked=key==base.cranium
            var title=Wild.Faces.FORMS[key][0]
            var c=btn(body,"cranium:"+key,"",PAD+(i%3)*col,position_y+floor(i/3.)*rh,col-6,rh-6,"tile","",picked)
            Kit.image(c,Wild.plate("skull-"+key),3,2,col-12,rh-27)
            Kit.text(c,title,0,rh-28,col-6,20,13,Kit.GOLD if picked else Kit.IVORY,Kit.BOLD,1)
        position_y+=4*rh+8
        heading("Proportions")
    elif group=="Jaws":
        heading("Primary mouth")
        var key=base.form.mouth
        var c=btn(body,"mouths","",PAD,position_y,form_width,68,"tile")
        Kit.image(c,Wild.plate("part-"+key),5,2,85,64)
        Kit.text(c,Wild.book.parts[key].title,98,4,form_width-130,32,16,Kit.GOLD,Kit.BOLD)
        Kit.text(c,"See all mouth traits",98,33,form_width-124,25,14,Kit.MUTED)
        Kit.icon(c,"right",form_width-39,23,19,Kit.MUTED)
        position_y+=76
        var sound_label=Design.Calls.character(base).type
        btn(body,"calls","Calls    ·    "+Design.Calls.CATALOG[sound_label][0],PAD,position_y,form_width,40,"plain","voice",false,15,Kit.BOLD,"Preview calls and shape your voice   ·   Y")
        position_y+=53
        heading("Bite and gape")
    elif group=="Face":
        heading("Eyes")
        choices("vision",Wild.Faces.VISION.keys(),base.vision,Wild.Faces.VISION,5)
        heading("Pupil")
        choices("pupil",Wild.book.pupils,base.pupil)
        heading("Nose")
        var col=floor((form_width+5.)/5.)
        var rh=84
        for i in Wild.book.noses.size():
            var key=Wild.book.noses[i]
            var picked=key==base.nose
            var title=Wild.Faces.NOSTRILS[key]
            if key=="high":title="High"
            var c=btn(body,"nose:"+key,"",PAD+(i%5)*col,position_y+floor(i/5.)*rh,col-5,rh-5,"tile","",picked)
            Kit.image(c,Wild.plate("nose-"+key),2,0,col-9,rh-24)
            Kit.text(c,title,0,rh-28,col-5,20,12,Kit.GOLD if picked else Kit.IVORY,Kit.BOLD,1)
        position_y+=2*rh+7
        if base.nose!="none":range_row("nostrilFlare")
        heading("Ear shape")
        choices("earType",Wild.book.earTypes,base.earType,{"point":"Pointed"})
        heading("Proportions")
    if group=="Tail":
        heading("Tail profile")
        choices("caudal",Design.Caudal.TYPES.keys(),base.caudal,Design.Caudal.TYPES,3,34)
        if base.caudal=="none":
            note("The rump is rounded off. Anything attached to the tail now sits on the hindquarters. Select another shape to extend it again.",99)
            return
        if base.caudal=="rudder":
            note("Length, fin depth and sway increase swim speed. Try Swim to see the result.",78)
        heading("Proportions")
    if group=="Crest":
        if base.form.back=="wings":wing_panel()
        covering(base)
    if group=="Face" and base.form.crown=="frills":
        heading("Sensory crown")
        choices("sensors",Design.Integument.CROWNS.keys(),base.sensors,Design.Integument.CROWNS,2,36)
        if base.sensors=="feelers":
            for key in Design.Integument.FACE:range_row(key)
        heading("Face proportions")
    if group=="Limbs":joints()
    if group=="Spine":
        spine_panel()
    else:
        for k in Wild.book.structuralGroups[group]:
            if k in Wild.Wings.LIMITS or k=="backSize" and base.form.back=="wings":continue
            range_row(k,Wild.Faces.dental_label(base) if k=="fangLength" else "")
    if group=="Frame":
        position_y+=10
        heading("Posture")
        choices("posture",Wild.book.postureNames.keys(),base.posture,Wild.book.postureNames)
    elif group=="Jaws":
        position_y+=7
        heading("Voice and throat")
        btn(body,"throat_view","Hear this call",PAD+form_width-141.,position_y-35,141.,30,"quiet","voice",false,13,Kit.BOLD,"Watch the throat and nostrils move as your animal calls.")
        var throat_profiles=preload("res://actors/larynx.gd").PROFILES
        var preset=""
        for id in throat_profiles:
            var row=throat_profiles[id]
            if is_equal_approx(base.dewlap,row[0]) and is_equal_approx(base.airSac,row[1]) and is_equal_approx(base.gularColor,row[2]):preset=id
        choices("dewlap",throat_profiles.keys(),preset,{},4,35)
        range_row("dewlap")
        range_row("airSac")
        range_row("gularColor")
        note("A larger vocal sac expands as you call and lowers your pitch. Throat color uses your accent pigment.",80)
        note("To add another mouth anywhere, choose Parts and open Jaws. A mouth you buy here is also yours to place.",73)
    position_y+=9
    Kit.line(body,PAD,position_y,form_width)
    position_y+=11
    note("Drag new body parts from the Parts shop. Double-click a slider to reset it.",54)

func covering(base:Dictionary):
    var mode=base.form.back
    if mode=="smooth":
        heading("Back covering")
        var forms=Design.Integument.SCALES
        choices("dorsum",forms.keys(),base.dorsum,forms,2,36)
    if mode=="plates" or (mode=="smooth" and base.dorsum in ["shingle","mantle"]):
        heading("Bony plates")
        if not Design.Integument.available(base):
            note("Increase Mane and Quill count below to expose the scutes.",52)
        for k in Design.Integument.BACK:range_row(k)
    if mode!="wings":heading("Neck and crest")

func joints():
    var j=Store.Joints
    var names={}
    var keys=[]
    for i in w.pair_count:
        keys.append(str(i))
        names[str(i)]=j.BANDS[j.index(i,w.pair_count>2)]
    btn(body,"locomotion","Locomotion    ·    "+j.GAITS[w.draft.gait],PAD,position_y,form_width,43,"plain","paw",false,15,Kit.BOLD,"Tune your gait and see where the feet land   ·   L")
    position_y+=51
    stance_guide.panel(self)
    heading("Limb pair")
    choices("pair",keys,str(w.pair),names,w.pair_count,35)
    choices("mode",j.NAMES.keys(),w.joint_set.mode,j.NAMES,4,35)
    if w.joint_set.mode=="off":
        note("This pair is absent. Choose Legs or Arms to restore it. Remove all walking legs to move on your belly.",73)
    else:
        var use_hands=j.kind(w.draft,w.pair)=="hand"
        var labels={"0":"Socket","1":"Elbow" if use_hands else "Knee","2":"Wrist" if use_hands else "Hock","3":"Hand" if use_hands else "Foot"}
        heading("Joint")
        choices("joint",["0","1","2","3"],str(w.joint),labels,4,34)
        if w.joint==3:
            btn(body,"group:Paws","Edit fingers and nails" if use_hands else "Edit toes and claws",PAD,position_y,form_width,36,"plain","claw",false,14)
            position_y+=45
        for k in j.KEYS[w.joint]:
            if k=="palm" and not use_hands:continue
            var title=range_row("j_"+k)
            if k=="jointScale" and use_hands:title.text="Elbow size"
            if k=="reach" and use_hands:title.text="Hand reach"
            if k=="paw" and use_hands:title.text="Hand size"
            if k=="base" and use_hands:title.text="Hand width"
    position_y+=9
    btn(body,"reset_pair","Reset this pair",PAD,position_y,form_width,36,"plain","reset",false,14)
    position_y+=47
    heading("Gait")
    choices("gait",j.GAITS.keys(),w.draft.gait,j.GAITS,3,35)
    heading("All limbs")

func foot_panel():
    var j=Store.Joints
    var data=w.joint_set
    var shape=j.sole(w.draft,w.pair)
    var count=j.toes(w.draft,w.pair)
    var hand=j.kind(w.draft,w.pair)=="hand"
    var close=s.focus=="Foot"
    var cell=floor((form_width+5.)/3.)
    position_y=13
    btn(body,"group:Overview","Anatomy",PAD,position_y,cell-5,34,"plain","back",false,13)
    btn(body,"foot_view","Full view" if close else "Close up",PAD+cell,position_y,cell-5,34,"plain","",false,14)
    btn(body,"handles","Handles",PAD+cell*2,position_y,cell-5,34,"quiet","eye" if handles else "hidden",handles,13)
    position_y+=43
    var names={}
    for i in w.pair_count:names[str(i)]=j.BANDS[j.index(i,w.pair_count>2)]
    choices("pair",names.keys(),str(w.pair),names,w.pair_count,34)
    pin_navigation()
    if data.mode=="off":
        note("This limb pair is hidden. Restore legs or arms to edit its shape.",53)
        choices("mode",["walk","hand"],"",j.NAMES,2,36)
        return
    sole_choices(data,shape,count,hand)
    position_y+=3
    btn(body,"edit_joints","Adjust this pair’s joints",PAD,position_y,form_width,35,"plain","bone",false,14)
    position_y+=49
    heading("All pairs")
    for k in Wild.book.structuralGroups.Paws:range_row(k)
    note("The equipped feet in Traits determine movement bonuses and the number of limb pairs.",61)

func sole_choices(data:Dictionary,shape:String,count:int,hand:bool,fitted=false):
    var j=Store.Joints
    var prefix="f_" if fitted else ""
    var cell=floor((form_width+5.)/3.)
    if not fitted:
        var linked="Auto  ·  " if data.sole=="auto" else ""
        heading("Hand shape" if hand else "Foot shape",linked+j.SOLES[shape])
    var row=60. if fitted else 72. if size.y>=840. else 62.
    var keys=j.SOLES.keys()
    for i in keys.size():
        var key=keys[i]
        var chosen=key==data.sole
        var label=j.SOLES[key]
        var tip="Follow equipped feet and limb role" if key=="auto" else label
        if fitted and key=="auto":
            label="Original"
            tip="Use the original mesh"
        var tile=btn(body,prefix+"sole:"+key,"",PAD+(i%3)*cell,position_y+floor(i/3.)*row,cell-5,row-5,"tile","",chosen,13,Kit.BOLD,tip)
        if key=="auto":Kit.icon(tile,"reset",(cell-30)*.5,7,24,Kit.GOLD if chosen else Kit.MUTED)
        else:Kit.image(tile,Wild.plate("foot-"+key),4,2,cell-13,row-27)
        Kit.text(tile,label,0,row-26,cell-5,20,13,Kit.GOLD if chosen else Kit.IVORY,Kit.BOLD,1)
        if chosen:Kit.icon(tile,"check",cell-27,5,15,Kit.GOLD)
    position_y+=3*row+7
    if shape=="auto":return
    var digit_label="Fingers" if shape=="grip" else "Toes" if shape!="hoof" else "Digits"
    Kit.text(body,digit_label,PAD,position_y,84,34,15,Kit.IVORY,Kit.BOLD)
    var width=floor((form_width-81)/3.)
    for i in 3:
        var n=j.DIGITS[shape][i]
        btn(body,prefix+"digits:"+str(n),str(n),PAD+86+i*width,position_y,width-5,34,"plain","",n==count,15)
    position_y+=42
    if shape=="hoof":
        note("One solid hoof, a cloven pair or three separate hoof walls. Hooves replace the claws.",61)
    else:
        heading("Nails" if shape=="grip" else "Claws")
        choices(prefix+"nails",j.NAILS.keys(),data.nails,j.NAILS,4,34)
        if shape=="grip" and hand:range_row("f_curl" if fitted else "j_curl")

func readout(k:String,v:float)->String:
    if k in ["f_turn","j_turn","wingSweep"]:return "%d°"%roundi(rad_to_deg(v))
    if (k.begins_with("j_") or k.begins_with("f_")) and Store.Joints.DEFAULT[k.substr(2)]==0:return "%+.2f"%v
    if k in ["d_hinge","dewlap","airSac","gularColor","nostrilFlare"]:return "%d%%"%roundi(v*100.)
    if k in ["d_curveSide","d_curveFore","d_endSide","d_endFore"]:return "%+.2f"%v
    if k in ["d_coil","d_angle","d_roll","d_tilt","d_twist","d_phase","earTilt","eyeCant","tipTurn"]:return "%d°"%roundi(rad_to_deg(v))
    if k in ["scuteEdge","d_u","opacity","station","webNotch","d_webNotch"]:return "%d%%"%roundi(v*100)
    if k in ["sensorCurl","scuteTurn","lift","tailCurl","tailArc","d_offset","d_splay","browSpace","nasalArc","profile"]:return "%+.2f"%v
    if k=="brushSize":return "%d"%roundi(v*1000)
    return "%.2f×"%v

func range_row(k:String,title:String=""):
    var lim=w.limit(k)
    var v=w.value(k)
    var h=37.5 if size.y>880 else 34.
    var output=Kit.text(body,readout(k,v),aside-87,position_y,54,h,13,Kit.GOLD,Kit.BOLD,2)
    if not title:title=lim[0]
    var label=Kit.text(body,title,PAD,position_y,126,h,14,Kit.LIGHT,Kit.FONT)
    var control=Kit.slider(body,PAD+124,position_y+(h-24)/2.,form_width-185,24,v,lim[1],lim[2])
    Kit.tag(control,"slider:"+k)
    control.tooltip_text=title+"   ·   Double-click to reset"
    control.drag_started.connect(func():
        w.start()
        changing=true
        last_slide=0.
        if k in ["airSac","dewlap","gularColor","nostrilFlare"]:
            s.inspect_voice=true
            if k!="nostrilFlare" and s.focus!="Throat":s.show_angle("Throat")
            s.dirty=true
        if k in ["jawOpen","fangLength"]:
            s.inspect_bite=true
            s.dirty=true)
    control.value_changed.connect(func(val):
        w.start()
        w.adjust(k,val)
        update_flight()
        output.text=readout(k,val)
        if k=="patternScale" or k=="furLength" and w.draft.coatType not in ["fur","plumage"]:
            s.paint_style_change()
        else:
            s.rebuild(w.draft,true)
        if not changing:
            last_slide=.241)
    control.drag_ended.connect(func(_change):finish_slide())
    control.gui_input.connect(func(event):
        if event is InputEventMouseButton and event.double_click:
            w.reset_control(k)
            control.set_value_no_signal(w.value(k))
            output.text=readout(k,w.value(k))
            changed())
    arrows[k]=[control,output]
    position_y+=h
    return label

func wing_view():
    s.show_angle("Whole")
    s.yaw=-.378
    s.pitch=.874
    s.preview("Glide")

func flight_readout():
    lift_label=Kit.text(body,"",PAD,position_y,form_width,59,15,Kit.IVORY,Kit.FONT,0,true)
    position_y+=68
    update_flight()

func update_flight():
    if not is_instance_valid(lift_label) or not lift_label.is_inside_tree():return
    var fit=Stock.Lift.evaluate(w.draft)
    if not fit:return
    var metric="%.2f m/s descent"%[1.041*fit.sink]
    if wild_kind:
        var size=habitat.C.METERS[w.state.habits.scale] if habitat.on else Stock.entry(wild_kind).get("size",1.)
        metric="%.1f m wing reach"%(fit.reach*size)
        fit.soar=fit.soar and fit.support>=Stock.Lift.TAKEOFF*maxf(1.,size)
    lift_label.text=metric+"  ·  "+Stock.Lift.advice(fit)

func wing_panel():
    var g=w.draft
    if page=="Traits":
        btn(body,"sculpt_wings","Handles",aside-149,position_y-5,117,34,"quiet","bone",false,14,Kit.BOLD,"Shape the wings on the animal")
    heading("Wing structure")
    flight_readout()
    var options=Wild.Wings.Patagium.SURFACES
    choices("flightSurface",options.keys(),g.flightSurface,options,4,35)
    if g.flightSurface=="feather":
        choices("wingProfile",Wild.Wings.PROFILES.keys(),g.wingProfile,Wild.Wings.PROFILES,3,35)
    range_row("backSize","Wingspan")
    range_row("wingChord")
    range_row("wingSweep")
    position_y+=11
    if g.flightSurface=="feather":
        heading("Feather tips")
        choices("wingTips",Wild.Wings.TIPS.keys(),g.wingTips,Wild.Wings.TIPS,3,35)
        range_row("primaries")
    else:
        heading("Membrane")
        for k in Wild.Wings.Patagium.CONTROLS:range_row(k)
    position_y+=11
    Kit.line(body,PAD,position_y,form_width)
    position_y+=17

func traits():
    var b=Wild.book
    heading("Adaptations","LEVEL "+str(w.rank))
    var cw=floor(form_width/5.)
    for i in b.slots.size():
        var k=b.slots[i]
        var color=Kit.GOLD if slot==k else Kit.MUTED
        var tab=btn(body,"slot:"+k,"",PAD+i*cw,position_y,cw-4,62,"plain","",slot==k)
        Kit.icon(tab,b.slotIcon[k],(cw-26)*.5,8,23,color)
        Kit.text(tab,b.slotNames[k],0,33,cw-4,24,13,color,Kit.BOLD,1)
        if w.draft.form[k]!=w.original.model.form[k]:Kit.panel(tab,cw-15,6,6,6,Kit.GOLD,Kit.CLEAR,5)
    position_y+=77
    pin_navigation()
    if slot=="mouth":
        btn(body,"customize_jaws","Adjust jaw shape",PAD,position_y,form_width,38,"plain","bone",false,14)
        position_y+=47
    if slot=="back" and w.draft.form.back=="wings":
        wing_panel()
        heading("Back traits")
    var options=b.partNames[slot]
    if gift_part in options:
        options=options.duplicate()
        options.erase(gift_part)
        options.push_front(gift_part)
        if w.draft.form[slot]==gift_part:note(BLOOM_GIFTS[gift_part],45)
    for id in options:
        var p=b.parts[id]
        var have=id in w.owned
        var locked=not have and int(p.level)>w.rank
        var equipped=w.original.model.form[slot]==id
        var sel=id==w.draft.form[slot]
        if slot=="tail":
            if w.draft.caudal=="none":sel=false
            if w.original.model.caudal=="none":equipped=false
        var h=113. if p.info.length()<60 else 133.
        var c=btn(body,"part:"+id,"",PAD,position_y,form_width,h,"tile","",sel)
        Kit.image(c,Wild.plate("part-"+id),5,4,78,h-9,Color("ffffffb9") if locked else Color.WHITE)
        Kit.text(c,p.title,88,7,form_width-164,25,15,Kit.GOLD if sel else Kit.IVORY,Kit.BOLD)
        var preview=id==gift_part and sel
        var status="Preview" if preview else "Equipped" if equipped else "Owned" if have else "Lv. "+str(int(p.level)) if locked else str(w.cost_of(id))
        var tint=Kit.GREEN if have else Kit.MUTED if locked else Kit.GOLD
        Kit.text(c,status,form_width-83,9,form_width-(form_width-83)-12,22,12,tint,Kit.BOLD,2)
        if not have:Kit.icon(c,"lock" if locked else "dna",form_width-(62 if locked else 49),12,15,tint)
        var says=Kit.text(c,p.info,88,34,form_width-96,h-63,13,Kit.MUTED,Kit.FONT,0,true)
        says.vertical_alignment=VERTICAL_ALIGNMENT_TOP
        var x=88
        for key in p.mods:
            Kit.icon(c,b.symbols[key],x,h-26,16,Kit.GOLD)
            Kit.text(c,"+%d"%int(p.mods[key])+("%" if key=="guard" else ""),x+21,h-29,49,22,13,Kit.IVORY,Kit.BOLD)
            x+=64
        var move=moves.Moves.source(id)
        if move:
            var ability=moves.Moves.INDEX[move]
            var edge=form_width-104.
            Kit.icon(c,ability[1],edge,h-26,16,ability[4])
            var tag=Kit.text(c,ability[0]+("   Y" if pad_mode else "   X"),edge+22.,h-30,79,22,14,ability[4],Kit.BOLD)
            trait_moves[tag]=ability[0]
        position_y+=h+9
    if habitat.on:note("All parts are available. The founder’s anatomy, temperament and size shape the herd’s strength, health and call.",75)
    else:note("All body parts are available for wildlife. Changes affect anatomy and movement. Temperament and combat stats stay the same." if wild_kind else "Preview any trait here. Unlock it once with DNA and keep it for every future design.",75 if wild_kind else 51)

func detail_texture(id:String):
    return Wild.plate(("part-" if id in Wild.Faces.DIETS else "detail-")+id)

func details():
    PartsPanel.show(self)

func picker(key:String,title:String,x:float,y:float,width:float):
    var p=ColorPickerButton.new()
    var source=s.brush if key=="ink" else w.draft if key=="iris" else w.draft.form
    p.color=Color(source[key])
    p.edit_alpha=false
    p.tooltip_text="Pick "+title.to_lower()+" color"
    p.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
    body.add_child(p)
    Kit.rect(p,x,y,width,34)
    Kit.tag(p,"color:"+key)
    for k in ["normal","hover","pressed","focus"]:
        p.add_theme_stylebox_override(k,Kit.box(Kit.INK,Kit.SEAM if k=="normal" else Kit.GOLD,5,1,4))
    p.picker_created.connect(func():
        p.get_picker().presets_visible=false
        p.get_picker().sampler_visible=false)
    p.pressed.connect(func():active_picker=p)
    p.color_changed.connect(func(c):
        if key!="ink":w.start()
        source[key]="#"+c.to_html(false)
        if key!="ink":s.rebuild(w.draft,true)
        else:s.overlay.queue_redraw())
    p.popup_closed.connect(func():
        active_picker=null
        if key!="ink":changed()
        else:refresh())
    Kit.text(body,title,x,y+36,width,21,13,Kit.IVORY,Kit.BOLD,1)

func paint():
    region_sliders.clear()
    preset_buttons.clear()
    choices("paintmode",["Coat","Markings","Brush"],paint_tab,{"Coat":"Colors","Brush":"Brush"},3,41)
    pin_navigation()
    if paint_tab=="Coat":
        var m=w.draft
        if rare_colors:from_album(m)
        if canopy_colors:from_canopies(m)
        if shell_colors:from_shells(m)
        heading("Natural palettes")
        var cw=floor((form_width+7)/4.)
        for i in Wild.book.naturalPalettes.size():
            var cols=Wild.book.naturalPalettes[i]
            var active=m.form.coat==cols[0] and m.form.belly==cols[1] and m.form.accent==cols[2]
            var t=btn(body,"palette:"+str(i),"",PAD+cw*(i%4),position_y+floor(i/4.)*46,cw-7,39,"plain","",active,14,Kit.FONT,PALETTES[i])
            var inner=round((cw-17)/4)
            Kit.panel(t,5,5,inner*2,29,Color(cols[0]),Kit.CLEAR,1)
            Kit.panel(t,5+inner*2,5,inner,29,Color(cols[1]),Kit.CLEAR,1)
            Kit.panel(t,5+inner*3,5,cw-17-inner*3,29,Color(cols[2]),Kit.CLEAR,1)
        position_y+=46.*ceilf(Wild.book.naturalPalettes.size()*.25)+15.
        for i in 4:
            picker(["coat","belly","accent","iris"][i],["Base","Belly","Accent","Iris"][i],PAD+cw*i,position_y,cw-7)
        position_y+=74
        heading("Pattern")
        choices("motif",Wild.book.patterns,m.form.motif,LABELS,4,35)
        range_row("patternScale")
        position_y+=12
        heading("Skin")
        choices("coat",Wild.book.coats,m.coatType,{"slick":"Amphibian","plumage":"Feathers"},3,36)
        if m.coatType in ["fur","plumage"]:range_row("furLength","Feather length" if m.coatType=="plumage" else "Fur length")
    elif paint_tab=="Markings":markings()
    else:
        var tool=s.brush
        heading("Brush",str(w.draft.marks.size())+" / "+str(Design.LIMIT_MARKS))
        choices("brush",BRUSHES.keys(),tool.brush,BRUSHES,4)
        if tool.brush!="erase":
            var cw=floor((form_width-73)/6.)
            picker("ink","Custom",PAD,position_y+5,57)
            for i in SWATCHES.size():
                var x=PAD+74+(i%6)*cw
                var y=position_y+floor(i/6.)*36
                var t=btn(body,"ink:"+SWATCHES[i],"",x,y,cw-6,32,"plain","",tool.ink==SWATCHES[i],14,Kit.BOLD,SWATCHES[i])
                Kit.panel(t,4,4,cw-14,24,Color(SWATCHES[i]),Kit.CLEAR,3)
            position_y+=86
        brush_row("size","Radius",.013,.291,.082)
        brush_row("strength","Opacity",.05,1.,.93)
        position_y+=14
        btn(body,"mirror_ink","Mirror "+("on" if tool.mirrored else "off"),PAD,position_y,form_width*.488,39,"plain","mirror",tool.mirrored)
        btn(body,"erase_all","Clear paint",PAD+form_width*.511,position_y,form_width*.489,39,"plain","delete").disabled=w.draft.marks.is_empty()
        position_y+=62
        Kit.line(body,PAD,position_y,form_width)
        position_y+=14
        heading("Painting on skin")
        note("Paint directly on the animal. A stroke follows the hide as the body moves and grows. Use Option-drag to orbit.",73)
        note("Each leg has its own surface. Lift the brush before moving to another leg or the body.",55)
        btn(body,"hold","Resume motion" if s.stopped else "Freeze pose",PAD,position_y,form_width,40,"plain","play" if s.stopped else "pause")
        position_y+=46

func markings():
    heading("Pattern")
    var motif=w.draft.form.motif
    choices("motif",Wild.book.patterns,motif,LABELS,4,33)
    var n=0
    var width=floor((form_width+5.)/3.)
    var current=Design.Markings.named(w.draft)
    heading("Distribution")
    for title in Design.Markings.PROFILES:
        var action="markstyle:"+title
        var x=PAD+width*(n%3)
        var y=position_y+floorf(n/3.)*38.
        preset_buttons[title]=btn(body,action,title,x,y,width-5.,33.,"plain","",current==title,14,Kit.BOLD,
            "Reset markings" if title=="Natural" else "Apply "+title.to_lower()+" markings")
        n+=1
    position_y+=84.
    if motif=="plain":
        note("Solid hides the repeating pattern. You can still change individual regions.",48)
    else:
        range_row("patternScale","Spacing")
        for key in ["ink","width","edge","offset","flecks"]:marking_row(key)
    position_y+=10.
    if rare_colors or w.draft.get("markings",{}).get("sheen",.0)>.0:
        marking_row("sheen")
        position_y+=6.
    if coldlight or w.draft.get("markings",{}).get("glow",.0)>.0:
        marking_row("glow")
        position_y+=6.
    heading("Regions","Dark     /     Light")
    for key in ["mask","bib","legs","tail"]:
        marking_row(key,{"mask":"Head","bib":"Front","legs":"Paws","tail":"Tail"}[key])
    note("Use the cameras to inspect each region. Tap again for the side view.",45)

func marking_label(key:String,v:float)->String:
    if Design.Markings.LIMITS[key][1]<.0 and v>.0001:return "+%d%%"%roundi(v*100)
    return "%d%%"%roundi(v*100)

func marking_row(key:String,view:String=""):
    var limits=Design.Markings.LIMITS[key]
    var val=w.draft.get("markings",{}).get(key,limits[3])
    var h=38. if view else 34.
    if view:
        btn(body,"zoneview:"+view,"",PAD,position_y+3,31.,31.,"plain","camera",false,14,Kit.BOLD,"Inspect "+limits[0].to_lower(),16)
    var margin=37. if view else .0
    Kit.text(body,limits[0],PAD+margin,position_y,121-margin,h,14,Kit.LIGHT,Kit.FONT)
    var out=Kit.text(body,marking_label(key,val),aside-87,position_y,54,h,13,Kit.GOLD,Kit.BOLD,2)
    var control=Kit.slider(body,PAD+124,position_y+(h-24)/2.,form_width-185,24,val,limits[1],limits[2],.01)
    Kit.tag(control,"marking:"+key)
    region_sliders[key]=control
    control.tooltip_text=limits[4]+"   ·   Double-click to reset"
    control.drag_started.connect(func():
        w.start()
        changing=true
        last_slide=.0)
    control.value_changed.connect(func(v):
        w.start()
        var edits=w.draft.get("markings",{}).duplicate()
        edits[key]=v
        Design.Markings.store(w.draft,edits)
        out.text=marking_label(key,v)
        s.paint_style_change()
        var selected=Design.Markings.named(w.draft)
        for name_key in preset_buttons:Kit.themed(preset_buttons[name_key],"plain",selected==name_key)
        if not changing:last_slide=.241)
    control.drag_ended.connect(func(_change):finish_slide())
    control.gui_input.connect(func(event):
        if event is InputEventMouseButton and event.double_click:
            control.value=limits[3]
            finish_slide())
    position_y+=h

func brush_row(key:String,title:String,low:float,high:float,reset:float):
    var value=s.brush[key]
    var id="brushSize" if key=="size" else "opacity"
    Kit.text(body,title,PAD,position_y,96,38,14)
    var label=Kit.text(body,readout(id,value),aside-87,position_y,54,38,13,Kit.GOLD,Kit.BOLD,2)
    var r=Kit.slider(body,PAD+102,position_y+7,form_width-163,24,value,low,high)
    Kit.tag(r,"brush:"+key)
    r.value_changed.connect(func(v):
        s.brush[key]=v
        label.text=readout(id,v)
        s.overlay.queue_redraw())
    r.gui_input.connect(func(e):
        if e is InputEventMouseButton and e.double_click:r.value=reset)
    position_y+=38

func toast(label:String):
    message=label
    snack_time=2.613
    snack.text=label
    snack.visible=true

func _process(dt:float):
    if stance_guide.active and not modal:stance_guide.update_map()
    if worker and not worker.is_alive():finish_transfer(worker.wait_to_finish())
    if modal=="gait":gait_studio.step(self,dt)
    elif modal=="voice":calls_panel.step(self,dt)
    elif modal=="variants":variations.step(dt)
    elif modal=="row":rows.step(self,dt)
    elif modal=="inherit":inherit_parts.step(self,dt)
    elif modal=="lineage":lineage_view.step(self,dt)
    if modal=="family":family_book.step(dt)
    if snack_time>0:
        snack_time-=dt
        if snack_time<=0:snack.visible=false
    if last_slide>0:
        last_slide-=dt
        if last_slide<=0:finish_slide()

func finish_slide():
    last_slide=0
    s.inspect_bite=false
    var throat_changed=s.inspect_voice and group=="Jaws"
    s.inspect_voice=false
    s.dirty=true
    changing=false
    w.commit()
    if s.editing:s.refine()
    display_stats()
    if throat_changed:refresh()

func change_held(key:String,value:float):
    w.adjust(key,value)
    update_row(key)
    s.rebuild(w.draft,true)

func update_row(key:String):
    update_flight()
    if key in ["tailSize","tailSway","caudalDepth"]:refresh_swim()
    if arrows.has(key):
        var nodes=arrows[key]
        nodes[0].set_value_no_signal(w.value(key))
        nodes[1].text=readout(key,w.value(key))

func begin_edit(kind:String,index:int):
    w.start()
    if kind=="pull" and index>=0:w.pair=index
    if kind=="shape":
        w.picked=index
        s.shape_point=s.grip.joint
        refresh()
    if kind=="fit_joint":
        w.picked=index
        fitted_joint=s.grip.joint
        refresh(true)
    if kind=="joint":
        w.pair=index>>2
        w.joint=index%4
        refresh()
    if kind in ["spine","rib"]:
        w.node=index
        refresh()
    if kind=="tune":
        w.picked=index
    if kind=="detail":
        if w.picked!=index:limb_page="Transform"
        w.picked=index
        handles=true
        select_part_page("Edit")
        refresh()
        scroll_to_selection()

func move_detail(at:Dictionary):
    if w.selected.is_empty():return
    var parent=at.get("site",{}).get("parent",-1)
    if parent>=w.picked:
        var branch=Design.Grafts.subtree(w.ornaments,w.picked)
        if parent in branch or parent>=w.ornaments.size():return
        var remap=Design.Grafts.place_last(w.ornaments,branch)
        at.site.parent=remap[parent]
        w.picked=remap[w.picked]
        s.grip.remap=remap
        s.grip.index=w.picked
        s.selected=w.picked
    if not at.get("site"):w.selected.erase("site")
    w.selected.merge(at,true)
    s.rebuild(w.draft,true)
    for k in ["d_u","d_angle"]:update_row(k)

func pick_organ(area:Dictionary):
    if modal or writing or closing or page!="Details":return
    if area.has("detail"):
        choose_region(area)
        return
    var id=Body.locate(area)
    if not id:return
    if id=="feet":w.pair=clampi(int(area.zone[-1])>>1,0,w.pair_count-1)
    show_organ(id)

func show_organ(id:String):
    organ=id
    w.picked=-1
    s.selected=-1
    select_part_page("Edit")
    refresh(true)
    cue.emit("focus")

# Turn the wheel over the selected part to grow or shrink it.
func resize_under(area:Dictionary,amount:float):
    if modal or part_page!="Edit":return
    var key=""
    if area.has("detail"):
        if area.detail.index!=w.picked:return
        key="d_size"
    elif organ and w.selected.is_empty() and Body.locate(area)==organ:key=Body.ORGANS[organ][3]
    if not key:return
    var row=w.limit(key)
    w.start()
    w.adjust(key,clampf(w.value(key)+amount*(row[2]-row[1])*.05,row[1],row[2]))
    changed()

func place_detail(kind:String,at:Dictionary={}):
    if w.ornaments.size()>=Design.MAX_DETAILS:
        toast("You can attach up to 32 parts. Remove one to add another.")
        return
    var old=Body.makes_way(self,kind,at)
    w.start()
    if old:w.draft[Body.FIELD[old]]=Body.EMPTY[old]
    w.add(kind,mirror,at)
    if old:toast("Replaced the %s   ·   Turn off Replace to add extras"%old)
    select_part_page("Edit")
    limb_page="Transform"
    shape_page="Transform"
    fitted_joint=1
    handles=true
    if kind=="membrane" and at.is_empty():wing_view()
    changed()
    scroll_to_selection()
    cue.emit("attach")

func fit_craft(index:int,at:Dictionary={}):
    var recipe=crafted.record_at(index)
    if not recipe:return
    var items=recipe.parts
    if not crafted.Store.install(w,items,at):
        toast("This design needs "+crafted.quantity(items.size())+". There are %d free slots."%(Design.MAX_DETAILS-w.ornaments.size()))
        return
    select_part_page("Edit")
    limb_page="Transform"
    shape_page="Transform"
    fitted_joint=1
    handles=true
    mirror=w.selected.mirrored
    changed()
    scroll_to_selection()
    cue.emit("attach")

func select_part_page(value:String):
    if value==part_page:return
    if page=="Details":part_scroll[part_page]=pending_scroll if pending_scroll>=0 else bar.scroll_vertical
    part_page=value

func scroll_to_selection():
    if not w.selected.is_empty():pending_scroll=0

func end_edit():
    w.commit()
    if s.editing:s.refine()
    refresh()

func changed():
    w.commit()
    if w.draft.form.back!="wings" and "membrane" not in Store.types(w.draft) and s.action=="Glide":s.preview("Idle")
    s.rebuild(w.draft)
    refresh()

func choose_region(area:Dictionary):
    if modal or writing or closing or not area:return
    if area.has("detail"):
        if area.detail.index<0 or area.detail.index>=w.ornaments.size():return
        page="Details"
        w.picked=area.detail.index
        select_part_page("Edit")
        handles=true
        limb_page="Transform"
        shape_page="Transform"
        fitted_joint=1
        s.frame_part(w.picked,true,int(area.detail.get("flip",false)))
        refresh(true)
    else:
        var key=Anatomy.region(area)
        if key.is_empty():return
        if key in ["Limbs","Paws"]:
            w.pair=clampi(int(area.zone[-1])>>1,0,w.pair_count-1)
            w.joint=3 if key=="Paws" else clampi(floori(area.get("u",0.)*3.),0,2)
        page="Anatomy"
        handles=true
        set_group(key)
    cue.emit("focus")

func set_group(new_group:String):
    group=new_group
    var focus={"Sculpt":"Side","Reshape":"Side","Jaws":"Head","Face":"Head","Head":"Head","Paws":"Paws","Tail":"Tail","Spine":"Side","Limbs":"Side","Crest":"Side"}
    s.show_angle(focus.get(group,"Whole"))
    if group=="Paws":s.frame_foot(w.pair)
    if group=="Crest" and w.draft.form.back=="wings":wing_view()
    if group in ["Reshape","Sculpt","Overview"]:handles=false
    else:handles=true
    if group in ["Spine","Limbs","Reshape"]:
        if s.action!="Idle":s.preview("Idle")
    refresh(true)

func set_page(p:String):
    scrolled[page]=pending_scroll if pending_scroll>=0 else bar.scroll_vertical
    page="Details" if p=="Parts" else p
    if page=="Traits":
        s.show_angle({"mouth":"Head","crown":"Head","feet":"Paws","tail":"Tail"}.get(slot,"Whole"))
    elif page=="Anatomy":
        set_group(group)
    else:s.show_angle("Whole")
    refresh(true)
    pending_scroll=0 if page=="Anatomy" and group=="Overview" else scrolled.get(page,0)


const Files=preload("res://ui/files.gd")

func voice_scale()->float:
    var scale_for_voice=1.+.029*(w.rank-1)
    if habitat.on:scale_for_voice=habitat.C.METERS[w.state.habits.scale]
    elif wild_kind:scale_for_voice=Stock.entry(wild_kind).get("size",1.)
    return scale_for_voice

func listen_to(g:Dictionary,age=1.):
    var note=Design.Calls.character(g,voice_scale()*maxf(.733,age),.5,clampf((1.-age)*1.69,.0,1.))
    s.preview("Call")
    s.sounding=note
    hear.emit(note)

func act(action:String):
    if closing or writing:return
    var tokens=action.split(":",true,1)
    var key=tokens[0]
    var value=tokens[1] if tokens.size()>1 else ""
    var index=int(value)
    if name_edit.has_focus():name_edit.release_focus()
    if last_slide>0:finish_slide()
    if key in ["save","export","export_glb","apply","take_photo","view"] and (s.direct.waiting or s.adjusting() or s.pending):s.resolve_surface()
    if show_angles and key not in ["views","zoomOut","zoomIn","spin"]:
        show_angles=false
        camera_bar()
    if not s.dragging.is_empty():s.finish()
    if key in ["back","cancel_modal","revert","undo","reset","discard","remove"] or action=="group:Overview":
        cue.emit("back")
    elif key in ["page","group","part_page","category","slot","paint_tab","action","view"]:
        cue.emit("focus")
    elif key not in ["zoomIn","zoomOut","prev","next","picked","hold","spin","part","detail"]:
        cue.emit("tap")
    match key:
        "balance":
            if page!="Anatomy" or group!="Limbs":
                stance_guide.shown=true
                group="Limbs"
                set_page("Anatomy")
            else:
                stance_guide.shown=not stance_guide.shown
                refresh(true)
            if stance_guide.shown:
                s.show_angle("Side")
                s.preview("Idle")
                s.resolve_surface()
                stance_guide.update_map(true)
        "fit_stance":
            var steady=stance_guide.load_line.fit(w.draft)
            if steady==w.draft:
                toast("No closer fit within the reach of these feet")
                return
            w.start()
            w.draft.joints=steady.joints.duplicate(true)
            w.commit()
            s.rebuild(w.draft,false,true)
            refresh()
        "locomotion":gait_studio.open(self)
        "gaitlab":gait_studio.handle(self,value)
        "calls":calls_panel.open(self)
        "voice":calls_panel.handle(self,value)
        "test_field":
            if testable and not modal:
                s.resolve_surface()
                field_test.emit()
        "back":
            if w.is_dirty and (not gift_draft or not gift_draft.recursive_equal(w.state,32)):confirm()
            else:leave_editor(false)
        "cancel_modal":dismiss()
        "herd":
            if wild_kind and wild_kind!=Stock.Epic.ID:family_book.open(self)
        "family":
            if modal=="family":family_book.act(self,value)
        "ridge_style":
            var toggle=not w.draft.get(value,false)
            w.style_epic(value,toggle)
            s.show_angle("Head" if value=="ridgeBill" else "Whole")
            s.preview("Bite" if value=="ridgeBill" else "Walk")
            changed()
        "ecology":
            if habitat.on:habitat.show(self)
        "territory":
            if modal=="ecology" and habitat.on:habitat.act(self,value)
        "restore_species":
            if not wild_kind or habitat.on:return
            var native=Stock.entry(wild_kind)
            w.restore_population({"name":native.name,"model":native.look})
            s.show_angle("Whole")
            changed()
            toast("Original form   ·   Update species to restore the wild population")
        "open_moves":moves.open(self)
        "move":moves.switch(self,value)
        "browse_forms":lineups.open(self)
        "borrow":
            if not modal:inherit_parts.open(self)
        "repeat_part":rows.open(self)
        "row":rows.action(self,value)
        "inherit":inherit_parts.change(self,value)
        "origins":
            if not modal:lineage_view.open(self)
        "lineage":lineage_view.change(self,value)
        "forms":lineups.switch(self,value)
        "discard":leave_editor(false)
        "apply":
            if w.restriction:toast(w.restriction)
            else:leave_editor(true)
        "library":
            lib_scroll=0
            show_library()
        "save":await save_copy()
        "export":
            var a=w.current_record() if value.is_empty() else w.versions[index]
            file_dialog=Files.choose(self,"json",true,"Export creature",a.name,export_design.bind(a))
        "export_glb":
            if worker:return
            var a=w.current_record().duplicate(true)
            file_dialog=Files.choose(self,"glb",true,"Export animated creature",Design.label(a.name),export_rig.bind(a))
        "import":
            file_dialog=Files.choose(self,"json",false,"Import a creature","",import_design,"",true)
        "load":
            load_creature(w.versions[index])
        "delete":confirm(index)
        "return":show_library()
        "delete_yes":
            if not w.delete_design(index):toast("Couldn't remove this design")
            show_library()
        "reset":
            w.restore_population(w.original)
            changed()
        "variants":variations.open(self)
        "vary":variations.switch(self,value)
        "randomize":
            w.randomize_design()
            s.show_angle("Whole")
            changed()
        "undo","redo":
            var was_empty=w.ornaments.is_empty()
            w.undo(key=="redo")
            if page=="Details" and was_empty and not w.ornaments.is_empty():
                select_part_page("Edit")
            changed()
            if page=="Details" and was_empty:scroll_to_selection()
        "revert":
            w.revert_locked()
            changed()
        "focus_part":
            s.frame_part(w.picked)
            refresh()
        "light":
            s.change_light()
            camera_bar()
            if camera_tools.size.x<731.:toast(s.LAMPS[s.lamp][0]+" light")
        "zoomIn":s.zoom_by(.172)
        "zoomOut":s.zoom_by(-.172)
        "home","view":
            s.show_angle(value if value else "Whole")
            if page=="Anatomy" and group=="Paws":refresh()
            else:camera_bar()
        "spin":
            s.spin=not s.spin
            camera_bar()
        "clean_studio":toggle_studio(not studio_only)
        "views":
            show_angles=not show_angles
            camera_bar()
        "hold":
            s.stopped=not s.stopped
            s.dirty=true
            if s.modeling or (page=="Paint" and paint_tab=="Brush"):refresh()
            else:camera_bar()
        "action":
            s.preview(value)
            if value=="Bite":cue.emit("bite")
            if value=="Call":listen_to(w.draft)
            if s.modeling or (page=="Paint" and paint_tab=="Brush"):refresh()
            else:camera_bar()
        "page":
            if value=="Anatomy" and page=="Anatomy":group="Overview"
            set_page(value)
        "plan":
            w.choose_plan(index)
            s.show_angle("Whole")
            changed()
        "select_frame":set_group("Frame")
        "group":set_group(value)
        "clay":s.clay.action(self,value)
        "pull":
            if value in ["move","grow"]:
                s.direct.mode=value
                refresh()
        "handles":
            if s.limb_page=="Tip":
                act("limb_page:Joints")
                return
            handles=not handles
            refresh()
        "pair","joint":
            if key=="pair":w.pair=clampi(index,0,w.pair_count-1)
            else:w.joint=clampi(index,0,3)
            if group=="Paws":s.frame_foot(w.pair)
            else:handles=true
            refresh()
        "sole","digits","nails":
            w.foot_style(key,value)
            changed()
        "foot_view":
            if s.focus=="Foot":s.show_angle("Whole")
            else:s.frame_foot(w.pair)
            refresh()
        "edit_joints":
            w.joint=3
            set_group("Limbs")
            pending_scroll=114
        "mode":
            w.limb_mode(value)
            handles=true
            changed()
            if group=="Paws":
                s.frame_foot(w.pair)
                refresh()
        "reset_pair":
            w.reset_pair()
            changed()
        "node":
            w.node=index
            handles=true
            refresh()
        "reset_node":
            w.reset_rib()
            changed()
        "insert_node":
            handles=true
            if w.insert_rib():changed()
            else:toast("Up to %d spine joints"%Design.Spine.MAX_COUNT)
        "remove_node":
            if w.remove_rib():changed()
            else:toast("Keep both ends and at least one middle joint")
        "sculpt_wings":
            group="Crest"
            scrolled["Anatomy"]=0
            set_page("Anatomy")
        "customize_jaws":
            group="Jaws"
            scrolled["Anatomy"]=0
            set_page("Anatomy")
        "throat_view":
            s.show_angle("Throat")
            listen_to(w.draft)
        "dewlap":
            var h=preload("res://actors/larynx.gd")
            if value not in h.PROFILES:return
            w.start()
            for j in 3:w.adjust(h.KEYS[j],h.PROFILES[value][j])
            changed()
            s.show_angle("Throat")
            listen_to(w.draft)
        "mouths":
            slot="mouth"
            scrolled["Traits"]=0
            set_page("Traits")
        "gait":
            w.start()
            w.draft.gait=value
            s.preview("Walk")
            changed()
        "caudal":
            w.tail_profile(value)
            changed()
        "flightSurface","membraneType":
            var graft=key=="membraneType"
            if graft and w.selected.get("type")!="membrane":return
            var options=Wild.Wings.Patagium.GRAFTS if graft else Wild.Wings.Patagium.SURFACES
            if value not in options:return
            w.start()
            if graft:w.selected.membraneType=value
            else:w.draft.flightSurface=value
            wing_view()
            changed()
        "dorsum","sensors":
            var forms=Design.Integument.SCALES if key=="dorsum" else Design.Integument.CROWNS
            if value not in forms:return
            w.start()
            w.draft[key]=value
            if key=="dorsum" and value!="bare":
                if w.draft.quills<=.054:w.draft.quills=.821
                if w.draft.maneDensity<=.034:w.draft.maneDensity=.978
            s.show_angle("Head" if key=="sensors" else "Side")
            changed()
        "posture","pupil","earType","nose","cranium","vision","wingProfile","wingTips":
            w.start()
            w.draft[key]=value
            changed()
        "slot":
            slot=value
            s.show_angle({"mouth":"Head","crown":"Head","feet":"Paws","tail":"Tail"}.get(slot,"Whole"))
            refresh(true)
        "part":
            w.equip(slot,value)
            if value=="wings":wing_view()
            if slot=="mouth":s.preview("Bite")
            cue.emit("attach")
            changed()
            if slot=="back":pending_scroll=0
        "cost":review()
        "craft":
            if page=="Details":crafted.open(self)
        "craft_rename","craft_remove":
            if page=="Details" and index>=0:crafted.open(self,index,key=="craft_remove")
        "keep_craft","discard_craft":crafted.finish(self,key=="discard_craft")
        "place_craft":fit_craft(index)
        "craft_source":crafted.switch(self,value)
        "craft_next":crafted.choose(self,"",index)
        "craft_donor":crafted.choose(self,value,0)
        "branch_copy":
            if crafted.Store.duplicate_tree(w):
                changed()
                scroll_to_selection()
            else:toast("There’s no room for the whole group. Remove a part first.")
        "part_page":
            select_part_page(value)
            refresh(true)
            pending_scroll=part_scroll.get(value,0)
        "category":
            category=value
            refresh(true)
        "pair_new":
            mirror=not mirror
            refresh()
        "shape_page":
            if w.selected.get("type") not in Design.Shape.SPANS:return
            shape_page=value
            s.sculpting=value=="Shape"
            handles=true
            if s.sculpting:s.frame_part(w.picked,true)
            elif s.focus=="Attachment":s.frame_part(w.picked,true)
            refresh(true)
        "section":
            s.shape_point=clampi(index,1,2)
            handles=true
            refresh()
        "contour":
            if w.selected.get("type") not in Design.Shape.SPANS:return
            w.start()
            Design.Shape.preset(w.selected,value)
            changed()
        "reset_contour":
            if w.selected.get("type") not in Design.Shape.SPANS:return
            w.start()
            Design.Shape.preset(w.selected,"")
            w.selected.width=1.
            w.selected.stretch=1.
            w.selected.depth=1.
            changed()
        "limb_page":
            if w.selected.get("type") not in Store.MOVING_LIMBS:return
            limb_page=value
            handles=true
            s.limb_page=value
            if limb_page!="Transform" or s.focus=="Attachment":s.frame_part(w.picked,true)
            refresh(true)
        "fit_joint":
            fitted_joint=clampi(index,1,3)
            handles=true
            refresh(true)
        "reset_fit":
            w.reset_fitted_joint(fitted_joint)
            changed()
        "f_sole","f_digits","f_nails":
            w.foot_style(key.trim_prefix("f_"),value,true)
            changed()
        "flip","plant":
            w.start()
            w.selected[key]=not w.selected[key]
            changed()
            if key=="plant" and s.focus=="Attachment":s.frame_part(w.picked,true)
        "part_reset":
            w.reset_part()
            changed()
        "detach":
            w.picked=index
            w.remove()
            changed()
        "detail":place_detail(value)
        "organ":drop_organ(value,{})
        "organ_pick":show_organ(value)
        "organ_pair":
            w.pair=clampi(index,0,w.pair_count-1)
            refresh()
        "organ_mode":
            w.limb_mode(value)
            changed()
        "organ_remove","organ_restore","organ_off","organ_on":
            var id=value if value else organ
            if key in ["organ_remove","organ_off"]:Body.remove(self,id)
            else:Body.restore(self,id)
            changed()
        "organ_detail":
            handles=true
            group={"mouth":"Jaws","eyes":"Face","ears":"Face","nose":"Face","crown":"Crest","back":"Crest","feet":"Paws","tail":"Tail","tip":"Tail"}[organ]
            set_page("Anatomy")
        "swap_parts":
            swap_parts=not swap_parts
            refresh()
        "prev","next","picked":
            limb_page="Transform"
            shape_page="Transform"
            fitted_joint=1
            select_part_page("Edit")
            handles=true
            w.picked=index if key=="picked" else posmod(w.picked+(1 if key=="next" else -1),w.ornaments.size())
            refresh()
            scroll_to_selection()
        "copy":
            if w.copy():
                changed()
                scroll_to_selection()
            else:toast("There’s room for 32 parts on each animal.")
        "remove":
            if shape_page=="Shape":s.show_angle("Whole")
            shape_page="Transform"
            w.remove()
            if w.ornaments.is_empty():select_part_page("Shop")
            changed()
            if part_page=="Shop":pending_scroll=part_scroll.get("Shop",0)
        "mirror":
            mirror=not (mirror if w.selected.is_empty() else w.selected.mirrored)
            if not w.selected.is_empty():
                w.start()
                w.selected.mirrored=mirror
                changed()
            else:refresh()
        "tone","zone":
            if not w.selected.is_empty():
                w.start()
                if key=="tone":
                    w.selected["eyeTone" if w.selected.type in Design.EYE_PARTS else "tone"]=value
                    w.selected.tint=""
                else:
                    w.selected.zone=value
                    w.selected.erase("site")
                changed()
        "paintmode":
            paint_tab=value
            refresh(true)
        "sighting":
            if value in rare_colors and value in Albums.MOMENTS:
                w.start()
                Albums.finish(w.draft,value)
                changed()
                toast(Albums.MOMENTS[value].paint+"   ·   Iridescence")
        "treetop":
            if value in canopy_colors and AirGifts.GROVES.has(value):
                var gift=AirGifts.GROVES[value]
                w.start()
                Wild.style(w.draft,gift[4])
                changed()
                toast(gift[3]+"   ·   Coat colors")
        "valve":
            if value in shell_colors:
                w.start()
                Shells.apply(w.draft,value)
                changed()
                toast(Shells.SITES[value][2]+"   ·   Coat and markings")
        "palette":
            w.start()
            Wild.style(w.draft,Wild.book.naturalPalettes[index])
            changed()
        "motif":
            w.start()
            w.draft.form.motif=value
            changed()
        "zoneview":
            s.show_angle(value if s.focus!=value else "Side")
            s.dirty=true
        "markstyle":
            if not value in Design.Markings.PROFILES:return
            w.start()
            Design.Markings.store(w.draft,Design.Markings.PROFILES[value])
            w.commit()
            s.paint_style_change()
            refresh()
        "coat":
            w.start()
            w.draft.coatType=value
            changed()
        "brush":
            if value=="scar" and s.brush.brush!="scar":s.brush.ink="#905e49"
            s.brush.brush=value
            refresh()
        "ink":
            s.brush.ink=value
            refresh()
        "mirror_ink":
            s.brush.mirrored=not s.brush.mirrored
            refresh()
        "erase_all":
            w.start()
            w.draft.marks.clear()
            changed()

func load_creature(snapshot:Dictionary):
    w.load_model(snapshot)
    dismiss()
    s.show_angle("Whole")
    changed()
    toast("Loaded "+w.moniker+"   ·   Apply to take this animal into the wild")

func export_design(path:String,snapshot:Dictionary):
    dismiss()
    var data={"format":"Bloomwild","version":1,"model":snapshot.model,"name":snapshot.name}
    toast("Saved "+path.get_file() if Design.write_json(path,data) else "Couldn't write to "+path.get_file())

func export_rig(path:String,snapshot:Dictionary):
    if worker:return
    dismiss()
    file_target=path.get_file()
    exporting=GLB.new()
    var model=Design.clean(snapshot.model)
    var strokes=Coat.new()
    if model.marks:strokes.update(model.marks)
    var hide=load("res://assets/materials/dermis.png").get_image()
    var tile=load("res://assets/materials/coat_relief.png").get_image()
    if hide.is_compressed():hide.decompress()
    if tile.is_compressed():tile.decompress()
    # Take a private copy. The user can keep sculpting while the file is written.
    var build=exporting.write.bind(path,Design.label(snapshot.name),model,strokes.canvas,hide,tile)
    toast("Exporting "+file_target+"   ·   You can keep editing")
    snack_time=300.
    worker=Thread.new()
    if worker.start(build,Thread.PRIORITY_LOW)!=OK:
        worker=null
        finish_transfer(build.call())

func finish_transfer(ok):
    worker=null
    if ok:
        toast("Saved "+file_target+"   ·   Animated GLB")
        cue.emit("saved")
    else:toast(exporting.error if exporting.error else "Couldn’t export "+file_target)
    snack_time=5.
    exporting=null

func import_design(path:String):
    var a=Design.design_from(path)
    if a.is_empty():
        dismiss()
        toast("Choose a Bloomwild design, animated GLB or save file.")
        return
    load_creature(a)

# Saving is independent of the zoom, paint overlays and asynchronous
# sizing of the live editor. The recipe and photo are a single snapshot.
func save_copy():
    var record=w.current_record().duplicate(true)
    writing=true
    var preview=""
    if DisplayServer.get_name()!="headless" and w.versions.size()<Design.MAX_DESIGNS:
        var result=await photograph(record.model,false)
        preview=result.get("preview","")
    writing=false
    if w.save_design(preview,record):
        toast("Saved "+Design.label(record.name)+" to Designs")
        cue.emit("saved")
    else:toast("Couldn't save the design. Check free space or remove an older design.")

func photograph(recipe:Dictionary,include_face:bool)->Dictionary:
    var shots={}
    var specimen=preload("res://ui/specimen.gd").new()
    add_child(specimen)
    var mesh=s.samples.recall(recipe)
    if not mesh:mesh=Desk.Sculpt.new().run(Design.clean(recipe),Desk.Sculpt.HIGH)
    for key in (["preview","face"] if include_face else ["preview"]):
        var close=key=="face"
        specimen.size=Vector2i(288,288) if close else Vector2i(564,356)
        specimen.show_model(mesh,close,-1.061 if close else -1.241,.126)
        await RenderingServer.frame_post_draw
        var shot=specimen.get_texture().get_image()
        if shot:
            shot.resize(192 if close else 376,192 if close else 237,Image.INTERPOLATE_LANCZOS)
            var data=shot.save_webp_to_buffer(true,.893)
            if data.size()>=108740:data=shot.save_webp_to_buffer(true,.692)
            if data.size()<108740:shots[key]="RIFF_"+Marshalls.raw_to_base64(data)
    specimen.queue_free()
    return shots

func journal_model()->Dictionary:
    var index=Stock.Lineage.representative(w.family,family_book.samples) if wild_kind!=Stock.Epic.ID else 0
    return Stock.Lineage.member(w.founder,w.family,index)

func leave_editor(apply:bool):
    if closing:return
    if apply and not w.restriction.is_empty():return
    closing=true
    if wild_kind and apply:
        revert_species=not habitat.on and JSON.stringify(Design.clean(w.founder))==JSON.stringify(Design.clean(Stock.entry(wild_kind).look))
        if (not revert_species or w.family) and DisplayServer.get_name()!="headless":
            portraits=await photograph(journal_model(),true)
    leave.emit(apply,w.founder.duplicate(true),Design.label(w.moniker))

func dismiss():
    if modal=="gait":gait_studio.close(self)
    if modal=="voice":calls_panel.close(self)
    if modal=="row":rows.close(self)
    if modal=="inherit":inherit_parts.close(self)
    if modal=="lineage":lineage_view.close(self)
    if modal=="variants":variations.close()
    if modal=="family":family_book.close()
    Kit.clear(overlay)
    modal=""
    s.visible=true
    s.dirty=true

func modal_frame(width:float,height:float)->Control:
    Kit.clear(overlay)
    var shade=Kit.panel(overlay,0,0,size.x,size.y,Color("010406b3"),Kit.CLEAR,0,false,false)
    Kit.fill(shade)
    var frame=Kit.panel(overlay,(size.x-width)/2.,(size.y-height)/2.,width,height,Kit.WALL,Kit.SEAM,21,true,false)
    return frame

func confirm(index:int=-1):
    modal="confirm"
    var window=modal_frame(504.,224.)
    confirm_panel=window
    var deleting=index>=0
    var title="Delete design?" if deleting else "Discard your changes?"
    var msg="Remove the saved copy of "+w.versions[index].name+" from your designs? This can't be undone." if deleting else "Your animal will keep its current form. Any designs you saved will stay in your library."
    if wild_kind and not deleting:msg="The wild population will keep its current form. Any designs you saved will stay in your library."
    if habitat.on and habitat.starting and not deleting:msg="No new herd will appear. Any designs you saved will stay in your library."
    Kit.text(window,title,29,21,447,43,23,Kit.IVORY,Kit.TITLE)
    Kit.text(window,msg,29,64,445,66,16,Kit.MUTED,Kit.FONT,0,true)
    btn(window,"return" if deleting else "cancel_modal","Cancel" if deleting else "Keep editing",116,153,181,45)
    btn(window,"delete_yes:"+str(index) if deleting else "discard","Delete" if deleting else "Discard",311,153,163,45,"danger")

func show_library():
    modal="library"
    var height=minf(size.y-132.,716.)
    var frame=modal_frame(854.,height)
    Kit.text(frame,"Creature designs",31,18,561,53,28,Kit.IVORY,Kit.TITLE)
    Kit.text(frame,"Stored on this computer   ·   "+str(w.versions.size())+" / 32",32,68,473,26,15,Kit.MUTED)
    btn(frame,"cancel_modal","",787,24,40,40,"circle","close")
    Kit.line(frame,0,112,frame.size.x)
    var list=Kit.scrollbar(frame,22,128,812,height-218)
    var box=Kit.group(list)
    list.get_v_scroll_bar().value_changed.connect(func(amount):lib_scroll=int(amount))
    box.custom_minimum_size=Vector2(791,maxf(height-220,161*w.versions.size()))
    if w.versions.is_empty():
        var y=(height-380)/2.
        Kit.icon(box,"library",365,y,62,Kit.GOLD)
        Kit.text(box,"Keep your favorite forms",8,y+82,774,34,23,Kit.IVORY,Kit.TITLE,1)
        Kit.text(box,"Choose Save design in the builder to keep a copy here.",8,y+127,774,28,16,Kit.MUTED,Kit.FONT,1)
    else:
        for i in w.versions.size():
            var a=w.versions[i]
            var tile=btn(box,"load:"+str(i),"",8,161*i,780,148,"tile")
            var img=Image.new()
            var texture=Wild.plate("plan"+str(Wild.book.postureNames.keys().find(a.model.posture)))
            if a.preview and img.load_webp_from_buffer(Marshalls.base64_to_raw(a.preview.substr(5)))==OK:
                texture=ImageTexture.create_from_image(img)
            Kit.image(tile,texture,9,8,213,132)
            Kit.text(tile,a.name,245,14,411,42,24,Kit.IVORY,Kit.TITLE)
            Kit.text(tile,Wild.book.postureNames[a.model.posture]+"   ·   "+LABELS[a.model.form.motif]+"   ·   "+a.model.coatType.capitalize(),245,58,408,30,15,Kit.MUTED)
            var form=a.model.form
            for j in 3:Kit.panel(tile,246+42*j,102,36,16,Color([form.coat,form.belly,form.accent][j]),Kit.CLEAR,2)
            btn(tile,"load:"+str(i),"Load",610,25,139,43,"primary","upload")
            btn(tile,"export:"+str(i),"",611,78,65,40,"plain","download",false,14,Kit.BOLD,"Export this design")
            btn(tile,"delete:"+str(i),"",685,78,64,40,"plain","delete",false,14,Kit.BOLD,"Remove this design")
    list.set_deferred("scroll_vertical",lib_scroll)
    Kit.line(frame,0,height-80,frame.size.x)
    btn(frame,"import","Import file",29,height-61,154,43,"plain","loadFile")
    btn(frame,"export","Export design",193,height-61,196,43,"plain","saveFile",false,15,Kit.BOLD,"Save an editable JSON design")
    btn(frame,"export_glb","Export animated GLB",399,height-61,255,43,"plain","bone",false,15,Kit.BOLD,"Take the current animal into Blender with its skin, skeleton and motion")
    btn(frame,"cancel_modal","Done",664,height-61,158,43,"primary","check")

func grab_tile(tile:Tile,at:Vector2):
    release_tile()
    picked_tile=tile
    held_at=at
    carried_area={}

func move_tile(pos:Vector2):
    if not picked_tile.carried:
        if pos.distance_to(held_at)<7:return
        picked_tile.carried=true
        carried_tag=Kit.panel(self,0,0,187,44,Color("132529ee"),Color("b6aa7d99"),9,true)
        if picked_tile.get_meta("tex"):Kit.image(carried_tag,picked_tile.get_meta("tex"),4,3,40,38)
        if picked_tile.organ:s.hold_pose()
        carried_label=Kit.text(carried_tag,"",47,1,137,42,13,Kit.GOLD,Kit.BOLD)
    if picked_tile.organ:
        carry_organ(pos)
        return
    var array=picked_tile.assembly
    var room=w.ornaments.size()+maxi(1,array.size())<=Design.MAX_DETAILS
    if room:s.drag_preview(picked_tile.component,pos-s.global_position,mirror,array)
    carried_tag.position=Vector2(minf(size.x-194.,pos.x+24),minf(size.y-51.,pos.y+26))
    var valid=room and not s.drop_data.is_empty()
    var paired=array[0].mirrored if array else mirror
    carried_label.text=(Design.Grafts.name(s.drop_data,w.draft,Store.anatomy_zones(w.draft))+("  × 2" if paired else "")) if valid else "Drop on body"
    if not room:carried_label.text="Not enough slots"
    carried_label.add_theme_color_override("font_color",Kit.GREEN if valid else Kit.GOLD)

# An inherited part goes where that organ belongs. A second set of jaws can
# still be planted away from the face.
func carry_organ(pos:Vector2):
    var id=picked_tile.component.get_slice(":",0)
    var value=picked_tile.component.get_slice(":",1)
    var local=pos-s.global_position
    var area=s.hit(local,"inspect")
    var extra=id=="mouth" and value in Wild.Faces.DIETS and area and not area.has("detail") and area.zone!="head"
    if extra:s.drag_preview(value,local,mirror)
    else:s.hide_preview()
    s.target_organ=area if area and not extra else {}
    s.cursor=local
    s.overlay.queue_redraw()
    carried_area={"extra":s.drop_data} if extra and s.drop_data else area if not extra else {}
    carried_tag.position=Vector2(minf(size.x-194.,pos.x+24),minf(size.y-51.,pos.y+26))
    var name="foot" if id in ["sole","feet"] else Body.ORGANS[id][0].to_lower()
    carried_label.text="Drop on body" if not carried_area else "Add extra mouth" if extra else "Replace "+name
    carried_label.add_theme_color_override("font_color",Kit.GREEN if carried_area else Kit.GOLD)

func drop_organ(component:String,area:Dictionary):
    var id=component.get_slice(":",0)
    var value=component.get_slice(":",1)
    if area.has("extra"):
        place_detail(value,area.extra)
        return
    var pair=-1
    if id=="sole" and str(area.get("zone","")).left(3) in ["foo","leg"]:pair=clampi(int(area.zone[-1])>>1,0,w.pair_count-1)
    if pair>=0:w.pair=pair
    Body.swap(self,id,value,pair)
    organ="feet" if id=="sole" else id
    w.picked=-1
    if id=="mouth":s.preview("Bite")
    cue.emit("attach")
    changed()

func release_tile(place:bool=false):
    if is_instance_valid(picked_tile) and picked_tile.organ:
        if is_instance_valid(carried_tag):
            carried_tag.visible=false
            carried_tag.queue_free()
            carried_tag=null
            s.end_preview()
            s.release_hold()
        var component=picked_tile.component
        picked_tile=null
        if place and carried_area:drop_organ(component,carried_area.duplicate(true))
        return
    if is_instance_valid(carried_tag):
        carried_tag.visible=false
        carried_tag.queue_free()
        carried_tag=null
    var at=s.drop_data
    var kind=s.drag_type
    var saved=picked_tile.record if is_instance_valid(picked_tile) else -1
    s.end_preview()
    picked_tile=null
    if place and kind and at:
        if saved>=0:fit_craft(saved,at)
        else:place_detail(kind,at)

func _exit_tree():
    if worker:
        worker.wait_to_finish()
        worker=null
        exporting=null
    family_book.close()

func _notification(what:int):
    if what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(picked_tile):
        picked_tile.carried=true
        release_tile()

func _input(event:InputEvent):
    if closing or writing:return
    if not is_visible_in_tree() or not w or closing:return
    if not modal and not studio_only and not show_angles and not is_instance_valid(picked_tile):
        var step=.0
        if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
            step=event.factor*(-1. if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.)
        elif event is InputEventPanGesture:step=event.delta.y
        if step and navigation.get_global_rect().has_point(event.position):
            bar.scroll_vertical+=roundi(step*bar.size.y*.125)
            get_viewport().set_input_as_handled()
            return
    if is_instance_valid(picked_tile):
        if event is InputEventMouseMotion:
            if event.button_mask & MOUSE_BUTTON_MASK_LEFT:move_tile(event.position)
            else:release_tile()
            return
        elif event is InputEventMouseButton and not event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
            var moved=picked_tile.carried
            if moved:move_tile(event.position)
            release_tile(moved)
            return
        elif event is InputEventKey and event.pressed:
            if event.keycode==KEY_ESCAPE:
                picked_tile.carried=true
                release_tile()
            get_viewport().set_input_as_handled()
            return
    if not event is InputEventKey or not event.pressed or event.echo:return
    if is_instance_valid(file_dialog):return
    if is_instance_valid(active_picker) and active_picker.get_popup().visible:return
    var code=event.keycode
    var cmd=event.is_command_or_control_pressed()
    if name_edit.has_focus():
        if code in [KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE]:
            name_edit.release_focus()
            get_viewport().set_input_as_handled()
        return
    if modal:
        if modal=="craft" and code in [KEY_ENTER,KEY_KP_ENTER]:
            act("keep_craft")
            get_viewport().set_input_as_handled()
            return
        if modal=="gait":
            if code==KEY_ESCAPE:act("gaitlab:cancel")
            elif code==KEY_SPACE:act("gaitlab:play")
            elif code==KEY_LEFT:act("gaitlab:back")
            elif code==KEY_RIGHT:act("gaitlab:forward")
            elif code==KEY_G:act("gaitlab:bones")
            elif code==KEY_P:act("gaitlab:paths")
            elif code in [KEY_ENTER,KEY_KP_ENTER]:act("gaitlab:apply")
            else:return
            get_viewport().set_input_as_handled()
            return
        if modal=="voice":
            if code==KEY_ESCAPE:act("voice:cancel")
            elif code==KEY_SPACE:act("voice:play")
            elif code==KEY_ENTER:act("voice:apply")
            elif code==KEY_F:act("voice:toggle")
            elif calls_panel.wild and code in [KEY_DOWN,KEY_RIGHT]:act("voice:next")
            elif calls_panel.wild and code in [KEY_UP,KEY_LEFT]:act("voice:prev")
            elif calls_panel.wild and code==KEY_M:act("voice:match")
            elif calls_panel.wild and code==KEY_R:act("voice:repeat")
            else:return
            get_viewport().set_input_as_handled()
            return
        if modal=="lineage":
            if code==KEY_ESCAPE:act("lineage:leave")
            elif code==KEY_SPACE:act("lineage:pause")
            elif code in [KEY_LEFT,KEY_UP]:act("lineage:prior")
            elif code in [KEY_RIGHT,KEY_DOWN]:act("lineage:next")
            elif code==KEY_G:act("lineage:bones")
            else:return
            get_viewport().set_input_as_handled()
            return
        if modal=="row":
            if code==KEY_SPACE:act("row:pause")
            elif code==KEY_ESCAPE:act("cancel_modal")
            elif code in [KEY_ENTER,KEY_KP_ENTER]:act("row:keep")
            elif code==KEY_H:act("row:guides")
            elif code==KEY_TAB:act("row:preview" if rows.comparing else "row:before")
            else:return
            get_viewport().set_input_as_handled()
            return
        if modal=="inherit":
            if code==KEY_SPACE and not inherit_parts.selecting:act("inherit:pause")
            elif code==KEY_ESCAPE:
                if inherit_parts.selecting:act("inherit:return")
                else:dismiss()
            else:return
            get_viewport().set_input_as_handled()
            return
        if code==KEY_ESCAPE:
            dismiss()
            get_viewport().set_input_as_handled()
        return
    var command=""
    if studio_only:
        if code in [KEY_TAB,KEY_ESCAPE]:act("clean_studio")
        elif code==KEY_SPACE:act("hold")
        elif code==KEY_C:act("home")
        elif code==KEY_R:act("spin")
        else:return
        get_viewport().set_input_as_handled()
        return
    if code==KEY_TAB:command="clean_studio"
    if code==KEY_ESCAPE:command="views" if show_angles else "back"
    if code==KEY_S and cmd:command="save"
    if code==KEY_Z and cmd:command="redo" if event.shift_pressed else "undo"
    if code==KEY_Y and cmd:command="redo"
    if page=="Details" and w.selected.is_empty() and organ and part_page=="Edit" and code in [KEY_BACKSPACE,KEY_DELETE] and Body.can_remove(organ):command="organ_remove"
    if page=="Details" and not w.selected.is_empty():
        if code in [KEY_BACKSPACE,KEY_DELETE]:command="remove"
        if code==KEY_D and cmd:command="copy"
        if code==KEY_F and not cmd:command="focus_part"
    if page=="Anatomy" and group=="Spine" and not s.dragging:
        if code in [KEY_BACKSPACE,KEY_DELETE]:command="remove_node"
        if code==KEY_D and cmd:command="insert_node"
    if page=="Anatomy" and not s.dragging and not cmd:
        if code==KEY_R:command="group:Overview" if s.pulling else "group:Reshape"
        if code==KEY_S:command="group:Overview" if s.modeling else "group:Sculpt"
        if s.modeling and code==KEY_BRACKETLEFT:command="clay:smaller"
        if s.modeling and code==KEY_BRACKETRIGHT:command="clay:larger"
    if code==KEY_SPACE:command="hold"
    if code==KEY_L and not cmd:command="locomotion"
    if code==KEY_B and not cmd:command="balance"
    if code==KEY_T and not cmd:command="test_field"
    if code==KEY_Y and not cmd:command="calls"
    if code==KEY_I and not cmd:command="borrow"
    if code==KEY_G and not cmd:command="origins"
    if code==KEY_X and not cmd:command="open_moves"
    if code==KEY_ENTER and cmd:command="apply"
    if command:
        act(command)
        get_viewport().set_input_as_handled()


func review():
    modal="review"
    var h=minf(size.y-118.,281+w.pending.size()*56)
    var frame=modal_frame(539.,h)
    Kit.text(frame,"Your adaptations",26,18,460,45,25,Kit.IVORY,Kit.TITLE)
    btn(frame,"cancel_modal","",471,20,41,41,"circle","close")
    Kit.text(frame,"Pay once per type. Extra copies are free.",28,65,480,30,15,Kit.MUTED)
    var list=Kit.scrollbar(frame,20,108,499,h-258)
    var field=Kit.group(list)
    field.custom_minimum_size=Vector2(480,w.pending.size()*56)
    var i=0
    for k in w.pending:
        var d=Wild.book.parts[k]
        var cost=w.cost_of(k)
        var locked=d.level>w.rank
        var icon="detail-"+k.trim_prefix("part_") if k.begins_with("part_") else "part-"+k
        Kit.image(field,Wild.plate(icon),13,i*56+4,53,47)
        Kit.text(field,d.title,82,i*56,197,56,16,Kit.LIGHT,Kit.BOLD)
        if locked:Kit.text(field,"Lv. "+str(int(d.level)),289,i*56,73,56,15,Kit.RED,Kit.BOLD)
        Kit.text(field,"−"+str(cost)+" DNA",361,i*56,112,56,16,Kit.GOLD,Kit.BOLD,2)
        Kit.line(field,9,i*56+55,472)
        i+=1
    var details=w.restriction if w.restriction else "%d DNA remaining"%(w.dna-w.price)
    Kit.text(frame,details,27,h-128,331,37,15,Kit.RED if w.restriction else Kit.GREEN,Kit.BOLD)
    Kit.text(frame,"−%d DNA"%w.price,334,h-128,176,37,21,Kit.GOLD,Kit.BOLD,2)
    btn(frame,"cancel_modal","Keep editing",28,h-72,184,42)
    btn(frame,"apply","Buy & apply",285,h-72,227,42,"primary","check").disabled=not w.restriction.is_empty()


func spine_panel():
    var bones=w.draft.spine
    var count=bones.size()
    heading("Spine joints","%d / %d"%[count,Design.Spine.MAX_COUNT])
    var cw=(form_width-7.)*.5
    var can_add=Design.Spine.candidate(bones,w.node)>=0
    btn(body,"insert_node","Add joint",PAD,position_y,cw,37,"plain","plus",false,14,Kit.BOLD,"Insert a joint nearby  ·  ⌘D").disabled=not can_add
    var removal=btn(body,"remove_node","Remove",PAD+cw+7,position_y,cw,37,"plain","minus",false,14,Kit.BOLD,"Remove an inner joint  ·  Delete")
    removal.disabled=not w.middle() or count<=Design.Spine.MIN_COUNT
    position_y+=47
    var columns=mini(7,count)
    cw=floor((form_width+5.)/columns)
    for j in count:
        var name_of=Wild.book.boneNames[roundi(bones[j].station*4.)]
        btn(body,"node:"+str(j),str(j+1),PAD+cw*(j%columns),position_y+floor(float(j)/columns)*40.,cw-5,35,"plain","",j==w.node,15,Kit.BOLD,name_of)
    position_y+=ceil(float(count)/columns)*40+12
    btn(body,"reset_node","",PAD+form_width-48,position_y-6,44,36,"quiet","reset",false,15,Kit.FONT,"Reset joint")
    heading(Wild.book.boneNames[roundi(bones[w.node].station*4.)]+"  ·  "+str(w.node+1))
    for k in ["lift","width","ribHeight"]:range_row(k)
    if w.middle():
        var extent=w.limit("station")
        if extent[2]-extent[1]>.0009:range_row("station")
    note("Move a joint along the spine or up and down. Pull its gold handles to shape the ribs.",55)

func from_album(m:Dictionary):
    heading("Rare sightings","%d / %d"%[rare_colors.size(),Albums.MOMENTS.size()])
    var half=floor((form_width+8.)/2.)
    for i in rare_colors.size():
        var id=rare_colors[i]
        var recipe=Albums.MOMENTS[id]
        var cols=recipe.swatch
        var active=m.form.coat==cols[0] and m.form.belly==cols[1] and m.form.accent==cols[2] and is_equal_approx(m.get("markings",{}).get("sheen",.0),recipe.sheen)
        coat_swatch("sighting:"+id,i,half,cols,active,recipe.paint,"Apply the colors from "+recipe.title+" and adjust Iridescence in Markings")
    position_y+=53.*ceilf(rare_colors.size()/2.)+12.

func from_canopies(m:Dictionary):
    heading("Canopy colors","%d / %d"%[canopy_colors.size(),AirGifts.GROVES.size()])
    var half=floor((form_width+8.)/2.)
    for i in canopy_colors.size():
        var id=canopy_colors[i]
        var recipe=AirGifts.GROVES[id]
        var cols=recipe[4]
        var active=m.form.coat==cols[0] and m.form.belly==cols[1] and m.form.accent==cols[2]
        coat_swatch("treetop:"+id,i,half,cols,active,recipe[3],"Apply colors and keep markings")
    position_y+=53.*ceilf(canopy_colors.size()/2.)+12.

func from_shells(m:Dictionary):
    heading("Shell colors","%d / %d"%[shell_colors.size(),Shells.SITES.size()])
    var half=floor((form_width+8.)/2.)
    for i in shell_colors.size():
        var id=shell_colors[i]
        var recipe=Shells.SITES[id]
        var cols=recipe[3]
        var active=m.form.coat==cols[0] and m.form.belly==cols[1] and m.form.accent==cols[2] and m.form.motif==recipe[4] and is_equal_approx(m.patternScale,recipe[5]) and m.get("markings",{})==Shells.Mark.clean(recipe[6])
        coat_swatch("valve:"+id,i,half,cols,active,recipe[2],"Apply coat and markings")
    position_y+=53.*ceilf(shell_colors.size()/2.)+12.

func coat_swatch(key:String,i:int,half:float,cols:Array,active:bool,title:String,hint:String):
    var swatch=btn(body,key,"",PAD+half*(i%2),position_y+floori(i/2.)*53.,half-8.,45.,"plain","",active,14,Kit.FONT,title+"   ·   "+hint)
    Kit.panel(swatch,8.,8.,33.,29.,Color(cols[0]),Kit.CLEAR,7)
    Kit.panel(swatch,30.,8.,11.,29.,Color(cols[1]),Kit.CLEAR,3)
    Kit.panel(swatch,23.,8.,9.,29.,Color(cols[2]),Kit.CLEAR,1)
    Kit.text(swatch,title,50.,.0,half-61.,45.,14,Kit.IVORY,Kit.BOLD)

