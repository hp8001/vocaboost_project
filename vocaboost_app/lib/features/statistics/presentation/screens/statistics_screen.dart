import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/statistics_constants.dart';
import '../../../../core/router/navigation_utils.dart';
import '../../../../core/utils/date_utils.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_card.dart';
import '../../../../core/widgets/app_top_bar.dart';
import '../../../vocabulary/domain/topic.dart';
import '../../domain/average_pronunciation.dart';
import '../../domain/study_forecast.dart';
import '../../domain/topic_accuracy.dart';
import '../../domain/words_per_day.dart';
import '../providers/stats_providers.dart';

/// L07 — Màn Thống kê (route /stats).
///
/// Đủ 3 trạng thái loading/empty/error; nút Thử lại khi lỗi. Chuyển 7/30
/// ngày chỉ cắt dữ liệu đã đọc (không đọc lại Firestore).
class StatisticsScreen extends ConsumerStatefulWidget {
  const StatisticsScreen({super.key});

  @override
  ConsumerState<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends ConsumerState<StatisticsScreen> {
  int _selectedDays = StatisticsConstants.wordsPerDayWindow7Days;

  static Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(statsOverviewProvider);
    try {
      await ref.read(statsOverviewProvider.future);
    } catch (_) {
      // Best-effort: lỗi được hiển thị ở view.
    }
  }

  @override
  Widget build(BuildContext context) {
    final overviewAsync = ref.watch(statsOverviewProvider);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Thống kê',
              leading: IconButton(
                key: const Key('statsBackButton'),
                icon: const Icon(Icons.arrow_back),
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                onPressed: () => popOrGo(context, '/home'),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => _refresh(ref),
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: _buildBody(context, ref, overviewAsync),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _buildBody(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<StatsOverview> overviewAsync,
  ) {
    if (overviewAsync.isLoading) {
      return const [
        SizedBox(
          height: 240,
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }

    final failed =
        overviewAsync.hasError || (overviewAsync.value?.hasError ?? false);
    if (failed) {
      return [_ErrorView(onRetry: () => ref.invalidate(statsOverviewProvider))];
    }

    final overview = overviewAsync.value ?? StatsOverview.empty;
    if (overview.isEmpty) {
      return const [_EmptyView()];
    }

    return [
      SegmentedButton<int>(
        segments: const [
          ButtonSegment(value: 7, label: Text('7 ngày')),
          ButtonSegment(value: 30, label: Text('30 ngày')),
        ],
        selected: {_selectedDays},
        showSelectedIcon: false,
        onSelectionChanged: (selection) {
          setState(() => _selectedDays = selection.first);
        },
      ),
      const SizedBox(height: 16),
      _WordsPerDayCard(
        counts: _selectedDays == StatisticsConstants.wordsPerDayWindow7Days
            ? overview.dayCounts7
            : overview.dayCounts30,
        days: _selectedDays,
      ),
      const SizedBox(height: 16),
      _TopicAccuracyCard(
        accuracy: overview.topicAccuracy,
        topicsById: {for (final t in overview.activeTopics) t.id: t},
      ),
      const SizedBox(height: 16),
      _PronunciationCard(result: overview.pronunciation),
      const SizedBox(height: 16),
      _ForecastCard(forecast: overview.forecast),
    ];
  }
}

/// Thẻ biểu đồ LineChart số từ học/ôn theo ngày (7/30 ngày).
class _WordsPerDayCard extends StatelessWidget {
  const _WordsPerDayCard({required this.counts, required this.days});

  final List<DayWordCount> counts;
  final int days;

  String _dayLabel(DateTime dayUtc) {
    // Ngày lịch UTC+7 (offset cố định, không dùng toLocal).
    final vn = dayUtc.toUtc().add(const Duration(hours: 7));
    final d = vn.day.toString().padLeft(2, '0');
    final m = vn.month.toString().padLeft(2, '0');
    return '$d/$m';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    var maxY = 1;
    for (final c in counts) {
      if (c.learned > maxY) maxY = c.learned;
      if (c.reviewed > maxY) maxY = c.reviewed;
    }
    final gridInterval = maxY <= 5 ? 1.0 : (maxY / 4).ceilToDouble();
    final labelInterval = days == StatisticsConstants.wordsPerDayWindow7Days
        ? StatisticsConstants.lineChartDayLabelInterval7Days
        : StatisticsConstants.lineChartDayLabelInterval30Days;

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Số từ học theo ngày', style: textTheme.titleMedium),
              ),
              const SizedBox(width: 12),
              _LegendDot(color: scheme.primary, label: 'Học mới'),
              const SizedBox(width: 12),
              _LegendDot(color: scheme.tertiary, label: 'Ôn tập'),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 180,
            child: LineChart(
              LineChartData(
                minX: 0,
                maxX: (days - 1).toDouble(),
                minY: 0,
                maxY: maxY.toDouble(),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: gridInterval,
                  getDrawingHorizontalLine: (value) =>
                      FlLine(color: scheme.outlineVariant, strokeWidth: 1),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      interval: gridInterval,
                      getTitlesWidget: (value, meta) => Text(
                        value.round().toString(),
                        style: textTheme.labelSmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 24,
                      interval: labelInterval.toDouble(),
                      getTitlesWidget: (value, meta) {
                        final index = value.round();
                        if (index < 0 || index >= counts.length) {
                          return const SizedBox.shrink();
                        }
                        if (index % labelInterval != 0) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            _dayLabel(counts[index].day),
                            style: textTheme.labelSmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipItems: (touchedSpots) =>
                        touchedSpots.map((spot) {
                      return LineTooltipItem(
                        '${spot.y.round()}',
                        TextStyle(
                          color: scheme.onPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                      );
                    }).toList(),
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: [
                      for (var i = 0; i < counts.length; i++)
                        FlSpot(i.toDouble(), counts[i].learned.toDouble()),
                    ],
                    color: scheme.primary,
                    barWidth: 2,
                    isCurved: false,
                    dotData: const FlDotData(show: false),
                  ),
                  LineChartBarData(
                    spots: [
                      for (var i = 0; i < counts.length; i++)
                        FlSpot(i.toDouble(), counts[i].reviewed.toDouble()),
                    ],
                    color: scheme.tertiary,
                    barWidth: 2,
                    isCurved: false,
                    dotData: const FlDotData(show: false),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Chấm màu + nhãn chú giải (legend) của LineChart.
class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

/// Thẻ độ chính xác theo chủ đề: mỗi chủ đề một hàng (tên + thanh ngang +
/// %), sắp tăng dần để chủ đề yếu lên đầu. KHÔNG dùng BarChart dọc (tên dài
/// sẽ tràn ở 360px — lệch nhỏ so với plan, ghi nhận trong work_log).
class _TopicAccuracyCard extends StatelessWidget {
  const _TopicAccuracyCard({required this.accuracy, required this.topicsById});

  final List<TopicAccuracy> accuracy;
  final Map<String, Topic> topicsById;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Độ chính xác theo chủ đề', style: textTheme.titleMedium),
          const SizedBox(height: 12),
          if (accuracy.isEmpty)
            Text(
              'Chưa có dữ liệu để tính độ chính xác.',
              style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            )
          else
            for (final acc in accuracy) ...[
              _TopicAccuracyRow(
                name: topicsById[acc.topicId]?.nameVi ?? acc.topicId,
                rate: acc.correctRate,
              ),
              if (acc != accuracy.last) const SizedBox(height: 14),
            ],
        ],
      ),
    );
  }
}

/// Một hàng chủ đề: tên + % (phải), thanh ngang LinearProgressIndicator.
class _TopicAccuracyRow extends StatelessWidget {
  const _TopicAccuracyRow({required this.name, required this.rate});

  final String name;
  final double rate;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final clamped = rate.clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${(rate * 100).round()}%',
              style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: clamped,
            minHeight: 6,
            backgroundColor: scheme.surfaceContainerHighest,
            color: scheme.primary,
          ),
        ),
      ],
    );
  }
}

/// Thẻ điểm phát âm trung bình (trung bình điểm tốt nhất của từng từ).
class _PronunciationCard extends StatelessWidget {
  const _PronunciationCard({required this.result});

