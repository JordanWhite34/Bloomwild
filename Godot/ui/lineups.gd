extends RefCounted
const Templates=preload("res://simulation/templates.gd")
const Kit=preload("res://ui/kit.gd")
var tab=0
var discovered=[]
var selected=""
var models={}
var samples={}
var stock:RefCounted
var page=0
var capacity=8

func open(e):
    if not e.modal=="frames":
        tab=0
        page=0
        selected=""
        models.clear()
    e.modal="frames"
    show(e)

func keys()->Array:
    if tab==0:return Templates.profiles()
    var known=[]
    var rest=[]
    if "deepbell" in discovered:known.append("deepbell")
    if "ridgeback" in discovered:known.append("ridgeback")
    if stock:
        for id in stock.introduced:
            if id in discovered:known.append(id)
    for id in Wild.book.bestiary:
        if id in discovered:known.append(id)
        else:rest.append(id)
    return known+rest

func switch(e,value:String):
    match value:
        "wild","basic":
            tab=1 if value=="wild" else 0
            page=0
            selected=""
        "left","right":
            page+=1 if value=="right" else -1
            selected=""
        "origins":
            if selected and available(selected):e.lineage_view.open(e,selected)
            return
        "inherit":
            if not selected or not available(selected):return
            e.inherit_parts.open(e,selected)
            return
        "relatives":
            if not selected or selected not in discovered or not stock or selected in ["deepbell","ridgeback"]:return
            e.family_book.borrow(e,selected,stock,samples.get(selected,[]))
            return
        "apply","shape":
            if not selected or not available(selected):return
            var next=model(selected) if value=="apply" else Templates.shape_only(selected,e.w.draft,model(selected))
            if next.is_empty():return
            e.w.load_model({"name":e.w.moniker,"model":next})
            e.dismiss()
            e.page="Anatomy"
            e.group="Frame"
            e.s.show_angle("Whole")
            e.s.preview("Idle")
            e.handles=false
            e.changed()
            e.pending_scroll=0
            e.toast(title_for(selected)+("   ·   Your colours and parts" if value=="shape" else "   ·   Preview"))
            return
        _:
            if value in keys() and available(value):selected=value
    show(e)

func available(id:String)->bool:
    return id in Templates.FORMS or id in Templates.SIGNATURES or id in discovered

func custom(id:String)->bool:
    return stock and id in stock.introduced

func title_for(id:String)->String:
    return stock.profile(id).name if custom(id) else Templates.name_of(id)

func model(id:String)->Dictionary:
    if not models.has(id):
        models[id]=stock.member(id,stock.common(id)).duplicate(true) if stock and (id in stock.drawings or id in stock.families) else Templates.sculpt(id)
    return models[id]

func control(e,frame:Control,cmd:String,label:String,x,y,w,h,style="plain",icon="",picked=false,sz=15,tip="")->Button:
    return e.btn(frame,"forms:"+cmd,label,x,y,w,h,style,icon,picked,sz,Kit.BOLD,tip)

func price_label(row:Array,rank:int)->String:
    if row[1]>rank:return "Lv. %d"%row[1]
    if row[0]:return "%d DNA"%row[0]
    return "Ready"

