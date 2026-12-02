import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../bible.dart';
import 'atlas.dart';
import 'atlas_land.dart';
import 'people.dart';
import 'people_ui.dart';
import 'timeline.dart';
import 'timeline_ui.dart';

Future<StudyRequest?> showAtlasStudy(BuildContext context, Bible bible, {String initialQuery = '', AtlasPlace? place}) =>
    Navigator.of(context).push<StudyRequest>(MaterialPageRoute(builder: (_) => place == null
      ? AtlasPage(bible: bible, initialQuery: initialQuery) : AtlasPlacePage(bible: bible, place: place)));

Future<void> _open(BuildContext context, Widget page) async {
  FocusScope.of(context).unfocus();
  final request = await Navigator.of(context).push<StudyRequest>(MaterialPageRoute(builder: (_) => page));
  if (request != null && context.mounted) Navigator.of(context).pop(request);
}

class AtlasPage extends StatelessWidget {
  const AtlasPage({super.key, required this.bible, this.initialQuery = ''});
  final Bible bible;
  final String initialQuery;
  @override
  Widget build(BuildContext context) => DefaultTabController(length: 3, child: Scaffold(
    appBar: AppBar(title: const Text('Atlas bíblico'), bottom: const TabBar(tabs: [
      Tab(text: 'Locais'), Tab(text: 'Mapa'), Tab(text: 'Viagens'),
    ])),
    body: TabBarView(children: [
      _PlaceList(bible: bible, initialQuery: initialQuery), _AtlasMap(bible: bible),
      ListView.builder(padding: const EdgeInsets.all(12), itemCount: atlasJourneys.length, itemBuilder: (context, i) {
        final journey = atlasJourneys[i];
        return Card(child: ListTile(dense: true, leading: const Icon(Icons.route), title: Text(journey.title),
          subtitle: Text('${journey.stops.length} etapas selecionadas'), trailing: const Icon(Icons.chevron_right),
          onTap: () => _open(context, _JourneyPage(bible: bible, journey: journey))));
      }),
    ]),
  ));
}

class _PlaceList extends StatefulWidget {
  const _PlaceList({required this.bible, required this.initialQuery});
  final Bible bible;
  final String initialQuery;
  @override
  State<_PlaceList> createState() => _PlaceListState();
}
class _PlaceListState extends State<_PlaceList> with AutomaticKeepAliveClientMixin {
  late final TextEditingController controller;
  late String query;
  AtlasKind? kind;
  @override
  bool get wantKeepAlive => true;
  @override
  void initState() { super.initState(); query = widget.initialQuery; controller = TextEditingController(text: query); }
  @override
  void dispose() { controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    super.build(context);
    final places = findAtlasPlaces(query, kind: kind).toList()..sort((a,b) => normalize(a.name).compareTo(normalize(b.name)));
    return ListView(padding: const EdgeInsets.all(12), keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, children: [
      TextField(key: const ValueKey('atlas-search'), controller: controller, onChanged: (value) => setState(() => query = value),
        decoration: InputDecoration(hintText: 'Local, região ou personagem', prefixIcon: const Icon(Icons.search), isDense: true,
          suffixIcon: query.isEmpty ? null : IconButton(tooltip: 'Limpar', icon: const Icon(Icons.close), onPressed: () { controller.clear(); setState(() => query = ''); }),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)))),
      DropdownButton<AtlasKind?>(isExpanded: true, value: kind,
        items: [const DropdownMenuItem<AtlasKind?>(value: null, child: Text('Todos os tipos')),
          for (final item in AtlasKind.values) DropdownMenuItem<AtlasKind?>(value: item, child: Text(item.label))],
        onChanged: (value) => setState(() => kind = value)),
      Text('${places.length} ${places.length == 1 ? 'local' : 'locais'} • offline', style: Theme.of(context).textTheme.labelMedium),
      if (places.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Nenhum local encontrado.')),
      for (final place in places) atlasPlaceTile(context, widget.bible, place),
    ]);
  }
}

Widget atlasPlaceTile(BuildContext context, Bible bible, AtlasPlace place) => ListTile(
  key: ValueKey('atlas-${place.id}'), dense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 4),
  leading: Icon(place.kind == AtlasKind.uncertain ? Icons.help_outline : place.kind == AtlasKind.water ? Icons.water : Icons.place_outlined),
  title: Text(place.name), subtitle: Text('${place.kind.label} • ${place.area}'), trailing: const Icon(Icons.chevron_right),
  onTap: () => _open(context, AtlasPlacePage(bible: bible, place: place)),
);

