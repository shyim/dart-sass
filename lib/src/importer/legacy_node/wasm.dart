// Copyright 2024 Google Inc. Use of this source code is governed by an
// MIT-style license that can be found in the LICENSE file or at
// https://opensource.org/licenses/MIT.

import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// Extension type for the importer result from JavaScript.
extension type JSImporterResult._(JSObject _) implements JSObject {
  external String? get contents;
  external String? get syntax;
  external String? get url;
}

/// A WASM-compatible NodeImporter that delegates to JavaScript callbacks.
final class NodeImporter {
  final JSFunction? _canonicalize;
  final JSFunction? _load;
  final void Function(String)? _log;

  NodeImporter(
    this._canonicalize,
    this._load, [
    this._log,
  ]);

  void _logMessage(String msg) {
    _log?.call(msg);
  }

  /// Tries to load [url] relative to [previous].
  (String contents, String url)? loadRelative(
    String url,
    Uri? previous,
    bool forImport,
  ) {
    _logMessage('[Dart] loadRelative called: url=$url, previous=$previous');
    // Try loading through the normal load mechanism
    return load(url, previous, forImport);
  }

  /// Loads the stylesheet at [url].
  (String contents, String url)? load(
    String url,
    Uri? previous,
    bool forImport,
  ) {
    _logMessage('[Dart] WasmNodeImporter.load called: url=$url, previous=$previous');
    if (_canonicalize == null || _load == null) {
      _logMessage('[Dart] _canonicalize or _load is null');
      return null;
    }

    // First canonicalize the URL
    final canonicalResult = _canonicalize.callAsFunction(
      null,
      url.toJS,
      previous?.toString().toJS,
    );
    _logMessage('[Dart] canonicalize returned: $canonicalResult');
    if (canonicalResult == null || canonicalResult.isUndefinedOrNull) {
      _logMessage('[Dart] canonicalize returned null/undefined');
      return null;
    }

    final canonicalUrl = (canonicalResult as JSString).toDart;
    _logMessage('[Dart] canonicalUrl: $canonicalUrl');

    // Then load the contents
    final loadResult = _load.callAsFunction(null, canonicalUrl.toJS);
    _logMessage('[Dart] load returned: $loadResult');
    if (loadResult == null || loadResult.isUndefinedOrNull) {
      _logMessage('[Dart] load returned null/undefined');
      return null;
    }

    final jsResult = JSImporterResult._(loadResult as JSObject);
    final contents = jsResult.contents;
    if (contents == null) {
      _logMessage('[Dart] contents is null');
      return null;
    }

    final resultUrl = jsResult.url ?? canonicalUrl;
    _logMessage('[Dart] Returning contents (${contents.length} chars) with url: $resultUrl');
    return (contents, resultUrl);
  }

  /// Async version of [load].
  Future<(String contents, String url)?> loadAsync(
    String url,
    Uri? previous,
    bool forImport,
  ) async => load(url, previous, forImport);
}
