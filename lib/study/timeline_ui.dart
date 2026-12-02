import 'package:flutter/material.dart';
import '../bible.dart';
import 'people.dart';
import 'people_ui.dart';
import 'timeline.dart';
import 'atlas.dart';
import 'atlas_ui.dart';

Future<StudyRequest?> showTimelineStudy(BuildContext context, Bible bible) =>
    Navigator.of(context).push<StudyRequest>(MaterialPageRoute(
      builder: (_) => TimelinePage(bible: bible),
    ));

class TimelinePage extends StatefulWidget {
  const TimelinePage({super.key, required this.bible});
  final Bible bible;
  @override
  State<TimelinePage> createState() => _TimelinePageState();
}

class _TimelinePageState extends State<TimelinePage> {
  final controller = TextEditingController();
  bool? newTestament;
  BibleEra? era;
  String query = '';

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final events = findTimelineEvents(query, era: era, newTestament: newTestament);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Cronologia bíblica')),
      body: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 4), child: TextField(
          key: const ValueKey('timeline-search'),
          controller: controller,
          onChanged: (value) => setState(() => query = value),
          decoration: InputDecoration(
            hintText: 'Acontecimento ou personagem', isDense: true,
            prefixIcon: const Icon(Icons.search),
            suffixIcon: query.isEmpty ? null : IconButton(tooltip: 'Limpar', icon: const Icon(Icons.close),
              onPressed: () { controller.clear(); setState(() => query = ''); }),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
          ),
        )),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Wrap(spacing: 6, children: [
          for (final scope in <bool?>[null, false, true]) ChoiceChip(
            label: Text(scope == null ? 'Todos' : scope ? 'Novo' : 'Antigo'),
            selected: newTestament == scope,
            onSelected: (_) => setState(() { newTestament = scope; era = null; }),
          ),
        ])),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: DropdownButton<BibleEra?>(
          isExpanded: true, value: era,
          items: [const DropdownMenuItem<BibleEra?>(value: null, child: Text('Todos os períodos')),
            for (final item in BibleEra.values)
              if (newTestament == null || item.newTestament == newTestament)
                DropdownMenuItem<BibleEra?>(value: item, child: Text(item.label))],
          onChanged: (value) => setState(() => era = value),
        )),
        Expanded(child: ListView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
          children: [
            Text('${events.length} ${events.length == 1 ? 'acontecimento' : 'acontecimentos'} • offline', style: theme.textTheme.labelMedium),
            const SizedBox(height: 4),
            Text('Sequência aproximada dos relatos bíblicos, sem atribuir datas históricas incertas.', style: theme.textTheme.bodySmall),
            if (events.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('Nenhum acontecimento encontrado.')),
            for (var i = 0; i < events.length; i++) ...[
              if (i == 0 || events[i - 1].era != events[i].era)
                Padding(padding: const EdgeInsets.only(top: 12, bottom: 4), child: Text(events[i].era.label, style: theme.textTheme.titleMedium)),
              _eventTile(context, events[i]),
            ],
          ],
        )),
      ]),
    );
  }

  Widget _eventTile(BuildContext context, TimelineEvent event) => IntrinsicHeight(child: Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(width: 24, child: Column(children: [
        Container(width: 2, height: 14, color: Theme.of(context).colorScheme.outlineVariant),
        Icon(Icons.circle, size: 10, color: Theme.of(context).colorScheme.primary),
        Expanded(child: Container(width: 2, color: Theme.of(context).colorScheme.outlineVariant)),
      ])),
      Expanded(child: Card(child: ListTile(
        key: ValueKey('timeline-${event.id}'), dense: true,
        title: Text(event.title), subtitle: Text(event.reference.label(widget.bible)),
        trailing: const Icon(Icons.chevron_right),
        onTap: () async {
          FocusScope.of(context).unfocus();
          final request = await Navigator.of(context).push<StudyRequest>(MaterialPageRoute(
            builder: (_) => TimelineEventPage(bible: widget.bible, event: event)));
          if (request != null && context.mounted) Navigator.of(context).pop(request);
        },
      ))),
    ],
  ));
}

class TimelineEventPage extends StatelessWidget {
  const TimelineEventPage({super.key, required this.bible, required this.event});
  final Bible bible;
  final TimelineEvent event;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final verse = event.reference.text(bible);
    final places = findAtlasPlaces('', eventId: event.id);
    return Scaffold(appBar: AppBar(title: const Text('Acontecimento bíblico')), body: ListView(
      padding: const EdgeInsets.all(12), children: [
        Text(event.era.label, style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
        Text(event.title, style: theme.textTheme.headlineSmall),
        const SizedBox(height: 8), Text(event.summary),
        const SizedBox(height: 12),
        Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(event.reference.label(bible), style: theme.textTheme.titleMedium),
            Text(bible.name, style: theme.textTheme.labelSmall),
            const SizedBox(height: 6), Text(verse?.text ?? 'Referência indisponível nesta tradução.'),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(key: const ValueKey('timeline-open-passage'),
              onPressed: verse == null ? null : () => Navigator.of(context).pop(StudyRequest.read(event.reference)),
              icon: const Icon(Icons.menu_book), label: const Text('Ler na Bíblia')),
          ],
        ))),
        if (event.people.isNotEmpty) ...[
          const SizedBox(height: 12), Text('Personagens relacionados', style: theme.textTheme.titleMedium),
          for (final id in event.people) ListTile(
            dense: true, leading: const Icon(Icons.person_outline), title: Text(biblicalPeople[id]!.name),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              final request = await showPeopleStudy(context, bible, person: biblicalPeople[id]!);
              if (request != null && context.mounted) Navigator.of(context).pop(request);
            },
          ),
        ],
        if (places.isNotEmpty) ...[
          const SizedBox(height: 12), Text('Locais relacionados', style: theme.textTheme.titleMedium),
          for (final place in places) atlasPlaceTile(context, bible, place),
        ],
        const SizedBox(height: 10), Text('Resumo de estudo • consulte o capítulo para o contexto completo.', style: theme.textTheme.bodySmall),
      ],
    ));
  }
}
