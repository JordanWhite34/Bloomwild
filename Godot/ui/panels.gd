extends "res://ui/folio.gd"
const Mixer=preload("res://sound/mixer.gd")
const Album=Mixer.Album
var soundscape:Mixer
var counter=0.
var license_page=0
var license_text={}
const SOURCES=["Engine","Materials","Icons","Manrope","Cinzel","Barlow","Three"]
const CREDITS=["Godot.txt","materials/Poly Haven.txt","icons/Lucide.txt","fonts/Manrope.txt","fonts/Cinzel.txt","fonts/Barlow.txt","Three.txt"]
const OPTIONS=["Game","Display","Sound","Camera"]
const OPTIONS_SPEC={
"Game":[
    ["difficulty","Survival difficulty","Story softens attacks and gives you more time in nest encounters.",["Story","Normal","Wild"]],
    ["drain","Hunger","Nutrition falls as you explore. Hunger never kills an animal on its own."],
    ["hints","Getting started","Show tips for travel, songs, paths and new traits."],
    ["labels","Wildlife names","Show nearby species names and interaction prompts in the world."],
    ["autopause","Pause when inactive","Open the pause menu when you switch away from the game."]],
"Display":[
    ["quality","Graphics quality","High adds volumetric fog and draws dense plants farther away.",["Performance","Balanced","High"]],
    ["hud","In-game display","Field keeps the view clear. Full adds a minimap, status panel and action labels.",["Field","Full"]],
    ["fullscreen","Full screen","Switch between a window and a full screen."],
    ["ui_scale","Interface size","Scale the map, menus and in-game controls to fit your screen.",.8,1.25],
    ["reduce_motion","Reduce motion","Soften camera motion, wind and flashes during combat."]],
"Sound":[
    ["sound","Sound","Mute music, wildlife and other effects together."],
    ["music","Music","Themes change with nightfall, danger and exploration.",0.,1.],
    ["ambience","Environment","Wind through the canopy, insects and water.",0.,1.],
    ["effects","Actions and calls","Creature voices, footsteps, singing and interface sounds.",0.,1.],
    ["vibration","Controller vibration","Feel each note, landing and impact. Works with sound muted.",0.,1.]],
"Camera":[
    ["camera","Look speed","Adjust how quickly the view turns when you drag.",.16,2.24],
    ["follow","Follow movement","Face your route or guardian after you release the view."],
    ["depth","Depth of field","Soften distant scenery and close leaves on Balanced and High."],
    ["invert","Invert vertical look","Reverse vertical dragging in the world and photo mode."]]}
const GUIDES=[
    ["Travel","compass",[
        ["W A S D","Move in the direction of the camera. Arrow keys work too."],
        ["Drag","Drag or swipe to orbit. Pinch or use the wheel to zoom."],
        ["Click","Follow a route to a place or interact with what you clicked."],
        ["Shift","Hold to sprint. From level four, keep a steady line to gallop."],
        ["Space","Jump. With wings or a glider, hold to glide. Springs give you a second jump."],
        ["C  ·  N","C centers the camera. Press N at home or a built shelter to sleep until sunrise or nightfall."],
        ["M","Choose Walk here or mark a place. Stop a fruit trail here to see your previous marker."],
        ["Esc","Pause the game or leave a menu."]]],
    ["Survive","heart",[
        ["E","Interact with the closest animal, food, nest or bloom."],
        ["F","Eat nearby food. If hungry with no food close by, open your pouch."],
        ["1","Bite nearby prey. You can also right-click an animal."],
        ["3","Hold A or D as you dash to dodge a charge. Jump over the ring."],
        ["4 or Q","Reveal tracks, food and fossils. Hold to prowl. E digs up a spiral."],
        ["Home  ·  O","Rest to heal. Raise young with sunfruit at level 2. Use O to take one out or send it home."],
        ["X · Z","Use a body move with X. Press Z to cycle the moves from your fitted parts."],
        ["Nests","Help or feed a brood. Build a shelter for 35 DNA to travel between nests."]]],
    ["Befriend","sing",[
        ["Hold Q","Creep behind an adult. Stop nearby to learn its call. Press 2 to answer. In Evolve, Y opens Field calls."],
        ["2 · Y","Sing to a nearby adult with 2. Call across the valley with Y and listen for an answer."],
        ["R","Offer fruit or learn a hunter’s call to sing. Giants need two fruit."],
        ["1 · 2 · 3","Repeat the notes at any speed. Match the rhythm for 5 extra DNA per species. R repeats the phrase."],
        ["Allies","J recruits or rests a friend. E swaps in a trusted relative. Echo Bloom opens a pack slot."],
        ["G","Fetch sunfruit or call your friend back. In battle, fall back to heal or attack."],
        ["Levels","Animals above your Charm won’t trust you. Above your Might, bites barely hurt them. See both under Skills."],
        ["Rivals","An animal that beats you takes some DNA. Press 7 to track it. Rogues leave claw marks and unlock rare parts."],
        ["Esc","Leave a song, or pause an encounter to abandon it."]]],
    ["Evolve","dna",[
        ["V","Evolve when safe. After a bloom, try your new trait for free. Apply to wear it."],
        ["Anatomy","Choose a body plan. Drag spine joints or adjust your skull, senses and jaws."],
        ["Parts","Drag a part onto skin or another part. X shows body moves and the parts they need."],
        ["Traits","Choose the main mouth, legs, tail, back and crown. Each changes how you play."],
        ["Paint","Mix natural pigments, choose a pattern or brush your own markings onto the hide."],
        ["DNA","You pay once for each type. Duplicates share its bonus. Applying finalizes a purchase."],
        ["Designs","Save free designs or import a creature. Your lineage pays for new parts when applied."],
        ["K  ·  6","K has one instinct per level. 6 opens the skill tree, where earning DNA gives you points to spend."]]],
    ["Notebook","book",[
        ["J","See species, nests and recent encounters. Select a discovery to track it."],
        ["L","Track a path or select a name in an earlier chapter to see your old design."],
        ["M","Choose map layers to find fossils, reefs, shell gardens, updrafts, giants and nests."],
        ["P","Pause to take a photo. Studies earn DNA. Rare sightings unlock coats in Paint."],
        ["B or I","Check your food, DNA and fossils. Tab hides the interface."],
        ["U","Mute or unmute all audio."],
        ["Esc","Save, change settings, return to the nest or switch between three lineages."],
        ["H   ·   T","Read these controls again. T opens quick access."]]],
    ["Dive","waves",[
        ["M","Turn on Reefs and look for the fish west of home. Choose Amber Shoal for a short first swim."],
        ["Hold Q or LB","Dive in deep water. The animal follows the seabed. Hold again to swim deeper."],
        ["Tap Q or LB","Send out an echo and follow the reply. Watch for the light along the sides of young Opalfins."],
        ["E or X on a pad","Call when close. Swim at a steady pace. Slow down if the young fall behind."],
        ["Reef","Follow the gold cue back. Some reefs have more than one shoal. Lead them home together or one at a time."],
        ["Space or A","Swim up to breathe. You also rise automatically in the shallows or when you run out of air."],
        ["V","Add gill folds for a longer dive. Fit a lure to call the young from farther away."],
        ["Open water","Reunite all nine nurseries to earn water breathing. Find Deepbells under Reefs & songs on the map."],
        ["Deepbell","Swim beside the calves and match their calls. Tap E or X for high, Q or LB for low. The first song unlocks their design."]]],
    ["Gamepad","hand",[
        ["Sticks","Left to move, right to look. Click left to center or right for pack orders. LT + right click for a yearling outing."],
        ["A   ·   B   ·   X   ·   Y","Jump or glide, dash, interact or use your body move."],
        ["LT   ·   RT","Hold LT to sprint. Tap RT to bite. Press LT with Y for a learned call."],
        ["LB   ·   RB","Hold LB to prowl and listen. Sing with RB. Reply on X, A and Y. LB replays."],
        ["D-pad","Up to call, left to eat, down to offer fruit and right to switch moves."],
        ["View   ·   Menu","Quick access or pause. LT + View opens Evolve. LT + D-pad opens the notebook."],
        ["Menus","Use the D-pad or point with the right stick. A selects, B goes back. On the map, use triggers to zoom or click the right stick to sleep at home or a shelter."],
        ["Builder","Left stick aims. Hold A to drag. Turn with the right stick. Triggers zoom or scroll. Press X to animate, Y to test or Menu to apply."]]]]
