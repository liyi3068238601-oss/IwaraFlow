import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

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

/// 手势增强播放器：支持双击播放/暂停、长按倍速并左右滑调速、左右滑进度（上滑取消）、
/// 左侧亮度/右侧音量调节、全屏双指捏合缩放、清晰度切换与横屏全屏。
enum PlayerDragMode { none, undecided, seek, brightness, volume, pinchZoom }

/// 仿 Bilibili 移动端播放器的纯手势判定与数值映射逻辑。
class BilibiliPlayerGestureLogic {
  const BilibiliPlayerGestureLogic._();

  static const double dragActivationSlop = 10.0;
  static const double fullscreenVerticalEdgeGuard = 24.0;
  static const double seekCancelUpwardDelta = 56.0;
  static const double seekCancelTopEdgeY = 18.0;
  static const double longPressSlideStep = 56.0;

  static PlayerDragMode resolveSingleFingerDragMode({
    required Offset delta,
    required double startX,
    required double startY,
    required double width,
    required double height,
    required bool isFullscreen,
  }) {
    if (delta.dx.abs() < dragActivationSlop &&
        delta.dy.abs() < dragActivationSlop) {
      return PlayerDragMode.undecided;
    }
    if (delta.dx.abs() >= delta.dy.abs()) {
      return PlayerDragMode.seek;
    }
    if (isFullscreen &&
        (startY < fullscreenVerticalEdgeGuard ||
            startY > height - fullscreenVerticalEdgeGuard)) {
      return PlayerDragMode.none;
    }
    return startX < width / 2
        ? PlayerDragMode.brightness
        : PlayerDragMode.volume;
  }

  static Duration computeSeekTarget({
    required Duration startPosition,
    required Duration totalDuration,
    required double dx,
    required double width,
  }) {
    if (width <= 0 || totalDuration <= Duration.zero) {
      return Duration.zero;
    }
    final totalSec = totalDuration.inSeconds;
    final spanSeconds = totalSec < 90
        ? math.max(15.0, totalSec.toDouble())
        : math.min(totalSec * 0.4, 120.0);
    final deltaMs = ((dx / width) * spanSeconds * 1000).round();
    var target = startPosition + Duration(milliseconds: deltaMs);
    if (target < Duration.zero) target = Duration.zero;
    if (target > totalDuration) target = totalDuration;
    return target;
  }

  static bool shouldCancelSeek({
    required double startY,
    required double currentY,
  }) {
    return (startY - currentY) >= seekCancelUpwardDelta ||
        currentY <= seekCancelTopEdgeY;
  }

  static double resolveLongPressBoostSpeed(double dxFromOrigin) {
    if (dxFromOrigin >= longPressSlideStep) return 3.0;
    if (dxFromOrigin <= -longPressSlideStep) return 1.5;
    return 2.0;
  }

  static double computePinchScale({
    required double baseScale,
    required double gestureScale,
  }) {
    return (baseScale * gestureScale).clamp(1.0, 2.5);
  }
}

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
    this.onBack,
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
        onBack = null,
        isFullscreen = true;

  final String title;
  final List<VideoSource> sources;
  final Map<String, String> mediaHeaders;
  final String initialQuality;
  final double initialSpeed;
  final String? localFilePath;
  final Future<List<VideoSource>> Function()? onRequestFreshSources;
  final VoidCallback? onBack;
  final _PlayerCore? _externalCore;
  final bool isFullscreen;

  @override
  State<GestureVideoPlayer> createState() => _GestureVideoPlayerState();
}

class _GestureVideoPlayerState extends State<GestureVideoPlayer> {
  late final _PlayerCore _core;
  bool _ownsCore = false;

  bool _showControls = true;
  Timer? _hideTimer;

  // 手势状态反馈
  String? _transientHint;
  IconData? _transientIcon;
  Timer? _hintTimer;
  bool _isLongPressBoosting = false;
  double _speedBeforeBoost = 1.0;
  double _boostSpeed = 2.0;

  PlayerDragMode _dragMode = PlayerDragMode.none;
  Offset _gestureStartFocal = Offset.zero;
  double _lastDragY = 0;
  Duration _seekDragStartPos = Duration.zero;
  Duration? _seekDragTargetPos;
  bool _seekCancelled = false;

  double _videoScale = 1.0;
  double _pinchBaseScale = 1.0;
  double _pinchStartScale = 1.0;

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

