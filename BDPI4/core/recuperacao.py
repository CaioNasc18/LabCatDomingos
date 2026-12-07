"""
Recuperação da palavra-passe (tabela recuperacao_password, script 07).

Um pedido gera:
  - um token para o link do site:   /recuperar/<token>/
  - um código de 6 dígitos para a app Flutter (validado pela API Node)
Na BD só ficam resumos SHA-256 (iguais aos da API):
  token_hash  = sha256(token)
  codigo_hash = sha256(token_hash + ":" + codigo)
Válido 1 hora, uma só utilização; o código aceita no máximo 5 tentativas.
"""
import hashlib
import secrets

from django.conf import settings
from django.utils.html import escape

from .db import execute, query_one
from .email import enviar_email, html_simples

VALIDADE_MINUTOS = 60
MAX_PEDIDOS_POR_HORA = 3


def _sha256(texto):
    return hashlib.sha256(texto.encode()).hexdigest()


def pedir(email, base_url, origem="web"):
    """Cria o pedido e envia o e-mail. Não diz se o e-mail existe (evita descobrir contas)."""
    u = query_one(
        "SELECT id_utilizador, nome, email FROM utilizador WHERE lower(email) = lower(%s) AND ativo",
        [(email or "").strip()])
    if not u:
        return
    recentes = query_one(
        """SELECT count(*) AS n FROM recuperacao_password
           WHERE id_utilizador = %s AND data_criacao > now() - interval '1 hour'""", [u["id_utilizador"]])["n"]
    if recentes >= MAX_PEDIDOS_POR_HORA:
        return

    token = secrets.token_urlsafe(32)
    codigo = f"{secrets.randbelow(1_000_000):06d}"
    token_hash = _sha256(token)
    # Um pedido novo anula os anteriores ainda por usar
    execute("UPDATE recuperacao_password SET usado_em = now() WHERE id_utilizador = %s AND usado_em IS NULL",
            [u["id_utilizador"]])
    execute(
        """INSERT INTO recuperacao_password (id_utilizador, token_hash, codigo_hash, origem, expira_em)
           VALUES (%s, %s, %s, %s, now() + make_interval(mins => %s))""",
        [u["id_utilizador"], token_hash, _sha256(f"{token_hash}:{codigo}"), origem, VALIDADE_MINUTOS])

    link = f"{(settings.SITE_URL or base_url).rstrip('/')}/recuperar/{token}/"
    texto = (f"Olá {u['nome']},\n\nRecebemos um pedido para repor a palavra-passe da sua conta.\n\n"
             f"No computador, abra este link:\n{link}\n\nNa aplicação, use o código: {codigo}\n\n"
             f"O link e o código são válidos durante {VALIDADE_MINUTOS} minutos e só podem ser usados uma vez.\n"
             "Se não fez este pedido, ignore este e-mail: a palavra-passe atual mantém-se.")
    html = html_simples(
        "Repor a palavra-passe",
        [f"Olá {escape(u['nome'])},", "Recebemos um pedido para repor a palavra-passe da sua conta.",
         "No computador, use o botão. Na aplicação, escreva este código:"],
        botao=("Escolher nova palavra-passe", link), destaque=codigo)
    html = html.replace("</div>", f'<p style="font-size:13px;color:#666">Válido durante {VALIDADE_MINUTOS} minutos, '
                                  "uma única vez. Se não fez este pedido, ignore este e-mail.</p></div>", 1)
    enviar_email(u["email"], "Repor a palavra-passe — LAB Catarina Domingos", texto, html, nome=u["nome"])


def pedido_valido(token):
    """Devolve o pedido ativo correspondente ao token do link, ou None."""
    if not token or len(token) > 100:
        return None
    return query_one(
        """SELECT r.id_recuperacao, r.id_utilizador, u.email, u.nome
           FROM vw_recuperacoes_ativas r JOIN utilizador u ON u.id_utilizador = r.id_utilizador
           WHERE r.token_hash = %s AND u.ativo""", [_sha256(token)])


def concluir(pedido, password_hash):
    """Grava a nova palavra-passe e fecha o pedido (e todos os outros desse utilizador)."""
    execute("UPDATE utilizador SET password_hash = %s WHERE id_utilizador = %s",
            [password_hash, pedido["id_utilizador"]])
    execute("UPDATE recuperacao_password SET usado_em = now() WHERE id_utilizador = %s AND usado_em IS NULL",
            [pedido["id_utilizador"]])
