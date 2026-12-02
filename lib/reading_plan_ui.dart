import 'package:flutter/material.dart';
import 'reading_plan.dart';
import 'bible.dart';

class ReadingPlanPanel extends StatefulWidget {
  const ReadingPlanPanel({super.key,required this.plan,required this.bible,required this.label,required this.onChanged,required this.openChapter});
  final ReadingPlan plan;
  final Bible bible;
  final String Function(String) label;
  final VoidCallback onChanged;
  final ValueChanged<String> openChapter;
  @override State<ReadingPlanPanel> createState()=>_ReadingPlanPanelState();
}
class _ReadingPlanPanelState extends State<ReadingPlanPanel> {
  bool showAll=false;
  void change(VoidCallback action) {setState(action);widget.onChanged();}
  @override Widget build(BuildContext context) {
    final plan=widget.plan;
    final chapters=planChapters(widget.bible,plan.active);
    final done=plan.count(chapters), today=plan.today(DateTime.now());
    final remaining=(plan.goal-today).clamp(1,10).toInt();
    final visible=showAll?chapters:plan.next(chapters,remaining);
    return SafeArea(child:FractionallySizedBox(heightFactor:.83,child:Padding(padding:const EdgeInsets.fromLTRB(16,0,16,8),child:CustomScrollView(key:ValueKey('${plan.active}/$showAll'),slivers:[SliverToBoxAdapter(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Row(children:[const Icon(Icons.calendar_month_outlined),const SizedBox(width:8),Expanded(child:Text('Plano de leitura',style:Theme.of(context).textTheme.titleLarge)),IconButton(tooltip:'Fechar',onPressed:()=>Navigator.pop(context),icon:const Icon(Icons.close))]),
      DropdownButton<String>(isExpanded:true,value:plan.active,items:[for(final item in planNames.entries)DropdownMenuItem(value:item.key,child:Text(item.value,overflow:TextOverflow.ellipsis))],onChanged:(id){if(id!=null)change((){plan.active=id;showAll=false;});}),
      Text('$done de ${chapters.length} capítulos confirmados'),
      const SizedBox(height:5),LinearProgressIndicator(value:chapters.isEmpty?0:done/chapters.length),
      Row(children:[Expanded(child:Text('Meta diária: $today/${plan.goal} capítulos')),IconButton(tooltip:'Diminuir meta',onPressed:plan.goal>1?()=>change(()=>plan.goal--):null,icon:const Icon(Icons.remove_circle_outline)),IconButton(tooltip:'Aumentar meta',onPressed:plan.goal<10?()=>change(()=>plan.goal++):null,icon:const Icon(Icons.add_circle_outline))]),
      Text(today>=plan.goal?'Meta de hoje alcançada!':'Confirme cada capítulo após ler.'),
      Row(children:[Expanded(child:Text(showAll?'Todos os capítulos':'Próximas leituras',style:Theme.of(context).textTheme.titleSmall)),TextButton(onPressed:()=>setState(()=>showAll=!showAll),child:Text(showAll?'Próximos':'Ver todos'))]),
      ])),
      if(visible.isEmpty)SliverToBoxAdapter(child:Padding(padding:const EdgeInsets.all(16),child:Center(child:Text(chapters.isEmpty?'Plano indisponível nesta tradução.':'Plano concluído!'))))
      else SliverList(delegate:SliverChildBuilderDelegate((ctx,i){final id=visible[i];return ListTile(dense:true,contentPadding:EdgeInsets.zero,leading:Checkbox(value:plan.isDone(id),semanticLabel:'Confirmar ${widget.label(id)} como lido',onChanged:(value)=>change(()=>plan.setDone(id,value==true,DateTime.now()))),title:Text(widget.label(id)),subtitle:plan.isDone(id)?const Text('Leitura confirmada'):null,trailing:const Icon(Icons.chevron_right),onTap:()=>widget.openChapter(id));},childCount:visible.length)),
      const SliverToBoxAdapter(child:Padding(padding:EdgeInsets.only(top:8),child:Text('O progresso é local e compartilhado entre traduções e planos.',style:TextStyle(fontSize:12)))),
    ]))));
  }
}
