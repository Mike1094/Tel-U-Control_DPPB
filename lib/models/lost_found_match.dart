import 'lost_found.dart';

/// Detail kontribusi satu kata/token pada kemiripan TF-IDF + Cosine Similarity.
class MatchedTerm {
  final String term;
  final double tfSource;
  final double tfCandidate;
  final double idf;
  final double tfidfSource;
  final double tfidfCandidate;
  final double contribution;
  final double sharePercent;

  const MatchedTerm({
    required this.term,
    required this.tfSource,
    required this.tfCandidate,
    required this.idf,
    required this.tfidfSource,
    required this.tfidfCandidate,
    required this.contribution,
    required this.sharePercent,
  });

  factory MatchedTerm.fromJson(Map<String, dynamic> json) {
    return MatchedTerm(
      term: json['term']?.toString() ?? '',
      tfSource: _toDouble(json['tf_source']),
      tfCandidate: _toDouble(json['tf_candidate']),
      idf: _toDouble(json['idf']),
      tfidfSource: _toDouble(json['tfidf_source']),
      tfidfCandidate: _toDouble(json['tfidf_candidate']),
      contribution: _toDouble(json['contribution']),
      sharePercent: _toDouble(json['share_percent']),
    );
  }
}

/// Rincian skor per kandidat untuk drawer "Detail Perhitungan ML".
class CandidateScoreBreakdown {
  final int candidateId;
  final String namaBarang;
  final String lokasi;
  final String status;
  final double similarityScore;
  final double similarityPercent;
  final String matchLevel;
  final bool meetsThreshold;
  final int tokenCount;
  final List<MatchedTerm> topMatchedTerms;
  final String candidateStatus;

  const CandidateScoreBreakdown({
    required this.candidateId,
    required this.namaBarang,
    required this.lokasi,
    required this.status,
    required this.similarityScore,
    required this.similarityPercent,
    required this.matchLevel,
    required this.meetsThreshold,
    required this.tokenCount,
    this.topMatchedTerms = const [],
    this.candidateStatus = 'suggested',
  });

  factory CandidateScoreBreakdown.fromJson(Map<String, dynamic> json) {
    final termsRaw = json['top_matched_terms'] is List
        ? json['top_matched_terms'] as List
        : const [];
    return CandidateScoreBreakdown(
      candidateId: _toInt(json['candidate_id']),
      namaBarang: json['nama_barang']?.toString() ?? '',
      lokasi: json['lokasi']?.toString() ?? '-',
      status: json['status']?.toString() ?? 'open',
      similarityScore: _toDouble(json['similarity_score']),
      similarityPercent: _toDouble(json['similarity_percent']),
      matchLevel: json['match_level']?.toString() ?? 'Rendah',
      meetsThreshold: json['meets_threshold'] == true,
      tokenCount: _toInt(json['token_count']),
      topMatchedTerms: termsRaw
          .whereType<Map>()
          .map((m) => MatchedTerm.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
      candidateStatus: json['candidate_status']?.toString() ?? 'suggested',
    );
  }
}

/// Satu kandidat rekomendasi hasil pencocokan ML TF-IDF + Cosine Similarity.
class LostFoundMatchRecommendation {
  final LostFound candidateItem;
  final double similarityScore;
  final double similarityPercent;
  final String matchLevel;
  final String matchLevelKey; // 'sangat_mirip', 'cukup_mirip', 'rendah'
  final List<MatchedTerm> topMatchedTerms;
  final String candidateStatus; // 'suggested', 'marked', 'verified'
  final int? markedBy;
  final String? computedAt;

  const LostFoundMatchRecommendation({
    required this.candidateItem,
    required this.similarityScore,
    required this.similarityPercent,
    required this.matchLevel,
    required this.matchLevelKey,
    this.topMatchedTerms = const [],
    this.candidateStatus = 'suggested',
    this.markedBy,
    this.computedAt,
  });

  bool get isMarked => candidateStatus == 'marked';

  LostFoundMatchRecommendation copyWith({
    LostFound? candidateItem,
    String? candidateStatus,
    int? markedBy,
  }) {
    return LostFoundMatchRecommendation(
      candidateItem: candidateItem ?? this.candidateItem,
      similarityScore: similarityScore,
      similarityPercent: similarityPercent,
      matchLevel: matchLevel,
      matchLevelKey: matchLevelKey,
      topMatchedTerms: topMatchedTerms,
      candidateStatus: candidateStatus ?? this.candidateStatus,
      markedBy: markedBy ?? this.markedBy,
      computedAt: computedAt,
    );
  }

