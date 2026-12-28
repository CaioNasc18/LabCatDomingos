import 'package:flutter/material.dart';

import '../../modelos/nota.dart';
import '../../modelos/trabalho.dart';
import '../../servicos/dados_locais.dart';
import '../../servicos/servidor.dart';
import '../../widgets/widgets_comuns.dart';

/*
PESSOA 2 (Caio) — Notas de uma encomenda.
  NotasEncomendaCliente: as notas visíveis e as que a clínica escreveu,
  com uma caixa para escrever uma nova nota ao laboratório quando quiser.
  As notas da clínica aparecem com o nome da clínica.
  NotasEncomendaColaborador: todas as notas, com a etiqueta Interna /
  Visível ao cliente e filtro (aberta pela Pessoa 4 (Flavio)).
*/
class NotasEncomendaCliente extends StatefulWidget {
  const NotasEncomendaCliente({super.key, required this.codigo});

  final String codigo;

  @override
  State<NotasEncomendaCliente> createState() => _NotasEncomendaClienteState();
}

class _NotasEncomendaClienteState extends State<NotasEncomendaCliente> {
  final _servidor = const Servidor(url: urlApi);
  late TextEditingController _controladorNota;
  late Future<List<Trabalho>> _futuroTrabalhos;
  Trabalho? _trabalho; // a que trabalho se refere a nota
  int _versao = 0; // muda para a lista de notas ser recarregada
  bool _aEnviar = false;

  @override
  void initState() {
    super.initState();
    _controladorNota = TextEditingController();
    _futuroTrabalhos = _servidor.trabalhosDaEncomenda(widget.codigo);
  }

  @override
  void dispose() {
    _controladorNota.dispose();
    super.dispose();
  }

  void _escolherTrabalho(Trabalho t) {
    setState(() {
      _trabalho = t;
    });
  }

  // Grava a nota (outbox: sem rede segue na próxima sincronização)
  Future<void> _enviar() async {
    final texto = _controladorNota.text.trim();
    final trabalho = _trabalho;
    if (texto.isEmpty || trabalho == null) return;
    setState(() {
      _aEnviar = true;
    });
    try {
      await _servidor.adicionarNota(
        Nota(
          idTrabalho: trabalho.id,
          codigoEncomenda: widget.codigo,
          trabalho: trabalho.tipo,
          autor: clienteAtual,
          data: _servidor.agora(),
          texto: texto,
          visivelCliente: true,
          minha: true,
        ),
      );
      _controladorNota.clear();
      if (mounted) mostrarMensagem(context, 'Nota enviada ao laboratório.');
    } on ErroApi catch (e) {
      if (mounted) mostrarMensagem(context, e.mensagem);
    }
    if (!mounted) return;
    setState(() {
      _aEnviar = false;
      _versao++;
    });
  }

