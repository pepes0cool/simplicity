import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/ai_backend_plan.dart';
import 'package:simplicity_mobile/theme/app_colors.dart';
import 'package:simplicity_mobile/theme/app_radii.dart';
import 'package:simplicity_mobile/theme/app_spacing.dart';

class AiDayStrip extends StatefulWidget {
  final List<AiPlanDay> days;
  final int selectedIndex;
  final ValueChanged<int> onDaySelected;

  const AiDayStrip({
    super.key,
    required this.days,
    required this.selectedIndex,
    required this.onDaySelected,
  });

  @override
  State<AiDayStrip> createState() => _AiDayStripState();
}

class _AiDayStripState extends State<AiDayStrip> {
  late final ScrollController _scroll;

  static const _itemWidth = 50.0;
  static const _itemGap = AppSpacing.xs;

  static const _dayLabels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  void initState() {
    super.initState();
    _scroll = ScrollController();
    if (widget.selectedIndex > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
    }
  }

  @override
  void didUpdateWidget(AiDayStrip old) {
    super.didUpdateWidget(old);
    if (old.selectedIndex != widget.selectedIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToSelected() {
    if (!_scroll.hasClients) return;
    final stride = _itemWidth + _itemGap;
    final target = widget.selectedIndex * stride - 48.0;
    _scroll.animateTo(
      target.clamp(0.0, _scroll.position.maxScrollExtent),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
    );
  }

  Color _typeColor(String type) {
    switch (type) {
      case 'WORKOUT':
        return AppColors.primary;
      case 'RECOVERY':
        return const Color(0xFF1D88FE);
      default:
        return Colors.white38;
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 76,
      child: ListView.separated(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        separatorBuilder: (_, _) => const SizedBox(width: _itemGap),
        itemCount: widget.days.length,
        itemBuilder: (_, index) {
          final day = widget.days[index];
          final isSelected = index == widget.selectedIndex;
          final color = _typeColor(day.dayType);
          final label = _dayLabels[(day.date.weekday - 1).clamp(0, 6)];

          return GestureDetector(
            onTap: () => widget.onDaySelected(index),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: _itemWidth,
              decoration: BoxDecoration(
                color: isSelected
                    ? color.withValues(alpha: 0.18)
                    : Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(AppRadii.lg),
                border: Border.all(
                  color: isSelected ? color : Colors.transparent,
                  width: 1.5,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? color : Colors.white54,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s3),
                  Text(
                    '${day.date.day}',
                    style: TextStyle(
                      fontFamily: 'Barlow',
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: isSelected ? Colors.white : Colors.white70,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s3),
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
