//! ZSTD Codec — Compression/Decompression for record payloads

use std::io::{Read, Write};

use anyhow::{Result, anyhow};

/// Upper bound for a single decompressed record payload. Shard payloads are
/// engine-written JSON blobs; capping output prevents a corrupted or hostile
/// compressed value from exhausting memory.
const MAX_DECOMPRESSED_BYTES: usize = 16 * 1024 * 1024;

/// ZSTD Codec — on-the-fly compress/decompress
pub struct ZstdCodec {
    compression_level: i32,
}

impl ZstdCodec {
    pub fn new() -> Self {
        ZstdCodec {
            compression_level: 3, // Fast compression for writes
        }
    }

    /// Compress data with ZSTD
    pub fn compress(&self, data: &[u8]) -> Result<Vec<u8>> {
        let mut compressed = Vec::new();
        let mut encoder = zstd::stream::write::Encoder::new(&mut compressed, self.compression_level)
            .map_err(|e| anyhow!("ZSTD encoder error: {}", e))?;
        encoder.write_all(data).map_err(|e| anyhow!("ZSTD write error: {}", e))?;
        encoder.finish().map_err(|e| anyhow!("ZSTD finish error: {}", e))?;
        Ok(compressed)
    }

    /// Decompress ZSTD data with a hard output-size limit. At most
    /// `MAX_DECOMPRESSED_BYTES + 1` bytes are read, so a zip-bomb payload is
    /// rejected without buffering the full expansion.
    pub fn decompress(&self, data: &[u8]) -> Result<Vec<u8>> {
        let decoder = zstd::stream::read::Decoder::new(data)
            .map_err(|e| anyhow!("ZSTD decoder error: {}", e))?;
        let mut limited = decoder.take((MAX_DECOMPRESSED_BYTES as u64) + 1);
        let mut output = Vec::new();
        limited
            .read_to_end(&mut output)
            .map_err(|e| anyhow!("ZSTD decompression error: {}", e))?;
        if output.len() > MAX_DECOMPRESSED_BYTES {
            return Err(anyhow!(
                "ZSTD decompressed payload exceeds {} byte limit",
                MAX_DECOMPRESSED_BYTES
            ));
        }
        Ok(output)
    }

    /// Streaming decompress for large payloads (still subject to the output cap).
    pub fn decompress_streaming(&self, data: &[u8], chunk_size: usize) -> Result<Vec<u8>> {
        let _ = chunk_size;
        self.decompress(data)
    }

    /// Get compression ratio
    pub fn get_compression_ratio(original: &[u8], compressed: &[u8]) -> f64 {
        if compressed.is_empty() {
            0.0
        } else {
            original.len() as f64 / compressed.len() as f64
        }
    }
}

impl Default for ZstdCodec {
    fn default() -> Self {
        Self::new()
    }
}
