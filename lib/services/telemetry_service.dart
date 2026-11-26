import '../models/telemetry.dart';

abstract class TelemetryService {
  Telemetry get current;
  Future<void> send(String command);
}

class MockTelemetryService implements TelemetryService {
  @override
  Telemetry current = const Telemetry();
  final List<String> commands = [];
  @override
  Future<void> send(String command) async {
    commands.add(command);
    await Future<void>.delayed(const Duration(milliseconds: 250));
  }
}
