import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:convert';
import 'dart:async';
import 'api_config.dart';
import 'api_client.dart';
import 'widgets/photo_preview.dart';
import 'widgets/confirm_sale_modal.dart';



void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Buen Gas',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.orange),
        useMaterial3: true,
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
          isDense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        ),
      ),
      home: const LoginScreen(),
    );
  }
}

// ==========================================
// LOGIN
// ==========================================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _userController = TextEditingController();
  final _passController = TextEditingController();
  bool _isLoading = false;

    Future<void> _login() async {
    if (_userController.text.isEmpty || _passController.text.isEmpty) return;
    setState(() => _isLoading = true);
    try {
      final response = await http.post(
        Uri.parse(ApiConfig.url('/api/v1/login')),
        body: {"username": _userController.text.trim(), "password": _passController.text.trim()},
      );
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', data['access_token']);
        await prefs.setString('rol', data['rol']);
        await prefs.setString('nombre', data['nombre']);
        if (data['ubicacion_id'] != null) await prefs.setInt('ubicacion_id', data['ubicacion_id']);
        if (!mounted) return;
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const MainMenuScreen()));
      } else {
        throw Exception('Usuario o contraseña incorrectos');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: ${e.toString()}'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

    @override
  void dispose() {
    _userController.dispose();
    _passController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.local_fire_department, size: 100, color: Colors.orange),
              const SizedBox(height: 20),
              const Text('Buen Gas', style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Colors.orange)),
              const SizedBox(height: 40),
              TextField(controller: _userController, decoration: const InputDecoration(labelText: 'Usuario', prefixIcon: Icon(Icons.person))),
              const SizedBox(height: 16),
              TextField(controller: _passController, obscureText: true, decoration: const InputDecoration(labelText: 'Contraseña', prefixIcon: Icon(Icons.lock))),
              const SizedBox(height: 24),
              _isLoading ? const CircularProgressIndicator() : ElevatedButton(
                onPressed: _login,
                style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50), backgroundColor: Colors.orange, foregroundColor: Colors.white),
                child: const Text('Ingresar', style: TextStyle(fontSize: 18)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================
// PANTALLA PRINCIPAL (DASHBOARD)
// ==========================================
class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({super.key});
  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen> {
  String _rol = '';
  String _nombre = '';
  bool _isLoading = true;
  Map<String, dynamic>? _stats;

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  Future<void> _cargarDatos() async {
    final prefs = await SharedPreferences.getInstance();
    _rol = prefs.getString('rol') ?? 'OPERARIO';
    _nombre = prefs.getString('nombre') ?? 'Usuario';
    setState(() => _isLoading = false);

    if (_rol == 'ADMIN') {
      try {
        final s = await Api.get('/api/v1/dashboard/resumen');
        if (mounted) setState(() => _stats = s as Map<String, dynamic>);
      } catch (_) {}
    }
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const LoginScreen()));
  }

  List<Widget> _buildMenuItems() {
    List<Widget> items = [];
    items.add(_menuCard('Registrar Movimiento', Icons.swap_horiz, Colors.orange, const MovimientoScreen()));
    items.add(_menuCard('Tablero de Inventario', Icons.dashboard, Colors.blue, const InventarioTableroScreen()));

    if (_rol == 'ADMIN') {
      items.add(_menuCard('Historial Ventas', Icons.receipt_long, Colors.green, const HistorialVentasScreen()));
      items.add(_menuCard('Clientes', Icons.people, Colors.purple, const ClientesScreen()));
      items.add(_menuCard('Finanzas', Icons.account_balance_wallet, Colors.teal, const FinanzasScreen()));
      items.add(_menuCard('Ajustes', Icons.settings, Colors.blueGrey, const AjustesScreen()));
    }
    return items;
  }

  Widget _menuCard(String title, IconData icon, Color color, Widget screen) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => screen)).then((_) => _cargarDatos()), // Recarga stats al volver
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(colors: [color.withValues(alpha: 0.8), color], begin: Alignment.topLeft, end: Alignment.bottomRight),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 40, color: Colors.white),
              const SizedBox(height: 12),
              Text(title, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      ),
    );
  }

    Widget _statCard(String label, String value, Color color, IconData icon) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22), // <-- NUEVO ICONO
            const SizedBox(height: 6),
            Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color), overflow: TextOverflow.ellipsis),
            const SizedBox(height: 2),
            Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Colors.grey)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (_rol == 'MENSAJERO') return const MensajeroScreen();

    final menuItems = _buildMenuItems();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Buen Gas - Panel Principal'),
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
        actions: [
          IconButton(icon: const Icon(Icons.logout), onPressed: _logout, tooltip: 'Cerrar Sesión'),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Hola, $_nombre', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            Text('¿Qué deseas hacer hoy?', style: TextStyle(fontSize: 16, color: Colors.grey.shade600)),
            const SizedBox(height: 20),

            // MINI DASHBOARD (Solo Admin)
            if (_rol == 'ADMIN' && _stats != null) ...[
                            Row(
                children: [
                  _statCard('Ventas hoy', '\$${(_stats!['ventas_hoy'] as num).toStringAsFixed(0)}', Colors.green, Icons.attach_money),
                  _statCard('En calle', '${_stats!['cilindros_en_calle']}', Colors.orange, Icons.local_shipping),
                  _statCard('Con deuda', '${_stats!['clientes_con_deuda']}', Colors.red, Icons.warning_amber_rounded),
                ],
              ),
              const SizedBox(height: 24),
            ],
            
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 1.1,
              ),
              itemCount: menuItems.length,
              itemBuilder: (context, index) {
                return menuItems[index];
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// PANTALLA 1: MOVIMIENTOS (CREAR PEDIDO Y DESPACHO)
// ==========================================
class MovimientoScreen extends StatefulWidget {
  const MovimientoScreen({super.key});
  @override
  State<MovimientoScreen> createState() => _MovimientoScreenState();
}

class _MovimientoScreenState extends State<MovimientoScreen> {
  int _currentTab = 0; 
  
  List<dynamic> _clientes = [];
  List<dynamic> _inventario = [];
  bool _isLoading = false;
  
  Map<String, dynamic>? _clienteSeleccionado; 
  String _tipoPago = "EFECTIVO";
  bool _esVentaCilindro = false;

  String? _marcaEntrega;
  int? _pipetaEntregaId;
  int _cantidadEntrega = 1;

  String? _marcaRecibe;
  int? _pipetaRecibeId;
  int _cantidadRecibe = 1;

  final _precioController = TextEditingController(text: "50000");

  List<dynamic> _pedidosPendientes = [];
  List<dynamic> _mensajeros = [];
  List<dynamic> _ubicaciones = [];

  @override
  void initState() {
    super.initState();
    _initData();
    _precioController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _precioController.dispose();
    super.dispose();
  }

  Future<void> _initData() async {
    try {
      _clientes = await Api.get('/api/v1/clientes') as List<dynamic>;
      _mensajeros = await Api.get('/api/v1/usuarios/mensajeros') as List<dynamic>;
      _ubicaciones = await Api.get('/api/v1/ubicaciones') as List<dynamic>;
      
      if (_ubicaciones.isNotEmpty) {
        _inventario = await Api.get('/api/v1/inventario/${_ubicaciones[0]['id']}') as List<dynamic>;
      }
    } catch (e) {
      debugPrint('Error initData: $e');
    }
    await _cargarPedidosPendientes();
  }

  Future<void> _cargarPedidosPendientes() async {
    setState(() => _isLoading = true);
    try {
      final res = await Api.get('/api/v1/ventas?estado=PENDIENTE_ASIGNACION') as List<dynamic>;
      setState(() => _pedidosPendientes = res);
    } catch (e) {
      debugPrint('Error pendientes: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _abrirBuscadorClientes() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        String busqueda = "";
        return StatefulBuilder(
          builder: (context, setModalState) {
            final filtrados = _clientes.where((c) {
              final nombre = (c['nombre'] ?? '').toString().toLowerCase();
              final tel = (c['telefono'] ?? '').toString();
              return nombre.contains(busqueda.toLowerCase()) || tel.contains(busqueda);
            }).toList();

            return Container(
              height: MediaQuery.of(context).size.height * 0.75,
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  const Text('Buscar Cliente', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  TextField(
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: 'Escribe el nombre o celular...',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onChanged: (val) {
                      Future.delayed(const Duration(milliseconds: 250), () {
                        if (context.mounted) setModalState(() => busqueda = val);
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: filtrados.isEmpty
                        ? const Center(child: Text('No se encontraron clientes'))
                        : ListView.builder(
                            itemCount: filtrados.length,
                            itemBuilder: (context, index) {
                              final c = filtrados[index];
                              return Card(
                                child: ListTile(
                                  leading: const CircleAvatar(child: Icon(Icons.person)),
                                  title: Text(c['nombre'], style: const TextStyle(fontWeight: FontWeight.bold)),
                                  subtitle: Text("📞 ${c['telefono'] ?? 'Sin teléfono'} | 📍 ${c['direccion'] ?? 'Sin dirección'}"),
                                  onTap: () {
                                    setState(() => _clienteSeleccionado = c);
                                    Navigator.pop(ctx);
                                  },
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _procesarPedido() async {
    if (_clienteSeleccionado == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Debes seleccionar un cliente'), backgroundColor: Colors.red));
      return;
    }
    if (_pipetaEntregaId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Debes seleccionar el cilindro a entregar'), backgroundColor: Colors.red));
      return;
    }
    
    final precio = double.tryParse(_precioController.text);
    if (precio == null || precio <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Debes ingresar un precio válido'), backgroundColor: Colors.red));
      return;
    }

    final pipetaObj = _inventario.firstWhere((e) => e['tipo_pipeta_id'] == _pipetaEntregaId, orElse: () => {'codigo': 'N/A'});
    final ok = await confirmarVenta(
      context,
      cliente: _clienteSeleccionado!['nombre'],
      cantidad: _cantidadEntrega,
      pipeta: pipetaObj['codigo'].toString(),
      total: _totalVenta,
      tipoPago: _tipoPago,
    );
    if (!ok) return; 

    setState(() => _isLoading = true);
    try {
      var request = http.MultipartRequest('POST', Uri.parse(ApiConfig.url('/api/v1/movimientos/cliente')));
      final prefs = await SharedPreferences.getInstance();
      request.headers['Authorization'] = 'Bearer ${prefs.getString('token') ?? ''}';
      
      request.fields['cliente_id'] = _clienteSeleccionado!['id'].toString();
      request.fields['tipo_pago'] = _tipoPago;
      request.fields['tipo_pipeta_entrega_id'] = _pipetaEntregaId.toString();
      request.fields['cantidad_entrega'] = _cantidadEntrega.toString();
      request.fields['precio_unitario'] = _precioController.text;
      request.fields['es_venta_cilindro'] = _esVentaCilindro.toString();

      if (!_esVentaCilindro && _pipetaRecibeId != null && _cantidadRecibe > 0) {
        request.fields['tipo_pipeta_recibe_id'] = _pipetaRecibeId.toString();
        request.fields['cantidad_recibe'] = _cantidadRecibe.toString();
      }
      
      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        final res = jsonDecode(response.body);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res['mensaje']), backgroundColor: Colors.green));
        setState(() { 
          _esVentaCilindro = false; _clienteSeleccionado = null;
        });
        _cargarPedidosPendientes();
      } else {
        final body = jsonDecode(response.body);
        throw Exception(body['detail'] ?? 'Error al procesar');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: ${e.toString()}'), backgroundColor: Colors.red));
    } finally { setState(() { _isLoading = false; }); }
  }

  void _abrirDialogoDespacho(dynamic pedido) {
    int? mensajeroId;
    
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: Text('Despachar Pedido #${pedido['id']}'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Cliente: ${pedido['cliente']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                Text('${pedido['cantidad']}x ${pedido['pipeta']} - \$${pedido['total']}'),
                const SizedBox(height: 16),
                DropdownButtonFormField<int>(
                  decoration: const InputDecoration(labelText: 'Asignar Mensajero'),
                  items: _mensajeros.where((m) => m['estado'] == 'DISPONIBLE').map((m) {
                    final bodega = _ubicaciones.firstWhere((u) => u['id'] == m['ubicacion_id'], orElse: () => {'codigo': 'SIN BODEGA'});
                    return DropdownMenuItem<int>(
                      value: m['id'], 
                      child: Text('${m['username']} (Bodega: ${bodega['codigo']})')
                    );
                  }).toList(),
                  onChanged: (v) => setDialogState(() => mensajeroId = v),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
              ElevatedButton(
                onPressed: mensajeroId == null ? null : () async {
                  Navigator.pop(context);
                  setState(() => _isLoading = true);
                  try {
                    await Api.post('/api/v1/ventas/${pedido['id']}/despachar', {"mensajero_id": mensajeroId});
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pedido despachado con éxito'), backgroundColor: Colors.green));
                    _cargarPedidosPendientes(); 
                    _initData(); 
                  } catch (e) {
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
                  } finally {
                    setState(() => _isLoading = false);
                  }
                },
                child: const Text('Despachar'),
              ),
            ],
          );
        }
      ),
    );
  }

  double get _totalVenta {
    double precio = double.tryParse(_precioController.text) ?? 0;
    return precio * _cantidadEntrega;
  }

  List<String> get _marcasDisponibles {
    final marcas = _inventario.map((e) => e['marca'] as String? ?? 'Otras').toSet().toList();
    marcas.sort();
    return marcas;
  }

  List<dynamic> _getPipetasPorMarca(String? marca) {
    if (marca == null) return [];
    return _inventario.where((e) => e['marca'] == marca).toList();
  }

  Widget _buildMarcaDropdown({required String? value, required ValueChanged<String?> onChanged}) {
    return DropdownButtonFormField<String>(
      initialValue: value, isExpanded: true, decoration: const InputDecoration(labelText: 'Marca'),
      items: _marcasDisponibles.map((m) => DropdownMenuItem(value: m, child: Text(m, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)))).toList(),
      onChanged: onChanged,
    );
  }

  Widget _buildReferenciaDropdown({required String? marca, required int? value, required ValueChanged<int?> onChanged}) {
    final pipetas = _getPipetasPorMarca(marca);
    return DropdownButtonFormField<int>(
      initialValue: value, isExpanded: true, decoration: const InputDecoration(labelText: 'Referencia'),
      items: pipetas.isEmpty ? null : pipetas.map((p) => DropdownMenuItem<int>(value: p['tipo_pipeta_id'], child: Text(p['codigo'], style: const TextStyle(fontSize: 12)))).toList(),
      onChanged: marca == null ? null : onChanged,
    );
  }

  Widget _buildCantidadDropdown({required int value, required ValueChanged<int?> onChanged}) {
    return DropdownButtonFormField<int>(
      initialValue: value, isExpanded: true, decoration: const InputDecoration(labelText: 'Cant.'),
      items: List.generate(20, (i) => i + 1).map((n) => DropdownMenuItem(value: n, child: Text('$n'))).toList(),
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Movimientos'),
          backgroundColor: Colors.orange, foregroundColor: Colors.white,
          bottom: TabBar(
            onTap: (index) {
              setState(() => _currentTab = index);
              if (index == 1) _cargarPedidosPendientes();
            },
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: const [
              Tab(text: 'Crear Pedido', icon: Icon(Icons.add_shopping_cart)),
              Tab(text: 'Despacho', icon: Icon(Icons.local_shipping)),
            ],
          ),
        ),
        body: _isLoading 
            ? const Center(child: CircularProgressIndicator())
            : IndexedStack(
                index: _currentTab,
                children: [
                  _buildCrearPedidoTab(),
                  _buildDespachoTab(),
                ],
              ),
      ),
    );
  }

  Widget _buildCrearPedidoTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  InkWell(
                    onTap: _abrirBuscadorClientes,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Cliente (Toca para buscar)',
                        prefixIcon: Icon(Icons.search),
                        suffixIcon: Icon(Icons.arrow_drop_down),
                      ),
                      child: Text(
                        _clienteSeleccionado != null ? _clienteSeleccionado!['nombre'] : 'Buscar por nombre o celular...',
                        style: TextStyle(
                          color: _clienteSeleccionado != null ? Colors.black : Colors.grey.shade600,
                          fontWeight: _clienteSeleccionado != null ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                    ),
                  ),
                  if (_clienteSeleccionado != null)
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.orange.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // NUEVO DISEÑO ALINEADO PARA DIRECCIÓN
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.location_on, size: 16, color: Colors.orange),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  _clienteSeleccionado!['direccion'] ?? 'Sin dirección registrada', 
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.orange)
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          // NUEVO DISEÑO ALINEADO PARA TELÉFONO
                          Row(
                            children: [
                              const Icon(Icons.phone, size: 16, color: Colors.grey),
                              const SizedBox(width: 6),
                              Text(
                                _clienteSeleccionado!['telefono'] ?? 'Sin teléfono', 
                                style: const TextStyle(fontSize: 13, color: Colors.grey)
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _tipoPago, isExpanded: true, decoration: const InputDecoration(labelText: 'Pago', prefixIcon: Icon(Icons.payment)),
                    items: ['EFECTIVO', 'TRANSFERENCIA', 'CREDITO'].map((e) => DropdownMenuItem(value: e, child: Text(e, style: const TextStyle(fontSize: 12)))).toList(),
                    onChanged: (v) => setState(() => _tipoPago = v!),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          Card(
            elevation: 2, color: Colors.green.shade50,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.green.shade300)),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.arrow_upward, color: Colors.green.shade800),
                      const SizedBox(width: 8),
                      Text('ENTREGAR AL CLIENTE', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green.shade800, fontSize: 13)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(flex: 3, child: _buildMarcaDropdown(value: _marcaEntrega, onChanged: (v) => setState(() { _marcaEntrega = v; _pipetaEntregaId = null; }))),
                      const SizedBox(width: 8),
                      Expanded(flex: 3, child: _buildReferenciaDropdown(marca: _marcaEntrega, value: _pipetaEntregaId, onChanged: (v) => setState(() => _pipetaEntregaId = v))),
                      const SizedBox(width: 8),
                      Expanded(flex: 2, child: _buildCantidadDropdown(value: _cantidadEntrega, onChanged: (v) => setState(() => _cantidadEntrega = v!))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _precioController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Precio Unit.', prefixText: '\$ '),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                        decoration: BoxDecoration(color: Colors.green.shade100, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.green.shade400)),
                        child: Text('\$${_totalVenta.toStringAsFixed(0)}', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green.shade900, fontSize: 16)),
                      ),
                    ],
                  )
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          Card(
            elevation: 2, color: _esVentaCilindro ? Colors.grey.shade200 : Colors.blue.shade50,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: _esVentaCilindro ? Colors.grey.shade400 : Colors.blue.shade300)),
            child: Opacity(
              opacity: _esVentaCilindro ? 0.4 : 1.0,
              child: IgnorePointer(
                ignoring: _esVentaCilindro,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.arrow_downward, color: _esVentaCilindro ? Colors.grey : Colors.blue.shade800),
                          const SizedBox(width: 8),
                          Text('RECIBIR DEL CLIENTE', style: TextStyle(fontWeight: FontWeight.bold, color: _esVentaCilindro ? Colors.grey : Colors.blue.shade800, fontSize: 13)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(flex: 3, child: _buildMarcaDropdown(value: _marcaRecibe, onChanged: (v) => setState(() { _marcaRecibe = v; _pipetaRecibeId = null; }))),
                          const SizedBox(width: 8),
                          Expanded(flex: 3, child: _buildReferenciaDropdown(marca: _marcaRecibe, value: _pipetaRecibeId, onChanged: (v) => setState(() => _pipetaRecibeId = v))),
                          const SizedBox(width: 8),
                          Expanded(flex: 2, child: _buildCantidadDropdown(value: _cantidadRecibe, onChanged: (v) => setState(() => _cantidadRecibe = v!))),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          CheckboxListTile(
            title: const Text('Venta de Cilindro (No recibir envase)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
            value: _esVentaCilindro,
            onChanged: (v) => setState(() => _esVentaCilindro = v!),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            dense: true,
          ),
          
          const SizedBox(height: 20),

          ElevatedButton.icon(
            onPressed: _procesarPedido,
            icon: const Icon(Icons.save),
            label: const Text('CREAR PEDIDO'),
            style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 55), backgroundColor: Colors.orange, foregroundColor: Colors.white, textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildDespachoTab() {
    if (_pedidosPendientes.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inbox, size: 80, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            const Text('No hay pedidos pendientes por despachar', style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _pedidosPendientes.length,
      itemBuilder: (context, index) {
        final p = _pedidosPendientes[index];
        return Card(
          elevation: 3,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Pedido #${p['id']}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                    Text('\$${p['total'].toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.green)),
                  ],
                ),
                const Divider(),
                Text(p['cliente'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 4),
                Text('${p['cantidad']}x ${p['pipeta']} | ${p['tipo_pago']}', style: const TextStyle(color: Colors.grey)),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () => _abrirDialogoDespacho(p),
                  icon: const Icon(Icons.local_shipping),
                  label: const Text('Asignar Mensajero y Despachar'),
                  style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 45), backgroundColor: Colors.blue, foregroundColor: Colors.white),
                )
              ],
            ),
          ),
        );
      },
    );
  }
}

