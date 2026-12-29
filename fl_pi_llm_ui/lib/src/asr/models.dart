import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm/fl_pi_llm.dart';
import 'package:flutter/widgets.dart';
import 'package:fl_pi_llm_ui/src/store/stores.dart';
import 'package:path_provider/path_provider.dart';

/// One speech recognition language offered by TinyASR.
final class AsrLang {
  const AsrLang({
    required this.code,
    required this.nativeName,
    required this.pack,
    required this.packMiB,
  });

  /// Exact language code passed to `tinyasr` (`zh-Hans`, `en`, `ja`, ...).
  final String code;

  /// Endonym shown in pickers so users recognize their language in any UI locale.
  final String nativeName;

  /// Model pack stem (`zh` -> `zh.tzf.gz` / `zh.tzf`).
  final String pack;

  /// Approximate compressed download size of `<pack>.tzf.gz` in MiB.
  final double packMiB;

  String get gzFileName => '$pack.tzf.gz';
  String get rawFileName => '$pack.tzf';
}

/// Active download progress for one ASR pack + shared dependencies.
final class AsrDownloadProgress {
  const AsrDownloadProgress({
    required this.langCode,
    required this.received,
    required this.total,
  });

  final String langCode;
  final int received;
  final int total;

  double? get fraction => total > 0 ? (received / total).clamp(0.0, 1.0) : null;
}

/// Resolved uncompressed model files ready for [LlmAsr.start].
final class AsrModelFiles {
  const AsrModelFiles({
    required this.asrPath,
    required this.vadPath,
    required this.paraPath,
  });

  final String asrPath;
  final String vadPath;
  final String? paraPath;
}

/// On-demand download and cache manager for TinyASR runtime models.
final class AsrModelManager {
  AsrModelManager._();

  static const defaultBaseUrl =
      'https://huggingface.co/TelegramMessenger/TinyASR/resolve/main/models';

  static const vadGz = 'silero_vad.onnx.gz';
  static const vadRaw = 'silero_vad.onnx';
  static const vadMiB = 1.8;

  static const paraGz = 'tinypar.tpar.gz';
  static const paraRaw = 'tinypar.tpar';
  static const paraMiB = 0.7;

  /// Languages available for on-demand download (shared packs are deduplicated
  /// on disk automatically).
  static const languages = <AsrLang>[
    AsrLang(code: 'zh-Hans', nativeName: '简体中文', pack: 'zh', packMiB: 35.5),
    AsrLang(code: 'zh-Hant', nativeName: '繁體中文', pack: 'zh', packMiB: 35.5),
    AsrLang(code: 'yue', nativeName: '粵語', pack: 'yue', packMiB: 37.9),
    AsrLang(code: 'en', nativeName: 'English', pack: 'en-ru-uk', packMiB: 31.9),
    AsrLang(code: 'ja', nativeName: '日本語', pack: 'ja', packMiB: 37.0),
    AsrLang(code: 'ko', nativeName: '한국어', pack: 'ko', packMiB: 36.0),
    AsrLang(code: 'fr', nativeName: 'Français', pack: 'fr-de', packMiB: 30.8),
    AsrLang(code: 'de', nativeName: 'Deutsch', pack: 'fr-de', packMiB: 30.8),
    AsrLang(code: 'es', nativeName: 'Español', pack: 'en-es-it-pt', packMiB: 30.7),
    AsrLang(code: 'pt', nativeName: 'Português', pack: 'en-es-it-pt', packMiB: 30.7),
    AsrLang(code: 'it', nativeName: 'Italiano', pack: 'en-es-it-pt', packMiB: 30.7),
    AsrLang(code: 'ru', nativeName: 'Русский', pack: 'en-ru-uk', packMiB: 31.9),
    AsrLang(code: 'uk', nativeName: 'Українська', pack: 'en-ru-uk', packMiB: 31.9),
    AsrLang(code: 'nl', nativeName: 'Nederlands', pack: 'nl-sv-no-da-is-af', packMiB: 36.5),
    AsrLang(code: 'tr', nativeName: 'Türkçe', pack: 'tr-az', packMiB: 29.9),
    AsrLang(code: 'az', nativeName: 'Azərbaycanca', pack: 'tr-az', packMiB: 29.9),
    AsrLang(code: 'id', nativeName: 'Bahasa Indonesia', pack: 'id-ms', packMiB: 29.9),
    AsrLang(code: 'fa', nativeName: 'فارسی', pack: 'fa', packMiB: 34.2),
    AsrLang(code: 'ar', nativeName: 'العربية', pack: 'ar', packMiB: 29.8),
    AsrLang(code: 'vi', nativeName: 'Tiếng Việt', pack: 'vi', packMiB: 35.1),
    AsrLang(code: 'th', nativeName: 'ไทย', pack: 'th-lo', packMiB: 35.1),
    AsrLang(code: 'hi', nativeName: 'हिन्दी', pack: 'hi-mr-ur', packMiB: 30.4),
    AsrLang(code: 'pl', nativeName: 'Polski', pack: 'pl-cs-sk', packMiB: 30.3),
  ];

