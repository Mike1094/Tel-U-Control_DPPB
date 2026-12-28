import 'dart:math' as math;
import '../models/lost_found.dart';
import '../models/lost_found_match.dart';

/// Hasil preprocessing teks satu laporan Lost & Found.
class LostFoundPreprocessResult {
  final String rawText;
  final String normalizedText;
  final List<String> rawTokens;
  final List<String> tokens;
  final bool isEmpty;
  final String? warning;

  const LostFoundPreprocessResult({
    required this.rawText,
    required this.normalizedText,
    required this.rawTokens,
    required this.tokens,
    required this.isEmpty,
    this.warning,
  });
}

/// Service ML pencocokan otomatis Lost & Found (TF-IDF + Cosine Similarity)
/// selaras dengan implementasi Laravel `LostFoundMatchingService`, sehingga
/// tetap berfungsi akurat baik saat online maupun offline dari cache SQLite.
class LostFoundMatchingService {
  static const double defaultThreshold = 0.25;
  static const int defaultMaxRecommendations = 5;
  static const int topTermsLimit = 5;
  static const int minTokenLength = 2;
  static const List<String> activeStatuses = ['open', 'pending', 'claimed'];

  static const Map<String, String> _synonyms = {
    'coklat': 'cokelat',
    'hp': 'handphone',
    'hape': 'handphone',
    'smartphone': 'handphone',
    'ponsel': 'handphone',
    'cellphone': 'handphone',
    'phone': 'handphone',
    'fd': 'flashdisk',
    'flashdrive': 'flashdisk',
    'usb': 'flashdisk',
    'tws': 'earphone',
    'earbuds': 'earphone',
    'headset': 'earphone',
    'ransel': 'tas',
    'backpack': 'tas',
    'bag': 'tas',
    'wallet': 'dompet',
    'key': 'kunci',
    'keys': 'kunci',
    'glasses': 'kacamata',
    'watch': 'jam',
    'bottle': 'botol',
    'tumbler': 'botol',
    'tumblur': 'botol',
    'black': 'hitam',
    'white': 'putih',
    'blue': 'biru',
    'red': 'merah',
    'brown': 'cokelat',
    'silver': 'silver',
    'abu': 'abuabu',
    'abunya': 'abuabu',
  };

  static const Set<String> _stopwords = {
    // Bahasa Indonesia umum
    'yang', 'dan', 'di', 'ke', 'dari', 'pada', 'dalam', 'untuk', 'dengan',
    'atau', 'ini', 'itu', 'adalah', 'ada', 'juga', 'sudah', 'telah', 'akan',
    'bisa', 'dapat', 'saya', 'aku', 'kami', 'kita', 'anda', 'mereka', 'dia',
    'nya', 'sebuah', 'suatu', 'tersebut', 'karena', 'seperti', 'saat', 'ketika',
    'sekitar', 'dekat', 'area', 'bagian', 'depan', 'belakang', 'samping',
    'atas', 'bawah', 'luar', 'jika', 'bila', 'kalau', 'serta', 'maupun',
    'oleh', 'tentang', 'antara', 'hanya', 'masih', 'sedang', 'pernah', 'belum',
    'tidak', 'bukan', 'sangat', 'cukup', 'lebih', 'kurang', 'mohon', 'tolong',
    'hubungi', 'kontak', 'wa', 'whatsapp', 'nomor', 'no', 'terima', 'kasih',
    'makasih', 'info', 'informasi', 'lain', 'dll',

    // Stopwords domain Lost & Found
    'barang', 'hilang', 'kehilangan', 'ditemukan', 'temuan', 'menemukan',
    'tertinggal', 'jatuh', 'terjatuh', 'lupa', 'kemungkinan', 'kira',
    'sepertinya', 'milik', 'punya', 'warna', 'berwarna', 'ciri', 'cirinya',
    'berisi', 'isinya', 'bentuk', 'ukuran', 'terlihat', 'terakhir',
    'kejadian', 'lokasi', 'tempat', 'waktu', 'jam', 'hari', 'pagi', 'siang',
    'sore', 'malam', 'kemarin', 'tadi', 'barusan', 'baru', 'lama',

    // Bahasa Inggris umum
    'the', 'a', 'an', 'and', 'or', 'but', 'in', 'on', 'at', 'to', 'for', 'of',
    'with', 'by', 'from', 'is', 'are', 'was', 'were', 'be', 'been', 'being',
    'this', 'that', 'these', 'those', 'my', 'your', 'our', 'their', 'his',
    'her', 'it', 'its', 'lost', 'found', 'item', 'items', 'near', 'around',
    'color', 'colour', 'inside', 'please', 'contact', 'last', 'seen', 'left',
    'missing',
  };

