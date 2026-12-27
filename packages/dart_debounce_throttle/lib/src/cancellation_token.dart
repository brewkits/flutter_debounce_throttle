// Pure Dart - no Flutter dependencies.

import 'dart:async';

/// A token that can be checked for cancellation status.
///
/// Used to cooperatively cancel async operations in Dart, since
/// Dart Futures cannot be forcefully interrupted.
///
/// Use [onCancel] to also stop the work itself, such as an HTTP request:
///
/// ```dart
/// final dioToken = CancelToken();
/// token.onCancel(dioToken.cancel);
/// final response = await dio.get('/search', cancelToken: dioToken);
/// ```
class CancellationToken {
  bool _isCancelled = false;
  final List<void Function()> _callbacks = [];

  /// Whether cancellation has been requested.
  bool get isCancelled => _isCancelled;

  /// Request cancellation. Only the first call has an effect.
  void cancel() {
    if (_isCancelled) return;
    _isCancelled = true;
    final callbacks = List.of(_callbacks);
    _callbacks.clear();
    callbacks.forEach(_run);
  }

  /// Runs [callback] once when cancellation is requested, or right away if it
  /// already was.
  ///
  /// An error thrown by [callback] is reported to the current zone as
  /// uncaught, so that it cannot stop the call that replaces this one.
  void onCancel(void Function() callback) {
    if (_isCancelled) {
      _run(callback);
    } else {
      _callbacks.add(callback);
    }
  }

  static void _run(void Function() callback) {
    try {
      callback();
    } catch (error, stackTrace) {
      Zone.current.handleUncaughtError(error, stackTrace);
    }
  }

  /// Throws a [CancellationException] if cancellation has been requested.
  void throwIfCancelled() {
    if (_isCancelled) {
      throw CancellationException();
    }
  }
}

/// Exception thrown when an operation is cancelled via [CancellationToken].
class CancellationException implements Exception {
  final String message;
  CancellationException([this.message = 'Operation was cancelled']);

  @override
  String toString() => 'CancellationException: $message';
}
