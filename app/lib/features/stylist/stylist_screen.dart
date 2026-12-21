import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/models.dart';
import '../../core/providers.dart';
import '../../design/components/basics.dart';
import '../../design/tokens.dart';
import '../today/outfit_actions.dart';

final stylistStatusProvider = FutureProvider<Json>((ref) => ref.watch(apiProvider).get<Json>('/stylist/status'));

class _Msg {
  _Msg(this.role, this.content, {this.outfits = const [], this.context, this.generatedBy, this.failed = false});
  final String role;
  final String content;
  final List<Outfit> outfits;
  final Json? context;
  final String? generatedBy;
  final bool failed;
}

class StylistScreen extends ConsumerStatefulWidget {
  const StylistScreen({super.key, this.prefill});
  final String? prefill;
  @override
  ConsumerState<StylistScreen> createState() => _StylistScreenState();
}

class _StylistScreenState extends ConsumerState<StylistScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final List<_Msg> _msgs = [];
  String? _conversationId;
  bool _sending = false;
  String? _lastPrefill;

  static const _starters = [
    'O que vestir para um jantar hoje?',
    'Quero um look confortável para trabalhar',
    'Como deixar meu look mais elegante sem comprar nada?',
    'O que está faltando no meu guarda-roupa?',
  ];

  @override
  void initState() {
    super.initState();
    _applyPrefill();
  }

  @override
  void didUpdateWidget(StylistScreen old) {
    super.didUpdateWidget(old);
    _applyPrefill();
  }

  void _applyPrefill() {
    final p = widget.prefill;
    if (p != null && p.isNotEmpty && p != _lastPrefill) {
      _lastPrefill = p;
      WidgetsBinding.instance.addPostFrameCallback((_) => _send(p));
    }
  }

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _send([String? text]) async {
    final msg = (text ?? _input.text).trim();
    if (msg.isEmpty || _sending) return;
    _input.clear();
    setState(() {
      _msgs.add(_Msg('user', msg));
      _sending = true;
    });
    _toBottom();
    try {
      final r = await ref.read(apiProvider).post<Json>('/stylist/chat', {'message': msg, 'conversation_id': ?_conversationId});
      final reply = Map<String, dynamic>.from(r['reply']);
      _conversationId = r['conversation_id'];
      setState(
        () => _msgs.add(
          _Msg(
            'assistant',
            reply['content'],
            outfits: (r['outfits'] as List).map((o) => Outfit(Map<String, dynamic>.from(o))).toList(),
            context: Map<String, dynamic>.from(reply['context_used'] ?? {}),
            generatedBy: reply['generated_by'],
          ),
        ),
      );
    } catch (e) {
      setState(() => _msgs.add(_Msg('assistant', ApiClient.toApiException(e).message, failed: true)));
    } finally {
      if (mounted) setState(() => _sending = false);
      _toBottom();
    }
  }

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_scroll.hasClients) {
      _scroll.animateTo(_scroll.position.maxScrollExtent, duration: Motion.of(context, Motion.base), curve: Curves.easeOut);
    }
  });

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(stylistStatusProvider).value;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        title: Text('Stylist', style: display(30)),
        actions: [
          if (_msgs.isNotEmpty)
            IconButton(
              tooltip: 'Nova conversa',
              icon: const Icon(LucideIcons.squarePen),
              onPressed: () => setState(() {
                _msgs.clear();
                _conversationId = null;
              }),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _msgs.isEmpty
                  ? ListView(
                      padding: const EdgeInsets.fromLTRB(20, Space.md, 20, Space.xl),
                      children: [
                        Text('Pergunte sobre o seu guarda-roupa.', style: display(30, height: 1.1)),
                        const SizedBox(height: Space.md),
                        Text(
                          'Eu monto looks só com peças que você cadastrou, considerando ocasião, clima e seu estilo. '
                          'Não invento peças e não recomendo compras pagas.',
                          style: t.bodyMedium?.copyWith(color: AppColors.inkMuted),
                        ),
                        const SizedBox(height: Space.xl),
                        // Questions set like the contents page of a magazine.
                        for (final s in _starters)
                          Semantics(
                            button: true,
                            child: InkWell(
                              onTap: () => _send(s),
                              child: Container(
                                constraints: const BoxConstraints(minHeight: minTouch),
                                padding: const EdgeInsets.symmetric(vertical: Space.md),
                                decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
                                child: Text(s, style: display(21, italic: true, height: 1.25)),
                              ),
                            ),
                          ),
                        const SizedBox(height: Space.lg),
                        if (status != null)
                          Text(
                            status['available'] == true
                                ? 'Respostas redigidas por um modelo de linguagem a partir dos looks do motor de regras.'
                                : 'Modelo de linguagem indisponível: respondo com textos do motor de regras.',
                            style: t.bodySmall,
                          ),
                      ],
                    )
                  : ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(20, Space.md, 20, Space.lg),
                      itemCount: _msgs.length + (_sending ? 1 : 0),
                      itemBuilder: (_, i) => i == _msgs.length ? const _Typing() : _Bubble(_msgs[i]),
                    ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, Space.sm, 8, Space.sm),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 1000,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(hintText: 'Escreva sua pergunta…', counterText: ''),
                    ),
                  ),
                  const SizedBox(width: Space.sm),
                  TextButton(onPressed: _sending ? null : () => _send(), child: const Text('Perguntar')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Typing extends StatelessWidget {
  const _Typing();
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Stylist está respondendo',
    child: const Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: Space.sm),
        child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
      ),
    ),
  );
}

