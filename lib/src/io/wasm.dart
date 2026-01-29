// Copyright 2016 Google Inc. Use of this source code is governed by an
// MIT-style license that can be found in the LICENSE file or at
// https://opensource.org/licenses/MIT.

// WASM-compatible IO implementation that throws UnsupportedError for
// filesystem operations. Use compileString() instead of compile() in WASM.

import 'package:path/path.dart' as p;
import 'package:watcher/watcher.dart';

class FileSystemException {
  final String message;
  final String? path;

  FileSystemException._(this.message, this.path);

  @override
  String toString() => path != null ? "${p.prettyUri(p.toUri(path!))}: $message" : message;
}

bool get isWindows => false;

bool get isMacOS => false;

bool get hasTerminal => false;

bool get supportsAnsiEscapes => false;

void safePrint(Object? message) {
  // In WASM, we can't print to stdout. This is a no-op.
}

void printError(Object? message) {
  // In WASM, we can't print to stderr. This is a no-op.
}

String readFile(String path) {
  throw UnsupportedError("readFile() is not supported in WASM. Use compileString() instead.");
}

void writeFile(String path, String contents) {
  throw UnsupportedError("writeFile() is not supported in WASM.");
}

void deleteFile(String path) {
  throw UnsupportedError("deleteFile() is not supported in WASM.");
}

Future<String> readStdin() async {
  throw UnsupportedError("readStdin() is not supported in WASM.");
}

bool fileExists(String path) {
  throw UnsupportedError("fileExists() is not supported in WASM.");
}

bool dirExists(String path) {
  throw UnsupportedError("dirExists() is not supported in WASM.");
}

bool linkExists(String path) {
  throw UnsupportedError("linkExists() is not supported in WASM.");
}

void ensureDir(String path) {
  throw UnsupportedError("ensureDir() is not supported in WASM.");
}

Iterable<String> listDir(String path, {bool recursive = false}) {
  throw UnsupportedError("listDir() is not supported in WASM.");
}

String realpath(String path) {
  throw UnsupportedError("realpath() is not supported in WASM.");
}

DateTime modificationTime(String path) {
  throw UnsupportedError("modificationTime() is not supported in WASM.");
}

String? getEnvironmentVariable(String name) => null;

int _exitCode = 0;

int get exitCode => _exitCode;

set exitCode(int value) {
  _exitCode = value;
}

Future<Stream<WatchEvent>> watchDir(String path, {bool poll = false}) {
  throw UnsupportedError("watchDir() is not supported in WASM.");
}
