import 'package:flutter/material.dart';
import '../models/forecast_models.dart';
import '../services/sun_calculator.dart';
import 'xsec_painter.dart';

class XSecTab extends StatefulWidget {
  final ForecastResult forecast;

  const XSecTab({
    super.key,
    required this.forecast,
  });

  @override
  State<XSecTab> createState() => _XSecTabState();
}

class _XSecTabState extends State<XSecTab> {
  String _selectedLayer = 'high';

  void _handleCanvasTap(TapDownDetails details, double height) {
    const padT = 16.0;
    const padB = 26.0;
    final plotH = height - padT - padB;
    final relY = ((details.localPosition.dy - padT) / plotH).clamp(0.0, 1.0);
    final altKm = (1.0 - relY) * 12.0;

    setState(() {
      if (altKm >= 6.2) {
        _selectedLayer = 'high';
      } else if (altKm >= 2.6) {
        _selectedLayer = 'mid';
      } else {
        _selectedLayer = 'low';
      }
    });
  }

  ({String title, String altitude, String detail}) _layerInfo() {
    final f = widget.forecast;
    return switch (_selectedLayer) {
      'high' => (
          title: '高云反射区 (HCC ${f.hcc}%)',
          altitude: '高度约 6–11 km',
          detail: f.hcc >= 40
              ? '高云覆盖较充足，日落/日出后低角度红橙光容易照射云底，是火烧云的主要载体。'
              : '高云覆盖偏少，缺少大面积高空反光层。',
        ),
      'mid' => (
          title: '中云层 (MCC ${f.mcc}%)',
          altitude: '高度约 2.6–6 km',
          detail: f.mcc >= 25
              ? '中云可与高云形成层次叠加，但过厚时会略微缩短晚霞持续时间。'
              : '中云较稀疏，对高空光线路径干扰较小。',
        ),
      _ => (
          title: '低云与气溶胶层 (LCC ${f.lcc}% · AOD ${f.aod.toStringAsFixed(2)})',
          altitude: '高度约 0–2.6 km',
          detail: (f.lcc >= 40 || f.aod > 0.35)
              ? '低空遮挡或浑浊度偏高，地平线入射光线衰减明显，可能削弱霞光色彩。'
              : '低空较为通透，地平线附近光线容易直接穿透并照亮高空云层。',
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isLight = theme.brightness == Brightness.light;
    final info = _layerInfo();
    final occlusionSummary = generateXSecOcclusionSummary(widget.forecast);

    return Card.outlined(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${widget.forecast.cityName} · ${widget.forecast.eventNameCn}截面',
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  '方位角 ${widget.forecast.azimuth}°',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                    color: cs.onSurfaceVariant,
                  ),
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
                // Interactive cross-section canvas
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: cs.outlineVariant),
                  ),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (d) => _handleCanvasTap(d, 230),
                    child: SizedBox(
                      height: 230,
                      width: double.infinity,
                      child: CustomPaint(
                        painter: XSectionPainter(
                          res: widget.forecast,
                          isLight: isLight,
                          selectedLayer: _selectedLayer,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // Layer quick selector chips
                Row(
                  children: [
                    _layerChip('high', '高云 ${widget.forecast.hcc}%'),
                    const SizedBox(width: 6),
                    _layerChip('mid', '中云 ${widget.forecast.mcc}%'),
                    const SizedBox(width: 6),
                    _layerChip('low', '低云/AOD'),
                  ],
                ),
                const SizedBox(height: 10),

                // Selected layer detail box
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: cs.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            info.title,
                            style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            info.altitude,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontFamily: 'monospace',
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        info.detail,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // Optical path occlusion summary
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: cs.onSurface.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: cs.outlineVariant),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.insights_rounded, size: 15, color: cs.onSurface),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          occlusionSummary,
                          style: theme.textTheme.bodySmall?.copyWith(height: 1.35),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _layerChip(String key, String label) {
    return Expanded(
      child: ChoiceChip(
        label: Center(child: Text(label, style: const TextStyle(fontSize: 11.5))),
        selected: _selectedLayer == key,
        showCheckmark: false,
        visualDensity: VisualDensity.compact,
        onSelected: (_) => setState(() => _selectedLayer = key),
      ),
    );
  }
}
