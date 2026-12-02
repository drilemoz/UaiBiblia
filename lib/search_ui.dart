import 'package:flutter/material.dart';
import 'bible.dart';
import 'study_library.dart';

const searchScopeLabels = <SearchScope, String>{
  SearchScope.all: 'Toda a Bíblia',
  SearchScope.old: 'Antigo Testamento',
  SearchScope.newTestament: 'Novo Testamento',
  SearchScope.book: 'Por livro',
};
const searchModeLabels = <SearchMode, String>{
  SearchMode.phrase: 'Frase exata',
  SearchMode.words: 'Todas as palavras',
  SearchMode.any: 'Qualquer palavra',
  SearchMode.prefix: 'Início das palavras',
};
const searchOrderLabels = <SearchOrder, String>{
  SearchOrder.canonical: 'Ordem bíblica',
  SearchOrder.relevance: 'Relevância',
};

class SearchOptions {
  const SearchOptions(this.scope, this.mode, this.order, this.book, this.translation);
  final SearchScope scope;
  final SearchMode mode;
  final SearchOrder order;
  final String book;
  final String? translation;
}

Future<SearchOptions?> showSearchFilters(BuildContext context, SearchOptions options,
    Map<String, Bible> bibles, String currentTranslation) async {
  var scope = options.scope;
  var mode = options.mode;
  var order = options.order;
  var book = options.book, translation = options.translation ?? '';
  return showModalBottomSheet<SearchOptions>(context: context, isScrollControlled: true,
    showDragHandle: true, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) {
      final data = bibles[translation] ?? bibles[currentTranslation]!;
      final validBook = data.books.any((b) => b.code == book) ? book : data.books.first.code;
      Widget field<T>(String label, T value, Map<T, String> values, ValueChanged<T?> onChanged) =>
        Padding(padding: const EdgeInsets.only(bottom: 6), child: InputDecorator(
          decoration: InputDecoration(labelText: label, isDense: true, border: const OutlineInputBorder()),
          child: DropdownButtonHideUnderline(child: DropdownButton<T>(isExpanded: true, isDense: true,
            value: value, items: [for (final entry in values.entries)
              DropdownMenuItem<T>(value: entry.key, child: Text(entry.value, overflow: TextOverflow.ellipsis))],
            onChanged: onChanged))));
      return SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Filtros da pesquisa', style: Theme.of(ctx).textTheme.titleLarge),
          const SizedBox(height: 12),
          field<String>('Tradução', translation, {'': 'Atual (${currentTranslation.toUpperCase()})',
            for (final entry in bibles.entries) entry.key: entry.value.name},
            (value) => refresh(() => translation = value ?? '')),
          field<SearchScope>('Pesquisar em', scope, searchScopeLabels,
            (value) { if (value != null) refresh(() => scope = value); }),
          if (scope == SearchScope.book) field<String>('Livro', validBook,
            {for (final item in data.books) item.code: item.name},
            (value) { if (value != null) refresh(() => book = value); }),
          field<SearchMode>('Correspondência', mode, searchModeLabels,
            (value) { if (value != null) refresh(() => mode = value); }),
          field<SearchOrder>('Ordenar por', order, searchOrderLabels,
            (value) { if (value != null) refresh(() => order = value); }),
          Text('Referências, como Jo 3:16, respeitam o filtro de livro ou testamento.',
            style: Theme.of(ctx).textTheme.bodySmall),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            TextButton(onPressed: () => refresh(() {
              scope = SearchScope.all; mode = SearchMode.words; order = SearchOrder.relevance; translation = '';
            }), child: const Text('Restaurar')),
            FilledButton(onPressed: () => Navigator.pop(ctx, SearchOptions(scope, mode, order,
              validBook, translation.isEmpty ? null : translation)), child: const Text('Aplicar')),
          ]),
        ])));
    }));
}

enum SearchAction { favorite, copy, share, explain }

class SearchResultTile extends StatelessWidget {
  const SearchResultTile({super.key, required this.entry, required this.query, required this.saved, required this.mode,
    required this.onOpen, required this.onAction});
  final StudyEntry entry;
  final String query;
  final bool saved;
  final SearchMode mode;
  final VoidCallback onOpen;
  final ValueChanged<SearchAction> onAction;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = entry.verse.text;
    final spans = <TextSpan>[];
    var offset = 0;
    for (final hit in searchHighlights(text, query,
        prefix: mode == SearchMode.prefix)) {
      if (hit.start > offset) spans.add(TextSpan(text: text.substring(offset, hit.start)));
      spans.add(TextSpan(text: text.substring(hit.start, hit.end), style: TextStyle(
        backgroundColor: scheme.tertiaryContainer, color: scheme.onTertiaryContainer,
        fontWeight: FontWeight.w600)));
      offset = hit.end;
    }
    if (offset < text.length) spans.add(TextSpan(text: text.substring(offset)));
    return ListTile(contentPadding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
      title: Row(children: [Expanded(child: Text(entry.label,
        style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600))),
        if (saved) Icon(Icons.bookmark, size: 16, color: scheme.primary)]),
      subtitle: Text.rich(TextSpan(children: spans), style: Theme.of(context).textTheme.bodyMedium),
      onTap: onOpen, trailing: PopupMenuButton<SearchAction>(tooltip: 'Ações do versículo',
        onSelected: onAction, itemBuilder: (_) => [
          PopupMenuItem(value: SearchAction.favorite, child: Text(saved ? 'Remover favorito' : 'Salvar versículo')),
          const PopupMenuItem(value: SearchAction.copy, child: Text('Copiar')),
          const PopupMenuItem(value: SearchAction.share, child: Text('Compartilhar')),
          const PopupMenuItem(value: SearchAction.explain, child: Text('Explicar com Gemini')),
        ]));
  }
}

class SearchStart extends StatelessWidget {
  const SearchStart({super.key, required this.recent, required this.onSearch, required this.onClear});
  final List<String> recent;
  final ValueChanged<String> onSearch;
  final VoidCallback onClear;
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    if (recent.isNotEmpty) ...[
      Row(children: [const Expanded(child: Text('Pesquisas recentes', style: TextStyle(fontWeight: FontWeight.w600))),
        TextButton(onPressed: onClear, child: const Text('Limpar'))]),
      for (final item in recent.take(5)) ListTile(dense: true, contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.history), title: Text(item, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: const Icon(Icons.north_west, size: 16), onTap: () => onSearch(item)),
      const Divider(),
    ],
    Text('Explore a Bíblia', style: Theme.of(context).textTheme.titleMedium),
    const SizedBox(height: 6),
    Wrap(spacing: 6, runSpacing: 4, children: [for (final term in ['Fé', 'Amor', 'Esperança', 'Perdão', 'Paz', 'Sabedoria'])
      ActionChip(label: Text(term), onPressed: () => onSearch(term))]),
    const SizedBox(height: 16),
    Text('Busque também por referência', style: Theme.of(context).textTheme.titleSmall),
    const SizedBox(height: 4),
    Wrap(spacing: 6, children: [for (final term in ['Jo 3:16', 'Sl 23', '1Co 13:4-7'])
      ActionChip(label: Text(term), onPressed: () => onSearch(term))]),
    const SizedBox(height: 8),
    Text('Pesquisa local nas traduções instaladas, sem internet. Os resultados são versículos, não respostas de IA.',
      style: Theme.of(context).textTheme.bodySmall),
  ]);
}
