Map<String, dynamic> weatherFixture({DateTime? at, int pastDays = 0}) {
  final base = at ?? DateTime.utc(2026, 11, 20, 3);
  final time =
      DateTime.utc(
        base.year,
        base.month,
        base.day,
        base.hour,
      ).millisecondsSinceEpoch ~/
      1000;
  final count = (pastDays + 7) * 24;
  final start = time - pastDays * 86400;
  const units = {
    'time': 'unixtime',
    'temperature_2m': '°C',
    'relative_humidity_2m': '%',
    'wind_speed_10m': 'm/s',
    'precipitation': 'mm',
    'precipitation_probability': '%',
  };
  return {
    'current_units': {...units},
    'hourly_units': {...units},
    'current': {
      'time': time + 900,
      'temperature_2m': 20,
      'relative_humidity_2m': 50,
      'wind_speed_10m': 2.0,
      'precipitation': 0,
      'weather_code': 1,
    },
    'hourly': <String, dynamic>{
      'time': List.generate(count, (i) => start + i * 3600),
      'temperature_2m': List.filled(count, 20),
      'relative_humidity_2m': List.filled(count, 50),
      'wind_speed_10m': List.filled(count, 2.0),
      'precipitation': List.generate(count, (i) => i == 1 ? 2.0 : 0.0),
      'precipitation_probability': List.generate(count, (i) => i == 1 ? 80 : 0),
      'weather_code': List.generate(count, (i) => i == 1 ? 61 : 1),
    },
  };
}
