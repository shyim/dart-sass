// Copyright 2018 Google Inc. Use of this source code is governed by an
// MIT-style license that can be found in the LICENSE file or at
// https://opensource.org/licenses/MIT.

// WASM-compatible version of ImportCache that removes browser checks.

import 'package:collection/collection.dart';
import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

import 'ast/sass.dart';
import 'importer.dart';
import 'importer/canonicalize_context.dart';
import 'importer/no_op.dart';
import 'importer/utils.dart';
import 'util/map.dart';
import 'util/nullable.dart';
import 'utils.dart';

/// A canonicalized URL and the importer that canonicalized it.
///
/// This also includes the URL that was originally passed to the importer, which
/// may be resolved relative to a base URL.
typedef CanonicalizeResult = (Importer, Uri, {Uri originalUrl});

/// An in-memory cache of parsed stylesheets that have been imported by Sass.
/// WASM-compatible version without browser checks.
@sealed
class WasmImportCache {
  /// The importers to use when loading new Sass files.
  final List<Importer> _importers;

  /// Whether to parse Sass selectors during import.
  final bool _parseSelectors;

  /// The parsed stylesheets for each canonicalized import URL.
  final _importCache = <Uri, Stylesheet?>{};

  /// The import results for each canonicalized import URL.
  final _resultsCache = <Uri, ImporterResult>{};

  /// A map from a non-canonical URL to each possible canonical URL.
  final _canonicalizeCache = <(Uri, {bool forImport}), CanonicalizeResult?>{};

  /// A map from a non-canonical URL/importer/baseUrl triple to the canonical URL.
  final _perImporterCanonicalizeCache = <(Importer, Uri, {bool forImport}), CanonicalizeResult?>{};

  /// The original relative URLs for each non-canonical URL/importer pair.
  final _nonCanonicalRelativeUrls = <(Importer, Uri, {bool forImport}), Uri>{};

  /// Creates an import cache with the given importers.
  WasmImportCache(List<Importer> importers, {bool parseSelectors = false})
      : _importers = List.unmodifiable(importers),
        _parseSelectors = parseSelectors;

  /// Canonicalizes [url] according to one of this cache's importers.
  CanonicalizeResult? canonicalize(
    Uri url, {
    Importer? baseImporter,
    Uri? baseUrl,
    bool forImport = false,
  }) {
    // Try resolving relative to baseImporter first
    if (baseImporter != null && url.scheme == '') {
      var resolvedUrl = baseUrl?.resolveUri(url) ?? url;
      var key = (baseImporter, resolvedUrl, forImport: forImport);
      var relativeResult = _perImporterCanonicalizeCache.putIfAbsent(
        key,
        () {
          var (result, cacheable) = _canonicalize(
            baseImporter,
            resolvedUrl,
            baseUrl,
            forImport,
          );
          assert(
            cacheable,
            "Relative loads should always be cacheable because they never "
            "provide access to the containing URL.",
          );
          if (baseUrl != null) _nonCanonicalRelativeUrls[key] = url;
          return result;
        },
      );
      if (relativeResult != null) return relativeResult;
    }

    var key = (url, forImport: forImport);
    if (_canonicalizeCache.containsKey(key)) return _canonicalizeCache[key];

    var cacheable = true;
    for (var i = 0; i < _importers.length; i++) {
      var importer = _importers[i];
      var perImporterKey = (importer, url, forImport: forImport);
      switch (_perImporterCanonicalizeCache.getOption(perImporterKey)) {
        case (var result?,):
          return result;
        case (null,):
          continue;
      }

      switch (_canonicalize(importer, url, baseUrl, forImport)) {
        case (var result?, true):
          _perImporterCanonicalizeCache[perImporterKey] = result;
          return _canonicalizeCache[key] = result;
        case (var result?, false):
          cacheable = false;
          if (result != null) {
            _perImporterCanonicalizeCache[perImporterKey] = result;
            return result;
          }
        case (null, _):
          _perImporterCanonicalizeCache[perImporterKey] = null;
      }
    }

    if (cacheable) _canonicalizeCache[key] = null;
    return null;
  }

  /// Tries to canonicalize [url] using [importer].
  (CanonicalizeResult?, bool cacheable) _canonicalize(
    Importer importer,
    Uri url,
    Uri? baseUrl,
    bool forImport,
  ) {
    var canonicalize = forImport
        ? () => inImportRule(() => importer.canonicalize(url))
        : () => importer.canonicalize(url);

    var passContainingUrl = baseUrl != null &&
        (url.scheme == '' || importer.isNonCanonicalScheme(url.scheme));

    Uri? result;
    bool cacheable;
    if (passContainingUrl) {
      result = withContainingUrl(baseUrl, canonicalize);
      cacheable = false;
    } else {
      result = canonicalize();
      cacheable = true;
    }

    if (result == null) return (null, cacheable);

    if (result.scheme == '') {
      // Log warning about relative canonical URL - but don't use logger to avoid IO
    }

    return ((importer, result, originalUrl: url), cacheable);
  }

  /// Tries to import [canonicalUrl] using [importer].
  Stylesheet? importCanonical(
    Importer importer,
    Uri canonicalUrl, {
    Uri? originalUrl,
    bool quiet = false,
  }) {
    return _importCache.putIfAbsent(canonicalUrl, () {
      var result = importer.load(canonicalUrl);
      if (result == null) return null;

      _resultsCache[canonicalUrl] = result;

      return Stylesheet.parse(
        result.contents,
        result.syntax,
        url: canonicalUrl,
        parseSelectors: _parseSelectors,
      );
    });
  }

  /// Return the URL to use in a source map for [canonicalUrl].
  Uri sourceMapUrl(Uri canonicalUrl) =>
      _resultsCache[canonicalUrl]?.sourceMapUrl ?? canonicalUrl;

  /// Clears the cached canonical version of the given non-canonical [url].
  void clearCanonicalize(Uri url) {
    _canonicalizeCache.remove((url, forImport: false));
    _canonicalizeCache.remove((url, forImport: true));

    var relativeKeysToClear = [
      for (var key in _perImporterCanonicalizeCache.keys)
        if (key.$2 == url) key,
    ];
    for (var key in relativeKeysToClear) {
      _perImporterCanonicalizeCache.remove(key);
    }
  }

  /// Clears the cached parse tree for [canonicalUrl].
  void clearImport(Uri canonicalUrl) {
    _resultsCache.remove(canonicalUrl);
    _importCache.remove(canonicalUrl);
  }
}
