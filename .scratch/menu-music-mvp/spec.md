# MenuMusic MVP — controlador nativo do Spotify na barra de menus

Status: ready-for-agent

## Problem Statement

Quem trabalha por longos períodos no Mac e usa o Spotify Desktop precisa interromper o fluxo para conferir a faixa, buscar um ponto da música, trocar de faixa ou ajustar o volume correto. O controle nativo do macOS separa reprodução e volume, enquanto alternativas mais completas introduzem custo, telemetria ou recursos que não são necessários.

O usuário precisa de um controlador pequeno, confiável e nativo que permaneça na barra de menus, mostre imediatamente o estado do Spotify e ofereça comandos diretos por clique, roda do mouse e gestos do trackpad. O aplicativo precisa distinguir o volume interno do Spotify do volume da saída padrão do Mac, degradar com clareza quando uma capacidade não está disponível e continuar discreto, local e sem conta própria.

## Solution

Entregar o MenuMusic como aplicativo acessório nativo para macOS 15 ou superior, construído com Swift 6, SwiftUI e AppKit. Um item persistente na barra de menus apresenta o estado e o título da faixa atual, abre um popover completo e também recebe comandos diretos de mouse e trackpad.

O popover reúne capa, título, artista, álbum, progresso com seek, controles de reprodução, volume do Spotify e volume da saída padrão do Mac. Um mini player flutuante reutiliza a mesma fonte de estado. A integração com o Spotify usa somente Apple Events locais; a integração de áudio usa Core Audio. O aplicativo não possui conta, backend, analytics ou acesso ao conteúdo de áudio.

O MVP privilegia feedback imediato e comportamento previsível: play/pause é otimista, seek permanece estável enquanto o Spotify confirma a nova posição, a roda física altera exatamente 1% do volume por evento, o trackpad mantém granularidade proporcional, e um HUD compacto confirma ajustes feitos diretamente na barra.

## User Stories