  final AveragePronunciationResult result;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final score = result.averageBestScore;

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Điểm phát âm trung bình', style: textTheme.titleMedium),
          const SizedBox(height: 8),
          if (score == null)
            Text(
              'Chưa luyện phát âm',
              style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            )
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  score == score.roundToDouble()
                      ? score.toStringAsFixed(0)
                      : score.toStringAsFixed(1),
                  style: textTheme.headlineMedium,
                ),
                const SizedBox(width: 4),
                Text(
                  '/100',
                  style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'trung bình điểm tốt nhất của từng từ',
              style: textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }
}

/// Thẻ dự báo: 4 nhánh NotEnoughData / Completed / Estimate / isFarFuture.
class _ForecastCard extends StatelessWidget {
  const _ForecastCard({required this.forecast});

  final StudyForecast forecast;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    final message = switch (forecast) {
      NotEnoughData() => 'Chưa đủ dữ liệu để dự báo',
      Completed() => 'Bạn đã học hết toàn bộ từ vựng',
      Estimate(
        :final remainingWords,
        :final estimatedDate,
        :final daysRemaining,
        :final isFarFuture,
      ) =>
        isFarFuture
            ? 'Dự kiến học hết $remainingWords từ còn lại vào '
                '${formatVietnamDate(estimatedDate)} (hơn 1 năm nữa)'
            : 'Dự kiến học hết $remainingWords từ còn lại vào '
                '${formatVietnamDate(estimatedDate)} '
                '(khoảng $daysRemaining ngày nữa)',
    };

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Dự báo', style: textTheme.titleMedium),
          const SizedBox(height: 8),
          Text(
            message,
            style: textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Text(
          'Chưa có dữ liệu học, hãy học vài từ trước',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          Text(
            'Không thể tải thống kê.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          AppButton(
            label: 'Thử lại',
            variant: AppButtonVariant.outlined,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}



