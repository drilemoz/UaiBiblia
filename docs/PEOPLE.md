# Personagens e genealogias — alpha.23

## Uso
- Início > Explore a Bíblia > Personagens e genealogias: oito grupos, lista de todos e pesquisa por nome ou grafia alternativa, sem acentos.
- Buscar: a correspondência no catálogo aparece em cartão próprio, independente dos filtros de versículos. O catálogo usa a tradução de leitura atual, não a tradução temporária do filtro.
- Cada ficha mostra resumo, outros nomes, relações e referências clicáveis. As referências abrem o leitor se disponíveis. Gemini é opcional e recebe apenas a passagem principal selecionada, usando o fluxo de explicação existente; não gera nem altera relações.
- A árvore mostra até três níveis por vez: pais do foco, foco e outros pais dos filhos, filhos. Arraste e amplie com dois dedos; centralize pelo botão na barra superior. Toque em um nó para acessar sua ficha e abrir outra árvore. Uniões e parentescos sem relação parental ficam na ficha. Linhas contínuas representam relações parentais registradas; a linha tracejada distingue José como pai no contexto familiar, não biológico.
- Mateus 1:1–17 e Lucas 3:23–38 são apresentados em telas separadas, lendo os versículos da tradução instalada, sem fundir nem criar parentescos hipotéticos.

## Dados e limites
`lib/study/people.dart` contém uma seleção editorial inicial de 104 personagens, 143 vínculos e oito grupos, com referências `PassageRef` (código USFM, capítulo e número). Não é uma genealogia completa; as referências indicam a passagem de partida para leitura em contexto, não necessariamente todo o intervalo. Grafias alternativas são auxiliares de busca, não identificações adicionais. Homônimos têm IDs distintos quando incluídos. Não há datas inferidas. Relações não registradas não implicam que não existam. Os relatos completos de Jesus são exibidos como texto bíblico navegável, não como um único gráfico nem como uma sequência de pais biológicos.

## Validação
O módulo não exige novas dependências, banco remoto ou chaves. `test/people_test.dart` cobre integridade, aliases, Abraão, José, rotas, visualizador e separação dos relatos. Executar `flutter analyze --no-fatal-infos` e `flutter test` no workflow existente. Validar zoom, contraste, fontes grandes e navegação em aparelho. Os testes Dart/Flutter não foram executados no ambiente de edição por ausência do SDK.