1. Como usuário do Spotify Desktop, quero ver na barra de menus qual música está tocando, para consultar a reprodução sem trocar de janela.
2. Como usuário, quero ver um símbolo diferente quando a reprodução está ativa ou pausada, para reconhecer o estado rapidamente.
3. Como usuário, quero que títulos longos sejam truncados de forma previsível na barra, para o controlador não ocupar espaço excessivo.
4. Como usuário, quero abrir e fechar o player com um clique primário no item da barra, para acessar detalhes com uma interação direta.
5. Como usuário, quero abrir um menu contextual com clique secundário, para acessar Spotify, mini player, ajustes e encerramento sem abrir o popover completo.
6. Como usuário de mouse, quero pausar ou retomar com o botão do meio sobre o item da barra, para controlar a reprodução sem abrir nenhuma superfície.
7. Como usuário de mouse com botões laterais, quero usar voltar para a faixa anterior, para manter a mesma memória muscular usada em outros ambientes desktop.
8. Como usuário de mouse com botões laterais, quero usar avançar para a próxima faixa, para pular uma música sem abrir o player.
9. Como usuário, quero que botões de mouse desconhecidos sejam ignorados, para evitar comandos acidentais.
10. Como usuário de roda física, quero que cada evento vertical altere o volume do Spotify em exatamente 1%, para ter controle fino mesmo com drivers de smooth scrolling.
11. Como usuário do LinearMouse ou ferramenta equivalente, quero que deltas artificiais grandes sejam limitados, para um único detente não alterar vários pontos percentuais.
12. Como usuário de trackpad, quero ajustar o volume do Spotify com rolagem vertical proporcional, para obter uma interação contínua e suave.
13. Como usuário de trackpad, quero que pequenos deslocamentos sejam acumulados antes de alterar o volume, para evitar oscilações por ruído do gesto.
14. Como usuário, quero que a rolagem horizontal seja separada da vertical, para não trocar de faixa enquanto ajusto volume.
15. Como usuário de trackpad, quero deslizar horizontalmente para ir à faixa anterior ou seguinte, para substituir os botões laterais ausentes no trackpad.
16. Como usuário, quero que um gesto horizontal dispare no máximo uma navegação, para uma única passada não pular várias faixas.
17. Como usuário, quero que a inércia posterior do trackpad seja ignorada, para o comando não continuar depois que meus dedos saírem da superfície.
18. Como usuário, quero ver um HUD de volume logo abaixo do item da barra, para confirmar o novo volume sem abrir o popover.
19. Como usuário, quero que o HUD mostre Spotify, ícone, barra e percentual, para não confundir o ajuste com o volume do sistema.
20. Como usuário, quero que o HUD atualize a cada incremento e desapareça sozinho, para receber feedback sem deixar uma janela persistente.
21. Como usuário, quero que o HUD feche antes da abertura do popover ou menu contextual, para não haver superfícies sobrepostas.
22. Como usuário, quero ver capa, título, artista e álbum no popover, para identificar a faixa com contexto suficiente.
23. Como usuário, quero um placeholder visual quando a capa não puder ser carregada, para o layout permanecer estável.
24. Como usuário, quero que somente URLs HTTPS de capa sejam aceitas, para evitar carregamentos inseguros.
25. Como usuário, quero ver posição atual e duração em formato legível, para compreender o progresso da faixa.
26. Como usuário, quero que durações inválidas sejam exibidas como zero, para a interface não mostrar valores corrompidos.
27. Como usuário, quero arrastar a barra de progresso e ver imediatamente o tempo pretendido, para escolher o ponto correto antes de confirmar.
28. Como usuário, quero que o aplicativo envie apenas um seek ao soltar o controle, para não sobrecarregar o Spotify durante o arraste.
29. Como usuário, quero que a posição escolhida permaneça estável enquanto o Spotify confirma o seek, para a barra não avançar, voltar ou acelerar visualmente.
30. Como usuário, quero usar anterior, play/pause e próxima no popover, para controlar a sessão pelos comandos convencionais.
31. Como usuário, quero feedback otimista ao pausar ou reproduzir, para a interface parecer imediata mesmo antes do próximo snapshot.
32. Como usuário, quero ajustar separadamente o volume interno do Spotify, para mudar apenas a música sem alterar outros sons do Mac.
33. Como usuário, quero ajustar separadamente o volume da saída padrão do Mac, para controlar o dispositivo quando o Core Audio permitir.
34. Como usuário de fones Bluetooth, quero que nome e volume do dispositivo sejam lidos corretamente, para o controle representar a saída realmente ativa.
35. Como usuário de saída digital ou dispositivo sem volume gravável, quero ver o controle desabilitado com explicação, para entender que o volume pertence ao dispositivo.
36. Como usuário, quero que os percentuais sejam normalizados entre 0% e 100%, para nenhum comando ultrapassar os limites do Spotify ou do sistema.
37. Como usuário, quero que valores numéricos localizados retornados pelo Spotify sejam interpretados corretamente, para progresso e volume funcionarem em diferentes regiões do macOS.
38. Como usuário, quero abrir o Spotify explicitamente pelo popover ou menu, para recuperar uma sessão fechada sem inicialização automática inesperada.
39. Como usuário, quero ver um estado específico quando o Spotify não estiver em execução, para saber por que os controles não funcionam.
40. Como usuário, quero ver um estado específico quando nada estiver tocando, para diferenciar sessão parada de aplicativo indisponível.
41. Como usuário, quero ver uma mensagem de erro transitório e uma ação de retry quando o Spotify não responder, para recuperar sem reiniciar o MenuMusic.
42. Como usuário, quero conceder Automação somente após clicar em Request Access, para compreender e controlar o momento da solicitação do macOS.
43. Como usuário que negou Automação anteriormente, quero abrir os ajustes corretos do sistema, para recuperar a permissão.
44. Como usuário, quero que comandos indisponíveis abram uma explicação em vez de falhar silenciosamente, para saber como corrigir o estado.
45. Como usuário, quero um mini player horizontal independente, para manter capa, faixa, progresso e controles visíveis fora da barra.
46. Como usuário, quero fechar o mini player sem encerrar o aplicativo, para alternar sua presença conforme a tarefa atual.
47. Como usuário, quero mover o mini player pelo fundo da janela, para posicioná-lo sem uma barra de título visualmente pesada.
48. Como usuário, quero abrir uma janela de ajustes pelo menu contextual, para consultar preferências e estado da permissão.
49. Como usuário, quero escolher e persistir um alvo de volume preferido, para preparar uma preferência consistente para comandos que adotem esse alvo.
50. Como usuário, quero que o MenuMusic funcione como aplicativo acessório sem ícone no Dock, para permanecer discreto.
51. Como usuário, quero que a posição do item seja reconhecida de forma estável pelo macOS, para ele não desaparecer ou reaparecer fora da área visível após relançamentos.
52. Como usuário, quero que o nome e a identidade do bundle permaneçam estáveis entre builds, para permissões e configuração da barra não serem recriadas a cada execução.
53. Como usuário, quero polling rápido durante reprodução e mais espaçado quando pausado ou indisponível, para equilibrar atualização e consumo de recursos.
54. Como usuário, quero que apenas uma operação de playback seja executada por vez, para comandos e snapshots não disputarem o estado.
55. Como usuário, quero que respostas antigas sejam descartadas após comandos novos, para uma leitura atrasada não sobrescrever uma ação recente.
56. Como usuário preocupado com privacidade, quero que metadados permaneçam no Mac e não sejam registrados, para meu histórico musical não ser coletado.
57. Como usuário preocupado com privacidade, quero que o aplicativo não possua conta, backend, telemetria, anúncios ou crash reporter remoto, para reduzir exposição de dados.
58. Como usuário, quero que a única comunicação de rede seja o carregamento HTTPS da capa fornecida pelo Spotify, para o comportamento externo permanecer mínimo e explícito.
59. Como desenvolvedor, quero gerar uma build Release assinada e instalada em um caminho estável, para testar a mesma identidade de aplicativo usada diariamente.
60. Como desenvolvedor, quero que a instalação encerre com segurança a versão anterior antes de substituí-la, para evitar duas instâncias e bundles parcialmente atualizados.
61. Como desenvolvedor, quero verificar a assinatura após a instalação, para detectar um pacote inválido antes do relançamento.
62. Como desenvolvedor, quero um host visual exclusivo de debug, para inspecionar e automatizar a SwiftUI em uma janela normal sem alterar o bundle de produção.
63. Como usuário de teclado, quero rótulos de acessibilidade e help nos controles principais, para compreender sua ação sem depender apenas do símbolo.
64. Como usuário, quero que o aplicativo use SF Symbols, materiais e tipografia do sistema, para a experiência ser coerente com o macOS sem copiar outro produto.

