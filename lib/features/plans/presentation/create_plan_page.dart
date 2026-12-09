import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/services/group_service.dart';
import '../../../core/services/intent_taxonomy.dart';
import '../../../core/services/location_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';
import '../../groups/presentation/group_chat_page.dart';
import 'plan_widgets.dart';

/// "Start a plan" — what, where, when, how many. Should take ~20 seconds.
class CreatePlanPage extends StatefulWidget {
  final String? initialCategoryId;
  final String? initialPlaceName;

  const CreatePlanPage({
    super.key,
    this.initialCategoryId,
    this.initialPlaceName,
  });

  @override
  State<CreatePlanPage> createState() => _CreatePlanPageState();
}

enum _Day { today, tomorrow, other }

class _CreatePlanPageState extends State<CreatePlanPage> {
  final _titleCtrl = TextEditingController();
  final _placeCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _location = LocationService();

  late String _categoryId;
  _Day _day = _Day.today;
  DateTime _otherDate = DateTime.now().add(const Duration(days: 2));
  late TimeOfDay _time;
  double _size = 4;
  bool _saving = false;
  Position? _position;
  String? _city;

  @override
  void initState() {
    super.initState();
    _categoryId = widget.initialCategoryId ?? 'social';
    _placeCtrl.text = widget.initialPlaceName ?? '';
    final next = DateTime.now().add(const Duration(hours: 2));
    _time = TimeOfDay(hour: next.hour, minute: next.minute < 30 ? 30 : 0);
    if (next.minute >= 30) {
      _time = TimeOfDay(hour: (next.hour + 1) % 24, minute: 0);
    }
    if (_startsAt.isBefore(DateTime.now())) _day = _Day.tomorrow;
    _titleCtrl.addListener(() => setState(() {}));
    _placeCtrl.addListener(() => setState(() {}));
    _loadLocation();
  }

