import 'dart:convert';
import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

const _evidenceDirectoryVariable = 'SUelosAR_LOCALITY_EVIDENCE_DIR';

Future<void> main() async {
  final evidenceDirectory = Platform.environment[_evidenceDirectoryVariable];
  await integrationDriver(
    onScreenshot: _saveScreenshot,
    responseDataCallback: (data) async {
      if (evidenceDirectory == null || evidenceDirectory.isEmpty) {
        await writeResponseData(data);
        return;
      }
      final directory = Directory(evidenceDirectory);
      await directory.create(recursive: true);
      await File(
        '${directory.path}${Platform.pathSeparator}integration-report.json',
      ).writeAsString(const JsonEncoder.withIndent('  ').convert(data));
    },
    writeResponseOnFailure: true,
  );
}

Future<bool> _saveScreenshot(
  String name,
  List<int> bytes, [
  Map<String, Object?>? args,
]) async {
  final evidenceDirectory = Platform.environment[_evidenceDirectoryVariable];
  if (evidenceDirectory == null || evidenceDirectory.isEmpty) {
    throw StateError('Set $_evidenceDirectoryVariable for test screenshots.');
  }
  final directory = Directory(evidenceDirectory);
  await directory.create(recursive: true);
  final safeName = name.replaceAll(RegExp(r'[^A-Za-z0-9_.-]'), '_');
  await File('${directory.path}${Platform.pathSeparator}$safeName.png')
      .writeAsBytes(bytes, flush: true);
  return true;
}
