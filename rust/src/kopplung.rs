//! Pairing QR code of a local game (`nivo-city/docs/companion/PROTOCOL.md`, "Local game"):
//! `nivo://handy/<id>?k=<key>&r=<relay>&a=<ip:port>,…`. The app connects straight to that ID,
//! with no coordinator and no account. Paired with the Nivo account the app builds the same
//! link without `k` from the coordinator's place report and sends an account token instead.
use iroh::{EndpointAddr, PublicKey, RelayUrl, TransportAddr};

use crate::fern::id::id_lesen;

pub const PRAEFIX: &str = "nivo://handy/";

#[derive(Debug, Clone, PartialEq)]
pub struct Kopplung {
    pub id: PublicKey,
    pub schluessel: String,
    pub relay: String,
    pub adressen: Vec<String>,
}

/// Is `t` a pairing link at all (not necessarily a valid one)?
pub fn ist_kopplung(t: &str) -> bool {
    t.trim().to_ascii_lowercase().starts_with(PRAEFIX)
}

/// The link → its parts; `None` if ID or key are missing or broken.
pub fn lesen(t: &str) -> Option<Kopplung> {
    let t = t.trim();
    if !ist_kopplung(t) {
        return None;
    }
    let rest = &t[PRAEFIX.len()..];
    let (id, abfrage) = rest.split_once('?').unwrap_or((rest, ""));
    let id = id_lesen(id.trim_end_matches('/'))?;
    let mut k = Kopplung {
        id,
        schluessel: String::new(),
        relay: String::new(),
        adressen: Vec::new(),
    };
    for teil in abfrage.split('&') {
        match teil.split_once('=') {
            Some(("k", v)) => k.schluessel = v.to_string(),
            Some(("r", v)) => k.relay = v.to_string(),
            Some(("a", v)) => {
                k.adressen = v
                    .split(',')
                    .filter(|s| !s.is_empty())
                    .map(String::from)
                    .collect()
            }
            _ => {}
        }
    }
    // Without a key the connection needs an account token (checked when connecting).
    (k.schluessel.is_empty() || k.schluessel.len() >= 20).then_some(k)
}

impl Kopplung {
    /// Address for iroh: the relay of the code (else `relay`) and the direct addresses.
    pub fn adresse(&self, relay: &str) -> EndpointAddr {
        let mut a: Vec<TransportAddr> = Vec::new();
        let r = if self.relay.is_empty() {
            relay
        } else {
            &self.relay
        };
        if let Ok(u) = r.parse::<RelayUrl>() {
            a.push(TransportAddr::Relay(u));
        }
        a.extend(
            self.adressen
                .iter()
                .filter_map(|s| s.parse().ok())
                .map(TransportAddr::Ip),
        );
        EndpointAddr::from_parts(self.id, a)
    }

    pub fn relay_oder<'a>(&'a self, relay: &'a str) -> &'a str {
        if self.relay.is_empty() {
            relay
        } else {
            &self.relay
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::fern::id::id_text;

    #[test]
    fn link_lesen() {
        let k = iroh::SecretKey::from_bytes(&[5u8; 32]).public();
        let t = format!(
            "nivo://handy/{}?k=abcdefghijklmnopqrstuvwxyz&r=https://relay.example&a=1.2.3.4:5,[::1]:6",
            id_text(&k)
        );
        let g = lesen(&t).unwrap();
        assert_eq!(g.id, k);
        assert_eq!(g.adressen.len(), 2);
        assert_eq!(g.adresse("aus").ip_addrs().count(), 2);
        assert_eq!(g.adresse("aus").relay_urls().count(), 1);
        assert!(lesen(&format!("nivo://handy/{}?k=kurz", id_text(&k))).is_none());
        assert!(lesen("nivo://handy/kaputt?k=abcdefghijklmnopqrstuvwxyz").is_none());
        assert!(lesen("NIVO-2345-6789").is_none());
        let ohne = lesen(&format!("nivo://handy/{}?a=1.2.3.4:5", id_text(&k))).unwrap();
        assert_eq!(
            (ohne.schluessel.as_str(), ohne.adressen.len()),
            ("", 1),
            "Konto-Weg ohne Schlüssel"
        );
    }
}
