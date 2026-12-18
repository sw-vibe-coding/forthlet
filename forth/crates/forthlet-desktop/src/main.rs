//! `forthlet-desktop`: Forthlet as a desktop app (Tauri 2, no Node).
//!
//! The page is the live demo's (`pages/`, embedded at build time through
//! `frontendDist`); `app.js` picks the Tauri transport when it sees
//! `window.__TAURI__`, and the same editor, terminal and picker drive the
//! VM running here, in Rust (see `session.rs` and docs/host-calls.md).
//!
//! Built behind the `app` feature (a system webview and tauri-cli are
//! needed only then):
//!
//! ```text
//! cargo build -p forthlet-desktop                       # session only
//! cargo build -p forthlet-desktop --features app        # the app
//! cargo tauri build --features app                      # bundle (.app first)
//! ```

#[cfg(feature = "app")]
mod desktop {
    use forthlet_desktop::session::Session;
    use serde::Serialize;
    use std::sync::Mutex;

    /// The session, created by the first `boot` command.
    type State = Mutex<Option<Session>>;

    /// Lock the session, booting it on first use.
    fn session<'a>(state: &'a State) -> Result<std::sync::MutexGuard<'a, Option<Session>>, String> {
        let mut g = state.lock().map_err(|e| e.to_string())?;
        if g.is_none() {
            *g = Some(Session::boot()?);
        }
        Ok(g)
    }

    /// Boot a fresh system; the page is told this build's stamp.
    #[tauri::command]
    fn boot(state: tauri::State<'_, State>) -> Result<String, String> {
        use forthlet_version::version;
        *session(&state)? = Some(Session::boot()?);
        Ok(format!("{} {} {}", version::BUILD_HOST, version::BUILD_COMMIT, version::BUILD_TIMESTAMP))
    }

    /// Run up to `budget` steps: code 0 halted, 1 needs input,
    /// 2 budget used up, 3 fault, 4 a host call waits.
    #[tauri::command]
    fn run(state: tauri::State<'_, State>, budget: u32) -> Result<Run, String> {
        let (code, text) = session(&state)?.as_mut().expect("booted").run(budget);
        Ok(Run { code, text })
    }

    #[tauri::command]
    fn feed(state: tauri::State<'_, State>, text: String) -> Result<(), String> {
        session(&state)?.as_mut().expect("booted").feed(&text);
        Ok(())
    }

    #[tauri::command]
    fn interrupt(state: tauri::State<'_, State>) -> Result<(), String> {
        session(&state)?.as_mut().expect("booted").interrupt();
        Ok(())
    }

    /// The parked `HOST` request (empty when nothing waits).
    #[tauri::command]
    fn host_request(state: tauri::State<'_, State>) -> Result<String, String> {
        Ok(session(&state)?.as_mut().expect("booted").host_request())
    }

    #[tauri::command]
    fn host_answer(state: tauri::State<'_, State>, ior: u32, text: String) -> Result<(), String> {
        session(&state)?.as_mut().expect("booted").host_answer(ior, &text);
        Ok(())
    }

    /// Has a capability been granted yet? (the page prompts when not)
    #[tauri::command]
    fn host_check(state: tauri::State<'_, State>, cap: String) -> Result<bool, String> {
        Ok(session(&state)?.as_mut().expect("booted").allows(&cap))
    }

    /// Answer a parked request with the shared host calls, behind the
    /// grants the prompt made.
    #[tauri::command]
    fn host_do(state: tauri::State<'_, State>, request: String) -> Result<Hosted, String> {
        let (ior, text) = session(&state)?.as_mut().expect("booted").host_do(&request);
        Ok(Hosted { ior, text })
    }

    /// The prompt's Allow: grant a capability for this session.
    #[tauri::command]
    fn grant(state: tauri::State<'_, State>, cap: String) -> Result<(), String> {
        session(&state)?.as_mut().expect("booted").grant(&cap)
    }

    #[derive(Serialize)]
    struct Run {
        code: u32,
        text: String,
    }

    #[derive(Serialize)]
    struct Hosted {
        ior: u32,
        text: String,
    }

    pub fn launch() {
        tauri::Builder::default()
            .manage(Mutex::new(None::<Session>))
            .invoke_handler(tauri::generate_handler![
                boot, run, feed, interrupt, host_request, host_answer, host_check, host_do, grant
            ])
            .run(tauri::generate_context!())
            .expect("error while running forthlet");
    }
}

#[cfg(feature = "app")]
fn main() {
    desktop::launch();
}

#[cfg(not(feature = "app"))]
fn main() {
    eprintln!("forthlet-desktop: built without the app feature (no webview here).");
    eprintln!("  the app:      cargo build -p forthlet-desktop --features app");
    eprintln!("  the bundle:   cargo tauri build --features app");
    std::process::exit(2);
}
