import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/services/group_service.dart';
import '../../../core/services/intent_taxonomy.dart';
import '../../../core/services/location_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/venn_colors.dart';
import 'group_chat_page.dart';

/// Intent-first create flow:
///
///   1. Pick a category (chips)
///   2. Pick a starter intent template (or write your own)
///   3. Tweak name + description
///   4. Pick scope (city / nearby / anywhere) + optional event time
///   5. Privacy controls (group type, rating, approval, expiry)
///
/// All in one scrollable page. Backwards-compatible: still writes
/// `activityType` / `activityEmoji` so legacy listings keep working.
class CreateGroupPage extends StatefulWidget {
  final String? linkedPlaceId;
  final String? linkedStoryId;
  final String? suggestedActivity;
  final String? suggestedCategoryId;

  const CreateGroupPage({
    super.key,
    this.linkedPlaceId,
    this.linkedStoryId,
    this.suggestedActivity,
    this.suggestedCategoryId,
  });

  @override
  State<CreateGroupPage> createState() => _CreateGroupPageState();
}

class _CreateGroupPageState extends State<CreateGroupPage> {
  final _nameController = TextEditingController();
  final _intentController = TextEditingController();
  final _descController = TextEditingController();
  final _cityController = TextEditingController();
  final _groupService = GroupService();
  final _locationService = LocationService();

  IntentCategory? _category;
  GroupScope _scope = GroupScope.cityOnly;
  GroupType _groupType = GroupType.open;
  double _minRating = 0;
  bool _approvalRequired = false;
  int _expiryHours = 6;
  DateTime? _eventStartAt;
  Position? _myPosition;

  bool _loading = false;
  bool _resolvingCity = true;

