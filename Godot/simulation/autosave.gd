extends RefCounted
# Only one save can be in flight. The game thread gathers ordinary value
# data once, then resumes play while the worker encodes, backs up and writes.
# New activity can dirty the world again during a write.
const Archive=preload("res://simulation/archive.gd")
var thread:Thread

func active()->bool:
    return thread!=null

func in_progress()->bool:
    return thread!=null and thread.is_alive()

func begin(w,slot:int)->bool:
    if thread or w.down:return false
    var data=Archive.pack(w).duplicate(true)
    var path=Archive.filename(slot)
    thread=Thread.new()
    if thread.start(Archive.commit.bind(path,data),Thread.PRIORITY_LOW)!=OK:
        thread=null
        return false
    w.save_pending=false
    w.save_clock=.0
    return true

func finish()->bool:
    if not thread:return true
    var ok=thread.wait_to_finish()
    thread=null
    return ok==true