  factory LostFoundMatchRecommendation.fromJson(Map<String, dynamic> json) {
    final candJson = json['candidate_item'] is Map
        ? Map<String, dynamic>.from(json['candidate_item'] as Map)
        : <String, dynamic>{};
    final termsRaw = json['top_matched_terms'] is List
        ? json['top_matched_terms'] as List
        : const [];

    return LostFoundMatchRecommendation(
      candidateItem: LostFound.fromJson(candJson),
      similarityScore: _toDouble(json['similarity_score']),
      similarityPercent: _toDouble(json['similarity_percent']),
      matchLevel: json['match_level']?.toString() ?? 'Rendah',
      matchLevelKey: json['match_level_key']?.toString() ?? 'rendah',
      topMatchedTerms: termsRaw
          .whereType<Map>()
          .map((m) => MatchedTerm.fromJson(Map<String, dynamic>.from(m)))
          .toList(),
      candidateStatus: json['candidate_status']?.toString() ?? 'suggested',
      markedBy: json['marked_by'] != null ? _toInt(json['marked_by']) : null,
      computedAt: json['computed_at']?.toString(),
    );
  }
}

/// Parameter teknis korpus TF-IDF + Cosine Similarity untuk drawer reviewer.
class LostFoundMlParameters {
  final String algorithm;
  final int documentCount;
  final int candidatePoolCount;
  final int vocabularySize;
  final double threshold;
  final double thresholdPercent;
  final int sourceTokenCount;
  final List<String> sourceTokens;
  final List<CandidateScoreBreakdown> allCandidateScores;

  const LostFoundMlParameters({
    required this.algorithm,
    required this.documentCount,
    required this.candidatePoolCount,
    required this.vocabularySize,
    required this.threshold,
    required this.thresholdPercent,
    required this.sourceTokenCount,
    this.sourceTokens = const [],
    this.allCandidateScores = const [],
  });

  factory LostFoundMlParameters.fromJson(Map<String, dynamic> json) {
    final tokensRaw =
        json['source_tokens'] is List ? json['source_tokens'] as List : const [];
    final allRaw = json['all_candidate_scores'] is List
        ? json['all_candidate_scores'] as List
        : const [];

    return LostFoundMlParameters(
      algorithm: json['algorithm']?.toString() ??
          'TF-IDF + Cosine Similarity (Smooth IDF)',
      documentCount: _toInt(json['document_count'], fallback: 1),
      candidatePoolCount: _toInt(json['candidate_pool_count']),
      vocabularySize: _toInt(json['vocabulary_size']),
      threshold: _toDouble(json['threshold'], fallback: 0.25),
      thresholdPercent: _toDouble(json['threshold_percent'], fallback: 25.0),
      sourceTokenCount: _toInt(json['source_token_count']),
      sourceTokens: tokensRaw.map((e) => e.toString()).toList(),
      allCandidateScores: allRaw
          .whereType<Map>()
          .map(
            (m) => CandidateScoreBreakdown.fromJson(Map<String, dynamic>.from(m)),
          )
          .toList(),
    );
  }
}

/// Payload lengkap rekomendasi ML untuk satu laporan Lost & Found.
class LostFoundMatchResult {
  final int sourceItemId;
  final String targetJenis;
  final bool fromCache;
  final bool computedLocally;
  final String? computedAt;
  final String status; // 'ok', 'insufficient_text', 'no_candidates', 'no_matches_above_threshold'
  final String? message;
  final LostFoundMlParameters mlParameters;
  final List<LostFoundMatchRecommendation> recommendations;

  const LostFoundMatchResult({
    required this.sourceItemId,
    required this.targetJenis,
    required this.fromCache,
    this.computedLocally = false,
    this.computedAt,
    required this.status,
    this.message,
    required this.mlParameters,
    this.recommendations = const [],
  });

  LostFoundMatchResult copyWith({
    bool? fromCache,
    bool? computedLocally,
    List<LostFoundMatchRecommendation>? recommendations,
  }) {
    return LostFoundMatchResult(
      sourceItemId: sourceItemId,
      targetJenis: targetJenis,
      fromCache: fromCache ?? this.fromCache,
      computedLocally: computedLocally ?? this.computedLocally,
      computedAt: computedAt,
      status: status,
      message: message,
      mlParameters: mlParameters,
      recommendations: recommendations ?? this.recommendations,
    );
  }

  factory LostFoundMatchResult.fromJson(Map<String, dynamic> json) {
    final paramsRaw = json['ml_parameters'] is Map
        ? Map<String, dynamic>.from(json['ml_parameters'] as Map)
        : <String, dynamic>{};
    final recsRaw = json['recommendations'] is List
        ? json['recommendations'] as List
        : const [];

    return LostFoundMatchResult(
      sourceItemId: _toInt(json['source_item_id']),
      targetJenis: json['target_jenis']?.toString() ?? 'ditemukan',
      fromCache: json['from_cache'] == true,
      computedLocally: false,
      computedAt: json['computed_at']?.toString(),
      status: json['status']?.toString() ?? 'ok',
      message: json['message']?.toString(),
      mlParameters: LostFoundMlParameters.fromJson(paramsRaw),
      recommendations: recsRaw
          .whereType<Map>()
          .map(
            (m) => LostFoundMatchRecommendation.fromJson(
              Map<String, dynamic>.from(m),
            ),
          )
          .toList(),
    );
  }
}

double _toDouble(dynamic value, {double fallback = 0.0}) {
  if (value == null) return fallback;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString()) ?? fallback;
}

int _toInt(dynamic value, {int fallback = 0}) {
  if (value == null) return fallback;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString()) ?? fallback;
}
