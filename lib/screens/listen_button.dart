// زرار الاستماع في قارئ المتون: يشغّل صوت أبيات الصفحة الحالية.
//
// يظهر بجانب زرار "الشرح" في الشريط العلوي لقارئ أي متن، على كل صفحة.
// الضغطة عليه تشغّل المقطع وتفتح مشغّلًا (ورقة سفلية) فيه:
// زر تشغيل/إيقاف كبير، وتحكّم في سرعة التشغيل (0.75x حتى 2x)،
// وزرار تكرار يعيد المقطع الحالي باستمرار (تكرار واحد، يظهر عليه "1").
// التشغيل يتوقف تلقائيًا عند تقليب الصفحة أو عند الخروج من القارئ،
// وإغلاق المشغّل لا يوقف الصوت (يكمل في الخلفية حتى يوقفه يوسف).

import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../data/matn_audio.dart';

/// سرعات التشغيل المتاحة في المشغّل.
const List<double> matnPlaybackSpeeds = [0.75, 1.0, 1.25, 1.5, 2.0];

/// نص سرعة التشغيل كما يظهر في المشغّل، مثل `1.5x`.
String matnSpeedLabel(double speed) {
  final text = speed == speed.truncateToDouble()
      ? speed.truncate().toString()
      : speed.toString();
  return '${text}x';
}

/// اسم المتن كما يظهر في المشغّل.
String matnDisplayName(String matnId) {
  return switch (matnId) {
    'shatibiyyah' => 'الشاطبية',
    'jazariyyah' => 'المقدمة الجزرية',
    'tuhfa' => 'تحفة الأطفال',
    _ => matnId,
  };
}

/// تجريد بسيط فوق مشغّل الصوت، حتى يمكن حقن مشغّل وهمي في الاختبارات.
abstract class MatnAudioPlayer {
  Future<void> play(String assetSourcePath);
  Future<void> pause();
  Future<void> stop();

  /// سرعة التشغيل (1.0 = السرعة الطبيعية).
  Future<void> setPlaybackRate(double rate);

  /// تكرار المقطع الحالي باستمرار (`true`) أو تشغيله مرة واحدة (`false`).
  Future<void> setRepeatOne(bool enabled);

  /// يبث `true` أثناء التشغيل و`false` عند الإيقاف/الانتهاء.
  Stream<bool> get onPlayingChanged;

  void dispose();
}

/// التنفيذ الحقيقي فوق `audioplayers`.
class AudioplayersMatnAudioPlayer implements MatnAudioPlayer {
  AudioplayersMatnAudioPlayer() : _player = AudioPlayer() {
    _player.onPlayerComplete.listen((_) => _setPlaying(false));
    _player.onPlayerStateChanged.listen((state) {
      _setPlaying(state == PlayerState.playing);
    });
  }

  final AudioPlayer _player;
  final _controller = StreamController<bool>.broadcast();
  bool _playing = false;

  @override
  Stream<bool> get onPlayingChanged => _controller.stream;

  @override
  Future<void> play(String assetSourcePath) async {
    await _player.play(AssetSource(assetSourcePath));
    _setPlaying(true);
  }

  @override
  Future<void> pause() async {
    await _player.pause();
    _setPlaying(false);
  }

  @override
  Future<void> stop() async {
    await _player.stop();
    _setPlaying(false);
  }

  @override
  Future<void> setPlaybackRate(double rate) async {
    await _player.setPlaybackRate(rate);
  }

  @override
  Future<void> setRepeatOne(bool enabled) async {
    await _player.setReleaseMode(
      enabled ? ReleaseMode.loop : ReleaseMode.stop,
    );
  }

  void _setPlaying(bool value) {
    if (_playing == value) return;
    _playing = value;
    if (!_controller.isClosed) _controller.add(value);
  }

  @override
  void dispose() {
    _controller.close();
    _player.dispose();
  }
}

