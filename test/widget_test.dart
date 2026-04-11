import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:neuraline/app.dart';

void main() {
  testWidgets('Neuraline app loads', (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: NeuralineApp()));

    expect(find.text('NEURALINE'), findsOneWidget);
  });
}
