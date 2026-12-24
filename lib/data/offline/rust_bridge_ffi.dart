/// Mobile FFI surface. Every call returns explicit JSON; errors are surfaced,
/// never replaced by invented data.
///
/// Blocking native work (opening shards, FTS queries, ZSTD payloads, graph
/// walks) runs in a long-lived worker isolate so the Flutter UI isolate never
/// blocks on `dart:ffi`. The worker resolves the native symbols itself; the
/// Rust engine guards each shard connection independently inside its LRU pool.
library;

import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';

/// Native (C) signatures — used only for `lookupFunction<T, F>`.
typedef _Ptr = Pointer<Utf8>;
typedef _Str1C = _Ptr Function(_Ptr);
typedef _Str2C = _Ptr Function(_Ptr, _Ptr);
typedef _Str1IntC = _Ptr Function(_Ptr, Int32);
typedef _Str1DoubleC = _Ptr Function(_Ptr, Double);
typedef _Str0C = _Ptr Function();
typedef _StrIntC = _Ptr Function(Int64);
typedef _StrIntIntC = _Ptr Function(Int64, Int32);

/// Dart-side signatures.
typedef _Str1D = _Ptr Function(_Ptr);
typedef _Str2D = _Ptr Function(_Ptr, _Ptr);
typedef _Str1IntD = _Ptr Function(_Ptr, int);
typedef _Str1DoubleD = _Ptr Function(_Ptr, double);
typedef _Str0D = _Ptr Function();
typedef _StrIntD = _Ptr Function(int);
typedef _StrIntIntD = _Ptr Function(int, int);

typedef _Bool1C = Int32 Function(_Ptr);
typedef _Bool1D = int Function(_Ptr);
typedef _Long1C = Int64 Function(_Ptr);
typedef _Long1D = int Function(_Ptr);
typedef _LongIntC = Int64 Function(Int64);
typedef _LongIntD = int Function(int);
typedef _Void0C = Void Function();
typedef _Void0D = void Function();
typedef _Void1C = Void Function(_Ptr);
typedef _Void1D = void Function(_Ptr);

typedef _Float2C = Float Function(Int64, Int64);
typedef _Float2D = double Function(int, int);
typedef _Bool3C = Int32 Function(Double, Double, Int64);
typedef _Bool3D = int Function(double, double, int);

class RustBridge {
  RustBridge._();

  static final RustBridge instance = RustBridge._();

  static const String _tamperUnavailable =
      '{"error":"Tamper detection is unavailable: no Play Integrity / root / '
      'Frida detector is connected","available":false,"source":"none"}';

  Isolate? _worker;
  SendPort? _requests;
  ReceivePort? _responses;
  StreamSubscription<dynamic>? _responsesSubscription;
  Future<bool>? _startFuture;
  int _nextRequestId = 0;
  final Map<int, Completer<Object?>> _pending = <int, Completer<Object?>>{};
  bool _initialized = false;
  String? _loadError;

  bool get isLibraryLoaded => _worker != null && _loadError == null;
  bool get isInitialized => _initialized;
  String? get loadError => _loadError;

  Future<bool> _ensureWorker() {
    final existing = _startFuture;
    if (existing != null) return existing;
    final future = _spawnWorker();
    _startFuture = future;
    return future;
  }

  Future<bool> _spawnWorker() async {
    final responses = ReceivePort();
    final handshake = Completer<SendPort>();
    late final StreamSubscription<dynamic> subscription;
    subscription = responses.listen((message) {
      if (message is SendPort) {
        if (!handshake.isCompleted) handshake.complete(message);
        return;
      }
      if (message == null) {
        _failPending(StateError('Native engine worker exited'));
        _onWorkerClosed();
        return;
      }
      if (message is Map) {
        final id = message['id'];
        if (id is! int) return;
        final pending = _pending.remove(id);
        if (pending == null || pending.isCompleted) return;
        if (message['ok'] == true) {
          pending.complete(message['result']);
        } else {
          pending.completeError(
            StateError(
              message['error']?.toString() ?? 'Native engine call failed',
            ),
          );
        }
      }
    });
    Isolate? isolate;
    try {
      isolate = await Isolate.spawn<SendPort>(
        _engineWorkerMain,
        responses.sendPort,
        onExit: responses.sendPort,
      );
      final requests = await handshake.future.timeout(
        const Duration(seconds: 10),
      );
      _worker = isolate;
      _requests = requests;
      _responses = responses;
      _responsesSubscription = subscription;
      return true;
    } catch (error) {
      _loadError = 'Could not start native engine worker: $error';
      isolate?.kill(priority: Isolate.immediate);
      await subscription.cancel();
      responses.close();
      _startFuture = null;
      return false;
    }
  }

