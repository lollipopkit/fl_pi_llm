import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:flutter_rust_bridge_hooks/flutter_rust_bridge_hooks.dart';

import 'bindgen_environment.dart';
import 'c_build_environment.dart';
import 'prebuilt.dart';

const _prebuiltConfig = PrebuiltRustConfig(
  baseUrl:
      'https://github.com/lollipopkit/fl_pi_llm/releases/download/prebuilt/',
  crateName: 'fl_pi_llm',
  assetName: 'src/rust/frb_generated.io.dart',
);

/// Downloads a verified prebuilt `fl_pi_llm` library for the current target
/// when available, or builds `rust/` from source via Cargo as a fallback.
void main(List<String> args) async {
  await build(args, (input, output) async {
    if (await tryFetchPrebuiltRustAsset(
      input: input,
      output: output,
      config: _prebuiltConfig,
    )) {
      return;
    }

    await FlutterRustBridgeNativeAssetsBuilder(
      cratePath: 'rust',
      extraCargoEnvironmentVariables: {
        ...reproducibleCargoEnvironment(
          environment: Platform.environment,
          packageRoot: Directory.fromUri(input.packageRoot).path,
          isWindows: Platform.isWindows,
          input: input,
        ),
        ...debugBuildCargoEnvironment(
          linkingEnabled: input.config.linkingEnabled,
        ),
        if (input.config.buildCodeAssets)
          ...reproducibleCEnvironment(
            environment: Platform.environment,
            outputDirectory: Directory.fromUri(input.outputDirectory).path,
            targetOS: input.config.code.targetOS,
          ),
        // Only ever non-empty for iOS and Android, the two targets
        // `rquickjs-sys` ships no bindings for. See its own file.
        ...bindgenCrossCompileEnvironment(input),
        ...deploymentTargetEnvironment(input),
      },
    ).run(input: input, output: output);
    // The build script compiles the bundle into the library; cargo's dep-info
    // names only what rustc read, so without this a change to it alone would
    // not run the hook again.
    output.dependencies.add(input.packageRoot.resolve('rust/js/fl_pi_llm.js'));
    output.dependencies.add(
      input.packageRoot.resolve('rust/third_party/miniaudio/asr_capture_linux.c'),
    );
    output.dependencies.add(
      input.packageRoot.resolve('rust/third_party/miniaudio/miniaudio.h'),
    );
  });
}