var guide_page=0
var camera
var gift_host=""
var active_id=""
var counters={}
var base_x=0.
var base_y=0.
var width_box=0.
var height_box=0.
var back_target=""
var is_mac=OS.get_name()=="macOS"
var photo_hidden=false
var thirds=false
var photo_mods={"photo_fov":41.,"photo_time":.37,"roll":0.,"aperture":0.}
var sky_cycle="Auto"
var photo_row=-1
const LENS_ROWS=[["photo_fov","Field of view",16.,86.,2.],["roll","Roll",-PI*.5,PI*.5,PI/90.],
    ["aperture","Depth of field",0.,1.,.05],["photo_time","Light",0.,.999,1./48.]]
const WEATHER_CHOICES=["Auto","Clear","Mist","Rain"]

func photo_nudge(key:int):
    if not photo_controls:return
    var amount=-1 if key in [KEY_UP,KEY_LEFT] else 1
    if key in [KEY_UP,KEY_DOWN]:
        photo_row=posmod(photo_row+amount,5) if photo_row>=0 else (0 if amount>0 else 4)
    else:
        if photo_row<0:photo_row=0
        if photo_row==4:
            activate("weather:"+WEATHER_CHOICES[posmod(WEATHER_CHOICES.find(sky_cycle)+amount,4)])
        else:
            var config=LENS_ROWS[photo_row]
            var name=config[0]
            var next=photo_mods[name]+config[4]*amount
            if name=="photo_time":next=fposmod(next,1.)
            photo_mods[name]=clampf(next,config[2],config[3])
            request.emit("lens",photo_mods)
    cue.emit("focus")
    queue_redraw()

var photo_scene=""
var initial_photo=false
var photos_path=""

func open_options():
    option_tab="Game"
    show_page("options")

func box_at(span:float,h:float,offset=false):
    width_box=span
    height_box=h
    base_x=roundf(dims.x*.5-span*.5) if not offset else 55.
    base_y=roundf(dims.y*.5-h*.5)
    slab(base_x,base_y,span,h,Color("111c1ff8"),Color("ffffff1c"),25,1,true)

func panel_title(s:String,hint:String="",icon=""):
    var x=base_x+41.
    var y=base_y+29.
    if hint and hint!="Bloomwild":
        label(hint,x,y,15,MUTED,NUM,0,0)
        y+=23.
    elif hint:y+=10.
    if icon:glyph(icon,x+14,y+22.,27.,AU);x+=42.
    var n=30
    var limit=base_x+width_box-x-96.
    while n>19 and width(s,n)>limit:n-=1
    align_text(fit(s,limit,n),x,y+(30.-n)*.6,n,IV,NUM)
    chip("close:header","",base_x+width_box-77.,base_y+26.,43.,43.,"close","",16,"Back   ·   Esc")

func dialogue():
    if page=="photo":
        photo()
        return
    var alpha=.272 if page in ["den","home","trial","complete"] else .39 if page=="pause" else .583
    draw_rect(Rect2(Vector2.ZERO,dims),Color("031011",alpha))
    match page:
        "pause":pause_box()
        "quick":quick_access()
        "feats":feats()
        "help":instructions()
        "intro":introduction()
        "options":preferences()
        "album":album()
        "licenses":credits()
        "saves":records()
        "confirm":confirmation_box()
        "den":brood()
        "home":nursery()
        "rest":rest_panel()
        "tailwind":flight_panel()
        "trial":challenge()
        "complete":ending()
        "race":finish_race()
        "faint":collapse()
        "pouch":inventory()

const QUICK=[
    ["map","Map","map","M"],["goals","Journey","story","L"],["journal","Field guide","book","J"],
    ["evolve","Evolve","dna","V"],["instincts","Instincts","adaptation","K"],["pouch","Pouch","fruit","B"],
    ["photo","Photo mode","camera","P"],["pack","Pack order","paw","G"],["help","Controls","help","H"],["skills","Skills","level","6"],
    ["feats","Feats","trophy","7"]]

func quick_access():
    box_at(1006.,378.)
    var x=base_x+26.
    var y=base_y+91.
    align_text("Quick access",x,base_y+26.,27,IV)
    chip("close","",base_x+width_box-67.,base_y+20.,42.,42.,"close","pill")
    for i in QUICK.size():
        var opt=QUICK[i]
        var box=Rect2(x+(i%6)*161.,y+floorf(i/6.)*110.,150.,99.)
        var at=box.get_center()
        var key="quick:"+opt[0]
        var enabled=not (opt[0]=="evolve" and not w.can_edit or opt[0]=="pack" and not w.orders.option(w))
        var hot=hit(key,box,"Available when safe" if opt[0]=="evolve" and not enabled else "Recruit a companion first" if not enabled else "")
        var tone=AU if hot and enabled else IV if enabled else GREY
        slab(box.position.x,box.position.y,box.size.x,box.size.y,Color("3c392f") if hot else Color("233134"),K.CLEAR,14)
        glyph(opt[2],at.x,at.y-15.,27.,tone)
        align_text(opt[1],at.x,at.y+11.,17,tone,NUM,1)
        if not pad:keycap(opt[3],box.end.x-31.,box.position.y+8.,13,19.,MUTED)
    align_text("A   Select        B   Back" if pad else "Arrow keys to move     ·     Enter to select     ·     Esc to go back",base_x+503.,base_y+327.,15,MUTED,BODY,1)

func pause_box():
    var busy=w.epic.music or not w.duet.is_empty() or not w.trial.is_empty() or not w.ranges.job.is_empty()
    var choices=[
        ["continue","Resume","play","main"],
        ["map","Island map","map","M"],
        ["photo","Photo mode","camera","P"],
        ["save","Save progress","save","off" if busy else "⌘S"],
        ["saves","Lineages","library","off" if busy else ""],
        ["options","Settings","settings",""],
        ["help","How to play","help","H"],
        ["end" if busy else "recall","End encounter" if busy else "Return to nest","exit" if busy else "home","warn" if busy else ""],
        ["quit","Save and quit","exit",""]]
    if w.trial.get("site")=="tide":
        choices[3]=["retry_tide","Restart Tide Run","restart",""]
    var height=minf(738.,dims.y-46.)
    box_at(405.,height,true)
    var x=base_x+32.
    var y=base_y+31.
    var wid=width_box-64.
    emblem(Vector2(x+19.,y+21.),38.)
    spread("Bloomwild",x+51.,y,29,IV,TITLE,.56,0,0)
    var info="Day %d   ·   "%w.days+w.location_name()
    align_text(info,x+3.,y+56.,16,MUTED,BODY)
    y+=103.
    chip("continue","Resume",x,y,wid,52.,"play","main",18)
    y+=68.
    var step=(height-313.)/8.
    for j in range(1,choices.size()):
        if j in [3,5,7]:
            line(x+12.,y+5.,wid-24.)
            y+=14.
        var item=choices[j]
        var key=item[0]
        var locked=item[3]=="off"
        var over=hit("unavailable" if locked else key,Rect2(x,y,wid,step-1),"Finish the encounter to save here" if locked else "")
        var ink=FAINT if locked else RED if item[3]=="warn" else IV
        if over and not locked:
            slab(x,y,wid,step-1.,Color("ffffff10") if down!=key else Color("ffffff1c"),K.CLEAR,13)
            ink=AU if item[3]!="warn" else RED
        var mid=y+step*.5
        glyph(item[2],x+22.,mid,21.,Color(ink,.86))
        align_text(item[1],x+52.,mid-12.,17,ink)
        if not pad and item[3] and not item[3] in ["off","warn"]:
            var keycap_text=item[3].replace("⌘S","Ctrl S" if OS.get_name()!="macOS" else "Cmd S")
            var kw=width(keycap_text,13)+14.
            slab(x+wid-kw-13.,mid-12.,kw,24.,Color("deecec13"),K.CLEAR,6)
            align_text(keycap_text,x+wid-kw*.5-13.,mid-9.,13,MUTED,NUM,1)
        else:glyph("lock" if locked else "right",x+wid-22.,mid,17.,MUTED)
        y+=step
    var why="Quitting ends this encounter" if busy else w.player.name+"    ·    "+Wild.book.levelNames[clampi(w.rank-1,0,5)]
    align_text(fit(why,wid,15),base_x+width_box*.5,base_y+height_box-48.,15,MUTED,NUM,1)

