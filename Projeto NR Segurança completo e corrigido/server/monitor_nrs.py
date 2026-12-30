#!/usr/bin/env python3
"""Monitor das Normas Regulamentadoras (NRs) — gera o feed.json do app.

Baixa a página oficial das NRs no gov.br, extrai os itens "NR-<n> - <TÍTULO>"
dos links da página e gera um feed JSON no formato que o app "NR Segurança"
consome:

    {
      "geradoEm": "2026-12-30T06:00:00Z",
      "normas": [
        {"id": 35, "titulo": "TRABALHO EM ALTURA", "situacao": "vigente",
         "hash": "<sha256 hex>", "atualizadoEm": "2026-12-30T06:00:00Z"}
      ]
    }

O hash de cada NR é calculado sobre o conteúdo normalizado do item na
página-índice (número + título normalizado + situação + href absoluto).
Se o item mudar na página, o hash muda e o app percebe a atualização.

Entre execuções, um arquivo de estado (state.json) guarda os hashes
conhecidos: o script imprime no stdout quais NRs mudaram, apareceram ou
sumiram. Na primeira execução ele só grava a base, sem reportar mudanças.

Somente biblioteca padrão do Python 3. Sem dependências.

Uso típico (ver README.md para cron e hospedagem):

    python3 monitor_nrs.py --output /var/www/feed.json --state /var/lib/nr/state.json

Teste offline, sem rede:

    python3 monitor_nrs.py --html-file exemplo.html --output feed.exemplo.json

Códigos de saída: 0 = sucesso; 1 = erro de rede/arquivo; 2 = erro de
parse/estrutura da página (nesse caso o feed anterior NÃO é sobrescrito).
"""

import argparse
import hashlib
import json
import os
import re
import sys
import tempfile
import unicodedata
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone
from html.parser import HTMLParser

URL_OFICIAL = (
    "https://www.gov.br/trabalho-e-emprego/pt-br/assuntos/"
    "inspecao-do-trabalho/seguranca-e-saude-no-trabalho/ctpp-nrs/"
    "normas-regulamentadoras-nrs"
)

USER_AGENT = (
    "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 "
    "(KHTML, like Gecko) Chrome/126.0 Safari/537.36"
)

# Abaixo disso, assumimos que a página mudou de estrutura (hoje são 38 NRs).
MINIMO_NRS = 30

# Texto do link no formato "NR-35 - TRABALHO EM ALTURA".
# Tolera espaços e hífen/travessão como separador.
PADRAO_ITEM = re.compile(r"^NR\s*-\s*(\d{1,2})\s*[-–—]\s*(.+)$", re.IGNORECASE)

# Marca de revogação no fim do título, ex.: "INSPEÇÃO PRÉVIA (REVOGADA)".
PADRAO_REVOGADA = re.compile(r"\(\s*REVOGAD[AO]\s*\)\s*$", re.IGNORECASE)


def agora_iso():
    """Instante atual em ISO 8601 UTC, ex.: 2026-12-30T06:00:00Z."""
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def normalizar_texto(texto):
    """Normaliza para comparação/hash: sem acento, minúsculo, espaços únicos.

    Assim, mudanças só de caixa, acentuação ou espaçamento na página não
    geram falso positivo de "NR alterada".
    """
    texto = unicodedata.normalize("NFKD", texto)
    texto = "".join(c for c in texto if not unicodedata.combining(c))
    texto = re.sub(r"\s+", " ", texto).strip().casefold()
    return texto


def limpar_titulo(titulo):
    """Título como vai para o feed: espaços únicos, sem sobras nas pontas."""
    return re.sub(r"\s+", " ", titulo).strip(" \t\r\n-–—")


class ExtratorDeLinks(HTMLParser):
    """Coleta (href, texto) de todas as âncoras <a> da página."""

    def __init__(self):
        super().__init__(convert_charrefs=True)
        self.links = []
        self._href_atual = None
        self._texto_atual = None

    def handle_starttag(self, tag, attrs):
        if tag == "a":
            href = dict(attrs).get("href") or ""
            self._href_atual = href.strip()
            self._texto_atual = []

    def handle_data(self, data):
        if self._texto_atual is not None:
            self._texto_atual.append(data)

    def handle_endtag(self, tag):
        if tag == "a" and self._texto_atual is not None:
            texto = "".join(self._texto_atual)
            if self._href_atual:
                self.links.append((self._href_atual, texto))
            self._href_atual = None
            self._texto_atual = None


