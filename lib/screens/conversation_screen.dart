import 'package:flutter/material.dart';

import '../controllers/app_controller.dart';
import '../models/prototype_session.dart';
import '../models/travel_request.dart';
import '../theme/travel_theme.dart';
import 'itinerary_screen.dart';

class ConversationScreen extends StatefulWidget {
  const ConversationScreen({
    required this.controller,
    this.sessionId,
    super.key,
  });

  final AppController controller;
  final String? sessionId;

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  final _composer = TextEditingController();
  final _messagesScrollController = ScrollController();

  PrototypeSession? get _session => widget.controller.findSession(
    widget.sessionId ?? widget.controller.activeSession?.id,
  );

  @override
  void dispose() {
    _composer.dispose();
    _messagesScrollController.dispose();
    super.dispose();
  }

  Widget _itineraryPage(PrototypeSession session, {int initialTab = 0}) =>
      AnimatedBuilder(
        animation: widget.controller,
        builder: (_, _) => ItineraryScreen(
          session: session,
          initialTab: initialTab,
          onRunBenchmark: () async {
            final request = session.lastRequest;
            if (request != null) {
              await widget.controller.runBenchmark(request);
            }
          },
        ),
      );

  void _send() {
    final session = _session;
    final validation = TravelRequest.fromForm(prompt: _composer.text);
    if (session == null || validation.request == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('请先写下想调整的内容')));
      return;
    }
    if (session.status == SessionStatus.planning) return;
    final prompt = _composer.text.trim();
    _composer.clear();
    widget.controller.plan(validation.request!, sessionId: session.id);
    FocusScope.of(context).unfocus();
    if (prompt.isNotEmpty) setState(() {});
  }

  void _openItinerary(PrototypeSession session) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => _itineraryPage(session)));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final session = _session;
        if (session == null) {
          return const Scaffold(body: Center(child: Text('行程会话已不存在')));
        }
        final isPlanning = session.status == SessionStatus.planning;
        final itinerary = session.itinerary;
        ConversationMessage? lastUserMessage;
        for (final message in session.messages) {
          if (message.role == 'user') lastUserMessage = message;
        }
        final keepReadingPosition =
            !_messagesScrollController.hasClients ||
            _messagesScrollController.position.maxScrollExtent -
                    _messagesScrollController.position.pixels <=
                120;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted &&
              keepReadingPosition &&
              _messagesScrollController.hasClients) {
            _messagesScrollController.animateTo(
              _messagesScrollController.position.maxScrollExtent,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
            );
          }
        });
        return Scaffold(
          backgroundColor: TravelColors.canvas,
          appBar: AppBar(
            backgroundColor: TravelColors.canvas,
            title: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '旅行规划',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                  ),
                ),
                Text(
                  isPlanning ? 'AIOS 正在协作' : '会话 · ${session.destination}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: TravelColors.inkMuted,
                    height: 1.15,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: '查看 AIOS 调度',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => _itineraryPage(session, initialTab: 2),
                  ),
                ),
                icon: const Icon(
                  Icons.account_tree_outlined,
                  semanticLabel: '查看 AIOS 调度',
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: ListView(
                  controller: _messagesScrollController,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                  children: [
                    for (final message in session.messages) ...[
                      _ChatBubble(
                        text: message.content,
                        isUser: message.role == 'user',
                      ),
                      if (message.role == 'user' &&
                          message == lastUserMessage &&
                          (isPlanning ||
                              session.status == SessionStatus.failed ||
                              session.events.any(
                                (event) => event.runId == message.runId,
                              )))
                        _ProgressCard(
                          events: session.events
                              .where((event) => event.runId == message.runId)
                              .toList(growable: false),
                          status: session.status,
                          errorMessage: session.errorMessage,
                          onRetry: session.lastRequest == null || isPlanning
                              ? null
                              : () => widget.controller.plan(
                                  session.lastRequest!,
                                  sessionId: session.id.startsWith('sample-')
                                      ? null
                                      : session.id,
                                ),
                        ),
                      if (message.role == 'assistant' &&
                          itinerary != null &&
                          message.runId == session.itineraryRunId)
                        _SummaryCard(
                          itinerary: itinerary,
                          isPrevious: session.status != SessionStatus.completed,
                          onOpen: () => _openItinerary(session),
                        ),
                    ],
                    if (session.messages.isEmpty &&
                        session.events.isEmpty &&
                        session.errorMessage == null)
                      const _ConversationIntro(),
                  ],
                ),
              ),
              _Composer(
                controller: _composer,
                enabled: !isPlanning,
                onSend: _send,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ConversationIntro extends StatelessWidget {
  const _ConversationIntro();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 24),
      padding: const EdgeInsets.all(18),
      decoration: TravelColors.cardDecoration(radius: 18),
      child: const Text(
        '我会先整理目的地和旅行偏好，再为你生成路线。你也可以随时补充要求。',
        style: TextStyle(color: TravelColors.ink, height: 1.5),
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.text, required this.isUser});

  final String text;
  final bool isUser;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 320),
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: isUser
            ? const BoxDecoration(
                color: TravelColors.primary,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomLeft: Radius.circular(18),
                  bottomRight: Radius.circular(4),
                ),
              )
            : TravelColors.cardDecoration(radius: 18),
        child: Text(
          text,
          style: TextStyle(
            color: isUser ? Colors.white : TravelColors.ink,
            height: 1.5,
            fontSize: 14.5,
          ),
        ),
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.events,
    required this.status,
    required this.errorMessage,
    required this.onRetry,
  });

  final List<PlanningEvent> events;
  final SessionStatus status;
  final String? errorMessage;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final isPlanning = status == SessionStatus.planning;
    final failed = status == SessionStatus.failed;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: failed ? TravelColors.warningBg : TravelColors.primarySoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: failed
              ? TravelColors.warningBorder
              : TravelColors.primary.withValues(alpha: 0.12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (isPlanning)
                const SizedBox(
                  width: 17,
                  height: 17,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: TravelColors.primary,
                  ),
                )
              else if (failed)
                const Icon(
                  Icons.error_outline_rounded,
                  size: 19,
                  color: TravelColors.danger,
                )
              else
                const Icon(
                  Icons.check_circle_rounded,
                  size: 19,
                  color: TravelColors.primary,
                ),
              const SizedBox(width: 9),
              Text(
                isPlanning
                    ? '正在规划'
                    : failed
                    ? '规划未完成'
                    : '规划完成',
                style: TextStyle(
                  color: failed ? TravelColors.danger : TravelColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (events.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              events.last.title,
              style: const TextStyle(
                color: TravelColors.inkMuted,
                height: 1.4,
                fontSize: 13.5,
              ),
            ),
          ],
          if (events.length > 1)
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
                  title: Text(
                    '查看事件记录（${events.length}）',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: TravelColors.primaryText,
                    ),
                  ),
                  children: [
                    for (final event in events)
                      ListTile(
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.check_circle_outline,
                          size: 16,
                          color: TravelColors.primary,
                        ),
                        title: Text(
                          event.title,
                          style: const TextStyle(fontSize: 13),
                        ),
                        subtitle: Text(
                          event.detail,
                          style: const TextStyle(
                            fontSize: 12,
                            color: TravelColors.inkMuted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          if (errorMessage != null) ...[
            const SizedBox(height: 6),
            Text(
              errorMessage!,
              style: const TextStyle(color: TravelColors.danger, height: 1.4),
            ),
            if (onRetry != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('重新尝试'),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.itinerary,
    required this.onOpen,
    this.isPrevious = false,
  });

  final PrototypeItinerary itinerary;
  final VoidCallback onOpen;
  final bool isPrevious;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: TravelColors.cardDecoration(radius: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.auto_stories_outlined,
                size: 16,
                color: TravelColors.primary,
              ),
              const SizedBox(width: 6),
              Text(
                isPrevious ? '上一版行程仍可查看' : '本次行程摘要',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: TravelColors.inkMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            itinerary.route,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: TravelColors.primary,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _SummaryPill('${itinerary.days.length} 天'),
              _SummaryPill(
                '约 ¥${itinerary.estimatedTotalCny.toStringAsFixed(0)}',
              ),
              const _SummaryPill(
                '待确认开放时间',
                warning: true,
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: Tooltip(
              message: '查看行程',
              child: FilledButton.icon(
                onPressed: onOpen,
                icon: const Icon(Icons.map_outlined, size: 19),
                label: const Text(
                  '查看行程',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: TravelColors.primary,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill(this.text, {this.warning = false});

  final String text;
  final bool warning;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
    decoration: BoxDecoration(
      color: warning ? TravelColors.warningBg : TravelColors.surfaceMuted,
      borderRadius: BorderRadius.circular(18),
      border: warning ? Border.all(color: TravelColors.warningBorder) : null,
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (warning) ...[
          const Icon(
            Icons.info_outline_rounded,
            size: 14,
            color: TravelColors.warningInk,
          ),
          const SizedBox(width: 4),
        ],
        Text(
          text,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: warning ? TravelColors.warningInk : TravelColors.primaryText,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    ),
  );
}

class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.enabled,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool enabled;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        decoration: const BoxDecoration(
          color: TravelColors.surface,
          border: Border(top: BorderSide(color: TravelColors.border)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                key: const ValueKey('conversation-composer'),
                controller: controller,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: enabled ? (_) => onSend() : null,
                decoration: InputDecoration(
                  hintText: enabled ? '继续补充你的想法…' : '正在生成行程…',
                  hintStyle: const TextStyle(color: TravelColors.inkMuted),
                  filled: true,
                  fillColor: TravelColors.canvas,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: const BorderSide(color: TravelColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: const BorderSide(color: TravelColors.border),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: const BorderSide(color: TravelColors.primary),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: '发送追问',
              onPressed: enabled ? onSend : null,
              icon: const Icon(
                Icons.arrow_upward_rounded,
                semanticLabel: '发送追问',
              ),
              style: IconButton.styleFrom(
                backgroundColor: TravelColors.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size(48, 48),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
