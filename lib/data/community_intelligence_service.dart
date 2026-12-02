// lib/data/community_intelligence_service.dart
// Community Intelligence, Bilingual Hybrid RAG & Predictive Calendar for TF News.
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:tf_news/utils/ui/tf_minimal.dart';
import 'package:url_launcher/url_launcher.dart';

const String kTfRagBaseUrl = 'https://n8n.tfunions.com/tf-rag';

class PeerInsight {
  final String targetId;
  final String name;
  final List<String> tipsEn;
  final List<String> tipsAr;
  final String egyptQuirksAr;
  final List<String> verifiedUrls;

  const PeerInsight({
    required this.targetId,
    required this.name,
    required this.tipsEn,
    required this.tipsAr,
    required this.egyptQuirksAr,
    required this.verifiedUrls,
  });

  factory PeerInsight.fromJson(Map<String, dynamic> j) => PeerInsight(
        targetId: (j['target_id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        tipsEn: _strList(j['tips_en']),
        tipsAr: _strList(j['tips_ar']),
        egyptQuirksAr: (j['egypt_quirks_ar'] ?? '').toString().trim(),
        verifiedUrls: _strList(j['verified_urls']),
      );
}

class CalendarProgram {
  final String key;
  final String name;
  final String category;
  final int totalMentions;
  final int activeYears;
  final List<String> peakMonths;
  final String prepTriggerMonth;
  final List<String> topUrls;

  const CalendarProgram({
    required this.key,
    required this.name,
    required this.category,
    required this.totalMentions,
    required this.activeYears,
    required this.peakMonths,
    required this.prepTriggerMonth,
    required this.topUrls,
  });

  factory CalendarProgram.fromJson(Map<String, dynamic> j) => CalendarProgram(
        key: (j['key'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        category: (j['category'] ?? 'General').toString(),
        totalMentions: _intVal(j['total_mentions']),
        activeYears: _intVal(j['active_years']),
        peakMonths: _strList(j['peak_months']),
        prepTriggerMonth: (j['recommended_prep_trigger_month'] ?? '').toString(),
        topUrls: _strList(j['top_urls']),
      );
}

class RagCitation {
  final int rank;
  final String tierBadge;
  final String sourceName;
  final String title;
  final String excerpt;
  final List<String> urls;

  const RagCitation({
    required this.rank,
    required this.tierBadge,
    required this.sourceName,
    required this.title,
    required this.excerpt,
    required this.urls,
  });

  factory RagCitation.fromJson(Map<String, dynamic> j) => RagCitation(
        rank: _intVal(j['rank']),
        tierBadge: (j['tier_badge'] ?? 'Source').toString(),
        sourceName: (j['source_name'] ?? '').toString(),
        title: (j['title'] ?? '').toString(),
        excerpt: (j['excerpt'] ?? '').toString(),
        urls: _strList(j['urls']),
      );
}

class RagBlindSpot {
  final String priority;
  final String titleEn;
  final String titleAr;
  final String trapEn;
  final String trapAr;
  final String earlyActionEn;
  final String earlyActionAr;

  const RagBlindSpot({
    required this.priority,
    required this.titleEn,
    required this.titleAr,
    required this.trapEn,
    required this.trapAr,
    required this.earlyActionEn,
    required this.earlyActionAr,
  });

  factory RagBlindSpot.fromJson(Map<String, dynamic> j) => RagBlindSpot(
        priority: (j['priority'] ?? 'high').toString(),
        titleEn: (j['title_en'] ?? '').toString(),
        titleAr: (j['title_ar'] ?? '').toString(),
        trapEn: (j['trap_en'] ?? '').toString(),
        trapAr: (j['trap_ar'] ?? '').toString(),
        earlyActionEn: (j['early_action_en'] ?? '').toString(),
        earlyActionAr: (j['early_action_ar'] ?? '').toString(),
      );
}

class RagAskResponse {
  final String lang;
  final String answer;
  final String modelUsed;
  final List<RagCitation> citations;
  final List<RagBlindSpot> unknownUnknowns;
  final int totalMs;

  const RagAskResponse({
    required this.lang,
    required this.answer,
    required this.modelUsed,
    required this.citations,
    required this.unknownUnknowns,
    required this.totalMs,
  });

  factory RagAskResponse.fromJson(Map<String, dynamic> j) {
    final timings = j['timings'] is Map
        ? Map<String, dynamic>.from(j['timings'] as Map)
        : const <String, dynamic>{};
    return RagAskResponse(
      lang: (j['lang'] ?? 'en').toString(),
      answer: (j['answer'] ?? '').toString(),
      modelUsed: (j['model_used'] ?? '').toString(),
      citations: [
        for (final c in (j['citations'] as List<dynamic>? ?? const []))
          if (c is Map) RagCitation.fromJson(Map<String, dynamic>.from(c)),
      ],
      unknownUnknowns: [
        for (final b in (j['unknown_unknowns'] as List<dynamic>? ?? const []))
          if (b is Map) RagBlindSpot.fromJson(Map<String, dynamic>.from(b)),
      ],
      totalMs: _intVal(timings['total_ask_ms']),
    );
  }
}

List<String> _strList(dynamic v) {
  if (v is! Iterable) return const [];
  return [
    for (final e in v)
      if (e != null && e.toString().trim().isNotEmpty) e.toString().trim(),
  ];
}

int _intVal(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.round();
  return int.tryParse(v?.toString() ?? '') ?? 0;
}

class CommunityIntelligenceService {
  CommunityIntelligenceService._();

  static Map<String, PeerInsight>? _peerMap;
  static List<CalendarProgram>? _calendar;

  static Future<Map<String, PeerInsight>> loadPeerInsights() async {
    if (_peerMap != null) return _peerMap!;
    final raw = await rootBundle.loadString('assets/data/peer_insights.json');
    final decoded = jsonDecode(raw);
    final byId = decoded is Map && decoded['by_target_id'] is Map
        ? Map<String, dynamic>.from(decoded['by_target_id'] as Map)
        : <String, dynamic>{};
    final out = <String, PeerInsight>{};
    for (final e in byId.entries) {
      if (e.value is Map) {
        out[e.key] = PeerInsight.fromJson(Map<String, dynamic>.from(e.value as Map));
      }
    }
    _peerMap = out;
    return out;
  }

  static Future<PeerInsight?> lookupUniversity(int uniId) async {
    final map = await loadPeerInsights();
    return map['uni:$uniId'];
  }

  static Future<PeerInsight?> lookupProgram(String key, String name) async {
    final map = await loadPeerInsights();
    final exact = map['prog:$key'];
    if (exact != null) return exact;
    final keyLow = key.toLowerCase();
    final nameLow = name.toLowerCase();
    for (final entry in map.entries) {
      if (!entry.key.startsWith('prog:')) continue;
      final slugWord = entry.key.replaceFirst('prog:', '').split('-').first;
      if (slugWord.length >= 3 &&
          (keyLow.contains(slugWord) || nameLow.contains(slugWord))) {
        return entry.value;
      }
    }
    return null;
  }

  static Future<List<CalendarProgram>> loadCalendar() async {
    if (_calendar != null) return _calendar!;
    final raw = await rootBundle.loadString('assets/data/opportunity_calendar.json');
    final decoded = jsonDecode(raw);
    final list = <CalendarProgram>[];
    if (decoded is List) {
      for (final item in decoded) {
        if (item is Map) {
          list.add(CalendarProgram.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    _calendar = list;
    return list;
  }

  static Future<RagAskResponse> askAdvisor(
    String query, {
    String lang = 'auto',
    String stage = '',
    String goal = '',
    int topK = 8,
  }) async {
    final res = await http
        .post(
          Uri.parse('$kTfRagBaseUrl/api/rag/ask'),
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'query': query.trim(),
            'lang': lang,
            'stage': stage,
            'goal': goal,
            'top_k': topK,
          }),
        )
        .timeout(const Duration(seconds: 45));
    if (res.statusCode != 200) {
      throw Exception('Advisor HTTP ${res.statusCode}');
    }
    final decoded = jsonDecode(utf8.decode(res.bodyBytes));
    if (decoded is! Map) {
      throw Exception('Invalid advisor response');
    }
    return RagAskResponse.fromJson(Map<String, dynamic>.from(decoded));
  }

  static Future<void> openUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null) return;
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}

class PeerRealityCard extends StatelessWidget {
  final PeerInsight insight;
  const PeerRealityCard({super.key, required this.insight});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: tfPaper,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tfHair),
        boxShadow: const [
          BoxShadow(color: Color(0x0A161A22), blurRadius: 4, offset: Offset(0, 1)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                      decoration: BoxDecoration(
                        color: tfTealSoft,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: tfTealBorder),
                      ),
                      child: const Text(
                        'Community Wisdom · Egypt',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: tfGood,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Egyptian Student Peer Reality',
                      style: TextStyle(
                        fontFamily: 'Bricolage Grotesque',
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: tfInk,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => Get.toNamed('/advisor'),
                child: const Text(
                  'Ask Advisor →',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: tfNavy,
                  ),
                ),
              ),
            ],
          ),
          if (insight.tipsEn.isNotEmpty) ...[
            const SizedBox(height: 12),
            for (final tip in insight.tipsEn)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('• ', style: TextStyle(color: tfGood, fontWeight: FontWeight.w700)),
                    Expanded(
                      child: Text(
                        tip,
                        style: const TextStyle(fontSize: 13.5, color: tfInk, height: 1.5),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (insight.tipsAr.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Divider(height: 1, thickness: 0.6, color: tfHair),
            const SizedBox(height: 10),
            Directionality(
              textDirection: TextDirection.rtl,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final tip in insight.tipsAr)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('• ', style: TextStyle(color: tfGood, fontWeight: FontWeight.w700)),
                          Expanded(
                            child: Text(
                              tip,
                              style: const TextStyle(fontSize: 13.5, color: tfInk, height: 1.6),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (insight.egyptQuirksAr.isNotEmpty) ...[
            const SizedBox(height: 8),
            Directionality(
              textDirection: TextDirection.rtl,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFBF6EE),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFFEBD4B0)),
                ),
                child: Text(
                  'ملاحظة خاصة بالطلاب المصريين: ${insight.egyptQuirksAr}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: tfInk,
                    height: 1.55,
                  ),
                ),
              ),
            ),
          ],
          if (insight.verifiedUrls.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 6,
              children: [
                for (final u in insight.verifiedUrls.take(3))
                  InkWell(
                    onTap: () => CommunityIntelligenceService.openUrl(u),
                    child: Text(
                      u,
                      style: const TextStyle(
                        fontSize: 12,
                        color: tfNavy,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
