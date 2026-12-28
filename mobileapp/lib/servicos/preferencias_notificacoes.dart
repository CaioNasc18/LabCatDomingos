import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../modelos/notificacao.dart';
import 'basededados.dart';
import 'dados_locais.dart';

/*
PESSOA 2 (Caio) — Definições das notificações (Perfil › Notificações).
A app não tem notificações push: as notificações chegam no /sync/.
Estas definições só decidem o que aparece na lista e no número (badge)
da barra de baixo. Ficam guardadas no telemóvel (tabela respostas_api,
como o tema), sem mexer na API nem na base de dados do servidor.
*/

// Tipos de notificação criados pela base de dados (coluna notificacao.tipo)
class TipoNotificacao {
  const TipoNotificacao(this.tipo, this.titulo, this.descricao);

  final String tipo;
  final String titulo;
  final String descricao;
}

// Os tipos que cada perfil recebe
List<TipoNotificacao> tiposDoPerfil() {
  if (DadosLocais.perfil == 'cliente') {
    return const [
      TipoNotificacao(
        'estado_trabalho',
        'Estado dos trabalhos',
        'Quando um trabalho muda de estado',
      ),
      TipoNotificacao('nota', 'Notas do laboratório', 'Novas notas visíveis'),
    ];
  }
  return [
    const TipoNotificacao(
      'encaminhamento',
      'Trabalhos encaminhados',
      'Quando um colega lhe encaminha um trabalho',
    ),
    const TipoNotificacao(
      'nota',
      'Notas',
      'Notas novas nos trabalhos que executou',
    ),
    if (DadosLocais.eAdministrador)
      const TipoNotificacao(
        'novo_pedido',
        'Novos pedidos',
        'Encomendas novas por aceitar',
      ),
  ];
}

// Número de notificações não lidas (o badge da barra de baixo ouve isto)
final naoLidas = ValueNotifier<int>(0);

class PreferenciasNotificacoes {
  static const _chave = 'preferencia:notificacoes';

  static Set<String> tiposDesligados = {};
  static bool mostrarNumero = true;
  static bool esconderLidasAntigas = false;

  // Lê as definições guardadas (chamado ao carregar os dados)
  static Future<void> ler() async {
    try {
      final texto = await Basededados().obterResposta(_chave);
      if (texto != null) {
        final dados = jsonDecode(texto) as Map<String, dynamic>;
        tiposDesligados = {
          for (final t in (dados['desligados'] as List? ?? [])) '$t',
        };
        mostrarNumero = dados['numero'] != false;
        esconderLidasAntigas = dados['esconder_lidas'] == true;
      }
    } catch (e) {
      tiposDesligados = {};
    }
    atualizarNumero();
  }

  static Future<void> guardar() async {
    await Basededados().guardarResposta(
      _chave,
      jsonEncode({
        'desligados': tiposDesligados.toList(),
        'numero': mostrarNumero,
        'esconder_lidas': esconderLidasAntigas,
      }),
    );
    atualizarNumero();
  }

  // As notificações que aparecem na lista, já com as definições aplicadas
  static List<Notificacao> visiveis() {
    final limite = DateTime.now().subtract(const Duration(days: 30));
    final lista = <Notificacao>[];
    for (final n in DadosLocais.notificacoes) {
      if (tiposDesligados.contains(n.tipo)) continue;
      final data = n.data;
      if (esconderLidasAntigas &&
          n.lida &&
          data != null &&
          data.isBefore(limite)) {
        continue;
      }
      lista.add(n);
    }
    return lista;
  }

  // Recalcula o número do badge (0 = não aparece)
  static void atualizarNumero() {
    var total = 0;
    if (mostrarNumero) {
      for (final n in visiveis()) {
        if (!n.lida) total++;
      }
    }
    naoLidas.value = total;
  }
}