  /// Ekstrak dan bersihkan teks dari nama barang, lokasi, dan deskripsi.
  static LostFoundPreprocessResult preprocess(LostFound item) {
    final parts = [
      item.namaBarang,
      item.lokasi,
      item.deskripsi,
    ].map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

    final rawText = parts.join(' ').trim();
    if (rawText.isEmpty) {
      return const LostFoundPreprocessResult(
        rawText: '',
        normalizedText: '',
        rawTokens: [],
        tokens: [],
        isEmpty: true,
        warning:
            'Data teks laporan kosong sehingga pencocokan TF-IDF tidak dapat dijalankan.',
      );
    }

    final normalized = rawText
        .toLowerCase()
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s]+', unicode: true), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    final rawTokens = normalized.isEmpty ? <String>[] : normalized.split(' ');
    final tokens = <String>[];

    for (final raw in rawTokens) {
      final tok = _normalizeToken(raw);
      if (tok.length < minTokenLength) continue;
      if (RegExp(r'^\d+$').hasMatch(tok) && tok.length < 3) continue;
      if (_stopwords.contains(tok)) continue;
      tokens.add(tok);
    }

    final isEmpty = tokens.isEmpty;
    String? warning;
    if (isEmpty) {
      warning =
          'Teks laporan belum memiliki kata kunci bermakna (hanya kata umum/stopword) untuk dianalisis oleh TF-IDF.';
    } else if (tokens.length < 2) {
      warning =
          'Kata kunci pada laporan masih sangat sedikit; tambahkan detail ciri barang atau lokasi agar akurasi pencocokan lebih tinggi.';
    }

