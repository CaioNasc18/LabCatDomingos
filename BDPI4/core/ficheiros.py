"""
Fotografias e ficheiros técnicos das encomendas.

A BD guarda sempre o registo (fotografia/ficheiro) com o caminho e o nome original.
O conteúdo fica onde ARMAZENAMENTO indicar (settings.py):
  - "disco": pasta MEDIA_ROOT (desenvolvimento);
  - "bd":    tabela anexo_conteudo (Render, cujo disco é temporário).
Para ler, procura-se primeiro na BD e depois no disco, por isso os ficheiros antigos
continuam acessíveis se se mudar de modo.
"""
import mimetypes
import re
import uuid
from pathlib import Path

from django.conf import settings
from django.http import FileResponse, Http404, HttpResponse
from django.utils.http import content_disposition_header

from .db import execute, query_one

EXTENSOES_FOTO = {"jpg", "jpeg", "png", "webp", "heic"}
EXTENSOES_FICHEIRO = {"stl", "ply", "obj", "dcm", "dicom", "pdf", "zip"}
EXTENSOES = EXTENSOES_FOTO | EXTENSOES_FICHEIRO
# O browser consegue mostrar estes diretamente (os restantes só se descarregam)
EXTENSOES_VISUALIZAVEIS = {"jpg", "jpeg", "png", "webp", "pdf"}

mimetypes.add_type("model/stl", ".stl")
mimetypes.add_type("application/dicom", ".dcm")


class FicheiroInvalido(ValueError):
    pass


class FicheiroIndisponivel(Exception):
    """O registo existe, mas o conteúdo já não está guardado (ex.: disco do Render apagado)."""


def extensao(nome):
    return Path(nome or "").suffix.lower().lstrip(".")


def _nome_seguro(nome):
    nome = Path(nome).name
    nome = re.sub(r"[^A-Za-z0-9._-]+", "_", nome).strip("._") or "ficheiro"
    return nome[:120]


def _gravar_conteudo(relativo, upload):
    if settings.ARMAZENAMENTO == "bd":
        dados = b"".join(upload.chunks())
        execute("INSERT INTO anexo_conteudo (ficheiro_path, conteudo) VALUES (%s, %s)", [relativo, dados])
        return
    destino = Path(settings.MEDIA_ROOT) / relativo
    destino.parent.mkdir(parents=True, exist_ok=True)
    with open(destino, "wb") as f:
        for bloco in upload.chunks():
            f.write(bloco)


def guardar(upload, id_encomenda, id_encomenda_tipo, id_utilizador, visibilidade):
    """Guarda o conteúdo e regista-o em fotografia ou ficheiro. Devolve o tipo."""
    ext = extensao(upload.name)
    if ext not in EXTENSOES:
        raise FicheiroInvalido(f"{upload.name}: formato .{ext or '?'} não aceite. Use STL, PLY, OBJ, DICOM, PDF, ZIP, JPG ou PNG.")
    if upload.size > settings.TAMANHO_MAXIMO_FICHEIRO:
        limite = settings.TAMANHO_MAXIMO_FICHEIRO // (1024 * 1024)
        raise FicheiroInvalido(f"{upload.name}: excede o limite de {limite} MB por ficheiro.")
    if visibilidade not in ("interna", "cliente"):
        visibilidade = "interna"

    relativo = (Path("encomendas") / str(id_encomenda) / f"{uuid.uuid4().hex[:8]}_{_nome_seguro(upload.name)}").as_posix()
    original = Path(upload.name).name[:255]
    _gravar_conteudo(relativo, upload)

    if ext in EXTENSOES_FOTO:
        execute(
            """INSERT INTO fotografia (id_encomenda_tipo, id_utilizador, ficheiro_path, visibilidade,
                                       tamanho_ficheiro, nome_original)
               VALUES (%s, %s, %s, %s, %s, %s)""",
            [id_encomenda_tipo, id_utilizador, relativo, visibilidade, upload.size, original],
        )
        return "fotografia"
    execute(
        """INSERT INTO ficheiro (id_encomenda_tipo, id_utilizador, tipo_ficheiro, ficheiro_path, visibilidade,
                                 tamanho_ficheiro, nome_original)
           VALUES (%s, %s, %s, %s, %s, %s, %s)""",
        [id_encomenda_tipo, id_utilizador, ext.upper(), relativo, visibilidade, upload.size, original],
    )
    return "ficheiro"


def nome_original(caminho, guardado=None):
    """Nome com que o ficheiro foi enviado. Registos antigos: encomendas/3/ab12cd34_scan.stl -> scan.stl"""
    if guardado:
        return guardado
    base = Path(caminho).name
    return base.split("_", 1)[1] if "_" in base else base


def enviar(caminho, nome, descarregar=True):
    """Resposta HTTP com o ficheiro: anexo (descarregar) ou inline (ver no browser)."""
    tipo = mimetypes.guess_type(nome)[0] or mimetypes.guess_type(caminho)[0] or "application/octet-stream"
    if not descarregar and extensao(nome) not in EXTENSOES_VISUALIZAVEIS:
        descarregar = True                       # ex.: STL — o browser não o mostra

    linha = query_one("SELECT conteudo FROM anexo_conteudo WHERE ficheiro_path = %s", [caminho])
    if linha:
        resposta = HttpResponse(bytes(linha["conteudo"]), content_type=tipo)
        # Mesmo cabeçalho que o FileResponse usa (nomes com acentos incluídos)
        resposta.headers["Content-Disposition"] = content_disposition_header(descarregar, nome)
        return resposta

    destino = (Path(settings.MEDIA_ROOT) / caminho).resolve()
    if Path(settings.MEDIA_ROOT).resolve() not in destino.parents:
        raise Http404("Ficheiro não encontrado.")
    if not destino.is_file():
        raise FicheiroIndisponivel(nome)
    return FileResponse(open(destino, "rb"), as_attachment=descarregar, filename=nome, content_type=tipo)