class AtlasPlacePage extends StatelessWidget {
  const AtlasPlacePage({super.key, required this.bible, required this.place});
  final Bible bible;
  final AtlasPlace place;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(appBar: AppBar(title: Text(place.name)), body: ListView(padding: const EdgeInsets.all(12), children: [
      Text('${place.kind.label} • ${place.area}', style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.primary)),
      Text(place.name, style: theme.textTheme.headlineSmall),
      if (place.aliases.isNotEmpty) Text('Outras grafias: ${place.aliases}', style: theme.textTheme.bodySmall),
      const SizedBox(height: 8), Text(place.summary),
      const SizedBox(height: 8), Text(place.point == null ? 'Sem marcador pontual no mapa esquemático.' : 'Posição aproximada no mapa, sem limites históricos.', style: theme.textTheme.bodySmall),
      const Divider(), Text('Referências bíblicas', style: theme.textTheme.titleMedium),
      for (final ref in place.references) ListTile(dense: true, leading: const Icon(Icons.menu_book_outlined),
        key: ValueKey('atlas-read-${ref.id}'), title: Text(ref.label(bible)), subtitle: Text(ref.text(bible)?.text ?? 'Passagem indisponível nesta tradução.', maxLines: 3, overflow: TextOverflow.ellipsis),
        trailing: const Icon(Icons.chevron_right), onTap: ref.locate(bible) == null ? null : () => Navigator.of(context).pop(StudyRequest.read(ref))),
      if (place.people.isNotEmpty) ...[
        const Divider(), Text('Personagens relacionados', style: theme.textTheme.titleMedium),
        for (final id in place.people) ListTile(dense: true, leading: const Icon(Icons.person_outline), title: Text(biblicalPeople[id]!.name), trailing: const Icon(Icons.chevron_right),
          onTap: () => _open(context, PersonPage(bible: bible, person: biblicalPeople[id]!))),
      ],
      if (place.events.isNotEmpty) ...[
        const Divider(), Text('Acontecimentos relacionados', style: theme.textTheme.titleMedium),
        for (final event in timelineEvents.where((e) => place.events.contains(e.id))) ListTile(dense: true, leading: const Icon(Icons.timeline), title: Text(event.title), trailing: const Icon(Icons.chevron_right),
          onTap: () => _open(context, TimelineEventPage(bible: bible, event: event))),
      ],
      const SizedBox(height: 8), Text('Catálogo parcial de estudo • consulte as passagens completas.', style: theme.textTheme.bodySmall),
    ]));
  }
}

class _JourneyPage extends StatelessWidget {
  const _JourneyPage({required this.bible, required this.journey});
  final Bible bible;
  final AtlasJourney journey;
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Viagem bíblica')), body: ListView(padding: const EdgeInsets.all(12), children: [
    Text(journey.title, style: Theme.of(context).textTheme.headlineSmall), const SizedBox(height: 6), Text(journey.summary),
    const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('Ordem de locais no relato • sem traçado, distância ou rota exata.')),
    for (var i = 0; i < journey.stops.length; i++) Card(child: ListTile(dense: true,
      leading: CircleAvatar(radius: 15, child: Text('${i+1}')), title: Text(atlasPlace(journey.stops[i].placeId).name),
      subtitle: Text(journey.stops[i].reference.label(bible)),
      onTap: () => _open(context, AtlasPlacePage(bible: bible, place: atlasPlace(journey.stops[i].placeId))),
      trailing: IconButton(tooltip: 'Ler passagem', icon: const Icon(Icons.menu_book_outlined),
        onPressed: journey.stops[i].reference.locate(bible) == null ? null : () => Navigator.of(context).pop(StudyRequest.read(journey.stops[i].reference))))),
  ]));
}

