import 'package:flutter/material.dart';

import '../controllers/app_controller.dart';
import '../models/prototype_session.dart';
import '../models/travel_request.dart';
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
          backgroundColor: const Color(0xFFFAF9F5),
          appBar: AppBar(
            backgroundColor: const Color(0xFFFAF9F5),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('旅行规划', style: TextStyle(fontSize: 17)),
                Text(
                  isPlanning ? 'AIOS 正在协作' : '会话 · ${session.destination}',
                  style: const TextStyle(fontSize: 11, color: Colors.black54),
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
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 18),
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
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE8E6DC)),
      ),
      child: const Text('我会先整理目的地和旅行偏好，再为你生成路线。你也可以随时补充要求。'),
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
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
        decoration: BoxDecoration(
          color: isUser ? const Color(0xFF1F3B2C) : Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: isUser ? null : Border.all(color: const Color(0xFFE8E6DC)),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: isUser ? Colors.white : const Color(0xFF252A26),
            height: 1.45,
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
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFEEF3EF),
        borderRadius: BorderRadius.circular(16),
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
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else if (failed)
                const Icon(
                  Icons.error_outline,
                  size: 19,
                  color: Color(0xFF9B3D31),
                )
              else
                const Icon(
                  Icons.check_circle,
                  size: 19,
                  color: Color(0xFF1F3B2C),
                ),
              const SizedBox(width: 9),
              Text(
                isPlanning
                    ? '正在规划'
                    : failed
                    ? '规划未完成'
                    : '规划完成',
                style: const TextStyle(
                  color: Color(0xFF1F3B2C),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (events.isNotEmpty)
            Text(
              events.last.title,
              style: const TextStyle(color: Colors.black54, height: 1.4),
            ),
          if (events.length > 1)
            Material(
              color: const Color(0xFFEEF3EF),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 8),
                title: Text('查看事件记录（${events.length}）'),
                children: [
                  for (final event in events)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.check_circle_outline,
                        size: 18,
                        color: Color(0xFF456D52),
                      ),
                      title: Text(event.title),
                      subtitle: Text(event.detail),
                    ),
                ],
              ),
            ),
          if (errorMessage != null) ...[
            Text(
              errorMessage!,
              style: const TextStyle(color: Color(0xFF8B332A), height: 1.4),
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
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE8E6DC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isPrevious ? '上一版行程仍可查看' : '本次行程摘要',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            itinerary.route,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1F3B2C),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _SummaryPill('${itinerary.days.length} 天'),
              _SummaryPill(
                '约 ¥${itinerary.estimatedTotalCny.toStringAsFixed(0)}',
              ),
              const _SummaryPill('待确认开放时间'),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: Tooltip(
              message: '查看行程',
              child: OutlinedButton.icon(
                onPressed: onOpen,
                icon: const Icon(Icons.map_outlined),
                label: const Text('查看行程'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF1F3B2C),
                  minimumSize: const Size.fromHeight(48),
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
  const _SummaryPill(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Chip(
    label: Text(text),
    backgroundColor: const Color(0xFFF3F2EC),
    side: BorderSide.none,
    visualDensity: VisualDensity.compact,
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
        padding: const EdgeInsets.fromLTRB(14, 9, 14, 12),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE8E6DC))),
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
                  filled: true,
                  fillColor: const Color(0xFFFAF9F5),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(22),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 7),
            IconButton.filled(
              tooltip: '发送追问',
              onPressed: enabled ? onSend : null,
              icon: const Icon(
                Icons.arrow_upward_rounded,
                semanticLabel: '发送追问',
              ),
              style: IconButton.styleFrom(
                backgroundColor: const Color(0xFF1F3B2C),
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
