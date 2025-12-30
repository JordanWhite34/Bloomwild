extends RefCounted

static func choose(view:Node,kind:String,save:bool,title:String,filename:String,selected:Callable,where:String="",animated=false)->FileDialog:
    var dialog=FileDialog.new()
    dialog.title=title
    dialog.access=FileDialog.ACCESS_FILESYSTEM
    dialog.file_mode=FileDialog.FILE_MODE_SAVE_FILE if save else FileDialog.FILE_MODE_OPEN_FILE
    dialog.use_native_dialog=DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG)
    if animated:
        dialog.add_filter("*.json,*.glb","Bloomwild designs and animated creatures")
    else:
        dialog.add_filter("*."+kind,"PNG image" if kind=="png" else "Animated glTF" if kind=="glb" else "Bloomwild data")
    view.add_child(dialog)
    var target=where
    if target.is_empty():target=OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)
    if not DirAccess.dir_exists_absolute(target):target=OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
    if DirAccess.dir_exists_absolute(target):dialog.current_dir=target
    if save:dialog.current_file=filename+"."+kind
    dialog.file_selected.connect(func(path):
        var ext="."+kind
        selected.call(path+ext if save and not path.to_lower().ends_with(ext) else path)
        dialog.queue_free())
    dialog.canceled.connect(dialog.queue_free)
    dialog.popup_centered_ratio(.65)
    return dialog

