import '../bible.dart';
import '../home_content.dart';
import 'people.dart';
import 'timeline.dart';

enum AtlasKind {
  city('Cidade'), region('Região'), water('Rio ou lago'), uncertain('Identificação incerta');
  const AtlasKind(this.label);
  final String label;
}

class AtlasPlace {
  const AtlasPlace(this.id, this.name, this.kind, this.area, this.summary, this.references,
      {this.aliases = '', this.people = const [], this.events = const [], this.point});
  final String id, name, area, summary, aliases;
  final AtlasKind kind;
  final List<PassageRef> references;
  final List<String> people, events;
  // Coarse schematic longitude / latitude, not survey coordinates.
  final ({double lon, double lat})? point;
}

const atlasPlaces = <AtlasPlace>[
  AtlasPlace('ur', 'Ur dos caldeus', AtlasKind.city, 'Mesopotâmia', 'Ponto de partida da família de Terá no relato de Gênesis. A identificação tradicional com Ur no sul da Mesopotâmia é aproximada.', [PassageRef('GEN',11,'31')], aliases: 'Ur', people: ['abraao','sara'], point: (lon:46.1,lat:31.0)),
  AtlasPlace('hara', 'Harã', AtlasKind.city, 'Mesopotâmia', 'A família de Abrão se estabelece em Harã antes de seguir para Canaã.', [PassageRef('GEN',11,'31'),PassageRef('GEN',12,'4')], aliases: 'Haran', people: ['abraao','sara','lo'], events: ['call-abraham'], point: (lon:39.0,lat:36.9)),
  AtlasPlace('canaa', 'Canaã', AtlasKind.region, 'Levante', 'Terra para a qual Abrão parte e onde se desenvolvem muitos relatos dos patriarcas.', [PassageRef('GEN',12,'5'),PassageRef('JOS',3,'17')], people: ['abraao','sara','lo'], events: ['call-abraham','jordan']),
  AtlasPlace('siquem', 'Siquém', AtlasKind.city, 'Levante', 'Abrão passa por Siquém; o local também aparece na história de Jacó.', [PassageRef('GEN',12,'6'),PassageRef('GEN',33,'18')], aliases: 'Shechem', people: ['abraao','jaco'], point: (lon:35.3,lat:32.2)),
  AtlasPlace('betel', 'Betel', AtlasKind.city, 'Levante', 'Local associado ao altar de Abrão e ao sonho de Jacó.', [PassageRef('GEN',12,'8'),PassageRef('GEN',28,'19')], aliases: 'Bethel', people: ['abraao','jaco'], point: (lon:35.2,lat:31.9)),
  AtlasPlace('hebron', 'Hebrom', AtlasKind.city, 'Levante', 'Abrão habita junto aos carvalhos de Manre; Davi reina em Hebrom antes de Jerusalém.', [PassageRef('GEN',13,'18'),PassageRef('2SA',5,'3')], aliases: 'Hebron, Manre, Mamre', people: ['abraao','sara','davi'], events: ['david'], point: (lon:35.1,lat:31.5)),
  AtlasPlace('berseba', 'Berseba', AtlasKind.city, 'Levante', 'Lugar ligado aos relatos de Abraão, Isaque e Jacó.', [PassageRef('GEN',21,'31'),PassageRef('GEN',26,'23'),PassageRef('GEN',46,'1')], aliases: 'Berseba, Beersheba', people: ['abraao','isaque','jaco'], point: (lon:34.8,lat:31.2)),
  AtlasPlace('egito', 'Egito', AtlasKind.region, 'Vale do Nilo', 'José é levado ao Egito; ali se passam relatos da família de Jacó e da saída liderada por Moisés.', [PassageRef('GEN',37,'28'),PassageRef('GEN',46,'6'),PassageRef('EXO',12,'31')], people: ['jose','jaco','moises','arao'], events: ['joseph','egypt','passover']),
  AtlasPlace('sinai', 'Monte Sinai', AtlasKind.uncertain, 'Deserto', 'Local da aliança e dos mandamentos no relato do Êxodo. A localização exata é debatida; não recebe marcador.', [PassageRef('EXO',19,'2'),PassageRef('EXO',20,'1')], aliases: 'Horebe', people: ['moises'], events: ['sinai']),
  AtlasPlace('mar', 'Mar da travessia', AtlasKind.uncertain, 'Êxodo', 'O relato descreve a travessia do mar. A identificação e o ponto exato da passagem são debatidos.', [PassageRef('EXO',14,'22')], aliases: 'Mar Vermelho, mar de Juncos', people: ['moises'], events: ['sea']),
  AtlasPlace('jordao', 'Rio Jordão', AtlasKind.water, 'Levante', 'Rio associado à entrada em Canaã e ao batismo de Jesus. O marcador indica apenas a região do rio, não o ponto de travessia ou batismo.', [PassageRef('JOS',3,'17'),PassageRef('MAT',3,'13')], people: ['jesus','joao_batista'], events: ['jordan','baptism'], point: (lon:35.6,lat:32.0)),
  AtlasPlace('jerico', 'Jericó', AtlasKind.city, 'Levante', 'Cidade destacada no livro de Josué e em relatos do ministério de Jesus.', [PassageRef('JOS',6,'1'),PassageRef('LUK',19,'1')], people: ['jesus'], point: (lon:35.5,lat:31.9)),
  AtlasPlace('moabe', 'Moabe', AtlasKind.region, 'Levante', 'Região de origem de Rute, que segue Noemi até Belém.', [PassageRef('RUT',1,'4'),PassageRef('RUT',1,'22')], people: ['rute']),
  AtlasPlace('belem', 'Belém', AtlasKind.city, 'Levante', 'Cidade ligada a Rute, à família de Davi e ao nascimento de Jesus nos evangelhos.', [PassageRef('RUT',1,'22'),PassageRef('1SA',16,'1'),PassageRef('LUK',2,'7')], aliases: 'Belém de Judá, Bethlehem', people: ['rute','boaz','jesse','davi','jesus','maria','jose_maria'], events: ['ruth','birth'], point: (lon:35.2,lat:31.7)),
  AtlasPlace('jerusalem', 'Jerusalém', AtlasKind.city, 'Levante', 'Centro da monarquia de Davi, do templo e de diversos relatos da vida de Jesus e da igreja primitiva.', [PassageRef('2SA',5,'7'),PassageRef('1KI',6,'1'),PassageRef('ACT',15,'6')], aliases: 'Sião, cidade de Davi', people: ['davi','salomao','jesus'], events: ['temple','jerusalem','return','wall','supper','cross','resurrection','pentecost','council'], point: (lon:35.2,lat:31.8)),
  AtlasPlace('samaria', 'Samaria (cidade)', AtlasKind.city, 'Levante', 'Capital do reino do norte, tomada pelos assírios segundo o relato de Reis.', [PassageRef('1KI',16,'24'),PassageRef('2KI',17,'6')], aliases: 'Sebaste', events: ['samaria'], point: (lon:35.2,lat:32.3)),
  AtlasPlace('babilonia', 'Babilônia', AtlasKind.city, 'Mesopotâmia', 'Cidade ligada ao exílio babilônico de Judá.', [PassageRef('2KI',25,'11'),PassageRef('EZR',1,'11')], aliases: 'Babel, Babylon', events: ['jerusalem','return'], point: (lon:44.4,lat:32.5)),
  AtlasPlace('galileia', 'Galileia', AtlasKind.region, 'Levante', 'Região em que os evangelhos situam parte importante do ministério de Jesus.', [PassageRef('MAT',4,'12'),PassageRef('MAT',4,'23')], people: ['jesus'], events: ['ministry']),
  AtlasPlace('nazare', 'Nazaré', AtlasKind.city, 'Levante', 'Cidade onde Jesus cresce e onde Lucas situa a anunciação a Maria.', [PassageRef('LUK',1,'26'),PassageRef('LUK',2,'39')], people: ['jesus','maria','jose_maria'], point: (lon:35.3,lat:32.7)),
  AtlasPlace('cafarnaum', 'Cafarnaum', AtlasKind.city, 'Levante', 'Cidade junto ao lago da Galileia, associada à atividade pública de Jesus.', [PassageRef('MAT',4,'13'),PassageRef('MRK',1,'21')], aliases: 'Capernaum', people: ['jesus'], events: ['ministry'], point: (lon:35.6,lat:32.9)),
  AtlasPlace('galileia-lago', 'Mar da Galileia', AtlasKind.water, 'Levante', 'Lago associado ao chamado dos pescadores e a outros relatos do ministério de Jesus.', [PassageRef('MAT',4,'18'),PassageRef('MRK',4,'39')], aliases: 'Genesaré, Tiberíades', people: ['jesus'], point: (lon:35.6,lat:32.8)),
  AtlasPlace('cana', 'Caná', AtlasKind.uncertain, 'Levante', 'João situa em Caná o relato das bodas. A identificação exata da antiga localidade é discutida.', [PassageRef('JHN',2,'1')], people: ['jesus','maria']),
  AtlasPlace('damasco', 'Damasco', AtlasKind.city, 'Levante', 'Cidade para a qual Saulo viajava quando ocorreu a conversão narrada em Atos.', [PassageRef('ACT',9,'3'),PassageRef('ACT',9,'10')], events: ['paul'], point: (lon:36.3,lat:33.5)),
  AtlasPlace('antioquia', 'Antioquia da Síria', AtlasKind.city, 'Levante', 'A comunidade de Antioquia envia Barnabé e Saulo para a missão.', [PassageRef('ACT',11,'26'),PassageRef('ACT',13,'2')], events: ['missions'], point: (lon:36.2,lat:36.2)),
  AtlasPlace('seleucia', 'Selêucia', AtlasKind.city, 'Levante', 'Porto de partida de Barnabé e Saulo para Chipre.', [PassageRef('ACT',13,'4')], point: (lon:36.0,lat:36.1)),
  AtlasPlace('chipre', 'Chipre', AtlasKind.region, 'Mediterrâneo', 'Ilha visitada por Barnabé e Saulo na primeira viagem missionária.', [PassageRef('ACT',13,'4')]),
  AtlasPlace('salamina', 'Salamina de Chipre', AtlasKind.city, 'Mediterrâneo', 'Primeira cidade da ilha mencionada na missão de Atos 13.', [PassageRef('ACT',13,'5')], point: (lon:33.9,lat:35.2)),
  AtlasPlace('pafos', 'Pafos', AtlasKind.city, 'Mediterrâneo', 'Cidade de Chipre onde Atos relata o encontro com o procônsul Sérgio Paulo.', [PassageRef('ACT',13,'6')], aliases: 'Paphos', point: (lon:32.4,lat:34.8)),
  AtlasPlace('perge', 'Perge', AtlasKind.city, 'Ásia Menor', 'Cidade da Panfília visitada durante a missão de Paulo e Barnabé.', [PassageRef('ACT',13,'13')], point: (lon:30.9,lat:37.0)),
  AtlasPlace('efeso', 'Éfeso', AtlasKind.city, 'Ásia Menor', 'Cidade onde Paulo ensina segundo Atos.', [PassageRef('ACT',19,'1')], point: (lon:27.3,lat:37.9)),
  AtlasPlace('atenas', 'Atenas', AtlasKind.city, 'Grécia', 'Cidade onde Atos narra o discurso de Paulo no Areópago.', [PassageRef('ACT',17,'22')], point: (lon:23.7,lat:38.0)),
  AtlasPlace('corinto', 'Corinto', AtlasKind.city, 'Grécia', 'Cidade onde Paulo permanece e ensina, conforme Atos.', [PassageRef('ACT',18,'1')], point: (lon:22.9,lat:37.9)),
  AtlasPlace('roma', 'Roma', AtlasKind.city, 'Itália', 'Destino de Paulo no final do livro de Atos.', [PassageRef('ACT',28,'16')], events: ['rome'], point: (lon:12.5,lat:41.9)),
  AtlasPlace('eden', 'Jardim do Éden', AtlasKind.uncertain, 'Origens', 'Jardim descrito em Gênesis. Não é atribuído um ponto geográfico moderno.', [PassageRef('GEN',2,'8')], people: ['adam','eva'], events: ['eden']),
];

