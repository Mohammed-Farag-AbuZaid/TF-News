// lib/pages/advisor_page.dart
// Bilingual Hybrid RAG Advisor (/advisor) connected to https://n8n.tfunions.com/tf-rag
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:get/get.dart';
import 'package:tf_news/data/community_intelligence_service.dart';
import 'package:tf_news/utils/ui/tf_minimal.dart';

class AdvisorPage extends StatefulWidget {
  const AdvisorPage({super.key});

  @override
  State<AdvisorPage> createState() => _AdvisorPageState();
}

class _AdvisorPageState extends State<AdvisorPage> {
  final TextEditingController _ctrl = TextEditingController();
  bool _loading = false;
  bool _copied = false;
  String? _error;
  RagAskResponse? _res;

  String _lang = 'auto';
  String _stage = '';
  String _goal = '';

  static const _starters = [
    (
      'IELTS & Onsi Sawiris prep',
      'What IELTS score, essays, and Egyptian military/graduation documents are needed for Onsi Sawiris and Chevening scholarships?',
    ),
    (
      'أخطاء التقديم في المنح',
      'ما هي أهم أخطاء الطلاب المصريين في التقديم على المنح والقبول الجامعي وكيف أتجنبها؟',
    ),
    (
      'Need-blind vs tuition waivers',
      'Compare US need-blind financial aid vs European tuition-free public universities for an Egyptian STEM undergraduate.',
    ),
    (
      'Blocked portals & Visa prep',
      'ما هي العقبات الشائعة للطلاب المصريين في التحويلات البنكية، التصديقات (MOFA)، وفيزا الدراسة؟',
    ),
  ];

  static const _langs = [
    ('auto', 'Auto detect'),
    ('ar', 'العربية'),
    ('en', 'English'),
  ];

  static const _stages = [
    ('', 'Any stage'),
    ('high_school', 'High School'),
    ('undergrad', 'Undergraduate'),
    ('grad', 'Master / PhD'),
  ];

  static const _goals = [
    ('', 'Any goal'),
    ('full_scholarship', 'Full Scholarship'),
    ('admissions', 'Admissions'),
    ('research', 'Research / Exchange'),
  ];

  @override
  void initState() {
    super.initState();
    final arg = Get.arguments;
    final paramQ = Get.parameters['q'];
    final initial = arg is String && arg.trim().isNotEmpty
        ? arg.trim()
        : (paramQ != null && paramQ.trim().isNotEmpty ? paramQ.trim() : '');
    if (initial.isNotEmpty) {
      _ctrl.text = initial;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ask(initial);
      });
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _ask([String? overrideQuery]) async {
    final q = (overrideQuery ?? _ctrl.text).trim();
    if (q.isEmpty || _loading) return;
    if (overrideQuery != null) {
      _ctrl.text = overrideQuery;
    }
    setState(() {
      _loading = true;
      _error = null;
      _copied = false;
    });
    try {
      final res = await CommunityIntelligenceService.askAdvisor(
        q,
        lang: _lang,
        stage: _stage,
        goal: _goal,
      );
      if (!mounted) return;
      setState(() {
        _res = res;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not reach the RAG Advisor right now. Please retry.';
        _loading = false;
      });
    }
  }

