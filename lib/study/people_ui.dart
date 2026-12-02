import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../bible.dart';
import '../home_content.dart';
import 'people.dart';
import 'atlas.dart';
import 'atlas_ui.dart';

class StudyRequest {
  const StudyRequest.read(this.reference) : person = null;
  const StudyRequest.explain(this.person) : reference = null;
  final PassageRef? reference;
  final BiblicalPerson? person;
}

Future<StudyRequest?> showPeopleStudy(BuildContext context, Bible bible, {BiblicalPerson? person, String initialQuery = ''}) =>
    Navigator.of(context).push<StudyRequest>(MaterialPageRoute(builder: (_) => person == null
        ? PeoplePage(bible: bible, initialQuery: initialQuery) : PersonPage(bible: bible, person: person)));

// Propagate a reader/AI request through study routes; ordinary back stays local.
Future<void> _next(BuildContext context, Widget page) async {
  final request = await Navigator.of(context).push<StudyRequest>(MaterialPageRoute(builder: (_) => page));
  if (request != null && context.mounted) Navigator.of(context).pop(request);
}

class PeoplePage extends StatefulWidget {
  const PeoplePage({super.key, required this.bible, this.initialQuery = ''});
  final String initialQuery;
  final Bible bible;
  @override
  State<PeoplePage> createState() => _PeoplePageState();
}
class _PeoplePageState extends State<PeoplePage> {
  late String query;
  bool all = false;
  late final TextEditingController controller;
  @override
  void initState() { super.initState(); query = widget.initialQuery; controller = TextEditingController(text: query); }
  @override
  void dispose() { controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final searching = query.trim().isNotEmpty;
    final people = searching ? findPeople(query) : (biblicalPeople.values.toList()
      ..sort((a,b) => normalize(a.name).compareTo(normalize(b.name))));
    return Scaffold(appBar: AppBar(title: const Text('Personagens bíblicos')),
      body: SafeArea(child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 6), child: TextField(
          controller: controller, onChanged: (value) => setState(() => query = value),
          decoration: InputDecoration(hintText: 'Nome ou outro nome', prefixIcon: const Icon(Icons.search),
            isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
            suffixIcon: searching ? IconButton(tooltip: 'Limpar', onPressed: () { controller.clear(); setState(() => query = ''); }, icon: const Icon(Icons.close)) : null))),
        if (!searching) Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: SegmentedButton<bool>(
          segments: [const ButtonSegment(value: false, label: Text('Genealogias'), icon: Icon(Icons.account_tree_outlined)),
            ButtonSegment(value: true, label: Text('Todos (${biblicalPeople.length})'), icon: const Icon(Icons.people_outline))],
          selected: {all}, onSelectionChanged: (value) => setState(() => all = value.first))),
        Expanded(child: searching || all ? (people.isEmpty ? const Center(child: Text('Nenhum personagem no catálogo.')) : ListView.builder(
          padding: const EdgeInsets.all(8), keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          itemCount: people.length, itemBuilder: (ctx,i) => _personTile(ctx, widget.bible, people[i]))) : ListView(
          padding: const EdgeInsets.all(12), children: [
            Text('Catálogo inicial offline • famílias selecionadas', style: Theme.of(context).textTheme.bodySmall),
            for (final group in familyGroups) Card(child: ListTile(dense: true, leading: const Icon(Icons.account_tree_outlined),
              title: Text(group.title), subtitle: Text(group.description), trailing: const Icon(Icons.chevron_right),
              onTap: () => _next(context, FamilyGroupPage(bible: widget.bible, group: group)))),
            const SizedBox(height: 8), Text('Genealogias de Jesus', style: Theme.of(context).textTheme.titleMedium),
            for (final matthew in [true,false]) Card(child: ListTile(leading: const Icon(Icons.menu_book_outlined),
              title: Text(matthew ? 'Segundo Mateus' : 'Segundo Lucas'), subtitle: Text(matthew ? 'Mateus 1:1–17' : 'Lucas 3:23–38'),
              trailing: const Icon(Icons.chevron_right), onTap: () => _next(context, LineagePage(bible: widget.bible, matthew: matthew)))),
            const Padding(padding: EdgeInsets.all(6), child: Text('As relações são parciais e acompanhadas de referências. Ausência no catálogo não significa ausência na Bíblia.')),
          ])),
      ])));
  }
}

