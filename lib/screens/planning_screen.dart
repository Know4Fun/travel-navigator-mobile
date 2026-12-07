import 'dart:async';

import 'package:flutter/material.dart';

import '../models/travel_request.dart';
import '../services/speech_input.dart';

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
  static const _forest = Color(0xFF1F3B2C);
  static const _linen = Color(0xFFFAF9F5);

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
      backgroundColor: _linen,
      appBar: AppBar(
        backgroundColor: _linen,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 20,
        title: Row(
          children: [
            const Icon(Icons.explore_rounded, color: _forest, size: 25),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Travel Navigator',
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: _forest,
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
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        children: [
          Text(
            '把下一段旅程，交给灵感。',
            style: theme.textTheme.labelLarge?.copyWith(
              color: _forest.withValues(alpha: 0.72),
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '这次想去哪儿玩？',
            style: theme.textTheme.headlineMedium?.copyWith(
              color: _forest,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 20),
          _PromptCard(
            controller: _promptController,
            listening: _listening,
            onToggleSpeech: _toggleSpeechInput,
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Text(
                '从一个主题开始',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: _forest,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                '灵感快捷入口',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: Colors.black54,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 9,
            runSpacing: 9,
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
          const SizedBox(height: 18),
          _FilterCard(
            selected: filtersSelected,
            destination: _destinationController.text,
            days: _daysController.text,
            budget: _budgetController.text,
            onTap: _showFilters,
          ),
          const SizedBox(height: 18),
          Text(
            '由 AIOS 多智能体协作生成 · 行程可随时继续调整',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: Colors.black54),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
          child: Tooltip(
            message: '开始规划',
            child: FilledButton.icon(
              key: const ValueKey('submit-planning'),
              onPressed: _submit,
              style: FilledButton.styleFrom(
                backgroundColor: _forest,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(54),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(Icons.auto_awesome_rounded),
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
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE8E6DC)),
        borderRadius: BorderRadius.circular(20),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          TextField(
            key: const ValueKey('trip-prompt'),
            controller: controller,
            minLines: 4,
            maxLines: 6,
            textInputAction: TextInputAction.newline,
            decoration: const InputDecoration(
              hintText: '例如：上海出发，大同和北京五天，总预算 7500 元……',
              border: InputBorder.none,
              isDense: true,
            ),
          ),
          const Divider(height: 16, color: Color(0xFFE8E6DC)),
          Row(
            children: [
              IconButton(
                tooltip: listening ? '停止语音输入' : '语音输入',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: onToggleSpeech,
                icon: Icon(
                  listening ? Icons.mic_rounded : Icons.mic_none_rounded,
                  semanticLabel: listening ? '停止语音输入' : '语音输入',
                ),
                color: const Color(0xFF1F3B2C),
              ),
              const Expanded(
                child: Text(
                  '描述你的想法，AI 会帮你完善行程',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ),
            ],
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
      avatar: Icon(icon, size: 18, color: const Color(0xFF1F3B2C)),
      label: Text(label),
      backgroundColor: const Color(0xFFEEF3EF),
      side: BorderSide.none,
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 7),
      labelStyle: const TextStyle(
        color: Color(0xFF1F3B2C),
        fontWeight: FontWeight.w600,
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          key: const ValueKey('open-filters'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFE8E6DC)),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                const Icon(Icons.tune_rounded, color: Color(0xFF1F3B2C)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        '筛选条件',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        details.isEmpty ? '目的地、天数、预算与偏好' : details.join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected)
                  const Icon(
                    Icons.check_circle_rounded,
                    color: Color(0xFF1F3B2C),
                    size: 20,
                  )
                else
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.black45,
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
                backgroundColor: const Color(0xFF1F3B2C),
                minimumSize: const Size.fromHeight(50),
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
          const SizedBox(height: 4),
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
          DropdownButtonFormField<String?>(
            initialValue: modelPreset,
            decoration: const InputDecoration(border: OutlineInputBorder()),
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
          color: Colors.white,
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
                    color: const Color(0xFFD8D5C8),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: const Color(0xFF1F3B2C),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 18),
              child,
            ],
          ),
        ),
      ),
    );
  }
}
