//! COPY of `id_text` / `id_lesen` from `nivo-city/native/rust/src/fern/melden.rs`.

/// Full server ID: public key as Base32 (lower case, no padding, 52 characters).
pub fn id_text(k: &iroh::PublicKey) -> String {
    data_encoding::BASE32_NOPAD
        .encode(k.as_bytes())
        .to_ascii_lowercase()
}

/// Full ID (Base32 or hex) → public key.
pub fn id_lesen(t: &str) -> Option<iroh::PublicKey> {
    let t = t.trim();
    let roh = if t.len() == 64 {
        hex::decode(t).ok()?
    } else {
        data_encoding::BASE32_NOPAD
            .decode(t.to_ascii_uppercase().as_bytes())
            .ok()?
    };
    iroh::PublicKey::from_bytes(&roh.try_into().ok()?).ok()
}
