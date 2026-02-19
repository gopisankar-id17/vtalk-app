import 'package:flutter_test/flutter_test.dart';
import 'package:p2p_video_call/main.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const VideoCallApp());
  });
}