Widget _personTile(BuildContext context, Bible bible, BiblicalPerson person) => ListTile(
  key: ValueKey('person-result-${person.id}'),
  dense: true, leading: const Icon(Icons.person_outline), title: Text(person.name),
  subtitle: Text(person.description, maxLines: 2, overflow: TextOverflow.ellipsis),
  trailing: const Icon(Icons.chevron_right), onTap: () => _next(context, PersonPage(bible: bible, person: person)));

class FamilyGroupPage extends StatelessWidget {
  const FamilyGroupPage({super.key, required this.bible, required this.group});
  final Bible bible;
  final FamilyGroup group;
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text(group.title)), body: ListView(
    padding: const EdgeInsets.all(12), children: [Text(group.description), const SizedBox(height: 6),
      Text('${group.members.length} personagens • toque para explorar a família de cada um', style: Theme.of(context).textTheme.bodySmall),
      for (final id in group.members) _personTile(context, bible, biblicalPeople[id]!),
    ]));
}

class LineagePage extends StatelessWidget {
  const LineagePage({super.key, required this.bible, required this.matthew});
  final Bible bible;
  final bool matthew;
  @override
  Widget build(BuildContext context) {
    final code = matthew ? 'MAT' : 'LUK';
    final chapter = matthew ? 1 : 3;
    final start = matthew ? 1 : 23, end = matthew ? 17 : 38;
    final book = bible.books.where((b) => b.code == code).firstOrNull;
    final selectedChapter = book == null ? null : book.chapters.where((c) => c.number == chapter).firstOrNull;
    final verses = selectedChapter?.verses ?? const <Verse>[];
    final selected = verses.where((v) {
      final n = int.tryParse(v.number.split(RegExp(r'[-–]')).first);
      return n != null && n >= start && n <= end;
    }).toList();
    return Scaffold(appBar: AppBar(title: Text(matthew ? 'Genealogia em Mateus' : 'Genealogia em Lucas')),
      body: ListView(padding: const EdgeInsets.all(12), children: [
        Text(matthew ? 'De Abraão a Jesus • Mateus 1:1–17' : 'De Jesus até Adão • Lucas 3:23–38', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8), const Text('Relato apresentado separadamente, sem harmonizar as diferenças nem presumir que cada vínculo seja biológico.'),
        const SizedBox(height: 6), Text(bible.name, style: Theme.of(context).textTheme.labelMedium),
        if (selected.isEmpty) const Text('Passagem não disponível nesta tradução.'),
        for (final v in selected) ListTile(contentPadding: EdgeInsets.zero, leading: Text(v.number), title: Text(v.text),
          trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.of(context).pop(StudyRequest.read(PassageRef(code,chapter,v.number)))),
      ]));
  }
}