/// زرار استماع لأبيات صفحة [page] من متن [matnId].
///
/// إن لم يكن للصفحة مقطع صوتي، لا يظهر الزرار أصلًا.
class MatnListenButton extends StatefulWidget {
  const MatnListenButton({
    super.key,
    required this.matnId,
    required this.page,
    this.audioMap,
    this.player,
  });

  final String matnId;
  final int page;

  /// خريطة الصوت؛ إن لم تُمرَّر تُحمَّل الخريطة المضمّنة.
  final MatnAudioMap? audioMap;

  /// مشغّل الصوت؛ إن لم يُمرَّر يُنشأ مشغّل حقيقي (يُغلق مع الزرار).
  final MatnAudioPlayer? player;

  @override
  State<MatnListenButton> createState() => _MatnListenButtonState();
}

class _MatnListenButtonState extends State<MatnListenButton> {
  late final MatnAudioPlayer _player;
  late final bool _ownsPlayer;
  StreamSubscription<bool>? _sub;
  bool _playing = false;
  bool _failed = false;

  /// سرعة التشغيل المختارة (تبقى كما هي عند تقليب الصفحات).
  double _speed = 1.0;

  /// هل التكرار (مقطع واحد) مفعّل؟
  bool _repeatOne = false;

  /// هل ورقة المشغّل مفتوحة الآن؟
  bool _sheetOpen = false;

  @override
  void initState() {
    super.initState();
    _player = widget.player ?? AudioplayersMatnAudioPlayer();
    _ownsPlayer = widget.player == null;
    _sub = _player.onPlayingChanged.listen((playing) {
      if (mounted) {
        setState(() => _playing = playing);
      }
    });
  }

