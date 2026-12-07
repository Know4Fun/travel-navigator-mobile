import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../models/prototype_session.dart';
import '../services/itinerary_export_actions.dart';
import '../services/map_tile_config.dart';
import '../theme/travel_theme.dart';

double _dayChipListHeight(BuildContext context) =>
    math.max(46, MediaQuery.textScalerOf(context).scale(14) + 38);

class ItineraryScreen extends StatefulWidget {
  const ItineraryScreen({
    required this.session,
    this.initialTab = 0,
    this.onRunBenchmark,
    this.exportActions,
    this.mapTileConfig,
    super.key,
  });

  final PrototypeSession session;
  final int initialTab;
  final Future<void> Function()? onRunBenchmark;
  final ItineraryExportActions? exportActions;
  final MapTileConfig? mapTileConfig;

  @override
  State<ItineraryScreen> createState() => _ItineraryScreenState();
}

class _ItineraryScreenState extends State<ItineraryScreen> {
  int _selectedDay = 1;
  PrototypeActivity? _focusedActivity;
  bool _benchmarkRunning = false;
  late final ItineraryExportActions _exportActions =
      widget.exportActions ?? DeviceItineraryExportActions();
  late final MapTileConfig _mapTileConfig =
      widget.mapTileConfig ?? MapTileConfig.fromEnvironment();

