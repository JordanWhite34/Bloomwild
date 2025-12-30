extends RefCounted
# One vocal tract for the character, studio, pack and every population.
# Only overrides are stored in a recipe. Earlier saves inherit natural
# resonances from mass, skull shape, mouthparts and secondary organs.
const CATALOG={
    "stone":["Rumble","Full chest, low nasal moan"],
    "hollow":["Hoot","Two resonant, rising pulses"],
    "snarl":["Growl","Open jaw and rough larynx"],
    "horn":["Bugle","A long call across the valley"],
    "trumpet":["Trumpet","Air forced through a trunk"],
    "tide":["Ripple","Water and air in a throat sac"],
    "reed":["Pipe","Bill clack and falling whistle"],
    "hawk":["Shriek","Piercing flight call"],
    "click":["Chatter","Quick, hard mandible clicks"],
    "rattle":["Rattle","Dry stridulation"],
    "air":["Huff","A single sharp exhalation"],
    "purr":["Purr","Soft double growl"],
    "titan":["Bellow","Deep, sustained overtones"]}
const BOUNDS={"pitch":[-6.,6.,.0],"body":[.0,1.,.383]}
static var profiles={}
static var syllables={}

# A wild call is a small description of the actual voice at a field
# encounter. A later population change cannot silently change that sample.
static func trace(record)->Dictionary:
    if not record is Dictionary:return {}
    for key in ["type","second"]:
        if not record.get(key) is String or not record[key] in CATALOG:return {}
    if record.type==record.second:return {}
    for key in ["pitch","layer_pitch","color"]:
        var v=record.get(key)
        if not (v is float or v is int) or not is_finite(v):return {}
    return {"type":record.type,"second":record.second,
        "pitch":snappedf(clampf(record.pitch,.519,1.936),.0001),
        "layer_pitch":snappedf(clampf(record.layer_pitch,.557,1.974),.0001),
        "color":snappedf(clampf(record.color,.0,1.),.001)}

static func recording(data:Dictionary)->Dictionary:
    var sample=trace(data)
    if sample:
        sample.duration=shape(sample.type).seconds/sample.pitch
        sample.hatch=false
    return sample

static func imitate_voice(g:Dictionary,sample:Dictionary,scale:float)->Dictionary:
    var note=trace(sample)
    if not note:return {}
    var body=g.duplicate()
    body.erase("call")
    var natural=character(body,scale)
    var steps=12.*log(note.pitch/natural.pitch)/log(2.)
    return clean({"register":note.type,"second":note.second,"pitch":snappedf(steps,.25),"body":note.color})

static func clean(data)->Dictionary:
    var out={}
    if not data is Dictionary:return out
    if data.get("register") is String and data.register in CATALOG:out.register=data.register
    if out.has("register") and data.get("second") is String and data.second in CATALOG and data.second!=out.register:
        out.second=data.second
    for key in BOUNDS:
        var v=data.get(key)
        if (v is float or v is int) and is_finite(v):
            var limits=BOUNDS[key]
            var value=snappedf(clampf(v,limits[0],limits[1]),.001)
            if absf(value-limits[2])>.0001:out[key]=value
    return out

static func store(g:Dictionary,record:Dictionary):
    var result=clean(record)
    if result:g["call"]=result
    else:g.erase("call")

static func signature(g:Dictionary)->String:
    if g.get("ridgeBill",false) and g.get("colossus",false):return "titan"
    match g.form.mouth:
        "raker","sieve":return "tide"
        "croc","fangs":return "snarl"
        "shears":return "click" if g.nose=="none" else "rattle"
        "borer":return "rattle"
        "beak","pick","nut":return "hawk" if g.form.back=="wings" else "reed"
        "tusks":return "horn" if g.form.bulk>1.023 else "trumpet"
        "sip":return "horn" if g.neck>1.017 else "trumpet"
    if g.cranium in ["feline","hound"]:return "purr"
    if g.cranium in ["lance","flat","shelf"] or g.form.bulk<.923:return "hollow"
    if g.cranium=="shield":return "air"
    return "stone"

