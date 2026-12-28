import 'package:flutter/material.dart';

import '../../modelos/notificacao.dart';
import '../../servicos/servidor.dart';
import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';

/*
PESSOA 2 (Caio) — Lista de notificações, usada pelos dois perfis (igual ao Figma).
Agrupadas por dia (Hoje, Ontem, ...). Tocar numa notificação marca-a como
lida e abre a encomenda. As não lidas têm um círculo à direita.
*/
class ListaNotificacoes extends StatefulWidget {
  const ListaNotificacoes({
    super.key,
    required this.perfil,
    required this.aoAbrir,
  });

  final String perfil; // 'cliente' ou 'colaborador'
  final void Function(String codigoEncomenda) aoAbrir;

  @override
  State<ListaNotificacoes> createState() => _ListaNotificacoesState();
}

class _ListaNotificacoesState extends State<ListaNotificacoes> {
  final _servidor = const Servidor(url: urlApi);
  late Future<List<Notificacao>> _futuro;

  @override
  void initState() {
    super.initState();
    _futuro = _servidor.notificacoes(widget.perfil);
  }

  void _abrir(Notificacao n) {
    setState(() {
      n.lida = true;
    });
    _servidor.marcarComoLida(n);
    if (n.codigoEncomenda.isNotEmpty) {
      widget.aoAbrir(n.codigoEncomenda);
    }
  }

  // Um título por grupo (Hoje, Ontem, ...) seguido das suas notificações
  List<Widget> _construirItens(List<Notificacao> lista) {
    final itens = <Widget>[];
    var grupoAtual = '';
    for (final n in lista) {
      if (n.grupo != grupoAtual) {
        grupoAtual = n.grupo;
        itens.add(TituloGrupo(texto: grupoAtual));
      }
      itens.add(CartaoNotificacao(notificacao: n, aoAbrir: () => _abrir(n)));
    }
    if (lista.isEmpty) {
      itens.add(
        const Center(child: TextoSecundario(texto: 'Sem notificações.')),
      );
    }
    return itens;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Notificacao>>(
      future: _futuro,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            children: _construirItens(snapshot.data!),
          );
        } else if (snapshot.hasError) {
          return const ErroDados();
        }
        return const AguardaDados();
      },
    );
  }
}

// "Hoje", "Ontem", ...
class TituloGrupo extends StatelessWidget {
  const TituloGrupo({super.key, required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 10),
    child: Text(
      texto,
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: CoresLab.creme,
      ),
    ),
  );
}

class CartaoNotificacao extends StatelessWidget {
  const CartaoNotificacao({
    super.key,
    required this.notificacao,
    required this.aoAbrir,
  });

  final Notificacao notificacao;
  final VoidCallback aoAbrir;

  // Ícone do Figma conforme o tipo de notificação (null = sem ícone)
  IconData? _icone() {
    final titulo = notificacao.titulo.toLowerCase();
    if (titulo.contains('nota')) return Icons.chat_bubble_outline;
    if (titulo.contains('estado') || titulo.contains('atualiza')) {
      return Icons.check_circle_outline;
    }
    if (titulo.contains('encaminhado')) return Icons.forward_outlined;
    if (titulo.contains('prazo')) return Icons.schedule;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final icone = _icone();
    final cabecalho = <Widget>[];
    if (icone != null) {
      cabecalho.add(Icon(icone, size: 18, color: CoresLab.creme));
      cabecalho.add(const SizedBox(width: 8));
    }
    cabecalho.add(TextoDestacado(texto: notificacao.titulo));

    return InkWell(
      borderRadius: BorderRadius.circular(CantosLab.cartao),
      onTap: aoAbrir,
      child: Cartao(
        filho: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(children: cabecalho),
                // Não lida: pequeno círculo à direita (como no Figma)
                if (!notificacao.lida)
                  Icon(Icons.circle_outlined, size: 10, color: CoresLab.creme),
              ],
            ),
            const SizedBox(height: 6),
            Text(notificacao.texto, style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 4),
            Text(
              notificacao.detalhe,
              style: TextStyle(fontSize: 11, color: CoresLab.dourado),
            ),
          ],
        ),
      ),
    );
  }
}