// ==========================================
// PANTALLA 2: TABLERO DE INVENTARIO (CON ALERTAS)
// ==========================================
class InventarioTableroScreen extends StatefulWidget {
  const InventarioTableroScreen({super.key});
  @override
  State<InventarioTableroScreen> createState() => _InventarioTableroScreenState();
}

class _InventarioTableroScreenState extends State<InventarioTableroScreen> {
  List<dynamic> _tablero = [];
  bool _isLoading = false;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() { 
    super.initState(); 
    _cargarTablero(); 
  }
  
  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _cargarTablero() async {
    setState(() => _isLoading = true);
    try {
      final res = await Api.get('/api/v1/tablero');
      setState(() => _tablero = res as List<dynamic>);
    } catch (e) { 
      debugPrint('Error tablero: $e'); 
    } finally { 
      setState(() => _isLoading = false); 
    }
  }

  @override
  Widget build(BuildContext context) {
    int totalGlobalLlenos = 0;
    int totalGlobalVacios = 0;

    for (var u in _tablero) {
      for (var p in u['pipetas']) {
        totalGlobalLlenos += (p['llenos'] as int);
        totalGlobalVacios += (p['vacios'] as int);
      }
    }

    return Scaffold(
                  appBar: AppBar(
        title: const Text('Tablero de Inventario'),
        backgroundColor: Colors.orange, foregroundColor: Colors.white,
        actions: [
          // BOTÓN NUEVO DE TRASLADO
          IconButton(
            icon: const Icon(Icons.local_shipping), 
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const TrasladoScreen())).then((_) => _cargarTablero()),
            tooltip: 'Hacer Traslado entre Bodegas',
          ),
          IconButton(
            icon: const Icon(Icons.edit_note), 
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const CargaInicialScreen())),
            tooltip: 'Carga Inicial de Stock',
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _cargarTablero),
        ],
      ),
      
      body: _isLoading && _tablero.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _cargarTablero,
              child: _tablero.isEmpty
                  ? const Center(child: Text('No hay ubicaciones registradas'))
                  : Column(
                      children: [
                        Container(
                          margin: const EdgeInsets.all(12),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: [Colors.orange.shade800, Colors.orange.shade500]),
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [BoxShadow(color: Colors.orange.withValues(alpha: 0.3), blurRadius: 6, offset: const Offset(0, 3))]
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('TOTAL GLOBAL', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14, letterSpacing: 1.2)),
                                  Text('Inventario en todas las sedes', style: TextStyle(color: Colors.white70, fontSize: 11)),
                                ],
                              ),
                              Row(
                                children: [
                                  Column(
                                    children: [
                                      const Text('LLENOS', style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold)),
                                      Text('$totalGlobalLlenos', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                                    ],
                                  ),
                                  const SizedBox(width: 24),
                                  Column(
                                    children: [
                                      const Text('VACÍOS', style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold)),
                                      Text('$totalGlobalVacios', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                                    ],
                                  ),
                                ],
                              )
                            ],
                          ),
                        ),

                        Expanded(
                          child: Scrollbar(
                            controller: _scrollController,
                            thumbVisibility: true,
                            scrollbarOrientation: ScrollbarOrientation.bottom,
                            child: ListView.builder(
                              controller: _scrollController,
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.only(left: 12, right: 12, bottom: 20),
                              itemCount: _tablero.length,
                              itemBuilder: (context, index) {
                                final ubicacion = _tablero[index];
                                final esBodega = ubicacion['tipo'] == 'BODEGA';
                                final colorPrincipal = esBodega ? Colors.blue.shade700 : Colors.orange.shade800;
                                final colorFondo = esBodega ? Colors.blue.shade50 : Colors.orange.shade50;
                                
                                int totalLlenosUbi = 0;
                                int totalVaciosUbi = 0;
                                Map<String, List<dynamic>> pipetasPorMarca = {};

                                for (var p in ubicacion['pipetas']) {
                                  totalLlenosUbi += (p['llenos'] as int);
                                  totalVaciosUbi += (p['vacios'] as int);
                                  String marca = p['marca'] ?? 'Otras';
                                  if (!pipetasPorMarca.containsKey(marca)) pipetasPorMarca[marca] = [];
                                  pipetasPorMarca[marca]!.add(p);
                                }

                                return Container(
                                  width: 280,
                                  margin: const EdgeInsets.only(right: 12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12), 
                                    border: Border.all(color: colorPrincipal.withValues(alpha: 0.3)),
                                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 4, offset: const Offset(0, 2))]
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                        decoration: BoxDecoration(color: colorFondo, borderRadius: const BorderRadius.vertical(top: Radius.circular(12))),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                              children: [
                                                Text(ubicacion['codigo'], style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: colorPrincipal)),
                                                Row(
                                                  children: [
                                                    _badgeTotal('L: $totalLlenosUbi', totalLlenosUbi <= 10 ? Colors.deepOrange : Colors.green),
                                                    const SizedBox(width: 6),
                                                    _badgeTotal('V: $totalVaciosUbi', Colors.grey.shade700),
                                                  ],
                                                )
                                              ],
                                            ),
                                            Text(ubicacion['nombre'], style: const TextStyle(fontSize: 12, color: Colors.black87)),
                                          ],
                                        ),
                                      ),
                                      
                                      Expanded(
                                        child: pipetasPorMarca.isEmpty
                                            ? Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(Icons.inventory_2_outlined, size: 50, color: Colors.grey.shade300),
        const SizedBox(height: 8),
        const Text('Bodega Vacía', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
      ],
    ),
  )
                                            : ListView(
                                                padding: const EdgeInsets.all(12),
                                                children: pipetasPorMarca.entries.map((entry) {
                                                  return Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(entry.key.toUpperCase(), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: colorPrincipal)),
                                                      const Divider(),
                                                      ...entry.value.map((p) => Padding(
                                                        padding: const EdgeInsets.symmetric(vertical: 4),
                                                        child: Row(
                                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                          children: [
                                                            Text(p['codigo'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                                            Row(
                                                              children: [
                                                                // Alerta visual si quedan 5 o menos
                                                                _badgeTotal('L: ${p['llenos']}', (p['llenos'] as int) <= 5 ? Colors.deepOrange : Colors.green),
                                                                const SizedBox(width: 6),
                                                                _badgeTotal('V: ${p['vacios']}', Colors.grey),
                                                              ],
                                                            )
                                                          ],
                                                        ),
                                                      )),
                                                      const SizedBox(height: 8),
                                                    ],
                                                  );
                                                }).toList(),
                                              ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
    );
  }

  Widget _badgeTotal(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(4), border: Border.all(color: color.withValues(alpha: 0.5))),
      child: Text(text, style: TextStyle(fontWeight: FontWeight.bold, color: color, fontSize: 10)),
    );
  }
}