## Implementation Decisions

- O produto é um aplicativo nativo macOS 15+, em Swift 6, empacotado por Swift Package Manager e apresentado por SwiftUI com ciclo de vida e superfícies de sistema coordenados por AppKit.
- O aplicativo usa política de ativação acessória e `LSUIElement`, mantendo-se fora do Dock no uso normal.
- `PlaybackStore` é a única fonte observável de estado para item da barra, popover e mini player. Ele publica fase, snapshot de reprodução, áudio do sistema, permissão e erro.
- `PlaybackProvider` isola os detalhes do Spotify e expõe disponibilidade, snapshot, play/pause, anterior, próxima, seek e volume. A apresentação depende de capacidades explícitas, não de detalhes do AppleScript.
- `SpotifyPlaybackProvider` é um ator serial e usa Apple Events dirigidos pelo bundle identifier do Spotify. Não há Spotify Web API, OAuth, Spotify Connect ou leitura de APIs privadas.
- O snapshot normaliza duração, posição e volumes, aceita separador decimal localizado e valida capas como HTTPS antes de apresentá-las.
- O polling é adaptativo: aproximadamente 1 segundo durante reprodução, 3 segundos em pausa ou idle e 10 segundos quando o player está indisponível ou em erro.
- `PlaybackStore` impede comandos concorrentes, incrementa uma revisão a cada mutação e ignora snapshots antigos que não pertencem à revisão atual.
- Play/pause atualiza a fase otimisticamente e restaura o valor anterior se o comando falhar.
- Seek mantém uma posição de rascunho durante o arraste, envia um comando ao final e confirma o resultado com leituras curtas e limitadas. Uma faixa nova ou posição dentro de uma tolerância de 3 segundos encerra a confirmação.
- O item principal da barra usa um símbolo template e um título limitado a 28 caracteres, além de nome de autosave estável para integração com o gerenciador de itens do macOS.
- Uma view AppKit transparente sobre o botão do status item captura mouse e scroll sem depender de monitor global de eventos. Command-click continua disponível ao macOS para reorganização do item.
- O mapeamento de mouse é determinístico: primário abre o popover, secundário abre menu contextual, meio alterna play/pause, botão lateral anterior volta e botão lateral seguinte avança.
- Roda física e eventos sintetizados sem fase ativa geram exatamente um passo de 1%, independentemente da magnitude recebida. Isso protege contra aceleração e smooth scrolling de drivers como LinearMouse.
- Trackpad acumula deltas precisos e completa um passo de 1% a cada 10 pontos verticais. Restos são preservados dentro do gesto.
- Navegação horizontal exige 40 pontos acumulados, dispara uma única vez por gesto e possui cooldown adicional de 200 ms entre comandos.
- Eventos de momentum são ignorados. Mudança de fase, cancelamento ou intervalo de 250 ms reinicia os acumuladores.
- Ajustes de volume feitos na barra são acumulados otimisticamente e enviados ao Spotify após debounce de 100 ms, evitando uma chamada por fragmento de scroll.
- O HUD de volume é um popover AppKit independente, com conteúdo SwiftUI de 238 × 64 pontos, ancorado abaixo do item, atualizado imediatamente e fechado 1,2 segundo após o último ajuste.
- O popover principal possui largura de 360 pontos e conteúdo alvo de 460 pontos. Ele é transitório e reúne metadata, progresso, reprodução, dois volumes e ações secundárias.
- `SystemAudioService` usa somente propriedades públicas do Core Audio. Ele procura primeiro o elemento principal e depois canais de saída individuais, permitindo leitura e escrita em dispositivos que não expõem um volume master.
- O volume da saída padrão é a média dos canais legíveis; escrita aplica o mesmo escalar normalizado a todos os endereços graváveis.
- Dispositivos sem propriedade gravável não recebem fallback por tecla de mídia, driver, captura ou roteamento de áudio. A capacidade é refletida como indisponível.
- A infraestrutura de mute do sistema existe no serviço e no modelo de capacidades, mas o MVP documentado não promete um comando de mute exposto no popover atual.
- A preferência de alvo de volume é persistida em `UserDefaults`, assim como o estado conhecido da permissão de Automação. O scroll direto da barra permanece explicitamente dedicado ao Spotify neste MVP.
- O mini player reutiliza `PlaybackStore`, possui layout horizontal fixo de 320 pontos, janela sem título visual, movimento pelo fundo e fechamento não destrutivo.
- A janela de ajustes reutiliza a mesma store e apresenta o alvo preferido e o estado da permissão, sem criar uma segunda fonte de preferências.
- A permissão de Apple Events é solicitada apenas após ação explícita do usuário. Uma negativa oferece navegação para o painel de Automação do macOS.
- O bundle usa identificador e requisito de assinatura designado estáveis. Builds locais são assinadas ad hoc com entitlement de Apple Events.
- O instalador cria uma build Release, encerra a instância instalada, substitui o bundle em um caminho estável dentro da pasta Applications do usuário, valida a assinatura e relança uma nova instância.
- Um host de UI condicionado em compilação transforma o aplicativo em janela normal apenas para debug visual. A flag e a janela de teste não entram em builds normais ou Release.
- O aplicativo não coleta telemetria nem registra metadata. Preferências permanecem locais; a única requisição de rede é a capa HTTPS fornecida pelo Spotify.
- Strings atuais da interface permanecem em inglês. Localização e revisão abrangente de copy pertencem a uma frente posterior.

