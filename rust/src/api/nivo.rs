//! What Dart can call.

use std::sync::Mutex;

use flutter_rust_bridge::frb;
use serde_json::json;
use tokio::sync::mpsc;

use crate::frb_generated::StreamSink;
use crate::verbindung::{self, laufzeit, Wahl};

static LEITUNG: Mutex<Option<mpsc::UnboundedSender<Option<String>>>> = Mutex::new(None);

fn leitung() -> std::sync::MutexGuard<'static, Option<mpsc::UnboundedSender<Option<String>>>> {
    LEITUNG.lock().unwrap_or_else(|e| e.into_inner())
}

#[frb(init)]
pub fn init_app() {
    flutter_rust_bridge::setup_default_user_utils();
}

/// Resolves an invite code; returns `{"id", "info"}` as JSON.
pub fn aufloesen(eingabe: String, koordinator: String) -> Result<String, String> {
    laufzeit()
        .block_on(verbindung::aufloesen(&eingabe, &koordinator))
        .map(|(id, info)| json!({"id": id, "info": info}).to_string())
}

/// Opens the connection (closing an earlier one). `sink` gets JSON events, the last one is
/// `{"art": "zu", "grund"}`.
pub fn verbinden(
    eingabe: String,
    koordinator: String,
    relay: String,
    passwort: String,
    token: String,
    sink: StreamSink<String>,
) {
    let (tx, rx) = mpsc::unbounded_channel();
    if let Some(alt) = leitung().replace(tx) {
        let _ = alt.send(None);
    }
    let wahl = Wahl {
        eingabe,
        koordinator,
        relay,
        passwort,
        token,
    };
    laufzeit().spawn(async move {
        let melden = |v: serde_json::Value| sink.add(v.to_string()).is_ok();
        let grund = verbindung::lauf(wahl, rx, melden).await;
        let _ = sink.add(json!({"art": "zu", "grund": grund}).to_string());
    });
}

/// Sends one message (JSON); false without a connection.
pub fn senden(text: String) -> bool {
    leitung()
        .as_ref()
        .is_some_and(|tx| tx.send(Some(text)).is_ok())
}

pub fn trennen() {
    if let Some(tx) = leitung().take() {
        let _ = tx.send(None);
    }
}
