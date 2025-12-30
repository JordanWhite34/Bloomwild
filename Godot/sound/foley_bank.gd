extends RefCounted
## Seekable mono effects and stereo loops, authored in Audio/foley.py.
## The island may have hundreds of residents but only recordings which
## were actually used this session are turned into audio streams.
const PATH="res://sound/foley.dat"
var source:FileAccess
var samples={}
var header={}
var start=0
var rate=0
var loaded_bytes=0
var bags={}
var previous={}
var rng=RandomNumberGenerator.new()

func open(path:String=PATH)->bool:
    rng.seed=117903
    var reader=FileAccess.open(path,FileAccess.READ)
    if not reader or reader.get_length()<16 or reader.get_buffer(4).get_string_from_ascii()!="FOL3":return false
    var width=reader.get_32()
    rate=reader.get_32()
    var bytes=reader.get_32()
    if width<4 or width>1048576 or rate!=24000 or width+16+bytes!=reader.get_length():return false
    var parsed=JSON.parse_string(reader.get_buffer(width).get_string_from_ascii())
    if not parsed is Dictionary or parsed.is_empty():return false
    var end=0
    for row in parsed.values():
        if not row is Array or row.size()!=4:return false
        var length=int(row[1])
        if int(row[0])!=end or length<96 or int(row[2]) not in [1,2] or int(row[3]) not in [0,1]:return false
        if length%(2*int(row[2]))!=0:return false
        end+=length
    if end!=bytes:return false
    start=reader.get_position()
    header=parsed
    source=reader
    return true

func close():
    if source:source.close()
    source=null
    samples.clear()
    bags.clear()
    previous.clear()
    header.clear()
    loaded_bytes=0

func sample(id:String)->AudioStreamWAV:
    if not source or id not in header:return null
    if samples.has(id):return samples[id]
    var row=header[id]
    var n=int(row[1])
    source.seek(start+int(row[0]))
    var buf=source.get_buffer(n)
    if buf.size()!=n:return null
    var stream=AudioStreamWAV.new()
    stream.resource_name=id
    stream.mix_rate=rate
    stream.format=AudioStreamWAV.FORMAT_16_BITS
    stream.stereo=int(row[2])==2
    if int(row[3])==1:
        # Keep one copy of frame zero beyond the loop. A resampler
        # interpolating across the seam gets the correct next frame.
        var stride=4 if stream.stereo else 2
        buf.append_array(buf.slice(0,stride))
        stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
        stream.loop_begin=0
        stream.loop_end=n/stride
    stream.data=buf
    samples[id]=stream
    loaded_bytes+=buf.size()
    return stream

# No repeats across the seam between shuffled rounds. These voices do not
# consume the simulation's random sequence, even with sound switched off.
func variant(kind:String,count:int=4,lane:String="")->String:
    # A crossing companion must not consume the intervening footsteps in
    # the player's round, even when both animals walk on the same surface.
    var key=kind+lane
    if not key in bags or bags[key].is_empty():
        var deck=range(count)
        for i in range(count-1,0,-1):
            var j=rng.randi_range(0,i)
            var old=deck[i]
            deck[i]=deck[j]
            deck[j]=old
        if count>1 and previous.get(key,-1)==deck.back():
            var old=deck[0]
            deck[0]=deck[-1]
            deck[-1]=old
        bags[key]=deck
    var card=bags[key].pop_back()
    previous[key]=card
    return kind+str(card)

