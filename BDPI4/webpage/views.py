"""
Página pública do laboratório (one-page), login, pedido de credenciais e recuperação da palavra-passe.
O botão "Área reservada" abre um painel lateral com o login; ao entrar,
a sessão é aberta e o utilizador vai direto para o backoffice.
"""
import re

from django.contrib.auth.hashers import check_password
from django.shortcuts import redirect, render
from django.utils.html import escape
from django.views.decorators.http import require_POST

from core import recuperacao
from core.auth import autenticar, hash_password, iniciar_sessao
from core.db import DatabaseError, chamar, mensagem_erro, query_one
from core.email import enviar_email, html_simples

METRICAS = [
    {"label": "Desenho e planeamento", "valor": "CAD", "legenda": "Precisão digital"},
    {"label": "Produção avançada", "valor": "3D", "legenda": "Fresagem + impressão"},
    {"label": "Verificação final", "valor": "QC", "legenda": "Controlo de qualidade"},
]

TECNOLOGIAS = [
    "Scanners 3D", "Design CAD/CAM", "Fresagem de precisão",
    "Impressão 3D", "Fornos cerâmicos", "Controlo de qualidade",
]

SERVICOS = [
    {"numero": "01", "titulo": "Prótese fixa & estética",
     "texto": "Coroas, pontes, facetas e inlays/onlays desenhados para integrar função, resistência e naturalidade.",
     "tags": ["CERÂMICA", "ZIRCÓNIA", "FACETAS"]},
    {"numero": "02", "titulo": "Implantologia",
     "texto": "Soluções unitárias e reabilitações totais sobre implantes, planeadas em proximidade com a equipa clínica.",
     "tags": ["HÍBRIDAS", "SOBREDENTADURAS", "BARRAS"]},
    {"numero": "03", "titulo": "Prótese removível",
     "texto": "Próteses acrílicas e esqueléticas personalizadas, com atenção ao conforto, adaptação e durabilidade.",
     "tags": ["ACRÍLICO", "ESQUELÉTICA", "REPARAÇÕES"]},
    {"numero": "04", "titulo": "Ortodontia",
     "texto": "Aparelhos, contenções e dispositivos produzidos à medida a partir de moldagem convencional ou digital.",
     "tags": ["ALINHADORES", "CONTENÇÕES", "DISPOSITIVOS"]},
]

# Contactos da secção "Contactos" (morada, telefone e redes ainda são os do protótipo — trocar pelos reais)
CONTACTOS = {
    "email": "admin@labcatdomingos.pt",
    "telefone": "+351 220 000 000",
    "telefone_link": "+351220000000",
    "morada": ["Rua do Campo Alegre, 1021", "4150—180 Porto, Portugal"],
    "linkedin": "#",
    "instagram": "#",
}


TIPOS_ENTIDADE = ["Clínica dentária", "Consultório médico-dentário", "Hospital", "Médico dentista independente", "Outra"]
CAMPOS_PEDIDO = ["entidade", "nif", "tipo_entidade", "morada", "responsavel", "email", "telefone"]


def _pagina(request, login_aberto=False, erro=None, email="", pedido=None, status=200):
    return render(request, "webpage/inicio.html", {
        "metricas": METRICAS, "tecnologias": TECNOLOGIAS, "servicos": SERVICOS, "contactos": CONTACTOS,
        "login_aberto": login_aberto, "erro": erro, "email": email,
        "tipos_entidade": TIPOS_ENTIDADE,
        "pedido": pedido or {"dados": {}, "erros": [], "enviado": request.GET.get("pedido") == "enviado"},
    }, status=status)


def nif_valido(nif):
    """NIF português: 9 algarismos e dígito de controlo (módulo 11)."""
    if not re.fullmatch(r"\d{9}", nif or ""):
        return False
    soma = sum(int(nif[i]) * (9 - i) for i in range(8))
    resto = 11 - soma % 11
    return int(nif[8]) == (0 if resto >= 10 else resto)


def _password_erros(password, confirmar):
    erros = []
    if len(password) < 8:
        erros.append("A palavra-passe tem de ter pelo menos 8 caracteres.")
    elif not (re.search(r"[A-Za-z]", password) and re.search(r"\d", password)):
        erros.append("A palavra-passe tem de ter letras e números.")
    if password != confirmar:
        erros.append("As palavras-passe não coincidem.")
    return erros


def inicio(request):
    return _pagina(request)


def area_reservada(request):
    if request.method != "POST":
        # Quem já tem sessão e abre o link vai direto para o backoffice
        if "id_utilizador" in request.session:
            return redirect("inicio")
        return _pagina(request, login_aberto=True)

    # Um login novo substitui sempre a sessão que existir (entra na conta do formulário)

    email = request.POST.get("email", "").strip()
    password = request.POST.get("password", "")
    u = autenticar(email, password)
    if not u:
        # Conta pedida na webpage e ainda por aprovar: só se diz com a palavra-passe certa
        pendente = query_one(
            """SELECT u.password_hash FROM utilizador u JOIN cliente c ON c.id_utilizador = u.id_utilizador
               WHERE lower(u.email) = lower(%s) AND c.pendente_aprovacao""", [email])
        if pendente and check_password(password, pendente["password_hash"]):
            erro = "A sua conta ainda aguarda aprovação do laboratório. Receberá um e-mail quando for aprovada."
        else:
            erro = "E-mail ou palavra-passe incorretos."
        # Volta a mostrar a página com o painel aberto, o erro e o e-mail escrito
        return _pagina(request, login_aberto=True, erro=erro, email=email)
    request.session.flush()
    iniciar_sessao(request, u, lembrar=bool(request.POST.get("lembrar")))
    return redirect("inicio")   # core: dashboard, trabalhos ou área do cliente, conforme o perfil


