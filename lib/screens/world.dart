import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_earth_globe/flutter_earth_globe.dart';
import 'package:flutter_earth_globe/flutter_earth_globe_controller.dart';
import 'package:flutter_earth_globe/globe_coordinates.dart';
import 'package:flutter_earth_globe/point.dart';
import 'package:flutter_earth_globe/point_connection.dart';
import 'package:flutter_earth_globe/point_connection_style.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/store.dart';
import '../models/person.dart';
import '../theme.dart';
import '../widgets.dart';
import 'person_sheet.dart';

/// Home screen: the real Earth (NASA Blue Marble) with your people on it.
/// Glassy dotted lines run from your home to everyone far away.
class WorldScreen extends StatefulWidget {
  const WorldScreen({super.key});
  @override
  State<WorldScreen> createState() => _WorldScreenState();
}

class _WorldScreenState extends State<WorldScreen> {
  late final FlutterEarthGlobeController _globe;
  final _store = Store.instance;
  final Set<String> _hidden = {};
  final List<String> _pointIds = [];
  final List<String> _lineIds = [];
  GlobeCoordinates _home = const GlobeCoordinates(39.29, -76.61); // Baltimore until you set yours
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _globe = FlutterEarthGlobeController(
      surface: Image.asset('assets/earth.jpg').image,
      background: Image.asset('assets/stars.png').image,
      isBackgroundFollowingSphereRotation: true,
      isRotating: true,
      rotationSpeed: 0.04,
      zoom: 1,
      minZoom: -0.6,
      maxZoom: 3,
      showAtmosphere: true,
      atmosphereColor: const Color(0xFF5FB3FF),
      atmosphereOpacity: 0.35,
      atmosphereBlur: 36,
    );
    _loadHome();
    _store.addListener(_draw);
    _draw(rebuild: false);
  }

  Future<void> _loadHome() async {
    final prefs = await SharedPreferences.getInstance();
    final lat = prefs.getDouble('home_lat');
    final lng = prefs.getDouble('home_lng');
    if (lat != null && lng != null) {
      _home = GlobeCoordinates(lat, lng);
      _draw();
    }
  }

  @override
  void dispose() {
    _store.removeListener(_draw);
    _globe.dispose();
    super.dispose();
  }

  List<Person> get _visible =>
      _store.people.where((p) => p.onMap && !p.lost && !_hidden.contains(p.slice)).toList();

  double _km(GlobeCoordinates a, double lat, double lng) {
    const r = 6371.0;
    final dLat = (lat - a.latitude) * math.pi / 180;
    final dLng = (lng - a.longitude) * math.pi / 180;
    final h = math.pow(math.sin(dLat / 2), 2) +
        math.cos(a.latitude * math.pi / 180) * math.cos(lat * math.pi / 180) * math.pow(math.sin(dLng / 2), 2);
    return 2 * r * math.asin(math.sqrt(h.toDouble()));
  }

  void _draw({bool rebuild = true}) {
    for (final id in _pointIds) {
      _globe.removePoint(id);
    }
    for (final id in _lineIds) {
      _globe.removePointConnection(id);
    }
    _pointIds.clear();
    _lineIds.clear();

    // You.
    _globe.addPoint(Point(
      id: 'home',
      coordinates: _home,
      label: 'You',
      isLabelVisible: true,
      labelTextStyle: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
      style: const PointStyle(color: Colors.white, size: 6, altitude: 0.01),
    ));
    _pointIds.add('home');

    for (final p in _visible) {
      final at = GlobeCoordinates(p.lat!, p.lng!);
      final id = 'p_${p.id}';
      _globe.addPoint(Point(
        id: id,
        coordinates: at,
        label: p.firstName,
        isLabelVisible: p.ring <= 1 || p.pinned,
        labelTextStyle: const TextStyle(color: Color(0xDDFFFFFF), fontSize: 10, fontWeight: FontWeight.w500),
        style: PointStyle(color: p.color, size: 7.0 - p.ring * 1.2, altitude: 0.01),
        onTap: () => Future.delayed(Duration.zero, () {
          if (mounted) showPersonSheet(context, p);
        }),
      ));
      _pointIds.add(id);

      // Glassy dotted line from home, only for people far away.
      if (_km(_home, p.lat!, p.lng!) > 250) {
        final lid = 'l_${p.id}';
        _globe.addPointConnection(PointConnection(
          id: lid,
          start: _home,
          end: at,
          isMoving: true,
          curveScale: 1.25,
          style: PointConnectionStyle(
            type: PointConnectionType.dotted,
            color: Colors.white.withValues(alpha: p.ring <= 1 ? 0.55 : 0.32),
            dotSize: p.ring <= 1 ? 1.4 : 1.0,
            spacing: 6,
            lineWidth: 1,
            dashAnimateTime: 6000,
          ),
        ));
        _lineIds.add(lid);
      }
    }
    if (rebuild && mounted) setState(() {});
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    try {
      final n = await _store.locate();
      if (mounted) toast(context, n == 0 ? 'No new places found.' : 'Placed $n people on the Earth.');
    } catch (e) {
      if (mounted) toast(context, 'Could not place them: $e');
    }
    if (mounted) setState(() => _locating = false);
  }

  /// Trip list (ch. 20): everyone in one city, ready to ping when you land.
  void _trips() {
    final byCity = <String, List<Person>>{};
    for (final p in _store.people.where((p) => p.city.isNotEmpty && !p.lost)) {
      byCity.putIfAbsent(p.city, () => []).add(p);
    }
    final cities = byCity.entries.toList()..sort((a, b) => b.value.length.compareTo(a.value.length));
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Glow.bg2,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.92,
        builder: (c, scroll) => ListView(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
          children: [
            const Label('Going somewhere?', color: Glow.gold),
            const SizedBox(height: 4),
            const Text('Pick a city. Ping your people there before you land.', style: TextStyle(color: Glow.mist)),
            const SizedBox(height: 12),
            for (final e in cities)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: Text(e.key),
                trailing: Text('${e.value.length}', style: const TextStyle(color: Glow.gold)),
                onExpansionChanged: (open) {
                  final first = e.value.firstWhere((p) => p.onMap, orElse: () => e.value.first);
                  if (open && first.onMap) {
                    _globe.focusOnCoordinates(GlobeCoordinates(first.lat!, first.lng!),
                        animate: true, duration: const Duration(milliseconds: 900));
                  }
                },
                children: [
                  for (final p in e.value)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Avatar(p, size: 36),
                      title: Text(p.name),
                      subtitle: Text(p.relation, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Glow.mist)),
                      onTap: () {
                        Navigator.pop(c);
                        showPersonSheet(context, p);
                      },
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final radius = math.min(size.width, size.height) * 0.36;
    final visible = _visible;
    final missing = _store.people.where((p) => !p.onMap && p.city.isNotEmpty && !p.lost).length;
    final cityCount = visible.map((p) => p.city).toSet().length;
    final present = slices.where((s) => _store.people.any((p) => p.slice == s.id)).toList();

    return Stack(children: [
      Positioned.fill(
        child: FlutterEarthGlobe(controller: _globe, radius: radius),
      ),
      // Header
      Positioned(
        top: 4,
        left: 20,
        right: 12,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Your world', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text('${visible.length} people · $cityCount cities', style: const TextStyle(color: Glow.mist)),
            ]),
          ),
          _GlassButton(icon: Icons.flight_takeoff_rounded, tooltip: 'Trip list', onTap: _trips),
        ]),
      ),
      if (missing > 0)
        Positioned(
          top: 70,
          left: 20,
          right: 20,
          child: Center(
            child: _Glass(
              child: InkWell(
                onTap: _locating ? null : _locate,
                borderRadius: BorderRadius.circular(99),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    _locating
                        ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.place_outlined, size: 16, color: Glow.gold),
                    const SizedBox(width: 8),
                    Text(_locating ? 'Claude is placing them' : 'Place $missing more people on the Earth',
                        style: const TextStyle(fontSize: 13)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      // Slice chips
      Positioned(
        left: 0,
        right: 0,
        bottom: 12,
        height: 40,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          children: [
            for (final s in present)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: _Glass(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(99),
                    onTap: () {
                      setState(() => _hidden.contains(s.id) ? _hidden.remove(s.id) : _hidden.add(s.id));
                      _draw();
                    },
                    child: Opacity(
                      opacity: _hidden.contains(s.id) ? 0.35 : 1,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: s.color,
                              shape: BoxShape.circle,
                              boxShadow: [BoxShadow(color: s.color.withValues(alpha: 0.7), blurRadius: 8)],
                            ),
                          ),
                          const SizedBox(width: 7),
                          Text(s.label, style: const TextStyle(fontSize: 13)),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ]);
  }
}

class _Glass extends StatelessWidget {
  const _Glass({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0x9E10161E),
        shape: const StadiumBorder(side: BorderSide(color: Glow.line)),
        child: child,
      );
}

class _GlassButton extends StatelessWidget {
  const _GlassButton({required this.icon, required this.tooltip, required this.onTap});
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tooltip,
        child: _Glass(
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onTap,
            child: Padding(padding: const EdgeInsets.all(10), child: Icon(icon, size: 20, color: Glow.ink)),
          ),
        ),
      );
}
