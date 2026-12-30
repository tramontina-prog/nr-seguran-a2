# Monitor das NRs — `monitor_nrs.py`

Script que vigia a página oficial das Normas Regulamentadoras e gera o
`feed.json` que o app **NR Segurança** consulta para saber se alguma NR mudou.

- Página monitorada:
  <https://www.gov.br/trabalho-e-emprego/pt-br/assuntos/inspecao-do-trabalho/seguranca-e-saude-no-trabalho/ctpp-nrs/normas-regulamentadoras-nrs>
- Requisitos: Python 3.8+ — **somente biblioteca padrão**, nada para instalar.

## O que ele faz

1. Baixa a página oficial (com User-Agent de navegador e timeout de 30s).
2. Extrai dos links os itens no formato `NR-<número> - <TÍTULO>`
   (NR-1 a NR-38; NR-2 e NR-27 vêm marcadas com `(REVOGADA)` no título e
   viram `"situacao": "revogada"` no feed).
3. Calcula um hash SHA-256 de cada item sobre o conteúdo normalizado
   (número + título normalizado + situação + endereço absoluto do link).
   Se o item mudar na página, o hash muda.
4. Compara com a execução anterior (arquivo de estado `state.json`) e imprime
   no terminal quais NRs **mudaram**, **apareceram** ou **sumiram**.
   Na primeira execução ele só grava a base, sem reportar mudanças.
5. Grava o `feed.json` de forma atômica (arquivo temporário + rename), para o
   app nunca ler um feed pela metade.

Formato do feed gerado (exatamente o que o app consome):

```json
{
  "geradoEm": "2026-12-30T06:00:00Z",
  "normas": [
    {
      "id": 35,
      "titulo": "TRABALHO EM ALTURA",
      "situacao": "vigente",
      "hash": "6ff175c2c1c5953bcb3ff1e74f7ab209b12e200301fd60204c42d11a4ccd458a",
      "atualizadoEm": "2026-12-30T06:00:00Z"
    }
  ]
}
```

- `geradoEm`: quando o feed foi gerado (UTC, ISO 8601).
- `atualizadoEm` de cada NR: quando **aquela NR** mudou pela última vez
  (NRs sem mudança mantêm a data antiga entre execuções).
- As normas vêm ordenadas por `id`.

### Proteções

- Se forem encontradas **menos de 30 NRs**, o script entende que a página
  mudou de estrutura, sai com erro (código 2) e **não sobrescreve** o feed
  bom anterior nem o estado.
- Erro de rede/arquivo: mensagem clara em português e código de saída 1.
- Sucesso: código de saída 0.

## Como rodar manualmente

```bash
cd server
python3 monitor_nrs.py
```

Isso gera `feed.json` e `state.json` na pasta atual. Opções:

| Opção         | Padrão      | Para quê                                            |
|---------------|-------------|-----------------------------------------------------|
| `--url`       | página oficial | Outra URL de página-índice                       |
| `--output`    | `feed.json` | Onde gravar o feed                                  |
| `--state`     | `state.json`| Onde guardar o estado entre execuções               |
| `--html-file` | —           | Lê HTML de arquivo local em vez de baixar (teste)   |
| `--timeout`   | `30`        | Timeout do download, em segundos                    |

Exemplo com caminhos absolutos (recomendado em servidor):

```bash
python3 /opt/nr-seguranca/server/monitor_nrs.py \
  --output /var/www/nr-seguranca/feed.json \
  --state  /var/lib/nr-seguranca/state.json
```

> Mantenha o `state.json` entre execuções: é ele que permite dizer o que
> mudou e preservar o `atualizadoEm` de cada NR. Se ele for apagado, a
> próxima execução vira "primeira execução" de novo (sem alarme falso, mas
> também sem detectar o que mudou nesse meio-tempo).

## Como agendar (cron, de hora em hora)

No servidor, `crontab -e` e adicione (ajuste os caminhos):

```cron
# Monitor das NRs: roda no minuto 7 de cada hora, log em arquivo
7 * * * * /usr/bin/python3 /opt/nr-seguranca/server/monitor_nrs.py --output /var/www/nr-seguranca/feed.json --state /var/lib/nr-seguranca/state.json >> /var/log/nr-seguranca/monitor.log 2>&1
```

