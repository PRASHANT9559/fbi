/// Catalogue of online capabilities and the credentials they would need.
///
/// Offline engine (SQLite shards) remains authoritative. Free public APIs
/// work with zero keys once Online Mode is enabled in Settings; keyed providers
/// activate automatically once their credential is saved in Manage API Keys.
library;

class ApiProvider {
  const ApiProvider({
    required this.id,
    required this.label,
    required this.feature,
    required this.description,
    required this.keyName,
    required this.signupHint,
    this.needsKey = true,
    this.available = false,
  });

  /// Stable storage key suffix (prefixed by ApiKeyStore).
  final String id;
  final String label;
  final String feature;
  final String description;
  final String keyName;
  final String signupHint;

  /// false = works offline / public endpoint, no credential required.
  final bool needsKey;

  /// true = a real client exists in this build. false = schema + UI only;
  /// no request is made until a provider/API is wired and authorised.
  final bool available;
}

const List<ApiProvider> apiProviders = [
  // ---- Free / Zero-key Public Online Providers (Wired) ----
  ApiProvider(
    id: 'postal_pincode',
    label: 'India Post Pincode',
    feature: 'PINCODE → District/State/Coordinates (#54)',
    description: 'Public endpoint api.postalpincode.in. No key. Already wired.',
    keyName: 'none',
    signupHint: 'No signup required',
    needsKey: false,
    available: true,
  ),
  ApiProvider(
    id: 'razorpay_ifsc',
    label: 'Razorpay IFSC Directory',
    feature: 'IFSC → Bank, Branch, Address & UPI/IMPS/RTGS',
    description: 'Public endpoint ifsc.razorpay.com. Free RBI IFSC metadata, no key.',
    keyName: 'none',
    signupHint: 'No signup required',
    needsKey: false,
    available: true,
  ),
  ApiProvider(
    id: 'osm_nominatim',
    label: 'OpenStreetMap Nominatim',
    feature: 'Map / Migration Trail Free Geocoding',
    description: 'Free address/pincode geocoding fallback when no Google Maps key is saved.',
    keyName: 'none',
    signupHint: 'No signup required',
    needsKey: false,
    available: true,
  ),
  ApiProvider(
    id: 'ip_dns_osint',
    label: 'IPWhois + Google DNS-over-HTTPS',
    feature: 'Device IP Geolocation/ASN & Email MX/SPF/Gravatar',
    description: 'Public IP geolocation/ISP/proxy check + DNS MX/SPF + Gravatar lookup.',
    keyName: 'none',
    signupHint: 'No signup required',
    needsKey: false,
    available: true,
  ),
  ApiProvider(
    id: 'public_username_osint',
    label: 'Public Username OSINT',
    feature: 'Username Correlation (#29) — GitHub, GitLab, Reddit, Keybase, HN',
    description: 'Live cross-platform handle check against public developer/community APIs.',
    keyName: 'none',
    signupHint: 'No signup required',
    needsKey: false,
    available: true,
  ),
  ApiProvider(
    id: 'pwned_passwords',
    label: 'HIBP Pwned Passwords (k-Anonymity)',
    feature: 'Credential Exposure (#30) — Secret/Hash Check',
    description: 'Free k-anonymity range check via api.pwnedpasswords.com (5-char SHA-1 prefix only).',
    keyName: 'none',
    signupHint: 'No signup required',
    needsKey: false,
    available: true,
  ),
  ApiProvider(
    id: 'crypto_explorers',
    label: 'Blockstream / Blockscout / CoinGecko',
    feature: 'Crypto Wallets — Zero-key BTC/ETH/USDT-ERC20 & INR Rates',
    description: 'Public BTC/ETH/ERC20 balance & transaction explorers plus live INR spot rates.',
    keyName: 'none',
    signupHint: 'No signup required',
    needsKey: false,
    available: true,
  ),

  // ---- Keyed Online Providers (Clients Wired — Active When Key Stored) ----
  ApiProvider(
    id: 'etherscan',
    label: 'Etherscan API v2 (ETH / BNB / MATIC)',
    feature: 'Crypto Wallets — Keyed EVM Balance & Transaction Fetch',
    description: 'Queries api.etherscan.io/v2/api for ETH, BNB, MATIC & USDT-ERC20 balances. '
        'Activates automatically whenever etherscan_api_key is saved.',
    keyName: 'etherscan_api_key',
    signupHint: 'etherscan.io/myapikey',
    available: true,
  ),
  ApiProvider(
    id: 'trongrid',
    label: 'TronGrid API (TRON / USDT-TRC20)',
    feature: 'Crypto Wallets — TRON & USDT-TRC20 Balance Fetch',
    description: 'Queries api.trongrid.io for TRX & USDT-TRC20 balances. Works on public quota '
        'and passes TRON-PRO-API-KEY automatically once trongrid_api_key is saved.',
    keyName: 'trongrid_api_key',
    signupHint: 'trongrid.io/dashboard',
    available: true,
  ),
  ApiProvider(
    id: 'hibp',
    label: 'Have I Been Pwned (v3)',
    feature: 'Email Breach Database (#30)',
    description: 'Full email breach exposure lookup via haveibeenpwned.com v3. '
        'Client is wired and activates once hibp_api_key is saved.',
    keyName: 'hibp_api_key',
    signupHint: 'haveibeenpwned.com/API/Key',
    available: true,
  ),
  ApiProvider(
    id: 'google_maps',
    label: 'Google Maps Geocoding',
    feature: 'Map / Migration Trail / Geo-Mapper',
    description: 'High-precision address/pincode geocoding. Client is wired and '
        'overrides free OSM Nominatim whenever google_maps_api_key is saved.',
    keyName: 'google_maps_api_key',
    signupHint: 'console.cloud.google.com → APIs → Geocoding',
    available: true,
  ),
  ApiProvider(
    id: 'x_api',
    label: 'X / Twitter API v2',
    feature: 'Username Correlation (#29)',
    description: 'Live X/Twitter handle verification with bio & follower metrics. '
        'Client is wired and activates once x_bearer_token is saved.',
    keyName: 'x_bearer_token',
    signupHint: 'developer.x.com → Projects & Apps',
    available: true,
  ),

  // ---- Keyed Providers (UI-Only — Require Commercial/Legal Agreements) ----
  ApiProvider(
    id: 'threat_intel',
    label: 'Dark Web / Threat Intel',
    feature: 'Dark Web Mention Scanner (#32)',
    description: 'Commercial breach/dump search (e.g. DeHashed, IntelligenceX). '
        'Requires a paid API key. No free public endpoint.',
    keyName: 'threat_intel_api_key',
    signupHint: 'Provider console (paid plan)',
  ),
  ApiProvider(
    id: 'meta_graph',
    label: 'Meta Graph API',
    feature: 'Username Correlation (#29) / Social Timeline (#33)',
    description: 'Instagram/Facebook page lookup. Requires an access token and '
        'platform app review; keys alone are not enough.',
    keyName: 'meta_access_token',
    signupHint: 'developers.facebook.com → App',
  ),
  ApiProvider(
    id: 'telecom_api',
    label: 'Telecom / CDR Aggregator',
    feature: 'CDR Analysis (#19), SIM Swap (#20), Tower Mapping (#21), IMEI (#22)',
    description: 'Operator or lawful aggregated CDR data. No public API — needs a '
        'commercial/legal data agreement and a provider token.',
    keyName: 'telecom_api_key',
    signupHint: 'Operator / licensed aggregator contract',
  ),
  ApiProvider(
    id: 'gstin_api',
    label: 'GSTIN Verification',
    feature: 'GST/PAN Cross-Reference (#28), Benami (#26)',
    description: 'GST number verification. Requires a licensed government or '
        'third-party verification API key.',
    keyName: 'gstin_api_key',
    signupHint: 'Licensed GST verification provider',
  ),
  ApiProvider(
    id: 'identity_api',
    label: 'PAN / Aadhaar Verification',
    feature: 'Identity validation in Profile / Governance',
    description: 'Issuer-side verification (PAN/Aadhaar). Strictly licensed; '
        'format validation in IndianValidators remains offline.',
    keyName: 'identity_api_key',
    signupHint: 'Licensed identity verification provider',
  ),
  ApiProvider(
    id: 'upi_psp_api',
    label: 'UPI / Bank Statement Feed',
    feature: 'UPI Flow (#24), Money Mule (#25), Multi-Bank Link (#27)',
    description: 'Transaction data from a bank/PSP. Needs OAuth client + consent; '
        'no public API. Offline schema exists but no data is fabricated.',
    keyName: 'upi_psp_client_secret',
    signupHint: 'Bank / PSP developer portal (consent required)',
  ),

  // ---- On-Device Offline ML ----
  ApiProvider(
    id: 'face_ml',
    label: 'Face Detection (on-device)',
    feature: 'Face Recognition (#15)',
    description: 'ML Kit / MobileFaceNet runs on-device. No API key, no network.',
    keyName: 'none',
    signupHint: 'No key required',
    needsKey: false,
  ),
  ApiProvider(
    id: 'ocr_ml',
    label: 'OCR (on-device)',
    feature: 'Camera-to-Search / Voice-to-Text',
    description: 'ML Kit text/speech recognition runs offline. No API key.',
    keyName: 'none',
    signupHint: 'No key required',
    needsKey: false,
  ),
];

ApiProvider? providerById(String id) {
  for (final provider in apiProviders) {
    if (provider.id == id) return provider;
  }
  return null;
}
