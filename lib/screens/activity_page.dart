import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import '../services/ring_service.dart';
import '../services/api_service.dart';

class ActivityPage extends StatefulWidget {
  final bool isTab;
  const ActivityPage({super.key, this.isTab = false});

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
      String period = _selectedPeriodIndex == 0 ? "week" : "month";
      List<Map<String, dynamic>> rawData = [];

      // 1. Try fetching from Backend API
      final apiData = await ApiService.instance.getActivityStats(
        period: period,
        date: DateTime.now(),
      );

      if (apiData.isNotEmpty) {
        rawData = apiData.map((e) {
          final map = Map<String, dynamic>.from(e as Map);
          if (map['label'] == null && map['date'] != null) {
            try {
              final date = DateTime.parse(map['date'].toString());
              if (period == "week") {
                 // For week view, use Day Name (Mon, Tue...)
                map['label'] = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][date.weekday - 1];
              } else {
                // For month view (raw daily), use date
                map['label'] = "${date.day}/${date.month}";
              }
            } catch (_) {
              map['label'] = "";
            }
          }
          return map;
        }).toList();
      } else {
        // 2. If API empty, use Local RingService History
        rawData = await RingService.instance.getActivityGraphData(period);
      }

      // 3. Aggregate if Month view
      if (_selectedPeriodIndex == 1) {
        setState(() {
          _chartData = _aggregateDataByWeek(rawData);
        });
      } else {
        setState(() {
          _chartData = rawData;
        });
      }

    } catch (e) {
      debugPrint("Error fetching graph data: $e");
      // Fallback to local data on error
      final period = _selectedPeriodIndex == 0 ? "week" : "month";
      List<Map<String, dynamic>> localData = await RingService.instance.getActivityGraphData(period);
      
      if (_selectedPeriodIndex == 1) { 
         localData = _aggregateDataByWeek(localData);
      }

      setState(() {
        _chartData = localData;
      });
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<Map<String, dynamic>> _aggregateDataByWeek(List<Map<String, dynamic>> dailyData) {
    if (dailyData.isEmpty) return [];

    List<Map<String, dynamic>> weeklyData = [];
    
    // Group into chunks of 7 days (or logical weeks)
    // Assuming dailyData is sorted by date ascending
    int i = 0;
    while (i < dailyData.length) {
      int end = (i + 7 < dailyData.length) ? i + 7 : dailyData.length;
      List<Map<String, dynamic>> chunk = dailyData.sublist(i, end);
      
      double totalSteps = 0;
      double totalCalories = 0;
      String startDateLabel = "";
      String endDateLabel = "";

      if (chunk.isNotEmpty) {
         // Get label from first and last
         // Try to extract date from label if it was set as D/M, or just use index logic
         // Preferably we use the 'date' field if available
         
         // Sum values
         for (var d in chunk) {
           totalSteps += (d["steps"] ?? d["value"] ?? 0) as num;
           totalCalories += (d["calories"] ?? 0) as num;
         }

         // Create label "D/M - D/M"
         var start = chunk.first;
         var last = chunk.last;
         
         String getLabel(Map<String, dynamic> d) {
             if (d['date'] != null) {
                try {
                   final dt = DateTime.parse(d['date'].toString());
                   return "${dt.day}/${dt.month}";
                } catch(_) {}
             }
             return d['label'] ?? "";
         }

         startDateLabel = getLabel(start);
         endDateLabel = getLabel(last);
      }

      weeklyData.add({
        "label": "$startDateLabel - $endDateLabel",
        "steps": totalSteps,
        "calories": totalCalories,
        "value": totalSteps, // for compatibility
      });

      i += 7;
    }
    return weeklyData;
  }


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.background,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.background,
        elevation: 0,
        leading: widget.isTab
            ? null
            : IconButton(
                icon: Icon(
                  Icons.arrow_back,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                onPressed: () => Navigator.pop(context),
              ),
        title: Text(
          "Activity",
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        centerTitle: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSectionTitle("Today"),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildInfoCard(
                    title: "STEPS",
                    valueListenable: RingService.instance.steps,
                    formatter: (val) => "$val",
                    icon: Icons.directions_walk,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: ValueListenableBuilder<double>(
                    valueListenable: RingService.instance.calories,
                    builder: (context, cal, _) {
                      return _buildStaticInfoCard(
                        title: "CALORIES",
                        value: cal.toStringAsFixed(0),
                        suffix: " kcal",
                        icon: Icons.local_fire_department_outlined,
                        color: Colors.orange,
                      );
                    },
                  ),
                ),
              ],
            ),
            ValueListenableBuilder<int>(
              valueListenable: RingService.instance.stepGoal,
              builder: (context, goal, _) {
                return ValueListenableBuilder<int>(
                  valueListenable: RingService.instance.steps,
                  builder: (context, currentSteps, _) {
                    return _buildGoalCard(
                        goal: "$goal", currentSteps: currentSteps);
                  },
                );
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
            Container(
              height: 250,
              padding: const EdgeInsets.fromLTRB(16, 32, 24, 16),
              decoration: BoxDecoration(
                color: Theme.of(context).cardTheme.color,
                borderRadius: BorderRadius.circular(32),
                border: Border.all(
                  color: Theme.of(context).colorScheme.primary.withOpacity(0.08),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Theme.of(context).colorScheme.primary.withOpacity(0.03),
                    blurRadius: 30,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: LineChart(
                LineChartData(
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: _selectedPeriodIndex == 0 ? 1000 : 5000,
                    getDrawingHorizontalLine: (value) => FlLine(
                      color: Theme.of(context).hintColor.withOpacity(0.04),
                      strokeWidth: 1,
                      dashArray: [8, 4],
                    ),
                  ),
                  titlesData: FlTitlesData(
                    show: true,
                    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 32,
                        interval: 1,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index >= 0 && index < _chartData.length) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Text(
                                _chartData[index]["label"] ?? "",
                                style: TextStyle(
                                  color: Theme.of(context).hintColor,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            );
                          }
                          return const SizedBox();
                        },
                      ),
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (spot) => Theme.of(context).colorScheme.primary,
                      tooltipRoundedRadius: 12,
                      tooltipPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      getTooltipItems: (touchedSpots) {
                        return touchedSpots.map((spot) {
                          return LineTooltipItem(
                            "${spot.y.round()} steps",
                            const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          );
                        }).toList();
                      },
                    ),
                    handleBuiltInTouches: true,
                  ),
                  minX: 0,
                  maxX: _chartData.isEmpty ? 6 : (_chartData.length - 1).toDouble(),
                  minY: 0,
                  maxY: (() {
                    if (_chartData.isEmpty) return 6000.0;
                    double max = 0;
                    for (var d in _chartData) {
                      final val = (d["steps"] ?? d["value"] ?? 0) as num;
                      if (val > max) max = val.toDouble();
                    }
                    // Minimum 5000 range, or max + 20%
                    return max < 5000 ? 6000.0 : (max * 1.25);
                  })(),
                  lineBarsData: [
                    LineChartBarData(
                      spots: _chartData.asMap().entries.map((entry) {
                        final val = entry.value["steps"] ?? entry.value["value"] ?? 0;
                        return FlSpot(entry.key.toDouble(), (val as num).toDouble());
                      }).toList(),
                      isCurved: true,
                      curveSmoothness: 0.35,
                      color: Theme.of(context).colorScheme.primary,
                      barWidth: 4,
                      isStrokeCapRound: true,
                      dotData: FlDotData(
                        show: true,
                        getDotPainter: (spot, percent, barData, index) => FlDotCirclePainter(
                          radius: 4,
                          color: Theme.of(context).colorScheme.primary,
                          strokeWidth: 2,
                          strokeColor: Theme.of(context).cardTheme.color ?? Colors.white,
                        ),
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          colors: [
                            Theme.of(context).colorScheme.primary.withOpacity(0.3),
                            Theme.of(context).colorScheme.primary.withOpacity(0.0),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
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

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
    );
  }

  Widget _buildInfoCard({
    required String title,
    required ValueNotifier<int> valueListenable,
    required String Function(int) formatter,
    required IconData icon,
    required Color color,
  }) {
    return ValueListenableBuilder<int>(
      valueListenable: valueListenable,
      builder: (context, value, _) {
        return _cardLayout(
          title: title,
          value: formatter(value),
          icon: icon,
          color: color,
        );
      },
    );
  }

  Widget _buildStaticInfoCard({
    required String title,
    required String value,
    String suffix = "",
    required IconData icon,
    required Color color,
  }) {
    return _cardLayout(
      title: title,
      value: value,
      suffix: suffix,
      icon: icon,
      color: color,
    );
  }

  Widget _cardLayout({
    required String title,
    required String value,
    String suffix = "",
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: color.withOpacity(0.2),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.05),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title.toUpperCase(),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.2,
                  color: Theme.of(context).hintColor,
                ),
              ),
              Icon(icon, color: color, size: 20),
            ],
          ),
          const SizedBox(height: 12),
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).textTheme.displayLarge?.color,
                    letterSpacing: -1.0,
                  ),
                ),
                if (suffix.isNotEmpty)
                  TextSpan(
                    text: suffix,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: Theme.of(context).hintColor,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGoalCard({required String goal, required int currentSteps}) {
    final double progress = (currentSteps / (int.tryParse(goal) ?? 10000)).clamp(0.0, 1.0);
    
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardTheme.color,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Theme.of(context).colorScheme.primary.withOpacity(0.2),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.primary.withOpacity(0.05),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "DAILY GOAL",
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1.2,
                  color: Theme.of(context).hintColor,
                ),
              ),
              Text(
                "${(progress * 100).toInt()}%",
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 12,
              backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
              valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).colorScheme.primary),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            "$currentSteps / $goal steps",
            style: TextStyle(
              fontSize: 14,
              color: Theme.of(context).hintColor,
              fontWeight: FontWeight.w500,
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
          Expanded(child: _toggleButton("Week", 0)),
          Expanded(child: _toggleButton("Month", 1)),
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
