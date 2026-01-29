// Copyright 2024 Google Inc. Use of this source code is governed by an
// MIT-style license that can be found in the LICENSE file or at
// https://opensource.org/licenses/MIT.

// WASM entry point for Dart Sass.
// This provides a minimal API for compiling Sass strings to CSS.

import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:sass/src/syntax.dart';
import 'package:sass/src/visitor/serialize.dart';
import 'package:sass/src/ast/sass.dart';
import 'package:sass/src/visitor/evaluate.dart';
import 'package:sass/src/logger.dart';
import 'package:sass/src/importer/legacy_node.dart';

@JS('console.log')
external void consoleLog(String message);

void _logWrapper(String msg) => consoleLog(msg);

/// Creates a result object with css and optional sourceMap.
JSObject _createResultObject(String css, String? sourceMap) {
  final obj = JSObject();
  obj['css'] = css.toJS;
  if (sourceMap != null) {
    obj['sourceMap'] = sourceMap.toJS;
  }
  return obj;
}

/// Creates an error object.
JSObject _createErrorObject(String message, [String? stackTrace]) {
  final obj = JSObject();
  obj['error'] = true.toJS;
  obj['message'] = message.toJS;
  if (stackTrace != null) {
    obj['stack'] = stackTrace.toJS;
  }
  return obj;
}

/// Compiles a Sass string to CSS.
JSObject _compileStringImpl(String source, JSObject? options) {
  try {
    consoleLog('[Dart] _compileStringImpl called');
    var syntax = Syntax.scss;
    var style = OutputStyle.expanded;
    var generateSourceMap = false;
    Object? url;
    NodeImporter? nodeImporter;

    if (options != null) {
      final syntaxVal = (options['syntax'] as JSString?)?.toDart;
      if (syntaxVal != null) {
        switch (syntaxVal) {
          case 'sass':
            syntax = Syntax.sass;
          case 'css':
            syntax = Syntax.css;
        }
      }

      final styleVal = (options['style'] as JSString?)?.toDart;
      if (styleVal == 'compressed') {
        style = OutputStyle.compressed;
      }

      final urlVal = (options['url'] as JSString?)?.toDart;
      if (urlVal != null) {
        url = Uri.parse(urlVal);
      }

      final sourceMapVal = options['sourceMap'];
      if (sourceMapVal != null && sourceMapVal.isA<JSBoolean>()) {
        generateSourceMap = (sourceMapVal as JSBoolean).toDart;
      }

      // Check for importer callbacks
      final importerObj = options['importer'];
      if (importerObj != null && !importerObj.isUndefinedOrNull) {
        consoleLog('[Dart] Found importer in options');
        final importerJsObj = importerObj as JSObject;
        final canonicalize = importerJsObj['canonicalize'] as JSFunction?;
        final load = importerJsObj['load'] as JSFunction?;
        consoleLog('[Dart] canonicalize: ${canonicalize != null}, load: ${load != null}');
        if (canonicalize != null && load != null) {
          nodeImporter = NodeImporter(canonicalize, load, _logWrapper);
          consoleLog('[Dart] Created NodeImporter');
        }
      }
    }

    consoleLog('[Dart] Parsing stylesheet...');
    var stylesheet = Stylesheet.parse(source, syntax, url: url);
    consoleLog('[Dart] Parsed stylesheet');

    consoleLog('[Dart] Calling evaluate with nodeImporter: ${nodeImporter != null}');
    // Use nodeImporter to bypass ImportCache which has isBrowser checks
    var evaluateResult = evaluate(
      stylesheet,
      nodeImporter: nodeImporter,
      logger: Logger.quiet,
      sourceMap: generateSourceMap,
    );
    consoleLog('[Dart] Evaluation complete');

    var serializeResult = serialize(
      evaluateResult.stylesheet,
      style: style,
      sourceMap: generateSourceMap,
      logger: Logger.quiet,
    );

    String? sourceMapJson;
    if (serializeResult.sourceMap != null) {
      sourceMapJson = jsonEncode(serializeResult.sourceMap!.toJson());
    }

    return _createResultObject(serializeResult.$1, sourceMapJson);
  } catch (e, stackTrace) {
    consoleLog('[Dart] Exception caught: ${e.runtimeType}');
    var errorType = e.runtimeType.toString();
    var errorMsg = '';
    try {
      errorMsg = e.toString();
      if (errorMsg.isEmpty) {
        if (e is Error) {
          errorMsg = 'Error with no message';
        }
      }
    } catch (e2) {
      errorMsg = 'Failed to get error message: $e2';
    }
    return _createErrorObject('$errorType: $errorMsg', stackTrace.toString());
  }
}

@JS('compileString')
external set _compileString(JSFunction value);

@JS('version')
external set _version(String value);

/// Main entry point - sets up the WASM exports.
void main() {
  _compileString = ((JSString source, [JSObject? options]) {
    return _compileStringImpl(source.toDart, options);
  }).toJS;
  _version = '1.97.3';
}