func show(e):
    var w=e.w
    var h=minf(732.,e.size.y-48.)
    var width=minf(1036.,e.size.x-48.)
    var frame=e.modal_frame(width,h)
    var pad=29.
    var ids=keys()
    var count=Wild.book.bestiary.size()+int("deepbell" in discovered)+int("ridgeback" in discovered)+(stock.introduced.size() if stock else 0)
    var wide=width-pad*2
    var cols=4 if tab==1 and wide>=828. else 3
    capacity=cols*2
    var pages=ceili(float(ids.size())/capacity)
    page=clampi(page,0,pages-1)
    var start=page*capacity
    var actual=ids.slice(start,start+capacity)
    if not selected in actual:
        selected=""
        for id in actual:
            if available(id):selected=id;break
    Kit.text(frame,"Body plans",pad,14,width-164.,46,29,Kit.IVORY,Kit.TITLE)
    e.btn(frame,"cancel_modal","",width-pad-40.,19,40,40,"circle","close")
    control(e,frame,"basic","Founders",pad,75,152,39,"plain","bone",tab==0)
    control(e,frame,"wild","Wildlife   %d / %d"%[discovered.size(),count],pad+160.,75,207,39,"plain","paw",tab==1)
    if selected and available(selected):
        control(e,frame,"origins","Lineage",pad+376,75,147,39,"plain","dna",false,15,"Inspect its anatomy, growth and moving skeleton")
    var arrow=width-pad-147.
    control(e,frame,"left","",arrow,75,39,39,"plain","back").disabled=page==0
    Kit.text(frame,"%d / %d"%[page+1,pages],arrow+41,75,65,39,16,Kit.IVORY,Kit.BOLD,1)
    control(e,frame,"right","",width-pad-39.,75,39,39,"plain","right").disabled=page==pages-1
    var y=131.
    var stride=(wide+10.)/cols
    var step=(h-y-139.)*.5
    for i in actual.size():
        var id=actual[i]
        var have=available(id)
        var here=selected==id
        var cw=stride-10.
        var ch=step-10.
        var title=title_for(id) if have else "Undiscovered"
        var tip="Your herd" if custom(id) else Templates.caption(id)
        var tile=control(e,frame,id,"",pad+stride*(i%cols),y+step*floori(float(i)/cols),cw,ch,"tile","",here,13,tip)
        var label=Kit.GOLD if here else Kit.IVORY
        var status="Find in the wild"
        var state_color=Kit.MUTED
        if have:
            var cost=Templates.cost(model(id),w)
            status=price_label(cost,w.rank)
            state_color=Kit.GREEN if cost[0]==0 else Kit.GOLD if cost[1]<=w.rank else Kit.MUTED
            var picture=stock.plate(id) if stock and (id in stock.drawings or id in stock.families) else Wild.plate(Templates.plate(id))
            Kit.image(tile,picture,10,22,cw-20,ch-76.)
        else:
            tile.disabled=true
            Kit.image(tile,Wild.plate(Templates.plate(id)),10,22,cw-20,ch-76.,Color("091216aa"))
            Kit.icon(tile,"lock",cw*.5-11,ch*.44-11,22,Kit.MUTED)
        Kit.text(tile,status,10.,5,cw-23,22,13,state_color,Kit.BOLD,2)
        if here:Kit.icon(tile,"check",11,9,16,Kit.GOLD)
        Kit.text(tile,title,6,ch-54,cw-12,27,18,label,Kit.BOLD,1)
        Kit.text(tile,tip,6,ch-29,cw-12,21,13,Kit.MUTED,Kit.FONT,1)
    Kit.line(frame,pad,h-130.,wide)
    var description="Approach a new species to study its anatomy. Its body plan will appear here."
    if selected:
        var row=Templates.cost(model(selected),w)
        var count_parts=row[2].size()
        var summary="No new parts" if not count_parts else "%d new %s   ·   %d DNA"%[count_parts,"part" if count_parts==1 else "parts",row[0]]
        if row[1]>w.rank:summary+="   ·   Level %d"%row[1]
        var relative=stock and selected in discovered and selected not in ["deepbell","ridgeback"]
        if relative:
            control(e,frame,"relatives","Relatives",width-pad-561,h-106,154,48,"plain","paw",false,15,"Compare the three bodies living in this herd.")
        var space=wide-(579 if relative else 413)
        control(e,frame,"inherit","Inherit",width-pad-(696 if relative else 529),h-106,123,48,"plain","dna",false,15,"Borrow one or more regions from this animal")
        Kit.text(frame,title_for(selected),pad,h-116,space-132,31,20,Kit.IVORY,Kit.BOLD)
        Kit.text(frame,summary,pad,h-83,space-132,23,14,Kit.GOLD,Kit.BOLD)
        control(e,frame,"shape","Shape only",width-pad-396,h-106,168,48,"plain","bone",false,15,"Fit the bones and keep your own parts and paint.")
        control(e,frame,"apply","Try full design",width-pad-216,h-106,216,48,"primary","paw",false,15,"Preview everything. Buy new parts only when applying changes.")
        description="Inherit individual regions or try a whole design. Pay for new parts only when you apply your finished animal."
    Kit.text(frame,description,pad,h-43,wide,27,14,Kit.MUTED,Kit.FONT)

