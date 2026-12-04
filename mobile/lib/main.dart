import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:convert';
import 'dart:async';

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
        Uri.parse('http://127.0.0.1:8000/api/v1/login'),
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
      } else { throw Exception('Usuario o contraseña incorrectos'); }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: ${e.toString()}'), backgroundColor: Colors.red));
    } finally { if (mounted) setState(() => _isLoading = false); }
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
// PANTALLA PRINCIPAL (DASHBOARD CON MENÚ)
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

  @override
  void initState() {
    super.initState();
    _cargarDatos();
  }

  Future<void> _cargarDatos() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _rol = prefs.getString('rol') ?? 'OPERARIO';
      _nombre = prefs.getString('nombre') ?? 'Usuario';
      _isLoading = false;
    });
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const LoginScreen()));
  }

  // Genera las tarjetas del menú según el rol
  List<Widget> _buildMenuItems() {
    List<Widget> items = [];

    // Todos ven Movimientos y Tablero
    items.add(_menuCard('Registrar Movimiento', Icons.swap_horiz, Colors.orange, const MovimientoScreen()));
    items.add(_menuCard('Tablero de Inventario', Icons.dashboard, Colors.blue, const InventarioTableroScreen()));

    // Solo Admin ve Ventas, Clientes, Finanzas y Ajustes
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
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => screen)),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              colors: [color.withValues(alpha: 0.8), color],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 40, color: Colors.white), // Icono un poco más pequeño
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold), // Letra un poco más pequeña
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    // Si es mensajero, lo mandamos directo a su pantalla sin menú
    if (_rol == 'MENSAJERO') {
      return const MensajeroScreen();
    }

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
            const SizedBox(height: 24),
            
            // AQUÍ ESTÁ LA MAGIA: GridView responsivo
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220, // Evita que las tarjetas sean gigantes
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 1.1, // Ajusta la proporción alto/ancho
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
// PANTALLA 1: MOVIMIENTOS (VENTAS Y TRASLADOS)
// ==========================================
class MovimientoScreen extends StatefulWidget {
  const MovimientoScreen({super.key});
  @override
  State<MovimientoScreen> createState() => _MovimientoScreenState();
}

class _MovimientoScreenState extends State<MovimientoScreen> {
  List<dynamic> _ubicaciones = [];
  List<dynamic> _clientes = [];
  List<dynamic> _mensajeros = [];
  List<dynamic> _inventario = [];
  bool _isLoading = false;
  String _token = '';
  
  String _tipoMovimiento = "CLIENTE";

  int? _ubicacionOrigenId;
  int? _ubicacionDestinoId;
  
  // Cambiamos a guardar el objeto completo del cliente
  Map<String, dynamic>? _clienteSeleccionado; 
  
  int? _mensajeroSeleccionadoId;
  String _tipoPago = "EFECTIVO";
  bool _esVentaCilindro = false;

  String? _marcaEntrega;
  int? _pipetaEntregaId;
  int _cantidadEntrega = 1;

  String? _marcaRecibe;
  int? _pipetaRecibeId;
  int _cantidadRecibe = 1;

  final _precioController = TextEditingController(text: "50000");
  XFile? _fotoComprobante;
  XFile? _fotoEntrega;
  final ImagePicker _picker = ImagePicker();

  Future<void> _cargarMensajeros() async {
    try {
      final mensRes = await http.get(Uri.parse('http://127.0.0.1:8000/api/v1/usuarios/mensajeros'), headers: {"Authorization": "Bearer $_token"});
      if (mensRes.statusCode == 200) setState(() => _mensajeros = jsonDecode(mensRes.body));
    } catch (e) { debugPrint('Error mensajeros: $e'); }
  }

  @override
  void initState() {
    super.initState();
    _initData();
    _precioController.addListener(() => setState(() {}));
  }

  Future<void> _initData() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('token') ?? '';

    try {
      final cliRes = await http.get(Uri.parse('http://127.0.0.1:8000/api/v1/clientes'), headers: {"Authorization": "Bearer $_token"});
      if (cliRes.statusCode == 200) _clientes = jsonDecode(cliRes.body);
    } catch (e) { debugPrint('Error clientes: $e'); }

