/// Select the current release section without changing the original saved notes.
/// Legacy releases appended headings named Histórico da alpha... .
String currentReleaseNotes(String notes) {
  final lines=notes.replaceAll('\r\n','\n').split('\n');
  final history=RegExp(r'^#{1,6}\s+Hist[óo]rico\b',caseSensitive:false);
  final current=<String>[];
  for(final line in lines){
    if(history.hasMatch(line.trim()))break;
    if(line.trim().startsWith('APKs Android assinados,'))break;
    current.add(line);
  }
  final result=current.join('\n').trim();
  return result.isEmpty?'Notas desta versão indisponíveis.':result;
}
