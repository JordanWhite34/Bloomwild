extends RefCounted
const Store=preload("res://simulation/crafted.gd")
const K=preload("res://ui/kit.gd")
const Tile=preload("res://ui/component_tile.gd")
const PAD=24
const Mix=preload("res://simulation/inheritance.gd")
var source="Saved"
var donors=[]
var wild=[]
var donor=""
var origin_index={}
var list:Array=[]
var images={}
var field:LineEdit
var editing=-1
var items=[]
var preview=""
var previewing=false
var selected_name=""

func load_parts():
    source="Saved"
    wild.clear()
    donors.clear()
    donor=""
    origin_index.clear()
    list=Store.load_shelf()

func record_at(index:int)->Dictionary:
    if index<0:return {}
    if index<Store.MAX_SAVED:return list[index] if index<list.size() else {}
    var loc=index-Store.MAX_SAVED
    return wild[loc] if loc<wild.size() else {}

func build_catalog(e):
    # Copy from this lineage's actual specimen, including its edited
    # descendants. A saved part may never refer back into a live animal.
    wild.clear()
    origin_index.clear()
    donors.clear()
    for id in e.lineups.discovered:
        if id in donors or not (id in Wild.book.bestiary or id in ["ridgeback","deepbell"] or e.lineups.custom(id)):continue
        var parent=e.lineups.model(id)
        for group in Mix.branches(parent):
            var branch=Store.pack(parent.decorations,group.root)
            if not branch:continue
            var name=Store.Parts.OPTIONS[group.type][0]
            if not id in donors:
                donors.append(id)
                origin_index[id]=[]
            var idx=Store.MAX_SAVED+wild.size()
            origin_index[id].append(idx)
            var index=0
            for prev in origin_index[id]:
                if prev!=idx and record_at(prev).parts[0].type==group.type:index+=1
            if index:name+="   "+str(index+1)
            wild.append({"name":name,"origin":id,"preview":"","parts":branch})
    if donor not in donors:donor=donors.front() if donors else ""

func switch(e,name:String):
    if name not in ["Saved","Wildlife"]:return
    source=name
    if source=="Wildlife":build_catalog(e)
    e.pending_scroll=0
    e.refresh(true)

func animals(e):
    if donors.is_empty():
        e.note("Meet animals in the wild to collect the parts they wear. You can also save your own groups.",83)
        return
    var body=e.body
    var width=e.form_width
    var start=donors.find(donor)
    var dy=e.position_y
    var name=e.lineups.title_for(donor)
    var count=donors.size()
    e.btn(body,"craft_next:-1","",PAD,dy+24.,39.,40.,"circle","left",false,14,K.FONT,"Previous species").disabled=count<=1
    e.btn(body,"craft_next:1","",PAD+width-39.,dy+24.,39.,40.,"circle","right",false,14,K.FONT,"Next species").disabled=count<=1
    var tex=e.lineups.stock.face(donor) if e.lineups.stock else Wild.plate("face-"+donor)
    K.image(body,tex,PAD+46.,dy+3.,80.,79.)
    K.text(body,name,PAD+137.,dy+10.,width-184.,36.,18,K.IVORY,K.BOLD)
    K.text(body,"%d of %d species"%[start+1,count],PAD+137.,dy+46.,width-184.,23.,14,K.MUTED)
    e.position_y+=95.
    e.note("Drag to place or click to fit. You pay the usual price for each new part type.",55)
    for id in origin_index[donor]:make_tile(e,id)
    if not count>1:return
    e.position_y+=8.
    e.heading("Discovered",str(count))
    var cell=floorf(width/4.)
    for i in donors.size():
        var key=donors[i]
        var title=e.lineups.title_for(key)
        var x=PAD+(i%4)*cell
        var y=e.position_y+floorf(float(i)/4.)*82.
        var b=e.btn(body,"craft_donor:"+key,"",x,y,cell-4.,78.,"tile","",key==donor,14,K.BOLD,title)
        var thumb=e.lineups.stock.face(key) if e.lineups.stock else Wild.plate("face-"+key)
        K.image(b,thumb,6.,2.,cell-16.,52.)
        K.text(b,title,3.,54.,cell-10.,21.,12,K.IVORY,K.BOLD,1)
    e.position_y+=ceilf(float(count)/4.)*82.+6.

func choose(e,name:String,amount:int):
    if not donors:return
    var pos=posmod(donors.find(donor)+amount,donors.size())
    donor=name if name in donors else donors[pos]
    e.pending_scroll=0
    e.refresh(true)


func thumb(e,record:Dictionary):
    var code:String=record.preview
    if code:
        if not images.has(code):
            var image=Image.new()
            if image.load_webp_from_buffer(Marshalls.base64_to_raw(code.substr(5)))==OK and image.get_width()<=640 and image.get_height()<=640:
                images[code]=ImageTexture.create_from_image(image)
        if images.has(code):return images[code]
    return e.detail_texture(record.parts[0].type)

