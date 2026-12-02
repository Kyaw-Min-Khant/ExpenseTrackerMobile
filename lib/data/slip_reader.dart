// Payment slip photo → expense draft, read by the backend's AI (POST /expenses/scan).
import 'package:image_picker/image_picker.dart';

import 'api.dart';
import 'models.dart';

class SlipReader {
  SlipReader(this.api);

  final Api api;

  /// Picks a photo and has the server read it. Null when the user cancels the picker.
  Future<SlipDraft?> scan(ImageSource source) async {
    final file = await ImagePicker().pickImage(source: source, maxWidth: 1280, imageQuality: 80);
    if (file == null) return null;
    return api.scanSlip(await file.readAsBytes());
  }
}