  @override
  void initState() {
    super.initState();

    // Preselect a category if the caller hinted one (e.g. tapping a place
    // category from the map sends "Coffee" → use it as a hint to nudge
    // toward "social" / "food" / "study").
    if (widget.suggestedCategoryId != null) {
      _category = intentCategoryById(widget.suggestedCategoryId!);
    } else if (widget.suggestedActivity != null) {
      _category = _categoryFromLegacyActivity(widget.suggestedActivity!);
    }

    _resolveCity();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _intentController.dispose();
    _descController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  /// Best-effort: pull a city name from the user's GPS via reverse geocoding.
  /// Falls back to letting them type it manually.
  Future<void> _resolveCity() async {
    setState(() => _resolvingCity = true);
    try {
      final pos = await _locationService.getCurrentPosition();
      _myPosition = pos;
      if (pos != null && _cityController.text.trim().isEmpty) {
        final city = await _locationService.getCityFor(
          pos.latitude,
          pos.longitude,
        );
        if (city != null && mounted) {
          _cityController.text = city;
        }
      }
    } catch (_) {
      // ignore — user can type the city themselves
    } finally {
      if (mounted) setState(() => _resolvingCity = false);
    }
  }

  IntentCategory? _categoryFromLegacyActivity(String legacy) {
    final lower = legacy.toLowerCase();
    if (lower.contains('gym') || lower.contains('sport')) {
      return intentCategoryById('fitness');
    }
    if (lower.contains('coffee') || lower.contains('dinner') ||
        lower.contains('food')) {
      return intentCategoryById('food');
    }
    if (lower.contains('study')) return intentCategoryById('study');
    if (lower.contains('game') || lower.contains('gaming')) {
      return intentCategoryById('gaming');
    }
    if (lower.contains('travel')) return intentCategoryById('travel');
    if (lower.contains('outdoor')) return intentCategoryById('outdoor');
    return intentCategoryById('social');
  }

  Future<void> _create() async {
    if (_category == null) {
      _snack('Pick a category first');
      return;
    }
    if (_intentController.text.trim().isEmpty) {
      _snack('Pick or write an intent — what are you looking for?');
      return;
    }
    if (_nameController.text.trim().isEmpty) {
      _snack('Give your group a name');
      return;
    }

    setState(() => _loading = true);
    try {
      final cat = _category!;
      final cityRaw = _cityController.text.trim();

      final groupId = await _groupService.createGroup(
        name: _nameController.text.trim(),
        description: _descController.text.trim(),
        // Backwards compat — old code still reads these
        activityType: cat.label,
        activityEmoji: cat.emoji,
        groupType: _groupType,
        minRating: _minRating,
        approvalRequired: _approvalRequired,
        expiryHours: _expiryHours,
        linkedPlaceId: widget.linkedPlaceId,
        linkedStoryId: widget.linkedStoryId,
        // New intent fields
        categoryId: cat.id,
        intent: _intentController.text.trim(),
        scope: _scope,
        city: cityRaw.isEmpty ? null : cityRaw,
        eventStartAt: _eventStartAt,
        lat: _myPosition?.latitude,
        lng: _myPosition?.longitude,
      );

      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => GroupChatPage(
            groupId: groupId,
            groupName: _nameController.text.trim(),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _snack('Failed: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  Future<void> _pickEventTime() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _eventStartAt ?? now.add(const Duration(hours: 2)),
      firstDate: now.subtract(const Duration(hours: 1)),
      lastDate: now.add(const Duration(days: 60)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        _eventStartAt ?? now.add(const Duration(hours: 2)),
      ),
    );
    if (time == null || !mounted) return;
    setState(() {
      _eventStartAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 24, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.arrow_back_ios_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  Text(
                    'New intention',
                    style: GoogleFonts.cormorantGaramond(
                      fontSize: 28,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. CATEGORY
                    const _SectionLabel('1 · CATEGORY'),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: kIntentCategories.map((c) {
                        final selected = _category?.id == c.id;
                        return GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() {
                              _category = c;
                              // Reset intent if it doesn't fit anymore
                              if (!c.intents
                                  .contains(_intentController.text.trim())) {
                                _intentController.clear();
                              }
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? AppTheme.green.withOpacity(0.15)
                                  : VennColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selected
                                    ? AppTheme.green
                                    : VennColors.border,
                                width: selected ? 1.5 : 1,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(c.emoji,
                                    style: const TextStyle(fontSize: 16)),
                                const SizedBox(width: 6),
                                Text(
                                  c.label,
                                  style: TextStyle(
                                    color: selected
                                        ? AppTheme.green
                                        : Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 24),

                    // 2. INTENT
                    const _SectionLabel('2 · WHAT ARE YOU LOOKING FOR?'),
                    const SizedBox(height: 10),
                    if (_category != null) ...[
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: _category!.intents.map((tpl) {
                          final selected =
                              _intentController.text.trim() == tpl;
                          return GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() {
                                _intentController.text = tpl;
                                if (_nameController.text.trim().isEmpty) {
                                  _nameController.text = tpl;
                                }
                              });
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? AppTheme.green.withOpacity(0.12)
                                    : VennColors.surfaceUp,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: selected
                                      ? AppTheme.green.withOpacity(0.5)
                                      : VennColors.border,
                                ),
                              ),
                              child: Text(
                                tpl,
                                style: TextStyle(
                                  color: selected
                                      ? AppTheme.green
                                      : AppTheme.textMuted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),
                    ] else
                      _Hint('Pick a category to see suggested intents'),
                    const SizedBox(height: 4),
                    _TextBox(
                      controller: _intentController,
                      hint: 'Or write your own…',
                      maxLength: 80,
                    ),

                    const SizedBox(height: 24),

                    // 3. NAME + DESCRIPTION
                    const _SectionLabel('3 · NAME'),
                    const SizedBox(height: 8),
                    _TextBox(
                      controller: _nameController,
                      hint: 'Short, scannable',
                      maxLength: 40,
                    ),
                    const SizedBox(height: 16),
                    const _SectionLabel('DESCRIPTION (optional)'),
                    const SizedBox(height: 8),
                    _TextBox(
                      controller: _descController,
                      hint: 'A line or two of context…',
                      maxLength: 200,
                      maxLines: 3,
                    ),

                    const SizedBox(height: 24),

                    // 4. SCOPE + EVENT TIME
                    const _SectionLabel('4 · WHO SEES THIS'),
                    const SizedBox(height: 8),
                    Column(
                      children: GroupScope.values.map((s) {
                        final selected = _scope == s;
                        return GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _scope = s);
                          },
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: selected
                                  ? AppTheme.green.withOpacity(0.10)
                                  : VennColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selected
                                    ? AppTheme.green.withOpacity(0.5)
                                    : VennColors.border,
                                width: selected ? 1.5 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Text(s.emoji,
                                    style: const TextStyle(fontSize: 18)),
                                const SizedBox(width: 10),
                                Text(
                                  s.label,
                                  style: TextStyle(
                                    color: selected
                                        ? AppTheme.green
                                        : Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const Spacer(),
                                if (selected)
                                  const Icon(Icons.check,
                                      color: AppTheme.green, size: 18),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),

                    if (_scope != GroupScope.anywhere) ...[
                      const SizedBox(height: 8),
                      const _SectionLabel('CITY'),
                      const SizedBox(height: 8),
                      _TextBox(
                        controller: _cityController,
                        hint: _resolvingCity
                            ? 'Detecting…'
                            : 'e.g. Dortmund',
                        maxLength: 40,
                      ),
                    ],

                    const SizedBox(height: 16),
                    const _SectionLabel('EVENT TIME (optional)'),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: _pickEventTime,
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: VennColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: VennColors.border),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.schedule_rounded,
                                color: AppTheme.textMuted, size: 18),
                            const SizedBox(width: 10),
                            Text(
                              _eventStartAt == null
                                  ? 'No fixed time — ongoing'
                                  : _formatDateTime(_eventStartAt!),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                              ),
                            ),
                            const Spacer(),
                            if (_eventStartAt != null)
                              GestureDetector(
                                onTap: () =>
                                    setState(() => _eventStartAt = null),
                                child: const Icon(Icons.close,
                                    color: AppTheme.textMuted, size: 16),
                              )
                            else
                              const Icon(Icons.chevron_right,
                                  color: AppTheme.textMuted, size: 18),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // 5. PRIVACY
                    const _SectionLabel('5 · PRIVACY'),
                    const SizedBox(height: 8),
                    Row(
                      children: GroupType.values.map((t) {
                        final selected = _groupType == t;
                        return Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _groupType = t),
                            child: Container(
                              margin: const EdgeInsets.symmetric(
                                  horizontal: 3),
                              padding: const EdgeInsets.symmetric(
                                  vertical: 10),
                              decoration: BoxDecoration(
                                color: selected
                                    ? AppTheme.green.withOpacity(0.12)
                                    : VennColors.surface,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: selected
                                      ? AppTheme.green
                                      : VennColors.border,
                                ),
                              ),
                              child: Column(
                                children: [
                                  Text(t.emoji,
                                      style:
                                          const TextStyle(fontSize: 16)),
                                  const SizedBox(height: 4),
                                  Text(
                                    t.label,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: selected
                                          ? AppTheme.green
                                          : AppTheme.textMuted,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 14),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      activeColor: AppTheme.green,
                      title: const Text(
                        'Approval required to join',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                      ),
                      value: _approvalRequired,
                      onChanged: (v) =>
                          setState(() => _approvalRequired = v),
                    ),

                    const SizedBox(height: 8),
                    const _SectionLabel('EXPIRES IN'),
                    const SizedBox(height: 8),
                    Row(
                      children: [2, 6, 12, 24, 72].map((h) {
                        final selected = _expiryHours == h;
                        final label = h < 24
                            ? '${h}h'
                            : '${(h / 24).round()}d';
                        return Expanded(
                          child: GestureDetector(
                            onTap: () =>
                                setState(() => _expiryHours = h),
                            child: Container(
                              margin: const EdgeInsets.symmetric(
                                  horizontal: 3),
                              padding: const EdgeInsets.symmetric(
                                  vertical: 10),
                              decoration: BoxDecoration(
                                color: selected
                                    ? AppTheme.green.withOpacity(0.12)
                                    : VennColors.surface,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: selected
                                      ? AppTheme.green
                                      : VennColors.border,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  label,
                                  style: TextStyle(
                                    color: selected
                                        ? AppTheme.green
                                        : Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),

                    const SizedBox(height: 32),

                    GestureDetector(
                      onTap: _loading ? null : _create,
                      child: Container(
                        height: 54,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              VennColors.greenDeep,
                              VennColors.green,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.green.withOpacity(0.3),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Center(
                          child: _loading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text(
                                  'Post intention',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDateTime(DateTime dt) {
    final now = DateTime.now();
    final isToday = dt.year == now.year &&
        dt.month == now.month &&
        dt.day == now.day;
    final isTomorrow = dt.year == now.year &&
        dt.month == now.month &&
        dt.day == now.day + 1;
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    if (isToday) return 'Today, $hh:$mm';
    if (isTomorrow) return 'Tomorrow, $hh:$mm';
    return '${dt.day}/${dt.month} $hh:$mm';
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: AppTheme.textMuted,
        letterSpacing: 1,
      ),
    );
  }
}

class _TextBox extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final int? maxLength;
  final int maxLines;

  const _TextBox({
    required this.controller,
    required this.hint,
    this.maxLength,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: VennColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: VennColors.border),
      ),
      child: TextField(
        controller: controller,
        style: const TextStyle(color: Colors.white, fontSize: 14),
        maxLength: maxLength,
        maxLines: maxLines,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(
            color: AppTheme.textMuted,
            fontSize: 13,
          ),
          border: InputBorder.none,
          counterText: '',
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  final String text;
  // ignore: unused_element_parameter
  const _Hint(this.text);

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppTheme.textMuted,
        fontSize: 12,
        fontStyle: FontStyle.italic,
      ),
    );
  }
}
