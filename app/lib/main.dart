import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widget_previews.dart';

import 'theme/app_theme.dart';
import 'services/api_service.dart';
import 'services/auth_service.dart';
import 'services/finance_service.dart';
import 'screens/auth_screens.dart';

final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier<ThemeMode>(
  ThemeMode.light,
);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await PartnerFinanceService.init();
  await AuthService.initLanguage();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const PriyoDealPartnerApp());
}

class PriyoDealPartnerApp extends StatelessWidget {
  const PriyoDealPartnerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, currentMode, _) {
        return MaterialApp(
          scaffoldMessengerKey: ApiService.messengerKey,
          title: 'PriyoDeal Partner — Merchant ERP',
          debugShowCheckedModeBanner: false,
          theme: PartnerTheme.lightTheme,
          darkTheme: PartnerTheme.darkTheme,
          themeMode: currentMode,
          home: const AuthGate(),
        );
      },
    );
  }
}

@Preview(name: 'PriyoDeal Partner App (Main)', size: Size(390, 844))
Widget mainAppPreview() {
  return const PriyoDealPartnerApp();
}
