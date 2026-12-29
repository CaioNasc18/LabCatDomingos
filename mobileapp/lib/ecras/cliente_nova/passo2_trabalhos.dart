import 'package:flutter/material.dart';

import '../../modelos/trabalho.dart';

import '../../servicos/dados_locais.dart';
import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';
import 'odontograma.dart';
import 'rascunho_encomenda.dart';

/*
PESSOA 3 (Barbara) — Nova encomenda, passo 2: Trabalhos.
Tipo de trabalho (dropdown), natureza (Físico/Digital) e dentes no odontograma.
Sem escolha de material: o tipo de trabalho já o define.
Os botões de cada arcada selecionam (ou limpam) a arcada inteira.
*/
class Passo2Trabalhos extends StatefulWidget {
  const Passo2Trabalhos({
    super.key,
    required this.rascunho,
    required this.aoSeguinte,
  });

  final RascunhoEncomenda rascunho;
  final VoidCallback aoSeguinte;

  @override
  State<Passo2Trabalhos> createState() => _Passo2TrabalhosState();
}

class _Passo2TrabalhosState extends State<Passo2Trabalhos> {
  // Primeiro tipo da lista (vazia se ainda não houve /sync/)
  String _tipo = tiposTrabalho.isEmpty ? '' : tiposTrabalho[0];
  String _natureza = 'Digital';
  final _dentes = <int>[];

  void _escolherTipo(String tipo) {
    setState(() {
      _tipo = tipo;
    });
  }

  void _escolherFisico() {
    setState(() {
      _natureza = 'Físico';
    });
  }

  void _escolherDigital() {
    setState(() {
      _natureza = 'Digital';
    });
  }

  void _tocarDente(int dente) {
    setState(() {
      if (_dentes.contains(dente)) {
        _dentes.remove(dente);
      } else {
        _dentes.add(dente);
      }
    });
  }

  // Se a arcada já está toda selecionada, limpa-a; senão, seleciona-a toda
  void _tocarArcada(List<int> dentes) {
    setState(() {
      var todos = true;
      for (final d in dentes) {
        if (!_dentes.contains(d)) todos = false;
      }
      for (final d in dentes) {
        if (todos) {
          _dentes.remove(d);
        } else if (!_dentes.contains(d)) {
          _dentes.add(d);
        }
      }
    });
  }

  void _adicionarTrabalho() {
    if (_tipo.isEmpty) return;
    _dentes.sort();
    setState(() {
      widget.rascunho.trabalhos.add(
        TrabalhoRascunho(
          tipo: _tipo,
          natureza: _natureza,
          dentes: _dentes.join(', '),
        ),
      );
      _dentes.clear();
    });
  }

  void _removerTrabalho(TrabalhoRascunho t) {
    setState(() {
      widget.rascunho.trabalhos.remove(t);
    });
  }

  // Botão em destaque (dourado) com o resumo do que vai ser adicionado.
  // Sem dentes escolhidos, mostra o que falta fazer.
  Widget _botaoAdicionar() {
    final n = _dentes.length;
    final pronto = n > 0 && _tipo.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ElevatedButton.icon(
            onPressed: pronto ? _adicionarTrabalho : null,
            icon: const Icon(Icons.add_circle, size: 22),
            label: Text(
              pronto
                  ? 'Adicionar $_tipo · $n ${n == 1 ? 'dente' : 'dentes'}'
                  : 'Adicionar trabalho à encomenda',
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: CoresLab.dourado,
              foregroundColor: CoresLab.fundo,
              minimumSize: const Size.fromHeight(56),
              textStyle: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (!pronto)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Center(
                child: TextoSecundario(
                  texto: 'Toque nos dentes (ou numa arcada) para o ativar.',
                  tamanho: 11,
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _construirItens() {
    final itens = <Widget>[
      const IndicadorPassos(atual: 2),
      const TituloSeccao(texto: 'Tipo de trabalho'),
    ];
    // Dropdown com os tipos de trabalho (decisão do grupo: a lista era longa)
    itens.add(
      DropdownButtonFormField<String>(
        initialValue: _tipo.isEmpty ? null : _tipo,
        isExpanded: true,
        dropdownColor: CoresLab.cartao,
        decoration: const InputDecoration(
          labelText: '',
          prefixIcon: Icon(Icons.category_outlined),
        ),
        hint: const Text('Sincronize para ver os tipos'),
        items: [
          for (final tipo in tiposTrabalho)
            DropdownMenuItem(value: tipo, child: Text(tipo)),
        ],
        onChanged: (tipo) {
          if (tipo != null) _escolherTipo(tipo);
        },
      ),
    );
    itens.add(const TituloSeccao(texto: 'Natureza do trabalho'));
    itens.add(
      Row(
        children: [
          BotaoEscolha(
            texto: 'Físico',
            selecionado: _natureza == 'Físico',
            aoPressionar: _escolherFisico,
          ),
          BotaoEscolha(
            texto: 'Digital',
            selecionado: _natureza == 'Digital',
            aoPressionar: _escolherDigital,
          ),
        ],
      ),
    );
    itens.add(const TituloSeccao(texto: 'Dentes'));
    itens.add(
      Odontograma(
        selecionados: _dentes,
        aoTocar: _tocarDente,
        aoTocarArcada: _tocarArcada,
      ),
    );
    itens.add(_botaoAdicionar());
    itens.add(
      TituloSeccao(
        texto: 'Trabalhos adicionados (${widget.rascunho.trabalhos.length})',
      ),
    );
    for (final t in widget.rascunho.trabalhos) {
      itens.add(
        Cartao(
          filho: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextoDestacado(texto: t.tipo),
                    const SizedBox(height: 2),
                    TextoSecundario(
                      texto:
                          '${t.natureza} · Cor ${widget.rascunho.cor} · '
                          'dentes ${resumoDentes(t.dentes)}',
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                onPressed: () => _removerTrabalho(t),
              ),
            ],
          ),
        ),
      );
    }
    itens.add(const SizedBox(height: 16));
    itens.add(
      BotaoPrincipal(
        texto: 'Seguinte',
        aoPressionar: widget.rascunho.trabalhos.isEmpty
            ? null
            : widget.aoSeguinte,
      ),
    );
    return itens;
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: _construirItens(),
    );
  }
}