func instructions():
    box_at(1061.,704.)
    panel_title("How to play","Creature stage","keyboard")
    var x=base_x+41.
    var y=base_y+121.
    var span=width_box-82.
    for j in GUIDES.size():
        var q=GUIDES[j]
        tab("help_tab:"+str(j),q[0],x+span*j/GUIDES.size(),y,span/GUIDES.size(),52.,guide_page==j,q[1],"",15)
    y+=52.
    line(x,y,span)
    var row=GUIDES[guide_page][2]
    y+=12.
    var pitch=minf(55.,(base_y+height_box-64.-y)/row.size())
    for i in row.size():
        var r=row[i]
        var txt=r[0]
        if i%2==0:slab(x,y,span,pitch-2.,Color("2944424d"),K.CLEAR,2)
        var text_color=JADE if guide_page==3 else AU
        align_text(txt,x+21.,y+pitch*.5-13.,17,text_color)
        var n=16 if width(r[1],16,BODY)<span-253 else 15
        var second=width(r[1],n,BODY)>span-238.
        paragraph(r[1],x+218.,y+(pitch*.5-21. if second else pitch*.5-13.),span-238.,n,IV,20.,BODY)
        y+=pitch
    line(x,base_y+height_box-61.,span)
    align_text("View opens quick access." if pad else "Press H in the wild to see these controls.",x,base_y+height_box-49.,15,MUTED,BODY)
    if not w.duet and not w.trial and not w.ranges.job:chip("tutorial_again","Replay the tutorial",x+span-206.,base_y+height_box-55.,206.,38.,"restart","",15)

# The first thing a new lineage sees: what this is, what you do and where
# it leads. The walkthrough takes over from here.
const PREMISE=[
    ["Explore and eat","journey-0","Roam the valley, find food and meet the animals who live here. Discoveries, new friends and meals when you’re hungry earn DNA."],
    ["Make friends or hunt","journey-1","Sing to befriend an animal, or fight it for meat. Start small. Stronger animals respect you as you grow."],
    ["Become something new","journey-2","Spend DNA on body parts and learn skills and instincts. The creature you build decides what you can do."]
]

func introduction():
    box_at(minf(1080.,dims.x-60.),minf(664.,dims.y-40.))
    var x=base_x+40.
    var span=width_box-80.
    var mid=base_x+width_box*.5
    spread("Welcome to Starfall",mid,base_y+27.,34,IV,TITLE,.8,1,0)
    align_text("You are a young %s, newly hatched on a wild island. Grow into the founder of a new species."%w.player.name,mid,base_y+80.,17,DUST,BODY,1)
    var top=base_y+124.
    var wide=(span-36.)/3.
    var tall=height_box-124.-158.
    for i in PREMISE.size():
        var card=PREMISE[i]
        var left=x+i*(wide+18.)
        slab(left,top,wide,tall,Color("203034"),K.CLEAR,18)
        var art=minf(tall*.48,210.)
        inset(Wild.plate(card[1]),Rect2(left+8.,top+8.,wide-16.,art),12.)
        align_text(card[0],left+20.,top+art+22.,20,IV)
        paragraph(card[2],left+20.,top+art+54.,wide-40.,16,DUST,22.,BODY)
    var y=base_y+height_box-136.
    align_text("Complete goals to rise through six levels, meet the guardian of Starfall and raise the next generation.",mid,y,16,AU,BODY,1)
    align_text("There is no time limit. If you are knocked out, you wake up at your nest.",mid,y+25.,15,MUTED,BODY,1)
    chip("tutorial_start","Start the tutorial",mid-240.,base_y+height_box-74.,284.,50.,"play","main",18)
    chip("tutorial_skip","Skip, I know how to play",mid+58.,base_y+height_box-74.,212.,50.,"","ghost",15)

func slider_row(k:String,x:float,y:float,span:float,val:float,lo:float,hi:float,text:String):
    var track=span-79.
    var f=clampf(inverse_lerp(lo,hi,val),0.,1.)
    var hot=hit("slider:"+k,Rect2(x-6,y-3.,track+12.,44.))
    sliders["slider:"+k]=[x,track,lo,hi]
    slab(x,y+16.,track,6.,Color("314442"),K.CLEAR,3)
    slab(x,y+16.,f*track,6.,JADE,K.CLEAR,3)
    var head=Vector2(x+f*track,y+19.)
    circle(head,10.,DARK)
    circle(head,8.,IV if hot else AU)
    align_text(text,x+span-1.,y+7.,16,IV,NUM,2)

func adjust_option(key:String):
    if not sliders.has(key):return
    var controls=sliders[key]
    var v=lerpf(controls[2],controls[3],clampf((mouse.x-controls[0])/controls[1],.0,1.))
    var k=key.get_slice(":",1)
    if k=="position":
        var solo=soundscape.solo
        var offset=clampf(v,.0,solo.stream.get_length()-.12)
        solo.seek(offset)
    elif photo_mods.has(k):
        for i in LENS_ROWS.size():
            if k==LENS_ROWS[i][0]:photo_row=i
        photo_mods[k]=v
        request.emit("lens",photo_mods)
    else:
        Wild.settings[k]=snappedf(v,.01)
        request.emit("changed",k)
    queue_redraw()

func preferences():
    box_at(961.,678.)
    panel_title("Settings","Bloomwild","settings")
    var x=base_x+43.
    var y=base_y+123.
    var span=width_box-86.
    for i in OPTIONS.size():
        var key=OPTIONS[i]
        tab("option:"+key,key,x+span*i/4.,y,span/4.,48.,option_tab==key,["paw","fullscreen","sound","camera"][i])
    y+=48.
    var list=OPTIONS_SPEC[option_tab]
    var step=420./list.size()
    var inset=(105.-step)*.5
    for row in list:
        var k=row[0]
        line(x,y,span)
        y-=inset
        align_text(row[1],x,y+22.,19,IV)
        paragraph(row[2],x,y+53.,span*.49,15,MUTED,19.,BODY)
        var at=x+span*.544
        var value=Wild.settings[k]
        if row.size()==3:
            var key="flip:"+k
            var hot=hit(key,Rect2(x+span-106.,y+27.,108.,54.))
            align_text("On" if value else "Off",x+span-81.,y+40.,16,JADE if value else FAINT,NUM,2)
            slab(x+span-63.,y+37.,61.,30.,Color("477668") if value else OLIVE,IV if hot else EDGE,15)
            circle(Vector2(x+span-18. if value else x+span-47.,y+52.),11.,JADE if value else FAINT)
        elif row.size()==4:
            var choices=row[3]
            var wide=span*.456/choices.size()
            for i in choices.size():
                var pick=choices[i]
                chip("choose:"+k+":"+pick,pick,at+wide*i,y+33.,wide-5.,41.,"","active" if pick==value else "",15)
        else:
            var display="%.2f×"%value if k=="camera" else "%d%%"%roundi(value*100)
            slider_row(k,at+3.,y+32.,span*.456-4.,value,row[3],row[4],display)
        y+=step+inset
    line(x,base_y+height_box-83.,span)
    chip("album","Soundtrack",x,base_y+height_box-65.,163.,40.,"music")
    chip("licenses","Credits",x+171.,base_y+height_box-65.,128.,40.,"info")
    align_text("Shared across all lineages",x+334.,base_y+height_box-56.,15,MUTED,BODY)
    chip("close","Done",x+span-153.,base_y+height_box-65.,153.,40.,"check","main")

