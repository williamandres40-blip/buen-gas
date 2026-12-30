import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:convert';
import 'dart:async';
import 'api_config.dart';
import 'api_client.dart';
import 'widgets/photo_preview.dart';
import 'widgets/confirm_sale_modal.dart';
import 'package:flutter_localizations/flutter_localizations.dart';




void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Buen Gas',
      debugShowCheckedModeBanner: false,

 // --- NUEVO: CONFIGURACIÓN DE IDIOMA ---
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('es', 'CO'), // Español - Colombia
      ],
      locale: const Locale('es', 'CO'),
      // --------------------------------------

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
  } catch (e) {
    debugPrint('ERROR dashboard resumen: $e');
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo cargar el resumen: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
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
    items.add(_menuCard('Pedidos', Icons.swap_horiz, Colors.orange, const MovimientoScreen()));
    items.add(_menuCard('Mis Viáticos', Icons.request_quote, Colors.indigo, const MisViaticosScreen()));
    items.add(_menuCard('Tablero de Inventario', Icons.dashboard, Colors.blue, const InventarioTableroScreen()));

    if (_rol == 'ADMIN') {
      items.add(_menuCard('Historial Ventas', Icons.receipt_long, Colors.green, const HistorialVentasScreen()));
      items.add(_menuCard('Clientes', Icons.people, Colors.purple, const ClientesScreen()));
      items.add(_menuCard('Finanzas', Icons.account_balance_wallet, Colors.teal, const FinanzasScreen()));
      items.add(_menuCard('Ajustes', Icons.settings, Colors.blueGrey, const AjustesScreen()));
      items.add(_menuCard('Distribución Mayorista', Icons.local_shipping, Colors.deepOrange, const DistribucionRutasScreen()));
      items.add(_menuCard('Matriz de Precios', Icons.price_change, Colors.purple, const MatrizPreciosScreen()));
      items.add(_menuCard('Cuadres de Camión', Icons.fact_check, Colors.teal, const CuadresCamionScreen()));
      items.add(_menuCard('Gastos Empresa', Icons.business_center, Colors.red, const GastosEmpresaScreen()));
      items.add(_menuCard('Proveedores', Icons.local_shipping, Colors.brown, const ProveedoresScreen()));
      items.add(_menuCard('Compras', Icons.shopping_cart_checkout, Colors.indigo, const ComprasScreen()));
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
    if (_rol == 'BODEGUERO') return const DistribucionRutasScreen(); // <--- NUEVA LÍNEA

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
                _statCard('Ventas hoy', formatPesos(_stats!['ventas_hoy']), Colors.green, Icons.attach_money),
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


  int? _pipetaRecibeId;
  int _cantidadRecibe = 1;

  final _precioController = TextEditingController(text: "50000");
  final _cantidadRecibeController = TextEditingController(text: "1");
  final _precioCilindroController = TextEditingController(text: "0");
  final _observacionPedidoController = TextEditingController();

  List<dynamic> _pedidosPendientes = [];
  List<dynamic> _mensajeros = [];
  List<dynamic> _ubicaciones = [];

  @override
  void initState() {
    super.initState();
    _initData();
    _precioController.addListener(() => setState(() {}));
    _precioCilindroController.addListener(() => setState(() {}));
    _cantidadRecibeController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _precioController.dispose();
    super.dispose();
  }

  Future<void> _initData() async {
    try {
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
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) {
      String busqueda = "";
      List<dynamic> resultados = [];
      bool cargando = false;

      return StatefulBuilder(
        builder: (context, setModalState) {
          Future<void> buscar(String texto) async {
            if (texto.trim().isEmpty) {
              setModalState(() {
                resultados = [];
                cargando = false;
              });
              return;
            }
            setModalState(() => cargando = true);
            try {
              final res = await Api.get(
                  '/api/v1/clientes?q=${Uri.encodeComponent(texto.trim())}&limit=50'
              ) as List<dynamic>;
              if (context.mounted) {
                setModalState(() {
                  resultados = res;
                  cargando = false;
                });
              }
            } catch (e) {
              debugPrint('Error buscando clientes: $e');
              if (context.mounted) {
                setModalState(() {
                  resultados = [];
                  cargando = false;
                });
              }
            }
          }

          return Container(
            height: MediaQuery.of(context).size.height * 0.75,
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Buscar Cliente',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    IconButton(
                      icon: const Icon(Icons.add_circle, color: Colors.orange, size: 30),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _abrirDialogoCrearClienteRapido();
                      },
                      tooltip: 'Crear nuevo cliente',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  autofocus: true,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    hintText: 'Escribe el teléfono o nombre...',
                    prefixIcon: const Icon(Icons.search),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onChanged: (val) {
                    busqueda = val;
                    buscar(val);
                  },
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: cargando
                      ? const Center(child: CircularProgressIndicator())
                      : resultados.isEmpty
                          ? const Center(
                              child: Text('No se encontraron clientes. Usa el + para crearlo.'),
                            )
                          : ListView.builder(
                              itemCount: resultados.length,
                              itemBuilder: (context, index) {
                                final c = resultados[index];
                                return Card(
                                  child: ListTile(
                                    leading: const CircleAvatar(child: Icon(Icons.person)),
                                    title: Text(c['nombre'],
                                        style: const TextStyle(fontWeight: FontWeight.bold)),
                                    subtitle: Text(
                                      "📞 ${c['telefono'] ?? 'Sin teléfono'} | 📍 ${c['direccion'] ?? 'Sin dirección'}${c['barrio'] != null && c['barrio'].toString().isNotEmpty ? ' - B/ ${c['barrio']}' : ''}",
                                    ),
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

      void _abrirDialogoCrearClienteRapido() {
    final nomController = TextEditingController();
    final telController = TextEditingController();
    final dirController = TextEditingController();
    final barrioController = TextEditingController();
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Encabezado con Ícono
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: Colors.orange.shade100,
                        child: const Icon(Icons.person_add, color: Colors.orange),
                      ),
                      const SizedBox(width: 12),
                      const Text('Nuevo Cliente', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 24),
                  
                  // Campos con Íconos
                  TextField(
                    controller: nomController, 
                    decoration: const InputDecoration(
                      labelText: 'Nombre Completo', 
                      prefixIcon: Icon(Icons.person, color: Colors.grey),
                      border: OutlineInputBorder(),
                    )
                  ),
                  const SizedBox(height: 16),
                  
                  TextField(
                    controller: telController, 
                    keyboardType: TextInputType.phone, 
                    decoration: const InputDecoration(
                      labelText: 'Teléfono / Celular', 
                      prefixIcon: Icon(Icons.phone, color: Colors.grey),
                      border: OutlineInputBorder(),
                    )
                  ),
                  const SizedBox(height: 16),
                  
                  TextField(
                    controller: dirController, 
                    decoration: const InputDecoration(
                      labelText: 'Dirección (Calle/Carrera)', 
                      prefixIcon: Icon(Icons.location_on, color: Colors.grey),
                      border: OutlineInputBorder(),
                    )
                  ),
                  const SizedBox(height: 16),
                  
                  TextField(
                    controller: barrioController, 
                    decoration: const InputDecoration(
                      labelText: 'Barrio / Sector', 
                      prefixIcon: Icon(Icons.map, color: Colors.grey),
                      border: OutlineInputBorder(),
                    )
                  ),
                  const SizedBox(height: 24),
                  
                  // Botones
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context), 
                        child: const Text('Cancelar', style: TextStyle(color: Colors.grey))
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: isSaving ? null : () async {
                          if (nomController.text.isEmpty) return;
                          setDialogState(() => isSaving = true);
                          try {
                            final nuevoCliente = await Api.post('/api/v1/clientes', {
                              "nombre": nomController.text.trim(),
                              "telefono": telController.text.trim(),
                              "direccion": dirController.text.trim(),
                              "barrio": barrioController.text.trim(),
                            });
                            
                            if (!mounted) return;
                            Navigator.pop(context); 
                            
                            _initData(); 
                            setState(() => _clienteSeleccionado = nuevoCliente);
                            
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cliente creado y seleccionado'), backgroundColor: Colors.green));
                          } catch (e) {
                            setDialogState(() => isSaving = false);
                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
                          }
                        },
                        child: isSaving 
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) 
                          : const Text('Guardar y Seleccionar', style: TextStyle(fontWeight: FontWeight.bold)),
                      )
                    ],
                  )
                ],
              ),
            ),
          ),
        ),
      ),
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
      request.fields['cantidad_recibe'] = _esVentaCilindro ? "0" : _cantidadRecibeController.text;
      request.fields['precio_unitario'] = _precioController.text;
      request.fields['observacion_pedido'] = _observacionPedidoController.text.trim();
      request.fields['es_venta_cilindro'] = _esVentaCilindro.toString();

      if (_esVentaCilindro) {
  request.fields['precio_cilindro'] = _precioCilindroController.text;
}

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
          _esVentaCilindro = false;
          _clienteSeleccionado = null;
          _precioCilindroController.text = "0";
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

    Future<int> _obtenerStockBodega(int ubicacionId, int? tipoPipetaId) async {
    if (tipoPipetaId == null) return 0;
    try {
      final inv = await Api.get('/api/v1/inventario/$ubicacionId') as List<dynamic>;
      for (var item in inv) {
        if (item['tipo_pipeta_id'] == tipoPipetaId) {
          return (item['cantidad_llenos'] as num).toInt();
        }
      }
      return 0;
    } catch (e) {
      debugPrint('Error stock: $e');
      return 0;
    }
  }

      void _abrirDialogoDespacho(dynamic pedido) {
    int? mensajeroId;
    int stockActual = -1; 
    bool verificandoStock = false;
    
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    backgroundColor: Colors.blue.shade100,
                    radius: 30,
                    child: Icon(Icons.local_shipping, color: Colors.blue.shade800, size: 30),
                  ),
                  const SizedBox(height: 16),
                  Text('Despachar Pedido #${pedido['id']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: Colors.grey.shade50, borderRadius: BorderRadius.circular(8)),
                    child: Column(
                      children: [
                        Row(children: [const Icon(Icons.person, size: 16, color: Colors.grey), const SizedBox(width: 8), Expanded(child: Text(pedido['cliente'], style: const TextStyle(fontWeight: FontWeight.bold)))]),
                        const SizedBox(height: 8),
                        Row(children: [const Icon(Icons.propane_tank, size: 16, color: Colors.grey), const SizedBox(width: 8), Text('${pedido['cantidad']}x ${pedido['pipeta']}')]),
                        const SizedBox(height: 8),
                        Row(children: [const Icon(Icons.payments, size: 16, color: Colors.grey), const SizedBox(width: 8), Text('\$${pedido['total'].toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green))]),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  
                  DropdownButtonFormField<int>(
                    decoration: InputDecoration(
                      labelText: 'Asignar Mensajero',
                      prefixIcon: const Icon(Icons.delivery_dining),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    items: _mensajeros.where((m) => m['estado'] == 'DISPONIBLE').map((m) {
                      final bodega = _ubicaciones.firstWhere((u) => u['id'] == m['ubicacion_id'], orElse: () => {'codigo': 'SIN BODEGA'});
                      return DropdownMenuItem<int>(
                        value: m['id'], 
                        child: Text('${m['username']} (Bodega: ${bodega['codigo']})', style: const TextStyle(fontSize: 13))
                      );
                    }).toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      setDialogState(() { 
                        mensajeroId = v; 
                        verificandoStock = true;
                      });
                      
                      final m = _mensajeros.firstWhere((m) => m['id'] == v);
                      final ubiId = m['ubicacion_id'];
                      final pipetaId = pedido['tipo_pipeta_id'];

                      if (ubiId == null || pipetaId == null) {
                        setDialogState(() {
                          stockActual = 0;
                          verificandoStock = false;
                        });
                        return;
                      }

                      _obtenerStockBodega(ubiId, pipetaId).then((stock) {
                        if (context.mounted) {
                          setDialogState(() {
                            stockActual = stock;
                            verificandoStock = false;
                          });
                        }
                      });
                    },
                  ),
                  
                  if (verificandoStock)
                    const Padding(
                      padding: EdgeInsets.all(16.0),
                      child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                    )
                  else if (mensajeroId != null && stockActual != -1) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: stockActual >= pedido['cantidad'] ? Colors.green.shade50 : Colors.red.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: stockActual >= pedido['cantidad'] ? Colors.green.shade300 : Colors.red.shade300),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            stockActual >= pedido['cantidad'] ? Icons.check_circle : Icons.warning_amber_rounded,
                            color: stockActual >= pedido['cantidad'] ? Colors.green : Colors.red,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              stockActual >= pedido['cantidad'] 
                                ? 'Stock suficiente en bodega ($stockActual disponibles).'
                                : '¡No hay stock suficiente! La bodega solo tiene $stockActual cilindro(s).',
                              style: TextStyle(
                                color: stockActual >= pedido['cantidad'] ? Colors.green.shade800 : Colors.red.shade800,
                                fontWeight: FontWeight.bold,
                                fontSize: 12
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 24),
                  
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancelar', style: TextStyle(color: Colors.grey)),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: (mensajeroId == null || verificandoStock || stockActual < pedido['cantidad']) 
                            ? null 
                            : () async {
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
                          child: const Text('Despachar', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  )
                ],
              ),
            ),
          );
        }
      ),
    );
  }

    Future<void> _actualizarPrecioPorPipeta(int? pipetaId) async {
    if (pipetaId == null) return;
    try {
      final res = await Api.get('/api/v1/precios/pipeta/$pipetaId?tipo_venta=cliente') as Map<String, dynamic>;
      final precio = res['precio'];
      if (precio != null && mounted) {
        setState(() {
          _precioController.text = (precio as num).toStringAsFixed(0);
        });
      }
    } catch (e) {
      debugPrint('Error precio matriz: $e');
    }
  }

  double get _totalVenta {
  double precio = double.tryParse(_precioController.text) ?? 0;
  double precioCilindro = double.tryParse(_precioCilindroController.text) ?? 0;
  return (precio * _cantidadEntrega) + precioCilindro;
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
          title: const Text('Pedidos'),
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
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.orange.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.orange.shade200),
                      ),
                      child: Row(
                        children: [
                          // Dirección + Barrio
                          Expanded(
                            child: Row(
                              children: [
                                const Icon(Icons.location_on, size: 16, color: Colors.orange),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    // AQUÍ UNIMOS LA DIRECCIÓN Y EL BARRIO
                                    '${_clienteSeleccionado!['direccion'] ?? 'Sin dirección'}${_clienteSeleccionado!['barrio'] != null && _clienteSeleccionado!['barrio'].toString().isNotEmpty ? ' - B/ ${_clienteSeleccionado!['barrio']}' : ''}', 
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.orange),
                                    overflow: TextOverflow.ellipsis, 
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          // Teléfono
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
  initialValue: _tipoPago == 'TRANSFERENCIA' ? 'EFECTIVO' : _tipoPago,
  isExpanded: true,
  decoration: const InputDecoration(labelText: 'Pago', prefixIcon: Icon(Icons.payment)),
  items: ['EFECTIVO', 'CREDITO'].map((e) => DropdownMenuItem(value: e, child: Text(e, style: const TextStyle(fontSize: 12)))).toList(),
  onChanged: (v) => setState(() => _tipoPago = v!),
),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),


          Card(
            elevation: 1,
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: _observacionPedidoController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Referencia / observación para el mensajero',
                  prefixIcon: Icon(Icons.note_alt),
                  border: OutlineInputBorder(),
                ),
              ),
            ),
          ),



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
                      Expanded(
  flex: 3,
  child: _buildReferenciaDropdown(
    marca: _marcaEntrega,
    value: _pipetaEntregaId,
    onChanged: (v) {
      setState(() => _pipetaEntregaId = v);
      _actualizarPrecioPorPipeta(v);
    },
  ),
),
                      const SizedBox(width: 8),
                      Expanded(flex: 2, child: _buildCantidadDropdown(value: _cantidadEntrega, onChanged: (v) => setState(() => _cantidadEntrega = v!))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  
                  // --- INICIO DEL CAMBIO ---
                  Column(
                    children: [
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
                      ),
                      
                      // NUEVO CAMPO CONDICIONAL (Envase faltante)
                                            if (_cantidadEntrega > _cantidadRecibe && !_esVentaCilindro)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: TextField(
                            controller: _precioCilindroController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'Cobro por envase faltante (${_cantidadEntrega - _cantidadRecibe})',
                              prefixText: '\$ ',
                              border: const OutlineInputBorder(),
                              helperText: 'El cliente no devolvió ${_cantidadEntrega - _cantidadRecibe} envase(s).',
                            ),
                          ),
                        ),

                      if (_esVentaCilindro)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: TextField(
                            controller: _precioCilindroController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Precio del cilindro',
                              prefixText: '\$ ',
                              border: OutlineInputBorder(),
                              helperText: 'Se suma al valor de la pipeta en la venta de cilindro',
                            ),
                          ),
                        ),
                    ],
                  ),
                  // --- FIN DEL CAMBIO ---
                ],
              ),
            ),
          ),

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
                      Expanded(
                        child: Text(
                          'SE RECIBE VACÍO',
                          style: TextStyle(fontWeight: FontWeight.bold, color: _esVentaCilindro ? Colors.grey : Colors.blue.shade800),
                        ),
                      ),
                      SizedBox(
                        width: 80,
                        child: TextField(
                          controller: _cantidadRecibeController,
                          enabled: !_esVentaCilindro,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          decoration: const InputDecoration(
                            labelText: 'Cant.',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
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
  String _token = '';
  DateTimeRange? _rangoFechas;

    @override
  void initState() {
    super.initState();
    _cargarVentas();
  }

  Future<void> _initData() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('token') ?? '';
    _cargarVentas();
  }

  Future<void> _cargarVentas() async {
    setState(() => _isLoading = true);
    try {
      String url = '/api/v1/ventas';
      if (_rangoFechas != null) {
        final desde = _rangoFechas!.start.toIso8601String().split('T')[0];
        final hasta = _rangoFechas!.end.add(const Duration(days: 1)).toIso8601String().split('T')[0];
        url += '?desde=$desde&hasta=$hasta';
      }
      _ventas = await Api.get(url) as List<dynamic>;
      setState(() {});
    } catch (e) { 
      debugPrint('Error ventas: $e'); 
    } finally { 
      setState(() => _isLoading = false); 
    }
  }

  Future<void> _seleccionarFechas() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
      initialDateRange: _rangoFechas,
      builder: (context, child) {
        return Theme(
          data: ThemeData.light().copyWith(
            colorScheme: const ColorScheme.light(primary: Colors.orange),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _rangoFechas = picked);
      _cargarVentas();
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
    String? motivoSeleccionado;
    final motivos = [
      'Cliente canceló el pedido',
      'Dirección errada o no existe',
      'Cliente no se encontraba en el lugar',
      'Producto no disponible / falta stock',
      'Error del operario al digitar',
      'Otro motivo'
    ];

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('¿Anular Venta?'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Esta acción devolverá el inventario a la bodega y cancelará la deuda si era a crédito.'),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                decoration: const InputDecoration(labelText: 'Motivo de la anulación'),
                items: motivos.map((m) => DropdownMenuItem(value: m, child: Text(m, style: const TextStyle(fontSize: 13)))).toList(),
                onChanged: (v) => setDialogState(() => motivoSeleccionado = v),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: motivoSeleccionado == null ? null : () => Navigator.pop(ctx, true), 
              child: const Text('Sí, Anular', style: TextStyle(color: Colors.white))
            ),
          ],
        ),
      ),
    );

    if (confirm != true) return;

    try {
      await Api.post('/api/v1/ventas/$ventaId/anular', {"motivo": motivoSeleccionado});
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Venta anulada con éxito'), backgroundColor: Colors.green));
      _cargarVentas();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    }
  }

  Future<void> _reasignarVenta(int ventaId) async {
    List<dynamic> mensajeros = [];
    try {
      final res = await Api.get('/api/v1/usuarios/mensajeros');
      mensajeros = (res as List<dynamic>).where((m) => m['estado'] == 'DISPONIBLE').toList();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error al buscar mensajeros: $e'), backgroundColor: Colors.red));
      return;
    }

    if (mensajeros.isEmpty) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No hay mensajeros disponibles en este momento'), backgroundColor: Colors.orange));
      return;
    }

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
      if (filtroEstado == 'VACIO_NOVEDAD') return estado == 'NOVEDAD_VACIO';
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

          if (estado == 'NOVEDAD_VACIO') {
            borderColor = Colors.deepOrange.shade400;
            badgeColor = Colors.deepOrange;
            badgeText = ' VACÍO NO RECIBIDO';
            badgeIcon = Icons.warning_amber_rounded;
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
                  
                  if (estado == 'ANULADA' && v['motivo_anulacion'] != null) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(4)),
                      child: Text('Motivo: ${v['motivo_anulacion']}', style: const TextStyle(color: Colors.red, fontSize: 11, fontWeight: FontWeight.bold)),
                    ),
                  ],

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
                      
                      if (estado == 'PENDIENTE' || estado == 'NOVEDAD')
                        IconButton(icon: const Icon(Icons.cancel, color: Colors.red), onPressed: () => _anularVenta(v['id']), tooltip: 'Anular Venta'),
                        
                      if (estado == 'NOVEDAD')
                        IconButton(icon: const Icon(Icons.person_add, color: Colors.orange), onPressed: () => _reasignarVenta(v['id']), tooltip: 'Reasignar Mensajero'),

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
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Historial de Ventas'), 
          backgroundColor: Colors.orange, 
          foregroundColor: Colors.white,
          actions: [
            if (_rangoFechas != null)
              IconButton(
                icon: const Icon(Icons.clear), 
                onPressed: () { setState(() => _rangoFechas = null); _cargarVentas(); }, 
                tooltip: 'Quitar Filtro'
              ),
            IconButton(
              icon: const Icon(Icons.date_range), 
              onPressed: _seleccionarFechas, 
              tooltip: 'Filtrar por Fechas'
            ),
            IconButton(icon: const Icon(Icons.refresh), onPressed: _cargarVentas),
          ],
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(text: 'En Ruta', icon: Icon(Icons.local_shipping)),
              Tab(text: 'Entregadas', icon: Icon(Icons.check_circle)),
              Tab(text: 'Vacío no recibido', icon: Icon(Icons.propane_tank)),
              Tab(text: 'Novedades', icon: Icon(Icons.warning_amber_rounded)),
            ],
          ),
        ),
        body: Column(
          children: [
            if (_rangoFechas != null)
              Container(
                padding: const EdgeInsets.all(8),
                color: Colors.orange.shade50,
                width: double.infinity,
                child: Text(
                  'Mostrando del ${_rangoFechas!.start.day}/${_rangoFechas!.start.month}/${_rangoFechas!.start.year} al ${_rangoFechas!.end.day}/${_rangoFechas!.end.month}/${_rangoFechas!.end.year}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold),
                ),
              ),
            Expanded(
              child: _isLoading 
                ? const Center(child: CircularProgressIndicator()) 
                : TabBarView(
                    children: [
                      _buildListaVentas('EN_RUTA'),
                      _buildListaVentas('ENTREGADA'),
                      _buildListaVentas('VACIO_NOVEDAD'),
                      _buildListaVentas('NOVEDAD'),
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
  void initState() { super.initState(); _cargarClientes(); }

  Future<void> _cargarClientes() async {
    setState(() => _isLoading = true);
    try {
      _clientes = await Api.get('/api/v1/clientes') as List<dynamic>;
      setState(() {});
    } catch (e) { debugPrint(e.toString()); } finally { setState(() => _isLoading = false); }
  }

  // --- MODAL PREMIUM: NUEVO/EDITAR CLIENTE ---
    void _mostrarDialogoCliente({dynamic cliente}) {
    final nomController = TextEditingController(text: cliente != null ? cliente['nombre'] : '');
    final telController = TextEditingController(text: cliente != null ? (cliente['telefono'] ?? '') : '');
    final dirController = TextEditingController(text: cliente != null ? (cliente['direccion'] ?? '') : '');
    final barrioController = TextEditingController(text: cliente != null ? (cliente['barrio'] ?? '') : '');
    final obsController = TextEditingController(text: cliente != null ? (cliente['observaciones'] ?? '') : '');
    
    // NUEVA VARIABLE: Detecta si el cliente ya es distribuidor
    bool esDistribuidor = cliente != null ? (cliente['es_distribuidor'] ?? false) : false;
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: Colors.orange.shade100,
                        child: Icon(cliente == null ? Icons.person_add : Icons.edit, color: Colors.orange),
                      ),
                      const SizedBox(width: 12),
                      Text(cliente == null ? 'Nuevo Cliente' : 'Editar Cliente', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  
                  TextField(
                    controller: nomController, 
                    decoration: const InputDecoration(labelText: 'Nombre Completo', prefixIcon: Icon(Icons.person, color: Colors.grey), border: OutlineInputBorder())
                  ),
                  const SizedBox(height: 12),
                  
                  TextField(
                    controller: telController, 
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Teléfono / Celular', prefixIcon: Icon(Icons.phone, color: Colors.grey), border: OutlineInputBorder())
                  ),
                  const SizedBox(height: 12),
                  
                  TextField(
                    controller: dirController, 
                    decoration: const InputDecoration(labelText: 'Dirección (Calle/Carrera)', prefixIcon: Icon(Icons.location_on, color: Colors.grey), border: OutlineInputBorder())
                  ),
                  const SizedBox(height: 12),
                  
                  TextField(
                    controller: barrioController, 
                    decoration: const InputDecoration(labelText: 'Barrio / Sector', prefixIcon: Icon(Icons.map, color: Colors.grey), border: OutlineInputBorder())
                  ),
                  
                  const SizedBox(height: 12),

                  TextField(
                    controller: obsController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Observaciones del cliente',
                      prefixIcon: Icon(Icons.notes, color: Colors.grey),
                      border: OutlineInputBorder(),
                    ),
                  ),

                  const SizedBox(height: 12),
                  
                  // AQUÍ ESTÁ EL CHULITO DE DISTRIBUIDOR
                  SwitchListTile(
                    title: const Text('Es Distribuidor Mayorista', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    subtitle: const Text('Aparecerá en el módulo de Rutas'),
                    value: esDistribuidor,
                    activeColor: Colors.orange,
                    onChanged: (v) => setDialogState(() => esDistribuidor = v),
                    contentPadding: EdgeInsets.zero,
                  ),

                  const SizedBox(height: 20),
                  
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context), 
                        child: const Text('Cancelar', style: TextStyle(color: Colors.grey))
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: isSaving ? null : () async {
                          if (nomController.text.isEmpty) return;
                          setDialogState(() => isSaving = true);
                          try {
                            final body = {
                              "nombre": nomController.text.trim(),
                              "telefono": telController.text.trim(),
                              "direccion": dirController.text.trim(),
                              "barrio": barrioController.text.trim(),
                              "es_distribuidor": esDistribuidor, // <--- ENVIAMOS EL DATO AL BACKEND
                              "observaciones": obsController.text.trim(),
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
                        child: isSaving 
                            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) 
                            : const Text('Guardar', style: TextStyle(fontWeight: FontWeight.bold)),
                      )
                    ],
                  )
                ],
              ),
            ),
          ),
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
      try { await Api.delete('/api/v1/clientes/$id'); _cargarClientes(); } catch (e) { debugPrint(e.toString()); }
    }
  }

  // --- PERFIL DEL CLIENTE Y HISTORIAL DE FIADOS ---
     void _verPerfilCliente(dynamic cliente) async {
    showDialog(context: context, barrierDismissible: false, builder: (_) => const Center(child: CircularProgressIndicator()));
    
    try {
      final data = await Api.get('/api/v1/clientes/${cliente['id']}/historial') as Map<String, dynamic>;
      if (!mounted) return;
      Navigator.pop(context); // Cierra el cargando

      final ventasFiadas = data['historial_ventas'] as List;
      
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (ctx) => Container(
          height: MediaQuery.of(context).size.height * 0.85,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(child: Text(data['cliente'], style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
                  IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                ],
              ),
              Text('📍 ${data['direccion'] ?? 'Sin dirección'} ${data['barrio'] != null && data['barrio'].toString().isNotEmpty ? '- B/ ${data['barrio']}' : ''}', style: const TextStyle(color: Colors.grey, fontSize: 13)),
              Text('📞 ${data['telefono'] ?? 'Sin teléfono'}', style: const TextStyle(color: Colors.grey, fontSize: 13)),
                           if ((data['observaciones'] ?? '').toString().trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '📝 ${data['observaciones']}',
                    style: const TextStyle(
                      color: Colors.blueGrey,
                      fontSize: 13,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              
              // Tarjeta de Deuda
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.red.shade200)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Deuda Total:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red, fontSize: 15)),
                    Text('\$${data['saldo_cartera'].toStringAsFixed(0)}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.red)),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              
              // Encabezado del Historial con botón alineado correctamente
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Historial de Ventas', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  ElevatedButton.icon(
                    onPressed: () { Navigator.pop(ctx); _mostrarDialogoAbono(cliente); },
                    icon: const Icon(Icons.attach_money, size: 16),
                    label: const Text('Abonar'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green, 
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                  )
                ],
              ),
              const Divider(),
              
              // LISTA COMPACTA CON SCROLL
              Expanded(
                child: ventasFiadas.isEmpty
                  ? const Center(child: Text('Este cliente no tiene ventas registradas.', style: TextStyle(color: Colors.grey)))
                  : ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      itemCount: ventasFiadas.length,
                      itemBuilder: (ctx, i) {
                        final v = ventasFiadas[i];
                        
                        return Column(
                          children: [
                            ListTile(
                              dense: true, 
                              visualDensity: VisualDensity.compact, 
                              contentPadding: const EdgeInsets.symmetric(horizontal: 0, vertical: 0),
                              onTap: () => _mostrarDetalleVentaCliente(v),
                              leading: const Icon(Icons.propane_tank, size: 20, color: Colors.blueGrey),
                              title: Text(
                                '${v['cantidad']}x ${v['pipeta']}', 
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)
                              ),
                              subtitle: Text(
  '${v['fecha']} | ${v['tipo_pago'] ?? 'N/A'} | ${v['estado_entrega']}',
  style: const TextStyle(fontSize: 11, color: Colors.grey),
),
                              trailing: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '\$${v['total'].toStringAsFixed(0)}', 
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.red)
                                  ),
                                  Text(
  v['estado_entrega'] ?? '',
  style: TextStyle(
    fontSize: 9,
    fontWeight: FontWeight.bold,
    color: v['estado_entrega'] == 'ENTREGADO'
        ? Colors.green
        : (v['estado_entrega'] == 'NOVEDAD_VACIO' ? Colors.deepOrange : Colors.red),
  ),
),
                                ],
                              ),
                            ),
                            const Divider(height: 1, color: Colors.black12),
                          ],
                        );
                      },
                    ),
              ),
            ],
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error al cargar perfil: $e'), backgroundColor: Colors.red));
      }
    }
  }

  void _mostrarDetalleVentaCliente(dynamic v) {
    final esRuta = v['es_venta_ruta'] == true;
    final cantRec = (v['cantidad_recibe'] ?? 0) as int;
    final pipetaRec = v['pipeta_recibe'];
    final esCilindro = v['es_venta_cilindro'] == true;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.receipt_long, color: esRuta ? Colors.orange : Colors.blue),
            const SizedBox(width: 8),
            const Expanded(
              child: Text('Detalle de la transacción', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Fecha: ${v['fecha']}', style: const TextStyle(color: Colors.grey)),
            Text(
              'Origen: ${esRuta ? 'Venta directa en ruta' : 'Pedido programado'}',
              style: TextStyle(fontWeight: FontWeight.bold, color: esRuta ? Colors.orange : Colors.blue),
            ),
            const Divider(height: 20),
            Text('Entregado: ${v['cantidad']} x ${v['pipeta']}', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            if (esCilindro)
              const Text('Venta de cilindro (no recibe envase)', style: TextStyle(color: Colors.deepOrange))
            else if (cantRec > 0)
              Text(
                'Recibió vacíos: $cantRec${pipetaRec != null ? ' x $pipetaRec' : ''}',
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
              )
            else
              const Text('No recibió envase vacío', style: TextStyle(color: Colors.grey)),
            const Divider(height: 20),
            Text('Pago: ${v['tipo_pago']}'),
            Text('Estado: ${v['estado_entrega']}'),
            const SizedBox(height: 6),
            Text(
              'Total: \$${v['total']}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cerrar')),
        ],
      ),
    );
  }


  // --- MODAL PREMIUM: ABONAR ---
  void _mostrarDialogoAbono(dynamic cliente) {
    final montoController = TextEditingController();
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(backgroundColor: Colors.green.shade100, radius: 30, child: const Icon(Icons.attach_money, color: Colors.green, size: 36)),
                const SizedBox(height: 16),
                Text('Abonar a ${cliente['nombre']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(8)),
                  child: Text('Deuda actual: \$${cliente['saldo_cartera']}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.red, fontSize: 16)),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: montoController,
                  keyboardType: TextInputType.number,
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                  decoration: const InputDecoration(prefixText: '\$ ', hintText: '0', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(child: TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar', style: TextStyle(color: Colors.grey)))),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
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
                        child: isSaving ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text('Abonar', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    )
                  ],
                )
              ],
            ),
          ),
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
              onTap: () => _verPerfilCliente(c), // <--- AQUÍ ESTÁ LA MAGIA: Ahora abre el perfil
              leading: CircleAvatar(backgroundColor: Colors.orange.shade100, child: const Icon(Icons.person, color: Colors.orange)),
              title: Text(c['nombre'], style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text("${c['direccion'] ?? 'Sin dirección'} ${c['barrio'] != null ? '- ${c['barrio']}' : ''}\nTel: ${c['telefono'] ?? 'N/A'}"),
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
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const CrearUsuarioScreen())),
            icon: const Icon(Icons.person_add),
            label: const Text('Crear Nuevo Usuario'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.purple, foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 50)),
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
          DropdownButtonFormField<String>(
  initialValue: _tipo, 
  decoration: const InputDecoration(labelText: 'Tipo'), 
  items: ['MODULO', 'BODEGA', 'CARRO'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(), // <--- AGREGAMOS 'CARRO'
  onChanged: (v) => setState(() => _tipo = v!)
),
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
                            items: ['MENSAJERO', 'OPERARIO', 'BODEGUERO', 'ADMIN'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(),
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
  int? _ubicacionId;
  List<dynamic> _inventarioCarro = [];
  List<dynamic> _clientes = [];
  List<dynamic> _pipetas = [];
  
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
      _ubicacionId = me['ubicacion_id'];
    } catch (e) {
      debugPrint('Error obteniendo perfil: $e');
    }
    
    await _cargarPedidos();
    await _cargarHistorial();
    await _cargarRecibos();
    await _cargarLiquidacion();
    await _cargarDatosCarro();
  }

  Future<void> _cargarDatosCarro() async {
    try {
      _clientes = await Api.get('/api/v1/clientes') as List<dynamic>;
      _pipetas = await Api.get('/api/v1/tipos-pipeta') as List<dynamic>;
      if (_ubicacionId != null) {
        final inv = await Api.get('/api/v1/inventario/$_ubicacionId') as List<dynamic>;
        setState(() {
          _inventarioCarro = inv.where((i) => (i['cantidad_llenos'] ?? 0) > 0 || (i['cantidad_vacios'] ?? 0) > 0).toList();
        });
      }
    } catch (e) {
      debugPrint('Error cargando datos carro: $e');
    }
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
                   ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gasto enviado. Espera aprobación del admin.'), backgroundColor: Colors.orange));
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

    Future<void> _marcarEntregado(int ventaId, {int cantidadRecibePrometida = 0, String? tipoPago}) async {
    // 1. Preguntar si se entregó
    String tipoPagoSeleccionado = (tipoPago == 'CREDITO') ? 'CREDITO' : 'EFECTIVO';

bool? seEntrego = await showDialog<bool>(
  context: context,
  builder: (context) => StatefulBuilder(
    builder: (context, setDialogState) => AlertDialog(
      title: const Text('¿Se pudo entregar?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Si no se entregó, deberás tomar una foto de la novedad.'),
          const SizedBox(height: 16),
          if (tipoPago != 'CREDITO') ...[
            const Text('Forma de pago:', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              initialValue: tipoPagoSeleccionado,
              decoration: const InputDecoration(labelText: 'Forma de pago', prefixIcon: Icon(Icons.payments)),
              items: ['EFECTIVO', 'TRANSFERENCIA'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
              onChanged: (v) => setDialogState(() => tipoPagoSeleccionado = v!),
            ),
          ] else
            const Text('Este pedido es a CRÉDITO. No se puede cambiar la forma de pago.',
                style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No entregado', style: TextStyle(color: Colors.red))),
        ElevatedButton(onPressed: () => Navigator.pop(context, true), style: ElevatedButton.styleFrom(backgroundColor: Colors.green), child: const Text('Sí, entregado')),
      ],
    ),
  ),
);
    if (seEntrego == null) return;

    // 2. Si se entregó y el pedido prometía vacíos, preguntar si los recibió
    bool recibeVacio = false;
    int? tipoPipetaRecibeId;
    int cantidadRecibeReal = 0;

    if (seEntrego && cantidadRecibePrometida > 0) {
      // Cargar lista de pipetas para el dropdown
      List<dynamic> pipetas = [];
      try {
        pipetas = await Api.get('/api/v1/tipos-pipeta') as List<dynamic>;
      } catch (e) {
        debugPrint('Error cargando pipetas: $e');
      }

      if (!mounted) return;

            final result = await showDialog<Map<String, dynamic>>(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          bool recibio = false;
          int? pipetaId;
          final cantController = TextEditingController(text: cantidadRecibePrometida.toString());

          return StatefulBuilder(
            builder: (context, setDialogState) {
              return Dialog(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                elevation: 8,
                child: SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Cabecera con icono
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(Icons.propane_tank, color: Colors.blue.shade700, size: 26),
                            ),
                            const SizedBox(width: 12),
                            const Expanded(
                              child: Text(
                                'Recepción de envase vacío',
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'El pedido indica que el cliente devuelve un envase. Confirma si lo recibiste.',
                          style: TextStyle(fontSize: 13, color: Colors.black54),
                        ),
                        const SizedBox(height: 16),

                        // Switch estilizado
                        Container(
                          decoration: BoxDecoration(
                            color: recibio ? Colors.green.shade50 : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: recibio ? Colors.green.shade300 : Colors.grey.shade300,
                            ),
                          ),
                          child: SwitchListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                            title: const Text(
                              'Sí, recibí el envase vacío',
                              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                            ),
                            subtitle: Text(
                              recibio ? 'Activo: completa los datos del envase' : 'Desactivado: se reportará novedad',
                              style: const TextStyle(fontSize: 12),
                            ),
                            value: recibio,
                            activeColor: Colors.green.shade600,
                            onChanged: (v) => setDialogState(() => recibio = v),
                          ),
                        ),

                        // Campos condicionales
                        if (recibio) ...[
                          const SizedBox(height: 16),
                          DropdownButtonFormField<int>(
                            decoration: InputDecoration(
                              labelText: 'Referencia del envase',
                              prefixIcon: const Icon(Icons.list_alt),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              filled: true,
                              fillColor: Colors.grey.shade50,
                            ),
                            items: pipetas.map((p) => DropdownMenuItem<int>(
                              value: p['id'],
                              child: Text('${p['codigo']} — ${p['nombre'] ?? ''}'),
                            )).toList(),
                            onChanged: (v) => setDialogState(() => pipetaId = v),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: cantController,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'Cantidad recibida',
                              prefixIcon: const Icon(Icons.numbers),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                              filled: true,
                              fillColor: Colors.grey.shade50,
                            ),
                          ),
                        ],

                        const SizedBox(height: 20),

                        // Botones
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => Navigator.pop(context),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(double.infinity, 46),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: const Text('Cancelar'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () {
                                  if (recibio && pipetaId == null) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Selecciona la referencia del envase'), backgroundColor: Colors.orange),
                                    );
                                    return;
                                  }
                                  Navigator.pop(context, {
                                    'recibio': recibio,
                                    'pipeta_id': pipetaId,
                                    'cantidad': int.tryParse(cantController.text) ?? 0,
                                  });
                                },
                                icon: const Icon(Icons.check_circle_outline, size: 20),
                                label: const Text('Confirmar'),
                                style: ElevatedButton.styleFrom(
                                  minimumSize: const Size(double.infinity, 46),
                                  backgroundColor: Colors.green.shade600,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      );

      if (result == null) return; // canceló todo

      recibeVacio = result['recibio'] == true;
      tipoPipetaRecibeId = result['pipeta_id'];
      cantidadRecibeReal = result['cantidad'] ?? 0;
    }

        // 3. Fotos obligatorias
    XFile? imageEntrega;
    XFile? imageComprobante;

    if (seEntrego == false) {
      imageEntrega = await pickImageWithChoice(context);
      if (imageEntrega == null) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Debes subir una foto como evidencia.'), backgroundColor: Colors.orange));
        return;
      }
    }

    if (seEntrego == true && tipoPagoSeleccionado == 'TRANSFERENCIA') {
      imageComprobante = await pickImageWithChoice(context);
      if (imageComprobante == null) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Debes subir la foto del comprobante de la transferencia.'), backgroundColor: Colors.orange));
        return;
      }
    }

    // 4. Enviar al backend
    setState(() => _isLoading = true);
    try {
      var request = http.MultipartRequest('POST', Uri.parse(ApiConfig.url('/api/v1/mensajero/entregar/$ventaId')));
      final prefs = await SharedPreferences.getInstance();
      request.headers['Authorization'] = 'Bearer ${prefs.getString('token') ?? ''}';
      request.fields['se_entrego'] = seEntrego.toString();
      request.fields['recibe_vacio'] = recibeVacio.toString();
      request.fields['tipo_pago'] = tipoPagoSeleccionado;
      if (tipoPipetaRecibeId != null) {
        request.fields['tipo_pipeta_recibe_id'] = tipoPipetaRecibeId.toString();
      }
      request.fields['cantidad_recibe'] = cantidadRecibeReal.toString();

           if (imageEntrega != null) {
        final bytes = await imageEntrega.readAsBytes();
        request.files.add(http.MultipartFile.fromBytes('foto_entrega', bytes, filename: imageEntrega.name));
      }
      if (imageComprobante != null) {
        final bytes = await imageComprobante.readAsBytes();
        request.files.add(http.MultipartFile.fromBytes('foto_comprobante', bytes, filename: imageComprobante.name));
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

Future<void> _actualizarPrecioVentaRuta(
    int? pipetaId,
    TextEditingController precioCtrl,
    StateSetter setDialogState,
) async {
  if (pipetaId == null) return;
  try {
    final res = await Api.get(
      '/api/v1/precios/pipeta/$pipetaId?tipo_venta=ruta',
    ) as Map<String, dynamic>;
    final precio = res['precio'];
    if (precio != null) {
      setDialogState(() {
        precioCtrl.text = (precio as num).toStringAsFixed(0);
      });
    }
  } catch (e) {
    debugPrint('Error precio ruta: $e');
  }
}

    void _mostrarDialogoVentaRuta() {
    if (_ubicacionId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('No tienes un vehículo asignado en tu perfil'),
            backgroundColor: Colors.red),
      );
      return;
    }
    if (_clientes.isEmpty || _pipetas.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Cargando datos... intenta de nuevo en un momento'),
            backgroundColor: Colors.orange),
      );
      return;
    }

    int? clienteId;
    int? pipetaEntregaId;
    int? pipetaRecibeId;
    final cantEntregaCtrl = TextEditingController(text: '1');
    final cantRecibeCtrl = TextEditingController(text: '0');
    final precioCtrl = TextEditingController(text: '50000');
    String tipoPago = 'EFECTIVO';
    bool recibioVacio = false;
    bool ventaCilindro = false;
    bool esClienteOcasional = true;
    bool isSaving = false;

    XFile? fotoComprobante;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Icon(Icons.point_of_sale, color: Colors.orange.shade700),
              const SizedBox(width: 8),
              const Text('Venta en Ruta',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Cliente ocasional / Venta de calle',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  value: esClienteOcasional,
                  activeColor: Colors.orange,
                  onChanged: (v) => setDialogState(() => esClienteOcasional = v),
                ),
                if (!esClienteOcasional)
                  DropdownButtonFormField<int>(
                    decoration: const InputDecoration(
                        labelText: 'Cliente registrado',
                        prefixIcon: Icon(Icons.person)),
                    items: _clientes
                        .map((c) => DropdownMenuItem<int>(
                            value: c['id'],
                            child: Text(c['nombre'],
                                overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: (v) => setDialogState(() => clienteId = v),
                  ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  decoration: const InputDecoration(
                      labelText: 'Pipeta a entregar',
                      prefixIcon: Icon(Icons.propane_tank)),
                  items: _pipetas
                      .map((p) => DropdownMenuItem<int>(
                          value: p['id'], child: Text(p['codigo'])))
                      .toList(),
                  onChanged: (v) {
                    setDialogState(() => pipetaEntregaId = v);
                    _actualizarPrecioVentaRuta(v, precioCtrl, setDialogState);
                  },
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: cantEntregaCtrl,
                        keyboardType: TextInputType.number,
                        decoration:
                            const InputDecoration(labelText: 'Cant. a entregar'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: precioCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: 'Precio Unit.', prefixText: '\$ '),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: tipoPago,
                  decoration: const InputDecoration(
                      labelText: 'Tipo de pago',
                      prefixIcon: Icon(Icons.payments)),
                  items: ['EFECTIVO', 'TRANSFERENCIA', 'CREDITO']
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (v) => setDialogState(() => tipoPago = v!),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('¿Recibió envase vacío?',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  value: recibioVacio,
                  activeColor: Colors.green,
                  onChanged: ventaCilindro
                      ? null
                      : (v) => setDialogState(() => recibioVacio = v),
                ),
                if (recibioVacio) ...[
                  DropdownButtonFormField<int>(
                    decoration: const InputDecoration(
                        labelText: 'Referencia del vacío'),
                    items: _pipetas
                        .map((p) => DropdownMenuItem<int>(
                            value: p['id'], child: Text(p['codigo'])))
                        .toList(),
                    onChanged: (v) => setDialogState(() => pipetaRecibeId = v),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: cantRecibeCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'Cantidad de vacíos recibida'),
                  ),
                ],
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Venta de Cilindro (No recibe envase)',
                      style: TextStyle(fontSize: 13)),
                  value: ventaCilindro,
                  onChanged: (v) => setDialogState(() {
                    ventaCilindro = v!;
                    if (ventaCilindro) {
                      recibioVacio = false;
                    }
                  }),
                ),
                if (tipoPago == 'TRANSFERENCIA') ...[
                  const SizedBox(height: 12),
                  PhotoThumb(
                    file: fotoComprobante,
                    label: 'Foto del comprobante',
                    onTap: () async {
                      final img = await pickImageWithChoice(context);
                      if (img != null) {
                        setDialogState(() => fotoComprobante = img);
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancelar')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.white),
              onPressed: isSaving
                  ? null
                  : () async {
                      if ((!esClienteOcasional && clienteId == null) ||
                          pipetaEntregaId == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(esClienteOcasional
                                ? 'Selecciona la pipeta a entregar'
                                : 'Selecciona cliente y pipeta'),
                            backgroundColor: Colors.orange,
                          ),
                        );
                        return;
                      }
                      if (recibioVacio && pipetaRecibeId == null) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                            content: Text(
                                'Selecciona qué pipeta vacía recibiste'),
                            backgroundColor: Colors.orange));
                        return;
                      }
                      if (tipoPago == 'TRANSFERENCIA' &&
                          fotoComprobante == null) {
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text('Debes subir la foto del comprobante'),
                          backgroundColor: Colors.orange,
                        ));
                        return;
                      }

                      setDialogState(() => isSaving = true);
                      try {
                        var request = http.MultipartRequest(
                            'POST',
                            Uri.parse(ApiConfig.url(
                                '/api/v1/mensajero/venta_ruta')));
                        final prefs = await SharedPreferences.getInstance();
                        request.headers['Authorization'] =
                            'Bearer ${prefs.getString('token') ?? ''}';

                        if (!esClienteOcasional && clienteId != null) {
                          request.fields['cliente_id'] = clienteId.toString();
                        }
                        request.fields['tipo_pago'] = tipoPago;
                        request.fields['tipo_pipeta_entrega_id'] =
                            pipetaEntregaId.toString();
                        request.fields['cantidad_entrega'] =
                            cantEntregaCtrl.text;
                        request.fields['precio_unitario'] = precioCtrl.text;
                        request.fields['es_venta_cilindro'] =
                            ventaCilindro.toString();
                        request.fields['cantidad_recibe'] =
                            recibioVacio ? cantRecibeCtrl.text : '0';
                        if (recibioVacio && pipetaRecibeId != null) {
                          request.fields['tipo_pipeta_recibe_id'] =
                              pipetaRecibeId.toString();
                        }

                        if (fotoComprobante != null) {
                          final bytes = await fotoComprobante!.readAsBytes();
                          request.files.add(http.MultipartFile.fromBytes(
                            'foto_comprobante',
                            bytes,
                            filename: fotoComprobante!.name,
                          ));
                        }

                        var streamedResponse = await request.send();
                        var response =
                            await http.Response.fromStream(streamedResponse);

                        if (response.statusCode == 200) {
                          if (!mounted) return;
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content:
                                      Text('¡Venta en ruta registrada!'),
                                  backgroundColor: Colors.green));
                          _cargarDatosCarro();
                          _cargarHistorial();
                          _cargarLiquidacion();
                        } else {
                          final body = jsonDecode(response.body);
                          throw Exception(
                              body['detail'] ?? 'Error al registrar venta');
                        }
                      } catch (e) {
                        setDialogState(() => isSaving = false);
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                  content: Text('Error: $e'),
                                  backgroundColor: Colors.red));
                        }
                      }
                    },
              child: isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : const Text('Registrar Venta'),
            ),
          ],
        ),
      ),
    );
  }

    Widget _buildPendientes() {
    if (_isLoading && _pedidos.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    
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
                    Expanded(
                      child: Text(
                        p['cliente'], 
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18), 
                        overflow: TextOverflow.ellipsis
                      )
                    ),
                    Text(
                      '\$${p['total'].toStringAsFixed(0)}', 
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.green)
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                
                // DIRECCIÓN + BARRIO (Sin teléfono)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.location_on, size: 16, color: Colors.red),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${p['direccion'] ?? 'Sin dirección'} ${p['barrio'] != null && p['barrio'].toString().isNotEmpty ? ' - B/ ${p['barrio']}' : ''}',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),


                if ((p['observacion_pedido'] ?? '').toString().trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.yellow.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.orange.shade200),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.sticky_note_2, size: 16, color: Colors.orange),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${p['observacion_pedido']}',
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                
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
                  onPressed: () => _marcarEntregado(
  p['id'],
  cantidadRecibePrometida: (p['cantidad_recibe'] ?? 0) as int,
  tipoPago: p['tipo_pago']?.toString(),
),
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
    );
  }

 
  Widget _buildHistorial() {
    if (_historial.isEmpty) {
      return const Center(
        child: Text('Aún no tienes historial de entregas.', style: TextStyle(color: Colors.grey)),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _historial.length,
      itemBuilder: (context, index) {
        final p = _historial[index];
        final estado = p['estado_entrega'];
        final esRuta = p['es_venta_ruta'] == true;
        final cantRec = (p['cantidad_recibe'] ?? 0) as int;

        Color badgeColor = Colors.grey;
        String badgeText = '$estado';
        if (estado == 'ENTREGADO') { badgeColor = Colors.green; badgeText = 'Entregado'; }
        if (estado == 'NOVEDAD') { badgeColor = Colors.red; badgeText = 'Novedad'; }
        if (estado == 'NOVEDAD_VACIO') { badgeColor = Colors.deepOrange; badgeText = 'Vacío no recibido'; }
        if (estado == 'ANULADA') { badgeColor = Colors.grey.shade700; badgeText = 'Anulada por Admin'; }

        return Card(
          elevation: 1,
          margin: const EdgeInsets.only(bottom: 8),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: badgeColor.withValues(alpha: 0.5)),
          ),
          child: ListTile(
            onTap: () => _mostrarDetalleVenta(p),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    p['cliente'] ?? 'Cliente',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: esRuta ? Colors.orange.shade100 : Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: esRuta ? Colors.orange : Colors.blue.shade300),
                  ),
                  child: Text(
                    esRuta ? 'EN RUTA' : 'PROGRAMADO',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: esRuta ? Colors.orange.shade900 : Colors.blue.shade800,
                    ),
                  ),
                ),
              ],
            ),
            subtitle: Text(
              '${p['fecha']} | ${p['cantidad']}x ${p['pipeta']}${cantRec > 0 ? ' | Recibió: $cantRec vacíos' : ''}',
            ),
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

  void _mostrarDetalleVenta(Map<String, dynamic> p) {
    final esRuta = p['es_venta_ruta'] == true;
    final cantRec = (p['cantidad_recibe'] ?? 0) as int;
    final pipetaRec = p['pipeta_recibe'];
    final esCilindro = p['es_venta_cilindro'] == true;
    final precioUnit = (p['precio_unitario'] ?? 0);
    final precioCil = (p['precio_cilindro'] ?? 0);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.receipt_long, color: esRuta ? Colors.orange : Colors.blue),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                p['cliente'] ?? 'Cliente',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Fecha: ${p['fecha']}', style: const TextStyle(color: Colors.grey)),
            Text(
              'Origen: ${esRuta ? 'Venta directa en ruta' : 'Pedido programado'}',
              style: TextStyle(fontWeight: FontWeight.bold, color: esRuta ? Colors.orange : Colors.blue),
            ),
            const Divider(height: 20),
                        Text('Entregado: ${p['cantidad']} x ${p['pipeta']}', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            if (esCilindro)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Cilindro nuevo: ${formatPesos(precioCil)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.deepOrange,
                  ),
                ),
              ),
            const SizedBox(height: 4),
            if (esCilindro)
              const Text('Venta de cilindro (no recibe envase)', style: TextStyle(color: Colors.deepOrange))
            else if (cantRec > 0)
              Text(
                'Recibió vacíos: $cantRec${pipetaRec != null ? ' x $pipetaRec' : ''}',
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
              )
            else
              const Text('No recibió envase vacío', style: TextStyle(color: Colors.grey)),
            const Divider(height: 20),
            Text('Pago: ${p['tipo_pago']}'),
            Text('Precio unitario: \$$precioUnit'),
            if ((precioCil as num) > 0) Text('Cobro cilindro: \$$precioCil'),
            const SizedBox(height: 6),
            Text(
              'Total: \$${p['total'].toStringAsFixed(0)}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cerrar')),
        ],
      ),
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
  
  Widget _buildMiCarro() {
    if (_ubicacionId == null) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text(
            'No tienes un vehículo asignado. Pide al admin que te asigne una ubicación (CAMION) en tu perfil.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        ElevatedButton.icon(
          onPressed: _mostrarDialogoVentaRuta,
          icon: const Icon(Icons.add_shopping_cart),
          label: const Text('REGISTRAR VENTA EN RUTA'),
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(double.infinity, 50),
            backgroundColor: Colors.orange,
            foregroundColor: Colors.white,
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Inventario en mi vehículo:',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        const SizedBox(height: 8),
        if (_inventarioCarro.isEmpty)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Center(
              child: Text(
                'No tienes inventario cargado en este momento.',
                style: TextStyle(color: Colors.grey),
              ),
            ),
          )
        else
          ..._inventarioCarro.map((inv) {
            final codigo = inv['codigo'] ?? 'N/A';
            final nombre = inv['nombre'] ?? '';
            final llenos = inv['cantidad_llenos'] ?? 0;
            final vacios = inv['cantidad_vacios'] ?? 0;
            return Card(
              elevation: 2,
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Colors.orange.shade200),
              ),
              child: ListTile(
                leading: const Icon(Icons.propane_tank, color: Colors.orange, size: 32),
                title: Text(
                  '$codigo${nombre.isNotEmpty ? ' - $nombre' : ''}',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Chip(
                      label: Text('L: $llenos', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      backgroundColor: Colors.green.shade100,
                    ),
                    const SizedBox(width: 6),
                    Chip(
                      label: Text('V: $vacios', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                      backgroundColor: Colors.blue.shade100,
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4, // Ahora son 3 pestañas
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Mi Ruta y Entregas'), 
          backgroundColor: Colors.orange, 
          foregroundColor: Colors.white,
                              actions: [
            IconButton(
              icon: const Icon(Icons.request_quote),
              tooltip: 'Mis Viáticos',
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MisViaticosScreen())),
            ),
            IconButton(
              icon: const Icon(Icons.attach_money),
              onPressed: _mostrarDialogoGasto,
              tooltip: 'Registrar Gasto',
            ),
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: _logout,
              tooltip: 'Cerrar Sesión',
            ),
          ],
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(text: 'Pendientes', icon: Icon(Icons.delivery_dining)),
              Tab(text: 'Historial', icon: Icon(Icons.history)),
              Tab(text: 'Recibos', icon: Icon(Icons.receipt)), // NUEVA PESTAÑA
              Tab(text: 'Mi Carro', icon: Icon(Icons.local_shipping)),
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
                  RefreshIndicator(
                    onRefresh: _cargarDatosCarro,
                    child: _buildMiCarro(),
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
  List<dynamic> _Adelanto = [];
  List<dynamic> _viaticosAdmin = [];
  List<dynamic> _usuariosLiquidacion = [];
  int? _mensajeroSeleccionadoGasto; 

  // Variables para Cuadre de Caja
  DateTime _fechaCuadreDesde = DateTime.now();
  DateTime _fechaCuadreHasta = DateTime.now();
  Map<String, dynamic>? _cuadreCalculado;
  final _efectivoContadoController = TextEditingController(text: "0");
  final _transferenciaContadaController = TextEditingController(text: "0");
  final _observacionCuadreController = TextEditingController();
  List<dynamic> _cuadresHistorial = [];
  bool _isLoadingCuadre = false;


// Variables para Resumen
DateTime _fechaResumenDesde = DateTime.now();
DateTime _fechaResumenHasta = DateTime.now();
String get _fechaResumenDesdeStr => "${_fechaResumenDesde.year}-${_fechaResumenDesde.month.toString().padLeft(2, '0')}-${_fechaResumenDesde.day.toString().padLeft(2, '0')}";
String get _fechaResumenHastaStr => "${_fechaResumenHasta.year}-${_fechaResumenHasta.month.toString().padLeft(2, '0')}-${_fechaResumenHasta.day.toString().padLeft(2, '0')}";


  // Variables para Liquidación
  int? _mensajeroLiquidacionId;
  Map<String, dynamic>? _resultadoLiquidacion;
  
  @override
  void initState() {
    super.initState();
    _initData();
  }

  @override
  void dispose() {
    _efectivoContadoController.dispose();
    _transferenciaContadaController.dispose();
    _observacionCuadreController.dispose();
    super.dispose();
  }


    Future<void> _initData() async {
    try {
      _mensajeros = await Api.get('/api/v1/usuarios/mensajeros') as List<dynamic>;
      _usuariosLiquidacion = await Api.get('/api/v1/usuarios') as List<dynamic>;
    } catch (e) { debugPrint('Error usuarios: $e'); }

    await _cargarFinanzas();
    await _cargarRecogidas();
    await _cargarViaticosAdmin();
          _cargarCuadreCalculado();
         _cargarHistorialCuadres();
  }

 
  Future<void> _cargarViaticosAdmin() async {
    try {
      _viaticosAdmin = await Api.get('/api/v1/viaticos/resumen') as List<dynamic>;
      setState(() {});
    } catch (e) { debugPrint('Error viaticos admin: $e'); }
  }

Future<void> _cargarFinanzas() async {
  setState(() => _isLoading = true);
  try {
    final res = await Api.get(
      '/api/v1/finanzas?desde=$_fechaResumenDesdeStr&hasta=$_fechaResumenHastaStr'
    );
    setState(() => _resumen = res as Map<String, dynamic>);
  } catch (e) {
    debugPrint('Error finanzas: $e');
  } finally {
    setState(() => _isLoading = false);
  }
}

  Future<void> _seleccionarFechaResumen() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
      initialDateRange: DateTimeRange(
        start: _fechaResumenDesde,
        end: _fechaResumenHasta,
      ),
    );
    if (picked != null) {
      setState(() {
        _fechaResumenDesde = picked.start;
        _fechaResumenHasta = picked.end;
      });
      _cargarFinanzas();
    }
  }


  Future<void> _cargarRecogidas() async {
    try {
      _Adelanto = await Api.get('/api/v1/admin/recogidas/pendientes') as List<dynamic>;
      setState(() {});
    } catch (e) { debugPrint('Error Adelanto: $e'); }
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

  Future<void> _confirmarLiquidacion() async {
  if (_mensajeroLiquidacionId == null) return;
  setState(() => _isLoading = true);
  try {
    await Api.post('/api/v1/liquidacion/$_mensajeroLiquidacionId/confirmar', {});
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Recibo confirmado y viáticos cerrados'),
        backgroundColor: Colors.green,
      ),
    );
    await _cargarViaticosAdmin();
    await _cargarFinanzas();
    await _consultarLiquidacion();
  } catch (e) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  } finally {
    if (mounted) setState(() => _isLoading = false);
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

    String get _fechaCuadreDesdeStr => "${_fechaCuadreDesde.year}-${_fechaCuadreDesde.month.toString().padLeft(2, '0')}-${_fechaCuadreDesde.day.toString().padLeft(2, '0')}";
    String get _fechaCuadreHastaStr => "${_fechaCuadreHasta.year}-${_fechaCuadreHasta.month.toString().padLeft(2, '0')}-${_fechaCuadreHasta.day.toString().padLeft(2, '0')}";

    Future<void> _seleccionarFechaCuadre() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
      initialDateRange: DateTimeRange(start: _fechaCuadreDesde, end: _fechaCuadreHasta),
    );
    if (picked != null) {
      setState(() {
        _fechaCuadreDesde = picked.start;
        _fechaCuadreHasta = picked.end;
      });
      _cargarCuadreCalculado();
    }
  }

  Future<void> _cargarCuadreCalculado() async {
    setState(() => _isLoadingCuadre = true);
    try {
      final res = await Api.get('/api/v1/finanzas/cuadre?desde=$_fechaCuadreDesdeStr&hasta=$_fechaCuadreHastaStr') as Map<String, dynamic>;
      setState(() {
        _cuadreCalculado = res;
        _efectivoContadoController.text = (res['efectivo_contado'] ?? 0).toString();
        _transferenciaContadaController.text = (res['transferencia_contada'] ?? 0).toString();
        _observacionCuadreController.text = res['observacion'] ?? '';
      });
    } catch (e) {
      debugPrint('Error cuadre: $e');
    } finally {
      setState(() => _isLoadingCuadre = false);
    }
  }

  double _parsePeso(String s) {
  final limpio = s.replaceAll('.', '').replaceAll(',', '').replaceAll(r'$', '').trim();
  return double.tryParse(limpio) ?? 0;
}

  Future<void> _guardarCuadre() async {
  try {
    final efectivo = _parsePeso(_efectivoContadoController.text);
    final transferencia = _parsePeso(_transferenciaContadaController.text);
    await Api.post('/api/v1/finanzas/cuadre', {
      "desde": _fechaCuadreDesdeStr,
      "hasta": _fechaCuadreHastaStr,
      "efectivo_contado": efectivo,
      "transferencia_contada": transferencia,
      "observacion": _observacionCuadreController.text.trim(),
    });
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Cuadre guardado'), backgroundColor: Colors.green));
    _cargarCuadreCalculado();
  } catch (e) {
    debugPrint('ERROR GUARDAR CUADRE: $e');
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
  }
}

  Future<void> _cargarHistorialCuadres() async {
    try {
      final res = await Api.get('/api/v1/finanzas/cuadres') as List<dynamic>;
      setState(() => _cuadresHistorial = res);
    } catch (e) {
      debugPrint('Error historial cuadres: $e');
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
  initialValue: _mensajeroLiquidacionId,
  decoration: const InputDecoration(labelText: 'Usuario a liquidar', prefixIcon: Icon(Icons.person)),
  items: _usuariosLiquidacion.map((m) => DropdownMenuItem<int>(
    value: m['id'], 
    child: Text('${m['username']} (${m['rol']})')
  )).toList(),
  onChanged: (v) => setState(() => _mensajeroLiquidacionId = v),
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

  void _mostrarDialogoEntregarViatico() {
    List<dynamic> usuarios = [];
    int? usuarioId;
    final montoCtrl = TextEditingController();
    final obsCtrl = TextEditingController();
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          if (usuarios.isEmpty) {
            Api.get('/api/v1/usuarios').then((res) {
              if (ctx.mounted) setDialogState(() => usuarios = res as List<dynamic>);
            }).catchError((_) {});
          }
          return AlertDialog(
            title: const Text('Entregar Viático'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<int>(
                    initialValue: usuarioId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Usuario (Cualquier cargo)'),
                    items: usuarios.map((u) => DropdownMenuItem<int>(
                      value: u['id'],
                      child: Text('${u['username']} (${u['rol']})', overflow: TextOverflow.ellipsis),
                    )).toList(),
                    onChanged: (v) => setDialogState(() => usuarioId = v),
                  ),
                  const SizedBox(height: 8),
                  TextField(controller: montoCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Monto entregado', prefixText: '\$ ')),
                  const SizedBox(height: 8),
                  TextField(controller: obsCtrl, decoration: const InputDecoration(labelText: 'Observación (opcional)')),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
              ElevatedButton(
                onPressed: isSaving ? null : () async {
                  if (usuarioId == null || montoCtrl.text.isEmpty) return;
                  setDialogState(() => isSaving = true);
                  try {
                    await Api.post('/api/v1/viaticos', {
                      "usuario_id": usuarioId,
                      "monto_entregado": double.tryParse(montoCtrl.text) ?? 0,
                      "observacion": obsCtrl.text.trim(),
                    });
                    if (!mounted) return;
                    Navigator.pop(ctx);
                    _cargarViaticosAdmin();
                    _cargarFinanzas();
                  } catch (e) {
                    setDialogState(() => isSaving = false);
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
                  }
                },
                child: const Text('Entregar'),
              ),
            ],
          );
        },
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
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Gestión Financiera'),
          backgroundColor: Colors.orange,
          foregroundColor: Colors.white,
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh), 
              onPressed: () { _cargarFinanzas(); _cargarRecogidas(); _cargarViaticosAdmin(); }
            )
          ],
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(text: 'Resumen', icon: Icon(Icons.pie_chart)),
              Tab(text: 'Liquidación', icon: Icon(Icons.calculate)),
              Tab(text: 'Adelantos', icon: Icon(Icons.money)),
              Tab(text: 'Viáticos', icon: Icon(Icons.request_quote)),
              Tab(text: 'Cuadre de Caja', icon: Icon(Icons.point_of_sale)),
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
                      Padding(
  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
  child: InkWell(
    onTap: _seleccionarFechaResumen,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.orange.shade300),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'Rango: $_fechaResumenDesdeStr → $_fechaResumenHastaStr',
            style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.orange),
          ),
          const Icon(Icons.calendar_today, color: Colors.orange),
        ],
      ),
    ),
  ),
),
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
                            Text(formatPesos(_resumen?['balance'] ?? 0), style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 16),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                Column(children: [const Text('INGRESOS', style: TextStyle(color: Colors.greenAccent, fontSize: 12, fontWeight: FontWeight.bold)), Text(formatPesos(_resumen?['ingresos'] ?? 0), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold))]),
                                Container(width: 1, height: 40, color: Colors.white30),
                                Column(children: [const Text('EGRESOS', style: TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.bold)), Text(formatPesos(_resumen?['egresos'] ?? 0), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold))]),
                              ],
                            )
                          ],
                        ),
                      ),
                      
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
                                    leading: CircleAvatar(
                                      backgroundColor: g['aprobado'] == true ? Colors.green.shade50 : Colors.orange.shade50, 
                                      child: Icon(Icons.money_off, color: g['aprobado'] == true ? Colors.green : Colors.orange)
                                    ),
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
                                        Column(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          crossAxisAlignment: CrossAxisAlignment.end,
                                          children: [
                                            Text('-${formatPesos(g['monto'])}', style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 16)),
                                            Text(
                                              g['aprobado'] == true ? 'APROBADO' : 'PENDIENTE', 
                                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: g['aprobado'] == true ? Colors.green : Colors.orange)
                                            ),
                                          ],
                                        ),
                                        const SizedBox(width: 8),
                                        if (g['aprobado'] != true)
                                          IconButton(
                                            icon: const Icon(Icons.check_circle, color: Colors.green, size: 28),
                                            onPressed: () async {
                                              try {
                                                await Api.put('/api/v1/gastos/${g['id']}/aprobar', {});
                                                if (!mounted) return;
                                                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Gasto aprobado'), backgroundColor: Colors.green));
                                                _cargarFinanzas();
                                                _cargarViaticosAdmin();
                                              } catch (e) {
                                                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
                                              }
                                            },
                                            tooltip: 'Aprobar Gasto',
                                          ),
                                        if (g['foto_recibo'] != null)
                                          IconButton(
                                            icon: const Icon(Icons.receipt, color: Colors.blue),
                                            onPressed: () => _mostrarFoto(g['foto_recibo'], 'Recibo de Gasto'),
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
  isExpanded: true,
  decoration: const InputDecoration(
    labelText: 'Usuario a liquidar',
    prefixIcon: Icon(Icons.person),
  ),
  items: _usuariosLiquidacion.map((u) => DropdownMenuItem<int>(
    value: u['id'],
    child: Text('${u['username']} (${u['rol']})', overflow: TextOverflow.ellipsis),
  )).toList(),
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

const SizedBox(height: 16),
ElevatedButton.icon(
  onPressed: _isLoading ? null : _confirmarLiquidacion,
  icon: const Icon(Icons.verified),
  label: const Text('CONFIRMAR RECIBO Y CERRAR VIÁTICOS'),
  style: ElevatedButton.styleFrom(
    minimumSize: const Size(double.infinity, 52),
    backgroundColor: Colors.green.shade700,
    foregroundColor: Colors.white,
    textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
  ),
),

 _buildFilaResumen('Ventas realizadas:', '${_resultadoLiquidacion!['total_ventas']}'),
_buildFilaResumen('Efectivo:', formatPesos(_resultadoLiquidacion!['efectivo'])),
_buildFilaResumen('Transferencias:', formatPesos(_resultadoLiquidacion!['transferencia'])),
_buildFilaResumen('Créditos (Fiados):', formatPesos(_resultadoLiquidacion!['credito'])),

_buildFilaResumen('Viático entregado:', '+${formatPesos(_resultadoLiquidacion!['viatico_entregado'] ?? 0)}'),
_buildFilaResumen('Gastos de viático aprobados:', '-${formatPesos(_resultadoLiquidacion!['gastos_viatico'] ?? 0)}'),
_buildFilaResumen('Sobrante de viático:', formatPesos(_resultadoLiquidacion!['sobrante_viatico'] ?? 0)),

_buildFilaResumen('Gastos sin viático (día):', '-${formatPesos(_resultadoLiquidacion!['gastos_sin_viatico'] ?? 0)}'),
_buildFilaResumen('Adelantos:', '-${formatPesos(_resultadoLiquidacion!["recogido"] ?? 0)}'),

const Divider(),
_buildFilaResumen('TOTAL A ENTREGAR:', formatPesos(_resultadoLiquidacion!['total_a_liquidar']), isBold: true),
                              ],
                            ),
                          ),
                        ),
                      ]
                    ],
                  ),
                ),

                // --- PESTAÑA 3: RECOGIDAS ---
                _Adelanto.isEmpty
                    ? const Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.check_circle, size: 60, color: Colors.green), SizedBox(height: 16), Text('No hay Adelanto pendientes', style: TextStyle(color: Colors.grey))]))
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _Adelanto.length,
                        itemBuilder: (context, index) {
                          final r = _Adelanto[index];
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

                // --- PESTAÑA 4: VIÁTICOS ---
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: ElevatedButton.icon(
                        onPressed: _mostrarDialogoEntregarViatico,
                        icon: const Icon(Icons.add_card),
                        label: const Text('ENTREGAR VIÁTICO A USUARIO'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 48),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _viaticosAdmin.isEmpty
                          ? const Center(child: Text('No hay viáticos registrados'))
                          : ListView.builder(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              itemCount: _viaticosAdmin.length,
                              itemBuilder: (context, index) {
                                final v = _viaticosAdmin[index];
                                final gastos = v['gastos'] as List;
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: ExpansionTile(
                                    title: Text('${v['username']} (${v['rol']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                                    subtitle: Text('Entregado: ${formatPesos(v['monto_entregado'])} | Gastado: ${formatPesos(v['total_gastado'])} | Sobrante: ${formatPesos(v['sobrante'])}'),
                                    trailing: Chip(
                                      label: Text(v['estado'], style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold)),
                                      backgroundColor: v['estado'] == 'LIQUIDADO' ? Colors.green.shade100 : Colors.orange.shade100,
                                    ),
                                    children: [
                                      ...gastos.map((g) => ListTile(
                                        leading: CircleAvatar(child: Icon(Icons.receipt_long, color: g['aprobado'] ? Colors.green : Colors.orange)),
                                        title: Text(g['descripcion']),
                                        subtitle: Text('${g['fecha']} · ${g['aprobado'] ? 'APROBADO' : 'PENDIENTE'}'),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text('-${formatPesos(g['monto'])}', style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                                            if (!g['aprobado'])
                                              IconButton(
                                                icon: const Icon(Icons.check_circle, color: Colors.green),
                                                onPressed: () async {
                                                  await Api.put('/api/v1/gastos/${g['id']}/aprobar', {});
                                                  _cargarViaticosAdmin();
                                                  _cargarFinanzas();
                                                },
                                              ),
                                            if (g['foto_recibo'] != null)
                                              IconButton(
                                                icon: const Icon(Icons.image, color: Colors.blue),
                                                onPressed: () => _mostrarFoto(g['foto_recibo'], 'Soporte'),
                                              ),
                                          ],
                                        ),
                                         // --- PESTAÑA 5: CUADRE DE CAJA ---
                                        
                                      )),
                                      ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
                 _buildCuadreCajaTab(),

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
          Text(formatPesos(amount), style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: color)),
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
  Widget _buildCuadreCajaTab() {
    final c = _cuadreCalculado;
final efectivoEsperado = (c?['efectivo_esperado'] ?? 0) as num;
final transferenciaEsperada = (c?['transferencia_esperada'] ?? 0) as num;
final efectivoContado = _parsePeso(_efectivoContadoController.text);
final transferenciaContada = _parsePeso(_transferenciaContadaController.text);
final diferencia = efectivoContado - efectivoEsperado;
final difTransf = transferenciaContada - transferenciaEsperada;
final cuadraEfectivo = diferencia.abs() < 1;
final cuadraTransf = difTransf.abs() < 1;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: _seleccionarFechaCuadre,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.shade300),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Rango: $_fechaCuadreDesdeStr → $_fechaCuadreHastaStr', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.orange)),
                       const Icon(Icons.calendar_today, color: Colors.orange),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          if (_isLoadingCuadre)
            const Center(child: CircularProgressIndicator())
          else if (c != null) ...[
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Movimientos del día', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const Divider(),
                    _filaCuadre('Base inicial', c['base_inicial'] ?? 0),
                    _filaCuadre('Ventas efectivo', c['ventas_efectivo'] ?? 0),
                    _filaCuadre('Abonos efectivo', c['abonos_efectivo'] ?? 0),
                    _filaCuadre('Recogidas', c['recogidas'] ?? 0),
                    _filaCuadre('Compras efectivo', -(c['compras_efectivo'] ?? 0)),
                    _filaCuadre('Gastos empresa efectivo', -(c['gastos_empresa_efectivo'] ?? 0)),
                    _filaCuadre('Gastos personal efectivo', -(c['gastos_personal_efectivo'] ?? 0)),
                    _filaCuadre('Viáticos', -(c['viaticos'] ?? 0)),
                    const Divider(),
                    _filaCuadre('EFECTIVO ESPERADO', c['efectivo_esperado'] ?? 0, bold: true),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Transferencias', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const Divider(),
                    _filaCuadre('Ventas transferencia', c['ventas_transferencia'] ?? 0),
                    _filaCuadre('Abonos transferencia', c['abonos_transferencia'] ?? 0),
                    _filaCuadre('Gastos empresa transferencia', -(c['gastos_empresa_transferencia'] ?? 0)),
                    const Divider(),
                    _filaCuadre('TRANSFERENCIA ESPERADA', c['transferencia_esperada'] ?? 0, bold: true),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              elevation: 2,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Conteo físico', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const Divider(),
                   TextField(
  controller: _efectivoContadoController,
  keyboardType: TextInputType.number,
  inputFormatters: [MilesColombiaInputFormatter()],
  onChanged: (_) => setState(() {}),
  decoration: const InputDecoration(
    labelText: 'Efectivo contado',
    prefixText: '\$ ',
    border: OutlineInputBorder(),
  ),
),
const SizedBox(height: 10),
TextField(
  controller: _transferenciaContadaController,
  keyboardType: TextInputType.number,
  inputFormatters: [MilesColombiaInputFormatter()],
  onChanged: (_) => setState(() {}),
  decoration: const InputDecoration(
    labelText: 'Transferencia contada',
    prefixText: '\$ ',
    border: OutlineInputBorder(),
  ),
),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _observacionCuadreController,
                      decoration: const InputDecoration(labelText: 'Observación'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cuadraEfectivo ? Colors.green.shade50 : (diferencia.abs() <= 5000 ? Colors.orange.shade50 : Colors.red.shade50),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: cuadraEfectivo ? Colors.green : (diferencia.abs() <= 5000 ? Colors.orange : Colors.red)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
  cuadraEfectivo
      ? '✅ Efectivo cuadra'
      : (diferencia < 0
          ? '⚠️ Faltó en efectivo: ${formatPesos(diferencia.abs())}'
          : '⚠️ Sobró en efectivo: ${formatPesos(diferencia)}'),
  style: TextStyle(
    fontWeight: FontWeight.bold,
    color: cuadraEfectivo
        ? Colors.green
        : (diferencia.abs() <= 5000 ? Colors.orange : Colors.red),
  ),
),
const SizedBox(height: 4),
Text(
  cuadraTransf
      ? '✅ Transferencias cuadran'
      : (difTransf < 0
          ? '⚠️ Faltó en transferencias: ${formatPesos(difTransf.abs())}'
          : '⚠️ Sobró en transferencias: ${formatPesos(difTransf)}'),
  style: TextStyle(
    fontWeight: FontWeight.bold,
    color: cuadraTransf ? Colors.green : Colors.orange,
  ),
),
                ],
              ),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: _isLoadingCuadre ? null : _guardarCuadre,
              icon: const Icon(Icons.save),
              label: const Text('GUARDAR CUADRE'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
              ),
            ),
          ],

          const SizedBox(height: 24),
          const Text('Cuadres históricos', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          const SizedBox(height: 8),
          ..._cuadresHistorial.map((h) {
  final dif = (h['diferencia'] ?? 0) as num;
  final etiqueta = dif == 0
      ? 'Cuadró'
      : (dif < 0
          ? 'Faltó ${formatPesos(dif.abs())}'
          : 'Sobró ${formatPesos(dif)}');
  return Card(
    margin: const EdgeInsets.only(bottom: 8),
    child: ListTile(
      title: Text(h['fecha'], style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(
        'Esperado: ${formatPesos(h['efectivo_esperado'])} | Contado: ${formatPesos(h['efectivo_contado'])}'
      ),
      trailing: Text(
        etiqueta,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          color: dif == 0 ? Colors.green : Colors.red,
        ),
      ),
    ),
  );
}).toList(),

        ],
      ),
    );
  }

  Widget _filaCuadre(String label, dynamic valor, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
          Text('\$${valor.toString()}', style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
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
  List<dynamic> _ubicaciones = []; // <--- NUEVA VARIABLE

  @override
  void initState() {
    super.initState();
    _cargarUsuarios();
    _cargarUbicaciones(); // <--- NUEVA LLAMADA
  }

  // NUEVA FUNCIÓN
  Future<void> _cargarUbicaciones() async {
    try {
      _ubicaciones = await Api.get('/api/v1/ubicaciones') as List<dynamic>;
      setState(() {});
    } catch (e) { debugPrint('Error ubicaciones: $e'); }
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
    int? ubicacionSeleccionada = usuario['ubicacion_id'];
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
                const SizedBox(height: 12),
                // NUEVO DROPDOWN DE BODEGA
                DropdownButtonFormField<int>(
                  initialValue: ubicacionSeleccionada,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Bodega Asignada (Turno)', prefixIcon: Icon(Icons.warehouse)),
                  items: _ubicaciones.map((u) => DropdownMenuItem<int>(value: u['id'], child: Text('${u['codigo']} - ${u['nombre']}'))).toList(),
                  onChanged: (v) => setDialogState(() => ubicacionSeleccionada = v),
                ),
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
                    "ubicacion_id": ubicacionSeleccionada,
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

// Función para formatear números como Pesos Colombianos (ej: 50000 -> $ 50.000)
String formatPesos(num valor) {
  final str = valor.toStringAsFixed(0);
  return '\$${str.replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (Match m) => '${m[1]}.')}';
}

String parsePesosToDigits(String text) => text.replaceAll(RegExp(r'[^0-9]'), '');

double parsePesosDouble(String text) {
  final clean = parsePesosToDigits(text);
  return double.tryParse(clean) ?? 0;
}

class PesosInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue(text: '');
    final number = int.parse(digits);
    final formatted = number.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]}.',
    );
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

