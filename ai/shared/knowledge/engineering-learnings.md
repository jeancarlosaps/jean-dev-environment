> Este documento registra aprendizados arquiteturais importantes.
> Não substitui documentação funcional nem ADRs.
> Deve servir como memória técnica para futuras implementações e para orientar agentes de IA durante desenvolvimento e investigação.

# Como utilizar este documento

Este documento é a **memória técnica** do ambiente: decisões e aprendizados
obtidos em investigações reais, reutilizáveis por qualquer agente.

Todo agente deve:

1. Procurar primeiro um aprendizado relacionado ao componente que será alterado.
2. Ler a investigação antes de propor qualquer implementação.
3. Não assumir que um aprendizado antigo continua válido sem verificar sua evolução.
4. Atualizar um aprendizado existente sempre que ele evoluir, em vez de criar um documento duplicado.
5. Registrar a **regra** resultante no `AGENTS.md` e manter aqui apenas o **aprendizado** e suas evidências.

## O que registrar

Registrar o que tem valor para uma investigação futura: causa raiz,
decisão arquitetural, diferença de comportamento entre plataformas ou
frameworks, workaround descartado e por quê, solução adotada e ajustes
posteriores.

Não registrar bugs triviais, mudanças pequenas, ajustes de layout sem
valor arquitetural nem tarefas rotineiras. Manter o documento conciso:
não é documentação funcional nem ADR.

