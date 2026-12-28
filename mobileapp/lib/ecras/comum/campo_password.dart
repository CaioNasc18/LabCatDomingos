import 'package:flutter/material.dart';

import '../../widgets/widgets_comuns.dart';

/*
PESSOA 2 (Caio) — Campo de palavra-passe com o botão de mostrar/esconder,
usado na recuperação e na alteração da palavra-passe.
*/
class CampoPassword extends StatefulWidget {
  const CampoPassword({
    super.key,
    required this.controlador,
    required this.rotulo,
  });

  final TextEditingController controlador;
  final String rotulo;

  @override
  State<CampoPassword> createState() => _CampoPasswordState();
}

class _CampoPasswordState extends State<CampoPassword> {
  bool _mostrar = false;

  void _alternar() {
    setState(() {
      _mostrar = !_mostrar;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: widget.controlador,
        obscureText: !_mostrar,
        decoration: InputDecoration(
          labelText: widget.rotulo,
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: BotaoIcone(
            icone: _mostrar
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            aoPressionar: _alternar,
          ),
        ),
      ),
    );
  }
}

// Mesmas regras da API: pelo menos 8 caracteres, com letras e números.
// Devolve o texto do erro, ou null se a password for válida.
String? erroNovaPassword(String nova, String repetida) {
  if (nova.length < 8) {
    return 'A palavra-passe tem de ter pelo menos 8 caracteres.';
  }
  if (!RegExp(r'[A-Za-z]').hasMatch(nova) || !RegExp(r'\d').hasMatch(nova)) {
    return 'A palavra-passe tem de ter letras e números.';
  }
  if (nova != repetida) return 'As palavras-passe não coincidem.';
  return null;
}
