import 'package:flutter_test/flutter_test.dart';
import 'package:eventseek/main.dart';

void main() {
  testWidgets('muestra instrucciones si falta la configuración', (tester) async {
    await tester.pumpWidget(const SupabaseSetupApp());

    expect(find.textContaining('Configura SUPABASE_URL'), findsOneWidget);
  });
}

