import 'package:material_ui/material_ui.dart';

import 'screens/splash_screen.dart';
import 'services/geofence_service.dart';
import 'services/notification_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.initialize();
  await GeofenceService.instance.initialize();
  runApp(const RemindMeThereApp());
}

class RemindMeThereApp extends StatelessWidget {
  const RemindMeThereApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RemindMeThere',
      navigatorKey: NotificationService.navigatorKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      home: const SplashScreen(),
    );
  }
}