De hora em hora é mais que suficiente: as NRs mudam poucas vezes por ano, e
não há motivo para martelar o gov.br. O log guarda o histórico do que mudou
e quando.

## Como hospedar o `feed.json`

O feed é um arquivo estático comum: qualquer hospedagem que sirva o arquivo
por **HTTPS** funciona. Opções:

- **Servidor próprio / VPS**: aponte `--output` para dentro da pasta pública
  do seu servidor web (nginx/Apache/Caddy) e o cron mantém o arquivo fresco.
  É o caminho mais simples, porque o monitor e o arquivo moram no mesmo lugar.
- **GitHub Pages**: rode o monitor num GitHub Actions agendado (cron do
  Actions), faça commit do `feed.json` gerado e sirva pelo Pages. Nesse caso
  guarde também o `state.json` no repositório, senão toda execução vira
  "primeira execução".
- **Qualquer hospedagem estática** (Cloudflare Pages, Netlify, S3 + CDN etc.):
  gere o feed onde o monitor roda e publique o arquivo no serviço escolhido.

Cuidados:

- Use **HTTPS** (o app pode bloquear HTTP puro).
- Se houver CDN/cache na frente, configure cache curto (ex.: 5–15 min) para
  o `feed.json`, senão uma atualização pode demorar a aparecer no app.
- O arquivo é gravado com permissão de leitura pública (644).

## Como apontar o app para o feed

No projeto Flutter, edite `lib/config.dart` e troque o placeholder pela URL
pública do seu feed:

```dart
static const String feedUrl = 'https://seu-dominio.com.br/nr-seguranca/feed.json';
```

Enquanto o `feedUrl` contiver `example.com`, o app avisa que o feed ainda não
foi configurado. Depois de trocar, gere uma nova build do app.

## Teste offline (sem rede)

O repositório traz um exemplo para testar sem baixar nada:

- `exemplo.html` — imitação da estrutura da página oficial, com os 38 itens
  `NR-1` … `NR-38` e NR-2/NR-27 marcadas `(REVOGADA)`. Os endereços dos links
  são fictícios (apenas plausíveis); os títulos seguem os das NRs.
- `feed.exemplo.json` — feed gerado a partir desse exemplo.

```bash
cd server
python3 monitor_nrs.py --html-file exemplo.html \
  --output feed.exemplo.json --state /tmp/nr-state-teste.json
python3 -m json.tool feed.exemplo.json   # valida o JSON
```

Rodando uma segunda vez com um título alterado numa cópia do exemplo, o
script imprime a NR alterada — foi assim que a detecção de mudança foi
testada.

> **Honestidade sobre os testes:** o monitor foi testado **offline**, contra
> o `exemplo.html`. O download da página real do gov.br **não** foi exercitado
> no ambiente de desenvolvimento (sem acesso de rede por lá). Antes de pôr em
> produção, rode uma vez manualmente no servidor e confira se ele encontra as
> 38 NRs; se a página real tiver alguma particularidade (ex.: links montados
> via JavaScript), é aí que ela aparece.

## Limitações

- **O hash enxerga o item na página-índice, não o texto da norma.** Ele é
  calculado sobre número, título, situação e endereço do link. Se o texto
  interno de uma NR for alterado (nova redação de um item, novo anexo) **sem**
  mudar o título nem o link na página-índice, o hash **não muda** e o app não
  percebe. Na prática, alterações relevantes costumam vir acompanhadas de
  portaria nova e, muitas vezes, de link novo — mas não é garantia.
  Para cobrir esse caso seria preciso baixar e hashear o conteúdo de cada NR
  (38 páginas/PDFs), o que este monitor deliberadamente não faz.
- **Mudança de estrutura da página** (novo layout, links com outro formato)
  faz o script encontrar menos de 30 NRs e parar com erro, mantendo o feed
  anterior. É um comportamento seguro, mas exige ajuste do script — fique de
  olho no log do cron.
- **Falso positivo possível:** se o gov.br só trocar o endereço do link ou a
  grafia do título, o hash muda e o app avisa "NR atualizada" mesmo sem
  mudança de conteúdo. A normalização (sem acento, minúsculas, espaços
  únicos) evita os casos mais bobos, mas não todos.
- O `atualizadoEm` reflete quando o **monitor percebeu** a mudança, não a
  data oficial da portaria.
