fn main() {
    // The Tauri build script only runs with the app feature: everywhere
    // else (headless tests, plain workspace builds) there is nothing to do.
    #[cfg(feature = "app")]
    tauri_build::build();
}
