import 'package:flutter_test/flutter_test.dart';
import 'package:travel_deal_ai_with_copillot/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const TravelDealAIApp());

    // Verify that our app starts and shows the home screen.
    expect(find.text('Search Flights'), findsOneWidget);
  });
}

