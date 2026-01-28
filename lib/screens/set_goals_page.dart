import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/ring_service.dart';

class SetGoalsPage extends StatefulWidget {
  const SetGoalsPage({super.key});

  @override
  State<SetGoalsPage> createState() => _SetGoalsPageState();
}

class _SetGoalsPageState extends State<SetGoalsPage> {
  // Method to show dialog and update goal
  void _showSetGoalDialog(BuildContext context, String title, double currentGoal,
      Function(double) onSave,
      {bool isDecimal = false}) {
    final controller = TextEditingController(text: currentGoal.toString());

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text("Set $title Goal"),
          content: TextField(
            controller: controller,
            keyboardType:
                isDecimal ? TextInputType.numberWithOptions(decimal: true) : TextInputType.number,
            inputFormatters: [
              isDecimal
                  ? FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*'))
                  : FilteringTextInputFormatter.digitsOnly
            ],
            decoration: InputDecoration(
              labelText: "$title Goal",
              border: const OutlineInputBorder(),
              suffixText: title == "Distance" ? "km" : (title == "Calories" ? "kcal" : (title == "Duration" ? "min" : null)),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () {
                final newValue = double.tryParse(controller.text);
                if (newValue != null && newValue > 0) {
                  onSave(newValue);
                  Navigator.pop(context);
                }
              },
              child: const Text("Save"),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.background,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.background,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back,
            color: Theme.of(context).colorScheme.onBackground,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          "Set Goals",
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionHeader(context, "Exercise Mode"),
            const SizedBox(height: 8),
            ValueListenableBuilder<bool>(
              valueListenable: RingService.instance.isWorkoutActive,
              builder: (context, isActive, _) {
                return ValueListenableBuilder<int>(
                  valueListenable: RingService.instance.currentWorkoutSeconds,
                  builder: (context, seconds, _) {
                    final minutes = seconds ~/ 60;
                    final remainingSeconds = seconds % 60;
                    final durationStr =
                        "${minutes.toString().padLeft(2, '0')}:${remainingSeconds.toString().padLeft(2, '0')}";

                    return _buildTile(
                      context,
                      icon: isActive
                          ? Icons.stop_circle_rounded
                          : Icons.play_arrow_rounded,
                      iconColor: isActive ? Colors.red.shade600 : Colors.indigo.shade600,
                      iconBgColor: isActive
                          ? Colors.red.withOpacity(0.1)
                          : Colors.indigo.withOpacity(0.1),
                      title: isActive ? "Workout Active" : "Start Workout",
                      subtitle: isActive
                          ? "Duration: $durationStr"
                          : "Auto-detects workouts like running and cycling",
                      onTap: () {
                        if (isActive) {
                          RingService.instance.stopWorkout();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text("Workout stopped! Results saved.")),
                          );
                        } else {
                          RingService.instance.startWorkout();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text("Workout started!")),
                          );
                        }
                      },
                    );
                  },
                );
              },
            ),
            const SizedBox(height: 24),
            _buildSectionHeader(context, "Set Fitness Goals"),
            const SizedBox(height: 12),
            // Dynamic Steps Tile
            ValueListenableBuilder<int>(
              valueListenable: RingService.instance.stepGoal,
              builder: (context, goal, _) {
                return _buildTile(
                  context,
                  icon: Icons.directions_walk_rounded,
                  iconColor: Colors.green.shade600,
                  iconBgColor: Colors.green.withOpacity(0.1),
                  title: "Steps",
                  subtitle: "Daily goal: $goal steps",
                  onTap: () => _showSetGoalDialog(
                    context,
                    "Steps",
                    goal.toDouble(),
                    (newGoal) {
                      RingService.instance.updateStepGoal(newGoal.toInt());
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content: Text("Steps goal updated to ${newGoal.toInt()}")),
                      );
                    },
                  ),
                );
              },
            ),
            // Dynamic Distance Tile
            ValueListenableBuilder<double>(
              valueListenable: RingService.instance.distanceGoal,
              builder: (context, goal, _) {
                return _buildTile(
                  context,
                  icon: Icons.location_on_rounded,
                  iconColor: Colors.blue.shade600,
                  iconBgColor: Colors.blue.withOpacity(0.1),
                  title: "Distance",
                  subtitle: "Daily goal: $goal km",
                  onTap: () => _showSetGoalDialog(
                    context,
                    "Distance",
                    goal,
                    (newGoal) {
                      RingService.instance.updateDistanceGoal(newGoal);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content: Text("Distance goal updated to $newGoal km")),
                      );
                    },
                    isDecimal: true,
                  ),
                );
              },
            ),
            // Dynamic Calories Tile
            ValueListenableBuilder<int>(
              valueListenable: RingService.instance.calorieGoal,
              builder: (context, goal, _) {
                return _buildTile(
                  context,
                  icon: Icons.local_fire_department_rounded,
                  iconColor: Colors.orange.shade700,
                  iconBgColor: Colors.orange.withOpacity(0.1),
                  title: "Calories",
                  subtitle: "Daily goal: $goal kcal",
                  onTap: () => _showSetGoalDialog(
                    context,
                    "Calories",
                    goal.toDouble(),
                    (newGoal) {
                      RingService.instance.updateCalorieGoal(newGoal.toInt());
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content: Text("Calories goal updated to ${newGoal.toInt()} kcal")),
                      );
                    },
                  ),
                );
              },
            ),
            // Dynamic Duration Tile
            ValueListenableBuilder<int>(
              valueListenable: RingService.instance.durationGoal,
              builder: (context, goal, _) {
                return _buildTile(
                  context,
                  icon: Icons.timer_rounded,
                  iconColor: Colors.purple.shade600,
                  iconBgColor: Colors.purple.withOpacity(0.1),
                  title: "Workout Duration",
                  subtitle: "Daily goal: $goal min",
                  onTap: () => _showSetGoalDialog(
                    context,
                    "Duration",
                    goal.toDouble(),
                    (newGoal) {
                      RingService.instance.updateDurationGoal(newGoal.toInt());
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content: Text("Workout Duration goal updated to ${newGoal.toInt()} min")),
                      );
                    },
                  ),
                );
              },
            ),
            const SizedBox(height: 24),
            _buildSectionHeader(context, "Safety Alerts"),
            const SizedBox(height: 8),
            _buildTile(
              context,
              icon: Icons.favorite_rounded,
              iconColor: Colors.red.shade400,
              iconBgColor: Colors.red.withOpacity(0.1),
              title: "High Heart Rate",
              subtitle: "Alert when HR exceeds safety limits",
              onTap: () {},
            ),
            _buildTile(
              context,
              icon: Icons.water_drop_rounded,
              iconColor: Colors.cyan.shade600,
              iconBgColor: Colors.cyan.withOpacity(0.1),
              title: "Low SpO2",
              subtitle: "Alert when SpO2 drops below safe level",
              onTap: () {},
            ),
            const SizedBox(height: 24),
            _buildSectionHeader(context, "Gesture Controls"),
            const SizedBox(height: 8),
            _buildTile(
              context,
              icon: Icons.touch_app_rounded,
              iconColor: Colors.purple.shade400,
              iconBgColor: Colors.purple.withOpacity(0.1),
              title: "Flick/Swipe",
              subtitle: "Pause or resume workouts with gestures",
              onTap: () {},
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w900,
              letterSpacing: 1.2,
              color: Theme.of(context).colorScheme.primary.withOpacity(0.8),
            ),
      ),
    );
  }

  Widget _buildTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Color? iconColor,
    Color? iconBgColor,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
        border: Border.all(
          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05),
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: iconBgColor ?? Theme.of(context).colorScheme.primaryContainer.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Icon(
                    icon,
                    size: 26,
                    color: iconColor ?? Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w500,
                            ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: Theme.of(context).colorScheme.onSurfaceVariant.withOpacity(0.4),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
