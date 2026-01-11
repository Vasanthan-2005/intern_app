import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/ring_service.dart';

class FitnessGoalsPage extends StatefulWidget {
  const FitnessGoalsPage({super.key});

  @override
  State<FitnessGoalsPage> createState() => _FitnessGoalsPageState();
}

class _FitnessGoalsPageState extends State<FitnessGoalsPage> {
  // Method to show dialog and update goal
  void _showSetGoalDialog(BuildContext context, String title,
      ValueNotifier<int> goalNotifier, Function(int) onSave) {
    int currentGoal = goalNotifier.value;
    final controller = TextEditingController(text: currentGoal.toString());

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text("Set $title Goal"),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: "$title Goal",
              border: const OutlineInputBorder(),
              suffixText: title == "Distance" ? "km" : null, // Mock unit logic
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel"),
            ),
            ElevatedButton(
              onPressed: () {
                final newValue = int.tryParse(controller.text);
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
          "Fitness & Goals",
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
            const SizedBox(height: 12),
            _buildTile(
              context,
              icon: Icons.play_arrow_outlined,
              title: "Start Workout",
              subtitle:
                  "Auto-detects workouts like running, cycling, and swimming",
              onTap: () {},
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
                  icon: Icons.directions_walk,
                  title: "Steps",
                  subtitle: "Current Goal: $goal steps",
                  onTap: () => _showSetGoalDialog(
                    context,
                    "Steps",
                    RingService.instance.stepGoal,
                    (newGoal) {
                      RingService.instance.updateGoal(newGoal);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                            content: Text("Steps goal updated to $newGoal")),
                      );
                    },
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            _buildTile(
              context,
              icon: Icons.location_on_outlined,
              title: "Distance",
              subtitle: "Set distance goals for your runs or walks",
              onTap: () {},
            ),
            const SizedBox(height: 12),
            _buildTile(
              context,
              icon: Icons.local_fire_department_outlined,
              title: "Calories",
              subtitle: "Set calorie burn goals for your workouts",
              onTap: () {},
            ),
            const SizedBox(height: 24),
            _buildSectionHeader(context, "Safety Alerts"),
            const SizedBox(height: 12),
            _buildTile(
              context,
              icon: Icons.favorite_border,
              title: "High Heart Rate",
              subtitle: "Receive alerts for high heart rate during workouts",
              onTap: () {},
            ),
            const SizedBox(height: 12),
            _buildTile(
              context,
              icon: Icons.water_drop_outlined,
              title: "Low SpO2",
              subtitle: "Get notified if your SpO2 drops below a safe level",
              onTap: () {},
            ),
            const SizedBox(height: 24),
            _buildSectionHeader(context, "Gesture Controls"),
            const SizedBox(height: 12),
            _buildTile(
              context,
              icon: Icons.pan_tool_alt_outlined,
              title: "Flick/Swipe",
              subtitle: "Flick or swipe to pause/resume workouts",
              onTap: () {},
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.onBackground,
          ),
    );
  }

  Widget _buildTile(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceVariant,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    icon,
                    size: 24,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                              height: 1.3,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
