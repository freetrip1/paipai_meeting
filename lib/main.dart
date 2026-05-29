import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'controllers/meeting_controller.dart';
import 'screens/home_screen.dart';
import 'theme/app_theme.dart';
import 'services/llm_service.dart';
import 'services/settings_repository.dart';
import 'services/meeting_repository.dart';

void main() {
  runApp(const PaipaiApp());
}

class PaipaiApp extends StatelessWidget {
  const PaipaiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<SettingsRepository>(create: (_) => SettingsRepository()),
        Provider<MeetingRepository>(create: (_) => MeetingRepository()),
        Provider<LlmService>(
          create: (ctx) => LlmService(ctx.read<SettingsRepository>()),
        ),
        ChangeNotifierProvider<MeetingController>(
          create: (ctx) => MeetingController(
            ctx.read<LlmService>(),
            onSessionComplete: ctx.read<MeetingRepository>().saveSession,
          ),
        ),
      ],
      child: MaterialApp(
        title: '拍拍会议',
        debugShowCheckedModeBanner: false,
        theme: buildLightTheme(),
        darkTheme: buildDarkTheme(),
        themeMode: ThemeMode.system,
        home: const HomeScreen(),
      ),
    );
  }
}