func dialogue_input(key:String):
    var group=key.get_slice(":",0)
    var id=key.get_slice(":",1)
    var value=key.get_slice(":",2)
    match group:
        "quick":
            if (id=="evolve" and not w.can_edit) or (id=="pack" and not w.orders.option(w)):
                cue.emit("blocked")
                return
            request.emit("quick_pick",id)
        "unavailable":cue.emit("blocked");return
        "listen":
            if int(id)==soundscape.album_track:soundscape.toggle_album()
            else:soundscape.select_track(int(id))
        "transport":
            if id=="play":soundscape.toggle_album()
            else:soundscape.select_track(soundscape.album_track+int(id))
        "credit":
            license_page=int(id)
            top=0
        "paper":top=clampi(top+int(id),0,row_max)
        "option":option_tab=id
        "help_tab":guide_page=int(id)
        "flip":
            Wild.settings[id]=not Wild.settings[id]
            Wild.save_settings()
            request.emit("changed",id)
        "choose":
            Wild.settings[id]=value
            Wild.save_settings()
            request.emit("changed",id)
        "slider":
            if id!="position":Wild.save_settings()
            if id in ["effects","music","ambience"]:cue.emit("sample_"+id)
        "feed":
            if w.ranges.nourish(w,selected_den):toast("Fed the brood")
        "shelter":request.emit("build_shelter",selected_den)
        "shelter_map":request.emit("shelter_map",selected_den)
        "sleep":request.emit("sleep",id)
        "hatch":
            if w.upgrade_home(int(id)):request.emit("play",null)
        "job":
            if w.ranges.begin(w,selected_den):request.emit("play",null)
        "best_path":
            cue.emit("toggle_on" if w.replay_tide.toggle(w) else "toggle_off")
        "find_fruit":
            if w.offering.begin(w,selected_trial):request.emit("play",null)
            else:toast("No ripe sunfruit nearby. Try again in a moment.")
        "challenge":
            if w.begin_trial(selected_trial,id=="peace"):request.emit("play",null)
        "confirm":request.emit("yes",confirm_action)
        "weather":
            sky_cycle=id
            request.emit("weather",id)
        "cycle-study":journal.cycle()
        "retake":journal.retake=not journal.retake
        "thirds":thirds=not thirds
        "toggle-photo":photo_controls=not photo_controls
        "light":
            photo_mods.photo_time=float(id)
            request.emit("lens",photo_mods)
        "fresh","load","recover","export","import":request.emit(group,int(id))
        "continue":request.emit("play",null)
        _:request.emit(key,null)
    match group:
        "slider","best_path":pass
        "flip":cue.emit("toggle_on" if Wild.settings[id] else "toggle_off")
        "choose","option","help_tab","weather","credit":cue.emit("focus")
        "continue":cue.emit("back")
        "feed","hatch","confirm":cue.emit("success")
        _:cue.emit("tap")
    queue_redraw()


func records():
    box_at(1022.,655.)
    panel_title("Lineages","Saved games","library")
    var x=base_x+42.
    var y=base_y+132.
    var wide=width_box-84.
    var col=(wide-36.)/3.
    for i in 3:
        var record=overview[i]
        var id=str(i+1)
        var px=x+i*(col+18.)
        var here=slot==i+1
        var current=not record.is_empty()
        var has_backup=FileAccess.file_exists(Archive.filename(i+1)+".backup")
        slab(px,y,col,391,DARK,JADE if here else EDGE,5)
        cap("Lineage "+id,px+19,y+18.,JADE if here else AU,15)
        if here:align_text("Playing",px+col-16,y+18.,15,JADE,NUM,2)
        var cx=px+col*.5
        if current:
            var g=record.model
            var plan=Wild.book.postureNames.keys().find(g.posture)
            image(Wild.plate("plan"+str(plan)),px+11.,y+43.,col-22.,114.)
            var n=22 if width(record.name,22,TITLE)<col-13. else 17
            align_text(fit(record.name,col-15.,n,TITLE),cx,y+167.,n,IV,TITLE,1)
            align_text(Wild.book.chapters[record.stage].title,cx,y+202.,16,AU,NUM,1)
            var brief="Day %d    ·    %d DNA    ·    %d min"%[record.day,record.dna,record.minutes]
            align_text(brief,cx,y+232.,14,FAINT,BODY,1)
        else:
            glyph("egg",cx,y+107.,56.,MUTED)
            align_text("Empty",cx,y+165.,23,MUTED,TITLE,1)
            align_text("Begin a new lineage.",cx,y+209.,15,MUTED,BODY,1)
        var cmd="continue" if here else "load:"+id if current else "fresh:"+id
        chip(cmd,"Resume" if here else "Load" if current else "New lineage",px+13.,y+269.,col-26.,47.,"play" if current else "add","main" if here else "")
        var buttons=[["import:","upload","Import a save"],["export:","download","Export a copy"],["recover:","revert","Restore the previous save"],["fresh:","restart","Start over in this slot"]]
        for j in buttons.size():
            var b=buttons[j]
            var can=(current if j in [1,3] else has_backup if j==2 else true)
            chip(b[0]+id,"",px+13.+(col-23.)*j*.25,y+329.,(col-23.)*.25-4.,41.,b[1],"ghost" if can else "off",14,b[2])
    paragraph("The game saves automatically as you travel. Export a copy to move a lineage to another Mac. Each slot also keeps its previous save.",x,y+420.,wide-188.,16,DUST,24.,BODY)
    chip("close","Back",base_x+width_box-176.,y+414.,135.,45.,"back")

func ask(s:String,body:String,id:String):
    confirm_action=id
    confirmation=s
    confirmation_text=body
    show_page("confirm")

func confirmation_box():
    box_at(572.,286.)
    panel_title(confirmation,"Confirm")
    paragraph(confirmation_text,base_x+42.,base_y+115.,width_box-84.,17,IV,24.,BODY)
    chip("close","Cancel",base_x+41.,base_y+height_box-83.,211.,47.,"back")
    var end_word="Continue" if not confirm_action.begins_with("fresh") else "Start over"
    if confirm_action.begins_with("retire:"):end_word="Archive herd"
    if confirm_action.begins_with("build_shelter:"):end_word="Build shelter"
    if confirm_action.begins_with("forget:"):end_word="Delete permanently"
    chip("confirm",end_word,base_x+width_box-264.,base_y+height_box-83.,222.,47.,"check","danger" if end_word in ["Start over","Delete permanently"] else "main")

func brood():
    var den=w.ranges.dens[selected_den]
    var job=Wild.RangeBook.INCIDENTS.get(w.ranges.available_jobs.get(selected_den,""),{})
    var available=not job.is_empty() and w.ranges.job.is_empty()
    var offer=w.shelter_offer(selected_den)
    box_at(568.,minf(743.,dims.y-30.) if available else 543.,true)
    var span=width_box-78.
    var x=base_x+39.
    var y=base_y+104.
    var area=Wild.book.regions[Wild.habitat(den.pos)].name
    if gift_host==selected_den:area+="   ·   Gift of 1 sunfruit"
    panel_title(den.title,area,"nest")
    var kind=w.fauna[den.kind]
    circle(Vector2(x+41.,y+48.),41.,Color("ffffff15"))
    disc(w.stock.face(den.kind),Vector2(x+41.,y+48.),41.)
    align_text(kind.name,x+104.,y+4.,22,IV)
    var live=0
    for id in den.adults:
        if w.actors.has(id) and w.actors[id].mode!="dead":live+=1
    var info=den.variant.capitalize()+"   ·   %d adults   ·   %d young"%[live,den.young.size()]
    align_text(info,x+104.,y+39.,16,DUST,BODY)
    var memory=w.ranges.passage.memory(w,selected_den)
    if memory:align_text(fit(memory,span-113.,15,BODY),x+104.,y+65.,15,JADE,BODY)
    y+=108.
    paragraph(Wild.RangeBook.DEN_INFO[den.variant],x,y,span,16,OLD,22.,BODY,0,3)
    y+=77.
    var fed=selected_den in w.p.kin
    var fruits=w.player.fruits
    var can=not fed and fruits>=1 and w.player.pos.distance_to(den.pos)<4.33
    chip("feed","Brood fed" if fed else "Feed brood  ·  1 fruit",x,y,span-120.,46.,"heart" if fed else "fruit","" if can else "off")
    glyph("fruit",x+span-88.,y+23.,21.,AU)
    align_text("%d / 9"%fruits,x+span-17.,y+11.,16,AU,NUM,2)
    y+=61.
    if offer:
        if offer.linked:
            rest_chip(x,y,span*.5-6.,47.)
            chip("shelter_map","Travel",x+span*.5+6.,y,span*.5-6.,47.,"home","green")
        elif offer.ready:
            chip("shelter","Build shelter   ·   %d DNA"%offer.price,x,y,span-120.,46.,"home","",16,"Travel between your nest and other shelters")
            glyph("dna",x+span-88.,y+23.,21.,AU)
            align_text(str(w.player.dna),x+span-17.,y+11.,16,AU,NUM,2)
        else:
            glyph("lock",x+17.,y+21.,20.,MUTED)
            align_text("Shelter",x+41.,y+9.,17,MUTED)
            align_text(fit(offer.reason,span-136.,15),x+span,y+10.,15,DUST,NUM,2)
        y+=65.
    line(x,y,span)
    if available:
        var seconds=ceili(w.ranges.allowance(selected_den,w.ranges.available_jobs[selected_den]))
        align_text("Local encounter",x,y+16.,16,MUTED,NUM)
        align_text("%d s    ·    +%d DNA"%[seconds,w.ranges.payment(w,w.ranges.available_jobs.get(selected_den,""),not selected_den+"_"+w.ranges.available_jobs.get(selected_den,"") in w.p.stories)],x+span,y+16.,16,JADE,NUM,2)
        glyph(job.icon,x+15.,y+70.,27.,AU)
        align_text(fit(job.title,span-45.,23),x+43.,y+53.,23,IV,NUM)
        var text=w.ranges.passage.brief(w,selected_den) if w.ranges.available_jobs[selected_den]=="passage" else job.brief
        paragraph(controls(text),x,y+98.,span,16,DUST,23.,BODY,0,5)
    else:align_text("The nesting grounds are quiet.",x,y+12.,16,MUTED,BODY)
    y=base_y+height_box-80.
    chip("close","Leave",x,y,149.,48.,"back","ghost")
    if available:chip("job","Begin encounter",x+163.,y,span-163.,48.,"play","main")
    else:chip("resident","Open field guide",x+163.,y,span-163.,48.,"book")

