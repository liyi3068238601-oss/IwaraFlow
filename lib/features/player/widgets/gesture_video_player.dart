import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:iwara_flow/core/utils/format_utils.dart';
import 'package:iwara_flow/data/models/video_source.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class _PlayerCore extends ChangeNotifier {
  _PlayerCore({
    required this.title,
    required this.sources,
    required this.mediaHeaders,
    required this.initialQuality,
    required this.initialSpeed,
    this.localFilePath,
    this.onRequestFreshSources,
  }) : _speed = initialSpeed;

  final String title;
  List<VideoSource> sources;
  final Map<String, String> mediaHeaders;
  final String initialQuality;
  final double initialSpeed;
  final String? localFilePath;
  final Future<List<VideoSource>> Function()? onRequestFreshSources;

  VideoPlayerController? _controller;
  int _selectedSourceIndex = 0;
  double _speed;
  double _volume = 1.0;
  double _brightness = 1.0;
  bool _isLocked = false;
  bool _isInitializing = true;
  String? _error;
  bool _disposed = false;

  VideoPlayerController? get controller => _controller;
  int get selectedSourceIndex => _selectedSourceIndex;
  double get speed => _speed;
  double get volume => _volume;
  double get brightness => _brightness;
  bool get isLocked => _isLocked;
  bool get isInitializing => _isInitializing;
  String? get error => _error;
  bool get isLocal => localFilePath != null && localFilePath!.isNotEmpty;

  VideoSource? get currentSource {
    if (sources.isEmpty) return null;
    if (_selectedSourceIndex < 0 || _selectedSourceIndex >= sources.length) {
      return sources.first;
    }
    return sources[_selectedSourceIndex];
  }

  Future<void> init() async {
    if (isLocal) {
      await _initializeFile(localFilePath!);
      return;
    }
    if (sources.isEmpty) {
      _isInitializing = false;
      _error = '未找到可播放的视频源';
      notifyListeners();
      return;
    }

    final idx = sources.indexWhere(
      (s) => s.name.toLowerCase() == initialQuality.toLowerCase(),
    );
    _selectedSourceIndex = idx >= 0 ? idx : 0;
    await _initializeNetwork(sources[_selectedSourceIndex].preferredPlayUrl);
  }

  Future<void> _initializeFile(String path) async {
    _isInitializing = true;
    _error = null;
    notifyListeners();

    final file = File(path);
    if (!await file.exists()) {
      _isInitializing = false;
      _error = '本地视频文件不存在：$path';
      notifyListeners();
      return;
    }

    final ctrl = VideoPlayerController.file(file);
    await _attachController(ctrl, autoPlay: true);
  }

  Future<void> _initializeNetwork(
    String url, {
    Duration? seekTo,
    bool autoPlay = true,
  }) async {
    _isInitializing = true;
    _error = null;
    notifyListeners();

    final uri = Uri.tryParse(url);
    if (uri == null || url.isEmpty) {
      _isInitializing = false;
      _error = '视频播放地址无效';
      notifyListeners();
      return;
    }

    final ctrl = VideoPlayerController.networkUrl(
      uri,
      httpHeaders: mediaHeaders,
    );
    await _attachController(ctrl, seekTo: seekTo, autoPlay: autoPlay);
  }

  Future<void> _attachController(
    VideoPlayerController ctrl, {
    Duration? seekTo,
    bool autoPlay = true,
  }) async {
    final previous = _controller;
    try {
      await ctrl.initialize();
      if (_disposed) {
        await ctrl.dispose();
        return;
      }
      await ctrl.setVolume(_volume);
      await ctrl.setPlaybackSpeed(_speed);
      if (seekTo != null && seekTo > Duration.zero) {
        await ctrl.seekTo(seekTo);
      }
      if (autoPlay) {
        await ctrl.play();
        unawaited(WakelockPlus.enable());
      }

      _controller = ctrl;
      _isInitializing = false;
      _error = null;
      notifyListeners();

      if (previous != null) {
        Future<void>.delayed(const Duration(milliseconds: 120), () {
          previous.dispose();
        });
      }
    } catch (e) {
      await ctrl.dispose();
      if (_disposed) return;
      _isInitializing = false;
      _error = '视频加载失败：$e';
      notifyListeners();
    }
  }

  Future<void> retry() async {
    if (isLocal) {
      await _initializeFile(localFilePath!);
      return;
    }
    if (onRequestFreshSources != null) {
      try {
        _isInitializing = true;
        _error = null;
        notifyListeners();
        final fresh = await onRequestFreshSources!();
        if (_disposed) return;
        if (fresh.isNotEmpty) {
          sources = fresh;
          if (_selectedSourceIndex >= sources.length) {
            _selectedSourceIndex = 0;
          }
        }
      } catch (e) {
        _isInitializing = false;
        _error = '刷新视频直链失败：$e';
        notifyListeners();
        return;
      }
    }
    final src = currentSource;
    if (src == null) {
      _isInitializing = false;
      _error = '无可用清晰度';
      notifyListeners();
      return;
    }
    await _initializeNetwork(
      src.preferredPlayUrl,
      seekTo: _controller?.value.position,
      autoPlay: true,
    );
  }

  Future<void> switchQuality(int index) async {
    if (index < 0 || index >= sources.length || index == _selectedSourceIndex) {
      return;
    }
    final currentPos = _controller?.value.position;
    final wasPlaying = _controller?.value.isPlaying ?? true;
    _selectedSourceIndex = index;
    await _initializeNetwork(
      sources[index].preferredPlayUrl,
      seekTo: currentPos,
      autoPlay: wasPlaying,
    );
  }

  Future<void> togglePlayPause() async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    if (ctrl.value.isPlaying) {
      await ctrl.pause();
      unawaited(WakelockPlus.disable());
    } else {
      await ctrl.play();
      unawaited(WakelockPlus.enable());
    }
    notifyListeners();
  }

  Future<void> seekRelative(Duration delta) async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    final duration = ctrl.value.duration;
    var target = ctrl.value.position + delta;
    if (target < Duration.zero) target = Duration.zero;
    if (target > duration) target = duration;
    await ctrl.seekTo(target);
  }

  Future<void> seekTo(Duration position) async {
    final ctrl = _controller;
    if (ctrl == null || !ctrl.value.isInitialized) return;
    final duration = ctrl.value.duration;
    var clamped = position;
    if (clamped < Duration.zero) clamped = Duration.zero;
    if (clamped > duration) clamped = duration;
    await ctrl.seekTo(clamped);
  }

  Future<void> setSpeed(double value) async {
    _speed = value.clamp(0.5, 3.0);
    await _controller?.setPlaybackSpeed(_speed);
    notifyListeners();
  }

  Future<void> setVolume(double value) async {
    _volume = value.clamp(0.0, 1.0);
    await _controller?.setVolume(_volume);
    notifyListeners();
  }

  void setBrightness(double value) {
    _brightness = value.clamp(0.15, 1.0);
    notifyListeners();
  }

  void toggleLock() {
    _isLocked = !_isLocked;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(WakelockPlus.disable());
    _controller?.dispose();
    super.dispose();
  }
}