  // Caixa "Nova nota" (com a escolha do trabalho, se houver mais do que um)
  Widget _novaNota(List<Trabalho> trabalhos) {
    _trabalho ??= trabalhos.isEmpty ? null : trabalhos.first;
    final itens = <Widget>[
      const TextoDestacado(texto: 'Nova nota para o laboratório'),
      const SizedBox(height: 8),
    ];
    if (trabalhos.length > 1) {
      itens.add(
        Wrap(
          children: [
            for (final t in trabalhos)
              BotaoEscolha(
                texto: t.tipo,
                selecionado: _trabalho?.id == t.id,
                aoPressionar: () => _escolherTrabalho(t),
              ),
          ],
        ),
      );
    }
    itens.addAll([
      TextField(
        controller: _controladorNota,
        maxLines: 3,
        minLines: 2,
        decoration: const InputDecoration(labelText: 'Escreva a sua nota'),
      ),
      const SizedBox(height: 10),
      BotaoPrincipal(
        texto: _aEnviar ? 'A enviar...' : 'Enviar nota',
        aoPressionar: _aEnviar || _trabalho == null ? null : _enviar,
      ),
    ]);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Cartao(
        filho: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: itens,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MinhaAppBar(
        titulo: widget.codigo,
        subtitulo: 'Notas da encomenda',
      ),
      body: FutureBuilder<List<Trabalho>>(
        future: _futuroTrabalhos,
        builder: (context, snapshot) {
          if (snapshot.hasError) return const ErroDados();
          if (!snapshot.hasData) return const AguardaDados();
          return Column(
            children: [
              _novaNota(snapshot.data!),
              Expanded(
                child: ListaNotas(
                  key: ValueKey(_versao),
                  codigo: widget.codigo,
                  paraCliente: true,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class NotasEncomendaColaborador extends StatelessWidget {
  const NotasEncomendaColaborador({super.key, required this.codigo});

  final String codigo;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: MinhaAppBar(titulo: codigo, subtitulo: 'Notas da encomenda'),
      body: ListaNotas(codigo: codigo, paraCliente: false),
    );
  }
}

// Filtros do colaborador
class FiltroNotas {
  static const int todas = 0;
  static const int internas = 1;
  static const int visiveis = 2;
}

class ListaNotas extends StatefulWidget {
  const ListaNotas({
    super.key,
    required this.codigo,
    required this.paraCliente,
  });

  final String codigo;
  final bool paraCliente;

  @override
  State<ListaNotas> createState() => _ListaNotasState();
}

class _ListaNotasState extends State<ListaNotas> {
  final _servidor = const Servidor(url: urlApi);
  late Future<List<Nota>> _futuro;
  int _filtro = FiltroNotas.todas;

  @override
  void initState() {
    super.initState();
    _futuro = _servidor.notasDaEncomenda(
      widget.codigo,
      soVisiveisCliente: widget.paraCliente,
    );
  }

  void _filtrarTodas() {
    setState(() {
      _filtro = FiltroNotas.todas;
    });
  }

  void _filtrarInternas() {
    setState(() {
      _filtro = FiltroNotas.internas;
    });
  }

  void _filtrarVisiveis() {
    setState(() {
      _filtro = FiltroNotas.visiveis;
    });
  }

  bool _passaFiltro(Nota n) {
    if (_filtro == FiltroNotas.internas) {
      return !n.visivelCliente;
    }
    if (_filtro == FiltroNotas.visiveis) {
      return n.visivelCliente;
    }
    return true;
  }

  List<Widget> _construirItens(List<Nota> lista) {
    final itens = <Widget>[];
    if (!widget.paraCliente) {
      itens.add(
        Row(
          children: [
            BotaoEscolha(
              texto: 'Todas',
              selecionado: _filtro == FiltroNotas.todas,
              aoPressionar: _filtrarTodas,
            ),
            BotaoEscolha(
              texto: 'Internas',
              selecionado: _filtro == FiltroNotas.internas,
              aoPressionar: _filtrarInternas,
            ),
            BotaoEscolha(
              texto: 'Visíveis',
              selecionado: _filtro == FiltroNotas.visiveis,
              aoPressionar: _filtrarVisiveis,
            ),
          ],
        ),
      );
    }
    for (final n in lista) {
      if (_passaFiltro(n)) {
        itens.add(CartaoNota(nota: n, paraCliente: widget.paraCliente));
      }
    }
    if (lista.isEmpty) {
      itens.add(
        const Center(child: TextoSecundario(texto: 'Ainda não há notas.')),
      );
    }
    if (widget.paraCliente) {
      itens.add(
        const Center(
          child: TextoSecundario(
            texto:
                'Aparecem as suas notas e as que o laboratório tornou visíveis.',
            tamanho: 11,
          ),
        ),
      );
    }
    return itens;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Nota>>(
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

class CartaoNota extends StatelessWidget {
  const CartaoNota({super.key, required this.nota, required this.paraCliente});

  final Nota nota;
  final bool paraCliente;

  @override
  Widget build(BuildContext context) {
    final cabecalho = <Widget>[
      TextoDestacado(
        texto: !paraCliente
            ? nota.autor
            : nota.minha
            ? clienteAtual
            : 'Laboratório',
      ),
    ];
    if (!paraCliente) {
      cabecalho.add(
        nota.visivelCliente
            ? const EtiquetaEtapa(etapa: 'Visível ao cliente')
            : const EtiquetaEstado(estado: 'Interna'),
      );
    }
    final corpo = <Widget>[
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: cabecalho,
      ),
      TextoSecundario(texto: '${nota.data} · ${nota.trabalho}', tamanho: 11),
      const SizedBox(height: 6),
      Text(nota.texto),
    ];
    if (nota.ficheiro.isNotEmpty) {
      corpo.add(const SizedBox(height: 6));
      corpo.add(
        Row(
          children: [
            const Icon(Icons.attach_file, size: 16),
            Text(nota.ficheiro, style: const TextStyle(fontSize: 12)),
          ],
        ),
      );
    }
    return Cartao(
      filho: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: corpo,
      ),
    );
  }
}