## Testing Decisions

- Testes devem afirmar comportamento observável e contratos de domínio; não devem reproduzir detalhes de SwiftUI, hierarquia de views ou linhas de AppleScript.
- A seam principal é `PlaybackStore` alimentada por um `PlaybackProvider` falso. Nela devem ser verificados transições de fase, exclusão de comandos concorrentes, atualização otimista, rollback, revisão de snapshots e confirmação de seek.
- A única seam auxiliar é o resolvedor/acumulador de `StatusBarInteraction`, pois eventos de mouse e trackpad possuem regras de domínio próprias antes de alcançar a store. Nela devem ser verificados botões, limites de 1%, acumulação precisa, direções e disparo único de swipe.
- Formatação de duração, parsing numérico localizado e capacidades explícitas continuam cobertos como contratos puros porque erros nesses pontos aparecem diretamente para o usuário.
- O serviço de áudio deve ser verificado por comportamento em dispositivos reais representativos: saída interna gravável, fone Bluetooth com canais graváveis e saída digital sem volume gravável. O resultado esperado é capacidade correta, nunca sucesso simulado.
- O provider do Spotify deve ser validado com o Spotify ausente, fechado, parado, pausado e reproduzindo, além de permissão autorizada, negada e player temporariamente sem resposta.
- O host visual debug é a seam para automação das superfícies SwiftUI. Ele deve validar hierarquia, estados vazios, labels, truncamento, sliders, controles e dimensões sem introduzir código de teste no bundle normal.
- A barra de menus exige um smoke manual/com Computer Use porque `LSUIElement` e `NSStatusItem` pertencem ao SystemUIServer. O smoke cobre visibilidade, clique primário/secundário, middle click, botões laterais, roda física, trackpad, swipe e posição dos popovers.
- Seek deve ser exercitado contra uma faixa em reprodução para provar que o thumb não oscila, retorna ou acelera depois de solto.
- Volume deve ser exercitado com mouse físico sob smooth scrolling e com trackpad: um evento físico altera 1%; gesto preciso altera em incrementos finos; volume do sistema não muda durante scroll sobre a barra.
- O fluxo de build deve validar debug, Release, assinatura do bundle instalado e relançamento a partir do caminho estável.
- A suíte usa Swift Testing e requer toolchain que inclua o módulo `Testing`. Command Line Tools capazes de compilar o produto, mas sem esse runtime, não contam como execução verde da suíte.
- Um bom teste deste MVP falha quando o usuário perceberia regressão e permanece estável após refactors internos; mocks de chamadas ou snapshots intermediários só são relevantes quando sustentam esse comportamento externo.

