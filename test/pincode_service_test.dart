import 'package:fbi_intel/data/online/pincode_service.dart';
import 'package:fbi_intel/models/pincode.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const successJson = '''
  [{
    "Message": "Number of Pincode Found: 1",
    "Status": "Success",
    "PostOffice": [{
      "Name": "Connaught Place",
      "Description": "Connaught Place",
      "BranchType": "Head Office",
      "DeliveryStatus": "Delivery",
      "Circle": "Delhi",
      "District": "New Delhi",
      "Division": "New Delhi",
      "Region": "Delhi",
      "Block": "Connaught Place",
      "State": "Delhi",
      "Country": "India",
      "PostalCode": "110001",
      "Latitude": "28.6315",
      "Longitude": "77.2167"
    }]
  }]
  ''';

  group('PincodeService.parseResponse', () {
    test('parses a real India Post success response', () {
      final result = PincodeService.parseResponse(successJson, pincode: '110001');
      expect(result.status, 'Success');
      expect(result.found, isTrue);
      expect(result.primary!.district, 'New Delhi');
      expect(result.primary!.state, 'Delhi');
      expect(result.primary!.latitude, closeTo(28.6315, 0.0001));
      expect(result.primary!.longitude, closeTo(77.2167, 0.0001));
    });

    test('returns no offices for a non-success status', () {
      const body = '[{"Message":"Invalid Pincode","Status":"Error","PostOffice":[]}]';
      final result = PincodeService.parseResponse(body, pincode: '000000');
      expect(result.found, isFalse);
      expect(result.message, 'Invalid Pincode');
    });

    test('throws on an unexpected shape', () {
      expect(
        () => PincodeService.parseResponse('{"Status":"Success"}', pincode: '110001'),
        throwsFormatException,
      );
    });

    test('cache rows round-trip with a source label', () {
      final parsed = PincodeService.parseResponse(successJson, pincode: '110001');
      final cached = PincodeLookup.fromCacheRow(parsed.toCacheRow());
      expect(cached.pincode, '110001');
      expect(cached.primary!.state, 'Delhi');
      expect(cached.source, isNotEmpty);
    });
  });
}