// ==========================================
// PANTALLA 15: DISTRIBUCIÓN MAYORISTA (RUTAS)
// ==========================================
class DistribucionRutasScreen extends StatefulWidget {
  const DistribucionRutasScreen({super.key});
  @override
  State<DistribucionRutasScreen> createState() => _DistribucionRutasScreenState();
  
}

class _DistribucionRutasScreenState extends State<DistribucionRutasScreen> {
  List<dynamic> _distribuidores = [];
  List<dynamic> _pipetas = [];
  List<dynamic> _rutasDespachadas = [];
  List<dynamic> _carros = [];
  List<dynamic> _cuadreCamion = [];
  final _observacionRetornoController = TextEditingController();
  Map<String, List<dynamic>> _pipetasPorMarca = {};
  bool _isLoading = false;
  String _userRole = 'ADMIN';
  DateTime _fechaSeleccionada = DateTime.now().add(const Duration(days: 1));
  DateTime _fechaRetorno = DateTime.now();

  // Variables para Programar
  int? _distribuidorSeleccionado;
  Map<int, TextEditingController> _cantidadesControllers = {};
  Map<String, double> _preciosCalculados = {};
  String _tipoPagoSeleccionado = 'EFECTIVO';
  
  // Variables para Bodeguero
  List<dynamic> _cargaBodeguero = [];

