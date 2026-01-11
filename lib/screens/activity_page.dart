import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../services/ring_service.dart';
import '../services/api_service.dart';

class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key});

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  // 0 = Day, 1 = Week, 2 = Month
  int _selectedPeriodIndex = 0;
  List<Map<String, dynamic>> _chartData = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _fetchGraphData();
  }

  Future<void> _fetchGraphData() async {
    setState(() => _isLoading = true);
    try {
      String period = "day";
      if (_selectedPeriodIndex == 1) period = "week";
      if (_selectedPeriodIndex == 2) period = "month";

      final data = await ApiService.instance.getActivityStats(
        period: period,
        date: DateTime.now(),
      );

      // Transform backend data to chart format
      // Backend returns: [{ "hour": 9, "steps": 100, ... }, ...] depending on period
      setState(() {
        _chartData = data.map((e) => e as Map<String, dynamic>).toList();
      });
    } catch (e) {
      debugPrint("Error fetching graph data: $e");
      // Fallback/Mock data if backend fails/unavailable yet
      _chartData = _getMockData();
    } finally {
      setState(() => _isLoading = false);
    }
  }

  List<Map<String, dynamic>> _getMockData() {
    // Basic mock fallback
    return List.generate(
        7,
        (index) => {
              "label": ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][index],
              "value": (index + 1) * 1000,
            });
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
          "Activity",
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
            _buildSectionTitle("Today"),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildInfoCard(
                    title: "Steps",
                    valueListenable: RingService.instance.steps,
                    formatter: (val) => "$val",
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ValueListenableBuilder<double>(
                    valueListenable: RingService.instance.calories,
                    builder: (context, cal, _) {
                      return _buildStaticInfoCard(
                        title: "Calories",
                        value: cal.toStringAsFixed(0),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ValueListenableBuilder<int>(
              valueListenable: RingService.instance.stepGoal,
              builder: (context, goal, _) {
                return _buildGoalCard(goal: "$goal");
              },
            ),
            const SizedBox(height: 32),
            _buildSectionTitle("History"),
            const SizedBox(height: 12),
            _buildToggleSwitch(),
            const SizedBox(height: 24),
            Text(
              "Steps",
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w500,
                  ),
            ),
            ValueListenableBuilder<int>(
              valueListenable: RingService.instance.steps,
              builder: (context, steps, _) {
                return Text(
                  "$steps",
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                );
              },
            ),
            const SizedBox(height: 4),
            const SizedBox(height: 24),
            SizedBox(
              height: 200,
              // TODO: Implement cleaner chart based on _chartData
              // For now, reusing the mock structure but wired to re-fetch
              child: BarChart(
                BarChartData(
                  alignment: BarChartAlignment.spaceAround,
                  maxY: 8000,
                  barTouchData: BarTouchData(enabled: false),
                  titlesData: FlTitlesData(
                    show: true,
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        getTitlesWidget: (double value, TitleMeta meta) {
                          // TODO: Map value index to _chartData label
                          if (value.toInt() >= 0 &&
                              value.toInt() < _chartData.length) {
                            // Logic to extract label from _chartData
                            // For simplicity in this iteration, returning dynamic index if available
                            return Text("");
                          }
                          return const Text("");
                        },
                      ),
                    ),
                    leftTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                    rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false)),
                  ),
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  barGroups: _chartData.asMap().entries.map((entry) {
                    final index = entry.key;
                    // Mock mapping for now as real data structure varies
                    final val =
                        entry.value["steps"] ?? entry.value["value"] ?? 0;
                    return BarChartGroupData(
                      x: index,
                      barRods: [
                        BarChartRodData(
                          toY: (val as num).toDouble(),
                          color: const Color(0xFFE8EEF6),
                          width: 16,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
    );
  }

  Widget _buildInfoCard({
    required String title,
    required ValueNotifier<int> valueListenable,
    required String Function(int) formatter,
  }) {
    return ValueListenableBuilder<int>(
      valueListenable: valueListenable,
      builder: (context, value, _) {
        return _cardLayout(
          title: title,
          value: formatter(value),
        );
      },
    );
  }

  Widget _buildStaticInfoCard({
    required String title,
    required String value,
  }) {
    return _cardLayout(
      title: title,
      value: value,
    );
  }

  Widget _cardLayout({required String title, required String value}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildGoalCard({required String goal}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Goal",
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            goal,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildToggleSwitch() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF0F4FA),
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          Expanded(child: _toggleButton("Day", 0)),
          Expanded(child: _toggleButton("Week", 1)),
          Expanded(child: _toggleButton("Month", 2)),
        ],
      ),
    );
  }

  Widget _toggleButton(String text, int index) {
    final isSelected = _selectedPeriodIndex == index;
    return GestureDetector(
      onTap: () {
        setState(() => _selectedPeriodIndex = index);
        _fetchGraphData();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 2,
                    offset: const Offset(0, 1),
                  )
                ]
              : null,
        ),
        child: Text(
          text,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: isSelected
                ? Colors.black
                : Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