## Out of Scope

- Curtir ou remover músicas da biblioteca, seguir artistas, gerenciar biblioteca ou editar fila.
- Spotify Web API, OAuth, Spotify Connect ou armazenamento de credenciais de conta.
- Apple Music ou abstrações adicionais de múltiplos players no release atual.
- Integração com notch, Dynamic Island simulada ou overlays sobre a câmera.
- Atalhos globais configuráveis.
- Inicialização automática no login.
- Controles adjacentes configuráveis como itens independentes na barra.
- Modos configuráveis de título, capa e largura do status item.
- Mixer de volume por aplicativo, driver de áudio, captura, equalização ou roteamento.
- Controle de navegadores, YouTube, Tidal ou players genéricos.
- Letras, podcasts enriquecidos, busca, playlists e histórico.
- Sincronização em nuvem, conta própria, analytics, publicidade ou telemetria.
- Mac App Store, notarização, GitHub Releases, Homebrew Cask e automação completa de release.
- Always on top, persistência de posição por monitor e recuperação multitelas do mini player.
- Temas, plugins, editor visual de layout ou cópia pixel a pixel de produtos de referência.
- A frente de refinamento visual e de UX posterior a este baseline; ela deve receber spec própria e preservar os contratos funcionais descritos aqui.

## Further Notes

- Esta spec consolida retrospectivamente o MVP produzido na conversa e no histórico local. Ela serve como baseline funcional antes da próxima frente de design.
- O repositório não possui remote nem issue tracker externo configurado; por isso a publicação usa a convenção de tracker Markdown local fornecida pelo pacote de skills.
- O MVP está atualmente na versão de bundle 0.1.0 e requer macOS 15 ou superior.
- O produto compila com o Command Line Tools atual, mas a execução dos testes permanece bloqueada nesse ambiente pela ausência do módulo Swift Testing. O bloqueio é de toolchain, não um resultado de teste do produto.
- O comportamento de like foi deliberadamente mantido fora do escopo após confirmar que a automação local do Spotify não oferece um contrato confiável de leitura e escrita; a solução correta aumentaria o escopo para OAuth/Web API.
- O nome MenuMusic continua sendo a identidade técnica usada pelo bundle e pela UI do MVP.
