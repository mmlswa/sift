import 'dart:math';

import '../models/feed_candidate.dart';
import 'dedupe.dart';

/// 候选池规划。
///
/// 抓取层先按来源轮转，但标题预排序仍可能让少数大源、热门主题占满
/// 送模型的 64 条。这里在截断前显式保留“领域代表”和“来源代表”，
/// 再按分数补位；目的是不让可能相关的小领域内容在进入模型前消失。
///
/// 这不是最终推荐排序，也不改变内容是否值得读；它只负责候选覆盖。
class FeedPoolPlanner {
  FeedPoolPlanner._();

  static List<Candidate> forModel(
    List<Candidate> ranked, {
    int limit = 64,
    int minChinese = 36,
    String preferredLang = '',
    int minPreferred = 0,
  }) {
    if (ranked.isEmpty || limit <= 0) return const [];
    final language = preferredLang.trim().toLowerCase();
    final languageQuota = language.isEmpty
        ? minChinese
        : (minPreferred > 0 ? minPreferred : minChinese);
    final languageTarget = language.isEmpty ? 'zh' : language;
    final selected = <Candidate>[];
    final seenUrls = <String>{};
    final perSource = <String, int>{};
    final perCategory = <String, int>{};

    bool canAdd(Candidate candidate) {
      if (selected.length >= limit) return false;
      final url = Dedupe.normalizeUrl(candidate.url);
      if (url.isNotEmpty && seenUrls.contains(url)) return false;
      if ((perSource[candidate.source] ?? 0) >= 3) return false;
      return (perCategory[candidate.category] ?? 0) < 16;
    }

    void add(Candidate candidate) {
      selected.add(candidate);
      final url = Dedupe.normalizeUrl(candidate.url);
      if (url.isNotEmpty) seenUrls.add(url);
      perSource[candidate.source] = (perSource[candidate.source] ?? 0) + 1;
      perCategory[candidate.category] =
          (perCategory[candidate.category] ?? 0) + 1;
    }

    // 0) 系统语言优先：先给语言配额留座，再让领域/来源代表补位。
    // 如果先跑领域代表，遇到领域很多的候选池会把名额提前花光。
    var preferred = 0;
    if (language.isNotEmpty) {
      for (final candidate in ranked) {
        if (preferred >= languageQuota || selected.length >= limit) break;
        if (!_sameLanguage(candidate.lang, languageTarget) ||
            !canAdd(candidate)) {
          continue;
        }
        add(candidate);
        preferred++;
      }
    }

    // 1) 每个领域先留一个代表。小领域源少，不能等全局补位。
    for (final category in ranked.map((e) => e.category).toSet()) {
      if (selected.length >= limit) break;
      for (final candidate in ranked) {
        if (candidate.category != category) continue;
        if (canAdd(candidate)) {
          add(candidate);
          break;
        }
      }
    }

    // 2) 每个已抓取来源再留一个代表，避免模型只看几个大源。
    for (final source in ranked.map((e) => e.source).toSet()) {
      if (selected.length >= limit) break;
      for (final candidate in ranked) {
        if (candidate.source != source) continue;
        if (canAdd(candidate)) {
          add(candidate);
          break;
        }
      }
    }

    // 3) 系统语言源补到配额；没有显式偏好时仍保持原来的中文兜底。
    preferred =
        selected.where((e) => _sameLanguage(e.lang, languageTarget)).length;
    for (final candidate in ranked) {
      if (preferred >= languageQuota || selected.length >= limit) break;
      if (!_sameLanguage(candidate.lang, languageTarget) ||
          !canAdd(candidate)) {
        continue;
      }
      add(candidate);
      preferred++;
    }

    // 4) 剩余名额按预排序分数补满。
    for (final candidate in ranked) {
      if (selected.length >= limit) break;
      if (canAdd(candidate)) add(candidate);
    }
    return selected;
  }

  static bool _sameLanguage(String a, String b) {
    if (b.isEmpty) return false;
    final left = a.trim().toLowerCase().split(RegExp(r'[-_]')).first;
    final right = b.trim().toLowerCase().split(RegExp(r'[-_]')).first;
    return left == right;
  }

  /// 本地兜底池。
  ///
  /// 比模型候选池更小，但同样先保留领域/来源代表；之后才按分数和
  /// 同源/同领域/同主题的软上限补位。这样模型不可用时，本地 8+6
  /// 不会退化成同一热点或同一家媒体的转载列表。
  static List<Candidate> local(
    List<Candidate> ranked, {
    int limit = 40,
  }) {
    if (ranked.isEmpty || limit <= 0) return const [];
    final selected = <Candidate>[];
    final seenUrls = <String>{};
    final perSource = <String, int>{};
    final perCategory = <String, int>{};
    final perTopic = <String, int>{};

    bool canAdd(Candidate candidate, {required bool limited}) {
      if (selected.length >= limit) return false;
      final url = Dedupe.normalizeUrl(candidate.url);
      if (url.isNotEmpty && seenUrls.contains(url)) return false;
      if (!limited) return true;
      if ((perSource[candidate.source] ?? 0) >= 2) return false;
      if ((perCategory[candidate.category] ?? 0) >= 5) return false;
      if ((perTopic[topicOf(candidate)] ?? 0) >= 4) return false;
      return true;
    }

    void add(Candidate candidate) {
      selected.add(candidate);
      final url = Dedupe.normalizeUrl(candidate.url);
      if (url.isNotEmpty) seenUrls.add(url);
      perSource[candidate.source] = (perSource[candidate.source] ?? 0) + 1;
      perCategory[candidate.category] =
          (perCategory[candidate.category] ?? 0) + 1;
      final topic = topicOf(candidate);
      perTopic[topic] = (perTopic[topic] ?? 0) + 1;
    }

    void addFirstForEachCategory() {
      for (final category in ranked.map((e) => e.category).toSet()) {
        if (selected.length >= limit) break;
        for (final candidate in ranked) {
          if (candidate.category != category) continue;
          if (canAdd(candidate, limited: true)) {
            add(candidate);
            break;
          }
        }
      }
    }

    void addFirstForEachSource() {
      for (final source in ranked.map((e) => e.source).toSet()) {
        if (selected.length >= limit) break;
        for (final candidate in ranked) {
          if (candidate.source != source) continue;
          if (canAdd(candidate, limited: true)) {
            add(candidate);
            break;
          }
        }
      }
    }

    addFirstForEachCategory();
    addFirstForEachSource();

    for (final candidate in ranked) {
      if (selected.length >= limit) break;
      if (canAdd(candidate, limited: true)) add(candidate);
    }
    for (final candidate in ranked) {
      if (selected.length >= limit) break;
      if (canAdd(candidate, limited: false)) add(candidate);
    }
    return selected;
  }

  static String topicOf(Candidate candidate) {
    final keywords = candidate.signal?.keywords ?? const <String>[];
    if (keywords.isNotEmpty) return keywords.first.toLowerCase();
    return candidate.category.isEmpty ? '综合' : candidate.category;
  }

  /// 仅用于调试与设置页展示，不参与排序。
  static double coverageRatio(List<Candidate> selected) {
    if (selected.isEmpty) return 0;
    final categories = selected.map((e) => e.category).toSet().length;
    return min(1.0, categories / 8.0);
  }
}
