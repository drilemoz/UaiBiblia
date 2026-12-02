import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'config.dart';
import 'controller.dart';
import '../explanation_format.dart';
import '../release_notes.dart';

class CoreActions {
  const CoreActions(this.channel,this.repository);
  final MethodChannel channel;
  final String repository;
  String? get github=>RegExp(r'^[\w.-]+/[\w.-]+$').hasMatch(repository)?'https://github.com/$repository':null;
  Future<void> open(BuildContext context,String url) async {
    if(!safeHttps(url)&&url!='mailto:$email')return;
    try{await channel.invokeMethod<void>('openLink',{'url':url});}catch(_){if(context.mounted)feedback(context,'Não foi possível abrir o link.');}
  }
  Future<void> share(BuildContext context) async {
    try{await channel.invokeMethod<void>('shareText',{'text':'Apoie $appName — $brand\nPix (e-mail): $pixKey\n$portal'});}catch(_){if(context.mounted)feedback(context,'Compartilhamento indisponível.');}
  }
}
void feedback(BuildContext context,String message)=>ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(message)));
Future<void> copyPix(BuildContext context) async {
  try{await Clipboard.setData(const ClipboardData(text:pixKey));if(context.mounted)feedback(context,'Chave Pix copiada. Nenhuma doação foi realizada.');}catch(_){if(context.mounted)feedback(context,'Não foi possível copiar a chave.');}
}
Widget coreIcon({double size=44})=>Image.asset('assets/icon.png',width:size,height:size,semanticLabel:'Ícone do aplicativo',errorBuilder:(_,_,_)=>Icon(Icons.menu_book,size:size));
Widget heading(BuildContext context,String title)=>Padding(padding:const EdgeInsets.fromLTRB(0,14,0,6),child:Text(title,style:Theme.of(context).textTheme.titleSmall));
Widget tile(IconData icon,String title,VoidCallback action,{String? subtitle})=>ListTile(dense:true,contentPadding:const EdgeInsets.symmetric(horizontal:8),leading:Icon(icon),title:Text(title),subtitle:subtitle==null?null:Text(subtitle),trailing:const Icon(Icons.chevron_right,size:18),onTap:action);
Widget contact(IconData icon,String label,VoidCallback action)=>OutlinedButton.icon(onPressed:action,icon:Icon(icon,size:18),label:Text(label));
Future<void> supportersPage(BuildContext context,CoreController c)=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(ctx)=>Scaffold(appBar:AppBar(title:const Text('Mural de apoiadores')),body:ListenableBuilder(listenable:c,builder:(ctx,_)=>ListView(padding:const EdgeInsets.all(16),children:[const Text('Obrigado por ajudar a manter nossos projetos ativos.'),const SizedBox(height:12),if(c.config.supporters.isEmpty)const Card(child:Padding(padding:EdgeInsets.all(16),child:Text('Seja um dos primeiros a apoiar nossos projetos e fazer parte dessa história.'))),for(final s in c.config.supporters)ListTile(leading:const Icon(Icons.favorite_outline),title:Text(s['anonymous']==true?'Apoiador anônimo':s['name'] as String),subtitle:Text([if((s['message']??'').toString().isNotEmpty)s['message'].toString(),strings(s['appIds']).isEmpty?'AL Sistemas':appName,if(s['dateAuthorized']==true&&s['date']!=null)s['date'].toString().split('T').first].join('\n')))])))));
Future<void> donationDialog(BuildContext context,CoreController c,CoreActions actions) async {
  final showSupporters=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
    insetPadding:const EdgeInsets.symmetric(horizontal:16,vertical:24),
    titlePadding:const EdgeInsets.fromLTRB(16,14,16,6),
    contentPadding:const EdgeInsets.fromLTRB(16,4,16,4),
    actionsPadding:const EdgeInsets.fromLTRB(12,2,12,12),
    title:Row(children:[coreIcon(size:36),const SizedBox(width:10),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Apoiar o projeto',style:Theme.of(ctx).textTheme.titleLarge),Text(brand,style:Theme.of(ctx).textTheme.bodySmall)]))]),
    content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Ajude a manter nossos projetos vivos. Sua contribuição é voluntária e incentiva novas melhorias. Obrigado pelo apoio!'),
      const SizedBox(height:10),
      DecoratedBox(decoration:BoxDecoration(border:Border.all(color:Theme.of(ctx).colorScheme.outlineVariant),borderRadius:BorderRadius.circular(12)),child:Padding(padding:const EdgeInsets.fromLTRB(10,6,4,6),child:Row(children:[Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text('Chave Pix • e-mail',style:Theme.of(ctx).textTheme.labelSmall),const SelectableText(pixKey)])),IconButton(tooltip:'Copiar chave Pix',onPressed:()=>copyPix(ctx),icon:const Icon(Icons.copy_outlined))]))),
      const SizedBox(height:4),
      Row(mainAxisAlignment:MainAxisAlignment.spaceEvenly,children:[
        IconButton(tooltip:'Compartilhar',onPressed:()=>actions.share(ctx),icon:const Icon(Icons.share_outlined)),
        IconButton(tooltip:'Site institucional',onPressed:()=>actions.open(ctx,portal),icon:const Icon(Icons.language)),
        IconButton(tooltip:'WhatsApp',onPressed:()=>actions.open(ctx,whatsapp),icon:const Icon(Icons.chat_bubble_outline)),
        IconButton(tooltip:'Apoiadores',onPressed:()=>Navigator.pop(ctx,true),icon:const Icon(Icons.favorite_outline)),
      ]),
      Text('Confira o destinatário antes de confirmar a transferência.',style:Theme.of(ctx).textTheme.bodySmall),
    ])),
    actions:[SizedBox(width:double.infinity,child:FilledButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Fechar')))]));
  if(showSupporters==true&&context.mounted)await supportersPage(context,c);
}
Future<void> historyPage(BuildContext context,CoreController c,CoreActions actions)=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(ctx)=>Scaffold(appBar:AppBar(title:const Text('Histórico de versões')),body:ListView(padding:const EdgeInsets.all(16),children:[Text('Versão instalada: ${c.version} • build ${c.build}',style:Theme.of(ctx).textTheme.titleMedium),const SizedBox(height:8),ExplanationContent(text:currentReleaseNotes(c.releaseNotes.isNotEmpty?c.releaseNotes:c.version==sourceVersion?localNotes:'')),const Divider(),FutureBuilder<String>(future:rootBundle.loadString('docs/release-history.md'),builder:(ctx,snapshot)=>snapshot.hasData?ExplanationContent(text:snapshot.data!):snapshot.hasError?const Text('Histórico local indisponível.'):const LinearProgressIndicator()),if(actions.github!=null)tile(Icons.history,'Histórico completo no GitHub',()=>actions.open(ctx,'${actions.github}/releases'))]))));
Future<void> catalogPage(BuildContext context,CoreController c,CoreActions actions)=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(ctx)=>Scaffold(appBar:AppBar(title:const Text('Outros projetos')),body:ListenableBuilder(listenable:c,builder:(ctx,_)=>ListView(padding:const EdgeInsets.all(16),children:[if(c.config.applications.isEmpty)const Text('Conheça os projetos independentes no portal da AL Sistemas.'),for(final a in c.config.applications)Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[if(a['iconUrl'] is String&&Uri.parse(a['iconUrl'] as String).host==Uri.parse(portal).host)Image.network(a['iconUrl'] as String,width:36,height:36,cacheWidth:72,errorBuilder:(_,_,_)=>const Icon(Icons.apps))else const Icon(Icons.apps),const SizedBox(width:8),Expanded(child:Text(a['name'] as String,style:Theme.of(ctx).textTheme.titleMedium))]),Text([a['description'],a['platform'],a['version']].whereType<String>().where((s)=>s.isNotEmpty).join('\n')),Wrap(spacing:8,children:[if(a['url']!=null)TextButton(onPressed:()=>actions.open(ctx,a['url'] as String),child:const Text('Conhecer')),if(a['downloadUrl']!=null)TextButton(onPressed:()=>actions.open(ctx,a['downloadUrl'] as String),child:const Text('Download oficial'))])]))),tile(Icons.language,'Abrir portal institucional',()=>actions.open(ctx,portal))])))));
Future<void> announcementDetails(BuildContext context,CoreController c,CoreActions actions,Map<String,dynamic> a) async {
  final id=a['id'] as String;
  final dismiss=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(a['title'] as String),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[Text('${a['type']??'Comunicado'} • ${a['priority']=='high'?'Importante':a['priority']=='low'?'Informativo':'Normal'}'),const SizedBox(height:8),SelectableText(a['message'] as String),if(a['url']!=null)TextButton.icon(onPressed:()=>actions.open(ctx,a['url'] as String),icon:const Icon(Icons.open_in_new),label:const Text('Abrir link'))])),actions:[if(a['dismissible']==true)TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Dispensar')),FilledButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Continuar'))]));
  await c.markAnnouncement(id,dismiss:dismiss==true);
}
Future<void> announcementsPage(BuildContext context,CoreController c,CoreActions actions)=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(ctx)=>Scaffold(appBar:AppBar(title:const Text('Comunicados')),body:ListenableBuilder(listenable:c,builder:(ctx,_){final items=c.config.announcements(DateTime.now(),c.version).where((a)=>!c.dismissed(a['id'] as String)).toList();return ListView(padding:const EdgeInsets.all(16),children:[if(items.isEmpty)const Text('Nenhum comunicado disponível no momento.'),for(final a in items)ListTile(leading:Icon(c.read(a['id'] as String)?Icons.mark_email_read_outlined:Icons.notifications_active_outlined),title:Text(a['title'] as String),subtitle:Text('${a['publishedAt'].toString().split('T').first} • ${c.read(a['id'] as String)?'Lido':'Novo'}'),onTap:()=>announcementDetails(ctx,c,actions,a))]);}))));
Future<void> showCoreNotice(BuildContext context,CoreController c,CoreActions actions,CoreNotice n) async {
  if(n.kind=='silent'){await c.acknowledge(n);return;}
  if(n.kind=='announcement'){await announcementDetails(context,c,actions,n.announcement!);return;}
  final welcome=n.kind=='welcome';
  final choice=await showDialog<String>(context:context,builder:(ctx)=>AlertDialog(
    insetPadding:const EdgeInsets.symmetric(horizontal:16,vertical:24),
    titlePadding:const EdgeInsets.fromLTRB(16,16,16,6),
    contentPadding:const EdgeInsets.fromLTRB(16,4,16,4),
    actionsPadding:const EdgeInsets.fromLTRB(12,4,12,12),
    title:Row(children:[coreIcon(size:34),const SizedBox(width:8),Expanded(child:Text(welcome?'Bem-vindo ao $appName!':'$appName atualizado',style:Theme.of(ctx).textTheme.titleLarge))]),
    content:ConstrainedBox(constraints:BoxConstraints(maxWidth:440,maxHeight:MediaQuery.sizeOf(ctx).height*.48),child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
      if(welcome)...[const Text('$brand • Desenvolvimento independente'),const SizedBox(height:8),const Text('Este projeto é desenvolvido de forma independente por $developerName, através da $brand.'),const SizedBox(height:8),const Text('Se este aplicativo é útil para você, considere apoiar seu desenvolvimento. Sua contribuição ajuda a manter o projeto ativo, corrigir problemas e implementar novas funcionalidades. Qualquer contribuição é bem-vinda e totalmente voluntária.'),if(c.config.welcomeMessage.isNotEmpty)Text(c.config.welcomeMessage),heading(ctx,'Chave Pix (e-mail)'),const SelectableText(pixKey),TextButton.icon(onPressed:()=>copyPix(ctx),icon:const Icon(Icons.copy),label:const Text('Copiar chave'))]else...[
        Text('${n.previous} → ${c.version} • build ${c.build}',style:Theme.of(ctx).textTheme.bodySmall),
        const SizedBox(height:6),ExplanationContent(text:currentReleaseNotes(n.notes)),const SizedBox(height:4),Text('Se desejar, apoie o desenvolvimento independente.',style:Theme.of(ctx).textTheme.bodySmall),
      ]
    ]))),
    actions:[if(!welcome)TextButton(onPressed:()=>Navigator.pop(ctx,'history'),child:const Text('Histórico')),TextButton(onPressed:()=>Navigator.pop(ctx,'support'),child:Text(welcome?'Apoiar o projeto':'Apoiar')),FilledButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Continuar'))]));
  await c.acknowledge(n);
  if(!context.mounted)return;
  if(choice=='support')await donationDialog(context,c,actions);
  if(choice=='history')await historyPage(context,c,actions);
}
class AboutPage extends StatelessWidget {
  const AboutPage({super.key,required this.controller,required this.actions,required this.openUpdates});
  final CoreController controller;
  final CoreActions actions;
  final VoidCallback openUpdates;
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Sobre')),body:ListenableBuilder(listenable:controller,builder:(ctx,_){final c=controller;return ListView(padding:const EdgeInsets.all(16),children:[Card(child:Padding(padding:const EdgeInsets.all(14),child:Row(children:[coreIcon(size:60),const SizedBox(width:14),Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(appName,style:Theme.of(ctx).textTheme.titleLarge),Text('${c.version} • build ${c.build}'),if(c.abis.isNotEmpty)Text('ABIs do dispositivo: ${c.abis.join(', ')}',style:Theme.of(ctx).textTheme.bodySmall),const Text('$brand • $developerName\nDesenvolvimento independente • Brasil')]))]))),heading(ctx,'Contato e projetos'),Wrap(spacing:8,runSpacing:4,children:[contact(Icons.language,'Site',()=>actions.open(ctx,portal)),contact(Icons.person_outline,'Desenvolvedor',()=>actions.open(ctx,developerSite)),contact(Icons.chat_bubble_outline,'WhatsApp',()=>actions.open(ctx,whatsapp)),contact(Icons.email_outlined,'E-mail',()=>actions.open(ctx,'mailto:$email')),if(actions.github!=null)contact(Icons.code,'GitHub',()=>actions.open(ctx,actions.github!))]),heading(ctx,'Apoio e informações'),tile(Icons.favorite_outline,'Apoiar o projeto',()=>donationDialog(ctx,c,actions),subtitle:'Pix voluntário'),tile(Icons.people_outline,'Mural de apoiadores',()=>supportersPage(ctx,c)),tile(Icons.notifications_none,'Comunicados',()=>announcementsPage(ctx,c,actions)),tile(Icons.apps,'Outros aplicativos',()=>catalogPage(ctx,c,actions)),heading(ctx,'Versão e suporte'),tile(Icons.system_update,'Verificar atualizações',openUpdates),tile(Icons.history,'Histórico de versões',()=>historyPage(ctx,c,actions)),tile(Icons.feedback_outlined,'Enviar sugestões',()=>actions.open(ctx,'mailto:$email')),tile(Icons.bug_report_outlined,'Comunicar problema',()=>actions.open(ctx,actions.github!=null?'${actions.github}/issues':'mailto:$email')),if(safeHttps(privacyUrl))tile(Icons.privacy_tip_outlined,'Política de privacidade',()=>actions.open(ctx,privacyUrl)),tile(Icons.description_outlined,'Licenças de terceiros',()=>showLicensePage(context:ctx,applicationName:appName,applicationVersion:c.version,applicationIcon:coreIcon())),heading(ctx,'Preferências informativas'),SwitchListTile(contentPadding:EdgeInsets.zero,title:const Text('Silenciar comunicados e mensagens opcionais'),subtitle:const Text('O apoio continua disponível nesta tela.'),value:c.optionalDisabled,onChanged:c.setOptionalDisabled),const Text('Lembretes adicionais de doação: desativados.'),ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.sync),title:const Text('Atualizar informações institucionais'),subtitle:Text(c.status),trailing:c.refreshing?const SizedBox(width:20,height:20,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.chevron_right),onTap:c.refreshing?null:()=>c.refresh(manual:true)),const Divider(),Text('© ${DateTime.now().year} $brand • $developerName',textAlign:TextAlign.center,style:Theme.of(ctx).textTheme.bodySmall)]);}));
}
