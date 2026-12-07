"""
Envio de e-mails pela API HTTPS do Brevo (o Render grátis bloqueia SMTP).

Sem BREVO_API_KEY nas variáveis de ambiente, o e-mail é apenas escrito no
terminal do servidor, para se poder testar tudo no computador.
"""
import json
import logging
import urllib.error
import urllib.request

from django.conf import settings

log = logging.getLogger(__name__)
URL_BREVO = "https://api.brevo.com/v3/smtp/email"


def enviar_email(para, assunto, texto, html=None, nome=None):
    """Envia um e-mail. Devolve True se foi aceite (ou escrito no terminal)."""
    if not settings.BREVO_API_KEY:
        print(f"\n===== E-MAIL (sem BREVO_API_KEY, não enviado) =====\nPara: {para}\nAssunto: {assunto}\n\n{texto}\n"
              "===================================================\n", flush=True)
        return True
    corpo = {
        "sender": {"name": settings.EMAIL_NOME_REMETENTE, "email": settings.EMAIL_REMETENTE},
        "to": [{"email": para, **({"name": nome} if nome else {})}],
        "subject": assunto,
        "textContent": texto,
    }
    if html:
        corpo["htmlContent"] = html
    pedido = urllib.request.Request(
        URL_BREVO, data=json.dumps(corpo).encode(), method="POST",
        headers={"api-key": settings.BREVO_API_KEY, "content-type": "application/json", "accept": "application/json"},
    )
    try:
        with urllib.request.urlopen(pedido, timeout=10) as resposta:
            return 200 <= resposta.status < 300
    except (urllib.error.URLError, TimeoutError) as exc:
        detalhe = exc.read().decode(errors="replace") if isinstance(exc, urllib.error.HTTPError) else str(exc)
        log.error("Falha ao enviar e-mail para %s: %s", para, detalhe)
        return False


def html_simples(titulo, paragrafos, botao=None, destaque=None):
    """HTML mínimo e legível em qualquer cliente de e-mail, com as cores da webpage."""
    partes = [f'<p style="margin:0 0 14px">{p}</p>' for p in paragrafos]
    if destaque:
        partes.append(f'<p style="margin:18px 0;font:600 28px/1 monospace;letter-spacing:6px;color:#070706">{destaque}</p>')
    if botao:
        texto, url = botao
        partes.append(f'<p style="margin:22px 0"><a href="{url}" style="background:#c9a33e;color:#070706;'
                      f'padding:12px 18px;text-decoration:none;font-weight:600;display:inline-block">{texto}</a></p>')
    return (
        '<div style="font-family:Arial,sans-serif;font-size:15px;line-height:1.5;color:#222;max-width:520px">'
        '<p style="font:600 13px Arial;letter-spacing:2px;color:#c9a33e;margin:0 0 18px">LAB CATARINA DOMINGOS</p>'
        f'<h1 style="font-size:20px;margin:0 0 16px;color:#070706">{titulo}</h1>{"".join(partes)}'
        '<p style="margin:26px 0 0;font-size:12px;color:#888">Laboratório de prótese dentária</p></div>'
    )