# ---------------------------------------------------------------------
# Pedir credenciais (formulário na secção Contactos)
# A conta fica pendente até um administrador a aprovar em Gestão → Clientes.
# ---------------------------------------------------------------------
@require_POST
def pedir_credenciais(request):
    d = {k: (request.POST.get(k) or "").strip() for k in CAMPOS_PEDIDO}
    d["email"] = d["email"].lower()
    d["nif"] = re.sub(r"[\s.\-]", "", d["nif"])     # tira espaços, pontos e traços
    if request.POST.get("site_web"):          # campo escondido: só os robôs o preenchem
        return redirect("/?pedido=enviado#pedir-credenciais")

    erros = []
    if not all(d[k] for k in ("entidade", "nif", "responsavel", "email", "telefone")):
        erros.append("Preencha os campos obrigatórios.")
    if d["nif"] and not re.fullmatch(r"\d{9}", d["nif"]):
        erros.append("O NIF tem de ter 9 algarismos.")
    elif d["nif"] and not nif_valido(d["nif"]):
        erros.append("NIF inválido: confirme os algarismos (o último não corresponde a um NIF português).")
    if d["email"] and not re.fullmatch(r"[^@\s]+@[^@\s]+\.[^@\s]+", d["email"]):
        erros.append("E-mail inválido.")
    if d["tipo_entidade"] and d["tipo_entidade"] not in TIPOS_ENTIDADE:
        erros.append("Tipo de entidade inválido.")
    erros += _password_erros(request.POST.get("password", ""), request.POST.get("password2", ""))
    if not request.POST.get("consentimento"):
        erros.append("Tem de aceitar o tratamento dos dados para analisarmos o pedido.")

    if not erros:
        try:
            chamar("sp_pedir_conta", d["entidade"], d["nif"], d["tipo_entidade"], d["morada"], d["responsavel"],
                   d["email"], d["telefone"], hash_password(request.POST["password"]), None)
        except DatabaseError as exc:
            erros.append(mensagem_erro(exc))

    if erros:
        return _pagina(request, pedido={"dados": d, "erros": erros, "enviado": False}, status=400)

    enviar_email(
        d["email"], "Recebemos o seu pedido de acesso — LAB Catarina Domingos",
        f"Olá {d['responsavel']},\n\nRecebemos o pedido de acesso de {d['entidade']}.\n"
        "O laboratório vai confirmar os dados e enviaremos um e-mail quando a conta estiver aprovada.",
        html_simples("Pedido de acesso recebido",
                     [f"Olá {escape(d['responsavel'])},",
                      f"Recebemos o pedido de acesso de <strong>{escape(d['entidade'])}</strong>.",
                      "O laboratório vai confirmar os dados e enviaremos um e-mail quando a conta estiver aprovada."]),
        nome=d["responsavel"])
    return redirect("/?pedido=enviado#pedir-credenciais")


# ---------------------------------------------------------------------
# Recuperar a palavra-passe (link por e-mail; a app usa o código, via API)
# ---------------------------------------------------------------------
def recuperar(request):
    enviado = False
    if request.method == "POST":
        recuperacao.pedir(request.POST.get("email", ""), request.build_absolute_uri("/"))
        enviado = True                         # a mesma resposta, exista ou não a conta
    return render(request, "webpage/recuperar.html", {"enviado": enviado})


def recuperar_token(request, token):
    pedido = recuperacao.pedido_valido(token)
    if not pedido:
        return render(request, "webpage/recuperar.html", {"invalido": True}, status=400)
    erros = []
    if request.method == "POST":
        password = request.POST.get("password", "")
        erros = _password_erros(password, request.POST.get("password2", ""))
        if not erros:
            recuperacao.concluir(pedido, hash_password(password))
            return render(request, "webpage/recuperar.html", {"concluido": True})
    return render(request, "webpage/recuperar.html", {"nova": True, "pedido": pedido, "erros": erros})


# ---------------------------------------------------------------------
# Política de privacidade
# Os campos entre [ ] são placeholders: preencher antes de publicar.
# ---------------------------------------------------------------------
EMPRESA = {
    "nome": "[Denominação social]",
    "nipc": "[NIPC]",
    "morada": "Rua do Campo Alegre, 1021 / 4150—180 Porto, Portugal",
    "email": "admin@labcatdomingos.pt",
    "prazo_contactos": "[prazo, ex.: 12 meses]",
    "alojamento": "[nome e país do fornecedor de alojamento]",
    "atualizacao": "29 de dezembro de 2026",
}


def politica_privacidade(request):
    return render(request, "webpage/privacidade.html", {"empresa": EMPRESA})
