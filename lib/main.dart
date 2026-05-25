import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tienda de Ropa - CRUD',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const HomePage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _paginaActual = 0;

  // ---------------- PANTALLAS DE NAVEGACIÓN ----------------
  final List<Widget> _pantallas = [
    const PantallaProductos(), // Lo que ya teníamos
    const PantallaClientes(),  // LO NUEVO
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _pantallas[_paginaActual],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _paginaActual,
        onTap: (index) {
          setState(() {
            _paginaActual = index;
          });
        },
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.shopping_bag), label: 'Productos'),
          BottomNavigationBarItem(icon: Icon(Icons.people), label: 'Clientes'),
        ],
      ),
    );
  }
}

// ==================================================
// 🔹🔹🔹 SECCIÓN ANTERIOR: PRODUCTOS 🔹🔹🔹
// ==================================================
class PantallaProductos extends StatefulWidget {
  const PantallaProductos({super.key});

  @override
  State<PantallaProductos> createState() => _PantallaProductosState();
}

class _PantallaProductosState extends State<PantallaProductos> {
  final FirebaseFirestore db = FirebaseFirestore.instance;
  final TextEditingController nombreCtrl = TextEditingController();
  final TextEditingController precioCtrl = TextEditingController();

  Future<void> agregarProducto() async {
    if (nombreCtrl.text.isEmpty || precioCtrl.text.isEmpty) return;
    await db.collection("productos").add({
      "nombre": nombreCtrl.text,
      "precio": double.tryParse(precioCtrl.text) ?? 0.0,
    });
    limpiarYCerrar();
  }

  Future<void> actualizarProducto(String id) async {
    if (nombreCtrl.text.isEmpty || precioCtrl.text.isEmpty) return;
    await db.collection("productos").doc(id).update({
      "nombre": nombreCtrl.text,
      "precio": double.tryParse(precioCtrl.text) ?? 0.0,
    });
    limpiarYCerrar();
  }

  Future<void> eliminarProducto(String id) async {
    await db.collection("productos").doc(id).delete();
  }

  void limpiarYCerrar() {
    nombreCtrl.clear();
    precioCtrl.clear();
    Navigator.pop(context);
  }

  void mostrarFormulario({String? docId, Map<String, dynamic>? datos}) {
    if (datos != null) {
      nombreCtrl.text = datos['nombre'];
      precioCtrl.text = datos['precio'].toString();
    } else {
      nombreCtrl.clear();
      precioCtrl.clear();
    }

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(docId == null ? "Agregar Producto" : "Editar Producto"),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nombreCtrl, decoration: const InputDecoration(labelText: "Nombre")),
          TextField(controller: precioCtrl, decoration: const InputDecoration(labelText: "Precio"), keyboardType: TextInputType.number),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancelar")),
          TextButton(
            onPressed: () => docId == null ? agregarProducto() : actualizarProducto(docId),
            child: const Text("Guardar"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Gestión de Productos")),
      floatingActionButton: FloatingActionButton(onPressed: () => mostrarFormulario(), child: const Icon(Icons.add)),
      body: StreamBuilder<QuerySnapshot>(
        stream: db.collection("productos").snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) return const Center(child: Text("No hay productos"));

          return ListView(
            children: snapshot.data!.docs.map((doc) {
              final datos = doc.data() as Map<String, dynamic>;
              return ListTile(
                title: Text(datos['nombre']),
                subtitle: Text("Precio: \$${datos['precio']}"),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(icon: const Icon(Icons.edit, color: Colors.blue), onPressed: () => mostrarFormulario(docId: doc.id, datos: datos)),
                  IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => eliminarProducto(doc.id)),
                ]),
              );
            }).toList(),
          );
        },
      ),
    );
  }
}

// ==================================================
// 🔹🔹🔹 SECCIÓN NUEVA: CLIENTES 🔹🔹🔹
// ==================================================
class PantallaClientes extends StatefulWidget {
  const PantallaClientes({super.key});

