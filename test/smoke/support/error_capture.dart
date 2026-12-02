import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _origin = Expando<String>();

/// Collects every framework error, overflows included, so a sweep reports them all.
///
/// Uncaught async errors still reach the binding: it asserts it saw them.
List<FlutterErrorDetails> captureFlutterErrors() {
  final errors = <FlutterErrorDetails>[];
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    if (details.library == 'Flutter test framework') {
      previous?.call(details);
      return;
    }
    // Read now: the render object is disposed by the time the test reports.
    _origin[details] = _creatorChain(details);
    errors.add(details);
  };
  addTearDown(() => FlutterError.onError = previous);
  return errors;
}

/// Overflows carry no stack into lib/; the widgets that built the render object do.
String? _creatorChain(FlutterErrorDetails details) {
  final collect = details.informationCollector;
  if (collect == null) return null;
  for (final node in collect()) {
    final value = node.value;
    if (value is! RenderObject) continue;
    final creator = value.debugCreator;
    if (creator is DebugCreator) {
      return creator.element.debugGetCreatorChain(16);
    }
  }
  return null;
}

final _libLocation = RegExp(r'/(lib/[\w/]+\.dart:\d+)');

/// The first lines of each distinct error, with where in lib/ it came from.
String describeErrors(List<FlutterErrorDetails> errors) {
  final seen = <String>{};
  final out = StringBuffer();
  for (final e in errors) {
    final summary = e.exceptionAsString().split('\n').take(3).join('\n    ');
    final where =
        _origin[e] ??
        _libLocation.firstMatch('${e.stack}'.replaceAll(r'\', '/'))?.group(1);
    final line = '  $summary${where == null ? '' : '\n    in $where'}';
    if (seen.add(line)) out.writeln(line);
  }
  return out.toString();
}
