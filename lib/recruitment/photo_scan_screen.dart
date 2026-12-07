import 'package:exercise_assist/l10n/app_localizations.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../ai/ai_gateway.dart';
import '../ai/ai_settings_screen.dart';
import '../models/app_state.dart';
import '../shared/network_status.dart';
import 'photo_scan.dart';

/// Picks a photo and returns its bytes (null when cancelled). Replaced in tests.
typedef PhotoPicker = Future<Uint8List?> Function(ImageSource source);

Future<Uint8List?> _defaultPicker(ImageSource source) async {
  // Resized on the device so uploads stay small and fast.
  final file = await ImagePicker().pickImage(
    source: source,
    maxWidth: 1600,
    maxHeight: 1600,
    imageQuality: 80,
  );
  return file?.readAsBytes();
}

/// "Fill from a photo": the user picks a poster / notice / chat screenshot and
/// a free multimodal model reads the meetup details for the recruitment form.
class PhotoScanScreen extends StatefulWidget {
  const PhotoScanScreen({
    super.key,
    required this.formSport,
    this.scanner,
    this.picker,
  });

  /// The sport of the form that opened this screen ('농구', '축구', '런닝').
  final String formSport;
  final PhotoRecruitmentScanner? scanner;
  final PhotoPicker? picker;

  @override
  State<PhotoScanScreen> createState() => _PhotoScanScreenState();
}

class _PhotoScanScreenState extends State<PhotoScanScreen> {
  late final PhotoRecruitmentScanner _scanner =
      widget.scanner ?? PhotoRecruitmentScanner();
  Uint8List? _bytes;
  String _mime = 'image/jpeg';
  bool _busy = false;
  String? _error;
  PhotoScanResult? _result;
  int _generation = 0;