    return LostFoundPreprocessResult(
      rawText: rawText,
      normalizedText: normalized,
      rawTokens: rawTokens,
      tokens: tokens,
      isEmpty: isEmpty,
      warning: warning,
    );
  }

  /// Hitung matriks TF-IDF + Cosine Similarity secara lokal terhadap daftar kandidat lawan jenis.
  static LostFoundMatchResult computeLocalMatches(
    LostFound sourceItem,
    List<LostFound> allItems, {
    double threshold = defaultThreshold,
    int maxRecommendations = defaultMaxRecommendations,
    Set<int> markedCandidateIds = const {},
  }) {
    final sourceId = sourceItem.id ?? 0;
    final targetJenis = sourceItem.isLost ? 'ditemukan' : 'hilang';
    final sourcePrep = preprocess(sourceItem);
    final nowIso = DateTime.now().toIso8601String();

    if (sourcePrep.isEmpty) {
      return _emptyResult(
        sourceId: sourceId,
        targetJenis: targetJenis,
        threshold: threshold,
        sourcePrep: sourcePrep,
        computedAt: nowIso,
        status: 'insufficient_text',
        message: sourcePrep.warning ??
            'Deskripsi barang terlalu minim untuk dianalisis.',
      );
    }

    final candidates = allItems.where((item) {
      if (item.jenis != targetJenis) return false;
      if (sourceItem.id != null && item.id == sourceItem.id) return false;
      final st = (item.status ?? 'open').toLowerCase();
      return activeStatuses.contains(st);
    }).toList();

    if (candidates.isEmpty) {
      return _emptyResult(
        sourceId: sourceId,
        targetJenis: targetJenis,
        threshold: threshold,
        sourcePrep: sourcePrep,
        computedAt: nowIso,
        status: 'no_candidates',
        message:
            'Belum ada laporan ${targetJenis == 'ditemukan' ? 'barang temuan' : 'barang hilang'} yang aktif untuk dibandingkan.',
      );
    }

    final docTokensMap = <String, List<String>>{'source': sourcePrep.tokens};
    final candidatePreps = <int, LostFoundPreprocessResult>{};

    for (var idx = 0; idx < candidates.length; idx++) {
      final cand = candidates[idx];
      final key = cand.id ?? -(idx + 1);
      final prep = preprocess(cand);
      candidatePreps[key] = prep;
      if (!prep.isEmpty) {
        docTokensMap['cand_$key'] = prep.tokens;
      }
    }

    final nDocs = docTokensMap.length;
    final df = <String, int>{};
    for (final tokens in docTokensMap.values) {
      for (final term in tokens.toSet()) {
        df[term] = (df[term] ?? 0) + 1;
      }
    }

    // Smooth IDF: ln((1 + N) / (1 + df)) + 1
    final idf = <String, double>{};
    df.forEach((term, freq) {
      idf[term] = math.log((1.0 + nDocs) / (1.0 + freq)) + 1.0;
    });
    final vocabularySize = idf.length;

    final sourceVec = _buildTfIdfVector(sourcePrep.tokens, idf);
    final sourceNorm = _vectorNorm(sourceVec);
    final sourceTfMap = _termFrequencies(sourcePrep.tokens);

    final scoredAll = <_ScoredCandidate>[];
    for (var idx = 0; idx < candidates.length; idx++) {
      final cand = candidates[idx];
      final key = cand.id ?? -(idx + 1);
      final prep = candidatePreps[key]!;

      if (prep.isEmpty || sourceNorm <= 0.0) {
        scoredAll.add(
          _ScoredCandidate(
            item: cand,
            score: 0.0,
            percent: 0.0,
            levelKey: 'rendah',
            levelLabel: 'Rendah',
            topTerms: const [],
            tokenCount: prep.tokens.length,
            meetsThreshold: false,
          ),
        );
        continue;
      }

      final candVec = _buildTfIdfVector(prep.tokens, idf);
      final candNorm = _vectorNorm(candVec);
      final candTfMap = _termFrequencies(prep.tokens);

      double score = 0.0;
      var topTerms = <MatchedTerm>[];

      if (candNorm > 0.0) {
        var dot = 0.0;
        final rawContribs = <_TermContribTemp>[];

        sourceVec.forEach((term, wSource) {
          final wCand = candVec[term];
          if (wCand == null) return;
          final prod = wSource * wCand;
          dot += prod;
          rawContribs.add(
            _TermContribTemp(
              term: term,
              tfSource: sourceTfMap[term] ?? 0.0,
              tfCand: candTfMap[term] ?? 0.0,
              idf: idf[term] ?? 0.0,
              wSource: wSource,
              wCand: wCand,
              rawProduct: prod,
            ),
          );
        });

        final denom = sourceNorm * candNorm;
        score = denom > 0.0 ? math.min(1.0, math.max(0.0, dot / denom)) : 0.0;

        topTerms = rawContribs.map((item) {
          final contrib = denom > 0.0 ? item.rawProduct / denom : 0.0;
          final share = score > 0.0 ? (contrib / score) * 100.0 : 0.0;
          return MatchedTerm(
            term: item.term,
            tfSource: _round(item.tfSource, 4),
            tfCandidate: _round(item.tfCand, 4),
            idf: _round(item.idf, 4),
            tfidfSource: _round(item.wSource, 4),
            tfidfCandidate: _round(item.wCand, 4),
            contribution: _round(contrib, 4),
            sharePercent: _round(share, 1),
          );
        }).toList()
          ..sort((a, b) => b.contribution.compareTo(a.contribution));

        if (topTerms.length > topTermsLimit) {
          topTerms = topTerms.sublist(0, topTermsLimit);
        }
      }

      final roundedScore = _round(score, 4);
      final percent = _round(roundedScore * 100.0, 1);
      final level = classifyLevel(roundedScore);

      scoredAll.add(
        _ScoredCandidate(
          item: cand,
          score: roundedScore,
          percent: percent,
          levelKey: level.$1,
          levelLabel: level.$2,
          topTerms: topTerms,
          tokenCount: prep.tokens.length,
          meetsThreshold: roundedScore >= threshold,
        ),
      );
    }

    scoredAll.sort((a, b) => b.score.compareTo(a.score));

    final recommendations = <LostFoundMatchRecommendation>[];
    for (final row in scoredAll) {
      final candId = row.item.id;
      final isMarked = candId != null && markedCandidateIds.contains(candId);
      if (row.meetsThreshold || isMarked) {
        recommendations.add(
          LostFoundMatchRecommendation(
            candidateItem: row.item,
            similarityScore: row.score,
            similarityPercent: row.percent,
            matchLevel: row.levelLabel,
            matchLevelKey: row.levelKey,
            topMatchedTerms: row.topTerms,
            candidateStatus: isMarked ? 'marked' : 'suggested',
            computedAt: nowIso,
          ),
        );
      }
      if (recommendations.length >= maxRecommendations) break;
    }

    final breakdown = scoredAll.map((row) {
      final candId = row.item.id ?? 0;
      return CandidateScoreBreakdown(
        candidateId: candId,
        namaBarang: row.item.namaBarang,
        lokasi: row.item.lokasi,
        status: row.item.status ?? 'open',
        similarityScore: row.score,
        similarityPercent: row.percent,
        matchLevel: row.levelLabel,
        meetsThreshold: row.meetsThreshold,
        tokenCount: row.tokenCount,
        topMatchedTerms: row.topTerms,
        candidateStatus:
            markedCandidateIds.contains(candId) ? 'marked' : 'suggested',
      );
    }).toList();

    final status =
        recommendations.isNotEmpty ? 'ok' : 'no_matches_above_threshold';
    var message = sourcePrep.warning;
    if (status == 'no_matches_above_threshold' && message == null) {
      message =
          'Belum ada laporan lawan jenis yang melampaui ambang batas kemiripan (${(threshold * 100).round()}%).';
    }

    return LostFoundMatchResult(
      sourceItemId: sourceId,
      targetJenis: targetJenis,
      fromCache: false,
      computedLocally: true,
      computedAt: nowIso,
      status: status,
      message: message,
      mlParameters: LostFoundMlParameters(
        algorithm: 'TF-IDF + Cosine Similarity (Smooth IDF)',
        documentCount: nDocs,
        candidatePoolCount: candidates.length,
        vocabularySize: vocabularySize,
        threshold: threshold,
        thresholdPercent: _round(threshold * 100.0, 1),
        sourceTokenCount: sourcePrep.tokens.length,
        sourceTokens: sourcePrep.tokens.toSet().toList(),
        allCandidateScores: breakdown,
      ),
      recommendations: recommendations,
    );
  }

  static (String, String) classifyLevel(double score) {
    if (score >= 0.60) return ('sangat_mirip', 'Sangat Mirip');
    if (score >= 0.35) return ('cukup_mirip', 'Cukup Mirip');
    return ('rendah', 'Rendah');
  }

  static String _normalizeToken(String token) {
    var result = _synonyms[token] ?? token;
    if (result.length > 5) {
      final stripped = result.replaceFirst(RegExp(r'(nya|ku|mu)$'), '');
      if (stripped.length >= 3) {
        result = _synonyms[stripped] ?? stripped;
      }
    }
    return result;
  }

  static Map<String, double> _termFrequencies(List<String> tokens) {
    if (tokens.isEmpty) return {};
    final counts = <String, int>{};
    for (final t in tokens) {
      counts[t] = (counts[t] ?? 0) + 1;
    }
    final total = tokens.length.toDouble();
    return counts.map((k, v) => MapEntry(k, v / total));
  }

  static Map<String, double> _buildTfIdfVector(
    List<String> tokens,
    Map<String, double> idf,
  ) {
    final tf = _termFrequencies(tokens);
    final vec = <String, double>{};
    tf.forEach((term, tfVal) {
      final idfVal = idf[term];
      if (idfVal != null) {
        vec[term] = tfVal * idfVal;
      }
    });
    return vec;
  }

  static double _vectorNorm(Map<String, double> vec) {
    var sumSq = 0.0;
    for (final w in vec.values) {
      sumSq += w * w;
    }
    return math.sqrt(sumSq);
  }

  static double _round(double val, int decimals) {
    final factor = math.pow(10, decimals);
    return (val * factor).roundToDouble() / factor;
  }

  static LostFoundMatchResult _emptyResult({
    required int sourceId,
    required String targetJenis,
    required double threshold,
    required LostFoundPreprocessResult sourcePrep,
    required String computedAt,
    required String status,
    required String message,
  }) {
    return LostFoundMatchResult(
      sourceItemId: sourceId,
      targetJenis: targetJenis,
      fromCache: false,
      computedLocally: true,
      computedAt: computedAt,
      status: status,
      message: message,
      mlParameters: LostFoundMlParameters(
        algorithm: 'TF-IDF + Cosine Similarity (Smooth IDF)',
        documentCount: 1,
        candidatePoolCount: 0,
        vocabularySize: sourcePrep.tokens.toSet().length,
        threshold: threshold,
        thresholdPercent: _round(threshold * 100.0, 1),
        sourceTokenCount: sourcePrep.tokens.length,
        sourceTokens: sourcePrep.tokens.toSet().toList(),
      ),
    );
  }
}

class _TermContribTemp {
  final String term;
  final double tfSource;
  final double tfCand;
  final double idf;
  final double wSource;
  final double wCand;
  final double rawProduct;

  const _TermContribTemp({
    required this.term,
    required this.tfSource,
    required this.tfCand,
    required this.idf,
    required this.wSource,
    required this.wCand,
    required this.rawProduct,
  });
}

class _ScoredCandidate {
  final LostFound item;
  final double score;
  final double percent;
  final String levelKey;
  final String levelLabel;
  final List<MatchedTerm> topTerms;
  final int tokenCount;
  final bool meetsThreshold;

  const _ScoredCandidate({
    required this.item,
    required this.score,
    required this.percent,
    required this.levelKey,
    required this.levelLabel,
    required this.topTerms,
    required this.tokenCount,
    required this.meetsThreshold,
  });
}
