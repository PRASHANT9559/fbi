/// Conditional export: real FFI on mobile/desktop, safe stub on web.
library;

export 'rust_bridge_stub.dart' if (dart.library.ffi) 'rust_bridge_ffi.dart';
