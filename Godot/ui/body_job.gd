extends RefCounted
# The sculptor is pure array construction until the completed mesh is
# installed on the main thread. Keep the latest pointer sample, never a
# backlog. A job owns a value copy of the design so undo can't race it.
const Sculpt=preload("res://actors/sculpt.gd")
var task:Thread
var waiting={}
var work_id=0
var published=0
var issued=0
var late=0
var abandoned=0

func busy()->bool:
    return task!=null or not waiting.is_empty()

func run(design:Dictionary,lod:int)->Dictionary:
    return Sculpt.new().run(design,lod,false,true)

func latest(design:Dictionary,lod:int=0):
    issued+=1
    waiting={"model":design.duplicate(true),"lod":lod}
    start()

func start():
    if task or not waiting:return
    task=Thread.new()
    work_id=issued
    if task.start(run.bind(waiting.model,waiting.lod))!=OK:
        task=null
        return
    waiting={}

func take(block=false,intermediate=false)->Dictionary:
    if not task:
        if waiting:
            var next=waiting
            waiting={}
            published=issued
            return Sculpt.assemble(run(next.model,next.lod))
        return {}
    if not block and task.is_alive():return {}
    var result=task.wait_to_finish()
    task=null
    if (work_id==issued or (intermediate and not block)) and result is Dictionary and result.has("arrays"):
        published=work_id
        # While the slider is down, show each finished preview before the
        # next sample. A forced flush always jumps to the last request.
        if work_id!=issued:start()
        return Sculpt.assemble(result)
    late+=1
    start()
    return take(true) if block else {}

func reset():
    if busy():abandoned+=1
    waiting={}
    if task:
        task.wait_to_finish()
        task=null

