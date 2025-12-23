import 'package:flutter/material.dart';
import 'package:simplicity_mobile/models/ai_plan.dart';

class WorkoutCreateSection extends StatelessWidget {
  final bool creating;
  final VoidCallback onAuto;
  final VoidCallback onManual;

  const WorkoutCreateSection({
    super.key,
    required this.creating,
    required this.onAuto,
    required this.onManual,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 44,
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFDD0426),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        onPressed: creating
            ? null
            : () {
                showModalBottomSheet(
                  context: context,
                  backgroundColor: const Color(0xFF1B1D1F),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
                  ),
                  builder: (context) => _CreateSheet(
                    onAuto: onAuto,
                    onManual: onManual,
                  ),
                );
              },
        icon: creating
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.add, color: Colors.white),
        label: Text(
          creating ? 'Creating...' : 'Create workout',
          style: const TextStyle(
            fontFamily: 'Barlow',
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _CreateSheet extends StatelessWidget {
  final VoidCallback onAuto;
  final VoidCallback onManual;

  const _CreateSheet({required this.onAuto, required this.onManual});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Create workout',
              style: TextStyle(
                fontFamily: 'Barlow',
                fontWeight: FontWeight.w700,
                color: Colors.white,
                fontSize: 16,
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.bolt, color: Colors.white70),
            title: const Text(
              'Auto from AI plan',
              style: TextStyle(color: Colors.white, fontFamily: 'Barlow'),
            ),
            onTap: () {
              Navigator.pop(context);
              onAuto();
            },
          ),
          ListTile(
            leading: const Icon(Icons.playlist_add, color: Colors.white70),
            title: const Text(
              'Manual from library',
              style: TextStyle(color: Colors.white, fontFamily: 'Barlow'),
            ),
            onTap: () {
              Navigator.pop(context);
              onManual();
            },
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class WorkoutSearchBar extends StatelessWidget {
  final ValueChanged<String> onChanged;

  const WorkoutSearchBar({super.key, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1B1D1F),
        borderRadius: BorderRadius.circular(12),
      ),
      child: TextField(
        onChanged: onChanged,
        style: const TextStyle(color: Colors.white),
        decoration: const InputDecoration(
          hintText: 'Search workouts or tags',
          hintStyle: TextStyle(color: Colors.white54),
          prefixIcon: Icon(Icons.search, color: Colors.white54),
          border: InputBorder.none,
        ),
      ),
    );
  }
}

class WorkoutFilterChips extends StatelessWidget {
  final List<String> tags;
  final String selected;
  final ValueChanged<String> onSelected;

  const WorkoutFilterChips({
    super.key,
    required this.tags,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: tags.map((tag) {
          final isSelected = selected.toLowerCase() == tag.toLowerCase();
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              selected: isSelected,
              label: Text(
                tag,
                style: const TextStyle(fontFamily: 'Barlow'),
              ),
              onSelected: (_) => onSelected(tag),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class WorkoutScheduleList extends StatelessWidget {
  final AiPlan? plan;
  final List<String> createdWorkouts;

  const WorkoutScheduleList({
    super.key,
    required this.plan,
    this.createdWorkouts = const [],
  });

  @override
  Widget build(BuildContext context) {
    final hasPlan = plan != null;
    final days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: const [
            Text(
              'Your week',
              style: TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (hasPlan)
          ...plan!.weeklyPlan.asMap().entries.map((entry) {
            final i = entry.key;
            final session = entry.value;
            final day = days[i % days.length];
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1B1D1F),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xFF2B171B),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: Text(
                        day,
                        style: const TextStyle(
                          fontFamily: 'Barlow',
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          session.title,
                          style: const TextStyle(
                            fontFamily: 'Barlow',
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          session.focus,
                          style: const TextStyle(
                            fontFamily: 'Barlow',
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        session.duration,
                        style: const TextStyle(
                          fontFamily: 'Barlow',
                          color: Colors.white70,
                        ),
                      ),
                      Text(
                        session.intensity,
                        style: const TextStyle(
                          fontFamily: 'Barlow',
                          color: Colors.white54,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
        if (createdWorkouts.isNotEmpty) ...[
          const SizedBox(height: 8),
          const Text(
            'My created workouts',
            style: TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          ...createdWorkouts.map(
            (title) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1B1D1F),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.favorite, color: Color(0xFFDD0426)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontFamily: 'Barlow',
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (!hasPlan && createdWorkouts.isEmpty)
          const Text(
            'No sessions yet. Generate an AI plan or create a workout.',
            style: TextStyle(
              fontFamily: 'Barlow',
              color: Colors.white54,
            ),
          ),
      ],
    );
  }
}

class WorkoutRecommendedList extends StatelessWidget {
  final List<String> items;
  final ValueChanged<String> onTap;

  const WorkoutRecommendedList({
    super.key,
    required this.items,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Recommended for you',
          style: TextStyle(
            fontFamily: 'Barlow',
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 120,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemBuilder: (context, index) {
              final name = items[index];
              return _RecommendedChip(label: name, onTap: () => onTap(name));
            },
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemCount: items.length,
          ),
        ),
      ],
    );
  }
}

class WorkoutGridHeader extends StatelessWidget {
  final VoidCallback onViewAll;
  const WorkoutGridHeader({super.key, required this.onViewAll});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          'All workouts',
          style: TextStyle(
            fontFamily: 'Barlow',
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        TextButton(
          onPressed: onViewAll,
          child: const Text(
            'View all',
            style: TextStyle(
              fontFamily: 'Barlow',
              color: Color(0xFFDD0426),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class WorkoutSkeletonGrid extends StatelessWidget {
  const WorkoutSkeletonGrid({super.key});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        childAspectRatio: 0.72,
      ),
      itemCount: 4,
      itemBuilder: (_, __) => const _WorkoutSkeletonCard(),
    );
  }
}

class _WorkoutSkeletonCard extends StatelessWidget {
  const _WorkoutSkeletonCard();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        color: Colors.white10,
      ),
    );
  }
}

class _RecommendedChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _RecommendedChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 160,
        decoration: BoxDecoration(
          color: const Color(0xFF1B1D1F),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white12),
        ),
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontFamily: 'Barlow',
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [
                Text(
                  'AI picked',
                  style: TextStyle(
                    fontFamily: 'Barlow',
                    color: Colors.white54,
                  ),
                ),
                Icon(Icons.chevron_right, color: Colors.white54),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
