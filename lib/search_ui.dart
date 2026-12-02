import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

/// The whole suggestion area belongs to the text field's tap region, so
/// selecting or deleting history does not dismiss the keyboard accidentally.
class SearchInputPanel extends StatelessWidget {
  const SearchInputPanel({super.key, required this.controller, required this.focus,
    required this.recent, required this.suggestions, required this.onChanged,
    required this.onSearch, required this.onClearQuery, required this.onRemove,
    required this.onClearHistory, required this.panelHeight});
  final TextEditingController controller;
  final FocusNode focus;
  final List<String> recent, suggestions;
  final ValueChanged<String> onChanged, onSearch, onRemove;
  final VoidCallback onClearQuery, onClearHistory;
  final double panelHeight;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final typed = searchNormalize(controller.text);
    final history = recent.where((item) => typed.isEmpty || searchNormalize(item).contains(typed)).take(12).toList();
    final completions = suggestions.where((item) => searchNormalize(item) != typed &&
      !history.any((h) => searchNormalize(h) == searchNormalize(item))).take(5).toList();
    final expanded = focus.hasFocus && panelHeight >= 48 && (history.isNotEmpty || completions.isNotEmpty);
    return TextFieldTapRegion(child: Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: focus.hasFocus ? scheme.primary : scheme.outlineVariant)),
      clipBehavior: Clip.antiAlias,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: controller, focusNode: focus, onChanged: onChanged,
          onSubmitted: onSearch, textInputAction: TextInputAction.search,
          onTapOutside: (_) => focus.unfocus(),
          inputFormatters: [LengthLimitingTextInputFormatter(160)],
          decoration: InputDecoration(isDense: true, border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(vertical: 13),
            prefixIcon: const Icon(Icons.search), hintText: 'Palavra, frase ou referência',
            suffixIcon: controller.text.isNotEmpty
              ? IconButton(tooltip: 'Limpar busca', onPressed: onClearQuery, icon: const Icon(Icons.clear))
              : focus.hasFocus ? IconButton(tooltip: 'Fechar sugestões', onPressed: focus.unfocus,
                  icon: const Icon(Icons.keyboard_hide_outlined)) : null)),
        if (expanded) ...[
          const Divider(height: 1, indent: 10, endIndent: 10),
          ConstrainedBox(constraints: BoxConstraints(maxHeight: panelHeight), child: ListView(
            primary: false, shrinkWrap: true, padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            children: [
              if (history.isNotEmpty) ...[
                Row(children: [const SizedBox(width: 8), Expanded(child: Text('Pesquisas recentes',
                  style: Theme.of(context).textTheme.labelMedium)),
                  TextButton(onPressed: onClearHistory, child: const Text('Limpar'))]),
                for (final item in history) ListTile(dense: true, visualDensity: VisualDensity.compact,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  leading: const Icon(Icons.history, size: 20), title: Text(item, maxLines: 1, overflow: TextOverflow.ellipsis),
                  onTap: () => onSearch(item), trailing: IconButton(tooltip: 'Excluir pesquisa: $item',
                    onPressed: () => onRemove(item), icon: const Icon(Icons.close, size: 18))),
              ],
              if (completions.isNotEmpty) ...[
                Padding(padding: const EdgeInsets.fromLTRB(8, 6, 8, 2), child: Text('Sugestões',
                  style: Theme.of(context).textTheme.labelMedium)),
                for (final item in completions) ListTile(dense: true, visualDensity: VisualDensity.compact,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  leading: const Icon(Icons.search, size: 18), title: Text(item, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: const Icon(Icons.north_west, size: 16), onTap: () => onSearch(item)),
              ],
            ],
          )),
        ],
      ]),
    ));
  }
}

const searchTopics = <String, IconData>{
  'Fé': Icons.menu_book_outlined, 'Amor': Icons.favorite_border,
  'Esperança': Icons.wb_twilight, 'Perdão': Icons.volunteer_activism_outlined,
  'Paz': Icons.spa_outlined, 'Sabedoria': Icons.lightbulb_outline,
  'Coragem': Icons.shield_outlined, 'Gratidão': Icons.emoji_emotions_outlined,
  'Oração': Icons.front_hand_outlined, 'Justiça': Icons.balance,
  'Misericórdia': Icons.favorite_border, 'Alegria': Icons.sentiment_satisfied_alt,
  'Paciência': Icons.hourglass_bottom, 'Confiança': Icons.handshake_outlined,
  'Salvação': Icons.wb_sunny_outlined, 'Humildade': Icons.person_outline,
  'Verdade': Icons.check_circle_outline, 'Família': Icons.people_outline,
};

class SearchStart extends StatelessWidget {
  const SearchStart({super.key, required this.onSearch});
  final ValueChanged<String> onSearch;

  Future<void> _catalog(BuildContext context) async {
    final term = await showModalBottomSheet<String>(context: context, showDragHandle: true,
      isScrollControlled: true, builder: (ctx) => SafeArea(child: FractionallySizedBox(heightFactor: .72,
        child: Column(children: [
          Text('Assuntos bíblicos', style: Theme.of(ctx).textTheme.titleLarge),
          const Padding(padding: EdgeInsets.all(8), child: Text('Escolha uma palavra para pesquisar na tradução instalada.')),
          Expanded(child: ListView(children: [for (final entry in searchTopics.entries)
            ListTile(leading: Icon(entry.value), title: Text(entry.key), trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(ctx, entry.key))])),
        ]))));
    if (term != null && context.mounted) onSearch(term);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), scheme = theme.colorScheme;
    return ListView(padding: const EdgeInsets.fromLTRB(12, 4, 12, 12), children: [
      Row(children: [Expanded(child: Text('Explore por assunto', style: theme.textTheme.titleMedium)),
        TextButton(onPressed: () => _catalog(context), child: const Text('Ver todos'))]),
      LayoutBuilder(builder: (ctx, constraints) {
        final columns = constraints.maxWidth < 270 || MediaQuery.textScalerOf(ctx).scale(12) > 17 ? 2 : 3;
        final items = searchTopics.entries.take(6).toList();
        return Column(children: [
          for (var start = 0; start < items.length; start += columns) ...[
            if (start > 0) const SizedBox(height: 8),
            Row(children: [for (var i = start; i < start + columns; i++) ...[
              if (i > start) const SizedBox(width: 8),
              Expanded(child: Material(color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(14), child: InkWell(borderRadius: BorderRadius.circular(14),
                  onTap: () => onSearch(items[i].key), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
                    child: Column(children: [Icon(items[i].value, color: scheme.primary, size: 24),
                      const SizedBox(height: 5), Text(items[i].key, textAlign: TextAlign.center,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.labelMedium)]))))),
            ]]),
          ],
        ]);
      }),
      const SizedBox(height: 16),
      Text('Referências bíblicas', style: theme.textTheme.titleSmall),
      const SizedBox(height: 6),
      Row(children: [for (final term in ['Jo 3:16', 'Sl 23', '1Co 13:4-7'])
        Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 2), child: OutlinedButton(
          style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
          onPressed: () => onSearch(term), child: Text(term, textAlign: TextAlign.center))))]),
      const SizedBox(height: 12),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.wifi_off, size: 15, color: scheme.onSurfaceVariant),
        const SizedBox(width: 5), Text('Pesquisa offline', style: theme.textTheme.bodySmall)]),
    ]);
  }
}