static func shape(key:String)->Dictionary:
    if not profiles:profiles=JSON.parse_string(FileAccess.get_file_as_string("res://sound/calls.json"))
    return profiles[key]

static func contour(id:String)->Dictionary:
    if not syllables:
        syllables=JSON.parse_string(FileAccess.get_file_as_string("res://sound/phrasing.json"))
    return syllables.get(id,{})

static func jaw(call:Dictionary,at:float)->float:
    if not call or at<.0:return .0
    var singing=call.has("song")
    var data=contour(call.song) if singing else shape(call.type)
    if not data:return .0
    var curve=data.level
    var phase=at*(60. if singing else 30.)*call.pitch
    var j=floori(phase)
    if j>=curve.size()-1:return .0
    var open=lerpf(curve[j],curve[j+1],phase-j)/255.
    return .55*open if call.type in ["air","purr","rattle"] else open

static func character(g:Dictionary,scale=1.,seed_value=.5,immaturity=.0)->Dictionary:
    var tweaks:Dictionary=g.get("call",{})
    var tone=tweaks.get("register",signature(g))
    var undertone="air"
    if tone in ["air","stone","horn","snarl","trumpet","titan"]:undertone="purr"
    for d in g.decorations:
        if d.type in ["shears","borer","pincer"]:undertone="rattle"
        if d.type in ["maw","croc","fangs"]:undertone="snarl"
        if d.type in ["beaklet","pick"]:undertone="reed"
        if d.type in ["gills","sieve","raker"]:undertone="tide"
        if d.type in ["sip","proboscis"]:undertone="trumpet"
    if tweaks.has("second") and tweaks.second in CATALOG:undertone=tweaks.second
    if undertone==tone:undertone="air" if tone!="air" else "purr"
    # A wider air sac lowers the formant of the underlying voice.
    var resonance=g.get("airSac",.231)-.231
    var chamber=(.523*g.throat+.297*g.neck+.18*g.form.head)*exp(.237*resonance)
    var heft=.231*g.form.length+.594*g.form.bulk+.175*g.mass
    var semitones=tweaks.get("pitch",.0)+1.1*(seed_value-.5)+4.06*immaturity
    var depth=clampf(1.038*pow(chamber,-.436)*pow(heft,-.327)*pow(clampf(scale,.43,4.9),-.324),.594,1.492)
    var pitch=clampf(depth*pow(2.,semitones/12.),.519,1.936)
    var body=tweaks.get("body",.383)
    var filter=clampf(.963-.104*resonance+.28*(g.muzzleWidth-1.)-.139*(g.form.head-.91),.77,1.24)
    var seconds=shape(tone).seconds/pitch
    return {"type":tone,"pitch":pitch,"duration":seconds,"second":undertone,
        "color":body,"layer_pitch":clampf(pitch*filter,.557,1.974),"hatch":immaturity>.39}

static func animal(w,a:Dictionary)->Dictionary:
    var mature=w.fauna[a.kind].size
    var is_young=a.role=="young"
    var child=clampf(1.69*(1.-a.size/maxf(.17,mature)),.19,1.) if is_young else .0
    return character(w.stock.animal(a),maxf(mature*.733,a.size),a.seed,child)

# One calculation supplies both the recording and the motion, including
# when audio is muted. Pitch varies much less than one interval across
# species, so that the answer recognisably echoes the lead.
static func phrase(w,d:Dictionary,key:int,reply:bool,seconds:float)->Dictionary:
    var singer=d.get("animal",{})
    var voice={}
    if reply:voice=character(w.player.model,w.scale)
    elif singer and singer.get("kind") in w.fauna:voice=animal(w,singer)
    var id="song_"+voice.get("type","grove")+str(key)
    var pace=clampf(pow(.524/clampf(seconds,.373,.82),.194),.938,1.064)
    var pitch=clampf(pow(voice.get("pitch",1.),.114),.957,1.043)*pace
    var span=.484 if not voice else contour(id).get("seconds",.617)
    voice.song=id
    voice.pitch=pitch
    voice.duration=span/pitch
    return voice