class PersonPage extends StatelessWidget {
  const PersonPage({super.key, required this.bible, required this.person});
  final Bible bible;
  final BiblicalPerson person;
  @override
  Widget build(BuildContext context) {
    final places = findAtlasPlaces('', personId: person.id);
    final links = linksFor(person.id);
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(appBar: AppBar(title: Text(person.name)), body: ListView(padding: const EdgeInsets.all(12), children: [
      Card(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Icon(Icons.person_outline, color: scheme.primary, size: 32), const SizedBox(width: 8), Expanded(child: Text(person.name, style: Theme.of(context).textTheme.headlineSmall))]),
        if (person.aliases.isNotEmpty) Text('Outros nomes / grafias: ${person.aliases}', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 6), Text(person.description),
        _reference(context, person.reference),
      ]))),
      const SizedBox(height: 6),
      FilledButton.tonalIcon(onPressed: () => _next(context, FamilyTreePage(bible: bible, person: person)), icon: const Icon(Icons.account_tree_outlined), label: const Text('Abrir árvore genealógica')),
      OutlinedButton.icon(onPressed: () => Navigator.of(context).pop(StudyRequest.explain(person)), icon: const Icon(Icons.auto_awesome), label: const Text('Explicar passagem com Gemini')),
      const SizedBox(height: 8), Text('Relações registradas', style: Theme.of(context).textTheme.titleMedium),
      if (links.isEmpty) const Text('Nenhum parentesco registrado nesta edição.'),
      for (final link in links) Card(child: ListTile(dense: true, title: Text(biblicalPeople[otherPerson(link,person.id)]!.name),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(kinshipLabel(link,person.id)), _reference(context,link.reference)]),
        trailing: const Icon(Icons.chevron_right), onTap: () => _next(context, PersonPage(bible: bible, person: biblicalPeople[otherPerson(link,person.id)]!)))),
      if (person.id == 'jesus') ...[
        const SizedBox(height: 8), Text('Relatos genealógicos', style: Theme.of(context).textTheme.titleMedium),
        for (final matthew in [true,false]) ListTile(leading: const Icon(Icons.menu_book_outlined), title: Text(matthew ? 'Mateus 1:1–17' : 'Lucas 3:23–38'),
          onTap: () => _next(context, LineagePage(bible: bible, matthew: matthew))),
      ],
      if (places.isNotEmpty) ...[
        const SizedBox(height: 8), Text('Locais relacionados', style: Theme.of(context).textTheme.titleMedium),
        for (final place in places) atlasPlaceTile(context, bible, place),
      ],
      const SizedBox(height: 8), Text('Catálogo parcial • consulte as passagens para o contexto completo.', style: Theme.of(context).textTheme.bodySmall),
    ]));
  }
  Widget _reference(BuildContext context, PassageRef ref) => TextButton.icon(
    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4), tapTargetSize: MaterialTapTargetSize.shrinkWrap, alignment: Alignment.centerLeft),
    onPressed: ref.locate(bible) == null ? null : () => Navigator.of(context).pop(StudyRequest.read(ref)),
    icon: const Icon(Icons.menu_book_outlined, size: 15), label: Text(ref.label(bible)));
}