func flight_panel():
    var ready=w.has_wings()
    box_at(592.,465.,true)
    var x=base_x+32.
    var y=base_y+27.
    var wide=width_box-64.
    inset(Wild.plate("journey-5"),Rect2(x,y,wide,148.),16.,Vector2(.5,.435),.875)
    label("Starfall",x+21.,y+65.,16,AU,NUM,0,3)
    label("Homeward flight",x+21.,y+89.,31,IV,NUM,0,3)
    y+=171.
    var hint="Fit your new wings in the builder. Apply the change, then return here to take off."
    if ready:hint="Steer with the left stick and tap A to flap. Catch the rising seeds to lift your wings." if pad else "Steer with A and D. Tap Space to flap. Catch the rising seeds to lift your wings."
    paragraph(hint,x,y,wide,17,IV,24.,BODY,0,3)
    y+=84.
    line(x,y,wide)
    glyph("wind",x+14.,y+34.,21.,JADE)
    var award=w.p.windBest>=6
    var message="Best flight    %d / 9"%w.p.windBest if award else "Catch 6 currents"
    align_text(message,x+39.,y+23.,17,IV,NUM)
    align_text("Reward earned" if award else "+36 DNA",x+wide,y+23.,16,JADE if award else AU,NUM,2)
    y=base_y+height_box-83.
    chip("close","Later",x,y,138.,48.,"back")
    chip("depart" if ready else "open_wings","Take flight" if ready else "Fit wings",x+151.,y,wide-151.,48.,"feather","main")

func challenge():
    var entry=Wild.book.trials[selected_trial]
    var repeat=selected_trial in w.p.blooms
    var offer=entry.has("fruit")
    var accent=w.sites[selected_trial].tint.lightened(.17)
    var path_control=selected_trial=="tide" and w.replay_tide.available()
    box_at(582.,558. if offer or path_control else 491.,true)
    var x=base_x+44.
    var y=base_y+39.
    var span=width_box-88.
    var marker="Awakened bloom" if repeat else "Ancient bloom"
    cap(marker,x,y,accent)
    chip("close:header","",x+span-32.,y-8.,36.,36.,"close","ghost")
    y+=45.
    glyph(entry.icon,x+21.,y+21.,39.,accent)
    align_text(entry.title,x+57.,y,32,IV,TITLE)
    y+=78.
    var description=entry.description
    if selected_trial=="star":
        description="Offer four sunfruit and echo Auralis three times, or fight. Jump the rings, dodge each charge and strike when the guard opens."
    if selected_trial=="ember":
        description="Offer three sunfruit and echo Crownfang’s call, or fight. Jump the ring, step out of the charge and bite after the last attack."
    if selected_trial=="tide":
        var limit=57 if Wild.settings.difficulty=="Story" else 44
        var actions="LT to sprint and B to dash" if pad else "Shift to sprint and 3 to dash"
        description="Pass all nine gates in %d seconds. Use %s. Each gate restores your dash."%[limit,actions]
    paragraph(description,x,y,span,18,OLD,27.,BODY)
    y+=134.
    line(x,y,span)
    cap("Record" if repeat and selected_trial=="tide" else "First reward" if not repeat else "Earned",x,y+22.,MUTED,14)
    glyph("trophy",x+13.,y+64.,22.,AU)
    align_text("Best time   ·   %.2f seconds"%w.p.bestTime if repeat and selected_trial=="tide" else w.bloom_label(entry),x+36.,y+52.,17,AU)
    y=base_y+height_box-92.
    if path_control:
        var track=w.replay_tide.enabled
        chip("best_path","Personal best trail    ·    "+("On" if track else "Off"),x,y-66.,span,47.,"route","active" if track else "",16,"Follow the blue trail of your fastest run")
    if offer:
        var need=maxi(0,int(entry.fruit)-w.player.fruits)
        var action="Find %d sunfruit"%need if need else entry.peace
        var tip="Follow the fruit marker, then return here. Open the map to stop tracking." if need else ""
        chip("find_fruit" if need else "challenge:peace",action+"    ·    %d in pouch"%w.player.fruits,x,y-66.,span,47.,"fruit","active",16,tip)
    chip("close","Later",x,y,140.,49.,"back")
    chip("challenge:fight",entry.primary,x+153.,y,span-153.,49.,"bite" if offer else "play","main",16)

func can_try_sails()->bool:
    var part=Wild.book.trials.tide.part
    return w.race_result.get("new_part",false) and w.can_edit and part in w.player.owned and w.form.back!=part

func finish_race():
    var r=w.race_result
    if not r:return
    box_at(551.,441.)
    var x=base_x+40.
    var center=dims.x*.5
    var wide=width_box-80.
    var y=base_y+35.
    var title="Tide Run" if r.success else "Time ran out"
    var accent=AU if r.success else RUST
    glyph("trophy" if r.success else "timer",x+17.,y+16.,32.,accent)
    align_text(title,x+50.,y-3.,26,IV)
    align_text("%d of %d gates"%[r.gates,w.course.size()],x+wide,y+5.,16,MUTED,NUM,2)
    line(x,y+58.,wide)
    align_text("%.2f s"%r.time,center,y+72.,50,IV,NUM,1)
    var comparison="Use Dash again after each gate."
    if r.success:
        comparison="First finish" if r.fresh else "Best   %.2f s"%w.p.bestTime
        if not r.fresh and r.record:comparison="Personal best"
        if not r.fresh and absf(r.delta)>=.005:
            comparison+="    ·    %.2f s "%absf(r.delta)+("faster" if r.delta<0. else "behind")
    align_text(comparison,center,y+149.,17,JADE if r.success and r.record else DUST,NUM,1)
    var first="First finish" if r.get("fresh") else "Reward"
    if r.success:
        var reward="+%d DNA"%r.earned
        if r.fresh:reward=Wild.book.parts[Wild.book.trials.tide.part].title+"    ·    "+reward
        elif r.note.begins_with("Mastery"):reward="Mastered    ·    "+reward
        if can_try_sails():
            chip("try_sails","Try Tide sails",x,y+197.,185.,44.,"waves","active",16,"Preview in the builder")
            reward="Faster swimming    ·    +%d DNA"%r.earned
        else:
            glyph("dna",x+11.,y+219.,20.,AU)
            align_text(first,x+31.,y+207.,16,IV)
        align_text(reward,x+wide,y+207.,16,AU,NUM,2)
    else:
        align_text("Try a lighter frame, or fit fins to cross the water.",center,y+202.,16,DUST,BODY,1)
    if w.replay_tide.available():
        var active=w.replay_tide.enabled
        chip("best_path","Personal best trail    ·    "+("On" if active else "Off"),x,y+252.,wide,43.,"route","active" if active else "",15)
    else:line(x,y+261.,wide)
    chip("retry_tide","Run again",x,base_y+height_box-87.,206.,49.,"restart")
    chip("continue","Keep exploring",x+218.,base_y+height_box-87.,wide-218.,49.,"compass","main")

