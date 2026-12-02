import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import '../state/app_state.dart';
import '../data/app_fonts.dart';

class VerseSharePage extends StatefulWidget {
  const VerseSharePage({
    super.key,
    required this.state,
    required this.text,
    required this.reference,
    this.edition = '',
    this.shareAction,
  });
  final AppState state;
  final String text, reference, edition;
  final Future<ShareResult> Function(ShareParams)? shareAction;
  @override
  State<VerseSharePage> createState() => _VerseSharePageState();
}

class _VerseSharePageState extends State<VerseSharePage> {
  final preview = GlobalKey();
  int background = 0;
  late String font = widget.state.appFont == 'system'
      ? 'classic'
      : widget.state.appFont;
  bool story = true, lightText = false, busy = false;
  Uint8List? photo;
  static const assets = [
    'verse-sunrise.png',
    'verse-lake.png',
    'verse-leaves.png',
  ];
  static const colors = [
    Color(0xFF542C3B),
    Color(0xFF143F42),
    Color(0xFFF3E6D2),
    Color(0xFF22223B),
  ];
  AppState get state => widget.state;

  Future<void> choosePhoto() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 90,
        requestFullMetadata: false,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        photo = bytes;
        background = -1;
        lightText = true;
      });
    } catch (_) {
      showError('Photo unavailable. Please try another image.');
    }
  }

  void showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(state.t(message))));
    }
  }

  Future<void> share({bool textOnly = false}) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final box = context.findRenderObject() as RenderBox?;
      final origin = box == null
          ? null
          : box.localToGlobal(Offset.zero) & box.size;
      if (textOnly) {
        await (widget.shareAction ?? SharePlus.instance.share)(
          ShareParams(
            text:
                '${widget.text}\n\n${widget.reference}${widget.edition.isEmpty ? '' : ' · ${widget.edition}'}',
            title: widget.reference,
            sharePositionOrigin: origin,
          ),
        );
      } else {
        if (preview.currentContext != null) {
          await Scrollable.ensureVisible(preview.currentContext!, alignment: 0);
        }
        await WidgetsBinding.instance.endOfFrame;
        final boundary =
            preview.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final image = await renderVerseCard(boundary, story: story);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        if (bytes == null) throw StateError('Image export failed');
        await (widget.shareAction ?? SharePlus.instance.share)(
          ShareParams(
            files: [
              XFile.fromData(bytes.buffer.asUint8List(), mimeType: 'image/png'),
            ],
            fileNameOverrides: ['SabbathLight-verse.png'],
            title: widget.reference,
            sharePositionOrigin: origin,
          ),
        );
      }
    } catch (_) {
      showError('Sharing is unavailable. Please try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final asset = background >= 0 && background < assets.length
        ? 'assets/images/${assets[background]}'
        : null;
    final color = background >= assets.length
        ? colors[background - assets.length]
        : colors.first;
    return Scaffold(
      appBar: AppBar(title: Text(state.t('Share verse'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth:
                      (MediaQuery.sizeOf(context).height *
                              .46 *
                              (story ? 9 / 16 : 1))
                          .clamp(160.0, 420.0),
                ),
                child: RepaintBoundary(
                  key: preview,
                  child: VerseCard(
                    text: widget.text,
                    reference: widget.reference,
                    edition: widget.edition,
                    story: story,
                    fontFamily: appFontOption(font).family!,
                    asset: asset,
                    photo: background == -1 ? photo : null,
                    color: color,
                    lightText: lightText,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ChoiceChip(
                  label: Text(state.t('Story · 9:16')),
                  selected: story,
                  onSelected: (_) => setState(() => story = true),
                ),
                ChoiceChip(
                  label: Text(state.t('Square · 1:1')),
                  selected: !story,
                  onSelected: (_) => setState(() => story = false),
                ),
                FilterChip(
                  label: Text(state.t('Light text')),
                  selected: lightText,
                  onSelected: (value) => setState(() => lightText = value),
                ),
              ],
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: font,
              isExpanded: true,
              decoration: InputDecoration(labelText: state.t('Verse font')),
              items: [
                for (final option in appFonts.where(
                  (font) => font.family != null,
                ))
                  DropdownMenuItem(
                    value: option.id,
                    child: Text(
                      state.t(option.label),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: option.family),
                    ),
                  ),
              ],
              onChanged: busy
                  ? null
                  : (value) {
                      if (value != null) setState(() => font = value);
                    },
            ),
            const SizedBox(height: 14),
            Text(
              state.t('Background'),
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (var i = 0; i < assets.length + colors.length; i++)
                  Semantics(
                    label: state.t(
                      i < assets.length
                          ? ['Sunrise', 'Still waters', 'Olive leaves'][i]
                          : 'Color {number}',
                      {'number': i - assets.length + 1},
                    ),
                    selected: background == i,
                    button: true,
                    child: InkWell(
                      onTap: () => setState(() {
                        background = i;
                        lightText = i == 1 || i == 3 || i == 4 || i == 6;
                      }),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        width: 58,
                        height: 72,
                        decoration: BoxDecoration(
                          color: i < assets.length
                              ? null
                              : colors[i - assets.length],
                          image: i < assets.length
                              ? DecorationImage(
                                  image: AssetImage(
                                    'assets/images/${assets[i]}',
                                  ),
                                  fit: BoxFit.cover,
                                )
                              : null,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: background == i
                                ? Theme.of(context).colorScheme.primary
                                : Colors.transparent,
                            width: 3,
                          ),
                        ),
                        child: background == i
                            ? Icon(
                                Icons.check_circle_rounded,
                                color: lightText
                                    ? Colors.white
                                    : const Color(0xFF542C3B),
                              )
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: busy ? null : choosePhoto,
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(state.t('Choose a photo')),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: busy ? null : share,
              icon: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.share_rounded),
              label: Text(state.t('Share image')),
            ),
            TextButton(
              onPressed: busy ? null : () => share(textOnly: true),
              child: Text(state.t('Share text only')),
            ),
          ],
        ),
      ),
    );
  }
}

