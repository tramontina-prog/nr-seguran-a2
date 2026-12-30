import 'package:flutter/material.dart';

import '../models/norma.dart';
import '../services/follow_store.dart';
import '../services/notification_service.dart';
import '../services/update_service.dart';
import '../widgets/norma_tile.dart';
import 'assistant_screen.dart';
import 'norma_detail_screen.dart';
import 'settings_screen.dart';

const Color _azulMarinho = Color(0xFF0A2540);
const Color _azulMarinhoClaro = Color(0xFF14365C);
const Color _laranja = Color(0xFFFF7A00);

enum _Filtro { todas, vigentes, revogadas, seguidas }

/// Tela principal responsiva:
/// - Estreita (celular): abas inferiores Normas / Assistente / Avisos.
/// - Larga (>= 1100, PC): três colunas — lista azul-marinho à esquerda,
///   detalhe da NR no centro e assistente à direita.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.normas,
    required this.followStore,
    required this.updateService,
    required this.notificationService,
  });

  final List<Norma> normas;
  final FollowStore followStore;
  final UpdateService updateService;
  final NotificationService notificationService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _aba = 0;
  Norma? _contextoAssistente;
  late Norma _selecionada;
  _Filtro _filtro = _Filtro.todas;
  bool _mostrarAvisosNoCentro = false;
  final TextEditingController _busca = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selecionada = widget.normas.first;
  }

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  /// Remove acentos e baixa a caixa, para a busca funcionar sem acento.
  String _normalizar(String texto) {
    const comAcento = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
    const semAcento = 'aaaaaeeeeiiiiooooouuuucn';
    final buffer = StringBuffer();
    for (final caractere in texto.toLowerCase().split('')) {
      final indice = comAcento.indexOf(caractere);
      buffer.write(indice >= 0 ? semAcento[indice] : caractere);
    }
    return buffer.toString();
  }

  List<Norma> get _filtradas {
    final termo = _normalizar(_busca.text.trim());
    return widget.normas.where((norma) {
      final passaFiltro = switch (_filtro) {
        _Filtro.todas => true,
        _Filtro.vigentes => norma.vigente,
        _Filtro.revogadas => !norma.vigente,
        _Filtro.seguidas => widget.followStore.estaSeguindo(norma),
      };
      if (!passaFiltro) return false;
      if (termo.isEmpty) return true;
      final alvo = _normalizar(
        '${norma.codigo} ${norma.id} ${norma.titulo}',
      );
      return alvo.contains(termo);
    }).toList();
  }

  void _aoPerguntarAssistente(Norma norma) {
    setState(() {
      _contextoAssistente = norma;
      _selecionada = norma;
      _aba = 1;
    });
  }

  void _abrirDetalhe(Norma norma) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => NormaDetailScreen(
          norma: norma,
          followStore: widget.followStore,
          notificationService: widget.notificationService,
          aoPerguntarAssistente: _aoPerguntarAssistente,
        ),
      ),
    );
  }

  Widget _logo({required bool claro}) {
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: claro ? _azulMarinhoClaro : _azulMarinho,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _laranja, width: 2),
          ),
          alignment: Alignment.center,
          child: const Text(
            'NR',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 17,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'NR Segurança',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: claro ? Colors.white : _azulMarinho,
                ),
              ),
              Text(
                'Normas Regulamentadoras',
                style: TextStyle(
                  fontSize: 12,
                  color: claro ? const Color(0xFFB9C9DC) : const Color(0xFF8A9BAE),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // Layout estreito (celular)
  // ---------------------------------------------------------------------------

  Widget _abaNormas() {
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Row(
              children: [
                Expanded(child: _logo(claro: false)),
                ListenableBuilder(
                  listenable: widget.followStore,
                  builder: (context, _) {
                    final quantidade = widget.followStore.quantidade;
                    return IconButton(
                      tooltip: 'Avisos',
                      onPressed: () => setState(() => _aba = 2),
                      icon: Badge(
                        isLabelVisible: quantidade > 0,
                        label: Text('$quantidade'),
                        backgroundColor: _laranja,
                        child: const Icon(
                          Icons.notifications_none_outlined,
                          color: _azulMarinho,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: TextField(
              controller: _busca,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Buscar norma...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              children: [
                for (final (filtro, rotulo) in const [
                  (_Filtro.todas, 'Todas'),
                  (_Filtro.vigentes, 'Vigentes'),
                  (_Filtro.revogadas, 'Revogadas'),
                  (_Filtro.seguidas, 'Seguidas'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(rotulo),
                      selected: _filtro == filtro,
                      selectedColor: _azulMarinho,
                      labelStyle: TextStyle(
                        color: _filtro == filtro ? Colors.white : _azulMarinho,
                        fontWeight: FontWeight.w600,
                      ),
                      backgroundColor: Colors.white,
                      side: BorderSide.none,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => _filtro = filtro),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: widget.followStore,
              builder: (context, _) {
                final lista = _filtradas;
                if (lista.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Nenhuma norma encontrada para essa busca/filtro.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 12),
                  itemCount: lista.length,
                  itemBuilder: (context, indice) {
                    final norma = lista[indice];
                    return NormaTile(
                      norma: norma,
                      seguindo: widget.followStore.estaSeguindo(norma),
                      onTap: () => _abrirDetalhe(norma),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _layoutEstreito() {
    return Scaffold(
      body: IndexedStack(
        index: _aba,
        children: [
          _abaNormas(),
          SafeArea(
            child: AssistantScreen(
              normas: widget.normas,
              contexto: _contextoAssistente,
              aoMudarContexto: (norma) =>
                  setState(() => _contextoAssistente = norma),
            ),
          ),
          SafeArea(
            child: SettingsScreen(
              normas: widget.normas,
              followStore: widget.followStore,
              updateService: widget.updateService,
              notificationService: widget.notificationService,
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _aba,
        onDestinationSelected: (indice) => setState(() => _aba = indice),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.description_outlined),
            selectedIcon: Icon(Icons.description, color: _azulMarinho),
            label: 'Normas',
          ),
          NavigationDestination(
            icon: Icon(Icons.smart_toy_outlined),
            selectedIcon: Icon(Icons.smart_toy, color: _azulMarinho),
            label: 'Assistente',
          ),
          NavigationDestination(
            icon: Icon(Icons.notifications_none_outlined),
            selectedIcon: Icon(Icons.notifications, color: _azulMarinho),
            label: 'Avisos',
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Layout largo (PC): três colunas
  // ---------------------------------------------------------------------------

  Widget _itemMenuLateral({
    required IconData icone,
    required String rotulo,
    required bool selecionado,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Material(
        color: selecionado ? _azulMarinhoClaro : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(icone, size: 20, color: Colors.white),
                const SizedBox(width: 10),
                Text(
                  rotulo,
                  style: const TextStyle(color: Colors.white, fontSize: 14),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _colunaEsquerda() {
    return Container(
      width: 300,
      color: _azulMarinho,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: _logo(claro: true),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _busca,
                onChanged: (_) => setState(() {}),
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Buscar norma...',
                  hintStyle: const TextStyle(color: Color(0xFF8A9BAE)),
                  prefixIcon: const Icon(
                    Icons.search,
                    color: Color(0xFF8A9BAE),
                  ),
                  filled: true,
                  fillColor: _azulMarinhoClaro,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            _itemMenuLateral(
              icone: Icons.description_outlined,
              rotulo: 'Normas',
              selecionado:
                  !_mostrarAvisosNoCentro && _filtro != _Filtro.seguidas,
              onTap: () => setState(() {
                _filtro = _Filtro.todas;
                _mostrarAvisosNoCentro = false;
              }),
            ),
            _itemMenuLateral(
              icone: Icons.star_outline,
              rotulo: 'Favoritas',
              selecionado:
                  !_mostrarAvisosNoCentro && _filtro == _Filtro.seguidas,
              onTap: () => setState(() {
                _filtro = _Filtro.seguidas;
                _mostrarAvisosNoCentro = false;
              }),
            ),
            _itemMenuLateral(
              icone: Icons.notifications_none_outlined,
              rotulo: 'Avisos',
              selecionado: _mostrarAvisosNoCentro,
              onTap: () => setState(() => _mostrarAvisosNoCentro = true),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 18, 16, 6),
              child: Text(
                'NORMAS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                  color: Color(0xFF8A9BAE),
                ),
              ),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: widget.followStore,
                builder: (context, _) {
                  final lista = _filtradas;
                  if (lista.isEmpty) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        'Nenhuma norma encontrada.',
                        style: TextStyle(color: Color(0xFFB9C9DC)),
                      ),
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.only(bottom: 12),
                    itemCount: lista.length,
                    itemBuilder: (context, indice) {
                      final norma = lista[indice];
                      final selecionada =
                          !_mostrarAvisosNoCentro &&
                              norma.id == _selecionada.id;
                      final (icone, fundoIcone) = iconeDaNorma(norma);
                      return Container(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: selecionada
                              ? _azulMarinhoClaro
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          border: Border(
                            left: BorderSide(
                              color: selecionada
                                  ? _laranja
                                  : Colors.transparent,
                              width: 4,
                            ),
                          ),
                        ),
                        child: InkWell(
                          onTap: () => setState(() {
                            _selecionada = norma;
                            _mostrarAvisosNoCentro = false;
                          }),
                          borderRadius: BorderRadius.circular(10),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: fundoIcone,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  child: Icon(
                                    icone,
                                    color: _azulMarinho,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            norma.codigo,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Container(
                                            width: 7,
                                            height: 7,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: norma.vigente
                                                  ? const Color(0xFF3ECF6E)
                                                  : const Color(0xFFC46A6A),
                                            ),
                                          ),
                                        ],
                                      ),
                                      Text(
                                        norma.titulo,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Color(0xFFB9C9DC),
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (widget.followStore.estaSeguindo(norma))
                                  const Icon(
                                    Icons.notifications_active,
                                    size: 16,
                                    color: _laranja,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _layoutLargo() {
    return Scaffold(
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _colunaEsquerda(),
          Expanded(
            child: SafeArea(
              child: _mostrarAvisosNoCentro
                  ? SettingsScreen(
                      normas: widget.normas,
                      followStore: widget.followStore,
                      updateService: widget.updateService,
                      notificationService: widget.notificationService,
                    )
                  : NormaDetailScreen(
                      key: ValueKey(_selecionada.id),
                      norma: _selecionada,
                      followStore: widget.followStore,
                      notificationService: widget.notificationService,
                      aoPerguntarAssistente: _aoPerguntarAssistente,
                    ),
            ),
          ),
          Container(
            width: 370,
            decoration: const BoxDecoration(
              color: Color(0xFFEEF3FA),
              border: Border(
                left: BorderSide(color: Color(0xFFDCE6F2)),
              ),
            ),
            child: SafeArea(
              child: AssistantScreen(
                normas: widget.normas,
                contexto: _contextoAssistente,
                aoMudarContexto: (norma) =>
                    setState(() => _contextoAssistente = norma),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 1100) return _layoutLargo();
        return _layoutEstreito();
      },
    );
  }
}
