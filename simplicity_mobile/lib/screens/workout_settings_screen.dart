import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/user_settings.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/services/user_settings_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';

class WorkoutSettingsScreen extends StatefulWidget {
  final UserSettings initialSettings;

  const WorkoutSettingsScreen({super.key, required this.initialSettings});

  @override
  State<WorkoutSettingsScreen> createState() => _WorkoutSettingsScreenState();
}

class _WorkoutSettingsScreenState extends State<WorkoutSettingsScreen> {
  late int _sessionsPerWeek;
  late int _durationMinutes;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _sessionsPerWeek = widget.initialSettings.workoutSessionsPerWeek;
    _durationMinutes = widget.initialSettings.preferredWorkoutDurationMinutes;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final updated = await UserSettingsService.instance.update(
        widget.initialSettings.copyWith(
          workoutSessionsPerWeek: _sessionsPerWeek,
          preferredWorkoutDurationMinutes: _durationMinutes,
        ),
      );
      if (!mounted) return;
      Navigator.pop(context, updated);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(ApiService.friendlyError(error))));
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.inputBackground,
      appBar: AppBar(
        backgroundColor: AppColors.inputBackground,
        foregroundColor: Colors.white,
        title: const Text('Workout setting'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _SettingCard(
            title: 'Sessions per week',
            child: Row(
              children: [
                IconButton(
                  onPressed: _sessionsPerWeek > 1
                      ? () => setState(() => _sessionsPerWeek--)
                      : null,
                  icon: const Icon(Icons.remove_circle_outline),
                  color: Colors.white,
                ),
                Expanded(
                  child: Text(
                    '$_sessionsPerWeek sessions',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _sessionsPerWeek < 14
                      ? () => setState(() => _sessionsPerWeek++)
                      : null,
                  icon: const Icon(Icons.add_circle_outline),
                  color: Colors.white,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _SettingCard(
            title: 'Preferred duration',
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [30, 45, 60, 75, 90].map((duration) {
                final selected = _durationMinutes == duration;
                return ChoiceChip(
                  label: Text('$duration min'),
                  selected: selected,
                  onSelected: (_) =>
                      setState(() => _durationMinutes = duration),
                  selectedColor: AppColors.primary,
                  backgroundColor: const Color(0xFF2B2E33),
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : Colors.white70,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                  side: BorderSide.none,
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 28),
          FilledButton(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Save workout settings'),
          ),
        ],
      ),
    );
  }
}

class _SettingCard extends StatelessWidget {
  final String title;
  final Widget child;

  const _SettingCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF202226),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}
