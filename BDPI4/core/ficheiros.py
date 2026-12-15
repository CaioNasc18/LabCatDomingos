"""
Fotografias e ficheiros técnicos das encomendas.

O backoffice e a API da app guardam tudo no mesmo sítio, no Neon:
  - tabela ficheiro           -> o registo (trabalho, autor, visibilidade, nome, tamanho)
  - tabela ficheiro_conteudo  -> o conteúdo (id_ficheiro, content_type, conteudo)
As fotografias também vão para ficheiro, com tipo_ficheiro = 'imagem', como na app.

Para ler, procura-se por esta ordem, para os registos antigos continuarem a abrir:
  1. ficheiro_conteudo (pelo id_ficheiro)
  2. anexo_conteudo    (modo ARMAZENAMENTO=bd do script 06, pelo caminho)
  3. disco (MEDIA_ROOT) (registos ainda mais antigos; no Render já se perderam)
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
TIPOS_VISUALIZAVEIS = ("image/jpeg", "image/png", "image/webp", "image/gif", "application/pdf")

mimetypes.add_type("model/stl", ".stl")
mimetypes.add_type("application/dicom", ".dcm")
mimetypes.add_type("image/heic", ".heic")


class FicheiroInvalido(ValueError):
    pass


class FicheiroIndisponivel(Exception):
    """O registo existe, mas o conteúdo já não está guardado (ex.: disco do Render apagado)."""


def extensao(nome):
    return Path(nome or "").suffix.lower().lstrip(".")


def visualizavel(nome, content_type=None):
    """True se o browser consegue mostrar o ficheiro (imagem comum ou PDF)."""
    if content_type:
        return content_type.split(";")[0].strip().lower() in TIPOS_VISUALIZAVEIS
    return extensao(nome) in EXTENSOES_VISUALIZAVEIS


def _nome_seguro(nome):
    nome = Path(nome).name
    nome = re.sub(r"[^A-Za-z0-9._-]+", "_", nome).strip("._") or "ficheiro"
    return nome[:120]


def guardar(upload, id_encomenda, id_encomenda_tipo, id_utilizador, visibilidade):
    """Regista o ficheiro em `ficheiro` e guarda o conteúdo em `ficheiro_conteudo` (Neon). Devolve o id."""
    ext = extensao(upload.name)
    if ext not in EXTENSOES:
        raise FicheiroInvalido(f"{upload.name}: formato .{ext or '?'} não aceite. Use STL, PLY, OBJ, DICOM, PDF, ZIP, JPG ou PNG.")
    if upload.size > settings.TAMANHO_MAXIMO_FICHEIRO:
        limite = settings.TAMANHO_MAXIMO_FICHEIRO // (1024 * 1024)
        raise FicheiroInvalido(f"{upload.name}: excede o limite de {limite} MB por ficheiro.")
    if visibilidade not in ("interna", "cliente"):
        visibilidade = "interna"

    # O caminho já não aponta para o disco: serve só de identificador legível (e para registos antigos)
    caminho = (Path("encomendas") / str(id_encomenda) / f"{uuid.uuid4().hex[:8]}_{_nome_seguro(upload.name)}").as_posix()
    original = Path(upload.name).name[:255]
    tipo_ficheiro = "imagem" if ext in EXTENSOES_FOTO else ext.upper()
    content_type = (getattr(upload, "content_type", None) or mimetypes.guess_type(original)[0]
                    or "application/octet-stream")

    id_ficheiro = execute(
        """INSERT INTO ficheiro (id_encomenda_tipo, id_utilizador, tipo_ficheiro, ficheiro_path, visibilidade,
                                 tamanho_ficheiro, nome_original)
           VALUES (%s, %s, %s, %s, %s, %s, %s) RETURNING id_ficheiro""",
        [id_encomenda_tipo, id_utilizador, tipo_ficheiro, caminho, visibilidade, upload.size, original],
    )
    execute(
        "INSERT INTO ficheiro_conteudo (id_ficheiro, content_type, conteudo) VALUES (%s, %s, %s)",
        [id_ficheiro, content_type, b"".join(upload.chunks())],
    )
    return id_ficheiro


def nome_original(caminho, guardado=None):
    """Nome com que o ficheiro foi enviado. Registos antigos: encomendas/3/ab12cd34_scan.stl -> scan.stl"""
    if guardado:
        return guardado
    base = Path(caminho or "ficheiro").name
    return base.split("_", 1)[1] if re.match(r"^[0-9a-f]{8}_", base) else base


def _resposta(dados, content_type, nome, descarregar):
    resposta = HttpResponse(bytes(dados), content_type=content_type)
    resposta.headers["Content-Disposition"] = content_disposition_header(descarregar, nome)
    return resposta


def enviar(tipo, id_anexo, caminho, nome, descarregar=True):
    """Resposta HTTP com o ficheiro: anexo (descarregar) ou inline (ver no browser)."""
    # 1. Conteúdo no Neon, partilhado com a app
    if tipo == "ficheiro":
        linha = query_one("SELECT content_type, conteudo FROM ficheiro_conteudo WHERE id_ficheiro = %s", [id_anexo])
        if linha:
            ct = linha["content_type"] or mimetypes.guess_type(nome)[0] or "application/octet-stream"
            return _resposta(linha["conteudo"], ct, nome, descarregar or not visualizavel(nome, ct))

    ct = mimetypes.guess_type(nome)[0] or mimetypes.guess_type(caminho or "")[0] or "application/octet-stream"
    descarregar = descarregar or not visualizavel(nome, ct)

    # 2. Modo antigo ARMAZENAMENTO=bd (script 06)
    if caminho:
        linha = query_one("SELECT conteudo FROM anexo_conteudo WHERE ficheiro_path = %s", [caminho])
        if linha:
            return _resposta(linha["conteudo"], ct, nome, descarregar)

        # 3. Disco (registos de antes desta alteração)
        destino = (Path(settings.MEDIA_ROOT) / caminho).resolve()
        if Path(settings.MEDIA_ROOT).resolve() not in destino.parents:
            raise Http404("Ficheiro não encontrado.")
        if destino.is_file():
            return FileResponse(open(destino, "rb"), as_attachment=descarregar, filename=nome, content_type=ct)
    raise FicheiroIndisponivel(nome)