// ==========================================
// PANTALLA 3: HISTORIAL DE VENTAS (CON PESTAÑAS)
// ==========================================
class HistorialVentasScreen extends StatefulWidget {
  const HistorialVentasScreen({super.key});
  @override
  State<HistorialVentasScreen> createState() => _HistorialVentasScreenState();
}

class _HistorialVentasScreenState extends State<HistorialVentasScreen> {
  List<dynamic> _ventas = [];
  bool _isLoading = false;

  @override
  void initState() { 
    super.initState(); 
    _cargarVentas(); 
  }

  Future<void> _cargarVentas() async {
    setState(() => _isLoading = true);
    try {
      final res = await Api.get('/api/v1/ventas');
      setState(() => _ventas = res as List<dynamic>);
    } catch (e) { 
      debugPrint('Error ventas: $e'); 
    } finally { 
      setState(() => _isLoading = false); 
    }
  }

  void _mostrarFoto(String? url, String titulo) {
    if (url == null || url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No hay foto adjunta')));
      return;
    }
    showDialog(
      context: context,
      builder: (context) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBar(title: Text(titulo), backgroundColor: Colors.orange, foregroundColor: Colors.white, automaticallyImplyLeading: false, actions: [IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))]),
            Image.network(ApiConfig.image(url), fit: BoxFit.contain, errorBuilder: (_, _, _) => const Padding(padding: EdgeInsets.all(20), child: Text('Error al cargar la imagen'))),
          ],
        ),
      ),
    );
  }

  Future<void> _anularVenta(int ventaId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Anular Venta?'),
        content: const Text('Esta acción devolverá el inventario a la bodega y cancelará la deuda si era a crédito.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true), 
            child: const Text('Sí, Anular', style: TextStyle(color: Colors.white))
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await Api.post('/api/v1/ventas/$ventaId/anular', {});
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Venta anulada con éxito'), backgroundColor: Colors.green));
      _cargarVentas();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    }
  }

  Future<void> _reasignarVenta(int ventaId) async {
    // 1. Buscar mensajeros disponibles
    List<dynamic> mensajeros = [];
    try {
      final res = await Api.get('/api/v1/usuarios/mensajeros');
      mensajeros = (res as List<dynamic>).where((m) => m['estado'] == 'DISPONIBLE').toList();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error al buscar mensajeros: $e'), backgroundColor: Colors.red));
      return;
    }

    if (mensajeros.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No hay mensajeros disponibles en este momento'), backgroundColor: Colors.orange));
      return;
    }

    // 2. Mostrar modal para elegir
    int? selectedId = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reasignar Pedido'),
        content: DropdownButtonFormField<int>(
          decoration: const InputDecoration(labelText: 'Selecciona un mensajero'),
          items: mensajeros.map((m) => DropdownMenuItem<int>(
            value: m['id'], 
            child: Text(m['username']),
          )).toList(),
          onChanged: (v) => Navigator.pop(ctx, v),
        ),
      ),
    );

    if (selectedId == null) return;

    // 3. Enviar al backend
    try {
      await Api.post('/api/v1/ventas/$ventaId/reasignar', {"mensajero_id": selectedId});
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Venta reasignada con éxito'), backgroundColor: Colors.green));
      _cargarVentas();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    }
  }

  Widget _buildListaVentas(String filtroEstado) {
    List<dynamic> ventasFiltradas = _ventas.where((v) {
      final estado = v['estado_entrega'] ?? 'PENDIENTE';
      if (filtroEstado == 'EN_RUTA') return estado == 'PENDIENTE';
      if (filtroEstado == 'ENTREGADA') return estado == 'ENTREGADO';
      if (filtroEstado == 'NOVEDAD') return estado == 'NOVEDAD';
      return true;
    }).toList();

    if (ventasFiltradas.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inbox, size: 60, color: Colors.grey.shade300),
            const SizedBox(height: 16),
            const Text('No hay ventas en esta categoría', style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _cargarVentas,
      child: ListView.builder(
        padding: const EdgeInsets.all(10),
        itemCount: ventasFiltradas.length,
        itemBuilder: (context, index) {
          final v = ventasFiltradas[index];
          final estado = v['estado_entrega'] ?? 'PENDIENTE';
          final esCredito = v['tipo_pago'] == 'CREDITO';
          final esCilindro = v['es_venta_cilindro'] == true;

          Color borderColor = Colors.grey.shade300;
          Color badgeColor = Colors.grey;
          String badgeText = 'EN RUTA';
          IconData badgeIcon = Icons.local_shipping;

          if (estado == 'ENTREGADO') {
            borderColor = Colors.green.shade400;
            badgeColor = Colors.green;
            badgeText = 'ENTREGADO';
            badgeIcon = Icons.check_circle;
          } else if (estado == 'NOVEDAD') {
            borderColor = Colors.red.shade400;
            badgeColor = Colors.red;
            badgeText = 'NOVEDAD';
            badgeIcon = Icons.warning_amber_rounded;
          } else if (estado == 'ANULADA') {
            borderColor = Colors.grey;
            badgeColor = Colors.grey;
            badgeText = 'ANULADA';
            badgeIcon = Icons.cancel;
          }

          return Card(
            elevation: 2,
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: BorderSide(color: borderColor, width: 1.5),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(badgeIcon, size: 16, color: badgeColor),
                          const SizedBox(width: 4),
                          Text(badgeText, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: badgeColor)),
                          const SizedBox(width: 8),
                          Text(v['fecha'], style: const TextStyle(fontSize: 11, color: Colors.grey)),
                        ],
                      ),
                      Text('\$${v['total'].toStringAsFixed(0)}', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: esCredito ? Colors.red : Colors.green)),
                    ],
                  ),
                  const Divider(),
                  Text(v['cliente'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.propane_tank, size: 16, color: Colors.grey),
                      const SizedBox(width: 4),
                      Text('${v['pipeta']} x ${v['cantidad']}', style: const TextStyle(fontWeight: FontWeight.w500)),
                      const SizedBox(width: 16),
                      const Icon(Icons.delivery_dining, size: 16, color: Colors.grey),
                      const SizedBox(width: 4),
                      Text(v['mensajero'], style: const TextStyle(color: Colors.grey)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Chip(label: Text(v['tipo_pago'], style: const TextStyle(fontSize: 10)), backgroundColor: esCredito ? Colors.red.shade100 : Colors.green.shade100),
                      if (esCilindro) Chip(label: const Text('Cilindro Nuevo', style: TextStyle(fontSize: 10)), backgroundColor: Colors.orange.shade100),
                      const Spacer(),
                      
                      // BOTONES DE ACCIÓN (Admin)
                      if (estado == 'PENDIENTE' || estado == 'NOVEDAD')
                        IconButton(icon: const Icon(Icons.cancel, color: Colors.red), onPressed: () => _anularVenta(v['id']), tooltip: 'Anular Venta'),
                        
                      if (estado == 'NOVEDAD')
                        IconButton(icon: const Icon(Icons.person_add, color: Colors.orange), onPressed: () => _reasignarVenta(v['id']), tooltip: 'Reasignar Mensajero'),

                      // BOTONES DE FOTOS
                      if (v['foto_comprobante'] != null)
                        IconButton(icon: const Icon(Icons.receipt, color: Colors.blue), onPressed: () => _mostrarFoto(v['foto_comprobante'], 'Comprobante'), tooltip: 'Ver Comprobante'),
                      
                      if (v['foto_entrega'] != null)
                        IconButton(icon: const Icon(Icons.camera_alt, color: Colors.green), onPressed: () => _mostrarFoto(v['foto_entrega'], 'Evidencia de Entrega'), tooltip: 'Ver Evidencia'),
                      
                      if (estado == 'NOVEDAD' && v['foto_novedad'] != null)
                        IconButton(icon: const Icon(Icons.report_problem, color: Colors.red), onPressed: () => _mostrarFoto(v['foto_novedad'], 'Motivo de Novedad'), tooltip: 'Ver Novedad'),
                    ],
                  )
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Historial de Ventas'), 
          backgroundColor: Colors.orange, 
          foregroundColor: Colors.white,
          actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _cargarVentas)],
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(text: 'En Ruta', icon: Icon(Icons.local_shipping)),
              Tab(text: 'Entregadas', icon: Icon(Icons.check_circle)),
              Tab(text: 'Novedades', icon: Icon(Icons.warning_amber_rounded)),
            ],
          ),
        ),
        body: _isLoading 
          ? const Center(child: CircularProgressIndicator()) 
          : TabBarView(
              children: [
                _buildListaVentas('EN_RUTA'),
                _buildListaVentas('ENTREGADA'),
                _buildListaVentas('NOVEDAD'),
              ],
            ),
      ),
    );
  }
}