  @override
  State<PantallaClientes> createState() => _PantallaClientesState();
}

class _PantallaClientesState extends State<PantallaClientes> {
  final FirebaseFirestore db = FirebaseFirestore.instance;

  // CONTROLADORES DEL FORMULARIO
  final TextEditingController nombreCtrl = TextEditingController();
  final TextEditingController cedulaCtrl = TextEditingController();
  final TextEditingController telefonoCtrl = TextEditingController();
  final TextEditingController correoCtrl = TextEditingController();

  // Controlador para BUSCAR por Cédula
  final TextEditingController buscarCedulaCtrl = TextEditingController();

  // Variable para controlar la consulta filtrada
  bool _mostrarSoloHoy = false;

  // ==================================================
  // 1. CREAR CLIENTE
  // ==================================================
  Future<void> crearCliente() async {
    if (!validarCampos()) return;

    await db.collection("clientes").add({
      "nombre": nombreCtrl.text,
      "cedula": cedulaCtrl.text,
      "telefono": telefonoCtrl.text,
      "correo": correoCtrl.text,
      "fechaRegistro": Timestamp.now(), // GUARDAMOS LA FECHA PARA FILTRAR LUEGO
    });

    limpiarCampos();
    Navigator.pop(context);
    mensaje("Cliente creado exitosamente ✅");
  }

  // ==================================================
  // 2. ACTUALIZAR CLIENTE
  // ==================================================
  Future<void> actualizarCliente(String docId) async {
    if (!validarCampos()) return;

    await db.collection("clientes").doc(docId).update({
      "nombre": nombreCtrl.text,
      "cedula": cedulaCtrl.text,
      "telefono": telefonoCtrl.text,
      "correo": correoCtrl.text,
      // No actualizamos la fecha de registro
    });

    limpiarCampos();
    Navigator.pop(context);
    mensaje("Cliente actualizado ✅");
  }

  // ==================================================
  // 3. ELIMINAR CLIENTE
  // ==================================================
  Future<void> eliminarCliente(String docId) async {
    await db.collection("clientes").doc(docId).delete();
    mensaje("Cliente eliminado ❌");
  }

  // ==================================================
  // 4. CONSULTA ESPECÍFICA (POR CÉDULA)
  // ==================================================
  Stream<QuerySnapshot> consultaEspecificaPorCedula(String cedula) {
    return db.collection("clientes").where("cedula", isEqualTo: cedula).snapshots();
  }

  // ==================================================
  // 5. CONSULTA MASIVA (FILTRADA POR FECHA)
  // ==================================================
  Stream<QuerySnapshot> consultaMasivaPorFecha() {
    // Si está activado el filtro, muestra solo los de HOY
    if (_mostrarSoloHoy) {
      DateTime hoy = DateTime.now();
      DateTime inicioDia = DateTime(hoy.year, hoy.month, hoy.day);
      DateTime finDia = hoy.add(const Duration(days: 1));

      return db
          .collection("clientes")
          .where("fechaRegistro", isGreaterThanOrEqualTo: Timestamp.fromDate(inicioDia))
          .where("fechaRegistro", isLessThan: Timestamp.fromDate(finDia))
          .snapshots();
    } else {
      // Si no hay filtro, muestra TODOS
      return db.collection("clientes").orderBy("fechaRegistro", descending: true).snapshots();
    }
  }

  // ==================================================
  // METODOS AUXILIARES
  // ==================================================
  bool validarCampos() {
    if (nombreCtrl.text.isEmpty || cedulaCtrl.text.isEmpty || telefonoCtrl.text.isEmpty || correoCtrl.text.isEmpty) {
      mensaje("Todos los campos son obligatorios ⚠️");
      return false;
    }
    return true;
  }

