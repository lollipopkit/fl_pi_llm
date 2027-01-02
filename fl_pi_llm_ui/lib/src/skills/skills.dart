import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:fl_lib/fl_lib.dart';
import 'package:fl_pi_llm/fl_pi_llm.dart';
import 'package:fl_pi_llm_ui/src/skills/discover.dart';
import 'package:fl_pi_llm_ui/src/skills/fetch.dart';
import 'package:fl_pi_llm_ui/src/skills/source.dart';
import 'package:flutter/foundation.dart';

/// A skill on this device: in its directory under [Skills.root], with what
/// the lock knows of it.
final class InstalledSkill {
  const InstalledSkill({
    required this.dir,
    required this.name,
    required this.description,
    required this.source,
    required this.skillPath,
    required this.hash,
    required this.installedAt,
    required this.updatedAt,
    this.enabled = true,
    this.updateAvailable = false,
  });

  /// Its directory's name: what the model asks for it by.
  final String dir;
  final String name;
  final String description;
  final SkillSource? source;

  /// Its SKILL.md's path in [source].
  final String skillPath;

  /// SHA-256 of its files, as `npx skills` computes it: an update is one
  /// whose files hash differently.
  final String hash;
  final DateTime installedAt;
  final DateTime updatedAt;
  final bool enabled;

  /// The last [Skills.check] found its source changed; [Skills.update]
  /// installs it.
  final bool updateAvailable;

  /// Shipped with the app: switched off rather than removed, and updated with
  /// the app rather than from a source.
  bool get builtin => source is BuiltinSource;

  InstalledSkill copyWith({bool? enabled, bool? updateAvailable}) => InstalledSkill(
    dir: dir,
    name: name,
    description: description,
    source: source,
    skillPath: skillPath,
    hash: hash,
    installedAt: installedAt,
    updatedAt: updatedAt,
    enabled: enabled ?? this.enabled,
    updateAvailable: updateAvailable ?? this.updateAvailable,
  );

  factory InstalledSkill.fromJson(String dir, Map<String, Object?> j) => InstalledSkill(
    dir: dir,
    name: j['name'] as String? ?? dir,
    description: j['description'] as String? ?? '',
    source: switch (j['source']) {
      final Map m => SkillSource.fromJson(m.cast()),
      _ => null,
    },
    skillPath: j['skillPath'] as String? ?? 'SKILL.md',
    hash: j['hash'] as String? ?? '',
    installedAt: DateTime.tryParse(j['installedAt'] as String? ?? '') ?? DateTime.now(),
    updatedAt: DateTime.tryParse(j['updatedAt'] as String? ?? '') ?? DateTime.now(),
    enabled: j['enabled'] as bool? ?? true,
    updateAvailable: j['updateAvailable'] as bool? ?? false,
  );

  Map<String, Object?> toJson() => {
    'name': name,
    'description': description,
    'source': ?source?.toJson(),
    'skillPath': skillPath,
    'hash': hash,
    'installedAt': installedAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
    'enabled': enabled,
    if (updateAvailable) 'updateAvailable': true,
  };
}

/// The skills installed on this device: plain files, one directory each, as
/// `npx skills` leaves them, and a lock beside them saying where each came
/// from. Not in the database: an app syncs them through [export] and
/// [import].
abstract final class Skills {
  /// A skill's files past these are refused, as the CLI refuses an archive.
  static const maxSkillBytes = 25 * 1024 * 1024;
  static const maxSkillFiles = 1000;

  static String? _root;

  /// `skills/` in the app's documents. Throws before the app has set
  /// [Paths] up; [all] is empty then instead.
  static String get root => _root ??= '${Paths.doc}/skills';

  static bool get _hasRoot {
    try {
      root;
      return true;
    } catch (_) {
      return false;
    }
  }

  @visibleForTesting
  static set root(String dir) {
    _root = dir;
    _lock = null;
    _checkedAt = null;
  }

  static const _lockName = '.lock.json';

  /// Notified when one is installed, removed, updated or switched.
  static final changes = RNode();

  static Map<String, InstalledSkill>? _lock;

  /// When [check] last ran to the end.
  static DateTime? _checkedAt;

  static Map<String, InstalledSkill> get _skills => _lock ??= _readLock();