static func sing(w,d:Dictionary,key:int,reply:bool,seconds:float,in_time=false):
    var singer=w.b if reply else d.get("animal",{})
    var voice=phrase(w,d,key,reply,seconds)
    if singer and singer.get("mode")!="dead":
        singer.vocal=voice
        singer.vocal_at=w.clock
    w.emit("note",{"key":key,"reply":reply,"seconds":seconds,"in_time":in_time,"voice":voice})

static func end_phrase(w,d:Dictionary):
    if not d:return
    for singer in [w.b,d.get("animal",{})]:
        if singer and singer.get("vocal",{}).has("song"):
            singer.erase("vocal")
            singer.erase("vocal_at")
            singer.sing=.0

static func utter(w,source:Dictionary,gain:float=.71):
    var user=is_same(source,w.player)
    var note=character(w.player.model,w.scale) if user else animal(w,source)
    return voice_note(w,source,note,user,gain)

# In a shell garden, three nearby foragers take turns singing the shell's
# pitch. Answer in the same register as the player's own anatomy. The
# rising four-note pattern uses hum, a raised hum, trill and chirp.
static func imitate(w,source:Dictionary,index:int,bell:float,gain:float):
    var user=is_same(source,w.player)
    var note=character(w.player.model,w.scale) if user else animal(w,source)
    var key=[2,2,1,0][index]
    var ratio=[1.3348399,1.,.6674199][key]
    note.song="song_"+note.type+str(key)
    note.pitch=bell/ratio*clampf(pow(note.pitch,.023),.989,1.011)
    note.duration=contour(note.song).seconds/note.pitch
    note.shell=true
    return voice_note(w,source,note,user,gain)

static func voice_note(w,source:Dictionary,note:Dictionary,user:bool,gain:float):
    var location=Vector2.INF if user else source.pos
    if not user:note.owner_id=source.get("id","")
    else:note.player_call=true
    var owner=w.b if user else source
    owner.vocal=note
    owner.vocal_at=w.clock
    note.at=location
    note.gain=gain
    note.altitude=w.b.y+1.16*w.scale if user else source.y+source.size*1.27
    w.emit("cry",note.duplicate())
    return note

static func motion(actor:Dictionary,time:float,fallback=.0)->float:
    if actor.get("mode")=="dead" or actor.get("hp",1.)<=.0:return .0
    if actor.has("vocal"):
        var age=time-actor.vocal_at
        if age>=.0 and age<=actor.vocal.duration:
            if actor.vocal.has("song"):return jaw(actor.vocal,age)
            return maxf(jaw(actor.vocal,age),fallback*.286)
    return fallback

static func inherit(g:Dictionary,donor:Dictionary,t:float):
    var target=g.get("call",{}).duplicate()
    var from=donor.get("call",{})
    if t>=.5:
        if "register" in from:target.register=from.register
        else:target.erase("register")
        if "second" in from:target.second=from.second
        else:target.erase("second")
    for key in BOUNDS:
        var native=BOUNDS[key][2]
        target[key]=lerpf(target.get(key,native),from.get(key,native),t)
    store(g,target)

# A contact call can get an answer across a valley. It is never a bond
# attempt, a heal, a substitute for a song or a free map discovery.
var speaker=""
var target=""
var after=.0
var ready=.0
var until=.0
var origin=Vector2.ZERO
var animal_name=""
# Actors move after calls during the simulation step. The compass and
# sound source both read the current physical position of the singer.
var caller={}
var side:Vector2:
    get:return caller.get("pos",Vector2.ZERO)
var familiar=false
var strength=.0
var quiet_until=.0

