import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/ring_service.dart';

class FitnessGoalsPage extends StatefulWidget {
  const FitnessGoalsPage({super.key});

  @override
  State<FitnessGoalsPage> createState() => _FitnessGoalsPageState();
}

class _FitnessGoalsPageState extends State<FitnessGoalsPage> {
  bool _activeMode = false;
  bool _safetyAlertsEnabled = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: colorScheme.onBackground, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          "Performance Tracker",
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader("REAL-TIME METRICS"),
            const SizedBox(height: 16),
            
            // Stats Grid
            Row(
              children: [
                Expanded(
                  child: ValueListenableBuilder<double>(
                    valueListenable: RingService.instance.distance,
                    builder: (context, distance, _) => _buildProfessionalStatBox(
                      context, 
                      title: "Distance", 
                      value: distance.toStringAsFixed(1), 
                      unit: "km",
                      icon: Icons.directions_run_rounded,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ValueListenableBuilder<double>(
                    valueListenable: RingService.instance.calories,
                    builder: (context, calories, _) => _buildProfessionalStatBox(
                      context, 
                      title: "Calories", 
                      value: calories.toInt().toString(), 
                      unit: "kcal",
                      icon: Icons.local_fire_department_rounded,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ValueListenableBuilder<int>(
              valueListenable: RingService.instance.heartRate,
              builder: (context, hr, _) => _buildLargeProfessionalBox(
                context, 
                title: "Heart Rate Zone", 
                value: RingService.instance.getHeartRateZoneLabel(hr),
                icon: Icons.favorite_rounded,
                color: const Color(0xFFEF5350),
              ),
            ),

            const SizedBox(height: 32),
            _buildSectionHeader("EXERCISE MODE"),
            const SizedBox(height: 12),
            _buildProfessionalSwitchTile(
              context,
              title: "Active Tracking",
              subtitle: "Detect workouts and gestures automatically",
              value: _activeMode,
              onChanged: (val) {
                HapticFeedback.mediumImpact();
                setState(() => _activeMode = val);
              },
            ),

            const SizedBox(height: 32),
            _buildSectionHeader("DAILY PROGRESS"),
            const SizedBox(height: 20),
            
            // Daily Goals Progress
            // Steps
            ValueListenableBuilder<int>(
              valueListenable: RingService.instance.steps,
              builder: (context, steps, _) => ValueListenableBuilder<int>(
                valueListenable: RingService.instance.stepGoal,
                builder: (context, goal, _) => _buildProfessionalGoalProgress(
                  context,
                  title: "Steps",
                  current: steps,
                  target: goal,
                  activeColor: colorScheme.primary,
                ),
              ),
            ),
            const SizedBox(height: 28),
            // Calories
            ValueListenableBuilder<double>(
              valueListenable: RingService.instance.calories,
              builder: (context, calories, _) => ValueListenableBuilder<int>(
                valueListenable: RingService.instance.calorieGoal,
                builder: (context, goal, _) => _buildProfessionalGoalProgress(
                  context,
                  title: "Calories",
                  current: calories.toInt(),
                  target: goal,
                  activeColor: Colors.orangeAccent,
                  unit: "kcal",
                ),
              ),
            ),
            const SizedBox(height: 28),
            // Distance
            ValueListenableBuilder<double>(
              valueListenable: RingService.instance.distance,
              builder: (context, distance, _) => ValueListenableBuilder<double>(
                valueListenable: RingService.instance.distanceGoal,
                builder: (context, goal, _) => _buildProfessionalGoalProgress(
                  context,
                  title: "Distance",
                  current: (distance * 10).toInt(),
                  target: (goal * 10).toInt(),
                  activeColor: Colors.lightBlueAccent,
                  unit: "km",
                  actualCurrent: distance,
                  actualTarget: goal,
                ),
              ),
            ),
            const SizedBox(height: 28),
            // Workout Duration
            ValueListenableBuilder<int>(
              valueListenable: RingService.instance.duration,
              builder: (context, duration, _) => ValueListenableBuilder<int>(
                valueListenable: RingService.instance.durationGoal,
                builder: (context, goal, _) => _buildProfessionalGoalProgress(
                  context,
                  title: "Workout Duration",
                  current: duration,
                  target: goal,
                  activeColor: Colors.purpleAccent,
                  unit: "min",
                ),
              ),
            ),
            
            const SizedBox(height: 40),
            // Motivational Tip Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: colorScheme.surfaceVariant.withOpacity(0.3),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: colorScheme.outlineVariant.withOpacity(0.2)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.tips_and_updates_rounded, color: colorScheme.primary, size: 24),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      "You're doing great! Keep moving to hit your daily targets.",
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 32),
            _buildSectionHeader("BIO-SAFETY"),
            const SizedBox(height: 12),
            _buildProfessionalSwitchTile(
              context,
              title: "Safety Alerts",
              subtitle: "Alerts for heart rate or SpO2 deviations",
              value: _safetyAlertsEnabled,
              onChanged: (val) {
                HapticFeedback.mediumImpact();
                setState(() => _safetyAlertsEnabled = val);
              },
            ),
            
            const SizedBox(height: 60),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        color: Theme.of(context).colorScheme.onSurfaceVariant.withOpacity(0.6),
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _buildProfessionalStatBox(BuildContext context, {required String title, required String value, required String unit, required IconData icon}) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colorScheme.outlineVariant.withOpacity(0.5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: colorScheme.primary.withOpacity(0.7)),
              const SizedBox(width: 8),
              Text(
                title, 
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: value, 
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.onSurface,
                  ),
                ),
                const TextSpan(text: " "),
                TextSpan(
                  text: unit, 
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLargeProfessionalBox(BuildContext context, {required String title, required String value, required IconData icon, Color? color}) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colorScheme.outlineVariant.withOpacity(0.5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color?.withOpacity(0.7) ?? colorScheme.primary.withOpacity(0.7)),
              const SizedBox(width: 8),
              Text(
                title, 
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            value, 
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: color ?? colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProfessionalSwitchTile(BuildContext context, {required String title, required String subtitle, required bool value, required ValueChanged<bool> onChanged}) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: colorScheme.outlineVariant.withOpacity(0.5)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title, 
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle, 
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          Switch.adaptive(
            value: value,
            onChanged: onChanged,
            activeColor: colorScheme.primary,
          ),
        ],
      ),
    );
  }

  Widget _buildProfessionalGoalProgress(BuildContext context, {
    required String title, 
    required int current, 
    required int target, 
    required Color activeColor,
    String? unit,
    double? actualCurrent,
    double? actualTarget,
  }) {
    double progress = (target > 0 ? current / target : 0.0).clamp(0.0, 1.0);
    final colorScheme = Theme.of(context).colorScheme;
    
    // Formatting for display
    String displayCurrent = actualCurrent != null ? actualCurrent.toStringAsFixed(1) : current.toString();
    String displayTarget = actualTarget != null ? actualTarget.toStringAsFixed(1) : target.toString();
    if (unit != null) {
      displayCurrent += " $unit";
      displayTarget += " $unit";
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            Text(
              "${(progress * 100).toInt()}%",
              style: TextStyle(
                color: activeColor,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Stack(
          children: [
            Container(
              height: 10,
              width: double.infinity,
              decoration: BoxDecoration(
                color: colorScheme.surfaceVariant.withOpacity(0.3),
                borderRadius: BorderRadius.circular(5),
              ),
            ),
            LayoutBuilder(
              builder: (context, constraints) {
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.easeOutCubic,
                  height: 10,
                  width: constraints.maxWidth * progress,
                  decoration: BoxDecoration(
                    color: activeColor,
                    borderRadius: BorderRadius.circular(5),
                    boxShadow: [
                      BoxShadow(
                        color: activeColor.withOpacity(0.2),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: displayCurrent,
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              TextSpan(
                text: " / $displayTarget",
                style: TextStyle(
                  color: colorScheme.onSurfaceVariant.withOpacity(0.5),
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
