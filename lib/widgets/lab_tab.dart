import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/forecast_models.dart';
import '../services/sun_calculator.dart';

class LabTab extends StatefulWidget {
  final TextEditingController lonController;
  final TextEditingController latController;
  final TextEditingController heightController;
  final String labEvent;
  final ManhattanhengeResult result;
  final VoidCallback onLocate;
  final ValueChanged<String> onEventChanged;
  final VoidCallback onCalculate;

  const LabTab({
    super.key,
    required this.lonController,
    required this.latController,
    required this.heightController,
    required this.labEvent,
    required this.result,
    required this.onLocate,
    required this.onEventChanged,
    required this.onCalculate,
  });

  @override
  State<LabTab> createState() => _LabTabState();
}

class _LabTabState extends State<LabTab> {
  final TextEditingController _streetAzController = TextEditingController(text: '260.0');
  List<ManhattanhengeDateMatch> _matchedDates = [];
  bool _hasSearchedDates = false;

  @override
  void initState() {
    super.initState();
    _searchDates();
  }

  @override
  void dispose() {
    _streetAzController.dispose();
    super.dispose();
  }

  double _parseCurrentAzimuth() {
    final match = RegExp(r'([0-9]+(?:\.[0-9]+)?)').firstMatch(widget.result.azimuthDisplay);
    return double.tryParse(match?.group(1) ?? '') ?? 245.0;
  }

