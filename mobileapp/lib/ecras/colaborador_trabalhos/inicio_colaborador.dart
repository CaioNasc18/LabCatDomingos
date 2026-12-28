import 'package:flutter/material.dart';

import '../../modelos/trabalho.dart';
import '../../servicos/dados_locais.dart';
import '../../servicos/servidor.dart';
import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';
import '../administrador/pedidos_por_aceitar.dart';
import '../cliente_nova/passo1_dados.dart';
import '../colaborador_execucao/executar_trabalho.dart';
import 'assumir_trabalho.dart';
import 'cartao_trabalho.dart';

/*
PESSOA 4 (Flavio) — Separador Início do Colaborador.
Ao entrar, o colaborador vê logo os trabalhos que lhe estão atribuídos.
"Abrir" leva ao ecrã Executar trabalho (Pessoa 5 (Robin)), ou a Assumir trabalho
se o trabalho foi encaminhado e ainda não tem etapa em curso.
O administrador vê também, no topo, "Pedidos por aceitar" e
"Nova encomenda" (para uma clínica).
*/
class InicioColaborador extends StatefulWidget {
  const InicioColaborador({super.key});

  @override
  State<InicioColaborador> createState() => _InicioColaboradorState();
}

class _InicioColaboradorState extends State<InicioColaborador> {
  final _servidor = const Servidor(url: urlApi);
  late Future<List<Trabalho>> _futuro;
  int _disponiveis = 0;
  int _concluidos = 0;

  @override
  void initState() {
    super.initState();
    _futuro = _carregar();
  }

  // Pede os três dados ao servidor e devolve os trabalhos atribuídos
  Future<List<Trabalho>> _carregar() async {
    final disponiveis = await _servidor.trabalhosDisponiveis();
    _disponiveis = disponiveis.length;
    _concluidos = await _servidor.totalConcluidos();
    return _servidor.meusTrabalhos();
  }

  Future<void> _abrir(Trabalho trabalho) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        // Encaminhado para mim e ainda sem etapa em curso: primeiro assumir
        builder: (context) => trabalho.estado == EstadoTrabalho.disponivel
            ? AssumirTrabalho(trabalho: trabalho)
            : ExecutarTrabalho(trabalho: trabalho),
      ),
    );
    setState(() {
      _futuro = _carregar();
    });
  }

  Future<void> _abrirPedidos() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const PedidosPorAceitar()),
    );
    if (!mounted) return;
    setState(() {
      _futuro = _carregar();
    });
  }

  // A nova encomenda é a mesma do cliente; no fim volta ao Início
  Future<void> _novaEncomenda() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (contexto) =>
            NovaEncomendaDados(aoTerminar: () => Navigator.pop(contexto)),
      ),
    );
    if (!mounted) return;
    setState(() {
      _futuro = _carregar();
    });
  }

  // Cartão de ação do administrador (ícone, título, legenda e seta)
  Widget _acao(
    IconData icone,
    String titulo,
    String legenda,
    VoidCallback aoTocar,
  ) {
    return InkWell(
      borderRadius: BorderRadius.circular(CantosLab.cartao),
      onTap: aoTocar,
      child: Cartao(
        filho: Row(
          children: [
            Icon(icone, color: CoresLab.dourado, size: 30),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextoDestacado(texto: titulo, tamanho: 15),
                  TextoSecundario(texto: legenda),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: CoresLab.secundario),
          ],
        ),
      ),
    );
  }

  List<Widget> _acoesAdministrador() {
    final pedidos = _servidor.pedidosPorAceitar().length;
    return [
      _acao(
        Icons.inbox_outlined,
        'Pedidos por aceitar ($pedidos)',
        pedidos == 0
            ? 'Nenhum pedido em avaliação'
            : 'Analisar e definir a data limite',
        _abrirPedidos,
      ),
      _acao(
        Icons.add_circle_outline,
        'Nova encomenda',
        'Criar uma encomenda para uma clínica',
        _novaEncomenda,
      ),
    ];
  }

  int _contar(List<Trabalho> lista, String estado) {
    var total = 0;
    for (final t in lista) {
      if (t.estado == estado) {
        total++;
      }
    }
    return total;
  }

  List<Widget> _construirItens(List<Trabalho> meus) {
    final itens = <Widget>[
      if (DadosLocais.eAdministrador) ..._acoesAdministrador(),
      CartaoResumo(
        numeros: [
          NumeroResumo(valor: _disponiveis, legenda: 'Disponíveis'),
          NumeroResumo(
            valor: _contar(meus, EstadoTrabalho.execucao),
            legenda: 'Em execução',
          ),
          NumeroResumo(
            valor: _contar(meus, EstadoTrabalho.espera),
            legenda: 'Em espera',
          ),
          NumeroResumo(valor: _concluidos, legenda: 'Concluídos'),
        ],
      ),
      const TituloSeccao(texto: 'Os meus trabalhos'),
    ];
    for (final t in meus) {
      itens.add(
        CartaoTrabalho(
          trabalho: t,
          textoBotao: 'Abrir ›',
          aoAbrir: () => _abrir(t),
        ),
      );
    }
    if (meus.isEmpty) {
      itens.add(
        const TextoSecundario(
          texto: 'Não tem trabalhos atribuídos. Veja os trabalhos disponíveis.',
        ),
      );
    }
    return itens;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Trabalho>>(
      future: _futuro,
      builder: (context, snapshot) {
        if (snapshot.hasData) {
          return ListView(
            padding: const EdgeInsets.all(20),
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