static func quantity(n:int)->String:
    return "1 part" if n==1 else "%d parts"%n

func show(e):
    var w=e.w
    var body=e.body
    var width=e.form_width
    if source=="Wildlife":
        animals(e)
        return
    e.heading("My parts","%d / %d"%[list.size(),Store.MAX_SAVED])
    if not w.selected.is_empty():
        var save=e.btn(body,"craft","Save selected part",PAD,e.position_y,width,39,"plain","save")
        save.disabled=list.size()>=Store.MAX_SAVED
        e.position_y+=49
    if list.is_empty():
        e.note("Choose a part on your animal and save it here. Anything attached to it stays connected, including moving parts.",93)
        e.btn(body,"part_page:Shop","Browse the shop",PAD,e.position_y,width,40,"primary","grid")
        e.position_y+=53
        return
    e.note("Drag a saved part onto an animal or click to fit it. You pay for each type once per lineage.",69)
    for j in range(list.size()-1,-1,-1):
        make_tile(e,j)

func make_tile(e,j:int):
    var w=e.w
    var body=e.body
    var width=e.form_width
    var record=record_at(j)
    var collected=record.has("origin")
    var parts=record.parts
    var offer=Store.offer(w,parts)
    var field_width=width if collected else width-45
    var tile=Tile.new()
    tile.component=parts[0].type
    tile.assembly=parts
    tile.record=j
    tile.tooltip_text=record.name+"   ·   "+quantity(parts.size())+"\n"+", ".join(offer.titles)
    tile.set_meta("tex",thumb(e,record))
    tile.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
    tile.grabbed.connect(e.grab_tile)
    tile.pressed.connect(tile.equip.bind(e))
    K.tag(tile,"place_craft:"+str(j))
    K.themed(tile,"tile",false)
    body.add_child(tile)
    K.rect(tile,PAD,e.position_y,field_width,90)
    K.image(tile,tile.get_meta("tex"),3,2,98,86)
    K.text(tile,record.name,108,5,field_width-118,29,16,K.IVORY,K.BOLD)
    var tag=quantity(parts.size())+("   ·   Pair" if parts[0].mirrored else "   ·   Single")
    K.text(tile,tag,108,33,field_width-115,21,13,K.MUTED)
    var line="%d DNA"%offer.price if offer.price else "Ready to fit"
    var dye=K.GOLD if offer.price else K.GREEN
    var glyph="dna" if offer.price else "check"
    if not offer.fits:dye=K.RED
    if offer.level>w.rank:
        line="Rank %d    ·    %d DNA"%[offer.level,offer.price]
        dye=K.MUTED;glyph="lock"
    if not offer.room:
        dye=K.RED;glyph="alert"
        line="Free %d slot%s"%[parts.size()-offer.slots,"" if parts.size()==offer.slots+1 else "s"]
    K.icon(tile,glyph,109,62,15,dye)
    K.text(tile,line,130,56,field_width-136,27,13,dye,K.BOLD)
    if collected:
        e.position_y+=99
        return
    e.btn(body,"craft_rename:"+str(j),"",PAD+width-38,e.position_y+1,38,40,"quiet","pencil",false,14,K.FONT,"Rename saved part")
    e.btn(body,"craft_remove:"+str(j),"",PAD+width-38,e.position_y+48,38,40,"quiet","delete",false,14,K.FONT,"Delete saved part")
    e.position_y+=99

func edit_row(e,_item:Dictionary):
    var n=Store.Graft.subtree(e.w.ornaments,e.w.picked).size()
    var width=e.form_width
    var more=n>1
    var half=floorf((width-6.)*.5)
    var b=e.btn(e.body,"craft","Save "+(quantity(n) if more else "part"),PAD,e.position_y,half,36,
        "plain","save",false,14,K.BOLD,"Keep this part, its color and anything attached to it for later designs.")
    b.disabled=list.size()>=Store.MAX_SAVED
    if more:
        e.btn(e.body,"branch_copy","Copy group",PAD+half+6.,e.position_y,half,36,"plain","copy",false,14,K.BOLD,"Duplicate every connected part in one edit.")
    if more:e.position_y+=43
    var room=e.w.ornaments.size()+n<=Store.D.MAX_DETAILS
    var text="Make a row" if room else "No room for a row"
    var note="Repeat this part along a curve, with control over size and spacing." if room else "Remove a part to make room for a full copy."
    var row=e.btn(e.body,"repeat_part",text,PAD if more else PAD+half+6.,e.position_y,width if more else half,36,"plain","",false,14,K.BOLD,note)
    row.disabled=not room
    e.position_y+=44

