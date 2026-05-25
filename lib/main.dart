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
      title: 'CRUD Firebase',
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
  final FirebaseFirestore db = FirebaseFirestore.instance;
  final TextEditingController nombreCtrl = TextEditingController();
  final TextEditingController precioCtrl = TextEditingController();

  // CREAR
  Future<void> agregarProducto() async {
    if (nombreCtrl.text.isEmpty || precioCtrl.text.isEmpty) return;
    try {
      await db.collection("productos").add({
        "nombre": nombreCtrl.text,
        "precio": double.tryParse(precioCtrl.text) ?? 0.0,
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e")),
        );
      }
    }
    nombreCtrl.clear();
    precioCtrl.clear();
    if (mounted) Navigator.pop(context);
  }

  // ACTUALIZAR
  Future<void> actualizarProducto(String id) async {
    if (nombreCtrl.text.isEmpty || precioCtrl.text.isEmpty) return;
    try {
      await db.collection("productos").doc(id).update({
        "nombre": nombreCtrl.text,
        "precio": double.tryParse(precioCtrl.text) ?? 0.0,
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e")),
        );
      }
    }
    nombreCtrl.clear();
    precioCtrl.clear();
    if (mounted) Navigator.pop(context);
  }

  // ELIMINAR
  Future<void> eliminarProducto(String id) async {
    await db.collection("productos").doc(id).delete();
  }

  // FORMULARIO
  void mostrarFormulario({String? docId, Map<String, dynamic>? datos}) {
    if (datos != null) {
      nombreCtrl.text = datos['nombre'] ?? '';
      precioCtrl.text = datos['precio']?.toString() ?? '';
    } else {
      nombreCtrl.clear();
      precioCtrl.clear();
    }

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(docId == null ? "Agregar Producto" : "Editar Producto"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nombreCtrl,
              decoration: const InputDecoration(labelText: "Nombre"),
            ),
            TextField(
              controller: precioCtrl,
              decoration: const InputDecoration(labelText: "Precio"),
              keyboardType: TextInputType.numberWithOptions(decimal: true),
            ),
          ],
        ),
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
      appBar: AppBar(title: const Text("CRUD - Firebase Firestore")),
      floatingActionButton: FloatingActionButton(
        onPressed: () => mostrarFormulario(),
        child: const Icon(Icons.add),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: db.collection("productos").snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text("Ocurrió un error"));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text("No hay productos"));
          }

          return ListView(
            children: snapshot.data!.docs.map((doc) {
              final datos = doc.data() as Map<String, dynamic>;
              return ListTile(
                title: Text(datos['nombre'] ?? ''),
                subtitle: Text("Precio: \$${datos['precio']}"),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.edit, color: Colors.blue),
                      onPressed: () => mostrarFormulario(docId: doc.id, datos: datos),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => eliminarProducto(doc.id),
                    ),
                  ],
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }
}