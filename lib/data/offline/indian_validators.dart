/// Regex + normalisation for every identifier field in indian_user_master.
/// Rules are practical format-level checks; they do NOT verify a value against
/// the issuing authority (Aadhaar/PAN checksum etc.).
library;

class IndianValidators {
  IndianValidators._();

  // ---- Government / official IDs ----
  static final RegExp aadhaar = RegExp(r'^[1-9]\d{3}(?:[ -]?\d{4}){2}$');
  static final RegExp aadhaarMasked = RegExp(r'^[Xx*]{8}\d{4}$');
  static final RegExp aadhaarVirtualId = RegExp(r'^[1-9]\d{15}$');
  static final RegExp pan = RegExp(r'^[A-Za-z]{5}\d{4}[A-Za-z]$');
  static final RegExp voterEpic = RegExp(r'^(?:[A-Za-z]{3}\d{7}|[A-Za-z0-9]{10})$');
  static final RegExp drivingLicence =
      RegExp(r'^[A-Za-z]{2}[\s-]?\d{1,2}[\s-]?[A-Za-z]{0,3}[\s-]?\d{4,11}$');
  static final RegExp passport = RegExp(r'^[A-Za-z]{1,2}\d{7}$');
  static final RegExp rationCard = RegExp(r'^(?=.*\d)[A-Za-z0-9]{6,20}$');
  static final RegExp uan = RegExp(r'^\d{12}$');
  static final RegExp abha = RegExp(r'^\d{14}$');

