"""
Página pública do laboratório (one-page).
O botão "Área reservada" abre um painel lateral com o login; ao entrar,
a sessão é aberta e o utilizador vai direto para o backoffice.
"""
from django.shortcuts import redirect, render

from core.auth import autenticar, iniciar_sessao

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

# Contactos da secção "Contactos" (iguais aos do protótipo no Figma Make — trocar pelos reais)
CONTACTOS = {
    "email": "admin@labcatdomingos.pt",
    "telefone": "+351 220 000 000",
    "telefone_link": "+351220000000",
    "morada": ["Rua do Campo Alegre, 1021", "4150—180 Porto, Portugal"],
    "linkedin": "#",
    "instagram": "#",
}


def _pagina(request, login_aberto=False, erro=None, email=""):
    return render(request, "webpage/inicio.html", {
        "metricas": METRICAS, "tecnologias": TECNOLOGIAS, "servicos": SERVICOS, "contactos": CONTACTOS,
        "login_aberto": login_aberto, "erro": erro, "email": email,
    })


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
    u = autenticar(email, request.POST.get("password", ""))
    if not u:
        # Volta a mostrar a página com o painel aberto, o erro e o e-mail escrito
        return _pagina(request, login_aberto=True, erro="E-mail ou palavra-passe incorretos.", email=email)
    request.session.flush()
    iniciar_sessao(request, u, lembrar=bool(request.POST.get("lembrar")))
    return redirect("inicio")   # core: dashboard, trabalhos ou área do cliente, conforme o perfil
