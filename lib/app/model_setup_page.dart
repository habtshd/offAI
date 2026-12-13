import 'package:flutter/material.dart';

import '../core/engine/native_ai_engine.dart';
import '../core/models/default_model_setup_service.dart';
import '../features/chat/presentation/chat_page.dart';

class ModelSetupPage extends StatefulWidget {
  const ModelSetupPage({super.key});

  @override
  State<ModelSetupPage> createState() => _ModelSetupPageState();
}

class _ModelSetupPageState extends State<ModelSetupPage> {
  final DefaultModelSetupService _setupService = DefaultModelSetupService();
  NativeAiEngine? _engine;
  String _status = 'Preparing the local AI runtime…';
  String? _error;
  int _received = 0;
  int _total = 0;
  bool _starting = false;
  int _lastProgressUpdate = 0;

  @override
  void initState() {
    super.initState();
    _startSetup();
  }

  Future<void> _startSetup() async {
    if (_starting) return;
    setState(() {
      _starting = true;
      _error = null;
      _status = 'Checking the native runtime…';
      _received = 0;
      _total = 0;
      _lastProgressUpdate = 0;
    });

    try {
      final engine = await _setupService.initialize(
        onProgress: (received, total) {
          if (!mounted) return;
          if (received != total &&
              received - _lastProgressUpdate < 1024 * 1024) {
            return;
          }
          _lastProgressUpdate = received;
          setState(() {
            _received = received;
            _total = total;
            _status = received == total
                ? 'Model verified. Loading into memory…'
                : 'Downloading the AI model…';
          });
        },
      );
      if (!mounted) {
        await engine.dispose();
        return;
      }
      setState(() {
        _engine = engine;
        _status = 'Your AI model is ready.';
        _starting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _status = 'OffAI could not finish setup.';
        _starting = false;
      });
    }
  }

  @override
  void dispose() {
    _engine?.dispose();
    super.dispose();
  }

  String _formatBytes(int bytes) {
    if (bytes <= 0) return '0 MB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(0)} MB';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final progress = _total > 0 ? (_received / _total).clamp(0.0, 1.0) : null;

    if (_engine != null) {
      return const ChatPage(modelLoaded: true);
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.memory_rounded, size: 54, color: colors.primary),
                  const SizedBox(height: 24),
                  Text(
                    'Setting up OffAI',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _status,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 24),
                  if (_starting) ...[
                    LinearProgressIndicator(value: progress),
                    const SizedBox(height: 10),
                    Text(
                      _total > 0
                          ? '${_formatBytes(_received)} / ${_formatBytes(_total)}'
                          : 'Preparing…',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                    ),
                  ],
                  if (_error != null) ...[
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.error),
                    ),
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: _starting ? null : _startSetup,
                      child: const Text('Try again'),
                    ),
                  ],
                  const SizedBox(height: 18),
                  Text(
                    'First setup needs internet and about 1.3 GB of free storage. After installation, the model runs locally.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                          height: 1.5,
                        ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
