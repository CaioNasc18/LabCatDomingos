import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../servicos/basededados.dart';
import '../../servicos/dados_locais.dart';

/*
PESSOA 1 (Neru) — Página inicial.
Não mostra conteúdo: verifica se há sessão ativa no telemóvel e
encaminha para o login ou para o ecrã do perfil.
*/
class PaginaInicial extends StatefulWidget {
  const PaginaInicial({super.key});

  @override
  State<PaginaInicial> createState() => _PaginaInicialState();
}

class _PaginaInicialState extends State<PaginaInicial> {
  @override
  void initState() {
    super.initState();
    _verificarSessao();
  }

  Future<void> _verificarSessao() async {
    Map<String, Object?>? ativo;
    try {
      ativo = await Basededados().obterUtilizadorAtivo();
    } catch (e) {
      // Em caso de erro, assume que não há sessão
      ativo = null;
    }
    if (!mounted) return;
    if (ativo == null) {
      context.go('/login');
      return;
    }
    // Primeiro os dados guardados no telemóvel (funciona sem rede)...
    await DadosLocais.carregar();
    if (!mounted) return;
    // ...e em segundo plano pede-se um /sync/ para os atualizar
    Basededados().sincronizar();
    final perfil = ativo['perfil'];
    // O administrador tem o mesmo ecrã do colaborador, com mais opções
    if (perfil == 'administrador' || perfil == 'colaborador') {
      context.go('/colaborador');
    } else {
      context.go('/cliente');
    }
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
