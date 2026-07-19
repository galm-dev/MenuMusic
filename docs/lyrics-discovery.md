# Descoberta: letras no MenuMusic

**Data da verificacao:** 19 de julho de 2026

**Escopo:** letras sincronizadas e nao sincronizadas para a faixa reproduzida no Spotify Desktop

**Status:** decisao de produto; nenhuma implementacao realizada

## Decisao

**NO-GO para incluir letras obtidas pela rede no MVP.** Nenhuma opcao pesquisada combina hoje acesso publico, letras completas, licenca clara para redistribuicao em um app macOS open source e caminho comercial futuro sem contrato adicional.

- Spotify e Apple Music nao expoem o texto das letras em suas APIs publicas.
- Musixmatch e tecnicamente adequado, mas exige API key, regras de exibicao e tracking, restricoes territoriais e aprovacao escrita/contrato para uso comercial.
- LRCLIB e tecnicamente simples e gratuito, mas a licenca MIT publicada cobre o software do servidor. Nao foi encontrada, nas fontes oficiais consultadas, uma licenca para redistribuir as letras retornadas pelo servico.

O unico recorte recomendado para o MVP, caso letras voltem a ser prioridade, e **suporte a arquivos `.lrc` ou texto fornecidos localmente pelo proprio usuario**, sem download, catalogo ou cache de letras de terceiros pelo MenuMusic. Isso reduz o risco de distribuicao de conteudo, mas ainda exige UX que deixe claro que o usuario e responsavel pelo arquivo importado.

Esta nota e uma avaliacao tecnica de produto baseada nos termos publicados; nao substitui parecer juridico.

## Resumo comparativo

| Fonte | Letras simples | Letras sincronizadas | Autenticacao/acesso | Custo publicado | Licenca adequada ao MVP distribuido | Veredito |
| --- | --- | --- | --- | --- | --- | --- |
| Spotify Web API/SDK | Nao | Nao | OAuth; Development Mode limitado | Sem preco por chamada | Nao ha conteudo de letras disponivel | **NO-GO** |
| Apple Music/MusicKit | Nao; somente `hasLyrics` | Nao | Apple Developer + MusicKit + autorizacao do usuario quando aplicavel | Apple Developer Program: US$ 99/ano | Uso vinculado a experiencia Apple Music; inadequado como backend para Spotify | **NO-GO** |
| Musixmatch Pro API | Sim | Sim, inclusive LRC/DFXP e rich sync | API key; acesso para developers selecionados/parceiros; revisao pode ser exigida | Planos publicados e solucao customizada; comercial exige acordo | Possivel somente dentro dos termos/plano aprovados | **HOLD ate proposta comercial escrita** |
| LRCLIB | Sim | Sim, em LRC | Leitura sem conta/API key; User-Agent recomendado | Gratuito | Licenca do codigo nao resolve direitos das letras | **NO-GO para distribuicao** |

## 1. Spotify Web API e SDKs

### Disponibilidade