  void _searchDates() {
    final lat = double.tryParse(widget.latController.text) ?? 31.2304;
    final targetAz = double.tryParse(_streetAzController.text) ?? 260.0;
    final isSunrise = widget.labEvent == 'sunrise';
    setState(() {
      _hasSearchedDates = true;
      _matchedDates = findManhattanhengeDates(
        lat: lat,
        targetAzimuth: targetAz,
        isSunrise: isSunrise,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final currentAz = _parseCurrentAzimuth();
    final streetAz = double.tryParse(_streetAzController.text);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 悬日计算器主卡片
        Card.outlined(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '悬日计算器',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: widget.onLocate,
                      icon: const Icon(Icons.my_location_rounded, size: 16),
                      label: const Text('当前定位', style: TextStyle(fontSize: 12)),
                      style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: widget.lonController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                            style: const TextStyle(fontFamily: 'monospace'),
                            decoration: const InputDecoration(
                              labelText: '经度 (°E)',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: widget.latController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                            style: const TextStyle(fontFamily: 'monospace'),
                            decoration: const InputDecoration(
                              labelText: '纬度 (°N)',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: widget.heightController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            style: const TextStyle(fontFamily: 'monospace'),
                            decoration: const InputDecoration(
                              labelText: '离地高度 (m)',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: widget.labEvent,
                            decoration: const InputDecoration(
                              labelText: '事件',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                            items: const [
                              DropdownMenuItem(value: 'sunset', child: Text('日落')),
                              DropdownMenuItem(value: 'sunrise', child: Text('日出')),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                widget.onEventChanged(v);
                                if (v == 'sunrise' && (double.tryParse(_streetAzController.text) ?? 260) > 180) {
                                  _streetAzController.text = '100.0';
                                } else if (v == 'sunset' && (double.tryParse(_streetAzController.text) ?? 100) < 180) {
                                  _streetAzController.text = '260.0';
                                }
                                _searchDates();
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () {
                        widget.onCalculate();
                        _searchDates();
                      },
                      child: const Text('计算悬日'),
                    ),
                    const SizedBox(height: 12),

                    // 太阳方位角可视化罗盘
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: cs.outlineVariant),
                      ),
                      child: Column(
                        children: [
                          SizedBox(
                            width: 176,
                            height: 176,
                            child: CustomPaint(
                              painter: _SunCompassPainter(
                                sunAzimuthDeg: currentAz,
                                streetAzimuthDeg: streetAz,
                                fg: cs.onSurface,
                                muted: cs.onSurfaceVariant,
                                ring: cs.outlineVariant,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '实线为太阳方位 (${currentAz.toStringAsFixed(1)}°) · 虚线为目标街道朝向',
                            style: theme.textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: cs.outlineVariant),
                      ),
                      child: Column(
                        children: [
                          _ResultRow(label: '地平线方位角', value: widget.result.azimuthDisplay),
                          const Divider(height: 16),
                          _ResultRow(label: '视地平修正角', value: widget.result.dipDisplay),
                          const Divider(height: 16),
                          _ResultRow(label: '时刻', value: widget.result.timeDisplay),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 悬日日期反推卡片
        Card.outlined(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 13, 12, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '最佳悬日日期反推',
                      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    TextButton(
                      onPressed: () {
                        _streetAzController.text = currentAz.toStringAsFixed(1);
                        _searchDates();
                      },
                      style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                      child: const Text('同步当前方位角', style: TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _streetAzController,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            style: const TextStyle(fontFamily: 'monospace'),
                            onSubmitted: (_) => _searchDates(),
                            decoration: const InputDecoration(
                              labelText: '街道朝向方位角 (°)',
                              hintText: '如 260.0',
                              isDense: true,
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: _searchDates,
                          child: const Text('反推日期'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (_hasSearchedDates && _matchedDates.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '当前纬度下，太阳全年${widget.labEvent == "sunrise" ? "日出" : "日落"}方位角不会经过该方向（请检查是否在东/西偏南北 28° 范围内）。',
                          style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _matchedDates.map((m) {
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: cs.outlineVariant),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.dateStr,
                                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '方位 ${m.azimuthStr} · 误差 ${m.diffDeg}°',
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    fontFamily: 'monospace',
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SunCompassPainter extends CustomPainter {
  final double sunAzimuthDeg;
  final double? streetAzimuthDeg;
  final Color fg;
  final Color muted;
  final Color ring;

  _SunCompassPainter({
    required this.sunAzimuthDeg,
    required this.streetAzimuthDeg,
    required this.fg,
    required this.muted,
    required this.ring,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 18;

    // Outer circle & inner circle
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = ring
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    canvas.drawCircle(
      center,
      radius * 0.55,
      Paint()
        ..color = ring.withValues(alpha: 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );

    // Degree ticks every 30 deg
    for (int deg = 0; deg < 360; deg += 30) {
      final rad = (deg - 90) * math.pi / 180.0;
      final isCardinal = deg % 90 == 0;
      final innerR = isCardinal ? radius - 8 : radius - 5;
      canvas.drawLine(
        Offset(center.dx + math.cos(rad) * innerR, center.dy + math.sin(rad) * innerR),
        Offset(center.dx + math.cos(rad) * radius, center.dy + math.sin(rad) * radius),
        Paint()
          ..color = isCardinal ? fg : muted
          ..strokeWidth = isCardinal ? 1.5 : 1.0,
      );
    }

    // Cardinal labels N/E/S/W
    void drawCardinal(String label, double angleDeg) {
      final rad = (angleDeg - 90) * math.pi / 180.0;
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: label == 'N' ? FontWeight.w800 : FontWeight.w600,
            color: label == 'N' ? fg : muted,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final pos = Offset(
        center.dx + math.cos(rad) * (radius + 11) - tp.width / 2,
        center.dy + math.sin(rad) * (radius + 11) - tp.height / 2,
      );
      tp.paint(canvas, pos);
    }

    drawCardinal('N', 0);
    drawCardinal('E', 90);
    drawCardinal('S', 180);
    drawCardinal('W', 270);

    // Street azimuth dashed line
    if (streetAzimuthDeg != null) {
      final sRad = (streetAzimuthDeg! - 90) * math.pi / 180.0;
      final sEnd = Offset(
        center.dx + math.cos(sRad) * (radius - 4),
        center.dy + math.sin(sRad) * (radius - 4),
      );
      final oppEnd = Offset(
        center.dx - math.cos(sRad) * (radius - 4),
        center.dy - math.sin(sRad) * (radius - 4),
      );
      _drawDashed(canvas, oppEnd, sEnd, muted, 4, 4);
    }

    // Sun azimuth ray + glowing sun dot
    final sunRad = (sunAzimuthDeg - 90) * math.pi / 180.0;
    final sunEnd = Offset(
      center.dx + math.cos(sunRad) * (radius - 6),
      center.dy + math.sin(sunRad) * (radius - 6),
    );
    canvas.drawLine(
      center,
      sunEnd,
      Paint()
        ..color = fg
        ..strokeWidth = 2.0
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(sunEnd, 5.5, Paint()..color = fg);
    canvas.drawCircle(
      sunEnd,
      9.0,
      Paint()
        ..color = fg.withValues(alpha: 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // Center dot
    canvas.drawCircle(center, 3.0, Paint()..color = fg);
  }

  void _drawDashed(Canvas canvas, Offset a, Offset b, Color color, double dash, double gap) {
    final dx = b.dx - a.dx;
    final dy = b.dy - a.dy;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len == 0) return;
    final ux = dx / len;
    final uy = dy / len;
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.2;
    double d = 0;
    while (d < len) {
      final end = math.min(d + dash, len);
      canvas.drawLine(
        Offset(a.dx + ux * d, a.dy + uy * d),
        Offset(a.dx + ux * end, a.dy + uy * end),
        p,
      );
      d += dash + gap;
    }
  }

  @override
  bool shouldRepaint(covariant _SunCompassPainter oldDelegate) =>
      oldDelegate.sunAzimuthDeg != sunAzimuthDeg ||
      oldDelegate.streetAzimuthDeg != streetAzimuthDeg ||
      oldDelegate.fg != fg;
}

class _ResultRow extends StatelessWidget {
  final String label;
  final String value;

  const _ResultRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontFamily: 'monospace',
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
