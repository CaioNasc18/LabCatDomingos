import 'package:flutter/material.dart';

import 'servicos/basededados.dart';

/*
PESSOA 1 (Neru) — Identidade visual da aplicação (igual ao protótipo em Figma).
Todas as cores, cantos e tamanhos estão aqui, para que os ecrãs fiquem
consistentes. Nos ecrãs NÃO se definem bordas, cantos ou cores à mão:
usam-se os widgets de widgets_comuns.dart e este tema.
*/

// Cores da paleta do logótipo LAB Catarina Domingos.
// Há duas versões: escura (a do Figma, por omissão) e clara.
// "claro" muda no ícone sol/lua da barra de cima; as cores são lidas por getters,
// por isso já não podem ser usadas em widgets "const".
class CoresLab {
  static bool claro = false;

  static Color get dourado =>
      claro ? const Color(0xFF9A7B2C) : const Color(0xFFC5A147);
  static Color get douradoClaro => const Color(0xFFFCF187);
  // "creme" é a cor do texto e dos botões principais (no claro, quase preto)
  static Color get creme =>
      claro ? const Color(0xFF1D1D1B) : const Color(0xFFF5E9C8);
  static Color get fundoEscuro =>
      claro ? const Color(0xFFFFFFFF) : const Color(0xFF1D1D1B);
  static Color get fundo =>
      claro ? const Color(0xFFF6F2E9) : const Color(0xFF131313);
  static Color get linha =>
      claro ? const Color(0xFFE2DAC6) : const Color(0xFF2A2A2A);
  static Color get branco => const Color(0xFFFFFFFF);

  // Papéis no ecrã (a partir da paleta)
  static Color get cartao => fundoEscuro;
  static Color get secundario => claro
      ? const Color(0xB31D1D1B) // quase preto a 70%
      : const Color(0xB3F5E9C8); // creme a 70%
  static Color get fundoDourado => linha;
}

// Cantos (raio em píxeis)
class CantosLab {
  static const double cartao = 16; // cartões e caixas de conteúdo
  static const double controlo = 12; // botões e campos de texto
  static const double etiqueta = 999; // etiquetas de estado (pílula)
}

ThemeData temaLab() {
  final cantosControlo = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(CantosLab.controlo),
  );
  OutlineInputBorder bordaCampo(Color cor) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(CantosLab.controlo),
    borderSide: BorderSide(color: cor),
  );

  final brilho = CoresLab.claro ? Brightness.light : Brightness.dark;
  final textoBase = CoresLab.claro
      ? ThemeData.light().textTheme
      : ThemeData.dark().textTheme;
  return ThemeData(
    useMaterial3: true,
    brightness: brilho,
    scaffoldBackgroundColor: CoresLab.fundo,
    colorScheme: ColorScheme.fromSeed(
      seedColor: CoresLab.dourado,
      brightness: brilho,
      primary: CoresLab.creme,
      onPrimary: CoresLab.fundo,
      secondary: CoresLab.dourado,
      surface: CoresLab.fundo,
      onSurface: CoresLab.creme,
      outline: CoresLab.linha,
    ),

    // Texto em creme por omissão
    textTheme: textoBase.apply(
      bodyColor: CoresLab.creme,
      displayColor: CoresLab.creme,
    ),

    // AppBar: fundo preto, título dourado, seta de voltar em creme
    appBarTheme: AppBarTheme(
      backgroundColor: CoresLab.fundo,
      surfaceTintColor: Colors.transparent,
      foregroundColor: CoresLab.dourado,
      iconTheme: IconThemeData(color: CoresLab.creme),
      elevation: 0,
      scrolledUnderElevation: 0,
    ),

    // Barra inferior: sem "pílula", selecionado em creme e negrito
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: CoresLab.cartao,
      surfaceTintColor: Colors.transparent,
      indicatorColor: Colors.transparent,
      height: 72,
      iconTheme: WidgetStateProperty.resolveWith(
        (estados) => IconThemeData(
          color: estados.contains(WidgetState.selected)
              ? CoresLab.creme
              : CoresLab.secundario,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (estados) => TextStyle(
          fontSize: 10,
          color: estados.contains(WidgetState.selected)
              ? CoresLab.creme
              : CoresLab.secundario,
          fontWeight: estados.contains(WidgetState.selected)
              ? FontWeight.bold
              : FontWeight.normal,
        ),
      ),
    ),

    // Botão principal: creme, texto preto, cantos 12, altura 52
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: CoresLab.creme,
        foregroundColor: CoresLab.fundo,
        disabledBackgroundColor: CoresLab.linha,
        disabledForegroundColor: CoresLab.secundario,
        elevation: 0,
        minimumSize: const Size.fromHeight(52),
        shape: cantosControlo,
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),

    // Botão com contorno: contorno creme, cantos 12, altura 48
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: CoresLab.creme,
        side: BorderSide(color: CoresLab.creme),
        minimumSize: const Size.fromHeight(48),
        shape: cantosControlo,
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    ),

    // Botão de texto: creme, cantos 12
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: CoresLab.creme,
        shape: cantosControlo,
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
      ),
    ),

    // Campos de texto: fundo de cartão, borda cinza, cantos 12, foco dourado
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: CoresLab.cartao,
      labelStyle: TextStyle(color: CoresLab.secundario),
      floatingLabelStyle: TextStyle(color: CoresLab.dourado),
      hintStyle: TextStyle(color: CoresLab.secundario),
      prefixIconColor: CoresLab.secundario,
      suffixIconColor: CoresLab.secundario,
      border: bordaCampo(CoresLab.linha),
      enabledBorder: bordaCampo(CoresLab.linha),
      focusedBorder: bordaCampo(CoresLab.dourado),
      errorBorder: bordaCampo(CoresLab.dourado),
      focusedErrorBorder: bordaCampo(CoresLab.dourado),
    ),

    // Listas (ListTile): cantos 12, ícones dourados
    listTileTheme: ListTileThemeData(
      iconColor: CoresLab.dourado,
      textColor: CoresLab.creme,
      shape: cantosControlo,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
    ),

    dividerTheme: DividerThemeData(color: CoresLab.linha, thickness: 1),
    iconTheme: IconThemeData(color: CoresLab.creme),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: CoresLab.dourado),
  );
}

// Tema claro/escuro: o BotaoTema (barra de cima) muda este valor e a app é redesenhada.
final temaClaro = ValueNotifier<bool>(false);

// Muda o tema e guarda a escolha.
// As cores de CoresLab são lidas diretamente pelos widgets (não pelo Theme),
// por isso marcam-se todos os elementos para redesenhar: os ecrãs mantêm
// o estado (ex.: o separador aberto continua o mesmo).
Future<void> mudarTema(bool claro) async {
  CoresLab.claro = claro;
  temaClaro.value = claro;
  void marcar(Element elemento) {
    elemento.markNeedsBuild();
    elemento.visitChildren(marcar);
  }

  WidgetsBinding.instance.rootElement?.visitChildren(marcar);
  await Basededados().guardarResposta(
    'preferencia:tema',
    claro ? 'claro' : 'escuro',
  );
}