  /// Test hook: overrides the storage directory.
  @visibleForTesting
  static Future<Directory> Function()? directoryOverride;

  /// Test hook: overrides the HTTP client used for downloads.
  @visibleForTesting
  static Dio? dioOverride;

  /// Notifies listeners whenever downloaded models or active language change.
  static final changes = ValueNotifier<int>(0);

  /// Non-null while a model download is in progress.
  static final download = ValueNotifier<AsrDownloadProgress?>(null);

  static CancelToken? _cancelToken;
  static Future<AsrModelFiles>? _inFlight;
  static String? _inFlightPack;

  static void _bump() => changes.value++;

  static AsrLang byCode(String code) {
    final normalized = code.trim().toLowerCase();
    for (final l in languages) {
      if (l.code.toLowerCase() == normalized) return l;
    }
    return languages.firstWhere((l) => l.code == 'en');
  }

  /// Picks the default [AsrLang] matching [locale].
  static AsrLang defaultForLocale(Locale locale) {
    final lang = locale.languageCode.toLowerCase();
    if (lang == 'zh') {
      final script = locale.scriptCode?.toLowerCase();
      final country = locale.countryCode?.toUpperCase();
      if (script == 'hant' || country == 'TW' || country == 'HK' || country == 'MO') {
        return byCode('zh-Hant');
      }
      return byCode('zh-Hans');
    }
    for (final l in languages) {
      if (l.code.toLowerCase() == lang) return l;
    }
    return byCode('en');
  }

  /// Currently active [AsrLang]: stored selection, or derived from [locale].
  static AsrLang activeLang(Locale locale) {
    final stored = LlmStores.llm.asrLang.get().trim();
    if (stored.isNotEmpty) {
      for (final l in languages) {
        if (l.code == stored) return l;
      }
    }
    return defaultForLocale(locale);
  }

  static void setActiveLang(String code) {
    LlmStores.llm.asrLang.set(code);
    _bump();
  }

  static String resolvedBaseUrl() {
    final custom = LlmStores.llm.asrMirror.get().trim();
    if (custom.isEmpty) return defaultBaseUrl;
    final uri = Uri.tryParse(custom);
    if (uri == null ||
        (uri.scheme != 'https' && uri.scheme != 'http') ||
        uri.host.isEmpty) {
      return defaultBaseUrl;
    }
    return custom.endsWith('/') ? custom.substring(0, custom.length - 1) : custom;
  }

  static Future<Directory> modelsDir() async {
    if (directoryOverride != null) {
      final dir = await directoryOverride!();
      if (!dir.existsSync()) await dir.create(recursive: true);
      return dir;
    }
    final support = await getApplicationSupportDirectory();
    final dir = Directory('${support.path}${Platform.pathSeparator}fl_pi_llm${Platform.pathSeparator}asr');
    if (!dir.existsSync()) await dir.create(recursive: true);
    return dir;
  }

  static File _file(Directory dir, String name) =>
      File('${dir.path}${Platform.pathSeparator}$name');

  static bool _isReadyFile(File f) => f.existsSync() && f.lengthSync() > 0;

  /// Returns the ready model paths for [lang], or null if not yet downloaded.
  static Future<AsrModelFiles?> installedFiles(AsrLang lang) async {
    final dir = await modelsDir();
    final asr = _file(dir, lang.rawFileName);
    final vad = _file(dir, vadRaw);
    if (!_isReadyFile(asr) || !_isReadyFile(vad)) return null;
    final para = _file(dir, paraRaw);
    return AsrModelFiles(
      asrPath: asr.path,
      vadPath: vad.path,
      paraPath: _isReadyFile(para) ? para.path : null,
    );
  }

  /// Approximate MiB still needed to download [lang] (0 if already installed).
  static Future<double> pendingDownloadMiB(AsrLang lang) async {
    final dir = await modelsDir();
    var mib = 0.0;
    if (!_isReadyFile(_file(dir, vadRaw))) mib += vadMiB;
    if (!_isReadyFile(_file(dir, paraRaw))) mib += paraMiB;
    if (!_isReadyFile(_file(dir, lang.rawFileName))) mib += lang.packMiB;
    return mib;
  }

