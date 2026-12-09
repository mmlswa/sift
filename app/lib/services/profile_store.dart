import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';

import '../models/digest_item.dart';
import 'keyword_library.dart';

/// 一条画像词及其权重。
class ProfileTerm {
  const ProfileTerm(this.term, this.weight);

  final String term;
  final double weight;
}

/// 行为驱动的本地画像。
///
/// 保存三层信号：关键词、领域、来源。关键词负责精细匹配，领域在词太稀疏
/// 时兜底，来源用来避免「同一家媒体连推十条」。全部只在本机，不上传。
/// 收藏、稍后再看、打开原文、点赞、快速划过都会改变权重，21 天不用会衰减。
class ProfileStore {
  ProfileStore._();

  static final ProfileStore instance = ProfileStore._();

  static const _halfLifeDays = 21.0;
  static const _maxTerms = 240;
  static const _maxCategories = 24;
  static const _maxSources = 120;

  /// 用户行为到画像的原始强度。
  ///
  /// 收藏/稍后比“读完”更强；快速划过只是有限负信号，避免一次手滑
  /// 改变整个信息流。排序器还会把画像强度压成 0–1 的平滑置信度。
  static const _actionWeights = <String, double>{
    'like': 1.5,
    'dislike': -1.8,
    'save': 1.1,
    'read_later': 0.75,
    'open': 0.35,
    'read': 0.35,
    'skip_fast': -0.18,
  };

  static double actionWeight(String action, {int? dwellMs}) {
    var strength = _actionWeights[action] ?? 0;
    if (strength == 0) return 0;
    // 阅读时长只对“读完”做轻微加强，且上下限受控。
    if (action == 'read' && dwellMs != null) {
      strength *= (dwellMs / 20000).clamp(0.4, 1.6);
    }
    return strength;
  }

  final Map<String, double> _weights = {};
  final Map<String, double> _categories = {};
  final Map<String, double> _sources = {};
  DateTime _updatedAt = DateTime.now();
  bool _loaded = false;
  Future<void>? _loading;

  int get termCount => _weights.length;

  /// 正权重总和。排序器用它判断是不是冷启动。
  double get strength {
    var total = 0.0;
    for (final value in _weights.values) {
      if (value > 0) total += value;
    }
    return total;
  }

  bool get isColdStart => strength < 0.9 || _weights.length < 8;

  /// 0–1 的平滑画像置信度。用于排序器连续调节个性化权重，
  /// 避免在某个阈值上突然从“只看新鲜”跳到“只看画像”。
  double get confidence {
    final value = 1 - exp(-max(0.0, strength) / 5.0);
    return value.clamp(0.0, 1.0);
  }

  Future<void> load() {
    if (_loaded) return Future.value();
    return _loading ??= _load();
  }

  Future<void> _load() async {
    try {
      final file = await _file();
      if (await file.exists()) {
        final map =
            jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        _updatedAt = DateTime.tryParse(map['updated_at']?.toString() ?? '') ??
            DateTime.now();
        _fill(_weights, map['terms']);
        _fill(_categories, map['categories']);
        _fill(_sources, map['sources']);
        _decay();
      }
    } catch (_) {
      // 画像坏了不影响阅读，下一次行为会重建。
    }
    _loaded = true;
  }

  void _fill(Map<String, double> target, dynamic raw) {
    target.clear();
    if (raw is! Map) return;
    for (final entry in raw.entries) {
      final value = (entry.value as num?)?.toDouble();
      if (value != null) target[entry.key.toString()] = value;
    }
  }

  void _decay() {
    final days = DateTime.now().difference(_updatedAt).inMinutes / (60 * 24);
    if (days <= 0.01) return;
    final factor = pow(0.5, days / _halfLifeDays).toDouble();
    _decayMap(_weights, factor);
    _decayMap(_categories, factor);
    _decayMap(_sources, factor);
  }

  void _decayMap(Map<String, double> map, double factor) {
    final next = <String, double>{};
    for (final entry in map.entries) {
      final value = entry.value * factor;
      if (value.abs() >= 0.02) next[entry.key] = value;
    }
    map
      ..clear()
      ..addAll(next);
  }

  /// action: like / dislike / save / read_later / open / skip_fast / read
  Future<void> record(DigestItem item, String action, {int? dwellMs}) async {
    await load();
    var strength = actionWeight(action, dwellMs: dwellMs);
    if (strength == 0) return;

    await KeywordLibrary.instance.load();
    // 标题比正文摘要更干净，关键词由模型/本地词库给出，噪声更少。
    final text = '${item.title} ${item.keywords.join(' ')}';
    final hits = KeywordLibrary.instance.match(text, limit: 12);
    for (final hit in hits) {
      _bump(_weights, hit.term, strength * 0.32 * hit.weight);
    }

    if (item.category.isNotEmpty) {
      _bump(_categories, item.category, strength * 0.42);
    }
    if (item.sourceName.isNotEmpty) {
      _bump(_sources, item.sourceName, strength * 0.30);
    }
    await _save();
  }