  NetworkStatus? _network;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final network = context.read<AppState>().network;
    if (!identical(network, _network)) {
      _network?.removeListener(_onNetworkChanged);
      _network = network..addListener(_onNetworkChanged);
    }
  }

  /// Connection lost during the AI request: stop the spinner right away.
  void _onNetworkChanged() {
    final network = _network;
    if (!mounted || network == null || network.online || !_busy) return;
    _generation++;
    setState(() {
      _busy = false;
      _error = 'AI가 사진을 읽는 중 인터넷 연결이 끊겼어요. 다시 연결되면 다시 시도를 눌러주세요.';
    });
  }

  @override
  void dispose() {
    _network?.removeListener(_onNetworkChanged);
    _generation++;
    if (widget.scanner == null) _scanner.close();
    super.dispose();
  }

  /// Detects the image type from the file's first bytes (works the same on
  /// Android, iOS and web, whatever the file name is).
  static String _mimeFor(Uint8List b) {
    bool starts(List<int> sig, [int offset = 0]) =>
        b.length >= offset + sig.length &&
        List.generate(sig.length, (i) => b[offset + i]).join(',') ==
            sig.join(',');
    if (starts([0x89, 0x50, 0x4E, 0x47])) return 'image/png';
    if (starts([0x47, 0x49, 0x46])) return 'image/gif';
    if (starts([0x52, 0x49, 0x46, 0x46]) &&
        starts([0x57, 0x45, 0x42, 0x50], 8)) {
      return 'image/webp';
    }
    return 'image/jpeg';
  }

  Future<void> _pick(ImageSource source) async {
    if (_busy) return;
    setState(() => _error = null);
    try {
      final bytes = await (widget.picker ?? _defaultPicker)(source);
      if (bytes == null || !mounted) return; // user cancelled
      if (bytes.isEmpty) {
        setState(
          () => _error = 'That photo could not be opened. Try another one.',
        );
        return;
      }
      if (bytes.length > PhotoRecruitmentScanner.maxBytes) {
        setState(
          () => _error =
              'This photo is too large (max 5 MB). Choose a smaller photo.',
        );
        return;
      }
      setState(() {
        _bytes = bytes;
        _mime = _mimeFor(bytes);
        _result = null;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(
        () => _error = e.code.contains('denied')
            ? 'Photo or camera access was denied. Allow access in your device settings, or fill in the form yourself.'
            : 'Could not open the ${source == ImageSource.camera ? 'camera' : 'gallery'} on this device.',
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'That photo could not be opened. Try another one.',
        );
      }
    }
  }

  /// Built-in English poster so the feature can be tried without a gallery.
  static const samplePoster = 'assets/samples/sample_poster.png';

  Future<void> _useSample() async {
    if (_busy) return;
    try {
      final data = await DefaultAssetBundle.of(context).load(samplePoster);
      if (!mounted) return;
      setState(() {
        _bytes = data.buffer.asUint8List(
          data.offsetInBytes,
          data.lengthInBytes,
        );
        _mime = 'image/png';
        _result = null;
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'The sample poster could not be loaded.');
      }
    }
  }

  Future<void> _scan() async {
    final bytes = _bytes;
    if (bytes == null || _busy) return;
    final app = context.read<AppState>();
    final generation = ++_generation;
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final result = await _scanner.scan(
        bytes,
        mimeType: _mime,
        settings: app.aiSettings.settings,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _result = result;
        if (result.isEmpty) {
          _error =
              'No meetup details were found in this photo. Try a clearer photo of a poster, notice or chat.';
        }
      });
    } on AiFailure catch (e) {
      if (mounted && generation == _generation) {
        setState(() => _error = e.message);
      }
    } catch (_) {
      if (mounted && generation == _generation) {
        setState(
          () => _error =
              'Something went wrong while reading the photo. Please try again.',
        );
      }
    } finally {
      if (mounted && generation == _generation) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final scheme = Theme.of(context).colorScheme;
    final available = widget.scanner != null || app.usesOpenRouter;
    final result = _result;
    return Scaffold(
      appBar: AppBar(title: const AppText('Fill from a photo')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            AppText(
              'Take or choose a photo of a poster, court notice, schedule or chat screenshot. '
              'The AI reads it and fills in the post form for you.',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 10),
            ListenableBuilder(
              listenable: app.aiSettings,
              builder: (context, _) => ActionChip(
                key: const Key('photo-scan-settings'),
                avatar: const Icon(Icons.tune_rounded, size: 18),
                label: AppText(
                  'AI: ${app.aiSettings.settings.modelOption.label} · ${app.aiSettings.settings.language.label}',
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AiSettingsScreen(),
                  ),
                ),
              ),
            ),
            if (!available) ...[
              const SizedBox(height: 10),
              _Notice(
                icon: Icons.cloud_off_outlined,
                text:
                    'Photo reading needs the AI-enabled APK (built with an OpenRouter key). '
                    'You can still fill in the form yourself.',
              ),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.tonalIcon(
                  key: const Key('photo-scan-gallery'),
                  onPressed: _busy || !available
                      ? null
                      : () => _pick(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const AppText('Choose photo'),
                ),
                OutlinedButton.icon(
                  key: const Key('photo-scan-sample'),
                  onPressed: _busy || !available ? null : _useSample,
                  icon: const Icon(Icons.image_outlined),
                  label: const AppText('Try a sample poster'),
                ),
                if (!kIsWeb)
                  FilledButton.tonalIcon(
                    key: const Key('photo-scan-camera'),
                    onPressed: _busy || !available
                        ? null
                        : () => _pick(ImageSource.camera),
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const AppText('Take photo'),
                  ),
              ],
            ),
            if (_bytes != null) ...[
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: Image.memory(
                    _bytes!,
                    key: const Key('photo-scan-preview'),
                    fit: BoxFit.contain,
                    errorBuilder: (context, _, _) => const Padding(
                      padding: EdgeInsets.all(24),
                      child: AppText('This file is not a supported image.'),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const Key('photo-scan-run'),
                onPressed: _busy ? null : _scan,
                icon: const Icon(Icons.auto_awesome_rounded),
                label: AppText(
                  _busy ? 'Reading your photo…' : 'Read details with AI',
                ),
              ),
            ],
            if (_busy) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              _Notice(
                key: const Key('photo-scan-error'),
                icon: Icons.error_outline,
                text: _error!,
                error: true,
              ),
              if (_bytes != null && !_busy)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const Key('photo-scan-retry'),
                    onPressed: _scan,
                    icon: const Icon(Icons.replay),
                    label: const AppText('Try again'),
                  ),
                ),
            ],
            if (result != null && !result.isEmpty) ...[
              const SizedBox(height: 16),
              _ResultCard(result: result, formSport: widget.formSport),
              const SizedBox(height: 12),
              FilledButton.icon(
                key: const Key('photo-scan-apply'),
                onPressed: result.fieldCount == 0
                    ? null
                    : () => Navigator.of(context).pop(result),
                icon: const Icon(Icons.check_rounded),
                label: AppText(
                  result.fieldCount == 0
                      ? 'Nothing to fill'
                      : 'Fill ${result.fieldCount} field${result.fieldCount == 1 ? '' : 's'}',
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result, required this.formSport});
  final PhotoScanResult result;
  final String formSport;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    String two(int n) => n.toString().padLeft(2, '0');
    String time(TimeOfDay t) => '${two(t.hour)}:${two(t.minute)}';
    final d = result.date;
    final rows = <(IconData, String, String)>[
      if (result.sport != null)
        (Icons.sports, 'Sport', PhotoScanResult.sportName(result.sport!)),
      if (result.place != null) (Icons.place_outlined, 'Place', result.place!),
      if (d != null)
        (Icons.event, 'Date', '${d.year}-${two(d.month)}-${two(d.day)}'),
      if (result.start != null)
        (
          Icons.schedule,
          'Time',
          '${time(result.start!)}${result.end == null ? '' : ' – ${time(result.end!)}'}',
        ),
      if (result.minPeople != null || result.maxPeople != null)
        (
          Icons.groups_outlined,
          'People',
          '${result.minPeople ?? '?'} – ${result.maxPeople ?? '?'}',
        ),
      if (result.notes != null) (Icons.notes, 'Notes', result.notes!),
    ];
    final otherSport = result.sport != null && result.sport != formSport;
    return DecoratedBox(
      key: const Key('photo-scan-result'),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const AppText(
              'Found in your photo',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
            ),
            const SizedBox(height: 8),
            for (final (icon, label, value) in rows)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, size: 18, color: scheme.primary),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 64,
                      child: AppText(
                        label,
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    ),
                    Expanded(
                      child: AppText(
                        value,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            if (otherSport)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: AppText(
                  'This photo looks like ${PhotoScanResult.sportName(result.sport!)}, '
                  'but this form is for ${PhotoScanResult.sportName(formSport)}. '
                  'The sport will not change.',
                  style: TextStyle(color: scheme.error),
                ),
              ),
            const SizedBox(height: 6),
            AppText(
              'Check every field before posting. AI can make mistakes.',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({
    super.key,
    required this.icon,
    required this.text,
    this.error = false,
  });
  final IconData icon;
  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = error ? scheme.error : scheme.onSurfaceVariant;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: error
            ? scheme.errorContainer.withValues(alpha: 0.4)
            : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: AppText(text, style: TextStyle(color: color)),
            ),
          ],
        ),
      ),
    );
  }
}
