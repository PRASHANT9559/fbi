/// Web build has no native library. Every operation reports the engine as
/// unavailable instead of inventing data. Async signatures mirror the FFI
/// bridge so callers never block a UI isolate.
class RustBridge {
  RustBridge._();

  static final RustBridge instance = RustBridge._();

  bool get isLibraryLoaded => false;
  bool get isInitialized => false;
  String? get loadError => 'Native engine is not available on this platform';

  Future<bool> init(String ssdPath) async => false;
  Future<void> shutdown() async {}

  Future<String> search(String query, {int limit = 50}) async =>
      _unavailable('Search');
  Future<String> batchSearch(String numbersJson) async =>
      _unavailable('Batch search');
  Future<String> reverseSearch(String field, String value) async =>
      _unavailable('Reverse search');
  Future<String> fuzzyMatch(String query, {double threshold = 0.8}) async =>
      _unavailable('Fuzzy match');
  Future<String> crossFieldSearch(String tokensJson) async =>
      _unavailable('Cross-field search');
  Future<String> getRecord(int userUid) async => _unavailable('Dossier');
  Future<int> saveRecord(String userJson) async => 0;
  Future<int> deleteRecord(int userUid) async => 0;
  Future<String> buildSearchIndex({int maxMs = 2000}) async =>
      _unavailable('Search index build');
  Future<String> searchIndexStatus() async =>
      _unavailable('Search index status');
  Future<String> resetSearchIndex() async =>
      _unavailable('Search index reset');
  Future<String> getGraph(int nodeId, {int maxHops = 3}) async =>
      _unavailable('Relationship graph');
  Future<String> detectCommunities() async => _unavailable('Community detection');
  Future<String> getEgoNetwork(int nodeId, {int maxLevel = 3}) async =>
      _unavailable('Ego network');
  Future<double> predictLinks(int nodeA, int nodeB) async => 0.0;
  Future<double> duplicateProbability(int idA, int idB) async => 0.0;
  Future<bool> gpsPinDrop(double lat, double lng, int recordId) async => false;
  Future<String> tamperCheck() async => _unavailable('Tamper detection');

  static String _unavailable(String feature) =>
      '{"error":"$feature is unavailable: no real data source is connected",'
      '"available":false,"source":"none"}';
}
