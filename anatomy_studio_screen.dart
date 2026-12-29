import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/exercise.dart';
import '../state/app_state.dart';
import '../widgets/youtube_embed_player.dart';
import 'package:url_launcher/url_launcher.dart';
import '../widgets/rest_timer_sheet.dart';

class _Hotspot {
  final String muscle;
  final double x;
  final double y;
  const _Hotspot(this.muscle, this.x, this.y);
}

class AnatomyStudioScreen extends StatefulWidget {
  final AppState state;
  const AnatomyStudioScreen({super.key, required this.state});

  @override
  State<AnatomyStudioScreen> createState() => _AnatomyStudioScreenState();
}

class _AnatomyStudioScreenState extends State<AnatomyStudioScreen>
    with SingleTickerProviderStateMixin {
  double _rotationY = 0.0;
  double _zoom = 1.0;
  bool _matchAll = false; // false = OR, true = AND
  String _searchQuery = '';
  final List<String> _selected = []; // up to 2 muscles

  late final AnimationController _flipCtrl;
  Animation<double>? _flipAnim;

  static const _frontMuscles = [
    'Traps', 'Shoulders', 'Chest', 'Biceps', 'Forearms',
    'Abs', 'Obliques', 'Quads', 'Adductors', 'Calves',
  ];

  static const _backMuscles = [
    'Traps', 'Back', 'Lats', 'Mid Back', 'Lower Back',
    'Triceps', 'Glutes', 'Hamstrings', 'Calves',
  ];

  static const _frontHotspots = [
    _Hotspot('Traps', 0.50, 0.16),
    _Hotspot('Shoulders', 0.25, 0.22),
    _Hotspot('Shoulders', 0.75, 0.22),
    _Hotspot('Chest', 0.50, 0.26),
    _Hotspot('Biceps', 0.19, 0.34),
    _Hotspot('Biceps', 0.81, 0.34),
    _Hotspot('Abs', 0.50, 0.37),
    _Hotspot('Obliques', 0.37, 0.40),
    _Hotspot('Obliques', 0.63, 0.40),
    _Hotspot('Forearms', 0.13, 0.44),
    _Hotspot('Forearms', 0.87, 0.44),
    _Hotspot('Quads', 0.39, 0.60),
    _Hotspot('Quads', 0.61, 0.60),
    _Hotspot('Adductors', 0.50, 0.58),
    _Hotspot('Calves', 0.38, 0.82),
    _Hotspot('Calves', 0.62, 0.82),
  ];

  static const _backHotspots = [
    _Hotspot('Traps', 0.50, 0.18),
    _Hotspot('Shoulders', 0.25, 0.23),
    _Hotspot('Shoulders', 0.75, 0.23),
    _Hotspot('Mid Back', 0.50, 0.28),
    _Hotspot('Lats', 0.34, 0.31),
    _Hotspot('Lats', 0.66, 0.31),
    _Hotspot('Triceps', 0.19, 0.34),
    _Hotspot('Triceps', 0.81, 0.34),
    _Hotspot('Lower Back', 0.50, 0.41),
    _Hotspot('Glutes', 0.40, 0.51),
    _Hotspot('Glutes', 0.60, 0.51),
    _Hotspot('Hamstrings', 0.40, 0.65),
    _Hotspot('Hamstrings', 0.60, 0.65),
    _Hotspot('Calves', 0.38, 0.82),
    _Hotspot('Calves', 0.62, 0.82),
  ];

  bool get _showingFront {
    final normalized = (_rotationY % (2 * math.pi) + 2 * math.pi) % (2 * math.pi);
    return normalized < math.pi / 2 || normalized > 3 * math.pi / 2;
  }

  int get _displayDegrees => (((_rotationY * 180 / math.pi) % 360) + 360).round() % 360;

  @override
  void initState() {
    super.initState();
    _flipCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..addListener(() {
        if (_flipAnim != null) {
          setState(() => _rotationY = _flipAnim!.value);
        }
      });
  }

  @override
  void dispose() {
    _flipCtrl.dispose();
    super.dispose();
  }

  void _animateToAngle(double target) {
    _flipAnim = Tween<double>(begin: _rotationY, end: target).animate(
      CurvedAnimation(parent: _flipCtrl, curve: Curves.easeOutCubic),
    );
    _flipCtrl.forward(from: 0);
  }

  void _flipFrontBack() => _animateToAngle(_showingFront ? math.pi : 0.0);

  void _toggleMuscle(String m) {
    setState(() {
      if (_selected.contains(m)) {
        _selected.remove(m);
      } else if (_selected.length < 2) {
        _selected.add(m);
      } else {
        // Max 2 muscles: replace oldest
        _selected.removeAt(0);
        _selected.add(m);
      }
    });
  }

  void _zoomBy(double delta) {
    setState(() {
      _zoom = (_zoom + delta).clamp(1.0, 2.4);
    });
  }

  void _openVideoModal(Exercise ex) {
    final setsCtrl = TextEditingController(text: '3');
    final repsCtrl = TextEditingController(text: '10');
    final weightCtrl = TextEditingController(text: '10');
    int rpe = 8;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0D1320),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final sets = int.tryParse(setsCtrl.text) ?? 3;
          final reps = int.tryParse(repsCtrl.text) ?? 10;
          final weight = double.tryParse(weightCtrl.text) ?? 0;
          final oneRm = WorkoutLog.calculateEpley1RM(weight, reps);
          final volume = WorkoutLog.calculateVolume(sets, reps, weight);

          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(18, 16, 18, MediaQuery.of(ctx).viewInsets.bottom + 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: Colors.white24,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Text(ex.name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Colors.white)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    ...ex.primaryList.map((m) => Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: const Color(0xFF00E676).withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFF00E676), width: 0.8),
                          ),
                          child: Text(m, style: const TextStyle(fontSize: 10, color: Color(0xFF00E676), fontWeight: FontWeight.w700)),
                        )),
                    ...ex.secondaryMuscles.map((m) => Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white10,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(m, style: const TextStyle(fontSize: 10, color: Colors.white70)),
                        )),
                  ],
                ),
                const SizedBox(height: 12),
                if (ex.youtubeId != null && ex.youtubeId!.isNotEmpty) ...[
                  YoutubeEmbedPlayer(videoId: ex.youtubeId!, title: ex.name),
                  const SizedBox(height: 6),
                ] else ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF05080F),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFF38BDF8).withValues(alpha: 0.4)),
                    ),
                    child: Column(
                      children: [
                        const Icon(Icons.play_circle_fill_rounded, color: Color(0xFF38BDF8), size: 36),
                        const SizedBox(height: 6),
                        Text(
                          'Instant YouTube form demo (Zero API needed)',
                          style: const TextStyle(color: Colors.white70, fontSize: 11),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF38BDF8),
                            foregroundColor: Colors.black,
                          ),
                          onPressed: () {
                            final q = Uri.encodeComponent('how to do ${ex.name} proper form');
                            launchUrl(
                              Uri.parse('https://www.youtube.com/results?search_query=$q'),
                              mode: LaunchMode.externalApplication,
                            );
                          },
                          icon: const Icon(Icons.open_in_new_rounded, size: 16),
                          label: const Text('Watch Form Demo on YouTube', style: TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                ...ex.steps.map((s) => Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: Text('• $s', style: const TextStyle(fontSize: 12, color: Colors.white70, height: 1.35)),
                    )),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: setsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Sets'),
                        onChanged: (_) => setSheet(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: repsCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Reps'),
                        onChanged: (_) => setSheet(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: weightCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Weight kg'),
                        onChanged: (_) => setSheet(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'RPE: $rpe/10  •  Epley 1RM: ${oneRm.toStringAsFixed(1)} kg  •  Volume: ${volume.toStringAsFixed(0)} kg',
                  style: const TextStyle(color: Color(0xFF00E676), fontWeight: FontWeight.w700, fontSize: 12),
                ),
                Slider(
                  value: rpe.toDouble(),
                  min: 1,
                  max: 10,
                  divisions: 9,
                  onChanged: (v) => setSheet(() => rpe = v.round()),
                ),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF00E676),
                      foregroundColor: Colors.black,
                    ),
                    onPressed: () async {
                      final isPr = await widget.state.logWorkout(
                        exercise: ex,
                        sets: sets,
                        reps: reps,
                        weightKg: weight,
                        rpe: rpe,
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (!mounted) return;
                      if (isPr) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            backgroundColor: const Color(0xFF00E676),
                            content: Text(
                              'NEW PR! ${ex.name} — ${oneRm.toStringAsFixed(1)} kg',
                              style: const TextStyle(color: Colors.black, fontWeight: FontWeight.w700),
                            ),
                          ),
                        );
                      }
                      showModalBottomSheet(
                        context: context,
                        backgroundColor: Colors.transparent,
                        builder: (_) => RestTimerSheet(
                          initialSeconds: rpe >= 9 ? 150 : 90,
                          reason: rpe >= 9
                              ? 'RPE $rpe • Extended 2m 30s rest'
                              : 'Standard 90 s rest',
                        ),
                      );
                    },
                    child: const Text('Log Set & Start Rest Timer', style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _build3DBodyCard() {
    final isFront = _showingFront;
    final hotspots = isFront ? _frontHotspots : _backHotspots;
    final imgPath = isFront ? 'assets/images/anatomy_front.jpg' : 'assets/images/anatomy_back.jpg';

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF05080F),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white12),
      ),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${isFront ? 'FRONT' : 'BACK'} • $_displayDegrees° • ${_zoom.toStringAsFixed(1)}×',
                  style: const TextStyle(fontSize: 11, color: Colors.white70, fontWeight: FontWeight.w600),
                ),
                const Text(
                  'Drag to turn • Pinch to zoom',
                  style: TextStyle(fontSize: 10, color: Color(0xFF38BDF8)),
                ),
              ],
            ),
          ),
          GestureDetector(
            onHorizontalDragUpdate: (d) => setState(() => _rotationY -= d.delta.dx * 0.015),
            onDoubleTap: _flipFrontBack,
            child: SizedBox(
              height: 380,
              child: InteractiveViewer(
                minScale: 1.0,
                maxScale: 2.4,
                child: Center(
                  child: Transform.scale(
                    scale: _zoom,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0012)
                        ..rotateY(isFront ? _rotationY : (_rotationY - math.pi)),
                      child: AspectRatio(
                        aspectRatio: 0.56,
                        child: LayoutBuilder(
                          builder: (ctx, box) {
                            return Stack(
                              fit: StackFit.expand,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(16),
                                  child: Image.asset(imgPath, fit: BoxFit.contain),
                                ),
                                ...hotspots.map((h) {
                                  final active = _selected.contains(h.muscle);
                                  final size = active ? 28.0 : 20.0;
                                  return Positioned(
                                    left: h.x * box.maxWidth - size / 2,
                                    top: h.y * box.maxHeight - size / 2,
                                    child: GestureDetector(
                                      onTap: () => _toggleMuscle(h.muscle),
                                      child: Tooltip(
                                        message: h.muscle,
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 220),
                                          width: size,
                                          height: size,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color: active
                                                ? const Color(0xFF00E676).withValues(alpha: 0.45)
                                                : const Color(0xFF38BDF8).withValues(alpha: 0.16),
                                            border: Border.all(
                                              color: active ? const Color(0xFF00E676) : Colors.white70,
                                              width: active ? 2.2 : 1.0,
                                            ),
                                          ),
                                          child: active
                                              ? const Icon(Icons.check_rounded, size: 14, color: Colors.black)
                                              : null,
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            alignment: WrapAlignment.center,
            children: [
              OutlinedButton(onPressed: _flipFrontBack, child: const Text('Front / Back')),
              OutlinedButton(onPressed: () => _zoomBy(0.25), child: const Text('Zoom in')),
              OutlinedButton(onPressed: () => _zoomBy(-0.25), child: const Text('Zoom out')),
              OutlinedButton(
                onPressed: () => setState(() {
                  _selected.clear();
                  _searchQuery = '';
                  _zoom = 1.0;
                }),
                child: const Text('Clear'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Anatomy reference credit: BodyParts3D (CC BY-SA 2.1 Japan)',
            style: TextStyle(fontSize: 9.5, color: Colors.white38),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final muscles = _showingFront ? _frontMuscles : _backMuscles;
    final selSet = _selected.toSet();
    final q = _searchQuery.trim().toLowerCase();

    final matching = widget.state.allExercises.where((ex) {
      if (q.isNotEmpty &&
          !ex.name.toLowerCase().contains(q) &&
          !ex.allMuscles.any((m) => m.toLowerCase().contains(q))) {
        return false;
      }
      if (selSet.isEmpty) return true;
      if (selSet.length == 1) {
        return ex.isPrimaryFor(selSet.first);
      }
      return _matchAll ? ex.matchesAll(selSet) : ex.matchesAny(selSet);
    }).toList();

    matching.sort((a, b) => b.relevanceScore(selSet).compareTo(a.relevanceScore(selSet)));

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset('assets/images/app_logo.png', width: 34, height: 34),
                ),
                const SizedBox(width: 9),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('IronPulse 3D Studio',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.white)),
                    Text('Select up to 2 muscles',
                        style: TextStyle(fontSize: 10, color: Colors.white54)),
                  ],
                ),
              ],
            ),
            if (_selected.length == 2)
              TextButton(
                onPressed: () => setState(() => _matchAll = !_matchAll),
                child: Text(
                  _matchAll ? 'Match: AND' : 'Match: OR',
                  style: const TextStyle(color: Color(0xFF38BDF8), fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        _build3DBodyCard(),
        const SizedBox(height: 10),
        TextField(
          decoration: InputDecoration(
            hintText: 'Search all exercises',
            prefixIcon: const Icon(Icons.search),
            filled: true,
            fillColor: const Color(0xFF0D1320),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
          onChanged: (v) => setState(() => _searchQuery = v),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: const Text('All', style: TextStyle(fontSize: 11)),
                  selected: _selected.isEmpty,
                  onSelected: (_) => setState(() => _selected.clear()),
                ),
              ),
              ...muscles.map((m) {
                final isSel = _selected.contains(m);
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FilterChip(
                    label: Text(m, style: const TextStyle(fontSize: 11)),
                    selected: isSel,
                    selectedColor: const Color(0xFF00E676).withValues(alpha: 0.25),
                    checkmarkColor: const Color(0xFF00E676),
                    onSelected: (_) => _toggleMuscle(m),
                  ),
                );
              }),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${matching.length} exercises${_selected.isEmpty ? ' (All)' : ' • ${_selected.join(_matchAll ? ' AND ' : ' OR ')}'}',
          style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        ...matching.map((ex) {
          return Card(
            color: const Color(0xFF0D1320),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: Colors.white10),
            ),
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              leading: Icon(
                Icons.play_circle_fill_rounded,
                color: ex.youtubeId != null ? const Color(0xFF00E676) : const Color(0xFF38BDF8),
                size: 32,
              ),
              title: Text(ex.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
              subtitle: Text(
                '${ex.primaryList.join(' • ')}${ex.secondaryMuscles.isNotEmpty ? ' + ${ex.secondaryMuscles.take(2).join(', ')}' : ''} | ${ex.equip}',
                style: const TextStyle(color: Colors.white60, fontSize: 11),
              ),
              trailing: FilledButton.tonal(
                onPressed: () => _openVideoModal(ex),
                child: Text(ex.youtubeId != null ? 'Embed' : 'Watch'),
              ),
            ),
          );
        }),
      ],
    );
  }
}
