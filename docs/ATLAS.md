# Atlas bíblico

Acesse Início > Explore a Bíblia > Atlas bíblico. O módulo não requer rede, chave de IA ou permissões de localização.

- **Locais:** 34 fichas, com busca sem distinção de acentos e filtros de categoria. Nomes alternativos e vínculos com personagens e acontecimentos são pesquisáveis.
- **Mapa:** 25 pontos aproximados, filtro por região, zoom, restauração e lista numerada. Marcadores próximos podem se sobrepor; a lista permite acessar todos. A projeção é esquemática, em graus de longitude e latitude, não serve para navegação ou cálculo de distâncias. Regiões extensas e identificações incertas não recebem pontos.
- **Viagens:** seis sequências de passagens, com 25 etapas ao todo. A sequência não é um traçado histórico comprovado.
- **Fichas:** referências abertas na tradução instalada, com botão desabilitado quando indisponíveis. Os vínculos com personagens e cronologia funcionam em ambas as direções; a abertura de uma passagem encerra as rotas de estudo e volta ao leitor.

## Dados e limites

Catálogo editorial inicial baseado nas passagens citadas em cada registro. A identificação e as coordenadas aproximadas dos locais não foram submetidas a uma revisão histórico-arqueológica independente. As referências são independentes de tradução; o texto vem da Bíblia instalada. Não há citações de textos bíblicos incorporadas no catálogo além de resumos próprios.

Contorno moderno simplificado derivado de Natural Earth 1:110m (https://www.naturalearthdata.com/about/terms-of-use/), domínio público, a partir do shapefile local naturalearth_lowres. Polígonos de países dissolvidos para eliminar fronteiras, recortados para a área ampla de estudo e simplificados. Não representa fronteiras antigas, modernas, ou costas da época bíblica.

## Verificação

Cinco testes Flutter cobrem integridade, pesquisa, retorno ao leitor, abas e integração com cronologia. Executar `flutter analyze --no-fatal-infos` e `flutter test` no CI; verificar o mapa em telas estreitas e Android 16, com fontes ampliadas, tema escuro e navegação de três botões. O SDK Flutter não estava disponível no ambiente de edição.