// ==========================================
// PANTALLA 4: CLIENTES Y ABONOS
// ==========================================
class ClientesScreen extends StatefulWidget {
  const ClientesScreen({super.key});
  @override
  State<ClientesScreen> createState() => _ClientesScreenState();
}

class _ClientesScreenState extends State<ClientesScreen> {
  List<dynamic> _clientes = [];
  bool _isLoading = false;

  @override
  void initState() { 
    super.initState(); 
    _cargarClientes(); 
  }

  Future<void> _cargarClientes() async {
    setState(() => _isLoading = true);
    try {
      _clientes = await Api.get('/api/v1/clientes') as List<dynamic>;
      setState(() {});
    } catch (e) { 
      debugPrint(e.toString()); 
    } finally { 
      setState(() => _isLoading = false); 
    }
  }

  void _mostrarDialogoCliente({dynamic cliente}) {
    final nomController = TextEditingController(text: cliente != null ? cliente['nombre'] : '');
    final telController = TextEditingController(text: cliente != null ? (cliente['telefono'] ?? '') : '');
    final dirController = TextEditingController(text: cliente != null ? (cliente['direccion'] ?? '') : '');
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(cliente == null ? 'Nuevo Cliente' : 'Editar Cliente'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nomController, decoration: const InputDecoration(labelText: 'Nombre')),
              const SizedBox(height: 8),
              TextField(controller: telController, decoration: const InputDecoration(labelText: 'Teléfono')),
              const SizedBox(height: 8),
              TextField(controller: dirController, decoration: const InputDecoration(labelText: 'Dirección')),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: isSaving ? null : () async {
                if (nomController.text.isEmpty) return;
                setDialogState(() => isSaving = true);
                try {
                  final body = {
                    "nombre": nomController.text.trim(),
                    "telefono": telController.text.trim(),
                    "direccion": dirController.text.trim()
                  };
                  
                  if (cliente == null) {
                    await Api.post('/api/v1/clientes', body);
                  } else {
                    await Api.put('/api/v1/clientes/${cliente['id']}', body);
                  }
                  
                  if (!mounted) return;
                  Navigator.pop(context);
                  _cargarClientes();
                } catch (e) {
                  setDialogState(() => isSaving = false);
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
                }
              },
              child: isSaving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Guardar'),
            )
          ],
        ),
      ),
    );
  }

  Future<void> _eliminarCliente(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Eliminar Cliente?'),
        content: const Text('Esta acción no se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Eliminar', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirm == true) {
      try {
        await Api.delete('/api/v1/clientes/$id');
        _cargarClientes();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
      }
    }
  }

  void _mostrarDialogoAbono(dynamic cliente) {
    final montoController = TextEditingController();
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Abonar a ${cliente['nombre']}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Deuda actual: \$${cliente['saldo_cartera']}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red, fontSize: 16)),
              const SizedBox(height: 16),
              TextField(
                controller: montoController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Monto a abonar', prefixText: '\$ '),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: isSaving ? null : () async {
                double? monto = double.tryParse(montoController.text);
                if (monto == null || monto <= 0) return;
                
                setDialogState(() => isSaving = true);
                try {
                  await Api.post('/api/v1/clientes/${cliente['id']}/abono', {"monto": monto});
                  if (!mounted) return;
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Abono registrado con éxito'), backgroundColor: Colors.green));
                  _cargarClientes();
                } catch (e) {
                  setDialogState(() => isSaving = false);
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
                }
              },
              child: isSaving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Abonar'),
            )
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestión de Clientes'), backgroundColor: Colors.orange, foregroundColor: Colors.white,
        actions: [IconButton(icon: const Icon(Icons.add), onPressed: () => _mostrarDialogoCliente())],
      ),
      body: _isLoading ? const Center(child: CircularProgressIndicator()) : ListView.builder(
        itemCount: _clientes.length,
        itemBuilder: (context, index) {
          final c = _clientes[index];
          final saldo = double.tryParse(c['saldo_cartera'].toString()) ?? 0.0;
          return Card(
            margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: ListTile(
              onTap: () {
                if (saldo > 0) {
                  _mostrarDialogoAbono(c);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Este cliente no tiene deudas pendientes')));
                }
              },
              leading: CircleAvatar(backgroundColor: Colors.orange.shade100, child: const Icon(Icons.person, color: Colors.orange)),
              title: Text(c['nombre'], style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text("${c['direccion'] ?? 'Sin dirección'} | Tel: ${c['telefono'] ?? 'N/A'}"),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text('Deuda:', style: TextStyle(fontSize: 10, color: Colors.grey)),
                      Text('\$${saldo.toStringAsFixed(0)}', style: TextStyle(fontWeight: FontWeight.bold, color: saldo > 0 ? Colors.red : Colors.green)),
                    ],
                  ),
                  IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _mostrarDialogoCliente(cliente: c)),
                  IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => _eliminarCliente(c['id'])),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ==========================================
// PANTALLA 5: AJUSTES (USUARIOS Y LIQUIDACIÓN)
// ==========================================
class AjustesScreen extends StatefulWidget {
  const AjustesScreen({super.key});
  @override
  State<AjustesScreen> createState() => _AjustesScreenState();
}

class _AjustesScreenState extends State<AjustesScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes del Sistema'), backgroundColor: Colors.orange, foregroundColor: Colors.white),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
                   
          ElevatedButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const GestionMensajerosScreen())),
            icon: const Icon(Icons.group),
            label: const Text('Gestionar Disponibilidad de Mensajeros'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.blueGrey, foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 50)),
          ),
          const SizedBox(height: 16),

          ElevatedButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const GestionPersonalScreen())),
            icon: const Icon(Icons.badge),
            label: const Text('Gestión de Personal (Fichas)'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.teal, foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 50)),
          ),
          const SizedBox(height: 16),

         
          const SizedBox(height: 24),

          const Text('Configuración de Inventario', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.grey)),
          const SizedBox(height: 8),
          
          Card(
            elevation: 2,
            child: ExpansionTile(
              leading: const Icon(Icons.warehouse, color: Colors.orange),
              title: const Text('Crear Bodega / Módulo', style: TextStyle(fontWeight: FontWeight.bold)),
              children: [ _FormularioUbicacion() ],
            ),
          ),
          const SizedBox(height: 12),
          
          Card(
            elevation: 2,
            child: ExpansionTile(
              leading: const Icon(Icons.propane_tank, color: Colors.orange),
              title: const Text('Crear Tipo de Pipeta', style: TextStyle(fontWeight: FontWeight.bold)),
              children: [ _FormularioPipeta() ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FormularioUbicacion extends StatefulWidget {
  const _FormularioUbicacion();
  @override
  State<_FormularioUbicacion> createState() => _FormularioUbicacionState();
}

class _FormularioUbicacionState extends State<_FormularioUbicacion> {
  final _codController = TextEditingController();
  final _nomController = TextEditingController();
  final _respController = TextEditingController();
  String _tipo = "MODULO";

  @override
  void dispose() {
    _codController.dispose();
    _nomController.dispose();
    _respController.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_codController.text.isEmpty) return;
    try {
      await Api.post('/api/v1/ubicaciones', {
        "codigo": _codController.text.trim(), 
        "nombre": _nomController.text.trim(), 
        "tipo": _tipo, 
        "responsable": _respController.text.trim()
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ubicación creada'), backgroundColor: Colors.green));
      _codController.clear(); _nomController.clear(); _respController.clear();
    } catch (e) { 
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          TextField(controller: _codController, decoration: const InputDecoration(labelText: 'Código (ej. MOD-03)')),
          const SizedBox(height: 10),
          TextField(controller: _nomController, decoration: const InputDecoration(labelText: 'Nombre')),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(initialValue: _tipo, decoration: const InputDecoration(labelText: 'Tipo'), items: ['MODULO', 'BODEGA'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(), onChanged: (v) => setState(() => _tipo = v!)),
          const SizedBox(height: 10),
          TextField(controller: _respController, decoration: const InputDecoration(labelText: 'Responsable (Opcional)')),
          const SizedBox(height: 12),
          ElevatedButton(onPressed: _guardar, style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 45)), child: const Text('Guardar Ubicación')),
        ],
      ),
    );
  }
}

class _FormularioPipeta extends StatefulWidget {
  const _FormularioPipeta();
  @override
  State<_FormularioPipeta> createState() => _FormularioPipetaState();
}

class _FormularioPipetaState extends State<_FormularioPipeta> {
  final _codController = TextEditingController();
  final _nomController = TextEditingController();

  @override
  void dispose() {
    _codController.dispose();
    _nomController.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_codController.text.isEmpty) return;
    try {
      await Api.post('/api/v1/tipos-pipeta', {
        "codigo": _codController.text.trim(), 
        "nombre": _nomController.text.trim()
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pipeta creada'), backgroundColor: Colors.green));
      _codController.clear(); _nomController.clear();
    } catch (e) { 
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          TextField(controller: _codController, decoration: const InputDecoration(labelText: 'Código (ej. V40)')),
          const SizedBox(height: 10),
          TextField(controller: _nomController, decoration: const InputDecoration(labelText: 'Nombre (ej. Vidagas 40lb)')),
          const SizedBox(height: 12),
          ElevatedButton(onPressed: _guardar, style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 45)), child: const Text('Guardar Pipeta')),
        ],
      ),
    );
  }
}

// ==========================================
// PANTALLA 6: CREAR USUARIO
// ==========================================
class CrearUsuarioScreen extends StatefulWidget {
  const CrearUsuarioScreen({super.key});
  @override
  State<CrearUsuarioScreen> createState() => _CrearUsuarioScreenState();
}

class _CrearUsuarioScreenState extends State<CrearUsuarioScreen> {
  final _userController = TextEditingController();
  final _passController = TextEditingController();
  String _rol = "MENSAJERO";
  int? _ubicacionId;
  List<dynamic> _ubicaciones = [];
  bool _isLoading = false;

  @override
  void initState() { 
    super.initState(); 
    _initData(); 
  }

  @override
  void dispose() {
    _userController.dispose();
    _passController.dispose();
    super.dispose();
  }

  Future<void> _initData() async {
    try {
      _ubicaciones = await Api.get('/api/v1/ubicaciones') as List<dynamic>;
      setState(() {});
    } catch (e) { debugPrint(e.toString()); }
  }