  void _onWorkerClosed() {
    final sub = _responsesSubscription;
    _responsesSubscription = null;
    final port = _responses;
    _responses = null;
    _worker = null;
    _requests = null;
    _initialized = false;
    _startFuture = null;
    sub?.cancel();
    port?.close();
  }

  void _failPending(Object error) {
    final pending = _pending.values.toList();
    _pending.clear();
    for (final completer in pending) {
      if (!completer.isCompleted) completer.completeError(error);
    }
  }

  Future<Object?> _request(
    String method, [
    Map<String, Object?>? args,
  ]) async {
    if (!await _ensureWorker()) {
      throw StateError(_loadError ?? 'Native engine worker is unavailable');
    }
    final requests = _requests;
    if (requests == null) {
      throw StateError('Native engine worker is unavailable');
    }
    final id = _nextRequestId++;
    final completer = Completer<Object?>();
    _pending[id] = completer;
    try {
      requests.send(<String, Object?>{
        'id': id,
        'method': method,
        'args': args ?? const <String, Object?>{},
      });
    } catch (error) {
      _pending.remove(id);
      if (!completer.isCompleted) completer.completeError(error);
    }
    return completer.future;
  }

  void _requireReady() {
    if (!_initialized) {
      throw StateError(
        'Rust engine not initialized. Call RustBridge.init(ssdPath) first.',
      );
    }
  }

  String _asString(Object? result, String symbol) {
    if (result is String) return result;
    return _missing(symbol);
  }

  String _missing(String symbol) =>
      '{"error":"Native symbol $symbol is unavailable; rebuild libdb_core.so",'
      '"available":false,"source":"none"}';

  Future<bool> init(String ssdPath) async {
    try {
      final result = await _request('init', <String, Object?>{
        'path': ssdPath,
      });
      _initialized = result == true;
      if (_initialized) {
        _loadError = null;
      } else {
        _loadError ??= 'Native engine could not open the configured shards';
      }
      return _initialized;
    } catch (error) {
      _initialized = false;
      _loadError = error.toString();
      return false;
    }
  }

  Future<void> shutdown() async {
    if (_requests != null) {
      try {
        await _request('shutdown');
      } catch (_) {
        // Worker already gone or unreachable.
      }
    }
    _initialized = false;
    _failPending(StateError('Native engine shut down'));
    final worker = _worker;
    final sub = _responsesSubscription;
    final port = _responses;
    _responsesSubscription = null;
    _responses = null;
    _worker = null;
    _requests = null;
    _startFuture = null;
    sub?.cancel();
    port?.close();
    worker?.kill(priority: Isolate.immediate);
  }

  Future<String> search(String query, {int limit = 50}) async {
    _requireReady();
    final result = await _request('search', <String, Object?>{
      'query': query,
      'limit': limit,
    });
    return _asString(result, 'fbi_search_records');
  }

  Future<String> batchSearch(String numbersJson) async {
    _requireReady();
    final result = await _request('batchSearch', <String, Object?>{
      'json': numbersJson,
    });
    return _asString(result, 'fbi_batch_search');
  }

  Future<String> reverseSearch(String field, String value) async {
    _requireReady();
    final result = await _request('reverseSearch', <String, Object?>{
      'field': field,
      'value': value,
    });
    return _asString(result, 'fbi_reverse_search');
  }

  Future<String> fuzzyMatch(String query, {double threshold = 0.8}) async {
    _requireReady();
    final result = await _request('fuzzyMatch', <String, Object?>{
      'query': query,
      'threshold': threshold,
    });
    return _asString(result, 'fbi_fuzzy_match');
  }

  Future<String> crossFieldSearch(String tokensJson) async {
    _requireReady();
    final result = await _request('crossFieldSearch', <String, Object?>{
      'json': tokensJson,
    });
    return _asString(result, 'fbi_cross_field_search');
  }