  void limpiarCampos() {
    nombreCtrl.clear();
    cedulaCtrl.clear();
    telefonoCtrl.clear();
    correoCtrl.clear();
  }

  void mensaje(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  // Mostrar formulario para CREAR o EDITAR
  void mostrarFormularioCliente({String? docId, Map<String, dynamic>? datos}) {
    if (datos != null) {
      nombreCtrl.text = datos['nombre'];
      cedulaCtrl.text = datos['cedula'];
      telefonoCtrl.text = datos['telefono'];
      correoCtrl.text = datos['correo'];
    } else {
      limpiarCampos();
    }

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(docId == null ? "Nuevo Cliente" : "Editar Cliente"),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: nombreCtrl, decoration: const InputDecoration(labelText: "Nombre Completo")),
            TextField(controller: cedulaCtrl, decoration: const InputDecoration(labelText: "Cédula / DNI"), keyboardType: TextInputType.number),
            TextField(controller: telefonoCtrl, decoration: const InputDecoration(labelText: "Teléfono"), keyboardType: TextInputType.phone),
            TextField(controller: correoCtrl, decoration: const InputDecoration(labelText: "Correo Electrónico"), keyboardType: TextInputType.emailAddress),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancelar")),
          TextButton(
            onPressed: () => docId == null ? crearCliente() : actualizarCliente(docId),
            child: const Text("Guardar", style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Gestión de Clientes"),
        actions: [
          // 🔘 BOTÓN DE FILTRO POR FECHA (Punto: Consulta Masiva)
          IconButton(
            icon: Icon(_mostrarSoloHoy ? Icons.filter_alt : Icons.filter_alt_outlined, color: Colors.white),
            tooltip: _mostrarSoloHoy ? "Mostrar todos" : "Filtrar registrados hoy",
            onPressed: () {
              setState(() {
                _mostrarSoloHoy = !_mostrarSoloHoy;
              });
            },
          )
        ],
      ),

      // 🔍 BARRA DE BÚSQUEDA POR CÉDULA (Punto: Consulta Específica)
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            color: Colors.grey[200],
            child: TextField(
              controller: buscarCedulaCtrl,
              decoration: const InputDecoration(
                hintText: "🔍 Buscar cliente por número de cédula...",
                border: OutlineInputBorder(),
                filled: true,
                fillColor: Colors.white,
              ),
              onChanged: (value) {
                setState(() {}); // Actualizar la lista al escribir
              },
            ),
          ),

          // 📋 LISTA DE CLIENTES
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              // 👇 LÓGICA: Si escribe algo en el buscador -> BUSCAR POR CEDULA, sino -> MOSTRAR POR FECHA
              stream: buscarCedulaCtrl.text.isNotEmpty
                  ? consultaEspecificaPorCedula(buscarCedulaCtrl.text)
                  : consultaMasivaPorFecha(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return const Center(child: Text("Error al cargar datos"));
                }
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(child: Text("Sin registros"));
                }

                return ListView(
                  children: snapshot.data!.docs.map((doc) {
                    final datos = doc.data() as Map<String, dynamic>;
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      elevation: 2,
                      child: ListTile(
                        leading: const Icon(Icons.person, color: Colors.green),
                        title: Text(datos['nombre']),
                        subtitle: Text("Cédula: ${datos['cedula']} | Tel: ${datos['telefono']}"),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // ✏️ ACTUALIZAR
                            IconButton(
                              icon: const Icon(Icons.edit, color: Colors.blue),
                              onPressed: () => mostrarFormularioCliente(docId: doc.id, datos: datos),
                            ),
                            // 🗑️ ELIMINAR
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => eliminarCliente(doc.id),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ),
        ],
      ),

      // ➕ BOTÓN AGREGAR NUEVO
      floatingActionButton: FloatingActionButton(
        onPressed: () => mostrarFormularioCliente(),
        backgroundColor: Colors.green,
        child: const Icon(Icons.person_add),
      ),
    );
  }
}
