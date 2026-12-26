class Telemetry {
  static const int freshWindowMs = 20000;
  static const int maxFutureSkewMs = 5000;
  final double? ph, tds, temp, hum;
  final double spPh, spTds;
  final bool phOk, tdsOk, dhtOk, pump5;
  final String state;
  final int mixSeconds, lastDoseMs;
  final Map<String, dynamic> raw;
  const Telemetry({
    this.ph = 6.02,
    this.tds = 985,
    this.temp = 26.4,
    this.hum = 68.5,
    this.spPh = 6,
    this.spTds = 1000,
    this.phOk = true,
    this.tdsOk = true,
    this.dhtOk = true,
    this.pump5 = true,
    this.state = 'OPTIMAL',
    this.mixSeconds = 0,
    this.lastDoseMs = 1200,
    this.raw = const {},
  });
  factory Telemetry.fromJson(Map<String, dynamic> j) => Telemetry(
    ph: j['ph_ok'] == true ? (j['ph'] as num?)?.toDouble() : null,
    tds: j['tds_ok'] == true ? (j['tds'] as num?)?.toDouble() : null,
    temp: j['dht_ok'] == true ? (j['temp'] as num?)?.toDouble() : null,
    hum: j['dht_ok'] == true ? (j['hum'] as num?)?.toDouble() : null,
    spPh: (j['sp_ph'] as num?)?.toDouble() ?? 6,
    spTds: (j['sp_tds'] as num?)?.toDouble() ?? 1000,
    phOk: j['ph_ok'] == true,
    tdsOk: j['tds_ok'] == true,
    dhtOk: j['dht_ok'] == true,
    pump5: j['pump5'] == true,
    state: j['state'] as String? ?? 'Belum ada data',
    mixSeconds: (j['mix_rem_s'] as num?)?.toInt() ?? 0,
    lastDoseMs: (j['last_dose_ms'] as num?)?.toInt() ?? 0,
    raw: Map.unmodifiable(j),
  );
  bool isFresh(int nowMs) {
    final ts = raw['ts'];
    if (ts is! num) return false;
    final age = nowMs - ts;
    return age >= -maxFutureSkewMs && age < freshWindowMs;
  }

  int? ageSeconds(int nowMs) {
    final ts = raw['ts'];
    if (ts is! num) return null;
    final diffMs = nowMs - ts.toInt();
    return diffMs <= 0 ? 0 : diffMs ~/ 1000;
  }
}

// A cleared mailbox only acknowledges receipt; execution is confirmed by telemetry.
class CommandAcknowledgement {
  final Object bootId;
  final int sequence;
  final String command;
  const CommandAcknowledgement(this.bootId, this.sequence, this.command);
  String? result(Telemetry telemetry) {
    final j = telemetry.raw;
    if (j['boot_id'] != bootId) {
      throw StateError(
        'ESP32 restart. Periksa keadaan alat sebelum mengirim ulang.',
      );
    }
    if ((j['cmd_seq'] as num? ?? 0) <= sequence || j['last_cmd'] != command) {
      return null;
    }
    final status = j['cmd_status'] as String? ?? '';
    if (status.isEmpty) return null;
    if (RegExp(r'^(Ditolak|Gagal|Dibatalkan)').hasMatch(status)) {
      throw StateError(status);
    }
    return status;
  }
}
