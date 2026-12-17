//! A companion connection: resolve the invite code, connect over iroh, pass the server's
//! access check, open the companion stream and forward messages in both directions
//! (`nivo-city/docs/companion/PROTOCOL.md`).

use std::future::Future;
use std::sync::OnceLock;
use std::time::Duration;

use iroh::endpoint::{presets, Connection, RecvStream, SendStream};
use iroh::{Endpoint, RelayMap, RelayMode, RelayUrl};
use serde_json::{json, Value};
use tokio::runtime::Runtime;
use tokio::sync::mpsc;

use crate::fern::aufloesen::{adresse, fragen, lesen as ziel_lesen};
use crate::fern::id::id_text;
use crate::fern::rahmen::{json_lesen, json_schreiben, lesen, schreiben, ALPN};
use crate::kopplung;

const PING_TAKT: Duration = Duration::from_secs(25);

pub fn laufzeit() -> &'static Runtime {
    static RT: OnceLock<Runtime> = OnceLock::new();
    RT.get_or_init(|| {
        tokio::runtime::Builder::new_multi_thread()
            .worker_threads(2)
            .enable_all()
            .build()
            .expect("Tokio runtime")
    })
}

#[derive(Debug, Clone, Default)]
pub struct Wahl {
    pub eingabe: String,
    pub koordinator: String,
    pub relay: String,
    pub passwort: String,
    pub token: String,
}

/// Invite code, link or ID → (server ID, coordinator's info).
pub async fn aufloesen(eingabe: &str, koordinator: &str) -> Result<(String, Value), String> {
    if kopplung::ist_kopplung(eingabe) {
        let k = kopplung::lesen(eingabe).ok_or("Kopplungscode unvollständig")?;
        return Ok((id_text(&k.id), serde_json::json!({"lokal": true})));
    }
    let ziel = ziel_lesen(eingabe).ok_or("Weder Code noch Server-ID")?;
    let (id, info) = fragen(koordinator, &ziel).await?;
    Ok((id_text(&id), info))
}

fn relay_modus(url: &str) -> RelayMode {
    match url.parse::<RelayUrl>() {
        Ok(u) if !url.is_empty() && url != "aus" => RelayMode::Custom(RelayMap::from(u)),
        _ => RelayMode::Disabled,
    }
}

/// Runs one connection until it ends. `melden` gets events `{"art": "offen" | "nachricht"}`
/// and returns false once nobody listens any more. The result is the reason it ended.
pub async fn lauf(
    w: Wahl,
    mut aus: mpsc::UnboundedReceiver<Option<String>>,
    melden: impl Fn(Value) -> bool,
) -> String {
    match verbinden(&w).await {
        Err(grund) => grund,
        Ok((ep, conn, s, r, hallo)) => {
            melden(json!({"art": "offen", "nick": hallo["nick"], "konto": hallo["konto"]}));
            let grund = pumpe(s, r, &mut aus, &melden).await;
            conn.close(0u32.into(), b"ende");
            ep.close().await;
            grund
        }
    }
}

type Offen = (Endpoint, Connection, SendStream, RecvStream, Value);

async fn verbinden(w: &Wahl) -> Result<Offen, String> {
    if kopplung::ist_kopplung(&w.eingabe) {
        return koppeln(w).await;
    }
    let ziel = ziel_lesen(&w.eingabe).ok_or("Weder Code noch Server-ID")?;
    let (id, info) = fragen(&w.koordinator, &ziel).await?;
    let relay = info["relay"]
        .as_str()
        .filter(|r| !r.is_empty())
        .unwrap_or(&w.relay)
        .to_string();
    let ep = Endpoint::builder(presets::Minimal)
        .relay_mode(relay_modus(&relay))
        .bind()
        .await
        .map_err(|e| format!("Netz: {e}"))?;
    let ziel = adresse(id, &info, &w.relay, false);
    let conn = tokio::time::timeout(Duration::from_secs(20), ep.connect(ziel, ALPN))
        .await
        .map_err(|_| "Server antwortet nicht (offline?)".to_string())?
        .map_err(|e| format!("Server nicht erreicht: {e}"))?;
    let zugang = json!({"typ": "zugang", "passwort": w.passwort, "token": ""});
    strom(&conn, &zugang).await?;
    let (s, r, hallo) = strom(&conn, &json!({"typ": "companion", "token": w.token})).await?;
    Ok((ep, conn, s, r, hallo))
}

/// Local game by pairing code: one stream with the key, no access step, no coordinator.
async fn koppeln(w: &Wahl) -> Result<Offen, String> {
    let k = kopplung::lesen(&w.eingabe).ok_or("Kopplungscode unvollständig")?;
    let ep = Endpoint::builder(presets::Minimal)
        .relay_mode(relay_modus(k.relay_oder(&w.relay)))
        .bind()
        .await
        .map_err(|e| format!("Netz: {e}"))?;
    let conn = tokio::time::timeout(
        Duration::from_secs(20),
        ep.connect(k.adresse(&w.relay), ALPN),
    )
    .await
    .map_err(|_| "Spiel antwortet nicht (läuft es noch?)".to_string())?
    .map_err(|e| format!("Spiel nicht erreicht: {e}"))?;
    // First choice the Nivo account (token); the key only for pairing without internet.
    let kopf = if !w.token.is_empty() {
        json!({"typ": "handy", "token": w.token})
    } else if !k.schluessel.is_empty() {
        json!({"typ": "handy", "schluessel": k.schluessel})
    } else {
        return Err("Kopplungscode unvollständig".into());
    };
    let (s, r, hallo) = strom(&conn, &kopf).await?;
    Ok((ep, conn, s, r, hallo))
}

