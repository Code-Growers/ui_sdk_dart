import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:jaspr/dom.dart';
import 'package:jaspr/jaspr.dart';
import 'package:ui_sdk_jaspr/ui_sdk_jaspr.dart';

@client
class ImageCropperDemo extends StatefulComponent {
  const ImageCropperDemo({super.key});
  @override
  State<ImageCropperDemo> createState() => _Demo();
}

class _Demo extends State<ImageCropperDemo> {
  static const src = 'ui-sdk-launch.webp';
  final c = ImageCropperController(width: 1920, height: 1080);
  String? png, error;
  bool exporting = false;
  Future<void> export() async {
    if (exporting) return;
    setState(() {
      exporting = true;
      error = null;
    });
    try {
      final response = await http.get(Uri.base.resolve(src));
      if (response.statusCode != 200) throw StateError('Image unavailable');
      final bytes = c.cropPng(response.bodyBytes);
      if (mounted)
        setState(() => png = 'data:image/png;base64,${base64Encode(bytes)}');
    } catch (_) {
      if (mounted) setState(() => error = 'Could not export the crop.');
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  @override
  Component build(BuildContext context) => div([
    SdkImageCropper(
      id: 'build-crop',
      label: 'UI SDK launch image',
      src: src,
      controller: c,
    ),
    button(type: ButtonType.button, disabled: exporting, onClick: export, [
      .text('Export crop'),
    ]),
    if (png case final url?)
      a(
        href: url,
        attributes: {'download': 'crop.png'},
        [.text('Download PNG')],
      ),
    if (error case final message?)
      p(attributes: {'role': 'alert'}, [.text(message)]),
  ]);
}