/// The conversation set as an interview, not chat bubbles: the question as a
/// pull quote with a brass rule, the answer as a text column, looks on the table.
class _Bubble extends StatelessWidget {
  const _Bubble(this.m);
  final _Msg m;
  @override
  Widget build(BuildContext context) {
    final mine = m.role == 'user';
    if (mine) {
      return Semantics(
        label: 'Você perguntou: ${m.content}',
        excludeSemantics: true,
        child: Padding(
          padding: const EdgeInsets.only(top: Space.xl, bottom: Space.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(width: 2, height: 44, margin: const EdgeInsets.only(top: 4, right: Space.md), color: Couture.brass),
              Expanded(child: Text(m.content, style: display(22, italic: true, height: 1.25))),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: m.failed
                ? Notice(m.content, kind: NoticeKind.error)
                : SelectableText(m.content, style: ui(16, color: AppColors.ink, height: 1.6)),
          ),
          if (m.context != null) _ContextLine(m.context!, m.generatedBy),
          for (final o in m.outfits)
            Padding(
              padding: const EdgeInsets.only(top: Space.xl),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: LiveOutfitCard(outfit: o, compact: true, onPieceTap: (p) => context.push('/peca/${p.item.id}')),
              ),
            ),
        ],
      ),
    );
  }
}

/// Transparency: what the reply was based on.
class _ContextLine extends StatelessWidget {
  const _ContextLine(this.c, this.generatedBy);
  final Json c;
  final String? generatedBy;
  @override
  Widget build(BuildContext context) {
    final parts = <String>[
      if (c['pecas_consideradas'] != null) '${c['pecas_consideradas']} peças',
      if (c['clima'] != null) 'clima: ${c['clima']}',
      if (c['perfil_de_estilo'] == true) 'seu perfil de estilo',
      if (c['paleta_de_cores'] != null) 'sua paleta',
    ];
    final by = (generatedBy ?? '').startsWith('ia') ? 'texto por IA' : 'texto por regras';
    return Padding(
      padding: const EdgeInsets.only(top: Space.sm),
      child: Text(
        'Baseado em ${parts.isEmpty ? 'seu guarda-roupa' : parts.join(', ')}; $by.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    );
  }
}