    await _cargarMensajeros(); 
    await _cargarUbicaciones();
  }

  Future<void> _cargarUbicaciones() async {
    try {
      final response = await http.get(Uri.parse('http://127.0.0.1:8000/api/v1/ubicaciones'), headers: {"Authorization": "Bearer $_token"});
      if (response.statusCode == 200) {
        setState(() {
          _ubicaciones = jsonDecode(response.body);
          if (_ubicaciones.isNotEmpty) {
            _ubicacionOrigenId = _ubicaciones[0]['id'];
            if (_ubicaciones.length > 1) _ubicacionDestinoId = _ubicaciones[1]['id'];
          }
        });
        await _cargarInventario();
      }
    } catch (e) { debugPrint('Error ubicaciones: $e'); }
  }

  Future<void> _cargarInventario() async {
    if (_ubicacionOrigenId == null) return;
    setState(() => _isLoading = true);
    try {
      final response = await http.get(Uri.parse('http://127.0.0.1:8000/api/v1/inventario/$_ubicacionOrigenId'), headers: {"Authorization": "Bearer $_token"});
      if (response.statusCode == 200) {
        setState(() {
          _inventario = jsonDecode(response.body);
          _marcaEntrega = null; _pipetaEntregaId = null; _cantidadEntrega = 1;
          _marcaRecibe = null; _pipetaRecibeId = null; _cantidadRecibe = 1;
        });
      }
    } catch (e) { debugPrint('Error inventario: $e'); } finally { setState(() => _isLoading = false); }
  }

  Future<void> _seleccionarFoto(String tipo) async {
    final XFile? image = await _picker.pickImage(source: ImageSource.gallery);
    if (image != null) {
      setState(() {
        if (tipo == 'comprobante') { _fotoComprobante = image; } else { _fotoEntrega = image; }
      });
    }
  }

  double get _totalVenta {
    double precio = double.tryParse(_precioController.text) ?? 0;
    return precio * _cantidadEntrega;
  }

  // --- NUEVO: BUSCADOR DE CLIENTES POR NOMBRE O CELULAR ---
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
                    onChanged: (val) => setModalState(() => busqueda = val),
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

  // --- NUEVO: VER HISTORIAL DEL CLIENTE ---
  Future<void> _verHistorialCliente() async {
    if (_clienteSeleccionado == null) return;
    
    showDialog(
      context: context,
      builder: (context) => const Center(child: CircularProgressIndicator()),
      barrierDismissible: false,
    );

    try {
      final res = await http.get(
        Uri.parse('http://127.0.0.1:8000/api/v1/clientes/${_clienteSeleccionado!['id']}/historial'),
        headers: {"Authorization": "Bearer $_token"},
      );
      
      if (!mounted) return;
      Navigator.pop(context); // Cierra el cargando

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final ventas = data['historial_ventas'] as List;
        
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(data['cliente']),
            content: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Deuda actual: \$${data['saldo_cartera']}', style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 16)),
                  const Divider(),
                  const Text('Últimas compras:', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  if (ventas.isEmpty)
                    const Text('Este cliente no tiene compras registradas.')
                  else
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: ventas.length,
                        itemBuilder: (ctx, i) {
                          final v = ventas[i];
                          return ListTile(
                            dense: true,
                            title: Text('${v['fecha']} - ${v['cantidad']}x ${v['pipeta']}'),
                            subtitle: Text('Pago: ${v['tipo_pago']} | Estado: ${v['estado_entrega']}'),
                            trailing: Text('\$${v['total']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar'))],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error al cargar historial: $e'), backgroundColor: Colors.red));
      }
    }
  }

  Future<void> _procesarMovimiento() async {
    if (_tipoMovimiento == "CLIENTE" && _clienteSeleccionado == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Debes buscar y seleccionar un cliente'), backgroundColor: Colors.red));
      return;
    }
    if (_pipetaEntregaId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Debes seleccionar el cilindro a entregar'), backgroundColor: Colors.red));
      return;
    }
    if (_tipoMovimiento == "TRASLADO" && _ubicacionDestinoId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Debes seleccionar el destino del traslado'), backgroundColor: Colors.red));
      return;
    }

    setState(() { _isLoading = true; });

    try {
      http.Response response;

      if (_tipoMovimiento == "CLIENTE") {
        var request = http.MultipartRequest('POST', Uri.parse('http://127.0.0.1:8000/api/v1/movimientos/cliente'));
        request.headers['Authorization'] = 'Bearer $_token';
        request.fields['ubicacion_origen_id'] = _ubicacionOrigenId.toString();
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
        if (_mensajeroSeleccionadoId != null) request.fields['mensajero_id'] = _mensajeroSeleccionadoId.toString();

        if (_fotoComprobante != null) {
          final bytes = await _fotoComprobante!.readAsBytes();
          request.files.add(http.MultipartFile.fromBytes('foto_comprobante', bytes, filename: _fotoComprobante!.name));
        }
        if (_fotoEntrega != null) {
          final bytes = await _fotoEntrega!.readAsBytes();
          request.files.add(http.MultipartFile.fromBytes('foto_entrega', bytes, filename: _fotoEntrega!.name));
        }
        var streamedResponse = await request.send();
        response = await http.Response.fromStream(streamedResponse);

      } else {
        List<Map<String, dynamic>> detalles = [];
        if (_pipetaEntregaId != null && _cantidadEntrega > 0) {
          detalles.add({"tipo_pipeta_id": _pipetaEntregaId, "llenos_entregados": _cantidadEntrega, "vacios_recibidos": 0});
        }
        if (_pipetaRecibeId != null && _cantidadRecibe > 0) {
          detalles.add({"tipo_pipeta_id": _pipetaRecibeId, "llenos_entregados": 0, "vacios_recibidos": _cantidadRecibe});
        }

        response = await http.post(
          Uri.parse('http://127.0.0.1:8000/api/v1/movimientos/traslado'),
          headers: {"Content-Type": "application/json", "Authorization": "Bearer $_token"},
          body: jsonEncode({
            "ubicacion_origen_id": _ubicacionOrigenId,
            "ubicacion_destino_id": _ubicacionDestinoId,
            "detalles": detalles
          })
        );
      }

      if (response.statusCode == 200) {
        final res = jsonDecode(response.body);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res['mensaje']), backgroundColor: Colors.green));
        await _cargarInventario();
        await _cargarMensajeros();
        setState(() { 
          _fotoComprobante = null; 
          _fotoEntrega = null; 
          _esVentaCilindro = false; 
          _mensajeroSeleccionadoId = null; 
          _clienteSeleccionado = null; // Limpiar cliente
        });
      } else {
        final body = jsonDecode(response.body);
        throw Exception(body['detail'] ?? 'Error al procesar');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: ${e.toString()}'), backgroundColor: Colors.red));
    } finally { setState(() { _isLoading = false; }); }
  }

  // Helpers para los dropdowns (sin cambios)
  Widget _buildMarcaDropdown({required String? value, required ValueChanged<String?> onChanged}) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Marca'),
      items: _marcasDisponibles.map((m) => DropdownMenuItem(value: m, child: Text(m, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)))).toList(),
      onChanged: onChanged,
    );
  }

  Widget _buildReferenciaDropdown({required String? marca, required int? value, required ValueChanged<int?> onChanged, required bool showLlenos}) {
    final pipetas = _getPipetasPorMarca(marca);
    return DropdownButtonFormField<int>(
      initialValue: value,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Referencia'),
      items: pipetas.isEmpty ? null : pipetas.map((p) {
        final stock = showLlenos ? p['cantidad_llenos'] : p['cantidad_vacios'];
        return DropdownMenuItem<int>(
          value: p['tipo_pipeta_id'],
          child: Text("${p['codigo']} (Stk: $stock)", overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
        );
      }).toList(),
      onChanged: marca == null ? null : onChanged,
    );
  }

  Widget _buildCantidadDropdown({required int value, required ValueChanged<int?> onChanged}) {
    return DropdownButtonFormField<int>(
      initialValue: value,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Cant.'),
      items: List.generate(20, (i) => i + 1).map((n) => DropdownMenuItem(value: n, child: Text('$n'))).toList(),
      onChanged: onChanged,
    );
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
      appBar: AppBar(title: const Text('Registrar Movimiento'), backgroundColor: Colors.orange, foregroundColor: Colors.white),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: "CLIENTE", label: Text('A Cliente'), icon: Icon(Icons.person)),
                      ButtonSegment(value: "TRASLADO", label: Text('Traslado'), icon: Icon(Icons.local_shipping)),
                    ],
                    selected: {_tipoMovimiento},
                    onSelectionChanged: (Set<String> newSelection) {
                      setState(() => _tipoMovimiento = newSelection.first);
                    },
                  ),
                  const SizedBox(height: 12),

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
                          
                          if (_tipoMovimiento == "TRASLADO") ...[
                            const SizedBox(height: 12),
                            DropdownButtonFormField<int>(
                              initialValue: _ubicacionDestinoId,
                              isExpanded: true,
                              decoration: const InputDecoration(labelText: 'Destino', prefixIcon: Icon(Icons.arrow_forward)),
                              items: _ubicaciones.map((u) => DropdownMenuItem<int>(value: u['id'], child: Text(u['codigo']))).toList(),
                              onChanged: (v) => setState(() => _ubicacionDestinoId = v),
                            ),
                          ],
                          
                          if (_tipoMovimiento == "CLIENTE") ...[
                            const SizedBox(height: 12),
                            
                            // NUEVO BOTÓN BUSCADOR DE CLIENTES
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

                            // TARJETA CON DIRECCIÓN E HISTORIAL (Aparece cuando se elige un cliente)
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
                                    Text('📍 ${_clienteSeleccionado!['direccion'] ?? 'Sin dirección registrada'}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.orange)),
                                    const SizedBox(height: 4),
                                    Text('📞 ${_clienteSeleccionado!['telefono'] ?? 'Sin teléfono'}', style: const TextStyle(fontSize: 13, color: Colors.grey)),
                                    const SizedBox(height: 8),
                                    // BOTÓN VER HISTORIAL
                                    SizedBox(
                                      width: double.infinity,
                                      child: OutlinedButton.icon(
                                        onPressed: _verHistorialCliente,
                                        icon: const Icon(Icons.history, size: 18),
                                        label: const Text('Ver Historial Completo'),
                                        style: OutlinedButton.styleFrom(foregroundColor: Colors.orange, side: const BorderSide(color: Colors.orange)),
                                      ),
                                    )
                                  ],
                                ),
                              ),

                            const SizedBox(height: 12),
                            DropdownButtonFormField<String>(
                              initialValue: _tipoPago,
                              isExpanded: true,
                              decoration: const InputDecoration(labelText: 'Pago', prefixIcon: Icon(Icons.payment)),
                              items: ['EFECTIVO', 'TRANSFERENCIA', 'CREDITO'].map((e) => DropdownMenuItem(value: e, child: Text(e, style: const TextStyle(fontSize: 12)))).toList(),
                              onChanged: (v) => setState(() => _tipoPago = v!),
                            ),

                            const SizedBox(height: 12),
                            DropdownButtonFormField<int>(
                              initialValue: _mensajeroSeleccionadoId,
                              isExpanded: true,
                              decoration: const InputDecoration(labelText: 'Asignar Mensajero (Solo Disponibles)', prefixIcon: Icon(Icons.delivery_dining)),
                              items: _mensajeros
                                  .where((m) => m['estado'] == 'DISPONIBLE')
                                  .map((m) => DropdownMenuItem<int>(
                                    value: m['id'], 
                                    child: Text(m['username'])
                                  )).toList(),
                              onChanged: (v) => setState(() => _mensajeroSeleccionadoId = v),
                              hint: const Text('No hay mensajeros disponibles'),
                            ),
                          ]
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // RESTO DEL CÓDIGO DE ENTREGA/RECIBO (Se mantiene igual)
                  Card(
                    elevation: 2,
                    color: Colors.green.shade50,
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
                              Text(_tipoMovimiento == "CLIENTE" ? 'ENTREGAR AL CLIENTE' : 'ENVIAR A DESTINO', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green.shade800, fontSize: 13)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Expanded(flex: 3, child: _buildMarcaDropdown(value: _marcaEntrega, onChanged: (v) => setState(() { _marcaEntrega = v; _pipetaEntregaId = null; }))),
                              const SizedBox(width: 8),
                              Expanded(flex: 3, child: _buildReferenciaDropdown(marca: _marcaEntrega, value: _pipetaEntregaId, showLlenos: true, onChanged: (v) => setState(() => _pipetaEntregaId = v))),
                              const SizedBox(width: 8),
                              Expanded(flex: 2, child: _buildCantidadDropdown(value: _cantidadEntrega, onChanged: (v) => setState(() => _cantidadEntrega = v!))),
                            ],
                          ),
                          if (_tipoMovimiento == "CLIENTE") ...[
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
                                  child: Text(
                                    '\$${_totalVenta.toStringAsFixed(0)}',
                                    style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green.shade900, fontSize: 16),
                                  ),
                                ),
                              ],
                            ),
                          ]
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  Card(
                    elevation: 2,
                    color: _esVentaCilindro ? Colors.grey.shade200 : Colors.blue.shade50,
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
                                  Text(_tipoMovimiento == "CLIENTE" ? 'RECIBIR DEL CLIENTE' : 'RECIBIR EN ORIGEN', style: TextStyle(fontWeight: FontWeight.bold, color: _esVentaCilindro ? Colors.grey : Colors.blue.shade800, fontSize: 13)),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(flex: 3, child: _buildMarcaDropdown(value: _marcaRecibe, onChanged: (v) => setState(() { _marcaRecibe = v; _pipetaRecibeId = null; }))),
                                  const SizedBox(width: 8),
                                  Expanded(flex: 3, child: _buildReferenciaDropdown(marca: _marcaRecibe, value: _pipetaRecibeId, showLlenos: false, onChanged: (v) => setState(() => _pipetaRecibeId = v))),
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

                  if (_tipoMovimiento == "CLIENTE") ...[
                    const SizedBox(height: 4),
                    CheckboxListTile(
                      title: const Text('Venta de Cilindro (No recibir envase)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      value: _esVentaCilindro,
                      onChanged: (v) => setState(() => _esVentaCilindro = v!),
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _seleccionarFoto('comprobante'),
                            icon: Icon(_fotoComprobante == null ? Icons.upload_file : Icons.check_circle, color: _fotoComprobante == null ? Colors.grey : Colors.green),
                            label: Text(_fotoComprobante == null ? 'Comprobante' : 'OK', style: TextStyle(color: _fotoComprobante == null ? Colors.grey : Colors.green)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _seleccionarFoto('entrega'),
                            icon: Icon(_fotoEntrega == null ? Icons.camera_alt : Icons.check_circle, color: _fotoEntrega == null ? Colors.grey : Colors.green),
                            label: Text(_fotoEntrega == null ? 'Evidencia' : 'OK', style: TextStyle(color: _fotoEntrega == null ? Colors.grey : Colors.green)),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),

                  ElevatedButton.icon(
                    onPressed: _procesarMovimiento,
                    icon: const Icon(Icons.save),
                    label: Text(_tipoMovimiento == "CLIENTE" ? 'Procesar Venta' : 'Procesar Traslado'),
                    style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 55), backgroundColor: Colors.orange, foregroundColor: Colors.white, textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
    );
  }
}

// ==========================================
// PANTALLA 2: TABLERO
// ==========================================
class InventarioTableroScreen extends StatefulWidget {
  const InventarioTableroScreen({super.key});
  @override
  State<InventarioTableroScreen> createState() => _InventarioTableroScreenState();
}

class _InventarioTableroScreenState extends State<InventarioTableroScreen> {
  List<dynamic> _tablero = [];
  bool _isLoading = false;
  String _token = '';
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() { super.initState(); _initData(); }
  
  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _initData() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('token') ?? '';
    _cargarTablero();
  }

  Future<void> _cargarTablero() async {
    setState(() => _isLoading = true);
    try {
      final response = await http.get(Uri.parse('http://127.0.0.1:8000/api/v1/tablero'), headers: {"Authorization": "Bearer $_token"});
      if (response.statusCode == 200) setState(() => _tablero = jsonDecode(response.body));
    } catch (e) { debugPrint('Error tablero: $e'); } finally { setState(() => _isLoading = false); }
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
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _cargarTablero)],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _tablero.isEmpty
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
                                                _badgeTotal('L: $totalLlenosUbi', Colors.green),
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
                                        ? const Center(child: Text('Sin stock', style: TextStyle(color: Colors.grey)))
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
                                                            _badgeTotal('L: ${p['llenos']}', Colors.green),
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
  String _token = '';

  @override
  void initState() { super.initState(); _initData(); }

  Future<void> _initData() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('token') ?? '';
    _cargarVentas();
  }

  Future<void> _cargarVentas() async {
    setState(() => _isLoading = true);
    try {
      final response = await http.get(Uri.parse('http://127.0.0.1:8000/api/v1/ventas'), headers: {"Authorization": "Bearer $_token"});
      if (response.statusCode == 200) setState(() => _ventas = jsonDecode(response.body));
    } catch (e) { debugPrint('Error ventas: $e'); } finally { setState(() => _isLoading = false); }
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
            Image.network('http://127.0.0.1:8000$url', fit: BoxFit.contain, errorBuilder: (_, _, _) => const Padding(padding: EdgeInsets.all(20), child: Text('Error al cargar la imagen'))),
          ],
        ),
      ),
    );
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

    return ListView.builder(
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
        }

        return Card(
          elevation: 2,
          margin: const EdgeInsets.only(bottom: 10),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: borderColor, width: 1.5), // Borde de color según estado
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
                    
                    // BOTONES DE FOTOS
                    if (v['foto_comprobante'] != null)
                      IconButton(icon: const Icon(Icons.receipt, color: Colors.blue), onPressed: () => _mostrarFoto(v['foto_comprobante'], 'Comprobante'), tooltip: 'Ver Comprobante'),
                    
                    if (v['foto_entrega'] != null)
                      IconButton(icon: const Icon(Icons.camera_alt, color: Colors.green), onPressed: () => _mostrarFoto(v['foto_entrega'], 'Evidencia de Entrega'), tooltip: 'Ver Evidencia'),
                    
                    // BOTÓN NUEVO DE NOVEDAD
                    if (estado == 'NOVEDAD' && v['foto_novedad'] != null)
                      IconButton(icon: const Icon(Icons.report_problem, color: Colors.red), onPressed: () => _mostrarFoto(v['foto_novedad'], 'Motivo de Novedad'), tooltip: 'Ver Novedad'),
                  ],
                )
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
  String _token = '';

  @override
  void initState() { super.initState(); _initData(); }

  Future<void> _initData() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('token') ?? '';
    _cargarClientes();
  }

  Future<void> _cargarClientes() async {
    setState(() => _isLoading = true);
    try {
      final res = await http.get(Uri.parse('http://127.0.0.1:8000/api/v1/clientes'), headers: {"Authorization": "Bearer $_token"});
      if (res.statusCode == 200) setState(() => _clientes = jsonDecode(res.body));
    } catch (e) { debugPrint(e.toString()); } finally { setState(() => _isLoading = false); }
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
                  final body = jsonEncode({"nombre": nomController.text.trim(), "telefono": telController.text.trim(), "direccion": dirController.text.trim()});
                  http.Response res;
                  if (cliente == null) {
                    res = await http.post(Uri.parse('http://127.0.0.1:8000/api/v1/clientes'), headers: {"Content-Type": "application/json", "Authorization": "Bearer $_token"}, body: body);
                  } else {
                    res = await http.put(Uri.parse('http://127.0.0.1:8000/api/v1/clientes/${cliente['id']}'), headers: {"Content-Type": "application/json", "Authorization": "Bearer $_token"}, body: body);
                  }
                  if (res.statusCode == 200) {
                    if (!mounted) return;
                    Navigator.pop(context);
                    _cargarClientes();
                  }
                } catch (e) { debugPrint(e.toString()); }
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
      await http.delete(Uri.parse('http://127.0.0.1:8000/api/v1/clientes/$id'), headers: {"Authorization": "Bearer $_token"});
      _cargarClientes();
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
                  final res = await http.post(
                    Uri.parse('http://127.0.0.1:8000/api/v1/clientes/${cliente['id']}/abono'),
                    headers: {"Content-Type": "application/json", "Authorization": "Bearer $_token"},
                    body: jsonEncode({"monto": monto}),
                  );
                  if (res.statusCode == 200) {
                    if (!mounted) return;
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Abono registrado con éxito'), backgroundColor: Colors.green));
                    _cargarClientes();
                  }
                } catch (e) { debugPrint(e.toString()); }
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
  final bool _isLoading = false;
  String _token = '';

  @override
  void initState() { super.initState(); _initData(); }

  Future<void> _initData() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('token') ?? '';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes del Sistema'), backgroundColor: Colors.orange, foregroundColor: Colors.white),
      body: _isLoading ? const Center(child: CircularProgressIndicator()) : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ElevatedButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const CargaInicialScreen())),
            icon: const Icon(Icons.edit_note),
            label: const Text('Hacer Carga Inicial de Inventario'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.blue, foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 50)),
          ),
          const SizedBox(height: 16),
          
          ElevatedButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const GestionMensajerosScreen())),
            icon: const Icon(Icons.group),
            label: const Text('Gestionar Disponibilidad de Mensajeros'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.blueGrey, foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 50)),
          ),
          const SizedBox(height: 16),

          ElevatedButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const CrearUsuarioScreen())),
            icon: const Icon(Icons.person_add),
            label: const Text('Gestionar Usuarios y Mensajeros'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.purple, foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 50)),
          ),
          const SizedBox(height: 24),

          const Text('Configuración de Inventario', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.grey)),
          const SizedBox(height: 8),
          
          Card(
            elevation: 2,
            child: ExpansionTile(
              leading: const Icon(Icons.warehouse, color: Colors.orange),
              title: const Text('Crear Bodega / Módulo', style: TextStyle(fontWeight: FontWeight.bold)),
              children: [ _FormularioUbicacion(token: _token) ],
            ),
          ),
          const SizedBox(height: 12),
          
          Card(
            elevation: 2,
            child: ExpansionTile(
              leading: const Icon(Icons.propane_tank, color: Colors.orange),
              title: const Text('Crear Tipo de Pipeta', style: TextStyle(fontWeight: FontWeight.bold)),
              children: [ _FormularioPipeta(token: _token) ],
            ),
          ),
        ],
      ),
    );
  }
}