  void _bump(Map<String, double> map, String term, double delta) {
    var key = term.trim();
    if (key.length < 2 || key.length > 24) return;
    if (RegExp(r'^[\x00-\x7F]+$').hasMatch(key)) key = key.toLowerCase();
    final next = ((map[key] ?? 0) + delta).clamp(-2.5, 4.0);
    if (next.abs() < 0.02) {
      map.remove(key);
    } else {
      map[key] = next;
    }
    final limit = identical(map, _weights)
        ? _maxTerms
        : identical(map, _categories)
            ? _maxCategories
            : _maxSources;
    if (map.length > limit) {
      final sorted = map.entries.toList()
        ..sort((a, b) => b.value.abs().compareTo(a.value.abs()));
      map
        ..clear()
        ..addEntries(sorted.take(limit));
    }
  }

  /// 画像对一段文本的亲和度，0–1。
  double affinity(String text) => matchScore(text);

  /// 标题级匹配：按命中词的权重、词长和领域分算，最后压到 0–1。
  double matchScore(String text, {String category = ''}) {
    if (_weights.isEmpty || text.isEmpty) return 0;
    final haystack = text.toLowerCase();
    var positive = 0.0;
    var negative = 0.0;
    for (final entry in _weights.entries) {
      if (entry.value.abs() < 0.03) continue;
      if (!haystack.contains(entry.key.toLowerCase())) continue;
      final specificity = 1 + min(entry.key.length, 10) * 0.035;
      if (entry.value > 0) {
        positive += entry.value * specificity;
      } else {
        negative += -entry.value * specificity;
      }
    }
    final cat = category.isEmpty ? 0.0 : (_categories[category] ?? 0);
    final raw = positive + cat * 0.30 - negative * 0.85;
    if (raw <= 0) return 0;
    return (1 - exp(-raw / 2.2)).clamp(0.0, 1.0);
  }

  /// 来源反馈，-1..1。单次收藏只给很小的正值；负反馈则先观察，
  /// 不让一次误点永久封死一个来源。
  double sourceFeedback(String source) {
    return _squash(_sources[source] ?? 0, 3.0);
  }

  /// 领域反馈，-1..1。标题命中之外，给排序器一个独立的领域偏好信号。
  double categoryFeedback(String category) {
    if (category.isEmpty) return 0;
    return _squash(_categories[category] ?? 0, 2.0);
  }

  static double _squash(double raw, double scale) {
    final value = 2 / (1 + exp(-2 * raw / scale)) - 1;
    return value.clamp(-1.0, 1.0);
  }

  /// 标题里命中的画像词，按权重从高到低。用于标题级预排序。
  List<ProfileTerm> matchTerms(String text, {int limit = 6}) {
    if (_weights.isEmpty || text.isEmpty) return const [];
    final haystack = text.toLowerCase();
    final hits = <ProfileTerm>[];
    for (final entry in _weights.entries) {
      if (entry.value <= 0.04) continue;
      if (haystack.contains(entry.key.toLowerCase())) {
        hits.add(ProfileTerm(entry.key, entry.value));
      }
    }
    hits.sort((a, b) => b.weight.compareTo(a.weight));
    return hits.take(limit).toList();
  }

  /// 负反馈词。目前的排序只在 matchScore 里扣分，不直接过滤，
  /// 避免一次误点把某个领域彻底封死。
  List<ProfileTerm> negativeTerms([int limit = 12]) {
    final hits = _weights.entries.where((e) => e.value < -0.04).toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    return hits.take(limit).map((e) => ProfileTerm(e.key, e.value)).toList();
  }

  List<ProfileTerm> topTerms([int limit = 12]) {
    final positive = _weights.entries.where((e) => e.value > 0.04).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return positive
        .take(limit)
        .map((e) => ProfileTerm(e.key, e.value))
        .toList();
  }

  List<ProfileTerm> topCategories([int limit = 8]) {
    final positive = _categories.entries.where((e) => e.value > 0.04).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return positive
        .take(limit)
        .map((e) => ProfileTerm(e.key, e.value))
        .toList();
  }

  Future<void> clear() async {
    _weights.clear();
    _categories.clear();
    _sources.clear();
    _updatedAt = DateTime.now();
    await _save();
  }

  Future<void> _save() async {
    _updatedAt = DateTime.now();
    try {
      final file = await _file();
      await file.parent.create(recursive: true);
      await file.writeAsString(
        jsonEncode({
          'updated_at': _updatedAt.toIso8601String(),
          'version': 2,
          'terms': _weights,
          'categories': _categories,
          'sources': _sources,
        }),
        flush: true,
      );
    } catch (_) {
      // 写失败就只保留内存画像。
    }
  }

  Future<File> _file() async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/profile.json');
  }
}
