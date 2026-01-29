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
final class WasmNodeImporter {
  final JSFunction? _canonicalize;
  final JSFunction? _load;

  WasmNodeImporter(this._canonicalize, this._load);

  /// Tries to load [url] relative to [previous].
  /// For WASM, we don't have filesystem access, so this always returns null.
  (String contents, String url)? loadRelative(
    String url,
    Uri? previous,
    bool forImport,
  ) => null;

  /// Loads the stylesheet at [url].
  (String contents, String url)? load(
    String url,
    Uri? previous,
    bool forImport,
  ) {
    if (_canonicalize == null || _load == null) return null;

    // First canonicalize the URL
    final canonicalResult = _canonicalize.callAsFunction(
      null,
      url.toJS,
      previous?.toString().toJS,
    );
    if (canonicalResult == null || canonicalResult.isUndefinedOrNull) {
      return null;
    }

    final canonicalUrl = (canonicalResult as JSString).toDart;

    // Then load the contents
    final loadResult = _load.callAsFunction(null, canonicalUrl.toJS);
    if (loadResult == null || loadResult.isUndefinedOrNull) {
      return null;
    }

    final jsResult = JSImporterResult._(loadResult as JSObject);
    final contents = jsResult.contents;
    if (contents == null) return null;

    return (contents, jsResult.url ?? canonicalUrl);
  }

  /// Async version of [load].
  Future<(String contents, String url)?> loadAsync(
    String url,
    Uri? previous,
    bool forImport,
  ) async => load(url, previous, forImport);
}