func ending():
    # Summarize this lineage's choices and give free roam a concrete next step.
    box_at(638.,581.,true)
    var x=base_x+35.
    var span=width_box-70.
    var y=base_y+30.
    inset(family_plate(),Rect2(x,y,span,177.),18.,Vector2(.5,.48),.81)
    label("Creature stage complete",x+24.,y+84.,16,AU,NUM,0,3)
    label("A new generation",x+24.,y+110.,33,IV,NUM,0,3)
    y+=196.
    var name=fit(w.player.name,264.,20)
    align_text(name,x,y,20,IV,NUM)
    align_text("Day %d"%w.days,x+span,y+2.,17,MUTED,NUM,2)
    var phrase={"practice":"You learned to use your new anatomy.","events":"You helped another family survive.","fossil":"You found traces of the island’s past."}.get(w.p.first_route,"You made a home on the island.")
    var ending="Your three young share your markings. Return to the nest to see them grow with each change you make."
    if w.p.colossus>=2:ending="Your three young share your markings. The river is quiet again. Visit Longwater and see who’s returned."
    paragraph(phrase+" "+ending,x,y+43.,span,16,DUST,23.,BODY,0,3)
    y+=135.
    line(x,y,span)
    var score=[[str(w.p.seen.size()),"Species"],[str(w.p.friendships.size()),"Friends"],[str(w.p.songs),"Duets"],["%.1f km"%(w.p.distance*.001),"Travelled"]]
    for i in score.size():
        var at=x+(i+.5)*span/score.size()
        align_text(score[i][0],at,y+18.,24,IV,NUM,1)
        align_text(score[i][1],at,y+55.,15,MUTED,BODY,1)
    line(x,y+95.,span)
    chip("after_story","New goals",x,base_y+height_box-87.,203.,49.,"story","")
    chip("continue","Keep exploring",x+218.,base_y+height_box-87.,span-218.,49.,"compass","main")

func collapse():
    var refuge=w.shelter_rescue()
    var rematch=w.can_retry_guardian()
    var height=(391. if not refuge else 451.)+(60. if rematch else .0)
    box_at(569.,height)
    var center=dims.x*.5
    var x=base_x+39.
    var wid=width_box-78.
    var y=base_y+34.
    var source=w.rescue_note.get("kind","")
    var title="You fell in the wild"
    var cause="Give yourself room to recover before you return."
    if source=="colossus":
        title="The Colossus struck"
        cause="Dodge the falling limbs. Jump as the wave reaches your feet, then sing during the pause."
    elif source=="hunger":cause="Use Sense to find nearby berries, sunfruit and meat."
    elif source in w.fauna:
        var animal=w.fauna[source]
        title=fit("Struck by "+animal.name,wid,27)
        if source in ["warden","solstice"]:cause="Dash to the side as the charge begins. Jump over the wave and attack while the guardian recovers."
        elif animal.temper=="hunter":cause="Offer a sunfruit to calm a hunter. If it charges, dash sideways and keep running."
        else:cause="Step away from the herd and let your stamina refill between dashes."
    if rematch:
        match w.rescue_note.get("tell",""):
            "wave":cause="Jump as the ring reaches your feet. Check for a second wave before moving in to bite."
            "charge":cause="Step out of the lane when it stops turning. Bite as the guardian rests."
    cap("Recovery",center,y,RUST,15,1)
    align_text(title,center,y+37.,27,IV,NUM,1)
    paragraph(cause,center,y+94.,wid,17,DUST,24.,BODY,1,3)
    line(x,y+182.,wid)
    var toll=w.rescue_note.get("toll",{})
    var note="DNA, parts and discoveries kept"
    if toll:
        note="%s took %d of your DNA"%[toll.name,toll.loss] if toll.loss else "%s is your rival now"%toll.name
        if toll.drove_off:note+=" and drove off "+toll.drove_off
        cause_line(toll,center,y,wid)
    align_text(fit(note,wid,16),center,y+198.,16,RUST if toll else JADE,NUM,1)
    var cost="Recovery costs one sunfruit." if w.player.fruits else "You can recover without fruit."
    if rematch:cost="A rematch is free. Waking elsewhere costs 1 sunfruit." if w.player.fruits else "Challenge again or offer a song if you have enough fruit."
    align_text(cost,center,y+223.,15,MUTED,BODY,1)
    if refuge:
        var dist=roundi(w.player.pos.distance_to(refuge.pos))
        chip("refuge","Wake at "+refuge.title+"    ·    %d m"%dist,x,y+270.,wid,47.,"nest")
    var last=base_y+height_box-84.
    chip("rescue","Wake at home",x,last-(60. if rematch else 0.),wid,48.,"home","" if rematch else "main")
    if rematch:chip("rematch","Retry or sing",x,last,wid,48.,"restart","main")

func cause_line(toll:Dictionary,center:float,y:float,wid:float):
    var row="Beat it or befriend it to win back %d DNA."%toll.held if toll.held else "It gets tougher each time it beats you."
    align_text(fit(row,wid,15),center,y+152.,15,AU,BODY,1)

# Twenty-four marks of a life lived, with the rival on top while there is one.
func feats():
    const F=preload("res://simulation/feats.gd")
    var foe=w.p.nemesis
    var strip=84. if foe else 0.
    box_at(minf(1040.,dims.x-40.),minf(610.+strip,dims.y-24.))
    panel_title("Feats","%d of %d"%[w.p.feats.size(),F.INDEX.size()],"trophy")
    var x=base_x+36.
    var span=width_box-72.
    var y=base_y+104.
    if foe:
        var info=w.fauna[foe.kind]
        slab(x,y,span,72.,Color("4a2a27"),K.CLEAR,14)
        disc(w.stock.face(foe.kind),Vector2(x+40.,y+36.),27.)
        arc(Vector2(x+40.,y+36.),28.,RUST,1.,2.)
        align_text(w.Nemesis.title(w.p),x+84.,y+11.,20,IV)
        var story="%s   ·   Level %d   ·   Beat you %s"%[info.name,w.Skills.level(info),"once" if foe.wins==1 else "%d times"%foe.wins]
        if foe.dna:story+="   ·   Holding %d DNA"%foe.dna
        align_text(fit(story,span-270.,15),x+84.,y+39.,15,DUST,BODY)
        chip("track_rival","Track rival",x+span-166.,y+15.,150.,42.,"claw","main")
        y+=strip
    var ids=F.INDEX.keys()
    var wide=(span-24.)/3.
    var tall=(base_y+height_box-22.-y)/8.
    for i in ids.size():
        var id=ids[i]
        var r=F.INDEX[id]
        var done=id in w.p.feats
        var left=x+(i%3)*(wide+12.)
        var top=y+floorf(i/3.)*tall
        var mid=top+(tall-7.)*.5
        slab(left,top,wide,tall-7.,Color("3a382c") if done else Color("20302f"),K.CLEAR,12)
        circle(Vector2(left+28.,mid),17.,Color("56492f") if done else Color("2b3b3b"))
        glyph(r[2],left+28.,mid,19.,AU if done else FAINT)
        align_text(r[0],left+56.,mid-20.,16,IV if done else DUST)
        align_text(fit(r[1],wide-112.,14),left+56.,mid+2.,14,MUTED,BODY)
        if done:glyph("check",left+wide-22.,mid,17.,AU)
        elif F.goal(id)>1:align_text("%d / %d"%[mini(F.count(w,id),F.goal(id)),F.goal(id)],left+wide-13.,mid-9.,14,MUTED,NUM,2)

