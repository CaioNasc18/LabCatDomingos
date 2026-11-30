from django.urls import path

from . import views

app_name = "webpage"

urlpatterns = [
    path("", views.inicio, name="inicio"),
    # GET: página inicial com o painel de login aberto; POST: autentica
    path("area-reservada/", views.area_reservada, name="area_reservada"),
]
