import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:barbershop_app/apps/auth/login_screen.dart';
import 'package:barbershop_app/core/services/app_locale_state.dart';
import 'package:barbershop_app/core/services/auth_state.dart';
import 'package:barbershop_app/core/services/customer_profile_state.dart';
import 'package:barbershop_app/core/theme/kemekem_theme.dart';

void main() {
  testWidgets('Login screen renders sign-in', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => CustomerProfileState()),
          ChangeNotifierProvider(create: (_) => AuthState()),
          ChangeNotifierProvider(create: (_) => AppLocaleState()),
        ],
        child: MaterialApp(
          theme: buildKemekemTheme(),
          home: const LoginScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Sign in'), findsOneWidget);
  });
}