class _AtlasMap extends StatefulWidget {
  const _AtlasMap({required this.bible});
  final Bible bible;
  @override
  State<_AtlasMap> createState() => _AtlasMapState();
}
class _AtlasMapState extends State<_AtlasMap> {
  String? area;
  String? selected;
  final transform = TransformationController();
  @override
  void dispose() { transform.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final mapped = atlasPlaces.where((p) => p.point != null).toList();
    final areas = mapped.map((p) => p.area).toSet().toList()..sort();
    final places = mapped.where((p) => area == null || p.area == area).toList();
    final scheme = Theme.of(context).colorScheme;
    final minX = places.map((p) => p.point!.lon).reduce(math.min) - .5;
    final maxX = places.map((p) => p.point!.lon).reduce(math.max) + .5;
    final minY = places.map((p) => p.point!.lat).reduce(math.min) - .5;
    final maxY = places.map((p) => p.point!.lat).reduce(math.max) + .5;
    return ListView(padding: const EdgeInsets.all(12), children: [
      const Text('Mapa esquemático • posições aproximadas, sem fronteiras históricas. Use o filtro regional ou a lista para escolher locais próximos.'),
      DropdownButton<String?>(isExpanded: true, value: area, items: [const DropdownMenuItem<String?>(value: null, child: Text('Todas as regiões')),
        for (final item in areas) DropdownMenuItem<String?>(value: item, child: Text(item))],
        onChanged: (value) => setState(() { area = value; selected = null; transform.value = Matrix4.identity(); })),
      Row(children: [Expanded(child: Text('${places.length} marcadores • norte acima')), IconButton(tooltip: 'Restaurar mapa', icon: const Icon(Icons.fit_screen), onPressed: () => transform.value = Matrix4.identity())]),
      SizedBox(height: 300, child: LayoutBuilder(builder: (context, bounds) {
        final w = bounds.maxWidth, h = bounds.maxHeight;
        // Equal scale in longitude and latitude (schematic equirectangular).
        final scale = math.min(math.max(1.0,w-36)/(maxX-minX), math.max(1.0,h-36)/(maxY-minY));
        return ClipRect(child: InteractiveViewer(transformationController: transform, minScale: 1, maxScale: 8,
          child: Container(width: w, height: h, decoration: BoxDecoration(color: scheme.secondaryContainer, border: Border.all(color: scheme.outlineVariant)), child: Stack(children: [
            Positioned.fill(child: CustomPaint(painter: _MapPainter(scheme.surface, scheme.outlineVariant, (minX+maxX)/2, (minY+maxY)/2, scale))),
            for (final p in [...places.where((p) => p.id != selected), ...places.where((p) => p.id == selected)]) Positioned(
              left: w/2 + (p.point!.lon - (minX+maxX)/2)*scale - 14, top: h/2 - (p.point!.lat - (minY+maxY)/2)*scale - 14,
              child: Semantics(button: true, label: p.name, selected: selected == p.id, child: GestureDetector(
                onTap: () => setState(() => selected = p.id), child: Container(width: 28, height: 28, alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: selected == p.id ? scheme.primary : scheme.primaryContainer, border: Border.all(color: scheme.primary)),
                  child: Text('${places.indexOf(p)+1}', style: TextStyle(fontSize: 11, color: selected == p.id ? scheme.onPrimary : scheme.onPrimaryContainer)))))),
          ]))));
      })),
      if (selected != null) Card(child: atlasPlaceTile(context, widget.bible, atlasPlace(selected!))),
      const SizedBox(height: 6), Text('Locais numerados', style: Theme.of(context).textTheme.titleMedium),
      for (var i=0; i<places.length; i++) ListTile(dense: true, leading: Text('${i+1}'), title: Text(places[i].name), trailing: const Icon(Icons.chevron_right),
        selected: selected == places[i].id, onTap: () => _open(context, AtlasPlacePage(bible: widget.bible, place: places[i]))),
      const Text('Regiões extensas e identificações incertas ficam no catálogo de locais.'),
    ]);
  }
}
class _MapPainter extends CustomPainter {
  const _MapPainter(this.land, this.outline, this.centerLon, this.centerLat, this.scale);
  final Color land, outline;
  final double centerLon, centerLat, scale;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    Offset project(double lon, double lat) => Offset(size.width/2 + (lon-centerLon)*scale, size.height/2 - (lat-centerLat)*scale);
    final fill = Paint()..color = land;
    final stroke = Paint()..color = outline..style = PaintingStyle.stroke..strokeWidth = .7;
    for (final polygon in atlasLand) {
      final path = Path()..addPolygon(polygon.map((p) => project(p.$1,p.$2)).toList(), true);
      canvas.drawPath(path, fill);
      canvas.drawPath(path, stroke);
    }
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant _MapPainter oldDelegate) => oldDelegate.land != land || oldDelegate.outline != outline || oldDelegate.centerLon != centerLon || oldDelegate.centerLat != centerLat || oldDelegate.scale != scale;
}