  Future<void> _copyAnswer(String answer) async {
    await Clipboard.setData(ClipboardData(text: answer));
    if (!mounted) return;
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isRtl = _res?.lang == 'ar';
    return TfPage(
      backLabel: 'Home',
      slivers: (context, l) => [
        l.gap(16),
        l.box(
          TfTitle(
            title: 'Bilingual AI Admissions Advisor',
            subtitle:
                'Ask in Arabic or English. Answers synthesize 118,432 indexed community messages, verified Egyptian playbooks, myth checks, and official scholarship portals.',
            small: l.small,
          ),
        ),
        l.gap(12),
        l.box(_evidenceLegend()),
        l.gap(16),
        l.box(_queryCard()),
        l.gap(16),
        if (_loading) l.box(_loadingCard()),
        if (_error != null)
          l.box(
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _error!,
                      style: const TextStyle(fontSize: 13.5, color: tfUrgent),
                    ),
                  ),
                  const SizedBox(width: 12),
                  TfTextAction(label: 'Retry', onPressed: () => _ask()),
                ],
              ),
            ),
          ),
        if (_res != null) ...[
          l.box(_answerCard(_res!, isRtl)),
          if (_res!.citations.isNotEmpty) ...[
            l.gap(16),
            l.box(_citationsCard(_res!.citations)),
          ],
          if (_res!.unknownUnknowns.isNotEmpty) ...[
            l.gap(16),
            l.box(_blindSpotsCard(_res!.unknownUnknowns, isRtl)),
          ],
        ],
        l.gap(32),
      ],
    );
  }

  Widget _evidenceLegend() {
    const tiers = [
      ('Tier 1', 'Official Portals & FAQs'),
      ('Tier 2', 'Egyptian Applicant Reality'),
      ('Tier 3', 'Myth-Busting & Blind Spots'),
      ('Tier 4', '118,432 Telegram & WhatsApp Posts'),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final t in tiers)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: tfPaper,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: tfHair),
            ),
            child: RichText(
              text: TextSpan(
                style: const TextStyle(fontSize: 12, color: tfMuted),
                children: [
                  TextSpan(
                    text: '${t.$1}: ',
                    style: const TextStyle(
                      fontFamily: 'JetBrains Mono',
                      fontWeight: FontWeight.w700,
                      color: tfNavy,
                    ),
                  ),
                  TextSpan(text: t.$2),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _loadingCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: tfPaper,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tfHair),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LinearProgressIndicator(
            color: tfNavy,
            backgroundColor: tfTile,
            minHeight: 4,
          ),
          SizedBox(height: 12),
          Text(
            'Searching 118,432 community posts, verifying official citations, and checking Egyptian applicant blind spots — typically takes 12–20 seconds...',
            style: TextStyle(fontSize: 13.5, color: tfMuted, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _filterGroup(
    String label,
    List<(String, String)> options,
    String current,
    ValueChanged<String> onChanged,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$label:',
          style: const TextStyle(
            fontFamily: 'JetBrains Mono',
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: tfMuted,
          ),
        ),
        const SizedBox(width: 6),
        for (final opt in options) ...[
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: InkWell(
              onTap: () => onChanged(opt.$1),
              borderRadius: BorderRadius.circular(7),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: current == opt.$1 ? tfNavy : tfTile,
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: current == opt.$1 ? tfNavy : tfHair,
                  ),
                ),
                child: Text(
                  opt.$2,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: current == opt.$1 ? Colors.white : tfInk,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _queryCard() {
    return Container(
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
          Wrap(
            spacing: 14,
            runSpacing: 10,
            children: [
              _filterGroup('Lang', _langs, _lang, (v) => setState(() => _lang = v)),
              _filterGroup('Stage', _stages, _stage, (v) => setState(() => _stage = v)),
              _filterGroup('Goal', _goals, _goal, (v) => setState(() => _goal = v)),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _ctrl,
            minLines: 2,
            maxLines: 5,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => _ask(),
            style: const TextStyle(fontSize: 14.5, color: tfInk, height: 1.5),
            decoration: InputDecoration(
              hintText:
                  'Ask in Arabic or English — e.g. "How do I prepare for Chevening from Egypt?" or "شروط منحة ساويرس وتفاصيل الأيلتس"',
              hintStyle: const TextStyle(fontSize: 13.5, color: tfMuted),
              filled: true,
              fillColor: tfCanvas,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: tfHair),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: tfHair),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: tfAccent, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              ElevatedButton.icon(
                onPressed: _loading ? null : () => _ask(),
                icon: Icon(
                  _loading ? Icons.hourglass_top_rounded : Icons.auto_awesome_outlined,
                  size: 17,
                ),
                label: Text(_loading ? 'Synthesizing answer...' : 'Ask Advisor'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: tfNavy,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: tfNavy.withValues(alpha: 0.72),
                  disabledForegroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
              ),
              if (_ctrl.text.trim().isNotEmpty && !_loading) ...[
                const SizedBox(width: 10),
                TextButton(
                  onPressed: () {
                    _ctrl.clear();
                    setState(() {});
                  },
                  child: const Text('Clear', style: TextStyle(color: tfMuted)),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'Popular starting questions',
            style: TextStyle(
              fontFamily: 'JetBrains Mono',
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: tfMuted,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in _starters)
                InkWell(
                  onTap: _loading ? null : () => _ask(s.$2),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                    decoration: BoxDecoration(
                      color: tfTile,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: tfHair),
                    ),
                    child: Directionality(
                      textDirection: RegExp(r'[\u0600-\u06FF]').hasMatch(s.$1)
                          ? TextDirection.rtl
                          : TextDirection.ltr,
                      child: Text(
                        s.$1,
                        style: const TextStyle(
                          fontSize: 13,
                          color: tfInk,
                          fontWeight: FontWeight.w500,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  MarkdownStyleSheet _markdownStyle(bool isRtl) {
    final base = TextStyle(
      fontSize: 14.5,
      color: tfInk,
      height: isRtl ? 1.85 : 1.65,
    );
    return MarkdownStyleSheet(
      p: base,
      pPadding: const EdgeInsets.only(bottom: 10),
      h1: const TextStyle(
        fontFamily: 'Bricolage Grotesque',
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: tfInk,
        height: 1.3,
      ),
      h2: const TextStyle(
        fontFamily: 'Bricolage Grotesque',
        fontSize: 17.5,
        fontWeight: FontWeight.w700,
        color: tfNavy,
        height: 1.35,
      ),
      h3: const TextStyle(
        fontFamily: 'Bricolage Grotesque',
        fontSize: 15.5,
        fontWeight: FontWeight.w700,
        color: tfInk,
        height: 1.4,
      ),
      h1Padding: const EdgeInsets.only(top: 10, bottom: 6),
      h2Padding: const EdgeInsets.only(top: 12, bottom: 6),
      h3Padding: const EdgeInsets.only(top: 10, bottom: 4),
      strong: const TextStyle(fontWeight: FontWeight.w700, color: tfInk),
      em: const TextStyle(fontStyle: FontStyle.italic, color: tfInk),
      listBullet: const TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w700,
        color: tfGood,
      ),
      listIndent: 20,
      a: const TextStyle(
        color: tfNavy,
        fontWeight: FontWeight.w600,
        decoration: TextDecoration.underline,
      ),
      code: const TextStyle(
        fontFamily: 'JetBrains Mono',
        fontSize: 12.5,
        color: tfNavy,
        backgroundColor: tfTile,
      ),
      blockquote: const TextStyle(
        fontSize: 14,
        color: tfMuted,
        height: 1.55,
      ),
      blockquotePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      blockquoteDecoration: BoxDecoration(
        color: const Color(0xFFFAF9F6),
        borderRadius: BorderRadius.circular(8),
        border: Border(
          left: isRtl ? BorderSide.none : const BorderSide(color: tfAccent, width: 3),
          right: isRtl ? const BorderSide(color: tfAccent, width: 3) : BorderSide.none,
        ),
      ),
    );
  }

  Widget _answerCard(RagAskResponse r, bool isRtl) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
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
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                  color: tfTealSoft,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: tfTealBorder),
                ),
                child: Text(
                  'Grounded Brief · ${r.citations.length} citations',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: tfGood,
                  ),
                ),
              ),
              Text(
                '${r.modelUsed} · ${(r.totalMs / 1000).toStringAsFixed(1)}s',
                style: const TextStyle(
                  fontFamily: 'JetBrains Mono',
                  fontSize: 11.5,
                  color: tfMuted,
                ),
              ),
              TextButton.icon(
                onPressed: () => _copyAnswer(r.answer),
                icon: Icon(
                  _copied ? Icons.check_rounded : Icons.copy_rounded,
                  size: 14,
                  color: tfNavy,
                ),
                label: Text(
                  _copied ? 'Copied' : 'Copy brief',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: tfNavy,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, thickness: 0.7, color: tfHair),
          const SizedBox(height: 14),
          Directionality(
            textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
            child: MarkdownBody(
              data: r.answer,
              selectable: true,
              onTapLink: (_, href, _) {
                if (href != null) {
                  CommunityIntelligenceService.openUrl(href);
                }
              },
              styleSheet: _markdownStyle(isRtl),
            ),
          ),
        ],
      ),
    );
  }

  Widget _citationsCard(List<RagCitation> citations) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: tfPaper,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: tfHair),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Verified Evidence & Community Sources (${citations.length})',
            style: const TextStyle(
              fontFamily: 'Bricolage Grotesque',
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: tfInk,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Sources retrieved from the TF Unions RAG index supporting the brief above.',
            style: TextStyle(fontSize: 12.5, color: tfMuted),
          ),
          const SizedBox(height: 12),
          for (final c in citations) ...[
            Builder(builder: (_) {
              final cleaned = _cleanCitationExcerpt(c.excerpt);
              final uniqueUrls = _dedupeUrls(c.urls);
              return Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: tfCanvas,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: tfHair),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: tfPaper,
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(color: tfHair),
                          ),
                          child: Text(
                            '[${c.rank}] ${c.tierBadge}',
                            style: const TextStyle(
                              fontFamily: 'JetBrains Mono',
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: tfNavy,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            c.sourceName,
                            style: const TextStyle(fontSize: 12, color: tfMuted),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    if (c.title.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        c.title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: tfInk,
                        ),
                      ),
                    ],
                    if (cleaned.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        cleaned,
                        style: const TextStyle(fontSize: 13, color: tfMuted, height: 1.5),
                      ),
                    ],
                    if (uniqueUrls.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        children: [
                          for (final u in uniqueUrls.take(2))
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
            }),
          ],
        ],
      ),
    );
  }

  String _cleanCitationExcerpt(String raw) {
    var s = raw
        .replaceAll(RegExp(r'#{1,6}\s*'), '')
        .replaceAll(RegExp(r'\*\*|\_\_|`'), '')
        .replaceAll(RegExp(r"""\['"""), '')
        .replaceAll(RegExp(r"""'\]"""), '')
        .replaceAll(RegExp(r"""',\s*'"""), ' · ')
        .replaceAll(RegExp(r'^\s*[-*•]+\s*', multiLine: true), '· ')
        .replaceAll(RegExp(r'\s*\|\s*'), ' · ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (s.length > 260) {
      final cut = s.lastIndexOf(' ', 260);
      s = '${s.substring(0, cut > 140 ? cut : 260).trimRight()}…';
    }
    return s;
  }

  List<String> _dedupeUrls(List<String> rawUrls) {
    final seen = <String>{};
    final out = <String>[];
    for (final raw in rawUrls) {
      final noHash = raw.split('#').first.trim();
      if (noHash.isEmpty) continue;
      final key = noHash.endsWith('/') && noHash.length > 8
          ? noHash.substring(0, noHash.length - 1)
          : noHash;
      if (seen.add(key.toLowerCase())) {
        out.add(noHash);
      }
    }
    return out;
  }

  Widget _blindSpotsCard(List<RagBlindSpot> spots, bool isRtl) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFFBF6EE),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFEBD4B0)),
      ),
      child: Directionality(
        textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isRtl
                  ? 'نقاط عمى وعقبات شائعة للطلاب المصريين'
                  : 'Egyptian Applicant Blind Spots & Traps',
              style: const TextStyle(
                fontFamily: 'Bricolage Grotesque',
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: tfInk,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              isRtl
                  ? 'أبرز العقبات الإدارية ومشاكل البوابات والأوراق التي واجهها المتقدمون المصريون سابقاً.'
                  : 'Common administrative, portal, and documentation bottlenecks reported by past Egyptian applicants.',
              style: const TextStyle(fontSize: 12.5, color: tfMuted),
            ),
            const SizedBox(height: 12),
            for (final b in spots)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      isRtl && b.titleAr.isNotEmpty ? b.titleAr : b.titleEn,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF92400E),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      isRtl && b.trapAr.isNotEmpty ? b.trapAr : b.trapEn,
                      style: const TextStyle(fontSize: 13.5, color: tfInk, height: 1.5),
                    ),
                    if ((isRtl ? b.earlyActionAr : b.earlyActionEn).isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        isRtl
                            ? 'الحل المبكر: ${b.earlyActionAr}'
                            : 'Early move: ${b.earlyActionEn}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: tfGood,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