  /// Pack stems currently present on disk (e.g. `{'zh', 'en-ru-uk'}`).
  static Future<Set<String>> installedPacks() async {
    final dir = await modelsDir();
    final out = <String>{};
    if (!dir.existsSync()) return out;
    await for (final entity in dir.list()) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (name.endsWith('.tzf') && entity.lengthSync() > 0) {
        out.add(name.substring(0, name.length - 4));
      }
    }
    return out;
  }

  /// Cancels any active model download.
  static void cancelDownload() {
    _cancelToken?.cancel('cancelled');
  }

  /// Downloads and decompresses any missing files required for [lang].
  static Future<AsrModelFiles> ensureInstalled(AsrLang lang) {
    final existing = _inFlight;
    if (existing != null) {
      if (_inFlightPack == lang.pack) return existing;
      throw StateError('Another speech model download is already in progress');
    }
    _inFlightPack = lang.pack;
    final cancel = CancelToken();
    _cancelToken = cancel;
    final future = _downloadAll(lang, cancel).whenComplete(() {
      _inFlight = null;
      _inFlightPack = null;
      if (identical(_cancelToken, cancel)) _cancelToken = null;
      download.value = null;
    });
    _inFlight = future;
    return future;
  }

  static Future<AsrModelFiles> _downloadAll(
    AsrLang lang,
    CancelToken cancel,
  ) async {
    final dir = await modelsDir();
    if (cancel.isCancelled) {
      throw DioException.requestCancelled(
        requestOptions: RequestOptions(path: ''),
        reason: 'cancelled',
      );
    }
    final base = resolvedBaseUrl();
    final ownedDio = dioOverride == null;
    final dio = dioOverride ??
        Dio(BaseOptions(
          connectTimeout: const Duration(seconds: 20),
          receiveTimeout: const Duration(minutes: 5),
        ));

    try {
      final tasks = <(String gz, String raw, double mib)>[
        if (!_isReadyFile(_file(dir, vadRaw))) (vadGz, vadRaw, vadMiB),
        if (!_isReadyFile(_file(dir, paraRaw))) (paraGz, paraRaw, paraMiB),
        if (!_isReadyFile(_file(dir, lang.rawFileName)))
          (lang.gzFileName, lang.rawFileName, lang.packMiB),
      ];

      if (tasks.isEmpty) {
        return (await installedFiles(lang))!;
      }

      final estTotalBytes =
          (tasks.fold<double>(0, (s, t) => s + t.$3) * 1024 * 1024).round();
      var completedBytes = 0;

      download.value = AsrDownloadProgress(
        langCode: lang.code,
        received: 0,
        total: estTotalBytes,
      );

      for (final (gz, raw, mib) in tasks) {
        final url = '$base/$gz';
        final gzTmp = _file(dir, '$raw.tmp.gz');
        final rawTmp = _file(dir, '$raw.tmp');
        final dest = _file(dir, raw);
        final taskEst = (mib * 1024 * 1024).round();
        var taskTotal = taskEst;
        try {
          await dio.download(
            url,
            gzTmp.path,
            cancelToken: cancel,
            deleteOnError: true,
            // Request raw `.gz` bytes without transparent HTTP auto-gunzip.
            options: Options(headers: const {HttpHeaders.acceptEncodingHeader: 'identity'}),
            onReceiveProgress: (count, total) {
              if (total > 0) taskTotal = total;
              final currentTotal = completedBytes +
                  taskTotal +
                  tasks
                      .skipWhile((t) => t.$2 != raw)
                      .skip(1)
                      .fold<int>(0, (s, t) => s + (t.$3 * 1024 * 1024).round());
              download.value = AsrDownloadProgress(
                langCode: lang.code,
                received: completedBytes + count,
                total: currentTotal > 0 ? currentTotal : estTotalBytes,
              );
            },
          );
          if (cancel.isCancelled) {
            throw DioException.requestCancelled(
              requestOptions: RequestOptions(path: url),
              reason: 'cancelled',
            );
          }
          // Stream-gunzip into a temporary file, then atomically replace dest.
          final sink = rawTmp.openWrite();
          try {
            await gzTmp.openRead().transform(gzip.decoder).pipe(sink);
          } catch (_) {
            try {
              await sink.close();
            } catch (_) {}
            rethrow;
          }
          if (cancel.isCancelled) {
            throw DioException.requestCancelled(
              requestOptions: RequestOptions(path: url),
              reason: 'cancelled',
            );
          }
          if (!rawTmp.existsSync() || rawTmp.lengthSync() == 0) {
            throw StateError('Decompressed ASR model $raw is empty');
          }
          await rawTmp.rename(dest.path);
          completedBytes += taskTotal;
        } catch (_) {
          if (rawTmp.existsSync()) {
            try {
              await rawTmp.delete();
            } catch (_) {}
          }
          rethrow;
        } finally {
          if (gzTmp.existsSync()) {
            try {
              await gzTmp.delete();
            } catch (_) {}
          }
        }
      }

      _bump();
      final files = await installedFiles(lang);
      if (files == null) {
        throw StateError('ASR model files missing after download');
      }
      return files;
    } finally {
      if (ownedDio) dio.close();
    }
  }

  /// Deletes the downloaded pack for [pack] (and unloads cached models).
  static Future<void> deletePack(String pack) async {
    await LlmAsr.unloadModels();
    final dir = await modelsDir();
    final f = _file(dir, '$pack.tzf');
    if (f.existsSync()) await f.delete();
    _bump();
  }

  /// Deletes all downloaded ASR models (including shared VAD / tinypar).
  static Future<void> clearAll() async {
    await LlmAsr.unloadModels();
    final dir = await modelsDir();
    if (dir.existsSync()) {
      await for (final entity in dir.list()) {
        try {
          await entity.delete(recursive: true);
        } catch (e) {
          Loggers.app.warning('Delete ASR file ${entity.path}', e);
        }
      }
    }
    _bump();
  }
}