  Future<void> _crearUsuario() async {
    if (_userController.text.isEmpty || _passController.text.isEmpty) return;
    setState(() => _isLoading = true);
    try {
      await Api.post('/api/v1/usuarios', {
        "username": _userController.text.trim(), 
        "password": _passController.text.trim(), 
        "rol": _rol, 
        "ubicacion_id": _ubicacionId
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Usuario creado exitosamente'), backgroundColor: Colors.green));
      _userController.clear(); _passController.clear();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    } finally { 
      setState(() => _isLoading = false); 
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Crear Usuario'), backgroundColor: Colors.orange, foregroundColor: Colors.white),
      body: _isLoading ? const Center(child: CircularProgressIndicator()) : Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Crea operarios o mensajeros para que accedan a la app.', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 20),
            TextField(controller: _userController, decoration: const InputDecoration(labelText: 'Nombre de Usuario')),
            const SizedBox(height: 16),
            TextField(controller: _passController, obscureText: true, decoration: const InputDecoration(labelText: 'Contraseña')),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _rol,
              decoration: const InputDecoration(labelText: 'Rol'),
              items: ['MENSAJERO', 'OPERARIO', 'ADMIN'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
              onChanged: (v) => setState(() => _rol = v!),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              initialValue: _ubicacionId,
              decoration: const InputDecoration(labelText: 'Ubicación Base (Opcional para Admin/Mensajero)'),
              items: _ubicaciones.map((u) => DropdownMenuItem<int>(value: u['id'], child: Text(u['codigo']))).toList(),
              onChanged: (v) => setState(() => _ubicacionId = v),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _crearUsuario,
              icon: const Icon(Icons.save),
              label: const Text('Crear Usuario'),
              style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50), backgroundColor: Colors.orange, foregroundColor: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// PANTALLA 7: LIQUIDACIÓN
// ==========================================
class LiquidacionScreen extends StatefulWidget {
  const LiquidacionScreen({super.key});
  @override
  State<LiquidacionScreen> createState() => _LiquidacionScreenState();
}

class _LiquidacionScreenState extends State<LiquidacionScreen> {
  List<dynamic> _mensajeros = [];
  int? _mensajeroSeleccionadoId;
  Map<String, dynamic>? _resultado;
  bool _isLoading = false;

  @override
  void initState() { 
    super.initState(); 
    _initData(); 
  }

  Future<void> _initData() async {
    try {
      _mensajeros = await Api.get('/api/v1/usuarios/mensajeros') as List<dynamic>;
      setState(() {});
    } catch (e) { debugPrint(e.toString()); }
  }

  Future<void> _consultarLiquidacion() async {
    if (_mensajeroSeleccionadoId == null) return;
    setState(() { _isLoading = true; _resultado = null; });
    try {
      _resultado = await Api.get('/api/v1/liquidacion/$_mensajeroSeleccionadoId') as Map<String, dynamic>;
      setState(() {});
    } catch (e) { 
      debugPrint(e.toString()); 
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    } finally { 
      setState(() => _isLoading = false); 
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Liquidación Diaria'), backgroundColor: Colors.orange, foregroundColor: Colors.white),
      body: _isLoading ? const Center(child: CircularProgressIndicator()) : Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Selecciona al mensajero para ver cuánto dinero debe entregar hoy.', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              initialValue: _mensajeroSeleccionadoId,
              decoration: const InputDecoration(labelText: 'Mensajero', prefixIcon: Icon(Icons.delivery_dining)),
              items: _mensajeros.map((m) => DropdownMenuItem<int>(value: m['id'], child: Text(m['username']))).toList(),
              onChanged: (v) => setState(() => _mensajeroSeleccionadoId = v),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _consultarLiquidacion,
              icon: const Icon(Icons.calculate),
              label: const Text('Consultar Cierre de Caja'),
              style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50), backgroundColor: Colors.blue, foregroundColor: Colors.white),
            ),
            const SizedBox(height: 24),
            
            if (_resultado != null) ...[
              Card(
                elevation: 4,
                color: Colors.orange.shade50,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.orange.shade300)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      const Text('RESUMEN DEL DÍA', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.orange)),
                      const Divider(),
                      _buildFilaResumen('Ventas realizadas:', '${_resultado!['total_ventas']}'),
                      _buildFilaResumen('Efectivo:', '\$${_resultado!['efectivo'].toStringAsFixed(0)}'),
                      _buildFilaResumen('Transferencias:', '\$${_resultado!['transferencia'].toStringAsFixed(0)}'),
                      _buildFilaResumen('Créditos:', '\$${_resultado!['credito'].toStringAsFixed(0)}'),
                      _buildFilaResumen('Gastos:', '-\$${_resultado!['gastos'].toStringAsFixed(0)}'),
                      const Divider(),
                      _buildFilaResumen('TOTAL A ENTREGAR:', '\$${_resultado!['total_a_liquidar'].toStringAsFixed(0)}', isBold: true),
                    ],
                  ),
                ),
              ),
            ]
          ],
        ),
      ),
    );
  }

  Widget _buildFilaResumen(String titulo, String valor, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(titulo, style: TextStyle(fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
          Text(valor, style: TextStyle(fontWeight: isBold ? FontWeight.bold : FontWeight.normal, color: isBold ? Colors.blue.shade900 : Colors.black)),
        ],
      ),
    );
  }
}

// ==========================================
// PANTALLA 8: CARGA INICIAL
// ==========================================
class CargaInicialScreen extends StatefulWidget {
  const CargaInicialScreen({super.key});
  @override
  State<CargaInicialScreen> createState() => _CargaInicialScreenState();
}

class _CargaInicialScreenState extends State<CargaInicialScreen> {
  List<dynamic> _ubicaciones = [];
  List<dynamic> _pipetas = [];
  int? _ubicacionSeleccionadaId;
  int? _pipetaSeleccionadaId;
  bool _isLoading = false;
  
  final _llenosController = TextEditingController();
  final _vaciosController = TextEditingController();

  @override
  void initState() { 
    super.initState(); 
    _initData(); 
  }

  @override
  void dispose() {
    _llenosController.dispose();
    _vaciosController.dispose();
    super.dispose();
  }

  Future<void> _initData() async {
    setState(() => _isLoading = true);
    try {
      final ubis = await Api.get('/api/v1/ubicaciones') as List<dynamic>;
      final pips = await Api.get('/api/v1/tipos-pipeta') as List<dynamic>;
      
      setState(() {
        _ubicaciones = ubis;
        _pipetas = pips;
        if (_ubicaciones.isNotEmpty) _ubicacionSeleccionadaId = _ubicaciones[0]['id'];
        if (_pipetas.isNotEmpty) _pipetaSeleccionadaId = _pipetas[0]['id'];
      });
    } catch (e) { 
      debugPrint('Error carga inicial: $e'); 
    } finally { 
      setState(() => _isLoading = false); 
    }
  }

  Future<void> _guardarCarga() async {
    if (_ubicacionSeleccionadaId == null || _pipetaSeleccionadaId == null) return;
    
    final llenos = int.tryParse(_llenosController.text) ?? 0;
    final vacios = int.tryParse(_vaciosController.text) ?? 0;

    setState(() => _isLoading = true);
    try {
      await Api.post('/api/v1/inventario/ajuste', {
        "ubicacion_id": _ubicacionSeleccionadaId,
        "tipo_pipeta_id": _pipetaSeleccionadaId,
        "cantidad_llenos": llenos,
        "cantidad_vacios": vacios
      });
      
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Stock ajustado con éxito'), backgroundColor: Colors.green));
      _llenosController.clear();
      _vaciosController.clear();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    } finally { 
      setState(() => _isLoading = false); 
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Carga Inicial de Inventario'), backgroundColor: Colors.orange, foregroundColor: Colors.white),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Asigna el stock real con el que cuenta la bodega hoy.', style: TextStyle(color: Colors.grey)),
                const SizedBox(height: 20),
                
                DropdownButtonFormField<int>(
                  initialValue: _ubicacionSeleccionadaId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Bodega / Módulo', prefixIcon: Icon(Icons.warehouse)),
                  items: _ubicaciones.map((u) => DropdownMenuItem<int>(value: u['id'], child: Text("${u['codigo']} - ${u['nombre']}"))).toList(),
                  onChanged: (v) => setState(() => _ubicacionSeleccionadaId = v),
                ),
                const SizedBox(height: 16),

                DropdownButtonFormField<int>(
                  initialValue: _pipetaSeleccionadaId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Tipo de Pipeta', prefixIcon: Icon(Icons.propane_tank)),
                  items: _pipetas.map((p) => DropdownMenuItem<int>(value: p['id'], child: Text("${p['codigo']} - ${p['nombre']}"))).toList(),
                  onChanged: (v) => setState(() => _pipetaSeleccionadaId = v),
                ),
                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _llenosController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Cant. Llenos', prefixIcon: Icon(Icons.check_circle, color: Colors.green)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _vaciosController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Cant. Vacíos', prefixIcon: Icon(Icons.remove_circle, color: Colors.grey)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                ElevatedButton.icon(
                  onPressed: _guardarCarga,
                  icon: const Icon(Icons.save),
                  label: const Text('Establecer Stock'),
                  style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50), backgroundColor: Colors.orange, foregroundColor: Colors.white),
                ),
              ],
            ),
          ),
    );
  }
}

// ==========================================
// PANTALLA 9: VISTA DEL MENSAJERO (CON RECIBOS)
// ==========================================
class MensajeroScreen extends StatefulWidget {
  const MensajeroScreen({super.key});
  @override
  State<MensajeroScreen> createState() => _MensajeroScreenState();
}

class _MensajeroScreenState extends State<MensajeroScreen> {
  List<dynamic> _pedidos = [];
  List<dynamic> _historial = [];
  List<dynamic> _recibos = []; // NUEVO: Lista de recibos
  Map<String, dynamic>? _liquidacion; 
  bool _isLoading = false;
  int? _userId;
  
  Timer? _timer;
  int _pedidosPreviosCount = 0;

  @override
  void initState() { 
    super.initState(); 
    _initData(); 
    
    _timer = Timer.periodic(const Duration(seconds: 15), (timer) {
      if (mounted) {
        _cargarPedidos(silencioso: true);
        _cargarLiquidacion(silencioso: true);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _initData() async {
    try {
      final me = await Api.get('/api/v1/me') as Map<String, dynamic>;
      _userId = me['id'];
    } catch (e) {
      debugPrint('Error obteniendo perfil: $e');
    }
    
    await _cargarPedidos();
    await _cargarHistorial();
    await _cargarRecibos(); // NUEVO
    await _cargarLiquidacion();
  }

  Future<void> _cargarLiquidacion({bool silencioso = false}) async {
    if (_userId == null) return;
    if (!silencioso) setState(() => _isLoading = true);
    try {
      final res = await Api.get('/api/v1/liquidacion/$_userId');
      setState(() => _liquidacion = res as Map<String, dynamic>);
    } catch (e) {
      debugPrint('Error liquidacion: $e');
    } finally {
      if (!silencioso) setState(() => _isLoading = false);
    }
  }

  Future<void> _cargarPedidos({bool silencioso = false}) async {
    if (!silencioso) setState(() => _isLoading = true);
    try {
      final nuevosPedidos = await Api.get('/api/v1/mensajero/pedidos') as List;
      if (nuevosPedidos.length > _pedidosPreviosCount && _pedidosPreviosCount != 0) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('🔔 ¡Nuevo pedido asignado a tu ruta!', style: TextStyle(fontWeight: FontWeight.bold)), backgroundColor: Colors.orange, duration: Duration(seconds: 4))
          );
        }
      }
      setState(() {
        _pedidos = nuevosPedidos;
        _pedidosPreviosCount = nuevosPedidos.length;
      });
    } catch (e) {
      debugPrint('Error pedidos: $e'); 
    } finally { 
      if (!silencioso) setState(() => _isLoading = false); 
    }
  }

  Future<void> _cargarHistorial() async {
    try {
      final res = await Api.get('/api/v1/mensajero/historial') as List;
      setState(() => _historial = res);
    } catch (e) {
      debugPrint('Error historial: $e');
    }
  }

