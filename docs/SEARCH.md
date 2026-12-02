# Pesquisa bíblica — alpha.22

A busca usa exclusivamente traduções instaladas, sem conexão ou chave de IA. A tradução escolhida nos filtros pode ser diferente daquela em leitura; abrir um resultado seleciona a tradução correspondente. As ações de copiar, compartilhar, salvar e explicar mantêm a referência e tradução do resultado. Apenas explicar é uma ação online explícita via Gemini.

## Correspondência
- Frase exata: sequência de palavras, desconsiderando acentos, pontuação e caixa.
- Todas as palavras: cada palavra inteira deve ocorrer no versículo, independentemente da ordem.
- Qualquer palavra: ao menos uma palavra inteira deve ocorrer.
- Início das palavras: cada termo precisa corresponder ao início de uma palavra.
- Referências: `Jo 3:16`, `Jo3,16`, `Sl 23.1`, `1Co13:4-7`, nomes completos e códigos USFM. `Jo` significa João; `Jó` ou `JOB` identificam Jó. Intervalos unidos (16-17) e sufixos (18a) são reconhecidos. Não expande referências entre capítulos. Os filtros de livro e testamento continuam válidos.
- Relevância: número de termos coincidentes multiplicado por dois, com um ponto adicional para frase completa; empates em ordem bíblica. Não há busca semântica ou correção automática de termos.

## Desempenho e dados
Índice preguiçoso de uma tradução em memória: normaliza cada versículo somente na primeira consulta textual da tradução, e descarta o índice ao trocar a Bíblia. Referências não constroem o índice. O último resultado é imutável e reutilizado. Debounce de 300 ms, paginação de 80 linhas, máximo de 160 caracteres por consulta. A primeira indexação e as buscas ainda são síncronas; sem benchmark em aparelho. Histórico privado local de até 12 consultas submetidas ou usadas, apagável, fora do backup e sem envio à rede.

## Testes
`test/study_library_test.dart` conserva os testes anteriores. `test/search_test.dart` acrescenta sete cenários de aliases, intervalos, normalização, classificação, cache, realce e widgets. Verificar manualmente no Android: digitação rápida, filtros, tradução alternativa, teclado em tela pequena, tema escuro, abertura de referência, ações de resultados, persistência e limpeza de histórico, e latência inicial. Testes Flutter e APK aguardam GitHub Actions.

## Alpha.22 — refinamento visual da pesquisa
- `lib/search_ui.dart`: campo arredondado com histórico e sugestões integrados, exclusão individual, grade de seis assuntos (3 colunas em telas normais, 2 em telas estreitas ou fonte ampliada), catálogo de 18 termos, referências alinhadas e indicador offline discreto.
- `lib/main.dart`: controle de foco, painel limitado à altura disponível, fechamento ao confirmar ou sair, filtro ativo destacado e resultados preservados. Histórico mantém a mesma chave local e não aparece fora do campo.
- `lib/study_library.dart`: sugestões de referências válidas pelos livros instalados e vocabulário local do índice para completar a última palavra (normalizado sem acentos), sem consulta remota. A primeira indexação continua síncrona e tem custo adicional de memória; sem benchmark em aparelho. Catálogo inicia pesquisa lexical, não semântica.
- `test/search_test.dart`: atualização do teste da tela inicial e três cenários adicionais de referência, completamento e foco/histórico. Sem alteração de dependências, SDK 36 ou workflow. Flutter analyze/test e compilação ainda dependem do GitHub Actions; validar aparência em aparelho, com teclado, fontes ampliadas e tema escuro.
