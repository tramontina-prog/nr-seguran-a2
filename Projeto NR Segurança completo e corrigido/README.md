# NR Segurança

Aplicativo em **Flutter/Dart** (código compilado, sem HTML/WebView), em português
(pt-BR), com as **38 Normas Regulamentadoras (NRs)** brasileiras de segurança e
saúde no trabalho, para **iOS, Windows e macOS**.

> **Status honesto do projeto:** ele foi gerado em um ambiente **sem o Flutter
> SDK**. Por isso, as pastas de plataforma (`ios/`, `windows/`, `macos/`) ainda
> **não existem** neste pacote e **nada foi compilado nem analisado** com
> `flutter analyze`. O primeiro passo, depois de instalar o Flutter, é rodar o
> script de setup (seção 3), que gera as plataformas preservando `lib/`,
> `assets/` e `pubspec.yaml`, e em seguida rodar `flutter analyze` e corrigir o
> que ele apontar.

![Mockup do NR Segurança](docs/mockup.png)

*Referência visual aprovada do projeto: no celular, a lista de normas com as
abas Normas/Assistente/Avisos; no PC, o layout em três colunas com o detalhe da
NR e o chat do Assistente. É um mockup ilustrativo — o app real pode variar em
detalhes.*

> **Você tem Windows e iPhone, mas não tem Mac?** Veja o guia passo a passo em
> **[docs/WINDOWS-E-IOS.md](docs/WINDOWS-E-IOS.md)**: como rodar o app no PC
> Windows e como instalar no iPhone compilando na nuvem (GitHub Actions, pelo
> workflow `.github/workflows/build.yml` incluído neste projeto) e instalando
> com o seu Apple ID via Sideloadly/AltStore — incluindo os limites honestos
> desse caminho (renovação a cada 7 dias com Apple ID gratuito).

## 1. O que o app faz

- **Lista pesquisável das 38 NRs**, com filtros **Todas / Vigentes / Revogadas /
  Seguidas**. São 36 normas vigentes e 2 revogadas (**NR-2** e **NR-27**), que
  continuam listadas e identificadas como revogadas.
- **Detalhe de cada NR** em linguagem simples, com seções de:
  - resumo;
  - objetivo;
  - campo de aplicação;
  - principais obrigações;
  - treinamentos e documentos;
  - pontos de atenção.
- **Seguir NRs**: você marca as normas que quer acompanhar. Quando o feed de
  atualizações (seção 7) indica que uma NR seguida mudou, o app mostra uma
  **notificação local**. A checagem acontece **ao abrir o app** e **a cada 6
  horas enquanto ele estiver aberto**.
- **Assistente offline**: uma aba que responde perguntas a partir do conteúdo
  resumido já embutido no app (sem internet), **citando a NR e a seção** de onde
  tirou a resposta.
