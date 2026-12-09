import 'package:flutter/material.dart';
import '../../../core/services/live_service.dart';

class GroupLivePage extends StatefulWidget {
  final String groupId;
  final String groupName;
  final bool isHost;

  const GroupLivePage({
    super.key,
    required this.groupId,
    required this.groupName,
    required this.isHost,
  });

  @override
  State<GroupLivePage> createState() => _GroupLivePageState();
}

class _GroupLivePageState extends State<GroupLivePage>
    with TickerProviderStateMixin {
  final _liveService = LiveService();

  bool _joined = false;
  bool _loading = true;
  bool _micMuted = false;
  bool _cameraOff = false;
  String? _error;
  final List<int> _remoteUids = [];

  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _start();
  }

  Future<void> _start() async {
    final granted = await _liveService.requestPermissions();
    if (!granted) {
      setState(() {
        _error = 'Camera and microphone\npermission required.';
        _loading = false;
      });
      return;
    }

    try {
      await _liveService.init(
        onUserJoined: (uid) {
          if (mounted) setState(() => _remoteUids.add(uid));
        },
        onUserOffline: (uid) {
          if (mounted) setState(() => _remoteUids.remove(uid));
        },
      );

      await _liveService.joinChannel(
        channelId: widget.groupId,
        isHost: widget.isHost,
      );

      if (widget.isHost) {
        await _liveService.startLiveSession(
          groupId: widget.groupId,
          hostName: widget.groupName,
        );
      }

      if (mounted) setState(() { _joined = true; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _end() async {
    if (widget.isHost) {
      await _liveService.endLiveSession(widget.groupId);
    }
    await _liveService.leaveChannel();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _liveService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // ── Video area ────────────────────────────────────────────────
          if (_loading)
            _LoadingView()
          else if (_error != null)
            _ErrorView(message: _error!, onBack: () => Navigator.of(context).pop())
          else if (_joined) ...[
            if (widget.isHost) ...[
              Positioned.fill(child: _liveService.localView()),
              if (_remoteUids.isNotEmpty)
                _PipView(child: _liveService.remoteView(_remoteUids.first, widget.groupId)),
            ] else ...[
              _remoteUids.isNotEmpty
                  ? Positioned.fill(
                      child: _liveService.remoteView(_remoteUids.first, widget.groupId))
                  : const _WaitingView(),
            ],
          ],

          // ── Gradient scrim top ────────────────────────────────────────
          if (_joined)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.0, 0.22, 0.72, 1.0],
                      colors: [
                        Color(0xCC000000),
                        Colors.transparent,
                        Colors.transparent,
                        Color(0xCC000000),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // ── Top bar ───────────────────────────────────────────────────
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(
                children: [
                  // LIVE badge
                  _LiveBadge(animation: _pulseCtrl),
                  const SizedBox(width: 10),
                  // Group name
                  Expanded(
                    child: Text(
                      widget.groupName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        shadows: [Shadow(blurRadius: 8, color: Colors.black54)],
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  // Viewer count
                  if (_joined && _remoteUids.isNotEmpty) ...[
                    _ViewerPill(count: _remoteUids.length),
                    const SizedBox(width: 8),
                  ],
                  // Close (viewer only — host uses End button below)
                  if (!widget.isHost)
                    _TopIconBtn(
                      icon: Icons.close_rounded,
                      onTap: _end,
                    ),
                ],
              ),
            ),
          ),

          // ── Host controls ─────────────────────────────────────────────
          if (widget.isHost && _joined)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 16),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.55),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _CtrlBtn(
                          icon: _micMuted
                              ? Icons.mic_off_rounded
                              : Icons.mic_rounded,
                          label: _micMuted ? 'Unmute' : 'Mute',
                          active: !_micMuted,
                          onTap: () async {
                            setState(() => _micMuted = !_micMuted);
                            await _liveService.setMicMuted(_micMuted);
                          },
                        ),
                        _CtrlBtn(
                          icon: _cameraOff
                              ? Icons.videocam_off_rounded
                              : Icons.videocam_rounded,
                          label: _cameraOff ? 'Cam on' : 'Cam off',
                          active: !_cameraOff,
                          onTap: () async {
                            setState(() => _cameraOff = !_cameraOff);
                            await _liveService.setCameraOff(_cameraOff);
                          },
                        ),
                        _CtrlBtn(
                          icon: Icons.flip_camera_ios_rounded,
                          label: 'Flip',
                          active: true,
                          onTap: _liveService.switchCamera,
                        ),
                        _CtrlBtn(
                          icon: Icons.call_end_rounded,
                          label: 'End',
                          active: false,
                          danger: true,
                          onTap: _end,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          // ── Viewer leave button ───────────────────────────────────────
          if (!widget.isHost && _joined)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                  child: GestureDetector(
                    onTap: _end,
                    child: Container(
                      height: 52,
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.55),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.logout_rounded,
                              color: Colors.white70, size: 18),
                          SizedBox(width: 8),
                          Text(
                            'Leave stream',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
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

// ── LIVE badge with pulsing dot ───────────────────────────────────────────────

class _LiveBadge extends StatelessWidget {
  final Animation<double> animation;
  const _LiveBadge({required this.animation});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFEF4565),
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFEF4565).withOpacity(0.5),
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedBuilder(
            animation: animation,
            builder: (_, _) => Opacity(
              opacity: 0.5 + 0.5 * animation.value,
              child: const Icon(Icons.circle, color: Colors.white, size: 6),
            ),
          ),
          const SizedBox(width: 5),
          const Text(
            'LIVE',
            style: TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Viewer count pill ─────────────────────────────────────────────────────────

class _ViewerPill extends StatelessWidget {
  final int count;
  const _ViewerPill({required this.count});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.5),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.remove_red_eye_rounded,
              color: Colors.white60, size: 13),
          const SizedBox(width: 4),
          Text(
            '$count',
            style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

// ── Small top icon button ─────────────────────────────────────────────────────

class _TopIconBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _TopIconBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.5),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white12),
        ),
        child: Icon(icon, color: Colors.white, size: 18),
      ),
    );
  }
}

