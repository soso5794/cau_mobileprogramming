import 'package:flutter/material.dart';

/// Open-Meteo WMO codes, kept together for the calendar and its detail card.
({IconData icon, String label}) weatherCondition(int code) => switch (code) {
  0 => (icon: Icons.wb_sunny_outlined, label: '맑음'),
  1 || 2 => (icon: Icons.wb_cloudy_outlined, label: '구름 조금'),
  3 => (icon: Icons.cloud_outlined, label: '흐림'),
  45 || 48 => (icon: Icons.foggy, label: '안개'),
  51 || 53 || 55 => (icon: Icons.grain, label: '이슬비'),
  56 || 57 || 66 || 67 => (icon: Icons.ac_unit, label: '결빙성 강수'),
  61 ||
  63 ||
  65 ||
  80 ||
  81 ||
  82 => (icon: Icons.water_drop_outlined, label: '비'),
  71 || 73 || 75 || 77 || 85 || 86 => (icon: Icons.ac_unit, label: '눈'),
  95 || 96 || 99 => (icon: Icons.thunderstorm_outlined, label: '뇌우'),
  _ => (icon: Icons.cloud_outlined, label: '기상 정보'),
};