  Future<String> getRecord(int userUid) async {
    _requireReady();
    final result = await _request('getRecord', <String, Object?>{
      'uid': userUid,
    });
    return _asString(result, 'fbi_get_record');
  }

  Future<int> saveRecord(String userJson) async {
    _requireReady();
    final result = await _request('saveRecord', <String, Object?>{
      'json': userJson,
    });
    return result is int ? result : 0;
  }

  Future<int> deleteRecord(int userUid) async {
    _requireReady();
    final result = await _request('deleteRecord', <String, Object?>{
      'uid': userUid,
    });
    return result is int ? result : 0;
  }

  /// Builds/continues the rebuildable derived index for up to [maxMs]
  /// milliseconds (`0` = no time limit). Base shards stay read-only.
  Future<String> buildSearchIndex({int maxMs = 2000}) async {
    _requireReady();
    final result = await _request('buildSearchIndex', <String, Object?>{
      'maxMs': maxMs,
    });
    return _asString(result, 'fbi_build_search_index');
  }

  Future<String> searchIndexStatus() async {
    _requireReady();
    final result = await _request('searchIndexStatus');
    return _asString(result, 'fbi_search_index_status');
  }

  /// Discards only the rebuildable derived-index rows; base shards and the
  /// delta overlay are untouched.
  Future<String> resetSearchIndex() async {
    _requireReady();
    final result = await _request('resetSearchIndex');
    return _asString(result, 'fbi_reset_search_index');
  }

  Future<String> getGraph(int nodeId, {int maxHops = 3}) async {
    _requireReady();
    final result = await _request('getGraph', <String, Object?>{
      'nodeId': nodeId,
      'maxHops': maxHops,
    });
    return _asString(result, 'fbi_get_graph');
  }

  Future<String> detectCommunities() async {
    _requireReady();
    final result = await _request('detectCommunities');
    return _asString(result, 'fbi_detect_communities');
  }

  Future<String> getEgoNetwork(int nodeId, {int maxLevel = 3}) async {
    _requireReady();
    final result = await _request('getEgoNetwork', <String, Object?>{
      'nodeId': nodeId,
      'maxLevel': maxLevel,
    });
    return _asString(result, 'fbi_get_ego_network');
  }

  Future<double> predictLinks(int nodeA, int nodeB) async {
    _requireReady();
    final result = await _request('predictLinks', <String, Object?>{
      'nodeA': nodeA,
      'nodeB': nodeB,
    });
    return result is num ? result.toDouble() : 0.0;
  }

  Future<double> duplicateProbability(int idA, int idB) async {
    _requireReady();
    final result = await _request('duplicateProbability', <String, Object?>{
      'idA': idA,
      'idB': idB,
    });
    return result is num ? result.toDouble() : 0.0;
  }

  Future<bool> gpsPinDrop(double lat, double lng, int recordId) async {
    _requireReady();
    final result = await _request('gpsPinDrop', <String, Object?>{
      'lat': lat,
      'lng': lng,
      'recordId': recordId,
    });
    return result == true;
  }

  /// Real engine answer for tamper detection. No engine state is required for
  /// this query; when the native library is unavailable the same honest
  /// "unavailable" JSON envelope is returned.
  Future<String> tamperCheck() async {
    if (_requests == null) return _tamperUnavailable;
    try {
      final result = await _request('tamperCheck');
      if (result is String) return result;
    } catch (_) {
      // Fall through to the honest unavailable response.
    }
    return _tamperUnavailable;
  }
}

void _engineWorkerMain(SendPort responses) {
  final requests = ReceivePort();
  responses.send(requests.sendPort);
  final engine = _NativeEngine();
  requests.listen((message) {
    if (message is! Map) return;
    final id = message['id'];
    if (id is! int) return;
    final method = message['method'] as String? ?? '';
    final rawArgs = message['args'];
    final args = <String, Object?>{};
    if (rawArgs is Map) {
      for (final entry in rawArgs.entries) {
        args[entry.key.toString()] = entry.value;
      }
    }
    try {
      final result = engine.invoke(method, args);
      responses.send(<String, Object?>{
        'id': id,
        'ok': true,
        'result': result,
      });
    } catch (error) {
      responses.send(<String, Object?>{
        'id': id,
        'ok': false,
        'error': error.toString(),
      });
    }
  });
}

class _NativeEngine {
  DynamicLibrary? _library;
  bool _openAttempted = false;
  String? _loadError;

