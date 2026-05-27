import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:paipai_meeting/controllers/meeting_controller.dart';
import 'package:paipai_meeting/services/llm_service.dart';
import 'package:paipai_meeting/screens/home_screen.dart';

void main() {
  testWidgets('Home screen renders', (tester) async {
    final llm = LlmService();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<LlmService>.value(value: llm),
          ChangeNotifierProvider<MeetingController>(
            create: (_) => MeetingController(llm),
          ),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    expect(find.text('拍拍会议'), findsOneWidget);
    expect(find.text('开始会议'), findsOneWidget);
  });
}
