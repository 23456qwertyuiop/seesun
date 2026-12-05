import 'dart:async';
import 'package:flutter/material.dart';
import 'models/forecast_models.dart';
import 'services/meteo_service.dart';
import 'services/preferences_service.dart';
import 'services/sun_calculator.dart';
import 'widgets/detailed_tab.dart';
import 'widgets/home_tab.dart';
import 'widgets/lab_tab.dart';
import 'widgets/liquid_glass/liquid_glass_dock.dart';
import 'widgets/xsec_tab.dart';

void main() {
  runApp(const SeesunApp());
}

class SeesunApp extends StatefulWidget {
  const SeesunApp({super.key});

  @override
  State<SeesunApp> createState() => _SeesunAppState();
}

class _SeesunAppState extends State<SeesunApp> {
  ThemeMode _themeMode = ThemeMode.system;

  @override
  void initState() {
    super.initState();
    _loadTheme();
  }

  Future<void> _loadTheme() async {
    final saved = await PreferencesService.loadThemeMode();
    if (mounted) {
      setState(() => _themeMode = saved);
    }
  }

  void _cycleThemeMode() {
    final next = switch (_themeMode) {
      ThemeMode.system => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.light,
      ThemeMode.light => ThemeMode.system,
    };
    setState(() => _themeMode = next);
    PreferencesService.saveThemeMode(next);
  }

  ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF000000) : const Color(0xFFFFFFFF);
    final fg = isDark ? const Color(0xFFFFFFFF) : const Color(0xFF000000);
    final surfaceContainer = isDark ? const Color(0xFF121214) : const Color(0xFFF5F5F7);
    final surfaceHighest = isDark ? const Color(0xFF1E1E22) : const Color(0xFFE8E8ED);
    final outline = isDark ? const Color(0xFF2C2C32) : const Color(0xFFDCDCE2);
    final muted = isDark ? const Color(0xFFA1A1AA) : const Color(0xFF52525B);

    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: fg,
      onPrimary: bg,
      secondary: fg,
      onSecondary: bg,
      error: isDark ? const Color(0xFFFF6B6B) : const Color(0xFFD32F2F),
      onError: bg,
      surface: bg,
      onSurface: fg,
      surfaceContainerLowest: bg,
      surfaceContainerLow: surfaceContainer,
      surfaceContainer: surfaceContainer,
      surfaceContainerHigh: surfaceHighest,
      surfaceContainerHighest: surfaceHighest,
      onSurfaceVariant: muted,
      outline: outline,
      outlineVariant: outline,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: bg,
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        foregroundColor: fg,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: isDark ? const Color(0xFF0A0A0C) : const Color(0xFFFFFFFF),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: outline),
        ),
        margin: EdgeInsets.zero,
      ),
      dividerTheme: DividerThemeData(
        color: outline,
        thickness: 1,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'seesun',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      home: SeesunHomePage(
        themeMode: _themeMode,
        onCycleTheme: _cycleThemeMode,
      ),
    );
  }
}

class SeesunHomePage extends StatefulWidget {
  final ThemeMode themeMode;
  final VoidCallback onCycleTheme;

  const SeesunHomePage({
    super.key,
    required this.themeMode,
    required this.onCycleTheme,
  });

  @override
  State<SeesunHomePage> createState() => _SeesunHomePageState();
}

class _SeesunHomePageState extends State<SeesunHomePage> {
  int _currentTab = 0;

  bool _isLocating = true;
  String _geoStatusText = '正在自动定位...';

  String _currentCity = '上海';
  String _selectedEvent = 'set_1';
  String _selectedModel = 'EC';
  List<String> _favoriteCities = ['上海', '杭州', '大理'];
  bool _reminderEnabled = false;
  String? _lastNotifiedEventKey;

  late ForecastResult _forecast;
  late List<DailyTrendPoint> _weeklyTrend;
  int _activeFetchId = 0;

  Timer? _reminderTimer;

  final TextEditingController _cityController = TextEditingController();
  final FocusNode _cityFocusNode = FocusNode();

