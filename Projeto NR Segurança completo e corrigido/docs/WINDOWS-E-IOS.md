# NR Segurança no Windows e no iPhone (sem Mac)

Este guia é para quem tem **PC Windows e iPhone, mas não tem Mac**. São três
caminhos:

- **Caminho A** — rodar o app no próprio PC Windows (o mais simples).
- **Caminho B** — instalar no iPhone **de graça**, compilando na nuvem
  (GitHub Actions) e instalando pelo Windows com seu Apple ID (sideload).
- **Caminho C** — instalar no iPhone pelo **TestFlight**, com conta de
  desenvolvedor paga da Apple (resumo no fim).

> Você não precisa fazer os três. Se quer só usar no PC, faça o A. Se quer no
> iPhone sem pagar nada, faça o B.

---

## Caminho A — Rodar no PC Windows

### 1. Instalar o que precisa (uma vez só)

1. **Flutter SDK** — baixe em
   https://docs.flutter.dev/get-started/install/windows e siga o instalador.
   Ele coloca o comando `flutter` no seu PC.
2. **Visual Studio Build Tools** — baixe em
   https://visualstudio.microsoft.com/visual-cpp-build-tools/ e, na tela de
   instalação, marque a carga de trabalho **"Desenvolvimento para desktop com
   C++"** (*Desktop development with C++*). É isso que permite compilar o app
   para Windows.
3. Abra o **PowerShell** (menu Iniciar → digite "PowerShell") e confira:

   ```powershell
   flutter --version
   flutter doctor
   ```

   No `flutter doctor`, o item do Windows/Visual Studio precisa estar com
   ✓. Se algo estiver com ✗, a própria mensagem diz o que falta.

### 2. Preparar o projeto

1. Descompacte o arquivo `nr-seguranca-app.zip` numa pasta fácil, por exemplo
   `C:\nr-seguranca-app`.
2. No PowerShell, entre na pasta e rode o script de setup (ele gera as pastas
   de plataforma e baixa as dependências, sem apagar o código do app):

   ```powershell
   cd C:\nr-seguranca-app
   powershell -ExecutionPolicy Bypass -File .\tool\setup.ps1
   ```

   > O `-ExecutionPolicy Bypass` é só para o Windows deixar rodar o script
   > desta vez; não muda nenhuma configuração permanente do PC.

### 3. Rodar e gerar o executável

Ainda no PowerShell, dentro da pasta do projeto:

```powershell
flutter run -d windows          # abre o app na hora, para testar
flutter build windows --release # gera a versão final (.exe)
```

O executável final fica em:

```
build\windows\x64\runner\Release\nr_seguranca.exe
```

Para usar em outro PC ou guardar, copie a **pasta `Release` inteira** (o
`.exe` precisa dos arquivos `.dll` e da pasta `data` que ficam ao lado dele).
Você pode criar um atalho do `nr_seguranca.exe` na área de trabalho.

> **Atalho sem instalar nada:** se você fizer o Caminho B (subir o projeto no
> GitHub), o mesmo processo também gera o app do Windows pronto — é o artifact
> **NR-Seguranca-Windows**, um `.zip` com o `.exe` e os arquivos dele. Nesse
> caso você nem precisa instalar Flutter nem Visual Studio no PC.

---

## Caminho B — Instalar no iPhone sem Mac (grátis)

A ideia: um Mac emprestado na nuvem (GitHub Actions) compila o app para iOS,
e você instala no seu iPhone pelo Windows, assinando com **o seu próprio
Apple ID**. Isso se chama *sideload*.

### 1. Subir o projeto no GitHub e compilar na nuvem

1. Crie uma conta gratuita em https://github.com (se ainda não tiver).
2. Crie um repositório novo (botão **New**), pode ser **privado**, com o nome
   que quiser, por exemplo `nr-seguranca-app`.
3. Suba os arquivos do projeto para esse repositório. O jeito mais fácil para
   quem não usa Git: na página do repositório, clique em
   **"uploading an existing file"** e arraste **o conteúdo** da pasta do
   projeto (incluindo a pasta oculta `.github` — é ela que faz a compilação
   automática funcionar; se o Windows não mostrar pastas ocultas, ative
   "Itens ocultos" na guia Exibir do Explorador de Arquivos).
4. No repositório, abra a aba **Actions**. Se aparecer um aviso pedindo para
   habilitar workflows, clique em **"I understand my workflows, enable
   them"**.
5. Clique em **"Build NR Segurança"** → botão **"Run workflow"** → **"Run
   workflow"** de novo para confirmar.