  // NUEVO: Cargar recibos de dinero
  Future<void> _cargarRecibos() async {
    try {
      final res = await Api.get('/api/v1/mensajero/recogidas') as List;
      setState(() => _recibos = res);
    } catch (e) {
      debugPrint('Error recibos: $e');
    }
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const LoginScreen()));
  }
      void _mostrarDialogoGasto() {
    final descController = TextEditingController();
    final montoController = TextEditingController();
    XFile? fotoRecibo; // Variable para la foto
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Registrar Gasto'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: descController,
                decoration: const InputDecoration(labelText: 'Motivo (Ej. Gasolina)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: montoController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Monto', prefixText: '\$ '),
              ),
              const SizedBox(height: 12),
              // Usamos nuestro widget de foto
              PhotoThumb(
                file: fotoRecibo, 
                label: 'Foto del Recibo', 
                onTap: () async {
                  final img = await pickImageWithChoice(context);
                  if (img != null) setDialogState(() => fotoRecibo = img);
                }
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: isSaving ? null : () async {
                if (descController.text.isEmpty || montoController.text.isEmpty) return;
                if (fotoRecibo == null) {
                   ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('La foto del recibo es obligatoria'), backgroundColor: Colors.red));
                   return;
                }
                
                setDialogState(() => isSaving = true);
                try {
                  // Ahora es un MultipartRequest para enviar la imagen
                  var request = http.MultipartRequest('POST', Uri.parse(ApiConfig.url('/api/v1/gastos')));
                  final prefs = await SharedPreferences.getInstance();
                  request.headers['Authorization'] = 'Bearer ${prefs.getString('token') ?? ''}';
                  
                  request.fields['descripcion'] = descController.text.trim();
                  request.fields['monto'] = montoController.text;
                  
                  final bytes = await fotoRecibo!.readAsBytes();
                  request.files.add(http.MultipartFile.fromBytes('foto_recibo', bytes, filename: fotoRecibo!.name));

                  var streamedResponse = await request.send();
                  var response = await http.Response.fromStream(streamedResponse);

                  if (response.statusCode == 200) {
                    if (!mounted) return;
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gasto registrado con éxito'), backgroundColor: Colors.green));
                    _cargarLiquidacion(); 
                  } else {
                    throw Exception('Error al subir el gasto');
                  }
                } catch (e) {
                  setDialogState(() => isSaving = false);
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
                }
              },
              child: isSaving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Guardar'),
            )
          ],
        ),
      ),
    );
  }// <--- ESTA LLAVE ES LA QUE FALTABA

  

  void _mostrarDialogoRecogida() {
    final montoController = TextEditingController();
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Entregar Efectivo'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Ingresa el monto que le vas a entregar físicamente al administrador.', style: TextStyle(fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 12),
              TextField(
                controller: montoController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Monto a entregar', prefixText: '\$ '),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: isSaving ? null : () async {
                if (montoController.text.isEmpty) return;
                setDialogState(() => isSaving = true);
                try {
                  await Api.post('/api/v1/mensajero/recogidas', {"monto": double.parse(montoController.text)});
                  if (!mounted) return;
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Solicitud enviada. Espera la confirmación del admin.'), backgroundColor: Colors.green));
                  _cargarLiquidacion();
                  _cargarRecibos(); // Recargamos los recibos
                } catch (e) {
                  setDialogState(() => isSaving = false);
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
                }
              },
              child: isSaving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Enviar Solicitud'),
            )
          ],
        ),
      ),
    );
  }

  Future<void> _marcarEntregado(int ventaId) async {
    bool? seEntrego = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Se pudo entregar?'),
        content: const Text('Si no se entregó, deberás tomar una foto de la novedad.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No entregado', style: TextStyle(color: Colors.red))),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), style: ElevatedButton.styleFrom(backgroundColor: Colors.green), child: const Text('Sí, entregado')),
        ],
      ),
    );

    if (seEntrego == null) return; 

    XFile? image;
    if (seEntrego == false) {
      image = await pickImageWithChoice(context);
      if (image == null) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Debes subir una foto como evidencia.'), backgroundColor: Colors.orange));
        return;
      }
    }

    setState(() => _isLoading = true);
    try {
      var request = http.MultipartRequest('POST', Uri.parse(ApiConfig.url('/api/v1/mensajero/entregar/$ventaId')));
      final prefs = await SharedPreferences.getInstance();
      request.headers['Authorization'] = 'Bearer ${prefs.getString('token') ?? ''}';
      request.fields['se_entrego'] = seEntrego.toString(); 
      
      if (image != null) {
        final bytes = await image.readAsBytes();
        request.files.add(http.MultipartFile.fromBytes('foto_entrega', bytes, filename: image.name));
      }
      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(seEntrego ? '¡Entrega exitosa!' : 'Novedad registrada.'), backgroundColor: seEntrego ? Colors.green : Colors.orange));
        _cargarPedidos();
        _cargarHistorial();
        _cargarLiquidacion(); 
      } else {
        final body = jsonDecode(response.body);
        throw Exception(body['detail'] ?? 'Error al procesar');
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    } finally { 
      setState(() => _isLoading = false); 
    }
  }

  Widget _buildLiquidacionDetail(String title, num amount, Color color) {
    return Column(
      children: [
        Text(title, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold)),
        Text('\$${amount.toStringAsFixed(0)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildPendientes() {
    if (_isLoading && _pedidos.isEmpty) return const Center(child: CircularProgressIndicator());
    if (_pedidos.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle_outline, size: 80, color: Colors.green.shade300),
            const SizedBox(height: 16),
            const Text('¡Todo al día!', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.grey)),
            const Text('No tienes entregas pendientes.', style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _pedidos.length,
      itemBuilder: (context, index) {
        final p = _pedidos[index];
        return Card(
          elevation: 3,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(child: Text(p['cliente'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18), overflow: TextOverflow.ellipsis)),
                    Text('\$${p['total'].toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.green)),
                  ],
                ),
                const SizedBox(height: 8),
                Row(children: [const Icon(Icons.location_on, size: 16, color: Colors.red), const SizedBox(width: 4), Expanded(child: Text(p['direccion'] ?? 'Sin dirección'))]),
                const SizedBox(height: 4),
                Row(children: [const Icon(Icons.phone, size: 16, color: Colors.blue), const SizedBox(width: 4), Text(p['telefono'] ?? 'N/A', style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold))]),
                const Divider(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Chip(label: Text('${p['cantidad']}x ${p['pipeta']}', style: const TextStyle(fontSize: 12)), backgroundColor: Colors.orange.shade100),
                    Chip(label: Text(p['tipo_pago'], style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)), backgroundColor: p['tipo_pago'] == 'EFECTIVO' ? Colors.green.shade100 : Colors.grey.shade300),
                  ],
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () => _marcarEntregado(p['id']),
                  icon: const Icon(Icons.camera_alt),
                  label: const Text('Registrar Visita / Entrega'),
                  style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 45), backgroundColor: Colors.orange, foregroundColor: Colors.white),
                )
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHistorial() {
    if (_historial.isEmpty) return const Center(child: Text('Aún no tienes historial de entregas.', style: TextStyle(color: Colors.grey)));
    
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _historial.length,
      itemBuilder: (context, index) {
        final p = _historial[index];
        final estado = p['estado_entrega'];
        
        Color badgeColor = Colors.grey;
        String badgeText = estado;
        if (estado == 'ENTREGADO') { badgeColor = Colors.green; badgeText = 'Entregado'; }
        if (estado == 'NOVEDAD') { badgeColor = Colors.red; badgeText = 'Novedad'; }
        if (estado == 'ANULADA') { badgeColor = Colors.grey.shade700; badgeText = 'Anulada por Admin'; }

        return Card(
          elevation: 1,
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: badgeColor.withValues(alpha: 0.5)),
          ),
          child: ListTile(
            title: Text(p['cliente'], style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${p['fecha']} | ${p['cantidad']}x ${p['pipeta']}'),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('\$${p['total'].toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                Text(badgeText, style: TextStyle(fontSize: 10, color: badgeColor, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        );
      },
    );
  }

  // NUEVO: Pantalla de recibos de dinero
  Widget _buildRecibos() {
    if (_recibos.isEmpty) return const Center(child: Text('No has entregado efectivo aún.', style: TextStyle(color: Colors.grey)));

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _recibos.length,
      itemBuilder: (context, index) {
        final r = _recibos[index];
        final isConfirmado = r['estado'] == 'CONFIRMADA';
        
        return Card(
          elevation: 2,
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: isConfirmado ? Colors.green.shade300 : Colors.orange.shade300),
          ),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: isConfirmado ? Colors.green.shade50 : Colors.orange.shade50,
              child: Icon(Icons.receipt_long, color: isConfirmado ? Colors.green : Colors.orange),
            ),
            title: Text('Entrega de Efectivo', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text(r['fecha']),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('\$${r['monto'].toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                Text(
                  isConfirmado ? 'Confirmado' : 'Pendiente',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: isConfirmado ? Colors.green : Colors.orange),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3, // Ahora son 3 pestañas
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Mi Ruta y Entregas'), 
          backgroundColor: Colors.orange, 
          foregroundColor: Colors.white,
                    actions: [
            IconButton(icon: const Icon(Icons.attach_money), onPressed: _mostrarDialogoGasto, tooltip: 'Registrar Gasto'),
            IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
          ],
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(text: 'Pendientes', icon: Icon(Icons.delivery_dining)),
              Tab(text: 'Historial', icon: Icon(Icons.history)),
              Tab(text: 'Recibos', icon: Icon(Icons.receipt)), // NUEVA PESTAÑA
            ],
          ),
        ),
        body: Column(
          children: [
            // TARJETA DE LIQUIDACIÓN (Fija arriba)
            if (_liquidacion != null)
              Card(
                elevation: 4,
                margin: const EdgeInsets.all(12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                color: Colors.blue.shade900,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      const Text('EFECTIVO A ENTREGAR HOY', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
                      Text('\$${_liquidacion!['total_a_liquidar'].toStringAsFixed(0)}', style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold)),
                      const Divider(color: Colors.white30, height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildLiquidacionDetail('Efectivo', _liquidacion!['efectivo'], Colors.greenAccent),
                          _buildLiquidacionDetail('Transfer.', _liquidacion!['transferencia'], Colors.cyanAccent),
                          _buildLiquidacionDetail('Gastos', -_liquidacion!['gastos'], Colors.redAccent),
                        ],
                      ),
                      if ((_liquidacion!['credito'] as num) > 0) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: Colors.orange.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(4)),
                          child: Text('Créditos (Fiados): \$${_liquidacion!['credito'].toStringAsFixed(0)}', style: const TextStyle(color: Colors.orangeAccent, fontSize: 12, fontWeight: FontWeight.bold)),
                        )
                      ],
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: _mostrarDialogoRecogida,
                        icon: const Icon(Icons.money, size: 18),
                        label: const Text('Entregar Efectivo al Admin'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.blue.shade900,
                          minimumSize: const Size(double.infinity, 40),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            // CONTENIDO DE LAS PESTAÑAS
            Expanded(
              child: TabBarView(
                children: [
                  RefreshIndicator(
                    onRefresh: () async { await _cargarPedidos(); await _cargarLiquidacion(); },
                    child: _buildPendientes(),
                  ),
                  RefreshIndicator(
                    onRefresh: _cargarHistorial,
                    child: _buildHistorial(),
                  ),
                  RefreshIndicator(
                    onRefresh: _cargarRecibos,
                    child: _buildRecibos(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}


// ==========================================
// PANTALLA 10: FINANZAS Y GASTOS (TODO EN UNO)
// ==========================================
class FinanzasScreen extends StatefulWidget {
  const FinanzasScreen({super.key});
  @override
  State<FinanzasScreen> createState() => _FinanzasScreenState();
}

class _FinanzasScreenState extends State<FinanzasScreen> {
  Map<String, dynamic>? _resumen;
  bool _isLoading = false;
  List<dynamic> _mensajeros = []; 
  List<dynamic> _recogidas = [];
  int? _mensajeroSeleccionadoGasto; 

  // Variables para Liquidación
  int? _mensajeroLiquidacionId;
  Map<String, dynamic>? _resultadoLiquidacion;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    try {
      _mensajeros = await Api.get('/api/v1/usuarios/mensajeros') as List<dynamic>;
    } catch (e) { debugPrint('Error mensajeros: $e'); }
    
    await _cargarFinanzas();
    await _cargarRecogidas();
  }

  Future<void> _cargarFinanzas() async {
    setState(() => _isLoading = true);
    try {
      final res = await Api.get('/api/v1/finanzas');
      setState(() => _resumen = res as Map<String, dynamic>);
    } catch (e) {
      debugPrint('Error finanzas: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _cargarRecogidas() async {
    try {
      _recogidas = await Api.get('/api/v1/admin/recogidas/pendientes') as List<dynamic>;
      setState(() {});
    } catch (e) { debugPrint('Error recogidas: $e'); }
  }

  Future<void> _confirmarRecogida(int id) async {
    try {
      await Api.post('/api/v1/admin/recogidas/$id/confirmar', {});
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Recibo generado'), backgroundColor: Colors.green));
      _cargarRecogidas();
      _cargarFinanzas();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    }
  }

  Future<void> _consultarLiquidacion() async {
    if (_mensajeroLiquidacionId == null) return;
    setState(() { _isLoading = true; _resultadoLiquidacion = null; });
    try {
      _resultadoLiquidacion = await Api.get('/api/v1/liquidacion/$_mensajeroLiquidacionId') as Map<String, dynamic>;
      setState(() {});
    } catch (e) { 
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    } finally { 
      setState(() => _isLoading = false); 
    }
  }

  void _mostrarDialogoGasto() {
    final descController = TextEditingController();
    final montoController = TextEditingController();
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Registrar Nuevo Gasto'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: descController, decoration: const InputDecoration(labelText: 'Descripción')),
              const SizedBox(height: 8),
              TextField(controller: montoController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Monto', prefixText: '\$ ')),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                initialValue: _mensajeroSeleccionadoGasto,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Asignar a Mensajero (Opcional)'),
                items: _mensajeros.map((m) => DropdownMenuItem<int>(value: m['id'], child: Text(m['username'], overflow: TextOverflow.ellipsis))).toList(),
                onChanged: (v) => setDialogState(() => _mensajeroSeleccionadoGasto = v),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: isSaving ? null : () async {
                if (descController.text.isEmpty || montoController.text.isEmpty) return;
                setDialogState(() => isSaving = true);
                try {
                  await Api.post('/api/v1/gastos', {"descripcion": descController.text.trim(), "monto": double.parse(montoController.text), "mensajero_id": _mensajeroSeleccionadoGasto});
                  if (!mounted) return;
                  Navigator.pop(context);
                  setState(() => _mensajeroSeleccionadoGasto = null);
                  _cargarFinanzas();
                } catch (e) { setDialogState(() => isSaving = false); }
              },
              child: isSaving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Guardar'),
            )
          ],
        ),
      ),
    );
  }

  void _mostrarFoto(String? url, String titulo) {
    if (url == null || url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No hay foto adjunta')));
      return;
    }
    showDialog(
      context: context,
      builder: (context) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppBar(
              title: Text(titulo), 
              backgroundColor: Colors.orange, 
              foregroundColor: Colors.white, 
              automaticallyImplyLeading: false, 
              actions: [IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context))]
            ),
            Image.network(ApiConfig.image(url), fit: BoxFit.contain, errorBuilder: (_, _, _) => const Padding(padding: EdgeInsets.all(20), child: Text('Error al cargar la imagen'))),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Gestión Financiera'),
          backgroundColor: Colors.orange,
          foregroundColor: Colors.white,
          actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: () { _cargarFinanzas(); _cargarRecogidas(); })],
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(text: 'Resumen', icon: Icon(Icons.pie_chart)),
              Tab(text: 'Liquidación', icon: Icon(Icons.calculate)),
              Tab(text: 'Recogidas', icon: Icon(Icons.money)),
            ],
          ),
        ),
        body: _isLoading && _resumen == null
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              children: [
                
                                // --- PESTAÑA 1: RESUMEN ---
                SingleChildScrollView(
                  child: Column(
                    children: [
                      Container(
                        margin: const EdgeInsets.all(16),
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [Colors.blue.shade900, Colors.blue.shade700]),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          children: [
                            const Text('BALANCE TOTAL', style: TextStyle(color: Colors.white70, fontSize: 14, letterSpacing: 1.5)),
                            const SizedBox(height: 8),
                            Text('\$${_resumen?['balance']?.toStringAsFixed(0) ?? '0'}', style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                Column(children: [const Text('INGRESOS', style: TextStyle(color: Colors.greenAccent, fontSize: 12, fontWeight: FontWeight.bold)), Text('\$${_resumen?['ingresos']?.toStringAsFixed(0) ?? '0'}', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold))]),
                                Container(width: 1, height: 40, color: Colors.white30),
                                Column(children: [const Text('EGRESOS', style: TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.bold)), Text('\$${_resumen?['egresos']?.toStringAsFixed(0) ?? '0'}', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold))]),
                              ],
                            )
                          ],
                        ),
                      ),
                      
                      // DESGLOSE DE INGRESOS
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            Expanded(child: _buildMiniCard('Efectivo', _resumen?['efectivo'] ?? 0, Colors.green)),
                            const SizedBox(width: 8),
                            Expanded(child: _buildMiniCard('Transf.', _resumen?['transferencia'] ?? 0, Colors.blue)),
                            const SizedBox(width: 8),
                            Expanded(child: _buildMiniCard('Créditos', _resumen?['credito'] ?? 0, Colors.orange)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Últimos Gastos', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                            TextButton.icon(onPressed: _mostrarDialogoGasto, icon: const Icon(Icons.add_circle, color: Colors.orange), label: const Text('Nuevo Gasto', style: TextStyle(color: Colors.orange)))
                          ],
                        ),
                      ),
                      
                      // LISTA DE GASTOS (Sin el Expanded, con shrinkWrap)
                      (_resumen?['historial_gastos'] as List?)?.isEmpty ?? true
                          ? const Padding(
                              padding: EdgeInsets.all(32),
                              child: Center(child: Text('No hay gastos registrados', style: TextStyle(color: Colors.grey))),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              itemCount: (_resumen!['historial_gastos'] as List).length,
                              itemBuilder: (context, index) {
                                final g = _resumen!['historial_gastos'][index];
                                
  return Card(
                                  elevation: 1,
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: ListTile(
                                    leading: CircleAvatar(backgroundColor: Colors.red.shade50, child: const Icon(Icons.money_off, color: Colors.red)),
                                    title: Text(g['descripcion'], style: const TextStyle(fontWeight: FontWeight.bold)),
                                    subtitle: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(g['fecha'], style: const TextStyle(fontSize: 12)),
                                        Text('Mensajero: ${g['asignado_a']}', style: const TextStyle(fontSize: 11, color: Colors.blueGrey, fontWeight: FontWeight.bold)),
                                      ],
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text('-\$${g['monto'].toStringAsFixed(0)}', style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 16)),
                                        if (g['foto_recibo'] != null) ...[
                                          const SizedBox(width: 8),
                                          IconButton(
                                            icon: const Icon(Icons.receipt, color: Colors.blue),
                                            onPressed: () => _mostrarFoto(g['foto_recibo'], 'Recibo de Gasto'),
                                            )
                                        ]
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ],
                  ),
                ), // <-- AQUÍ CIERRA EL SINGLECHILDSCROLLVIEW


                // --- PESTAÑA 2: LIQUIDACIÓN ---
                SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Selecciona al mensajero para ver cuánto dinero debe entregar hoy.', style: TextStyle(color: Colors.grey)),
                      const SizedBox(height: 16),
                      DropdownButtonFormField<int>(
                        initialValue: _mensajeroLiquidacionId,
                        decoration: const InputDecoration(labelText: 'Mensajero', prefixIcon: Icon(Icons.delivery_dining)),
                        items: _mensajeros.map((m) => DropdownMenuItem<int>(value: m['id'], child: Text(m['username']))).toList(),
                        onChanged: (v) => setState(() => _mensajeroLiquidacionId = v),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        onPressed: _consultarLiquidacion,
                        icon: const Icon(Icons.calculate),
                        label: const Text('Consultar Cierre de Caja'),
                        style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50), backgroundColor: Colors.blue, foregroundColor: Colors.white),
                      ),
                      const SizedBox(height: 24),
                      
                      if (_resultadoLiquidacion != null) ...[
                        Card(
                          elevation: 4,
                          color: Colors.orange.shade50,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.orange.shade300)),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                const Text('RESUMEN DEL DÍA', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.orange)),
                                const Divider(),
                                _buildFilaResumen('Ventas realizadas:', '${_resultadoLiquidacion!['total_ventas']}'),
                                _buildFilaResumen('Efectivo:', '\$${_resultadoLiquidacion!['efectivo'].toStringAsFixed(0)}'),
                                _buildFilaResumen('Transferencias:', '\$${_resultadoLiquidacion!['transferencia'].toStringAsFixed(0)}'),
                                _buildFilaResumen('Créditos (Fiados):', '\$${_resultadoLiquidacion!['credito'].toStringAsFixed(0)}'),
                                _buildFilaResumen('Gastos:', '-\$${_resultadoLiquidacion!['gastos'].toStringAsFixed(0)}'),
                                const Divider(),
                                _buildFilaResumen('TOTAL A ENTREGAR:', '\$${_resultadoLiquidacion!['total_a_liquidar'].toStringAsFixed(0)}', isBold: true),
                              ],
                            ),
                          ),
                        ),
                      ]
                    ],
                  ),
                ),

                // --- PESTAÑA 3: RECOGIDAS ---
                _recogidas.isEmpty
                    ? const Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.check_circle, size: 60, color: Colors.green), SizedBox(height: 16), Text('No hay recogidas pendientes', style: TextStyle(color: Colors.grey))]))
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _recogidas.length,
                        itemBuilder: (context, index) {
                          final r = _recogidas[index];
                          return Card(
                            elevation: 3,
                            margin: const EdgeInsets.only(bottom: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.orange.shade300)),
                            child: ListTile(
                              leading: CircleAvatar(backgroundColor: Colors.orange.shade100, child: const Icon(Icons.money, color: Colors.orange)),
                              title: Text(r['mensajero'], style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text('Solicitado a las ${r['fecha']}'),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text('\$${r['monto'].toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.green)),
                                  const SizedBox(width: 12),
                                  IconButton(
                                    icon: const Icon(Icons.check_circle, color: Colors.green, size: 30),
                                    onPressed: () => _confirmarRecogida(r['id']),
                                    tooltip: 'Confirmar Recepción de Dinero',
                                  )
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ],
            ),
      ),
    );
  }

  Widget _buildMiniCard(String label, num amount, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('\$${amount.toStringAsFixed(0)}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  Widget _buildFilaResumen(String titulo, String valor, {bool isBold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(titulo, style: TextStyle(fontWeight: isBold ? FontWeight.bold : FontWeight.normal)),
          Text(valor, style: TextStyle(fontWeight: isBold ? FontWeight.bold : FontWeight.normal, color: isBold ? Colors.blue.shade900 : Colors.black)),
        ],
      ),
    );
  }
}

