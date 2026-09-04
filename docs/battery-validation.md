# Validação de CPU do MenuMusic

## Medição de 4 de setembro de 2026

App instalado em `~/Applications/MenuMusic.app`, versão 0.1.0 (1), macOS 26.5.2.
O executável instalado e o build release atual têm UUID Mach-O
`D78E9D13-8E7D-355A-9256-8C2D150FB219`.

Com Spotify reproduzindo “Last Cup of Sorrow - 2016 Remaster”, sem janelas do
MenuMusic abertas, o PID 80514 consumiu 0,20 s de CPU em 60,0097 s de relógio.
Isso corresponde a **0,33% de um núcleo**, pelo delta de `ps -o time`.
A interface do Spotify mostrou reprodução antes e depois da janela medida.
Esta medição inclui uma coleta de `sample` de dois segundos.

O listener de `DistributedNotificationCenter` capturou
`com.spotify.client.PlaybackStateChanged` nos seguintes instantes UTC:

- 20:20:06, `Playing`, na faixa acima.
- 20:21:53, `Paused`, na mesma faixa.

O Spotify foi devolvido ao estado pausado. O mini player instalado mostrou
essa faixa, artista Faith No More, posição 3:47 de 4:17 e botão Play.
O histórico persistido continha 1777 entradas. A busca por “Last Cup of Sorrow”
exibiu as duas entradas correspondentes e voltou à lista ao limpar o filtro.

## Revisão adversarial e checks

O teste `livePollingContinuesUntilTheLastViewCloses` abre dois consumidores de
posição, fecha um e verifica que as consultas continuam. Ao fechar o segundo,
verifica que não ocorre nova consulta no intervalo de 1,2 s. O histórico continua
com uma entrada após os polls da mesma faixa.

`pollingUnchangedPlaybackDoesNotNotifyViews` verifica que snapshots idênticos não
notificam observadores do store. A leitura do diff conferiu que os comandos de
volume e seek não acumulam scripts com valores interpolados no cache, e que o
histórico continua observando sua própria lista e o feedback observa o store.

- `swift test`: 40 testes aprovados.
- `swift build -c release`: aprovado.
- `git diff --check`: aprovado.

## Limites

A medição acima cobre um intervalo de 60 segundos, uma faixa e nenhuma janela
aberta. Não mede autonomia de bateria, CPU com histórico aberto durante
reprodução, troca automática de faixa ou repetição da mesma faixa. A validação
do histórico aberto foi funcional e com reprodução pausada.

O Claude registrou anteriormente 3,2% antes e 0,1% depois com Spotify pausado.
Esses números pertencem à sessão anterior; não houve nova medição do build antigo
com Spotify tocando, portanto não há percentual de redução para esse cenário.
