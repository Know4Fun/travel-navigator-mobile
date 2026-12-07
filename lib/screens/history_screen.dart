import 'dart:async';

import 'package:flutter/material.dart';

import '../controllers/app_controller.dart';
import '../models/prototype_session.dart';
import '../theme/travel_theme.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    required this.controller,
    required this.onOpenSession,
    super.key,
  });

  final AppController controller;
  final ValueChanged<PrototypeSession> onOpenSession;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    unawaited(widget.controller.refreshSessions());
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _confirmDelete(PrototypeSession session) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除行程'),
        content: Text('确定删除「${session.title}」吗？此操作无法撤销。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: TravelColors.danger,
            ),
            child: const Text('删除行程'),
          ),
        ],
      ),
    );
    if (shouldDelete == true) await widget.controller.deleteSession(session.id);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TravelColors.canvas,
      appBar: AppBar(
        backgroundColor: TravelColors.canvas,
        title: const Text(
          '历史行程',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
            child: TextField(
              key: const ValueKey('history-search'),
              controller: _searchController,
              onChanged: (query) {
                setState(() {});
                unawaited(widget.controller.refreshSessions(query: query));
              },
              decoration: InputDecoration(
                hintText: '搜索标题或目的地',
                hintStyle: const TextStyle(color: TravelColors.inkMuted),
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: TravelColors.inkMuted,
                ),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: '清空关键词',
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                          unawaited(widget.controller.refreshSessions());
                        },
                        icon: const Icon(Icons.close_rounded, size: 18),
                      ),
                filled: true,
                fillColor: TravelColors.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: TravelColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: TravelColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: TravelColors.primary),
                ),
              ),
            ),
          ),
          Expanded(
            child: AnimatedBuilder(
              animation: widget.controller,
              builder: (context, _) {
                final sessions = widget.controller.searchSessions(
                  _searchController.text,
                );
                if (sessions.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: TravelColors.surfaceMuted,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Icon(
                              Icons.travel_explore_outlined,
                              size: 32,
                              color: TravelColors.primary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _searchController.text.isEmpty
                                ? '还没有历史行程'
                                : '没有找到相关行程',
                            style: const TextStyle(
                              color: TravelColors.inkMuted,
                              fontSize: 15,
                            ),
                          ),
                          if (_searchController.text.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            FilledButton.tonalIcon(
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                                unawaited(widget.controller.refreshSessions());
                              },
                              icon: const Icon(Icons.close_rounded, size: 18),
                              label: const Text('清除搜索'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                  itemCount: sessions.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final session = sessions[index];
                    return Container(
                      decoration: TravelColors.cardDecoration(radius: 18),
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () async {
                                try {
                                  final opened = await widget.controller
                                      .openSession(session.id);
                                  widget.onOpenSession(opened);
                                } on Object catch (error) {
                                  if (!context.mounted) return;
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('加载行程失败：$error')),
                                  );
                                }
                              },
                              borderRadius: BorderRadius.circular(18),
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      session.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 16,
                                        color: TravelColors.ink,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      crossAxisAlignment:
                                          WrapCrossAlignment.center,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 9,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: TravelColors.primarySoft,
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.place_outlined,
                                                size: 13,
                                                color: TravelColors.primary,
                                              ),
                                              const SizedBox(width: 3),
                                              Text(
                                                session.destination,
                                                style: const TextStyle(
                                                  color:
                                                      TravelColors.primaryText,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        Text(
                                          _updatedLabel(session.updatedAt),
                                          style: const TextStyle(
                                            color: TravelColors.inkMuted,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: '删除行程',
                            constraints: const BoxConstraints(
                              minWidth: 48,
                              minHeight: 48,
                            ),
                            onPressed: () => _confirmDelete(session),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              semanticLabel: '删除行程',
                            ),
                            color: TravelColors.danger.withValues(alpha: 0.78),
                          ),
                          const SizedBox(width: 4),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  String _updatedLabel(DateTime date) {
    final now = DateTime.now();
    if (now.year == date.year &&
        now.month == date.month &&
        now.day == date.day) {
      return '今天更新';
    }
    return '${date.month}月${date.day}日更新';
  }
}
