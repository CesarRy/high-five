import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:high_five/app_theme.dart';

class WelcomeView extends StatelessWidget {
  const WelcomeView({
    super.key,
    required this.onGetStarted, required this.isLoading, this.errorMessage,
  });

  final Future<void> Function() onGetStarted;
  final bool isLoading;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const Positioned(
            right: -150,
            top: 40,
            child: _DecorativeRing(diameter: 360, opacity: 0.10),
          ),
          const Positioned(
            right: -90,
            top: 100,
            child: _DecorativeRing(diameter: 240, opacity: 0.18),
          ),
          Positioned(
            right: -40,
            top: 150,
            child: Container(
              width: 140,
              height: 140,
              padding: const EdgeInsets.only(left: 26),
              alignment: Alignment.centerLeft,
              decoration: const BoxDecoration(
                color: Colores.senal,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                LucideIcons.hand,
                size: 60,
                color: Colores.fondo,
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 84),
                  Text('UN BOTÓN · EL MUNDO', style: Tipos.rotulo()),
                  const SizedBox(height: 14),
                  Text(
                    'High\nfive',
                    style: Tipos.titulo(68).copyWith(height: 0.9),
                  ),
                  const SizedBox(height: 40),
                  const _FeatureRule(
                    number: '01',
                    text: 'Un solo botón.',
                  ),
                  const _FeatureRule(
                    number: '02',
                    text:
                    'Si alguien lo presiona a la vez que tú, se dan un high five.',
                  ),
                  const _FeatureRule(
                    number: '03',
                    text: 'Se ven una foto del momento. Dura 5 segundos.',
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colores.superficieBaja,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colores.linea),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          LucideIcons.shield,
                          size: 18,
                          color: Colores.textoSecundario,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            'Sin cuentas ni nombres. Del otro lado solo verán tu ciudad.',
                            style: Tipos.texto(
                              14,
                              color: Colores.textoSecundario,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  if (errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        errorMessage!,
                        style: Tipos.texto(14, color: Colores.aviso),
                      ),
                    ),

                  FilledButton(
                    onPressed: isLoading ? null : () => onGetStarted(),
                    child: Text(isLoading ? 'Un momento…' : 'Empezar'),
                  ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DecorativeRing extends StatelessWidget {
  const _DecorativeRing({
    required this.diameter,
    required this.opacity,
  });

  final double diameter;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: Colores.senal.withValues(alpha: opacity),
        ),
      ),
    );
  }
}

class _FeatureRule extends StatelessWidget {
  const _FeatureRule({
    required this.number,
    required this.text,
  });

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              number,
              style: Tipos.mono(13, color: Colores.textoTenue),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(text, style: Tipos.texto(18)),
          ),
        ],
      ),
    );
  }
}