def extrair_normas(html, url_base):
    """Extrai os itens de NR dos links da página.

    Retorna lista de dicts {id, titulo, situacao, hash} ordenada por id.
    Se a mesma NR aparecer mais de uma vez, vale a primeira ocorrência.
    """
    extrator = ExtratorDeLinks()
    extrator.feed(html)
    extrator.close()

    por_id = {}
    for href, texto in extrator.links:
        texto_limpo = re.sub(r"\s+", " ", texto).strip()
        m = PADRAO_ITEM.match(texto_limpo)
        if not m:
            continue
        numero = int(m.group(1))
        if numero in por_id:
            continue

        titulo = limpar_titulo(m.group(2))
        situacao = "vigente"
        if PADRAO_REVOGADA.search(titulo):
            situacao = "revogada"
            titulo = limpar_titulo(PADRAO_REVOGADA.sub("", titulo))

        # href absoluto, sem fragmento (#...), para o hash ser estável.
        href_absoluto = urllib.parse.urljoin(url_base, href)
        href_absoluto = urllib.parse.urldefrag(href_absoluto)[0]

        # A situação entra no hash: se uma NR for revogada, o título ganha
        # "(REVOGADA)", que removemos do campo titulo — sem a situação aqui,
        # a revogação passaria despercebida.
        conteudo = "\n".join(
            [
                str(numero),
                normalizar_texto(titulo),
                situacao,
                href_absoluto,
            ]
        )
        digest = hashlib.sha256(conteudo.encode("utf-8")).hexdigest()

        por_id[numero] = {
            "id": numero,
            "titulo": titulo,
            "situacao": situacao,
            "hash": digest,
        }

    return [por_id[n] for n in sorted(por_id)]


def baixar_pagina(url, timeout):
    """Baixa a página oficial. Levanta RuntimeError com mensagem em pt-BR."""
    requisicao = urllib.request.Request(
        url,
        headers={
            "User-Agent": USER_AGENT,
            "Accept": "text/html,application/xhtml+xml",
            "Accept-Language": "pt-BR,pt;q=0.9",
        },
    )
    try:
        with urllib.request.urlopen(requisicao, timeout=timeout) as resposta:
            corpo = resposta.read()
            charset = resposta.headers.get_content_charset() or "utf-8"
    except urllib.error.HTTPError as e:
        raise RuntimeError(
            f"o servidor respondeu HTTP {e.code} ao baixar {url}"
        ) from e
    except (urllib.error.URLError, TimeoutError, OSError) as e:
        raise RuntimeError(f"falha de rede ao baixar {url}: {e}") from e
    return corpo.decode(charset, errors="replace")


def ler_estado(caminho):
    """Lê o state.json. Retorna None se ele ainda não existe (1ª execução)."""
    if not os.path.exists(caminho):
        return None
    try:
        with open(caminho, "r", encoding="utf-8") as f:
            estado = json.load(f)
    except (OSError, json.JSONDecodeError) as e:
        raise RuntimeError(
            f"não consegui ler o arquivo de estado {caminho}: {e}. "
            "Apague-o para recomeçar a base do zero."
        ) from e
    if not isinstance(estado, dict) or not isinstance(
        estado.get("normas"), dict
    ):
        raise RuntimeError(
            f"arquivo de estado {caminho} em formato inesperado. "
            "Apague-o para recomeçar a base do zero."
        )
    return estado


def escrever_json_atomico(caminho, dados):
    """Escreve JSON via arquivo temporário + rename (nunca deixa feed parcial)."""
    diretorio = os.path.dirname(os.path.abspath(caminho))
    os.makedirs(diretorio, exist_ok=True)
    fd, temporario = tempfile.mkstemp(
        dir=diretorio, prefix=".tmp-", suffix=".json"
    )
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(dados, f, ensure_ascii=False, indent=2)
            f.write("\n")
            f.flush()
            os.fsync(f.fileno())
        # mkstemp cria o arquivo com 0600; o feed precisa ser legível pelo
        # servidor web que vai servi-lo.
        os.chmod(temporario, 0o644)
        os.replace(temporario, caminho)
    except BaseException:
        try:
            os.unlink(temporario)
        except OSError:
            pass
        raise


