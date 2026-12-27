import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:mangabaka_app/features/transfer/widgets/transfer_labels.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Files in and out of the app, through the system's own dialogs.
class TransferFiles {
  const TransferFiles();

  /// Empty when nothing was picked.
  Future<List<(String name, Uint8List bytes)>> pick(
    List<String> extensions, {
    bool several = false,
  }) async {
    final title = TransferLabels.tr('import_open_file');
    final files = several
        ? await FilePicker.pickFiles(
            type: FileType.custom,
            allowedExtensions: extensions,
            dialogTitle: title,
          )
        : [
            ?await FilePicker.pickFile(
              type: FileType.custom,
              allowedExtensions: extensions,
              dialogTitle: title,
            ),
          ];
    return [for (final f in files) (f.name, await f.readAsBytes())];
  }

  /// False when the dialog was closed without saving.
  Future<bool> save(String name, Uint8List bytes, String mimeType) async =>
      await FilePicker.saveFile(
        fileName: name,
        bytes: bytes,
        mimeType: mimeType,
      ) !=
      null;

  Future<void> share(String name, Uint8List bytes, String mimeType) async {
    final file = File(p.join((await getTemporaryDirectory()).path, name));
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mimeType)],
        subject: TransferLabels.tr('share_subject_library'),
      ),
    );
  }
}
