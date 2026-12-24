//! Security Engine — honest, no hardcoded secrets and no fake "secure" status.
//!
//! Features that need an Android-side API (BiometricPrompt, Keystore, Play
//! Integrity, AlarmManager, file deletion) report `Unavailable` instead of
//! claiming success. The AEAD helpers are real but require a caller-supplied
//! key — there is no key baked into this binary.

use anyhow::{Result, anyhow};
use ring::aead;
use ring::aead::{Aad, LessSafeKey, UnboundKey, NONCE_LEN};
use ring::rand::{SecureRandom, SystemRandom};
use serde_json::json;

pub struct SecurityEngine;

impl SecurityEngine {
    /// Timers require a persisted schedule on the Android side. Do not pretend.
    pub fn set_self_destruct(_days: u32) -> bool {
        log::warn!("Self-destruct scheduling is unavailable in this build");
        false
    }

    pub fn set_dead_mans_switch(_days: u32) -> bool {
        log::warn!("Dead-man's switch scheduling is unavailable in this build");
        false
    }

    /// No runtime integrity provider is connected, so no verdict can be given.
    pub fn tamper_check() -> Result<String> {
        Ok(json!({
            "available": false,
            "status": "unavailable",
            "reason": "No Play Integrity / root / Frida detector is connected",
            "secure": null
        })
        .to_string())
    }

    /// No secret is stored in this build. Never log the attempted code.
    pub fn steganography_unlock(_secret_code: &str) -> bool {
        false
    }

    /// Authenticated encryption with a key supplied by the caller (e.g. from
    /// Android Keystore). Layout: [nonce || ciphertext || tag].
    pub fn generate_encrypted_qr(record_id: u64, payload: &[u8], key: &[u8; 32]) -> Result<Vec<u8>> {
        let rng = SystemRandom::new();
        let mut nonce_bytes = [0u8; NONCE_LEN];
        rng.fill(&mut nonce_bytes)
            .map_err(|e| anyhow!("Nonce generation failed: {}", e))?;

        let unbound = UnboundKey::new(&aead::AES_256_GCM, key)
            .map_err(|e| anyhow!("Invalid AES key: {}", e))?;
        let key = LessSafeKey::new(unbound);

        let mut in_out = payload.to_vec();
        key.seal_in_place(
            aead::Nonce::try_assume_unique(&nonce_bytes)
                .map_err(|_| anyhow!("Invalid nonce"))?,
            Aad::from(&record_id.to_be_bytes()),
            &mut in_out,
        )
        .map_err(|e| anyhow!("Encryption failed: {}", e))?;

        let mut out = Vec::with_capacity(NONCE_LEN + in_out.len());
        out.extend_from_slice(&nonce_bytes);
        out.extend_from_slice(&in_out);
        Ok(out)
    }

    pub fn decrypt_encrypted_qr(qr_bytes: &[u8], record_id: u64, key: &[u8; 32]) -> Result<Vec<u8>> {
        if qr_bytes.len() <= NONCE_LEN + 16 {
            return Err(anyhow!("Payload too short to contain nonce and auth tag"));
        }
        let (nonce, ciphertext) = qr_bytes.split_at(NONCE_LEN);
        let unbound = UnboundKey::new(&aead::AES_256_GCM, key)
            .map_err(|e| anyhow!("Invalid AES key: {}", e))?;
        let key = LessSafeKey::new(unbound);
        let mut in_out = ciphertext.to_vec();
        key.open_in_place(
            aead::Nonce::try_assume_unique(nonce).map_err(|_| anyhow!("Invalid nonce"))?,
            Aad::from(&record_id.to_be_bytes()),
            &mut in_out,
        )
        .map_err(|e| anyhow!("Authentication failed: {}", e))?;
        Ok(in_out)
    }

    /// Real volatile zeroisation of a buffer — the compiler cannot optimise it away.
    pub fn zero_fill(buffer: &mut [u8]) {
        for byte in buffer.iter_mut() {
            unsafe { std::ptr::write_volatile(byte, 0u8) };
        }
        std::sync::atomic::compiler_fence(std::sync::atomic::Ordering::SeqCst);
    }

    /// Deleting local databases requires a real file path and Android-side
    /// storage access. Never report a wipe that did not happen.
    pub fn panic_wipe() -> bool {
        false
    }
}