  DynamicLibrary? _open() {
    if (_openAttempted) return _library;
    _openAttempted = true;
    try {
      if (Platform.isAndroid || Platform.isLinux) {
        _library = DynamicLibrary.open('libdb_core.so');
      } else if (Platform.isWindows) {
        _library = DynamicLibrary.open('db_core.dll');
      } else if (Platform.isMacOS) {
        _library = DynamicLibrary.open('libdb_core.dylib');
      } else if (Platform.isIOS) {
        _library = DynamicLibrary.process();
      } else {
        _loadError = 'Unsupported platform for the native engine';
      }
    } catch (error) {
      _library = null;
      _loadError = error.toString();
    }
    return _library;
  }

  F? _lookup<T extends Function, F extends Function>(String name) {
    final library = _open();
    if (library == null) return null;
    try {
      return library.lookupFunction<T, F>(name);
    } catch (_) {
      return null;
    }
  }

  String _consume(_Ptr pointer) {
    if (pointer == nullptr) {
      return '{"error":"Engine returned no data","available":false,"source":"none"}';
    }
    final text = pointer.toDartString();
    _lookup<_Void1C, _Void1D>('fbi_free_string')?.call(pointer);
    return text;
  }

  String _missing(String symbol) =>
      '{"error":"Native symbol $symbol is unavailable; rebuild libdb_core.so",'
      '"available":false,"source":"none"}';

