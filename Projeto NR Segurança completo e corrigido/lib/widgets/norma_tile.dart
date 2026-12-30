import 'package:flutter/material.dart';

import '../models/norma.dart';

const Color _azulMarinho = Color(0xFF0A2540);
const Color _laranja = Color(0xFFFF7A00);

/// Ícone e cor suave de fundo para cada norma (visual do mockup).
(IconData, Color) iconeDaNorma(Norma norma) {
  const fundos = [
    Color(0xFFDCE8F5),
    Color(0xFFFFE3CC),
    Color(0xFFFFF0C2),
    Color(0xFFDFF3E4),
    Color(0xFFE6E0F5),
  ];
  final fundo = fundos[norma.id % fundos.length];
  final icone = switch (norma.id) {
    1 => Icons.description_outlined,
    5 => Icons.groups_outlined,
    6 => Icons.construction,
    7 => Icons.medical_services_outlined,
    9 => Icons.health_and_safety_outlined,
    10 => Icons.bolt,
    12 => Icons.precision_manufacturing_outlined,
    15 => Icons.chair_outlined,
    17 => Icons.accessibility_new,
    18 => Icons.local_shipping_outlined,
    23 => Icons.fire_extinguisher_outlined,
    31 => Icons.school_outlined,
    32 => Icons.agriculture_outlined,
    35 => Icons.height,
    38 => Icons.cleaning_services_outlined,
    _ => Icons.factory_outlined,
  };
  return (icone, fundo);
}

/// Selo "Vigente" (verde claro com check) ou "Revogada" (cinza/vermelho
/// suave), como no mockup.
class SeloSituacao extends StatelessWidget {
  const SeloSituacao({super.key, required this.norma});

  final Norma norma;

  @override
  Widget build(BuildContext context) {
    final vigente = norma.vigente;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: vigente ? const Color(0xFFDFF3E4) : const Color(0xFFF3E0E0),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            vigente ? Icons.check : Icons.block,
            size: 13,
            color: vigente ? const Color(0xFF1E7B34) : const Color(0xFF9E4A4A),
          ),
          const SizedBox(width: 3),
          Text(
            norma.situacao,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color:
                  vigente ? const Color(0xFF1E7B34) : const Color(0xFF9E4A4A),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cartão de norma da lista: ícone em quadrado colorido suave, código em
/// negrito azul-marinho, título, selo de situação e sino à direita
/// (preenchido em laranja quando a norma é seguida).
class NormaTile extends StatelessWidget {
  const NormaTile({
    super.key,
    required this.norma,
    required this.seguindo,
    required this.onTap,
  });

  final Norma norma;
  final bool seguindo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (icone, fundoIcone) = iconeDaNorma(norma);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: fundoIcone,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icone, color: _azulMarinho, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          norma.codigo,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: _azulMarinho,
                          ),
                        ),
                        const SizedBox(width: 8),
                        SeloSituacao(norma: norma),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      norma.titulo,
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF44586E),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                seguindo
                    ? Icons.notifications_active
                    : Icons.notifications_none_outlined,
                color: seguindo ? _laranja : const Color(0xFF8A9BAE),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