6. Espere alguns minutos até os dois jobs ficarem verdes ✓. Clique na
   execução concluída e, na seção **Artifacts**, baixe
   **NR-Seguranca-iOS-unsigned-ipa**. Dentro do `.zip` baixado está o arquivo
   `NR-Seguranca-unsigned.ipa` — é o app compilado, ainda sem assinatura.
   (O artifact **NR-Seguranca-Windows** é o app do PC, já pronto.)

   > Se algum job ficar vermelho ✗, clique nele para ver o erro. Como o
   > projeto nunca foi compilado antes, é possível que a primeira compilação
   > aponte algum ajuste de código — nesse caso, copie a mensagem de erro e
   > peça ajuda (por exemplo, ao Muse) antes de tentar de novo.

### 2. Preparar o Windows para conversar com o iPhone

Instale, direto dos sites oficiais:

- **iTunes** (versão do site da Apple, não a da Microsoft Store):
  https://www.apple.com/br/itunes/
- **iCloud para Windows**: https://support.apple.com/pt-br/HT204283

Eles instalam os drivers que o Windows precisa para enxergar o iPhone pelo
cabo USB.

### 3. Instalar o app no iPhone com seu Apple ID

Você pode usar **uma** destas ferramentas gratuitas no Windows:

- **Sideloadly** — https://sideloadly.io (mais direto: arrastar e instalar)
- **AltStore** — https://altstore.io (instala um app auxiliar no iPhone e
  renova os apps automaticamente quando o PC está na mesma rede Wi-Fi)

Passo a passo (parecido nos dois):

1. Conecte o iPhone no PC com o cabo USB e toque em **"Confiar"** no iPhone,
   se ele perguntar.
2. Abra o Sideloadly (ou o AltServer, no caso do AltStore).
3. Selecione/arraste o arquivo `NR-Seguranca-unsigned.ipa`.
4. Informe **o seu Apple ID e a sua senha** — somente dentro do programa, na
   janela dele. Veja o aviso de segurança abaixo.
5. Clique em **Start/Install** e espere terminar. O ícone do NR Segurança
   aparece na tela inicial do iPhone.

### 4. Autorizar o app no iPhone (só na primeira vez)

Na primeira abertura, o iPhone pode dizer que o desenvolvedor não é confiável.
Para autorizar:

**Ajustes → Geral → VPN e Gerenciamento de Dispositivo →** toque no seu
Apple ID → **Confiar**.

Depois disso o app abre normalmente.

### Avisos honestos do caminho gratuito

- **Expira em 7 dias.** Com Apple ID gratuito, a Apple só deixa o app
  assinado por você funcionar por 7 dias. Depois disso ele para de abrir e
  você precisa repetir a instalação (passo 3) para renovar. Com o AltStore,
  a renovação pode ser automática quando o PC estiver ligado e na mesma rede
  Wi-Fi. Seus dados dentro do app (normas seguidas etc.) não são apagados na
  renovação, desde que você instale por cima, sem apagar o app antes.
- **Limite de 3 apps.** Com Apple ID gratuito, você pode ter no máximo **3
  apps** instalados desse jeito ao mesmo tempo no iPhone.
- **Notificações:** os avisos locais do app (quando uma norma seguida muda,
  detectado ao abrir o app e a cada 6 horas com ele aberto) funcionam. O que
  **não** funciona é *push* instantâneo com o app fechado — isso exigiria um
  servidor próprio com APNs e conta de desenvolvedor paga.
- **Segurança da sua senha:** nunca compartilhe a senha do seu Apple ID com
  ninguém — nem por mensagem, nem em site nenhum. Ela só deve ser digitada
  dentro do Sideloadly/AltStore oficiais, baixados dos sites acima, porque é
  assim que a ferramenta assina o app em seu nome junto à Apple. Se você usa
  verificação em duas etapas, pode ser pedida uma **senha específica de app**
  (gerada em https://appleid.apple.com) — isso é normal nesses programas.

---

## Caminho C — TestFlight (pago, o jeito oficial)

Se um dia você quiser fugir do limite de 7 dias (ou publicar na App Store):

1. Assine o **Apple Developer Program** (US$ 99/ano) — dá para assinar pelo
   próprio iPhone, no app **Apple Developer**.
2. O build continua podendo ser feito na nuvem (GitHub Actions ou serviços
   como Codemagic), mas assinado com o certificado da sua conta paga.
3. Você envia o app para o **App Store Connect** e instala no iPhone pelo
   app **TestFlight**, sem expirar em 7 dias e podendo convidar outras
   pessoas para testar.

É o caminho mais confortável a longo prazo, mas custa a anuidade. Para uso
pessoal, o Caminho B resolve de graça.

---

## Resumo rápido

| Quero… | Caminho | Custo | Limite |
|---|---|---|---|
| Usar no PC Windows | A (ou artifact do GitHub) | Grátis | Nenhum |
| Usar no iPhone sem Mac | B (GitHub Actions + sideload) | Grátis | Renovar a cada 7 dias; máx. 3 apps |
| Usar no iPhone sem renovar / publicar | C (TestFlight) | US$ 99/ano | — |
