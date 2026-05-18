import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/user_settings.dart';
import 'package:simplicity_mobile/services/api_service.dart';
import 'package:simplicity_mobile/services/user_settings_service.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';

class LanguageSettingsScreen extends StatefulWidget {
  final UserSettings initialSettings;

  const LanguageSettingsScreen({super.key, required this.initialSettings});

  @override
  State<LanguageSettingsScreen> createState() => _LanguageSettingsScreenState();
}

class _LanguageSettingsScreenState extends State<LanguageSettingsScreen> {
  late String _language;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _language = widget.initialSettings.language;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final updated = await UserSettingsService.instance.update(
        widget.initialSettings.copyWith(language: _language),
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
        title: const Text('Language option'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _LanguageTile(
            title: 'English',
            subtitle:
                'Use English throughout the app when localization is available.',
            selected: _language == 'en',
            onTap: () => setState(() => _language = 'en'),
          ),
          const SizedBox(height: 12),
          _LanguageTile(
            title: 'Tiếng Việt',
            subtitle: 'Lưu lựa chọn ngôn ngữ tiếng Việt cho tài khoản này.',
            selected: _language == 'vi',
            onTap: () => setState(() => _language = 'vi'),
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
                : const Text('Save language'),
          ),
        ],
      ),
    );
  }
}

class _LanguageTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _LanguageTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      tileColor: const Color(0xFF202226),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: selected ? AppColors.primary : Colors.white10),
      ),
      title: Text(
        title,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(subtitle, style: const TextStyle(color: Colors.white54)),
      trailing: selected
          ? const Icon(Icons.check_circle_rounded, color: AppColors.primary)
          : const Icon(Icons.circle_outlined, color: Colors.white38),
    );
  }
}
