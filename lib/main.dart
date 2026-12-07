import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'controllers/app_controller.dart';
import 'models/travel_request.dart';
import 'screens/conversation_screen.dart';
import 'screens/history_screen.dart';
import 'screens/planning_screen.dart';
import 'network/api_client.dart';
import 'services/secure_token_store.dart';

void main() {
  runApp(const MainApp());
}

class MainApp extends StatefulWidget {
  const MainApp({super.key});

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _tokenStore = SecureTokenStore();
  late final ApiClient? _apiClient;
  late final AppController _controller;
  String? _accessToken;
  bool _ready = false;
  bool _betaAuthRequired = false;
  bool _authorized = false;
  String? _authError;
  String? _bootstrapError;

  static const _apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  @override
  void initState() {
    super.initState();
    final parsedBase = Uri.tryParse(_apiBaseUrl);
    final useApi =
        _apiBaseUrl.isNotEmpty &&
        parsedBase != null &&
        (parsedBase.scheme == 'http' || parsedBase.scheme == 'https') &&
        parsedBase.host.isNotEmpty;
    if (!useApi) {
      _apiClient = null;
      _controller = AppController();
      _ready = true;
      if (kReleaseMode) {
        _bootstrapError = '此正式构建未配置服务地址，请安装团队内测版本。';
      } else {
        _authorized = true;
      }
    } else {
      _apiClient = ApiClient(
        baseUri: parsedBase,
        bearerToken: () => _accessToken,
        onUnauthorized: _handleUnauthorized,
      );
      _controller = AppController(apiClient: _apiClient);
      unawaited(_bootstrapApi());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _apiClient?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const forest = Color(0xFF1F3B2C);
    return MaterialApp(
      title: 'Travel Navigator',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatorKey,
      navigatorObservers: [travelRouteObserver],
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: forest),
        scaffoldBackgroundColor: const Color(0xFFFAF9F5),
        appBarTheme: const AppBarTheme(foregroundColor: forest),
      ),
      home: _home(),
    );
  }

  Widget _home() {
    if (!_ready) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_bootstrapError != null) {
      return Scaffold(
        backgroundColor: const Color(0xFFFAF9F5),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_outlined, size: 36),
                const SizedBox(height: 12),
                Text(_bootstrapError!, textAlign: TextAlign.center),
                if (_apiClient != null) ...[
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _retryBootstrap,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('重新连接'),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }
    if (_betaAuthRequired && !_authorized) {
      return _BetaCodeScreen(error: _authError, onSubmit: _validateBetaCode);
    }
    return PlanningScreen(
      onSubmit: _startPlanning,
      onOpenHistory: _openHistory,
      onLogout: _betaAuthRequired ? _logout : null,
    );
  }

  Future<void> _bootstrapApi() async {
    _bootstrapError = null;
    try {
      final health = await _apiClient!.fetchHealth();
      _betaAuthRequired = health['beta_auth_required'] == true;
      if (!_betaAuthRequired) {
        _authorized = true;
      } else {
        final savedCode = await _tokenStore.read();
        if (savedCode != null && savedCode.isNotEmpty) {
          try {
            await _apiClient.validateCode(savedCode);
            _accessToken = savedCode;
            _authorized = true;
          } on Object {
            await _tokenStore.delete();
          }
        }
      }
    } on Object catch (error) {
      _bootstrapError = '暂时无法连接服务：$error';
    } finally {
      if (mounted) setState(() => _ready = true);
    }
  }

  void _retryBootstrap() {
    setState(() => _ready = false);
    unawaited(_bootstrapApi());
  }

  void _logout() {
    _accessToken = null;
    _controller.clearSessionCache();
    unawaited(_tokenStore.delete());
    setState(() {
      _authorized = false;
      _authError = null;
    });
  }

  Future<bool> _validateBetaCode(String code) async {
    setState(() => _authError = null);
    try {
      await _apiClient!.validateCode(code);
      await _tokenStore.write(code);
      _accessToken = code;
      await _controller.refreshSessions();
      if (mounted) setState(() => _authorized = true);
      return true;
    } on Object catch (error) {
      if (mounted) setState(() => _authError = error.toString());
      return false;
    }
  }

  void _handleUnauthorized() {
    _accessToken = null;
    _controller.clearSessionCache();
    unawaited(_tokenStore.delete());
    if (mounted && _betaAuthRequired) {
      setState(() {
        _authorized = false;
        _authError = '内测码已失效，请重新输入。';
      });
      _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    }
  }

  void _startPlanning(TravelRequest request) {
    _controller.plan(request);
    _navigatorKey.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => ConversationScreen(controller: _controller),
      ),
    );
  }

  void _openHistory() {
    _navigatorKey.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => HistoryScreen(
          controller: _controller,
          onOpenSession: (session) {
            _navigatorKey.currentState!.pushReplacement(
              MaterialPageRoute<void>(
                builder: (_) => ConversationScreen(
                  controller: _controller,
                  sessionId: session.id,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BetaCodeScreen extends StatefulWidget {
  const _BetaCodeScreen({required this.onSubmit, this.error});

  final Future<bool> Function(String code) onSubmit;
  final String? error;

  @override
  State<_BetaCodeScreen> createState() => _BetaCodeScreenState();
}

class _BetaCodeScreenState extends State<_BetaCodeScreen> {
  final _codeController = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final code = _codeController.text.trim();
    if (code.isEmpty || _submitting) return;
    setState(() => _submitting = true);
    try {
      final accepted = await widget.onSubmit(code);
      if (mounted && accepted) _codeController.clear();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF9F5),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFE8E6DC)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.explore_rounded,
                      size: 30,
                      color: Color(0xFF1F3B2C),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Travel Navigator',
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            color: const Color(0xFF1F3B2C),
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 8),
                    const Text('输入个人内测码，查看和续问你的旅行行程。'),
                    const SizedBox(height: 20),
                    TextField(
                      key: const ValueKey('beta-code'),
                      controller: _codeController,
                      obscureText: true,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration: const InputDecoration(
                        labelText: '个人内测码',
                        border: OutlineInputBorder(),
                      ),
                      onSubmitted: (_) => _submit(),
                    ),
                    if (widget.error != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        widget.error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _submitting ? null : _submit,
                        icon: _submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.lock_open_rounded),
                        label: Text(_submitting ? '正在验证…' : '进入内测'),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF1F3B2C),
                          minimumSize: const Size.fromHeight(50),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
