import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:slh_app/src/cli_profile_assets.dart';

void main() {
  late Directory temp;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('slh-profile-assets-');
  });

  tearDown(() {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  test('explicit model profile path wins and missing path is rejected', () {
    final promptFile = File(
      '${temp.path}${Platform.pathSeparator}prompts'
      '${Platform.pathSeparator}prompt_profiles.json',
    )..createSync(recursive: true);
    final explicit = File(
      '${temp.path}${Platform.pathSeparator}custom-profiles.json',
    )..writeAsStringSync('{}');

    expect(
      resolveCliModelProfilesFile(promptFile, explicitPath: explicit.path).path,
      explicit.path,
    );
    expect(
      () => resolveCliModelProfilesFile(
        promptFile,
        explicitPath:
            '${temp.path}${Platform.pathSeparator}missing-profiles.json',
      ),
      throwsFormatException,
    );
  });

  test('model profiles resolve beside the prompt assets directory', () {
    final promptsDir = Directory('${temp.path}${Platform.pathSeparator}prompts')
      ..createSync(recursive: true);
    final promptFile = File(
      '${promptsDir.path}${Platform.pathSeparator}prompt_profiles.json',
    )..writeAsStringSync('{}');

    expect(
      () => resolveCliModelProfilesFile(promptFile, explicitPath: ''),
      throwsFormatException,
    );
    final sibling = File(
      '${temp.path}${Platform.pathSeparator}model_profiles.json',
    )..writeAsStringSync('{}');
    expect(
      resolveCliModelProfilesFile(promptFile, explicitPath: '').path,
      sibling.path,
    );
  });
}
