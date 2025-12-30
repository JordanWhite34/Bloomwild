extends AudioStreamPlayer3D
# One hydraulic source follows the nearest point on the same run. A new
# voice per ledge would sum a set of delayed copies into a comb filter.
const Cataracts=preload("res://world/spindrift.gd")
var target=Vector3.INF
var gain=.0
var survey=.0

func _ready():
    name="Mountain water"
    bus="Chorus"
    max_db=-4.7
    unit_size=14.2
    max_distance=86.
    attenuation_filter_cutoff_hz=7684.
    attenuation_filter_db=-18.
    panning_strength=.814
    volume_db=-79.

func open():
    var sound=AudioStreamWAV.new()
    sound.format=AudioStreamWAV.FORMAT_16_BITS
    sound.stereo=false
    sound.mix_rate=24000
    var data=FileAccess.get_file_as_bytes("res://art/spindrift/rush.dat")
    # Preserve the period and include a copy of frame zero for interpolation.
    sound.loop_mode=AudioStreamWAV.LOOP_FORWARD
    sound.loop_begin=0
    sound.loop_end=data.size()/2
    data.append_array(data.slice(0,2))
    sound.data=data
    stream=sound

func reset_source():
    stop()
    volume_db=-79.
    gain=.0
    survey=.0
    target=Vector3.INF

func follow(pos:Vector2,dt:float,amount:float,rain:float):
    survey-=dt
    if survey<=.0:
        var point=Cataracts.nearest(pos)
        var near=point.distance_squared_to(pos)<77.*77.
        target=Wild.point(point,.91) if near else Vector3.INF
        survey=.131 if near else .624
        if near and not playing:
            if not stream:open()
            position=target
            play()
    if not target.is_finite():
        if not playing:return
        if gain<.001:
            reset_source()
            return
        amount=.0
    else:
        position=position.lerp(target,1.-exp(-5.16*dt))
    gain=lerpf(gain,amount*(.88+.16*rain),1.-exp(-dt*3.14))
    volume_db=linear_to_db(maxf(.0001,gain))