  @override
  void didUpdateWidget(covariant MatnListenButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    // تقليب الصفحة (أو تبديل المتن) يوقف المقطع الحالي ويغلق المشغّل.
    if (oldWidget.matnId != widget.matnId || oldWidget.page != widget.page) {
      _player.stop();
      _closeSheetIfOpen();
      if (mounted) {
        setState(() {
          _playing = false;
          _failed = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    if (_ownsPlayer) _player.dispose();
    super.dispose();
  }

  void _closeSheetIfOpen() {
    if (_sheetOpen) {
      _sheetOpen = false;
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _applySpeed(double speed) async {
    _speed = speed;
    await _player.setPlaybackRate(speed);
  }

  Future<void> _applyRepeat(bool enabled) async {
    _repeatOne = enabled;
    await _player.setRepeatOne(enabled);
  }

  Future<void> _toggle(MatnAudioClip clip, {bool openSheet = true}) async {
    try {
      if (_playing) {
        await _player.pause();
      } else {
        // طبّق السرعة والتكرار المختارين قبل بدء المقطع.
        await _player.setPlaybackRate(_speed);
        await _player.setRepeatOne(_repeatOne);
        await _player.play(clip.assetSourcePath);
        if (openSheet && mounted && !_sheetOpen) _openPlayerSheet(clip);
      }
      if (mounted) setState(() => _failed = false);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _openPlayerSheet(MatnAudioClip clip) {
    _sheetOpen = true;
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => _MatnPlayerSheet(
        clip: clip,
        matnId: widget.matnId,
        page: widget.page,
        player: _player,
        initialSpeed: _speed,
        initialRepeatOne: _repeatOne,
        onTogglePlay: () => _toggle(clip, openSheet: false),
        onSpeedChanged: (speed) async {
          await _applySpeed(speed);
        },
        onRepeatChanged: (enabled) async {
          await _applyRepeat(enabled);
        },
      ),
    ).then((_) {
      _sheetOpen = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.audioMap != null) {
      return _buildButton(widget.audioMap!);
    }
    return FutureBuilder<MatnAudioMap>(
      future: MatnAudioMap.loadCached(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const SizedBox.shrink();
        }
        return _buildButton(snapshot.data!);
      },
    );
  }

  Widget _buildButton(MatnAudioMap map) {
    final clip = map.clipFor(widget.matnId, widget.page);
    if (clip == null) return const SizedBox.shrink();
    return IconButton(
      icon: Icon(
        _failed
            ? Icons.error_outline
            : _playing
                ? Icons.pause
                : Icons.headphones,
      ),
      tooltip: _failed
          ? 'تعذّر تشغيل الصوت'
          : _playing
              ? 'إيقاف الاستماع'
              : 'استمع إلى أبيات الصفحة — ${clip.reciter}',
      onPressed: () => _toggle(clip),
    );
  }
}

/// ورقة المشغّل السفلية: تشغيل/إيقاف + سرعة + تكرار واحد.
///
/// تظهر عند الضغط على زرار الاستماع، وتبقى السرعة والتكرار كما اختارهما
/// يوسف عند إعادة فتحها (تُحفَظ في حالة الزرار نفسه).
class _MatnPlayerSheet extends StatefulWidget {
  const _MatnPlayerSheet({
    required this.clip,
    required this.matnId,
    required this.page,
    required this.player,
    required this.initialSpeed,
    required this.initialRepeatOne,
    required this.onTogglePlay,
    required this.onSpeedChanged,
    required this.onRepeatChanged,
  });

  final MatnAudioClip clip;
  final String matnId;
  final int page;
  final MatnAudioPlayer player;
  final double initialSpeed;
  final bool initialRepeatOne;
  final VoidCallback onTogglePlay;
  final ValueChanged<double> onSpeedChanged;
  final ValueChanged<bool> onRepeatChanged;

  @override
  State<_MatnPlayerSheet> createState() => _MatnPlayerSheetState();
}

class _MatnPlayerSheetState extends State<_MatnPlayerSheet> {
  late double _speed;
  late bool _repeatOne;
  bool _playing = true;
  StreamSubscription<bool>? _sub;

  @override
  void initState() {
    super.initState();
    _speed = widget.initialSpeed;
    _repeatOne = widget.initialRepeatOne;
    _sub = widget.player.onPlayingChanged.listen((playing) {
      if (mounted) setState(() => _playing = playing);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${matnDisplayName(widget.matnId)} — صفحة ${widget.page}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: 'إغلاق المشغّل',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              Text(
                'القارئ: ${widget.clip.reciter}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              Center(
                child: IconButton(
                  iconSize: 64,
                  color: colorScheme.primary,
                  icon: Icon(
                    _playing
                        ? Icons.pause_circle_filled
                        : Icons.play_circle_fill,
                  ),
                  tooltip: _playing ? 'إيقاف مؤقت' : 'تشغيل',
                  onPressed: widget.onTogglePlay,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'السرعة',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final speed in matnPlaybackSpeeds)
                    ChoiceChip(
                      label: Text(matnSpeedLabel(speed)),
                      selected: _speed == speed,
                      onSelected: (selected) {
                        if (!selected) return;
                        setState(() => _speed = speed);
                        widget.onSpeedChanged(speed);
                      },
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    if (_repeatOne)
                      FilledButton.icon(
                        onPressed: () {
                          setState(() => _repeatOne = false);
                          widget.onRepeatChanged(false);
                        },
                        icon: const Icon(Icons.repeat),
                        label: const Text('تكرار المقطع'),
                      )
                    else
                      OutlinedButton.icon(
                        onPressed: () {
                          setState(() => _repeatOne = true);
                          widget.onRepeatChanged(true);
                        },
                        icon: const Icon(Icons.repeat),
                        label: const Text('تكرار المقطع'),
                      ),
                    if (_repeatOne)
                      PositionedDirectional(
                        top: -8,
                        end: -8,
                        child: Container(
                          key: const Key('repeat-one-badge'),
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: colorScheme.primary,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: colorScheme.surface,
                              width: 2,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '1',
                            style: TextStyle(
                              color: colorScheme.onPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