def main(argv=None):
    parser = argparse.ArgumentParser(
        description=(
            "Monitora a página oficial das NRs e gera o feed.json "
            "consumido pelo app NR Segurança."
        )
    )
    parser.add_argument(
        "--url",
        default=URL_OFICIAL,
        help="URL da página-índice das NRs (padrão: página oficial do gov.br)",
    )
    parser.add_argument(
        "--output",
        default="feed.json",
        help="caminho do feed gerado (padrão: feed.json)",
    )
    parser.add_argument(
        "--state",
        default="state.json",
        help="caminho do arquivo de estado (padrão: state.json)",
    )
    parser.add_argument(
        "--html-file",
        default=None,
        help="lê o HTML deste arquivo local em vez de baixar (teste offline)",
    )
    parser.add_argument(
        "--timeout",
        type=float,
        default=30.0,
        help="timeout do download em segundos (padrão: 30)",
    )
    args = parser.parse_args(argv)

    # --- Obtém o HTML -------------------------------------------------------
    try:
        if args.html_file:
            try:
                with open(args.html_file, "r", encoding="utf-8") as f:
                    html = f.read()
            except OSError as e:
                print(
                    f"Erro: não consegui ler o arquivo HTML local "
                    f"{args.html_file}: {e}",
                    file=sys.stderr,
                )
                return 1
        else:
            html = baixar_pagina(args.url, args.timeout)
    except RuntimeError as e:
        print(f"Erro: {e}", file=sys.stderr)
        return 1

    # --- Extrai e valida ----------------------------------------------------
    normas = extrair_normas(html, args.url)
    if len(normas) < MINIMO_NRS:
        print(
            f"Erro: encontrei apenas {len(normas)} NR(s) na página "
            f"(esperado pelo menos {MINIMO_NRS}). A estrutura da página "
            "provavelmente mudou; o feed anterior foi mantido sem alterações.",
            file=sys.stderr,
        )
        return 2

    # --- Compara com o estado anterior --------------------------------------
    try:
        estado_anterior = ler_estado(args.state)
    except RuntimeError as e:
        print(f"Erro: {e}", file=sys.stderr)
        return 1

    agora = agora_iso()
    anteriores = estado_anterior["normas"] if estado_anterior else {}

    mudaram, apareceram = [], []
    for norma in normas:
        anterior = anteriores.get(str(norma["id"]))
        if anterior is None:
            apareceram.append(norma)
            norma["atualizadoEm"] = agora
        elif anterior.get("hash") != norma["hash"]:
            mudaram.append((anterior, norma))
            norma["atualizadoEm"] = agora
        else:
            # Sem mudança: preserva o atualizadoEm de quando ela mudou.
            norma["atualizadoEm"] = anterior.get("atualizadoEm", agora)

    ids_atuais = {str(n["id"]) for n in normas}
    sumiram = [
        (chave, a) for chave, a in anteriores.items() if chave not in ids_atuais
    ]

    # --- Grava feed e estado (atomicamente) ---------------------------------
    feed = {"geradoEm": agora, "normas": normas}
    novo_estado = {
        "versao": 1,
        "url": args.url,
        "geradoEm": agora,
        "normas": {
            str(n["id"]): {
                "titulo": n["titulo"],
                "situacao": n["situacao"],
                "hash": n["hash"],
                "atualizadoEm": n["atualizadoEm"],
            }
            for n in normas
        },
    }
    try:
        escrever_json_atomico(args.output, feed)
        escrever_json_atomico(args.state, novo_estado)
    except OSError as e:
        print(f"Erro: não consegui gravar os arquivos de saída: {e}",
              file=sys.stderr)
        return 1

    # --- Relatório no stdout -------------------------------------------------
    if estado_anterior is None:
        print(
            f"Primeira execução: base gravada com {len(normas)} NRs em "
            f"{args.output} (estado em {args.state}). "
            "Nenhuma mudança reportada."
        )
    else:
        for anterior, norma in mudaram:
            print(
                f"NR-{norma['id']} alterada: "
                f"\"{anterior.get('titulo', '?')}\" -> \"{norma['titulo']}\""
                + (
                    f" (situação: {anterior.get('situacao')} -> "
                    f"{norma['situacao']})"
                    if anterior.get("situacao") != norma["situacao"]
                    else ""
                )
            )
        for norma in apareceram:
            print(f"NR-{norma['id']} nova na página: \"{norma['titulo']}\"")
        for chave, anterior in sumiram:
            print(
                f"NR-{chave} sumiu da página: "
                f"\"{anterior.get('titulo', '?')}\" "
                "(verifique se foi revogada ou se a página mudou)"
            )
        if not (mudaram or apareceram or sumiram):
            print(f"Sem mudanças: {len(normas)} NRs iguais à execução anterior.")
        else:
            print(
                f"Resumo: {len(mudaram)} alterada(s), {len(apareceram)} "
                f"nova(s), {len(sumiram)} removida(s); "
                f"{len(normas)} NRs no feed {args.output}."
            )
    return 0


if __name__ == "__main__":
    sys.exit(main())