/// 手势增强播放器：支持双击快进/退、长按 2x 倍速、左右滑动进度、上下滑动亮度/音量、清晰度切换与横屏全屏。
class GestureVideoPlayer extends StatefulWidget {
  const GestureVideoPlayer({
    super.key,
    required this.title,
    this.sources = const <VideoSource>[],
    this.mediaHeaders = const <String, String>{},
    this.initialQuality = 'Source',
    this.initialSpeed = 1.0,
    this.localFilePath,
    this.onRequestFreshSources,
  })  : _externalCore = null,
        isFullscreen = false;

  const GestureVideoPlayer._fullscreen({
    required _PlayerCore core,
  })  : _externalCore = core,
        title = '',
        sources = const <VideoSource>[],
        mediaHeaders = const <String, String>{},
        initialQuality = 'Source',
        initialSpeed = 1.0,
        localFilePath = null,
        onRequestFreshSources = null,
        isFullscreen = true;

  final String title;
  final List<VideoSource> sources;
  final Map<String, String> mediaHeaders;
  final String initialQuality;
  final double initialSpeed;
  final String? localFilePath;
  final Future<List<VideoSource>> Function()? onRequestFreshSources;
  final _PlayerCore? _externalCore;
  final bool isFullscreen;

  @override
  State<GestureVideoPlayer> createState() => _GestureVideoPlayerState();
}

enum _DragMode { none, seek, brightness, volume }

class _GestureVideoPlayerState extends State<GestureVideoPlayer> {
  late final _PlayerCore _core;
  bool _ownsCore = false;

  bool _showControls = true;
  Timer? _hideTimer;

  // 手势状态反馈
  Offset? _lastDoubleTapPosition;
  String? _transientHint;
  Timer? _hintTimer;
  bool _isLongPressBoosting = false;
  double _speedBeforeBoost = 1.0;

