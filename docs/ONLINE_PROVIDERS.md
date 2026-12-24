# Online providers & API keys — kya chahiye, kya nahi

Offline engine (SQLite shards) **authoritative** hai. Online layer opt-in hybrid enrichment hai
aur default band (`OFF`) rehta hai (`Settings → Enable Online Hybrid Enrichment`).
Source of truth for the catalog: `lib/data/online/provider_catalog.dart`.

## Abhi wired hai — Bina API key ke (7 public APIs)

| Feature | Provider / Endpoint | Key? | Cache TTL | Status |
|---|---|---|---|---|
| PINCODE → District/State/Coordinates (#54) | `api.postalpincode.in` | ❌ No | 7d (`pincode_cache`) | ✅ implemented |
| IFSC → Bank, Branch, Address, UPI/IMPS/RTGS/NEFT | `ifsc.razorpay.com` | ❌ No | 30d (`online_enrichment_cache`) | ✅ implemented |
| Address / Pincode Geocoding (fallback) | `nominatim.openstreetmap.org` | ❌ No | 14d (`online_enrichment_cache`) | ✅ implemented |
| Public IP Geolocation, ISP, ASN & Proxy/VPN flags | `ipwho.is` | ❌ No | 24h (`online_enrichment_cache`) | ✅ implemented |
| Email Domain MX / SPF + Gravatar profile check | `dns.google` + `gravatar.com` | ❌ No | 24h (`online_enrichment_cache`) | ✅ implemented |
| Username Correlation (#29) | GitHub, GitLab, Reddit, Keybase, HN | ❌ No | 12h (`online_enrichment_cache`) | ✅ implemented |
| Password / Secret Exposure (k-Anonymity) | `api.pwnedpasswords.com` (5-char SHA-1 prefix) | ❌ No | No cache | ✅ implemented |
| Crypto Wallets On-Chain + INR Spot Rates | Blockstream (BTC), Blockscout (ETH), CoinGecko | ❌ No | 15m rates | ✅ implemented |

## Keyed providers — Real client wired (activate jab key save ho)

| Feature (#) | Provider | Key (`ApiKeyStore`) | Behaviour without key |
|---|---|---|---|
| Email Breach (#30) | Have I Been Pwned v3 (`haveibeenpwned.com`) | `hibp_api_key` | Free DNS MX + Gravatar check still runs; HIBP prompts for key |
| Map / Migration Trail Geocoding | Google Maps Geocoding | `google_maps_api_key` | Automatically falls back to free OSM Nominatim |
| Username Correlation (#29) | X API v2 (`api.x.com/2/users/by/username`) | `x_bearer_token` | Shows explicit `KEY NEEDED` status while public checks still run |

## Key chahiye — Abhi **UI only** (commercial / legal access required)

| Feature (#) | Provider | Key / credential | Ground reality |
|---|---|---|---|
| Dark Web Scanner (#32) | Threat-intel vendor (DeHashed / IntelligenceX) | `threat_intel_api_key` | Paid plan; koi free public API nahi |
| Social Timeline (#33) | Meta Graph API | `meta_access_token` | App review ke bina handle lookup nahi milta |
| CDR Analysis (#19), SIM Swap (#20), Tower (#21), IMEI (#22) | Telecom / licensed aggregator | `telecom_api_key` | **Public API nahi** — legal data agreement chahiye |
| GST/PAN Cross-Reference (#28), Benami (#26) | Licensed verification provider | `gstin_api_key` | Government/third-party licence |
| PAN/Aadhaar verification | Licensed identity provider | `identity_api_key` | Sirf formats offline validate hote hain |
| UPI Flow (#24), Money Mule (#25), Multi-Bank (#27) | Bank / PSP | `upi_psp_client_secret` | OAuth + user consent; public API nahi |

> ⚠️ **Sirf key dena kaafi nahi** hai telecom, bank aur government data ke liye.
> Unke liye contract/consent/legal authority chahiye. Fake responses kabhi nahi bante.

## On-device offline ML (No network, no key)

| Feature | Reason |
|---|---|
| Face Recognition (#15) | On-device ML Kit / MobileFaceNet |
| OCR Camera-to-Search / Voice-to-Text (#42) | On-device ML Kit / speech recognition |
| IndianValidators (Aadhaar/PAN/IFSC/mobile format) | Pure regex, offline |
| Rust FTS5 / graph / dossier | local SQLite shards |

## Screens & Integration

- **Online OSINT Hub**: `lib/screens/osint/online_osint_hub_screen.dart` (IFSC, Geo/PIN, IP/Email DNS, tool links)
- **Profile Dossier**: `Enrich Online` button runs concurrent enrichment (`ProfileEnrichmentService`) without overwriting shard records
- **Map**: `PincodeService` + `GeocodingService` (Google or OSM Nominatim) + manual online geocode lookup
- **Crypto**: `Sync On-Chain` button imports real BTC/ETH transactions + CoinGecko INR rates
- **Email Breach / Username OSINT / Device IP**: Live lookup cards wired with explicit `source` badges
- **Settings & Keys**: `lib/screens/core/settings_screen.dart` + `lib/screens/osint/api_keys_screen.dart`