// --- WIDGETS DE APOYO PARA AJUSTES ---
class _FormularioUbicacion extends StatefulWidget {
  final String token;
  const _FormularioUbicacion({required this.token});
  @override
  State<_FormularioUbicacion> createState() => _FormularioUbicacionState();
}

class _FormularioUbicacionState extends State<_FormularioUbicacion> {
  final _codController = TextEditingController();
  final _nomController = TextEditingController();
  final _respController = TextEditingController();
  String _tipo = "MODULO";

  Future<void> _guardar() async {
    if (_codController.text.isEmpty) return;
    try {
      await http.post(Uri.parse('http://127.0.0.1:8000/api/v1/ubicaciones'),
        headers: {"Content-Type": "application/json", "Authorization": "Bearer ${widget.token}"},
        body: jsonEncode({"codigo": _codController.text.trim(), "nombre": _nomController.text.trim(), "tipo": _tipo, "responsable": _respController.text.trim()}));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ubicación creada'), backgroundColor: Colors.green));
      _codController.clear(); _nomController.clear(); _respController.clear();
    } catch (e) { debugPrint(e.toString()); }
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
  final String token;
  const _FormularioPipeta({required this.token});
  @override
  State<_FormularioPipeta> createState() => _FormularioPipetaState();
}

class _FormularioPipetaState extends State<_FormularioPipeta> {
  final _codController = TextEditingController();
  final _nomController = TextEditingController();