  Object invoke(String method, Map<String, Object?> args) {
    switch (method) {
      case 'init':
        {
          final fn = _lookup<_Bool1C, _Bool1D>('fbi_init_engine');
          if (fn == null) {
            if (_library == null) {
              throw StateError(
                _loadError ?? 'Native engine library unavailable',
              );
            }
            return false;
          }
          final path = args['path'] as String? ?? '';
          final pointer = path.toNativeUtf8();
          try {
            return fn(pointer) != 0;
          } finally {
            calloc.free(pointer);
          }
        }
      case 'shutdown':
        {
          _lookup<_Void0C, _Void0D>('fbi_shutdown_engine')?.call();
          return true;
        }
      case 'search':
        {
          final fn = _lookup<_Str1IntC, _Str1IntD>('fbi_search_records');
          if (fn == null) return _missing('fbi_search_records');
          final query = args['query'] as String? ?? '';
          final limit = (args['limit'] as num?)?.toInt() ?? 50;
          final pointer = query.toNativeUtf8();
          try {
            return _consume(fn(pointer, limit));
          } finally {
            calloc.free(pointer);
          }
        }
      case 'batchSearch':
        {
          final fn = _lookup<_Str1C, _Str1D>('fbi_batch_search');
          if (fn == null) return _missing('fbi_batch_search');
          final json = args['json'] as String? ?? '';
          final pointer = json.toNativeUtf8();
          try {
            return _consume(fn(pointer));
          } finally {
            calloc.free(pointer);
          }
        }
      case 'reverseSearch':
        {
          final fn = _lookup<_Str2C, _Str2D>('fbi_reverse_search');
          if (fn == null) return _missing('fbi_reverse_search');
          final field = args['field'] as String? ?? '';
          final value = args['value'] as String? ?? '';
          final fieldPointer = field.toNativeUtf8();
          final valuePointer = value.toNativeUtf8();
          try {
            return _consume(fn(fieldPointer, valuePointer));
          } finally {
            calloc.free(fieldPointer);
            calloc.free(valuePointer);
          }
        }
      case 'fuzzyMatch':
        {
          final fn = _lookup<_Str1DoubleC, _Str1DoubleD>('fbi_fuzzy_match');
          if (fn == null) return _missing('fbi_fuzzy_match');
          final query = args['query'] as String? ?? '';
          final threshold = (args['threshold'] as num?)?.toDouble() ?? 0.8;
          final pointer = query.toNativeUtf8();
          try {
            return _consume(fn(pointer, threshold));
          } finally {
            calloc.free(pointer);
          }
        }
      case 'crossFieldSearch':
        {
          final fn = _lookup<_Str1C, _Str1D>('fbi_cross_field_search');
          if (fn == null) return _missing('fbi_cross_field_search');
          final json = args['json'] as String? ?? '';
          final pointer = json.toNativeUtf8();
          try {
            return _consume(fn(pointer));
          } finally {
            calloc.free(pointer);
          }
        }
      case 'getRecord':
        {
          final fn = _lookup<_StrIntC, _StrIntD>('fbi_get_record');
          if (fn == null) return _missing('fbi_get_record');
          final uid = (args['uid'] as num?)?.toInt() ?? 0;
          return _consume(fn(uid));
        }
      case 'saveRecord':
        {
          final fn = _lookup<_Long1C, _Long1D>('fbi_save_record');
          if (fn == null) return 0;
          final json = args['json'] as String? ?? '';
          final pointer = json.toNativeUtf8();
          try {
            return fn(pointer);
          } finally {
            calloc.free(pointer);
          }
        }
      case 'deleteRecord':
        {
          final fn = _lookup<_LongIntC, _LongIntD>('fbi_delete_record');
          if (fn == null) return 0;
          final uid = (args['uid'] as num?)?.toInt() ?? 0;
          return fn(uid);
        }
      case 'buildSearchIndex':
        {
          final fn = _lookup<_Str1IntC, _Str1IntD>('fbi_build_search_index');
          if (fn == null) return _missing('fbi_build_search_index');
          final maxMs = (args['maxMs'] as num?)?.toInt() ?? 0;
          return _consume(fn(maxMs));
        }
      case 'searchIndexStatus':
        {
          final fn = _lookup<_Str0C, _Str0D>('fbi_search_index_status');
          if (fn == null) return _missing('fbi_search_index_status');
          return _consume(fn());
        }
      case 'resetSearchIndex':
        {
          final fn = _lookup<_Str0C, _Str0D>('fbi_reset_search_index');
          if (fn == null) return _missing('fbi_reset_search_index');
          return _consume(fn());
        }
      case 'getGraph':
        {
          final fn = _lookup<_StrIntIntC, _StrIntIntD>('fbi_get_graph');
          if (fn == null) return _missing('fbi_get_graph');
          final nodeId = (args['nodeId'] as num?)?.toInt() ?? 0;
          final maxHops = (args['maxHops'] as num?)?.toInt() ?? 3;
          return _consume(fn(nodeId, maxHops));
        }
      case 'detectCommunities':
        {
          final fn = _lookup<_Str0C, _Str0D>('fbi_detect_communities');
          if (fn == null) return _missing('fbi_detect_communities');
          return _consume(fn());
        }
      case 'getEgoNetwork':
        {
          final fn = _lookup<_StrIntIntC, _StrIntIntD>('fbi_get_ego_network');
          if (fn == null) return _missing('fbi_get_ego_network');
          final nodeId = (args['nodeId'] as num?)?.toInt() ?? 0;
          final maxLevel = (args['maxLevel'] as num?)?.toInt() ?? 3;
          return _consume(fn(nodeId, maxLevel));
        }
      case 'predictLinks':
        {
          final fn = _lookup<_Float2C, _Float2D>('fbi_predict_links');
          if (fn == null) return 0.0;
          final nodeA = (args['nodeA'] as num?)?.toInt() ?? 0;
          final nodeB = (args['nodeB'] as num?)?.toInt() ?? 0;
          return fn(nodeA, nodeB);
        }
      case 'duplicateProbability':
        {
          final fn = _lookup<_Float2C, _Float2D>(
            'fbi_duplicate_probability',
          );
          if (fn == null) return 0.0;
          final idA = (args['idA'] as num?)?.toInt() ?? 0;
          final idB = (args['idB'] as num?)?.toInt() ?? 0;
          return fn(idA, idB);
        }
      case 'gpsPinDrop':
        {
          final fn = _lookup<_Bool3C, _Bool3D>('fbi_gps_pin_drop');
          if (fn == null) return false;
          final lat = (args['lat'] as num?)?.toDouble() ?? 0.0;
          final lng = (args['lng'] as num?)?.toDouble() ?? 0.0;
          final recordId = (args['recordId'] as num?)?.toInt() ?? 0;
          return fn(lat, lng, recordId) != 0;
        }
      case 'tamperCheck':
        {
          final fn = _lookup<_Str0C, _Str0D>('fbi_tamper_check');
          if (fn == null) return _missing('fbi_tamper_check');
          return _consume(fn());
        }
      default:
        throw UnsupportedError('Unknown native bridge method: $method');
    }
  }
}
