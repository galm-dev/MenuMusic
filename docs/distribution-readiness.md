# Prontidão para distribuição externa do MenuMusic

**Data da verificação:** 19 de julho de 2026

**Escopo:** distribuição direta fora da Mac App Store, com Developer ID, Hardened Runtime, notarização/Gatekeeper e atualizações futuras via Sparkle 2

**Status:** **BLOCKED para distribuição pública**; nenhuma mudança de produto ou pipeline foi implementada nesta investigação

## Conclusão

O MenuMusic ainda não produz um artefato distribuível sob as políticas padrão do macOS. O bloqueador imediato não é Sparkle: é estabelecer uma cadeia reproduzível que gere um app assinado com **Developer ID Application**, Hardened Runtime e timestamp seguro, aceite pela notarização da Apple, com ticket anexado e aprovado pelo Gatekeeper. A Apple exige esses elementos para software moderno distribuído com Developer ID fora da Mac App Store; assinatura ad hoc e Apple Development não servem para notarização ([Apple: notarizing macOS software](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)).

Sparkle deve entrar somente depois desse baseline. Sua documentação recomenda distribuir o app via Archive/Export com Developer ID para que os helpers sejam assinados corretamente, assinar os arquivos de atualização com EdDSA, servir o appcast e os downloads por HTTPS e testar uma atualização real entre duas builds assinadas/notarizadas ([Sparkle: basic setup and distribution](https://sparkle-project.org/documentation/)). No empacotamento manual atual, integrar o framework antes de redesenhar a assinatura criaria helpers aninhados que o script existente não sabe assinar com segurança.

## Estado local confirmado

Esta seção registra somente evidências observadas no repositório e nesta máquina em 19 de julho de 2026. Ela não confirma o estado da conta Apple Developer nem de credenciais remotas.

| Área | Evidência local | Consequência |
| --- | --- | --- |
| Projeto | O app é um executável SwiftPM sem `.xcodeproj`/`.xcworkspace`; [`Package.swift`](../Package.swift) não declara dependências externas. | Não há Sparkle nem fluxo nativo de Archive/Export do Xcode. |
| Bundle | [`SupportingFiles/Info.plist`](../SupportingFiles/Info.plist) fixa `CFBundleIdentifier=dev.marcusmartins.MenuMusic.MVP`, versão `0.1.0`, build `1` e mínimo macOS 15. | A identidade e a política de incremento de build precisam ser estabilizadas antes do primeiro release. Sparkle usa `CFBundleVersion` para ordenar atualizações ([Sparkle: appcast setup](https://sparkle-project.org/documentation/#publish-your-appcast)). |
| Build | [`scripts/build-app.sh`](../scripts/build-app.sh) monta o `.app` manualmente e usa `MENUMUSIC_CODESIGN_IDENTITY`, com `-` (ad hoc) por padrão. | A build local padrão não é candidata a notarização. |
| Opções de assinatura | O script usa `codesign --deep`, mas não usa `--options runtime` nem `--timestamp`. | O app atual não habilita Hardened Runtime nem garante timestamp seguro. Para assinatura manual Developer ID, a Apple orienta `-o runtime` no executável principal e `--timestamp` ([Apple: creating distribution-signed code](https://developer.apple.com/documentation/xcode/creating-distribution-signed-code-for-the-mac)). |
| Entitlements | [`SupportingFiles/MenuMusic.entitlements`](../SupportingFiles/MenuMusic.entitlements) é um plist válido e contém somente `com.apple.security.automation.apple-events`; não habilita App Sandbox nem `get-task-allow`. | Não há bloqueador documental óbvio no arquivo, mas Apple Events, OAuth callback, Keychain, App Intents e Launch at Login ainda precisam de smoke test sob Hardened Runtime. App Sandbox não é pré-requisito para distribuição direta. |
| Artefato atual | `dist/MenuMusic.app` tem bundle ID `dev.marcusmartins.MenuMusic.MVP`, é arm64, e `codesign -dvv` mostra assinatura **Apple Development**, Team ID e `flags=0x0(none)`. | O artefato é válido para desenvolvimento local, mas não tem Hardened Runtime nem identidade Developer ID e não deve ser publicado. |
| Validação atual | Fora do sandbox do agente, `codesign --verify --deep --strict` confirmou que o app é válido no disco e satisfaz seu requisito designado; `spctl --assess --type execute` o rejeitou com origem Apple Development. | Integridade da assinatura local e aceitação pelo Gatekeeper são gates diferentes. A build atual passa o primeiro e falha o segundo, como esperado para uma assinatura de desenvolvimento ([Apple: resolving common notarization issues](https://developer.apple.com/documentation/security/resolving-common-notarization-issues)). |
| Identidades locais | Fora do sandbox do agente, `security find-identity -v -p codesigning` retornou duas identidades válidas: uma identidade local de desenvolvimento e uma **Apple Development**. Nenhuma é **Developer ID Application**. | A máquina consegue reproduzir a build de desenvolvimento, mas ainda não possui a identidade exigida para distribuição externa. Isso não prova que a conta Apple não possua ou não possa emitir o certificado. |
| Ferramentas | Xcode 26.6 está selecionado; `notarytool` 1.1.2 e `stapler` estão instalados. | O toolchain local suporta o fluxo moderno; `altool` não deve ser usado porque o serviço deixou de aceitá-lo em 1º de novembro de 2023 ([Apple: customizing notarization](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow)). |
| Sparkle | Não há dependência Sparkle, `Sparkle.framework`, updater, `SUFeedURL`, `SUPublicEDKey`, appcast, chave EdDSA ou job de publicação. | Atualização automática ainda não existe; não há estado parcial para preservar ou migrar. |
| CI | [`.github/workflows/ci.yml`](../.github/workflows/ci.yml) executa apenas `swift test` e `swift build -c release`. | CI não monta `.app`, assina, empacota, notariza, valida Gatekeeper nem publica release. |
| Formato/compatibilidade | O artefato atual é arm64 e o app exige macOS 15. | Isso pode ser uma decisão válida, mas deve ser declarado antes da distribuição; se Intel estiver no escopo, o pipeline terá de produzir e testar binário universal. |

## Pré-requisitos oficiais

### 1. Developer ID e Gatekeeper

- Para um app baixado fora da Mac App Store, é necessário assinar o bundle com **Developer ID Application**. **Developer ID Installer** só é necessário se o produto for distribuído como instalador `.pkg`; ele não é requisito para um `.app` em DMG ou ZIP. A Apple distingue explicitamente os dois certificados e informa que a criação no portal exige o papel Account Holder; certificados gerenciados na nuvem também podem ser disponibilizados a admins com a permissão correspondente ([Apple: Developer ID certificates](https://developer.apple.com/help/account/certificates/create-developer-id-certificates)).
- O certificado precisa estar acompanhado de sua chave privada no Keychain da máquina de release. Ter apenas o arquivo `.cer` ou um Team ID não basta para assinar.
- Gatekeeper verifica se software externo veio de um desenvolvedor identificado, foi notarizado e não foi alterado, além de pedir confirmação na primeira abertura ([Apple Platform Security: Gatekeeper](https://support.apple.com/guide/security/gatekeeper-and-runtime-protection-in-macos-sec5599b66df/web)). Portanto, `codesign --verify` sozinho não representa a experiência do usuário que baixou o app.
- A identidade final do bundle deve ser decidida antes do primeiro release. O identificador atual termina em `.MVP` e também aparece no requisito designado do script e no serviço de Keychain do Spotify; trocá-lo depois exige uma migração explícita de estado e uma nova análise da continuidade de updates.

### 2. Hardened Runtime, timestamp e notarização

A preparação aceita pelo notary service requer todos os executáveis assinados corretamente com Developer ID, Hardened Runtime, timestamp seguro, ausência de `com.apple.security.get-task-allow=true` e entitlements XML bem formados ([Apple: notarizing macOS software](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)). Para o fluxo manual do MenuMusic, isso implica:

1. assinar código aninhado do nível mais interno para o externo, cada item com a identidade e entitlements corretos;
2. assinar o executável/app principal com `--options runtime`, `--timestamp` e os entitlements do MenuMusic;
3. validar o bundle com `codesign -vvv --deep --strict` antes de enviar;
4. criar um contêiner aceito — DMG UDIF, pacote flat assinado ou ZIP — e enviar com `xcrun notarytool submit ... --wait`;
5. sempre ler o log da submissão, inclusive em caso de `Accepted`, porque ele pode conter warnings ([Apple: customizing notarization](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow));
6. anexar o ticket com `stapler` e validar o resultado; ZIP pode ser enviado para notarização, mas não recebe ticket diretamente — nesse caso é preciso anexar o ticket ao `.app` e gerar o ZIP final novamente ([Apple: customizing notarization](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow#Staple-the-ticket-to-your-distribution));
7. testar o arquivo efetivamente baixado em outro Mac ou usuário limpo. A Apple recomenda testar o produto a partir do DMG/ZIP/PKG final e observa que anexar o ticket evita dependência de rede do Gatekeeper ([Apple: packaging Mac software](https://developer.apple.com/documentation/xcode/packaging-mac-software-for-distribution)).

O caminho padrão recomendado aqui é **DMG assinado e notarizado**, contendo apenas o app e um link para `/Applications`. É também o formato recomendado pelo Sparkle para distribuição web ([Sparkle: distributing your app](https://sparkle-project.org/documentation/#distributing-your-app)). Um `.pkg` adicionaria certificado, autorização e complexidade sem necessidade demonstrada para este app.

As credenciais do notary service devem ficar no Keychain ou em um cofre de CI. A Apple documenta `notarytool store-credentials` para evitar senha em texto puro; também é possível usar credenciais App Store Connect apropriadas ([Apple: customizing notarization](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow#Upload-your-app-to-the-notarization-service)). Nenhum certificado, chave privada, senha específica de app ou chave de API deve entrar no repositório ou nos logs.

### 3. Sparkle 2

Em 19 de julho de 2026, a release estável mais recente observada foi **Sparkle 2.9.2** ([release oficial](https://github.com/sparkle-project/Sparkle/releases/tag/2.9.2)). A integração deve fixar uma faixa 2.x revisada e registrar a resolução da dependência; não deve acompanhar `main` nem uma nightly.

Os requisitos mínimos para o MenuMusic são:

- incorporar e linkar `Sparkle.framework`, preservar seus symlinks e permissões e manter o framework em `Contents/Frameworks` com um `rpath` válido. Como o projeto usa um build system externo ao Xcode, essas responsabilidades são explícitas ([Sparkle: programmatic setup](https://sparkle-project.org/documentation/programmatic-setup/#create-an-updater-in-swiftui));
- criar um `SPUStandardUpdaterController` com ciclo de vida estável e oferecer inicialmente apenas “Check for Updates…”, seguindo o exemplo SwiftUI oficial ([Sparkle: programmatic setup](https://sparkle-project.org/documentation/programmatic-setup/#create-an-updater-in-swiftui));
- hospedar appcast e downloads em HTTPS, respeitando App Transport Security ([Sparkle: security concerns](https://sparkle-project.org/documentation/#segue-for-security-concerns));
- gerar uma chave EdDSA uma única vez com `generate_keys`, manter a chave privada fora do repositório (por padrão no Keychain), guardar backup seguro e incluir somente a chave pública em `SUPublicEDKey` ([Sparkle: EdDSA signatures](https://sparkle-project.org/documentation/#eddsa-ed25519-signatures));
- configurar `SUFeedURL` e `SUPublicEDKey` no `Info.plist`, além de manter `CFBundleVersion` monotônico ([Sparkle: publish your appcast](https://sparkle-project.org/documentation/#publish-your-appcast));
- executar `generate_appcast` sobre os artefatos finais. A ferramenta gera no enclosure a assinatura EdDSA do arquivo e seu tamanho; assinar o archive de atualização é distinto da assinatura Developer ID/notarização do app e ambos devem existir ([Sparkle: publishing an update](https://sparkle-project.org/documentation/publishing/#secure-your-update));
- garantir que os helpers aninhados estejam corretamente assinados com Hardened Runtime. O Sparkle recomenda Archive/Export do Xcode porque esse fluxo reassina helpers, preserva Hardened Runtime e remove `get-task-allow`; em pipeline alternativo, a assinatura deve ser manual e ordenada, sem usar `--deep` como mecanismo de assinatura ([Sparkle: code signing](https://sparkle-project.org/documentation/sandboxing/#code-signing));
- testar uma atualização completa de uma build antiga para uma nova, ambas Developer ID/notarizadas. O próprio Sparkle alerta que certas políticas de assinatura não são exercitadas de modo realista entre builds não notarizadas ([Sparkle: test Sparkle](https://sparkle-project.org/documentation/#test-sparkle-out)).

O app atual **não é sandboxed**. Logo, não se devem copiar os XPC entitlements da guia de sandboxing nem ativar App Sandbox como efeito colateral da distribuição. Hardened Runtime e App Sandbox são mecanismos diferentes. Se App Sandbox virar uma decisão futura, Apple Events, acesso à rede e os XPC services do Sparkle exigirão um projeto próprio de migração ([Sparkle: sandboxing](https://sparkle-project.org/documentation/sandboxing/)).

Assinar o **appcast em si** é opcional e separado da assinatura EdDSA obrigatória/recomendada dos archives. Em Sparkle 2.9, `SURequireSignedFeed` requer também `SUVerifyUpdateBeforeExtraction` e aumenta a responsabilidade de recuperação/rotação da chave; essa política deve ser decidida depois que o fluxo básico funcionar ([Sparkle: signing feeds](https://sparkle-project.org/documentation/#signing-feeds-optional)).

## Bloqueadores

### Bloqueadores externos

1. **Conta/papel Apple não verificados:** confirmar Apple Developer Program ativo e acesso para emitir ou usar Developer ID Application.
2. **Identidade de distribuição ausente nesta máquina:** instalar um par válido de certificado + chave privada de Developer ID Application em um Keychain dedicado à release. As identidades locais atuais servem apenas para desenvolvimento. Developer ID Installer permanece fora do escopo enquanto a entrega for DMG.
3. **Credencial de notarização não configurada:** criar perfil de Keychain do `notarytool` ou credencial equivalente de CI, sem expô-la ao repositório.
4. **Hospedagem de updates indefinida:** escolher domínio HTTPS estável e imutável para appcast, downloads e release notes.

### Bloqueadores no repositório

1. **Identidade de produto provisória:** decidir se `dev.marcusmartins.MenuMusic.MVP` será permanente; se não, migrar bundle ID, requisito designado e serviço Keychain antes de distribuir.
2. **Pipeline de assinatura inadequado:** substituir a assinatura ad hoc/Apple Development de release por um fluxo Developer ID com assinatura aninhada, Hardened Runtime e timestamp. O `--deep` atual pode ser usado para verificação, mas não deve assinar recursivamente Sparkle.
3. **Sem empacotamento/notarização:** falta criar, assinar, submeter, anexar ticket e validar o DMG final.
4. **Sem política de versão:** `CFBundleVersion=1` é estático; release e appcast exigem incremento determinístico.
5. **Sem teste de Gatekeeper:** falta smoke test do arquivo baixado/quarentenado em ambiente limpo, inclusive Automation do Spotify, OAuth callback, Keychain, App Intents, Launch at Login e update.
6. **Sem integração/update channel:** só depois dos itens anteriores devem entrar Sparkle, chave EdDSA, feed HTTPS e teste entre duas builds.

## Sequência segura para habilitar a distribuição

### Fase 0 — congelar identidade e suporte

1. Definir bundle ID permanente, nome do app, versão/build e se a distribuição é somente Apple silicon/macOS 15 ou também Intel/versões anteriores.
2. Escolher DMG como contêiner inicial e um domínio HTTPS estável para releases; não escolher `.pkg` sem necessidade de instalar componentes fora do bundle.
3. Definir quem controla e recupera Developer ID, credencial do notary service e futura chave EdDSA.

**Gate de saída:** identidade final documentada e donos dos segredos definidos.

### Fase 1 — provar a cadeia Apple sem Sparkle

1. Obter Developer ID Application e tornar a identidade válida na máquina de release.
2. Adaptar o build para assinatura ordenada, `--options runtime` e `--timestamp`; remover `--deep` da operação de assinatura.
3. Produzir o app sem Sparkle, verificar assinatura e entitlements, criar o DMG, submeter com `notarytool`, revisar o log, anexar/validar o ticket e executar `spctl`.
4. Baixar o DMG por HTTPS em um ambiente limpo e validar todas as integrações sensíveis ao runtime/TCC.

**Gate de saída:** uma build reproduzível, notarizada e aprovada pelo Gatekeeper, com log e hashes preservados.

### Fase 2 — escolher o modelo de build para Sparkle

Preferência: adicionar um projeto Xcode mínimo que consuma o package e usar `xcodebuild archive` + `xcodebuild -exportArchive`, porque esse é o fluxo recomendado pelo Sparkle para reassinar corretamente helpers aninhados ([Sparkle: distributing your app](https://sparkle-project.org/documentation/#distributing-your-app)). Alternativa: manter o empacotamento SwiftPM, mas implementar explicitamente cópia do framework preservando symlinks, `rpath`, assinatura inside-out dos XPC/helpers/framework e validações equivalentes. Essa escolha deve ser feita antes de alterar `Package.swift`.

**Gate de saída:** um protótipo de release com Sparkle embutido que ainda passa assinatura, notarização e Gatekeeper.

### Fase 3 — habilitar updates em canal de teste

1. Adicionar a versão estável revisada do Sparkle 2 e o updater SwiftUI.
2. Gerar/guardar/backup da chave EdDSA e incorporar apenas `SUPublicEDKey`.
3. Configurar um `SUFeedURL` de staging em HTTPS e política monotônica de `CFBundleVersion`.
4. Produzir duas versões Developer ID/notarizadas; gerar os archives finais e o appcast com `generate_appcast`.
5. Testar check manual, download, verificação EdDSA, instalação, relaunch, permissões já concedidas e rollback operacional ao remover um item defeituoso do feed.

**Gate de saída:** atualização ponta a ponta entre duas builds notarizadas em outra conta/Mac, sem bypass do Gatekeeper.

### Fase 4 — automatizar e publicar

1. Só depois do release manual confiável, automatizar build/sign/notarize/staple/verify/appcast com Keychain temporário ou cofre do CI.
2. Impedir publicação se `codesign`, log de notarização, `stapler validate`, `spctl` ou teste de update falhar.
3. Publicar primeiro o artefato, validar URL/hash, e só então atualizar o appcast de forma atômica.
4. Preservar app, DMG, dSYM, appcast, log de notarização, checksums e metadados da release.

## O que não deve ser implementado ainda

- **Não adicionar Sparkle ao app antes da Fase 1.** Primeiro provar a assinatura/notarização sem helpers aninhados.
- **Não gerar nem commitar chave EdDSA, certificado `.p12`, senha específica de app, chave App Store Connect ou perfil exportado do Keychain.** Apenas `SUPublicEDKey` pode ficar no `Info.plist`.
- **Não usar Apple Development ou assinatura ad hoc em releases externas.** Elas continuam úteis somente para desenvolvimento local.
- **Não usar `codesign --deep` para assinar.** Com Sparkle, isso pode aplicar entitlements errados aos helpers; assinar inside-out e reservar `--deep --strict` para verificação, conforme a documentação do Sparkle ([code signing](https://sparkle-project.org/documentation/sandboxing/#code-signing)).
- **Não reintroduzir `altool`.** O endpoint de notarização moderno é `notarytool`.
- **Não habilitar App Sandbox, exceções de Hardened Runtime, `disable-library-validation` ou `get-task-allow` por antecipação.** Adicionar somente a exceção mínima se um teste sob Hardened Runtime demonstrar necessidade; `get-task-allow=true` bloqueia a notarização ([Apple: resolving common notarization issues](https://developer.apple.com/documentation/security/resolving-common-notarization-issues)).
- **Não criar `.pkg`/installer privilegiado.** O app é autocontido e Sparkle recomenda updates de bundle regular; package updates têm mais autorização e limitações ([Sparkle: package updates](https://sparkle-project.org/documentation/package-updates/)).
- **Não ativar updates silenciosos, delta updates, canais beta ou feed assinado no primeiro corte.** Começar com check manual e archive completo; essas políticas só entram depois do fluxo básico e da recuperação de chaves estarem testados.
- **Não publicar appcast apontando para artefato não notarizado ou ainda mutável.** `generate_appcast` deve processar exatamente o arquivo final que será hospedado.
- **Não alterar o bundle ID após a primeira build externa sem plano de migração.** O identificador participa de preferências, Keychain, serviços do sistema e identidade do host atualizado.

## Critério objetivo de “pronto para distribuição”

O MenuMusic estará pronto apenas quando uma release limpa satisfizer todos estes checks:

- identidade Developer ID Application válida e timestamp seguro;
- todos os executáveis e helpers com Hardened Runtime e assinatura válida;
- ausência de `get-task-allow=true` e entitlements revisados por executável;
- submissão `Accepted`, log de notarização sem erro crítico e ticket validado;
- DMG final aprovado por `codesign`, `stapler validate` e `spctl`;
- instalação/primeiro launch do download real em ambiente limpo sem bypass de segurança;
- Automation, Spotify OAuth, Keychain, App Intents, Launch at Login e atualização testados;
- `CFBundleVersion` monotônico e artefatos/release metadata preservados;
- archive Sparkle com EdDSA válida, appcast HTTPS consistente e update ponta a ponta entre duas builds notarizadas;
- nenhum segredo em Git, logs, app bundle ou appcast.

Até esses gates existirem, a indicação correta continua sendo **build de desenvolvimento local**, não release público.