  Future<void> _guardar() async {
    if (_codController.text.isEmpty) return;
    try {
      await http.post(Uri.parse('http://127.0.0.1:8000/api/v1/tipos-pipeta'),
        headers: {"Content-Type": "application/json", "Authorization": "Bearer ${widget.token}"},
        body: jsonEncode({"codigo": _codController.text.trim(), "nombre": _nomController.text.trim()}));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Pipeta creada'), backgroundColor: Colors.green));
      _codController.clear(); _nomController.clear();
    } catch (e) { debugPrint(e.toString()); }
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
  String _token = '';

  @override
  void initState() { super.initState(); _initData(); }

  Future<void> _initData() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('token') ?? '';
    try {
      final res = await http.get(Uri.parse('http://127.0.0.1:8000/api/v1/ubicaciones'), headers: {"Authorization": "Bearer $_token"});
      if (res.statusCode == 200) setState(() => _ubicaciones = jsonDecode(res.body));
    } catch (e) { debugPrint(e.toString()); }
  }

  Future<void> _crearUsuario() async {
    if (_userController.text.isEmpty || _passController.text.isEmpty) return;
    setState(() => _isLoading = true);
    try {
      final res = await http.post(
        Uri.parse('http://127.0.0.1:8000/api/v1/usuarios'),
        headers: {"Content-Type": "application/json", "Authorization": "Bearer $_token"},
        body: jsonEncode({"username": _userController.text.trim(), "password": _passController.text.trim(), "rol": _rol, "ubicacion_id": _ubicacionId}),
      );
      if (res.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Usuario creado exitosamente'), backgroundColor: Colors.green));
        _userController.clear(); _passController.clear();
      } else {
        final body = jsonDecode(res.body);
        throw Exception(body['detail']);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: ${e.toString()}'), backgroundColor: Colors.red));
    } finally { setState(() => _isLoading = false); }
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
  String _token = '';

  @override
  void initState() { super.initState(); _initData(); }

  Future<void> _initData() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('token') ?? '';
    try {
      final res = await http.get(Uri.parse('http://127.0.0.1:8000/api/v1/usuarios/mensajeros'), headers: {"Authorization": "Bearer $_token"});
      if (res.statusCode == 200) setState(() => _mensajeros = jsonDecode(res.body));
    } catch (e) { debugPrint(e.toString()); }
  }

  Future<void> _consultarLiquidacion() async {
    if (_mensajeroSeleccionadoId == null) return;
    setState(() { _isLoading = true; _resultado = null; });
    try {
      final res = await http.get(Uri.parse('http://127.0.0.1:8000/api/v1/liquidacion/$_mensajeroSeleccionadoId'), headers: {"Authorization": "Bearer $_token"});
      if (res.statusCode == 200) {
        setState(() => _resultado = jsonDecode(res.body));
      }
    } catch (e) { debugPrint(e.toString()); } finally { setState(() => _isLoading = false); }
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
                      _buildFilaResumen('Recaudo Efectivo:', '\$${_resultado!['efectivo'].toStringAsFixed(0)}', color: Colors.green),
                      _buildFilaResumen('Transferencias:', '\$${_resultado!['transferencia'].toStringAsFixed(0)}'),
                      _buildFilaResumen('Ventas a Crédito:', '\$${_resultado!['credito'].toStringAsFixed(0)}', color: Colors.red),
                      const Divider(),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: Colors.orange.shade800, borderRadius: BorderRadius.circular(8)),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('TOTAL A ENTREGAR:', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                            Text('\$${_resultado!['total_a_liquidar'].toStringAsFixed(0)}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 20)),
                          ],
                        ),
                      )
                    ],
                  ),
                ),
              )
            ]
          ],
        ),
      ),
    );
  }

  Widget _buildFilaResumen(String label, String value, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 14)),
          Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: color ?? Colors.black87)),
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
  final _llenosController = TextEditingController();
  final _vaciosController = TextEditingController();
  bool _isLoading = false;
  String _token = '';

  @override
  void initState() { super.initState(); _initData(); }

  Future<void> _initData() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('token') ?? '';
    try {
      final ubiRes = await http.get(Uri.parse('http://127.0.0.1:8000/api/v1/ubicaciones'), headers: {"Authorization": "Bearer $_token"});
      final pipRes = await http.get(Uri.parse('http://127.0.0.1:8000/api/v1/tipos-pipeta'), headers: {"Authorization": "Bearer $_token"});
      setState(() {
        _ubicaciones = jsonDecode(ubiRes.body);
        _pipetas = jsonDecode(pipRes.body);
        if (_ubicaciones.isNotEmpty) _ubicacionSeleccionadaId = _ubicaciones[0]['id'];
        if (_pipetas.isNotEmpty) _pipetaSeleccionadaId = _pipetas[0]['id'];
      });
    } catch (e) { debugPrint('Error cargando datos: $e'); }
  }

  Future<void> _guardarAjuste() async {
    if (_ubicacionSeleccionadaId == null || _pipetaSeleccionadaId == null) return;
    setState(() => _isLoading = true);
    try {
      final res = await http.post(
        Uri.parse('http://127.0.0.1:8000/api/v1/inventario/ajuste'),
        headers: {"Content-Type": "application/json", "Authorization": "Bearer $_token"},
        body: jsonEncode({"ubicacion_id": _ubicacionSeleccionadaId, "tipo_pipeta_id": _pipetaSeleccionadaId, "cantidad_llenos": int.tryParse(_llenosController.text) ?? 0, "cantidad_vacios": int.tryParse(_vaciosController.text) ?? 0}),
      );
      if (res.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Inventario guardado con éxito'), backgroundColor: Colors.green));
        _llenosController.clear(); _vaciosController.clear();
      } else { throw Exception('Error al guardar'); }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: ${e.toString()}'), backgroundColor: Colors.red));
    } finally { setState(() => _isLoading = false); }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Carga Inicial / Ajuste'), backgroundColor: Colors.orange, foregroundColor: Colors.white),
      body: _isLoading ? const Center(child: CircularProgressIndicator()) : Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Registra el inventario físico real. Esto sobrescribirá el stock actual.', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 20),
            DropdownButtonFormField<int>(
              initialValue: _ubicacionSeleccionadaId,
              decoration: const InputDecoration(labelText: 'Ubicación / Módulo'),
              items: _ubicaciones.map((u) => DropdownMenuItem<int>(value: u['id'], child: Text("${u['codigo']} - ${u['nombre']}"))).toList(),
              onChanged: (v) => setState(() => _ubicacionSeleccionadaId = v),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<int>(
              initialValue: _pipetaSeleccionadaId,
              decoration: const InputDecoration(labelText: 'Marca y Capacidad'),
              items: _pipetas.map((p) => DropdownMenuItem<int>(value: p['id'], child: Text("${p['codigo']} - ${p['nombre']}"))).toList(),
              onChanged: (v) => setState(() => _pipetaSeleccionadaId = v),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: TextField(controller: _llenosController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Cant. Llenos'))),
                const SizedBox(width: 10),
                Expanded(child: TextField(controller: _vaciosController, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Cant. Vacíos'))),
              ],
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _guardarAjuste,
              icon: const Icon(Icons.save),
              label: const Text('Guardar Stock Físico'),
              style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50), backgroundColor: Colors.orange, foregroundColor: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================
// PANTALLA 9: VISTA DEL MENSAJERO (AUTO-ACTUALIZABLE)
// ==========================================
class MensajeroScreen extends StatefulWidget {
  const MensajeroScreen({super.key});
  @override
  State<MensajeroScreen> createState() => _MensajeroScreenState();
}

class _MensajeroScreenState extends State<MensajeroScreen> {
  List<dynamic> _pedidos = [];
  bool _isLoading = false;
  String _token = '';
  
  Timer? _timer;
  int _pedidosPreviosCount = 0;

  @override
  void initState() { 
    super.initState(); 
    _initData(); 
    
    _timer = Timer.periodic(const Duration(seconds: 15), (timer) {
      if (mounted) {
        _cargarPedidos(silencioso: true);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _initData() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('token') ?? '';
    await _cargarPedidos();
  }

  Future<void> _cargarPedidos({bool silencioso = false}) async {
    if (!silencioso) setState(() => _isLoading = true);
    
    try {
      final res = await http.get(Uri.parse('http://127.0.0.1:8000/api/v1/mensajero/pedidos'), headers: {"Authorization": "Bearer $_token"});
      if (res.statusCode == 200) {
        final nuevosPedidos = jsonDecode(res.body) as List;
        
        if (nuevosPedidos.length > _pedidosPreviosCount && _pedidosPreviosCount != 0) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('🔔 ¡Nuevo pedido asignado a tu ruta!', style: TextStyle(fontWeight: FontWeight.bold)),
                backgroundColor: Colors.orange,
                duration: Duration(seconds: 4),
              )
            );
          }
        }
        
        setState(() {
          _pedidos = nuevosPedidos;
          _pedidosPreviosCount = nuevosPedidos.length;
        });
      }
    } catch (e) {
      debugPrint(e.toString()); 
    } finally { 
      if (!silencioso) setState(() => _isLoading = false); 
    }
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const LoginScreen()));
  }

  Future<void> _marcarEntregado(int ventaId) async {
    bool? seEntrego = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('¿Se pudo entregar?'),
        content: const Text('Si no se entregó, deberás tomar una foto de la novedad (ej. local cerrado).'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No entregado', style: TextStyle(color: Colors.red)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            child: const Text('Sí, entregado'),
          ),
        ],
      ),
    );

    if (seEntrego == null) return; 

    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.camera);
    
    if (seEntrego == false && image == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Debes tomar una foto como evidencia de la novedad.'), backgroundColor: Colors.orange),
        );
      }
      return;
    }

    setState(() => _isLoading = true);
    try {
      var request = http.MultipartRequest('POST', Uri.parse('http://127.0.0.1:8000/api/v1/mensajero/entregar/$ventaId'));
      request.headers['Authorization'] = 'Bearer $_token';
      
      request.fields['se_entrego'] = seEntrego.toString(); 
      
      if (image != null) {
        final bytes = await image.readAsBytes();
        request.files.add(http.MultipartFile.fromBytes(
          'foto_entrega',
          bytes,
          filename: image.name,
        ));
      }
      var streamedResponse = await request.send();
      var response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        if (!mounted) return;
        String mensaje = seEntrego ? '¡Entrega registrada con éxito!' : 'Novedad registrada. El pedido quedará pendiente.';
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mensaje), backgroundColor: seEntrego ? Colors.green : Colors.orange));
        _cargarPedidos();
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis Entregas Pendientes'), 
        backgroundColor: Colors.orange, 
        foregroundColor: Colors.white,
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: () => _cargarPedidos()),
          IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
        ],
      ),
      body: _isLoading && _pedidos.isEmpty
          ? const Center(child: CircularProgressIndicator()) 
          : _pedidos.isEmpty 
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.check_circle_outline, size: 80, color: Colors.green.shade300),
                    const SizedBox(height: 16),
                    const Text('¡Todo al día!', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.grey)),
                    const Text('No tienes entregas pendientes por ahora.', style: TextStyle(color: Colors.grey)),
                  ],
                ),
              )
            : RefreshIndicator(
                onRefresh: () => _cargarPedidos(),
                child: ListView.builder(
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
                            Row(
                              children: [
                                const Icon(Icons.location_on, size: 16, color: Colors.red),
                                const SizedBox(width: 4),
                                Expanded(child: Text(p['direccion'], style: const TextStyle(fontSize: 14))),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Icon(Icons.phone, size: 16, color: Colors.blue),
                                const SizedBox(width: 4),
                                Text(p['telefono'], style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.blue)),
                              ],
                            ),
                            const Divider(height: 24),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Chip(
                                  label: Text('${p['cantidad']}x ${p['pipeta']}', style: const TextStyle(fontSize: 12)),
                                  backgroundColor: Colors.orange.shade100,
                                ),
                                Chip(
                                  label: Text(p['tipo_pago'], style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                                  backgroundColor: p['tipo_pago'] == 'EFECTIVO' ? Colors.green.shade100 : Colors.grey.shade300,
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            ElevatedButton.icon(
                              onPressed: () => _marcarEntregado(p['id']),
                              icon: const Icon(Icons.camera_alt),
                              label: const Text('Registrar Visita / Entrega'),
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(double.infinity, 45), 
                                backgroundColor: Colors.orange, 
                                foregroundColor: Colors.white
                              ),
                            )
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
    );
  }
}
// ==========================================
// PANTALLA 10: FINANZAS Y GASTOS
// ==========================================
class FinanzasScreen extends StatefulWidget {
  const FinanzasScreen({super.key});
  @override
  State<FinanzasScreen> createState() => _FinanzasScreenState();
}

