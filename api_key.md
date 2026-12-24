# API Keys — FBI Intel (Flutter)

Offline engine (SQLite shards, dynamic shard count) **authoritative** hai. Online layer opt-in
aur default **band** (`OFF`) hai. Keys platform secure storage me rehte hain
(`flutter_secure_storage` → Android Keystore / iOS Keychain), na SQLite shards
me, na logs me, na Rust engine ko bheje jate hain.

Screen: **Settings → MANAGE API KEYS** (`lib/screens/osint/api_keys_screen.dart`)
Hub: **Search → Online OSINT** (`lib/screens/osint/online_osint_hub_screen.dart`)
Catalog: `lib/data/online/provider_catalog.dart`

---

## ✅ Bina key ke live wired features (7 public APIs)

| Feature | Endpoint / Provider | Key | Status |
|---|---|---|---|
| PINCODE → District/State/Coordinates (#54) | `https://api.postalpincode.in/pincode/{pincode}` | ❌ No key | ✅ Implemented |
| IFSC → Bank / Branch / Address / UPI/IMPS | `https://ifsc.razorpay.com/{ifsc}` | ❌ No key | ✅ Implemented |
| Address / Pincode Geocoding (fallback) | `https://nominatim.openstreetmap.org/search` | ❌ No key | ✅ Implemented |
| Public IPv4 Geo / ASN / Proxy check | `https://ipwho.is/{ip}` | ❌ No key | ✅ Implemented |
| Email MX / SPF + Gravatar profile | `https://dns.google/resolve` + `gravatar.com` | ❌ No key | ✅ Implemented |
| Username Correlation (#29) | GitHub, GitLab, Reddit, Keybase, Hacker News | ❌ No key | ✅ Implemented |
| Password / Hash Exposure (k-Anonymity) | `https://api.pwnedpasswords.com/range/{prefix5}` | ❌ No key | ✅ Implemented |
| Crypto On-Chain + INR Spot Rate | Blockstream (BTC), Blockscout (ETH), CoinGecko | ❌ No key | ✅ Implemented |

---

## ✅ Keyed APIs — Client wired (activate jab key save ho)

| # | Feature | Provider | Storage key (`keyName`) | Kahan se milega | Status |
|---|---|---|---|---|---|
| 30 | Email Breach Database | Have I Been Pwned v3 | `hibp_api_key` | `haveibeenpwned.com/API/Key` | ✅ Client wired |
| — | Map / Migration Trail Geocoding | Google Maps Geocoding | `google_maps_api_key` | `console.cloud.google.com` → Geocoding API | ✅ Client wired |
| 29 | Username Correlation | X / Twitter API v2 | `x_bearer_token` | `developer.x.com` → Projects & Apps | ✅ Client wired |

---

## 🔑 Commercial / Licensed APIs (abhi UI-only — legal/paid access required)

| # | Feature | Provider | Storage key (`keyName`) | Kahan se milega | Note |
|---|---|---|---|---|---|
| 32 | Dark Web Mention Scanner | DeHashed / IntelligenceX / similar | `threat_intel_api_key` | Paid provider console | Koi free public API nahi |
| 29, 33 | Social Timeline / Correlation | Meta Graph API | `meta_access_token` | `developers.facebook.com` → App | App review zaroori; key alone kaafi nahi |
| 19 | CDR Analysis | Telecom / licensed aggregator | `telecom_api_key` | Operator / aggregator contract | **Public API nahi** — legal agreement chahiye |
| 20 | SIM Swap Detection | Telecom / licensed aggregator | `telecom_api_key` (same) | Operator feed | Legal data access |
| 21 | Tower/Cell Mapping | Telecom / licensed aggregator | `telecom_api_key` (same) | Operator feed | Same provider |
| 22 | IMEI Tracking | Telecom / licensed aggregator | `telecom_api_key` (same) | Operator feed | Same provider |
| 28 | GST/PAN Cross-Reference | Licensed GST verification provider | `gstin_api_key` | Govt / third-party provider | Licence chahiye |
| 26 | Benami Network Finder | GST + bank data provider | `gstin_api_key` + `upi_psp_client_secret` | Licensed providers | Combination |
| — | PAN / Aadhaar verification | Licensed identity provider | `identity_api_key` | NSDL/UTIITSL/third-party | Sirf format offline validate hota hai |
| 24 | UPI Transaction Flow | Bank / PSP | `upi_psp_client_secret` | Bank/PSP developer portal | OAuth + user consent |
| 25 | Money Mule Detection | Bank / PSP | `upi_psp_client_secret` (same) | Bank/PSP | Same feed |
| 27 | Multi-Bank Account Link | Bank / PSP | `upi_psp_client_secret` (same) | Bank/PSP | Same feed |

---

## ⚖️ Truth rule (sabke liye)

1. Online data **shard data ko replace nahi karta** — sirf enrich karta hai.
2. Har online result `source` label ke saath aata hai: `postal_api` / `razorpay_ifsc` / `osm_nominatim` / `google_geocoding` / `ipwho_is` / `dns_google` / `github_api` / `blockstream_api` / `blockscout_api` / `hibp_v3` / `online_cache` / `stale_cache`.
3. Network fail → error ya cached/stale result (label ke saath). **Kabhi fake value nahi.**
4. Key save karna sirf credential store karta hai; **network call tabhi jab Online Mode ON ho aur client wired ho.**
5. Telecom/bank/government data ke liye key ke saath **legal authority + consent** bhi chahiye.