- **Botão "Perguntar ao Muse"**: copia a pergunta (com o contexto da NR) para a
  área de transferência e abre [muse.ai](https://muse.ai) no navegador,
  para você colar e enviar lá (veja os limites disso na seção 8).

O conteúdo das NRs vem embutido em `assets/nrs.json`, então a consulta funciona
**offline**.

## 2. Pré-requisitos

Em todos os casos:

- **Flutter SDK** instalado e no `PATH` —
  https://docs.flutter.dev/get-started/install
  Confira com `flutter --version` e `flutter doctor`.

Por plataforma:

| Plataforma | O que é necessário |
|---|---|
| **iOS** | Um **Mac** com **Xcode** instalado. Não é possível compilar para iOS a partir de Windows ou Linux. Para rodar em iPhone físico, é preciso também configurar a assinatura (seção 5). |
| **macOS** | Um **Mac** com **Xcode** instalado. |
| **Windows** | Um PC com **Windows** e **Visual Studio** com o workload **"Desenvolvimento para desktop com C++"** (*Desktop development with C++*). |

Ou seja: gerar as pastas de plataforma pode ser feito em qualquer sistema com
Flutter, mas **compilar/rodar** cada versão exige o sistema correspondente
(iOS/macOS só no Mac; Windows só no Windows).

## 3. Gerar as plataformas (primeiro passo)

### Opção A — script de setup (recomendado)

Na raiz do projeto:

- **macOS/Linux:**

  ```bash
  ./tool/setup.sh
  ```

- **Windows (PowerShell):**

  ```powershell
  .\tool\setup.ps1
  ```

  Se o PowerShell bloquear a execução de scripts, rode assim:

  ```powershell
  powershell -ExecutionPolicy Bypass -File .\tool\setup.ps1
  ```

Os scripts funcionam a partir de qualquer diretório (eles se localizam pela
própria pasta `tool/`) e fazem o seguinte:

1. Verificam se o `flutter` está no `PATH` (se não estiver, mostram o link de
   instalação e saem com erro, sem mexer em nada).
2. Fazem **backup** de `lib/`, `assets/`, `pubspec.yaml`,
   `analysis_options.yaml` e `README.md` para uma pasta temporária.
3. Rodam o `flutter create` (comando da Opção B) na raiz do projeto, gerando
   `ios/`, `windows/` e `macos/`.
4. **Restauram o backup por cima** dos arquivos gerados pelo template.
5. Rodam `flutter pub get` e imprimem os próximos passos.

Se algo falhar no meio, o backup **não é apagado** e o script imprime onde ele
ficou, para você restaurar manualmente.

> **Atenção:** rode o setup **uma única vez**, na instalação inicial. Rodar de
> novo regenera as pastas de plataforma e pode sobrescrever customizações que
> você tiver feito nelas (assinatura no Xcode, ícones nos catálogos etc.). O
> backup do script protege apenas `lib/`, `assets/`, `pubspec.yaml`,
> `analysis_options.yaml` e `README.md`.

### Opção B — manualmente

O cuidado essencial é o **backup antes**: o `flutter create` dentro de uma
pasta que já tem projeto **sobrescreve** `lib/main.dart`, `pubspec.yaml` e
`README.md` com os arquivos do template (o app de contador de exemplo). Sem
backup, você perderia o código e a configuração deste projeto.

macOS/Linux:

```bash
# na raiz do projeto
mkdir -p /tmp/nr-backup
cp -R lib assets pubspec.yaml analysis_options.yaml README.md /tmp/nr-backup/

flutter create --platforms=ios,windows,macos --project-name nr_seguranca --org br.com.luiz .

cp -R /tmp/nr-backup/lib /tmp/nr-backup/assets .
cp /tmp/nr-backup/pubspec.yaml /tmp/nr-backup/analysis_options.yaml /tmp/nr-backup/README.md .
```

Windows (PowerShell):

```powershell
# na raiz do projeto
$backup = Join-Path $env:TEMP "nr-backup"
New-Item -ItemType Directory -Force $backup | Out-Null
Copy-Item -Recurse -Force lib, assets, pubspec.yaml, analysis_options.yaml, README.md $backup

flutter create --platforms=ios,windows,macos --project-name nr_seguranca --org br.com.luiz .

Copy-Item -Recurse -Force "$backup\lib", "$backup\assets" .
Copy-Item -Force "$backup\pubspec.yaml", "$backup\analysis_options.yaml", "$backup\README.md" .
```

### Depois do setup (nas duas opções)

```bash
flutter pub get
flutter analyze
```

Como o projeto nunca foi compilado no ambiente em que foi gerado, trate o
`flutter analyze` como parte da instalação: corrija o que ele apontar antes de
rodar. Um ponto provável: o `flutter create` gera uma pasta `test/` com o teste
do template de contador, que não corresponde a este app — se o `analyze` ou o
`flutter test` reclamarem dela, ajuste ou remova esse teste gerado.

## 4. Como rodar e gerar builds

Veja os dispositivos/sistemas disponíveis com `flutter devices`.

Rodar (modo debug, com hot reload):

```bash
flutter run -d windows   # no Windows
flutter run -d macos     # no Mac
flutter run              # iPhone conectado por cabo ou simulador aberto (no Mac)
```

Para iPhone físico: conecte por cabo, desbloqueie o aparelho, aceite "Confiar
neste computador" e configure a assinatura no Xcode antes (seção 5). Para o
simulador, abra-o pelo Xcode (`open -a Simulator`) e rode `flutter run`.

Builds de release:

```bash
flutter build windows    # gera build\windows\x64\runner\Release\
flutter build macos      # gera build/macos/Build/Products/Release/*.app
flutter build ios        # gera build/ios/iphoneos/Runner.app (exige assinatura p/ instalar)
```

Observações:

- `flutter build ios` sem assinatura só serve para conferir a compilação
  (use `--no-codesign` nesse caso). Para instalar em aparelho ou distribuir,
  o caminho normal é abrir `ios/Runner.xcworkspace` no Xcode, configurar a
  assinatura e usar *Product → Archive*.
- No Windows, a pasta `Release` gerada contém o executável e as DLLs; distribua
  a pasta inteira (ou crie um instalador a partir dela).
- No macOS, distribuir o `.app` fora da sua máquina envolve assinatura e
  notarização pela Apple; para uso próprio, rodar localmente basta.

## 5. Assinatura no iOS

Para instalar o app em um iPhone de verdade, ele precisa ser assinado. Há dois
caminhos:

### Apple ID gratuito

- Basta entrar com seu Apple ID no Xcode (*Settings → Accounts*) e selecionar
  seu "Personal Team" em *Signing & Capabilities* do alvo `Runner`.
- Instala **somente nos seus próprios aparelhos**.
- A assinatura **expira em 7 dias**: depois disso o app para de abrir e é
  preciso reconectar o iPhone ao Mac e rodar/instalar de novo pelo Xcode ou
  `flutter run`.
- **Sem TestFlight e sem App Store.**

### Conta de desenvolvedor paga (Apple Developer Program)

- Custa **US$ 99/ano** — https://developer.apple.com/programs/
- Assinatura válida por 1 ano, **TestFlight** para distribuir betas,
  **App Store** para publicar e **push notifications via APNs** (necessário se
  um dia quiser notificações instantâneas de verdade — seção 7).

### Bundle ID

O sugerido é **`br.com.luiz.nrseguranca`**. O `flutter create` com
`--org br.com.luiz` gera um identificador derivado do nome do projeto, que pode
sair um pouco diferente; confira/ajuste em *Signing & Capabilities* no Xcode
(campo *Bundle Identifier*). Se houver colisão com um identificador já
registrado, troque por outro único seu.

## 6. Ícone do app

O ícone está incluído em **`assets/icon/app_icon.png`** (1024×1024). Ele **não**
é aplicado automaticamente às plataformas — depois de gerar as pastas
(`ios/`, `windows/`, `macos/`), escolha um caminho:

### Opção A — `flutter_launcher_icons` (automático)

Adicione o pacote como dependência de desenvolvimento e aponte para o PNG:

```bash
flutter pub add --dev flutter_launcher_icons
```

No `pubspec.yaml`:

```yaml
flutter_launcher_icons:
  image_path: "assets/icon/app_icon.png"
  android: false
  ios: true
  macos: true
  windows:
    generate: true
    image_path: "assets/icon/app_icon.png"
    icon_size: 256
```

E rode:

```bash
dart run flutter_launcher_icons
```

### Opção B — manualmente

- **iOS:** substitua as imagens em
  `ios/Runner/Assets.xcassets/AppIcon.appiconset/` (o Xcode aceita um único
  PNG 1024×1024 no catálogo nas versões recentes).
- **macOS:** idem em `macos/Runner/Assets.xcassets/AppIcon.appiconset/`.
- **Windows:** converta o PNG para um `.ico` com vários tamanhos e substitua
  `windows/runner/resources/app_icon.ico`.

## 7. Notificações e feed de atualizações

Como funciona: um **monitor** roda fora do app, observa a página oficial das
NRs no gov.br e publica um arquivo **`feed.json`** indicando mudanças. O app
consulta esse feed **ao abrir** e **a cada 6 horas com o app aberto**; se uma
NR que você segue mudou, ele dispara uma **notificação local**
(`flutter_local_notifications`).

Para ativar de verdade:

1. **Hospede o monitor** — `server/monitor_nrs.py`, com instruções completas
   (hospedagem do `feed.json` e agendamento por cron) em
   [`server/README.md`](server/README.md). Resumo: rode o script periodicamente
   (cron) em algum servidor/VPS e sirva o `feed.json` gerado em uma URL HTTPS
   pública e estável.
2. **Aponte o app para o seu feed** — em `lib/config.dart`, troque o
   `feedUrl` (que vem como placeholder em `example.com`) pela URL real do seu
   `feed.json`. Enquanto o placeholder estiver lá, nenhuma atualização será
   detectada. No mesmo arquivo ficam a URL oficial do gov.br (`urlOficial`) e a
   do Muse (`urlClaude`, https://muse.ai).
3. Recompile/reinstale o app com a nova configuração e permita notificações
   quando o sistema pedir.

### Limites honestos

- **Não é instantâneo.** A checagem acontece ao abrir o app e a cada 6 horas
  **com o app aberto**. Com o app fechado, a execução em segundo plano é
  **limitada pelo sistema operacional** (no iOS ela é bem restrita; no Windows
  e no macOS também não há garantia de rodar com o app fechado). Na prática:
  você fica sabendo da mudança na próxima vez que abrir o app (ou durante o
  uso), não no momento em que ela é publicada.
- **Push instantâneo de verdade** exigiria outra arquitetura: um servidor que
  envia push via **APNs** (iOS/macOS) e **FCM** (Android) — e, no caso da
  Apple, a **conta de desenvolvedor paga** (seção 5). Isso **não** está
  implementado neste projeto; o que existe é notificação local a partir do
  feed.
- O monitor depende da página oficial do gov.br: se o layout dela mudar, o
  script pode precisar de ajuste (detalhes em `server/README.md`).

## 8. Assistente offline e botão "Perguntar ao Muse"

- O **Assistente** é **offline** e responde **somente a partir do conteúdo
  resumido embutido** no app (`assets/nrs.json`), citando a NR e a seção de
  origem. Ele não acessa a internet, não lê o texto oficial completo e pode
  não ter resposta para perguntas fora desse conteúdo. Para qualquer decisão,
  **vale o texto oficial** da norma.
- **Não existe API pública para embutir o Muse pessoal dentro do app.** Por
  isso o botão **"Perguntar ao Muse"** não é uma integração direta: ele apenas
  **copia a pergunta com o contexto** para a área de transferência e **abre
  https://muse.ai no navegador** (`url_launcher`), onde você cola a
  pergunta e envia na sua conta. Nada é enviado automaticamente.

## 9. Estrutura do projeto

```
nr-seguranca-app/
├── README.md                  # este arquivo
├── pubspec.yaml               # pacote nr_seguranca; deps: http, shared_preferences,
│                              #   flutter_local_notifications, url_launcher
├── analysis_options.yaml
├── docs/
│   └── mockup.png             # referência visual aprovada (início deste README)
├── assets/
│   ├── nrs.json               # as 38 NRs resumidas em linguagem simples
│   └── icon/
│       └── app_icon.png       # ícone 1024×1024 (aplicar: seção 6)
├── lib/
│   ├── main.dart              # ponto de entrada
│   ├── config.dart            # feedUrl (placeholder!), urlOficial, urlClaude
│   ├── models/
│   │   └── norma.dart
│   ├── data/
│   │   └── normas_repository.dart
│   ├── services/
│   │   ├── follow_store.dart          # NRs seguidas (persistência local)
│   │   ├── notification_service.dart  # notificações locais
│   │   ├── update_service.dart        # checagem do feed.json
│   │   └── assistant_service.dart     # assistente offline
│   ├── screens/
│   │   ├── home_screen.dart
│   │   ├── norma_detail_screen.dart
│   │   ├── assistant_screen.dart
│   │   └── settings_screen.dart
│   └── widgets/
│       └── norma_tile.dart
├── server/
│   ├── monitor_nrs.py         # gera o feed.json a partir do gov.br
│   └── README.md              # como hospedar e agendar (cron)
├── tool/
│   ├── setup.sh               # gera as plataformas (macOS/Linux)
│   └── setup.ps1              # gera as plataformas (Windows)
└── ios/  windows/  macos/     # NÃO existem ainda: geradas pelo setup (seção 3)
```

## 10. Limitações e avisos

- **Conteúdo resumido:** os textos do app são **resumos em linguagem simples**
  das NRs. Eles **não substituem o texto oficial** publicado no gov.br/Diário
  Oficial, nem orientação de profissional de segurança do trabalho. Confira
  sempre a norma oficial antes de tomar decisões, elaborar documentos (PGR,
  PCMSO etc.) ou definir treinamentos.
- **Projeto não compilado na geração:** o ambiente onde este projeto foi criado
  **não tinha Flutter SDK**; as pastas de plataforma ainda não existem e nada
  foi validado com `flutter analyze` ou em aparelho real. Depois do setup
  (seção 3), rode `flutter analyze`, corrija o que ele apontar e teste em cada
  plataforma de destino (inclusive permissões de notificação e o comportamento
  em segundo plano).
- **Atualizações dependem da sua infraestrutura:** sem hospedar o monitor e
  configurar o `feedUrl` (seção 7), o app funciona como consulta offline, mas
  não detecta mudanças nas NRs.
- **Notificações não são push:** são locais, detectadas na abertura do app e a
  cada 6 horas com ele aberto (seção 7).
- **Sem integração direta com o Muse:** o botão apenas copia a pergunta e abre
  o navegador (seção 8).
- Normas revogadas (NR-2 e NR-27) aparecem apenas como referência histórica.
