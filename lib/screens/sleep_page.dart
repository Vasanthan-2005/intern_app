import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:fl_chart/fl_chart.dart';
import '../services/ring_service.dart';
import '../widgets/sleep_stage_bar.dart';
import '../widgets/sleep_stat_tile.dart';


class SleepPage extends StatefulWidget {
  final BluetoothDevice? device;
  const SleepPage({super.key, this.device});

  @override
  State<SleepPage> createState() => _SleepPageState();
}

class _SleepPageState extends State<SleepPage> {
  int touchedIndex = -1;

  String _formatMinutes(int totalMinutes) {
    if (totalMinutes <= 0) return "0h 00m";
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    return "${hours}h ${minutes.toString().padLeft(2, '0')}m";
  }

  @override
  Widget build(BuildContext context) {
    final ring = RingService.instance;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.background,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.background,
        elevation: 0,
        automaticallyImplyLeading: true,
        leading: Navigator.canPop(context)
            ? IconButton(
                icon: Icon(
                  Icons.arrow_back,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
                onPressed: () => Navigator.pop(context),
              )
            : null,
        title: Text(
          "Sleep",
          style: Theme.of(context).textTheme.titleLarge,
        ),
        centerTitle: false,
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Top Last Night label
              Text(
                "Last Night",
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w400,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),

              const SizedBox(height: 16),

              // Sleep Stages
              Text(
                "Sleep Stages",
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
              ),

              const SizedBox(height: 8),

              // Duration
              ValueListenableBuilder<int>(
                valueListenable: ring.totalSleep,
                builder: (context, total, _) {
                  return Text(
                    _formatMinutes(total),
                    style: Theme.of(context).textTheme.displayMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                  );
                },
              ),

              const SizedBox(height: 8),

              Text(
                "Last Night",
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),

              const SizedBox(height: 32),

              // Sleep Composition Donut Chart
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: ValueListenableBuilder<int>(
                  valueListenable: ring.totalSleep,
                  builder: (context, totalSleep, _) {
                    return ValueListenableBuilder<int>(
                      valueListenable: ring.wakeDuration,
                      builder: (context, wakeDuration, _) {
                        return ValueListenableBuilder<int>(
                          valueListenable: ring.sleepLatency,
                          builder: (context, latency, _) {
                            return ValueListenableBuilder<int>(
                              valueListenable: ring.timeInBed,
                              builder: (context, timeInBed, _) {

                                return Column(
                                  children: [
                                    Text(
                                      "Sleep Breakdown",
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.bold,
                                          ),
                                    ),
                                    const SizedBox(height: 32),
                                    SizedBox(
                                      height: 200,
                                      child: PieChart(
                                        PieChartData(
                                          sectionsSpace: 2,
                                          centerSpaceRadius: 60,
                                          pieTouchData: PieTouchData(
                                            touchCallback: (FlTouchEvent event, pieTouchResponse) {
                                              setState(() {
                                                if (!event.isInterestedForInteractions ||
                                                    pieTouchResponse == null ||
                                                    pieTouchResponse.touchedSection == null) {
                                                  touchedIndex = -1;
                                                  return;
                                                }
                                                touchedIndex = pieTouchResponse
                                                    .touchedSection!.touchedSectionIndex;
                                              });
                                            },
                                            enabled: true,
                                          ),
                                          sections: [
                                            PieChartSectionData(
                                              color: const Color(0xFF0D47A1), // Dark navy blue
                                              value: totalSleep.toDouble(),
                                              title: touchedIndex == 0
                                                  ? _formatMinutes(totalSleep)
                                                  : '${timeInBed > 0 ? ((totalSleep / timeInBed) * 100).round() : 0}%',
                                              radius: touchedIndex == 0 ? 55 : 50,
                                              titleStyle: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.white,
                                              ),
                                            ),
                                            PieChartSectionData(
                                              color: const Color(0xFF2196F3), // Bright electric blue
                                              value: wakeDuration.toDouble(),
                                              title: touchedIndex == 1
                                                  ? _formatMinutes(wakeDuration)
                                                  : '${timeInBed > 0 ? ((wakeDuration / timeInBed) * 100).round() : 0}%',
                                              radius: touchedIndex == 1 ? 55 : 50,
                                              titleStyle: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.white,
                                              ),
                                            ),
                                            PieChartSectionData(
                                              color: const Color(0xFF00E5FF), // Vibrant aqua
                                              value: latency.toDouble(),
                                              title: touchedIndex == 2
                                                  ? _formatMinutes(latency)
                                                  : '${timeInBed > 0 ? ((latency / timeInBed) * 100).round() : 0}%',
                                              radius: touchedIndex == 2 ? 55 : 50,
                                              titleStyle: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.black,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 24),
                                    // Legend
                                    Wrap(
                                      spacing: 16,
                                      runSpacing: 12,
                                      alignment: WrapAlignment.center,
                                      children: [
                                        _buildLegendItem(
                                            context, "Total Sleep", const Color(0xFF0D47A1), totalSleep),
                                        _buildLegendItem(
                                            context, "Wake Time", const Color(0xFF2196F3), wakeDuration),
                                        _buildLegendItem(
                                            context, "Sleep Latency", const Color(0xFF00E5FF), latency),
                                      ],
                                    ),
                                  ],
                                );
                              },
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              ),

              const SizedBox(height: 32),

              // Stats Card
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Sleep Statistics",
                        style:
                            Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w500,
                                ),
                      ),
                      const SizedBox(height: 20),
                      ValueListenableBuilder<int>(
                        valueListenable: ring.totalSleep,
                        builder: (context, total, _) => SleepStatTile(
                            title: "Total Sleep", value: _formatMinutes(total)),
                      ),
                      ValueListenableBuilder<int>(
                        valueListenable: ring.sleepScore,
                        builder: (context, score, _) =>
                            SleepStatTile(title: "Sleep Score", value: "$score"),
                      ),
                      ValueListenableBuilder<int>(
                        valueListenable: ring.timeInBed,
                        builder: (context, hib, _) => SleepStatTile(
                            title: "Time in Bed", value: _formatMinutes(hib)),
                      ),
                      // Efficiency calculation
                      ValueListenableBuilder<int>(
                        valueListenable: ring.totalSleep,
                        builder: (context, total, _) {
                          return ValueListenableBuilder<int>(
                            valueListenable: ring.timeInBed,
                            builder: (context, hib, _) {
                              final efficiency = hib > 0
                                  ? ((total / hib) * 100).round().clamp(0, 100)
                                  : 0;
                              return SleepStatTile(
                                  title: "Sleep Efficiency",
                                  value: "$efficiency%");
                            },
                          );
                        },
                      ),
                      ValueListenableBuilder<int>(
                        valueListenable: ring.sleepLatency,
                        builder: (context, latency, _) => SleepStatTile(
                            title: "Sleep Latency", value: "${latency}m"),
                      ),
                      ValueListenableBuilder<int>(
                        valueListenable: ring.wakeCount,
                        builder: (context, wake, _) =>
                            SleepStatTile(title: "Wake Up Count", value: "$wake"),
                      ),
                      ValueListenableBuilder<int>(
                        valueListenable: ring.wakeDuration,
                        builder: (context, duration, _) => SleepStatTile(
                            title: "Wake Duration", value: "${duration}m"),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLegendItem(
      BuildContext context, String label, Color color, int minutes) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          '$label ${_formatMinutes(minutes)}',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w500,
              ),
        ),
      ],
    );
  }
}
