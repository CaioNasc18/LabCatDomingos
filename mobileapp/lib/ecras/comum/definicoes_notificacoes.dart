import 'package:flutter/material.dart';

import '../../servicos/preferencias_notificacoes.dart';
import '../../servicos/servidor.dart';
import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';

/*
PESSOA 2 (Caio) — Perfil › Notificações (definições guardadas no telemóvel).
- ligar/desligar cada tipo de notificação do perfil;
- mostrar o número de não lidas na barra de baixo;
- esconder as notificações lidas com mais de 30 dias;
- marcar todas como lidas.
*/
class DefinicoesNotificacoes extends StatefulWidget {
  const DefinicoesNotificacoes({super.key});

  @override
  State<DefinicoesNotificacoes> createState() => _DefinicoesNotificacoesState();
}

class _DefinicoesNotificacoesState extends State<DefinicoesNotificacoes> {
  final _servidor = const Servidor(url: urlApi);

  Future<void> _mudarTipo(String tipo, bool ligado) async {
    setState(() {
      if (ligado) {
        PreferenciasNotificacoes.tiposDesligados.remove(tipo);
      } else {
        PreferenciasNotificacoes.tiposDesligados.add(tipo);
      }
    });
    await PreferenciasNotificacoes.guardar();
  }

  Future<void> _mudarNumero(bool valor) async {
    setState(() {
      PreferenciasNotificacoes.mostrarNumero = valor;
    });
    await PreferenciasNotificacoes.guardar();
  }

  Future<void> _mudarEsconder(bool valor) async {
    setState(() {
      PreferenciasNotificacoes.esconderLidasAntigas = valor;
    });
    await PreferenciasNotificacoes.guardar();
  }

  Future<void> _marcarTodas() async {
    await _servidor.marcarTodasComoLidas('');
    PreferenciasNotificacoes.atualizarNumero();
    if (mounted) mostrarMensagem(context, 'Todas marcadas como lidas.');
  }

  Widget _interruptor({
    required String titulo,
    required String subtitulo,
    required bool valor,
    required ValueChanged<bool> aoMudar,
  }) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(titulo),
    subtitle: Text(subtitulo),
    value: valor,
    activeThumbColor: CoresLab.dourado,
    onChanged: aoMudar,
  );

  @override
  Widget build(BuildContext context) {
    final itens = <Widget>[
      const TituloSeccao(texto: 'Receber'),
      for (final t in tiposDoPerfil())
        _interruptor(
          titulo: t.titulo,
          subtitulo: t.descricao,
          valor: !PreferenciasNotificacoes.tiposDesligados.contains(t.tipo),
          aoMudar: (ligado) => _mudarTipo(t.tipo, ligado),
        ),
      const TituloSeccao(texto: 'Lista'),
      _interruptor(
        titulo: 'Mostrar número de não lidas',
        subtitulo: 'No ícone das Notificações, na barra de baixo',
        valor: PreferenciasNotificacoes.mostrarNumero,
        aoMudar: _mudarNumero,
      ),
      _interruptor(
        titulo: 'Esconder lidas antigas',
        subtitulo: 'Lidas há mais de 30 dias',
        valor: PreferenciasNotificacoes.esconderLidasAntigas,
        aoMudar: _mudarEsconder,
      ),
      const SizedBox(height: 16),
      BotaoComContorno(
        texto: 'Marcar todas como lidas',
        aoPressionar: _marcarTodas,
      ),
      const SizedBox(height: 16),
      const TextoSecundario(
        texto:
            'As notificações chegam quando a app sincroniza. '
            'Estas definições ficam guardadas neste telemóvel.',
      ),
    ];
    return Scaffold(
      appBar: const MinhaAppBar(
        titulo: 'Notificações',
        subtitulo: 'Definições',
      ),
      body: ListView(padding: const EdgeInsets.all(20), children: itens),
    );
  }
}
