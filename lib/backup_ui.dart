import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'backup.dart';
import 'online.dart' show native;

class BackupPanel extends StatefulWidget {
  const BackupPanel({super.key,required this.prefs,required this.prepare,required this.restored});
  final SharedPreferences prefs;
  final Future<void> Function() prepare;
  final VoidCallback restored;
  @override State<BackupPanel> createState()=>_BackupPanelState();
}
class _BackupPanelState extends State<BackupPanel> {
  bool busy=false;
  String status='';
  StudyBackup? preview;
  Future<void> perform(Future<void> Function() action) async {
    if(busy)return;
    setState((){busy=true;status='';});
    try{await action();}on FormatException catch(e){if(mounted)setState(()=>status=e.message);}
    catch(_){if(mounted)setState(()=>status='Não foi possível concluir a operação. Verifique o arquivo e tente novamente.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> export() => perform(() async {
    await widget.prepare();
    final backup=StudyBackup.capture(widget.prefs);
    final day=backup.createdAt.toLocal().toIso8601String().substring(0,10);
    final saved=await native.invokeMethod<bool>('exportBackup',{'name':'UaiBiblia-$day.json','content':backup.encode()});
    if(mounted)setState(()=>status=saved==true?'Backup salvo no local escolhido.':'Exportação cancelada.');
  });
  Future<void> choose() => perform(() async {
    setState(()=>preview=null);
    final raw=await native.invokeMethod<String>('importBackup');
    if(!mounted)return;
    if(raw==null){setState(()=>status='Seleção cancelada.');return;}
    final parsed=StudyBackup.parse(raw);
    setState(()=>preview=parsed);
  });
  Future<void> restore() => perform(() async {
    final selected=preview;if(selected==null)return;
    final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Substituir dados locais?'),content:const Text('Os favoritos, notas, destaques, pastas, progresso e preferências atuais serão substituídos pelo backup. Exporte uma cópia dos dados atuais antes de continuar.'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancelar')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Restaurar'))]));
    if(confirmed!=true)return;
    await widget.prepare();
    await restoreStudyBackup(widget.prefs,selected);
    widget.restored();
    if(mounted)setState((){preview=null;status='Backup restaurado. Seus dados já estão disponíveis.';});
  });
  @override Widget build(BuildContext context)=>PopScope(canPop:!busy,child:SafeArea(child:SingleChildScrollView(padding:const EdgeInsets.fromLTRB(16,0,16,16),child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    Row(children:[const Icon(Icons.backup_outlined),const SizedBox(width:8),Expanded(child:Text('Backup e restauração',style:Theme.of(context).textTheme.titleLarge)),IconButton(tooltip:'Fechar',onPressed:busy?null:()=>Navigator.pop(context),icon:const Icon(Icons.close))]),
    const Text('Leve seus estudos e progresso para outro aparelho. O arquivo contém dados pessoais em texto legível; guarde-o em local seguro.'),
    const SizedBox(height:8),
    ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.save_alt),title:const Text('Exportar backup'),subtitle:const Text('Salvar arquivo JSON no local escolhido'),onTap:busy?null:export),
    ListTile(contentPadding:EdgeInsets.zero,leading:const Icon(Icons.file_open_outlined),title:const Text('Importar backup'),subtitle:const Text('Selecionar e conferir antes de restaurar'),onTap:busy?null:choose),
    if(preview!=null)Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('Backup de ${preview!.createdAt.toLocal().toString().substring(0,16)}',style:Theme.of(context).textTheme.titleMedium),
      const SizedBox(height:6),Text('${preview!.favorites} favoritos • ${preview!.notes} notas • ${preview!.highlights} destaques'),Text('${preview!.folders} pastas • ${preview!.completed} capítulos lidos'),
      const SizedBox(height:8),const Text('A restauração substitui os dados atuais.'),
      Align(alignment:Alignment.centerRight,child:FilledButton(onPressed:busy?null:restore,child:const Text('Restaurar dados'))),
    ]))),
    if(busy)const LinearProgressIndicator(),if(status.isNotEmpty)Padding(padding:const EdgeInsets.symmetric(vertical:8),child:Text(status)),
    const Divider(),const Text('Não inclui chave Gemini, áudios, traduções baixadas ou dados de atualização. Nenhum envio automático à internet.'),
  ]))));
}