  Future<void> _loadLocation() async {
    try {
      final pos = await _location.getCurrentPosition();
      String? city;
      if (pos != null) {
        city = await _location.getCityFor(pos.latitude, pos.longitude);
      }
      if (mounted) {
        setState(() {
          _position = pos;
          _city = city;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _placeCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  DateTime get _startsAt {
    final now = DateTime.now();
    final base = switch (_day) {
      _Day.today => now,
      _Day.tomorrow => now.add(const Duration(days: 1)),
      _Day.other => _otherDate,
    };
    return DateTime(base.year, base.month, base.day, _time.hour, _time.minute);
  }

  String get _blocker {
    if (_titleCtrl.text.trim().length < 3) return 'Name your plan';
    if (_placeCtrl.text.trim().isEmpty) return 'Add where to meet';
    return 'Pick a time that is still ahead';
  }

  bool get _valid =>
      _titleCtrl.text.trim().length >= 3 &&
      _placeCtrl.text.trim().isNotEmpty &&
      _startsAt.isAfter(DateTime.now().subtract(const Duration(minutes: 5)));

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: _time);
    if (t != null) setState(() => _time = t);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _otherDate,
      firstDate: now,
      lastDate: now.add(const Duration(days: 14)),
    );
    if (d != null) {
      setState(() {
        _otherDate = d;
        _day = _Day.other;
      });
    }
  }

  Future<void> _create() async {
    if (!_valid || _saving) return;
    if (!_startsAt.isAfter(DateTime.now().subtract(const Duration(minutes: 5)))) {
      _snack('Pick a time that is still ahead.');
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() => _saving = true);
    try {
      final title = _titleCtrl.text.trim();
      final id = await GroupService().createPlan(
        title: title,
        note: _noteCtrl.text.trim(),
        categoryId: _categoryId,
        startsAt: _startsAt,
        maxMembers: _size.round(),
        placeName: _placeCtrl.text.trim(),
        city: _city,
        lat: _position?.latitude,
        lng: _position?.longitude,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => GroupChatPage(groupId: id, groupName: title),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _snack("Couldn't post the plan. Try again.");
    }
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final category = intentCategoryById(_categoryId) ?? kIntentCategories.first;
    final others = _size.round() - 1;

    return Scaffold(
      backgroundColor: VennColors.cream,
      appBar: AppBar(
        backgroundColor: VennColors.cream,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text('Start a plan', style: VennType.display(size: 20)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 140),
        children: [
          _label('What are you up for?'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in kIntentCategories)
                _Choice(
                  label: '${c.emoji}  ${c.label}',
                  active: c.id == _categoryId,
                  onTap: () => setState(() => _categoryId = c.id),
                ),
            ],
          ),
          const SizedBox(height: 22),
          _label('Name the plan'),
          TextField(
            controller: _titleCtrl,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 60,
            style: VennType.body(size: 17, weight: FontWeight.w600),
            decoration: const InputDecoration(
              hintText: 'e.g. Sunday football in the park',
              counterText: '',
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: category.intents.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final s = category.intents[i];
                return GestureDetector(
                  onTap: () {
                    _titleCtrl.text = s;
                    _titleCtrl.selection =
                        TextSelection.collapsed(offset: s.length);
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: VennColors.sunTint,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Text(s,
                        style: VennType.body(
                            size: 13, color: VennColors.textSecondary)),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 22),
          _label('Where do you meet?'),
          TextField(
            controller: _placeCtrl,
            textCapitalization: TextCapitalization.words,
            style: VennType.body(size: 16),
            decoration: InputDecoration(
              hintText: 'Café, park, gym, station exit…',
              prefixIcon: const Icon(Icons.place_rounded,
                  color: VennColors.orange),
              helperText: _city == null
                  ? 'Pick a public place for the first meet.'
                  : 'Near you in $_city. Pick a public place for the first meet.',
            ),
          ),
          const SizedBox(height: 22),
          _label('When?'),
          Row(
            children: [
              _Choice(
                label: 'Today',
                active: _day == _Day.today,
                onTap: () => setState(() => _day = _Day.today),
              ),
              const SizedBox(width: 8),
              _Choice(
                label: 'Tomorrow',
                active: _day == _Day.tomorrow,
                onTap: () => setState(() => _day = _Day.tomorrow),
              ),
              const SizedBox(width: 8),
              _Choice(
                label: _day == _Day.other
                    ? planDayLabel(_otherDate)
                    : 'Pick a day',
                icon: Icons.calendar_today_rounded,
                active: _day == _Day.other,
                onTap: _pickDate,
              ),
            ],
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: _pickTime,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: VennColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: VennColors.border),
              ),
              child: Row(
                children: [
                  const Icon(Icons.schedule_rounded, color: VennColors.orange),
                  const SizedBox(width: 12),
                  Text(_time.format(context),
                      style: VennType.display(size: 20)),
                  const Spacer(),
                  Text('Change',
                      style: VennType.body(
                          size: 14,
                          weight: FontWeight.w600,
                          color: VennColors.orange)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          _label('How many people?'),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            decoration: BoxDecoration(
              color: VennColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: VennColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'You + $others ${others == 1 ? 'other' : 'others'}',
                  style: VennType.display(size: 20),
                ),
                const SizedBox(height: 2),
                Text(
                  'Small groups are easier. Nobody gets left out.',
                  style:
                      VennType.body(size: 13, color: VennColors.textMuted),
                ),
                Slider(
                  value: _size,
                  min: 2,
                  max: 8,
                  divisions: 6,
                  label: '${_size.round()} people',
                  onChanged: (v) => setState(() => _size = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          _label('Anything else? (optional)'),
          TextField(
            controller: _noteCtrl,
            maxLines: 3,
            maxLength: 240,
            textCapitalization: TextCapitalization.sentences,
            style: VennType.body(size: 15),
            decoration: const InputDecoration(
              hintText: 'Level, what to bring, how to find you…',
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: SizedBox(
            height: 56,
            child: ElevatedButton(
              onPressed: _valid && !_saving ? _create : null,
              style: ElevatedButton.styleFrom(
                disabledBackgroundColor: VennColors.surfaceHigh,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18)),
              ),
              child: _saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.5, color: VennColors.onAccent),
                    )
                  : Text(
                      _valid
                          ? 'Post plan · ${planTimeLabel(_startsAt)}'
                          : _blocker,
                      style: VennType.body(
                        size: 16,
                        weight: FontWeight.w700,
                        color: _valid
                            ? VennColors.onAccent
                            : VennColors.textMuted,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text, style: VennType.display(size: 18)),
      );
}

class _Choice extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  final IconData? icon;

  const _Choice({
    required this.label,
    required this.active,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: active ? VennColors.ink : VennColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: active ? VennColors.ink : VennColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon,
                  size: 15,
                  color: active ? VennColors.cream : VennColors.ink),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: VennType.body(
                size: 14,
                weight: FontWeight.w600,
                color: active ? VennColors.cream : VennColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