  Future<void> _export(String action) async {
    final itinerary = widget.session.itinerary;
    if (itinerary == null) return;
    try {
      final completed = switch (action) {
        'markdown' => await _exportActions.saveMarkdown(itinerary),
        'pdf' => await _exportActions.savePdf(itinerary),
        'print' => await _exportActions.print(itinerary),
        _ => false,
      };
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            completed ? (action == 'print' ? '已打开系统打印面板' : '行程已保存') : '已取消保存',
          ),
        ),
      );
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('导出失败：$error')));
    }
  }

  Future<void> _runBenchmark() async {
    final callback = widget.onRunBenchmark;
    if (callback == null || _benchmarkRunning) return;
    setState(() => _benchmarkRunning = true);
    try {
      await callback();
    } finally {
      if (mounted) setState(() => _benchmarkRunning = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final itinerary = widget.session.itinerary;
    if (itinerary == null) {
      return _AiosProgressScreen(session: widget.session);
    }
    final selectedDay = math.min(_selectedDay, itinerary.days.length);
    return DefaultTabController(
      length: 3,
      initialIndex: widget.initialTab,
      child: Builder(
        builder: (context) {
          final tabs = DefaultTabController.of(context);
          return Scaffold(
            backgroundColor: TravelColors.canvas,
            appBar: AppBar(
              backgroundColor: TravelColors.canvas,
              title: const Text(
                '行程详情',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              actions: [
                PopupMenuButton<String>(
                  tooltip: '保存或打印行程',
                  icon: const Icon(Icons.more_vert, semanticLabel: '保存或打印行程'),
                  onSelected: _export,
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: 'markdown',
                      child: Text('保存 Markdown'),
                    ),
                    PopupMenuItem(value: 'pdf', child: Text('保存 PDF')),
                    PopupMenuItem(value: 'print', child: Text('系统打印')),
                  ],
                ),
              ],
              bottom: const TabBar(
                tabs: [
                  Tab(text: '行程'),
                  Tab(text: '地图'),
                  Tab(text: 'AIOS'),
                ],
                labelColor: TravelColors.primary,
                unselectedLabelColor: TravelColors.inkMuted,
                labelStyle: TextStyle(fontWeight: FontWeight.w700),
                indicatorColor: TravelColors.primary,
                dividerColor: TravelColors.border,
              ),
            ),
            body: TabBarView(
              children: [
                _ItineraryTab(
                  itinerary: itinerary,
                  selectedDay: selectedDay,
                  onSelectDay: (day) => setState(() => _selectedDay = day),
                  onFocusActivity: (day, activity) {
                    setState(() {
                      _selectedDay = day;
                      _focusedActivity = activity;
                    });
                    tabs.animateTo(1);
                  },
                ),
                _PrototypeMapTab(
                  itinerary: itinerary,
                  selectedDay: selectedDay,
                  focusedActivity: _focusedActivity,
                  mapTileConfig: _mapTileConfig,
                  onSelectDay: (day) => setState(() => _selectedDay = day),
                  onFocusActivity: (activity) =>
                      setState(() => _focusedActivity = activity),
                ),
                _AiosTab(
                  session: widget.session,
                  onRunBenchmark: widget.onRunBenchmark == null
                      ? null
                      : _runBenchmark,
                  benchmarkRunning: _benchmarkRunning,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DaySelectorStrip extends StatelessWidget {
  const _DaySelectorStrip({
    required this.dayCount,
    required this.selectedDay,
    required this.onSelectDay,
  });

  final int dayCount;
  final int selectedDay;
  final ValueChanged<int> onSelectDay;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _dayChipListHeight(context),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: dayCount,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final dayIndex = index + 1;
          final isSelected = selectedDay == dayIndex;
          return ChoiceChip(
            label: Text('第 $dayIndex 天'),
            selected: isSelected,
            onSelected: (_) => onSelectDay(dayIndex),
            selectedColor: TravelColors.primarySoft,
            backgroundColor: TravelColors.surface,
            checkmarkColor: TravelColors.primary,
            side: BorderSide(
              color: isSelected
                  ? TravelColors.primary.withValues(alpha: 0.38)
                  : TravelColors.border,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            labelStyle: TextStyle(
              color: isSelected ? TravelColors.primary : TravelColors.inkMuted,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            ),
          );
        },
      ),
    );
  }
}

class _AiosProgressScreen extends StatelessWidget {
  const _AiosProgressScreen({required this.session});

  final PrototypeSession session;

  @override
  Widget build(BuildContext context) {
    final events = session.events
        .where((event) => event.runId == session.activeRunId)
        .toList(growable: false);
    final started = events.where(
      (event) => event.eventName == 'session_started',
    );
    final startData = started.isEmpty
        ? const <String, dynamic>{}
        : started.last.data;
    final partitionEvent = events.lastWhere(
      (event) => event.eventName == 'blackboard_update',
      orElse: () => const PlanningEvent('', ''),
    );
    final partitions = partitionEvent.data['partitions'];
    return Scaffold(
      backgroundColor: TravelColors.canvas,
      appBar: AppBar(
        backgroundColor: TravelColors.canvas,
        title: const Text(
          'AIOS 调度',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: TravelColors.primarySoft,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: TravelColors.primary.withValues(alpha: 0.14),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (session.status == SessionStatus.planning)
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: TravelColors.primary,
                    ),
                  )
                else
                  Icon(
                    session.status == SessionStatus.failed
                        ? Icons.error_outline
                        : Icons.info_outline,
                    color: TravelColors.primary,
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        session.status == SessionStatus.planning
                            ? '正在实时调度'
                            : session.status == SessionStatus.failed
                            ? '本轮未完成'
                            : '等待规划启动',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: TravelColors.primary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '运行模式 ${startData['aios_runtime_mode'] ?? session.telemetry?['aios_runtime_mode'] ?? '等待服务端'} · 执行方式 ${startData['execution_mode'] ?? session.telemetry?['execution_mode'] ?? '—'}',
                        style: const TextStyle(color: TravelColors.inkMuted),
                      ),
                      if (session.telemetry?['total_duration_ms'] != null)
                        Text(
                          '耗时 ${session.telemetry!['total_duration_ms']} ms · 缓存命中 ${session.telemetry?['cache_hits'] ?? 0}',
                          style: const TextStyle(color: TravelColors.inkMuted),
                        ),
                      if (session.errorMessage != null)
                        Text(
                          session.errorMessage!,
                          style: const TextStyle(color: TravelColors.danger),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            '实时事件',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: TravelColors.ink,
            ),
          ),
          const SizedBox(height: 8),
          if (events.isEmpty)
            const Text(
              '等待规划事件…',
              style: TextStyle(color: TravelColors.inkMuted),
            )
          else
            for (final event in events) _LivePlanningEvent(event: event),
          if (partitions is List && partitions.isNotEmpty) ...[
            const SizedBox(height: 18),
            const Text(
              '黑板分区',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: TravelColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            for (final value in partitions.whereType<Map>())
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(value['name']?.toString() ?? '分区'),
                subtitle: Text(
                  '${value['state'] ?? 'unknown'} · ${value['item_count'] ?? 0} 项',
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _LivePlanningEvent extends StatelessWidget {
  const _LivePlanningEvent({required this.event});

  final PlanningEvent event;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: const Icon(Icons.bolt_outlined, color: TravelColors.primary),
    title: Text(event.title),
    subtitle: Text(event.detail),
  );
}

class _ItineraryTab extends StatelessWidget {
  const _ItineraryTab({
    required this.itinerary,
    required this.selectedDay,
    required this.onSelectDay,
    required this.onFocusActivity,
  });

  final PrototypeItinerary itinerary;
  final int selectedDay;
  final ValueChanged<int> onSelectDay;
  final void Function(int day, PrototypeActivity activity) onFocusActivity;

  @override
  Widget build(BuildContext context) {
    final day = itinerary.days[selectedDay - 1];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '行程安排',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: TravelColors.primary,
            ),
          ),
          const SizedBox(height: 8),
          _RouteHeader(itinerary: itinerary),
          const SizedBox(height: 8),
          _DaySelectorStrip(
            dayCount: itinerary.days.length,
            selectedDay: selectedDay,
            onSelectDay: onSelectDay,
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 28),
              children: [
                Text(
                  '第 ${day.index} 天 · ${day.city}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: TravelColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${day.dateLabel}  ·  ${day.theme}  ·  ${day.weather}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: TravelColors.inkMuted,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                for (var index = 0; index < day.activities.length; index++)
                  _ActivityCard(
                    activity: day.activities[index],
                    isLast: index == day.activities.length - 1,
                    onOpenMap: () =>
                        onFocusActivity(day.index, day.activities[index]),
                  ),
                const SizedBox(height: 10),
                _BudgetCard(itinerary: itinerary),
                if (itinerary.sources.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _SourcesCard(sources: itinerary.sources),
                ],
                const SizedBox(height: 10),
                _NoticeCard(notices: itinerary.notices),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RouteHeader extends StatelessWidget {
  const _RouteHeader({required this.itinerary});

  final PrototypeItinerary itinerary;

  @override
  Widget build(BuildContext context) {
    final ratio = itinerary.totalBudgetCny > 0
        ? (itinerary.estimatedTotalCny / itinerary.totalBudgetCny)
              .clamp(0.0, 1.0)
              .toDouble()
        : 0.0;
    final overdraft =
        itinerary.totalBudgetCny > 0 &&
        itinerary.estimatedTotalCny > itinerary.totalBudgetCny;
    final barColor = overdraft
        ? const Color(0xFFF29B8C)
        : ratio > 0.88
        ? const Color(0xFFF4C983)
        : const Color(0xFF9FD3B2);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: TravelColors.primary,
        borderRadius: BorderRadius.circular(18),
        boxShadow: TravelColors.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  itinerary.route,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    height: 1.2,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  '${itinerary.days.length} 天行程',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Row(
            children: [
              Expanded(
                child: Text(
                  '${itinerary.days.length} 天  ·  ¥${itinerary.estimatedTotalCny.toStringAsFixed(0)} / ¥${itinerary.totalBudgetCny.toStringAsFixed(0)}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                overdraft ? '超出预算' : '预算内',
                style: TextStyle(
                  color: barColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 4,
              backgroundColor: Colors.white.withValues(alpha: 0.16),
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _SourcesCard extends StatelessWidget {
  const _SourcesCard({required this.sources});

  final List<PrototypeSource> sources;

  @override
  Widget build(BuildContext context) {
    return _SurfaceCard(
      title: '信息来源',
      icon: Icons.verified_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final source in sources)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: TravelColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  [
                    source.title,
                    source.provider,
                  ].where((value) => value.isNotEmpty).join(' · '),
                  style: const TextStyle(
                    color: TravelColors.inkMuted,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ActivityCategory {
  const _ActivityCategory(this.label, this.icon, this.color);

  final String label;
  final IconData icon;
  final Color color;

  static _ActivityCategory infer(PrototypeActivity activity) {
    final text = '${activity.title} ${activity.details}';
    if (text.contains('高铁') ||
        text.contains('航班') ||
        text.contains('飞机') ||
        text.contains('直达') ||
        text.contains('车站') ||
        text.contains('通勤')) {
      return const _ActivityCategory(
        '交通',
        Icons.train_outlined,
        TravelColors.transport,
      );
    }
    if (text.contains('酒店') ||
        text.contains('民宿') ||
        text.contains('入住') ||
        text.contains('住宿')) {
      return const _ActivityCategory(
        '住宿',
        Icons.hotel_outlined,
        TravelColors.stay,
      );
    }
    if (text.contains('餐') ||
        text.contains('食') ||
        text.contains('斋') ||
        text.contains('菜') ||
        text.contains('面') ||
        text.contains('火锅') ||
        text.contains('小吃') ||
        text.contains('烤鸭')) {
      return const _ActivityCategory(
        '餐饮',
        Icons.restaurant_outlined,
        TravelColors.dining,
      );
    }
    return const _ActivityCategory(
      '景点',
      Icons.place_outlined,
      TravelColors.attraction,
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    required this.activity,
    required this.onOpenMap,
    required this.isLast,
  });

  final PrototypeActivity activity;
  final VoidCallback onOpenMap;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final category = _ActivityCategory.infer(activity);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 18,
            child: Column(
              children: [
                const SizedBox(height: 14),
                Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    color: category.color,
                    shape: BoxShape.circle,
                    border: Border.all(color: TravelColors.canvas, width: 2),
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.only(top: 4),
                      color: TravelColors.border,
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 24),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 11, 14, 4),
              decoration: TravelColors.cardDecoration(radius: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: TravelColors.surfaceMuted,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          activity.time,
                          style: const TextStyle(
                            fontSize: 12,
                            color: TravelColors.primary,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: category.color.withValues(alpha: 0.11),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              category.icon,
                              size: 13,
                              color: category.color,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              category.label,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: category.color,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: TravelColors.primarySoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '约 ¥${activity.costCny.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: TravelColors.primaryText,
                            fontWeight: FontWeight.w700,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    activity.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15.5,
                      color: TravelColors.ink,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    activity.details,
                    style: const TextStyle(
                      fontSize: 13,
                      color: TravelColors.inkMuted,
                      height: 1.4,
                    ),
                  ),
                  if (activity.note.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Material(
                      color: Colors.transparent,
                      child: Theme(
                        data: Theme.of(
                          context,
                        ).copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          childrenPadding: const EdgeInsets.only(bottom: 4),
                          visualDensity: VisualDensity.compact,
                          title: const Text(
                            '行前提示',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: TravelColors.inkMuted,
                            ),
                          ),
                          children: [
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                activity.note,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: TravelColors.inkMuted,
                                  height: 1.45,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: onOpenMap,
                      icon: const Icon(Icons.location_on_outlined, size: 17),
                      label: const Text(
                        '地图查看',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: TravelColors.primary,
                        minimumSize: const Size(48, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                    ),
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

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({required this.itinerary});

  final PrototypeItinerary itinerary;

  @override
  Widget build(BuildContext context) {
    return _SurfaceCard(
      title: '预算分项',
      icon: Icons.account_balance_wallet_outlined,
      child: Column(
        children: [
          for (final entry in itinerary.budgetBreakdown.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      entry.key,
                      style: const TextStyle(color: TravelColors.inkMuted),
                    ),
                  ),
                  Text(
                    '¥${entry.value.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: TravelColors.ink,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          const Divider(height: 18),
          Row(
            children: [
              const Expanded(
                child: Text(
                  '预计总额',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: TravelColors.ink,
                  ),
                ),
              ),
              Text(
                '¥${itinerary.estimatedTotalCny.toStringAsFixed(0)}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: TravelColors.primary,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.notices});

  final List<String> notices;

  @override
  Widget build(BuildContext context) => _SurfaceCard(
    title: '出行提醒',
    icon: Icons.info_outline_rounded,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final notice in notices)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              '•  $notice',
              style: const TextStyle(height: 1.5, color: TravelColors.inkMuted),
            ),
          ),
      ],
    ),
  );
}

class _SurfaceCard extends StatelessWidget {
  const _SurfaceCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: TravelColors.cardDecoration(radius: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: TravelColors.primary, size: 19),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15.5,
                  color: TravelColors.ink,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );
}

class _PrototypeMapTab extends StatefulWidget {
  const _PrototypeMapTab({
    required this.itinerary,
    required this.selectedDay,
    required this.focusedActivity,
    required this.mapTileConfig,
    required this.onSelectDay,
    required this.onFocusActivity,
  });

  final PrototypeItinerary itinerary;
  final int selectedDay;
  final PrototypeActivity? focusedActivity;
  final MapTileConfig mapTileConfig;
  final ValueChanged<int> onSelectDay;
  final ValueChanged<PrototypeActivity> onFocusActivity;

  @override
  State<_PrototypeMapTab> createState() => _PrototypeMapTabState();
}

class _PrototypeMapTabState extends State<_PrototypeMapTab> {
  // A device request can hang without producing a tile error callback.
  static const _tileLoadTimeout = Duration(seconds: 12);
  static const _tileCacheLimitBytes = 256 * 1024 * 1024;

  final _mapController = MapController();
  bool _mapReady = false;
  bool _tileFailed = false;
  bool _tileLoaded = false;
  Timer? _tileLoadTimer;

  PrototypeActivity? get _selectedActivity {
    final activities = widget.itinerary.days[widget.selectedDay - 1].activities;
    if (activities.isEmpty) return null;
    return activities.contains(widget.focusedActivity)
        ? widget.focusedActivity
        : activities.first;
  }

  @override
  void didUpdateWidget(covariant _PrototypeMapTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedDay != widget.selectedDay ||
        oldWidget.focusedActivity != widget.focusedActivity) {
      _tileLoadTimer?.cancel();
      _tileLoaded = false;
      _tileFailed = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _moveToSelection();
        _startTileLoadTimer();
      });
    }
  }

  @override
  void dispose() {
    _tileLoadTimer?.cancel();
    super.dispose();
  }

  void _moveToSelection() {
    if (!_mapReady) return;
    final activity = _selectedActivity;
    if (activity == null) return;
    _mapController.move(LatLng(activity.latitude, activity.longitude), 14);
  }

  void _startTileLoadTimer() {
    if (!_mapReady || _tileLoaded) return;
    _tileLoadTimer?.cancel();
    _tileLoadTimer = Timer(_tileLoadTimeout, () {
      if (mounted && !_tileLoaded && !_tileFailed) {
        setState(() => _tileFailed = true);
      }
    });
  }

  void _onTileLoaded(TileImage tile) {
    if (tile.loadError || tile.imageInfo == null) return;
    _tileLoaded = true;
    _tileLoadTimer?.cancel();
    if (_tileFailed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _tileFailed) setState(() => _tileFailed = false);
      });
    }
  }

  void _onTileError() {
    _tileLoadTimer?.cancel();
    if (mounted && !_tileFailed) setState(() => _tileFailed = true);
  }

  @override
  Widget build(BuildContext context) {
    final day = widget.itinerary.days[widget.selectedDay - 1];
    final focused = _selectedActivity;
    final points = day.activities
        .map((activity) => LatLng(activity.latitude, activity.longitude))
        .toList(growable: false);
    final tileConfig = widget.mapTileConfig;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          '路线地图 · ${day.city}',
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: TravelColors.primary,
          ),
        ),
        const SizedBox(height: 12),
        _DaySelectorStrip(
          dayCount: widget.itinerary.days.length,
          selectedDay: widget.selectedDay,
          onSelectDay: widget.onSelectDay,
        ),
        const SizedBox(height: 12),
        DecoratedBox(
          decoration: TravelColors.cardDecoration(radius: 20),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
            height: 320,
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: focused == null
                        ? const LatLng(39.9, 116.4)
                        : LatLng(focused.latitude, focused.longitude),
                    initialZoom: 13,
                    onMapReady: () {
                      _mapReady = true;
                      _moveToSelection();
                      _startTileLoadTimer();
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: tileConfig.urlTemplate,
                      userAgentPackageName: 'dev.know4fun.travelnavigator',
                      tileProvider: NetworkTileProvider(
                        cachingProvider:
                            BuiltInMapCachingProvider.getOrCreateInstance(
                              maxCacheSize: _tileCacheLimitBytes,
                            ),
                        headers: {
                          'User-Agent':
                              'Travel Navigator/0.1.0 (+https://github.com/Know4Fun/travel-navigator-mobile)',
                        },
                      ),
                      tileBuilder: (context, tile, image) {
                        _onTileLoaded(image);
                        return tile;
                      },
                      maxNativeZoom: 19,
                      errorTileCallback: (_, _, _) {
                        _onTileError();
                      },
                    ),
                    if (points.length > 1)
                      PolylineLayer(
                        polylines: [
                          Polyline(
                            points: points,
                            color: TravelColors.primary,
                            strokeWidth: 4,
                          ),
                        ],
                      ),
                    MarkerLayer(
                      markers: [
                        for (var i = 0; i < day.activities.length; i++)
                          Marker(
                            point: points[i],
                            width: 140,
                            height: 92,
                            alignment: Alignment.topCenter,
                            child: _MapMarker(
                              number: '${i + 1}',
                              label: day.activities[i].title,
                              selected: focused == day.activities[i],
                              onTap: () =>
                                  widget.onFocusActivity(day.activities[i]),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                Positioned(
                  right: 8,
                  bottom: 8,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      child: Text(
                        tileConfig.attribution,
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          ),
        ),
        if (_tileFailed)
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: TravelColors.warningBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: TravelColors.warningBorder),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: TravelColors.warningInk,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '地图底图暂时无法加载，行程安排和地点列表仍可使用。',
                    style: TextStyle(
                      color: TravelColors.warningInk,
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 14),
        if (focused != null)
          _SurfaceCard(
            title: focused.title,
            icon: Icons.location_on_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: TravelColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        focused.time,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: TravelColors.primary,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: TravelColors.primarySoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '约 ¥${focused.costCny.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: TravelColors.primaryText,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  focused.details,
                  style: const TextStyle(
                    height: 1.5,
                    color: TravelColors.ink,
                    fontSize: 13.5,
                  ),
                ),
                if (focused.note.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    focused.note,
                    style: const TextStyle(
                      height: 1.45,
                      color: TravelColors.inkMuted,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
        for (var index = 0; index < day.activities.length; index++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: TravelColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: focused == day.activities[index]
                      ? TravelColors.primary.withValues(alpha: 0.4)
                      : TravelColors.border,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
              onTap: () => widget.onFocusActivity(day.activities[index]),
              leading: CircleAvatar(
                radius: 16,
                backgroundColor: focused == day.activities[index]
                    ? TravelColors.primary
                    : TravelColors.primarySoft,
                child: Text(
                  '${index + 1}',
                  style: TextStyle(
                    color: focused == day.activities[index]
                        ? Colors.white
                        : TravelColors.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
              title: Text(
                day.activities[index].title,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14.5,
                ),
              ),
              subtitle: Text(
                '${day.activities[index].time} · ${day.city}',
                style: const TextStyle(
                  fontSize: 12,
                  color: TravelColors.inkMuted,
                ),
              ),
              trailing: const Icon(
                Icons.near_me_outlined,
                color: TravelColors.primary,
                size: 20,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MapMarker extends StatelessWidget {
  const _MapMarker({
    required this.number,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String number;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '地图标记 $number：$label',
    child: GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: selected ? 38 : 32,
            height: selected ? 38 : 32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? TravelColors.dining : TravelColors.primary,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: TravelColors.cardShadow,
            ),
            child: Text(
              number,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                height: 1.0,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: TravelColors.border),
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                height: 1.15,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _AiosTab extends StatelessWidget {
  const _AiosTab({
    required this.session,
    required this.onRunBenchmark,
    required this.benchmarkRunning,
  });

  final PrototypeSession session;
  final Future<void> Function()? onRunBenchmark;
  final bool benchmarkRunning;

  @override
  Widget build(BuildContext context) {
    final telemetry = session.telemetry;
    final isFixture = session.id.startsWith('sample-');
    final partitions = (telemetry?['partitions'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((value) => Map<String, dynamic>.from(value))
        .toList(growable: false);
    final agentMetrics =
        (telemetry?['agent_metrics'] as List<dynamic>? ?? const [])
            .whereType<Map>()
            .map((value) => Map<String, dynamic>.from(value))
            .toList(growable: false);
    final tickets =
        (telemetry?['conflict_tickets'] as List<dynamic>? ?? const [])
            .whereType<Map>()
            .map((value) => Map<String, dynamic>.from(value))
            .toList(growable: false);
    final totalDuration = (telemetry?['total_duration_ms'] as num?)?.toDouble();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          '调度遥测',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: TravelColors.primary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          isFixture ? '本地原型样例数据' : '当前规划返回的调度数据',
          style: const TextStyle(fontSize: 12.5, color: TravelColors.inkMuted),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                label: '运行模式',
                value:
                    telemetry?['aios_runtime_mode']?.toString() ??
                    (isFixture ? 'mock' : '等待数据'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MetricCard(
                label: '缓存命中',
                value:
                    telemetry?['cache_hits']?.toString() ??
                    (isFixture ? '2' : '—'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _MetricCard(
                label: '协商轮次',
                value:
                    telemetry?['negotiation_rounds']?.toString() ??
                    (isFixture ? '1' : '—'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MetricCard(
                label: '执行耗时',
                value: totalDuration == null
                    ? (isFixture ? '3.2 秒' : '—')
                    : '${(totalDuration / 1000).toStringAsFixed(1)} 秒',
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _TelemetrySection(
          title: '黑板分区',
          children: partitions.isEmpty
              ? isFixture
                    ? const [
                        _PartitionRow(
                          name: 'attractions',
                          state: 'cached',
                          records: '12 条',
                        ),
                        _PartitionRow(
                          name: 'dining',
                          state: 'fresh',
                          records: '8 条',
                        ),
                        _PartitionRow(
                          name: 'stays',
                          state: 'cached',
                          records: '5 条',
                        ),
                        _PartitionRow(
                          name: 'transport',
                          state: 'fresh',
                          records: '4 条',
                        ),
                      ]
                    : const [ListTile(title: Text('等待后端黑板分区数据'))]
              : [
                  for (final partition in partitions)
                    _PartitionRow(
                      name: partition['name']?.toString() ?? 'unknown',
                      state: partition['state']?.toString() ?? 'empty',
                      records: '${partition['item_count'] ?? 0} 条',
                    ),
                ],
        ),
        const SizedBox(height: 12),
        _TelemetrySection(
          title: 'Agent 调度时间线',
          children: [
            if (session.events.isEmpty) const ListTile(title: Text('等待调度事件')),
            for (final event in session.events)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.check_circle_outline,
                  color: TravelColors.primary,
                  size: 19,
                ),
                title: Text(event.title),
                subtitle: Text(
                  event.detail,
                  style: const TextStyle(color: TravelColors.inkMuted),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _TelemetrySection(
          title: '冲突工单',
          children: tickets.isEmpty
              ? const [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.task_alt, color: TravelColors.primary),
                    title: Text('当前没有待处理冲突'),
                  ),
                ]
              : [
                  for (final ticket in tickets)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        ticket['resolved'] == true
                            ? Icons.task_alt
                            : Icons.warning_amber_rounded,
                        color: ticket['severity'] == 'hard'
                            ? TravelColors.danger
                            : TravelColors.warningInk,
                      ),
                      title: Text(ticket['reason']?.toString() ?? '冲突工单'),
                      subtitle: Text(
                        '${ticket['source_agent'] ?? ''} → ${ticket['target_agent'] ?? ''}',
                      ),
                    ),
                ],
        ),
        const SizedBox(height: 12),
        _TelemetrySection(
          title: '串并行基准',
          children: [
            if (onRunBenchmark != null)
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.tonalIcon(
                  onPressed: benchmarkRunning ? null : onRunBenchmark,
                  icon: benchmarkRunning
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.speed_rounded),
                  label: Text(benchmarkRunning ? '对比中…' : '运行串并行对比'),
                ),
              ),
            if (session.benchmark case final benchmark?) ...[
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('并行模式'),
                trailing: Text(
                  '${benchmark['concurrent_total_ms']} ms',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('串行模式'),
                trailing: Text(
                  '${benchmark['serial_total_ms']} ms',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('耗时缩减'),
                trailing: Text(
                  '${benchmark['time_reduction_pct']}%',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: TravelColors.primary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ] else if (isFixture) ...[
              const ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('并行模式'),
                trailing: Text('3.2 秒'),
              ),
              const ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('串行模式'),
                trailing: Text('5.6 秒'),
              ),
              const ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('耗时缩减'),
                trailing: Text('42.9%'),
              ),
            ] else
              const ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('运行基准后显示串行与并行数据'),
              ),
          ],
        ),
        if (agentMetrics.isNotEmpty) ...[
          const SizedBox(height: 12),
          _TelemetrySection(
            title: 'Agent 运行指标',
            children: [
              for (final metric in agentMetrics)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(metric['agent_name']?.toString() ?? 'Agent'),
                  subtitle: Text(
                    '${metric['status'] ?? ''} · ${metric['model_used'] ?? ''}',
                    style: const TextStyle(color: TravelColors.inkMuted),
                  ),
                  trailing: Text(
                    '${metric['duration_ms'] ?? 0} ms',
                    style: const TextStyle(
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: TravelColors.cardDecoration(radius: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: TravelColors.inkMuted,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: TravelColors.primary,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
}

class _TelemetrySection extends StatelessWidget {
  const _TelemetrySection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
    decoration: TravelColors.cardDecoration(radius: 16),
    child: Material(
      type: MaterialType.transparency,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 15.5,
              color: TravelColors.primary,
            ),
          ),
          const SizedBox(height: 8),
          ...children,
        ],
      ),
    ),
  );
}

class _PartitionRow extends StatelessWidget {
  const _PartitionRow({
    required this.name,
    required this.state,
    required this.records,
  });

  final String name;
  final String state;
  final String records;

  String get _chineseLabel => switch (name) {
    'constraints' => '约束规格',
    'attractions' => '景点候选',
    'dining' => '餐饮候选',
    'stays' => '住宿候选',
    'transport' => '交通候选',
    'solved_plan' => '求解方案',
    'conflict_tickets' => '冲突工单',
    'critic_verdict' => '体验评审',
    _ => name,
  };

  @override
  Widget build(BuildContext context) {
    final isCached = state == 'cached';
    final isEmpty = state == 'empty';
    final bgColor = isCached
        ? TravelColors.primarySoft
        : isEmpty
        ? TravelColors.canvas
        : TravelColors.surfaceMuted;
    final fgColor = isCached
        ? TravelColors.primary
        : isEmpty
        ? TravelColors.inkMuted
        : TravelColors.ink;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              isCached
                  ? Icons.bolt_rounded
                  : isEmpty
                  ? Icons.remove_rounded
                  : Icons.auto_awesome_outlined,
              size: 16,
              color: fgColor,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _chineseLabel,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: TravelColors.ink,
                  ),
                ),
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: TravelColors.inkMuted,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(12),
              border: isEmpty ? Border.all(color: TravelColors.border) : null,
            ),
            child: Text(
              '$state · $records',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: fgColor,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
