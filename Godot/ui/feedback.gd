extends RefCounted

# SDL's low-frequency (strong) and high-frequency (weak) motors are
# independent. Send one short envelope per gesture, even when six
# simulation steps, the hit and its sound arrive in the same frame.
const DURATION=.23
const LIMIT=.81
const NOTES=[
    Vector3(.46,.062,.048), # Chirp
    Vector3(.28,.182,.071), # Trill
    Vector3(.066,.418,.105) # Hum
]
var output=Vector3.ZERO
var until=0.
var rank=-1
var device=-1

static func signal_for(e:Dictionary,at:Vector2)->Vector4:
    match e.event:
        "dive":return Vector4(.13,.271,.144,2.)
        "breach":
            var impact=1.-smoothstep(11.,54.,at.distance_to(e.at))
            return Vector4(.161*impact,.472*impact,.184,3.)
        "dive_ping":return Vector4(.238,.061,.053,1.)
        "low_air":return Vector4(.04,.41,.136,3.)
        "return_fish":return Vector4(.381,.19,.16,4.)
        "found_shoal":return Vector4(.213,.18,.111,2.)
        "note":
            var key=int(e.get("key",-1))
            if key<0 or key>=3:return Vector4.ZERO
            var note:Vector3=NOTES[key]
            var response=.77 if e.get("reply",false) else 1.
            return Vector4(note.x*response,note.y*response,note.z,3.)
        "shake":
            if e.get("injury",false):return Vector4(.436,.694,.151,6.)
            var a=float(e.force)
            if a<=.049:return Vector4.ZERO
            if a<=.084:return Vector4(.381,.212,.052,2.)
            return Vector4(.116,.412,.102,4.)
        "epic_impact":
            var fall=1.-.86*smoothstep(6.,41.,at.distance_to(e.origin))
            return Vector4(.347*fall,.81*fall,.202,5.)
        "clear_jump":return Vector4(.343,.234,.122,2.)
        "touchdown":
            var fall=smoothstep(3.,11.,e.fall)
            if fall<.058:return Vector4.ZERO
            return Vector4(.371*fall,.172*fall,.062,1.) if e.water else Vector4(.124*fall,.436*fall,.082,1.)
        "sound":
            # Local gesture cues only. Nearby birds and NPC landings
            # must never buzz a pad for the player.
            if e.get("at",Vector2.INF)!=Vector2.INF:return Vector4.ZERO
            match e.get("id",""):
                "dash":return Vector4(.32,.191,.091,1.)
                "thermal":return Vector4(.181,.311,.094,2.)
                "ring":return Vector4(.325,.076,.059,2.)
        "cry":
            if e.get("hatch",false) and str(e.get("owner_id","")).begins_with("clutch_"):
                if at.distance_squared_to(e.at)<72.25:return Vector4(.203,.096,.072,1.)
    return Vector4.ZERO

func stop():
    if device>=0 and not Wild.test_run and device in Input.get_connected_joypads():
        Input.stop_joy_vibration(device)
    device=-1
    output=Vector3.ZERO
    rank=-1
    until=.0

func accept(event:Dictionary,at:Vector2,now:float,id:int,intensity:float,gentle:bool)->bool:
    if id<0 or intensity<=.0 or not is_finite(intensity):
        if device>=0:stop()
        return false
    if device>=0 and id!=device:stop()
    var signal_value=signal_for(event,at)
    if signal_value==Vector4.ZERO:return false
    var priority=int(signal_value.w)
    if now<until and rank>=priority:return false
    var scale=clampf(intensity,.0,1.)*(.5 if gentle else 1.)
    var low=clampf(signal_value.y*scale,.0,LIMIT)
    var high=clampf(signal_value.x*scale,.0,LIMIT)
    var duration=clampf(signal_value.z,.028,DURATION)
    device=id
    output=Vector3(high,low,duration)
    rank=priority
    until=now+duration
    if not Wild.test_run and device in Input.get_connected_joypads():
        Input.start_joy_vibration(device,high,low,duration)
    return true

