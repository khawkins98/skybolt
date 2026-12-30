fn main() {
    // Keep the Mac library ID relative to the app bundle on both architectures.
    // The linker's default embeds the build machine's absolute output path.
    if std::env::var("CARGO_CFG_TARGET_OS").as_deref() == Ok("macos") {
        // Godot adds a signature load command when exporting Intel builds.
        // Zig leaves no room for one by default. See ziglang/zig#23704.
        println!("cargo::rustc-link-arg-cdylib=-Wl,-headerpad,0x1000");
        println!("cargo::rustc-link-arg-cdylib=-Wl,-install_name,@rpath/libskybolt_godot.dylib");
    }
}