  _DragMode _dragMode = _DragMode.none;
  double _dragStartValue = 0;
  Duration _seekDragStartPos = Duration.zero;
  Duration? _seekDragTargetPos;

  @override
  void initState() {
    super.initState();
    if (widget._externalCore != null) {
      _core = widget._externalCore!;
      _ownsCore = false;
    } else {
      _core = _PlayerCore(
        title: widget.title,
        sources: widget.sources,
        mediaHeaders: widget.mediaHeaders,
        initialQuality: widget.initialQuality,
        initialSpeed: widget.initialSpeed,
        localFilePath: widget.localFilePath,
        onRequestFreshSources: widget.onRequestFreshSources,
      );
      _ownsCore = true;
      _core.init();
    }
    _core.addListener(_onCoreChanged);
    _restartHideTimer();
  }

  @override
  void didUpdateWidget(covariant GestureVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_ownsCore &&
        widget.sources.isNotEmpty &&
        oldWidget.sources != widget.sources) {
      _core.sources = widget.sources;
      if (_core.controller == null) {
        _core.init();
      }
    }
  }

  void _onCoreChanged() {
    if (mounted) setState(() {});
  }

  void _restartHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted) return;
      final playing = _core.controller?.value.isPlaying ?? false;
      if (playing && _showControls) {
        setState(() => _showControls = false);
      }
    });
  }

  void _showTransientHint(String text) {
    _hintTimer?.cancel();
    setState(() => _transientHint = text);
    _hintTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) {
        setState(() => _transientHint = null);
      }
    });
  }

  Future<void> _enterFullscreen() async {
    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    if (!mounted) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PopScope(
          canPop: true,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) {
              _restorePortraitSystemUi();
            }
          },
          child: Scaffold(
            backgroundColor: Colors.black,
            body: GestureVideoPlayer._fullscreen(core: _core),
          ),
        ),
      ),
    );
    await _restorePortraitSystemUi();
  }

  Future<void> _exitFullscreen() async {
    await _restorePortraitSystemUi();
    if (mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _restorePortraitSystemUi() async {
    await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
    ]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  void _openQualityPicker() {
    if (_core.sources.isEmpty) return;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const ListTile(
              title: Text(
                '选择播放清晰度',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            ...List<Widget>.generate(_core.sources.length, (idx) {
              final src = _core.sources[idx];
              final selected = idx == _core.selectedSourceIndex;
              return ListTile(
                leading: Icon(
                  selected ? Icons.check_circle : Icons.hd_outlined,
                  color: selected ? Theme.of(context).colorScheme.primary : null,
                ),
                title: Text(src.name),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _core.switchQuality(idx);
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  void _openSpeedPicker() {
    const speeds = <double>[0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 3.0];
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const ListTile(
              title: Text(
                '选择播放倍速',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            ...speeds.map((s) {
              final selected = (_core.speed - s).abs() < 0.01;
              return ListTile(
                leading: Icon(
                  selected ? Icons.check_circle : Icons.speed_rounded,
                  color: selected ? Theme.of(context).colorScheme.primary : null,
                ),
                title: Text('${s}x'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _core.setSpeed(s);
                },
              );
            }),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _hintTimer?.cancel();
    _core.removeListener(_onCoreChanged);
    if (_ownsCore) {
      _core.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _core.controller;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;

        return Container(
          color: Colors.black,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              if (ctrl != null && ctrl.value.isInitialized)
                Center(
                  child: AspectRatio(
                    aspectRatio: ctrl.value.aspectRatio > 0
                        ? ctrl.value.aspectRatio
                        : 16 / 9,
                    child: VideoPlayer(ctrl),
                  ),
                ),

              // 左侧滑动亮度调节模拟遮罩
              if (_core.brightness < 0.99)
                IgnorePointer(
                  child: Container(
                    color: Colors.black.withValues(
                      alpha: (1.0 - _core.brightness) * 0.85,
                    ),
                  ),
                ),

              // 手势检测层
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    setState(() => _showControls = !_showControls);
                    if (_showControls) _restartHideTimer();
                  },
                  onDoubleTapDown: (details) {
                    _lastDoubleTapPosition = details.localPosition;
                  },
                  onDoubleTap: () {
                    if (_core.isLocked) return;
                    final tapX = _lastDoubleTapPosition?.dx ?? width / 2;
                    if (tapX < width / 3) {
                      _core.seekRelative(const Duration(seconds: -10));
                      _showTransientHint('快退 10 秒');
                    } else if (tapX > width * 2 / 3) {
                      _core.seekRelative(const Duration(seconds: 10));
                      _showTransientHint('快进 10 秒');
                    } else {
                      _core.togglePlayPause();
                      _restartHideTimer();
                    }
                  },
                  onLongPressStart: (_) {
                    if (_core.isLocked) return;
                    _speedBeforeBoost = _core.speed;
                    _isLongPressBoosting = true;
                    _core.setSpeed(2.0);
                    setState(() {});
                  },
                  onLongPressEnd: (_) {
                    if (!_isLongPressBoosting) return;
                    _isLongPressBoosting = false;
                    _core.setSpeed(_speedBeforeBoost);
                    setState(() {});
                  },
                  onHorizontalDragStart: (details) {
                    if (_core.isLocked) return;
                    final v = _core.controller?.value;
                    if (v == null || !v.isInitialized) return;
                    _dragMode = _DragMode.seek;
                    _dragStartValue = details.localPosition.dx;
                    _seekDragStartPos = v.position;
                    _seekDragTargetPos = v.position;
                    setState(() {});
                  },
                  onHorizontalDragUpdate: (details) {
                    if (_dragMode != _DragMode.seek) return;
                    final v = _core.controller?.value;
                    if (v == null || !v.isInitialized || width <= 0) return;
                    final dx = details.localPosition.dx - _dragStartValue;
                    final spanSeconds =
                        v.duration.inSeconds.clamp(30, 120).toDouble();
                    final deltaMs =
                        ((dx / width) * spanSeconds * 1000).round();
                    var nextPos =
                        _seekDragStartPos + Duration(milliseconds: deltaMs);
                    if (nextPos < Duration.zero) nextPos = Duration.zero;
                    if (nextPos > v.duration) nextPos = v.duration;
                    setState(() => _seekDragTargetPos = nextPos);
                  },
                  onHorizontalDragEnd: (_) {
                    if (_dragMode == _DragMode.seek &&
                        _seekDragTargetPos != null) {
                      _core.seekTo(_seekDragTargetPos!);
                    }
                    setState(() {
                      _dragMode = _DragMode.none;
                      _seekDragTargetPos = null;
                    });
                  },
                  onVerticalDragStart: (details) {
                    if (_core.isLocked) return;
                    final onLeft = details.localPosition.dx < width / 2;
                    _dragMode =
                        onLeft ? _DragMode.brightness : _DragMode.volume;
                    _dragStartValue = details.localPosition.dy;
                  },
                  onVerticalDragUpdate: (details) {
                    if (_dragMode != _DragMode.brightness &&
                        _dragMode != _DragMode.volume) {
                      return;
                    }
                    if (height <= 0) return;
                    final deltaY = _dragStartValue - details.localPosition.dy;
                    _dragStartValue = details.localPosition.dy;
                    final ratioDelta = deltaY / (height * 0.7);
                    if (_dragMode == _DragMode.brightness) {
                      _core.setBrightness(_core.brightness + ratioDelta);
                      _showTransientHint(
                        '亮度 ${(_core.brightness * 100).round()}%',
                      );
                    } else {
                      _core.setVolume(_core.volume + ratioDelta);
                      _showTransientHint(
                        '音量 ${(_core.volume * 100).round()}%',
                      );
                    }
                  },
                  onVerticalDragEnd: (_) {
                    setState(() => _dragMode = _DragMode.none);
                  },
                ),
              ),

              if (_core.isInitializing)
                const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),

              if (_core.error != null)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Icon(
                          Icons.error_outline_rounded,
                          color: Colors.white70,
                          size: 38,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _core.error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _core.retry,
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('重试加载'),
                        ),
                      ],
                    ),
                  ),
                ),

              // 长按倍速提示
              if (_isLongPressBoosting)
                Positioned(
                  top: 16,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: _FloatingPill(
                      icon: Icons.fast_forward_rounded,
                      text: '2.0x 倍速播放中',
                    ),
                  ),
                ),

              // 进度拖拽预览提示
              if (_seekDragTargetPos != null && ctrl != null)
                Center(
                  child: _FloatingPill(
                    icon: _seekDragTargetPos! >= _seekDragStartPos
                        ? Icons.fast_forward_rounded
                        : Icons.fast_rewind_rounded,
                    text:
                        '${FormatUtils.formatDuration(_seekDragTargetPos!)} / '
                        '${FormatUtils.formatDuration(ctrl.value.duration)}',
                  ),
                )
              else if (_transientHint != null && !_isLongPressBoosting)
                Center(
                  child: _FloatingPill(text: _transientHint!),
                ),

              // 锁屏后仅展示解锁按钮
              if (_core.isLocked && _showControls)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: IconButton.filledTonal(
                      onPressed: () {
                        _core.toggleLock();
                        _restartHideTimer();
                      },
                      icon: const Icon(Icons.lock_outline_rounded),
                    ),
                  ),
                ),

              // 控制栏 HUD
              if (!_core.isLocked && _showControls && ctrl != null)
                _PlayerHud(
                  core: _core,
                  controller: ctrl,
                  isFullscreen: widget.isFullscreen,
                  onTogglePlay: () {
                    _core.togglePlayPause();
                    _restartHideTimer();
                  },
                  onToggleFullscreen: () {
                    if (widget.isFullscreen) {
                      _exitFullscreen();
                    } else {
                      _enterFullscreen();
                    }
                  },
                  onOpenQuality: _openQualityPicker,
                  onOpenSpeed: _openSpeedPicker,
                  onToggleLock: () {
                    _core.toggleLock();
                    _restartHideTimer();
                  },
                  onUserInteraction: _restartHideTimer,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _FloatingPill extends StatelessWidget {
  const _FloatingPill({this.icon, required this.text});

  final IconData? icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black87,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 6),
          ],
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _PlayerHud extends StatelessWidget {
  const _PlayerHud({
    required this.core,
    required this.controller,
    required this.isFullscreen,
    required this.onTogglePlay,
    required this.onToggleFullscreen,
    required this.onOpenQuality,
    required this.onOpenSpeed,
    required this.onToggleLock,
    required this.onUserInteraction,
  });

  final _PlayerCore core;
  final VideoPlayerController controller;
  final bool isFullscreen;
  final VoidCallback onTogglePlay;
  final VoidCallback onToggleFullscreen;
  final VoidCallback onOpenQuality;
  final VoidCallback onOpenSpeed;
  final VoidCallback onToggleLock;
  final VoidCallback onUserInteraction;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final duration = value.duration;
        final position = value.position;
        final maxMs = duration.inMilliseconds > 0
            ? duration.inMilliseconds.toDouble()
            : 1.0;
        final currentMs =
            position.inMilliseconds.clamp(0, maxMs.round()).toDouble();

        return Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Color(0xAA000000),
                Colors.transparent,
                Colors.transparent,
                Color(0xCC000000),
              ],
              stops: <double>[0.0, 0.28, 0.65, 1.0],
            ),
          ),
          child: Column(
            children: <Widget>[
              // 顶部栏
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    children: <Widget>[
                      if (isFullscreen)
                        IconButton(
                          color: Colors.white,
                          icon: const Icon(Icons.arrow_back_rounded),
                          onPressed: onToggleFullscreen,
                        ),
                      if (isFullscreen)
                        Expanded(
                          child: Text(
                            core.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      else
                        const Spacer(),
                      IconButton(
                        tooltip: '锁定屏幕手势',
                        color: Colors.white,
                        icon: const Icon(Icons.lock_open_rounded, size: 20),
                        onPressed: onToggleLock,
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              // 底部控制条
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 6,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 12,
                          ),
                        ),
                        child: Slider(
                          value: currentMs,
                          max: maxMs,
                          onChangeStart: (_) => onUserInteraction(),
                          onChanged: (ms) {
                            core.seekTo(Duration(milliseconds: ms.round()));
                          },
                          onChangeEnd: (_) => onUserInteraction(),
                        ),
                      ),
                      Row(
                        children: <Widget>[
                          IconButton(
                            color: Colors.white,
                            icon: Icon(
                              value.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                            ),
                            onPressed: onTogglePlay,
                          ),
                          Text(
                            '${FormatUtils.formatDuration(position)} / '
                            '${FormatUtils.formatDuration(duration)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: onOpenSpeed,
                            child: Text(
                              '${core.speed}x',
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                          if (!core.isLocal && core.sources.isNotEmpty)
                            TextButton(
                              onPressed: onOpenQuality,
                              child: Text(
                                core.currentSource?.name ?? '画质',
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                          IconButton(
                            color: Colors.white,
                            icon: Icon(
                              isFullscreen
                                  ? Icons.fullscreen_exit_rounded
                                  : Icons.fullscreen_rounded,
                            ),
                            onPressed: onToggleFullscreen,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
