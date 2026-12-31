use godot::prelude::*;
#[cfg(not(target_os = "emscripten"))]
use std::fs::File;

#[derive(GodotClass)]
#[class(no_init, base=RefCounted)]
struct SkyboltProfileLock {
    #[cfg(not(target_os = "emscripten"))]
    _file: File,
}

#[godot_api]
impl SkyboltProfileLock {
    #[func]
    fn acquire(path: GString) -> Option<Gd<Self>> {
        #[cfg(not(target_os = "emscripten"))]
        {
            // Keep the sidecar in place so every writer locks the same file.
            let file = File::options()
                .read(true)
                .write(true)
                .create(true)
                .truncate(false)
                .open(path.to_string())
                .ok()?;
            file.try_lock().ok()?;
            Some(Gd::from_object(Self { _file: file }))
        }
        #[cfg(target_os = "emscripten")]
        {
            // The browser takes an origin lock before it opens IndexedDB.
            let _ = path;
            Some(Gd::from_object(Self {}))
        }
    }
}