class _FinanzasScreenState extends State<FinanzasScreen> {
  Map<String, dynamic>? _resumen;
  bool _isLoading = false;
  String _token = '';
  List<dynamic> _mensajeros = []; 
  int? _mensajeroSeleccionadoGasto; 

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('token') ?? '';
    
    try {
      final res = await http.get(Uri.parse('http://127.0.0.1:8000/api/v1/usuarios/mensajeros'), headers: {"Authorization": "Bearer $_token"});
      if (res.statusCode == 200) {
        setState(() => _mensajeros = jsonDecode(res.body));
      }
    } catch (e) {
      debugPrint('Error cargando mensajeros: $e');
    }

    _cargarFinanzas();
  }

  Future<void> _cargarFinanzas() async {
    setState(() => _isLoading = true);
    try {
      final res = await http.get(
        Uri.parse('http://127.0.0.1:8000/api/v1/finanzas'),
        headers: {"Authorization": "Bearer $_token"},
      );
      if (res.statusCode == 200) {
        setState(() => _resumen = jsonDecode(res.body));
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error ${res.statusCode}: ${res.body}'), backgroundColor: Colors.red),
          );
        }
      }
    } catch (e) {
      debugPrint('Error finanzas: $e');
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
              TextField(
                controller: descController,
                decoration: const InputDecoration(labelText: 'Descripción (Ej. Gasolina)'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: montoController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Monto', prefixText: '\$ '),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                initialValue: _mensajeroSeleccionadoGasto,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Asignar a Mensajero (Opcional)'),
                items: _mensajeros.map((m) => DropdownMenuItem<int>(
                  value: m['id'], 
                  child: Text(m['username'], overflow: TextOverflow.ellipsis)
                )).toList(),
                onChanged: (v) => setDialogState(() => _mensajeroSeleccionadoGasto = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            ElevatedButton(
              onPressed: isSaving ? null : () async {
                if (descController.text.isEmpty || montoController.text.isEmpty) return;
                setDialogState(() => isSaving = true);
                try {
                  final res = await http.post(
                    Uri.parse('http://127.0.0.1:8000/api/v1/gastos'),
                    headers: {"Content-Type": "application/json", "Authorization": "Bearer $_token"},
                    body: jsonEncode({
                      "descripcion": descController.text.trim(),
                      "monto": double.parse(montoController.text),
                      "mensajero_id": _mensajeroSeleccionadoGasto 
                    }),
                  );
                  if (res.statusCode == 200) {
                    if (!mounted) return;
                    Navigator.pop(context);
                    setState(() => _mensajeroSeleccionadoGasto = null);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gasto registrado'), backgroundColor: Colors.green));
                    _cargarFinanzas();
                  } else {
                    throw Exception(res.body);
                  }
                } catch (e) {
                  setDialogState(() => isSaving = false);
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
                }
              },
              child: isSaving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Guardar Gasto'),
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
        title: const Text('Finanzas y Gastos'),
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _cargarFinanzas)],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _resumen == null
              ? const Center(child: Text('Error al cargar datos'))
              : Column(
                  children: [
                    Container(
                      margin: const EdgeInsets.all(16),
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [Colors.blue.shade900, Colors.blue.shade700]),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(color: Colors.blue.withValues(alpha: 0.4), blurRadius: 8, offset: const Offset(0, 4))
                        ],
                      ),
                      child: Column(
                        children: [
                          const Text('BALANCE TOTAL',
                              style: TextStyle(color: Colors.white70, fontSize: 14, letterSpacing: 1.5)),
                          const SizedBox(height: 8),
                          Text('\$${_resumen!['balance'].toStringAsFixed(0)}',
                              style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold)),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              Column(
                                children: [
                                  const Text('INGRESOS',
                                      style: TextStyle(
                                          color: Colors.greenAccent, fontSize: 12, fontWeight: FontWeight.bold)),
                                  Text('\$${_resumen!['ingresos'].toStringAsFixed(0)}',
                                      style: const TextStyle(
                                          color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                                ],
                              ),
                              Container(width: 1, height: 40, color: Colors.white30),
                              Column(
                                children: [
                                  const Text('EGRESOS',
                                      style: TextStyle(
                                          color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.bold)),
                                  Text('\$${_resumen!['egresos'].toStringAsFixed(0)}',
                                      style: const TextStyle(
                                          color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                                ],
                              ),
                            ],
                          )
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Últimos Gastos',
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                          TextButton.icon(
                            onPressed: _mostrarDialogoGasto,
                            icon: const Icon(Icons.add_circle, color: Colors.orange),
                            label: const Text('Nuevo Gasto', style: TextStyle(color: Colors.orange)),
                          )
                        ],
                      ),
                    ),
                    Expanded(
                      child: (_resumen!['historial_gastos'] as List).isEmpty
                          ? const Center(
                              child: Text('No hay gastos registrados', style: TextStyle(color: Colors.grey)))
                          : ListView.builder(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              itemCount: (_resumen!['historial_gastos'] as List).length,
                              itemBuilder: (context, index) {
                                final g = _resumen!['historial_gastos'][index];
                                return Card(
                                  elevation: 1,
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor: Colors.red.shade50,
                                      child: const Icon(Icons.money_off, color: Colors.red),
                                    ),
                                    title: Text(g['descripcion'],
                                        style: const TextStyle(fontWeight: FontWeight.bold)),
                                    subtitle: Text(g['fecha'], style: const TextStyle(fontSize: 12)),
                                    trailing: Text('-\$${g['monto'].toStringAsFixed(0)}',
                                        style: const TextStyle(
                                            color: Colors.red, fontWeight: FontWeight.bold, fontSize: 16)),
                                  ),
                                );
                              },
                            ),
                    )
                  ],
                ),
    );
  }
}
// ==========================================
// PANTALLA 11: GESTIÓN DE MENSAJEROS
// ==========================================
class GestionMensajerosScreen extends StatefulWidget {
  const GestionMensajerosScreen({super.key});
  @override
  State<GestionMensajerosScreen> createState() => _GestionMensajerosScreenState();
}

