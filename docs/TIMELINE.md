# Cronologia bíblica e áreas de sistema

A cronologia fica em Início > Explore a Bíblia. Possui 36 acontecimentos selecionados, em oito períodos narrativos. A busca normaliza acentos e consulta título, descrição, período e nomes dos personagens vinculados. Os filtros de testamento e período podem ser combinados. Cada ficha apresenta a referência na tradução instalada e o texto, quando o versículo exato existe; caso contrário, a ação de abrir fica desabilitada. Personagens vinculados abrem as fichas e árvores existentes. O botão de leitura devolve a referência ao leitor principal, mantendo a tradução ativa.

O catálogo é parcial, offline, sem datas absolutas e sem afirmação de historicidade ou harmonização de relatos. Os textos são resumos editoriais; as referências indicam o início ou um ponto representativo do acontecimento. O catálogo de personagens ainda não contém todos os nomes citados nos eventos.

## Android

`SystemWindow` envolve o Navigator em `SafeArea` dentro de `MaterialApp.builder`. O padding é consumido no ancestral, evitando duplicação em telas que já usam SafeArea. O `viewInsets` do teclado continua disponível aos descendentes. O fundo segue o tema e o estilo das barras usa contraste de ícones. Não altera o target SDK ou usa opt-out de edge-to-edge.

Validação em aparelho necessária: navegação por três botões e gestos, rotação, recortes laterais, teclado, diálogos, painéis inferiores, leitor, genealogia de Lucas, descendentes de Noé, temas claro e escuro. Testes de widget simulam margens de sistema e teclado; não substituem o teste Android real.
