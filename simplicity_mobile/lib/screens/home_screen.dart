import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const LinearGradient _backgroundGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF7A0B0B),
      Color(0xFF2A0B0B),
      Color(0xFF160707),
    ],
    stops: [0.0, 0.6, 1.0],
  );

  @override
  Widget build(BuildContext context) {
    final double topInset = MediaQuery.of(context).padding.top;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Container(
        decoration: const BoxDecoration(gradient: _backgroundGradient),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final double topPadding =
                topInset + (constraints.maxHeight * 0.04).clamp(12.0, 28.0);
            final double bottomPadding =
                (constraints.maxHeight * 0.03).clamp(12.0, 20.0);
            final double spacing =
                (constraints.maxHeight * 0.02).clamp(12.0, 18.0);
            final double minHeight =
                constraints.maxHeight - topPadding - bottomPadding;

            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(16, topPadding, 16, bottomPadding),
              physics: const BouncingScrollPhysics(),
              child: ConstrainedBox(
                constraints:
                    BoxConstraints(minHeight: minHeight > 0 ? minHeight : 0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildGreetingCard(),
                    SizedBox(height: spacing),
                    _buildProgramCard(),
                    SizedBox(height: spacing),
                    _buildWeeklyCard(),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildGreetingCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF2A1A1C),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.25),
            blurRadius: 14,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withOpacity(0.12),
                width: 2,
              ),
              image: const DecorationImage(
                image: AssetImage('assets/images/avatar.png'),
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text(
                'Hello Username!',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: Colors.white70,
                ),
              ),
              SizedBox(height: 6),
              Text(
                'Ready to workout?',
                style: TextStyle(
                  fontFamily: 'Barlow',
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildProgramCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFF1A1213),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.28),
            blurRadius: 16,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Current',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            '3 active programs',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 12),
          Divider(color: Colors.white.withOpacity(0.12), height: 1),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: const [
              _SquareButton(icon: Icons.chevron_left),
              _MonthPill(),
              _SquareButton(icon: Icons.chevron_right),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: const [
              Expanded(
                child: _StatRing(
                  color: Color(0xFF2D84FF),
                  value: 0.78,
                  valueText: '12',
                  label: 'Programs',
                ),
              ),
              Expanded(
                child: _StatRing(
                  color: Color(0xFFFF5B6B),
                  value: 0.64,
                  valueText: '20.000+',
                  label: 'Kcal burned',
                ),
              ),
              Expanded(
                child: _StatRing(
                  color: Color(0xFF22C55E),
                  value: 0.52,
                  valueText: '1.125 min',
                  label: 'Workout',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(color: Colors.white.withOpacity(0.12), height: 1),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(child: _ActionLink(label: 'Pause program')),
              Container(
                width: 1,
                height: 18,
                color: Colors.white.withOpacity(0.2),
              ),
              const Expanded(child: _ActionLink(label: 'Change program')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyCard() {
    const days = [
      _WeekDayData(label: 'MO', isActive: true),
      _WeekDayData(label: 'TU', isActive: true),
      _WeekDayData(label: 'WE', isActive: true),
      _WeekDayData(label: 'TH', isActive: true),
      _WeekDayData(label: 'FR', isActive: true, isSelected: true),
      _WeekDayData(label: 'SA'),
      _WeekDayData(label: 'SU'),
    ];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF151112),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.25),
            blurRadius: 14,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: days
                .map((day) => _WeekActivityRing(isActive: day.isActive))
                .toList(),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: days
                .map((day) => _DayLabel(
                      label: day.label,
                      isSelected: day.isSelected,
                    ))
                .toList(),
          ),
        ],
      ),
    );
  }
}

class _SquareButton extends StatelessWidget {
  final IconData icon;

  const _SquareButton({required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: const Color(0xFF2C2C2C),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: Colors.white70),
    );
  }
}

class _MonthPill extends StatelessWidget {
  const _MonthPill();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF2C2C2C),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Text(
            'For the month',
            style: TextStyle(
              fontFamily: 'Barlow',
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          SizedBox(width: 6),
          Icon(Icons.keyboard_arrow_down, color: Colors.white70),
        ],
      ),
    );
  }
}

class _StatRing extends StatelessWidget {
  final Color color;
  final double value;
  final String valueText;
  final String label;

  const _StatRing({
    required this.color,
    required this.value,
    required this.valueText,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Stack(
          alignment: Alignment.center,
          children: [
            SizedBox(
              width: 72,
              height: 72,
              child: CircularProgressIndicator(
                value: value,
                strokeWidth: 8,
                backgroundColor: color.withOpacity(0.2),
                valueColor: AlwaysStoppedAnimation<Color>(color),
                strokeCap: StrokeCap.round,
              ),
            ),
            const Icon(Icons.keyboard_arrow_down, color: Colors.white70),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          valueText,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontSize: 12,
            color: Colors.white70,
          ),
        ),
      ],
    );
  }
}

class _ActionLink extends StatelessWidget {
  final String label;

  const _ActionLink({required this.label});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.keyboard_arrow_down, size: 18, color: Colors.white70),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Barlow',
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _WeekDayData {
  final String label;
  final bool isActive;
  final bool isSelected;

  const _WeekDayData({
    required this.label,
    this.isActive = false,
    this.isSelected = false,
  });
}

class _WeekActivityRing extends StatelessWidget {
  final bool isActive;

  const _WeekActivityRing({required this.isActive});

  @override
  Widget build(BuildContext context) {
    if (!isActive) {
      return const _MiniRingLayer(
        size: 34,
        strokeWidth: 3,
        value: 1,
        color: Color(0xFF2A2A2A),
      );
    }

    return const Stack(
      alignment: Alignment.center,
      children: [
        _MiniRingLayer(
          size: 34,
          strokeWidth: 3,
          value: 0.9,
          color: Color(0xFF2D84FF),
        ),
        _MiniRingLayer(
          size: 24,
          strokeWidth: 3,
          value: 0.7,
          color: Color(0xFFFF5B6B),
        ),
        _MiniRingLayer(
          size: 14,
          strokeWidth: 3,
          value: 0.8,
          color: Color(0xFF22C55E),
        ),
      ],
    );
  }
}

class _MiniRingLayer extends StatelessWidget {
  final double size;
  final double strokeWidth;
  final double value;
  final Color color;

  const _MiniRingLayer({
    required this.size,
    required this.strokeWidth,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CircularProgressIndicator(
        value: value,
        strokeWidth: strokeWidth,
        backgroundColor: color.withOpacity(0.15),
        valueColor: AlwaysStoppedAnimation<Color>(color),
        strokeCap: StrokeCap.round,
      ),
    );
  }
}

class _DayLabel extends StatelessWidget {
  final String label;
  final bool isSelected;

  const _DayLabel({
    required this.label,
    required this.isSelected,
  });

  @override
  Widget build(BuildContext context) {
    if (!isSelected) {
      return Text(
        label,
        style: const TextStyle(
          fontFamily: 'Barlow',
          fontSize: 12,
          color: Colors.white38,
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF2C2C2C),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontFamily: 'Barlow',
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
    );
  }
}