func inventory():
    box_at(584.,553.)
    panel_title("Forager’s pouch","Supplies","jar")
    var x=base_x+43.
    var y=base_y+131.
    var span=width_box-86.
    var rows=[
        ["dna","%d DNA"%w.player.dna,"Earn DNA by discovering animals, hunting, singing and visiting nests. Spend it on new body parts."],
        ["fruit","%d of 9 sunfruit"%w.player.fruits,"Eat one here for up to %d food, feed a brood or offer it to a wary animal with "%w.snack_size()+("D-pad Down" if pad else "R")+"."],
        ["shell","%d of %d fossils"%[w.p.fossils.size(),w.fossil_count],"Dig up spirals to earn DNA. Use Sense to find them or turn on the fossil layer on your map."]]
    for a in rows:
        glyph(a[0],x+21.,y+35.,36.,AU)
        align_text(a[1],x+64.,y,18,IV)
        paragraph(a[2],x+64.,y+29.,span-65.,15,DUST,21.,BODY)
        y+=98.
    var food_level=clampf(w.player.food,.0,100.)
    var bar=base_y+height_box-120.
    glyph("meat",x+11.,bar+6.,21.,AU)
    slab(x+33.,bar+3.,span-151.,7.,Color("304043"),K.CLEAR,4)
    if food_level>=1.:slab(x+33.,bar+3.,(span-151.)*food_level*.01,7.,JADE if food_level>34. else AU,K.CLEAR,4)
    align_text("Food    %d%%"%roundi(food_level),x+span,bar-4.,15,IV,NUM,2)
    var title="Eat 1 sunfruit"
    if not w.player.fruits:title="No sunfruit"
    elif food_level>=99.:title="Already full"
    elif not w.can_snack():title="Eat when safe" if w.battle>.0 or w.trial or w.epic.music else "Wait a moment"
    var col=(span-14.)*.5
    chip("snack",title,x,base_y+height_box-85.,col,48.,"fruit","main" if w.can_snack() else "off")
    chip("parts","Open Parts",x+col+14.,base_y+height_box-85.,col,48.,"claw","" if w.can_edit else "off")

func photo():
    if not photo_controls:return
    var span=314.
    var x=dims.x-span-31.
    var y=29.
    if thirds:
        for i in [1.,2.]:
            var c=Color(IV,.429)
            draw_line(Vector2(dims.x*i/3.,0),Vector2(dims.x*i/3.,dims.y),c,1.,true)
            draw_line(Vector2(0,dims.y*i/3.),Vector2(dims.x,dims.y*i/3.),c,1.,true)
    journal.banner(self)
    slab(x,y,span,611.,Color("0b191ae8"),EDGE,5,1,true)
    x+=24.;span-=48.
    cap("Photo mode",x,y+23.,JADE,16)
    chip("close","",x+span-26.,y+15.,34.,34.,"close","ghost",16,"End photo mode")
    for i in LENS_ROWS.size():
        var row=LENS_ROWS[i]
        var n=row[0]
        y+=74.
        var v=photo_mods[n]
        if photo_row==i:slab(x-10.,y-6.,span+20.,69.,Color("314a48a6"),JADE,13,1)
        align_text(row[1],x,y,15,JADE if i==photo_row else IV)
        var t="%d°"%roundi(v) if n=="photo_fov" else "%d°"%roundi(rad_to_deg(v)) if n=="roll" else "%d%%"%roundi(v*100.) if n=="aperture" else clock_label(v*1440.,true)
        slider_row(n,x+2.,y+26.,span-3.,v,row[2],row[3],t)
    y+=84.
    if photo_row==4:slab(x-10.,y-6.,span+20.,121.,Color("314a48a6"),JADE,13,1)
    align_text("Weather",x,y,15,JADE if photo_row==4 else IV)
    var names=WEATHER_CHOICES
    for j in names.size():
        var op=names[j]
        chip("weather:"+op,op,x+(j%2)*(span+6)*.5,y+31.+41.*floor(j/2.),(span-6)*.5,36.,"","active" if sky_cycle==op else "",14)
    y+=123.
    chip("thirds","Grid",x,y,(span-6)*.5,37.,"grid","active" if thirds else "",14)
    chip("toggle-photo","Hide",x+(span+6)*.5,y,(span-6)*.5,37.,"eye","",14)
    chip("snap","Save photo",x,y+52.,span,48.,"camera","main")
    var legend="Drag  Orbit    ·    WASD  Pan    ·    Q / E  Height    ·    Arrows  Adjust    ·    F  Focus    ·    C  Reset"
    if pad:legend="RS  Orbit    ·    LS  Pan    ·    LT / RT  Zoom    ·    D-pad  Adjust    ·    Y  Focus    ·    X  Hide    ·    A  Save"
    slab(30.,dims.y-88.,width(legend,15)+43.,56.,GLASS,EDGE,5)
    align_text(legend,51.,dims.y-71.,15,IV)


# These are two destinations on the island clock. Selection, drawing and
# confirmation all ask the simulation for the same absolute wake times.
func rest_panel():
    box_at(620.,421.)
    var site=w.Shelters.rest_site(w)
    var place="Home nest" if site==w.Shelters.HOME else w.ranges.dens[site].title if site else "Away from shelter"
    var now="Day %d   ·   %s"%[w.days,clock_label(w.day*1440.,true)]
    panel_title("Sleep until",place+"   ·   "+now,"nest")
    var x=base_x+40.
    var y=base_y+116.
    var span=width_box-80.
    var reason=w.Shelters.rest_reason(w)
    if not reason:
        var pick="D-pad" if pad else "←  →"
        var accept="A" if pad else "Return"
        var end=x+span-55.
        var left=end-width("Sleep",15)-8.-maxf(23.,width(accept,14)+13.)
        keycap(accept,left,base_y+62.,14,23,MUTED)
        align_text("Sleep",end,base_y+62.,15,MUTED,NUM,2)
        left-=18.
        align_text("Choose",left,base_y+62.,15,MUTED,NUM,2)
        keycap(pick,left-width("Choose",15)-width(pick,14)-21.,base_y+62.,14,23,MUTED)
    var wide=(span-16.)*.5
    rest_card("dawn",x,y,wide,not reason)
    rest_card("night",x+wide+16.,y,wide,not reason)
    var c=base_x+width_box*.5
    if reason:
        align_text(reason,c,y+198.,17,AU,NUM,1)
    elif w.outing.active:
        align_text("Sleep ends this outing. Your yearling will return home.",c,y+198.,16,AU,BODY,1)
    else:
        align_text("Wake with full stamina. Health and food stay the same.",c,y+198.,16,IV,BODY,1)
    line(x,y+240.,span)
    glyph("fish",x+13.,y+267.,21.,AQUA)
    var hint="Call from the water near a Veilray at night to learn Coldlight."
    if w.p.coldlight:hint="Veilrays answer calls in the water between 18:30 and 05:30."
    align_text(hint,x+37.,y+256.,15,MUTED,BODY)

func rest_card(when:String,x:float,y:float,span:float,safe:bool):
    var wake=w.Shelters.wake_time(w,when)
    var available=safe and wake.minutes>0
    var dawn=when=="dawn"
    var tone=SHINE if dawn else Color("a8d9ed")
    var fill=Color("302c26") if dawn else Color("1d2e39")
    var id="sleep:"+when
    var hot=available and hit(id,Rect2(x,y,span,180.))
    if hot:fill=fill.lightened(.084)
    if hot and down==id:fill=fill.darkened(.146)
    if not available:
        tone=MUTED
        fill=PANE
    slab(x,y,span,180.,fill,tone if hot else Color(tone,.22),19,2 if hot else 1)
    var c=x+.5*span
    # Two small illuminated horizons, drawn at the actual interface scale.
    var event=Vector2(c,y+35.)
    glyph("sun" if dawn else "moon",c,y+34.,32.,tone)
    for side in [-1.,1.]:
        for j in 13:
            var q=event+Vector2((23.+j*5.)*side,.0)
            var alpha=.11+.38*(1.-j/13.)
            draw_line(q,q+Vector2(side*5.,.0),Color(tone,alpha),1.,true)
        if dawn:
            draw_line(event+Vector2(24.*side,5.),event+Vector2(49.*side,5.),Color(tone,.24),1.,true)
        else:
            circle(event+Vector2(31.*side,7.*side),1.5,tone)
            circle(event+Vector2(51.*side,-9.*side),1.05,Color(tone,.7))
    align_text("Sunrise" if dawn else "Nightfall",c,y+55.,18,tone,NUM,1)
    align_text(clock_label(wake.time,true),c,y+77.,38,IV if available else FAINT,NUM,1)
    var duration="Day %d   ·   in %s"%[wake.day,clock_label(wake.minutes)] if wake.minutes else "Now"
    align_text(duration,c,y+135.,16,OLD if available else FAINT,NUM,1)

