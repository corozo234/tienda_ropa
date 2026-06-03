import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';

// ✅ DEFINIMOS LOS ADMINISTRADORES FIJOS AQUÍ (NO SE REGISTRAN, YA EXISTEN)
const List<Map<String, String>> ADMIN_USERS = [
  {
    'email': 'admin1@tienda.com',
    'password': 'admin123',
    'nombre': 'Administrador Principal',
  },
  {
    'email': 'admin2@tienda.com',
    'password': 'admin456',
    'nombre': 'Administrador Secundario',
  },
];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tienda de Ropa',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
      ),
      home: const AuthGate(),
      debugShowCheckedModeBanner: false,
    );
  }
}

void _showConfigDialog(
  BuildContext context,
  String action,
  FirebaseAuthException e,
) {
  showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Configuración de Firebase no encontrada'),
      content: SingleChildScrollView(
        child: ListBody(
          children: [
            Text('Se detectó un error al realizar $action: ${e.code}.'),
            const SizedBox(height: 8),
            const Text('Pasos para resolver:'),
            const SizedBox(height: 6),
            const Text(
              '1) En Firebase Console, en Authentication -> Sign-in method, habilita Email/Password.',
            ),
            const SizedBox(height: 4),
            const Text(
              '2) En Authentication -> Settings, añade `localhost` y `127.0.0.1` a Authorized domains.',
            ),
            const SizedBox(height: 4),
            const Text(
              '3) Verifica que los valores en lib/firebase_options.dart (apiKey, appId, projectId, authDomain) coincidan exactamente con la Web App registrada en Firebase Console.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cerrar'),
        ),
      ],
    ),
  );
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final user = snapshot.data;
        if (user == null) {
          return const LoginPage();
        }

        // ✅ VERIFICACIÓN DE ADMINISTRADORES FIJOS
        final esAdminFijo = ADMIN_USERS.any(
          (admin) => admin['email'] == user.email,
        );
        if (esAdminFijo) {
          final adminData = ADMIN_USERS.firstWhere(
            (a) => a['email'] == user.email,
          );
          return MainMenuPage(
            userEmail: user.email ?? '',
            userRole: 'admin',
            userUid: user.uid,
            userName: adminData['nombre'] ?? 'Administrador',
          );
        }

        return FutureBuilder<DocumentSnapshot>(
          future: FirebaseFirestore.instance
              .collection('usuarios')
              .doc(user.uid)
              .get(),
          builder: (context, userSnapshot) {
            if (userSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            if (!userSnapshot.hasData ||
                !(userSnapshot.data?.exists ?? false)) {
              return MainMenuPage(
                userEmail: user.email ?? '',
                userRole: 'cliente',
                userUid: user.uid,
                userName: user.email?.split('@').first ?? 'Cliente',
              );
            }
            final userData = userSnapshot.data!.data() as Map<String, dynamic>;
            final role = userData['rol'] as String? ?? 'cliente';
            final nombre = userData['nombre'] as String? ?? 'Usuario';
            return MainMenuPage(
              userEmail: user.email ?? '',
              userRole: role,
              userUid: user.uid,
              userName: nombre,
            );
          },
        );
      },
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController emailCtrl = TextEditingController();
  final TextEditingController passwordCtrl = TextEditingController();
  bool isLoading = false;

  Future<void> login() async {
    final email = emailCtrl.text.trim();
    final password = passwordCtrl.text.trim();
    if (email.isEmpty || password.isEmpty) {
      showMessage('Ingresa correo y contraseña.');
      return;
    }

    // ✅ VERIFICAMOS SI ES UNO DE LOS ADMINS FIJOS ANTES DE LLAMAR A FIREBASE
    final adminEncontrado = ADMIN_USERS.any(
      (admin) => admin['email'] == email && admin['password'] == password,
    );

    setState(() => isLoading = true);
    try {
      final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = credential.user;
      if (user != null) {
        final db = FirebaseFirestore.instance;
        final userDoc = await db.collection('usuarios').doc(user.uid).get();

        // Si es admin, aseguramos que en la base de datos tenga el rol correcto
        if (adminEncontrado) {
          await db.collection('usuarios').doc(user.uid).set({
            'nombre': ADMIN_USERS.firstWhere(
              (a) => a['email'] == email,
            )['nombre'],
            'email': email,
            'rol': 'admin',
            'telefono': '',
            'createdAt': Timestamp.now(),
          }, SetOptions(merge: true));
        }
        // Si es cliente nuevo, creamos su perfil
        else if (!userDoc.exists) {
          await db.collection('usuarios').doc(user.uid).set({
            'nombre': email.split('@').first,
            'email': email,
            'rol': 'cliente',
            'telefono': '',
            'createdAt': Timestamp.now(),
          });
        }
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'configuration-not-found') {
        _showConfigDialog(context, 'Login', e);
      } else {
        showMessage('Error: ${e.message ?? 'Verifica tus datos'}');
      }
    } catch (_) {
      showMessage('Error inesperado al iniciar sesión.');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void showMessage(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Image.asset('img/Logo.png', height: 160),
                const SizedBox(height: 24),
                const Text(
                  'Bienvenido a Tienda de Ropa',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Inicia sesión con tu cuenta para acceder a la tienda.',
                  style: TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: emailCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Correo electrónico',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: passwordCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Contraseña',
                    border: OutlineInputBorder(),
                  ),
                  obscureText: true,
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: isLoading ? null : login,
                  child: Text(isLoading ? 'Ingresando...' : 'Ingresar'),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const RegisterPage()),
                    );
                  },
                  child: const Text(
                    '¿No tienes cuenta? Regístrate como cliente',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final TextEditingController nameCtrl = TextEditingController();
  final TextEditingController emailCtrl = TextEditingController();
  final TextEditingController passwordCtrl = TextEditingController();
  final TextEditingController phoneCtrl = TextEditingController();
  bool isLoading = false;

  Future<void> register() async {
    // ✅ CORRECCIÓN: AHORA SÍ GUARDA BIEN LOS DATOS
    final nombre = nameCtrl.text.trim();
    final email = emailCtrl.text.trim();
    final password = passwordCtrl.text.trim();
    final telefono = phoneCtrl.text.trim();

    if (nombre.isEmpty ||
        email.isEmpty ||
        password.isEmpty ||
        telefono.isEmpty) {
      showMessage('Completa todos los campos.');
      return;
    }

    setState(() => isLoading = true);
    try {
      final credential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(email: email, password: password);
      final user = credential.user;
      if (user != null) {
        final db = FirebaseFirestore.instance;

        // ✅ AHORA AQUÍ SE GUARDA EL NOMBRE REAL, NO EL DEL CORREO
        await db.collection('usuarios').doc(user.uid).set({
          'nombre':
              nombre, // <-- ANTES ESTA LÍNEA ESTABA MAL, AHORA ES CORRECTA
          'email': email,
          'rol': 'cliente',
          'telefono': telefono,
          'createdAt': Timestamp.now(),
        });

        await db.collection('clientes').add({
          'nombre': nombre,
          'cedula': '',
          'telefono': telefono,
          'correo': email,
          'fechaRegistro': Timestamp.now(),
        });

        if (!mounted) return;
        showMessage('Registro exitoso. Ahora inicia sesión.');
        Navigator.pop(context);
      }
    } on FirebaseAuthException catch (e) {
      if (e.code == 'configuration-not-found') {
        _showConfigDialog(context, 'Registro', e);
      } else {
        showMessage('${e.code}: ${e.message ?? 'Error al registrar usuario.'}');
      }
    } catch (_) {
      showMessage('Error inesperado al registrar.');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void showMessage(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Registro de Cliente')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Regístrate como cliente',
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nombre completo',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: emailCtrl,
                decoration: const InputDecoration(
                  labelText: 'Correo electrónico',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: phoneCtrl,
                decoration: const InputDecoration(
                  labelText: 'Teléfono',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 14),
              TextField(
                controller: passwordCtrl,
                decoration: const InputDecoration(
                  labelText: 'Contraseña',
                  border: OutlineInputBorder(),
                ),
                obscureText: true,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: isLoading ? null : register,
                child: Text(isLoading ? 'Registrando...' : 'Registrar cuenta'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MainMenuPage extends StatefulWidget {
  final String userEmail;
  final String userRole;
  final String userUid;
  final String userName;

  const MainMenuPage({
    super.key,
    required this.userEmail,
    required this.userRole,
    required this.userUid,
    required this.userName,
  });

  @override
  State<MainMenuPage> createState() => _MainMenuPageState();
}

class _MainMenuPageState extends State<MainMenuPage> {
  int selectedIndex = 0;

  List<Widget> _buildPages() {
    if (widget.userRole == 'admin') {
      return [
        InicioPage(userRole: widget.userRole, onNavigate: _onNavigate),
        ProductCatalogPage(isAdmin: true),
        ClientesPage(),
        AdminPage(),
      ];
    }
    return [
      InicioPage(userRole: widget.userRole, onNavigate: _onNavigate),
      ProductCatalogPage(isAdmin: false, userUid: widget.userUid),
      CartPage(userUid: widget.userUid),
      ContactoPage(userUid: widget.userUid),
      ReservasPage(userUid: widget.userUid),
    ];
  }

  List<String> _buildTitles() {
    if (widget.userRole == 'admin') {
      return ['Inicio', 'Catálogo', 'Clientes', 'Administración'];
    }
    return ['Inicio', 'Catálogo', 'Carrito', 'Contacto', 'Reservas'];
  }

  List<IconData> _buildIcons() {
    if (widget.userRole == 'admin') {
      return [
        Icons.home,
        Icons.shopping_bag,
        Icons.people,
        Icons.admin_panel_settings,
      ];
    }
    return [
      Icons.home,
      Icons.shopping_bag,
      Icons.shopping_cart,
      Icons.contact_mail,
      Icons.event_available,
    ];
  }

  void _onNavigate(int index) {
    if (mounted) setState(() => selectedIndex = index);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final titles = _buildTitles();
    final icons = _buildIcons();
    final pages = _buildPages();

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[selectedIndex]),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Cerrar sesión',
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
      drawer: Drawer(
        child: Column(
          children: [
            UserAccountsDrawerHeader(
              accountName: Text(widget.userName),
              accountEmail: Text(widget.userEmail),
              currentAccountPicture: CircleAvatar(
                backgroundImage: const AssetImage('img/Logo.png'),
                backgroundColor: Colors.white,
              ),
              decoration: BoxDecoration(
                color: widget.userRole == 'admin'
                    ? Colors.redAccent
                    : Colors.indigo,
              ),
            ),
            ...List.generate(titles.length, (index) {
              return ListTile(
                leading: Icon(icons[index]),
                title: Text(titles[index]),
                selected: selectedIndex == index,
                onTap: () => _onNavigate(index),
              );
            }),
            const Spacer(),
            Container(
              padding: const EdgeInsets.all(12),
              color: widget.userRole == 'admin'
                  ? Colors.redAccent.withOpacity(0.1)
                  : Colors.indigo.withOpacity(0.1),
              child: Row(
                children: [
                  Icon(
                    Icons.verified_user,
                    color: widget.userRole == 'admin'
                        ? Colors.redAccent
                        : Colors.indigo,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Rol: ${widget.userRole.toUpperCase()}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: widget.userRole == 'admin'
                          ? Colors.redAccent
                          : Colors.indigo,
                    ),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.exit_to_app, color: Colors.grey),
              title: const Text('Cerrar sesión'),
              onTap: () => FirebaseAuth.instance.signOut(),
            ),
          ],
        ),
      ),
      body: pages[selectedIndex],
    );
  }
}

class InicioPage extends StatelessWidget {
  final String userRole;
  final void Function(int) onNavigate;

  const InicioPage({
    super.key,
    required this.userRole,
    required this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    final serviceCards = userRole == 'admin'
        ? [
            ServiceCard(
              title: 'Editar catálogo',
              subtitle: 'Gestiona productos con imagenes y precios.',
              onTap: () => onNavigate(1),
            ),
            ServiceCard(
              title: 'Clientes',
              subtitle: 'Revisa y administra clientes registrados.',
              onTap: () => onNavigate(2),
            ),
            ServiceCard(
              title: 'Panel administrativo',
              subtitle: 'Ve métricas y reservas recientes.',
              onTap: () => onNavigate(3),
            ),
          ]
        : [
            ServiceCard(
              title: 'Catálogo de productos',
              subtitle: 'Explora productos con imágenes y agrega al carrito.',
              onTap: () => onNavigate(1),
            ),
            ServiceCard(
              title: 'Contacto',
              subtitle: 'Envía tu consulta al equipo.',
              onTap: () => onNavigate(3),
            ),
            ServiceCard(
              title: 'Reservas',
              subtitle: 'Reserva tu atención o compra.',
              onTap: () => onNavigate(4),
            ),
            ServiceCard(
              title: 'Carrito',
              subtitle: 'Revisa tus productos guardados.',
              onTap: () => onNavigate(2),
            ),
          ];

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Image.asset('img/Logo.png', height: 180),
          const SizedBox(height: 16),
          const Text(
            'Bienvenido a Tienda de Ropa',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Text(
            userRole == 'admin'
                ? 'Accede al panel administrativo y gestiona el catálogo de productos.'
                : 'Explora productos, contacto y reservas. Agrega items al carrito para comprar.',
            style: const TextStyle(fontSize: 16, height: 1.5),
          ),
          const SizedBox(height: 24),
          const Text(
            'Servicios disponibles',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          ...serviceCards,
          const SizedBox(height: 24),
          const Text(
            'Productos destacados',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          const FeaturedProductCard(
            name: 'Camisa casual',
            description: 'Comodidad y estilo para el día a día.',
            price: '25.99',
            imageUrl: 'https://via.placeholder.com/120',
          ),
          const FeaturedProductCard(
            name: 'Chaqueta urbana',
            description: 'Look moderno para cualquier temporada.',
            price: '49.90',
            imageUrl: 'https://via.placeholder.com/120',
          ),
          const FeaturedProductCard(
            name: 'Vestido elegante',
            description: 'Perfecto para eventos especiales.',
            price: '65.00',
            imageUrl: 'https://via.placeholder.com/120',
          ),
        ],
      ),
    );
  }
}

class ServiceCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const ServiceCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: ListTile(
        onTap: onTap,
        leading: const Icon(Icons.check_circle_outline, color: Colors.indigo),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
      ),
    );
  }
}

class FeaturedProductCard extends StatelessWidget {
  final String name;
  final String description;
  final String price;
  final String imageUrl;

  const FeaturedProductCard({
    super.key,
    required this.name,
    required this.description,
    required this.price,
    required this.imageUrl,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: ListTile(
        leading: Image.network(
          imageUrl,
          width: 60,
          height: 60,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stack) =>
              const Icon(Icons.image_not_supported),
        ),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(description),
        trailing: Text(
          '\$$price',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

class ProductCatalogPage extends StatefulWidget {
  final bool isAdmin;
  final String? userUid;

  const ProductCatalogPage({super.key, required this.isAdmin, this.userUid});

  @override
  State<ProductCatalogPage> createState() => _ProductCatalogPageState();
}

class _ProductCatalogPageState extends State<ProductCatalogPage> {
  final FirebaseFirestore db = FirebaseFirestore.instance;
  final TextEditingController searchCtrl = TextEditingController();
  final TextEditingController nombreCtrl = TextEditingController();
  final TextEditingController precioCtrl = TextEditingController();
  final TextEditingController descripcionCtrl = TextEditingController();
  final TextEditingController imagenCtrl = TextEditingController();
  String? editingProductId;

  Stream<QuerySnapshot> productStream() {
    return db
        .collection('productos')
        .orderBy('creado', descending: true)
        .snapshots();
  }

  Future<void> addOrUpdateProduct() async {
    if (nombreCtrl.text.isEmpty ||
        precioCtrl.text.isEmpty ||
        imagenCtrl.text.isEmpty) {
      showMessage('Nombre, precio e imagen son obligatorios.');
      return;
    }
    final data = {
      'nombre': nombreCtrl.text.trim(),
      'precio': double.tryParse(precioCtrl.text.trim()) ?? 0.0,
      'descripcion': descripcionCtrl.text.trim(),
      'imagenUrl': imagenCtrl.text.trim(),
      'creado': Timestamp.now(),
    };
    if (editingProductId == null) {
      await db.collection('productos').add(data);
      showMessage('Producto agregado.');
    } else {
      await db.collection('productos').doc(editingProductId).update(data);
      showMessage('Producto actualizado.');
    }
    nombreCtrl.clear();
    precioCtrl.clear();
    descripcionCtrl.clear();
    imagenCtrl.clear();
    editingProductId = null;
    if (mounted) setState(() {});
  }

  Future<void> deleteProduct(String productId) async {
    await db.collection('productos').doc(productId).delete();
    showMessage('Producto eliminado.');
  }

  void openProductForm({String? productId, Map<String, dynamic>? data}) {
    if (data != null) {
      editingProductId = productId;
      nombreCtrl.text = data['nombre'] ?? '';
      precioCtrl.text = data['precio']?.toString() ?? '';
      descripcionCtrl.text = data['descripcion'] ?? '';
      imagenCtrl.text = data['imagenUrl'] ?? '';
    } else {
      editingProductId = null;
      nombreCtrl.clear();
      precioCtrl.clear();
      descripcionCtrl.clear();
      imagenCtrl.clear();
    }
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(
          editingProductId == null ? 'Agregar producto' : 'Editar producto',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nombreCtrl,
                decoration: const InputDecoration(labelText: 'Nombre'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: precioCtrl,
                decoration: const InputDecoration(labelText: 'Precio'),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descripcionCtrl,
                decoration: const InputDecoration(labelText: 'Descripción'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: imagenCtrl,
                decoration: const InputDecoration(labelText: 'Link de imagen'),
                keyboardType: TextInputType.url,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () async {
              await addOrUpdateProduct();
              if (mounted) Navigator.pop(context);
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  Future<void> addToCart(
    String productId,
    String nombre,
    double precio,
    String imagenUrl,
  ) async {
    if (widget.userUid == null) return;
    final itemRef = db
        .collection('carritos')
        .doc(widget.userUid)
        .collection('items')
        .doc(productId);
    final itemDoc = await itemRef.get();
    if (itemDoc.exists) {
      await itemRef.update({'cantidad': FieldValue.increment(1)});
    } else {
      await itemRef.set({
        'productoId': productId,
        'nombre': nombre,
        'precio': precio,
        'imagenUrl': imagenUrl,
        'cantidad': 1,
        'agregadoAt': Timestamp.now(),
      });
    }
    showMessage('Producto agregado al carrito.');
  }

  void showMessage(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: widget.isAdmin
          ? FloatingActionButton(
              onPressed: () => openProductForm(),
              tooltip: 'Agregar producto',
              child: const Icon(Icons.add),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: searchCtrl,
              decoration: const InputDecoration(
                labelText: 'Buscar productos',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: productStream(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting)
                  return const Center(child: CircularProgressIndicator());
                if (!snapshot.hasData || snapshot.data!.docs.isEmpty)
                  return const Center(
                    child: Text('No hay productos disponibles.'),
                  );
                final search = searchCtrl.text.trim().toLowerCase();
                final products = snapshot.data!.docs.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  final nombre =
                      (data['nombre'] as String?)?.toLowerCase() ?? '';
                  return search.isEmpty || nombre.contains(search);
                }).toList();
                if (products.isEmpty)
                  return const Center(
                    child: Text(
                      'No se encontraron productos con esa búsqueda.',
                    ),
                  );
                return ListView.builder(
                  itemCount: products.length,
                  itemBuilder: (context, index) {
                    final doc = products[index];
                    final data = doc.data() as Map<String, dynamic>;
                    return Card(
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: ListTile(
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(
                            data['imagenUrl'] ?? '',
                            width: 72,
                            height: 72,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stack) =>
                                const Icon(Icons.image_not_supported, size: 48),
                          ),
                        ),
                        title: Text(data['nombre'] ?? ''),
                        subtitle: Text(data['descripcion'] ?? ''),
                        trailing: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '\$${data['precio'] ?? 0}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            if (widget.isAdmin)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                      Icons.edit,
                                      color: Colors.blue,
                                    ),
                                    onPressed: () => openProductForm(
                                      productId: doc.id,
                                      data: data,
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.delete,
                                      color: Colors.red,
                                    ),
                                    onPressed: () => deleteProduct(doc.id),
                                  ),
                                ],
                              )
                            else
                              FilledButton(
                                onPressed: () => addToCart(
                                  doc.id,
                                  data['nombre'] ?? '',
                                  (data['precio'] ?? 0).toDouble(),
                                  data['imagenUrl'] ?? '',
                                ),
                                child: const Text('Agregar'),
                              ),
                          ],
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
    );
  }
}

class CartPage extends StatelessWidget {
  final String userUid;
  const CartPage({super.key, required this.userUid});

  Future<void> removeItem(String itemId) async {
    await FirebaseFirestore.instance
        .collection('carritos')
        .doc(userUid)
        .collection('items')
        .doc(itemId)
        .delete();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('carritos')
          .doc(userUid)
          .collection('items')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting)
          return const Center(child: CircularProgressIndicator());
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty)
          return const Center(
            child: Text(
              'Tu carrito está vacío. Agrega productos desde el catálogo.',
            ),
          );
        final items = snapshot.data!.docs;
        final total = items.fold<double>(0, (acc, doc) {
          final data = doc.data() as Map<String, dynamic>;
          final precio = (data['precio'] ?? 0).toDouble();
          final cantidad = (data['cantidad'] ?? 1) as int;
          return acc + precio * cantidad;
        });
        return Column(
          children: [
            Expanded(
              child: ListView.builder(
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final doc = items[index];
                  final data = doc.data() as Map<String, dynamic>;
                  return Card(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: ListTile(
                      leading: Image.network(
                        data['imagenUrl'] ?? '',
                        width: 60,
                        height: 60,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stack) =>
                            const Icon(Icons.image_not_supported),
                      ),
                      title: Text(data['nombre'] ?? ''),
                      subtitle: Text(
                        'Cantidad: ${data['cantidad'] ?? 1} • \$${data['precio'] ?? 0}',
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => removeItem(doc.id),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Total: \$${total.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Compra simulada. Gracias por usar la app.',
                        ),
                      ),
                    ),
                    child: const Text('Finalizar compra'),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class ClientesPage extends StatefulWidget {
  const ClientesPage({super.key});

  @override
  State<ClientesPage> createState() => _ClientesPageState();
}

class _ClientesPageState extends State<ClientesPage> {
  final FirebaseFirestore db = FirebaseFirestore.instance;
  final TextEditingController nombreCtrl = TextEditingController();
  final TextEditingController cedulaCtrl = TextEditingController();
  final TextEditingController telefonoCtrl = TextEditingController();
  final TextEditingController correoCtrl = TextEditingController();
  final TextEditingController buscarCtrl = TextEditingController();
  bool filtroHoy = false;

  bool validarCampos() {
    if (nombreCtrl.text.isEmpty ||
        cedulaCtrl.text.isEmpty ||
        telefonoCtrl.text.isEmpty ||
        correoCtrl.text.isEmpty) {
      showMessage('Todos los campos son obligatorios.');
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

  void showMessage(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> crearCliente() async {
    if (!validarCampos()) return;
    await db.collection('clientes').add({
      'nombre': nombreCtrl.text,
      'cedula': cedulaCtrl.text,
      'telefono': telefonoCtrl.text,
      'correo': correoCtrl.text,
      'fechaRegistro': Timestamp.now(),
    });
    if (!mounted) return;
    limpiarCampos();
    Navigator.pop(context);
    showMessage('Cliente registrado.');
  }

  Future<void> actualizarCliente(String id) async {
    if (!validarCampos()) return;
    await db.collection('clientes').doc(id).update({
      'nombre': nombreCtrl.text,
      'cedula': cedulaCtrl.text,
      'telefono': telefonoCtrl.text,
      'correo': correoCtrl.text,
    });
    if (!mounted) return;
    limpiarCampos();
    Navigator.pop(context);
    showMessage('Cliente actualizado.');
  }

  Future<void> eliminarCliente(String id) async {
    await db.collection('clientes').doc(id).delete();
    showMessage('Cliente eliminado.');
  }

  Stream<QuerySnapshot> obtenerClientes() {
    final busqueda = buscarCtrl.text.trim();
    if (busqueda.isNotEmpty) {
      return db
          .collection('clientes')
          .where('cedula', isEqualTo: busqueda)
          .snapshots();
    }
    if (filtroHoy) {
      final hoy = DateTime.now();
      final inicio = DateTime(hoy.year, hoy.month, hoy.day);
      final fin = inicio.add(const Duration(days: 1));
      return db
          .collection('clientes')
          .where(
            'fechaRegistro',
            isGreaterThanOrEqualTo: Timestamp.fromDate(inicio),
          )
          .where('fechaRegistro', isLessThan: Timestamp.fromDate(fin))
          .snapshots();
    }
    return db
        .collection('clientes')
        .orderBy('fechaRegistro', descending: true)
        .snapshots();
  }

  void mostrarFormulario({String? docId, Map<String, dynamic>? datos}) {
    if (datos != null) {
      nombreCtrl.text = datos['nombre'] ?? '';
      cedulaCtrl.text = datos['cedula'] ?? '';
      telefonoCtrl.text = datos['telefono'] ?? '';
      correoCtrl.text = datos['correo'] ?? '';
    } else {
      limpiarCampos();
    }
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(docId == null ? 'Registrar cliente' : 'Editar cliente'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nombreCtrl,
                decoration: const InputDecoration(labelText: 'Nombre completo'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: cedulaCtrl,
                decoration: const InputDecoration(labelText: 'Cédula / DNI'),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: telefonoCtrl,
                decoration: const InputDecoration(labelText: 'Teléfono'),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 10),
              TextField(
                controller: correoCtrl,
                decoration: const InputDecoration(
                  labelText: 'Correo electrónico',
                ),
                keyboardType: TextInputType.emailAddress,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () =>
                docId == null ? crearCliente() : actualizarCliente(docId),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: buscarCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Buscar por cédula',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.search),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 10),
              IconButton(
                icon: Icon(
                  filtroHoy ? Icons.filter_alt : Icons.filter_alt_outlined,
                  color: Colors.indigo,
                ),
                tooltip: filtroHoy
                    ? 'Mostrar todos'
                    : 'Mostrar solo registrados hoy',
                onPressed: () => setState(() => filtroHoy = !filtroHoy),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: obtenerClientes(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting)
                return const Center(child: CircularProgressIndicator());
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty)
                return const Center(
                  child: Text('No hay clientes registrados. Añade uno.'),
                );
              return ListView(
                children: snapshot.data!.docs.map((doc) {
                  final datos = doc.data() as Map<String, dynamic>;
                  return Card(
                    margin: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    child: ListTile(
                      leading: const Icon(Icons.person, color: Colors.green),
                      title: Text(datos['nombre'] ?? ''),
                      subtitle: Text(
                        'Cédula: ${datos['cedula'] ?? ''} • ${datos['telefono'] ?? ''}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            onPressed: () =>
                                mostrarFormulario(docId: doc.id, datos: datos),
                            icon: const Icon(Icons.edit, color: Colors.blue),
                          ),
                          IconButton(
                            onPressed: () => eliminarCliente(doc.id),
                            icon: const Icon(Icons.delete, color: Colors.red),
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
        Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: () => mostrarFormulario(),
            icon: const Icon(Icons.person_add),
            label: const Text('Registrar cliente'),
          ),
        ),
      ],
    );
  }
}

class ContactoPage extends StatefulWidget {
  final String userUid;
  const ContactoPage({super.key, required this.userUid});

  @override
  State<ContactoPage> createState() => _ContactoPageState();
}

class _ContactoPageState extends State<ContactoPage> {
  final FirebaseFirestore db = FirebaseFirestore.instance;
  final TextEditingController nombreCtrl = TextEditingController();
  final TextEditingController emailCtrl = TextEditingController();
  final TextEditingController asuntoCtrl = TextEditingController();
  final TextEditingController mensajeCtrl = TextEditingController();

  Future<void> enviarMensaje() async {
    if (nombreCtrl.text.isEmpty ||
        emailCtrl.text.isEmpty ||
        asuntoCtrl.text.isEmpty ||
        mensajeCtrl.text.isEmpty) {
      showMessage('Completa todos los campos.');
      return;
    }
    await db.collection('contactos').add({
      'userUid': widget.userUid,
      'nombre': nombreCtrl.text,
      'email': emailCtrl.text,
      'asunto': asuntoCtrl.text,
      'mensaje': mensajeCtrl.text,
      'fecha': Timestamp.now(),
    });
    nombreCtrl.clear();
    emailCtrl.clear();
    asuntoCtrl.clear();
    mensajeCtrl.clear();
    showMessage('Mensaje enviado. Nos contactaremos pronto.');
  }

  void showMessage(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Contáctanos',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          const Text(
            'Envía tu consulta y nuestro equipo te responderá.',
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: nombreCtrl,
            decoration: const InputDecoration(
              labelText: 'Nombre completo',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: emailCtrl,
            decoration: const InputDecoration(
              labelText: 'Correo electrónico',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 14),
          TextField(
            controller: asuntoCtrl,
            decoration: const InputDecoration(
              labelText: 'Asunto',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: mensajeCtrl,
            decoration: const InputDecoration(
              labelText: 'Mensaje',
              border: OutlineInputBorder(),
            ),
            maxLines: 5,
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: enviarMensaje,
            child: const Text('Enviar mensaje'),
          ),
        ],
      ),
    );
  }
}

class ReservasPage extends StatefulWidget {
  final String userUid;
  const ReservasPage({super.key, required this.userUid});

  @override
  State<ReservasPage> createState() => _ReservasPageState();
}

class _ReservasPageState extends State<ReservasPage> {
  final FirebaseFirestore db = FirebaseFirestore.instance;
  final TextEditingController nombreCtrl = TextEditingController();
  final TextEditingController telefonoCtrl = TextEditingController();
  final TextEditingController emailCtrl = TextEditingController();
  final TextEditingController detalleCtrl = TextEditingController();
  DateTime? fechaReserva;
  TimeOfDay? horaReserva;

  Future<void> seleccionarFecha() async {
    final hoy = DateTime.now();
    final fecha = await showDatePicker(
      context: context,
      initialDate: hoy,
      firstDate: hoy,
      lastDate: hoy.add(const Duration(days: 90)),
    );
    if (fecha != null && mounted) setState(() => fechaReserva = fecha);
  }

  Future<void> seleccionarHora() async {
    final hora = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 10, minute: 0),
    );
    if (hora != null && mounted) setState(() => horaReserva = hora);
  }

  Future<void> enviarReserva() async {
    if (nombreCtrl.text.isEmpty ||
        telefonoCtrl.text.isEmpty ||
        emailCtrl.text.isEmpty ||
        detalleCtrl.text.isEmpty ||
        fechaReserva == null ||
        horaReserva == null) {
      showMessage('Completa todos los campos de la reserva.');
      return;
    }
    await db.collection('reservas').add({
      'userUid': widget.userUid,
      'nombre': nombreCtrl.text,
      'telefono': telefonoCtrl.text,
      'email': emailCtrl.text,
      'detalle': detalleCtrl.text,
      'fechaReserva': fechaReserva,
      'horaReserva': horaReserva!.format(context),
      'estado': 'Pendiente',
      'createdAt': Timestamp.now(),
    });
    nombreCtrl.clear();
    telefonoCtrl.clear();
    emailCtrl.clear();
    detalleCtrl.clear();
    if (mounted)
      setState(() {
        fechaReserva = null;
        horaReserva = null;
      });
    showMessage('Reserva enviada con éxito.');
  }

  void showMessage(String text) {
    if (mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Reservar servicio',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          const Text(
            'Solicita tu reserva para asesoría, compra o visita en tienda.',
            style: TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: nombreCtrl,
            decoration: const InputDecoration(
              labelText: 'Nombre completo',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: telefonoCtrl,
            decoration: const InputDecoration(
              labelText: 'Teléfono',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.phone,
          ),
          const SizedBox(height: 14),
          TextField(
            controller: emailCtrl,
            decoration: const InputDecoration(
              labelText: 'Correo electrónico',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: seleccionarFecha,
                  child: Text(
                    fechaReserva == null
                        ? 'Seleccionar fecha'
                        : 'Fecha: ${fechaReserva!.day}/${fechaReserva!.month}/${fechaReserva!.year}',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: seleccionarHora,
                  child: Text(
                    horaReserva == null
                        ? 'Seleccionar hora'
                        : 'Hora: ${horaReserva!.format(context)}',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          TextField(
            controller: detalleCtrl,
            decoration: const InputDecoration(
              labelText: 'Motivo de la reserva',
              border: OutlineInputBorder(),
            ),
            maxLines: 4,
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: enviarReserva,
            child: const Text('Enviar reserva'),
          ),
        ],
      ),
    );
  }
}

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  // ✅ FALTABA ESTA LÍNEA OBLIGATORIA
  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final FirebaseFirestore db = FirebaseFirestore.instance;

  Future<int> countCollection(String collection) async {
    final snapshot = await db.collection(collection).get();
    return snapshot.size;
  }

  Future<void> actualizarEstadoReserva(String id, String estado) async {
    await db.collection('reservas').doc(id).update({'estado': estado});
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Reserva $estado con éxito')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Panel Administrativo',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          FutureBuilder<List<int>>(
            future: Future.wait([
              countCollection('productos'),
              countCollection('clientes'),
              countCollection('contactos'),
              countCollection('reservas'),
            ]),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              final counts = snapshot.data ?? [0, 0, 0, 0];
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  SummaryCard(title: 'Productos', value: counts[0].toString()),
                  SummaryCard(title: 'Clientes', value: counts[1].toString()),
                  SummaryCard(title: 'Mensajes', value: counts[2].toString()),
                  SummaryCard(title: 'Reservas', value: counts[3].toString()),
                ],
              );
            },
          ),
          const SizedBox(height: 24),
          const Text(
            'Reservas recientes',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          StreamBuilder<QuerySnapshot>(
            stream: db
                .collection('reservas')
                .orderBy('createdAt', descending: true)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return const Center(
                  child: Text('No hay reservas registradas.'),
                );
              }
              return Column(
                children: snapshot.data!.docs.map((doc) {
                  final datos = doc.data() as Map<String, dynamic>;
                  final fecha = datos['fechaReserva'] is Timestamp
                      ? (datos['fechaReserva'] as Timestamp).toDate()
                      : null;
                  final fechaTexto = fecha != null
                      ? '${fecha.day}/${fecha.month}/${fecha.year}'
                      : 'Fecha no definida';
                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 8),
                    child: ListTile(
                      title: Text(datos['nombre'] ?? ''),
                      subtitle: Text(
                        '${datos['detalle'] ?? ''} • $fechaTexto • ${datos['horaReserva'] ?? ''}',
                      ),
                      trailing: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            datos['estado'] ?? 'Pendiente',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.check,
                                  color: Colors.green,
                                ),
                                onPressed: () => actualizarEstadoReserva(
                                  doc.id,
                                  'Confirmado',
                                ),
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.close,
                                  color: Colors.red,
                                ),
                                onPressed: () => actualizarEstadoReserva(
                                  doc.id,
                                  'Cancelado',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class SummaryCard extends StatelessWidget {
  final String title;
  final String value;

  const SummaryCard({super.key, required this.title, required this.value});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: MediaQuery.of(context).size.width * 0.45,
      child: Card(
        color: Colors.indigo.shade50,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.indigo,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