// ==========================================
// PANTALLA 11: GESTIÓN DE MENSAJEROS (RECUPERADA)
// ==========================================
class GestionMensajerosScreen extends StatefulWidget {
  const GestionMensajerosScreen({super.key});
  @override
  State<GestionMensajerosScreen> createState() => _GestionMensajerosScreenState();
}

class _GestionMensajerosScreenState extends State<GestionMensajerosScreen> {
  List<dynamic> _mensajeros = [];
  bool _isLoading = false;

  @override
  void initState() { 
    super.initState(); 
    _cargarMensajeros(); 
  }

  Future<void> _cargarMensajeros() async {
    setState(() => _isLoading = true);
    try {
      final res = await Api.get('/api/v1/usuarios/mensajeros');
      setState(() => _mensajeros = res as List<dynamic>);
    } catch (e) { 
      debugPrint('Error mensajeros: $e'); 
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _cambiarEstado(int id, String nuevoEstado) async {
    try {
      await Api.put('/api/v1/usuarios/$id/estado', {"estado": nuevoEstado});
      _cargarMensajeros();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error al cambiar estado: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Disponibilidad Mensajeros'), backgroundColor: Colors.orange, foregroundColor: Colors.white),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator()) 
        : ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: _mensajeros.length,
            itemBuilder: (context, index) {
              final m = _mensajeros[index];
              
              String estado = m['estado']?.toString().toUpperCase() ?? 'DISPONIBLE';
              if (!['DISPONIBLE', 'OCUPADO', 'AUSENTE'].contains(estado)) {
                estado = 'DISPONIBLE'; 
              }
              
              Color color = estado == 'DISPONIBLE' ? Colors.green : (estado == 'OCUPADO' ? Colors.orange : Colors.red);
              final username = m['username'] ?? m['nombre'] ?? 'Sin nombre'; 

              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: color.withValues(alpha: 0.2),
                    child: Icon(Icons.person, color: color),
                  ),
                  title: Text(username, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('Estado actual: $estado', style: TextStyle(color: color, fontWeight: FontWeight.bold)),
                  trailing: DropdownButton<String>(
                    value: estado,
                    items: ['DISPONIBLE', 'OCUPADO', 'AUSENTE'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                    onChanged: (v) {
                      if (v != null && v != estado) {
                        _cambiarEstado(m['id'], v);
                      }
                    },
                  ),
                ),
              );
            },
          ),
    );
  }
}

// // ==========================================
// PANTALLA 12: GESTIÓN DE PERSONAL (RRHH)
// ==========================================
class GestionPersonalScreen extends StatefulWidget {
  const GestionPersonalScreen({super.key});
  @override
  State<GestionPersonalScreen> createState() => _GestionPersonalScreenState();
}