  // Variables para Retorno
  int? _carroRetornoSeleccionado;
  Map<int, TextEditingController> _llenosRetornoControllers = {};
  Map<int, TextEditingController> _vaciosRetornoControllers = {};

  @override
  void initState() {
    super.initState();
    _cargarRol();
    _initData();
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const LoginScreen()));
  }

  @override
  void dispose() {
    for (var c in _cantidadesControllers.values) { c.dispose(); }
    for (var c in _llenosRetornoControllers.values) { c.dispose(); }
    for (var c in _vaciosRetornoControllers.values) { c.dispose(); }
    super.dispose();
  }

  Future<void> _cargarRol() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _userRole = prefs.getString('rol') ?? 'ADMIN';
    });
  }

  Future<void> _initData() async {
    setState(() => _isLoading = true);
    try {
      final clis = await Api.get('/api/v1/clientes') as List<dynamic>;
      _distribuidores = clis.where((c) => c['es_distribuidor'] == true).toList();
      
      _pipetas = await Api.get('/api/v1/tipos-pipeta') as List<dynamic>;
      
      final ubis = await Api.get('/api/v1/ubicaciones') as List<dynamic>;
      _carros = ubis.where((u) => u['tipo'] == 'CARRO').toList();

      _pipetasPorMarca.clear();
      for (var p in _pipetas) {
        final codigo = p['codigo'].toString().toUpperCase();
        String marca = "OTRAS";
        if (codigo.startsWith('R')) marca = "ROSOGAS";
        else if (codigo.startsWith('V')) marca = "VIDAGAS";
        else if (codigo.startsWith('F')) marca = "FEDEGAS";
        else if (codigo.startsWith('C')) marca = "CIC";
        else if (codigo.startsWith('G')) marca = "GASES DE ANTIOQUIA / GAS PAIS";

        if (!_pipetasPorMarca.containsKey(marca)) {
          _pipetasPorMarca[marca] = [];
        }
        _pipetasPorMarca[marca]!.add(p);
        
        _cantidadesControllers[p['id']] = TextEditingController(text: "0");
        _llenosRetornoControllers[p['id']] = TextEditingController(text: "0");
        _vaciosRetornoControllers[p['id']] = TextEditingController(text: "0");
      }

      // Cargar matriz de precios para calcular precios de distribuidor
            try {
        final matriz = await Api.get('/api/v1/precios/matriz') as List<dynamic>;
        _preciosCalculados.clear();
        for (var m in matriz) {
          _preciosCalculados[m['categoria']] = (m['precio_distribuidor'] ?? 0).toDouble();
        }
      } catch (e) {
        debugPrint('Error cargando matriz precios: $e');
      }

    } catch (e) {
      debugPrint('Error init rutas: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  String get _fechaStr => "${_fechaSeleccionada.year}-${_fechaSeleccionada.month.toString().padLeft(2, '0')}-${_fechaSeleccionada.day.toString().padLeft(2, '0')}";
  String get _fechaRetornoStr => "${_fechaRetorno.year}-${_fechaRetorno.month.toString().padLeft(2, '0')}-${_fechaRetorno.day.toString().padLeft(2, '0')}";

  Future<void> _seleccionarFecha() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _fechaSeleccionada,
      firstDate: DateTime.now(),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() => _fechaSeleccionada = picked);
      _cargarBodeguero();
    }
  }

