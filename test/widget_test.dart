import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sakuchat/main.dart';
import 'package:sakuchat/presentation/router/app_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('ChatScreen renders and logs an Indonesian chat expense',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({
      'sakuchat_onboarding_done': true,
    });

    final router = buildAppRouter(initialLocation: '/chat');
    await tester.pumpWidget(
      ProviderScope(child: SakuChatApp(router: router)),
    );
    await tester.pumpAndSettle();

    expect(find.text('SakuChat'), findsOneWidget);

    final inputField = find.byType(TextField);
    expect(inputField, findsOneWidget);

    await tester.enterText(inputField, 'beli bensin ceban cash');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpAndSettle();

    expect(find.textContaining('Rp 10.000'), findsWidgets);
  });
}
