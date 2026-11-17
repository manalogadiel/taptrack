import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:taptrack/data/db/app_database.dart';
import 'package:taptrack/data/repositories/taptrack_repository.dart';
import 'package:taptrack/main.dart';
import 'package:taptrack/services/auth/pin_lock_service.dart';
import 'package:taptrack/services/nfc/nfc_scanner_service.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  testWidgets('TapTrackApp boots to role onboarding on fresh launch', (
    tester,
  ) async {
    final db = await AppDatabase.openInMemory();
    addTearDown(db.close);

    await tester.pumpWidget(
      TapTrackApp(
        repository: TapTrackRepository(db),
        pinLockService: PinLockService(store: InMemoryKeyValueStore()),
        nfcService: MockNfcService(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('TapTrack'), findsOneWidget);
    expect(find.text('Professor Mode'), findsOneWidget);
    expect(find.text('Student Mode'), findsOneWidget);
  });
}