  // ---- Telecom / contact ----
  static final RegExp mobile = RegExp(r'^(?:\+91[\s-]?|91[\s-]?|0)?[6-9]\d{9}$');
  static final RegExp landline = RegExp(r'^0\d{2,4}[\s-]?\d{6,8}$');
  static final RegExp email = RegExp(r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$');
  static final RegExp pincode = RegExp(r'^[1-9]\d{5}$');

  // ---- Financial ----
  static final RegExp upi = RegExp(r'^[A-Za-z0-9._-]+@[A-Za-z0-9.-]+$');
  static final RegExp upiList =
      RegExp(r'^\s*$|^[A-Za-z0-9._-]+@[A-Za-z0-9.-]+(?:\s*,\s*[A-Za-z0-9._-]+@[A-Za-z0-9.-]+)*$');
  static final RegExp ifsc = RegExp(r'^[A-Za-z]{4}[A-Za-z0-9]{7}$');
  static final RegExp ifscStrict = RegExp(r'^[A-Za-z]{4}0[A-Za-z0-9]{6}$');
  static final RegExp gstin = RegExp(r'^\d{2}[A-Za-z]{5}\d{4}[A-Za-z][A-Za-z0-9]Z[A-Za-z0-9]$');
  static final RegExp bankAccount = RegExp(r'^\d{9,18}$');

  // ---- Assets / utility ----
  static final RegExp vehicleRc = RegExp(r'^[A-Za-z]{2}[\s-]?\d{1,2}[\s-]?[A-Za-z]{1,3}[\s-]?\d{4}$');
  static final RegExp electricityConsumer = RegExp(r'^[A-Za-z0-9]{6,20}$');
  static final RegExp lpgConsumer = RegExp(r'^[A-Za-z0-9]{6,16}$');

  // ---- Social / digital ----
  static final RegExp instagram = RegExp(r'^[A-Za-z0-9._]{1,30}$');
  static final RegExp twitterX = RegExp(r'^@?[A-Za-z0-9_]{1,15}$');
  static final RegExp telegram = RegExp(r'^@?[A-Za-z0-9_]{5,32}$');
  static final RegExp telegramUserId = RegExp(r'^\d{6,12}$');
  static final RegExp facebook =
      RegExp(r'^https?://(?:www\.)?facebook\.com/[A-Za-z0-9.\-]+/?.*$', caseSensitive: false);
  static final RegExp linkedin =
      RegExp(r'^https?://(?:www\.)?linkedin\.com/(?:in|pub)/[A-Za-z0-9\-]+/?.*$', caseSensitive: false);
  static final RegExp anyUrl = RegExp(r'^https?://\S+$', caseSensitive: false);
  static final RegExp ipv4 =
      RegExp(r'^(25[0-5]|2[0-4]\d|1?\d?\d)(\.(25[0-5]|2[0-4]\d|1?\d?\d)){3}$');
  static final RegExp imei = RegExp(r'^\d{14,15}$');

  // ---- Personal ----
  // Latin + Devanagari. Other scripts are accepted by Dart's Unicode-aware
  // string handling in the UI but are not validated here.
  static final RegExp personName =
      RegExp(r"^[\u0900-\u097FA-Za-z][\u0900-\u097FA-Za-z\s.'-]{0,98}$");
  static final RegExp bloodGroup = RegExp(r'^(A|B|AB|O)[+-]$', caseSensitive: false);
  static final RegExp gender = RegExp(r'^[MFO]$', caseSensitive: false);
  static final RegExp dobFormat = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  // ---- Internal ----
  static final RegExp uid = RegExp(r'^\d{1,18}$');
  static final RegExp caseId = RegExp(r'^\d{1,12}$');
  static final RegExp relationCode = RegExp(r'^[a-z_]{2,40}$');

  static final Map<String, RegExp> _byField = {
    'aadhaar_id': aadhaar,
    'aadhaar': aadhaar,
    'virtual_id': aadhaarVirtualId,
    'pan_number': pan,
    'pan': pan,
    'voter_epic_no': voterEpic,
    'voter_id': voterEpic,
    'driving_license_no': drivingLicence,
    'dl_number': drivingLicence,
    'passport_no': passport,
    'ration_card_no': rationCard,
    'uan_epfo_no': uan,
    'uan': uan,
    'abha_health_id': abha,
    'abha': abha,
    'primary_mobile': mobile,
    'alt_mobile': mobile,
    'whatsapp_number': mobile,
    'mobile': mobile,
    'landline': landline,
    'primary_email': email,
    'alt_email': email,
    'email': email,
    'pincode': pincode,
    'upi_handles': upiList,
    'upi': upi,
    'ifsc_code': ifsc,
    'ifsc': ifsc,
    'gstin_number': gstin,
    'gstin': gstin,
    'bank_account_no': bankAccount,
    'vehicle_rc_numbers': vehicleRc,
    'vehicle_rc': vehicleRc,
    'electricity_consumer_no': electricityConsumer,
    'lpg_consumer_id': lpgConsumer,
    'instagram_id': instagram,
    'twitter_x_handle': twitterX,
    'telegram_username': telegram,
    'telegram_user_id': telegramUserId,
    'facebook_url': facebook,
    'linkedin_url': linkedin,
    'last_known_ip': ipv4,
    'ip_address': ipv4,
    'device_imei': imei,
    'full_name': personName,
    'father_name': personName,
    'mother_name': personName,
    'spouse_name': personName,
    'blood_group': bloodGroup,
    'gender': gender,
    'dob': dobFormat,
    'user_uid': uid,
    'related_user_uid': uid,
    'case_id': caseId,
    'relation_code': relationCode,
  };

  static const Map<String, String> _labels = {
    'aadhaar_id': 'Aadhaar (12 digits)',
    'pan_number': 'PAN (ABCDE1234F)',
    'voter_epic_no': 'Voter EPIC',
    'driving_license_no': 'Driving licence',
    'passport_no': 'Passport number',
    'ration_card_no': 'Ration card',
    'uan_epfo_no': 'UAN (12 digits)',
    'abha_health_id': 'ABHA (14 digits)',
    'primary_mobile': 'Mobile (10 digits)',
    'alt_mobile': 'Mobile (10 digits)',
    'whatsapp_number': 'Mobile (10 digits)',
    'primary_email': 'Valid email',
    'alt_email': 'Valid email',
    'pincode': 'PIN code (6 digits)',
    'upi_handles': 'UPI handle(s)',
    'ifsc_code': 'IFSC (11 chars)',
    'gstin_number': 'GSTIN (15 chars)',
    'vehicle_rc_numbers': 'Vehicle RC',
    'electricity_consumer_no': 'Electricity consumer no.',
    'lpg_consumer_id': 'LPG consumer ID',
    'instagram_id': 'Instagram ID',
    'twitter_x_handle': 'X/Twitter handle',
    'telegram_username': 'Telegram username',
    'facebook_url': 'Facebook URL',
    'linkedin_url': 'LinkedIn URL',
    'last_known_ip': 'IPv4 address',
    'full_name': 'Name',
    'father_name': 'Name',
    'mother_name': 'Name',
    'spouse_name': 'Name',
    'blood_group': 'Blood group (A+/O- etc.)',
    'gender': 'M / F / O',
    'dob': 'Date (YYYY-MM-DD)',
  };

  static RegExp? regexFor(String field) => _byField[field];

  /// Trim + uppercase where the format is uppercase-only.
  static String normalize(String field, String raw) {
    final v = raw.trim();
    switch (field) {
      case 'pan_number':
      case 'gstin_number':
      case 'ifsc_code':
      case 'vehicle_rc_numbers':
      case 'voter_epic_no':
      case 'driving_license_no':
      case 'passport_no':
      case 'aadhaar_id':
        return v.toUpperCase();
      default:
        return v;
    }
  }

  /// Returns null when valid, otherwise a human-readable error. Blank = OK.
  static String? validate(String field, String raw) {
    final value = raw.trim();
    if (value.isEmpty) return null;

    final regex = regexFor(field);
    if (regex == null) return null;
    if (!regex.hasMatch(value)) return 'Invalid ${_labels[field] ?? field}';

    if (field == 'dob') {
      final date = DateTime.tryParse(value);
      if (date == null) return 'Invalid date — use YYYY-MM-DD';
      if (date.isAfter(DateTime.now())) return 'DOB cannot be in the future';
      if (date.year < 1900) return 'DOB year must be 1900 or later';
    }
    return null;
  }

  /// Aadhaar/PAN/mobile check for a single value, ignoring field name.
  static List<String> looksLike(String value) {
    final v = value.trim();
    final hits = <String>[];
    if (aadhaar.hasMatch(v)) hits.add('Aadhaar');
    if (pan.hasMatch(v.toUpperCase())) hits.add('PAN');
    if (mobile.hasMatch(v)) hits.add('Mobile');
    if (email.hasMatch(v)) hits.add('Email');
    if (pincode.hasMatch(v)) hits.add('PIN');
    if (gstin.hasMatch(v.toUpperCase())) hits.add('GSTIN');
    if (ifsc.hasMatch(v.toUpperCase())) hits.add('IFSC');
    if (upi.hasMatch(v)) hits.add('UPI');
    return hits;
  }
}