/// The exact preview is exported. Text scales down to preserve the whole verse.
class VerseCard extends StatelessWidget {
  const VerseCard({
    super.key,
    required this.text,
    required this.reference,
    required this.edition,
    required this.story,
    this.fontFamily = 'serif',
    this.asset,
    this.photo,
    required this.color,
    required this.lightText,
  });
  final String text, reference, edition, fontFamily;
  final bool story, lightText;
  final String? asset;
  final Uint8List? photo;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final foreground = lightText
        ? const Color(0xFFFFF8EB)
        : const Color(0xFF302331);
    final ImageProvider? image = photo != null
        ? MemoryImage(photo!)
        : asset != null
        ? AssetImage(asset!)
        : null;
    return AspectRatio(
      aspectRatio: story ? 9 / 16 : 1,
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: 360,
          height: story ? 640 : 360,
          child: LayoutBuilder(
            builder: (context, constraints) => Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: color),
                if (image != null)
                  Image(
                    image: image,
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                if (image != null)
                  ColoredBox(
                    color: (lightText ? Colors.black : Colors.white).withValues(
                      alpha: photo != null ? .48 : .20,
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: constraints.maxWidth * .09,
                    vertical: constraints.maxHeight * .1,
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.format_quote_rounded,
                        size: 32,
                        color: foreground,
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, bounds) {
                            final base = TextStyle(
                              inherit: false,
                              fontWeight: FontWeight.w400,
                              letterSpacing: 0,
                              fontFamily: fontFamily,
                              color: foreground,
                              fontSize: story ? 28 : 25,
                              height: 1.5,
                            );
                            final painter = TextPainter(
                              textDirection: Directionality.of(context),
                              locale: Localizations.maybeLocaleOf(context),
                              textAlign: TextAlign.center,
                              textScaler: TextScaler.noScaling,
                            );
                            var low = 1.0, high = base.fontSize!;
                            for (var i = 0; i < 12; i++) {
                              final size = (low + high) / 2;
                              painter.text = TextSpan(
                                text: text,
                                style: base.copyWith(fontSize: size),
                              );
                              painter.layout(maxWidth: bounds.maxWidth);
                              if (painter.height <= bounds.maxHeight - 4) {
                                low = size;
                              } else {
                                high = size;
                              }
                            }
                            painter.dispose();
                            return Center(
                              child: Text(
                                text,
                                textAlign: TextAlign.center,
                                textScaler: TextScaler.noScaling,
                                style: base.copyWith(fontSize: low),
                                locale: Localizations.maybeLocaleOf(context),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        reference,
                        textAlign: TextAlign.center,
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontSize: 16,
                          height: 1.4,
                          color: foreground,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (edition.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            edition,
                            textAlign: TextAlign.center,
                            textScaler: TextScaler.noScaling,
                            style: TextStyle(
                              fontSize: 12,
                              color: foreground,
                              height: 1.4,
                            ),
                          ),
                        ),
                      const SizedBox(height: 18),
                      Text(
                        'SabbathLight',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontSize: 10,
                          letterSpacing: 3,
                          color: foreground,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Round the export to exact social-card dimensions despite fractional layout pixels.
Future<ui.Image> renderVerseCard(
  RenderRepaintBoundary boundary, {
  required bool story,
}) async {
  final image = await boundary.toImage(pixelRatio: 1080 / boundary.size.width);
  final height = story ? 1920 : 1080;
  if (image.width == 1080 && image.height == height) return image;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawImageRect(
    image,
    Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
    Rect.fromLTWH(0, 0, 1080, height.toDouble()),
    Paint()..filterQuality = FilterQuality.high,
  );
  final picture = recorder.endRecording();
  final result = await picture.toImage(1080, height);
  picture.dispose();
  image.dispose();
  return result;
}