  void _showTransientHint(String text, {IconData? icon}) {
    _hintTimer?.cancel();
    setState(() {
      _transientHint = text;
      _transientIcon = icon;
    });
    _hintTimer = Timer(const Duration(milliseconds: 900), () {
      if (mounted) {
        setState(() {
          _transientHint = null;
          _transientIcon = null;
        });
      }
    });
  }

  void _endLongPressBoost() {
    if (!_isLongPressBoosting) return;
    _isLongPressBoosting = false;
    _core.setSpeed(_speedBeforeBoost);
    setState(() {});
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
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final height = constraints.maxHeight;
        final hudVisible = !_core.isLocked && _showControls && ctrl != null;
        final showSeekOverlay = _dragMode == PlayerDragMode.seek &&
            _seekDragTargetPos != null &&
            ctrl != null;
        final showBarOverlay = _dragMode == PlayerDragMode.brightness ||
            _dragMode == PlayerDragMode.volume;

        return Container(
          color: Colors.black,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              if (ctrl != null && ctrl.value.isInitialized)
                ClipRect(
                  child: Transform.scale(
                    scale: widget.isFullscreen ? _videoScale : 1.0,
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: ctrl.value.aspectRatio > 0
                            ? ctrl.value.aspectRatio
                            : 16 / 9,
                        child: VideoPlayer(ctrl),
                      ),
                    ),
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

              // Bilibili 手势检测层（禁止混用 onScale* 与 onHorizontalDrag*/onVerticalDrag*）
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    setState(() => _showControls = !_showControls);
                    if (_showControls) _restartHideTimer();
                  },
                  onDoubleTap: () {
                    if (_core.isLocked) {
                      _showTransientHint(
                        '屏幕已锁定',
                        icon: Icons.lock_outline_rounded,
                      );
                      setState(() => _showControls = true);
                      _restartHideTimer();
                      return;
                    }
                    final v = _core.controller?.value;
                    if (v == null || !v.isInitialized) return;
                    final willPlay = !v.isPlaying;
                    _core.togglePlayPause();
                    _showTransientHint(
                      willPlay ? '继续播放' : '已暂停',
                      icon: willPlay
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded,
                    );
                    _restartHideTimer();
                  },
                  onLongPressStart: (_) {
                    if (_core.isLocked) {
                      _showTransientHint(
                        '屏幕已锁定',
                        icon: Icons.lock_outline_rounded,
                      );
                      setState(() => _showControls = true);
                      _restartHideTimer();
                      return;
                    }
                    final v = _core.controller?.value;
                    if (v == null || !v.isInitialized || !v.isPlaying) return;
                    HapticFeedback.lightImpact();
                    _speedBeforeBoost = _core.speed;
                    _isLongPressBoosting = true;
                    _boostSpeed = 2.0;
                    _core.setSpeed(2.0);
                    setState(() {});
                  },
                  onLongPressMoveUpdate: (details) {
                    if (!_isLongPressBoosting) return;
                    final next =
                        BilibiliPlayerGestureLogic.resolveLongPressBoostSpeed(
                          details.offsetFromOrigin.dx,
                        );
                    if ((next - _boostSpeed).abs() > 0.01) {
                      HapticFeedback.selectionClick();
                      setState(() => _boostSpeed = next);
                      _core.setSpeed(next);
                    }
                  },
                  onLongPressEnd: (_) => _endLongPressBoost(),
                  onLongPressCancel: _endLongPressBoost,
                  onScaleStart: (details) {
                    if (_core.isLocked) {
                      _showTransientHint(
                        '屏幕已锁定',
                        icon: Icons.lock_outline_rounded,
                      );
                      setState(() {
                        _dragMode = PlayerDragMode.none;
                        _showControls = true;
                      });
                      _restartHideTimer();
                      return;
                    }
                    _seekCancelled = false;
                    _seekDragTargetPos = null;
                    _gestureStartFocal = details.localFocalPoint;
                    _lastDragY = details.localFocalPoint.dy;
                    if (details.pointerCount >= 2 && widget.isFullscreen) {
                      _dragMode = PlayerDragMode.pinchZoom;
                      _pinchBaseScale = _videoScale;
                      _pinchStartScale = 1.0;
                    } else {
                      _dragMode = PlayerDragMode.undecided;
                    }
                  },
                  onScaleUpdate: (details) {
                    if (_core.isLocked || _dragMode == PlayerDragMode.none) {
                      return;
                    }
                    if (details.pointerCount >= 2 && widget.isFullscreen) {
                      if (_dragMode != PlayerDragMode.pinchZoom) {
                        _dragMode = PlayerDragMode.pinchZoom;
                        _pinchBaseScale = _videoScale;
                        _pinchStartScale =
                            details.scale == 0 ? 1.0 : details.scale;
                        _seekDragTargetPos = null;
                        _seekCancelled = false;
                      }
                      final relativeScale = details.scale / _pinchStartScale;
                      final nextScale =
                          BilibiliPlayerGestureLogic.computePinchScale(
                            baseScale: _pinchBaseScale,
                            gestureScale: relativeScale,
                          );
                      setState(() => _videoScale = nextScale);
                      _showTransientHint(
                        '画面缩放 ${(nextScale * 100).round()}%',
                        icon: Icons.pinch_rounded,
                      );
                      return;
                    }

                    if (_dragMode == PlayerDragMode.pinchZoom) return;

                    if (_dragMode == PlayerDragMode.undecided) {
                      final nextMode =
                          BilibiliPlayerGestureLogic.resolveSingleFingerDragMode(
                            delta:
                                details.localFocalPoint - _gestureStartFocal,
                            startX: _gestureStartFocal.dx,
                            startY: _gestureStartFocal.dy,
                            width: width,
                            height: height,
                            isFullscreen: widget.isFullscreen,
                          );
                      if (nextMode == PlayerDragMode.none) {
                        setState(() => _dragMode = PlayerDragMode.none);
                        return;
                      }
                      if (nextMode == PlayerDragMode.undecided) {
                        return;
                      }
                      if (nextMode == PlayerDragMode.seek) {
                        final v = _core.controller?.value;
                        if (v == null ||
                            !v.isInitialized ||
                            v.duration <= Duration.zero) {
                          _dragMode = PlayerDragMode.none;
                          return;
                        }
                        _dragMode = PlayerDragMode.seek;
                        _seekDragStartPos = v.position;
                        _seekDragTargetPos = v.position;
                        _seekCancelled = false;
                      } else {
                        _dragMode = nextMode;
                        _lastDragY = details.localFocalPoint.dy;
                      }
                    }

                    if (_dragMode == PlayerDragMode.seek) {
                      final v = _core.controller?.value;
                      if (v == null || !v.isInitialized || width <= 0) return;
                      final nextTarget =
                          BilibiliPlayerGestureLogic.computeSeekTarget(
                            startPosition: _seekDragStartPos,
                            totalDuration: v.duration,
                            dx: details.localFocalPoint.dx -
                                _gestureStartFocal.dx,
                            width: width,
                          );
                      final nextCancelled =
                          BilibiliPlayerGestureLogic.shouldCancelSeek(
                            startY: _gestureStartFocal.dy,
                            currentY: details.localFocalPoint.dy,
                          );
                      setState(() {
                        _seekDragTargetPos = nextTarget;
                        _seekCancelled = nextCancelled;
                      });
                    } else if (_dragMode == PlayerDragMode.brightness ||
                        _dragMode == PlayerDragMode.volume) {
                      if (height <= 0) return;
                      final deltaY = _lastDragY - details.localFocalPoint.dy;
                      _lastDragY = details.localFocalPoint.dy;
                      final ratioDelta = deltaY / (height * 0.72);
                      if (_dragMode == PlayerDragMode.brightness) {
                        _core.setBrightness(_core.brightness + ratioDelta);
                      } else {
                        _core.setVolume(_core.volume + ratioDelta);
                      }
                      setState(() {});
                    }
                  },
                  onScaleEnd: (_) {
                    if (_dragMode == PlayerDragMode.seek &&
                        !_seekCancelled &&
                        _seekDragTargetPos != null) {
                      _core.seekTo(_seekDragTargetPos!);
                    }
                    setState(() {
                      _dragMode = PlayerDragMode.none;
                      _seekDragTargetPos = null;
                      _seekCancelled = false;
                    });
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

              if ((_core.isInitializing || _core.error != null) &&
                  (widget.isFullscreen || widget.onBack != null))
                Positioned(
                  top: 4,
                  left: 4,
                  child: IconButton(
                    color: Colors.white,
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed:
                        widget.isFullscreen ? _exitFullscreen : widget.onBack,
                  ),
                ),

              // 长按倍速提示（支持左右滑切换 1.5x / 2.0x / 3.0x）
              if (_isLongPressBoosting)
                Positioned(
                  top: 16,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: _FloatingPill(
                      icon: Icons.fast_forward_rounded,
                      text:
                          '${_boostSpeed.toStringAsFixed(1)}x 倍速播放中 · 左右滑调速',
                    ),
                  ),
                ),

              // 进度拖拽 / 上滑取消预览提示
              if (showSeekOverlay)
                Center(
                  child: _seekCancelled
                      ? const _FloatingPill(
                          icon: Icons.close_rounded,
                          text: '松手取消进度调整',
                          backgroundColor: Color(0xD9B91C1C),
                        )
                      : _SeekPreviewPill(
                          target: _seekDragTargetPos!,
                          start: _seekDragStartPos,
                          duration: ctrl.value.duration,
                          accentColor: theme.colorScheme.primary,
                        ),
                )
              else if (showBarOverlay)
                Center(
                  child: _LevelBarPill(
                    icon: _dragMode == PlayerDragMode.brightness
                        ? Icons.brightness_6_rounded
                        : (_core.volume <= 0.01
                              ? Icons.volume_off_rounded
                              : Icons.volume_up_rounded),
                    value: _dragMode == PlayerDragMode.brightness
                        ? _core.brightness
                        : _core.volume,
                    label: _dragMode == PlayerDragMode.brightness
                        ? '${(_core.brightness * 100).round()}%'
                        : '${(_core.volume * 100).round()}%',
                    accentColor: theme.colorScheme.primary,
                  ),
                )
              else if (_transientHint != null && !_isLongPressBoosting)
                Center(
                  child: _FloatingPill(
                    icon: _transientIcon,
                    text: _transientHint!,
                  ),
                ),

              // 全屏放大后提供还原画面快捷按钮
              if (widget.isFullscreen &&
                  _videoScale > 1.02 &&
                  _dragMode != PlayerDragMode.pinchZoom)
                Positioned(
                  bottom: _showControls ? 78 : 18,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: GestureDetector(
                      onTap: () => setState(() => _videoScale = 1.0),
                      child: const _FloatingPill(
                        icon: Icons.zoom_out_map_rounded,
                        text: '还原画面',
                      ),
                    ),
                  ),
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

              // 隐藏控制栏时的底部 2px 迷你进度条
              if (!_showControls &&
                  !_core.isLocked &&
                  ctrl != null &&
                  ctrl.value.isInitialized)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    child: ValueListenableBuilder<VideoPlayerValue>(
                      valueListenable: ctrl,
                      builder: (context, value, _) {
                        final durMs = value.duration.inMilliseconds;
                        final progress = durMs > 0
                            ? (value.position.inMilliseconds / durMs).clamp(
                                0.0,
                                1.0,
                              )
                            : 0.0;
                        return LinearProgressIndicator(
                          value: progress,
                          minHeight: 2,
                          backgroundColor: Colors.white24,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            theme.colorScheme.primary,
                          ),
                        );
                      },
                    ),
                  ),
                ),

              // 控制栏 HUD（平滑淡入淡出）
              if (ctrl != null && !_core.isLocked)
                IgnorePointer(
                  ignoring: !hudVisible,
                  child: AnimatedOpacity(
                    opacity: hudVisible ? 1 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: _PlayerHud(
                      core: _core,
                      controller: ctrl,
                      isFullscreen: widget.isFullscreen,
                      onBack: widget.onBack,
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
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _FloatingPill extends StatelessWidget {
  const _FloatingPill({
    this.icon,
    required this.text,
    this.backgroundColor = Colors.black87,
  });

  final IconData? icon;
  final String text;
  final Color backgroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: backgroundColor,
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

class _SeekPreviewPill extends StatelessWidget {
  const _SeekPreviewPill({
    required this.target,
    required this.start,
    required this.duration,
    required this.accentColor,
  });

  final Duration target;
  final Duration start;
  final Duration duration;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final diffSec = (target - start).inSeconds;
    final deltaText = diffSec >= 0 ? '+${diffSec}s' : '${diffSec}s';
    final durMs = duration.inMilliseconds;
    final progress = durMs > 0
        ? (target.inMilliseconds / durMs).clamp(0.0, 1.0)
        : 0.0;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black87,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                '${FormatUtils.formatDuration(target)} / '
                '${FormatUtils.formatDuration(duration)}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                deltaText,
                style: TextStyle(
                  color: accentColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: 120,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 3.5,
                backgroundColor: Colors.white24,
                valueColor: AlwaysStoppedAnimation<Color>(accentColor),
              ),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            '上滑取消',
            style: TextStyle(color: Colors.white60, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _LevelBarPill extends StatelessWidget {
  const _LevelBarPill({
    required this.icon,
    required this.value,
    required this.label,
    required this.accentColor,
  });

  final IconData icon;
  final double value;
  final String label;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black87,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, color: Colors.white, size: 18),
          const SizedBox(width: 8),
          SizedBox(
            width: 110,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: LinearProgressIndicator(
                value: value.clamp(0.0, 1.0),
                minHeight: 4,
                backgroundColor: Colors.white24,
                valueColor: AlwaysStoppedAnimation<Color>(accentColor),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 12.5,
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
    this.onBack,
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
  final VoidCallback? onBack;
  final VoidCallback onTogglePlay;
  final VoidCallback onToggleFullscreen;
  final VoidCallback onOpenQuality;
  final VoidCallback onOpenSpeed;
  final VoidCallback onToggleLock;
  final VoidCallback onUserInteraction;

  Widget _wrapSafeArea(Widget child, {required bool top, required bool bottom}) {
    if (!isFullscreen) return child;
    return SafeArea(top: top, bottom: bottom, child: child);
  }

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

        final topBar = Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Row(
            children: <Widget>[
              if (isFullscreen || onBack != null)
                IconButton(
                  color: Colors.white,
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: isFullscreen ? onToggleFullscreen : onBack,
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
              if (!isFullscreen) ...<Widget>[
                _HudPillButton(
                  label: '${core.speed}x',
                  onTap: onOpenSpeed,
                ),
                if (!core.isLocal && core.sources.isNotEmpty) ...<Widget>[
                  const SizedBox(width: 6),
                  _HudPillButton(
                    label: core.currentSource?.name ?? '画质',
                    onTap: onOpenQuality,
                  ),
                ],
                const SizedBox(width: 4),
              ],
              if (isFullscreen)
                IconButton(
                  tooltip: '锁定屏幕手势',
                  color: Colors.white,
                  icon: const Icon(Icons.lock_open_rounded, size: 20),
                  onPressed: onToggleLock,
                ),
            ],
          ),
        );

        final sliderWidget = SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: isFullscreen ? 3 : 2.5,
            thumbShape: RoundSliderThumbShape(
              enabledThumbRadius: isFullscreen ? 6 : 5,
            ),
            overlayShape: RoundSliderOverlayShape(
              overlayRadius: isFullscreen ? 12 : 10,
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
        );

        final bottomBar = isFullscreen
            ? Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    sliderWidget,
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
                            fontFeatures: <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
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
                          icon: const Icon(Icons.fullscreen_exit_rounded),
                          onPressed: onToggleFullscreen,
                        ),
                      ],
                    ),
                  ],
                ),
              )
            : Padding(
                padding: const EdgeInsets.fromLTRB(2, 0, 2, 2),
                child: Row(
                  children: <Widget>[
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      color: Colors.white,
                      icon: Icon(
                        value.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 22,
                      ),
                      onPressed: onTogglePlay,
                    ),
                    Expanded(child: sliderWidget),
                    Padding(
                      padding: const EdgeInsets.only(left: 2),
                      child: Text(
                        '${FormatUtils.formatDuration(position)}/'
                        '${FormatUtils.formatDuration(duration)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontFeatures: <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      color: Colors.white,
                      icon: const Icon(Icons.fullscreen_rounded, size: 22),
                      onPressed: onToggleFullscreen,
                    ),
                  ],
                ),
              );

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
              _wrapSafeArea(topBar, top: true, bottom: false),
              const Spacer(),
              _wrapSafeArea(bottomBar, top: false, bottom: true),
            ],
          ),
        );
      },
    );
  }
}

class _HudPillButton extends StatelessWidget {
  const _HudPillButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0x66000000),
      shape: const StadiumBorder(
        side: BorderSide(color: Color(0x44FFFFFF), width: 0.7),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              height: 1.15,
            ),
          ),
        ),
      ),
    );
  }
}
