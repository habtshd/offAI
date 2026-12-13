// Conditional export keeps native-only FFI and dart:io dependencies out
// of browser builds.
export 'offai_app_web.dart'
    if (dart.library.io) 'offai_app_native.dart';