  final TextEditingController _lonController = TextEditingController(text: '121.4737');
  final TextEditingController _latController = TextEditingController(text: '31.2304');
  final TextEditingController _heightController = TextEditingController(text: '25');
  String _labEvent = 'sunset';
  late ManhattanhengeResult _labResult;

  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _forecast = computeForecast(_currentCity, _selectedEvent, _selectedModel);
    _weeklyTrend = computeFallbackWeeklyTrend(
      _currentCity,
      _selectedModel,
      _selectedEvent.startsWith('rise'),
    );
    _labResult = calculateManhattanhenge(
      lon: 121.4737,
      lat: 31.2304,
      heightMeters: 25,
      isSunrise: false,
    );
    _loadSavedPreferences();
    _refreshForecast();
    _autoDetectLocation(isManual: false);
    _reminderTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _checkReminderWindow(),
    );
  }

  Future<void> _loadSavedPreferences() async {
    final savedCity = await PreferencesService.loadLastCity();
    final savedModel = await PreferencesService.loadLastModel();
    final savedFavs = await PreferencesService.loadFavorites();
    final savedReminder = await PreferencesService.loadReminderEnabled();
    if (!mounted) return;
    setState(() {
      _currentCity = savedCity;
      _selectedModel = savedModel;
      _favoriteCities = savedFavs;
      _reminderEnabled = savedReminder;
    });
    _refreshForecast(overrideCity: savedCity);
  }

  @override
  void dispose() {
    _reminderTimer?.cancel();
    _cityController.dispose();
    _cityFocusNode.dispose();
    _lonController.dispose();
    _latController.dispose();
    _heightController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _checkReminderWindow() {
    if (!_reminderEnabled || !mounted || _forecast.quality < 0.8) return;
    final isTomorrow = _forecast.eventCode.endsWith('2');
    if (isTomorrow) return;

    final now = DateTime.now();
    final parts = _forecast.eventTime.split(':');
    final h = parts.isNotEmpty ? (int.tryParse(parts[0]) ?? 17) : 17;
    final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    final target = DateTime(now.year, now.month, now.day, h, m);
    final minutesLeft = target.difference(now).inMinutes;

    final key = '${_forecast.cityName}_${_forecast.eventCode}_${now.year}-${now.month}-${now.day}';
    if (minutesLeft <= 30 && minutesLeft >= 0 && _lastNotifiedEventKey != key) {
      _lastNotifiedEventKey = key;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '火烧云提醒：${_forecast.cityName} 距离${_forecast.eventNameCn}还有 $minutesLeft 分钟，预计 ${_forecast.qualityTag} (${_forecast.quality.toStringAsFixed(2)})！',
          ),
          duration: const Duration(seconds: 6),
        ),
      );
    }
  }

  void _refreshForecast({String? overrideCity}) {
    final queryCity = (overrideCity ?? _cityController.text.trim()).isNotEmpty
        ? (overrideCity ?? _cityController.text.trim())
        : _currentCity;

    final res = computeForecast(queryCity, _selectedEvent, _selectedModel);
    final isSunrise = _selectedEvent.startsWith('rise');
    PreferencesService.saveLastCity(res.cityName);
    PreferencesService.saveLastModel(_selectedModel);

    setState(() {
      _currentCity = res.cityName;
      _forecast = res;
      _weeklyTrend = computeFallbackWeeklyTrend(
        res.cityName,
        _selectedModel,
        isSunrise,
      );
      final info = cityDb[res.cityName];
      if (info != null) {
        _lonController.text = info.lon.toString();
        _latController.text = info.lat.toString();
      }
      _recalculateLab();
    });

    final fetchId = ++_activeFetchId;
    MeteoService.fetchLiveMeteoAndAod(
      baseRes: res,
      eventCode: _selectedEvent,
      modelCode: _selectedModel,
    ).then((liveRes) {
      if (!mounted || fetchId != _activeFetchId || liveRes == null) return;
      setState(() {
        _forecast = liveRes;
        final info = cityDb[liveRes.cityName];
        if (info != null) {
          _lonController.text = info.lon.toString();
          _latController.text = info.lat.toString();
        }
        _recalculateLab();
      });
      _checkReminderWindow();
    });

    MeteoService.fetchWeeklyTrend(
      cityName: res.cityName,
      modelCode: _selectedModel,
      isSunrise: isSunrise,
    ).then((trend) {
      if (!mounted || fetchId != _activeFetchId || trend == null) return;
      setState(() {
        _weeklyTrend = trend;
      });
    });
  }

  Future<void> _autoDetectLocation({required bool isManual}) async {
    setState(() {
      _isLocating = true;
      _geoStatusText = '正在定位...';
    });

    final detected = await MeteoService.autoDetectLocation(isManual: isManual);
    if (!mounted) return;

    if (detected != null) {
      _cityController.text = detected.cityName;
      _lonController.text = detected.lon.toStringAsFixed(4);
      _latController.text = detected.lat.toStringAsFixed(4);
      setState(() {
        _isLocating = false;
        _geoStatusText = detected.statusText;
        _currentCity = detected.cityName;
      });
      _refreshForecast(overrideCity: detected.cityName);
    } else {
      setState(() {
        _isLocating = false;
        _geoStatusText = '默认位置: $_currentCity';
      });
    }
  }

  void _toggleFavorite(String cityName) {
    setState(() {
      if (_favoriteCities.contains(cityName)) {
        _favoriteCities = _favoriteCities.where((c) => c != cityName).toList();
      } else {
        _favoriteCities = [..._favoriteCities, cityName];
      }
    });
    PreferencesService.saveFavorites(_favoriteCities);
  }

  void _toggleReminder(bool enabled) {
    setState(() => _reminderEnabled = enabled);
    PreferencesService.saveReminderEnabled(enabled);
    if (enabled) {
      _checkReminderWindow();
    }
  }

  void _recalculateLab() {
    final lon = double.tryParse(_lonController.text) ?? 121.4737;
    final lat = double.tryParse(_latController.text) ?? 31.2304;
    final h = double.tryParse(_heightController.text) ?? 25.0;
    _labResult = calculateManhattanhenge(
      lon: lon,
      lat: lat,
      heightMeters: h,
      isSunrise: _labEvent == 'sunrise',
    );
  }

  void _switchTab(int index) {
    setState(() {
      _currentTab = index;
    });
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    }
  }

  (IconData, String) _themeButtonMeta() {
    return switch (widget.themeMode) {
      ThemeMode.system => (Icons.brightness_auto_outlined, '跟随系统'),
      ThemeMode.dark => (Icons.dark_mode_outlined, '纯黑'),
      ThemeMode.light => (Icons.light_mode_outlined, '纯白'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final (themeIcon, themeLabel) = _themeButtonMeta();

    return Scaffold(
      extendBody: true,
      appBar: AppBar(
        centerTitle: false,
        title: GestureDetector(
          onTap: () => _switchTab(0),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: Image.asset(
                  'logo.JPG',
                  width: 28,
                  height: 28,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 9),
              const Text(
                'seesun',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
              ),
            ],
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: OutlinedButton.icon(
              onPressed: widget.onCycleTheme,
              icon: Icon(themeIcon, size: 16),
              label: Text(themeLabel, style: const TextStyle(fontSize: 12)),
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: cs.outlineVariant),
        ),
      ),
      body: SingleChildScrollView(
        controller: _scrollController,
        padding: EdgeInsets.fromLTRB(
          14,
          14,
          14,
          MediaQuery.of(context).padding.bottom + 98,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                return FadeTransition(
                  opacity: animation,
                  child: child,
                );
              },
              child: KeyedSubtree(
                key: ValueKey(_currentTab),
                child: switch (_currentTab) {
                  0 => HomeTab(
                      isLocating: _isLocating,
                      geoStatusText: _geoStatusText,
                      selectedEvent: _selectedEvent,
                      selectedModel: _selectedModel,
                      cityController: _cityController,
                      cityFocusNode: _cityFocusNode,
                      forecast: _forecast,
                      favoriteCities: _favoriteCities,
                      reminderEnabled: _reminderEnabled,
                      onLocate: () => _autoDetectLocation(isManual: true),
                      onEventChanged: (ev) {
                        _selectedEvent = ev;
                        _refreshForecast();
                      },
                      onModelChanged: (m) {
                        _selectedModel = m;
                        _refreshForecast();
                      },
                      onSearch: () => _refreshForecast(),
                      onClear: () {
                        _cityController.clear();
                        _cityFocusNode.requestFocus();
                      },
                      onQuickCityTap: (city) {
                        _cityController.text = city;
                        _refreshForecast(overrideCity: city);
                      },
                      onToggleFavorite: _toggleFavorite,
                      onToggleReminder: _toggleReminder,
                      onSwitchTab: _switchTab,
                    ),
                  1 => DetailedTab(
                      forecast: _forecast,
                      weeklyTrend: _weeklyTrend,
                      onBack: () => _switchTab(0),
                      onSelectEvent: (ev) {
                        _selectedEvent = ev;
                        _refreshForecast();
                      },
                    ),
                  2 => XSecTab(
                      forecast: _forecast,
                    ),
                  _ => LabTab(
                      lonController: _lonController,
                      latController: _latController,
                      heightController: _heightController,
                      labEvent: _labEvent,
                      result: _labResult,
                      onLocate: () => _autoDetectLocation(isManual: true),
                      onEventChanged: (ev) {
                        setState(() {
                          _labEvent = ev;
                          _recalculateLab();
                        });
                      },
                      onCalculate: () {
                        setState(() {
                          _recalculateLab();
                        });
                      },
                    ),
                },
              ),
            ),
          ),
        ),
      ),
      bottomNavigationBar: LiquidGlassDock(
        currentIndex: _currentTab,
        onChanged: _switchTab,
        items: const [
          LiquidGlassDockItem(
            icon: Icons.home_outlined,
            activeIcon: Icons.home_rounded,
            label: '主页',
          ),
          LiquidGlassDockItem(
            icon: Icons.analytics_outlined,
            activeIcon: Icons.analytics_rounded,
            label: '详细预报',
          ),
          LiquidGlassDockItem(
            icon: Icons.cloud_outlined,
            activeIcon: Icons.cloud_rounded,
            label: '大气截面',
          ),
          LiquidGlassDockItem(
            icon: Icons.wb_sunny_outlined,
            activeIcon: Icons.wb_sunny_rounded,
            label: '悬日测试',
          ),
        ],
      ),
    );
  }
}