A referencia publica do [Spotify Web API](https://developer.spotify.com/documentation/web-api/reference) nao possui endpoint de letras, e a referencia do [Web Playback SDK](https://developer.spotify.com/documentation/web-playback-sdk/reference) cobre estado, metadados e controles de reproducao, mas nao texto ou timecodes de letras. Nos objetos de faixa, `explicit` indica apenas se a faixa tem conteudo explicito; nao contem a letra.

O proprio Spotify informa aos artistas que as letras exibidas no produto sao fornecidas pelo Musixmatch e, no Japao, pelo PetitLyrics. Essa integracao do produto Spotify nao concede uma sublicenca ao MenuMusic: [Gerenciamento de letras no Spotify](https://support.spotify.com/br-pt/artists/article/managing-your-lyrics-on-spotify/).

### Autenticacao e acesso

- Um app desktop sem segredo de cliente deve usar Authorization Code com PKCE: [Spotify Authorization Code with PKCE](https://developer.spotify.com/documentation/web-api/tutorials/code-pkce-flow).
- Em Development Mode, apps novos exigem Spotify Premium para o dono, ficam limitados a um Client ID e ate cinco usuarios: [mudancas de fevereiro de 2026](https://developer.spotify.com/documentation/web-api/tutorials/february-2026-migration-guide).
- Nao ha preco por chamada publicado; ha limites de taxa e eventual processo de quota ampliada: [rate limits](https://developer.spotify.com/documentation/web-api/concepts/rate-limits).

Esses requisitos seriam relevantes para recursos como Like, mas nao liberam letras.

### Licenca, cache e distribuicao

Os [Spotify Developer Terms](https://developer.spotify.com/terms) e a [Developer Policy](https://developer.spotify.com/policy) regem conteudo, armazenamento, atribuicao, uso comercial e encerramento. Como nenhuma API publica entrega letras, nao existe permissao documentada para o MenuMusic obter ou persistir esse conteudo. Endpoints internos, scraping ou engenharia reversa nao sao uma alternativa aceitavel.

O codigo do MenuMusic pode continuar open source, mas Client ID, tokens e outros segredos nao podem ser incorporados ao repositorio. Alem disso, uma build publica dependente apenas de Development Mode nao escala alem do limite publicado de usuarios.

### Veredito

**NO-GO.** Usar Spotify apenas para identificar/controlar a faixa; nao usar interfaces privadas de letras.

## 2. Apple Music e MusicKit

### Disponibilidade

Os modelos publicos de [MusicKit `Song`](https://developer.apple.com/documentation/musickit/song) e [Apple Music API `Songs.Attributes`](https://developer.apple.com/documentation/applemusicapi/songs/attributes-data.dictionary) expoem `hasLyrics`, um booleano de disponibilidade, mas nao o texto nem marcas de tempo. O [modelo `Song` do Apple Music Feed](https://developer.apple.com/documentation/applemusicfeed/song) tambem nao fornece letras.

Logo, MusicKit nao e uma fonte publica de letras simples ou sincronizadas.

### Autenticacao e custo

- A integracao requer identificador/capability MusicKit e credenciais do Apple Developer; o MusicKit para Swift pode usar [geracao automatica de token](https://developer.apple.com/documentation/musickit/using-automatic-token-generation-for-apple-music-api).
- Dados pessoais e operacoes do usuario dependem de autorizacao e Music User Token: [User authentication for MusicKit](https://developer.apple.com/documentation/applemusicapi/user-authentication-for-musickit).
- O [Apple Developer Program](https://developer.apple.com/programs/enroll/) publica taxa anual de US$ 99, sujeita a variacao regional.

### Licenca, cache e distribuicao

O [Apple Developer Program License Agreement, secao 3.3.6(D)](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/) limita MusicKit a facilitar o acesso ao Apple Music e proibe usos como baixar, modificar ou sincronizar conteudo com outro conteudo fora das permissoes aplicaveis. Usar metadados/conteudo Apple Music como backend para enriquecer uma faixa tocando no Spotify nao e um encaixe seguro nesse proposito.

As [App Review Guidelines, secao 4.5.2](https://developer.apple.com/app-store/review/guidelines/#apple-sites-and-services) e as [Apple Music Identity Guidelines](https://marketing.services.apple/apple-music-identity-guidelines) adicionam requisitos de uso e apresentacao do servico Apple.

Nao ha permissao relevante de cache de letras porque o conteudo nao e entregue pelas APIs publicas.

### Veredito

**NO-GO.** Nao adicionar Apple Music somente para tentar obter letras de uma reproducao do Spotify.

## 3. Musixmatch Pro API

### Disponibilidade

A API oficial oferece:

- letras nao sincronizadas por [`track.lyrics.get`](https://docs.musixmatch.com/api-reference/lyrics-catalog/track-lyrics-get) e [`matcher.lyrics.get`](https://docs.musixmatch.com/api-reference/lyrics-catalog/matcher-lyrics-get);
- sincronizacao por [`track.subtitle.get`](https://docs.musixmatch.com/api-reference/lyrics-catalog/track-subtitle-get) e [`matcher.subtitle.get`](https://docs.musixmatch.com/api-reference/lyrics-catalog/matcher-subtitle-get), com saida LRC ou DFXP;
- sincronizacao por caractere e vozes concorrentes por [`track.richsync.get`](https://docs.musixmatch.com/api-reference/lyrics-catalog/track-richsync-get).

O catalogo aceita Spotify ID em `track.get`, alem de ISRC e IDs proprios, mas a [guia de implementacao](https://docs.musixmatch.com/implementation-guidelines) recomenda ISRC para o melhor match e fallback por artista/titulo. Para o MenuMusic, isso implicaria obter um identificador confiavel da faixa ou tolerar falsos matches em versoes ao vivo, remasters e faixas com nomes iguais.

### Autenticacao, acesso e custo

- A [introducao oficial](https://docs.musixmatch.com/getting-started) diz que a API esta disponivel a parceiros selecionados e developers individuais.
- A maioria das chamadas exige uma API key secreta enviada como `apikey`.
- A pagina oficial direciona quem quer exibir letras aos [planos da API](https://www.musixmatch.com/pro/api/pricing) ou a uma solucao customizada.
- Os termos publicados sao para uso nao comercial; uso comercial ou monetizacao exige aprovacao previa escrita da Musixmatch: [API Terms, clausulas 1.1 e 2.2.1](https://about.musixmatch.com/apiterms).

Nao registrar um preco fixo nesta decisao e intencional: o plano aplicavel, o volume e os direitos de exibicao precisam constar em proposta/contrato valido para o produto.

### Exibicao, atribuicao e tracking

A integracao deve, segundo a [checklist de producao](https://docs.musixmatch.com/checklist):

- mostrar `lyrics_copyright`;
- respeitar restricoes por pais/faixa/artista;
- contar visualizacoes pelo mecanismo de tracking;
- exibir a marca “Lyrics powered by Musixmatch” com link para o `backlink_url`.

A [documentacao de tracking](https://docs.musixmatch.com/lyrics-views-tracking) exige tracking de uso/visualizacao. Pela API, a aplicacao deve carregar o `script_tracking_url` ou o `pixel_tracking_url` retornado; via feed, deve fornecer relatorio mensal.

A [documentacao de restricoes](https://docs.musixmatch.com/content-restrictions) deixa claro que certas letras podem ser bloqueadas mundialmente ou por territorio e que, nesses casos, o corpo nao e retornado.

### Cache, armazenamento e open source

Os [API Terms](https://about.musixmatch.com/apiterms) permitem acessar, armazenar e usar dados apenas em conformidade com a lei e com os termos; nao concedem uma licenca geral de redistribuicao ou sublicenciamento. Ao encerrar o contrato, todos os dados obtidos da API devem ser apagados (clausula 7.2.1).

Portanto:

- cache so deve existir se o plano/contrato definir duracao, finalidade, territorio e delecao;
- a API key nao pode ser distribuida no codigo-fonte ou dentro de uma build facilmente extraivel;
- abrir o codigo do cliente e possivel, mas nao torna abertas as letras nem transfere a licenca do catalogo aos usuarios;
- uma distribuicao comercial requer aprovacao escrita e possivelmente backend proprio para proteger credenciais, aplicar entitlement e cumprir tracking.

### Veredito

**HOLD, tecnicamente viavel.** E a unica opcao pesquisada com catalogo licenciado e APIs adequadas, mas nao deve entrar no MVP antes de proposta escrita que cubra explicitamente app desktop, reproducao Spotify, Brasil e demais territorios pretendidos, sincronizacao, cache local, open source e eventual comercializacao.

## 4. LRCLIB

### Disponibilidade e acesso

A [documentacao oficial](https://lrclib.net/docs) fornece:

- `GET /api/get` por titulo, artista, album e duracao;
- `GET /api/get-cached`, que consulta apenas o banco interno;
- `GET /api/search`;
- campos `plainLyrics` e `syncedLyrics`.

A leitura e publica, sem registro, API key ou rate limit documentado. O projeto recomenda enviar um `User-Agent` com nome, versao e homepage do app. A propria pagina chama a API de beta e avisa que pode haver breaking changes.

`/api/get` pode consultar fontes externas quando nao encontra a faixa no banco interno; `/api/get-cached` evita esse comportamento. A duracao e parte critica do match, com tolerancia documentada de aproximadamente dois segundos.

O [repositorio oficial](https://github.com/tranxuanthang/lrclib) descreve o servico como gratuito e disponibiliza o servidor para self-hosting.

### Licenca, cache e distribuicao

A [licenca MIT do repositorio](https://github.com/tranxuanthang/lrclib/blob/main/LICENSE) autoriza usar, modificar e distribuir o **software**. Ela nao declara que os titulares das composicoes concederam direitos sobre o texto das letras armazenadas ou retornadas.

Nas fontes oficiais consultadas, nao foi encontrada uma licenca de conteudo separada, politica de atribuicao aos titulares, matriz territorial, procedimento de takedown voltado a clientes da API ou permissao para redistribuicao comercial das letras. “Gratis para usar a API” nao equivale a “conteudo licenciado para redistribuir”.

Consequencias:

- cache local ou dumps ampliam a copia de obras sem uma licenca de conteudo demonstrada;
- self-hosting resolve disponibilidade, mas nao resolve direitos autorais;
- o fato de o MenuMusic ser gratuito/open source nao elimina o risco de exibicao e distribuicao;
- consultar fontes externas por `/api/get` adiciona risco de proveniencia; se houver um experimento exclusivamente local, prefira `/api/get-cached`, sem afirmar que isso resolve a licenca.

### Veredito

**NO-GO para feature distribuida.** Reavaliar somente se LRCLIB publicar uma licenca de conteudo aplicavel ou se houver autorizacao juridica independente e documentada.

## Gates para reabrir a feature

A implementacao de um provedor remoto so deve comecar quando houver evidencia escrita para todos os itens abaixo:

1. direito de exibir texto completo e, se desejado, sincronizacao temporal;
2. cobertura de app desktop macOS que acompanha reproducao no Spotify;
3. territorios atendidos e comportamento obrigatorio para takedown/restricao;
4. atribuicao, copyright e tracking compativeis com a UI do mini player;
5. politica explicita de cache, prazo e delecao;
6. distribuicao open source sem expor credenciais;
7. permissao para versao gratuita e para monetizacao futura;
8. custo e limites de chamadas sustentaveis;
9. mecanismo de match que diferencie remaster, live, cover e versoes com duracoes proximas;
10. fallback claro quando a letra estiver ausente ou bloqueada.

## Proximo passo recomendado

Nao consumir tempo de engenharia com uma integracao de rede agora. Se letras forem essenciais para validar a UX, prototipar somente uma aba de letras com arquivo `.lrc` escolhido pelo usuario, armazenando no MenuMusic apenas o bookmark/permissao ao arquivo e o mapeamento local para a faixa. Antes de transformar isso em feature publica, revisar o fluxo de importacao e a linguagem de responsabilidade com aconselhamento juridico.
