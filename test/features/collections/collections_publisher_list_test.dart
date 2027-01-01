import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mangabaka_app/core/di/service_locator.dart';
import 'package:mangabaka_app/core/localization/localization_service.dart';
import 'package:mangabaka_app/core/widgets/design/mb_spinner.dart';
import 'package:mangabaka_app/features/collections/widgets/collections_browse_tabs.dart';
import 'package:mangabaka_app/features/publisher/models/publisher.dart';

void main() {
  tearDown(resetServiceLocator);

  testWidgets('the spinner keeps turning between two pages', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);

    Future<void> show({required bool loading, required bool hasNext}) =>
        tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: CollectionsPublisherList(
                l10n: LocalizationService(),
                scroll: scroll,
                publisher: Publisher(
                  id: '7',
                  type: 'company',
                  subType: 'publisher',
                  aliases: const [],
                  name: 'Kodansha',
                ),
                list: const [],
                editionFilter: 'Deluxe',
                canChangePublisher: true,
                loadingList: loading,
                listFailed: false,
                hasNext: hasNext,
                onChangePublisher: () {},
                onEditionFilterChanged: (_) {},
                onOpenCollection: (_) {},
                onRetry: () {},
              ),
            ),
          ),
        );

    final spinner = find.byType(MbSpinner);
    await show(loading: true, hasNext: true);
    final first = tester.state(spinner);
    await show(loading: false, hasNext: true);
    expect(spinner, findsOneWidget);
    await show(loading: true, hasNext: true);
    expect(tester.state(spinner), same(first));

    await show(loading: false, hasNext: false);
    expect(spinner, findsNothing);
  });
}