class _GestionMensajerosScreenState extends State<GestionMensajerosScreen> {
  List<dynamic> _mensajeros = [];
  bool _isLoading = false;
  String _token = '';

  @override
  void initState() { super.initState(); _initData(); }

  Future<void> _initData() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('token') ?? '';
    _cargarMensajeros();
  }

  Future<void> _cargarMensajeros() async {
    setState(() => _isLoading = true);
    try {
      final res = await http.get(Uri.parse('http://127.0.0.1:8000/api/v1/usuarios/mensajeros'), headers: {"Authorization": "Bearer $_token"});
      if (res.statusCode == 200) setState(() => _mensajeros = jsonDecode(res.body));
    } catch (e) { debugPrint(e.toString()); } finally { setState(() => _isLoading = false); }
  }

  Future<void> _cambiarEstado(int id, String nuevoEstado) async {
    try {
      await http.put(
        Uri.parse('http://127.0.0.1:8000/api/v1/usuarios/$id/estado'),
        headers: {"Content-Type": "application/json", "Authorization": "Bearer $_token"},
        body: jsonEncode({"estado": nuevoEstado}),
      );
      _cargarMensajeros();
    } catch (e) { debugPrint(e.toString()); }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Disponibilidad Mensajeros'), backgroundColor: Colors.orange, foregroundColor: Colors.white),
      body: _isLoading ? const Center(child: CircularProgressIndicator()) : ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _mensajeros.length,
        itemBuilder: (context, index) {
          final m = _mensajeros[index];
          final estado = m['estado'] ?? 'DISPONIBLE';
          Color color = estado == 'DISPONIBLE' ? Colors.green : (estado == 'OCUPADO' ? Colors.orange : Colors.red);
          
          return Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.2),
                child: Icon(Icons.person, color: color),
              ),
              title: Text(m['username'], style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('Estado actual: $estado', style: TextStyle(color: color, fontWeight: FontWeight.bold)),
              trailing: DropdownButton<String>(
                value: estado,
                items: ['DISPONIBLE', 'OCUPADO', 'AUSENTE'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
                onChanged: (v) => _cambiarEstado(m['id'], v!),
              ),
            ),
          );
        },
      ),
    );
  }
}