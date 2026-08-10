import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/constants/app_constants.dart';
import 'core/services/data_bus.dart';
import 'core/services/notification_service.dart';
import 'core/services/settings_controller.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/formatters.dart';
import 'features/search/search_screen.dart';
import 'features/shell/main_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.init();
  final settings = SettingsController();
  await settings.load();
  Fmt.currencySymbol = settings.currencySymbol;
  runApp(OurPlansApp(settings: settings));
}

class OurPlansApp extends StatelessWidget {
  final SettingsController settings;

  const OurPlansApp({super.key, required this.settings});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider(create: (_) => DataBus()),
      ],
      child: AnimatedBuilder(
        animation: settings,
        builder: (context, _) {
          return MaterialApp(
            title: AppConstants.appName,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: settings.themeMode,
            routes: {'/search': (_) => const SearchScreen()},
            home: const MainShell(),
          );
        },
      ),
    );
  }
}