class AtlasStop {
  const AtlasStop(this.placeId, this.reference);
  final String placeId;
  final PassageRef reference;
}
class AtlasJourney {
  const AtlasJourney(this.title, this.summary, this.stops);
  final String title, summary;
  final List<AtlasStop> stops;
}
const atlasJourneys = <AtlasJourney>[
  AtlasJourney('A viagem da família de Abraão', 'Seleção dos locais mencionados em Gênesis 11–13.', [AtlasStop('ur',PassageRef('GEN',11,'31')),AtlasStop('hara',PassageRef('GEN',11,'31')),AtlasStop('canaa',PassageRef('GEN',12,'5')),AtlasStop('siquem',PassageRef('GEN',12,'6')),AtlasStop('betel',PassageRef('GEN',12,'8')),AtlasStop('egito',PassageRef('GEN',12,'10')),AtlasStop('hebron',PassageRef('GEN',13,'18'))]),
  AtlasJourney('Jacó vai ao Egito', 'Partida de Jacó e sua família durante a história de José.', [AtlasStop('berseba',PassageRef('GEN',46,'1')),AtlasStop('egito',PassageRef('GEN',46,'6'))]),
  AtlasJourney('Êxodo e entrada em Canaã', 'Marcos selecionados dos relatos de Êxodo e Josué; não representam uma rota reconstruída.', [AtlasStop('egito',PassageRef('EXO',12,'31')),AtlasStop('mar',PassageRef('EXO',14,'22')),AtlasStop('sinai',PassageRef('EXO',19,'2')),AtlasStop('jordao',PassageRef('JOS',3,'17')),AtlasStop('jerico',PassageRef('JOS',6,'1'))]),
  AtlasJourney('Rute: de Moabe a Belém', 'A viagem de Rute e Noemi, conforme Rute 1.', [AtlasStop('moabe',PassageRef('RUT',1,'4')),AtlasStop('belem',PassageRef('RUT',1,'22'))]),
  AtlasJourney('Nascimento e infância de Jesus em Lucas', 'Sequência de locais selecionados de Lucas 2, sem harmonizar com Mateus.', [AtlasStop('nazare',PassageRef('LUK',2,'4')),AtlasStop('belem',PassageRef('LUK',2,'7')),AtlasStop('jerusalem',PassageRef('LUK',2,'22')),AtlasStop('nazare',PassageRef('LUK',2,'39'))]),
  AtlasJourney('Paulo e Barnabé: início da primeira missão', 'Trecho inicial da viagem em Atos 13.', [AtlasStop('antioquia',PassageRef('ACT',13,'2')),AtlasStop('seleucia',PassageRef('ACT',13,'4')),AtlasStop('salamina',PassageRef('ACT',13,'5')),AtlasStop('pafos',PassageRef('ACT',13,'6')),AtlasStop('perge',PassageRef('ACT',13,'13'))]),
];

AtlasPlace atlasPlace(String id) => atlasPlaces.firstWhere((p) => p.id == id);
List<AtlasPlace> findAtlasPlaces(String query, {AtlasKind? kind, String? personId, String? eventId}) {
  final terms = normalize(query).trim().split(RegExp(r'\s+')).where((term) => term.isNotEmpty);
  return atlasPlaces.where((p) {
    if (kind != null && p.kind != kind || personId != null && !p.people.contains(personId) || eventId != null && !p.events.contains(eventId)) return false;
    final people = p.people.map((id) => '${biblicalPeople[id]!.name} ${biblicalPeople[id]!.aliases}').join(' ');
    final events = timelineEvents.where((e) => p.events.contains(e.id)).map((e) => e.title).join(' ');
    return terms.every(normalize('${p.name} ${p.aliases} ${p.area} ${p.kind.label} ${p.summary} $people $events').contains);
  }).toList(growable: false);
}
