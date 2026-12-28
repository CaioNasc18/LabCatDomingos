import 'package:flutter/material.dart';

import '../../tema.dart';
import '../../widgets/widgets_comuns.dart';

/*
PESSOA 3 (Barbara) — Odontograma (notação FDI) com dentes selecionáveis.
Cada dente é desenhado (DesenhoDente) com a forma do seu tipo:
incisivo, canino, pré-molar ou molar. Na arcada superior as raízes ficam
para cima; na inferior, para baixo. Selecionado = preenchido a dourado.
O botão de cada arcada seleciona ou limpa a arcada inteira.
soLeitura: só mostra (colaborador › Ver odontograma), sem botões de
arcada e sem se poder tocar nos dentes.
*/
class Odontograma extends StatelessWidget {
  const Odontograma({
    super.key,
    required this.selecionados,
    this.aoTocar,
    this.aoTocarArcada,
    this.soLeitura = false,
  });

  final List<int> selecionados;
  final void Function(int dente)? aoTocar;
  final void Function(List<int> dentes)? aoTocarArcada;
  final bool soLeitura;

  static const _linhas = <List<int>>[
    [18, 17, 16, 15, 14, 13, 12, 11],
    [21, 22, 23, 24, 25, 26, 27, 28],
    [48, 47, 46, 45, 44, 43, 42, 41],
    [31, 32, 33, 34, 35, 36, 37, 38],
  ];

  Widget _dente(int numero) {
    final selecionado = selecionados.contains(numero);
    final superior = numero < 30;
    final desenho = SizedBox(
      width: 30,
      height: 44,
      child: CustomPaint(
        painter: DesenhoDente(numero: numero, selecionado: selecionado),
      ),
    );
    final texto = Text(
      '$numero',
      style: TextStyle(
        fontSize: 11,
        fontWeight: selecionado ? FontWeight.w700 : FontWeight.w400,
        color: selecionado ? CoresLab.dourado : CoresLab.secundario,
      ),
    );
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(CantosLab.controlo),
        onTap: soLeitura || aoTocar == null ? null : () => aoTocar!(numero),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: superior
                ? [desenho, const SizedBox(height: 2), texto]
                : [texto, const SizedBox(height: 2), desenho],
          ),
        ),
      ),
    );
  }

  Widget _linha(List<int> dentes) {
    final botoes = <Widget>[];
    for (final d in dentes) {
      botoes.add(_dente(d));
    }
    return Row(children: botoes);
  }

  // Botão "Arcada superior" / "Arcada inferior": preenchido se a arcada
  // estiver toda selecionada
  Widget _botaoArcada(String texto, List<int> dentes) {
    var toda = true;
    for (final d in dentes) {
      if (!selecionados.contains(d)) toda = false;
    }
    final estilo = const TextStyle(fontSize: 11, letterSpacing: 1);
    return SizedBox(
      width: double.infinity,
      child: toda
          ? ElevatedButton(
              onPressed: () => aoTocarArcada?.call(dentes),
              style: ElevatedButton.styleFrom(minimumSize: const Size(0, 36)),
              child: Text(texto, style: estilo),
            )
          : OutlinedButton(
              onPressed: () => aoTocarArcada?.call(dentes),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36)),
              child: Text(texto, style: estilo),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final superior = [..._linhas[0], ..._linhas[1]];
    final inferior = [..._linhas[2], ..._linhas[3]];
    return Cartao(
      filho: Column(
        children: [
          if (!soLeitura) _botaoArcada('ARCADA SUPERIOR', superior),
          if (soLeitura) const TextoSecundario(texto: 'ARCADA SUPERIOR'),
          const SizedBox(height: 6),
          _linha(_linhas[0]),
          _linha(_linhas[1]),
          const SizedBox(height: 12),
          if (!soLeitura) _botaoArcada('ARCADA INFERIOR', inferior),
          if (soLeitura) const TextoSecundario(texto: 'ARCADA INFERIOR'),
          const SizedBox(height: 6),
          _linha(_linhas[2]),
          _linha(_linhas[3]),
        ],
      ),
    );
  }
}

/*
Desenho de um dente (CustomPainter). O tipo vem do último algarismo do
número FDI: 1–2 incisivo, 3 canino, 4–5 pré-molar, 6–8 molar.
Desenha-se sempre com a coroa em baixo e as raízes em cima (dente de
cima); para a arcada inferior o desenho é espelhado na vertical.
*/
class DesenhoDente extends CustomPainter {
  DesenhoDente({required this.numero, required this.selecionado});

