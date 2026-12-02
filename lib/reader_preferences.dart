import 'package:flutter/material.dart';

class TextAppearance {
  const TextAppearance({this.font = 19, this.spacing = 1.55, this.classic = true, this.justified = false});
  final double font, spacing;
  final bool classic, justified;
  TextAppearance copyWith({double? font, double? spacing, bool? classic, bool? justified}) => TextAppearance(font: font ?? this.font, spacing: spacing ?? this.spacing, classic: classic ?? this.classic, justified: justified ?? this.justified);
  TextAlign get alignment => justified ? TextAlign.justify : TextAlign.start;
}

class TextAppearancePanel extends StatefulWidget {
  const TextAppearancePanel({super.key, required this.initial, required this.onChanged, required this.preview, required this.background, required this.foreground});
  final TextAppearance initial;
  final ValueChanged<TextAppearance> onChanged;
  final String preview;
  final Color background, foreground;
  @override State<TextAppearancePanel> createState() => _TextAppearancePanelState();
}
class _TextAppearancePanelState extends State<TextAppearancePanel> {
  late TextAppearance value = widget.initial;
  void change(TextAppearance next) {setState(() => value = next); widget.onChanged(next);}
  @override Widget build(BuildContext context) => SafeArea(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16,0,16,12), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Row(children: [const Icon(Icons.text_fields), const SizedBox(width:8), Expanded(child: Text('Aparência do texto',style:Theme.of(context).textTheme.titleLarge)), IconButton(tooltip:'Fechar',onPressed:()=>Navigator.pop(context),icon:const Icon(Icons.close))]),
    Text('Tamanho do texto: ${value.font.round()}'), Slider(value:value.font,min:14,max:32,divisions:18,onChanged:(v)=>change(value.copyWith(font:v))),
    Text('Espaçamento entre linhas: ${value.spacing.toStringAsFixed(2)}'), Slider(value:value.spacing,min:1.2,max:2,onChanged:(v)=>change(value.copyWith(spacing:v))),
    const Text('Fonte'), Wrap(spacing:8,children:[ChoiceChip(label:const Text('Clássica'),selected:value.classic,onSelected:(_)=>change(value.copyWith(classic:true))),ChoiceChip(label:const Text('Moderna'),selected:!value.classic,onSelected:(_)=>change(value.copyWith(classic:false)))]),
    const Text('Alinhamento'), Wrap(spacing:8,children:[ChoiceChip(label:const Text('Esquerda'),selected:!value.justified,onSelected:(_)=>change(value.copyWith(justified:false))),ChoiceChip(label:const Text('Justificado'),selected:value.justified,onSelected:(_)=>change(value.copyWith(justified:true)))]),
    Container(margin:const EdgeInsets.symmetric(vertical:8),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:widget.background,borderRadius:BorderRadius.circular(10)),child:Text(widget.preview,textAlign:value.alignment,style:TextStyle(fontSize:value.font,height:value.spacing,fontFamily:value.classic?'serif':null,color:widget.foreground))),
    Wrap(alignment:WrapAlignment.end,spacing:8,children:[TextButton(onPressed:()=>change(const TextAppearance()),child:const Text('Restaurar padrão')),FilledButton(onPressed:()=>Navigator.pop(context),child:const Text('Concluir'))])
  ])));
}

String? comparisonTranslation(String primary, String preferred, Iterable<String> installed) {
  if(preferred!=primary&&installed.contains(preferred))return preferred;
  for(final id in installed){if(id!=primary)return id;}
  return null;
}

class VerseComparison extends StatelessWidget {
  const VerseComparison({super.key,required this.primary,required this.alternate,required this.primaryLabel,required this.alternateLabel,required this.horizontal,required this.color});
  final Widget primary, alternate;
  final String primaryLabel, alternateLabel;
  final bool horizontal;
  final Color color;
  Widget section(String label,Widget body)=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(label,style:TextStyle(fontSize:11,fontWeight:FontWeight.w700,color:color)),const SizedBox(height:3),body]);
  @override Widget build(BuildContext context)=>LayoutBuilder(builder:(ctx,c){
    final first=section(primaryLabel,primary);
    final second=section(alternateLabel,alternate);
    return Container(padding:const EdgeInsets.all(8),decoration:BoxDecoration(border:Border.all(color:color.withValues(alpha:.24)),borderRadius:BorderRadius.circular(8)),child:horizontal&&c.maxWidth>=300?Row(crossAxisAlignment:CrossAxisAlignment.start,children:[Expanded(child:first),Container(width:1,height:36,margin:const EdgeInsets.symmetric(horizontal:8),color:color.withValues(alpha:.3)),Expanded(child:second)]):Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[first,Divider(height:14,color:color.withValues(alpha:.23)),second]));
  });
}