  static Map<String, InstalledSkill> _readLock() {
    _lockUnreadable = false;
    if (!_hasRoot) return {};
    final f = File('$root/$_lockName');
    if (!f.existsSync()) return {};
    try {
      final j = (jsonDecode(f.readAsStringSync()) as Map).cast<String, Object?>();
      _checkedAt = DateTime.tryParse(j['checkedAt'] as String? ?? '');
      final skills = (j['skills'] as Map?)?.cast<String, Object?>() ?? const {};
      return {
        for (final MapEntry(:key, :value) in skills.entries)
          if (value is Map && Directory('$root/$key').existsSync()) key: InstalledSkill.fromJson(key, value.cast()),
      };
    } catch (e, s) {
      Loggers.app.warning('Skills lock is unreadable', e, s);
      _lockUnreadable = true;
      return {};
    }
  }

  static void _saveLock() {
    Directory(root).createSync(recursive: true);
    final keys = _skills.keys.toList()..sort();
    File('$root/$_lockName').writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert({
        'version': 1,
        'checkedAt': ?_checkedAt?.toIso8601String(),
        'skills': {for (final k in keys) k: _skills[k]!.toJson()},
      }),
    );
    changes.notify();
  }

  /// Every one, by name.
  static List<InstalledSkill> get all => _skills.values.toList()..sort((a, b) => a.name.compareTo(b.name));

  /// The ones switched on: what the model is told of.
  static List<InstalledSkill> get enabled => [for (final s in all) if (s.enabled) s];

  static InstalledSkill? byDir(String dir) => _skills[dir];

  /// Finds the skills [source] holds, to choose from before installing.
  static Future<FetchedSkills> find(SkillSource source) => SkillFetch.fetch(source);

  /// Installs [skill], found in [source], over one of the same name.
  static Future<InstalledSkill> install(FoundSkill skill, SkillSource source) async {
    final files = skill.files;
    if (files.length > maxSkillFiles) throw StateError('${skill.name} has more than $maxSkillFiles files');
    final size = files.values.fold<int>(0, (a, b) => a + b.length);
    if (size > maxSkillBytes) throw StateError('${skill.name} is larger than ${maxSkillBytes ~/ 1024 ~/ 1024} MB');

    final dir = SkillDiscovery.dirName(skill.name);
    _write(dir, files);
    final now = DateTime.now();
    final old = _skills[dir];
    final installed = InstalledSkill(
      dir: dir,
      name: skill.name,
      description: skill.description,
      source: SkillSource.fromJson(source.toJson()),
      skillPath: skill.skillPath,
      hash: hashOf(files),
      installedAt: old?.installedAt ?? now,
      updatedAt: now,
      enabled: old?.enabled ?? true,
    );
    _skills[dir] = installed;
    _saveLock();
    return installed;
  }

  /// Writes [files] as [dir] aside and moves them in, so a failure leaves
  /// the old one whole.
  static void _write(String dir, Map<String, Uint8List> files) {
    final target = Directory('$root/$dir');
    final tmp = Directory('$root/.tmp-$dir-${Random().nextInt(1 << 32)}');
    try {
      for (final MapEntry(key: rel, value: bytes) in files.entries) {
        final f = File('${tmp.path}/$rel');
        if (!_inside(tmp.path, f.path)) continue;
        f.parent.createSync(recursive: true);
        f.writeAsBytesSync(bytes);
      }
      if (target.existsSync()) target.deleteSync(recursive: true);
      tmp.renameSync(target.path);
    } finally {
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    }
  }

  static void remove(String dir) {
    if (_skills[dir]?.builtin ?? false) throw StateError('$dir comes with the app');
    _drop(dir);
  }

  static void _drop(String dir) {
    final d = Directory('$root/$dir');
    if (_inside(root, d.path) && d.existsSync()) d.deleteSync(recursive: true);
    _skills.remove(dir);
    _saveLock();
  }

  static void setEnabled(String dir, bool on) {
    final s = _skills[dir];
    if (s == null) return;
    _skills[dir] = s.copyWith(enabled: on);
    _saveLock();
  }

  /// What an app syncing the skills compares, by directory: one whose
  /// value changed is sent ([export]). Null while the lock cannot be read:
  /// what it lists is unknown then, not gone.
  static Map<String, String>? get fingerprints {
    final skills = _skills;
    if (_lockUnreadable) return null;
    return {for (final s in skills.values) s.dir: '${s.hash}|${s.enabled}'};
  }

  /// The last read of the lock failed.
  static bool _lockUnreadable = false;

  /// [dir] as a sync carries it: its lock entry, and its files unless it
  /// comes with the app (only whether it is on travels then). Null when it
  /// is not here.
  static Map<String, Object?>? export(String dir) {
    final s = _skills[dir];
    if (s == null) return null;
    if (s.builtin) return {'lock': s.toJson()};
    final base = Directory('$root/$dir');
    return {
      'lock': s.toJson(),
      'files': {
        for (final f in base.listSync(recursive: true))
          if (f is File)
            // `/` on every system: what reads it may be on another.
            f.path.substring(base.path.length + 1).replaceAll(Platform.pathSeparator, '/'):
                base64Encode(f.readAsBytesSync()),
      },
    };
  }

  /// Puts [dir] here as [export] gave it, over one of the same name; null
  /// removes it. One that comes with the app is only switched on or off.
  static void import(String dir, Map<String, Object?>? data) {
    if (dir != SkillDiscovery.dirName(dir)) throw ArgumentError.value(dir, 'dir');
    final current = _skills[dir];
    if (data == null) {
      if (current != null && !current.builtin) _drop(dir);
      return;
    }
    final lock = InstalledSkill.fromJson(dir, (data['lock'] as Map).cast());
    if (current?.builtin ?? lock.builtin) {
      if (current != null) setEnabled(dir, lock.enabled);
      return;
    }
    final files = {
      for (final MapEntry(:key, :value) in (data['files'] as Map).cast<String, String>().entries)
        // TODO: drop once no skill sent by a Windows build from before the
        // paths were sent with `/` can come in.
        key.replaceAll(r'\', '/'): base64Decode(value),
    };
    if (files.length > maxSkillFiles || files.values.fold<int>(0, (a, b) => a + b.length) > maxSkillBytes) {
      throw StateError('$dir is larger than a skill may be');
    }
    _write(dir, files);
    _skills[dir] = lock;
    _saveLock();
  }

  /// How often [check] asks the sources on its own.
  static const checkEvery = Duration(days: 1);

  static Future<({int available, Map<String, String> failed})>? _checking;

  /// Whether one or more has an update waiting.
  static int get updatesAvailable => all.where((s) => s.updateAvailable).length;

  /// Asks every source whether its skills changed, and marks those that did
  /// ([InstalledSkill.updateAvailable]) without installing anything — `npx
  /// skills check`, where [update] is `npx skills update`. Unless [force], it
  /// only asks when the last check is [checkEvery] old: it runs on its own,
  /// at launch and when the skills are shown.
  static Future<({int available, Map<String, String> failed})> check({bool force = false}) {
    // Nothing to ask while only the app's own are installed.
    if (!_hasRoot || _skills.values.every((s) => s.builtin)) {
      return Future.value((available: 0, failed: const <String, String>{}));
    }
    final last = _checkedAt;
    if (!force && last != null && DateTime.now().difference(last) < checkEvery) {
      return Future.value((available: updatesAvailable, failed: const <String, String>{}));
    }
    return _checking ??= _check().whenComplete(() => _checking = null);
  }

  static Future<({int available, Map<String, String> failed})> _check() async {
    final (:found, :failed) = await _fetchSources();
    for (final MapEntry(key: dir, value: next) in found.entries) {
      final s = _skills[dir];
      if (s == null) continue;
      final changed = next != null && hashOf(next.$1.files) != s.hash;
      if (changed != s.updateAvailable) _skills[dir] = s.copyWith(updateAvailable: changed);
    }
    _checkedAt = DateTime.now();
    _saveLock();
    return (available: updatesAvailable, failed: failed);
  }

  /// Fetches the sources again and installs what changed — of [only] when
  /// given: the names of those that did, and why a source could not be
  /// fetched.
  static Future<({List<String> updated, Map<String, String> failed})> update({String? only}) async {
    final (:found, :failed) = await _fetchSources(only: only);
    final updated = <String>[];
    for (final MapEntry(key: dir, value: next) in found.entries) {
      final s = _skills[dir];
      if (s == null || next == null) continue;
      if (hashOf(next.$1.files) == s.hash) {
        if (s.updateAvailable) _skills[dir] = s.copyWith(updateAvailable: false);
        continue;
      }
      await install(next.$1, next.$2);
      updated.add(s.name);
    }
    _saveLock();
    return (updated: updated, failed: failed);
  }

  /// What each installed skill's source holds now, by directory: null for
  /// one no longer there. A source is fetched once for all its skills. A
  /// folder or file that is gone — a copy the picker made, since cleared —
  /// is left out rather than failed.
  static Future<({Map<String, (FoundSkill, SkillSource)?> found, Map<String, String> failed})> _fetchSources({
    String? only,
  }) async {
    final bySource = <String, List<InstalledSkill>>{};
    for (final s in all) {
      if (only != null && s.dir != only) continue;
      if (s.source case final src? when src is! BuiltinSource) (bySource[jsonEncode(src.toJson())] ??= []).add(s);
    }
    final found = <String, (FoundSkill, SkillSource)?>{};
    final failed = <String, String>{};
    for (final group in bySource.values) {
      final source = group.first.source!;
      if (source is LocalSource &&
          FileSystemEntity.typeSync(SkillFetch.expandLocal(source.path)) == FileSystemEntityType.notFound) {
        continue;
      }
      final List<FoundSkill> skills;
      try {
        skills = (await SkillFetch.fetch(source)).skills;
      } catch (e, s) {
        Loggers.app.warning('Skills from ${source.id}', e, s);
        failed[source.id] = '$e';
        continue;
      }
      for (final s in group) {
        final next = skills.firstWhereOrNull((f) => f.skillPath == s.skillPath) ??
            skills.firstWhereOrNull((f) => f.name == s.name);
        found[s.dir] = next == null ? null : (next, source);
      }
    }
    return (found: found, failed: failed);
  }

  /// Installs the skills the app ships, [skills], where they are missing or
  /// differ, and removes the ones it no longer ships. Each keeps its switch.
  /// One the user installed under the same name stays theirs.
  static Future<void> syncBuiltin(List<FoundSkill> skills) async {
    if (!_hasRoot) return;
    final shipped = <String>{};
    for (final s in skills) {
      final dir = SkillDiscovery.dirName(s.name);
      shipped.add(dir);
      final have = _skills[dir];
      if (have != null && (!have.builtin || have.hash == hashOf(s.files))) continue;
      await install(s, const BuiltinSource());
    }
    for (final s in all) {
      if (s.builtin && !shipped.contains(s.dir)) _drop(s.dir);
    }
  }

  /// SHA-256 over the files in path order, each its path then its bytes:
  /// `computedHash` of the CLI's `skills-lock.json`.
  static String hashOf(Map<String, Uint8List> files) {
    final keys = files.keys.toList()..sort();
    final all = BytesBuilder(copy: false);
    for (final k in keys) {
      all
        ..add(utf8.encode(k))
        ..add(files[k]!);
    }
    return sha256.convert(all.takeBytes()).toString();
  }

  /// [dir]'s files, relative to it, SKILL.md first.
  static List<String> filesOf(String dir) => LlmSkills.files(root, dir);

  /// [file] of [dir] as text; null when there is no such text file in it (a
  /// link out of it included).
  static String? read(String dir, [String file = 'SKILL.md']) => LlmSkills.read(root, dir, file);

  /// Whether [path] is under [dir], after `..` and the like are resolved.
  static bool _inside(String dir, String path) {
    final base = Directory(dir).absolute.uri.normalizePath().path;
    final p = File(path).absolute.uri.normalizePath().path;
    return p.startsWith(base.endsWith('/') ? base : '$base/') && p != base;
  }

  /// The skills part of the system prompt: what each is for, the model to
  /// load one with the `skill` tool when a task matches it. Null with none on.
  static String? prompt() => LlmSkills.prompt(offered);

  /// The ones switched on, as the prompt and the `skill` tool offer them.
  static List<LlmSkill> get offered => [for (final s in enabled) (dir: s.dir, name: s.name, description: s.description)];
}
