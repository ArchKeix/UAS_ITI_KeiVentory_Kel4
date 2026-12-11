import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:keikaicraft_inventory/features/inventory/application/inventory_controller.dart';
import 'package:keikaicraft_inventory/features/inventory/data/inventory_repository.dart';
import 'package:keikaicraft_inventory/features/inventory/presentation/inventory_scope.dart';
import 'package:keikaicraft_inventory/features/inventory/presentation/pages/monitoring_page.dart';
import 'package:keikaicraft_inventory/features/inventory/presentation/widgets/monitoring_page_header.dart';

void main() {
  const List<Size> sizes = <Size>[
    Size(360, 900),
    Size(430, 1000),
    Size(360, 480),
    Size(844, 390),
    Size(700, 380),
  ];

  for (final MonitoringTab tab in MonitoringTab.values) {
    for (final Size size in sizes) {
      testWidgets('${tab.label} @ ${size.width}x${size.height}', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final InventoryController controller = InventoryController(
          repository: LocalInventoryRepository(delay: Duration.zero),
        );
        await controller.load();
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          InventoryScope(
            controller: controller,
            child: MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: MonitoringPage(initialTab: tab),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