func clear():
    speaker=""
    caller={}
    target=""
    after=.0
    until=.0
    animal_name=""
    strength=.0

func field(w)->bool:
    return not w.duet and not w.down and not w.trial and not w.epic.active and w.battle<=0. and not w.nacre.active and not w.tailwind.active

# A diffuse valley reply can be heard well outside the reach of an
# ordinary animal. Preserve its bearing and close-range movement while
# bringing distant calls inside the listener's 3D attenuation radius.
# Use the same projection at playback and as either animal moves.
static func response_position(w,a:Dictionary)->Vector3:
    var pos=w.player.pos
    var offset=a.pos-pos
    var altitude=a.y+a.size*1.27
    var r=offset.length()
    if r>10.:
        var extra=r-10.
        var reach=10.+minf(9.91,.05*extra+.95*extra/(1.+extra/2.61))
        offset*=reach/r
        var high=w.b.y+2.1+clampf(altitude-w.b.y,-5.,6.)*.429
        altitude=lerpf(altitude,high,smoothstep(10.,18.,r))
    return Vector3(pos.x+offset.x,altitude,pos.y+offset.y)

func available(a:Dictionary)->bool:
    return not a.ally and a.role not in ["young","raider"] and not a.asleep and a.mode not in ["dead","bond","bolt","guard","lunge","rest","windup","stalk"] and a.aggro<=0. and a.pain<=0. and a.retreat<=.0 and not a.boss and not a.has("crossing")

func hail(w):
    if not field(w) or w.clock<ready:return
    clear()
    var phrase=utter(w,w.player,.841)
    w.events.back().contact=true
    var radius=clampf(81.+w.voice_range*2.62,96.,182.)
    if w.p.finished and w.Journal.calls_heard(w.p)>=6:radius+=40.
    origin=w.player.pos
    var view=Wild.dir(w.camera_yaw+PI)
    var best=-INF
    var separation=.0
    for a in w.animals:
        if not available(a):continue
        var d=a.pos-origin
        var r=d.length()
        if r>radius or r<9.:continue
        var toward=view.dot(d.normalized())
        var value=toward*1.187+.656*(1.-r/radius)
        if not w.known(a.kind):value+=.471
        if a.role in ["giant","rogue"]:value+=.391
        if a.den:value+=.221
        if w.p.finished and w.greeting.interested(w,a,r):value+=.72
        if value<=best:continue
        best=value
        target=a.id
        separation=r
    after=w.clock+clampf(phrase.duration*.66,.873,2.63)+.0059*separation
    quiet_until=after+3.71
    ready=quiet_until+1.735

func tick(w):
    if not target and not speaker:return
    if not field(w) or origin.distance_squared_to(w.player.pos)>2760.:
        clear()
        return
    if speaker:
        var current=w.actors.get(speaker,{})
        if w.clock>=until or not current or current.mode=="dead" or current.hp<=.0:clear()
        else:caller=current
        return
    if w.clock<after:return
    var a=w.actors.get(target,{})
    target=""
    if not a or not available(a):return
    speaker=a.id
    caller=a
    var r=w.player.pos.distance_to(side)
    familiar=w.known(a.kind)
    animal_name=w.fauna[a.kind].name if familiar else "Unknown call"
    var note=utter(w,a,.72)
    var sound=w.events.back()
    var source=response_position(w,a)
    sound.contact=true
    sound.at=Vector2(source.x,source.z)
    sound.altitude=source.y
    strength=1.-smoothstep(56.,180.,r)*.433
    until=w.clock+clampf(note.duration+1.934,3.17,6.03)
    if not a.has("flight") and a.mode in ["walk","graze","idle"]:
        a.view=clampf(angle_difference(a.yaw,Wild.aim(w.player.pos-a.pos)),-.379,.379)
    quiet_until=maxf(until,quiet_until)
    ready=maxf(ready,quiet_until+.529)