class FamilyTreePage extends StatefulWidget {
  const FamilyTreePage({super.key, required this.bible, required this.person});
  final Bible bible;
  final BiblicalPerson person;
  @override
  State<FamilyTreePage> createState() => _FamilyTreePageState();
}
class _FamilyTreePageState extends State<FamilyTreePage> {
  final transform = TransformationController();
  Size? viewport;
  Size? canvas;
  @override
  void dispose() { transform.dispose(); super.dispose(); }
  void fit() {
    final v = viewport, c = canvas;
    if (v == null || c == null || v.isEmpty) return;
    final scale = math.min(1.0, math.min(v.width/c.width, v.height/c.height)).clamp(.15, 1.0).toDouble();
    transform.value = Matrix4.diagonal3Values(scale,scale,1)..setTranslationRaw((v.width-c.width*scale)/2,(v.height-c.height*scale)/2,0);
  }
  @override
  Widget build(BuildContext context) {
    final id = widget.person.id;
    final direct = linksFor(id).where((l) => l.kind == Kinship.parent || l.kind == Kinship.familyFather).toList();
    final parents = direct.where((l) => l.to == id).map((l) => l.from).toSet().toList();
    final children = direct.where((l) => l.from == id).map((l) => l.to).toSet().toList();
    final coParentLinks = familyLinks.where((l) =>
      (l.kind == Kinship.parent || l.kind == Kinship.familyFather) && children.contains(l.to) &&
      l.from != id && !parents.contains(l.from) && !children.contains(l.from)).toList();
    final coParents = coParentLinks.map((l) => l.from).toSet().toList();
    final links = [...direct, ...coParentLinks];
    final rows = [parents, [id, ...coParents], children];
    final width = math.max(300.0, rows.map((r) => r.length).reduce((a,b) => math.max(a,b))*132.0+24);
    const height = 340.0;
    final positions = <String,Rect>{};
    for (var r=0;r<rows.length;r++) {
      final members = rows[r];
      for (var i=0;i<members.length;i++) {
        positions[members[i]] = Rect.fromLTWH((width-members.length*132)/2+i*132+6, 22+r*112,120,64);
      }
    }
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(appBar: AppBar(title: Text('Família de ${widget.person.name}'), actions: [IconButton(tooltip: 'Centralizar árvore', onPressed: fit, icon: const Icon(Icons.fit_screen))]),
      body: SafeArea(child: Column(children: [
        const Padding(padding: EdgeInsets.fromLTRB(12, 2, 12, 4), child: Text('Pais acima, filhos abaixo e outros pais dos filhos na linha central. Arraste, amplie ou toque em um nome.')),
        Expanded(child: LayoutBuilder(builder: (context, constraints) {
          final size = Size(constraints.maxWidth,constraints.maxHeight);
          if (viewport != size) {
            viewport = size; canvas = Size(width,height);
            WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) fit(); });
          }
          return ClipRect(child: InteractiveViewer(transformationController: transform, constrained: false,
            minScale: .15, maxScale: 3, boundaryMargin: const EdgeInsets.all(500),
            child: SizedBox(width: width, height: height, child: Stack(children: [
              Positioned.fill(child: CustomPaint(painter: _FamilyLines(positions, links, scheme.outline))),
              for (final entry in positions.entries) Positioned.fromRect(rect: entry.value, child: Material(
                color: entry.key == id ? scheme.primaryContainer : scheme.surfaceContainerHighest,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: entry.key == id ? scheme.primary : scheme.outlineVariant)),
                clipBehavior: Clip.antiAlias, child: InkWell(onTap: entry.key == id ? null : () => _next(context, PersonPage(bible: widget.bible, person: biblicalPeople[entry.key]!)),
                  child: Center(child: Padding(padding: const EdgeInsets.all(5), child: Text(biblicalPeople[entry.key]!.name, textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: TextStyle(color: entry.key == id ? scheme.onPrimaryContainer : scheme.onSurface))))))),
            ]))));
        })),
        Padding(padding: const EdgeInsets.all(8), child: Text(links.isEmpty ? 'Não há pais ou filhos registrados nesta edição.' : 'Linha contínua: vínculo parental registrado. Tracejada: paternidade familiar, não biológica.', style: Theme.of(context).textTheme.bodySmall)),
      ])));
  }
}
class _FamilyLines extends CustomPainter {
  const _FamilyLines(this.positions,this.links,this.color);
  final Map<String,Rect> positions;
  final List<FamilyLink> links;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color=color..strokeWidth=1.5..style=PaintingStyle.stroke;
    final sources = links.map((link) => link.from).toSet().toList();
    for (final link in links) {
      final from=positions[link.from], to=positions[link.to];
      if (from == null || to == null) continue;
      final a=from.bottomCenter, b=to.topCenter;
      final mid=a.dy+(b.dy-a.dy)*(sources.indexOf(link.from)+1)/(sources.length+1);
      final path=Path()..moveTo(a.dx,a.dy)..lineTo(a.dx,mid)..lineTo(b.dx,mid)..lineTo(b.dx,b.dy);
      if (link.kind == Kinship.familyFather) {
        for (final metric in path.computeMetrics()) {
          for (double at=0;at<metric.length;at+=9) { canvas.drawPath(metric.extractPath(at,math.min(at+5,metric.length)),paint); }
        }
      } else { canvas.drawPath(path,paint); }
    }
  }
  @override
  bool shouldRepaint(covariant _FamilyLines oldDelegate) => true;
}