  final int numero;
  final bool selecionado;

  @override
  void paint(Canvas canvas, Size size) {
    final superior = numero < 30;
    final tipo = numero % 10;
    final w = size.width;
    final h = size.height;

    if (!superior) {
      // Arcada inferior: coroa em cima, raízes em baixo
      canvas.translate(0, h);
      canvas.scale(1, -1);
    }

    // Largura da coroa e número de raízes e cúspides de cada tipo
    double largura;
    int raizes;
    int cuspides;
    if (tipo <= 2) {
      largura = tipo == 1 ? 0.62 : 0.54;
      raizes = 1;
      cuspides = 1;
    } else if (tipo == 3) {
      largura = 0.6;
      raizes = 1;
      cuspides = 0; // ponta
    } else if (tipo <= 5) {
      largura = 0.7;
      raizes = superior && tipo == 4 ? 2 : 1;
      cuspides = 2;
    } else {
      largura = tipo == 8 ? 0.86 : 0.94;
      raizes = superior ? 3 : 2;
      cuspides = 3;
    }

    final cx = w / 2;
    final cw = w * largura;
    final colo = h * 0.5; // onde a raiz encontra a coroa
    final esquerda = cx - cw / 2;
    final direita = cx + cw / 2;

    final preenchimento = Paint()
      ..style = PaintingStyle.fill
      ..color = selecionado ? CoresLab.dourado : CoresLab.cartao;
    final contorno = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeJoin = StrokeJoin.round
      ..color = selecionado ? CoresLab.dourado : CoresLab.creme;

    // Raízes: cada uma é um triângulo com a ponta arredondada
    final larguraRaiz = cw * (raizes == 1 ? 0.62 : 0.9 / raizes);
    for (var i = 0; i < raizes; i++) {
      final centro = raizes == 1
          ? cx
          : esquerda + cw * 0.18 + (cw * 0.64) * i / (raizes - 1);
      // A raiz do meio dos molares de cima é mais curta
      final ponta = raizes == 3 && i == 1 ? h * 0.16 : 2.0;
      final raiz = Path()
        ..moveTo(centro - larguraRaiz / 2, colo + 2)
        ..quadraticBezierTo(
          centro - larguraRaiz * 0.35,
          ponta + (colo - ponta) * 0.3,
          centro,
          ponta,
        )
        ..quadraticBezierTo(
          centro + larguraRaiz * 0.35,
          ponta + (colo - ponta) * 0.3,
          centro + larguraRaiz / 2,
          colo + 2,
        )
        ..close();
      canvas.drawPath(raiz, preenchimento);
      canvas.drawPath(raiz, contorno);
    }

    // Coroa: lados arredondados e a margem de baixo com as cúspides
    final fundo = h - 1.5;
    final coroa = Path()..moveTo(esquerda + cw * 0.08, colo);
    coroa.quadraticBezierTo(
      esquerda - cw * 0.04,
      colo + (fundo - colo) * 0.45,
      esquerda + cw * 0.04,
      fundo - (fundo - colo) * 0.12,
    );
    if (cuspides == 0) {
      // Canino: uma ponta ao centro
      coroa.lineTo(cx, fundo);
      coroa.lineTo(direita - cw * 0.04, fundo - (fundo - colo) * 0.12);
    } else {
      final passo = (cw * 0.92) / cuspides;
      var x = esquerda + cw * 0.04;
      for (var i = 0; i < cuspides; i++) {
        coroa.quadraticBezierTo(
          x + passo / 2,
          fundo + (cuspides == 1 ? 0 : (fundo - colo) * 0.1),
          x + passo,
          fundo - (fundo - colo) * 0.12,
        );
        x += passo;
      }
    }
    coroa.quadraticBezierTo(
      direita + cw * 0.04,
      colo + (fundo - colo) * 0.45,
      direita - cw * 0.08,
      colo,
    );
    coroa.close();
    canvas.drawPath(coroa, preenchimento);
    canvas.drawPath(coroa, contorno);
  }

  @override
  bool shouldRepaint(DesenhoDente antigo) =>
      antigo.selecionado != selecionado || antigo.numero != numero;
}
