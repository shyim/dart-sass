// Copyright 2024 Google Inc. Use of this source code is governed by an
// MIT-style license that can be found in the LICENSE file or at
// https://opensource.org/licenses/MIT.

// Stub implementations for cli_pkg/js.dart when compiling to WASM.
// WASM doesn't have access to dart:js so we provide constants.

/// Whether we're running as JS (browser or Node.js).
const bool isJS = false;

/// Whether we're running as Node.js (not browser or Dart VM).
bool get isNodeJs => false;

/// Whether we're running as browser (not Node.js or Dart VM).
bool get isBrowser => true;

/// Stub for wrapJSExceptions - just runs the callback in WASM.
T wrapJSExceptions<T>(T Function() callback) => callback();