/// Opens a stream with `kopf` and expects `{"ok": true, …}`.
async fn strom(conn: &Connection, kopf: &Value) -> Result<(SendStream, RecvStream, Value), String> {
    let (mut s, mut r) = conn.open_bi().await.map_err(|e| e.to_string())?;
    json_schreiben(&mut s, kopf)
        .await
        .map_err(|e| e.to_string())?;
    let antwort = json_lesen(&mut r, 15)
        .await
        .map_err(|e| format!("Server: {e}"))?;
    if antwort["ok"] != true {
        let text = antwort["text"].as_str().unwrap_or("Kein Zugang");
        return Err(text.to_string());
    }
    Ok((s, r, antwort))
}

async fn pumpe(
    mut s: impl tokio::io::AsyncWrite + Unpin,
    mut r: impl tokio::io::AsyncRead + Unpin + Send + 'static,
    aus: &mut mpsc::UnboundedReceiver<Option<String>>,
    melden: &impl Fn(Value) -> bool,
) -> String {
    // Reading a frame must not be cancelled half way, so it has its own task.
    let (tx, mut ein) = mpsc::channel::<Vec<u8>>(32);
    let leser = spawn(async move {
        while let Ok(Some(rahmen)) = lesen(&mut r).await {
            if tx.send(rahmen).await.is_err() {
                break;
            }
        }
    });
    let mut takt = tokio::time::interval(PING_TAKT);
    let mut nummer = 0u64;
    let grund = loop {
        let senden = tokio::select! {
            m = ein.recv() => {
                let Some(rahmen) = m else { break "Verbindung verloren" };
                let nachricht: Value = serde_json::from_slice(&rahmen).unwrap_or_default();
                if !melden(json!({"art": "nachricht", "nachricht": nachricht})) { break "" }
                continue;
            }
            m = aus.recv() => match m { Some(Some(t)) => t, _ => break "Getrennt" },
            _ = takt.tick() => {
                nummer += 1;
                json!({"typ": "ping", "anfrage_id": 1_000_000 + nummer}).to_string()
            }
        };
        if schreiben(&mut s, senden.as_bytes()).await.is_err() {
            break "Verbindung verloren";
        }
    };
    leser.abort();
    grund.to_string()
}

fn spawn(f: impl Future<Output = ()> + Send + 'static) -> tokio::task::JoinHandle<()> {
    tokio::spawn(f)
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::Mutex;

    #[tokio::test]
    async fn pumpe_leitet_beide_richtungen() {
        let (app, server) = tokio::io::duplex(4096);
        let (r, s) = tokio::io::split(app);
        let (mut sr, mut ss) = tokio::io::split(server);
        let (tx, mut rx) = mpsc::unbounded_channel();
        let gesehen = std::sync::Arc::new(Mutex::new(Vec::new()));
        let merken = gesehen.clone();
        let lauf = tokio::spawn(async move {
            pumpe(s, r, &mut rx, &move |v| {
                merken.lock().unwrap().push(v);
                true
            })
            .await
        });
        // The first tick pings at once.
        assert_eq!(json_lesen(&mut sr, 2).await.unwrap()["typ"], "ping");
        tx.send(Some(r#"{"typ":"schicht_beenden"}"#.into()))
            .unwrap();
        assert_eq!(
            json_lesen(&mut sr, 2).await.unwrap()["typ"],
            "schicht_beenden"
        );
        json_schreiben(&mut ss, &json!({"typ": "geld_geaendert"}))
            .await
            .unwrap();
        tokio::time::sleep(Duration::from_millis(100)).await;
        tx.send(None).unwrap();
        assert_eq!(lauf.await.unwrap(), "Getrennt");
        assert_eq!(
            gesehen.lock().unwrap()[0]["nachricht"]["typ"],
            "geld_geaendert"
        );
    }

    #[tokio::test]
    async fn unsinn_als_code() {
        assert!(aufloesen("kein code", "aus").await.is_err());
    }
}

/// By hand against a running game: `NIVO_KOPPLUNG=<link> cargo test -- --ignored kopplung_echt`.
#[cfg(test)]
mod echt {
    use super::*;

    #[tokio::test]
    #[ignore = "braucht ein laufendes Spiel"]
    async fn kopplung_echt() {
        let link = std::env::var("NIVO_KOPPLUNG").expect("NIVO_KOPPLUNG");
        let w = Wahl {
            eingabe: link,
            relay: "aus".into(),
            ..Default::default()
        };
        let (_tx, rx) = mpsc::unbounded_channel();
        let gesehen = std::sync::Arc::new(std::sync::Mutex::new(Vec::<Value>::new()));
        let g = gesehen.clone();
        let lauf = tokio::spawn(lauf(w, rx, move |v| {
            g.lock().unwrap().push(v);
            true
        }));
        tokio::time::sleep(Duration::from_secs(6)).await;
        lauf.abort();
        let v = gesehen.lock().unwrap().clone();
        println!("{v:#?}");
        assert_eq!(v[0]["art"], "offen");
        assert_eq!(v[0]["konto"], "lokal");
        assert!(v.iter().any(|e| e["nachricht"]["typ"] == "zustand"));
    }
}
