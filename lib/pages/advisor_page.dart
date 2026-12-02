// lib/pages/advisor_page.dart
// Bilingual Hybrid RAG Advisor (/advisor) connected to https://n8n.tfunions.com/tf-rag
import 'package:flutter/material.dart';
import 'package:tf_news/data/community_intelligence_service.dart';
import 'package:tf_news/utils/ui/tf_minimal.dart';

class AdvisorPage extends StatefulWidget {
  const AdvisorPage({super.key});

  @override
  State<AdvisorPage> createState() => _AdvisorPageState();
}

class _AdvisorPageState extends State<AdvisorPage> {
  static const List<String> _samples = [
    'ازاي اجيب 7.5 في الايلتس وانا مش معايا فلوس كورس؟',
    'موقف التجنيد وتصريح السفر لو جالي قبول منحة برا مصر؟',
    'Does MIT offer need-blind full financial aid for Egyptians?',
    'How do Egyptian high school students qualify for Regeneron ISEF?',
  ];

  final TextEditingController _ctrl = TextEditingController();
  bool _loading = false;
  String? _error;
  RagAskResponse? _res;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _ask([String? overrideQuery]) async {
    final q = (overrideQuery ?? _ctrl.text).trim();
    if (q.length < 2) return;
    if (overrideQuery != null) {
      _ctrl.text = q;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final out = await CommunityIntelligenceService.askAdvisor(q);
      if (!mounted) return;
      setState(() {
        _res = out;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not reach the RAG Advisor right now. Try again shortly.';
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return TfPage(
      backLabel: 'Home',
      slivers: (_, l) => [
        l.gap(l.small ? 24 : 40),
        l.box(
          TfTitle(
            title: 'Ask TF Bilingual Advisor',
            subtitle:
                'Search across 118,432 verified official & student community chunks in Arabic or English — strictly separating official rules from peer tips.',
            small: l.small,
          ),
        ),
        l.gap(16),
        l.box(
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: tfPaper,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: tfHair),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _ctrl,
                  minLines: 2,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _ask(),
                  style: const TextStyle(fontSize: 14.5, color: tfInk),
                  decoration: InputDecoration(
                    hintText:
                        'اكتب سؤالك بالعربي أو الإنجليزي (مثال: شروط منحة Chevening أو التقديم على ISEF)...',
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
                      borderSide: const BorderSide(color: tfNavy, width: 1.4),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in _samples)
                      InkWell(
                        onTap: _loading ? null : () => _ask(s),
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                          decoration: BoxDecoration(
                            color: tfTile,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: tfHair),
                          ),
                          child: Text(
                            s.length > 48 ? '${s.substring(0, 48)}...' : s,
                            style: const TextStyle(fontSize: 12, color: tfMuted),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ElevatedButton(
                      onPressed: _loading ? null : _ask,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: tfNavy,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(_loading ? 'Searching 118k+ chunks...' : 'Ask Advisor →'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => CommunityIntelligenceService.openUrl(
                          'https://guides.tfunions.com/blind-spots'),
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
                      label: const Text('5-Tap Blind-Spot Radar & PDF'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: tfNavy,
                        side: const BorderSide(color: tfHair),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (_loading) ...[
          l.gap(16),
          l.box(const TfRowSkeletons(count: 3)),
        ],
        if (_error != null) ...[
          l.gap(16),
          l.box(
            TfEmpty(
              title: 'Connection delayed',
              message: _error,
              actionLabel: 'Retry',
              onAction: _ask,
            ),
          ),
        ],
        if (_res != null && !_loading) ..._buildResults(l, _res!),
      ],
    );
  }

  List<Widget> _buildResults(TfLayout l, RagAskResponse r) {
    final isAr = r.lang == 'ar';
    return [
      l.gap(20),
      l.box(
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: tfPaper,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: tfHair),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: tfTealSoft,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: tfTealBorder),
                    ),
                    child: Text(
                      'Hybrid RAG · ${r.modelUsed}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: tfGood,
                      ),
                    ),
                  ),
                  if (r.totalMs > 0)
                    Text(
                      '${r.totalMs} ms',
                      style: const TextStyle(fontSize: 12, color: tfMuted),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              Directionality(
                textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
                child: SelectableText(
                  r.answer,
                  style: const TextStyle(fontSize: 14.5, color: tfInk, height: 1.7),
                ),
              ),
            ],
          ),
        ),
      ),
      if (r.unknownUnknowns.isNotEmpty) ...[
        l.gap(18),
        l.box(const AdSectionLabel(text: 'Proactive Unknown Unknowns')),
        l.gap(10),
        l.box(
          Column(
            children: [
              for (final b in r.unknownUnknowns)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFBF6EE),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFEBD4B0)),
                  ),
                  child: Directionality(
                    textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isAr && b.titleAr.isNotEmpty ? b.titleAr : b.titleEn,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: tfInk,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isAr && b.trapAr.isNotEmpty ? b.trapAr : b.trapEn,
                          style: const TextStyle(fontSize: 13.5, color: tfMuted, height: 1.5),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          isAr && b.earlyActionAr.isNotEmpty ? b.earlyActionAr : b.earlyActionEn,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: tfGood,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
      if (r.citations.isNotEmpty) ...[
        l.gap(18),
        l.box(const AdSectionLabel(text: 'Grounded Citations & Verified Links')),
        l.gap(10),
        l.box(
          Column(
            children: [
              for (final c in r.citations)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: tfPaper,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: tfHair),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '[${c.rank}] ${c.tierBadge}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: tfGood,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        c.title,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: tfInk,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        c.excerpt,
                        style: const TextStyle(fontSize: 13, color: tfMuted, height: 1.5),
                      ),
                      if (c.urls.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 10,
                          runSpacing: 6,
                          children: [
                            for (final u in c.urls.take(2))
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
                ),
            ],
          ),
        ),
      ],
    ];
  }
}

class AdSectionLabel extends StatelessWidget {
  final String text;
  const AdSectionLabel({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        fontFamily: 'Bricolage Grotesque',
        fontSize: 21,
        fontWeight: FontWeight.w700,
        color: tfInk,
        letterSpacing: -0.4,
      ),
    );
  }
}