// ── Loading view ──────────────────────────────────────────────────────────────

class _LoadingView extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(
        color: Color(0xFF06D6A0),
        strokeWidth: 2,
      ),
    );
  }
}

// ── Error view ────────────────────────────────────────────────────────────────

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onBack;
  const _ErrorView({required this.message, required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: const Color(0xFFEF4565).withOpacity(0.15),
                shape: BoxShape.circle,
                border: Border.all(
                    color: const Color(0xFFEF4565).withOpacity(0.4)),
              ),
              child: const Icon(Icons.error_outline_rounded,
                  color: Color(0xFFEF4565), size: 30),
            ),
            const SizedBox(height: 20),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.white70, fontSize: 14, height: 1.5),
            ),
            const SizedBox(height: 28),
            GestureDetector(
              onTap: onBack,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white24),
                ),
                child: const Text('Go back',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Waiting for host view ─────────────────────────────────────────────────────

class _WaitingView extends StatelessWidget {
  const _WaitingView();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white12),
            ),
            child: const Icon(Icons.live_tv_rounded,
                color: Colors.white38, size: 32),
          ),
          const SizedBox(height: 20),
          const Text(
            'Waiting for host...',
            style: TextStyle(
              color: Colors.white60,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'The live stream will start soon',
            style: TextStyle(color: Colors.white30, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

// ── PiP for the secondary video feed ─────────────────────────────────────────

class _PipView extends StatelessWidget {
  final Widget child;
  const _PipView({required this.child});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      bottom: 120,
      right: 16,
      child: Container(
        width: 110,
        height: 160,
        clipBehavior: Clip.hardEdge,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white24, width: 1.5),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.6), blurRadius: 16),
          ],
        ),
        child: child,
      ),
    );
  }
}

// ── Control button ────────────────────────────────────────────────────────────

class _CtrlBtn extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final bool danger;
  final VoidCallback onTap;

  const _CtrlBtn({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
    this.danger = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: danger
                  ? const Color(0xFFEF4565)
                  : active
                      ? Colors.white.withOpacity(0.18)
                      : Colors.white.withOpacity(0.07),
              border: Border.all(
                color: danger
                    ? const Color(0xFFEF4565).withOpacity(0.6)
                    : active
                        ? Colors.white30
                        : Colors.white12,
              ),
              boxShadow: danger
                  ? [
                      BoxShadow(
                        color: const Color(0xFFEF4565).withOpacity(0.4),
                        blurRadius: 14,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
            child: Icon(icon,
                color: active || danger ? Colors.white : Colors.white54,
                size: 22),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: TextStyle(
              color: active || danger ? Colors.white70 : Colors.white38,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
