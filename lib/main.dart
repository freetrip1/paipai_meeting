import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'controllers/meeting_controller.dart';
import 'screens/home_screen.dart';
import 'services/llm_service.dart';

void main() {
  runApp(const PaipaiApp());
}

class PaipaiApp extends StatelessWidget {
  const PaipaiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<LlmService>(create: (_) => LlmService()),
        ChangeNotifierProxyProvider<LlmService, MeetingController>(
          create: (ctx) => MeetingController(ctx.read<LlmService>()),
          update: (_, llm, prev) => prev ?? MeetingController(llm),
        ),
      ],
      child: MaterialApp(
        title: '拍拍会议',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
          useMaterial3: true,
        ),
        home: const HomeScreen(),
      ),
    );
  }
}