# Pose the isolated fittings with the same rig as the animal. The thumbnail
# uses their posed bounds to include long, curled or off-centre appendages.
func photograph(e,parts:Array)->String:
    if DisplayServer.get_name()=="headless":return ""
    var model=e.w.draft.duplicate(true)
    model.marks=[]
    model.decorations=parts
    var sculpt=preload("res://actors/sculpt.gd").new()
    var data=sculpt.run(model,0,true,false,parts.size())
    if not data.verts:return ""
    var view=preload("res://ui/specimen.gd").new()
    view.size=Vector2i(374,312)
    e.add_child(view)
    var source=parts[0]
    var yaw=signf(source.angle)*1.218 if not source.mirrored and absf(source.angle)>.09 else -.529
    view.show_model(data,false,yaw,.187)
    var creature=view.subject
    var box=AABB()
    var first=true
    for i in range(0,sculpt.verts.size(),1+sculpt.verts.size()/52000):
        var j=i*4
        var bind=Vector3(sculpt.bones[j],sculpt.bones[j+1],sculpt.weights[j+1])
        var p=creature.bound(sculpt.verts[i],bind)
        if first:box=AABB(p,Vector3.ZERO);first=false
        else:box=box.expand(p)
    var eye=view.lens
    var axis=eye.transform.basis
    var focus=box.get_center()
    var extent=Vector3.ZERO
    for j in 8:extent=extent.max((axis.transposed()*(box.get_endpoint(j)-focus)).abs())
    var distance=maxf(extent.y,extent.x*float(view.size.y)/view.size.x)*1.099/tan(deg_to_rad(eye.fov*.5))+extent.z
    eye.position=focus+axis.z*maxf(.32,distance)
    view.render_target_update_mode=SubViewport.UPDATE_ONCE
    await RenderingServer.frame_post_draw
    var img=view.get_texture().get_image()
    view.queue_free()
    if not img:return ""
    img.resize(230,192,Image.INTERPOLATE_LANCZOS)
    var buf=img.save_webp_to_buffer(true,.889)
    if buf.size()>46700:return ""
    return "RIFF_"+Marshalls.raw_to_base64(buf)

func open(e,index=-1,deleting=false):
    if previewing or index>=list.size():return
    if index<0 and e.w.selected.is_empty():return
    var adding=index<0
    if adding and list.size()>=Store.MAX_SAVED:
        e.toast("Your parts library is full.")
        return
    var w=e.w
    editing=index
    items=Store.pack(w.ornaments,w.picked) if adding else list[index].parts
    if not items:return
    selected_name=Wild.book.ornamentNames[items[0].type] if adding else list[index].name
    if adding:
        e.writing=true
        previewing=true
        preview=await photograph(e,items)
        if not is_instance_valid(e):return
        previewing=false
        e.writing=false
    else:preview=list[index].preview
    e.modal="craft_delete" if deleting else "craft"
    var frame=e.modal_frame(529.,246. if deleting else 304.)
    var title="Delete saved part?" if deleting else ("Save a custom part" if adding else "Rename part")
    K.text(frame,title,26,18,480,43,24,K.IVORY,K.TITLE)
    if deleting:
        K.text(frame,"Remove “"+selected_name+"” from My parts? Animals already wearing it will keep their parts.",28,69,467,79,16,K.MUTED,K.FONT,0,true)
        e.btn(frame,"cancel_modal","Keep",210,176,132,43)
        e.btn(frame,"discard_craft","Delete",353,176,146,43,"danger","delete")
        return
    var image=thumb(e,{"preview":preview,"parts":items})
    K.panel(frame,27,77,126,111,Color("142124"),K.SEAM,6)
    K.image(frame,image,29,79,122,107)
    K.heading(frame,quantity(items.size())+("   ·   Mirrored" if items[0].mirrored else "   ·   Single"),173,79,321)
    field=K.field(frame,selected_name,169,118,329,49,20)
    field.placeholder_text="Name your part"
    K.tag(field,"part_name")
    K.text(frame,"All attached details and joint settings stay editable.",29,194,470,31,15,K.MUTED)
    e.btn(frame,"cancel_modal","Cancel",190,236,126,43)
    e.btn(frame,"keep_craft","Save part",327,236,172,43,"primary","save")
    field.grab_focus()

func finish(e,discard=false):
    if discard and e.modal!="craft_delete":return
    if not discard and e.modal!="craft":return
    var name=selected_name if discard else field.text.strip_edges()
    if not discard and name.is_empty():
        field.grab_focus()
        field.placeholder_text="Enter a part name"
        return
    var ok=Store.add_to(list,name,items,preview) if editing<0 else Store.edit_entry(list,editing,name,discard)
    if not ok:
        e.toast("Couldn’t write the part library. Check your available storage.")
        return
    e.dismiss()
    source="Saved"
    e.select_part_page("Saved")
    e.refresh(true)
    if discard:e.toast("Saved part deleted.")
    else:e.toast("Saved "+Store.D.label(name)+" in My parts.")
    preview=""
    items=[]
    editing=-1
    field=null

