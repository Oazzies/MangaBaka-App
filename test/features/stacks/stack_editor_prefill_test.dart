import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/features/series/models/series.dart';
import 'package:mangabaka_app/features/stacks/controllers/stack_editor_controller.dart';
import 'package:mangabaka_app/features/stacks/models/stack_enums.dart';

import '../../support/fixtures.dart';
import 'fake_stack_service.dart';

Series _series(int id) =>
    Series.fromJson({...Fixtures.seriesJson(id), 'id': id});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final service = FakeStacksService();

  test('a list fills a new stack in, public once there are 5 series', () {
    final five = StackEditorController(service: service);
    five.prefill(
      name: 'x' * 255,
      series: [for (var i = 1; i <= 5; i++) _series(i)],
    );
    expect(five.title.text, hasLength(StackLimits.titleMax));
    expect(five.entries.map((e) => e.seriesId), ['1', '2', '3', '4', '5']);
    expect(five.visibility, StackVisibility.public);
    expect(five.problems, isEmpty);
    expect(five.ratingTooLow, isFalse);
    expect(five.dirty, isTrue);
    expect(service.calls, isEmpty);
    five.dispose();

    final four = StackEditorController(service: service);
    four.prefill(
      name: 'Few',
      series: [for (var i = 1; i <= 4; i++) _series(i)],
    );
    expect(four.visibility, StackVisibility.draft);
    expect(four.problems, isEmpty);
    four.dispose();
  });

  test('a list longer than a stack can hold is cut at the limit', () {
    final c = StackEditorController(service: service);
    c.prefill(
      name: 'Long',
      series: [for (var i = 1; i <= 130; i++) _series(i)],
    );
    expect(c.entries, hasLength(StackLimits.entriesMax));
    expect(c.entries.last.seriesId, '100');
    expect(c.problems, isEmpty);
    c.dispose();
  });
}