Future<void> _seleccionarFechaRetorno() async {
  final picked = await showDatePicker(
    context: context,
    initialDate: _fechaRetorno,
    firstDate: DateTime(2024),
    lastDate: DateTime(2030),
  );
  if (picked != null) {
    setState(() => _fechaRetorno = picked);
  }
}


  Future<void> _guardarProgramacion() async {
    if (_distribuidorSeleccionado == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Debes seleccionar un distribuidor'), backgroundColor: Colors.orange));
      return;
    }

            List<Map<String, dynamic>> detalles = [];
    for (var p in _pipetas) {
      final cant = int.tryParse(_cantidadesControllers[p['id']]!.text) ?? 0;
      if (cant > 0) {
        final cat = RegExp(r'(\d+)').firstMatch(p['codigo'] ?? '')?.group(1) ?? 'OTRAS';
        detalles.add({
          "tipo_pipeta_id": p['id'],
          "cantidad": cant,
          "precio_unitario": _preciosCalculados[cat] ?? 0,
          "tipo_pago": _tipoPagoSeleccionado,
        });
      }
    }

    if (detalles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Asigna al menos una cantidad'), backgroundColor: Colors.orange));
      return;
    }

    setState(() => _isLoading = true);
    try {
      await Api.post('/api/v1/rutas/programar', {
        "distribuidor_id": _distribuidorSeleccionado,
        "fecha_carga": _fechaStr,
        "detalles": detalles
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ruta programada con éxito'), backgroundColor: Colors.green));
      
      for (var c in _cantidadesControllers.values) { c.text = "0"; }
      setState(() => _distribuidorSeleccionado = null);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    } finally {
      setState(() => _isLoading = false);
    }
  }

    Future<void> _cargarBodeguero() async {
    setState(() => _isLoading = true);
    try {
      final res = await Api.get('/api/v1/bodeguero/carga/$_fechaStr') as List<dynamic>;
      setState(() {
        _cargaBodeguero = res;
      }); // <--- setState aquí es la clave para que la vista se actualice
    } catch (e) {
      debugPrint('Error bodeguero: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _cargarCuadreCamion() async {
    if (_carroRetornoSeleccionado == null) return;
    try {
      final res = await Api.get('/api/v1/rutas/cuadre/$_fechaRetornoStr/$_carroRetornoSeleccionado') as List<dynamic>;
      setState(() => _cuadreCamion = res);
    } catch (e) {
      debugPrint('Error cuadre: $e');
    }
  }

  bool get _hayDiferenciaRetorno {
    for (var c in _cuadreCamion) {
      final id = c['tipo_pipeta_id'];
      final realL = int.tryParse(_llenosRetornoControllers[id]?.text ?? '0') ?? 0;
      final realV = int.tryParse(_vaciosRetornoControllers[id]?.text ?? '0') ?? 0;
      final espL = (c['esperado_llenos'] ?? 0) as int;
      final espV = (c['esperado_vacios'] ?? 0) as int;
      if (realL != espL || realV != espV) return true;
    }
    return false;
  }


  Future<void> _cargarDespachadas() async {
    setState(() => _isLoading = true);
    try {
      final res = await Api.get('/api/v1/rutas/despachadas/$_fechaStr') as List<dynamic>;
      setState(() => _rutasDespachadas = res);
    } catch (e) {
      debugPrint('Error rutas despachadas: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _despacharAlCarro() async {
    if (_cargaBodeguero.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No hay cargue para despachar hoy'), backgroundColor: Colors.orange));
      return;
    }
    if (_carros.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No hay vehículos (CARRO) creados en Ajustes'), backgroundColor: Colors.red));
      return;
    }

    int? carroSeleccionado = _carros.first['id'];

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿A qué camión despachamos?'),
        content: DropdownButtonFormField<int>(
          initialValue: carroSeleccionado,
          items: _carros.map((c) => DropdownMenuItem<int>(value: c['id'], child: Text('${c['codigo']} - ${c['nombre']}'))).toList(),
          onChanged: (v) => carroSeleccionado = v,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            onPressed: () async {
              Navigator.pop(ctx);
              setState(() => _isLoading = true);
              try {
                await Api.post('/api/v1/rutas/despachar/$_fechaStr', {"carro_id": carroSeleccionado});
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Despachado exitosamente al camión'), backgroundColor: Colors.green));
                  _cargarBodeguero();
                }
              } catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
              } finally {
                if (mounted) setState(() => _isLoading = false);
              }
            },
            child: const Text('Despachar', style: TextStyle(color: Colors.white)),
          )
        ],
      )
    );
  }

  Future<void> _despacharAlCarroEspecifico(String nombreDistribuidor) async {
    if (_carros.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No hay vehículos (CARRO) creados en Ajustes'), backgroundColor: Colors.red));
      return;
    }

    int? carroSeleccionado = _carros.first['id'];

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Despachar a $nombreDistribuidor'),
        content: DropdownButtonFormField<int>(
          initialValue: carroSeleccionado,
          items: _carros.map((c) => DropdownMenuItem<int>(value: c['id'], child: Text('${c['codigo']} - ${c['nombre']}'))).toList(),
          onChanged: (v) => carroSeleccionado = v,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                        onPressed: () async {
              Navigator.pop(ctx); // Cerramos el diálogo
              setState(() => _isLoading = true);
              try {
                await Api.post('/api/v1/rutas/despachar/$_fechaStr', {
                  "carro_id": carroSeleccionado,
                  "distribuidor_nombre": nombreDistribuidor
                });
                
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Despachado a $nombreDistribuidor exitosamente'), backgroundColor: Colors.green));
                                  }
                            } catch (e) {
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
              } finally {
                if (mounted) {
                  setState(() => _isLoading = false);
                  await _cargarBodeguero(); // <--- AQUÍ, en el finally, se recarga siempre
                }
              }            },
            child: const Text('Despachar', style: TextStyle(color: Colors.white)),
          )
        ],
      )
    );
  }


  Future<void> _guardarRetorno() async {
    if (_carroRetornoSeleccionado == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Selecciona el camión que regresa'), backgroundColor: Colors.orange));
      return;
    }

    List<Map<String, dynamic>> detalles = [];
    for (var p in _pipetas) {
      final llenos = int.tryParse(_llenosRetornoControllers[p['id']]!.text) ?? 0;
      final vacios = int.tryParse(_vaciosRetornoControllers[p['id']]!.text) ?? 0;
      if (llenos > 0 || vacios > 0) {
        detalles.add({
          "tipo_pipeta_id": p['id'], 
          "llenos_retorno": llenos,
          "vacios_retorno": vacios
        });
      }
    }

    if (detalles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No ingresaste cantidades para devolver'), backgroundColor: Colors.orange));
      return;
    }

    if (_hayDiferenciaRetorno && _observacionRetornoController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hay diferencia en el cuadre. Escribe una observación obligatoria.'), backgroundColor: Colors.orange),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      await Api.post('/api/v1/rutas/retorno', {
  "carro_id": _carroRetornoSeleccionado,
  "fecha_retorno": _fechaRetornoStr,
  "detalles": detalles,
  "observacion": _observacionRetornoController.text.trim(),
});
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Retorno registrado. Inventario devuelto a bodega.'), backgroundColor: Colors.green));
      _observacionRetornoController.clear();
      setState(() => _cuadreCamion = []);

      for (var p in _pipetas) { 
        _llenosRetornoControllers[p['id']]!.text = "0"; 
        _vaciosRetornoControllers[p['id']]!.text = "0"; 
      }
      setState(() => _carroRetornoSeleccionado = null);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool esBodeguero = _userRole == 'BODEGUERO';
    final int numTabs = esBodeguero ? 2 : 4; // 3 pestañas para el admin

    return DefaultTabController(
      length: numTabs,
      child: Scaffold(
        appBar: AppBar(
          title: Text(esBodeguero ? 'Cargue de Camiones' : 'Distribución Mayorista'),
          backgroundColor: Colors.orange,
          foregroundColor: Colors.white,
            actions: [
    IconButton(
      icon: const Icon(Icons.request_quote),
      tooltip: 'Mis Viáticos',
      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MisViaticosScreen())),
    ),
    IconButton(icon: const Icon(Icons.logout), onPressed: _logout, tooltip: 'Cerrar Sesión'),
  ],
           
            bottom: TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              if (!esBodeguero) const Tab(text: 'Programar Carga', icon: Icon(Icons.assignment)),
              const Tab(text: 'Vista Bodeguero', icon: Icon(Icons.inventory)),
              const Tab(text: 'Retorno Camión', icon: Icon(Icons.assignment_return)), 
              if (!esBodeguero) const Tab(text: 'En Ruta', icon: Icon(Icons.local_shipping)),
            ],
          ),
        ),
        body: _isLoading 
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              children: [
                // PESTAÑA 1: PROGRAMAR
                if (!esBodeguero)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                                                // --- FECHA DE CARGUE VISIBLE ---
                        InkWell(
                          onTap: _seleccionarFecha,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.orange.shade300),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Fecha de cargue: $_fechaStr',
                                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.orange),
                                ),
                                const Icon(Icons.calendar_today, color: Colors.orange),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        // --- FIN FECHA DE CARGUE ---
                        DropdownButtonFormField<int>(
                          initialValue: _distribuidorSeleccionado,
                          decoration: const InputDecoration(labelText: 'Seleccionar Distribuidor', prefixIcon: Icon(Icons.store)),
                          items: _distribuidores.map((d) => DropdownMenuItem<int>(value: d['id'], child: Text(d['nombre']))).toList(),
                          onChanged: (v) => setState(() => _distribuidorSeleccionado = v),
                        ),

                        
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: _tipoPagoSeleccionado,
                          decoration: const InputDecoration(
                            labelText: 'Tipo de pago',
                            prefixIcon: Icon(Icons.payments),
                          ),
                          items: ['EFECTIVO', 'TRANSFERENCIA', 'CREDITO'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                          onChanged: (v) => setState(() => _tipoPagoSeleccionado = v!),
                        ),


                        const SizedBox(height: 16),
                        const Text('Cantidades a enviar:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        const SizedBox(height: 8),
                        Expanded(
                          child: ListView.builder(
                            itemCount: _pipetasPorMarca.keys.length,
                            itemBuilder: (context, index) {
                              final marca = _pipetasPorMarca.keys.elementAt(index);
                              final pipetasDeEstaMarca = _pipetasPorMarca[marca]!;

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    margin: const EdgeInsets.only(top: 12, bottom: 8),
                                    decoration: BoxDecoration(
                                      color: Colors.orange.shade50,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: Colors.orange.shade200),
                                    ),
                                    child: Text(marca, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.orange.shade900)),
                                  ),
                                  GridView.builder(
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                                      maxCrossAxisExtent: 200, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 2.5,
                                    ),
                                    itemCount: pipetasDeEstaMarca.length,
                                    itemBuilder: (context, i) {
                                      final p = pipetasDeEstaMarca[i];
                                      return Card(
                                        elevation: 1, margin: EdgeInsets.zero,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 6.0),
                                                                                  child: Row(
                                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                          children: [
                                            Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                Text(p['codigo'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                                Text(
  '\$${(_preciosCalculados[RegExp(r'(\d+)').firstMatch(p['codigo'] ?? '')?.group(1) ?? 'OTRAS'] ?? 0).toStringAsFixed(0)}',
  style: const TextStyle(fontSize: 10, color: Colors.green, fontWeight: FontWeight.bold),
),
                                              ],
                                            ),
                                            SizedBox(
                                              width: 60,
                                              child: TextField(
                                                controller: _cantidadesControllers[p['id']],
                                                keyboardType: TextInputType.number,
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue),
                                                decoration: const InputDecoration(hintText: '0', isDense: true, contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 4), border: OutlineInputBorder()),
                                              ),
                                            ),
                                          ],
                                        ),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: _guardarProgramacion,
                          icon: const Icon(Icons.save),
                          label: const Text('GUARDAR PROGRAMACIÓN'),
                          style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50), backgroundColor: Colors.orange, foregroundColor: Colors.white),
                        )
                      ],
                    ),
                  ),

                                // PESTAÑA 2: BODEGUERO (Se muestra siempre)
                Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      color: Colors.blue.shade50,
                      child: const Text('LISTA DE CARGUE PARA EL DÍA SELECCIONADO', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.blue)),
                                     
                    ),
                   
                                       Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      color: Colors.blue.shade100,
                      child: Text(
                        'Fecha seleccionada: $_fechaStr',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue),
                      ),
                    ),
                   
                    Expanded(
                      child: _cargaBodeguero.isEmpty
                          ? const Center(child: Text('No hay cargues programados para esta fecha'))
                          : ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: _cargaBodeguero.length,
                              itemBuilder: (context, index) {
                                final item = _cargaBodeguero[index];
                                final String distribuidor = item['distribuidor'];
                                final List pipetas = item['pipetas'];

                                return Card(
                                  elevation: 2,
                                  margin: const EdgeInsets.only(bottom: 16),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    side: BorderSide(color: Colors.blue.shade200),
                                  ),
                                  child: ExpansionTile(
                                    initiallyExpanded: true,
                                    leading: const Icon(Icons.store, color: Colors.blue),
                                    title: Text(distribuidor, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                    children: [
                                      ...pipetas.map((p) {
                                        return ListTile(
                                          leading: const Icon(Icons.propane_tank, color: Colors.orange),
                                          title: Text(p['codigo']),
                                          trailing: Text('${p['cantidad']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.blue)),
                                        );
                                      }).toList(),
                                      // --- BOTÓN DE DESPACHO INDIVIDUAL ---
                                                                            Padding(
                                        padding: const EdgeInsets.all(8.0),
                                        child: ElevatedButton.icon(
                                          onPressed: () async {
                                            // 1. Llamamos a la función de despacho
                                            await _despacharAlCarroEspecifico(distribuidor);
                                            
                                            // 2. Pase lo que pase, recargamos la lista
                                            await _cargarBodeguero(); 
                                          },
                                          icon: const Icon(Icons.local_shipping),
                                          label: Text('DESPACHAR A ${distribuidor.toUpperCase()}'),
                                          style: ElevatedButton.styleFrom(
                                            minimumSize: const Size(double.infinity, 45), 
                                            backgroundColor: Colors.green, 
                                            foregroundColor: Colors.white
                                          ),
                                        ),
                                      )
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                    
                    // BOTÓN AZUL PARA ACTUALIZAR
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: ElevatedButton.icon(
                        onPressed: _cargarBodeguero,
                        icon: const Icon(Icons.refresh),
                        label: const Text('ACTUALIZAR LISTA DE BODEGA'),
                        style: ElevatedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 50), 
                            backgroundColor: Colors.blue, 
                            foregroundColor: Colors.white
                        ),
                      ),
                    )
                  ],
                ),

                // PESTAÑA 3: RETORNO DE CAMIÓN
                   Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                      
                                                                    InkWell(
                          onTap: _seleccionarFechaRetorno,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: Colors.blueGrey.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.blueGrey.shade200),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Fecha de retorno: $_fechaRetornoStr',
                                  style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blueGrey),
                                ),
                                const Icon(Icons.calendar_today, color: Colors.blueGrey),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<int>(
                          initialValue: _carroRetornoSeleccionado,
                          decoration: const InputDecoration(labelText: 'Seleccionar Camión que regresa', prefixIcon: Icon(Icons.local_shipping)),
                          items: _carros.map((c) => DropdownMenuItem<int>(value: c['id'], child: Text('${c['codigo']} - ${c['nombre']}'))).toList(),
                          onChanged: (v) {
                            setState(() => _carroRetornoSeleccionado = v);
                            _cargarCuadreCamion();
                          },
                        ),
                                             
                       if (_cuadreCamion.isNotEmpty) ...[
                       const SizedBox(height: 12),
                       const Text('Cuadre esperado del camión:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                       const SizedBox(height: 8),
                       ..._cuadreCamion.where((c) => (c['esperado_llenos'] as int) > 0 || (c['esperado_vacios'] as int) > 0).map((c) {
                       final id = c['tipo_pipeta_id'];
                       final espL = (c['esperado_llenos'] ?? 0) as int;
                       final espV = (c['esperado_vacios'] ?? 0) as int;
                       final realL = int.tryParse(_llenosRetornoControllers[id]?.text ?? '0') ?? 0;
                       final realV = int.tryParse(_vaciosRetornoControllers[id]?.text ?? '0') ?? 0;
                       final difL = realL - espL;
                       final difV = realV - espV;
                       final ok = difL == 0 && difV == 0;
                       final color = ok ? Colors.green : (difL.abs() <= 2 && difV.abs() <= 2 ? Colors.orange : Colors.red);
                       return Card(
                       margin: const EdgeInsets.only(bottom: 8),
                       shape: RoundedRectangleBorder(
                       borderRadius: BorderRadius.circular(8),
                                side: BorderSide(color: color.withValues(alpha: 0.6)),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text('${c['codigo']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                        Icon(ok ? Icons.check_circle : Icons.warning_amber_rounded, color: color, size: 18),
                                      ],
                                    ),
                                    Text('Salió: ${c['salio']} | Vendió ruta: ${c['vendio_ruta']} | Entregó: ${c['entrego_mayorista']}'),
                                    Text('Esperado: L=$espL V=$espV', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                                    Text('Real: L=$realL V=$realV (Dif: L=$difL V=$difV)', style: TextStyle(color: color, fontWeight: FontWeight.bold)),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ],
                                        
                        const SizedBox(height: 16),
                        const Text('Pon las cantidades que regresan (Llenos y Vacíos):', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        const SizedBox(height: 8),
                           Expanded(
                          child: ListView.builder(
                            itemCount: _pipetasPorMarca.keys.length, // <--- Usa la agrupación completa
                            itemBuilder: (context, index) {
                              final marca = _pipetasPorMarca.keys.elementAt(index);
                              final pipetasDeEstaMarca = _pipetasPorMarca[marca]!;

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // TÍTULO DE LA MARCA
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    margin: const EdgeInsets.only(top: 12, bottom: 8),
                                    decoration: BoxDecoration(
                                      color: Colors.orange.shade50,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(color: Colors.orange.shade200),
                                    ),
                                    child: Text(marca, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.orange.shade900)),
                                  ),
                                  
                                  // CUADRÍCULA DE REFERENCIAS
                                  GridView.builder(
                                    shrinkWrap: true,
                                    physics: const NeverScrollableScrollPhysics(),
                                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                                      maxCrossAxisExtent: 250, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 2.0,
                                    ),
                                    itemCount: pipetasDeEstaMarca.length,
                                    itemBuilder: (context, i) {
                                      final p = pipetasDeEstaMarca[i];
                                      return Card(
                                        elevation: 1, margin: EdgeInsets.zero,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                            children: [
                                              Text(p['codigo'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                                              Row(
                                                children: [
                                                  SizedBox(
                                                    width: 55,
                                                    child: TextField(
                                                      controller: _llenosRetornoControllers[p['id']],
                                                      keyboardType: TextInputType.number,
                                                      textAlign: TextAlign.center,
                                                      decoration: const InputDecoration(labelText: 'Llenos', isDense: true, contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 4), border: OutlineInputBorder()),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 4),
                                                  SizedBox(
                                                    width: 55,
                                                    child: TextField(
                                                      controller: _vaciosRetornoControllers[p['id']],
                                                      keyboardType: TextInputType.number,
                                                      textAlign: TextAlign.center,
                                                      decoration: const InputDecoration(labelText: 'Vacíos', isDense: true, contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 4), border: OutlineInputBorder()),
                                                    ),
                                                  ),
                                                ],
                                              )
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
                          ElevatedButton.icon(
                          onPressed: _guardarRetorno,
                          icon: const Icon(Icons.assignment_return),
                          label: const Text('REGISTRAR RETORNO A BODEGA'),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 50),
                            backgroundColor: Colors.blueGrey,
                            foregroundColor: Colors.white,
                          ),
                        ),

                        if (_hayDiferenciaRetorno)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                            child: TextField(
                              controller: _observacionRetornoController,
                              decoration: const InputDecoration(
                                labelText: 'Observación obligatoria (hay diferencia)',
                                prefixIcon: Icon(Icons.warning_amber_rounded, color: Colors.orange),
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                      ],
                    ),
                   ),
                            // PESTAÑA 4: EN RUTA
                                  if (!esBodeguero)
                    Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: InkWell(
                            onTap: _seleccionarFecha,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: Colors.green.shade50,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.green.shade300),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Fecha: $_fechaStr',
                                    style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
                                  ),
                                  const Icon(Icons.calendar_today, color: Colors.green),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(16),
                          color: Colors.green.shade50,
                          child: const Text(
                            'MERCANCÍA EN RUTA (DESPACHADA)',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.green),
                          ),
                        ),
                        Expanded(
                          child: _rutasDespachadas.isEmpty
                              ? const Center(child: Text('No hay rutas despachadas para esta fecha'))
                              : ListView.builder(
                                  padding: const EdgeInsets.all(16),
                                  itemCount: _rutasDespachadas.length,
                                  itemBuilder: (context, index) {
                                    final item = _rutasDespachadas[index];
                                    return Card(
                                      elevation: 2,
                                      margin: const EdgeInsets.only(bottom: 16),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                        side: BorderSide(color: Colors.green.shade200),
                                      ),
                                      child: ExpansionTile(
                                        initiallyExpanded: true,
                                        leading: const Icon(Icons.local_shipping, color: Colors.green),
                                        title: Text(
                                          item['distribuidor'],
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                        ),
                                        children: (item['pipetas'] as List).map((p) {
                                          return ListTile(
                                            leading: const Icon(Icons.propane_tank, color: Colors.orange),
                                            title: Text(p['codigo']),
                                            trailing: Text(
                                              '${p['cantidad']}',
                                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.green),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    );
                                  },
                                ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: ElevatedButton.icon(
                            onPressed: _cargarDespachadas,
                            icon: const Icon(Icons.refresh),
                            label: const Text('ACTUALIZAR EN RUTA'),
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(double.infinity, 50),
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
              ]),
          ),
     );
  }
}

// ==========================================
// PANTALLA NUEVA: CUADRES DE CAMIÓN (DIFERENCIAS)
// ==========================================
class CuadresCamionScreen extends StatefulWidget {
  const CuadresCamionScreen({super.key});
  @override
  State<CuadresCamionScreen> createState() => _CuadresCamionScreenState();
}

class _CuadresCamionScreenState extends State<CuadresCamionScreen> {
  List<dynamic> _cuadres = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _isLoading = true);
    try {
      _cuadres = await Api.get('/api/v1/rutas/cuadres-diferencias') as List<dynamic>;
    } catch (e) {
      debugPrint('Error cuadres: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cuadres de Camión con Diferencia'),
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _cargar)],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _cuadres.isEmpty
              ? const Center(child: Text('No hay diferencias registradas.'))
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _cuadres.length,
                  itemBuilder: (context, index) {
                    final c = _cuadres[index];
                    final difL = (c['diferencia_llenos'] ?? 0) as int;
                    final difV = (c['diferencia_vacios'] ?? 0) as int;
                    final color = (difL.abs() <= 2 && difV.abs() <= 2) ? Colors.orange : Colors.red;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(color: color.withValues(alpha: 0.5)),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('${c['fecha']} · ${c['carro']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                Text('${c['pipeta']}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                              ],
                            ),
                            const Divider(),
                            Text('Esperado: L=${c['esperado_llenos']} V=${c['esperado_vacios']}'),
                            Text('Real: L=${c['real_llenos']} V=${c['real_vacios']}'),
                            Text('Diferencia: L=$difL V=$difV', style: TextStyle(fontWeight: FontWeight.bold, color: color)),
                            if ((c['observacion'] ?? '').toString().trim().isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text('Observación: ${c['observacion']}', style: const TextStyle(fontStyle: FontStyle.italic)),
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
// PANTALLA: MATRIZ DE PRECIOS (POR CATEGORÍA)
// ==========================================
class MatrizPreciosScreen extends StatefulWidget {
  const MatrizPreciosScreen({super.key});
  @override
  State<MatrizPreciosScreen> createState() => _MatrizPreciosScreenState();
}

class _MatrizPreciosScreenState extends State<MatrizPreciosScreen> {
  List<dynamic> _precios = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  Future<void> _initData() async {
    setState(() => _isLoading = true);
    try {
      _precios = await Api.get('/api/v1/precios/matriz') as List<dynamic>;
    } catch (e) {
      debugPrint('Error matriz: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _editarPrecio(dynamic precio) {
    final baseCtrl = TextEditingController(text: '${precio['precio_base'] ?? 0}');
    final mdPorcCtrl = TextEditingController(text: '${precio['margen_distribuidor_porc'] ?? 0}');
    final mdFijoCtrl = TextEditingController(text: '${precio['margen_distribuidor_fijo'] ?? 0}');
    final mcPorcCtrl = TextEditingController(text: '${precio['margen_cliente_porc'] ?? 0}');
    final mcFijoCtrl = TextEditingController(text: '${precio['margen_cliente_fijo'] ?? 0}');
    final mrPorcCtrl = TextEditingController(text: '${precio['margen_ruta_porc'] ?? 0}');
    final mrFijoCtrl = TextEditingController(text: '${precio['margen_ruta_fijo'] ?? 0}');
    final notasCtrl = TextEditingController(text: precio['notas'] ?? '');
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Categoría ${precio['categoria']}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: baseCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Precio base', prefixText: '\$ ')),
                const SizedBox(height: 8),
                const Text('Distribuidor:', style: TextStyle(fontWeight: FontWeight.bold)),
                Row(
                  children: [
                    Expanded(child: TextField(controller: mdPorcCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '% margen', suffixText: '%'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: mdFijoCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '\$ fijo', prefixText: '\$ '))),
                  ],
                ),
                const SizedBox(height: 8),
                const Text('Cliente final:', style: TextStyle(fontWeight: FontWeight.bold)),
                Row(
                  children: [
                    Expanded(child: TextField(controller: mcPorcCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '% margen', suffixText: '%'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: mcFijoCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '\$ fijo', prefixText: '\$ '))),
                  ],
                ),
                const SizedBox(height: 8),
                const Text('Ruta:', style: TextStyle(fontWeight: FontWeight.bold)),
                Row(
                  children: [
                    Expanded(child: TextField(controller: mrPorcCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '% margen', suffixText: '%'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: mrFijoCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '\$ fijo', prefixText: '\$ '))),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(controller: notasCtrl, decoration: const InputDecoration(labelText: 'Notas (opcional)')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: isSaving ? null : () async {
                setDialogState(() => isSaving = true);
                try {
                  await Api.post('/api/v1/precios/matriz', {
                    "categoria": precio['categoria'],
                    "precio_base": double.tryParse(baseCtrl.text) ?? 0,
                    "margen_distribuidor_porc": double.tryParse(mdPorcCtrl.text) ?? 0,
                    "margen_distribuidor_fijo": double.tryParse(mdFijoCtrl.text) ?? 0,
                    "margen_cliente_porc": double.tryParse(mcPorcCtrl.text) ?? 0,
                    "margen_cliente_fijo": double.tryParse(mcFijoCtrl.text) ?? 0,
                    "margen_ruta_porc": double.tryParse(mrPorcCtrl.text) ?? 0,
                    "margen_ruta_fijo": double.tryParse(mrFijoCtrl.text) ?? 0,
                    "notas": notasCtrl.text.trim(),
                  });
                  if (!mounted) return;
                  Navigator.pop(context);
                  _initData();
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Precio actualizado'), backgroundColor: Colors.green));
                } catch (e) {
                  setDialogState(() => isSaving = false);
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
                }
              },
              child: isSaving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Matriz de Precios'), backgroundColor: Colors.orange, foregroundColor: Colors.white),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(12),
              children: [
                const Padding(
                  padding: EdgeInsets.all(8.0),
                  child: Text('Configura precio base y márgenes por categoría (tamaño). Aplica a todas las marcas de esa categoría.', style: TextStyle(color: Colors.grey, fontSize: 12)),
                ),
                ..._precios.map((p) {
                  return Card(
                    child: ListTile(
                      title: Text('Categoría ${p['categoria']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Base: \$${p['precio_base']}'),
                          Text('Distribuidor: \$${p['precio_distribuidor']}'),
                          Text('Cliente: \$${p['precio_cliente']}'),
                          Text('Ruta: \$${p['precio_ruta']}'),
                        ],
                      ),
                      trailing: IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => _editarPrecio(p)),
                    ),
                  );
                }),
              ],
            ),
    );
  }
}

class MisViaticosScreen extends StatefulWidget {
  const MisViaticosScreen({super.key});
  @override
  State<MisViaticosScreen> createState() => _MisViaticosScreenState();
}

class _MisViaticosScreenState extends State<MisViaticosScreen> {
  List<dynamic> _viaticos = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() => _isLoading = true);
    try {
      _viaticos = await Api.get('/api/v1/viaticos/mios') as List<dynamic>;
      setState(() {});
    } catch (e) {
      debugPrint('Error viaticos: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _mostrarDialogoSoporte(int viaticoId) {
    final descCtrl = TextEditingController();
    final montoCtrl = TextEditingController();
    XFile? foto;
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Soportar Gasto de Viático'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(labelText: 'Concepto / Descripción'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: montoCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Valor gastado', prefixText: '\$ '),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () async {
                    final picker = ImagePicker();
                    final picked = await picker.pickImage(source: ImageSource.camera, imageQuality: 70);
                    if (picked != null) {
                      setDialogState(() => foto = picked);
                    }
                  },
                  icon: const Icon(Icons.camera_alt),
                  label: Text(foto == null ? 'Tomar Foto del Recibo' : 'Foto lista (${foto!.name})'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
            ElevatedButton(
              onPressed: isSaving ? null : () async {
                if (descCtrl.text.isEmpty || montoCtrl.text.isEmpty) return;
                setDialogState(() => isSaving = true);
                try {
                  final prefs = await SharedPreferences.getInstance();
                  final token = prefs.getString('token') ?? '';
                  var request = http.MultipartRequest('POST', Uri.parse(ApiConfig.url('/api/v1/viaticos/gastos')));
                  request.headers['Authorization'] = 'Bearer $token';
                  request.fields['descripcion'] = descCtrl.text.trim();
                  request.fields['monto'] = montoCtrl.text.trim();
                  request.fields['viatico_id'] = viaticoId.toString();
                  if (foto != null) {
                    final bytes = await foto!.readAsBytes();
                    request.files.add(http.MultipartFile.fromBytes('foto_recibo', bytes, filename: foto!.name));
                  }
                  final streamed = await request.send();
                  final res = await http.Response.fromStream(streamed);
                  if (res.statusCode != 200) {
                    throw Exception(jsonDecode(res.body)['detail'] ?? 'Error al guardar soporte');
                  }
                  if (!mounted) return;
                  Navigator.pop(ctx);
                  _cargar();
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Soporte enviado'), backgroundColor: Colors.green));
                } catch (e) {
                  setDialogState(() => isSaving = false);
                  if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
                }
              },
              child: isSaving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis Viáticos'),
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
        actions: [IconButton(icon: const Icon(Icons.refresh), onPressed: _cargar)],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _viaticos.isEmpty
              ? const Center(child: Text('No tienes viáticos asignados'))
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _viaticos.length,
                  itemBuilder: (ctx, i) {
                    final v = _viaticos[i];
                    final gastos = v['gastos'] as List;
                    final activo = v['estado'] == 'ACTIVO';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: activo ? Colors.green : Colors.grey.shade300),
                      ),
                      child: ExpansionTile(
                        initiallyExpanded: activo,
                        title: Text('Viático ${v['fecha']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('Entregado: ${formatPesos(v['monto_entregado'])} | Gastado: ${formatPesos(v['total_gastado'])}'),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text('Sobrante', style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
                            Text(formatPesos(v['sobrante']), style: TextStyle(fontWeight: FontWeight.bold, color: (v['sobrante'] as num) >= 0 ? Colors.green : Colors.red)),
                          ],
                        ),
                        children: [
                          if (v['observacion'] != null && v['observacion'].toString().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                              child: Text('Observación: ${v['observacion']}', style: const TextStyle(fontStyle: FontStyle.italic)),
                            ),
                          ...gastos.map((g) => ListTile(
                            dense: true,
                            leading: Icon(Icons.receipt_long, color: g['aprobado'] ? Colors.green : Colors.orange),
                            title: Text(g['descripcion']),
                            subtitle: Text('${g['fecha']} · ${g['aprobado'] ? 'APROBADO' : 'PENDIENTE'}'),
                            trailing: Text('-${formatPesos(g['monto'])}', style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                          )),
                          if (activo)
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: ElevatedButton.icon(
                                onPressed: () => _mostrarDialogoSoporte(v['id']),
                                icon: const Icon(Icons.add_a_photo),
                                label: const Text('Soportar Nuevo Gasto'),
                                style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 45)),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}
class GastosEmpresaScreen extends StatefulWidget {
  const GastosEmpresaScreen({super.key});
  @override
  State<GastosEmpresaScreen> createState() => _GastosEmpresaScreenState();
}

class _GastosEmpresaScreenState extends State<GastosEmpresaScreen> {
  List<dynamic> _gastos = [];
  bool _isLoading = false;
  DateTimeRange? _rangoFechas;

  final _categorias = ['ARRIENDO', 'SERVICIOS', 'NOMINA', 'IMPUESTOS', 'MANTENIMIENTO', 'PAPELERIA', 'COMBUSTIBLE', 'OTROS'];

  @override
  void initState() {
    super.initState();
    _cargar();
  }

    Future<void> _cargar() async {
    setState(() => _isLoading = true);
    try {
      String url = '/api/v1/gastos-empresa';
      if (_rangoFechas != null) {
        final d = _rangoFechas!.start.toIso8601String().split('T')[0];
        final h = _rangoFechas!.end.toIso8601String().split('T')[0];
        url += '?desde=$d&hasta=$h';
      }
      _gastos = await Api.get(url) as List<dynamic>;
      setState(() {});
    } catch (e) {
      debugPrint('Error gastos empresa: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

    void _mostrarDialogoNuevo() {
    final descCtrl = TextEditingController();
    final montoCtrl = TextEditingController();
    String categoria = 'OTROS';
    String metodo = 'EFECTIVO';
    XFile? foto;
    bool isSaving = false;
    String? errorMsg;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ENCABEZADO
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: Colors.red.shade50,
                        child: const Icon(Icons.business_center, color: Colors.red),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Nuevo Gasto de Empresa',
                                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                            Text('Registra egresos administrativos',
                                style: TextStyle(fontSize: 12, color: Colors.grey)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // CONCEPTO
                  TextField(
                    controller: descCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: 'Concepto / Descripción',
                      hintText: 'Ej. Arriendo local, Energía, Papelería...',
                      prefixIcon: const Icon(Icons.description_outlined, color: Colors.grey),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // MONTO
                  TextField(
                    inputFormatters: [PesosInputFormatter()],
                    controller: montoCtrl,
                    keyboardType: TextInputType.number,
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    decoration: InputDecoration(
                      labelText: 'Monto del gasto',
                      prefixText: '\$ ',
                      prefixIcon: const Icon(Icons.attach_money, color: Colors.grey),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // CATEGORÍA
                  DropdownButtonFormField<String>(
                    initialValue: categoria,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Categoría',
                      prefixIcon: const Icon(Icons.category_outlined, color: Colors.grey),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    items: _categorias.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                    onChanged: (v) => setDialogState(() => categoria = v!),
                  ),
                  const SizedBox(height: 14),

                  // MÉTODO DE PAGO
                  DropdownButtonFormField<String>(
                    initialValue: metodo,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Método de pago',
                      prefixIcon: Icon(
                        metodo == 'EFECTIVO' ? Icons.payments : Icons.account_balance,
                        color: Colors.grey,
                      ),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    items: ['EFECTIVO', 'TRANSFERENCIA']
                        .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                        .toList(),
                    onChanged: (v) => setDialogState(() => metodo = v!),
                  ),
                  const SizedBox(height: 16),

                  // ADJUNTAR SOPORTE CON VISTA PREVIA
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () async {
                      final picked = await ImagePicker().pickImage(
                        source: ImageSource.camera,
                        imageQuality: 70,
                      );
                      if (picked != null) setDialogState(() => foto = picked);
                    },
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: foto == null ? Colors.grey.shade50 : Colors.green.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: foto == null ? Colors.grey.shade300 : Colors.green.shade400,
                        ),
                      ),
                      child: Column(
                        children: [
                          if (foto == null) ...[
                            const Icon(Icons.add_a_photo_outlined, color: Colors.grey, size: 28),
                            const SizedBox(height: 6),
                            const Text('Adjuntar factura o recibo',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            const Text('Toca para tomar la foto',
                                style: TextStyle(fontSize: 11, color: Colors.grey)),
                          ] else ...[
                            FutureBuilder(
                              future: foto!.readAsBytes(),
                              builder: (context, snap) {
                                if (!snap.hasData) {
                                  return const SizedBox(
                                    height: 80,
                                    child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                                  );
                                }
                                return ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.memory(
                                    snap.data!,
                                    height: 110,
                                    fit: BoxFit.cover,
                                  ),
                                );
                              },
                            ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.check_circle, color: Colors.green, size: 16),
                                const SizedBox(width: 6),
                                Text(
                                  foto!.name,
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(width: 8),
                                const Text('(Cambiar)',
                                    style: TextStyle(fontSize: 11, color: Colors.blue)),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  if (errorMsg != null) ...[
                    const SizedBox(height: 10),
                    Text(errorMsg!, style: const TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.bold)),
                  ],

                  const SizedBox(height: 20),

                  // BOTONES
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: isSaving ? null : () => Navigator.pop(ctx),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(double.infinity, 46),
                          ),
                          child: const Text('Cancelar', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: isSaving
                              ? null
                              : () async {
                                  if (descCtrl.text.trim().isEmpty || montoCtrl.text.trim().isEmpty) {
                                    setDialogState(() => errorMsg = 'Ingresa el concepto y el monto');
                                    return;
                                  }
                                 final montoVal = parsePesosDouble(montoCtrl.text);
                                  if (montoVal == null || montoVal <= 0) {
                                    setDialogState(() => errorMsg = 'Monto inválido');
                                    return;
                                  }
                                  setDialogState(() {
                                    isSaving = true;
                                    errorMsg = null;
                                  });
                                  try {
                                    final prefs = await SharedPreferences.getInstance();
                                    final token = prefs.getString('token') ?? '';
                                    var req = http.MultipartRequest('POST', Uri.parse(ApiConfig.url('/api/v1/gastos-empresa')));
                                    req.headers['Authorization'] = 'Bearer $token';
                                    req.fields['descripcion'] = descCtrl.text.trim();
                                    req.fields['monto'] = montoVal.toString();
                                    req.fields['categoria'] = categoria;
                                    req.fields['metodo_pago'] = metodo;
                                    if (foto != null) {
                                      final bytes = await foto!.readAsBytes();
                                      req.files.add(http.MultipartFile.fromBytes('foto_recibo', bytes, filename: foto!.name));
                                    }
                                    final streamed = await req.send();
                                    final res = await http.Response.fromStream(streamed);
                                    if (res.statusCode != 200) {
                                      throw Exception('Error al guardar en el servidor');
                                    }
                                    if (!mounted) return;
                                    Navigator.pop(ctx);
                                    _cargar();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Gasto registrado con éxito'), backgroundColor: Colors.green),
                                    );
                                  } catch (e) {
                                    setDialogState(() {
                                      isSaving = false;
                                      errorMsg = 'No se pudo guardar: $e';
                                    });
                                  }
                                },
                          icon: isSaving
                              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Icon(Icons.save),
                          label: Text(isSaving ? 'Guardando...' : 'Guardar'),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 46),
                            backgroundColor: Colors.orange,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    }

      @override
  Widget build(BuildContext context) {
    double total = 0;
    for (var g in _gastos) {
      total += (g['monto'] as num).toDouble();
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gastos de la Empresa'),
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
               actions: [
          if (_rangoFechas != null)
            IconButton(
              icon: const Icon(Icons.clear),
              tooltip: 'Quitar filtro',
              onPressed: () {
                setState(() => _rangoFechas = null);
                _cargar();
              },
            ),
          IconButton(
            icon: const Icon(Icons.date_range),
            tooltip: 'Filtrar por fechas',
            onPressed: () async {
              final picked = await showDateRangePicker(
                context: context,
                firstDate: DateTime(2024),
                lastDate: DateTime(2030),
                initialDateRange: _rangoFechas,
              );
              if (picked != null) {
                setState(() => _rangoFechas = picked);
                _cargar();
              }
            },
          ),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _cargar),
        ],
      ),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.all(16),
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.red.shade200),
            ),
            child: Column(
              children: [
                const Text('TOTAL GASTOS DE EMPRESA', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
                Text(formatPesos(total), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.red)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: ElevatedButton.icon(
              onPressed: _mostrarDialogoNuevo,
              icon: const Icon(Icons.add_business),
              label: const Text('REGISTRAR GASTO DE EMPRESA'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 48),
                backgroundColor: Colors.orange,
                foregroundColor: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _gastos.isEmpty
                    ? const Center(child: Text('No hay gastos de empresa registrados'))
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: _gastos.length,
                        itemBuilder: (ctx, i) {
                          final g = _gastos[i];
                          return Card(
                            margin: const EdgeInsets.only(bottom: 8),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Colors.red.shade50,
                                child: const Icon(Icons.business_center, color: Colors.red),
                              ),
                              title: Text(g['descripcion'], style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text('${g['fecha']} · ${g['categoria']} · ${g['metodo_pago']}'),
                              trailing: Text('-${formatPesos(g['monto'])}', style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 15)),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
class ProveedoresScreen extends StatefulWidget {
  const ProveedoresScreen({super.key});
  @override
  State<ProveedoresScreen> createState() => _ProveedoresScreenState();
}

class _ProveedoresScreenState extends State<ProveedoresScreen> {
  List<dynamic> _proveedores = [];
  bool _isLoading = false;

  @override
  void initState() { super.initState(); _cargar(); }

  Future<void> _cargar() async {
    setState(() => _isLoading = true);
    try {
      _proveedores = await Api.get('/api/v1/proveedores') as List<dynamic>;
      setState(() {});
    } catch (e) { debugPrint('Error proveedores: $e'); }
    finally { setState(() => _isLoading = false); }
  }

  void _dialogo({dynamic prov}) {
    final nom = TextEditingController(text: prov?['nombre'] ?? '');
    final nit = TextEditingController(text: prov?['nit'] ?? '');
    final tel = TextEditingController(text: prov?['telefono'] ?? '');
    final cont = TextEditingController(text: prov?['contacto'] ?? '');
    final dir = TextEditingController(text: prov?['direccion'] ?? '');
    final notas = TextEditingController(text: prov?['notas'] ?? '');
    bool saving = false;
    String? errorMsg;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: Colors.brown.shade50,
                        child: Icon(
                          prov == null ? Icons.local_shipping : Icons.edit,
                          color: Colors.brown,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              prov == null ? 'Nuevo Proveedor' : 'Editar Proveedor',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            const Text(
                              'Datos de contacto y facturación',
                              style: TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: nom,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'Nombre / Razón social *',
                      hintText: 'Ej. Gases del Norte S.A.S.',
                      prefixIcon: const Icon(Icons.business, color: Colors.grey),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nit,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'NIT / Cédula',
                      prefixIcon: const Icon(Icons.badge_outlined, color: Colors.grey),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: tel,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: 'Teléfono',
                      prefixIcon: const Icon(Icons.phone, color: Colors.grey),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: cont,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: 'Persona de contacto',
                      prefixIcon: const Icon(Icons.person_outline, color: Colors.grey),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: dir,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: 'Dirección',
                      prefixIcon: const Icon(Icons.location_on_outlined, color: Colors.grey),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: notas,
                    maxLines: 2,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: 'Notas / Observaciones',
                      prefixIcon: const Icon(Icons.notes, color: Colors.grey),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  if (errorMsg != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      errorMsg!,
                      style: const TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: saving ? null : () => Navigator.pop(ctx),
                          style: TextButton.styleFrom(
                            minimumSize: const Size(double.infinity, 46),
                          ),
                          child: const Text(
                            'Cancelar',
                            style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: saving
                              ? null
                              : () async {
                                  if (nom.text.trim().isEmpty) {
                                    setSt(() => errorMsg = 'El nombre del proveedor es obligatorio');
                                    return;
                                  }
                                  setSt(() {
                                    saving = true;
                                    errorMsg = null;
                                  });
                                  try {
                                    final body = {
                                      "nombre": nom.text.trim(),
                                      "nit": nit.text.trim(),
                                      "telefono": tel.text.trim(),
                                      "contacto": cont.text.trim(),
                                      "direccion": dir.text.trim(),
                                      "notas": notas.text.trim(),
                                    };
                                    if (prov == null) {
                                      await Api.post('/api/v1/proveedores', body);
                                    } else {
                                      await Api.put('/api/v1/proveedores/${prov['id']}', body);
                                    }
                                    if (!mounted) return;
                                    Navigator.pop(ctx);
                                    _cargar();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(prov == null ? 'Proveedor creado' : 'Proveedor actualizado'),
                                        backgroundColor: Colors.green,
                                      ),
                                    );
                                  } catch (e) {
                                    setSt(() {
                                      saving = false;
                                      errorMsg = 'No se pudo guardar: $e';
                                    });
                                  }
                                },
                          icon: saving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                )
                              : const Icon(Icons.save),
                          label: Text(saving ? 'Guardando...' : 'Guardar'),
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(double.infinity, 46),
                            backgroundColor: Colors.orange,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Proveedores'),
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
        actions: [
          IconButton(icon: const Icon(Icons.add), onPressed: () => _dialogo()),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _cargar),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _proveedores.isEmpty
              ? const Center(child: Text('No hay proveedores registrados'))
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _proveedores.length,
                  itemBuilder: (ctx, i) {
                    final p = _proveedores[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: const CircleAvatar(child: Icon(Icons.local_shipping)),
                        title: Text(p['nombre'], style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('NIT: ${p['nit'] ?? '-'} | Tel: ${p['telefono'] ?? '-'}\nContacto: ${p['contacto'] ?? '-'}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, color: Colors.blue),
                              onPressed: () => _dialogo(prov: p),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () async {
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (c) => AlertDialog(
                                    title: const Text('¿Eliminar proveedor?'),
                                    content: Text('Se eliminará "${p['nombre']}".'),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(c, false),
                                        child: const Text('Cancelar'),
                                      ),
                                      TextButton(
                                        onPressed: () => Navigator.pop(c, true),
                                        child: const Text('Eliminar', style: TextStyle(color: Colors.red)),
                                      ),
                                    ],
                                  ),
                                );
                                if (ok != true) return;
                                try {
                                  await Api.delete('/api/v1/proveedores/${p['id']}');
                                  _cargar();
                                } catch (e) {
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('No se puede eliminar (puede tener compras registradas): $e'),
                                        backgroundColor: Colors.red,
                                      ),
                                    );
                                  }
                                }
                              },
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

class ComprasScreen extends StatefulWidget {
  const ComprasScreen({super.key});
  @override
  State<ComprasScreen> createState() => _ComprasScreenState();
}

class _ComprasScreenState extends State<ComprasScreen> {
  List<dynamic> _compras = [];
  List<dynamic> _proveedores = [];
  List<dynamic> _ubicaciones = [];
  List<dynamic> _pipetas = [];
  bool _isLoading = false;

  @override
  void initState() { super.initState(); _initData(); }

     Future<void> _initData() async {
    setState(() => _isLoading = true);
    final results = await Future.wait([
      Api.get('/api/v1/compras').catchError((_) => <dynamic>[]),
      Api.get('/api/v1/proveedores').catchError((_) => <dynamic>[]),
      Api.get('/api/v1/ubicaciones').catchError((_) => <dynamic>[]),
      Api.get('/api/v1/tipos-pipeta').catchError((_) => <dynamic>[]),
    ]);
    if (!mounted) return;
    setState(() {
      _compras = results[0] as List<dynamic>;
      _proveedores = results[1] as List<dynamic>;
      _ubicaciones = results[2] as List<dynamic>;
      _pipetas = results[3] as List<dynamic>;
      _isLoading = false;
    });
  }


    void _dialogoNuevaCompra() {
    int? provId;
    int? ubiId;
    String tipoPago = 'EFECTIVO';
    final factCtrl = TextEditingController();
    final obsCtrl = TextEditingController();
    final Map<int, TextEditingController> cantCtrls = {};
    final Map<int, TextEditingController> precioCtrls = {};
    for (var p in _pipetas) {
      cantCtrls[p['id']] = TextEditingController(text: '0');
      precioCtrls[p['id']] = TextEditingController(text: '');
    }
    bool saving = false;

    double calcularTotal() {
      double total = 0;
      for (var p in _pipetas) {
        final c = int.tryParse(cantCtrls[p['id']]!.text) ?? 0;
        final pr = parsePesosDouble(precioCtrls[p['id']]!.text);
        total += c * pr;
      }
      return total;
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 620, maxWidth: 760),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const CircleAvatar(
                          backgroundColor: Color(0xFFFFF3E0),
                          child: Icon(Icons.shopping_cart_checkout, color: Colors.orange),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text('Registrar Compra', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        ),
                        IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(ctx)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: provId,
                            isExpanded: true,
                            decoration: const InputDecoration(labelText: 'Proveedor', prefixIcon: Icon(Icons.local_shipping)),
                            items: _proveedores.map((p) => DropdownMenuItem<int>(value: p['id'], child: Text(p['nombre'], overflow: TextOverflow.ellipsis))).toList(),
                            onChanged: (v) => setSt(() => provId = v),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<int>(
                            initialValue: ubiId,
                            isExpanded: true,
                            decoration: const InputDecoration(labelText: 'Bodega destino', prefixIcon: Icon(Icons.warehouse)),
                            items: _ubicaciones.map((u) => DropdownMenuItem<int>(value: u['id'], child: Text('${u['codigo']} - ${u['nombre']}', overflow: TextOverflow.ellipsis))).toList(),
                            onChanged: (v) => setSt(() => ubiId = v),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: tipoPago,
                            decoration: const InputDecoration(labelText: 'Tipo de pago', prefixIcon: Icon(Icons.payments)),
                            items: ['EFECTIVO', 'TRANSFERENCIA', 'CREDITO'].map((t) => DropdownMenuItem(value: t, child: Text(t))).toList(),
                            onChanged: (v) => setSt(() => tipoPago = v!),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: factCtrl,
                            decoration: const InputDecoration(labelText: 'N° Factura / Remisión', prefixIcon: Icon(Icons.receipt_long)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Text('Cantidades y costo unitario:', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(height: 8),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 340,
                        mainAxisExtent: 78,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 8,
                      ),
                      itemCount: _pipetas.length,
                      itemBuilder: (ctx, i) {
                        final p = _pipetas[i];
                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.orange.shade200),
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 50,
                                child: Text(p['codigo'], style: const TextStyle(fontWeight: FontWeight.bold)),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: TextField(
                                  controller: cantCtrls[p['id']],
                                  keyboardType: TextInputType.number,
                                  textAlign: TextAlign.center,
                                  onChanged: (_) => setSt(() {}),
                                  decoration: const InputDecoration(labelText: 'Cant', isDense: true, contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 6)),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                flex: 2,
                                child: TextField(
                                  controller: precioCtrls[p['id']],
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [PesosInputFormatter()],
                                  textAlign: TextAlign.right,
                                  onChanged: (_) => setSt(() {}),
                                  decoration: const InputDecoration(labelText: 'Costo Unit', prefixText: '\$ ', isDense: true, contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 6)),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: obsCtrl,
                      decoration: const InputDecoration(labelText: 'Observación', prefixIcon: Icon(Icons.notes)),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.blue.shade200),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('TOTAL COMPRA:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                          Text(formatPesos(calcularTotal()), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: Colors.blue)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          onPressed: saving
                              ? null
                              : () async {
                                  if (provId == null || ubiId == null) {
                                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Selecciona proveedor y bodega'), backgroundColor: Colors.orange));
                                    return;
                                  }
                                  List<Map<String, dynamic>> detalles = [];
                                  for (var p in _pipetas) {
                                    final c = int.tryParse(cantCtrls[p['id']]!.text) ?? 0;
                                    final pr = parsePesosDouble(precioCtrls[p['id']]!.text);
                                    if (c > 0) {
                                      detalles.add({"tipo_pipeta_id": p['id'], "cantidad_llenos": c, "precio_unitario": pr});
                                    }
                                  }
                                  if (detalles.isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Ingresa al menos una cantidad mayor a 0'), backgroundColor: Colors.orange));
                                    return;
                                  }
                                  setSt(() => saving = true);
                                  try {
                                    await Api.post('/api/v1/compras', {
                                      "proveedor_id": provId,
                                      "ubicacion_id": ubiId,
                                      "numero_factura": factCtrl.text.trim(),
                                      "tipo_pago": tipoPago,
                                      "observacion": obsCtrl.text.trim(),
                                      "detalles": detalles,
                                    });
                                    if (!mounted) return;
                                    Navigator.pop(ctx);
                                    _initData();
                                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Compra registrada con éxito'), backgroundColor: Colors.green));
                                  } catch (e) {
                                    setSt(() => saving = false);
                                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red));
                                  }
                                },
                          icon: saving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.save),
                          label: Text(saving ? 'Guardando...' : 'Guardar Compra'),
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Compras / Entradas de Inventario'),
        backgroundColor: Colors.orange,
        foregroundColor: Colors.white,
        actions: [
          IconButton(icon: const Icon(Icons.add_shopping_cart), onPressed: _dialogoNuevaCompra),
          IconButton(icon: const Icon(Icons.refresh), onPressed: _initData),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _compras.isEmpty
              ? const Center(child: Text('No hay compras registradas'))
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _compras.length,
                  itemBuilder: (ctx, i) {
                    final c = _compras[i];
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: const CircleAvatar(child: Icon(Icons.inventory)),
                        title: Text('${c['proveedor']} · Fact: ${c['numero_factura'] ?? 'S/N'}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${c['fecha']} | Bodega: ${c['ubicacion']} | Pago: ${c['tipo_pago']}\nSaldo pendiente: ${formatPesos(c['saldo_pendiente'])}'),
                        trailing: Text(formatPesos(c['total']), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.blue)),
                      ),
                    );
                  },
                ),
    );
  }
}

class MilesColombiaInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    if (newValue.text.isEmpty) return newValue;
    final numStr = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (numStr.isEmpty) return newValue.copyWith(text: '');
    final formatted = numStr.replaceAllMapped(
        RegExp(r'(\d)(?=(\d{3})+(?!\d))'), (m) => '${m[1]}.');
    return newValue.copyWith(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}