func nursery():
    var offer=w.next_upgrade()
    if not offer:return
    box_at(542.,555.,true)
    panel_title("Home nest","Sunpetal Vale","nest")
    rest_chip(base_x+width_box-273.,base_y+26.,185.,43.)
    var x=base_x+42.
    var y=base_y+115.
    var span=width_box-84.
    var fruits=w.player.fruits
    var total=w.family_count
    slab(x,y,span,89.,Color("22302e"),Color("40534a"),5)
    for i in 3:
        var c=JADE if i<total else AU if i==total else FAINT
        var p=Vector2(x+39.+i*48.,y+44.)
        circle(p,21.,Color("152321"))
        arc(p,21.,c if i==total else EDGE,1.,1.21)
        glyph("paw" if i<total else "egg",p.x,p.y,22,c)
    align_text("One yearling" if total else "Three eggs",x+177,y+15.,18,IV)
    align_text("Rested and fed" if total else "Health restored",x+177,y+46.,15,JADE,BODY)
    y+=119.
    cap("Next generation",x,y,AU,15)
    glyph("fruit",x+span-69.,y+11.,22.,AU)
    align_text("%d / 9"%fruits,x+span,y,16.,AU,NUM,2)
    align_text(offer.title,x,y+37.,24,IV,TITLE)
    paragraph(offer.description,x,y+84.,span,16,DUST,24.,BODY)
    var bottom=base_y+height_box-88.
    line(x,bottom-72.,span)
    glyph("check" if offer.ready else "lock",x+12,bottom-39.,19.,JADE if offer.ready else FAINT)
    align_text("Ready to hatch" if offer.ready else offer.reason,x+34.,bottom-51.,15,JADE if offer.ready else DUST,BODY)
    chip("close","Later",x,bottom,146.,48.,"back")
    chip("hatch:"+str(offer.tier),"Hatch   ·   %d sunfruit"%offer.price,x+158.,bottom,span-158.,48.,"hatch","main" if offer.ready else "off")

func tick(dt:float):
    super.tick(dt)
    if page=="album":
        counter+=dt
        if counter>.106:
            counter=.0
            queue_redraw()

func album():
    box_at(1010.,664.)
    panel_title("Music of Starfall","Original soundtrack","music")
    var x=base_x+43.
    var y=base_y+122.
    var offset=x+413.
    var col=width_box-456.-42.
    var active_id=soundscape.album_track
    var k=Album.CUES[active_id]
    var voice=soundscape.solo
    var length=voice.stream.get_length()
    var at=voice.get_playback_position()
    var pause=soundscape.hold
    var n=Album.CUES.size()
    var dry=not Wild.settings.sound or Wild.settings.music<=.001
    var state="Muted in Settings" if dry else "Paused" if pause else "Now playing"
    var middle=x+180.
    var center=Vector2(middle,y+135.)
    var selected=["glint","grazer","zephyr","cinder","vesper","warden","leviathan","ridgeback","solstice"][active_id]
    disc(Wild.plate("starfall"),center,130.,Vector2(.495,.468),.39,.0,Color(.651,.887,.918,.428))
    circle(center,130.,Color("05182055"))
    arc(center,130.,EDGE,1.,1.73)
    for j in 88:
        var d=Vector2.UP.rotated(TAU*float(j)/88.)
        draw_line(center+d*121.,center+d*(127. if j%4 else 130.),BROWN,1.1,true)
    disc(w.stock.face(selected),center,115.,Vector2(.5,.5),.49)
    arc(center,136.,AU,at/maxf(.1,length),2.7)
    tile(center+Vector2.UP.rotated(TAU*at/maxf(.01,length))*136.,4.,AU,DARK)
    y+=291.
    cap(state,middle,y,JADE if not dry else AU,14,1)
    align_text(k[0],middle,y+28.,23,IV,TITLE,1)
    slider_row("position",x+4.,y+71.,422.,at,0.,length,"")
    align_text(Album.timestamp(at),x+4.,y+104.,14,DUST,NUM)
    align_text(Album.timestamp(length),x+349.,y+104.,14,DUST,NUM,2)
    chip("transport:-1","",middle-119.,y+133.,60.,50.,"left","",16,"Previous track")
    chip("transport:play","",middle-46.,y+133.,92.,50.,"play" if pause else "pause","main",16,"Play or pause   ·   Space")
    chip("transport:1","",middle+59.,y+133.,60.,50.,"right","",16,"Next track")
    y=base_y+107.
    var total=0.
    for j in n:
        var item=Album.CUES[j]
        var key="listen:"+str(j)
        var secs=soundscape.tracks[item[2]].stream.get_length()
        total+=secs
        var chosen=active_id==j
        var hot=hit(key,Rect2(offset,y,col,53.))
        if chosen or hot:slab(offset,y,col,53.,Color("29413c") if chosen else OLIVE,EDGE,4,1)
        var tone=AU if chosen else IV
        if chosen or hot:glyph("pause" if chosen and not pause else "play",offset+25.,y+28.,18.,tone)
        else:align_text("%02d"%(j+1),offset+24.,y+18.,16,MUTED,NARROW,1)
        align_text(item[0],offset+54.,y+5.,17,tone)
        align_text(item[1],offset+54.,y+27.,14,JADE if chosen else MUTED,BODY)
        align_text(Album.timestamp(secs),offset+col-18.,y+17.,16,tone,NUM,2)
        y+=55.
        if not chosen:line(offset+11,y-1,col-22.,Color(EDGE,.177))
    align_text(str(n)+" tracks     ·     "+Album.timestamp(total),offset+11.,y+12.,15,FAINT,BODY)
    align_text("Esc to return",offset+col-18.,y+12.,15,JADE,BODY,2)

func compose_license(index:int,span:float):
    if index in license_text:return
    var source=FileAccess.get_file_as_string("res://assets/"+CREDITS[index])
    var rows=PackedStringArray()
    for paragraph_text in source.split("\n"):
        var s=paragraph_text.replace("\t","    ")
        while width(s,15,BODY)>span and s.length()>1:
            var low=1
            var high=s.length()
            while high-low>1:
                var n=(low+high)>>1
                if width(s.left(n),15,BODY)>span:high=n
                else:low=n
            var split=s.left(low).rfind(" ")
            if split<=0:split=low
            rows.append(s.left(split))
            s=s.substr(split)
        rows.append(s)
    license_text[index]=rows

func credits():
    box_at(1076.,711.)
    panel_title("Credits & licenses","Bloomwild   /   "+ProjectSettings.get_setting("application/config/version"),"info")
    var x=base_x+42.
    var span=width_box-84.
    var wide=span-243.
    var y=base_y+116.
    var right=x+224.
    var list=right+12.
    line(x,y,span)
    y+=19.
    cap("Tools and assets",x,y,AU,15)
    for i in SOURCES.size():
        var name_of="Godot" if i==0 else SOURCES[i]
        chip("credit:"+str(i),name_of,x,y+40.+i*46.,191.,40.,"","active" if i==license_page else "",15)
    line(x,y+384.,190.)
    cap("Production",x,y+408.,AU,15)
    paragraph("Made in Blender and Godot. Original score and wildlife audio created with OpenAI Sound.",x,y+444.,190.,14,FAINT,21.,BODY)
    var h=21.7
    var rows_per=20
    var viewport=Rect2(right,y+2.,wide+18.,h*rows_per+31.)
    slab(viewport.position.x,viewport.position.y,viewport.size.x,viewport.size.y,Color("0a1517"),EDGE,5)
    compose_license(license_page,wide-35.)
    var rows=license_text[license_page]
    row_max=maxi(0,rows.size()-rows_per)
    top=clampi(top,0,row_max)
    for i in mini(rows_per,rows.size()-top):
        align_text(rows[top+i],list+5.,y+17.+h*i,15,IV if top+i==0 else DUST,BODY)
    if row_max>0:
        var sc=viewport.size.y-22.
        var size_y=maxf(18.,sc*rows_per/rows.size())
        slab(viewport.end.x-11.,y+13.,5.,sc,OLIVE,K.CLEAR,2)
        slab(viewport.end.x-11.,y+13.+(sc-size_y)*top/row_max,5.,size_y,AU,K.CLEAR,2)
    y=viewport.end.y+23.
    chip("paper:-19","",right,y,48.,40.,"up","" if top>0 else "off",16,"Page Up")
    chip("paper:19","",right+56.,y,48.,40.,"down","" if top<row_max else "off",16,"Page Down")
    align_text("%d – %d   /   %d"%[top+1,mini(rows.size(),top+rows_per),rows.size()],right+126.,y+9.,15,MUTED,BODY)
    chip("close","Done",x+span-153.,y,153.,40.,"check","main")
