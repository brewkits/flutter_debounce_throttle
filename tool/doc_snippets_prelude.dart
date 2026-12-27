// Names that the documentation samples use without declaring them.
// Used by check_doc_snippets.dart; not part of any package.
import 'package:flutter/material.dart';
import 'package:flutter_debounce_throttle_hooks/flutter_debounce_throttle_hooks.dart';

class User {}

class LogEntry {}

class AnalyticsEvent {
  AnalyticsEvent(this.name);
  final String name;
}

class Document {}

abstract class Api {
  Future<List<User>> search(String query);
  Future<User?> findUser(String id);
  Future<void> submit(Object? data);
  Future<void> pay(Object order, {required String idempotencyKey});
  Future<Object> getData();
  Future<void> call();
  Future<void> like(String postId);
  Future<void> sync();
  Future<void> sendMessage(String text);
  Future<void> saveDraft(Document document);
}

abstract class Database {
  Future<void> insertBatch(List<LogEntry> entries);
}

abstract class Analytics {
  Future<void> trackBatch(List<AnalyticsEvent> events);
}

abstract class Log {
  void warn(String message);
}

late Api api;
late Database db;
late Analytics analytics;
late Log log;
late LogEntry logEntry;
late String query, id, orderId, paymentKey;
late Object data, order;
late List<String> files;
late String text;
late String filterText;
late ScrollController scrollController;
late Stream<int> counterStream;
late Stream<String> searchQueryStream;
late Stream<Offset> mouseMoveStream;
late AsyncDebouncer asyncDebouncer;
late ConcurrentAsyncThrottler concurrentThrottler;

const kDebugMode = true;

Future<void> processPayment([Object? order]) async {}
Future<void> showPaymentStatus(String key) async {}
Future<void> submitOrder([Object? order]) async {}
Future<void> submitForm() async {}
Future<void> uploadFile() async {}
Future<void> upload(String file) async {}
Future<void> callUpstreamApi() async {}
Future<void> callExpensiveApi() async {}
Future<Object> fetchData() async => '';
Future<List<User>> searchUsers(String query) async => [];
void sendConfirmationEmail(Object order) {}
void refreshCache() {}
void search(String query) {}
void performSearch(String query) {}
void validate(String text) {}
void validateEmail(String text) {}
void save(String item) {}
void submit() {}
void navigate() {}
void openDetails() {}
void updateUI([Object? data]) {}
void updateCounter(int value) {}
void updateCursor(Offset position) {}
void updateParallax(double pixels) {}
void showError(Object error) {}
void showSuccess() {}
void showBusy() {}
void showLoading() {}
void showRateLimitError() {}
void showRetry(Duration wait) {}
void showSuccessDialog() {}
void showUser(User? user) {}
void showUsers(List<User>? users) {}

class MyApp extends _Placeholder {
  const MyApp({super.key});
}

class CounterDisplay extends _Placeholder {
  const CounterDisplay({super.key});
}

class SearchResults extends _Placeholder {
  const SearchResults({super.key});
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});
  @override
  State<SearchPage> createState() => throw UnimplementedError();
}

class FormPage extends StatefulWidget {
  const FormPage({super.key});
  @override
  State<FormPage> createState() => throw UnimplementedError();
}

class CanvasView extends _Placeholder {
  const CanvasView({super.key});
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox();
}
