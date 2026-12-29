from django.urls import path

from . import views

app_name = "webpage"

urlpatterns = [
    path("", views.inicio, name="inicio"),
    # GET: página inicial com o painel de login aberto; POST: autentica
    path("area-reservada/", views.area_reservada, name="area_reservada"),
    path("pedir-credenciais/", views.pedir_credenciais, name="pedir_credenciais"),
    path("recuperar/", views.recuperar, name="recuperar"),
    path("recuperar/<str:token>/", views.recuperar_token, name="recuperar_token"),
    path("politica-de-privacidade/", views.politica_privacidade, name="politica_privacidade"),
]
