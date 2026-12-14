import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:fitcheck/core/theme/app_theme.dart';

class ExerciseVideoPlayer extends StatefulWidget {
  const ExerciseVideoPlayer({
    super.key,
    required this.assetPath,
    required this.title,
    this.maxHeight = 230,
  });

  final String assetPath;
  final String title;
  final double maxHeight;

  @override
  State<ExerciseVideoPlayer> createState() => _ExerciseVideoPlayerState();
}

class _ExerciseVideoPlayerState extends State<ExerciseVideoPlayer> {
  VideoPlayerController? _controller;
  bool _isMuted = true;
  bool _hasError = false;
  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _initController();
  }

  @override
  void didUpdateWidget(covariant ExerciseVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.assetPath != widget.assetPath) {
      _disposeController();
      _initController();
    }
  }

  Future<void> _initController() async {
    setState(() {
      _hasError = false;
      _isInitialized = false;
    });

    final ctrl = VideoPlayerController.asset(widget.assetPath);
    _controller = ctrl;

    try {
      await ctrl.initialize().timeout(const Duration(seconds: 8));
      await ctrl.setLooping(true);
      await ctrl.setVolume(_isMuted ? 0 : 1);
      await ctrl.play();
      if (!mounted || _controller != ctrl) {
        await ctrl.dispose();
        return;
      }
      setState(() {
        _isInitialized = !ctrl.value.hasError;
        _hasError = ctrl.value.hasError;
      });
    } catch (_) {
      if (_controller != ctrl) {
        await ctrl.dispose();
        return;
      }
      if (!mounted) return;
      setState(() {
        _hasError = true;
      });
    }
  }

  void _disposeController() {
    final old = _controller;
    _controller = null;
    old?.dispose();
  }

  @override
  void dispose() {
    _disposeController();
    super.dispose();
  }

  void _togglePlayPause() {
    final ctrl = _controller;
    if (ctrl == null || !_isInitialized) return;
    if (ctrl.value.isPlaying) {
      ctrl.pause();
    } else {
      ctrl.play();
    }
  }

  Future<void> _toggleMute() async {
    final ctrl = _controller;
    if (ctrl == null || !_isInitialized) return;
    final nextMuted = !_isMuted;
    await ctrl.setVolume(nextMuted ? 0 : 1);
    if (mounted) {
      setState(() => _isMuted = nextMuted);
    }
  }

  Future<void> _openFullscreen() async {
    final ctrl = _controller;
    if (ctrl == null || !_isInitialized) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _FullscreenVideoPage(
          controller: ctrl,
          title: widget.title,
          initialMuted: _isMuted,
          onToggleMute: _toggleMute,
        ),
      ),
    );
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;

    return Container(
      width: double.infinity,
      height: widget.maxHeight,
      decoration: BoxDecoration(
        color: FitColors.bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: FitColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: _hasError
          ? _VideoErrorFallback(
              title: widget.title,
              onRetry: () {
                _disposeController();
                _initController();
              },
            )
          : !_isInitialized || ctrl == null
              ? _VideoLoadingState(title: widget.title)
              : ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable: ctrl,
                  builder: (context, value, _) {
                    if (value.hasError) {
                      return _VideoErrorFallback(
                        title: widget.title,
                        onRetry: () {
                          _disposeController();
                          _initController();
                        },
                      );
                    }

                    final videoW = value.size.width > 0 ? value.size.width : 16.0;
                    final videoH = value.size.height > 0 ? value.size.height : 9.0;
                    final totalMs =
                        value.duration.inMilliseconds.clamp(1, 3600000).toDouble();
                    final posMs = value.position.inMilliseconds
                        .clamp(0, totalMs.toInt())
                        .toDouble();

                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox.expand(
                          child: GestureDetector(
                            onTap: _togglePlayPause,
                            behavior: HitTestBehavior.opaque,
                            child: Center(
                              child: FittedBox(
                                fit: BoxFit.contain,
                                child: SizedBox(
                                  width: videoW,
                                  height: videoH,
                                  child: VideoPlayer(ctrl),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (value.isBuffering)
                          IgnorePointer(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: FitColors.lime,
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    'Loading...',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: FitColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else if (!value.isPlaying)
                          IgnorePointer(
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.55),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.play_arrow_rounded,
                                color: FitColors.lime,
                                size: 34,
                              ),
                            ),
                          ),
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.play_circle_outline,
                                  size: 13,
                                  color: FitColors.lime,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Form Demo',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: FitColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 8,
                          right: 8,
                          bottom: 6,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              children: [
                                _OverlayCircleButton(
                                  tooltip: value.isPlaying ? 'Pause' : 'Play',
                                  icon: value.isPlaying
                                      ? Icons.pause_rounded
                                      : Icons.play_arrow_rounded,
                                  onTap: _togglePlayPause,
                                ),
                                Expanded(
                                  child: SliderTheme(
                                    data: SliderTheme.of(context).copyWith(
                                      trackHeight: 3,
                                      thumbShape: const RoundSliderThumbShape(
                                        enabledThumbRadius: 6,
                                      ),
                                      overlayShape:
                                          const RoundSliderOverlayShape(
                                        overlayRadius: 12,
                                      ),
                                      activeTrackColor: FitColors.lime,
                                      inactiveTrackColor: FitColors.border,
                                      thumbColor: FitColors.lime,
                                    ),
                                    child: Slider(
                                      min: 0,
                                      max: totalMs,
                                      value: posMs,
                                      onChanged: (ms) {
                                        ctrl.seekTo(
                                          Duration(milliseconds: ms.round()),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                _OverlayCircleButton(
                                  tooltip: _isMuted ? 'Unmute' : 'Mute',
                                  icon: _isMuted
                                      ? Icons.volume_off_rounded
                                      : Icons.volume_up_rounded,
                                  onTap: _toggleMute,
                                ),
                                const SizedBox(width: 4),
                                _OverlayCircleButton(
                                  tooltip: 'Fullscreen',
                                  icon: Icons.fullscreen_rounded,
                                  onTap: _openFullscreen,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
    );
  }
}

class _VideoLoadingState extends StatelessWidget {
  const _VideoLoadingState({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(
                strokeWidth: 2.6,
                color: FitColors.lime,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Loading video...',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: FitColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                color: FitColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FullscreenVideoPage extends StatefulWidget {
  const _FullscreenVideoPage({
    required this.controller,
    required this.title,
    required this.initialMuted,
    required this.onToggleMute,
  });

  final VideoPlayerController controller;
  final String title;
  final bool initialMuted;
  final Future<void> Function() onToggleMute;

  @override
  State<_FullscreenVideoPage> createState() => _FullscreenVideoPageState();
}

class _FullscreenVideoPageState extends State<_FullscreenVideoPage> {
  late bool _isMuted;

  @override
  void initState() {
    super.initState();
    _isMuted = widget.initialMuted;
  }

  void _togglePlayPause() {
    final ctrl = widget.controller;
    if (ctrl.value.isPlaying) {
      ctrl.pause();
    } else {
      ctrl.play();
    }
  }

  Future<void> _seekBy(Duration delta) async {
    final ctrl = widget.controller;
    final target = ctrl.value.position + delta;
    final clamped = target < Duration.zero
        ? Duration.zero
        : (target > ctrl.value.duration ? ctrl.value.duration : target);
    await ctrl.seekTo(clamped);
  }

  Future<void> _cycleSpeed() async {
    final ctrl = widget.controller;
    final current = ctrl.value.playbackSpeed;
    final next = current < 0.9 ? 1.0 : (current < 1.25 ? 1.5 : 0.5);
    await ctrl.setPlaybackSpeed(next);
  }

  Future<void> _handleMute() async {
    await widget.onToggleMute();
    if (mounted) {
      setState(() => _isMuted = !_isMuted);
    }
  }

  String _formatDuration(Duration d) {
    final mins = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final secs = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: SizedBox.expand(
          child: ValueListenableBuilder<VideoPlayerValue>(
            valueListenable: ctrl,
            builder: (context, value, _) {
              final videoW = value.size.width > 0 ? value.size.width : 16.0;
              final videoH = value.size.height > 0 ? value.size.height : 9.0;
              final totalMs =
                  value.duration.inMilliseconds.clamp(1, 3600000).toDouble();
              final posMs = value.position.inMilliseconds
                  .clamp(0, totalMs.toInt())
                  .toDouble();

              return Stack(
                alignment: Alignment.center,
                children: [
                  // Non-positioned base fills the entire screen cleanly.
                  SizedBox.expand(
                    child: GestureDetector(
                      onTap: _togglePlayPause,
                      behavior: HitTestBehavior.opaque,
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: SizedBox(
                            width: videoW,
                            height: videoH,
                            child: VideoPlayer(ctrl),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (value.isBuffering)
                    const IgnorePointer(
                      child: CircularProgressIndicator(
                        strokeWidth: 2.8,
                        color: FitColors.lime,
                      ),
                    )
                  else if (!value.isPlaying)
                    IgnorePointer(
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.6),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          color: FitColors.lime,
                          size: 46,
                        ),
                      ),
                    ),
                  Positioned(
                    top: 12,
                    left: 12,
                    right: 12,
                    child: Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: FitColors.textPrimary,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _OverlayCircleButton(
                          tooltip: 'Exit Fullscreen',
                          icon: Icons.close_rounded,
                          onTap: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    left: 14,
                    right: 14,
                    bottom: 14,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.72),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: FitColors.border.withValues(alpha: 0.8),
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SliderTheme(
                            data: SliderTheme.of(context).copyWith(
                              trackHeight: 4,
                              thumbShape: const RoundSliderThumbShape(
                                enabledThumbRadius: 7,
                              ),
                              overlayShape: const RoundSliderOverlayShape(
                                overlayRadius: 14,
                              ),
                              activeTrackColor: FitColors.lime,
                              inactiveTrackColor: FitColors.surfaceHighlight,
                              thumbColor: FitColors.lime,
                            ),
                            child: Slider(
                              min: 0,
                              max: totalMs,
                              value: posMs,
                              onChanged: (ms) {
                                ctrl.seekTo(Duration(milliseconds: ms.round()));
                              },
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _formatDuration(value.position),
                                  style: tabularStyle(
                                    const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: FitColors.textSecondary,
                                    ),
                                  ),
                                ),
                                Text(
                                  _formatDuration(value.duration),
                                  style: tabularStyle(
                                    const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: FitColors.textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _OverlayCircleButton(
                                    tooltip: 'Back 5s',
                                    icon: Icons.replay_5_rounded,
                                    onTap: () =>
                                        _seekBy(const Duration(seconds: -5)),
                                  ),
                                  const SizedBox(width: 6),
                                  _OverlayCircleButton(
                                    tooltip: value.isPlaying ? 'Pause' : 'Play',
                                    icon: value.isPlaying
                                        ? Icons.pause_rounded
                                        : Icons.play_arrow_rounded,
                                    onTap: _togglePlayPause,
                                  ),
                                  const SizedBox(width: 6),
                                  _OverlayCircleButton(
                                    tooltip: 'Forward 5s',
                                    icon: Icons.forward_5_rounded,
                                    onTap: () =>
                                        _seekBy(const Duration(seconds: 5)),
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  InkWell(
                                    onTap: _cycleSpeed,
                                    borderRadius: BorderRadius.circular(999),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: FitColors.surfaceElevated,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        border:
                                            Border.all(color: FitColors.border),
                                      ),
                                      child: Text(
                                        '${value.playbackSpeed}x',
                                        style: tabularStyle(
                                          const TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                            color: FitColors.lime,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _OverlayCircleButton(
                                    tooltip: _isMuted ? 'Unmute' : 'Mute',
                                    icon: _isMuted
                                        ? Icons.volume_off_rounded
                                        : Icons.volume_up_rounded,
                                    onTap: _handleMute,
                                  ),
                                  const SizedBox(width: 8),
                                  _OverlayCircleButton(
                                    tooltip: 'Exit Fullscreen',
                                    icon: Icons.fullscreen_exit_rounded,
                                    onTap: () => Navigator.of(context).pop(),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _VideoErrorFallback extends StatelessWidget {
  const _VideoErrorFallback({
    required this.title,
    required this.onRetry,
  });

  final String title;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.videocam_off_outlined,
              color: FitColors.textMuted,
              size: 30,
            ),
            const SizedBox(height: 8),
            Text(
              'Could not load video for $title',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                color: FitColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverlayCircleButton extends StatelessWidget {
  const _OverlayCircleButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.65),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Tooltip(
          message: tooltip,
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: Icon(icon, size: 17, color: FitColors.textPrimary),
          ),
        ),
      ),
    );
  }
}
