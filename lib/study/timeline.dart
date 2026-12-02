import '../bible.dart';
import '../home_content.dart';
import 'people.dart';

enum BibleEra {
  origins('Origens', false),
  patriarchs('Patriarcas', false),
  exodus('Êxodo e deserto', false),
  judges('Canaã e juízes', false),
  kingdom('Monarquia', false),
  exile('Exílio e retorno', false),
  jesus('Vida de Jesus', true),
  church('Igreja primitiva', true);

  const BibleEra(this.label, this.newTestament);
  final String label;
  final bool newTestament;
}

class TimelineEvent {
  const TimelineEvent(this.id, this.era, this.title, this.summary, this.reference,
      [this.people = const []]);
  final String id, title, summary;
  final BibleEra era;
  final PassageRef reference;
  final List<String> people;
}

// Selected events in the broad sequence of the biblical narratives. Not a
// reconstruction of historical dates or a harmonization of parallel accounts.
const timelineEvents = <TimelineEvent>[
  TimelineEvent('creation', BibleEra.origins, 'Criação', 'O relato de Gênesis começa com a criação dos céus e da terra.', PassageRef('GEN', 1, '1')),
  TimelineEvent('eden', BibleEra.origins, 'Adão e Eva no Éden', 'O ser humano é colocado no jardim; a desobediência antecede a saída do Éden.', PassageRef('GEN', 2, '7'), ['adam', 'eva']),
  TimelineEvent('flood', BibleEra.origins, 'Noé e o dilúvio', 'Noé recebe instruções para construir a arca; o relato prossegue até a aliança após o dilúvio.', PassageRef('GEN', 6, '14'), ['noe', 'sem', 'cam', 'jafe']),
  TimelineEvent('babel', BibleEra.origins, 'Torre de Babel', 'O relato descreve a dispersão dos povos e a confusão das línguas.', PassageRef('GEN', 11, '4')),
  TimelineEvent('call-abraham', BibleEra.patriarchs, 'Chamado de Abraão', 'Abrão recebe o chamado para sair de sua terra e a promessa de uma grande nação.', PassageRef('GEN', 12, '1'), ['abraao', 'sara', 'lo']),
  TimelineEvent('isaac', BibleEra.patriarchs, 'Nascimento de Isaque', 'Sara dá à luz Isaque, conforme a promessa narrada em Gênesis.', PassageRef('GEN', 21, '3'), ['abraao', 'sara', 'isaque']),
  TimelineEvent('jacob', BibleEra.patriarchs, 'Jacó recebe o nome Israel', 'Deus reafirma as promessas e dá a Jacó o nome Israel.', PassageRef('GEN', 35, '10'), ['jaco']),
  TimelineEvent('joseph', BibleEra.patriarchs, 'José é levado ao Egito', 'José é vendido e levado ao Egito, onde mais tarde assume posição de autoridade.', PassageRef('GEN', 37, '28'), ['jose', 'jaco']),
  TimelineEvent('egypt', BibleEra.patriarchs, 'A família de Jacó chega ao Egito', 'Jacó e sua família se estabelecem no Egito durante a história de José.', PassageRef('GEN', 46, '6'), ['jaco', 'jose']),
  TimelineEvent('moses', BibleEra.exodus, 'Chamado de Moisés', 'Na narrativa da sarça ardente, Moisés recebe a missão de conduzir o povo para fora do Egito.', PassageRef('EXO', 3, '10'), ['moises']),
  TimelineEvent('passover', BibleEra.exodus, 'Primeira Páscoa', 'O relato institui a Páscoa no contexto da saída do Egito.', PassageRef('EXO', 12, '11'), ['moises', 'arao']),
  TimelineEvent('sea', BibleEra.exodus, 'Travessia do mar', 'Israel atravessa o mar durante a fuga do Egito.', PassageRef('EXO', 14, '22'), ['moises']),
  TimelineEvent('sinai', BibleEra.exodus, 'Mandamentos no Sinai', 'O povo recebe os mandamentos no contexto da aliança no Sinai.', PassageRef('EXO', 20, '1'), ['moises']),
  TimelineEvent('jordan', BibleEra.judges, 'Travessia do Jordão', 'Sob a liderança de Josué, Israel atravessa o Jordão em direção a Canaã.', PassageRef('JOS', 3, '17')),
  TimelineEvent('judges', BibleEra.judges, 'Período dos juízes', 'O livro de Juízes descreve ciclos de afastamento e libertação do povo.', PassageRef('JDG', 2, '16')),
  TimelineEvent('ruth', BibleEra.judges, 'Rute e Boaz', 'Rute e Boaz se casam; sua família aparece na linhagem de Davi.', PassageRef('RUT', 4, '13'), ['rute', 'boaz', 'obede']),
  TimelineEvent('saul', BibleEra.kingdom, 'Saul é proclamado rei', 'Saul é confirmado como rei diante do povo.', PassageRef('1SA', 11, '15')),
  TimelineEvent('david', BibleEra.kingdom, 'Davi reina sobre Israel', 'As tribos reconhecem Davi como rei de Israel.', PassageRef('2SA', 5, '3'), ['davi']),
  TimelineEvent('temple', BibleEra.kingdom, 'Templo de Salomão', 'Salomão inicia a construção do templo em Jerusalém.', PassageRef('1KI', 6, '1'), ['salomao']),
  TimelineEvent('division', BibleEra.kingdom, 'Divisão do reino', 'Após Salomão, ocorre a ruptura entre o reino do norte e Judá.', PassageRef('1KI', 12, '16')),
  TimelineEvent('samaria', BibleEra.kingdom, 'Queda de Samaria', 'O relato registra a captura de Samaria e o exílio do reino do norte.', PassageRef('2KI', 17, '6')),
  TimelineEvent('jerusalem', BibleEra.exile, 'Queda de Jerusalém', 'O templo e as casas de Jerusalém são destruídos pelos babilônios.', PassageRef('2KI', 25, '9')),
  TimelineEvent('return', BibleEra.exile, 'Retorno do exílio', 'O decreto de Ciro permite o retorno e a reconstrução do templo.', PassageRef('EZR', 1, '3')),
  TimelineEvent('wall', BibleEra.exile, 'Reconstrução dos muros', 'Neemias relata a conclusão da reconstrução dos muros de Jerusalém.', PassageRef('NEH', 6, '15')),
  TimelineEvent('birth', BibleEra.jesus, 'Nascimento de Jesus', 'Lucas narra o nascimento de Jesus em Belém.', PassageRef('LUK', 2, '7'), ['jesus', 'maria', 'jose_maria']),
  TimelineEvent('baptism', BibleEra.jesus, 'Batismo de Jesus', 'O Evangelho de Mateus narra o batismo de Jesus no Jordão.', PassageRef('MAT', 3, '13'), ['jesus', 'joao_batista']),
  TimelineEvent('ministry', BibleEra.jesus, 'Ministério na Galileia', 'Jesus proclama o reino dos céus e ensina na Galileia.', PassageRef('MAT', 4, '17'), ['jesus']),
  TimelineEvent('supper', BibleEra.jesus, 'Última ceia', 'Jesus compartilha a ceia com os discípulos antes de sua prisão.', PassageRef('LUK', 22, '19'), ['jesus']),
  TimelineEvent('cross', BibleEra.jesus, 'Crucificação de Jesus', 'O Evangelho de João narra a crucificação de Jesus.', PassageRef('JHN', 19, '18'), ['jesus']),
  TimelineEvent('resurrection', BibleEra.jesus, 'Ressurreição de Jesus', 'Mateus narra o anúncio da ressurreição junto ao túmulo.', PassageRef('MAT', 28, '6'), ['jesus']),
  TimelineEvent('ascension', BibleEra.church, 'Ascensão de Jesus', 'Atos relata a ascensão de Jesus após as aparições aos discípulos.', PassageRef('ACT', 1, '9'), ['jesus']),
  TimelineEvent('pentecost', BibleEra.church, 'Pentecostes', 'Atos narra a descida do Espírito Santo sobre os discípulos reunidos.', PassageRef('ACT', 2, '4')),
  TimelineEvent('paul', BibleEra.church, 'Conversão de Saulo', 'Saulo encontra Jesus no caminho de Damasco, conforme o relato de Atos.', PassageRef('ACT', 9, '3')),
  TimelineEvent('missions', BibleEra.church, 'Missões de Paulo e Barnabé', 'A igreja em Antioquia separa Barnabé e Saulo para a missão.', PassageRef('ACT', 13, '2')),
  TimelineEvent('council', BibleEra.church, 'Concílio de Jerusalém', 'Apóstolos e presbíteros se reúnem para tratar da inclusão dos gentios.', PassageRef('ACT', 15, '6')),
  TimelineEvent('rome', BibleEra.church, 'Paulo chega a Roma', 'Atos relata a chegada de Paulo a Roma e sua atividade de ensino.', PassageRef('ACT', 28, '16')),
];

List<TimelineEvent> findTimelineEvents(String query, {BibleEra? era, bool? newTestament, String? personId}) {
  final terms = normalize(query).trim().split(RegExp(r'\s+')).where((s) => s.isNotEmpty);
  return timelineEvents.where((event) {
    if (era != null && event.era != era) return false;
    if (newTestament != null && event.era.newTestament != newTestament) return false;
    if (personId != null && !event.people.contains(personId)) return false;
    final names = event.people.map((id) => '${biblicalPeople[id]!.name} ${biblicalPeople[id]!.aliases}').join(' ');
    final text = normalize('${event.title} ${event.summary} ${event.era.label} $names');
    return terms.every(text.contains);
  }).toList(growable: false);
}