class _GestionPersonalScreenState extends State<GestionPersonalScreen> {
  List<dynamic> _usuarios = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _cargarUsuarios();
  }

  Future<void> _cargarUsuarios() async {
    setState(() => _isLoading = true);
    try {
      _usuarios = await Api.get('/api/v1/usuarios') as List<dynamic>;
      setState(() {});
    } catch (e) {
      debugPrint('Error usuarios: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _mostrarDialogoEdicion(dynamic usuario) {
    final telController = TextEditingController(text: usuario['telefono'] ?? '');
    final dirController = TextEditingController(text: usuario['direccion'] ?? '');
    final notasController = TextEditingController(text: usuario['notas'] ?? '');
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Ficha de ${usuario['username']}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Chip(label: Text('Rol: ${usuario['rol']}'), backgroundColor: Colors.blue.shade100),
                const SizedBox(height: 12),
                TextField(controller: telController, decoration: const InputDecoration(labelText: 'Teléfono', prefixIcon: Icon(Icons.phone))),
                const SizedBox(height: 8),
                TextField(controller: dirController, decoration: const InputDecoration(labelText: 'Dirección', prefixIcon: Icon(Icons.location_on))),
                const SizedBox(height: 8),
                TextField(controller: notasController, maxLines: 3, decoration: const InputDecoration(labelText: 'Notas / Horario / Observaciones', prefixIcon: Icon(Icons.notes))),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: isSaving ? null : () async {
                setDialogState(() => isSaving = true);
                try {
                  await Api.put('/api/v1/usuarios/${usuario['id']}/perfil', {
                    "telefono": telController.text.trim(),
                    "direccion": dirController.text.trim(),
                    "notas": notasController.text.trim(),
                  });
                  if (!mounted) return;
                  Navigator.pop(context);
                  _cargarUsuarios();
                } catch (e) {
                  setDialogState(() => isSaving = false);
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
                }
              },
              child: isSaving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Guardar'),
            )
          ],
        ),
      ),
    );
  }

  // AQUÍ ESTÁ LA FUNCIÓN QUE FALTABA
  void _mostrarDialogoPassword(dynamic usuario) {
    final passController = TextEditingController();
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Resetear contraseña de ${usuario['username']}'),
          content: TextField(
            controller: passController,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Nueva contraseña', prefixIcon: Icon(Icons.lock)),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: isSaving ? null : () async {
                if (passController.text.length < 6) return;
                setDialogState(() => isSaving = true);
                try {
                  await Api.put('/api/v1/usuarios/${usuario['id']}/reset-password', {
                    "nueva_password": passController.text.trim()
                  });
                  if (!mounted) return;
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Contraseña actualizada con éxito'), backgroundColor: Colors.green));
                } catch (e) {
                  setDialogState(() => isSaving = false);
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
                }
              },
              child: isSaving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Cambiar'),
            )
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gestión de Personal'),
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _cargarUsuarios)],
      ),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: _usuarios.length,
            itemBuilder: (context, index) {
              final u = _usuarios[index];
              
              Color rolColor = Colors.grey;
              if (u['rol'] == 'ADMIN') rolColor = Colors.purple;
              if (u['rol'] == 'MENSAJERO') rolColor = Colors.orange;
              if (u['rol'] == 'OPERARIO') rolColor = Colors.blue;

              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: rolColor.withValues(alpha: 0.2),
                    child: Icon(Icons.person, color: rolColor),
                  ),
                  title: Text(u['username'], style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${u['rol']} | ${u['telefono'] ?? 'Sin teléfono'}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.vpn_key, color: Colors.orange),
                        tooltip: 'Resetear Contraseña',
                        onPressed: () => _mostrarDialogoPassword(u),
                      ),
                      IconButton(
                        icon: const Icon(Icons.edit, color: Colors.blue),
                        onPressed: () => _mostrarDialogoEdicion(u),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
    );
  }
}
// ==========================================
// PANTALLA 13: TRASLADOS DE INVENTARIO
// ==========================================
class TrasladoScreen extends StatefulWidget {
  const TrasladoScreen({super.key});
  @override
  State<TrasladoScreen> createState() => _TrasladoScreenState();
}

class _TrasladoScreenState extends State<TrasladoScreen> {
  List<dynamic> _ubicaciones = [];
  List<dynamic> _inventario = [];
  bool _isLoading = false;

  int? _ubicacionOrigenId;
  int? _ubicacionDestinoId;
  
  String? _marcaEntrega;
  int? _pipetaEntregaId;
  int _cantidadEntrega = 1;

  String? _marcaRecibe;
  int? _pipetaRecibeId;
  int _cantidadRecibe = 0;

  @override
  void initState() {
    super.initState();
    _cargarUbicaciones();
  }

  Future<void> _cargarUbicaciones() async {
    setState(() => _isLoading = true);
    try {
      _ubicaciones = await Api.get('/api/v1/ubicaciones') as List<dynamic>;
      if (_ubicaciones.isNotEmpty) {
        _ubicacionOrigenId = _ubicaciones[0]['id'];
        if (_ubicaciones.length > 1) _ubicacionDestinoId = _ubicaciones[1]['id'];
      }
      await _cargarInventario();
    } catch (e) {
      debugPrint('Error ubicaciones: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _cargarInventario() async {
    if (_ubicacionOrigenId == null) return;
    setState(() => _isLoading = true);
    try {
      _inventario = await Api.get('/api/v1/inventario/$_ubicacionOrigenId') as List<dynamic>;
      setState(() {
        _marcaEntrega = null; _pipetaEntregaId = null; _cantidadEntrega = 1;
        _marcaRecibe = null; _pipetaRecibeId = null; _cantidadRecibe = 0;
      });
    } catch (e) {
      debugPrint('Error inventario: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _procesarTraslado() async {
    if (_ubicacionOrigenId == null || _ubicacionDestinoId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Debes seleccionar origen y destino'), backgroundColor: Colors.red));
      return;
    }
    if (_pipetaEntregaId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Debes seleccionar el cilindro a enviar'), backgroundColor: Colors.red));
      return;
    }

    setState(() => _isLoading = true);
    try {
      List<Map<String, dynamic>> detalles = [];
      if (_pipetaEntregaId != null && _cantidadEntrega > 0) {
        detalles.add({"tipo_pipeta_id": _pipetaEntregaId, "llenos_entregados": _cantidadEntrega, "vacios_recibidos": 0});
      }
      if (_pipetaRecibeId != null && _cantidadRecibe > 0) {
        detalles.add({"tipo_pipeta_id": _pipetaRecibeId, "llenos_entregados": 0, "vacios_recibidos": _cantidadRecibe});
      }

      await Api.post('/api/v1/movimientos/traslado', {
        "ubicacion_origen_id": _ubicacionOrigenId,
        "ubicacion_destino_id": _ubicacionDestinoId,
        "detalles": detalles
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Traslado registrado con éxito'), backgroundColor: Colors.green));
      Navigator.pop(context); // Volver al tablero
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    } finally {
      setState(() => _isLoading = false);
    }
  }

  List<String> get _marcasDisponibles {
    final marcas = _inventario.map((e) => e['marca'] as String? ?? 'Otras').toSet().toList();
    marcas.sort();
    return marcas;
  }

  List<dynamic> _getPipetasPorMarca(String? marca) {
    if (marca == null) return [];
    return _inventario.where((e) => e['marca'] == marca).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Traslado entre Bodegas'), backgroundColor: Colors.orange, foregroundColor: Colors.white),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Card(
                    elevation: 2,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          DropdownButtonFormField<int>(
                            initialValue: _ubicacionOrigenId,
                            isExpanded: true,
                            decoration: const InputDecoration(labelText: 'Origen', prefixIcon: Icon(Icons.location_on)),
                            items: _ubicaciones.map((u) => DropdownMenuItem<int>(value: u['id'], child: Text(u['codigo']))).toList(),
                            onChanged: (v) { setState(() => _ubicacionOrigenId = v); _cargarInventario(); },
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<int>(
                            initialValue: _ubicacionDestinoId,
                            isExpanded: true,
                            decoration: const InputDecoration(labelText: 'Destino', prefixIcon: Icon(Icons.arrow_forward)),
                            items: _ubicaciones.map((u) => DropdownMenuItem<int>(value: u['id'], child: Text(u['codigo']))).toList(),
                            onChanged: (v) => setState(() => _ubicacionDestinoId = v),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // ENVIAR
                  Card(
                    elevation: 2, color: Colors.green.shade50,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.green.shade300)),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.arrow_upward, color: Colors.green.shade800),
                              const SizedBox(width: 8),
                              Text('ENVIAR A DESTINO', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green.shade800, fontSize: 13)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(flex: 3, child: DropdownButtonFormField<String>(
                                initialValue: _marcaEntrega, isExpanded: true, decoration: const InputDecoration(labelText: 'Marca'),
                                items: _marcasDisponibles.map((m) => DropdownMenuItem(value: m, child: Text(m, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)))).toList(),
                                onChanged: (v) => setState(() { _marcaEntrega = v; _pipetaEntregaId = null; }),
                              )),
                              const SizedBox(width: 8),
                              Expanded(flex: 3, child: DropdownButtonFormField<int>(
                                initialValue: _pipetaEntregaId, isExpanded: true, decoration: const InputDecoration(labelText: 'Referencia'),
                                items: _getPipetasPorMarca(_marcaEntrega).map((p) => DropdownMenuItem<int>(value: p['tipo_pipeta_id'], child: Text("${p['codigo']} (Stk: ${p['cantidad_llenos']})", style: const TextStyle(fontSize: 12)))).toList(),
                                onChanged: _marcaEntrega == null ? null : (v) => setState(() => _pipetaEntregaId = v),
                              )),
                              const SizedBox(width: 8),
                              Expanded(flex: 2, child: DropdownButtonFormField<int>(
                                initialValue: _cantidadEntrega, isExpanded: true, decoration: const InputDecoration(labelText: 'Cant.'),
                                items: List.generate(20, (i) => i + 1).map((n) => DropdownMenuItem(value: n, child: Text('$n'))).toList(),
                                onChanged: (v) => setState(() => _cantidadEntrega = v!),
                              )),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // RECIBIR
                  Card(
                    elevation: 2, color: Colors.blue.shade50,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: Colors.blue.shade300)),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.arrow_downward, color: Colors.blue.shade800),
                              const SizedBox(width: 8),
                              Text('RECIBIR EN ORIGEN (Vacíos)', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue.shade800, fontSize: 13)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(flex: 3, child: DropdownButtonFormField<String>(
                                initialValue: _marcaRecibe, isExpanded: true, decoration: const InputDecoration(labelText: 'Marca'),
                                items: _marcasDisponibles.map((m) => DropdownMenuItem(value: m, child: Text(m, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)))).toList(),
                                onChanged: (v) => setState(() { _marcaRecibe = v; _pipetaRecibeId = null; }),
                              )),
                              const SizedBox(width: 8),
                              Expanded(flex: 3, child: DropdownButtonFormField<int>(
                                initialValue: _pipetaRecibeId, isExpanded: true, decoration: const InputDecoration(labelText: 'Referencia'),
                                items: _getPipetasPorMarca(_marcaRecibe).map((p) => DropdownMenuItem<int>(value: p['tipo_pipeta_id'], child: Text("${p['codigo']} (Stk: ${p['cantidad_vacios']})", style: const TextStyle(fontSize: 12)))).toList(),
                                onChanged: _marcaRecibe == null ? null : (v) => setState(() => _pipetaRecibeId = v),
                              )),
                              const SizedBox(width: 8),
                              Expanded(flex: 2, child: DropdownButtonFormField<int>(
                                initialValue: _cantidadRecibe, isExpanded: true, decoration: const InputDecoration(labelText: 'Cant.'),
                                items: List.generate(20, (i) => i).map((n) => DropdownMenuItem(value: n, child: Text('$n'))).toList(),
                                onChanged: (v) => setState(() => _cantidadRecibe = v!),
                              )),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: _procesarTraslado,
                    icon: const Icon(Icons.local_shipping),
                    label: const Text('PROCESAR TRASLADO'),
                    style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 55), backgroundColor: Colors.orange, foregroundColor: Colors.white, textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
    );
  }
}