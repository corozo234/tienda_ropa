import 'package:flutter/material.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Patrick Fashion Store',
      theme: ThemeData(primarySwatch: Colors.pink),
      home: const LoginScreen(),
    );
  }
}

// ================= LOGIN =================

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    TextEditingController usuarioController = TextEditingController();
    TextEditingController passwordController = TextEditingController();

    return Scaffold(
      appBar: AppBar(title: const Text("Inicio de Sesión"), centerTitle: true),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // LOGO DESDE img/Logo.png
            Image.asset('img/Logo.png', height: 130),

            const SizedBox(height: 15),

            const Text(
              "Patrick Fashion Store",
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.pink,
                letterSpacing: 1,
              ),
            ),

            const SizedBox(height: 30),

            TextField(
              controller: usuarioController,
              decoration: const InputDecoration(
                labelText: "Usuario",
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person),
              ),
            ),

            const SizedBox(height: 15),

            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: "Contraseña",
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.lock),
              ),
            ),

            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const HomeScreen()),
                  );
                },
                child: const Text("Ingresar"),
              ),
            ),

            TextButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const RegistroScreen(),
                  ),
                );
              },
              child: const Text("Registrarse"),
            ),
          ],
        ),
      ),
    );
  }
}

// ================= HOME TABBAR =================

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text("Patrick Fashion Store"),
          centerTitle: true,
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.man), text: "Hombre"),
              Tab(icon: Icon(Icons.woman), text: "Mujer"),
              Tab(icon: Icon(Icons.watch), text: "Accesorios"),
            ],
          ),
        ),

        body: const TabBarView(
          children: [
            // HOMBRE
            ProductosScreen(
              categoria: "Hombre",
              productos: [
                {
                  "nombre": "Camiseta",
                  "imagen":
                      "https://images.unsplash.com/photo-1521572163474-6864f9cf17ab",
                },
                {
                  "nombre": "Chaqueta",
                  "imagen":
                      "https://images.unsplash.com/photo-1515886657613-9f3515b0c78f",
                },
              ],
            ),

            // MUJER
            ProductosScreen(
              categoria: "Mujer",
              productos: [
                {
                  "nombre": "Vestido",
                  "imagen":
                      "https://images.unsplash.com/photo-1496747611176-843222e1e57c",
                },
                {
                  "nombre": "Blusa",
                  "imagen":
                      "https://images.unsplash.com/photo-1483985988355-763728e1935b",
                },
              ],
            ),

            // ACCESORIOS
            ProductosScreen(
              categoria: "Accesorios",
              productos: [
                {
                  "nombre": "Bolso",
                  "imagen":
                      "https://images.unsplash.com/photo-1584917865442-de89df76afd3",
                },
                {
                  "nombre": "Reloj",
                  "imagen":
                      "https://images.unsplash.com/photo-1523170335258-f5ed11844a49",
                },
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ================= PRODUCTOS =================

class ProductosScreen extends StatelessWidget {
  final String categoria;
  final List<Map<String, String>> productos;

  const ProductosScreen({
    super.key,
    required this.categoria,
    required this.productos,
  });

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      itemCount: productos.length,
      itemBuilder: (context, index) {
        return Card(
          elevation: 5,
          margin: const EdgeInsets.all(12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),

          child: Column(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(15),
                ),

                child: Image.network(
                  productos[index]["imagen"]!,
                  height: 220,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),

              ListTile(
                leading: const Icon(Icons.checkroom, color: Colors.pink),

                title: Text(
                  productos[index]["nombre"]!,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),

                subtitle: Text("Categoría: $categoria"),

                trailing: const Icon(Icons.shopping_cart),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ================= REGISTRO =================

class RegistroScreen extends StatelessWidget {
  const RegistroScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Registro de Clientes"),
        centerTitle: true,
      ),

      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),

        child: Column(
          children: [
            // LOGO DESDE img/Logo.png
            Image.asset('img/Logo.png', height: 120),

            const SizedBox(height: 20),

            TextField(
              decoration: const InputDecoration(
                labelText: "Cédula",
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.badge),
              ),
            ),

            const SizedBox(height: 15),

            TextField(
              decoration: const InputDecoration(
                labelText: "Nombre Completo",
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person),
              ),
            ),

            const SizedBox(height: 15),

            TextField(
              decoration: const InputDecoration(
                labelText: "Dirección",
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.home),
              ),
            ),

            const SizedBox(height: 15),

            TextField(
              decoration: const InputDecoration(
                labelText: "Teléfono",
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.phone),
              ),
            ),

            const SizedBox(height: 15),

            TextField(
              decoration: const InputDecoration(
                labelText: "Ciudad",
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.location_city),
              ),
            ),

            const SizedBox(height: 25),

            SizedBox(
              width: double.infinity,

              child: ElevatedButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text("Cliente registrado correctamente"),
                    ),
                  );
                },

                child: const Text("Guardar Registro"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
