import 'dart:async';

import 'package:flutter/material.dart';

import '../models/travel_request.dart';
import '../services/speech_input.dart';
import '../theme/travel_theme.dart';

class PlanningScreen extends StatefulWidget {
  const PlanningScreen({
    required this.onSubmit,
    this.onOpenHistory,
    this.onLogout,
    this.speechInput,
    super.key,
  });

  final ValueChanged<TravelRequest> onSubmit;
  final VoidCallback? onOpenHistory;
  final VoidCallback? onLogout;
  final SpeechInput? speechInput;

  @override
  State<PlanningScreen> createState() => _PlanningScreenState();
}

class _PlanningScreenState extends State<PlanningScreen>
    with WidgetsBindingObserver, RouteAware {
  final _promptController = TextEditingController();
  final _destinationController = TextEditingController();
  final _daysController = TextEditingController();
  final _budgetController = TextEditingController();
  final _preferencesController = TextEditingController();
  String _executionMode = 'concurrent';
  String? _modelPreset;
  late final SpeechInput _speechInput;
  bool _listening = false;
  ModalRoute<void>? _observedRoute;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _speechInput = widget.speechInput ?? DeviceSpeechInput();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route == _observedRoute) return;
    if (_observedRoute != null) travelRouteObserver.unsubscribe(this);
    _observedRoute = route;
    if (route != null) travelRouteObserver.subscribe(this, route);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    travelRouteObserver.unsubscribe(this);
    if (_listening) unawaited(_speechInput.stop());
    _promptController.dispose();
    _destinationController.dispose();
    _daysController.dispose();
    _budgetController.dispose();
    _preferencesController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _stopListening();
  }

  @override
  void didPushNext() => _stopListening();

  Future<void> _stopListening() async {
    if (!_listening) return;
    await _speechInput.stop();
    if (mounted) setState(() => _listening = false);
  }

  Future<void> _toggleSpeechInput() async {
    if (_listening) {
      await _speechInput.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }

    var errorShown = false;
    final available = await _speechInput.start(
      onText: (text) {
        if (!mounted) return;
        _promptController.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
        setState(() {});
      },
      onError: (_) {
        if (!mounted || errorShown) return;
        errorShown = true;
        setState(() => _listening = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('语音识别不可用，请检查麦克风权限或使用文字输入。')),
        );
      },
      onListening: (listening) {
        if (mounted) setState(() => _listening = listening);
      },
    );
    if (!mounted) return;
    if (!available && !errorShown) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('语音识别不可用，请检查麦克风权限或使用文字输入。')));
      return;
    }
    if (available && !_listening) setState(() => _listening = true);
  }

  void _submit() {
    if (_listening) unawaited(_stopListening());
    final validation = TravelRequest.fromForm(
      prompt: _promptController.text,
      destination: _destinationController.text,
      days: _daysController.text,
      budget: _budgetController.text,
      preferences: _preferencesController.text,
      executionMode: _executionMode,
      modelPreset: _modelPreset,
    );
    if (validation.request == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(validation.errors.values.first)));
      return;
    }
    widget.onSubmit(validation.request!);
  }

  Future<void> _showFilters() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _FiltersSheet(
        destinationController: _destinationController,
        daysController: _daysController,
        budgetController: _budgetController,
        preferencesController: _preferencesController,
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _showSettings() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => _SettingsSheet(
          executionMode: _executionMode,
          modelPreset: _modelPreset,
          onExecutionModeChanged: (value) {
            setSheetState(() => _executionMode = value);
            setState(() => _executionMode = value);
          },
          onModelChanged: (value) {
            setSheetState(() => _modelPreset = value);
            setState(() => _modelPreset = value);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final filtersSelected =
        _destinationController.text.isNotEmpty ||
        _daysController.text.isNotEmpty ||
        _budgetController.text.isNotEmpty ||
        _preferencesController.text.isNotEmpty;

    return Scaffold(
      backgroundColor: TravelColors.canvas,
      appBar: AppBar(
        backgroundColor: TravelColors.canvas,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 20,
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: TravelColors.primarySoft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.explore_rounded,
                color: TravelColors.primary,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '觅途',
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: TravelColors.primary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.2,
                ),
              ),
            ),
          ],
        ),
        actions: [
          if (widget.onLogout != null)
            IconButton(
              tooltip: '退出内测',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: widget.onLogout,
              icon: const Icon(Icons.logout_rounded, semanticLabel: '退出内测'),
            ),
          IconButton(
            tooltip: '查看历史',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: widget.onOpenHistory ?? () {},
            icon: const Icon(Icons.history_rounded, semanticLabel: '查看历史'),
          ),
          IconButton(
            tooltip: '执行设置',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: _showSettings,
            icon: const Icon(Icons.tune_rounded, semanticLabel: '执行设置'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        children: [
          Text(
            '把下一段旅程，交给灵感。',
            style: theme.textTheme.labelLarge?.copyWith(
              color: TravelColors.inkMuted,
              fontWeight: FontWeight.w500,
              letterSpacing: 0.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '这次想去哪儿玩？',
            style: theme.textTheme.headlineMedium?.copyWith(
              color: TravelColors.primary,
              fontWeight: FontWeight.w700,
              height: 1.2,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 14),
          _PromptCard(
            controller: _promptController,
            listening: _listening,
            onToggleSpeech: _toggleSpeechInput,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  '从一个主题开始',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: TravelColors.ink,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '灵感快捷入口',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: TravelColors.inkMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ThemeChip(
                icon: Icons.location_city_rounded,
                label: '城市漫游',
                onTap: () => _applyTheme('来一场城市漫游，探索当地街区、美食和文化。'),
              ),
              _ThemeChip(
                icon: Icons.landscape_rounded,
                label: '自然摄影',
                onTap: () => _applyTheme('安排一趟自然风光与摄影为主的旅行。'),
              ),
              _ThemeChip(
                icon: Icons.restaurant_rounded,
                label: '美食探索',
                onTap: () => _applyTheme('规划一趟以当地特色美食为主的旅行。'),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _FilterCard(
            selected: filtersSelected,
            destination: _destinationController.text,
            days: _daysController.text,
            budget: _budgetController.text,
            onTap: _showFilters,
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: TravelColors.surfaceMuted,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.hub_outlined,
                  size: 16,
                  color: TravelColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '由 AIOS 多智能体协作生成 · 行程可随时继续调整',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: TravelColors.inkMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Tooltip(
            message: '开始规划',
            child: FilledButton.icon(
              key: const ValueKey('submit-planning'),
              onPressed: _submit,
              style: FilledButton.styleFrom(
                backgroundColor: TravelColors.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
              ),
              icon: const Icon(Icons.auto_awesome_rounded, size: 20),
              label: const Text(
                '开始规划',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _applyTheme(String prompt) {
    _promptController.text = prompt;
  }
}

final RouteObserver<ModalRoute<void>> travelRouteObserver =
    RouteObserver<ModalRoute<void>>();

class _PromptCard extends StatelessWidget {
  const _PromptCard({
    required this.controller,
    required this.listening,
    required this.onToggleSpeech,
  });

  final TextEditingController controller;
  final bool listening;
  final VoidCallback onToggleSpeech;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: TravelColors.cardDecoration(radius: 22),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
            child: TextField(
              key: const ValueKey('trip-prompt'),
              controller: controller,
              minLines: 3,
              maxLines: 6,
              textInputAction: TextInputAction.newline,
              style: const TextStyle(
                fontSize: 15,
                height: 1.5,
                color: TravelColors.ink,
              ),
              decoration: const InputDecoration(
                hintText: '例如：上海出发，大同和北京五天，总预算 7500 元……',
                hintStyle: TextStyle(color: TravelColors.inkMuted),
                border: InputBorder.none,
                isDense: true,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(8, 4, 14, 4),
            decoration: const BoxDecoration(
              color: TravelColors.surfaceMuted,
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(21)),
            ),
            child: Row(
              children: [
                IconButton(
                  tooltip: listening ? '停止语音输入' : '语音输入',
                  constraints: const BoxConstraints(
                    minWidth: 48,
                    minHeight: 48,
                  ),
                  onPressed: onToggleSpeech,
                  icon: Icon(
                    listening ? Icons.mic_rounded : Icons.mic_none_rounded,
                    semanticLabel: listening ? '停止语音输入' : '语音输入',
                  ),
                  color: listening ? TravelColors.danger : TravelColors.primary,
                ),
                Expanded(
                  child: Text(
                    listening ? '正在聆听中文语音，说完可先编辑再发送' : '描述你的想法，AI 会帮你完善行程',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: TravelColors.inkMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeChip extends StatelessWidget {
  const _ThemeChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      onPressed: onTap,
      avatar: Icon(icon, size: 17, color: TravelColors.primary),
      label: Text(label),
      backgroundColor: TravelColors.surface,
      side: const BorderSide(color: TravelColors.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      labelStyle: const TextStyle(
        color: TravelColors.primaryText,
        fontWeight: FontWeight.w600,
        fontSize: 13,
      ),
    );
  }
}

class _FilterCard extends StatelessWidget {
  const _FilterCard({
    required this.selected,
    required this.destination,
    required this.days,
    required this.budget,
    required this.onTap,
  });

  final bool selected;
  final String destination;
  final String days;
  final String budget;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final details = <String>[
      if (destination.isNotEmpty) destination,
      if (days.isNotEmpty) '$days 天',
      if (budget.isNotEmpty) '¥$budget',
    ];
    return Tooltip(
      message: '筛选条件',
      child: Material(
        color: TravelColors.surface,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          key: const ValueKey('open-filters'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            constraints: const BoxConstraints(minHeight: 68),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: TravelColors.cardDecoration(
              radius: 18,
              color: Colors.transparent,
              borderColor: selected
                  ? TravelColors.primary.withValues(alpha: 0.35)
                  : TravelColors.border,
            ),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: selected
                        ? TravelColors.primarySoft
                        : TravelColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.tune_rounded,
                    color: TravelColors.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        '筛选条件',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: TravelColors.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        details.isEmpty ? '目的地、天数、预算与偏好' : details.join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: selected
                              ? TravelColors.primaryText
                              : TravelColors.inkMuted,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  const Icon(
                    Icons.check_circle_rounded,
                    color: TravelColors.primary,
                    size: 20,
                  )
                else
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: TravelColors.inkMuted,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FiltersSheet extends StatelessWidget {
  const _FiltersSheet({
    required this.destinationController,
    required this.daysController,
    required this.budgetController,
    required this.preferencesController,
  });

  final TextEditingController destinationController;
  final TextEditingController daysController;
  final TextEditingController budgetController;
  final TextEditingController preferencesController;

  @override
  Widget build(BuildContext context) {
    return _SheetFrame(
      title: '行程筛选',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _InputField(
            label: '目的地',
            hint: '例如：大理',
            keyName: 'trip-destination',
            controller: destinationController,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _InputField(
                  label: '旅行天数（1–14 天）',
                  hint: '5',
                  keyName: 'trip-days',
                  controller: daysController,
                  keyboardType: TextInputType.number,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _InputField(
                  label: '预算（元）',
                  hint: '7500',
                  keyName: 'trip-budget',
                  controller: budgetController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _InputField(
            label: '偏好',
            hint: '自然风光、美食、亲子',
            keyName: 'trip-preferences',
            controller: preferencesController,
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.pop(context),
              style: FilledButton.styleFrom(
                backgroundColor: TravelColors.primary,
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(25),
                ),
              ),
              child: const Text('保存筛选'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsSheet extends StatelessWidget {
  const _SettingsSheet({
    required this.executionMode,
    required this.modelPreset,
    required this.onExecutionModeChanged,
    required this.onModelChanged,
  });

  final String executionMode;
  final String? modelPreset;
  final ValueChanged<String> onExecutionModeChanged;
  final ValueChanged<String?> onModelChanged;

  @override
  Widget build(BuildContext context) {
    return _SheetFrame(
      title: '执行设置',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('执行模式', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(value: 'concurrent', label: Text('并行')),
              ButtonSegment(value: 'serial', label: Text('串行')),
            ],
            selected: {executionMode},
            onSelectionChanged: (values) =>
                onExecutionModeChanged(values.first),
          ),
          const SizedBox(height: 16),
          const Text('模型档位', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          DropdownButtonFormField<String?>(
            initialValue: modelPreset,
            decoration: InputDecoration(
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            items: const [
              DropdownMenuItem<String?>(value: null, child: Text('默认')),
              DropdownMenuItem<String?>(
                value: 'qwen3-edge',
                child: Text('Qwen3 Edge'),
              ),
              DropdownMenuItem<String?>(
                value: 'qwen25-7b',
                child: Text('Qwen 2.5 7B'),
              ),
            ],
            onChanged: onModelChanged,
          ),
        ],
      ),
    );
  }
}

class _InputField extends StatelessWidget {
  const _InputField({
    required this.label,
    required this.hint,
    required this.keyName,
    required this.controller,
    this.keyboardType,
  });

  final String label;
  final String hint;
  final String keyName;
  final TextEditingController controller;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: ValueKey(keyName),
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 13,
        ),
      ),
    );
  }
}

class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        decoration: const BoxDecoration(
          color: TravelColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: TravelColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: TravelColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              child,
            ],
          ),
        ),
      ),
    );
  }
}