O repositório é público: nada de nomes de clientes, produtos ou
organizações privadas, caminhos pessoais, segredos ou URLs internas.
Use nomes genéricos (ex.: `DSUIListContent`, "repositório privado do
design system").

## Estrutura de uma entrada

```markdown
# Título

## Confidence
## Contexto
## Investigação
## Causa raiz
## Hipóteses descartadas    (quando houver)
## Solução adotada
## Ajustes posteriores      (quando houver)
## Lacunas                  (quando houver)
## Lições aprendidas
## Recomendações futuras
## Referências
```

> Este documento complementa as regras do projeto.
> Ele registra decisões arquiteturais e aprendizados obtidos durante investigações reais.

---

# Confidence

Cada aprendizado (ou evolução relevante) deve declarar um nível de confiança.
Atualizar o nível conforme a investigação evolui. **Nunca remover histórico.**

Valores permitidos:

🟢 **Validado em produção**

- Implementação mergeada
- Revisada
- Sem regressões conhecidas

🟡 **Validado em laboratório / POC**

- Testes concluídos
- Ainda sem uso em produção

🟠 **Hipótese forte**

- Evidências técnicas consistentes
- Ainda aguardando validação

🔴 **Investigação em andamento**

- Ainda não existe conclusão definitiva

---

# Evolução dos aprendizados

Regras:

- Nunca criar um novo aprendizado para um assunto já existente.
- Sempre atualizar a entrada existente.
- Preservar a evolução arquitetural em um único lugar.

Exemplos (BottomSheet):

- investigação inicial
- solução adotada
- ajustes posteriores
- lições aprendidas

Tudo na mesma entrada. **Não** criar:

- BottomSheet v2
- BottomSheet Keyboard
- BottomSheet Final
- BottomSheet Correção
- BottomSheet Melhorias

---

# Decision → Rule → Learning

Todo aprendizado nasce de uma investigação e se divide em três artefatos
com donos distintos:

```
Investigação
↓
Decision
↓
Rule
↓
Learning
```

Este documento é o dono da etapa **Learning**: o que aprendemos e quais
evidências sustentam a conclusão. A **Decision** mora na investigação ou
na PR; a **Rule** mora no `AGENTS.md` (seção *Decision → Rule →
Learning*), que define o método completo.

**Não duplicar o mesmo texto nos três lugares.** Cada etapa tem um dono;
as outras apenas referenciam.

---

# Estrutura mínima de uma entrada

Toda entrada deve conter, quando aplicável:

- **Confidence** — nível declarado conforme a seção acima.
- **Contexto** — o que estava sendo feito e onde.
- **Investigação** — hipóteses consideradas e experimentos realizados.
- **Causa raiz** — a explicação comprovada, não o sintoma.
- **Hipóteses descartadas** — o que foi testado e não se confirmou, e por
  quê. Evita que a mesma trilha seja percorrida de novo.
- **Solução adotada** — a decisão efetiva.
- **Evidência objetiva** — testes, logs, métricas, benchmark, warnings
  antes/depois, screenshots. Nunca apenas "testado e funcionando".
- **Lacunas** — o que continua desconhecido ou não validado.
- **Lições aprendidas** e **Recomendações futuras**.
- **Referências**.

Separar sempre **fato**, **hipótese**, **inferência** e **decisão**.
Nunca apresentar inferência como fato.

Um workaround não encerra a entrada: enquanto a causa raiz não estiver
comprovada, a `Confidence` permanece baixa e a lacuna fica registrada.

---
# BottomSheet — Window Metrics e Keyboard Handling

## Contexto

No BottomSheet iOS apareceram dois problemas:

- Header quebrava com títulos longos (botão de fechar desalinhado).
- BottomSheet LG encolhia quando o teclado aparecia — visualmente parecia virar SM.
- O comportamento divergia do Android, onde a altura LG permanece estável com IME.

A primeira tentativa de correção (workarounds de teclado) introduziu regressões e foi descartada. A solução correta veio depois, e ainda recebeu ajustes incrementais na develop.

---

## Investigação

O `GeometryReader` continua correto para layout, overlay, drag e animação. O erro foi usá-lo como fonte da **altura nominal** do LG (`geometry.size.height * 0.9`).

Quando o teclado abre, o host aplica keyboard avoidance e a geometria encolhe. A altura LG acompanha esse encolhimento → efeito visual de “LG virou SM”, sem mudar o enum de size.

Diferenças de métrica:

- `geometry.size` — viewport SwiftUI atual (instável com teclado).
- `UIWindow.bounds` — bounds da window onde o sheet está hospedado (estável se for a window certa).
- `UIScreen.main` — screen global; falha em Split View / Stage Manager e não distingue overlay UIKit.

No Android, LG usa altura de tela/config estável (`screenHeightDp * 0.90`), não a área já reduzida pelo IME. iOS precisava da mesma ideia: métrica de apresentação estável + pan do painel.

---

## Primeira solução

Decisão arquitetural (não workaround):

- Descobrir a **presentation window** real via probe `UIView.window` (ThemeProvider e overlay do WindowManager).
- Calcular LG como `presentationWindow.bounds.height * 0.9`, com fallback para Geometry só sem window.
- Observar `keyboardWillChangeFrame` e aplicar **keyboard lift** no painel (`overlap - geometryShrink` para evitar double-lift).
- Manter GeometryReader para layout/drag/barrier; não reduzir a altura LG; não usar ScrollView nem `.ignoresSafeArea(.keyboard)` como “solução”.
- Corrigir Header com título flexível e botão com prioridade de layout (paridade Android).

Contrato público inalterado. Helper interno concentra window + overlap de teclado.

---

## Ajustes posteriores

Após o merge, ajustes incrementais na develop (não reimplementação):

- Barrier: se teclado visível, tap fecha teclado; senão, dismiss do sheet.
- `simultaneousGesture(TapGesture)` no painel para resign sem competir com `DragGesture`.
- `.ignoresSafeArea()` → `.ignoresSafeArea(.container, edges: .all)` (mais honesto com a região de teclado; pan continua explícito).
- Drawer SM: simplificação do offset off-screen (menos estado de altura medida).
- Testes fortalecidos para overlap de teclado, box da window e barrier com teclado.

Essas mudanças complementam a solução existente (presentation window + lift + header). O núcleo não foi removido nem substituído.

---

## Lições aprendidas

- Sempre investigar a causa raiz antes de usar workarounds.
- Evitar soluções específicas para uma versão de iOS quando o bug é de métrica/arquitetura.
- Preferir alinhar arquitetura entre plataformas quando possível (Android já usava altura estável + IME).
- Validar UIKit e SwiftUI (paths de apresentação diferentes).
- Validar comportamento em iPad e multitarefa (window ≠ screen).
- Quando uma implementação boa receber melhorias, registrar o porquê dessas melhorias.
- Overlay modal precisa de política explícita: fechar teclado vs fechar sheet.
- Helper de métricas testável protege o contrato melhor que hacks espalhados no layout.

---

## Recomendações futuras

Quando implementar componentes semelhantes (sheets, drawers, overlays com input):

- Validar keyboard handling desde o início do desenho.
- Pensar em Window Scene / presentation window antes de `UIScreen`.
- Separar lógica de layout (altura nominal, geometry) da lógica de interação (IME, barrier, drag).
- Fortalecer testes do contrato de métricas antes de encerrar a task.
- Levar playground de regressão no Sample no mesmo ciclo do fix do DS.
- Não mascarar keyboard avoidance com `.ignoresSafeArea(.keyboard)` sem pan/offset explícito.

---

# ListLine/ListContent UIKit — accessories interativos e hit-testing

## Confidence

🟡 Validado em laboratório / POC

## Contexto

Report do produto (app consumidor): `DSButtonIcon` (SwiftUI) hospedado no
`trailingItem: UIView` do `DSUIListContent` renderizava mas não recebia
clique. O time suspeitava do hosting/adapter.

## Investigação

- Hosting **não** era o problema: `UIButton` UIKit puro no mesmo slot falhava igual.
- `DSUIListLine.configurePressHandling()` fazia `isUserInteractionEnabled = false`
  quando `onPress == nil` — em UIKit isso exclui **toda a subárvore** do hit-testing.
- `DSUIListContent` sempre cria o ListLine com `onPress: nil` → slots mortos.
- Acessibilidade agravava: row achatada em um único elemento `.staticText` e
  slots com `isAccessibilityElement = false` → accessory interativo invisível
  ao VoiceOver.
- Referências que distinguem row × accessory: `UITableViewCell.accessoryView`,
  `UICellAccessory`, Compose (nested clickable, filho consome). O DS Android
  com a mesma API de slots funciona de graça; só o iOS divergia.

## Causa raiz

Gate de interação implementado no nível errado: `isUserInteractionEnabled`
(afeta a árvore inteira) em vez do nível do gesture (afeta só a row).

## Solução adotada

Branch `fix/list-line-accessory-interaction` (DS iOS):

1. ListLine não desliga mais `isUserInteractionEnabled`; sem `onPress` apenas
   não instala gesture nem highlight.
2. Exclusão row × accessory: `UIGestureRecognizerDelegate.gestureRecognizer(_:shouldReceive:)`
   + guard no `touchesBegan` ignoram toques originados em descendentes que
   tratam o próprio toque.
3. Heurística genérica (`UIView+InteractiveDescendant.swift`, internal):
   `UIControl` || gesture recognizers habilitados (cobre `_UIHostingView`) ||
   elemento de acessibilidade com trait interativo (cobre `DSUISwitch`,
   que trata toque via `touchesBegan`).
4. Acessibilidade em camadas no ListContent: com accessory interativo a row
   vira container (`accessibilityElements` = accessory + conteúdo agrupado);
   sem accessory interativo, comportamento original preservado.

Sem mudança de API pública. ListSelect preservado por design: os controles
espelhados têm `isAccessibilityElement = false` e não são detectados como
interativos → row inteira continua sendo o alvo.

## Lições aprendidas

- Nunca usar `isUserInteractionEnabled = false` num container que embute
  conteúdo do consumidor; o gate correto é no gesture.
- Bugs de "SwiftUI dentro de UIKit não clica" devem ser triados com um
  `UIButton` puro no mesmo lugar antes de culpar o hosting.
- Conteúdo SwiftUI hospedado instala gesture recognizers de forma lazy
  (ao entrar na window) — detecção de interatividade precisa reavaliar em
  `didMoveToWindow`.
- `swift test` (macOS) não valida o DS; a suíte real roda via
  `xcodebuild test -scheme DSCore` em iOS Simulator.

## Recomendações futuras

- Aplicar o mesmo contrato em futuros Lists (`ListNavigation`, `ListInfo`)
  e revisar Cards/Accordion com trailing interativo.
- Considerar documentar oficialmente o contrato dos slots em `docs/`.

## Referências

- Investigação: `docs/local/INVESTIGACAO_LISTCONTENT_TRAILING_INTERACTION.md` (DS iOS)
- PR #39 (origem do ListLine/ListContent UIKit, 2026-05-19)
- Arquivos: `Sources/DesignSystemUIKit/Components/ListLine/DSUIListLine.swift`,
  `Sources/DesignSystemUIKit/Components/ListContent/DSUIListContent.swift`,
  `Sources/DesignSystemUIKit/Extensions/UIView+InteractiveDescendant.swift`

---

# Paridade entre SwiftUI, UIKit e Android deve prevalecer sobre criação de novas APIs

## Confidence

🟢 Validado em produção

---

## Contexto

Durante a evolução de `DSUIHeading` e `DSUIDescription`, surgiu a
necessidade de adicionar suporte à customização de cor de texto nos
componentes UIKit do DS.

A investigação mostrou que:

- SwiftUI já possuía `color: Color?` (desde a criação dos componentes).
- Android já possuía `color: Color? = null` (desde o first commit).
- Apenas o UIKit não possuía essa capacidade.

Ou seja, o problema não era de Design nem de arquitetura.
Era apenas uma **lacuna de paridade**.

---

## Investigação

Levantamento completo antes de qualquer proposta de API:

- API pública e resolução de cor nas três plataformas.
- Histórico de commits e PRs (iOS e Android) — o parâmetro nunca foi
  removido; o UIKit simplesmente nunca o recebeu.
- Figma — a spec usa tokens padrão (`text-color/heading`,
  `text-color/description`, `inverse/*`); não define enum semântico de cor.
- Padrão já consolidado em outros componentes UIKit (`DSUIParagraph`,
  `DSUILabel`, `DSIcon`): `color: Color?` + `update(color: Color?? = .none)`.

Alternativas descartadas:

- `foregroundColor: DSColor?` — nome divergente do resto do DS e
  `DSColor` não é tipo de parâmetro (é paleta de helpers no Adapter).
- Token/enum semântico novo — sem respaldo no Figma nem no Android;
  `inverse` já cobre o caso semântico oficial.

---

## Causa raiz

Lacuna de paridade entre camadas do DS: o contrato de customização de cor
já existia e estava validado em duas plataformas, mas a camada UIKit foi
criada sem ele e nunca foi alinhada.

---

## Solução adotada

Alinhar o UIKit ao contrato já consolidado, sem criar API nova:

- `public var color: Color?` + `init(..., color: Color? = nil)` +
  `update(..., color: Color?? = .none)` em `DSUIHeading` e
  `DSUIDescription`.
- Precedência idêntica ao SwiftUI e ao Android:
  `color` custom → `inverse` → token padrão do tema.
- Links do Description **não** são afetados pelo override do corpo.
- **Não** copiar o comportamento do `DSUIParagraph`, que possui uma
  inconsistência conhecida onde `inverse` vence `color`.

Resultado: mesma API pública, mesma precedência, mesma semântica,
nenhuma nova abstração. Mudança aditiva e retrocompatível.

---

## Lições aprendidas

Antes de propor uma nova API pública para um componente do DS, validar
obrigatoriamente:

1. SwiftUI
2. UIKit
3. Android
4. Histórico de commits
5. Histórico de PRs
6. Figma
7. Tokens
8. Assets

Se uma plataforma já definiu o contrato e ele atende ao Design, a
prioridade deve ser **convergir para esse contrato**. Criar uma terceira
API deve ser considerado apenas quando houver justificativa arquitetural
forte.

---

## Recomendações futuras

Esse padrão deve ser seguido em futuras evoluções de:

- Badge
- Chip
- Banner
- Tooltip
- Toast
- Card
- Avatar
- Inputs
- qualquer componente implementado em múltiplas plataformas

---

## Referências

- PR #102 (repositório privado do design system) — commit `28a5daa`
- `Sources/DesignSystemUIKit/Components/Heading/DSHeading.swift`
- `Sources/DesignSystemUIKit/Components/Description/DSDescription.swift`
- Contrapartes: `DSHeading` / `DSDescription` (SwiftUI) e
  `DSHeading` / `DSDescription` (Android, Compose)

---

# Inspeção da árvore real de acessibilidade em apps iOS/SwiftUI via LLDB

## Confidence

🟡 Validado em laboratório / POC

Técnica reproduzida em investigações de acessibilidade no simulador, com
resultados coerentes entre SwiftUI e UIKit e com o comportamento relatado
pelo QA. Ainda não confrontada com captura de fala em device físico.

---

## Contexto

Investigações de acessibilidade no DS (agrupamento indevido, ordem de foco,
traits, ícones decorativos) exigem ver **o que o VoiceOver enxerga**, não o
que a hierarquia de views sugere. As ferramentas usuais falham:

- **Accessibility Inspector** — depende de conceder acesso ao processo
  `axAuditService`; nesse ambiente esse acesso não é concedível, então o
  Inspector fica inutilizável.
- **Ajustes de VoiceOver no simulador** — versões recentes do runtime iOS
  não expõem VoiceOver em Ajustes; não há como ligar o leitor e ouvir.
- **`XCUIApplication.debugDescription`** — lista views subjacentes de forma
  praticamente idêntica sob `.ignore` e `.contain`, então **não** serve como
  oráculo de agrupamento nem de ordem de foco. Além disso exige target de
  teste, o que polui o projeto do app de amostra.
- **Caminhar `subviews` por conta própria** — em SwiftUI não retorna nada:
  a hierarquia visível é de `_UIHostingView`, `HostingScrollView` e views
  internas, todas com `isAccessibilityElement = false`, `accessibilityLabel`
  nulo e `accessibilityElementCount == 0`.

---

## Investigação

Ao caminhar a hierarquia de um app SwiftUI dentro do processo, todos os nós
aparecem vazios: nenhum rótulo, nenhuma trait, contagem de elementos zero.
A mesma varredura em telas UIKit devolve os elementos normalmente
(`DSUIHeading`, `UILabel`, etc.).

A diferença é que o UIKit **é** a árvore de acessibilidade — cada `UIView`
implementa o protocolo informal `UIAccessibility`. Já o SwiftUI mantém uma
árvore própria e só a projeta para o mundo `UIAccessibility` quando existe
um cliente assistivo. Sem cliente, os nós simplesmente não são construídos.

---

## Causa raiz

Os nós `SwiftUI.AccessibilityNode` são **materializados sob demanda**.

O SwiftUI não cria um objeto de acessibilidade por view: ele guarda os
modificadores (`accessibilityLabel`, `accessibilityElement(children:)`,
traits, ações) na sua própria árvore de render e só instancia os
`AccessibilityNode` — que são os `UIAccessibilityElement` expostos ao
`_UIHostingView` — quando o runtime de acessibilidade do processo está
ativo. Esse runtime é ligado por um cliente assistivo (VoiceOver, Switch
Control) ou pelo modo de automação usado pelo XCTest/XCUITest.

Consequência prática: **a árvore não está "escondida", ela não existe**
enquanto o runtime estiver desligado. Qualquer inspeção feita antes de
ligá-lo produz falso negativo — inclusive a conclusão errada de que um
componente "não expõe nada para o VoiceOver".

---

## Solução adotada — técnica de inspeção via LLDB

Ligar o runtime de acessibilidade dentro do próprio processo e caminhar a
árvore resultante. Não requer target de teste, não altera código do app nem
do DS, e não deixa resíduo no repositório.

### Passo a passo

1. **Rodar o app no simulador** (build de debug) e deixá-lo na tela que será
   analisada. A árvore é materializada por tela: navegar antes, inspecionar
   depois.

2. **Anexar o LLDB ao processo** — `process attach --pid <pid>`. O pid é o
   devolvido por `xcrun simctl launch`. Anexar **congela** o app; ele volta
   a rodar no `detach`.

3. **Carregar `libAccessibility.dylib`** —
   `(void*)dlopen("/usr/lib/libAccessibility.dylib", 2)`. A biblioteca
   normalmente não está no processo; sem carregá-la o símbolo do passo
   seguinte não resolve. O `2` é `RTLD_NOW`.

4. **Ligar o modo de automação** — `(void)_AXSSetAutomationEnabled(1)`. É o
   mesmo interruptor que o XCUITest usa. A partir daqui o SwiftUI passa a
   construir os `AccessibilityNode`. Conferir com
   `@((int)_AXSAutomationEnabled())` — deve retornar `1`.

5. **Caminhar a árvore** com uma expressão Objective-C que, para cada nó,
   registra `isAccessibilityElement`, `accessibilityElementsHidden`,
   `accessibilityTraits`, `accessibilityLabel`, `accessibilityValue` e
   `accessibilityHint`, e então:
   - se `accessibilityElementCount > 0`, desce por
     `accessibilityElementAtIndex:` (essa é a rota de container que o
     VoiceOver usa);
   - senão, desce por `subviews` (caso UIKit puro);
   - e **para de descer quando `isAccessibilityElement == 1`**, porque o
     VoiceOver não entra dentro de um elemento. Sem essa parada, o dump
     mostra o `UILabel` interno de um componente que já é elemento e cria a
     ilusão de leitura duplicada.

   Gravar o resultado em arquivo (`writeToFile:atomically:encoding:`) em vez
   de imprimir: a saída passa de alguns KB e o `-O` do LLDB fica ilegível.

6. **`detach`** para liberar o app.

### Detalhes de execução que economizam tempo

- O avaliador do LLDB roda como Objective-C++, não ObjC puro: `NSNotFound`
  não resolve (usar o literal ou um limite), funções com retorno inferido
  precisam de cast explícito (`(NSString*)NSStringFromClass(...)`) e
  variádicos como `appendFormat:` falham — montar a string com
  `appendString:` e `[@(x) stringValue]`.
- Em arquivo de comandos (`lldb -b -s script.lldb`), a expressão precisa
  caber em **uma linha**; gerar essa linha a partir de um arquivo auxiliar.
- Recursão dentro da expressão: bloco `__block void (^walk)(id,int)` que se
  invoca. Limitar profundidade evita travar em hierarquias patológicas.
- Escrever em `/tmp` a partir do app do simulador cai no `/tmp` do **host**,
  o que facilita ler o dump.

### Quando funciona, limitações e cuidados

- Funciona em **simulador com build de debug**, SwiftUI e UIKit, e em telas
  mistas (host SwiftUI embrulhando view UIKit) — é justamente o caso em que
  comparar as duas camadas importa.
- Não funciona contra build de release assinada nem em device físico sem
  depuração habilitada.
- `_AXSSetAutomationEnabled` é **API privada**: serve para investigação
  local e **nunca** deve entrar em código de produção, de teste versionado
  ou de CI.
- O flag vale enquanto o processo viver; ao reiniciar o app, repetir os
  passos 3 e 4.
- Anexar o depurador pausa o app: capturar screenshot **antes** de anexar,
  se a evidência visual for necessária.
- A árvore muda com a tela e com o estado; sempre registrar qual tela e qual
  configuração do playground geraram o dump.

---

## Evidências e validação

O que valida o dump como sendo a árvore do VoiceOver:

- **É a mesma rota de leitura.** A varredura usa exatamente as APIs que o
  VoiceOver consome (`accessibilityElementCount` /
  `accessibilityElementAtIndex:` / propriedades de `UIAccessibility`), com a
  mesma regra de não descer dentro de um elemento.
- **Reage aos modificadores.** Trocar `.ignore` por `.contain`, ou esconder
  um ícone decorativo, muda o dump de forma correspondente — comportamento
  que o `debugDescription` do XCUITest não reproduzia.
- **Traits conferem com a semântica declarada.** A bitmask lida bate com os
  modificadores aplicados: 1 = Button, 2 = Link, 4 = Image, 8 = Selected,
  64 = StaticText, 256 = NotEnabled, 4096 = Adjustable, 65536 = Header
  (`262144` aparece em campos de texto e é privada).
- **Comparação controlada.** Reproduzir a condição antiga em cópia local do
  componente e comparar os dois dumps isola a causa com precisão, sem
  depender de memória de comportamento.

Limitações que permanecem:

- O dump é **entrada** do VoiceOver, não a **fala**. Como a fala é
  sintetizada pelo leitor a partir do rótulo, das traits e do idioma do
  bundle, o texto efetivamente ouvido — e a pronúncia de caracteres sem
  nome Unicode — só se confirma em **device físico com VoiceOver ligado**.
- Ordem de foco: o dump dá a ordem dos elementos na árvore, que é a base do
  swipe do VoiceOver, mas heurísticas geométricas e agrupamentos do leitor
  só se confirmam com gesto real em device.
- Não substitui teste com usuário nem auditoria formal.

---

## Quando utilizar

Usar esta técnica **antes** de qualquer conclusão em investigações de:

- divergência de acessibilidade entre UIKit e SwiftUI do mesmo componente;
- comparação de comportamento entre plataformas (iOS × Android), onde o lado
  Android é medido com dump de semântica do Compose;
- validação de `.combine` / `.contain` / `.ignore` e de agrupamento indevido;
- ordem de foco e quantidade de paradas de foco;
- traits e papéis (botão, cabeçalho, texto estático, ajustável);
- ícones e assets decorativos que vazam para o leitor de tela;
- rótulos vazios, duplicados ou compostos incorretamente;
- qualquer relato de QA que não seja reproduzível pela leitura do código.

---

## Lições aprendidas

1. **Não depender do Accessibility Inspector.** Ele é frequentemente
   indisponível no ambiente e não é a única fonte de verdade.
2. **Inspecionar a árvore real do runtime.** Hierarquia de views, código-
   fonte e `debugDescription` são aproximações; a árvore materializada é o
   contrato efetivo.
3. **Ausência de nós não é prova de nada** enquanto o runtime de
   acessibilidade estiver desligado — é o erro mais caro dessa classe de
   investigação.
4. **Parar a varredura no elemento** ao interpretar o dump; caso contrário
   surgem "duplicações" que não existem para o usuário.
5. **Divergência entre esperado e observado é gatilho para medir**, não para
   argumentar a partir do código.
6. Separar sempre **rótulo** (conteúdo, definido pelo componente) de
   **tipo/estado/dica** (gerado pelo leitor a partir das traits e do idioma
   do bundle do app hospedeiro) — são causas-raiz diferentes e times
   diferentes.

---

## Recomendações futuras

Orientação permanente: em qualquer investigação de acessibilidade nos
projetos iOS deste ambiente, **considerar esta técnica antes de recorrer a
alternativas** (criar target de teste, instrumentar o app, pedir validação
manual ao QA ou concluir a partir da leitura do código).

Sequência recomendada:

1. Reproduzir a tela no app de amostra.
2. Coletar o dump da árvore com a técnica acima.
3. Só então formular a causa raiz.
4. Reproduzir a condição contrária (com e sem o modificador suspeito) e
   comparar dumps.
5. Guardar os dumps como evidência junto do relatório da investigação.
6. Escalar para device físico apenas o que depende de fala ou de gesto real.

Manter os dumps em pasta local de documentação (não versionada) e referi-los
no relatório, para que a conclusão possa ser reconferida depois.

---

## Referências

- `Sources/DesignSystem/Components/Content/Icon/Icon.swift` — caso típico de
  ícone decorativo cuja exposição só é observável no dump.
- `Sources/DesignSystem/Layout/Card/Base/Card+Base.swift` — estratégia
  `.contain` / `.ignore` cujo efeito real só se comprova na árvore.
- `Sources/DesignSystemUIKit/Components/Icon/DSIcon.swift` — contraparte UIKit,
  onde a árvore existe sem depender do runtime de automação.
- `/usr/lib/libAccessibility.dylib` — `_AXSSetAutomationEnabled` /
  `_AXSAutomationEnabled` (API privada, uso restrito a investigação local).

---

# `UIViewRepresentable`: autoridade única do estado de foco

## Confidence

🟡 Validado em laboratório / POC

Correção reproduzida e verificada em simulador (ciclo de foco convergindo, layout
constante) e coberta por testes unitários do bridge, incluindo teste de regressão
de sessão completa de edição. Ainda sem uso em produção.

---

## Contexto

Um componente SwiftUI às vezes precisa embrulhar uma view UIKit
(`UIViewRepresentable`) para obter capacidade que o framework nativo não oferece
— camada de display separada do valor, controle fino de seleção/cursor, teclado
customizado. A troca parece local: "só o widget de dentro muda".

Não é. Junto com o widget muda **quem é dono do foco**. O SwiftUI tem seu próprio
sistema (`FocusState` + `.focused`), e a view embrulhada participa da cadeia de
responders do UIKit (`becomeFirstResponder` / `resignFirstResponder`,
`textFieldDidBeginEditing` / `textFieldDidEndEditing`). Ambos os lados acham que
mandam, e nenhum sabe da existência do outro.

Some-se a isso a assimetria temporal: o foco iniciado pelo usuário chega
**primeiro** ao UIKit; o estado do SwiftUI só é atualizado depois, e por escrita
assíncrona (escrever em `FocusState` durante uma atualização de view provoca
mutação de estado no meio do ciclo). Existe portanto uma janela em que os dois
lados discordam **legitimamente** — e é nessa janela que o bridge decide errado.

---

## Causa raiz

O defeito não está na funcionalidade que motivou o embrulho (no caso original,
uma máscara de texto). Está em haver **duas fontes de verdade** para o mesmo
estado:

- `FocusState` do SwiftUI;
- `UIResponder` / first responder do UIKit.

Com duas fontes, o bridge só consegue perguntar "eles estão diferentes?" — e essa
pergunta é ambígua: a diferença pode significar "o SwiftUI quer mudar o foco" ou
"o UIKit já mudou e o SwiftUI ainda não sabe". Tratar o segundo caso como se
fosse o primeiro faz o bridge **desfazer** a ação do usuário.

O loop se fecha assim:

```
usuário toca → UIKit vira first responder → delegate avisa
             → escrita assíncrona no estado do SwiftUI
             → atualização de view acontece antes da escrita chegar
             → bridge compara e vê divergência → ordena resignFirstResponder
             → delegate avisa que perdeu foco → nova escrita → ...
```

Cada correção do bridge alimenta a próxima divergência. O sintoma visível é
teclado abrindo e fechando e o campo "não aceitando" o toque; o log do sistema
mostra centenas de conexões/desconexões de teclado por segundo.

---

## Princípio arquitetural

> **O estado de foco deve possuir uma única autoridade.**

O bridge UIKit **sincroniza transições**, não estados. Concretamente:

- guardar o último valor já conciliado entre os dois lados;
- agir **apenas** quando o lado dono (SwiftUI) muda em relação a esse valor —
  *edge-trigger*;
- quando não houve mudança do lado dono, a cadeia de responders é a autoridade e
  o bridge não faz nada, mesmo que os estados pareçam divergentes;
- o caminho inverso (UIKit → SwiftUI) apenas **publica** o que já aconteceu, e
  registra o novo valor de forma síncrona antes da publicação assíncrona, para
  que a própria publicação não seja lida depois como um novo comando.

Por que edge-trigger elimina o loop: um comando só existe quando há **transição**
do lado dono. A divergência temporária causada pela latência da escrita deixa de
ser interpretável como ordem — ela é simplesmente o estado ainda não propagado.
Sem comando espúrio, não há reação; sem reação, não há realimentação. O
level-trigger, ao contrário, transforma toda latência em comando e é, por
construção, um oscilador.

---

## Anti-pattern

Sinalizadores que existem só para silenciar a própria sincronização:

- `isProgrammaticFocusChange`
- `suppressRefocus`
- "ignorar o próximo evento", supressões por `DispatchQueue.main.async`,
  contadores de reentrância e afins.

Essas flags são **cheiro arquitetural**: indicam que não existe autoridade única
sobre o estado. Elas mascaram o loop nos caminhos que alguém lembrou de cobrir e
falham nos demais, além de crescer em número a cada bug novo.

Regra: ao sentir vontade de adicionar mais uma flag desse tipo, parar e
investigar quem é o dono do estado. A correção quase sempre é redefinir a
autoridade e sincronizar transições — o que costuma **remover** flags, não somar.

---

## Recomendações futuras

Para qualquer `UIViewRepresentable` novo ou existente:

- **definir claramente quem é dono do estado** (foco, seleção, texto, scroll) e
  registrar essa decisão junto ao código;
- **sincronizar apenas transições**, nunca reconciliar continuamente;
- **evitar comparação contínua de estado** entre os dois mundos como gatilho de
  ação (`estadoSwiftUI != estadoUIKit` não é um comando);
- **evitar bindings concorrentes** sobre o mesmo estado: um canal de entrada e um
  de saída, não dois canais bidirecionais;
- **manter o bridge idempotente**: publicar valor igual ao atual não pode gerar
  evento nem trabalho;
- **separar sincronização de atualização de UI**: aplicar aparência/conteúdo é
  uma coisa, conciliar estado de foco é outra — misturar as duas na mesma função
  esconde a corrida;
- lembrar que um `Binding` (inclusive `FocusState.Binding`) passado ao
  representable **não invalida** a view: quando a mudança precisa disparar
  atualização, passar valor e receber a notificação por closure;
- cuidar também da **medição**: uma `UIView` embrulhada com content hugging baixo
  aceita a altura proposta pelo container e estica. Se a intenção é "uma linha de
  texto", fixar as prioridades de conteúdo do eixo correspondente — caso
  contrário o componente muda de tamanho por causa de uma feature que só deveria
  mudar texto.

Cobertura mínima de teste ao introduzir um bridge: foco não é republicado quando
já está no valor desejado; transição do lado dono aplica a mudança; sessão real
de uso (digitar, trocar configuração, continuar digitando) preserva valor,
cursor, foco e altura.

---

## Reutilização

Este aprendizado vale para **qualquer componente que faça bridge entre SwiftUI e
UIKit** — não só campos de texto e não só foco. `UIViewRepresentable`,
`UIViewControllerRepresentable`, `UIHostingController` embutido em UIKit e
qualquer ponte com estado compartilhado (seleção, scroll, edição, apresentação
modal) estão sujeitos ao mesmo padrão de falha.

Antes de escrever a sincronização, responder: quem é o dono? O que é comando e o
que é notificação? Se a resposta não for óbvia, o loop já está no projeto.

---

## Observação

Durante investigações de problemas de foco ou interação, validar primeiro onde
realmente está a autoridade do estado.

Nesta sequência de correções foram encontrados casos em que o sintoma aparecia
em um componente, mas a causa estava em outro ponto da hierarquia ou em
diferenças de contrato entre componentes equivalentes.

Antes de alterar um componente:

- confirmar quem controla o estado;
- validar a cadeia completa de eventos;
- identificar se a causa está no componente ou em um primitivo compartilhado.

Isso evita correções locais para problemas sistêmicos e reduz regressões.

---

## Referências

- `Sources/DesignSystem/Layout/Input/Base/InputTransformedTextField.swift`
- `Sources/DesignSystem/Layout/Input/Base/Input+Base.swift`
- `Tests/DSCoreTests/Components/Inputs/InputTransformedTextFieldTests.swift`
- Contraparte Android: `layout/input/base/InputBase.kt` — no Compose a máscara é
  `VisualTransformation` no próprio `BasicTextField`: mesmo widget, mesma
  medição, foco com dono único.

---

# HUG vs FIXED em slots UIKit (UIStackView + Auto Layout)

## Confidence

🟢 Validado em produção

---

## Contexto

O Leading Item do `List Action` apresentava espaçamento maior que o especificado
no Figma. A primeira hipótese foi remover apenas o `width == 48` do container,
assumindo que isso faria o slot "abraçar" o conteúdo (HUG). O resultado piorou
o layout.

---

## Investigação

Medições em runtime mostraram:

- slot FIXED 48 → gap visual de aproximadamente 40pt;
- removendo apenas o width → container expandiu para ~256pt;
- o texto foi comprimido pelo Auto Layout.

Ou seja: remover a constraint fixa não produziu HUG — o container passou a
absorver espaço disponível.

---

## Causa raiz

Remover apenas a constraint fixa **não** produz comportamento HUG.

O `leadingSlotContainer` é um `UIView` sem `intrinsicContentSize`. Dentro de um
`UIStackView(distribution = .fill)`, sem constraints que fechem a largura ao
conteúdo, o container absorve o espaço disponível.

HUG no Figma não significa simplesmente remover `width == constant`.

---

## Solução adotada

Fechar completamente a geometria do container:

- remover apenas as constraints fixas do Leading;
- prender o conteúdo nas quatro bordas do container;
- ajustar corretamente Content Hugging e Compression Resistance.

Somente essa combinação reproduziu o comportamento esperado no Figma.

---

## Lições aprendidas

- HUG ≠ "tirar o width".
- `UIView` sem `intrinsicContentSize` + `UIStackView.fill` tende a expandir.
- Validar em runtime com largura expandida (`fillWidth`), além de
  `systemLayoutSizeFitting(.compressed)`.

---

## Recomendações futuras

Sempre que um componente precisar reproduzir HUG do Figma em UIKit:

- nunca assumir que basta remover `width == constant`;
- validar `intrinsicContentSize`;
- validar Content Hugging;
- validar Compression Resistance;
- validar `UIStackView.distribution`;
- validar se existem constraints suficientes para fechar completamente o
  tamanho do container;
- validar em runtime com `fillWidth` e `systemLayoutSizeFitting(.compressed)`.

---

## Referências

- PR #114 (repositório privado do design system)
- Arquivos: `Sources/DesignSystemUIKit/Components/ListAction/DSUIListAction.swift`
- Testes: `Tests/DSCoreTests/UIKit/DSUIListActionTests.swift`

---

# Paridade de acessibilidade entre UIKit e SwiftUI

## Confidence

🟢 Validado em produção

---

## Contexto

Durante investigação de VoiceOver verbalizando nomes técnicos de ícone
(`System Interface Image` / família `system_*`), ficou claro que UIKit e SwiftUI
implementavam contratos diferentes para componentes equivalentes.

SwiftUI (`DSIcon` / `DSIconShape`) tratava ícones como decorativos por
padrão. UIKit (`DSUIIcon` / `DSUIIconShape`) sempre expunha o ícone ao
VoiceOver e gerava automaticamente um `accessibilityLabel` técnico a partir do
enum.

---

## Investigação

- A divergência estava no primitivo UIKit (`DSUIIcon`), não no Shortcut
  SwiftUI (que já agrupava corretamente).
- Diversos consumidores compostos já forçavam `isAccessibilityElement = false`
  no ícone — compensando um contrato incorreto do primitivo.
- Nenhum uso interno comprovou necessidade de verbalizar o nome técnico do enum;
  o significado fica no pai ou em `accessibilityLabel` explícito.

---

## Causa raiz

Contrato de acessibilidade inconsistente entre camadas equivalentes do DS. A
correção precisa acontecer no primitivo compartilhado, nunca distribuída em
workarounds por componente.

---

## Solução adotada

Alinhar UIKit ao contrato SwiftUI no primitivo:

- default decorativo (`isAccessibilityElement = false` sem label);
- `accessibilityLabel` opt-in;
- sem gerar label técnica automaticamente a partir do enum;
- `DSUIIconShape` só expõe elemento quando há label própria;
- `accessibilityLabelText` como fonte única de verdade; `UIView.accessibilityLabel`
  apenas como alias/forward.

---

## Lições aprendidas

- Sintoma em consumidor composto pode nascer de primitivo com contrato errado.
- Workarounds locais em List/Checkbox/Switch/etc. mascaram drift de paridade.
- Paridade de acessibilidade entre UIKit e SwiftUI é parte do contrato do
  componente, não um detalhe de implementação.

---

## Recomendações futuras

Para componentes equivalentes entre UIKit e SwiftUI:

- definir primeiro o contrato de acessibilidade;
- garantir paridade entre as duas implementações;
- ícones decorativos devem permanecer ocultos do VoiceOver por padrão;
- somente expor o elemento quando houver um `accessibilityLabel` explícito;
- nunca gerar automaticamente labels a partir de enums, nomes internos ou
  identificadores técnicos;
- corrigir no primitivo; não espalhar workarounds nos consumidores.

---

## Referências

- PR #115 (repositório privado do design system)
- Arquivos:
  `Sources/DesignSystemUIKit/Components/Icon/DSIcon.swift`,
  `Sources/DesignSystemUIKit/Components/IconShape/DSUIIconShape.swift`
- Testes:
  `Tests/DSCoreTests/UIKit/DSUIIconTests.swift`,
  `Tests/DSCoreTests/UIKit/DSUIIconShapeTests.swift`
- Relacionado: learning de inspeção AX via LLDB (mesmo documento).

---

# BottomSheet — Ordenação de acessibilidade no VoiceOver (SwiftUI)

## Confidence

🟢 Validado em produção

---

## Contexto

Durante a implementação da acessibilidade do Bottom Sheet foi identificado
que a ordem de navegação do VoiceOver dependia da estrutura da árvore
SwiftUI. O botão Fechar não possuía um contrato explícito de ordenação e,
dependendo da composição do conteúdo, deixava de ser o último elemento
navegável.

Além disso, o componente utilizava um `Text("Drawer")` / `Text("Drawer fechar")`
invisível (`foregroundColor(.clear)`) apenas como âncora para
`AccessibilityFocusState`. Embora invisível visualmente, esse `Text`
permanecia presente na árvore de acessibilidade e era verbalizado pelo
VoiceOver.

---

## Investigação

Spikes e dumps da árvore de acessibilidade (Drawer SM e SuperDrawer LG)
mostraram:

- a ordem automática do SwiftUI colocava Fechar cedo demais (Heading →
  Fechar → fantasma), antes do conteúdo;
- `accessibilitySortPriority` reordena corretamente a navegação do
  VoiceOver;
- `AccessibilityFocusState` controla apenas o foco inicial, não a ordem
  de swipe;
- em prioridades iguais, o SwiftUI volta à ordem estrutural da árvore;
- `Text(...).foregroundColor(.clear)` continua presente na árvore de
  acessibilidade e pode ser verbalizado;
- a remoção do elemento fantasma manteve a árvore correta nos testes.

Android já usava `traversalIndex` (título `0`, conteúdo `1`, close
`Float.MAX_VALUE`). No iOS a API equivalente é `accessibilitySortPriority`,
com semântica invertida.

---

## Causa raiz

Não confiar na ordem estrutural (`VStack`, `HStack`, ordem de declaração
das views) para definir a sequência de navegação do VoiceOver em
componentes complexos.

Também evitar elementos invisíveis (`Text(...).foregroundColor(.clear)`)
como âncoras de foco: eles continuam sendo elementos de acessibilidade e
podem ser anunciados ao usuário.

---

## Solução adotada

Contrato explícito de navegação via `accessibilitySortPriority`
(`BottomSheetAccessibilitySortPriority`):

1. Heading (`100`)
2. Conteúdo (`50`)
3. FixedBar (`25`, quando existir)
4. Botão Fechar (`0`)

O foco inicial passou a utilizar o próprio elemento semântico (Heading),
eliminando o `Text` auxiliar invisível. API pública inalterada.

---

## Lições aprendidas

Para componentes SwiftUI do Design System:

- definir explicitamente a ordem de navegação quando houver um contrato
  funcional de acessibilidade;
- utilizar `accessibilitySortPriority` em vez de depender da ordem
  natural da árvore;
- utilizar `AccessibilityFocusState` apenas para posicionar o foco
  inicial;
- nunca utilizar elementos invisíveis como solução permanente para foco
  de acessibilidade.

---

## Recomendações futuras

- Reutilizar o contrato `Heading → Conteúdo → FixedBar → Fechar` em
  futuros Bottom Sheets / drawers do DS.
- Ao espelhar comportamento Android ↔ iOS, alinhar a experiência do
  usuário, não os valores numéricos das APIs.
- Validar ordem com dump da árvore de acessibilidade (SM e LG), além do
  Sample.

---

## Observação

A API equivalente no Android utiliza `traversalIndex`, porém a semântica
é diferente:

- Android: valores maiores → navegados por último (`Float.MAX_VALUE`).
- iOS (`accessibilitySortPriority`): valores maiores → navegados primeiro.

Ao manter paridade entre plataformas, alinhar o comportamento esperado
pelo usuário, e não os valores utilizados pelas APIs.

---

## Referências

- PR #116 (repositório privado do design system)
- Arquivos:
  `Sources/DesignSystem/Components/Containers/BottomSheet/Base/BottomSheetAccessibilitySortPriority.swift`,
  `Sources/DesignSystem/Components/Containers/BottomSheet/Base/DrawerHeader.swift`,
  `Sources/DesignSystem/Components/Containers/BottomSheet/Base/Drawer.swift`,
  `Sources/DesignSystem/Components/Containers/BottomSheet/Base/SuperDrawer.swift`
- Relacionado: learning de inspeção AX via LLDB (mesmo documento);
  learning de Window Metrics / Keyboard do BottomSheet (mesmo documento).

---

# Evolução da API UIKit da família List (`DSUIListContentProps`)

## Confidence

🟡 Validado em laboratório / POC

Implementação concluída, suíte completa verde (1946 testes) e PRs stacked
revisadas/mergeadas em `feat/list-api-evolution`. A PR final para `develop`
ainda estava em revisão no momento deste registro.

---

## Contexto

A iniciativa SonarQube no Design System iOS apontou violações de S107
(Functions should not have too many parameters) nos inits/updates de
`DSUIListContent`, `DSUIListAction` e `DSUIListSelect`. Além do
métrico, as APIs multi-parâmetro e o contrato tri-state (`String??` /
`UIView??`) dificultavam manutenção e geravam duplicação de contrato entre
componentes que compartilhavam o mesmo núcleo visual de conteúdo bicoluna.

A evolução também absorveu, na mesma frente, os apontamentos anteriores de
One statement per line e Duplicated Lines (New Code) no `ListAction`.

---

## Investigação

Foram avaliadas alternativas clássicas para reduzir parâmetros:

- Config
- Builder
- ViewModel
- Parameter Object genérico / bag opaco

Todas foram descartadas. Config/Builder/ViewModel introduzem superfície
pública desnecessária, mudam o modelo mental de consumo e não resolvem o
problema de domínio (o que é compartilhado vs o que é específico). Parameter
Object genérico sem contrato tipado apenas esconde a quantidade de campos.

A conclusão foi adotar um **Props de domínio compartilhado** — value-type
explícito, limitado ao núcleo realmente comum — e preservar slots, callbacks
e estados específicos fora desse objeto.

Também foi investigado se `DSUIListCurrency` deveria entrar no mesmo
contrato. Conclusão: não. Currency é domínio especializado (texto + moeda
obrigatória + avatar tipado), distinto do núcleo polimórfico
texto/moeda bicoluna + slots genéricos.

---

## Causa raiz

Content, Action e Select compartilhavam o mesmo núcleo de conteúdo
(`type`, paragraphs, supports, `linePosition`), porém expunham APIs
independentes com muitos parâmetros e updates parciais baseados em
tri-state. Isso gerava:

- duplicação de contrato;
- violações de S107;
- superfície pública difícil de evoluir de forma consistente.

---

## Solução adotada

Criação de `DSUIListContentProps` e migração dos três componentes para:

- `init(content:...)`
- `update(content:)`

Regras do contrato:

- slots permanecem fora do Props (`setLeadingItem` / `setTrailingItem`);
- callbacks permanecem fora do Props (`onPress`, `onValueChanged`);
- estados específicos permanecem fora do Props (`selected`, `disabled`,
  `inputType`);
- `update(content:)` é substituição atômica do núcleo de conteúdo, com
  `isBatchUpdating` — não é patch nem tri-state.

### Componentes impactados

- `DSUIListContent`
- `DSUIListAction`
- `DSUIListSelect`

### Sonar

- S107 eliminado nos três componentes migrados (init ≤ 7 params; update = 1).
- One statement per line e Duplicated Lines (New Code) tratados anteriormente
  na mesma iniciativa (`ListAction`).

### Decisão arquitetural — Currency fora do escopo

`DSUIListCurrency` **não** participou desta evolução.

Motivo: após investigação, concluiu-se que representa domínio especializado
(texto + moeda + avatar), diferente do núcleo compartilhado Content/Action/Select.

Se for evoluído no futuro, deve usar um `DSUIListCurrencyProps` próprio,
em iniciativa independente — sem forçar `DSUIListContentProps`.

---

## Lições aprendidas

- Nem toda violação do Sonar deve ser resolvida da mesma forma: métrica sem
  domínio correto gera API artificial.
- O domínio do componente deve guiar a arquitetura, não o apontamento isolado.
- Props compartilhados devem representar apenas estado realmente compartilhado.
- Padronizar APIs da mesma família reduz complexidade e melhora manutenção.
- Especialização (Currency) ≠ inconsistência: fora do Props compartilhado
  quando o domínio é outro.

---

## Recomendações futuras

- Futuras evoluções da família List devem reutilizar
  `DSUIListContentProps` quando o domínio for o mesmo núcleo bicoluna
  polimórfico + slots genéricos.
- Componentes especializados devem possuir seus próprios Props.
- Não reintroduzir tri-state / patch multi-parâmetro no núcleo migrado.
- Não colocar `UIView`, callbacks ou estado específico dentro do Props
  compartilhado.

---

## Referências

- PRs stacked (base `feat/list-api-evolution`):
  - PR #121 (repositório privado do design system)
  - PR #122 (repositório privado do design system)
  - PR #123 (repositório privado do design system)
  - PR #124 (repositório privado do design system)
- PR final da iniciativa:
  - PR #125 (repositório privado do design system)
- Sample:
  - PR #42 (repositório privado do app de exemplo)
- Arquivos:
  - `Sources/DesignSystemUIKit/Components/ListContent/DSUIListContentProps.swift`
  - `Sources/DesignSystemUIKit/Components/ListContent/DSUIListContent.swift`
  - `Sources/DesignSystemUIKit/Components/ListAction/DSUIListAction.swift`
  - `Sources/DesignSystemUIKit/Components/ListSelect/DSUIListSelect.swift`
- Docs:
  - `docs/lists/ListContent.md`
  - `docs/lists/ListAction.md`
  - `docs/lists/ListSelect.md`

---

# `flutter analyze` falha em caminhos com caracteres não ASCII

## Confidence

🟡 **Validado em laboratório / POC**

- Bug reproduzido em projeto mínimo e causa localizada no código do SDK.
- Correção definitiva depende do upstream (Flutter); não validada.

## Contexto

Projeto Flutter (`dinna-flutter`) dentro de um caminho com caractere não ASCII
(ex.: `~/Projetos/Pós/…`).
Flutter 3.47.7 stable / Dart 3.13.5, macOS arm64. `flutter analyze` abortava;
`flutter test` e `dart format` funcionavam normalmente.

Sintoma (stderr do analysis server):

```
FormatException: Unexpected end of input (at character N)
...LspByteStreamServerChannel._readMessage (lsp_byte_stream_channel.dart:96)
```

## Investigação

| Experimento | Resultado |
|---|---|
| Projeto mínimo em pasta `ascii/` → `flutter analyze` | `No issues found!` |
| Mesmo projeto em pasta `acentó/` → `flutter analyze` | `FormatException: Unexpected end of input` |
| Pasta `acentó/` → `dart analyze` | `No issues found!` |
| Projeto real copiado para caminho ASCII → `flutter analyze` | Mesmo resultado de `dart analyze` no caminho original |

**Fato:** a falha depende apenas de caractere não ASCII no caminho e só ocorre
no `flutter analyze`.

## Causa raiz

**Fato** (código do SDK): `packages/flutter_tools/lib/src/dart/analysis.dart`

```dart
_process?.stdin.write('Content-Length: ${message.length}\r\n\r\n$message');
```

`String.length` conta unidades UTF-16; o protocolo LSP exige `Content-Length`
em **bytes UTF-8**. O caminho do projeto vai no `initialize`
(`rootUri`/`workspaceFolders`). Cada `ó` ocupa 1 unidade UTF-16 e 2 bytes
UTF-8 → o header declara menos bytes do que o enviado → o servidor corta o JSON
→ `Unexpected end of input`.

`dart analyze` não passa por esse cliente LSP do `flutter_tools`, por isso não
falha.

## Hipóteses descartadas

- **Projeto/código inválido:** descartado — projeto mínimo `void main() {}` reproduz.
- **Cache corrompido / `pub get`:** descartado — reproduz em pasta recém-criada.
- **Lints/`analysis_options.yaml`:** descartado — projeto mínimo não tem.

## Solução adotada (workaround)

- Localmente, em caminho com acento: `dart analyze --fatal-infos`
  (mesmos diagnósticos para código Dart; inclui o `analysis_options.yaml`).
- CI roda `flutter analyze --fatal-infos` normalmente (caminho ASCII no runner).
- **Não** renomear pastas do usuário nem patchar o SDK para esconder a falha.

## Lacunas

- Não foi aberta/encontrada issue upstream (busca por termos óbvios em
  `flutter/flutter` sem resultado). Correção esperada:
  `utf8.encode(message).length`.
- Não verificado em Linux/Windows; a causa é independente de SO (inferência).

## Lições aprendidas

- `FormatException: Unexpected end of input` em canal LSP indica, antes de tudo,
  divergência entre `Content-Length` e bytes reais — suspeitar de texto não ASCII.
- Isolar com projeto mínimo em dois caminhos (ASCII × não ASCII) prova a causa
  em segundos.

## Recomendações futuras

- Ao criar projetos, preferir caminhos ASCII.
- Ao atualizar o Flutter, reexecutar o experimento ASCII × `acentó/` antes de
  remover o workaround da documentação do projeto.

## Referências

- `~/development/flutter/packages/flutter_tools/lib/src/dart/analysis.dart` (`_writeMessage`)
- Projeto afetado: `jeancarlosaps/dinna-flutter` (README, seção de qualidade)

---

# TypeScript 7 incompatível com typescript-eslint 8

## Confidence

🟡 **Validado em laboratório / POC**

- Restrição lida diretamente dos metadados do npm; projeto validado com TS 6.0.

## Contexto

Fundação do `dinna-api` (Node + Fastify) em 2026-10-16. `npm view typescript`
retornava `latest: 7.0.2` (port nativo em Go). O lint usa `typescript-eslint`.

## Investigação

**Fato:** `npm view typescript-eslint@8.71.2 peerDependencies`

```json
{ "eslint": "^8.57.0 || ^9.0.0 || ^10.0.0", "typescript": ">=4.8.4 <6.1.0" }
```

Instalar `typescript@latest` (7.x) viola a peer dependency: o parser do
typescript-eslint depende da API de compilador em JS, que o TS 7 não oferece
da mesma forma (inferência a partir do range declarado).

## Causa raiz

`latest` do npm aponta para uma major que o ecossistema de lint ainda não
suporta. Usar "a versão mais recente" sem checar peer deps quebra o lint.

## Solução adotada

- Fixar `typescript@6.0.3` (`--save-exact`) junto com `typescript-eslint@8.71.2`.
- Validação: `npm run lint`, `npm run typecheck`, `npm test`, `npm run build`
  verdes local e na CI (`jeancarlosaps/dinna-api`, run 38968386931).

## Lacunas

- Não testado se o typescript-eslint funciona "por acaso" com TS 7 ignorando o
  peer; irrelevante enquanto o range oficial exclui a versão.

## Lições aprendidas

- Antes de escolher a versão de uma ferramenta central (TypeScript, Kotlin,
  Swift), conferir `peerDependencies`/compatibilidade das ferramentas que
  dependem dela — não apenas `dist-tags.latest`.

## Recomendações futuras

- Revisar o pin quando o typescript-eslint anunciar suporte a TS 7
  (`npm view typescript-eslint peerDependencies`).

## Referências

- `npm view typescript-eslint peerDependencies`
- `npm view typescript dist-tags`
- Projeto: `jeancarlosaps/dinna-api` (`package.json`, README)

---

# Ignore global oculta arquivos de agentes em repositórios autorizados

## Confidence

🟢 **Validado em produção**

- Diagnosticado e contornado na publicação de `jeancarlosaps/premium-readme-template`
  (2026-10-16); CI verde com os arquivos rastreados.

## Contexto

Repositório novo cujo **assunto** são instruções para agentes, com
`git config ai-guard.allowArtifacts true` para versionar `CLAUDE.md`,
`AGENTS.md`, `.claude/skills/` e `.cursor/rules/`.

Sintomas:

- `git status --short` não listava esses arquivos como untracked.
- O validador do projeto (baseado em `git ls-files --cached --others --exclude-standard`)
  contava 16 arquivos Markdown em vez de 20 e não validava os ignorados.
- Nenhum erro: os arquivos simplesmente "não existiam" para o Git.

## Investigação

```bash
git status --short --ignored          # aparecem como "!!"
git check-ignore -v AGENTS.md CLAUDE.md .cursor/rules/x.mdc .claude/skills/x/SKILL.md
# /Users/<user>/.config/git/ignore:10:AGENTS.md   AGENTS.md
# /Users/<user>/.config/git/ignore:2:.claude       .claude/skills/x/SKILL.md
```

**Fato:** a regra vem de `~/.config/git/ignore`, o ignore global que o
`dev-env init` configura (`bootstrap/lib/git.sh`, `bootstrap/commands/init.sh`).

## Causa raiz

Dois mecanismos independentes:

| Mecanismo | Escopo | Efeito |
|---|---|---|
| `ai-guard.allowArtifacts` | hooks (`pre-commit`) | **permite** commitar artefatos de IA |
| `~/.config/git/ignore` | Git (status, add, ls-files) | **esconde** os mesmos arquivos |

Liberar o hook não desliga o ignore. O Git só deixa de aplicar uma regra de
ignore a um arquivo depois que ele está **rastreado**.

## Solução adotada

- Adicionar os arquivos autorizados explicitamente, um a um:
  `git add -f AGENTS.md CLAUDE.md .claude/skills/<skill>/SKILL.md .cursor/rules/<rule>.mdc`.
- Conferir que entraram: `git ls-files AGENTS.md CLAUDE.md .claude .cursor`.
- Arquivos locais do mesmo diretório (ex.: `.claude/launch.json`) continuam
  ignorados — `git add -f` é por caminho, nunca por diretório inteiro.
- **Não** alterar o ignore global: ele protege todos os outros repositórios.

## Hipóteses descartadas

- **Arquivos não salvos / caminho errado:** descartado — existiam em disco;
  `git check-ignore -v` apontou a regra.
- **Ignore do projeto:** descartado — `.gitignore` do repo não continha as entradas.

## Lacunas

- Contribuidores com ignore global semelhante enfrentam o mesmo problema ao
  criar *novos* arquivos desse tipo; para arquivos já rastreados não há efeito.

## Lições aprendidas

- Arquivo "sumido" do `git status` → `git check-ignore -v <arquivo>` antes de
  qualquer outra hipótese; mostra arquivo e linha da regra.
- `git add -f` só para arquivos **explicitamente autorizados**, nomeados um a
  um, em repositórios com `ai-guard.allowArtifacts true`.
- Ferramentas que listam arquivos via `git ls-files --exclude-standard`
  (validadores, linters, geradores) ignoram silenciosamente esses arquivos até
  o primeiro `git add -f`. Rodar a validação **depois** de rastrear.

## Recomendações futuras

- Em repositórios autorizados, incluir no checklist pré-commit:
  `git status --short --ignored` e `git check-ignore -v` dos artefatos esperados.

## Referências

- `~/.config/git/ignore`; `bootstrap/lib/git.sh`; `bootstrap/commands/init.sh`
- PR #3 (`fix/global-ignore-agent-rule-files`) — ampliação do ignore global
- Projeto: `jeancarlosaps/premium-readme-template` (`scripts/validate-readme.mjs`)

---

# Falha de hook não interrompe sequência de comandos Git

## Confidence

🟡 **Validado em laboratório / POC**

- Incidente real observado e recuperado antes do push; comportamento do shell
  reproduzido isoladamente.

## Contexto

Publicação de `jeancarlosaps/premium-readme-template`. Cinco commits temáticos
foram criados em **um único comando** (`git add … ; git commit … ; git add … ; …`),
precedidos de `set -e`, executado pela ferramenta de shell do agente.

O hook `commit-msg` do ai-guard bloqueou o **terceiro** commit (corpo da
mensagem citava um nome de ferramenta). A sequência **continuou**:

1. os arquivos do commit 3 permaneceram staged;
2. o `git add` seguinte acrescentou os arquivos do commit 4;
3. o commit 4 saiu com os arquivos dos dois escopos, sob a mensagem do 4.

Nenhum erro aparente no fim da execução — só a mensagem do hook no meio da saída.

## Investigação

| Experimento | Resultado |
|---|---|
| Na ferramenta de shell do agente: `set -e; false; echo AFTER` | `AFTER` impresso — **continuou** |
| `zsh -c 'set -e; false; echo x'` | parou, exit 1 |
| `bash -c 'set -e; false; echo x'` | parou, exit 1 |
| `zsh -c 'eval "set -e; false; echo x"'` | parou, exit 1 |
| `git show --name-only HEAD~1` após o incidente | commit 4 continha 12 arquivos (4 do escopo 3 + 8 do 4) |

**Fato:** `set -e` não foi respeitado no ambiente de execução do agente, embora
funcione em `zsh`/`bash` invocados diretamente.

## Causa raiz

Comandos encadeados com `;` (ou quebra de linha) dependem de `set -e` para
parar. Quando o shell de execução ignora o `errexit`, uma falha de commit não
interrompe a sequência e o **staging acumulado** contamina o commit seguinte.

## Hipóteses descartadas

- **Hook não retornou erro:** descartado — o commit 3 não existe no histórico;
  o hook imprimiu o bloqueio.
- **`set -e` não funciona no zsh:** descartado — funciona em `zsh -c`.

## Solução adotada (recuperação)

Commits ainda **não publicados**, working tree sem outras alterações:

1. Inspecionar antes de agir: `git log --oneline`, `git show --name-only` de
   cada commit afetado, `git status`.
2. Confirmar que nada foi enviado: `git status -sb` sem upstream / `origin/main`
   inexistente.
3. `git reset <último-commit-correto>` (**misto**: desfaz commits, mantém
   arquivos no disco; nada é perdido).
4. Recriar os commits com cada etapa dependente da anterior via `&&`.
5. Revalidar: `git show --name-only` por commit, validador, só então push.

## Lacunas

- Mecanismo exato pelo qual o wrapper de shell do agente neutraliza `errexit`
  não identificado (hipótese: execução dentro de contexto em que o POSIX
  suspende `errexit`, como condição de `if`/`||`).

## Lições aprendidas

- **Nunca confiar em `set -e`** dentro de ferramentas de execução de agentes.
  Dependência entre comandos se expressa com `&&` (ou checagem explícita de
  `$?`/`|| exit 1` por etapa).
- Uma falha de `git commit` deixa o índice staged; o próximo `git add` + `commit`
  herda tudo.
- Recuperação de commits locais: `reset` **misto**, nunca `--hard`, e só depois
  de confirmar que o histórico não foi publicado e que o working tree não tem
  trabalho alheio. Commits já publicados: não reescrever — corrigir com novo commit.

## Recomendações futuras

- Preferir um commit por chamada de ferramenta, ou blocos inteiros encadeados
  com `&&`.
- Após qualquer sequência de commits: `git log --format='%h %s' -n <N>` e
  `git show --name-only` de cada um **antes** do push.

## Referências

- Hooks: `git/hooks/commit-msg`, `git/hooks/lib/ai-guard.sh`
- Projeto: `jeancarlosaps/premium-readme-template` (histórico de `main`)

---

# Automação bem-sucedida não prova resultado correto

## Confidence

🟢 **Validado em produção**

- Checklist aplicado na publicação de `jeancarlosaps/premium-readme-template`;
  detectou o commit contaminado descrito em
  [Falha de hook não interrompe sequência de comandos Git](#falha-de-hook-não-interrompe-sequência-de-comandos-git).

## Contexto

Ferramentas de agente devolvem a saída do **último** comando. Uma sequência
pode terminar com sucesso aparente enquanto uma etapa intermediária falhou ou
produziu estado diferente do esperado.

## Lições aprendidas

Verificar o **estado**, não a ausência de erro. Depois de cada etapa:

| Verificar | Comando | Esperado |
|---|---|---|
| Exit code de cada etapa | `cmd && echo ok` / `$?` | 0 em todas, não só na última |
| Working tree | `git status --short` (e `--ignored` quando houver artefatos) | só o previsto |
| Staged | `git diff --cached --name-only` | exatamente o escopo do commit |
| Histórico | `git log --format='%h %an <%ae> %s'`; `git show --name-only <sha>` | commits, autoria e arquivos corretos |
| Diff final | `git diff --stat origin/<BASE>...HEAD` | nenhum arquivo fora do escopo |
| Estado remoto | `git rev-parse HEAD origin/<branch>`; contagem de arquivos via `gh api …/git/trees/<branch>?recursive=1` | local = remoto |
| CI | `gh run list -R <owner>/<repo> --limit 1` + log do job | `completed success` **e** os passos esperados no log |

Exemplo do log da CI: conferir que o validador imprimiu `PASS` e que nenhuma
checagem foi pulada (ex.: aviso de ferramenta ausente), não apenas o ✓ verde.

## Recomendações futuras

- Relatórios de entrega citam a evidência de cada verificação (SHA, linha do
  log, contagem), não apenas "concluído".

## Referências

- `ai/shared/AGENTS.md` — *Fluxo obrigatório antes de QUALQUER operação Git*

---

# Configuração global de agentes: o que cada ferramenta lê fora do projeto

## Confidence

🟡 **Validado em laboratório / POC**

- Mecanismo testado em sandbox (`HOME` isolado) e aplicado na máquina de referência; comportamento das ferramentas conforme a documentação oficial consultada em 2026-10-17.

## Contexto

As regras compartilhadas chegavam aos projetos pelos links do manifesto, mas os links globais (`~/.claude/CLAUDE.md`, `~/.cursor/rules/*.mdc`) tinham sido criados à mão: uma máquina nova não os recebia, e um deles ficou quebrado quando a regra de destino foi removida, sem que o `doctor` percebesse.

## Investigação

| Ferramenta | Documentação oficial | Conclusão |
|---|---|---|
| Claude Code | `~/.claude/CLAUDE.md` é a memória de escopo de usuário; imports `@~/…` são suportados (até 4 níveis) | Um link para `ai/shared/.claude/CLAUDE.md` vale em qualquer repositório |
| Cursor | Regras em arquivo só por projeto (`.cursor/rules/*.mdc`, `AGENTS.md`); regras globais são *User Rules* na interface, sem caminho de arquivo | `~/.cursor/rules/` não é mecanismo documentado; não automatizar |

## Causa raiz

Links globais fora do manifesto: sem declaração, não há instalação reproduzível, diagnóstico nem remoção segura.

## Solução adotada

- Seção `machine:` no `manifest/links.yaml`, com o mesmo esquema dos links de perfil e `target` relativo ao `$HOME`, aplicada pelo `dev-env init` com o mesmo `link_apply`.
- `conflict: skip`: arquivo pessoal nunca é substituído; o `doctor` avisa.
- `state/machine-links` registra o que a máquina recebeu; um link retirado do manifesto só é removido se ainda for symlink para o `dev-env`.
- Cursor: regras por projeto (`dev-env project`) e, fora deles, uma linha manual nas User Rules.

## Lições aprendidas

- Antes de automatizar um caminho de configuração de ferramenta, confirmar na documentação atual que ele é lido; caminho "que parece funcionar" vira configuração morta.
- Todo link criado pelo ambiente precisa estar declarado, para ser recriável, auditável e removível.

## Recomendações futuras

- Reavaliar quando o Cursor documentar um local de arquivo para regras globais.

## Referências

- `manifest/links.yaml` (`machine:`), `bootstrap/commands/init.sh` (`_init_machine_links`), `bootstrap/commands/doctor.sh` (`_doctor_machine`)
- <https://code.claude.com/docs/en/memory>
- <https://cursor.com/docs/context/rules>

---

# CocoaPods com Xcode 26: RxSwift congelado na 6.9.0 e script sandboxing

## Confidence

🟡 **Validado em laboratório / POC**

- Projeto novo compilado, testado e executado no simulador; CI no GitHub Actions verde após a correção de sandboxing.
- Correção integrada na branch de integração do projeto; ainda sem uso prolongado.

## Contexto

Projeto UIKit novo com CocoaPods obrigatório (Alamofire, RxSwift, RxCocoa, Kingfisher, SwiftLint).
Xcode 26.5 (17F42), Swift 6.3.2 em Swift 5 language mode, CocoaPods 1.16.2 (xcodeproj 1.27.0),
deployment target iOS 16.0, simulador iOS 26.5, pods como frameworks dinâmicos (`use_frameworks!`).
CI: GitHub Actions `macos-26` com o mesmo Xcode e a mesma versão do CocoaPods. Verificado em 2026-10-17 e 2026-10-18.

## Investigação

| Experimento | Resultado |
|---|---|
| Índice do CDN do CocoaPods para RxSwift/RxCocoa/RxRelay | Última versão publicada: 6.9.0 (fev/2025); 6.10.x existe só via SPM |
| Notas do RxSwift 6.10.0 | Suporte a CocoaPods oficialmente descontinuado |
| Blog do CocoaPods | Trunk deixa de aceitar novas versões em 2026-12-02; builds existentes continuam |
| `pod install` em projeto com pastas sincronizadas (`objectVersion = 77`) | Integração concluída sem converter grupos |
| `pod install` com repositório CDN local antigo | `None of your spec sources contain a spec satisfying ...`; resolvido com `pod repo update trunk` |
| Build sem ajustes | 8 avisos de deployment target 9.0/10.0 (mínimo do Xcode 26 é 12.0) e 4 avisos de `Sendable` do Alamofire derivados do mesmo alvo baixo |
| `post_install` com `IPHONEOS_DEPLOYMENT_TARGET = 16.0` nos pods | Os 12 avisos somem; surge 1 aviso de API depreciada do RxCocoa, esperado com alvo maior |
| RxSwift 6.9.0 com Swift 6.3 | Compila; 4 avisos `weak variable ... never mutated` (corrigidos só na 6.10) |
| Build local com `ENABLE_USER_SCRIPT_SANDBOXING = YES` e DerivedData em `/tmp` | Fases `[CP]` concluídas; app executa no simulador |
| Mesmo commit na CI, DerivedData dentro do workspace | `[CP] Embed Pods Frameworks` falha: `Sandbox: rsync deny(1) file-write-create .../MarketWatch.app/Frameworks/Alamofire.framework/Alamofire.bundle`, `_CodeSignature` e `.Alamofire.XXXXXX` |
| Saídas que a fase declara (`Pods-<target>-frameworks-${CONFIGURATION}-output-files.xcfilelist`) | Cada `*.framework` está declarado; o sandbox libera o caminho declarado, não o conteúdo criado dentro dele |
| Tentativa de resolver declarando entradas e saídas | Insuficiente: o `rsync` grava em temporários de nome aleatório (`mkstemp`) e a fase é regenerada a cada `pod install` |
| `ENABLE_USER_SCRIPT_SANDBOXING = NO` só no target do app (Debug e Release) | CI verde: `pod install --deployment`, SwiftLint estrito, build e Swift Testing |
| Mesma configuração com fase do SwiftLint (binário do pod) | `Sandbox: swiftlint deny file-read-data` no binário e no `.swiftlint.yml` |
| Fase do SwiftLint com binário, config e pastas de código em `inputPaths`, mais `--no-cache` | Lint executa dentro do sandbox, lê subpastas e detecta violação inserida de propósito |

## Causa raiz

- RxSwift via CocoaPods parou na 6.9.0 por decisão do projeto, alinhada ao trunk somente leitura.
- Podspecs antigos declaram deployment targets abaixo do mínimo aceito pelo Xcode 26.
- O script sandboxing só permite à fase ler o que ela declara como entrada; o SwiftLint lê a árvore de código e o próprio config.
- Na escrita, o sandbox libera apenas os caminhos declarados como saída. A fase de embed gerada pelo CocoaPods copia diretórios inteiros com `rsync`, criando conteúdo e temporários que não podem ser declarados.
- **Inferência:** o build local passou porque o sandbox permite escrita em `/tmp`; mesmo projeto e mesma configuração, resultado diferente apenas pelo local do DerivedData.

## Hipóteses descartadas

- **Pastas sincronizadas incompatíveis com CocoaPods:** descartado no `pod install` real.
- **Desligar o sandboxing é necessário para o SwiftLint:** descartado; declarar entradas basta para a fase do SwiftLint.
- **Declarar entradas e saídas resolve a fase de embed do CocoaPods:** descartado na CI; os temporários do `rsync` não são declaráveis e a fase é gerada pelo CocoaPods.

## Solução adotada

- Fixar RxSwift/RxCocoa em `6.9.0` e travar tudo no `Podfile.lock`.
- `post_install` alinhando o deployment target dos pods ao do app.
- `ENABLE_USER_SCRIPT_SANDBOXING = NO` apenas nas configurações Debug e Release do target do app, que contém a fase de embed. Projeto e target de testes mantêm `YES`; scripts gerados e dependências inalterados.
- Fase do SwiftLint com `inputPaths` (binário, config, pastas de código) e `--no-cache`; com o sandboxing desligado no target do app, essas entradas deixaram de ser obrigatórias, mas continuam corretas.
- **Trade-off de segurança:** as fases de script do target do app passam a rodar sem o sandbox do Xcode e podem ler e escrever fora das entradas e saídas declaradas. A mitigação é restringir a mudança a um target e revisar fases de script novas ou alteradas.
- Avisos restantes de terceiros documentados, não suprimidos.

## Lacunas

- Execução em runtime iOS 16 não validada (apenas compilação).
- Comportamento após 2026-12-02 não observado.
- Diretórios em `inputPaths` também entram na análise de dependências do Xcode; impacto em builds incrementais grandes não medido.
- Validado apenas para a combinação observada (CocoaPods 1.16.2, frameworks dinâmicos, Xcode 26.5). Não verificado com linkagem estática nem com versões futuras do CocoaPods.
- A permissão de escrita em `/tmp` dentro do sandbox não foi confirmada no perfil do sandbox; é inferência pela diferença de resultado.

## Lições aprendidas

- Antes de adotar uma dependência via CocoaPods em 2026, confirmar no índice do CDN qual é a última versão realmente publicada; o GitHub pode estar à frente.
- Aviso de alvo abaixo do mínimo nos pods se resolve no `post_install`, sem tocar em podspecs.
- Diante de bloqueio de sandbox em fase de script, declarar entradas e saídas primeiro; isso não cobre scripts de terceiros que copiam árvores de diretórios com arquivos temporários, como o embed do CocoaPods.
- Build local com DerivedData em `/tmp` pode esconder falhas de sandbox; validar com o DerivedData padrão ou na CI. `/tmp` não é solução.
- Desligar o sandboxing é decisão por target, com evidência da falha, e não regra geral para projetos com CocoaPods.

## Recomendações futuras

- Em projeto novo sem exigência de CocoaPods, preferir SPM.
- Reavaliar a pilha CocoaPods após a mudança do trunk e a cada nova versão do Xcode.

## Referências

- Projeto: `jeancarlosaps/marketwatch-ios` (`Podfile`, `Podfile.lock`, fase SwiftLint no `project.pbxproj`, ADR-001)
- Investigação da falha na CI e correção: <https://github.com/jeancarlosaps/marketwatch-ios/pull/2>
- <https://blog.cocoapods.org/CocoaPods-Specs-Repo/>
- <https://github.com/ReactiveX/RxSwift/releases/tag/6.10.0>

---

# Armazenamento local no macOS — artefatos de build, simuladores e caches de agentes

## Confidence

🟡 **Validado em laboratório / POC**

- Incidente real de falta de espaço durante builds e testes iOS; medições feitas antes e depois de cada limpeza.
- Regras ainda sem aplicação prolongada.

## Contexto

Agentes executando builds e testes iOS repetidamente no macOS (Xcode 26.5, simulador iOS 26.5), em máquina com pouco espaço livre. O espaço livre caiu de mais de 15 GiB para cerca de 1,8 GiB, e uma rodada de testes falhou por falta de disco.

## Investigação

| Observação | Evidência |
|---|---|
| Diretórios temporários de build e testes no `/private/tmp` | 37 diretórios, cerca de 19,6 GiB, 36 criados no mesmo dia; a remoção recuperou cerca de 20 GiB livres |
| Clones de testes paralelos em `~/Library/Developer/XCTestDevices` | 7 clones de 4,6 GiB cada pelo `du` (32 GiB); removidos com `xcrun simctl --set ~/Library/Developer/XCTestDevices delete all`, o espaço livre **não mudou** |
| Simuladores de um runtime já removido | 12 dispositivos `unavailable`; `xcrun simctl delete unavailable` reduziu o `CoreSimulator` de 12 para 8,4 GiB pelo `du`, sem ganho mensurável no `df` |
| Falha de testes com pouco disco | `Failed to clone device ... stuck in creation state` com cerca de 1,8 GiB livres; a mesma suíte passou em série (`-parallel-testing-enabled NO`) |

## Causa raiz

- Cada execução criava um DerivedData ou resultado novo em diretório temporário, sem reaproveitamento nem descarte ao final da tarefa.
- Testes paralelos clonam o simulador; com pouco espaço, a clonagem falha antes dos testes rodarem.
- **Fato:** clones de simulador são clones APFS (cópia sob demanda). O `du` soma o tamanho lógico de cada clone, mas os blocos físicos são compartilhados; remover clones quase não libera espaço real.

## Hipóteses descartadas

- **Os clones de `XCTestDevices` eram o principal consumo:** descartado; a remoção de 32 GiB lógicos não alterou o espaço livre.
- **A falha de testes vinha do código:** descartado; a suíte passou sem paralelismo no mesmo commit.

## Solução adotada

- Remoção dos diretórios temporários criados pelas próprias tarefas, após confirmar que não estavam em uso.
- Remoção de clones e simuladores indisponíveis pelo `simctl`, preservando runtimes e simuladores em uso.
- Rodadas locais em série no simulador existente, com a CI como validação principal.

## Ajustes posteriores

Segundo incidente (Xcode 27.2, runtimes iOS 26.5 e 27.2): o disco chegou a 0 livre (`ENOSPC`) e nem comandos de shell rodavam. Medições com `df` antes e depois de cada passo.

| Observação | Evidência |
|---|---|
| Runtime de simulador sem uso | Nenhum dispositivo do runtime tinha sido iniciado (`xcrun simctl runtime list -v` sem `Last Used At`). `xcrun simctl runtime delete <id>` liberou 7,9 GB no `df`; o outro runtime e o simulador em uso seguiram intactos |
| Runtimes ficam fora de `~/Library` | Imagens em `/System/Library/AssetsV2/com_apple_MobileAsset_iOSSimulatorRuntime`, montadas como volumes somente leitura. Não aparecem no `du` da pasta do usuário |
| Montagem virtual do CoreDevice | `~/Library/Developer/CoreDevice/DeviceFS` é um sistema de arquivos `devicefs` do aparelho conectado. O `du` contou 29 GB ali sem ocupar o disco; `du -x` e `mount` confirmam |
| Cache de editor por versão | O editor baseado em VS Code mantinha 13 diretórios em `CachedData`, um por versão instalada; só o da versão atual (`commit` em `product.json`) estava em uso. Remover os antigos e logs de sessões encerradas, com o editor aberto, liberou cerca de 0,5 GB |
| Caches de agentes em uso | Runtime de agente (~1,6 GB) e imagem de VM de agente (~11 GB) eram atuais e estavam em uso; nada descartável. Sem mecanismo oficial de limpeza para a VM |
| Diferença entre `df` e `du` | Cerca de 75 GB usados não apareceram no `du` sem privilégio (áreas protegidas pelo macOS). Sem snapshots locais (`tmutil listlocalsnapshots /`) e com espaço purgável desprezível |

Decisões: área de rascunho opcional por agente, configurada por `DEV_SCRATCH_DIR` (na máquina do incidente, um SSD externo), e regra de espaço no `AGENTS.md`. Os limites numéricos passaram a ser personalizáveis; ver política atual em `ai/shared/docs/worktrees-and-storage.md`.

## Ajustes posteriores (terceiro incidente)

Em outra máquina macOS com SSD interno pequeno (~228 GiB) e volume externo APFS quase vazio, o espaço livre ficou em torno de 11–12 GiB (estado de atenção). Medições com `df` e inventário por categoria:

| Observação | Evidência |
|---|---|
| Imagem de VM de agente de desktop | ~11 GiB em pacote de VM local; processo do app ausente no momento da auditoria; remoção exige autorização (pode ser recriada, mas é pesada) |
| Base de estado do editor | Banco `state.vscdb` na casa de ~2,5 GiB; sensível — não limpar com o editor aberto |
| Dois simuladores iOS com dados densos | ~4,9 GiB e ~4,5 GiB; demais dispositivos ~17 MiB cada; `simctl delete unavailable` quase não alterou o `df` |
| Worktrees de um app Flutter | Vários checkouts no volume externo para PRs já mergeados, working trees limpas; um ainda tinha worker de agente ativo — PR mergeado ≠ checkout descartável |
| `DEV_SCRATCH_DIR` ausente | Volume externo com pasta de rascunho já criada, mas a variável não estava no shell; builds Flutter grandes ainda caíam no SSD interno |
| Artefatos reconstruíveis no disco interno | Diretório `build/` de um checkout Flutter (~0,6 GiB) e logs antigos de editor/agente; remoção por caminho exato elevou o livre de ~11 para ~12 GiB |

Decisões: política proprietária de worktrees e armazenamento (`ai/shared/docs/worktrees-and-storage.md`); limites padrão 20 / 10 GiB via `DEV_STORAGE_*`; script somente leitura `scripts/storage-audit.sh`; reutilização obrigatória de checkout em tarefas sequenciais.

## Ajustes posteriores (espaço não explicado entre `du` e o volume)

Investigação somente leitura (`df`, `diskutil`, `du`, `stat`, `lsof`, `sudo` só para leitura) de uma diferença grande entre o consumo do volume Data e o que o `du` enxergava. Fatos verificados, reproduzíveis em qualquer macOS com APFS:

- **Lógico × alocado.** Arquivos `dataless` do iCloud Drive mostram o tamanho lógico em `ls`/`find -size`, mas `stat -f "%z %b %Sf"` revela 0 blocos e a flag `dataless`: não ocupam o SSD.
- **Clones, montagens e snapshots.** Soma dos blocos por arquivo acima do consumo do volume (`diskutil info`) não comprova clones: montagens virtuais dentro da árvore também inflam a soma (ver o caso do CoreDevice acima). Restringir a contagem ao volume (`du -x`, `find -xdev`) e conferir `mount`; só então tratar o excesso como blocos compartilhados (clones APFS). Uma atualização do macOS já preparada mantém versões `current` e `proposed` no Preboot e um snapshot `com.apple.os.update-MSUPrepareUpdate`; os snapshots `com.apple.os.update-*` ficam no volume System, não no Data. JARs clonados mantêm a data de criação da origem; para saber o que uma operação criou, avaliar a data de criação (`stat -f %SB`) da pasta que os contém.
- **`sudo` não basta.** Mesmo como root, áreas protegidas pelo TCC (Mail, Messages, Safari, Group Containers, parte de Containers, `.Spotlight-V100`, dados protegidos de outras contas) retornam `Operation not permitted`. Medir essas áreas exige Acesso Total ao Disco para o processo que executa a auditoria.
- **Arquivos apagados mas abertos.** `lsof +L1` repete o mesmo inode em vários descritores; a soma bruta pode superestimar o valor real várias vezes. Deduplicar por dispositivo+inode.
- **Outras contas logadas** em segundo plano consomem o mesmo volume e só aparecem, agregadas, com `sudo`.
- **Diagnóstico com efeito colateral.** `softwareupdate -l` acionou scan e download de catálogo no `softwareupdated`/`mobileassetd`. Abrir uma IDE para usar seu gerenciador de SDK reabriu o último projeto e iniciou Gradle sync, recriando GBs de cache em minutos.
- **Dados de ferramentas de IA.** O banco de estado de um editor baseado em VS Code era quase todo histórico de agente/chat, com `freelist_count` desprezível (`VACUUM` não ajudaria). A VM local de um agente de desktop tinha a imagem base com hash igual ao publicado pelo fornecedor, mas os dados de sessão ficam em arquivos separados, sem backup conhecido.
- **Dependência real × `PATH`.** Um SDK Flutter fora do `PATH` era o usado pelo projeto: `android/local.properties`, `ios/Flutter/Generated.xcconfig` e `.dart_tool/package_config.json` apontavam para ele.

Decisões: históricos, sessões, memórias, checkpoints e configurações de ferramentas de IA são preservados; só sai runtime ou cache comprovadamente regenerável e sem uso. Na dúvida (AVD ainda registrado, VM com dados de sessão), preservar.

## Lacunas

- Não medido quanto do espaço físico dos simuladores é compartilhado com o runtime.
- A liberação de blocos no APFS pode ser assíncrona; medições foram feitas segundos após cada remoção.
- Claude Desktop (3.6556.1+): a documentação oficial aponta
  Settings → This computer → System → Manage Storage (ou `/storage`)
  para limpar sessões inativas no dispositivo. Não há procedimento
  oficial documentado para apagar seletivamente `rootfs.img` /
  `sessiondata.img` em `vm_bundles/`; preservar esses arquivos até
  haver guia oficial inequívoco ou autorização explícita.
- Quanto do Preboot é liberado após instalar uma atualização já
  preparada (blocos compartilhados entre `current` e `proposed` não
  medidos).

## Lições aprendidas

1. Verificar o espaço livre (`df`) antes de build ou testes; a margem e os limites estão no `AGENTS.md` e em `ai/shared/docs/worktrees-and-storage.md`.
2. Medir o efeito de uma limpeza com `df` antes e depois; o `du` superestima diretórios com clones APFS.
3. Reutilizar um DerivedData por projeto ou tarefa, em vez de criar um diretório novo a cada execução.
4. Evitar testes paralelos e clonagem de simuladores sem necessidade real; preferir o simulador já disponível.
5. Não criar nem baixar runtimes sem necessidade.
6. Não repetir testes já aprovados quando não houve mudança relevante; reutilizar resultados e priorizar a CI quando apropriado.
7. Artefatos temporários têm ciclo de vida definido: criação, reutilização e descarte ao final da tarefa que os criou, desde que não estejam em uso.
8. Preservar screenshots, logs e resultados necessários como evidência.
9. Nunca usar `rm -rf` genérico em DerivedData, `CoreSimulator` ou diretórios de desenvolvimento; preferir `xcrun simctl` (por exemplo `delete unavailable` ou `--set <device set> delete`).
10. Não apagar preferências, sessões, históricos ou projetos do usuário.
11. Em falha ambiental (por exemplo, clonagem de simulador), diagnosticar a causa antes de repetir builds.
12. Não criar automações de limpeza sem necessidade comprovada.
13. Antes de culpar um diretório, conferir se é montagem (`mount`, `du -x`); antes de concluir que há espaço escondido, verificar snapshots locais e espaço purgável.
14. Remover runtimes de simulador só pelo `simctl runtime delete`, depois de confirmar que nenhum dispositivo dele está em uso.
15. Em caches de editor e agentes, remover apenas o que pertence a versões ou sessões encerradas, sem fechar a ferramenta de outro agente.
16. Tarefa sequencial reutiliza o checkout; worktree extra só com paralelismo ou isolamento real.
17. PR mergeado não autoriza remoção automática de worktree: conferir processo ativo, alterações e commits exclusivos.
18. Volume externo com pasta de rascunho só ajuda se `DEV_SCRATCH_DIR` estiver definida e o comando apontar caminhos explícitos para lá.
19. Antes de concluir que há espaço escondido, distinguir lógico de alocado (`stat -f "%z %b %Sf"`): `dataless` do iCloud não ocupa disco. Soma por arquivo acima do consumo do volume sugere clones, mas só depois de descartar montagens com `du -x` e `mount`.
20. Não prometer liberação integral do Preboot após instalar uma atualização preparada: `current` e `proposed` podem compartilhar blocos; medir o volume com `diskutil` antes e depois.
21. `sudo` não atravessa o TCC; registrar os caminhos bloqueados como inconclusivos em vez de estimá-los.
22. Deduplicar `lsof +L1` por dispositivo+inode antes de somar.
23. Em auditoria de disco, evitar comandos que baixam ou escrevem (`softwareupdate -l`) e não abrir IDE com reabertura de projeto ativa; usar o gerenciador de linha de comando da ferramenta ou deixar a ação para o usuário.
24. Histórico de agente não é cache: bancos de estado de editor, sessões e imagens com dados de sessão só saem por mecanismo oficial que comprove a preservação.
25. Ferramenta fora do `PATH` não é prova de órfã: conferir as referências absolutas geradas pelos projetos.

## Recomendações futuras

- Ao planejar uma tarefa com builds iOS, incluir a verificação de espaço e o destino dos artefatos no próprio plano.
- Reavaliar estas regras se o Xcode mudar a forma de clonar simuladores para testes paralelos.
- Rodar `scripts/storage-audit.sh` no repositório ativo antes de criar worktrees em máquinas com pouco disco.

## Referências

- `xcrun simctl help delete` (device sets e `unavailable`)
- `xcodebuild -help` (`-parallel-testing-enabled`, `-derivedDataPath`)

---

# Idempotência de criação: a identidade não expira, só o cache

## Confidence

🟠 **Hipótese forte**

- Architecture review de uma API Fastify + `node:sqlite` com cliente Flutter offline-aware, conferido contra o código real.
- Nada implementado ainda; sem validação em produção.

## Contexto

`POST` de criação com `Idempotency-Key` (UUID gerado no cliente). A chave, o hash do body e o snapshot da resposta eram gravados na mesma transação do pedido e apagados após 24 horas por uma purga global dentro do próprio `POST`. O cliente guardava a intenção localmente e deixava de reenviar perto do fim da janela, usando o próprio relógio.

## Investigação

| Observação | Evidência |
|---|---|
| A mesma chave cria um segundo pedido depois da retenção | Teste existente afirmava esse comportamento como contrato |
| A tabela de pedidos não guarda a chave | Schema; chave purgada é irrecuperável, "nunca recebida" e "já apagada" ficam indistinguíveis |
| O lookup da chave vem antes da validação de catálogo | Replay com produto indisponível devolve o snapshot |
| A validação de schema do framework roda antes do handler | Mudança incompatível no body responde 400 até para chave já commitada |
| O cliente apaga a intenção em qualquer 4xx diferente de 409 | Classificação de erro; o próximo envio gera chave nova |
| Driver síncrono, uma conexão, um processo | Transações nunca se intercalam; teste de concorrência in-process só prova serialização |

Proposta revisada: recibo durável em tabela separada, cache de 24 horas, `GET` de consulta e token de capacidade. Problemas comprovados: o `GET` sem body não consegue calcular conflito de payload; a purga dentro do `GET` transforma leitura em escrita; um 404 de consulta só significa "não commitado até agora"; não havia plano de rollback, e o código anterior volta a apagar identidades; o token não protegia nada porque a listagem de pedidos já era pública, e o novo 401 caía na classe de erro que apaga a intenção no cliente.

## Causa raiz

A janela de retenção era aplicada à identidade da intenção, não só ao snapshot da resposta. Expirar a identidade transforma "repetição" em "intenção nova" e permite outro pedido.

## Hipóteses descartadas

- **Consulta `GET` resolve a perda de resposta:** descartado; repetir o mesmo `POST` idempotente já recupera o resultado, e um 404 de consulta é instável (requisição ainda em leitura do body, chaves purgadas antes do deploy).
- **Folga no relógio do cliente equivale à garantia do servidor:** descartado; o relógio do aparelho não é o `created_at` gravado pelo servidor.
- **Token de capacidade é necessário para a consulta:** descartado enquanto a listagem de pedidos for pública.

## Solução adotada

Recomendação do review (não implementada):

- Não apagar a linha de idempotência; o snapshot fica junto e o replay é determinístico para sempre.
- Recuperação = repetir o mesmo `POST` com a mesma chave e o mesmo body; sem `GET` e sem token no MVP.
- Rollback floor: nenhuma versão implantada pode voltar a apagar identidades. Rollback abaixo desse piso só com cópia do banco e reinserção das linhas (`INSERT OR IGNORE`), que são imutáveis.
- Abandono local só para estados em que o servidor já não pode criar pelo mesmo identificador (conflito, estado inválido). Abandono de estado desconhecido exige cerca no servidor (`void` que grava tombstone) ou é risco aceito explicitamente.

## Ajustes posteriores

Primeira publicação com banco persistente (SQLite em volume, uma réplica, processo único): backup antes da migração, ensaio em cópia e validação estão em [Railway com SQLite em volume — publicar commit exato, backup e migração](#railway-com-sqlite-em-volume--publicar-commit-exato-backup-e-migração).

## Lacunas

- Topologia de deploy (processo único ou réplicas no mesmo volume) e comportamento de proxies que geram 4xx depois do commit.
- Procedimento de backup e restore: restaurar um backup antigo pode recriar um pedido já atendido.

## Lições aprendidas

1. Separar identidade de cache: a identidade da intenção nunca expira; só o snapshot de resposta pode expirar, e de preferência nem ele.
2. "Ausência de linha" só significa "não commitado" se nenhum código apagar identidades; documentar o epoch a partir do qual isso vale.
3. Chave já commitada nunca pode responder 4xx diferente de conflito; verificar a ordem lookup → validação e manter o schema do `POST` evolutivo e compatível.
4. Antes de criar código de erro novo no caminho idempotente, conferir como o cliente o classifica: um 4xx genérico pode apagar a intenção e gerar outra chave.
5. Consulta de estado não substitui retry idempotente; um 404 de consulta é uma foto, não uma decisão.
6. Mudança que deixa de apagar estado precisa de rollback floor: o código anterior apaga o que a versão nova passou a preservar.
7. Token de capacidade só tem valor se o mesmo dado não estiver exposto por outro endpoint.
8. Em driver SQLite síncrono, teste de concorrência real precisa de dois processos no mesmo arquivo.

## Recomendações futuras

- Ao revisar idempotência, mapear a matriz completa (chave ausente, presente com mesmo hash, hash divergente, estado inconsistente) e a classificação de cada resposta no cliente.
- Reavaliar o token de capacidade quando houver autenticação de cliente e a listagem deixar de ser pública.

## Referências

- RFC 9110 (semântica de métodos e idempotência)
- Draft IETF `httpapi-idempotency-key-header`
- SQLite: `BEGIN IMMEDIATE`, `PRAGMA synchronous`, `PRAGMA foreign_keys`

---

# Railway com SQLite em volume — publicar commit exato, backup e migração

## Confidence

🟢 **Validado em produção**

- Uma publicação real: API Node + Fastify + `node:sqlite` com banco em volume persistente, migração de schema na abertura do banco, dados preservados e conferidos antes e depois.
- Procedimento usado uma vez; as condições do serviço abaixo são as observadas nele, não regras gerais do Railway.

## Contexto

Publicar no Railway um commit já integrado em `dev` que adiciona coluna, tabela e índice único a um banco SQLite com pedidos reais, sem perder linhas e sem publicar outro commit por engano.

Configuração observada do serviço: deploy a partir do repositório GitHub, uma réplica, healthcheck HTTP, volume montado no caminho do banco, nenhum deployment trigger ativo (auto-deploy desligado), `journal_mode = delete`.

## Investigação

| Observação | Evidência |
|---|---|
| O deployment ativo não era o último commit de `dev` | Metadados do deployment (`commitHash`) apontavam o commit anterior; `git log <ativo>..<alvo>` mostrou um único commit |
| Squash em `dev` não roda CI | CI só em `pull_request`. A árvore do squash era idêntica à do head aprovado na PR (`git rev-parse <squash>^{tree} <head>^{tree}`) |
| Redeploy reaproveita o commit do deployment anterior | Metadado `reason: redeploy` com o mesmo `commitHash` do deployment substituído |
| Sem triggers, merge em `dev` não publica nada | Consulta `deploymentTriggers` do serviço vazia |
| `serviceInstanceDeployV2(serviceId, environmentId, commitSha)` cria um deployment novo do commit informado | Deployment criado com `reason: deploy` e `commitHash` igual ao SHA pedido; status acompanhado até `SUCCESS` |
| O rótulo de branch do deployment não identifica a versão | O deployment do commit de `dev` saiu rotulado com a branch configurada no serviço; só o `commitHash` confirma o conteúdo |
| Node ausente no shell do Console | `node: command not found`, mas o processo da aplicação tinha o binário no `PATH` gerenciado pelo mise (`/proc/1/environ`); no serviço observado, `/mise/installs/node/24/bin` |
| `node:sqlite` rejeita aspas duplas como literal de texto | `WHERE type = "table"` falhou com `SQL logic error`; com aspas simples, a consulta passou |
| Download pela interface Files não gravou em disco no navegador do agente | Arquivo ausente na pasta de downloads; os bytes foram recuperados pelo mesmo canal autenticado da interface e conferidos por SHA-256 |
| Backup consistente sem parar a aplicação | `VACUUM INTO '<novo-arquivo>'` no volume; SHA-256 igual no servidor e na cópia externa; `integrity_check` ok e `foreign_key_check` vazio nas duas |
| Nenhuma gravação entre o backup e a última conferência | SHA-256 do banco ativo igual no backup e na conferência feita cerca de 35 s antes de disparar o deploy. A igualdade cobre só até esse instante |
| A versão anterior continuou aceitando escritas até a troca de contêiner | O contêiner novo subiu cerca de 5 min depois do disparo; não houve bloqueio de escrita nesse intervalo |
| Nenhuma escrita foi perdida nesta publicação | Depois da migração, os cinco pedidos, seus IDs e os campos comparados (mesa, status, total, itens) eram iguais aos do backup. Constatação deste caso, não garantia geral |
| 8 de 162 testes falharam no Mac | Todos por timeout de 5 s em testes multiprocesso; com `--testTimeout=60000`, 162/162 |
| Ensaio concorrente falhou no SSD externo | `database is locked` com 4 processos gravando; 40 ms por transação medidos no SSD; o mesmo ensaio no disco interno passou (31/31) |

## Hipóteses descartadas

- **Testes vermelhos indicam regressão:** descartado; só timeouts ambientais, todos passam com prazo maior, e a árvore publicada é a mesma aprovada na CI.
- **Falha concorrente no SSD indica bug de numeração:** descartado; a transação que expira é desfeita, e o mesmo ensaio no disco interno numerou 130 pedidos sem duplicata nem lacuna.
- **Redeploy publica o commit novo:** descartado; repete o commit do deployment de origem.
- **`railway ssh` como canal de backup:** não usado; falhou na verificação de host key e aceitar a chave exigiria alterar `known_hosts` sem conferir a impressão digital. O Console web serviu.

## Solução adotada

1. Confirmar o commit-alvo: SHA, árvore igual à aprovada na CI, `git diff --stat <ativo> <alvo>` só com o escopo esperado, nenhuma PR aberta incluída.
2. Confirmar serviço, ambiente, caminho do banco, réplicas, triggers, status do provedor e da origem (GitHub), healthcheck e espaço no volume.
3. Inventário somente leitura do banco (abrir com `readOnly`): contagens, últimos registros, colunas, `integrity_check`, `foreign_key_check`.
4. `VACUUM INTO` para um arquivo de nome único no volume; tornar o arquivo somente leitura; SHA-256 e tamanho no servidor.
5. Exportar pela interface Files; validar SHA-256 local contra o servidor; repetir `integrity_check` e `foreign_key_check` na cópia; guardar fora do provedor.
6. Ensaiar a migração com o build do commit-alvo numa cópia descartável: dados preservados, numeração esperada, reabertura estável, gravação nova, replay idempotente, concorrência e integridade. O backup original continua com o mesmo SHA-256.
7. Imediatamente antes do deploy, conferir que o SHA-256 do banco ativo não mudou. Se mudou, refazer o backup. A conferência vale só até aquele instante: a versão anterior continua aceitando escritas até a troca de contêiner. Depois da migração, comparar contagem, IDs e campos com o backup. Garantir que nada mudou em toda a janela exige bloquear novas escritas e aguardar o fim das operações em andamento antes do backup final.
8. Publicar com `serviceInstanceDeployV2` e o SHA exato; acompanhar até `SUCCESS`; conferir `commitHash`.
9. Validar: healthcheck, rotas protegidas sem token, leitura autenticada comparada com o snapshot anterior, logs da subida, banco por consultas somente leitura no contêiner novo (hostname diferente do anterior).
10. Manter o backup no volume e a cópia externa depois da publicação.

## Lacunas

- Janela entre a última conferência do banco e a troca de contêiner, sem bloqueio de escrita: escritas nesse intervalo não estariam no backup. Nesta publicação, a comparação posterior não encontrou nenhuma; futuras migrações precisam de bloqueio de escrita ou de uma conferência pós-migração contra o backup.
- Abertura simultânea, por vários processos, de um banco ainda não migrado: o probe local ficou inconclusivo. O serviço observado tem uma réplica, então o caso não ocorreu.
- Backup nativo do volume: relatado como indisponível no plano Trial usado; não conferido nesta investigação.
- Impressão digital da host key do `railway ssh` não verificada.

## Lições aprendidas

1. CI verde na PR não prova o que está em produção: conferir o `commitHash` do deployment ativo e comparar a árvore do squash com a do head aprovado.
2. Merge, deployment novo e Redeploy são operações diferentes. Sem triggers, merge não publica; Redeploy repete um commit antigo; só um deploy com SHA explícito publica uma versão determinada.
3. O shell interativo do Console pode ter `PATH` diferente do processo da aplicação. Procurar o binário (`/proc/1/environ`, `ls` do gerenciador de versões) antes de concluir que falta, e exportar o `PATH` só naquela sessão.
4. Em SQL, texto literal usa aspas simples e aspas duplas são identificadores. Corrigir a consulta; não afrouxar a configuração do banco para aceitar o erro.
5. Para scripts no Console, gravar o arquivo com heredoc entre aspas (`<<'EOF'`): evita escape de aspas na linha de comando. Nunca passar credencial como argumento.
6. Backup antes de migração: `VACUUM INTO`, nunca cópia do arquivo ativo; validar por SHA-256, `integrity_check` e `foreign_key_check` no servidor e na cópia externa.
7. Rollback de código não restaura dados. Restaurar um backup antigo sobre o banco novo apaga o que foi gravado depois; avaliar perdas antes.
8. Timeout em ambiente lento não é regressão até ser reproduzido com prazo adequado ou em outro disco. No SSD externo observado, a latência por transação bastou para estourar o `busy_timeout` em testes SQLite multiprocesso. A área de rascunho continua valendo (`AGENTS.md`, "Armazenamento local"); só esse ensaio, de poucos KB, foi repetido no disco interno para separar ambiente de código.
9. Se o navegador do agente não grava o download, recuperar os bytes pelo mesmo canal autenticado da interface, sem contornar controles, e aceitar o arquivo só depois de conferir o SHA-256 com o servidor.

## Recomendações futuras

- Documentar no repositório do serviço o comando de publicação por SHA e o checklist acima.
- Registrar no relatório de deploy o SHA publicado, o ID do deployment e o SHA-256 do backup.

## Referências

- [Idempotência de criação: a identidade não expira, só o cache](#idempotência-de-criação-a-identidade-não-expira-só-o-cache)
- [Automação bem-sucedida não prova resultado correto](#automação-bem-sucedida-não-prova-resultado-correto)
- SQLite: `VACUUM INTO`, `PRAGMA integrity_check`, `PRAGMA foreign_key_check`, aspas em literais e identificadores
- API GraphQL pública do Railway: `serviceInstanceDeployV2`, `deploymentTriggers`

# Governança de review: push não encerra o PR

## Confidence

🟡 **Validado em laboratório / POC**

- Observado em PRs pessoais: implementação, testes e push concluídos,
  com review threads ainda abertas ou sem resposta publicada.
- Regra consolidada em `ai/shared/docs/pull-request-reviews.md`.

## Contexto

Agentes e fluxos assistidos abriam PRs e atualizavam o código, mas o
feedback dos revisores (especialmente threads inline) ficava sem
classificação, resposta ou resolução verificada no GitHub.

## Investigação

| Observação | Evidência |
|---|---|
| Regras de PR cobriam criação e texto | `AGENTS.md` ("Pull Requests") sem ciclo de threads |
| Checklist de conclusão parava em push/CI | "Estado da execução" sem itens de feedback |
| Comentários gerais ≠ threads | Lista vazia de issue comments coexistia com threads abertas |
| Merge bloqueado por threads não resolvidas | Ruleset exigindo resolução; merge só após `resolveReviewThread` |

## Causa raiz

Ausência de verificação efetiva do ciclo completo de reviews: o fluxo
tratava publicação do código como prontidão do PR.

## Solução adotada

- Política proprietária com ciclo consultar → classificar → corrigir →
  validar → publicar → responder → resolver → reconsultar.
- Critérios `READY` / `AWAITING_REVIEW` / `BLOCKED` no `AGENTS.md`.
- Reconciliação obrigatória no GitHub após escrita (não confiar só no
  exit code do comando).

## Lições aprendidas

1. Push bem-sucedido não encerra o PR.
2. Consultar threads GraphQL, não só comentários gerais.
3. Responder na thread com contexto; depois resolver só se atendido.
4. Reconsultar no GitHub antes de declarar `READY`.
5. `MERGEABLE` e CI ausente não equivalem a aprovação técnica.

## Recomendações futuras

- Em PRs com ruleset de resolução obrigatória, tratar threads antes do
  merge — inclusive as já corrigidas no código.

## Referências

- `ai/shared/docs/pull-request-reviews.md`
- `ai/shared/AGENTS.md` (Pull Requests; estado da execução)

# Arquivo oficial de governança do projeto não é artefato local

## Confidence

🟠 **Hipótese forte**

- Conflito identificado por leitura do bootstrap, do guard e de
  repositórios que versionam `AGENTS.md`/`CLAUDE.md` oficiais. Ainda
  não exercitado: a regra documental entra antes da mudança no guard.

## Contexto

O dev-env proibia versionar `AGENTS.md`, `CLAUDE.md`, `.claude/` e
equivalentes, tratando o nome do arquivo como prova de artefato local.
Há projetos que mantêm `AGENTS.md`/`CLAUDE.md` como governança oficial
versionada.

## Investigação

| Observação | Evidência |
|---|---|
| A regra classificava pelo nome | `AGENTS.md`, *Artefatos de IA — nunca versionar* |
| O guard bloqueia pelo nome, rastreado ou não | `git/hooks/lib/ai-guard.sh` (`git diff --cached` sem filtro por tipo de mudança) |
| O ignore global do `init` esconde arquivo novo com esses nomes | `bootstrap/commands/init.sh` (`INIT_IGNORE_ENTRIES`) |
| Um adapter global importaria "nunca versionar `AGENTS.md`" em todo repositório | `ai/shared/.claude/CLAUDE.md` importa o `AGENTS.md` do dev-env |

## Causa raiz

A política não separava a origem do arquivo (governança mantida pelo
projeto × saída de ferramenta) e usava o nome como critério único.

## Solução adotada

- Política documental: arquivo oficial já versionado é fonte daquele
  repositório; arquivo oficial novo só entra com autorização expressa
  por caminho; gerado por ferramenta continua artefato local.
- Precedência por assunto: o arquivo do projeto prevalece nas regras
  próprias do repositório, sem desligar as proteções do dev-env.
- O guard, o ignore global e a instalação dos links ficam para
  evoluções separadas.

## Lacunas

- O `pre-commit` ainda não distingue oficial de local.
- O `init` ainda grava o ignore global por padrão.

## Lições aprendidas

1. Nome de arquivo não define a origem dele.
2. Precedência geral entre fontes abre brecha. Por assunto, não.
3. Mudar a regra antes do mecanismo evita que a ferramenta passe a
   impor um conflito que o texto ainda não resolveu.

## Referências

- `ai/shared/AGENTS.md` (*Arquivos oficiais de governança do projeto*)

# Gate de publicação: metadados do PR conferidos antes e depois

## Confidence

🟡 **Validado em laboratório / POC**

- Observado numa entrega real com vários repositórios: os metadados
  publicados estavam errados e só a revisão manual do desenvolvedor os
  encontrou. Foram corrigidos e conferidos no GitHub depois.
- Regra consolidada em `ai/shared/docs/pull-request-reviews.md`, seção
  *Gate de publicação*.

## Contexto

Uma funcionalidade foi entregue em três PRs, em três repositórios.
Código, testes e CI estavam corretos. Os metadados, não.

## Investigação

| Observação | Evidência |
|---|---|
| Campo de vínculo do template apontando para outro card | O rótulo do campo falava em "ticket de aprovação" e foi lido ao pé da letra: foi preenchido com um card vizinho, com "aprovação pendente" |
| Afirmação sem fonte publicada | Aprovação pendente e dependência citadas sem registro no rastreador |
| Títulos diferentes para a mesma entrega | Cada PR descrevia o ajuste do seu módulo no título |
| Regra do template ignorada | Mais de uma opção marcada onde a convenção pede uma |
| Nota de aprovações desatualizada | O texto dizia que todas as aprovações eram anteriores a uma composição, e uma não era |
| Conferência remota ausente | O sucesso era reportado pelo retorno do `gh pr edit`, sem reler o PR |

## Causa raiz

Não havia um gate de publicação. O checklist cobria branch, base e
evidências, mas não o card dono, a coerência entre os PRs de uma mesma
entrega, as afirmações sem fonte nem a releitura do que ficou
publicado.

## Hipóteses descartadas

- **Falha da ferramenta de edição:** o `gh` gravou exatamente o texto
  enviado. O erro estava no conteúdo, não na escrita.
- **Template ambíguo como causa suficiente:** o rótulo induz ao erro,
  mas a regra de preenchimento já existia. Faltava conferi-la no
  momento da publicação.

## Solução adotada

- Gate obrigatório antes de abrir ou atualizar o PR, com 15 itens e
  bloqueio quando algum falha.
- Gate depois da publicação: reconsultar o PR no GitHub, conferir
  título, descrição, links, base, HEAD e escopo e a rastreabilidade
  com o card, e corrigir antes de reportar sucesso.
- O gate não substitui build, testes, CI, auditoria, review nem
  autorização de merge.

## Lições aprendidas

1. Rótulo de campo não define o conteúdo. O campo de vínculo leva o
   card tratado pelo PR.
2. A mesma entrega em vários repositórios tem um título funcional só;
   o detalhe de cada módulo vai no corpo.
3. Aprovação, dependência e impedimento só entram no PR com fonte
   verificável.
4. O retorno do comando de escrita não prova o conteúdo publicado:
   reler o PR.
5. Erro básico de metadados é responsabilidade de quem publica, não
   da revisão do desenvolvedor.
6. Uma dedução, por mais consistente que seja (por exemplo, "a
   inicialização nunca rodou" a partir de uma configuração ausente),
   entra no PR como inferência, junto das alternativas compatíveis.

## Recomendações futuras

- Avaliar se a auditoria pré-PR pode conferir automaticamente alguns
  itens (placeholder, quantidade de opções marcadas, card no título ×
  branch).

## Referências

- `ai/shared/docs/pull-request-reviews.md` (seção 6, *Gate de
  publicação*)
- [Governança de review: push não encerra o PR](#governança-de-review-push-não-encerra-o-pr)
